import fs from 'node:fs'
import path from 'node:path'
import crypto from 'node:crypto'
import { execFile } from 'node:child_process'
import { Readable } from 'node:stream'
import {
  app,
  BrowserWindow,
  clipboard,
  dialog,
  ipcMain,
  net,
  protocol,
  shell,
} from 'electron'
import {
  MEDIA_FORMAT_META,
  resolveIsEnglish,
  type AppSettings,
  type DownloadRequest,
  type DownloadTaskItem,
  type EnvironmentInfo,
  type HistoryItem,
  type MediaFormat,
  type SearchSource,
  type SystemProxySnapshot,
} from '../shared/types'
import { inspectEnvironment, updateYtDlpStandalone } from './services/environment'
import { detectSystemProxy } from './services/proxy'
import {
  loadHistory,
  loadSettings,
  saveHistory,
  saveSettings,
  statFileSize,
} from './services/persistence'
import {
  executeDownload,
  fetchMetadata,
  ProcessCancelHandle,
} from './services/ytdlp'
import { exportSidecarLRC, fetchTrackLyrics, searchLyricsManually } from './services/lyrics'
import { resolvePreviewStream, searchSongs } from './services/search'

protocol.registerSchemesAsPrivileged([
  {
    scheme: 'tunedrop-media',
    privileges: {
      standard: true,
      secure: true,
      supportFetchAPI: true,
      stream: true,
      corsEnabled: true,
    },
  },
])

let mainWindow: BrowserWindow | null = null
let settings: AppSettings = loadSettings()
let history: HistoryItem[] = loadHistory()
let tasks: DownloadTaskItem[] = []
let envInfo: EnvironmentInfo = {
  ytDlp: { name: 'yt-dlp', path: null, version: null, bundled: false },
  ffmpeg: { name: 'ffmpeg', path: null, version: null, bundled: false },
  ffprobe: { name: 'ffprobe', path: null, version: null, bundled: false },
  isReady: false,
  platform: process.platform,
}
let proxySnapshot: SystemProxySnapshot = { preferredURL: null, source: 'Direct' }

let activeParseHandle: ProcessCancelHandle | null = null
let activeSearchHandle: ProcessCancelHandle | null = null
let activePreviewHandle: ProcessCancelHandle | null = null
const activeTaskHandles = new Map<string, ProcessCancelHandle>()
let runningCount = 0

function tMain(zh: string, en: string): string {
  return resolveIsEnglish(settings.language, app.getLocale()) ? en : zh
}

function broadcastTasks() {
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send('tasks:updated', tasks)
  }
}

function broadcastHistory() {
  if (mainWindow && !mainWindow.isDestroyed()) {
    mainWindow.webContents.send('history:updated', history)
  }
}

function pumpDownloadQueue() {
  const maxConcurrent = Math.max(1, Math.min(4, settings.maxConcurrentDownloads || 2))
  while (runningCount < maxConcurrent) {
    const nextTask = tasks.find((t) => t.status === 'queued')
    if (!nextTask) break
    startTask(nextTask.id)
  }
}

function startTask(taskId: string) {
  const task = tasks.find((t) => t.id === taskId)
  if (!task || task.status !== 'queued') return

  runningCount += 1
  const cancelHandle = new ProcessCancelHandle()
  activeTaskHandles.set(taskId, cancelHandle)

  task.status = 'preparing'
  task.progress = 0.02
  task.statusDetail = tMain('正在初始化引擎...', 'Initializing engine...')
  task.errorMessage = undefined
  broadcastTasks()

  executeDownload(task.request, settings, envInfo, cancelHandle, (update) => {
    const current = tasks.find((t) => t.id === taskId)
    if (!current) return
    if (update.status) current.status = update.status
    if (update.progress !== undefined) current.progress = update.progress
    if (update.statusDetail !== undefined) current.statusDetail = update.statusDetail
    if (update.speedText !== undefined) current.speedText = update.speedText
    if (update.etaText !== undefined) current.etaText = update.etaText
    if (update.usedProxy !== undefined) current.usedProxy = update.usedProxy
    if (update.logLine) {
      current.logLines.push(update.logLine)
      if (current.logLines.length > 180) current.logLines.shift()
    }
    broadcastTasks()
  })
    .then((result) => {
      const current = tasks.find((t) => t.id === taskId)
      if (!current) return
      current.status = 'completed'
      current.progress = 1
      current.statusDetail = tMain('刻录完成', 'Completed')
      current.speedText = ''
      current.etaText = ''
      current.outputFilePath = result.outputFilePath
      current.usedProxy = result.usedProxy
      current.completedAt = new Date().toISOString()

      // Record into music library history
      const fileExists = fs.existsSync(result.outputFilePath)
      const histItem: HistoryItem = {
        id: crypto.randomUUID(),
        title:
          current.title && current.title !== current.request.url
            ? current.title
            : path.basename(result.outputFilePath, path.extname(result.outputFilePath)),
        uploader: current.uploader,
        sourceURL: current.request.url,
        thumbnailURL: current.thumbnailURL,
        filePath: result.outputFilePath,
        format: current.request.format,
        durationSeconds:
          current.request.clipRange &&
          current.request.clipRange.endSeconds - current.request.clipRange.startSeconds > 0.2
            ? current.request.clipRange.endSeconds - current.request.clipRange.startSeconds
            : current.request.durationHint,
        fileSizeBytes: statFileSize(result.outputFilePath),
        clipRange: current.request.clipRange,
        downloadedAt: new Date().toISOString(),
        fileExists,
      }
      history = saveHistory([histItem, ...history.filter((h) => h.filePath !== result.outputFilePath)])
      broadcastHistory()
      broadcastTasks()

      // Optional automatic synced .lrc sidecar lyrics export
      const fmtMeta = MEDIA_FORMAT_META[current.request.format]
      const shouldSaveLrc = current.request.saveLyricsFile ?? settings.saveLyricsFile
      if (shouldSaveLrc && fileExists && fmtMeta && !fmtMeta.isVideo && !fmtMeta.isRingtone) {
        exportSidecarLRC(
          result.outputFilePath,
          histItem.title,
          histItem.uploader,
          histItem.durationSeconds
        ).catch(() => {})
      }
    })
    .catch((err) => {
      const current = tasks.find((t) => t.id === taskId)
      if (!current) return
      if (cancelHandle.cancelled) {
        current.status = 'cancelled'
        current.statusDetail = tMain('已取消', 'Cancelled')
      } else {
        current.status = 'failed'
        current.statusDetail = tMain('下载失败', 'Failed')
        current.errorMessage = err instanceof Error ? err.message : String(err)
      }
      current.speedText = ''
      current.etaText = ''
      broadcastTasks()
    })
    .finally(() => {
      activeTaskHandles.delete(taskId)
      runningCount = Math.max(0, runningCount - 1)
      pumpDownloadQueue()
    })
}

function getMimeType(filePath: string): string {
  const ext = path.extname(filePath).toLowerCase()
  switch (ext) {
    case '.mp3':
      return 'audio/mpeg'
    case '.m4a':
    case '.m4r':
    case '.aac':
      return 'audio/mp4'
    case '.flac':
      return 'audio/flac'
    case '.wav':
      return 'audio/wav'
    case '.ogg':
    case '.opus':
      return 'audio/ogg'
    case '.mp4':
      return 'video/mp4'
    case '.webm':
      return 'video/webm'
    default:
      return 'application/octet-stream'
  }
}

const embeddedCoverCache = new Map<string, Buffer | null>()

function extractEmbeddedCover(filePath: string): Promise<Buffer | null> {
  if (embeddedCoverCache.has(filePath)) {
    return Promise.resolve(embeddedCoverCache.get(filePath) || null)
  }
  const ffmpegPath = envInfo.ffmpeg.path
  if (!ffmpegPath || !fs.existsSync(filePath)) {
    return Promise.resolve(null)
  }
  return new Promise((resolve) => {
    execFile(
      ffmpegPath,
      ['-v', 'error', '-i', filePath, '-an', '-vcodec', 'mjpeg', '-frames:v', '1', '-f', 'image2pipe', '-'],
      { windowsHide: true, encoding: 'buffer', maxBuffer: 12 * 1024 * 1024, timeout: 6000 },
      (err, stdout) => {
        if (err || !stdout || stdout.length < 128) {
          embeddedCoverCache.set(filePath, null)
          resolve(null)
          return
        }
        embeddedCoverCache.set(filePath, stdout)
        resolve(stdout)
      }
    )
  })
}

function registerLocalMediaProtocol() {
  protocol.handle('tunedrop-media', async (request) => {
    try {
      const url = new URL(request.url)

      // Local embedded audio cover art (instant, offline, falls back cleanly to remote URL proxy!)
      if (url.hostname === 'cover') {
        const localPath = url.searchParams.get('path') || ''
        const fallbackURL = (url.searchParams.get('fallback') || '').trim()
        if (localPath && fs.existsSync(localPath)) {
          const buf = await extractEmbeddedCover(localPath)
          if (buf) {
            return new Response(new Uint8Array(buf), {
              status: 200,
              headers: {
                'Content-Type': 'image/jpeg',
                'Access-Control-Allow-Origin': '*',
                'Cache-Control': 'public, max-age=86400',
              },
            })
          }
        }
        if (fallbackURL) {
          let target = fallbackURL
          if (target.startsWith('//')) target = `https:${target}`
          else if (/^http:\/\//i.test(target)) target = `https://${target.slice(7)}`
          const headers: Record<string, string> = {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          }
          if (/hdslb\.com|bilibili\.com/i.test(target)) {
            headers.Referer = 'https://www.bilibili.com/'
          }
          const resp = await fetch(target, { headers })
          if (resp.ok) {
            const buf = await resp.arrayBuffer()
            return new Response(buf, {
              status: 200,
              headers: {
                'Content-Type': resp.headers.get('content-type') || 'image/jpeg',
                'Access-Control-Allow-Origin': '*',
                'Cache-Control': 'public, max-age=86400',
              },
            })
          }
        }
        return new Response('Cover not found', { status: 404 })
      }

      // Online audio stream preview proxy: forwards Range + Referer + UA and uses Chromium/Windows system proxy via net.fetch!
      if (url.hostname === 'stream') {
        const target = (url.searchParams.get('url') || '').trim()
        if (!target) return new Response('Missing stream url', { status: 400 })
        const referer = url.searchParams.get('referer') || ''
        const ua =
          url.searchParams.get('ua') ||
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
        const headers: Record<string, string> = { 'User-Agent': ua }
        if (referer) headers.Referer = referer
        const range = request.headers.get('range')
        if (range) headers.Range = range

        const isDomesticBili = /bilivideo\.com|bilibili\.com|akamaized/i.test(target) && /bili/i.test(target)
        const upstream = isDomesticBili
          ? await fetch(target, { headers })
          : await net.fetch(target, { headers })
        const resHeaders = new Headers()
        const passKeys = ['content-type', 'content-length', 'content-range', 'accept-ranges']
        for (const k of passKeys) {
          const v = upstream.headers.get(k)
          if (v) resHeaders.set(k, v)
        }
        resHeaders.set('Access-Control-Allow-Origin', '*')
        return new Response(upstream.body, {
          status: upstream.status,
          headers: resHeaders,
        })
      }

      // Artwork image proxy: upgrades http->https, sets Bilibili Referer, adds CORS header for Canvas spinning vinyl!
      if (url.hostname === 'image') {
        let target = (url.searchParams.get('url') || '').trim()
        if (!target) return new Response('Missing url', { status: 400 })
        if (target.startsWith('//')) target = `https:${target}`
        else if (/^http:\/\//i.test(target)) target = `https://${target.slice(7)}`
        const headers: Record<string, string> = {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        }
        if (/hdslb\.com|bilibili\.com/i.test(target)) {
          headers.Referer = 'https://www.bilibili.com/'
        }
        const resp = await fetch(target, { headers })
        if (!resp.ok) return new Response('Upstream error', { status: resp.status })
        const buf = await resp.arrayBuffer()
        return new Response(buf, {
          status: 200,
          headers: {
            'Content-Type': resp.headers.get('content-type') || 'image/jpeg',
            'Access-Control-Allow-Origin': '*',
            'Cache-Control': 'public, max-age=86400',
          },
        })
      }

      const filePath = url.searchParams.get('path')
      if (!filePath || !fs.existsSync(filePath)) {
        return new Response('File not found', { status: 404 })
      }
      const stat = fs.statSync(filePath)
      const fileSize = stat.size
      const contentType = getMimeType(filePath)
      const rangeHeader = request.headers.get('range')

      if (rangeHeader) {
        const match = /bytes=(\d*)-(\d*)/.exec(rangeHeader)
        const start = match?.[1] ? parseInt(match[1], 10) : 0
        const end = match?.[2] ? Math.min(parseInt(match[2], 10), fileSize - 1) : fileSize - 1
        const chunkSize = end - start + 1
        const nodeStream = fs.createReadStream(filePath, { start, end })
        const webStream = Readable.toWeb(nodeStream) as ReadableStream
        return new Response(webStream, {
          status: 206,
          headers: {
            'Content-Range': `bytes ${start}-${end}/${fileSize}`,
            'Accept-Ranges': 'bytes',
            'Content-Length': String(chunkSize),
            'Content-Type': contentType,
          },
        })
      }

      const nodeStream = fs.createReadStream(filePath)
      const webStream = Readable.toWeb(nodeStream) as ReadableStream
      return new Response(webStream, {
        status: 200,
        headers: {
          'Accept-Ranges': 'bytes',
          'Content-Length': String(fileSize),
          'Content-Type': contentType,
        },
      })
    } catch {
      return new Response('Media read error', { status: 500 })
    }
  })
}

function createWindow() {
  const iconPath = path.join(app.getAppPath(), 'build', 'icon.png')
  mainWindow = new BrowserWindow({
    width: 1120,
    height: 720,
    minWidth: 960,
    minHeight: 620,
    frame: false,
    titleBarStyle: process.platform === 'darwin' ? 'hiddenInset' : 'hidden',
    trafficLightPosition: process.platform === 'darwin' ? { x: 16, y: 18 } : undefined,
    backgroundColor: '#e4e3df',
    show: false,
    icon: fs.existsSync(iconPath) ? iconPath : undefined,
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
      webSecurity: true,
    },
  })

  mainWindow.once('ready-to-show', () => {
    mainWindow?.show()
  })

  mainWindow.on('maximize', () => {
    mainWindow?.webContents.send('window:maximized-changed', true)
  })
  mainWindow.on('unmaximize', () => {
    mainWindow?.webContents.send('window:maximized-changed', false)
  })

  if (process.env.VITE_DEV_SERVER_URL) {
    mainWindow.loadURL(process.env.VITE_DEV_SERVER_URL)
  } else {
    mainWindow.loadFile(path.join(app.getAppPath(), 'dist', 'index.html'))
  }
}

const LOCAL_AUDIO_EXTENSIONS = new Set([
  '.mp3',
  '.m4a',
  '.flac',
  '.wav',
  '.m4r',
  '.aac',
  '.ogg',
  '.opus',
  '.mp4',
])

function inferMediaFormatFromExt(ext: string): MediaFormat {
  switch (ext.toLowerCase()) {
    case '.mp3':
      return 'mp3'
    case '.m4a':
    case '.aac':
      return 'm4a'
    case '.flac':
      return 'flac'
    case '.wav':
      return 'wav'
    case '.m4r':
      return 'm4r'
    case '.mp4':
      return 'mp4'
    default:
      return 'mp3'
  }
}

function collectAudioFilesRecursive(inputPaths: string[], maxDepth = 5): string[] {
  const out: string[] = []
  const seen = new Set<string>()

  const walk = (p: string, depth: number) => {
    if (!p || depth > maxDepth) return
    let stat: fs.Stats
    try {
      stat = fs.statSync(p)
    } catch {
      return
    }
    if (stat.isDirectory()) {
      try {
        const entries = fs.readdirSync(p, { withFileTypes: true })
        for (const entry of entries) {
          if (entry.name.startsWith('.')) continue
          walk(path.join(p, entry.name), depth + 1)
        }
      } catch {
        // ignore unreadable directories
      }
      return
    }
    if (stat.isFile()) {
      const ext = path.extname(p).toLowerCase()
      if (!LOCAL_AUDIO_EXTENSIONS.has(ext)) return
      const resolved = path.resolve(p)
      if (!seen.has(resolved)) {
        seen.add(resolved)
        out.push(resolved)
      }
    }
  }

  for (const raw of inputPaths) {
    walk(raw, 0)
  }
  return out
}

function probeLocalAudioMeta(
  filePath: string
): Promise<{ duration?: number; title?: string; artist?: string }> {
  const ffprobePath = envInfo.ffprobe.path
  if (!ffprobePath) return Promise.resolve({})
  return new Promise((resolve) => {
    execFile(
      ffprobePath,
      [
        '-v',
        'error',
        '-show_entries',
        'format=duration:format_tags=title,artist',
        '-of',
        'json',
        filePath,
      ],
      { windowsHide: true, timeout: 4500, maxBuffer: 512 * 1024 },
      (err, stdout) => {
        if (err || !stdout) {
          resolve({})
          return
        }
        try {
          const parsed = JSON.parse(stdout) as {
            format?: {
              duration?: string
              tags?: Record<string, string>
            }
          }
          const durRaw = Number(parsed.format?.duration)
          const duration = Number.isFinite(durRaw) && durRaw > 0 ? durRaw : undefined
          const tags = parsed.format?.tags || {}
          const title = (tags.title || tags.TITLE || '').trim() || undefined
          const artist = (tags.artist || tags.ARTIST || '').trim() || undefined
          resolve({ duration, title, artist })
        } catch {
          resolve({})
        }
      }
    )
  })
}

async function importLocalAudioPaths(
  rawPaths: string[]
): Promise<{ importedCount: number; firstPath?: string; history: HistoryItem[] }> {
  const files = collectAudioFilesRecursive(rawPaths)
  if (files.length === 0) {
    return { importedCount: 0, history }
  }
  if (!envInfo.ffprobe.path) {
    envInfo = await inspectEnvironment()
  }

  const existingByPath = new Set(history.map((h) => path.resolve(h.filePath).toLowerCase()))
  const toImport = files.filter((f) => !existingByPath.has(f.toLowerCase()))

  const newItems: HistoryItem[] = []
  const concurrency = 6
  for (let i = 0; i < toImport.length; i += concurrency) {
    const batch = toImport.slice(i, i + concurrency)
    const results = await Promise.all(
      batch.map(async (filePath) => {
        const meta = await probeLocalAudioMeta(filePath)
        const ext = path.extname(filePath)
        const baseName = path.basename(filePath, ext)
        return {
          id: crypto.randomUUID(),
          title: meta.title || baseName,
          uploader: meta.artist || tMain('本地音乐', 'Local Music'),
          sourceURL: `local://${encodeURIComponent(filePath)}`,
          filePath,
          format: inferMediaFormatFromExt(ext),
          durationSeconds: meta.duration,
          fileSizeBytes: statFileSize(filePath),
          downloadedAt: new Date().toISOString(),
          fileExists: true,
        } satisfies HistoryItem
      })
    )
    newItems.push(...results)
  }

  if (newItems.length > 0) {
    history = saveHistory([...newItems, ...history])
    broadcastHistory()
  }

  return {
    importedCount: newItems.length,
    firstPath: files[0],
    history,
  }
}

function registerIpcHandlers() {
  ipcMain.handle('window:minimize', () => {
    mainWindow?.minimize()
  })
  ipcMain.handle('window:toggle-maximize', () => {
    if (!mainWindow) return false
    if (mainWindow.isMaximized()) {
      mainWindow.unmaximize()
      return false
    }
    mainWindow.maximize()
    return true
  })
  ipcMain.handle('window:close', () => {
    mainWindow?.close()
  })

  ipcMain.handle('app:get-initial-state', async () => {
    history = loadHistory()
    const [freshEnv, freshProxy] = await Promise.all([
      inspectEnvironment(),
      detectSystemProxy(),
    ])
    envInfo = freshEnv
    proxySnapshot = freshProxy
    return {
      settings,
      history,
      tasks,
      envInfo,
      proxySnapshot,
    }
  })

  ipcMain.handle('env:refresh', async () => {
    envInfo = await inspectEnvironment()
    return envInfo
  })

  ipcMain.handle('env:update-ytdlp', async () => {
    const res = await updateYtDlpStandalone(settings.language)
    envInfo = res.envInfo
    return res
  })

  ipcMain.handle('library:import-dialog', async (_e, mode: 'files' | 'folder' = 'files') => {
    if (!mainWindow) return { importedCount: 0, history }
    const isFolder = mode === 'folder'
    const res = await dialog.showOpenDialog(mainWindow, {
      title: isFolder
        ? tMain('选择本地音乐文件夹', 'Select Local Music Folder')
        : tMain('选择本地音频文件', 'Select Local Audio Files'),
      properties: isFolder
        ? ['openDirectory', 'multiSelections']
        : ['openFile', 'multiSelections'],
      filters: isFolder
        ? undefined
        : [
            {
              name: tMain('音频与媒体文件', 'Audio & Media Files'),
              extensions: ['mp3', 'm4a', 'flac', 'wav', 'm4r', 'aac', 'ogg', 'opus', 'mp4'],
            },
            { name: tMain('所有文件', 'All Files'), extensions: ['*'] },
          ],
    })
    if (res.canceled || res.filePaths.length === 0) {
      return { importedCount: 0, history }
    }
    return importLocalAudioPaths(res.filePaths)
  })

  ipcMain.handle('library:import-paths', async (_e, rawPaths: string[]) => {
    if (!Array.isArray(rawPaths) || rawPaths.length === 0) {
      return { importedCount: 0, history }
    }
    return importLocalAudioPaths(rawPaths)
  })

  ipcMain.handle('proxy:refresh', async () => {
    proxySnapshot = await detectSystemProxy()
    return proxySnapshot
  })

  ipcMain.handle('settings:save', (_e, next: AppSettings) => {
    settings = saveSettings(next)
    pumpDownloadQueue()
    return settings
  })

  ipcMain.handle('dialog:choose-folder', async (_e, currentPath?: string) => {
    if (!mainWindow) return null
    const res = await dialog.showOpenDialog(mainWindow, {
      title: tMain('选择保存位置', 'Choose Output Folder'),
      defaultPath: currentPath || settings.outputDirectoryPath,
      properties: ['openDirectory', 'createDirectory'],
    })
    if (res.canceled || res.filePaths.length === 0) return null
    return res.filePaths[0]
  })

  ipcMain.handle('clipboard:read-text', () => clipboard.readText() || '')

  ipcMain.handle('shell:reveal', (_e, filePath: string) => {
    if (fs.existsSync(filePath)) {
      shell.showItemInFolder(filePath)
    } else {
      const dir = path.dirname(filePath)
      if (fs.existsSync(dir)) shell.openPath(dir)
    }
  })

  ipcMain.handle('shell:open-external', (_e, url: string) => {
    if (/^https?:\/\//i.test(url)) shell.openExternal(url)
  })

  ipcMain.handle('history:delete', (_e, id: string) => {
    history = saveHistory(history.filter((h) => h.id !== id))
    broadcastHistory()
    return history
  })

  ipcMain.handle('history:clear', () => {
    history = saveHistory([])
    broadcastHistory()
    return history
  })

  ipcMain.handle(
    'media:parse',
    async (_e, payload: { url: string; allowPlaylist: boolean }) => {
      activeParseHandle?.cancel()
      const handle = new ProcessCancelHandle()
      activeParseHandle = handle
      if (!envInfo.ytDlp.path) {
        envInfo = await inspectEnvironment()
      }
      try {
        return await fetchMetadata(
          payload.url,
          payload.allowPlaylist,
          settings,
          envInfo,
          handle
        )
      } finally {
        if (activeParseHandle === handle) activeParseHandle = null
      }
    }
  )

  ipcMain.handle('media:cancel-parse', () => {
    activeParseHandle?.cancel()
    activeParseHandle = null
  })

  ipcMain.handle('download:enqueue', (_e, request: DownloadRequest) => {
    const item: DownloadTaskItem = {
      id: crypto.randomUUID(),
      request,
      title: request.titleHint || request.url,
      uploader: request.uploaderHint || '',
      thumbnailURL: request.thumbnailURL,
      status: 'queued',
      progress: 0,
      statusDetail: tMain('等待开始...', 'Waiting to start...'),
      speedText: '',
      etaText: '',
      logLines: [],
      createdAt: new Date().toISOString(),
    }
    tasks = [item, ...tasks]
    broadcastTasks()
    pumpDownloadQueue()
    return item
  })

  ipcMain.handle('download:cancel', (_e, taskId: string) => {
    const handle = activeTaskHandles.get(taskId)
    if (handle) {
      handle.cancel()
    } else {
      const task = tasks.find((t) => t.id === taskId)
      if (task && task.status === 'queued') {
        task.status = 'cancelled'
        task.statusDetail = tMain('已取消', 'Cancelled')
        broadcastTasks()
      }
    }
  })

  ipcMain.handle('download:retry', (_e, taskId: string) => {
    const task = tasks.find((t) => t.id === taskId)
    if (!task) return
    task.status = 'queued'
    task.progress = 0
    task.statusDetail = tMain('等待重新开始...', 'Retrying...')
    task.errorMessage = undefined
    task.speedText = ''
    task.etaText = ''
    broadcastTasks()
    pumpDownloadQueue()
  })

  ipcMain.handle('download:remove', (_e, taskId: string) => {
    activeTaskHandles.get(taskId)?.cancel()
    tasks = tasks.filter((t) => t.id !== taskId)
    broadcastTasks()
  })

  ipcMain.handle('download:clear-finished', () => {
    tasks = tasks.filter((t) =>
      ['queued', 'preparing', 'downloading', 'converting'].includes(t.status)
    )
    broadcastTasks()
  })

  ipcMain.handle(
    'lyrics:fetch',
    (_e, payload: { filePath?: string; title: string; artistHint?: string; duration?: number }) =>
      fetchTrackLyrics(payload)
  )

  ipcMain.handle(
    'lyrics:manual-search',
    (_e, payload: { query: string; filePath?: string; duration?: number }) =>
      searchLyricsManually(payload)
  )

  ipcMain.handle(
    'search:songs',
    async (_e, payload: { query: string; source: SearchSource; limit?: number }) => {
      activeSearchHandle?.cancel()
      const handle = new ProcessCancelHandle()
      activeSearchHandle = handle
      if (!envInfo.ytDlp.path) envInfo = await inspectEnvironment()
      try {
        return await searchSongs(
          payload.query,
          payload.source,
          payload.limit ?? 8,
          settings,
          envInfo,
          handle
        )
      } finally {
        if (activeSearchHandle === handle) activeSearchHandle = null
      }
    }
  )

  ipcMain.handle('search:cancel', () => {
    activeSearchHandle?.cancel()
    activeSearchHandle = null
  })

  ipcMain.handle('search:resolve-preview', async (_e, targetURL: string) => {
    activePreviewHandle?.cancel()
    const handle = new ProcessCancelHandle()
    activePreviewHandle = handle
    if (!envInfo.ytDlp.path) envInfo = await inspectEnvironment()
    try {
      return await resolvePreviewStream(targetURL, settings, envInfo, handle)
    } finally {
      if (activePreviewHandle === handle) activePreviewHandle = null
    }
  })
}

const gotSingleInstanceLock = app.requestSingleInstanceLock()
if (!gotSingleInstanceLock) {
  app.quit()
} else {
  app.on('second-instance', () => {
    if (mainWindow) {
      if (mainWindow.isMinimized()) mainWindow.restore()
      mainWindow.focus()
    }
  })

  app.whenReady().then(() => {
    registerLocalMediaProtocol()
    registerIpcHandlers()
    createWindow()

    app.on('activate', () => {
      if (BrowserWindow.getAllWindows().length === 0) createWindow()
    })
  })

  app.on('window-all-closed', () => {
    activeParseHandle?.cancel()
    activeTaskHandles.forEach((h) => h.cancel())
    if (process.platform !== 'darwin') {
      app.quit()
    }
  })
}
