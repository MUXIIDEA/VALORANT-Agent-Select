import { describe, expect, it } from 'vitest'
import {
  pickOne,
  randomInt,
  randomRange,
  sampleWithoutReplacement,
  shuffle
} from '../src/renderer/src/engine/random'

describe('random 无偏随机', () => {
  it('randomInt 结果始终落在 [0, max)', () => {
    for (const max of [1, 2, 3, 7, 30, 1000]) {
      for (let i = 0; i < 200; i++) {
        const v = randomInt(max)
        expect(Number.isInteger(v)).toBe(true)
        expect(v).toBeGreaterThanOrEqual(0)
        expect(v).toBeLessThan(max)
      }
    }
    expect(randomInt(1)).toBe(0)
    expect(() => randomInt(0)).toThrow()
  })

  it('分布大致均匀（30 个桶，20000 次抽样）', () => {
    const buckets = new Array<number>(30).fill(0)
    const total = 20000
    for (let i = 0; i < total; i++) buckets[randomInt(30)] += 1
    const expected = total / 30
    for (const count of buckets) {
      // 允许 ±15% 的统计波动
      expect(Math.abs(count - expected) / expected).toBeLessThan(0.15)
    }
  })

  it('shuffle 是排列，不丢元素', () => {
    const source = Array.from({ length: 30 }, (_, i) => i)
    const result = shuffle(source)
    expect(result).toHaveLength(30)
    expect([...result].sort((a, b) => a - b)).toEqual(source)
    expect(source[0]).toBe(0) // 不修改原数组
  })

  it('sampleWithoutReplacement 无重复且数量正确', () => {
    const source = Array.from({ length: 30 }, (_, i) => i)
    const three = sampleWithoutReplacement(source, 3)
    expect(three).toHaveLength(3)
    expect(new Set(three).size).toBe(3)

    const all = sampleWithoutReplacement(source, 99)
    expect(all).toHaveLength(30)
    expect(sampleWithoutReplacement(source, 0)).toHaveLength(0)
  })

  it('pickOne / randomRange 边界', () => {
    expect(pickOne(['only'])).toBe('only')
    expect(() => pickOne([])).toThrow()
    for (let i = 0; i < 200; i++) {
      const v = randomRange(2600, 3200)
      expect(v).toBeGreaterThanOrEqual(2600)
      expect(v).toBeLessThanOrEqual(3200)
    }
  })
})
