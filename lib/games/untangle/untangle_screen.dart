import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/checkpoint_bookmarks.dart';
import '../../services/currency_service.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import 'untangle_guide.dart';
import 'untangle_engine.dart';

class UntangleScreen extends StatefulWidget {
  const UntangleScreen({
    super.key,
    this.initialConfig,
    this.resumeSaved = false,
  });

  final UntangleConfig? initialConfig;
  final bool resumeSaved;

  @override
  State<UntangleScreen> createState() => _UntangleScreenState();
}

class _UntangleScreenState extends State<UntangleScreen> {
  static const String _saveKey = 'untangle';

  late UntangleConfig _config;
  late UntangleGameState _game;
  Timer? _clockTimer;
  int _elapsedSeconds = 0;
  bool _winRecorded = false;

  /// DFS 试探书签。撤销/重做永远免费，书签同样免费。
  final CheckpointBookmarks _bookmarks = CheckpointBookmarks();

  @override
  void initState() {
    super.initState();
    if (widget.resumeSaved && _tryRestoreSave()) {
      if (!_game.isWon) _startClock();
    } else {
      _config = widget.initialConfig ?? UntangleConfig.n10;
      _startNewPuzzle(_config);
    }
  }

  bool _tryRestoreSave() {
    final data = StorageService.instance.loadSave(_saveKey);
    if (data == null) return false;
    try {
      _config = UntangleConfig.fromJson(data['config'] as Map<String, dynamic>);
      _game =
          UntangleGameState.fromJson(data['game'] as Map<String, dynamic>);
      _elapsedSeconds = (data['elapsedSeconds'] as int?) ?? 0;
      return !_game.isWon;
    } catch (_) {
      return false;
    }
  }

  void _persistGame() {
    if (!_game.isWon && !_winRecorded) {
      StorageService.instance.writeSave(_saveKey, {
        'config': _config.toJson(),
        'game': _game.toJson(),
        'elapsedSeconds': _elapsedSeconds,
      });
    } else {
      StorageService.instance.clearSave(_saveKey);
    }
  }

  @override
  void dispose() {
    _persistGame();
    _clockTimer?.cancel();
    super.dispose();
  }

  /// 在当前撤销栈深度切换 DFS 试探书签。
  void _toggleCheckpoint() {
    if (_game.isWon) return;
    HapticService.selection();
    setState(() {
      _bookmarks.toggle(_game.undoDepth);
    });
  }

  /// 回退到最近的、更早的书签深度。
  ///
  /// 通过连续撤销实现，因此回退后的状态仍可用「重做」逐步恢复。
  void _revertToCheckpoint() {
    final target = _bookmarks.nearestBefore(_game.undoDepth);
    if (target == null) return;

    HapticService.medium();
    setState(() {
      while (_game.undoDepth > target && _game.undo()) {
        // 连续撤销到目标深度
      }
      _persistGame();
    });
  }

  void _startNewPuzzle(UntangleConfig config) {
    _clockTimer?.cancel();
    StorageService.instance.clearSave(_saveKey);
    setState(() {
      _config = config;
      _game = generateUntanglePuzzle(config);
      _elapsedSeconds = 0;
      _winRecorded = false;
      _bookmarks.clear();
    });
    _startClock();
    _persistGame();
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_game.isWon) {
        setState(() => _elapsedSeconds++);
      } else {
        _clockTimer?.cancel();
      }
    });
  }

  int? _hitNode(Offset localPos, Size canvasSize) {
    int? bestIdx;
    double bestDistSq = 38.0 * 38.0; // Generous 38dp touch radius
    for (var i = 0; i < _game.nodes.length; i++) {
      final nx = _game.nodes[i].x * canvasSize.width;
      final ny = _game.nodes[i].y * canvasSize.height;
      final dx = localPos.dx - nx;
      final dy = localPos.dy - ny;
      final d2 = dx * dx + dy * dy;
      if (d2 < bestDistSq) {
        bestDistSq = d2;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  Future<void> _onDragEnd() async {
    final wasWon = _game.isWon;
    final depthBefore = _game.undoDepth;
    _game.endDrag();
    // 新拖拽会丢弃重做分支，落在该分支上的书签随之失效。
    if (_game.undoDepth > depthBefore) {
      _bookmarks.pruneAfter(depthBefore);
    }
    _persistGame();
    setState(() {});

    if (!wasWon && _game.isWon) {
      HapticService.medium();
      _clockTimer?.cancel();
      if (_winRecorded) return;
      _winRecorded = true;
      final outcome = await StorageService.instance.recordWin(
        _config.recordKey,
        _elapsedSeconds,
      );
      final n = _config.nodeCount;
      final tier = n >= 22 ? 4 : n >= 15 ? 3 : n >= 10 ? 2 : 1;
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: '解线结',
        difficultyLabel: '${_config.label} ${_config.sizeText}',
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '步数',
        extraMetricValue: '${_game.moves}',
        coinsEarned: earned,
        onNewGame: () => _startNewPuzzle(_config),
      );
    }
  }

  void _openGuideSheet() {
    showUntangleGuideSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(_config.recordKey);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const Flexible(
              child: Text('解线结', overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${_config.label} ${_config.sizeText}',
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
            tooltip: '撤销',
            onPressed: _game.canUndo
                ? () {
                    HapticService.selection();
                    setState(() => _game.undo());
                    _persistGame();
                  }
                : null,
            icon: const Icon(Icons.undo_rounded, size: 21),
          ),
          IconButton(
            tooltip: _bookmarks.count > 0
                ? '试探节点 ${_bookmarks.count}（再点取消）'
                : '标记试探节点',
            onPressed: _game.isWon ? null : _toggleCheckpoint,
            icon: Icon(
              _bookmarks.isMarked(_game.undoDepth)
                  ? Icons.flag_rounded
                  : Icons.outlined_flag_rounded,
              size: 21,
            ),
          ),
          IconButton(
            tooltip: '回退到上一个节点',
            onPressed:
                _bookmarks.canRevert(_game.undoDepth) ? _revertToCheckpoint : null,
            icon: const Icon(Icons.history_rounded, size: 21),
          ),
          IconButton(
            tooltip: '新题',
            onPressed: () {
              HapticService.light();
              _startNewPuzzle(_config);
            },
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
                  label: 'CROSS',
                  value: '${_game.crossingCount}',
                  valueColor:
                      _game.crossingCount == 0 ? cs.primary : bc.flagColor,
                ),
                _HudSep(color: cs.outlineVariant),
                _HudCell(label: 'MOVES', value: '${_game.moves}'),
                _HudSep(color: cs.outlineVariant),
                _HudCell(label: 'TIME', value: formatDuration(_elapsedSeconds)),
                _HudSep(color: cs.outlineVariant),
                _HudCell(
                  label: 'BEST',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
              ],
            ),
          ),

          // Full-bleed interactive planar canvas
          Expanded(
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size =
                      Size(constraints.maxWidth, constraints.maxHeight);
                  return Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      final hit = _hitNode(e.localPosition, size);
                      if (hit != null) {
                        HapticService.selection();
                        setState(() => _game.beginDrag(hit));
                      }
                    },
                    onPointerMove: (e) {
                      if (_game.draggingNode == null) return;
                      final prevCross = _game.crossingCount;
                      _game.updateDrag(
                        e.localPosition.dx / size.width,
                        e.localPosition.dy / size.height,
                      );
                      if (_game.crossingCount == 0 && prevCross > 0) {
                        HapticService.light();
                      }
                      setState(() {});
                    },
                    onPointerUp: (_) {
                      if (_game.draggingNode != null) _onDragEnd();
                    },
                    onPointerCancel: (_) {
                      if (_game.draggingNode != null) _onDragEnd();
                    },
                    child: Container(
                      color: bc.cellRevealed,
                      child: CustomPaint(
                        size: size,
                        painter: _UntanglePainter(
                          game: _game,
                          ink: cs.onSurface,
                          accent: cs.primary,
                          crossedColor: bc.flagColor,
                          muted: cs.outlineVariant,
                          surface: bc.cellRevealed,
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
    );
  }
}

class _UntanglePainter extends CustomPainter {
  _UntanglePainter({
    required this.game,
    required this.ink,
    required this.accent,
    required this.crossedColor,
    required this.muted,
    required this.surface,
  });

  final UntangleGameState game;
  final Color ink;
  final Color accent;
  final Color crossedColor;
  final Color muted;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle Swiss dot-grid background
    final dotPaint = Paint()..color = muted.withValues(alpha: 0.4);
    const step = 32.0;
    for (var x = step / 2; x < size.width; x += step) {
      for (var y = step / 2; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }

    final dragIdx = game.draggingNode;

    // 1. Draw edges (non-incident first, incident on top)
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < game.edges.length; i++) {
        final (a, b) = game.edges[i];
        final isIncident = dragIdx != null && (a == dragIdx || b == dragIdx);
        if ((pass == 0 && isIncident) || (pass == 1 && !isIncident)) continue;

        final p1 = Offset(
          game.nodes[a].x * size.width,
          game.nodes[a].y * size.height,
        );
        final p2 = Offset(
          game.nodes[b].x * size.width,
          game.nodes[b].y * size.height,
        );

        final crossed = game.edgeCrossed[i];
        final color = crossed
            ? crossedColor.withValues(alpha: isIncident ? 0.95 : 0.65)
            : (isIncident ? accent : ink.withValues(alpha: 0.55));

        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = color
            ..strokeWidth = isIncident ? 2.6 : (crossed ? 1.8 : 1.5),
        );
      }
    }

    // 2. Draw nodes
    for (var i = 0; i < game.nodes.length; i++) {
      final center = Offset(
        game.nodes[i].x * size.width,
        game.nodes[i].y * size.height,
      );
      final isDragging = i == dragIdx;

      if (isDragging) {
        canvas.drawCircle(
          center,
          17,
          Paint()..color = accent.withValues(alpha: 0.18),
        );
      }

      canvas.drawCircle(
        center,
        isDragging ? 11 : 9,
        Paint()..color = isDragging ? accent : ink,
      );
      canvas.drawCircle(
        center,
        isDragging ? 4.2 : 3.2,
        Paint()..color = surface,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _UntanglePainter oldDelegate) => true;
}

class _HudCell extends StatelessWidget {
  const _HudCell({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
            color: valueColor ?? cs.onSurface,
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
      margin: const EdgeInsets.symmetric(horizontal: 11),
      color: color,
    );
  }
}
