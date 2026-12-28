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
import '../widgets/agent_avatar.dart';
import '../widgets/vap_icon.dart';

enum _SlotStatus { empty, flash, out, locked }

class _Slot {
  const _Slot({this.agentId, this.status = _SlotStatus.empty});

  final String? agentId;
  final _SlotStatus status;
}

/// 三连锁定：一次性无放回抽 3 个候选，依次闪现；前两个划掉淘汰，
/// 第三个停留后锁定。只有第 3 个计入已用与历史（不白白消耗两个英雄）。
///
/// 时序与桌面版 `TripleLock.vue` 一致：
/// 闪现 450ms → 淘汰 220ms → … → 锁定后停留 600ms → `finish()`。
class TripleLock extends ConsumerStatefulWidget {
  const TripleLock({super.key});

  @override
  ConsumerState<TripleLock> createState() => _TripleLockState();
}

class _TripleLockState extends ConsumerState<TripleLock> {
  static const int _slotCount = 3;

  List<_Slot> _slots = List<_Slot>.filled(_slotCount, const _Slot());
  int _activeIndex = -1;
  int _visibleCount = _slotCount;
  PendingPick? _running;
  double _scale = 1;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _clearSlots() {
    if (!mounted) return;
    setState(() {
      _slots = List<_Slot>.filled(_slotCount, const _Slot());
      _activeIndex = -1;
      _visibleCount = _slotCount;
    });
  }

  void _setSlot(int index, _Slot slot, {int? activeIndex}) {
    if (!mounted) return;
    setState(() {
      final next = List<_Slot>.of(_slots);
      next[index] = slot;
      _slots = next;
      if (activeIndex != null) _activeIndex = activeIndex;
    });
  }

  Future<void> _wait(int milliseconds) async {
    final scaled = (milliseconds * _scale).round();
    if (scaled <= 0) return;
    await Future<void>.delayed(Duration(milliseconds: scaled));
  }

  Future<void> _run(PendingPick pick) async {
    final candidates = pick.candidates.take(_slotCount).toList(growable: false);
    _running = pick;
    _scale = ref.read(settingsProvider).animScale;
    _clearSlots();
    if (!mounted) return;
    setState(() => _visibleCount = candidates.isEmpty ? 1 : candidates.length);

    if (candidates.length == 1) {
      _setSlot(0, _Slot(agentId: candidates.first, status: _SlotStatus.locked), activeIndex: 0);
      sfx.lock();
      Haptics.medium();
      await _wait(420);
      if (_disposed) return;
      _running = null;
      ref.read(pickProvider.notifier).finish();
      return;
    }

    for (var i = 0; i < candidates.length; i++) {
      _setSlot(i, _Slot(agentId: candidates[i], status: _SlotStatus.flash), activeIndex: i);
      sfx.flash(i);
      Haptics.light();
      await _wait(450);
      if (_disposed) return;
      if (i < candidates.length - 1) {
        _setSlot(i, _Slot(agentId: candidates[i], status: _SlotStatus.out));
        sfx.eliminate();
        await _wait(220);
        if (_disposed) return;
      }
    }

    final last = candidates.length - 1;
    _setSlot(last, _Slot(agentId: candidates[last], status: _SlotStatus.locked), activeIndex: last);
    sfx.lock();
    Haptics.medium();
    await _wait(600);
    if (_disposed) return;
    _running = null;
    ref.read(pickProvider.notifier).finish();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PickUiState>(pickProvider, (previous, next) {
      final pick = next.pending;
      if (pick != null && pick.mode == PickMode.triple && pick.seq != _running?.seq) {
        _run(pick);
      }
    });
    // 重置本轮后清空卡位
    ref.listen(sessionProvider, (previous, next) {
      if (next.lastPickId == null && _activeIndex >= 0) _clearSlots();
    });

    final catalog = ref.watch(agentsProvider);
    final busy = ref.watch(pickProvider.select((s) => s.busy));
    final visible = _slots.take(_visibleCount).toList(growable: false);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          _Steps(activeIndex: _activeIndex, slots: visible),
          const SizedBox(height: 8),
          const Text(
            '依次闪现候选，前两位淘汰，最后一位锁定本局特工',
            textAlign: TextAlign.center,
            style: TextStyle(color: VapColors.text2, fontSize: 12, letterSpacing: 1),
          ),
          const SizedBox(height: 14),
          Flexible(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < visible.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _SlotCard(
                      index: i,
                      slot: visible[i],
                      agent: visible[i].agentId == null
                          ? null
                          : catalog.byId[visible[i].agentId!],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _StartButton(
            key: const ValueKey<String>('stage-start'),
            busy: busy,
            onTap: () => ref.read(pickProvider.notifier).trigger(PickSource.button),
          ),
        ],
      ),
    );
  }
}

/// 顶部步骤圆点：当前 = 青色描边，已完成 = 红底。
class _Steps extends StatelessWidget {
  const _Steps({required this.activeIndex, required this.slots});

  final int activeIndex;
  final List<_Slot> slots;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (var i = 0; i < slots.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 10),
          Builder(
            builder: (context) {
              final done = activeIndex > i || slots[i].status == _SlotStatus.locked;
              final active = activeIndex == i && !done;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? VapColors.red : Colors.transparent,
                  border: Border.all(
                    color: done
                        ? VapColors.red
                        : active
                            ? VapColors.teal
                            : VapColors.line2,
                  ),
                  boxShadow: active
                      ? <BoxShadow>[
                          BoxShadow(
                            color: VapColors.teal.withValues(alpha: 0.14),
                            spreadRadius: 4,
                          ),
                        ]
                      : const <BoxShadow>[],
                ),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color: done
                        ? Colors.white
                        : active
                            ? VapColors.teal
                            : VapColors.text3,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    fontFamily: VapFonts.num,
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({required this.index, required this.slot, required this.agent});

  final int index;
  final _Slot slot;
  final Agent? agent;

  @override
  Widget build(BuildContext context) {
    final status = slot.status;
    final borderColor = switch (status) {
      _SlotStatus.flash => VapColors.teal,
      _SlotStatus.locked => VapColors.red,
      _ => VapColors.line2,
    };
    final lift = switch (status) {
      _SlotStatus.flash => -4.0,
      _SlotStatus.locked => -6.0,
      _ => 0.0,
    };
    final shadows = switch (status) {
      _SlotStatus.flash => <BoxShadow>[
          BoxShadow(
            color: VapColors.teal.withValues(alpha: 0.18),
            blurRadius: 34,
            offset: const Offset(0, 14),
          ),
        ],
      _SlotStatus.locked => <BoxShadow>[
          BoxShadow(color: VapColors.red, spreadRadius: 1),
          BoxShadow(
            color: VapColors.red.withValues(alpha: 0.28),
            blurRadius: 40,
            offset: const Offset(0, 16),
          ),
        ],
      _ => const <BoxShadow>[],
    };

    Widget content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (agent != null) ...<Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final side = (constraints.maxWidth * 0.62).clamp(0.0, 150.0);
              return AgentAvatar(
                agent: agent!,
                size: side,
                borderColor: status == _SlotStatus.locked
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.5),
                borderWidth: 2,
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            agent!.nameZh,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: VapColors.text,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              VapIcon(agent!.role.wire, size: 13, color: VapColors.text2),
              const SizedBox(width: 5),
              Text(
                agent!.roleZh,
                style: const TextStyle(
                  color: VapColors.text2,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ] else ...<Widget>[
          VapIcon('vmark', size: 40, color: Colors.white.withValues(alpha: 0.08)),
          const SizedBox(height: 10),
          const Text(
            '等待候选',
            style: TextStyle(color: VapColors.text3, fontSize: 12, letterSpacing: 2),
          ),
        ],
      ],
    );

    if (status == _SlotStatus.out) {
      // 淘汰：整体压暗 + 去色
      content = Opacity(
        opacity: 0.5,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: content,
        ),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      transform: Matrix4.translationValues(0, lift, 0),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xEB121E2E), Color(0xF00A111B)],
        ),
        border: Border.all(color: borderColor),
        boxShadow: shadows,
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: 8,
            left: 10,
            child: Text(
              '0${index + 1}',
              style: const TextStyle(
                color: VapColors.text3,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                fontFamily: VapFonts.num,
              ),
            ),
          ),
          if (status == _SlotStatus.out)
            const Positioned(top: 10, right: 10, child: _Tag.out())
          else if (status == _SlotStatus.locked)
            const Positioned(top: 10, right: 10, child: _Tag.locked()),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 28, 8, 12),
            child: Center(child: content),
          ),
          if (status == _SlotStatus.out)
            Positioned.fill(
              child: Transform.rotate(
                angle: -16 * 3.141592653589793 / 180,
                child: Center(
                  child: Container(
                    height: 2,
                    width: double.infinity,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag.out() : _locked = false;

  const _Tag.locked() : _locked = true;

  final bool _locked;

  @override
  Widget build(BuildContext context) {
    if (_locked) {
      return Container(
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
      );
    }
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xCC080E16),
        border: Border.all(color: VapColors.line2),
      ),
      child: const Text(
        '淘汰',
        style: TextStyle(color: VapColors.text2, fontSize: 12, letterSpacing: 1),
      ),
    );
  }
}

/// 舞台内开始按钮（与底部主按钮等效，方便单手在舞台区域操作）。
class _StartButton extends StatelessWidget {
  const _StartButton({super.key, required this.busy, required this.onTap});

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
            VapIcon('triple', size: 16, color: busy ? VapColors.text3 : VapColors.text),
            const SizedBox(width: 8),
            Text(
              busy ? '三连进行中…' : '开始三连',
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
