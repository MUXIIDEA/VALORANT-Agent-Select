import 'dart:math' show max;

import '../models/pending_pick.dart';
import '../models/pick_mode.dart';
import '../models/session_state.dart';
import 'random.dart';

/// 轮次池状态机（纯函数，无 Flutter 依赖）。
///
/// 与桌面版 `src/renderer/src/engine/session.ts` 逐函数对应。
/// 五种模式共用这一份状态：任何模式抽中后都走 [commitPick]，
/// 因此跨模式切换也不会重复抽到同一特工。

SessionState createSessionState(
  List<String> allIds, {
  PickMode mode = PickMode.spin,
  Rng? rng,
}) {
  final enabledIds = List<String>.of(allIds);
  return SessionState(
    mode: mode,
    enabledIds: enabledIds,
    usedIds: const <String>[],
    history: const <PickRecord>[],
    flipBoard: (rng ?? defaultRng).shuffle(enabledIds),
    favorites: const <String>[],
    lastPickId: null,
  );
}

/// 本轮还能抽的特工（保持启用列表顺序 = 转盘扇区顺序）。
List<String> availableIds(SessionState state) {
  final used = state.usedIds.toSet();
  return state.enabledIds.where((id) => !used.contains(id)).toList(growable: false);
}

int remainingCount(SessionState state) => state.enabledIds.length - state.usedIds.length;

/// 结果区「第 XX 局」：已抽 6 个时显示第 06 局（与参考图 24/30 + 第 06 局一致）。
int roundLabel(SessionState state) => max(1, state.usedIds.length);

bool isRoundComplete(SessionState state) =>
    state.enabledIds.isNotEmpty && remainingCount(state) <= 0;

bool isAvailable(SessionState state, String agentId) =>
    state.enabledIds.contains(agentId) && !state.usedIds.contains(agentId);

/// 抽中收尾：写历史、标记已用、更新展示特工 —— 所有模式唯一入口。
SessionState commitPick(
  SessionState state,
  String agentId,
  PickMode mode, {
  int? timestamp,
}) {
  if (!state.enabledIds.contains(agentId)) {
    throw StateError('特工 $agentId 不在本轮启用池中');
  }
  if (state.usedIds.contains(agentId)) {
    throw StateError('特工 $agentId 本轮已被抽中');
  }
  final record = PickRecord(
    round: state.usedIds.length + 1,
    agentId: agentId,
    mode: mode,
    timestamp: timestamp ?? DateTime.now().millisecondsSinceEpoch,
  );
  return state.copyWith(
    usedIds: <String>[...state.usedIds, agentId],
    history: <PickRecord>[...state.history, record],
    lastPickId: agentId,
  );
}

/// 重置本轮：清空已用与展示，重新洗牌卡阵；历史记录保留。
SessionState resetRound(SessionState state, {Rng? rng}) => state.copyWith(
      usedIds: const <String>[],
      flipBoard: (rng ?? defaultRng).shuffle(state.enabledIds),
      clearLastPick: true,
    );

SessionState clearHistory(SessionState state) =>
    state.copyWith(history: const <PickRecord>[]);

/// 卡阵与启用池对齐：保留仍在池中的旧卡位（未翻开的卡不乱跳），
/// 新启用的特工洗牌后追加到末尾，被禁用的直接移除。
List<String> reconcileFlipBoard(
  List<String> board,
  List<String> enabledIds, {
  Rng? rng,
}) {
  final enabled = enabledIds.toSet();
  final kept = board.where((id) => enabled.contains(id)).toList();
  final keptSet = kept.toSet();
  final added = (rng ?? defaultRng)
      .shuffle(enabledIds.where((id) => !keptSet.contains(id)).toList());
  return <String>[...kept, ...added];
}

/// 批量设置启用池；[order] 为全局特工顺序，保证转盘扇区顺序稳定。
SessionState setEnabledIds(
  SessionState state,
  List<String> nextEnabled,
  List<String> order, {
  Rng? rng,
}) {
  final enabledSet = nextEnabled.toSet();
  final enabledIds = order.where((id) => enabledSet.contains(id)).toList(growable: false);
  final usedIds = state.usedIds.where((id) => enabledSet.contains(id)).toList(growable: false);
  final lastPick = state.lastPickId;
  return state.copyWith(
    enabledIds: enabledIds,
    usedIds: usedIds,
    flipBoard: reconcileFlipBoard(state.flipBoard, enabledIds, rng: rng),
    clearLastPick: lastPick != null && !enabledSet.contains(lastPick),
  );
}

SessionState toggleFavorite(SessionState state, String agentId) {
  final exists = state.favorites.contains(agentId);
  return state.copyWith(
    favorites: exists
        ? state.favorites.where((id) => id != agentId).toList(growable: false)
        : <String>[...state.favorites, agentId],
  );
}

/// 抽人计划：先定结果，再演动画。
///
/// - 三连锁定：一次性无放回抽 3 个候选，最终结果是第 3 个；
/// - 其他模式：等概率抽 1 个。
PickPlan planPick(SessionState state, {PickMode? mode, Rng? rng}) {
  final useMode = mode ?? state.mode;
  final random = rng ?? defaultRng;
  final available = availableIds(state);
  if (available.isEmpty) {
    throw StateError('本轮已抽完，请重置本轮');
  }
  if (useMode == PickMode.triple) {
    final candidates = random.sampleWithoutReplacement(available, 3);
    return PickPlan(targetId: candidates[candidates.length - 1], candidates: candidates);
  }
  final targetId = available[random.nextInt(available.length)];
  return PickPlan(targetId: targetId, candidates: <String>[targetId]);
}

/// 翻卡模式点选指定卡位时使用：校验该特工确实还在可用池中。
PickPlan planPickForAgent(SessionState state, String agentId, {PickMode? mode}) {
  if (!isAvailable(state, agentId)) {
    throw StateError('特工 $agentId 本轮不可抽取');
  }
  return PickPlan(targetId: agentId, candidates: <String>[agentId]);
}
