import 'dart:math' as math;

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

/// 摇骰选人：骰子六个面都是可用池内特工的头像，多轴翻滚后正面停在目标特工；
/// 两侧名单条同步减速并停在同一个名字上。停稳面与结果由同一份计划决定。
class DiceRoll extends ConsumerStatefulWidget {
  const DiceRoll({super.key});

  @override
  ConsumerState<DiceRoll> createState() => _DiceRollState();
}

class _DiceRollState extends ConsumerState<DiceRoll>
    with SingleTickerProviderStateMixin {
  static const double _rowH = 46;
  static const int _visibleRows = 5;
  static const int _cycles = 7;

  /// 六个面的朝向（不含 translateZ）：前 / 右 / 后 / 左 / 上 / 下。
  static final List<Matrix4> _faceRots = <Matrix4>[
    Matrix4.identity(),
    Matrix4.rotationY(math.pi / 2),
    Matrix4.rotationY(math.pi),
    Matrix4.rotationY(-math.pi / 2),
    Matrix4.rotationX(math.pi / 2),
    Matrix4.rotationX(-math.pi / 2),
  ];

  late final AnimationController _controller;

  List<String?> _faces = List<String?>.filled(6, null);
  double _rotX = -6;
  double _rotY = 10;
  double _startX = -6;
  double _startY = 10;
  double _endX = -6;
  double _endY = 10;
  bool _locked = false;

  List<String> _strip = const <String>[];
  double _reelLeft = 0;
  double _reelRight = 0;
  int _hitRow = -1;
  int _finalRow = 0;

  PendingPick? _pending;
  String? _targetId;
  double _scale = 1;
  double _duration = 2100;
  double _lastSwitch = -1;
  double _lastRattle = -1;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)..addListener(_onTick);
    _randomizeFaces();
  }

  @override
  void dispose() {
    _disposed = true;
    _controller.dispose();
    super.dispose();
  }

  void _randomizeFaces([String? frontId]) {
    final pool = engine.availableIds(ref.read(sessionProvider));
    final next = List<String?>.generate(
      6,
      (_) => pool.isEmpty ? null : pool[defaultRng.nextInt(pool.length)],
    );
    if (frontId != null) next[0] = frontId;
    _faces = next;
  }

  /// 生成名单条：前 6 轮洗牌，最后一轮保持池内顺序，方便精确定位落点。
  int _buildStrip(String targetId) {
    final pool = engine.availableIds(ref.read(sessionProvider));
    final rows = <String>[];
    for (var c = 0; c < _cycles - 1; c++) {
      rows.addAll(defaultRng.shuffle(pool));
    }
    rows.addAll(pool);
    _strip = rows;
    return (_cycles - 1) * pool.length + math.max(0, pool.indexOf(targetId));
  }

  void _onTick() {
    final t = _controller.value;
    final elapsed = t * _duration;
    final eased = easeOutCubic(t);

    _rotX = _startX + (_endX - _startX) * eased;
    _rotY = _startY + (_endY - _startY) * eased;
    _reelLeft = _finalRow * eased;
    _reelRight = _finalRow * easeOutCubic(math.min(1, t * 1.08));

    // 面值高速切换（早期约 14 次/秒），随减速逐步拉长间隔
    final interval = 70 + 300 * t;
    if (_lastSwitch < 0 || elapsed - _lastSwitch >= interval) {
      _lastSwitch = elapsed;
      _randomizeFaces(t > 0.86 ? _targetId : null);
    }
    if (_lastRattle < 0 || elapsed - _lastRattle >= 260 + 500 * t) {
      _lastRattle = elapsed;
      if (t < 0.85) sfx.diceRattle();
    }
    if (mounted) setState(() {});
  }

  Future<void> _wait(int milliseconds) async {
    final scaled = (milliseconds * _scale).round();
    if (scaled <= 0) return;
    await Future<void>.delayed(Duration(milliseconds: scaled));
  }

  Future<void> _run(PendingPick pick) async {
    _pending = pick;
    _scale = ref.read(settingsProvider).animScale;
    _duration = 2100 * _scale;
    _startX = _rotX;
    _startY = _rotY;
    _endX = -6 + 360.0 * (3 + defaultRng.nextInt(2));
    _endY = 10 + 360.0 * (4 + defaultRng.nextInt(2));
    _targetId = pick.targetId;
    _locked = false;
    _hitRow = -1;
    _finalRow = _buildStrip(pick.targetId);
    _lastSwitch = -1;
    _lastRattle = -1;
    sfx.diceRattle();

    _controller.duration = Duration(milliseconds: _duration.round());
    await _controller.forward(from: 0);
    if (_disposed) return;

    if (mounted) {
      setState(() {
        _rotX = -6;
        _rotY = 10;
        _faces = <String?>[pick.targetId, ..._faces.skip(1)];
        _reelLeft = _finalRow.toDouble();
        _reelRight = _finalRow.toDouble();
        _hitRow = _finalRow;
        _locked = true;
      });
    }
    sfx.lock();
    Haptics.medium();
    await _wait(320);
    if (_disposed) return;
    _pending = null;
    ref.read(pickProvider.notifier).finish();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PickUiState>(pickProvider, (previous, next) {
      final pick = next.pending;
      if (pick != null && pick.mode == PickMode.dice && pick.seq != _pending?.seq) {
        _run(pick);
      }
    });
    ref.listen(sessionProvider, (previous, next) {
      if (!mounted) return;
      if (next.lastPickId == null && !ref.read(pickProvider).busy) {
        setState(() {
          _locked = false;
          _hitRow = -1;
          _randomizeFaces();
        });
      }
    });

    final catalog = ref.watch(agentsProvider);
    final busy = ref.watch(pickProvider.select((s) => s.busy));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        children: <Widget>[
          const Text(
            '骰面是可用特工的头像：多轴翻滚后，正面停在哪位，本局就是哪位',
            textAlign: TextAlign.center,
            style: TextStyle(color: VapColors.text2, fontSize: 12, letterSpacing: 1, height: 1.5),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // 桌面版固定 132 + 34 + 190 + 34 + 132 = 522 宽；手机上按可用尺寸等比缩小
                final scale = math
                    .min(1.0, math.min(
                      (constraints.maxWidth - 8) / 522,
                      (constraints.maxHeight - 8) / (_rowH * _visibleRows),
                    ))
                    .clamp(0.35, 1.0)
                    .toDouble();
                return Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      _Reel(
                        strip: _strip,
                        position: _reelLeft,
                        hitRow: _hitRow,
                        agents: catalog.byId,
                        scale: scale,
                      ),
                      SizedBox(width: 34 * scale),
                      _Cube(
                        faces: _faces,
                        rotX: _rotX,
                        rotY: _rotY,
                        locked: _locked,
                        agents: catalog.byId,
                        scale: scale,
                      ),
                      SizedBox(width: 34 * scale),
                      _Reel(
                        strip: _strip,
                        position: _reelRight,
                        hitRow: _hitRow,
                        agents: catalog.byId,
                        scale: scale,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          _DiceButton(
            key: const ValueKey<String>('stage-start'),
            busy: busy,
            onTap: () => ref.read(pickProvider.notifier).trigger(PickSource.button),
          ),
        ],
      ),
    );
  }
}

/// 名单条：只渲染可见窗口内的行，避免每帧构建整条 200+ 行。
class _Reel extends StatelessWidget {
  const _Reel({
    required this.strip,
    required this.position,
    required this.hitRow,
    required this.agents,
    required this.scale,
  });

  final List<String> strip;
  final double position;
  final int hitRow;
  final Map<String, Agent> agents;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final rowH = _DiceRollState._rowH * scale;
    final width = 132 * scale;
    final height = rowH * _DiceRollState._visibleRows;
    final center = (_DiceRollState._visibleRows - 1) / 2 * rowH;

    final first = (position - _DiceRollState._visibleRows / 2).floor();
    final last = (position + _DiceRollState._visibleRows / 2).ceil();
    final rows = <Widget>[];
    for (var i = first; i <= last; i++) {
      if (i < 0 || i >= strip.length) continue;
      final name = agents[strip[i]]?.nameZh ?? '—';
      final hit = i == hitRow;
      rows.add(
        Positioned(
          top: (i - position) * rowH + center,
          left: 0,
          right: 0,
          height: rowH,
          child: Center(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: hit ? Colors.white : VapColors.text2,
                fontSize: 17 * scale,
                fontWeight: hit ? FontWeight.w900 : FontWeight.w700,
                letterSpacing: 3 * scale,
                shadows: hit
                    ? <Shadow>[
                        Shadow(
                          color: VapColors.teal.withValues(alpha: 0.7),
                          blurRadius: 14,
                        ),
                      ]
                    : const <Shadow>[],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: width,
      height: height,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: <double>[0, 0.22, 0.78, 1],
        ).createShader(rect),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xE6091019), Color(0xE60D1724)],
            ),
            border: Border.all(color: VapColors.line2),
          ),
          child: ClipRect(child: Stack(children: rows)),
        ),
      ),
    );
  }
}

/// 骰子：按深度排序绘制朝向相机的面（Flutter 没有 3D 深度缓冲）。
class _Cube extends StatelessWidget {
  const _Cube({
    required this.faces,
    required this.rotX,
    required this.rotY,
    required this.locked,
    required this.agents,
    required this.scale,
  });

  final List<String?> faces;
  final double rotX;
  final double rotY;
  final bool locked;
  final Map<String, Agent> agents;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final side = 190 * scale;
    final half = side / 2;
    final rx = rotX * math.pi / 180;
    final ry = rotY * math.pi / 180;

    final rot = Matrix4.identity()
      ..rotateX(rx)
      ..rotateY(ry);

    final entries = <(double, int, Matrix4)>[];
    for (var i = 0; i < 6; i++) {
      final worldRot = rot.clone()..multiply(_DiceRollState._faceRots[i]);
      // 法线 z 分量 > 0 才朝向相机（等效 CSS backface-visibility: hidden）
      if (worldRot.entry(2, 2) <= 0) continue;
      final full = worldRot.clone()..multiply(Matrix4.translationValues(0, 0, half));
      entries.add((full.entry(2, 3), i, full));
    }
    entries.sort((a, b) => a.$1.compareTo(b.$1)); // 远的先画

    return SizedBox(
      width: side,
      height: side + 22 * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (final entry in entries)
            Positioned.fill(
              bottom: 22 * scale,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 1 / (900 * scale))
                  ..multiply(entry.$3),
                child: _Face(
                  agent: faces[entry.$2] == null ? null : agents[faces[entry.$2]!],
                  highlight: locked && entry.$2 == 0,
                ),
              ),
            ),
          if (locked)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: Container(
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  color: VapColors.red,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      VapIcon('lock', size: 13, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'LOCKED',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          fontFamily: VapFonts.num,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.agent, required this.highlight});

  final Agent? agent;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1B2A3D), Color(0xFF0D1622)],
        ),
        border: Border.all(
          color: highlight ? VapColors.red : VapColors.teal.withValues(alpha: 0.55),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: highlight
            ? <BoxShadow>[
                BoxShadow(color: VapColors.red, spreadRadius: 2),
                BoxShadow(
                  color: VapColors.red.withValues(alpha: 0.5),
                  blurRadius: 40,
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: Center(
        child: agent == null
            ? VapIcon('vmark', size: 54, color: Colors.white.withValues(alpha: 0.12))
            : FractionallySizedBox(
                widthFactor: 0.84,
                heightFactor: 0.84,
                child: Image.asset(
                  agent!.avatar,
                  fit: BoxFit.contain,
                  cacheWidth: (190 * 0.84 * dpr).round(),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
      ),
    );
  }
}

class _DiceButton extends StatelessWidget {
  const _DiceButton({super.key, required this.busy, required this.onTap});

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
            VapIcon('dice', size: 16, color: busy ? VapColors.text3 : VapColors.text),
            const SizedBox(width: 8),
            Text(
              busy ? '摇骰中…' : '摇骰选人',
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
