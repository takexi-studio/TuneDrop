import React, { useState } from 'react'
import { ArrowDown, Check, ChevronLeft, Loader2, Music, Pause, Play } from 'lucide-react'
import { type SearchResultItem, type SearchSource, formatCompact } from '@shared/types'
import { StudioSpectrum } from './StudioSpectrum'
import { useI18n } from '../i18n'

interface SongSearchResultsProps {
  query: string
  source: SearchSource
  results: SearchResultItem[]
  isSearching: boolean
  errorMessage: string | null
  loadingPreviewID: string | null
  activePreviewURL: string | null
  isAudioPlaying: boolean
  queuedURLs: Set<string>
  currentFormatLabel: string
  isDark: boolean
  onSwitchSource: (source: SearchSource) => void
  onPreviewItem: (item: SearchResultItem) => void
  onSelectItem: (item: SearchResultItem) => void
  onQuickDownload: (item: SearchResultItem) => void
  onClose: () => void
}

export const SongSearchResults: React.FC<SongSearchResultsProps> = ({
  query,
  source,
  results,
  isSearching,
  errorMessage,
  loadingPreviewID,
  activePreviewURL,
  isAudioPlaying,
  queuedURLs,
  currentFormatLabel,
  isDark,
  onSwitchSource,
  onPreviewItem,
  onSelectItem,
  onQuickDownload,
  onClose,
}) => {
  const { t } = useI18n()
  const [hoveredId, setHoveredId] = useState<string | null>(null)
  const sourceLabels: Record<SearchSource, string> = {
    youtube: 'YouTube',
    bilibili: t('B站', 'Bilibili'),
    soundcloud: 'SoundCloud',
  }
  const otherSource: SearchSource =
    source === 'youtube' ? 'bilibili' : source === 'bilibili' ? 'soundcloud' : 'youtube'
  const otherLabel = sourceLabels[otherSource]
  const currentLabel = sourceLabels[source]

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10, width: '100%' }}>
      {/* Header Row: Back + Source Switcher (YouTube | B站) + Result Count */}
      <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
        <button
          type="button"
          className="btn-clear"
          style={{ width: 26, height: 26, padding: 0 }}
          onClick={onClose}
          title={t('返回唱片架', 'Back to Sleeve Rack')}
        >
          <ChevronLeft size={14} />
        </button>

        <div
          className="glass-capsule"
          style={{ display: 'inline-flex', alignItems: 'center', gap: 2, padding: 2.5 }}
        >
          {(
            [
              ['youtube', 'YouTube'],
              ['bilibili', t('B站', 'Bilibili')],
              ['soundcloud', 'SoundCloud'],
            ] as [SearchSource, string][]
          ).map(([val, label]) => {
            const active = source === val
            return (
              <button
                key={val}
                type="button"
                onClick={() => {
                  if (!active) onSwitchSource(val)
                }}
                style={{
                  height: 22,
                  padding: '0 8.5px',
                  borderRadius: 999,
                  border: 'none',
                  cursor: 'pointer',
                  fontSize: 10.5,
                  fontWeight: active ? 700 : 500,
                  background: active ? 'var(--prominent-bg)' : 'transparent',
                  color: active ? 'var(--prominent-fg)' : 'var(--ink-secondary)',
                  transition: 'all 0.2s ease',
                }}
              >
                {label}
              </button>
            )
          })}
        </div>

        <div style={{ flex: 1 }} />

        {!isSearching && results.length > 0 && (
          <span className="mono" style={{ fontSize: 11, color: 'var(--ink-secondary)' }}>
            {t(`${results.length} 首`, `${results.length} tracks`)}
          </span>
        )}
      </div>

      {/* Results Body */}
      <div style={{ position: 'relative', height: 294, width: '100%', overflow: 'hidden' }}>
        {isSearching ? (
          <div
            style={{
              height: '100%',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 14,
            }}
          >
            <StudioSpectrum isDark={isDark} />
            <span style={{ fontSize: 13, fontWeight: 600, color: 'var(--ink-secondary)' }}>
              {t(`正在 ${currentLabel} 搜索「${query}」…`, `Searching ${currentLabel} for "${query}"…`)}
            </span>
          </div>
        ) : errorMessage && results.length === 0 ? (
          <div
            style={{
              height: '100%',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 12,
              textAlign: 'center',
              padding: '0 12px',
            }}
          >
            <span style={{ fontSize: 12.5, color: 'var(--ink-secondary)' }}>{errorMessage}</span>
            <button
              type="button"
              className="btn-clear"
              style={{ height: 30, padding: '0 14px', fontSize: 11.5 }}
              onClick={() => onSwitchSource(otherSource)}
            >
              {t(`改用 ${otherLabel} 搜索`, `Try ${otherLabel}`)}
            </button>
          </div>
        ) : results.length === 0 ? (
          <div
            style={{
              height: '100%',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 12,
            }}
          >
            <span style={{ fontSize: 13, color: 'var(--ink-secondary)' }}>
              {t(`未找到「${query}」的相关歌曲`, `No results found for "${query}"`)}
            </span>
            <button
              type="button"
              className="btn-clear"
              style={{ height: 30, padding: '0 14px', fontSize: 11.5 }}
              onClick={() => onSwitchSource(otherSource)}
            >
              {t(`试试 ${otherLabel}`, `Try ${otherLabel}`)}
            </button>
          </div>
        ) : (
          <div
            style={{
              height: '100%',
              overflowY: 'auto',
              padding: '4px 0 18px',
              display: 'flex',
              flexDirection: 'column',
              gap: 4,
              maskImage:
                'linear-gradient(180deg, transparent 0%, #000 4%, #000 90%, transparent 100%)',
              WebkitMaskImage:
                'linear-gradient(180deg, transparent 0%, #000 4%, #000 90%, transparent 100%)',
            }}
          >
            {results.map((item) => {
              const isHovered = hoveredId === item.id
              const isLoadingThis = loadingPreviewID === item.id
              const isPreviewingThis = activePreviewURL === item.url
              const isPlayingThis = isPreviewingThis && isAudioPlaying
              const isQueued = queuedURLs.has(item.url)
              const thumbSrc =
                item.thumbnailURL &&
                /^https?:\/\//i.test(item.thumbnailURL) &&
                window.tunedrop?.getArtworkProxyURL
                  ? window.tunedrop.getArtworkProxyURL(item.thumbnailURL)
                  : item.thumbnailURL

              return (
                <div
                  key={item.id}
                  onMouseEnter={() => setHoveredId(item.id)}
                  onMouseLeave={() => setHoveredId((prev) => (prev === item.id ? null : prev))}
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: 10,
                    padding: '6px 8px',
                    borderRadius: 11,
                    background: isPreviewingThis
                      ? 'var(--hover-tint)'
                      : isHovered
                        ? 'var(--hover-tint)'
                        : 'transparent',
                    transition: 'background 0.16s ease',
                  }}
                >
                  {/* Thumbnail with inline stream preview button */}
                  <button
                    type="button"
                    onClick={(e) => {
                      e.stopPropagation()
                      onPreviewItem(item)
                    }}
                    title={isPlayingThis ? t('暂停试听', 'Pause Preview') : t('在线试听', 'Stream Preview')}
                    style={{
                      position: 'relative',
                      width: 44,
                      height: 44,
                      borderRadius: 8,
                      overflow: 'hidden',
                      border: 'none',
                      padding: 0,
                      cursor: 'pointer',
                      background: 'var(--hover-tint)',
                      flexShrink: 0,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                    }}
                  >
                    {thumbSrc ? (
                      <img
                        src={thumbSrc}
                        alt=""
                        style={{ width: '100%', height: '100%', objectFit: 'cover', display: 'block' }}
                      />
                    ) : (
                      <Music size={16} style={{ color: 'var(--ink-secondary)' }} />
                    )}

                    {(isLoadingThis || isPlayingThis || isHovered || isPreviewingThis) && (
                      <div
                        style={{
                          position: 'absolute',
                          inset: 0,
                          background:
                            isLoadingThis || isPlayingThis
                              ? 'rgba(0,0,0,0.54)'
                              : 'rgba(0,0,0,0.36)',
                          display: 'flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                          color: '#fff',
                        }}
                      >
                        {isLoadingThis ? (
                          <Loader2 size={15} style={{ animation: 'spin 1s linear infinite' }} />
                        ) : isPlayingThis && !isHovered ? (
                          <div className="eq-bars" style={{ height: 14 }}>
                            <span className="eq-bar" />
                            <span className="eq-bar" />
                            <span className="eq-bar" />
                          </div>
                        ) : isPlayingThis ? (
                          <Pause size={14} fill="#fff" />
                        ) : (
                          <Play size={14} fill="#fff" style={{ marginLeft: 1 }} />
                        )}
                      </div>
                    )}
                  </button>

                  {/* Title + Uploader + Duration (Click opens Studio Trim & Export) */}
                  <div
                    onClick={() => onSelectItem(item)}
                    style={{ flex: 1, minWidth: 0, cursor: 'pointer' }}
                    title={t('点击进入剪辑与导出', 'Open in Trim & Export Studio')}
                  >
                    <div
                      style={{
                        fontSize: 13,
                        fontWeight: 600,
                        whiteSpace: 'nowrap',
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                      }}
                    >
                      {item.title}
                    </div>
                    <div
                      style={{
                        display: 'flex',
                        alignItems: 'center',
                        gap: 6,
                        marginTop: 2,
                        fontSize: 11,
                        color: 'var(--ink-secondary)',
                      }}
                    >
                      {item.uploader && (
                        <span
                          style={{
                            overflow: 'hidden',
                            textOverflow: 'ellipsis',
                            whiteSpace: 'nowrap',
                          }}
                        >
                          {item.uploader}
                        </span>
                      )}
                      {item.duration && item.duration > 0 && (
                        <>
                          {item.uploader && <span style={{ opacity: 0.5 }}>·</span>}
                          <span className="mono" style={{ fontSize: 10.5, flexShrink: 0 }}>
                            {formatCompact(item.duration)}
                          </span>
                        </>
                      )}
                    </div>
                  </div>

                  {/* 1-Click Quick Download Button */}
                  <button
                    type="button"
                    onClick={(e) => {
                      e.stopPropagation()
                      onQuickDownload(item)
                    }}
                    title={t(`一键以 ${currentFormatLabel} 下载`, `Quick download as ${currentFormatLabel}`)}
                    style={{
                      width: 28,
                      height: 28,
                      borderRadius: '50%',
                      border: 'none',
                      padding: 0,
                      cursor: 'pointer',
                      flexShrink: 0,
                      display: 'inline-flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      background: isQueued ? 'rgba(43,198,99,0.18)' : 'var(--prominent-bg)',
                      color: isQueued ? '#2bc663' : 'var(--prominent-fg)',
                      opacity: isQueued || isHovered ? 1 : 0.84,
                      transition: 'transform 0.15s ease, opacity 0.16s ease',
                    }}
                  >
                    {isQueued ? <Check size={13} strokeWidth={2.8} /> : <ArrowDown size={13} strokeWidth={2.5} />}
                  </button>
                </div>
              )
            })}
          </div>
        )}
      </div>
    </div>
  )
}
