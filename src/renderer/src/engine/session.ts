/**
 * 轮次池状态机（纯函数）。
 * 五种模式共用这一份状态：任何模式抽中后都走 commitPick，
 * 因此跨模式切换也不会重复抽到同一特工。
 */
import type { PickMode, PickRecord, SessionState } from '../types'
import { randomInt, sampleWithoutReplacement, shuffle } from './random'

export function createSessionState(allIds: readonly string[], mode: PickMode = 'spin'): SessionState {
  const enabledIds = [...allIds]
  return {
    mode,
    enabledIds,
    usedIds: [],
    history: [],
    flipBoard: shuffle(enabledIds),
    favorites: [],
    lastPickId: null
  }
}

/** 本轮还能抽的特工（保持启用列表顺序 = 转盘扇区顺序） */
export function availableIds(state: SessionState): string[] {
  const used = new Set(state.usedIds)
  return state.enabledIds.filter((id) => !used.has(id))
}

export function remainingCount(state: SessionState): number {
  return state.enabledIds.length - state.usedIds.length
}

/** 右侧「第 XX 局」：已抽 6 个时显示第 06 局（与参考图 24/30 + 第 06 局一致） */
export function roundLabel(state: SessionState): number {
  return Math.max(1, state.usedIds.length)
}

export function isRoundComplete(state: SessionState): boolean {
  return state.enabledIds.length > 0 && remainingCount(state) <= 0
}

export function isAvailable(state: SessionState, agentId: string): boolean {
  return state.enabledIds.includes(agentId) && !state.usedIds.includes(agentId)
}

/** 抽中收尾：写历史、标记已用、更新展示特工 —— 所有模式唯一入口 */
export function commitPick(
  state: SessionState,
  agentId: string,
  mode: PickMode,
  timestamp: number = Date.now()
): SessionState {
  if (!state.enabledIds.includes(agentId)) {
    throw new Error(`特工 ${agentId} 不在本轮启用池中`)
  }
  if (state.usedIds.includes(agentId)) {
    throw new Error(`特工 ${agentId} 本轮已被抽中`)
  }
  const record: PickRecord = {
    round: state.usedIds.length + 1,
    agentId,
    mode,
    timestamp
  }
  return {
    ...state,
    usedIds: [...state.usedIds, agentId],
    history: [...state.history, record],
    lastPickId: agentId
  }
}

/** 重置本轮：清空已用与展示，重新洗牌卡阵；历史记录保留 */
export function resetRound(state: SessionState): SessionState {
  return {
    ...state,
    usedIds: [],
    flipBoard: shuffle(state.enabledIds),
    lastPickId: null
  }
}

export function clearHistory(state: SessionState): SessionState {
  return { ...state, history: [] }
}

/**
 * 卡阵与启用池对齐：保留仍在池中的旧卡位（未翻开的卡不乱跳），
 * 新启用的特工洗牌后追加到末尾，被禁用的直接移除。
 */
export function reconcileFlipBoard(
  board: readonly string[],
  enabledIds: readonly string[]
): string[] {
  const enabled = new Set(enabledIds)
  const kept = board.filter((id) => enabled.has(id))
  const keptSet = new Set(kept)
  const added = shuffle(enabledIds.filter((id) => !keptSet.has(id)))
  return [...kept, ...added]
}

/** 批量设置启用池；order 为全局特工顺序，保证转盘扇区顺序稳定 */
export function setEnabledIds(
  state: SessionState,
  nextEnabled: readonly string[],
  order: readonly string[]
): SessionState {
  const enabledSet = new Set(nextEnabled)
  const enabledIds = order.filter((id) => enabledSet.has(id))
  const usedIds = state.usedIds.filter((id) => enabledSet.has(id))
  return {
    ...state,
    enabledIds,
    usedIds,
    flipBoard: reconcileFlipBoard(state.flipBoard, enabledIds),
    lastPickId: state.lastPickId && enabledSet.has(state.lastPickId) ? state.lastPickId : null
  }
}

export function toggleFavorite(state: SessionState, agentId: string): SessionState {
  const exists = state.favorites.includes(agentId)
  return {
    ...state,
    favorites: exists
      ? state.favorites.filter((id) => id !== agentId)
      : [...state.favorites, agentId]
  }
}

export interface PickPlan {
  targetId: string
  candidates: string[]
}

/**
 * 抽人计划：先定结果，再演动画。
 * - 三连锁定：一次性无放回抽 3 个候选，最终结果是第 3 个；
 * - 其他模式：等概率抽 1 个。
 */
export function planPick(state: SessionState, mode: PickMode = state.mode): PickPlan {
  const available = availableIds(state)
  if (available.length === 0) {
    throw new Error('本轮已抽完，请重置本轮')
  }
  if (mode === 'triple') {
    const candidates = sampleWithoutReplacement(available, 3)
    return { targetId: candidates[candidates.length - 1], candidates }
  }
  const targetId = available[randomInt(available.length)]
  return { targetId, candidates: [targetId] }
}

/** 翻卡模式点选指定卡位时使用：校验该特工确实还在可用池中 */
export function planPickForAgent(
  state: SessionState,
  agentId: string,
  mode: PickMode = state.mode
): PickPlan {
  if (!isAvailable(state, agentId)) {
    throw new Error(`特工 ${agentId} 本轮不可抽取`)
  }
  return { targetId: agentId, candidates: [agentId] }
}
