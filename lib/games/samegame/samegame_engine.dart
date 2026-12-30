import 'dart:math';

enum SameGameVariant {
  classic('经典清盘', '消除相连同色方块，连块越大得分越高，清空全盘获额外奖励'),
  endless('无尽补块', '消除后顶部持续补充新方块，尽量积攒超大同色块刷高分');

  const SameGameVariant(this.label, this.description);

  final String label;
  final String description;
}

class SameGameConfig {
  const SameGameConfig({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.rows,
    required this.cols,
    required this.colors,
    required this.variant,
  });

  final String id;
  final String label;
  final String subtitle;
  final int rows;
  final int cols;
  final int colors;
  final SameGameVariant variant;

  static List<SameGameConfig> presetsFor(SameGameVariant v) => [
        SameGameConfig(
          id: '${v.name}_easy',
          label: '3 色轻松',
          subtitle: '10×10 · 容易攒出超大连块',
          rows: 10,
          cols: 10,
          colors: 3,
          variant: v,
        ),
        SameGameConfig(
          id: '${v.name}_standard',
          label: '4 色标准',
          subtitle: '12×10 · 经典平衡策略',
          rows: 12,
          cols: 10,
          colors: 4,
          variant: v,
        ),
        SameGameConfig(
          id: '${v.name}_hard',
          label: '5 色挑战',
          subtitle: '14×10 · 步步为营',
          rows: 14,
          cols: 10,
          colors: 5,
          variant: v,
        ),
      ];

  String get recordKey => 'samegame_$id';
}

class SameGameEngine {
  SameGameEngine(this.config, {int? seed}) : _rng = Random(seed) {
    grid = List<int>.generate(
      config.rows * config.cols,
      (_) => _rng.nextInt(config.colors),
    );
  }

  final SameGameConfig config;
  final Random _rng;

  /// -1 = empty, 0..colors-1 = color index
  late List<int> grid;
  Set<int> selectedGroup = {};
  int score = 0;
  int maxBlast = 0;
  int totalBlasted = 0;
  bool isGameOver = false;
  bool isCleared = false;

  final List<(List<int>, int, int)> _undoStack = [];

  bool get canUndo => _undoStack.isNotEmpty;

  int indexOf(int r, int c) => r * config.cols + c;

  int get remainingTiles {
    var n = 0;
    for (final v in grid) {
      if (v >= 0) n++;
    }
    return n;
  }

  /// Classic quadratic scoring: (k - 1)^2 * 5 -> rewards merging huge blocks!
  int scoreForGroupSize(int k) => k < 2 ? 0 : (k - 1) * (k - 1) * 5;

  int get previewScore => scoreForGroupSize(selectedGroup.length);

  /// First tap selects connected group; tapping the same group blasts it!
  /// Returns number of tiles blasted (0 if only previewed or invalid).
  int tapCell(int r, int c) {
    if (isGameOver) return 0;
    if (r < 0 || r >= config.rows || c < 0 || c >= config.cols) return 0;
    final idx = indexOf(r, c);
    if (grid[idx] < 0) {
      selectedGroup = {};
      return 0;
    }

    if (selectedGroup.contains(idx) && selectedGroup.length >= 2) {
      return _blastSelected();
    }

    final group = _floodGroup(r, c);
    if (group.length >= 2) {
      selectedGroup = group;
    } else {
      selectedGroup = {};
    }
    return 0;
  }

  int _blastSelected() {
    final k = selectedGroup.length;
    if (k < 2) return 0;

    _undoStack.add((List<int>.from(grid), score, totalBlasted));
    if (_undoStack.length > 50) _undoStack.removeAt(0);

    for (final idx in selectedGroup) {
      grid[idx] = -1;
    }
    score += scoreForGroupSize(k);
    totalBlasted += k;
    if (k > maxBlast) maxBlast = k;
    selectedGroup = {};

    _applyGravity();

    if (config.variant == SameGameVariant.endless) {
      for (var i = 0; i < grid.length; i++) {
        if (grid[i] < 0) grid[i] = _rng.nextInt(config.colors);
      }
    } else {
      _shiftEmptyColumnsLeft();
    }

    _checkEnd();
    return k;
  }

  void _applyGravity() {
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

  void _shiftEmptyColumnsLeft() {
    var writeC = 0;
    for (var c = 0; c < config.cols; c++) {
      var hasAny = false;
      for (var r = 0; r < config.rows; r++) {
        if (grid[indexOf(r, c)] >= 0) {
          hasAny = true;
          break;
        }
      }
      if (hasAny) {
        if (writeC != c) {
          for (var r = 0; r < config.rows; r++) {
            grid[indexOf(r, writeC)] = grid[indexOf(r, c)];
            grid[indexOf(r, c)] = -1;
          }
        }
        writeC++;
      }
    }
  }

  void _checkEnd() {
    if (remainingTiles == 0) {
      score += 500; // Full-clear bonus
      isCleared = true;
      isGameOver = true;
      return;
    }
    for (var r = 0; r < config.rows; r++) {
      for (var c = 0; c < config.cols; c++) {
        final v = grid[indexOf(r, c)];
        if (v < 0) continue;
        if (c + 1 < config.cols && grid[indexOf(r, c + 1)] == v) return;
        if (r + 1 < config.rows && grid[indexOf(r + 1, c)] == v) return;
      }
    }
    isGameOver = true;
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    final (prevGrid, prevScore, prevBlasted) = _undoStack.removeLast();
    grid = prevGrid;
    score = prevScore;
    totalBlasted = prevBlasted;
    selectedGroup = {};
    isGameOver = false;
    isCleared = false;
    return true;
  }

  Set<int> _floodGroup(int startR, int startC) {
    final target = grid[indexOf(startR, startC)];
    final result = <int>{indexOf(startR, startC)};
    final stack = <(int, int)>[(startR, startC)];
    while (stack.isNotEmpty) {
      final (r, c) = stack.removeLast();
      for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
        final nr = r + dr;
        final nc = c + dc;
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
}
