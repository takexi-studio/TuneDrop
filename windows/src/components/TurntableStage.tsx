import React, { useEffect, useRef, useState } from 'react'
import { useI18n } from '../i18n'

export type TurntableMode =
  | { kind: 'idle' }
  | { kind: 'parsing' }
  | { kind: 'ready' }
  | { kind: 'downloading'; progress: number }
  | { kind: 'completed' }
  | { kind: 'playing' }

interface TurntableStageProps {
  mode: TurntableMode
  artworkURL?: string
  peekingSleeveURL?: string
  trackPosition: number // 0..1
  accentColor?: string
  isDropHovering: boolean
  isDark: boolean
  onPlatterTap: () => void
}

function getTargetSpeed(mode: TurntableMode): number {
  switch (mode.kind) {
    case 'parsing':
      return 118
    case 'downloading':
      return 145
    case 'playing':
      return 86
    default:
      return 0
  }
}

function getTonearmAngle(mode: TurntableMode, trackPos: number, isDropHovering: boolean): number {
  const clamped = Math.min(Math.max(trackPos, 0), 1)
  switch (mode.kind) {
    case 'idle':
      return isDropHovering ? 6 : -4
    case 'parsing':
      return 14.5
    case 'downloading':
      return 12 + Math.min(Math.max(mode.progress, 0), 1) * 18
    case 'ready':
    case 'completed':
    case 'playing':
      return 12 + clamped * 18
  }
}

export const TurntableStage: React.FC<TurntableStageProps> = ({
  mode,
  artworkURL,
  peekingSleeveURL,
  trackPosition,
  accentColor,
  isDropHovering,
  isDark,
  onPlatterTap,
}) => {
  const { t } = useI18n()
  const containerRef = useRef<HTMLDivElement | null>(null)
  const platterCanvasRef = useRef<HTMLCanvasElement | null>(null)
  const [size, setSize] = useState({ width: 620, height: 640 })
  const [isHovered, setIsHovered] = useState(false)

  // Continuous physics state preserved across mode switches
  const physicsRef = useRef({
    angle: 0,
    velocity: 0,
    lastTime: performance.now(),
  })

  const modeRef = useRef(mode)
  modeRef.current = mode
  const accentRef = useRef(accentColor)
  accentRef.current = accentColor
  const isDarkRef = useRef(isDark)
  isDarkRef.current = isDark

  // Preload circular center label artwork into an HTMLImageElement for smooth rotated Canvas drawing
  const artworkImgRef = useRef<HTMLImageElement | null>(null)
  const [artworkLoadedKey, setArtworkLoadedKey] = useState(0)

  useEffect(() => {
    if (!artworkURL) {
      artworkImgRef.current = null
      setArtworkLoadedKey((k) => k + 1)
      return
    }
    const img = new Image()
    img.crossOrigin = 'anonymous'
    img.onload = () => {
      artworkImgRef.current = img
      setArtworkLoadedKey((k) => k + 1)
    }
    img.onerror = () => {
      artworkImgRef.current = null
      setArtworkLoadedKey((k) => k + 1)
    }
    const proxied =
      /^https?:\/\//i.test(artworkURL) && window.tunedrop?.getArtworkProxyURL
        ? window.tunedrop.getArtworkProxyURL(artworkURL)
        : artworkURL
    img.src = proxied
  }, [artworkURL])

  useEffect(() => {
    const el = containerRef.current
    if (!el) return
    const ro = new ResizeObserver((entries) => {
      for (const entry of entries) {
        const cr = entry.contentRect
        if (cr.width > 50 && cr.height > 50) {
          setSize({ width: cr.width, height: cr.height })
        }
      }
    })
    ro.observe(el)
    return () => ro.disconnect()
  }, [])

  const platterD = Math.min(510, Math.min(size.width * 0.73, size.height * 0.84))
  const platterCenterX = size.width * 0.485
  const platterCenterY = size.height * 0.5
  const pivotX = Math.min(size.width - 54, platterCenterX + platterD * 0.525)
  const pivotY = Math.max(58, platterCenterY - platterD * 0.3)
  const armScale = platterD / 430

  const shouldSpin =
    mode.kind === 'parsing' || mode.kind === 'downloading' || mode.kind === 'playing'
  const isStylusDown = shouldSpin
  const tonearmAngle = getTonearmAngle(mode, trackPosition, isDropHovering)

  // 60fps Canvas loop for 3-row Technics strobe dots + 64 vinyl micro-grooves + butterfly sheen + rotating vintage/artwork label + rings
  useEffect(() => {
    let rafId = 0

    const drawFrame = (now: number) => {
      const p = physicsRef.current
      const dt = Math.min(Math.max((now - p.lastTime) / 1000, 0), 0.05)
      p.lastTime = now

      const targetSpeed = getTargetSpeed(modeRef.current)
      const accelRate = targetSpeed > p.velocity ? 3.4 : 2.1
      p.velocity += (targetSpeed - p.velocity) * Math.min(1, dt * accelRate)
      if (Math.abs(p.velocity) < 0.25 && targetSpeed === 0) p.velocity = 0
      if (p.velocity > 0.01) {
        p.angle = (p.angle + p.velocity * dt) % 360
      }

      const canvas = platterCanvasRef.current
      if (canvas) {
        const dpr = window.devicePixelRatio || 1
        const cw = Math.round(platterD + 48)
        const ch = Math.round(platterD + 48)
        if (canvas.width !== cw * dpr || canvas.height !== ch * dpr) {
          canvas.width = cw * dpr
          canvas.height = ch * dpr
        }
        const ctx = canvas.getContext('2d')
        if (ctx) {
          ctx.save()
          ctx.scale(dpr, dpr)
          ctx.clearRect(0, 0, cw, ch)

          const cx = cw / 2
          const cy = ch / 2
          const R = platterD / 2
          const rotRad = (p.angle * Math.PI) / 180
          const dark = isDarkRef.current

          // 1. Deep platter drop shadow
          ctx.save()
          ctx.shadowColor = dark ? 'rgba(0,0,0,0.75)' : 'rgba(0,0,0,0.30)'
          ctx.shadowBlur = 22
          ctx.shadowOffsetX = 2
          ctx.shadowOffsetY = 9
          ctx.beginPath()
          ctx.arc(cx, cy, R, 0, Math.PI * 2)
          ctx.fillStyle = '#333'
          ctx.fill()
          ctx.restore()

          // 2. Outer polished brushed-steel bevel
          const bevelGrad = ctx.createLinearGradient(cx - R, cy - R, cx + R, cy + R)
          bevelGrad.addColorStop(0, '#f2f2f2')
          bevelGrad.addColorStop(0.5, '#8e8e93')
          bevelGrad.addColorStop(1, '#d8d8dc')
          ctx.beginPath()
          ctx.arc(cx, cy, R, 0, Math.PI * 2)
          ctx.fillStyle = bevelGrad
          ctx.fill()

          // 3. Dark anodized beveled stroboscope rim track
          const strobeOuterR = R * 0.982
          const strobeGrad = ctx.createRadialGradient(cx, cy, R * 0.86, cx, cy, strobeOuterR)
          strobeGrad.addColorStop(0, '#222225')
          strobeGrad.addColorStop(0.55, '#3b3b40')
          strobeGrad.addColorStop(1, '#1d1d20')
          ctx.beginPath()
          ctx.arc(cx, cy, strobeOuterR, 0, Math.PI * 2)
          ctx.fillStyle = strobeGrad
          ctx.fill()

          // 4. Three concentric stepped rows of gleaming metallic Technics strobe dots
          const rows = [
            { rFrac: 0.956, count: 120, dotR: 1.0, alpha: 0.8 },
            { rFrac: 0.928, count: 96, dotR: 1.7, alpha: 0.94 },
            { rFrac: 0.9, count: 120, dotR: 0.9, alpha: 0.68 },
          ]
          for (const row of rows) {
            const rr = R * row.rFrac
            ctx.fillStyle = `rgba(236, 236, 240, ${row.alpha})`
            for (let i = 0; i < row.count; i++) {
              const a = (i / row.count) * Math.PI * 2 + rotRad
              const x = cx + Math.cos(a) * rr
              const y = cy + Math.sin(a) * rr
              ctx.beginPath()
              ctx.arc(x, y, row.dotR, 0, Math.PI * 2)
              ctx.fill()
            }
          }

          // 5. Inner machined silver lip separating strobe band from 12" vinyl LP
          const lipR = R * 0.888
          const lipGrad = ctx.createLinearGradient(cx - lipR, cy - lipR, cx + lipR, cy + lipR)
          lipGrad.addColorStop(0, 'rgba(255,255,255,0.88)')
          lipGrad.addColorStop(0.5, 'rgba(90,90,96,0.9)')
          lipGrad.addColorStop(1, 'rgba(255,255,255,0.68)')
          ctx.beginPath()
          ctx.arc(cx, cy, lipR, 0, Math.PI * 2)
          ctx.lineWidth = 2.4
          ctx.strokeStyle = lipGrad
          ctx.stroke()

          // 6. Deep glossy obsidian pressed vinyl LP
          const vinylR = R * 0.875
          const vinylGrad = ctx.createRadialGradient(cx, cy, vinylR * 0.32, cx, cy, vinylR)
          vinylGrad.addColorStop(0, '#1c1d20')
          vinylGrad.addColorStop(0.35, '#0c0d0f')
          vinylGrad.addColorStop(0.7, '#16171a')
          vinylGrad.addColorStop(1, '#08090b')
          ctx.beginPath()
          ctx.arc(cx, cy, vinylR, 0, Math.PI * 2)
          ctx.fillStyle = vinylGrad
          ctx.fill()

          // 7. 64 precision micro-grooves + realistic LP track gaps
          const minG = vinylR * 0.41
          const maxG = vinylR * 0.975
          const grooveCount = 64
          for (let i = 0; i < grooveCount; i++) {
            const frac = i / (grooveCount - 1)
            const gr = minG + frac * (maxG - minG)
            const isGap = i === 14 || i === 32 || i === 48 || i === 59
            ctx.beginPath()
            ctx.arc(cx, cy, gr, 0, Math.PI * 2)
            ctx.lineWidth = isGap ? 1.2 : 0.65
            ctx.strokeStyle = isGap
              ? 'rgba(255,255,255,0.22)'
              : i % 2 === 0
                ? 'rgba(255,255,255,0.085)'
                : 'rgba(255,255,255,0.032)'
            ctx.stroke()
          }

          // 8. Dramatic diagonal anisotropic butterfly light sheen across grooves
          ctx.save()
          ctx.beginPath()
          ctx.arc(cx, cy, vinylR * 0.985, 0, Math.PI * 2)
          ctx.clip()
          const shimmer = Math.sin((p.angle * Math.PI) / 90) * 0.05
          const sheen = ctx.createConicGradient((-40 * Math.PI) / 180 + shimmer, cx, cy)
          sheen.addColorStop(0, 'rgba(255,255,255,0)')
          sheen.addColorStop(0.08, 'rgba(255,255,255,0.03)')
          sheen.addColorStop(0.16, 'rgba(255,255,255,0.26)')
          sheen.addColorStop(0.24, 'rgba(255,255,255,0.05)')
          sheen.addColorStop(0.32, 'rgba(255,255,255,0)')
          sheen.addColorStop(0.56, 'rgba(255,255,255,0)')
          sheen.addColorStop(0.66, 'rgba(255,255,255,0.22)')
          sheen.addColorStop(0.75, 'rgba(255,255,255,0.04)')
          sheen.addColorStop(0.84, 'rgba(255,255,255,0)')
          sheen.addColorStop(1, 'rgba(255,255,255,0)')
          ctx.globalCompositeOperation = 'lighter'
          ctx.fillStyle = sheen
          ctx.fillRect(cx - vinylR, cy - vinylR, vinylR * 2, vinylR * 2)
          ctx.restore()

          // 9. Rotating Center Label (Circular playing song cover art OR vintage two-tone crimson & cream label!)
          const artImg = artworkImgRef.current
          const hasArt = Boolean(artImg && artImg.complete && artImg.naturalWidth > 0)
          const labelR = vinylR * (hasArt ? 0.44 : 0.375)
          ctx.save()
          ctx.translate(cx, cy)
          ctx.rotate(rotRad)

          ctx.beginPath()
          ctx.arc(0, 0, labelR, 0, Math.PI * 2)
          ctx.clip()

          if (hasArt && artImg) {
            const aspect = artImg.naturalWidth / artImg.naturalHeight
            const drawW = aspect >= 1 ? labelR * 2 * aspect : labelR * 2
            const drawH = aspect >= 1 ? labelR * 2 : (labelR * 2) / aspect
            ctx.drawImage(artImg, -drawW / 2, -drawH / 2, drawW, drawH)
          } else {
            // Lower half: archival cream
            const creamGrad = ctx.createLinearGradient(0, -labelR, 0, labelR)
            creamGrad.addColorStop(0, '#f4ebd6')
            creamGrad.addColorStop(1, '#e7ddc6')
            ctx.fillStyle = creamGrad
            ctx.fillRect(-labelR, -labelR, labelR * 2, labelR * 2)

            // Upper half: terracotta crimson
            const redGrad = ctx.createLinearGradient(0, -labelR, 0, 0)
            redGrad.addColorStop(0, '#ab3d38')
            redGrad.addColorStop(1, '#94302e')
            ctx.fillStyle = redGrad
            ctx.fillRect(-labelR, -labelR, labelR * 2, labelR)

            // Inner vintage hairline border
            ctx.beginPath()
            ctx.arc(0, 0, labelR - 5, 0, Math.PI * 2)
            ctx.strokeStyle = 'rgba(240, 227, 199, 0.65)'
            ctx.lineWidth = 0.95
            ctx.stroke()

            // Mini waveform emblem at top
            const emY = -labelR * 0.6
            const emR = labelR * 0.14
            ctx.beginPath()
            ctx.arc(0, emY, emR, 0, Math.PI * 2)
            ctx.strokeStyle = 'rgba(245, 235, 212, 0.85)'
            ctx.lineWidth = 1.0
            ctx.stroke()
            const barHeights = [0.35, 0.72, 1.0, 0.65, 0.35]
            ctx.fillStyle = 'rgba(245, 235, 212, 0.9)'
            barHeights.forEach((h, idx) => {
              const bx = (idx - 2) * (emR * 0.32)
              const bh = emR * 0.95 * h
              ctx.fillRect(bx - 0.8, emY - bh / 2, 1.6, bh)
            })

            // TUNEDROP wordmark
            ctx.fillStyle = '#f8f0e0'
            ctx.font = `700 ${Math.max(9.5, labelR * 0.175)}px -apple-system, "Segoe UI", sans-serif`
            ctx.textAlign = 'center'
            ctx.textBaseline = 'middle'
            ctx.fillText('TUNEDROP', 0, -labelR * 0.28)

            // Subtle cream horizontal divider
            ctx.fillStyle = 'rgba(115, 92, 72, 0.26)'
            ctx.fillRect(-labelR * 0.6, labelR * 0.25, labelR * 1.2, 0.8)

            // 33⅓ RPM · STEREO
            ctx.fillStyle = '#424242'
            ctx.font = `600 ${Math.max(7.5, labelR * 0.118)}px "Cascadia Mono", Consolas, monospace`
            ctx.fillText('33⅓ RPM · STEREO', 0, labelR * 0.44)

            ctx.fillStyle = '#707070'
            ctx.font = `500 ${Math.max(6.5, labelR * 0.092)}px "Cascadia Mono", Consolas, monospace`
            ctx.fillText('SIDE A · HI-FI', 0, labelR * 0.62)
          }

          // Embossed vinyl pressing rings
          ctx.beginPath()
          ctx.arc(0, 0, labelR - 0.6, 0, Math.PI * 2)
          ctx.strokeStyle = 'rgba(0,0,0,0.32)'
          ctx.lineWidth = 1.3
          ctx.stroke()

          ctx.beginPath()
          ctx.arc(0, 0, labelR * 0.58, 0, Math.PI * 2)
          ctx.strokeStyle = 'rgba(255,255,255,0.24)'
          ctx.lineWidth = 0.8
          ctx.stroke()

          ctx.restore()

          // 10. Machined Stainless Steel Center Spindle Cap
          ctx.save()
          ctx.shadowColor = 'rgba(0,0,0,0.55)'
          ctx.shadowBlur = 4
          ctx.shadowOffsetY = 1.5
          const spGrad = ctx.createRadialGradient(cx - 2.5, cy - 2.5, 1, cx, cy, 8)
          spGrad.addColorStop(0, '#ffffff')
          spGrad.addColorStop(0.55, '#b0b0b4')
          spGrad.addColorStop(1, '#525256')
          ctx.beginPath()
          ctx.arc(cx, cy, 7.5, 0, Math.PI * 2)
          ctx.fillStyle = spGrad
          ctx.fill()
          ctx.lineWidth = 0.9
          ctx.strokeStyle = 'rgba(0,0,0,0.45)'
          ctx.stroke()
          ctx.restore()

          // 11. Live Optical Scan Ring (Parsing) or Golden Lathe Cutting Arc (Downloading)
          const curMode = modeRef.current
          if (curMode.kind === 'parsing') {
            const sweep = ((now / 1000) * 2.8) % (Math.PI * 2)
            const ringGrad = ctx.createConicGradient(sweep, cx, cy)
            ringGrad.addColorStop(0, 'rgba(255,255,255,0.95)')
            ringGrad.addColorStop(0.18, 'rgba(250,204,132,0.85)')
            ringGrad.addColorStop(0.45, 'rgba(255,255,255,0)')
            ringGrad.addColorStop(0.78, 'rgba(158,209,255,0.75)')
            ringGrad.addColorStop(1, 'rgba(255,255,255,0.95)')
            ctx.beginPath()
            ctx.arc(cx, cy, R * 0.992, 0, Math.PI * 2)
            ctx.lineWidth = 3
            ctx.strokeStyle = ringGrad
            ctx.stroke()
          } else if (curMode.kind === 'downloading') {
            const prog = Math.max(0.03, Math.min(curMode.progress, 1))
            ctx.save()
            ctx.shadowColor = 'rgba(255,198,102,0.75)'
            ctx.shadowBlur = 10
            ctx.beginPath()
            ctx.arc(cx, cy, R * 0.992, -Math.PI / 2, -Math.PI / 2 + prog * Math.PI * 2)
            ctx.lineWidth = 4
            ctx.lineCap = 'round'
            ctx.strokeStyle = accentRef.current || '#f7c56b'
            ctx.stroke()
            ctx.restore()
          }

          ctx.restore()
        }
      }

      rafId = requestAnimationFrame(drawFrame)
    }

    rafId = requestAnimationFrame(drawFrame)
    return () => cancelAnimationFrame(rafId)
  }, [platterD, artworkLoadedKey])

  const sleeveSide = platterD * 0.56
  const sleeveLeft = platterCenterX - platterD * 0.255 - sleeveSide / 2
  const sleeveTop = platterCenterY + platterD * 0.04 - sleeveSide / 2
  const rawSleeveImg = peekingSleeveURL || artworkURL
  const sleeveImg =
    rawSleeveImg && /^https?:\/\//i.test(rawSleeveImg) && window.tunedrop?.getArtworkProxyURL
      ? window.tunedrop.getArtworkProxyURL(rawSleeveImg)
      : rawSleeveImg

  // Sculpted S-Curved Chrome Tonearm coordinates (local coords centered on gimbal pivot 0,0)
  const s = armScale
  const tipX = -44 * s
  const tipY = 236 * s
  const wandPath = `M ${9 * s} ${-42 * s} L 0 0 C ${-18 * s} ${92 * s}, ${16 * s} ${178 * s}, ${tipX} ${tipY}`

  return (
    <div ref={containerRef} style={{ position: 'relative', width: '100%', height: '100%', overflow: 'hidden' }}>
      {/* 1. Embossed Concentric Deck Ripples + Live Acoustic Waves */}
      <svg
        width={size.width}
        height={size.height}
        style={{ position: 'absolute', inset: 0, pointerEvents: 'none' }}
      >
        {[0, 1, 2].map((i) => {
          const r = (platterD * (1.14 + i * 0.16)) / 2
          return (
            <circle
              key={i}
              cx={platterCenterX}
              cy={platterCenterY}
              r={r}
              fill="none"
              stroke={isDark ? 'rgba(255,255,255,0.055)' : 'rgba(255,255,255,0.52)'}
              strokeWidth={2}
            />
          )
        })}
        {shouldSpin && (
          <circle
            cx={platterCenterX}
            cy={platterCenterY}
            r={platterD * 0.54}
            fill="none"
            stroke={accentColor || 'rgba(198, 72, 62, 0.32)'}
            strokeWidth={1.6}
            style={{
              transformOrigin: `${platterCenterX}px ${platterCenterY}px`,
              animation: 'pulseRipple 2.4s ease-out infinite',
            }}
          />
        )}
      </svg>

      {/* 2. Scheme C Signature: Tilted Vintage Vinyl Sleeve Peeking Artfully Under Left Platter Edge */}
      <div
        style={{
          position: 'absolute',
          left: sleeveLeft,
          top: sleeveTop,
          width: sleeveSide,
          height: sleeveSide,
          borderRadius: 6,
          overflow: 'hidden',
          background: 'linear-gradient(135deg, #ad3530 0%, #852421 100%)',
          boxShadow: isDark
            ? '-4px 8px 18px rgba(0,0,0,0.55)'
            : '-4px 8px 16px rgba(0,0,0,0.24)',
          border: '1px solid rgba(255,255,255,0.28)',
          transform: `rotate(${isDropHovering ? -13 : -11}deg)`,
          transition: 'transform 0.36s cubic-bezier(0.22, 1, 0.36, 1)',
          pointerEvents: 'none',
        }}
      >
        {sleeveImg && (
          <img
            src={sleeveImg}
            alt=""
            style={{ width: '100%', height: '100%', objectFit: 'cover', display: 'block' }}
          />
        )}
      </div>

      {/* 3. Monumental 3-Row Strobe Platter + 64-Groove Vinyl LP + Label */}
      <div
        onClick={onPlatterTap}
        onMouseEnter={() => setIsHovered(true)}
        onMouseLeave={() => setIsHovered(false)}
        title={shouldSpin ? t('点击停转唱盘', 'Click to stop platter') : t('点击启动唱盘 / 试听', 'Click to spin platter / play')}
        style={{
          position: 'absolute',
          left: platterCenterX - (platterD + 48) / 2,
          top: platterCenterY - (platterD + 48) / 2,
          width: platterD + 48,
          height: platterD + 48,
          cursor: 'pointer',
          transform: `scale(${isDropHovering ? 1.026 : isHovered && mode.kind === 'idle' ? 1.008 : 1})`,
          transition: 'transform 0.32s cubic-bezier(0.22, 1, 0.36, 1)',
        }}
      >
        <canvas
          ref={platterCanvasRef}
          style={{ width: platterD + 48, height: platterD + 48, display: 'block' }}
        />

        {/* Completion crystal glass checkmark over spindle */}
        {mode.kind === 'completed' && (
          <div
            style={{
              position: 'absolute',
              left: '50%',
              top: '50%',
              transform: 'translate(-50%, -50%)',
              width: 68,
              height: 68,
              borderRadius: '50%',
              background: 'rgba(0,0,0,0.45)',
              backdropFilter: 'blur(12px)',
              border: '1.5px solid rgba(255,255,255,0.55)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: '0 8px 24px rgba(0,0,0,0.35)',
            }}
          >
            <svg width="30" height="30" viewBox="0 0 24 24" fill="none">
              <path
                d="M5 12.5L9.8 17.3L19 7.5"
                stroke="#fff"
                strokeWidth="2.8"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
            </svg>
          </div>
        )}
      </div>

      {/* 4. Sculpted S-Curved Audiophile Chrome Tonearm Assembly (Scheme C Signature!) */}
      <svg
        width={size.width}
        height={size.height}
        style={{ position: 'absolute', inset: 0, pointerEvents: 'none', overflow: 'visible' }}
      >
        <defs>
          <linearGradient id="gimbalOuter" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0%" stopColor={isDark ? '#424247' : '#e6e6e8'} />
            <stop offset="100%" stopColor={isDark ? '#1e1e21' : '#adadad'} />
          </linearGradient>
          <radialGradient id="gimbalWell" cx="50%" cy="50%" r="50%">
            <stop offset="10%" stopColor="#4c4c50" />
            <stop offset="100%" stopColor="#262629" />
          </radialGradient>
          <linearGradient id="chromeWand" x1="0" y1="0" x2="1" y2="0">
            <stop offset="0%" stopColor="#606066" />
            <stop offset="48%" stopColor="#f4f4f6" />
            <stop offset="100%" stopColor="#85858c" />
          </linearGradient>
          <linearGradient id="headshellMetal" x1="0" y1="0" x2="1" y2="0">
            <stop offset="0%" stopColor="#e2e2e5" />
            <stop offset="50%" stopColor="#8e8e94" />
            <stop offset="100%" stopColor="#bcbcc2" />
          </linearGradient>
          <radialGradient id="stylusAmberGlow" cx="50%" cy="50%" r="50%">
            <stop offset="0%" stopColor="rgba(255, 235, 174, 0.95)" />
            <stop offset="45%" stopColor="rgba(255, 173, 64, 0.58)" />
            <stop offset="100%" stopColor="rgba(255, 173, 64, 0)" />
          </radialGradient>
          <filter id="armShadowDown" x="-40%" y="-40%" width="180%" height="180%">
            <feDropShadow dx="2.5" dy="4" stdDeviation="3.5" floodColor="#000" floodOpacity="0.42" />
          </filter>
          <filter id="armShadowUp" x="-40%" y="-40%" width="180%" height="180%">
            <feDropShadow dx="7" dy="12" stdDeviation="7.5" floodColor="#000" floodOpacity="0.24" />
          </filter>
        </defs>

        <g transform={`translate(${pivotX}, ${pivotY})`}>
          {/* Stationary Machined Circular Gimbal Base Plate + Anti-Skate Knurled Dial */}
          <g>
            <circle
              cx={0}
              cy={0}
              r={48 * s}
              fill="url(#gimbalOuter)"
              stroke="rgba(255,255,255,0.58)"
              strokeWidth={1.1}
              style={{ filter: 'drop-shadow(0 4px 8px rgba(0,0,0,0.22))' }}
            />
            <circle cx={0} cy={0} r={40 * s} fill="url(#gimbalWell)" />
            <circle
              cx={0}
              cy={0}
              r={33 * s}
              fill="none"
              stroke="rgba(235,235,240,0.72)"
              strokeWidth={2 * s}
            />
            {/* Anti-skate knurled dial */}
            <g transform={`translate(${34 * s}, ${8 * s})`}>
              <circle
                cx={0}
                cy={0}
                r={11 * s}
                fill="#1d1d20"
                stroke="rgba(255,255,255,0.36)"
                strokeWidth={0.9}
              />
              <rect
                x={-0.8}
                y={-7.5 * s}
                width={1.6}
                height={6 * s}
                fill="rgba(255,255,255,0.78)"
                rx={0.8}
              />
            </g>
            {/* Cueing lever */}
            <rect
              x={-2 * s}
              y={-13 * s}
              width={4 * s}
              height={26 * s}
              rx={2 * s}
              fill="url(#headshellMetal)"
              transform={`translate(${24 * s}, ${28 * s}) rotate(38)`}
            />
          </g>

          {/* Rotating S-Curved Tonearm + Counterweight + 3-Hole Skeletonized Headshell + Stylus Glow */}
          <g
            style={{
              transform: `rotate(${tonearmAngle}deg)`,
              transformOrigin: '0px 0px',
              transition: 'transform 0.72s cubic-bezier(0.22, 1, 0.36, 1)',
            }}
            filter={isStylusDown ? 'url(#armShadowDown)' : 'url(#armShadowUp)'}
          >
            {/* Rear calibrated knurled counterweight */}
            <g transform={`translate(${11 * s}, ${-50 * s}) rotate(12)`}>
              <rect
                x={-12 * s}
                y={-17 * s}
                width={24 * s}
                height={34 * s}
                rx={5 * s}
                fill="url(#headshellMetal)"
                stroke="rgba(255,255,255,0.42)"
                strokeWidth={0.8}
              />
              <rect x={-12 * s} y={3 * s} width={24 * s} height={5 * s} fill="rgba(0,0,0,0.55)" />
            </g>

            {/* Chrome S-Curve Wand */}
            <path
              d={wandPath}
              fill="none"
              stroke="url(#chromeWand)"
              strokeWidth={8.5 * s}
              strokeLinecap="round"
              strokeLinejoin="round"
            />
            {/* Specular highlight glint */}
            <path
              d={wandPath}
              fill="none"
              stroke="rgba(255,255,255,0.72)"
              strokeWidth={2.2 * s}
              strokeLinecap="round"
              strokeLinejoin="round"
              transform={`translate(${-1.4 * s}, ${-0.6 * s})`}
            />

            {/* Gimbal Yoke Bridge over pivot */}
            <rect
              x={-22 * s}
              y={-7.5 * s}
              width={44 * s}
              height={15 * s}
              rx={4 * s}
              fill="url(#headshellMetal)"
              stroke="rgba(255,255,255,0.52)"
              strokeWidth={0.8}
              transform="rotate(12)"
            />
            <circle cx={0} cy={0} r={7 * s} fill="#e8e8ec" stroke="rgba(0,0,0,0.28)" strokeWidth={0.8} />

            {/* Warm golden-amber pinpoint stylus glow when dropped */}
            {isStylusDown && (
              <circle
                cx={tipX - 18 * s}
                cy={tipY + 26 * s}
                r={22 * s}
                fill="url(#stylusAmberGlow)"
                style={{ mixBlendMode: 'screen' }}
              />
            )}

            {/* Skeletonized 3-Hole Brushed-Titanium Headshell + Chrome Finger Lift */}
            <g transform={`translate(${tipX - 6 * s}, ${tipY + 12 * s}) rotate(38)`}>
              {/* Coupling nut */}
              <rect x={-6 * s} y={-25 * s} width={12 * s} height={7 * s} rx={2 * s} fill="#36363a" />
              {/* Main headshell plate */}
              <rect
                x={-10.5 * s}
                y={-21 * s}
                width={21 * s}
                height={42 * s}
                rx={4.5 * s}
                fill="url(#headshellMetal)"
                stroke="rgba(255,255,255,0.58)"
                strokeWidth={0.85}
              />
              {/* 3 iconic skeletonized weight-reduction cutouts */}
              <rect x={-4.5 * s} y={-13 * s} width={9 * s} height={4.5 * s} rx={2.2 * s} fill="#26262a" />
              <rect x={-4.5 * s} y={-4.5 * s} width={9 * s} height={4.5 * s} rx={2.2 * s} fill="#26262a" />
              <circle cx={0} cy={6 * s} r={2.6 * s} fill="#26262a" />

              {/* Stylus diamond tip */}
              <circle
                cx={0}
                cy={17 * s}
                r={2.3 * s}
                fill={isStylusDown ? '#ffe18c' : '#58585c'}
              />

              {/* Curved chrome finger-lift */}
              <rect
                x={6 * s}
                y={10.5 * s}
                width={18 * s}
                height={3 * s}
                rx={1.5 * s}
                fill="#efefef"
                transform={`rotate(14, ${15 * s}, ${12 * s})`}
              />
            </g>
          </g>
        </g>
      </svg>

      {/* 5. Machined Concave Circular Power / Start-Stop Button (Bottom-Left) */}
      <button
        type="button"
        onClick={onPlatterTap}
        title={shouldSpin ? t('停转唱盘', 'Stop platter') : t('启动唱盘 / 试听', 'Spin platter / play')}
        style={{
          position: 'absolute',
          left: 23,
          bottom: 16,
          width: 38,
          height: 38,
          borderRadius: '50%',
          border: 'none',
          padding: 0,
          cursor: 'pointer',
          background: isDark
            ? 'linear-gradient(135deg, #29292d 0%, #4d4d54 100%)'
            : 'linear-gradient(135deg, #c2c2c6 0%, #f5f5f7 100%)',
          boxShadow: isDark
            ? '0 3px 8px rgba(0,0,0,0.52)'
            : '0 3px 8px rgba(0,0,0,0.18)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <div
          style={{
            width: 30,
            height: 30,
            borderRadius: '50%',
            background: isDark
              ? 'radial-gradient(circle at 72% 72%, #38383d 0%, #1c1c20 100%)'
              : 'radial-gradient(circle at 72% 72%, #f4f4f6 0%, #cccccc 100%)',
            border: isDark
              ? '1px solid rgba(255,255,255,0.2)'
              : '1px solid rgba(255,255,255,0.88)',
            display: 'flex',
            alignItems: 'flex-start',
            justifyContent: 'center',
            paddingTop: 5,
          }}
        >
          <span
            style={{
              width: 5.5,
              height: 5.5,
              borderRadius: '50%',
              background: shouldSpin ? '#38d97a' : '#f59e3d',
              boxShadow: shouldSpin
                ? '0 0 7px rgba(56,217,122,0.9)'
                : '0 0 4px rgba(245,158,61,0.85)',
            }}
          />
        </div>
      </button>

      <style>{`
        @keyframes pulseRipple {
          0% { transform: scale(0.95); opacity: 0.45; }
          100% { transform: scale(1.42); opacity: 0; }
        }
      `}</style>
    </div>
  )
}
