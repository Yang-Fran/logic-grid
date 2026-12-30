import 'dart:isolate';
import 'dart:math';

enum MinesweeperVariant {
  classic('经典无猜', '从安全格出发，用纯逻辑找出所有地雷'),
  brainburner('烧脑高密', '超高雷密度，根据开局给出的稀疏线索逐步推演');

  const MinesweeperVariant(this.label, this.description);

  final String label;
  final String description;
}

class MinesweeperConfig {
  const MinesweeperConfig({
    required this.id,
    required this.label,
    required this.rows,
    required this.cols,
    required this.mines,
    this.variant = MinesweeperVariant.classic,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final int rows;
  final int cols;
  final int mines;
  final MinesweeperVariant variant;
  final bool isCustom;

  // Classic presets
  static const beginner = MinesweeperConfig(
    id: 'beginner',
    label: '初级',
    rows: 9,
    cols: 9,
    mines: 10,
  );

  static const intermediate = MinesweeperConfig(
    id: 'intermediate',
    label: '中级',
    rows: 16,
    cols: 16,
    mines: 40,
  );

  static const portraitLarge = MinesweeperConfig(
    id: 'portrait_large',
    label: '竖屏大盘',
    rows: 24,
    cols: 12,
    mines: 50,
  );

  static const expert = MinesweeperConfig(
    id: 'expert',
    label: '高级',
    rows: 16,
    cols: 30,
    mines: 99,
  );

  // Brainburner (ultra-dense ~35% with minimal pre-revealed sparse clues!)
  static const brainBeginner = MinesweeperConfig(
    id: 'brain_beginner',
    label: '烧脑初级',
    rows: 9,
    cols: 9,
    mines: 28,
    variant: MinesweeperVariant.brainburner,
  );

  static const brainPortrait = MinesweeperConfig(
    id: 'brain_portrait',
    label: '烧脑竖屏',
    rows: 16,
    cols: 9,
    mines: 50,
    variant: MinesweeperVariant.brainburner,
  );

  static const brainIntermediate = MinesweeperConfig(
    id: 'brain_intermediate',
    label: '烧脑中级',
    rows: 16,
    cols: 12,
    mines: 68,
    variant: MinesweeperVariant.brainburner,
  );

  static const brainExpert = MinesweeperConfig(
    id: 'brain_expert',
    label: '烧脑高级',
    rows: 20,
    cols: 12,
    mines: 86,
    variant: MinesweeperVariant.brainburner,
  );

  static const classicPresets = <MinesweeperConfig>[
    beginner,
    intermediate,
    portraitLarge,
    expert,
  ];

  static const brainPresets = <MinesweeperConfig>[
    brainBeginner,
    brainPortrait,
    brainIntermediate,
    brainExpert,
  ];

  static List<MinesweeperConfig> presetsFor(MinesweeperVariant v) =>
      v == MinesweeperVariant.classic ? classicPresets : brainPresets;

  static const allPresets = <MinesweeperConfig>[
    ...classicPresets,
    ...brainPresets,
  ];

  factory MinesweeperConfig.custom({
    required int rows,
    required int cols,
    required int mines,
    MinesweeperVariant variant = MinesweeperVariant.classic,
  }) {
    final safeRows = rows.clamp(6, 32);
    final safeCols = cols.clamp(6, 32);
    final maxRatio = variant == MinesweeperVariant.brainburner ? 0.45 : 0.32;
    final maxMines = max(1, (safeRows * safeCols * maxRatio).floor());
    final safeMines = mines.clamp(1, maxMines);
    return MinesweeperConfig(
      id: 'custom_${variant.name}_${safeRows}x${safeCols}_$safeMines',
      label: variant == MinesweeperVariant.brainburner ? '烧脑自定义' : '自定义',
      rows: safeRows,
      cols: safeCols,
      mines: safeMines,
      variant: variant,
      isCustom: true,
    );
  }

  String get recordKey => 'mines_$id';
  String get sizeText => '$rows×$cols · $mines雷';
  String get compactSize => '$rows×$cols';
  double get density => mines / (rows * cols);

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'rows': rows,
        'cols': cols,
        'mines': mines,
        'variant': variant.name,
        'isCustom': isCustom,
      };

  factory MinesweeperConfig.fromJson(Map<String, dynamic> json) {
    final vName = (json['variant'] as String?) ?? 'classic';
    final variant = MinesweeperVariant.values.firstWhere(
      (v) => v.name == vName,
      orElse: () => MinesweeperVariant.classic,
    );
    return MinesweeperConfig(
      id: json['id'] as String,
      label: json['label'] as String,
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      mines: json['mines'] as int,
      variant: variant,
      isCustom: (json['isCustom'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MinesweeperConfig &&
      id == other.id &&
      rows == other.rows &&
      cols == other.cols &&
      mines == other.mines &&
      variant == other.variant;

  @override
  int get hashCode => Object.hash(id, rows, cols, mines, variant);
}

enum MinesweeperStatus {
  ready,
  generating,
  playing,
  won,
  lost,
}

enum MinesweeperInputMode {
  tapReveal,
  tapFlag,
}

class MinesweeperBoard {
  MinesweeperBoard({
    required this.rows,
    required this.cols,
    required this.mineCount,
    required this.mines,
    required this.adjacent,
    required this.revealed,
    required this.flagged,
    required this.status,
    this.explodedIndex,
    this.isNoGuessVerified = true,
    this.preRevealedCount = 0,
  });

  factory MinesweeperBoard.empty(MinesweeperConfig config) {
    final total = config.rows * config.cols;
    return MinesweeperBoard(
      rows: config.rows,
      cols: config.cols,
      mineCount: config.mines,
      mines: List<bool>.filled(total, false),
      adjacent: List<int>.filled(total, 0),
      revealed: List<bool>.filled(total, false),
      flagged: List<bool>.filled(total, false),
      status: MinesweeperStatus.ready,
    );
  }

  final int rows;
  final int cols;
  final int mineCount;
  final List<bool> mines;
  final List<int> adjacent;
  final List<bool> revealed;
  final List<bool> flagged;
  MinesweeperStatus status;
  int? explodedIndex;
  final bool isNoGuessVerified;
  final int preRevealedCount;

  int get totalCells => rows * cols;
  int indexOf(int r, int c) => r * cols + c;
  bool inBounds(int r, int c) => r >= 0 && r < rows && c >= 0 && c < cols;

  int get flagCount {
    var count = 0;
    for (final f in flagged) {
      if (f) count++;
    }
    return count;
  }

  int get remainingMines => mineCount - flagCount;

  int get revealedCount {
    var count = 0;
    for (final r in revealed) {
      if (r) count++;
    }
    return count;
  }

  int compute3BV() {
    final visited = List<bool>.filled(totalCells, false);
    var openings = 0;

    for (var i = 0; i < totalCells; i++) {
      if (mines[i] || adjacent[i] != 0 || visited[i]) continue;
      openings++;
      final stack = <int>[i];
      visited[i] = true;
      while (stack.isNotEmpty) {
        final curr = stack.removeLast();
        final cr = curr ~/ cols;
        final cc = curr % cols;
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = cr + dr;
            final nc = cc + dc;
            if (!inBounds(nr, nc)) continue;
            final nIdx = indexOf(nr, nc);
            if (visited[nIdx] || mines[nIdx]) continue;
            visited[nIdx] = true;
            if (adjacent[nIdx] == 0) {
              stack.add(nIdx);
            }
          }
        }
      }
    }

    var isolatedNumbers = 0;
    for (var i = 0; i < totalCells; i++) {
      if (!mines[i] && !visited[i]) {
        isolatedNumbers++;
      }
    }
    return max(1, openings + isolatedNumbers - preRevealedCount);
  }

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'mineCount': mineCount,
        'mines': [for (final m in mines) m ? 1 : 0],
        'adjacent': adjacent,
        'revealed': [for (final r in revealed) r ? 1 : 0],
        'flagged': [for (final f in flagged) f ? 1 : 0],
        'status': status.name,
        'explodedIndex': explodedIndex,
        'isNoGuessVerified': isNoGuessVerified,
        'preRevealedCount': preRevealedCount,
      };

  factory MinesweeperBoard.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String;
    final parsedStatus = MinesweeperStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => MinesweeperStatus.playing,
    );
    return MinesweeperBoard(
      rows: json['rows'] as int,
      cols: json['cols'] as int,
      mineCount: json['mineCount'] as int,
      mines: [for (final v in (json['mines'] as List)) v == 1],
      adjacent: [for (final v in (json['adjacent'] as List)) v as int],
      revealed: [for (final v in (json['revealed'] as List)) v == 1],
      flagged: [for (final v in (json['flagged'] as List)) v == 1],
      status: parsedStatus,
      explodedIndex: json['explodedIndex'] as int?,
      isNoGuessVerified: (json['isNoGuessVerified'] as bool?) ?? true,
      preRevealedCount: (json['preRevealedCount'] as int?) ?? 0,
    );
  }

  bool toggleFlag(int r, int c) {
    if (status != MinesweeperStatus.playing) return false;
    if (!inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    if (revealed[idx]) return false;
    flagged[idx] = !flagged[idx];
    return true;
  }

  bool reveal(int r, int c) {
    if (status != MinesweeperStatus.playing) return false;
    if (!inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    if (revealed[idx] || flagged[idx]) return false;

    if (mines[idx]) {
      explodedIndex = idx;
      status = MinesweeperStatus.lost;
      for (var i = 0; i < totalCells; i++) {
        if (mines[i]) revealed[i] = true;
      }
      return true;
    }

    _floodReveal(r, c);
    _checkWin();
    return true;
  }

  bool chord(int r, int c) {
    if (status != MinesweeperStatus.playing) return false;
    if (!inBounds(r, c)) return false;
    final idx = indexOf(r, c);
    if (!revealed[idx] || adjacent[idx] == 0) return false;

    var adjFlags = 0;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (inBounds(nr, nc) && flagged[indexOf(nr, nc)]) {
          adjFlags++;
        }
      }
    }

    if (adjFlags != adjacent[idx]) return false;

    var changed = false;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (!inBounds(nr, nc)) continue;
        final nIdx = indexOf(nr, nc);
        if (!revealed[nIdx] && !flagged[nIdx]) {
          if (reveal(nr, nc)) changed = true;
          if (status == MinesweeperStatus.lost) return true;
        }
      }
    }
    return changed;
  }

  void _floodReveal(int startR, int startC) {
    final queue = <int>[indexOf(startR, startC)];
    revealed[queue.first] = true;
    var head = 0;

    while (head < queue.length) {
      final curr = queue[head++];
      if (adjacent[curr] != 0) continue;
      final cr = curr ~/ cols;
      final cc = curr % cols;
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final nr = cr + dr;
          final nc = cc + dc;
          if (!inBounds(nr, nc)) continue;
          final nIdx = indexOf(nr, nc);
          if (!revealed[nIdx] && !flagged[nIdx] && !mines[nIdx]) {
            revealed[nIdx] = true;
            queue.add(nIdx);
          }
        }
      }
    }
  }

  void _checkWin() {
    if (revealedCount == totalCells - mineCount) {
      status = MinesweeperStatus.won;
      for (var i = 0; i < totalCells; i++) {
        if (mines[i]) flagged[i] = true;
      }
    }
  }
}

/// Generates a verified Classic No-Guess board after first click.
Future<MinesweeperBoard> generateNoGuessBoardAsync({
  required MinesweeperConfig config,
  required int safeR,
  required int safeC,
  int? seed,
}) {
  return Isolate.run(() => generateNoGuessBoardSync(
        config: config,
        safeR: safeR,
        safeC: safeC,
        seed: seed,
      ));
}

/// Generates a verified Ultra-Dense Brainburner board with minimal sparse
/// pre-revealed numbered clues so it is 100% logically solvable without guessing.
Future<MinesweeperBoard> generateBrainburnerBoardAsync({
  required MinesweeperConfig config,
  int? seed,
}) {
  return Isolate.run(
    () => generateBrainburnerBoardSync(config: config, seed: seed),
  );
}

List<List<int>> _buildNeighbors(int rows, int cols) {
  final total = rows * cols;
  return List<List<int>>.generate(total, (idx) {
    final r = idx ~/ cols;
    final c = idx % cols;
    final list = <int>[];
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final nr = r + dr;
        final nc = c + dc;
        if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
          list.add(nr * cols + nc);
        }
      }
    }
    return list;
  });
}

MinesweeperBoard generateBrainburnerBoardSync({
  required MinesweeperConfig config,
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final mineCount = min(config.mines, total - 4);
  final targetSafe = total - mineCount;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final neighbors = _buildNeighbors(rows, cols);

  // Try a handful of dense minefields and pick the one requiring the cleanest
  // minimal sparse pre-revealed clue set!
  List<bool>? bestMines;
  List<int>? bestAdj;
  List<int>? bestAnchors;
  var bestAnchorCount = total;

  final candidateIndices = List<int>.generate(total, (i) => i);

  for (var trial = 0; trial < 8; trial++) {
    for (var i = 0; i < mineCount; i++) {
      final j = i + rng.nextInt(total - i);
      final tmp = candidateIndices[i];
      candidateIndices[i] = candidateIndices[j];
      candidateIndices[j] = tmp;
    }

    final mines = List<bool>.filled(total, false);
    for (var i = 0; i < mineCount; i++) {
      mines[candidateIndices[i]] = true;
    }

    final adj = List<int>.filled(total, 0);
    for (var i = 0; i < total; i++) {
      if (mines[i]) continue;
      var count = 0;
      for (final n in neighbors[i]) {
        if (mines[n]) count++;
      }
      adj[i] = count;
    }

    // Grow a minimal set of pre-revealed safe anchors until 100% solvable.
    final anchors = <int>[];
    final safeCells = <int>[
      for (var i = 0; i < total; i++)
        if (!mines[i]) i,
    ]..shuffle(rng);

    // Prefer non-zero clue cells for the iconic scattered-number look.
    safeCells.sort((a, b) {
      final az = adj[a] == 0 ? 1 : 0;
      final bz = adj[b] == 0 ? 1 : 0;
      return az.compareTo(bz);
    });

    anchors.add(safeCells.first);

    var solvedSet = _solveFromSeeds(
      rows: rows,
      cols: cols,
      mineCount: mineCount,
      adj: adj,
      neighbors: neighbors,
      seeds: anchors,
    );

    while (solvedSet.revealedCount < targetSafe) {
      // Pick an unrevealed safe cell (preferring non-zero cells).
      int? nextAnchor;
      for (final cell in safeCells) {
        if (!solvedSet.knownSafe[cell]) {
          nextAnchor = cell;
          break;
        }
      }
      if (nextAnchor == null) break;
      anchors.add(nextAnchor);
      solvedSet = _solveFromSeeds(
        rows: rows,
        cols: cols,
        mineCount: mineCount,
        adj: adj,
        neighbors: neighbors,
        seeds: anchors,
      );
    }

    // Minimal pruning pass: remove every anchor that isn't strictly necessary.
    final pruneOrder = List<int>.from(anchors)..shuffle(rng);
    for (final candidate in pruneOrder) {
      if (anchors.length <= 1) break;
      anchors.remove(candidate);
      final check = _solveFromSeeds(
        rows: rows,
        cols: cols,
        mineCount: mineCount,
        adj: adj,
        neighbors: neighbors,
        seeds: anchors,
      );
      if (check.revealedCount < targetSafe) {
        anchors.add(candidate);
      }
    }

    if (anchors.length < bestAnchorCount) {
      bestAnchorCount = anchors.length;
      bestMines = mines;
      bestAdj = adj;
      bestAnchors = List<int>.from(anchors);
    }
  }

  final board = MinesweeperBoard(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    mines: bestMines!,
    adjacent: bestAdj!,
    revealed: List<bool>.filled(total, false),
    flagged: List<bool>.filled(total, false),
    status: MinesweeperStatus.playing,
    isNoGuessVerified: true,
    preRevealedCount: bestAnchors!.length,
  );

  for (final idx in bestAnchors) {
    board.reveal(idx ~/ cols, idx % cols);
  }
  return board;
}

MinesweeperBoard generateNoGuessBoardSync({
  required MinesweeperConfig config,
  required int safeR,
  required int safeC,
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

  final safeZone = <int>{};
  for (var dr = -1; dr <= 1; dr++) {
    for (var dc = -1; dc <= 1; dc++) {
      final nr = safeR + dr;
      final nc = safeC + dc;
      if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
        safeZone.add(nr * cols + nc);
      }
    }
  }

  final candidates = <int>[
    for (var i = 0; i < total; i++)
      if (!safeZone.contains(i)) i,
  ];
  final mineCount = min(config.mines, candidates.length);
  final neighbors = _buildNeighbors(rows, cols);

  final maxAttempts = total >= 400 ? 2500 : 1200;
  List<bool>? bestMines;
  List<int>? bestAdj;
  var bestProgress = -1;
  var verified = false;

  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    for (var i = 0; i < mineCount; i++) {
      final j = i + rng.nextInt(candidates.length - i);
      final tmp = candidates[i];
      candidates[i] = candidates[j];
      candidates[j] = tmp;
    }

    final mines = List<bool>.filled(total, false);
    for (var i = 0; i < mineCount; i++) {
      mines[candidates[i]] = true;
    }

    final adj = List<int>.filled(total, 0);
    for (var i = 0; i < total; i++) {
      if (mines[i]) continue;
      var count = 0;
      for (final n in neighbors[i]) {
        if (mines[n]) count++;
      }
      adj[i] = count;
    }

    final solve = _solveFromSeeds(
      rows: rows,
      cols: cols,
      mineCount: mineCount,
      adj: adj,
      neighbors: neighbors,
      seeds: [safeR * cols + safeC],
    );

    if (solve.revealedCount == total - mineCount) {
      bestMines = mines;
      bestAdj = adj;
      verified = true;
      break;
    }

    if (solve.revealedCount > bestProgress) {
      bestProgress = solve.revealedCount;
      bestMines = mines;
      bestAdj = adj;
    }
  }

  final board = MinesweeperBoard(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    mines: bestMines!,
    adjacent: bestAdj!,
    revealed: List<bool>.filled(total, false),
    flagged: List<bool>.filled(total, false),
    status: MinesweeperStatus.playing,
    isNoGuessVerified: verified,
  );
  board.reveal(safeR, safeC);
  return board;
}

({int revealedCount, List<bool> knownSafe}) _solveFromSeeds({
  required int rows,
  required int cols,
  required int mineCount,
  required List<int> adj,
  required List<List<int>> neighbors,
  required List<int> seeds,
}) {
  final total = rows * cols;
  final targetSafe = total - mineCount;
  final knownSafe = List<bool>.filled(total, false);
  final knownMine = List<bool>.filled(total, false);
  var revealedCount = 0;
  var flaggedCount = 0;

  void revealCell(int start) {
    if (knownSafe[start]) return;
    final stack = <int>[start];
    knownSafe[start] = true;
    revealedCount++;
    while (stack.isNotEmpty) {
      final curr = stack.removeLast();
      if (adj[curr] != 0) continue;
      for (final n in neighbors[curr]) {
        if (!knownSafe[n] && !knownMine[n]) {
          knownSafe[n] = true;
          revealedCount++;
          stack.add(n);
        }
      }
    }
  }

  void markMine(int idx) {
    if (knownMine[idx]) return;
    knownMine[idx] = true;
    flaggedCount++;
  }

  for (final s in seeds) {
    revealCell(s);
  }

  while (revealedCount < targetSafe) {
    var progressed = false;

    final frontierClues = <int>[];
    final clueHidden = <int, List<int>>{};
    final clueRem = <int, int>{};

    for (var i = 0; i < total; i++) {
      if (!knownSafe[i] || adj[i] == 0) continue;
      final hidden = <int>[];
      var flags = 0;
      for (final n in neighbors[i]) {
        if (knownMine[n]) {
          flags++;
        } else if (!knownSafe[n]) {
          hidden.add(n);
        }
      }
      if (hidden.isEmpty) continue;
      final rem = adj[i] - flags;
      if (rem == 0) {
        for (final h in hidden) {
          revealCell(h);
        }
        progressed = true;
      } else if (rem == hidden.length) {
        for (final h in hidden) {
          markMine(h);
        }
        progressed = true;
      } else {
        frontierClues.add(i);
        clueHidden[i] = hidden;
        clueRem[i] = rem;
      }
    }

    if (progressed) continue;

    // Rule 2: Coupled-pair difference deduction.
    for (var i = 0; i < frontierClues.length; i++) {
      final a = frontierClues[i];
      final ar = a ~/ cols;
      final ac = a % cols;
      final hA = clueHidden[a]!;
      final rA = clueRem[a]!;

      for (var j = i + 1; j < frontierClues.length; j++) {
        final b = frontierClues[j];
        final br = b ~/ cols;
        final bc = b % cols;
        if ((ar - br).abs() > 2 || (ac - bc).abs() > 2) continue;

        final hB = clueHidden[b]!;
        final rB = clueRem[b]!;

        var onlyACount = 0;
        var onlyBCount = 0;
        for (final x in hA) {
          if (!hB.contains(x)) onlyACount++;
        }
        for (final x in hB) {
          if (!hA.contains(x)) onlyBCount++;
        }

        if (onlyACount == hA.length) continue;

        if (rB - rA == onlyBCount) {
          for (final x in hB) {
            if (!hA.contains(x)) {
              markMine(x);
              progressed = true;
            }
          }
          for (final x in hA) {
            if (!hB.contains(x)) {
              revealCell(x);
              progressed = true;
            }
          }
        } else if (rA - rB == onlyACount) {
          for (final x in hA) {
            if (!hB.contains(x)) {
              markMine(x);
              progressed = true;
            }
          }
          for (final x in hB) {
            if (!hA.contains(x)) {
              revealCell(x);
              progressed = true;
            }
          }
        }
      }
    }

    if (progressed) continue;

    final remainingMines = mineCount - flaggedCount;
    final remainingHidden = total - revealedCount - flaggedCount;
    if (remainingMines == 0) {
      for (var i = 0; i < total; i++) {
        if (!knownSafe[i] && !knownMine[i]) {
          revealCell(i);
          progressed = true;
        }
      }
    } else if (remainingMines == remainingHidden) {
      for (var i = 0; i < total; i++) {
        if (!knownSafe[i] && !knownMine[i]) {
          markMine(i);
          progressed = true;
        }
      }
    }

    if (progressed) continue;

    progressed = _solveComponentsExact(
      frontierClues: frontierClues,
      clueHidden: clueHidden,
      clueRem: clueRem,
      remainingMines: remainingMines,
      onSafe: revealCell,
      onMine: markMine,
    );

    if (!progressed) break;
  }

  return (revealedCount: revealedCount, knownSafe: knownSafe);
}

bool _solveComponentsExact({
  required List<int> frontierClues,
  required Map<int, List<int>> clueHidden,
  required Map<int, int> clueRem,
  required int remainingMines,
  required void Function(int) onSafe,
  required void Function(int) onMine,
}) {
  if (frontierClues.isEmpty) return false;

  final cellToClues = <int, List<int>>{};
  for (final c in frontierClues) {
    for (final h in clueHidden[c]!) {
      (cellToClues[h] ??= []).add(c);
    }
  }

  final visitedCells = <int>{};
  var progressed = false;

  for (final startCell in cellToClues.keys) {
    if (visitedCells.contains(startCell)) continue;

    final compCells = <int>[];
    final compClues = <int>{};
    final queue = <int>[startCell];
    visitedCells.add(startCell);

    while (queue.isNotEmpty) {
      final cell = queue.removeLast();
      compCells.add(cell);
      for (final clue in cellToClues[cell]!) {
        if (compClues.add(clue)) {
          for (final nextCell in clueHidden[clue]!) {
            if (visitedCells.add(nextCell)) {
              queue.add(nextCell);
            }
          }
        }
      }
    }

    if (compCells.length > 14) continue;

    final cellIndex = <int, int>{
      for (var i = 0; i < compCells.length; i++) compCells[i]: i,
    };
    final clueList = compClues.toList();
    final clueVars = <List<int>>[
      for (final c in clueList)
        [for (final h in clueHidden[c]!) cellIndex[h]!],
    ];
    final clueTargets = <int>[for (final c in clueList) clueRem[c]!];

    final varClues = List<List<int>>.generate(compCells.length, (_) => []);
    for (var ci = 0; ci < clueVars.length; ci++) {
      for (final vi in clueVars[ci]) {
        varClues[vi].add(ci);
      }
    }

    final assignment = List<int>.filled(compCells.length, -1);
    final clueAssignedMines = List<int>.filled(clueList.length, 0);
    final clueUnassigned = List<int>.generate(
      clueList.length,
      (ci) => clueVars[ci].length,
    );

    final alwaysMine = List<bool>.filled(compCells.length, true);
    final alwaysSafe = List<bool>.filled(compCells.length, true);
    var solutionCount = 0;

    void dfs(int pos, int usedMines) {
      if (usedMines > remainingMines) return;
      if (pos == compCells.length) {
        solutionCount++;
        for (var i = 0; i < compCells.length; i++) {
          if (assignment[i] == 1) {
            alwaysSafe[i] = false;
          } else {
            alwaysMine[i] = false;
          }
        }
        return;
      }

      for (final val in const [0, 1]) {
        var ok = true;
        for (final ci in varClues[pos]) {
          final nextMines = clueAssignedMines[ci] + val;
          final nextRem = clueUnassigned[ci] - 1;
          if (nextMines > clueTargets[ci] ||
              nextMines + nextRem < clueTargets[ci]) {
            ok = false;
            break;
          }
        }
        if (!ok) continue;

        assignment[pos] = val;
        for (final ci in varClues[pos]) {
          clueAssignedMines[ci] += val;
          clueUnassigned[ci]--;
        }
        dfs(pos + 1, usedMines + val);
        for (final ci in varClues[pos]) {
          clueAssignedMines[ci] -= val;
          clueUnassigned[ci]++;
        }
        assignment[pos] = -1;
      }
    }

    dfs(0, 0);

    if (solutionCount > 0) {
      for (var i = 0; i < compCells.length; i++) {
        if (alwaysMine[i]) {
          onMine(compCells[i]);
          progressed = true;
        } else if (alwaysSafe[i]) {
          onSafe(compCells[i]);
          progressed = true;
        }
      }
    }
  }

  return progressed;
}
