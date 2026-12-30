import 'dart:isolate';
import 'dart:math';

class SlitherlinkConfig {
  const SlitherlinkConfig({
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

  static const size5 =
      SlitherlinkConfig(id: '5x5', label: '热身', rows: 5, cols: 5);
  static const size7 =
      SlitherlinkConfig(id: '7x7', label: '标准', rows: 7, cols: 7);
  static const portrait10x7 =
      SlitherlinkConfig(id: '10x7', label: '竖屏', rows: 10, cols: 7);
  static const size10 =
      SlitherlinkConfig(id: '10x10', label: '进阶', rows: 10, cols: 10);

  static const presets = <SlitherlinkConfig>[
    size5,
    size7,
    portrait10x7,
    size10,
  ];

  factory SlitherlinkConfig.custom({required int rows, required int cols}) {
    final r = rows.clamp(4, 14);
    final c = cols.clamp(4, 14);
    return SlitherlinkConfig(
      id: 'custom_${r}x$c',
      label: '自定义',
      rows: r,
      cols: c,
      isCustom: true,
    );
  }

  String get recordKey => 'slither_$id';
  String get sizeText => '$rows×$cols';
  String get displayBadge =>
      label.contains(sizeText) ? label : '$label · $sizeText';

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'rows': rows,
        'cols': cols,
        'isCustom': isCustom,
      };

  factory SlitherlinkConfig.fromJson(Map<String, dynamic> json) {
    return SlitherlinkConfig(
      id: json['id'] as String,
      label: json['label'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SlitherlinkConfig &&
      id == other.id &&
      rows == other.rows &&
      cols == other.cols;

  @override
  int get hashCode => Object.hash(id, rows, cols);
}

enum EdgeState { blank, line, cross }

enum SlitherTool { line, cross }

enum EdgeStrokeAction { none, drawLine, eraseLine, drawCross, eraseCross }

class EdgeRef {
  const EdgeRef({required this.isHorizontal, required this.r, required this.c});

  final bool isHorizontal;
  final int r;
  final int c;

  @override
  bool operator ==(Object other) =>
      other is EdgeRef &&
      isHorizontal == other.isHorizontal &&
      r == other.r &&
      c == other.c;

  @override
  int get hashCode => Object.hash(isHorizontal, r, c);
}

class SlitherlinkPuzzle {
  SlitherlinkPuzzle({
    required this.rows,
    required this.cols,
    required this.clues,
  });

  final int rows;
  final int cols;
  /// -1 = no clue, 0..3 = exact number of loop edges around cell.
  final List<int> clues;

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'clues': clues,
      };

  factory SlitherlinkPuzzle.fromJson(Map<String, dynamic> json) {
    return SlitherlinkPuzzle(
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      clues: [for (final v in (json['clues'] as List)) v as int],
    );
  }
}

class SlitherlinkGameState {
  SlitherlinkGameState(
    this.puzzle, {
    List<EdgeState>? initialH,
    List<EdgeState>? initialV,
  })  : hEdges = initialH ??
            List<EdgeState>.filled(
              (puzzle.rows + 1) * puzzle.cols,
              EdgeState.blank,
            ),
        vEdges = initialV ??
            List<EdgeState>.filled(
              puzzle.rows * (puzzle.cols + 1),
              EdgeState.blank,
            ) {
    _checkWin();
  }

  final SlitherlinkPuzzle puzzle;
  List<EdgeState> hEdges;
  List<EdgeState> vEdges;
  bool isWon = false;

  final List<(List<EdgeState>, List<EdgeState>)> _undoStack = [];
  final List<(List<EdgeState>, List<EdgeState>)> _redoStack = [];

  (List<EdgeState>, List<EdgeState>)? _strokeSnapshot;
  EdgeStrokeAction _action = EdgeStrokeAction.none;
  EdgeRef? _lastEdge;
  bool _strokeMutated = false;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  bool get isStrokeActive => _strokeSnapshot != null;
  EdgeRef? get activeEdge => _lastEdge;

  bool get hasAnyMarks {
    for (final e in hEdges) {
      if (e != EdgeState.blank) return true;
    }
    for (final e in vEdges) {
      if (e != EdgeState.blank) return true;
    }
    return false;
  }

  /// Clears all player lines and crosses on the current puzzle while pushing
  /// an undo snapshot so an accidental clear can be reversed in one tap.
  bool clearAllMarks() {
    if (!hasAnyMarks) return false;
    _undoStack.add((List<EdgeState>.from(hEdges), List<EdgeState>.from(vEdges)));
    if (_undoStack.length > 200) _undoStack.removeAt(0);
    _redoStack.clear();
    hEdges = List<EdgeState>.filled(hEdges.length, EdgeState.blank);
    vEdges = List<EdgeState>.filled(vEdges.length, EdgeState.blank);
    isWon = false;
    return true;
  }

  int hIndex(int r, int c) => r * puzzle.cols + c;
  int vIndex(int r, int c) => r * (puzzle.cols + 1) + c;

  EdgeState getEdge(EdgeRef e) =>
      e.isHorizontal ? hEdges[hIndex(e.r, e.c)] : vEdges[vIndex(e.r, e.c)];

  void _setEdge(EdgeRef e, EdgeState s) {
    if (e.isHorizontal) {
      hEdges[hIndex(e.r, e.c)] = s;
    } else {
      vEdges[vIndex(e.r, e.c)] = s;
    }
  }

  Map<String, dynamic> toJson() => {
        'puzzle': puzzle.toJson(),
        'hEdges': [for (final e in hEdges) e.index],
        'vEdges': [for (final e in vEdges) e.index],
      };

  factory SlitherlinkGameState.fromJson(Map<String, dynamic> json) {
    final p = SlitherlinkPuzzle.fromJson(json['puzzle'] as Map<String, dynamic>);
    return SlitherlinkGameState(
      p,
      initialH: [for (final v in (json['hEdges'] as List)) EdgeState.values[v as int]],
      initialV: [for (final v in (json['vEdges'] as List)) EdgeState.values[v as int]],
    );
  }

  bool beginStroke(EdgeRef edge, SlitherTool tool) {
    if (isWon) return false;
    final curr = getEdge(edge);
    final EdgeStrokeAction action = switch (tool) {
      SlitherTool.line => curr == EdgeState.line
          ? EdgeStrokeAction.eraseLine
          : EdgeStrokeAction.drawLine,
      SlitherTool.cross => switch (curr) {
          EdgeState.blank => EdgeStrokeAction.drawCross,
          EdgeState.cross => EdgeStrokeAction.eraseCross,
          EdgeState.line => EdgeStrokeAction.none,
        },
    };

    _strokeSnapshot = (List<EdgeState>.from(hEdges), List<EdgeState>.from(vEdges));
    _action = action;
    _lastEdge = edge;
    _strokeMutated = false;
    return _apply(edge);
  }

  bool continueStroke(EdgeRef edge) {
    if (_strokeSnapshot == null || edge == _lastEdge) return false;
    _lastEdge = edge;
    return _apply(edge);
  }

  void endStroke() {
    if (_strokeSnapshot == null) return;
    if (_strokeMutated) {
      _undoStack.add(_strokeSnapshot!);
      if (_undoStack.length > 200) _undoStack.removeAt(0);
      _redoStack.clear();
      _checkWin();
    }
    _clearStroke();
  }

  bool cancelStroke() {
    if (_strokeSnapshot == null) return false;
    final mutated = _strokeMutated;
    hEdges = _strokeSnapshot!.$1;
    vEdges = _strokeSnapshot!.$2;
    _clearStroke();
    return mutated;
  }

  void _clearStroke() {
    _strokeSnapshot = null;
    _action = EdgeStrokeAction.none;
    _lastEdge = null;
    _strokeMutated = false;
  }

  bool _apply(EdgeRef edge) {
    if (_action == EdgeStrokeAction.none) return false;
    final curr = getEdge(edge);
    EdgeState next = curr;
    switch (_action) {
      case EdgeStrokeAction.drawLine:
        next = EdgeState.line;
      case EdgeStrokeAction.eraseLine:
        if (curr == EdgeState.line) next = EdgeState.blank;
      case EdgeStrokeAction.drawCross:
        if (curr == EdgeState.blank) next = EdgeState.cross;
      case EdgeStrokeAction.eraseCross:
        if (curr == EdgeState.cross) next = EdgeState.blank;
      case EdgeStrokeAction.none:
        break;
    }
    if (next != curr) {
      _setEdge(edge, next);
      _strokeMutated = true;
      return true;
    }
    return false;
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    _redoStack.add((List<EdgeState>.from(hEdges), List<EdgeState>.from(vEdges)));
    final prev = _undoStack.removeLast();
    hEdges = prev.$1;
    vEdges = prev.$2;
    isWon = false;
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    _undoStack.add((List<EdgeState>.from(hEdges), List<EdgeState>.from(vEdges)));
    final next = _redoStack.removeLast();
    hEdges = next.$1;
    vEdges = next.$2;
    _checkWin();
    return true;
  }

  int cellLineCount(int r, int c) {
    var n = 0;
    if (hEdges[hIndex(r, c)] == EdgeState.line) n++;
    if (hEdges[hIndex(r + 1, c)] == EdgeState.line) n++;
    if (vEdges[vIndex(r, c)] == EdgeState.line) n++;
    if (vEdges[vIndex(r, c + 1)] == EdgeState.line) n++;
    return n;
  }

  int vertexDegree(int vr, int vc) {
    var d = 0;
    if (vc > 0 && hEdges[hIndex(vr, vc - 1)] == EdgeState.line) d++;
    if (vc < puzzle.cols && hEdges[hIndex(vr, vc)] == EdgeState.line) d++;
    if (vr > 0 && vEdges[vIndex(vr - 1, vc)] == EdgeState.line) d++;
    if (vr < puzzle.rows && vEdges[vIndex(vr, vc)] == EdgeState.line) d++;
    return d;
  }

  void _checkWin() {
    // 1. All clues must match exact line counts.
    for (var r = 0; r < puzzle.rows; r++) {
      for (var c = 0; c < puzzle.cols; c++) {
        final clue = puzzle.clues[r * puzzle.cols + c];
        if (clue >= 0 && cellLineCount(r, c) != clue) {
          isWon = false;
          return;
        }
      }
    }

    // 2. All drawn edges must form a single simple closed loop.
    final vRows = puzzle.rows + 1;
    final vCols = puzzle.cols + 1;
    var totalLines = 0;
    int? startVertex;

    for (var vr = 0; vr < vRows; vr++) {
      for (var vc = 0; vc < vCols; vc++) {
        final deg = vertexDegree(vr, vc);
        if (deg != 0 && deg != 2) {
          isWon = false;
          return;
        }
        if (deg == 2) {
          startVertex ??= vr * vCols + vc;
          totalLines++;
        }
      }
    }

    if (totalLines == 0 || startVertex == null) {
      isWon = false;
      return;
    }

    // Traverse from startVertex; visited count must equal total degree-2 vertices.
    final visited = <int>{startVertex};
    final stack = <int>[startVertex];
    while (stack.isNotEmpty) {
      final curr = stack.removeLast();
      final vr = curr ~/ vCols;
      final vc = curr % vCols;

      if (vc > 0 && hEdges[hIndex(vr, vc - 1)] == EdgeState.line) {
        final nxt = vr * vCols + (vc - 1);
        if (visited.add(nxt)) stack.add(nxt);
      }
      if (vc < puzzle.cols && hEdges[hIndex(vr, vc)] == EdgeState.line) {
        final nxt = vr * vCols + (vc + 1);
        if (visited.add(nxt)) stack.add(nxt);
      }
      if (vr > 0 && vEdges[vIndex(vr - 1, vc)] == EdgeState.line) {
        final nxt = (vr - 1) * vCols + vc;
        if (visited.add(nxt)) stack.add(nxt);
      }
      if (vr < puzzle.rows && vEdges[vIndex(vr, vc)] == EdgeState.line) {
        final nxt = (vr + 1) * vCols + vc;
        if (visited.add(nxt)) stack.add(nxt);
      }
    }

    isWon = visited.length == totalLines;
  }
}

Future<SlitherlinkPuzzle> generateSlitherlinkAsync(
  SlitherlinkConfig config, {
  int? seed,
}) {
  return Isolate.run(() => generateSlitherlinkSync(config, seed: seed));
}

SlitherlinkPuzzle generateSlitherlinkSync(
  SlitherlinkConfig config, {
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

  // 1. Build a simply-connected region with no pinch vertices -> single closed loop!
  final inside = List<bool>.filled(rows * cols, false);
  final startR = rng.nextInt(rows);
  final startC = rng.nextInt(cols);
  inside[startR * cols + startC] = true;

  bool hasPinch(List<bool> grid) {
    for (var r = 0; r < rows - 1; r++) {
      for (var c = 0; c < cols - 1; c++) {
        final a = grid[r * cols + c];
        final b = grid[r * cols + c + 1];
        final d = grid[(r + 1) * cols + c];
        final e = grid[(r + 1) * cols + c + 1];
        if (a == e && b == d && a != b) return true;
      }
    }
    return false;
  }

  bool outsideConnected(List<bool> grid) {
    // Add virtual border around grid -> every outside cell must reach border!
    final vis = List<bool>.filled(rows * cols, false);
    final q = <int>[];
    var totalOutside = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final idx = r * cols + c;
        if (!grid[idx]) {
          totalOutside++;
          if (r == 0 || r == rows - 1 || c == 0 || c == cols - 1) {
            if (!vis[idx]) {
              vis[idx] = true;
              q.add(idx);
            }
          }
        }
      }
    }
    var head = 0;
    while (head < q.length) {
      final curr = q[head++];
      final cr = curr ~/ cols;
      final cc = curr % cols;
      for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
        final nr = cr + dr;
        final nc = cc + dc;
        if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) continue;
        final ni = nr * cols + nc;
        if (!grid[ni] && !vis[ni]) {
          vis[ni] = true;
          q.add(ni);
        }
      }
    }
    return q.length == totalOutside;
  }

  final targetSize = (rows * cols * (0.42 + rng.nextDouble() * 0.16)).round();
  var count = 1;
  for (var iter = 0; iter < rows * cols * 8 && count < targetSize; iter++) {
    final frontier = <int>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final idx = r * cols + c;
        if (inside[idx]) continue;
        var adjInside = 0;
        for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
          final nr = r + dr;
          final nc = c + dc;
          if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
            if (inside[nr * cols + nc]) adjInside++;
          }
        }
        if (adjInside > 0) frontier.add(idx);
      }
    }
    if (frontier.isEmpty) break;
    final pick = frontier[rng.nextInt(frontier.length)];
    inside[pick] = true;
    if (hasPinch(inside) || !outsideConnected(inside)) {
      inside[pick] = false;
    } else {
      count++;
    }
  }

  // 2. Compute exact clues from the loop boundary.
  final clues = List<int>.filled(rows * cols, 0);
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      final me = inside[r * cols + c];
      var edges = 0;
      if ((r == 0 ? false : inside[(r - 1) * cols + c]) != me) edges++;
      if ((r == rows - 1 ? false : inside[(r + 1) * cols + c]) != me) edges++;
      if ((c == 0 ? false : inside[r * cols + c - 1]) != me) edges++;
      if ((c == cols - 1 ? false : inside[r * cols + c + 1]) != me) edges++;
      clues[r * cols + c] = edges;
    }
  }

  // 3. Prune redundant clues while keeping the board 100% logically solvable.
  final order = List<int>.generate(rows * cols, (i) => i)..shuffle(rng);
  for (final idx in order) {
    final saved = clues[idx];
    clues[idx] = -1;
    if (!_isSlitherlinkLogicallySolvable(rows, cols, clues)) {
      clues[idx] = saved;
    }
  }

  return SlitherlinkPuzzle(rows: rows, cols: cols, clues: clues);
}

bool _isSlitherlinkLogicallySolvable(int rows, int cols, List<int> clues) {
  // 0 = unknown, 1 = line, 2 = cross
  final h = List<int>.filled((rows + 1) * cols, 0);
  final v = List<int>.filled(rows * (cols + 1), 0);
  final totalEdges = h.length + v.length;
  var decided = 0;

  bool setH(int r, int c, int val) {
    final i = r * cols + c;
    if (h[i] == val) return false;
    if (h[i] != 0) return false;
    h[i] = val;
    decided++;
    return true;
  }

  bool setV(int r, int c, int val) {
    final i = r * (cols + 1) + c;
    if (v[i] == val) return false;
    if (v[i] != 0) return false;
    v[i] = val;
    decided++;
    return true;
  }

  var progressed = true;
  while (progressed && decided < totalEdges) {
    progressed = false;

    // Rule 1: Cell clue propagation
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final clue = clues[r * cols + c];
        if (clue < 0) continue;

        final vals = [
          h[r * cols + c],
          h[(r + 1) * cols + c],
          v[r * (cols + 1) + c],
          v[r * (cols + 1) + c + 1],
        ];
        var lines = 0;
        var unk = 0;
        for (final x in vals) {
          if (x == 1) lines++;
          if (x == 0) unk++;
        }
        if (unk == 0) continue;

        if (lines == clue) {
          if (setH(r, c, 2)) progressed = true;
          if (setH(r + 1, c, 2)) progressed = true;
          if (setV(r, c, 2)) progressed = true;
          if (setV(r, c + 1, 2)) progressed = true;
        } else if (lines + unk == clue) {
          if (setH(r, c, 1)) progressed = true;
          if (setH(r + 1, c, 1)) progressed = true;
          if (setV(r, c, 1)) progressed = true;
          if (setV(r, c + 1, 1)) progressed = true;
        }
      }
    }

    // Rule 2: Vertex degree rules (0 or 2 only, no dead ends, no branches)
    for (var vr = 0; vr <= rows; vr++) {
      for (var vc = 0; vc <= cols; vc++) {
        var lines = 0;
        var unk = 0;
        final inc = <(bool, int, int)>[];
        if (vc > 0) inc.add((true, vr, vc - 1));
        if (vc < cols) inc.add((true, vr, vc));
        if (vr > 0) inc.add((false, vr - 1, vc));
        if (vr < rows) inc.add((false, vr, vc));

        for (final (isH, er, ec) in inc) {
          final val = isH ? h[er * cols + ec] : v[er * (cols + 1) + ec];
          if (val == 1) lines++;
          if (val == 0) unk++;
        }
        if (unk == 0) continue;

        if (lines == 2) {
          for (final (isH, er, ec) in inc) {
            if (isH ? setH(er, ec, 2) : setV(er, ec, 2)) progressed = true;
          }
        } else if (lines == 1 && unk == 1) {
          for (final (isH, er, ec) in inc) {
            if (isH ? setH(er, ec, 1) : setV(er, ec, 1)) progressed = true;
          }
        } else if (lines == 0 && unk == 1) {
          for (final (isH, er, ec) in inc) {
            if (isH ? setH(er, ec, 2) : setV(er, ec, 2)) progressed = true;
          }
        }
      }
    }
  }

  return decided == totalEdges;
}
