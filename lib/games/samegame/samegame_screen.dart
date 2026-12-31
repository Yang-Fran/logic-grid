import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'samegame_engine.dart';

class SameGameScreen extends StatefulWidget {
  const SameGameScreen({super.key, required this.config});

  final SameGameConfig config;

  @override
  State<SameGameScreen> createState() => _SameGameScreenState();
}

class _SameGameScreenState extends State<SameGameScreen> {
  late SameGameEngine _engine;
  bool _recordedRun = false;

  @override
  void initState() {
    super.initState();
    _engine = SameGameEngine(widget.config);
  }

  void _restart() {
    HapticService.light();
    setState(() {
      _engine = SameGameEngine(widget.config);
      _recordedRun = false;
    });
  }

  Future<void> _onTapBoard(Offset localPos, Size boardSize) async {
    final cw = boardSize.width / widget.config.cols;
    final ch = boardSize.height / widget.config.rows;
    final c = (localPos.dx / cw).floor();
    final r = (localPos.dy / ch).floor();

    final blasted = _engine.tapCell(r, c);
    if (blasted > 0) {
      if (blasted >= 6) {
        HapticService.medium();
      } else {
        HapticService.light();
      }
    } else if (_engine.selectedGroup.isNotEmpty) {
      HapticService.selection();
    }
    setState(() {});

    if (_engine.isGameOver && !_recordedRun) {
      _recordedRun = true;
      await _finishRun();
    }
  }

  Future<void> _finishRun() async {
    final res = await StorageService.instance.recordArcadeRun(
      widget.config.recordKey,
      score: _engine.score,
      stageReached: _engine.maxBlast,
      maxCombo: _engine.maxBlast,
      bricksDestroyed: _engine.totalBlasted,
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
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: cs.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: cs.outlineVariant, width: 1.2),
        ),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _engine.isCleared ? '全盘清空！' : '无可消方块',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: cs.primary,
                    ),
                  ),
                  const Spacer(),
                  if (res.isNewHigh)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '新纪录',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: cs.onPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '得分 ${_engine.score}',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  if (earned > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        border: Border.all(
                          color: cs.primary.withValues(alpha: 0.45),
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        '+$earned ◆',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _Cell(
                          label: '历史最高',
                          value: '${res.record.highScore}',
                          accent: true,
                        ),
                      ),
                      VerticalDivider(width: 1, color: cs.outlineVariant),
                      Expanded(
                        child: _Cell(
                          label: '最大单消',
                          value: '${_engine.maxBlast} 格',
                        ),
                      ),
                      VerticalDivider(width: 1, color: cs.outlineVariant),
                      Expanded(
                        child: _Cell(
                          label: '剩余格',
                          value: '${_engine.remainingTiles}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        side: BorderSide(color: cs.outlineVariant),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).pop();
                      },
                      child: Text('返回', style: TextStyle(color: cs.onSurface)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _restart();
                      },
                      child: const Text('再来一局'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'SAMEGAME',
      title: '同色消除',
      subtitle: '规则、计分方式与高分策略',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '点选预览 · 再点消除',
          body: '轻点任意 2 个及以上相连的同色方块会高亮预览整个连通块及可得分数，再次轻点即可消除；上方方块重力下落，空列自动向左靠拢。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '平方级得分策略',
          body: '单次消除 k 格得分为 (k−1)² × 5：消 2 格得 5 分，消 10 格得 405 分！优先消掉阻碍大块合并的零散杂色，把主力颜色攒成超大块再一口气引爆。',
        ),
      ],
      algorithmSubtitle: '四邻域 Flood-Fill + 列重力压缩与左移',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '四邻域连通块搜索与坍缩',
          body: '点击时通过非递归栈 BFS/DFS 找出完整同色连通块；确认消除后逐列双指针下沉压缩，经典模式下再整体左移剔除空列，无尽模式下则从顶部随机补充新块。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record =
        StorageService.instance.getArcadeRecord(widget.config.recordKey);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: _engine.score == 0 || _recordedRun,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final choice = await showScoreExitDialog(
          context,
          title: '退出同色消除',
          scoreText: '${_engine.score} 分',
        );
        if (!mounted || choice == null) return;
        if (choice == 'settle' && !_recordedRun) {
          _recordedRun = true;
          final res = await StorageService.instance.recordArcadeRun(
            widget.config.recordKey,
            score: _engine.score,
            stageReached: _engine.maxBlast,
            maxCombo: _engine.maxBlast,
            bricksDestroyed: _engine.totalBlasted,
          );
          final earned = CurrencyService.rewardForArcade(
            score: _engine.score,
            isNewHigh: res.isNewHigh,
          );
          await CurrencyService.instance.award(earned);
        }
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Flexible(
              child: Text('同色消除', overflow: TextOverflow.ellipsis),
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
          if (widget.config.variant == SameGameVariant.endless &&
              _engine.score > 0 &&
              !_recordedRun)
            TextButton(
              onPressed: () {
                HapticService.medium();
                _recordedRun = true;
                _engine.isGameOver = true;
                setState(() {});
                _finishRun();
              },
              child: Text(
                '结算',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                ),
              ),
            ),
          IconButton(
            tooltip: '玩法说明',
            onPressed: _openGuideSheet,
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
          IconButton(
            tooltip: '撤销',
            onPressed: _engine.canUndo
                ? () {
                    HapticService.selection();
                    setState(() => _engine.undo());
                  }
                : null,
            icon: const Icon(Icons.undo_rounded, size: 21),
          ),
          IconButton(
            tooltip: '重开',
            onPressed: _restart,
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
                _Hud(label: 'SCORE', value: '${_engine.score}', accent: true),
                _Sep(color: cs.outlineVariant),
                _Hud(
                  label: 'HIGH',
                  value:
                      '${record.highScore > _engine.score ? record.highScore : _engine.score}',
                ),
                _Sep(color: cs.outlineVariant),
                _Hud(label: 'LEFT', value: '${_engine.remainingTiles}'),
                const Spacer(),
                if (_engine.selectedGroup.length >= 2)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '${_engine.selectedGroup.length}格 +${_engine.previewScore}',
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
                alignment: Alignment.center,
                padding: const EdgeInsets.all(12),
                child: AspectRatio(
                  aspectRatio: widget.config.cols / widget.config.rows,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size =
                          Size(constraints.maxWidth, constraints.maxHeight);
                      return GestureDetector(
                        onTapUp: (d) => _onTapBoard(d.localPosition, size),
                        child: Container(
                          decoration: BoxDecoration(
                            color: bc.cellRevealed,
                            border: Border.all(
                              color: cs.outlineVariant,
                              width: 1.2,
                            ),
                          ),
                          child: CustomPaint(
                            size: size,
                            painter: _SameGamePainter(
                              engine: _engine,
                              isDark: isDark,
                              borderColor: cs.onSurface,
                            ),
                          ),
                        ),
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

class _SameGamePainter extends CustomPainter {
  _SameGamePainter({
    required this.engine,
    required this.isDark,
    required this.borderColor,
  });

  final SameGameEngine engine;
  final bool isDark;
  final Color borderColor;

  static const _lightPalette = [
    Color(0xFF2563EB), // Cobalt
    Color(0xFFDC2626), // Swiss Red
    Color(0xFF16A34A), // Pine
    Color(0xFFD97706), // Amber
    Color(0xFF7C3AED), // Violet
  ];

  static const _darkPalette = [
    Color(0xFF60A5FA),
    Color(0xFFF87171),
    Color(0xFF4ADE80),
    Color(0xFFFBBF24),
    Color(0xFFA78BFA),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final palette = isDark ? _darkPalette : _lightPalette;
    final rows = engine.config.rows;
    final cols = engine.config.cols;
    final cw = size.width / cols;
    final ch = size.height / rows;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final idx = engine.indexOf(r, c);
        final colorIdx = engine.grid[idx];
        if (colorIdx < 0) continue;

        final selected = engine.selectedGroup.contains(idx);
        final pad = selected ? 1.0 : 1.6;
        final rect = Rect.fromLTWH(
          c * cw + pad,
          r * ch + pad,
          cw - pad * 2,
          ch - pad * 2,
        );
        final baseColor = palette[colorIdx % palette.length];
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
          Paint()
            ..color = selected
                ? baseColor
                : baseColor.withValues(alpha: engine.selectedGroup.isEmpty ? 0.92 : 0.72),
        );

        // Subtle distinct geometric dot/bar per color for colorblind clarity
        final markPaint = Paint()
          ..color = Colors.white.withValues(alpha: selected ? 0.9 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
        final center = rect.center;
        final s = cw * 0.18;
        switch (colorIdx % 5) {
          case 0:
            canvas.drawCircle(center, s, markPaint);
          case 1:
            canvas.drawRect(
              Rect.fromCenter(center: center, width: s * 1.8, height: s * 1.8),
              markPaint,
            );
          case 2:
            final tri = Path()
              ..moveTo(center.dx, center.dy - s)
              ..lineTo(center.dx + s, center.dy + s)
              ..lineTo(center.dx - s, center.dy + s)
              ..close();
            canvas.drawPath(tri, markPaint);
          case 3:
            canvas.drawLine(
              Offset(center.dx - s, center.dy),
              Offset(center.dx + s, center.dy),
              markPaint,
            );
            canvas.drawLine(
              Offset(center.dx, center.dy - s),
              Offset(center.dx, center.dy + s),
              markPaint,
            );
          case 4:
            final dia = Path()
              ..moveTo(center.dx, center.dy - s)
              ..lineTo(center.dx + s, center.dy)
              ..lineTo(center.dx, center.dy + s)
              ..lineTo(center.dx - s, center.dy)
              ..close();
            canvas.drawPath(dia, markPaint);
        }

        if (selected) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
            Paint()
              ..color = borderColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SameGamePainter oldDelegate) => true;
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

class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: accent ? cs.primary : cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
