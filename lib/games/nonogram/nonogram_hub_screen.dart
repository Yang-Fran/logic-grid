import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'nonogram_engine.dart';
import 'nonogram_guide_sheet.dart';
import 'nonogram_screen.dart';

class NonogramHubScreen extends StatefulWidget {
  const NonogramHubScreen({super.key});

  @override
  State<NonogramHubScreen> createState() => _NonogramHubScreenState();
}

class _NonogramHubScreenState extends State<NonogramHubScreen> {
  NonogramVariant _variant = NonogramVariant.classic;

  Future<void> _openPlay(NonogramScreen screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openCustomDialog() async {
    final result = await showDialog<NonogramConfig>(
      context: context,
      builder: (ctx) => _CustomNonogramDialog(variant: _variant),
    );
    if (result != null) {
      await _openPlay(NonogramScreen(initialConfig: result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasSave = StorageService.instance.hasSave('nonogram');
    final presets = NonogramConfig.presetsFor(_variant);
    final autoCross = StorageService.instance.loadNonogramAutoCross();

    var totalGames = 0;
    var totalWins = 0;
    var perfectWins = 0;
    var bestStreak = 0;
    for (final p in presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalGames += r.totalGames;
      totalWins += r.wins;
      perfectWins += r.perfectWins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
    }
    final winRateStr = totalGames == 0
        ? '--'
        : '${((totalWins / totalGames) * 100).round()}%';
    final perfectRateStr = totalWins == 0
        ? '--'
        : '${((perfectWins / totalWins) * 100).round()}%';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('数织'),
        actions: [
          IconButton(
            tooltip: '玩法与推理技巧',
            onPressed: () {
              HapticService.selection();
              showNonogramGuideSheet(context);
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
          // Header
          Row(
            children: [
              const NonogramEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数织',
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

          // 3-tier variant selector
          Row(
            children: [
              for (final v in NonogramVariant.values) ...[
                Expanded(
                  child: _VariantTab(
                    label: v.label,
                    selected: _variant == v,
                    onTap: () {
                      HapticService.selection();
                      setState(() => _variant = v);
                    },
                  ),
                ),
                if (v != NonogramVariant.values.last) const SizedBox(width: 8),
              ],
            ],
          ),

          const SizedBox(height: 14),

          // 4-column metrics dashboard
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
                    child: _HubMetric(label: '累计对局', value: '$totalGames'),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(
                      label: '胜局 / 胜率',
                      value: '$totalWins · $winRateStr',
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(
                      label: '无撤销率',
                      value: perfectRateStr,
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(label: '最长连胜', value: '$bestStreak'),
                  ),
                ],
              ),
            ),
          ),

          if (hasSave) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () => _openPlay(const NonogramScreen(resumeSaved: true)),
              borderRadius: BorderRadius.circular(3),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Row(
                  children: [
                    Icon(Icons.play_arrow_rounded,
                        size: 20, color: cs.onPrimary),
                    const SizedBox(width: 8),
                    Text(
                      '继续上次未完成的数织残局',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '继续',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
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
                for (var i = 0; i < presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _PresetRow(
                    config: presets[i],
                    record: StorageService.instance
                        .getRecord(presets[i].recordKey),
                    onTap: () => _openPlay(
                      NonogramScreen(initialConfig: presets[i]),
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
                          '自定义行列尺寸',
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

          const SizedBox(height: 18),
          Text(
            '局内偏好',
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
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              title: Text(
                '完成行/列自动补 ×',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
              subtitle: Text(
                '松手停顿片刻后自动标记已完成行列的其余空格',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              value: autoCross,
              onChanged: (v) {
                HapticService.selection();
                StorageService.instance.saveNonogramAutoCross(v);
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomNonogramDialog extends StatefulWidget {
  const _CustomNonogramDialog({required this.variant});

  final NonogramVariant variant;

  @override
  State<_CustomNonogramDialog> createState() => _CustomNonogramDialogState();
}

class _CustomNonogramDialogState extends State<_CustomNonogramDialog> {
  late int _rows;
  late int _cols;
  late final TextEditingController _rowsCtrl;
  late final TextEditingController _colsCtrl;

  @override
  void initState() {
    super.initState();
    _rows = widget.variant == NonogramVariant.endgame ? 6 : 10;
    _cols = widget.variant == NonogramVariant.endgame ? 6 : 10;
    _rowsCtrl = TextEditingController(text: '$_rows');
    _colsCtrl = TextEditingController(text: '$_cols');
  }

  @override
  void dispose() {
    _rowsCtrl.dispose();
    _colsCtrl.dispose();
    super.dispose();
  }

  void _syncController(TextEditingController ctrl, int val) {
    final s = '$val';
    if (ctrl.text != s) {
      ctrl.value = TextEditingValue(
        text: s,
        selection: TextSelection.collapsed(offset: s.length),
      );
    }
  }

  void _setRows(int v) {
    final clamped = v.clamp(5, 15);
    setState(() {
      _rows = clamped;
      _syncController(_rowsCtrl, _rows);
    });
  }

  void _setCols(int v) {
    final clamped = v.clamp(5, 15);
    setState(() {
      _cols = clamped;
      _syncController(_colsCtrl, _cols);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(color: cs.onSurface.withValues(alpha: 0.25), width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '自定义数织 · ${widget.variant.label}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.12),
                    border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    '$_rows×$_cols',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _HardSliderInputRow(
              label: '行数',
              min: 5,
              max: 15,
              value: _rows,
              controller: _rowsCtrl,
              onChanged: _setRows,
            ),
            const SizedBox(height: 10),
            _HardSliderInputRow(
              label: '列数',
              min: 5,
              max: 15,
              value: _cols,
              controller: _colsCtrl,
              onChanged: _setCols,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: BorderSide(color: cs.outlineVariant),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(
                      NonogramConfig.custom(
                        rows: _rows,
                        cols: _cols,
                        variant: widget.variant,
                      ),
                    ),
                    child: const Text(
                      '开始对局',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HardSliderInputRow extends StatelessWidget {
  const _HardSliderInputRow({
    required this.label,
    required this.min,
    required this.max,
    required this.value,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final int min;
  final int max;
  final int value;
  final TextEditingController controller;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '($min–$max)',
              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
            ),
            const Spacer(),
            SizedBox(
              width: 64,
              height: 34,
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: cs.onSurface,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                  filled: true,
                  fillColor: cs.surfaceContainerLow,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: cs.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(2),
                    borderSide: BorderSide(color: cs.primary, width: 1.5),
                  ),
                ),
                onSubmitted: (raw) {
                  final parsed = int.tryParse(raw);
                  onChanged(parsed ?? value);
                },
                onChanged: (raw) {
                  final parsed = int.tryParse(raw);
                  if (parsed != null && parsed >= min && parsed <= max) {
                    onChanged(parsed);
                  }
                },
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
          ),
          child: Slider(
            value: value.clamp(min, max).toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max > min ? max - min : 1,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }
}

class _VariantTab extends StatelessWidget {
  const _VariantTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? cs.primary.withValues(alpha: 0.12)
          : cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(
          color: selected ? cs.primary : cs.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: accent ? cs.primary : cs.onSurface,
              ),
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

  final NonogramConfig config;
  final GameRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final showSize = !config.label.contains(config.sizeText);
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
                  if (showSize) ...[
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
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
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
