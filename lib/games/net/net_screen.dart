import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import '../../widgets/zoomable_board.dart';
import 'net_engine.dart';

class NetScreen extends StatefulWidget {
  const NetScreen({super.key, required this.config});

  final NetConfig config;

  @override
  State<NetScreen> createState() => _NetScreenState();
}

class _NetScreenState extends State<NetScreen> {
  static const double _cellSize = 48.0;
  static const Duration _longPressDuration = Duration(milliseconds: 260);

  late NetGameState _game;
  Timer? _clockTimer;
  Timer? _longPressTimer;
  Timer? _hintTimer;
  (int, int)? _pressedCell;
  NetLogicHint? _activeHint;
  bool _longPressFired = false;
  int _elapsedSeconds = 0;

  final ZoomableBoardController _viewportController =
      ZoomableBoardController(padding: 8.0);

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    _hintTimer?.cancel();
    _game = generateNetPuzzle(widget.config);
    _elapsedSeconds = 0;
    _pressedCell = null;
    _activeHint = null;
    _longPressFired = false;
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _game.isWon) return;
      setState(() => _elapsedSeconds++);
    });
    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _viewportController.fitToViewport();
      });
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    _hintTimer?.cancel();
    _viewportController.dispose();
    super.dispose();
  }

  void _clearHint() {
    _hintTimer?.cancel();
    if (_activeHint != null) {
      setState(() => _activeHint = null);
    }
  }

  void _scheduleHintAutoDismiss() {
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(seconds: 14), () {
      if (mounted && _activeHint != null) {
        setState(() => _activeHint = null);
      }
    });
  }

  Future<void> _triggerHint() async {
    if (_game.isWon) return;
    final hint = _game.getLogicHint();
    if (hint == null) return;

    // Avoid double-charging if the exact same hint is already active.
    final sameAsActive = _activeHint != null &&
        _activeHint!.row == hint.row &&
        _activeHint!.col == hint.col &&
        _activeHint!.targetMask == hint.targetMask &&
        _activeHint!.kind == hint.kind;

    if (!hint.isFree && !sameAsActive) {
      final paid = await CurrencyService.instance.spend(1);
      if (!paid) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('灵感点不足（需 1 ◆），通关任意小游戏即可获取 ◆'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    HapticService.selection();
    setState(() => _activeHint = hint);
    _scheduleHintAutoDismiss();
  }

  Future<void> _applyActiveHint() async {
    final hint = _activeHint;
    if (hint == null || _game.isWon) return;
    final changed = _game.rotateCellTo(
      hint.row,
      hint.col,
      hint.targetMask,
      unlockIfLocked: true,
    );
    _hintTimer?.cancel();
    setState(() => _activeHint = null);
    if (!changed) return;
    HapticService.selection();
    if (_game.isWon) {
      await _handleVictory();
    }
  }

  Future<void> _handleVictory() async {
    HapticService.medium();
    _clockTimer?.cancel();
    _hintTimer?.cancel();
    _activeHint = null;
    final outcome = await StorageService.instance.recordWin(
      widget.config.recordKey,
      _elapsedSeconds,
    );
    final cells = widget.config.rows * widget.config.cols;
    final tier = (cells >= 81 ? 3 : cells >= 49 ? 2 : 1) +
        (widget.config.variant == NetVariant.wrap ? 1 : 0);
    final earned = CurrencyService.rewardForPuzzle(
      tier: tier,
      isNewBest: outcome.isNewBest,
    );
    await CurrencyService.instance.award(earned);
    if (!mounted) return;
    setState(() {});
    await showVictoryDialog(
      context,
      gameTitle: '旋转接线',
      difficultyLabel:
          '${widget.config.variant.label} ${widget.config.sizeText} · ${_game.difficulty.tier.label} ${_game.difficulty.score}',
      elapsedSeconds: _elapsedSeconds,
      outcome: outcome,
      extraMetricLabel: '旋转步数',
      extraMetricValue: '${_game.moves}',
      coinsEarned: earned,
      onNewGame: _startNew,
    );
  }

  (int, int)? _cellAt(Offset pt) {
    final c = (pt.dx / _cellSize).floor();
    final r = (pt.dy / _cellSize).floor();
    if (!_game.inBounds(r, c)) return null;
    return (r, c);
  }

  void _onDown(Offset pt, Offset _) {
    if (_game.isWon) return;
    final cell = _cellAt(pt);
    if (cell == null) return;
    _longPressTimer?.cancel();
    _longPressFired = false;
    setState(() => _pressedCell = cell);
    _longPressTimer = Timer(_longPressDuration, () {
      if (!mounted || _pressedCell != cell) return;
      _longPressFired = true;
      _game.toggleLock(cell.$1, cell.$2);
      HapticService.medium();
      setState(() => _pressedCell = null);
    });
  }

  void _onMove(Offset pt, Offset _) {
    if (_pressedCell != null && _cellAt(pt) != _pressedCell) {
      _onCancel();
    }
  }

  Future<void> _onUp(Offset pt, Offset _) async {
    _longPressTimer?.cancel();
    final cell = _pressedCell;
    final fired = _longPressFired;
    setState(() {
      _pressedCell = null;
      _longPressFired = false;
    });
    if (cell == null || fired || _cellAt(pt) != cell) return;

    if (_game.rotateCell(cell.$1, cell.$2)) {
      HapticService.selection();
      if (_activeHint != null &&
          _activeHint!.row == cell.$1 &&
          _activeHint!.col == cell.$2 &&
          _game.masks[_game.indexOf(cell.$1, cell.$2)] ==
              _activeHint!.targetMask) {
        _hintTimer?.cancel();
        _activeHint = null;
      }
      setState(() {});
      if (_game.isWon) {
        await _handleVictory();
      }
    }
  }

  void _onCancel() {
    _longPressTimer?.cancel();
    if (_pressedCell != null || _longPressFired) {
      setState(() {
        _pressedCell = null;
        _longPressFired = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(widget.config.recordKey);
    final contentSize = Size(
      _game.cols * _cellSize,
      _game.rows * _cellSize,
    );
    final hint = _activeHint;

    return PopScope(
      canPop: _game.moves == 0 || _game.isWon,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showExitConfirmDialog(context);
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 60,
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '旋转接线',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${widget.config.variant.label} · ${widget.config.label} ${widget.config.sizeText} · ${_game.difficulty.tier.label} ${_game.difficulty.score}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '新局',
              onPressed: () {
                HapticService.light();
                _startNew();
              },
              icon: const Icon(Icons.refresh_rounded, size: 21),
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
              tooltip: '逻辑提示（1 ◆，盘面冲突免费）',
              onPressed: _game.isWon ? null : _triggerHint,
              icon: Icon(
                Icons.lightbulb_outline_rounded,
                size: 21,
                color: _game.isWon ? null : cs.primary,
              ),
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
                    label: '已连通',
                    value: '${_game.poweredCount}/${_game.masks.length}',
                    accent: true,
                  ),
                  _Sep(color: cs.outlineVariant),
                  _Hud(label: '用时', value: formatDuration(_elapsedSeconds)),
                  _Sep(color: cs.outlineVariant),
                  _Hud(
                    label: '最佳',
                    value: record.bestSeconds != null
                        ? formatDuration(record.bestSeconds!)
                        : '--:--',
                  ),
                  const Spacer(),
                  if (_game.hasLoop)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: cs.error.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '存在环路',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cs.error,
                        ),
                      ),
                    )
                  else
                    ValueListenableBuilder<int>(
                      valueListenable: CurrencyService.instance.balanceNotifier,
                      builder: (_, balance, _) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.10),
                          border: Border.all(
                            color: cs.primary.withValues(alpha: 0.35),
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          '$balance ◆',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: cs.primary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (hint != null)
              _HintBanner(
                hint: hint,
                isCellLocked: _game.locked[_game.indexOf(hint.row, hint.col)],
                onApply: _applyActiveHint,
                onDismiss: _clearHint,
              ),
            Expanded(
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 10),
                child: Container(
                  color: bc.boardBackground,
                  child: ZoomableBoard(
                    controller: _viewportController,
                    contentSize: contentSize,
                    allowSingleFingerPanWhenZoomed: true,
                    onSinglePointerDown: _onDown,
                    onSinglePointerMove: _onMove,
                    onSinglePointerUp: _onUp,
                    onSinglePointerCancel: _onCancel,
                    child: CustomPaint(
                      size: contentSize,
                      painter: _NetPainter(
                        game: _game,
                        cellSize: _cellSize,
                        boardColors: bc,
                        ink: cs.onSurface,
                        accent: cs.primary,
                        errorColor: cs.error,
                        pressedCell: _pressedCell,
                        activeHint: _activeHint,
                      ),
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

class _HintBanner extends StatelessWidget {
  const _HintBanner({
    required this.hint,
    required this.isCellLocked,
    required this.onApply,
    required this.onDismiss,
  });

  final NetLogicHint hint;
  final bool isCellLocked;
  final VoidCallback onApply;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tone = hint.isFree ? cs.error : cs.primary;
    final badgeText = hint.isFree ? '免费纠错' : '${hint.level} 级推理';
    final actionText = isCellLocked ? '解锁修正' : '一键到位';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        border: Border(
          bottom: BorderSide(color: tone.withValues(alpha: 0.35), width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: tone.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: tone,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '第 ${hint.row + 1} 行第 ${hint.col + 1} 列',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  hint.reason,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: tone,
              foregroundColor: hint.isFree ? cs.onError : cs.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            onPressed: onApply,
            child: Text(
              actionText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _NetPainter extends CustomPainter {
  _NetPainter({
    required this.game,
    required this.cellSize,
    required this.boardColors,
    required this.ink,
    required this.accent,
    required this.errorColor,
    required this.pressedCell,
    required this.activeHint,
  });

  final NetGameState game;
  final double cellSize;
  final BoardColors boardColors;
  final Color ink;
  final Color accent;
  final Color errorColor;
  final (int, int)? pressedCell;
  final NetLogicHint? activeHint;

  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = boardColors.gridMinor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    for (var r = 0; r < game.rows; r++) {
      for (var c = 0; c < game.cols; c++) {
        final idx = game.indexOf(r, c);
        final rect = Rect.fromLTWH(
          c * cellSize,
          r * cellSize,
          cellSize,
          cellSize,
        );
        final isLocked = game.locked[idx];
        final isPressed = pressedCell == (r, c);
        final isHinted =
            activeHint != null && activeHint!.row == r && activeHint!.col == c;
        final hintTone =
            (activeHint?.isFree ?? false) ? errorColor : accent;

        canvas.drawRect(
          rect,
          Paint()
            ..color = isLocked
                ? boardColors.cellHidden.withValues(alpha: 0.55)
                : isPressed
                    ? boardColors.highlight
                    : boardColors.cellRevealed,
        );
        if (isHinted) {
          canvas.drawRect(
            rect,
            Paint()..color = hintTone.withValues(alpha: 0.14),
          );
        }
        canvas.drawRect(rect, borderPaint);

        final isPowered = game.powered[idx];
        final pipeColor = isPowered ? accent : ink.withValues(alpha: 0.42);
        final pipePaint = Paint()
          ..color = pipeColor
          ..strokeWidth = cellSize * 0.14
          ..strokeCap = StrokeCap.square;

        final cx = rect.center.dx;
        final cy = rect.center.dy;
        final m = game.masks[idx];

        // Subtle target orientation guide on hinted cell.
        if (isHinted && activeHint!.targetMask != m) {
          final tm = activeHint!.targetMask;
          final ghostPaint = Paint()
            ..color = hintTone.withValues(alpha: 0.28)
            ..strokeWidth = cellSize * 0.16
            ..strokeCap = StrokeCap.square;
          if ((tm & NetDir.up) != 0) {
            canvas.drawLine(Offset(cx, cy), Offset(cx, rect.top), ghostPaint);
          }
          if ((tm & NetDir.right) != 0) {
            canvas.drawLine(
              Offset(cx, cy),
              Offset(rect.right, cy),
              ghostPaint,
            );
          }
          if ((tm & NetDir.down) != 0) {
            canvas.drawLine(
              Offset(cx, cy),
              Offset(cx, rect.bottom),
              ghostPaint,
            );
          }
          if ((tm & NetDir.left) != 0) {
            canvas.drawLine(Offset(cx, cy), Offset(rect.left, cy), ghostPaint);
          }
        }

        if ((m & NetDir.up) != 0) {
          canvas.drawLine(Offset(cx, cy), Offset(cx, rect.top), pipePaint);
        }
        if ((m & NetDir.right) != 0) {
          canvas.drawLine(Offset(cx, cy), Offset(rect.right, cy), pipePaint);
        }
        if ((m & NetDir.down) != 0) {
          canvas.drawLine(Offset(cx, cy), Offset(cx, rect.bottom), pipePaint);
        }
        if ((m & NetDir.left) != 0) {
          canvas.drawLine(Offset(cx, cy), Offset(rect.left, cy), pipePaint);
        }

        if (idx == game.sourceIndex) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(cx, cy),
              width: cellSize * 0.36,
              height: cellSize * 0.36,
            ),
            Paint()..color = accent,
          );
        } else if (game.isTerminal(idx)) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(cx, cy),
              width: cellSize * 0.28,
              height: cellSize * 0.28,
            ),
            Paint()..color = isPowered ? accent : ink.withValues(alpha: 0.55),
          );
        }

        if (isHinted) {
          canvas.drawRect(
            rect.deflate(1.5),
            Paint()
              ..color = hintTone
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _NetPainter oldDelegate) => true;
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
