import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/app_providers.dart';
import '../../providers/session_provider.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/agent_avatar.dart';
import 'sheet_scaffold.dart';

/// 选人记录：局数、特工、模式、时间；支持清空（需确认）。
class HistorySheet extends ConsumerWidget {
  const HistorySheet({super.key});

  static String _formatTime(int timestamp) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestamp);
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${pad(d.month)}-${pad(d.day)} ${pad(d.hour)}:${pad(d.minute)}';
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VapColors.bg2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(VapSizes.radius),
          side: const BorderSide(color: VapColors.line2),
        ),
        title: const Text(
          '清空选人记录？',
          style: TextStyle(
            color: VapColors.text,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: const Text(
          '记录清空后无法恢复；本轮已用特工与剩余数量不受影响。',
          style: TextStyle(color: VapColors.text2, fontSize: 14, height: 1.6),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消', style: TextStyle(color: VapColors.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('清空', style: TextStyle(color: VapColors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    ref.read(sessionProvider.notifier).clearHistory();
    ref
        .read(toastProvider.notifier)
        .show('选人记录已清空', kind: ToastKind.good);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(agentsProvider);
    final records = session.history.reversed.toList(growable: false);

    return SheetScaffold(
      icon: 'history',
      title: '选人记录',
      subtitle: '共 ${records.length} 局 · 重置本轮不会清空记录',
      footer: Row(
        children: <Widget>[
          SheetButton(
            label: '清空记录',
            icon: 'trash',
            danger: true,
            enabled: records.isNotEmpty,
            onTap: () => _confirmClear(context, ref),
          ),
          const Spacer(),
          SheetButton(
            label: '关闭',
            onTap: () => ref.read(sheetProvider.notifier).close(),
          ),
        ],
      ),
      child: records.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  '还没有选人记录，点底部按钮开始第一局。',
                  style: TextStyle(color: VapColors.text2, fontSize: 13, letterSpacing: 1),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: records.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: VapColors.line),
              itemBuilder: (context, index) {
                final record = records[index];
                final agent = catalog.byId[record.agentId];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 64,
                        child: Text(
                          '第 ${(records.length - index).toString().padLeft(2, '0')} 局',
                          style: const TextStyle(
                            color: VapColors.text2,
                            fontSize: 13,
                            fontFamily: VapFonts.num,
                          ),
                        ),
                      ),
                      if (agent != null) ...<Widget>[
                        AgentAvatar(agent: agent, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  agent.nameZh,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: VapColors.text,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                agent.nameEn,
                                style: const TextStyle(
                                  color: VapColors.text3,
                                  fontSize: 12,
                                  fontFamily: VapFonts.num,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else
                        Expanded(
                          child: Text(
                            record.agentId,
                            style: const TextStyle(color: VapColors.text3, fontSize: 13),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(
                          border: Border.all(color: VapColors.line2),
                          borderRadius: BorderRadius.circular(VapSizes.radius),
                        ),
                        child: Text(
                          record.mode.label,
                          style: const TextStyle(
                            color: VapColors.text2,
                            fontSize: 12,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 78,
                        child: Text(
                          _formatTime(record.timestamp),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: VapColors.text2,
                            fontSize: 12,
                            fontFamily: VapFonts.num,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
