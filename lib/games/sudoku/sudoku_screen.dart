import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'sudoku_engine.dart';

class SudokuHubScreen extends StatefulWidget {
  const SudokuHubScreen({super.key});

  @override
  State<SudokuHubScreen> createState() => _SudokuHubScreenState();
}

class _SudokuHubScreenState extends State<SudokuHubScreen> {
  Future<void> _openPlay(SudokuConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SudokuScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'SUDOKU',
      title: '数独',
      subtitle: '经典 9×9 唯一解数字推理',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '在 9×9 网格中填入 1–9，使每一行、每一列及每个 3×3 宫内数字 1–9 恰好各出现一次。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '笔记与联动高亮',
          body: '点击任意格会联动高亮同行、同列、同宫及盘面中所有相同数字；开启「笔记」可记录候选数，填入正式数字时会自动清理同区域候选。',
        ),
      ],
      algorithmSubtitle: 'MRV 剪枝唯一解校验',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '100% 唯一解保证',
          body: '随机生成合法终盘后逐格挖空，每挖一格都用带最小剩余值（MRV）启发式的回溯求解器验证解的个数严格为 1。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in SudokuConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('数独'),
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
              const SudokuEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '数独',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '行列与九宫格不重复，100% 唯一解',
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
            '选择难度',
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
                for (var i = 0; i < SudokuConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _SudokuPresetRow(
                    config: SudokuConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(SudokuConfig.presets[i].recordKey),
                    onTap: () => _openPlay(SudokuConfig.presets[i]),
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

class _SudokuPresetRow extends StatelessWidget {
  const _SudokuPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final SudokuConfig config;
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
              '9×9',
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

class SudokuScreen extends StatefulWidget {
  const SudokuScreen({super.key, required this.config});

  final SudokuConfig config;

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen> {
  SudokuGameState? _game;
  bool _loading = true;
  int? _selected;
  bool _noteMode = false;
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
      _selected = null;
      _elapsed = 0;
      _winRecorded = false;
    });
    final puzzle = await generateSudokuAsync(widget.config);
    if (!mounted) return;
    setState(() {
      _game = SudokuGameState(puzzle);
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

  Future<void> _onDigit(int d) async {
    final g = _game;
    final sel = _selected;
    if (g == null || sel == null) return;
    if (!g.inputDigit(sel, d, noteMode: _noteMode)) return;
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
      final tier = widget.config.id == 'hard'
          ? 4
          : widget.config.id == 'medium'
              ? 3
              : 2;
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      await showVictoryDialog(
        context,
        gameTitle: '数独',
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
    final selVal = (_selected != null && g != null) ? g.cells[_selected!] : 0;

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
                '数独',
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                    _noteMode ? '笔记模式' : '填数模式',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _noteMode ? cs.primary : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: bc.boardBackground,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(10),
                child: _loading || g == null
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: cs.onSurface, width: 1.8),
                            color: cs.surfaceContainerLowest,
                          ),
                          child: Column(
                            children: [
                              for (var r = 0; r < 9; r++)
                                Expanded(
                                  child: Row(
                                    children: [
                                      for (var c = 0; c < 9; c++)
                                        Expanded(
                                          child: _buildCell(
                                            context,
                                            g,
                                            r,
                                            c,
                                            selVal,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            // Numpad & controls
            Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          for (var d = 1; d <= 9; d++) ...[
                            Expanded(
                              child: _DigitKey(
                                digit: d,
                                done: g != null && g.countDigit(d) >= 9,
                                onTap: () => _onDigit(d),
                              ),
                            ),
                            if (d < 9) const SizedBox(width: 4),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: _noteMode
                                    ? cs.primary.withValues(alpha: 0.14)
                                    : null,
                                side: BorderSide(
                                  color: _noteMode
                                      ? cs.primary
                                      : cs.outlineVariant,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              onPressed: () {
                                HapticService.selection();
                                setState(() => _noteMode = !_noteMode);
                              },
                              icon: Icon(
                                Icons.edit_note_rounded,
                                size: 18,
                                color: _noteMode ? cs.primary : cs.onSurface,
                              ),
                              label: Text(
                                _noteMode ? '笔记：开' : '笔记：关',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _noteMode ? cs.primary : cs.onSurface,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: cs.outlineVariant),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              onPressed: _selected != null && g != null
                                  ? () {
                                      if (g.eraseCell(_selected!)) {
                                        HapticService.selection();
                                        setState(() {});
                                      }
                                    }
                                  : null,
                              icon: const Icon(Icons.backspace_outlined,
                                  size: 17),
                              label: const Text(
                                '擦除',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(
    BuildContext context,
    SudokuGameState g,
    int r,
    int c,
    int selVal,
  ) {
    final cs = Theme.of(context).colorScheme;
    final idx = r * 9 + c;
    final val = g.cells[idx];
    final given = g.isGiven(idx);
    final isSel = _selected == idx;
    final sameDigit = selVal != 0 && val == selVal;
    final conflict = g.hasConflict(idx);

    var samePeer = false;
    if (_selected != null && !isSel) {
      final sr = _selected! ~/ 9;
      final sc = _selected! % 9;
      samePeer = sr == r ||
          sc == c ||
          (sr ~/ 3 == r ~/ 3 && sc ~/ 3 == c ~/ 3);
    }

    final bg = conflict
        ? cs.error.withValues(alpha: 0.16)
        : isSel
            ? cs.primary.withValues(alpha: 0.24)
            : sameDigit
                ? cs.primary.withValues(alpha: 0.13)
                : samePeer
                    ? cs.surfaceContainerLow
                    : cs.surfaceContainerLowest;

    return GestureDetector(
      onTap: () {
        HapticService.selection();
        setState(() => _selected = idx);
      },
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: BorderSide(
              color: (c == 2 || c == 5) ? cs.onSurface : cs.outlineVariant,
              width: (c == 2 || c == 5) ? 1.5 : 0.7,
            ),
            bottom: BorderSide(
              color: (r == 2 || r == 5) ? cs.onSurface : cs.outlineVariant,
              width: (r == 2 || r == 5) ? 1.5 : 0.7,
            ),
          ),
        ),
        alignment: Alignment.center,
        child: val != 0
            ? Text(
                '$val',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: given ? FontWeight.w800 : FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: conflict
                      ? cs.error
                      : (given ? cs.onSurface : cs.primary),
                ),
              )
            : g.notes[idx].isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.all(1.5),
                    child: GridView.count(
                      crossAxisCount: 3,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (var n = 1; n <= 9; n++)
                          Center(
                            child: Text(
                              g.notes[idx].contains(n) ? '$n' : '',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _DigitKey extends StatelessWidget {
  const _DigitKey({
    required this.digit,
    required this.done,
    required this.onTap,
  });

  final int digit;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: done ? cs.surfaceContainer : cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              '$digit',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: done
                    ? cs.onSurfaceVariant.withValues(alpha: 0.35)
                    : cs.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
