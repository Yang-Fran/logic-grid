import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/currency_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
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
  static const double _cellSize = 34.0;
  static const double _clueStep = 16.5;
  static const double _cluePad = 8.0;
  static const Duration _longPressDuration = Duration(milliseconds: 260);

  late NonogramConfig _config;
  NonogramGameState? _game;
  bool _generating = true;
  NonogramTool _tool = NonogramTool.fill;
  late bool _autoCrossCompleted;
  bool _usedUndo = false;
  Timer? _longPressTimer;
  (int, int)? _longPressCell;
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
      if (_game != null && !_game!.isWon) {
        _startClock();
      }
    } else {
      _config = widget.initialConfig ?? NonogramConfig.size10;
      _loadNewPuzzle(_config);
    }
  }

  bool _tryRestoreSave() {
    final data = StorageService.instance.loadSave(_saveKey);
    if (data == null) return false;
    try {
      _config = NonogramConfig.fromJson(data['config'] as Map<String, dynamic>);
      _game =
          NonogramGameState.fromJson(data['game'] as Map<String, dynamic>);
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

  Future<void> _loadNewPuzzle(NonogramConfig config) async {
    _clockTimer?.cancel();
    StorageService.instance.clearSave(_saveKey);
    setState(() {
      _config = config;
      _generating = true;
      _elapsedSeconds = 0;
      _usedUndo = false;
    });

    final puzzle = await generateNonogramAsync(config);
    if (!mounted || _config != config) return;

    setState(() {
      _game = NonogramGameState(puzzle);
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

  double _rowHeaderWidth(NonogramPuzzle p) =>
      math.max(36.0, p.maxRowClueCount * _clueStep + _cluePad);

  double _colHeaderHeight(NonogramPuzzle p) =>
      math.max(36.0, p.maxColClueCount * _clueStep + _cluePad);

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

    _longPressTimer?.cancel();
    _longPressCell = cell;

    final mutated = game.beginStroke(cell.$1, cell.$2, _tool);
    if (mutated) {
      HapticFeedback.selectionClick();
    }
    setState(() {});

    // Holding stationary on the start cell flips this stroke to the opposite tool!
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
    game.endStroke(autoCrossCompletedLines: _autoCrossCompleted);
    _persistGame();
    setState(() {});

    if (!wasWon && game.isWon) {
      HapticFeedback.mediumImpact();
      _clockTimer?.cancel();
      final outcome = await StorageService.instance.recordWin(
        _config.recordKey,
        _elapsedSeconds,
        isPerfect: !_usedUndo,
      );
      final cells = _config.rows * _config.cols;
      final tier = cells >= 300 ? 4 : cells >= 140 ? 3 : cells >= 64 ? 2 : 1;
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: '数织',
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
    _longPressCell = null;
    final game = _game;
    if (game == null || !game.isStrokeActive) return;
    game.cancelStroke();
    setState(() {});
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: '02 · NONOGRAM',
      title: '数织',
      subtitle: '玩法规则、首格锁态手势与常用推理思路',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '每行左侧和每列顶部的数字，表示该行/列中连续涂黑方块的长度及顺序（两段黑块之间至少隔 1 个空白格）。所有行列同时满足提示即通关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '首格锁态画笔 + 长按反切工具 + 轴向锁定',
          body: '涂黑模式下：从空白/叉格起手拖动为批量涂黑，从黑格起手为批量抹黑；打叉模式拖动保护黑格。原地长按约 0.26 秒会震动并临时切换为另一工具（松手即单标，不松手直接拖即可批量涂/叉）。拖动自动锁定横/竖轴向，顶栏实时显示长度 LEN。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '推荐推理思路',
          body: '① 先找数字总和最大的行/列，用“左右极值重叠法”锁定必黑格；② 边缘已确定涂黑时，顺势往内延伸长度；③ 打开「自动补×」，每完成一行/列会自动标叉，极大减少视觉干扰。',
        ),
      ],
      algorithmSubtitle: 'O(L·K) 前后缀动态规划线求解器 + 唯一解筛选',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '为什么不用暴力枚举整行？',
          body: '一行 20 格、5 段提示的组合数可达上万种。本引擎采用前后缀动态规划（DP），单行推导复杂度仅为 O(L × K)，微秒级即可完成。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '前后缀可达表 pref[i][j] & suff[i][j]',
          body: '正向计算前 i 格能否合法匹配前 j 段提示，反向计算后段能否匹配剩余提示。两者结合即可在 O(1) 内判定任意一段提示能否合法落在位置 i。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '差分数组判定必黑与必白格',
          body: '用一维差分数组 O(1) 标记合法黑块区间，统计每个格子的 canBeOne / canBeZero。仅能为黑则锁定为黑，仅能为空则锁定为空。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '行列交替传播验证唯一解',
          body: '后台 Isolate 生成候选图后不断交替传播行列约束，只有通过纯线推导能 100% 唯一确定全部格子的盘面，才会被选为正式题目。',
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
      if (game.puzzle.cols >= 15) {
        minInitialScale = 26.0 / _cellSize;
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Flexible(
              child: Text('数织', overflow: TextOverflow.ellipsis),
            ),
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
              HapticFeedback.selectionClick();
              _viewportController.fitToViewport(forceWholeBoard: true);
            },
            icon: const Icon(Icons.fit_screen_rounded, size: 20),
          ),
          IconButton(
            tooltip: '新题',
            onPressed: () {
              HapticFeedback.lightImpact();
              _loadNewPuzzle(_config);
            },
            icon: const Icon(Icons.refresh_rounded, size: 21),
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
                _HudItem(
                  label: 'TIME',
                  value: formatDuration(_elapsedSeconds),
                ),
                Container(
                  width: 1,
                  height: 24,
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
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                  ),
                InkWell(
                  borderRadius: BorderRadius.circular(3),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _autoCrossCompleted = !_autoCrossCompleted);
                    StorageService.instance
                        .saveNonogramAutoCross(_autoCrossCompleted);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _autoCrossCompleted
                          ? cs.primary.withValues(alpha: 0.14)
                          : cs.surfaceContainer,
                      border: Border.all(
                        color: _autoCrossCompleted
                            ? cs.primary
                            : cs.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      _autoCrossCompleted ? '自动补× 开' : '自动补× 关',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _autoCrossCompleted
                            ? cs.primary
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Edge-to-edge Zoomable Nonogram Canvas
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
                            const Text('正在用 DP 验证唯一解…'),
                          ],
                        ),
                      ),
                    )
                  : ZoomableBoard(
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
                        ),
                      ),
                    ),
            ),
          ),

          // Swiss Bottom Ergonomic Tool Dock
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
                          HapticFeedback.selectionClick();
                          setState(() => _tool = NonogramTool.fill);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ToolButton(
                        selected: _tool == NonogramTool.cross,
                        icon: Icons.close_rounded,
                        label: '打叉',
                        onTap: () {
                          HapticFeedback.selectionClick();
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
                          HapticFeedback.selectionClick();
                          _usedUndo = true;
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
                          HapticFeedback.selectionClick();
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
  });

  final NonogramGameState game;
  final double cellSize;
  final double headerW;
  final double headerH;
  final double clueStep;
  final BoardColors boardColors;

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

    for (var r = 0; r < p.rows; r++) {
      final clues = p.rowClues[r];
      final done = game.isRowSatisfied(r);
      final textColor = done ? boardColors.clueDoneText : boardColors.clueText;
      final cy = headerH + (r + 0.5) * cellSize;

      for (var i = 0; i < clues.length; i++) {
        final num = clues[clues.length - 1 - i];
        final cx = headerW - 6 - (i + 0.5) * clueStep;
        _drawClueNumber(canvas, '$num', Offset(cx, cy), textColor);
      }
    }

    for (var c = 0; c < p.cols; c++) {
      final clues = p.colClues[c];
      final done = game.isColSatisfied(c);
      final textColor = done ? boardColors.clueDoneText : boardColors.clueText;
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
