import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'fifteen_engine.dart';

class FifteenHubScreen extends StatefulWidget {
  const FifteenHubScreen({super.key});

  @override
  State<FifteenHubScreen> createState() => _FifteenHubScreenState();
}

class _FifteenHubScreenState extends State<FifteenHubScreen> {
  Future<void> _openPlay(FifteenConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => FifteenScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'FIFTEEN',
      title: '数字华容道',
      subtitle: '经典滑块复原，支持整排连推',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '利用棋盘中的唯一空格滑动数字块，将所有数字按 1 → 2 → 3 … 从左到右、从上到下依次归位（空格留在右下角）。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '快捷整排连推',
          body: '点击与空格同行或同列的任意方块，即可把整排方块一次性推向空格；也支持在棋盘上直接四向轻扫。已归位的数字会自动高亮提示。',
        ),
      ],
      algorithmSubtitle: '逆向合法步洗牌保证 100% 偶排列可解',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '为什么不会出现无解死局？',
          body: '数字华容道的排列空间恰好有一半奇排列是数学无解的。本引擎从已复原状态出发，执行数百步不回头的合法滑动洗牌，从数学上保证 100% 可解。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in FifteenConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('数字华容道'),
        actions: [
          IconButton(
            tooltip: '玩法说明',
            onPressed: () {
              HapticService.selection();
              _openGuide();
            },
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: cs.outlineVariant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              const FifteenEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数字华容道',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '滑动方块按序复原，支持整排连推',
                      style:
                          TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLowest,
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '通关 $totalWins',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: cs.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            '选择规格',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              children: [
                for (var i = 0; i < FifteenConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _FifteenPresetRow(
                    config: FifteenConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(FifteenConfig.presets[i].recordKey),
                    onTap: () => _openPlay(FifteenConfig.presets[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FifteenPresetRow extends StatelessWidget {
  const _FifteenPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final FifteenConfig config;
  final GameRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Text(
              config.label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              config.sizeText,
              style: TextStyle(
                fontSize: 12.5,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: cs.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            if (record.bestSeconds != null)
              Text(
                formatDuration(record.bestSeconds!),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: cs.primary,
                ),
              )
            else
              Text(
                '未通关',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded,
                size: 16, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class FifteenScreen extends StatefulWidget {
  const FifteenScreen({super.key, required this.config});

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
