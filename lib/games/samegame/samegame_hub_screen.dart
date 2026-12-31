import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'samegame_engine.dart';
import 'samegame_screen.dart';

class SameGameHubScreen extends StatefulWidget {
  const SameGameHubScreen({super.key});

  @override
  State<SameGameHubScreen> createState() => _SameGameHubScreenState();
}

class _SameGameHubScreenState extends State<SameGameHubScreen> {
  Future<void> _openPlay(SameGameConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SameGameScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'SAMEGAME',
      title: '同色消除',
      subtitle: '经典清盘规则、计分方式与高分策略',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '点选预览 · 再点消除',
          body: '轻点任意 2 个及以上相连的同色方块会高亮预览整个连通块及可得分数，再次轻点即可消除；上方方块受重力下落，整列清空后右侧列自动向左靠拢。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '平方级得分与清盘奖励',
          body: '单次消除 k 格得分为 (k−1)² × 5：消 2 格得 5 分，消 10 格得 405 分。清空全盘无任何残留方块时，额外获得 +500 清盘奖励！',
        ),
        GuideSection(
          indexLabel: '03',
          title: '攒块与收尾策略',
          body: '优先消掉阻碍大块合并的零散杂色，把主力颜色在底部或同侧汇成超大连通块再一口气引爆；收尾时注意避免留下无法配对的孤立单格，常规撤销永久免费。',
        ),
      ],
      algorithmSubtitle: '四邻域 Flood-Fill + 列重力压缩与空列左移',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '四邻域连通块搜索',
          body: '点击方块时通过非递归显式栈 DFS/BFS 遍历上下左右四邻域，线性时间找出完整同色连通块并实时计算预览分值 (k−1)² × 5。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '双指针重力下沉与空列左移',
          body: '确认消除后先逐列使用读写双指针将非空方块下沉到底部，再按列扫描将非空列整体向左压缩，最后检测残余格数是否为 0 或是否仍存在相邻同色对以判定终局。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = SameGameConfig.presetsFor();

    var highScore = 0;
    var maxBlast = 0;
    var totalBlasted = 0;
    for (final p in presets) {
      final r = StorageService.instance.getArcadeRecord(p.recordKey);
      if (r.highScore > highScore) highScore = r.highScore;
      if (r.bestCombo > maxBlast) maxBlast = r.bestCombo;
      totalBlasted += r.totalBricksDestroyed;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('同色消除'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: () {
              HapticService.selection();
              _openGuideSheet();
            },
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
              const SameGameEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '同色消除',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      SameGameVariant.classic.description,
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
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: '最高分',
                      value: '$highScore',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(child: _Metric(label: '最大单消', value: '$maxBlast 格')),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(label: '累计消除', value: '$totalBlasted'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  presets[i].label,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  presets[i].subtitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (StorageService.instance
                                  .getArcadeRecord(presets[i].recordKey)
                                  .highScore >
                              0) ...[
                            Text(
                              '${StorageService.instance.getArcadeRecord(presets[i].recordKey).highScore}',
                              style: TextStyle(
                                fontSize: 12.5,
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
