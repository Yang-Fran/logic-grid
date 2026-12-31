import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'schulte_engine.dart';

class SchulteHubScreen extends StatefulWidget {
  const SchulteHubScreen({super.key});

  @override
  State<SchulteHubScreen> createState() => _SchulteHubScreenState();
}

class _SchulteHubScreenState extends State<SchulteHubScreen> {
  Future<void> _openPlay(SchulteConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SchulteScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'SCHULTE',
      title: '舒尔特方格',
      subtitle: '专注力与瞬时视觉搜索训练',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '按 1 → 2 → 3 … 的顺序，以最快速度依次点击棋盘上的所有数字。首次点击即开始计时，点完最后一个数字自动结算。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '训练技巧',
          body: '尽量把视线固定在棋盘中心，用余光同时扫描周围数字，而不是逐格移动眼球；5×5 在 25 秒以内即算优秀。',
        ),
      ],
      algorithmSubtitle: '等概率 Fisher-Yates 洗牌与高精计时',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '均匀随机分布',
          body: '每局采用标准 Fisher-Yates 原地洗牌算法，保证 1..N² 在全部 N²! 种排列中严格等概率出现。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in SchulteConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('舒尔特方格'),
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
              const SchulteEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '舒尔特方格',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '按序速点全部数字，刷新专注力纪录',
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
                  '完成 $totalWins 局',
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
                for (var i = 0; i < SchulteConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _SchultePresetRow(
                    config: SchulteConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(SchulteConfig.presets[i].recordKey),
                    onTap: () => _openPlay(SchulteConfig.presets[i]),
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

class _SchultePresetRow extends StatelessWidget {
  const _SchultePresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final SchulteConfig config;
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
                '未完成',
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

class SchulteScreen extends StatefulWidget {
  const SchulteScreen({super.key, required this.config});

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

    return Scaffold(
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
    );
  }
}
