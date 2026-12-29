<script setup lang="ts">
import { computed } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import type { PickMode } from '@/types'

const session = useSessionStore()

const MODE_LABEL: Record<PickMode, string> = {
  spin: '旋转选人',
  triple: '三连锁定',
  dice: '摇骰选人',
  flip: '翻卡选人',
  radar: '雷达锁定'
}

const records = computed(() => [...session.state.history].reverse())

function formatTime(ts: number): string {
  const d = new Date(ts)
  const pad = (n: number): string => String(n).padStart(2, '0')
  return `${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`
}
</script>

<template>
  <div class="modal-backdrop" @click.self="session.closeModal()">
    <div class="modal">
      <header class="modal__head">
        <div class="modal__title">
          <Icon name="history" :size="20" />
          选人记录
          <small>共 {{ records.length }} 局 · 重置本轮不会清空记录</small>
        </div>
        <button class="modal__close" title="关闭（ESC）" @click="session.closeModal()">
          <Icon name="close" :size="18" />
        </button>
      </header>

      <div class="modal__body">
        <p v-if="records.length === 0" class="empty">还没有选人记录，按 SPACE 开始第一局。</p>

        <table v-else class="table">
          <thead>
            <tr>
              <th>局数</th>
              <th>特工</th>
              <th>模式</th>
              <th>时间</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(record, index) in records" :key="`${record.timestamp}-${index}`">
              <td class="num">第 {{ String(records.length - index).padStart(2, '0') }} 局</td>
              <td>
                <div class="agent">
                  <img
                    v-if="session.agentMap[record.agentId]"
                    :src="session.agentMap[record.agentId].avatar"
                    :alt="session.agentMap[record.agentId].nameZh"
                  />
                  <span class="agent__name">
                    {{ session.agentMap[record.agentId]?.nameZh ?? record.agentId }}
                  </span>
                  <span class="agent__en num">
                    {{ session.agentMap[record.agentId]?.nameEn ?? '' }}
                  </span>
                </div>
              </td>
              <td>
                <span class="mode">{{ MODE_LABEL[record.mode] }}</span>
              </td>
              <td class="num time">{{ formatTime(record.timestamp) }}</td>
            </tr>
          </tbody>
        </table>
      </div>

      <footer class="modal__foot">
        <button
          class="btn--ghost btn--danger"
          :disabled="records.length === 0"
          @click="session.clearHistory()"
        >
          <Icon name="trash" :size="16" />
          <span>清空记录</span>
        </button>
        <button class="btn--ghost" @click="session.closeModal()">
          <span>关闭</span>
        </button>
      </footer>
    </div>
  </div>
</template>

<style scoped>
.empty {
  margin: 28px 0;
  color: var(--text-2);
  text-align: center;
  letter-spacing: 1px;
}

.table {
  width: 100%;
  border-collapse: collapse;
  font-size: 13px;
}

.table th {
  position: sticky;
  top: 0;
  padding: 8px 10px;
  background: #0e1826;
  border-bottom: 1px solid var(--line-2);
  color: var(--text-3);
  font-weight: 400;
  letter-spacing: 1px;
  text-align: left;
}

.table td {
  padding: 7px 10px;
  border-bottom: 1px solid var(--line);
  color: var(--text);
}

.table tbody tr:hover {
  background: rgba(255, 255, 255, 0.03);
}

.agent {
  display: flex;
  align-items: center;
  gap: 10px;
}

.agent img {
  width: 30px;
  height: 30px;
  border-radius: 50%;
  object-fit: cover;
  background: #0a111a;
}

.agent__name {
  font-weight: 700;
  letter-spacing: 1px;
}

.agent__en {
  color: var(--text-3);
  font-size: 12px;
  letter-spacing: 1px;
}

.mode {
  display: inline-block;
  padding: 1px 8px;
  border: 1px solid var(--line-2);
  color: var(--text-2);
  font-size: 12px;
  letter-spacing: 1px;
}

.time {
  color: var(--text-2);
}
</style>
