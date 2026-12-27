<script setup lang="ts">
import { computed, ref } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import type { Agent, RoleId } from '@/types'

const session = useSessionStore()

type Filter = 'all' | RoleId | 'new' | 'fav'
const filter = ref<Filter>('all')

const ROLE_FILTERS: { id: Filter; label: string }[] = [
  { id: 'all', label: '全部' },
  { id: 'duelist', label: '决斗' },
  { id: 'initiator', label: '先锋' },
  { id: 'controller', label: '控场' },
  { id: 'sentinel', label: '哨卫' },
  { id: 'new', label: '新特工' },
  { id: 'fav', label: '常选' }
]

const filtered = computed<Agent[]>(() => {
  const f = filter.value
  if (f === 'all') return session.agents
  if (f === 'new') return session.agents.filter((a) => a.tags.includes('new'))
  if (f === 'fav') return session.agents.filter((a) => session.state.favorites.includes(a.id))
  return session.agents.filter((a) => a.role === f)
})

const enabledSet = computed(() => new Set(session.state.enabledIds))
const usedSet = computed(() => session.usedSet)

const newCount = computed(() => session.agents.filter((a) => a.tags.includes('new')).length)

function toggle(id: string): void {
  session.toggleAgent(id)
  session.toast(
    enabledSet.value.has(id) ? '已启用' : '已禁用',
    enabledSet.value.has(id) ? 'good' : 'info'
  )
}

function selectAll(): void {
  session.setEnabled(session.agents.map((a) => a.id))
}

function selectNone(): void {
  session.setEnabled([])
}

function selectOnly(list: Agent[]): void {
  session.setEnabled(list.map((a) => a.id))
}
</script>

<template>
  <div class="modal-backdrop" @click.self="session.closeModal()">
    <div class="modal">
      <header class="modal__head">
        <div class="modal__title">
          <Icon name="grid" :size="20" />
          英雄池
          <small>
            已启用 {{ session.enabledCount }} / {{ session.agents.length }} · 本轮剩余
            {{ session.remaining }}
          </small>
        </div>
        <button class="modal__close" title="关闭（ESC）" @click="session.closeModal()">
          <Icon name="close" :size="18" />
        </button>
      </header>

      <div class="modal__body">
        <div class="toolbar">
          <div class="chips">
            <button
              v-for="f in ROLE_FILTERS"
              :key="f.id"
              class="chip"
              :class="{ 'chip--on': filter === f.id }"
              @click="filter = f.id"
            >
              {{ f.label }}
            </button>
          </div>
          <div class="actions">
            <button class="btn--ghost btn--sm" @click="selectAll">全选 30</button>
            <button class="btn--ghost btn--sm" @click="selectNone">清空</button>
            <button
              class="btn--ghost btn--sm"
              @click="selectOnly(session.agents.filter((a) => a.tags.includes('new')))"
            >
              只选新特工（{{ newCount }}）
            </button>
            <button
              class="btn--ghost btn--sm"
              @click="
                selectOnly(session.agents.filter((a) => session.state.favorites.includes(a.id)))
              "
            >
              只选常选
            </button>
          </div>
        </div>

        <p class="hint">
          点击卡片启用 / 禁用；被禁用的特工不进入本轮池，也不计入「剩余英雄」分母。点击右上角星标可加入「常选」。
        </p>

        <div class="grid">
          <div
            v-for="agent in filtered"
            :key="agent.id"
            class="tile"
            :class="{
              'tile--off': !enabledSet.has(agent.id),
              'tile--used': usedSet.has(agent.id)
            }"
            @click="toggle(agent.id)"
          >
            <button
              class="tile__star"
              :class="{ 'tile__star--on': session.state.favorites.includes(agent.id) }"
              title="加入 / 移出常选"
              @click.stop="session.favorite(agent.id)"
            >
              <Icon name="star" :size="14" />
            </button>
            <span v-if="agent.tags.includes('new')" class="tile__badge">新</span>
            <span v-if="usedSet.has(agent.id)" class="tile__used">本轮已抽中</span>

            <div class="tile__avatar">
              <img :src="agent.avatar" :alt="agent.nameZh" draggable="false" />
            </div>
            <div class="tile__name">{{ agent.nameZh }}</div>
            <div class="tile__role">
              <Icon :name="agent.role" :size="12" />
              {{ agent.roleZh }}
            </div>
            <div class="tile__check">
              <Icon name="check" :size="13" />
            </div>
          </div>
        </div>

        <p v-if="filtered.length === 0" class="empty">该分组下没有特工。</p>
      </div>

      <footer class="modal__foot">
        <span class="foot-note">
          本轮可用 {{ session.remaining }} 位 · 已抽中 {{ session.state.usedIds.length }} 位
        </span>
        <button class="btn--ghost" @click="session.closeModal()">
          <span>完成</span>
        </button>
      </footer>
    </div>
  </div>
</template>

<style scoped>
.toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
}

.chips {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.chip {
  height: 28px;
  padding: 0 12px;
  border: 1px solid var(--line-2);
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
  transition: all 0.15s ease;
}

.chip:hover {
  color: #fff;
  border-color: rgba(255, 255, 255, 0.4);
}

.chip--on {
  color: #06121a;
  background: var(--teal);
  border-color: var(--teal);
  font-weight: 700;
}

.actions {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.btn--sm {
  height: 28px;
  padding: 0 10px;
  font-size: 12px;
}

.hint {
  margin: 12px 0;
  color: var(--text-3);
  font-size: 12px;
  letter-spacing: 0.5px;
}

.grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(104px, 1fr));
  gap: 10px;
}

.tile {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  padding: 12px 6px 10px;
  border: 1px solid rgba(34, 227, 205, 0.45);
  background: linear-gradient(180deg, rgba(18, 30, 46, 0.92), rgba(10, 17, 27, 0.94));
  cursor: pointer;
  transition: all 0.15s ease;
}

.tile:hover {
  transform: translateY(-2px);
  border-color: var(--teal);
}

.tile--off {
  border-color: var(--line);
  opacity: 0.48;
  filter: grayscale(0.9);
}

.tile--used {
  border-color: rgba(255, 70, 85, 0.55);
}

.tile__avatar {
  width: 56px;
  height: 56px;
  border-radius: 50%;
  overflow: hidden;
  background: #0a111a;
  border: 1px solid rgba(255, 255, 255, 0.35);
}

.tile__avatar img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.tile__name {
  font-size: 15px;
  font-weight: 900;
  letter-spacing: 2px;
}

.tile__role {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  color: var(--text-2);
  font-size: 11px;
  letter-spacing: 1px;
}

.tile__check {
  position: absolute;
  top: 6px;
  left: 6px;
  display: flex;
  align-items: center;
  justify-content: center;
  width: 18px;
  height: 18px;
  border: 1px solid rgba(34, 227, 205, 0.6);
  color: transparent;
}

.tile:not(.tile--off) .tile__check {
  background: var(--teal);
  border-color: var(--teal);
  color: #06121a;
}

.tile__star {
  position: absolute;
  top: 5px;
  right: 5px;
  display: flex;
  align-items: center;
  justify-content: center;
  width: 20px;
  height: 20px;
  color: rgba(255, 255, 255, 0.25);
  transition: color 0.15s ease;
}

.tile__star:hover {
  color: #ffd166;
}

.tile__star--on {
  color: #ffd166;
}

.tile__badge {
  position: absolute;
  top: 6px;
  left: 28px;
  padding: 0 5px;
  background: var(--red);
  color: #fff;
  font-size: 10px;
  line-height: 16px;
}

.tile__used {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  padding: 1px 0;
  background: rgba(255, 70, 85, 0.85);
  color: #fff;
  font-size: 10px;
  letter-spacing: 1px;
  text-align: center;
}

.empty {
  margin: 24px 0;
  color: var(--text-2);
  text-align: center;
}

.foot-note {
  color: var(--text-2);
  font-size: 12px;
  letter-spacing: 1px;
}
</style>
