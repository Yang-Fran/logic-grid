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
  SlitherTool _tool = SlitherTool.line;
  bool _usedUndo = false;

  Timer? _clockTimer;
  int _elapsedSeconds = 0;
  Timer? _longPressTimer;
  EdgeRef? _longPressEdge;

  final ZoomableBoardController _viewportController =
      ZoomableBoardController(padding: 6.0);

  @override
  void initState() {
    super.initState();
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
    if (!game.isWon) {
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
        difficultyLabel: '${_config.label} ${_config.sizeText}',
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

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: '04 · SLITHERLINK',
      title: '数回',
      subtitle: '规则、沿边磁吸划动操作与经典定式',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '沿点阵边缘画一条唯一且不交叉、不分叉的闭合回路。每个格子内的数字（0–3）表示该格四周恰好有多少条边属于回路。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '磁吸沿边划动 + 首边锁态 + 长按反切',
          body: '顺着格线滑动即可连续画线或标叉（起点边状态锁定本次批量行为）；在一条边上长按 0.26 秒会震动并临时反切为另一工具。分叉顶点或超额数字会实时标红提醒。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '高频入门定式',
          body: '① 0 周围 4 条边全打叉；② 角落里的 3 必画外侧两条角边；③ 相邻两个 3（3-3）中间共享边必画，且外侧两条平行边必画；④ 对角 3-3 的外角两条边必画。',
        ),
      ],
      algorithmSubtitle: '无捏合单连通区域边界 + 确定性逻辑剪枝',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '如何保证生成的目标一定是“单一闭合回路”？',
          body: '生成器先在格网内随机生长一块单连通内部区域，并强制检验外部区域连通且不存在 2×2 棋盘对角“捏合顶点”，从而从拓扑上 100% 保证其边界是一条单一简单闭合回路。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '确定性求解器驱动的线索剪枝',
          body: '算出每格精确数字后，随机尝试逐格挖空数字，并用内置逻辑求解器（格数传播 + 顶点度数 0/2 约束 + 死胡同消除）校验——只有仍能 100% 唯一推出全部边的挖空才会被保留。',
        ),
      ],
    );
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
        titleSpacing: 0,
        title: Row(
          children: [
            const Flexible(child: Text('数回', overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${_config.label} ${_config.sizeText}',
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
            tooltip: '玩法与算法说明',
            onPressed: _openGuideSheet,
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
          IconButton(
            tooltip: '适配全盘',
            onPressed: () {
              HapticService.selection();
              _viewportController.fitToViewport(forceWholeBoard: true);
            },
            icon: const Icon(Icons.fit_screen_rounded, size: 20),
          ),
          IconButton(
            tooltip: '新题',
            onPressed: () {
              HapticService.light();
              _loadNewPuzzle(_config);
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
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (game?.isWon ?? false)
                        ? cs.primary
                        : cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    (game?.isWon ?? false) ? 'LOOP CLEAR' : '长按反切 · 双指缩放',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: (game?.isWon ?? false)
                          ? cs.onPrimary
                          : cs.onSurfaceVariant,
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
                      child: _ToolBtn(
                        selected: _tool == SlitherTool.line,
                        icon: Icons.horizontal_rule_rounded,
                        label: '画线',
                        onTap: () {
                          HapticService.selection();
                          setState(() => _tool = SlitherTool.line);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ToolBtn(
                        selected: _tool == SlitherTool.cross,
                        icon: Icons.close_rounded,
                        label: '标叉',
                        onTap: () {
                          HapticService.selection();
                          setState(() => _tool = SlitherTool.cross);
                        },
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

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primary : cs.surfaceContainerLow,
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
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 19, color: selected ? cs.onPrimary : cs.onSurface),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? cs.onPrimary : cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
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
