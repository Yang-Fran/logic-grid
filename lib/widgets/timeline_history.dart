/// Generic immutable-snapshot timeline with undo, redo, and DFS-style checkpoints.
///
/// Designed for deep-iteration logic puzzles (Water Sort, Nonogram, Binairo,
/// Sudoku, Slitherlink, etc.) so players can mark branch nodes before
/// speculative deductions and jump back in one tap — always free.
class TimelineHistory<T> {
  TimelineHistory(
    T initialState, {
    this.maxLength = 300,
  }) : assert(maxLength >= 2) {
    _states.add(initialState);
  }

  final int maxLength;
  final List<T> _states = <T>[];
  final List<int> _checkpoints = <int>[];
  int _cursor = 0;

  T get current => _states[_cursor];

  int get cursor => _cursor;

  int get length => _states.length;

  bool get canUndo => _cursor > 0;

  bool get canRedo => _cursor < _states.length - 1;

  /// Total active DFS checkpoints currently on the timeline.
  int get checkpointCount => _checkpoints.length;

  /// Read-only list of timeline indices currently marked as checkpoints.
  List<int> get checkpointIndices => List<int>.unmodifiable(_checkpoints);

  /// Whether the current step itself is marked as a checkpoint.
  bool get isCurrentMarked => _checkpoints.contains(_cursor);

  /// Nearest checkpoint index strictly before [_cursor], or `null` if none.
  int? get previousCheckpointIndex {
    for (var i = _checkpoints.length - 1; i >= 0; i--) {
      if (_checkpoints[i] < _cursor) return _checkpoints[i];
    }
    return null;
  }

  /// Whether the user can jump back to an earlier marked DFS node.
  bool get canRevertToCheckpoint => previousCheckpointIndex != null;

  /// Records a new state after the current cursor, clearing any redo tail
  /// and pruning checkpoints that lived on the discarded redo branch.
  void push(T nextState) {
    if (_cursor < _states.length - 1) {
      _states.removeRange(_cursor + 1, _states.length);
    }
    _checkpoints.removeWhere((idx) => idx > _cursor);
    _states.add(nextState);
    _cursor = _states.length - 1;

    if (_states.length > maxLength) {
      final overflow = _states.length - maxLength;
      _states.removeRange(0, overflow);
      _cursor -= overflow;
      final shifted = <int>[];
      for (final idx in _checkpoints) {
        final nextIdx = idx - overflow;
        if (nextIdx >= 0) shifted.add(nextIdx);
      }
      _checkpoints
        ..clear()
        ..addAll(shifted);
    }
  }

  /// Moves one step backward; returns the new current state or `null` if at root.
  T? undo() {
    if (!canUndo) return null;
    _cursor--;
    return current;
  }

  /// Moves one step forward; returns the new current state or `null` if at tip.
  T? redo() {
    if (!canRedo) return null;
    _cursor++;
    return current;
  }

  /// Toggles a DFS checkpoint at the current cursor.
  /// Returns `true` if a checkpoint was added, `false` if removed.
  bool toggleCheckpoint() {
    final existing = _checkpoints.indexOf(_cursor);
    if (existing >= 0) {
      _checkpoints.removeAt(existing);
      return false;
    }
    _checkpoints.add(_cursor);
    _checkpoints.sort();
    return true;
  }

  /// Jumps directly back to the nearest checkpoint strictly before [_cursor].
  /// Preserves the redo tail so accidental taps can still be undone via [redo].
  T? revertToCheckpoint() {
    final target = previousCheckpointIndex;
    if (target == null) return null;
    _cursor = target;
    return current;
  }

  /// Removes all checkpoints without altering the undo/redo timeline.
  void clearCheckpoints() {
    _checkpoints.clear();
  }

  /// Replaces the entire timeline with [initialState] and clears checkpoints.
  void reset(T initialState) {
    _states
      ..clear()
      ..add(initialState);
    _checkpoints.clear();
    _cursor = 0;
  }
}
