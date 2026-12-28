import { contextBridge, ipcRenderer, webUtils } from 'electron'
import type {
  AppSettings,
  DownloadRequest,
  DownloadTaskItem,
  HistoryItem,
  TuneDropAPI,
} from '../shared/types'

const api: TuneDropAPI = {
  platform: process.platform,
  windowMinimize: () => ipcRenderer.invoke('window:minimize'),
  windowToggleMaximize: () => ipcRenderer.invoke('window:toggle-maximize'),
  windowClose: () => ipcRenderer.invoke('window:close'),
  getInitialState: () => ipcRenderer.invoke('app:get-initial-state'),
  refreshEnvironment: () => ipcRenderer.invoke('env:refresh'),
  updateYtDlp: () => ipcRenderer.invoke('env:update-ytdlp'),
  refreshProxy: () => ipcRenderer.invoke('proxy:refresh'),
  saveSettings: (settings: AppSettings) => ipcRenderer.invoke('settings:save', settings),
  chooseOutputFolder: (currentPath?: string) =>
    ipcRenderer.invoke('dialog:choose-folder', currentPath),
  importLocalAudioDialog: (mode?: 'files' | 'folder') =>
    ipcRenderer.invoke('library:import-dialog', mode || 'files'),
  importDroppedFiles: (paths: string[]) => ipcRenderer.invoke('library:import-paths', paths),
  getPathForDroppedFile: (file: File) => {
    try {
      return webUtils.getPathForFile(file)
    } catch {
      return ''
    }
  },
  readClipboardText: () => ipcRenderer.invoke('clipboard:read-text'),
  revealInFolder: (filePath: string) => ipcRenderer.invoke('shell:reveal', filePath),
  openExternal: (url: string) => ipcRenderer.invoke('shell:open-external', url),
  deleteHistoryItem: (id: string) => ipcRenderer.invoke('history:delete', id),
  clearHistory: () => ipcRenderer.invoke('history:clear'),
  parseURL: (url: string, allowPlaylist: boolean) =>
    ipcRenderer.invoke('media:parse', { url, allowPlaylist }),
  cancelParse: () => ipcRenderer.invoke('media:cancel-parse'),
  enqueueDownload: (request: DownloadRequest) =>
    ipcRenderer.invoke('download:enqueue', request),
  cancelTask: (taskId: string) => ipcRenderer.invoke('download:cancel', taskId),
  retryTask: (taskId: string) => ipcRenderer.invoke('download:retry', taskId),
  removeTask: (taskId: string) => ipcRenderer.invoke('download:remove', taskId),
  clearFinishedTasks: () => ipcRenderer.invoke('download:clear-finished'),
  getMediaFileURL: (filePath: string) =>
    `tunedrop-media://local?path=${encodeURIComponent(filePath)}`,
  getArtworkProxyURL: (url: string) =>
    `tunedrop-media://image?url=${encodeURIComponent(url)}`,
  getLocalCoverURL: (filePath: string, fallbackURL?: string) =>
    `tunedrop-media://cover?path=${encodeURIComponent(filePath)}${
      fallbackURL ? `&fallback=${encodeURIComponent(fallbackURL)}` : ''
    }`,
  getStreamProxyURL: (streamURL: string, referer?: string, userAgent?: string) =>
    `tunedrop-media://stream?url=${encodeURIComponent(streamURL)}${
      referer ? `&referer=${encodeURIComponent(referer)}` : ''
    }${userAgent ? `&ua=${encodeURIComponent(userAgent)}` : ''}`,
  searchSongs: (payload) => ipcRenderer.invoke('search:songs', payload),
  cancelSearch: () => ipcRenderer.invoke('search:cancel'),
  resolvePreviewStream: (url: string) => ipcRenderer.invoke('search:resolve-preview', url),
  fetchLyrics: (payload) => ipcRenderer.invoke('lyrics:fetch', payload),
  searchLyricsManually: (payload) => ipcRenderer.invoke('lyrics:manual-search', payload),
  onTasksUpdated: (cb: (tasks: DownloadTaskItem[]) => void) => {
    const listener = (_e: Electron.IpcRendererEvent, tasks: DownloadTaskItem[]) => cb(tasks)
    ipcRenderer.on('tasks:updated', listener)
    return () => ipcRenderer.removeListener('tasks:updated', listener)
  },
  onHistoryUpdated: (cb: (history: HistoryItem[]) => void) => {
    const listener = (_e: Electron.IpcRendererEvent, history: HistoryItem[]) => cb(history)
    ipcRenderer.on('history:updated', listener)
    return () => ipcRenderer.removeListener('history:updated', listener)
  },
  onWindowMaximizedChange: (cb: (maximized: boolean) => void) => {
    const listener = (_e: Electron.IpcRendererEvent, maximized: boolean) => cb(maximized)
    ipcRenderer.on('window:maximized-changed', listener)
    return () => ipcRenderer.removeListener('window:maximized-changed', listener)
  },
}

contextBridge.exposeInMainWorld('tunedrop', api)
