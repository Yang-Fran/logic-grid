import 'dart:math';

class PolyominoConfig {
  const PolyominoConfig({
    required this.id,
    required this.label,
    required this.rows,
    required this.cols,
    this.isDailyBlocked = false,
  });

  final String id;
  final String label;
  final int rows;
  final int cols;
  final bool isDailyBlocked;

  static const s4x4 =
      PolyominoConfig(id: '4x4', label: '入门', rows: 4, cols: 4);
  static const s5x5 =
      PolyominoConfig(id: '5x5', label: '经典', rows: 5, cols: 5);
  static const s6x5 =
      PolyominoConfig(id: '6x5', label: '进阶', rows: 6, cols: 5);
  static const daily = PolyominoConfig(
    id: 'daily_6x5',
    label: '今日留空',
    rows: 6,
    cols: 5,
    isDailyBlocked: true,
  );

  static const presets = <PolyominoConfig>[s4x4, s5x5, s6x5, daily];

  String get recordKey => 'polyomino_$id';
  String get sizeText => '$rows×$cols';
  String get displayBadge => '$label · $sizeText';
}

class PolyominoPiece {
  PolyominoPiece({
    required this.id,
    required List<(int, int)> cells,
  }) : cells = _normalize(cells);

  final int id;
  List<(int, int)> cells; // relative (r, c) normalized so min r,c = 0

  static List<(int, int)> _normalize(List<(int, int)> pts) {
    var minR = 999;
    var minC = 999;
    for (final p in pts) {
      if (p.$1 < minR) minR = p.$1;
      if (p.$2 < minC) minC = p.$2;
    }
    final res = [for (final p in pts) (p.$1 - minR, p.$2 - minC)];
    res.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return res;
  }

  int get height {
    var m = 0;
    for (final p in cells) {
      if (p.$1 + 1 > m) m = p.$1 + 1;
    }
    return m;
  }

  int get width {
    var m = 0;
    for (final p in cells) {
      if (p.$2 + 1 > m) m = p.$2 + 1;
    }
    return m;
  }

  void rotateCW() {
    cells = _normalize([for (final p in cells) (p.$2, -p.$1)]);
  }

  void flipH() {
    cells = _normalize([for (final p in cells) (p.$1, -p.$2)]);
  }
}

class PolyominoGameState {
  PolyominoGameState({
    required this.rows,
    required this.cols,
    required this.pieces,
    this.blockedIndex,
    this.blockedLabel,
  }) : board = List<int>.filled(rows * cols, -1) {
    if (blockedIndex != null) {
      board[blockedIndex!] = -2; // -2 = blocked reserved cell
    }
  }

  final int rows;
  final int cols;
  final List<PolyominoPiece> pieces;
  final int? blockedIndex;
  final String? blockedLabel;

  /// -1 = empty, -2 = blocked, >=0 = piece.id
  final List<int> board;
  final Set<int> placedIds = {};
  int? selectedPieceId;
  bool isWon = false;

  int get placedCount => placedIds.length;
  bool get hasAnyPlaced => placedIds.isNotEmpty;

  PolyominoPiece? get selectedPiece {
    if (selectedPieceId == null) return null;
    for (final p in pieces) {
      if (p.id == selectedPieceId) return p;
    }
    return null;
  }

  bool canPlace(PolyominoPiece piece, int anchorR, int anchorC) {
    for (final cell in piece.cells) {
      final r = anchorR + cell.$1;
      final c = anchorC + cell.$2;
      if (r < 0 || r >= rows || c < 0 || c >= cols) return false;
      final v = board[r * cols + c];
      if (v != -1 && v != piece.id) return false;
    }
    return true;
  }

  bool placePieceAtExactAnchor(PolyominoPiece piece, int anchorR, int anchorC) {
    if (isWon || !canPlace(piece, anchorR, anchorC)) return false;
    removePiece(piece.id);
    for (final cell in piece.cells) {
      board[(anchorR + cell.$1) * cols + (anchorC + cell.$2)] = piece.id;
    }
    placedIds.add(piece.id);
    selectedPieceId = null;
    for (final p in pieces) {
      if (!placedIds.contains(p.id)) {
        selectedPieceId = p.id;
        break;
      }
    }
    _checkWin();
    return true;
  }

  bool placeSelectedAt(int tapR, int tapC) {
    final piece = selectedPiece;
    if (isWon || piece == null) return false;

    // Try anchoring near the tapped cell (centering piece around tap first, then exact)
    final offR = piece.height ~/ 2;
    final offC = piece.width ~/ 2;
    final candidates = <(int, int)>[
      (tapR - offR, tapC - offC),
      (tapR, tapC),
      for (final cell in piece.cells) (tapR - cell.$1, tapC - cell.$2),
    ];

    for (final (ar, ac) in candidates) {
      if (canPlace(piece, ar, ac)) {
        removePiece(piece.id);
        for (final cell in piece.cells) {
          board[(ar + cell.$1) * cols + (ac + cell.$2)] = piece.id;
        }
        placedIds.add(piece.id);
        // Auto-select next unplaced piece for smooth flow
        selectedPieceId = null;
        for (final p in pieces) {
          if (!placedIds.contains(p.id)) {
            selectedPieceId = p.id;
            break;
          }
        }
        _checkWin();
        return true;
      }
    }
    return false;
  }

  bool removePiece(int pieceId) {
    if (!placedIds.remove(pieceId)) return false;
    for (var i = 0; i < board.length; i++) {
      if (board[i] == pieceId) board[i] = -1;
    }
    isWon = false;
    return true;
  }

  void clearBoard() {
    for (var i = 0; i < board.length; i++) {
      if (board[i] >= 0) board[i] = -1;
    }
    placedIds.clear();
    isWon = false;
    if (pieces.isNotEmpty) selectedPieceId = pieces.first.id;
  }

  void _checkWin() {
    for (final v in board) {
      if (v == -1) return;
    }
    isWon = true;
  }
}

/// Generates a 100% solvable polyomino packing puzzle by partitioning the
/// exact board (minus optional daily blocked cell) into connected 3–5 cell pieces.
PolyominoGameState generatePolyominoPuzzle(PolyominoConfig config, {int? seed}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final now = DateTime.now();

  final effectiveSeed = config.isDailyBlocked
      ? (now.year * 10000 + now.month * 100 + now.day)
      : (seed ?? now.microsecondsSinceEpoch);
  final rng = Random(effectiveSeed);

  int? blockedIdx;
  String? blockedLabel;
  if (config.isDailyBlocked) {
    blockedIdx = (now.day - 1) % total;
    blockedLabel = '${now.day}日';
  }

  final owner = List<int>.filled(total, -1);
  if (blockedIdx != null) owner[blockedIdx] = -2;

  var nextId = 0;
  final dirs = const [(-1, 0), (1, 0), (0, -1), (0, 1)];

  while (true) {
    final start = owner.indexOf(-1);
    if (start == -1) break;
    final id = nextId++;
    final targetSize = 3 + rng.nextInt(3); // 3, 4, or 5
    final pieceCells = <int>[start];
    owner[start] = id;

    while (pieceCells.length < targetSize) {
      final frontier = <int>[];
      for (final idx in pieceCells) {
        final r = idx ~/ cols;
        final c = idx % cols;
        for (final (dr, dc) in dirs) {
          final nr = r + dr;
          final nc = c + dc;
          if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
            final nIdx = nr * cols + nc;
            if (owner[nIdx] == -1 && !frontier.contains(nIdx)) {
              frontier.add(nIdx);
            }
          }
        }
      }
      if (frontier.isEmpty) break;
      final pick = frontier[rng.nextInt(frontier.length)];
      owner[pick] = id;
      pieceCells.add(pick);
    }
  }

  // Merge any tiny 1–2 cell orphan pieces into an adjacent piece so every piece feels crisp
  final groups = <int, List<int>>{};
  for (var i = 0; i < total; i++) {
    final id = owner[i];
    if (id >= 0) groups.putIfAbsent(id, () => []).add(i);
  }
  final smallIds = [
    for (final e in groups.entries)
      if (e.value.length <= 2) e.key,
  ];
  for (final sid in smallIds) {
    final cells = groups[sid];
    if (cells == null || cells.isEmpty) continue;
    int? neighborId;
    var bestLen = 999;
    for (final idx in cells) {
      final r = idx ~/ cols;
      final c = idx % cols;
      for (final (dr, dc) in dirs) {
        final nr = r + dr;
        final nc = c + dc;
        if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
          final nid = owner[nr * cols + nc];
          if (nid >= 0 && nid != sid && groups.containsKey(nid)) {
            if (groups[nid]!.length < bestLen) {
              bestLen = groups[nid]!.length;
              neighborId = nid;
            }
          }
        }
      }
    }
    if (neighborId != null) {
      for (final idx in cells) {
        owner[idx] = neighborId;
        groups[neighborId]!.add(idx);
      }
      groups.remove(sid);
    }
  }

  // Build normalized, randomly rotated/flipped pieces
  final pieces = <PolyominoPiece>[];
  var pid = 0;
  for (final cellIdxs in groups.values) {
    final p = PolyominoPiece(
      id: pid++,
      cells: [for (final idx in cellIdxs) (idx ~/ cols, idx % cols)],
    );
    final rots = rng.nextInt(4);
    for (var i = 0; i < rots; i++) {
      p.rotateCW();
    }
    if (rng.nextBool()) p.flipH();
    pieces.add(p);
  }
  pieces.shuffle(rng);

  final state = PolyominoGameState(
    rows: rows,
    cols: cols,
    pieces: pieces,
    blockedIndex: blockedIdx,
    blockedLabel: blockedLabel,
  );
  if (pieces.isNotEmpty) state.selectedPieceId = pieces.first.id;
  return state;
}
