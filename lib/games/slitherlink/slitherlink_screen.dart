import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import '../../widgets/zoomable_board.dart';
import 'slitherlink_engine.dart';

class SlitherlinkScreen extends StatefulWidget {
  const SlitherlinkScreen({
    super.key,
    this.initialConfig,
    this.resumeSaved = false,
  });

  final SlitherlinkConfig? initialConfig;
  final bool resumeSaved;

  @override
  State<SlitherlinkScreen> createState() => _SlitherlinkScreenState();
}

class _SlitherlinkScreenState extends State<SlitherlinkScreen> {
  static const String _saveKey = 'slitherlink';
  static const double _cellSize = 46.0;
  static const double _boardPad = 24.0;
  static const Duration _longPressDuration = Duration(milliseconds: 260);

  late SlitherlinkConfig _config;
  SlitherlinkGameState? _game;
  bool _generating = true;
  late SlitherTool _tool;
  bool _usedUndo = false;
  bool _winRecorded = false;

  Timer? _clockTimer;
  int _elapsedSeconds = 0;
  Timer? _longPressTimer;
  EdgeRef? _longPressEdge;

  final ZoomableBoardController _viewportController =
      ZoomableBoardController(padding: 6.0);

  @override
  void initState() {
    super.initState();
    final savedMode = StorageService.instance.loadSlitherInputMode();
    _tool = savedMode == 'cross' ? SlitherTool.cross : SlitherTool.line;
    if (widget.resumeSaved && _tryRestoreSave()) {
      _generating = false;
      if (_game != null && !_game!.isWon) _startClock();
    } else {
      _config = widget.initialConfig ?? SlitherlinkConfig.size7;
      _loadNewPuzzle(_config);
    }
  }

  bool _tryRestoreSave() {
    final data = StorageService.instance.loadSave(_saveKey);
    if (data == null) return false;
    try {
      _config =
          SlitherlinkConfig.fromJson(data['config'] as Map<String, dynamic>);
      _game =
          SlitherlinkGameState.fromJson(data['game'] as Map<String, dynamic>);
      _elapsedSeconds = (data['elapsedSeconds'] as int?) ?? 0;
      _usedUndo = (data['usedUndo'] as bool?) ?? false;
      return !_game!.isWon;
    } catch (_) {
      return false;
    }
  }

  void _persistGame() {
    final game = _game;
    if (game == null) return;
    if (!game.isWon && !_winRecorded && game.hasAnyMarks) {
      StorageService.instance.writeSave(_saveKey, {
        'config': _config.toJson(),
        'game': game.toJson(),
        'elapsedSeconds': _elapsedSeconds,
        'usedUndo': _usedUndo,
      });
    } else {
      StorageService.instance.clearSave(_saveKey);
    }
  }

  @override
  void dispose() {
    _persistGame();
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    _viewportController.dispose();
    super.dispose();
  }

  Future<void> _loadNewPuzzle(SlitherlinkConfig config) async {
    _clockTimer?.cancel();
    StorageService.instance.clearSave(_saveKey);
    setState(() {
      _config = config;
      _generating = true;
      _elapsedSeconds = 0;
      _usedUndo = false;
      _winRecorded = false;
    });

    final puzzle = await generateSlitherlinkAsync(config);
    if (!mounted || _config != config) return;

    setState(() {
      _game = SlitherlinkGameState(puzzle);
      _generating = false;
    });
    _startClock();
    _persistGame();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewportController.fitToViewport();
    });
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_game != null && !_game!.isWon) {
        setState(() => _elapsedSeconds++);
      } else {
        _clockTimer?.cancel();
      }
    });
  }

  /// Finds the nearest grid edge to [contentPoint] within magnetic snap radius.
  EdgeRef? _edgeAt(Offset contentPoint, SlitherlinkPuzzle p) {
    final gx = (contentPoint.dx - _boardPad) / _cellSize;
    final gy = (contentPoint.dy - _boardPad) / _cellSize;

    final nearestRow = gy.round();
    final nearestCol = gx.round();
    final distToH = (gy - nearestRow).abs();
    final distToV = (gx - nearestCol).abs();

    const snap = 0.36;
    if (distToH <= distToV && distToH <= snap) {
      final c = gx.floor();
      // Avoid triggering right on a vertex corner
      final segPos = gx - c;
      if (nearestRow >= 0 &&
          nearestRow <= p.rows &&
          c >= 0 &&
          c < p.cols &&
          segPos > 0.14 &&
          segPos < 0.86) {
        return EdgeRef(isHorizontal: true, r: nearestRow, c: c);
      }
    } else if (distToV <= snap) {
      final r = gy.floor();
      final segPos = gy - r;
      if (nearestCol >= 0 &&
          nearestCol <= p.cols &&
          r >= 0 &&
          r < p.rows &&
          segPos > 0.14 &&
          segPos < 0.86) {
        return EdgeRef(isHorizontal: false, r: r, c: nearestCol);
      }
    }
    return null;
  }

  void _onPointerDown(Offset contentPoint, Offset _) {
    final game = _game;
    if (game == null || _generating || game.isWon) return;
    final edge = _edgeAt(contentPoint, game.puzzle);
    if (edge == null) return;

    _longPressTimer?.cancel();
    _longPressEdge = edge;

    if (game.beginStroke(edge, _tool)) {
      HapticService.selection();
    }
    setState(() {});

    _longPressTimer = Timer(_longPressDuration, () {
      if (!mounted || _longPressEdge != edge || !game.isStrokeActive) return;
      final opposite =
          _tool == SlitherTool.line ? SlitherTool.cross : SlitherTool.line;
      game.cancelStroke();
      game.beginStroke(edge, opposite);
      HapticService.medium();
      setState(() {});
    });
  }

  void _onPointerMove(Offset contentPoint, Offset _) {
    final game = _game;
    if (game == null || !game.isStrokeActive) return;
    final edge = _edgeAt(contentPoint, game.puzzle);
    if (edge == null) return;

    if (_longPressEdge != null && edge != _longPressEdge) {
      _longPressTimer?.cancel();
      _longPressEdge = null;
    }

    if (game.continueStroke(edge)) {
      HapticService.selection();
      setState(() {});
    }
  }

  Future<void> _onPointerUp(Offset contentPoint, Offset _) async {
    _longPressTimer?.cancel();
    _longPressEdge = null;
    final game = _game;
    if (game == null || !game.isStrokeActive) return;
    final wasWon = game.isWon;
    game.endStroke();
    _persistGame();
    setState(() {});

    if (!wasWon && game.isWon) {
      HapticService.medium();
      _clockTimer?.cancel();
      if (_winRecorded) return;
      _winRecorded = true;
      final outcome = await StorageService.instance.recordWin(
        _config.recordKey,
        _elapsedSeconds,
        isPerfect: !_usedUndo,
      );
      final cells = _config.rows * _config.cols;
      final tier = cells >= 90 ? 4 : cells >= 60 ? 3 : cells >= 36 ? 2 : 1;
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: '数回',
        difficultyLabel: _config.displayBadge,
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '评价',
        extraMetricValue: _usedUndo ? '通关' : '无撤销完美',
        coinsEarned: earned,
        onNewGame: () => _loadNewPuzzle(_config),
      );
    }
  }

  void _onPointerCancel() {
    _longPressTimer?.cancel();
    _longPressEdge = null;
    final game = _game;
    if (game == null || !game.isStrokeActive) return;
    game.cancelStroke();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(_config.recordKey);
    final game = _game;

    final contentSize = Size(
      _config.cols * _cellSize + _boardPad * 2,
      _config.rows * _cellSize + _boardPad * 2,
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '数回',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _config.displayBadge,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.15,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '清空标记',
            onPressed: game != null && !_generating && game.hasAnyMarks
                ? () {
                    if (game.clearAllMarks()) {
                      HapticService.light();
                      _persistGame();
                      setState(() {});
                    }
                  }
                : null,
            icon: Icon(
              Icons.layers_clear_outlined,
              size: 20,
              color: game != null && !_generating && game.hasAnyMarks
                  ? cs.onSurface
                  : cs.onSurfaceVariant.withValues(alpha: 0.35),
            ),
          ),
          IconButton(
            tooltip: '适配全盘',
            onPressed: () {
              HapticService.selection();
              _viewportController.fitToViewport(forceWholeBoard: true);
            },
            icon: const Icon(Icons.fit_screen_rounded, size: 20),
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
                _HudCell(label: 'TIME', value: formatDuration(_elapsedSeconds)),
                Container(
                  width: 1,
                  height: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: cs.outlineVariant,
                ),
                _HudCell(
                  label: 'BEST',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
                const Spacer(),
                if (game?.isWon ?? false)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '已完成',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: cs.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: bc.boardBackground,
              child: _generating || game == null
                  ? Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text('正在生成唯一回路谜题…'),
                          ],
                        ),
                      ),
                    )
                  : ZoomableBoard(
                      controller: _viewportController,
                      contentSize: contentSize,
                      allowSingleFingerPanWhenZoomed: false,
                      onSinglePointerDown: _onPointerDown,
                      onSinglePointerMove: _onPointerMove,
                      onSinglePointerUp: _onPointerUp,
                      onSinglePointerCancel: _onPointerCancel,
                      child: CustomPaint(
                        size: contentSize,
                        painter: _SlitherlinkPainter(
                          game: game,
                          cellSize: _cellSize,
                          pad: _boardPad,
                          boardColors: bc,
                          errorColor: cs.error,
                        ),
                      ),
                    ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: _tool == SlitherTool.line
                            ? cs.surfaceContainerLow
                            : cs.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(3),
                          side: BorderSide(
                            color: _tool == SlitherTool.line
                                ? cs.outlineVariant
                                : cs.primary,
                            width: _tool == SlitherTool.line ? 1 : 1.5,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(3),
                          onTap: () {
                            HapticService.selection();
                            final next = _tool == SlitherTool.line
                                ? SlitherTool.cross
                                : SlitherTool.line;
                            setState(() => _tool = next);
                            StorageService.instance.saveSlitherInputMode(
                              next == SlitherTool.cross ? 'cross' : 'line',
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.swap_horiz_rounded,
                                  size: 19,
                                  color: _tool == SlitherTool.line
                                      ? cs.primary
                                      : cs.onPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _tool == SlitherTool.line
                                      ? '点按画线 · 长按标 ×'
                                      : '点按标 × · 长按画线',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: _tool == SlitherTool.line
                                        ? cs.onSurface
                                        : cs.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _IconBtn(
                      icon: Icons.undo_rounded,
                      enabled: game?.canUndo ?? false,
                      onTap: () {
                        if (game != null && game.undo()) {
                          HapticService.selection();
                          _usedUndo = true;
                          _persistGame();
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                    _IconBtn(
                      icon: Icons.redo_rounded,
                      enabled: game?.canRedo ?? false,
                      onTap: () {
                        if (game != null && game.redo()) {
                          HapticService.selection();
                          _persistGame();
                          setState(() {});
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlitherlinkPainter extends CustomPainter {
  _SlitherlinkPainter({
    required this.game,
    required this.cellSize,
    required this.pad,
    required this.boardColors,
    required this.errorColor,
  });

  final SlitherlinkGameState game;
  final double cellSize;
  final double pad;
  final BoardColors boardColors;
  final Color errorColor;

  @override
  void paint(Canvas canvas, Size size) {
    final p = game.puzzle;

    // Clean board backdrop
    canvas.drawRect(
      Rect.fromLTWH(
        pad - 8,
        pad - 8,
        p.cols * cellSize + 16,
        p.rows * cellSize + 16,
      ),
      Paint()..color = boardColors.cellRevealed,
    );

    // Subtle guide grid
    final guidePaint = Paint()
      ..color = boardColors.gridMinor.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    for (var r = 0; r <= p.rows; r++) {
      final y = pad + r * cellSize;
      canvas.drawLine(
        Offset(pad, y),
        Offset(pad + p.cols * cellSize, y),
        guidePaint,
      );
    }
    for (var c = 0; c <= p.cols; c++) {
      final x = pad + c * cellSize;
      canvas.drawLine(
        Offset(x, pad),
        Offset(x, pad + p.rows * cellSize),
        guidePaint,
      );
    }

    // Draw clues
    for (var r = 0; r < p.rows; r++) {
      for (var c = 0; c < p.cols; c++) {
        final clue = p.clues[r * p.cols + c];
        if (clue < 0) continue;
        final lines = game.cellLineCount(r, c);
        final color = lines > clue
            ? errorColor
            : lines == clue
                ? boardColors.clueDoneText
                : boardColors.clueText;
        final tp = TextPainter(
          text: TextSpan(
            text: '$clue',
            style: TextStyle(
              color: color,
              fontSize: cellSize * 0.46,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            pad + (c + 0.5) * cellSize - tp.width / 2,
            pad + (r + 0.5) * cellSize - tp.height / 2,
          ),
        );
      }
    }

    // Draw horizontal edges
    final linePaint = Paint()
      ..color = boardColors.cellFilled
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.square;
    final crossPaint = Paint()
      ..color = boardColors.cellCross
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square;

    for (var r = 0; r <= p.rows; r++) {
      for (var c = 0; c < p.cols; c++) {
        final st = game.hEdges[game.hIndex(r, c)];
        final x1 = pad + c * cellSize;
        final x2 = pad + (c + 1) * cellSize;
        final y = pad + r * cellSize;
        if (st == EdgeState.line) {
          canvas.drawLine(Offset(x1, y), Offset(x2, y), linePaint);
        } else if (st == EdgeState.cross) {
          _drawCross(canvas, Offset((x1 + x2) / 2, y), crossPaint);
        }
      }
    }

    // Draw vertical edges
    for (var r = 0; r < p.rows; r++) {
      for (var c = 0; c <= p.cols; c++) {
        final st = game.vEdges[game.vIndex(r, c)];
        final x = pad + c * cellSize;
        final y1 = pad + r * cellSize;
        final y2 = pad + (r + 1) * cellSize;
        if (st == EdgeState.line) {
          canvas.drawLine(Offset(x, y1), Offset(x, y2), linePaint);
        } else if (st == EdgeState.cross) {
          _drawCross(canvas, Offset(x, (y1 + y2) / 2), crossPaint);
        }
      }
    }

    // Draw vertices (highlight >2 degree errors in red!)
    for (var vr = 0; vr <= p.rows; vr++) {
      for (var vc = 0; vc <= p.cols; vc++) {
        final deg = game.vertexDegree(vr, vc);
        final center = Offset(pad + vc * cellSize, pad + vr * cellSize);
        if (deg > 2) {
          canvas.drawCircle(center, 4.8, Paint()..color = errorColor);
        } else if (deg == 2) {
          canvas.drawCircle(center, 3.0, Paint()..color = boardColors.cellFilled);
        } else {
          canvas.drawCircle(center, 2.3, Paint()..color = boardColors.gridMajor);
        }
      }
    }
  }

  void _drawCross(Canvas canvas, Offset c, Paint p) {
    const s = 4.5;
    canvas.drawLine(Offset(c.dx - s, c.dy - s), Offset(c.dx + s, c.dy + s), p);
    canvas.drawLine(Offset(c.dx + s, c.dy - s), Offset(c.dx - s, c.dy + s), p);
  }

  @override
  bool shouldRepaint(covariant _SlitherlinkPainter oldDelegate) => true;
}

class _HudCell extends StatelessWidget {
  const _HudCell({required this.label, required this.value});

  final String label;
  final String value;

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
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            size: 21,
            color: enabled
                ? cs.onSurface
                : cs.onSurfaceVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}
