import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'minesweeper_engine.dart';
import 'minesweeper_screen.dart';

class MinesweeperHubScreen extends StatefulWidget {
  const MinesweeperHubScreen({super.key});

  @override
  State<MinesweeperHubScreen> createState() => _MinesweeperHubScreenState();
}

class _MinesweeperHubScreenState extends State<MinesweeperHubScreen> {
  MinesweeperVariant _variant = MinesweeperVariant.classic;

  Future<void> _openPlay(MinesweeperScreen screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openCustomDialog() async {
    var rows = 14;
    var cols = 14;
    var mines = _variant == MinesweeperVariant.brainburner ? 42 : 30;
    final cs = Theme.of(context).colorScheme;

    final result = await showDialog<MinesweeperConfig>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final maxRatio =
                _variant == MinesweeperVariant.brainburner ? 0.42 : 0.30;
            final maxMines = ((rows * cols) * maxRatio).floor().clamp(1, 300);
            if (mines > maxMines) mines = maxMines;
            return Dialog(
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
                      'CUSTOM // ${_variant.label}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: cs.primary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SliderField(
                      label: '行数',
                      value: rows,
                      min: 6,
                      max: 30,
                      onChanged: (v) => setLocal(() => rows = v),
                    ),
                    _SliderField(
                      label: '列数',
                      value: cols,
                      min: 6,
                      max: 30,
                      onChanged: (v) => setLocal(() => cols = v),
                    ),
                    _SliderField(
                      label: '雷数',
                      value: mines,
                      min: 5,
                      max: maxMines,
                      onChanged: (v) => setLocal(() => mines = v),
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
                            MinesweeperConfig.custom(
                              rows: rows,
                              cols: cols,
                              mines: mines,
                              variant: _variant,
                            ),
                          ),
                          child: const Text('开局'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      await _openPlay(MinesweeperScreen(initialConfig: result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasSave = StorageService.instance.hasSave('minesweeper');
    final presets = MinesweeperConfig.presetsFor(_variant);

    // Aggregate metrics across this variant's presets
    var totalWins = 0;
    var totalGames = 0;
    var totalMines = 0;
    double? best3bv;
    for (final p in presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      totalGames += r.totalGames;
      totalMines += r.totalMinesCleared;
      if (r.bestThreeBvPerSec != null &&
          (best3bv == null || r.bestThreeBvPerSec! > best3bv)) {
        best3bv = r.bestThreeBvPerSec;
      }
    }
    final winRateStr = totalGames == 0
        ? '--'
        : '${((totalWins / totalGames) * 100).round()}%';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('无猜扫雷'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: cs.outlineVariant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Header summary
          Row(
            children: [
              const MinesweeperEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '无猜扫雷',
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

          // Variant selector (Classic vs Brainburner)
          Row(
            children: [
              for (final v in MinesweeperVariant.values) ...[
                Expanded(
                  child: _VariantTab(
                    selected: _variant == v,
                    label: v.label,
                    badge: v == MinesweeperVariant.brainburner ? 'HARD' : null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _variant = v);
                    },
                  ),
                ),
                if (v != MinesweeperVariant.values.last)
                  const SizedBox(width: 8),
              ],
            ],
          ),

          const SizedBox(height: 14),

          // Metrics dashboard (4 Swiss cells)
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
                    child: _HubMetric(label: '胜局', value: '$totalWins'),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(label: '胜率', value: winRateStr),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(
                      label: '3BV/s',
                      value: best3bv != null ? best3bv.toStringAsFixed(2) : '--',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(label: '累计排雷', value: '$totalMines'),
                  ),
                ],
              ),
            ),
          ),

          if (hasSave) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () => _openPlay(const MinesweeperScreen(resumeSaved: true)),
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
                      '继续上次未完成的扫雷残局',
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

          // Presets list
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
                  _PresetRow(
                    config: presets[i],
                    record: StorageService.instance
                        .getRecord(presets[i].recordKey),
                    onTap: () => _openPlay(
                      MinesweeperScreen(initialConfig: presets[i]),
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
                          '自定义行列与雷数',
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

class _VariantTab extends StatelessWidget {
  const _VariantTab({
    required this.selected,
    required this.label,
    required this.onTap,
    this.badge,
  });

  final bool selected;
  final String label;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? cs.primary.withValues(alpha: 0.12)
          : cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? cs.primary : cs.onSurface,
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: selected ? cs.primary : cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HubMetric extends StatelessWidget {
  const _HubMetric({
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
            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
          ),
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

  final MinesweeperConfig config;
  final GameRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final densityPct = (config.density * 100).toStringAsFixed(0);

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
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${config.sizeText} · $densityPct%',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (record.bestSeconds != null) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDuration(record.bestSeconds!),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                  if (record.bestThreeBvPerSec != null)
                    Text(
                      '${record.bestThreeBvPerSec!.toStringAsFixed(2)} 3BV/s',
                      style: TextStyle(
                        fontSize: 10,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                ],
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

class _SliderField extends StatelessWidget {
  const _SliderField({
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
