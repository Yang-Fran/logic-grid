import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'fifteen_engine.dart';
import 'fifteen_screen.dart';

class FifteenHubScreen extends StatefulWidget {
  const FifteenHubScreen({super.key});

  @override
  State<FifteenHubScreen> createState() => _FifteenHubScreenState();
}

class _FifteenHubScreenState extends State<FifteenHubScreen> {
  Future<void> _openPlay(FifteenConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => FifteenScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'FIFTEEN',
      title: '数字华容道',
      subtitle: '滑块按序归位与高效复原思路',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心目标与归位提示',
          body: '借助盘面中唯一的空格滑动方块，将数字按 1 → 2 → 3 … 从左到右、从上到下依次排布，最终空格停留在右下角即通关。已经处于正确位置的数字块会自动以主题色高亮，方便随时确认进度。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '操作手势：整排连推与四向轻扫',
          body: '• 点击整排连推：点击与空格同行或同列的任意数字块，该方块与空格之间的整排方块会一次性推向空格，长距离挪动仅需一步。\n'
              '• 四向轻扫：在盘面任意位置上下左右轻扫，可将对应方向的相邻方块推入空格（向右滑则空格左侧方块右移入位），适合单手连续操作。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '经典复原技巧：逐行 / 逐列降维法',
          body: '面对 4×4 或 5×5 盘面，切忌漫无目的地整体搅动，推荐逐层锁定并缩小待解区域：\n'
              '1. 先复原最上方第 1 行（如 4×4 的 1、2、3、4），完成后不再触碰，盘面立即降维为 3×4；\n'
              '2. 再复原最左侧第 1 列（如 5、9、13），盘面进一步降维为 3×3；\n'
              '3. 交替复原剩余顶行与左列，直到只剩右下角 2×2 区域，顺逆时针转动几步即可收尾。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '关键难点：最后两块「排队入位」',
          body: '复原某一行最后两个数字（例如第 1 行的 3 与 4）时，若先把 3 放进目标位，往往会把 4 堵在外面。正确做法是让两块排成一队一起转入：\n'
              '1. 先把行尾数字 4 暂放到 3 的目标位（第 1 行第 3 列）；\n'
              '2. 再把次尾数字 3 放到 4 正下方（第 2 行第 3 列），并将空格腾到右上角（第 1 行第 4 列）；\n'
              '3. 顺次将 4 右推、3 上推，两块即可同时归位且不破坏已锁定的方块。复原一列最后两块时，将此步骤旋转 90° 即可。',
        ),
        GuideSection(
          indexLabel: '05',
          title: '计时与灵感点规则',
          body: '首步滑动后开始计时。通关按盘面规格奖励灵感点：3×3（8 数码）+1 ◆、4×4（15 数码）+2 ◆、5×5（24 数码）+3 ◆；刷新该规格最快用时纪录额外奖励 +1 ◆。',
        ),
      ],
      algorithmSubtitle: '逆序数与空格行偶排列可解性校验及洗牌实现',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '逆序数与偶排列可解性定理',
          body: '将盘面按行展开为忽略空格（0）的数字序列，统计所有满足「前数大于后数」的逆序对总数 inv：\n'
              '• 奇数阶盘面（如 3×3、5×5）：空格左右移动不改变序列，上下移动跨越 N−1（偶数）个数字，逆序数奇偶性恒不变，因此局势可解当且仅当 inv 为偶数。\n'
              '• 偶数阶盘面（如 4×4）：空格每上下移动一行，逆序数奇偶性翻转一次，因此局势可解当且仅当「inv + 空格距底行偏移量（N−1−空格行号）」为偶数（等价于 inv + 自底向上第几行 为奇数）。\n'
              '由此可知，完全随机打乱的排列中恰好有一半属于无解奇排列（例如经典 14 与 15 对调死局）。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '100% 可解洗牌与校验（fifteen_engine.dart）',
          body: 'FifteenGameState.generate 从已复原的偶排列终局 [1, 2, …, N²−1, 0] 出发，连续执行 18×N² 步合法邻格滑动，并在每步剔除上一步空格位置（neighbors.remove(lastBlank)）避免原地来回抵消。若洗牌后恰好回到终局则补滑一步并清零步数；同时引擎内置 checkSolvable 按上述逆序数与空格行公式进行偶排列校验，确保每局 100% 可解。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '整排连推与丝滑位移（tapTile + ValueKey）',
          body: '点击方块时，tapTile 判断目标格与空格是否同行或同列，沿方向步长把整段方块依次向空格平移且仅计 1 步。渲染层为每个数字块绑定以数值为键的 AnimatedPositioned（ValueKey(tileValue)），连推时整排数字块得以同步平滑滑向新槽位。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    var bestStreak = 0;
    var clearedPresets = 0;
    for (final p in FifteenConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
      if (r.wins > 0) clearedPresets++;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('数字华容道'),
        actions: [
          IconButton(
            tooltip: '玩法与复原技巧',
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
              const FifteenEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数字华容道',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '滑动数字块按序归位，支持整排连推',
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

          // 3-column Swiss stats card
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
                      label: '总通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '最长连胜',
                      value: '$bestStreak',
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '已破规格',
                      value: '$clearedPresets / ${FifteenConfig.presets.length}',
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
                for (var i = 0; i < FifteenConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _FifteenPresetRow(
                    config: FifteenConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(FifteenConfig.presets[i].recordKey),
                    onTap: () => _openPlay(FifteenConfig.presets[i]),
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
  const _Metric({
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

class _FifteenPresetRow extends StatelessWidget {
  const _FifteenPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final FifteenConfig config;
  final GameRecord record;
  final VoidCallback onTap;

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
              child: Row(
                children: [
                  Text(
                    config.label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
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
