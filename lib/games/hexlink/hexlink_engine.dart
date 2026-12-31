import 'dart:collection';
import 'dart:math';

enum HexLinkVariant {
  pairLink('蜂窝连连看', '在六边形蜂窝上配对相同图案，沿六个方向两折以内连线消除'),
  clusterPop('蜂窝群消', '六邻域同色蜂窝连消，连块越大得分越高');

  const HexLinkVariant(this.label, this.description);

  final String label;
  final String description;
}

class HexLinkConfig {
  const HexLinkConfig({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.rows,
    required this.cols,
    required this.symbolTypes,
    required this.variant,
  });

  final String id;
  final String label;
  final String subtitle;
  final int rows;
  final int cols;
  final int symbolTypes;
  final HexLinkVariant variant;

  static List<HexLinkConfig> presetsFor(HexLinkVariant v) {
    final isPair = v == HexLinkVariant.pairLink;
    return [
      HexLinkConfig(
        id: '${v.name}_small',
        label: '热身',
        subtitle: isPair ? '6×6 蜂窝 · 6 种图案' : '6×6 蜂窝 · 3 种颜色',
        rows: 6,
        cols: 6,
        symbolTypes: isPair ? 6 : 3,
        variant: v,
      ),
      HexLinkConfig(
        id: '${v.name}_medium',
        label: '标准',
        subtitle: isPair ? '8×6 蜂窝 · 8 种图案' : '8×6 蜂窝 · 4 种颜色',
        rows: 8,
        cols: 6,
        symbolTypes: isPair ? 8 : 4,
        variant: v,
      ),
      HexLinkConfig(
        id: '${v.name}_large',
        label: '挑战',
        subtitle: isPair ? '10×6 蜂窝 · 10 种图案' : '10×6 蜂窝 · 5 种颜色',
        rows: 10,
        cols: 6,
        symbolTypes: isPair ? 10 : 5,
        variant: v,
      ),
    ];
  }

  String get recordKey => 'hexlink_$id';
}

/// 6 constant axial direction vectors (dq, dr).
const _axialDirs = <(int, int)>[
  (1, 0),
  (-1, 0),
  (0, 1),
  (0, -1),
  (1, -1),
  (-1, 1),
];

/// Converts odd-r offset (r, c) to axial (q, r).
(int, int) offsetToAxial(int r, int c) => (c - ((r - (r & 1)) >> 1), r);

/// Converts axial (q, r) to odd-r offset (r, c).
(int, int) axialToOffset(int q, int r) => (r, q + ((r - (r & 1)) >> 1));

class HexLinkEngine {
  HexLinkEngine(this.config, {int? seed}) : _rng = Random(seed) {
    final total = config.rows * config.cols;
    if (config.variant == HexLinkVariant.pairLink) {
      final pairs = total ~/ 2;
      final tiles = <int>[];
      for (var i = 0; i < pairs; i++) {
        final sym = i % config.symbolTypes;
        tiles.add(sym);
        tiles.add(sym);
      }
      tiles.shuffle(_rng);
      grid = tiles;
      if (!hasAnyValidPair()) shuffleRemaining();
    } else {
      grid = List<int>.generate(total, (_) => _rng.nextInt(config.symbolTypes));
    }
  }

  final HexLinkConfig config;
  final Random _rng;

  /// -1 = empty, 0..symbolTypes-1 = symbol/color id.
  late List<int> grid;
  (int, int)? selectedCell;
  Set<int> selectedCluster = {};
  /// Last matched path in padded offset coordinates (0..rows+1, 0..cols+1).
  List<(int, int)>? lastPath;
  bool wasAutoShuffled = false;

  int score = 0;
  int clearedCount = 0;
  bool isWon = false;
  bool isGameOver = false;

  int indexOf(int r, int c) => r * config.cols + c;

  int get remainingTiles {
    var n = 0;
    for (final v in grid) {
      if (v >= 0) n++;
    }
    return n;
  }

  int get previewClusterScore {
    final k = selectedCluster.length;
    return k < 2 ? 0 : (k - 1) * (k - 1) * 5;
  }

  /// Handles tapping hex cell (r, c). Returns number of tiles cleared (0 if only selected).
  int tapCell(int r, int c) {
    wasAutoShuffled = false;
    if (isWon || isGameOver) return 0;
    if (r < 0 || r >= config.rows || c < 0 || c >= config.cols) return 0;

    if (config.variant == HexLinkVariant.pairLink) {
      return _tapPairLink(r, c);
    } else {
      return _tapClusterPop(r, c);
    }
  }

  int _tapPairLink(int r, int c) {
    final idx = indexOf(r, c);
    if (grid[idx] < 0) {
      selectedCell = null;
      return 0;
    }
    if (selectedCell == null) {
      selectedCell = (r, c);
      return 0;
    }
    if (selectedCell == (r, c)) {
      selectedCell = null;
      return 0;
    }

    final (sr, sc) = selectedCell!;
    if (grid[indexOf(sr, sc)] == grid[idx]) {
      final path = findHexPath(sr, sc, r, c);
      if (path != null) {
        grid[indexOf(sr, sc)] = -1;
        grid[idx] = -1;
        selectedCell = null;
        lastPath = path;
        clearedCount += 2;
        score += 20;
        if (remainingTiles == 0) {
          isWon = true;
        } else if (!hasAnyValidPair()) {
          shuffleRemaining();
          wasAutoShuffled = true;
        }
        return 2;
      }
    }
    selectedCell = (r, c);
    return 0;
  }

  int _tapClusterPop(int r, int c) {
    final idx = indexOf(r, c);
    if (grid[idx] < 0) {
      selectedCluster = {};
      return 0;
    }

    if (selectedCluster.contains(idx) && selectedCluster.length >= 2) {
      final k = selectedCluster.length;
      for (final i in selectedCluster) {
        grid[i] = -1;
      }
      score += (k - 1) * (k - 1) * 5;
      clearedCount += k;
      selectedCluster = {};
      _applyHexGravity();
      _checkClusterEnd();
      return k;
    }

    final cluster = _floodHexCluster(r, c);
    selectedCluster = cluster.length >= 2 ? cluster : {};
    return 0;
  }

  void _applyHexGravity() {
    for (var c = 0; c < config.cols; c++) {
      var writeR = config.rows - 1;
      for (var r = config.rows - 1; r >= 0; r--) {
        final v = grid[indexOf(r, c)];
        if (v >= 0) {
          grid[indexOf(writeR, c)] = v;
          if (writeR != r) grid[indexOf(r, c)] = -1;
          writeR--;
        }
      }
    }
  }

  void _checkClusterEnd() {
    if (remainingTiles == 0) {
      score += 400;
      isWon = true;
      isGameOver = true;
      return;
    }
    for (var r = 0; r < config.rows; r++) {
      for (var c = 0; c < config.cols; c++) {
        final v = grid[indexOf(r, c)];
        if (v < 0) continue;
        for (final (nr, nc) in _hexNeighbors(r, c)) {
          if (nr >= 0 &&
              nr < config.rows &&
              nc >= 0 &&
              nc < config.cols &&
              grid[indexOf(nr, nc)] == v) {
            return;
          }
        }
      }
    }
    isGameOver = true;
  }

  List<(int, int)> _hexNeighbors(int r, int c) {
    final (q, ar) = offsetToAxial(r, c);
    return [
      for (final (dq, dr) in _axialDirs) axialToOffset(q + dq, ar + dr),
    ];
  }

  Set<int> _floodHexCluster(int startR, int startC) {
    final target = grid[indexOf(startR, startC)];
    final result = <int>{indexOf(startR, startC)};
    final stack = <(int, int)>[(startR, startC)];
    while (stack.isNotEmpty) {
      final (r, c) = stack.removeLast();
      for (final (nr, nc) in _hexNeighbors(r, c)) {
        if (nr < 0 || nr >= config.rows || nc < 0 || nc >= config.cols) {
          continue;
        }
        final ni = indexOf(nr, nc);
        if (grid[ni] == target && result.add(ni)) {
          stack.add((nr, nc));
        }
      }
    }
    return result;
  }

  /// Finds a 6-direction honeycomb path with at most 2 bends on a 1-ring padded grid.
  ///
  /// Uses odd-r board coordinates `(r, c) = (pr - 1, pc - 1)` so adjacency and
  /// straight-line directions match `_hexNeighbors` and the rendered grid.
  List<(int, int)>? findHexPath(int r1, int c1, int r2, int c2) {
    if (r1 == r2 && c1 == c2) return null;

    final pRows = config.rows + 2;
    final pCols = config.cols + 2;
    final sr = r1 + 1;
    final sc = c1 + 1;
    final tr = r2 + 1;
    final tc = c2 + 1;

    bool isBlocked(int pr, int pc) {
      if (pr == tr && pc == tc) return false;
      if (pr == 0 || pr == pRows - 1 || pc == 0 || pc == pCols - 1) {
        return false;
      }
      return grid[indexOf(pr - 1, pc - 1)] >= 0;
    }

    int stateId(int r, int c, int d) => (r * pCols + c) * 6 + d;

    final best = List<int>.filled(pRows * pCols * 6, 99);
    final parent = List<int>.filled(pRows * pCols * 6, -1);
    final queue = Queue<int>();

    for (var d = 0; d < 6; d++) {
      final sid = stateId(sr, sc, d);
      best[sid] = 0;
      queue.addLast(sid);
    }

    int? goalState;
    var bestGoalTurns = 99;

    while (queue.isNotEmpty) {
      final curr = queue.removeFirst();
      final turns = best[curr];
      if (turns > 2 || turns >= bestGoalTurns) continue;

      final d = curr % 6;
      final cell = curr ~/ 6;
      final r = cell ~/ pCols;
      final c = cell % pCols;
      final (q, ar) = offsetToAxial(r - 1, c - 1);

      for (var nd = 0; nd < 6; nd++) {
        if (r == sr && c == sc && nd != d) continue;
        final nextTurns = nd == d ? turns : turns + 1;
        if (nextTurns > 2) continue;
        final (dq, dr) = _axialDirs[nd];
        final (bnr, bnc) = axialToOffset(q + dq, ar + dr);
        final nr = bnr + 1;
        final nc = bnc + 1;
        if (nr < 0 || nr >= pRows || nc < 0 || nc >= pCols) continue;
        if (isBlocked(nr, nc)) continue;

        final nsid = stateId(nr, nc, nd);
        if (nextTurns < best[nsid]) {
          best[nsid] = nextTurns;
          parent[nsid] = curr;
          if (nr == tr && nc == tc) {
            bestGoalTurns = nextTurns;
            goalState = nsid;
          } else if (nd == d) {
            queue.addFirst(nsid);
          } else {
            queue.addLast(nsid);
          }
        }
      }
    }

    if (goalState == null) return null;

    final path = <(int, int)>[];
    var cur = goalState;
    while (cur != -1) {
      final cell = cur ~/ 6;
      path.add((cell ~/ pCols, cell % pCols));
      cur = parent[cur];
    }
    return path.reversed.toList();
  }

  bool hasAnyValidPair() {
    final bySym = <int, List<(int, int)>>{};
    for (var r = 0; r < config.rows; r++) {
      for (var c = 0; c < config.cols; c++) {
        final sym = grid[indexOf(r, c)];
        if (sym >= 0) (bySym[sym] ??= []).add((r, c));
      }
    }
    for (final list in bySym.values) {
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          if (findHexPath(list[i].$1, list[i].$2, list[j].$1, list[j].$2) !=
              null) {
            return true;
          }
        }
      }
    }
    return false;
  }

  void shuffleRemaining() {
    final positions = <int>[];
    final values = <int>[];
    for (var i = 0; i < grid.length; i++) {
      if (grid[i] >= 0) {
        positions.add(i);
        values.add(grid[i]);
      }
    }
    for (var attempt = 0; attempt < 25; attempt++) {
      values.shuffle(_rng);
      for (var i = 0; i < positions.length; i++) {
        grid[positions[i]] = values[i];
      }
      if (config.variant != HexLinkVariant.pairLink || hasAnyValidPair()) break;
    }
    selectedCell = null;
  }
}
