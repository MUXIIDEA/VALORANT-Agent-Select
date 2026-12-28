import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/audio.dart';
import '../../engine/haptics.dart';
import '../../engine/random.dart';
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

/// 旋转选人（默认模式）。
///
/// 绘制与结果判定使用**同一套角度**（`engine/wheel_math.dart`），
/// 落点由数学保证，并在动画结束后再做一次运行时校验。
class SpinWheel extends ConsumerStatefulWidget {
  const SpinWheel({super.key});

  @override
  ConsumerState<SpinWheel> createState() => _SpinWheelState();
}

class _SpinWheelState extends ConsumerState<SpinWheel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final ValueNotifier<double> _rotation = ValueNotifier<double>(0);
  final ValueNotifier<int> _imageTick = ValueNotifier<int>(0);
  final Map<String, ui.Image> _images = <String, ui.Image>{};
  final Map<String, TextPainter> _nameCache = <String, TextPainter>{};

  String? _highlightId;
  PendingPick? _running;
  double _from = 0;
  double _delta = 0;
  int _n = 0;
  int _lastBoundary = 0;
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
    _rotation.dispose();
    _imageTick.dispose();
    super.dispose();
  }

  /// 预加载 30 张头像（256px），绘制时直接用 ui.Image，避免每帧解码。
  Future<void> _loadImages() async {
    final catalog = ref.read(agentsProvider);
    for (final agent in catalog.agents) {
      try {
        final data = await rootBundle.load(agent.avatar);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        if (_disposed) return;
        _images[agent.id] = frame.image;
        _imageTick.value++;
      } catch (_) {
        // 缺图时留空，转盘仍可用（只显示色块）
      }
    }
  }

  void _onTick() {
    final current = _from + _delta * easeOutQuart(_controller.value);
    final crossed = boundariesCrossed(_from, current, _n);
    if (crossed > _lastBoundary) {
      _lastBoundary = crossed;
      sfx.tick();
      Haptics.light();
    }
    _rotation.value = current;
  }

  Future<void> _run(PendingPick pick) async {
    final ids = ref.read(sessionProvider).enabledIds;
    final targetIndex = ids.indexOf(pick.targetId);
    if (targetIndex < 0) {
      ref.read(pickProvider.notifier).abort('目标特工不在转盘中');
      return;
    }

    _running = pick;
    if (mounted) setState(() => _highlightId = null);

    final turns = defaultRng.range(4, 6);
    final plan = planSpin(_rotation.value, targetIndex, ids.length, turns);
    final scale = ref.read(settingsProvider).animScale;
    final duration = (ids.length == 1 ? 700 : defaultRng.range(2600, 3200)) * scale;

    _from = plan.from;
    _delta = plan.delta;
    _n = ids.length;
    _lastBoundary = 0;

    sfx.spinStart();
    _controller.duration = Duration(milliseconds: duration.round());
    await _controller.forward(from: 0);
    if (_disposed) return;

    // 落点校验：动画停下的扇区必须等于抽人结果（数学保证 + 运行时兜底）
    final landedRotation = normalizeAngle(plan.to);
    _rotation.value = landedRotation;
    if (indexAtPointer(landedRotation, ids.length) != targetIndex) {
      _running = null;
      ref.read(pickProvider.notifier).abort('转盘落点校验失败，本次抽人已取消');
      return;
    }

    if (mounted) setState(() => _highlightId = pick.targetId);
    sfx.lock();
    Haptics.medium();
    await Future<void>.delayed(Duration(milliseconds: (200 * scale).round()));
    if (_disposed) return;
    _running = null;
    ref.read(pickProvider.notifier).finish();
  }

  @override
  Widget build(BuildContext context) {
    // 抽人计划变化时启动动画（按 seq 去重，避免重复触发）
    ref.listen<PickUiState>(pickProvider, (previous, next) {
      final pick = next.pending;
      if (pick != null && pick.mode == PickMode.spin && pick.seq != _running?.seq) {
        _run(pick);
      }
    });
    // 重置本轮后清空高亮
    ref.listen(sessionProvider, (previous, next) {
      if (next.lastPickId == null && _highlightId != null && mounted) {
        setState(() => _highlightId = null);
      }
    });

    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(agentsProvider);
    final busy = ref.watch(pickProvider.select((s) => s.busy));
    final ids = session.enabledIds;
    final used = session.usedIds.toSet();

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        if (side <= 0) return const SizedBox.shrink();
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _WheelPainter(
                      ids: ids,
                      used: used,
                      agents: catalog.byId,
                      images: _images,
                      nameCache: _nameCache,
                      rotation: _rotation,
                      repaint: Listenable.merge(<Listenable>[_rotation, _imageTick]),
                      highlightId: _highlightId,
                    ),
                  ),
                ),
                Positioned(
                  top: side * 0.004,
                  left: side * 0.458,
                  width: side * 0.084,
                  height: side * 0.074,
                  child: const _Pointer(),
                ),
                Positioned(
                  left: side * 0.377,
                  top: side * 0.377,
                  width: side * 0.246,
                  height: side * 0.246,
                  child: _HubButton(
                    enabled: !busy,
                    onTap: () =>
                        ref.read(pickProvider.notifier).trigger(PickSource.button),
                  ),
                ),
                if (ids.isEmpty)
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
        );
      },
    );
  }
}

/// 顶部红色三角指针（固定在 0°，不随转盘旋转）。
class _Pointer extends StatelessWidget {
  const _Pointer();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _PointerPainter());
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.05, size.height * 0.06)
      ..lineTo(size.width * 0.95, size.height * 0.06)
      ..lineTo(size.width * 0.5, size.height * 0.94)
      ..close();
    canvas.drawPath(path, Paint()..color = VapColors.red);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter oldDelegate) => false;
}

/// 中央 V 标按钮：点击等效于主按钮。
class _HubButton extends StatelessWidget {
  const _HubButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '下一局选人',
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.75,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth;
              return Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-0.3, -0.4),
                    colors: <Color>[
                      Color(0xFFFF6A77),
                      VapColors.red,
                      VapColors.red2,
                    ],
                    stops: <double>[0, 0.55, 1],
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 2),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: VapColors.bg0.withValues(alpha: 0.9),
                      spreadRadius: 4,
                    ),
                    BoxShadow(
                      color: VapColors.red.withValues(alpha: 0.35),
                      blurRadius: 26,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Center(
                  child: VapIcon('vmark', size: side * 0.46, color: Colors.white),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 转盘是否需要重绘。
///
/// 不能只比较数量：当启用池「内容」变化但数量不变时（例如禁用 A 的同时启用 B，
/// 池子大小不变），`ids.length` / `used.length` 都不变，会导致 `shouldRepaint`
/// 漏判，画面停留在旧扇区（配色 / 头像 / 名字都不刷新）。因此这里比较内容。
bool wheelNeedsRepaint({
  required String? oldHighlightId,
  required String? newHighlightId,
  required List<String> oldIds,
  required List<String> newIds,
  required Set<String> oldUsed,
  required Set<String> newUsed,
  required Map<String, ui.Image> oldImages,
  required Map<String, ui.Image> newImages,
}) {
  return oldHighlightId != newHighlightId ||
      !listEquals(oldIds, newIds) ||
      !setEquals(oldUsed, newUsed) ||
      !identical(oldImages, newImages);
}

/// 转盘绘制。几何参数与桌面版 `SpinWheel.vue` 的 `draw()` 一一对应。
class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.ids,
    required this.used,
    required this.agents,
    required this.images,
    required this.nameCache,
    required this.rotation,
    required Listenable repaint,
    required this.highlightId,
  }) : super(repaint: repaint);

  final List<String> ids;
  final Set<String> used;
  final Map<String, Agent> agents;
  final Map<String, ui.Image> images;
  final Map<String, TextPainter> nameCache;
  final ValueNotifier<double> rotation;
  final String? highlightId;

  static const double _rad = math.pi / 180;

  void _annularSector(
    Canvas canvas,
    double rInner,
    double rOuter,
    double a0,
    double a1,
    Color color,
  ) {
    final path = Path()
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: rOuter), a0, a1 - a0, true)
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: rInner), a1, a0 - a1, false)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _strokeAnnularSector(
    Canvas canvas,
    double rInner,
    double rOuter,
    double a0,
    double a1,
    Color color,
    double width,
  ) {
    final path = Path()
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: rOuter), a0, a1 - a0, true)
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: rInner), a1, a0 - a1, false)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  void _drawOuterRings(Canvas canvas, double R) {
    canvas.drawCircle(
      Offset.zero,
      R * 0.985,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, R * 0.006)
        ..color = VapColors.teal.withValues(alpha: 0.6),
    );
    canvas.drawCircle(
      Offset.zero,
      R * 0.955,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = VapColors.teal.withValues(alpha: 0.22),
    );

    const ticks = 120;
    for (var i = 0; i < ticks; i++) {
      final a = (i / ticks) * math.pi * 2;
      final major = i % 10 == 0;
      final r1 = R * (major ? 0.922 : 0.938);
      final r2 = R * 0.95;
      canvas.drawLine(
        Offset(math.cos(a) * r1, math.sin(a) * r1),
        Offset(math.cos(a) * r2, math.sin(a) * r2),
        Paint()
          ..strokeWidth = major ? 1.6 : 1
          ..color = major
              ? VapColors.teal.withValues(alpha: 0.8)
              : Colors.white.withValues(alpha: 0.18),
      );
    }

    // 左 / 下 / 右三个菱形标记（正上方让位给指针）
    for (final deg in <double>[90, 180, 270]) {
      final a = (deg - 90) * _rad;
      final x = math.cos(a) * R * 0.985;
      final y = math.sin(a) * R * 0.985;
      final s = math.max(3.0, R * 0.015);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.pi / 4);
      final rect = Rect.fromLTWH(-s, -s, s * 2, s * 2);
      canvas.drawRect(rect, Paint()..color = VapColors.bg1);
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = VapColors.teal.withValues(alpha: 0.95),
      );
      canvas.restore();
    }
  }

  void _drawHub(Canvas canvas, double rHub) {
    canvas.drawCircle(Offset.zero, rHub, Paint()..color = VapColors.hubFill);
    canvas.drawCircle(
      Offset.zero,
      rHub,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = VapColors.teal.withValues(alpha: 0.4),
    );
    canvas.drawCircle(
      Offset.zero,
      rHub * 0.9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.1),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 2;
    final R = c * 0.97;
    final n = ids.length;

    final rOuter = R * 0.9;
    final rNameOut = R * 0.64;
    final rNameIn = R * 0.45;
    final rNameMid = (rNameOut + rNameIn) / 2;
    final rDot = R * 0.385;
    final rHub = R * 0.33;
    final rAvatar = (rOuter + rNameOut) / 2;

    canvas.save();
    canvas.translate(c, c);
    _drawOuterRings(canvas, R);

    if (n == 0) {
      _drawHub(canvas, rHub);
      canvas.restore();
      return;
    }

    final stepRad = (math.pi * 2) / n;
    final avatarR = math.min((rOuter - rNameOut) * 0.43, stepRad * rAvatar * 0.45);
    final fontSize = (stepRad * rNameMid * 0.4).clamp(9.0, 18.0);
    // 名字小于最小字号时隐藏（只显示头像 + 定位色点），全名在结果区查看
    final showNames = fontSize >= VapFonts.minWheelName;
    final separator = math.max(1.0, R * 0.004);
    final rotRad = rotation.value * _rad;

    // 扇区：随转盘旋转
    canvas.save();
    canvas.rotate(rotRad);
    for (var i = 0; i < n; i++) {
      final id = ids[i];
      final a0 = i * stepRad - math.pi / 2;
      final a1 = a0 + stepRad;
      final isUsed = used.contains(id);
      final color = VapColors.sector[i % VapColors.sector.length];

      // 外带：头像区
      _annularSector(
        canvas,
        rNameOut,
        rOuter,
        a0,
        a1,
        isUsed ? const Color(0xFF1A232E) : color,
      );
      // 中带：名字区
      _annularSector(
        canvas,
        rNameIn,
        rNameOut,
        a0,
        a1,
        isUsed ? const Color(0xFF121A24) : const Color(0xCC070D15),
      );
      // 内带：色点区
      _annularSector(
        canvas,
        rHub,
        rNameIn,
        a0,
        a1,
        isUsed ? const Color(0xFF0E151E) : const Color(0xEB091019),
      );
      // 分隔线
      canvas.drawLine(
        Offset(math.cos(a0) * rHub, math.sin(a0) * rHub),
        Offset(math.cos(a0) * rOuter, math.sin(a0) * rOuter),
        Paint()
          ..strokeWidth = separator
          ..color = const Color(0xF2060A10),
      );
      // 本局抽中的扇区：红框高亮
      if (highlightId == id) {
        _strokeAnnularSector(
          canvas,
          rHub,
          rOuter,
          a0,
          a1,
          VapColors.red.withValues(alpha: 0.95),
          math.max(2, R * 0.012),
        );
      }
    }
    canvas.restore();

    // 头像、名字与内圈色点：位置随转盘走，画面本身始终正向
    for (var i = 0; i < n; i++) {
      final id = ids[i];
      final mid = i * stepRad - math.pi / 2 + stepRad / 2 + rotRad;
      final isUsed = used.contains(id);
      final isHighlight = highlightId == id;
      final color = VapColors.sector[i % VapColors.sector.length];
      final center = Offset(math.cos(mid) * rAvatar, math.sin(mid) * rAvatar);
      final avatarRect = Rect.fromCircle(center: center, radius: avatarR);

      if (isUsed) {
        canvas.drawCircle(center, avatarR, Paint()..color = const Color(0xFF232E3B));
        canvas.drawCircle(
          center,
          avatarR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white.withValues(alpha: 0.28),
        );
        final check = Path()
          ..moveTo(center.dx - avatarR * 0.42, center.dy)
          ..lineTo(center.dx - avatarR * 0.1, center.dy + avatarR * 0.32)
          ..lineTo(center.dx + avatarR * 0.45, center.dy - avatarR * 0.32);
        canvas.drawPath(
          check,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2, avatarR * 0.16)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFE9EFF6),
        );
      } else {
        canvas.save();
        canvas.clipPath(Path()..addOval(avatarRect));
        canvas.drawRect(avatarRect, Paint()..color = Colors.black.withValues(alpha: 0.35));
        final image = images[id];
        if (image != null) {
          canvas.drawImageRect(
            image,
            Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
            avatarRect,
            Paint()..filterQuality = FilterQuality.medium,
          );
        }
        canvas.restore();
        canvas.drawCircle(
          center,
          avatarR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isHighlight ? 2.6 : 1.2
            ..color = isHighlight ? Colors.white : Colors.white.withValues(alpha: 0.55),
        );
      }

      // 内圈色点
      canvas.drawCircle(
        Offset(math.cos(mid) * rDot, math.sin(mid) * rDot),
        math.max(1.5, R * 0.008),
        Paint()
          ..color = isUsed ? Colors.white.withValues(alpha: 0.12) : color,
      );

      if (showNames) {
        final agent = agents[id];
        if (agent != null) {
          final key = '$id|$fontSize|$isUsed';
          final painter = nameCache.putIfAbsent(key, () {
            return TextPainter(
              text: TextSpan(
                text: agent.nameZh,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: isUsed ? const Color(0x80A0ACBA) : const Color(0xFFF3F7FB),
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
          });
          painter.paint(
            canvas,
            Offset(
              math.cos(mid) * rNameMid - painter.width / 2,
              math.sin(mid) * rNameMid - painter.height / 2,
            ),
          );
        }
      }
    }

    _drawHub(canvas, rHub);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter oldDelegate) {
    return wheelNeedsRepaint(
      oldHighlightId: oldDelegate.highlightId,
      newHighlightId: highlightId,
      oldIds: oldDelegate.ids,
      newIds: ids,
      oldUsed: oldDelegate.used,
      newUsed: used,
      oldImages: oldDelegate.images,
      newImages: images,
    );
  }
}
