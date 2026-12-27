import { computed, reactive, watch } from 'vue'
import { defineStore } from 'pinia'
import type { AppSettings } from '@/types'
import { audio } from '@/engine/audio'

const STORAGE_KEY = 'vap.settings.v1'

const DEFAULTS: AppSettings = {
  muted: false,
  volume: 0.7,
  animLevel: 'full',
  alwaysOnTop: true,
  globalHotkey: null
}

function load(): AppSettings {
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (raw) {
      const parsed = JSON.parse(raw) as Partial<AppSettings>
      return { ...DEFAULTS, ...parsed }
    }
  } catch (err) {
    console.warn('[settings] 读取失败，使用默认值', err)
  }
  return { ...DEFAULTS }
}

export const useSettingsStore = defineStore('settings', () => {
  const settings = reactive<AppSettings>(load())

  audio.setVolume(settings.volume)
  audio.setMuted(settings.muted)

  watch(
    settings,
    (value) => {
      try {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(value))
      } catch (err) {
        console.warn('[settings] 写入失败', err)
      }
      audio.setVolume(value.volume)
      audio.setMuted(value.muted)
    },
    { deep: true }
  )

  /** 动效强度：减弱模式下所有动画时长减半 */
  const animScale = computed(() => (settings.animLevel === 'reduced' ? 0.5 : 1))

  /** 启动时与主进程配置对齐（置顶状态、全局热键以主进程为准） */
  async function syncDesktop(): Promise<void> {
    const desktop = window.desktop
    if (!desktop) return
    try {
      const cfg = await desktop.getConfig()
      settings.alwaysOnTop = cfg.alwaysOnTop
      settings.globalHotkey = cfg.globalHotkey
    } catch (err) {
      console.warn('[settings] 读取主进程配置失败', err)
    }
  }

  async function setAlwaysOnTop(value: boolean): Promise<void> {
    settings.alwaysOnTop = value
    try {
      await window.desktop?.setAlwaysOnTop(value)
    } catch (err) {
      console.warn('[settings] 设置置顶失败', err)
    }
  }

  /** 返回 null 表示成功，否则返回错误信息 */
  async function setGlobalHotkey(accel: string | null): Promise<string | null> {
    const desktop = window.desktop
    if (!desktop) return '当前环境不支持全局热键'
    const result = await desktop.setGlobalHotkey(accel)
    if (!result.ok) return result.error ?? '注册失败'
    settings.globalHotkey = accel
    return null
  }

  async function toggleFullScreen(): Promise<void> {
    await window.desktop?.toggleFullScreen()
  }

  return { settings, animScale, syncDesktop, setAlwaysOnTop, setGlobalHotkey, toggleFullScreen }
})
