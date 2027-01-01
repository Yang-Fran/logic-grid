import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/rating_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import '../../widgets/zoomable_board.dart';
import 'minesweeper_engine.dart';

class MinesweeperScreen extends StatefulWidget {
  const MinesweeperScreen({
    super.key,
    this.initialConfig,
    this.resumeSaved = false,
  });

  final MinesweeperConfig? initialConfig;
  final bool resumeSaved;

  @override
  State<MinesweeperScreen> createState() => _MinesweeperScreenState();
}

class _MinesweeperScreenState extends State<MinesweeperScreen> {
  static const String _saveKey = 'minesweeper';
  static const double _cellSize = 36.0;
  static const Duration _longPressDuration = Duration(milliseconds: 230);

  late MinesweeperConfig _config;
  late MinesweeperBoard _board;
  late MinesweeperInputMode _inputMode;
  final ZoomableBoardController _viewportController =
      ZoomableBoardController(padding: 6.0);

  Timer? _clockTimer;
  int _elapsedSeconds = 0;

  Timer? _longPressTimer;
  (int, int)? _pressedCell;
  bool _longPressFired = false;

  // Active logic hint overlay
  MinesweeperHint? _activeHint;
  bool _hintShowTarget = false;

  // Revive state: spending 1 ◆ to undo an explosion forfeits this game's reward
  bool _revivedThisGame = false;
  bool _lossRecorded = false;

  @override
  void initState() {
    super.initState();
    final savedMode = StorageService.instance.loadMinesInputMode();
    _inputMode = savedMode == MinesweeperInputMode.tapFlag.name
        ? MinesweeperInputMode.tapFlag
        : MinesweeperInputMode.tapReveal;

    if (widget.resumeSaved && _tryRestoreSave()) {
      if (_board.status == MinesweeperStatus.playing) {
        _startClock();
      }
    } else {
      _config = widget.initialConfig ?? MinesweeperConfig.beginner;
      _board = MinesweeperBoard.empty(_config);
      if (_config.variant != MinesweeperVariant.classic) {
        _generatePreRevealedStart();
      }
    }
  }

  bool _tryRestoreSave() {
    final data = StorageService.instance.loadSave(_saveKey);
    if (data == null) return false;
    try {
      _config = MinesweeperConfig.fromJson(
        data['config'] as Map<String, dynamic>,
      );
      _board = MinesweeperBoard.fromJson(
        data['board'] as Map<String, dynamic>,
      );
      _elapsedSeconds = (data['elapsedSeconds'] as int?) ?? 0;
      _revivedThisGame = (data['revivedThisGame'] as bool?) ?? false;
      _lossRecorded = false;
      return _board.status == MinesweeperStatus.playing;
    } catch (_) {
      return false;
    }
  }

  void _persistBoard() {
    if (_board.status == MinesweeperStatus.playing) {
      StorageService.instance.writeSave(_saveKey, {
        'config': _config.toJson(),
        'board': _board.toJson(),
        'elapsedSeconds': _elapsedSeconds,
        'revivedThisGame': _revivedThisGame,
      });
    } else if (_board.status == MinesweeperStatus.won ||
        _board.status == MinesweeperStatus.lost) {
      StorageService.instance.clearSave(_saveKey);
    }
  }

  @override
  void dispose() {
    if (_board.status == MinesweeperStatus.lost && !_lossRecorded) {
      _lossRecorded = true;
      StorageService.instance.recordLoss(_config.recordKey);
    }
    _persistBoard();
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    _viewportController.dispose();
    super.dispose();
  }

  void _clearHint() {
    if (_activeHint != null) {
      _activeHint = null;
      _hintShowTarget = false;
    }
  }

  void _startNewGame([MinesweeperConfig? config]) {
    // Record loss if exiting a lost board or abandoning an actively played board.
    if (_board.status == MinesweeperStatus.lost && !_lossRecorded) {
      _lossRecorded = true;
      StorageService.instance.recordLoss(_config.recordKey);
    } else if (_board.status == MinesweeperStatus.playing &&
        (_board.revealedCount > _board.preRevealedCount + 1 ||
            _board.flagCount > 0)) {
      StorageService.instance.recordLoss(_config.recordKey);
    }
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    StorageService.instance.clearSave(_saveKey);
    setState(() {
      if (config != null) _config = config;
      _board = MinesweeperBoard.empty(_config);
      _elapsedSeconds = 0;
      _pressedCell = null;
      _longPressFired = false;
      _revivedThisGame = false;
      _lossRecorded = false;
      _clearHint();
    });
    if (_config.variant != MinesweeperVariant.classic) {
      _generatePreRevealedStart();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _viewportController.fitToViewport();
      });
    }
  }

  Future<void> _generatePreRevealedStart() async {
    final targetConfig = _config;
    setState(() => _board.status = MinesweeperStatus.generating);

    final generated = await generatePreRevealedBoardAsync(config: targetConfig);
    if (!mounted || _config != targetConfig) return;
    setState(() => _board = generated);
    _startClock();
    _persistBoard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewportController.fitToViewport();
    });
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_board.status == MinesweeperStatus.playing) {
        setState(() => _elapsedSeconds++);
      } else {
        _clockTimer?.cancel();
      }
    });
  }

  (int, int)? _cellAt(Offset contentPoint) {
    final c = (contentPoint.dx / _cellSize).floor();
    final r = (contentPoint.dy / _cellSize).floor();
    if (!_board.inBounds(r, c)) return null;
    return (r, c);
  }

  void _onPointerDown(Offset contentPoint, Offset _) {
    if (_board.status == MinesweeperStatus.won ||
        _board.status == MinesweeperStatus.lost ||
        _board.status == MinesweeperStatus.generating) {
      return;
    }

    final cell = _cellAt(contentPoint);
    if (cell == null) return;

    _longPressTimer?.cancel();
    _longPressFired = false;
    setState(() => _pressedCell = cell);

    if (_board.status == MinesweeperStatus.playing) {
      _longPressTimer = Timer(_longPressDuration, () {
        if (!mounted || _pressedCell != cell) return;
        _longPressFired = true;
        _executeLongPress(cell.$1, cell.$2);
      });
    }
  }

  void _onPointerMove(Offset contentPoint, Offset _) {
    if (_pressedCell == null) return;
    if (_cellAt(contentPoint) != _pressedCell) {
      _cancelSinglePointer();
    }
  }

  void _onPointerUp(Offset contentPoint, Offset _) {
    _longPressTimer?.cancel();
    final cell = _pressedCell;
    final alreadyFired = _longPressFired;
    setState(() {
      _pressedCell = null;
      _longPressFired = false;
    });
    if (cell == null || alreadyFired) return;
    if (_cellAt(contentPoint) != cell) return;
    _executeTap(cell.$1, cell.$2);
  }

  void _cancelSinglePointer() {
    _longPressTimer?.cancel();
    if (_pressedCell != null || _longPressFired) {
      setState(() {
        _pressedCell = null;
        _longPressFired = false;
      });
    }
  }

  Future<void> _executeTap(int r, int c) async {
    if (_board.status == MinesweeperStatus.ready) {
      await _generateAndStart(r, c);
      return;
    }
    if (_board.status != MinesweeperStatus.playing) return;

    final idx = _board.indexOf(r, c);
    if (_board.revealed[idx]) {
      final changed = _board.chord(r, c);
      if (changed) {
        _clearHint();
        _handleOutcome();
        setState(() {});
      }
      return;
    }

    if (_inputMode == MinesweeperInputMode.tapReveal) {
      final changed = _board.reveal(r, c);
      if (changed) {
        _clearHint();
        _handleOutcome();
        setState(() {});
      }
    } else {
      final changed = _board.toggleFlag(r, c);
      if (changed) {
        _clearHint();
        HapticService.selection();
        _persistBoard();
        setState(() {});
      }
    }
  }

  void _executeLongPress(int r, int c) {
    if (_board.status != MinesweeperStatus.playing) return;
    final idx = _board.indexOf(r, c);
    if (_board.revealed[idx]) {
      final changed = _board.chord(r, c);
      if (changed) {
        _clearHint();
        _handleOutcome();
        setState(() => _pressedCell = null);
      }
      return;
    }

    if (_inputMode == MinesweeperInputMode.tapReveal) {
      final changed = _board.toggleFlag(r, c);
      if (changed) {
        _clearHint();
        HapticService.medium();
        _persistBoard();
        setState(() => _pressedCell = null);
      }
    } else {
      final changed = _board.reveal(r, c);
      if (changed) {
        _clearHint();
        _handleOutcome();
        setState(() => _pressedCell = null);
      }
    }
  }

  Future<void> _generateAndStart(int safeR, int safeC) async {
    final targetConfig = _config;
    setState(() => _board.status = MinesweeperStatus.generating);
    HapticService.light();

    final generated = await generateNoGuessBoardAsync(
      config: targetConfig,
      safeR: safeR,
      safeC: safeC,
    );

    if (!mounted || _config != targetConfig) return;
    setState(() {
      _board = generated;
    });
    if (_board.status == MinesweeperStatus.playing) {
      _startClock();
      _persistBoard();
    } else {
      _handleOutcome();
    }
  }

  Future<void> _handleOutcome() async {
    _persistBoard();
    if (_board.status == MinesweeperStatus.lost) {
      HapticService.heavy();
      _clockTimer?.cancel();
      // Loss recording is deferred until the player peeks all mines, restarts, or leaves,
      // so spending 1 ◆ to undo the explosion won't falsely count as a loss.
    } else if (_board.status == MinesweeperStatus.won) {
      HapticService.medium();
      _clockTimer?.cancel();
      final threeBv = _board.compute3BV();
      final threeBvPerSec = threeBv / math.max(1, _elapsedSeconds);
      final outcome = await StorageService.instance.recordWin(
        _config.recordKey,
        _elapsedSeconds,
        threeBvPerSec: threeBvPerSec,
        minesCleared: _board.mineCount,
      );
      final tier = switch (_config.variant) {
        MinesweeperVariant.hell => 4,
        MinesweeperVariant.brainburner => 3,
        MinesweeperVariant.classic => _board.mineCount >= 80
            ? 4
            : _board.mineCount >= 35
                ? 3
                : _board.mineCount >= 18
                    ? 2
                    : 1,
      };
      final earned = _revivedThisGame
          ? 0
          : CurrencyService.rewardForPuzzle(
              tier: tier,
              isNewBest: outcome.isNewBest,
            );
      if (earned > 0) {
        await CurrencyService.instance.award(earned);
      }

      // 排位结算：题目难度由求解器画像经标定映射到统一 Elo 量纲。
      // 影子模式下只计算、不落盘，UI 也不展示分数变化。
      final ratingResult = await RatingService.instance.recordResult(
        gameId: 'minesweeper',
        puzzleRating:
            toPuzzleRating(analyzeMinesweeperDifficulty(_board)).rating,
        won: true,
        mistakes: _revivedThisGame ? 1 : 0,
      );

      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: _screenTitle,
        difficultyLabel: _config.displayBadge,
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '3BV/s',
        extraMetricValue: threeBvPerSec.toStringAsFixed(2),
        coinsEarned: earned,
        ratingResult: ratingResult,
        onNewGame: _startNewGame,
      );
    } else {
      HapticService.light();
    }
  }

  Future<void> _undoExplosion() async {
    if (!_board.canUndoExplosion) return;
    final paid = await CurrencyService.instance.spend(1);
    if (!paid) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('灵感点不足，通关任意小游戏即可获取 ◆')),
      );
      return;
    }
    HapticService.medium();
    setState(() {
      _board.undoExplosion();
      _revivedThisGame = true;
      _clearHint();
    });
    _startClock();
    _persistBoard();
  }

  void _revealAllMinesOnLoss() {
    if (!_lossRecorded) {
      _lossRecorded = true;
      StorageService.instance.recordLoss(_config.recordKey);
    }
    HapticService.selection();
    setState(() => _board.revealAllMines());
  }

  Future<void> _openHintSheet() async {
    if (_board.status != MinesweeperStatus.playing) return;
    final hint = findLogicalHint(_board);
    if (hint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('当前没有可推导的新提示')),
      );
      return;
    }

    // Wrong flag conflict is always reported for FREE!
    if (hint.hasConflict) {
      HapticService.heavy();
      setState(() {
        _activeHint = hint;
        _hintShowTarget = false;
      });
      return;
    }

    final cs = Theme.of(context).colorScheme;
    final alreadyLight = _activeHint != null &&
        !_activeHint!.hasConflict &&
        !_hintShowTarget;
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
                '按获取信息量消耗灵感点，当前可推层级：${hint.tier.label}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (!alreadyLight) ...[
                _HintOptionTile(
                  title: '轻提示 · 高亮相关线索数字',
                  subtitle: '指出推理层级并框出参与推导的数字，结论留给你自己推',
                  cost: 1,
                  canAfford: balance >= 1,
                  onTap: () => Navigator.of(ctx).pop('light'),
                ),
                const SizedBox(height: 8),
              ],
              _HintOptionTile(
                title: alreadyLight ? '展开完整提示 · 标出目标格' : '完整提示 · 线索 + 目标结论',
                subtitle: '高亮线索数字，同时直接标出下一步必安全或必雷的目标格',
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
    });
  }

  String get _screenTitle => switch (_config.variant) {
        MinesweeperVariant.classic => '无猜扫雷',
        MinesweeperVariant.brainburner => '烧脑扫雷',
        MinesweeperVariant.hell => '地狱残局',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(_config.recordKey);
    final contentSize = Size(
      _board.cols * _cellSize,
      _board.rows * _cellSize,
    );
    final minScale = _board.cols >= 16 ? 28.0 / _cellSize : 0.0;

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
              _config.subtitleText,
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
            tooltip: '适配全盘',
            onPressed: () {
              HapticService.selection();
              _viewportController.fitToViewport(forceWholeBoard: true);
            },
            icon: const Icon(Icons.fit_screen_rounded, size: 20),
          ),
          IconButton(
            tooltip: '逻辑提示',
            onPressed: _board.status == MinesweeperStatus.playing
                ? _openHintSheet
                : null,
            icon: Icon(
              Icons.lightbulb_outline_rounded,
              size: 20,
              color: _board.status == MinesweeperStatus.playing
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
                _HudItem(
                  label: 'MINES',
                  value: '${_board.remainingMines}',
                  accentColor: bc.flagColor,
                ),
                _HudDivider(color: cs.outlineVariant),
                _HudItem(
                  label: 'TIME',
                  value: formatDuration(_elapsedSeconds),
                ),
                _HudDivider(color: cs.outlineVariant),
                _HudItem(
                  label: 'BEST',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
                const Spacer(),
                if (_revivedThisGame &&
                    _board.status == MinesweeperStatus.playing)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      border: Border.all(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '无收益',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (_board.status == MinesweeperStatus.playing &&
                    _board.maxLogicTier >= 2)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      border: Border.all(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      'L${_board.maxLogicTier}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: cs.primary,
                      ),
                    ),
                  ),
                _StatusTag(status: _board.status),
              ],
            ),
          ),

          // Edge-to-edge Swiss board viewport (hint floats inside Stack so board never shifts!)
          Expanded(
            child: Container(
              color: bc.boardBackground,
              child: Stack(
                children: [
                  ZoomableBoard(
                    controller: _viewportController,
                    contentSize: contentSize,
                    minInitialScale: minScale,
                    allowSingleFingerPanWhenZoomed: true,
                    onSinglePointerDown: _onPointerDown,
                    onSinglePointerMove: _onPointerMove,
                    onSinglePointerUp: _onPointerUp,
                    onSinglePointerCancel: _cancelSinglePointer,
                    child: CustomPaint(
                      size: contentSize,
                      painter: _MinesweeperPainter(
                        board: _board,
                        cellSize: _cellSize,
                        boardColors: bc,
                        brightness: Theme.of(context).brightness,
                        pressedCell: _pressedCell,
                        accentColor: cs.primary,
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
                                              : (_activeHint!
                                                      .clueIndices.isNotEmpty
                                                  ? '请观察高亮的 ${_activeHint!.clueIndices.length} 个线索数字（再点 💡 可看结论）'
                                                  : '请结合顶部剩余雷数推演（再点 💡 可看结论）')),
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
                  if (_board.status == MinesweeperStatus.lost &&
                      _board.canUndoExplosion)
                    Positioned(
                      bottom: 12,
                      left: 12,
                      right: 12,
                      child: Material(
                        elevation: 5,
                        color: cs.surfaceContainerLowest,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                          side: BorderSide(color: cs.error, width: 1.4),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 16,
                                    color: cs.error,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '踩到地雷',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: cs.error,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '余额 ◆ ${CurrencyService.instance.balance}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: cs.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '消耗 1 ◆ 撤回此步继续游戏（本局通关不获得灵感点收益）',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                      ),
                                      onPressed:
                                          CurrencyService.instance.balance >= 1
                                              ? _undoExplosion
                                              : null,
                                      child: const Text(
                                        '撤回一步 · -1 ◆',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    onPressed: _revealAllMinesOnLoss,
                                    child: const Text(
                                      '看全盘',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    onPressed: () {
                                      HapticService.light();
                                      _startNewGame();
                                    },
                                    child: const Text(
                                      '重开',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_board.status == MinesweeperStatus.generating)
                    Container(
                      color: cs.surface.withValues(alpha: 0.7),
                      alignment: Alignment.center,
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
                            Text(
                              _config.variant == MinesweeperVariant.hell
                                  ? '正在构造高深度无猜残局…'
                                  : '正在校验无猜盘面…',
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Crisp Swiss bottom dock: Mode Invert button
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
                child: _ModeInvertBar(
                  mode: _inputMode,
                  onToggle: () {
                    HapticService.selection();
                    final next = _inputMode == MinesweeperInputMode.tapReveal
                        ? MinesweeperInputMode.tapFlag
                        : MinesweeperInputMode.tapReveal;
                    setState(() => _inputMode = next);
                    StorageService.instance.saveMinesInputMode(next.name);
                  },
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
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

class _ModeInvertBar extends StatelessWidget {
  const _ModeInvertBar({
    required this.mode,
    required this.onToggle,
  });

  final MinesweeperInputMode mode;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final isTapReveal = mode == MinesweeperInputMode.tapReveal;

    return Material(
      color: isTapReveal
          ? cs.surfaceContainerLow
          : bc.flagColor.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(
          color: isTapReveal ? cs.outlineVariant : bc.flagColor,
          width: isTapReveal ? 1 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isTapReveal ? cs.primary : bc.flagColor,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Icon(
                  isTapReveal ? Icons.touch_app_rounded : Icons.flag_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isTapReveal ? '点按开格 · 长按标旗' : '点按标旗 · 长按开格',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '点击切换操作模式 · 点数字快捷开格',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.swap_horiz_rounded,
                size: 18,
                color: isTapReveal ? cs.onSurfaceVariant : bc.flagColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudItem extends StatelessWidget {
  const _HudItem({
    required this.label,
    required this.value,
    this.accentColor,
  });

  final String label;
  final String value;
  final Color? accentColor;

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
            color: accentColor ?? cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _HudDivider extends StatelessWidget {
  const _HudDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: color,
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status});

  final MinesweeperStatus status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (String text, Color bg, Color fg) = switch (status) {
      MinesweeperStatus.ready => ('READY', cs.surfaceContainer, cs.onSurfaceVariant),
      MinesweeperStatus.generating => ('SOLVING', cs.surfaceContainer, cs.primary),
      MinesweeperStatus.playing => ('ACTIVE', cs.surfaceContainer, cs.onSurfaceVariant),
      MinesweeperStatus.won => ('CLEAR', cs.primary, cs.onPrimary),
      MinesweeperStatus.lost => ('MINE', cs.error, cs.onError),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: fg,
        ),
      ),
    );
  }
}

class _MinesweeperPainter extends CustomPainter {
  _MinesweeperPainter({
    required this.board,
    required this.cellSize,
    required this.boardColors,
    required this.brightness,
    required this.pressedCell,
    required this.accentColor,
    required this.hint,
    required this.hintShowTarget,
  });

  final MinesweeperBoard board;
  final double cellSize;
  final BoardColors boardColors;
  final Brightness brightness;
  final (int, int)? pressedCell;
  final Color accentColor;
  final MinesweeperHint? hint;
  final bool hintShowTarget;

  static const _lightNumberColors = <Color>[
    Colors.transparent,
    Color(0xFF1D4ED8),
    Color(0xFF15803D),
    Color(0xFFDC2626),
    Color(0xFF4338CA),
    Color(0xFF991B1B),
    Color(0xFF0F766E),
    Color(0xFF141619),
    Color(0xFF6B7280),
  ];

  static const _darkNumberColors = <Color>[
    Colors.transparent,
    Color(0xFF60A5FA),
    Color(0xFF4ADE80),
    Color(0xFFF87171),
    Color(0xFFA5B4FC),
    Color(0xFFFCA5A5),
    Color(0xFF2DD4BF),
    Color(0xFFE5E7EB),
    Color(0xFF9CA3AF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final numColors =
        brightness == Brightness.dark ? _darkNumberColors : _lightNumberColors;

    final hiddenPaint = Paint()..color = boardColors.cellHidden;
    final pressedPaint = Paint()
      ..color = Color.lerp(
        boardColors.cellHidden,
        boardColors.cellRevealed,
        0.55,
      )!;
    final revealedPaint = Paint()..color = boardColors.cellRevealed;
    final dangerPaint = Paint()..color = boardColors.dangerBg;

    final hiddenBorderPaint = Paint()
      ..color = boardColors.cellHiddenBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final revealedBorderPaint = Paint()
      ..color = boardColors.cellRevealedBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    final flagPaint = Paint()..color = boardColors.flagColor;
    final polePaint = Paint()
      ..color = boardColors.clueText
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square;
    final minePaint = Paint()..color = boardColors.mineColor;

    final clueHighlightSet = hint != null && !hint!.hasConflict
        ? hint!.clueIndices.toSet()
        : const <int>{};
    final targetHighlightIdx =
        (hint != null && !hint!.hasConflict && hintShowTarget)
            ? hint!.targetIndex
            : -1;

    const rrectRadius = Radius.circular(2.0);
    const gap = 0.8;

    for (var r = 0; r < board.rows; r++) {
      for (var c = 0; c < board.cols; c++) {
        final idx = board.indexOf(r, c);
        final rect = Rect.fromLTWH(
          c * cellSize + gap,
          r * cellSize + gap,
          cellSize - gap * 2,
          cellSize - gap * 2,
        );
        final rrect = RRect.fromRectAndRadius(rect, rrectRadius);

        if (board.revealed[idx]) {
          final isExploded = board.explodedIndex == idx;
          final isClueHint = clueHighlightSet.contains(idx);
          canvas.drawRRect(
            rrect,
            isExploded
                ? dangerPaint
                : isClueHint
                    ? (Paint()..color = accentColor.withValues(alpha: 0.16))
                    : revealedPaint,
          );
          canvas.drawRRect(
            rrect,
            isClueHint
                ? (Paint()
                  ..color = accentColor
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2.0)
                : revealedBorderPaint,
          );

          if (board.mines[idx]) {
            _drawMine(canvas, rect, minePaint);
          } else if (board.adjacent[idx] > 0) {
            final n = board.adjacent[idx];
            final tp = TextPainter(
              text: TextSpan(
                text: '$n',
                style: TextStyle(
                  color: numColors[n],
                  fontSize: cellSize * 0.56,
                  fontWeight: FontWeight.w800,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            tp.paint(
              canvas,
              Offset(
                rect.center.dx - tp.width / 2,
                rect.center.dy - tp.height / 2,
              ),
            );
          }
        } else {
          final isPressed = pressedCell == (r, c);
          final isTargetHint = idx == targetHighlightIdx;
          canvas.drawRRect(rrect, isPressed ? pressedPaint : hiddenPaint);
          canvas.drawRRect(
            rrect,
            isTargetHint
                ? (Paint()
                  ..color = hint!.isMine
                      ? boardColors.flagColor
                      : const Color(0xFF16A34A)
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2.4)
                : hiddenBorderPaint,
          );

          if (board.flagged[idx]) {
            _drawFlag(canvas, rect, flagPaint, polePaint);
          }
        }
      }
    }
  }

  void _drawFlag(Canvas canvas, Rect rect, Paint flagPaint, Paint polePaint) {
    final cx = rect.center.dx;
    final top = rect.top + rect.height * 0.2;
    final bottom = rect.bottom - rect.height * 0.2;
    final poleX = cx - rect.width * 0.12;

    canvas.drawLine(Offset(poleX, top), Offset(poleX, bottom), polePaint);

    final path = Path()
      ..moveTo(poleX, top)
      ..lineTo(poleX + rect.width * 0.38, top + rect.height * 0.16)
      ..lineTo(poleX, top + rect.height * 0.32)
      ..close();
    canvas.drawPath(path, flagPaint);
  }

  void _drawMine(Canvas canvas, Rect rect, Paint minePaint) {
    final center = rect.center;
    final radius = rect.width * 0.21;
    canvas.drawCircle(center, radius, minePaint);

    final spikePaint = Paint()
      ..color = minePaint.color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.square;
    final s = rect.width * 0.34;
    canvas.drawLine(
      Offset(center.dx - s, center.dy),
      Offset(center.dx + s, center.dy),
      spikePaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - s),
      Offset(center.dx, center.dy + s),
      spikePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MinesweeperPainter oldDelegate) => true;
}
