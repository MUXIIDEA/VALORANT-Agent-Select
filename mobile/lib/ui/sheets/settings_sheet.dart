import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/app_settings.dart';
import '../../providers/settings_provider.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import 'sheet_scaffold.dart';

/// 设置：音效与音量、动效强度、触觉反馈、屏幕常亮。
///
/// 桌面版的「窗口置顶」「全局热键」在手机平台不具备对应能力，已移除。
class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return SheetScaffold(
      icon: 'settings',
      title: '设置',
      subtitle: '配置自动保存',
      footer: Row(
        children: <Widget>[
          SheetButton(
            label: '使用说明',
            icon: 'help',
            onTap: () => ref.read(sheetProvider.notifier).open(SheetKind.help),
          ),
          const Spacer(),
          SheetButton(
            label: '完成',
            onTap: () => ref.read(sheetProvider.notifier).close(),
          ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: <Widget>[
          _Row(
            title: '音效',
            description: '转动咔哒声、锁定与揭晓音效',
            control: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Switch(
                  value: !settings.muted,
                  activeThumbColor: VapColors.teal,
                  onChanged: (_) => notifier.toggleMuted(),
                ),
                Text(
                  settings.muted ? '已静音' : '已开启',
                  style: const TextStyle(color: VapColors.text2, fontSize: 13),
                ),
              ],
            ),
          ),
          _Row(
            title: '音量',
            description: '${(settings.volume * 100).round()}%',
            control: SizedBox(
              width: 160,
              child: Slider(
                value: settings.volume,
                min: 0,
                max: 1,
                divisions: 20,
                activeColor: VapColors.teal,
                onChanged: settings.muted ? null : notifier.setVolume,
              ),
            ),
          ),
          _Row(
            title: '动效强度',
            description: '减弱后所有动画时长减半',
            control: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _SegmentButton(
                  label: '标准',
                  on: settings.animLevel == AnimLevel.full,
                  onTap: () => notifier.setAnimLevel(AnimLevel.full),
                ),
                _SegmentButton(
                  label: '减弱',
                  on: settings.animLevel == AnimLevel.reduced,
                  onTap: () => notifier.setAnimLevel(AnimLevel.reduced),
                ),
              ],
            ),
          ),
          _Row(
            title: '触觉反馈',
            description: '转动与锁定时的震动',
            control: Switch(
              value: settings.haptics,
              activeThumbColor: VapColors.teal,
              onChanged: notifier.setHaptics,
            ),
          ),
          _Row(
            title: '屏幕常亮',
            description: '停在主界面时不自动熄灭',
            control: Switch(
              value: settings.keepScreenOn,
              activeThumbColor: VapColors.teal,
              onChanged: notifier.setKeepScreenOn,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: VapColors.teal.withValues(alpha: 0.06),
              border: Border(
                left: BorderSide(color: VapColors.teal, width: 3),
              ),
            ),
            child: const Text(
              '本程序为独立 App，不读取游戏进程、内存与文件，不执行任何自动锁英雄操作；'
              '不申请任何运行时权限，全部数据与配置保存在本机，断网可用。\n'
              '特工头像与立绘来自 Riot Games 官方公开素材接口，仅供个人自用；'
              '公开分发或商业使用请自行取得授权。',
              style: TextStyle(color: VapColors.text2, fontSize: 12, height: 1.8),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.description,
    required this.control,
  });

  final String title;
  final String description;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: VapColors.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: VapColors.text,
                    fontSize: 14,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(color: VapColors.text3, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          control,
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? VapColors.teal : null,
          border: Border.all(color: on ? VapColors.teal : VapColors.line2),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: on ? const Color(0xFF06121A) : VapColors.text2,
            fontSize: 13,
            fontWeight: on ? FontWeight.w700 : FontWeight.w400,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }
}
