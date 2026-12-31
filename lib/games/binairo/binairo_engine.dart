import 'dart:isolate';
import 'dart:math';

class BinairoConfig {
  const BinairoConfig({
    required this.id,
    required this.label,
    required this.size,
  });

  final String id;
  final String label;
  final int size;

  static const s6 = BinairoConfig(id: '6x6', label: '入门', size: 6);
  static const s8 = BinairoConfig(id: '8x8', label: '经典', size: 8);
  static const s10 = BinairoConfig(id: '10x10', label: '进阶', size: 10);

  static const presets = <BinairoConfig>[s6, s8, s10];

  String get recordKey => 'binairo_$id';
  String get sizeText => '$size×$size';
  String get displayBadge => '$label · $sizeText';
}

class BinairoPuzzle {
  const BinairoPuzzle({
    required this.size,
    required this.givens, // -1 = empty, 0 = dark, 1 = accent
    required this.solution,
  });

  final int size;
  final List<int> givens;
  final List<int> solution;
}

class BinairoGameState {
  BinairoGameState(this.puzzle)
      : cells = List<int>.from(puzzle.givens);

  final BinairoPuzzle puzzle;
  List<int> cells; // -1 = blank, 0 = dark, 1 = accent
  final List<List<int>> _undo = [];
  bool isWon = false;

  int get size => puzzle.size;
  bool get canUndo => _undo.isNotEmpty;
  bool isGiven(int idx) => puzzle.givens[idx] != -1;

  bool get hasPlayerMarks {
    for (var i = 0; i < cells.length; i++) {
      if (!isGiven(i) && cells[i] != -1) return true;
    }
    return false;
  }

  bool tapCell(int idx) {
    if (isWon || idx < 0 || idx >= cells.length || isGiven(idx)) return false;
    _undo.add(List<int>.from(cells));
    if (_undo.length > 200) _undo.removeAt(0);
    cells[idx] = switch (cells[idx]) {
      -1 => 0,
      0 => 1,
      _ => -1,
    };
    _checkWin();
    return true;
  }

  bool undo() {
    if (_undo.isEmpty) return false;
    cells = _undo.removeLast();
    isWon = false;
    return true;
  }

  bool clearMarks() {
    if (!hasPlayerMarks) return false;
    _undo.add(List<int>.from(cells));
    for (var i = 0; i < cells.length; i++) {
      if (!isGiven(i)) cells[i] = -1;
    }
    isWon = false;
    return true;
  }

  bool isRowInvalid(int r) {
    var c0 = 0;
    var c1 = 0;
    final half = size ~/ 2;
    for (var c = 0; c < size; c++) {
      final v = cells[r * size + c];
      if (v == 0) c0++;
      if (v == 1) c1++;
      if (c >= 2 &&
          v != -1 &&
          v == cells[r * size + c - 1] &&
          v == cells[r * size + c - 2]) {
        return true;
      }
    }
    return c0 > half || c1 > half;
  }

  bool isColInvalid(int c) {
    var c0 = 0;
    var c1 = 0;
    final half = size ~/ 2;
    for (var r = 0; r < size; r++) {
      final v = cells[r * size + c];
      if (v == 0) c0++;
      if (v == 1) c1++;
      if (r >= 2 &&
          v != -1 &&
          v == cells[(r - 1) * size + c] &&
          v == cells[(r - 2) * size + c]) {
        return true;
      }
    }
    return c0 > half || c1 > half;
  }

  void _checkWin() {
    for (final v in cells) {
      if (v == -1) return;
    }
    for (var i = 0; i < size; i++) {
      if (isRowInvalid(i) || isColInvalid(i)) return;
    }
    isWon = true;
  }
}

Future<BinairoPuzzle> generateBinairoAsync(BinairoConfig config, {int? seed}) {
  return Isolate.run(() => generateBinairoSync(config, seed: seed));
}

BinairoPuzzle generateBinairoSync(BinairoConfig config, {int? seed}) {
  final n = config.size;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final sol = _generateCompleteBoard(n, rng);

  // Greedily remove cells while keeping the board 100% logically solvable
  final givens = List<int>.from(sol);
  final order = List<int>.generate(n * n, (i) => i)..shuffle(rng);

  for (final idx in order) {
    final saved = givens[idx];
    givens[idx] = -1;
    if (!_canSolveByLogic(n, givens)) {
      givens[idx] = saved;
    }
  }

  return BinairoPuzzle(size: n, givens: givens, solution: sol);
}

List<int> _generateCompleteBoard(int n, Random rng) {
  final half = n ~/ 2;
  final grid = List<int>.filled(n * n, -1);

  bool validAt(int r, int c, int v) {
    if (c >= 2 && grid[r * n + c - 1] == v && grid[r * n + c - 2] == v) {
      return false;
    }
    if (r >= 2 && grid[(r - 1) * n + c] == v && grid[(r - 2) * n + c] == v) {
      return false;
    }
    var rc = 0;
    for (var x = 0; x < c; x++) {
      if (grid[r * n + x] == v) rc++;
    }
    if (rc >= half) return false;
    var cc = 0;
    for (var y = 0; y < r; y++) {
      if (grid[y * n + c] == v) cc++;
    }
    if (cc >= half) return false;
    return true;
  }

  bool solve(int pos) {
    if (pos == n * n) return true;
    final r = pos ~/ n;
    final c = pos % n;
    final first = rng.nextBool() ? 0 : 1;
    for (final v in [first, 1 - first]) {
      if (validAt(r, c, v)) {
        grid[pos] = v;
        if (solve(pos + 1)) return true;
        grid[pos] = -1;
      }
    }
    return false;
  }

  solve(0);
  return grid;
}

bool _canSolveByLogic(int n, List<int> start) {
  final g = List<int>.from(start);
  final half = n ~/ 2;
  var progressed = true;

  bool deduceLine(List<int> idxs) {
    var changed = false;
    // 1. Pair & sandwich rules
    for (var i = 0; i < n; i++) {
      if (g[idxs[i]] != -1) continue;
      if (i >= 2 &&
          g[idxs[i - 1]] != -1 &&
          g[idxs[i - 1]] == g[idxs[i - 2]]) {
        g[idxs[i]] = 1 - g[idxs[i - 1]];
        changed = true;
      } else if (i + 2 < n &&
          g[idxs[i + 1]] != -1 &&
          g[idxs[i + 1]] == g[idxs[i + 2]]) {
        g[idxs[i]] = 1 - g[idxs[i + 1]];
        changed = true;
      } else if (i >= 1 &&
          i + 1 < n &&
          g[idxs[i - 1]] != -1 &&
          g[idxs[i - 1]] == g[idxs[i + 1]]) {
        g[idxs[i]] = 1 - g[idxs[i - 1]];
        changed = true;
      }
    }
    // 2. Half-count completion
    var c0 = 0;
    var c1 = 0;
    for (final idx in idxs) {
      if (g[idx] == 0) c0++;
      if (g[idx] == 1) c1++;
    }
    if (c0 == half) {
      for (final idx in idxs) {
        if (g[idx] == -1) {
          g[idx] = 1;
          changed = true;
        }
      }
    } else if (c1 == half) {
      for (final idx in idxs) {
        if (g[idx] == -1) {
          g[idx] = 0;
          changed = true;
        }
      }
    }
    return changed;
  }

  while (progressed) {
    progressed = false;
    for (var r = 0; r < n; r++) {
      if (deduceLine([for (var c = 0; c < n; c++) r * n + c])) {
        progressed = true;
      }
    }
    for (var c = 0; c < n; c++) {
      if (deduceLine([for (var r = 0; r < n; r++) r * n + c])) {
        progressed = true;
      }
    }
  }

  for (final v in g) {
    if (v == -1) return false;
  }
  return true;
}
