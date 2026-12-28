import fs from 'node:fs'
import path from 'node:path'
import { app } from 'electron'
import type { AppSettings, HistoryItem } from '../../shared/types'

function getDataDir(): string {
  const dir = path.join(app.getPath('userData'), 'TuneDropData')
  fs.mkdirSync(dir, { recursive: true })
  return dir
}

function getSettingsPath(): string {
  return path.join(getDataDir(), 'settings.json')
}

function getHistoryPath(): string {
  return path.join(getDataDir(), 'history.json')
}

export function getDefaultSettings(): AppSettings {
  let defaultDir: string
  try {
    defaultDir = app.getPath('music')
  } catch {
    defaultDir = app.getPath('desktop')
  }

  return {
    outputDirectoryPath: defaultDir,
    defaultFormat: 'mp3',
    defaultAudioQuality: '0',
    defaultVideoQuality: '1080',
    embedMetadata: true,
    embedThumbnail: true,
    saveLyricsFile: true,
    cookieBrowser: 'none',
    proxyMode: 'auto',
    manualProxyURL: 'http://127.0.0.1:7890',
    maxConcurrentDownloads: 2,
    theme: 'system',
    language: 'system',
  }
}

export function loadSettings(): AppSettings {
  const defaults = getDefaultSettings()
  try {
    const raw = fs.readFileSync(getSettingsPath(), 'utf-8')
    const parsed = JSON.parse(raw) as Partial<AppSettings>
    return { ...defaults, ...parsed }
  } catch {
    return defaults
  }
}

export function saveSettings(settings: AppSettings): AppSettings {
  try {
    fs.writeFileSync(getSettingsPath(), JSON.stringify(settings, null, 2), 'utf-8')
  } catch {
    // ignore disk errors
  }
  return settings
}

export function loadHistory(): HistoryItem[] {
  try {
    const raw = fs.readFileSync(getHistoryPath(), 'utf-8')
    const parsed = JSON.parse(raw) as HistoryItem[]
    if (!Array.isArray(parsed)) return []
    return parsed.map((item) => ({
      ...item,
      fileExists: Boolean(item.filePath && fs.existsSync(item.filePath)),
    }))
  } catch {
    return []
  }
}

export function saveHistory(items: HistoryItem[]): HistoryItem[] {
  const hydrated = items.slice(0, 300).map((item) => ({
    ...item,
    fileExists: Boolean(item.filePath && fs.existsSync(item.filePath)),
  }))
  try {
    fs.writeFileSync(getHistoryPath(), JSON.stringify(hydrated, null, 2), 'utf-8')
  } catch {
    // ignore
  }
  return hydrated
}

export function statFileSize(filePath: string): number | undefined {
  try {
    const stat = fs.statSync(filePath)
    return stat.size
  } catch {
    return undefined
  }
}
