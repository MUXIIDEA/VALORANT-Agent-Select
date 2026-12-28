import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';

/// 顶部轻提示（不遮挡底部主按钮）。
class ToastStack extends ConsumerWidget {
  const ToastStack({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toasts = ref.watch(toastProvider);
    if (toasts.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[for (final item in toasts) _Toast(item: item)],
        ),
      ),
    );
  }
}

class _Toast extends StatelessWidget {
  const _Toast({required this.item});

  final ToastItem item;

  @override
  Widget build(BuildContext context) {
    final accent = switch (item.kind) {
      ToastKind.warn => VapColors.red,
      ToastKind.good => VapColors.good,
      ToastKind.info => VapColors.teal,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF509111B),
        border: Border.all(color: VapColors.line2),
        borderRadius: BorderRadius.circular(VapSizes.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 3,
            height: 16,
            margin: const EdgeInsets.only(right: 10),
            color: accent,
          ),
          Flexible(
            child: Text(
              item.text,
              style: const TextStyle(
                color: VapColors.text,
                fontSize: 13,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
