import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'snake_engine.dart';

class SnakeScreen extends StatefulWidget {
  const SnakeScreen({super.key, required this.config});

  final SnakeConfig config;

  @override
  State<SnakeScreen> createState() => _SnakeScreenState();
}

class _SnakeScreenState extends State<SnakeScreen> {
  late SnakeEngine _engine;
  Timer? _timer;
  Offset? _swipeOrigin;
  bool _recordedRun = false;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _timer?.cancel();
    _engine = SnakeEngine(widget.config);
    _recordedRun = false;
    _timer = Timer.periodic(
      Duration(milliseconds: widget.config.stepMs),
      (_) => _tick(),
    );
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    final res = _engine.step();
    if (res == SnakeStepResult.ate) {
      HapticService.light();
    } else if (res == SnakeStepResult.gameOver || res == SnakeStepResult.won) {
      HapticService.heavy();
      _timer?.cancel();
      if (!_recordedRun) {
        _recordedRun = true;
        _showEndDialog();
      }
    }
    setState(() {});
  }

  Future<void> _showEndDialog() async {
    final res = await StorageService.instance.recordArcadeRun(
      widget.config.recordKey,
      score: _engine.score,
      stageReached: _engine.length,
      maxCombo: _engine.applesEaten,
      bricksDestroyed: _engine.applesEaten,
    );
    final earned = CurrencyService.rewardForArcade(
      score: _engine.score * 5,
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
                    _engine.isWon ? '全盘通关' : '游戏结束',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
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
                        child: _Cell(label: '本局长度', value: '${_engine.length}'),
                      ),
                      VerticalDivider(width: 1, color: cs.outlineVariant),
                      Expanded(
                        child: _Cell(
                          label: '最长纪录',
                          value: '${res.record.bestStage}',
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
                        _startNew();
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
    final wasPaused = _engine.isPaused;
    if (!wasPaused) setState(() => _engine.isPaused = true);
    showGameGuideSheet(
      context,
      code: 'SNAKE',
      title: '贪吃蛇',
      subtitle: '操作方式与模式说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '全域轻扫转向',
          body: '在屏幕任意区域向上/下/左/右轻轻滑动即可控制蛇转向。支持连续快速预输入（如快滑「右→下」），急转弯不吞操作。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '经典边界 vs 穿墙循环',
          body: '经典边界模式撞墙即止；穿墙循环模式穿过边缘会从对面出现，适合练习长蛇盘绕。',
        ),
      ],
      algorithmSubtitle: '双槽输入缓冲队列 + 尾格释放判定',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '为什么急转弯不会误判自撞？',
          body: '采用长度为 2 的方向输入缓冲队列，每次入队都以队列末尾方向做 180° 互斥检查，每步严格消费一个方向，杜绝同一帧内双拐自撞颈部的经典 Bug。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '追尾合法性判定',
          body: '当蛇头即将进入当前蛇尾格且该步未吃到食物时，蛇尾会同步离开，碰撞检测排除末尾一节，允许完美的紧贴追尾盘绕。',
        ),
      ],
    ).then((_) {
      if (mounted && !wasPaused) setState(() => _engine.isPaused = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record =
        StorageService.instance.getArcadeRecord(widget.config.recordKey);

    return PopScope(
      canPop: _engine.score == 0 || _recordedRun,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        _engine.isPaused = true;
        setState(() {});
        final choice = await showScoreExitDialog(
          context,
          title: '退出贪吃蛇',
          scoreText: '${_engine.score} 分',
        );
        if (!mounted || choice == null) return;
        if (choice == 'settle' && !_recordedRun) {
          _recordedRun = true;
          final res = await StorageService.instance.recordArcadeRun(
            widget.config.recordKey,
            score: _engine.score,
            stageReached: _engine.length,
            maxCombo: _engine.applesEaten,
            bricksDestroyed: _engine.applesEaten,
          );
          final earned = CurrencyService.rewardForArcade(
            score: _engine.score * 5,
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
            const Flexible(child: Text('贪吃蛇', overflow: TextOverflow.ellipsis)),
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
          IconButton(
            tooltip: _engine.isPaused ? '继续' : '暂停',
            onPressed: () {
              HapticService.selection();
              setState(() => _engine.isPaused = !_engine.isPaused);
            },
            icon: Icon(
              _engine.isPaused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
              size: 22,
            ),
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
                _Hud(label: 'SCORE', value: '${_engine.score}', accent: true),
                _Sep(color: cs.outlineVariant),
                _Hud(
                  label: 'HIGH',
                  value:
                      '${record.highScore > _engine.score ? record.highScore : _engine.score}',
                ),
                _Sep(color: cs.outlineVariant),
                _Hud(label: 'LEN', value: '${_engine.length}'),
                const Spacer(),
                Text(
                  widget.config.variant.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _swipeOrigin = e.localPosition,
                onPointerMove: (e) {
                  final origin = _swipeOrigin;
                  if (origin == null) return;
                  final delta = e.localPosition - origin;
                  if (delta.distance < 18) return;
                  if (delta.dx.abs() > delta.dy.abs()) {
                    _engine.queueDirection(
                      delta.dx > 0 ? SnakeDir.right : SnakeDir.left,
                    );
                  } else {
                    _engine.queueDirection(
                      delta.dy > 0 ? SnakeDir.down : SnakeDir.up,
                    );
                  }
                  HapticService.selection();
                  _swipeOrigin = e.localPosition;
                },
                onPointerUp: (_) => _swipeOrigin = null,
                onPointerCancel: (_) => _swipeOrigin = null,
                child: Container(
                  color: bc.boardBackground,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(14),
                  child: AspectRatio(
                    aspectRatio: widget.config.cols / widget.config.rows,
                    child: Container(
                      decoration: BoxDecoration(
                        color: bc.cellRevealed,
                        border: Border.all(
                          color: widget.config.variant == SnakeVariant.walled
                              ? cs.onSurface.withValues(alpha: 0.45)
                              : cs.outlineVariant,
                          width: widget.config.variant == SnakeVariant.walled
                              ? 2.0
                              : 1.0,
                        ),
                      ),
                      child: Stack(
                        children: [
                          CustomPaint(
                            size: Size.infinite,
                            painter: _SnakePainter(
                              engine: _engine,
                              ink: cs.onSurface,
                              accent: cs.primary,
                              gridColor: bc.gridMinor,
                            ),
                          ),
                          if (_engine.isPaused)
                            Container(
                              color: cs.surface.withValues(alpha: 0.65),
                              alignment: Alignment.center,
                              child: Text(
                                'PAUSED',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 3.0,
                                  color: cs.onSurface,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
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

class _SnakePainter extends CustomPainter {
  _SnakePainter({
    required this.engine,
    required this.ink,
    required this.accent,
    required this.gridColor,
  });

  final SnakeEngine engine;
  final Color ink;
  final Color accent;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rows = engine.config.rows;
    final cols = engine.config.cols;
    final cw = size.width / cols;
    final ch = size.height / rows;

    // Crisp subtle grid
    final gPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.35)
      ..strokeWidth = 0.6;
    for (var r = 1; r < rows; r++) {
      canvas.drawLine(Offset(0, r * ch), Offset(size.width, r * ch), gPaint);
    }
    for (var c = 1; c < cols; c++) {
      canvas.drawLine(Offset(c * cw, 0), Offset(c * cw, size.height), gPaint);
    }

    // Food
    if (engine.food != null) {
      final (fr, fc) = engine.food!;
      final center = Offset((fc + 0.5) * cw, (fr + 0.5) * ch);
      canvas.drawCircle(center, cw * 0.34, Paint()..color = accent);
    }

    // Snake body
    for (var i = engine.body.length - 1; i >= 0; i--) {
      final (r, c) = engine.body[i];
      final isHead = i == 0;
      final pad = isHead ? 0.8 : 1.4;
      final rect = Rect.fromLTWH(
        c * cw + pad,
        r * ch + pad,
        cw - pad * 2,
        ch - pad * 2,
      );
      final alpha = isHead
          ? 1.0
          : (0.92 - (i / (engine.body.length + 4)) * 0.45).clamp(0.42, 0.92);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2.0)),
        Paint()..color = isHead ? accent : ink.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SnakePainter oldDelegate) => true;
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
