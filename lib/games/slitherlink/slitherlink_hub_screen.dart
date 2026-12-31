import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'slitherlink_engine.dart';
import 'slitherlink_guide_sheet.dart';
import 'slitherlink_screen.dart';

class SlitherlinkHubScreen extends StatefulWidget {
  const SlitherlinkHubScreen({super.key});

  @override
  State<SlitherlinkHubScreen> createState() => _SlitherlinkHubScreenState();
}

class _SlitherlinkHubScreenState extends State<SlitherlinkHubScreen> {
  SlitherlinkVariant _variant = SlitherlinkVariant.square;

  Future<void> _openPlay(SlitherlinkScreen screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openCustomDialog() async {
    final result = await showDialog<SlitherlinkConfig>(
      context: context,
      builder: (ctx) => _variant == SlitherlinkVariant.hex
          ? const _CustomHexSlitherlinkDialog()
          : const _CustomSlitherlinkDialog(),
    );
    if (result != null) {
      await _openPlay(SlitherlinkScreen(initialConfig: result));
    }
  }

  String _savedResumeLabel() {
    final save = StorageService.instance.loadSave('slitherlink');
    final rawCfg = save?['config'];
    if (rawCfg is Map<String, dynamic>) {
      try {
        final cfg = SlitherlinkConfig.fromJson(rawCfg);
        return '继续上次未完成的${cfg.variantLabel}残局';
      } catch (_) {}
    }
    return '继续上次未完成的数回残局';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasSave = StorageService.instance.hasSave('slitherlink');
    final isCrossFirst =
        StorageService.instance.loadSlitherInputMode() == 'cross';
    final activePresets = SlitherlinkConfig.presetsFor(_variant);

    var totalGames = 0;
    var totalWins = 0;
    var perfectWins = 0;
    var bestStreak = 0;
    for (final p in activePresets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalGames += r.totalGames;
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
        actions: [
          IconButton(
            tooltip: '玩法与常用定式',
            onPressed: () {
              HapticService.selection();
              showSlitherlinkGuideSheet(context);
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
                      _variant == SlitherlinkVariant.hex
                          ? '在六边蜂窝格线上画出唯一闭合回路（0–5）'
                          : '沿点阵格线画出唯一闭合回路（0–3）',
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
          const SizedBox(height: 14),

          // Variant switcher: Classic Square (0-3) vs Hex Honeycomb (0-5)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _VariantTab(
                    label: '经典方格 (0–3)',
                    selected: _variant == SlitherlinkVariant.square,
                    onTap: () {
                      if (_variant == SlitherlinkVariant.square) return;
                      HapticService.selection();
                      setState(() => _variant = SlitherlinkVariant.square);
                    },
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: _VariantTab(
                    label: '六边蜂窝 (0–5)',
                    selected: _variant == SlitherlinkVariant.hex,
                    onTap: () {
                      if (_variant == SlitherlinkVariant.hex) return;
                      HapticService.selection();
                      setState(() => _variant = SlitherlinkVariant.hex);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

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
                    child: _Metric(label: '累计对局', value: '$totalGames'),
                  ),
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
                    Expanded(
                      child: Text(
                        _savedResumeLabel(),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: cs.onPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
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
                for (var i = 0; i < activePresets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _PresetRow(
                    config: activePresets[i],
                    record: StorageService.instance
                        .getRecord(activePresets[i].recordKey),
                    onTap: () => _openPlay(
                      SlitherlinkScreen(
                        initialConfig: activePresets[i],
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
                          _variant == SlitherlinkVariant.hex
                              ? '自定义蜂窝半径'
                              : '自定义行列尺寸',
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
                '默认反转操作模式',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
              subtitle: Text(
                isCrossFirst ? '当前：点按标 × · 长按画线' : '当前：点按画线 · 长按标 ×',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              value: isCrossFirst,
              onChanged: (v) {
                HapticService.selection();
                StorageService.instance
                    .saveSlitherInputMode(v ? 'cross' : 'line');
                setState(() {});
              },
            ),
          ),
        ],
      ),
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
      color: selected ? cs.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(2),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: selected ? cs.onPrimary : cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomSlitherlinkDialog extends StatefulWidget {
  const _CustomSlitherlinkDialog();

  @override
  State<_CustomSlitherlinkDialog> createState() =>
      _CustomSlitherlinkDialogState();
}

class _CustomSlitherlinkDialogState extends State<_CustomSlitherlinkDialog> {
  int _rows = 8;
  int _cols = 8;
  late final TextEditingController _rowsCtrl;
  late final TextEditingController _colsCtrl;

  @override
  void initState() {
    super.initState();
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
    setState(() {
      _rows = v.clamp(4, 12);
      _syncController(_rowsCtrl, _rows);
    });
  }

  void _setCols(int v) {
    setState(() {
      _cols = v.clamp(4, 12);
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
        side:
            BorderSide(color: cs.onSurface.withValues(alpha: 0.25), width: 1.4),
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
                  '自定义数回',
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
                    border:
                        Border.all(color: cs.primary.withValues(alpha: 0.4)),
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
              min: 4,
              max: 12,
              value: _rows,
              controller: _rowsCtrl,
              onChanged: _setRows,
            ),
            const SizedBox(height: 10),
            _HardSliderInputRow(
              label: '列数',
              min: 4,
              max: 12,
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
                      SlitherlinkConfig.custom(rows: _rows, cols: _cols),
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

class _CustomHexSlitherlinkDialog extends StatefulWidget {
  const _CustomHexSlitherlinkDialog();

  @override
  State<_CustomHexSlitherlinkDialog> createState() =>
      _CustomHexSlitherlinkDialogState();
}

class _CustomHexSlitherlinkDialogState
    extends State<_CustomHexSlitherlinkDialog> {
  int _radius = 3;
  late final TextEditingController _radiusCtrl;

  @override
  void initState() {
    super.initState();
    _radiusCtrl = TextEditingController(text: '$_radius');
  }

  @override
  void dispose() {
    _radiusCtrl.dispose();
    super.dispose();
  }

  void _setRadius(int v) {
    setState(() {
      _radius = v.clamp(2, 6);
      final s = '$_radius';
      if (_radiusCtrl.text != s) {
        _radiusCtrl.value = TextEditingValue(
          text: s,
          selection: TextSelection.collapsed(offset: s.length),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cells = 3 * _radius * (_radius + 1) + 1;
    return Dialog(
      backgroundColor: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side:
            BorderSide(color: cs.onSurface.withValues(alpha: 0.25), width: 1.4),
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
                  '自定义六边蜂窝',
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
                    border:
                        Border.all(color: cs.primary.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    '半径 $_radius · $cells格',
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
              label: '蜂窝半径',
              min: 2,
              max: 6,
              value: _radius,
              controller: _radiusCtrl,
              onChanged: _setRadius,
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
                      SlitherlinkConfig.hexCustom(radius: _radius),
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
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded,
                size: 16, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
