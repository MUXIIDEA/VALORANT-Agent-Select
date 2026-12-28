import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';

class _IconDef {
  const _IconDef(this.paths, {this.fill = false});

  final List<String> paths;
  final bool fill;
}

/// 图标：SVG 路径与桌面版 `src/renderer/src/components/Icon.vue` 完全一致
/// （24×24 viewBox、描边 1.8、圆角端点），保证两端视觉统一。
class VapIcon extends StatelessWidget {
  const VapIcon(this.name, {super.key, this.size = 18, this.color});

  final String name;
  final double size;
  final Color? color;

  static const Map<String, _IconDef> _icons = <String, _IconDef>{
    'spin': _IconDef(<String>['M20 12a8 8 0 1 1-2.34-5.66', 'M20 4v4h-4']),
    'reset': _IconDef(<String>['M4 12a8 8 0 1 0 2.34-5.66', 'M4 4v4h4']),
    'triple': _IconDef(<String>['M4.5 6h4v12h-4z', 'M10 6h4v12h-4z', 'M15.5 6h4v12h-4z']),
    'dice': _IconDef(<String>[
      'M4.5 4.5h15v15h-15z',
      'M9 9h.01',
      'M15 9h.01',
      'M12 12h.01',
      'M9 15h.01',
      'M15 15h.01',
    ]),
    'cards': _IconDef(<String>['M8 4h11v14H8z', 'M5 7v13h11']),
    'radar': _IconDef(<String>[
      'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
      'M12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10z',
      'M12 12l5.5-5.5',
      'M12 12h.01',
    ]),
    'pin': _IconDef(<String>['M9 3h6v5l3 4v2H6v-2l3-4z', 'M12 14v7']),
    'grid': _IconDef(<String>[
      'M4 4h7v7H4z',
      'M13 4h7v7h-7z',
      'M4 13h7v7H4z',
      'M13 13h7v7h-7z',
    ]),
    'speaker': _IconDef(<String>[
      'M4 9v6h4l5 4V5L8 9z',
      'M16.5 9a4 4 0 0 1 0 6',
      'M19 6.5a7.5 7.5 0 0 1 0 11',
    ]),
    'speakerMute': _IconDef(<String>['M4 9v6h4l5 4V5L8 9z', 'M16 9.5l5 5', 'M21 9.5l-5 5']),
    'expand': _IconDef(<String>['M4 9V4h5', 'M20 9V4h-5', 'M4 15v5h5', 'M20 15v5h-5']),
    'help': _IconDef(<String>[
      'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
      'M9.6 9.4a2.5 2.5 0 1 1 3.6 2.3c-.8.5-1.2 1-1.2 1.9',
      'M12 17h.01',
    ]),
    'settings': _IconDef(<String>[
      'M4 7h9',
      'M17 7h3',
      'M4 17h3',
      'M11 17h9',
      'M15 5v4',
      'M9 15v4',
    ]),
    'shuffle': _IconDef(<String>[
      'M3 7h3.5l10 10H21',
      'M3 17h3.5l2.6-2.6',
      'M15.5 7H21',
      'M18.5 4.5L21 7l-2.5 2.5',
      'M18.5 14.5L21 17l-2.5 2.5',
    ]),
    'history': _IconDef(<String>[
      'M4 12a8 8 0 1 0 2.4-5.7',
      'M4 4v4h4',
      'M12 8v4.5l3 1.8',
    ]),
    'check': _IconDef(<String>['M5 12.5l4.5 4.5L19 7.5']),
    'close': _IconDef(<String>['M6 6l12 12', 'M18 6L6 18']),
    'star': _IconDef(<String>[
      'M12 3.5l2.7 5.6 6.1.8-4.5 4.2 1.1 6-5.4-3-5.4 3 1.1-6L3.2 9.9l6.1-.8z',
    ]),
    'lock': _IconDef(<String>['M6 11h12v9H6z', 'M9 11V8a3 3 0 0 1 6 0v3']),
    'trash': _IconDef(<String>['M5 7h14', 'M9 7V5h6v2', 'M7 7l1 13h8l1-13']),
    'duelist': _IconDef(<String>['M5 5l14 14', 'M19 5L5 19', 'M5 5h4', 'M19 5h-4']),
    'initiator': _IconDef(<String>['M4 12h13', 'M13 6l6 6-6 6']),
    'controller': _IconDef(<String>[
      'M7 18a4 4 0 0 1 .6-7.96A5.2 5.2 0 0 1 17.4 11 3.5 3.5 0 0 1 17 18z',
    ]),
    'sentinel': _IconDef(<String>['M12 3l7 3v6c0 4-3 7-7 9-4-2-7-5-7-9V6z']),
    'vmark': _IconDef(<String>['M2.5 5h6.2l3.3 8.6 3.3-8.6h6.2L13.8 19h-3.6z'], fill: true),
  };

  @override
  Widget build(BuildContext context) {
    final def = _icons[name] ?? _icons['help']!;
    final color = this.color ?? VapColors.text;
    final paths = def.paths.map((d) => '<path d="$d"/>').join();
    final svg =
        '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" '
        'fill="${def.fill ? 'currentColor' : 'none'}" stroke="currentColor" '
        'stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'
        '$paths</svg>';
    return SvgPicture.string(
      svg,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
