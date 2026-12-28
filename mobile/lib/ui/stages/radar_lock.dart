import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/audio.dart';
import '../../engine/haptics.dart';
import '../../engine/random.dart';
import '../../engine/session.dart' as engine;
import '../../engine/wheel_math.dart';
import '../../models/agent.dart';
import '../../models/pending_pick.dart';
import '../../models/pick_mode.dart';
import '../../providers/app_providers.dart';
import '../../providers/pick_provider.dart';
import '../../providers/session_provider.dart';
import '../../providers/settings_provider.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';

/// 动画与绘制共享的可变模型（由 `_tick` 通知重绘）。
class _RadarModel {
  List<String> ids = const <String>[];
  Map<String, Offset> points = const <String, Offset>{};
  Map<String, ui.Image> images = const <String, ui.Image>{};
  Map<String, Agent> agents = const <String, Agent>{};

  String? targetId;
  String? lockedId;
  Set<String> candidates = const <String>{};

  double sweepDeg = 0;
  double lockCx = 0;
  double lockCy = 0;
  double lockR = 0;
  double dimAlpha = 1;
  int phase = 0;
  bool running = false;
}

/// 雷达锁定：三段式收窄。
///
/// - 0~50%：广域扫描，所有点头像微亮；
/// - 50~83%：锁定圈收窄到 3~5 个候选点，其余变暗；
/// - 83~100%：收束到目标点，红框 + LOCKED。
///
/// 点的位置由 agentId 哈希决定（同轮内不乱跳），再做最小间距松弛避免头像重叠。
class RadarLock extends ConsumerStatefulWidget {
  const RadarLock({super.key});

  @override
  ConsumerState<RadarLock> createState() => _RadarLockState();
}

class _RadarLockState extends ConsumerState<RadarLock>
    with SingleTickerProviderStateMixin {
  static const double _rad = math.pi / 180;

  late final AnimationController _controller;
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);
  final _RadarModel _model = _RadarModel();

  PendingPick? _pending;
  double _scale = 1;
  double _duration = 3000;
  double _lastBlipAt = -1000;
  int _lastPhase = 1;
  Offset _centroid = Offset.zero;
  double _coverR = 0.9;
  Offset _target = Offset.zero;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)..addListener(_onTick);
    _loadImages();
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    _tick.dispose();
    super.dispose();
  }

  Future<void> _loadImages() async {
    final catalog = ref.read(agentsProvider);
    for (final agent in catalog.agents) {
      try {
        final data = await rootBundle.load(agent.avatar);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        if (_disposed) return;
        _model.images = <String, ui.Image>{..._model.images, agent.id: frame.image};
        _tick.value++;
      } catch (_) {
        // 缺图时只画色块
      }
    }
  }

  /// FNV-1a 32 位哈希（与桌面版 `hashId` 一致）。
  static int _hashId(String id) {
    var h = 2166136261;
    for (final unit in id.codeUnits) {
      h ^= unit;
      h = (h * 16777619) & 0xFFFFFFFF;
    }
    return h;
  }

  /// 点的位置（相对雷达半径 R 的归一化坐标）。
  static Map<String, Offset> layoutPoints(List<String> ids) {
    final xs = <double>[];
    final ys = <double>[];
    for (final id in ids) {
      final h = _hashId(id);
      final ang = (h % 360) * _rad;
      final r = 0.2 + 0.66 * (((h >> 9) % 1000) / 1000);
      xs.add(math.cos(ang) * r);
      ys.add(math.sin(ang) * r);
    }
    final minDist = ids.length > 18 ? 0.2 : 0.25;
    for (var iter = 0; iter < 60; iter++) {
      for (var i = 0; i < ids.length; i++) {
        for (var j = i + 1; j < ids.length; j++) {
          final dx = xs[j] - xs[i];
          final dy = ys[j] - ys[i];
          final raw = math.sqrt(dx * dx + dy * dy);
          final d = raw == 0 ? 0.0001 : raw;
          if (d < minDist) {
            final push = (minDist - d) / 2;
            final ux = dx / d;
            final uy = dy / d;
            xs[i] -= ux * push;
            ys[i] -= uy * push;
            xs[j] += ux * push;
            ys[j] += uy * push;
          }
        }
      }
      for (var i = 0; i < ids.length; i++) {
        final r = math.sqrt(xs[i] * xs[i] + ys[i] * ys[i]);
        final safeR = r == 0 ? 0.0001 : r;
        final clamped = math.min(0.86, math.max(0.22, r));
        xs[i] = (xs[i] / safeR) * clamped;
        ys[i] = (ys[i] / safeR) * clamped;
      }
    }
    return <String, Offset>{
      for (var i = 0; i < ids.length; i++) ids[i]: Offset(xs[i], ys[i]),
    };
  }

  void _onTick() {
    final t = _controller.value;
    final elapsed = t * _duration;
    _model.sweepDeg = (elapsed / 1000) * 300;

    if (t < 0.5) {
      _model.phase = 1;
      _model.dimAlpha = 1;
      _model.lockCx = 0;
      _model.lockCy = 0;
      _model.lockR = 0.92;
    } else if (t < 0.83) {
      _model.phase = 2;
      final k = easeOutCubic((t - 0.5) / 0.33);
      _model.lockCx = _centroid.dx * k;
      _model.lockCy = _centroid.dy * k;
      _model.lockR = 0.92 + (_coverR - 0.92) * k;
      _model.dimAlpha = 1 - 0.72 * k;
    } else {
      _model.phase = 3;
      final k = easeOutCubic((t - 0.83) / 0.17);
      _model.lockCx = _centroid.dx + (_target.dx - _centroid.dx) * k;
      _model.lockCy = _centroid.dy + (_target.dy - _centroid.dy) * k;
      _model.lockR = _coverR + (0.12 - _coverR) * k;
      _model.dimAlpha = 0.28;
    }

    if (_model.phase != _lastPhase) {
      _lastPhase = _model.phase;
      sfx.blip(_model.phase == 2 ? 660 : 990);
      Haptics.light();
    }
    if (_model.phase == 1 && elapsed - _lastBlipAt > 210) {
      _lastBlipAt = elapsed;
      sfx.blip(520 + defaultRng.nextInt(141));
    }
    _tick.value++;
  }

  Future<void> _wait(int milliseconds) async {
    final scaled = (milliseconds * _scale).round();
    if (scaled <= 0) return;
    await Future<void>.delayed(Duration(milliseconds: scaled));
  }

  Future<void> _run(PendingPick pick) async {
    final ids = engine.availableIds(ref.read(sessionProvider));
    final map = layoutPoints(ids);
    final target = map[pick.targetId];
    if (target == null) {
      ref.read(pickProvider.notifier).abort('目标特工不在雷达盘上');
      return;
    }

    _pending = pick;
    _scale = ref.read(settingsProvider).animScale;
    _model
      ..ids = ids
      ..points = map
      ..targetId = pick.targetId
      ..lockedId = null
      ..running = true
      ..dimAlpha = 1
      ..phase = 1
      ..lockCx = 0
      ..lockCy = 0
      ..lockR = 0.92;
    _target = target;
    _tick.value++;

    if (ids.length == 1) {
      // 只有一个候选：直接锁定
      _model
        ..candidates = <String>{pick.targetId}
        ..lockCx = target.dx
        ..lockCy = target.dy
        ..lockR = 0.12
        ..phase = 3;
      _tick.value++;
      await _wait(420);
      if (_disposed) return;
      _model
        ..running = false
        ..lockedId = pick.targetId;
      _tick.value++;
      sfx.lock();
      Haptics.medium();
      await _wait(350);
      if (_disposed) return;
      _pending = null;
      ref.read(pickProvider.notifier).finish();
      return;
    }

    final others = ids.where((id) => id != pick.targetId).toList(growable: false);
    final extra = defaultRng.sampleWithoutReplacement(others, math.min(4, others.length));
    final candidateList = defaultRng.shuffle(<String>[pick.targetId, ...extra]);
    _model.candidates = candidateList.toSet();

    final candPts = <Offset>[
      for (final id in candidateList)
        if (map[id] != null) map[id]!,
    ];
    var cx = 0.0;
    var cy = 0.0;
    for (final p in candPts) {
      cx += p.dx;
      cy += p.dy;
    }
    _centroid = Offset(cx / candPts.length, cy / candPts.length);
    var far = 0.0;
    for (final p in candPts) {
      far = math.max(far, (p - _centroid).distance);
    }
    _coverR = far + 0.11;

    _duration = 3000 * _scale;
    _lastBlipAt = -1000;
    _lastPhase = 1;
    sfx.spinStart();

    _controller.duration = Duration(milliseconds: _duration.round());
    await _controller.forward(from: 0);
    if (_disposed) return;

    _model
      ..running = false
      ..lockedId = pick.targetId
      ..candidates = <String>{pick.targetId}
      ..lockCx = target.dx
      ..lockCy = target.dy
      ..lockR = 0.12
      ..phase = 3
      ..dimAlpha = 0.28;
    _tick.value++;
    sfx.lock();
    Haptics.medium();
    await _wait(350);
    if (_disposed) return;
    _pending = null;
    ref.read(pickProvider.notifier).finish();
  }

  void _resetLock() {
    _model
      ..lockedId = null
      ..targetId = null
      ..candidates = const <String>{}
      ..lockR = 0
      ..dimAlpha = 1
      ..phase = 0;
    _tick.value++;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PickUiState>(pickProvider, (previous, next) {
      final pick = next.pending;
      if (pick != null && pick.mode == PickMode.radar && pick.seq != _pending?.seq) {
        _run(pick);
      }
    });
    ref.listen(sessionProvider, (previous, next) {
      if (next.lastPickId == null && (_model.lockedId != null || _model.targetId != null)) {
        _resetLock();
      }
    });

    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(agentsProvider);
    final busy = ref.watch(pickProvider.select((s) => s.busy));

    final ids = <String>[...engine.availableIds(session)];
    final locked = _model.lockedId;
    if (locked != null && !ids.contains(locked)) ids.add(locked);
    if (!listEquals(ids, _model.ids)) {
      _model
        ..ids = ids
        ..points = layoutPoints(ids);
    }
    _model.agents = catalog.byId;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = math.min(constraints.maxWidth, constraints.maxHeight);
                if (side <= 0) return const SizedBox.shrink();
                return Center(
                  child: SizedBox.square(
                    dimension: side,
                    child: GestureDetector(
                      onTap: busy
                          ? null
                          : () => ref
                              .read(pickProvider.notifier)
                              .trigger(PickSource.button),
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _RadarPainter(model: _model, repaint: _tick),
                            ),
                          ),
                          if (session.enabledIds.isEmpty)
                            const Center(
                              child: Text(
                                '请先在「英雄池」启用特工',
                                style: TextStyle(
                                  color: VapColors.text2,
                                  fontSize: 13,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          _RadarButton(
            key: const ValueKey<String>('stage-start'),
            busy: busy,
            onTap: () => ref.read(pickProvider.notifier).trigger(PickSource.button),
          ),
        ],
      ),
    );
  }
}

class _RadarButton extends StatelessWidget {
  const _RadarButton({super.key, required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        height: VapSizes.secondaryButtonHeight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: const Color(0xE60F1A28),
          border: Border.all(color: busy ? VapColors.line : VapColors.line2),
          borderRadius: BorderRadius.circular(VapSizes.radius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            VapIcon('radar', size: 16, color: busy ? VapColors.text3 : VapColors.text),
            const SizedBox(width: 8),
            Text(
              busy ? '扫描中…' : '雷达锁定',
              style: TextStyle(
                color: busy ? VapColors.text3 : VapColors.text,
                fontSize: 14,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 雷达绘制。几何与配色与桌面版 `RadarLock.vue` 的 `draw()` 一一对应。
class _RadarPainter extends CustomPainter {
  _RadarPainter({required this.model, required Listenable repaint})
      : super(repaint: repaint);

  final _RadarModel model;

  static const double _rad = math.pi / 180;

  void _drawPoint(
    Canvas canvas,
    String id,
    double x,
    double y,
    double r,
    double alpha,
    bool isCandidate,
    bool isTarget,
  ) {
    final center = Offset(x, y);
    final rect = Rect.fromCircle(center: center, radius: r);

    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    canvas.drawRect(
      rect,
      Paint()..color = const Color(0xFF0D1622).withValues(alpha: alpha),
    );
    final image = model.images[id];
    if (image != null) {
      // 用画笔透明度实现整体压暗，避免每帧 saveLayer（30 个点 × 60fps 开销大）
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        rect,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: alpha),
      );
    }
    canvas.restore();

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isTarget ? 3 : isCandidate ? 2.2 : 1.2
        ..color = (isTarget
                ? VapColors.red
                : isCandidate
                    ? VapColors.teal
                    : Colors.white.withValues(alpha: 0.4))
            .withValues(alpha: (isTarget || isCandidate ? 1 : alpha)),
    );

    if (isTarget) {
      final s = r * 1.75;
      final len = s * 0.42;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = VapColors.red;
      for (final sign in const <Offset>[
        Offset(-1, -1),
        Offset(1, -1),
        Offset(1, 1),
        Offset(-1, 1),
      ]) {
        final path = Path()
          ..moveTo(x + sign.dx * s, y + sign.dy * (s - len))
          ..lineTo(x + sign.dx * s, y + sign.dy * s)
          ..lineTo(x + sign.dx * (s - len), y + sign.dy * s);
        canvas.drawPath(path, paint);
      }
    }
  }

  void _drawDashedCircle(Canvas canvas, double radius, Paint paint) {
    const dash = 7.0;
    const gap = 6.0;
    final circumference = 2 * math.pi * radius;
    final count = math.max(1, (circumference / (dash + gap)).floor());
    final step = 2 * math.pi / count;
    final sweep = step * (dash / (dash + gap));
    for (var i = 0; i < count; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius),
        i * step,
        sweep,
        false,
        paint,
      );
    }
  }

  void _drawSweep(Canvas canvas, double R, double deg) {
    final a = (deg - 90) * _rad;
    const slices = 26;
    for (var i = 0; i < slices; i++) {
      final a0 = a - (i + 1) * 0.05;
      final a1 = a - i * 0.05;
      final path = Path()
        ..moveTo(0, 0)
        ..arcTo(Rect.fromCircle(center: Offset.zero, radius: R * 0.96), a0, a1 - a0, false)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = VapColors.teal.withValues(alpha: 0.2 * (1 - i / slices)),
      );
    }
    canvas.drawLine(
      Offset.zero,
      Offset(math.cos(a) * R * 0.96, math.sin(a) * R * 0.96),
      Paint()
        ..strokeWidth = 2
        ..color = VapColors.teal.withValues(alpha: 0.95),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 2;
    final R = c * 0.94;
    final pr = R * 0.068;

    canvas.save();
    canvas.translate(c, c);

    // 底盘
    canvas.drawCircle(
      Offset.zero,
      R,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0xF2162A3C), Color(0xF7080F18)],
          stops: <double>[0.05, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: R)),
    );
    canvas.drawCircle(
      Offset.zero,
      R,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, R * 0.008)
        ..color = VapColors.teal.withValues(alpha: 0.6),
    );

    // 同心圆与十字线
    for (final f in <double>[0.25, 0.5, 0.75]) {
      canvas.drawCircle(
        Offset.zero,
        R * f,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = VapColors.teal.withValues(alpha: 0.16),
      );
    }
    final cross = Paint()
      ..strokeWidth = 1
      ..color = VapColors.teal.withValues(alpha: 0.18);
    canvas.drawLine(Offset(-R, 0), Offset(R, 0), cross);
    canvas.drawLine(Offset(0, -R), Offset(0, R), cross);

    // 外圈刻度
    for (var i = 0; i < 72; i++) {
      final a = (i / 72) * math.pi * 2;
      final major = i % 6 == 0;
      final r1 = R * (major ? 0.925 : 0.955);
      final r2 = R * 0.98;
      canvas.drawLine(
        Offset(math.cos(a) * r1, math.sin(a) * r1),
        Offset(math.cos(a) * r2, math.sin(a) * r2),
        Paint()
          ..strokeWidth = major ? 1.6 : 1
          ..color = major
              ? VapColors.teal.withValues(alpha: 0.75)
              : Colors.white.withValues(alpha: 0.16),
      );
    }

    // 头像点
    for (final id in model.ids) {
      final p = model.points[id];
      if (p == null) continue;
      final isTarget = id == model.targetId || id == model.lockedId;
      final isCandidate = model.candidates.contains(id);
      _drawPoint(
        canvas,
        id,
        p.dx * R,
        p.dy * R,
        pr,
        isTarget || isCandidate ? 1 : model.dimAlpha,
        isCandidate,
        isTarget,
      );
    }

    // 锁定圈
    if (model.lockR > 0) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = model.phase >= 3
            ? VapColors.red.withValues(alpha: 0.95)
            : VapColors.teal.withValues(alpha: 0.9);
      canvas.save();
      canvas.translate(model.lockCx * R, model.lockCy * R);
      if (model.phase < 3) {
        _drawDashedCircle(canvas, model.lockR * R, paint);
      } else {
        canvas.drawCircle(Offset.zero, model.lockR * R, paint);
      }
      canvas.restore();
    }

    if (model.running) _drawSweep(canvas, R, model.sweepDeg);

    // LOCKED 标签与名字
    final locked = model.lockedId;
    final lp = locked == null ? null : model.points[locked];
    if (locked != null && lp != null) {
      final x = lp.dx * R;
      final y = lp.dy * R;
      final fontSize = math.max(11.0, R * 0.05);
      final label = TextPainter(
        text: TextSpan(
          text: 'LOCKED',
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            fontFamily: VapFonts.num,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = label.width + 16;
      final h = fontSize + 8;
      canvas.drawRect(
        Rect.fromLTWH(x - w / 2, y - pr * 2.3 - h, w, h),
        Paint()..color = VapColors.red,
      );
      label.paint(canvas, Offset(x - label.width / 2, y - pr * 2.3 - h / 2 - label.height / 2));

      final name = model.agents[locked]?.nameZh;
      if (name != null) {
        final namePainter = TextPainter(
          text: TextSpan(
            text: name,
            style: TextStyle(
              color: Colors.white,
              fontSize: math.max(12.0, R * 0.058),
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        namePainter.paint(
          canvas,
          Offset(x - namePainter.width / 2, y + pr * 2.15 - namePainter.height / 2),
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) => true;
}
