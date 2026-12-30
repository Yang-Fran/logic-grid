import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'minesweeper_engine.dart';
import 'minesweeper_guide_sheet.dart';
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
    final initialRows = _variant == MinesweeperVariant.hell ? 8 : 14;
    final initialCols = _variant == MinesweeperVariant.hell ? 8 : 14;
    final initialMines = _variant == MinesweeperVariant.hell
        ? 25
        : _variant == MinesweeperVariant.brainburner
            ? 42
            : 30;

    final result = await showDialog<MinesweeperConfig>(
      context: context,
      builder: (ctx) => _CustomMinesweeperDialog(
        variant: _variant,
        initialRows: initialRows,
        initialCols: initialCols,
        initialMines: initialMines,
      ),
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
        actions: [
          IconButton(
            tooltip: '扫雷指南与算法',
            onPressed: () {
              HapticService.selection();
              showMinesweeperGuideSheet(context);
            },
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
          const SizedBox(width: 4),
        ],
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

          // 3-Mode Variant Selector (Classic / Brainburner / Hell)
          Row(
            children: [
              for (final v in MinesweeperVariant.values) ...[
                Expanded(
                  child: _VariantTab(
                    selected: _variant == v,
                    label: v.label,
                    onTap: () {
                      HapticService.selection();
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

          // 4-Column Metrics: 累计对局数 | 胜局/胜率 | 3BV/s | 累计排雷数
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
                      '继续上次未完成的扫雷残局',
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

          // Presets list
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
                StorageService.instance.loadMinesInputMode() == 'tapFlag'
                    ? '当前：点按标旗 · 长按开格'
                    : '当前：点按开格 · 长按标旗',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              value: StorageService.instance.loadMinesInputMode() == 'tapFlag',
              onChanged: (v) {
                HapticService.selection();
                StorageService.instance
                    .saveMinesInputMode(v ? 'tapFlag' : 'tapReveal');
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomMinesweeperDialog extends StatefulWidget {
  const _CustomMinesweeperDialog({
    required this.variant,
    required this.initialRows,
    required this.initialCols,
    required this.initialMines,
  });

  final MinesweeperVariant variant;
  final int initialRows;
  final int initialCols;
  final int initialMines;

  @override
  State<_CustomMinesweeperDialog> createState() =>
      _CustomMinesweeperDialogState();
}

class _CustomMinesweeperDialogState extends State<_CustomMinesweeperDialog> {
  late int _rows;
  late int _cols;
  late int _mines;

  late final TextEditingController _rowsCtrl;
  late final TextEditingController _colsCtrl;
  late final TextEditingController _minesCtrl;

  @override
  void initState() {
    super.initState();
    _rows = widget.initialRows;
    _cols = widget.initialCols;
    _mines = widget.initialMines;
    _rowsCtrl = TextEditingController(text: '$_rows');
    _colsCtrl = TextEditingController(text: '$_cols');
    _minesCtrl = TextEditingController(text: '$_mines');
  }

  @override
  void dispose() {
    _rowsCtrl.dispose();
    _colsCtrl.dispose();
    _minesCtrl.dispose();
    super.dispose();
  }

  int get _maxMines {
    final ratio = widget.variant == MinesweeperVariant.classic ? 0.32 : 0.44;
    return ((_rows * _cols) * ratio).floor().clamp(5, 300);
  }

  void _setRows(int v) {
    final clamped = v.clamp(6, 30);
    setState(() {
      _rows = clamped;
      if (_mines > _maxMines) {
        _mines = _maxMines;
        _syncCtrl(_minesCtrl, _mines);
      }
      _syncCtrl(_rowsCtrl, _rows);
    });
  }

  void _setCols(int v) {
    final clamped = v.clamp(6, 30);
    setState(() {
      _cols = clamped;
      if (_mines > _maxMines) {
        _mines = _maxMines;
        _syncCtrl(_minesCtrl, _mines);
      }
      _syncCtrl(_colsCtrl, _cols);
    });
  }

  void _setMines(int v) {
    final clamped = v.clamp(5, _maxMines);
    setState(() {
      _mines = clamped;
      _syncCtrl(_minesCtrl, _mines);
    });
  }

  void _syncCtrl(TextEditingController ctrl, int val) {
    final text = '$val';
    if (ctrl.text != text) {
      ctrl.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final densityPct = ((_mines / (_rows * _cols)) * 100).toStringAsFixed(1);

    return Dialog(
      backgroundColor: cs.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(color: cs.onSurface.withValues(alpha: 0.35), width: 1.2),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Crisp Swiss header bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              border: Border(bottom: BorderSide(color: cs.outlineVariant)),
            ),
            child: Row(
              children: [
                Text(
                  '自定义 · ${widget.variant.label}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: cs.outlineVariant),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    '雷密 $densityPct%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              children: [
                _HardSliderInputRow(
                  label: '行数',
                  value: _rows,
                  min: 6,
                  max: 30,
                  controller: _rowsCtrl,
                  onChanged: _setRows,
                ),
                const SizedBox(height: 10),
                _HardSliderInputRow(
                  label: '列数',
                  value: _cols,
                  min: 6,
                  max: 30,
                  controller: _colsCtrl,
                  onChanged: _setCols,
                ),
                const SizedBox(height: 10),
                _HardSliderInputRow(
                  label: '雷数',
                  value: _mines,
                  min: 5,
                  max: _maxMines,
                  controller: _minesCtrl,
                  onChanged: _setMines,
                ),
              ],
            ),
          ),

          // Hard-edged bottom action strip
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        HapticService.light();
                        Navigator.of(context).pop(
                          MinesweeperConfig.custom(
                            rows: _rows,
                            cols: _cols,
                            mines: _mines,
                            variant: widget.variant,
                          ),
                        );
                      },
                      child: Container(
                        color: cs.primary,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: Center(
                          child: Text(
                            '开始对局',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: cs.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HardSliderInputRow extends StatelessWidget {
  const _HardSliderInputRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.controller,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final TextEditingController controller;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        SizedBox(
          width: 38,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max > min ? max - min : 1,
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 54,
          height: 34,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: cs.onSurface,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 7),
              filled: true,
              fillColor: cs.surfaceContainerLow,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(2),
                borderSide: BorderSide(color: cs.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(2),
                borderSide: BorderSide(color: cs.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(2),
                borderSide: BorderSide(color: cs.primary, width: 1.5),
              ),
            ),
            onSubmitted: (txt) {
              final parsed = int.tryParse(txt);
              if (parsed != null) onChanged(parsed);
            },
            onChanged: (txt) {
              final parsed = int.tryParse(txt);
              if (parsed != null && parsed >= min && parsed <= max) {
                onChanged(parsed);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _VariantTab extends StatelessWidget {
  const _VariantTab({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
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
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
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
            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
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
                    '${config.sizeText} · $densityPct%',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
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
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                  if (record.bestThreeBvPerSec != null)
                    Text(
                      '${record.bestThreeBvPerSec!.toStringAsFixed(2)} 3BV/s',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
