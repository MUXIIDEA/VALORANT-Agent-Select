import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:valorant_agent_picker_mobile/engine/wheel_math.dart';

/// 与桌面版 `tests/wheelMath.spec.ts` 用例一一对应。
void main() {
  group('wheelMath 转盘角度', () {
    test('目标角度能让指定扇区停在指针下', () {
      for (var n = 1; n <= 30; n++) {
        for (var i = 0; i < n; i++) {
          final rotation = targetAngleForIndex(i, n);
          expect(indexAtPointer(rotation, n), i);
          // 指针在正上方：扇区中心角 + 旋转角 ≡ 0 (mod 360)
          expect(normalizeAngle(sectorCenter(i, n) + rotation), closeTo(0, 1e-6));
        }
      }
    });

    test('planSpin 从任意当前角度出发都能精确停在目标扇区', () {
      for (var n = 1; n <= 30; n++) {
        for (var i = 0; i < n; i++) {
          for (final turns in <int>[4, 5, 6]) {
            for (final current in <double>[0, 17.3, 123.456, 359.9]) {
              final plan = planSpin(current, i, n, turns);
              expect(indexAtPointer(plan.to, n), i);
              expect(plan.delta, greaterThanOrEqualTo(360.0 * turns));
              expect(plan.delta, lessThan(360.0 * (turns + 1)));
            }
          }
        }
      }
    });

    test('1000 次随机旋转：落点扇区 == 抽人结果（需求报告验收要点）', () {
      final random = Random(20261228);
      for (var k = 0; k < 1000; k++) {
        final n = 1 + (k % 30);
        final target = random.nextInt(n);
        final current = random.nextDouble() * 360;
        final turns = 4 + random.nextInt(3);
        final plan = planSpin(current, target, n, turns);
        expect(indexAtPointer(plan.to, n), target);
        expect(indexAtPointer(normalizeAngle(plan.to), n), target);
      }
    });

    test('缓动单调递增且首尾归一', () {
      var prev = -1.0;
      for (var t = 0.0; t <= 1.0001; t += 0.05) {
        final v = easeOutQuart(t > 1 ? 1 : t);
        expect(v, greaterThanOrEqualTo(prev));
        prev = v;
      }
      expect(easeOutQuart(0), 0);
      expect(easeOutQuart(1), 1);
      expect(easeOutCubic(0), 0);
      expect(easeOutCubic(1), 1);
    });

    test('边界计数用于 tick 音效', () {
      expect(boundariesCrossed(0, 0, 30), 0);
      expect(boundariesCrossed(0, 12, 30), 1);
      expect(boundariesCrossed(0, 360, 30), 30);
      expect(boundariesCrossed(1, 11, 30), 0);
      expect(boundariesCrossed(11, 13, 30), 1);
      expect(boundariesCrossed(11, 25, 30), 2);
    });

    test('扇区数非法时抛错', () {
      expect(() => sectorStep(0), throwsArgumentError);
      expect(() => sectorStep(-1), throwsArgumentError);
    });
  });
}
