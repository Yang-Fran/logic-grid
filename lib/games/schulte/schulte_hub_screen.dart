import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'schulte_engine.dart';
import 'schulte_screen.dart';

class SchulteHubScreen extends StatefulWidget {
  const SchulteHubScreen({super.key});

  @override
  State<SchulteHubScreen> createState() => _SchulteHubScreenState();
}

class _SchulteHubScreenState extends State<SchulteHubScreen> {
  Future<void> _openPlay(SchulteConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SchulteScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'SCHULTE',
      title: '舒尔特方格',
      subtitle: '视觉广度与动态专注力训练',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则与计时机制',
          body: '方格内随机分布 1 至 N² 的全部数字。请按 1 → 2 → 3 … 升序依次点击，直至点完最后一个数字。\n'
              '首次点击任意方格时自动开始计时，点完终格立即停表结算；误点会触发短促红框警示并计入失误次数，但不中断计时。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '科学训练：注视中心，余光覆全局',
          body: '舒尔特方格的核心目标是扩展「视幅广度」与周边视觉识别力，而非训练眼球快速扫视。\n'
              '练习时请将目光轻柔地锁定在棋盘正中心（如 5×5 的中心格），利用余光同时感知四周数字并直接定位目标，尽量避免眼球逐格跳读或来回回扫。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '匀速呼吸与防误触节奏',
          body: '保持平稳、匀速的呼吸节奏，默看而不出声跟读，让手指动作自然跟随视觉确认推进。\n'
              '避免为了抢半秒而盲目连点；做到「眼先定位、手再落指」更易进入稳定心流。整局零失误通关将计入中枢页的零失误率统计。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '规格阶梯与参考基准',
          body: '建议先用 3×3（热身）或 4×4（标准）熟悉「盯住中心、余光找数」的感觉，再进入国际通用的 5×5（经典）规格。\n'
              '成人 5×5 用时在 25 秒以内即达良好水平，15 秒以内属优秀专注表现；进阶可挑战 6×6（挑战）强化大视场下的抗干扰能力。',
        ),
        GuideSection(
          indexLabel: '05',
          title: '灵感点（◆）奖励说明',
          body: '完成任意规格即可获得灵感点奖励：3×3 与 4×4 基础 +1 ◆，5×5 基础 +2 ◆，6×6 基础 +3 ◆；刷新该规格历史最佳用时额外奖励 +1 ◆。',
        ),
      ],
      algorithmSubtitle: 'Fisher-Yates 等概率洗牌与单调时钟高精计时',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: 'Fisher-Yates 原地洗牌',
          body: 'SchulteGameState.generate 先顺序生成 1..N² 列表，再以微秒级时间戳（或指定种子）初始化随机数生成器，自末位 i = N² − 1 递减至 1，每次在 [0, i] 均匀抽取索引 j 与 i 原地交换。\n'
              '算法时间复杂度为 O(N²)、额外空间 O(1)，数学上严格保证全部 (N²)! 种排列等概率出现，不会产生数字扎堆或边角偏置。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '常量级状态机与即时判错',
          body: '对局状态 SchulteGameState 仅维护当前期望值 nextExpected（初值为 1）与失误计数 mistakes。\n'
              '每次点击经 tapCell(index) 执行 O(1) 校验：命中则推进 nextExpected 并在超过 N² 时判定通关；误点则累加 mistakes 并触发 220 毫秒红框反馈定时器，已完成的数字降噪变暗显示，减少视觉干扰。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '单调时钟高精计时',
          body: '对局用时不采用易受帧率波动或系统调时影响的计数累加，而是直接依托 Dart 原生单调时钟 Stopwatch，在首次触格时启动、终格命中瞬间停表。\n'
              '界面仅以 50 毫秒间隔读取 elapsedMilliseconds 格式化为两位小数秒展示，兼顾 0.01 秒级结算精度与流畅刷新开销。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '成绩记录与零失误统计',
          body: '结算时将精确毫秒向上取整为秒（最低 1 秒）写入本地纪录 StorageService.recordWin，并以 mistakes == 0 作为完美通关标志（isPerfect）累计，支撑中枢页的零失误率与各规格最佳成绩展示。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final storage = StorageService.instance;

    var totalWins = 0;
    var perfectWins = 0;
    for (final p in SchulteConfig.presets) {
      final r = storage.getRecord(p.recordKey);
      totalWins += r.wins;
      perfectWins += r.perfectWins;
    }
    final perfectRate = totalWins == 0
        ? '--'
        : '${((perfectWins / totalWins) * 100).round()}%';
    final classicRecord = storage.getRecord(SchulteConfig.s5.recordKey);
    final classicBest = classicRecord.bestSeconds != null
        ? formatDuration(classicRecord.bestSeconds!)
        : '--:--';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('舒尔特方格'),
        actions: [
          IconButton(
            tooltip: '玩法与训练技巧',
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
              const SchulteEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '舒尔特方格',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '按序速点全部数字，训练视觉广度与专注力',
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

          // 3-column metrics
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
                    child: _Metric(label: '累计完成', value: '$totalWins'),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '零失误率',
                      value: perfectRate,
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(label: '经典 5×5 最佳', value: classicBest),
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
                for (var i = 0; i < SchulteConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _SchultePresetRow(
                    config: SchulteConfig.presets[i],
                    record: storage.getRecord(SchulteConfig.presets[i].recordKey),
                    onTap: () => _openPlay(SchulteConfig.presets[i]),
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

class _SchultePresetRow extends StatelessWidget {
  const _SchultePresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final SchulteConfig config;
  final GameRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totalCells = config.size * config.size;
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
                    '${config.sizeText} · $totalCells 格',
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
                    '完成 ${record.wins} 局',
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
                '未完成',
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
