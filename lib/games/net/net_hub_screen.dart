import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'net_engine.dart';
import 'net_screen.dart';

class NetHubScreen extends StatefulWidget {
  const NetHubScreen({super.key});

  @override
  State<NetHubScreen> createState() => _NetHubScreenState();
}

class _NetHubScreenState extends State<NetHubScreen> {
  NetVariant _variant = NetVariant.classic;

  Future<void> _openPlay(NetConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => NetScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuideSheet() {
    HapticService.selection();
    showGameGuideSheet(
      context,
      code: 'NET',
      title: '旋转接线',
      subtitle: '接通全盘电源的规则、技巧与灵感点说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '轻点方格顺时针旋转 90°，将所有终端方块无环路地连通至正中央的电源节点；所有格子通电且无闭合回路即通关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '长按锁定与环面穿边',
          body: '确认某格管道方向无误后，长按 0.26 秒可将其锁定（底色变暗），防止后续操作误转。「环面穿边」变体下，管道可穿过上下左右边界从对面连出。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '常用推理技巧',
          body: '先从边界入手：靠边的直通管与三通管、角落里的弯管方向唯一；相邻两个单口终端不能直接互连；中后期注意避免形成局部闭合环路或孤立子网。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '逻辑提示与灵感点规则',
          body: '局内右上角点击灯泡可获取一步纯逻辑推理提示（消耗 1 ◆），高亮目标格并附中文推理理由，支持一键旋转到位；若你已锁定错误朝向的格子或当前通电网络存在环路，系统将免费纠错提醒。',
        ),
      ],
      algorithmSubtitle: '无四通随机生成树 + 三层级人类逻辑求解器与难度评分',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '无四通随机生成树出题',
          body: '从中心电源出发构建限制最大度数为 3 的随机生成树，保证 100% 全连通且无环，随后对每格随机顺时针旋转 0–3 次生成题目。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '三层级逻辑求解器与难度评分',
          body: '内置模拟人类思维的分层求解器：1 级执行边界排除、靠边直通/三通/弯管必选与终端互连排除；2 级依据已确定边进行局部朝向传播；3 级结合并查集防局部闭合环路与全局连通性防孤岛约束。求解器按各层级步数加权输出标准化难度分与等级。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '单步逻辑提示与冲突检测',
          body: '请求提示时先检测已锁定格是否违背边界/接口/唯一解约束，以及当前通电网络是否出现回路（命中则免费提醒）；否则以玩家已正确锁定的格子为起点，优先返回最低推理层级且尚未转到位的目标格与推理说明。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = NetConfig.presetsFor(_variant);

    var totalWins = 0;
    var bestStreak = 0;
    for (final p in presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('旋转接线'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: _openGuideSheet,
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: cs.outlineVariant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              const NetEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '旋转接线',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _variant.description,
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final v in NetVariant.values) ...[
                Expanded(
                  child: Material(
                    color: _variant == v
                        ? cs.primary.withValues(alpha: 0.12)
                        : cs.surfaceContainerLowest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                      side: BorderSide(
                        color: _variant == v ? cs.primary : cs.outlineVariant,
                        width: _variant == v ? 1.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () {
                        HapticService.selection();
                        setState(() => _variant = v);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Center(
                          child: Text(
                            v.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  _variant == v ? cs.primary : cs.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (v != NetVariant.values.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(4),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: '总通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(child: _Metric(label: '最长连胜', value: '$bestStreak')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              children: [
                for (var i = 0; i < presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  InkWell(
                    onTap: () => _openPlay(presets[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Text(
                                  presets[i].label,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  presets[i].sizeText,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (StorageService.instance
                                  .getRecord(presets[i].recordKey)
                                  .bestSeconds !=
                              null) ...[
                            Text(
                              formatDuration(
                                StorageService.instance
                                    .getRecord(presets[i].recordKey)
                                    .bestSeconds!,
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: cs.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Icon(Icons.arrow_forward_rounded,
                              size: 16, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: accent ? cs.primary : cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
