import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'binairo_engine.dart';

class BinairoHubScreen extends StatefulWidget {
  const BinairoHubScreen({super.key});

  @override
  State<BinairoHubScreen> createState() => _BinairoHubScreenState();
}

class _BinairoHubScreenState extends State<BinairoHubScreen> {
  Future<void> _openPlay(BinairoConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BinairoScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'BINAIRO',
      title: '黑白平衡',
      subtitle: '行列双色各半、禁止三连的纯逻辑小品',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '三条极简规则',
          body: '① 每格填入深色实心圆或主色圆环（点击循环切换）；\n② 每一行、每一列中两种颜色数量恰好相等；\n③ 横向或纵向都不能出现连续 3 个相同颜色。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '高频推导口诀',
          body: '遇到相连两个同色（如 ●●），两端必为异色；遇到夹心（如 ● _ ●），中间必为异色；某行一种颜色填满一半后，其余空格全填另一色。',
        ),
      ],
      algorithmSubtitle: '回溯生成合法满盘 + 纯逻辑求解器剪枝',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '100% 纯逻辑无猜',
          body: '后台随机生成满足双色平衡与无三连的完整盘面，再逐格挖空并用三规则逻辑求解器校验，确保无需盲猜即可唯一推出全盘。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in BinairoConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('黑白平衡'),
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
              const BinairoEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '黑白平衡',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '行列双色各半、禁止三连的纯逻辑推理',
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
                for (var i = 0; i < BinairoConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _BinairoPresetRow(
                    config: BinairoConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(BinairoConfig.presets[i].recordKey),
                    onTap: () => _openPlay(BinairoConfig.presets[i]),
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

class _BinairoPresetRow extends StatelessWidget {
  const _BinairoPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final BinairoConfig config;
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

class BinairoScreen extends StatefulWidget {
  const BinairoScreen({super.key, required this.config});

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
