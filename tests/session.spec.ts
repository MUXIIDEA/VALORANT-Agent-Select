import { describe, expect, it } from 'vitest'
import {
  availableIds,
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
} from '../src/renderer/src/engine/session'
import type { PickMode } from '../src/renderer/src/types'

const ORDER = Array.from({ length: 30 }, (_, i) => `agent${i + 1}`)
const MODES: PickMode[] = ['spin', 'triple', 'dice', 'flip', 'radar']

describe('session 轮次池', () => {
  it('连续抽 30 次互不重复，抽完进入本轮完成状态', () => {
    let state = createSessionState(ORDER)
    const seen = new Set<string>()
    for (let i = 0; i < 30; i++) {
      const plan = planPick(state)
      expect(seen.has(plan.targetId)).toBe(false)
      seen.add(plan.targetId)
      state = commitPick(state, plan.targetId, 'spin')
      expect(remainingCount(state)).toBe(30 - (i + 1))
      expect(roundLabel(state)).toBe(i + 1)
    }
    expect(seen.size).toBe(30)
    expect(isRoundComplete(state)).toBe(true)
    expect(() => planPick(state)).toThrow()
  })

  it('跨模式切换不重复抽人（TC-14）', () => {
    let state = createSessionState(ORDER)
    const seen: string[] = []
    const sequence: PickMode[] = ['spin', 'spin', 'spin', 'radar', 'radar', 'flip', 'flip']
    for (const mode of sequence) {
      const plan = planPick(state, mode)
      state = commitPick(state, plan.targetId, mode)
      seen.push(plan.targetId)
    }
    expect(new Set(seen).size).toBe(seen.length)
    expect(remainingCount(state)).toBe(30 - seen.length)
    expect(state.history.map((r) => r.mode)).toEqual(sequence)
  })

  it('三连锁定：3 个候选互不相同，只有第 3 个计入已用与历史（TC-10）', () => {
    let state = createSessionState(ORDER)
    const plan = planPick(state, 'triple')
    expect(plan.candidates).toHaveLength(3)
    expect(new Set(plan.candidates).size).toBe(3)
    expect(plan.targetId).toBe(plan.candidates[2])

    state = commitPick(state, plan.targetId, 'triple')
    expect(state.usedIds).toEqual([plan.targetId])
    expect(state.history).toHaveLength(1)
    // 被淘汰的两位仍留在可用池
    const available = availableIds(state)
    expect(available).toContain(plan.candidates[0])
    expect(available).toContain(plan.candidates[1])
    expect(available).not.toContain(plan.targetId)
  })

  it('三连锁定：池内不足 3 人时取 min(3, N)', () => {
    let state = createSessionState(ORDER.slice(0, 2))
    const plan = planPick(state, 'triple')
    expect(plan.candidates).toHaveLength(2)
    expect(plan.targetId).toBe(plan.candidates[1])

    state = createSessionState(ORDER.slice(0, 1))
    const single = planPick(state, 'triple')
    expect(single.candidates).toHaveLength(1)
    expect(single.targetId).toBe(ORDER[0])
  })

  it('重复提交同一特工会被拒绝', () => {
    let state = createSessionState(ORDER)
    state = commitPick(state, 'agent1', 'spin')
    expect(() => commitPick(state, 'agent1', 'spin')).toThrow()
    expect(() => commitPick(state, 'not-enabled', 'spin')).toThrow()
  })

  it('重置本轮：清空已用、保留历史、重新洗牌（TC-04）', () => {
    let state = createSessionState(ORDER)
    for (let i = 0; i < 6; i++) {
      const plan = planPick(state)
      state = commitPick(state, plan.targetId, 'spin')
    }
    expect(state.usedIds).toHaveLength(6)
    const historyBefore = state.history.length

    state = resetRound(state)
    expect(state.usedIds).toHaveLength(0)
    expect(state.history).toHaveLength(historyBefore)
    expect(state.lastPickId).toBeNull()
    expect(remainingCount(state)).toBe(30)
    expect(roundLabel(state)).toBe(1)
    expect([...state.flipBoard].sort()).toEqual([...ORDER].sort())
  })

  it('启用池变更：顺序稳定、已用与卡阵同步对齐', () => {
    let state = createSessionState(ORDER)
    state = commitPick(state, 'agent3', 'spin')
    state = commitPick(state, 'agent5', 'spin')

    // 禁用已抽中的 agent3
    const next = setEnabledIds(
      state,
      ORDER.filter((id) => id !== 'agent3'),
      ORDER
    )
    expect(next.enabledIds).not.toContain('agent3')
    expect(next.usedIds).toEqual(['agent5'])
    expect(next.flipBoard).not.toContain('agent3')
    expect(remainingCount(next)).toBe(next.enabledIds.length - 1)
    // 顺序仍然遵循全局顺序
    expect(next.enabledIds).toEqual(ORDER.filter((id) => id !== 'agent3'))

    // 重新启用后回到池中
    const back = setEnabledIds(next, ORDER, ORDER)
    expect(back.enabledIds).toEqual(ORDER)
    expect(back.usedIds).toEqual(['agent5'])
    expect([...back.flipBoard].sort()).toEqual([...ORDER].sort())
  })

  it('卡阵对齐：未翻开的卡保持原位，新启用的追加到末尾', () => {
    const board = ['a', 'b', 'c', 'd']
    const next = reconcileFlipBoard(board, ['b', 'd', 'e', 'f'])
    expect(next.slice(0, 2)).toEqual(['b', 'd'])
    expect(next.slice(2).sort()).toEqual(['e', 'f'])
    expect(new Set(next).size).toBe(4)
  })

  it('翻卡点选：只允许点选仍在可用池中的特工', () => {
    let state = createSessionState(ORDER)
    const plan = planPickForAgent(state, 'agent7', 'flip')
    expect(plan.targetId).toBe('agent7')
    state = commitPick(state, 'agent7', 'flip')
    expect(() => planPickForAgent(state, 'agent7', 'flip')).toThrow()
  })

  it('常选收藏可切换', () => {
    let state = createSessionState(ORDER)
    state = toggleFavorite(state, 'agent2')
    expect(state.favorites).toEqual(['agent2'])
    state = toggleFavorite(state, 'agent2')
    expect(state.favorites).toEqual([])
  })

  it('五种模式抽人结果都落在可用池内', () => {
    for (const mode of MODES) {
      let state = createSessionState(ORDER)
      state = commitPick(state, 'agent1', 'spin')
      const plan = planPick(state, mode)
      expect(availableIds(state)).toContain(plan.targetId)
      expect(plan.targetId).not.toBe('agent1')
    }
  })
})
