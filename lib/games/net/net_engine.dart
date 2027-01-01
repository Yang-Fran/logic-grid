import 'dart:math';

import '../../services/puzzle_rating.dart';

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

  static const List<int> all = [up, right, down, left];

  static int bitCount(int m) {
    var n = 0;
    if ((m & up) != 0) n++;
    if ((m & right) != 0) n++;
    if ((m & down) != 0) n++;
    if ((m & left) != 0) n++;
    return n;
  }

  static bool isStraight(int m) => m == (up | down) || m == (left | right);

  static List<int> uniqueRotations(int mask) {
    final out = <int>[];
    var cur = mask;
    for (var i = 0; i < 4; i++) {
      if (!out.contains(cur)) out.add(cur);
      cur = rotateCW(cur);
    }
    return out;
  }

  static int turnsCW(int fromMask, int toMask) {
    var cur = fromMask;
    for (var t = 0; t < 4; t++) {
      if (cur == toMask) return t;
      cur = rotateCW(cur);
    }
    return 0;
  }
}

enum NetDifficultyTier {
  easy('入门'),
  medium('标准'),
  hard('进阶'),
  expert('专家'),
  master('大师');

  const NetDifficultyTier(this.label);

  final String label;
}

/// Structured solver-based difficulty rating for Net puzzles.
class NetDifficultyReport {
  const NetDifficultyReport({
    required this.score,
    required this.tier,
    required this.totalCells,
    required this.level1Steps,
    required this.level2Steps,
    required this.level3Steps,
    required this.trialSteps,
    required this.unsolvedCells,
    required this.isPureLogicSolvable,
  });

  /// Normalized Puzzle Rating score (typically 90–850+, suitable for ranking).
  final int score;
  final NetDifficultyTier tier;
  final int totalCells;

  /// Level 1: boundary / dead-end exclusion & forced edge straight/T/corner.
  final int level1Steps;

  /// Level 2: edge propagation / local unique orientation deduction.
  final int level2Steps;

  /// Level 3: local closed-loop prevention & global connectivity / anti-island.
  final int level3Steps;

  /// Level 4: hypothesis / contradiction elimination when levels 1–3 stall.
  final int trialSteps;

  /// Cells still ambiguous after bounded logic solving.
  final int unsolvedCells;

  /// True when levels 1–3 solve every cell without trial or guessing.
  final bool isPureLogicSolvable;
}

enum NetHintKind {
  /// Free reminder for wrongly locked cell or active closed loop.
  errorWarning,

  /// Level 1: boundary or dead-end mutual exclusion.
  level1Boundary,

  /// Level 2: forced by adjacent locked/determined pipes.
  level2Propagation,

  /// Level 3: loop prevention or global anti-island constraint.
  level3Global,

  /// Level 4: deeper lookahead / contradiction elimination.
  level4Trial,
}

class NetLogicHint {
  const NetLogicHint({
    required this.row,
    required this.col,
    required this.targetMask,
    required this.kind,
    required this.level,
    required this.reason,
    required this.isFree,
  });

  final int row;
  final int col;
  final int targetMask;
  final NetHintKind kind;

  /// 0 for free error warnings; 1–4 for logical deduction depth.
  final int level;
  final String reason;
  final bool isFree;
}

class NetGameState {
  NetGameState({
    required this.config,
    required this.masks,
    required this.sourceIndex,
    List<int>? solutionMasks,
  })  : solutionMasks = solutionMasks ?? List<int>.from(masks),
        locked = List<bool>.filled(masks.length, false),
        powered = List<bool>.filled(masks.length, false) {
    _recomputePower();
    _baseSolve = _solveNetBoard(
      rows: config.rows,
      cols: config.cols,
      variant: config.variant,
      sourceIndex: sourceIndex,
      tileMasks: masks,
    );
    difficulty = _baseSolve.report;
  }

  final NetConfig config;
  final List<int> masks;
  final int sourceIndex;
  final List<int> solutionMasks;
  final List<bool> locked;
  final List<bool> powered;

  late final _NetSolveResult _baseSolve;
  late final NetDifficultyReport difficulty;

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

  /// Rotates cell (r, c) directly to [targetMask], optionally unlocking first.
  /// Returns true if the board state changed.
  bool rotateCellTo(
    int r,
    int c,
    int targetMask, {
    bool unlockIfLocked = false,
  }) {
    if (isWon || !inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    var changed = false;
    if (locked[idx]) {
      if (!unlockIfLocked) return false;
      locked[idx] = false;
      changed = true;
    }
    final turns = NetDir.turnsCW(masks[idx], targetMask);
    if (turns > 0) {
      masks[idx] = targetMask;
      moves += turns;
      changed = true;
    }
    if (changed) {
      _recomputePower();
    }
    return changed;
  }

  bool toggleLock(int r, int c) {
    if (isWon || !inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    locked[idx] = !locked[idx];
    return true;
  }

  /// Returns a single-step logic hint for the current board state.
  /// Free warnings are prioritized if the player locked a cell incorrectly
  /// or formed a closed loop on the powered network.
  NetLogicHint? getLogicHint() {
    if (isWon) return null;

    final total = masks.length;
    int targetFor(int idx) => _baseSolve.solvedMasks[idx] ?? solutionMasks[idx];

    // 0a. Free warning: check wrongly locked cells first.
    for (var idx = 0; idx < total; idx++) {
      if (!locked[idx]) continue;
      final r = idx ~/ cols;
      final c = idx % cols;
      final m = masks[idx];
      final target = targetFor(idx);

      // Direct boundary violation on locked cell (classic mode).
      if (config.variant == NetVariant.classic) {
        for (final dir in NetDir.all) {
          if ((m & dir) != 0 && _neighbor(r, c, dir) == null) {
            return NetLogicHint(
              row: r,
              col: c,
              targetMask: target,
              kind: NetHintKind.errorWarning,
              level: 0,
              reason: '第 ${r + 1} 行第 ${c + 1} 列已锁定，但管道指向棋盘边界外，请解锁并旋转修正',
              isFree: true,
            );
          }
        }
      }

      // Direct dead-end to dead-end violation on locked cell.
      if (total > 2 && NetDir.bitCount(m) == 1) {
        for (final dir in NetDir.all) {
          if ((m & dir) == 0) continue;
          final nb = _neighbor(r, c, dir);
          if (nb != null) {
            final nIdx = indexOf(nb.$1, nb.$2);
            if (NetDir.bitCount(masks[nIdx]) == 1) {
              return NetLogicHint(
                row: r,
                col: c,
                targetMask: target,
                kind: NetHintKind.errorWarning,
                level: 0,
                reason: '第 ${r + 1} 行第 ${c + 1} 列已锁定，但两个终端不能直接互连，请解锁调整',
                isFree: true,
              );
            }
          }
        }
      }

      // Mismatch between two adjacent locked cells.
      for (final dir in NetDir.all) {
        final nb = _neighbor(r, c, dir);
        if (nb == null) continue;
        final nIdx = indexOf(nb.$1, nb.$2);
        if (!locked[nIdx]) continue;
        final hasOut = (m & dir) != 0;
        final nbHasBack = (masks[nIdx] & NetDir.opposite(dir)) != 0;
        if (hasOut != nbHasBack) {
          final wrongIdx = (m != target) ? idx : nIdx;
          final wr = wrongIdx ~/ cols;
          final wc = wrongIdx % cols;
          return NetLogicHint(
            row: wr,
            col: wc,
            targetMask: targetFor(wrongIdx),
            kind: NetHintKind.errorWarning,
            level: 0,
            reason: '第 ${wr + 1} 行第 ${wc + 1} 列已锁定，但与相邻已锁定格子的接口不匹配，请解锁调整',
            isFree: true,
          );
        }
      }

      // Locked cell contradicts uniquely deduced / ground-truth solution.
      final deduced = _baseSolve.solvedMasks[idx];
      if (deduced != null && m != deduced) {
        return NetLogicHint(
          row: r,
          col: c,
          targetMask: deduced,
          kind: NetHintKind.errorWarning,
          level: 0,
          reason: '第 ${r + 1} 行第 ${c + 1} 列已锁定但朝向与逻辑唯一解冲突，请解锁并旋转修正',
          isFree: true,
        );
      }
    }

    // Also check if the combination of locked cells makes the board unsolvable.
    final seededLocked = <int, int>{};
    for (var i = 0; i < total; i++) {
      if (locked[i]) seededLocked[i] = masks[i];
    }
    if (seededLocked.isNotEmpty) {
      final checkSolve = _solveNetBoard(
        rows: rows,
        cols: cols,
        variant: config.variant,
        sourceIndex: sourceIndex,
        tileMasks: masks,
        fixedOrientations: seededLocked,
      );
      if (checkSolve.contradiction) {
        for (final entry in seededLocked.entries) {
          final idx = entry.key;
          final target = targetFor(idx);
          if (entry.value != target) {
            final r = idx ~/ cols;
            final c = idx % cols;
            return NetLogicHint(
              row: r,
              col: c,
              targetMask: target,
              kind: NetHintKind.errorWarning,
              level: 0,
              reason: '第 ${r + 1} 行第 ${c + 1} 列已锁定但导致局部无解，请解锁并旋转修正',
              isFree: true,
            );
          }
        }
      }
    }

    // 0b. Free warning: active closed loop on the powered network.
    if (hasLoop) {
      final loopCells = _findPoweredLoopCells();
      if (loopCells.isNotEmpty) {
        var pick = loopCells.first;
        for (final idx in loopCells) {
          if (masks[idx] != targetFor(idx)) {
            pick = idx;
            break;
          }
        }
        final r = pick ~/ cols;
        final c = pick % cols;
        return NetLogicHint(
          row: r,
          col: c,
          targetMask: targetFor(pick),
          kind: NetHintKind.errorWarning,
          level: 0,
          reason: '当前通电网络存在闭合环路，第 ${r + 1} 行第 ${c + 1} 列构成了多余回路，建议旋转断开',
          isFree: true,
        );
      }
    }

    // 1..4. Paid logical deduction: seed solver with player's valid locked cells
    // so hints naturally build on the player's current progress.
    final progressiveSolve = seededLocked.isEmpty
        ? _baseSolve
        : _solveNetBoard(
            rows: rows,
            cols: cols,
            variant: config.variant,
            sourceIndex: sourceIndex,
            tileMasks: masks,
            fixedOrientations: seededLocked,
          );

    // Pick the lowest-level logical deduction among unlocked cells that are not
    // yet rotated to their target orientation.
    _NetDeductionStep? bestStep;
    for (final step in progressiveSolve.steps) {
      final idx = step.cellIndex;
      if (locked[idx]) continue;
      if (masks[idx] == step.targetMask) continue;
      if (bestStep == null || step.level < bestStep.level) {
        bestStep = step;
        if (bestStep.level == 1) break;
      }
    }

    if (bestStep != null) {
      final r = bestStep.cellIndex ~/ cols;
      final c = bestStep.cellIndex % cols;
      return NetLogicHint(
        row: r,
        col: c,
        targetMask: bestStep.targetMask,
        kind: bestStep.kind,
        level: bestStep.level,
        reason: bestStep.reason,
        isFree: false,
      );
    }

    // Fallback: if all remaining wrong cells are in an ambiguous symmetry,
    // guide using the ground-truth spanning tree solution.
    for (var idx = 0; idx < total; idx++) {
      if (locked[idx]) continue;
      final target = solutionMasks[idx];
      if (masks[idx] != target) {
        final r = idx ~/ cols;
        final c = idx % cols;
        return NetLogicHint(
          row: r,
          col: c,
          targetMask: target,
          kind: NetHintKind.level4Trial,
          level: 4,
          reason: '经全局连通推演后，建议将第 ${r + 1} 行第 ${c + 1} 列旋转至此朝向',
          isFree: false,
        );
      }
    }

    return null;
  }

  List<int> _findPoweredLoopCells() {
    final visited = List<bool>.filled(masks.length, false);
    final parent = List<int>.filled(masks.length, -1);
    final depth = List<int>.filled(masks.length, 0);
    final stack = <int>[sourceIndex];
    visited[sourceIndex] = true;

    while (stack.isNotEmpty) {
      final curr = stack.removeLast();
      final r = curr ~/ cols;
      final c = curr % cols;
      final m = masks[curr];

      for (final dir in NetDir.all) {
        if ((m & dir) == 0) continue;
        final nb = _neighbor(r, c, dir);
        if (nb == null) continue;
        final nIdx = indexOf(nb.$1, nb.$2);
        if ((masks[nIdx] & NetDir.opposite(dir)) == 0) continue;

        if (!visited[nIdx]) {
          visited[nIdx] = true;
          parent[nIdx] = curr;
          depth[nIdx] = depth[curr] + 1;
          stack.add(nIdx);
        } else if (parent[curr] != nIdx) {
          // Trace back from curr and nIdx to their LCA to collect loop cells.
          final cycle = <int>[];
          var a = curr;
          var b = nIdx;
          while (depth[a] > depth[b] && a != -1) {
            cycle.add(a);
            a = parent[a];
          }
          while (depth[b] > depth[a] && b != -1) {
            cycle.add(b);
            b = parent[b];
          }
          while (a != b && a != -1 && b != -1) {
            cycle.add(a);
            cycle.add(b);
            a = parent[a];
            b = parent[b];
          }
          if (a != -1) cycle.add(a);
          return cycle;
        }
      }
    }
    return const [];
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

  final solutionMasks = List<int>.from(masks);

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
    solutionMasks: solutionMasks,
  );
  if (game.isWon) {
    game.masks[0] = NetDir.rotateCW(game.masks[0]);
    game._recomputePower();
  }
  return game;
}

/// Evaluates the human-style logical difficulty of any Net puzzle state.
NetDifficultyReport analyzeNetDifficulty(NetGameState state) => state.difficulty;

/// Net 原始难度分到统一 Elo 量纲的标定曲线。
///
/// 锚点由 `scripts/calibrate_rating.dart` 对两个变体全部规格批量采样后
/// 按分位数生成，保证 Net 的「入门 / 大师」与其他游戏落在同一区间。
/// 重新标定时用脚本输出覆盖这张表即可，UI 层不需要改动。
final RatingCalibration netRatingCalibration = RatingCalibration(const [
  RatingAnchor(86, 800),
  RatingAnchor(224, 1000),
  RatingAnchor(308, 1250),
  RatingAnchor(447, 1550),
  RatingAnchor(591, 1900),
]);

/// 把 Net 求解器的原始报告转换为跨游戏统一的 [PuzzleRating]。
///
/// [NetDifficultyReport.score]（90–850 量纲）不再对外展示，只保留在
/// [PuzzleRating.rawScore] 中供帮助页与调试使用。
PuzzleRating toPuzzleRating(NetDifficultyReport report) {
  return netRatingCalibration.apply(
    report.score,
    factors: {
      'totalCells': report.totalCells,
      'level1Steps': report.level1Steps,
      'level2Steps': report.level2Steps,
      'level3Steps': report.level3Steps,
      'trialSteps': report.trialSteps,
      'unsolvedCells': report.unsolvedCells,
    },
  );
}

class _NetDeductionStep {
  const _NetDeductionStep({
    required this.cellIndex,
    required this.targetMask,
    required this.level,
    required this.kind,
    required this.reason,
  });

  final int cellIndex;
  final int targetMask;
  final int level;
  final NetHintKind kind;
  final String reason;
}

class _NetSolveResult {
  const _NetSolveResult({
    required this.solvedMasks,
    required this.steps,
    required this.report,
    required this.contradiction,
  });

  final List<int?> solvedMasks;
  final List<_NetDeductionStep> steps;
  final NetDifficultyReport report;
  final bool contradiction;
}

class _Dsu {
  _Dsu(int n) : parent = List<int>.generate(n, (i) => i);

  final List<int> parent;

  int find(int x) {
    var root = x;
    while (parent[root] != root) {
      root = parent[root];
    }
    var cur = x;
    while (cur != root) {
      final next = parent[cur];
      parent[cur] = root;
      cur = next;
    }
    return root;
  }

  bool union(int a, int b) {
    final ra = find(a);
    final rb = find(b);
    if (ra == rb) return false;
    parent[rb] = ra;
    return true;
  }
}

_NetSolveResult _solveNetBoard({
  required int rows,
  required int cols,
  required NetVariant variant,
  required int sourceIndex,
  required List<int> tileMasks,
  Map<int, int>? fixedOrientations,
}) {
  final total = rows * cols;
  final degrees = List<int>.generate(total, (i) => NetDir.bitCount(tileMasks[i]));

  int? neighborOf(int idx, int dir) {
    var r = idx ~/ cols;
    var c = idx % cols;
    if (dir == NetDir.up) r--;
    if (dir == NetDir.down) r++;
    if (dir == NetDir.left) c--;
    if (dir == NetDir.right) c++;
    if (variant == NetVariant.wrap) {
      r = (r + rows) % rows;
      c = (c + cols) % cols;
      return r * cols + c;
    }
    if (r < 0 || r >= rows || c < 0 || c >= cols) return null;
    return r * cols + c;
  }

  // Initialize candidate orientations per cell.
  final candidates = List<List<int>>.generate(total, (i) {
    final fixed = fixedOrientations?[i];
    if (fixed != null) return [fixed];
    return NetDir.uniqueRotations(tileMasks[i]);
  });

  final resolved = List<bool>.generate(total, (i) => candidates[i].length == 1);
  final steps = <_NetDeductionStep>[];
  var level1Steps = 0;
  var level2Steps = 0;
  var level3Steps = 0;
  var trialSteps = 0;
  var contradiction = false;

  bool mustHave(List<List<int>> cands, int u, int dir) {
    final list = cands[u];
    if (list.isEmpty) return false;
    for (final m in list) {
      if ((m & dir) == 0) return false;
    }
    return true;
  }

  bool cannotHave(List<List<int>> cands, int u, int dir) {
    final list = cands[u];
    if (list.isEmpty) return true;
    for (final m in list) {
      if ((m & dir) != 0) return false;
    }
    return true;
  }

  void recordSolved(int idx, int level, NetHintKind kind, String reason) {
    if (resolved[idx]) return;
    resolved[idx] = true;
    if (level == 1) level1Steps++;
    if (level == 2) level2Steps++;
    if (level == 3) level3Steps++;
    if (level == 4) trialSteps++;
    steps.add(_NetDeductionStep(
      cellIndex: idx,
      targetMask: candidates[idx].first,
      level: level,
      kind: kind,
      reason: reason,
    ));
  }

  // --- Level 1: Boundary exclusion & Dead-end mutual exclusion ---
  for (var idx = 0; idx < total; idx++) {
    if (fixedOrientations != null && fixedOrientations.containsKey(idx)) {
      continue;
    }
    final before = candidates[idx].length;
    var removedByBoundary = false;
    var removedByDeadEnd = false;

    final kept = <int>[];
    for (final m in candidates[idx]) {
      var valid = true;
      for (final dir in NetDir.all) {
        if ((m & dir) == 0) continue;
        final nb = neighborOf(idx, dir);
        if (nb == null) {
          valid = false;
          removedByBoundary = true;
          break;
        }
        if (total > 2 && degrees[idx] == 1 && degrees[nb] == 1) {
          valid = false;
          removedByDeadEnd = true;
          break;
        }
      }
      if (valid) kept.add(m);
    }

    if (kept.isEmpty) {
      contradiction = true;
      candidates[idx] = kept;
      break;
    }
    candidates[idx] = kept;

    if (kept.length == 1 && before > 1) {
      final m = kept.first;
      final deg = degrees[idx];
      final String reason;
      if (removedByBoundary && NetDir.isStraight(m)) {
        reason = '该直通管紧贴棋盘边界，不可向外连通，朝向唯一';
      } else if (removedByBoundary && deg == 3) {
        reason = '该三通管紧贴棋盘边界，缺口必须背向边界，朝向唯一';
      } else if (removedByBoundary && deg == 2) {
        reason = '该弯管位于棋盘角落，不可指向边界外，朝向唯一';
      } else if (removedByDeadEnd && !removedByBoundary) {
        reason = '终端不能与其他终端直接互连，排除后仅剩唯一朝向';
      } else {
        reason = '该格受棋盘边界与终端不可互连限制，朝向唯一';
      }
      recordSolved(idx, 1, NetHintKind.level1Boundary, reason);
    }
  }

  // Helper: Level 2 edge propagation on a candidate table.
  // Returns false if a contradiction occurs.
  bool propagateLevel2(
    List<List<int>> cands, {
    required bool recordSteps,
  }) {
    var changed = true;
    while (changed) {
      changed = false;
      for (var u = 0; u < total; u++) {
        if (cands[u].isEmpty) return false;
        for (final dir in NetDir.all) {
          final v = neighborOf(u, dir);
          if (v == null) continue;
          final opp = NetDir.opposite(dir);

          if (mustHave(cands, u, dir)) {
            final before = cands[v].length;
            final filtered = cands[v].where((m) => (m & opp) != 0).toList();
            if (filtered.isEmpty) return false;
            if (filtered.length < before) {
              cands[v] = filtered;
              changed = true;
              if (recordSteps && filtered.length == 1) {
                recordSolved(
                  v,
                  2,
                  NetHintKind.level2Propagation,
                  '相邻已确定管道必须与此格连通，朝向已唯一确定',
                );
              }
            }
          } else if (cannotHave(cands, u, dir)) {
            final before = cands[v].length;
            final filtered = cands[v].where((m) => (m & opp) == 0).toList();
            if (filtered.isEmpty) return false;
            if (filtered.length < before) {
              cands[v] = filtered;
              changed = true;
              if (recordSteps && filtered.length == 1) {
                recordSolved(
                  v,
                  2,
                  NetHintKind.level2Propagation,
                  '相邻已确定管道不可与此格相连，排除后朝向唯一',
                );
              }
            }
          }
        }
      }
    }
    return true;
  }

  // Helper: check if committing cell [u] to orientation [m] creates a forced loop.
  bool createsForcedLoop(List<List<int>> cands, int u, int m) {
    final dsu = _Dsu(total);
    for (var a = 0; a < total; a++) {
      if (a == u) continue;
      for (final dir in const [NetDir.right, NetDir.down]) {
        final b = neighborOf(a, dir);
        if (b == null || b == u) continue;
        if (mustHave(cands, a, dir) && mustHave(cands, b, NetDir.opposite(dir))) {
          dsu.union(a, b);
        }
      }
    }

    final seenRoots = <int>{};
    for (final dir in NetDir.all) {
      if ((m & dir) == 0) continue;
      final nb = neighborOf(u, dir);
      if (nb == null) return true;
      final root = dsu.find(nb);
      if (!seenRoots.add(root)) {
        return true;
      }
    }
    return false;
  }

  // Helper: check if committing cell [u] to orientation [m] disconnects the grid
  // (creates an isolated island or leaves a neighbor with 0 valid orientations).
  bool breaksGlobalConnectivity(List<List<int>> cands, int u, int m) {
    // Build restricted candidate map for u and its direct neighbors.
    final overrides = <int, List<int>>{u: [m]};
    for (final dir in NetDir.all) {
      final nb = neighborOf(u, dir);
      if (nb == null) continue;
      final opp = NetDir.opposite(dir);
      final wantArm = (m & dir) != 0;
      final baseList = overrides[nb] ?? cands[nb];
      final filtered = baseList
          .where((nm) => ((nm & opp) != 0) == wantArm)
          .toList();
      if (filtered.isEmpty) return true;
      overrides[nb] = filtered;
    }

    bool canHaveDir(int x, int dir) {
      final list = overrides[x] ?? cands[x];
      for (final cm in list) {
        if ((cm & dir) != 0) return true;
      }
      return false;
    }

    // BFS over all still-possible edges starting from sourceIndex.
    final visited = List<bool>.filled(total, false);
    final queue = <int>[sourceIndex];
    visited[sourceIndex] = true;
    var count = 1;

    for (var head = 0; head < queue.length; head++) {
      final curr = queue[head];
      for (final dir in NetDir.all) {
        if (!canHaveDir(curr, dir)) continue;
        final nb = neighborOf(curr, dir);
        if (nb == null || visited[nb]) continue;
        if (!canHaveDir(nb, NetDir.opposite(dir))) continue;
        visited[nb] = true;
        count++;
        queue.add(nb);
      }
    }
    return count < total;
  }

  // Helper: check global forced-ON graph for any cycle or global disconnection.
  bool hasGlobalContradiction(List<List<int>> cands) {
    final dsu = _Dsu(total);
    for (var a = 0; a < total; a++) {
      if (cands[a].isEmpty) return true;
      for (final dir in const [NetDir.right, NetDir.down]) {
        final b = neighborOf(a, dir);
        if (b == null) continue;
        if (mustHave(cands, a, dir) && mustHave(cands, b, NetDir.opposite(dir))) {
          if (!dsu.union(a, b)) return true; // Cycle in forced-ON edges
        }
      }
    }

    final visited = List<bool>.filled(total, false);
    final queue = <int>[sourceIndex];
    visited[sourceIndex] = true;
    var count = 1;
    for (var head = 0; head < queue.length; head++) {
      final curr = queue[head];
      for (final dir in NetDir.all) {
        if (cannotHave(cands, curr, dir)) continue;
        final nb = neighborOf(curr, dir);
        if (nb == null || visited[nb]) continue;
        if (cannotHave(cands, nb, NetDir.opposite(dir))) continue;
        visited[nb] = true;
        count++;
        queue.add(nb);
      }
    }
    return count < total;
  }

  // Helper: one pass of Level 3 elimination on [cands].
  // Returns true if any candidate was eliminated.
  bool applyLevel3Step(
    List<List<int>> cands, {
    required bool recordSteps,
    required bool stopAfterFirst,
  }) {
    var anyEliminated = false;
    for (var u = 0; u < total; u++) {
      if (cands[u].length <= 1) continue;
      final kept = <int>[];
      var removedByLoop = false;
      var removedByIsland = false;

      for (final m in cands[u]) {
        if (createsForcedLoop(cands, u, m)) {
          removedByLoop = true;
          continue;
        }
        if (breaksGlobalConnectivity(cands, u, m)) {
          removedByIsland = true;
          continue;
        }
        kept.add(m);
      }

      if (kept.isEmpty) {
        cands[u] = kept;
        return true;
      }

      if (kept.length < cands[u].length) {
        cands[u] = kept;
        anyEliminated = true;
        if (recordSteps && kept.length == 1) {
          final String reason;
          if (removedByLoop && !removedByIsland) {
            reason = '其余朝向会导致局部闭合环路，必须旋转至此方向';
          } else if (removedByIsland && !removedByLoop) {
            reason = '其余朝向会切断全局连通或形成孤岛，朝向唯一';
          } else {
            reason = '其余朝向会形成闭合环路或孤岛，朝向唯一';
          }
          recordSolved(u, 3, NetHintKind.level3Global, reason);
        }
        if (stopAfterFirst) return true;
      }
    }
    return anyEliminated;
  }

  // --- Main Iterative Logic Loop (Level 2 <-> Level 3 <-> Level 4 Trial) ---
  if (!contradiction) {
    var trialBudget = 80;
    while (true) {
      if (!propagateLevel2(candidates, recordSteps: true)) {
        contradiction = true;
        break;
      }
      if (hasGlobalContradiction(candidates)) {
        contradiction = true;
        break;
      }

      // Check if all cells are solved.
      var unsolved = 0;
      for (final list in candidates) {
        if (list.length > 1) unsolved++;
      }
      if (unsolved == 0) break;

      // Try Level 3 (loop prevention & anti-island).
      if (applyLevel3Step(
        candidates,
        recordSteps: true,
        stopAfterFirst: true,
      )) {
        continue;
      }

      // Try Level 4 (bounded hypothesis / contradiction elimination).
      if (trialBudget <= 0) break;
      var trialEliminated = false;

      // Prefer cells with fewest candidates (minimum branching factor).
      final order = <int>[];
      for (var i = 0; i < total; i++) {
        if (candidates[i].length > 1) order.add(i);
      }
      order.sort((a, b) => candidates[a].length.compareTo(candidates[b].length));

      for (final u in order) {
        if (trialBudget <= 0) break;
        final kept = <int>[];
        for (final m in candidates[u]) {
          if (trialBudget <= 0) {
            kept.add(m);
            continue;
          }
          trialBudget--;
          final clone = List<List<int>>.generate(
            total,
            (i) => List<int>.from(candidates[i]),
          );
          clone[u] = [m];

          var invalid = !propagateLevel2(clone, recordSteps: false) ||
              hasGlobalContradiction(clone);
          if (!invalid) {
            applyLevel3Step(clone, recordSteps: false, stopAfterFirst: false);
            invalid = !propagateLevel2(clone, recordSteps: false) ||
                hasGlobalContradiction(clone);
          }

          if (!invalid) {
            kept.add(m);
          }
        }

        if (kept.isEmpty) {
          contradiction = true;
          break;
        }
        if (kept.length < candidates[u].length) {
          candidates[u] = kept;
          trialEliminated = true;
          if (kept.length == 1) {
            recordSolved(
              u,
              4,
              NetHintKind.level4Trial,
              '经多步反证推演排除矛盾分支后，此格朝向唯一确定',
            );
          }
          break;
        }
      }

      if (contradiction || !trialEliminated) break;
    }
  }

  final solvedMasks = List<int?>.generate(
    total,
    (i) => candidates[i].length == 1 ? candidates[i].first : null,
  );
  var unsolvedCount = 0;
  for (final m in solvedMasks) {
    if (m == null) unsolvedCount++;
  }

  // Compute structured Puzzle Rating score.
  final variantBonus = variant == NetVariant.wrap ? 80.0 : 0.0;
  final peakBonus = (level3Steps > 0 ? 40.0 : 0.0) +
      (trialSteps > 0 ? 90.0 : 0.0) +
      (unsolvedCount > 0 ? 60.0 : 0.0);
  final rawScore = total * 1.5 +
      variantBonus +
      level1Steps * 1.0 +
      level2Steps * 2.5 +
      level3Steps * 8.0 +
      trialSteps * 20.0 +
      unsolvedCount * 15.0 +
      peakBonus;
  final score = rawScore.round();
  final tier = score < 180
      ? NetDifficultyTier.easy
      : score < 300
          ? NetDifficultyTier.medium
          : score < 450
              ? NetDifficultyTier.hard
              : score < 650
                  ? NetDifficultyTier.expert
                  : NetDifficultyTier.master;

  final report = NetDifficultyReport(
    score: score,
    tier: tier,
    totalCells: total,
    level1Steps: level1Steps,
    level2Steps: level2Steps,
    level3Steps: level3Steps,
    trialSteps: trialSteps,
    unsolvedCells: unsolvedCount,
    isPureLogicSolvable: !contradiction && trialSteps == 0 && unsolvedCount == 0,
  );

  return _NetSolveResult(
    solvedMasks: solvedMasks,
    steps: steps,
    report: report,
    contradiction: contradiction,
  );
}
