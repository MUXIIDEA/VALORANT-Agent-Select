import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/haptics.dart';
import '../../providers/pick_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';
import 'mode_tabs.dart';

/// 顶部工具按钮：英雄池 / 静音 / 设置。
///
/// 桌面版还有「置顶」「全屏」「全局热键」，手机平台不具备对应能力，已移除。
class ToolsBar extends ConsumerWidget {
  const ToolsBar({super.key});

  void _open(WidgetRef ref, SheetKind kind) {
    if (ref.read(pickProvider).busy) {
      ref
          .read(toastProvider.notifier)
          .show('动画进行中，请稍候', kind: ToastKind.warn);
      return;
    }
    ref.read(sheetProvider.notifier).open(kind);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = ref.watch(settingsProvider.select((s) => s.muted));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _ToolButton(
          icon: 'grid',
          tooltip: '英雄池',
          onTap: () => _open(ref, SheetKind.pool),
        ),
        _ToolButton(
          icon: muted ? 'speakerMute' : 'speaker',
          tooltip: muted ? '音效：关' : '音效：开',
          active: !muted,
          onTap: () {
            ref.read(settingsProvider.notifier).toggleMuted();
            Haptics.light();
          },
        ),
        _ToolButton(
          icon: 'settings',
          tooltip: '设置',
          onTap: () => _open(ref, SheetKind.settings),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final String icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: VapSizes.tabBarHeight,
          child: Center(
            child: VapIcon(
              icon,
              size: 18,
              color: active ? VapColors.teal : VapColors.text2,
            ),
          ),
        ),
      ),
    );
  }
}

/// 顶部栏：模式栏（可横滑）+ 工具按钮。
class TopBar extends StatelessWidget {
  const TopBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: VapSizes.tabBarHeight,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF111B28), Color(0xFF0B131D)],
        ),
        border: Border(bottom: BorderSide(color: VapColors.line)),
      ),
      child: const Row(
        children: <Widget>[
          Expanded(child: ModeTabs()),
          ToolsBar(),
        ],
      ),
    );
  }
}
