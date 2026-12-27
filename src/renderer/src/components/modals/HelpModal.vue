<script setup lang="ts">
import Icon from '@/components/Icon.vue'
import { useSessionStore } from '@/stores/session'

const session = useSessionStore()

const MODES = [
  {
    icon: 'spin',
    name: '旋转选人',
    desc: '等分扇区转盘，指针慢慢逼近。动画 2.6~3.2 秒，指针停下的扇区就是本局特工。'
  },
  {
    icon: 'triple',
    name: '三连锁定',
    desc: '一次性抽出 3 位候选依次闪现，前 2 位划掉淘汰，第 3 位锁定。只有第 3 位计入已用与记录。'
  },
  {
    icon: 'dice',
    name: '摇骰选人',
    desc: '骰子六个面都是可用特工头像，多轴翻滚后正面停住；两侧名单同步减速停在同一个名字。'
  },
  {
    icon: 'cards',
    name: '翻卡选人',
    desc: '卡阵洗牌后背面朝上。按 SPACE 随机翻一张，或直接点选任意卡背；卡阵与已翻状态重启后仍保留。'
  },
  {
    icon: 'radar',
    name: '雷达锁定',
    desc: '广域扫描 → 收窄到 3~5 个候选点 → 收束到目标点并红框 LOCKED，约 3 秒。'
  }
]
</script>

<template>
  <div class="modal-backdrop" @click.self="session.closeModal()">
    <div class="modal">
      <header class="modal__head">
        <div class="modal__title">
          <Icon name="help" :size="20" />
          使用说明
          <small>五种模式共用同一个轮次池，切换模式不会重复抽人</small>
        </div>
        <button class="modal__close" title="关闭（ESC）" @click="session.closeModal()">
          <Icon name="close" :size="18" />
        </button>
      </header>

      <div class="modal__body help">
        <section>
          <h3>快捷操作</h3>
          <ul class="keys">
            <li><kbd class="kbd">SPACE</kbd><span>下一局选人（窗口聚焦时生效）</span></li>
            <li><kbd class="kbd">ESC</kbd><span>关闭弹窗</span></li>
            <li><kbd class="kbd">F11</kbd><span>系统全屏</span></li>
            <li>
              <span class="key-plain">点击中央 V 标 / 模式按钮</span>
              <span>与 SPACE 等效，鼠标操作保底</span>
            </li>
          </ul>
        </section>

        <section>
          <h3>五种选人模式</h3>
          <ul class="modes">
            <li v-for="m in MODES" :key="m.name">
              <Icon :name="m.icon" :size="18" />
              <div>
                <b>{{ m.name }}</b>
                <p>{{ m.desc }}</p>
              </div>
            </li>
          </ul>
        </section>

        <section>
          <h3>轮次规则</h3>
          <ul class="plain">
            <li>每局抽一位，抽中后从本轮池移除；「剩余英雄 X / N」中 N 为本轮启用总数。</li>
            <li>五模式共享已用池：旋转抽 3 次 → 切雷达再抽 2 次，结果互不重复。</li>
            <li>「重置本轮」恢复全部已启用特工并重新洗牌；选人记录保留。</li>
            <li>在「英雄池」里可以禁用不想玩的特工、按定位筛选、给常玩特工加星标。</li>
          </ul>
        </section>

        <section>
          <h3>直播提示</h3>
          <ul class="plain">
            <li>窗口默认置顶；若被全屏游戏覆盖，可在「设置」里重新开启置顶或改用 OBS 窗口采集。</li>
            <li>游戏全屏时 SPACE 不会传到本窗口，请改用「设置 → 全局热键」（如 F8 / Alt+Space）。</li>
            <li>本程序是独立窗口，不读取游戏进程、内存与文件，不做任何自动锁英雄操作。</li>
          </ul>
        </section>
      </div>

      <footer class="modal__foot">
        <span class="foot-note">数据与配置保存在本机，程序离线可用</span>
        <button class="btn--ghost" @click="session.closeModal()">
          <span>知道了</span>
        </button>
      </footer>
    </div>
  </div>
</template>

<style scoped>
.help {
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.help h3 {
  margin: 0 0 8px;
  padding-left: 10px;
  border-left: 3px solid var(--red);
  font-size: 14px;
  font-weight: 900;
  letter-spacing: 2px;
}

.keys,
.plain,
.modes {
  margin: 0;
  padding: 0;
  list-style: none;
  display: flex;
  flex-direction: column;
  gap: 8px;
  color: var(--text-2);
  font-size: 13px;
  line-height: 1.7;
}

.keys li {
  display: flex;
  align-items: center;
  gap: 12px;
}

.key-plain {
  display: inline-block;
  min-width: 62px;
  padding: 1px 8px;
  border: 1px solid var(--line-2);
  font-size: 12px;
  text-align: center;
}

.plain li {
  position: relative;
  padding-left: 14px;
}

.plain li::before {
  content: '';
  position: absolute;
  left: 2px;
  top: 0.72em;
  width: 5px;
  height: 5px;
  background: var(--teal);
  transform: rotate(45deg);
}

.modes li {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  color: var(--teal);
}

.modes b {
  color: var(--text);
  font-size: 14px;
  letter-spacing: 1px;
}

.modes p {
  margin: 2px 0 0;
  color: var(--text-2);
}

.foot-note {
  color: var(--text-3);
  font-size: 12px;
}
</style>
