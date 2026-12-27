<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'
import { audio } from '@/engine/audio'
import { animate, wait } from '@/engine/anim'
import { randomRange } from '@/engine/random'
import {
  boundariesCrossed,
  easeOutQuart,
  indexAtPointer,
  normalizeAngle,
  planSpin
} from '@/engine/wheelMath'
import type { PendingPick } from '@/types'

const session = useSessionStore()
const settings = useSettingsStore()

const wrap = ref<HTMLDivElement | null>(null)
const canvas = ref<HTMLCanvasElement | null>(null)
const size = ref(0)
const rotation = ref(0)
const highlightId = ref<string | null>(null)

const images = new Map<string, HTMLImageElement>()
let loaded = 0
let observer: ResizeObserver | null = null
let disposed = false

/** 扇区配色：按参考图的多色交替（青 / 紫 / 橙 / 蓝 / 品红 / 绿 / 棕） */
const SECTOR_COLORS = [
  '#1d6e6a',
  '#5a3a84',
  '#9c562a',
  '#26568e',
  '#8c2f5c',
  '#2d774a',
  '#8a4a28',
  '#3b4d98',
  '#682f78',
  '#1b687b'
]
const FONT_STACK = '"Noto Sans SC", "Microsoft YaHei UI", "Microsoft YaHei", sans-serif'
const RAD = Math.PI / 180

function loadImages(): void {
  for (const agent of session.agents) {
    const img = new Image()
    img.onload = () => {
      loaded += 1
      draw()
    }
    img.onerror = () => {
      loaded += 1
      draw()
    }
    img.src = agent.avatar
    images.set(agent.id, img)
  }
}

/* ------------------------------ 绘制 ------------------------------ */

function drawOuterRings(ctx: CanvasRenderingContext2D, R: number): void {
  ctx.beginPath()
  ctx.arc(0, 0, R * 0.985, 0, Math.PI * 2)
  ctx.strokeStyle = 'rgba(34, 227, 205, 0.6)'
  ctx.lineWidth = Math.max(1, R * 0.006)
  ctx.stroke()

  ctx.beginPath()
  ctx.arc(0, 0, R * 0.955, 0, Math.PI * 2)
  ctx.strokeStyle = 'rgba(34, 227, 205, 0.22)'
  ctx.lineWidth = 1
  ctx.stroke()

  const ticks = 120
  for (let i = 0; i < ticks; i++) {
    const a = (i / ticks) * Math.PI * 2
    const major = i % 10 === 0
    const r1 = R * (major ? 0.922 : 0.938)
    const r2 = R * 0.95
    ctx.beginPath()
    ctx.moveTo(Math.cos(a) * r1, Math.sin(a) * r1)
    ctx.lineTo(Math.cos(a) * r2, Math.sin(a) * r2)
    ctx.strokeStyle = major ? 'rgba(34, 227, 205, 0.8)' : 'rgba(255, 255, 255, 0.18)'
    ctx.lineWidth = major ? 1.6 : 1
    ctx.stroke()
  }

  // 左 / 下 / 右三个菱形标记（正上方让位给指针）
  for (const deg of [90, 180, 270]) {
    const a = (deg - 90) * RAD
    const x = Math.cos(a) * R * 0.985
    const y = Math.sin(a) * R * 0.985
    const s = Math.max(3, R * 0.015)
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(Math.PI / 4)
    ctx.fillStyle = '#0b1420'
    ctx.strokeStyle = 'rgba(34, 227, 205, 0.95)'
    ctx.lineWidth = 1.3
    ctx.beginPath()
    ctx.rect(-s, -s, s * 2, s * 2)
    ctx.fill()
    ctx.stroke()
    ctx.restore()
  }
}

function drawHub(ctx: CanvasRenderingContext2D, rHub: number): void {
  ctx.beginPath()
  ctx.arc(0, 0, rHub, 0, Math.PI * 2)
  ctx.fillStyle = '#0a111a'
  ctx.fill()
  ctx.strokeStyle = 'rgba(34, 227, 205, 0.4)'
  ctx.lineWidth = 1.5
  ctx.stroke()

  ctx.beginPath()
  ctx.arc(0, 0, rHub * 0.9, 0, Math.PI * 2)
  ctx.strokeStyle = 'rgba(255, 255, 255, 0.1)'
  ctx.lineWidth = 1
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
  const R = c * 0.97
  const ids = session.wheelIds
  const n = ids.length
  const used = session.usedSet
  const highlight = highlightId.value

  const rOuter = R * 0.9
  const rNameOut = R * 0.64
  const rNameIn = R * 0.45
  const rNameMid = (rNameOut + rNameIn) / 2
  const rDot = R * 0.385
  const rHub = R * 0.33
  const rAvatar = (rOuter + rNameOut) / 2

  ctx.save()
  ctx.translate(c, c)
  drawOuterRings(ctx, R)

  if (n === 0) {
    drawHub(ctx, rHub)
    ctx.restore()
    return
  }

  const stepRad = (Math.PI * 2) / n
  const avatarR = Math.min((rOuter - rNameOut) * 0.43, stepRad * rAvatar * 0.45)
  const fontSize = Math.max(9, Math.min(18, stepRad * rNameMid * 0.4))
  const separator = Math.max(1, R * 0.004)
  const rotRad = rotation.value * RAD

  ctx.save()
  ctx.rotate(rotRad)

  for (let i = 0; i < n; i++) {
    const id = ids[i]
    const a0 = i * stepRad - Math.PI / 2
    const a1 = a0 + stepRad
    const isUsed = used.has(id)
    const isHighlight = highlight === id
    const color = SECTOR_COLORS[i % SECTOR_COLORS.length]

    // 外带：头像区
    ctx.beginPath()
    ctx.arc(0, 0, rOuter, a0, a1)
    ctx.arc(0, 0, rNameOut, a1, a0, true)
    ctx.closePath()
    ctx.fillStyle = isUsed ? '#1a232e' : color
    ctx.fill()

    // 中带：名字区
    ctx.beginPath()
    ctx.arc(0, 0, rNameOut, a0, a1)
    ctx.arc(0, 0, rNameIn, a1, a0, true)
    ctx.closePath()
    ctx.fillStyle = isUsed ? '#121a24' : 'rgba(7, 13, 21, 0.8)'
    ctx.fill()

    // 内带：色点区
    ctx.beginPath()
    ctx.arc(0, 0, rNameIn, a0, a1)
    ctx.arc(0, 0, rHub, a1, a0, true)
    ctx.closePath()
    ctx.fillStyle = isUsed ? '#0e151e' : 'rgba(9, 16, 25, 0.92)'
    ctx.fill()

    // 分隔线
    ctx.beginPath()
    ctx.moveTo(Math.cos(a0) * rHub, Math.sin(a0) * rHub)
    ctx.lineTo(Math.cos(a0) * rOuter, Math.sin(a0) * rOuter)
    ctx.strokeStyle = 'rgba(6, 10, 16, 0.95)'
    ctx.lineWidth = separator
    ctx.stroke()

    // 头像绘制在下面「不旋转坐标系」里，保证图片始终正向
    // 本局抽中的扇区：红框高亮
    if (isHighlight) {
      ctx.beginPath()
      ctx.arc(0, 0, rOuter, a0, a1)
      ctx.arc(0, 0, rHub, a1, a0, true)
      ctx.closePath()
      ctx.strokeStyle = 'rgba(255, 70, 85, 0.95)'
      ctx.lineWidth = Math.max(2, R * 0.012)
      ctx.stroke()
    }
  }

  ctx.restore() // 结束旋转

  // 头像、名字与内圈色点：始终保持正向水平（不随转盘倾斜）
  for (let i = 0; i < n; i++) {
    const id = ids[i]
    // 与扇区中心对齐（a0 + 半格），否则名字与色点会整体偏到扇区边界上
    const mid = i * stepRad - Math.PI / 2 + stepRad / 2 + rotRad
    const isUsed = used.has(id)
    const isHighlight = highlight === id
    const color = SECTOR_COLORS[i % SECTOR_COLORS.length]

    // 头像 / 已用对勾：位置随转盘走，画面本身不旋转
    ctx.save()
    ctx.translate(Math.cos(mid) * rAvatar, Math.sin(mid) * rAvatar)
    if (isUsed) {
      ctx.beginPath()
      ctx.arc(0, 0, avatarR, 0, Math.PI * 2)
      ctx.fillStyle = '#232e3b'
      ctx.fill()
      ctx.strokeStyle = 'rgba(255, 255, 255, 0.28)'
      ctx.lineWidth = 1.5
      ctx.stroke()
      ctx.beginPath()
      ctx.moveTo(-avatarR * 0.42, 0)
      ctx.lineTo(-avatarR * 0.1, avatarR * 0.32)
      ctx.lineTo(avatarR * 0.45, -avatarR * 0.32)
      ctx.strokeStyle = '#e9eff6'
      ctx.lineWidth = Math.max(2, avatarR * 0.16)
      ctx.lineCap = 'round'
      ctx.lineJoin = 'round'
      ctx.stroke()
    } else {
      ctx.save()
      ctx.beginPath()
      ctx.arc(0, 0, avatarR, 0, Math.PI * 2)
      ctx.clip()
      ctx.fillStyle = 'rgba(0, 0, 0, 0.35)'
      ctx.fillRect(-avatarR, -avatarR, avatarR * 2, avatarR * 2)
      const img = images.get(id)
      if (img && img.complete && img.naturalWidth > 0) {
        ctx.drawImage(img, -avatarR, -avatarR, avatarR * 2, avatarR * 2)
      }
      ctx.restore()
      ctx.beginPath()
      ctx.arc(0, 0, avatarR, 0, Math.PI * 2)
      ctx.strokeStyle = isHighlight ? '#ffffff' : 'rgba(255, 255, 255, 0.55)'
      ctx.lineWidth = isHighlight ? 2.6 : 1.2
      ctx.stroke()
    }
    ctx.restore()

    ctx.beginPath()
    ctx.arc(Math.cos(mid) * rDot, Math.sin(mid) * rDot, Math.max(1.5, R * 0.008), 0, Math.PI * 2)
    ctx.fillStyle = isUsed ? 'rgba(255, 255, 255, 0.12)' : color
    ctx.fill()

    const agent = session.agentMap[id]
    if (agent) {
      ctx.font = `700 ${fontSize}px ${FONT_STACK}`
      ctx.textAlign = 'center'
      ctx.textBaseline = 'middle'
      ctx.fillStyle = isUsed ? 'rgba(160, 172, 186, 0.5)' : '#f3f7fb'
      ctx.fillText(agent.nameZh, Math.cos(mid) * rNameMid, Math.sin(mid) * rNameMid)
    }
  }

  drawHub(ctx, rHub)
  ctx.restore()
}

/* ------------------------------ 动画 ------------------------------ */

async function run(pick: PendingPick): Promise<void> {
  const ids = session.wheelIds
  const n = ids.length
  const targetIndex = ids.indexOf(pick.targetId)
  if (targetIndex < 0) {
    session.abort('目标特工不在转盘中')
    return
  }

  highlightId.value = null
  const plan = planSpin(rotation.value, targetIndex, n, randomRange(4, 6))
  const duration = (n === 1 ? 700 : randomRange(2600, 3200)) * settings.animScale
  let lastBoundary = 0

  audio.spinStart()
  await animate(duration, (t) => {
    const current = plan.from + plan.delta * easeOutQuart(t)
    const crossed = boundariesCrossed(plan.from, current, n)
    if (crossed > lastBoundary) {
      lastBoundary = crossed
      audio.tick()
    }
    rotation.value = current
    draw()
  })

  // 落点校验：动画停下的扇区必须等于抽人结果（数学保证 + 运行时兜底）
  rotation.value = normalizeAngle(plan.to)
  const landed = indexAtPointer(rotation.value, n)
  if (landed !== targetIndex) {
    console.error('[spin] 落点与结果不一致', { landed, targetIndex, n })
    session.abort('转盘落点校验失败，本次抽人已取消')
    draw()
    return
  }

  highlightId.value = pick.targetId
  draw()
  audio.lock()
  await wait(200 * settings.animScale)
  if (disposed) return
  session.finish()
}

/* ------------------------------ 生命周期 ------------------------------ */

watch(
  () => session.pending,
  (pick) => {
    if (pick && pick.mode === 'spin') void run(pick)
  }
)

watch(
  () => [session.state.usedIds, session.state.enabledIds, session.state.lastPickId],
  () => {
    if (!session.state.lastPickId) highlightId.value = null
    draw()
  },
  { deep: true }
)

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
  <div ref="wrap" class="spin">
    <canvas ref="canvas" class="spin__canvas" />
    <svg class="spin__pointer" viewBox="0 0 40 36" aria-hidden="true">
      <polygon
        points="2,2 38,2 20,34"
        fill="#ff4655"
        stroke="#ffffff"
        stroke-width="3"
        stroke-linejoin="round"
      />
    </svg>
    <button
      class="spin__hub"
      :disabled="session.busy"
      title="下一局选人（SPACE）"
      @click="session.trigger('space')"
    >
      <Icon name="vmark" size="46%" />
    </button>
    <p v-if="session.poolEmpty" class="spin__empty">请先在「英雄池」启用特工</p>
  </div>
</template>

<style scoped>
.spin {
  position: relative;
  width: min(96cqw, 96cqh);
  height: min(96cqw, 96cqh);
}

.spin__canvas {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  filter: drop-shadow(0 16px 40px rgba(0, 0, 0, 0.55));
}

.spin__pointer {
  position: absolute;
  left: 50%;
  top: 0.4%;
  width: 8.4%;
  height: 7.4%;
  transform: translateX(-50%);
  filter: drop-shadow(0 4px 10px rgba(0, 0, 0, 0.6));
}

.spin__hub {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 24.6%;
  height: 24.6%;
  transform: translate(-50%, -50%);
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  background: radial-gradient(circle at 35% 30%, #ff6a77 0%, #ff4655 55%, #e03242 100%);
  border: 2px solid rgba(255, 255, 255, 0.28);
  box-shadow:
    0 0 0 4px rgba(10, 17, 26, 0.9),
    0 10px 26px rgba(255, 70, 85, 0.35);
  color: #fff;
  transition: transform 0.12s ease, filter 0.12s ease;
}

.spin__hub:hover:not(:disabled) {
  filter: brightness(1.08);
  transform: translate(-50%, -50%) scale(1.03);
}

.spin__hub:active:not(:disabled) {
  transform: translate(-50%, -50%) scale(0.97);
}

.spin__hub:disabled {
  filter: saturate(0.8) brightness(0.85);
}

.spin__empty {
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
</style>
