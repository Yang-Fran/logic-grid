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

  // Live drag-and-drop preview state
  final GlobalKey _boardKey = GlobalKey();
  int? _draggingPieceId;
  int? _previewAnchorR;
  int? _previewAnchorC;
  bool _previewValid = false;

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

  Future<void> _checkWin() async {
    if (!_game.isWon || _winRecorded) return;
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

  void _clearDragPreview() {
    if (_draggingPieceId != null || _previewAnchorR != null) {
      setState(() {
        _draggingPieceId = null;
        _previewAnchorR = null;
        _previewAnchorC = null;
        _previewValid = false;
      });
    }
  }

  void _updateDragPreview(int pieceId, Offset globalPos) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(globalPos);
    final cellW = box.size.width / _game.cols;
    final cellH = box.size.height / _game.rows;
    final piece = _game.pieces.firstWhere((p) => p.id == pieceId);

    // Lift preview slightly above thumb so the player always sees the landing cells!
    final liftedY = local.dy - cellH * 1.05;
    final centerC = local.dx / cellW;
    final centerR = liftedY / cellH;
    final anchorC = (centerC - piece.width / 2).round();
    final anchorR = (centerR - piece.height / 2).round();

    final overBoard = local.dx >= -cellW &&
        local.dx <= box.size.width + cellW &&
        liftedY >= -cellH &&
        liftedY <= box.size.height + cellH;

    if (!overBoard) {
      if (_previewAnchorR != null) {
        setState(() {
          _previewAnchorR = null;
          _previewAnchorC = null;
          _previewValid = false;
        });
      }
      return;
    }

    if (_draggingPieceId != pieceId ||
        _previewAnchorR != anchorR ||
        _previewAnchorC != anchorC) {
      setState(() {
        _draggingPieceId = pieceId;
        _previewAnchorR = anchorR;
        _previewAnchorC = anchorC;
        _previewValid = _game.canPlace(piece, anchorR, anchorC);
      });
    }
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
      await _checkWin();
    } else {
      HapticService.heavy();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);

    // Precompute preview cell set for O(1) lookup while dragging
    final previewCells = <(int, int)>{};
    if (_draggingPieceId != null &&
        _previewAnchorR != null &&
        _previewAnchorC != null) {
      final dp = _game.pieces.firstWhere((p) => p.id == _draggingPieceId);
      for (final (dr, dc) in dp.cells) {
        previewCells.add((_previewAnchorR! + dr, _previewAnchorC! + dc));
      }
    }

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

            // Board with DragTarget + live snapped ghost preview
            Expanded(
              child: Container(
                color: bc.boardBackground,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: _game.cols / _game.rows,
                  child: DragTarget<int>(
                    onWillAcceptWithDetails: (_) => true,
                    onMove: (details) =>
                        _updateDragPreview(details.data, details.offset),
                    onLeave: (_) => _clearDragPreview(),
                    onAcceptWithDetails: (details) async {
                      _updateDragPreview(details.data, details.offset);
                      final piece = _game.pieces
                          .firstWhere((p) => p.id == details.data);
                      final ar = _previewAnchorR;
                      final ac = _previewAnchorC;
                      final placed = ar != null &&
                          ac != null &&
                          _game.placePieceAtExactAnchor(piece, ar, ac);
                      _clearDragPreview();
                      if (placed) {
                        HapticService.light();
                        setState(() {});
                        await _checkWin();
                      } else {
                        HapticService.heavy();
                      }
                    },
                    builder: (context, _, _) => Container(
                      key: _boardKey,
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
                                    Expanded(
                                      child: _buildBoardCell(
                                        context,
                                        r,
                                        c,
                                        previewCells.contains((r, c)),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 2-row non-scrolling Piece Tray:
            // Drag to board | Single tap = rotate 90° | Double tap = mirror flip
            Container(
              decoration: BoxDecoration(
                color: cs.surfaceContainerLowest,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '拖动放入棋盘 · 单击旋转 90° · 双击镜像翻转',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final p in _game.pieces)
                            _buildTrayPiece(context, p),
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

  Widget _buildTrayPiece(BuildContext context, PolyominoPiece p) {
    final cs = Theme.of(context).colorScheme;
    final placed = _game.placedIds.contains(p.id);
    final selected = _game.selectedPieceId == p.id;
    final col = _palette[p.id % _palette.length];

    final card = Container(
      width: 68,
      height: 68,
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
        opacity: placed ? 0.25 : 1.0,
        child: Center(
          child: CustomPaint(
            size: const Size(52, 52),
            painter: _PiecePreviewPainter(piece: p, color: col),
          ),
        ),
      ),
    );

    return GestureDetector(
      onTap: () {
        HapticService.selection();
        setState(() {
          if (placed) _game.removePiece(p.id);
          _game.selectedPieceId = p.id;
          p.rotateCW();
        });
      },
      onDoubleTap: () {
        HapticService.medium();
        setState(() {
          if (placed) _game.removePiece(p.id);
          _game.selectedPieceId = p.id;
          p.flipH();
        });
      },
      child: Draggable<int>(
        data: p.id,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () {
          HapticService.selection();
          setState(() {
            if (placed) _game.removePiece(p.id);
            _game.selectedPieceId = p.id;
            _draggingPieceId = p.id;
          });
        },
        onDragEnd: (_) => _clearDragPreview(),
        onDraggableCanceled: (_, _) => _clearDragPreview(),
        feedback: Transform.translate(
          offset: const Offset(-44, -88),
          child: Material(
            color: Colors.transparent,
            child: Opacity(
              opacity: 0.85,
              child: CustomPaint(
                size: const Size(88, 88),
                painter: _PiecePreviewPainter(piece: p, color: col),
              ),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.2, child: card),
        child: card,
      ),
    );
  }

  Widget _buildBoardCell(
    BuildContext context,
    int r,
    int c,
    bool isPreviewCell,
  ) {
    final cs = Theme.of(context).colorScheme;
    final val = _game.board[r * _game.cols + c];
    final isBlocked = val == -2;

    Color bg;
    if (isPreviewCell) {
      final dragCol = _draggingPieceId != null
          ? _palette[_draggingPieceId! % _palette.length]
          : cs.primary;
      bg = _previewValid
          ? dragCol.withValues(alpha: 0.45)
          : cs.error.withValues(alpha: 0.35);
    } else if (val >= 0) {
      bg = _palette[val % _palette.length].withValues(alpha: 0.85);
    } else if (isBlocked) {
      bg = cs.surfaceContainerHigh;
    } else {
      bg = cs.surfaceContainerLowest;
    }

    return GestureDetector(
      onTap: () => _onBoardTap(r, c),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(
            color: isPreviewCell
                ? (_previewValid ? cs.primary : cs.error)
                : (val >= 0
                    ? Colors.white.withValues(alpha: 0.35)
                    : cs.outlineVariant),
            width: isPreviewCell ? 1.5 : 0.8,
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
