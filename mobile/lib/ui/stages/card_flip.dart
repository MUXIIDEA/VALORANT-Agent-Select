import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/audio.dart';
import '../../engine/haptics.dart';
import '../../models/agent.dart';
import '../../models/pending_pick.dart';
import '../../models/pick_mode.dart';
import '../../providers/app_providers.dart';
import '../../providers/pick_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/settings_provider.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 翻卡选人：卡阵背面朝上，点选一张翻开即为本局结果。
///
/// 卡位顺序来自 `session.flipBoard`（洗牌后固定，启用池变更时保留旧卡位），
/// 因此同一轮内未翻开的卡不会乱跳。
class CardFlip extends ConsumerStatefulWidget {
  const CardFlip({super.key});

  @override
  ConsumerState<CardFlip> createState() => _CardFlipState();
}

class _CardFlipState extends ConsumerState<CardFlip> {
  /// 正在翻开中的特工（动画结束后才计入已用）。
  String? _revealingId;
  PendingPick? _pending;
  double _scale = 1;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _wait(int milliseconds) async {
    final scaled = (milliseconds * _scale).round();
    if (scaled <= 0) return;
    await Future<void>.delayed(Duration(milliseconds: scaled));
  }

  Future<void> _run(PendingPick pick) async {
    final board = ref.read(sessionProvider).flipBoard;
    if (!board.contains(pick.targetId)) {
      ref.read(pickProvider.notifier).abort('目标特工不在卡阵中');
      return;
    }
    _pending = pick;
    _scale = ref.read(settingsProvider).animScale;
    if (mounted) setState(() => _revealingId = pick.targetId);
    sfx.flip();
    Haptics.light();
    await _wait(520);
    if (_disposed) return;
    _pending = null;
    ref.read(pickProvider.notifier).finish();
    if (mounted) setState(() => _revealingId = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PickUiState>(pickProvider, (previous, next) {
      final pick = next.pending;
      if (pick != null && pick.mode == PickMode.flip && pick.seq != _pending?.seq) {
        _run(pick);
      }
    });
    ref.listen(sessionProvider, (previous, next) {
      if (next.lastPickId == null && _revealingId != null && mounted) {
        setState(() => _revealingId = null);
      }
    });

    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(agentsProvider);
    final busy = ref.watch(pickProvider.select((s) => s.busy));
    final board = session.flipBoard;
    final used = session.usedIds.toSet();

    final n = board.length;
    final cols = n <= 6 ? 3 : (n <= 12 ? 4 : (n <= 20 ? 5 : 6));
    final rows = math.max(1, (n / cols).ceil());
    final unflipped = board.where((id) => !used.contains(id) && id != _revealingId).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        children: <Widget>[
          const Text(
            '点底部按钮随机翻一张，或直接点选任意卡背；翻开的特工即本局结果',
            textAlign: TextAlign.center,
            style: TextStyle(color: VapColors.text2, fontSize: 12, letterSpacing: 1, height: 1.5),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(border: Border.all(color: VapColors.line2)),
            child: Text(
              '未翻开 $unflipped / $n',
              style: const TextStyle(
                color: VapColors.teal,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                fontFamily: VapFonts.num,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: n == 0
                ? const Center(
                    child: Text(
                      '请先在「英雄池」启用特工',
                      style: TextStyle(color: VapColors.text2, fontSize: 13, letterSpacing: 1),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      // 与桌面版一致：按可用宽高取较小者，保证整副卡阵不出现滚动
                      final byWidth = constraints.maxWidth * 0.96;
                      final byHeight = constraints.maxHeight * 0.92 * (cols / rows) * 0.72;
                      final width = math.max(80.0, math.min(byWidth, byHeight));
                      return Center(
                        child: SingleChildScrollView(
                          child: SizedBox(
                            width: width,
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: n,
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.72,
                              ),
                              itemBuilder: (context, index) {
                                final id = board[index];
                                final agent = catalog.byId[id];
                                if (agent == null) return const SizedBox.shrink();
                                final flipped = used.contains(id) || id == _revealingId;
                                return _FlipCard(
                                  key: ValueKey<String>('card-$id'),
                                  agent: agent,
                                  flipped: flipped,
                                  scale: _scale,
                                  onTap: busy || flipped
                                      ? null
                                      : () => ref
                                          .read(pickProvider.notifier)
                                          .trigger(PickSource.card, agentId: id),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 单张卡：背面（V 标 + 斜线纹理）/ 正面（头像 + 名字 + 定位 + 已抽中标记）。
class _FlipCard extends StatelessWidget {
  const _FlipCard({
    super.key,
    required this.agent,
    required this.flipped,
    required this.scale,
    required this.onTap,
  });

  final Agent agent;
  final bool flipped;
  final double scale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: flipped ? math.pi : 0),
        duration: Duration(milliseconds: (500 * scale).round()),
        curve: Curves.easeOutCubic,
        builder: (context, angle, _) {
          final showFront = angle > math.pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(angle),
            child: showFront
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: _CardFront(agent: agent),
                  )
                : const _CardBack(),
          );
        },
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF17283D), Color(0xFF0C1521)],
        ),
        border: Border.all(color: VapColors.teal.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(VapSizes.radius),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const CustomPaint(painter: _HatchPainter()),
          Center(
            child: VapIcon(
              'vmark',
              size: 30,
              color: VapColors.teal.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.agent});

  final Agent agent;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B131D),
        border: Border.all(color: VapColors.red),
        borderRadius: BorderRadius.circular(VapSizes.radius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VapSizes.radius - 1),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            LayoutBuilder(
              builder: (context, constraints) => Image.asset(
                agent.avatar,
                fit: BoxFit.cover,
                cacheWidth: (constraints.maxWidth * dpr).round(),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Colors.transparent, Color(0xEB060B12)],
                  stops: <double>[0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 14,
              child: Text(
                agent.nameZh,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  shadows: <Shadow>[
                    Shadow(color: Color(0xE6000000), blurRadius: 8, offset: Offset(0, 2)),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 2,
              child: Text(
                agent.roleZh,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: VapColors.text2,
                  fontSize: 10,
                  letterSpacing: 1,
                ),
              ),
            ),
            Positioned(
              top: 5,
              right: 5,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: VapColors.red,
                ),
                child: const Center(
                  child: VapIcon('check', size: 12, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 卡背斜线纹理（与桌面版 `repeating-linear-gradient(±45deg)` 一致）。
class _HatchPainter extends CustomPainter {
  const _HatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 1
      ..color = VapColors.teal.withValues(alpha: 0.07);
    const gap = 11.0;
    final span = size.width + size.height;
    for (var d = -span; d < span; d += gap) {
      canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), paint);
      canvas.drawLine(Offset(d + size.height, 0), Offset(d, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_HatchPainter oldDelegate) => false;
}
