import { contextBridge, ipcRenderer } from 'electron'

/**
 * 只向渲染进程暴露白名单能力（contextIsolation: true / nodeIntegration: false）。
 * 渲染进程拿不到 Node API，所有 OS 能力都必须走这里。
 */
const api = {
  getAppInfo: () => ipcRenderer.invoke('app:info') as Promise<{
    version: string
    platform: string
    isPackaged: boolean
  }>,
  getConfig: () =>
    ipcRenderer.invoke('config:get') as Promise<{
      alwaysOnTop: boolean
      globalHotkey: string | null
    }>,
  setAlwaysOnTop: (value: boolean) => ipcRenderer.invoke('win:alwaysOnTop', value) as Promise<boolean>,
  toggleFullScreen: () => ipcRenderer.invoke('win:fullscreen') as Promise<boolean>,
  isFullScreen: () => ipcRenderer.invoke('win:isFullscreen') as Promise<boolean>,
  minimize: () => ipcRenderer.send('win:minimize'),
  toggleMaximize: () => ipcRenderer.send('win:toggleMaximize'),
  close: () => ipcRenderer.send('win:close'),
  setGlobalHotkey: (accel: string | null) =>
    ipcRenderer.invoke('hotkey:set', accel) as Promise<{ ok: boolean; error?: string }>,
  /** 全局热键触发时由主进程推送，渲染进程据此执行一次抽人 */
  onGlobalPick: (handler: () => void) => {
    const listener = (): void => handler()
    ipcRenderer.on('hotkey:pick', listener)
    return () => ipcRenderer.removeListener('hotkey:pick', listener)
  }
}

contextBridge.exposeInMainWorld('desktop', api)

export type DesktopApi = typeof api
