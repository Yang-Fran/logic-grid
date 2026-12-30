import 'dart:collection';
import 'dart:math';

enum TileLinkVariant {
  zen('禅意模式', '无倒计时压力，专注刷新最短通关用时'),
  timed('限时挑战', '在倒计时结束前清空棋盘，每次连消都会补充时间');

  const TileLinkVariant(this.label, this.description);

  final String label;
  final String description;
}

class TileLinkConfig {
  const TileLinkConfig({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.rows,
    required this.cols,
    required this.symbolTypes,
    required this.timeLimitSeconds,
    required this.variant,
  });

  final String id;
  final String label;
  final String subtitle;
  final int rows;
  final int cols;
  final int symbolTypes;
  final int timeLimitSeconds;
  final TileLinkVariant variant;

  static List<TileLinkConfig> presetsFor(TileLinkVariant v) => [
        TileLinkConfig(
          id: '${v.name}_easy',
          label: '热身',
          subtitle: '8×6 · 8 种几何符号',
          rows: 8,
          cols: 6,
          symbolTypes: 8,
          timeLimitSeconds: 90,
          variant: v,
        ),
        TileLinkConfig(
          id: '${v.name}_standard',
          label: '标准',
          subtitle: '10×8 · 10 种几何符号',
          rows: 10,
          cols: 8,
          symbolTypes: 10,
          timeLimitSeconds: 130,
          variant: v,
        ),
        TileLinkConfig(
          id: '${v.name}_hard',
          label: '挑战',
          subtitle: '12×8 · 12 种几何符号',
          rows: 12,
          cols: 8,
          symbolTypes: 12,
          timeLimitSeconds: 150,
          variant: v,
        ),
      ];

  String get recordKey => 'tilelink_$id';
}

class TileLinkEngine {
  TileLinkEngine(this.config, {int? seed}) : _rng = Random(seed) {
    final total = config.rows * config.cols;
    final pairs = total ~/ 2;
    final tiles = <int>[];
    for (var i = 0; i < pairs; i++) {
      final sym = i % config.symbolTypes;
      tiles.add(sym);
      tiles.add(sym);
    }
    tiles.shuffle(_rng);
    grid = tiles;
    _ensureSolvableMove();
  }

  final TileLinkConfig config;
  final Random _rng;

  /// -1 = empty, 0..symbolTypes-1 = symbol id
  late List<int> grid;
  (int, int)? selected;
  /// Last matched path in padded coordinates (0..rows+1, 0..cols+1)
  List<(int, int)>? lastPath;
  bool wasAutoShuffled = false;
  bool isWon = false;
  int pairsCleared = 0;

  int indexOf(int r, int c) => r * config.cols + c;

  int get remainingTiles {
    var n = 0;
    for (final v in grid) {
      if (v >= 0) n++;
    }
    return n;
  }

  /// Taps a cell. Returns true if a valid pair was matched and cleared.
  bool tapCell(int r, int c) {
    wasAutoShuffled = false;
    if (isWon) return false;
    if (r < 0 || r >= config.rows || c < 0 || c >= config.cols) return false;
    final idx = indexOf(r, c);
    if (grid[idx] < 0) {
      selected = null;
      return false;
    }

    if (selected == null) {
      selected = (r, c);
      return false;
    }
    if (selected == (r, c)) {
      selected = null;
      return false;
    }

    final (sr, sc) = selected!;
    if (grid[indexOf(sr, sc)] == grid[idx]) {
      final path = findLinkPath(sr, sc, r, c);
      if (path != null) {
        grid[indexOf(sr, sc)] = -1;
        grid[idx] = -1;
        selected = null;
        lastPath = path;
        pairsCleared++;
        if (remainingTiles == 0) {
          isWon = true;
        } else if (!hasAnyValidMove()) {
          shuffleRemaining();
          wasAutoShuffled = true;
        }
        return true;
      }
    }

    // Otherwise switch selection to the newly tapped tile
    selected = (r, c);
    return false;
  }

  /// Finds a path between (r1, c1) and (r2, c2) with at most 2 bends (<= 3 segments)
  /// using a padded grid (1-cell empty border around the board).
  List<(int, int)>? findLinkPath(int r1, int c1, int r2, int c2) {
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

    const dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)];
    // Best turns to reach (pr, pc, dir)
    final best = List<int>.filled(pRows * pCols * 4, 99);
    final parent = List<int>.filled(pRows * pCols * 4, -1);
    final queue = Queue<int>();

    int stateId(int r, int c, int d) => ((r * pCols + c) << 2) | d;

    for (var d = 0; d < 4; d++) {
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

      final d = curr & 3;
      final cell = curr >> 2;
      final r = cell ~/ pCols;
      final c = cell % pCols;

      for (var nd = 0; nd < 4; nd++) {
        final nextTurns = nd == d ? turns : turns + 1;
        if (nextTurns > 2) continue;
        final nr = r + dirs[nd].$1;
        final nc = c + dirs[nd].$2;
        if (nr < 0 || nr >= pRows || nc < 0 || nc >= pCols) continue;
        if (isBlocked(nr, nc)) continue;

        final nsid = stateId(nr, nc, nd);
        if (nextTurns < best[nsid]) {
          best[nsid] = nextTurns;
          parent[nsid] = curr;
          if (nr == tr && nc == tc) {
            bestGoalTurns = nextTurns;
            goalState = nsid;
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
      final cell = cur >> 2;
      path.add((cell ~/ pCols, cell % pCols));
      cur = parent[cur];
    }
    return path.reversed.toList();
  }

  bool hasAnyValidMove() {
    final bySymbol = <int, List<(int, int)>>{};
    for (var r = 0; r < config.rows; r++) {
      for (var c = 0; c < config.cols; c++) {
        final sym = grid[indexOf(r, c)];
        if (sym >= 0) (bySymbol[sym] ??= []).add((r, c));
      }
    }
    for (final list in bySymbol.values) {
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          if (findLinkPath(list[i].$1, list[i].$2, list[j].$1, list[j].$2) !=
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
      if (hasAnyValidMove()) break;
    }
    selected = null;
  }

  void _ensureSolvableMove() {
    if (!hasAnyValidMove()) {
      shuffleRemaining();
    }
  }
}
