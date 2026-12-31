import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'sudoku_engine.dart';

export 'sudoku_hub_screen.dart' show SudokuHubScreen;

class SudokuScreen extends StatefulWidget {
  const SudokuScreen({super.key, this.config = SudokuConfig.medium});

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
              tooltip: '擦除当前格',
              onPressed: _selected != null && g != null
                  ? () {
                      if (g.eraseCell(_selected!)) {
                        HapticService.selection();
                        setState(() {});
                      }
                    }
                  : null,
              icon: const Icon(Icons.backspace_outlined, size: 20),
            ),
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
            // 2x5 Swiss Numpad: Row 1 (1-5), Row 2 (6-9 + Note Mode Toggle)
            Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          for (var d = 1; d <= 5; d++) ...[
                            Expanded(
                              child: _DigitKey(
                                digit: d,
                                done: g != null && g.countDigit(d) >= 9,
                                noteMode: _noteMode,
                                onTap: () => _onDigit(d),
                              ),
                            ),
                            if (d < 5) const SizedBox(width: 6),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (var d = 6; d <= 9; d++) ...[
                            Expanded(
                              child: _DigitKey(
                                digit: d,
                                done: g != null && g.countDigit(d) >= 9,
                                noteMode: _noteMode,
                                onTap: () => _onDigit(d),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Material(
                              color: _noteMode
                                  ? cs.primary
                                  : cs.surfaceContainerLow,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(3),
                                side: BorderSide(
                                  color: _noteMode
                                      ? cs.primary
                                      : cs.outlineVariant,
                                  width: _noteMode ? 1.5 : 1.0,
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(3),
                                onTap: () {
                                  HapticService.selection();
                                  setState(() => _noteMode = !_noteMode);
                                },
                                child: SizedBox(
                                  height: 46,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.edit_note_rounded,
                                        size: 18,
                                        color: _noteMode
                                            ? cs.onPrimary
                                            : cs.onSurface,
                                      ),
                                      Text(
                                        _noteMode ? '笔记开' : '笔记',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: _noteMode
                                              ? cs.onPrimary
                                              : cs.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
                          Builder(
                            builder: (_) {
                              final has = g.notes[idx].contains(n);
                              if (!has) return const SizedBox.shrink();
                              final matchNote = selVal != 0 && n == selVal;
                              return Container(
                                decoration: matchNote
                                    ? BoxDecoration(
                                        color:
                                            cs.primary.withValues(alpha: 0.22),
                                        borderRadius: BorderRadius.circular(2),
                                      )
                                    : null,
                                alignment: Alignment.center,
                                child: Text(
                                  '$n',
                                  style: TextStyle(
                                    fontSize: matchNote ? 9.5 : 8.5,
                                    fontWeight: matchNote
                                        ? FontWeight.w900
                                        : FontWeight.w700,
                                    color: matchNote
                                        ? cs.primary
                                        : cs.onSurfaceVariant,
                                  ),
                                ),
                              );
                            },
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
    required this.noteMode,
    required this.onTap,
  });

  final int digit;
  final bool done;
  final bool noteMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: done ? cs.surfaceContainer : cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(
          color: noteMode && !done
              ? cs.primary.withValues(alpha: 0.45)
              : cs.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Center(
            child: Text(
              '$digit',
              style: TextStyle(
                fontSize: noteMode ? 16 : 20,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: done
                    ? cs.onSurfaceVariant.withValues(alpha: 0.35)
                    : (noteMode ? cs.primary : cs.onSurface),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
