import { spawn } from 'node:child_process'
import type {
  AppSettings,
  EnvironmentInfo,
  PreviewStreamInfo,
  SearchResultItem,
  SearchSource,
} from '../../shared/types'
import { getAugmentedEnv } from './environment'
import { detectSystemProxy, resolvePrimaryProxy } from './proxy'
import { extractMeaningfulError, ProcessCancelHandle } from './ytdlp'

let cachedBiliCookie = ''
const BROWSER_UA =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36'
const previewStreamCache = new Map<string, { info: PreviewStreamInfo; cachedAt: number }>()

function stripHTML(raw: string): string {
  return raw
    .replace(/<[^>]+>/g, '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&nbsp;/g, ' ')
    .trim()
}

function parseBiliDuration(raw: string): number | undefined {
  const parts = raw.split(':').map((n) => Number(n))
  if (parts.some((n) => !Number.isFinite(n))) return undefined
  if (parts.length === 2) return parts[0] * 60 + parts[1]
  if (parts.length === 3) return parts[0] * 3600 + parts[1] * 60 + parts[2]
  return undefined
}

async function ensureBilibiliCookie(): Promise<string> {
  if (cachedBiliCookie) return cachedBiliCookie
  try {
    const resp = await fetch('https://www.bilibili.com/', {
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
      },
    })
    const getSetCookie = (resp.headers as unknown as { getSetCookie?: () => string[] }).getSetCookie
    const setCookies = typeof getSetCookie === 'function' ? getSetCookie.call(resp.headers) : []
    if (setCookies.length > 0) {
      cachedBiliCookie = setCookies.map((c) => c.split(';')[0]).join('; ')
      return cachedBiliCookie
    }
  } catch {
    // ignore
  }
  return 'buvid3=TUNEDROP-SEARCH-001infoc'
}

async function searchBilibili(query: string, limit: number): Promise<SearchResultItem[]> {
  const cookie = await ensureBilibiliCookie()
  const params = new URLSearchParams({
    search_type: 'video',
    keyword: query,
    page: '1',
    page_size: String(Math.max(limit, 8)),
  })
  const resp = await fetch(
    `https://api.bilibili.com/x/web-interface/search/type?${params.toString()}`,
    {
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
        Referer: 'https://search.bilibili.com/',
        Cookie: cookie,
      },
    }
  )
  if (!resp.ok) {
    throw new Error('B 站搜索接口暂时不可用，可切换到 YouTube 搜索。')
  }
  const data = (await resp.json()) as {
    data?: {
      result?: Array<{
        bvid?: string
        title?: string
        author?: string
        duration?: string
        pic?: string
      }>
    }
  }
  const rawItems = data.data?.result || []
  const results: SearchResultItem[] = []

  for (const item of rawItems.slice(0, limit)) {
    if (!item.bvid) continue
    let pic = item.pic || ''
    if (pic.startsWith('//')) pic = `https:${pic}`
    else if (/^http:\/\//i.test(pic)) pic = `https://${pic.slice(7)}`
    results.push({
      id: `bili-${item.bvid}`,
      title: stripHTML(item.title || '未命名视频'),
      uploader: item.author || '',
      duration: item.duration ? parseBiliDuration(item.duration) : undefined,
      thumbnailURL: pic || undefined,
      url: `https://www.bilibili.com/video/${item.bvid}`,
      source: 'bilibili',
    })
  }
  return results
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
    const out: Buffer[] = []
    const err: Buffer[] = []
    proc.stdout?.on('data', (c: Buffer) => out.push(c))
    proc.stderr?.on('data', (c: Buffer) => err.push(c))
    proc.on('error', reject)
    proc.on('close', (code) => {
      resolve({
        code: code ?? -1,
        stdout: Buffer.concat(out).toString('utf-8'),
        stderr: Buffer.concat(err).toString('utf-8'),
      })
    })
  })
}

async function runYtDlpSearch(
  ytDlpPath: string,
  prefix: string,
  source: SearchSource,
  query: string,
  limit: number,
  proxy: string | null,
  cookieBrowser: string,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle
): Promise<SearchResultItem[]> {
  const args = [
    '--dump-single-json',
    '--flat-playlist',
    '--no-warnings',
    '--encoding',
    'utf-8',
    '--socket-timeout',
    '18',
  ]
  if (cookieBrowser && cookieBrowser !== 'none') {
    args.push('--cookies-from-browser', cookieBrowser)
  }
  if (proxy) args.push('--proxy', proxy)
  args.push(`${prefix}${limit}:${query}`)

  const { code, stdout, stderr } = await runCaptured(
    ytDlpPath,
    args,
    getAugmentedEnv(envInfo),
    cancelHandle
  )

  if (cancelHandle.cancelled) throw new Error('搜索已取消')
  if (code !== 0) {
    throw new Error(extractMeaningfulError(stderr || `${source} search failed`, undefined))
  }

  let parsed: { entries?: Array<Record<string, unknown>> }
  try {
    parsed = JSON.parse(stdout)
  } catch {
    throw new Error('无法解析搜索结果。')
  }

  const entries = parsed.entries || []
  const items: SearchResultItem[] = []
  entries.forEach((e, idx) => {
    const id = typeof e.id === 'string' ? e.id : `${prefix}-${idx}`
    const title = typeof e.title === 'string' ? e.title : '未命名曲目'
    const uploader = String(e.uploader || e.channel || '')
    const duration = typeof e.duration === 'number' ? e.duration : undefined
    let thumb = typeof e.thumbnail === 'string' ? e.thumbnail : undefined
    if (!thumb && Array.isArray(e.thumbnails)) {
      for (let i = e.thumbnails.length - 1; i >= 0; i--) {
        const t = e.thumbnails[i] as { url?: string } | undefined
        if (t?.url) {
          thumb = t.url
          break
        }
      }
    }
    const rawUrl = typeof e.webpage_url === 'string' ? e.webpage_url : typeof e.url === 'string' ? e.url : ''
    let url = ''
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      url = rawUrl
    } else if (source === 'youtube') {
      url = `https://www.youtube.com/watch?v=${id}`
    }
    if (!url) return

    items.push({
      id: `${prefix}-${id}-${idx}`,
      title,
      uploader,
      duration,
      thumbnailURL: thumb,
      url,
      source,
    })
  })
  return items
}

export async function searchSongs(
  query: string,
  source: SearchSource,
  limit: number,
  settings: AppSettings,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle
): Promise<SearchResultItem[]> {
  const trimmed = query.trim()
  if (!trimmed) return []

  if (source === 'bilibili') {
    return searchBilibili(trimmed, limit)
  }

  if (!envInfo.ytDlp.path) {
    throw new Error('未找到 yt-dlp 引擎')
  }
  const prefix = source === 'soundcloud' ? 'scsearch' : 'ytsearch'
  const primaryProxy = await resolvePrimaryProxy(settings.proxyMode, settings.manualProxyURL)
  const cookie = settings.cookieBrowser || 'none'
  try {
    return await runYtDlpSearch(
      envInfo.ytDlp.path,
      prefix,
      source,
      trimmed,
      limit,
      primaryProxy,
      cookie,
      envInfo,
      cancelHandle
    )
  } catch (err) {
    if (cancelHandle.cancelled) throw err
    if (settings.proxyMode === 'fallback') {
      const snap = await detectSystemProxy()
      if (snap.preferredURL) {
        return await runYtDlpSearch(
          envInfo.ytDlp.path,
          prefix,
          source,
          trimmed,
          limit,
          snap.preferredURL,
          cookie,
          envInfo,
          cancelHandle
        )
      }
    }
    throw err
  }
}

async function resolveBilibiliPreviewFast(url: string): Promise<PreviewStreamInfo | null> {
  const m = url.match(/BV[0-9A-Za-z]{10}/)
  if (!m) return null
  const bvid = m[0]
  const cookie = await ensureBilibiliCookie()
  try {
    const viewResp = await fetch(`https://api.bilibili.com/x/web-interface/view?bvid=${bvid}`, {
      headers: {
        'User-Agent': BROWSER_UA,
        Referer: 'https://www.bilibili.com/',
        Cookie: cookie,
      },
    })
    if (!viewResp.ok) return null
    const viewJson = (await viewResp.json()) as {
      data?: { cid?: number; duration?: number }
    }
    const cid = viewJson.data?.cid
    if (!cid) return null
    const duration = typeof viewJson.data?.duration === 'number' ? viewJson.data.duration : undefined

    for (const qn of [16, 32]) {
      const playResp = await fetch(
        `https://api.bilibili.com/x/player/playurl?bvid=${bvid}&cid=${cid}&qn=${qn}&fnval=1&platform=html5`,
        {
          headers: {
            'User-Agent': BROWSER_UA,
            Referer: `https://www.bilibili.com/video/${bvid}`,
            Cookie: cookie,
          },
        }
      )
      if (!playResp.ok) continue
      const playJson = (await playResp.json()) as {
        data?: { durl?: Array<{ url?: string }> }
      }
      const streamURL = playJson.data?.durl?.[0]?.url
      if (streamURL) {
        return {
          streamURL,
          referer: `https://www.bilibili.com/video/${bvid}`,
          userAgent: BROWSER_UA,
          duration,
        }
      }
    }
  } catch {
    // fallback to yt-dlp
  }
  return null
}

async function runStreamResolve(
  ytDlpPath: string,
  url: string,
  proxy: string | null,
  cookieBrowser: string,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle
): Promise<PreviewStreamInfo> {
  const lower = url.toLowerCase()
  const formatSelector =
    lower.includes('youtube.com') || lower.includes('youtu.be')
      ? '18/b[ext=mp4]/ba[ext=m4a]/ba/b'
      : lower.includes('soundcloud.com')
        ? 'ba[protocol=http]/ba[protocol=https]/ba[ext=mp3]/ba[ext=m4a]/ba/b'
        : 'b[ext=mp4]/ba[ext=m4a]/ba[acodec^=mp4a]/ba/b'

  const args = [
    '--no-playlist',
    '--no-warnings',
    '--encoding',
    'utf-8',
    '--socket-timeout',
    '15',
    '-f',
    formatSelector,
    '-j',
  ]
  if (cookieBrowser && cookieBrowser !== 'none') {
    args.push('--cookies-from-browser', cookieBrowser)
  }
  if (proxy) args.push('--proxy', proxy)
  args.push(url)

  const { code, stdout, stderr } = await runCaptured(
    ytDlpPath,
    args,
    getAugmentedEnv(envInfo),
    cancelHandle
  )
  if (cancelHandle.cancelled) throw new Error('已取消')
  if (code !== 0) {
    throw new Error(extractMeaningfulError(stderr || '无法解析试听流'))
  }
  const json = JSON.parse(stdout) as {
    url?: string
    duration?: number
    http_headers?: Record<string, string>
  }
  if (!json.url) throw new Error('未找到可用音频流')
  const headers = json.http_headers || {}
  const referer =
    headers.Referer || (/bilibili\.com/i.test(url) ? url : undefined)
  return {
    streamURL: json.url,
    referer,
    userAgent: headers['User-Agent'],
    duration: typeof json.duration === 'number' ? json.duration : undefined,
  }
}

export async function resolvePreviewStream(
  url: string,
  settings: AppSettings,
  envInfo: EnvironmentInfo,
  cancelHandle: ProcessCancelHandle
): Promise<PreviewStreamInfo> {
  const cached = previewStreamCache.get(url)
  if (cached && Date.now() - cached.cachedAt < 10 * 60 * 1000) {
    return cached.info
  }

  const isBili = /bilibili\.com|b23\.tv/i.test(url)
  if (isBili) {
    const fast = await resolveBilibiliPreviewFast(url)
    if (cancelHandle.cancelled) throw new Error('已取消')
    if (fast) {
      previewStreamCache.set(url, { info: fast, cachedAt: Date.now() })
      return fast
    }
  }

  if (!envInfo.ytDlp.path) throw new Error('未找到 yt-dlp 引擎')
  const primaryProxy = isBili
    ? null
    : await resolvePrimaryProxy(settings.proxyMode, settings.manualProxyURL)
  const cookie = settings.cookieBrowser || 'none'
  let resolved: PreviewStreamInfo
  try {
    resolved = await runStreamResolve(
      envInfo.ytDlp.path,
      url,
      primaryProxy,
      cookie,
      envInfo,
      cancelHandle
    )
  } catch (err) {
    if (cancelHandle.cancelled) throw err
    if (!isBili && settings.proxyMode === 'fallback') {
      const snap = await detectSystemProxy()
      if (snap.preferredURL) {
        resolved = await runStreamResolve(
          envInfo.ytDlp.path,
          url,
          snap.preferredURL,
          cookie,
          envInfo,
          cancelHandle
        )
      } else {
        throw err
      }
    } else {
      throw err
    }
  }
  previewStreamCache.set(url, { info: resolved, cachedAt: Date.now() })
  return resolved
}
