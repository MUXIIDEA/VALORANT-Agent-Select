import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:valorant_agent_picker_mobile/ui/stages/spin_wheel.dart';

/// `wheelNeedsRepaint` 回归测试。
///
/// 曾经的 bug：`shouldRepaint` 只比较 `ids.length` / `used.length`，
/// 当启用池「内容」变化但数量不变时（禁用 A 的同时启用 B）会漏判，
/// 转盘画面停留在旧扇区。这里逐条钉住判定逻辑。
void main() {
  group('wheelNeedsRepaint', () {
    // 两份不同的 Map 引用，用于验证 identical 分支
    final imagesA = <String, ui.Image>{};
    final imagesB = <String, ui.Image>{};

    test('全部相同：不重绘', () {
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: null,
          oldIds: <String>['a', 'b', 'c'],
          newIds: <String>['a', 'b', 'c'],
          oldUsed: <String>{'a'},
          newUsed: <String>{'a'},
          oldImages: imagesA,
          newImages: imagesA,
        ),
        isFalse,
      );
    });

    test('启用池内容变化但数量不变：必须重绘（核心回归）', () {
      // 禁用 c、同时启用 d —— 池子仍是 3 个，长度相同但内容变了
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: null,
          oldIds: <String>['a', 'b', 'c'],
          newIds: <String>['a', 'b', 'd'],
          oldUsed: <String>{},
          newUsed: <String>{},
          oldImages: imagesA,
          newImages: imagesA,
        ),
        isTrue,
      );
    });

    test('启用池顺序变化（数量不变）：必须重绘', () {
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: null,
          oldIds: <String>['a', 'b', 'c'],
          newIds: <String>['b', 'a', 'c'],
          oldUsed: <String>{},
          newUsed: <String>{},
          oldImages: imagesA,
          newImages: imagesA,
        ),
        isTrue,
      );
    });

    test('已用集合内容变化但数量不变：必须重绘', () {
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: null,
          oldIds: <String>['a', 'b', 'c'],
          newIds: <String>['a', 'b', 'c'],
          oldUsed: <String>{'a'},
          newUsed: <String>{'b'},
          oldImages: imagesA,
          newImages: imagesA,
        ),
        isTrue,
      );
    });

    test('高亮变化：必须重绘', () {
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: 'a',
          oldIds: <String>['a', 'b'],
          newIds: <String>['a', 'b'],
          oldUsed: <String>{},
          newUsed: <String>{},
          oldImages: imagesA,
          newImages: imagesA,
        ),
        isTrue,
      );
    });

    test('图片 Map 引用变化：必须重绘', () {
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: null,
          oldIds: <String>['a', 'b'],
          newIds: <String>['a', 'b'],
          oldUsed: <String>{},
          newUsed: <String>{},
          oldImages: imagesA,
          newImages: imagesB,
        ),
        isTrue,
      );
    });

    test('数量变化：必须重绘', () {
      expect(
        wheelNeedsRepaint(
          oldHighlightId: null,
          newHighlightId: null,
          oldIds: <String>['a', 'b', 'c'],
          newIds: <String>['a', 'b'],
          oldUsed: <String>{},
          newUsed: <String>{},
          oldImages: imagesA,
          newImages: imagesA,
        ),
        isTrue,
      );
    });
  });
}
