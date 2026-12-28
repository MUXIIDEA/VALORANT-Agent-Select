import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:valorant_agent_picker_mobile/engine/random.dart';

/// 与桌面版 `tests/random.spec.ts` 用例一一对应。
void main() {
  group('random 无偏随机', () {
    test('nextInt 结果始终落在 [0, max)', () {
      final rng = Rng(Random(42));
      for (final max in <int>[1, 2, 3, 7, 30, 1000]) {
        for (var i = 0; i < 200; i++) {
          final v = rng.nextInt(max);
          expect(v, greaterThanOrEqualTo(0));
          expect(v, lessThan(max));
        }
      }
      expect(rng.nextInt(1), 0);
      expect(() => rng.nextInt(0), throwsArgumentError);
      expect(() => rng.nextInt(-3), throwsArgumentError);
    });

    test('分布大致均匀（30 个桶，20000 次抽样）', () {
      final rng = Rng(Random(7));
      final buckets = List<int>.filled(30, 0);
      const total = 20000;
      for (var i = 0; i < total; i++) {
        buckets[rng.nextInt(30)] += 1;
      }
      final expected = total / 30;
      for (final count in buckets) {
        // 允许 ±15% 的统计波动
        expect((count - expected).abs() / expected, lessThan(0.15));
      }
    });

    test('shuffle 是排列，不丢元素且不修改原列表', () {
      final rng = Rng(Random(3));
      final source = List<int>.generate(30, (i) => i);
      final result = rng.shuffle(source);
      expect(result, hasLength(30));
      expect(List<int>.of(result)..sort(), source);
      expect(source[0], 0);
      expect(source[29], 29);
    });

    test('sampleWithoutReplacement 无重复且数量正确', () {
      final rng = Rng(Random(5));
      final source = List<int>.generate(30, (i) => i);
      final three = rng.sampleWithoutReplacement(source, 3);
      expect(three, hasLength(3));
      expect(three.toSet(), hasLength(3));

      expect(rng.sampleWithoutReplacement(source, 99), hasLength(30));
      expect(rng.sampleWithoutReplacement(source, 0), isEmpty);
    });

    test('pickOne / range 边界', () {
      final rng = Rng(Random(11));
      expect(rng.pickOne(<String>['only']), 'only');
      expect(() => rng.pickOne(<String>[]), throwsArgumentError);
      for (var i = 0; i < 200; i++) {
        final v = rng.range(2600, 3200);
        expect(v, greaterThanOrEqualTo(2600));
        expect(v, lessThanOrEqualTo(3200));
      }
    });

    test('默认随机源为密码学安全（不抛异常且可用）', () {
      expect(defaultRng.nextInt(30), inInclusiveRange(0, 29));
    });
  });
}
