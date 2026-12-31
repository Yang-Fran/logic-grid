import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../../services/currency_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'breakout_engine.dart';

class BreakoutScreen extends StatefulWidget {
  const BreakoutScreen({super.key, required this.config});

  final BreakoutConfig config;

  @override
  State<BreakoutScreen> createState() => _BreakoutScreenState();
}

class _BreakoutScreenState extends State<BreakoutScreen>
    with SingleTickerProviderStateMixin {
  late BreakoutEngine _engine;
  late Ticker _ticker;
  late bool _useIconPowerUps;
  Duration? _lastElapsed;
  bool _recordedRun = false;

  @override
  void initState() {
    super.initState();
    _useIconPowerUps =
        StorageService.instance.loadBreakoutPowerStyle() == 'icon';
    _engine = BreakoutEngine(widget.config);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _restart() {
    HapticFeedback.lightImpact();
    setState(() {
      _engine = BreakoutEngine(widget.config);
      _lastElapsed = null;
      _recordedRun = false;
    });
  }

  void _togglePowerStyle() {
    HapticFeedback.selectionClick();
    setState(() => _useIconPowerUps = !_useIconPowerUps);
    StorageService.instance
        .saveBreakoutPowerStyle(_useIconPowerUps ? 'icon' : 'letter');
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;

    final dt = (elapsed - prev).inMicroseconds / 1e6;
    final events = _engine.step(dt);

    for (final e in events) {
      switch (e) {
        case BreakoutEvent.paddleHit:
          HapticFeedback.selectionClick();
        case BreakoutEvent.brickBreak:
          HapticFeedback.lightImpact();
        case BreakoutEvent.powerUp:
        case BreakoutEvent.stageClear:
          HapticFeedback.mediumImpact();
        case BreakoutEvent.lifeLost:
        case BreakoutEvent.gameOver:
          HapticFeedback.heavyImpact();
        case BreakoutEvent.none:
        case BreakoutEvent.wallHit:
        case BreakoutEvent.brickHit:
          break;
      }
    }

    if (_engine.isGameOver && !_recordedRun) {
      _recordedRun = true;
      _finishRun();
    }

    setState(() {});
  }

  Future<void> _finishRun() async {
    final res = await StorageService.instance.recordArcadeRun(
      widget.config.recordKey,
      score: _engine.score,
      stageReached: _engine.stage,
      maxCombo: _engine.maxCombo,
      bricksDestroyed: _engine.bricksDestroyed,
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
                    '本局结束 · ${widget.config.label}',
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
                        child: _ResultCell(
                          label: '历史最高',
                          value: '${res.record.highScore}',
                          accent: true,
                        ),
                      ),
                      VerticalDivider(width: 1, color: cs.outlineVariant),
                      Expanded(
                        child: _ResultCell(
                          label: '抵达波次',
                          value: 'STAGE ${_engine.stage}',
                        ),
                      ),
                      VerticalDivider(width: 1, color: cs.outlineVariant),
                      Expanded(
                        child: _ResultCell(
                          label: '最大连击',
                          value: '×${_engine.maxCombo}',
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
                      child: Text('返回中枢', style: TextStyle(color: cs.onSurface)),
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
    final wasPaused = _engine.isPaused;
    if (!wasPaused) setState(() => _engine.isPaused = true);

    showGameGuideSheet(
      context,
      code: '03 · BREAKOUT',
      title: '极简打砖块',
      subtitle: '全域滑动控板、削球伪物理与道具说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '全域左右滑动（告别误触 Home 栏）',
          body: '整个游戏区域（含左右边缘）任意高度都可左右滑动控制挡板，无需贴着屏幕最底边操作，既不挡视野也不会误触全面屏手势。点按即可发球。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '滑块削球伪物理 + 落点控角',
          body: '撞击挡板左右两侧可打出尖锐斜角；接球瞬间横向滑动挡板，还会把滑动速度叠加进球的横移（削球变向），更容易把球打进微粒矩阵的走廊缺口！',
        ),
        GuideSection(
          indexLabel: '03',
          title: '三种道具（支持图标 / 字母切换）',
          body: '宽板（W / ◄►）：挡板加宽 10 秒；多球（M / ∴）：场上球分裂加倍（最多 8 球）；穿透（P / ▲）：6 秒内直线凿穿整排砖块不反弹！顶栏可随时切换图标或字母显示。',
        ),
      ],
      algorithmSubtitle: '120Hz 帧同步 + 4× 子步防穿模 + 速度叠加削球',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '120Hz 原生 Ticker + 4× 子步物理',
          body: '绑定屏幕原生刷新率，每帧拆分为 4 个物理子步逐次积分检测，确保在 24×18 高密度微粒矩阵与高速球下绝不穿模或漏判。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '滑块速度滤波与伪物理削球',
          body: '引擎对挡板瞬时位移做一阶指数平滑滤波得到 paddleVx，碰撞时与相对落点 hitRel 按 0.85·hitRel + 0.22·paddleVx 融合映射至 [-67°, +67°]，兼顾高操控性与防死循环横飞。',
        ),
        GuideSection(
          indexLabel: '03',
          title: 'Circle-AABB 最近点法线反射',
          body: '将球心钳制到砖块矩形区间求最近点，比较 |dx| 与 |dy| 判定法线方向，配合微粒粒子池上限控制保持 120fps 恒定帧率。',
        ),
      ],
    ).then((_) {
      if (mounted && !wasPaused) {
        setState(() {
          _engine.isPaused = false;
          _lastElapsed = null;
        });
      }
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
          title: '退出打砖块',
          scoreText: '${_engine.score} 分 · 第 ${_engine.stage} 关',
        );
        if (!mounted || choice == null) return;
        if (choice == 'settle' && !_recordedRun) {
          _recordedRun = true;
          final res = await StorageService.instance.recordArcadeRun(
            widget.config.recordKey,
            score: _engine.score,
            stageReached: _engine.stage,
            maxCombo: _engine.maxCombo,
            bricksDestroyed: _engine.bricksDestroyed,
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
            Flexible(
              child: Text(
                widget.config.variant == BreakoutVariant.micro
                    ? '微粒打砖块'
                    : '极简打砖块',
                overflow: TextOverflow.ellipsis,
              ),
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
            tooltip: '玩法与算法说明',
            onPressed: _openGuideSheet,
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
          IconButton(
            tooltip: _engine.isPaused ? '继续' : '暂停',
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() {
                _engine.isPaused = !_engine.isPaused;
                _lastElapsed = null;
              });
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
            onPressed: _restart,
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
        ],
      ),
      body: Column(
        children: [
          // Swiss HUD strip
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
                _HudCell(
                  label: 'SCORE',
                  value: '${_engine.score}',
                  accent: true,
                ),
                _HudSep(color: cs.outlineVariant),
                _HudCell(
                  label: 'HIGH',
                  value:
                      '${record.highScore > _engine.score ? record.highScore : _engine.score}',
                ),
                _HudSep(color: cs.outlineVariant),
                _HudCell(label: 'STAGE', value: '${_engine.stage}'),
                const Spacer(),
                if (_engine.combo >= 2)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      '×${_engine.combo}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: cs.onPrimary,
                      ),
                    ),
                  ),
                // Power-up display toggle: Icon vs Letter (W/M/P)
                InkWell(
                  onTap: _togglePowerStyle,
                  borderRadius: BorderRadius.circular(3),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      border: Border.all(color: cs.outlineVariant),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      _useIconPowerUps ? '道具:图标' : '道具:WMP',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(left: 4),
                        decoration: BoxDecoration(
                          color: i < _engine.lives
                              ? cs.primary
                              : cs.outlineVariant.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Full-width 120Hz Interactive Arena (touch anywhere horizontally!)
          Expanded(
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const aspect = BreakoutEngine.worldW / BreakoutEngine.worldH;
                  double arenaW = constraints.maxWidth - 12;
                  double arenaH = arenaW / aspect;
                  if (arenaH > constraints.maxHeight - 12) {
                    arenaH = constraints.maxHeight - 12;
                    arenaW = arenaH * aspect;
                  }
                  final leftPad = (constraints.maxWidth - arenaW) / 2;

                  void updatePaddleFromLocalX(double localX) {
                    final norm = ((localX - leftPad) / arenaW).clamp(0.0, 1.0);
                    _engine.setPaddleNormalizedX(norm);
                  }

                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      updatePaddleFromLocalX(e.localPosition.dx);
                      if (_engine.hasStuckBall && !_engine.isPaused) {
                        HapticFeedback.lightImpact();
                        _engine.launchStuckBalls();
                      }
                    },
                    onPointerMove: (e) {
                      updatePaddleFromLocalX(e.localPosition.dx);
                    },
                    child: Container(
                      color: bc.boardBackground,
                      alignment: Alignment.center,
                      child: Container(
                        width: arenaW,
                        height: arenaH,
                        decoration: BoxDecoration(
                          color: bc.cellRevealed,
                          border:
                              Border.all(color: cs.outlineVariant, width: 1.2),
                        ),
                        child: Stack(
                          children: [
                            CustomPaint(
                              size: Size(arenaW, arenaH),
                              painter: _BreakoutPainter(
                                engine: _engine,
                                useIconPowerUps: _useIconPowerUps,
                                ink: cs.onSurface,
                                accent: cs.primary,
                                muted: cs.outlineVariant,
                                surface: bc.cellRevealed,
                              ),
                            ),
                            if (_engine.hasStuckBall && !_engine.isPaused)
                              Positioned(
                                bottom: arenaH * 0.14,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerLowest
                                          .withValues(alpha: 0.92),
                                      border:
                                          Border.all(color: cs.outlineVariant),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      '点击发球 · 全屏任意位置左右滑动控板',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                  ),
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
                  );
                },
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _BreakoutPainter extends CustomPainter {
  _BreakoutPainter({
    required this.engine,
    required this.useIconPowerUps,
    required this.ink,
    required this.accent,
    required this.muted,
    required this.surface,
  });

  final BreakoutEngine engine;
  final bool useIconPowerUps;
  final Color ink;
  final Color accent;
  final Color muted;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / BreakoutEngine.worldW;
    final sy = size.height / BreakoutEngine.worldH;

    final bgGrid = Paint()
      ..color = muted.withValues(alpha: 0.22)
      ..strokeWidth = 0.7;
    for (var i = 1; i < 8; i++) {
      final x = (size.width / 8) * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), bgGrid);
    }

    // Bricks
    for (final br in engine.bricks) {
      final rect = Rect.fromLTWH(br.x * sx, br.y * sy, br.w * sx, br.h * sy);
      final Color fillColor;
      if (br.isWall) {
        fillColor = br.hp >= 2
            ? ink.withValues(alpha: 0.52)
            : ink.withValues(alpha: 0.28);
      } else if (br.accent) {
        fillColor = accent;
      } else {
        fillColor = br.hp >= 2 ? ink : ink.withValues(alpha: 0.78);
      }
      canvas.drawRect(rect, Paint()..color = fillColor);

      if (br.hp >= 2 && engine.config.variant != BreakoutVariant.micro) {
        canvas.drawRect(
          rect.deflate(2.5),
          Paint()
            ..color = surface.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1,
        );
      }
    }

    // Power-ups (Icon or Letter mode!)
    for (final pu in engine.powerUps) {
      final cx = pu.x * sx;
      final cy = pu.y * sy;
      final rect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: 26,
        height: 17,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
        Paint()..color = accent,
      );

      if (useIconPowerUps) {
        _drawPowerIcon(canvas, Offset(cx, cy), pu.type, surface);
      } else {
        final label = switch (pu.type) {
          BreakoutPowerType.wide => 'W',
          BreakoutPowerType.multi => 'M',
          BreakoutPowerType.pierce => 'P',
        };
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: surface,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
      }
    }

    // Particles
    for (final p in engine.particles) {
      final s = 3.0 * p.life.clamp(0.2, 1.0);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(p.x * sx, p.y * sy), width: s, height: s),
        Paint()
          ..color = (p.accent ? accent : ink)
              .withValues(alpha: p.life.clamp(0.0, 1.0)),
      );
    }

    // Paddle
    final padRect = Rect.fromCenter(
      center: Offset(engine.paddleX * sx, BreakoutEngine.paddleY * sy),
      width: engine.paddleWidth * sx,
      height: BreakoutEngine.paddleH * sy,
    );
    canvas.drawRect(
      padRect,
      Paint()..color = engine.wideTimer > 0 ? accent : ink,
    );

    // Balls
    final ballPaint = Paint()..color = engine.pierceTimer > 0 ? accent : ink;
    for (final b in engine.balls) {
      canvas.drawCircle(
        Offset(b.x * sx, b.y * sy),
        engine.ballRadius * sx,
        ballPaint,
      );
    }
  }

  void _drawPowerIcon(
    Canvas canvas,
    Offset c,
    BreakoutPowerType type,
    Color color,
  ) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = color;

    switch (type) {
      case BreakoutPowerType.wide:
        // Horizontal expand arrows ◄─►
        canvas.drawLine(Offset(c.dx - 7, c.dy), Offset(c.dx + 7, c.dy), p);
        canvas.drawLine(Offset(c.dx - 7, c.dy), Offset(c.dx - 4, c.dy - 3), p);
        canvas.drawLine(Offset(c.dx - 7, c.dy), Offset(c.dx - 4, c.dy + 3), p);
        canvas.drawLine(Offset(c.dx + 7, c.dy), Offset(c.dx + 4, c.dy - 3), p);
        canvas.drawLine(Offset(c.dx + 7, c.dy), Offset(c.dx + 4, c.dy + 3), p);
      case BreakoutPowerType.multi:
        // Three balls triangle ∴
        canvas.drawCircle(Offset(c.dx, c.dy - 3.2), 2.1, fill);
        canvas.drawCircle(Offset(c.dx - 4.2, c.dy + 2.8), 2.1, fill);
        canvas.drawCircle(Offset(c.dx + 4.2, c.dy + 2.8), 2.1, fill);
      case BreakoutPowerType.pierce:
        // Sharp upward piercing arrow ▲
        final path = Path()
          ..moveTo(c.dx, c.dy - 5)
          ..lineTo(c.dx + 4.5, c.dy + 3.5)
          ..lineTo(c.dx, c.dy + 1.2)
          ..lineTo(c.dx - 4.5, c.dy + 3.5)
          ..close();
        canvas.drawPath(path, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _BreakoutPainter oldDelegate) => true;
}

class _HudCell extends StatelessWidget {
  const _HudCell({
    required this.label,
    required this.value,
    this.accent = false,
  });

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

class _HudSep extends StatelessWidget {
  const _HudSep({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: color,
    );
  }
}

class _ResultCell extends StatelessWidget {
  const _ResultCell({
    required this.label,
    required this.value,
    this.accent = false,
  });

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
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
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
      ),
    );
  }
}
