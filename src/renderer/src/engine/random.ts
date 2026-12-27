/**
 * 无偏随机：统一使用 crypto.getRandomValues + 拒绝采样，
 * 避免 Math.random() 的实现差异与取模偏差带来的「某位特工更容易被抽中」的争议。
 */

const UINT32_RANGE = 0x100000000

export function randomInt(maxExclusive: number): number {
  if (!Number.isInteger(maxExclusive) || maxExclusive <= 0) {
    throw new Error(`randomInt 需要正整数上限，收到 ${maxExclusive}`)
  }
  if (maxExclusive === 1) return 0
  // 拒绝采样：丢弃落在 [limit, 2^32) 的值，保证每个余数等概率
  const limit = UINT32_RANGE - (UINT32_RANGE % maxExclusive)
  const buf = new Uint32Array(1)
  let value = 0
  do {
    globalThis.crypto.getRandomValues(buf)
    value = buf[0]
  } while (value >= limit)
  return value % maxExclusive
}

export function pickOne<T>(list: readonly T[]): T {
  if (list.length === 0) throw new Error('pickOne 不能从空列表中抽取')
  return list[randomInt(list.length)]
}

/** Fisher-Yates 全量洗牌，返回新数组 */
export function shuffle<T>(list: readonly T[]): T[] {
  const arr = [...list]
  for (let i = arr.length - 1; i > 0; i--) {
    const j = randomInt(i + 1)
    ;[arr[i], arr[j]] = [arr[j], arr[i]]
  }
  return arr
}

/** 无放回抽取 k 个不同元素（k 大于长度时返回全部） */
export function sampleWithoutReplacement<T>(list: readonly T[], k: number): T[] {
  const arr = shuffle(list)
  return arr.slice(0, Math.max(0, Math.min(k, arr.length)))
}

/** [min, max] 闭区间随机整数 */
export function randomRange(min: number, max: number): number {
  return min + randomInt(max - min + 1)
}
