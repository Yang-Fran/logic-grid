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
  (int, int)? _pressedCell;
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
    _game = generateNetPuzzle(widget.config);
    _elapsedSeconds = 0;
    _pressedCell = null;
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
    _viewportController.dispose();
    super.dispose();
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
      setState(() {});
      if (_game.isWon) {
        HapticService.medium();
        _clockTimer?.cancel();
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
          difficultyLabel: '${widget.config.variant.label} ${widget.config.sizeText}',
          elapsedSeconds: _elapsedSeconds,
          outcome: outcome,
          extraMetricLabel: '旋转步数',
          extraMetricValue: '${_game.moves}',
          coinsEarned: earned,
          onNewGame: _startNew,
        );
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

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'NET',
      title: '旋转接线',
      subtitle: '接通全盘电源的规则与技巧',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '轻点方格顺时针旋转 90°，将所有终端方块全部连通到正中央的电源节点，且整个网络不能出现闭合环路。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '长按锁定已确定方块',
          body: '确认某个管道方向无误后，长按 0.26 秒可将其锁定（底色微暗），防止后续操作误转。',
        ),
      ],
      algorithmSubtitle: '随机生成树逆向打乱 + 实时 DFS 通电检测',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '无四通随机生成树',
          body: '从中心电源出发构建限制最大度数为 3 的随机生成树，保证 100% 无环且全连通，再随机旋转每格 0–3 次生成题目。',
        ),
      ],
    );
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
              child: Text('旋转接线', overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${widget.config.label} ${widget.config.sizeText}',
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
            tooltip: '适配全盘',
            onPressed: () {
              HapticService.selection();
              _viewportController.fitToViewport(forceWholeBoard: true);
            },
            icon: const Icon(Icons.fit_screen_rounded, size: 20),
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
                _Hud(
                  label: 'LINKED',
                  value: '${_game.poweredCount}/${_game.masks.length}',
                  accent: true,
                ),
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
                if (_game.hasLoop)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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
                  ),
              ],
            ),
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
                      pressedCell: _pressedCell,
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

class _NetPainter extends CustomPainter {
  _NetPainter({
    required this.game,
    required this.cellSize,
    required this.boardColors,
    required this.ink,
    required this.accent,
    required this.pressedCell,
  });

  final NetGameState game;
  final double cellSize;
  final BoardColors boardColors;
  final Color ink;
  final Color accent;
  final (int, int)? pressedCell;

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

        canvas.drawRect(
          rect,
          Paint()
            ..color = isLocked
                ? boardColors.cellHidden.withValues(alpha: 0.55)
                : isPressed
                    ? boardColors.highlight
                    : boardColors.cellRevealed,
        );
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
