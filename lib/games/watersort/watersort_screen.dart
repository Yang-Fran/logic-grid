import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'watersort_engine.dart';
import 'watersort_prefs.dart';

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

  // High-contrast 10-color palette separated across hue, lightness, and chroma
  // (Red, Cobalt, Gold, Pine, Violet, Cyan, Tangerine, Sakura Pink, Espresso, Slate).
  static const _lightPalette = [
    Color(0xFFD92626), // 0 Crimson
    Color(0xFF1D5FD6), // 1 Cobalt
    Color(0xFFEAB308), // 2 Sunflower Gold
    Color(0xFF15803D), // 3 Deep Pine
    Color(0xFF7E22CE), // 4 Royal Violet
    Color(0xFF06B6D4), // 5 Ice Cyan
    Color(0xFFEA580C), // 6 Tangerine
    Color(0xFFF472B6), // 7 Sakura Pink
    Color(0xFF78350F), // 8 Espresso Brown
    Color(0xFF475569), // 9 Cool Slate
  ];

  static const _darkPalette = [
    Color(0xFFF04444), // 0 Crimson
    Color(0xFF4C8BFF), // 1 Cobalt
    Color(0xFFFACC15), // 2 Sunflower Gold
    Color(0xFF22C55E), // 3 Emerald
    Color(0xFFA855F7), // 4 Royal Violet
    Color(0xFF22D3EE), // 5 Ice Cyan
    Color(0xFFFB923C), // 6 Tangerine
    Color(0xFFF9A8D4), // 7 Sakura Pink
    Color(0xFFB45309), // 8 Espresso Brown
    Color(0xFF94A3B8), // 9 Cool Slate
  ];

  @override
  void initState() {
    super.initState();
    WaterSortPrefs.instance.ensureLoaded();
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

  void _showToast(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1800),
      ),
    );
  }

  Future<void> _borrowMiniTube() async {
    if (!_game.canBorrowMiniTube) return;
    final cost = _game.nextMiniTubeCost!;
    if (!CurrencyService.instance.canAfford(cost)) {
      HapticService.light();
      _showToast(
        '灵感点不足：需要 $cost ◆，当前余额 ${CurrencyService.instance.balance} ◆',
      );
      return;
    }

    final paid = await CurrencyService.instance.spend(cost);
    if (!paid) {
      HapticService.light();
      _showToast(
        '灵感点不足：需要 $cost ◆，当前余额 ${CurrencyService.instance.balance} ◆',
      );
      return;
    }

    final isFirst = _game.miniTubeBorrows == 0;
    _game.applyMiniTubeBorrow();
    HapticService.medium();
    if (!mounted) return;
    setState(() {});
    _showToast(
      isFirst
          ? '已借用 1 格临时小容器（-$cost ◆）'
          : '临时小容器已扩容至 2 格（-$cost ◆）',
    );
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'WATER SORT',
      title: '分色试管',
      subtitle: '倒水规则、盲盒模式与小容器道具',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '先轻点源试管（试管微微抬起），再轻点目标试管，即可将顶部同色液体倒入空管或顶部颜色相同的试管中。当所有非空试管均只剩单一纯色且装满 4 格即通关。每种颜色均配有独立几何辨色徽记，可在中枢页「局内偏好」中按需开关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '盲盒模式',
          body: '盲盒模式下，试管下方的液体初始为未知状态（显示 ?），只有将上层液体倒走后才会逐层揭晓颜色。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '临时小容器（灵感点 ◆）',
          body: '陷入僵局时可在底部操作栏借用临时迷你缓冲管，每局最多 2 次：第 1 次消耗 2 ◆ 新增 1 根 1 格小容器，第 2 次消耗 4 ◆ 将其扩容至 2 格。常规撤销永久免费，且撤销倒水时已激活的小容器会保持存在。',
        ),
      ],
      algorithmSubtitle: '双空管缓冲拓扑 + 独立容量与栈式回溯',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '双空管保证可解性',
          body: '每局均配备 2 根标准 4 格空试管作为中转缓冲，保证均衡分配的 N 色 4 层状态可经由有限步分拣归位。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '独立容量与无损撤销栈',
          body: '引擎为每根试管维护独立容量（标准管 4 格、临时缓冲管 1 或 2 格）。倒水与通关判定均按单管容量执行，撤销回溯时自动保留已购小容器，不重复扣费。',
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

    Widget buildRow(List<int> indices, bool showSymbols) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final idx in indices)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _TubeWidget(
                layers: _game.tubes[idx],
                capacity: _game.capacityOf(idx),
                isMini: _game.isMiniTube(idx),
                revealedFrom: _game.revealedDepth[idx],
                selected: _game.selectedTube == idx,
                completed: _game.isTubeComplete(idx),
                palette: palette,
                showSymbols: showSymbols,
                onTap: () => _onTapTube(idx),
              ),
            ),
        ],
      );
    }

    return PopScope(
      canPop: (_game.moves == 0 && _game.miniTubeBorrows == 0) || _game.isWon,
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
                const Spacer(),
                ValueListenableBuilder<int>(
                  valueListenable: CurrencyService.instance.balanceNotifier,
                  builder: (_, balance, _) => _Hud(
                    label: '灵感点',
                    value: '$balance ◆',
                    accent: true,
                    alignEnd: true,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: bc.boardBackground,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
              child: ValueListenableBuilder<bool>(
                valueListenable: WaterSortPrefs.instance.showColorSymbolsNotifier,
                builder: (_, showSymbols, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      buildRow(topIndices, showSymbols),
                      const SizedBox(height: 30),
                      buildRow(bottomIndices, showSymbols),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _buildBottomBar(cs),
        ],
      ),
      ),
    );
  }

  Widget _buildBottomBar(ColorScheme cs) {
    final nextCost = _game.nextMiniTubeCost;
    final borrows = _game.miniTubeBorrows;
    final maxBorrows = WaterSortGameState.maxMiniTubeBorrows;
    final canBorrow = _game.canBorrowMiniTube;

    final statusText = borrows == 0
        ? '临时小容器 · 本局可借用 $maxBorrows 次'
        : borrows == 1
            ? '迷你缓冲管 1 格 · 可扩容至 2 格'
            : '迷你缓冲管已达上限（2 格）';

    final buttonLabel = borrows == 0
        ? '+ 小容器 ($nextCost◆)'
        : borrows == 1
            ? '+ 扩容至2格 ($nextCost◆)'
            : '已达上限 ($borrows/$maxBorrows)';

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: cs.outlineVariant, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: ValueListenableBuilder<int>(
            valueListenable: CurrencyService.instance.balanceNotifier,
            builder: (_, balance, _) {
              final affordable =
                  nextCost == null || balance >= nextCost;
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '临时缓冲',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          statusText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: canBorrow
                        ? (affordable
                            ? cs.primary.withValues(alpha: 0.12)
                            : cs.surfaceContainerHigh)
                        : cs.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(3),
                      side: BorderSide(
                        color: canBorrow && affordable
                            ? cs.primary
                            : cs.outlineVariant,
                        width: canBorrow && affordable ? 1.4 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(3),
                      onTap: canBorrow ? _borrowMiniTube : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: Text(
                          buttonLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: canBorrow
                                ? (affordable
                                    ? cs.primary
                                    : cs.onSurfaceVariant)
                                : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TubeWidget extends StatelessWidget {
  const _TubeWidget({
    required this.layers,
    required this.capacity,
    required this.isMini,
    required this.revealedFrom,
    required this.selected,
    required this.completed,
    required this.palette,
    required this.showSymbols,
    required this.onTap,
  });

  final List<int> layers;
  final int capacity;
  final bool isMini;
  final int revealedFrom;
  final bool selected;
  final bool completed;
  final List<Color> palette;
  final bool showSymbols;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const width = 50.0;
    final height = isMini ? (capacity * 36.0 + 10.0) : 148.0;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, selected ? -14 : 0, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMini) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.1),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '缓冲·$capacity格',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: cs.primary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              width: width,
              height: height,
              decoration: BoxDecoration(
                color: isMini
                    ? cs.primary.withValues(alpha: 0.04)
                    : cs.surfaceContainerLowest,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(3),
                  bottom: Radius.circular(14),
                ),
                border: Border.all(
                  color: selected
                      ? cs.primary
                      : isMini
                          ? cs.primary.withValues(alpha: 0.65)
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
                  for (var i = capacity - 1; i >= 0; i--)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: i < layers.length
                            ? _LayerBlock(
                                colorIndex: layers[i],
                                color: i < revealedFrom
                                    ? cs.surfaceContainerHigh
                                    : palette[layers[i] % palette.length],
                                hidden: i < revealedFrom,
                                showSymbol: showSymbols,
                                isBottom: i == 0,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                ],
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
    required this.colorIndex,
    required this.color,
    required this.hidden,
    required this.showSymbol,
    required this.isBottom,
  });

  final int colorIndex;
  final Color color;
  final bool hidden;
  final bool showSymbol;
  final bool isBottom;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final symbolColor = color.computeLuminance() > 0.42
        ? const Color(0xCC111827)
        : const Color(0xEBFFFFFF);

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
          : showSymbol
              ? CustomPaint(
                  size: const Size(12, 12),
                  painter: _ColorSymbolPainter(
                    index: colorIndex % 10,
                    color: symbolColor,
                  ),
                )
              : null,
    );
  }
}

/// Swiss minimalist geometric color-distinction emblem drawn centered inside
/// each liquid layer (10 distinct shapes for 10 palette colors).
class _ColorSymbolPainter extends CustomPainter {
  const _ColorSymbolPainter({required this.index, required this.color});

  final int index;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = math.min(size.width, size.height) * 0.44;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..isAntiAlias = true;

    switch (index) {
      case 0: // Solid circle
        canvas.drawCircle(Offset(cx, cy), r * 0.88, fill);
      case 1: // Solid square
        final s = r * 1.48;
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, cy), width: s, height: s),
          fill,
        );
      case 2: // Solid upward triangle
        final p = Path()
          ..moveTo(cx, cy - r * 1.02)
          ..lineTo(cx + r * 0.98, cy + r * 0.82)
          ..lineTo(cx - r * 0.98, cy + r * 0.82)
          ..close();
        canvas.drawPath(p, fill);
      case 3: // Solid diamond
        final p = Path()
          ..moveTo(cx, cy - r * 1.05)
          ..lineTo(cx + r * 0.95, cy)
          ..lineTo(cx, cy + r * 1.05)
          ..lineTo(cx - r * 0.95, cy)
          ..close();
        canvas.drawPath(p, fill);
      case 4: // Swiss cross (+)
        final arm = r * 0.95;
        canvas.drawLine(Offset(cx - arm, cy), Offset(cx + arm, cy), stroke);
        canvas.drawLine(Offset(cx, cy - arm), Offset(cx, cy + arm), stroke);
      case 5: // Hollow ring (O)
        canvas.drawCircle(Offset(cx, cy), r * 0.86, stroke);
      case 6: // Double horizontal bars (=)
        final w = r * 0.95;
        final dy = r * 0.44;
        canvas.drawLine(Offset(cx - w, cy - dy), Offset(cx + w, cy - dy), stroke);
        canvas.drawLine(Offset(cx - w, cy + dy), Offset(cx + w, cy + dy), stroke);
      case 7: // Diagonal cross (X)
        final d = r * 0.78;
        canvas.drawLine(Offset(cx - d, cy - d), Offset(cx + d, cy + d), stroke);
        canvas.drawLine(Offset(cx + d, cy - d), Offset(cx - d, cy + d), stroke);
      case 8: // Hollow hexagon
        final p = Path();
        for (var i = 0; i < 6; i++) {
          final a = math.pi / 3 * i - math.pi / 6;
          final x = cx + r * 0.95 * math.cos(a);
          final y = cy + r * 0.95 * math.sin(a);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        canvas.drawPath(p, stroke);
      default: // 9: 4-point star
        final outer = r * 1.08;
        final inner = r * 0.36;
        final p = Path();
        for (var i = 0; i < 8; i++) {
          final rad = i.isEven ? outer : inner;
          final a = math.pi / 4 * i - math.pi / 2;
          final x = cx + rad * math.cos(a);
          final y = cy + rad * math.sin(a);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        canvas.drawPath(p, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _ColorSymbolPainter oldDelegate) =>
      oldDelegate.index != index || oldDelegate.color != color;
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.label,
    required this.value,
    this.accent = false,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool accent;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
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
