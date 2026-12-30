import 'dart:isolate';
import 'dart:math';

class NonogramConfig {
  const NonogramConfig({
    required this.id,
    required this.label,
    required this.rows,
    required this.cols,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final int rows;
  final int cols;
  final bool isCustom;

  static const size5 = NonogramConfig(id: '5x5', label: '热身', rows: 5, cols: 5);
  static const size8 = NonogramConfig(id: '8x8', label: '轻度', rows: 8, cols: 8);
  static const size10 =
      NonogramConfig(id: '10x10', label: '标准', rows: 10, cols: 10);
  static const portrait15x10 =
      NonogramConfig(id: '15x10', label: '竖屏', rows: 15, cols: 10);
  static const size15 =
      NonogramConfig(id: '15x15', label: '进阶', rows: 15, cols: 15);
  static const size20 =
      NonogramConfig(id: '20x20', label: '挑战', rows: 20, cols: 20);

  static const presets = <NonogramConfig>[
    size5,
    size8,
    size10,
    portrait15x10,
    size15,
    size20,
  ];

  factory NonogramConfig.custom({required int rows, required int cols}) {
    final r = rows.clamp(5, 20);
    final c = cols.clamp(5, 20);
    return NonogramConfig(
      id: 'custom_${r}x$c',
      label: '自定义',
      rows: r,
      cols: c,
      isCustom: true,
    );
  }

  String get recordKey => 'nonogram_$id';
  String get sizeText => '$rows×$cols';

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'rows': rows,
        'cols': cols,
        'isCustom': isCustom,
      };

  factory NonogramConfig.fromJson(Map<String, dynamic> json) {
    return NonogramConfig(
      id: json['id'] as String,
      label: json['label'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NonogramConfig &&
      id == other.id &&
      rows == other.rows &&
      cols == other.cols;

  @override
  int get hashCode => Object.hash(id, rows, cols);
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

class NonogramPuzzle {
  NonogramPuzzle({
    required this.rows,
    required this.cols,
    required this.rowClues,
    required this.colClues,
    required this.solution,
    this.isLineSolvable = true,
  });

  final int rows;
  final int cols;
  final List<List<int>> rowClues;
  final List<List<int>> colClues;
  final List<bool> solution;
  final bool isLineSolvable;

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
      };

  factory NonogramPuzzle.fromJson(Map<String, dynamic> json) {
    return NonogramPuzzle(
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      rowClues: [
        for (final row in (json['rowClues'] as List))
          [for (final n in (row as List)) n as int],
      ],
      colClues: [
        for (final col in (json['colClues'] as List))
          [for (final n in (col as List)) n as int],
      ],
      solution: [for (final s in (json['solution'] as List)) s == 1],
      isLineSolvable: (json['isLineSolvable'] as bool?) ?? true,
    );
  }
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

  /// Current stroke span length (e.g. 1 on tap, 5 when dragging across 5 cells).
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
  /// When [autoCrossCompletedLines] is true and the stroke filled cells,
  /// any newly satisfied row or column automatically fills remaining blanks with X.
  void endStroke({bool autoCrossCompletedLines = false}) {
    if (_strokeStart == null) return;
    if (_strokeMutated && _strokeSnapshot != null) {
      if (autoCrossCompletedLines && _activeAction == StrokeAction.fill) {
        _autoCrossSatisfiedLines();
      }
      _undoStack.add(_strokeSnapshot!);
      if (_undoStack.length > 200) _undoStack.removeAt(0);
      _redoStack.clear();
      _checkWin();
    }
    _clearStrokeState();
  }

  void _autoCrossSatisfiedLines() {
    for (var r = 0; r < puzzle.rows; r++) {
      if (isRowSatisfied(r)) {
        for (var c = 0; c < puzzle.cols; c++) {
          final idx = indexOf(r, c);
          if (cells[idx] == NonogramCell.blank) {
            cells[idx] = NonogramCell.cross;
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
          }
        }
      }
    }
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

Future<NonogramPuzzle> generateNonogramAsync(
  NonogramConfig config, {
  int? seed,
}) {
  return Isolate.run(
    () => generateNonogramSync(config, seed: seed),
  );
}

NonogramPuzzle generateNonogramSync(
  NonogramConfig config, {
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

  NonogramPuzzle? bestFallback;
  var bestSolvedCount = -1;

  final maxAttempts = max(rows, cols) >= 20 ? 180 : 120;

  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    final density = max(rows, cols) >= 15
        ? 0.58 + rng.nextDouble() * 0.12
        : 0.52 + rng.nextDouble() * 0.14;
    final grid = List<bool>.generate(
      rows * cols,
      (_) => rng.nextDouble() < density,
    );

    for (var r = 0; r < rows; r++) {
      var hasFill = false;
      for (var c = 0; c < cols; c++) {
        if (grid[r * cols + c]) {
          hasFill = true;
          break;
        }
      }
      if (!hasFill) {
        grid[r * cols + rng.nextInt(cols)] = true;
      }
    }
    for (var c = 0; c < cols; c++) {
      var hasFill = false;
      for (var r = 0; r < rows; r++) {
        if (grid[r * cols + c]) {
          hasFill = true;
          break;
        }
      }
      if (!hasFill) {
        grid[rng.nextInt(rows) * cols + c] = true;
      }
    }

    final rowClues = <List<int>>[
      for (var r = 0; r < rows; r++)
        _extractRuns(cols, (c) => grid[r * cols + c]),
    ];
    final colClues = <List<int>>[
      for (var c = 0; c < cols; c++)
        _extractRuns(rows, (r) => grid[r * cols + c]),
    ];

    final solvedCount = _solveNonogramByLinePropagation(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
    );

    if (solvedCount == rows * cols) {
      return NonogramPuzzle(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        solution: grid,
        isLineSolvable: true,
      );
    }

    if (solvedCount > bestSolvedCount) {
      bestSolvedCount = solvedCount;
      bestFallback = NonogramPuzzle(
        rows: rows,
        cols: cols,
        rowClues: rowClues,
        colClues: colClues,
        solution: grid,
        isLineSolvable: false,
      );
    }
  }

  return bestFallback!;
}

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

int _solveNonogramByLinePropagation({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
}) {
  final state = List<int>.filled(rows * cols, -1);
  final rowDirty = List<bool>.filled(rows, true);
  final colDirty = List<bool>.filled(cols, true);
  var solved = 0;

  final rowBuf = List<int>.filled(cols, -1);
  final colBuf = List<int>.filled(rows, -1);

  var progressed = true;
  while (progressed && solved < rows * cols) {
    progressed = false;

    for (var r = 0; r < rows; r++) {
      if (!rowDirty[r]) continue;
      rowDirty[r] = false;
      for (var c = 0; c < cols; c++) {
        rowBuf[c] = state[r * cols + c];
      }
      final clues = rowClues[r].length == 1 && rowClues[r][0] == 0
          ? const <int>[]
          : rowClues[r];
      if (!_deduceLine(rowBuf, clues)) return -1;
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
      final clues = colClues[c].length == 1 && colClues[c][0] == 0
          ? const <int>[]
          : colClues[c];
      if (!_deduceLine(colBuf, clues)) return -1;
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
