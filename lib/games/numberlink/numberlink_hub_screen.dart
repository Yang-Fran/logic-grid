import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'numberlink_engine.dart';
import 'numberlink_screen.dart';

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
    showNumberlinkGuideSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    var totalWins = 0;
    var bestStreak = 0;
    var clearedSpecs = 0;
    for (final p in NumberlinkConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
      if (r.wins > 0) clearedSpecs++;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('同色连线'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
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
                      '同色端点两两相连，路径不交叉且密铺全盘',
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3-column metrics panel
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(3),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _MetricCell(
                      label: '总通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _MetricCell(
                      label: '已破规格',
                      value: '$clearedSpecs/${NumberlinkConfig.presets.length}',
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _MetricCell(
                      label: '最长连胜',
                      value: '$bestStreak',
                    ),
                  ),
                ],
              ),
            ),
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
                  _PresetRow(
                    config: NumberlinkConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(NumberlinkConfig.presets[i].recordKey),
                    onTap: () {
                      HapticService.selection();
                      _openPlay(NumberlinkConfig.presets[i]);
                    },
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

class _MetricCell extends StatelessWidget {
  const _MetricCell({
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
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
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

class _PresetRow extends StatelessWidget {
  const _PresetRow({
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
            Expanded(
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
                ],
              ),
            ),
            if (record.bestSeconds != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDuration(record.bestSeconds!),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                  Text(
                    '胜 ${record.wins}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            else
              Text(
                '未通关',
                style: TextStyle(
                  fontSize: 12.5,
                  color: cs.onSurfaceVariant,
                ),
              ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Illustrated Numberlink Guide + Strategy Diagrams + Algorithm Principles.
Future<void> showNumberlinkGuideSheet(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cs.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
    ),
    builder: (context) {
      var showAlgorithm = false;
      return StatefulBuilder(
        builder: (context, setLocal) {
          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.48,
            maxChildSize: 0.94,
            expand: false,
            builder: (context, scrollController) {
              return SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Swiss top bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: cs.outlineVariant),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  showAlgorithm ? '算法与代码原理' : '玩法与技巧说明',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: cs.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  showAlgorithm ? '同色连线 · 算法与代码原理' : '同色连线',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  showAlgorithm
                                      ? '蛇形哈密顿路径构造与 Backbite 随机切分'
                                      : '连起所有同色端点，路径不交叉且密铺全盘',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ),

                    // Scrollable body
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                        children: showAlgorithm
                            ? _buildAlgorithmContent(context)
                            : _buildGameplayContent(context),
                      ),
                    ),

                    // Bottom toggle footer
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        border: Border(
                          top: BorderSide(color: cs.outlineVariant),
                        ),
                      ),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: cs.outlineVariant),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        onPressed: () {
                          HapticService.selection();
                          setLocal(() => showAlgorithm = !showAlgorithm);
                        },
                        icon: Icon(
                          showAlgorithm
                              ? Icons.menu_book_rounded
                              : Icons.code_rounded,
                          size: 17,
                          color: cs.primary,
                        ),
                        label: Text(
                          showAlgorithm ? '返回玩法与技巧说明' : '查看算法与代码原理 →',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

List<Widget> _buildGameplayContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      indexLabel: '01',
      title: '核心规则与手势操作',
      body: '• 同色相连：按住任意彩色圆点沿横纵格线拖动，连接到同色另一端点。\n'
          '• 不可交叉：每格只能被一条路径占用，不能穿过其他颜色的端点。\n'
          '• 密铺全盘：不仅要连通全部色对，最终还必须铺满棋盘上 100% 的格子。\n'
          '• 顺滑调整：按住已有路径中间可直接续画或原路回退；穿过异色线条会自动截断对方，右上角可一键清空当前连线。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '02',
      title: '技巧 · 边角贴墙走',
      body: '棋盘四个角落各自只有两个相邻格。只要角落本身不是端点，经过它的路径就必须从一侧外墙进入、紧贴另一侧外墙拐出。因此靠近边角或紧贴外缘的同色端点，优先考虑沿外墙绕行，避免把角落孤立成无法填满的死格。',
      diagram: _NumberlinkMiniDiagram(kind: _DiagramKind.cornerWall),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '03',
      title: '技巧 · 唯一出口与被迫延伸',
      body: '每条未完成的路径末端至少需要一个出口；任意普通空格也必须有一进一出两条通道。当某个空格或端点周围被墙体与已有线路围堵、只剩唯一相邻空位时，这一步就是唯一正解。顺着“唯一出口”连锁推进，常能一口气锁定整条线路。',
      diagram: _NumberlinkMiniDiagram(kind: _DiagramKind.forcedExit),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '04',
      title: '技巧 · 拓扑隔离判断',
      body: '一条连线像城墙一样会把棋盘分割成左右或内外两个独立区域。连线前先扫视其余未连通的端点：如果某条捷径把另一种颜色的两个端点隔在墙的两侧，则必然导致交叉冲突，必须绕到对方外侧让出通道。',
      diagram: _NumberlinkMiniDiagram(kind: _DiagramKind.topologySplit),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '05',
      title: '灵感点 ◆ 通关奖励',
      body: '按棋盘规格发放通关奖励：入门（5×5）奖励 +1 ◆，经典（6×6）与进阶（7×7）奖励 +2 ◆，挑战（8×8）奖励 +3 ◆；刷新当前规格个人最佳用时再额外奖励 +1 ◆。',
    ),
  ];
}

List<Widget> _buildAlgorithmContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      indexLabel: '01',
      title: '初始蛇形哈密顿路径',
      body: '生成器不会随机撒点后再暴力搜索，而是先在 N×N 网格上构造一条确定性的蛇形哈密顿路径（偶数行从左向右、奇数行从右向左依次串联 0 到 N²−1）。这条初始路径天然无交叉、不重复，且 100% 覆盖棋盘全部格子。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '02',
      title: 'Backbite 局部翻转充分混合',
      body: '为了彻底消除蛇形路径的规则痕迹，引擎执行 25×N² 轮 Backbite 局部翻转。每轮随机选择当前路径的首端或尾端，在其上下左右邻格中寻找路径上的非相邻节点作为切点，并将对应的后缀或前缀整体原地逆序。每次翻转都能保持路径连续与全盘覆盖，在几毫秒内得到高度随机的哈密顿路径。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '03',
      title: '路径连续切分与 100% 可解保证',
      body: '根据规格设定目标色对数（5×5 为 4 对、6×6 为 5 对、7×7 为 6 对、8×8 为 7 对），沿着打乱后的哈密顿路径顺次切分为长度不少于 3 格的连续区间，仅把每段的首尾格作为彩色端点呈现给玩家。因为所有色对原本就拼合成一条完整的哈密顿路径，每局在生成时即 100% 保证存在密铺解。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      indexLabel: '04',
      title: '交互约束与胜负判定',
      body: '对局状态以颜色为键记录有序格点序列。拖动步进严格校验曼哈顿距离等于 1（仅允许四向相邻移动）；回踩自身路径会立即截断回退，进入异色路径则截断对方对应位置之后的线段，且禁止穿越异色端点。当全部色对均首尾连通且覆盖格数等于 N² 时，立即判定通关。',
    ),
  ];
}

class _GuideBlock extends StatelessWidget {
  const _GuideBlock({
    required this.indexLabel,
    required this.title,
    required this.body,
    this.diagram,
  });

  final String indexLabel;
  final String title;
  final String body;
  final Widget? diagram;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 30,
          child: Text(
            indexLabel,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: cs.primary,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                body,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: cs.onSurfaceVariant,
                ),
              ),
              if (diagram != null) ...[
                const SizedBox(height: 12),
                diagram!,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

enum _DiagramKind { cornerWall, forcedExit, topologySplit }

class _NumberlinkMiniDiagram extends StatelessWidget {
  const _NumberlinkMiniDiagram({required this.kind});

  final _DiagramKind kind;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Center(
        child: CustomPaint(
          size: const Size(256, 82),
          painter: _NumberlinkDiagramPainter(
            kind: kind,
            ink: cs.onSurface,
            muted: cs.outlineVariant,
            accent: cs.primary,
            error: cs.error,
          ),
        ),
      ),
    );
  }
}

class _NumberlinkDiagramPainter extends CustomPainter {
  _NumberlinkDiagramPainter({
    required this.kind,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.error,
  });

  final _DiagramKind kind;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color error;

  static const _blue = Color(0xFF2563EB);
  static const _red = Color(0xFFDC2626);
  static const _green = Color(0xFF16A34A);

  void _drawGrid(Canvas canvas, double ox, double oy, int cols, int rows,
      double cell) {
    final gp = Paint()
      ..color = muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var r = 0; r <= rows; r++) {
      canvas.drawLine(
        Offset(ox, oy + r * cell),
        Offset(ox + cols * cell, oy + r * cell),
        gp,
      );
    }
    for (var c = 0; c <= cols; c++) {
      canvas.drawLine(
        Offset(ox + c * cell, oy),
        Offset(ox + c * cell, oy + rows * cell),
        gp,
      );
    }
  }

  Offset _center(double ox, double oy, int c, int r, double cell) {
    return Offset(ox + (c + 0.5) * cell, oy + (r + 0.5) * cell);
  }

  void _drawPipe(Canvas canvas, List<Offset> pts, Color color, double width) {
    if (pts.length < 2) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawDot(Canvas canvas, Offset center, Color color, double radius) {
    canvas.drawCircle(center, radius, Paint()..color = color);
  }

  void _drawCaption(Canvas canvas, String text, Offset pos, Color color,
      {double size = 11.5}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 24.0;
    const ox = 8.0;
    const oy = 5.0;

    switch (kind) {
      case _DiagramKind.cornerWall:
        _drawGrid(canvas, ox, oy, 3, 3, cell);
        // Outer corner path mandatory through (0,0)
        final p1 = _center(ox, oy, 2, 0, cell);
        final corner = _center(ox, oy, 0, 0, cell);
        final p2 = _center(ox, oy, 0, 2, cell);
        _drawPipe(canvas, [p1, corner, p2], _blue, 7.5);
        _drawDot(canvas, p1, _blue, 6.8);
        _drawDot(canvas, p2, _blue, 6.8);
        // Inner red dot showing why blue hugs the corner wall
        _drawDot(canvas, _center(ox, oy, 1, 1, cell), _red, 6.5);
        _drawCaption(canvas, '角落非端点', const Offset(96, 20), ink);
        _drawCaption(canvas, '→ 必贴两条外墙拐弯', const Offset(96, 40), accent);

      case _DiagramKind.forcedExit:
        _drawGrid(canvas, ox, oy, 3, 3, cell);
        // Occupied top row & left col blocking cell (1,1) except right/down
        final blockTint = Paint()..color = _green.withValues(alpha: 0.14);
        canvas.drawRect(
            const Rect.fromLTWH(ox, oy, cell * 3, cell), blockTint);
        _drawPipe(
          canvas,
          [
            _center(ox, oy, 0, 0, cell),
            _center(ox, oy, 2, 0, cell),
          ],
          _green,
          7.0,
        );
        _drawDot(canvas, _center(ox, oy, 0, 0, cell), _green, 6.5);
        _drawDot(canvas, _center(ox, oy, 2, 0, cell), _green, 6.5);
        // Blue endpoint at (0,1) with wall left, green above, red below -> forced right
        final bStart = _center(ox, oy, 0, 1, cell);
        final bNext = _center(ox, oy, 1, 1, cell);
        final bTurn = _center(ox, oy, 2, 1, cell);
        _drawPipe(canvas, [bStart, bNext, bTurn], _blue, 7.5);
        _drawDot(canvas, bStart, _blue, 6.8);
        _drawDot(canvas, _center(ox, oy, 0, 2, cell), _red, 6.5);
        _drawCaption(canvas, '三面受阻的端点', const Offset(96, 20), ink);
        _drawCaption(canvas, '→ 只能沿唯一出口延伸', const Offset(96, 40), accent);

      case _DiagramKind.topologySplit:
        _drawGrid(canvas, ox, oy, 3, 3, cell);
        // Bad straight vertical wall splitting red endpoints on left & right
        final topB = _center(ox, oy, 1, 0, cell);
        final botB = _center(ox, oy, 1, 2, cell);
        _drawPipe(canvas, [topB, botB], error.withValues(alpha: 0.45), 6.5);
        // Cross mark on bad wall
        final mid = _center(ox, oy, 1, 1, cell);
        final xp = Paint()
          ..color = error
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(mid + const Offset(-5, -5), mid + const Offset(5, 5), xp);
        canvas.drawLine(mid + const Offset(5, -5), mid + const Offset(-5, 5), xp);
        _drawDot(canvas, topB, _blue, 6.5);
        _drawDot(canvas, botB, _blue, 6.5);
        _drawDot(canvas, _center(ox, oy, 0, 1, cell), _red, 6.5);
        _drawDot(canvas, _center(ox, oy, 2, 1, cell), _red, 6.5);
        _drawCaption(canvas, '直连会隔断红点', const Offset(96, 20), error);
        _drawCaption(canvas, '→ 需绕行外侧留出通道', const Offset(96, 40), ink);
    }
  }

  @override
  bool shouldRepaint(covariant _NumberlinkDiagramPainter oldDelegate) => false;
}
