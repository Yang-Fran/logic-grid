import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';

/// Illustrated Slitherlink Guide + Classic Pattern Diagrams + Algorithm Principles.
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
                                      ? '单连通区域边界构造与确定性线索剪枝'
                                      : '沿点阵格线画出唯一闭合回路',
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
    _GuideBlock(
      tag: '基础玩法与手势',
      title: '画出一条不分叉、不交叉的唯一闭合回路',
      body: '格子里的数字（0–3）表示它四周恰好有几条边属于回路；空网格不限制边数。\n'
          '• 磁吸划动：手指顺着格线滑动即可连续画线或标 ×；起手边的状态自动锁定本次拖动行为。\n'
          '• 模式反转：底部一键切换「点按画线 / 长按标 ×」与「点按标 × / 长按画线」并自动记忆。\n'
          '• 冲突提醒：分叉顶点（超过 2 条线）或超额数字会自动标红。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: '定式 01 · 角落的 3',
      title: '角落位置天然锁死两条外角边',
      body: '看图：放在棋盘角落的 3，如果外侧两条角边有任何一条不画，剩下的 3 条边无论怎么选都会在角顶点形成死胡同 → 外侧两条角边必画！',
      diagram: const _SlitherMiniDiagram(kind: _SlitherDiagramKind.corner3),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: '定式 02 · 相邻 3-3',
      title: '两个紧挨的 3 必画三条平行边',
      body: '看图：两个左右相邻的 3，中间共享边与左右两侧的外边一共三条平行线必定全画（否则中间两个顶点会同时产生分叉）。',
      diagram: const _SlitherMiniDiagram(kind: _SlitherDiagramKind.adj33),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '灵感点 ◆',
      title: '通关奖励规则',
      body: '通关按棋盘规格奖励 +1 / +2 / +3 / +4 ◆（破个人最佳用时额外 +1 ◆）。右上角可随时清空标记重新推演（支持撤销），撤销永久免费。',
    ),
  ];
}

List<Widget> _buildCodeContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '01 · 无捏合单连通区域构造',
      title: '拓扑保证目标必为单一简单闭合回路',
      body: '生成器先在格网内随机生长一块单连通内部区域，同时验证外部区域连通且不存在 2×2 棋盘对角“捏合顶点”，从而从拓扑上 100% 保证其边界是一条单一闭合回路。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '02 · 确定性求解器驱动线索剪枝',
      title: '逐格挖空并校验唯一解',
      body: '算出每格精确数字后，随机尝试挖空数字并用内置求解器（格数传播 + 顶点度数 0/2 约束 + 死胡同消除）校验——只有仍能唯一推出的挖空才被保留。',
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
        // 1x1 corner cell
        canvas.drawRect(const Rect.fromLTWH(ox, oy, s, s),
            gridPaint..style = PaintingStyle.stroke);
        // Top & left outer corner edges mandatory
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
        // 1x2 cells
        canvas.drawRect(const Rect.fromLTWH(ox, oy, s, s),
            gridPaint..style = PaintingStyle.stroke);
        canvas.drawRect(const Rect.fromLTWH(ox + s, oy, s, s),
            gridPaint..style = PaintingStyle.stroke);
        // Three vertical parallel edges mandatory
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
