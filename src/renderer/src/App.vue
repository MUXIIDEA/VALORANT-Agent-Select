<script setup lang="ts">
import { onBeforeUnmount, onMounted } from 'vue'
import TitleBar from '@/components/TitleBar.vue'
import ResultPanel from '@/components/ResultPanel.vue'
import ToastStack from '@/components/ToastStack.vue'
import SpinWheel from '@/components/modes/SpinWheel.vue'
import TripleLock from '@/components/modes/TripleLock.vue'
import DiceRoll from '@/components/modes/DiceRoll.vue'
import CardFlip from '@/components/modes/CardFlip.vue'
import RadarLock from '@/components/modes/RadarLock.vue'
import HistoryModal from '@/components/modals/HistoryModal.vue'
import PoolModal from '@/components/modals/PoolModal.vue'
import HelpModal from '@/components/modals/HelpModal.vue'
import SettingsModal from '@/components/modals/SettingsModal.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'

const session = useSessionStore()
const settings = useSettingsStore()

function onKeydown(event: KeyboardEvent): void {
  if (event.code === 'Escape') {
    if (session.modal) session.closeModal()
    return
  }
  if (event.code !== 'Space') return
  if (session.modal) return // 弹窗打开时不拦截，保留输入控件的默认行为
  event.preventDefault()
  if (event.repeat) return
  session.trigger('space')
}

/** 阻止按钮在松开空格时被「点击」，避免与抽人快捷键打架 */
function onKeyup(event: KeyboardEvent): void {
  if (event.code === 'Space' && !session.modal) event.preventDefault()
}

onMounted(() => {
  window.addEventListener('keydown', onKeydown)
  window.addEventListener('keyup', onKeyup)
  void settings.syncDesktop()
  window.desktop?.onGlobalPick(() => session.trigger('space'))
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKeydown)
  window.removeEventListener('keyup', onKeyup)
})
</script>

<template>
  <div class="app">
    <TitleBar />

    <div class="app__body">
      <main class="stage">
        <SpinWheel v-if="session.mode === 'spin'" />
        <TripleLock v-else-if="session.mode === 'triple'" />
        <DiceRoll v-else-if="session.mode === 'dice'" />
        <CardFlip v-else-if="session.mode === 'flip'" />
        <RadarLock v-else-if="session.mode === 'radar'" />
      </main>

      <ResultPanel />
    </div>

    <ToastStack />

    <HistoryModal v-if="session.modal === 'history'" />
    <PoolModal v-if="session.modal === 'pool'" />
    <HelpModal v-if="session.modal === 'help'" />
    <SettingsModal v-if="session.modal === 'settings'" />
  </div>
</template>

<style scoped>
.app {
  position: relative;
  display: flex;
  flex-direction: column;
  height: 100%;
  background:
    radial-gradient(900px 520px at 16% 10%, rgba(30, 56, 84, 0.6), transparent 62%),
    radial-gradient(760px 520px at 88% 104%, rgba(72, 46, 97, 0.38), transparent 60%),
    linear-gradient(180deg, #0c1623 0%, #080f18 100%);
}

/* 斜向细线纹理（参考图左侧的暗纹） */
.app::after {
  content: '';
  position: absolute;
  inset: 0;
  pointer-events: none;
  background: repeating-linear-gradient(
    118deg,
    rgba(255, 255, 255, 0.02) 0,
    rgba(255, 255, 255, 0.02) 1px,
    transparent 1px,
    transparent 52px
  );
}

.app__body {
  position: relative;
  z-index: 1;
  flex: 1;
  min-height: 0;
  display: flex;
}

.stage {
  position: relative;
  flex: 1;
  min-width: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 16px 20px 20px;
  container-type: size;
}
</style>
