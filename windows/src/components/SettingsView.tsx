import React from 'react'
import { CheckCircle2, CloudDownload, Folder, Loader2, RefreshCw, XCircle } from 'lucide-react'
import {
  AUDIO_QUALITIES,
  COOKIE_BROWSERS,
  MEDIA_FORMATS,
  MEDIA_FORMAT_META,
  PROXY_MODES,
  VIDEO_QUALITIES,
  type AppLanguage,
  type AppSettings,
  type AudioQuality,
  type CookieBrowser,
  type EnvironmentInfo,
  type MediaFormat,
  type ProxyMode,
  type SystemProxySnapshot,
  type ThemePreference,
  type VideoQuality,
} from '@shared/types'
import { useI18n } from '../i18n'

interface SettingsViewProps {
  settings: AppSettings
  envInfo: EnvironmentInfo
  proxySnapshot: SystemProxySnapshot
  hasMiniPlayer: boolean
  isUpdatingYtDlp: boolean
  updateYtDlpMessage: string | null
  onUpdateSettings: (next: AppSettings) => void
  onChooseDefaultFolder: () => void
  onRefreshEnv: () => void
  onUpdateYtDlp: () => void
  onRefreshProxy: () => void
}

export const SettingsView: React.FC<SettingsViewProps> = ({
  settings,
  envInfo,
  proxySnapshot,
  hasMiniPlayer,
  isUpdatingYtDlp,
  updateYtDlpMessage,
  onUpdateSettings,
  onChooseDefaultFolder,
  onRefreshEnv,
  onUpdateYtDlp,
  onRefreshProxy,
}) => {
  const { isEn, t } = useI18n()

  const patch = (partial: Partial<AppSettings>) => {
    onUpdateSettings({ ...settings, ...partial })
  }

  return (
    <div
      style={{
        flex: 1,
        overflow: 'auto',
        padding: `10px 30px ${hasMiniPlayer ? 96 : 26}px`,
      }}
    >
      <div style={{ maxWidth: 760, margin: '0 auto', display: 'flex', flexDirection: 'column', gap: 16 }}>
        <h2 style={{ fontSize: 18, fontWeight: 700 }}>{t('设置', 'Settings')}</h2>

        {/* Interface Language (System Auto + Instant Toggle) */}
        <div className="glass-card" style={{ padding: 18, display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
          <div>
            <div style={{ fontSize: 14, fontWeight: 700 }}>{t('界面语言 / Language', 'Language / 界面语言')}</div>
            <div style={{ fontSize: 11.5, color: 'var(--ink-secondary)', marginTop: 2 }}>
              {t('默认跟随系统语言自动切换，手动切换即时生效无需重启', 'Matches system language automatically · Switches live without restart')}
            </div>
          </div>
          <div className="nav-pill" style={{ padding: 3, flexShrink: 0 }}>
            {(
              [
                ['system', t('跟随系统', 'System')],
                ['zh', '简体中文'],
                ['en', 'English'],
              ] as [AppLanguage, string][]
            ).map(([val, label]) => (
              <button
                key={val}
                type="button"
                className={`nav-tab ${(settings.language || 'system') === val ? 'active' : ''}`}
                style={{ height: 28, padding: '0 12px', fontSize: 12 }}
                onClick={() => patch({ language: val })}
              >
                {label}
              </button>
            ))}
          </div>
        </div>

        {/* Bundled Engine Status */}
        <div className="glass-card" style={{ padding: 18, display: 'flex', flexDirection: 'column', gap: 12 }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
            <span style={{ fontSize: 14, fontWeight: 700 }}>{t('内置核心引擎', 'Built-In Core Engine')}</span>
            <div style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
              <button
                type="button"
                className="btn-prominent"
                style={{ height: 28, padding: '0 12px', fontSize: 11.5 }}
                disabled={isUpdatingYtDlp}
                onClick={onUpdateYtDlp}
                title={t('自动从官方源在线升级最新版解析引擎，应对平台风控改版', 'Update yt-dlp online from official release without reinstalling')}
              >
                {isUpdatingYtDlp ? (
                  <Loader2 size={12} style={{ animation: 'spin 1s linear infinite' }} />
                ) : (
                  <CloudDownload size={12} />
                )}
                {isUpdatingYtDlp ? t('正在更新引擎...', 'Updating...') : t('一键更新引擎', 'Update Engine')}
              </button>
              <button
                type="button"
                className="btn-clear"
                style={{ height: 28, padding: '0 10px', fontSize: 11.5 }}
                onClick={onRefreshEnv}
              >
                <RefreshCw size={12} /> {t('重新检测', 'Recheck')}
              </button>
            </div>
          </div>

          {updateYtDlpMessage && (
            <div
              style={{
                fontSize: 12,
                padding: '8px 12px',
                borderRadius: 10,
                background: 'var(--hover-tint)',
                color: 'var(--ink)',
              }}
            >
              {updateYtDlpMessage}
            </div>
          )}

          {[envInfo.ytDlp, envInfo.ffmpeg, envInfo.ffprobe].map((tool) => (
            <div
              key={tool.name}
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 12,
                padding: '8px 12px',
                borderRadius: 12,
                background: 'var(--hover-tint)',
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                {tool.path ? (
                  <CheckCircle2 size={15} color="#2bc663" />
                ) : (
                  <XCircle size={15} color="#dc3545" />
                )}
                <span className="mono" style={{ fontSize: 13, fontWeight: 600 }}>
                  {tool.name}
                </span>
                {tool.bundled && <span className="studio-badge">{t('已内置', 'Bundled')}</span>}
              </div>
              <span className="mono" style={{ fontSize: 11.5, color: 'var(--ink-secondary)' }}>
                {tool.version || (tool.path ? t('已就绪', 'Ready') : t('未找到', 'Missing'))}
              </span>
            </div>
          ))}
        </div>

        {/* Output & Format Defaults */}
        <div className="glass-card" style={{ padding: 18, display: 'flex', flexDirection: 'column', gap: 14 }}>
          <span style={{ fontSize: 14, fontWeight: 700 }}>{t('默认刻录参数', 'Export Defaults')}</span>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
            <div>
              <div style={{ fontSize: 13, fontWeight: 500 }}>{t('默认保存目录', 'Default Output Folder')}</div>
              <div className="mono" style={{ fontSize: 11, color: 'var(--ink-secondary)', marginTop: 2 }}>
                {settings.outputDirectoryPath}
              </div>
            </div>
            <button
              type="button"
              className="btn-clear"
              style={{ height: 32, padding: '0 12px', fontSize: 12 }}
              onClick={onChooseDefaultFolder}
            >
              <Folder size={13} /> {t('更改目录', 'Change')}
            </button>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 13 }}>{t('默认输出格式', 'Default Format')}</span>
            <select
              className="studio-select"
              value={settings.defaultFormat}
              onChange={(e) => patch({ defaultFormat: e.target.value as MediaFormat })}
            >
              {MEDIA_FORMATS.map((f) => (
                <option key={f} value={f}>
                  {isEn ? MEDIA_FORMAT_META[f].enDisplayName : MEDIA_FORMAT_META[f].displayName}
                </option>
              ))}
            </select>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 13 }}>{t('默认音频音质', 'Audio Quality')}</span>
            <select
              className="studio-select"
              value={settings.defaultAudioQuality}
              onChange={(e) => patch({ defaultAudioQuality: e.target.value as AudioQuality })}
            >
              {AUDIO_QUALITIES.map((q) => (
                <option key={q.value} value={q.value}>
                  {isEn ? q.enLabel : q.label}
                </option>
              ))}
            </select>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 13 }}>{t('默认 MP4 清晰度', 'MP4 Video Resolution')}</span>
            <select
              className="studio-select"
              value={settings.defaultVideoQuality}
              onChange={(e) => patch({ defaultVideoQuality: e.target.value as VideoQuality })}
            >
              {VIDEO_QUALITIES.map((q) => (
                <option key={q.value} value={q.value}>
                  {isEn ? q.enLabel : q.label}
                </option>
              ))}
            </select>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 13 }}>{t('最大同时下载数', 'Max Concurrent Tasks')}</span>
            <select
              className="studio-select"
              value={settings.maxConcurrentDownloads}
              onChange={(e) => patch({ maxConcurrentDownloads: Number(e.target.value) })}
            >
              {[1, 2, 3, 4].map((n) => (
                <option key={n} value={n}>
                  {isEn ? `${n} concurrent` : `${n} 并发`}
                </option>
              ))}
            </select>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 13 }}>{t('自动写入元数据（标题/艺术家）', 'Embed Metadata (Title / Artist)')}</span>
            <button
              type="button"
              className={`studio-switch ${settings.embedMetadata ? 'on' : ''}`}
              onClick={() => patch({ embedMetadata: !settings.embedMetadata })}
            />
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 13 }}>{t('自动嵌入专辑封面', 'Embed Album Artwork')}</span>
            <button
              type="button"
              className={`studio-switch ${settings.embedThumbnail ? 'on' : ''}`}
              onClick={() => patch({ embedThumbnail: !settings.embedThumbnail })}
            />
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
            <div>
              <div style={{ fontSize: 13 }}>{t('同步导出 .lrc 歌词文件', 'Export Sidecar .lrc Lyrics')}</div>
              <div style={{ fontSize: 11, color: 'var(--ink-secondary)', marginTop: 2 }}>
                {t('下载音频完成时自动在同目录保存同名 .lrc 同步歌词', 'Automatically saves matching synced .lrc file alongside exported audio')}
              </div>
            </div>
            <button
              type="button"
              className={`studio-switch ${settings.saveLyricsFile ? 'on' : ''}`}
              onClick={() => patch({ saveLyricsFile: !settings.saveLyricsFile })}
            />
          </div>
        </div>

        {/* Network & Proxy Settings */}
        <div className="glass-card" style={{ padding: 18, display: 'flex', flexDirection: 'column', gap: 12 }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <span style={{ fontSize: 14, fontWeight: 700 }}>{t('网络与系统代理', 'Network & Proxy')}</span>
            <button
              type="button"
              className="btn-clear"
              style={{ height: 28, padding: '0 10px', fontSize: 11.5 }}
              onClick={onRefreshProxy}
            >
              <RefreshCw size={12} /> {t('刷新系统代理', 'Refresh Proxy')}
            </button>
          </div>

          <div className="mono" style={{ fontSize: 11.5, color: 'var(--ink-secondary)' }}>
            {t('当前检测到系统代理：', 'Detected System Proxy: ')}
            {proxySnapshot.preferredURL || t('未开启（直连）', 'None (Direct)')}
          </div>

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
            <span style={{ fontSize: 13 }}>{t('代理策略', 'Proxy Strategy')}</span>
            <select
              className="studio-select"
              value={settings.proxyMode}
              onChange={(e) => patch({ proxyMode: e.target.value as ProxyMode })}
            >
              {PROXY_MODES.map((m) => (
                <option key={m.value} value={m.value}>
                  {isEn ? m.enLabel : m.label}
                </option>
              ))}
            </select>
          </div>

          {settings.proxyMode === 'manual' && (
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
              <span style={{ fontSize: 13 }}>{t('手动代理地址', 'Manual Proxy URL')}</span>
              <input
                className="studio-input mono"
                style={{ width: 260 }}
                placeholder="http://127.0.0.1:7890"
                value={settings.manualProxyURL}
                onChange={(e) => patch({ manualProxyURL: e.target.value })}
              />
            </div>
          )}

          <div
            style={{
              height: 1,
              background: 'var(--seam-dark)',
              opacity: 0.4,
              margin: '2px 0',
            }}
          />

          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 12 }}>
            <div>
              <div style={{ fontSize: 13 }}>{t('浏览器登录态（Cookies 防风控）', 'Browser Cookies (Auth & Anti-Bot)')}</div>
              <div style={{ fontSize: 11, color: 'var(--ink-secondary)', marginTop: 2 }}>
                {t(
                  '若遇平台机器人校验或高清音质受限，可选择已登录的浏览器读取 Cookie',
                  'Select a signed-in browser if a site asks for bot verification or login'
                )}
              </div>
            </div>
            <select
              className="studio-select"
              value={settings.cookieBrowser || 'none'}
              onChange={(e) => patch({ cookieBrowser: e.target.value as CookieBrowser })}
            >
              {COOKIE_BROWSERS.map((b) => (
                <option key={b.value} value={b.value}>
                  {isEn ? b.enLabel : b.label}
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* Appearance Theme */}
        <div className="glass-card" style={{ padding: 18, display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
          <span style={{ fontSize: 14, fontWeight: 700 }}>{t('外观主题', 'Appearance')}</span>
          <div className="nav-pill" style={{ padding: 3 }}>
            {(
              [
                ['system', t('跟随系统', 'System')],
                ['light', t('浅色拉丝银', 'Brushed Silver')],
                ['dark', t('深色曜石黑', 'Obsidian Dark')],
              ] as [ThemePreference, string][]
            ).map(([val, label]) => (
              <button
                key={val}
                type="button"
                className={`nav-tab ${settings.theme === val ? 'active' : ''}`}
                style={{ height: 28, padding: '0 12px', fontSize: 12 }}
                onClick={() => patch({ theme: val })}
              >
                {label}
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  )
}
