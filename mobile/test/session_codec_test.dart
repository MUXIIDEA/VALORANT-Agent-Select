import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:valorant_agent_picker_mobile/data/session_codec.dart';
import 'package:valorant_agent_picker_mobile/engine/session.dart';
import 'package:valorant_agent_picker_mobile/models/pick_mode.dart';

/// 持久化清洗规则与桌面版 `stores/session.ts` 的 `sanitize()` 对齐。
void main() {
  final order = List<String>.generate(30, (i) => 'agent${i + 1}');

  group('sessionCodec 持久化清洗', () {
    test('null / 非 Map / 损坏 JSON 都回落到默认状态', () {
      final base = createSessionState(order);
      for (final raw in <Object?>[null, 'not-a-map', 42, <String>['x']]) {
        final state = sanitizeSession(raw, order);
        expect(state.enabledIds, base.enabledIds);
        expect(state.usedIds, isEmpty);
        expect(state.history, isEmpty);
        expect(state.mode, PickMode.spin);
      }
      expect(decodeJsonOrNull('{broken'), isNull);
      expect(decodeJsonOrNull(''), isNull);
      expect(decodeJsonOrNull(null), isNull);
    });

    test('过滤非法 id、重复 id 与非法 mode', () {
      final raw = <String, dynamic>{
        'mode': 'unknown-mode',
        'enabledIds': <String>['agent2', 'agent1', 'ghost', 'agent2'],
        'usedIds': <String>['agent1', 'agent1', 'ghost', 'agent99'],
        'history': <Object>[
          <String, dynamic>{
            'round': 1,
            'agentId': 'agent1',
            'mode': 'radar',
            'timestamp': 1700000000000,
          },
          <String, dynamic>{'round': 2, 'agentId': 'ghost', 'mode': 'spin'},
          'garbage',
        ],
        'flipBoard': <String>['agent1', 'ghost', 'agent2'],
        'favorites': <String>['agent2', 'ghost'],
        'lastPickId': 'agent1',
      };

      final state = sanitizeSession(raw, order);

      expect(state.mode, PickMode.spin); // 非法 mode 回落
      expect(state.enabledIds, <String>['agent1', 'agent2']); // 按全局顺序、去重、过滤非法
      expect(state.usedIds, <String>['agent1']); // 去重 + 必须属于启用池
      expect(state.history, hasLength(1));
      expect(state.history.first.mode, PickMode.radar);
      expect(state.flipBoard, <String>['agent1', 'agent2']); // 保留旧卡位，非法项移除
      expect(state.favorites, <String>['agent2']);
      expect(state.lastPickId, 'agent1');
    });

    test('lastPickId 不在已用列表时置空', () {
      final state = sanitizeSession(<String, dynamic>{
        'enabledIds': order,
        'usedIds': <String>['agent1'],
        'lastPickId': 'agent2',
      }, order);
      expect(state.lastPickId, isNull);
    });

    test('round / timestamp 类型不符时回落', () {
      final state = sanitizeSession(<String, dynamic>{
        'enabledIds': order,
        'history': <Object>[
          <String, dynamic>{'agentId': 'agent1', 'round': 'x', 'timestamp': 'y'},
        ],
      }, order);
      expect(state.history, hasLength(1));
      expect(state.history.first.round, 1);
      expect(state.history.first.timestamp, greaterThan(0));
    });

    test('toJson → sanitize 往返不丢数据', () {
      var state = createSessionState(order);
      for (var i = 0; i < 5; i++) {
        final plan = planPick(state);
        state = commitPick(state, plan.targetId, PickMode.dice, timestamp: 1700000000000 + i);
      }
      state = toggleFavorite(state, state.usedIds.first);

      final restored = sanitizeSession(
        jsonDecode(jsonEncode(state.toJson())),
        order,
      );

      expect(restored.mode, state.mode);
      expect(restored.enabledIds, state.enabledIds);
      expect(restored.usedIds, state.usedIds);
      expect(restored.history.length, state.history.length);
      expect(restored.history.last.mode, PickMode.dice);
      expect(restored.flipBoard, state.flipBoard);
      expect(restored.favorites, state.favorites);
      expect(restored.lastPickId, state.lastPickId);
    });

    test('设置读取容错：桌面端专有字段被忽略', () {
      final settings = decodeSettings(
        jsonEncode(<String, dynamic>{
          'muted': true,
          'volume': 2.5, // 越界，裁剪到 1.0
          'animLevel': 'reduced',
          'alwaysOnTop': true, // 桌面端专有，忽略
          'globalHotkey': 'F8', // 桌面端专有，忽略
        }),
      );
      expect(settings.muted, isTrue);
      expect(settings.volume, 1.0);
      expect(settings.animLevel.wire, 'reduced');
      expect(settings.animScale, 0.5);
      expect(settings.haptics, isTrue);
      expect(settings.shakeToPick, isFalse);
    });
  });
}
