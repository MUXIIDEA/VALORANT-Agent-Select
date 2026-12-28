# VALORANT 直播特工随机选人器 · 手机版（Flutter）项目需求报告

> 版本：v1.0
> 日期：2026-12-28
> 依据：《VALORANT 直播选人器 · 软件需求报告 v1.1》+ 已交付的 Electron 桌面版实现（`E:\hanghang\valorant-agent-picker`）
> 定位：桌面版的**移动端延伸**。共享同一份特工数据、同一套轮次池规则与同一套配色，交互形态按触屏重新设计
> 说明：文中「待确认」条目需在立项评审时拍板；文中所有「与桌面版一致」的结论均来自已交付代码，而非需求报告的早期设定

---

## 1. 项目概述

### 1.1 为什么要做手机版

| 场景 | 说明 | 桌面版能否覆盖 |
| --- | --- | --- |
| S1 第二屏选人 | 主播 PC 直播时，手机/平板放在桌上作为独立选人屏，镜头可单独拍 | 不能（桌面版只能在一个屏幕上） |
| S2 手游直播 | 《无畏契约》手游直播时用手机分屏/小窗跑选人器 | 不能 |
| S3 房管远程配置 | 房管在手机上勾选本轮英雄池、查看选人记录 | 不能 |
| S4 水友自用 | 观众自己下载来抽着玩（娱乐向，非直播） | 不能 |

**核心判断**：手机版**不是**桌面版的「缩小版」，而是「同一套规则的另一种交互形态」。桌面版的核心价值是「置顶 + SPACE + OBS 采集」，这三件事在手机上都不成立（手机没有窗口置顶、没有全局热键、无法被 OBS 窗口捕获）。因此手机版必须重新定义主场景与主交互，不能照搬。

### 1.2 与桌面版的关系

| 维度 | 桌面版（已交付） | 手机版（本报告） |
| --- | --- | --- |
| 技术栈 | Electron + Vue 3 + TS + Pinia | Flutter + Dart + Riverpod |
| 触发方式 | SPACE / 点击中央 V 标 | 底部主按钮 / 点击舞台 / 可选摇一摇 |
| 布局 | 左右分栏（左舞台 + 右结果区） | 竖屏上下分栏；横屏/平板左右分栏 |
| 窗口行为 | 置顶、全屏、可缩放、记忆位置 | 沉浸式全屏、屏幕常亮、锁定方向（可选） |
| 采集方式 | OBS 窗口捕获 / 浏览器源 | 手机录屏、投屏、摄像头拍屏 |
| 持久化 | localStorage（key `vap.session.v1` / `vap.settings.v1`） | shared_preferences，**沿用相同 key 与 JSON 结构** |
| 轮次池规则 | `engine/session.ts` 纯函数 | Dart 1:1 移植，规则与常量完全一致 |
| 转盘角度数学 | `engine/wheelMath.ts` 纯函数 | Dart 1:1 移植，同一套公式 |
| 随机源 | `crypto.getRandomValues` + 拒绝采样 | `Random.secure()`（CSPRNG）+ 拒绝采样 |
| 音效 | WebAudio 实时合成 | 离线合成为 WAV 打包，音色参数复用桌面版 |
| 分发 | NSIS 安装包 / 便携版 exe | Android APK 侧载；iOS TestFlight / Ad Hoc |

### 1.3 项目目标

| 目标 | 说明 |
| --- | --- |
| 规则一致 | 与桌面版共享同一份 `agents.json` 与同一套轮次池规则，跨端行为可预期 |
| 拇指可达 | 竖屏单手可完成「抽人」全过程，主按钮在拇指热区 |
| 零权限 | 不申请网络、存储、定位等任何权限；100% 离线 |
| 轻量 | APK 目标 < 40MB；冷启动 < 1.5s；动画 60fps（120Hz 设备跟随刷新率） |
| 可分发 | Android 直接出 APK；iOS 走 TestFlight（**不计划上架应用商店**，原因见第 8 章） |

### 1.4 项目边界（不做的事）

- 不做游戏自动化：不锁英雄、不进游戏、不读游戏数据（与桌面版一致）
- 不申请任何运行时权限（含网络）；不做账号体系
- **不做「游戏内悬浮窗」**：手机系统不允许第三方 App 悬浮在游戏之上（Android 需悬浮窗权限且与游戏兼容性差，iOS 完全不可行）。手机版与游戏只能分屏或小窗
- 不做弹幕/投票互动（二期，需直播平台开放接口）
- 不做 PC 与手机的实时同步（MVP 阶段各自独立轮次池，方案见 5.7）

---

## 2. 用户与使用场景

| 角色 | 设备形态 | 核心诉求 |
| --- | --- | --- |
| 主播（主用户） | 手机竖屏 / 平板横屏 | 单手一键抽人、结果醒目、屏幕不熄灭、不误触 |
| 房管 / 助手 | 手机 | 快速勾选英雄池、按定位筛选、看选人记录 |
| 手游主播 | 手机（分屏 / 小窗） | 分屏下布局不塌、内存占用低、不被系统杀后台 |
| 水友 | 手机 | 安装即用、免费、离线 |

**典型流程**：打开 App → 保持上次的英雄池与模式 → 点底部「下一局选人」→ 2~3 秒动画 → 结果区展示立绘与名字 → 进游戏 → 一局结束回来看「剩余英雄」→ 抽完点「重置本轮」。

---

## 3. 功能需求

### 3.1 功能清单与优先级

标记说明：**沿用**＝与桌面版规则一致；**改造**＝规则不变、交互/实现改变；**新增**＝桌面版没有；**移除**＝手机端不做。

| 编号 | 功能 | 优先级 | 变化 | 说明 |
| --- | --- | --- | --- | --- |
| F-01 | 特工数据库与素材 | P0 | 沿用 | 30 位国服特工，复用桌面版 `agents.json`（version 2026.12）与头像/立绘 |
| F-02 | 旋转选人 | P0 | 改造 | 规则与角度数学不变；Canvas → `CustomPainter`；扇区名字按屏幕尺寸自适应 |
| F-03 | 轮次池与不重复 | P0 | 沿用 | 抽中即移出本轮池，显示「剩余 X/N」与「第 XX 局」 |
| F-04 | 一键抽人 | P0 | 改造 | SPACE → 底部主按钮 + 点击舞台；角标由 `SPACE` 改为点击提示 |
| F-05 | 沉浸式全屏与常亮 | P0 | 改造 | 隐藏状态栏、屏幕常亮、方向锁定（可选）；**移除**置顶/窗口管理 |
| F-06 | 重置本轮 | P0 | 改造 | 规则不变（清空已用、保留历史、重新洗牌）；**新增二次确认**（触屏易误触） |
| F-07 | 选人记录 | P1 | 沿用 | 局数、时间、特工、模式；支持清空（清空也需确认） |
| F-08 | 英雄池筛选与禁用 | P1 | 沿用 | 单个勾选、按定位筛选、「新特工」「常选」分组、全选/反选 |
| F-09 | 三连锁定 | P1 | 沿用 | 无放回抽 3 个候选，仅第 3 个计入已用与历史 |
| F-10 | 摇骰选人 | P1 | 改造 | 规则不变；N>20 时降级为「摇号球 + 滚动名单」 |
| F-11 | 翻卡选人 | P1 | 改造 | 规则与卡阵持久化不变；卡阵列数按屏宽自适应 |
| F-12 | 雷达锁定 | P1 | 沿用 | 三段式收敛，点位按 agentId 哈希固定 |
| F-13 | 音效与动效强度 | P2 | 改造 | 音效改为打包 WAV；保留「减弱动效」（时长减半） |
| F-14 | 使用说明 | P2 | 改造 | 文案重写：去掉快捷键与置顶，改为触屏手势说明 |
| F-15 | 本地持久化 | P1 | 改造 | shared_preferences，沿用桌面版 key 与 JSON 结构 |
| F-16 | 观众互动 | P3 | 沿用 | 二期，不预留接口（避免过度设计） |
| F-17 | 触觉反馈 | P1 | **新增** | tick 轻震、锁定中震、错误双震；可在设置中关闭 |
| F-18 | 摇一摇抽人 | P2 | **新增** | 加速度传感器触发，默认关闭（防误触），设置中开启 |
| F-19 | 横竖屏自适应 | P0 | **新增** | 竖屏上下分栏 / 横屏与平板左右分栏；旋转屏幕不丢状态 |
| F-20 | 跨端同步 | P3 | **新增** | 与 PC 端同步轮次池，需后端或局域网方案；MVP 不做，方案见 5.7 |
| — | 全局热键 / 窗口置顶 / 窗口位置记忆 / OBS 窗口捕获 | — | **移除** | 手机平台不具备对应能力 |

### 3.2 移动端交互重构

| 项目 | 桌面版 | 手机版规格 |
| --- | --- | --- |
| 主触发 | SPACE 或点击中央 V 标 | 底部固定主按钮「下一局选人」（高 ≥ 56dp，拇指热区）；点击舞台（转盘/骰子/雷达）同样触发；翻卡模式点具体卡位 |
| 模式切换 | 顶部模式栏 | 顶部模式栏，横向可滚动，图标 + 文字；动画期间禁止切换（与桌面版一致） |
| 结果展示 | 右侧固定面板 | 竖屏：舞台下方；横屏/平板：右侧固定面板 |
| 重置本轮 | 点击即执行 + toast | 点击 → 确认弹窗（「本轮已抽 6 位，重置后已用清空、历史保留」）→ 执行 |
| 弹窗 | 居中模态 | 底部抽屉（BottomSheet），单手可关闭 |
| 提示 | 顶部 toast | 顶部轻提示（SnackBar），不遮挡主按钮 |
| 误触保护 | 动画中屏蔽 SPACE/按钮/模式切换/弹窗 | 同左，并额外屏蔽：旋转屏幕时的重排（下文 3.5）、摇一摇重复触发 |

### 3.3 五种模式在移动端的规格差异

统一约定（与桌面版完全一致，必须遵守）：

1. 共享可用池 `available = enabledIds - usedIds`；任一模式抽中后走同一个 `commitPick`
2. 切换模式不重置轮次；只有「重置本轮」清空
3. 动画重入保护：`busy` 期间屏蔽一切触发
4. **先定结果再演动画**：动画开始前用 `Random.secure()` 确定 `targetId`，动画只负责收敛到该结果
5. 空池保护：`available` 为空时禁用主按钮并提示「本轮已抽完，请重置本轮」

| 模式 | 与桌面版一致的规则 | 手机端差异 |
| --- | --- | --- |
| 旋转选人 | 扇区数 N = `enabledIds.length`；扇区中心角 `(i+0.5)*360/N`；目标角 `normalize(360 - center)` + K 整圈（K=4~6）；指针固定 0°；已用扇区保留位置并置灰打勾；`easeOutQuart`；每跨一条分界线触发一次 tick；2.6~3.2s | 扇区名字最小字号 10sp；低于该值（如 N>20 且屏宽 < 360dp）时**隐藏名字只显示头像 + 定位色点**，全名在结果区与英雄池中查看 |
| 三连锁定 | 一次性无放回抽 `min(3,N)` 个候选，结果为最后一个；前两个划掉但**仍留在可用池**；仅结果计入 `usedIds` 与 `history` | 竖屏下三格改为纵向堆叠或 1×3 紧凑排列；音高逐级上升 |
| 摇骰选人 | 先定目标再让骰面收敛；骰面/滚动名单只来自可用池；1.8~2.4s | N>20 时自动降级为「摇号球 + 滚动名单」；竖屏下骰子居中、名单在下方 |
| 翻卡选人 | 卡阵按 `enabledIds` 洗牌；翻开的即结果；未翻开的保持原位供后续局继续翻；卡阵顺序与已翻状态持久化；点已翻开的卡无效 | 列数按屏宽自适应（竖屏 4~5 列，横屏 6~8 列）；3D Y 轴翻转保留 |
| 雷达锁定 | 头像点位置按 agentId 哈希固定（同轮不乱跳）；三段式：广域扫描 1.5s → 收窄到 3~5 候选 1s → 收束锁定 0.5s；已用特工的点移出盘面 | 竖屏下雷达盘占满舞台宽度；最小间距约束按盘面实际半径计算 |

### 3.4 轮次池状态机（与桌面版一致）

```
IDLE ──点击主按钮/舞台──▶ ROLLING（busy=true，屏蔽所有触发）
  ▲                            │
  │                            ▼ 动画结束 → commitPick
  └── 下一局点击 ──────── RESULT（写历史、标记已用、刷新剩余与局数）
                              │
                              └─ 剩余 = 0 → ROUND_COMPLETE（提示重置，主按钮禁用）
重置本轮（需确认）→ usedIds 清空、flipBoard 重新洗牌、lastPickId 置空、history 保留 → IDLE
```

**必须与桌面版保持一致的细节**（来自已交付代码）：

- `roundLabel = max(1, usedIds.length)`：已抽 6 个时显示「第 06 局」
- 分母是**本轮启用总数**（`enabledIds.length`），不是 30
- `setEnabledIds` 用全局特工顺序稳定排序；被禁用的特工同时从 `usedIds` 移除；`lastPickId` 若被禁用则置空
- `reconcileFlipBoard`：保留仍在池中的旧卡位（未翻开的卡不乱跳），新启用的洗牌后追加到末尾
- 重置本轮**不清空历史**；清空历史是独立操作
- 收藏（`favorites`）与启用（`enabledIds`）是两个独立维度

### 3.5 响应式布局规则

| 断点 | 布局 | 舞台 | 结果区 |
| --- | --- | --- | --- |
| 竖屏手机（宽 < 600dp） | 上下分栏 | 转盘/雷达占满宽度（正方形，上限 360dp）；卡阵 4~5 列 | 立绘（高约 28% 屏高）+ 名字 + 定位 + 剩余/局数 + 进度条；主按钮固定底部 |
| 横屏手机（高 < 480dp） | 左右分栏 | 左 55% | 右 45%，立绘高度自适应；主按钮在结果区底部 |
| 平板（宽 ≥ 600dp） | 左右分栏 | 左 55% | 右 45%，同桌面版视觉 |
| 折叠屏展开 | 左右分栏 | 同平板 | 同平板 |

**旋转屏幕不丢状态**：状态全部在 store 中，旋转只触发重排，不重新初始化；动画进行中旋转屏幕时，按当前进度继续（角度由 store 中的 `rotation` 值驱动，不依赖 widget 生命周期）。

---

## 4. 非功能需求

| 类别 | 指标 |
| --- | --- |
| 性能 | 冷启动 < 1.5s；动画 60fps（高刷设备跟随系统刷新率）；常驻内存 < 150MB；空闲 CPU 接近 0 |
| 包体 | Android APK < 40MB（目标）；立绘素材需压缩（见 5.6） |
| 离线 | 100% 本地运行，素材与音效随包打包 |
| 权限 | **零运行时权限**；不申请网络、存储、定位、麦克风、相机 |
| 兼容性 | Android 8.0+（API 26+）；iOS 14+；适配刘海屏/安全区/手势条 |
| 稳定性 | 连续运行 4 小时无崩溃；切后台再回前台状态不丢；分屏/小窗下布局不塌 |
| 易用性 | 主按钮在拇指热区；结果字号足够大（名字 ≥ 28sp）；误触保护（动画屏蔽 + 重置确认） |
| 可维护性 | 特工数据来自 JSON，新增特工只改数据文件与素材目录，不改代码 |
| 无障碍 | 关键按钮有语义标签；「减弱动效」开启时动画时长减半（沿用桌面版 `animScale`） |

---

## 5. 技术方案

### 5.1 技术选型

| 层次 | 选型 | 说明 |
| --- | --- | --- |
| 框架 | Flutter 3.x + Dart 3.x | 一套代码同时出 Android / iOS |
| 状态管理 | Riverpod | 编译期安全、无 BuildContext 依赖；桌面版用 Pinia，语义可一一映射 |
| 渲染 | `CustomPainter`（转盘、雷达、骰子）+ `AnimatedBuilder` / `AnimationController` | 与桌面版 Canvas 绘制逻辑一一对应 |
| 持久化 | `shared_preferences` | 数据量小（< 50KB），JSON 字符串即可；沿用桌面版 key |
| 音效 | `audioplayers` + 打包 WAV | 离线合成，音色参数复用桌面版 `audio.ts` |
| 触觉 | `HapticFeedback`（系统内置） | 无需额外依赖 |
| 传感器 | `sensors_plus`（仅摇一摇） | 需在设置中显式开启；不申请权限 |
| 常亮 | `wakelock_plus` | 进入主界面开启，离开关闭 |
| 字体 | 数字：Rajdhani（打包 TTF，OFL 许可）；中文：系统字体 | **不打包中文字体**（省约 10MB） |
| 图片 | `Image.asset` + `ResizeImage` / `cacheWidth` 限制解码尺寸 | 防止 30 张立绘全量解码撑爆内存 |
| 路由 | 单页 + 弹窗/抽屉，不引入路由库 | 页面结构简单 |

**依赖清单（预期）**：

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: ^2.6.0
  shared_preferences: ^2.3.0
  audioplayers: ^6.1.0
  wakelock_plus: ^1.2.8
  sensors_plus: ^6.1.0
dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0
```

> 版本号以实际 `flutter pub add` 解析结果为准；不引入 `freezed`/`json_serializable` 等代码生成，避免构建链复杂度（数据模型手写不可变类 + `copyWith` 即可）。

### 5.2 架构分层

```
┌──────────────────────────────────────────────────────────┐
│ UI 层（Widgets）                                          │
│  ├─ HomePage：模式栏 + 舞台 + 结果区 + 底部主按钮           │
│  ├─ stages/：SpinWheel / TripleLock / DiceRoll /          │
│  │           CardFlip / RadarLock（各实现 PickStage）      │
│  ├─ panels/：ResultPanel / ModeTabs / PrimaryAction       │
│  └─ sheets/：PoolSheet / HistorySheet / SettingsSheet /   │
│              HelpSheet / ConfirmDialog                    │
└────────────────────────┬─────────────────────────────────┘
                         │ 读状态 / 派发意图
┌────────────────────────▼─────────────────────────────────┐
│ 状态层（Riverpod Notifier）                               │
│  ├─ sessionProvider：轮次池、busy、pending、toasts         │
│  ├─ settingsProvider：静音、音量、动效强度、摇一摇、方向锁   │
│  └─ agentsProvider：特工清单（JSON 加载，只读）             │
└────────────────────────┬─────────────────────────────────┘
                         │ 纯函数调用
┌────────────────────────▼─────────────────────────────────┐
│ 引擎层（纯 Dart，无 Flutter 依赖，可单测）                   │
│  ├─ random.dart：Random.secure + 拒绝采样                  │
│  ├─ wheel_math.dart：扇区角度、落点反算、缓动               │
│  ├─ session.dart：轮次池状态机（1:1 移植 session.ts）       │
│  ├─ audio.dart：音效播放与音量                             │
│  └─ haptics.dart：触觉反馈                                 │
└────────────────────────┬─────────────────────────────────┘
                         │
┌────────────────────────▼─────────────────────────────────┐
│ 数据层：assets/data/agents.json、assets/avatars、          │
│         assets/splashes、assets/sfx、shared_preferences    │
└──────────────────────────────────────────────────────────┘
```

**设计要点**：

- 引擎层**不依赖 Flutter**，与桌面版 `engine/` 目录一一对应，可直接照着 TS 代码翻译，也便于用同一批用例做跨端对齐测试
- 五种模式统一实现 `PickStage` 接口：`prepare(available)` / `play(pending)` / `dispose()`，共用 `session` 的 `commitPick` 收尾，避免每个模式各写一遍历史与轮次更新
- 模式组件**只读不写**已用池（与桌面版一致，杜绝跨模式重复抽人）

### 5.3 建议目录结构

```
E:/hanghang/
├─ valorant-agent-picker/            # 已有：Electron 桌面版（数据与素材的唯一来源）
└─ valorant-agent-picker-mobile/     # 新增：Flutter 手机版
   ├─ pubspec.yaml
   ├─ assets/
   │  ├─ data/agents.json            # 由脚本从桌面版同步
   │  ├─ avatars/*.png               # 同上
   │  ├─ splashes/*.webp             # 同上（转 WebP 压缩）
   │  ├─ sfx/{tick,win,deny,click,lock}.wav
   │  └─ fonts/Rajdhani-*.ttf
   ├─ lib/
   │  ├─ main.dart
   │  ├─ app.dart                    # 主题、沉浸式、常亮
   │  ├─ theme/tokens.dart           # 配色与字号常量（对齐桌面版 theme.css）
   │  ├─ models/{agent.dart,session_state.dart,pick_record.dart}
   │  ├─ engine/{random.dart,wheel_math.dart,session.dart,audio.dart,haptics.dart}
   │  ├─ providers/{session.dart,settings.dart,agents.dart}
   │  ├─ ui/
   │  │  ├─ home_page.dart
   │  │  ├─ stages/{spin_wheel,triple_lock,dice_roll,card_flip,radar_lock}.dart
   │  │  ├─ panels/{result_panel,mode_tabs,primary_action}.dart
   │  │  └─ sheets/{pool,history,settings,help}_sheet.dart
   │  └─ utils/{layout.dart,formatters.dart}
   ├─ test/
   │  ├─ random_test.dart
   │  ├─ wheel_math_test.dart
   │  └─ session_test.dart
   ├─ scripts/sync-assets.py         # 从桌面版同步数据与素材
   └─ README.md
```

### 5.4 跨端共享数据与素材

**原则：桌面版仓库是数据与素材的唯一来源，Flutter 端通过脚本同步，不手工维护两份。**

| 资产 | 桌面版位置 | Flutter 端处理 |
| --- | --- | --- |
| `agents.json` | `src/renderer/src/data/agents.json` | 原样复制到 `assets/data/` |
| 头像 256px PNG（30 张，2.6MB） | `src/renderer/public/assets/avatars/` | 原样复制 |
| 立绘 1100px PNG（30 张，12MB） | `src/renderer/public/assets/splashes/` | 转 WebP（质量 85），预计降到 3~4MB |
| 配色常量 | `src/renderer/src/styles/theme.css` | 手工对齐到 `theme/tokens.dart`（数量少，脚本同步不划算） |
| 音效 | 运行时 WebAudio 合成 | 用 Python 按 `audio.ts` 的频率/时长参数离线合成 WAV |

**配色常量（必须与桌面版一致，取自 `theme.css`）**：

| 语义 | 值 | 用途 |
| --- | --- | --- |
| bg-0 / bg-1 / bg-2 / bg-3 | `#070D15` / `#0B1420` / `#0F1B29` / `#16263A` | 背景层次 |
| line / line-2 | `rgba(255,255,255,0.08)` / `0.16` | 分隔线、描边 |
| teal / teal-2 | `#22E3CD` / `#12B3A2` | 霓虹描边、进度、次强调 |
| red / red-2 | `#FF4655` / `#E03242` | 主按钮、指针、锁定框 |
| text / text-2 / text-3 | `#EAF1F8` / `#9DB0C4` / `#62758A` | 文字三级 |
| 特工主题色 | `agents.json` 的 `accent[0]` + `#0F1923` | 结果区渐变背景 |

**音效合成脚本**：读取桌面版 `audio.ts` 中的频率、时长、波形参数，生成 `tick.wav`（短促咔哒）、`win.wav`（中奖）、`deny.wav`（拒绝）、`click.wav`（按钮）、`lock.wav`（锁定）。5 个短文件总计 < 200KB。

### 5.5 关键实现要点

**（1）无偏随机**

```dart
import 'dart:math';

final _rng = Random.secure(); // CSPRNG，语义等同浏览器的 crypto.getRandomValues

/// [0, maxExclusive) 等概率整数。保留拒绝采样以与桌面版语义显式对齐。
int randomInt(int maxExclusive) {
  if (maxExclusive <= 0) throw ArgumentError('randomInt 需要正整数上限');
  if (maxExclusive == 1) return 0;
  const uint32Range = 0x100000000;
  final limit = uint32Range - (uint32Range % maxExclusive);
  int value;
  do {
    value = _rng.nextInt(uint32Range);
  } while (value >= limit);
  return value % maxExclusive;
}
```

> 说明：Dart 的 `Random.nextInt` 内部已做无偏处理，这里的拒绝采样是为了与桌面版保持显式一致、便于代码对照。**注意：两端随机序列不同，因此不要做「同一 seed 跨端复现同一结果」的设计。**

**（2）转盘角度数学（与桌面版逐式对应）**

```dart
double sectorStep(int n) => 360 / n;                       // n 必须 > 0
double sectorCenter(int i, int n) => (i + 0.5) * sectorStep(n);
double normalizeAngle(double deg) => ((deg % 360) + 360) % 360;
double targetAngleForIndex(int i, int n) => normalizeAngle(360 - sectorCenter(i, n));
int indexAtPointer(double rotation, int n) {
  final angle = normalizeAngle(360 - normalizeAngle(rotation));
  final idx = (angle / sectorStep(n) + 1e-9).floor();
  return idx.clamp(0, n - 1);
}
double easeOutQuart(double t) => 1 - pow(1 - t.clamp(0, 1), 4);
```

**一致性要求**：绘制与结果判定必须用**同一套角度变量**驱动；单元测试做 1000 次随机校验 `indexAtPointer(rotation, n) == targetIndex`。

**（3）动画**：用 `AnimationController` + `Tween<double>`，`Curves` 无法直接表达 `easeOutQuart` 时用自定义 `Curve`（公式如上）。tick 音效按跨过的分界线数量触发（与桌面版 `boundariesCrossed` 一致），需做节流（两次 tick 间隔 ≥ 30ms）。

**（4）图片内存**：30 张 1100px 立绘全量解码约 145MB，必须限制：

- 结果区立绘用 `Image.asset(..., cacheWidth: 目标像素宽度)` 限制解码尺寸
- 设置 `PaintingBinding.instance.imageCache.maximumSizeBytes`（如 80MB）
- 历史记录与英雄池**只用头像**，不加载立绘

**（5）持久化**：沿用桌面版 key `vap.session.v1` / `vap.settings.v1` 与相同 JSON 结构（`mode`/`enabledIds`/`usedIds`/`history`/`flipBoard`/`favorites`/`lastPickId`），加载时做与桌面版 `sanitize()` 相同的清洗（过滤非法 id、去重、校验 mode 枚举）。好处：排查问题时两端数据可直接互相参考。

**（6）沉浸式与安全区**：`SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)`；所有固定在底部的元素包 `SafeArea`；主按钮避让手势条。

### 5.6 包体与素材优化

| 项目 | 原始 | 优化手段 | 预期 |
| --- | --- | --- | --- |
| 立绘 30 张 | 12MB PNG | 转 WebP（质量 85），保持 1100px 长边 | 3~4MB |
| 头像 30 张 | 2.6MB PNG | 保持 PNG（透明边缘质量更好），或转 WebP | 1~2.6MB |
| 中文字体 | 桌面版打包约 10MB | **不打包**，用系统字体 | 0 |
| 数字字体 | Rajdhani TTF | 打包 2~3 个字重 | < 200KB |
| 音效 | 运行时合成 | 5 个 WAV | < 200KB |
| Flutter 引擎 | — | `--split-per-abi` 分架构打包 | 单架构约 8~10MB |

### 5.7 跨端同步（可选，二期）

| 方案 | 做法 | 成本 | 适用 |
| --- | --- | --- | --- |
| A 不同步（**MVP 采用**） | 手机与 PC 各自独立轮次池 | 0 | 第二屏、水友自用 |
| B 局域网同步 | PC 端起 WebSocket/HTTP 服务，手机扫码接入；PC 端需改造 | 中（PC 端 1~2 天） | 主播 PC + 手机第二屏联动 |
| C 云端同步 | 云数据库 + 房间码，实时同步状态 | 高（需后端、运维、鉴权） | 房管远程配置、跨网络 |

**建议**：MVP 用方案 A。若实测有「PC 抽一次、手机也要同步」的需求，优先做 B（无公网依赖、无运维成本）。

### 5.8 环境准备

| 项 | 说明 | 备注 |
| --- | --- | --- |
| Flutter SDK | 约 1.2GB，**装在 E 盘**（不要占 C 盘） | 需配置 `PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL` 走国内镜像 |
| Android Studio + SDK | 约 3~5GB，装 E 盘 | 仅构建 Android 时必需；也可用命令行 `sdkmanager` |
| JDK 17 | Android Gradle Plugin 8.x 需要 | |
| Xcode + CocoaPods | **仅 macOS 可用** | Windows 上无法构建 iOS |
| iOS 开发者账号 | 688 元/年（个人） | TestFlight / Ad Hoc 分发必需 |
| iOS 云构建（可选） | GitHub Actions macOS runner | 无 Mac 时的替代方案，需配置证书与描述文件 |

> 当前本机**未安装** Flutter / Dart（第 5.8 节各项均未就绪），需先搭环境再开工。

---

## 6. 开发计划与里程碑

按单人开发、熟悉 Flutter 估算。

| 阶段 | 内容 | 预估工时 | 验收产出 |
| --- | --- | --- | --- |
| M0 环境与骨架 | Flutter SDK、Android SDK、工程骨架、主题常量、素材同步脚本 | 0.5~1 天 | 空壳 App 可运行，素材与数据已就位 |
| M1 核心可用 | 引擎层移植（random/wheel_math/session）+ 单测；转盘；结果区；轮次池；持久化；底部主按钮 | 2~3 天 | 可完整跑通「一局接一局不重复抽人」，竖屏/横屏都可用 |
| M2 模式补齐 | 三连锁定 → 雷达锁定 → 翻卡 → 摇骰；英雄池抽屉；选人记录；设置 | 3~4 天 | 五模式共享轮次池，重启后状态恢复 |
| M3 移动端打磨 | 触觉反馈、摇一摇、常亮、沉浸式、动效强度、误触确认、无障碍、内存与包体优化 | 2 天 | 手感与性能达标，APK < 40MB |
| M4 打包分发 | Android 签名与 APK；iOS 证书与 TestFlight（需 Mac 或云构建） | 1~2 天 | 干净环境可安装运行 |
| M5 可选增强 | 跨端同步、观众互动、多主题 | 按需 | 二期 |

**MVP 建议**：M0 + M1 + 「选人记录」「重置本轮」先上手机实测一轮，确认拇指手感与动画节奏，再按 M2 补模式。**不要一开始就做完五种动画**——桌面版已验证核心节奏，手机端主要风险在交互形态而非动画。

---

## 7. 测试与验收

### 7.1 单元测试（引擎层，必须全绿）

| 用例 | 预期 |
| --- | --- |
| `randomInt` 边界 | `maxExclusive=1` 返回 0；`0`/负数/非整数抛错；10 万次采样各余数频率偏差 < 2% |
| 转盘落点一致 | 1000 次随机：`indexAtPointer(plan.to, n) == targetIndex`，覆盖 n=1/2/3/7/30 |
| 缓动 | `easeOutQuart(0)=0`、`(1)=1`、单调递增 |
| 轮次池 | 连续抽 30 次结果互不相同；第 31 次抛「本轮已抽完」；重置后历史保留、已用清空 |
| 三连锁定 | 3 个候选互不相同；仅最后一个进入 `usedIds` 与 `history`；N=1、N=2 边界正确 |
| 翻卡 | 每张卡只对应一位特工且只翻开一次；启用池变化后 `reconcileFlipBoard` 保留旧卡位 |
| 跨模式 | 旋转 3 次 → 雷达 2 次 → 翻卡 2 次，7 次结果互不相同，剩余数连续递减 |
| 持久化清洗 | 非法 id、重复 id、非法 mode、损坏 JSON 均能安全回落到默认状态 |

### 7.2 移动端功能用例

| 用例 | 步骤 | 预期 |
| --- | --- | --- |
| TC-M01 竖屏抽人 | 全选 30，点主按钮 | 2.6~3.2s 动画，结果区显示立绘与名字，剩余 29/30，第 01 局 |
| TC-M02 动画重入 | 动画中连点主按钮、点舞台、摇手机 | 不叠加动画、不产生重复记录 |
| TC-M03 旋转屏幕 | 动画进行中旋转手机 | 布局重排，动画按进度继续，落点与结果一致 |
| TC-M04 切后台 | 抽 6 次后切后台 5 分钟再回来 | 状态完整恢复（已用、历史、卡阵、模式） |
| TC-M05 进程被杀 | 抽 6 次后从最近任务划掉 App，重开 | 状态从持久化恢复 |
| TC-M06 重置确认 | 点「重置本轮」 | 弹出确认；取消则无变化；确认后已用清空、历史保留 |
| TC-M07 摇一摇 | 设置中开启摇一摇后摇手机 | 触发一次抽人；动画中再摇不重复触发 |
| TC-M08 屏幕常亮 | 停在主界面 10 分钟不操作 | 屏幕不熄灭 |
| TC-M09 分屏 | 手游分屏 + 本 App 小窗 | 布局不塌、动画不卡、无 ANR |
| TC-M10 零权限 | 安装后检查权限列表 | 无任何运行时权限申请 |
| TC-M11 无障碍 | 开启系统「减弱动效」或应用内开关 | 动画时长减半，无闪烁 |
| TC-M12 长时间运行 | 连续运行 4 小时（含 200 次抽人） | 无崩溃、内存不持续增长 |

### 7.3 验收标准

- 第 7.1 节单测全绿；7.2 节 P0/P1 用例全部通过
- 五种模式的「画面结果」与「历史记录」100% 一致，无指针/骰面/锁定点错位
- 竖屏单手可完成全流程；主按钮不与系统手势条重叠
- Android APK 在干净环境（Android 8.0+）可直接安装运行；iOS 通过 TestFlight 安装可用
- APK < 40MB；冷启动 < 1.5s

---

## 8. 风险提示与常见坑

| 风险 / 坑 | 等级 | 说明 | 应对措施 |
| --- | --- | --- | --- |
| **应用商店拒审** | 高 | 官方头像、立绘与 VALORANT 标识属 Riot Games / 腾讯版权；App Store 审核指南 4.1/5.2 会因未授权 IP 素材拒审 | **不计划上架应用商店**；Android 走 APK 侧载，iOS 走 TestFlight / Ad Hoc；若必须上架，需替换为原创素材并重新设计视觉 |
| **iOS 构建依赖 Mac** | 高 | Windows 上无法构建 iOS | 准备 Mac 或使用 GitHub Actions macOS runner；iOS 延后到 M4 |
| **手机无法在游戏之上悬浮** | 高 | 需求期望的「游戏全屏时选人」在手机上做不到 | 明确定位为「第二屏 / 分屏 / 自用」；**不要在宣传中承诺游戏内悬浮窗** |
| **立绘解码内存** | 中 | 30 张 1100px 立绘全量解码约 145MB | `cacheWidth` 限制解码尺寸 + 限制 imageCache；历史与英雄池只用头像 |
| **分屏被系统降帧/杀后台** | 中 | 手游分屏时本 App 可能被降帧或回收 | 动画时长按 `animScale` 可调；状态随时持久化，被杀后可恢复；设置中提供「减弱动效」 |
| **摇一摇误触** | 中 | 拿着手机走动会误触发 | 默认关闭；开启后需加速度阈值 + 动画期间屏蔽 + 最小间隔 1s |
| **触屏误触重置** | 中 | 桌面版重置是即点即执行，触屏误触代价高 | 重置与清空历史均需二次确认 |
| **扇区名字可读性** | 中 | 竖屏转盘直径约 340dp，30 扇区每扇区仅 12°，名字会小到看不清 | 名字最小字号 10sp，低于该值时隐藏名字只显示头像 |
| **素材更新滞后** | 中 | 官方每幕更新特工 | 数据与素材统一由桌面版仓库同步（脚本），版本号与游戏版本对齐 |
| **随机序列跨端不一致** | 低 | JS crypto 与 Dart `Random.secure()` 序列不同 | 只保证「等概率 + 无偏」，不设计跨端 seed 复现 |
| **Flutter 环境未安装** | 低 | 需装 SDK + Android SDK，约 5GB | 全部装 E 盘；走国内镜像下载 |
| **反作弊误判** | 低 | 手游也有反作弊 | 严格保持独立 App，不接触游戏进程、不申请悬浮窗权限；README 明确声明 |

---

## 9. dev / prod 环境建议

| 维度 | dev（开发调试） | prod（正式使用） |
| --- | --- | --- |
| 运行方式 | `flutter run`（真机或模拟器，热重载） | `flutter build apk --release --split-per-abi` / `flutter build ipa` |
| 数据 | 固定种子 `Random(42)` + mock 特工，便于复现 | 全量 30 位真实数据，`Random.secure()` |
| 素材 | 允许缺图（占位图） | 素材完整性校验（脚本检查 30×2 张图齐全） |
| 日志 | `debugPrint` 输出状态机流转 | 仅异常落盘；不打印特工与历史等业务数据 |
| 权限 | 可临时加网络权限调试 | 零权限；`AndroidManifest.xml` 不声明任何权限 |
| 签名 | debug 签名 | Android v2/v3 正式签名（密钥放 E 盘并备份，**不要提交到仓库**）；iOS 证书与描述文件 |
| 混淆 | 关闭 | 开启 `--obfuscate --split-debug-info`（保留符号文件备崩溃分析） |

---

## 10. 待确认问题（立项前需拍板）

1. **主场景**：手机版主要给谁用？主播第二屏 / 手游直播分屏 / 房管配置 / 水友自用——这决定首页布局与功能取舍
2. **iOS 是否必须**：iOS 需 Mac 或云构建 + 688 元/年账号；若只需 Android，工作量与成本明显更低
3. **是否需要与 PC 同步轮次池**：需要则选 5.7 的方案 B 或 C，会显著增加工作量
4. **分发范围**：仅自用 / 发给朋友 / 发给粉丝 / 公开下载——直接决定素材版权处理方式与是否走应用商店
5. **默认方向**：默认竖屏还是横屏？是否提供方向锁定开关
6. **摇一摇是否要做**：属于加分项还是不需要（涉及传感器依赖）
7. **素材策略**：沿用官方素材（仅自用、不上架）还是改用原创占位（可上架、可公开分发）
8. **是否需要平板专属布局**：平板横屏与手机横屏共用一套左右布局是否可接受

---

## 11. 一句话落地建议

先装 Flutter（E 盘 + 国内镜像），把桌面版的 `engine/` 三个纯函数文件（`random` / `wheelMath` / `session`）逐行译成 Dart 并跑通单测——这一步能以最低成本验证「跨端规则一致」；然后只做**竖屏布局 + 转盘 + 轮次池 + 底部主按钮 + 结果区**这一个最小闭环，真机实测拇指手感与动画节奏，确认后再按三连 → 雷达 → 翻卡 → 骰子的顺序补齐。素材与数据始终从桌面版仓库脚本同步，避免维护两份。
