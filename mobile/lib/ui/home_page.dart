import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/pick_mode.dart';
import '../providers/session_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/ui_providers.dart';
import '../theme/tokens.dart';
import 'panels/primary_actions.dart';
import 'panels/result_panel.dart';
import 'panels/tools_bar.dart';
import 'sheets/help_sheet.dart';
import 'sheets/history_sheet.dart';
import 'sheets/pool_sheet.dart';
import 'sheets/settings_sheet.dart';
import 'stages/card_flip.dart';
import 'stages/dice_roll.dart';
import 'stages/radar_lock.dart';
import 'stages/spin_wheel.dart';
import 'stages/triple_lock.dart';
import 'widgets/toast_stack.dart';

/// 主界面。
///
/// 布局规则（与需求报告 §3.5 一致）：
/// - 竖屏：模式栏 / 舞台 / 结果区 / 底部主按钮 上下分栏；
/// - 横屏与平板（宽 ≥ 600dp 或 宽 > 高）：左舞台、右结果区与操作区。
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  /// 宽 ≥ 该值时按横屏布局（覆盖「竖屏平板」）。
  static const double wideBreakpoint = 600;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = ref.watch(sheetProvider);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= wideBreakpoint || size.width > size.height;

    return PopScope(
      // 抽屉打开时，返回键只关抽屉，不退出应用
      canPop: sheet == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(sheetProvider.notifier).close();
      },
      child: Scaffold(
        backgroundColor: VapColors.bg0,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const TopBar(),
                  Expanded(
                    child: wide ? const _WideBody() : const _TallBody(),
                  ),
                ],
              ),
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(child: ToastStack()),
              ),
              const _KeepAwake(),
              if (sheet != null) _SheetOverlay(kind: sheet),
            ],
          ),
        ),
      ),
    );
  }
}

/// 竖屏：上舞台（5）下结果区（4）+ 底部操作区。
class _TallBody extends StatelessWidget {
  const _TallBody();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Expanded(flex: 5, child: _Stage()),
        const Expanded(flex: 4, child: ResultPanel(compact: true)),
        const PrimaryActions(),
      ],
    );
  }
}

/// 横屏 / 平板：左舞台（55%）右结果区与操作区（45%）。
///
/// 横屏右侧宽度窄、可用高度被底部按钮区压缩，结果区改用 compact 模式
///（字号与内边距收紧、立绘 cover 铺满），避免立绘缩成细线、大字溢出。
class _WideBody extends StatelessWidget {
  const _WideBody();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Expanded(flex: 55, child: _Stage()),
        Container(width: 1, color: VapColors.line),
        const Expanded(
          flex: 45,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: ResultPanel(compact: true)),
              PrimaryActions(),
            ],
          ),
        ),
      ],
    );
  }
}

/// 舞台：按当前模式分发（五种模式均已实现）。
class _Stage extends ConsumerWidget {
  const _Stage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(sessionProvider.select((s) => s.mode));
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.15),
          radius: 1.05,
          colors: <Color>[Color(0xFF102033), VapColors.bg0],
        ),
      ),
      child: switch (mode) {
        PickMode.spin => const SpinWheel(),
        PickMode.triple => const TripleLock(),
        PickMode.dice => const DiceRoll(),
        PickMode.flip => const CardFlip(),
        PickMode.radar => const RadarLock(),
      },
    );
  }
}

/// 抽屉遮罩 + 内容。点击遮罩关闭。
class _SheetOverlay extends ConsumerWidget {
  const _SheetOverlay({required this.kind});

  final SheetKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => ref.read(sheetProvider.notifier).close(),
            child: Container(color: const Color(0xB303070C)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: switch (kind) {
            SheetKind.pool => const PoolSheet(),
            SheetKind.history => const HistorySheet(),
            SheetKind.settings => const SettingsSheet(),
            SheetKind.help => const HelpSheet(),
          },
        ),
      ],
    );
  }
}

/// 屏幕常亮（手机端新增，默认开启）。
///
/// 插件缺失或测试环境下静默降级，绝不影响主流程。
class _KeepAwake extends ConsumerStatefulWidget {
  const _KeepAwake();

  @override
  ConsumerState<_KeepAwake> createState() => _KeepAwakeState();
}

class _KeepAwakeState extends ConsumerState<_KeepAwake> {
  @override
  void initState() {
    super.initState();
    _apply(ref.read(settingsProvider).keepScreenOn);
  }

  @override
  void dispose() {
    _apply(false);
    super.dispose();
  }

  Future<void> _apply(bool enable) async {
    try {
      await WakelockPlus.toggle(enable: enable);
    } catch (_) {
      // 插件缺失 / 测试环境：忽略
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      settingsProvider.select((s) => s.keepScreenOn),
      (previous, next) => _apply(next),
    );
    return const SizedBox.shrink();
  }
}
