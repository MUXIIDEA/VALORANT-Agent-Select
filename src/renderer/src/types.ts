export type PickMode = 'spin' | 'triple' | 'dice' | 'flip' | 'radar'
export type RoleId = 'duelist' | 'initiator' | 'controller' | 'sentinel'
export type AnimLevel = 'full' | 'reduced'

export interface Agent {
  id: string
  nameZh: string
  nameEn: string
  role: RoleId
  roleZh: string
  roleEn: string
  avatar: string
  splash: string
  accent: [string, string]
  releaseDate: string
  tags: string[]
  description: string
}

export interface PickRecord {
  /** 本轮第几局（从 1 开始） */
  round: number
  agentId: string
  mode: PickMode
  timestamp: number
}

export interface SessionState {
  mode: PickMode
  /** 本轮启用的特工（分母） */
  enabledIds: string[]
  /** 本轮已抽中（同一轮内不再出现） */
  usedIds: string[]
  history: PickRecord[]
  /** 翻卡模式专用：洗牌后的卡位顺序（下标 = 卡位，值 = agentId） */
  flipBoard: string[]
  /** 常选（收藏） */
  favorites: string[]
  /** 当前展示在右侧结果区的特工；重置本轮后清空 */
  lastPickId: string | null
}

export interface AppSettings {
  muted: boolean
  volume: number
  animLevel: AnimLevel
  alwaysOnTop: boolean
  globalHotkey: string | null
}

export interface PendingPick {
  seq: number
  mode: PickMode
  targetId: string
  /** 三连锁定专用：依次闪现的候选（最后一个即 targetId） */
  candidates: string[]
  /** 翻卡模式：由鼠标点选具体卡位触发 */
  source: 'space' | 'click'
}

export interface DesktopApi {
  getAppInfo(): Promise<{ version: string; platform: string; isPackaged: boolean }>
  getConfig(): Promise<{ alwaysOnTop: boolean; globalHotkey: string | null }>
  setAlwaysOnTop(value: boolean): Promise<boolean>
  toggleFullScreen(): Promise<boolean>
  isFullScreen(): Promise<boolean>
  minimize(): void
  toggleMaximize(): void
  close(): void
  setGlobalHotkey(accel: string | null): Promise<{ ok: boolean; error?: string }>
  onGlobalPick(handler: () => void): () => void
}
