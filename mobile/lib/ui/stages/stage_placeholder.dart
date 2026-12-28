import 'package:material_ui/material_ui.dart';

import '../../models/pick_mode.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 尚未实现的模式占位（M2 补齐三连 / 骰子 / 翻卡 / 雷达）。
class StagePlaceholder extends StatelessWidget {
  const StagePlaceholder({super.key, required this.mode});

  final PickMode mode;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          VapIcon('vmark', size: 72, color: Colors.white.withValues(alpha: 0.08)),
          const SizedBox(height: 16),
          Text(
            '「${mode.label}」即将支持',
            style: const TextStyle(
              color: VapColors.text2,
              fontSize: 15,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '当前版本已支持「旋转选人」「三连锁定」「雷达锁定」「翻卡选人」',
            style: TextStyle(color: VapColors.text3, fontSize: 12, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}
