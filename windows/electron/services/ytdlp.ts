import fs from 'node:fs'
import path from 'node:path'
import { spawn, execFile, type ChildProcess } from 'node:child_process'
import crypto from 'node:crypto'
import { app } from 'electron'
import {
  type AppLanguage,
  type AppSettings,
  type DownloadRequest,
  type DownloadStatus,
  type EnvironmentInfo,
  type MediaMetadata,
  type PlaylistEntry,
  MEDIA_FORMAT_META,
  VIDEO_QUALITIES,
  formatCompact,
  formatHMS,
  parseTimecode,
  resolveIsEnglish,
} from '../../shared/types'
import { getAugmentedEnv } from './environment'
import { detectSystemProxy, resolvePrimaryProxy } from './proxy'

function tr(pref: AppLanguage | undefined, zh: string, en: string): string {
  const locale = typeof app?.getLocale === 'function' ? app.getLocale() : 'en-US'
  return resolveIsEnglish(pref, locale) ? en : zh
}

const FILE_MARKER = '__TUNEDROP_FILE__:'
const PROGRESS_MARKER = '__TUNEDROP_PROG__:'

export interface DownloadProgressUpdate {
  status?: DownloadStatus
  progress?: number
  statusDetail?: string
  speedText?: string
  etaText?: string
  logLine?: string
  usedProxy?: string
}

export interface DownloadResult {
  outputFilePath: string
  usedProxy?: string
}

export class ProcessCancelHandle {
  private proc: ChildProcess | null = null
  public cancelled = false

  attach(proc: ChildProcess) {
    this.proc = proc
    if (this.cancelled) {
      this.killProcess(proc)
    }
  }

  cancel() {
    this.cancelled = true
    if (this.proc) {
      this.killProcess(this.proc)
    }
  }

  private killProcess(proc: ChildProcess) {
    if (!proc.pid) return
    if (process.platform === 'win32') {
      // Kill full process tree (yt-dlp + child ffmpeg) cleanly on Windows
      execFile('taskkill', ['/pid', String(proc.pid), '/T', '/F'], { windowsHide: true }, () => {})
    } else {
      try {
        proc.kill('SIGTERM')
      } catch {
        // ignore
      }
    }
  }
}

function isLikelyNetworkError(message: string): boolean {
  const lower = message.toLowerCase()
  const markers = [
    'timed out',
    'timeout',
    'unable to download',
    'connection refused',
    'connection reset',
    'failed to resolve',
    'getaddrinfo',
    'nodename nor servname',
    'network is unreachable',
    'urlopen error',
    'ssl',
    'proxy',
    'eof occurred',
  ]
  return markers.some((m) => lower.includes(m))
}

export function translateFriendlyError(raw: string, languagePref?: AppLanguage): string {
  const t = (zh: string, en: string) => tr(languagePref, zh, en)
  const lower = raw.toLowerCase()
  if (lower.includes('sign in to confirm') || lower.includes('not a bot') || lower.includes('use --cookies')) {
    return t(
      '平台触发登录校验：请在「设置」开启「浏览器 Cookie（Edge/Chrome）」后重试。',
      'Bot verification required: enable Browser Cookies (Edge/Chrome) in Settings and retry.'
    )
  }
  if (lower.includes('private video') || lower.includes('members-only') || lower.includes('login required')) {
    return t(
      '该内容需要登录或会员权限：可在「设置」绑定已登录该站点的浏览器 Cookie。',
      'Login or membership required: select your signed-in Browser Cookies in Settings.'
    )
  }
  if (lower.includes('could not copy') || (lower.includes('cookie') && lower.includes('database'))) {
    return t(
      '读取浏览器 Cookie 被占用：请先临时关闭该浏览器窗口，或换选其他浏览器重试。',
      'Browser cookie database is locked: close the browser briefly or pick another browser in Settings.'
    )
  }
  if (
    lower.includes('timed out') ||
    lower.includes('timeout') ||
    lower.includes('connection refused') ||
    lower.includes('getaddrinfo') ||
    lower.includes('urlopen error')
  ) {
    return t(
      '网络连接超时：访问海外站点请开启系统代理，国内站点可切换到 B 站搜索。',
      'Network timed out: check your internet connection or proxy settings in Settings.'
    )
  }
  if (lower.includes('unsupported url')) {
    return t(
      '暂不支持该链接格式，请复制完整的视频或音频页面链接。',
      'Unsupported URL format. Please paste a complete media page link.'
    )
  }
  if (lower.includes('video unavailable') || lower.includes('removed')) {
    return t(
      '原视频已失效或被作者下架，换一条链接或搜其他版本试试。',
      'This media is unavailable or has been removed.'
    )
  }
  return raw
}

export function extractMeaningfulError(raw: string, languagePref?: AppLanguage): string {
  const lines = raw
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean)
  let core =
    lines[lines.length - 1] ||
    tr(languagePref, '未知错误，请展开任务日志查看详情。', 'Unknown error — expand log for details.')
  for (let i = lines.length - 1; i >= 0; i--) {
    if (lines[i].startsWith('ERROR:')) {
      core = lines[i].slice('ERROR:'.length).trim()
      break
    }
  }
  return translateFriendlyError(core, languagePref)
}

function extractBestThumbnail(dict: Record<string, unknown>): string | undefined {
  if (typeof dict.thumbnail === 'string' && dict.thumbnail) {
    return dict.thumbnail
  }
  if (Array.isArray(dict.thumbnails)) {
    for (let i = dict.thumbnails.length - 1; i >= 0; i--) {
      const item = dict.thumbnails[i] as Record<string, unknown> | undefined
      if (item && typeof item.url === 'string' && item.url) {
        return item.url
      }
    }
  }
  return undefined
}

function resolveEntryURL(entry: Record<string, unknown>, fallbackExtractor: string): string {
  if (typeof entry.webpage_url === 'string' && entry.webpage_url.startsWith('http')) {
    return entry.webpage_url
  }
  if (typeof entry.url === 'string') {
    if (entry.url.startsWith('http://') || entry.url.startsWith('https://')) {
      return entry.url
    }
    const ieKey = String(entry.ie_key || fallbackExtractor).toLowerCase()
    if (ieKey.includes('youtube') && entry.url) {
      return `https://www.youtube.com/watch?v=${entry.url}`
    }
  }
  if (typeof entry.id === 'string' && fallbackExtractor.toLowerCase().includes('youtube')) {
    return `https://www.youtube.com/watch?v=${entry.id}`
  }
  return ''
}

function parseNumber(val: unknown): number | undefined {
  if (typeof val === 'number' && Number.isFinite(val)) return val
  if (typeof val === 'string' && val.trim()) {
    const n = Number(val)
    if (Number.isFinite(n)) return n
  }
  return undefined
}

function runCaptured(
  executable: string,
  args: string[],
  env: NodeJS.ProcessEnv,
  cancelHandle?: ProcessCancelHandle
): Promise<{ code: number; stdout: string; stderr: string }> {
  return new Promise((resolve, reject) => {
    const proc = spawn(executable, args, {
      env,
      windowsHide: true,
      stdio: ['ignore', 'pipe', 'pipe'],
    })
    cancelHandle?.attach(proc)

    const outChunks: Buffer[] = []
    const errChunks: Buffer[] = []

    proc.stdout?.on('data', (chunk: Buffer) => outChunks.push(chunk))
    proc.stderr?.on('data', (chunk: Buffer) => errChunks.push(chunk))

    proc.on('error', (err) => reject(err))
    proc.on('close', (code) => {
      resolve({
        code: code ?? -1,
        stdout: Buffer.concat(outChunks).toString('utf-8'),
        stderr: Buffer.concat(errChunks).toString('utf-8'),
      })
    })
  })
}

async function runMetadataFetch(
  ytDlpPath: string,
  url: string,
  allowPlaylist: boolean,
  proxy: string | null,
  cookieBrowser: string,
  languagePref: AppLanguage | undefined,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle
): Promise<MediaMetadata> {
  const t = (zh: string, en: string) => tr(languagePref, zh, en)
  const args = [
    '--dump-single-json',
    '--flat-playlist',
    '--no-warnings',
    '--encoding',
    'utf-8',
    '--socket-timeout',
    '18',
    allowPlaylist ? '--yes-playlist' : '--no-playlist',
  ]
  if (cookieBrowser && cookieBrowser !== 'none') {
    args.push('--cookies-from-browser', cookieBrowser)
  }
  if (proxy) {
    args.push('--proxy', proxy)
  }
  args.push(url)

  const { code, stdout, stderr } = await runCaptured(
    ytDlpPath,
    args,
    getAugmentedEnv(envInfo),
    cancelHandle
  )

  if (cancelHandle.cancelled) {
    throw new Error(t('解析已取消', 'Cancelled'))
  }
  if (code !== 0) {
    throw new Error(extractMeaningfulError(stderr || stdout, languagePref))
  }

  let json: Record<string, unknown>
  try {
    json = JSON.parse(stdout)
  } catch {
    throw new Error(t('无法解析 yt-dlp 返回的媒体信息。', 'Could not parse media metadata.'))
  }

  const type = typeof json._type === 'string' ? json._type : 'video'
  const id = typeof json.id === 'string' ? json.id : crypto.randomUUID()
  const title = typeof json.title === 'string' ? json.title : t('未命名媒体', 'Untitled Media')
  const uploader = String(
    json.uploader || json.channel || json.artist || json.creator || ''
  )
  const duration = parseNumber(json.duration)
  const thumbnail = extractBestThumbnail(json)
  const webpageURL = typeof json.webpage_url === 'string' ? json.webpage_url : url
  const extractor = String(json.extractor_key || json.extractor || 'Web')

  const playlistEntries: PlaylistEntry[] = []
  if (Array.isArray(json.entries)) {
    json.entries.forEach((raw, idx) => {
      if (!raw || typeof raw !== 'object') return
      const entry = raw as Record<string, unknown>
      const entryTitle = typeof entry.title === 'string' ? entry.title : `曲目 ${idx + 1}`
      if (entryTitle === '[Deleted video]' || entryTitle === '[Private video]') return
      const entryURL = resolveEntryURL(entry, extractor)
      if (!entryURL) return
      playlistEntries.push({
        id: typeof entry.id === 'string' ? entry.id : `${id}-${idx}`,
        index: idx + 1,
        title: entryTitle,
        url: entryURL,
        uploader: String(entry.uploader || entry.channel || entry.artist || '') || undefined,
        duration: parseNumber(entry.duration),
        thumbnailURL: extractBestThumbnail(entry),
        isSelected: true,
      })
    })
  }

  const isPlaylist =
    (type === 'playlist' || playlistEntries.length > 0) && playlistEntries.length > 1
  const resolvedThumb = thumbnail || playlistEntries[0]?.thumbnailURL

  return {
    id,
    originalURL: url,
    title,
    uploader,
    duration,
    thumbnailURL: resolvedThumb,
    webpageURL,
    extractor,
    isPlaylist,
    playlistEntries,
  }
}

export async function fetchMetadata(
  url: string,
  allowPlaylist: boolean,
  settings: AppSettings,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle
): Promise<MediaMetadata> {
  if (!envInfo.ytDlp.path) {
    throw new Error(tr(settings.language, '未找到 yt-dlp 引擎，请检查程序完整度或设置。', 'yt-dlp engine not found — please check Settings.'))
  }

  const primaryProxy = await resolvePrimaryProxy(settings.proxyMode, settings.manualProxyURL)

  try {
    return await runMetadataFetch(
      envInfo.ytDlp.path,
      url,
      allowPlaylist,
      primaryProxy,
      settings.cookieBrowser || 'none',
      settings.language,
      envInfo,
      cancelHandle
    )
  } catch (err) {
    if (cancelHandle.cancelled) throw err
    const msg = err instanceof Error ? err.message : String(err)
    if (settings.proxyMode === 'fallback' && isLikelyNetworkError(msg)) {
      const snap = await detectSystemProxy()
      if (snap.preferredURL) {
        return await runMetadataFetch(
          envInfo.ytDlp.path,
          url,
          allowPlaylist,
          snap.preferredURL,
          settings.cookieBrowser || 'none',
          settings.language,
          envInfo,
          cancelHandle
        )
      }
    }
    throw err
  }
}

function buildOutputTemplate(request: DownloadRequest): string {
  const dir = request.outputDirectoryPath
  const custom = request.customFileName
    ?.trim()
    .replace(/[\\/:*?"<>|]/g, '-')

  let baseName: string
  if (custom) {
    const extSuffix = `.${request.format}`
    baseName = custom.toLowerCase().endsWith(extSuffix)
      ? custom.slice(0, -extSuffix.length)
      : custom
  } else if (request.clipRange && request.clipRange.endSeconds - request.clipRange.startSeconds > 0.2) {
    const startTag = formatCompact(request.clipRange.startSeconds).replace(/:/g, '-')
    const endTag = formatCompact(request.clipRange.endSeconds).replace(/:/g, '-')
    baseName = `%(title)s [${startTag}_${endTag}]`
  } else {
    baseName = '%(title)s'
  }

  return path.join(dir, `${baseName}.%(ext)s`)
}

function extractFfmpegTimeSeconds(line: string): number | null {
  const m = line.match(/time=(-?\d{2}:\d{2}:\d{2}(?:\.\d+)?)/)
  if (!m) return null
  if (m[1].startsWith('-')) return 0
  return parseTimecode(m[1])
}

async function postProcessAudio(
  inputPath: string,
  request: DownloadRequest,
  ffmpegPath: string,
  ffprobePath: string | null,
  expectedDuration?: number
): Promise<string> {
  const fmtMeta = MEDIA_FORMAT_META[request.format]
  const parsed = path.parse(inputPath)
  const targetExt = fmtMeta.isRingtone ? '.m4r' : parsed.ext
  const finalPath = fmtMeta.isRingtone ? path.join(parsed.dir, `${parsed.name}.m4r`) : inputPath
  const tempPath = path.join(parsed.dir, `.tmp_${crypto.randomUUID()}${targetExt}`)

  const runFF = (args: string[]): Promise<boolean> =>
    new Promise((resolve) => {
      execFile(ffmpegPath, args, { windowsHide: true, timeout: 120000 }, (err) => resolve(!err))
    })

  // Fast path: ringtone without fade
  if (fmtMeta.isRingtone && !request.enableFadeInOut) {
    const ok = await runFF(['-y', '-i', inputPath, '-t', '40', '-c:a', 'aac', '-b:a', '192k', '-f', 'ipod', tempPath])
    if (ok && fs.existsSync(tempPath)) {
      try { fs.unlinkSync(inputPath) } catch {}
      try { if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath) } catch {}
      fs.renameSync(tempPath, finalPath)
      return finalPath
    }
    try { if (fs.existsSync(tempPath)) fs.unlinkSync(tempPath) } catch {}
    try { if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath) } catch {}
    fs.renameSync(inputPath, finalPath)
    return finalPath
  }

  // Probe duration for smooth fade-out start point
  let dur = expectedDuration && expectedDuration > 1 ? expectedDuration : 30
  if (ffprobePath && fs.existsSync(ffprobePath)) {
    const probed = await new Promise<number | null>((resolve) => {
      execFile(
        ffprobePath,
        ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=noprint_wrappers=1:nokey=1', inputPath],
        { windowsHide: true, timeout: 6000 },
        (err, stdout) => {
          if (err || !stdout) return resolve(null)
          const n = Number(stdout.trim().split(/\r?\n/)[0])
          resolve(Number.isFinite(n) && n > 0.5 ? n : null)
        }
      )
    })
    if (probed) dur = probed
  }

  const cappedDur = fmtMeta.isRingtone ? Math.min(dur, 40) : dur
  const fadeIn = Math.min(1.5, cappedDur * 0.22)
  const fadeOut = Math.min(2.0, cappedDur * 0.25)
  const fadeOutStart = Math.max(0, cappedDur - fadeOut)
  const afFilter = `afade=t=in:st=0:d=${fadeIn.toFixed(2)},afade=t=out:st=${fadeOutStart.toFixed(2)}:d=${fadeOut.toFixed(2)}`

  const ffArgs = ['-y', '-i', inputPath]
  if (fmtMeta.isRingtone) ffArgs.push('-t', '40')
  ffArgs.push('-af', afFilter, '-map', '0:a', '-map_metadata', '0')
  if (!fmtMeta.isRingtone && fmtMeta.supportsEmbeddedThumbnail) {
    ffArgs.push('-map', '0:v?', '-c:v', 'copy')
  }
  switch (request.format) {
    case 'mp3':
      ffArgs.push('-c:a', 'libmp3lame', '-q:a', '0', '-id3v2_version', '3')
      break
    case 'm4a':
      ffArgs.push('-c:a', 'aac', '-b:a', '256k')
      break
    case 'm4r':
      ffArgs.push('-c:a', 'aac', '-b:a', '192k', '-f', 'ipod')
      break
    case 'flac':
      ffArgs.push('-c:a', 'flac')
      break
    case 'wav':
      ffArgs.push('-c:a', 'pcm_s16le')
      break
    default:
      return inputPath
  }
  ffArgs.push(tempPath)

  const ok = await runFF(ffArgs)
  if (ok && fs.existsSync(tempPath)) {
    try { fs.unlinkSync(inputPath) } catch {}
    if (finalPath !== inputPath) {
      try { if (fs.existsSync(finalPath)) fs.unlinkSync(finalPath) } catch {}
    }
    fs.renameSync(tempPath, finalPath)
    return finalPath
  }
  try { if (fs.existsSync(tempPath)) fs.unlinkSync(tempPath) } catch {}
  return inputPath
}

async function runDownloadAttempt(
  ytDlpPath: string,
  ffmpegPath: string,
  ffmpegDir: string,
  request: DownloadRequest,
  proxy: string | null,
  cookieBrowser: string,
  languagePref: AppLanguage | undefined,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle,
  onUpdate: (u: DownloadProgressUpdate) => void
): Promise<DownloadResult> {
  const t = (zh: string, en: string) => tr(languagePref, zh, en)
  const fmtMeta = MEDIA_FORMAT_META[request.format]
  const outputTemplate = buildOutputTemplate(request)

  const args: string[] = [
    '--newline',
    '--no-quiet',
    '--progress',
    '--no-simulate',
    '--no-playlist',
    '--force-overwrites',
    '--encoding',
    'utf-8',
    '--socket-timeout',
    '20',
    '--ffmpeg-location',
    ffmpegDir,
    '--progress-template',
    `download:${PROGRESS_MARKER}%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s`,
    '--print',
    `after_move:${FILE_MARKER}%(filepath)s`,
  ]

  if (cookieBrowser && cookieBrowser !== 'none') {
    args.push('--cookies-from-browser', cookieBrowser)
  }

  if (proxy) {
    args.push('--proxy', proxy)
  }

  // Ringtone (.m4r): auto-cap clip to <= 40 seconds
  let effectiveClip = request.clipRange
  if (fmtMeta.isRingtone) {
    if (effectiveClip && effectiveClip.endSeconds - effectiveClip.startSeconds > 0.2) {
      effectiveClip = {
        startSeconds: effectiveClip.startSeconds,
        endSeconds: Math.min(effectiveClip.endSeconds, effectiveClip.startSeconds + 40),
      }
    } else {
      effectiveClip = {
        startSeconds: 0,
        endSeconds: Math.min(40, request.durationHint || 40),
      }
    }
  }

  if (fmtMeta.isVideo) {
    const vq = VIDEO_QUALITIES.find((v) => v.value === request.videoQuality) || VIDEO_QUALITIES[2]
    args.push('-f', vq.ytDlpSelector, '--merge-output-format', 'mp4')
  } else {
    const ytAudioFmt = fmtMeta.isRingtone ? 'm4a' : request.format
    args.push(
      '-x',
      '--audio-format',
      ytAudioFmt,
      '--audio-quality',
      fmtMeta.supportsAudioBitrateChoice ? request.audioQuality : '0'
    )
  }

  const clipDuration = effectiveClip
    ? Math.max(0, effectiveClip.endSeconds - effectiveClip.startSeconds)
    : 0

  if (effectiveClip && clipDuration > 0.2) {
    const sectionArg = `*${formatHMS(effectiveClip.startSeconds)}-${formatHMS(effectiveClip.endSeconds)}`
    args.push('--download-sections', sectionArg, '--force-keyframes-at-cuts')
  }

  if (request.embedMetadata) {
    args.push('--embed-metadata')
  }
  if (request.embedThumbnail && fmtMeta.supportsEmbeddedThumbnail) {
    args.push('--embed-thumbnail')
  }

  args.push('-o', outputTemplate, request.url)

  const displayedProxy = proxy || undefined
  onUpdate({
    status: 'preparing',
    progress: 0.03,
    statusDetail: displayedProxy
      ? t(`正在通过代理 ${displayedProxy} 解析媒体流...`, `Resolving stream via ${displayedProxy}...`)
      : t('正在解析媒体流...', 'Resolving media stream...'),
    speedText: '',
    etaText: '',
    logLine:
      `[TuneDrop] ${t('启动下载', 'Starting')}: ${t(fmtMeta.displayName, fmtMeta.enDisplayName)}` +
      (request.clipRange && clipDuration > 0.2
        ? ` | ${formatCompact(request.clipRange.startSeconds)} – ${formatCompact(request.clipRange.endSeconds)}`
        : ''),
    usedProxy: displayedProxy,
  })

  const expectedDuration = clipDuration > 0.2 ? clipDuration : request.durationHint

  return new Promise<DownloadResult>((resolve, reject) => {
    const proc = spawn(ytDlpPath, args, {
      env: getAugmentedEnv(envInfo),
      windowsHide: true,
      stdio: ['ignore', 'pipe', 'pipe'],
    })
    cancelHandle.attach(proc)

    let stdoutBuf = ''
    let stderrBuf = ''
    let capturedFilePath: string | null = null
    let fallbackFilePath: string | null = null
    const stderrLines: string[] = []

    const handleLine = (rawLine: string, isStderr: boolean) => {
      const line = rawLine.trim()
      if (!line) return

      if (isStderr) {
        stderrLines.push(line)
        if (stderrLines.length > 60) stderrLines.shift()
      }

      if (line.startsWith(FILE_MARKER)) {
        const p = line.slice(FILE_MARKER.length).trim()
        if (p) capturedFilePath = p
        return
      }

      if (line.startsWith(PROGRESS_MARKER)) {
        const payload = line.slice(PROGRESS_MARKER.length)
        const parts = payload.split('|').map((s) => s.trim())
        const pctStr = (parts[0] || '').replace('%', '').trim()
        const speed = parts[1] || ''
        const eta = parts[2] || ''
        const pctNum = Number(pctStr)
        const pctVal = Number.isFinite(pctNum) ? Math.min(Math.max(pctNum / 100, 0), 1) : undefined
        onUpdate({
          status: 'downloading',
          progress: pctVal !== undefined ? 0.05 + pctVal * 0.85 : undefined,
          statusDetail:
            pctVal !== undefined
              ? t(`正在下载 ${(pctVal * 100).toFixed(1)}%`, `Downloading ${(pctVal * 100).toFixed(1)}%`)
              : t('正在下载...', 'Downloading...'),
          speedText: !speed || speed === 'Unknown B/s' || speed === 'N/A' ? '' : speed,
          etaText: !eta || eta === 'Unknown' || eta === 'N/A' ? '' : t(`剩余 ${eta}`, `ETA ${eta}`),
          usedProxy: displayedProxy,
        })
        return
      }

      if (line.includes('time=') && (line.includes('size=') || line.includes('bitrate='))) {
        const currentSec = extractFfmpegTimeSeconds(line)
        if (currentSec !== null) {
          const speedMatch = line.match(/speed=\s*([^\s]+)/)
          const speedStr = speedMatch?.[1] || ''
          let progressVal: number | undefined
          if (expectedDuration && expectedDuration > 0) {
            const ratio = Math.min(Math.max(currentSec / expectedDuration, 0), 1)
            progressVal = 0.08 + ratio * 0.82
          }
          onUpdate({
            status: 'downloading',
            progress: progressVal,
            statusDetail:
              expectedDuration && expectedDuration > 0
                ? t(
                    `正在精准截取 ${formatCompact(currentSec)} / ${formatCompact(expectedDuration)}`,
                    `Trimming ${formatCompact(currentSec)} / ${formatCompact(expectedDuration)}`
                  )
                : t(`正在流式截取 ${formatCompact(currentSec)}`, `Trimming ${formatCompact(currentSec)}`),
            speedText: !speedStr || speedStr === 'N/A' ? '' : t(`速度 ${speedStr}`, speedStr),
            etaText: '',
            usedProxy: displayedProxy,
          })
        }
        return
      }

      if (line.startsWith('[ExtractAudio] Destination: ')) {
        fallbackFilePath = line.slice('[ExtractAudio] Destination: '.length).trim()
        onUpdate({
          status: 'converting',
          progress: 0.93,
          statusDetail: t(`正在转换为 ${fmtMeta.shortLabel}...`, `Converting to ${fmtMeta.shortLabel}...`),
          speedText: '',
          etaText: '',
          logLine: line,
          usedProxy: displayedProxy,
        })
        return
      }

      if (line.startsWith('[Merger] Merging formats into "') && line.endsWith('"')) {
        fallbackFilePath = line.slice('[Merger] Merging formats into "'.length, -1)
        onUpdate({
          status: 'converting',
          progress: 0.94,
          statusDetail: t('正在封装 MP4 视频...', 'Muxing MP4 video...'),
          speedText: '',
          etaText: '',
          logLine: line,
          usedProxy: displayedProxy,
        })
        return
      }

      if (line.startsWith('[Metadata]')) {
        onUpdate({
          status: 'converting',
          progress: 0.96,
          statusDetail: t('正在写入歌曲元数据...', 'Embedding metadata...'),
          speedText: '',
          etaText: '',
          logLine: line,
          usedProxy: displayedProxy,
        })
        return
      }

      if (line.startsWith('[EmbedThumbnail]') || line.startsWith('[ThumbnailsConvertor]')) {
        onUpdate({
          status: 'converting',
          progress: 0.98,
          statusDetail: t('正在嵌入歌曲封面...', 'Embedding artwork...'),
          speedText: '',
          etaText: '',
          logLine: line,
          usedProxy: displayedProxy,
        })
        return
      }

      if (line.startsWith('[download] Destination: ')) {
        const dest = line.slice('[download] Destination: '.length).trim()
        if (!fallbackFilePath) fallbackFilePath = dest
        onUpdate({
          status: 'downloading',
          progress: 0.08,
          statusDetail: t('开始下载音频流...', 'Downloading audio stream...'),
          speedText: '',
          etaText: '',
          logLine: line,
          usedProxy: displayedProxy,
        })
        return
      }

      if (!isStderr || line.startsWith('ERROR:') || line.startsWith('WARNING:')) {
        onUpdate({ logLine: line })
      }
    }

    const flushBuffer = (chunk: string, isStderr: boolean) => {
      if (isStderr) {
        stderrBuf += chunk
        const parts = stderrBuf.split(/\r\n|\n|\r/)
        stderrBuf = parts.pop() || ''
        parts.forEach((p) => handleLine(p, true))
      } else {
        stdoutBuf += chunk
        const parts = stdoutBuf.split(/\r\n|\n|\r/)
        stdoutBuf = parts.pop() || ''
        parts.forEach((p) => handleLine(p, false))
      }
    }

    proc.stdout?.on('data', (buf: Buffer) => flushBuffer(buf.toString('utf-8'), false))
    proc.stderr?.on('data', (buf: Buffer) => flushBuffer(buf.toString('utf-8'), true))

    proc.on('error', (err) => reject(err))
    proc.on('close', (code) => {
      if (stdoutBuf.trim()) handleLine(stdoutBuf, false)
      if (stderrBuf.trim()) handleLine(stderrBuf, true)

      if (cancelHandle.cancelled) {
        reject(new Error(t('任务已取消', 'Cancelled')))
        return
      }
      if (code !== 0) {
        reject(new Error(extractMeaningfulError(stderrLines.join('\n'), languagePref)))
        return
      }
      const rawFinalPath = capturedFilePath || fallbackFilePath
      if (rawFinalPath) {
        if (!fmtMeta.isVideo && (request.enableFadeInOut || fmtMeta.isRingtone) && fs.existsSync(rawFinalPath)) {
          onUpdate({
            status: 'converting',
            progress: 0.99,
            statusDetail: fmtMeta.isRingtone
              ? t('正在生成 iPhone 铃声 (.m4r)...', 'Creating iPhone ringtone (.m4r)...')
              : t('正在处理音频淡入淡出...', 'Applying smooth fade in/out...'),
            speedText: '',
            etaText: '',
            usedProxy: displayedProxy,
          })
          postProcessAudio(rawFinalPath, request, ffmpegPath, envInfo.ffprobe.path, expectedDuration)
            .then((processed) => resolve({ outputFilePath: processed, usedProxy: displayedProxy }))
            .catch(() => resolve({ outputFilePath: rawFinalPath, usedProxy: displayedProxy }))
        } else {
          resolve({ outputFilePath: rawFinalPath, usedProxy: displayedProxy })
        }
      } else {
        reject(new Error(t('下载已结束，但未能定位输出文件。', 'Download finished, but output file could not be located.')))
      }
    })
  })
}

export async function executeDownload(
  request: DownloadRequest,
  settings: AppSettings,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle,
  onUpdate: (u: DownloadProgressUpdate) => void
): Promise<DownloadResult> {
  const t = (zh: string, en: string) => tr(settings.language, zh, en)
  if (!envInfo.ytDlp.path) throw new Error(t('未找到 yt-dlp 引擎', 'yt-dlp engine not found'))
  if (!envInfo.ffmpeg.path) throw new Error(t('未找到 ffmpeg 引擎', 'ffmpeg engine not found'))

  fs.mkdirSync(request.outputDirectoryPath, { recursive: true })
  const ffmpegDir = path.dirname(envInfo.ffmpeg.path)
  const primaryProxy = await resolvePrimaryProxy(settings.proxyMode, settings.manualProxyURL)

  try {
    return await runDownloadAttempt(
      envInfo.ytDlp.path,
      envInfo.ffmpeg.path,
      ffmpegDir,
      request,
      primaryProxy,
      settings.cookieBrowser || 'none',
      settings.language,
      envInfo,
      cancelHandle,
      onUpdate
    )
  } catch (err) {
    if (cancelHandle.cancelled) throw err
    const msg = err instanceof Error ? err.message : String(err)
    if (settings.proxyMode === 'fallback' && isLikelyNetworkError(msg)) {
      const snap = await detectSystemProxy()
      if (snap.preferredURL) {
        onUpdate({
          status: 'preparing',
          progress: 0.02,
          statusDetail: t(`直连失败，自动切换系统代理 ${snap.preferredURL} 重试...`, `Direct failed, retrying via ${snap.preferredURL}...`),
          speedText: '',
          etaText: '',
          logLine: `[TuneDrop] ${t(`直连失败，正在通过系统代理 ${snap.preferredURL} 自动重试...`, `Direct failed, retrying via proxy ${snap.preferredURL}...`)}`,
          usedProxy: snap.preferredURL,
        })
        return await runDownloadAttempt(
          envInfo.ytDlp.path,
          envInfo.ffmpeg.path,
          ffmpegDir,
          request,
          snap.preferredURL,
          settings.cookieBrowser || 'none',
          settings.language,
          envInfo,
          cancelHandle,
          onUpdate
        )
      }
    }
    throw err
  }
}
