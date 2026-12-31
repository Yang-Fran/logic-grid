import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'fifteen_engine.dart';

export 'fifteen_hub_screen.dart';

class FifteenScreen extends StatefulWidget {
  const FifteenScreen({super.key, this.config = FifteenConfig.s4});

  final FifteenConfig config;

  @override
  State<FifteenScreen> createState() => _FifteenScreenState();
}

class _FifteenScreenState extends State<FifteenScreen> {
  late FifteenGameState _game;
  Timer? _clock;
  int _elapsed = 0;
  Offset _dragDelta = Offset.zero;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clock?.cancel();
    _elapsed = 0;
    _game = FifteenGameState.generate(widget.config.size);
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

  Future<void> _afterMove() async {
    HapticService.selection();
    setState(() {});
    if (_game.isWon) {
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
        gameTitle: '数字华容道',
        difficultyLabel: widget.config.displayBadge,
        elapsedSeconds: _elapsed,
        outcome: outcome,
        extraMetricLabel: '步数',
        extraMetricValue: '${_game.moves}',
        coinsEarned: earned,
        onNewGame: _startNew,
      );
    }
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
                '数字华容道',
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
                  fontFeatures: const [FontFeature.tabularFigures()],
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
              child: GestureDetector(
                onPanStart: (_) => _dragDelta = Offset.zero,
                onPanUpdate: (d) => _dragDelta += d.delta,
                onPanEnd: (_) {
                  if (_dragDelta.distance < 24) return;
                  final moved = _dragDelta.dx.abs() >= _dragDelta.dy.abs()
                      ? _game.swipe(0, _dragDelta.dx > 0 ? 1 : -1)
                      : _game.swipe(_dragDelta.dy > 0 ? 1 : -1, 0);
                  if (moved) _afterMove();
                },
                child: Container(
                  color: bc.boardBackground,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const gap = 6.0;
                        final side = constraints.maxWidth;
                        final cell = (side - gap * (n - 1)) / n;
                        return Stack(
                          children: [
                            // Subtle recessed slot grid underneath
                            for (var idx = 0; idx < n * n; idx++)
                              Positioned(
                                left: (idx % n) * (cell + gap),
                                top: (idx ~/ n) * (cell + gap),
                                width: cell,
                                height: cell,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainer
                                        .withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            // Smoothly gliding tiles keyed by tile value!
                            for (var idx = 0; idx < _game.tiles.length; idx++)
                              if (_game.tiles[idx] != 0)
                                AnimatedPositioned(
                                  key: ValueKey(_game.tiles[idx]),
                                  duration: const Duration(milliseconds: 135),
                                  curve: Curves.easeOutCubic,
                                  left: (idx % n) * (cell + gap),
                                  top: (idx ~/ n) * (cell + gap),
                                  width: cell,
                                  height: cell,
                                  child: Builder(
                                    builder: (_) {
                                      final val = _game.tiles[idx];
                                      final inPlace = val == idx + 1;
                                      return Material(
                                        color: inPlace
                                            ? cs.primary.withValues(alpha: 0.14)
                                            : cs.surfaceContainerLowest,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                          side: BorderSide(
                                            color: inPlace
                                                ? cs.primary
                                                    .withValues(alpha: 0.6)
                                                : cs.outlineVariant,
                                            width: inPlace ? 1.4 : 1.0,
                                          ),
                                        ),
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                          onTap: () {
                                            if (_game.tapTile(idx)) {
                                              _afterMove();
                                            }
                                          },
                                          child: Center(
                                            child: Text(
                                              '$val',
                                              style: TextStyle(
                                                fontSize: n == 3
                                                    ? 30
                                                    : n == 4
                                                        ? 24
                                                        : 19,
                                                fontWeight: FontWeight.w800,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                                color: inPlace
                                                    ? cs.primary
                                                    : cs.onSurface,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                          ],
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
