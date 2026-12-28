import React, { useState } from 'react'
import {
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  Folder,
  Pause,
  Play,
  RotateCw,
  Trash2,
  X,
  XCircle,
} from 'lucide-react'
import { type DownloadTaskItem, MEDIA_FORMAT_META, formatCompact } from '@shared/types'
import { useI18n } from '../i18n'

interface QueueViewProps {
  tasks: DownloadTaskItem[]
  playingFilePath: string | null
  isAudioPlaying: boolean
  hasMiniPlayer: boolean
  onCancel: (id: string) => void
  onRetry: (id: string) => void
  onRemove: (id: string) => void
  onClearFinished: () => void
  onReveal: (path: string) => void
  onPlay: (path: string, title: string, uploader: string, thumb?: string) => void
  onTogglePlayPause: () => void
}

export const QueueView: React.FC<QueueViewProps> = ({
  tasks,
  playingFilePath,
  isAudioPlaying,
  hasMiniPlayer,
  onCancel,
  onRetry,
  onRemove,
  onClearFinished,
  onReveal,
  onPlay,
  onTogglePlayPause,
}) => {
  const { t } = useI18n()
  const [expandedLogs, setExpandedLogs] = useState<Record<string, boolean>>({})
  const hasFinished = tasks.some((t) => ['completed', 'failed', 'cancelled'].includes(t.status))

  return (
    <div
      style={{
        flex: 1,
        display: 'flex',
        flexDirection: 'column',
        gap: 14,
        padding: `10px 30px ${hasMiniPlayer ? 96 : 24}px`,
        minHeight: 0,
      }}
    >
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ display: 'flex', alignItems: 'baseline', gap: 10 }}>
          <h2 style={{ fontSize: 18, fontWeight: 700 }}>{t('下载队列', 'Download Queue')}</h2>
          <span className="mono" style={{ fontSize: 12, color: 'var(--ink-secondary)' }}>
            {t(`${tasks.length} 项`, `${tasks.length} item(s)`)}
          </span>
        </div>
        {hasFinished && (
          <button
            type="button"
            className="btn-clear"
            style={{ height: 30, padding: '0 12px', fontSize: 12 }}
            onClick={onClearFinished}
          >
            <Trash2 size={13} /> {t('清理已结束', 'Clear Finished')}
          </button>
        )}
      </div>

      {tasks.length === 0 ? (
        <div
          className="glass-card"
          style={{
            flex: 1,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 8,
            color: 'var(--ink-secondary)',
          }}
        >
          <span className="mono" style={{ fontSize: 12, letterSpacing: '0.16em', color: 'var(--ink-tertiary)' }}>
            QUEUE · EMPTY
          </span>
          <span style={{ fontSize: 13 }}>{t('当前没有进行中或历史队列任务', 'No active or queued download tasks')}</span>
        </div>
      ) : (
        <div style={{ flex: 1, minHeight: 0, overflow: 'auto', display: 'flex', flexDirection: 'column', gap: 10 }}>
          {tasks.map((task) => {
            const isActive = ['queued', 'preparing', 'downloading', 'converting'].includes(task.status)
            const isPlayingThis = Boolean(
              task.outputFilePath && playingFilePath === task.outputFilePath && isAudioPlaying
            )
            const logOpen = Boolean(expandedLogs[task.id])
            const fmtLabel = MEDIA_FORMAT_META[task.request.format]?.shortLabel || task.request.format.toUpperCase()

            return (
              <div key={task.id} className="glass-card" style={{ padding: '14px 16px' }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
                  {task.thumbnailURL ? (
                    <img
                      src={task.thumbnailURL}
                      alt=""
                      style={{ width: 52, height: 52, borderRadius: 10, objectFit: 'cover', flexShrink: 0 }}
                    />
                  ) : (
                    <div
                      style={{
                        width: 52,
                        height: 52,
                        borderRadius: 10,
                        background: 'var(--hover-tint)',
                        display: 'flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        fontWeight: 700,
                        fontSize: 11,
                        color: 'var(--ink-secondary)',
                        flexShrink: 0,
                      }}
                      className="mono"
                    >
                      {fmtLabel}
                    </div>
                  )}

                  <div style={{ flex: 1, minWidth: 0, display: 'flex', flexDirection: 'column', gap: 5 }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                      <span
                        style={{
                          fontSize: 14,
                          fontWeight: 600,
                          overflow: 'hidden',
                          textOverflow: 'ellipsis',
                          whiteSpace: 'nowrap',
                        }}
                      >
                        {task.title}
                      </span>
                      <span className="studio-badge mono">{fmtLabel}</span>
                      {task.request.clipRange && (
                        <span className="studio-badge mono">
                          {formatCompact(task.request.clipRange.startSeconds)}–
                          {formatCompact(task.request.clipRange.endSeconds)}
                        </span>
                      )}
                    </div>

                    {isActive && (
                      <div style={{ height: 5, borderRadius: 999, background: 'rgba(128,128,128,0.2)', overflow: 'hidden' }}>
                        <div
                          style={{
                            width: `${Math.round(Math.min(Math.max(task.progress, 0.03), 1) * 100)}%`,
                            height: '100%',
                            background: 'var(--prominent-bg)',
                            transition: 'width 0.22s ease',
                          }}
                        />
                      </div>
                    )}

                    <div style={{ display: 'flex', alignItems: 'center', gap: 10, fontSize: 11.5, color: 'var(--ink-secondary)' }}>
                      {task.status === 'completed' && <CheckCircle2 size={13} color="#2bc663" />}
                      {task.status === 'failed' && <XCircle size={13} color="#dc3545" />}
                      <span>{task.errorMessage || task.statusDetail}</span>
                      {task.speedText && <span className="mono">{task.speedText}</span>}
                      {task.etaText && <span className="mono">{task.etaText}</span>}
                    </div>
                  </div>

                  <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6, flexShrink: 0 }}>
                    {task.status === 'completed' && task.outputFilePath && (
                      <>
                        <button
                          type="button"
                          className="btn-prominent"
                          style={{ width: 34, height: 34, padding: 0 }}
                          onClick={() => {
                            if (playingFilePath === task.outputFilePath) {
                              onTogglePlayPause()
                            } else {
                              onPlay(task.outputFilePath!, task.title, task.uploader, task.thumbnailURL)
                            }
                          }}
                          title={isPlayingThis ? t('暂停', 'Pause') : t('试听', 'Play')}
                        >
                          {isPlayingThis ? <Pause size={14} fill="currentColor" /> : <Play size={14} fill="currentColor" />}
                        </button>
                        <button
                          type="button"
                          className="btn-clear"
                          style={{ width: 34, height: 34, padding: 0 }}
                          onClick={() => onReveal(task.outputFilePath!)}
                          title={t('打开所在文件夹', 'Show in Folder')}
                        >
                          <Folder size={14} />
                        </button>
                      </>
                    )}

                    {isActive && (
                      <button
                        type="button"
                        className="btn-clear"
                        style={{ width: 34, height: 34, padding: 0 }}
                        onClick={() => onCancel(task.id)}
                        title={t('取消', 'Cancel')}
                      >
                        <X size={14} />
                      </button>
                    )}

                    {(task.status === 'failed' || task.status === 'cancelled') && (
                      <button
                        type="button"
                        className="btn-prominent"
                        style={{ width: 34, height: 34, padding: 0 }}
                        onClick={() => onRetry(task.id)}
                        title={t('重试', 'Retry')}
                      >
                        <RotateCw size={14} />
                      </button>
                    )}

                    {task.logLines.length > 0 && (
                      <button
                        type="button"
                        className="btn-clear"
                        style={{ width: 30, height: 30, padding: 0 }}
                        onClick={() => setExpandedLogs((prev) => ({ ...prev, [task.id]: !prev[task.id] }))}
                        title={t('查看日志', 'Toggle Log')}
                      >
                        {logOpen ? <ChevronUp size={13} /> : <ChevronDown size={13} />}
                      </button>
                    )}

                    {!isActive && (
                      <button
                        type="button"
                        className="btn-clear"
                        style={{ width: 30, height: 30, padding: 0 }}
                        onClick={() => onRemove(task.id)}
                        title={t('移除', 'Remove')}
                      >
                        <Trash2 size={13} />
                      </button>
                    )}
                  </div>
                </div>

                {logOpen && task.logLines.length > 0 && (
                  <pre
                    className="mono"
                    style={{
                      marginTop: 10,
                      padding: 10,
                      borderRadius: 10,
                      background: 'rgba(0,0,0,0.08)',
                      fontSize: 10.5,
                      maxHeight: 140,
                      overflow: 'auto',
                      whiteSpace: 'pre-wrap',
                      color: 'var(--ink-secondary)',
                      userSelect: 'text',
                    }}
                  >
                    {task.logLines.join('\n')}
                  </pre>
                )}
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
