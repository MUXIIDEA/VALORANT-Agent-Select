import 'dart:convert';

import '../engine/session.dart';
import '../engine/random.dart';
import '../models/app_settings.dart';
import '../models/pick_mode.dart';
import '../models/session_state.dart';

/// 持久化编解码。
///
/// key 与 JSON 结构与桌面版保持一致（`vap.session.v1` / `vap.settings.v1`），
/// 便于排查问题时两端数据互相参考。
class StorageKeys {
  static const String session = 'vap.session.v1';
  static const String settings = 'vap.settings.v1';
}

/// 把任意来源（可能是损坏的旧数据）清洗成合法状态。
///
/// 与桌面版 `stores/session.ts` 的 `sanitize()` 规则一致：
/// 过滤非法 id、去重、校验 mode 枚举、对齐卡阵。
SessionState sanitizeSession(
  Object? raw,
  List<String> order, {
  Rng? rng,
}) {
  final random = rng ?? defaultRng;
  final base = createSessionState(order, rng: random);
  if (raw is! Map) return base;

  final json = Map<String, dynamic>.from(raw);
  final valid = order.toSet();

  final enabledSource = json['enabledIds'] is List
      ? (json['enabledIds'] as List).map((e) => e.toString()).toList()
      : order;
  final enabledIds = order.where((id) => enabledSource.contains(id)).toList(growable: false);
  final enabledSet = enabledIds.toSet();

  final usedSource = json['usedIds'] is List
      ? (json['usedIds'] as List).map((e) => e.toString()).toList()
      : const <String>[];
  final usedIds = <String>[];
  final usedSeen = <String>{};
  for (final id in usedSource) {
    if (enabledSet.contains(id) && usedSeen.add(id)) usedIds.add(id);
  }

  final history = <PickRecord>[];
  if (json['history'] is List) {
    for (final item in json['history'] as List) {
      if (item is! Map) continue;
      final record = Map<String, dynamic>.from(item);
      final agentId = record['agentId'];
      if (agentId is! String || !valid.contains(agentId)) continue;
      final roundRaw = record['round'];
      final tsRaw = record['timestamp'];
      history.add(
        PickRecord(
          round: roundRaw is num ? roundRaw.toInt() : 1,
          agentId: agentId,
          mode: PickMode.fromWire(record['mode']),
          timestamp: tsRaw is num ? tsRaw.toInt() : DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  final board = json['flipBoard'] is List
      ? (json['flipBoard'] as List)
          .map((e) => e.toString())
          .where(valid.contains)
          .toList(growable: false)
      : const <String>[];

  final favorites = json['favorites'] is List
      ? (json['favorites'] as List)
          .map((e) => e.toString())
          .where(valid.contains)
          .toList(growable: false)
      : const <String>[];

  final lastPickRaw = json['lastPickId'];
  final lastPickId = (lastPickRaw is String && usedIds.contains(lastPickRaw))
      ? lastPickRaw
      : null;

  return SessionState(
    mode: PickMode.fromWire(json['mode']),
    enabledIds: enabledIds,
    usedIds: usedIds,
    history: history,
    flipBoard: reconcileFlipBoard(board, enabledIds, rng: random),
    favorites: favorites,
    lastPickId: lastPickId,
  );
}

/// 解析 JSON 字符串，失败时返回 null（由调用方回落默认状态）。
Object? decodeJsonOrNull(String? source) {
  if (source == null || source.isEmpty) return null;
  try {
    return jsonDecode(source);
  } catch (_) {
    return null;
  }
}

String encodeJson(Map<String, dynamic> value) => jsonEncode(value);

/// 读取设置（容错）。
AppSettings decodeSettings(String? source) =>
    AppSettings.fromJson(decodeJsonOrNull(source));

/// 读取轮次池（容错）。
SessionState decodeSession(String? source, List<String> order, {Rng? rng}) =>
    sanitizeSession(decodeJsonOrNull(source), order, rng: rng);
