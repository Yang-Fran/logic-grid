import 'dart:collection';
import 'dart:math';

enum SnakeVariant {
  walled('经典边界', '撞到四周墙壁或自身即结束，考验空间规划'),
  wrap('穿墙循环', '穿过边界会从对面出现，专注盘绕与冲刺高分');

  const SnakeVariant(this.label, this.description);

  final String label;
  final String description;
}

class SnakeConfig {
  const SnakeConfig({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.rows,
    required this.cols,
    required this.stepMs,
    required this.variant,
  });

  final String id;
  final String label;
  final String subtitle;
  final int rows;
  final int cols;
  final int stepMs;
  final SnakeVariant variant;

  static List<SnakeConfig> presetsFor(SnakeVariant v) => [
        SnakeConfig(
          id: '${v.name}_chill',
          label: '休闲节奏',
          subtitle: '18×18 · 舒缓移速',
          rows: 18,
          cols: 18,
          stepMs: 165,
          variant: v,
        ),
        SnakeConfig(
          id: '${v.name}_standard',
          label: '标准模式',
          subtitle: '20×20 · 经典速度',
          rows: 20,
          cols: 20,
          stepMs: 120,
          variant: v,
        ),
        SnakeConfig(
          id: '${v.name}_turbo',
          label: '极速挑战',
          subtitle: '22×22 · 极限反应',
          rows: 22,
          cols: 22,
          stepMs: 82,
          variant: v,
        ),
      ];

  String get recordKey => 'snake_$id';
}

enum SnakeDir { up, down, left, right }

enum SnakeStepResult { none, moved, ate, gameOver, won }

class SnakeEngine {
  SnakeEngine(this.config, {int? seed}) : _rng = Random(seed) {
    final startR = config.rows ~/ 2;
    final startC = config.cols ~/ 2;
    body = [
      (startR, startC),
      (startR, startC - 1),
      (startR, startC - 2),
    ];
    _spawnFood();
  }

  final SnakeConfig config;
  final Random _rng;

  late List<(int, int)> body;
  SnakeDir direction = SnakeDir.right;
  final Queue<SnakeDir> _inputQueue = Queue<SnakeDir>();
  (int, int)? food;

  int score = 0;
  int applesEaten = 0;
  bool isGameOver = false;
  bool isWon = false;
  bool isPaused = false;

  int get length => body.length;

  /// Queues a turn (up to 2 buffered inputs so rapid "right -> down" swipes
  /// never get dropped or cause accidental 180-degree self-collisions!).
  void queueDirection(SnakeDir next) {
    if (isGameOver || isWon || isPaused) return;
    final ref = _inputQueue.isEmpty ? direction : _inputQueue.last;
    if (next == ref || _isOpposite(ref, next)) return;
    if (_inputQueue.length < 2) {
      _inputQueue.addLast(next);
    }
  }

  bool _isOpposite(SnakeDir a, SnakeDir b) =>
      (a == SnakeDir.up && b == SnakeDir.down) ||
      (a == SnakeDir.down && b == SnakeDir.up) ||
      (a == SnakeDir.left && b == SnakeDir.right) ||
      (a == SnakeDir.right && b == SnakeDir.left);

  SnakeStepResult step() {
    if (isGameOver || isWon || isPaused) return SnakeStepResult.none;

    if (_inputQueue.isNotEmpty) {
      direction = _inputQueue.removeFirst();
    }

    final head = body.first;
    var nr = head.$1;
    var nc = head.$2;
    switch (direction) {
      case SnakeDir.up:
        nr--;
      case SnakeDir.down:
        nr++;
      case SnakeDir.left:
        nc--;
      case SnakeDir.right:
        nc++;
    }

    if (config.variant == SnakeVariant.wrap) {
      nr = (nr + config.rows) % config.rows;
      nc = (nc + config.cols) % config.cols;
    } else {
      if (nr < 0 || nr >= config.rows || nc < 0 || nc >= config.cols) {
        isGameOver = true;
        return SnakeStepResult.gameOver;
      }
    }

    final nextHead = (nr, nc);
    final willEat = food == nextHead;

    // Tail vacates its cell unless eating this step.
    final checkLen = willEat ? body.length : body.length - 1;
    for (var i = 0; i < checkLen; i++) {
      if (body[i] == nextHead) {
        isGameOver = true;
        return SnakeStepResult.gameOver;
      }
    }

    body.insert(0, nextHead);
    if (willEat) {
      applesEaten++;
      score += 10;
      if (body.length == config.rows * config.cols) {
        food = null;
        isWon = true;
        return SnakeStepResult.won;
      }
      _spawnFood();
      return SnakeStepResult.ate;
    } else {
      body.removeLast();
      return SnakeStepResult.moved;
    }
  }

  void _spawnFood() {
    final occupied = body.toSet();
    final empty = <(int, int)>[];
    for (var r = 0; r < config.rows; r++) {
      for (var c = 0; c < config.cols; c++) {
        if (!occupied.contains((r, c))) empty.add((r, c));
      }
    }
    if (empty.isEmpty) {
      food = null;
    } else {
      food = empty[_rng.nextInt(empty.length)];
    }
  }
}
