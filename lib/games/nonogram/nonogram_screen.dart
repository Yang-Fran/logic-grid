import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/calibration_service.dart';
import '../../services/checkpoint_bookmarks.dart';
import '../../services/rating_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/calibration_sheet.dart';
import '../../widgets/game_modals.dart';
import '../../widgets/zoomable_board.dart';
import 'nonogram_engine.dart';

class NonogramScreen extends StatefulWidget {
  const NonogramScreen({
    super.key,
    this.initialConfig,
    this.resumeSaved = false,
  });

  final NonogramConfig? initialConfig;
  final bool resumeSaved;

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  static const String _saveKey = 'nonogram';
  static const double _cellSize = 36.0;
  static const double _clueStep = 17.0;
  static const double _cluePad = 8.0;
  static const Duration _longPressDuration = Duration(milliseconds: 260);
  static const Duration _settleDelay = Duration(milliseconds: 320);

  late NonogramConfig _config;
  NonogramGameState? _game;
  bool _generating = true;
  NonogramTool _tool = NonogramTool.fill;
  late bool _autoCrossCompleted;
  bool _usedUndo = false;

  /// 本局已付费使用的逻辑提示次数，用于排位结算的提示折扣。
  int _hintsUsed = 0;
  bool _winRecorded = false;

  /// DFS 试探书签。撤销/重做永远免费，书签同样免费。
  final CheckpointBookmarks _bookmarks = CheckpointBookmarks();

  /// 本局是否从存档续玩——续玩样本的用时不完整，标定时需剔除。
  bool _resumedFromSave = false;

  Timer? _longPressTimer;
  (int, int)? _longPressCell;
  Timer? _settleTimer;

  // Settled visual states (updated after 320ms settle delay so long-press reverse
  // and rapid taps never get hijacked by premature auto-cross or clue dimming)
  List<bool> _settledRowDone = const [];
  List<bool> _settledColDone = const [];
  List<bool> _conflictRows = const [];
  List<bool> _conflictCols = const [];

  // Floating logic hint overlay
  NonogramHint? _activeHint;
  bool _hintShowTarget = false;

  final ZoomableBoardController _viewportController =
      ZoomableBoardController(padding: 4.0);

  Timer? _clockTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _autoCrossCompleted = StorageService.instance.loadNonogramAutoCross();
    if (widget.resumeSaved && _tryRestoreSave()) {
      _generating = false;
      _syncSettledIndicators();
      if (_game != null && !_game!.isWon) {
        _startClock();
      }
    } else {
      _config = widget.initialConfig ?? NonogramConfig.size10;
      _loadNewPuzzle(_config, recordAbandon: false);
    }
  }

  bool _tryRestoreSave() {
    final data = StorageService.instance.loadSave(_saveKey);
    if (data == null) return false;
    try {
      _config = NonogramConfig.fromJson(data['config'] as Map<String, dynamic>);
      _game = NonogramGameState.fromJson(data['game'] as Map<String, dynamic>);
      _elapsedSeconds = (data['elapsedSeconds'] as int?) ?? 0;
      _usedUndo = (data['usedUndo'] as bool?) ?? false;
      _hintsUsed = (data['hintsUsed'] as int?) ?? 0;
      _resumedFromSave = true;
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
        'hintsUsed': _hintsUsed,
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
    _settleTimer?.cancel();
    _viewportController.dispose();
    super.dispose();
  }

  /// 询问本局体感难度并落盘，用于离线拟合难度权重。
  ///
  /// 直接关闭弹窗视为放弃标注，不写入任何数据。
  ///
  /// [snapshot] 必须是**结算弹窗之前**拍下的对局数据。若在弹窗之后读取实例
  /// 字段，用户点「再来一局」时 `_loadNewPuzzle` 已经把它们重置成新一局的值。
  Future<void> _collectCalibration(
    NonogramPuzzle puzzle,
    _CalibrationSnapshot snapshot,
  ) async {
    if (!CalibrationService.instance.enabled) return;
    if (!mounted) return;

    final label = await showCalibrationSheet(
      context,
      configLabel: '${_config.displayBadge} · ${_config.sizeText}',
    );
    if (label == null || !mounted) return;

    await CalibrationService.instance.add(
      CalibrationSample(
        gameId: 'nonogram',
        configId: _config.id,
        variant: _config.variant.name,
        rows: puzzle.rows,
        cols: puzzle.cols,
        rowClues: puzzle.rowClues,
        colClues: puzzle.colClues,
        solverScore: puzzle.rating.score,
        elapsedSeconds: snapshot.elapsedSeconds,
        hintsUsed: snapshot.hintsUsed,
        usedUndo: snapshot.usedUndo,
        resumed: snapshot.resumed,
        label: label,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  void _clearHint() {
    if (_activeHint != null) {
      _activeHint = null;
      _hintShowTarget = false;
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
      _clearHint();
      _settleTimer?.cancel();
      _syncSettledIndicators();
      _persistGame();
    });
  }

  void _syncSettledIndicators() {
    final game = _game;
    if (game == null) return;
    final p = game.puzzle;
    _settledRowDone = [
      for (var r = 0; r < p.rows; r++) game.isRowSatisfied(r),
    ];
    _settledColDone = [
      for (var c = 0; c < p.cols; c++) game.isColSatisfied(c),
    ];
    _conflictRows = [
      for (var r = 0; r < p.rows; r++) game.isRowConflicted(r),
    ];
    _conflictCols = [
      for (var c = 0; c < p.cols; c++) game.isColConflicted(c),
    ];
  }

  void _scheduleSettle({required bool allowAutoCross}) {
    _settleTimer?.cancel();
    _settleTimer = Timer(_settleDelay, () {
      if (!mounted) return;
      final game = _game;
      if (game == null || game.isStrokeActive || game.isWon) return;

      var autoCrossed = false;
      if (allowAutoCross && _autoCrossCompleted) {
        autoCrossed = game.applyAutoCrossCompletedLines();
        if (autoCrossed) {
          HapticService.selection();
          _persistGame();
        }
      }
      _syncSettledIndicators();
      setState(() {});
    });
  }

  Future<void> _loadNewPuzzle(
    NonogramConfig config, {
    bool recordAbandon = true,
  }) async {
    if (recordAbandon && _game != null && !_game!.isWon && _game!.hasAnyMarks) {
      StorageService.instance.recordLoss(_config.recordKey);
    }
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    _settleTimer?.cancel();
    StorageService.instance.clearSave(_saveKey);
    setState(() {
      _config = config;
      _generating = true;
      _elapsedSeconds = 0;
      _usedUndo = false;
      _hintsUsed = 0;
      _winRecorded = false;
      _resumedFromSave = false;
      _bookmarks.clear();
      _clearHint();
    });

    final puzzle = await generateNonogramAsync(config);
    if (!mounted || _config != config) return;

    setState(() {
      _game = NonogramGameState(puzzle);
      _generating = false;
      _syncSettledIndicators();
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

  double _rowHeaderWidth(NonogramPuzzle p) =>
      math.max(38.0, p.maxRowClueCount * _clueStep + _cluePad);

  double _colHeaderHeight(NonogramPuzzle p) =>
      math.max(38.0, p.maxColClueCount * _clueStep + _cluePad);

  (int, int)? _cellAt(Offset contentPoint, NonogramPuzzle p) {
    final left = _rowHeaderWidth(p);
    final top = _colHeaderHeight(p);
    final dx = contentPoint.dx - left;
    final dy = contentPoint.dy - top;
    if (dx < 0 || dy < 0) return null;
    final c = (dx / _cellSize).floor();
    final r = (dy / _cellSize).floor();
    if (r < 0 || r >= p.rows || c < 0 || c >= p.cols) return null;
    return (r, c);
  }

  void _onPointerDown(Offset contentPoint, Offset _) {
    final game = _game;
    if (game == null || _generating || game.isWon) return;
    final cell = _cellAt(contentPoint, game.puzzle);
    if (cell == null) return;

    // Cancel any pending auto-cross / line-dim settle timer so fast consecutive
    // strokes or long-press tool flips are never disrupted!
    _settleTimer?.cancel();
    _longPressTimer?.cancel();
    _longPressCell = cell;

    final mutated = game.beginStroke(cell.$1, cell.$2, _tool);
    if (mutated) {
      _clearHint();
      HapticFeedback.selectionClick();
    }
    setState(() {});

    // Holding stationary on the start cell flips this stroke to the opposite tool
    _longPressTimer = Timer(_longPressDuration, () {
      if (!mounted || _longPressCell != cell || !game.isStrokeActive) return;
      final opposite = _tool == NonogramTool.fill
          ? NonogramTool.cross
          : NonogramTool.fill;
      game.cancelStroke();
      game.beginStroke(cell.$1, cell.$2, opposite);
      HapticFeedback.mediumImpact();
      setState(() {});
    });
  }

  void _onPointerMove(Offset contentPoint, Offset _) {
    final game = _game;
    if (game == null || !game.isStrokeActive) return;

    final left = _rowHeaderWidth(game.puzzle);
    final top = _colHeaderHeight(game.puzzle);
    final c = ((contentPoint.dx - left) / _cellSize).floor();
    final r = ((contentPoint.dy - top) / _cellSize).floor();

    if (_longPressCell != null && (r, c) != _longPressCell) {
      _longPressTimer?.cancel();
      _longPressCell = null;
    }

    final mutated = game.continueStroke(r, c);
    if (mutated) {
      _clearHint();
      HapticFeedback.selectionClick();
    }
    setState(() {});
  }

  Future<void> _onPointerUp(Offset contentPoint, Offset _) async {
    _longPressTimer?.cancel();
    _longPressCell = null;
    final game = _game;
    if (game == null || !game.isStrokeActive) return;
    final wasWon = game.isWon;
    final depthBefore = game.undoDepth;
    final committedAction = game.endStroke(autoCrossCompletedLines: false);
    // 新笔画会丢弃重做分支，落在该分支上的书签随之失效。
    if (committedAction != StrokeAction.none) {
      _bookmarks.pruneAfter(depthBefore);
    }
    _persistGame();

    if (!wasWon && game.isWon) {
      _settleTimer?.cancel();
      _syncSettledIndicators();
      setState(() {});
      HapticFeedback.mediumImpact();
      _clockTimer?.cancel();
      if (_winRecorded) return;
      _winRecorded = true;
      final outcome = await StorageService.instance.recordWin(
        _config.recordKey,
        _elapsedSeconds,
        isPerfect: !_usedUndo,
      );
      final tier = switch (_config.variant) {
        NonogramVariant.endgame => _config.rows >= 8 ? 4 : 3,
        NonogramVariant.classic =>
          _config.rows * _config.cols >= 100
              ? 3
              : _config.rows * _config.cols >= 64
                  ? 2
                  : 1,
      };
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);

      // 排位结算：题目难度经标定映射到统一 Elo 量纲。
      // 影子模式下只计算、不落盘，UI 也不展示分数变化。
      final ratingResult = await RatingService.instance.recordResult(
        gameId: 'nonogram',
        puzzleRating: toPuzzleRating(game.puzzle.rating).rating,
        won: true,
        hintsUsed: _hintsUsed,
      );

      if (!mounted) return;
      setState(() {});

      // 采集用的对局数据必须在结算弹窗之前快照：弹窗里的「再来一局」会调用
      // _loadNewPuzzle，把 _elapsedSeconds / _hintsUsed / _usedUndo /
      // _resumedFromSave 全部重置。弹窗关闭后再读这些字段，拿到的是新一局的值。
      final snapshot = _CalibrationSnapshot(
        elapsedSeconds: _elapsedSeconds,
        hintsUsed: _hintsUsed,
        usedUndo: _usedUndo,
        resumed: _resumedFromSave,
      );

      await showVictoryDialog(
        context,
        gameTitle: _screenTitle,
        difficultyLabel:
            '${_config.displayBadge} · ${toPuzzleRating(game.puzzle.rating).tier.label}',
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '评价',
        extraMetricValue: _usedUndo ? '通关' : '无撤销完美',
        coinsEarned: earned,
        ratingResult: ratingResult,
        onNewGame: () => _loadNewPuzzle(_config, recordAbandon: false),
      );

      // 难度标定采集：结算弹窗关闭后询问体感，不干扰正常通关流程。
      await _collectCalibration(game.puzzle, snapshot);
      return;
    }

    setState(() {});
    _scheduleSettle(allowAutoCross: committedAction == StrokeAction.fill);
  }

  void _onPointerCancel() {
    _longPressTimer?.cancel();
    _longPressCell = null;
    final game = _game;
    if (game == null || !game.isStrokeActive) return;
    game.cancelStroke();
    setState(() {});
    _scheduleSettle(allowAutoCross: false);
  }

  Future<void> _openHintSheet() async {
    final game = _game;
    if (game == null || _generating || game.isWon) return;

    final hint = findNonogramHint(game);
    if (hint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('当前没有可推导的新提示')),
      );
      return;
    }

    // Conflicts are always reported for FREE
    if (hint.hasConflict) {
      HapticService.heavy();
      _syncSettledIndicators();
      setState(() {
        _activeHint = hint;
        _hintShowTarget = false;
      });
      return;
    }

    final cs = Theme.of(context).colorScheme;
    final alreadyLight =
        _activeHint != null && !_activeHint!.hasConflict && !_hintShowTarget;
    final fullCost = alreadyLight ? 1 : 2;
    final balance = CurrencyService.instance.balance;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: cs.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '逻辑提示',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '余额 ◆ $balance',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: cs.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '当前可推层级：${hint.tier.label}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (!alreadyLight) ...[
                _HintOptionTile(
                  title: '轻提示 · 高亮关键行或列',
                  subtitle: '指出推理层级并高亮可突破的那一行/列，具体格子留给你推',
                  cost: 1,
                  canAfford: balance >= 1,
                  onTap: () => Navigator.of(ctx).pop('light'),
                ),
                const SizedBox(height: 8),
              ],
              _HintOptionTile(
                title: alreadyLight ? '展开完整提示 · 标出目标格' : '完整提示 · 行列 + 目标格结论',
                subtitle: '直接框出下一步必涂黑或必留空的目标格',
                cost: fullCost,
                canAfford: balance >= fullCost,
                onTap: () => Navigator.of(ctx).pop('full'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == null) return;
    final cost = choice == 'light' ? 1 : fullCost;
    final paid = await CurrencyService.instance.spend(cost);
    if (!paid) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('灵感点不足，通关任意小游戏即可获取 ◆')),
      );
      return;
    }

    HapticService.selection();
    setState(() {
      _activeHint = hint;
      _hintShowTarget = choice == 'full';
      _hintsUsed++;
    });
  }

  String get _screenTitle => switch (_config.variant) {
        NonogramVariant.classic => '数织',
        NonogramVariant.endgame => '数织 · 残局',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(_config.recordKey);
    final game = _game;

    Size contentSize = const Size(360, 360);
    double headerW = 44;
    double headerH = 44;
    double minInitialScale = 0.0;
    if (game != null) {
      headerW = _rowHeaderWidth(game.puzzle);
      headerH = _colHeaderHeight(game.puzzle);
      contentSize = Size(
        headerW + game.puzzle.cols * _cellSize + 4,
        headerH + game.puzzle.rows * _cellSize + 4,
      );
      minInitialScale = game.puzzle.cols >= 12 ? 24.0 / _cellSize : 0.0;
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _screenTitle,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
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
                      _clearHint();
                      _settleTimer?.cancel();
                      _syncSettledIndicators();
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
          IconButton(
            tooltip: '逻辑提示',
            onPressed:
                game != null && !_generating && !game.isWon ? _openHintSheet : null,
            icon: Icon(
              Icons.lightbulb_outline_rounded,
              size: 20,
              color: game != null && !_generating && !game.isWon
                  ? cs.primary
                  : cs.onSurfaceVariant.withValues(alpha: 0.35),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Swiss hairline HUD strip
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
                _HudItem(label: 'TIME', value: formatDuration(_elapsedSeconds)),
                Container(
                  width: 1,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: cs.outlineVariant,
                ),
                _HudItem(
                  label: 'BEST',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
                const Spacer(),
                if (game != null && game.isStrokeActive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      'LEN ${game.activeStrokeLength}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.onPrimary,
                      ),
                    ),
                  )
                else if (game != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: game.puzzle.maxLogicTier >= 3
                          ? cs.primary.withValues(alpha: 0.10)
                          : null,
                      border: Border.all(
                        color: game.puzzle.maxLogicTier >= 3
                            ? cs.primary.withValues(alpha: 0.45)
                            : cs.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      toPuzzleRating(game.puzzle.rating).tier.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: game.puzzle.maxLogicTier >= 3
                            ? cs.primary
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Board viewport with floating hint overlay
          Expanded(
            child: Container(
              color: bc.boardBackground,
              child: Stack(
                children: [
                  if (game != null)
                    ZoomableBoard(
                      controller: _viewportController,
                      contentSize: contentSize,
                      minInitialScale: minInitialScale,
                      allowSingleFingerPanWhenZoomed: false,
                      onSinglePointerDown: _onPointerDown,
                      onSinglePointerMove: _onPointerMove,
                      onSinglePointerUp: _onPointerUp,
                      onSinglePointerCancel: _onPointerCancel,
                      child: CustomPaint(
                        size: contentSize,
                        painter: _NonogramPainter(
                          game: game,
                          cellSize: _cellSize,
                          headerW: headerW,
                          headerH: headerH,
                          clueStep: _clueStep,
                          boardColors: bc,
                          accentColor: cs.primary,
                          errorColor: cs.error,
                          settledRowDone: _settledRowDone,
                          settledColDone: _settledColDone,
                          conflictRows: _conflictRows,
                          conflictCols: _conflictCols,
                          hint: _activeHint,
                          hintShowTarget: _hintShowTarget,
                        ),
                      ),
                    ),
                  if (_activeHint != null)
                    Positioned(
                      top: 10,
                      left: 10,
                      right: 10,
                      child: Material(
                        elevation: 4,
                        color: cs.surfaceContainerLowest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(3),
                          side: BorderSide(
                            color: _activeHint!.hasConflict
                                ? cs.error
                                : cs.primary,
                            width: 1.4,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _activeHint!.hasConflict
                                          ? '发现逻辑矛盾'
                                          : _activeHint!.tier.label,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: _activeHint!.hasConflict
                                            ? cs.error
                                            : cs.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _activeHint!.hasConflict
                                          ? _activeHint!.explanation
                                          : (_hintShowTarget
                                              ? _activeHint!.explanation
                                              : '请观察高亮的第 ${_activeHint!.lineIndex + 1} ${_activeHint!.isRow ? "行" : "列"}（再点 💡 可看目标格）'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => setState(_clearHint),
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_generating)
                    Container(
                      color: cs.surface.withValues(alpha: 0.72),
                      alignment: Alignment.center,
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
                              _config.variant == NonogramVariant.endgame
                                  ? '正在构造残局唯一解数织…'
                                  : '正在生成唯一解数织…',
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Bottom Swiss Tool Dock
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border(
                top: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: _ToolButton(
                        selected: _tool == NonogramTool.fill,
                        icon: Icons.square_rounded,
                        label: '涂黑',
                        onTap: () {
                          HapticService.selection();
                          setState(() => _tool = NonogramTool.fill);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ToolButton(
                        selected: _tool == NonogramTool.cross,
                        icon: Icons.close_rounded,
                        label: '打叉 ×',
                        onTap: () {
                          HapticService.selection();
                          setState(() => _tool = NonogramTool.cross);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    _DockIconButton(
                      icon: Icons.undo_rounded,
                      tooltip: '撤销',
                      enabled: game?.canUndo ?? false,
                      onTap: () {
                        if (game != null && game.undo()) {
                          _usedUndo = true;
                          _clearHint();
                          _settleTimer?.cancel();
                          _syncSettledIndicators();
                          HapticService.selection();
                          _persistGame();
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                    _DockIconButton(
                      icon: Icons.redo_rounded,
                      tooltip: '重做',
                      enabled: game?.canRedo ?? false,
                      onTap: () {
                        if (game != null && game.redo()) {
                          _clearHint();
                          _settleTimer?.cancel();
                          _syncSettledIndicators();
                          HapticService.selection();
                          _persistGame();
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(width: 6),
                    _DockIconButton(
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
                    _DockIconButton(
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

class _HintOptionTile extends StatelessWidget {
  const _HintOptionTile({
    required this.title,
    required this.subtitle,
    required this.cost,
    required this.canAfford,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final int cost;
  final bool canAfford;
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
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style:
                          TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: canAfford
                      ? cs.primary.withValues(alpha: 0.14)
                      : cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '-$cost ◆',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: canAfford ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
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
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? cs.onPrimary : cs.onSurface,
              ),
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

class _DockIconButton extends StatelessWidget {
  const _DockIconButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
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
      ),
    );
  }
}

class _HudItem extends StatelessWidget {
  const _HudItem({required this.label, required this.value});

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

class _NonogramPainter extends CustomPainter {
  _NonogramPainter({
    required this.game,
    required this.cellSize,
    required this.headerW,
    required this.headerH,
    required this.clueStep,
    required this.boardColors,
    required this.accentColor,
    required this.errorColor,
    required this.settledRowDone,
    required this.settledColDone,
    required this.conflictRows,
    required this.conflictCols,
    this.hint,
    this.hintShowTarget = false,
  });

  final NonogramGameState game;
  final double cellSize;
  final double headerW;
  final double headerH;
  final double clueStep;
  final BoardColors boardColors;
  final Color accentColor;
  final Color errorColor;
  final List<bool> settledRowDone;
  final List<bool> settledColDone;
  final List<bool> conflictRows;
  final List<bool> conflictCols;
  final NonogramHint? hint;
  final bool hintShowTarget;

  @override
  void paint(Canvas canvas, Size size) {
    final p = game.puzzle;
    final gridW = p.cols * cellSize;
    final gridH = p.rows * cellSize;
    final activeCell = game.activeCell;

    final clueBgPaint = Paint()..color = boardColors.clueBg;
    final boardBgPaint = Paint()..color = boardColors.cellRevealed;
    final highlightPaint = Paint()..color = boardColors.highlight;

    canvas.drawRect(Rect.fromLTWH(0, headerH, headerW, gridH), clueBgPaint);
    canvas.drawRect(Rect.fromLTWH(headerW, 0, gridW, headerH), clueBgPaint);
    canvas.drawRect(Rect.fromLTWH(headerW, headerH, gridW, gridH), boardBgPaint);

    final bandPaint = Paint()
      ..color = boardColors.gridMinor.withValues(alpha: 0.22);
    for (var r = 0; r < p.rows; r++) {
      if ((r ~/ 5).isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(0, headerH + r * cellSize, headerW, cellSize),
          bandPaint,
        );
      }
    }
    for (var c = 0; c < p.cols; c++) {
      if ((c ~/ 5).isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(headerW + c * cellSize, 0, cellSize, headerH),
          bandPaint,
        );
      }
    }

    // Default live conflict header tint
    final conflictBgPaint = Paint()..color = errorColor.withValues(alpha: 0.14);
    for (var r = 0; r < p.rows; r++) {
      if (r < conflictRows.length && conflictRows[r]) {
        canvas.drawRect(
          Rect.fromLTWH(0, headerH + r * cellSize, headerW, cellSize),
          conflictBgPaint,
        );
      }
    }
    for (var c = 0; c < p.cols; c++) {
      if (c < conflictCols.length && conflictCols[c]) {
        canvas.drawRect(
          Rect.fromLTWH(headerW + c * cellSize, 0, cellSize, headerH),
          conflictBgPaint,
        );
      }
    }

    // Hint row/col highlight band
    if (hint != null && hint!.lineIndex >= 0) {
      final hPaint = Paint()
        ..color = (hint!.hasConflict ? errorColor : accentColor)
            .withValues(alpha: 0.14);
      if (hint!.isRow && hint!.lineIndex < p.rows) {
        canvas.drawRect(
          Rect.fromLTWH(
            0,
            headerH + hint!.lineIndex * cellSize,
            headerW + gridW,
            cellSize,
          ),
          hPaint,
        );
      } else if (!hint!.isRow && hint!.lineIndex < p.cols) {
        canvas.drawRect(
          Rect.fromLTWH(
            headerW + hint!.lineIndex * cellSize,
            0,
            cellSize,
            headerH + gridH,
          ),
          hPaint,
        );
      }
    }

    if (activeCell != null) {
      final (ar, ac) = activeCell;
      if (game.axisLock != AxisLock.vertical) {
        canvas.drawRect(
          Rect.fromLTWH(0, headerH + ar * cellSize, headerW + gridW, cellSize),
          highlightPaint,
        );
      }
      if (game.axisLock != AxisLock.horizontal) {
        canvas.drawRect(
          Rect.fromLTWH(headerW + ac * cellSize, 0, cellSize, headerH + gridH),
          highlightPaint,
        );
      }
    }

    // Row clues (dimmed only via settledRowDone; red when conflicted)
    for (var r = 0; r < p.rows; r++) {
      final clues = p.rowClues[r];
      final conflicted = r < conflictRows.length && conflictRows[r];
      final done = r < settledRowDone.length && settledRowDone[r];
      final textColor = conflicted
          ? errorColor
          : (done ? boardColors.clueDoneText : boardColors.clueText);
      final cy = headerH + (r + 0.5) * cellSize;

      for (var i = 0; i < clues.length; i++) {
        final num = clues[clues.length - 1 - i];
        final cx = headerW - 6 - (i + 0.5) * clueStep;
        _drawClueNumber(canvas, '$num', Offset(cx, cy), textColor);
      }
    }

    // Column clues
    for (var c = 0; c < p.cols; c++) {
      final clues = p.colClues[c];
      final conflicted = c < conflictCols.length && conflictCols[c];
      final done = c < settledColDone.length && settledColDone[c];
      final textColor = conflicted
          ? errorColor
          : (done ? boardColors.clueDoneText : boardColors.clueText);
      final cx = headerW + (c + 0.5) * cellSize;

      for (var i = 0; i < clues.length; i++) {
        final num = clues[clues.length - 1 - i];
        final cy = headerH - 6 - (i + 0.5) * clueStep;
        _drawClueNumber(canvas, '$num', Offset(cx, cy), textColor);
      }
    }

    final fillPaint = Paint()..color = boardColors.cellFilled;
    final crossPaint = Paint()
      ..color = boardColors.cellCross
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.square;

    const pad = 2.2;
    const radius = Radius.circular(1.5);

    for (var r = 0; r < p.rows; r++) {
      for (var c = 0; c < p.cols; c++) {
        final state = game.cells[game.indexOf(r, c)];
        if (state == NonogramCell.blank) continue;

        final x = headerW + c * cellSize;
        final y = headerH + r * cellSize;

        if (state == NonogramCell.filled) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                x + pad,
                y + pad,
                cellSize - pad * 2,
                cellSize - pad * 2,
              ),
              radius,
            ),
            fillPaint,
          );
        } else if (state == NonogramCell.cross) {
          final cp = cellSize * 0.30;
          canvas.drawLine(
            Offset(x + cp, y + cp),
            Offset(x + cellSize - cp, y + cellSize - cp),
            crossPaint,
          );
          canvas.drawLine(
            Offset(x + cellSize - cp, y + cp),
            Offset(x + cp, y + cellSize - cp),
            crossPaint,
          );
        }
      }
    }

    final minorPaint = Paint()
      ..color = boardColors.gridMinor
      ..strokeWidth = 1.0;
    final majorPaint = Paint()
      ..color = boardColors.gridMajor
      ..strokeWidth = 1.7;

    for (var r = 0; r <= p.rows; r++) {
      final y = headerH + r * cellSize;
      final isMajor = r == 0 || r == p.rows || r % 5 == 0;
      canvas.drawLine(
        Offset(isMajor ? 0 : headerW, y),
        Offset(headerW + gridW, y),
        isMajor ? majorPaint : minorPaint,
      );
    }
    for (var c = 0; c <= p.cols; c++) {
      final x = headerW + c * cellSize;
      final isMajor = c == 0 || c == p.cols || c % 5 == 0;
      canvas.drawLine(
        Offset(x, isMajor ? 0 : headerH),
        Offset(x, headerH + gridH),
        isMajor ? majorPaint : minorPaint,
      );
    }

    // Target cell highlight frame on full hint (drawn last so it's never clipped)
    if (hint != null &&
        !hint!.hasConflict &&
        hintShowTarget &&
        hint!.targetRow >= 0 &&
        hint!.targetCol >= 0) {
      final tx = headerW + hint!.targetCol * cellSize;
      final ty = headerH + hint!.targetRow * cellSize;
      final rect = Rect.fromLTWH(tx, ty, cellSize, cellSize).deflate(1.5);
      final targetColor =
          hint!.shouldFill ? accentColor : const Color(0xFF15803D);
      canvas.drawRect(
        rect,
        Paint()
          ..color = targetColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }
  }

  void _drawClueNumber(
    Canvas canvas,
    String text,
    Offset center,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _NonogramPainter oldDelegate) => true;
}

/// 结算弹窗之前拍下的对局数据快照。
///
/// 存在的原因：结算弹窗的「再来一局」会触发 `_loadNewPuzzle`，把
/// `_elapsedSeconds` / `_hintsUsed` / `_usedUndo` / `_resumedFromSave`
/// 全部重置成新一局的初始值。体感标注在弹窗关闭后才询问，若那时再读
/// 实例字段，写进样本的就是新一局的数据——用时会变成「等标注弹窗的
/// 几秒」，提示数恒为 0，撤销与续玩恒为 false。
class _CalibrationSnapshot {
  const _CalibrationSnapshot({
    required this.elapsedSeconds,
    required this.hintsUsed,
    required this.usedUndo,
    required this.resumed,
  });

  final int elapsedSeconds;
  final int hintsUsed;
  final bool usedUndo;
  final bool resumed;
}
