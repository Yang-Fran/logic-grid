import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/currency_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/game_modals.dart';
import '../../widgets/zoomable_board.dart';
import 'minesweeper_engine.dart';

class MinesweeperScreen extends StatefulWidget {
  const MinesweeperScreen({
    super.key,
    this.initialConfig,
    this.resumeSaved = false,
  });

  final MinesweeperConfig? initialConfig;
  final bool resumeSaved;

  @override
  State<MinesweeperScreen> createState() => _MinesweeperScreenState();
}

class _MinesweeperScreenState extends State<MinesweeperScreen> {
  static const String _saveKey = 'minesweeper';
  static const double _cellSize = 36.0;
  static const Duration _longPressDuration = Duration(milliseconds: 230);

  late MinesweeperConfig _config;
  late MinesweeperBoard _board;
  late MinesweeperInputMode _inputMode;
  final ZoomableBoardController _viewportController =
      ZoomableBoardController(padding: 6.0);

  Timer? _clockTimer;
  int _elapsedSeconds = 0;

  Timer? _longPressTimer;
  (int, int)? _pressedCell;
  bool _longPressFired = false;

  @override
  void initState() {
    super.initState();
    final savedMode = StorageService.instance.loadMinesInputMode();
    _inputMode = savedMode == MinesweeperInputMode.tapFlag.name
        ? MinesweeperInputMode.tapFlag
        : MinesweeperInputMode.tapReveal;

    if (widget.resumeSaved && _tryRestoreSave()) {
      if (_board.status == MinesweeperStatus.playing) {
        _startClock();
      }
    } else {
      _config = widget.initialConfig ?? MinesweeperConfig.beginner;
      _board = MinesweeperBoard.empty(_config);
      if (_config.variant == MinesweeperVariant.brainburner) {
        _generateBrainburnerStart();
      }
    }
  }

  bool _tryRestoreSave() {
    final data = StorageService.instance.loadSave(_saveKey);
    if (data == null) return false;
    try {
      _config = MinesweeperConfig.fromJson(
        data['config'] as Map<String, dynamic>,
      );
      _board = MinesweeperBoard.fromJson(
        data['board'] as Map<String, dynamic>,
      );
      _elapsedSeconds = (data['elapsedSeconds'] as int?) ?? 0;
      return _board.status == MinesweeperStatus.playing;
    } catch (_) {
      return false;
    }
  }

  void _persistBoard() {
    if (_board.status == MinesweeperStatus.playing) {
      StorageService.instance.writeSave(_saveKey, {
        'config': _config.toJson(),
        'board': _board.toJson(),
        'elapsedSeconds': _elapsedSeconds,
      });
    } else if (_board.status == MinesweeperStatus.won ||
        _board.status == MinesweeperStatus.lost) {
      StorageService.instance.clearSave(_saveKey);
    }
  }

  @override
  void dispose() {
    _persistBoard();
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    _viewportController.dispose();
    super.dispose();
  }

  void _startNewGame([MinesweeperConfig? config]) {
    _clockTimer?.cancel();
    _longPressTimer?.cancel();
    StorageService.instance.clearSave(_saveKey);
    setState(() {
      if (config != null) _config = config;
      _board = MinesweeperBoard.empty(_config);
      _elapsedSeconds = 0;
      _pressedCell = null;
      _longPressFired = false;
    });
    if (_config.variant == MinesweeperVariant.brainburner) {
      _generateBrainburnerStart();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _viewportController.fitToViewport();
      });
    }
  }

  Future<void> _generateBrainburnerStart() async {
    final targetConfig = _config;
    setState(() => _board.status = MinesweeperStatus.generating);

    final generated = await generateBrainburnerBoardAsync(config: targetConfig);
    if (!mounted || _config != targetConfig) return;
    setState(() => _board = generated);
    _startClock();
    _persistBoard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewportController.fitToViewport();
    });
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_board.status == MinesweeperStatus.playing) {
        setState(() => _elapsedSeconds++);
      } else {
        _clockTimer?.cancel();
      }
    });
  }

  (int, int)? _cellAt(Offset contentPoint) {
    final c = (contentPoint.dx / _cellSize).floor();
    final r = (contentPoint.dy / _cellSize).floor();
    if (!_board.inBounds(r, c)) return null;
    return (r, c);
  }

  void _onPointerDown(Offset contentPoint, Offset _) {
    if (_board.status == MinesweeperStatus.won ||
        _board.status == MinesweeperStatus.lost ||
        _board.status == MinesweeperStatus.generating) {
      return;
    }

    final cell = _cellAt(contentPoint);
    if (cell == null) return;

    _longPressTimer?.cancel();
    _longPressFired = false;
    setState(() => _pressedCell = cell);

    if (_board.status == MinesweeperStatus.playing) {
      _longPressTimer = Timer(_longPressDuration, () {
        if (!mounted || _pressedCell != cell) return;
        _longPressFired = true;
        _executeLongPress(cell.$1, cell.$2);
      });
    }
  }

  void _onPointerMove(Offset contentPoint, Offset _) {
    if (_pressedCell == null) return;
    if (_cellAt(contentPoint) != _pressedCell) {
      _cancelSinglePointer();
    }
  }

  void _onPointerUp(Offset contentPoint, Offset _) {
    _longPressTimer?.cancel();
    final cell = _pressedCell;
    final alreadyFired = _longPressFired;
    setState(() {
      _pressedCell = null;
      _longPressFired = false;
    });
    if (cell == null || alreadyFired) return;
    if (_cellAt(contentPoint) != cell) return;
    _executeTap(cell.$1, cell.$2);
  }

  void _cancelSinglePointer() {
    _longPressTimer?.cancel();
    if (_pressedCell != null || _longPressFired) {
      setState(() {
        _pressedCell = null;
        _longPressFired = false;
      });
    }
  }

  Future<void> _executeTap(int r, int c) async {
    if (_board.status == MinesweeperStatus.ready) {
      await _generateAndStart(r, c);
      return;
    }
    if (_board.status != MinesweeperStatus.playing) return;

    final idx = _board.indexOf(r, c);
    if (_board.revealed[idx]) {
      final changed = _board.chord(r, c);
      if (changed) {
        _handleOutcome();
        setState(() {});
      }
      return;
    }

    if (_inputMode == MinesweeperInputMode.tapReveal) {
      final changed = _board.reveal(r, c);
      if (changed) {
        _handleOutcome();
        setState(() {});
      }
    } else {
      final changed = _board.toggleFlag(r, c);
      if (changed) {
        HapticFeedback.selectionClick();
        _persistBoard();
        setState(() {});
      }
    }
  }

  void _executeLongPress(int r, int c) {
    if (_board.status != MinesweeperStatus.playing) return;
    final idx = _board.indexOf(r, c);
    if (_board.revealed[idx]) {
      final changed = _board.chord(r, c);
      if (changed) {
        _handleOutcome();
        setState(() => _pressedCell = null);
      }
      return;
    }

    if (_inputMode == MinesweeperInputMode.tapReveal) {
      final changed = _board.toggleFlag(r, c);
      if (changed) {
        HapticFeedback.mediumImpact();
        _persistBoard();
        setState(() => _pressedCell = null);
      }
    } else {
      final changed = _board.reveal(r, c);
      if (changed) {
        _handleOutcome();
        setState(() => _pressedCell = null);
      }
    }
  }

  Future<void> _generateAndStart(int safeR, int safeC) async {
    final targetConfig = _config;
    setState(() => _board.status = MinesweeperStatus.generating);
    HapticFeedback.lightImpact();

    final generated = await generateNoGuessBoardAsync(
      config: targetConfig,
      safeR: safeR,
      safeC: safeC,
    );

    if (!mounted || _config != targetConfig) return;
    setState(() {
      _board = generated;
    });
    if (_board.status == MinesweeperStatus.playing) {
      _startClock();
      _persistBoard();
    } else {
      _handleOutcome();
    }
  }

  Future<void> _handleOutcome() async {
    _persistBoard();
    if (_board.status == MinesweeperStatus.lost) {
      HapticFeedback.heavyImpact();
      _clockTimer?.cancel();
      await StorageService.instance.recordLoss(_config.recordKey);
    } else if (_board.status == MinesweeperStatus.won) {
      HapticFeedback.mediumImpact();
      _clockTimer?.cancel();
      final threeBv = _board.compute3BV();
      final threeBvPerSec = threeBv / math.max(1, _elapsedSeconds);
      final outcome = await StorageService.instance.recordWin(
        _config.recordKey,
        _elapsedSeconds,
        threeBvPerSec: threeBvPerSec,
        minesCleared: _board.mineCount,
      );
      final tier = _config.variant == MinesweeperVariant.brainburner
          ? (_board.mineCount >= 50 ? 4 : 3)
          : (_board.mineCount >= 80
              ? 4
              : _board.mineCount >= 35
                  ? 3
                  : _board.mineCount >= 18
                      ? 2
                      : 1);
      final earned = CurrencyService.rewardForPuzzle(
        tier: tier,
        isNewBest: outcome.isNewBest,
      );
      await CurrencyService.instance.award(earned);
      if (!mounted) return;
      setState(() {});
      await showVictoryDialog(
        context,
        gameTitle: _config.variant == MinesweeperVariant.brainburner
            ? '烧脑扫雷'
            : '无猜扫雷',
        difficultyLabel: '${_config.label} ${_config.compactSize}',
        elapsedSeconds: _elapsedSeconds,
        outcome: outcome,
        extraMetricLabel: '3BV/s',
        extraMetricValue: threeBvPerSec.toStringAsFixed(2),
        coinsEarned: earned,
        onNewGame: _startNewGame,
      );
    } else {
      HapticFeedback.lightImpact();
    }
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: '01 · MINESWEEPER',
      title: '无猜扫雷',
      subtitle: '基本玩法、手势操作与高阶推理思路',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '翻开所有非雷格即通关。每个数字代表周围 8 格内的地雷数量；本版本保证 100% 纯逻辑无猜，绝不出现 50/50 赌运气局面。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '双模式反转 + 快捷开格',
          body: '底部大按钮可一键反转「点按开格/长按标旗」与「点按标旗/长按开格」，且 App 会永久记住你的习惯。点击已翻开且周围旗数已满足的数字格，会自动快捷翻开周围剩余安全格。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '进阶推理思路（烧脑模式必备）',
          body: '遇到单格推不动时，把相邻两个数字的未知格做差：例如经典 1-2-1 定式（两头必雷）、1-2-2-1 定式（中间两格必雷），以及利用顶部剩余雷数在终局做全局计数排除。',
        ),
      ],
      algorithmSubtitle: '4 层确定性逻辑求解器 + 烧脑高密筛选机制',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '首击 3×3 安全区',
          body: '棋盘在你点击第一格后才在后台 Isolate 线程生成，并强制保证点击点及其周围 3×3 范围内无雷，确保开局必定展开有效推理边界。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '单格传播 + 双格差集不等式',
          body: '求解器先做单格确定性展开；停滞后对相邻边界数字 A、B 利用 mines(B\\A) − mines(A\\B) = remB − remA。若差值等于 |B\\A|，则 B\\A 全为雷且 A\\B 全安全。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '全局雷数 + 连通分量精确 DFS',
          body: '对仍耦合的边界按连通分量拆解，做带剪枝的精确回溯——只在所有合法解中 100% 恒为雷或恒安全的格子才会推进。',
        ),
        GuideSection(
          indexLabel: '04',
          title: '烧脑高密（预开稀疏线索 + 极小锚点剪枝）',
          body: '烧脑模式将雷密度拉高至 ~35%（常规首击无解）。生成时先在后台反复增补安全锚点直到 4 层求解器 100% 通关，再做极小锚点剪枝——逐个尝试撤回多余线索，只保留最精简的稀疏开局数字，既保证零猜测，又把推理强度拉满。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final record = StorageService.instance.getRecord(_config.recordKey);
    final contentSize = Size(
      _board.cols * _cellSize,
      _board.rows * _cellSize,
    );
    final minScale = _board.cols >= 16 ? 28.0 / _cellSize : 0.0;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Flexible(
              child: Text(
                _config.variant == MinesweeperVariant.brainburner
                    ? '烧脑扫雷'
                    : '无猜扫雷',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${_config.label} ${_config.compactSize}',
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
            tooltip: '适配全盘',
            onPressed: () {
              HapticFeedback.selectionClick();
              _viewportController.fitToViewport(forceWholeBoard: true);
            },
            icon: const Icon(Icons.fit_screen_rounded, size: 20),
          ),
          IconButton(
            tooltip: '新局',
            onPressed: () {
              HapticFeedback.lightImpact();
              _startNewGame();
            },
            icon: const Icon(Icons.refresh_rounded, size: 21),
          ),
        ],
      ),
      body: Column(
        children: [
          // Swiss hairline HUD strip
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
                _HudItem(
                  label: 'MINES',
                  value: '${_board.remainingMines}',
                  accentColor: bc.flagColor,
                ),
                _HudDivider(color: cs.outlineVariant),
                _HudItem(
                  label: 'TIME',
                  value: formatDuration(_elapsedSeconds),
                ),
                _HudDivider(color: cs.outlineVariant),
                _HudItem(
                  label: 'BEST',
                  value: record.bestSeconds != null
                      ? formatDuration(record.bestSeconds!)
                      : '--:--',
                ),
                const Spacer(),
                _StatusTag(status: _board.status),
              ],
            ),
          ),

          // Edge-to-edge Swiss board viewport
          Expanded(
            child: Container(
              color: bc.boardBackground,
              child: Stack(
                children: [
                  ZoomableBoard(
                    controller: _viewportController,
                    contentSize: contentSize,
                    minInitialScale: minScale,
                    allowSingleFingerPanWhenZoomed: true,
                    onSinglePointerDown: _onPointerDown,
                    onSinglePointerMove: _onPointerMove,
                    onSinglePointerUp: _onPointerUp,
                    onSinglePointerCancel: _cancelSinglePointer,
                    child: CustomPaint(
                      size: contentSize,
                      painter: _MinesweeperPainter(
                        board: _board,
                        cellSize: _cellSize,
                        boardColors: bc,
                        brightness: Theme.of(context).brightness,
                        pressedCell: _pressedCell,
                      ),
                    ),
                  ),
                  if (_board.status == MinesweeperStatus.generating)
                    Container(
                      color: cs.surface.withValues(alpha: 0.7),
                      alignment: Alignment.center,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: cs.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _config.variant == MinesweeperVariant.brainburner
                                  ? '正在筛选烧脑高密无猜盘面…'
                                  : '正在逻辑校验无猜盘面…',
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Crisp Swiss bottom dock: Mode Invert button (persisted!)
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border(
                top: BorderSide(color: cs.outlineVariant, width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: _ModeInvertBar(
                  mode: _inputMode,
                  onToggle: () {
                    HapticFeedback.selectionClick();
                    final next = _inputMode == MinesweeperInputMode.tapReveal
                        ? MinesweeperInputMode.tapFlag
                        : MinesweeperInputMode.tapReveal;
                    setState(() => _inputMode = next);
                    StorageService.instance.saveMinesInputMode(next.name);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeInvertBar extends StatelessWidget {
  const _ModeInvertBar({
    required this.mode,
    required this.onToggle,
  });

  final MinesweeperInputMode mode;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bc = BoardColors.of(context);
    final isTapReveal = mode == MinesweeperInputMode.tapReveal;

    return Material(
      color: isTapReveal
          ? cs.surfaceContainerLow
          : bc.flagColor.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(
          color: isTapReveal ? cs.outlineVariant : bc.flagColor,
          width: isTapReveal ? 1 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isTapReveal ? cs.primary : bc.flagColor,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Icon(
                  isTapReveal ? Icons.touch_app_rounded : Icons.flag_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isTapReveal ? '点按开格 · 长按标旗' : '点按标旗 · 长按开格',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '点击反转模式（自动记忆） · 点数字快捷开格',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'INVERT',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: isTapReveal ? cs.onSurfaceVariant : bc.flagColor,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.swap_horiz_rounded,
                size: 18,
                color: isTapReveal ? cs.onSurfaceVariant : bc.flagColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudItem extends StatelessWidget {
  const _HudItem({
    required this.label,
    required this.value,
    this.accentColor,
  });

  final String label;
  final String value;
  final Color? accentColor;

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
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: accentColor ?? cs.onSurface,
          ),
        ),
      ],
    );
  }
}

class _HudDivider extends StatelessWidget {
  const _HudDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: color,
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status});

  final MinesweeperStatus status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (String text, Color bg, Color fg) = switch (status) {
      MinesweeperStatus.ready => ('READY', cs.surfaceContainer, cs.onSurfaceVariant),
      MinesweeperStatus.generating => ('SOLVING', cs.surfaceContainer, cs.primary),
      MinesweeperStatus.playing => ('ACTIVE', cs.surfaceContainer, cs.onSurfaceVariant),
      MinesweeperStatus.won => ('CLEAR', cs.primary, cs.onPrimary),
      MinesweeperStatus.lost => ('MINE', cs.error, cs.onError),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: fg,
        ),
      ),
    );
  }
}

class _MinesweeperPainter extends CustomPainter {
  _MinesweeperPainter({
    required this.board,
    required this.cellSize,
    required this.boardColors,
    required this.brightness,
    required this.pressedCell,
  });

  final MinesweeperBoard board;
  final double cellSize;
  final BoardColors boardColors;
  final Brightness brightness;
  final (int, int)? pressedCell;

  static const _lightNumberColors = <Color>[
    Colors.transparent,
    Color(0xFF1D4ED8),
    Color(0xFF15803D),
    Color(0xFFDC2626),
    Color(0xFF4338CA),
    Color(0xFF991B1B),
    Color(0xFF0F766E),
    Color(0xFF141619),
    Color(0xFF6B7280),
  ];

  static const _darkNumberColors = <Color>[
    Colors.transparent,
    Color(0xFF60A5FA),
    Color(0xFF4ADE80),
    Color(0xFFF87171),
    Color(0xFFA5B4FC),
    Color(0xFFFCA5A5),
    Color(0xFF2DD4BF),
    Color(0xFFE5E7EB),
    Color(0xFF9CA3AF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final numColors =
        brightness == Brightness.dark ? _darkNumberColors : _lightNumberColors;

    final hiddenPaint = Paint()..color = boardColors.cellHidden;
    final pressedPaint = Paint()
      ..color = Color.lerp(
        boardColors.cellHidden,
        boardColors.cellRevealed,
        0.55,
      )!;
    final revealedPaint = Paint()..color = boardColors.cellRevealed;
    final dangerPaint = Paint()..color = boardColors.dangerBg;

    final hiddenBorderPaint = Paint()
      ..color = boardColors.cellHiddenBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final revealedBorderPaint = Paint()
      ..color = boardColors.cellRevealedBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;

    final flagPaint = Paint()..color = boardColors.flagColor;
    final polePaint = Paint()
      ..color = boardColors.clueText
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square;
    final minePaint = Paint()..color = boardColors.mineColor;

    const rrectRadius = Radius.circular(2.0);
    const gap = 0.8;

    for (var r = 0; r < board.rows; r++) {
      for (var c = 0; c < board.cols; c++) {
        final idx = board.indexOf(r, c);
        final rect = Rect.fromLTWH(
          c * cellSize + gap,
          r * cellSize + gap,
          cellSize - gap * 2,
          cellSize - gap * 2,
        );
        final rrect = RRect.fromRectAndRadius(rect, rrectRadius);

        if (board.revealed[idx]) {
          final isExploded = board.explodedIndex == idx;
          canvas.drawRRect(rrect, isExploded ? dangerPaint : revealedPaint);
          canvas.drawRRect(rrect, revealedBorderPaint);

          if (board.mines[idx]) {
            _drawMine(canvas, rect, minePaint);
          } else if (board.adjacent[idx] > 0) {
            final n = board.adjacent[idx];
            final tp = TextPainter(
              text: TextSpan(
                text: '$n',
                style: TextStyle(
                  color: numColors[n],
                  fontSize: cellSize * 0.56,
                  fontWeight: FontWeight.w800,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            tp.paint(
              canvas,
              Offset(
                rect.center.dx - tp.width / 2,
                rect.center.dy - tp.height / 2,
              ),
            );
          }
        } else {
          final isPressed = pressedCell == (r, c);
          canvas.drawRRect(rrect, isPressed ? pressedPaint : hiddenPaint);
          canvas.drawRRect(rrect, hiddenBorderPaint);

          if (board.flagged[idx]) {
            _drawFlag(canvas, rect, flagPaint, polePaint);
          }
        }
      }
    }
  }

  void _drawFlag(Canvas canvas, Rect rect, Paint flagPaint, Paint polePaint) {
    final cx = rect.center.dx;
    final top = rect.top + rect.height * 0.2;
    final bottom = rect.bottom - rect.height * 0.2;
    final poleX = cx - rect.width * 0.12;

    canvas.drawLine(Offset(poleX, top), Offset(poleX, bottom), polePaint);

    final path = Path()
      ..moveTo(poleX, top)
      ..lineTo(poleX + rect.width * 0.38, top + rect.height * 0.16)
      ..lineTo(poleX, top + rect.height * 0.32)
      ..close();
    canvas.drawPath(path, flagPaint);
  }

  void _drawMine(Canvas canvas, Rect rect, Paint minePaint) {
    final center = rect.center;
    final radius = rect.width * 0.21;
    canvas.drawCircle(center, radius, minePaint);

    final spikePaint = Paint()
      ..color = minePaint.color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.square;
    final s = rect.width * 0.34;
    canvas.drawLine(
      Offset(center.dx - s, center.dy),
      Offset(center.dx + s, center.dy),
      spikePaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - s),
      Offset(center.dx, center.dy + s),
      spikePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MinesweeperPainter oldDelegate) => true;
}
