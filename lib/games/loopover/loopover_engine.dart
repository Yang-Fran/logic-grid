import 'dart:math';

class LoopoverConfig {
  const LoopoverConfig({
    required this.id,
    required this.label,
    required this.size,
  });

  final String id;
  final String label;
  final int size;

  static const s3 = LoopoverConfig(id: '3x3', label: '热身', size: 3);
  static const s4 = LoopoverConfig(id: '4x4', label: '经典', size: 4);
  static const s5 = LoopoverConfig(id: '5x5', label: '进阶', size: 5);

  static const presets = <LoopoverConfig>[s3, s4, s5];

  String get recordKey => 'loopover_$id';
  String get sizeText => '$size×$size';
  String get displayBadge => '$label · $sizeText';
}

class LoopoverGameState {
  LoopoverGameState({required this.size, required this.tiles});

  /// Guaranteed solvable torus shuffle via random row/column cyclic shifts.
  factory LoopoverGameState.generate(int size, {int? seed}) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final tiles = List<int>.generate(size * size, (i) => i + 1);
    final state = LoopoverGameState(size: size, tiles: tiles);
    final shuffles = size * 10;
    for (var i = 0; i < shuffles; i++) {
      if (rng.nextBool()) {
        state.shiftRow(rng.nextInt(size), rng.nextBool() ? 1 : -1, countMove: false);
      } else {
        state.shiftCol(rng.nextInt(size), rng.nextBool() ? 1 : -1, countMove: false);
      }
    }
    if (state.isWon) {
      state.shiftRow(0, 1, countMove: false);
      state.shiftCol(0, 1, countMove: false);
    }
    return state;
  }

  final int size;
  final List<int> tiles;
  int moves = 0;

  bool get isWon {
    for (var i = 0; i < tiles.length; i++) {
      if (tiles[i] != i + 1) return false;
    }
    return true;
  }

  void shiftRow(int r, int delta, {bool countMove = true}) {
    if (r < 0 || r >= size || delta == 0) return;
    final step = delta > 0 ? 1 : -1;
    if (step > 0) {
      final last = tiles[r * size + size - 1];
      for (var c = size - 1; c > 0; c--) {
        tiles[r * size + c] = tiles[r * size + c - 1];
      }
      tiles[r * size] = last;
    } else {
      final first = tiles[r * size];
      for (var c = 0; c < size - 1; c++) {
        tiles[r * size + c] = tiles[r * size + c + 1];
      }
      tiles[r * size + size - 1] = first;
    }
    if (countMove) moves++;
  }

  void shiftCol(int c, int delta, {bool countMove = true}) {
    if (c < 0 || c >= size || delta == 0) return;
    final step = delta > 0 ? 1 : -1;
    if (step > 0) {
      final last = tiles[(size - 1) * size + c];
      for (var r = size - 1; r > 0; r--) {
        tiles[r * size + c] = tiles[(r - 1) * size + c];
      }
      tiles[c] = last;
    } else {
      final first = tiles[c];
      for (var r = 0; r < size - 1; r++) {
        tiles[r * size + c] = tiles[(r + 1) * size + c];
      }
      tiles[(size - 1) * size + c] = first;
    }
    if (countMove) moves++;
  }
}
