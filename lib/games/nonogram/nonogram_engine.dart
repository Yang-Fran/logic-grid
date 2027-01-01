import 'dart:isolate';
import 'dart:math';

import '../../services/puzzle_rating.dart';

enum NonogramVariant {
  classic('经典', '纯单线逻辑推演，开局有清晰突破口'),
  endgame('残局', '小盘硬核残局，考验深层推演与假设反证');

  const NonogramVariant(this.label, this.description);

  final String label;
  final String description;
}

enum NonogramHintTier {
  l1Line(1, 'L1 · 单行直推'),
  l2Cross(2, 'L2 · 行列交叉'),
  l3Lookahead(3, 'L3 · 假设反证');

  const NonogramHintTier(this.level, this.label);

  final int level;
  final String label;
}

class NonogramHint {
  const NonogramHint({
    required this.tier,
    required this.isRow,
    required this.lineIndex,
    required this.targetRow,
    required this.targetCol,
    required this.shouldFill,
    required this.explanation,
    this.hasConflict = false,
  });

  const NonogramHint.conflict({
    this.isRow = true,
    this.lineIndex = -1,
    this.explanation = '当前盘面存在涂错或误标×导致无解，请先检查红色冲突行列。',
  })  : tier = NonogramHintTier.l1Line,
        targetRow = -1,
        targetCol = -1,
        shouldFill = false,
        hasConflict = true;

  final NonogramHintTier tier;
  final bool isRow;
  final int lineIndex;
  final int targetRow;
  final int targetCol;
  final bool shouldFill;
  final String explanation;
  final bool hasConflict;
}

class NonogramConfig {
  const NonogramConfig({
    required this.id,
    required this.label,
    required this.rows,
    required this.cols,
    this.variant = NonogramVariant.classic,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final int rows;
  final int cols;
  final NonogramVariant variant;
  final bool isCustom;

  // Classic presets (phone golden sizes, pure single-line logic)
  static const size5 = NonogramConfig(
    id: '5x5',
    label: '热身',
    rows: 5,
    cols: 5,
    variant: NonogramVariant.classic,
  );
  static const size8 = NonogramConfig(
    id: '8x8',
    label: '经典',
    rows: 8,
    cols: 8,
    variant: NonogramVariant.classic,
  );
  static const size10 = NonogramConfig(
    id: '10x10',
    label: '标准',
    rows: 10,
    cols: 10,
    variant: NonogramVariant.classic,
  );
  static const portrait12x8 = NonogramConfig(
    id: '12x8',
    label: '竖屏',
    rows: 12,
    cols: 8,
    variant: NonogramVariant.classic,
  );
  static const portrait12x10 = NonogramConfig(
    id: '12x10',
    label: '竖屏进阶',
    rows: 12,
    cols: 10,
    variant: NonogramVariant.classic,
  );

  // Endgame presets (compact 5x5 / 6x6 / 8x8 boards requiring deep deduction or L3 lookahead)
  static const endgame5x5 = NonogramConfig(
    id: 'endgame_5x5',
    label: '5×5 残局',
    rows: 5,
    cols: 5,
    variant: NonogramVariant.endgame,
  );
  static const endgame6x6 = NonogramConfig(
    id: 'endgame_6x6',
    label: '6×6 残局',
    rows: 6,
    cols: 6,
    variant: NonogramVariant.endgame,
  );
  static const endgame8x8 = NonogramConfig(
    id: 'endgame_8x8',
    label: '8×8 残局',
    rows: 8,
    cols: 8,
    variant: NonogramVariant.endgame,
  );

  static const classicPresets = <NonogramConfig>[
    size8,
    size10,
    portrait12x8,
  ];
  static const endgamePresets = <NonogramConfig>[
    endgame5x5,
    endgame6x6,
    endgame8x8,
  ];

  static List<NonogramConfig> presetsFor(NonogramVariant v) => switch (v) {
        NonogramVariant.classic => classicPresets,
        NonogramVariant.endgame => endgamePresets,
      };

  static const allPresets = <NonogramConfig>[
    ...classicPresets,
    ...endgamePresets,
  ];

  static List<NonogramConfig> get presets => allPresets;

  factory NonogramConfig.custom({
    required int rows,
    required int cols,
    NonogramVariant variant = NonogramVariant.classic,
  }) {
    final r = rows.clamp(5, 15);
    final c = cols.clamp(5, 15);
    final prefix = switch (variant) {
      NonogramVariant.classic => '经典自定义',
      NonogramVariant.endgame => '残局自定义',
    };
    return NonogramConfig(
      id: 'custom_${variant.name}_${r}x$c',
      label: prefix,
      rows: r,
      cols: c,
      variant: variant,
      isCustom: true,
    );
  }

  String get recordKey => 'nonogram_$id';
  String get sizeText => '$rows×$cols';
  String get displayBadge =>
      label.contains(sizeText) ? label : '$label · $sizeText';

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'rows': rows,
        'cols': cols,
        'variant': variant.name,
        'isCustom': isCustom,
      };

  factory NonogramConfig.fromJson(Map<String, dynamic> json) {
    final vName = (json['variant'] as String?) ?? 'classic';
    final variant = NonogramVariant.values.firstWhere(
      (v) => v.name == vName,
      orElse: () => vName == 'deep'
          ? NonogramVariant.endgame
          : NonogramVariant.classic,
    );
    return NonogramConfig(
      id: json['id'] as String,
      label: json['label'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      variant: variant,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NonogramConfig &&
      id == other.id &&
      rows == other.rows &&
      cols == other.cols &&
      variant == other.variant;

  @override
  int get hashCode => Object.hash(id, rows, cols, variant);
}

enum NonogramCell {
  blank,
  filled,
  cross,
}

enum NonogramTool {
  fill,
  cross,
}

enum StrokeAction {
  none,
  fill,
  eraseFill,
  cross,
  eraseCross,
}

enum AxisLock {
  none,
  horizontal,
  vertical,
}

class NonogramDifficultyRating {
  const NonogramDifficultyRating({
    required this.score,
    required this.label,
    required this.maxLogicTier,
    required this.propagationPasses,
    required this.lookaheadSteps,
    required this.maxLookaheadDepth,
    required this.bottleneckIndex,
    required this.clueComplexity,
  });

  /// Standardized puzzle rating on an 800–2400 scale.
  final int score;

  /// Concise Chinese difficulty tier label (入门 / 标准 / 进阶 / 硬核 / 大师 / 宗师).
  final String label;

  /// Highest logical deduction tier required:
  /// 1 = single-line pass, 2 = iterative cross-line, 3 = 1-step contradiction.
  final int maxLogicTier;

  /// Total constraint propagation passes needed to solve the board.
  final int propagationPasses;

  /// Number of L3 1-step contradiction deductions needed (0 for pure L1/L2).
  final int lookaheadSteps;

  /// Maximum propagation rounds inside a successful L3 contradiction trace.
  final int maxLookaheadDepth;

  /// Normalized per-pass information-gain bottleneck in [0.0, 1.0].
  final double bottleneckIndex;

  /// Normalized human clue cognitive complexity in [0.0, 1.0].
  final double clueComplexity;

  static String labelForScore(int score) {
    if (score < 1050) return '入门';
    if (score < 1300) return '标准';
    if (score < 1600) return '进阶';
    if (score < 1900) return '硬核';
    if (score < 2150) return '大师';
    return '宗师';
  }

  Map<String, dynamic> toJson() => {
        'score': score,
        'label': label,
        'maxLogicTier': maxLogicTier,
        'propagationPasses': propagationPasses,
        'lookaheadSteps': lookaheadSteps,
        'maxLookaheadDepth': maxLookaheadDepth,
        'bottleneckIndex': bottleneckIndex,
        'clueComplexity': clueComplexity,
      };

  factory NonogramDifficultyRating.fromJson(Map<String, dynamic> json) {
    final score = ((json['score'] as num?)?.round() ?? 1000).clamp(800, 2400);
    return NonogramDifficultyRating(
      score: score,
      label: (json['label'] as String?) ?? labelForScore(score),
      maxLogicTier: (json['maxLogicTier'] as int?) ?? 1,
      propagationPasses: (json['propagationPasses'] as int?) ?? 1,
      lookaheadSteps: (json['lookaheadSteps'] as int?) ?? 0,
      maxLookaheadDepth: (json['maxLookaheadDepth'] as int?) ?? 0,
      bottleneckIndex: ((json['bottleneckIndex'] as num?)?.toDouble() ?? 0.0)
          .clamp(0.0, 1.0),
      clueComplexity: ((json['clueComplexity'] as num?)?.toDouble() ?? 0.0)
          .clamp(0.0, 1.0),
    );
  }
}

class NonogramPuzzle {
  NonogramPuzzle({
    required this.rows,
    required this.cols,
    required this.rowClues,
    required this.colClues,
    required this.solution,
    this.isLineSolvable = true,
    this.maxLogicTier = 1,
    this.solveRounds = 1,
    NonogramDifficultyRating? rating,
  }) : rating = rating ??
            NonogramDifficultyRating(
              score: _fallbackRatingScore(
                rows: rows,
                cols: cols,
                maxLogicTier: maxLogicTier,
                solveRounds: solveRounds,
              ),
              label: NonogramDifficultyRating.labelForScore(
                _fallbackRatingScore(
                  rows: rows,
                  cols: cols,
                  maxLogicTier: maxLogicTier,
                  solveRounds: solveRounds,
                ),
              ),
              maxLogicTier: maxLogicTier,
              propagationPasses: solveRounds,
              lookaheadSteps: maxLogicTier >= 3 ? 1 : 0,
              maxLookaheadDepth: maxLogicTier >= 3 ? 2 : 0,
              bottleneckIndex: maxLogicTier >= 3
                  ? 0.72
                  : (solveRounds >= 4 ? 0.45 : 0.20),
              clueComplexity: maxLogicTier >= 3 ? 0.55 : 0.25,
            );

  final int rows;
  final int cols;
  final List<List<int>> rowClues;
  final List<List<int>> colClues;
  final List<bool> solution;
  final bool isLineSolvable;
  final int maxLogicTier;
  final int solveRounds;
  final NonogramDifficultyRating rating;

  int get difficultyScore => rating.score;
  String get difficultyLabel => rating.label;

  int get maxRowClueCount {
    var m = 1;
    for (final c in rowClues) {
      if (c.length > m) m = c.length;
    }
    return m;
  }

  int get maxColClueCount {
    var m = 1;
    for (final c in colClues) {
      if (c.length > m) m = c.length;
    }
    return m;
  }

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'rowClues': rowClues,
        'colClues': colClues,
        'solution': [for (final s in solution) s ? 1 : 0],
        'isLineSolvable': isLineSolvable,
        'maxLogicTier': maxLogicTier,
        'solveRounds': solveRounds,
        'rating': rating.toJson(),
      };

  factory NonogramPuzzle.fromJson(Map<String, dynamic> json) {
    final rows = json['rows'] as int;
    final cols = json['cols'] as int;
    final rowClues = [
      for (final row in (json['rowClues'] as List))
        [for (final n in (row as List)) n as int],
    ];
    final colClues = [
      for (final col in (json['colClues'] as List))
        [for (final n in (col as List)) n as int],
    ];
    final solution = [for (final s in (json['solution'] as List)) s == 1];
    final isLineSolvable = (json['isLineSolvable'] as bool?) ?? true;
    final maxLogicTier = (json['maxLogicTier'] as int?) ?? 1;
    final solveRounds = (json['solveRounds'] as int?) ?? 1;

    final rawRating = json['rating'];
    final rating = rawRating is Map<String, dynamic>
        ? NonogramDifficultyRating.fromJson(rawRating)
        : evaluateNonogramDifficulty(
            rows: rows,
            cols: cols,
            rowClues: rowClues,
            colClues: colClues,
            solution: solution,
            allowLookahead: !isLineSolvable || maxLogicTier >= 3,
          );

    return NonogramPuzzle(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
      solution: solution,
      isLineSolvable: isLineSolvable,
      maxLogicTier: maxLogicTier,
      solveRounds: solveRounds,
      rating: rating,
    );
  }
}

int _fallbackRatingScore({
  required int rows,
  required int cols,
  required int maxLogicTier,
  required int solveRounds,
}) {
  final tierBase = switch (maxLogicTier) {
    >= 3 => 1760,
    2 => 1220,
    _ => 920,
  };
  final passBonus = min(220, solveRounds * 38);
  final sizeBonus = min(140, max(0, ((sqrt(rows * cols) - 5.0) * 14.0).round()));
  return (tierBase + passBonus + sizeBonus).clamp(800, 2400);
}

class NonogramGameState {
  NonogramGameState(this.puzzle, {List<NonogramCell>? initialCells})
      : cells = initialCells ??
            List<NonogramCell>.filled(
              puzzle.rows * puzzle.cols,
              NonogramCell.blank,
            ) {
    _checkWin();
  }

  final NonogramPuzzle puzzle;
  List<NonogramCell> cells;
  bool isWon = false;

  final List<List<NonogramCell>> _undoStack = [];
  final List<List<NonogramCell>> _redoStack = [];

  // Active stroke state
  List<NonogramCell>? _strokeSnapshot;
  StrokeAction _activeAction = StrokeAction.none;
  AxisLock _axisLock = AxisLock.none;
  (int, int)? _strokeStart;
  (int, int)? _strokeLast;
  bool _strokeMutated = false;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  /// 当前撤销栈深度，供 DFS 试探书签定位使用。
  int get undoDepth => _undoStack.length;
  bool get isStrokeActive => _strokeStart != null;
  (int, int)? get activeCell => _strokeLast ?? _strokeStart;
  AxisLock get axisLock => _axisLock;

  bool get hasAnyMarks {
    for (final c in cells) {
      if (c != NonogramCell.blank) return true;
    }
    return false;
  }

  int get activeStrokeLength {
    if (_strokeStart == null || _strokeLast == null) return 0;
    return (_strokeLast!.$1 - _strokeStart!.$1).abs() +
        (_strokeLast!.$2 - _strokeStart!.$2).abs() +
        1;
  }

  int indexOf(int r, int c) => r * puzzle.cols + c;
  bool inBounds(int r, int c) =>
      r >= 0 && r < puzzle.rows && c >= 0 && c < puzzle.cols;

  Map<String, dynamic> toJson() => {
        'puzzle': puzzle.toJson(),
        'cells': [for (final c in cells) c.index],
      };

  factory NonogramGameState.fromJson(Map<String, dynamic> json) {
    final puzzle =
        NonogramPuzzle.fromJson(json['puzzle'] as Map<String, dynamic>);
    final rawCells = json['cells'] as List;
    final cells = [
      for (final v in rawCells) NonogramCell.values[v as int],
    ];
    return NonogramGameState(puzzle, initialCells: cells);
  }

  bool beginStroke(int r, int c, NonogramTool tool) {
    if (isWon || !inBounds(r, c)) return false;

    final startState = cells[indexOf(r, c)];
    final StrokeAction action = switch (tool) {
      NonogramTool.fill => startState == NonogramCell.filled
          ? StrokeAction.eraseFill
          : StrokeAction.fill,
      NonogramTool.cross => switch (startState) {
          NonogramCell.blank => StrokeAction.cross,
          NonogramCell.cross => StrokeAction.eraseCross,
          NonogramCell.filled => StrokeAction.none,
        },
    };

    _strokeSnapshot = List<NonogramCell>.from(cells);
    _activeAction = action;
    _axisLock = AxisLock.none;
    _strokeStart = (r, c);
    _strokeLast = (r, c);
    _strokeMutated = false;

    return _applyAction(r, c);
  }

  bool continueStroke(int r, int c) {
    if (_strokeStart == null || _strokeLast == null) return false;
    final clampedR = r.clamp(0, puzzle.rows - 1);
    final clampedC = c.clamp(0, puzzle.cols - 1);

    if (_axisLock == AxisLock.none &&
        (clampedR != _strokeStart!.$1 || clampedC != _strokeStart!.$2)) {
      final dr = (clampedR - _strokeStart!.$1).abs();
      final dc = (clampedC - _strokeStart!.$2).abs();
      _axisLock = dc >= dr ? AxisLock.horizontal : AxisLock.vertical;
    }

    final targetR =
        _axisLock == AxisLock.horizontal ? _strokeStart!.$1 : clampedR;
    final targetC =
        _axisLock == AxisLock.vertical ? _strokeStart!.$2 : clampedC;

    if ((targetR, targetC) == _strokeLast) return false;

    var mutated = false;
    var currR = _strokeLast!.$1;
    var currC = _strokeLast!.$2;

    while (currR != targetR || currC != targetC) {
      if (currR < targetR) {
        currR++;
      } else if (currR > targetR) {
        currR--;
      }
      if (currC < targetC) {
        currC++;
      } else if (currC > targetC) {
        currC--;
      }
      if (_applyAction(currR, currC)) {
        mutated = true;
      }
    }

    _strokeLast = (targetR, targetC);
    return mutated;
  }

  /// Commits the current stroke as a single atomic Undo entry.
  /// Returns the stroke action that was committed (or [StrokeAction.none]).
  StrokeAction endStroke({bool autoCrossCompletedLines = false}) {
    if (_strokeStart == null) return StrokeAction.none;
    final committedAction = _strokeMutated ? _activeAction : StrokeAction.none;
    if (_strokeMutated && _strokeSnapshot != null) {
      if (autoCrossCompletedLines && _activeAction == StrokeAction.fill) {
        applyAutoCrossCompletedLines();
      }
      _undoStack.add(_strokeSnapshot!);
      if (_undoStack.length > 200) _undoStack.removeAt(0);
      _redoStack.clear();
      _checkWin();
    }
    _clearStrokeState();
    return committedAction;
  }

  /// Fills remaining blanks with X on any satisfied row or column.
  /// Intended to be invoked after a short settle delay so long-press reverse
  /// and rapid consecutive taps are never disrupted.
  bool applyAutoCrossCompletedLines() {
    var changed = false;
    for (var r = 0; r < puzzle.rows; r++) {
      if (isRowSatisfied(r)) {
        for (var c = 0; c < puzzle.cols; c++) {
          final idx = indexOf(r, c);
          if (cells[idx] == NonogramCell.blank) {
            cells[idx] = NonogramCell.cross;
            changed = true;
          }
        }
      }
    }
    for (var c = 0; c < puzzle.cols; c++) {
      if (isColSatisfied(c)) {
        for (var r = 0; r < puzzle.rows; r++) {
          final idx = indexOf(r, c);
          if (cells[idx] == NonogramCell.blank) {
            cells[idx] = NonogramCell.cross;
            changed = true;
          }
        }
      }
    }
    return changed;
  }

  bool cancelStroke() {
    if (_strokeStart == null) return false;
    final hadMutation = _strokeMutated;
    if (_strokeSnapshot != null) {
      cells = _strokeSnapshot!;
    }
    _clearStrokeState();
    return hadMutation;
  }

  void _clearStrokeState() {
    _strokeSnapshot = null;
    _activeAction = StrokeAction.none;
    _axisLock = AxisLock.none;
    _strokeStart = null;
    _strokeLast = null;
    _strokeMutated = false;
  }

  bool _applyAction(int r, int c) {
    if (_activeAction == StrokeAction.none || !inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    final current = cells[idx];
    NonogramCell next = current;

    switch (_activeAction) {
      case StrokeAction.fill:
        next = NonogramCell.filled;
      case StrokeAction.eraseFill:
        if (current == NonogramCell.filled) {
          next = NonogramCell.blank;
        }
      case StrokeAction.cross:
        if (current == NonogramCell.blank) {
          next = NonogramCell.cross;
        }
      case StrokeAction.eraseCross:
        if (current == NonogramCell.cross) {
          next = NonogramCell.blank;
        }
      case StrokeAction.none:
        break;
    }

    if (next != current) {
      cells[idx] = next;
      _strokeMutated = true;
      return true;
    }
    return false;
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    _redoStack.add(List<NonogramCell>.from(cells));
    cells = _undoStack.removeLast();
    isWon = false;
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    _undoStack.add(List<NonogramCell>.from(cells));
    cells = _redoStack.removeLast();
    _checkWin();
    return true;
  }

  /// Clears all player marks on the current puzzle while keeping an Undo entry
  /// so an accidental clear can be reversed in one tap.
  bool clearAllMarks() {
    if (!hasAnyMarks) return false;
    _undoStack.add(List<NonogramCell>.from(cells));
    if (_undoStack.length > 200) _undoStack.removeAt(0);
    _redoStack.clear();
    cells = List<NonogramCell>.filled(
      puzzle.rows * puzzle.cols,
      NonogramCell.blank,
    );
    isWon = false;
    return true;
  }

  bool isRowSatisfied(int r) {
    final runs = _extractRuns(
      puzzle.cols,
      (c) => cells[indexOf(r, c)] == NonogramCell.filled,
    );
    return _listEquals(runs, puzzle.rowClues[r]);
  }

  bool isColSatisfied(int c) {
    final runs = _extractRuns(
      puzzle.rows,
      (r) => cells[indexOf(r, c)] == NonogramCell.filled,
    );
    return _listEquals(runs, puzzle.colClues[c]);
  }

  /// Exact O(L*K) feasibility check: returns true if current filled/crossed
  /// marks in row [r] make its clue impossible to satisfy.
  bool isRowConflicted(int r) {
    final line = List<int>.generate(puzzle.cols, (c) {
      return switch (cells[indexOf(r, c)]) {
        NonogramCell.filled => 1,
        NonogramCell.cross => 0,
        NonogramCell.blank => -1,
      };
    });
    final clues = _normalizeClues(puzzle.rowClues[r]);
    return !_isLineFeasible(line, clues);
  }

  /// Exact O(L*K) feasibility check for column [c].
  bool isColConflicted(int c) {
    final line = List<int>.generate(puzzle.rows, (r) {
      return switch (cells[indexOf(r, c)]) {
        NonogramCell.filled => 1,
        NonogramCell.cross => 0,
        NonogramCell.blank => -1,
      };
    });
    final clues = _normalizeClues(puzzle.colClues[c]);
    return !_isLineFeasible(line, clues);
  }

  void _checkWin() {
    for (var r = 0; r < puzzle.rows; r++) {
      if (!isRowSatisfied(r)) return;
    }
    for (var c = 0; c < puzzle.cols; c++) {
      if (!isColSatisfied(c)) return;
    }
    isWon = true;
  }
}

/// Finds the lowest-tier logical deduction available from the player's current
/// board state (L1/L2 line DP, then L3 1-step lookahead). Returns a free
/// conflict hint if the player's marks lead to a contradiction.
NonogramHint? findNonogramHint(NonogramGameState game) {
  if (game.isWon) return null;
  final p = game.puzzle;

  // 1. Direct single-line conflicts first (free!)
  for (var r = 0; r < p.rows; r++) {
    if (game.isRowConflicted(r)) {
      return NonogramHint.conflict(
        isRow: true,
        lineIndex: r,
        explanation: '第 ${r + 1} 行与数字提示矛盾，请先修正该行的涂黑或 × 标记。',
      );
    }
  }
  for (var c = 0; c < p.cols; c++) {
    if (game.isColConflicted(c)) {
      return NonogramHint.conflict(
        isRow: false,
        lineIndex: c,
        explanation: '第 ${c + 1} 列与数字提示矛盾，请先修正该列的涂黑或 × 标记。',
      );
    }
  }

  // Convert current player state
  final state = List<int>.generate(p.rows * p.cols, (i) {
    return switch (game.cells[i]) {
      NonogramCell.filled => 1,
      NonogramCell.cross => 0,
      NonogramCell.blank => -1,
    };
  });

  // 2. Check if full propagation hits a hidden cross-line conflict (free!)
  final testState = List<int>.from(state);
  final propRes = _propagateLines(
    rows: p.rows,
    cols: p.cols,
    rowClues: p.rowClues,
    colClues: p.colClues,
    state: testState,
  );
  if (propRes < 0) {
    return const NonogramHint.conflict();
  }

  // 3. Find a single-line deduction (prefer rows/cols with fewer blanks for clarity)
  NonogramHint? bestLineHint;
  var bestScore = 999999;

  for (var r = 0; r < p.rows; r++) {
    final buf = List<int>.generate(p.cols, (c) => state[r * p.cols + c]);
    final orig = List<int>.from(buf);
    final clues = _normalizeClues(p.rowClues[r]);
    if (!_deduceLine(buf, clues)) {
      return NonogramHint.conflict(
        isRow: true,
        lineIndex: r,
        explanation: '第 ${r + 1} 行与数字提示矛盾，请先检查。',
      );
    }
    var knownCount = 0;
    for (final v in orig) {
      if (v != -1) knownCount++;
    }
    for (var c = 0; c < p.cols; c++) {
      if (orig[c] == -1 && buf[c] != -1) {
        final shouldFill = buf[c] == 1;
        final score = (shouldFill ? 0 : 100) + (p.cols - knownCount);
        if (score < bestScore) {
          bestScore = score;
          final tier = knownCount == 0
              ? NonogramHintTier.l1Line
              : NonogramHintTier.l2Cross;
          bestLineHint = NonogramHint(
            tier: tier,
            isRow: true,
            lineIndex: r,
            targetRow: r,
            targetCol: c,
            shouldFill: shouldFill,
            explanation:
                '观察第 ${r + 1} 行提示，第 ${c + 1} 列必定${shouldFill ? "涂黑" : "留空(×)"}。',
          );
        }
      }
    }
  }

  for (var c = 0; c < p.cols; c++) {
    final buf = List<int>.generate(p.rows, (r) => state[r * p.cols + c]);
    final orig = List<int>.from(buf);
    final clues = _normalizeClues(p.colClues[c]);
    if (!_deduceLine(buf, clues)) {
      return NonogramHint.conflict(
        isRow: false,
        lineIndex: c,
        explanation: '第 ${c + 1} 列与数字提示矛盾，请先检查。',
      );
    }
    var knownCount = 0;
    for (final v in orig) {
      if (v != -1) knownCount++;
    }
    for (var r = 0; r < p.rows; r++) {
      if (orig[r] == -1 && buf[r] != -1) {
        final shouldFill = buf[r] == 1;
        final score = (shouldFill ? 0 : 100) + (p.rows - knownCount);
        if (score < bestScore) {
          bestScore = score;
          final tier = knownCount == 0
              ? NonogramHintTier.l1Line
              : NonogramHintTier.l2Cross;
          bestLineHint = NonogramHint(
            tier: tier,
            isRow: false,
            lineIndex: c,
            targetRow: r,
            targetCol: c,
            shouldFill: shouldFill,
            explanation:
                '观察第 ${c + 1} 列提示，第 ${r + 1} 行必定${shouldFill ? "涂黑" : "留空(×)"}。',
          );
        }
      }
    }
  }

  if (bestLineHint != null) return bestLineHint;

  // 4. L3 1-step lookahead contradiction probing: pick the SHORTEST,
  // most human-verifiable contradiction chain and explain which line explodes!
  NonogramHint? bestL3;
  var bestL3Rounds = 999999;

  for (var r = 0; r < p.rows; r++) {
    for (var c = 0; c < p.cols; c++) {
      final idx = r * p.cols + c;
      if (state[idx] != -1) continue;

      final tryFill = List<int>.from(state)..[idx] = 1;
      final fillTrace = _probeContradictionTrace(
        rows: p.rows,
        cols: p.cols,
        rowClues: p.rowClues,
        colClues: p.colClues,
        state: tryFill,
      );
      if (fillTrace != null && fillTrace.rounds < bestL3Rounds) {
        bestL3Rounds = fillTrace.rounds;
        final lineName =
            '第 ${fillTrace.conflictLineIndex + 1} ${fillTrace.conflictIsRow ? "行" : "列"}';
        bestL3 = NonogramHint(
          tier: NonogramHintTier.l3Lookahead,
          isRow: true,
          lineIndex: r,
          targetRow: r,
          targetCol: c,
          shouldFill: false,
          explanation:
              '假设(${r + 1}行,${c + 1}列)涂黑 → 顺推 ${fillTrace.rounds} 步后$lineName无解，因此必留空(×)。',
        );
      }

      final tryEmpty = List<int>.from(state)..[idx] = 0;
      final emptyTrace = _probeContradictionTrace(
        rows: p.rows,
        cols: p.cols,
        rowClues: p.rowClues,
        colClues: p.colClues,
        state: tryEmpty,
      );
      if (emptyTrace != null && emptyTrace.rounds < bestL3Rounds) {
        bestL3Rounds = emptyTrace.rounds;
        final lineName =
            '第 ${emptyTrace.conflictLineIndex + 1} ${emptyTrace.conflictIsRow ? "行" : "列"}';
        bestL3 = NonogramHint(
          tier: NonogramHintTier.l3Lookahead,
          isRow: true,
          lineIndex: r,
          targetRow: r,
          targetCol: c,
          shouldFill: true,
          explanation:
              '假设(${r + 1}行,${c + 1}列)留空 → 顺推 ${emptyTrace.rounds} 步后$lineName无解，因此必涂黑。',
        );
      }
    }
  }

  return bestL3;
}

class _ContradictionTrace {
  const _ContradictionTrace({
    required this.rounds,
    required this.conflictIsRow,
    required this.conflictLineIndex,
  });

  final int rounds;
  final bool conflictIsRow;
  final int conflictLineIndex;
}

_ContradictionTrace? _probeContradictionTrace({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
  required List<int> state,
}) {
  final rowDirty = List<bool>.filled(rows, true);
  final colDirty = List<bool>.filled(cols, true);
  final rowBuf = List<int>.filled(cols, -1);
  final colBuf = List<int>.filled(rows, -1);

  var rounds = 0;
  var progressed = true;
  while (progressed) {
    progressed = false;
    rounds++;

    for (var r = 0; r < rows; r++) {
      if (!rowDirty[r]) continue;
      rowDirty[r] = false;
      for (var c = 0; c < cols; c++) {
        rowBuf[c] = state[r * cols + c];
      }
      if (!_deduceLine(rowBuf, _normalizeClues(rowClues[r]))) {
        return _ContradictionTrace(
          rounds: rounds,
          conflictIsRow: true,
          conflictLineIndex: r,
        );
      }
      for (var c = 0; c < cols; c++) {
        if (rowBuf[c] != state[r * cols + c]) {
          state[r * cols + c] = rowBuf[c];
          colDirty[c] = true;
          progressed = true;
        }
      }
    }

    for (var c = 0; c < cols; c++) {
      if (!colDirty[c]) continue;
      colDirty[c] = false;
      for (var r = 0; r < rows; r++) {
        colBuf[r] = state[r * cols + c];
      }
      if (!_deduceLine(colBuf, _normalizeClues(colClues[c]))) {
        return _ContradictionTrace(
          rounds: rounds,
          conflictIsRow: false,
          conflictLineIndex: c,
        );
      }
      for (var r = 0; r < rows; r++) {
        if (colBuf[r] != state[r * cols + c]) {
          state[r * cols + c] = colBuf[r];
          rowDirty[r] = true;
          progressed = true;
        }
      }
    }
  }

  return null;
}

Future<NonogramPuzzle> generateNonogramAsync(
  NonogramConfig config, {
  int? seed,
}) {
  return Isolate.run(
    () => generateNonogramSync(config, seed: seed),
  );
}

/// 一条推理链的记录。
///
/// 链 = 从一个起点出发，沿 dirty 传播连续推进，直到不再有进展。
/// 链内推进对人是廉价的（视线已经在那里），链断裂才需要重新扫盘。
class SolveChain {
  const SolveChain({
    required this.startIsRow,
    required this.startIndex,
    required this.startGain,
    required this.steps,
    required this.totalGain,
    required this.unsolvedAtEnd,
  });

  /// 起点是行还是列。
  final bool startIsRow;

  /// 起点的行号或列号。
  final int startIndex;

  /// 起点这一步的确定格数（人"一眼看出"的收益）。
  final int startGain;

  /// 链内推进的步数（每步 = 一轮 dirty 传播）。
  final int steps;

  /// 整条链的总收益（确定格数）。
  final int totalGain;

  /// 链结束时的未解格数。越大说明后续搜索面越宽。
  final int unsolvedAtEnd;
}

/// 链式求解的完整轨迹，用于难度测量。
class SolveTrace {
  const SolveTrace({
    required this.chains,
    required this.breakCount,
    required this.searchCostAtBreaks,
    required this.stuckCount,
  });

  final List<SolveChain> chains;

  /// 链断裂次数 = 人需要重新"注意到"新起点的次数。
  final int breakCount;

  /// 每次断裂时的搜索面（未解格数），用于加权断裂成本。
  final List<int> searchCostAtBreaks;

  /// 需要 L3 假设反证才能突破的卡点次数。
  final int stuckCount;

  /// 最长的链（步数）。
  int get maxChainSteps =>
      chains.isEmpty ? 0 : chains.map((c) => c.steps).reduce(max);

  /// 最大搜索面。
  int get maxSearchCost =>
      searchCostAtBreaks.isEmpty ? 0 : searchCostAtBreaks.reduce(max);

  /// 平均搜索面。
  double get avgSearchCost => searchCostAtBreaks.isEmpty
      ? 0.0
      : searchCostAtBreaks.reduce((a, b) => a + b) / searchCostAtBreaks.length;

  /// 链的平均收益。
  double get avgChainGain =>
      chains.isEmpty ? 0.0 : chains.map((c) => c.totalGain).reduce((a, b) => a + b) / chains.length;

  /// 最短链的收益（越小说明越容易卡住）。
  int get minChainGain =>
      chains.isEmpty ? 0 : chains.map((c) => c.totalGain).reduce(min);

  Map<String, dynamic> toJson() => {
        'chains': [
          for (final c in chains)
            {
              'row': c.startIsRow,
              'idx': c.startIndex,
              'startGain': c.startGain,
              'steps': c.steps,
              'gain': c.totalGain,
              'unsolved': c.unsolvedAtEnd,
            }
        ],
        'breaks': breakCount,
        'searchCost': searchCostAtBreaks,
        'stuck': stuckCount,
      };
}

/// 起点选择策略。用于验证指标对策略的敏感度。
enum ChainStartStrategy {
  /// 贪心：选单行确定格最多的那条（模拟"先看最明显的"）。
  greedy('贪心最大收益'),

  /// 顺序：按行列自然顺序取第一条有收益的（模拟"从头扫"）。
  sequential('顺序扫描'),

  /// 最难优先：选确定格最少但 > 0 的（模拟"先啃硬骨头"）。
  hardestFirst('最难优先');

  const ChainStartStrategy(this.label);

  final String label;
}

class _SolveReport {
  const _SolveReport({
    required this.solved,
    required this.total,
    required this.rounds,
    required this.round1Solved,
    required this.passGains,
    required this.maxLogicTier,
    required this.lookaheadSteps,
    required this.maxLookaheadDepth,
    required this.matchesSolution,
  });

  final int solved;
  final int total;
  final int rounds;
  final int round1Solved;
  final List<int> passGains;
  final int maxLogicTier;
  final int lookaheadSteps;
  final int maxLookaheadDepth;
  final bool matchesSolution;

  bool get isComplete => solved == total && matchesSolution;
  double get round1Ratio => total == 0 ? 0 : round1Solved / total;
}

/// Verifies from an empty board that [puzzle] can be solved to its exact
/// unique [NonogramPuzzle.solution] using only pure logic (L1/L2 line DP,
/// plus optional L3 1-step contradiction probing — zero guessing).
bool verifyNonogramPureLogic(
  NonogramPuzzle puzzle, {
  bool allowLookahead = true,
}) {
  final report = _evaluatePuzzle(
    rows: puzzle.rows,
    cols: puzzle.cols,
    rowClues: puzzle.rowClues,
    colClues: puzzle.colClues,
    expectedSolution: puzzle.solution,
    allowLookahead: allowLookahead,
    maxLookaheadProbes: 600,
  );
  return report.isComplete;
}

/// Evaluates a Nonogram puzzle's structured difficulty rating (800–2400).
NonogramDifficultyRating evaluateNonogramDifficulty({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
  List<bool>? solution,
  bool allowLookahead = true,
}) {
  final human = _computeHumanMetrics(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
  );
  final report = _evaluatePuzzle(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
    expectedSolution: solution,
    allowLookahead: allowLookahead,
    maxLookaheadProbes: 480,
  );
  return _buildDifficultyRating(
    rows: rows,
    cols: cols,
    report: report,
    human: human,
  );
}

NonogramDifficultyRating _buildDifficultyRating({
  required int rows,
  required int cols,
  required _SolveReport report,
  required _HumanMetrics human,
}) {
  final total = max(1, rows * cols);
  final passes = max(1, report.rounds);

  // 1. Per-pass information-gain bottleneck index in [0.0, 1.0]:
  //    combines opening scarcity (low pass-1 coverage), narrowest choke-point
  //    pass gain, and average pass pace.
  final openingScarcity = (1.0 - report.round1Ratio).clamp(0.0, 1.0);
  double minPassGainRatio;
  if (report.passGains.isEmpty) {
    minPassGainRatio = 0.0;
  } else if (report.passGains.length == 1) {
    minPassGainRatio = report.passGains.first / total;
  } else {
    // Exclude the final mop-up pass when measuring the tightest mid-game choke
    var minGain = total;
    for (var i = 0; i < report.passGains.length - 1; i++) {
      if (report.passGains[i] < minGain) minGain = report.passGains[i];
    }
    minPassGainRatio = minGain / total;
  }
  final chokeScore = (1.0 - (minPassGainRatio * 6.0).clamp(0.0, 1.0));
  final avgGainRatio = 1.0 / passes;
  final paceScore = (1.0 - (avgGainRatio * 3.0).clamp(0.0, 1.0));
  final bottleneckIndex =
      (0.45 * openingScarcity + 0.35 * chokeScore + 0.20 * paceScore)
          .clamp(0.0, 1.0);

  // 2. Human clue cognitive complexity in [0.0, 1.0]
  final lineCount = max(1, rows + cols);
  final runFactor = ((human.avgRuns - 1.0) / 2.2).clamp(0.0, 1.0);
  final tightFactor =
      (human.tightZeroOverlapLines / lineCount * 2.5).clamp(0.0, 1.0);
  final scarcityFactor =
      (1.0 - (human.simpleOverlapRatio * 2.2).clamp(0.0, 1.0));
  final memFactor = (human.highMemoryLines / lineCount * 4.0).clamp(0.0, 1.0);
  final clueComplexity = (0.35 * runFactor +
          0.30 * tightFactor +
          0.25 * scarcityFactor +
          0.10 * memFactor)
      .clamp(0.0, 1.0);

  // 3. Standardized Elo-like difficulty score (800–2400)
  final tierScore = switch (report.maxLogicTier) {
    >= 3 => 420.0,
    2 => 150.0,
    _ => 20.0,
  };
  final passScore = min(260.0, log(1 + passes) * 115.0);
  final bottleneckScore = bottleneckIndex * 280.0;
  final lookaheadScore = report.lookaheadSteps > 0
      ? min(220.0, log(1 + report.lookaheadSteps) * 125.0) +
          min(120.0, report.maxLookaheadDepth * 24.0)
      : 0.0;
  final clueScore = clueComplexity * 180.0;
  final sizeScore = min(160.0, max(0.0, (sqrt(total) - 5.0) * 16.0));

  final rawScore = 780.0 +
      tierScore +
      passScore +
      bottleneckScore +
      lookaheadScore +
      clueScore +
      sizeScore;
  final score = rawScore.round().clamp(800, 2400);

  return NonogramDifficultyRating(
    score: score,
    label: NonogramDifficultyRating.labelForScore(score),
    maxLogicTier: report.maxLogicTier,
    propagationPasses: passes,
    lookaheadSteps: report.lookaheadSteps,
    maxLookaheadDepth: report.maxLookaheadDepth,
    bottleneckIndex: double.parse(bottleneckIndex.toStringAsFixed(3)),
    clueComplexity: double.parse(clueComplexity.toStringAsFixed(3)),
  );
}

/// Generates a spatially correlated binary grid so clues form natural,
/// human-readable blocks rather than fragmented white-noise singletons.
List<bool> _generateClusteredGrid({
  required int rows,
  required int cols,
  required double targetDensity,
  required int smoothingPasses,
  required Random rng,
}) {
  final total = rows * cols;
  var grid = List<bool>.generate(total, (_) => rng.nextDouble() < targetDensity);

  // Stamp a few coherent rectangular strokes so blocks feel natural
  final strokeCount = max(2, (rows + cols) ~/ 4);
  for (var s = 0; s < strokeCount; s++) {
    final fillVal = rng.nextDouble() < targetDensity + 0.08;
    final h = 1 + rng.nextInt(min(3, rows));
    final w = 1 + rng.nextInt(min(3, cols));
    final r0 = rng.nextInt(rows - h + 1);
    final c0 = rng.nextInt(cols - w + 1);
    for (var dr = 0; dr < h; dr++) {
      for (var dc = 0; dc < w; dc++) {
        grid[(r0 + dr) * cols + (c0 + dc)] = fillVal;
      }
    }
  }

  // Cellular majority smoothing reduces isolated 1-cell dust
  for (var pass = 0; pass < smoothingPasses; pass++) {
    final next = List<bool>.from(grid);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        var filledNeighbors = 0;
        var neighborCount = 0;
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
              neighborCount++;
              if (grid[nr * cols + nc]) filledNeighbors++;
            }
          }
        }
        final ratio = filledNeighbors / neighborCount;
        if (ratio >= 0.62) {
          next[r * cols + c] = true;
        } else if (ratio <= 0.30) {
          next[r * cols + c] = false;
        }
      }
    }
    grid = next;
  }

  // Ensure no completely empty row or column
  for (var r = 0; r < rows; r++) {
    var hasFill = false;
    for (var c = 0; c < cols; c++) {
      if (grid[r * cols + c]) {
        hasFill = true;
        break;
      }
    }
    if (!hasFill) grid[r * cols + rng.nextInt(cols)] = true;
  }
  for (var c = 0; c < cols; c++) {
    var hasFill = false;
    for (var r = 0; r < rows; r++) {
      if (grid[r * cols + c]) {
        hasFill = true;
        break;
      }
    }
    if (!hasFill) grid[rng.nextInt(rows) * cols + c] = true;
  }

  return grid;
}

class _HumanMetrics {
  const _HumanMetrics({
    required this.avgRuns,
    required this.simpleOverlapRatio,
    required this.overlapLines,
    required this.fullLines,
    required this.highMemoryLines,
    required this.tightZeroOverlapLines,
  });

  final double avgRuns;
  final double simpleOverlapRatio;
  final int overlapLines;
  final int fullLines;
  final int highMemoryLines;
  final int tightZeroOverlapLines;
}

/// Evaluates human-perceived difficulty of a Nonogram:
/// - [overlapLines]: lines with partial/full simple-box overlap (`c_i > slack`),
///   giving clean opening footholds (e.g. [7] in 10, [5, 2] in 10).
/// - [fullLines]: lines that are 100% filled (must be strictly capped so
///   degenerate all-black grids can never pass!).
/// - [highMemoryLines]: lines with >=4 runs or >=3 singleton-only runs.
/// - [tightZeroOverlapLines]: tight lines (slack <= 2) with zero simple overlap.
_HumanMetrics _computeHumanMetrics({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
}) {
  var runSum = 0;
  var overlapCells = 0;
  var overlapLines = 0;
  var fullLines = 0;
  var highMem = 0;
  var tightZero = 0;

  void inspectLine(int len, List<int> rawClues) {
    final clues = _normalizeClues(rawClues);
    final k = clues.length;
    runSum += max(1, k);
    if (k == 0) return;

    var blockSum = 0;
    var allOnes = true;
    for (final c in clues) {
      blockSum += c;
      if (c > 1) allOnes = false;
    }
    if (k == 1 && blockSum == len) {
      fullLines++;
    }
    final minSpan = blockSum + (k - 1);
    final slack = len - minSpan;

    var lineOverlap = 0;
    for (final c in clues) {
      if (c > slack) lineOverlap += (c - slack);
    }
    overlapCells += lineOverlap;
    if (lineOverlap > 0) {
      overlapLines++;
    }

    if (k >= 4 || (k >= 3 && allOnes)) {
      highMem++;
    }
    if (slack <= 2 && lineOverlap == 0) {
      tightZero++;
    }
  }

  for (var r = 0; r < rows; r++) {
    inspectLine(cols, rowClues[r]);
  }
  for (var c = 0; c < cols; c++) {
    inspectLine(rows, colClues[c]);
  }

  return _HumanMetrics(
    avgRuns: runSum / (rows + cols),
    simpleOverlapRatio: overlapCells / (rows * cols),
    overlapLines: overlapLines,
    fullLines: fullLines,
    highMemoryLines: highMem,
    tightZeroOverlapLines: tightZero,
  );
}

NonogramPuzzle generateNonogramSync(
  NonogramConfig config, {
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final sw = Stopwatch()..start();

  NonogramPuzzle? bestCandidate;
  var bestScore = -1e9;

  final isEndgame = config.variant == NonogramVariant.endgame;
  final maxAttempts = isEndgame ? (total <= 64 ? 260 : 140) : 140;
  final softBudgetMs = isEndgame ? 600 : 350;
  final lookaheadProbeCap = total <= 64 ? 480 : 220;

  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    if (bestCandidate != null && sw.elapsedMilliseconds >= softBudgetMs) {
      break;
    }

    final density = switch (config.variant) {
      NonogramVariant.classic => 0.48 + rng.nextDouble() * 0.14,
      NonogramVariant.endgame => total <= 64
          ? 0.38 + rng.nextDouble() * 0.14
          : 0.44 + rng.nextDouble() * 0.14,
    };

    final smoothing = switch (config.variant) {
      NonogramVariant.classic => 1,
      NonogramVariant.endgame => total <= 64 ? 0 : (attempt.isOdd ? 1 : 0),
    };

    final grid = _generateClusteredGrid(
      rows: rows,
      cols: cols,
      targetDensity: density,
      smoothingPasses: smoothing,
      rng: rng,
    );

    // Hard density sanity guard: reject degenerate nearly-full or nearly-empty boards!
    var filledCount = 0;
    for (final v in grid) {
      if (v) filledCount++;
    }
    final fillRatio = filledCount / total;
    if (fillRatio < 0.34 || fillRatio > 0.72) continue;

    final rowClues = <List<int>>[
      for (var r = 0; r < rows; r++)
        _extractRuns(cols, (c) => grid[r * cols + c]),
    ];
    final colClues = <List<int>>[
      for (var c = 0; c < cols; c++)
        _extractRuns(rows, (r) => grid[r * cols + c]),
    ];

    final human = _computeHumanMetrics(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
    );

    // Hard full-line cap: never allow walls of 100%-filled lines!
    final maxFull = isEndgame ? 0 : 1;
    if (human.fullLines > maxFull) continue;

    final report = _evaluatePuzzle(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
      expectedSolution: grid,
      allowLookahead: isEndgame,
      maxLookaheadProbes: lookaheadProbeCap,
    );

    // Strict 100% pure-logic unique-solution gate (zero guessing!)
    if (!report.isComplete) continue;

    final rating = _buildDifficultyRating(
      rows: rows,
      cols: cols,
      report: report,
      human: human,
    );

    final puzzle = NonogramPuzzle(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
      solution: grid,
      isLineSolvable: report.maxLogicTier <= 2,
      maxLogicTier: report.maxLogicTier,
      solveRounds: report.rounds,
      rating: rating,
    );

    final double score;
    switch (config.variant) {
      case NonogramVariant.classic:
        // Classic: 2–5 opening overlap lines (scaled slightly for 5x5),
        // <= 1 full line, zero high-memory sandstorm lines, >= 2 cross-line rounds.
        const minOverlap = 2;
        final maxOverlap = total <= 25 ? 4 : 5;
        final overlapDist = human.overlapLines < minOverlap
            ? (minOverlap - human.overlapLines) * 18.0
            : (human.overlapLines > maxOverlap
                ? (human.overlapLines - maxOverlap) * 14.0
                : 0.0);
        final roundPenalty = (report.rounds - 3.5).abs() * 7.0;
        final fragPenalty = max(0.0, human.avgRuns - 2.15) * 28.0;
        score = 100 -
            overlapDist -
            roundPenalty -
            fragPenalty -
            human.highMemoryLines * 35.0 -
            human.fullLines * 10.0;
        if (human.overlapLines >= minOverlap &&
            human.overlapLines <= maxOverlap &&
            human.highMemoryLines == 0 &&
            human.avgRuns <= 2.2 &&
            report.rounds >= 2 &&
            report.rounds <= 5) {
          return puzzle;
        }
      case NonogramVariant.endgame:
        // Endgame: zero full lines, minimal freebie overlap, strongly prefers
        // 100% pure-logic L3 contradiction or high-bottleneck L2 squeezing.
        final l3Bonus = report.maxLogicTier >= 3 ? 110.0 : 0.0;
        score = l3Bonus +
            rating.bottleneckIndex * 65.0 +
            report.rounds * 12.0 +
            human.tightZeroOverlapLines * 12.0 -
            human.overlapLines * 18.0;
        final targetScore = total <= 64 ? 1680 : 1780;
        if (report.maxLogicTier >= 3 &&
            human.overlapLines <= 1 &&
            rating.score >= targetScore) {
          return puzzle;
        }
    }

    if (score > bestScore) {
      bestScore = score;
      bestCandidate = puzzle;
    }
  }

  if (bestCandidate != null) return bestCandidate;

  // Guaranteed pure-logic fallback: higher-density solvable board
  for (var attempt = 0; attempt < 90; attempt++) {
    final grid = _generateClusteredGrid(
      rows: rows,
      cols: cols,
      targetDensity: 0.60,
      smoothingPasses: 1,
      rng: rng,
    );
    final rowClues = <List<int>>[
      for (var r = 0; r < rows; r++)
        _extractRuns(cols, (c) => grid[r * cols + c]),
    ];
    final colClues = <List<int>>[
      for (var c = 0; c < cols; c++)
        _extractRuns(rows, (r) => grid[r * cols + c]),
    ];
    final report = _evaluatePuzzle(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
      expectedSolution: grid,
      allowLookahead: isEndgame,
      maxLookaheadProbes: 120,
    );
    if (report.isComplete) {
      final human = _computeHumanMetrics(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
      );
      final rating = _buildDifficultyRating(
        rows: rows,
        cols: cols,
        report: report,
        human: human,
      );
      return NonogramPuzzle(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        solution: grid,
        isLineSolvable: report.maxLogicTier <= 2,
        maxLogicTier: report.maxLogicTier,
        solveRounds: report.rounds,
        rating: rating,
      );
    }
  }

  // Deterministic mathematically proven 100% L1/L2 uniquely solvable staircase
  // (replaces previous even-grid ambiguous checkerboard fallback).
  final grid = List<bool>.generate(total, (i) {
    final r = i ~/ cols;
    final c = i % cols;
    if (r == 0 || c == 0) return true;
    final span = max(1, cols - ((r * cols) ~/ rows));
    return c < span;
  });
  final rowClues = <List<int>>[
    for (var r = 0; r < rows; r++)
      _extractRuns(cols, (c) => grid[r * cols + c]),
  ];
  final colClues = <List<int>>[
    for (var c = 0; c < cols; c++)
      _extractRuns(rows, (r) => grid[r * cols + c]),
  ];
  final report = _evaluatePuzzle(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
    expectedSolution: grid,
    allowLookahead: false,
  );
  final human = _computeHumanMetrics(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
  );
  final rating = _buildDifficultyRating(
    rows: rows,
    cols: cols,
    report: report,
    human: human,
  );
  return NonogramPuzzle(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
    solution: grid,
    isLineSolvable: true,
    maxLogicTier: report.maxLogicTier,
    solveRounds: report.rounds,
    rating: rating,
  );
}

_SolveReport _evaluatePuzzle({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
  List<bool>? expectedSolution,
  required bool allowLookahead,
  int maxLookaheadProbes = 480,
}) {
  final total = rows * cols;
  final state = List<int>.filled(total, -1);
  final rowDirty = List<bool>.filled(rows, true);
  final colDirty = List<bool>.filled(cols, true);
  final rowBuf = List<int>.filled(cols, -1);
  final colBuf = List<int>.filled(rows, -1);

  var solved = 0;
  var rounds = 0;
  var round1Solved = 0;
  final passGains = <int>[];

  bool runLinePass() {
    var progressed = false;
    for (var r = 0; r < rows; r++) {
      if (!rowDirty[r]) continue;
      rowDirty[r] = false;
      for (var c = 0; c < cols; c++) {
        rowBuf[c] = state[r * cols + c];
      }
      final clues = _normalizeClues(rowClues[r]);
      if (!_deduceLine(rowBuf, clues)) {
        solved = -1;
        return false;
      }
      for (var c = 0; c < cols; c++) {
        if (rowBuf[c] != state[r * cols + c]) {
          state[r * cols + c] = rowBuf[c];
          colDirty[c] = true;
          solved++;
          progressed = true;
        }
      }
    }
    for (var c = 0; c < cols; c++) {
      if (!colDirty[c]) continue;
      colDirty[c] = false;
      for (var r = 0; r < rows; r++) {
        colBuf[r] = state[r * cols + c];
      }
      final clues = _normalizeClues(colClues[c]);
      if (!_deduceLine(colBuf, clues)) {
        solved = -1;
        return false;
      }
      for (var r = 0; r < rows; r++) {
        if (colBuf[r] != state[r * cols + c]) {
          state[r * cols + c] = colBuf[r];
          rowDirty[r] = true;
          solved++;
          progressed = true;
        }
      }
    }
    return progressed;
  }

  bool verifyMatchesSolution() {
    if (solved != total) return false;
    if (expectedSolution == null) return true;
    if (expectedSolution.length != total) return false;
    for (var i = 0; i < total; i++) {
      if ((state[i] == 1) != expectedSolution[i]) return false;
    }
    return true;
  }

  while (solved >= 0 && solved < total) {
    final before = solved;
    if (!runLinePass()) break;
    rounds++;
    final gain = solved - before;
    passGains.add(gain);
    if (rounds == 1) round1Solved = gain;
  }

  if (solved < 0) {
    return _SolveReport(
      solved: 0,
      total: total,
      rounds: rounds,
      round1Solved: 0,
      passGains: passGains,
      maxLogicTier: 1,
      lookaheadSteps: 0,
      maxLookaheadDepth: 0,
      matchesSolution: false,
    );
  }

  if (solved == total) {
    return _SolveReport(
      solved: solved,
      total: total,
      rounds: rounds,
      round1Solved: round1Solved,
      passGains: passGains,
      maxLogicTier: rounds <= 1 ? 1 : 2,
      lookaheadSteps: 0,
      maxLookaheadDepth: 0,
      matchesSolution: verifyMatchesSolution(),
    );
  }

  if (!allowLookahead) {
    return _SolveReport(
      solved: solved,
      total: total,
      rounds: rounds,
      round1Solved: round1Solved,
      passGains: passGains,
      maxLogicTier: 2,
      lookaheadSteps: 0,
      maxLookaheadDepth: 0,
      matchesSolution: false,
    );
  }

  // L3: 1-step contradiction probing (guarantees unique solution without guessing!)
  var lookaheadSteps = 0;
  var maxLookaheadDepth = 0;
  var probesUsed = 0;
  var lookaheadProgress = true;

  while (lookaheadProgress &&
      solved >= 0 &&
      solved < total &&
      probesUsed < maxLookaheadProbes) {
    lookaheadProgress = false;
    for (var idx = 0; idx < total; idx++) {
      if (state[idx] != -1) continue;
      if (probesUsed >= maxLookaheadProbes) break;

      probesUsed++;
      final try1 = List<int>.from(state)..[idx] = 1;
      final trace1 = _probeContradictionTrace(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        state: try1,
      );
      if (trace1 != null) {
        state[idx] = 0;
        solved++;
        lookaheadSteps++;
        if (trace1.rounds > maxLookaheadDepth) {
          maxLookaheadDepth = trace1.rounds;
        }
        rowDirty[idx ~/ cols] = true;
        colDirty[idx % cols] = true;
        var extraGain = 1;
        while (solved >= 0 && solved < total) {
          final before = solved;
          if (!runLinePass()) break;
          rounds++;
          final gain = solved - before;
          passGains.add(gain + extraGain);
          extraGain = 0;
        }
        if (extraGain > 0) {
          rounds++;
          passGains.add(extraGain);
        }
        lookaheadProgress = true;
        break;
      }

      if (probesUsed >= maxLookaheadProbes) break;
      probesUsed++;
      final try0 = List<int>.from(state)..[idx] = 0;
      final trace0 = _probeContradictionTrace(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        state: try0,
      );
      if (trace0 != null) {
        state[idx] = 1;
        solved++;
        lookaheadSteps++;
        if (trace0.rounds > maxLookaheadDepth) {
          maxLookaheadDepth = trace0.rounds;
        }
        rowDirty[idx ~/ cols] = true;
        colDirty[idx % cols] = true;
        var extraGain = 1;
        while (solved >= 0 && solved < total) {
          final before = solved;
          if (!runLinePass()) break;
          rounds++;
          final gain = solved - before;
          passGains.add(gain + extraGain);
          extraGain = 0;
        }
        if (extraGain > 0) {
          rounds++;
          passGains.add(extraGain);
        }
        lookaheadProgress = true;
        break;
      }
    }
  }

  return _SolveReport(
    solved: solved < 0 ? 0 : solved,
    total: total,
    rounds: rounds,
    round1Solved: round1Solved,
    passGains: passGains,
    maxLogicTier: lookaheadSteps > 0 ? 3 : 2,
    lookaheadSteps: lookaheadSteps,
    maxLookaheadDepth: maxLookaheadDepth,
    matchesSolution: verifyMatchesSolution(),
  );
}

int _propagateLines({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
  required List<int> state,
}) {
  final rowDirty = List<bool>.filled(rows, true);
  final colDirty = List<bool>.filled(cols, true);
  final rowBuf = List<int>.filled(cols, -1);
  final colBuf = List<int>.filled(rows, -1);

  var solved = 0;
  for (final v in state) {
    if (v != -1) solved++;
  }

  var progressed = true;
  while (progressed && solved < rows * cols) {
    progressed = false;

    for (var r = 0; r < rows; r++) {
      if (!rowDirty[r]) continue;
      rowDirty[r] = false;
      for (var c = 0; c < cols; c++) {
        rowBuf[c] = state[r * cols + c];
      }
      if (!_deduceLine(rowBuf, _normalizeClues(rowClues[r]))) return -1;
      for (var c = 0; c < cols; c++) {
        if (rowBuf[c] != state[r * cols + c]) {
          state[r * cols + c] = rowBuf[c];
          colDirty[c] = true;
          solved++;
          progressed = true;
        }
      }
    }

    for (var c = 0; c < cols; c++) {
      if (!colDirty[c]) continue;
      colDirty[c] = false;
      for (var r = 0; r < rows; r++) {
        colBuf[r] = state[r * cols + c];
      }
      if (!_deduceLine(colBuf, _normalizeClues(colClues[c]))) return -1;
      for (var r = 0; r < rows; r++) {
        if (colBuf[r] != state[r * cols + c]) {
          state[r * cols + c] = colBuf[r];
          rowDirty[r] = true;
          solved++;
          progressed = true;
        }
      }
    }
  }

  return solved;
}

List<int> _normalizeClues(List<int> raw) =>
    raw.length == 1 && raw[0] == 0 ? const <int>[] : raw;

List<int> _extractRuns(int length, bool Function(int) isFilled) {
  final runs = <int>[];
  var current = 0;
  for (var i = 0; i < length; i++) {
    if (isFilled(i)) {
      current++;
    } else if (current > 0) {
      runs.add(current);
      current = 0;
    }
  }
  if (current > 0) runs.add(current);
  if (runs.isEmpty) runs.add(0);
  return runs;
}

bool _listEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _isLineFeasible(List<int> line, List<int> clues) {
  final n = line.length;
  final k = clues.length;

  final zeroPrefix = List<int>.filled(n + 1, 0);
  for (var i = 0; i < n; i++) {
    zeroPrefix[i + 1] = zeroPrefix[i] + (line[i] == 0 ? 1 : 0);
  }

  bool canPlaceBlock(int start, int len) {
    final end = start + len;
    if (end > n) return false;
    if (zeroPrefix[end] - zeroPrefix[start] > 0) return false;
    if (end < n && line[end] == 1) return false;
    return true;
  }

  final pref = List<List<bool>>.generate(
    n + 2,
    (_) => List<bool>.filled(k + 1, false),
  );
  pref[0][0] = true;

  for (var i = 0; i < n; i++) {
    for (var j = 0; j <= k; j++) {
      if (!pref[i][j]) continue;
      if (line[i] != 1) {
        pref[i + 1][j] = true;
      }
      if (j < k) {
        final len = clues[j];
        if (canPlaceBlock(i, len)) {
          final nextPos = i + len == n ? n : i + len + 1;
          pref[nextPos][j + 1] = true;
        }
      }
    }
  }

  return pref[n][k];
}

bool _deduceLine(List<int> line, List<int> clues) {
  final n = line.length;
  final k = clues.length;

  final zeroPrefix = List<int>.filled(n + 1, 0);
  for (var i = 0; i < n; i++) {
    zeroPrefix[i + 1] = zeroPrefix[i] + (line[i] == 0 ? 1 : 0);
  }

  bool canPlaceBlock(int start, int len) {
    final end = start + len;
    if (end > n) return false;
    if (zeroPrefix[end] - zeroPrefix[start] > 0) return false;
    if (end < n && line[end] == 1) return false;
    return true;
  }

  final pref = List<List<bool>>.generate(
    n + 2,
    (_) => List<bool>.filled(k + 1, false),
  );
  pref[0][0] = true;

  for (var i = 0; i < n; i++) {
    for (var j = 0; j <= k; j++) {
      if (!pref[i][j]) continue;
      if (line[i] != 1) {
        pref[i + 1][j] = true;
      }
      if (j < k) {
        final len = clues[j];
        if (canPlaceBlock(i, len)) {
          final nextPos = i + len == n ? n : i + len + 1;
          pref[nextPos][j + 1] = true;
        }
      }
    }
  }

  if (!pref[n][k]) return false;

  final suff = List<List<bool>>.generate(
    n + 2,
    (_) => List<bool>.filled(k + 1, false),
  );
  suff[n][k] = true;

  for (var i = n - 1; i >= 0; i--) {
    for (var j = k; j >= 0; j--) {
      var ok = false;
      if (line[i] != 1 && suff[i + 1][j]) {
        ok = true;
      }
      if (!ok && j < k) {
        final len = clues[j];
        if (canPlaceBlock(i, len)) {
          final nextPos = i + len == n ? n : i + len + 1;
          if (suff[nextPos][j + 1]) {
            ok = true;
          }
        }
      }
      suff[i][j] = ok;
    }
  }

  final canBeZero = List<bool>.filled(n, false);
  final oneDiff = List<int>.filled(n + 1, 0);

  for (var i = 0; i < n; i++) {
    for (var j = 0; j <= k; j++) {
      if (!pref[i][j]) continue;
      if (line[i] != 1 && suff[i + 1][j]) {
        canBeZero[i] = true;
      }
      if (j < k) {
        final len = clues[j];
        if (canPlaceBlock(i, len)) {
          final nextPos = i + len == n ? n : i + len + 1;
          if (suff[nextPos][j + 1]) {
            oneDiff[i]++;
            oneDiff[i + len]--;
            if (i + len < n) {
              canBeZero[i + len] = true;
            }
          }
        }
      }
    }
  }

  var activeOnes = 0;
  for (var i = 0; i < n; i++) {
    activeOnes += oneDiff[i];
    final canBeOne = activeOnes > 0;
    if (line[i] == -1) {
      if (canBeOne && !canBeZero[i]) {
        line[i] = 1;
      } else if (!canBeOne && canBeZero[i]) {
        line[i] = 0;
      }
    }
  }

  return true;
}

/// 数织原始难度分（800–2400）到统一 Elo 量纲的标定曲线。
///
/// 锚点由 `scripts/calibrate_rating.dart` 对两个变体全部规格批量采样后
/// 按分位数生成。数织原始分本身已接近 Elo 量纲，标定主要起拉伸与对齐作用。
final RatingCalibration nonogramRatingCalibration = RatingCalibration(const [
  RatingAnchor(1217, 800),
  RatingAnchor(1299, 1000),
  RatingAnchor(1381, 1250),
  RatingAnchor(1842, 1550),
  RatingAnchor(2002, 1900),
]);

/// 把数织求解器的难度评级转换为跨游戏统一的 [PuzzleRating]。
///
/// [NonogramDifficultyRating.score] 保留在 [PuzzleRating.rawScore] 中，
/// 不再直接对外展示。
PuzzleRating toPuzzleRating(NonogramDifficultyRating rating) {
  return nonogramRatingCalibration.apply(
    rating.score,
    factors: {
      'maxLogicTier': rating.maxLogicTier,
      'propagationPasses': rating.propagationPasses,
      'lookaheadSteps': rating.lookaheadSteps,
      'maxLookaheadDepth': rating.maxLookaheadDepth,
      'bottleneckIndex': rating.bottleneckIndex,
      'clueComplexity': rating.clueComplexity,
    },
  );
}

/// 链式求解器：模拟人「选起点 → 沿 dirty 链推进 → 链断重找」的顺序。
///
/// 与 [_evaluatePuzzle] 的广度优先全扫相比，**求解结果完全相同**
/// （同样的确定性格、同样的 L3 反证），区别只在推进顺序与测量能力：

/// 链式求解器：模拟人「选起点 → 沿 dirty 链推进 → 链断重找」的顺序。
///
/// 与 [_evaluatePuzzle] 的广度优先全扫相比，**求解结果完全相同**
/// （同样的确定性格、同样的 L3 反证），区别只在推进顺序与测量能力：
/// 本函数产出 [SolveTrace]，记录链结构、断裂次数与断裂时的搜索面。
///
/// [strategy] 指定起点选择策略，用于验证指标对策略的敏感度。
/// [allowLookahead] 为 false 时不做 L3 探测（纯 L1/L2 传播）。
/// 返回 null 表示盘面出现矛盾。
SolveTrace? solveChainBased({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
  ChainStartStrategy strategy = ChainStartStrategy.greedy,
  bool allowLookahead = true,
  int maxLookaheadProbes = 480,
}) {
  final total = rows * cols;
  final state = List<int>.filled(total, -1);
  final normRowClues = [for (final c in rowClues) _normalizeClues(c)];
  final normColClues = [for (final c in colClues) _normalizeClues(c)];

  final ctx = _ChainContext(
    rows: rows,
    cols: cols,
    state: state,
    rowClues: normRowClues,
    colClues: normColClues,
  );

  var solved = 0;
  final chains = <SolveChain>[];
  final searchCostAtBreaks = <int>[];
  var stuckCount = 0;

  // 死循环保护：每轮至少要确定 1 格，否则说明 L3 探测失效。
  var guard = 0;
  while (solved < total && guard++ <= total) {
    final before = solved;

    // 1) 选起点：按策略挑一条有收益的行列
    final start = ctx.pickStart(strategy);
    if (start != null) {
      final chain = ctx.advanceChain(start.$1, start.$2, start.$3);
      if (chain == null) return null; // 矛盾
      solved += chain.totalGain;
      chains.add(chain);
      if (solved < total) searchCostAtBreaks.add(total - solved);
      continue;
    }

    // 2) 纯 L1/L2 已无法推进 → L3 反证突破
    if (!allowLookahead) break;

    final brokeIdx = ctx.findLookaheadBreak(
      rowClues: rowClues,
      colClues: colClues,
      maxProbes: maxLookaheadProbes,
    );
    if (brokeIdx == null) break; // 真的解不动了

    stuckCount++;
    solved += 1; // 反证本身确定了 1 格

    // 反证确定该格后，从该格所在行继续沿 dirty 链推进。
    // 该格由 findLookaheadBreak 直接写入 state，不经过 applyRow，
    // 因此要把这 1 格计入本链的 totalGain，否则统计值会少算卡点数。
    final rawChain = ctx.advanceChain(true, brokeIdx ~/ cols, 1);
    if (rawChain == null) return null;
    final chain = SolveChain(
      startIsRow: rawChain.startIsRow,
      startIndex: rawChain.startIndex,
      startGain: rawChain.startGain,
      steps: rawChain.steps,
      totalGain: rawChain.totalGain + 1,
      unsolvedAtEnd: rawChain.unsolvedAtEnd,
    );
    solved += chain.totalGain;
    chains.add(chain);
    if (solved < total) searchCostAtBreaks.add(total - solved);

    if (solved <= before) break; // 本轮无进展，避免死循环
  }

  return SolveTrace(
    chains: chains,
    breakCount: searchCostAtBreaks.length,
    searchCostAtBreaks: searchCostAtBreaks,
    stuckCount: stuckCount,
  );
}

/// 链式推进的内部上下文。
class _ChainContext {
  _ChainContext({
    required this.rows,
    required this.cols,
    required this.state,
    required this.rowClues,
    required this.colClues,
  });

  final int rows;
  final int cols;
  final List<int> state;
  final List<List<int>> rowClues;
  final List<List<int>> colClues;

  int get total => rows * cols;

  /// 在单行上演绎并写入 state，返回确定格数；矛盾返回 -1。
  int applyRow(int r) {
    final buf = List<int>.generate(cols, (c) => state[r * cols + c]);
    if (!_deduceLine(buf, rowClues[r])) return -1;
    var gain = 0;
    for (var c = 0; c < cols; c++) {
      if (buf[c] != state[r * cols + c]) {
        state[r * cols + c] = buf[c];
        gain++;
      }
    }
    return gain;
  }

  /// 在单列上演绎并写入 state，返回确定格数；矛盾返回 -1。
  int applyCol(int c) {
    final buf = List<int>.generate(rows, (r) => state[r * cols + c]);
    if (!_deduceLine(buf, colClues[c])) return -1;
    var gain = 0;
    for (var r = 0; r < rows; r++) {
      if (buf[r] != state[r * cols + c]) {
        state[r * cols + c] = buf[r];
        gain++;
      }
    }
    return gain;
  }

  /// 预演某行收益（不改 state），用于选起点。
  int previewRow(int r) {
    final buf = List<int>.generate(cols, (c) => state[r * cols + c]);
    if (!_deduceLine(buf, rowClues[r])) return -1;
    var gain = 0;
    for (var c = 0; c < cols; c++) {
      if (buf[c] != state[r * cols + c]) gain++;
    }
    return gain;
  }

  int previewCol(int c) {
    final buf = List<int>.generate(rows, (r) => state[r * cols + c]);
    if (!_deduceLine(buf, colClues[c])) return -1;
    var gain = 0;
    for (var r = 0; r < rows; r++) {
      if (buf[r] != state[r * cols + c]) gain++;
    }
    return gain;
  }

  /// 按策略选起点，返回 (isRow, index, gain)；无收益时返回 null。
  (bool, int, int)? pickStart(ChainStartStrategy strategy) {
    var bestIsRow = false;
    var bestIdx = -1;
    var bestGain = 0;

    for (var r = 0; r < rows; r++) {
      final g = previewRow(r);
      if (g <= 0) continue;
      if (_isBetterStart(g, bestGain, strategy)) {
        bestIsRow = true;
        bestIdx = r;
        bestGain = g;
      }
    }
    for (var c = 0; c < cols; c++) {
      final g = previewCol(c);
      if (g <= 0) continue;
      if (_isBetterStart(g, bestGain, strategy)) {
        bestIsRow = false;
        bestIdx = c;
        bestGain = g;
      }
    }

    if (bestIdx < 0) return null;
    return (bestIsRow, bestIdx, bestGain);
  }

  /// 从起点出发沿 dirty 链推进，直到不再有进展。
  ///
  /// [startGain] 是起点本身的收益（L1 起点为预演值，L3 突破为 1）。
  /// 返回 null 表示推进中出现矛盾。
  SolveChain? advanceChain(bool startIsRow, int startIdx, int startGain) {
    final dirtyRows = <int>{};
    final dirtyCols = <int>{};

    var totalGain = 0;
    var steps = 0;

    // 起点这一步
    if (startIsRow) {
      final g = applyRow(startIdx);
      if (g < 0) return null;
      totalGain += g;
      for (var c = 0; c < cols; c++) {
        dirtyCols.add(c);
      }
    } else {
      final g = applyCol(startIdx);
      if (g < 0) return null;
      totalGain += g;
      for (var r = 0; r < rows; r++) {
        dirtyRows.add(r);
      }
    }
    steps++;

    // 沿 dirty 链推进
    var progressed = true;
    while (progressed) {
      progressed = false;

      for (final r in dirtyRows.toList()) {
        dirtyRows.remove(r);
        final g = applyRow(r);
        if (g < 0) return null;
        if (g > 0) {
          totalGain += g;
          steps++;
          progressed = true;
          for (var c = 0; c < cols; c++) {
            dirtyCols.add(c);
          }
        }
      }

      for (final c in dirtyCols.toList()) {
        dirtyCols.remove(c);
        final g = applyCol(c);
        if (g < 0) return null;
        if (g > 0) {
          totalGain += g;
          steps++;
          progressed = true;
          for (var r = 0; r < rows; r++) {
            dirtyRows.add(r);
          }
        }
      }
    }

    var solvedNow = 0;
    for (var i = 0; i < total; i++) {
      if (state[i] != -1) solvedNow++;
    }

    return SolveChain(
      startIsRow: startIsRow,
      startIndex: startIdx,
      startGain: startGain,
      steps: steps,
      totalGain: totalGain,
      unsolvedAtEnd: total - solvedNow,
    );
  }

  /// L3 反证探测：找一个「假设涂黑或留空会矛盾」的未解格。
  ///
  /// 找到后**直接把反证结论写入 state**（假设涂黑矛盾 → 该格必为空，反之亦然），
  /// 并返回该格索引。找不到时返回 null。
  int? findLookaheadBreak({
    required List<List<int>> rowClues,
    required List<List<int>> colClues,
    required int maxProbes,
  }) {
    var probes = 0;
    for (var idx = 0; idx < total; idx++) {
      if (state[idx] != -1) continue;
      if (probes >= maxProbes) break;

      // 假设涂黑 → 若矛盾则该格必为空
      probes++;
      final try1 = List<int>.from(state)..[idx] = 1;
      if (_probeContradictionTrace(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        state: try1,
      ) != null) {
        state[idx] = 0;
        return idx;
      }

      if (probes >= maxProbes) break;

      // 假设留空 → 若矛盾则该格必为黑
      probes++;
      final try0 = List<int>.from(state)..[idx] = 0;
      if (_probeContradictionTrace(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        state: try0,
      ) != null) {
        state[idx] = 1;
        return idx;
      }
    }
    return null;
  }
}

/// 判断候选起点收益 g 是否优于当前最优 best。
bool _isBetterStart(int g, int best, ChainStartStrategy strategy) {
  switch (strategy) {
    case ChainStartStrategy.greedy:
      return g > best;
    case ChainStartStrategy.sequential:
      return best == 0;
    case ChainStartStrategy.hardestFirst:
      return best == 0 || g < best;
  }
}

/// 单次 L3 假设反证的人力成本记录。
class LookaheadCost {
  const LookaheadCost({
    required this.probesNeeded,
    required this.contradictionRounds,
    required this.unsolvedBefore,
  });

  /// 找到这个可反证格之前，人需要假设多少个格（含成功那次）。
  final int probesNeeded;

  /// 假设成立后，要传播几轮才出现矛盾。
  final int contradictionRounds;

  /// 突破前还剩多少未解格（搜索面）。
  final int unsolvedBefore;
}

/// 残局档 L3 假设反证的「人力可行性」画像。
class LookaheadProfile {
  const LookaheadProfile({
    required this.costs,
    required this.totalCells,
    required this.solvedCompletely,
  });

  final List<LookaheadCost> costs;
  final int totalCells;
  final bool solvedCompletely;

  int get stuckCount => costs.length;

  /// 平均试错次数——人平均要假设多少格才能撞上可反证的那个。
  double get avgProbes =>
      costs.isEmpty ? 0.0 : costs.map((c) => c.probesNeeded).reduce((a, b) => a + b) / costs.length;

  int get maxProbes =>
      costs.isEmpty ? 0 : costs.map((c) => c.probesNeeded).reduce(max);

  /// 平均反证链深度。
  double get avgRounds =>
      costs.isEmpty ? 0.0 : costs.map((c) => c.contradictionRounds).reduce((a, b) => a + b) / costs.length;

  int get maxRounds =>
      costs.isEmpty ? 0 : costs.map((c) => c.contradictionRounds).reduce(max);

  /// 突破时的平均未解格占比——搜索面越大越难注意到。
  double get avgUnsolvedRatio => costs.isEmpty
      ? 0.0
      : costs.map((c) => c.unsolvedBefore).reduce((a, b) => a + b) /
          costs.length /
          totalCells;
}

/// 测量残局档 L3 反证的人力成本。
///
/// 与 [solveChainBased] 不同，这里关心的是「人是否真的能找到突破口」：
/// - [LookaheadCost.probesNeeded] 高 → 人要试很多格才撞上，实质上找不到
/// - [LookaheadCost.contradictionRounds] 深 → 找到了也推不到矛盾
/// 两者任一过高都意味着该卡点对人类不可行，需要降低残局档的假设深度。
LookaheadProfile analyzeLookaheadCost({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
}) {
  final total = rows * cols;
  final state = List<int>.filled(total, -1);
  final normRow = [for (final c in rowClues) _normalizeClues(c)];
  final normCol = [for (final c in colClues) _normalizeClues(c)];

  final costs = <LookaheadCost>[];
  var solved = 0;
  var guard = 0;

  while (solved < total && guard++ <= total) {
    // 传播到极限
    final gain = _propagateToLimit(
      rows: rows,
      cols: cols,
      state: state,
      rowClues: normRow,
      colClues: normCol,
    );
    if (gain < 0) break;
    solved += gain;
    if (solved >= total) break;

    // L3：逐格假设，统计试错次数
    var found = false;
    var probeCount = 0;
    final unsolvedBefore = total - solved;

    for (var idx = 0; idx < total; idx++) {
      if (state[idx] != -1) continue;

      probeCount++;
      final t1 = List<int>.from(state)..[idx] = 1;
      final tr1 = _probeContradictionTrace(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        state: t1,
      );
      if (tr1 != null) {
        state[idx] = 0;
        solved++;
        costs.add(LookaheadCost(
          probesNeeded: probeCount,
          contradictionRounds: tr1.rounds,
          unsolvedBefore: unsolvedBefore,
        ));
        found = true;
        break;
      }

      probeCount++;
      final t0 = List<int>.from(state)..[idx] = 0;
      final tr0 = _probeContradictionTrace(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        state: t0,
      );
      if (tr0 != null) {
        state[idx] = 1;
        solved++;
        costs.add(LookaheadCost(
          probesNeeded: probeCount,
          contradictionRounds: tr0.rounds,
          unsolvedBefore: unsolvedBefore,
        ));
        found = true;
        break;
      }
    }

    if (!found) break;
  }

  var real = 0;
  for (var i = 0; i < total; i++) {
    if (state[i] != -1) real++;
  }

  return LookaheadProfile(
    costs: costs,
    totalCells: total,
    solvedCompletely: real >= total,
  );
}

/// 全盘传播到极限，返回新增确定格数；矛盾返回 -1。
int _propagateToLimit({
  required int rows,
  required int cols,
  required List<int> state,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
}) {
  var totalGain = 0;
  var progressed = true;
  while (progressed) {
    progressed = false;
    for (var r = 0; r < rows; r++) {
      final buf = List<int>.generate(cols, (c) => state[r * cols + c]);
      if (!_deduceLine(buf, rowClues[r])) return -1;
      for (var c = 0; c < cols; c++) {
        if (buf[c] != state[r * cols + c]) {
          state[r * cols + c] = buf[c];
          totalGain++;
          progressed = true;
        }
      }
    }
    for (var c = 0; c < cols; c++) {
      final buf = List<int>.generate(rows, (r) => state[r * cols + c]);
      if (!_deduceLine(buf, colClues[c])) return -1;
      for (var r = 0; r < rows; r++) {
        if (buf[r] != state[r * cols + c]) {
          state[r * cols + c] = buf[r];
          totalGain++;
          progressed = true;
        }
      }
    }
  }
  return totalGain;
}
