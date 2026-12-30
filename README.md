<p align="center">
  <img src="docs/assets/banner.svg" alt="VALORANT Agent Select" width="100%" />
</p>

<p align="center">
  <strong>把「选人」本身，变成节目效果。</strong><br/>
  《无畏契约》直播特工随机选人器 —— 五种可视化玩法、轮次不重复、空格一键抽人，桌面置顶 + 手机第二屏，离线可用。
</p>

<p align="center">
  <a href="https://github.com/MUXIIDEA/VALORANT-Agent-Select/releases"><img alt="Release" src="https://img.shields.io/github/v/release/MUXIIDEA/VALORANT-Agent-Select?style=flat-square&color=FF4655&label=Release" /></a>
  <a href="https://github.com/MUXIIDEA/VALORANT-Agent-Select/stargazers"><img alt="Stars" src="https://img.shields.io/github/stars/MUXIIDEA/VALORANT-Agent-Select?style=flat-square&color=FF4655" /></a>
  <img alt="Electron" src="https://img.shields.io/badge/Electron-45-0F1923?style=flat-square&logo=electron&logoColor=white" />
  <img alt="Vue 3" src="https://img.shields.io/badge/Vue-3-0F1923?style=flat-square&logo=vuedotjs&logoColor=4FC08D" />
  <img alt="TypeScript" src="https://img.shields.io/badge/TypeScript-6-0F1923?style=flat-square&logo=typescript&logoColor=3178C6" />
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-mobile-0F1923?style=flat-square&logo=flutter&logoColor=02569B" />
  <img alt="Platform" src="https://img.shields.io/badge/Windows%20%7C%20Android-0F1923?style=flat-square" />
</p>

<p align="center">
  <a href="https://github.com/MUXIIDEA/VALORANT-Agent-Select/releases/tag/v1.0.1"><strong>⬇ 下载 v1.0.1（Windows exe + Android APK 双端）</strong></a>
  &nbsp;·&nbsp; <a href="#2-功能特性">功能特性</a>
  &nbsp;·&nbsp; <a href="#5-快速开始">快速开始</a>
  &nbsp;·&nbsp; <a href="#10-手机版flutterandroid">手机版</a>
  &nbsp;·&nbsp; <a href="#9-常见问题">常见问题</a>
</p>

> 手机版修复横屏与平板布局、双端修复历史记录序号错乱（v1.0.1）。

---

## 1. 项目定位

面向《无畏契约》主播直播排位 / 水友赛的**置顶桌面小工具**：每局开始前用转盘、三连锁定、摇骰、翻卡、雷达锁定五种玩法决定本局特工，把「选人」本身变成节目效果。

**安全边界（重要）**

- 纯独立桌面程序，**不接触游戏进程、内存与文件**，不自动锁定英雄、不自动进游戏，无外挂嫌疑。
- 不联网校验账号、不查战绩、不做弹幕机器人；所有资源随包打包，断网可正常运行。
- 英雄头像、立绘与 VALORANT 标识来自 `valorant-api.com` 官方公开素材，版权归 Riot Games / 腾讯所有。个人直播自用风险较低；**公开分发或商业化前请替换为自绘素材或取得授权**。

需求来源：《VALORANT 直播特工随机选人器 · 软件需求报告》（v1.1，2026-12-27）。

---

## 2. 功能特性

| 功能 | 说明 |
| --- | --- |
| 五种选人模式 | 旋转选人（默认）、三连锁定、摇骰选人、翻卡选人、雷达锁定；共享同一轮次池，切换模式不重置 |
| 轮次不重复 | 抽中即从可用池移除，显示「剩余英雄 X/N」与「第 XX 局」；抽完提示重置本轮 |
| 快捷键 | 窗口内 `SPACE` 一键抽人；支持可选全局热键（F8/F9/F10/F11/Alt+Space/Ctrl+Alt+P/Ctrl+Shift+P，刻意不提供纯 Space 以免抢游戏跳跃键） |
| 直播适配 | `alwaysOnTop` + `screen-saver` 层级置顶、自绘深色标题栏、可拖动缩放、全屏、最小化、单实例 |
| 英雄池管理 | 30 位国服译名特工，支持单个启用/禁用、按定位筛选、常选收藏、新特工标记 |
| 记录与设置 | 选人历史（局数/时间/特工/模式）可清空；音量、静音、动效强度、置顶、全局热键配置持久化 |
| 音效 | WebAudio 实时合成（咔哒、闪现升调、锁定、开奖、骰子碰撞、翻卡、雷达滴答），无音频文件依赖 |
| 启动自检 | 设置 `VAP_SMOKE=1` 与 `VAP_SMOKE_LOG` 可让打包产物无窗口启动并输出关键节点校验结果 |

---

## 3. 技术栈与环境

| 层次 | 技术 |
| --- | --- |
| 桌面壳 | Electron 45（Main + Preload，`contextIsolation: true`、`nodeIntegration: false`） |
| 渲染层 | Vue 3 + TypeScript + Pinia |
| 构建 | electron-vite 6 + Vite 8 + electron-builder 26 |
| 测试 | Vitest 5（单元测试）+ `scripts/smoke.cjs`（Electron 真机冒烟） |
| 资源 | Canvas 2D 绘制转盘 / 雷达 / 骰子；CSS 3D 翻卡；WebAudio 合成音效 |
| 系统 | Windows 10/11 x64；Node.js 20+；npm（仓库自带 `.npmrc` 指向 npmmirror 国内镜像） |

---

## 4. 目录结构

```text
valorant-agent-picker/
├─ build/                        # 应用图标（icon.ico / icon.png）
├─ scripts/
│  ├─ fetch-assets.py            # 从 valorant-api.com 拉取素材并生成 agents.json
│  ├─ make-icon.py               # 生成应用图标
│  └─ smoke.cjs                  # Electron 端到端冒烟测试 + 截图导出
├─ src/
│  ├─ main/index.ts              # 主进程：窗口、置顶、全局热键、IPC、配置、自检
│  ├─ preload/index.ts           # contextBridge 白名单 API（window.desktop）
│  └─ renderer/
│     ├─ index.html
│     ├─ public/assets/          # avatars/ 与 splashes/（30 位特工 PNG）
│     └─ src/
│        ├─ App.vue              # 根布局与 SPACE / ESC 键盘事件
│        ├─ main.ts              # Vue 挂载入口
│        ├─ types.ts             # Agent / SessionState / PendingPick / DesktopApi 等类型
│        ├─ data/agents.json     # 30 位特工静态数据（新增特工只改此文件）
│        ├─ engine/
│        │  ├─ random.ts         # crypto.getRandomValues + 拒绝采样无偏随机、洗牌
│        │  ├─ session.ts        # 轮次池纯函数状态机与抽人计划
│        │  ├─ wheelMath.ts      # 转盘角度数学（纯函数，单测覆盖）
│        │  ├─ anim.ts           # requestAnimationFrame 逐帧动画封装
│        │  └─ audio.ts          # WebAudio 合成音效引擎
│        ├─ stores/
│        │  ├─ session.ts        # Pinia 轮次状态、busy 重入保护、localStorage 持久化
│        │  └─ settings.ts       # Pinia 设置与桌面能力同步
│        ├─ components/
│        │  ├─ TitleBar.vue / ResultPanel.vue / Icon.vue / ToastStack.vue
│        │  ├─ modes/            # SpinWheel / TripleLock / DiceRoll / CardFlip / RadarLock
│        │  └─ modals/           # History / Pool / Help / Settings
│        └─ styles/theme.css
├─ tests/                        # random / session / wheelMath 单元测试
├─ mobile/                       # 手机版 Flutter 工程（见 mobile/README.md）
│  ├─ app-release.apk            # 最新 Android 侧载安装包
│  └─ lib/                       # 引擎 / 模型 / 状态 / 五种模式舞台
├─ electron.vite.config.ts
├─ electron-builder.yml
├─ package.json
└─ .gitignore                    # 已忽略 node_modules/、out/、release/、scripts/cache/
```

> `release/`、`out/`、`node_modules/`、`scripts/cache/` 均为构建产物或本地缓存，**不纳入版本库**；安装包通过 `npm run package` 本地生成。

---

## 5. 快速开始

```bash
# 安装依赖（.npmrc 已配置国内镜像）
npm install

# 开发调试（Vite 热重载 + Electron，F12 打开 DevTools）
npm run dev

# 构建渲染层与主进程到 out/
npm run build

# 运行单元测试
npm test

# 类型检查
npm run typecheck

# 打包 Windows 安装包（NSIS + portable，输出到 release/）
npm run package
npm run package:portable

# 更新特工数据与官方素材（需 Python 3 + Pillow）
python scripts/fetch-assets.py            # 增量下载
python scripts/fetch-assets.py --refresh  # 强制重新下载
```

Electron 真机冒烟测试（加载 `out/` 产物，模拟五种模式按 SPACE，校验画面/轮次池/历史一致并导出截图）：

```bash
npm run build
env -u ELECTRON_RUN_AS_NODE ./node_modules/electron/dist/electron.exe scripts/smoke.cjs
```

---

## 6. 核心架构设计

### 6.1 进程分层与安全 IPC

```text
Electron Main (src/main/index.ts)
 ├─ WindowManager：隐藏标题栏 + titleBarOverlay、置顶 screen-saver、窗口位置记忆与越界校正
 ├─ ShortcutManager：白名单全局热键注册，触发时发送 'hotkey:pick'
 ├─ ConfigStore：%APPDATA%/…/config.json（bounds / maximized / alwaysOnTop / globalHotkey）
 └─ ipcMain：app:info / config:get / win:alwaysOnTop / win:fullscreen / win:minimize 等
                    │ contextBridge 白名单（src/preload/index.ts → window.desktop）
                    ▼
Renderer (Vue 3 + Pinia)
 ├─ App.vue：SPACE 抽人、ESC 关弹窗、订阅全局热键
 ├─ stores/session.ts：轮次池、busy 锁、待执行抽人计划 pending、localStorage 持久化
 ├─ stores/settings.ts：音量/静音/动效强度/置顶/热键
 ├─ engine/*：纯函数随机、状态机、角度数学、动画、音效
 └─ components/modes/*：五种模式的画面表现
```

主进程只负责 OS 能力，业务逻辑全在渲染进程，便于以后复用到网页 / OBS 浏览器源。禁止打开新窗口与外部跳转，仅允许 `https://` 链接交由系统浏览器打开。

### 6.2 五模式统一契约

1. **共享可用池**：`available = enabledIds - usedIds`，由 `stores/session.ts` 的 `trigger()` 统一计算，五种模式只读不写。
2. **先定结果再演动画**：`planPick()` 在动画开始前用 `crypto.getRandomValues` 确定 `targetId`（及三连锁定的 `candidates`），动画只负责把画面收敛到该结果，禁止停下后改结果。
3. **唯一收尾入口**：动画结束后调用 `session.finish()` → `commitPick()`，写 `history`、加入 `usedIds`、更新 `lastPickId` 与「剩余英雄 / 第 XX 局」。
4. **重入保护**：`busy = true` 期间屏蔽 SPACE、按钮、模式切换与弹窗打开；异常中止走 `abort()`，不产生记录。
5. **切换模式不重置**：跨模式连续抽人互不重复；只有「重置本轮」清空 `usedIds` 并重新洗牌 `flipBoard`，历史记录保留。
6. **空池保护**：启用池为空或本轮抽完时禁用抽人并给出提示音与 Toast。

### 6.3 无偏随机与角度数学

- `engine/random.ts`：`crypto.getRandomValues` + 拒绝采样消除取模偏差；Fisher-Yates 洗牌与无放回抽样均基于该实现。
- `engine/wheelMath.ts`：约定 0° 为正上方、顺时针为正，指针固定 0°；第 `i` 个扇区中心角 `(i + 0.5) * (360 / n)`，目标旋转角 `360 - center (mod 360)` 再叠加 4~6 圈。`indexAtPointer()` 与绘制共用同一套角度定义，`planSpin()` 保证落点扇区恒等于结果。`tests/wheelMath.spec.ts` 用 1000 次随机旋转校验一致性。
- `engine/session.ts`：纯函数实现 `createSessionState / availableIds / commitPick / resetRound / setEnabledIds / reconcileFlipBoard / planPick`，`reconcileFlipBoard()` 保证启用池变化时未翻开的卡不乱跳。

### 6.4 持久化

| 存储 | 键 | 内容 |
| --- | --- | --- |
| 主进程 `config.json`（userData 目录） | — | 窗口位置/大小、最大化、置顶、全局热键；损坏时自动回退默认值 |
| 渲染进程 `localStorage` | `vap.session.v1` | 模式、启用池、已用池、历史、翻卡卡阵、常选、当前展示特工；读取时 `sanitize()` 过滤非法 ID |
| 渲染进程 `localStorage` | `vap.settings.v1` | 静音、音量、动效强度（减弱模式动画时长减半）、置顶、全局热键 |

---

## 7. 五种模式实现要点

| 模式 | 组件 | 动画时长（完整动效） | 关键实现 |
| --- | --- | --- | --- |
| 旋转选人 `spin` | `SpinWheel.vue` | 2600~3200ms + 200ms 定格 | Canvas 按 `enabledIds` 等分扇区，已用扇区置灰打勾；`easeOutQuart` 缓动；`boundariesCrossed()` 触发咔哒音效；`N=1` 缩短至 700ms |
| 三连锁定 `triple` | `TripleLock.vue` | 约 1.8~2s | 无放回抽 3 个候选，前两个闪现后淘汰、第三个 `LOCKED`；**仅第 3 个计入 `usedIds` 与历史**；池内不足 3 人时取 `min(3, N)` |
| 摇骰选人 `dice` | `DiceRoll.vue` | 2100ms + 320ms 定格 | 先定目标，骰面/滚动名单只来自可用池；多轴翻滚 + 高速面值切换后减速收敛；池较大时提供可读性降级显示 |
| 翻卡选人 `flip` | `CardFlip.vue` | 520ms | `flipBoard` 洗牌铺阵；SPACE 翻随机背面卡或鼠标点选指定卡；3D Y 轴翻转；卡阵顺序与已翻状态持久化 |
| 雷达锁定 `radar` | `RadarLock.vue` | 3000ms + 420/350ms 节奏停顿 | 同心圆刻度 + 扫描线，头像点按 `agentId` 哈希固定分布；广域扫描 → 候选圈收窄 → 目标点红框 `LOCKED` |

---

## 8. 测试与验收

- **单元测试**：`tests/random.spec.ts`（无偏随机/洗牌）、`tests/session.spec.ts`（30 次不重复、跨模式连续、三连锁定、重置、卡阵对齐、收藏）、`tests/wheelMath.spec.ts`（角度对齐与 1000 次随机落点）。当前 **3 个测试文件、21 个用例全部通过**。
- **冒烟测试**：`scripts/smoke.cjs` 以隐藏窗口真实加载 Electron 构建产物，模拟五种模式抽人并校验「画面结果 / 轮次池 / 历史记录」一致，截图输出到 `scripts/cache/`（该目录已忽略）。
- **打包自检**：`VAP_SMOKE=1` 启动时不显示窗口，校验 5 个模式标签、转盘 Canvas、结果面板、`window.desktop` 注入，结果写入 `VAP_SMOKE_LOG` 后退出。
- **直播实测建议**：OBS 窗口捕获 / 浏览器源画面完整；全屏游戏下置顶与全局热键可用；连续挂机 8 小时无崩溃与内存持续增长。

---

## 9. 常见问题

| 问题 | 说明 / 处理 |
| --- | --- |
| 全屏游戏里全局热键不生效 | 独占输入可能拦截 `globalShortcut`；默认以窗口内 `SPACE` + 点击按钮为主，可在设置中选 F8/F9/F10/F11 等白名单组合，必要时以管理员运行或绑定 OBS 热键 |
| 全屏游戏覆盖置顶窗口 | 已使用 `setAlwaysOnTop(true, 'screen-saver')`；若仍被覆盖，可改用 OBS 浏览器源采集画面 |
| 新特工上线后名单未更新 | 运行 `python scripts/fetch-assets.py`（或 `--refresh`）重新拉取 `valorant-api.com` 数据，生成 `agents.json` 与头像/立绘，无需改业务代码 |
| 配置异常导致启动失败 | 主进程 `config.json` 与渲染层 `localStorage` 均有 try/catch + 数据清洗，损坏时回退默认值 |
| 杀毒软件误报 | electron-builder 未签名应用可能被误报；自用可添加信任，正式分发建议代码签名 |

---

## 10. 手机版（Flutter，Android）

`mobile/` 是桌面版的移动端延伸，共享同一份特工数据与轮次池规则，五种模式（转盘 / 三连锁定 / 摇骰 / 翻卡 / 雷达锁定）全部实现；针对触屏重新设计交互，并加入触觉反馈与屏幕常亮。

- 安装包：[v1.0.1 Release 中的 Android APK](https://github.com/MUXIIDEA/VALORANT-Agent-Select/releases/download/v1.0.1/VALORANT-Agent-Select-mobile-v1.0.1.apk)（53.2 MB，debug 密钥签名，仅供侧载自用）；仓库内亦保留一份 [`mobile/app-release.apk`](https://github.com/MUXIIDEA/VALORANT-Agent-Select/blob/main/mobile/app-release.apk)
- 环境、镜像、构建与素材同步见 [`mobile/README.md`](mobile/README.md)，需求说明见 [`VALORANT直播选人器_手机版Flutter需求报告.md`](VALORANT直播选人器_手机版Flutter需求报告.md)。
- 手机端无法在游戏之上悬浮，定位为「第二屏 / 分屏 / 房管配置 / 自用」；零运行时权限、100% 离线。

---

## 11. 许可证与声明

项目代码采用 MIT 许可；**游戏素材（头像、立绘、标识）版权归 Riot Games / 腾讯所有，不包含在代码许可范围内**，仅供个人学习与直播自用参考。本项目为独立工具，与 Riot Games 无任何官方关联。
