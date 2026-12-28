import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/audio.dart';
import '../../engine/haptics.dart';
import '../../engine/session.dart' as engine;
import '../../models/pending_pick.dart';
import '../../providers/pick_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 底部操作区：主按钮「下一局选人」+ 次按钮「选人记录」「重置本轮」。
///
/// 与桌面版的区别：
/// - 触发方式由 SPACE 改为点击（按钮位于拇指热区）；
/// - 「重置本轮」需要二次确认（触屏误触代价高）。
class PrimaryActions extends ConsumerWidget {
  const PrimaryActions({super.key});

  void _openSheet(WidgetRef ref, SheetKind kind) {
    if (ref.read(pickProvider).busy) {
      ref
          .read(toastProvider.notifier)
          .show('动画进行中，请稍候', kind: ToastKind.warn);
      return;
    }
    ref.read(sheetProvider.notifier).open(kind);
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    if (ref.read(pickProvider).busy) {
      ref
          .read(toastProvider.notifier)
          .show('动画进行中，请稍候', kind: ToastKind.warn);
      return;
    }
    final used = ref.read(sessionProvider).usedIds.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VapColors.bg2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VapSizes.radius),
          side: const BorderSide(color: VapColors.line2),
        ),
        title: const Text(
          '重置本轮？',
          style: TextStyle(color: VapColors.text, fontSize: 18, fontWeight: FontWeight.w900),
        ),
        content: Text(
          used == 0
              ? '本轮还没有抽中任何特工，重置会重新洗牌卡阵。'
              : '本轮已抽中 $used 位。重置后已用清空、卡阵重新洗牌，选人记录保留。',
          style: const TextStyle(color: VapColors.text2, fontSize: 14, height: 1.6),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消', style: TextStyle(color: VapColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('重置', style: TextStyle(color: VapColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    ref.read(sessionProvider.notifier).resetRound();
    sfx.click();
    Haptics.light();
    ref
        .read(toastProvider.notifier)
        .show('已重置本轮，历史记录保留', kind: ToastKind.good);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pick = ref.watch(pickProvider);
    final session = ref.watch(sessionProvider);
    final poolEmpty = session.enabledIds.isEmpty;
    final complete = engine.isRoundComplete(session);

    final label = pick.busy
        ? '选人中…'
        : poolEmpty
            ? '请先启用特工'
            : complete
                ? '本轮已抽完'
                : '下一局选人';
    final canPick = !pick.busy && !poolEmpty && !complete;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            height: VapSizes.primaryButtonHeight,
            child: _PrimaryButton(
              label: label,
              enabled: canPick,
              onTap: () =>
                  ref.read(pickProvider.notifier).trigger(PickSource.button),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _GhostButton(
                  icon: 'history',
                  label: '选人记录',
                  onTap: () => _openSheet(ref, SheetKind.history),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GhostButton(
                  icon: 'reset',
                  label: '重置本轮',
                  highlight: complete,
                  onTap: () => _confirmReset(context, ref),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 主按钮：红色渐变 + 右下切角（与桌面版 clip-path 一致）。
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = enabled
        ? const <Color>[Color(0xFFFF5563), Color(0xFFF53A4A)]
        : const <Color>[Color(0xFF5A6470), Color(0xFF444C56)];
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: ClipPath(
        clipper: _CutCornerClipper(),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const VapIcon('shuffle', size: 20, color: Colors.white),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CutCornerClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const cut = 13.0;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - cut)
      ..lineTo(size.width - cut, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_CutCornerClipper oldClipper) => false;
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final accent = highlight ? VapColors.teal : VapColors.text;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: VapSizes.secondaryButtonHeight,
        decoration: BoxDecoration(
          color: const Color(0xE60F1A28),
          border: Border.all(color: highlight ? VapColors.teal : VapColors.line2),
          borderRadius: BorderRadius.circular(VapSizes.radius),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            VapIcon(icon, size: 16, color: accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: accent, fontSize: 14, letterSpacing: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
