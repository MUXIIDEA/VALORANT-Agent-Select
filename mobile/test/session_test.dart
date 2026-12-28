import 'package:flutter_test/flutter_test.dart';
import 'package:valorant_agent_picker_mobile/engine/session.dart';
import 'package:valorant_agent_picker_mobile/models/pick_mode.dart';

/// 与桌面版 `tests/session.spec.ts` 用例一一对应。
void main() {
  final order = List<String>.generate(30, (i) => 'agent${i + 1}');
  const modes = PickMode.values;

  group('session 轮次池', () {
    test('连续抽 30 次互不重复，抽完进入本轮完成状态', () {
      var state = createSessionState(order);
      final seen = <String>{};
      for (var i = 0; i < 30; i++) {
        final plan = planPick(state);
        expect(seen.contains(plan.targetId), isFalse);
        seen.add(plan.targetId);
        state = commitPick(state, plan.targetId, PickMode.spin);
        expect(remainingCount(state), 30 - (i + 1));
        expect(roundLabel(state), i + 1);
      }
      expect(seen, hasLength(30));
      expect(isRoundComplete(state), isTrue);
      expect(() => planPick(state), throwsStateError);
    });

    test('跨模式切换不重复抽人（TC-14）', () {
      var state = createSessionState(order);
      final seen = <String>[];
      const sequence = <PickMode>[
        PickMode.spin,
        PickMode.spin,
        PickMode.spin,
        PickMode.radar,
        PickMode.radar,
        PickMode.flip,
        PickMode.flip,
      ];
      for (final mode in sequence) {
        final plan = planPick(state, mode: mode);
        state = commitPick(state, plan.targetId, mode);
        seen.add(plan.targetId);
      }
      expect(seen.toSet(), hasLength(seen.length));
      expect(remainingCount(state), 30 - seen.length);
      expect(state.history.map((r) => r.mode).toList(), sequence);
    });

    test('三连锁定：3 个候选互不相同，只有第 3 个计入已用与历史（TC-10）', () {
      var state = createSessionState(order);
      final plan = planPick(state, mode: PickMode.triple);
      expect(plan.candidates, hasLength(3));
      expect(plan.candidates.toSet(), hasLength(3));
      expect(plan.targetId, plan.candidates[2]);

      state = commitPick(state, plan.targetId, PickMode.triple);
      expect(state.usedIds, <String>[plan.targetId]);
      expect(state.history, hasLength(1));
      // 被淘汰的两位仍留在可用池
      final available = availableIds(state);
      expect(available, contains(plan.candidates[0]));
      expect(available, contains(plan.candidates[1]));
      expect(available, isNot(contains(plan.targetId)));
    });

    test('三连锁定：池内不足 3 人时取 min(3, N)', () {
      var state = createSessionState(order.sublist(0, 2));
      final plan = planPick(state, mode: PickMode.triple);
      expect(plan.candidates, hasLength(2));
      expect(plan.targetId, plan.candidates[1]);

      state = createSessionState(order.sublist(0, 1));
      final single = planPick(state, mode: PickMode.triple);
      expect(single.candidates, hasLength(1));
      expect(single.targetId, order[0]);
    });

    test('重复提交同一特工会被拒绝', () {
      var state = createSessionState(order);
      state = commitPick(state, 'agent1', PickMode.spin);
      expect(() => commitPick(state, 'agent1', PickMode.spin), throwsStateError);
      expect(() => commitPick(state, 'not-enabled', PickMode.spin), throwsStateError);
    });

    test('重置本轮：清空已用、保留历史、重新洗牌（TC-04）', () {
      var state = createSessionState(order);
      for (var i = 0; i < 6; i++) {
        final plan = planPick(state);
        state = commitPick(state, plan.targetId, PickMode.spin);
      }
      expect(state.usedIds, hasLength(6));
      final historyBefore = state.history.length;

      state = resetRound(state);
      expect(state.usedIds, isEmpty);
      expect(state.history, hasLength(historyBefore));
      expect(state.lastPickId, isNull);
      expect(remainingCount(state), 30);
      expect(roundLabel(state), 1);
      expect(List<String>.of(state.flipBoard)..sort(), List<String>.of(order)..sort());
    });

    test('启用池变更：顺序稳定、已用与卡阵同步对齐', () {
      var state = createSessionState(order);
      state = commitPick(state, 'agent3', PickMode.spin);
      state = commitPick(state, 'agent5', PickMode.spin);

      // 禁用已抽中的 agent3
      final next = setEnabledIds(
        state,
        order.where((id) => id != 'agent3').toList(),
        order,
      );
      expect(next.enabledIds, isNot(contains('agent3')));
      expect(next.usedIds, <String>['agent5']);
      expect(next.flipBoard, isNot(contains('agent3')));
      expect(remainingCount(next), next.enabledIds.length - 1);
      // 顺序仍然遵循全局顺序
      expect(next.enabledIds, order.where((id) => id != 'agent3').toList());

      // 重新启用后回到池中
      final back = setEnabledIds(next, order, order);
      expect(back.enabledIds, order);
      expect(back.usedIds, <String>['agent5']);
      expect(List<String>.of(back.flipBoard)..sort(), List<String>.of(order)..sort());
    });

    test('卡阵对齐：未翻开的卡保持原位，新启用的追加到末尾', () {
      final next = reconcileFlipBoard(
        <String>['a', 'b', 'c', 'd'],
        <String>['b', 'd', 'e', 'f'],
      );
      expect(next.sublist(0, 2), <String>['b', 'd']);
      expect(List<String>.of(next.sublist(2))..sort(), <String>['e', 'f']);
      expect(next.toSet(), hasLength(4));
    });

    test('翻卡点选：只允许点选仍在可用池中的特工', () {
      var state = createSessionState(order);
      final plan = planPickForAgent(state, 'agent7', mode: PickMode.flip);
      expect(plan.targetId, 'agent7');
      state = commitPick(state, 'agent7', PickMode.flip);
      expect(() => planPickForAgent(state, 'agent7', mode: PickMode.flip), throwsStateError);
    });

    test('常选收藏可切换', () {
      var state = createSessionState(order);
      state = toggleFavorite(state, 'agent2');
      expect(state.favorites, <String>['agent2']);
      state = toggleFavorite(state, 'agent2');
      expect(state.favorites, isEmpty);
    });

    test('五种模式抽人结果都落在可用池内', () {
      for (final mode in modes) {
        var state = createSessionState(order);
        state = commitPick(state, 'agent1', PickMode.spin);
        final plan = planPick(state, mode: mode);
        expect(availableIds(state), contains(plan.targetId));
        expect(plan.targetId, isNot('agent1'));
      }
    });
  });
}
