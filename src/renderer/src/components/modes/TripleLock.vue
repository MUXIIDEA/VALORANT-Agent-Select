<script setup lang="ts">
import { onBeforeUnmount, ref, watch } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'
import { audio } from '@/engine/audio'
import { wait } from '@/engine/anim'
import type { Agent, PendingPick } from '@/types'

type SlotStatus = 'empty' | 'flash' | 'out' | 'locked'

interface Slot {
  agentId: string | null
  status: SlotStatus
}

const session = useSessionStore()
const settings = useSettingsStore()

const slots = ref<Slot[]>([
  { agentId: null, status: 'empty' },
  { agentId: null, status: 'empty' },
  { agentId: null, status: 'empty' }
])
const activeIndex = ref(-1)
const visibleCount = ref(3)
let disposed = false

function agentOf(slot: Slot): Agent | null {
  return slot.agentId ? (session.agentMap[slot.agentId] ?? null) : null
}

function clearSlots(): void {
  slots.value = slots.value.map(() => ({ agentId: null, status: 'empty' }))
  activeIndex.value = -1
  visibleCount.value = 3
}

/**
 * 三连锁定：一次性无放回抽 3 个候选，依次闪现；前两个划掉淘汰，
 * 第三个停留后锁定。只有第 3 个计入已用与历史（不白白消耗两个英雄）。
 */
async function run(pick: PendingPick): Promise<void> {
  const candidates = pick.candidates
  clearSlots()
  visibleCount.value = candidates.length

  if (candidates.length === 1) {
    slots.value[0] = { agentId: candidates[0], status: 'locked' }
    activeIndex.value = 0
    audio.lock()
    await wait(420 * settings.animScale)
    if (!disposed) session.finish()
    return
  }

  for (let i = 0; i < candidates.length; i++) {
    activeIndex.value = i
    slots.value[i] = { agentId: candidates[i], status: 'flash' }
    audio.flash(i)
    await wait(450 * settings.animScale)
    if (disposed) return
    if (i < candidates.length - 1) {
      slots.value[i] = { agentId: candidates[i], status: 'out' }
      audio.eliminate()
      await wait(220 * settings.animScale)
      if (disposed) return
    }
  }

  const last = candidates.length - 1
  slots.value[last] = { agentId: candidates[last], status: 'locked' }
  audio.lock()
  await wait(600 * settings.animScale)
  if (!disposed) session.finish()
}

watch(
  () => session.pending,
  (pick) => {
    if (pick && pick.mode === 'triple') void run(pick)
  }
)

watch(
  () => session.state.lastPickId,
  (id) => {
    if (!id) clearSlots()
  }
)

onBeforeUnmount(() => {
  disposed = true
})
</script>

<template>
  <div class="triple">
    <header class="triple__head">
      <div class="triple__steps">
        <span
          v-for="i in visibleCount"
          :key="i"
          class="step"
          :class="{
            'step--active': activeIndex === i - 1,
            'step--done': activeIndex > i - 1 || slots[i - 1]?.status === 'locked'
          }"
        >
          {{ i }}
        </span>
      </div>
      <p class="triple__hint">依次闪现三位候选，前两位淘汰，第三位锁定本局特工</p>
    </header>

    <div class="triple__slots">
      <div
        v-for="(slot, index) in slots.slice(0, visibleCount)"
        :key="index"
        class="slot"
        :class="[`slot--${slot.status}`]"
      >
        <span class="slot__index num">0{{ index + 1 }}</span>

        <template v-if="agentOf(slot)">
          <div class="slot__avatar">
            <img :src="agentOf(slot)!.avatar" :alt="agentOf(slot)!.nameZh" draggable="false" />
          </div>
          <div class="slot__name">{{ agentOf(slot)!.nameZh }}</div>
          <div class="slot__role">
            <Icon :name="agentOf(slot)!.role" :size="14" />
            {{ agentOf(slot)!.roleZh }}
          </div>
          <div v-if="slot.status === 'out'" class="slot__tag slot__tag--out">淘汰</div>
          <div v-else-if="slot.status === 'locked'" class="slot__tag slot__tag--lock">
            <Icon name="lock" :size="13" />LOCKED
          </div>
        </template>

        <template v-else>
          <div class="slot__placeholder">
            <Icon name="vmark" :size="44" />
            <span>等待候选</span>
          </div>
        </template>

        <div v-if="slot.status === 'out'" class="slot__strike" />
      </div>
    </div>

    <button class="btn--ghost triple__start" :disabled="session.busy" @click="session.trigger('space')">
      <Icon name="triple" :size="16" />
      <span>{{ session.busy ? '三连进行中…' : '开始三连' }}</span>
      <kbd class="kbd">SPACE</kbd>
    </button>
  </div>
</template>

<style scoped>
.triple {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 22px;
  width: 100%;
  height: 100%;
}

.triple__head {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 10px;
}

.triple__steps {
  display: flex;
  gap: 10px;
}

.step {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 30px;
  height: 30px;
  border: 1px solid var(--line-2);
  border-radius: 50%;
  color: var(--text-3);
  font-family: var(--font-num);
  font-weight: 700;
  transition: all 0.18s ease;
}

.step--active {
  border-color: var(--teal);
  color: var(--teal);
  box-shadow: 0 0 0 4px rgba(34, 227, 205, 0.14);
}

.step--done {
  border-color: var(--red);
  color: #fff;
  background: var(--red);
}

.triple__hint {
  margin: 0;
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
}

.triple__slots {
  display: flex;
  align-items: stretch;
  justify-content: center;
  gap: 18px;
  width: min(96cqw, 760px);
}

.slot {
  position: relative;
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 20px 12px 18px;
  background: linear-gradient(180deg, rgba(18, 30, 46, 0.92), rgba(10, 17, 27, 0.94));
  border: 1px solid var(--line-2);
  overflow: hidden;
  transition: border-color 0.2s ease, transform 0.2s ease, filter 0.2s ease, opacity 0.2s ease;
}

.slot__index {
  position: absolute;
  top: 8px;
  left: 10px;
  color: var(--text-3);
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 1px;
}

.slot__avatar {
  width: min(62%, 150px);
  aspect-ratio: 1;
  border-radius: 50%;
  overflow: hidden;
  border: 2px solid rgba(255, 255, 255, 0.5);
  background: #0a111a;
}

.slot__avatar img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.slot__name {
  font-size: 24px;
  font-weight: 900;
  letter-spacing: 3px;
}

.slot__role {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  color: var(--text-2);
  font-size: 12px;
  letter-spacing: 1px;
}

.slot__placeholder {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 10px;
  height: 100%;
  min-height: 190px;
  color: rgba(255, 255, 255, 0.08);
}

.slot__placeholder span {
  color: var(--text-3);
  font-size: 12px;
  letter-spacing: 2px;
}

.slot__tag {
  position: absolute;
  top: 10px;
  right: 10px;
  display: inline-flex;
  align-items: center;
  gap: 4px;
  height: 22px;
  padding: 0 8px;
  font-family: var(--font-num);
  font-size: 12px;
  font-weight: 700;
  letter-spacing: 1.5px;
}

.slot__tag--out {
  color: var(--text-2);
  border: 1px solid var(--line-2);
  background: rgba(8, 14, 22, 0.8);
}

.slot__tag--lock {
  color: #fff;
  background: var(--red);
  animation: tag-in 0.22s ease-out;
}

@keyframes tag-in {
  from {
    transform: scale(1.5);
    opacity: 0;
  }
  to {
    transform: scale(1);
    opacity: 1;
  }
}

.slot__strike {
  position: absolute;
  left: -6%;
  right: -6%;
  top: 50%;
  height: 2px;
  background: rgba(255, 255, 255, 0.75);
  transform: rotate(-16deg);
  animation: strike 0.2s ease-out;
}

@keyframes strike {
  from {
    transform: rotate(-16deg) scaleX(0);
  }
  to {
    transform: rotate(-16deg) scaleX(1);
  }
}

.slot--flash {
  border-color: var(--teal);
  transform: translateY(-4px);
  box-shadow: 0 14px 34px rgba(34, 227, 205, 0.18);
  animation: flash 0.45s ease-out;
}

@keyframes flash {
  0% {
    filter: brightness(2.1);
    transform: translateY(6px) scale(0.97);
  }
  100% {
    filter: brightness(1);
    transform: translateY(-4px) scale(1);
  }
}

.slot--out {
  opacity: 0.5;
  filter: grayscale(0.85);
}

.slot--locked {
  border-color: var(--red);
  box-shadow:
    0 0 0 1px var(--red),
    0 16px 40px rgba(255, 70, 85, 0.28);
  transform: translateY(-6px);
}

.slot--locked .slot__avatar {
  border-color: #fff;
}

.triple__start {
  min-width: 220px;
}
</style>
