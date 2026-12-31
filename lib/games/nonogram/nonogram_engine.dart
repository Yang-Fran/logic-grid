import 'dart:isolate';
import 'dart:math';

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
