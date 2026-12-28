import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/audio.dart';
import '../../engine/haptics.dart';
import '../../models/pick_mode.dart';
import '../../providers/pick_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 模式图标名（与桌面版 TitleBar 的映射一致）。
String modeIconName(PickMode mode) {
  switch (mode) {
    case PickMode.spin:
      return 'spin';
    case PickMode.triple:
      return 'triple';
    case PickMode.dice:
      return 'dice';
    case PickMode.flip:
      return 'cards';
    case PickMode.radar:
      return 'radar';
  }
}

/// 顶部模式栏：五种模式横向可滚动，动画期间禁止切换。
class ModeTabs extends ConsumerWidget {
  const ModeTabs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(sessionProvider.select((s) => s.mode));
    final busy = ref.watch(pickProvider.select((s) => s.busy));

    return SizedBox(
      height: VapSizes.tabBarHeight,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        scrollDirection: Axis.horizontal,
        itemCount: PickMode.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 2),
        itemBuilder: (context, index) {
          final item = PickMode.values[index];
          final active = item == mode;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (busy) {
                ref
                    .read(toastProvider.notifier)
                    .show('动画进行中，暂不能切换模式', kind: ToastKind.warn);
                return;
              }
              if (active) return;
              ref.read(sessionProvider.notifier).setMode(item);
              sfx.click();
              Haptics.light();
            },
            child: Opacity(
              opacity: busy ? 0.55 : 1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? Colors.white.withValues(alpha: 0.05) : null,
                  border: Border(
                    bottom: BorderSide(
                      color: active ? VapColors.red : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    VapIcon(
                      modeIconName(item),
                      size: 17,
                      color: active ? VapColors.text : VapColors.text2,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.label,
                      style: TextStyle(
                        color: active ? VapColors.text : VapColors.text2,
                        fontSize: 14,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
