import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'tilelink_engine.dart';

class TileLinkScreen extends StatefulWidget {
  const TileLinkScreen({super.key, required this.config});

  final TileLinkConfig config;

  @override
  State<TileLinkScreen> createState() => _TileLinkScreenState();
}

class _TileLinkScreenState extends State<TileLinkScreen> {
  late TileLinkEngine _engine;
  Timer? _clockTimer;
  Timer? _pathClearTimer;
  int _elapsedSeconds = 0;
  int _remainingSeconds = 0;
  bool _isTimeUp = false;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clockTimer?.cancel();
    _pathClearTimer?.cancel();
    _engine = TileLinkEngine(widget.config);
    _elapsedSeconds = 0;
    _remainingSeconds = widget.config.timeLimitSeconds;
    _isTimeUp = false;

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _engine.isWon || _isTimeUp) return;
      setState(() {
        _elapsedSeconds++;
        if (widget.config.variant == TileLinkVariant.timed) {
          _remainingSeconds--;
          if (_remainingSeconds <= 0) {
            _remainingSeconds = 0;
            _isTimeUp = true;
            _clockTimer?.cancel();
            HapticService.heavy();
            _showTimeUpDialog();
          }
        }
      });
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pathClearTimer?.cancel();
    super.dispose();
  }

  Future<void> _onTapBoard(Offset localPos, Size canvasSize) async {
    if (_isTimeUp || _engine.isWon) return;
    final pCols = widget.config.cols + 2;
    final pRows = widget.config.rows + 2;
    final cw = canvasSize.width / pCols;
    final ch = canvasSize.height / pRows;

    final c = (localPos.dx / cw).floor() - 1;
    final r = (localPos.dy / ch).floor() - 1;

    final matched = _engine.tapCell(r, c);
    if (matched) {
      HapticService.light();
      if (widget.config.variant == TileLinkVariant.timed) {
        _remainingSeconds = math.min(
          widget.config.timeLimitSeconds,
          _remainingSeconds + 2,
        );
      }
      _pathClearTimer?.cancel();
      _pathClearTimer = Timer(const Duration(milliseconds: 220), () {
        if (!mounted) return;
        setState(() => _engine.lastPath = null);
      });
      if (_engine.wasAutoShuffled && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('当前无可连方块，已自动重排'),
            duration: Duration(milliseconds: 1200),
          ),
        );
      }
    } else if (_engine.selected != null) {
      HapticService.selection();
    }
    setState(() {});

    if (_engine.isWon) {
      HapticService.medium();
      _clockTimer?.cancel();
      final outcome = await StorageService.instance.recordWin(
        widget.config.recordKey,
        _elapsedSeconds,
      );
      final tier = widget.config.symbolTypes >= 12
          ? 3
          : widget.config.symbolTypes >= 10
              ? 2
              : 1;
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: '连连看',
        difficultyLabel: '${widget.config.variant.label} · ${widget.config.label}',
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        coinsEarned: earned,
        onNewGame: _startNew,
      );
    }
  }

  Future<void> _showTimeUpDialog() async {
    await StorageService.instance.recordLoss(widget.config.recordKey);
    if (!mounted) return;
    final cs = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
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
                '时间到',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '剩余 ${_engine.remainingTiles} 个方块未消除，再挑战一次吧！',
                style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).pop();
                    },
                    child: const Text('返回'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _startNew();
                    },
                    child: const Text('再来一局'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'TILE LINK',
      title: '连连看',
      subtitle: '配对消除规则与模式说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '依次点击两个相同的几何图案方块；只要它们之间能用一条不超过 2 次转弯（最多 3 段直线）且不经过其他方块的折线连通，即可消除。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '自动重排与限时奖励',
          body: '当场上没有可消除的配对时会自动洗牌重排；限时模式下，每成功连消一对都会补充 2 秒时间。',
        ),
      ],
      algorithmSubtitle: '外扩边界广度优先搜索（≤2 折弯路径）',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '外扩 1 格边界 + 状态空间 BFS',
          body: '将棋盘外围补齐一圈虚拟空格，以 (行, 列, 当前方向) 为状态节点、转弯次数 ≤ 2 为剪枝条件做广度优先搜索，即可精确求出最短折弯连线并用于闪现动画。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(widget.config.recordKey);
    final isTimed = widget.config.variant == TileLinkVariant.timed;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: _elapsedSeconds < 2 || _engine.isWon,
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
            const Flexible(child: Text('连连看', overflow: TextOverflow.ellipsis)),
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
            tooltip: '手动重排',
            onPressed: () {
              HapticService.selection();
              setState(() => _engine.shuffleRemaining());
            },
            icon: const Icon(Icons.shuffle_rounded, size: 20),
          ),
          IconButton(
            tooltip: '重开',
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
                _Hud(
                  label: isTimed ? 'LEFT TIME' : 'TIME',
                  value: formatDuration(
                    isTimed ? _remainingSeconds : _elapsedSeconds,
                  ),
                  valueColor: (isTimed && _remainingSeconds <= 15)
                      ? cs.error
                      : cs.onSurface,
                ),
                _Sep(color: cs.outlineVariant),
                _Hud(label: 'TILES', value: '${_engine.remainingTiles}'),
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
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: Container(
                color: bc.boardBackground,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(6),
                child: AspectRatio(
                  aspectRatio:
                      (widget.config.cols + 2) / (widget.config.rows + 2),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size =
                          Size(constraints.maxWidth, constraints.maxHeight);
                      return GestureDetector(
                        onTapUp: (d) => _onTapBoard(d.localPosition, size),
                        child: CustomPaint(
                          size: size,
                          painter: _TileLinkPainter(
                            engine: _engine,
                            boardColors: bc,
                            accent: cs.primary,
                            ink: cs.onSurface,
                            isDark: isDark,
                          ),
                        ),
                      );
                    },
                  ),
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

class _TileLinkPainter extends CustomPainter {
  _TileLinkPainter({
    required this.engine,
    required this.boardColors,
    required this.accent,
    required this.ink,
    required this.isDark,
  });

  final TileLinkEngine engine;
  final BoardColors boardColors;
  final Color accent;
  final Color ink;
  final bool isDark;

  static const _lightColors = [
    Color(0xFF1D4ED8),
    Color(0xFFDC2626),
    Color(0xFF15803D),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0F766E),
  ];

  static const _darkColors = [
    Color(0xFF60A5FA),
    Color(0xFFF87171),
    Color(0xFF4ADE80),
    Color(0xFFFBBF24),
    Color(0xFFA78BFA),
    Color(0xFF2DD4BF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final pRows = engine.config.rows + 2;
    final pCols = engine.config.cols + 2;
    final cw = size.width / pCols;
    final ch = size.height / pRows;
    final colors = isDark ? _darkColors : _lightColors;

    // Inner board frame
    canvas.drawRect(
      Rect.fromLTWH(cw, ch, engine.config.cols * cw, engine.config.rows * ch),
      Paint()..color = boardColors.cellRevealed,
    );

    // Draw tiles
    for (var r = 0; r < engine.config.rows; r++) {
      for (var c = 0; c < engine.config.cols; c++) {
        final sym = engine.grid[engine.indexOf(r, c)];
        if (sym < 0) continue;

        final isSel = engine.selected == (r, c);
        final rect = Rect.fromLTWH(
          (c + 1) * cw + 1.5,
          (r + 1) * ch + 1.5,
          cw - 3.0,
          ch - 3.0,
        );
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3.0));

        canvas.drawRRect(
          rrect,
          Paint()
            ..color = isSel
                ? accent.withValues(alpha: 0.18)
                : boardColors.cellHidden.withValues(alpha: 0.65),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = isSel ? accent : boardColors.cellHiddenBorder
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSel ? 2.0 : 1.0,
        );

        _drawSymbol(
          canvas,
          rect.center,
          math.min(cw, ch) * 0.27,
          sym,
          colors[sym % colors.length],
        );
      }
    }

    // Draw flashing link path
    final pathPts = engine.lastPath;
    if (pathPts != null && pathPts.length >= 2) {
      final path = Path()
        ..moveTo((pathPts[0].$2 + 0.5) * cw, (pathPts[0].$1 + 0.5) * ch);
      for (var i = 1; i < pathPts.length; i++) {
        path.lineTo((pathPts[i].$2 + 0.5) * cw, (pathPts[i].$1 + 0.5) * ch);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.square
          ..strokeJoin = StrokeJoin.miter,
      );
    }
  }

  /// 12 distinct crisp Swiss geometric symbols.
  void _drawSymbol(
    Canvas canvas,
    Offset c,
    double r,
    int sym,
    Color color,
  ) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    switch (sym % 12) {
      case 0: // Solid circle
        canvas.drawCircle(c, r, fill);
      case 1: // Hollow ring
        canvas.drawCircle(c, r, stroke);
      case 2: // Solid square
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.75, height: r * 1.75),
          fill,
        );
      case 3: // Hollow square
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.75, height: r * 1.75),
          stroke,
        );
      case 4: // Up triangle (solid)
        final p = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * 0.85)
          ..lineTo(c.dx - r, c.dy + r * 0.85)
          ..close();
        canvas.drawPath(p, fill);
      case 5: // Down triangle (hollow)
        final p = Path()
          ..moveTo(c.dx, c.dy + r)
          ..lineTo(c.dx + r, c.dy - r * 0.85)
          ..lineTo(c.dx - r, c.dy - r * 0.85)
          ..close();
        canvas.drawPath(p, stroke);
      case 6: // Diamond (solid)
        final p = Path()
          ..moveTo(c.dx, c.dy - r * 1.1)
          ..lineTo(c.dx + r * 1.0, c.dy)
          ..lineTo(c.dx, c.dy + r * 1.1)
          ..lineTo(c.dx - r * 1.0, c.dy)
          ..close();
        canvas.drawPath(p, fill);
      case 7: // Plus cross
        canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), stroke);
        canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), stroke);
      case 8: // X cross
        final d = r * 0.82;
        canvas.drawLine(
          Offset(c.dx - d, c.dy - d),
          Offset(c.dx + d, c.dy + d),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx + d, c.dy - d),
          Offset(c.dx - d, c.dy + d),
          stroke,
        );
      case 9: // Bullseye (ring + center dot)
        canvas.drawCircle(c, r, stroke);
        canvas.drawCircle(c, r * 0.42, fill);
      case 10: // Parallel bars =
        canvas.drawLine(
          Offset(c.dx - r, c.dy - r * 0.45),
          Offset(c.dx + r, c.dy - r * 0.45),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx - r, c.dy + r * 0.45),
          Offset(c.dx + r, c.dy + r * 0.45),
          stroke,
        );
      case 11: // Half-filled square
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.75, height: r * 1.75),
          stroke,
        );
        canvas.drawRect(
          Rect.fromLTWH(c.dx - r * 0.875, c.dy - r * 0.875, r * 0.875, r * 1.75),
          fill,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _TileLinkPainter oldDelegate) => true;
}

class _Hud extends StatelessWidget {
  const _Hud({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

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
            color: valueColor ?? cs.onSurface,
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
