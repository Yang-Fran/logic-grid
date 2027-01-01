import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/checkpoint_bookmarks.dart';
import '../../services/haptic_service.dart';
import '../../services/puzzle_rating.dart';
import '../../services/rating_service.dart';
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
  static const double _squareCellSize = 46.0;
  static const double _hexRadius = 33.0;
  static const double _boardPad = 24.0;
  static const Duration _longPressDuration = Duration(milliseconds: 260);

  late SlitherlinkConfig _config;
  SlitherlinkGameState? _game;
  bool _generating = true;
  late SlitherTool _tool;
  bool _usedUndo = false;
  bool _winRecorded = false;

  /// DFS 试探书签。撤销/重做永远免费，书签同样免费。
  final CheckpointBookmarks _bookmarks = CheckpointBookmarks();

  Timer? _clockTimer;
  int _elapsedSeconds = 0;
  Timer? _longPressTimer;
  int? _longPressEdge;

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

  /// 在当前撤销栈深度切换 DFS 试探书签。
  void _toggleCheckpoint() {
    final game = _game;
    if (game == null || game.isWon) return;
    HapticService.selection();
    setState(() {
      _bookmarks.toggle(game.undoDepth);
    });
  }

  /// 回退到最近的、更早的书签深度。
  ///
  /// 通过连续撤销实现，因此回退后的状态仍可用「重做」逐步恢复。
  void _revertToCheckpoint() {
    final game = _game;
    if (game == null) return;
    final target = _bookmarks.nearestBefore(game.undoDepth);
    if (target == null) return;

    HapticService.medium();
    setState(() {
      while (game.undoDepth > target && game.undo()) {
        // 连续撤销到目标深度
      }
      _usedUndo = true;
      _persistGame();
    });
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
      _bookmarks.clear();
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

  double _unitScale(SlitherlinkTopology topo) =>
      topo.variant == SlitherlinkVariant.hex ? _hexRadius : _squareCellSize;

  Size _contentSizeFor(SlitherlinkTopology topo) {
    final scale = _unitScale(topo);
    return Size(
      topo.width * scale + _boardPad * 2,
      topo.height * scale + _boardPad * 2,
    );
  }

  Offset _toCanvas(SlitherlinkTopology topo, double nx, double ny) {
    final scale = _unitScale(topo);
    return Offset(
      _boardPad + (nx - topo.minX) * scale,
      _boardPad + (ny - topo.minY) * scale,
    );
  }

  /// Finds the nearest grid edge to [contentPoint] within magnetic snap radius
  /// for both Square and Hex topologies.
  int? _edgeAt(Offset contentPoint, SlitherlinkTopology topo) {
    final scale = _unitScale(topo);
    final snapDist = scale * (topo.variant == SlitherlinkVariant.hex ? 0.42 : 0.36);
    final snapDistSq = snapDist * snapDist;

    int? bestEdge;
    var bestDistSq = snapDistSq;

    for (var e = 0; e < topo.edgeCount; e++) {
      final v1 = topo.edgeV1[e];
      final v2 = topo.edgeV2[e];
      final p1 = _toCanvas(topo, topo.vertexX[v1], topo.vertexY[v1]);
      final p2 = _toCanvas(topo, topo.vertexX[v2], topo.vertexY[v2]);

      final dx = p2.dx - p1.dx;
      final dy = p2.dy - p1.dy;
      final lenSq = dx * dx + dy * dy;
      if (lenSq < 1e-6) continue;

      final t =
          ((contentPoint.dx - p1.dx) * dx + (contentPoint.dy - p1.dy) * dy) /
              lenSq;
      // Avoid triggering right on a shared vertex corner.
      if (t <= 0.14 || t >= 0.86) continue;

      final projX = p1.dx + t * dx;
      final projY = p1.dy + t * dy;
      final ddx = contentPoint.dx - projX;
      final ddy = contentPoint.dy - projY;
      final distSq = ddx * ddx + ddy * ddy;

      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        bestEdge = e;
      }
    }

    return bestEdge;
  }

  void _onPointerDown(Offset contentPoint, Offset _) {
    final game = _game;
    if (game == null || _generating || game.isWon) return;
    final edge = _edgeAt(contentPoint, game.topology);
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
    final edge = _edgeAt(contentPoint, game.topology);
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
    final depthBefore = game.undoDepth;
    game.endStroke();
    // 新笔画会丢弃重做分支，落在该分支上的书签随之失效。
    if (game.undoDepth > depthBefore) {
      _bookmarks.pruneAfter(depthBefore);
    }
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
      final rating = game.puzzle.rating;
      final puzzleRating = toPuzzleRating(rating);
      final cells = _config.cellCount;
      final sizeTier = cells >= 85 ? 4 : cells >= 55 ? 3 : cells >= 30 ? 2 : 1;
      final ratingTier = switch (puzzleRating.tier) {
        PuzzleTier.grandmaster => 4,
        PuzzleTier.master => 4,
        PuzzleTier.expert => 3,
        PuzzleTier.advanced => 2,
        _ => 1,
      };
      final tier = max(sizeTier, ratingTier);
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);

      // 排位结算：题目难度经标定映射到统一 Elo 量纲。
      // 影子模式下只计算、不落盘，UI 也不展示分数变化。
      final ratingResult = await RatingService.instance.recordResult(
        gameId: 'slitherlink',
        puzzleRating: puzzleRating.rating,
        won: true,
      );

      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: '数回',
        difficultyLabel: _config.displayBadge,
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '题目难度',
        extraMetricValue:
            '${puzzleRating.tier.label}${_usedUndo ? '' : ' · 无撤销'}',
        coinsEarned: earned,
        ratingResult: ratingResult,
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
    final rating = game?.puzzle.rating;

    final contentSize = game != null
        ? _contentSizeFor(game.topology)
        : Size(
            _config.cols * _squareCellSize + _boardPad * 2,
            _config.rows * _squareCellSize + _boardPad * 2,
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
                _HudCell(label: '用时', value: formatDuration(_elapsedSeconds)),
                Container(
                  width: 1,
                  height: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: cs.outlineVariant,
                ),
                _HudCell(
                  label: '最佳',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
                if (rating != null) ...[
                  Container(
                    width: 1,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: cs.outlineVariant,
                  ),
                  _HudCell(
                    label: '难度',
                    value: toPuzzleRating(rating).tier.label,
                    accent: true,
                  ),
                ],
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
                          borderRadius: BorderRadius.circular(3),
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
                            Text(
                              _config.isHex
                                  ? '正在生成六边蜂窝唯一回路…'
                                  : '正在生成唯一回路谜题…',
                            ),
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
                          scale: _unitScale(game.topology),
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
                    const SizedBox(width: 6),
                    _IconBtn(
                      icon: _bookmarks.isMarked(game?.undoDepth ?? -1)
                          ? Icons.flag_rounded
                          : Icons.outlined_flag_rounded,
                      tooltip: _bookmarks.count > 0
                          ? '试探节点 ${_bookmarks.count}（再点取消）'
                          : '标记试探节点',
                      enabled: game != null && !game.isWon,
                      onTap: _toggleCheckpoint,
                    ),
                    const SizedBox(width: 6),
                    _IconBtn(
                      icon: Icons.history_rounded,
                      tooltip: '回退到上一个节点',
                      enabled: _bookmarks.canRevert(game?.undoDepth ?? 0),
                      onTap: _revertToCheckpoint,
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
    required this.scale,
    required this.pad,
    required this.boardColors,
    required this.errorColor,
  });

  final SlitherlinkGameState game;
  final double scale;
  final double pad;
  final BoardColors boardColors;
  final Color errorColor;

  Offset _pt(SlitherlinkTopology topo, double nx, double ny) => Offset(
        pad + (nx - topo.minX) * scale,
        pad + (ny - topo.minY) * scale,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final topo = game.topology;
    final p = game.puzzle;
    final isHex = topo.variant == SlitherlinkVariant.hex;

    // 1. Clean board backdrop
    final cellFill = Paint()..color = boardColors.cellRevealed;
    if (!isHex) {
      canvas.drawRect(
        Rect.fromLTWH(
          pad - 8,
          pad - 8,
          topo.width * scale + 16,
          topo.height * scale + 16,
        ),
        cellFill,
      );
    } else {
      for (var c = 0; c < topo.cellCount; c++) {
        final verts = topo.cellVertices[c];
        final path = Path();
        for (var k = 0; k < verts.length; k++) {
          final v = verts[k];
          final pos = _pt(topo, topo.vertexX[v], topo.vertexY[v]);
          if (k == 0) {
            path.moveTo(pos.dx, pos.dy);
          } else {
            path.lineTo(pos.dx, pos.dy);
          }
        }
        path.close();
        canvas.drawPath(path, cellFill);
      }
    }

    // 2. Subtle guide grid along all edges
    final guidePaint = Paint()
      ..color = boardColors.gridMinor.withValues(alpha: isHex ? 0.55 : 0.45)
      ..strokeWidth = 1.0;
    for (var e = 0; e < topo.edgeCount; e++) {
      final v1 = topo.edgeV1[e];
      final v2 = topo.edgeV2[e];
      canvas.drawLine(
        _pt(topo, topo.vertexX[v1], topo.vertexY[v1]),
        _pt(topo, topo.vertexX[v2], topo.vertexY[v2]),
        guidePaint,
      );
    }

    // 3. Draw cell clues
    final fontSize = isHex ? scale * 0.62 : scale * 0.46;
    for (var c = 0; c < topo.cellCount; c++) {
      final clue = p.clues[c];
      if (clue < 0) continue;
      final lines = game.cellLineCount(c);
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
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final center = _pt(topo, topo.cellCenterX[c], topo.cellCenterY[c]);
      tp.paint(
        canvas,
        Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
      );
    }

    // 4. Draw player lines & crosses
    final linePaint = Paint()
      ..color = boardColors.cellFilled
      ..strokeWidth = isHex ? 3.5 : 3.8
      ..strokeCap = isHex ? StrokeCap.round : StrokeCap.square;
    final crossPaint = Paint()
      ..color = boardColors.cellCross
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square;

    for (var e = 0; e < topo.edgeCount; e++) {
      final st = game.edges[e];
      if (st == EdgeState.blank) continue;
      final v1 = topo.edgeV1[e];
      final v2 = topo.edgeV2[e];
      final p1 = _pt(topo, topo.vertexX[v1], topo.vertexY[v1]);
      final p2 = _pt(topo, topo.vertexX[v2], topo.vertexY[v2]);
      if (st == EdgeState.line) {
        canvas.drawLine(p1, p2, linePaint);
      } else if (st == EdgeState.cross) {
        _drawCross(
          canvas,
          Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2),
          crossPaint,
          isHex ? 3.8 : 4.5,
        );
      }
    }

    // 5. Draw vertices (highlight >2 degree errors in red)
    for (var v = 0; v < topo.vertexCount; v++) {
      final deg = game.vertexDegree(v);
      final center = _pt(topo, topo.vertexX[v], topo.vertexY[v]);
      if (deg > 2) {
        canvas.drawCircle(center, 4.6, Paint()..color = errorColor);
      } else if (deg == 2) {
        canvas.drawCircle(
          center,
          isHex ? 2.7 : 3.0,
          Paint()..color = boardColors.cellFilled,
        );
      } else {
        canvas.drawCircle(
          center,
          isHex ? 2.0 : 2.3,
          Paint()..color = boardColors.gridMajor,
        );
      }
    }
  }

  void _drawCross(Canvas canvas, Offset c, Paint p, double s) {
    canvas.drawLine(Offset(c.dx - s, c.dy - s), Offset(c.dx + s, c.dy + s), p);
    canvas.drawLine(Offset(c.dx + s, c.dy - s), Offset(c.dx - s, c.dy + s), p);
  }

  @override
  bool shouldRepaint(covariant _SlitherlinkPainter oldDelegate) => true;
}

class _HudCell extends StatelessWidget {
  const _HudCell({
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: cs.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: accent ? cs.primary : cs.onSurface,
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
    this.tooltip,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final button = Material(
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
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
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
