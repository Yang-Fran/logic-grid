import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'polyomino_engine.dart';
import 'polyomino_screen.dart';

class PolyominoHubScreen extends StatefulWidget {
  const PolyominoHubScreen({super.key});

  @override
  State<PolyominoHubScreen> createState() => _PolyominoHubScreenState();
}

class _PolyominoHubScreenState extends State<PolyominoHubScreen> {
  Future<void> _openPlay(PolyominoConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PolyominoScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'POLYOMINO',
      title: '拼块密铺',
      subtitle: '旋转翻转多连块，严丝合缝铺满棋盘',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '目标与规则',
          body: '下方托盘中给出一组形状各异的多连块。你需要将所有拼块不重叠、不出界地放入棋盘，严丝合缝铺满全部空格即可通关。\n'
              '常规规格（4×4、5×5、6×5）需铺满整张矩形盘面；「今日留空」模式会按当天日期锁定一格日期块（每日同一道题），需绕开该格铺满其余 29 格。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '触控与手势操作',
          body: '• 拖拽防遮挡预览：按住托盘中的拼块拖向棋盘，落点虚影会自动向指尖上方抬升约一格，避免拇指遮挡；合法位置以主题色高亮，重叠或越界则以红色提示，松手即精确落位。\n'
              '• 单击旋转 90°：轻点托盘中的拼块即可选中并顺时针旋转 90°。\n'
              '• 双击镜像翻转：快速双击托盘中的拼块可将其左右镜像翻转。\n'
              '• 点按放回与清空：选中拼块后也可直接点按棋盘空格智能吸附放置；点按棋盘上已放入的拼块可将其收回托盘；右上角按钮可一键清空盘面。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '实用解题思路',
          body: '• 大块与异形块优先：先放格数最多、带折角或十字/T/Z/L 等不规则形状的拼块，它们的可选落点最少，能迅速压缩搜索空间；规则长条或方块留到后期补缝。\n'
              '• 角落与留空格先定形：棋盘四角和「今日留空」日期格周边的边界约束最强，优先贴边靠角摆放，可有效减少内部碎裂。\n'
              '• 残余空洞与面积检查：每放下一块后，顺手观察剩余空白是否被切出 1–2 格的孤立死角，或独立空腔的面积与奇偶性无法由剩余拼块凑齐；发现死洞时及时点按收回并换向尝试。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '灵感点与战绩规则',
          body: '通关后按规格难度奖励灵感点：入门 4×4 奖励 +1 ◆、经典 5×5 奖励 +2 ◆、进阶 6×5 与今日留空奖励 +3 ◆；刷新该规格最快纪录额外奖励 +1 ◆。',
        ),
      ],
      algorithmSubtitle: '随机连通区域切分与防遮挡吸附落位',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '连通区域切分与 100% 有解保证',
          body: '引擎不采用先选拼块再回溯求解的方式，而是直接从目标棋盘出发（若为「今日留空」，先将对应日期格标记为保留格），循环选取首个未分配空格作为起点，沿上下左右四邻域前沿随机生长出 3–5 格连通块，直至覆盖全部可用格，从而在构造阶段即确保必定存在精确密铺解。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '孤立碎格合并优化',
          body: '随机生长收尾阶段可能出现 1–2 格的零碎残块。切分完成后，引擎会扫描所有不超过 2 格的小块，将其并入四邻域内当前面积最小的相邻拼块中，既保持严格连通性，也让每块拼块更具几何辨识度。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '坐标归一化与每日固定种子',
          body: '所有拼块均通过坐标归一化平移至左上角原点，顺时针旋转与水平镜像后也会即时重新归一化并排序。出题时对每块随机旋转 0–3 次、随机镜像并打乱托盘顺序；「今日留空」使用当天年月日数值作为随机种子，保证同一天每次进入均为同一谜题。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '防遮挡落点映射与胜负判定',
          body: '拖拽时将指尖坐标转换为棋盘局部坐标，并在纵轴上抬升约 1.05 个格高后再反推居中锚点，使拇指不遮挡落点；引擎实时执行越界与占位检测渲染预览虚影，松手后按精确锚点落位并扫描全盘是否已无空格。',
        ),
      ],
    );
  }

  String _subtitleFor(PolyominoConfig config, DateTime now) {
    if (config.isDailyBlocked) {
      return '避开 ${now.month}月${now.day}日 留空格 · 29 格';
    }
    return '${config.rows * config.cols} 格完整密铺';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();

    final standardPresets = [
      for (final p in PolyominoConfig.presets)
        if (!p.isDailyBlocked) p,
    ];
    final dailyPresets = [
      for (final p in PolyominoConfig.presets)
        if (p.isDailyBlocked) p,
    ];

    var totalWins = 0;
    var clearedModes = 0;
    var bestStreak = 0;
    for (final p in PolyominoConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.wins > 0) clearedModes++;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('拼块密铺'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: () {
              HapticService.selection();
              _openGuide();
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
              const PolyominoEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '拼块密铺',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '旋转翻转多连块，严丝合缝铺满棋盘',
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

          // 3-column metrics panel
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
                    child: _MetricCell(
                      label: '总通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _MetricCell(
                      label: '已通规格',
                      value: '$clearedModes/${PolyominoConfig.presets.length}',
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _MetricCell(
                      label: '最长连胜',
                      value: '$bestStreak',
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          Text(
            '选择规格',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              children: [
                for (var i = 0; i < standardPresets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _PolyPresetRow(
                    config: standardPresets[i],
                    detailText: _subtitleFor(standardPresets[i], now),
                    record: StorageService.instance
                        .getRecord(standardPresets[i].recordKey),
                    onTap: () => _openPlay(standardPresets[i]),
                  ),
                ],
              ],
            ),
          ),

          if (dailyPresets.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              '每日模式',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < dailyPresets.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                    _PolyPresetRow(
                      config: dailyPresets[i],
                      detailText: _subtitleFor(dailyPresets[i], now),
                      record: StorageService.instance
                          .getRecord(dailyPresets[i].recordKey),
                      badgeText: '${now.day}日',
                      onTap: () => _openPlay(dailyPresets[i]),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    this.accent = false,
  });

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
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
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

class _PolyPresetRow extends StatelessWidget {
  const _PolyPresetRow({
    required this.config,
    required this.detailText,
    required this.record,
    required this.onTap,
    this.badgeText,
  });

  final PolyominoConfig config;
  final String detailText;
  final GameRecord record;
  final VoidCallback onTap;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        config.label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        config.sizeText,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.12),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.4),
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            badgeText!,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: cs.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detailText,
                    style: TextStyle(
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (record.bestSeconds != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDuration(record.bestSeconds!),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                  Text(
                    '胜 ${record.wins}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            else
              Text(
                '未通关',
                style: TextStyle(
                  fontSize: 12.5,
                  color: cs.onSurfaceVariant,
                ),
              ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
