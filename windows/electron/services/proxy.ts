import { execFile } from 'node:child_process'
import { session } from 'electron'
import type { ProxyMode, SystemProxySnapshot } from '../../shared/types'

function normalizeProxyString(raw: string): string | null {
  const trimmed = raw.trim()
  if (!trimmed) return null
  if (/^(https?|socks5h?|socks4):\/\//i.test(trimmed)) return trimmed
  return `http://${trimmed}`
}

async function resolveElectronSessionProxy(): Promise<SystemProxySnapshot | null> {
  try {
    const resolved = await session.defaultSession.resolveProxy('https://www.youtube.com')
    // Examples: "PROXY 127.0.0.1:7890; DIRECT" or "SOCKS5 127.0.0.1:1080" or "DIRECT"
    if (!resolved || resolved.trim() === 'DIRECT') return null
    const parts = resolved.split(';').map((s) => s.trim())
    for (const part of parts) {
      if (part.toUpperCase().startsWith('PROXY ')) {
        const hostPort = part.slice(6).trim()
        const url = normalizeProxyString(hostPort)
        if (url) return { preferredURL: url, source: 'System Proxy' }
      }
      if (part.toUpperCase().startsWith('HTTPS ')) {
        const hostPort = part.slice(6).trim()
        const url = normalizeProxyString(hostPort)
        if (url) return { preferredURL: url, source: 'System HTTPS Proxy' }
      }
      if (part.toUpperCase().startsWith('SOCKS5 ') || part.toUpperCase().startsWith('SOCKS ')) {
        const hostPort = part.replace(/^SOCKS5?\s+/i, '').trim()
        if (hostPort) return { preferredURL: `socks5://${hostPort}`, source: 'System SOCKS Proxy' }
      }
    }
  } catch {
    // ignore
  }
  return null
}

function queryWindowsRegistryProxy(): Promise<SystemProxySnapshot | null> {
  if (process.platform !== 'win32') return Promise.resolve(null)
  return new Promise((resolve) => {
    execFile(
      'reg',
      [
        'query',
        'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
        '/v',
        'ProxyEnable',
      ],
      { windowsHide: true, timeout: 3000 },
      (err, stdout) => {
        if (err || !stdout || !/0x1/i.test(stdout)) {
          resolve(null)
          return
        }
        execFile(
          'reg',
          [
            'query',
            'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
            '/v',
            'ProxyServer',
          ],
          { windowsHide: true, timeout: 3000 },
          (err2, stdout2) => {
            if (err2 || !stdout2) {
              resolve(null)
              return
            }
            const match = stdout2.match(/ProxyServer\s+REG_SZ\s+(.+)/i)
            if (!match) {
              resolve(null)
              return
            }
            let server = match[1].trim()
            // Handle "http=127.0.0.1:7890;https=127.0.0.1:7890"
            if (server.includes('=')) {
              const map = Object.fromEntries(
                server.split(';').map((kv) => {
                  const [k, v] = kv.split('=')
                  return [k?.trim().toLowerCase(), v?.trim()]
                })
              )
              if (map.https) server = map.https
              else if (map.http) server = map.http
              else if (map.socks) server = `socks5://${map.socks}`
            }
            const url = normalizeProxyString(server)
            resolve(url ? { preferredURL: url, source: 'Windows System Proxy' } : null)
          }
        )
      }
    )
  })
}

export async function detectSystemProxy(): Promise<SystemProxySnapshot> {
  // 1. Check Electron Chromium native OS proxy resolver (works on Windows PAC/WinINET & macOS)
  const fromSession = await resolveElectronSessionProxy()
  if (fromSession?.preferredURL) return fromSession

  // 2. Check Windows Registry explicitly
  const fromWinReg = await queryWindowsRegistryProxy()
  if (fromWinReg?.preferredURL) return fromWinReg

  // 3. Check standard environment variables
  const envProxy =
    process.env.HTTPS_PROXY ||
    process.env.https_proxy ||
    process.env.HTTP_PROXY ||
    process.env.http_proxy ||
    process.env.ALL_PROXY ||
    process.env.all_proxy
  if (envProxy) {
    const url = normalizeProxyString(envProxy)
    if (url) return { preferredURL: url, source: 'Environment Variable' }
  }

  return { preferredURL: null, source: 'Direct' }
}

export async function resolvePrimaryProxy(
  mode: ProxyMode,
  manualURL: string
): Promise<string | null> {
  switch (mode) {
    case 'disabled':
    case 'fallback':
      return null
    case 'manual':
      return normalizeProxyString(manualURL)
    case 'auto': {
      const snap = await detectSystemProxy()
      return snap.preferredURL
    }
  }
}
