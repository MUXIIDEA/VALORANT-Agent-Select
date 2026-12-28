import 'dart:math';

/// 无偏随机：统一使用 `Random.secure()`（CSPRNG）+ 拒绝采样。
///
/// 与桌面版 `src/renderer/src/engine/random.ts` 语义一一对应：
/// - 桌面版用 `crypto.getRandomValues`，这里用 `Random.secure()`，同为密码学安全随机源；
/// - 保留拒绝采样是为了与桌面版显式对齐、便于逐行对照
///   （Dart 的 `Random.nextInt` 内部本身已做无偏处理）。
///
/// 注意：两端随机序列不同，因此**不要**设计「同一 seed 跨端复现同一结果」。
class Rng {
  Rng([Random? random]) : _random = random ?? Random.secure();

  final Random _random;

  /// `[0, maxExclusive)` 上的等概率整数。
  ///
  /// 拒绝采样：丢弃落在 `[limit, 2^32)` 的值，保证每个余数等概率，
  /// 避免「某位特工更容易被抽中」的争议。
  int nextInt(int maxExclusive) {
    if (maxExclusive <= 0) {
      throw ArgumentError.value(maxExclusive, 'maxExclusive', '需要正整数上限');
    }
    if (maxExclusive == 1) return 0;
    const uint32Range = 0x100000000;
    final limit = uint32Range - (uint32Range % maxExclusive);
    int value;
    do {
      value = _random.nextInt(uint32Range);
    } while (value >= limit);
    return value % maxExclusive;
  }

  /// 从非空列表中等概率取一个元素。
  T pickOne<T>(List<T> list) {
    if (list.isEmpty) {
      throw ArgumentError.value(list, 'list', 'pickOne 不能从空列表中抽取');
    }
    return list[nextInt(list.length)];
  }

  /// Fisher-Yates 全量洗牌，返回新列表（不修改入参）。
  List<T> shuffle<T>(List<T> list) {
    final arr = List<T>.of(list);
    for (var i = arr.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = arr[i];
      arr[i] = arr[j];
      arr[j] = tmp;
    }
    return arr;
  }

  /// 无放回抽取 k 个不同元素（k 大于长度时返回全部）。
  List<T> sampleWithoutReplacement<T>(List<T> list, int k) {
    final arr = shuffle(list);
    final take = k < 0 ? 0 : (k > arr.length ? arr.length : k);
    return arr.sublist(0, take);
  }

  /// `[min, max]` 闭区间随机整数。
  int range(int min, int max) => min + nextInt(max - min + 1);
}

/// 默认随机源（密码学安全）。
///
/// dev 环境如需复现问题，可构造 `Rng(Random(42))` 并显式传入各引擎函数。
final Rng defaultRng = Rng();
