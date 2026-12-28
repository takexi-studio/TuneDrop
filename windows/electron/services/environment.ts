import fs from 'node:fs'
import path from 'node:path'
import { execFile } from 'node:child_process'
import { app, net } from 'electron'
import { resolveIsEnglish, type AppLanguage, type EnvironmentInfo, type ToolStatus } from '../../shared/types'

export function getUserManagedBinDir(): string {
  const dir = path.join(app.getPath('userData'), 'TuneDropData', 'bin')
  fs.mkdirSync(dir, { recursive: true })
  return dir
}

function getBundledBinDir(): string {
  if (app.isPackaged) {
    return path.join(process.resourcesPath, 'bin')
  }
  const sub = process.platform === 'win32' ? 'win' : 'mac'
  return path.resolve(app.getAppPath(), 'resources', 'bin', sub)
}

function getExecutableName(base: string): string {
  return process.platform === 'win32' ? `${base}.exe` : base
}

function locateBinary(baseName: string): { path: string | null; bundled: boolean } {
  const exeName = getExecutableName(baseName)

  // Priority 1: User self-updated binary in AppData
  const userUpdatedPath = path.join(getUserManagedBinDir(), exeName)
  if (fs.existsSync(userUpdatedPath)) {
    return { path: userUpdatedPath, bundled: true }
  }

  // Priority 2: Bundled binary inside app resources
  const bundledPath = path.join(getBundledBinDir(), exeName)
  if (fs.existsSync(bundledPath)) {
    return { path: bundledPath, bundled: true }
  }

  // Priority 3: System PATH fallback
  const searchDirs: string[] = []
  if (process.env.PATH) {
    searchDirs.push(...process.env.PATH.split(path.delimiter))
  }
  if (process.platform === 'darwin') {
    searchDirs.push('/opt/homebrew/bin', '/usr/local/bin')
  } else if (process.platform === 'win32') {
    const localAppData = process.env.LOCALAPPDATA || ''
    if (localAppData) {
      searchDirs.push(path.join(localAppData, 'Microsoft', 'WinGet', 'Links'))
    }
    searchDirs.push('C:\\ProgramData\\chocolatey\\bin')
  }

  for (const dir of searchDirs) {
    if (!dir) continue
    const candidate = path.join(dir, exeName)
    if (fs.existsSync(candidate)) {
      return { path: candidate, bundled: false }
    }
  }
  return { path: null, bundled: false }
}

function queryVersion(binPath: string, args: string[]): Promise<string | null> {
  return new Promise((resolve) => {
    execFile(binPath, args, { windowsHide: true, timeout: 6000 }, (err, stdout) => {
      if (err || !stdout) {
        resolve(null)
        return
      }
      const firstLine = stdout.split(/\r?\n/).find((l) => l.trim().length > 0) || ''
      const cleaned = firstLine
        .replace(/^ffmpeg version\s+/i, '')
        .replace(/^ffprobe version\s+/i, '')
        .split(' ')[0]
        .trim()
      resolve(cleaned || firstLine.trim())
    })
  })
}

async function inspectTool(baseName: string, versionArgs: string[]): Promise<ToolStatus> {
  const found = locateBinary(baseName)
  if (!found.path) {
    return { name: baseName, path: null, version: null, bundled: false }
  }
  const version = await queryVersion(found.path, versionArgs)
  return {
    name: baseName,
    path: found.path,
    version,
    bundled: found.bundled,
  }
}

export async function inspectEnvironment(): Promise<EnvironmentInfo> {
  const [ytDlp, ffmpeg, ffprobe] = await Promise.all([
    inspectTool('yt-dlp', ['--version']),
    inspectTool('ffmpeg', ['-version']),
    inspectTool('ffprobe', ['-version']),
  ])

  return {
    ytDlp,
    ffmpeg,
    ffprobe,
    isReady: Boolean(ytDlp.path && ffmpeg.path),
    platform: process.platform,
  }
}

export function getAugmentedEnv(envInfo?: EnvironmentInfo): NodeJS.ProcessEnv {
  const env: NodeJS.ProcessEnv = { ...process.env, PYTHONIOENCODING: 'utf-8' }
  const extraDirs: string[] = [getUserManagedBinDir()]
  const bundledDir = getBundledBinDir()
  if (fs.existsSync(bundledDir)) extraDirs.push(bundledDir)
  if (envInfo?.ffmpeg.path) extraDirs.push(path.dirname(envInfo.ffmpeg.path))
  if (process.platform === 'darwin') {
    extraDirs.push('/opt/homebrew/bin', '/usr/local/bin')
  }
  env.PATH = [...extraDirs, env.PATH || ''].filter(Boolean).join(path.delimiter)
  return env
}

/**
 * One-click standalone online yt-dlp updater (works without Python/winget/brew!).
 * Uses Electron's net.fetch so it automatically respects Windows/macOS system proxy.
 */
export async function updateYtDlpStandalone(languagePref?: AppLanguage): Promise<{
  ok: boolean
  message: string
  envInfo: EnvironmentInfo
}> {
  const isEn = resolveIsEnglish(languagePref, app.getLocale())
  const t = (zh: string, en: string) => (isEn ? en : zh)
  const assetName = process.platform === 'win32' ? 'yt-dlp.exe' : 'yt-dlp_macos'
  const targetName = getExecutableName('yt-dlp')
  const targetPath = path.join(getUserManagedBinDir(), targetName)
  const tempPath = `${targetPath}.tmp`

  const urls = [
    `https://github.com/yt-dlp/yt-dlp/releases/latest/download/${assetName}`,
    `https://ghfast.top/https://github.com/yt-dlp/yt-dlp/releases/latest/download/${assetName}`,
  ]

  let lastErr = t('网络连接失败', 'Network error')
  for (const url of urls) {
    try {
      const resp = await net.fetch(url, {
        headers: { 'User-Agent': 'TuneDrop/3.0' },
      })
      if (!resp.ok) {
        lastErr = `HTTP ${resp.status}`
        continue
      }
      const buf = Buffer.from(await resp.arrayBuffer())
      if (buf.length < 5 * 1024 * 1024) {
        lastErr = t('下载文件不完整', 'Incomplete download')
        continue
      }
      fs.writeFileSync(tempPath, buf)
      if (process.platform !== 'win32') {
        fs.chmodSync(tempPath, 0o755)
      }
      fs.renameSync(tempPath, targetPath)
      const version = await queryVersion(targetPath, ['--version'])
      const freshEnv = await inspectEnvironment()
      return {
        ok: true,
        message: t(
          `核心引擎 yt-dlp 已更新至 ${version || '最新版本'}`,
          `Engine yt-dlp updated to ${version || 'latest'}`
        ),
        envInfo: freshEnv,
      }
    } catch (e) {
      lastErr = e instanceof Error ? e.message : String(e)
      try {
        fs.unlinkSync(tempPath)
      } catch {
        // ignore
      }
    }
  }

  const freshEnv = await inspectEnvironment()
  return {
    ok: false,
    message: t(
      `在线更新失败（${lastErr}），请检查网络或开启代理后重试。`,
      `Online update failed (${lastErr}). Please check your network or proxy settings.`
    ),
    envInfo: freshEnv,
  }
}
