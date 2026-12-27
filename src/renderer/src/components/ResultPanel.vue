<script setup lang="ts">
import { computed } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'

const session = useSessionStore()

const agent = computed(() => session.currentAgent)

const artStyle = computed(() => {
  const a = agent.value
  if (!a) return {}
  return {
    '--accent-1': a.accent[0],
    '--accent-2': a.accent[1]
  } as Record<string, string>
})

const segments = computed(() => Array.from({ length: session.enabledCount }, (_, i) => i + 1))

const roundText = computed(() => String(session.round).padStart(2, '0'))

const primaryLabel = computed(() => {
  if (session.busy) return '选人中…'
  if (session.poolEmpty) return '请先启用特工'
  if (session.roundComplete) return '本轮已抽完'
  return '下一局选人'
})
</script>

<template>
  <aside class="result">
    <!-- 立绘与棱晶碎片：展示本局抽中的特工 -->
    <div class="result__art" :style="artStyle">
      <div class="shard shard--1" />
      <div class="shard shard--2" />
      <div class="shard shard--3" />
      <img
        v-if="agent"
        :key="agent.id"
        class="result__splash"
        :src="agent.splash"
        :alt="agent.nameZh"
        draggable="false"
      />
      <div v-else class="result__idle">
        <Icon name="vmark" :size="120" />
        <p>按 <kbd class="kbd">SPACE</kbd> 或点击中央 V 标开始选人</p>
      </div>
      <div class="result__vignette" />
    </div>

    <div class="result__info">
      <div class="eyebrow">
        <span class="eyebrow__stripes" />
        <span>本局英雄</span>
        <i>/</i>
        <span class="num">{{ agent ? agent.nameEn : 'READY' }}</span>
      </div>

      <div class="name-row">
        <h1 :key="agent?.id ?? 'idle'" class="name">{{ agent ? agent.nameZh : '待选人' }}</h1>
        <template v-if="agent">
          <span class="role">
            <Icon :name="agent.role" :size="15" />
            {{ agent.roleZh }}
          </span>
          <span class="role role--en num">{{ agent.roleEn }}</span>
        </template>
      </div>

      <div class="meta">
        <span>剩余英雄</span>
        <b class="meta__num num">{{ session.remaining }}</b>
        <span class="meta__den num">/ {{ session.enabledCount }}</span>
        <div class="bar" aria-hidden="true">
          <i v-for="n in segments" :key="n" :class="{ 'bar__on': n <= session.remaining }" />
        </div>
        <span class="meta__round">第 <b class="num">{{ roundText }}</b> 局</span>
      </div>

      <div class="primary-wrap">
        <button
          class="btn--primary"
          :disabled="session.busy || session.poolEmpty || session.roundComplete"
          @click="session.trigger('space')"
        >
          <Icon name="shuffle" :size="20" />
          <span>{{ primaryLabel }}</span>
          <kbd class="kbd">SPACE</kbd>
        </button>
      </div>

      <div class="btn-row">
        <button class="btn--ghost" @click="session.openModal('history')">
          <Icon name="history" :size="16" />
          <span>选人记录</span>
        </button>
        <button
          class="btn--ghost"
          :class="{ 'btn--pulse': session.roundComplete }"
          :disabled="session.busy"
          @click="session.reset()"
        >
          <Icon name="reset" :size="16" />
          <span>重置本轮</span>
        </button>
      </div>
    </div>
  </aside>
</template>

<style scoped>
.result {
  position: relative;
  flex: none;
  display: flex;
  flex-direction: column;
  justify-content: flex-end;
  width: clamp(400px, 43%, 600px);
  overflow: hidden;
  border-left: 1px solid var(--line);
  background: linear-gradient(180deg, rgba(13, 23, 36, 0.55), rgba(8, 14, 22, 0.92));
}

.result__art {
  position: absolute;
  inset: 0;
  overflow: hidden;
}

.result__art::before {
  content: '';
  position: absolute;
  inset: 0;
  background: repeating-linear-gradient(
    118deg,
    rgba(255, 255, 255, 0.04) 0,
    rgba(255, 255, 255, 0.04) 1px,
    transparent 1px,
    transparent 96px
  );
}

.shard {
  position: absolute;
  background: linear-gradient(135deg, var(--accent-1, #3a2a5c), rgba(34, 227, 205, 0.22));
}

.shard--1 {
  left: -10%;
  top: 6%;
  width: 72%;
  height: 48%;
  clip-path: polygon(0 64%, 78% 0, 100% 34%, 22% 100%);
}

.shard--2 {
  right: -12%;
  top: 18%;
  width: 64%;
  height: 54%;
  opacity: 0.62;
  clip-path: polygon(18% 0, 100% 26%, 62% 100%, 0 46%);
}

.shard--3 {
  left: 6%;
  top: 38%;
  width: 84%;
  height: 30%;
  opacity: 0.4;
  background: linear-gradient(90deg, rgba(34, 227, 205, 0.4), transparent);
  clip-path: polygon(0 42%, 100% 0, 88% 100%, 12% 78%);
}

.result__splash {
  position: absolute;
  left: 50%;
  top: 0;
  height: 82%;
  transform: translateX(-50%);
  object-fit: contain;
  filter: drop-shadow(0 18px 42px rgba(0, 0, 0, 0.6));
  animation: splash-in 0.5s cubic-bezier(0.2, 0.8, 0.2, 1);
}

@keyframes splash-in {
  from {
    opacity: 0;
    transform: translateX(-46%) scale(1.06);
    filter: drop-shadow(0 18px 42px rgba(0, 0, 0, 0.6)) brightness(1.8);
  }
  to {
    opacity: 1;
    transform: translateX(-50%) scale(1);
    filter: drop-shadow(0 18px 42px rgba(0, 0, 0, 0.6)) brightness(1);
  }
}

.result__idle {
  position: absolute;
  inset: 0 0 34% 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 18px;
  color: rgba(255, 255, 255, 0.07);
}

.result__idle p {
  margin: 0;
  color: var(--text-3);
  font-size: 13px;
  letter-spacing: 1px;
}

.result__vignette {
  position: absolute;
  inset: 0;
  background: linear-gradient(
    180deg,
    rgba(8, 14, 22, 0) 38%,
    rgba(8, 14, 22, 0.8) 66%,
    rgba(8, 14, 22, 0.97) 100%
  );
}

.result__info {
  position: relative;
  z-index: 2;
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: 0 28px 22px;
}

.eyebrow {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--teal);
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 2px;
}

.eyebrow i {
  font-style: normal;
  opacity: 0.55;
}

.eyebrow__stripes {
  width: 26px;
  height: 9px;
  background: repeating-linear-gradient(115deg, var(--teal) 0 3px, transparent 3px 6px);
}

.name-row {
  display: flex;
  align-items: center;
  gap: 12px;
  min-height: 58px;
}

.name {
  margin: 0;
  font-size: 54px;
  font-weight: 900;
  line-height: 1;
  letter-spacing: 4px;
  text-shadow: 0 4px 26px rgba(0, 0, 0, 0.65);
  animation: name-in 0.32s cubic-bezier(0.2, 0.8, 0.2, 1);
}

@keyframes name-in {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.role {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 28px;
  padding: 0 10px;
  background: rgba(10, 18, 28, 0.72);
  border: 1px solid var(--line-2);
  font-size: 13px;
  letter-spacing: 1px;
}

.role--en {
  color: var(--text-2);
  letter-spacing: 2px;
}

.meta {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
}

.meta__num {
  margin-left: 2px;
  color: var(--teal);
  font-size: 22px;
  font-weight: 700;
  line-height: 1;
}

.meta__den {
  color: var(--text-2);
  font-size: 15px;
}

.bar {
  flex: 1;
  display: flex;
  gap: 3px;
  height: 8px;
  margin: 0 6px;
}

.bar i {
  flex: 1;
  background: rgba(255, 255, 255, 0.13);
  transform: skewX(-24deg);
}

.bar i.bar__on {
  background: var(--teal);
}

.meta__round b {
  color: var(--text);
  font-size: 15px;
  font-weight: 700;
}

.btn-row {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
}

.btn--pulse {
  border-color: var(--teal);
  color: var(--teal);
  animation: pulse 1.4s ease-in-out infinite;
}

@keyframes pulse {
  0%,
  100% {
    box-shadow: 0 0 0 0 rgba(34, 227, 205, 0.35);
  }
  50% {
    box-shadow: 0 0 0 6px rgba(34, 227, 205, 0);
  }
}
</style>
