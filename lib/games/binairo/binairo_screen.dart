import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'binairo_engine.dart';

export 'binairo_hub_screen.dart';

class BinairoScreen extends StatefulWidget {
  const BinairoScreen({super.key, this.config = BinairoConfig.s8});

  final BinairoConfig config;

  @override
  State<BinairoScreen> createState() => _BinairoScreenState();
}

class _BinairoScreenState extends State<BinairoScreen> {
  BinairoGameState? _game;
  bool _loading = true;
  Timer? _clock;
  int _elapsed = 0;
  bool _winRecorded = false;

  @override
  void initState() {
    super.initState();
    _loadNew();
  }

  Future<void> _loadNew() async {
    _clock?.cancel();
    setState(() {
      _loading = true;
      _elapsed = 0;
      _winRecorded = false;
    });
    final puzzle = await generateBinairoAsync(widget.config);
    if (!mounted) return;
    setState(() {
      _game = BinairoGameState(puzzle);
      _loading = false;
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _game != null && !_game!.isWon) {
        setState(() => _elapsed++);
      }
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _onTap(int idx) async {
    final g = _game;
    if (g == null || _loading) return;
    if (!g.tapCell(idx)) return;
    HapticService.selection();
    setState(() {});

    if (g.isWon && !_winRecorded) {
      _winRecorded = true;
      _clock?.cancel();
      HapticService.medium();
      final outcome = await StorageService.instance.recordWin(
        widget.config.recordKey,
        _elapsed,
      );
      final tier = widget.config.size >= 10 ? 3 : widget.config.size >= 8 ? 2 : 1;
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      await showVictoryDialog(
        context,
        gameTitle: '黑白平衡',
        difficultyLabel: widget.config.displayBadge,
        elapsedSeconds: _elapsed,
        outcome: outcome,
        coinsEarned: earned,
        onNewGame: _loadNew,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final g = _game;
    final n = widget.config.size;

    return PopScope(
      canPop: g == null || !g.hasPlayerMarks || g.isWon,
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
                '黑白平衡',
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
              tooltip: '清空标记',
              onPressed: g != null && g.hasPlayerMarks
                  ? () {
                      HapticService.light();
                      setState(() => g.clearMarks());
                    }
                  : null,
              icon: const Icon(Icons.layers_clear_outlined, size: 20),
            ),
            IconButton(
              tooltip: '撤销',
              onPressed: g != null && g.canUndo
                  ? () {
                      HapticService.selection();
                      setState(() => g.undo());
                    }
                  : null,
              icon: const Icon(Icons.undo_rounded, size: 20),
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
                    '每行列各 ${n ~/ 2} 枚 · 禁三连',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: bc.boardBackground,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(14),
                child: _loading || g == null
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : AspectRatio(
                        aspectRatio: 1,
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: n,
                            crossAxisSpacing: 3,
                            mainAxisSpacing: 3,
                          ),
                          itemCount: n * n,
                          itemBuilder: (context, idx) {
                            final r = idx ~/ n;
                            final c = idx % n;
                            final val = g.cells[idx];
                            final given = g.isGiven(idx);
                            final invalid =
                                g.isRowInvalid(r) || g.isColInvalid(c);
                            return Material(
                              color: invalid
                                  ? cs.error.withValues(alpha: 0.10)
                                  : (given
                                      ? cs.surfaceContainer
                                      : cs.surfaceContainerLowest),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(2),
                                side: BorderSide(
                                  color: invalid
                                      ? cs.error.withValues(alpha: 0.65)
                                      : cs.outlineVariant,
                                ),
                              ),
                              child: InkWell(
                                onTap: () => _onTap(idx),
                                child: Center(
                                  child: val == -1
                                      ? null
                                      : FractionallySizedBox(
                                          widthFactor: 0.62,
                                          heightFactor: 0.62,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: val == 0
                                                  ? cs.onSurface
                                                  : Colors.transparent,
                                              border: Border.all(
                                                color: val == 0
                                                    ? cs.onSurface
                                                    : cs.primary,
                                                width: val == 0 ? 1.5 : 3.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                ),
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
