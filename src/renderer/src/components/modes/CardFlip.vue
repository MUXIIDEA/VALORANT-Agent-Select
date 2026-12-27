<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'
import { audio } from '@/engine/audio'
import { wait } from '@/engine/anim'
import type { Agent, PendingPick } from '@/types'

const session = useSessionStore()
const settings = useSettingsStore()

/** 正在翻开中的特工（动画结束后才计入已用） */
const revealingId = ref<string | null>(null)
let disposed = false

const board = computed(() => session.state.flipBoard)

const cols = computed(() => {
  const n = board.value.length
  if (n <= 6) return 3
  if (n <= 12) return 4
  if (n <= 20) return 5
  return 6
})

const rows = computed(() => Math.max(1, Math.ceil(board.value.length / cols.value)))

const gridStyle = computed(() => ({
  width: `min(96cqw, calc(96cqh * ${(cols.value / rows.value) * 0.72}))`,
  gridTemplateColumns: `repeat(${cols.value}, minmax(0, 1fr))`
}))

const unflipped = computed(() => board.value.filter((id) => !isFlipped(id)).length)

function isFlipped(id: string): boolean {
  return session.usedSet.has(id) || revealingId.value === id
}

function agentOf(id: string): Agent | null {
  return session.agentMap[id] ?? null
}

function pickCard(id: string): void {
  if (session.busy || isFlipped(id)) return
  session.trigger('click', id)
}

async function run(pick: PendingPick): Promise<void> {
  if (!board.value.includes(pick.targetId)) {
    session.abort('目标特工不在卡阵中')
    return
  }
  revealingId.value = pick.targetId
  audio.flip()
  await wait(520 * settings.animScale)
  if (disposed) return
  session.finish()
  revealingId.value = null
}

watch(
  () => session.pending,
  (pick) => {
    if (pick && pick.mode === 'flip') void run(pick)
  }
)

watch(
  () => session.state.lastPickId,
  (id) => {
    if (!id) revealingId.value = null
  }
)

onBeforeUnmount(() => {
  disposed = true
})
</script>

<template>
  <div class="flip">
    <header class="flip__head">
      <p>按 <kbd class="kbd">SPACE</kbd> 随机翻一张，或直接点选任意卡背；翻开的特工即本局结果</p>
      <span class="flip__count num">未翻开 {{ unflipped }} / {{ board.length }}</span>
    </header>

    <p v-if="board.length === 0" class="flip__empty">请先在「英雄池」启用特工</p>

    <div v-else class="flip__grid" :style="gridStyle">
      <button
        v-for="(id, index) in board"
        :key="`${index}-${id}`"
        class="card"
        :class="{ 'card--flipped': isFlipped(id) }"
        :disabled="session.busy || isFlipped(id)"
        :title="isFlipped(id) ? `${agentOf(id)?.nameZh}（本轮已抽中）` : '点击翻开这张卡'"
        @click="pickCard(id)"
      >
        <div class="card__inner">
          <div class="card__face card__face--back">
            <Icon name="vmark" :size="30" />
          </div>
          <div class="card__face card__face--front">
            <img
              v-if="agentOf(id)"
              :src="agentOf(id)!.avatar"
              :alt="agentOf(id)!.nameZh"
              draggable="false"
            />
            <span v-if="agentOf(id)" class="card__name">{{ agentOf(id)!.nameZh }}</span>
            <span v-if="agentOf(id)" class="card__role">{{ agentOf(id)!.roleZh }}</span>
            <span class="card__check">
              <Icon name="check" :size="12" />
            </span>
          </div>
        </div>
      </button>
    </div>
  </div>
</template>

<style scoped>
.flip {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 14px;
  width: 100%;
  height: 100%;
}

.flip__head {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 16px;
}

.flip__head p {
  margin: 0;
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
}

.flip__count {
  padding: 2px 10px;
  border: 1px solid var(--line-2);
  color: var(--teal);
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 1px;
}

.flip__empty {
  margin: 0;
  color: var(--text-2);
  font-size: 13px;
}

.flip__grid {
  display: grid;
  gap: 10px;
}

.card {
  position: relative;
  aspect-ratio: 0.72;
  perspective: 700px;
  min-width: 0;
}

.card__inner {
  position: relative;
  width: 100%;
  height: 100%;
  transform-style: preserve-3d;
  transition: transform 0.5s cubic-bezier(0.3, 0.7, 0.2, 1);
}

.card--flipped .card__inner {
  transform: rotateY(180deg);
}

.card__face {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  border-radius: 4px;
  backface-visibility: hidden;
}

.card__face--back {
  border: 1px solid rgba(34, 227, 205, 0.4);
  background: linear-gradient(160deg, #17283d 0%, #0c1521 100%);
  color: rgba(34, 227, 205, 0.5);
  transition: border-color 0.15s ease, box-shadow 0.15s ease;
}

.card__face--back::before {
  content: '';
  position: absolute;
  inset: 0;
  background:
    repeating-linear-gradient(45deg, rgba(34, 227, 205, 0.07) 0 1px, transparent 1px 11px),
    repeating-linear-gradient(-45deg, rgba(34, 227, 205, 0.07) 0 1px, transparent 1px 11px);
}

.card:hover:not(:disabled) .card__face--back {
  border-color: var(--teal);
  box-shadow: 0 0 18px rgba(34, 227, 205, 0.25);
}

.card__face--front {
  transform: rotateY(180deg);
  border: 1px solid var(--red);
  background: #0b131d;
}

.card__face--front img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.card__name {
  position: absolute;
  left: 0;
  right: 0;
  bottom: 16px;
  font-size: 15px;
  font-weight: 900;
  letter-spacing: 2px;
  text-align: center;
  text-shadow: 0 2px 8px rgba(0, 0, 0, 0.9);
}

.card__role {
  position: absolute;
  left: 0;
  right: 0;
  bottom: 3px;
  color: var(--text-2);
  font-size: 10px;
  letter-spacing: 1px;
  text-align: center;
}

.card__face--front::after {
  content: '';
  position: absolute;
  inset: 0;
  background: linear-gradient(180deg, transparent 45%, rgba(6, 11, 18, 0.92) 100%);
}

.card__name,
.card__role {
  z-index: 1;
}

.card__check {
  position: absolute;
  top: 5px;
  right: 5px;
  z-index: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  width: 18px;
  height: 18px;
  border-radius: 50%;
  background: var(--red);
  color: #fff;
}
</style>
