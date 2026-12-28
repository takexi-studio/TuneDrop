import React, { useRef } from 'react'
import { formatCompact } from '@shared/types'
import { useI18n } from '../i18n'

interface RangeTrimSliderProps {
  startSeconds: number
  endSeconds: number
  totalDuration: number
  accentColor?: string
  onChange: (start: number, end: number) => void
}

export const RangeTrimSlider: React.FC<RangeTrimSliderProps> = ({
  startSeconds,
  endSeconds,
  totalDuration,
  accentColor,
  onChange,
}) => {
  const { t } = useI18n()
  const trackRef = useRef<HTMLDivElement | null>(null)
  const safeTotal = Math.max(totalDuration, 1)
  const startFrac = Math.min(Math.max(startSeconds / safeTotal, 0), 1)
  const endFrac = Math.min(Math.max(endSeconds / safeTotal, startFrac), 1)
  const minGap = Math.min(1, safeTotal * 0.05)

  const beginDrag = (handle: 'start' | 'end') => (e: React.PointerEvent) => {
    e.preventDefault()
    const track = trackRef.current
    if (!track) return

    const updateFromClientX = (clientX: number) => {
      const rect = track.getBoundingClientRect()
      const frac = Math.min(Math.max((clientX - rect.left) / rect.width, 0), 1)
      const sec = frac * safeTotal
      if (handle === 'start') {
        const clamped = Math.min(Math.max(0, sec), Math.max(0, endSeconds - minGap))
        onChange(clamped, endSeconds)
      } else {
        const clamped = Math.max(Math.min(safeTotal, sec), Math.min(safeTotal, startSeconds + minGap))
        onChange(startSeconds, clamped)
      }
    }

    updateFromClientX(e.clientX)

    const onMove = (ev: PointerEvent) => updateFromClientX(ev.clientX)
    const onUp = () => {
      window.removeEventListener('pointermove', onMove)
      window.removeEventListener('pointerup', onUp)
    }
    window.addEventListener('pointermove', onMove)
    window.addEventListener('pointerup', onUp)
  }

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 8, width: '100%' }}>
      <div
        ref={trackRef}
        style={{
          position: 'relative',
          height: 28,
          display: 'flex',
          alignItems: 'center',
          touchAction: 'none',
        }}
      >
        {/* Full recessed groove rail */}
        <div
          style={{
            position: 'absolute',
            left: 0,
            right: 0,
            height: 6,
            borderRadius: 999,
            background: 'rgba(128,128,128,0.22)',
            boxShadow: 'inset 0 1px 2px rgba(0,0,0,0.18)',
          }}
        />

        {/* Active selected clip groove */}
        <div
          style={{
            position: 'absolute',
            left: `${startFrac * 100}%`,
            width: `${Math.max(0.5, (endFrac - startFrac) * 100)}%`,
            height: 6,
            borderRadius: 999,
            background: accentColor || 'var(--prominent-bg)',
          }}
        />

        {/* Start handle */}
        <div
          onPointerDown={beginDrag('start')}
          style={{
            position: 'absolute',
            left: `${startFrac * 100}%`,
            transform: 'translateX(-50%)',
            width: 18,
            height: 18,
            borderRadius: '50%',
            background: '#fff',
            border: `2.5px solid ${accentColor || 'var(--prominent-bg)'}`,
            boxShadow: '0 2px 6px rgba(0,0,0,0.25)',
            cursor: 'ew-resize',
          }}
          title={t('拖动调整截取起点', 'Drag to set trim start')}
        />

        {/* End handle */}
        <div
          onPointerDown={beginDrag('end')}
          style={{
            position: 'absolute',
            left: `${endFrac * 100}%`,
            transform: 'translateX(-50%)',
            width: 18,
            height: 18,
            borderRadius: '50%',
            background: '#fff',
            border: `2.5px solid ${accentColor || 'var(--prominent-bg)'}`,
            boxShadow: '0 2px 6px rgba(0,0,0,0.25)',
            cursor: 'ew-resize',
          }}
          title={t('拖动调整截取终点', 'Drag to set trim end')}
        />
      </div>

      <div
        className="mono"
        style={{
          display: 'flex',
          justifyContent: 'space-between',
          fontSize: 11,
          color: 'var(--ink-secondary)',
        }}
      >
        <span>{formatCompact(startSeconds)}</span>
        <span>{formatCompact(endSeconds)}</span>
      </div>
    </div>
  )
}
