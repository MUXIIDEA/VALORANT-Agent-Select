/**
 * 音效：全部用 WebAudio 现场合成，不依赖任何音频文件（离线可用、包体不增加）。
 * 浏览器策略要求首次用户手势后才能发声，因此 AudioContext 懒创建。
 */

type Ctor = typeof AudioContext

class AudioEngine {
  private ctx: AudioContext | null = null
  private master: GainNode | null = null
  private noiseBuffer: AudioBuffer | null = null
  private volume = 0.7
  private muted = false
  private lastTickAt = 0

  private ensure(): AudioContext | null {
    if (this.muted) return null
    if (!this.ctx) {
      const w = window as unknown as { AudioContext?: Ctor; webkitAudioContext?: Ctor }
      const Ctx = w.AudioContext ?? w.webkitAudioContext
      if (!Ctx) return null
      try {
        this.ctx = new Ctx()
      } catch {
        return null
      }
      this.master = this.ctx.createGain()
      this.master.connect(this.ctx.destination)
      this.applyGain()
    }
    if (this.ctx.state === 'suspended') void this.ctx.resume()
    return this.ctx
  }

  private applyGain(): void {
    if (this.master && this.ctx) {
      this.master.gain.setValueAtTime(this.muted ? 0 : this.volume, this.ctx.currentTime)
    }
  }

  setVolume(volume: number): void {
    this.volume = Math.min(1, Math.max(0, volume))
    this.applyGain()
  }

  setMuted(muted: boolean): void {
    this.muted = muted
    this.applyGain()
  }

  private tone(
    freq: number,
    duration: number,
    options: { type?: OscillatorType; gain?: number; delay?: number; slideTo?: number } = {}
  ): void {
    const ctx = this.ensure()
    if (!ctx || !this.master) return
    const { type = 'sine', gain = 0.2, delay = 0, slideTo } = options
    const start = ctx.currentTime + delay
    const osc = ctx.createOscillator()
    const amp = ctx.createGain()
    osc.type = type
    osc.frequency.setValueAtTime(freq, start)
    if (slideTo) osc.frequency.exponentialRampToValueAtTime(slideTo, start + duration)
    amp.gain.setValueAtTime(0.0001, start)
    amp.gain.exponentialRampToValueAtTime(gain, start + 0.008)
    amp.gain.exponentialRampToValueAtTime(0.0001, start + duration)
    osc.connect(amp).connect(this.master)
    osc.start(start)
    osc.stop(start + duration + 0.02)
  }

  private noise(
    duration: number,
    options: { freq?: number; q?: number; gain?: number; delay?: number; type?: BiquadFilterType } = {}
  ): void {
    const ctx = this.ensure()
    if (!ctx || !this.master) return
    const { freq = 2000, q = 1.2, gain = 0.2, delay = 0, type = 'bandpass' } = options
    if (!this.noiseBuffer) {
      const length = Math.floor(ctx.sampleRate * 0.4)
      const buffer = ctx.createBuffer(1, length, ctx.sampleRate)
      const data = buffer.getChannelData(0)
      for (let i = 0; i < length; i++) data[i] = Math.random() * 2 - 1
      this.noiseBuffer = buffer
    }
    const start = ctx.currentTime + delay
    const src = ctx.createBufferSource()
    src.buffer = this.noiseBuffer
    const filter = ctx.createBiquadFilter()
    filter.type = type
    filter.frequency.setValueAtTime(freq, start)
    filter.Q.setValueAtTime(q, start)
    const amp = ctx.createGain()
    amp.gain.setValueAtTime(0.0001, start)
    amp.gain.exponentialRampToValueAtTime(gain, start + 0.005)
    amp.gain.exponentialRampToValueAtTime(0.0001, start + duration)
    src.connect(filter).connect(amp).connect(this.master)
    src.start(start)
    src.stop(start + duration + 0.02)
  }

  /** 转盘跨过一个扇区：短促咔哒 */
  tick(): void {
    const now = performance.now()
    if (now - this.lastTickAt < 22) return // 高速时避免糊成一片
    this.lastTickAt = now
    this.noise(0.035, { freq: 2600, q: 3, gain: 0.22 })
  }

  spinStart(): void {
    this.noise(0.18, { freq: 500, q: 0.8, gain: 0.14, type: 'lowpass' })
    this.tone(220, 0.16, { type: 'triangle', gain: 0.1, slideTo: 520 })
  }

  /** 三连锁定：逐级升高的提示音 */
  flash(step: number): void {
    const base = 440 * Math.pow(1.26, step)
    this.tone(base, 0.16, { type: 'square', gain: 0.12 })
    this.tone(base * 1.5, 0.14, { type: 'sine', gain: 0.1, delay: 0.03 })
  }

  /** 淘汰划掉 */
  eliminate(): void {
    this.noise(0.12, { freq: 900, q: 1, gain: 0.16 })
    this.tone(300, 0.14, { type: 'sawtooth', gain: 0.08, slideTo: 140 })
  }

  /** 锁定 */
  lock(): void {
    this.tone(660, 0.1, { type: 'square', gain: 0.14 })
    this.tone(990, 0.22, { type: 'square', gain: 0.14, delay: 0.09 })
    this.noise(0.08, { freq: 3200, q: 2, gain: 0.16, delay: 0.09 })
  }

  /** 结果揭晓 */
  win(): void {
    const notes = [523.25, 659.25, 783.99, 1046.5]
    notes.forEach((f, i) => {
      this.tone(f, 0.34, { type: 'triangle', gain: 0.16, delay: i * 0.06 })
    })
    this.noise(0.25, { freq: 5200, q: 0.8, gain: 0.07, delay: 0.02, type: 'highpass' })
  }

  /** 骰子翻滚 */
  diceRattle(): void {
    for (let i = 0; i < 4; i++) {
      this.noise(0.04, { freq: 1500 + Math.random() * 1500, q: 2.5, gain: 0.14, delay: i * 0.05 })
    }
  }

  /** 翻卡 */
  flip(): void {
    this.noise(0.16, { freq: 1200, q: 0.7, gain: 0.14, type: 'bandpass' })
    this.tone(330, 0.12, { type: 'sine', gain: 0.08, slideTo: 620 })
  }

  /** 雷达扫描点 */
  blip(freq = 880): void {
    this.tone(freq, 0.07, { type: 'sine', gain: 0.1 })
  }

  /** 不可操作提示 */
  deny(): void {
    this.tone(180, 0.14, { type: 'sawtooth', gain: 0.12 })
    this.tone(140, 0.18, { type: 'sawtooth', gain: 0.12, delay: 0.1 })
  }

  click(): void {
    this.tone(720, 0.05, { type: 'square', gain: 0.06 })
  }
}

export const audio = new AudioEngine()
