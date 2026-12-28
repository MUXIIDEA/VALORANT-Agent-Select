import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 底部抽屉骨架：标题栏 + 内容 + 可选底栏。
///
/// 桌面版用居中模态框；手机端改为底部抽屉，单手可关闭。
class SheetScaffold extends ConsumerWidget {
  const SheetScaffold({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.subtitle,
    this.footer,
  });

  final String icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFF101C2B), VapColors.bg1],
          ),
          border: Border(top: BorderSide(color: VapColors.line2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              height: 2,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[VapColors.red, VapColors.teal],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
              child: Row(
                children: <Widget>[
                  VapIcon(icon, size: 20, color: VapColors.text),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: VapColors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (subtitle != null)
                    Expanded(
                      child: Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: VapColors.text3,
                          fontSize: 12,
                          letterSpacing: 1,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => ref.read(sheetProvider.notifier).close(),
                    child: const SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: VapIcon('close', size: 18, color: VapColors.text2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: VapColors.line),
            Flexible(child: child),
            if (footer != null) ...<Widget>[
              const Divider(height: 1, color: VapColors.line),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: footer!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 抽屉里的次按钮（与桌面版 `.btn--ghost` 一致）。
class SheetButton extends StatelessWidget {
  const SheetButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.danger = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final String? icon;
  final bool danger;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? VapColors.text3
        : danger
            ? VapColors.red
            : VapColors.text;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xE60F1A28),
          border: Border.all(color: danger ? VapColors.red : VapColors.line2),
          borderRadius: BorderRadius.circular(VapSizes.radius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              VapIcon(icon!, size: 16, color: color),
              const SizedBox(width: 8),
            ],
            Text(label, style: TextStyle(color: color, fontSize: 14, letterSpacing: 1.5)),
          ],
        ),
      ),
    );
  }
}
