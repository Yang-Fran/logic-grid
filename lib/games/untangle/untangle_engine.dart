import 'dart:math';

class UntangleConfig {
  const UntangleConfig({
    required this.id,
    required this.label,
    required this.nodeCount,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final int nodeCount;
  final bool isCustom;

  static const n7 = UntangleConfig(id: 'n7', label: '热身', nodeCount: 7);
  static const n10 = UntangleConfig(id: 'n10', label: '标准', nodeCount: 10);
  static const n15 = UntangleConfig(id: 'n15', label: '进阶', nodeCount: 15);
  static const n20 = UntangleConfig(id: 'n20', label: '烧脑', nodeCount: 20);
  static const n25 = UntangleConfig(id: 'n25', label: '大师', nodeCount: 25);

  static const presets = <UntangleConfig>[n7, n10, n15, n20, n25];

  factory UntangleConfig.custom(int nodeCount) {
    final n = nodeCount.clamp(6, 30);
    return UntangleConfig(
      id: 'custom_$n',
      label: '自定义',
      nodeCount: n,
      isCustom: true,
    );
  }

  String get recordKey => 'untangle_$id';
  String get sizeText => '$nodeCount 节点';

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'nodeCount': nodeCount,
        'isCustom': isCustom,
      };

  factory UntangleConfig.fromJson(Map<String, dynamic> json) {
    return UntangleConfig(
      id: json['id'] as String,
      label: json['label'] as String,
      nodeCount: json['nodeCount'] as int,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UntangleConfig &&
      id == other.id &&
      nodeCount == other.nodeCount;

  @override
  int get hashCode => Object.hash(id, nodeCount);
}

class UntanglePoint {
  UntanglePoint(this.x, this.y);

  double x;
  double y;

  UntanglePoint copy() => UntanglePoint(x, y);

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  factory UntanglePoint.fromJson(Map<String, dynamic> json) => UntanglePoint(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      );
}

class UntangleGameState {
  UntangleGameState({
    required this.nodes,
    required this.edges,
    this.moves = 0,
  }) {
    edgeCrossed = List<bool>.filled(edges.length, false);
    recomputeCrossings();
  }

  /// Normalized [0..1] coordinates.
  List<UntanglePoint> nodes;
  final List<(int, int)> edges;
  int moves;

  late List<bool> edgeCrossed;
  int crossingCount = 0;
  bool isWon = false;

  int? draggingNode;
  UntanglePoint? _dragStartPos;

  final List<(int, UntanglePoint)> _undoStack = [];
  final List<(int, UntanglePoint)> _redoStack = [];

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  /// 当前撤销栈深度，供 DFS 试探书签定位使用。
  int get undoDepth => _undoStack.length;

  Map<String, dynamic> toJson() => {
        'nodes': [for (final n in nodes) n.toJson()],
        'edges': [
          for (final (a, b) in edges) [a, b],
        ],
        'moves': moves,
      };

  factory UntangleGameState.fromJson(Map<String, dynamic> json) {
    return UntangleGameState(
      nodes: [
        for (final n in (json['nodes'] as List))
          UntanglePoint.fromJson(n as Map<String, dynamic>),
      ],
      edges: [
        for (final e in (json['edges'] as List))
          ((e as List)[0] as int, e[1] as int),
      ],
      moves: (json['moves'] as int?) ?? 0,
    );
  }

  void beginDrag(int nodeIndex) {
    if (isWon) return;
    draggingNode = nodeIndex;
    _dragStartPos = nodes[nodeIndex].copy();
  }

  void updateDrag(double normX, double normY) {
    final idx = draggingNode;
    if (idx == null) return;
    nodes[idx].x = normX.clamp(0.05, 0.95);
    nodes[idx].y = normY.clamp(0.05, 0.95);
    recomputeCrossings();
  }

  bool endDrag() {
    final idx = draggingNode;
    final start = _dragStartPos;
    draggingNode = null;
    _dragStartPos = null;
    if (idx == null || start == null) return false;

    final moved = (nodes[idx].x - start.x).abs() > 0.004 ||
        (nodes[idx].y - start.y).abs() > 0.004;
    if (moved) {
      _undoStack.add((idx, start));
      if (_undoStack.length > 200) _undoStack.removeAt(0);
      _redoStack.clear();
      moves++;
    }
    recomputeCrossings();
    if (crossingCount == 0) {
      isWon = true;
    }
    return moved;
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    final (idx, oldPos) = _undoStack.removeLast();
    _redoStack.add((idx, nodes[idx].copy()));
    nodes[idx] = oldPos;
    isWon = false;
    recomputeCrossings();
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    final (idx, nextPos) = _redoStack.removeLast();
    _undoStack.add((idx, nodes[idx].copy()));
    nodes[idx] = nextPos;
    recomputeCrossings();
    if (crossingCount == 0) isWon = true;
    return true;
  }

  void recomputeCrossings() {
    for (var i = 0; i < edgeCrossed.length; i++) {
      edgeCrossed[i] = false;
    }
    var count = 0;
    for (var i = 0; i < edges.length; i++) {
      final (a1, b1) = edges[i];
      final p1 = nodes[a1];
      final p2 = nodes[b1];
      for (var j = i + 1; j < edges.length; j++) {
        final (a2, b2) = edges[j];
        if (a1 == a2 || a1 == b2 || b1 == a2 || b1 == b2) continue;
        if (_segmentsIntersect(p1, p2, nodes[a2], nodes[b2])) {
          edgeCrossed[i] = true;
          edgeCrossed[j] = true;
          count++;
        }
      }
    }
    crossingCount = count;
  }
}

/// Generates a guaranteed-planar graph and scrambles its vertices on a circle.
UntangleGameState generateUntanglePuzzle(
  UntangleConfig config, {
  int? seed,
}) {
  final n = config.nodeCount;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

  // 1. Sample N well-spaced planar solution points in [0.1, 0.9]^2.
  final solPts = <UntanglePoint>[];
  final minDist = 0.65 / sqrt(n);
  var guard = 0;
  while (solPts.length < n && guard < n * 200) {
    guard++;
    final x = 0.08 + rng.nextDouble() * 0.84;
    final y = 0.08 + rng.nextDouble() * 0.84;
    var ok = true;
    for (final p in solPts) {
      final dx = p.x - x;
      final dy = p.y - y;
      if (dx * dx + dy * dy < minDist * minDist * 0.5) {
        ok = false;
        break;
      }
    }
    if (ok) solPts.add(UntanglePoint(x, y));
  }
  while (solPts.length < n) {
    solPts.add(
      UntanglePoint(
        0.08 + rng.nextDouble() * 0.84,
        0.08 + rng.nextDouble() * 0.84,
      ),
    );
  }

  // 2. Greedy planar triangulation: add edges in ascending length if non-crossing.
  final candidates = <(int, int, double)>[];
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final dx = solPts[i].x - solPts[j].x;
      final dy = solPts[i].y - solPts[j].y;
      candidates.add((i, j, dx * dx + dy * dy));
    }
  }
  candidates.sort((a, b) => a.$3.compareTo(b.$3));

  final edges = <(int, int)>[];
  for (final (u, v, _) in candidates) {
    var crosses = false;
    for (final (a, b) in edges) {
      if (u == a || u == b || v == a || v == b) continue;
      if (_segmentsIntersect(solPts[u], solPts[v], solPts[a], solPts[b])) {
        crosses = true;
        break;
      }
    }
    if (!crosses) {
      edges.add((u, v));
    }
  }

  // Trim a tiny fraction (~15%) of longest edges while keeping every node degree >= 2
  // so the graph feels crisp rather than overly cluttered.
  final deg = List<int>.filled(n, 0);
  for (final (u, v) in edges) {
    deg[u]++;
    deg[v]++;
  }
  final targetTrim = (edges.length * 0.15).floor();
  var trimmed = 0;
  for (var i = edges.length - 1; i >= 0 && trimmed < targetTrim; i--) {
    final (u, v) = edges[i];
    if (deg[u] > 3 && deg[v] > 3) {
      edges.removeAt(i);
      deg[u]--;
      deg[v]--;
      trimmed++;
    }
  }

  // 3. Scramble vertices onto a circle, ensuring at least a few crossings exist!
  final perm = List<int>.generate(n, (i) => i);
  List<UntanglePoint> scrambled = [];
  for (var attempt = 0; attempt < 20; attempt++) {
    perm.shuffle(rng);
    scrambled = List<UntanglePoint>.filled(n, UntanglePoint(0.5, 0.5));
    for (var i = 0; i < n; i++) {
      final angle = -pi / 2 + (2 * pi * i) / n;
      scrambled[perm[i]] = UntanglePoint(
        0.5 + 0.40 * cos(angle),
        0.5 + 0.40 * sin(angle),
      );
    }
    final state = UntangleGameState(nodes: scrambled, edges: edges);
    if (state.crossingCount > 0) return state;
  }

  return UntangleGameState(nodes: scrambled, edges: edges);
}

bool _segmentsIntersect(
  UntanglePoint a,
  UntanglePoint b,
  UntanglePoint c,
  UntanglePoint d,
) {
  final o1 = _cross(a, b, c);
  final o2 = _cross(a, b, d);
  final o3 = _cross(c, d, a);
  final o4 = _cross(c, d, b);

  const eps = 1e-9;
  if (((o1 > eps && o2 < -eps) || (o1 < -eps && o2 > eps)) &&
      ((o3 > eps && o4 < -eps) || (o3 < -eps && o4 > eps))) {
    return true;
  }
  return false;
}

double _cross(UntanglePoint a, UntanglePoint b, UntanglePoint c) {
  return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
}
