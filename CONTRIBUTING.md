# 贡献指南

感谢你对 VALORANT Agent Select 的兴趣！这是一个面向直播场景的双端小工具（Windows 桌面版 + Flutter 手机版），欢迎 Issue 与 PR。

## 开发环境

- **桌面版**：Windows 10/11 x64、Node.js 20+。克隆后 `npm install`（仓库自带 `.npmrc` 国内镜像），`npm run dev` 启动调试。
- **手机版**：Flutter SDK（见 [`mobile/README.md`](mobile/README.md) 的版本与镜像说明），在 `mobile/` 下 `flutter pub get` 后运行。

## 提交前自检

```bash
npm test           # 单元测试（Vitest）
npm run typecheck  # 类型检查
```

手机版改动请在 `mobile/` 下跑 `flutter analyze` 与 `flutter test`。

## 约定

- **五模式统一契约不要破**：先用无偏随机定结果、再演动画；动画结束统一走 `session.finish()` 收尾；切换模式不重置轮次池（详见 README「核心架构设计」）。
- **特工数据只改数据源**：新增特工优先跑 `python scripts/fetch-assets.py` 更新 `agents.json` 与素材，手机版用 `mobile/scripts/sync-assets.py` 同步，不要手工改生成的素材文件。
- **不接触游戏**：本工具是独立程序，不读取游戏进程/内存/文件，不做自动锁定；涉及此类能力的 PR 不会合并。
- 提交信息简明说明「改了什么、为什么」；修 Bug 请附复现步骤。

## 素材与版权

头像、立绘等游戏素材版权归 Riot Games / 腾讯所有，不在代码许可范围内；请勿提交来源不明的素材，公开分发前请替换为自绘素材或取得授权。
