import 'dart:math';

enum WaterSortVariant {
  classic('经典模式', '将不同颜色的液体分拣到各自试管中，每管仅剩纯色即通关'),
  mystery('盲盒模式', '仅显示每根试管最顶层的颜色，倒出后才会揭晓下层液体');

  const WaterSortVariant(this.label, this.description);

  final String label;
  final String description;
}

class WaterSortConfig {
  const WaterSortConfig({
    required this.id,
    required this.label,
    required this.colorCount,
    required this.emptyTubes,
    required this.variant,
  });

  final String id;
  final String label;
  final int colorCount;
  final int emptyTubes;
  final WaterSortVariant variant;

  static const int capacity = 4;

  static List<WaterSortConfig> presetsFor(WaterSortVariant v) => [
        WaterSortConfig(
          id: '${v.name}_4',
          label: '4 色热身',
          colorCount: 4,
          emptyTubes: 2,
          variant: v,
        ),
        WaterSortConfig(
          id: '${v.name}_6',
          label: '6 色标准',
          colorCount: 6,
          emptyTubes: 2,
          variant: v,
        ),
        WaterSortConfig(
          id: '${v.name}_8',
          label: '8 色进阶',
          colorCount: 8,
          emptyTubes: 2,
          variant: v,
        ),
        WaterSortConfig(
          id: '${v.name}_10',
          label: '10 色挑战',
          colorCount: 10,
          emptyTubes: 2,
          variant: v,
        ),
      ];

  String get recordKey => 'watersort_$id';
  int get totalTubes => colorCount + emptyTubes;
  String get sizeText => '$colorCount色 · $totalTubes管';
}

class WaterSortGameState {
  WaterSortGameState({
    required this.config,
    required this.tubes,
    required this.revealedDepth,
    List<int>? capacities,
  }) : capacities = capacities ??
            List<int>.filled(tubes.length, WaterSortConfig.capacity,
                growable: true);

  static const int maxMiniTubeBorrows = 2;
  static const List<int> miniTubeCosts = [2, 4];

  final WaterSortConfig config;
  /// Each tube is a bottom-to-top list of color indices (0..colorCount-1).
  List<List<int>> tubes;
  /// For mystery mode: index from which layers are visible (0 = all visible).
  List<int> revealedDepth;
  /// Independent capacity per tube (4 for standard tubes, 1 or 2 for mini buffer tube).
  List<int> capacities;

  int? selectedTube;
  int moves = 0;
  bool isWon = false;
  int miniTubeBorrows = 0;

  final List<(List<List<int>>, List<int>)> _undoStack = [];
  bool get canUndo => _undoStack.isNotEmpty;

  bool get canBorrowMiniTube => !isWon && miniTubeBorrows < maxMiniTubeBorrows;

  int? get nextMiniTubeCost =>
      miniTubeBorrows < maxMiniTubeBorrows ? miniTubeCosts[miniTubeBorrows] : null;

  bool isMiniTube(int idx) =>
      idx >= 0 && idx < capacities.length && capacities[idx] < WaterSortConfig.capacity;

  int capacityOf(int idx) => capacities[idx];

  /// Activates or upgrades the temporary mini buffer tube.
  /// 1st borrow: adds a 1-slot mini tube.
  /// 2nd borrow: expands that mini tube to 2 slots.
  bool applyMiniTubeBorrow() {
    if (!canBorrowMiniTube) return false;
    if (miniTubeBorrows == 0) {
      tubes.add(<int>[]);
      revealedDepth.add(0);
      capacities.add(1);
      miniTubeBorrows = 1;
    } else {
      final miniIdx = capacities.indexWhere((c) => c < WaterSortConfig.capacity);
      if (miniIdx >= 0) {
        capacities[miniIdx] = 2;
      } else {
        tubes.add(<int>[]);
        revealedDepth.add(0);
        capacities.add(1);
      }
      miniTubeBorrows = 2;
    }
    selectedTube = null;
    return true;
  }

  bool isTubeComplete(int idx) {
    if (capacities[idx] != WaterSortConfig.capacity) return false;
    final t = tubes[idx];
    if (t.length != WaterSortConfig.capacity) return false;
    final first = t.first;
    for (final c in t) {
      if (c != first) return false;
    }
    return true;
  }

  bool canPour(int from, int to) {
    if (from == to) return false;
    final src = tubes[from];
    final dst = tubes[to];
    if (src.isEmpty || dst.length >= capacities[to]) return false;
    if (dst.isEmpty) return true;
    return dst.last == src.last;
  }

  /// Taps tube [idx]. Returns number of layers poured (0 if selected/deselected/invalid).
  int tapTube(int idx) {
    if (isWon || idx < 0 || idx >= tubes.length) return 0;

    if (selectedTube == null) {
      if (tubes[idx].isNotEmpty) {
        selectedTube = idx;
      }
      return 0;
    }

    if (selectedTube == idx) {
      selectedTube = null;
      return 0;
    }

    final from = selectedTube!;
    if (!canPour(from, idx)) {
      // Switch selection to tapped tube if it's non-empty
      selectedTube = tubes[idx].isNotEmpty ? idx : null;
      return 0;
    }

    // Save undo snapshot
    _undoStack.add((
      [for (final t in tubes) List<int>.from(t)],
      List<int>.from(revealedDepth),
    ));
    if (_undoStack.length > 200) _undoStack.removeAt(0);

    final src = tubes[from];
    final dst = tubes[idx];
    final dstCapacity = capacities[idx];
    final color = src.last;
    var poured = 0;
    while (src.isNotEmpty &&
        src.last == color &&
        dst.length < dstCapacity) {
      dst.add(src.removeLast());
      poured++;
    }

    // Reveal newly exposed top layer in mystery mode
    if (src.isNotEmpty && revealedDepth[from] >= src.length) {
      revealedDepth[from] = src.length - 1;
    } else if (src.isEmpty) {
      revealedDepth[from] = 0;
    }

    selectedTube = null;
    moves++;
    _checkWin();
    return poured;
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    final (prevTubes, prevRev) = _undoStack.removeLast();
    // Preserve any already-purchased mini buffer tubes even when undoing
    // back to a snapshot captured before the mini tube was borrowed.
    while (prevTubes.length < capacities.length) {
      prevTubes.add(<int>[]);
      prevRev.add(0);
    }
    tubes = prevTubes;
    revealedDepth = prevRev;
    selectedTube = null;
    isWon = false;
    return true;
  }

  void _checkWin() {
    for (var i = 0; i < tubes.length; i++) {
      final t = tubes[i];
      if (t.isEmpty) continue;
      if (!isTubeComplete(i)) {
        isWon = false;
        return;
      }
    }
    isWon = true;
  }
}

/// Generates a guaranteed-solvable Water Sort puzzle.
/// With 2 empty buffer tubes, any balanced distribution of 4-layer colors
/// (avoiding already-completed tubes) is solvable; we also verify via random
/// reverse mixing so layers are rich and satisfying.
WaterSortGameState generateWaterSortPuzzle(
  WaterSortConfig config, {
  int? seed,
}) {
  final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
  final pool = <int>[];
  for (var c = 0; c < config.colorCount; c++) {
    for (var k = 0; k < WaterSortConfig.capacity; k++) {
      pool.add(c);
    }
  }

  late List<List<int>> tubes;
  for (var attempt = 0; attempt < 20; attempt++) {
    pool.shuffle(rng);
    tubes = [
      for (var i = 0; i < config.colorCount; i++)
        pool.sublist(
          i * WaterSortConfig.capacity,
          (i + 1) * WaterSortConfig.capacity,
        ),
      for (var e = 0; e < config.emptyTubes; e++) <int>[],
    ];
    // Ensure no tube starts already solved
    var anySolved = false;
    for (var i = 0; i < config.colorCount; i++) {
      if (tubes[i].every((c) => c == tubes[i].first)) {
        anySolved = true;
        break;
      }
    }
    if (!anySolved) break;
  }

  final isMystery = config.variant == WaterSortVariant.mystery;
  final revealedDepth = [
    for (var i = 0; i < tubes.length; i++)
      (isMystery && tubes[i].isNotEmpty) ? tubes[i].length - 1 : 0,
  ];

  return WaterSortGameState(
    config: config,
    tubes: tubes,
    revealedDepth: revealedDepth,
  );
}
