import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'sudoku_engine.dart';
import 'sudoku_guide_sheet.dart';
import 'sudoku_screen.dart';

class SudokuHubScreen extends StatefulWidget {
  const SudokuHubScreen({super.key});

  @override
  State<SudokuHubScreen> createState() => _SudokuHubScreenState();
}

class _SudokuHubScreenState extends State<SudokuHubScreen> {
  Future<void> _openPlay(SudokuConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SudokuScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    var totalWins = 0;
    var bestStreak = 0;
    int? fastestSeconds;
    for (final p in SudokuConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
      if (r.bestSeconds != null &&
          (fastestSeconds == null || r.bestSeconds! < fastestSeconds)) {
        fastestSeconds = r.bestSeconds!;
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('数独'),
        actions: [
          IconButton(
            tooltip: '玩法与推理技巧',
            onPressed: () {
              HapticService.selection();
              showSudokuGuideSheet(context);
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
              const SudokuEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数独',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '行列与九宫格不重复，唯一解推理',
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
                    child: _Metric(
                      label: '总通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '最快纪录',
                      value: fastestSeconds != null
                          ? formatDuration(fastestSeconds)
                          : '--:--',
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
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
                for (var i = 0; i < SudokuConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _SudokuPresetRow(
                    config: SudokuConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(SudokuConfig.presets[i].recordKey),
                    onTap: () => _openPlay(SudokuConfig.presets[i]),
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

class _SudokuPresetRow extends StatelessWidget {
  const _SudokuPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final SudokuConfig config;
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
                    '9×9 · ${config.targetGivens} 已知数',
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
