import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'binairo_engine.dart';
import 'binairo_screen.dart';

class BinairoHubScreen extends StatefulWidget {
  const BinairoHubScreen({super.key});

  @override
  State<BinairoHubScreen> createState() => _BinairoHubScreenState();
}

class _BinairoHubScreenState extends State<BinairoHubScreen> {
  Future<void> _openPlay(BinairoConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BinairoScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    var totalWins = 0;
    var bestStreak = 0;
    var clearedSpecs = 0;
    for (final p in BinairoConfig.presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
      if (r.wins > 0) clearedSpecs++;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('黑白平衡'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: () {
              HapticService.selection();
              showBinairoGuideSheet(context);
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
              const BinairoEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '黑白平衡',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '行列双色各半、禁止三连的纯逻辑推理',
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
                    child: _Metric(
                      label: '累计通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '最长连胜',
                      value: '$bestStreak',
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _Metric(
                      label: '已攻克规格',
                      value: '$clearedSpecs/${BinairoConfig.presets.length}',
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
                for (var i = 0; i < BinairoConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _BinairoPresetRow(
                    config: BinairoConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(BinairoConfig.presets[i].recordKey),
                    onTap: () => _openPlay(BinairoConfig.presets[i]),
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

class _Metric extends StatelessWidget {
  const _Metric({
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

class _BinairoPresetRow extends StatelessWidget {
  const _BinairoPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final BinairoConfig config;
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
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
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

/// Illustrated Binairo Guide + Deduction Diagrams + Algorithm Principles.
Future<void> showBinairoGuideSheet(BuildContext context) {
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
                                  showAlgorithm ? '算法与代码原理' : '玩法与技巧说明',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  showAlgorithm
                                      ? '随机回溯终盘构造与确定性逻辑挖空'
                                      : '黑白平衡 · 行列双色各半与禁三连推理',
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
                        children: showAlgorithm
                            ? _buildAlgorithmContent(context)
                            : _buildGameplayContent(context),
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
                            setLocal(() => showAlgorithm = !showAlgorithm);
                          },
                          icon: Icon(
                            showAlgorithm
                                ? Icons.menu_book_rounded
                                : Icons.code_rounded,
                            size: 17,
                          ),
                          label: Text(
                            showAlgorithm ? '返回玩法与技巧说明' : '查看算法与代码原理',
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

List<Widget> _buildGameplayContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '核心规则',
      title: '三大法则：禁三连、双色各半、行列互异',
      body: '点击空白格可在「深色实心圆 ● → 主色圆环 ○ → 空白」间循环切换；灰底格为题目初始给定，不可修改。\n'
          '① 禁止三连：同一行或同一列中，不能出现连续 3 个相同颜色（禁止 ●●● 或 ○○○）。\n'
          '② 行列双色各半：每一行、每一列中 ● 与 ○ 的数量恰好相等（6×6 各 3 枚，8×8 各 4 枚，10×10 各 5 枚）。\n'
          '③ 行列互不相同：经典规则要求任意两行、任意两列的排列互不完全相同（本作题库已保证仅靠前两条规则即可 100% 纯逻辑推完）。\n'
          '• 实时标红：某行或某列出现三连或单色超额时，整行/整列会自动标红提醒。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '实用技巧 01 · 夹心法则',
      title: '同色夹空（○ _ ○），中间必填异色',
      body: '当同一行或同一列中，两枚同色棋子之间恰好隔着一个空格时，若中间再填同色就会立刻构成三连，因此中间格必定填入另一种颜色。',
      diagram: _BinairoMiniDiagram(kind: _BinairoDiagramKind.sandwich),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '实用技巧 02 · 双连封边',
      title: '相连两同色（○○），两端必封异色',
      body: '只要看到横排或竖排紧挨着的两枚同色棋子，它们紧邻的左右（或上下）两侧空格都不能再延续同色，必须第一时间用异色封住两端。',
      diagram: _BinairoMiniDiagram(kind: _BinairoDiagramKind.pair),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '实用技巧 03 · 计数补全',
      title: '单色满一半，其余空格全填异色',
      body: '以 6×6 盘面为例，每行恰好需要 3 枚 ● 与 3 枚 ○。一旦某行已经放满 3 枚 ●，该行剩下的全部空格必然都是 ○，补齐后常能连锁触发新的夹心与双连。',
      diagram: _BinairoMiniDiagram(kind: _BinairoDiagramKind.halfCount),
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '灵感点 ◆',
      title: '通关奖励与免费撤销',
      body: '通关按棋盘规格奖励 +1（6×6）/ +2（8×8）/ +3（10×10）◆，刷新个人最佳用时额外 +1 ◆。局内撤销与清空标记永久免费，清空标记同样支持一键撤销。',
    ),
  ];
}

List<Widget> _buildAlgorithmContent(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return [
    const _GuideBlock(
      tag: '01 · 异步随机回溯生成终盘',
      title: '按行优先回溯并实时剪枝',
      body: '新局生成在后台独立线程中执行，避免阻塞界面绘制。生成器按行优先顺序逐格回溯填色，每格随机决定先试深色还是主色，并即时校验：向左/向上均不构成三连，且当前行与当前列的该色计数均未达到半数上限。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '02 · 贪心挖空与纯逻辑求解器校验',
      title: '确保每局 100% 无需盲猜即可唯一推出',
      body: '得到合法终盘后，将全部格子索引随机洗牌并逐格尝试挖空。每次挖空都会运行内置的确定性逻辑求解器：循环扫描全部行与列，反复应用「双连封边」「夹心补异」「半数补全」三条规则直至盘面不再变化。只有能将全盘空格全部唯一还原的挖空才会被保留，否则立即复原。',
    ),
    Divider(height: 24, color: cs.outlineVariant),
    const _GuideBlock(
      tag: '03 · 实时冲突检测与状态回溯',
      title: '线性行列校验与 200 步快照撤销栈',
      body: '对局期间每次点击都会将当前盘面快照压入撤销栈（最多保留 200 步，清空标记前同样压栈）。渲染层即时扫描每行每列的连续三同色与半数溢出并高亮提示；当全盘无空格且所有行列合法时自动判定通关。',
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

enum _BinairoDiagramKind { sandwich, pair, halfCount }

class _BinairoMiniDiagram extends StatelessWidget {
  const _BinairoMiniDiagram({required this.kind});

  final _BinairoDiagramKind kind;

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
          size: Size(kind == _BinairoDiagramKind.halfCount ? 250 : 240, 62),
          painter: _BinairoDiagramPainter(
            kind: kind,
            ink: cs.onSurface,
            accent: cs.primary,
            muted: cs.outlineVariant,
            cellBg: cs.surfaceContainerLowest,
            highlightBg: cs.primary.withValues(alpha: 0.10),
          ),
        ),
      ),
    );
  }
}

class _BinairoDiagramPainter extends CustomPainter {
  _BinairoDiagramPainter({
    required this.kind,
    required this.ink,
    required this.accent,
    required this.muted,
    required this.cellBg,
    required this.highlightBg,
  });

  final _BinairoDiagramKind kind;
  final Color ink;
  final Color accent;
  final Color muted;
  final Color cellBg;
  final Color highlightBg;

  /// val: -1 = empty, 0 = filled dark circle, 1 = hollow accent ring
  void _drawCell(
    Canvas canvas,
    Rect rect,
    int val, {
    bool highlight = false,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(2));
    canvas.drawRRect(
      rrect,
      Paint()..color = highlight ? highlightBg : cellBg,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = highlight ? accent : muted
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 1.4 : 1.0,
    );

    final radius = rect.width * 0.29;
    if (val == 0) {
      canvas.drawCircle(rect.center, radius, Paint()..color = ink);
    } else if (val == 1) {
      canvas.drawCircle(
        rect.center,
        radius,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset pos,
    Color color, {
    double size = 11.5,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos);
  }

  void _drawRow(
    Canvas canvas,
    double startX,
    double y,
    double cellSize,
    List<int> vals, {
    Set<int> highlights = const {},
  }) {
    const gap = 3.0;
    for (var i = 0; i < vals.length; i++) {
      final rect = Rect.fromLTWH(
        startX + i * (cellSize + gap),
        y,
        cellSize,
        cellSize,
      );
      _drawCell(canvas, rect, vals[i], highlight: highlights.contains(i));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case _BinairoDiagramKind.sandwich:
        const s = 28.0;
        const y = 17.0;
        _drawRow(canvas, 8, y, s, const [1, -1, 1]);
        _drawText(canvas, '→', const Offset(112, 22), accent, size: 15);
        _drawRow(
          canvas,
          136,
          y,
          s,
          const [1, 0, 1],
          highlights: const {1},
        );
        _drawText(canvas, '中间必填异色', const Offset(146, 48), accent, size: 10.5);

      case _BinairoDiagramKind.pair:
        const s = 26.0;
        const y = 18.0;
        _drawRow(canvas, 2, y, s, const [-1, 1, 1, -1]);
        _drawText(canvas, '→', const Offset(120, 22), accent, size: 14);
        _drawRow(
          canvas,
          136,
          y,
          s,
          const [0, 1, 1, 0],
          highlights: const {0, 3},
        );
        _drawText(canvas, '两端必封异色', const Offset(154, 48), accent, size: 10.5);

      case _BinairoDiagramKind.halfCount:
        const s = 28.0;
        const y = 6.0;
        // 6-cell row: 3 dark filled already -> remaining 2 empty must be ring
        _drawRow(
          canvas,
          32,
          y,
          s,
          const [0, 1, 0, 1, 0, 1],
          highlights: const {3, 5},
        );
        _drawText(
          canvas,
          '● 已满 3 枚 → 余下 2 个空格全补 ○',
          const Offset(34, 42),
          accent,
          size: 11,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _BinairoDiagramPainter oldDelegate) =>
      kind != oldDelegate.kind ||
      ink != oldDelegate.ink ||
      accent != oldDelegate.accent;
}
