import 'package:flutter/material.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'slitherlink_engine.dart';
import 'slitherlink_screen.dart';

class SlitherlinkHubScreen extends StatefulWidget {
  const SlitherlinkHubScreen({super.key});

  @override
  State<SlitherlinkHubScreen> createState() => _SlitherlinkHubScreenState();
}

class _SlitherlinkHubScreenState extends State<SlitherlinkHubScreen> {
  Future<void> _openPlay(SlitherlinkScreen screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openCustomDialog() async {
    var rows = 8;
    var cols = 8;
    final cs = Theme.of(context).colorScheme;
    final result = await showDialog<SlitherlinkConfig>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          backgroundColor: cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CUSTOM // 自定义数回',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 14),
                _SliderRow(
                  label: '行数',
                  value: rows,
                  min: 4,
                  max: 12,
                  onChanged: (v) => setLocal(() => rows = v),
                ),
                _SliderRow(
                  label: '列数',
                  value: cols,
                  min: 4,
                  max: 12,
                  onChanged: (v) => setLocal(() => cols = v),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('取消'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(
                        SlitherlinkConfig.custom(rows: rows, cols: cols),
                      ),
                      child: const Text('开局'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result != null) {
      await _openPlay(SlitherlinkScreen(initialConfig: result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasSave = StorageService.instance.hasSave('slitherlink');

    var totalWins = 0;
    var perfectWins = 0;
    var bestStreak = 0;
    for (final p in SlitherlinkConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      perfectWins += r.perfectWins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
    }
    final perfectRate = totalWins == 0
        ? '--'
        : '${((perfectWins / totalWins) * 100).round()}%';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('数回'),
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
              const SlitherlinkEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数回',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '沿点阵格线画出一条不交叉、不分叉的闭合回路',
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
              borderRadius: BorderRadius.circular(4),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(child: _Metric(label: '总通关', value: '$totalWins')),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '无撤销率',
                      value: perfectRate,
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(label: '最长连胜', value: '$bestStreak'),
                  ),
                ],
              ),
            ),
          ),
          if (hasSave) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () =>
                  _openPlay(const SlitherlinkScreen(resumeSaved: true)),
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Icon(Icons.play_arrow_rounded,
                        size: 20, color: cs.onPrimary),
                    const SizedBox(width: 8),
                    Text(
                      '继续上次未完成的数回残局',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'RESUME',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: cs.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'SPECIFICATIONS // 选择规格',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              children: [
                for (var i = 0; i < SlitherlinkConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _PresetRow(
                    config: SlitherlinkConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(SlitherlinkConfig.presets[i].recordKey),
                    onTap: () => _openPlay(
                      SlitherlinkScreen(
                        initialConfig: SlitherlinkConfig.presets[i],
                      ),
                    ),
                  ),
                ],
                Divider(height: 1, color: cs.outlineVariant),
                InkWell(
                  onTap: _openCustomDialog,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.tune_rounded, size: 18, color: cs.primary),
                        const SizedBox(width: 10),
                        Text(
                          '自定义行×列尺寸',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        const Spacer(),
                        Icon(Icons.arrow_forward_rounded,
                            size: 16, color: cs.onSurfaceVariant),
                      ],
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

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final SlitherlinkConfig config;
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
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    config.sizeText,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (record.bestSeconds != null) ...[
              Text(
                formatDuration(record.bestSeconds!),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(label, style: TextStyle(fontSize: 13, color: cs.onSurface)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max).toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max > min ? max - min : 1,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
