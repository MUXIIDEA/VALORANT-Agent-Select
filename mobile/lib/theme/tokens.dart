import 'package:material_ui/material_ui.dart';

/// 配色与排版常量。
///
/// 取值与桌面版 `src/renderer/src/styles/theme.css` 一一对应（深蓝黑底 + 青绿霓虹 + VALORANT 红）。
class VapColors {
  const VapColors._();

  // 背景层次
  static const Color bg0 = Color(0xFF070D15);
  static const Color bg1 = Color(0xFF0B1420);
  static const Color bg2 = Color(0xFF0F1B29);
  static const Color bg3 = Color(0xFF16263A);

  // 分隔线 / 描边
  static const Color line = Color(0x14FFFFFF); // rgba(255,255,255,0.08)
  static const Color line2 = Color(0x29FFFFFF); // rgba(255,255,255,0.16)

  // 强调色
  static const Color teal = Color(0xFF22E3CD);
  static const Color teal2 = Color(0xFF12B3A2);
  static const Color tealSoft = Color(0x2422E3CD); // rgba(34,227,205,0.14)
  static const Color red = Color(0xFFFF4655);
  static const Color red2 = Color(0xFFE03242);

  // 文字三级
  static const Color text = Color(0xFFEAF1F8);
  static const Color text2 = Color(0xFF9DB0C4);
  static const Color text3 = Color(0xFF62758A);

  // 辅助
  static const Color good = Color(0xFF7BD88F);
  static const Color star = Color(0xFFFFD166);
  static const Color hubFill = Color(0xFF0A111A);

  /// 转盘扇区配色：按参考图的多色交替（青 / 紫 / 橙 / 蓝 / 品红 / 绿 / 棕）。
  static const List<Color> sector = <Color>[
    Color(0xFF1D6E6A),
    Color(0xFF5A3A84),
    Color(0xFF9C562A),
    Color(0xFF26568E),
    Color(0xFF8C2F5C),
    Color(0xFF2D774A),
    Color(0xFF8A4A28),
    Color(0xFF3B4D98),
    Color(0xFF682F78),
    Color(0xFF1B687B),
  ];

  /// 解析 `agents.json` 里的 `#rrggbb`，失败时返回深色兜底。
  static Color parseHex(String hex, {Color fallback = bg2}) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length != 6) return fallback;
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return fallback;
    return Color(0xFF000000 | value);
  }
}

/// 字体与字号。
class VapFonts {
  const VapFonts._();

  /// 数字字体（已打包，SIL OFL 1.1）。中文使用系统字体，不打包。
  static const String num = 'Rajdhani';

  /// 转盘扇区名字最小字号（sp）。低于该值时隐藏名字，只显示头像。
  static const double minWheelName = 10;
}

/// 常用间距与尺寸。
class VapSizes {
  const VapSizes._();

  static const double tabBarHeight = 48;
  static const double primaryButtonHeight = 56;
  static const double secondaryButtonHeight = 44;
  static const double gap = 12;
  static const double radius = 4;
}
