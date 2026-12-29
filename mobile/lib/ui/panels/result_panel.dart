import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/session.dart' as engine;
import '../../models/agent.dart';
import '../../providers/app_providers.dart';
import '../../providers/session_provider.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 结果区：展示本局抽中特工的大立绘、中英文名、定位，以及剩余英雄与局数。
///
/// 与桌面版 `ResultPanel.vue` 的信息结构一致；竖屏（compact）下压缩字号与内边距。
class ResultPanel extends ConsumerWidget {
  const ResultPanel({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(agentsProvider);
    final agent = session.lastPickId == null ? null : catalog.byId[session.lastPickId!];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: _Art(agent: agent, compact: compact)),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 24,
            vertical: 8,
          ),
          child: _Info(
            agent: agent,
            remaining: engine.remainingCount(session),
            enabled: session.enabledIds.length,
            round: engine.roundLabel(session),
            compact: compact,
          ),
        ),
      ],
    );
  }
}

/// 立绘区：特工主题色渐变 + 棱晶碎片 + 立绘 + 底部压暗。
///
/// - 宽裕布局（compact=false，竖屏大屏 / 平板横屏）：立绘 `BoxFit.contain` 完整展示；
/// - 紧凑布局（compact=true，手机横屏）：立绘改 `BoxFit.cover` 铺满立绘区，
///   避免竖图在矮宽容器里被 contain 成一根细线。
class _Art extends StatelessWidget {
  const _Art({required this.agent, required this.compact});

  final Agent? agent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = (agent != null && agent!.accent.isNotEmpty)
        ? VapColors.parseHex(agent!.accent.first, fallback: VapColors.bg3)
        : VapColors.bg3;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[accent, VapColors.bg2],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(painter: _ShardsPainter(accent)),
          if (agent != null)
            LayoutBuilder(
              builder: (context, constraints) {
                final dpr = MediaQuery.devicePixelRatioOf(context);
                // 解码宽度上限始终按容器宽度，避免 30 张立绘全量解码占内存
                final cacheWidth = (constraints.maxWidth * dpr).round();
                if (compact) {
                  // 手机横屏：立绘区矮而宽，contain 会让竖图缩成细线；
                  // 改用 cover 铺满，裁切左右边缘，视觉饱满。
                  return SizedBox.expand(
                    child: Image.asset(
                      agent!.splash,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      cacheWidth: cacheWidth,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  );
                }
                // 竖屏 / 平板大屏：contain 完整展示全身立绘
                return Align(
                  alignment: Alignment.topCenter,
                  child: Image.asset(
                    agent!.splash,
                    fit: BoxFit.contain,
                    height: constraints.maxHeight * 0.96,
                    cacheWidth: cacheWidth,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                );
              },
            )
          else
            const _IdleHint(),
          // 底部压暗，保证文字可读
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0x00080E16),
                  Color(0xCC080E16),
                  Color(0xF7080E16),
                ],
                stops: <double>[0.38, 0.66, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdleHint extends StatelessWidget {
  const _IdleHint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          VapIcon('vmark', size: 96, color: Colors.white.withValues(alpha: 0.07)),
          const SizedBox(height: 18),
          const Text(
            '点击下方按钮开始选人',
            style: TextStyle(color: VapColors.text3, fontSize: 13, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}

/// 棱晶碎片：与桌面版 `.shard--1/2/3` 的多边形与渐变一致。
class _ShardsPainter extends CustomPainter {
  const _ShardsPainter(this.accent);

  final Color accent;

  Path _poly(Size size, double x0, double y0, double w, double h, List<Offset> pts) {
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final p = Offset(x0 * size.width + pts[i].dx * w * size.width,
          y0 * size.height + pts[i].dy * h * size.height);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // shard--1
    final p1 = _poly(size, -0.10, 0.06, 0.72, 0.48, <Offset>[
      const Offset(0, 0.64),
      const Offset(0.78, 0),
      const Offset(1, 0.34),
      const Offset(0.22, 1),
    ]);
    canvas.drawPath(
      p1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[accent, VapColors.teal.withValues(alpha: 0.22)],
        ).createShader(Offset.zero & size),
    );

    // shard--2
    final p2 = _poly(size, 0.48, 0.18, 0.64, 0.54, <Offset>[
      const Offset(0.18, 0),
      const Offset(1, 0.26),
      const Offset(0.62, 1),
      const Offset(0, 0.46),
    ]);
    canvas.drawPath(
      p2,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            accent.withValues(alpha: 0.62),
            VapColors.teal.withValues(alpha: 0.14),
          ],
        ).createShader(Offset.zero & size),
    );

    // shard--3
    final p3 = _poly(size, 0.06, 0.38, 0.84, 0.30, <Offset>[
      const Offset(0, 0.42),
      const Offset(1, 0),
      const Offset(0.88, 1),
      const Offset(0.12, 0.78),
    ]);
    canvas.drawPath(
      p3,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: <Color>[
            VapColors.teal.withValues(alpha: 0.16),
            VapColors.teal.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_ShardsPainter oldDelegate) => oldDelegate.accent != accent;
}

class _Info extends StatelessWidget {
  const _Info({
    required this.agent,
    required this.remaining,
    required this.enabled,
    required this.round,
    required this.compact,
  });

  final Agent? agent;
  final int remaining;
  final int enabled;
  final int round;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final roundText = round.toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 26,
              height: 9,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: <Color>[VapColors.teal, VapColors.teal, Colors.transparent, Colors.transparent],
                  stops: <double>[0.0, 0.5, 0.5, 1.0],
                  tileMode: TileMode.repeated,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '本局英雄',
              style: TextStyle(
                color: VapColors.teal,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            const Text(' / ', style: TextStyle(color: VapColors.teal)),
            Text(
              agent?.nameEn ?? 'READY',
              style: const TextStyle(
                color: VapColors.teal,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
                fontFamily: VapFonts.num,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Flexible(
              child: Text(
                agent?.nameZh ?? '待选人',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: VapColors.text,
                  fontSize: compact ? 40 : 54,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  height: 1,
                ),
              ),
            ),
            if (agent != null) ...<Widget>[
              const SizedBox(width: 12),
              _RoleChip(icon: agent!.role.wire, label: agent!.roleZh),
              const SizedBox(width: 6),
              _RoleChip(label: agent!.roleEn, en: true),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            const Text(
              '剩余英雄',
              style: TextStyle(color: VapColors.text2, fontSize: 13, letterSpacing: 1),
            ),
            const SizedBox(width: 6),
            Text(
              '$remaining',
              style: const TextStyle(
                color: VapColors.teal,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1,
                fontFamily: VapFonts.num,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '/ $enabled',
              style: const TextStyle(
                color: VapColors.text2,
                fontSize: 15,
                fontFamily: VapFonts.num,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _Segments(enabled: enabled, remaining: remaining)),
            const SizedBox(width: 8),
            const Text(
              '第 ',
              style: TextStyle(color: VapColors.text2, fontSize: 13, letterSpacing: 1),
            ),
            Text(
              roundText,
              style: const TextStyle(
                color: VapColors.text,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFamily: VapFonts.num,
              ),
            ),
            const Text(
              ' 局',
              style: TextStyle(color: VapColors.text2, fontSize: 13, letterSpacing: 1),
            ),
          ],
        ),
      ],
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({this.icon, required this.label, this.en = false});

  final String? icon;
  final String label;
  final bool en;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xB80A121C),
        border: Border.all(color: VapColors.line2),
        borderRadius: BorderRadius.circular(VapSizes.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            VapIcon(icon!, size: 15, color: VapColors.text),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: en ? VapColors.text2 : VapColors.text,
              fontSize: 13,
              letterSpacing: en ? 2 : 1,
              fontFamily: en ? VapFonts.num : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// 分段进度条：一格代表一位本轮启用的特工。
class _Segments extends StatelessWidget {
  const _Segments({required this.enabled, required this.remaining});

  final int enabled;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    if (enabled <= 0) return const SizedBox(height: 8);
    return SizedBox(
      height: 8,
      child: Row(
        children: List<Widget>.generate(enabled, (index) {
          final on = index < remaining;
          return Expanded(
            child: Transform(
              transform: Matrix4.skewX(-0.42),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                color: on ? VapColors.teal : Colors.white.withValues(alpha: 0.13),
              ),
            ),
          );
        }),
      ),
    );
  }
}
