import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';

/// Illustrated Sudoku Guide + Deduction Diagrams + Algorithm Principles.
Future<void> showSudokuGuideSheet(BuildContext context) {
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
                                      ? '随机终盘构造、逐格挖空与 MRV 唯一解校验'
                                      : '经典 9×9 唯一解数字推理',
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
    const _GuideBlock(
      tag: '核心规则与操作',
      title: '每行、每列、每个 3×3 宫填入不重复的 1–9',
      body: '在 9×9 盘面中填入数字 1–9，使每一行、每一列及粗线划分的 9 个 3×3 宫内，1–9 恰好各出现一次。\n'
          '• 联动高亮：点选任意格后，自动高亮同行、同列、同宫区域，以及盘面中所有相同数字（含相同候选笔记）。\n'
          '• 冲突提醒：若填入的数字与同行、同列或同宫已有数字重复，冲突格将立即标红提示。\n'
          '• 盘面编辑：顶栏支持单格擦除、清空全部标记与撤销，撤销支持回退最多 200 步。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '技巧 01 · 宫 / 行列排除',
      title: '用已有同数字划掉整行整列，锁定唯一落点',
      body: '观察一个 3×3 宫，寻找数字 7 的落点：上方两行与左侧一列均已出现 7，排除这些交叉行列后，该宫内只剩右下角一格可填 7。同理也可对单行或单列逐一排除。',
      diagram: _SudokuMiniDiagram(kind: _SudokuDiagramKind.crossHatching),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '技巧 02 · 唯一余数',
      title: '同行、同列、同宫已占 8 个数字，剩余 1 个必填',
      body: '当排除法暂时卡壳时，聚焦某个空格：统计它所在行、列、宫内已经出现的所有数字。若 1–9 中已有 8 个出现（例如只缺 6），则该格必然填 6。',
      diagram: _SudokuMiniDiagram(kind: _SudokuDiagramKind.nakedSingle),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '技巧 03 · 候选数笔记',
      title: '记录可能候选，落子后自动清理同区域笔记',
      body: '面对标准或困难盘面，点击键盘右下角「笔记」进入候选数模式，在空格内记下所有可能数字：\n'
          '• 当某格候选缩减到仅剩 1 个数字，或某数字在同行、同列、同宫的笔记中仅出现 1 次时，即可直接确定落子。\n'
          '• 每次填入正式数字后，系统会自动清除同行、同列、同宫内对应的相同候选笔记，省去手动逐格擦除。',
      diagram: _SudokuMiniDiagram(kind: _SudokuDiagramKind.notesAutoClean),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '灵感点 ◆',
      title: '通关奖励与免费机制',
      body: '• 难度奖励：入门 +2 ◆、标准 +3 ◆、困难 +4 ◆；\n'
          '• 新纪录加成：刷新对应难度的个人最佳用时，额外奖励 +1 ◆；\n'
          '• 永久免费：常规撤销、单格擦除、清空标记以及盘面数字冲突标红均不消耗灵感点。',
    ),
  ];
}

List<Widget> _buildCodeContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '01 · 随机终盘生成',
      title: '洗牌回溯构造合法 9×9 完整终盘',
      body: '生成器在 81 格一维数组上顺序寻找空格，将候选数字 1–9 随机洗牌后逐一尝试，并实时校验同行、同列及所在 3×3 宫无冲突；遇到死路即回溯，直至填满全部 81 格。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '02 · 逐格挖空与唯一解校验',
      title: '每挖一格即验证解数严格为 1',
      body: '拿到终盘后，将 0–80 格坐标随机打乱依次尝试挖空，直至剩余已知数达到目标规格（入门 42 格、标准 34 格、困难 28 格）。每次挖空都会以「解数上限 = 2」调用求解器：仅当解数严格为 1 时保留挖空，否则立即恢复，从数学上保证 100% 唯一解。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '03 · 最小剩余值（MRV）剪枝与位掩码',
      title: '优先展开候选最少的空格，大幅压缩搜索树',
      body: '唯一解校验器采用最小剩余值（MRV）启发式：每层递归扫描全部空格，用整数位掩码统计每格的合法候选数，并优先选择候选数最少的空格分支；若发现候选数为 0 立即剪枝返回，发现候选数为 1 立即停止扫描。一旦找到第 2 个解便提前终止，避免冗余回溯。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '04 · 独立线程计算与快照撤销',
      title: '后台 Isolate 异步出题，保持界面流畅',
      body: '终盘生成与唯一解校验通过 Dart 的 Isolate.run 在独立线程完成，不阻塞主渲染线程；局内维护最多 200 步盘面与笔记快照栈，支持随时无损撤销，落子时自动同步剔除同区域对应候选数。',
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

enum _SudokuDiagramKind { crossHatching, nakedSingle, notesAutoClean }

class _SudokuMiniDiagram extends StatelessWidget {
  const _SudokuMiniDiagram({required this.kind});

  final _SudokuDiagramKind kind;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Center(
        child: CustomPaint(
          size: const Size(256, 86),
          painter: _SudokuDiagramPainter(
            kind: kind,
            ink: cs.onSurface,
            muted: cs.outlineVariant,
            subInk: cs.onSurfaceVariant,
            accent: cs.primary,
            surface: cs.surfaceContainerLowest,
          ),
        ),
      ),
    );
  }
}

class _SudokuDiagramPainter extends CustomPainter {
  _SudokuDiagramPainter({
    required this.kind,
    required this.ink,
    required this.muted,
    required this.subInk,
    required this.accent,
    required this.surface,
  });

  final _SudokuDiagramKind kind;
  final Color ink;
  final Color muted;
  final Color subInk;
  final Color accent;
  final Color surface;

  void _drawCenteredText(
    Canvas canvas,
    String text,
    Offset center,
    Color color, {
    double size = 13,
    FontWeight weight = FontWeight.w800,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: weight,
          fontFeatures: const [FontFeature.tabularFigures()],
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

  void _draw3x3Grid(Canvas canvas, double ox, double oy, double cell) {
    final boxRect = Rect.fromLTWH(ox, oy, cell * 3, cell * 3);
    canvas.drawRect(boxRect, Paint()..color = surface);

    final inner = Paint()
      ..color = muted
      ..strokeWidth = 0.9;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(
        Offset(ox + i * cell, oy),
        Offset(ox + i * cell, oy + cell * 3),
        inner,
      );
      canvas.drawLine(
        Offset(ox, oy + i * cell),
        Offset(ox + cell * 3, oy + i * cell),
        inner,
      );
    }
    canvas.drawRect(
      boxRect,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 22.0;
    switch (kind) {
      case _SudokuDiagramKind.crossHatching:
        const ox = 28.0;
        const oy = 16.0;
        _draw3x3Grid(canvas, ox, oy, cell);

        // Excluded rows (0 and 1) and excluded col (0)
        final elimFill = Paint()..color = subInk.withValues(alpha: 0.14);
        canvas.drawRect(Rect.fromLTWH(ox, oy, cell * 3, cell * 2), elimFill);
        canvas.drawRect(Rect.fromLTWH(ox, oy + cell * 2, cell, cell), elimFill);

        // Existing digit in (2,1)
        _drawCenteredText(
          canvas,
          '4',
          const Offset(ox + cell * 1.5, oy + cell * 2.5),
          ink,
        );

        // Highlight target cell (2,2)
        final target = Rect.fromLTWH(ox + cell * 2, oy + cell * 2, cell, cell);
        canvas.drawRect(
          target,
          Paint()..color = accent.withValues(alpha: 0.18),
        );
        _drawCenteredText(canvas, '7', target.center, accent, size: 14);

        // Redraw outer frame crisply
        canvas.drawRect(
          const Rect.fromLTWH(ox, oy, cell * 3, cell * 3),
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );

        // External 7 indicators along rows 0, 1 and col 0
        final rayPaint = Paint()
          ..color = accent.withValues(alpha: 0.55)
          ..strokeWidth = 1.2;
        for (var r = 0; r < 2; r++) {
          final cy = oy + (r + 0.5) * cell;
          _drawCenteredText(canvas, '7', Offset(ox - 12, cy), subInk, size: 11);
          canvas.drawLine(Offset(ox - 4, cy), Offset(ox + cell * 3, cy), rayPaint);
        }
        final cx = ox + 0.5 * cell;
        _drawCenteredText(canvas, '7', Offset(cx, oy - 9), subInk, size: 11);
        canvas.drawLine(Offset(cx, oy - 2), Offset(cx, oy + cell * 3), rayPaint);

        _drawCaption(canvas, '行列已有 7 排除', const Offset(112, 24), ink);
        _drawCaption(canvas, '→ 宫内仅剩 1 格必填 7', const Offset(112, 44), accent);

      case _SudokuDiagramKind.nakedSingle:
        const ox = 16.0;
        const oy = 10.0;
        _draw3x3Grid(canvas, ox, oy, cell);

        const boxDigits = [
          ['1', '8', '3'],
          ['4', '', '9'],
          ['7', '2', '5'],
        ];
        for (var r = 0; r < 3; r++) {
          for (var c = 0; c < 3; c++) {
            final rect = Rect.fromLTWH(ox + c * cell, oy + r * cell, cell, cell);
            if (r == 1 && c == 1) {
              canvas.drawRect(
                rect,
                Paint()..color = accent.withValues(alpha: 0.18),
              );
              _drawCenteredText(canvas, '6', rect.center, accent, size: 14);
            } else {
              _drawCenteredText(canvas, boxDigits[r][c], rect.center, ink, size: 12.5);
            }
          }
        }
        canvas.drawRect(
          const Rect.fromLTWH(ox, oy, cell * 3, cell * 3),
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );

        _drawCaption(canvas, '同区域已出现 8 个数', const Offset(100, 24), ink);
        _drawCaption(canvas, '→ 唯一余数必为 6', const Offset(100, 44), accent);

      case _SudokuDiagramKind.notesAutoClean:
        const s = 46.0;
        const ox1 = 10.0;
        const oy = 20.0;
        const ox2 = 84.0;

        // Left cell with notes {2, 4, 7}
        final leftRect = const Rect.fromLTWH(ox1, oy, s, s);
        canvas.drawRect(leftRect, Paint()..color = surface);
        canvas.drawRect(
          leftRect,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        _drawNoteCell(canvas, leftRect, const {2, 4, 7}, strikeDigit: 4);

        // Arrow in middle
        _drawCenteredText(
          canvas,
          '→',
          const Offset((ox1 + s + ox2) / 2, oy + s / 2),
          accent,
          size: 16,
        );

        // Right cell after peer places 4: {2, 7}
        final rightRect = const Rect.fromLTWH(ox2, oy, s, s);
        canvas.drawRect(rightRect, Paint()..color = surface);
        canvas.drawRect(
          rightRect,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        _drawNoteCell(canvas, rightRect, const {2, 7});

        _drawCaption(canvas, '同区填入正式数 4', const Offset(144, 24), ink);
        _drawCaption(canvas, '→ 候选 4 自动清除', const Offset(144, 44), accent);
    }
  }

  void _drawNoteCell(
    Canvas canvas,
    Rect rect,
    Set<int> notes, {
    int? strikeDigit,
  }) {
    final sub = rect.width / 3;
    for (var n = 1; n <= 9; n++) {
      if (!notes.contains(n)) continue;
      final r = (n - 1) ~/ 3;
      final c = (n - 1) % 3;
      final center = Offset(
        rect.left + (c + 0.5) * sub,
        rect.top + (r + 0.5) * sub,
      );
      final isStrike = n == strikeDigit;
      if (isStrike) {
        canvas.drawRect(
          Rect.fromCenter(center: center, width: sub - 2, height: sub - 2),
          Paint()..color = accent.withValues(alpha: 0.16),
        );
      }
      _drawCenteredText(
        canvas,
        '$n',
        center,
        isStrike ? accent : subInk,
        size: 10.5,
        weight: isStrike ? FontWeight.w900 : FontWeight.w700,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SudokuDiagramPainter oldDelegate) => false;
}
