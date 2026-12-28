import React, { useMemo, useState } from 'react'
import { Folder, FolderPlus, Music, Pause, Play, Plus, RotateCw, Search, Trash2 } from 'lucide-react'
import {
  type HistoryItem,
  MEDIA_FORMAT_META,
  formatCompact,
  formatFileSize,
} from '@shared/types'
import { useI18n } from '../i18n'

interface HistoryViewProps {
  items: HistoryItem[]
  playingFilePath: string | null
  isAudioPlaying: boolean
  hasMiniPlayer: boolean
  onPlay: (item: HistoryItem) => void
  onTogglePlayPause: () => void
  onImportLocalFiles: () => void
  onImportLocalFolder: () => void
  onReveal: (filePath: string) => void
  onReloadURL: (url: string) => void
  onDelete: (id: string) => void
  onClearAll: () => void
}

export const HistoryView: React.FC<HistoryViewProps> = ({
  items,
  playingFilePath,
  isAudioPlaying,
  hasMiniPlayer,
  onPlay,
  onTogglePlayPause,
  onImportLocalFiles,
  onImportLocalFolder,
  onReveal,
  onReloadURL,
  onDelete,
  onClearAll,
}) => {
  const { t } = useI18n()
  const [query, setQuery] = useState('')

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase()
    if (!q) return items
    return items.filter(
      (i) =>
        i.title.toLowerCase().includes(q) ||
        i.uploader.toLowerCase().includes(q) ||
        i.format.toLowerCase().includes(q)
    )
  }, [items, query])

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
      <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
        <h2 style={{ fontSize: 18, fontWeight: 700 }}>{t('音乐库', 'Library')}</h2>
        <span className="mono" style={{ fontSize: 12, color: 'var(--ink-secondary)' }}>
          {t(`${items.length} 张唱片`, `${items.length} track(s)`)}
        </span>
        <div style={{ flex: 1 }} />
        <button
          type="button"
          className="btn-prominent"
          style={{ height: 34, padding: '0 13px', fontSize: 12 }}
          onClick={onImportLocalFiles}
          title={t('导入本地 MP3 / FLAC / M4A / WAV 音乐文件', 'Import local MP3 / FLAC / M4A / WAV files')}
        >
          <Plus size={13} /> {t('导入本地音乐', 'Import Music')}
        </button>
        <button
          type="button"
          className="btn-clear"
          style={{ height: 34, padding: '0 11px', fontSize: 12 }}
          onClick={onImportLocalFolder}
          title={t('批量导入整个音乐文件夹', 'Import an entire music folder')}
        >
          <FolderPlus size={13} /> {t('导入文件夹', 'Import Folder')}
        </button>
        <div className="glass-capsule" style={{ height: 34, padding: '0 12px', display: 'flex', alignItems: 'center', gap: 8, width: 196 }}>
          <Search size={13} style={{ color: 'var(--ink-tertiary)' }} />
          <input
            type="text"
            placeholder={t('搜索曲名或格式...', 'Search tracks or format...')}
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            style={{ border: 'none', outline: 'none', background: 'transparent', fontSize: 12.5, width: '100%' }}
          />
        </div>
        {items.length > 0 && (
          <button
            type="button"
            className="btn-clear"
            style={{ height: 34, padding: '0 12px', fontSize: 12 }}
            onClick={onClearAll}
          >
            <Trash2 size={13} /> {t('清空', 'Clear')}
          </button>
        )}
      </div>

      {filtered.length === 0 ? (
        <div
          className="glass-card"
          style={{
            flex: 1,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: 10,
            color: 'var(--ink-secondary)',
          }}
        >
          <span className="mono" style={{ fontSize: 12, letterSpacing: '0.16em', color: 'var(--ink-tertiary)' }}>
            LIBRARY · EMPTY
          </span>
          <span style={{ fontSize: 13 }}>
            {items.length === 0
              ? t('下载的歌曲会自动收藏在此，也可点击上方导入或直接拖入本地音乐', 'Exported songs appear here — or import/drag local MP3 & FLAC files')
              : t('没有匹配的曲目', 'No matching tracks')}
          </span>
          {items.length === 0 && (
            <button
              type="button"
              className="btn-prominent"
              style={{ height: 36, padding: '0 18px', fontSize: 12.5, marginTop: 4 }}
              onClick={onImportLocalFiles}
            >
              <Music size={14} /> {t('导入本地 MP3 / FLAC 音乐', 'Import Local MP3 / FLAC')}
            </button>
          )}
        </div>
      ) : (
        <div style={{ flex: 1, minHeight: 0, overflow: 'auto', display: 'flex', flexDirection: 'column', gap: 8 }}>
          {filtered.map((item) => {
            const isPlayingThis = playingFilePath === item.filePath && isAudioPlaying
            const isLocal = item.sourceURL.startsWith('local://')
            const fmt = MEDIA_FORMAT_META[item.format]?.shortLabel || item.format.toUpperCase()
            const coverSrc =
              item.fileExists && window.tunedrop?.getLocalCoverURL
                ? window.tunedrop.getLocalCoverURL(item.filePath, item.thumbnailURL)
                : item.thumbnailURL

            return (
              <div
                key={item.id}
                className="glass-card"
                style={{
                  padding: '10px 14px',
                  display: 'flex',
                  alignItems: 'center',
                  gap: 14,
                }}
              >
                <div
                  onClick={() => {
                    if (!item.fileExists) {
                      if (!isLocal) onReloadURL(item.sourceURL)
                    } else if (playingFilePath === item.filePath) {
                      onTogglePlayPause()
                    } else {
                      onPlay(item)
                    }
                  }}
                  style={{
                    position: 'relative',
                    width: 48,
                    height: 48,
                    borderRadius: 9,
                    overflow: 'hidden',
                    cursor: item.fileExists || !isLocal ? 'pointer' : 'default',
                    background: 'var(--hover-tint)',
                    flexShrink: 0,
                  }}
                >
                  {coverSrc && (
                    <img
                      src={coverSrc}
                      alt=""
                      onError={(e) => {
                        e.currentTarget.style.display = 'none'
                      }}
                      style={{ width: '100%', height: '100%', objectFit: 'cover' }}
                    />
                  )}
                  <div
                    style={{
                      position: 'absolute',
                      inset: 0,
                      background: isPlayingThis ? 'rgba(0,0,0,0.45)' : 'rgba(0,0,0,0.2)',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      color: '#fff',
                    }}
                  >
                    {isPlayingThis ? (
                      <Pause size={16} fill="#fff" />
                    ) : item.fileExists ? (
                      <Play size={16} fill="#fff" style={{ marginLeft: 2 }} />
                    ) : (
                      <RotateCw size={15} />
                    )}
                  </div>
                </div>

                <div style={{ flex: 1, minWidth: 0 }}>
                  <div style={{ fontSize: 13.5, fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                    {item.title}
                  </div>
                  <div className="mono" style={{ fontSize: 11, color: 'var(--ink-secondary)', marginTop: 2 }}>
                    {[
                      fmt,
                      isLocal ? t('本地导入', 'Local') : null,
                      item.uploader && item.uploader !== '本地音乐' && item.uploader !== 'Local Music' ? item.uploader : null,
                      item.durationSeconds ? formatCompact(item.durationSeconds) : null,
                      formatFileSize(item.fileSizeBytes),
                      !item.fileExists ? t('文件已移动', 'Missing') : null,
                    ]
                      .filter(Boolean)
                      .join(' · ')}
                  </div>
                </div>

                <div style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
                  {item.fileExists && (
                    <button
                      type="button"
                      className="btn-clear"
                      style={{ width: 32, height: 32, padding: 0 }}
                      onClick={() => onReveal(item.filePath)}
                      title={t('打开所在文件夹', 'Show in Folder')}
                    >
                      <Folder size={14} />
                    </button>
                  )}
                  {!isLocal && (
                    <button
                      type="button"
                      className="btn-clear"
                      style={{ width: 32, height: 32, padding: 0 }}
                      onClick={() => onReloadURL(item.sourceURL)}
                      title={t('重新载入链接', 'Reload Source URL')}
                    >
                      <RotateCw size={13} />
                    </button>
                  )}
                  <button
                    type="button"
                    className="btn-clear"
                    style={{ width: 32, height: 32, padding: 0 }}
                    onClick={() => onDelete(item.id)}
                    title={t('删除记录', 'Remove')}
                  >
                    <Trash2 size={13} />
                  </button>
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
