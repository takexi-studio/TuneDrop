import React, { useEffect, useRef } from 'react'

interface StudioSpectrumProps {
  accentColor?: string
  isDark: boolean
}

export const StudioSpectrum: React.FC<StudioSpectrumProps> = ({ accentColor, isDark }) => {
  const canvasRef = useRef<HTMLCanvasElement | null>(null)

  useEffect(() => {
    let rafId = 0
    const draw = (now: number) => {
      const canvas = canvasRef.current
      if (canvas) {
        const w = canvas.clientWidth
        const h = canvas.clientHeight
        const dpr = window.devicePixelRatio || 1
        if (w > 10 && h > 10) {
          if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) {
            canvas.width = Math.round(w * dpr)
            canvas.height = Math.round(h * dpr)
          }
          const ctx = canvas.getContext('2d')
          if (ctx) {
            ctx.save()
            ctx.scale(dpr, dpr)
            ctx.clearRect(0, 0, w, h)

            const barCount = 28
            const gap = 5
            const barW = Math.max(3, (w - gap * (barCount - 1)) / barCount)
            const t = now / 1000

            for (let i = 0; i < barCount; i++) {
              const norm = i / (barCount - 1)
              const env = Math.sin(norm * Math.PI)
              const wave =
                0.35 +
                0.35 * Math.sin(t * 4.4 + i * 0.45) +
                0.3 * Math.cos(t * 7.1 - i * 0.32)
              const bh = Math.max(6, Math.min(h - 6, h * 0.88 * env * Math.abs(wave)))
              const x = i * (barW + gap)
              const y = (h - bh) / 2

              ctx.fillStyle =
                accentColor || (isDark ? 'rgba(245,245,248,0.82)' : 'rgba(24,24,27,0.78)')
              ctx.globalAlpha = 0.4 + 0.6 * env
              ctx.beginPath()
              ctx.roundRect(x, y, barW, bh, barW / 2)
              ctx.fill()
            }
            ctx.restore()
          }
        }
      }
      rafId = requestAnimationFrame(draw)
    }
    rafId = requestAnimationFrame(draw)
    return () => cancelAnimationFrame(rafId)
  }, [accentColor, isDark])

  return <canvas ref={canvasRef} style={{ width: '100%', height: 108, display: 'block' }} />
}
