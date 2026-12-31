import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';

/// Illustrated Slitherlink Guide + Classic/Hex Pattern Diagrams + Algorithm Principles.
Future<void> showSlitherlinkGuideSheet(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cs.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
    ),
    builder: (context) {
      var showCode = false;
      return StatefulBuilder(
        builder: (context, setLocal) {
          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.5,
            maxChildSize: 0.94,
            expand: false,
            builder: (context, scrollController) {
              return SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                                  showCode ? '算法与代码原理' : '玩法与常用定式',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  showCode
                                      ? '统一平面图拓扑、确定性剪枝与求解器级难度评分'
                                      : '沿点阵或蜂窝格线画出唯一闭合回路',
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
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                        children: showCode
                            ? _buildCodeContent(context)
                            : _buildGuideContent(context),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: cs.outlineVariant),
                        ),
                      ),
                      child: SizedBox(
                        width: double.infinity,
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
                            setLocal(() => showCode = !showCode);
                          },
                          icon: Icon(
                            showCode
                                ? Icons.menu_book_rounded
                                : Icons.code_rounded,
                            size: 17,
                          ),
                          label: Text(
                            showCode ? '返回玩法与常用定式' : '查看算法与代码实现原理',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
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

List<Widget> _buildGuideContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '基础玩法与手势',
      title: '画出一条不分叉、不交叉的唯一闭合回路',
      body: '格子里的数字表示它四周恰好有几条边属于回路（经典方格 0–3，六边蜂窝 0–5）；空格不限制边数。\n'
          '• 磁吸划动：手指顺着格线滑动即可连续画线或标 ×；起手边的状态自动锁定本次拖动行为。\n'
          '• 模式反转：底部一键切换「点按画线 / 长按标 ×」与「点按标 × / 长按画线」并自动记忆。\n'
          '• 冲突提醒：分叉顶点（超过 2 条线）或超额数字会自动标红。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '真变体 · 六边蜂窝 (0–5)',
      title: '每格六边、顶点度数上限为 3 的全新推演体验',
      body: '六边蜂窝网格中，每个内部顶点仅连接 3 条边，外边界顶点仅连接 2 条边：\n'
          '• 边界度 2 顶点上的两条边必然「同画或同空」，落在 1 或 5 格上会立刻锁死外角。\n'
          '• 内部度 3 顶点只要有一条边标 ×，其余两条边立刻形成强绑定对；若有一条线，另两条必一画一空。\n'
          '• 相邻的 5-5 或 5 与 0 的组合能迅速引发长链传导。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '定式 01 · 角落的 3',
      title: '角落位置天然锁死两条外角边',
      body: '看图：放在棋盘角落的 3，如果外侧两条角边有任何一条不画，剩下的 3 条边无论怎么选都会在角顶点形成死胡同 → 外侧两条角边必画！',
      diagram: _SlitherMiniDiagram(kind: _SlitherDiagramKind.corner3),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '定式 02 · 相邻 3-3',
      title: '两个紧挨的 3 必画三条平行边',
      body: '看图：两个左右相邻的 3，中间共享边与左右两侧的外边一共三条平行线必定全画（否则中间两个顶点会同时产生分叉）。',
      diagram: _SlitherMiniDiagram(kind: _SlitherDiagramKind.adj33),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '题目难度评分（800–2400）',
      title: '由内置求解器实测推理深度自动定级',
      body: '每道题都会依据求解器实际用到的最高技巧层级（基础传播 → 角偶定式 → 防提前闭环）、传播轮数与线索稀疏度评出标准化分值：\n'
          '• 入门（800–1099）· 进阶（1100–1399）· 熟练（1400–1749）\n'
          '• 专家（1750–2049）· 大师（2050–2400）',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '灵感点 ◆',
      title: '通关奖励规则',
      body: '通关按棋盘规格与题目难度评分综合奖励 +1 ~ +4 ◆（破个人最佳用时额外 +1 ◆）。右上角可随时清空标记重新推演（支持撤销），撤销永久免费。',
    ),
  ];
}

List<Widget> _buildCodeContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '01 · 统一平面图拓扑与无捏合回路构造',
      title: '一套图模型同时驱动经典方格与六边蜂窝',
      body: '引擎将方格与正六边形蜂窝统一抽象为 Cell–Edge–Vertex 平面图。生成闭合回路时采用低邻接度伸展权重与外接矩形扩张激励，确保回路舒展覆盖各边且面积占比合理；方格校验 2×2 捏合与外部连通性，六边形因顶点度数 ≤ 3 天然无捏合，仅需校验外部单连通即可 100% 保证单一闭合回路。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '02 · 优先剪除连续 0 与确定性唯一解校验',
      title: '分层挖空压低 0 提示密度',
      body: '挖空阶段按「成片连续 0 → 孤立 0 → 非 0 数字」的顺序逐格尝试，并由确定性求解器（格数传播 + 顶点 0/2 度数约束 + 绑定角偶性 + 防提前闭合子回路）校验，确保每道题 100% 逻辑唯一可解且盘面紧凑耐玩。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '03 · 求解器级难度评分（800–2400）',
      title: '阶梯式规则触发量化真实思考强度',
      body: '求解器仅在低阶规则停滞时才启用高阶定式，准确统计最高技巧层级、角偶步数、防闭环步数与总传播轮数，结合线索稀疏度与拓扑复杂度映射为 800–2400 标准化评分。',
    ),
  ];
}

class _GuideBlock extends StatelessWidget {
  const _GuideBlock({
    required this.tag,
    required this.title,
    required this.body,
    this.diagram,
  });

  final String tag;
  final String title;
  final String body;
  final Widget? diagram;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tag,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: cs.primary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: TextStyle(
            fontSize: 13,
            height: 1.55,
            color: cs.onSurfaceVariant,
          ),
        ),
        if (diagram != null) ...[
          const SizedBox(height: 12),
          diagram!,
        ],
      ],
    );
  }
}

enum _SlitherDiagramKind { corner3, adj33 }

class _SlitherMiniDiagram extends StatelessWidget {
  const _SlitherMiniDiagram({required this.kind});

  final _SlitherDiagramKind kind;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Center(
        child: CustomPaint(
          size: const Size(230, 74),
          painter: _SlitherDiagramPainter(
            kind: kind,
            ink: cs.onSurface,
            muted: cs.outlineVariant,
            accent: cs.primary,
          ),
        ),
      ),
    );
  }
}

class _SlitherDiagramPainter extends CustomPainter {
  _SlitherDiagramPainter({
    required this.kind,
    required this.ink,
    required this.muted,
    required this.accent,
  });

  final _SlitherDiagramKind kind;
  final Color ink;
  final Color muted;
  final Color accent;

  void _drawText(Canvas canvas, String text, Offset center, Color color,
      {double size = 16}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  void _drawCaption(Canvas canvas, String text, Offset pos, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const s = 34.0;
    final gridPaint = Paint()
      ..color = muted
      ..strokeWidth = 1.2;
    final linePaint = Paint()
      ..color = accent
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    final dotPaint = Paint()..color = ink;

    switch (kind) {
      case _SlitherDiagramKind.corner3:
        const ox = 20.0;
        const oy = 18.0;
        canvas.drawRect(const Rect.fromLTWH(ox, oy, s, s),
            gridPaint..style = PaintingStyle.stroke);
        canvas.drawLine(
            const Offset(ox, oy), const Offset(ox + s, oy), linePaint);
        canvas.drawLine(
            const Offset(ox, oy), const Offset(ox, oy + s), linePaint);
        for (final pt in const [
          Offset(ox, oy),
          Offset(ox + s, oy),
          Offset(ox, oy + s),
          Offset(ox + s, oy + s),
        ]) {
          canvas.drawCircle(pt, 2.8, dotPaint);
        }
        _drawText(canvas, '3', const Offset(ox + s / 2, oy + s / 2), ink);
        _drawCaption(canvas, '左上角 3', const Offset(82, 20), ink);
        _drawCaption(canvas, '→ 外侧两条角边必画', const Offset(82, 39), accent);

      case _SlitherDiagramKind.adj33:
        const ox = 16.0;
        const oy = 18.0;
        canvas.drawRect(const Rect.fromLTWH(ox, oy, s, s),
            gridPaint..style = PaintingStyle.stroke);
        canvas.drawRect(const Rect.fromLTWH(ox + s, oy, s, s),
            gridPaint..style = PaintingStyle.stroke);
        for (var i = 0; i <= 2; i++) {
          final x = ox + i * s;
          canvas.drawLine(Offset(x, oy), Offset(x, oy + s), linePaint);
        }
        for (var i = 0; i <= 2; i++) {
          final x = ox + i * s;
          canvas.drawCircle(Offset(x, oy), 2.8, dotPaint);
          canvas.drawCircle(Offset(x, oy + s), 2.8, dotPaint);
        }
        _drawText(canvas, '3', const Offset(ox + s / 2, oy + s / 2), ink);
        _drawText(canvas, '3', const Offset(ox + s * 1.5, oy + s / 2), ink);
        _drawCaption(canvas, '相邻 3-3', const Offset(104, 20), ink);
        _drawCaption(canvas, '→ 三条平行边必画', const Offset(104, 39), accent);
    }
  }

  @override
  bool shouldRepaint(covariant _SlitherDiagramPainter oldDelegate) => false;
}
