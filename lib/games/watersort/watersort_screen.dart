import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'watersort_engine.dart';

class WaterSortScreen extends StatefulWidget {
  const WaterSortScreen({super.key, required this.config});

  final WaterSortConfig config;

  @override
  State<WaterSortScreen> createState() => _WaterSortScreenState();
}

class _WaterSortScreenState extends State<WaterSortScreen> {
  late WaterSortGameState _game;
  Timer? _clockTimer;
  int _elapsedSeconds = 0;

  static const _lightPalette = [
    Color(0xFF2563EB), // Cobalt
    Color(0xFFDC2626), // Swiss Red
    Color(0xFF16A34A), // Pine
    Color(0xFFD97706), // Amber
    Color(0xFF7C3AED), // Violet
    Color(0xFF0D9488), // Teal
    Color(0xFFDB2777), // Rose
    Color(0xFF4F46E5), // Indigo
    Color(0xFF65A30D), // Lime
    Color(0xFFEA580C), // Orange
  ];

  static const _darkPalette = [
    Color(0xFF60A5FA),
    Color(0xFFF87171),
    Color(0xFF4ADE80),
    Color(0xFFFBBF24),
    Color(0xFFA78BFA),
    Color(0xFF2DD4BF),
    Color(0xFFF472B6),
    Color(0xFF818CF8),
    Color(0xFFA3E635),
    Color(0xFFFB923C),
  ];

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clockTimer?.cancel();
    _game = generateWaterSortPuzzle(widget.config);
    _elapsedSeconds = 0;
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _game.isWon) return;
      setState(() => _elapsedSeconds++);
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _onTapTube(int idx) async {
    final poured = _game.tapTube(idx);
    if (poured > 0) {
      HapticService.light();
    } else if (_game.selectedTube != null) {
      HapticService.selection();
    }
    setState(() {});

    if (_game.isWon) {
      HapticService.medium();
      _clockTimer?.cancel();
      final outcome = await StorageService.instance.recordWin(
        widget.config.recordKey,
        _elapsedSeconds,
      );
      final tier = (widget.config.colorCount >= 10
              ? 3
              : widget.config.colorCount >= 6
                  ? 2
                  : 1) +
          (widget.config.variant == WaterSortVariant.mystery ? 1 : 0);
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: '分色试管',
        difficultyLabel: '${widget.config.variant.label} · ${widget.config.label}',
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '倒水步数',
        extraMetricValue: '${_game.moves}',
        coinsEarned: earned,
        onNewGame: _startNew,
      );
    }
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'WATER SORT',
      title: '分色试管',
      subtitle: '倒水规则与盲盒说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '先轻点源试管（试管微微抬起），再轻点目标试管，即可将顶部同色液体倒入空管或顶部颜色相同的试管中。当所有非空试管均只剩单一纯色即通关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '盲盒模式',
          body: '盲盒模式下，试管下方的液体初始为未知状态（显示 ?），只有将上层液体倒走后才会逐层揭晓颜色。',
        ),
      ],
      algorithmSubtitle: '双空管缓冲拓扑 + 栈式状态回溯',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '双空管保证可解性',
          body: '每局均配备 2 根空试管作为中转缓冲，保证均衡分配的 N 色 4 层状态可经由有限步分拣归位，并支持完整的无限步撤销栈。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(widget.config.recordKey);
    final palette = Theme.of(context).brightness == Brightness.dark
        ? _darkPalette
        : _lightPalette;

    final total = _game.tubes.length;
    final topRowCount = (total / 2).ceil();
    final topIndices = List<int>.generate(topRowCount, (i) => i);
    final bottomIndices = List<int>.generate(
      total - topRowCount,
      (i) => topRowCount + i,
    );

    Widget buildRow(List<int> indices) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final idx in indices)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _TubeWidget(
                layers: _game.tubes[idx],
                revealedFrom: _game.revealedDepth[idx],
                selected: _game.selectedTube == idx,
                completed: _game.isTubeComplete(idx),
                palette: palette,
                onTap: () => _onTapTube(idx),
              ),
            ),
        ],
      );
    }

    return PopScope(
      canPop: _game.moves == 0 || _game.isWon,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showExitConfirmDialog(context);
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Flexible(
              child: Text('分色试管', overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                widget.config.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '玩法说明',
            onPressed: _openGuideSheet,
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
          IconButton(
            tooltip: '撤销',
            onPressed: _game.canUndo
                ? () {
                    HapticService.selection();
                    setState(() => _game.undo());
                  }
                : null,
            icon: const Icon(Icons.undo_rounded, size: 21),
          ),
          IconButton(
            tooltip: '新局',
            onPressed: () {
              HapticService.light();
              _startNew();
            },
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.symmetric(
                horizontal: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              children: [
                _Hud(label: 'MOVES', value: '${_game.moves}', accent: true),
                _Sep(color: cs.outlineVariant),
                _Hud(label: 'TIME', value: formatDuration(_elapsedSeconds)),
                _Sep(color: cs.outlineVariant),
                _Hud(
                  label: 'BEST',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: bc.boardBackground,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    buildRow(topIndices),
                    const SizedBox(height: 30),
                    buildRow(bottomIndices),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _TubeWidget extends StatelessWidget {
  const _TubeWidget({
    required this.layers,
    required this.revealedFrom,
    required this.selected,
    required this.completed,
    required this.palette,
    required this.onTap,
  });

  final List<int> layers;
  final int revealedFrom;
  final bool selected;
  final bool completed;
  final List<Color> palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const width = 50.0;
    const height = 148.0;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, selected ? -14 : 0, 0),
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: cs.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(3),
            bottom: Radius.circular(14),
          ),
          border: Border.all(
            color: selected
                ? cs.primary
                : completed
                    ? cs.primary.withValues(alpha: 0.7)
                    : cs.onSurface.withValues(alpha: 0.45),
            width: selected ? 2.2 : 1.5,
          ),
        ),
        padding: const EdgeInsets.all(3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var i = WaterSortConfig.capacity - 1; i >= 0; i--)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: i < layers.length
                      ? _LayerBlock(
                          color: i < revealedFrom
                              ? cs.surfaceContainerHigh
                              : palette[layers[i] % palette.length],
                          hidden: i < revealedFrom,
                          isBottom: i == 0,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LayerBlock extends StatelessWidget {
  const _LayerBlock({
    required this.color,
    required this.hidden,
    required this.isBottom,
  });

  final Color color;
  final bool hidden;
  final bool isBottom;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.vertical(
          top: const Radius.circular(2),
          bottom: Radius.circular(isBottom ? 10 : 2),
        ),
      ),
      child: hidden
          ? Text(
              '?',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: cs.onSurfaceVariant,
              ),
            )
          : null,
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: cs.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: accent ? cs.primary : cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: color,
      );
}
