import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/session_codec.dart';
import '../engine/session.dart' as engine;
import '../models/pick_mode.dart';
import '../models/session_state.dart';
import 'app_providers.dart';

/// 轮次池状态（唯一入口）。五种模式共用，任何模式抽中都走 [commit]。
///
/// 持久化 key 与桌面版一致（`vap.session.v1`），JSON 结构相同。
class SessionNotifier extends Notifier<SessionState> {
  @override
  SessionState build() {
    final prefs = ref.watch(sharedPrefsProvider);
    final catalog = ref.watch(agentsProvider);
    return decodeSession(prefs.getString(StorageKeys.session), catalog.order);
  }

  void _set(SessionState next) {
    state = next;
    ref
        .read(sharedPrefsProvider)
        .setString(StorageKeys.session, encodeJson(next.toJson()));
  }

  /// 抽中收尾：写历史、标记已用、更新展示特工 —— 所有模式唯一入口。
  void commit(String agentId, PickMode mode) =>
      _set(engine.commitPick(state, agentId, mode));

  /// 重置本轮：清空已用、重新洗牌卡阵，历史保留。
  void resetRound() => _set(engine.resetRound(state));

  void clearHistory() => _set(engine.clearHistory(state));

  void setMode(PickMode mode) {
    if (state.mode == mode) return;
    _set(state.copyWith(mode: mode));
  }

  void setEnabled(List<String> ids) =>
      _set(engine.setEnabledIds(state, ids, ref.read(agentsProvider).order));

  void toggleAgent(String id) {
    final enabled = state.enabledIds.contains(id);
    setEnabled(
      enabled
          ? state.enabledIds.where((x) => x != id).toList(growable: false)
          : <String>[...state.enabledIds, id],
    );
  }

  void toggleFavorite(String id) => _set(engine.toggleFavorite(state, id));
}

final sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);
