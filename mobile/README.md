# VALORANT 直播特工随机选人器 · 手机版（Flutter）

桌面版（Electron + Vue 3）的移动端延伸：共享同一份特工数据、同一套轮次池规则与同一套配色，
交互形态按触屏重新设计。需求说明见仓库根目录的 `VALORANT直播选人器_手机版Flutter需求报告.md`。

> 当前进度：**M0 工程骨架 + M1a 引擎层移植与单测**（29 项单测全绿）。
> 界面（M1b）与其余四种模式（M2）尚未实现。

## 环境

| 项 | 版本 / 位置 |
| --- | --- |
| Flutter SDK | 3.50.4 stable（Dart 3.14.4），本机位于 `E:\flutter` |
| JDK | 17+（本机 21） |
| Android SDK | 构建 APK 时需要（`platforms` / `build-tools` / `platform-tools`） |
| Python | 3.13 + Pillow（仅素材同步与音效合成脚本需要） |

国内网络请先设置镜像（每个终端都要）：

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
```

## 常用命令

```bash
# 在 mobile/ 目录下执行；flutter 未加入 PATH 时用完整路径
"E:/flutter/bin/flutter" pub get
"E:/flutter/bin/flutter" analyze          # 静态检查
"E:/flutter/bin/flutter" test             # 单元测试
"E:/flutter/bin/flutter" run              # 真机 / 模拟器运行
"E:/flutter/bin/flutter" build apk --release --split-per-abi
```

## 素材与音效（不要手工编辑）

数据与素材的**唯一来源是桌面版仓库**，手机版通过脚本同步：

```bash
python scripts/sync-assets.py          # 同步 agents.json / 头像 / 立绘（PNG -> WebP）
python scripts/sync-assets.py --check  # 只校验资源是否齐全
python scripts/make-sfx.py             # 按桌面版 audio.ts 参数离线合成音效 WAV
```

| 资产 | 来源 | 说明 |
| --- | --- | --- |
| `assets/data/agents.json` | 桌面版 `src/renderer/src/data/agents.json` | 立绘路径改写为 `.webp` |
| `assets/avatars/*.png` | 桌面版 `public/assets/avatars/` | 原样复制（30 张） |
| `assets/splashes/*.webp` | 桌面版 `public/assets/splashes/` | 转 WebP，质量 85（11.5 MB -> 2.4 MB） |
| `assets/sfx/*.wav` | `scripts/make-sfx.py` | 音色参数照搬桌面版 `engine/audio.ts` |
| `assets/fonts/Rajdhani_*.ttf` | `@expo-google-fonts/rajdhani` | 数字字体，SIL OFL 1.1（见 `OFL.txt`） |

中文字体使用系统字体，**不打包**（省约 10 MB）。

## 目录结构

```
mobile/
├─ lib/
│  ├─ engine/          # 纯 Dart，无 Flutter 依赖，可单测
│  │  ├─ random.dart       # Random.secure + 拒绝采样
│  │  ├─ wheel_math.dart   # 扇区角度、落点反算、缓动
│  │  └─ session.dart      # 轮次池状态机
│  ├─ models/          # Agent / PickMode / SessionState / AppSettings / PendingPick
│  ├─ data/            # 持久化编解码与清洗（key 与桌面版一致）
│  ├─ ui/              # 界面（M1b 起）
│  └─ main.dart
├─ test/               # 引擎层与编解码单元测试
├─ scripts/            # 素材同步、音效合成
└─ assets/
```

## 与桌面版的对应关系

| 桌面版 | 手机版 | 说明 |
| --- | --- | --- |
| `engine/random.ts` | `lib/engine/random.dart` | `crypto.getRandomValues` -> `Random.secure()`，语义一致 |
| `engine/wheelMath.ts` | `lib/engine/wheel_math.dart` | 逐式移植 |
| `engine/session.ts` | `lib/engine/session.dart` | 逐函数移植 |
| `stores/session.ts` 的 `sanitize()` | `lib/data/session_codec.dart` | 清洗规则一致 |
| `localStorage`（`vap.session.v1` / `vap.settings.v1`） | `shared_preferences` | **沿用相同 key 与 JSON 结构** |
| `engine/audio.ts`（WebAudio 实时合成） | `assets/sfx/*.wav` | 离线合成，音色一致 |
| `styles/theme.css` 配色变量 | `lib/theme/tokens.dart`（M1b） | 手工对齐 |

两端随机序列不同，因此只保证「等概率 + 无偏」，**不设计跨端 seed 复现**。

## 约束与声明

- 零运行时权限：不申请网络、存储、定位等任何权限；100% 离线。
- 不接触游戏进程、不做任何自动锁英雄操作。
- 特工头像与立绘来自 Riot Games 官方公开素材接口，仅供个人自用；
  **不计划上架应用商店**（官方素材会导致拒审），Android 走 APK 侧载，iOS 走 TestFlight。
- 手机端无法在游戏之上悬浮，定位为「第二屏 / 分屏 / 房管配置 / 自用」。
