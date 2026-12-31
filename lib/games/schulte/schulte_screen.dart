import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'schulte_engine.dart';

export 'schulte_hub_screen.dart';

class SchulteScreen extends StatefulWidget {
  const SchulteScreen({super.key, this.config = SchulteConfig.s5});

  final SchulteConfig config;

  @override
  State<SchulteScreen> createState() => _SchulteScreenState();
}

class _SchulteScreenState extends State<SchulteScreen> {
  late SchulteGameState _game;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _uiTimer;
  int? _wrongIndex;
  Timer? _wrongTimer;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _uiTimer?.cancel();
    _wrongTimer?.cancel();
    _stopwatch.reset();
    _wrongIndex = null;
    _game = SchulteGameState.generate(widget.config.size);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    _wrongTimer?.cancel();
    super.dispose();
  }

  void _ensureTimerStarted() {
    if (!_stopwatch.isRunning) {
      _stopwatch.start();
      _uiTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (mounted && _stopwatch.isRunning) setState(() {});
      });
    }
  }

  Future<void> _onTap(int index) async {
    if (_game.isWon) return;
    _ensureTimerStarted();

    final ok = _game.tapCell(index);
    if (ok) {
      HapticService.selection();
      _wrongIndex = null;
      if (_game.isWon) {
        _stopwatch.stop();
        _uiTimer?.cancel();
        HapticService.medium();
        final secs = (_stopwatch.elapsedMilliseconds / 1000).ceil().clamp(1, 9999);
        final outcome = await StorageService.instance.recordWin(
          widget.config.recordKey,
          secs,
          isPerfect: _game.mistakes == 0,
        );
        final tier = widget.config.size >= 6
            ? 3
            : widget.config.size >= 5
                ? 2
                : 1;
        final earned = CurrencyService.rewardForPuzzle(
          tier: tier,
          isNewBest: outcome.isNewBest,
        );
        await CurrencyService.instance.award(earned);
        if (!mounted) return;
        setState(() {});
        await showVictoryDialog(
          context,
          gameTitle: '舒尔特方格',
          difficultyLabel: widget.config.displayBadge,
          elapsedSeconds: secs,
          outcome: outcome,
          extraMetricLabel: '精确用时',
          extraMetricValue:
              '${(_stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(2)}s',
          coinsEarned: earned,
          onNewGame: _startNew,
        );
        return;
      }
    } else {
      HapticService.heavy();
      _wrongIndex = index;
      _wrongTimer?.cancel();
      _wrongTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) setState(() => _wrongIndex = null);
      });
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final elapsedStr =
        '${(_stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(2)}s';
    final n = widget.config.size;
    final canPopDirect = !_game.hasStarted || _game.isWon;

    return PopScope(
      canPop: canPopDirect,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showExitConfirmDialog(
          context,
          title: '放弃本局计时？',
          message: '当前训练正在计时中，退出后本局成绩将不会保留。',
        );
        if (leave && context.mounted) {
          Navigator.of(context).pop();
        }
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
              '舒尔特方格',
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '下一个',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      _game.isWon ? '完成' : '${_game.nextExpected}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.primary,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '用时 · 失误 ${_game.mistakes}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      elapsedStr,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.onSurface,
                      ),
                    ),
                  ],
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
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: n,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemCount: _game.total,
                  itemBuilder: (context, idx) {
                    final num = _game.numbers[idx];
                    final done = num < _game.nextExpected;
                    final isWrong = _wrongIndex == idx;
                    return Material(
                      color: isWrong
                          ? cs.error.withValues(alpha: 0.18)
                          : (done
                              ? cs.surfaceContainer
                              : cs.surfaceContainerLowest),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(3),
                        side: BorderSide(
                          color: isWrong
                              ? cs.error
                              : (done
                                  ? cs.outlineVariant.withValues(alpha: 0.45)
                                  : cs.outlineVariant),
                          width: isWrong ? 1.6 : 1.0,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(3),
                        onTap: () => _onTap(idx),
                        child: Center(
                          child: Text(
                            '$num',
                            style: TextStyle(
                              fontSize: n <= 4 ? 26 : n == 5 ? 21 : 17,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: isWrong
                                  ? cs.error
                                  : (done
                                      ? cs.onSurfaceVariant
                                          .withValues(alpha: 0.35)
                                      : cs.onSurface),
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
