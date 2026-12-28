import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/pick_mode.dart';
import '../../providers/ui_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/vap_icon.dart';
import 'sheet_scaffold.dart';

/// 使用说明：触屏操作 / 五种模式 / 轮次规则 / 与桌面版差异 / 声明。
///
/// 文案相对桌面版 `HelpModal.vue` 的改动：
/// - 去掉键盘快捷键（SPACE / 1~5 等）与窗口置顶、全局热键说明；
/// - 补充触屏操作与「重置本轮需二次确认」；
/// - 补充手机平台限制（无法悬浮在游戏画面之上）。
class HelpSheet extends ConsumerWidget {
  const HelpSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SheetScaffold(
      icon: 'help',
      title: '使用说明',
      subtitle: '触屏操作与轮次规则',
      footer: Row(
        children: <Widget>[
          SheetButton(
            label: '返回设置',
            onTap: () => ref.read(sheetProvider.notifier).open(SheetKind.settings),
          ),
          const Spacer(),
          SheetButton(
            label: '关闭',
            onTap: () => ref.read(sheetProvider.notifier).close(),
          ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: <Widget>[
          const _Section(
            icon: 'shuffle',
            title: '怎么开始',
            lines: <String>[
              '点击底部红色按钮「下一局选人」，或直接点击转盘中央的 V 标。',
              '动画结束后，结果区会显示本局特工的大立绘、中英文名与定位。',
              '顶部模式栏可左右滑动切换模式；动画进行中不能切换。',
              '右上角三个按钮依次是：英雄池、音效开关、设置。',
            ],
          ),
          const _Section(
            icon: 'grid',
            title: '英雄池',
            lines: <String>[
              '点击卡片启用 / 禁用特工；被禁用的特工不进入本轮池，也不计入「剩余英雄」的分母。',
              '卡片右上角星标是「常选」，只用于筛选和快捷勾选，与是否启用无关。',
              '可按定位筛选，或一键「全选 / 清空 / 只选新特工 / 只选常选」。',
            ],
          ),
          const _Section(
            icon: 'reset',
            title: '轮次规则',
            lines: <String>[
              '同一轮内已经抽中的特工不会重复出现，直到本轮抽完。',
              '「剩余英雄」= 本轮启用数 − 本轮已抽中数。',
              '「重置本轮」会清空已抽中并重新洗牌，但保留选人记录；为防误触需要二次确认。',
              '五种模式共用同一份轮次池：换模式不会重置进度，抽中记录只算一次。',
              '「选人记录」按时间倒序列出每一局，可单独清空（同样需要确认）。',
            ],
          ),
          _Section(
            icon: 'spin',
            title: '五种模式',
            lines: <Widget>[
              _ModeLine(
                mode: PickMode.spin,
                description: '转盘旋转后停在指针处的特工即为本局结果。',
                ready: true,
              ),
              _ModeLine(
                mode: PickMode.triple,
                description: '三个卡位依次闪现候选，前两位淘汰，最后一位锁定本局特工。',
                ready: true,
              ),
              _ModeLine(
                mode: PickMode.dice,
                description: '骰子六个面都是可用特工的头像，多轴翻滚后正面停在哪位就是哪位。',
                ready: true,
              ),
              _ModeLine(
                mode: PickMode.flip,
                description: '洗好的卡阵背面朝上，点选一张翻开即为本局结果。',
                ready: true,
              ),
              _ModeLine(
                mode: PickMode.radar,
                description: '雷达扫描一圈后锁定目标特工。',
                ready: true,
              ),
            ],
          ),
          const _Section(
            icon: 'settings',
            title: '与桌面版的差异',
            lines: <String>[
              '手机端没有窗口置顶与全局热键，触发方式统一为点击。',
              '手机系统不允许 App 悬浮在游戏画面之上，请把手机放在副屏或支架上使用。',
              '新增触觉反馈与屏幕常亮开关；动效可切换为「减弱」（时长减半）。',
            ],
          ),
          const _Section(
            icon: 'help',
            title: '声明',
            lines: <String>[
              '本程序为独立 App，不读取游戏进程、内存与文件，不执行任何自动锁英雄操作。',
              '不申请任何运行时权限，全部数据与配置保存在本机，断网可用。',
              '特工头像与立绘来自 Riot Games 官方公开素材接口，仅供个人自用；'
                  '公开分发或商业使用请自行取得授权。',
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.lines,
  });

  final String icon;
  final String title;
  final List<Object> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              VapIcon(icon, size: 16, color: VapColors.teal),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: VapColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: line is Widget
                  ? line
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 4,
                          height: 4,
                          margin: const EdgeInsets.only(top: 8, right: 8),
                          color: VapColors.teal,
                        ),
                        Expanded(
                          child: Text(
                            line as String,
                            style: const TextStyle(
                              color: VapColors.text2,
                              fontSize: 13,
                              height: 1.7,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

/// 一行模式说明；[ready] 为 false 时标注「即将支持」。
class _ModeLine extends StatelessWidget {
  const _ModeLine({
    required this.mode,
    required this.description,
    this.ready = false,
  });

  final PickMode mode;
  final String description;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 4,
          height: 4,
          margin: const EdgeInsets.only(top: 8, right: 8),
          color: VapColors.teal,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    mode.label,
                    style: const TextStyle(
                      color: VapColors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: ready ? VapColors.teal : VapColors.line2,
                      ),
                    ),
                    child: Text(
                      ready ? '已支持' : '即将支持',
                      style: TextStyle(
                        color: ready ? VapColors.teal : VapColors.text3,
                        fontSize: 11,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: VapColors.text2,
                  fontSize: 13,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
