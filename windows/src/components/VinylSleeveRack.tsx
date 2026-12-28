import React, { useEffect, useState } from 'react'
import { ChevronLeft, ChevronRight, Pause, Play, Plus, RotateCw } from 'lucide-react'
import { type HistoryItem, MEDIA_FORMAT_META, formatCompact } from '@shared/types'

interface VinylSleeveRackProps {
  items: HistoryItem[]
  playingFilePath?: string | null
  isAudioPlaying: boolean
  sleeveSize?: number
  isDark: boolean
  onSelectItem: (item: HistoryItem) => void
  onTapEmptySleeve: () => void
}

const PeekingVinylDisc: React.FC<{ diameter: number }> = ({ diameter }) => {
  const rings = Array.from({ length: 18 }, (_, i) => i)
  return (
    <div
      style={{
        width: diameter,
        height: diameter,
        borderRadius: '50%',
        position: 'relative',
        background:
          'radial-gradient(circle, #212226 18%, #0b0c0e 45%, #17181c 74%, #09090b 100%)',
        boxShadow: '4px 6px 18px rgba(0,0,0,0.34)',
        border: '1px solid rgba(255,255,255,0.2)',
        overflow: 'hidden',
      }}
    >
      {/* Fine micro-grooves */}
      <svg
        width={diameter}
        height={diameter}
        viewBox={`0 0 ${diameter} ${diameter}`}
        style={{ position: 'absolute', inset: 0 }}
      >
        {rings.map((i) => {
          const r = diameter / 2 - (i * diameter * 0.016 + 5)
          if (r <= diameter * 0.21) return null
          return (
            <circle
              key={i}
              cx={diameter / 2}
              cy={diameter / 2}
              r={r}
              fill="none"
              stroke={`rgba(255,255,255,${i % 3 === 0 ? 0.11 : 0.045})`}
              strokeWidth={0.7}
            />
          )
        })}
      </svg>

      {/* Diagonal silk sheen */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          borderRadius: '50%',
          background:
            'conic-gradient(from -36deg, transparent 0%, rgba(255,255,255,0.28) 14%, transparent 28%, transparent 52%, rgba(255,255,255,0.2) 66%, transparent 80%)',
          mixBlendMode: 'screen',
        }}
      />

      {/* Vintage cream center label + spindle hole */}
      <div
        style={{
          position: 'absolute',
          left: '50%',
          top: '50%',
          transform: 'translate(-50%, -50%)',
          width: diameter * 0.38,
          height: diameter * 0.38,
          borderRadius: '50%',
          background: 'linear-gradient(135deg, #f5edd9 0%, #e3d9c4 100%)',
          border: '1px solid rgba(0,0,0,0.16)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <div
          style={{
            position: 'absolute',
            inset: 5,
            borderRadius: '50%',
            border: '0.8px solid rgba(0,0,0,0.08)',
          }}
        />
        <div
          style={{
            width: 8,
            height: 8,
            borderRadius: '50%',
            background: '#26262a',
          }}
        />
      </div>
    </div>
  )
}

interface PhysicalSleeveProps {
  title: string
  subtitle: string
  artworkURL?: string
  sleeveSize: number
  isPlaying: boolean
  isPlayable: boolean
  isDark: boolean
  onTap: () => void
}

const PhysicalVinylSleeve: React.FC<PhysicalSleeveProps> = ({
  title,
  subtitle,
  artworkURL,
  sleeveSize,
  isPlaying,
  isPlayable,
  isDark,
  onTap,
}) => {
  const [isHovered, setIsHovered] = useState(false)
  const [imgFailed, setImgFailed] = useState(false)

  useEffect(() => {
    setImgFailed(false)
  }, [artworkURL])

  const discD = sleeveSize * 0.94
  const discOffsetX = isPlaying
    ? sleeveSize * 0.68
    : isHovered
      ? sleeveSize * 0.64
      : sleeveSize * 0.54
  const discRotate = isPlaying ? 45 : isHovered ? 16 : 0

  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 13 }}>
      <div
        onClick={onTap}
        onMouseEnter={() => setIsHovered(true)}
        onMouseLeave={() => setIsHovered(false)}
        style={{
          position: 'relative',
          width: sleeveSize + sleeveSize * 0.48,
          height: sleeveSize,
          cursor: 'pointer',
          transform: `scale(${isHovered ? 1.022 : 1})`,
          transition: 'transform 0.32s cubic-bezier(0.22, 1, 0.36, 1)',
        }}
      >
        {/* Half-extracted glossy black vinyl LP with vintage cream center label */}
        <div
          style={{
            position: 'absolute',
            left: 0,
            top: (sleeveSize - discD) / 2,
            transform: `translateX(${discOffsetX}px) rotate(${discRotate}deg)`,
            transition: 'transform 0.52s cubic-bezier(0.22, 1, 0.36, 1)',
          }}
        >
          <PeekingVinylDisc diameter={discD} />
        </div>

        {/* Physical Square Cardboard Vinyl Sleeve */}
        <div
          style={{
            position: 'relative',
            width: sleeveSize,
            height: sleeveSize,
            borderRadius: 10,
            overflow: 'hidden',
            background: isDark
              ? 'linear-gradient(135deg, #2a2b30 0%, #1c1d21 100%)'
              : 'linear-gradient(135deg, #f9f7f3 0%, #eae6de 100%)',
            border: '1px solid rgba(255,255,255,0.42)',
            boxShadow: isDark
              ? `-2px ${isHovered ? 14 : 10}px ${isHovered ? 26 : 18}px rgba(0,0,0,0.52)`
              : `-2px ${isHovered ? 14 : 10}px ${isHovered ? 24 : 16}px rgba(0,0,0,0.22)`,
            transition: 'box-shadow 0.3s ease',
          }}
        >
          {artworkURL && !imgFailed ? (
            <img
              src={
                /^https?:\/\//i.test(artworkURL) && window.tunedrop?.getArtworkProxyURL
                  ? window.tunedrop.getArtworkProxyURL(artworkURL)
                  : artworkURL
              }
              alt={title}
              onError={() => setImgFailed(true)}
              style={{ width: '100%', height: '100%', objectFit: 'cover', display: 'block' }}
            />
          ) : (
            <div
              style={{
                width: '100%',
                height: '100%',
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                justifyContent: 'center',
                gap: 12,
              }}
            >
              <div
                style={{
                  width: sleeveSize * 0.36,
                  height: sleeveSize * 0.36,
                  borderRadius: '50%',
                  border: '1.2px solid var(--ink-tertiary)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: 'var(--ink-secondary)',
                }}
              >
                <Plus size={24} strokeWidth={1.5} />
              </div>
              <span
                className="mono"
                style={{
                  fontSize: 10,
                  fontWeight: 600,
                  letterSpacing: '0.22em',
                  color: 'var(--ink-tertiary)',
                }}
              >
                LP · 33⅓
              </span>
            </div>
          )}

          {/* Left spine highlight & right sleeve opening lip shadow */}
          <div
            style={{
              position: 'absolute',
              inset: 0,
              pointerEvents: 'none',
              background:
                'linear-gradient(90deg, rgba(255,255,255,0.3) 0%, rgba(0,0,0,0.12) 4%, transparent 8%, transparent 96%, rgba(0,0,0,0.2) 100%)',
            }}
          />

          {/* Hover / Playing crystal glass play orb */}
          {(isHovered || isPlaying) && (
            <div
              style={{
                position: 'absolute',
                left: '50%',
                top: '50%',
                transform: 'translate(-50%, -50%)',
                width: 56,
                height: 56,
                borderRadius: '50%',
                background: 'rgba(0,0,0,0.42)',
                backdropFilter: 'blur(12px)',
                border: '1px solid rgba(255,255,255,0.48)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                color: '#fff',
              }}
            >
              {isPlaying && !isHovered ? (
                <div className="eq-bars">
                  <span className="eq-bar" />
                  <span className="eq-bar" />
                  <span className="eq-bar" />
                </div>
              ) : isPlaying ? (
                <Pause size={20} fill="#fff" />
              ) : isPlayable ? (
                <Play size={20} fill="#fff" style={{ marginLeft: 2 }} />
              ) : (
                <RotateCw size={18} />
              )}
            </div>
          )}
        </div>
      </div>

      {/* Minimal 2-line editorial caption (zero clutter) */}
      {title && (
        <div
          style={{
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            gap: 3,
            maxWidth: sleeveSize + 72,
            textAlign: 'center',
          }}
        >
          <div
            style={{
              fontSize: 14.5,
              fontWeight: 600,
              whiteSpace: 'nowrap',
              overflow: 'hidden',
              textOverflow: 'ellipsis',
              maxWidth: '100%',
            }}
          >
            {title}
          </div>
          {subtitle && (
            <div className="mono" style={{ fontSize: 11.5, color: 'var(--ink-secondary)' }}>
              {subtitle}
            </div>
          )}
        </div>
      )}
    </div>
  )
}

export const VinylSleeveRack: React.FC<VinylSleeveRackProps> = ({
  items,
  playingFilePath,
  isAudioPlaying,
  sleeveSize = 214,
  isDark,
  onSelectItem,
  onTapEmptySleeve,
}) => {
  const [activeIndex, setActiveIndex] = useState(0)

  useEffect(() => {
    if (activeIndex >= items.length) setActiveIndex(0)
  }, [items.length, activeIndex])

  if (items.length === 0) {
    return (
      <PhysicalVinylSleeve
        title=""
        subtitle=""
        sleeveSize={sleeveSize}
        isPlaying={false}
        isPlayable={true}
        isDark={isDark}
        onTap={onTapEmptySleeve}
      />
    )
  }

  const safeIdx = Math.min(Math.max(activeIndex, 0), items.length - 1)
  const current = items[safeIdx]
  const fmt = MEDIA_FORMAT_META[current.format]?.shortLabel || current.format.toUpperCase()
  const subtitle = [fmt, current.durationSeconds ? formatCompact(current.durationSeconds) : null]
    .filter(Boolean)
    .join(' · ')
  const isPlayingThis = isAudioPlaying && playingFilePath === current.filePath

  return (
    <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 10 }}>
      <PhysicalVinylSleeve
        title={current.title}
        subtitle={subtitle}
        artworkURL={
          current.fileExists && window.tunedrop?.getLocalCoverURL
            ? window.tunedrop.getLocalCoverURL(current.filePath, current.thumbnailURL)
            : current.thumbnailURL
        }
        sleeveSize={sleeveSize}
        isPlaying={isPlayingThis}
        isPlayable={current.fileExists}
        isDark={isDark}
        onTap={() => onSelectItem(current)}
      />

      {items.length > 1 && (
        <div style={{ display: 'inline-flex', alignItems: 'center', gap: 10 }}>
          <button
            type="button"
            className="btn-clear"
            style={{ width: 26, height: 26, padding: 0 }}
            onClick={() => setActiveIndex((safeIdx - 1 + items.length) % items.length)}
          >
            <ChevronLeft size={13} />
          </button>
          <span className="mono" style={{ fontSize: 11, color: 'var(--ink-secondary)' }}>
            {safeIdx + 1} / {items.length}
          </span>
          <button
            type="button"
            className="btn-clear"
            style={{ width: 26, height: 26, padding: 0 }}
            onClick={() => setActiveIndex((safeIdx + 1) % items.length)}
          >
            <ChevronRight size={13} />
          </button>
        </div>
      )}
    </div>
  )
}
