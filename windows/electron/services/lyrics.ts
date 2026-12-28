import fs from 'node:fs'
import path from 'node:path'
import crypto from 'node:crypto'
import { app } from 'electron'
import type { LyricLine, TrackLyrics } from '../../shared/types'

interface CleanedQuery {
  track: string
  artist: string
  combined: string
}

function getCacheDir(): string {
  const dir = path.join(app.getPath('userData'), 'TuneDropData', 'lyrics_cache')
  fs.mkdirSync(dir, { recursive: true })
  return dir
}

function makeCacheKey(seed: string): string {
  return crypto.createHash('sha256').update(seed).digest('hex').slice(0, 32)
}

function loadCached(key: string): TrackLyrics | null {
  try {
    const file = path.join(getCacheDir(), `${key}.json`)
    const raw = fs.readFileSync(file, 'utf-8')
    const parsed = JSON.parse(raw) as TrackLyrics
    if (parsed && Array.isArray(parsed.lines) && parsed.lines.length > 0) {
      return parsed
    }
  } catch {
    // cache miss
  }
  return null
}

function saveCached(key: string, lyrics: TrackLyrics) {
  try {
    const file = path.join(getCacheDir(), `${key}.json`)
    fs.writeFileSync(file, JSON.stringify(lyrics), 'utf-8')
  } catch {
    // ignore
  }
}

function stripLeadingTrackNumber(s: string): string {
  return s.replace(/^\d{1,2}[\s._-]+/, '').trim()
}

export function cleanLyricsQuery(rawTitle: string, artistHint = ''): CleanedQuery {
  let s = rawTitle.trim()
  s = s.replace(/\.(mp3|m4a|flac|wav|mp4|webm)$/i, '')

  const noisePatterns = [
    /\[[^\]]*\]/gi,
    /\([^)]*(?:official|mv|video|audio|lyric|live|hd|4k|hq|remaster|ver|version|feat|ft\.|完整|高清|无损|官方|现场|纯享|动态歌词|歌词)[^)]*\)/gi,
    /【[^】]*】/g,
    /（[^）]*）/g,
    /\b(?:official\s+(?:music\s+)?video|official\s+audio|official\s+mv|lyric\s+video|music\s+video|mv|4k|hd|hq)\b/gi,
  ]
  for (const pat of noisePatterns) {
    s = s.replace(pat, ' ')
  }
  s = s.replace(/\s+/g, ' ').trim()

  let artist = ''
  let track = s

  for (const sep of [' - ', ' – ', ' — ', '｜', ' | ']) {
    const idx = s.indexOf(sep)
    if (idx > 0) {
      const left = s.slice(0, idx).trim()
      const right = s.slice(idx + sep.length).trim()
      if (left && right) {
        artist = left
        track = stripLeadingTrackNumber(right)
        break
      }
    }
  }

  // Handle "宋冬野 03 鸽子" or "Artist 01. Track"
  if (!artist) {
    const m = s.match(/^(.+?)\s+\d{1,2}[\s._-]+\s*(.+)$/)
    if (m && m[1].trim() && m[2].trim()) {
      artist = m[1].trim()
      track = m[2].trim()
    }
  }

  if (!artist) {
    track = stripLeadingTrackNumber(s)
    const hint = artistHint.trim()
    const generic = new Set(['MP3', 'M4A', 'FLAC', 'WAV', 'MP4', 'FLAC 无损', 'WAV 无损', 'MP4 原视频'])
    if (hint && !generic.has(hint)) {
      artist = hint.replace(/\s*-\s*topic$/i, '').trim()
    }
  }

  const combined = [artist, track].filter(Boolean).join(' ')
  return { track, artist, combined }
}

export function parseLRC(raw: string): LyricLine[] {
  const tagRe = /\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]/g
  const entries: { time: number; text: string }[] = []

  for (const rawLine of raw.split(/\r?\n/)) {
    const line = rawLine.trim()
    if (!line) continue
    const times: number[] = []
    let match: RegExpExecArray | null
    tagRe.lastIndex = 0
    while ((match = tagRe.exec(line)) !== null) {
      const mins = Number(match[1]) || 0
      const secs = Number(match[2]) || 0
      const msRaw = match[3] || '0'
      const frac =
        msRaw.length === 1
          ? Number(msRaw) / 10
          : msRaw.length === 2
            ? Number(msRaw) / 100
            : Number(msRaw) / 1000
      times.push(mins * 60 + secs + frac)
    }
    if (times.length === 0) continue
    const text = line.replace(tagRe, '').trim()
    if (!text) continue
    for (const t of times) {
      entries.push({ time: t, text })
    }
  }

  entries.sort((a, b) => a.time - b.time)
  return entries.map((e, id) => ({ id, time: e.time, text: e.text }))
}

function loadLocalSidecarLRC(audioPath: string, title: string, artist: string): TrackLyrics | null {
  try {
    const parsed = path.parse(audioPath)
    const lrcPath = path.join(parsed.dir, `${parsed.name}.lrc`)
    if (!fs.existsSync(lrcPath)) return null
    const raw = fs.readFileSync(lrcPath, 'utf-8')
    const lines = parseLRC(raw)
    if (lines.length === 0) return null
    return {
      lines,
      isSynced: true,
      source: 'LOCAL',
      matchedTitle: title,
      matchedArtist: artist,
    }
  } catch {
    return null
  }
}

async function fetchWithTimeout(url: string, headers: Record<string, string>, ms = 9000): Promise<Response> {
  const controller = new AbortController()
  const timer = setTimeout(() => controller.abort(), ms)
  try {
    return await fetch(url, { headers, signal: controller.signal })
  } finally {
    clearTimeout(timer)
  }
}

interface LRCLibItem {
  trackName?: string
  artistName?: string
  duration?: number
  syncedLyrics?: string
  plainLyrics?: string
}

async function fetchFromLRCLIB(query: CleanedQuery, expectedDuration?: number): Promise<TrackLyrics | null> {
  const urls: string[] = []
  if (query.track && query.artist) {
    const params = new URLSearchParams({ track_name: query.track, artist_name: query.artist })
    urls.push(`https://lrclib.net/api/search?${params.toString()}`)
  }
  if (query.combined) {
    const params = new URLSearchParams({ q: query.combined })
    urls.push(`https://lrclib.net/api/search?${params.toString()}`)
  }

  for (const url of urls) {
    try {
      const resp = await fetchWithTimeout(url, { 'User-Agent': 'TuneDrop/2.1 (https://tunedrop.app)' })
      if (!resp.ok) continue
      const items = (await resp.json()) as LRCLibItem[]
      if (!Array.isArray(items) || items.length === 0) continue

      const sorted = [...items].sort((a, b) => {
        const aSync = Boolean(a.syncedLyrics)
        const bSync = Boolean(b.syncedLyrics)
        if (aSync !== bSync) return aSync ? -1 : 1
        if (expectedDuration && expectedDuration > 10) {
          const da = Math.abs((a.duration ?? expectedDuration) - expectedDuration)
          const db = Math.abs((b.duration ?? expectedDuration) - expectedDuration)
          return da - db
        }
        return 0
      })

      for (const best of sorted) {
        if (best.syncedLyrics) {
          const lines = parseLRC(best.syncedLyrics)
          if (lines.length > 0) {
            return {
              lines,
              isSynced: true,
              source: 'LRCLIB',
              matchedTitle: best.trackName || query.track,
              matchedArtist: best.artistName || query.artist,
            }
          }
        }
      }

      const plainBest = sorted.find((i) => Boolean(i.plainLyrics))
      if (plainBest?.plainLyrics) {
        const lines: LyricLine[] = plainBest.plainLyrics
          .split(/\r?\n/)
          .map((l) => l.trim())
          .filter(Boolean)
          .map((text, idx) => ({ id: idx, time: idx * 3, text }))
        if (lines.length > 0) {
          return {
            lines,
            isSynced: false,
            source: 'LRCLIB',
            matchedTitle: plainBest.trackName || query.track,
            matchedArtist: plainBest.artistName || query.artist,
          }
        }
      }
    } catch {
      // try next url
    }
  }
  return null
}

async function fetchFromNetEase(query: CleanedQuery, expectedDuration?: number): Promise<TrackLyrics | null> {
  if (!query.combined) return null
  try {
    const searchParams = new URLSearchParams({ s: query.combined, type: '1', limit: '5' })
    const resp = await fetchWithTimeout(
      `https://music.163.com/api/search/get/web?${searchParams.toString()}`,
      {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
        Referer: 'https://music.163.com/',
      }
    )
    if (!resp.ok) return null
    const data = (await resp.json()) as {
      result?: {
        songs?: Array<{
          id: number
          name?: string
          duration?: number
          artists?: Array<{ name?: string }>
        }>
      }
    }
    const songs = data.result?.songs || []
    if (songs.length === 0) return null

    const sorted = [...songs].sort((a, b) => {
      if (expectedDuration && expectedDuration > 10) {
        const da = Math.abs((a.duration ?? expectedDuration * 1000) / 1000 - expectedDuration)
        const db = Math.abs((b.duration ?? expectedDuration * 1000) / 1000 - expectedDuration)
        return da - db
      }
      return 0
    })

    for (const song of sorted.slice(0, 3)) {
      const lResp = await fetchWithTimeout(
        `https://music.163.com/api/song/lyric?id=${song.id}&lv=1&tv=-1`,
        {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
          Referer: 'https://music.163.com/',
        }
      )
      if (!lResp.ok) continue
      const lData = (await lResp.json()) as { lrc?: { lyric?: string } }
      const rawLrc = lData.lrc?.lyric
      if (!rawLrc) continue
      const lines = parseLRC(rawLrc)
      if (lines.length > 0) {
        const artist = (song.artists || [])
          .map((a) => a.name)
          .filter(Boolean)
          .join(' / ')
        return {
          lines,
          isSynced: true,
          source: 'LRC',
          matchedTitle: song.name || query.track,
          matchedArtist: artist || query.artist,
        }
      }
    }
  } catch {
    // ignore
  }
  return null
}

async function searchOnline(query: CleanedQuery, expectedDuration?: number): Promise<TrackLyrics | null> {
  const hasCJK = /[\u4e00-\u9fff]/.test(query.combined)
  if (hasCJK) {
    const ne = await fetchFromNetEase(query, expectedDuration)
    if (ne?.isSynced) return ne
    const lrc = await fetchFromLRCLIB(query, expectedDuration)
    if (lrc) return lrc
  } else {
    const lrc = await fetchFromLRCLIB(query, expectedDuration)
    if (lrc?.isSynced) return lrc
    const ne = await fetchFromNetEase(query, expectedDuration)
    if (ne) return ne
    if (lrc) return lrc
  }
  return null
}

export async function fetchTrackLyrics(payload: {
  filePath?: string
  title: string
  artistHint?: string
  duration?: number
}): Promise<TrackLyrics | null> {
  if (payload.filePath) {
    const local = loadLocalSidecarLRC(payload.filePath, payload.title, payload.artistHint || '')
    if (local) return local
  }

  const cleaned = cleanLyricsQuery(payload.title, payload.artistHint || '')
  const cacheKey = makeCacheKey(payload.filePath || cleaned.combined)
  const cached = loadCached(cacheKey)
  if (cached) return cached

  const found = await searchOnline(cleaned, payload.duration)
  if (found) {
    saveCached(cacheKey, found)
    return found
  }
  return null
}

export async function searchLyricsManually(payload: {
  query: string
  filePath?: string
  duration?: number
}): Promise<TrackLyrics | null> {
  const cleaned = cleanLyricsQuery(payload.query, '')
  if (!cleaned.combined) return null
  const found = await searchOnline(cleaned, payload.duration)
  if (found) {
    const cacheKey = makeCacheKey(payload.filePath || cleaned.combined)
    saveCached(cacheKey, found)
    return found
  }
  return null
}

export async function exportSidecarLRC(
  audioPath: string,
  title: string,
  artistHint: string,
  duration?: number
): Promise<boolean> {
  try {
    const lyrics = await fetchTrackLyrics({
      filePath: audioPath,
      title,
      artistHint,
      duration,
    })
    if (!lyrics || lyrics.lines.length === 0) return false
    const parsed = path.parse(audioPath)
    const lrcPath = path.join(parsed.dir, `${parsed.name}.lrc`)
    const headerLines: string[] = []
    if (lyrics.matchedTitle) headerLines.push(`[ti:${lyrics.matchedTitle}]`)
    if (lyrics.matchedArtist) headerLines.push(`[ar:${lyrics.matchedArtist}]`)
    headerLines.push('[by:TuneDrop]')
    const bodyLines = lyrics.lines.map((line) => {
      const mins = Math.floor(line.time / 60)
      const secs = (line.time - mins * 60).toFixed(2).padStart(5, '0')
      return `[${String(mins).padStart(2, '0')}:${secs}]${line.text}`
    })
    fs.writeFileSync(lrcPath, [...headerLines, ...bodyLines].join('\n') + '\n', 'utf-8')
    return true
  } catch {
    return false
  }
}
