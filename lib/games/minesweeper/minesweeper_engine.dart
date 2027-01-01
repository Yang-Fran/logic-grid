import 'dart:isolate';
import 'dart:math';

import '../../services/puzzle_rating.dart';

enum MinesweeperVariant {
  classic('经典', '从安全格出发，标准雷密纯逻辑推演'),
  brainburner('烧脑', '高密度雷区，线索充足、节奏紧凑'),
  hell('地狱', '小盘高难残局，步步硬核的深度推理');

  const MinesweeperVariant(this.label, this.description);

  final String label;
  final String description;
}

enum LogicTier {
  l1Single(1, 'L1 · 单格直推'),
  l2Pair(2, 'L2 · 双格差集'),
  l3Chain(3, 'L3 · 多格耦合反证'),
  l4Global(4, 'L4 · 全局剩雷数');

  const LogicTier(this.level, this.label);

  final int level;
  final String label;
}

class MinesweeperHint {
  const MinesweeperHint({
    required this.tier,
    required this.targetIndex,
    required this.isMine,
    required this.clueIndices,
    required this.explanation,
    this.hasConflict = false,
  });

  const MinesweeperHint.conflict()
      : tier = LogicTier.l1Single,
        targetIndex = -1,
        isMine = false,
        clueIndices = const [],
        explanation = '当前盘面存在错误标旗导致逻辑矛盾，请先检查已标旗的位置。',
        hasConflict = true;

  final LogicTier tier;
  final int targetIndex;
  final bool isMine;
  final List<int> clueIndices;
  final String explanation;
  final bool hasConflict;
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

  // Brainburner presets (high density + redundant clues for smooth flow)
  static const brainSmall = MinesweeperConfig(
    id: 'brain_small',
    label: '烧脑小盘',
    rows: 9,
    cols: 9,
    mines: 26,
    variant: MinesweeperVariant.brainburner,
  );

  static const brainMedium = MinesweeperConfig(
    id: 'brain_medium',
    label: '烧脑中盘',
    rows: 12,
    cols: 9,
    mines: 36,
    variant: MinesweeperVariant.brainburner,
  );

  static const brainPortrait = MinesweeperConfig(
    id: 'brain_portrait',
    label: '烧脑竖屏',
    rows: 16,
    cols: 9,
    mines: 48,
    variant: MinesweeperVariant.brainburner,
  );

  static const brainLarge = MinesweeperConfig(
    id: 'brain_large',
    label: '烧脑大盘',
    rows: 16,
    cols: 12,
    mines: 64,
    variant: MinesweeperVariant.brainburner,
  );

  // Hell presets (compact endgame boards requiring L3/L4 deep logic!)
  static const hell6x6 = MinesweeperConfig(
    id: 'hell_6x6',
    label: '6×6 残局',
    rows: 6,
    cols: 6,
    mines: 14,
    variant: MinesweeperVariant.hell,
  );

  static const hell8x8 = MinesweeperConfig(
    id: 'hell_8x8',
    label: '8×8 残局',
    rows: 8,
    cols: 8,
    mines: 25,
    variant: MinesweeperVariant.hell,
  );

  static const hell10x8 = MinesweeperConfig(
    id: 'hell_10x8',
    label: '10×8 残局',
    rows: 10,
    cols: 8,
    mines: 32,
    variant: MinesweeperVariant.hell,
  );

  static const classicPresets = <MinesweeperConfig>[
    beginner,
    intermediate,
    portraitLarge,
    expert,
  ];

  static const brainPresets = <MinesweeperConfig>[
    brainSmall,
    brainMedium,
    brainPortrait,
    brainLarge,
  ];

  static const hellPresets = <MinesweeperConfig>[
    hell6x6,
    hell8x8,
    hell10x8,
  ];

  static List<MinesweeperConfig> presetsFor(MinesweeperVariant v) =>
      switch (v) {
        MinesweeperVariant.classic => classicPresets,
        MinesweeperVariant.brainburner => brainPresets,
        MinesweeperVariant.hell => hellPresets,
      };

  static const allPresets = <MinesweeperConfig>[
    ...classicPresets,
    ...brainPresets,
    ...hellPresets,
  ];

  factory MinesweeperConfig.custom({
    required int rows,
    required int cols,
    required int mines,
    MinesweeperVariant variant = MinesweeperVariant.classic,
  }) {
    final safeRows = rows.clamp(6, 32);
    final safeCols = cols.clamp(6, 32);
    final maxRatio = variant == MinesweeperVariant.classic ? 0.32 : 0.45;
    final maxMines = max(1, (safeRows * safeCols * maxRatio).floor());
    final safeMines = mines.clamp(1, maxMines);
    final prefix = switch (variant) {
      MinesweeperVariant.classic => '自定义',
      MinesweeperVariant.brainburner => '烧脑自定义',
      MinesweeperVariant.hell => '地狱自定义',
    };
    return MinesweeperConfig(
      id: 'custom_${variant.name}_${safeRows}x${safeCols}_$safeMines',
      label: prefix,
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
  String get displayBadge =>
      label.contains(compactSize) ? label : '$label · $compactSize';
  String get subtitleText =>
      label.contains(compactSize)
          ? '$label · $mines雷'
          : '$label · $compactSize · $mines雷';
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
    this.maxLogicTier = 1,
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
  List<bool>? _preLossRevealed;
  final bool isNoGuessVerified;
  final int preRevealedCount;
  final int maxLogicTier;

  bool get canUndoExplosion =>
      status == MinesweeperStatus.lost && _preLossRevealed != null;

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
        'maxLogicTier': maxLogicTier,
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
      maxLogicTier: (json['maxLogicTier'] as int?) ?? 1,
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
      _preLossRevealed = List<bool>.from(revealed);
      explodedIndex = idx;
      revealed[idx] = true;
      status = MinesweeperStatus.lost;
      return true;
    }

    _floodReveal(r, c);
    _checkWin();
    return true;
  }

  /// Undoes the fatal reveal/chord step so the player can keep playing
  /// (without spoiling unrevealed mines).
  bool undoExplosion() {
    if (!canUndoExplosion) return false;
    final snap = _preLossRevealed!;
    for (var i = 0; i < totalCells; i++) {
      revealed[i] = snap[i];
    }
    _preLossRevealed = null;
    explodedIndex = null;
    status = MinesweeperStatus.playing;
    return true;
  }

  /// Reveals all remaining mines on defeat and permanently disables undo.
  void revealAllMines() {
    _preLossRevealed = null;
    for (var i = 0; i < totalCells; i++) {
      if (mines[i]) revealed[i] = true;
    }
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

    final preChordSnap = List<bool>.from(revealed);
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
          if (status == MinesweeperStatus.lost) {
            _preLossRevealed = preChordSnap;
            return true;
          }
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

/// Finds the lowest-tier logical deduction available on the current board.
/// Returns a conflict hint if the player placed an inconsistent flag.
MinesweeperHint? findLogicalHint(MinesweeperBoard board) {
  if (board.status != MinesweeperStatus.playing) return null;
  final rows = board.rows;
  final cols = board.cols;
  final total = board.totalCells;
  final neighbors = _buildNeighbors(rows, cols);

  // Check for obvious flag contradictions first
  for (var i = 0; i < total; i++) {
    if (!board.revealed[i] || board.adjacent[i] == 0) continue;
    var flags = 0;
    var hidden = 0;
    for (final n in neighbors[i]) {
      if (board.flagged[n]) {
        flags++;
      } else if (!board.revealed[n]) {
        hidden++;
      }
    }
    if (flags > board.adjacent[i] || flags + hidden < board.adjacent[i]) {
      return const MinesweeperHint.conflict();
    }
  }

  // Also check if any currently flagged cell is actually NOT a mine
  // (catches subtle misflags before wasting a player's hint)
  for (var i = 0; i < total; i++) {
    if (board.flagged[i] && !board.mines[i]) {
      return const MinesweeperHint.conflict();
    }
  }

  // L1: Single-cell deterministic deduction
  final frontierClues = <int>[];
  final clueHidden = <int, List<int>>{};
  final clueRem = <int, int>{};

  for (var i = 0; i < total; i++) {
    if (!board.revealed[i] || board.adjacent[i] == 0) continue;
    final hidden = <int>[];
    var flags = 0;
    for (final n in neighbors[i]) {
      if (board.flagged[n]) {
        flags++;
      } else if (!board.revealed[n]) {
        hidden.add(n);
      }
    }
    if (hidden.isEmpty) continue;
    final rem = board.adjacent[i] - flags;
    if (rem == 0) {
      return MinesweeperHint(
        tier: LogicTier.l1Single,
        targetIndex: hidden.first,
        isMine: false,
        clueIndices: [i],
        explanation: '数字 ${board.adjacent[i]} 周围地雷已全部标齐，其余未知格必安全。',
      );
    }
    if (rem == hidden.length) {
      return MinesweeperHint(
        tier: LogicTier.l1Single,
        targetIndex: hidden.first,
        isMine: true,
        clueIndices: [i],
        explanation: '数字 ${board.adjacent[i]} 剩余未知格数恰好等于剩余雷数，全部必为雷。',
      );
    }
    frontierClues.add(i);
    clueHidden[i] = hidden;
    clueRem[i] = rem;
  }

  // L2: Coupled-pair difference deduction ("1-2" family)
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

      final onlyA = <int>[for (final x in hA) if (!hB.contains(x)) x];
      final onlyB = <int>[for (final x in hB) if (!hA.contains(x)) x];
      if (onlyA.length == hA.length) continue;

      if (rB - rA == onlyB.length && (onlyB.isNotEmpty || onlyA.isNotEmpty)) {
        if (onlyA.isNotEmpty) {
          return MinesweeperHint(
            tier: LogicTier.l2Pair,
            targetIndex: onlyA.first,
            isMine: false,
            clueIndices: [a, b],
            explanation: '结合高亮的两个相邻数字做区域差集，可推出此格必安全。',
          );
        }
        return MinesweeperHint(
          tier: LogicTier.l2Pair,
          targetIndex: onlyB.first,
          isMine: true,
          clueIndices: [a, b],
          explanation: '结合高亮的两个相邻数字做区域差集，可推出此格必为雷。',
        );
      } else if (rA - rB == onlyA.length &&
          (onlyA.isNotEmpty || onlyB.isNotEmpty)) {
        if (onlyB.isNotEmpty) {
          return MinesweeperHint(
            tier: LogicTier.l2Pair,
            targetIndex: onlyB.first,
            isMine: false,
            clueIndices: [a, b],
            explanation: '结合高亮的两个相邻数字做区域差集，可推出此格必安全。',
          );
        }
        return MinesweeperHint(
          tier: LogicTier.l2Pair,
          targetIndex: onlyA.first,
          isMine: true,
          clueIndices: [a, b],
          explanation: '结合高亮的两个相邻数字做区域差集，可推出此格必为雷。',
        );
      }
    }
  }

  // L3 & L4: Component exact backtracking + Global mine-count coupling
  final remainingMines = board.remainingMines;
  final nonFrontierHidden = <int>[];
  final frontierSet = <int>{};
  for (final c in frontierClues) {
    frontierSet.addAll(clueHidden[c]!);
  }
  for (var i = 0; i < total; i++) {
    if (!board.revealed[i] && !board.flagged[i] && !frontierSet.contains(i)) {
      nonFrontierHidden.add(i);
    }
  }

  if (remainingMines == 0 && (frontierSet.isNotEmpty || nonFrontierHidden.isNotEmpty)) {
    final target = frontierSet.isNotEmpty ? frontierSet.first : nonFrontierHidden.first;
    return MinesweeperHint(
      tier: LogicTier.l4Global,
      targetIndex: target,
      isMine: false,
      clueIndices: const [],
      explanation: '顶部剩余雷数已为 0，场上所有未翻开格均安全。',
    );
  }

  final compHint = _findComponentOrGlobalHint(
    frontierClues: frontierClues,
    clueHidden: clueHidden,
    clueRem: clueRem,
    nonFrontierHidden: nonFrontierHidden,
    remainingMines: remainingMines,
  );
  if (compHint != null) return compHint;

  return null;
}

/// Generates a Classic No-Guess board after first click.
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

/// Generates a Brainburner (redundant sparse clues) or Hell (compact minimal
/// endgame requiring L3/L4 deep deduction) board in a background Isolate.
Future<MinesweeperBoard> generatePreRevealedBoardAsync({
  required MinesweeperConfig config,
  int? seed,
}) {
  return Isolate.run(
    () => config.variant == MinesweeperVariant.hell
        ? generateHellBoardSync(config: config, seed: seed)
        : generateBrainburnerBoardSync(config: config, seed: seed),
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

/// Brainburner: dense minefield + minimal anchor pruning + ~25% extra redundant
/// clue cells so the reasoning flow stays brisk and L2-focused.
MinesweeperBoard generateBrainburnerBoardSync({
  required MinesweeperConfig config,
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final mineCount = min(config.mines, total - 4);
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final neighbors = _buildNeighbors(rows, cols);

  final candidate = _buildMinimalAnchoredCandidate(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    neighbors: neighbors,
    rng: rng,
    trials: 6,
    preferDeepLogic: false,
  );

  // Add ~25% redundant revealed safe clues to make Brainburner smoother than Hell!
  final anchors = Set<int>.from(candidate.anchors);
  final extraCandidates = <int>[
    for (var i = 0; i < total; i++)
      if (!candidate.mines[i] && !anchors.contains(i) && candidate.adj[i] > 0) i,
  ]..shuffle(rng);

  final extraTarget = max(2, (anchors.length * 0.28).round());
  for (var i = 0; i < extraTarget && i < extraCandidates.length; i++) {
    anchors.add(extraCandidates[i]);
  }

  final recheck = _solveStratified(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    adj: candidate.adj,
    neighbors: neighbors,
    seeds: anchors.toList(),
  );

  final board = MinesweeperBoard(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    mines: candidate.mines,
    adjacent: candidate.adj,
    revealed: List<bool>.filled(total, false),
    flagged: List<bool>.filled(total, false),
    status: MinesweeperStatus.playing,
    isNoGuessVerified: true,
    preRevealedCount: anchors.length,
    maxLogicTier: recheck.maxTier,
  );

  for (final idx in anchors) {
    board.reveal(idx ~/ cols, idx % cols);
  }
  return board;
}

/// Hell Endgame: compact high-density board with zero redundant clues,
/// actively filtered to require L3 (multi-cell chain/backtracking) or L4
/// (global remaining mine-count coupling) while remaining 100% no-guess!
MinesweeperBoard generateHellBoardSync({
  required MinesweeperConfig config,
  int? seed,
}) {
  final rows = config.rows;
  final cols = config.cols;
  final total = rows * cols;
  final mineCount = min(config.mines, total - 4);
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final neighbors = _buildNeighbors(rows, cols);

  final candidate = _buildMinimalAnchoredCandidate(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    neighbors: neighbors,
    rng: rng,
    trials: total <= 64 ? 36 : 20,
    preferDeepLogic: true,
  );

  final board = MinesweeperBoard(
    rows: rows,
    cols: cols,
    mineCount: mineCount,
    mines: candidate.mines,
    adjacent: candidate.adj,
    revealed: List<bool>.filled(total, false),
    flagged: List<bool>.filled(total, false),
    status: MinesweeperStatus.playing,
    isNoGuessVerified: true,
    preRevealedCount: candidate.anchors.length,
    maxLogicTier: candidate.profile.maxTier,
  );

  for (final idx in candidate.anchors) {
    board.reveal(idx ~/ cols, idx % cols);
  }
  return board;
}

({
  List<bool> mines,
  List<int> adj,
  List<int> anchors,
  _SolveProfile profile,
}) _buildMinimalAnchoredCandidate({
  required int rows,
  required int cols,
  required int mineCount,
  required List<List<int>> neighbors,
  required Random rng,
  required int trials,
  required bool preferDeepLogic,
}) {
  final total = rows * cols;
  final targetSafe = total - mineCount;
  final candidateIndices = List<int>.generate(total, (i) => i);

  List<bool>? bestMines;
  List<int>? bestAdj;
  List<int>? bestAnchors;
  _SolveProfile? bestProfile;
  var bestScore = -1000000;

  for (var trial = 0; trial < trials; trial++) {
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

    final anchors = <int>[];
    final safeCells = <int>[
      for (var i = 0; i < total; i++)
        if (!mines[i]) i,
    ]..shuffle(rng);

    safeCells.sort((a, b) {
      final az = adj[a] == 0 ? 1 : 0;
      final bz = adj[b] == 0 ? 1 : 0;
      return az.compareTo(bz);
    });

    anchors.add(safeCells.first);
    var solved = _solveStratified(
      rows: rows,
      cols: cols,
      mineCount: mineCount,
      adj: adj,
      neighbors: neighbors,
      seeds: anchors,
    );

    while (solved.revealedCount < targetSafe) {
      int? nextAnchor;
      for (final cell in safeCells) {
        if (!solved.knownSafe[cell]) {
          nextAnchor = cell;
          break;
        }
      }
      if (nextAnchor == null) break;
      anchors.add(nextAnchor);
      solved = _solveStratified(
        rows: rows,
        cols: cols,
        mineCount: mineCount,
        adj: adj,
        neighbors: neighbors,
        seeds: anchors,
      );
    }

    // Minimal pruning pass
    final pruneOrder = List<int>.from(anchors)..shuffle(rng);
    for (final candidate in pruneOrder) {
      if (anchors.length <= 1) break;
      anchors.remove(candidate);
      final check = _solveStratified(
        rows: rows,
        cols: cols,
        mineCount: mineCount,
        adj: adj,
        neighbors: neighbors,
        seeds: anchors,
      );
      if (check.revealedCount < targetSafe) {
        anchors.add(candidate);
      } else {
        solved = check;
      }
    }

    final int score;
    if (preferDeepLogic) {
      // Strongly reward L4 (Global Mine-Count) and L3 (Multi-Cell Chain),
      // while also favoring sparse anchor count!
      score = solved.l4Steps * 500 +
          solved.l3Steps * 220 +
          solved.l2Steps * 25 -
          anchors.length * 4;
    } else {
      score = solved.l2Steps * 20 - anchors.length * 10;
    }

    if (score > bestScore) {
      bestScore = score;
      bestMines = mines;
      bestAdj = adj;
      bestAnchors = List<int>.from(anchors);
      bestProfile = solved;
    }

    // Early exit on Hell once we find a genuine L4 endgame or multi-L3 monster!
    if (preferDeepLogic && (solved.l4Steps >= 1 || solved.l3Steps >= 2)) {
      break;
    }
  }

  return (
    mines: bestMines!,
    adj: bestAdj!,
    anchors: bestAnchors!,
    profile: bestProfile!,
  );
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
  var bestTier = 1;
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

    final solve = _solveStratified(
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
      bestTier = solve.maxTier;
      verified = true;
      break;
    }

    if (solve.revealedCount > bestProgress) {
      bestProgress = solve.revealedCount;
      bestMines = mines;
      bestAdj = adj;
      bestTier = solve.maxTier;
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
    maxLogicTier: bestTier,
  );
  board.reveal(safeR, safeC);
  return board;
}

class _SolveProfile {
  const _SolveProfile({
    required this.revealedCount,
    required this.knownSafe,
    required this.l2Steps,
    required this.l3Steps,
    required this.l4Steps,
  });

  final int revealedCount;
  final List<bool> knownSafe;
  final int l2Steps;
  final int l3Steps;
  final int l4Steps;

  int get maxTier {
    if (l4Steps > 0) return 4;
    if (l3Steps > 0) return 3;
    if (l2Steps > 0) return 2;
    return 1;
  }
}

/// 4-Layer Stratified Proof Solver:
/// L1: Single-cell rules
/// L2: Coupled-pair difference ("1-2" family)
/// L3: Local connected-component exact backtracking
/// L4: Global remaining mine-count coupling across components + non-frontier cells
_SolveProfile _solveStratified({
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
  var l2Steps = 0;
  var l3Steps = 0;
  var l4Steps = 0;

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

    // --- L1: Single-cell propagation ---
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

    // --- L2: Coupled-pair difference ("1-2" family) ---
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
    if (progressed) {
      l2Steps++;
      continue;
    }

    // --- L3 & L4: Exact Component Backtracking & Global Mine-Count Coupling ---
    final remainingMines = mineCount - flaggedCount;
    final remainingHidden = total - revealedCount - flaggedCount;
    if (remainingMines == 0) {
      for (var i = 0; i < total; i++) {
        if (!knownSafe[i] && !knownMine[i]) {
          revealCell(i);
          progressed = true;
        }
      }
      if (progressed) {
        l4Steps++;
        continue;
      }
    } else if (remainingMines == remainingHidden) {
      for (var i = 0; i < total; i++) {
        if (!knownSafe[i] && !knownMine[i]) {
          markMine(i);
          progressed = true;
        }
      }
      if (progressed) {
        l4Steps++;
        continue;
      }
    }

    final frontierSet = <int>{};
    for (final c in frontierClues) {
      frontierSet.addAll(clueHidden[c]!);
    }
    final nonFrontierHidden = <int>[];
    for (var i = 0; i < total; i++) {
      if (!knownSafe[i] && !knownMine[i] && !frontierSet.contains(i)) {
        nonFrontierHidden.add(i);
      }
    }

    final tierResult = _solveComponentsAndGlobal(
      frontierClues: frontierClues,
      clueHidden: clueHidden,
      clueRem: clueRem,
      nonFrontierHidden: nonFrontierHidden,
      remainingMines: remainingMines,
      onSafe: revealCell,
      onMine: markMine,
    );

    if (tierResult == 3) {
      l3Steps++;
      continue;
    } else if (tierResult == 4) {
      l4Steps++;
      continue;
    }

    break;
  }

  return _SolveProfile(
    revealedCount: revealedCount,
    knownSafe: knownSafe,
    l2Steps: l2Steps,
    l3Steps: l3Steps,
    l4Steps: l4Steps,
  );
}

class _ComponentSolutions {
  _ComponentSolutions({
    required this.cells,
    required this.clues,
    required this.byMineCount,
    required this.minMines,
    required this.maxMines,
  });

  final List<int> cells;
  final List<int> clues;
  /// mineCount -> list of valid 0/1 assignments
  final Map<int, List<List<int>>> byMineCount;
  final int minMines;
  final int maxMines;
}

List<_ComponentSolutions>? _enumerateAllComponents({
  required List<int> frontierClues,
  required Map<int, List<int>> clueHidden,
  required Map<int, int> clueRem,
  required int remainingMines,
}) {
  if (frontierClues.isEmpty) return [];

  final cellToClues = <int, List<int>>{};
  for (final c in frontierClues) {
    for (final h in clueHidden[c]!) {
      (cellToClues[h] ??= []).add(c);
    }
  }

  final visitedCells = <int>{};
  final results = <_ComponentSolutions>[];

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

    if (compCells.length > 14) return null; // Too large for exact enumeration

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

    final byCount = <int, List<List<int>>>{};
    var minM = 9999;
    var maxM = -1;

    void dfs(int pos, int usedMines) {
      if (usedMines > remainingMines) return;
      if (pos == compCells.length) {
        (byCount[usedMines] ??= []).add(List<int>.from(assignment));
        if (usedMines < minM) minM = usedMines;
        if (usedMines > maxM) maxM = usedMines;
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
    if (byCount.isEmpty) return null;

    results.add(
      _ComponentSolutions(
        cells: compCells,
        clues: clueList,
        byMineCount: byCount,
        minMines: minM,
        maxMines: maxM,
      ),
    );
  }

  return results;
}

/// Returns 3 if solved via L3 local component backtracking,
/// 4 if solved via L4 global mine-count coupling, or 0 if stalled.
int _solveComponentsAndGlobal({
  required List<int> frontierClues,
  required Map<int, List<int>> clueHidden,
  required Map<int, int> clueRem,
  required List<int> nonFrontierHidden,
  required int remainingMines,
  required void Function(int) onSafe,
  required void Function(int) onMine,
}) {
  final comps = _enumerateAllComponents(
    frontierClues: frontierClues,
    clueHidden: clueHidden,
    clueRem: clueRem,
    remainingMines: remainingMines,
  );
  if (comps == null || comps.isEmpty) return 0;

  // First try L3 (purely local component deduction, without using global count)
  var progressedL3 = false;
  for (final comp in comps) {
    final n = comp.cells.length;
    final alwaysMine = List<bool>.filled(n, true);
    final alwaysSafe = List<bool>.filled(n, true);
    for (final list in comp.byMineCount.values) {
      for (final assign in list) {
        for (var i = 0; i < n; i++) {
          if (assign[i] == 1) {
            alwaysSafe[i] = false;
          } else {
            alwaysMine[i] = false;
          }
        }
      }
    }
    for (var i = 0; i < n; i++) {
      if (alwaysMine[i]) {
        onMine(comp.cells[i]);
        progressedL3 = true;
      } else if (alwaysSafe[i]) {
        onSafe(comp.cells[i]);
        progressedL3 = true;
      }
    }
  }
  if (progressedL3) return 3;

  // Now try L4: Global Remaining Mine-Count Coupling!
  var sumMin = 0;
  var sumMax = 0;
  for (final c in comps) {
    sumMin += c.minMines;
    sumMax += c.maxMines;
  }

  var progressedL4 = false;
  // 1) Non-frontier cells forced safe or mine
  if (nonFrontierHidden.isNotEmpty) {
    if (remainingMines == sumMin) {
      for (final cell in nonFrontierHidden) {
        onSafe(cell);
        progressedL4 = true;
      }
    } else if (remainingMines == sumMax + nonFrontierHidden.length) {
      for (final cell in nonFrontierHidden) {
        onMine(cell);
        progressedL4 = true;
      }
    }
  }

  // 2) Filter each component's valid mine counts by global min/max bounds
  for (final comp in comps) {
    final otherMin = sumMin - comp.minMines;
    final otherMax = sumMax - comp.maxMines;
    final minAllowed = remainingMines - otherMax - nonFrontierHidden.length;
    final maxAllowed = remainingMines - otherMin;

    final n = comp.cells.length;
    final alwaysMine = List<bool>.filled(n, true);
    final alwaysSafe = List<bool>.filled(n, true);
    var validCount = 0;

    for (final entry in comp.byMineCount.entries) {
      if (entry.key < minAllowed || entry.key > maxAllowed) continue;
      for (final assign in entry.value) {
        validCount++;
        for (var i = 0; i < n; i++) {
          if (assign[i] == 1) {
            alwaysSafe[i] = false;
          } else {
            alwaysMine[i] = false;
          }
        }
      }
    }

    if (validCount > 0) {
      for (var i = 0; i < n; i++) {
        if (alwaysMine[i]) {
          onMine(comp.cells[i]);
          progressedL4 = true;
        } else if (alwaysSafe[i]) {
          onSafe(comp.cells[i]);
          progressedL4 = true;
        }
      }
    }
  }

  return progressedL4 ? 4 : 0;
}

MinesweeperHint? _findComponentOrGlobalHint({
  required List<int> frontierClues,
  required Map<int, List<int>> clueHidden,
  required Map<int, int> clueRem,
  required List<int> nonFrontierHidden,
  required int remainingMines,
}) {
  final comps = _enumerateAllComponents(
    frontierClues: frontierClues,
    clueHidden: clueHidden,
    clueRem: clueRem,
    remainingMines: remainingMines,
  );
  if (comps == null || comps.isEmpty) return null;

  // L3 local check
  for (final comp in comps) {
    final n = comp.cells.length;
    final alwaysMine = List<bool>.filled(n, true);
    final alwaysSafe = List<bool>.filled(n, true);
    for (final list in comp.byMineCount.values) {
      for (final assign in list) {
        for (var i = 0; i < n; i++) {
          if (assign[i] == 1) {
            alwaysSafe[i] = false;
          } else {
            alwaysMine[i] = false;
          }
        }
      }
    }
    for (var i = 0; i < n; i++) {
      if (alwaysSafe[i] || alwaysMine[i]) {
        return MinesweeperHint(
          tier: LogicTier.l3Chain,
          targetIndex: comp.cells[i],
          isMine: alwaysMine[i],
          clueIndices: comp.clues,
          explanation:
              '结合高亮的多格耦合数字链做假设反证，可确定此格必${alwaysMine[i] ? "为雷" : "安全"}。',
        );
      }
    }
  }

  // L4 global check
  var sumMin = 0;
  var sumMax = 0;
  for (final c in comps) {
    sumMin += c.minMines;
    sumMax += c.maxMines;
  }

  final allClues = <int>[for (final c in comps) ...c.clues];

  if (nonFrontierHidden.isNotEmpty) {
    if (remainingMines == sumMin) {
      return MinesweeperHint(
        tier: LogicTier.l4Global,
        targetIndex: nonFrontierHidden.first,
        isMine: false,
        clueIndices: allClues,
        explanation: '高亮边界区域已用完全部剩余雷数（至少 $sumMin 颗），外围孤立格必安全。',
      );
    }
    if (remainingMines == sumMax + nonFrontierHidden.length) {
      return MinesweeperHint(
        tier: LogicTier.l4Global,
        targetIndex: nonFrontierHidden.first,
        isMine: true,
        clueIndices: allClues,
        explanation: '高亮边界最多容纳 $sumMax 颗雷，剩余雷数迫使外围孤立格必为雷。',
      );
    }
  }

  for (final comp in comps) {
    final otherMin = sumMin - comp.minMines;
    final otherMax = sumMax - comp.maxMines;
    final minAllowed = remainingMines - otherMax - nonFrontierHidden.length;
    final maxAllowed = remainingMines - otherMin;

    final n = comp.cells.length;
    final alwaysMine = List<bool>.filled(n, true);
    final alwaysSafe = List<bool>.filled(n, true);
    var validCount = 0;

    for (final entry in comp.byMineCount.entries) {
      if (entry.key < minAllowed || entry.key > maxAllowed) continue;
      for (final assign in entry.value) {
        validCount++;
        for (var i = 0; i < n; i++) {
          if (assign[i] == 1) {
            alwaysSafe[i] = false;
          } else {
            alwaysMine[i] = false;
          }
        }
      }
    }

    if (validCount > 0) {
      for (var i = 0; i < n; i++) {
        if (alwaysSafe[i] || alwaysMine[i]) {
          return MinesweeperHint(
            tier: LogicTier.l4Global,
            targetIndex: comp.cells[i],
            isMine: alwaysMine[i],
            clueIndices: allClues,
            explanation:
                '结合全局剩余雷数（$remainingMines 颗）约束边界方案，可推出此格必${alwaysMine[i] ? "为雷" : "安全"}。',
          );
        }
      }
    }
  }

  return null;
}

/// 扫雷盘面的难度画像。
///
/// 与生成器内部的挑选分数不同，这里量化的是「玩家从预翻开状态出发，
/// 需要多少深层推理才能通关」，可跨游戏比较。
class MinesweeperDifficultyProfile {
  const MinesweeperDifficultyProfile({
    required this.rawScore,
    required this.maxLogicTier,
    required this.l2Steps,
    required this.l3Steps,
    required this.l4Steps,
    required this.totalCells,
    required this.mineCount,
    required this.anchorCount,
  });

  /// 原始难度分，量纲与数织/数回不同，需经标定才能跨游戏比较。
  final int rawScore;

  /// 通关所需的最高推理层级（1–4）。
  final int maxLogicTier;

  final int l2Steps;
  final int l3Steps;
  final int l4Steps;
  final int totalCells;
  final int mineCount;

  /// 开局预翻开的锚点数量；越少说明开局突破口越稀缺。
  final int anchorCount;

  /// 雷密度（0–1）。
  double get mineDensity => totalCells == 0 ? 0.0 : mineCount / totalCells;
}

/// 评估任意扫雷盘面的逻辑难度。
///
/// 从当前已翻开状态重跑 4 层证明求解器，统计各层步数。
/// 供 Rating 结算与标定脚本使用。
MinesweeperDifficultyProfile analyzeMinesweeperDifficulty(
  MinesweeperBoard board,
) {
  final neighbors = _buildNeighbors(board.rows, board.cols);
  final seeds = <int>[
    for (var i = 0; i < board.totalCells; i++)
      if (board.revealed[i]) i,
  ];

  // 完全未翻开的盘面无法评估，退化为中性画像。
  if (seeds.isEmpty) {
    return MinesweeperDifficultyProfile(
      rawScore: 0,
      maxLogicTier: 1,
      l2Steps: 0,
      l3Steps: 0,
      l4Steps: 0,
      totalCells: board.totalCells,
      mineCount: board.mineCount,
      anchorCount: 0,
    );
  }

  final profile = _solveStratified(
    rows: board.rows,
    cols: board.cols,
    mineCount: board.mineCount,
    adj: board.adjacent,
    neighbors: neighbors,
    seeds: seeds,
  );

  // 原始分构成：
  // - 层级分：L4 最重，L3 次之，L2 再次
  // - 规模分：大盘面本身增加记忆负担
  // - 稀缺分：预翻开锚点越少，开局越难找到突破口
  // - 密度分：高雷密压缩容错空间
  final tierScore = profile.l4Steps * 300.0 +
      profile.l3Steps * 120.0 +
      profile.l2Steps * 22.0;
  final sizeScore = min(180.0, max(0.0, (sqrt(board.totalCells) - 5.0) * 14.0));
  final scarcityScore = max(0.0, 120.0 - seeds.length * 6.0);
  final density = board.totalCells == 0 ? 0.0 : board.mineCount / board.totalCells;
  final densityScore = (density * 260.0).clamp(0.0, 110.0);

  final rawScore =
      (60.0 + tierScore + sizeScore + scarcityScore + densityScore).round();

  return MinesweeperDifficultyProfile(
    rawScore: rawScore,
    maxLogicTier: profile.maxTier,
    l2Steps: profile.l2Steps,
    l3Steps: profile.l3Steps,
    l4Steps: profile.l4Steps,
    totalCells: board.totalCells,
    mineCount: board.mineCount,
    anchorCount: seeds.length,
  );
}

/// 扫雷原始难度分到统一 Elo 量纲的标定曲线。
///
/// 锚点由 `scripts/calibrate_rating.dart` 对经典/烧脑/地狱全部规格批量采样后
/// 按分位数生成。
final RatingCalibration minesweeperRatingCalibration =
    RatingCalibration(const [
  RatingAnchor(220, 800),
  RatingAnchor(357, 1000),
  RatingAnchor(485, 1250),
  RatingAnchor(657, 1550),
  RatingAnchor(821, 1900),
]);

/// 把扫雷盘面的难度画像转换为跨游戏统一的 [PuzzleRating]。
///
/// [MinesweeperDifficultyProfile.rawScore] 保留在 [PuzzleRating.rawScore] 中，
/// 不对外展示。
PuzzleRating toPuzzleRating(MinesweeperDifficultyProfile profile) {
  return minesweeperRatingCalibration.apply(
    profile.rawScore,
    factors: {
      'maxLogicTier': profile.maxLogicTier,
      'l2Steps': profile.l2Steps,
      'l3Steps': profile.l3Steps,
      'l4Steps': profile.l4Steps,
      'totalCells': profile.totalCells,
      'mineCount': profile.mineCount,
      'anchorCount': profile.anchorCount,
      'mineDensity': profile.mineDensity,
    },
  );
}
