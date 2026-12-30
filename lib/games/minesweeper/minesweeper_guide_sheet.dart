import 'package:flutter/material.dart';

/// Illustrated Swiss-minimal guide sheet for Minesweeper (opened from Hub '?').
/// Includes visual mini-board diagrams for L1/L2/L4, Inspiration Points rules,
/// and a bottom toggle to view Algorithm & Code Principles.
Future<void> showMinesweeperGuideSheet(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: cs.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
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
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 14, 10, 12),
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
                                  showCode ? '扫雷 · 算法与实现原理' : '扫雷指南与推理技巧',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  showCode
                                      ? '无猜生成、4 层分级证明与极小锚点剪枝'
                                      : '玩法说明、L1–L4 难度层级图解与灵感点规则',
                                  style: TextStyle(
                                    fontSize: 12,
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

                    // Content
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                        children: showCode
                            ? _buildCodeContent(context)
                            : _buildGuideContent(context),
                      ),
                    ),

                    // Footer toggle to Algorithm/Code Notes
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
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(3),
                          ),
                          side: BorderSide(color: cs.outlineVariant),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onPressed: () => setLocal(() => showCode = !showCode),
                        icon: Icon(
                          showCode
                              ? Icons.menu_book_rounded
                              : Icons.code_rounded,
                          size: 17,
                          color: cs.primary,
                        ),
                        label: Text(
                          showCode ? '返回扫雷图文指南' : '查看算法与代码实现原理 →',
                          style: TextStyle(
                            fontSize: 13,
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

List<Widget> _buildGuideContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    _GuideBlock(
      tag: '基础玩法',
      title: '翻开所有安全格即通关',
      body: '格子里的数字代表周围 8 格中的地雷数量。底部按钮可一键反转「点按开格 / 长按标旗」并自动记忆；点击已标齐雷数的数字格可快捷开格。本游戏所有盘面均保证 100% 纯逻辑无猜。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: 'L1 · 单格直推',
      title: '最基础的直接判断',
      body: '某个数字周围的未开格数量刚好等于剩余雷数 → 全部必为雷；周围已标旗数等于该数字 → 其余未开格全安全。',
      diagram: const _MiniBoardDiagram(kind: _DiagramKind.l1),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: 'L2 · 双格差集（“1-2”式）',
      title: '相邻两个数字做区域减法',
      body: '看图：左边的 1 覆盖 A、B 两格（最多 1 雷），右边的 2 覆盖 A、B、C 三格（共 2 雷）。两式相减立刻得出：C 必为雷！这就是所有“1-2”、“1-2-1”定式的共同原理。',
      diagram: const _MiniBoardDiagram(kind: _DiagramKind.l2),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: 'L3 & L4 · 深层推理与残局',
      title: '多格反证（L3）与剩余雷数博弈（L4）',
      body: '• L3 多格反证：两两做差推不动时，串联 3 个以上数字假设某格有雷，若推出矛盾则它必安全。\n'
          '• L4 全局剩雷数：看图，左右两块区域各自至少藏 1 颗雷，而顶部总剩雷数刚好只剩 2 颗 → 外围孤立的空白格必定全安全！地狱模式专挑这类小而硬核的残局。',
      diagram: const _MiniBoardDiagram(kind: _DiagramKind.l4),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    _GuideBlock(
      tag: '灵感点 ◆',
      title: '获取与提示消耗规则',
      body: '• 通关奖励：按难度给 +1 / +2 / +3 / +4 ◆（破个人最佳用时额外 +1 ◆）。\n'
          '• 局内提示：轻提示（只高亮推理层级与关键数字）消耗 1 ◆；完整提示（直接标出安全/必雷目标格）消耗 2 ◆。\n'
          '• 踩雷撤回：误触踩雷时可消耗 1 ◆ 撤回此步继续推演（本局通关不再获得灵感点收益）。\n'
          '• 若盘面存在误标旗，系统会免费提醒逻辑矛盾，不扣灵感点。',
    ),
  ];
}

List<Widget> _buildCodeContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '01 · 4 层证明求解器',
      title: '严格按 L1 → L2 → L3 → L4 逐层推进',
      body: '求解器每推出一个新格就立刻退回 L1 重试，只在卡住时才升级到下一层：L2 对相邻边界做集合差集；L3 对连通分量做带剪枝的精确 DFS 回溯；L4 汇总各分量合法雷数区间 [min, max]，结合全局剩余雷数裁剪不可能分支并判定孤立格。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '02 · 三模式生成策略',
      title: '经典 / 烧脑 / 地狱的算法差异',
      body: '• 经典：首击 3×3 安全区，后台 Isolate 校验 100% 确定性无猜。\n'
          '• 烧脑：~33% 高雷密先做极小锚点剪枝，再额外多预开 ~25% 冗余数字格，把推理量控制在流畅的 L2 节奏。\n'
          '• 地狱：6×6~10×8 高密零冗余，后台批量试筛并优先挑选触发 L3/L4 深层推导的残局。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '03 · 3BV 复杂度指标',
      title: '衡量扫雷效率的国际标准',
      body: '3BV = 0 值连通开阔区个数 + 不与任何 0 值区相邻的数字格数（扣除预开格）。3BV/s 越高，代表你在单位时间内完成的纯有效逻辑操作越多。',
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

enum _DiagramKind { l1, l2, l4 }

class _MiniBoardDiagram extends StatelessWidget {
  const _MiniBoardDiagram({required this.kind});

  final _DiagramKind kind;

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
          size: switch (kind) {
            _DiagramKind.l1 => const Size(210, 72),
            _DiagramKind.l2 => const Size(240, 74),
            _DiagramKind.l4 => const Size(260, 88),
          },
          painter: _MiniDiagramPainter(
            kind: kind,
            ink: cs.onSurface,
            muted: cs.outlineVariant,
            surface: cs.surfaceContainerLowest,
            hidden: cs.surfaceContainerHigh,
            accent: cs.primary,
            danger: cs.error,
          ),
        ),
      ),
    );
  }
}

class _MiniDiagramPainter extends CustomPainter {
  _MiniDiagramPainter({
    required this.kind,
    required this.ink,
    required this.muted,
    required this.surface,
    required this.hidden,
    required this.accent,
    required this.danger,
  });

  final _DiagramKind kind;
  final Color ink;
  final Color muted;
  final Color surface;
  final Color hidden;
  final Color accent;
  final Color danger;

  void _drawCell(
    Canvas canvas,
    Rect rect, {
    required bool isHidden,
    String? text,
    Color? textColor,
  }) {
    canvas.drawRect(rect, Paint()..color = isHidden ? hidden : surface);
    canvas.drawRect(
      rect,
      Paint()
        ..color = muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    if (text != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: textColor ?? ink,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(rect.center.dx - tp.width / 2, rect.center.dy - tp.height / 2),
      );
    }
  }

  /// Drawn in a second pass (slightly inset) so adjacent cell fills never
  /// cover or clip the highlight frame.
  void _drawHighlight(Canvas canvas, Rect rect, Color color) {
    canvas.drawRect(
      rect.deflate(1.0),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _drawCaption(Canvas canvas, String text, Offset pos, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const s = 32.0;
    const safeGreen = Color(0xFF15803D);
    switch (kind) {
      case _DiagramKind.l1:
        const r00 = Rect.fromLTWH(8, 4, s, s);
        const r01 = Rect.fromLTWH(8 + s, 4, s, s);
        const r10 = Rect.fromLTWH(8, 4 + s, s, s);
        const r11 = Rect.fromLTWH(8 + s, 4 + s, s, s);
        _drawCell(canvas, r00, isHidden: false, text: '1', textColor: accent);
        _drawCell(canvas, r01, isHidden: false);
        _drawCell(canvas, r10, isHidden: false);
        _drawCell(canvas, r11, isHidden: true, text: '雷', textColor: danger);
        _drawHighlight(canvas, r00, accent);
        _drawHighlight(canvas, r11, danger);
        _drawCaption(canvas, '仅剩 1 格未开', const Offset(88, 17), ink);
        _drawCaption(canvas, '→ 此格必为雷', const Offset(88, 37), danger);

      case _DiagramKind.l2:
        const r00 = Rect.fromLTWH(8, 5, s, s);
        const r01 = Rect.fromLTWH(8 + s, 5, s, s);
        const r02 = Rect.fromLTWH(8 + s * 2, 5, s, s);
        const r10 = Rect.fromLTWH(8, 5 + s, s, s);
        const r11 = Rect.fromLTWH(8 + s, 5 + s, s, s);
        const r12 = Rect.fromLTWH(8 + s * 2, 5 + s, s, s);

        _drawCell(canvas, r00, isHidden: false, text: '1', textColor: accent);
        _drawCell(canvas, r01, isHidden: false, text: '2', textColor: safeGreen);
        _drawCell(canvas, r02, isHidden: false);

        _drawCell(canvas, r10,
            isHidden: true, text: 'A', textColor: ink.withValues(alpha: 0.65));
        _drawCell(canvas, r11,
            isHidden: true, text: 'B', textColor: ink.withValues(alpha: 0.65));
        _drawCell(canvas, r12, isHidden: true, text: 'C', textColor: danger);

        _drawHighlight(canvas, r00, accent);
        _drawHighlight(canvas, r01, accent);
        _drawHighlight(canvas, r12, danger);

        _drawCaption(canvas, 'A+B = 1 雷', const Offset(116, 14), ink);
        _drawCaption(canvas, 'A+B+C = 2 雷', const Offset(116, 31), ink);
        _drawCaption(canvas, '→ C 必为雷', const Offset(116, 49), danger);

      case _DiagramKind.l4:
        _drawCaption(canvas, '剩余总雷数 = 2', const Offset(6, 2), danger);
        const top = 24.0;
        const l0 = Rect.fromLTWH(6, top, s, s);
        const l1 = Rect.fromLTWH(6 + s, top, s, s);
        const m0 = Rect.fromLTWH(84, top, s, s);
        const m1 = Rect.fromLTWH(84 + s, top, s, s);
        const iso = Rect.fromLTWH(168, top, s, s);

        _drawCell(canvas, l0, isHidden: false, text: '1', textColor: accent);
        _drawCell(canvas, l1, isHidden: true, text: '?');
        _drawCell(canvas, m0, isHidden: false, text: '1', textColor: accent);
        _drawCell(canvas, m1, isHidden: true, text: '?');
        _drawCell(canvas, iso, isHidden: true, text: '安', textColor: safeGreen);

        _drawHighlight(canvas, l0, accent);
        _drawHighlight(canvas, m0, accent);
        _drawHighlight(canvas, iso, safeGreen);

        _drawCaption(canvas, '两处已占 2 雷', const Offset(6, 66), ink);
        _drawCaption(canvas, '→ 孤立格必安全', const Offset(146, 66), safeGreen);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniDiagramPainter oldDelegate) => false;
}
