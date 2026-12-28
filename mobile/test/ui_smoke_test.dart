import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:valorant_agent_picker_mobile/main.dart';
import 'package:valorant_agent_picker_mobile/models/pick_mode.dart';
import 'package:valorant_agent_picker_mobile/providers/app_providers.dart';
import 'package:valorant_agent_picker_mobile/providers/pick_provider.dart';
import 'package:valorant_agent_picker_mobile/providers/session_provider.dart';
import 'package:valorant_agent_picker_mobile/providers/ui_providers.dart';
import 'package:valorant_agent_picker_mobile/ui/widgets/vap_icon.dart';

import 'support/fixtures.dart';

/// 主界面冒烟测试：渲染、抽屉、重置确认、模式切换。
///
/// 关闭音效 / 触觉 / 屏幕常亮，避免测试环境缺少插件实现。
void main() {
  Future<ProviderContainer> pump(WidgetTester tester, {Size size = const Size(400, 860)}) async {
    // 用 tester.view 改窗口尺寸（setSurfaceSize 已废弃，会让 MediaQuery 与实际布局尺寸不同步）
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'vap.settings.v1': jsonEncode(<String, Object>{
        'muted': true,
        'haptics': false,
        'keepScreenOn': false,
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        agentsProvider.overrideWithValue(buildTestCatalog()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const VapApp()),
    );
    return container;
  }

  Finder iconNamed(String name) =>
      find.byWidgetPredicate((w) => w is VapIcon && w.name == name);

  testWidgets('竖屏渲染：模式栏 / 结果区 / 主按钮', (tester) async {
    await pump(tester);

    expect(find.text('旋转选人'), findsOneWidget);
    expect(find.text('待选人'), findsOneWidget);
    expect(find.text('点击下方按钮开始选人'), findsOneWidget);
    expect(find.text('下一局选人'), findsOneWidget);
    expect(find.text('选人记录'), findsOneWidget);
    expect(find.text('重置本轮'), findsOneWidget);
    // 空闲态：剩余 30 / 30，第 01 局
    expect(find.text('30'), findsOneWidget);
    expect(find.text('/ 30'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
  });

  testWidgets('横屏 / 平板使用左右分栏', (tester) async {
    await pump(tester, size: const Size(900, 500));

    expect(find.text('下一局选人'), findsOneWidget);
    expect(find.text('待选人'), findsOneWidget);
    // 左右分栏：唯一含两个 Expanded 的 Row，比例 55 : 45
    final wideRow = tester
        .widgetList<Row>(find.byType(Row))
        .firstWhere((row) => row.children.whereType<Expanded>().length == 2);
    expect(
      wideRow.children.whereType<Expanded>().map((e) => e.flex).toList(),
      <int>[55, 45],
    );
  });

  testWidgets('英雄池抽屉：开关特工并回写状态', (tester) async {
    final container = await pump(tester);

    await tester.tap(iconNamed('grid'));
    await tester.pump();
    expect(find.text('英雄池'), findsOneWidget);
    expect(container.read(sheetProvider), SheetKind.pool);

    // 头像资源不存在，让加载失败的回调在卡片仍挂载时落地
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();

    // 关闭一位特工
    await tester.tap(find.text('特工1'));
    await tester.pump();
    expect(container.read(sessionProvider).enabledIds, hasLength(29));

    await tester.tap(find.text('完成'));
    await tester.pump();
    expect(container.read(sheetProvider), isNull);
    expect(find.text('英雄池'), findsNothing);
  });

  testWidgets('设置抽屉可进入使用说明并返回', (tester) async {
    final container = await pump(tester);

    await tester.tap(iconNamed('settings'));
    await tester.pump();
    expect(find.text('设置'), findsOneWidget);

    await tester.tap(find.text('使用说明'));
    await tester.pump();
    expect(container.read(sheetProvider), SheetKind.help);
    expect(find.text('使用说明'), findsOneWidget);

    await tester.tap(find.text('返回设置'));
    await tester.pump();
    expect(container.read(sheetProvider), SheetKind.settings);
  });

  testWidgets('重置本轮需要二次确认', (tester) async {
    await pump(tester);

    await tester.tap(find.text('重置本轮'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('重置本轮？'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('重置本轮？'), findsNothing);
  });

  testWidgets('雷达锁定：扫描结束后锁定目标', (tester) async {
    final container = await pump(tester);
    container.read(sessionProvider.notifier).setMode(PickMode.radar);
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('stage-start')));
    await tester.pump();

    for (var i = 0; i < 80 && container.read(pickProvider).busy; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    final session = container.read(sessionProvider);
    expect(session.usedIds, hasLength(1));
    expect(session.history, hasLength(1));
    expect(session.history.single.mode, PickMode.radar);
  });

  testWidgets('翻卡选人：点选卡背翻开指定特工', (tester) async {
    final container = await pump(tester);
    container.read(sessionProvider.notifier).setMode(PickMode.flip);
    await tester.pump();

    final board = container.read(sessionProvider).flipBoard;
    expect(board, hasLength(30));
    expect(find.text('未翻开 30 / 30'), findsOneWidget);

    final targetId = board.first;
    await tester.tap(find.byKey(ValueKey<String>('card-$targetId')));
    await tester.pump();

    for (var i = 0; i < 40 && container.read(pickProvider).busy; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    final session = container.read(sessionProvider);
    expect(session.usedIds, <String>[targetId]);
    expect(session.history.single.mode, PickMode.flip);
    expect(find.text('未翻开 29 / 30'), findsOneWidget);
  });

  testWidgets('摇骰选人：翻滚结束后锁定目标', (tester) async {
    final container = await pump(tester);
    container.read(sessionProvider.notifier).setMode(PickMode.dice);
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('stage-start')));
    await tester.pump();

    for (var i = 0; i < 80 && container.read(pickProvider).busy; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    final session = container.read(sessionProvider);
    expect(session.usedIds, hasLength(1));
    expect(session.history, hasLength(1));
    expect(session.history.single.mode, PickMode.dice);
    expect(find.text('LOCKED'), findsOneWidget);
  });

  testWidgets('五种模式都能渲染出各自舞台', (tester) async {
    final container = await pump(tester);

    for (final mode in PickMode.values) {
      container.read(sessionProvider.notifier).setMode(mode);
      await tester.pump();
      expect(container.read(sessionProvider).mode, mode);
    }
  });

  testWidgets('三连锁定：动画跑完后只锁定最后一位', (tester) async {
    final container = await pump(tester);
    container.read(sessionProvider.notifier).setMode(PickMode.triple);
    await tester.pump();

    expect(find.text('等待候选'), findsNWidgets(3));

    await tester.tap(find.byKey(const ValueKey<String>('stage-start')));
    await tester.pump();

    // 推进时间直到动画结束（最多 8 秒）
    for (var i = 0; i < 80 && container.read(pickProvider).busy; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    // 立绘资源不存在：让加载失败的回调在组件仍挂载时落地
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pumpAndSettle();

    final session = container.read(sessionProvider);
    expect(session.usedIds, hasLength(1));
    expect(session.history, hasLength(1));
    expect(session.history.single.mode, PickMode.triple);
    expect(session.lastPickId, session.usedIds.single);
    expect(find.text('LOCKED'), findsOneWidget);
  });
}
