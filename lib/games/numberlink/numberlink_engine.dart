import 'dart:math';

class NumberlinkConfig {
  const NumberlinkConfig({
    required this.id,
    required this.label,
    required this.size,
  });

  final String id;
  final String label;
  final int size;

  static const s5 = NumberlinkConfig(id: '5x5', label: '入门', size: 5);
  static const s6 = NumberlinkConfig(id: '6x6', label: '经典', size: 6);
  static const s7 = NumberlinkConfig(id: '7x7', label: '进阶', size: 7);
  static const s8 = NumberlinkConfig(id: '8x8', label: '挑战', size: 8);

  static const presets = <NumberlinkConfig>[s5, s6, s7, s8];

  String get recordKey => 'numberlink_$id';
  String get sizeText => '$size×$size';
  String get displayBadge => '$label · $sizeText';
}

class NumberlinkPuzzle {
  const NumberlinkPuzzle({
    required this.size,
    required this.endpoints, // colorId -> (startIdx, endIdx)
  });

  final int size;
  final Map<int, (int, int)> endpoints;

  int get pairCount => endpoints.length;

  int? endpointColorAt(int idx) {
    for (final entry in endpoints.entries) {
      if (entry.value.$1 == idx || entry.value.$2 == idx) return entry.key;
    }
    return null;
  }
}

class NumberlinkGameState {
  NumberlinkGameState(this.puzzle)
      : paths = {for (final k in puzzle.endpoints.keys) k: <int>[]};

  final NumberlinkPuzzle puzzle;
  final Map<int, List<int>> paths;
  int? activeColor;
  bool isWon = false;

  int get size => puzzle.size;
  int get totalCells => size * size;

  bool get hasAnyPath {
    for (final p in paths.values) {
      if (p.length >= 2) return true;
    }
    return false;
  }

  int? colorAtCell(int idx) {
    final ep = puzzle.endpointColorAt(idx);
    if (ep != null) return ep;
    for (final entry in paths.entries) {
      if (entry.value.contains(idx)) return entry.key;
    }
    return null;
  }

  bool isColorConnected(int color) {
    final path = paths[color];
    final ep = puzzle.endpoints[color];
    if (path == null || ep == null || path.length < 2) return false;
    return (path.first == ep.$1 && path.last == ep.$2) ||
        (path.first == ep.$2 && path.last == ep.$1);
  }

  int get connectedCount {
    var cnt = 0;
    for (final c in puzzle.endpoints.keys) {
      if (isColorConnected(c)) cnt++;
    }
    return cnt;
  }

  int get coveredCount {
    final covered = <int>{};
    for (final ep in puzzle.endpoints.values) {
      covered.add(ep.$1);
      covered.add(ep.$2);
    }
    for (final p in paths.values) {
      covered.addAll(p);
    }
    return covered.length;
  }

  bool beginAt(int idx) {
    if (isWon || idx < 0 || idx >= totalCells) return false;
    final epColor = puzzle.endpointColorAt(idx);
    if (epColor != null) {
      activeColor = epColor;
      paths[epColor] = [idx];
      return true;
    }
    for (final entry in paths.entries) {
      final pos = entry.value.indexOf(idx);
      if (pos != -1) {
        activeColor = entry.key;
        entry.value.removeRange(pos + 1, entry.value.length);
        return true;
      }
    }
    return false;
  }

  bool stepTo(int idx) {
    final color = activeColor;
    if (isWon || color == null || idx < 0 || idx >= totalCells) return false;
    final path = paths[color]!;
    if (path.isEmpty || path.last == idx) return false;

    final prev = path.last;
    final dr = (idx ~/ size - prev ~/ size).abs();
    final dc = (idx % size - prev % size).abs();
    if (dr + dc != 1) return false;

    // Backtrack if stepping onto own path
    final selfPos = path.indexOf(idx);
    if (selfPos != -1) {
      path.removeRange(selfPos + 1, path.length);
      return true;
    }

    // Cannot pass through another color's endpoint
    final epColor = puzzle.endpointColorAt(idx);
    if (epColor != null && epColor != color) return false;

    // Already finished this color at its other endpoint? Don't extend further
    final ep = puzzle.endpoints[color]!;
    if (path.length >= 2 && (prev == ep.$1 || prev == ep.$2)) {
      return false;
    }

    // Cut any other color's path that occupies [idx]
    for (final entry in paths.entries) {
      if (entry.key == color) continue;
      final cut = entry.value.indexOf(idx);
      if (cut != -1) {
        entry.value.removeRange(cut, entry.value.length);
      }
    }

    path.add(idx);
    _checkWin();
    return true;
  }

  void endDrag() {
    activeColor = null;
  }

  void clearAll() {
    for (final k in paths.keys) {
      paths[k] = <int>[];
    }
    activeColor = null;
    isWon = false;
  }

  void _checkWin() {
    if (connectedCount == puzzle.pairCount && coveredCount == totalCells) {
      isWon = true;
    }
  }
}

/// Generates a 100% solvable full-cover Numberlink puzzle by partitioning a
/// randomized Hamiltonian path (with local backbite mixing) into K segments.
NumberlinkPuzzle generateNumberlinkPuzzle(int size, {int? seed}) {
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final total = size * size;

  // Start with a simple serpentine Hamiltonian path covering 0..total-1
  final path = <int>[];
  for (var r = 0; r < size; r++) {
    if (r.isEven) {
      for (var c = 0; c < size; c++) {
        path.add(r * size + c);
      }
    } else {
      for (var c = size - 1; c >= 0; c--) {
        path.add(r * size + c);
      }
    }
  }

  bool adj(int a, int b) {
    final dr = (a ~/ size - b ~/ size).abs();
    final dc = (a % size - b % size).abs();
    return dr + dc == 1;
  }

  // Backbite MCMC moves thoroughly randomize the Hamiltonian path while
  // preserving 100% grid coverage!
  final iterations = total * 25;
  for (var it = 0; it < iterations; it++) {
    final reverseEnd = rng.nextBool();
    if (reverseEnd) {
      final tail = path.last;
      final candidates = <int>[];
      for (var i = 0; i < total - 2; i++) {
        if (adj(tail, path[i])) candidates.add(i);
      }
      if (candidates.isNotEmpty) {
        final cut = candidates[rng.nextInt(candidates.length)];
        // Reverse suffix path[cut+1 .. total-1]
        var l = cut + 1;
        var r = total - 1;
        while (l < r) {
          final tmp = path[l];
          path[l] = path[r];
          path[r] = tmp;
          l++;
          r--;
        }
      }
    } else {
      final head = path.first;
      final candidates = <int>[];
      for (var i = 2; i < total; i++) {
        if (adj(head, path[i])) candidates.add(i);
      }
      if (candidates.isNotEmpty) {
        final cut = candidates[rng.nextInt(candidates.length)];
        var l = 0;
        var r = cut - 1;
        while (l < r) {
          final tmp = path[l];
          path[l] = path[r];
          path[r] = tmp;
          l++;
          r--;
        }
      }
    }
  }

  // Slice the Hamiltonian path into non-trivial segments (length >= 3)
  final targetPairs = size <= 5
      ? 4
      : size == 6
          ? 5
          : size == 7
              ? 6
              : 7;

  final endpoints = <int, (int, int)>{};
  var cursor = 0;
  var color = 0;
  while (cursor < total) {
    final remainingPairs = max(1, targetPairs - color);
    final remainingCells = total - cursor;
    if (remainingPairs == 1 || remainingCells <= 5) {
      endpoints[color] = (path[cursor], path[total - 1]);
      break;
    }
    final avg = remainingCells ~/ remainingPairs;
    final minLen = 3;
    final maxLen = max(minLen, min(remainingCells - 3 * (remainingPairs - 1), avg + 3));
    final segLen = minLen + rng.nextInt(maxLen - minLen + 1);
    endpoints[color] = (path[cursor], path[cursor + segLen - 1]);
    cursor += segLen;
    color++;
  }

  return NumberlinkPuzzle(size: size, endpoints: endpoints);
}
