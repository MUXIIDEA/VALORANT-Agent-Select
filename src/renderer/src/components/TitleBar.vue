<script setup lang="ts">
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'
import type { PickMode } from '@/types'

const session = useSessionStore()
const settings = useSettingsStore()

const MODES: { id: PickMode; label: string; icon: string }[] = [
  { id: 'spin', label: '旋转选人', icon: 'spin' },
  { id: 'triple', label: '三连锁定', icon: 'triple' },
  { id: 'dice', label: '摇骰选人', icon: 'dice' },
  { id: 'flip', label: '翻卡选人', icon: 'cards' },
  { id: 'radar', label: '雷达锁定', icon: 'radar' }
]

function toggleMute(): void {
  settings.settings.muted = !settings.settings.muted
}
</script>

<template>
  <header class="titlebar">
    <nav class="tabs">
      <button
        v-for="m in MODES"
        :key="m.id"
        class="tab"
        :class="{ 'tab--active': session.mode === m.id }"
        :disabled="session.busy"
        :title="`${m.label}${session.busy ? '（动画进行中）' : ''}`"
        @click="session.setMode(m.id)"
      >
        <Icon :name="m.icon" :size="17" />
        <span>{{ m.label }}</span>
      </button>
    </nav>

    <div class="tools">
      <button class="tbtn" title="英雄池：启用 / 禁用特工" @click="session.openModal('pool')">
        <Icon name="grid" :size="17" />
        <span>英雄池</span>
      </button>
      <span class="tbtn__sep" />
      <button
        class="tbtn"
        :class="{ 'tbtn--on': settings.settings.alwaysOnTop }"
        :title="settings.settings.alwaysOnTop ? '窗口置顶：开' : '窗口置顶：关'"
        @click="settings.setAlwaysOnTop(!settings.settings.alwaysOnTop)"
      >
        <Icon name="pin" :size="17" />
      </button>
      <button
        class="tbtn"
        :class="{ 'tbtn--on': !settings.settings.muted }"
        :title="settings.settings.muted ? '音效：关' : '音效：开'"
        @click="toggleMute"
      >
        <Icon :name="settings.settings.muted ? 'speakerMute' : 'speaker'" :size="17" />
      </button>
      <button class="tbtn" title="全屏" @click="settings.toggleFullScreen()">
        <Icon name="expand" :size="17" />
      </button>
      <span class="tbtn__sep" />
      <button class="tbtn" title="使用说明" @click="session.openModal('help')">
        <Icon name="help" :size="17" />
        <span>使用说明</span>
      </button>
      <button class="tbtn" title="设置" @click="session.openModal('settings')">
        <Icon name="settings" :size="17" />
      </button>
    </div>
  </header>
</template>

<style scoped>
.titlebar {
  position: relative;
  z-index: 5;
  display: flex;
  align-items: center;
  justify-content: space-between;
  height: var(--title-h);
  /* 右侧留出系统窗口按钮（最小化 / 最大化 / 关闭）的宽度 */
  padding: 0 142px 0 6px;
  background: linear-gradient(180deg, #111b28 0%, #0b131d 100%);
  border-bottom: 1px solid var(--line);
  -webkit-app-region: drag;
}

.tabs {
  display: flex;
  align-items: stretch;
  height: 100%;
  gap: 2px;
  -webkit-app-region: no-drag;
}

.tab {
  position: relative;
  display: flex;
  align-items: center;
  gap: 8px;
  height: 100%;
  padding: 0 15px;
  color: var(--text-2);
  font-size: 14px;
  letter-spacing: 1px;
  transition: color 0.15s ease, background 0.15s ease;
}

.tab:hover:not(:disabled) {
  color: #fff;
  background: rgba(255, 255, 255, 0.04);
}

.tab--active {
  color: #fff;
  background: rgba(255, 255, 255, 0.05);
}

.tab--active::after {
  content: '';
  position: absolute;
  left: 0;
  right: 0;
  bottom: 0;
  height: 2px;
  background: var(--red);
}

.tab:disabled {
  opacity: 0.55;
}

.tools {
  display: flex;
  align-items: center;
  gap: 2px;
  -webkit-app-region: no-drag;
}

.tbtn {
  display: flex;
  align-items: center;
  gap: 6px;
  height: 30px;
  padding: 0 9px;
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
  border-radius: 2px;
  transition: color 0.15s ease, background 0.15s ease;
}

.tbtn:hover {
  color: #fff;
  background: rgba(255, 255, 255, 0.07);
}

.tbtn--on {
  color: var(--teal);
}

.tbtn__sep {
  width: 1px;
  height: 16px;
  margin: 0 5px;
  background: var(--line-2);
}
</style>
