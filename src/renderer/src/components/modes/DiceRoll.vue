<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'
import { audio } from '@/engine/audio'
import { animate, wait } from '@/engine/anim'
import { randomInt, shuffle } from '@/engine/random'
import { easeOutCubic } from '@/engine/wheelMath'
import type { Agent, PendingPick } from '@/types'

const session = useSessionStore()
const settings = useSettingsStore()

const ROW_H = 46
const VISIBLE_ROWS = 5
const CYCLES = 7

const faces = ref<(string | null)[]>([null, null, null, null, null, null])
const rotX = ref(-6)
const rotY = ref(10)
const locked = ref(false)

const strip = ref<string[]>([])
const reelLeft = ref(0)
const reelRight = ref(0)
const hitRow = ref(-1)

let disposed = false

const cubeStyle = computed(() => ({
  transform: `rotateX(${rotX.value}deg) rotateY(${rotY.value}deg)`
}))

const reelStyleLeft = computed(() => ({
  transform: `translateY(${-(reelLeft.value * ROW_H) + ((VISIBLE_ROWS - 1) / 2) * ROW_H}px)`
}))

const reelStyleRight = computed(() => ({
  transform: `translateY(${-(reelRight.value * ROW_H) + ((VISIBLE_ROWS - 1) / 2) * ROW_H}px)`
}))

function agentOf(id: string | null): Agent | null {
  return id ? (session.agentMap[id] ?? null) : null
}

function randomizeFaces(frontId?: string): void {
  const pool = session.available
  const next = faces.value.map(() => (pool.length ? pool[randomInt(pool.length)] : null))
  if (frontId) next[0] = frontId
  faces.value = next
}

function buildStrip(targetId: string): number {
  const pool = session.available
  const rows: string[] = []
  for (let c = 0; c < CYCLES - 1; c++) rows.push(...shuffle(pool))
  rows.push(...pool) // 最后一轮保持池内顺序，方便精确定位落点
  strip.value = rows
  return (CYCLES - 1) * pool.length + Math.max(0, pool.indexOf(targetId))
}

/**
 * 摇骰选人：骰子六个面都是可用池内特工的头像，多轴翻滚后正面停在目标特工；
 * 两侧名单条同步减速并停在同一个名字上。停稳面与结果由同一份计划决定。
 */
async function run(pick: PendingPick): Promise<void> {
  const duration = 2100 * settings.animScale
  const startX = rotX.value
  const startY = rotY.value
  const turnsX = 3 + randomInt(2)
  const turnsY = 4 + randomInt(2)
  const endX = -6 + 360 * turnsX
  const endY = 10 + 360 * turnsY

  locked.value = false
  hitRow.value = -1
  const finalRow = buildStrip(pick.targetId)
  const leftTarget = finalRow
  const rightTarget = finalRow

  let lastSwitch = -1
  let lastRattle = -1
  audio.diceRattle()

  await animate(duration, (t, elapsed) => {
    const eased = easeOutCubic(t)
    rotX.value = startX + (endX - startX) * eased
    rotY.value = startY + (endY - startY) * eased
    reelLeft.value = leftTarget * eased
    reelRight.value = rightTarget * easeOutCubic(Math.min(1, t * 1.08))

    // 面值高速切换（早期约 14 次/秒），随减速逐步拉长间隔
    const interval = 70 + 300 * t
    if (lastSwitch < 0 || elapsed - lastSwitch >= interval) {
      lastSwitch = elapsed
      randomizeFaces(t > 0.86 ? pick.targetId : undefined)
    }
    if (lastRattle < 0 || elapsed - lastRattle >= 260 + 500 * t) {
      lastRattle = elapsed
      if (t < 0.85) audio.diceRattle()
    }
  })

  if (disposed) return
  rotX.value = -6
  rotY.value = 10
  faces.value = [pick.targetId, ...faces.value.slice(1)]
  reelLeft.value = leftTarget
  reelRight.value = rightTarget
  hitRow.value = finalRow
  locked.value = true
  audio.lock()
  await wait(320 * settings.animScale)
  if (!disposed) session.finish()
}

watch(
  () => session.pending,
  (pick) => {
    if (pick && pick.mode === 'dice') void run(pick)
  }
)

watch(
  () => session.state.lastPickId,
  (id) => {
    if (!id && !session.busy) {
      locked.value = false
      hitRow.value = -1
      randomizeFaces()
    }
  }
)

onMounted(() => {
  randomizeFaces()
})

onBeforeUnmount(() => {
  disposed = true
})
</script>

<template>
  <div class="dice">
    <header class="dice__head">
      <p>骰面是可用特工的头像：多轴翻滚后，正面停在哪位，本局就是哪位</p>
    </header>

    <div class="dice__row">
      <div class="reel" aria-hidden="true">
        <div class="reel__strip" :style="reelStyleLeft">
          <div
            v-for="(id, i) in strip"
            :key="`l-${i}`"
            class="reel__row"
            :class="{ 'reel__row--hit': i === hitRow }"
          >
            {{ agentOf(id)?.nameZh ?? '—' }}
          </div>
        </div>
      </div>

      <div class="cube-wrap">
        <div class="cube" :class="{ 'cube--locked': locked }" :style="cubeStyle">
          <div
            v-for="(id, i) in faces"
            :key="i"
            class="face"
            :class="[`face--${['front', 'right', 'back', 'left', 'top', 'bottom'][i]}`]"
          >
            <img v-if="agentOf(id)" :src="agentOf(id)!.avatar" :alt="agentOf(id)!.nameZh" draggable="false" />
            <Icon v-else name="vmark" :size="54" />
          </div>
        </div>
        <div v-if="locked" class="cube-wrap__tag">
          <Icon name="lock" :size="13" />LOCKED
        </div>
      </div>

      <div class="reel" aria-hidden="true">
        <div class="reel__strip" :style="reelStyleRight">
          <div
            v-for="(id, i) in strip"
            :key="`r-${i}`"
            class="reel__row"
            :class="{ 'reel__row--hit': i === hitRow }"
          >
            {{ agentOf(id)?.nameZh ?? '—' }}
          </div>
        </div>
      </div>
    </div>

    <button class="btn--ghost dice__start" :disabled="session.busy" @click="session.trigger('space')">
      <Icon name="dice" :size="16" />
      <span>{{ session.busy ? '摇骰中…' : '摇骰选人' }}</span>
      <kbd class="kbd">SPACE</kbd>
    </button>
  </div>
</template>

<style scoped>
.dice {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 22px;
  width: 100%;
  height: 100%;
}

.dice__head p {
  margin: 0;
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
}

.dice__row {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 34px;
}

.reel {
  position: relative;
  width: 132px;
  height: calc(46px * 5);
  overflow: hidden;
  border: 1px solid var(--line-2);
  background: linear-gradient(180deg, rgba(9, 16, 25, 0.9), rgba(13, 23, 36, 0.9));
  -webkit-mask-image: linear-gradient(
    180deg,
    transparent 0%,
    #000 22%,
    #000 78%,
    transparent 100%
  );
  mask-image: linear-gradient(180deg, transparent 0%, #000 22%, #000 78%, transparent 100%);
}

.reel__strip {
  will-change: transform;
}

.reel__row {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 46px;
  color: var(--text-2);
  font-size: 17px;
  font-weight: 700;
  letter-spacing: 3px;
}

.reel__row--hit {
  color: #fff;
  font-weight: 900;
  text-shadow: 0 0 14px rgba(34, 227, 205, 0.7);
}

.cube-wrap {
  position: relative;
  width: 190px;
  height: 190px;
  perspective: 900px;
}

.cube {
  position: relative;
  width: 100%;
  height: 100%;
  transform-style: preserve-3d;
  will-change: transform;
}

.face {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  border: 2px solid rgba(34, 227, 205, 0.55);
  border-radius: 10px;
  background: linear-gradient(145deg, #1b2a3d 0%, #0d1622 100%);
  color: rgba(255, 255, 255, 0.12);
  backface-visibility: hidden;
}

.face img {
  width: 84%;
  height: 84%;
  object-fit: contain;
}

.face--front {
  transform: translateZ(95px);
}
.face--right {
  transform: rotateY(90deg) translateZ(95px);
}
.face--back {
  transform: rotateY(180deg) translateZ(95px);
}
.face--left {
  transform: rotateY(-90deg) translateZ(95px);
}
.face--top {
  transform: rotateX(90deg) translateZ(95px);
}
.face--bottom {
  transform: rotateX(-90deg) translateZ(95px);
}

.cube--locked .face--front {
  border-color: var(--red);
  box-shadow:
    0 0 0 2px var(--red),
    0 0 40px rgba(255, 70, 85, 0.5);
}

.cube-wrap__tag {
  position: absolute;
  left: 50%;
  bottom: -14px;
  display: inline-flex;
  align-items: center;
  gap: 4px;
  height: 22px;
  padding: 0 8px;
  transform: translateX(-50%);
  background: var(--red);
  color: #fff;
  font-family: var(--font-num);
  font-size: 12px;
  font-weight: 700;
  letter-spacing: 1.5px;
  white-space: nowrap;
}

.dice__start {
  min-width: 220px;
}
</style>
