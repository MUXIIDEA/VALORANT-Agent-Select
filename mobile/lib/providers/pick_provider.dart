import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/audio.dart';
import '../engine/haptics.dart';
import '../engine/session.dart' as engine;
import '../models/pending_pick.dart';
import 'session_provider.dart';
import 'ui_providers.dart';

/// 抽人过程的 UI 状态：是否忙碌、当前正在演动画的那一次抽人。
class PickUiState {
  const PickUiState({this.busy = false, this.pending});

  final bool busy;
  final PendingPick? pending;

  static const PickUiState idle = PickUiState();
}

/// 抽人控制器：**先定结果，再演动画**。
///
/// - `trigger()` 用 `Random.secure()` 决定目标，交给当前模式组件演动画；
/// - 动画期间 `busy = true`，主按钮 / 舞台 / 模式切换 / 抽屉全部被屏蔽，避免重入；
/// - 动画结束后由模式组件调用 `finish()` 统一收尾（写历史、标记已用、刷新剩余与局数）。
class PickController extends Notifier<PickUiState> {
  int _seq = 0;
  Timer? _watchdog;

  /// 看门狗时长：必须大于最长的合法动画（转盘 3.2s + 锁定 0.2s）。
  /// 测试里可以临时调小以加快用例。
  static Duration watchdogTimeout = const Duration(seconds: 6);

  @override
  PickUiState build() {
    ref.onDispose(() => _watchdog?.cancel());
    return PickUiState.idle;
  }

  void _warn(String text) {
    ref.read(toastProvider.notifier).show(text, kind: ToastKind.warn);
    sfx.deny();
    Haptics.error();
  }

  /// 兜底：舞台组件在动画途中被销毁（例如旋转屏幕导致布局重建）时，
  /// 不会再有人调用 `finish()` / `abort()`，busy 会永久卡死。
  /// 超时后自动中止本次抽人（不写记录），保证界面可继续使用。
  void _armWatchdog(int seq) {
    _watchdog?.cancel();
    _watchdog = Timer(watchdogTimeout, () {
      try {
        final pending = state.pending;
        if (pending != null && pending.seq == seq) {
          abort('动画被中断，本次抽人已取消');
        }
      } catch (_) {
        // 容器已销毁：忽略
      }
    });
  }

  void _disarmWatchdog() {
    _watchdog?.cancel();
    _watchdog = null;
  }

  /// 触发一次抽人。[agentId] 仅翻卡模式点选具体卡位时传入。
  void trigger(PickSource source, {String? agentId}) {
    if (state.busy) return;
    if (ref.read(sheetProvider) != null) return;

    final session = ref.read(sessionProvider);
    if (session.enabledIds.isEmpty) {
      _warn('请先在「英雄池」中启用至少一位特工');
      return;
    }
    if (engine.availableIds(session).isEmpty) {
      _warn('本轮已抽完，请重置本轮');
      return;
    }

    final PickPlan plan;
    try {
      plan = agentId != null
          ? engine.planPickForAgent(session, agentId)
          : engine.planPick(session);
    } catch (err) {
      _warn(err is StateError ? err.message : '抽人失败');
      return;
    }

    state = PickUiState(
      busy: true,
      pending: PendingPick(
        seq: ++_seq,
        mode: session.mode,
        targetId: plan.targetId,
        candidates: plan.candidates,
        source: source,
      ),
    );
    _armWatchdog(_seq);
  }

  /// 动画结束：统一收尾。
  void finish() {
    final pick = state.pending;
    if (pick == null) return;
    _disarmWatchdog();
    try {
      ref.read(sessionProvider.notifier).commit(pick.targetId, pick.mode);
      sfx.win();
      Haptics.medium();
    } catch (err) {
      ref
          .read(toastProvider.notifier)
          .show(err is StateError ? err.message : '写入记录失败', kind: ToastKind.warn);
    } finally {
      state = PickUiState.idle;
    }
  }

  /// 动画异常中止（不产生记录）。
  void abort([String? reason]) {
    _disarmWatchdog();
    state = PickUiState.idle;
    if (reason != null) {
      ref.read(toastProvider.notifier).show(reason, kind: ToastKind.warn);
    }
  }
}

final pickProvider =
    NotifierProvider<PickController, PickUiState>(PickController.new);
