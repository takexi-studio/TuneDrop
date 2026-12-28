import React, { useEffect, useRef } from 'react'
import type { TurntableMode } from './TurntableStage'

interface AnalogVUMeterProps {
  mode: TurntableMode
  height?: number
  isDark: boolean
  /** Optional real-time normalized RMS audio level (0..1) from Web Audio AnalyserNode */
  liveAudioLevelRef?: React.MutableRefObject<number>
}

const MIN_ANGLE_DEG = -42
const MAX_ANGLE_DEG = 42

function angleRad(norm: number): number {
  const clamped = Math.min(Math.max(norm, -0.02), 1.04)
  return ((MIN_ANGLE_DEG + clamped * (MAX_ANGLE_DEG - MIN_ANGLE_DEG)) * Math.PI) / 180
}

function targetNeedleLevel(mode: TurntableMode, t: number, liveLevel: number): number {
  switch (mode.kind) {
    case 'idle':
      return 0.06 + 0.012 * Math.sin(t * 1.6)
    case 'parsing': {
      const wave = 0.5 + 0.5 * Math.sin(t * 3.8) * Math.cos(t * 1.9)
      return 0.28 + 0.44 * wave
    }
    case 'ready':
    case 'completed':
      return 0.16 + 0.02 * Math.sin(t * 2.1)
    case 'downloading': {
      const flutter = 0.08 * Math.sin(t * 9.5) + 0.05 * Math.cos(t * 14.2)
      return Math.min(0.94, Math.max(0.35, 0.45 + mode.progress * 0.36 + flutter))
    }
    case 'playing': {
      if (liveLevel > 0.015) {
        return Math.min(0.98, 0.16 + liveLevel * 0.86)
      }
      const beat = Math.pow(Math.max(0, Math.sin(t * 4.6)), 2) * 0.34
      const mid = (0.5 + 0.5 * Math.sin(t * 7.3 + 0.8)) * 0.22
      const shimmer = (0.5 + 0.5 * Math.cos(t * 13.1)) * 0.12
      return Math.min(0.96, 0.28 + beat + mid + shimmer)
    }
  }
}

export const AnalogVUMeter: React.FC<AnalogVUMeterProps> = ({
  mode,
  height = 112,
  isDark,
  liveAudioLevelRef,
}) => {
  const wrapRef = useRef<HTMLDivElement | null>(null)
  const canvasRef = useRef<HTMLCanvasElement | null>(null)
  const needleRef = useRef(0.05)
  const lastTimeRef = useRef(performance.now())
  const modeRef = useRef(mode)
  modeRef.current = mode
  const darkRef = useRef(isDark)
  darkRef.current = isDark

  useEffect(() => {
    let rafId = 0

    const render = (now: number) => {
      const dt = Math.min(Math.max((now - lastTimeRef.current) / 1000, 0), 0.05)
      lastTimeRef.current = now

      const t = now / 1000
      const liveLevel = liveAudioLevelRef?.current ?? 0
      const target = targetNeedleLevel(modeRef.current, t, liveLevel)
      const speed = target > needleRef.current ? 11.5 : 5.2
      needleRef.current += (target - needleRef.current) * Math.min(1, dt * speed)

      const canvas = canvasRef.current
      const wrap = wrapRef.current
      if (canvas && wrap) {
        const w = wrap.clientWidth
        const h = wrap.clientHeight
        if (w > 20 && h > 20) {
          const dpr = window.devicePixelRatio || 1
          if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
            canvas.width = Math.round(w * dpr)
            canvas.height = Math.round(h * dpr)
          }
          const ctx = canvas.getContext('2d')
          if (ctx) {
            ctx.save()
            ctx.scale(dpr, dpr)
            ctx.clearRect(0, 0, w, h)

            const dark = darkRef.current
            const pivotX = w * 0.5
            const pivotY = h * 1.92
            const arcR = Math.min(w * 0.62, h * 1.48)

            const redColor = dark ? '#ff5449' : '#cc2924'
            const arcInk = dark ? 'rgba(255, 255, 255, 0.55)' : 'rgba(26, 26, 30, 0.72)'
            const majorInk = dark ? 'rgba(255, 255, 255, 0.86)' : 'rgba(24, 24, 28, 0.88)'
            const minorInk = dark ? 'rgba(255, 255, 255, 0.45)' : 'rgba(24, 24, 28, 0.52)'
            const labelInk = dark ? 'rgba(255, 255, 255, 0.82)' : 'rgba(24, 24, 28, 0.84)'

            // Normal range arc (-20 dB .. 0 dB => 0.0 .. 0.74)
            const a0 = -Math.PI / 2 + angleRad(0)
            const aMid = -Math.PI / 2 + angleRad(0.74)
            const aEnd = -Math.PI / 2 + angleRad(1.0)

            ctx.beginPath()
            ctx.arc(pivotX, pivotY, arcR, a0, aMid, false)
            ctx.strokeStyle = arcInk
            ctx.lineWidth = 1.35
            ctx.stroke()

            // Red peak overload band (0 dB .. +3 dB)
            ctx.beginPath()
            ctx.arc(pivotX, pivotY, arcR, aMid, aEnd, false)
            ctx.strokeStyle = redColor
            ctx.lineWidth = 2.4
            ctx.stroke()

            const ticks: [number, string | null, boolean, boolean][] = [
              [0.0, '-20', true, false],
              [0.1, null, false, false],
              [0.2, '-10', true, false],
              [0.3, null, false, false],
              [0.4, '-7', false, false],
              [0.5, '-5', true, false],
              [0.62, '-3', false, false],
              [0.74, '0', true, false],
              [0.83, '+1', false, true],
              [0.91, null, false, true],
              [1.0, '+3', true, true],
            ]

            ctx.textAlign = 'center'
            ctx.textBaseline = 'middle'

            for (const [norm, label, isMajor, isRed] of ticks) {
              const rad = angleRad(norm)
              const innerR = arcR - (isMajor ? 7.5 : 4.5)
              const outerR = arcR + (isMajor ? 5.5 : 3.0)
              const x1 = pivotX + Math.sin(rad) * innerR
              const y1 = pivotY - Math.cos(rad) * innerR
              const x2 = pivotX + Math.sin(rad) * outerR
              const y2 = pivotY - Math.cos(rad) * outerR

              ctx.beginPath()
              ctx.moveTo(x1, y1)
              ctx.lineTo(x2, y2)
              ctx.strokeStyle = isRed ? redColor : isMajor ? majorInk : minorInk
              ctx.lineWidth = isMajor ? 1.35 : 0.85
              ctx.stroke()

              if (label) {
                const textR = arcR + 16.5
                const tx = pivotX + Math.sin(rad) * textR
                const ty = pivotY - Math.cos(rad) * textR
                ctx.fillStyle = isRed ? redColor : labelInk
                ctx.font = `${isMajor ? 600 : 500} ${isMajor ? 11.5 : 9.5}px -apple-system, "Segoe UI", sans-serif`
                ctx.fillText(label, tx, ty)
              }
            }

            // Center "dB" etched legend
            ctx.fillStyle = dark ? 'rgba(255, 255, 255, 0.48)' : 'rgba(28, 28, 32, 0.58)'
            ctx.font = '600 11.5px -apple-system, "Segoe UI", sans-serif'
            ctx.fillText('dB', w * 0.5, h * 0.69)

            // Adaptive crisp physical needle
            const nRad = angleRad(needleRef.current)
            const tipR = arcR + 8.5
            const baseR = arcR * 0.34
            const bx = pivotX + Math.sin(nRad) * baseR
            const by = pivotY - Math.cos(nRad) * baseR
            const tx = pivotX + Math.sin(nRad) * tipR
            const ty = pivotY - Math.cos(nRad) * tipR

            ctx.beginPath()
            ctx.moveTo(bx + 2.0, by + 2.5)
            ctx.lineTo(tx + 2.0, ty + 2.5)
            ctx.strokeStyle = dark ? 'rgba(0,0,0,0.38)' : 'rgba(0,0,0,0.16)'
            ctx.lineWidth = 2.4
            ctx.lineCap = 'round'
            ctx.stroke()

            const inPeak = needleRef.current >= 0.74
            ctx.beginPath()
            ctx.moveTo(bx, by)
            ctx.lineTo(tx, ty)
            ctx.strokeStyle = inPeak ? redColor : dark ? '#f2f2f5' : '#1b1b1e'
            ctx.lineWidth = 1.75
            ctx.lineCap = 'round'
            ctx.stroke()

            ctx.restore()
          }
        }
      }

      rafId = requestAnimationFrame(render)
    }

    rafId = requestAnimationFrame(render)
    return () => cancelAnimationFrame(rafId)
  }, [liveAudioLevelRef])

  return (
    <div
      ref={wrapRef}
      style={{
        position: 'relative',
        width: '100%',
        height,
        borderRadius: 14,
        overflow: 'hidden',
        flexShrink: 0,
        transition: 'height 0.36s cubic-bezier(0.22, 1, 0.36, 1)',
        background: isDark
          ? 'linear-gradient(180deg, rgba(255,255,255,0.055) 0%, rgba(255,255,255,0.02) 55%, rgba(0,0,0,0.14) 100%)'
          : 'linear-gradient(180deg, rgba(255,255,255,0.40) 0%, rgba(255,255,255,0.18) 55%, rgba(0,0,0,0.03) 100%)',
        backdropFilter: 'blur(16px) saturate(1.2)',
        WebkitBackdropFilter: 'blur(16px) saturate(1.2)',
        border: isDark
          ? '1px solid rgba(255,255,255,0.14)'
          : '1px solid rgba(255,255,255,0.82)',
        boxShadow: isDark
          ? 'inset 0 2px 8px rgba(0,0,0,0.34)'
          : 'inset 0 2px 6px rgba(0,0,0,0.09), 0 1px 0 rgba(255,255,255,0.88)',
      }}
    >
      <canvas ref={canvasRef} style={{ width: '100%', height: '100%', display: 'block' }} />

      {/* Subtle curved optical glass top sheen */}
      <div
        style={{
          position: 'absolute',
          inset: 0,
          pointerEvents: 'none',
          background: isDark
            ? 'linear-gradient(180deg, rgba(255,255,255,0.10) 0%, rgba(255,255,255,0.02) 38%, transparent 55%)'
            : 'linear-gradient(180deg, rgba(255,255,255,0.42) 0%, rgba(255,255,255,0.08) 36%, transparent 55%)',
          borderRadius: 14,
        }}
      />
    </div>
  )
}
