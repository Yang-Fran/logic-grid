import 'dart:isolate';
import 'dart:math';

import '../../services/puzzle_rating.dart';

enum SlitherlinkVariant { square, hex }

enum SlitherlinkTechLevel {
  basic,
  cornerParity,
  subloopAvoid,
}

class SlitherlinkDifficultyRating {
  const SlitherlinkDifficultyRating({
    required this.difficultyScore,
    required this.label,
    required this.maxTechLevel,
    required this.propagationRounds,
    required this.cornerParitySteps,
    required this.subloopAvoidSteps,
    required this.clueDensity,
  });

  /// Standardized rating in 800..2400 for cross-game ranking.
  final int difficultyScore;

  /// Concise Chinese tier label: 入门 / 进阶 / 熟练 / 专家 / 大师
  final String label;
  final SlitherlinkTechLevel maxTechLevel;
  final int propagationRounds;
  final int cornerParitySteps;
  final int subloopAvoidSteps;
  final double clueDensity;

  String get techSummary => switch (maxTechLevel) {
        SlitherlinkTechLevel.basic => '基础推导',
        SlitherlinkTechLevel.cornerParity => '角偶定式',
        SlitherlinkTechLevel.subloopAvoid => '防闭环推演',
      };

  static String labelForScore(int score) {
    if (score < 1100) return '入门';
    if (score < 1400) return '进阶';
    if (score < 1750) return '熟练';
    if (score < 2050) return '专家';
    return '大师';
  }

  Map<String, dynamic> toJson() => {
        'difficultyScore': difficultyScore,
        'label': label,
        'maxTechLevel': maxTechLevel.index,
        'propagationRounds': propagationRounds,
        'cornerParitySteps': cornerParitySteps,
        'subloopAvoidSteps': subloopAvoidSteps,
        'clueDensity': clueDensity,
      };

  factory SlitherlinkDifficultyRating.fromJson(Map<String, dynamic> json) {
    final score = (json['difficultyScore'] as int).clamp(800, 2400);
    final techIdx = (json['maxTechLevel'] as int?) ?? 0;
    final tech = SlitherlinkTechLevel.values[
        techIdx.clamp(0, SlitherlinkTechLevel.values.length - 1)];
    return SlitherlinkDifficultyRating(
      difficultyScore: score,
      label: (json['label'] as String?) ?? labelForScore(score),
      maxTechLevel: tech,
      propagationRounds: (json['propagationRounds'] as int?) ?? 1,
      cornerParitySteps: (json['cornerParitySteps'] as int?) ?? 0,
      subloopAvoidSteps: (json['subloopAvoidSteps'] as int?) ?? 0,
      clueDensity: ((json['clueDensity'] as num?) ?? 0.5).toDouble(),
    );
  }
}

class SlitherlinkConfig {
  const SlitherlinkConfig({
    required this.id,
    required this.label,
    required this.rows,
    required this.cols,
    this.variant = SlitherlinkVariant.square,
    this.hexRadius = 0,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final int rows;
  final int cols;
  final SlitherlinkVariant variant;
  final int hexRadius;
  final bool isCustom;

  bool get isHex => variant == SlitherlinkVariant.hex;

  int get cellCount =>
      isHex ? 3 * hexRadius * (hexRadius + 1) + 1 : rows * cols;

  static const size5 =
      SlitherlinkConfig(id: '5x5', label: '热身', rows: 5, cols: 5);
  static const size7 =
      SlitherlinkConfig(id: '7x7', label: '标准', rows: 7, cols: 7);
  static const portrait10x7 =
      SlitherlinkConfig(id: '10x7', label: '竖屏', rows: 10, cols: 7);
  static const size10 =
      SlitherlinkConfig(id: '10x10', label: '进阶', rows: 10, cols: 10);

  /// Classic square presets (kept intact for external references like HomeScreen).
  static const presets = <SlitherlinkConfig>[
    size5,
    size7,
    portrait10x7,
    size10,
  ];

  static const hexR2 = SlitherlinkConfig(
    id: 'hex_r2',
    label: '热身',
    rows: 5,
    cols: 5,
    variant: SlitherlinkVariant.hex,
    hexRadius: 2,
  );
  static const hexR3 = SlitherlinkConfig(
    id: 'hex_r3',
    label: '标准',
    rows: 7,
    cols: 7,
    variant: SlitherlinkVariant.hex,
    hexRadius: 3,
  );
  static const hexR4 = SlitherlinkConfig(
    id: 'hex_r4',
    label: '进阶',
    rows: 9,
    cols: 9,
    variant: SlitherlinkVariant.hex,
    hexRadius: 4,
  );
  static const hexR5 = SlitherlinkConfig(
    id: 'hex_r5',
    label: '挑战',
    rows: 11,
    cols: 11,
    variant: SlitherlinkVariant.hex,
    hexRadius: 5,
  );

  static const hexPresets = <SlitherlinkConfig>[
    hexR2,
    hexR3,
    hexR4,
    hexR5,
  ];

  static List<SlitherlinkConfig> presetsFor(SlitherlinkVariant variant) =>
      variant == SlitherlinkVariant.hex ? hexPresets : presets;

  factory SlitherlinkConfig.custom({required int rows, required int cols}) {
    final r = rows.clamp(4, 14);
    final c = cols.clamp(4, 14);
    return SlitherlinkConfig(
      id: 'custom_${r}x$c',
      label: '自定义',
      rows: r,
      cols: c,
      variant: SlitherlinkVariant.square,
      isCustom: true,
    );
  }

  factory SlitherlinkConfig.hexCustom({required int radius}) {
    final r = radius.clamp(2, 6);
    final span = r * 2 + 1;
    return SlitherlinkConfig(
      id: 'custom_hex_r$r',
      label: '自定义',
      rows: span,
      cols: span,
      variant: SlitherlinkVariant.hex,
      hexRadius: r,
      isCustom: true,
    );
  }

  String get recordKey => 'slither_$id';
  String get sizeText => isHex ? '半径 $hexRadius · $cellCount格' : '$rows×$cols';
  String get variantLabel => isHex ? '六边蜂窝' : '经典方格';
  String get displayBadge =>
      isHex ? '六边蜂窝 · $label ($cellCount格)' : (label.contains(sizeText) ? label : '$label · $sizeText');

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'rows': rows,
        'cols': cols,
        'variant': variant.index,
        'hexRadius': hexRadius,
        'isCustom': isCustom,
      };

  factory SlitherlinkConfig.fromJson(Map<String, dynamic> json) {
    final vIdx = (json['variant'] as int?) ?? 0;
    final variant = SlitherlinkVariant.values[
        vIdx.clamp(0, SlitherlinkVariant.values.length - 1)];
    return SlitherlinkConfig(
      id: json['id'] as String,
      label: json['label'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      variant: variant,
      hexRadius: (json['hexRadius'] as int?) ?? 0,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SlitherlinkConfig &&
      id == other.id &&
      rows == other.rows &&
      cols == other.cols &&
      variant == other.variant &&
      hexRadius == other.hexRadius;

  @override
  int get hashCode => Object.hash(id, rows, cols, variant, hexRadius);
}

enum EdgeState { blank, line, cross }

enum SlitherTool { line, cross }

enum EdgeStrokeAction { none, drawLine, eraseLine, drawCross, eraseCross }

/// Normalized planar graph topology shared by Square (0-3) and Hex (0-5) boards.
class SlitherlinkTopology {
  SlitherlinkTopology._({
    required this.variant,
    required this.rows,
    required this.cols,
    required this.hexRadius,
    required this.cellCount,
    required this.vertexCount,
    required this.edgeCount,
    required this.cellEdges,
    required this.cellNeighbors,
    required this.cellVertices,
    required this.edgeV1,
    required this.edgeV2,
    required this.vertexEdges,
    required this.vertexX,
    required this.vertexY,
    required this.cellCenterX,
    required this.cellCenterY,
    required this.cellBorderMask,
    required this.borderSideCount,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
  });

  final SlitherlinkVariant variant;
  final int rows;
  final int cols;
  final int hexRadius;

  final int cellCount;
  final int vertexCount;
  final int edgeCount;

  /// Edges around each cell in clockwise order (4 for square, 6 for hex).
  final List<List<int>> cellEdges;

  /// Neighboring cell across each edge in [cellEdges] (-1 if outer boundary).
  final List<List<int>> cellNeighbors;

  /// Vertices of each cell polygon in clockwise order.
  final List<List<int>> cellVertices;

  /// Endpoints of each edge.
  final List<int> edgeV1;
  final List<int> edgeV2;

  /// Incident edges for each vertex.
  final List<List<int>> vertexEdges;

  /// Normalized geometry coordinates (unit cell width = 1.0 for square, hex radius = 1.0 for hex).
  final List<double> vertexX;
  final List<double> vertexY;
  final List<double> cellCenterX;
  final List<double> cellCenterY;

  /// Bitmask of which outer sides each cell touches (4 sides for square, 6 for hex).
  final List<int> cellBorderMask;
  final int borderSideCount;

  final double minX;
  final double maxX;
  final double minY;
  final double maxY;

  double get width => maxX - minX;
  double get height => maxY - minY;

  bool isOuterCell(int c) => cellBorderMask[c] != 0;

  factory SlitherlinkTopology.build({
    required SlitherlinkVariant variant,
    required int rows,
    required int cols,
    int hexRadius = 0,
  }) {
    if (variant == SlitherlinkVariant.hex) {
      return _buildHex(hexRadius > 0 ? hexRadius : max(2, (rows - 1) ~/ 2));
    }
    return _buildSquare(rows, cols);
  }

  static SlitherlinkTopology _buildSquare(int rows, int cols) {
    final cellCount = rows * cols;
    final vRows = rows + 1;
    final vCols = cols + 1;
    final vertexCount = vRows * vCols;
    final hCount = (rows + 1) * cols;
    final vCount = rows * (cols + 1);
    final edgeCount = hCount + vCount;

    int vId(int vr, int vc) => vr * vCols + vc;
    int hEdgeId(int r, int c) => r * cols + c;
    int vEdgeId(int r, int c) => hCount + r * (cols + 1) + c;

    final vertexX = List<double>.filled(vertexCount, 0);
    final vertexY = List<double>.filled(vertexCount, 0);
    for (var vr = 0; vr < vRows; vr++) {
      for (var vc = 0; vc < vCols; vc++) {
        final id = vId(vr, vc);
        vertexX[id] = vc.toDouble();
        vertexY[id] = vr.toDouble();
      }
    }

    final edgeV1 = List<int>.filled(edgeCount, 0);
    final edgeV2 = List<int>.filled(edgeCount, 0);
    final vertexEdges = List<List<int>>.generate(vertexCount, (_) => <int>[]);

    void addEdge(int eid, int a, int b) {
      edgeV1[eid] = a;
      edgeV2[eid] = b;
      vertexEdges[a].add(eid);
      vertexEdges[b].add(eid);
    }

    for (var r = 0; r <= rows; r++) {
      for (var c = 0; c < cols; c++) {
        addEdge(hEdgeId(r, c), vId(r, c), vId(r, c + 1));
      }
    }
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c <= cols; c++) {
        addEdge(vEdgeId(r, c), vId(r, c), vId(r + 1, c));
      }
    }

    final cellEdges = List<List<int>>.filled(cellCount, const []);
    final cellNeighbors = List<List<int>>.filled(cellCount, const []);
    final cellVertices = List<List<int>>.filled(cellCount, const []);
    final cellCenterX = List<double>.filled(cellCount, 0);
    final cellCenterY = List<double>.filled(cellCount, 0);
    final cellBorderMask = List<int>.filled(cellCount, 0);

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final idx = r * cols + c;
        cellEdges[idx] = [
          hEdgeId(r, c), // top
          vEdgeId(r, c + 1), // right
          hEdgeId(r + 1, c), // bottom
          vEdgeId(r, c), // left
        ];
        cellNeighbors[idx] = [
          r > 0 ? (r - 1) * cols + c : -1,
          c + 1 < cols ? r * cols + (c + 1) : -1,
          r + 1 < rows ? (r + 1) * cols + c : -1,
          c > 0 ? r * cols + (c - 1) : -1,
        ];
        cellVertices[idx] = [
          vId(r, c),
          vId(r, c + 1),
          vId(r + 1, c + 1),
          vId(r + 1, c),
        ];
        cellCenterX[idx] = c + 0.5;
        cellCenterY[idx] = r + 0.5;

        var mask = 0;
        if (r == 0) mask |= 1 << 0;
        if (c == cols - 1) mask |= 1 << 1;
        if (r == rows - 1) mask |= 1 << 2;
        if (c == 0) mask |= 1 << 3;
        cellBorderMask[idx] = mask;
      }
    }

    return SlitherlinkTopology._(
      variant: SlitherlinkVariant.square,
      rows: rows,
      cols: cols,
      hexRadius: 0,
      cellCount: cellCount,
      vertexCount: vertexCount,
      edgeCount: edgeCount,
      cellEdges: cellEdges,
      cellNeighbors: cellNeighbors,
      cellVertices: cellVertices,
      edgeV1: edgeV1,
      edgeV2: edgeV2,
      vertexEdges: vertexEdges,
      vertexX: vertexX,
      vertexY: vertexY,
      cellCenterX: cellCenterX,
      cellCenterY: cellCenterY,
      cellBorderMask: cellBorderMask,
      borderSideCount: 4,
      minX: 0,
      maxX: cols.toDouble(),
      minY: 0,
      maxY: rows.toDouble(),
    );
  }

  static SlitherlinkTopology _buildHex(int radius) {
    final coords = <(int, int)>[];
    final coordToCell = <(int, int), int>{};

    for (var r = -radius; r <= radius; r++) {
      final qMin = max(-radius, -r - radius);
      final qMax = min(radius, -r + radius);
      for (var q = qMin; q <= qMax; q++) {
        coordToCell[(q, r)] = coords.length;
        coords.add((q, r));
      }
    }

    final cellCount = coords.length;
    final sqrt3 = sqrt(3.0);

    // Axial neighbor deltas matching pointy-top edges k=0..5 (angles -30..330 deg).
    const dirs = <(int, int)>[
      (1, 0), // 0: right
      (0, 1), // 1: bottom-right
      (-1, 1), // 2: bottom-left
      (-1, 0), // 3: left
      (0, -1), // 4: top-left
      (1, -1), // 5: top-right
    ];

    final vertexMap = <(int, int), int>{};
    final vertexX = <double>[];
    final vertexY = <double>[];

    int getOrAddVertex(double x, double y) {
      final key = ((x * 1000).round(), (y * 1000).round());
      final existing = vertexMap[key];
      if (existing != null) return existing;
      final id = vertexX.length;
      vertexMap[key] = id;
      vertexX.add(x);
      vertexY.add(y);
      return id;
    }

    final edgeMap = <(int, int), int>{};
    final edgeV1 = <int>[];
    final edgeV2 = <int>[];

    int getOrAddEdge(int a, int b) {
      final u = a < b ? a : b;
      final v = a < b ? b : a;
      final key = (u, v);
      final existing = edgeMap[key];
      if (existing != null) return existing;
      final id = edgeV1.length;
      edgeMap[key] = id;
      edgeV1.add(u);
      edgeV2.add(v);
      return id;
    }

    final cellEdges = List<List<int>>.filled(cellCount, const []);
    final cellNeighbors = List<List<int>>.filled(cellCount, const []);
    final cellVertices = List<List<int>>.filled(cellCount, const []);
    final cellCenterX = List<double>.filled(cellCount, 0);
    final cellCenterY = List<double>.filled(cellCount, 0);
    final cellBorderMask = List<int>.filled(cellCount, 0);

    for (var i = 0; i < cellCount; i++) {
      final (q, r) = coords[i];
      final cx = sqrt3 * (q + r / 2.0);
      final cy = 1.5 * r;
      cellCenterX[i] = cx;
      cellCenterY[i] = cy;

      final verts = List<int>.filled(6, 0);
      for (var k = 0; k < 6; k++) {
        final angle = (60.0 * k - 30.0) * pi / 180.0;
        verts[k] = getOrAddVertex(cx + cos(angle), cy + sin(angle));
      }
      cellVertices[i] = verts;

      final edges = List<int>.filled(6, 0);
      final nbrs = List<int>.filled(6, -1);
      for (var k = 0; k < 6; k++) {
        edges[k] = getOrAddEdge(verts[k], verts[(k + 1) % 6]);
        final (dq, dr) = dirs[k];
        nbrs[k] = coordToCell[(q + dq, r + dr)] ?? -1;
      }
      cellEdges[i] = edges;
      cellNeighbors[i] = nbrs;

      final s = -q - r;
      var mask = 0;
      if (q == radius) mask |= 1 << 0;
      if (r == radius) mask |= 1 << 1;
      if (s == -radius) mask |= 1 << 2;
      if (q == -radius) mask |= 1 << 3;
      if (r == -radius) mask |= 1 << 4;
      if (s == radius) mask |= 1 << 5;
      cellBorderMask[i] = mask;
    }

    final vertexCount = vertexX.length;
    final edgeCount = edgeV1.length;
    final vertexEdges = List<List<int>>.generate(vertexCount, (_) => <int>[]);
    for (var e = 0; e < edgeCount; e++) {
      vertexEdges[edgeV1[e]].add(e);
      vertexEdges[edgeV2[e]].add(e);
    }

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    for (var i = 0; i < vertexCount; i++) {
      if (vertexX[i] < minX) minX = vertexX[i];
      if (vertexX[i] > maxX) maxX = vertexX[i];
      if (vertexY[i] < minY) minY = vertexY[i];
      if (vertexY[i] > maxY) maxY = vertexY[i];
    }

    final span = radius * 2 + 1;
    return SlitherlinkTopology._(
      variant: SlitherlinkVariant.hex,
      rows: span,
      cols: span,
      hexRadius: radius,
      cellCount: cellCount,
      vertexCount: vertexCount,
      edgeCount: edgeCount,
      cellEdges: cellEdges,
      cellNeighbors: cellNeighbors,
      cellVertices: cellVertices,
      edgeV1: edgeV1,
      edgeV2: edgeV2,
      vertexEdges: vertexEdges,
      vertexX: vertexX,
      vertexY: vertexY,
      cellCenterX: cellCenterX,
      cellCenterY: cellCenterY,
      cellBorderMask: cellBorderMask,
      borderSideCount: 6,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
    );
  }
}

class SlitherlinkPuzzle {
  SlitherlinkPuzzle({
    required this.rows,
    required this.cols,
    required this.clues,
    this.variant = SlitherlinkVariant.square,
    this.hexRadius = 0,
    SlitherlinkDifficultyRating? rating,
  }) : rating = rating ??
            _rateClues(
              SlitherlinkTopology.build(
                variant: variant,
                rows: rows,
                cols: cols,
                hexRadius: hexRadius,
              ),
              clues,
            );

  final int rows;
  final int cols;
  final SlitherlinkVariant variant;
  final int hexRadius;

  /// -1 = no clue, 0..3 (square) or 0..5 (hex) = exact number of loop edges around cell.
  final List<int> clues;

  /// Solver-derived standardized puzzle difficulty rating (800..2400).
  final SlitherlinkDifficultyRating rating;

  bool get isHex => variant == SlitherlinkVariant.hex;

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'variant': variant.index,
        'hexRadius': hexRadius,
        'clues': clues,
        'rating': rating.toJson(),
      };

  factory SlitherlinkPuzzle.fromJson(Map<String, dynamic> json) {
    final vIdx = (json['variant'] as int?) ?? 0;
    final variant = SlitherlinkVariant.values[
        vIdx.clamp(0, SlitherlinkVariant.values.length - 1)];
    final ratingMap = json['rating'] as Map<String, dynamic>?;
    return SlitherlinkPuzzle(
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      variant: variant,
      hexRadius: (json['hexRadius'] as int?) ?? 0,
      clues: [for (final v in (json['clues'] as List)) v as int],
      rating: ratingMap != null
          ? SlitherlinkDifficultyRating.fromJson(ratingMap)
          : null,
    );
  }
}

class SlitherlinkGameState {
  SlitherlinkGameState(
    this.puzzle, {
    List<EdgeState>? initialEdges,
  })  : topology = SlitherlinkTopology.build(
          variant: puzzle.variant,
          rows: puzzle.rows,
          cols: puzzle.cols,
          hexRadius: puzzle.hexRadius,
        ),
        edges = initialEdges ??
            List<EdgeState>.filled(
              SlitherlinkTopology.build(
                variant: puzzle.variant,
                rows: puzzle.rows,
                cols: puzzle.cols,
                hexRadius: puzzle.hexRadius,
              ).edgeCount,
              EdgeState.blank,
            ) {
    _checkWin();
  }

  final SlitherlinkPuzzle puzzle;
  final SlitherlinkTopology topology;
  List<EdgeState> edges;
  bool isWon = false;

  final List<List<EdgeState>> _undoStack = [];
  final List<List<EdgeState>> _redoStack = [];

  List<EdgeState>? _strokeSnapshot;
  EdgeStrokeAction _action = EdgeStrokeAction.none;
  int? _lastEdge;
  bool _strokeMutated = false;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  /// 当前撤销栈深度，供 DFS 试探书签定位使用。
  int get undoDepth => _undoStack.length;
  bool get isStrokeActive => _strokeSnapshot != null;
  int? get activeEdge => _lastEdge;

  bool get hasAnyMarks {
    for (final e in edges) {
      if (e != EdgeState.blank) return true;
    }
    return false;
  }

  /// Clears all player lines and crosses on the current puzzle while pushing
  /// an undo snapshot so an accidental clear can be reversed in one tap.
  bool clearAllMarks() {
    if (!hasAnyMarks) return false;
    _undoStack.add(List<EdgeState>.from(edges));
    if (_undoStack.length > 200) _undoStack.removeAt(0);
    _redoStack.clear();
    edges = List<EdgeState>.filled(edges.length, EdgeState.blank);
    isWon = false;
    return true;
  }

  EdgeState getEdge(int edgeId) => edges[edgeId];

  Map<String, dynamic> toJson() => {
        'puzzle': puzzle.toJson(),
        'edges': [for (final e in edges) e.index],
      };

  factory SlitherlinkGameState.fromJson(Map<String, dynamic> json) {
    final p = SlitherlinkPuzzle.fromJson(json['puzzle'] as Map<String, dynamic>);
    final rawEdges = json['edges'] as List?;
    if (rawEdges != null) {
      return SlitherlinkGameState(
        p,
        initialEdges: [for (final v in rawEdges) EdgeState.values[v as int]],
      );
    }
    // Backward compatibility with legacy square saves storing hEdges + vEdges.
    final rawH = (json['hEdges'] as List?) ?? const [];
    final rawV = (json['vEdges'] as List?) ?? const [];
    return SlitherlinkGameState(
      p,
      initialEdges: [
        for (final v in rawH) EdgeState.values[v as int],
        for (final v in rawV) EdgeState.values[v as int],
      ],
    );
  }

  bool beginStroke(int edgeId, SlitherTool tool) {
    if (isWon) return false;
    final curr = edges[edgeId];
    final EdgeStrokeAction action = switch (tool) {
      SlitherTool.line => curr == EdgeState.line
          ? EdgeStrokeAction.eraseLine
          : EdgeStrokeAction.drawLine,
      SlitherTool.cross => switch (curr) {
          EdgeState.blank => EdgeStrokeAction.drawCross,
          EdgeState.cross => EdgeStrokeAction.eraseCross,
          EdgeState.line => EdgeStrokeAction.none,
        },
    };

    _strokeSnapshot = List<EdgeState>.from(edges);
    _action = action;
    _lastEdge = edgeId;
    _strokeMutated = false;
    return _apply(edgeId);
  }

  bool continueStroke(int edgeId) {
    if (_strokeSnapshot == null || edgeId == _lastEdge) return false;
    _lastEdge = edgeId;
    return _apply(edgeId);
  }

  void endStroke() {
    if (_strokeSnapshot == null) return;
    if (_strokeMutated) {
      _undoStack.add(_strokeSnapshot!);
      if (_undoStack.length > 200) _undoStack.removeAt(0);
      _redoStack.clear();
      _checkWin();
    }
    _clearStroke();
  }

  bool cancelStroke() {
    if (_strokeSnapshot == null) return false;
    final mutated = _strokeMutated;
    edges = _strokeSnapshot!;
    _clearStroke();
    return mutated;
  }

  void _clearStroke() {
    _strokeSnapshot = null;
    _action = EdgeStrokeAction.none;
    _lastEdge = null;
    _strokeMutated = false;
  }

  bool _apply(int edgeId) {
    if (_action == EdgeStrokeAction.none) return false;
    final curr = edges[edgeId];
    EdgeState next = curr;
    switch (_action) {
      case EdgeStrokeAction.drawLine:
        next = EdgeState.line;
      case EdgeStrokeAction.eraseLine:
        if (curr == EdgeState.line) next = EdgeState.blank;
      case EdgeStrokeAction.drawCross:
        if (curr == EdgeState.blank) next = EdgeState.cross;
      case EdgeStrokeAction.eraseCross:
        if (curr == EdgeState.cross) next = EdgeState.blank;
      case EdgeStrokeAction.none:
        break;
    }
    if (next != curr) {
      edges[edgeId] = next;
      _strokeMutated = true;
      return true;
    }
    return false;
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    _redoStack.add(List<EdgeState>.from(edges));
    edges = _undoStack.removeLast();
    isWon = false;
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    _undoStack.add(List<EdgeState>.from(edges));
    edges = _redoStack.removeLast();
    _checkWin();
    return true;
  }

  int cellLineCount(int cellId) {
    var n = 0;
    for (final e in topology.cellEdges[cellId]) {
      if (edges[e] == EdgeState.line) n++;
    }
    return n;
  }

  int vertexDegree(int vertexId) {
    var d = 0;
    for (final e in topology.vertexEdges[vertexId]) {
      if (edges[e] == EdgeState.line) d++;
    }
    return d;
  }

  void _checkWin() {
    // 1. All clues must match exact line counts.
    for (var c = 0; c < topology.cellCount; c++) {
      final clue = puzzle.clues[c];
      if (clue >= 0 && cellLineCount(c) != clue) {
        isWon = false;
        return;
      }
    }

    // 2. All drawn edges must form a single simple closed loop.
    var totalActiveVertices = 0;
    int? startVertex;
    for (var v = 0; v < topology.vertexCount; v++) {
      final deg = vertexDegree(v);
      if (deg != 0 && deg != 2) {
        isWon = false;
        return;
      }
      if (deg == 2) {
        startVertex ??= v;
        totalActiveVertices++;
      }
    }

    if (totalActiveVertices == 0 || startVertex == null) {
      isWon = false;
      return;
    }

    // Traverse from startVertex; visited count must equal total degree-2 vertices.
    final visited = <int>{startVertex};
    final stack = <int>[startVertex];
    while (stack.isNotEmpty) {
      final curr = stack.removeLast();
      for (final e in topology.vertexEdges[curr]) {
        if (edges[e] != EdgeState.line) continue;
        final nxt =
            topology.edgeV1[e] == curr ? topology.edgeV2[e] : topology.edgeV1[e];
        if (visited.add(nxt)) stack.add(nxt);
      }
    }

    isWon = visited.length == totalActiveVertices;
  }
}

Future<SlitherlinkPuzzle> generateSlitherlinkAsync(
  SlitherlinkConfig config, {
  int? seed,
}) {
  return Isolate.run(() => generateSlitherlinkSync(config, seed: seed));
}

SlitherlinkPuzzle generateSlitherlinkSync(
  SlitherlinkConfig config, {
  int? seed,
}) {
  final topo = SlitherlinkTopology.build(
    variant: config.variant,
    rows: config.rows,
    cols: config.cols,
    hexRadius: config.hexRadius,
  );
  final total = topo.cellCount;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

  final maxPuzzleAttempts = total <= 64 ? 3 : 2;
  List<int>? bestClues;
  SlitherlinkDifficultyRating? bestRating;
  var bestQuality = double.negativeInfinity;

  for (var attempt = 0; attempt < maxPuzzleAttempts; attempt++) {
    final region = _generateBestLoopRegion(topo, rng);
    final pruned = _pruneClues(topo, region.clues, rng);
    final rating = _rateClues(topo, pruned);

    var keptClues = 0;
    var keptZeros = 0;
    for (final c in pruned) {
      if (c >= 0) {
        keptClues++;
        if (c == 0) keptZeros++;
      }
    }
    final maxZeroCluster = _maxZeroClusterSize(topo, pruned);
    final zeroShare = keptClues == 0 ? 1.0 : keptZeros / keptClues;

    final quality = region.score -
        zeroShare * 60.0 -
        maxZeroCluster * 12.0 +
        (rating.difficultyScore - 800) * 0.015;
    if (quality > bestQuality) {
      bestQuality = quality;
      bestClues = pruned;
      bestRating = rating;
    }

    final acceptableZeroLimit = max(2, (keptClues * 0.22).floor());
    if (keptZeros <= acceptableZeroLimit && maxZeroCluster <= 2) {
      break;
    }
  }

  return SlitherlinkPuzzle(
    rows: topo.rows,
    cols: topo.cols,
    variant: topo.variant,
    hexRadius: topo.hexRadius,
    clues: bestClues!,
    rating: bestRating,
  );
}

class _LoopRegionCandidate {
  const _LoopRegionCandidate({
    required this.clues,
    required this.area,
    required this.sidesTouched,
    required this.quadrantsCovered,
    required this.zeroCount,
    required this.maxZeroCluster,
    required this.score,
  });

  final List<int> clues;
  final int area;
  final int sidesTouched;
  final int quadrantsCovered;
  final int zeroCount;
  final int maxZeroCluster;
  final double score;
}

_LoopRegionCandidate _generateBestLoopRegion(
  SlitherlinkTopology topo,
  Random rng,
) {
  final total = topo.cellCount;
  final maxAttempts = total <= 64 ? 24 : 18;
  final idealMaxZeroCluster = max(3, (total * 0.06).ceil());
  final targetSides = topo.borderSideCount;

  _LoopRegionCandidate? best;

  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    final candidate = _buildSingleLoopRegion(topo, rng);
    if (best == null || candidate.score > best.score) {
      best = candidate;
    }

    final areaRatio = candidate.area / total;
    final zeroRatio = candidate.zeroCount / total;
    final sidesOk = candidate.sidesTouched >=
        (topo.variant == SlitherlinkVariant.hex ? targetSides - 1 : targetSides);
    if (areaRatio >= 0.40 &&
        areaRatio <= 0.70 &&
        sidesOk &&
        candidate.quadrantsCovered == 4 &&
        zeroRatio <= 0.24 &&
        candidate.maxZeroCluster <= idealMaxZeroCluster) {
      return candidate;
    }
  }

  return best!;
}

_LoopRegionCandidate _buildSingleLoopRegion(
  SlitherlinkTopology topo,
  Random rng,
) {
  final total = topo.cellCount;
  final isSquare = topo.variant == SlitherlinkVariant.square;
  final rows = topo.rows;
  final cols = topo.cols;

  final inside = List<bool>.filled(total, false);
  final bfsVis = List<bool>.filled(total, false);
  final bfsQueue = List<int>.filled(total, 0);

  // Pick a starting cell near the interior so growth can expand toward all sides.
  final interiorCandidates = <int>[];
  for (var i = 0; i < total; i++) {
    if (!topo.isOuterCell(i)) interiorCandidates.add(i);
  }
  final startCell = interiorCandidates.isNotEmpty
      ? interiorCandidates[rng.nextInt(interiorCandidates.length)]
      : rng.nextInt(total);
  inside[startCell] = true;

  var minX = topo.cellCenterX[startCell];
  var maxX = minX;
  var minY = topo.cellCenterY[startCell];
  var maxY = minY;
  var touchedMask = topo.cellBorderMask[startCell];

  bool hasPinchAt(int cellId) {
    // Hex grids have max vertex degree 3, so pinch vertices cannot occur.
    if (!isSquare) return false;
    final r = cellId ~/ cols;
    final c = cellId % cols;
    final r0 = max(0, r - 1);
    final r1 = min(rows - 2, r);
    final c0 = max(0, c - 1);
    final c1 = min(cols - 2, c);
    for (var rr = r0; rr <= r1; rr++) {
      for (var cc = c0; cc <= c1; cc++) {
        final a = inside[rr * cols + cc];
        final b = inside[rr * cols + cc + 1];
        final d = inside[(rr + 1) * cols + cc];
        final e = inside[(rr + 1) * cols + cc + 1];
        if (a == e && b == d && a != b) return true;
      }
    }
    return false;
  }

  bool outsideConnected() {
    bfsVis.fillRange(0, total, false);
    var qTail = 0;
    var totalOutside = 0;
    for (var i = 0; i < total; i++) {
      if (!inside[i]) {
        totalOutside++;
        if (topo.isOuterCell(i)) {
          bfsVis[i] = true;
          bfsQueue[qTail++] = i;
        }
      }
    }
    var qHead = 0;
    while (qHead < qTail) {
      final curr = bfsQueue[qHead++];
      for (final ni in topo.cellNeighbors[curr]) {
        if (ni >= 0 && !inside[ni] && !bfsVis[ni]) {
          bfsVis[ni] = true;
          bfsQueue[qTail++] = ni;
        }
      }
    }
    return qTail == totalOutside;
  }

  final minTarget = max(2, (total * 0.44).round());
  final maxTarget = max(minTarget, min(total - 2, (total * 0.64).round()));
  final targetSize = minTarget + rng.nextInt(maxTarget - minTarget + 1);
  var count = 1;

  final frontier = <int>[];
  final weights = <double>[];

  while (count < targetSize) {
    frontier.clear();
    weights.clear();

    for (var i = 0; i < total; i++) {
      if (inside[i]) continue;
      var adjInside = 0;
      for (final ni in topo.cellNeighbors[i]) {
        if (ni >= 0 && inside[ni]) adjInside++;
      }
      if (adjInside == 0) continue;

      // Prefer low-adjacency cells so the loop forms winding tendrils instead of blobs.
      var w = isSquare
          ? switch (adjInside) {
              1 => 10.0,
              2 => 2.8,
              _ => 0.35,
            }
          : switch (adjInside) {
              1 => 11.0,
              2 => 4.2,
              3 => 1.1,
              _ => 0.25,
            };

      final cx = topo.cellCenterX[i];
      final cy = topo.cellCenterY[i];
      if (cx < minX || cx > maxX || cy < minY || cy > maxY) {
        w *= 3.4;
      }

      // Bonus for touching an uncovered outer side.
      final newSides = topo.cellBorderMask[i] & ~touchedMask;
      if (newSides != 0) {
        w *= 2.0;
      }

      frontier.add(i);
      weights.add(w);
    }

    if (frontier.isEmpty) break;

    var added = false;
    var remaining = frontier.length;
    var totalWeight = 0.0;
    for (final w in weights) {
      totalWeight += w;
    }

    while (remaining > 0 && totalWeight > 0) {
      var pickRoll = rng.nextDouble() * totalWeight;
      var chosenPos = 0;
      for (var i = 0; i < remaining; i++) {
        pickRoll -= weights[i];
        if (pickRoll <= 0) {
          chosenPos = i;
          break;
        }
      }

      final pick = frontier[chosenPos];
      inside[pick] = true;
      if (!hasPinchAt(pick) && outsideConnected()) {
        count++;
        final cx = topo.cellCenterX[pick];
        final cy = topo.cellCenterY[pick];
        if (cx < minX) minX = cx;
        if (cx > maxX) maxX = cx;
        if (cy < minY) minY = cy;
        if (cy > maxY) maxY = cy;
        touchedMask |= topo.cellBorderMask[pick];
        added = true;
        break;
      }

      inside[pick] = false;
      totalWeight -= weights[chosenPos];
      remaining--;
      frontier[chosenPos] = frontier[remaining];
      weights[chosenPos] = weights[remaining];
    }

    if (!added) break;
  }

  // Compute exact clues from the loop boundary.
  final clues = List<int>.filled(total, 0);
  var zeroCount = 0;
  var perimeter = 0;
  for (var i = 0; i < total; i++) {
    final me = inside[i];
    var edgeLines = 0;
    for (final ni in topo.cellNeighbors[i]) {
      final other = ni >= 0 ? inside[ni] : false;
      if (other != me) edgeLines++;
    }
    clues[i] = edgeLines;
    if (edgeLines == 0) zeroCount++;
    if (me) perimeter += edgeLines;
  }

  final maxZeroCluster = _maxZeroClusterSize(topo, clues);

  var sidesTouched = 0;
  for (var b = 0; b < topo.borderSideCount; b++) {
    if ((touchedMask & (1 << b)) != 0) sidesTouched++;
  }

  final midX = (topo.minX + topo.maxX) * 0.5;
  final midY = (topo.minY + topo.maxY) * 0.5;
  final quadCounts = [0, 0, 0, 0];
  for (var i = 0; i < total; i++) {
    if (!inside[i]) continue;
    final q = (topo.cellCenterY[i] < midY ? 0 : 2) +
        (topo.cellCenterX[i] < midX ? 0 : 1);
    quadCounts[q]++;
  }
  var quadrantsCovered = 0;
  var minQuad = total;
  for (final qc in quadCounts) {
    if (qc > 0) quadrantsCovered++;
    if (qc < minQuad) minQuad = qc;
  }

  final areaRatio = count / total;
  final spanX = max(1e-6, topo.maxX - topo.minX);
  final spanY = max(1e-6, topo.maxY - topo.minY);
  final bboxCoverage =
      (((maxX - minX) / spanX) * ((maxY - minY) / spanY)).clamp(0.0, 1.0);
  final zeroRatio = zeroCount / total;
  final perimeterDensity = perimeter / total;

  var score = 0.0;
  if (areaRatio >= 0.40 && areaRatio <= 0.70) {
    score += 30.0 - (areaRatio - 0.54).abs() * 40.0;
  } else {
    score -= (areaRatio - 0.54).abs() * 120.0;
  }
  score += (sidesTouched / topo.borderSideCount) * 60.0;
  if (sidesTouched == topo.borderSideCount) score += 20.0;
  score += bboxCoverage * 35.0;
  score += quadrantsCovered * 10.0;
  score += min(minQuad / max(1.0, total * 0.06), 1.0) * 15.0;
  score += perimeterDensity * 10.0;
  score -= zeroRatio * 70.0;
  score -= maxZeroCluster * 4.5;

  return _LoopRegionCandidate(
    clues: clues,
    area: count,
    sidesTouched: sidesTouched,
    quadrantsCovered: quadrantsCovered,
    zeroCount: zeroCount,
    maxZeroCluster: maxZeroCluster,
    score: score,
  );
}

int _maxZeroClusterSize(SlitherlinkTopology topo, List<int> clues) {
  final total = topo.cellCount;
  final vis = List<bool>.filled(total, false);
  final queue = List<int>.filled(total, 0);
  var best = 0;

  for (var i = 0; i < total; i++) {
    if (clues[i] != 0 || vis[i]) continue;
    vis[i] = true;
    var head = 0;
    var tail = 0;
    queue[tail++] = i;
    while (head < tail) {
      final curr = queue[head++];
      for (final ni in topo.cellNeighbors[curr]) {
        if (ni >= 0 && clues[ni] == 0 && !vis[ni]) {
          vis[ni] = true;
          queue[tail++] = ni;
        }
      }
    }
    if (tail > best) best = tail;
  }
  return best;
}

List<int> _pruneClues(
  SlitherlinkTopology topo,
  List<int> fullClues,
  Random rng,
) {
  final clues = List<int>.from(fullClues);

  // Prune clustered 0s first, then isolated 0s, then non-zero clues so 1..5
  // clues carry the logical deduction rather than large patches of 0s.
  final clusteredZeros = <(int idx, int adjZeros, int tie)>[];
  final isolatedZeros = <int>[];
  final nonZeros = <int>[];

  for (var i = 0; i < topo.cellCount; i++) {
    if (clues[i] == 0) {
      var adjZeros = 0;
      for (final ni in topo.cellNeighbors[i]) {
        if (ni >= 0 && clues[ni] == 0) adjZeros++;
      }
      if (adjZeros > 0) {
        clusteredZeros.add((i, adjZeros, rng.nextInt(1 << 20)));
      } else {
        isolatedZeros.add(i);
      }
    } else {
      nonZeros.add(i);
    }
  }

  clusteredZeros.sort((a, b) {
    final cmp = b.$2.compareTo(a.$2);
    return cmp != 0 ? cmp : a.$3.compareTo(b.$3);
  });
  isolatedZeros.shuffle(rng);
  nonZeros.shuffle(rng);

  final order = <int>[
    for (final item in clusteredZeros) item.$1,
    ...isolatedZeros,
    ...nonZeros,
  ];

  for (final idx in order) {
    final saved = clues[idx];
    clues[idx] = -1;
    if (!_solveSlitherlink(topo, clues).solved) {
      clues[idx] = saved;
    }
  }

  return clues;
}

class _SolveMetrics {
  const _SolveMetrics({
    required this.solved,
    required this.propagationRounds,
    required this.cornerParitySteps,
    required this.subloopAvoidSteps,
  });

  final bool solved;
  final int propagationRounds;
  final int cornerParitySteps;
  final int subloopAvoidSteps;
}

SlitherlinkDifficultyRating _rateClues(
  SlitherlinkTopology topo,
  List<int> clues,
) {
  final metrics = _solveSlitherlink(topo, clues);

  var keptClues = 0;
  for (final c in clues) {
    if (c >= 0) keptClues++;
  }
  final clueDensity = topo.cellCount == 0 ? 0.0 : keptClues / topo.cellCount;

  final SlitherlinkTechLevel maxTech;
  if (metrics.subloopAvoidSteps > 0) {
    maxTech = SlitherlinkTechLevel.subloopAvoid;
  } else if (metrics.cornerParitySteps > 0) {
    maxTech = SlitherlinkTechLevel.cornerParity;
  } else {
    maxTech = SlitherlinkTechLevel.basic;
  }

  var score = 800.0;

  // 1. Technique tier & frequency (primary driver).
  switch (maxTech) {
    case SlitherlinkTechLevel.basic:
      break;
    case SlitherlinkTechLevel.cornerParity:
      score += 220.0 + min(metrics.cornerParitySteps, 18) * 14.0;
    case SlitherlinkTechLevel.subloopAvoid:
      score += 460.0 +
          min(metrics.cornerParitySteps, 16) * 10.0 +
          min(metrics.subloopAvoidSteps, 12) * 36.0;
  }

  // 2. Deduction chain depth (propagation rounds).
  score += min(metrics.propagationRounds, 36) * 14.0;

  // 3. Clue sparsity & topology complexity (secondary modifiers).
  score += (1.0 - clueDensity).clamp(0.0, 0.85) * 180.0;
  if (topo.variant == SlitherlinkVariant.hex) {
    score += 120.0;
  }
  score += min(topo.cellCount, 120) * 1.5;

  final clamped = score.round().clamp(800, 2400);
  return SlitherlinkDifficultyRating(
    difficultyScore: clamped,
    label: SlitherlinkDifficultyRating.labelForScore(clamped),
    maxTechLevel: maxTech,
    propagationRounds: metrics.propagationRounds,
    cornerParitySteps: metrics.cornerParitySteps,
    subloopAvoidSteps: metrics.subloopAvoidSteps,
    clueDensity: clueDensity,
  );
}

_SolveMetrics _solveSlitherlink(SlitherlinkTopology topo, List<int> clues) {
  // 0 = unknown, 1 = line, 2 = cross
  final totalEdges = topo.edgeCount;
  final state = List<int>.filled(totalEdges, 0);
  var decided = 0;

  bool setEdge(int e, int val) {
    if (state[e] != 0) return false;
    state[e] = val;
    decided++;
    return true;
  }

  var rounds = 0;
  var cornerParitySteps = 0;
  var subloopAvoidSteps = 0;

  var progressed = true;
  while (progressed && decided < totalEdges) {
    progressed = false;
    rounds++;

    // Rule 1: Basic cell clue propagation.
    for (var c = 0; c < topo.cellCount; c++) {
      final clue = clues[c];
      if (clue < 0) continue;

      final cEdges = topo.cellEdges[c];
      var lines = 0;
      var unk = 0;
      for (final e in cEdges) {
        final s = state[e];
        if (s == 1) {
          lines++;
        } else if (s == 0) {
          unk++;
        }
      }
      if (unk == 0) continue;

      if (lines == clue) {
        for (final e in cEdges) {
          if (setEdge(e, 2)) progressed = true;
        }
      } else if (lines + unk == clue) {
        for (final e in cEdges) {
          if (setEdge(e, 1)) progressed = true;
        }
      }
    }

    // Rule 2: Vertex degree rules (0 or 2 only, no dead ends, no branches).
    for (var v = 0; v < topo.vertexCount; v++) {
      final inc = topo.vertexEdges[v];
      var lines = 0;
      var unk = 0;
      for (final e in inc) {
        final s = state[e];
        if (s == 1) {
          lines++;
        } else if (s == 0) {
          unk++;
        }
      }
      if (unk == 0) continue;

      if (lines == 2) {
        for (final e in inc) {
          if (setEdge(e, 2)) progressed = true;
        }
      } else if (lines == 1 && unk == 1) {
        for (final e in inc) {
          if (setEdge(e, 1)) progressed = true;
        }
      } else if (lines == 0 && unk == 1) {
        for (final e in inc) {
          if (setEdge(e, 2)) progressed = true;
        }
      }
    }

    // Rule 1b (Tier 2): Bound-corner parity only when basic rules stall.
    if (!progressed && decided < totalEdges) {
      for (var c = 0; c < topo.cellCount; c++) {
        final clue = clues[c];
        if (clue < 0) continue;

        final cEdges = topo.cellEdges[c];
        final cVerts = topo.cellVertices[c];
        final kLen = cEdges.length;

        var lines = 0;
        var unk = 0;
        for (final e in cEdges) {
          final s = state[e];
          if (s == 1) {
            lines++;
          } else if (s == 0) {
            unk++;
          }
        }
        if (unk < 2) continue;

        // Edge (k - 1) and edge k meet at vertex cVerts[k].
        for (var k = 0; k < kLen; k++) {
          final e1 = cEdges[(k + kLen - 1) % kLen];
          final e2 = cEdges[k];
          if (state[e1] != 0 || state[e2] != 0) continue;

          final v = cVerts[k];
          var vLines = 0;
          var vUnk = 0;
          for (final ve in topo.vertexEdges[v]) {
            final s = state[ve];
            if (s == 1) {
              vLines++;
            } else if (s == 0) {
              vUnk++;
            }
          }
          if (vLines != 0 || vUnk != 2) continue;

          // e1 and e2 are the ONLY 2 unknown edges at vertex v -> they must be both line or both cross.
          if (lines + 2 > clue) {
            var applied = false;
            if (setEdge(e1, 2)) applied = true;
            if (setEdge(e2, 2)) applied = true;
            if (applied) {
              progressed = true;
              cornerParitySteps++;
              unk -= 2;
            }
          } else if (lines + unk - 2 < clue) {
            var applied = false;
            if (setEdge(e1, 1)) applied = true;
            if (setEdge(e2, 1)) applied = true;
            if (applied) {
              progressed = true;
              cornerParitySteps++;
              lines += 2;
              unk -= 2;
            }
          }
        }
      }
    }

    // Rule 3 (Tier 3): Avoid premature sub-loops when other line segments exist.
    if (!progressed && decided < totalEdges) {
      final prunedCount = _prunePrematureSubloops(topo, state, setEdge);
      if (prunedCount > 0) {
        progressed = true;
        subloopAvoidSteps += prunedCount;
      }
    }
  }

  return _SolveMetrics(
    solved: decided == totalEdges,
    propagationRounds: rounds,
    cornerParitySteps: cornerParitySteps,
    subloopAvoidSteps: subloopAvoidSteps,
  );
}

int _prunePrematureSubloops(
  SlitherlinkTopology topo,
  List<int> state,
  bool Function(int edgeId, int val) setEdge,
) {
  var totalLines = 0;
  for (final s in state) {
    if (s == 1) totalLines++;
  }
  if (totalLines < 3) return 0;

  final vCount = topo.vertexCount;
  final comp = List<int>.filled(vCount, -1);
  final compEdges = <int>[];
  final queue = List<int>.filled(vCount, 0);
  var compId = 0;

  for (var start = 0; start < vCount; start++) {
    if (comp[start] != -1) continue;
    var hasLine = false;
    for (final e in topo.vertexEdges[start]) {
      if (state[e] == 1) {
        hasLine = true;
        break;
      }
    }
    if (!hasLine) continue;

    comp[start] = compId;
    var head = 0;
    var tail = 0;
    queue[tail++] = start;
    var degSum = 0;
    while (head < tail) {
      final curr = queue[head++];
      for (final e in topo.vertexEdges[curr]) {
        if (state[e] != 1) continue;
        degSum++;
        final nxt =
            topo.edgeV1[e] == curr ? topo.edgeV2[e] : topo.edgeV1[e];
        if (comp[nxt] == -1) {
          comp[nxt] = compId;
          queue[tail++] = nxt;
        }
      }
    }
    compEdges.add(degSum ~/ 2);
    compId++;
  }

  if (compId < 2) return 0;

  var pruned = 0;
  for (var e = 0; e < topo.edgeCount; e++) {
    if (state[e] != 0) continue;
    final a = comp[topo.edgeV1[e]];
    if (a != -1 && a == comp[topo.edgeV2[e]] && compEdges[a] < totalLines) {
      if (setEdge(e, 2)) pruned++;
    }
  }
  return pruned;
}

/// 数回原始难度分（800–2400）到统一 Elo 量纲的标定曲线。
///
/// 锚点由 `scripts/calibrate_rating.dart` 对方形与六边形全部规格批量采样后
/// 按分位数生成。
final RatingCalibration slitherlinkRatingCalibration =
    RatingCalibration(const [
  RatingAnchor(1333, 800),
  RatingAnchor(1712, 1000),
  RatingAnchor(2010, 1250),
  RatingAnchor(2239, 1550),
  RatingAnchor(2389, 1900),
]);

/// 把数回求解器的难度评级转换为跨游戏统一的 [PuzzleRating]。
///
/// [SlitherlinkDifficultyRating.difficultyScore] 保留在 [PuzzleRating.rawScore]
/// 中，不再直接对外展示。
PuzzleRating toPuzzleRating(SlitherlinkDifficultyRating rating) {
  return slitherlinkRatingCalibration.apply(
    rating.difficultyScore,
    factors: {
      'maxTechLevel': rating.maxTechLevel.index,
      'propagationRounds': rating.propagationRounds,
      'cornerParitySteps': rating.cornerParitySteps,
      'subloopAvoidSteps': rating.subloopAvoidSteps,
      'clueDensity': rating.clueDensity,
    },
  );
}
