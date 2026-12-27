import { app, BrowserWindow, globalShortcut, ipcMain, screen, shell } from 'electron'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
/**
 * 主进程只负责 OS 能力：窗口（置顶/全屏/记忆位置）、全局热键、配置文件读写。
 * 所有业务逻辑（轮次池、五种模式）都在渲染进程，便于以后复用到网页 / OBS 浏览器源。
 */

interface Bounds {
  x: number
  y: number
  width: number
  height: number
}

interface AppConfig {
  bounds?: Bounds
  maximized: boolean
  alwaysOnTop: boolean
  /** 全局热键（Accelerator）。null 表示不注册；不提供纯 Space，避免抢走游戏里的跳跃键 */
  globalHotkey: string | null
}

const DEFAULT_CONFIG: AppConfig = {
  maximized: false,
  alwaysOnTop: true,
  globalHotkey: null
}

const ALLOWED_HOTKEYS = new Set([
  'F8',
  'F9',
  'F10',
  'F11',
  'Alt+Space',
  'Ctrl+Alt+P',
  'Ctrl+Shift+P'
])

const MIN_WIDTH = 960
const MIN_HEIGHT = 600
const DEFAULT_WIDTH = 1180
const DEFAULT_HEIGHT = 690

/**
 * 启动自检：设置 VAP_SMOKE=1 时不显示窗口，界面加载完成后校验关键节点，
 * 把结果写入 VAP_SMOKE_LOG 指定的文件后退出（用于验证打包产物能否正常启动）。
 */
const SMOKE = process.env.VAP_SMOKE === '1'

let mainWindow: BrowserWindow | null = null
let config: AppConfig = { ...DEFAULT_CONFIG }
let saveTimer: NodeJS.Timeout | null = null

/* ------------------------------ 配置读写 ------------------------------ */

function configPath(): string {
  return join(app.getPath('userData'), 'config.json')
}

function loadConfig(): void {
  try {
    const file = configPath()
    if (!existsSync(file)) return
    const parsed = JSON.parse(readFileSync(file, 'utf-8')) as Partial<AppConfig>
    config = {
      maximized: Boolean(parsed.maximized),
      alwaysOnTop: parsed.alwaysOnTop !== false,
      globalHotkey:
        typeof parsed.globalHotkey === 'string' && ALLOWED_HOTKEYS.has(parsed.globalHotkey)
          ? parsed.globalHotkey
          : null,
      bounds: parsed.bounds
    }
  } catch (err) {
    // 配置损坏时自动回退到默认值，避免启动失败
    console.error('[config] 读取失败，使用默认配置', err)
    config = { ...DEFAULT_CONFIG }
  }
}

function saveConfig(): void {
  try {
    const dir = app.getPath('userData')
    mkdirSync(dir, { recursive: true })
    writeFileSync(configPath(), JSON.stringify(config, null, 2), 'utf-8')
  } catch (err) {
    console.error('[config] 写入失败', err)
  }
}

function scheduleSave(): void {
  if (saveTimer) clearTimeout(saveTimer)
  saveTimer = setTimeout(saveConfig, 400)
}

/** 记忆的窗口位置如果已经落在所有屏幕之外（例如拔了副屏），则丢弃 */
function normalizeBounds(bounds?: Bounds): Bounds | undefined {
  if (!bounds) return undefined
  const ok = screen.getAllDisplays().some((d) => {
    const a = d.workArea
    return (
      bounds.x >= a.x - 60 &&
      bounds.y >= a.y - 60 &&
      bounds.x + 120 <= a.x + a.width &&
      bounds.y + 80 <= a.y + a.height
    )
  })
  return ok ? bounds : undefined
}

/* ------------------------------ 全局热键 ------------------------------ */

function applyHotkey(accel: string | null): { ok: boolean; error?: string } {
  globalShortcut.unregisterAll()
  if (!accel) return { ok: true }
  if (!ALLOWED_HOTKEYS.has(accel)) return { ok: false, error: '不支持的按键组合' }
  const ok = globalShortcut.register(accel, () => {
    mainWindow?.webContents.send('hotkey:pick')
  })
  return ok ? { ok: true } : { ok: false, error: '注册失败，可能被其他程序占用' }
}

/* ------------------------------ 窗口 ------------------------------ */

function createWindow(): void {
  const bounds = normalizeBounds(config.bounds)

  mainWindow = new BrowserWindow({
    width: bounds?.width ?? DEFAULT_WIDTH,
    height: bounds?.height ?? DEFAULT_HEIGHT,
    x: bounds?.x,
    y: bounds?.y,
    minWidth: MIN_WIDTH,
    minHeight: MIN_HEIGHT,
    show: false,
    backgroundColor: '#0b1420',
    title: 'VALORANT 直播选人器',
    autoHideMenuBar: true,
    resizable: true,
    // 保留系统窗口按钮与可拖拽边框，但标题栏由前端自绘（深色主题）
    titleBarStyle: 'hidden',
    titleBarOverlay: {
      color: '#0c1521',
      symbolColor: '#c8d3e0',
      height: 44
    },
    webPreferences: {
      preload: join(__dirname, '../preload/index.js'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false
    }
  })

  if (config.maximized) mainWindow.maximize()
  // 'screen-saver' 层级：尽量压在全屏游戏之上
  mainWindow.setAlwaysOnTop(config.alwaysOnTop, 'screen-saver')

  mainWindow.once('ready-to-show', () => {
    if (!SMOKE) mainWindow?.show()
  })

  mainWindow.webContents.once('did-finish-load', () => {
    if (SMOKE && mainWindow) void runSmokeCheck(mainWindow)
  })

  const persistBounds = (): void => {
    if (!mainWindow || mainWindow.isDestroyed()) return
    if (mainWindow.isMaximized() || mainWindow.isFullScreen()) {
      config.maximized = mainWindow.isMaximized()
      scheduleSave()
      return
    }
    const b = mainWindow.getBounds()
    config.bounds = { x: b.x, y: b.y, width: b.width, height: b.height }
    config.maximized = false
    scheduleSave()
  }
  mainWindow.on('moved', persistBounds)
  mainWindow.on('resized', persistBounds)
  mainWindow.on('close', () => {
    persistBounds()
    if (saveTimer) {
      clearTimeout(saveTimer)
      saveTimer = null
    }
    saveConfig()
  })
  mainWindow.on('closed', () => {
    mainWindow = null
  })

  // 安全：禁止打开新窗口、禁止跳转到外部页面
  mainWindow.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith('https://')) void shell.openExternal(url)
    return { action: 'deny' }
  })
  mainWindow.webContents.on('will-navigate', (event) => event.preventDefault())

  const devUrl = process.env.ELECTRON_RENDERER_URL
  if (devUrl) {
    void mainWindow.loadURL(devUrl)
    mainWindow.webContents.on('before-input-event', (_e, input) => {
      if (input.type === 'keyDown' && input.key === 'F12') {
        mainWindow?.webContents.toggleDevTools()
      }
    })
  } else {
    void mainWindow.loadFile(join(__dirname, '../renderer/index.html'))
  }
}

/* ------------------------------ IPC ------------------------------ */

function registerIpc(): void {
  ipcMain.handle('app:info', () => ({
    version: app.getVersion(),
    platform: process.platform,
    isPackaged: app.isPackaged
  }))

  ipcMain.handle('config:get', () => ({ ...config }))

  ipcMain.handle('win:alwaysOnTop', (_e, value: boolean) => {
    config.alwaysOnTop = Boolean(value)
    mainWindow?.setAlwaysOnTop(config.alwaysOnTop, 'screen-saver')
    saveConfig()
    return config.alwaysOnTop
  })

  ipcMain.handle('win:fullscreen', () => {
    if (!mainWindow) return false
    const next = !mainWindow.isFullScreen()
    mainWindow.setFullScreen(next)
    return next
  })

  ipcMain.handle('win:isFullscreen', () => mainWindow?.isFullScreen() ?? false)

  ipcMain.on('win:minimize', () => mainWindow?.minimize())
  ipcMain.on('win:toggleMaximize', () => {
    if (!mainWindow) return
    if (mainWindow.isMaximized()) mainWindow.unmaximize()
    else mainWindow.maximize()
  })
  ipcMain.on('win:close', () => mainWindow?.close())

  ipcMain.handle('hotkey:set', (_e, accel: string | null) => {
    const result = applyHotkey(accel)
    if (result.ok) {
      config.globalHotkey = accel
      saveConfig()
    }
    return result
  })
}

/* ------------------------------ 启动自检 ------------------------------ */

async function runSmokeCheck(win: BrowserWindow): Promise<void> {
  const result: Record<string, unknown> = { ok: false }
  try {
    await new Promise((resolve) => setTimeout(resolve, 1500))
    const js = (code: string): Promise<unknown> => win.webContents.executeJavaScript(code)
    result.tabs = await js('document.querySelectorAll(".tab").length')
    result.wheelCanvas = await js('!!document.querySelector(".spin__canvas")')
    result.resultPanel = await js('!!document.querySelector(".result")')
    result.desktopApi = await js('typeof window.desktop === "object"')
    result.title = await js('document.title')
    result.ok = result.tabs === 5 && result.wheelCanvas === true && result.desktopApi === true
  } catch (err) {
    result.error = String(err)
  }
  const logPath = process.env.VAP_SMOKE_LOG
  if (logPath) {
    try {
      writeFileSync(logPath, JSON.stringify(result, null, 2), 'utf-8')
    } catch {
      /* 忽略写日志失败 */
    }
  }
  app.exit(result.ok ? 0 : 1)
}

/* ------------------------------ 生命周期 ------------------------------ */

const gotLock = app.requestSingleInstanceLock()
if (!gotLock) {
  app.quit()
} else {
  app.on('second-instance', () => {
    if (!mainWindow) return
    if (mainWindow.isMinimized()) mainWindow.restore()
    mainWindow.focus()
  })

  void app.whenReady().then(() => {
    loadConfig()
    registerIpc()
    applyHotkey(config.globalHotkey)
    createWindow()

    app.on('activate', () => {
      if (BrowserWindow.getAllWindows().length === 0) createWindow()
    })
  })
}

app.on('window-all-closed', () => {
  app.quit()
})

app.on('will-quit', () => {
  globalShortcut.unregisterAll()
})
