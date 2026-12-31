import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'numberlink_engine.dart';

export 'numberlink_hub_screen.dart' show NumberlinkHubScreen;

class NumberlinkScreen extends StatefulWidget {
  const NumberlinkScreen({super.key, this.config = NumberlinkConfig.s6});

  final NumberlinkConfig config;

  @override
  State<NumberlinkScreen> createState() => _NumberlinkScreenState();
}

class _NumberlinkScreenState extends State<NumberlinkScreen> {
  static const _palette = [
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF16A34A),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0D9488),
    Color(0xFFDB2777),
    Color(0xFFEA580C),
  ];

  late NumberlinkGameState _game;
  Timer? _clock;
  int _elapsed = 0;
  bool _winRecorded = false;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clock?.cancel();
    _elapsed = 0;
    _winRecorded = false;
    _game = NumberlinkGameState(generateNumberlinkPuzzle(widget.config.size));
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_game.isWon) setState(() => _elapsed++);
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  int? _cellAt(Offset localPos, double boardSide) {
    final n = _game.size;
    final step = boardSide / n;
    final c = (localPos.dx / step).floor();
    final r = (localPos.dy / step).floor();
    if (r < 0 || r >= n || c < 0 || c >= n) return null;
    return r * n + c;
  }

  Future<void> _checkWin() async {
    if (!_game.isWon || _winRecorded) return;
    _winRecorded = true;
    _clock?.cancel();
    HapticService.medium();
    final outcome = await StorageService.instance.recordWin(
      widget.config.recordKey,
      _elapsed,
    );
    final tier = widget.config.size >= 8 ? 3 : widget.config.size >= 6 ? 2 : 1;
    final earned = CurrencyService.rewardForPuzzle(
      tier: tier,
      isNewBest: outcome.isNewBest,
    );
    await CurrencyService.instance.award(earned);
    if (!mounted) return;
    await showVictoryDialog(
      context,
      gameTitle: '同色连线',
      difficultyLabel: widget.config.displayBadge,
      elapsedSeconds: _elapsed,
      outcome: outcome,
      coinsEarned: earned,
      onNewGame: _startNew,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final pct = ((_game.coveredCount / _game.totalCells) * 100).round();

    return PopScope(
      canPop: !_game.hasAnyPath || _game.isWon,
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
                '同色连线',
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
              tooltip: '清空连线',
              onPressed: _game.hasAnyPath
                  ? () {
                      HapticService.light();
                      setState(() => _game.clearAll());
                    }
                  : null,
              icon: const Icon(Icons.layers_clear_outlined, size: 20),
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
                    '连通 ${_game.connectedCount}/${_game.puzzle.pairCount} · 覆盖 $pct%',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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
                padding: const EdgeInsets.all(14),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = constraints.maxWidth;
                      return GestureDetector(
                        onPanStart: (d) {
                          final idx = _cellAt(d.localPosition, side);
                          if (idx != null && _game.beginAt(idx)) {
                            HapticService.selection();
                            setState(() {});
                          }
                        },
                        onPanUpdate: (d) {
                          final idx = _cellAt(d.localPosition, side);
                          if (idx != null && _game.stepTo(idx)) {
                            HapticService.selection();
                            setState(() {});
                            if (_game.isWon) _checkWin();
                          }
                        },
                        onPanEnd: (_) {
                          _game.endDrag();
                          setState(() {});
                        },
                        child: CustomPaint(
                          size: Size.square(side),
                          painter: _NumberlinkPainter(
                            game: _game,
                            palette: _palette,
                            bg: cs.surfaceContainerLowest,
                            grid: cs.outlineVariant,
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

class _NumberlinkPainter extends CustomPainter {
  _NumberlinkPainter({
    required this.game,
    required this.palette,
    required this.bg,
    required this.grid,
  });

  final NumberlinkGameState game;
  final List<Color> palette;
  final Color bg;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final n = game.size;
    final step = size.width / n;

    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    // Subtle cell tint for occupied paths
    for (final entry in game.paths.entries) {
      final col = palette[entry.key % palette.length];
      final tint = Paint()..color = col.withValues(alpha: 0.12);
      for (final idx in entry.value) {
        final r = idx ~/ n;
        final c = idx % n;
        canvas.drawRect(Rect.fromLTWH(c * step, r * step, step, step), tint);
      }
    }

    // Crisp Swiss gridlines
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1.0;
    for (var i = 0; i <= n; i++) {
      canvas.drawLine(Offset(i * step, 0), Offset(i * step, size.height), gp);
      canvas.drawLine(Offset(0, i * step), Offset(size.width, i * step), gp);
    }

    // Draw pipes
    for (final entry in game.paths.entries) {
      final p = entry.value;
      if (p.length < 2) continue;
      final col = palette[entry.key % palette.length];
      final path = Path();
      for (var i = 0; i < p.length; i++) {
        final r = p[i] ~/ n;
        final c = p[i] % n;
        final pt = Offset((c + 0.5) * step, (r + 0.5) * step);
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = step * 0.34
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Draw endpoints on top
    for (final entry in game.puzzle.endpoints.entries) {
      final col = palette[entry.key % palette.length];
      final connected = game.isColorConnected(entry.key);
      for (final idx in [entry.value.$1, entry.value.$2]) {
        final r = idx ~/ n;
        final c = idx % n;
        final center = Offset((c + 0.5) * step, (r + 0.5) * step);
        canvas.drawCircle(center, step * 0.30, Paint()..color = col);
        if (connected) {
          canvas.drawCircle(
            center,
            step * 0.11,
            Paint()..color = Colors.white.withValues(alpha: 0.9),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _NumberlinkPainter oldDelegate) => true;
}
