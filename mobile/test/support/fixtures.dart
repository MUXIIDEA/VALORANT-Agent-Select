import 'package:valorant_agent_picker_mobile/models/agent.dart';
import 'package:valorant_agent_picker_mobile/models/pick_mode.dart';

/// 测试用特工清单：与真实 `agents.json` 结构一致，但资源路径指向不存在的文件，
/// 这样图片加载会走 `errorBuilder` / try-catch，测试不依赖真实素材。
AgentCatalog buildTestCatalog([int count = 30]) {
  final agents = List<Agent>.generate(count, (index) {
    final id = 'agent${index + 1}';
    final role = RoleId.values[index % RoleId.values.length];
    return Agent(
      id: id,
      nameZh: '特工${index + 1}',
      nameEn: 'AGENT${index + 1}',
      role: role,
      roleZh: role.fallbackLabel,
      roleEn: role.wire.toUpperCase(),
      avatar: 'assets/avatars/$id.png',
      splash: 'assets/splashes/$id.webp',
      accent: const <String>['#371c5c', '#0f1923'],
      releaseDate: '1970-01-01',
      tags: index == 0 ? const <String>['new'] : const <String>[],
      description: '',
    );
  });
  return AgentCatalog(version: 'test', agents: agents);
}
