import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'hexlink_engine.dart';

class HexLinkScreen extends StatefulWidget {
  const HexLinkScreen({super.key, required this.config});

  final HexLinkConfig config;

  @override
  State<HexLinkScreen> createState() => _HexLinkScreenState();
}

class _HexLinkScreenState extends State<HexLinkScreen> {
  late HexLinkEngine _engine;
  Timer? _clockTimer;
  Timer? _pathClearTimer;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clockTimer?.cancel();
    _pathClearTimer?.cancel();
    _engine = HexLinkEngine(widget.config);
    _elapsedSeconds = 0;
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _engine.isWon || _engine.isGameOver) return;
      setState(() => _elapsedSeconds++);
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pathClearTimer?.cancel();
    super.dispose();
  }

  Offset _hexCenter(int pr, int pc, double r, Offset origin) {
    final w = math.sqrt(3) * r;
    final hStep = 1.5 * r;
    // Board row is `pr - 1`; odd board rows shift right by half a hex width (odd-r).
    final x = origin.dx + pc * w + ((pr - 1).isOdd ? w / 2 : 0) + w / 2;
    final y = origin.dy + pr * hStep + r;
    return Offset(x, y);
  }

  (double, Offset) _layoutMetrics(Size canvasSize) {
    final pRows = widget.config.rows + 2;
    final pCols = widget.config.cols + 2;
    final maxRByW = canvasSize.width / (math.sqrt(3) * (pCols + 0.5));
    final maxRByH = canvasSize.height / (1.5 * (pRows - 1) + 2.0);
    final r = math.min(maxRByW, maxRByH);
    final totalW = math.sqrt(3) * r * (pCols + 0.5);
    final totalH = (1.5 * (pRows - 1) + 2.0) * r;
    final origin = Offset(
      (canvasSize.width - totalW) / 2,
      (canvasSize.height - totalH) / 2,
    );
    return (r, origin);
  }

  bool _isInsidePointyHex(Offset localPos, Offset center, double r) {
    final dx = (localPos.dx - center.dx).abs();
    final dy = (localPos.dy - center.dy).abs();
    return dx <= (math.sqrt(3) / 2) * r && dy + dx / math.sqrt(3) <= r;
  }

  Future<void> _onTap(Offset localPos, Size canvasSize) async {
    final (hexR, origin) = _layoutMetrics(canvasSize);
    int? hitR;
    int? hitC;
    var bestDist = hexR * hexR;

    for (var r = 0; r < widget.config.rows; r++) {
      for (var c = 0; c < widget.config.cols; c++) {
        final center = _hexCenter(r + 1, c + 1, hexR, origin);
        final dx = localPos.dx - center.dx;
        final dy = localPos.dy - center.dy;
        final d2 = dx * dx + dy * dy;
        if (d2 < bestDist && _isInsidePointyHex(localPos, center, hexR)) {
          bestDist = d2;
          hitR = r;
          hitC = c;
        }
      }
    }

    if (hitR == null || hitC == null) return;

    final cleared = _engine.tapCell(hitR, hitC);
    if (cleared > 0) {
      HapticService.light();
      if (_engine.lastPath != null) {
        _pathClearTimer?.cancel();
        _pathClearTimer = Timer(const Duration(milliseconds: 230), () {
          if (!mounted) return;
          setState(() => _engine.lastPath = null);
        });
      }
      if (_engine.wasAutoShuffled && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('当前无可连蜂窝，已自动重排'),
            duration: Duration(milliseconds: 1200),
          ),
        );
      }
    } else if (_engine.selectedCell != null ||
        _engine.selectedCluster.isNotEmpty) {
      HapticService.selection();
    }
    setState(() {});

    if (_engine.isWon || _engine.isGameOver) {
      HapticService.medium();
      _clockTimer?.cancel();
      if (widget.config.variant == HexLinkVariant.pairLink) {
        final outcome = await StorageService.instance.recordWin(
          widget.config.recordKey,
          _elapsedSeconds,
        );
        final tier = widget.config.rows >= 10 ? 3 : widget.config.rows >= 8 ? 2 : 1;
        final earned = CurrencyService.rewardForPuzzle(
          tier: tier,
          isNewBest: outcome.isNewBest,
        );
        await CurrencyService.instance.award(earned);
        if (!mounted) return;
        setState(() {});
        await showVictoryDialog(
          context,
          gameTitle: '六角连消',
          difficultyLabel: '${widget.config.variant.label} · ${widget.config.label}',
          elapsedSeconds: _elapsedSeconds,
          outcome: outcome,
          coinsEarned: earned,
          onNewGame: _startNew,
        );
      } else {
        final res = await StorageService.instance.recordArcadeRun(
          widget.config.recordKey,
          score: _engine.score,
          stageReached: _engine.clearedCount,
          maxCombo: _engine.clearedCount,
          bricksDestroyed: _engine.clearedCount,
        );
        final earned = CurrencyService.rewardForArcade(
          score: _engine.score,
          isNewHigh: res.isNewHigh,
        );
        await CurrencyService.instance.award(earned);
        if (!mounted) return;
        final cs = Theme.of(context).colorScheme;
        await showDialog<void>(
          context: context,
          builder: (ctx) => Dialog(
            backgroundColor: cs.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(color: cs.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _engine.isWon ? '蜂窝清空！' : '无可消蜂窝',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                      const Spacer(),
                      if (earned > 0)
                        Text(
                          '+$earned ◆',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '得分 ${_engine.score}（最高 ${res.record.highScore}）',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).pop();
                        },
                        child: const Text('返回'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _startNew();
                        },
                        child: const Text('再来一局'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'HEX LINK',
      title: '六角连消',
      subtitle: '蜂窝连连看与蜂窝群消说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '蜂窝连连看',
          body: '依次点击两个相同的六角图案；只要它们之间能沿六边形的 6 个方向、在 2 次转弯以内连通即可消除。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '蜂窝群消',
          body: '每个六边形有 6 个相邻方向！点击任意 2 个及以上相连同色六角块预览得分，再次点击即可消除。',
        ),
      ],
      algorithmSubtitle: '轴向坐标系 (q, r) 六向 ≤2 折弯 BFS',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '为什么用轴向坐标做六边形寻路？',
          body: '普通错位行列坐标在奇偶行上的邻居方向不同，难以定义“直线不拐弯”。转换为轴向坐标 (q, r) 后，6 个方向的单位向量恒定不变，外扩一圈虚拟边界即可精确做 ≤2 折弯广度优先搜索。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final isPair = widget.config.variant == HexLinkVariant.pairLink;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: isPair
          ? (_engine.clearedCount == 0 || _engine.isWon)
          : (_engine.score == 0 || _engine.isGameOver || _engine.isWon),
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (isPair) {
          final leave = await showExitConfirmDialog(context);
          if (leave && context.mounted) Navigator.of(context).pop();
        } else {
          final choice = await showScoreExitDialog(
            context,
            title: '退出六角连消',
            scoreText: '${_engine.score} 分',
          );
          if (!mounted || choice == null) return;
          if (choice == 'settle') {
            final res = await StorageService.instance.recordArcadeRun(
              widget.config.recordKey,
              score: _engine.score,
              stageReached: _engine.clearedCount,
              maxCombo: _engine.clearedCount,
              bricksDestroyed: _engine.clearedCount,
            );
            final earned = CurrencyService.rewardForArcade(
              score: _engine.score,
              isNewHigh: res.isNewHigh,
            );
            await CurrencyService.instance.award(earned);
          }
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Flexible(
              child: Text('六角连消', overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                widget.config.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '玩法说明',
            onPressed: _openGuideSheet,
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
          if (isPair)
            IconButton(
              tooltip: '重排',
              onPressed: () {
                HapticService.selection();
                setState(() => _engine.shuffleRemaining());
              },
              icon: const Icon(Icons.shuffle_rounded, size: 20),
            ),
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.symmetric(
                horizontal: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              children: [
                if (isPair) ...[
                  _Hud(label: 'TIME', value: formatDuration(_elapsedSeconds)),
                  _Sep(color: cs.outlineVariant),
                  _Hud(label: 'TILES', value: '${_engine.remainingTiles}'),
                ] else ...[
                  _Hud(label: 'SCORE', value: '${_engine.score}', accent: true),
                  _Sep(color: cs.outlineVariant),
                  _Hud(label: 'LEFT', value: '${_engine.remainingTiles}'),
                ],
                const Spacer(),
                if (!isPair && _engine.selectedCluster.length >= 2)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '${_engine.selectedCluster.length}格 +${_engine.previewClusterScore}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: cs.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: Container(
                color: bc.boardBackground,
                padding: const EdgeInsets.all(8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size =
                        Size(constraints.maxWidth, constraints.maxHeight);
                    final (hexR, origin) = _layoutMetrics(size);
                    return GestureDetector(
                      onTapUp: (d) => _onTap(d.localPosition, size),
                      child: CustomPaint(
                        size: size,
                        painter: _HexLinkPainter(
                          engine: _engine,
                          hexR: hexR,
                          origin: origin,
                          boardColors: bc,
                          accent: cs.primary,
                          ink: cs.onSurface,
                          isDark: isDark,
                          hexCenter: _hexCenter,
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

class _HexLinkPainter extends CustomPainter {
  _HexLinkPainter({
    required this.engine,
    required this.hexR,
    required this.origin,
    required this.boardColors,
    required this.accent,
    required this.ink,
    required this.isDark,
    required this.hexCenter,
  });

  final HexLinkEngine engine;
  final double hexR;
  final Offset origin;
  final BoardColors boardColors;
  final Color accent;
  final Color ink;
  final bool isDark;
  final Offset Function(int pr, int pc, double r, Offset origin) hexCenter;

  static const _lightPalette = [
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF16A34A),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0F766E),
  ];

  static const _darkPalette = [
    Color(0xFF60A5FA),
    Color(0xFFF87171),
    Color(0xFF4ADE80),
    Color(0xFFFBBF24),
    Color(0xFFA78BFA),
    Color(0xFF2DD4BF),
  ];

  Path _buildHexPath(Offset c, double radius) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = (60 * i - 30) * math.pi / 180;
      final x = c.dx + radius * math.cos(a);
      final y = c.dy + radius * math.sin(a);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final palette = isDark ? _darkPalette : _lightPalette;
    final isPair = engine.config.variant == HexLinkVariant.pairLink;

    for (var r = 0; r < engine.config.rows; r++) {
      for (var c = 0; c < engine.config.cols; c++) {
        final idx = engine.indexOf(r, c);
        final sym = engine.grid[idx];
        final center = hexCenter(r + 1, c + 1, hexR, origin);

        if (sym < 0) {
          canvas.drawPath(
            _buildHexPath(center, hexR * 0.90),
            Paint()
              ..color = boardColors.gridMinor.withValues(alpha: 0.25)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.8,
          );
          continue;
        }

        final isSel = isPair
            ? engine.selectedCell == (r, c)
            : engine.selectedCluster.contains(idx);
        final path = _buildHexPath(center, hexR * (isSel ? 0.93 : 0.89));
        final baseColor = palette[sym % palette.length];

        if (isPair) {
          canvas.drawPath(
            path,
            Paint()
              ..color = isSel
                  ? accent.withValues(alpha: 0.18)
                  : boardColors.cellRevealed,
          );
          canvas.drawPath(
            path,
            Paint()
              ..color = isSel ? accent : boardColors.cellHiddenBorder
              ..style = PaintingStyle.stroke
              ..strokeWidth = isSel ? 2.2 : 1.1,
          );
          _drawHexSymbol(canvas, center, hexR * 0.34, sym, baseColor);
        } else {
          canvas.drawPath(
            path,
            Paint()
              ..color = isSel
                  ? baseColor
                  : baseColor.withValues(
                      alpha: engine.selectedCluster.isEmpty ? 0.90 : 0.70,
                    ),
          );
          if (isSel) {
            canvas.drawPath(
              path,
              Paint()
                ..color = ink
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.0,
            );
          }
        }
      }
    }

    // Flashing hex link path
    final pts = engine.lastPath;
    if (pts != null && pts.length >= 2) {
      final path = Path();
      final p0 = hexCenter(pts[0].$1, pts[0].$2, hexR, origin);
      path.moveTo(p0.dx, p0.dy);
      for (var i = 1; i < pts.length; i++) {
        final pi = hexCenter(pts[i].$1, pts[i].$2, hexR, origin);
        path.lineTo(pi.dx, pi.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  void _drawHexSymbol(
    Canvas canvas,
    Offset c,
    double r,
    int sym,
    Color color,
  ) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    switch (sym % 10) {
      case 0:
        canvas.drawCircle(c, r, fill);
      case 1:
        canvas.drawCircle(c, r, stroke);
      case 2:
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.7, height: r * 1.7),
          fill,
        );
      case 3:
        canvas.drawRect(
          Rect.fromCenter(center: c, width: r * 1.7, height: r * 1.7),
          stroke,
        );
      case 4:
        final p = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * 0.85)
          ..lineTo(c.dx - r, c.dy + r * 0.85)
          ..close();
        canvas.drawPath(p, fill);
      case 5:
        final p = Path()
          ..moveTo(c.dx, c.dy + r)
          ..lineTo(c.dx + r, c.dy - r * 0.85)
          ..lineTo(c.dx - r, c.dy - r * 0.85)
          ..close();
        canvas.drawPath(p, stroke);
      case 6:
        final p = Path()
          ..moveTo(c.dx, c.dy - r * 1.05)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx, c.dy + r * 1.05)
          ..lineTo(c.dx - r, c.dy)
          ..close();
        canvas.drawPath(p, fill);
      case 7:
        canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), stroke);
        canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), stroke);
      case 8:
        final d = r * 0.8;
        canvas.drawLine(
          Offset(c.dx - d, c.dy - d),
          Offset(c.dx + d, c.dy + d),
          stroke,
        );
        canvas.drawLine(
          Offset(c.dx + d, c.dy - d),
          Offset(c.dx - d, c.dy + d),
          stroke,
        );
      case 9:
        canvas.drawCircle(c, r, stroke);
        canvas.drawCircle(c, r * 0.42, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _HexLinkPainter oldDelegate) => true;
}

class _Hud extends StatelessWidget {
  const _Hud({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: cs.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: accent ? cs.primary : cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: color,
      );
}
