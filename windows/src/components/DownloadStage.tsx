import React, { useEffect, useRef, useState } from 'react'
import {
  AlertCircle,
  AlertTriangle,
  ArrowDown,
  ArrowRight,
  AudioLines,
  Check,
  ChevronLeft,
  Clipboard,
  Folder,
  Loader2,
  Minus,
  Pause,
  Pencil,
  Play,
  Plus,
  RotateCcw,
  Search,
  SlidersHorizontal,
  X,
} from 'lucide-react'
import {
  AUDIO_QUALITIES,
  MEDIA_FORMATS,
  MEDIA_FORMAT_META,
  VIDEO_QUALITIES,
  type AppSettings,
  type AudioQuality,
  type DownloadTaskItem,
  type EnvironmentInfo,
  type HistoryItem,
  type MediaFormat,
  type MediaMetadata,
  type SearchResultItem,
  type SearchSource,
  type SystemProxySnapshot,
  type TrackLyrics,
  type VideoQuality,
  extractURLs,
  formatCompact,
  formatHMS,
  hasVideoAndPlaylistParams,
  parseTimecode,
} from '@shared/types'
import { TurntableStage, type TurntableMode } from './TurntableStage'
import { AnalogVUMeter } from './AnalogVUMeter'
import { VinylSleeveRack } from './VinylSleeveRack'
import { RangeTrimSlider } from './RangeTrimSlider'
import { StudioSpectrum } from './StudioSpectrum'
import { StageModeSwitchPill, VinylLyricsStage } from './VinylLyricsStage'
import { SongSearchResults } from './SongSearchResults'
import { useI18n } from '../i18n'

interface DownloadStageProps {
  urlInput: string
  setUrlInput: (v: string) => void
  isParsing: boolean
  parsingHost: string
  parsingStatusText: string
  parseError: string | null
  clearParseError: () => void
  parsedMedia: MediaMetadata | null
  preferPlaylist: boolean
  onTogglePreferPlaylist: (allow: boolean) => void
  onTogglePlaylistEntry: (id: string) => void
  onSetAllPlaylistEntries: (selected: boolean) => void
  selectedFormat: MediaFormat
  setSelectedFormat: (f: MediaFormat) => void
  selectedAudioQuality: AudioQuality
  setSelectedAudioQuality: (q: AudioQuality) => void
  selectedVideoQuality: VideoQuality
  setSelectedVideoQuality: (q: VideoQuality) => void
  embedMetadata: boolean
  setEmbedMetadata: (b: boolean) => void
  embedThumbnail: boolean
  setEmbedThumbnail: (b: boolean) => void
  enableFadeInOut: boolean
  setEnableFadeInOut: (b: boolean) => void
  saveLyricsFile: boolean
  setSaveLyricsFile: (b: boolean) => void
  outputDir: string
  onChooseOutputFolder: () => void
  customFileName: string
  setCustomFileName: (name: string) => void
  trimStart: number
  trimEnd: number
  onChangeTrim: (start: number, end: number) => void
  onResetTrim: () => void
  activeStageTask: DownloadTaskItem | null
  clearActiveStageTask: () => void
  history: HistoryItem[]
  settings: AppSettings
  envInfo: EnvironmentInfo
  proxySnapshot: SystemProxySnapshot
  isDropHovering: boolean
  isDark: boolean
  accentColor?: string
  hasMiniPlayer: boolean
  playingFilePath: string | null
  playingTrackTitle?: string
  playingArtworkURL?: string
  isAudioPlaying: boolean
  playerCurrentTime: number
  playerDuration: number
  liveAudioLevelRef: React.MutableRefObject<number>
  currentLyrics: TrackLyrics | null
  isLoadingLyrics: boolean
  showLyricsOnStage: boolean
  onSetShowLyricsOnStage: (show: boolean) => void
  onSeekAudio: (seconds: number) => void
  onManualSearchLyrics: (query: string) => void
  // Dual-source song search & online stream preview
  isSearchActive: boolean
  isSearching: boolean
  searchQuery: string
  searchSource: SearchSource
  searchResults: SearchResultItem[]
  searchError: string | null
  loadingPreviewID: string | null
  quickDownloadedURLs: Set<string>
  onSubmitInput: () => void
  onCancelSearch: () => void
  onSwitchSearchSource: (source: SearchSource) => void
  onPreviewSearchItem: (item: SearchResultItem) => void
  onSelectSearchItem: (item: SearchResultItem) => void
  onQuickDownloadSearchItem: (item: SearchResultItem) => void
  onCloseSearch: () => void
  onBackFromParsed: () => void
  onPasteFromClipboard: () => void
  onStartParse: () => void
  onCancelParse: () => void
  onClearComposer: () => void
  onEnqueueSelection: () => void
  onCancelTask: (id: string) => void
  onRetryTask: (id: string) => void
  onPlayFile: (filePath: string, title: string, uploader: string, artworkURL?: string) => void
  onTogglePlayPause: () => void
  onRevealFile: (filePath: string) => void
  onLoadHistoryURL: (url: string) => void
  onOpenSettings: () => void
}

export const DownloadStage: React.FC<DownloadStageProps> = ({
  urlInput,
  setUrlInput,
  isParsing,
  parsingHost,
  parsingStatusText,
  parseError,
  clearParseError,
  parsedMedia,
  preferPlaylist,
  onTogglePreferPlaylist,
  onTogglePlaylistEntry,
  onSetAllPlaylistEntries,
  selectedFormat,
  setSelectedFormat,
  selectedAudioQuality,
  setSelectedAudioQuality,
  selectedVideoQuality,
  setSelectedVideoQuality,
  embedMetadata,
  setEmbedMetadata,
  embedThumbnail,
  setEmbedThumbnail,
  enableFadeInOut,
  setEnableFadeInOut,
  saveLyricsFile,
  setSaveLyricsFile,
  outputDir,
  onChooseOutputFolder,
  customFileName,
  setCustomFileName,
  trimStart,
  trimEnd,
  onChangeTrim,
  onResetTrim,
  activeStageTask,
  clearActiveStageTask,
  history,
  settings,
  envInfo,
  proxySnapshot,
  isDropHovering,
  isDark,
  accentColor,
  hasMiniPlayer,
  playingFilePath,
  playingTrackTitle,
  playingArtworkURL,
  isAudioPlaying,
  playerCurrentTime,
  playerDuration,
  liveAudioLevelRef,
  currentLyrics,
  isLoadingLyrics,
  showLyricsOnStage,
  onSetShowLyricsOnStage,
  onSeekAudio,
  onManualSearchLyrics,
  isSearchActive,
  isSearching,
  searchQuery,
  searchSource,
  searchResults,
  searchError,
  loadingPreviewID,
  quickDownloadedURLs,
  onSubmitInput,
  onCancelSearch,
  onSwitchSearchSource,
  onPreviewSearchItem,
  onSelectSearchItem,
  onQuickDownloadSearchItem,
  onCloseSearch,
  onBackFromParsed,
  onPasteFromClipboard,
  onStartParse,
  onCancelParse,
  onClearComposer,
  onEnqueueSelection,
  onCancelTask,
  onRetryTask,
  onPlayFile,
  onTogglePlayPause,
  onRevealFile,
  onLoadHistoryURL,
  onOpenSettings,
}) => {
  const { isEn, t } = useI18n()
  const [previewSpinActive, setPreviewSpinActive] = useState(false)
  const [showOptionsPopover, setShowOptionsPopover] = useState(false)
  const [showFilenameEditor, setShowFilenameEditor] = useState(false)
  const [trimStartText, setTrimStartText] = useState('00:00:00')
  const [trimEndText, setTrimEndText] = useState('00:00:00')
  const popoverRef = useRef<HTMLDivElement | null>(null)

  useEffect(() => {
    setTrimStartText(formatHMS(trimStart))
    setTrimEndText(formatHMS(trimEnd))
  }, [trimStart, trimEnd])

  useEffect(() => {
    setPreviewSpinActive(false)
  }, [parsedMedia?.id])

  useEffect(() => {
    if (!showOptionsPopover) return
    const onDocDown = (e: MouseEvent) => {
      if (popoverRef.current && !popoverRef.current.contains(e.target as Node)) {
        setShowOptionsPopover(false)
      }
    }
    document.addEventListener('mousedown', onDocDown)
    return () => document.removeEventListener('mousedown', onDocDown)
  }, [showOptionsPopover])

  const detectedURLs = extractURLs(urlInput)
  const isBatchMode = detectedURLs.length > 1 && !parsedMedia && !isParsing
  const isSingleStudioActive = Boolean(!isParsing && !isBatchMode && parsedMedia && !parsedMedia.isPlaylist)

  // Resolve Turntable physics mode
  let turntableMode: TurntableMode = { kind: 'idle' }
  if (isParsing || isSearching) {
    turntableMode = { kind: 'parsing' }
  } else if (activeStageTask) {
    if (['queued', 'preparing', 'downloading', 'converting'].includes(activeStageTask.status)) {
      turntableMode = { kind: 'downloading', progress: activeStageTask.progress }
    } else if (activeStageTask.status === 'completed') {
      if (activeStageTask.outputFilePath && playingFilePath === activeStageTask.outputFilePath && isAudioPlaying) {
        turntableMode = { kind: 'playing' }
      } else {
        turntableMode = { kind: 'completed' }
      }
    } else {
      turntableMode = { kind: 'ready' }
    }
  } else if (isSingleStudioActive) {
    turntableMode = { kind: 'ready' }
  } else if (isAudioPlaying || previewSpinActive) {
    turntableMode = { kind: 'playing' }
  }

  const activeVinylArtwork =
    playingFilePath && !/^https?:\/\//i.test(playingFilePath) && window.tunedrop?.getLocalCoverURL
      ? window.tunedrop.getLocalCoverURL(playingFilePath, playingArtworkURL)
      : playingArtworkURL || parsedMedia?.thumbnailURL || undefined
  const firstHistory = history[0]
  const peekingLeftSleeveArtwork =
    activeVinylArtwork ||
    (firstHistory?.fileExists && window.tunedrop?.getLocalCoverURL
      ? window.tunedrop.getLocalCoverURL(firstHistory.filePath, firstHistory.thumbnailURL)
      : firstHistory?.thumbnailURL)

  let liveTrackPosition = 0.08
  if ((isAudioPlaying || playingFilePath) && playerDuration > 0) {
    liveTrackPosition = Math.min(Math.max(playerCurrentTime / playerDuration, 0.04), 0.96)
  } else if (parsedMedia?.duration && parsedMedia.duration > 1) {
    liveTrackPosition = Math.min(Math.max(trimStart / parsedMedia.duration, 0.04), 0.96)
  }

  const fmtMeta = MEDIA_FORMAT_META[selectedFormat]
  const totalDur = parsedMedia?.duration || 0
  const isTrimmed = totalDur > 1 && (trimStart > 0.5 || trimEnd < totalDur - 0.5)

  const compactQualityCode = (() => {
    if (fmtMeta.isVideo) {
      return VIDEO_QUALITIES.find((v) => v.value === selectedVideoQuality)?.shortCode || '1080P'
    }
    if (fmtMeta.isRingtone) {
      return '40s'
    }
    if (fmtMeta.supportsAudioBitrateChoice) {
      return AUDIO_QUALITIES.find((a) => a.value === selectedAudioQuality)?.shortCode || 'V0'
    }
    return 'LOSSLESS'
  })()

  const folderShortName = (() => {
    const cleaned = outputDir.replace(/[\\/]+$/, '')
    const parts = cleaned.split(/[\\/]/)
    return (parts[parts.length - 1] || 'MUSIC').toUpperCase()
  })()

  const proxyShortPort = (() => {
    if (settings.proxyMode === 'disabled') return 'DIRECT'
    const urlStr =
      settings.proxyMode === 'manual' ? settings.manualProxyURL : proxySnapshot.preferredURL
    if (urlStr) {
      try {
        const u = new URL(urlStr.includes('://') ? urlStr : `http://${urlStr}`)
        if (u.port) return u.port
      } catch {
        // ignore
      }
      return 'PROXY'
    }
    return 'DIRECT'
  })()

  const proxyActive =
    settings.proxyMode !== 'disabled' &&
    Boolean(settings.proxyMode === 'manual' ? settings.manualProxyURL : proxySnapshot.preferredURL)

  const handlePlatterTap = () => {
    if (activeStageTask?.status === 'completed' && activeStageTask.outputFilePath) {
      if (playingFilePath === activeStageTask.outputFilePath) {
        onTogglePlayPause()
      } else {
        onPlayFile(
          activeStageTask.outputFilePath,
          activeStageTask.title,
          activeStageTask.uploader,
          activeStageTask.thumbnailURL
        )
      }
    } else if (playingFilePath) {
      onTogglePlayPause()
    } else if (!isParsing && !isSingleStudioActive) {
      setPreviewSpinActive((v) => !v)
    }
  }

  const nudgeTrim = (edge: 'start' | 'end', delta: number) => {
    if (totalDur <= 1) return
    if (edge === 'start') {
      const next = Math.min(Math.max(0, trimStart + delta), Math.max(0, trimEnd - 1))
      onChangeTrim(next, trimEnd)
    } else {
      const next = Math.max(Math.min(totalDur, trimEnd + delta), Math.min(totalDur, trimStart + 1))
      onChangeTrim(trimStart, next)
    }
  }

  const commitTrimTexts = () => {
    if (totalDur <= 1) return
    const s = parseTimecode(trimStartText)
    const e = parseTimecode(trimEndText)
    const nextS = s !== null ? Math.min(Math.max(0, s), totalDur - 1) : trimStart
    const nextE = e !== null ? Math.max(Math.min(totalDur, e), nextS + 1) : trimEnd
    onChangeTrim(nextS, nextE)
  }

  // PLAYLIST STAGE
  if (parsedMedia && parsedMedia.isPlaylist && !isParsing) {
    const selectedCount = parsedMedia.playlistEntries.filter((e) => e.isSelected).length
    return (
      <div
        style={{
          flex: 1,
          display: 'flex',
          flexDirection: 'column',
          gap: 16,
          padding: `10px 28px ${hasMiniPlayer ? 96 : 24}px`,
          minHeight: 0,
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <button
            type="button"
            className="btn-clear"
            style={{ width: 32, height: 32, padding: 0 }}
            onClick={onClearComposer}
          >
            <ChevronLeft size={15} />
          </button>
          <div style={{ minWidth: 0, flex: 1 }}>
            <div style={{ fontSize: 17, fontWeight: 700, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
              {parsedMedia.title}
            </div>
            <div className="mono" style={{ fontSize: 11.5, color: 'var(--ink-secondary)' }}>
              {t(`${selectedCount} / ${parsedMedia.playlistEntries.length} 首已选`, `${selectedCount} / ${parsedMedia.playlistEntries.length} selected`)}
            </div>
          </div>
          <button type="button" className="btn-clear" style={{ height: 30, padding: '0 12px', fontSize: 12 }} onClick={() => onSetAllPlaylistEntries(true)}>
            {t('全选', 'All')}
          </button>
          <button type="button" className="btn-clear" style={{ height: 30, padding: '0 12px', fontSize: 12 }} onClick={() => onSetAllPlaylistEntries(false)}>
            {t('清空', 'None')}
          </button>
        </div>

        <div className="glass-card" style={{ flex: 1, minHeight: 0, overflow: 'auto', padding: 10 }}>
          {parsedMedia.playlistEntries.map((entry) => (
            <div
              key={entry.id}
              onClick={() => onTogglePlaylistEntry(entry.id)}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: 12,
                padding: '8px 12px',
                borderRadius: 12,
                cursor: 'pointer',
                background: entry.isSelected ? 'var(--hover-tint)' : 'transparent',
                marginBottom: 4,
              }}
            >
              <div
                style={{
                  width: 18,
                  height: 18,
                  borderRadius: '50%',
                  border: entry.isSelected ? 'none' : '1.5px solid var(--ink-tertiary)',
                  background: entry.isSelected ? 'var(--prominent-bg)' : 'transparent',
                  color: 'var(--prominent-fg)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  flexShrink: 0,
                }}
              >
                {entry.isSelected && <Check size={11} strokeWidth={3} />}
              </div>
              <span className="mono" style={{ width: 26, textAlign: 'right', fontSize: 11, color: 'var(--ink-tertiary)' }}>
                {entry.index}
              </span>
              {entry.thumbnailURL && (
                <img
                  src={entry.thumbnailURL}
                  alt=""
                  style={{ width: 44, height: 30, borderRadius: 6, objectFit: 'cover', flexShrink: 0 }}
                />
              )}
              <div style={{ flex: 1, minWidth: 0 }}>
                <div style={{ fontSize: 13, fontWeight: 500, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                  {entry.title}
                </div>
                {entry.uploader && (
                  <div style={{ fontSize: 11, color: 'var(--ink-secondary)' }}>{entry.uploader}</div>
                )}
              </div>
              {entry.duration && (
                <span className="mono" style={{ fontSize: 11.5, color: 'var(--ink-secondary)' }}>
                  {formatCompact(entry.duration)}
                </span>
              )}
            </div>
          ))}
        </div>

        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
          <div className="format-strip">
            {MEDIA_FORMATS.map((f) => (
              <button
                key={f}
                type="button"
                className={`format-btn ${selectedFormat === f ? 'active' : ''}`}
                onClick={() => setSelectedFormat(f)}
              >
                {MEDIA_FORMAT_META[f].shortLabel}
              </button>
            ))}
          </div>
          <button
            type="button"
            className="btn-prominent"
            style={{ height: 42, padding: '0 22px', fontSize: 13.5 }}
            disabled={selectedCount === 0 || !envInfo.isReady}
            onClick={onEnqueueSelection}
          >
            <ArrowDown size={15} />
            {t(`下载 ${selectedCount} 首 · ${fmtMeta.shortLabel}`, `Export ${selectedCount} · ${fmtMeta.shortLabel}`)}
          </button>
        </div>
      </div>
    )
  }

  // MULTI-LINK BATCH STAGE
  if (isBatchMode) {
    return (
      <div
        style={{
          flex: 1,
          display: 'flex',
          flexDirection: 'column',
          gap: 16,
          padding: `10px 28px ${hasMiniPlayer ? 96 : 24}px`,
          minHeight: 0,
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <button
            type="button"
            className="btn-clear"
            style={{ width: 32, height: 32, padding: 0 }}
            onClick={onClearComposer}
          >
            <ChevronLeft size={15} />
          </button>
          <div style={{ fontSize: 17, fontWeight: 700 }}>
            {t(`${detectedURLs.length} 条链接批量下载`, `${detectedURLs.length} Batch Links`)}
          </div>
        </div>

        <div className="glass-card" style={{ flex: 1, minHeight: 0, overflow: 'auto', padding: 12 }}>
          {detectedURLs.map((link, idx) => (
            <div
              key={link}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: 10,
                padding: '8px 12px',
                borderRadius: 10,
                background: 'var(--hover-tint)',
                marginBottom: 6,
              }}
            >
              <span className="mono" style={{ width: 24, textAlign: 'right', fontSize: 11.5, color: 'var(--ink-tertiary)' }}>
                {idx + 1}
              </span>
              <span className="mono" style={{ fontSize: 12, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                {link}
              </span>
            </div>
          ))}
        </div>

        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
          <div className="format-strip">
            {MEDIA_FORMATS.map((f) => (
              <button
                key={f}
                type="button"
                className={`format-btn ${selectedFormat === f ? 'active' : ''}`}
                onClick={() => setSelectedFormat(f)}
              >
                {MEDIA_FORMAT_META[f].shortLabel}
              </button>
            ))}
          </div>
          <button
            type="button"
            className="btn-prominent"
            style={{ height: 42, padding: '0 22px', fontSize: 13.5 }}
            disabled={!envInfo.isReady}
            onClick={onEnqueueSelection}
          >
            <ArrowDown size={15} />
            {t(`全部下载（${detectedURLs.length}）`, `Download All (${detectedURLs.length})`)}
          </button>
        </div>
      </div>
    )
  }

  // MAIN SCHEME C + SCHEME D HYBRID CONSOLE
  const isMac = window.tunedrop?.platform === 'darwin'
  const pastePlaceholder = isMac
    ? t('搜歌 / URL  ·  ⌘V', 'Search song or URL  ·  ⌘V')
    : t('搜歌 / URL  ·  Ctrl+V', 'Search song or URL  ·  Ctrl+V')
  const primaryExportLabel = isTrimmed
    ? t(`截取导出 · ${fmtMeta.shortLabel}`, `Trim & Export · ${fmtMeta.shortLabel}`)
    : t(`导出 · ${fmtMeta.shortLabel}`, `Export · ${fmtMeta.shortLabel}`)
  const isLinkMode = detectedURLs.length > 0

  return (
    <div className="hybrid-console">
      {/* LEFT 55.5%: Scheme C Monumental Technics Audiophile Turntable */}
      <div className="console-left" style={{ paddingBottom: hasMiniPlayer ? 28 : 0 }}>
        <TurntableStage
          mode={turntableMode}
          artworkURL={activeVinylArtwork}
          peekingSleeveURL={peekingLeftSleeveArtwork}
          trackPosition={liveTrackPosition}
          accentColor={accentColor}
          isDropHovering={isDropHovering}
          isDark={isDark}
          onPlatterTap={handlePlatterTap}
        />
      </div>

      {/* Hairline Machined Aluminum Seam */}
      <div className="console-seam" />

      {/* RIGHT 44.5%: Scheme D Zero-Bloat Collector Control Deck */}
      <div className={`console-right ${hasMiniPlayer ? 'has-player' : ''}`} style={{ position: 'relative' }}>
        {/* 1. Top Row: Slim Liquid Glass Search/URL Capsule (or compact back header when inspecting a track) */}
        {parsedMedia && !isParsing ? (
          <div style={{ height: 44, display: 'flex', alignItems: 'center', gap: 8 }}>
            <button
              type="button"
              className="btn-clear"
              style={{ width: 34, height: 34, padding: 0 }}
              onClick={onBackFromParsed}
              title={isSearchActive ? t('返回搜索结果', 'Back to Search') : t('返回唱片架', 'Back to Sleeve Rack')}
            >
              <ChevronLeft size={16} />
            </button>
            <div style={{ flex: 1 }} />
            {hasVideoAndPlaylistParams(parsedMedia.originalURL) && (
              <div className="nav-pill" style={{ padding: 3 }}>
                <button
                  type="button"
                  className={`nav-tab ${!preferPlaylist ? 'active' : ''}`}
                  style={{ height: 26, padding: '0 11px', fontSize: 11.5 }}
                  onClick={() => onTogglePreferPlaylist(false)}
                >
                  {t('单曲', 'Single')}
                </button>
                <button
                  type="button"
                  className={`nav-tab ${preferPlaylist ? 'active' : ''}`}
                  style={{ height: 26, padding: '0 11px', fontSize: 11.5 }}
                  onClick={() => onTogglePreferPlaylist(true)}
                >
                  {t('列表', 'Playlist')}
                </button>
              </div>
            )}
            <span className="studio-badge mono">{parsedMedia.extractor.toUpperCase()}</span>
          </div>
        ) : (
          <div className="url-slot-row">
            <div className="glass-capsule url-slot-capsule">
              <input
                className="url-slot-input"
                type="text"
                value={urlInput}
                onChange={(e) => setUrlInput(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' && urlInput.trim().length > 0) {
                    onSubmitInput()
                  }
                }}
                placeholder={pastePlaceholder}
              />

              {isParsing || isSearching ? (
                <button
                  type="button"
                  className="btn-clear"
                  style={{ width: 32, height: 32, padding: 0 }}
                  onClick={() => {
                    if (isParsing) onCancelParse()
                    if (isSearching) onCancelSearch()
                  }}
                  title={t('取消', 'Cancel')}
                >
                  <X size={14} />
                </button>
              ) : urlInput.trim().length === 0 ? (
                <button
                  type="button"
                  className="btn-prominent"
                  style={{ width: 32, height: 32, padding: 0 }}
                  onClick={onPasteFromClipboard}
                  title={t('粘贴链接或歌名', 'Paste URL or Song Name')}
                >
                  <Clipboard size={14} />
                </button>
              ) : (
                <button
                  type="button"
                  className="btn-prominent"
                  style={{ width: 32, height: 32, padding: 0 }}
                  onClick={onSubmitInput}
                  title={isLinkMode ? t('落针解析', 'Parse URL') : t('搜歌', 'Search')}
                >
                  {isLinkMode ? <ArrowRight size={15} /> : <Search size={14} />}
                </button>
              )}
            </div>

            {urlInput.trim().length > 0 && !isParsing && !isSearching && (
              <button
                type="button"
                className="btn-clear"
                style={{ width: 36, height: 36, padding: 0, flexShrink: 0 }}
                onClick={onClearComposer}
                title={t('清空', 'Clear')}
              >
                <X size={14} />
              </button>
            )}
          </div>
        )}

        {/* Parse error toast pill */}
        {parseError && !isParsing && !parsedMedia && (
          <div
            className="glass-capsule"
            style={{
              marginTop: 8,
              padding: '6px 12px',
              display: 'flex',
              alignItems: 'center',
              gap: 8,
              fontSize: 11.5,
            }}
          >
            <AlertCircle size={13} color="#dc3545" style={{ flexShrink: 0 }} />
            <span style={{ flex: 1, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }} title={parseError}>
              {parseError}
            </span>
            {/Cookie|代理|设置|更新引擎|Settings|Proxy/i.test(parseError) && (
              <button
                type="button"
                className="btn-prominent"
                style={{ height: 22, padding: '0 9px', fontSize: 10.5, flexShrink: 0 }}
                onClick={onOpenSettings}
              >
                {t('去设置', 'Settings')}
              </button>
            )}
            <button
              type="button"
              style={{ border: 'none', background: 'transparent', cursor: 'pointer', color: 'var(--ink-secondary)' }}
              onClick={clearParseError}
            >
              <X size={12} />
            </button>
          </div>
        )}

        {/* 2. Signature Transparent Smoked-Crystal Analog VU Meter (ALWAYS LIVE!) */}
        <div style={{ marginTop: 16 }}>
          <AnalogVUMeter
            mode={turntableMode}
            height={
              (parsedMedia && !isParsing) ||
              isSearchActive ||
              (Boolean(playingFilePath) && showLyricsOnStage)
                ? 86
                : 112
            }
            isDark={isDark}
            liveAudioLevelRef={liveAudioLevelRef}
          />
        </div>

        {/* 3. Dynamic Center Stage: Live Spectrum / Trim Studio / Dual-Source Song Search / Scheme A Synced Lyrics / Vinyl Sleeve Showcase */}
        <div
          style={{
            flex: 1,
            minHeight: 0,
            display: 'flex',
            flexDirection: 'column',
            justifyContent: 'center',
            alignItems:
              isParsing ||
              parsedMedia ||
              isSearchActive ||
              (Boolean(playingFilePath) && showLyricsOnStage)
                ? 'stretch'
                : 'center',
            padding: '10px 0',
          }}
        >
          {isParsing ? (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
              <StudioSpectrum accentColor={accentColor} isDark={isDark} />
              <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                {parsingHost && <span className="studio-badge mono">{parsingHost.toUpperCase()}</span>}
                <span style={{ fontSize: 13.5, fontWeight: 600 }}>{parsingStatusText}</span>
              </div>
            </div>
          ) : parsedMedia ? (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 15 }}>
              {/* Editorial track title + optional custom filename */}
              <div style={{ display: 'flex', flexDirection: 'column', gap: 5 }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                  {parsedMedia.duration && parsedMedia.duration > 0 && (
                    <span className="mono" style={{ fontSize: 11.5, fontWeight: 600, color: 'var(--ink-secondary)' }}>
                      {formatCompact(parsedMedia.duration)}
                    </span>
                  )}
                  {isTrimmed && (
                    <span className="studio-badge mono">
                      {Math.max(1, Math.round(trimEnd - trimStart))}s
                    </span>
                  )}
                  <div style={{ flex: 1 }} />
                  {showFilenameEditor ? (
                    <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                      <input
                        className="studio-input mono"
                        style={{ height: 24, width: 146, fontSize: 11 }}
                        placeholder={t('自定义文件名', 'Custom filename')}
                        value={customFileName}
                        onChange={(e) => setCustomFileName(e.target.value)}
                        onKeyDown={(e) => {
                          if (e.key === 'Enter') setShowFilenameEditor(false)
                        }}
                      />
                      <button
                        type="button"
                        className="btn-clear"
                        style={{ width: 24, height: 24, padding: 0 }}
                        onClick={() => setShowFilenameEditor(false)}
                      >
                        <Check size={12} />
                      </button>
                    </div>
                  ) : (
                    <button
                      type="button"
                      className="readout-btn"
                      onClick={() => setShowFilenameEditor(true)}
                      title={t('自定义输出文件名', 'Custom output filename')}
                    >
                      <Pencil size={11} />
                      {customFileName && (
                        <span className="mono" style={{ fontSize: 11, maxWidth: 110, overflow: 'hidden', textOverflow: 'ellipsis' }}>
                          {customFileName}
                        </span>
                      )}
                    </button>
                  )}
                </div>

                <div
                  style={{
                    fontSize: 19.5,
                    fontWeight: 700,
                    lineHeight: 1.28,
                    letterSpacing: '-0.02em',
                    display: '-webkit-box',
                    WebkitLineClamp: 2,
                    WebkitBoxOrient: 'vertical',
                    overflow: 'hidden',
                    userSelect: 'text',
                  }}
                >
                  {parsedMedia.title}
                </div>
                {parsedMedia.uploader && (
                  <div style={{ fontSize: 13, fontWeight: 500, color: 'var(--ink-secondary)' }}>
                    {parsedMedia.uploader}
                  </div>
                )}
              </div>

              {/* Frameless Interactive Groove Trim Slider */}
              {totalDur > 1 && (
                <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                  <RangeTrimSlider
                    startSeconds={trimStart}
                    endSeconds={trimEnd}
                    totalDuration={totalDur}
                    accentColor={accentColor}
                    onChange={onChangeTrim}
                  />

                  {isTrimmed && (
                    <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                      <div className="glass-capsule" style={{ display: 'inline-flex', alignItems: 'center', height: 26, padding: '0 4px' }}>
                        <button type="button" className="readout-btn" onClick={() => nudgeTrim('start', -1)}>
                          <Minus size={11} />
                        </button>
                        <input
                          className="mono"
                          style={{
                            width: 62,
                            border: 'none',
                            background: 'transparent',
                            textAlign: 'center',
                            fontSize: 11.5,
                            fontWeight: 600,
                            outline: 'none',
                          }}
                          value={trimStartText}
                          onChange={(e) => setTrimStartText(e.target.value)}
                          onBlur={commitTrimTexts}
                          onKeyDown={(e) => e.key === 'Enter' && commitTrimTexts()}
                        />
                        <button type="button" className="readout-btn" onClick={() => nudgeTrim('start', 1)}>
                          <Plus size={11} />
                        </button>
                      </div>

                      <ArrowRight size={11} style={{ color: 'var(--ink-tertiary)' }} />

                      <div className="glass-capsule" style={{ display: 'inline-flex', alignItems: 'center', height: 26, padding: '0 4px' }}>
                        <button type="button" className="readout-btn" onClick={() => nudgeTrim('end', -1)}>
                          <Minus size={11} />
                        </button>
                        <input
                          className="mono"
                          style={{
                            width: 62,
                            border: 'none',
                            background: 'transparent',
                            textAlign: 'center',
                            fontSize: 11.5,
                            fontWeight: 600,
                            outline: 'none',
                          }}
                          value={trimEndText}
                          onChange={(e) => setTrimEndText(e.target.value)}
                          onBlur={commitTrimTexts}
                          onKeyDown={(e) => e.key === 'Enter' && commitTrimTexts()}
                        />
                        <button type="button" className="readout-btn" onClick={() => nudgeTrim('end', 1)}>
                          <Plus size={11} />
                        </button>
                      </div>

                      <div style={{ flex: 1 }} />
                      <button
                        type="button"
                        className="btn-clear"
                        style={{ width: 26, height: 26, padding: 0 }}
                        onClick={onResetTrim}
                        title={t('还原整首', 'Reset to full track')}
                      >
                        <RotateCcw size={12} />
                      </button>
                    </div>
                  )}
                </div>
              )}

              {/* Export / Active Progress / Completed Play Row */}
              <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                {activeStageTask && ['queued', 'preparing', 'downloading', 'converting'].includes(activeStageTask.status) ? (
                  <>
                    <div
                      className="glass-capsule"
                      style={{
                        flex: 1,
                        height: 44,
                        padding: '0 14px',
                        display: 'flex',
                        alignItems: 'center',
                        gap: 10,
                      }}
                    >
                      <Loader2 size={15} style={{ animation: 'spin 1s linear infinite', flexShrink: 0 }} />
                      <div style={{ minWidth: 0, flex: 1 }}>
                        <div style={{ fontSize: 12, fontWeight: 600, whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                          {activeStageTask.statusDetail}
                        </div>
                        {(activeStageTask.speedText || activeStageTask.etaText) && (
                          <div className="mono" style={{ fontSize: 10, color: 'var(--ink-secondary)' }}>
                            {[activeStageTask.speedText, activeStageTask.etaText].filter(Boolean).join(' · ')}
                          </div>
                        )}
                      </div>
                    </div>
                    <button
                      type="button"
                      className="btn-clear"
                      style={{ width: 38, height: 38, padding: 0 }}
                      onClick={() => onCancelTask(activeStageTask.id)}
                      title={t('取消任务', 'Cancel task')}
                    >
                      <X size={15} />
                    </button>
                  </>
                ) : activeStageTask && activeStageTask.status === 'completed' && activeStageTask.outputFilePath ? (
                  <>
                    <button
                      type="button"
                      className="btn-prominent"
                      style={{ height: 44, padding: '0 22px', fontSize: 13.5 }}
                      onClick={() => {
                        const p = activeStageTask.outputFilePath!
                        if (playingFilePath === p) {
                          onTogglePlayPause()
                        } else {
                          onPlayFile(p, activeStageTask.title, activeStageTask.uploader, activeStageTask.thumbnailURL)
                        }
                      }}
                    >
                      {playingFilePath === activeStageTask.outputFilePath && isAudioPlaying ? (
                        <>
                          <Pause size={15} fill="currentColor" /> {t('暂停', 'Pause')}
                        </>
                      ) : (
                        <>
                          <Play size={15} fill="currentColor" /> {t('试听', 'Play')}
                        </>
                      )}
                    </button>
                    <button
                      type="button"
                      className="btn-clear"
                      style={{ width: 42, height: 42, padding: 0 }}
                      onClick={() => onRevealFile(activeStageTask.outputFilePath!)}
                      title={t('在资源管理器中显示', 'Show in Folder')}
                    >
                      <Folder size={15} />
                    </button>
                    <button
                      type="button"
                      className="btn-clear"
                      style={{ width: 42, height: 42, padding: 0 }}
                      onClick={clearActiveStageTask}
                      title={t('重新刻录其他格式', 'Export in another format')}
                    >
                      <ArrowDown size={15} />
                    </button>
                  </>
                ) : (
                  <>
                    <button
                      type="button"
                      className="btn-prominent"
                      style={{ height: 44, padding: '0 22px', fontSize: 13.5 }}
                      disabled={!envInfo.isReady}
                      onClick={onEnqueueSelection}
                    >
                      <ArrowDown size={15} />
                      {primaryExportLabel}
                    </button>
                    {!fmtMeta.isVideo && (
                      <button
                        type="button"
                        className="btn-clear"
                        style={{
                          height: 36,
                          padding: '0 12px',
                          fontSize: 11.5,
                          background: enableFadeInOut ? 'var(--prominent-bg)' : undefined,
                          color: enableFadeInOut ? 'var(--prominent-fg)' : undefined,
                        }}
                        onClick={() => setEnableFadeInOut(!enableFadeInOut)}
                        title={t('导出时为开头与结尾添加 1.5 秒平滑淡入淡出', 'Apply 1.5s smooth fade in/out')}
                      >
                        <AudioLines size={13} />
                        {t('淡入淡出', 'Fade')}
                      </button>
                    )}
                    {fmtMeta.isRingtone && (
                      <span className="studio-badge mono" title={t('iPhone 铃声自动限制在 40 秒内', 'iPhone ringtone auto-capped ≤ 40s')}>
                        ≤40s
                      </span>
                    )}
                  </>
                )}
              </div>

              {activeStageTask?.status === 'failed' && activeStageTask.errorMessage && (
                <div style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 11.5 }}>
                  <AlertTriangle size={13} color="#dc3545" style={{ flexShrink: 0 }} />
                  <span style={{ flex: 1, color: 'var(--ink-secondary)' }}>{activeStageTask.errorMessage}</span>
                  {/Cookie|代理|设置|更新引擎|Settings|Proxy/i.test(activeStageTask.errorMessage) && (
                    <button
                      type="button"
                      className="btn-clear"
                      style={{ height: 28, padding: '0 10px', fontSize: 11 }}
                      onClick={onOpenSettings}
                    >
                      {t('去设置', 'Settings')}
                    </button>
                  )}
                  <button
                    type="button"
                    className="btn-prominent"
                    style={{ height: 28, padding: '0 12px', fontSize: 11.5 }}
                    onClick={() => onRetryTask(activeStageTask.id)}
                  >
                    {t('重试', 'Retry')}
                  </button>
                </div>
              )}
            </div>
          ) : isSearchActive ? (
            <SongSearchResults
              query={searchQuery}
              source={searchSource}
              results={searchResults}
              isSearching={isSearching}
              errorMessage={searchError}
              loadingPreviewID={loadingPreviewID}
              activePreviewURL={playingFilePath}
              isAudioPlaying={isAudioPlaying}
              queuedURLs={quickDownloadedURLs}
              currentFormatLabel={fmtMeta.shortLabel}
              isDark={isDark}
              onSwitchSource={onSwitchSearchSource}
              onPreviewItem={onPreviewSearchItem}
              onSelectItem={onSelectSearchItem}
              onQuickDownload={onQuickDownloadSearchItem}
              onClose={onCloseSearch}
            />
          ) : playingFilePath && showLyricsOnStage ? (
            <VinylLyricsStage
              trackTitle={playingTrackTitle || ''}
              lyrics={currentLyrics}
              isLoading={isLoadingLyrics}
              currentTime={playerCurrentTime}
              onSeek={onSeekAudio}
              onManualSearch={onManualSearchLyrics}
              onSwitchToSleeve={() => onSetShowLyricsOnStage(false)}
            />
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8, width: '100%' }}>
              {playingFilePath && (
                <div style={{ width: '100%', display: 'flex', justifyContent: 'flex-end' }}>
                  <StageModeSwitchPill
                    isLyricsActive={false}
                    onSelectSleeve={() => {}}
                    onSelectLyrics={() => onSetShowLyricsOnStage(true)}
                  />
                </div>
              )}
              <VinylSleeveRack
                items={history}
                playingFilePath={playingFilePath}
                isAudioPlaying={isAudioPlaying}
                sleeveSize={playingFilePath ? 186 : 212}
                isDark={isDark}
                onSelectItem={(item) => {
                  if (item.fileExists) {
                    if (playingFilePath === item.filePath) {
                      onTogglePlayPause()
                    } else {
                      onPlayFile(item.filePath, item.title, item.uploader, item.thumbnailURL)
                    }
                  } else {
                    onLoadHistoryURL(item.sourceURL)
                  }
                }}
                onTapEmptySleeve={onPasteFromClipboard}
              />
            </div>
          )}
        </div>

        {/* 4. Exact Scheme D Single-Line Bare-Deck Hardware Baseline */}
        <div className="bare-baseline">
          <div className="format-strip">
            {MEDIA_FORMATS.map((fmt) => (
              <button
                key={fmt}
                type="button"
                className={`format-btn ${selectedFormat === fmt ? 'active' : ''}`}
                onClick={() => setSelectedFormat(fmt)}
              >
                {MEDIA_FORMAT_META[fmt].shortLabel}
              </button>
            ))}
          </div>

          <div className="hardware-readout mono">
            <button
              type="button"
              className="readout-btn"
              onClick={() => setShowOptionsPopover((v) => !v)}
              title={t('音质、封面与元数据设置', 'Quality, artwork & metadata options')}
            >
              {compactQualityCode}
            </button>
            <span className="readout-dot">·</span>
            <button
              type="button"
              className="readout-btn"
              style={{ maxWidth: 68, overflow: 'hidden', textOverflow: 'ellipsis' }}
              onClick={onChooseOutputFolder}
              title={t(`保存位置：${outputDir}`, `Output folder: ${outputDir}`)}
            >
              {folderShortName}
            </button>
            <span className="readout-dot">·</span>
            <button
              type="button"
              className="readout-btn"
              onClick={onOpenSettings}
              title={t('代理与引擎设置', 'Proxy & engine settings')}
            >
              <span className={`proxy-led ${proxyActive ? 'on' : ''}`} />
              {proxyShortPort}
            </button>
          </div>
        </div>

        {/* Floating Options Popover */}
        {showOptionsPopover && (
          <div ref={popoverRef} className="options-popover">
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
              <span style={{ fontSize: 13, fontWeight: 700, display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                <SlidersHorizontal size={13} /> {t('输出参数', 'Export Options')}
              </span>
              <button
                type="button"
                className="readout-btn"
                onClick={() => setShowOptionsPopover(false)}
              >
                <X size={13} />
              </button>
            </div>

            {fmtMeta.isVideo ? (
              <label style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5 }}>
                <span>{t('画质', 'Resolution')}</span>
                <select
                  className="studio-select"
                  value={selectedVideoQuality}
                  onChange={(e) => setSelectedVideoQuality(e.target.value as VideoQuality)}
                >
                  {VIDEO_QUALITIES.map((q) => (
                    <option key={q.value} value={q.value}>
                      {isEn ? q.enLabel : q.label}
                    </option>
                  ))}
                </select>
              </label>
            ) : fmtMeta.supportsAudioBitrateChoice ? (
              <label style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5 }}>
                <span>{t('音质', 'Bitrate')}</span>
                <select
                  className="studio-select"
                  value={selectedAudioQuality}
                  onChange={(e) => setSelectedAudioQuality(e.target.value as AudioQuality)}
                >
                  {AUDIO_QUALITIES.map((q) => (
                    <option key={q.value} value={q.value}>
                      {isEn ? q.enLabel : q.label}
                    </option>
                  ))}
                </select>
              </label>
            ) : (
              <div style={{ fontSize: 12, color: 'var(--ink-secondary)' }}>
                {isEn ? `${fmtMeta.enDisplayName}: ${fmtMeta.enSubtitle}` : `${fmtMeta.displayName}：${fmtMeta.subtitle}`}
              </div>
            )}

            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5 }}>
              <span>{t('写入歌曲元数据', 'Embed Metadata')}</span>
              <button
                type="button"
                className={`studio-switch ${embedMetadata ? 'on' : ''}`}
                onClick={() => setEmbedMetadata(!embedMetadata)}
              />
            </div>

            {fmtMeta.supportsEmbeddedThumbnail && (
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5 }}>
                <span>{t('嵌入专辑封面', 'Embed Artwork')}</span>
                <button
                  type="button"
                  className={`studio-switch ${embedThumbnail ? 'on' : ''}`}
                  onClick={() => setEmbedThumbnail(!embedThumbnail)}
                />
              </div>
            )}

            {!fmtMeta.isVideo && (
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5 }}>
                <span>{t('首尾淡入淡出 (1.5s)', 'Fade In / Out (1.5s)')}</span>
                <button
                  type="button"
                  className={`studio-switch ${enableFadeInOut ? 'on' : ''}`}
                  onClick={() => setEnableFadeInOut(!enableFadeInOut)}
                />
              </div>
            )}

            {!fmtMeta.isVideo && !fmtMeta.isRingtone && (
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', fontSize: 12.5 }}>
                <span>{t('同步导出 .lrc 歌词', 'Save .lrc Lyrics')}</span>
                <button
                  type="button"
                  className={`studio-switch ${saveLyricsFile ? 'on' : ''}`}
                  onClick={() => setSaveLyricsFile(!saveLyricsFile)}
                />
              </div>
            )}
          </div>
        )}
      </div>

      <style>{`
        @keyframes spin {
          from { transform: rotate(0deg); }
          to { transform: rotate(360deg); }
        }
      `}</style>
    </div>
  )
}
