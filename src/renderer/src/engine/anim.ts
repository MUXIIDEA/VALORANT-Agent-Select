export function wait(ms: number): Promise<void> {
  return new Promise((resolve) => window.setTimeout(resolve, ms))
}

export function nextFrame(): Promise<void> {
  return new Promise((resolve) => requestAnimationFrame(() => resolve()))
}

/** 在 duration 毫秒内逐帧回调 progress(0..1)，返回可等待的 Promise */
export function animate(
  duration: number,
  onProgress: (t: number, elapsed: number) => void
): Promise<void> {
  return new Promise((resolve) => {
    const start = performance.now()
    const step = (now: number): void => {
      const elapsed = now - start
      const t = duration <= 0 ? 1 : Math.min(1, elapsed / duration)
      onProgress(t, elapsed)
      if (t < 1) requestAnimationFrame(step)
      else resolve()
    }
    requestAnimationFrame(step)
  })
}
