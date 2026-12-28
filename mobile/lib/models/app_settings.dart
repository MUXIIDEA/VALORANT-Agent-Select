/// 动效强度。减弱模式下所有动画时长减半（与桌面版 `animScale` 一致）。
enum AnimLevel {
  full('full', '标准'),
  reduced('reduced', '减弱');

  const AnimLevel(this.wire, this.label);

  final String wire;
  final String label;

  static AnimLevel fromWire(Object? raw) {
    for (final level in AnimLevel.values) {
      if (level.wire == raw) return level;
    }
    return AnimLevel.full;
  }
}

/// 应用设置。
///
/// 持久化 key 与桌面版相同（`vap.settings.v1`），公共字段（muted / volume / animLevel）
/// 语义一致；桌面端专有字段（alwaysOnTop / globalHotkey）读入时忽略。
class AppSettings {
  const AppSettings({
    this.muted = false,
    this.volume = 0.7,
    this.animLevel = AnimLevel.full,
    this.haptics = true,
    this.shakeToPick = false,
    this.keepScreenOn = true,
  });

  final bool muted;
  final double volume;
  final AnimLevel animLevel;

  /// 触觉反馈（手机端新增）。
  final bool haptics;

  /// 摇一摇抽人（手机端新增，默认关闭防误触）。
  final bool shakeToPick;

  /// 屏幕常亮（手机端新增）。
  final bool keepScreenOn;

  /// 动效时长倍率。
  double get animScale => animLevel == AnimLevel.reduced ? 0.5 : 1.0;

  AppSettings copyWith({
    bool? muted,
    double? volume,
    AnimLevel? animLevel,
    bool? haptics,
    bool? shakeToPick,
    bool? keepScreenOn,
  }) {
    return AppSettings(
      muted: muted ?? this.muted,
      volume: volume ?? this.volume,
      animLevel: animLevel ?? this.animLevel,
      haptics: haptics ?? this.haptics,
      shakeToPick: shakeToPick ?? this.shakeToPick,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'muted': muted,
        'volume': volume,
        'animLevel': animLevel.wire,
        'haptics': haptics,
        'shakeToPick': shakeToPick,
        'keepScreenOn': keepScreenOn,
      };

  /// 容错读取：任何字段缺失或类型不符都回落到默认值。
  factory AppSettings.fromJson(Object? raw) {
    if (raw is! Map) return const AppSettings();
    final json = Map<String, dynamic>.from(raw);
    final volumeRaw = json['volume'];
    return AppSettings(
      muted: json['muted'] == true,
      volume: volumeRaw is num ? volumeRaw.toDouble().clamp(0.0, 1.0) : 0.7,
      animLevel: AnimLevel.fromWire(json['animLevel']),
      haptics: json['haptics'] is bool ? json['haptics'] as bool : true,
      shakeToPick: json['shakeToPick'] == true,
      keepScreenOn: json['keepScreenOn'] is bool ? json['keepScreenOn'] as bool : true,
    );
  }
}
