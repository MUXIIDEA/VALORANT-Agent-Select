import 'pick_mode.dart';

/// 一位特工。字段与桌面版 `agents.json` 一一对应。
class Agent {
  const Agent({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.role,
    required this.roleZh,
    required this.roleEn,
    required this.avatar,
    required this.splash,
    required this.accent,
    required this.releaseDate,
    required this.tags,
    required this.description,
  });

  final String id;
  final String nameZh;
  final String nameEn;
  final RoleId role;
  final String roleZh;
  final String roleEn;

  /// 头像资源路径（如 `assets/avatars/gekko.png`）。
  final String avatar;

  /// 立绘资源路径（如 `assets/splashes/gekko.webp`）。
  final String splash;

  /// 主题色，2 个十六进制颜色字符串（如 `#371c5c`）。
  final List<String> accent;

  final String releaseDate;
  final List<String> tags;
  final String description;

  bool get isNew => tags.contains('new');

  factory Agent.fromJson(Map<String, dynamic> json) {
    final accentRaw = json['accent'];
    return Agent(
      id: json['id'] as String? ?? '',
      nameZh: json['nameZh'] as String? ?? '',
      nameEn: json['nameEn'] as String? ?? '',
      role: RoleId.fromWire(json['role']),
      roleZh: json['roleZh'] as String? ?? '',
      roleEn: json['roleEn'] as String? ?? '',
      avatar: json['avatar'] as String? ?? '',
      splash: json['splash'] as String? ?? '',
      accent: accentRaw is List
          ? accentRaw.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      releaseDate: json['releaseDate'] as String? ?? '',
      tags: (json['tags'] is List)
          ? (json['tags'] as List).map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      description: json['description'] as String? ?? '',
    );
  }

  @override
  String toString() => 'Agent($id, $nameZh)';
}

/// 特工清单（含数据版本号）。
class AgentCatalog {
  const AgentCatalog({required this.version, required this.agents});

  final String version;
  final List<Agent> agents;

  List<String> get order => agents.map((a) => a.id).toList(growable: false);

  Map<String, Agent> get byId => {for (final a in agents) a.id: a};

  factory AgentCatalog.fromJson(Map<String, dynamic> json) {
    final raw = json['agents'];
    final list = raw is List
        ? raw
            .whereType<Map<String, dynamic>>()
            .map(Agent.fromJson)
            .where((a) => a.id.isNotEmpty)
            .toList(growable: false)
        : const <Agent>[];
    return AgentCatalog(version: json['version']?.toString() ?? '', agents: list);
  }
}
