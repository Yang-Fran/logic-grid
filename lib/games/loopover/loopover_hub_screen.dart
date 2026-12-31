import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'loopover_engine.dart';
import 'loopover_screen.dart';

class LoopoverHubScreen extends StatefulWidget {
  const LoopoverHubScreen({super.key});

  @override
  State<LoopoverHubScreen> createState() => _LoopoverHubScreenState();
}

class _LoopoverHubScreenState extends State<LoopoverHubScreen> {
  Future<void> _openPlay(LoopoverConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LoopoverScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'LOOPOVER',
      title: '环面滑块',
      subtitle: '无空格循环推整行整列，平面魔方手感',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '规则与环面穿边操作',
          body: '棋盘由 1 至 N² 的数字方块填满，没有传统滑块谜题的空格。'
              '按住任意方块沿横向或纵向拖动，整行或整列会同步平移；滑出边界的方块会从对侧边缘自动穿回（等价于将棋盘上下、左右首尾相连卷成的环面）。\n'
              '将所有数字按从左到右、从上到下的顺序排为 1 至 N² 即通关。同一目标行的数字共享相同色系，已归位的方块会自动高亮边框，便于快速识别进度。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '复原第一步：逐行完成前 N−1 行',
          body: '可将环面滑块当作“平面魔方”分阶段复原，先按顺序排好第 1 行至第 N−1 行：\n'
              '• 归位某格时，先横向或纵向把目标数字移到未完成区域，再把目标位所在列向下拉 1 格“接人”，横向推入目标数字后，将该列推回原位。\n'
              '• 当本行只剩最后 1 格且目标数字在下方时，可先将本行整体左移 1 格腾出接入列，接完后再整体右移复原，不会打乱已排好的上方各行。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '复原第二步：末行换位与局部三循环',
          body: '前 N−1 行全部归位后，剩余待排数字都在最后一行。此时利用魔方常见的“四步交换子”在末行与末列交汇处做局部三循环：\n'
              '• 将最后一列向下拉 1 格带出右下角方块；\n'
              '• 横向推动末行，把目标数字转到右下角；\n'
              '• 将最后一列向上推回 1 格，再横向复位末行。\n'
              '反复组合这一四步小循环，即可在不破坏前 N−1 行的前提下，精确交换并理顺末行顺序。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '复原第三步：偶阶（4×4）奇偶性调整',
          body: '在奇数阶（3×3、5×5）中，单次整行或整列循环平移属于偶置换，末行总能仅靠三循环直接收尾。\n'
              '但在偶数阶（4×4）中，单次平移 4 个方块属于奇置换，末行最后可能会出现“仅剩最后两格互换”的奇偶僵局。'
              '遇到该局面时，只需将最后一列循环平移 1 格以翻转整体奇偶性，再按常规接入法重新修补该列与末行，即可化解单对换并顺利复原。',
        ),
        GuideSection(
          indexLabel: '05',
          title: '计时、步数与灵感点规则',
          body: '首次推动滑块后开始计时，每推动整行或整列跨过 1 格计为 1 步。'
              '通关按规格奖励灵感点：热身 3×3 奖 +1 ◆、经典 4×4 奖 +2 ◆、进阶 5×5 奖 +3 ◆；刷新该规格最佳用时额外奖励 +1 ◆。',
        ),
      ],
      algorithmSubtitle: '环面循环移位、置换群打乱与无缝穿边渲染',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '一维状态存储与 O(N) 原地移位',
          body: '棋盘状态保存在长度为 N² 的一维数组 tiles 中，行 r、列 c 对应索引 r×N + c，初始完成态为 1 至 N² 的严格递增序列。\n'
              '行平移（shiftRow）与列平移（shiftCol）均采用 O(N) 原地循环移位：暂存行首/行尾（或列首/列尾）元素，将其余 N−1 格顺序挪移 1 位后把暂存元素写回对侧端点，零额外内存分配。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '置换群与必定可解的打乱策略',
          body: '若直接对 1..N² 做完全随机洗牌，奇数阶（3×3、5×5）有 50% 概率落入不可达的奇置换半群（因为奇数长度的循环移位恒为偶置换，只能生成交错群）。\n'
              '因此引擎从已完成盘面出发，连续执行 N×10 次随机行列循环平移（每次等概率选择行或列、随机索引与正反方向），确保生成状态严格落在可达置换子群内、100% 可解；若打乱后恰好回到完成态，会自动补做一次行移位与一次列移位避免开局即胜。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '无缝穿边拖拽与镜像幽灵块',
          body: '手势启动后根据前 3px 的位移锁定横向或纵向轴，并累计像素偏移量。渲染层对当前拖动行/列的每个方块同时绘制“本体”与相距一个棋盘宽度的“对侧镜像块”，再由矩形裁剪区域（ClipRect）裁切边界，从而实现滑出即从对侧平滑穿入的环面视觉效果。\n'
              '每当累计偏移量达到单格步长 cellStep，立即提交一次逻辑移位并扣除一个步长，视觉无缝衔接零跳变；松手时若剩余偏移超过 42% 格宽则顺势吸附进位，否则回弹归位。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '通关检测与防重复结算',
          body: '每次松手结算吸附后执行 O(N²) 线性扫描校验 tiles[i] == i + 1。一旦全部归位立即停止计时、写入该规格的胜局/连胜/最佳用时纪录并发放灵感点；同时锁定本局结算状态，关闭通关弹窗后仍可停留在盘面复盘查看，不会重复计胜或重复发币。',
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
    for (final p in LoopoverConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
      if (r.wins > 0) clearedPresets++;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('环面滑块'),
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
              const LoopoverEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '环面滑块',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '无空格循环推整行整列，平面魔方手感',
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
                      label: '已通关规格',
                      value: '$clearedPresets/${LoopoverConfig.presets.length}',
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
                for (var i = 0; i < LoopoverConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _LoopoverPresetRow(
                    config: LoopoverConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(LoopoverConfig.presets[i].recordKey),
                    onTap: () => _openPlay(LoopoverConfig.presets[i]),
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

class _LoopoverPresetRow extends StatelessWidget {
  const _LoopoverPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final LoopoverConfig config;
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
