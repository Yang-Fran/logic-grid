/// DFS 试探书签叠加层。
///
/// 三款深度推演游戏（数织、数回、解线结）的引擎各自维护增量式
/// undo/redo 双栈，结构不同但都满足「可导出当前盘面快照、可从快照恢复」。
/// 本类只在其上叠加**书签**能力，不改动引擎原有的撤销/重做实现。
///
/// 语义：
/// - [mark] 在当前 undo 栈深度上打一个书签；
/// - [revertToNearest] 回退到最近的、更早的书签深度；
/// - 书签随撤销/重做移动，栈被截断（重做分支被丢弃）时自动失效。
///
/// 永远免费，不消耗灵感点。
class CheckpointBookmarks {
  CheckpointBookmarks({this.maxCount = 12});

  /// 最多保留的书签数，超出时丢弃最早的。
  final int maxCount;

  /// 已记录的书签深度，升序。
  final List<int> _depths = <int>[];

  List<int> get depths => List<int>.unmodifiable(_depths);

  int get count => _depths.length;

  bool isMarked(int depth) => _depths.contains(depth);

  /// 在 [depth] 处切换书签。返回操作后该深度是否处于已标记状态。
  bool toggle(int depth) {
    final existing = _depths.indexOf(depth);
    if (existing >= 0) {
      _depths.removeAt(existing);
      return false;
    }
    _depths.add(depth);
    _depths.sort();
    while (_depths.length > maxCount) {
      _depths.removeAt(0);
    }
    return true;
  }

  /// 严格早于 [currentDepth] 的最近书签深度；没有则返回 `null`。
  int? nearestBefore(int currentDepth) {
    for (var i = _depths.length - 1; i >= 0; i--) {
      if (_depths[i] < currentDepth) return _depths[i];
    }
    return null;
  }

  bool canRevert(int currentDepth) => nearestBefore(currentDepth) != null;

  /// 丢弃所有严格大于 [depth] 的书签。
  ///
  /// 在撤销/重做导致栈深度变化、或玩家从某书签处走出新分支时调用。
  void pruneAfter(int depth) {
    _depths.removeWhere((d) => d > depth);
  }

  void clear() => _depths.clear();
}
