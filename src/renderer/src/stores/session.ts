import { computed, ref, watch } from 'vue'
import { defineStore } from 'pinia'
import agentsData from '@/data/agents.json'
import type { Agent, PendingPick, PickMode, SessionState } from '@/types'
import {
  availableIds,
  clearHistory as clearHistoryOf,
  commitPick,
  createSessionState,
  isRoundComplete,
  planPick,
  planPickForAgent,
  reconcileFlipBoard,
  remainingCount,
  resetRound,
  roundLabel,
  setEnabledIds,
  toggleFavorite
} from '@/engine/session'
import { audio } from '@/engine/audio'

const STORAGE_KEY = 'vap.session.v1'
const VALID_MODES: PickMode[] = ['spin', 'triple', 'dice', 'flip', 'radar']

export type ModalKind = 'history' | 'pool' | 'help' | 'settings' | null
export interface ToastItem {
  id: number
  text: string
  kind: 'info' | 'warn' | 'good'
}

function sanitize(raw: Partial<SessionState> | null, order: string[]): SessionState {
  const base = createSessionState(order)
  if (!raw) return base

  const valid = new Set(order)
  const enabledSource = Array.isArray(raw.enabledIds) ? raw.enabledIds : order
  const enabledIds = order.filter((id) => enabledSource.includes(id))
  const enabledSet = new Set(enabledIds)

  const usedSource = Array.isArray(raw.usedIds) ? raw.usedIds : []
  const usedIds = [...new Set(usedSource.filter((id) => enabledSet.has(id)))]

  const history = Array.isArray(raw.history)
    ? raw.history
        .filter((r) => r && typeof r.agentId === 'string' && valid.has(r.agentId))
        .map((r) => ({
          round: Number(r.round) || 1,
          agentId: r.agentId,
          mode: VALID_MODES.includes(r.mode) ? r.mode : 'spin',
          timestamp: Number(r.timestamp) || Date.now()
        }))
    : []

  const board = Array.isArray(raw.flipBoard) ? raw.flipBoard.filter((id) => valid.has(id)) : []

  return {
    mode: VALID_MODES.includes(raw.mode as PickMode) ? (raw.mode as PickMode) : 'spin',
    enabledIds,
    usedIds,
    history,
    flipBoard: reconcileFlipBoard(board, enabledIds),
    favorites: Array.isArray(raw.favorites) ? raw.favorites.filter((id) => valid.has(id)) : [],
    lastPickId:
      typeof raw.lastPickId === 'string' && usedIds.includes(raw.lastPickId) ? raw.lastPickId : null
  }
}

function loadState(order: string[]): SessionState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (raw) return sanitize(JSON.parse(raw) as Partial<SessionState>, order)
  } catch (err) {
    console.warn('[session] 读取失败，使用初始状态', err)
  }
  return createSessionState(order)
}

export const useSessionStore = defineStore('session', () => {
  const agents = ref<Agent[]>(agentsData.agents as Agent[])
  const order = computed(() => agents.value.map((a) => a.id))
  const agentMap = computed(() => {
    const map: Record<string, Agent> = {}
    for (const a of agents.value) map[a.id] = a
    return map
  })

  const state = ref<SessionState>(loadState(order.value))
  const busy = ref(false)
  const pending = ref<PendingPick | null>(null)
  const modal = ref<ModalKind>(null)
  const toasts = ref<ToastItem[]>([])
  let seq = 0
  let toastSeq = 0

  /* ------------------------------ 派生数据 ------------------------------ */

  const mode = computed(() => state.value.mode)
  const available = computed(() => availableIds(state.value))
  const enabledCount = computed(() => state.value.enabledIds.length)
  const remaining = computed(() => remainingCount(state.value))
  const round = computed(() => roundLabel(state.value))
  const roundComplete = computed(() => isRoundComplete(state.value))
  const poolEmpty = computed(() => state.value.enabledIds.length === 0)
  /** 转盘扇区顺序：始终等于启用顺序（已用特工保留位置并置灰） */
  const wheelIds = computed(() => state.value.enabledIds)
  const usedSet = computed(() => new Set(state.value.usedIds))
  const currentAgent = computed(() =>
    state.value.lastPickId ? (agentMap.value[state.value.lastPickId] ?? null) : null
  )

  /* ------------------------------ 持久化 ------------------------------ */

  function persist(value: SessionState): void {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(value))
    } catch (err) {
      console.warn('[session] 写入失败', err)
    }
  }

  // 启动即落盘一次，保证配置文件存在（也便于外部读取与排查）
  persist(state.value)

  watch(state, persist, { deep: true })

  /* ------------------------------ 提示 ------------------------------ */

  function toast(text: string, kind: ToastItem['kind'] = 'info'): void {
    const id = ++toastSeq
    toasts.value.push({ id, text, kind })
    window.setTimeout(() => {
      toasts.value = toasts.value.filter((t) => t.id !== id)
    }, 2600)
  }

  function openModal(kind: ModalKind): void {
    if (busy.value) {
      toast('动画进行中，请稍候', 'warn')
      return
    }
    modal.value = kind
  }

  function closeModal(): void {
    modal.value = null
  }

  /* ------------------------------ 抽人主流程 ------------------------------ */

  /**
   * 触发一次抽人：先定结果（crypto 随机），再交给当前模式组件演动画。
   * 动画期间 busy = true，SPACE / 按钮 / 模式切换全部被屏蔽，避免重入。
   */
  function trigger(source: PendingPick['source'] = 'space', agentId?: string): void {
    if (busy.value) return
    if (modal.value) return
    if (poolEmpty.value) {
      toast('请先在「英雄池」中启用至少一位特工', 'warn')
      audio.deny()
      return
    }
    if (available.value.length === 0) {
      toast('本轮已抽完，请重置本轮', 'warn')
      audio.deny()
      return
    }
    let plan
    try {
      plan = agentId ? planPickForAgent(state.value, agentId) : planPick(state.value)
    } catch (err) {
      toast(err instanceof Error ? err.message : String(err), 'warn')
      audio.deny()
      return
    }
    busy.value = true
    pending.value = {
      seq: ++seq,
      mode: state.value.mode,
      targetId: plan.targetId,
      candidates: plan.candidates,
      source
    }
  }

  /** 动画结束：统一收尾（写历史、标记已用、刷新剩余与局数） */
  function finish(): void {
    const pick = pending.value
    if (!pick) return
    try {
      state.value = commitPick(state.value, pick.targetId, pick.mode)
      audio.win()
    } catch (err) {
      toast(err instanceof Error ? err.message : String(err), 'warn')
    } finally {
      busy.value = false
      pending.value = null
    }
  }

  /** 动画异常中止（不产生记录） */
  function abort(reason?: string): void {
    busy.value = false
    pending.value = null
    if (reason) toast(reason, 'warn')
  }

  /* ------------------------------ 轮次与英雄池 ------------------------------ */

  function reset(): void {
    if (busy.value) return
    state.value = resetRound(state.value)
    audio.click()
    toast('已重置本轮，历史记录保留', 'good')
  }

  function setMode(next: PickMode): void {
    if (busy.value) {
      toast('动画进行中，暂不能切换模式', 'warn')
      return
    }
    if (state.value.mode === next) return
    state.value = { ...state.value, mode: next }
    audio.click()
  }

  function setEnabled(ids: string[]): void {
    state.value = setEnabledIds(state.value, ids, order.value)
  }

  function toggleAgent(id: string): void {
    const enabled = state.value.enabledIds.includes(id)
    const next = enabled
      ? state.value.enabledIds.filter((x) => x !== id)
      : [...state.value.enabledIds, id]
    setEnabled(next)
  }

  function clearHistory(): void {
    state.value = clearHistoryOf(state.value)
    toast('选人记录已清空', 'good')
  }

  function favorite(id: string): void {
    state.value = toggleFavorite(state.value, id)
  }

  function getAgent(id: string): Agent | undefined {
    return agentMap.value[id]
  }

  return {
    agents,
    agentMap,
    order,
    state,
    busy,
    pending,
    modal,
    toasts,
    mode,
    available,
    enabledCount,
    remaining,
    round,
    roundComplete,
    poolEmpty,
    wheelIds,
    usedSet,
    currentAgent,
    toast,
    openModal,
    closeModal,
    trigger,
    finish,
    abort,
    reset,
    setMode,
    setEnabled,
    toggleAgent,
    clearHistory,
    favorite,
    getAgent
  }
})
