import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'loopover_engine.dart';

class LoopoverHubScreen extends StatefulWidget {
  const LoopoverHubScreen({super.key});

  @override
  State<LoopoverHubScreen> createState() => _LoopoverHubScreenState();
}

class _LoopoverHubScreenState extends State<LoopoverHubScreen> {
  Future<void> _openPlay(LoopoverConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LoopoverScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'LOOPOVER',
      title: '环面滑块',
      subtitle: '无空格循环推整行整列，平面魔方手感',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '棋盘没有空格！按住任意格子横向或纵向拖动，整行或整列会循环穿边滑动。将 1..N² 按顺序全部复原即通关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '复原思路',
          body: '按行从上到下依次归位；处理最后一行时，可以像拧魔方一样用“下-左-上-右”四步小循环交换局部位置而不破坏前几行。',
        ),
      ],
      algorithmSubtitle: '纯环面循环群打乱',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '必定可解',
          body: '通过随机行列循环平移打乱，保证状态始终位于可达置换子群内（尤其对偶数阶 4×4 保证合法奇偶性）。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in LoopoverConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('环面滑块'),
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
              const LoopoverEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '环面滑块',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '无空格循环推整行整列，平面魔方手感',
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
                for (var i = 0; i < LoopoverConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _LoopoverPresetRow(
                    config: LoopoverConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(LoopoverConfig.presets[i].recordKey),
                    onTap: () => _openPlay(LoopoverConfig.presets[i]),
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

class _LoopoverPresetRow extends StatelessWidget {
  const _LoopoverPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final LoopoverConfig config;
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

class LoopoverScreen extends StatefulWidget {
  const LoopoverScreen({super.key, required this.config});

  final LoopoverConfig config;

  @override
  State<LoopoverScreen> createState() => _LoopoverScreenState();
}

class _LoopoverScreenState extends State<LoopoverScreen> {
  late LoopoverGameState _game;
  Timer? _clock;
  int _elapsed = 0;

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
    if (!_game.isWon) return;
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
