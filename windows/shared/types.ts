export type AppLanguage = 'system' | 'zh' | 'en'

export function resolveIsEnglish(pref: AppLanguage | undefined, systemLocale: string): boolean {
  if (pref === 'en') return true
  if (pref === 'zh') return false
  return !systemLocale.toLowerCase().startsWith('zh')
}

export type SidebarTab = 'download' | 'queue' | 'history' | 'settings'

export type MediaFormat = 'mp3' | 'm4a' | 'flac' | 'wav' | 'm4r' | 'mp4'

export const MEDIA_FORMATS: MediaFormat[] = ['mp3', 'm4a', 'flac', 'wav', 'm4r', 'mp4']

export const MEDIA_FORMAT_META: Record<
  MediaFormat,
  {
    displayName: string
    enDisplayName: string
    shortLabel: string
    subtitle: string
    enSubtitle: string
    isVideo: boolean
    isRingtone: boolean
    isLossless: boolean
    supportsAudioBitrateChoice: boolean
    supportsEmbeddedThumbnail: boolean
  }
> = {
  mp3: {
    displayName: 'MP3',
    enDisplayName: 'MP3',
    shortLabel: 'MP3',
    subtitle: '通用高兼容音频',
    enSubtitle: 'Universal compatible audio',
    isVideo: false,
    isRingtone: false,
    isLossless: false,
    supportsAudioBitrateChoice: true,
    supportsEmbeddedThumbnail: true,
  },
  m4a: {
    displayName: 'M4A',
    enDisplayName: 'M4A',
    shortLabel: 'M4A',
    subtitle: '高音质 AAC 容器',
    enSubtitle: 'High-efficiency AAC audio',
    isVideo: false,
    isRingtone: false,
    isLossless: false,
    supportsAudioBitrateChoice: true,
    supportsEmbeddedThumbnail: true,
  },
  flac: {
    displayName: 'FLAC 无损',
    enDisplayName: 'FLAC Lossless',
    shortLabel: 'FLAC',
    subtitle: '无损压缩音频',
    enSubtitle: 'Lossless compressed audio',
    isVideo: false,
    isRingtone: false,
    isLossless: true,
    supportsAudioBitrateChoice: false,
    supportsEmbeddedThumbnail: true,
  },
  wav: {
    displayName: 'WAV 无损',
    enDisplayName: 'WAV Lossless',
    shortLabel: 'WAV',
    subtitle: '未压缩 PCM（不支持封面嵌入）',
    enSubtitle: 'Uncompressed PCM (no artwork embed)',
    isVideo: false,
    isRingtone: false,
    isLossless: true,
    supportsAudioBitrateChoice: false,
    supportsEmbeddedThumbnail: false,
  },
  m4r: {
    displayName: 'M4R 铃声',
    enDisplayName: 'M4R Ringtone',
    shortLabel: 'M4R',
    subtitle: 'iPhone 专属铃声（自动限制 40 秒内）',
    enSubtitle: 'iPhone ringtone (auto-capped ≤ 40s)',
    isVideo: false,
    isRingtone: true,
    isLossless: false,
    supportsAudioBitrateChoice: true,
    supportsEmbeddedThumbnail: false,
  },
  mp4: {
    displayName: 'MP4 原视频',
    enDisplayName: 'MP4 Video',
    shortLabel: 'MP4',
    subtitle: '保留高清视频与音轨',
    enSubtitle: 'Full HD video with audio',
    isVideo: true,
    isRingtone: false,
    isLossless: false,
    supportsAudioBitrateChoice: false,
    supportsEmbeddedThumbnail: true,
  },
}

export type CookieBrowser = 'none' | 'chrome' | 'edge' | 'firefox' | 'brave'

export const COOKIE_BROWSERS: { value: CookieBrowser; label: string; enLabel: string }[] = [
  { value: 'none', label: '关闭（默认免登录）', enLabel: 'Off (No Login)' },
  { value: 'edge', label: 'Microsoft Edge', enLabel: 'Microsoft Edge' },
  { value: 'chrome', label: 'Google Chrome', enLabel: 'Google Chrome' },
  { value: 'firefox', label: 'Firefox', enLabel: 'Firefox' },
  { value: 'brave', label: 'Brave', enLabel: 'Brave' },
]

export type PlaybackRepeatMode = 'sequence' | 'repeatOne' | 'shuffle'

export type AudioQuality = '0' | '320K' | '256K' | '192K' | '128K'

export const AUDIO_QUALITIES: { value: AudioQuality; label: string; enLabel: string; shortCode: string }[] = [
  { value: '0', label: '最高音质 (V0)', enLabel: 'Best Quality (V0)', shortCode: 'V0' },
  { value: '320K', label: '320 kbps', enLabel: '320 kbps', shortCode: '320K' },
  { value: '256K', label: '256 kbps', enLabel: '256 kbps', shortCode: '256K' },
  { value: '192K', label: '192 kbps', enLabel: '192 kbps', shortCode: '192K' },
  { value: '128K', label: '128 kbps', enLabel: '128 kbps', shortCode: '128K' },
]

export type VideoQuality = 'best' | '2160' | '1080' | '720'

export const VIDEO_QUALITIES: {
  value: VideoQuality
  label: string
  enLabel: string
  shortCode: string
  ytDlpSelector: string
}[] = [
  {
    value: 'best',
    label: '最高画质',
    enLabel: 'Best Quality',
    shortCode: 'BEST',
    ytDlpSelector: 'bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b',
  },
  {
    value: '2160',
    label: '4K (2160p)',
    enLabel: '4K (2160p)',
    shortCode: '4K',
    ytDlpSelector: 'bv*[height<=2160][ext=mp4]+ba[ext=m4a]/bv*[height<=2160]+ba/b[height<=2160]/b',
  },
  {
    value: '1080',
    label: '1080p 高清',
    enLabel: '1080p HD',
    shortCode: '1080P',
    ytDlpSelector: 'bv*[height<=1080][ext=mp4]+ba[ext=m4a]/bv*[height<=1080]+ba/b[height<=1080]/b',
  },
  {
    value: '720',
    label: '720p 标清',
    enLabel: '720p SD',
    shortCode: '720P',
    ytDlpSelector: 'bv*[height<=720][ext=mp4]+ba[ext=m4a]/bv*[height<=720]+ba/b[height<=720]/b',
  },
]

export type ProxyMode = 'auto' | 'fallback' | 'manual' | 'disabled'

export const PROXY_MODES: { value: ProxyMode; label: string; enLabel: string; description: string; enDescription: string }[] = [
  {
    value: 'auto',
    label: '自动使用系统代理（推荐）',
    enLabel: 'Auto System Proxy (Recommended)',
    description: '自动读取 Windows 系统网络设置的 HTTP/HTTPS/SOCKS 代理；未开启系统代理时自动直连。',
    enDescription: 'Automatically uses your system proxy when active, or connects directly.',
  },
  {
    value: 'fallback',
    label: '直连优先，失败时自动切换系统代理',
    enLabel: 'Direct First, Fallback to Proxy',
    description: '先尝试直接连接，如果超时或连接失败则自动通过系统代理重试。',
    enDescription: 'Connects directly first and automatically retries via system proxy if needed.',
  },
  {
    value: 'manual',
    label: '手动指定代理地址',
    enLabel: 'Manual Proxy URL',
    description: '始终使用你手动填写的代理地址（例如 http://127.0.0.1:7890 或 socks5://127.0.0.1:1080）。',
    enDescription: 'Always routes through your custom proxy URL.',
  },
  {
    value: 'disabled',
    label: '禁用代理（强制直连）',
    enLabel: 'Disable Proxy (Direct Only)',
    description: '忽略系统代理设置，强制通过本地直连访问。',
    enDescription: 'Ignores system proxy and always connects directly.',
  },
]

export type ThemePreference = 'system' | 'light' | 'dark'

export interface AppSettings {
  outputDirectoryPath: string
  defaultFormat: MediaFormat
  defaultAudioQuality: AudioQuality
  defaultVideoQuality: VideoQuality
  embedMetadata: boolean
  embedThumbnail: boolean
  saveLyricsFile: boolean
  cookieBrowser: CookieBrowser
  proxyMode: ProxyMode
  manualProxyURL: string
  maxConcurrentDownloads: number
  theme: ThemePreference
  language: AppLanguage
}

export interface SystemProxySnapshot {
  preferredURL: string | null
  source: string
}

export interface PlaylistEntry {
  id: string
  index: number
  title: string
  url: string
  uploader?: string
  duration?: number
  thumbnailURL?: string
  isSelected: boolean
}

export interface MediaMetadata {
  id: string
  originalURL: string
  title: string
  uploader: string
  duration?: number
  thumbnailURL?: string
  webpageURL: string
  extractor: string
  isPlaylist: boolean
  playlistEntries: PlaylistEntry[]
}

export interface ClipRange {
  startSeconds: number
  endSeconds: number
}

export type DownloadStatus =
  | 'queued'
  | 'preparing'
  | 'downloading'
  | 'converting'
  | 'completed'
  | 'failed'
  | 'cancelled'

export interface DownloadRequest {
  url: string
  titleHint?: string
  uploaderHint?: string
  thumbnailURL?: string
  durationHint?: number
  format: MediaFormat
  audioQuality: AudioQuality
  videoQuality: VideoQuality
  clipRange?: ClipRange
  outputDirectoryPath: string
  customFileName?: string
  embedMetadata: boolean
  embedThumbnail: boolean
  enableFadeInOut?: boolean
  saveLyricsFile?: boolean
}

export interface DownloadTaskItem {
  id: string
  request: DownloadRequest
  title: string
  uploader: string
  thumbnailURL?: string
  status: DownloadStatus
  progress: number
  statusDetail: string
  speedText: string
  etaText: string
  outputFilePath?: string
  errorMessage?: string
  usedProxy?: string
  logLines: string[]
  createdAt: string
  completedAt?: string
}

export interface HistoryItem {
  id: string
  title: string
  uploader: string
  sourceURL: string
  thumbnailURL?: string
  filePath: string
  format: MediaFormat
  durationSeconds?: number
  fileSizeBytes?: number
  clipRange?: ClipRange
  downloadedAt: string
  fileExists: boolean
}

export interface ToolStatus {
  name: string
  path: string | null
  version: string | null
  bundled: boolean
}

export interface LyricLine {
  id: number
  time: number
  text: string
}

export interface TrackLyrics {
  lines: LyricLine[]
  isSynced: boolean
  source: string
  matchedTitle: string
  matchedArtist: string
}

export type SearchSource = 'youtube' | 'bilibili' | 'soundcloud'

export interface SearchResultItem {
  id: string
  title: string
  uploader: string
  duration?: number
  thumbnailURL?: string
  url: string
  source: SearchSource
}

export interface PreviewStreamInfo {
  streamURL: string
  referer?: string
  userAgent?: string
  duration?: number
}

export interface EnvironmentInfo {
  ytDlp: ToolStatus
  ffmpeg: ToolStatus
  ffprobe: ToolStatus
  isReady: boolean
  platform: string
}

export function formatHMS(totalSeconds: number): string {
  const clamped = Math.max(0, Number.isFinite(totalSeconds) ? totalSeconds : 0)
  const whole = Math.floor(clamped)
  const hours = Math.floor(whole / 3600)
  const minutes = Math.floor((whole % 3600) / 60)
  const seconds = whole % 60
  return [hours, minutes, seconds].map((n) => String(n).padStart(2, '0')).join(':')
}

export function formatCompact(totalSeconds: number): string {
  if (!Number.isFinite(totalSeconds) || totalSeconds < 0) return '00:00'
  const whole = Math.floor(totalSeconds)
  const hours = Math.floor(whole / 3600)
  const minutes = Math.floor((whole % 3600) / 60)
  const seconds = whole % 60
  if (hours > 0) {
    return `${hours}:${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}`
  }
  return `${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}`
}

export function parseTimecode(raw: string): number | null {
  const trimmed = raw.trim()
  if (!trimmed) return null
  if (/^\d+(\.\d+)?$/.test(trimmed)) {
    const val = Number(trimmed)
    return Number.isFinite(val) && val >= 0 ? val : null
  }
  const parts = trimmed.split(':').map((p) => Number(p))
  if (parts.some((n) => !Number.isFinite(n) || n < 0)) return null
  if (parts.length === 2) return parts[0] * 60 + parts[1]
  if (parts.length === 3) return parts[0] * 3600 + parts[1] * 60 + parts[2]
  return null
}

export function formatFileSize(bytes?: number): string {
  if (!bytes || bytes <= 0) return '—'
  if (bytes >= 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024 * 1024)).toFixed(2)} GB`
  if (bytes >= 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
  return `${Math.max(1, Math.round(bytes / 1024))} KB`
}

export function extractURLs(rawInput: string): string[] {
  const tokens = rawInput
    .split(/\s+/)
    .map((t) => t.replace(/^["'<>()\[\]]+|["'<>()\[\]]+$/g, ''))
    .filter((t) => /^https?:\/\//i.test(t))
  return Array.from(new Set(tokens))
}

export function hasVideoAndPlaylistParams(urlString: string): boolean {
  try {
    const u = new URL(urlString)
    return Boolean(u.searchParams.get('v')) && Boolean(u.searchParams.get('list'))
  } catch {
    return false
  }
}

export function isPurePlaylistURL(urlString: string): boolean {
  const lower = urlString.toLowerCase()
  if (lower.includes('/playlist?') || lower.includes('/sets/')) return true
  try {
    const u = new URL(urlString)
    return !u.searchParams.get('v') && Boolean(u.searchParams.get('list'))
  } catch {
    return false
  }
}

export interface TuneDropAPI {
  platform: string
  // Window controls
  windowMinimize: () => Promise<void>
  windowToggleMaximize: () => Promise<boolean>
  windowClose: () => Promise<void>
  // Initial bootstrap & state
  getInitialState: () => Promise<{
    settings: AppSettings
    history: HistoryItem[]
    tasks: DownloadTaskItem[]
    envInfo: EnvironmentInfo
    proxySnapshot: SystemProxySnapshot
  }>
  refreshEnvironment: () => Promise<EnvironmentInfo>
  updateYtDlp: () => Promise<{ ok: boolean; message: string; envInfo: EnvironmentInfo }>
  refreshProxy: () => Promise<SystemProxySnapshot>
  saveSettings: (settings: AppSettings) => Promise<AppSettings>
  chooseOutputFolder: (currentPath?: string) => Promise<string | null>
  importLocalAudioDialog: (mode?: 'files' | 'folder') => Promise<{ importedCount: number; firstPath?: string; history: HistoryItem[] }>
  importDroppedFiles: (paths: string[]) => Promise<{ importedCount: number; firstPath?: string; history: HistoryItem[] }>
  getPathForDroppedFile: (file: File) => string
  readClipboardText: () => Promise<string>
  revealInFolder: (filePath: string) => Promise<void>
  openExternal: (url: string) => Promise<void>
  deleteHistoryItem: (id: string) => Promise<HistoryItem[]>
  clearHistory: () => Promise<HistoryItem[]>
  // Media parsing
  parseURL: (url: string, allowPlaylist: boolean) => Promise<MediaMetadata>
  cancelParse: () => Promise<void>
  // Download queue
  enqueueDownload: (request: DownloadRequest) => Promise<DownloadTaskItem>
  cancelTask: (taskId: string) => Promise<void>
  retryTask: (taskId: string) => Promise<void>
  removeTask: (taskId: string) => Promise<void>
  clearFinishedTasks: () => Promise<void>
  // Local media URL helper
  getMediaFileURL: (filePath: string) => string
  getArtworkProxyURL: (url: string) => string
  getLocalCoverURL: (filePath: string, fallbackURL?: string) => string
  getStreamProxyURL: (streamURL: string, referer?: string, userAgent?: string) => string
  // Song search & online preview
  searchSongs: (payload: {
    query: string
    source: SearchSource
    limit?: number
  }) => Promise<SearchResultItem[]>
  cancelSearch: () => Promise<void>
  resolvePreviewStream: (url: string) => Promise<PreviewStreamInfo>
  // Synced lyrics
  fetchLyrics: (payload: {
    filePath?: string
    title: string
    artistHint?: string
    duration?: number
  }) => Promise<TrackLyrics | null>
  searchLyricsManually: (payload: {
    query: string
    filePath?: string
    duration?: number
  }) => Promise<TrackLyrics | null>
  // Push events from main process
  onTasksUpdated: (cb: (tasks: DownloadTaskItem[]) => void) => () => void
  onHistoryUpdated: (cb: (history: HistoryItem[]) => void) => () => void
  onWindowMaximizedChange: (cb: (maximized: boolean) => void) => () => void
}
