import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';

/// Illustrated Nonogram Guide + L1–L3 Strategy Diagrams + Inspiration Points
/// + bottom toggle to Algorithm & Code Principles.
Future<void> showNonogramGuideSheet(BuildContext context) {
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
                    // Header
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
                                  showCode ? '算法与代码原理' : '玩法与推理技巧',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  showCode
                                      ? 'O(L·K) 前后缀 DP 求解器与两档出题策略'
                                      : '经典 / 残局 · 100% 唯一解纯逻辑',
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

                    // Body
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                        children: showCode
                            ? _buildCodeContent(context)
                            : _buildGuideContent(context),
                      ),
                    ),

                    // Bottom toggle link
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
                            showCode ? '返回玩法与推理技巧' : '查看算法与代码实现原理',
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
      title: '按行列数字还原隐藏图案',
      body: '每行左侧和每列顶部的数字，代表该行/列连续涂黑块的长度与顺序（相邻两段至少隔 1 个空格）。\n'
          '• 首格锁态拖动：从空格起手拖为连涂，从黑格起手拖为连擦；拖动自动锁定横/竖轴。\n'
          '• 长按反切工具：原地长按约 0.26 秒震动切换为另一工具，不松手可直接拖涂。\n'
          '• 实时冲突提醒：若某行/列已涂成无解状态，数字提示会自动标红；「完成行/列自动补×」可在中枢页开关。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: 'L1 · 单行重叠法',
      title: '最常用的开局突破口',
      body: '看图：5 格的一行里要放连续 4 格黑块，无论靠左放还是靠右放，中间 3 格一定会被重叠覆盖 → 直接涂黑！',
      diagram: const _NonogramMiniDiagram(kind: _NonoDiagramKind.overlap),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: 'L2 · 行列交叉与隔断',
      title: '用 × 压缩空间，连锁推出新格',
      body: '看图：某列先标出了一格 ×，把原本 5 格截断成左侧 1 格 + 右侧 3 格。此时提示为 3 的黑块只能落在右侧 3 格，顺势把左侧标 ×！',
      diagram: const _NonogramMiniDiagram(kind: _NonoDiagramKind.split),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: 'L3 · 假设反证（残局模式）',
      title: '小盘残局卡住时的终极武器',
      body: '残局模式专挑 5×5 / 6×6 / 8×8 小盘硬核题：单看每一行都推不动时，不妨假设某个关键格涂黑，顺着行列推两步若出现矛盾，则该格必定留空(×)。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: '灵感点 ◆',
      title: '获取与提示消耗规则',
      body: '• 通关奖励：按模式与盘面给 +1 / +2 / +3 / +4 ◆（破个人最佳用时额外 +1 ◆）。\n'
          '• 局内提示：轻提示（高亮当前可推进的那一行或列）消耗 1 ◆；完整提示（直接标出关键目标格）消耗 2 ◆。\n'
          '• 若盘面存在涂错导致的矛盾，数字会自动标红，点提示也会免费指出冲突位置。',
    ),
  ];
}

List<Widget> _buildCodeContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '01 · O(L·K) 前后缀 DP 线求解器',
      title: '微秒级单行确定性推导',
      body: '正向计算 pref[i][j]（前 i 格能否合法放入前 j 段）与反向 suff[i][j]，结合一维差分数组 O(1) 标记每个格子的 canBeOne / canBeZero，单行推导仅需 O(L × K) 时间。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '02 · 两档变体与结构化难度评分',
      title: '100% 纯逻辑无猜校验与 800–2400 难度分',
      body: '• 经典：空间聚类去噪 + 严格限制全满行 ≤ 1、填充率 34%–72%，要求开局有 2–5 条带明显重叠的突破口行/列，全程纯单线逻辑无猜。\n'
          '• 残局：零全满行、极低开局重叠，每道题均通过纯逻辑求解器（L1/L2 约束传播 + L3 单步假设反证）从空盘推导至唯一终局，彻底杜绝蒙猜。\n'
          '• 结构化难度分（800–2400）：综合最高推理层级、约束传播轮数、每轮信息增益瓶颈度、L3 反证深度与线索认知复杂度评定，并划分入门至宗师 6 档。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '03 · 延迟防冲突交互时序',
      title: '自动补×与行熄灭的 320ms 静置防抖',
      body: '手指按下时可能触发 260ms 长按反切工具，因此起手与拖动过程中不会立即熄灭行提示或补×；仅在松手后静置 320ms（期间无新触摸）才统一触发自动补×与行熄灭，兼顾流畅与防误触。',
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

enum _NonoDiagramKind { overlap, split }

class _NonogramMiniDiagram extends StatelessWidget {
  const _NonogramMiniDiagram({required this.kind});

  final _NonoDiagramKind kind;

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
          size: const Size(248, 66),
          painter: _NonoDiagramPainter(
            kind: kind,
            ink: cs.onSurface,
            muted: cs.outlineVariant,
            surface: cs.surfaceContainerLowest,
            accent: cs.primary,
          ),
        ),
      ),
    );
  }
}

class _NonoDiagramPainter extends CustomPainter {
  _NonoDiagramPainter({
    required this.kind,
    required this.ink,
    required this.muted,
    required this.surface,
    required this.accent,
  });

  final _NonoDiagramKind kind;
  final Color ink;
  final Color muted;
  final Color surface;
  final Color accent;

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos,
    Color color, {
    double size = 12,
    FontWeight weight = FontWeight.w700,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  void _drawCell(Canvas canvas, Rect rect, {bool filled = false, bool cross = false}) {
    canvas.drawRect(rect, Paint()..color = surface);
    if (filled) {
      canvas.drawRect(rect.deflate(2.5), Paint()..color = ink);
    } else if (cross) {
      final p = Paint()
        ..color = ink.withValues(alpha: 0.45)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      final d = rect.deflate(9);
      canvas.drawLine(d.topLeft, d.bottomRight, p);
      canvas.drawLine(d.topRight, d.bottomLeft, p);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  void _drawHighlight(Canvas canvas, Rect rect, Color color) {
    canvas.drawRect(
      rect.deflate(1.0),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const s = 30.0;
    const left = 34.0;
    const top = 6.0;

    switch (kind) {
      case _NonoDiagramKind.overlap:
        _drawText(canvas, '4', const Offset(12, top + 6), accent,
            size: 15, weight: FontWeight.w800);
        for (var i = 0; i < 5; i++) {
          final rect = Rect.fromLTWH(left + i * s, top, s, s);
          _drawCell(canvas, rect, filled: i >= 1 && i <= 3);
        }
        for (var i = 1; i <= 3; i++) {
          _drawHighlight(canvas, Rect.fromLTWH(left + i * s, top, s, s), accent);
        }
        _drawText(canvas, '左靠 / 右靠 均覆盖中间 3 格 → 必涂黑',
            const Offset(12, top + s + 12), ink, size: 11);

      case _NonoDiagramKind.split:
        _drawText(canvas, '3', const Offset(12, top + 6), accent,
            size: 15, weight: FontWeight.w800);
        for (var i = 0; i < 5; i++) {
          final rect = Rect.fromLTWH(left + i * s, top, s, s);
          _drawCell(
            canvas,
            rect,
            filled: i >= 2,
            cross: i == 0 || i == 1,
          );
        }
        for (var i = 2; i < 5; i++) {
          _drawHighlight(canvas, Rect.fromLTWH(left + i * s, top, s, s), accent);
        }
        _drawText(canvas, '× 把行切开，3 只能落在右侧 3 格',
            const Offset(12, top + s + 12), ink, size: 11);
    }
  }

  @override
  bool shouldRepaint(covariant _NonoDiagramPainter oldDelegate) => false;
}
