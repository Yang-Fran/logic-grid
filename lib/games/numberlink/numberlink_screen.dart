import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'numberlink_engine.dart';

class NumberlinkHubScreen extends StatefulWidget {
  const NumberlinkHubScreen({super.key});

  @override
  State<NumberlinkHubScreen> createState() => _NumberlinkHubScreenState();
}

class _NumberlinkHubScreenState extends State<NumberlinkHubScreen> {
  Future<void> _openPlay(NumberlinkConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => NumberlinkScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'NUMBERLINK',
      title: '同色连线',
      subtitle: '连起所有同色端点，并且铺满整个棋盘',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '按住任意彩色圆点沿格线拖动，连接到同色另一端点。所有路径不可交叉，且最终必须铺满棋盘上 100% 的空格。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '顺滑交互',
          body: '从已有路径中间按住可直接续画或回退；穿过其他颜色的线条会自动截断对方，方便反复尝试。',
        ),
      ],
      algorithmSubtitle: '哈密顿路径 Backbite 随机切分',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '100% 密铺可解保证',
          body: '生成器先构造覆盖全盘的哈密顿路径，经过数百轮 Backbite 局部翻转充分打乱，再切分为若干连续段作为端点，确保 100% 存在密铺解。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in NumberlinkConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('同色连线'),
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
              const NumberlinkEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '同色连线',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '同色端点两两连线，路径不交叉且密铺全盘',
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
                for (var i = 0; i < NumberlinkConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _NumberlinkPresetRow(
                    config: NumberlinkConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(NumberlinkConfig.presets[i].recordKey),
                    onTap: () => _openPlay(NumberlinkConfig.presets[i]),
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

class _NumberlinkPresetRow extends StatelessWidget {
  const _NumberlinkPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final NumberlinkConfig config;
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

class NumberlinkScreen extends StatefulWidget {
  const NumberlinkScreen({super.key, required this.config});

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
