import 'dart:isolate';
import 'dart:math';

class SudokuConfig {
  const SudokuConfig({
    required this.id,
    required this.label,
    required this.targetGivens,
  });

  final String id;
  final String label;
  final int targetGivens;

  static const easy =
      SudokuConfig(id: 'easy', label: '入门', targetGivens: 42);
  static const medium =
      SudokuConfig(id: 'medium', label: '标准', targetGivens: 34);
  static const hard =
      SudokuConfig(id: 'hard', label: '困难', targetGivens: 28);

  static const presets = <SudokuConfig>[easy, medium, hard];

  String get recordKey => 'sudoku_$id';
  String get displayBadge => '$label · 9×9';
}

class SudokuPuzzle {
  const SudokuPuzzle({
    required this.givens, // 0 = empty, 1..9 = fixed digit
    required this.solution,
  });

  final List<int> givens;
  final List<int> solution;
}

class SudokuGameState {
  SudokuGameState(this.puzzle)
      : cells = List<int>.from(puzzle.givens),
        notes = List<Set<int>>.generate(81, (_) => <int>{});

  final SudokuPuzzle puzzle;
  List<int> cells;
  List<Set<int>> notes;
  final List<(List<int>, List<Set<int>>)> _undo = [];
  bool isWon = false;

  bool get canUndo => _undo.isNotEmpty;
  bool isGiven(int idx) => puzzle.givens[idx] != 0;

  bool get hasPlayerMarks {
    for (var i = 0; i < 81; i++) {
      if (!isGiven(i) && (cells[i] != 0 || notes[i].isNotEmpty)) return true;
    }
    return false;
  }

  void _pushUndo() {
    _undo.add((
      List<int>.from(cells),
      [for (final s in notes) Set<int>.from(s)],
    ));
    if (_undo.length > 200) _undo.removeAt(0);
  }

  bool inputDigit(int idx, int digit, {required bool noteMode}) {
    if (isWon || idx < 0 || idx >= 81 || isGiven(idx)) return false;
    _pushUndo();
    if (noteMode) {
      if (cells[idx] != 0) cells[idx] = 0;
      if (!notes[idx].add(digit)) {
        notes[idx].remove(digit);
      }
    } else {
      cells[idx] = cells[idx] == digit ? 0 : digit;
      notes[idx].clear();
      // Auto-clean matching note in peers when placing a digit
      if (cells[idx] != 0) {
        final r = idx ~/ 9;
        final c = idx % 9;
        final br = (r ~/ 3) * 3;
        final bc = (c ~/ 3) * 3;
        for (var i = 0; i < 9; i++) {
          notes[r * 9 + i].remove(digit);
          notes[i * 9 + c].remove(digit);
          notes[(br + i ~/ 3) * 9 + (bc + i % 3)].remove(digit);
        }
      }
    }
    _checkWin();
    return true;
  }

  bool eraseCell(int idx) {
    if (isWon || idx < 0 || idx >= 81 || isGiven(idx)) return false;
    if (cells[idx] == 0 && notes[idx].isEmpty) return false;
    _pushUndo();
    cells[idx] = 0;
    notes[idx].clear();
    return true;
  }

  bool undo() {
    if (_undo.isEmpty) return false;
    final snap = _undo.removeLast();
    cells = snap.$1;
    notes = snap.$2;
    isWon = false;
    return true;
  }

  bool clearMarks() {
    if (!hasPlayerMarks) return false;
    _pushUndo();
    for (var i = 0; i < 81; i++) {
      if (!isGiven(i)) {
        cells[i] = 0;
        notes[i].clear();
      }
    }
    isWon = false;
    return true;
  }

  bool hasConflict(int idx) {
    final v = cells[idx];
    if (v == 0) return false;
    final r = idx ~/ 9;
    final c = idx % 9;
    for (var i = 0; i < 9; i++) {
      if (i != c && cells[r * 9 + i] == v) return true;
      if (i != r && cells[i * 9 + c] == v) return true;
    }
    final br = (r ~/ 3) * 3;
    final bc = (c ~/ 3) * 3;
    for (var dr = 0; dr < 3; dr++) {
      for (var dc = 0; dc < 3; dc++) {
        final j = (br + dr) * 9 + (bc + dc);
        if (j != idx && cells[j] == v) return true;
      }
    }
    return false;
  }

  int countDigit(int d) {
    var cnt = 0;
    for (final v in cells) {
      if (v == d) cnt++;
    }
    return cnt;
  }

  void _checkWin() {
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0 || hasConflict(i)) return;
    }
    isWon = true;
  }
}

Future<SudokuPuzzle> generateSudokuAsync(SudokuConfig config, {int? seed}) {
  return Isolate.run(() => generateSudokuSync(config, seed: seed));
}

SudokuPuzzle generateSudokuSync(SudokuConfig config, {int? seed}) {
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final sol = List<int>.filled(81, 0);
  _fillBoard(sol, rng);

  final givens = List<int>.from(sol);
  final positions = List<int>.generate(81, (i) => i)..shuffle(rng);
  var remaining = 81;

  for (final idx in positions) {
    if (remaining <= config.targetGivens) break;
    final saved = givens[idx];
    givens[idx] = 0;
    if (_countSolutions(List<int>.from(givens), 2) == 1) {
      remaining--;
    } else {
      givens[idx] = saved;
    }
  }

  return SudokuPuzzle(givens: givens, solution: sol);
}

bool _isValidPlace(List<int> b, int idx, int d) {
  final r = idx ~/ 9;
  final c = idx % 9;
  for (var i = 0; i < 9; i++) {
    if (b[r * 9 + i] == d || b[i * 9 + c] == d) return false;
  }
  final br = (r ~/ 3) * 3;
  final bc = (c ~/ 3) * 3;
  for (var dr = 0; dr < 3; dr++) {
    for (var dc = 0; dc < 3; dc++) {
      if (b[(br + dr) * 9 + (bc + dc)] == d) return false;
    }
  }
  return true;
}

bool _fillBoard(List<int> b, Random rng) {
  final empty = b.indexOf(0);
  if (empty == -1) return true;
  final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(rng);
  for (final d in digits) {
    if (_isValidPlace(b, empty, d)) {
      b[empty] = d;
      if (_fillBoard(b, rng)) return true;
      b[empty] = 0;
    }
  }
  return false;
}

int _countSolutions(List<int> b, int limit) {
  // MRV heuristic: pick empty cell with fewest valid candidates for speed
  var bestIdx = -1;
  var bestCount = 10;
  var bestMask = 0;

  for (var i = 0; i < 81; i++) {
    if (b[i] != 0) continue;
    var mask = 0;
    var cnt = 0;
    for (var d = 1; d <= 9; d++) {
      if (_isValidPlace(b, i, d)) {
        mask |= (1 << d);
        cnt++;
      }
    }
    if (cnt == 0) return 0;
    if (cnt < bestCount) {
      bestCount = cnt;
      bestIdx = i;
      bestMask = mask;
      if (cnt == 1) break;
    }
  }

  if (bestIdx == -1) return 1;

  var found = 0;
  for (var d = 1; d <= 9; d++) {
    if ((bestMask & (1 << d)) == 0) continue;
    b[bestIdx] = d;
    found += _countSolutions(b, limit - found);
    b[bestIdx] = 0;
    if (found >= limit) return found;
  }
  return found;
}
