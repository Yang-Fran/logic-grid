import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'loopover_engine.dart';

export 'loopover_hub_screen.dart';

class LoopoverScreen extends StatefulWidget {
  const LoopoverScreen({super.key, this.config = LoopoverConfig.s4});

  final LoopoverConfig config;

  @override
  State<LoopoverScreen> createState() => _LoopoverScreenState();
}

class _LoopoverScreenState extends State<LoopoverScreen> {
  late LoopoverGameState _game;
  Timer? _clock;
  int _elapsed = 0;
  bool _wonHandled = false;

  int? _dragRow;
  int? _dragCol;
  bool? _dragHorizontal;
  double _accum = 0;

  static const _rowColors = [
    Color(0xFF2563EB),
    Color(0xFF16A34A),
    Color(0xFFD97706),
    Color(0xFFDC2626),
    Color(0xFF7C3AED),
  ];

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clock?.cancel();
    _elapsed = 0;
    _wonHandled = false;
    _game = LoopoverGameState.generate(widget.config.size);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_game.isWon && _game.moves > 0) {
        setState(() => _elapsed++);
      }
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _checkWin() async {
    if (_wonHandled || !_game.isWon) return;
    _wonHandled = true;
    _clock?.cancel();
    HapticService.medium();
    final outcome = await StorageService.instance.recordWin(
      widget.config.recordKey,
      _elapsed,
    );
    final tier = widget.config.size >= 5 ? 3 : widget.config.size >= 4 ? 2 : 1;
    final earned = CurrencyService.rewardForPuzzle(
      tier: tier,
      isNewBest: outcome.isNewBest,
    );
    await CurrencyService.instance.award(earned);
    if (!mounted) return;
    await showVictoryDialog(
      context,
      gameTitle: '环面滑块',
      difficultyLabel: widget.config.displayBadge,
      elapsedSeconds: _elapsed,
      outcome: outcome,
      extraMetricLabel: '步数',
      extraMetricValue: '${_game.moves}',
      coinsEarned: earned,
      onNewGame: _startNew,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final n = widget.config.size;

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
                '环面滑块',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.config.displayBadge,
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border.symmetric(
                  horizontal: BorderSide(color: cs.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    '用时 ${formatDuration(_elapsed)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurface,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '步数 ${_game.moves}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: bc.boardBackground,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = 5.0;
                      final boardSide = constraints.maxWidth;
                      final cellStep = boardSide / n;
                      final tileSize = cellStep - gap;

                      Widget buildTile(int val, int targetIdx) {
                        final homeRow = (val - 1) ~/ n;
                        final rowTint =
                            _rowColors[homeRow % _rowColors.length];
                        final inPlace = val == targetIdx + 1;
                        return Container(
                          decoration: BoxDecoration(
                            color: rowTint.withValues(
                              alpha: inPlace ? 0.24 : 0.09,
                            ),
                            border: Border.all(
                              color: inPlace ? rowTint : cs.outlineVariant,
                              width: inPlace ? 1.5 : 1.0,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$val',
                            style: TextStyle(
                              fontSize: n == 3 ? 28 : n == 4 ? 22 : 18,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: inPlace ? rowTint : cs.onSurface,
                            ),
                          ),
                        );
                      }

                      final tileWidgets = <Widget>[];
                      for (var r = 0; r < n; r++) {
                        for (var c = 0; c < n; c++) {
                          final idx = r * n + c;
                          final val = _game.tiles[idx];
                          final movingRow =
                              _dragHorizontal == true && _dragRow == r;
                          final movingCol =
                              _dragHorizontal == false && _dragCol == c;
                          final dx = movingRow ? _accum : 0.0;
                          final dy = movingCol ? _accum : 0.0;
                          final baseLeft = c * cellStep + gap / 2;
                          final baseTop = r * cellStep + gap / 2;

                          tileWidgets.add(
                            Positioned(
                              left: baseLeft + dx,
                              top: baseTop + dy,
                              width: tileSize,
                              height: tileSize,
                              child: buildTile(val, idx),
                            ),
                          );

                          // Wrap-around ghost tile entering from opposite edge!
                          if (movingRow && dx != 0) {
                            final wrapDx =
                                dx > 0 ? dx - boardSide : dx + boardSide;
                            tileWidgets.add(
                              Positioned(
                                left: baseLeft + wrapDx,
                                top: baseTop,
                                width: tileSize,
                                height: tileSize,
                                child: buildTile(val, idx),
                              ),
                            );
                          } else if (movingCol && dy != 0) {
                            final wrapDy =
                                dy > 0 ? dy - boardSide : dy + boardSide;
                            tileWidgets.add(
                              Positioned(
                                left: baseLeft,
                                top: baseTop + wrapDy,
                                width: tileSize,
                                height: tileSize,
                                child: buildTile(val, idx),
                              ),
                            );
                          }
                        }
                      }

                      return GestureDetector(
                        onPanStart: (d) {
                          if (_game.isWon) return;
                          _dragCol = (d.localPosition.dx / cellStep)
                              .floor()
                              .clamp(0, n - 1);
                          _dragRow = (d.localPosition.dy / cellStep)
                              .floor()
                              .clamp(0, n - 1);
                          _dragHorizontal = null;
                          _accum = 0;
                        },
                        onPanUpdate: (d) {
                          if (_game.isWon ||
                              _dragRow == null ||
                              _dragCol == null) {
                            return;
                          }
                          if (_dragHorizontal == null) {
                            if (d.delta.distance < 3) return;
                            _dragHorizontal =
                                d.delta.dx.abs() >= d.delta.dy.abs();
                          }
                          _accum += _dragHorizontal! ? d.delta.dx : d.delta.dy;
                          // Seamless wrap commit every full cellStep (zero jump!)
                          while (_accum.abs() >= cellStep) {
                            final dir = _accum > 0 ? 1 : -1;
                            _accum -= dir * cellStep;
                            if (_dragHorizontal!) {
                              _game.shiftRow(_dragRow!, dir);
                            } else {
                              _game.shiftCol(_dragCol!, dir);
                            }
                            HapticService.selection();
                          }
                          setState(() {});
                        },
                        onPanEnd: (_) {
                          if (_game.isWon) return;
                          if (_dragHorizontal != null &&
                              _accum.abs() >= cellStep * 0.42) {
                            final dir = _accum > 0 ? 1 : -1;
                            if (_dragHorizontal!) {
                              _game.shiftRow(_dragRow!, dir);
                            } else {
                              _game.shiftCol(_dragCol!, dir);
                            }
                            HapticService.selection();
                          }
                          setState(() {
                            _dragRow = null;
                            _dragCol = null;
                            _dragHorizontal = null;
                            _accum = 0;
                          });
                          _checkWin();
                        },
                        child: ClipRect(
                          child: Stack(children: tileWidgets),
                        ),
                      );
                    },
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
