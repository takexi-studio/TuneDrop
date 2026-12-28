import React, { useEffect, useState } from 'react'
import { Loader2, Pause, Play, Repeat, Repeat1, Shuffle, SkipBack, SkipForward, Volume2, X } from 'lucide-react'
import { type PlaybackRepeatMode, formatCompact } from '@shared/types'
import { useI18n } from '../i18n'

interface MiniPlayerBarProps {
  title: string
  uploader: string
  artworkURL?: string
  isPlaying: boolean
  isBuffering?: boolean
  currentTime: number
  duration: number
  volume: number
  repeatMode: PlaybackRepeatMode
  hasTrackNav: boolean
  onCycleRepeatMode: () => void
  onPrev: () => void
  onNext: () => void
  onTogglePlayPause: () => void
  onSeek: (sec: number) => void
  onVolumeChange: (vol: number) => void
  onStop: () => void
}

export const MiniPlayerBar: React.FC<MiniPlayerBarProps> = ({
  title,
  uploader,
  artworkURL,
  isPlaying,
  isBuffering = false,
  currentTime,
  duration,
  volume,
  repeatMode,
  hasTrackNav,
  onCycleRepeatMode,
  onPrev,
  onNext,
  onTogglePlayPause,
  onSeek,
  onVolumeChange,
  onStop,
}) => {
  const { t } = useI18n()
  const [artFailed, setArtFailed] = useState(false)
  useEffect(() => {
    setArtFailed(false)
  }, [artworkURL])
  const safeDur = Math.max(duration, 0.1)
  const repeatTitle =
    repeatMode === 'repeatOne'
      ? t('单曲循环', 'Repeat One')
      : repeatMode === 'shuffle'
        ? t('随机播放', 'Shuffle')
        : t('列表循环', 'Repeat All')

  return (
    <div className="glass-capsule mini-player">
      {artworkURL && !artFailed ? (
        <img
          src={artworkURL}
          alt=""
          onError={() => setArtFailed(true)}
          style={{ width: 42, height: 42, borderRadius: '50%', objectFit: 'cover', flexShrink: 0 }}
        />
      ) : (
        <div
          style={{
            width: 42,
            height: 42,
            borderRadius: '50%',
            background: '#1c1d20',
            border: '2px solid rgba(255,255,255,0.2)',
            flexShrink: 0,
          }}
        />
      )}

      <div style={{ width: 142, minWidth: 0 }}>
        <div
          style={{
            fontSize: 12.5,
            fontWeight: 600,
            whiteSpace: 'nowrap',
            overflow: 'hidden',
            textOverflow: 'ellipsis',
          }}
        >
          {title}
        </div>
        {(isBuffering || uploader) && (
          <div
            style={{
              fontSize: 10.5,
              color: 'var(--ink-secondary)',
              whiteSpace: 'nowrap',
              overflow: 'hidden',
              textOverflow: 'ellipsis',
            }}
          >
            {isBuffering ? t('正在缓冲音轨...', 'Buffering audio...') : uploader}
          </div>
        )}
      </div>

      <div style={{ display: 'inline-flex', alignItems: 'center', gap: 4, flexShrink: 0 }}>
        <button
          type="button"
          className="readout-btn"
          style={{
            width: 26,
            height: 26,
            justifyContent: 'center',
            color: repeatMode === 'sequence' ? 'var(--ink-secondary)' : 'var(--ink)',
          }}
          onClick={onCycleRepeatMode}
          title={repeatTitle}
        >
          {repeatMode === 'repeatOne' ? (
            <Repeat1 size={14} />
          ) : repeatMode === 'shuffle' ? (
            <Shuffle size={13} />
          ) : (
            <Repeat size={13} />
          )}
        </button>

        <button
          type="button"
          className="readout-btn"
          style={{ width: 26, height: 26, justifyContent: 'center', opacity: hasTrackNav ? 1 : 0.35 }}
          disabled={!hasTrackNav}
          onClick={onPrev}
          title={t('上一首', 'Previous')}
        >
          <SkipBack size={14} />
        </button>

        <button
          type="button"
          className="btn-prominent"
          style={{ width: 34, height: 34, padding: 0, flexShrink: 0 }}
          onClick={onTogglePlayPause}
        >
          {isBuffering ? (
            <Loader2 size={14} style={{ animation: 'spin 1s linear infinite' }} />
          ) : isPlaying ? (
            <Pause size={14} fill="currentColor" />
          ) : (
            <Play size={14} fill="currentColor" style={{ marginLeft: 1 }} />
          )}
        </button>

        <button
          type="button"
          className="readout-btn"
          style={{ width: 26, height: 26, justifyContent: 'center', opacity: hasTrackNav ? 1 : 0.35 }}
          disabled={!hasTrackNav}
          onClick={onNext}
          title={t('下一首', 'Next')}
        >
          <SkipForward size={14} />
        </button>
      </div>

      <div style={{ flex: 1, display: 'flex', alignItems: 'center', gap: 8 }}>
        <span className="mono" style={{ fontSize: 10.5, color: 'var(--ink-secondary)', width: 36, textAlign: 'right' }}>
          {formatCompact(currentTime)}
        </span>
        <input
          type="range"
          min={0}
          max={safeDur}
          step={0.1}
          value={Math.min(currentTime, safeDur)}
          onChange={(e) => onSeek(Number(e.target.value))}
          style={{ flex: 1, accentColor: 'var(--prominent-bg)', cursor: 'pointer' }}
        />
        <span className="mono" style={{ fontSize: 10.5, color: 'var(--ink-secondary)', width: 36 }}>
          {formatCompact(duration)}
        </span>
      </div>

      <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6, width: 82 }}>
        <Volume2 size={14} style={{ color: 'var(--ink-secondary)' }} />
        <input
          type="range"
          min={0}
          max={1}
          step={0.02}
          value={volume}
          onChange={(e) => onVolumeChange(Number(e.target.value))}
          style={{ width: 58, accentColor: 'var(--prominent-bg)', cursor: 'pointer' }}
        />
      </div>

      <button
        type="button"
        className="readout-btn"
        onClick={onStop}
        title={t('关闭播放器', 'Close Player')}
      >
        <X size={14} />
      </button>
    </div>
  )
}
