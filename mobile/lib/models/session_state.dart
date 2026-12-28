import 'pick_mode.dart';

/// 一条选人记录。
class PickRecord {
  const PickRecord({
    required this.round,
    required this.agentId,
    required this.mode,
    required this.timestamp,
  });

  /// 本轮第几局（从 1 开始）。
  final int round;
  final String agentId;
  final PickMode mode;

  /// 毫秒时间戳。
  final int timestamp;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'round': round,
        'agentId': agentId,
        'mode': mode.wire,
        'timestamp': timestamp,
      };
}

/// 轮次池状态（不可变）。五种模式共用这一份状态。
///
/// 字段名与桌面版 `SessionState` 完全一致，持久化 JSON 结构相同。
class SessionState {
  SessionState({
    required this.mode,
    required List<String> enabledIds,
    required List<String> usedIds,
    required List<PickRecord> history,
    required List<String> flipBoard,
    required List<String> favorites,
    required this.lastPickId,
  })  : enabledIds = List<String>.unmodifiable(enabledIds),
        usedIds = List<String>.unmodifiable(usedIds),
        history = List<PickRecord>.unmodifiable(history),
        flipBoard = List<String>.unmodifiable(flipBoard),
        favorites = List<String>.unmodifiable(favorites);

  final PickMode mode;

  /// 本轮启用的特工（分母）。
  final List<String> enabledIds;

  /// 本轮已抽中（同一轮内不再出现）。
  final List<String> usedIds;

  final List<PickRecord> history;

  /// 翻卡模式专用：洗牌后的卡位顺序（下标 = 卡位，值 = agentId）。
  final List<String> flipBoard;

  /// 常选（收藏）。
  final List<String> favorites;

  /// 当前展示在结果区的特工；重置本轮后清空。
  final String? lastPickId;

  SessionState copyWith({
    PickMode? mode,
    List<String>? enabledIds,
    List<String>? usedIds,
    List<PickRecord>? history,
    List<String>? flipBoard,
    List<String>? favorites,
    String? lastPickId,
    bool clearLastPick = false,
  }) {
    return SessionState(
      mode: mode ?? this.mode,
      enabledIds: enabledIds ?? this.enabledIds,
      usedIds: usedIds ?? this.usedIds,
      history: history ?? this.history,
      flipBoard: flipBoard ?? this.flipBoard,
      favorites: favorites ?? this.favorites,
      lastPickId: clearLastPick ? null : (lastPickId ?? this.lastPickId),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'mode': mode.wire,
        'enabledIds': enabledIds,
        'usedIds': usedIds,
        'history': history.map((r) => r.toJson()).toList(growable: false),
        'flipBoard': flipBoard,
        'favorites': favorites,
        'lastPickId': lastPickId,
      };
}
