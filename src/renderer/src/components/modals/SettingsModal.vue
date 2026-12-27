<script setup lang="ts">
import { onMounted, ref } from 'vue'
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'
import { useSettingsStore } from '@/stores/settings'

const session = useSessionStore()
const settings = useSettingsStore()

const HOTKEYS = [
  { value: '', label: '不启用（仅窗口聚焦时 SPACE 有效）' },
  { value: 'F8', label: 'F8' },
  { value: 'F9', label: 'F9' },
  { value: 'F10', label: 'F10' },
  { value: 'F11', label: 'F11' },
  { value: 'Alt+Space', label: 'Alt + Space' },
  { value: 'Ctrl+Alt+P', label: 'Ctrl + Alt + P' },
  { value: 'Ctrl+Shift+P', label: 'Ctrl + Shift + P' }
]

const version = ref('')
const hotkeyNote = ref('')

onMounted(async () => {
  const info = await window.desktop?.getAppInfo()
  if (info) version.value = `v${info.version}`
})

async function onHotkeyChange(event: Event): Promise<void> {
  const value = (event.target as HTMLSelectElement).value
  const error = await settings.setGlobalHotkey(value || null)
  hotkeyNote.value = error ? `设置失败：${error}` : value ? `已注册全局热键 ${value}` : '已关闭全局热键'
}
</script>

<template>
  <div class="modal-backdrop" @click.self="session.closeModal()">
    <div class="modal modal--narrow">
      <header class="modal__head">
        <div class="modal__title">
          <Icon name="settings" :size="20" />
          设置
          <small>{{ version }}</small>
        </div>
        <button class="modal__close" title="关闭（ESC）" @click="session.closeModal()">
          <Icon name="close" :size="18" />
        </button>
      </header>

      <div class="modal__body rows">
        <div class="row">
          <div class="row__label">
            <b>音效</b>
            <span>转动咔哒声、锁定与揭晓音效</span>
          </div>
          <div class="row__control">
            <label class="switch">
              <input v-model="settings.settings.muted" type="checkbox" />
              <span>{{ settings.settings.muted ? '已静音' : '已开启' }}</span>
            </label>
            <input
              v-model.number="settings.settings.volume"
              type="range"
              min="0"
              max="1"
              step="0.05"
              :disabled="settings.settings.muted"
            />
            <span class="num">{{ Math.round(settings.settings.volume * 100) }}%</span>
          </div>
        </div>

        <div class="row">
          <div class="row__label">
            <b>动效强度</b>
            <span>减弱后所有动画时长减半，直播更紧凑</span>
          </div>
          <div class="row__control">
            <div class="seg">
              <button
                class="seg__btn"
                :class="{ 'seg__btn--on': settings.settings.animLevel === 'full' }"
                @click="settings.settings.animLevel = 'full'"
              >
                标准
              </button>
              <button
                class="seg__btn"
                :class="{ 'seg__btn--on': settings.settings.animLevel === 'reduced' }"
                @click="settings.settings.animLevel = 'reduced'"
              >
                减弱
              </button>
            </div>
          </div>
        </div>

        <div class="row">
          <div class="row__label">
            <b>窗口置顶</b>
            <span>始终压在其它窗口之上（全屏独占游戏可能被覆盖）</span>
          </div>
          <div class="row__control">
            <label class="switch">
              <input
                type="checkbox"
                :checked="settings.settings.alwaysOnTop"
                @change="settings.setAlwaysOnTop(($event.target as HTMLInputElement).checked)"
              />
              <span>{{ settings.settings.alwaysOnTop ? '已置顶' : '未置顶' }}</span>
            </label>
          </div>
        </div>

        <div class="row">
          <div class="row__label">
            <b>全局热键</b>
            <span>游戏全屏时用它触发抽人；不提供纯 SPACE，避免抢走游戏里的跳跃键</span>
          </div>
          <div class="row__control">
            <select
              class="select"
              :value="settings.settings.globalHotkey ?? ''"
              @change="onHotkeyChange"
            >
              <option v-for="h in HOTKEYS" :key="h.value" :value="h.value">{{ h.label }}</option>
            </select>
            <span v-if="hotkeyNote" class="note">{{ hotkeyNote }}</span>
          </div>
        </div>

        <div class="disclaimer">
          <p>
            本程序为独立桌面窗口，不读取游戏进程、内存与文件，不执行任何自动锁英雄操作；全部数据与配置保存在本机，断网可用。
          </p>
          <p>
            特工头像与立绘来自 Riot Games 官方公开素材接口，仅供个人直播自用；公开分发或商业使用请自行取得授权。
          </p>
        </div>
      </div>

      <footer class="modal__foot">
        <span class="foot-note">配置自动保存</span>
        <button class="btn--ghost" @click="session.closeModal()">
          <span>完成</span>
        </button>
      </footer>
    </div>
  </div>
</template>

<style scoped>
.modal--narrow {
  width: min(720px, 92vw);
}

.rows {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 20px;
  padding: 12px 0;
  border-bottom: 1px solid var(--line);
}

.row__label b {
  display: block;
  font-size: 14px;
  letter-spacing: 1px;
}

.row__label span {
  color: var(--text-3);
  font-size: 12px;
}

.row__control {
  display: flex;
  align-items: center;
  gap: 10px;
  flex: none;
}

.switch {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  color: var(--text-2);
  font-size: 13px;
  cursor: pointer;
}

.switch input {
  accent-color: var(--teal);
  width: 16px;
  height: 16px;
}

input[type='range'] {
  width: 120px;
  accent-color: var(--teal);
}

.seg {
  display: flex;
  border: 1px solid var(--line-2);
}

.seg__btn {
  height: 30px;
  padding: 0 16px;
  color: var(--text-2);
  font-size: 13px;
  letter-spacing: 1px;
}

.seg__btn--on {
  background: var(--teal);
  color: #06121a;
  font-weight: 700;
}

.select {
  height: 32px;
  padding: 0 10px;
  background: #0e1826;
  border: 1px solid var(--line-2);
  color: var(--text);
  font: inherit;
  font-size: 13px;
}

.note {
  color: var(--teal);
  font-size: 12px;
}

.disclaimer {
  margin-top: 12px;
  padding: 10px 14px;
  border-left: 3px solid var(--teal);
  background: rgba(34, 227, 205, 0.06);
}

.disclaimer p {
  margin: 0;
  color: var(--text-2);
  font-size: 12px;
  line-height: 1.8;
}

.foot-note {
  color: var(--text-3);
  font-size: 12px;
}
</style>
