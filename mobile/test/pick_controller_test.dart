import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorant_agent_picker_mobile/engine/audio.dart';
import 'package:valorant_agent_picker_mobile/engine/haptics.dart';
import 'package:valorant_agent_picker_mobile/models/pick_mode.dart';
import 'package:valorant_agent_picker_mobile/models/pending_pick.dart';
import 'package:valorant_agent_picker_mobile/providers/app_providers.dart';
import 'package:valorant_agent_picker_mobile/providers/pick_provider.dart';
import 'package:valorant_agent_picker_mobile/providers/session_provider.dart';
import 'package:valorant_agent_picker_mobile/providers/ui_providers.dart';

import 'support/fixtures.dart';

/// 抽人控制器：「先定结果，再演动画」的状态机契约。
///
/// 模式组件（转盘 / 三连 / 骰子 / 翻卡 / 雷达）只负责把画面收敛到
/// `pending.targetId`，动画结束后统一调用 `finish()`。
void main() {
  late bool hapticsBefore;
  late bool mutedBefore;

  setUp(() {
    hapticsBefore = Haptics.enabled;
    mutedBefore = sfx.muted;
    // 测试环境没有插件实现：关掉触觉与音效，避免平台通道异常
    Haptics.enabled = false;
    sfx.setMuted(true);
  });

  tearDown(() {
    Haptics.enabled = hapticsBefore;
    sfx.setMuted(mutedBefore);
  });

  Future<ProviderContainer> makeContainer({
    Map<String, Object> initial = const <String, Object>{},
  }) async {
    SharedPreferences.setMockInitialValues(initial);
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        agentsProvider.overrideWithValue(buildTestCatalog()),
      ],
    );
  }

  test('trigger 先定结果并进入 busy，finish 统一收尾', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    final controller = container.read(pickProvider.notifier);
    controller.trigger(PickSource.button);

    final pending = container.read(pickProvider).pending;
    expect(container.read(pickProvider).busy, isTrue);
    expect(pending, isNotNull);
    expect(pending!.mode, PickMode.spin);
    expect(container.read(sessionProvider).enabledIds, contains(pending.targetId));
    expect(container.read(sessionProvider).usedIds, isEmpty);

    // 动画期间重复触发被忽略（不产生新的 seq）
    controller.trigger(PickSource.button);
    expect(container.read(pickProvider).pending!.seq, pending.seq);

    controller.finish();

    final session = container.read(sessionProvider);
    expect(session.usedIds, <String>[pending.targetId]);
    expect(session.history, hasLength(1));
    expect(session.history.single.agentId, pending.targetId);
    expect(session.history.single.round, 1);
    expect(session.history.single.mode, PickMode.spin);
    expect(session.lastPickId, pending.targetId);
    expect(container.read(pickProvider).busy, isFalse);
    expect(container.read(pickProvider).pending, isNull);
  });

  test('abort 中止时不写入记录', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    final controller = container.read(pickProvider.notifier);
    controller.trigger(PickSource.button);
    controller.abort('测试中止');

    expect(container.read(pickProvider).busy, isFalse);
    expect(container.read(sessionProvider).usedIds, isEmpty);
    expect(container.read(sessionProvider).history, isEmpty);
  });

  test('抽屉打开时不允许触发', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    container.read(sheetProvider.notifier).open(SheetKind.pool);
    container.read(pickProvider.notifier).trigger(PickSource.button);

    expect(container.read(pickProvider).busy, isFalse);
  });

  test('英雄池为空时提示且不进入 busy', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    container.read(sessionProvider.notifier).setEnabled(const <String>[]);
    container.read(pickProvider.notifier).trigger(PickSource.button);

    expect(container.read(pickProvider).busy, isFalse);
    expect(container.read(toastProvider), isNotEmpty);
  });

  test('本轮抽完后提示重置，不再产生抽人', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    final session = container.read(sessionProvider.notifier);
    session.setEnabled(<String>['agent1', 'agent2']);

    final controller = container.read(pickProvider.notifier);
    for (var i = 0; i < 2; i++) {
      controller.trigger(PickSource.button);
      controller.finish();
    }

    expect(container.read(sessionProvider).usedIds, hasLength(2));
    controller.trigger(PickSource.button);
    expect(container.read(pickProvider).busy, isFalse);
    expect(container.read(sessionProvider).history, hasLength(2));
  });

  test('看门狗：无人收尾时自动中止，不写记录', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    final timeout = PickController.watchdogTimeout;
    PickController.watchdogTimeout = const Duration(milliseconds: 60);
    addTearDown(() => PickController.watchdogTimeout = timeout);

    container.read(pickProvider.notifier).trigger(PickSource.button);
    expect(container.read(pickProvider).busy, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(container.read(pickProvider).busy, isFalse);
    expect(container.read(sessionProvider).history, isEmpty);
    expect(container.read(sessionProvider).usedIds, isEmpty);
  });

  test('三连锁定：一次性取 3 个候选，最后一个即结果', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    container.read(sessionProvider.notifier).setMode(PickMode.triple);
    container.read(pickProvider.notifier).trigger(PickSource.button);

    final pending = container.read(pickProvider).pending!;
    expect(pending.mode, PickMode.triple);
    expect(pending.candidates, hasLength(3));
    expect(pending.candidates.toSet(), hasLength(3));
    expect(pending.candidates.last, pending.targetId);
  });

  test('翻卡点选指定卡位：目标即该特工', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    final controller = container.read(pickProvider.notifier);
    controller.trigger(PickSource.card, agentId: 'agent7');

    final pending = container.read(pickProvider).pending!;
    expect(pending.targetId, 'agent7');
    expect(pending.source, PickSource.card);

    controller.finish();
    expect(container.read(sessionProvider).usedIds, <String>['agent7']);
  });

  test('翻卡点选已用特工：提示且不进入 busy', () async {
    final container = await makeContainer();
    addTearDown(container.dispose);

    final controller = container.read(pickProvider.notifier);
    controller.trigger(PickSource.card, agentId: 'agent7');
    controller.finish();

    controller.trigger(PickSource.card, agentId: 'agent7');
    expect(container.read(pickProvider).busy, isFalse);
    expect(container.read(sessionProvider).history, hasLength(1));
  });
}
