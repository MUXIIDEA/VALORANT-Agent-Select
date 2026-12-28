import 'dart:math' show max, pow;

/// 转盘角度数学（纯函数，无 Flutter 依赖，单元测试直接覆盖）。
///
/// 与桌面版 `src/renderer/src/engine/wheelMath.ts` 逐式对应。
///
/// 约定：
/// - 角度单位为「度」，0° = 正上方，顺时针为正；
/// - 指针固定在 0°（正上方），不随转盘旋转；
/// - 转盘上第 i 个扇区（i = 0..n-1）的中心角 = (i + 0.5) * (360 / n)；
/// - 转盘整体旋转 rotation 之后，扇区中心角变为 center + rotation，
///   因此当 (center + rotation) mod 360 == 0 时，该扇区正好停在指针下。

double sectorStep(int n) {
  if (n <= 0) throw ArgumentError.value(n, 'n', '扇区数必须大于 0');
  return 360 / n;
}

double sectorCenter(int index, int n) => (index + 0.5) * sectorStep(n);

double normalizeAngle(double deg) {
  final m = deg % 360;
  return m < 0 ? m + 360 : m;
}

/// 让第 index 个扇区停在指针下所需的「模 360」旋转角。
double targetAngleForIndex(int index, int n) =>
    normalizeAngle(360 - sectorCenter(index, n));

/// 给定旋转角，指针下方是第几个扇区。
///
/// 与绘制使用同一套角度，结果必然一致。
int indexAtPointer(double rotation, int n) {
  final angle = normalizeAngle(360 - normalizeAngle(rotation));
  final index = (angle / sectorStep(n) + 1e-9).floor();
  return index.clamp(0, n - 1);
}

/// 一次旋转的计划：从 [from] 转到 [to]，共转过 [delta] 度。
class SpinPlan {
  const SpinPlan({required this.from, required this.to, required this.delta});

  final double from;
  final double to;
  final double delta;
}

/// 从当前旋转角出发规划一次旋转：至少再转 [turns] 整圈，并精确停在目标扇区。
///
/// 动画只负责把 rotation 从 from 推到 to，落点由这里的数学保证。
SpinPlan planSpin(double currentRotation, int targetIndex, int n, int turns) {
  final from = normalizeAngle(currentRotation);
  final target = targetAngleForIndex(targetIndex, n);
  final delta = normalizeAngle(target - from) + 360 * max(1, turns);
  return SpinPlan(from: from, to: from + delta, delta: delta);
}

/// 两个旋转角之间跨过了多少条扇区分界线（用于触发 tick 音效）。
int boundariesCrossed(double from, double to, int n) {
  final step = sectorStep(n);
  return (to / step).floor() - (from / step).floor();
}

double easeOutQuart(double t) {
  final clamped = t < 0 ? 0.0 : (t > 1 ? 1.0 : t);
  return 1 - pow(1 - clamped, 4).toDouble();
}

double easeOutCubic(double t) {
  final clamped = t < 0 ? 0.0 : (t > 1 ? 1.0 : t);
  return 1 - pow(1 - clamped, 3).toDouble();
}
