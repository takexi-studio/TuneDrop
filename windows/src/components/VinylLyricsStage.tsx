import React, { useEffect, useMemo, useRef, useState } from 'react'
import { ArrowRight, Loader2, Search, X } from 'lucide-react'
import type { TrackLyrics } from '@shared/types'
import { useI18n } from '../i18n'

interface StageModeSwitchPillProps {
  isLyricsActive: boolean
  onSelectSleeve: () => void
  onSelectLyrics: () => void
}

export const StageModeSwitchPill: React.FC<StageModeSwitchPillProps> = ({
  isLyricsActive,
  onSelectSleeve,
  onSelectLyrics,
}) => {
  const { t } = useI18n()
  return (
    <div
      className="glass-capsule"
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        gap: 2,
        padding: 2.5,
      }}
    >
      <button
        type="button"
        onClick={onSelectSleeve}
        style={{
          height: 21,
          padding: '0 9px',
          borderRadius: 999,
          border: 'none',
          cursor: 'pointer',
          fontSize: 10.5,
          fontWeight: !isLyricsActive ? 700 : 500,
          background: !isLyricsActive ? 'var(--prominent-bg)' : 'transparent',
          color: !isLyricsActive ? 'var(--prominent-fg)' : 'var(--ink-secondary)',
          transition: 'all 0.2s ease',
        }}
      >
        {t('封套', 'Sleeve')}
      </button>
      <button
        type="button"
        onClick={onSelectLyrics}
        style={{
          height: 21,
          padding: '0 9px',
          borderRadius: 999,
          border: 'none',
          cursor: 'pointer',
          fontSize: 10.5,
          fontWeight: isLyricsActive ? 700 : 500,
          background: isLyricsActive ? 'var(--prominent-bg)' : 'transparent',
          color: isLyricsActive ? 'var(--prominent-fg)' : 'var(--ink-secondary)',
          transition: 'all 0.2s ease',
        }}
      >
        {t('词', 'Lyrics')}
      </button>
    </div>
  )
}

interface VinylLyricsStageProps {
  trackTitle: string
  lyrics: TrackLyrics | null
  isLoading: boolean
  currentTime: number
  onSeek: (seconds: number) => void
  onManualSearch: (query: string) => void
  onSwitchToSleeve: () => void
}

export const VinylLyricsStage: React.FC<VinylLyricsStageProps> = ({
  trackTitle,
  lyrics,
  isLoading,
  currentTime,
  onSeek,
  onManualSearch,
  onSwitchToSleeve,
}) => {
  const { t } = useI18n()
  const [isEditingQuery, setIsEditingQuery] = useState(false)
  const [queryText, setQueryText] = useState('')
  const [hoveredId, setHoveredId] = useState<number | null>(null)
  const lineRefs = useRef<Map<number, HTMLDivElement>>(new Map())

  const activeIndex = useMemo(() => {
    if (!lyrics || !lyrics.isSynced || lyrics.lines.length === 0) return -1
    let idx = -1
    for (let i = 0; i < lyrics.lines.length; i++) {
      if (lyrics.lines[i].time <= currentTime + 0.18) {
        idx = i
      } else {
        break
      }
    }
    return Math.max(0, idx)
  }, [lyrics, currentTime])

  useEffect(() => {
    if (!lyrics || !lyrics.isSynced || activeIndex < 0) return
    const activeLine = lyrics.lines[activeIndex]
    if (!activeLine) return
    const el = lineRefs.current.get(activeLine.id)
    if (el) {
      el.scrollIntoView({ behavior: 'smooth', block: 'center' })
    }
  }, [activeIndex, lyrics])

  const submitQuery = () => {
    const q = queryText.trim()
    if (!q) return
    setIsEditingQuery(false)
    onManualSearch(q)
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10, width: '100%' }}>
      {/* Minimal Header: Track info + search tweak + 封套/词 toggle */}
      <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
        {isEditingQuery ? (
          <div
            className="glass-capsule"
            style={{
              flex: 1,
              height: 28,
              padding: '0 8px 0 10px',
              display: 'flex',
              alignItems: 'center',
              gap: 6,
            }}
          >
            <Search size={11} style={{ color: 'var(--ink-secondary)', flexShrink: 0 }} />
            <input
              type="text"
              autoFocus
              placeholder={t('输入 歌名 歌手', 'Title & Artist')}
              value={queryText}
              onChange={(e) => setQueryText(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') submitQuery()
                if (e.key === 'Escape') setIsEditingQuery(false)
              }}
              style={{
                flex: 1,
                minWidth: 0,
                border: 'none',
                outline: 'none',
                background: 'transparent',
                fontSize: 12,
              }}
            />
            <button type="button" className="readout-btn" onClick={submitQuery}>
              <ArrowRight size={13} />
            </button>
            <button type="button" className="readout-btn" onClick={() => setIsEditingQuery(false)}>
              <X size={12} />
            </button>
          </div>
        ) : (
          <>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div
                style={{
                  fontSize: 13,
                  fontWeight: 600,
                  whiteSpace: 'nowrap',
                  overflow: 'hidden',
                  textOverflow: 'ellipsis',
                }}
              >
                {lyrics?.matchedTitle || trackTitle}
              </div>
              {lyrics?.matchedArtist && (
                <div
                  style={{
                    fontSize: 10.5,
                    color: 'var(--ink-secondary)',
                    whiteSpace: 'nowrap',
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                  }}
                >
                  {lyrics.matchedArtist}
                </div>
              )}
            </div>

            <button
              type="button"
              className="btn-clear"
              style={{ width: 26, height: 26, padding: 0 }}
              onClick={() => {
                setQueryText(trackTitle)
                setIsEditingQuery(true)
              }}
              title={t('手动搜索调整歌词', 'Search lyrics manually')}
            >
              <Search size={11} />
            </button>

            <StageModeSwitchPill
              isLyricsActive={true}
              onSelectSleeve={onSwitchToSleeve}
              onSelectLyrics={() => {}}
            />
          </>
        )}
      </div>

      {/* Frameless Scrolling Lyrics Stage printed directly onto brushed-aluminum deck */}
      <div
        style={{
          position: 'relative',
          height: 294,
          width: '100%',
          overflow: 'hidden',
        }}
      >
        {isLoading ? (
          <div
            style={{
              height: '100%',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              gap: 10,
              color: 'var(--ink-secondary)',
              fontSize: 13,
            }}
          >
            <Loader2 size={18} style={{ animation: 'spin 1s linear infinite' }} />
            <span>{t('正在匹配同步歌词…', 'Matching synced lyrics…')}</span>
          </div>
        ) : lyrics && lyrics.lines.length > 0 ? (
          <div
            style={{
              height: '100%',
              overflowY: 'auto',
              padding: '58px 4px 86px',
              display: 'flex',
              flexDirection: 'column',
              gap: 18,
              scrollbarWidth: 'none',
              maskImage:
                'linear-gradient(180deg, transparent 0%, #000 14%, #000 84%, transparent 100%)',
              WebkitMaskImage:
                'linear-gradient(180deg, transparent 0%, #000 14%, #000 84%, transparent 100%)',
            }}
          >
            {lyrics.lines.map((line, idx) => {
              const isActive = lyrics.isSynced && idx === activeIndex
              const distance = lyrics.isSynced ? Math.abs(idx - activeIndex) : 1
              const isHovered = hoveredId === line.id
              const opacity = isActive
                ? 1
                : isHovered
                  ? 0.78
                  : distance === 1
                    ? 0.44
                    : distance === 2
                      ? 0.28
                      : 0.17

              return (
                <div
                  key={line.id}
                  ref={(el) => {
                    if (el) lineRefs.current.set(line.id, el)
                    else lineRefs.current.delete(line.id)
                  }}
                  onMouseEnter={() => setHoveredId(line.id)}
                  onMouseLeave={() => setHoveredId((prev) => (prev === line.id ? null : prev))}
                  onClick={() => {
                    if (lyrics.isSynced) onSeek(line.time)
                  }}
                  style={{
                    fontSize: isActive ? 23.5 : 17.5,
                    fontWeight: isActive ? 700 : 500,
                    lineHeight: 1.44,
                    color: 'var(--ink)',
                    opacity,
                    transform: `scale(${isActive ? 1 : 0.96})`,
                    transformOrigin: 'left center',
                    cursor: lyrics.isSynced ? 'pointer' : 'default',
                    transition:
                      'opacity 0.35s ease, transform 0.38s cubic-bezier(0.22, 1, 0.36, 1), font-size 0.3s ease',
                  }}
                >
                  {line.text}
                </div>
              )
            })}
          </div>
        ) : (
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
            <span style={{ fontSize: 13.5, fontWeight: 600, color: 'var(--ink-secondary)' }}>
              {t('未自动匹配到同步歌词', 'No synced lyrics found')}
            </span>
            <div style={{ display: 'inline-flex', gap: 8 }}>
              <button
                type="button"
                className="btn-clear"
                style={{ height: 30, padding: '0 12px', fontSize: 11.5 }}
                onClick={() => {
                  setQueryText(trackTitle)
                  setIsEditingQuery(true)
                }}
              >
                <Search size={12} /> {t('手动匹配', 'Search')}
              </button>
              <button
                type="button"
                className="btn-clear"
                style={{ height: 30, padding: '0 12px', fontSize: 11.5 }}
                onClick={onSwitchToSleeve}
              >
                {t('看封套', 'Sleeve')}
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}
