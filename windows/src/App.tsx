import React, { useCallback, useEffect, useRef, useState } from 'react'
import {
  ArrowDownCircle,
  AudioWaveform,
  ListMusic,
  Minus,
  SlidersHorizontal,
  Square,
  X,
} from 'lucide-react'
import {
  type AppSettings,
  type AudioQuality,
  type DownloadTaskItem,
  type EnvironmentInfo,
  type HistoryItem,
  type MediaFormat,
  type MediaMetadata,
  type PlaybackRepeatMode,
  type SearchResultItem,
  type SearchSource,
  type SidebarTab,
  type SystemProxySnapshot,
  type TrackLyrics,
  type VideoQuality,
  extractURLs,
  hasVideoAndPlaylistParams,
  isPurePlaylistURL,
  resolveIsEnglish,
} from '@shared/types'
import { I18nProvider } from './i18n'
import { DownloadStage } from './components/DownloadStage'
import { QueueView } from './components/QueueView'
import { HistoryView } from './components/HistoryView'
import { SettingsView } from './components/SettingsView'
import { MiniPlayerBar } from './components/MiniPlayerBar'

interface ActivePlayerTrack {
  filePath: string
  title: string
  uploader: string
  artworkURL?: string
}

const DEFAULT_SETTINGS: AppSettings = {
  outputDirectoryPath: 'Music',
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

export default function App() {
  const [selectedTab, setSelectedTab] = useState<SidebarTab>('download')
  const [settings, setSettings] = useState<AppSettings>(DEFAULT_SETTINGS)
  const [history, setHistory] = useState<HistoryItem[]>([])
  const [tasks, setTasks] = useState<DownloadTaskItem[]>([])
  const [envInfo, setEnvInfo] = useState<EnvironmentInfo>({
    ytDlp: { name: 'yt-dlp', path: null, version: null, bundled: false },
    ffmpeg: { name: 'ffmpeg', path: null, version: null, bundled: false },
    ffprobe: { name: 'ffprobe', path: null, version: null, bundled: false },
    isReady: false,
    platform: window.tunedrop?.platform || 'win32',
  })
  const [proxySnapshot, setProxySnapshot] = useState<SystemProxySnapshot>({
    preferredURL: null,
    source: 'Direct',
  })

  const isEn = resolveIsEnglish(
    settings.language,
    (typeof navigator !== 'undefined' && navigator.language) || 'en-US'
  )
  const t = useCallback((zh: string, en: string) => (isEn ? en : zh), [isEn])

  // Composer / Download state
  const [urlInput, setUrlInput] = useState('')
  const [isParsing, setIsParsing] = useState(false)
  const [parsingHost, setParsingHost] = useState('')
  const [parsingStatusText, setParsingStatusText] = useState(() =>
    resolveIsEnglish('system', (typeof navigator !== 'undefined' && navigator.language) || 'en-US')
      ? 'Connecting to media source...'
      : '落针探测音轨...'
  )
  const [parseError, setParseError] = useState<string | null>(null)
  const [parsedMedia, setParsedMedia] = useState<MediaMetadata | null>(null)
  const [preferPlaylist, setPreferPlaylist] = useState(false)
  const [selectedFormat, setSelectedFormat] = useState<MediaFormat>('mp3')
  const [selectedAudioQuality, setSelectedAudioQuality] = useState<AudioQuality>('0')
  const [selectedVideoQuality, setSelectedVideoQuality] = useState<VideoQuality>('1080')
  const [embedMetadata, setEmbedMetadata] = useState(true)
  const [embedThumbnail, setEmbedThumbnail] = useState(true)
  const [saveLyricsFile, setSaveLyricsFile] = useState(true)
  const [enableFadeInOut, setEnableFadeInOut] = useState(false)
  const [outputDir, setOutputDir] = useState('Music')
  const [customFileName, setCustomFileName] = useState('')
  const [trimStart, setTrimStart] = useState(0)
  const [trimEnd, setTrimEnd] = useState(0)
  const [activeStageTaskId, setActiveStageTaskId] = useState<string | null>(null)
  const [isDropHovering, setIsDropHovering] = useState(false)
  const [accentColor, setAccentColor] = useState<string | undefined>(undefined)
  const [repeatMode, setRepeatMode] = useState<PlaybackRepeatMode>('sequence')
  const [isUpdatingYtDlp, setIsUpdatingYtDlp] = useState(false)
  const [updateYtDlpMessage, setUpdateYtDlpMessage] = useState<string | null>(null)

  // Smart dual-source song search & online stream preview state
  const [isSearchActive, setIsSearchActive] = useState(false)
  const [isSearching, setIsSearching] = useState(false)
  const [searchQuery, setSearchQuery] = useState('')
  const [searchSource, setSearchSource] = useState<SearchSource>('youtube')
  const [searchResults, setSearchResults] = useState<SearchResultItem[]>([])
  const [searchError, setSearchError] = useState<string | null>(null)
  const [loadingPreviewID, setLoadingPreviewID] = useState<string | null>(null)
  const [quickDownloadedURLs, setQuickDownloadedURLs] = useState<Set<string>>(() => new Set())
  const searchReqIdRef = useRef(0)
  const previewReqIdRef = useRef(0)

  // System dark mode detection
  const [systemDark, setSystemDark] = useState(
    () => window.matchMedia?.('(prefers-color-scheme: dark)').matches ?? false
  )

  useEffect(() => {
    const mq = window.matchMedia?.('(prefers-color-scheme: dark)')
    if (!mq) return
    const onChange = (e: MediaQueryListEvent) => setSystemDark(e.matches)
    mq.addEventListener('change', onChange)
    return () => mq.removeEventListener('change', onChange)
  }, [])

  const isDark =
    settings.theme === 'dark' || (settings.theme === 'system' && systemDark)

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', isDark ? 'dark' : 'light')
  }, [isDark])

  // Audio player + Web Audio API live VU meter level
  const audioRef = useRef<HTMLAudioElement | null>(null)
  const audioCtxRef = useRef<AudioContext | null>(null)
  const analyserRef = useRef<AnalyserNode | null>(null)
  const liveAudioLevelRef = useRef<number>(0)
  const [currentTrack, setCurrentTrack] = useState<ActivePlayerTrack | null>(null)
  const [isAudioPlaying, setIsAudioPlaying] = useState(false)
  const [isAudioBuffering, setIsAudioBuffering] = useState(false)
  const [playerTime, setPlayerTime] = useState(0)
  const [playerDuration, setPlayerDuration] = useState(0)
  const [volume, setVolume] = useState(0.88)
  const [currentLyrics, setCurrentLyrics] = useState<TrackLyrics | null>(null)
  const [isLoadingLyrics, setIsLoadingLyrics] = useState(false)
  const [showLyricsOnStage, setShowLyricsOnStage] = useState(false)
  const lyricsReqIdRef = useRef(0)

  // Sample real audio RMS level at 60fps for the Analog VU Meter when playing!
  useEffect(() => {
    let rafId = 0
    const buf = new Uint8Array(256)
    const tick = () => {
      const analyser = analyserRef.current
      if (analyser && isAudioPlaying) {
        analyser.getByteTimeDomainData(buf)
        let sumSq = 0
        for (let i = 0; i < buf.length; i++) {
          const v = (buf[i] - 128) / 128
          sumSq += v * v
        }
        const rms = Math.sqrt(sumSq / buf.length)
        liveAudioLevelRef.current = Math.min(1, rms * 3.2)
      } else {
        liveAudioLevelRef.current = 0
      }
      rafId = requestAnimationFrame(tick)
    }
    rafId = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(rafId)
  }, [isAudioPlaying])

  const ensureAudioAnalyser = (audioEl: HTMLAudioElement) => {
    if (audioCtxRef.current) {
      if (audioCtxRef.current.state === 'suspended') {
        audioCtxRef.current.resume().catch(() => {})
      }
      return
    }
    try {
      const ctx = new AudioContext()
      const src = ctx.createMediaElementSource(audioEl)
      const analyser = ctx.createAnalyser()
      analyser.fftSize = 512
      src.connect(analyser)
      analyser.connect(ctx.destination)
      audioCtxRef.current = ctx
      analyserRef.current = analyser
    } catch {
      // fallback to simulated musical VU curve
    }
  }

  const playFile = useCallback((filePath: string, title: string, uploader: string, artworkURL?: string) => {
    const audioEl = audioRef.current
    if (!audioEl || !window.tunedrop) return
    ensureAudioAnalyser(audioEl)
    const mediaURL = window.tunedrop.getMediaFileURL(filePath)
    audioEl.src = mediaURL
    audioEl.volume = volume
    audioEl.play().catch(() => {})
    setCurrentTrack({ filePath, title, uploader, artworkURL })
    setShowLyricsOnStage(true)

    const reqId = ++lyricsReqIdRef.current
    setCurrentLyrics(null)
    setIsLoadingLyrics(true)
    window.tunedrop
      .fetchLyrics({ filePath, title, artistHint: uploader })
      .then((found) => {
        if (lyricsReqIdRef.current !== reqId) return
        setCurrentLyrics(found)
        setIsLoadingLyrics(false)
      })
      .catch(() => {
        if (lyricsReqIdRef.current !== reqId) return
        setIsLoadingLyrics(false)
      })
  }, [volume])

  const handleManualSearchLyrics = useCallback(
    (query: string) => {
      if (!currentTrack || !window.tunedrop) return
      const reqId = ++lyricsReqIdRef.current
      setIsLoadingLyrics(true)
      window.tunedrop
        .searchLyricsManually({
          query,
          filePath: currentTrack.filePath,
          duration: playerDuration > 0 ? playerDuration : undefined,
        })
        .then((found) => {
          if (lyricsReqIdRef.current !== reqId) return
          setCurrentLyrics(found)
          setIsLoadingLyrics(false)
        })
        .catch(() => {
          if (lyricsReqIdRef.current !== reqId) return
          setIsLoadingLyrics(false)
        })
    },
    [currentTrack, playerDuration]
  )

  const handleSeekAndPlay = useCallback((sec: number) => {
    const audioEl = audioRef.current
    if (!audioEl) return
    audioEl.currentTime = sec
    setPlayerTime(sec)
    if (audioEl.paused) {
      ensureAudioAnalyser(audioEl)
      audioEl.play().catch(() => {})
    }
  }, [])

  const togglePlayPause = useCallback(() => {
    const audioEl = audioRef.current
    if (!audioEl || !currentTrack) return
    if (audioEl.paused) {
      ensureAudioAnalyser(audioEl)
      audioEl.play().catch(() => {})
    } else {
      audioEl.pause()
    }
  }, [currentTrack])

  const cycleRepeatMode = useCallback(() => {
    setRepeatMode((prev) =>
      prev === 'sequence' ? 'repeatOne' : prev === 'repeatOne' ? 'shuffle' : 'sequence'
    )
  }, [])

  const playableHistory = history.filter((h) => h.fileExists)

  const playNextTrack = useCallback(
    (fromAutoEnd = false) => {
      if (fromAutoEnd && repeatMode === 'repeatOne') {
        const audioEl = audioRef.current
        if (audioEl) {
          audioEl.currentTime = 0
          audioEl.play().catch(() => {})
        }
        return
      }
      if (playableHistory.length === 0) {
        if (fromAutoEnd) setIsAudioPlaying(false)
        return
      }
      const curIdx = currentTrack
        ? playableHistory.findIndex((h) => h.filePath === currentTrack.filePath)
        : -1

      let target: HistoryItem
      if (repeatMode === 'shuffle' && playableHistory.length > 1) {
        let nextIdx = Math.floor(Math.random() * playableHistory.length)
        if (nextIdx === curIdx) {
          nextIdx = (curIdx + 1) % playableHistory.length
        }
        target = playableHistory[nextIdx]
      } else {
        const nextIdx = curIdx >= 0 ? (curIdx + 1) % playableHistory.length : 0
        target = playableHistory[nextIdx]
      }
      playFile(target.filePath, target.title, target.uploader, target.thumbnailURL)
    },
    [playableHistory, currentTrack, repeatMode, playFile]
  )

  const playPreviousTrack = useCallback(() => {
    if (playableHistory.length === 0) return
    const curIdx = currentTrack
      ? playableHistory.findIndex((h) => h.filePath === currentTrack.filePath)
      : 0
    const prevIdx = curIdx > 0 ? curIdx - 1 : playableHistory.length - 1
    const target = playableHistory[prevIdx]
    playFile(target.filePath, target.title, target.uploader, target.thumbnailURL)
  }, [playableHistory, currentTrack, playFile])

  const handleImportLocal = useCallback(
    async (mode: 'files' | 'folder') => {
      if (!window.tunedrop) return
      const res = await window.tunedrop.importLocalAudioDialog(mode)
      if (res.history) setHistory(res.history)
      if (res.firstPath && !currentTrack) {
        const found = res.history.find((h) => h.filePath === res.firstPath)
        if (found) {
          playFile(found.filePath, found.title, found.uploader, found.thumbnailURL)
        }
      }
    },
    [currentTrack, playFile]
  )

  const handleUpdateYtDlp = useCallback(async () => {
    if (!window.tunedrop || isUpdatingYtDlp) return
    setIsUpdatingYtDlp(true)
    setUpdateYtDlpMessage(t('正在连接官方源下载最新版解析引擎...', 'Fetching latest yt-dlp engine from official release...'))
    try {
      const res = await window.tunedrop.updateYtDlp()
      setEnvInfo(res.envInfo)
      setUpdateYtDlpMessage(res.message)
    } catch (e) {
      setUpdateYtDlpMessage(e instanceof Error ? e.message : t('更新失败', 'Update failed'))
    } finally {
      setIsUpdatingYtDlp(false)
    }
  }, [isUpdatingYtDlp, t])

  const stopPlayer = useCallback(() => {
    const audioEl = audioRef.current
    if (audioEl) {
      audioEl.pause()
      audioEl.removeAttribute('src')
      audioEl.load()
    }
    lyricsReqIdRef.current += 1
    setCurrentTrack(null)
    setIsAudioPlaying(false)
    setIsAudioBuffering(false)
    setPlayerTime(0)
    setPlayerDuration(0)
    setShowLyricsOnStage(false)
    setCurrentLyrics(null)
    setIsLoadingLyrics(false)
  }, [])

  // Bootstrap Electron state & subscribe to real-time IPC push updates
  useEffect(() => {
    if (!window.tunedrop) return
    window.tunedrop.getInitialState().then((state) => {
      setSettings(state.settings)
      setSelectedFormat(state.settings.defaultFormat)
      setSelectedAudioQuality(state.settings.defaultAudioQuality)
      setSelectedVideoQuality(state.settings.defaultVideoQuality)
      setEmbedMetadata(state.settings.embedMetadata)
      setEmbedThumbnail(state.settings.embedThumbnail)
      setSaveLyricsFile(state.settings.saveLyricsFile ?? true)
      setOutputDir(state.settings.outputDirectoryPath)
      setHistory(state.history)
      setTasks(state.tasks)
      setEnvInfo(state.envInfo)
      setProxySnapshot(state.proxySnapshot)
    })

    const unsubTasks = window.tunedrop.onTasksUpdated(setTasks)
    const unsubHistory = window.tunedrop.onHistoryUpdated(setHistory)
    return () => {
      unsubTasks()
      unsubHistory()
    }
  }, [])

  // Extract subtle warm dominant accent from album artwork
  const activeArt = parsedMedia?.thumbnailURL || currentTrack?.artworkURL
  useEffect(() => {
    if (!activeArt) {
      setAccentColor(undefined)
      return
    }
    const img = new Image()
    img.crossOrigin = 'anonymous'
    img.onload = () => {
      try {
        const c = document.createElement('canvas')
        c.width = 24
        c.height = 24
        const ctx = c.getContext('2d')
        if (!ctx) return
        ctx.drawImage(img, 0, 0, 24, 24)
        const data = ctx.getImageData(0, 0, 24, 24).data
        let rSum = 0
        let gSum = 0
        let bSum = 0
        let count = 0
        for (let i = 0; i < data.length; i += 4) {
          const r = data[i]
          const g = data[i + 1]
          const b = data[i + 2]
          const max = Math.max(r, g, b)
          const min = Math.min(r, g, b)
          if (max - min > 28 && max > 40 && min < 220) {
            rSum += r
            gSum += g
            bSum += b
            count++
          }
        }
        if (count > 8) {
          setAccentColor(`rgb(${Math.round(rSum / count)}, ${Math.round(gSum / count)}, ${Math.round(bSum / count)})`)
        } else {
          setAccentColor(undefined)
        }
      } catch {
        setAccentColor(undefined)
      }
    }
    img.onerror = () => setAccentColor(undefined)
    img.src =
      /^https?:\/\//i.test(activeArt) && window.tunedrop?.getArtworkProxyURL
        ? window.tunedrop.getArtworkProxyURL(activeArt)
        : activeArt
  }, [activeArt])

  // Parse logic
  const lastAutoParsedRef = useRef('')

  const startParsingURL = useCallback(
    async (rawURL?: string, forceAllowPlaylist?: boolean) => {
      const targetStr = rawURL ?? urlInput
      const urls = extractURLs(targetStr)
      if (urls.length !== 1) return
      const target = urls[0]
      let host = ''
      try {
        host = new URL(target).hostname.replace(/^www\./, '')
      } catch {
        host = ''
      }

      const allowPlaylist =
        forceAllowPlaylist !== undefined
          ? forceAllowPlaylist
          : isPurePlaylistURL(target)
            ? true
            : hasVideoAndPlaylistParams(target)
              ? preferPlaylist
              : false

      setSelectedTab('download')
      setIsParsing(true)
      setParsingHost(host)
      setParsingStatusText(t('落针探测媒体流...', 'Scanning media stream...'))
      setParseError(null)
      setActiveStageTaskId(null)

      try {
        const meta = await window.tunedrop.parseURL(target, allowPlaylist)
        setParsedMedia(meta)
        setCustomFileName('')
        setTrimStart(0)
        setTrimEnd(meta.duration || 0)
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err)
        if (!msg.includes('取消') && !/cancelled/i.test(msg)) {
          setParseError(msg)
        }
      } finally {
        setIsParsing(false)
      }
    },
    [urlInput, preferPlaylist, t]
  )

  const handleUrlInputChange = (nextVal: string) => {
    const delta = nextVal.length - urlInput.length
    setUrlInput(nextVal)
    if (delta > 12 && !isParsing) {
      const urls = extractURLs(nextVal)
      if (urls.length === 1 && urls[0] !== lastAutoParsedRef.current && parsedMedia?.originalURL !== urls[0]) {
        lastAutoParsedRef.current = urls[0]
        const allowPl = isPurePlaylistURL(urls[0])
        setPreferPlaylist(allowPl)
        startParsingURL(urls[0], allowPl)
      }
    }
  }

  const smartDefaultSearchSource = useCallback((): SearchSource => {
    if (isEn) return 'youtube'
    const hasProxy =
      settings.proxyMode === 'manual'
        ? settings.manualProxyURL.trim().length > 0
        : settings.proxyMode === 'disabled'
          ? false
          : Boolean(proxySnapshot.preferredURL)
    return hasProxy ? 'youtube' : 'bilibili'
  }, [isEn, settings.proxyMode, settings.manualProxyURL, proxySnapshot.preferredURL])

  const startSongSearch = useCallback(
    async (query: string, source: SearchSource) => {
      const trimmed = query.trim()
      if (!trimmed || !window.tunedrop) return
      const reqId = ++searchReqIdRef.current
      window.tunedrop.cancelParse().catch(() => {})
      setIsParsing(false)
      setSelectedTab('download')
      setParsedMedia(null)
      setParseError(null)
      setActiveStageTaskId(null)
      setIsSearchActive(true)
      setIsSearching(true)
      setSearchQuery(trimmed)
      setSearchSource(source)
      setSearchError(null)
      setSearchResults([])

      try {
        const items = await window.tunedrop.searchSongs({ query: trimmed, source, limit: 8 })
        if (searchReqIdRef.current !== reqId) return
        setSearchResults(items)
      } catch (err) {
        if (searchReqIdRef.current !== reqId) return
        const msg = err instanceof Error ? err.message : String(err)
        if (!msg.includes('取消') && !/cancelled/i.test(msg)) {
          setSearchError(msg)
        }
      } finally {
        if (searchReqIdRef.current === reqId) {
          setIsSearching(false)
        }
      }
    },
    []
  )

  const handleSubmitInput = useCallback(() => {
    const urls = extractURLs(urlInput)
    if (urls.length === 1) {
      setIsSearchActive(false)
      startParsingURL(urls[0])
    } else if (urls.length > 1) {
      setIsSearchActive(false)
      setParsedMedia(null)
    } else {
      const trimmed = urlInput.trim()
      if (!trimmed) return
      startSongSearch(trimmed, isSearchActive ? searchSource : smartDefaultSearchSource())
    }
  }, [urlInput, isSearchActive, searchSource, smartDefaultSearchSource, startParsingURL, startSongSearch])

  const handlePreviewSearchItem = useCallback(
    async (item: SearchResultItem) => {
      const audioEl = audioRef.current
      if (!audioEl || !window.tunedrop) return
      if (currentTrack?.filePath === item.url) {
        togglePlayPause()
        return
      }
      const reqId = ++previewReqIdRef.current
      setLoadingPreviewID(item.id)
      try {
        const info = await window.tunedrop.resolvePreviewStream(item.url)
        if (previewReqIdRef.current !== reqId) return
        setLoadingPreviewID(null)
        ensureAudioAnalyser(audioEl)
        audioEl.src = window.tunedrop.getStreamProxyURL(
          info.streamURL,
          info.referer,
          info.userAgent
        )
        audioEl.volume = volume
        audioEl.play().catch(() => {})
        setCurrentTrack({
          filePath: item.url,
          title: item.title,
          uploader:
            item.uploader ||
            (item.source === 'youtube'
              ? 'YouTube'
              : item.source === 'soundcloud'
                ? 'SoundCloud'
                : t('B站', 'Bilibili')),
          artworkURL: item.thumbnailURL,
        })
        // Preload synced lyrics silently while staying on the search list!
        const lReq = ++lyricsReqIdRef.current
        setCurrentLyrics(null)
        setIsLoadingLyrics(true)
        window.tunedrop
          .fetchLyrics({
            filePath: item.url,
            title: item.title,
            artistHint: item.uploader,
            duration: info.duration ?? item.duration,
          })
          .then((found) => {
            if (lyricsReqIdRef.current !== lReq) return
            setCurrentLyrics(found)
            setIsLoadingLyrics(false)
          })
          .catch(() => {
            if (lyricsReqIdRef.current !== lReq) return
            setIsLoadingLyrics(false)
          })
      } catch {
        if (previewReqIdRef.current === reqId) {
          setLoadingPreviewID(null)
        }
      }
    },
    [currentTrack, togglePlayPause, volume]
  )

  const handleSelectSearchItem = useCallback((item: SearchResultItem) => {
    const meta: MediaMetadata = {
      id: item.id,
      originalURL: item.url,
      title: item.title,
      uploader: item.uploader,
      duration: item.duration,
      thumbnailURL: item.thumbnailURL,
      webpageURL: item.url,
      extractor:
        item.source === 'youtube'
          ? 'YouTube'
          : item.source === 'soundcloud'
            ? 'SoundCloud'
            : t('B站', 'Bilibili'),
      isPlaylist: false,
      playlistEntries: [],
    }
    setParsedMedia(meta)
    setActiveStageTaskId(null)
    setCustomFileName('')
    setTrimStart(0)
    setTrimEnd(item.duration || 0)
  }, [])

  const handleQuickDownloadSearchItem = useCallback(
    async (item: SearchResultItem) => {
      if (!window.tunedrop || !envInfo.isReady) return
      await window.tunedrop.enqueueDownload({
        url: item.url,
        titleHint: item.title,
        uploaderHint: item.uploader,
        thumbnailURL: item.thumbnailURL,
        durationHint: item.duration,
        format: selectedFormat,
        audioQuality: selectedAudioQuality,
        videoQuality: selectedVideoQuality,
        outputDirectoryPath: outputDir,
        embedMetadata,
        embedThumbnail,
        enableFadeInOut,
        saveLyricsFile,
      })
      setQuickDownloadedURLs((prev) => new Set(prev).add(item.url))
    },
    [envInfo.isReady, selectedFormat, selectedAudioQuality, selectedVideoQuality, outputDir, embedMetadata, embedThumbnail, enableFadeInOut, saveLyricsFile]
  )

  const handlePasteFromClipboard = useCallback(async () => {
    if (!window.tunedrop) return
    const text = (await window.tunedrop.readClipboardText()).trim()
    if (!text) return
    setUrlInput(text)
    const urls = extractURLs(text)
    if (urls.length === 1) {
      setIsSearchActive(false)
      lastAutoParsedRef.current = urls[0]
      const allowPl = isPurePlaylistURL(urls[0])
      setPreferPlaylist(allowPl)
      startParsingURL(urls[0], allowPl)
    } else if (urls.length === 0) {
      startSongSearch(text, smartDefaultSearchSource())
    }
  }, [startParsingURL, startSongSearch, smartDefaultSearchSource])

  // Global keyboard shortcuts: Ctrl/Cmd+V anywhere to paste & spin, Space to play/pause
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      const tag = (e.target as HTMLElement | null)?.tagName
      const inInput = tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT'
      if (!inInput && (e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'v') {
        e.preventDefault()
        handlePasteFromClipboard()
      } else if (!inInput && e.code === 'Space' && currentTrack) {
        e.preventDefault()
        togglePlayPause()
      }
    }
    window.addEventListener('keydown', onKeyDown)
    return () => window.removeEventListener('keydown', onKeyDown)
  }, [handlePasteFromClipboard, togglePlayPause, currentTrack])

  // Global Drag & Drop URL or local audio files/folders onto window
  const handleDrop = async (e: React.DragEvent) => {
    e.preventDefault()
    setIsDropHovering(false)

    // 1. Check dropped local audio files or music folders first
    const droppedFiles = Array.from(e.dataTransfer.files || [])
    if (droppedFiles.length > 0 && window.tunedrop) {
      const localPaths = droppedFiles
        .map((f) => window.tunedrop.getPathForDroppedFile(f))
        .filter((p) => Boolean(p))
      if (localPaths.length > 0) {
        const res = await window.tunedrop.importDroppedFiles(localPaths)
        if (res.history) setHistory(res.history)
        if (res.firstPath) {
          const found = res.history.find((h) => h.filePath === res.firstPath)
          if (found) {
            playFile(found.filePath, found.title, found.uploader, found.thumbnailURL)
          }
          return
        }
      }
    }

    // 2. Otherwise inspect dropped URL text
    const dropped =
      e.dataTransfer.getData('text/uri-list') || e.dataTransfer.getData('text/plain') || ''
    const urls = extractURLs(dropped)
    if (urls.length > 0) {
      setUrlInput(urls.join('\n'))
      if (urls.length === 1) {
        lastAutoParsedRef.current = urls[0]
        const allowPl = isPurePlaylistURL(urls[0])
        setPreferPlaylist(allowPl)
        startParsingURL(urls[0], allowPl)
      }
    }
  }

  const handleClearComposer = () => {
    window.tunedrop?.cancelSearch().catch(() => {})
    setUrlInput('')
    setParsedMedia(null)
    setParseError(null)
    setActiveStageTaskId(null)
    setCustomFileName('')
    setTrimStart(0)
    setTrimEnd(0)
    setIsSearchActive(false)
    setIsSearching(false)
    setSearchResults([])
    setSearchError(null)
    lastAutoParsedRef.current = ''
  }

  const handleBackFromParsed = () => {
    setParsedMedia(null)
    setActiveStageTaskId(null)
    setCustomFileName('')
    setTrimStart(0)
    setTrimEnd(0)
    if (!isSearchActive) {
      setUrlInput('')
      lastAutoParsedRef.current = ''
    }
  }

  const handleEnqueueSelection = async () => {
    if (!window.tunedrop) return
    if (parsedMedia && parsedMedia.isPlaylist) {
      const picked = parsedMedia.playlistEntries.filter((e) => e.isSelected)
      for (const entry of picked) {
        await window.tunedrop.enqueueDownload({
          url: entry.url,
          titleHint: entry.title,
          uploaderHint: entry.uploader || parsedMedia.uploader,
          thumbnailURL: entry.thumbnailURL || parsedMedia.thumbnailURL,
          durationHint: entry.duration,
          format: selectedFormat,
          audioQuality: selectedAudioQuality,
          videoQuality: selectedVideoQuality,
          outputDirectoryPath: outputDir,
          embedMetadata,
          embedThumbnail,
          enableFadeInOut,
          saveLyricsFile,
        })
      }
      setSelectedTab('queue')
      return
    }

    if (parsedMedia) {
      const total = parsedMedia.duration || 0
      const trimmed = total > 1 && (trimStart > 0.5 || trimEnd < total - 0.5)
      const task = await window.tunedrop.enqueueDownload({
        url: parsedMedia.webpageURL || parsedMedia.originalURL,
        titleHint: parsedMedia.title,
        uploaderHint: parsedMedia.uploader,
        thumbnailURL: parsedMedia.thumbnailURL,
        durationHint: parsedMedia.duration,
        format: selectedFormat,
        audioQuality: selectedAudioQuality,
        videoQuality: selectedVideoQuality,
        clipRange: trimmed ? { startSeconds: trimStart, endSeconds: trimEnd } : undefined,
        outputDirectoryPath: outputDir,
        customFileName: customFileName.trim() || undefined,
        embedMetadata,
        embedThumbnail,
        enableFadeInOut,
        saveLyricsFile,
      })
      setActiveStageTaskId(task.id)
      return
    }

    // Batch URLs
    const urls = extractURLs(urlInput)
    if (urls.length > 1) {
      for (const link of urls) {
        await window.tunedrop.enqueueDownload({
          url: link,
          format: selectedFormat,
          audioQuality: selectedAudioQuality,
          videoQuality: selectedVideoQuality,
          outputDirectoryPath: outputDir,
          embedMetadata,
          embedThumbnail,
          enableFadeInOut,
          saveLyricsFile,
        })
      }
      handleClearComposer()
      setSelectedTab('queue')
    }
  }

  const activeStageTask = activeStageTaskId
    ? tasks.find((t) => t.id === activeStageTaskId) || null
    : null

  const activeDownloadCount = tasks.filter((t) =>
    ['queued', 'preparing', 'downloading', 'converting'].includes(t.status)
  ).length

  const isMac = window.tunedrop?.platform === 'darwin'

  return (
    <I18nProvider language={settings.language}>
    <div
      className="studio-shell"
      onDragOver={(e) => {
        e.preventDefault()
        if (!isDropHovering) setIsDropHovering(true)
      }}
      onDragLeave={(e) => {
        if (e.currentTarget === e.target) setIsDropHovering(false)
      }}
      onDrop={handleDrop}
    >
      {/* Hidden native HTML5 audio engine */}
      <audio
        ref={audioRef}
        crossOrigin="anonymous"
        onLoadStart={() => setIsAudioBuffering(true)}
        onWaiting={() => setIsAudioBuffering(true)}
        onCanPlay={() => setIsAudioBuffering(false)}
        onPlaying={() => {
          setIsAudioPlaying(true)
          setIsAudioBuffering(false)
        }}
        onPlay={() => setIsAudioPlaying(true)}
        onPause={() => {
          setIsAudioPlaying(false)
          setIsAudioBuffering(false)
        }}
        onError={() => {
          setIsAudioPlaying(false)
          setIsAudioBuffering(false)
        }}
        onEnded={() => playNextTrack(true)}
        onTimeUpdate={(e) => setPlayerTime(e.currentTarget.currentTime)}
        onLoadedMetadata={(e) => setPlayerDuration(e.currentTarget.duration || 0)}
      />

      {/* Subtle Dynamic Artwork Ambient Aura */}
      <div
        className="ambient-aura"
        style={{
          opacity: accentColor ? (isDark ? 0.16 : 0.11) : 0,
          background: accentColor
            ? `radial-gradient(circle at 28% 50%, ${accentColor}, transparent 58%)`
            : 'none',
        }}
      />

      {/* Top Frameless Drag Bar + Floating Liquid Glass Navigation Pill */}
      <header className="top-bar">
        <div className="top-bar-left" style={{ paddingLeft: isMac ? 68 : 4 }}>
          {!isMac && (
            <span className="brand-status">
              <span className={`brand-dot ${envInfo.isReady ? '' : 'warn'}`} />
              TuneDrop
            </span>
          )}
        </div>

        <nav className="nav-pill no-drag">
          <button
            type="button"
            className={`nav-tab ${selectedTab === 'download' ? 'active' : ''}`}
            onClick={() => setSelectedTab('download')}
          >
            <AudioWaveform size={14} /> {t('下载', 'Discover')}
          </button>
          <button
            type="button"
            className={`nav-tab ${selectedTab === 'queue' ? 'active' : ''}`}
            onClick={() => setSelectedTab('queue')}
          >
            <ArrowDownCircle size={14} /> {t('队列', 'Queue')}
            {activeDownloadCount > 0 && <span className="nav-badge">{activeDownloadCount}</span>}
          </button>
          <button
            type="button"
            className={`nav-tab ${selectedTab === 'history' ? 'active' : ''}`}
            onClick={() => setSelectedTab('history')}
          >
            <ListMusic size={14} /> {t('音乐库', 'Library')}
          </button>
          <button
            type="button"
            className={`nav-tab ${selectedTab === 'settings' ? 'active' : ''}`}
            onClick={() => setSelectedTab('settings')}
          >
            <SlidersHorizontal size={14} /> {t('设置', 'Settings')}
          </button>
        </nav>

        <div className="top-bar-right">
          {isMac && (
            <span className="brand-status">
              <span className={`brand-dot ${envInfo.isReady ? '' : 'warn'}`} />
              TuneDrop
            </span>
          )}
          {!isMac && (
            <div className="win-controls no-drag">
              <button
                type="button"
                className="win-btn"
                onClick={() => window.tunedrop?.windowMinimize()}
                title={t('最小化', 'Minimize')}
              >
                <Minus size={14} />
              </button>
              <button
                type="button"
                className="win-btn"
                onClick={() => window.tunedrop?.windowToggleMaximize()}
                title={t('最大化', 'Maximize')}
              >
                <Square size={11} />
              </button>
              <button
                type="button"
                className="win-btn close"
                onClick={() => window.tunedrop?.windowClose()}
                title={t('关闭', 'Close')}
              >
                <X size={14} />
              </button>
            </div>
          )}
        </div>
      </header>

      {/* Main Content Stage */}
      <main className="stage-root">
        {selectedTab === 'download' && (
          <DownloadStage
            urlInput={urlInput}
            setUrlInput={handleUrlInputChange}
            isParsing={isParsing}
            parsingHost={parsingHost}
            parsingStatusText={parsingStatusText}
            parseError={parseError}
            clearParseError={() => setParseError(null)}
            parsedMedia={parsedMedia}
            preferPlaylist={preferPlaylist}
            onTogglePreferPlaylist={(allow) => {
              setPreferPlaylist(allow)
              if (parsedMedia) startParsingURL(parsedMedia.originalURL, allow)
            }}
            onTogglePlaylistEntry={(entryId) => {
              setParsedMedia((prev) =>
                prev
                  ? {
                      ...prev,
                      playlistEntries: prev.playlistEntries.map((e) =>
                        e.id === entryId ? { ...e, isSelected: !e.isSelected } : e
                      ),
                    }
                  : prev
              )
            }}
            onSetAllPlaylistEntries={(selected) => {
              setParsedMedia((prev) =>
                prev
                  ? {
                      ...prev,
                      playlistEntries: prev.playlistEntries.map((e) => ({ ...e, isSelected: selected })),
                    }
                  : prev
              )
            }}
            selectedFormat={selectedFormat}
            setSelectedFormat={setSelectedFormat}
            selectedAudioQuality={selectedAudioQuality}
            setSelectedAudioQuality={setSelectedAudioQuality}
            selectedVideoQuality={selectedVideoQuality}
            setSelectedVideoQuality={setSelectedVideoQuality}
            embedMetadata={embedMetadata}
            setEmbedMetadata={setEmbedMetadata}
            embedThumbnail={embedThumbnail}
            setEmbedThumbnail={setEmbedThumbnail}
            enableFadeInOut={enableFadeInOut}
            setEnableFadeInOut={setEnableFadeInOut}
            saveLyricsFile={saveLyricsFile}
            setSaveLyricsFile={setSaveLyricsFile}
            outputDir={outputDir}
            onChooseOutputFolder={async () => {
              const dir = await window.tunedrop?.chooseOutputFolder(outputDir)
              if (dir) setOutputDir(dir)
            }}
            customFileName={customFileName}
            setCustomFileName={setCustomFileName}
            trimStart={trimStart}
            trimEnd={trimEnd}
            onChangeTrim={(s, e) => {
              setTrimStart(s)
              setTrimEnd(e)
            }}
            onResetTrim={() => {
              setTrimStart(0)
              setTrimEnd(parsedMedia?.duration || 0)
            }}
            activeStageTask={activeStageTask}
            clearActiveStageTask={() => setActiveStageTaskId(null)}
            history={history}
            settings={settings}
            envInfo={envInfo}
            proxySnapshot={proxySnapshot}
            isDropHovering={isDropHovering}
            isDark={isDark}
            accentColor={accentColor}
            hasMiniPlayer={Boolean(currentTrack)}
            playingFilePath={currentTrack?.filePath || null}
            playingTrackTitle={currentTrack?.title}
            playingArtworkURL={currentTrack?.artworkURL}
            isAudioPlaying={isAudioPlaying}
            playerCurrentTime={playerTime}
            playerDuration={playerDuration}
            liveAudioLevelRef={liveAudioLevelRef}
            currentLyrics={currentLyrics}
            isLoadingLyrics={isLoadingLyrics}
            showLyricsOnStage={showLyricsOnStage}
            onSetShowLyricsOnStage={setShowLyricsOnStage}
            onSeekAudio={handleSeekAndPlay}
            onManualSearchLyrics={handleManualSearchLyrics}
            isSearchActive={isSearchActive}
            isSearching={isSearching}
            searchQuery={searchQuery}
            searchSource={searchSource}
            searchResults={searchResults}
            searchError={searchError}
            loadingPreviewID={loadingPreviewID}
            quickDownloadedURLs={quickDownloadedURLs}
            onSubmitInput={handleSubmitInput}
            onCancelSearch={() => {
              window.tunedrop?.cancelSearch()
              setIsSearching(false)
            }}
            onSwitchSearchSource={(src) => startSongSearch(searchQuery, src)}
            onPreviewSearchItem={handlePreviewSearchItem}
            onSelectSearchItem={handleSelectSearchItem}
            onQuickDownloadSearchItem={handleQuickDownloadSearchItem}
            onCloseSearch={() => {
              window.tunedrop?.cancelSearch()
              setIsSearchActive(false)
              setIsSearching(false)
              setSearchResults([])
              setSearchError(null)
            }}
            onBackFromParsed={handleBackFromParsed}
            onPasteFromClipboard={handlePasteFromClipboard}
            onStartParse={() => startParsingURL()}
            onCancelParse={() => {
              window.tunedrop?.cancelParse()
              setIsParsing(false)
            }}
            onClearComposer={handleClearComposer}
            onEnqueueSelection={handleEnqueueSelection}
            onCancelTask={(id) => window.tunedrop?.cancelTask(id)}
            onRetryTask={(id) => window.tunedrop?.retryTask(id)}
            onPlayFile={playFile}
            onTogglePlayPause={togglePlayPause}
            onRevealFile={(p) => window.tunedrop?.revealInFolder(p)}
            onLoadHistoryURL={(url) => {
              if (url.startsWith('local://')) return
              setUrlInput(url)
              lastAutoParsedRef.current = url
              startParsingURL(url, false)
            }}
            onOpenSettings={() => setSelectedTab('settings')}
          />
        )}

        {selectedTab === 'queue' && (
          <QueueView
            tasks={tasks}
            playingFilePath={currentTrack?.filePath || null}
            isAudioPlaying={isAudioPlaying}
            hasMiniPlayer={Boolean(currentTrack)}
            onCancel={(id) => window.tunedrop?.cancelTask(id)}
            onRetry={(id) => window.tunedrop?.retryTask(id)}
            onRemove={(id) => window.tunedrop?.removeTask(id)}
            onClearFinished={() => window.tunedrop?.clearFinishedTasks()}
            onReveal={(p) => window.tunedrop?.revealInFolder(p)}
            onPlay={playFile}
            onTogglePlayPause={togglePlayPause}
          />
        )}

        {selectedTab === 'history' && (
          <HistoryView
            items={history}
            playingFilePath={currentTrack?.filePath || null}
            isAudioPlaying={isAudioPlaying}
            hasMiniPlayer={Boolean(currentTrack)}
            onPlay={(item) => playFile(item.filePath, item.title, item.uploader, item.thumbnailURL)}
            onTogglePlayPause={togglePlayPause}
            onImportLocalFiles={() => handleImportLocal('files')}
            onImportLocalFolder={() => handleImportLocal('folder')}
            onReveal={(p) => window.tunedrop?.revealInFolder(p)}
            onReloadURL={(url) => {
              if (url.startsWith('local://')) return
              setUrlInput(url)
              lastAutoParsedRef.current = url
              startParsingURL(url, false)
            }}
            onDelete={(id) => window.tunedrop?.deleteHistoryItem(id)}
            onClearAll={() => window.tunedrop?.clearHistory()}
          />
        )}

        {selectedTab === 'settings' && (
          <SettingsView
            settings={settings}
            envInfo={envInfo}
            proxySnapshot={proxySnapshot}
            hasMiniPlayer={Boolean(currentTrack)}
            isUpdatingYtDlp={isUpdatingYtDlp}
            updateYtDlpMessage={updateYtDlpMessage}
            onUpdateSettings={async (next) => {
              setSettings(next)
              setSelectedFormat(next.defaultFormat)
              setSelectedAudioQuality(next.defaultAudioQuality)
              setSelectedVideoQuality(next.defaultVideoQuality)
              setEmbedMetadata(next.embedMetadata)
              setEmbedThumbnail(next.embedThumbnail)
              setSaveLyricsFile(next.saveLyricsFile)
              setOutputDir(next.outputDirectoryPath)
              await window.tunedrop?.saveSettings(next)
            }}
            onChooseDefaultFolder={async () => {
              const dir = await window.tunedrop?.chooseOutputFolder(settings.outputDirectoryPath)
              if (!dir) return
              const next = { ...settings, outputDirectoryPath: dir }
              setSettings(next)
              setOutputDir(dir)
              await window.tunedrop?.saveSettings(next)
            }}
            onRefreshEnv={async () => {
              const env = await window.tunedrop?.refreshEnvironment()
              if (env) setEnvInfo(env)
            }}
            onUpdateYtDlp={handleUpdateYtDlp}
            onRefreshProxy={async () => {
              const snap = await window.tunedrop?.refreshProxy()
              if (snap) setProxySnapshot(snap)
            }}
          />
        )}
      </main>

      {/* Floating Mini Audio Player */}
      {currentTrack && (
        <MiniPlayerBar
          title={currentTrack.title}
          uploader={currentTrack.uploader}
          artworkURL={
            !/^https?:\/\//i.test(currentTrack.filePath) && window.tunedrop?.getLocalCoverURL
              ? window.tunedrop.getLocalCoverURL(currentTrack.filePath, currentTrack.artworkURL)
              : currentTrack.artworkURL &&
                  /^https?:\/\//i.test(currentTrack.artworkURL) &&
                  window.tunedrop?.getArtworkProxyURL
                ? window.tunedrop.getArtworkProxyURL(currentTrack.artworkURL)
                : currentTrack.artworkURL
          }
          isPlaying={isAudioPlaying}
          isBuffering={isAudioBuffering}
          currentTime={playerTime}
          duration={playerDuration}
          volume={volume}
          repeatMode={repeatMode}
          hasTrackNav={playableHistory.length > 0}
          onCycleRepeatMode={cycleRepeatMode}
          onPrev={playPreviousTrack}
          onNext={() => playNextTrack(false)}
          onTogglePlayPause={togglePlayPause}
          onSeek={(sec) => {
            if (audioRef.current) audioRef.current.currentTime = sec
            setPlayerTime(sec)
          }}
          onVolumeChange={(vol) => {
            setVolume(vol)
            if (audioRef.current) audioRef.current.volume = vol
          }}
          onStop={stopPlayer}
        />
      )}

      {/* Drag & Drop Glass Overlay */}
      {isDropHovering && (
        <div className="drop-overlay">
          <AudioWaveform size={36} />
          <div style={{ fontSize: 16, fontWeight: 700 }}>
            {t('松手落针 · 支持链接与本地音乐', 'Drop URL or Local Audio Files to Spin')}
          </div>
        </div>
      )}
    </div>
    </I18nProvider>
  )
}
