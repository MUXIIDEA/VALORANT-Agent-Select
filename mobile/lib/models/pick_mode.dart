/// 五种选人模式。枚举名与桌面版 `PickMode` 的字符串值保持一致，
/// 这样两端持久化的 JSON（`vap.session.v1`）可以互相参考。
enum PickMode {
  spin('spin', '旋转选人'),
  triple('triple', '三连锁定'),
  dice('dice', '摇骰选人'),
  flip('flip', '翻卡选人'),
  radar('radar', '雷达锁定');

  const PickMode(this.wire, this.label);

  /// 持久化与跨端通信使用的字符串值。
  final String wire;

  /// 界面展示名称。
  final String label;

  static PickMode fromWire(Object? raw) {
    for (final mode in PickMode.values) {
      if (mode.wire == raw) return mode;
    }
    return PickMode.spin;
  }
}

/// 特工定位。
enum RoleId {
  duelist('duelist', '决斗'),
  initiator('initiator', '先锋'),
  controller('controller', '控场'),
  sentinel('sentinel', '哨卫');

  const RoleId(this.wire, this.fallbackLabel);

  final String wire;
  final String fallbackLabel;

  static RoleId fromWire(Object? raw) {
    for (final role in RoleId.values) {
      if (role.wire == raw) return role;
    }
    return RoleId.duelist;
  }
}
