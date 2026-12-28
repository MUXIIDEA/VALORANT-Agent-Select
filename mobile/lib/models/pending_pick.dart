import 'pick_mode.dart';

/// 一次抽人的计划：先定结果，再演动画。
class PickPlan {
  const PickPlan({required this.targetId, required this.candidates});

  final String targetId;

  /// 三连锁定专用：依次闪现的候选（最后一个即 targetId）；其他模式只有 1 个。
  final List<String> candidates;
}

/// 触发来源。
enum PickSource {
  /// 点击底部主按钮 / 舞台
  button,

  /// 翻卡模式点选具体卡位
  card,

  /// 摇一摇
  shake,
}

/// 正在进行中的一次抽人（动画期间持有）。
class PendingPick {
  const PendingPick({
    required this.seq,
    required this.mode,
    required this.targetId,
    required this.candidates,
    required this.source,
  });

  /// 递增序号，用于区分多次抽人。
  final int seq;
  final PickMode mode;
  final String targetId;
  final List<String> candidates;
  final PickSource source;
}
