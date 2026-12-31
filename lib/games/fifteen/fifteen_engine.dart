import 'dart:math';

class FifteenConfig {
  const FifteenConfig({
    required this.id,
    required this.label,
    required this.size,
  });

  final String id;
  final String label;
  final int size;

  static const s3 = FifteenConfig(id: '3x3', label: '8 数码', size: 3);
  static const s4 = FifteenConfig(id: '4x4', label: '15 数码', size: 4);
  static const s5 = FifteenConfig(id: '5x5', label: '24 数码', size: 5);

  static const presets = <FifteenConfig>[s3, s4, s5];

  String get recordKey => 'fifteen_$id';
  String get sizeText => '$size×$size';
  String get displayBadge => '$label · $sizeText';
}

class FifteenGameState {
  FifteenGameState({required this.size, required this.tiles});

  /// Generates a 100% solvable shuffled board by performing valid random slides
  /// from the solved state.
  factory FifteenGameState.generate(int size, {int? seed}) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final total = size * size;
    final tiles = List<int>.generate(total, (i) => i == total - 1 ? 0 : i + 1);
    var blank = total - 1;
    var lastBlank = -1;

    final steps = size * size * 18;
    for (var s = 0; s < steps; s++) {
      final br = blank ~/ size;
      final bc = blank % size;
      final neighbors = <int>[];
      if (br > 0) neighbors.add((br - 1) * size + bc);
      if (br < size - 1) neighbors.add((br + 1) * size + bc);
      if (bc > 0) neighbors.add(br * size + (bc - 1));
      if (bc < size - 1) neighbors.add(br * size + (bc + 1));
      neighbors.remove(lastBlank);
      final pick = neighbors[rng.nextInt(neighbors.length)];
      tiles[blank] = tiles[pick];
      tiles[pick] = 0;
      lastBlank = blank;
      blank = pick;
    }

    final state = FifteenGameState(size: size, tiles: tiles);
    if (state.isWon) {
      // Ensure never trivially solved
      state.tapTile(size * size - 2);
      state.moves = 0;
    }
    assert(state.isSolvable);
    return state;
  }

  /// Counts the number of inversion pairs among non-zero tiles.
  static int countInversions(List<int> tiles) {
    var inversions = 0;
    for (var i = 0; i < tiles.length; i++) {
      final a = tiles[i];
      if (a == 0) continue;
      for (var j = i + 1; j < tiles.length; j++) {
        final b = tiles[j];
        if (b != 0 && a > b) inversions++;
      }
    }
    return inversions;
  }

  /// Solvability check using inversion parity and blank row offset:
  /// - Odd width N: solvable iff inversion count is even.
  /// - Even width N: solvable iff (inversions + blank distance from bottom row)
  ///   is even (equivalently inversions + 1-indexed row from bottom is odd).
  static bool checkSolvable(List<int> tiles, int size) {
    if (tiles.length != size * size) return false;
    final blank = tiles.indexOf(0);
    if (blank < 0) return false;
    final inv = countInversions(tiles);
    if (size.isOdd) return inv.isEven;
    final blankRow = blank ~/ size;
    final blankDistFromBottom = size - 1 - blankRow;
    return (inv + blankDistFromBottom).isEven;
  }

  final int size;
  final List<int> tiles; // 0 = blank
  int moves = 0;

  int get blankIndex => tiles.indexOf(0);

  bool get isSolvable => checkSolvable(tiles, size);

  bool get isWon {
    for (var i = 0; i < tiles.length - 1; i++) {
      if (tiles[i] != i + 1) return false;
    }
    return tiles.last == 0;
  }

  /// Tapping any tile in the same row or column as the blank slides the entire
  /// contiguous line of tiles toward the blank in one smooth action!
  bool tapTile(int index) {
    if (isWon || index < 0 || index >= tiles.length) return false;
    final blank = blankIndex;
    if (index == blank) return false;

    final tr = index ~/ size;
    final tc = index % size;
    final br = blank ~/ size;
    final bc = blank % size;

    if (tr == br) {
      final step = tc < bc ? -1 : 1;
      var c = bc;
      while (c != tc) {
        tiles[br * size + c] = tiles[br * size + (c + step)];
        c += step;
      }
      tiles[tr * size + tc] = 0;
      moves++;
      return true;
    } else if (tc == bc) {
      final step = tr < br ? -1 : 1;
      var r = br;
      while (r != tr) {
        tiles[r * size + bc] = tiles[(r + step) * size + bc];
        r += step;
      }
      tiles[tr * size + tc] = 0;
      moves++;
      return true;
    }
    return false;
  }

  /// Directional swipe: moves a tile INTO the blank along (dr, dc).
  bool swipe(int dr, int dc) {
    final blank = blankIndex;
    final sr = blank ~/ size - dr;
    final sc = blank % size - dc;
    if (sr < 0 || sr >= size || sc < 0 || sc >= size) return false;
    return tapTile(sr * size + sc);
  }
}
