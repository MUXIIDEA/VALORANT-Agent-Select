import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../engine/audio.dart';
import '../../engine/haptics.dart';
import '../../engine/session.dart' as engine;
import '../../models/agent.dart';
import '../../models/session_state.dart';
import '../../providers/app_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/agent_avatar.dart';
import '../widgets/vap_icon.dart';
import 'sheet_scaffold.dart';

/// 英雄池：启用 / 禁用特工、按定位筛选、常选星标。
///
/// 规则与桌面版一致：被禁用的特工不进入本轮池，也不计入「剩余英雄」分母。
class PoolSheet extends ConsumerStatefulWidget {
  const PoolSheet({super.key});

  @override
  ConsumerState<PoolSheet> createState() => _PoolSheetState();
}

class _PoolSheetState extends ConsumerState<PoolSheet> {
  static const List<(String, String)> _filters = <(String, String)>[
    ('all', '全部'),
    ('duelist', '决斗'),
    ('initiator', '先锋'),
    ('controller', '控场'),
    ('sentinel', '哨卫'),
    ('new', '新特工'),
    ('fav', '常选'),
  ];

  String _filter = 'all';

  List<Agent> _filtered(AgentCatalog catalog, SessionState session) {
    switch (_filter) {
      case 'all':
        return catalog.agents;
      case 'new':
        return catalog.agents.where((a) => a.isNew).toList(growable: false);
      case 'fav':
        return catalog.agents
            .where((a) => session.favorites.contains(a.id))
            .toList(growable: false);
      default:
        return catalog.agents
            .where((a) => a.role.wire == _filter)
            .toList(growable: false);
    }
  }

  void _setEnabled(List<String> ids) {
    ref.read(sessionProvider.notifier).setEnabled(ids);
    sfx.click();
    Haptics.light();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(agentsProvider);
    final list = _filtered(catalog, session);
    final enabledSet = session.enabledIds.toSet();
    final usedSet = session.usedIds.toSet();
    final newCount = catalog.agents.where((a) => a.isNew).length;
    final columns = (MediaQuery.sizeOf(context).width / 108).floor().clamp(3, 6);

    return SheetScaffold(
      icon: 'grid',
      title: '英雄池',
      subtitle:
          '已启用 ${session.enabledIds.length} / ${catalog.agents.length} · 本轮剩余 ${engine.remainingCount(session)}',
      footer: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              '本轮可用 ${engine.remainingCount(session)} 位 · 已抽中 ${session.usedIds.length} 位',
              style: const TextStyle(color: VapColors.text3, fontSize: 12, letterSpacing: 1),
            ),
          ),
          SheetButton(
            label: '完成',
            onTap: () => ref.read(sheetProvider.notifier).close(),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final (id, label) = _filters[index];
                final on = _filter == id;
                return GestureDetector(
                  onTap: () => setState(() => _filter = id),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? VapColors.teal : null,
                      border: Border.all(color: on ? VapColors.teal : VapColors.line2),
                      borderRadius: BorderRadius.circular(VapSizes.radius),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: on ? const Color(0xFF06121A) : VapColors.text2,
                        fontSize: 13,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                SheetButton(
                  label: '全选 ${catalog.agents.length}',
                  onTap: () => _setEnabled(catalog.order),
                ),
                SheetButton(label: '清空', onTap: () => _setEnabled(const <String>[])),
                SheetButton(
                  label: '只选新特工（$newCount）',
                  onTap: () => _setEnabled(
                    catalog.agents.where((a) => a.isNew).map((a) => a.id).toList(),
                  ),
                ),
                SheetButton(
                  label: '只选常选',
                  onTap: () => _setEnabled(List<String>.of(session.favorites)),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              '点击卡片启用 / 禁用；被禁用的特工不进入本轮池，也不计入「剩余英雄」分母。'
              '点击右上角星标可加入「常选」。',
              style: TextStyle(color: VapColors.text3, fontSize: 12, height: 1.5),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Text(
                      '该分组下没有特工。',
                      style: TextStyle(color: VapColors.text2, fontSize: 13),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final agent = list[index];
                      return _AgentTile(
                        agent: agent,
                        enabled: enabledSet.contains(agent.id),
                        used: usedSet.contains(agent.id),
                        favorite: session.favorites.contains(agent.id),
                        onToggle: () {
                          ref.read(sessionProvider.notifier).toggleAgent(agent.id);
                          sfx.click();
                          Haptics.light();
                        },
                        onFavorite: () {
                          ref.read(sessionProvider.notifier).toggleFavorite(agent.id);
                          Haptics.light();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AgentTile extends StatelessWidget {
  const _AgentTile({
    required this.agent,
    required this.enabled,
    required this.used,
    required this.favorite,
    required this.onToggle,
    required this.onFavorite,
  });

  final Agent agent;
  final bool enabled;
  final bool used;
  final bool favorite;
  final VoidCallback onToggle;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final borderColor = !enabled
        ? VapColors.line
        : used
            ? VapColors.red.withValues(alpha: 0.55)
            : VapColors.teal.withValues(alpha: 0.45);

    return GestureDetector(
      onTap: onToggle,
      child: Opacity(
        opacity: enabled ? 1 : 0.48,
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xEB121E2E), Color(0xF00A111B)],
            ),
            border: Border.all(color: borderColor),
            borderRadius: BorderRadius.circular(VapSizes.radius),
          ),
          child: Stack(
            children: <Widget>[
              Positioned(
                top: 5,
                right: 5,
                child: GestureDetector(
                  onTap: onFavorite,
                  child: VapIcon(
                    'star',
                    size: 18,
                    color: favorite
                        ? VapColors.star
                        : Colors.white.withValues(alpha: 0.25),
                  ),
                ),
              ),
              if (agent.isNew)
                Positioned(
                  top: 6,
                  left: 28,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    color: VapColors.red,
                    child: const Text(
                      '新',
                      style: TextStyle(color: Colors.white, fontSize: 10, height: 1.6),
                    ),
                  ),
                ),
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: enabled ? VapColors.teal : null,
                    border: Border.all(color: VapColors.teal.withValues(alpha: 0.6)),
                  ),
                  child: enabled
                      ? const Center(
                          child: VapIcon('check', size: 13, color: Color(0xFF06121A)),
                        )
                      : null,
                ),
              ),
              if (used)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    color: VapColors.red.withValues(alpha: 0.85),
                    child: const Text(
                      '本轮已抽中',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 10, letterSpacing: 1),
                    ),
                  ),
                ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AgentAvatar(agent: agent, size: 56),
                    const SizedBox(height: 4),
                    Text(
                      agent.nameZh,
                      style: const TextStyle(
                        color: VapColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        VapIcon(agent.role.wire, size: 12, color: VapColors.text2),
                        const SizedBox(width: 4),
                        Text(
                          agent.roleZh,
                          style: const TextStyle(
                            color: VapColors.text2,
                            fontSize: 11,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
