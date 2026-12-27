/**
 * 转盘角度数学（纯函数，无 DOM 依赖，单元测试直接覆盖）。
 *
 * 约定：
 * - 角度单位为「度」，0° = 正上方，顺时针为正；
 * - 指针固定在 0°（正上方），不随转盘旋转；
 * - 转盘上第 i 个扇区（i = 0..n-1）的中心角 = (i + 0.5) * (360 / n)；
 * - 转盘整体旋转角 rotation 之后，扇区中心角变为 center + rotation。
 *   因此当 (center + rotation) mod 360 === 0 时，该扇区正好停在指针下。
 */

export function sectorStep(n: number): number {
  if (n <= 0) throw new Error('扇区数必须大于 0')
  return 360 / n
}

export function sectorCenter(index: number, n: number): number {
  return (index + 0.5) * sectorStep(n)
}

export function normalizeAngle(deg: number): number {
  return ((deg % 360) + 360) % 360
}

/** 让第 index 个扇区停在指针下所需的「模 360」旋转角 */
export function targetAngleForIndex(index: number, n: number): number {
  return normalizeAngle(360 - sectorCenter(index, n))
}

/** 给定旋转角，指针下方是第几个扇区（与绘制使用同一套角度，结果必然一致） */
export function indexAtPointer(rotation: number, n: number): number {
  const angle = normalizeAngle(360 - normalizeAngle(rotation))
  const index = Math.floor(angle / sectorStep(n) + 1e-9)
  return Math.min(n - 1, Math.max(0, index))
}

export interface SpinPlan {
  from: number
  to: number
  delta: number
}

/**
 * 从当前旋转角出发，规划一次旋转：至少再转 turns 整圈，并精确停在目标扇区。
 * 动画只负责把 rotation 从 from 推到 to，落点由这里的数学保证。
 */
export function planSpin(
  currentRotation: number,
  targetIndex: number,
  n: number,
  turns: number
): SpinPlan {
  const from = normalizeAngle(currentRotation)
  const target = targetAngleForIndex(targetIndex, n)
  const delta = normalizeAngle(target - from) + 360 * Math.max(1, Math.floor(turns))
  return { from, to: from + delta, delta }
}

/** 两个旋转角之间跨过了多少条扇区分界线（用于触发 tick 音效） */
export function boundariesCrossed(from: number, to: number, n: number): number {
  const step = sectorStep(n)
  return Math.floor(to / step) - Math.floor(from / step)
}

export function easeOutQuart(t: number): number {
  const clamped = Math.min(1, Math.max(0, t))
  return 1 - Math.pow(1 - clamped, 4)
}

export function easeOutCubic(t: number): number {
  const clamped = Math.min(1, Math.max(0, t))
  return 1 - Math.pow(1 - clamped, 3)
}
