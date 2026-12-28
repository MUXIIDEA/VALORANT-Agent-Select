import 'package:material_ui/material_ui.dart';

import '../../models/agent.dart';
import '../../theme/tokens.dart';

/// 圆形特工头像。
///
/// 只用头像、不加载立绘（立绘解码内存大，仅结果区使用）。
class AgentAvatar extends StatelessWidget {
  const AgentAvatar({
    super.key,
    required this.agent,
    this.size = 56,
    this.borderColor,
    this.borderWidth = 1,
  });

  final Agent agent;
  final double size;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: VapColors.hubFill,
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.35),
          width: borderWidth,
        ),
      ),
      child: ClipOval(
        child: Image.asset(
          agent.avatar,
          fit: BoxFit.cover,
          // 限制解码尺寸，避免 30 张头像全量解码占用内存
          cacheWidth: (size * dpr).round(),
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
