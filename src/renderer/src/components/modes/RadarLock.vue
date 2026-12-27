<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'
import { audio } from '@/engine/audio'
import { animate, wait } from '@/engine/anim'
import { sampleWithoutReplacement, shuffle } from '@/engine/random'
import { easeOutCubic } from '@/engine/wheelMath'
import type { PendingPick } from '@/types'

const session = useSessionStore()
const settings = useSettingsStore()

const wrap = ref<HTMLDivElement | null>(null)
const canvas = ref<HTMLCanvasElement | null>(null)
const size = ref(0)
const running = ref(false)
const lockedId = ref<string | null>(null)

const images = new Map<string, HTMLImageElement>()
let observer: ResizeObserver | null = null
let disposed = false

/* 动画参数（单位：相对雷达半径 R 的比例） */
let sweepDeg = 0
let lockCx = 0
let lockCy = 0
let lockR = 0
let dimAlpha = 1
let phase = 0
let targetId: string | null = null
let candidateSet = new Set<string>()

const RAD = Math.PI / 180

const pointIds = computed(() => {
  const ids = [...session.available]
  const locked = lockedId.value
  if (locked && !ids.includes(locked)) ids.push(locked)
  return ids
})

/* ------------------------------ 布局 ------------------------------ */

function hashId(id: string): number {
  let h = 2166136261
  for (let i = 0; i < id.length; i++) {
    h ^= id.charCodeAt(i)
    h = Math.imul(h, 16777619)
  }
  return h >>> 0
}

/** 点的位置由 agentId 哈希决定（同轮内不乱跳），再做最小间距松弛避免头像重叠 */
function layoutPoints(ids: string[]): Map<string, { x: number; y: number }> {
  const pts = ids.map((id) => {
    const h = hashId(id)
    const ang = (h % 360) * RAD
    const rad = 0.2 + 0.66 * (((h >>> 9) % 1000) / 1000)
    return { id, x: Math.cos(ang) * rad, y: Math.sin(ang) * rad }
  })
  const minDist = ids.length > 18 ? 0.2 : 0.25
  for (let iter = 0; iter < 60; iter++) {
    for (let i = 0; i < pts.length; i++) {
      for (let j = i + 1; j < pts.length; j++) {
        const dx = pts[j].x - pts[i].x
        const dy = pts[j].y - pts[i].y
        const d = Math.hypot(dx, dy) || 0.0001
        if (d < minDist) {
          const push = (minDist - d) / 2
          const ux = dx / d
          const uy = dy / d
          pts[i].x -= ux * push
          pts[i].y -= uy * push
          pts[j].x += ux * push
          pts[j].y += uy * push
        }
      }
    }
    for (const p of pts) {
      const r = Math.hypot(p.x, p.y) || 0.0001
      const clamped = Math.min(0.86, Math.max(0.22, r))
      p.x = (p.x / r) * clamped
      p.y = (p.y / r) * clamped
    }
  }
  const map = new Map<string, { x: number; y: number }>()
  for (const p of pts) map.set(p.id, { x: p.x, y: p.y })
  return map
}

/* ------------------------------ 绘制 ------------------------------ */

function drawPoint(
  ctx: CanvasRenderingContext2D,
  id: string,
  x: number,
  y: number,
  r: number,
  alpha: number,
  isCandidate: boolean,
  isTarget: boolean
): void {
  ctx.save()
  ctx.globalAlpha = alpha
  ctx.save()
  ctx.beginPath()
  ctx.arc(x, y, r, 0, Math.PI * 2)
  ctx.clip()
  ctx.fillStyle = '#0d1622'
  ctx.fillRect(x - r, y - r, r * 2, r * 2)
  const img = images.get(id)
  if (img && img.complete && img.naturalWidth > 0) {
    ctx.drawImage(img, x - r, y - r, r * 2, r * 2)
  }
  ctx.restore()

  ctx.beginPath()
  ctx.arc(x, y, r, 0, Math.PI * 2)
  ctx.strokeStyle = isTarget ? '#ff4655' : isCandidate ? '#22e3cd' : 'rgba(255,255,255,0.4)'
  ctx.lineWidth = isTarget ? 3 : isCandidate ? 2.2 : 1.2
  ctx.stroke()
  ctx.restore()

  if (isTarget) {
    const s = r * 1.75
    const len = s * 0.42
    ctx.strokeStyle = '#ff4655'
    ctx.lineWidth = 2.5
    for (const [sx, sy] of [
      [-1, -1],
      [1, -1],
      [1, 1],
      [-1, 1]
    ]) {
      ctx.beginPath()
      ctx.moveTo(x + sx * s, y + sy * (s - len))
      ctx.lineTo(x + sx * s, y + sy * s)
      ctx.lineTo(x + sx * (s - len), y + sy * s)
      ctx.stroke()
    }
  }
}

function drawSweep(ctx: CanvasRenderingContext2D, R: number, deg: number): void {
  const a = (deg - 90) * RAD
  const slices = 26
  for (let i = 0; i < slices; i++) {
    const a0 = a - (i + 1) * 0.05
    const a1 = a - i * 0.05
    ctx.beginPath()
    ctx.moveTo(0, 0)
    ctx.arc(0, 0, R * 0.96, a0, a1)
    ctx.closePath()
    ctx.fillStyle = `rgba(34, 227, 205, ${0.2 * (1 - i / slices)})`
    ctx.fill()
  }
  ctx.beginPath()
  ctx.moveTo(0, 0)
  ctx.lineTo(Math.cos(a) * R * 0.96, Math.sin(a) * R * 0.96)
  ctx.strokeStyle = 'rgba(34, 227, 205, 0.95)'
  ctx.lineWidth = 2
  ctx.stroke()
}

function draw(): void {
  const el = canvas.value
  if (!el || size.value <= 0) return
  const dpr = Math.min(window.devicePixelRatio || 1, 2)
  const px = Math.round(size.value * dpr)
  if (el.width !== px || el.height !== px) {
    el.width = px
    el.height = px
  }
  const ctx = el.getContext('2d')
  if (!ctx) return
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
  ctx.clearRect(0, 0, size.value, size.value)

  const c = size.value / 2
  const R = c * 0.94
  const ids = pointIds.value
  const map = layoutPoints(ids)
  const pr = R * 0.068

  ctx.save()
  ctx.translate(c, c)

  // 底盘
  const grad = ctx.createRadialGradient(0, 0, R * 0.05, 0, 0, R)
  grad.addColorStop(0, 'rgba(22, 42, 60, 0.95)')
  grad.addColorStop(1, 'rgba(8, 15, 24, 0.97)')
  ctx.beginPath()
  ctx.arc(0, 0, R, 0, Math.PI * 2)
  ctx.fillStyle = grad
  ctx.fill()
  ctx.strokeStyle = 'rgba(34, 227, 205, 0.6)'
  ctx.lineWidth = Math.max(1.5, R * 0.008)
  ctx.stroke()

  // 同心圆与十字线
  for (const f of [0.25, 0.5, 0.75]) {
    ctx.beginPath()
    ctx.arc(0, 0, R * f, 0, Math.PI * 2)
    ctx.strokeStyle = 'rgba(34, 227, 205, 0.16)'
    ctx.lineWidth = 1
    ctx.stroke()
  }
  ctx.beginPath()
  ctx.moveTo(-R, 0)
  ctx.lineTo(R, 0)
  ctx.moveTo(0, -R)
  ctx.lineTo(0, R)
  ctx.strokeStyle = 'rgba(34, 227, 205, 0.18)'
  ctx.stroke()

  // 外圈刻度
  for (let i = 0; i < 72; i++) {
    const a = (i / 72) * Math.PI * 2
    const major = i % 6 === 0
    const r1 = R * (major ? 0.925 : 0.955)
    const r2 = R * 0.98
    ctx.beginPath()
    ctx.moveTo(Math.cos(a) * r1, Math.sin(a) * r1)
    ctx.lineTo(Math.cos(a) * r2, Math.sin(a) * r2)
    ctx.strokeStyle = major ? 'rgba(34, 227, 205, 0.75)' : 'rgba(255, 255, 255, 0.16)'
    ctx.lineWidth = major ? 1.6 : 1
    ctx.stroke()
  }

  // 头像点
  for (const id of ids) {
    const p = map.get(id)
    if (!p) continue
    const isTarget = id === targetId || id === lockedId.value
    const isCandidate = candidateSet.has(id)
    drawPoint(ctx, id, p.x * R, p.y * R, pr, isTarget || isCandidate ? 1 : dimAlpha, isCandidate, isTarget)
  }

  // 锁定圈
  if (lockR > 0) {
    ctx.beginPath()
    ctx.arc(lockCx * R, lockCy * R, lockR * R, 0, Math.PI * 2)
    ctx.strokeStyle = phase >= 3 ? 'rgba(255, 70, 85, 0.95)' : 'rgba(34, 227, 205, 0.9)'
    ctx.lineWidth = 2
    if (phase < 3) ctx.setLineDash([7, 6])
    ctx.stroke()
    ctx.setLineDash([])
  }

  if (running.value) drawSweep(ctx, R, sweepDeg)

  // LOCKED 标签与名字
  const locked = lockedId.value
  if (locked && map.has(locked)) {
    const p = map.get(locked)!
    const x = p.x * R
    const y = p.y * R
    const fontSize = Math.max(11, R * 0.05)
    ctx.font = `700 ${fontSize}px Rajdhani, sans-serif`
    const label = 'LOCKED'
    const w = ctx.measureText(label).width + 16
    const h = fontSize + 8
    ctx.fillStyle = '#ff4655'
    ctx.fillRect(x - w / 2, y - pr * 2.3 - h, w, h)
    ctx.fillStyle = '#fff'
    ctx.textAlign = 'center'
    ctx.textBaseline = 'middle'
    ctx.fillText(label, x, y - pr * 2.3 - h / 2)

    const name = session.agentMap[locked]?.nameZh
    if (name) {
      ctx.font = `700 ${Math.max(12, R * 0.058)}px "Noto Sans SC", "Microsoft YaHei UI", sans-serif`
      ctx.fillStyle = '#fff'
      ctx.fillText(name, x, y + pr * 2.15)
    }
  }

  ctx.restore()
}

/* ------------------------------ 动画 ------------------------------ */

/**
 * 雷达锁定：三段式收窄。
 * 0~50%：广域扫描，所有点头像微亮；
 * 50~83%：锁定圈收窄到 3~5 个候选点，其余变暗；
 * 83~100%：收束到目标点，红框 + LOCKED。
 */
async function run(pick: PendingPick): Promise<void> {
  const ids = [...session.available]
  const map = layoutPoints(ids)
  const target = map.get(pick.targetId)
  if (!target) {
    session.abort('目标特工不在雷达盘上')
    return
  }

  lockedId.value = null
  targetId = pick.targetId
  running.value = true
  dimAlpha = 1
  phase = 1
  lockCx = 0
  lockCy = 0
  lockR = 0.92

  if (ids.length === 1) {
    // 只有一个候选：直接锁定
    candidateSet = new Set([pick.targetId])
    lockCx = target.x
    lockCy = target.y
    lockR = 0.12
    phase = 3
    draw()
    await wait(420 * settings.animScale)
    if (disposed) return
    running.value = false
    lockedId.value = pick.targetId
    draw()
    audio.lock()
    await wait(350 * settings.animScale)
    if (!disposed) session.finish()
    return
  }

  const others = ids.filter((id) => id !== pick.targetId)
  const extra = sampleWithoutReplacement(others, Math.min(4, others.length))
  candidateSet = new Set(shuffle([pick.targetId, ...extra]))

  const candPts = [...candidateSet].map((id) => map.get(id)!).filter(Boolean)
  const centroid = {
    x: candPts.reduce((s, p) => s + p.x, 0) / candPts.length,
    y: candPts.reduce((s, p) => s + p.y, 0) / candPts.length
  }
  const coverR =
    Math.max(...candPts.map((p) => Math.hypot(p.x - centroid.x, p.y - centroid.y))) + 0.11

  const duration = 3000 * settings.animScale
  let lastBlip = -1000
  let lastPhase = 1
  audio.spinStart()

  await animate(duration, (t, elapsed) => {
    sweepDeg = (elapsed / 1000) * 300
    if (t < 0.5) {
      phase = 1
      dimAlpha = 1
      lockCx = 0
      lockCy = 0
      lockR = 0.92
    } else if (t < 0.83) {
      phase = 2
      const k = easeOutCubic((t - 0.5) / 0.33)
      lockCx = centroid.x * k
      lockCy = centroid.y * k
      lockR = 0.92 + (coverR - 0.92) * k
      dimAlpha = 1 - 0.72 * k
    } else {
      phase = 3
      const k = easeOutCubic((t - 0.83) / 0.17)
      lockCx = centroid.x + (target.x - centroid.x) * k
      lockCy = centroid.y + (target.y - centroid.y) * k
      lockR = coverR + (0.12 - coverR) * k
      dimAlpha = 0.28
    }
    if (phase !== lastPhase) {
      lastPhase = phase
      audio.blip(phase === 2 ? 660 : 990)
    }
    if (phase === 1 && elapsed - lastBlip > 210) {
      lastBlip = elapsed
      audio.blip(520 + Math.random() * 140)
    }
    draw()
  })

  if (disposed) return
  running.value = false
  lockedId.value = pick.targetId
  candidateSet = new Set([pick.targetId])
  lockCx = target.x
  lockCy = target.y
  lockR = 0.12
  phase = 3
  dimAlpha = 0.28
  draw()
  audio.lock()
  await wait(350 * settings.animScale)
  if (!disposed) session.finish()
}

/* ------------------------------ 生命周期 ------------------------------ */

watch(
  () => session.pending,
  (pick) => {
    if (pick && pick.mode === 'radar') void run(pick)
  }
)

watch(
  () => [session.state.usedIds, session.state.enabledIds, session.state.lastPickId],
  () => {
    if (!session.state.lastPickId) {
      lockedId.value = null
      targetId = null
      candidateSet = new Set()
      lockR = 0
      dimAlpha = 1
      phase = 0
    }
    draw()
  },
  { deep: true }
)

function loadImages(): void {
  for (const agent of session.agents) {
    const img = new Image()
    img.onload = () => draw()
    img.src = agent.avatar
    images.set(agent.id, img)
  }
}

onMounted(() => {
  loadImages()
  if (wrap.value) {
    observer = new ResizeObserver((entries) => {
      const rect = entries[0]?.contentRect
      if (!rect) return
      size.value = Math.floor(Math.min(rect.width, rect.height))
      draw()
    })
    observer.observe(wrap.value)
  }
  void document.fonts?.ready.then(() => draw())
  draw()
})

onBeforeUnmount(() => {
  disposed = true
  observer?.disconnect()
  observer = null
})
</script>

<template>
  <div class="radar">
    <div ref="wrap" class="radar__wrap">
      <canvas
        ref="canvas"
        class="radar__canvas"
        title="点击雷达盘开始锁定（SPACE）"
        @click="session.trigger('space')"
      />
      <!-- 待机时的扫描线用 CSS 合成，避免空转时持续重绘 Canvas 占用 CPU -->
      <div v-show="!running" class="radar__sweep" aria-hidden="true" />
      <p v-if="session.poolEmpty" class="radar__empty">请先在「英雄池」启用特工</p>
    </div>

    <button class="btn--ghost radar__start" :disabled="session.busy" @click="session.trigger('space')">
      <Icon name="radar" :size="16" />
      <span>{{ session.busy ? '扫描中…' : '雷达锁定' }}</span>
      <kbd class="kbd">SPACE</kbd>
    </button>
  </div>
</template>

<style scoped>
.radar {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 14px;
  width: 100%;
  height: 100%;
}

.radar__wrap {
  position: relative;
  width: min(86cqw, 82cqh);
  height: min(86cqw, 82cqh);
}

.radar__canvas {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  cursor: pointer;
  filter: drop-shadow(0 16px 40px rgba(0, 0, 0, 0.55));
}

/* 待机时的扫描线用 CSS 合成，避免空转时持续重绘 Canvas 占用 CPU */
.radar__sweep {
  position: absolute;
  inset: 3%;
  border-radius: 50%;
  background: conic-gradient(
    from 0deg,
    rgba(34, 227, 205, 0.22) 0deg,
    rgba(34, 227, 205, 0) 70deg,
    rgba(34, 227, 205, 0) 360deg
  );
  animation: radar-sweep 4.2s linear infinite;
  pointer-events: none;
}

@keyframes radar-sweep {
  to {
    transform: rotate(360deg);
  }
}

.radar__empty {
  position: absolute;
  left: 50%;
  top: 50%;
  margin: 0;
  transform: translate(-50%, -50%);
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
  white-space: nowrap;
  pointer-events: none;
}

.radar__start {
  min-width: 220px;
}
</style>
