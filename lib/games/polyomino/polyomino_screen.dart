import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'polyomino_engine.dart';

class PolyominoHubScreen extends StatefulWidget {
  const PolyominoHubScreen({super.key});

  @override
  State<PolyominoHubScreen> createState() => _PolyominoHubScreenState();
}

class _PolyominoHubScreenState extends State<PolyominoHubScreen> {
  Future<void> _openPlay(PolyominoConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PolyominoScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuide() {
    showGameGuideSheet(
      context,
      code: 'POLYOMINO',
      title: '拼块密铺',
      subtitle: '旋转翻转多连块，严丝合缝铺满棋盘',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '下方托盘中有一组形状各异的多连块。选中一块后可自由「旋转」或「翻转」，点击棋盘空位即可放入；点击盘面上已放入的拼块可将其收回。严丝合缝铺满所有空格即通关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '今日留空模式',
          body: '「今日留空」根据当天日期锁定一格日期块（每天同一道题），你需要用全部拼块绕开日期格铺满其余区域。',
        ),
      ],
      algorithmSubtitle: '精确连通区域切分保证 100% 可拼合',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '100% 有解保证',
          body: '引擎直接将目标盘面（扣除留空格）随机切分为若干 3–5 格连通多连块并合并碎格，再对每块随机旋转翻转后放入托盘，确保必定存在精确密铺解。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var totalWins = 0;
    for (final p in PolyominoConfig.presets) {
      totalWins += StorageService.instance.getRecord(p.recordKey).wins;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('拼块密铺'),
        actions: [
          IconButton(
            tooltip: '玩法说明',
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
              const PolyominoEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '拼块密铺',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '旋转翻转多连块，严丝合缝铺满给定框',
                      style:
                          TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLowest,
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '通关 $totalWins',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: cs.primary,
                  ),
                ),
              ),
            ],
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
                for (var i = 0; i < PolyominoConfig.presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  _PolyPresetRow(
                    config: PolyominoConfig.presets[i],
                    record: StorageService.instance
                        .getRecord(PolyominoConfig.presets[i].recordKey),
                    onTap: () => _openPlay(PolyominoConfig.presets[i]),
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

class _PolyPresetRow extends StatelessWidget {
  const _PolyPresetRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final PolyominoConfig config;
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
            const Spacer(),
            if (record.bestSeconds != null)
              Text(
                formatDuration(record.bestSeconds!),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: cs.primary,
                ),
              )
            else
              Text(
                '未通关',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded,
                size: 16, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class PolyominoScreen extends StatefulWidget {
  const PolyominoScreen({super.key, required this.config});

  final PolyominoConfig config;

  @override
  State<PolyominoScreen> createState() => _PolyominoScreenState();
}

class _PolyominoScreenState extends State<PolyominoScreen> {
  static const _palette = [
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF16A34A),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFF0D9488),
    Color(0xFFDB2777),
    Color(0xFFEA580C),
    Color(0xFF4F46E5),
    Color(0xFF65A30D),
  ];

  late PolyominoGameState _game;
  Timer? _clock;
  int _elapsed = 0;
  bool _winRecorded = false;

  @override
  void initState() {
    super.initState();
    _startNew();
  }

  void _startNew() {
    _clock?.cancel();
    _elapsed = 0;
    _winRecorded = false;
    _game = generatePolyominoPuzzle(widget.config);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_game.isWon) setState(() => _elapsed++);
    });
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _onBoardTap(int r, int c) async {
    if (_game.isWon) return;
    final val = _game.board[r * _game.cols + c];
    if (val == -2) return; // Blocked date cell

    // Tapping an already-placed piece picks it back up and selects it
    if (val >= 0) {
      _game.removePiece(val);
      _game.selectedPieceId = val;
      HapticService.selection();
      setState(() {});
      return;
    }

    if (_game.placeSelectedAt(r, c)) {
      HapticService.light();
      setState(() {});
      if (_game.isWon && !_winRecorded) {
        _winRecorded = true;
        _clock?.cancel();
        HapticService.medium();
        final outcome = await StorageService.instance.recordWin(
          widget.config.recordKey,
          _elapsed,
        );
        final tier = widget.config.rows >= 6 ? 3 : widget.config.rows >= 5 ? 2 : 1;
        final earned = CurrencyService.rewardForPuzzle(
          tier: tier,
          isNewBest: outcome.isNewBest,
        );
        await CurrencyService.instance.award(earned);
        if (!mounted) return;
        await showVictoryDialog(
          context,
          gameTitle: '拼块密铺',
          difficultyLabel: widget.config.displayBadge,
          elapsedSeconds: _elapsed,
          outcome: outcome,
          coinsEarned: earned,
          onNewGame: _startNew,
        );
      }
    } else {
      HapticService.heavy();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final sel = _game.selectedPiece;

    return PopScope(
      canPop: !_game.hasAnyPlaced || _game.isWon,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showExitConfirmDialog(context);
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 60,
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '拼块密铺',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.config.displayBadge,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '清空棋盘',
              onPressed: _game.hasAnyPlaced
                  ? () {
                      HapticService.light();
                      setState(() => _game.clearBoard());
                    }
                  : null,
              icon: const Icon(Icons.layers_clear_outlined, size: 20),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border.symmetric(
                  horizontal: BorderSide(color: cs.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    '用时 ${formatDuration(_elapsed)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurface,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '已放 ${_game.placedCount}/${_game.pieces.length} 块',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                ],
              ),
            ),

            // Board
            Expanded(
              child: Container(
                color: bc.boardBackground,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(18),
                child: AspectRatio(
                  aspectRatio: _game.cols / _game.rows,
                  child: Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLowest,
                      border: Border.all(color: cs.onSurface, width: 1.6),
                    ),
                    child: Column(
                      children: [
                        for (var r = 0; r < _game.rows; r++)
                          Expanded(
                            child: Row(
                              children: [
                                for (var c = 0; c < _game.cols; c++)
                                  Expanded(child: _buildBoardCell(context, r, c)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Piece tray + Rotate/Flip controls
            Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _game.pieces.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            final p = _game.pieces[i];
                            final placed = _game.placedIds.contains(p.id);
                            final selected = _game.selectedPieceId == p.id;
                            final col = _palette[p.id % _palette.length];
                            return GestureDetector(
                              onTap: () {
                                HapticService.selection();
                                setState(() {
                                  if (placed) _game.removePiece(p.id);
                                  _game.selectedPieceId = p.id;
                                });
                              },
                              child: Container(
                                width: 78,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? col.withValues(alpha: 0.14)
                                      : cs.surfaceContainerLow,
                                  border: Border.all(
                                    color: selected ? col : cs.outlineVariant,
                                    width: selected ? 1.8 : 1.0,
                                  ),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Opacity(
                                  opacity: placed ? 0.3 : 1.0,
                                  child: Center(
                                    child: CustomPaint(
                                      size: const Size(56, 56),
                                      painter: _PiecePreviewPainter(
                                        piece: p,
                                        color: col,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: cs.outlineVariant),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              onPressed: sel != null
                                  ? () {
                                      HapticService.selection();
                                      setState(() => sel.rotateCW());
                                    }
                                  : null,
                              icon: const Icon(Icons.rotate_right_rounded,
                                  size: 18),
                              label: const Text(
                                '旋转 90°',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: cs.outlineVariant),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              onPressed: sel != null
                                  ? () {
                                      HapticService.selection();
                                      setState(() => sel.flipH());
                                    }
                                  : null,
                              icon: const Icon(Icons.flip_rounded, size: 18),
                              label: const Text(
                                '镜像翻转',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBoardCell(BuildContext context, int r, int c) {
    final cs = Theme.of(context).colorScheme;
    final val = _game.board[r * _game.cols + c];
    final isBlocked = val == -2;
    final color = val >= 0
        ? _palette[val % _palette.length]
        : (isBlocked ? cs.surfaceContainerHigh : cs.surfaceContainerLowest);

    return GestureDetector(
      onTap: () => _onBoardTap(r, c),
      child: Container(
        decoration: BoxDecoration(
          color: val >= 0 ? color.withValues(alpha: 0.85) : color,
          border: Border.all(
            color: val >= 0
                ? Colors.white.withValues(alpha: 0.35)
                : cs.outlineVariant,
            width: 0.8,
          ),
        ),
        alignment: Alignment.center,
        child: isBlocked
            ? Text(
                _game.blockedLabel ?? '空',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: cs.primary,
                ),
              )
            : null,
      ),
    );
  }
}

class _PiecePreviewPainter extends CustomPainter {
  _PiecePreviewPainter({required this.piece, required this.color});

  final PolyominoPiece piece;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final maxDim = piece.width > piece.height ? piece.width : piece.height;
    final cell = (size.width / (maxDim < 3 ? 3 : maxDim)).clamp(8.0, 18.0);
    final totalW = piece.width * cell;
    final totalH = piece.height * cell;
    final ox = (size.width - totalW) / 2;
    final oy = (size.height - totalH) / 2;

    final fillP = Paint()..color = color;
    final strokeP = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final (r, c) in piece.cells) {
      final rect = Rect.fromLTWH(ox + c * cell, oy + r * cell, cell, cell);
      canvas.drawRect(rect.deflate(0.6), fillP);
      canvas.drawRect(rect.deflate(0.6), strokeP);
    }
  }

  @override
  bool shouldRepaint(covariant _PiecePreviewPainter oldDelegate) => true;
}
