import { describe, expect, it } from 'vitest'
import {
  boundariesCrossed,
  easeOutQuart,
  indexAtPointer,
  normalizeAngle,
  planSpin,
  sectorCenter,
  targetAngleForIndex
} from '../src/renderer/src/engine/wheelMath'

describe('wheelMath 转盘角度', () => {
  it('目标角度能让指定扇区停在指针下', () => {
    for (let n = 1; n <= 30; n++) {
      for (let i = 0; i < n; i++) {
        const rotation = targetAngleForIndex(i, n)
        expect(indexAtPointer(rotation, n)).toBe(i)
        // 指针在正上方：扇区中心角 + 旋转角 ≡ 0 (mod 360)
        expect(normalizeAngle(sectorCenter(i, n) + rotation)).toBeCloseTo(0, 6)
      }
    }
  })

  it('planSpin 从任意当前角度出发都能精确停在目标扇区', () => {
    for (let n = 1; n <= 30; n++) {
      for (let i = 0; i < n; i++) {
        for (const turns of [4, 5, 6]) {
          for (const current of [0, 17.3, 123.456, 359.9]) {
            const plan = planSpin(current, i, n, turns)
            expect(indexAtPointer(plan.to, n)).toBe(i)
            expect(plan.delta).toBeGreaterThanOrEqual(360 * turns)
            expect(plan.delta).toBeLessThan(360 * (turns + 1))
          }
        }
      }
    }
  })

  it('1000 次随机旋转：落点扇区 == 抽人结果（需求报告验收要点）', () => {
    for (let k = 0; k < 1000; k++) {
      const n = 1 + (k % 30)
      const target = Math.floor(Math.random() * n)
      const current = Math.random() * 360
      const turns = 4 + Math.floor(Math.random() * 3)
      const plan = planSpin(current, target, n, turns)
      expect(indexAtPointer(plan.to, n)).toBe(target)
      expect(indexAtPointer(normalizeAngle(plan.to), n)).toBe(target)
    }
  })

  it('缓动单调递增且首尾归一', () => {
    let prev = -1
    for (let t = 0; t <= 1.0001; t += 0.05) {
      const v = easeOutQuart(Math.min(1, t))
      expect(v).toBeGreaterThanOrEqual(prev)
      prev = v
    }
    expect(easeOutQuart(0)).toBe(0)
    expect(easeOutQuart(1)).toBe(1)
  })

  it('边界计数用于 tick 音效', () => {
    expect(boundariesCrossed(0, 0, 30)).toBe(0)
    expect(boundariesCrossed(0, 12, 30)).toBe(1)
    expect(boundariesCrossed(0, 360, 30)).toBe(30)
    expect(boundariesCrossed(1, 11, 30)).toBe(0)
    expect(boundariesCrossed(11, 13, 30)).toBe(1)
    expect(boundariesCrossed(11, 25, 30)).toBe(2)
  })
})
