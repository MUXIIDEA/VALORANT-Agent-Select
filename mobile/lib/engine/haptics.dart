import 'package:flutter/services.dart';

/// 触觉反馈（手机端新增）。
///
/// 桌面版没有对应能力；手机上用轻震替代部分音效的「手感」。
/// 所有调用都做了异常兜底，测试环境无插件时静默降级。
class Haptics {
  const Haptics._();

  /// 是否启用（由设置控制）。
  static bool enabled = true;

  /// 轻震：转盘跨扇区、按钮点击。
  static void light() {
    if (!enabled) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {
      // 忽略
    }
  }

  /// 中震：锁定、结果揭晓。
  static void medium() {
    if (!enabled) return;
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {
      // 忽略
    }
  }

  /// 重震：不可操作提示。
  static void error() {
    if (!enabled) return;
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {
      // 忽略
    }
  }
}
