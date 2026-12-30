import 'dart:math';

enum NetVariant {
  classic('经典边界', '旋转方格管道，将所有终端无环路地连入中心电源'),
  wrap('环面穿边', '管道可穿过上下左右边界从对面连出，空间感更烧脑');

  const NetVariant(this.label, this.description);

  final String label;
  final String description;
}

class NetConfig {
  const NetConfig({
    required this.id,
    required this.label,
    required this.rows,
    required this.cols,
    required this.variant,
  });

  final String id;
  final String label;
  final int rows;
  final int cols;
  final NetVariant variant;

  static List<NetConfig> presetsFor(NetVariant v) => [
        NetConfig(id: '${v.name}_5x5', label: '热身', rows: 5, cols: 5, variant: v),
        NetConfig(id: '${v.name}_7x7', label: '标准', rows: 7, cols: 7, variant: v),
        NetConfig(id: '${v.name}_9x9', label: '进阶', rows: 9, cols: 9, variant: v),
        NetConfig(id: '${v.name}_11x9', label: '竖屏', rows: 11, cols: 9, variant: v),
      ];

  String get recordKey => 'net_$id';
  String get sizeText => '$rows×$cols';
}

/// Bitmask for 4 pipe directions: Up=1, Right=2, Down=4, Left=8.
class NetDir {
  static const int up = 1;
  static const int right = 2;
  static const int down = 4;
  static const int left = 8;

  static int rotateCW(int mask) {
    var out = 0;
    if ((mask & up) != 0) out |= right;
    if ((mask & right) != 0) out |= down;
    if ((mask & down) != 0) out |= left;
    if ((mask & left) != 0) out |= up;
    return out;
  }

  static int opposite(int dir) => switch (dir) {
        up => down,
        right => left,
        down => up,
        _ => right,
      };
}

class NetGameState {
  NetGameState({
    required this.config,
    required this.masks,
    required this.sourceIndex,
  })  : locked = List<bool>.filled(masks.length, false),
        powered = List<bool>.filled(masks.length, false) {
    _recomputePower();
  }

  final NetConfig config;
  final List<int> masks;
  final int sourceIndex;
  final List<bool> locked;
  final List<bool> powered;

  int moves = 0;
  bool hasLoop = false;
  bool isWon = false;

  int get rows => config.rows;
  int get cols => config.cols;
  int indexOf(int r, int c) => r * cols + c;
  bool inBounds(int r, int c) => r >= 0 && r < rows && c >= 0 && c < cols;

  bool isTerminal(int idx) {
    final m = masks[idx];
    return idx != sourceIndex && (m == 1 || m == 2 || m == 4 || m == 8);
  }

  int get poweredCount {
    var n = 0;
    for (final p in powered) {
      if (p) n++;
    }
    return n;
  }

  bool rotateCell(int r, int c) {
    if (isWon || !inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    if (locked[idx]) return false;
    masks[idx] = NetDir.rotateCW(masks[idx]);
    moves++;
    _recomputePower();
    return true;
  }

  bool toggleLock(int r, int c) {
    if (isWon || !inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    locked[idx] = !locked[idx];
    return true;
  }

  (int, int)? _neighbor(int r, int c, int dir) {
    var nr = r;
    var nc = c;
    if (dir == NetDir.up) nr--;
    if (dir == NetDir.down) nr++;
    if (dir == NetDir.left) nc--;
    if (dir == NetDir.right) nc++;

    if (config.variant == NetVariant.wrap) {
      nr = (nr + rows) % rows;
      nc = (nc + cols) % cols;
      return (nr, nc);
    }
    if (!inBounds(nr, nc)) return null;
    return (nr, nc);
  }

  void _recomputePower() {
    for (var i = 0; i < powered.length; i++) {
      powered[i] = false;
    }
    hasLoop = false;

    final parent = List<int>.filled(masks.length, -1);
    final stack = <int>[sourceIndex];
    powered[sourceIndex] = true;

    while (stack.isNotEmpty) {
      final curr = stack.removeLast();
      final r = curr ~/ cols;
      final c = curr % cols;
      final m = masks[curr];

      for (final dir in const [
        NetDir.up,
        NetDir.right,
        NetDir.down,
        NetDir.left,
      ]) {
        if ((m & dir) == 0) continue;
        final nb = _neighbor(r, c, dir);
        if (nb == null) continue;
        final nIdx = indexOf(nb.$1, nb.$2);
        if ((masks[nIdx] & NetDir.opposite(dir)) == 0) continue;

        if (!powered[nIdx]) {
          powered[nIdx] = true;
          parent[nIdx] = curr;
          stack.add(nIdx);
        } else if (parent[curr] != nIdx) {
          hasLoop = true;
        }
      }
    }

    isWon = !hasLoop && poweredCount == masks.length;
  }
}

/// Generates a guaranteed-solvable Net puzzle via randomized Spanning Tree
/// (avoiding 4-way crosses so every tile has meaningful rotational orientation).
NetGameState generateNetPuzzle(NetConfig config, {int? seed}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final sourceR = rows ~/ 2;
  final sourceC = cols ~/ 2;
  final sourceIdx = sourceR * cols + sourceC;

  final masks = List<int>.filled(total, 0);
  final visited = List<bool>.filled(total, false);
  visited[sourceIdx] = true;
  final frontier = <int>[sourceIdx];

  int bitCount(int m) {
    var n = 0;
    if ((m & 1) != 0) n++;
    if ((m & 2) != 0) n++;
    if ((m & 4) != 0) n++;
    if ((m & 8) != 0) n++;
    return n;
  }

  (int, int)? step(int r, int c, int dir) {
    var nr = r;
    var nc = c;
    if (dir == NetDir.up) nr--;
    if (dir == NetDir.down) nr++;
    if (dir == NetDir.left) nc--;
    if (dir == NetDir.right) nc++;
    if (config.variant == NetVariant.wrap) {
      return ((nr + rows) % rows, (nc + cols) % cols);
    }
    if (nr < 0 || nr >= rows || nc < 0 || nc >= cols) return null;
    return (nr, nc);
  }

  var visitedCount = 1;
  while (visitedCount < total && frontier.isNotEmpty) {
    final pickIdx = rng.nextInt(frontier.length);
    final curr = frontier[pickIdx];
    final r = curr ~/ cols;
    final c = curr % cols;

    // Avoid 4-way crosses (limit degree to 3) so tiles stay interesting!
    if (bitCount(masks[curr]) >= 3) {
      frontier.removeAt(pickIdx);
      continue;
    }

    final dirs = [NetDir.up, NetDir.right, NetDir.down, NetDir.left]
      ..shuffle(rng);
    var expanded = false;
    for (final d in dirs) {
      final nb = step(r, c, d);
      if (nb == null) continue;
      final ni = nb.$1 * cols + nb.$2;
      if (visited[ni]) continue;

      visited[ni] = true;
      visitedCount++;
      masks[curr] |= d;
      masks[ni] |= NetDir.opposite(d);
      frontier.add(ni);
      expanded = true;
      break;
    }
    if (!expanded) {
      frontier.removeAt(pickIdx);
    }
  }

  // Fallback if degree-3 cap left any isolated cell
  for (var i = 0; i < total; i++) {
    if (visited[i]) continue;
    final r = i ~/ cols;
    final c = i % cols;
    for (final d in const [NetDir.up, NetDir.right, NetDir.down, NetDir.left]) {
      final nb = step(r, c, d);
      if (nb == null) continue;
      final ni = nb.$1 * cols + nb.$2;
      if (visited[ni]) {
        visited[i] = true;
        masks[i] |= d;
        masks[ni] |= NetDir.opposite(d);
        break;
      }
    }
  }

  // Scramble rotations randomly (ensure not already solved!)
  for (var i = 0; i < total; i++) {
    final turns = rng.nextInt(4);
    for (var t = 0; t < turns; t++) {
      masks[i] = NetDir.rotateCW(masks[i]);
    }
  }

  final game = NetGameState(
    config: config,
    masks: masks,
    sourceIndex: sourceIdx,
  );
  if (game.isWon) {
    game.masks[0] = NetDir.rotateCW(game.masks[0]);
    game._recomputePower();
  }
  return game;
}
