// 密度阈值测试：黑块密度与单行确定格的关系是否随行长变化。
//
// 用法：dart run scripts/probe_density_threshold.dart
//
// 目的：验证「密度 ≤ 0.5 时单行无收益」这个观察是否普适，
// 还是只在特定行长下成立。结论决定起点策略能否用密度做预筛。

import 'dart:io';

/// 枚举线索在长度 n 的空行上的所有合法摆放。
List<List<int>> enumeratePlacements(int n, List<int> clues) {
  final results = <List<int>>[];

  void place(int clueIdx, int minStart, List<int> cells) {
    if (clueIdx == clues.length) {
      results.add(List<int>.from(cells));
      return;
    }
    final len = clues[clueIdx];
    for (var start = minStart; start + len <= n; start++) {
      final next = start + len + 1;
      if (next > n && clueIdx != clues.length - 1) continue;
      final nextCells = List<int>.from(cells);
      for (var i = start; i < start + len; i++) {
        nextCells[i] = 1;
      }
      place(clueIdx + 1, next, nextCells);
    }
  }

  place(0, 0, List<int>.filled(n, 0));
  return results;
}

class LineStats {
  LineStats(this.clues, this.arrangements, this.determined, this.density);

  final List<int> clues;
  final int arrangements;
  final int determined;
  final double density;
}

/// 生成所有合法线索组合（块总长 + 间隔 ≤ 行长）。
List<List<int>> allCluePatterns(int n) {
  final out = <List<int>>[];

  void recurse(List<int> current, int used, int maxBlocks) {
    out.add(List<int>.from(current));
    if (current.length >= maxBlocks) return;
    for (var len = 1; len <= n; len++) {
      final gap = current.isEmpty ? 0 : 1;
      if (used + gap + len > n) break;
      current.add(len);
      recurse(current, used + gap + len, maxBlocks);
      current.removeLast();
    }
  }

  recurse(<int>[], 0, 6);
  return out;
}

void main() {
  stdout.writeln('=== 密度阈值 vs 行长 ===\n');

  stdout.writeln('## 各行长下「首次出现确定格」的最低密度');
  stdout.writeln('  行长  最低有效密度  对应线索     该密度下确定格分布');
  stdout.writeln('  ----  ------------  ------------  --------------------');

  for (var n = 4; n <= 14; n++) {
    final patterns = allCluePatterns(n);
    final stats = <LineStats>[];

    for (final clues in patterns) {
      if (clues.isEmpty) continue;
      final placements = enumeratePlacements(n, clues);
      if (placements.isEmpty) continue;

      var determined = 0;
      for (var i = 0; i < n; i++) {
        final allFilled = placements.every((p) => p[i] == 1);
        final allEmpty = placements.every((p) => p[i] == 0);
        if (allFilled || allEmpty) determined++;
      }
      final blockSum = clues.fold<int>(0, (a, b) => a + b);
      stats.add(LineStats(clues, placements.length, determined, blockSum / n));
    }

    // 找出有确定格的最低密度
    final effective = stats.where((s) => s.determined > 0).toList();
    if (effective.isEmpty) {
      stdout.writeln('  ${n.toString().padLeft(4)}  （无任何线索组合能确定格）');
      continue;
    }
    effective.sort((a, b) => a.density.compareTo(b.density));
    final minDensity = effective.first.density;

    // 该密度下所有组合的确定格分布
    final atMin = stats.where((s) => s.density == minDensity).toList();
    final determinedSet = atMin.map((s) => s.determined).toSet().toList()..sort();

    stdout.writeln('  ${n.toString().padLeft(4)}  '
        '${minDensity.toStringAsFixed(3).padRight(12)}  '
        '${effective.first.clues.join(' ').padRight(12)}  '
        '$determinedSet');
  }

  stdout.writeln('\n## 各行长下「确定格 = 0」的最大密度');
  stdout.writeln('  行长  无效密度上界  该密度下线索示例');
  stdout.writeln('  ----  ------------  ----------------');

  for (var n = 4; n <= 14; n++) {
    final patterns = allCluePatterns(n);
    var maxUseless = 0.0;
    var example = <int>[];

    for (final clues in patterns) {
      if (clues.isEmpty) continue;
      final placements = enumeratePlacements(n, clues);
      if (placements.isEmpty) continue;

      var determined = 0;
      for (var i = 0; i < n; i++) {
        final allFilled = placements.every((p) => p[i] == 1);
        final allEmpty = placements.every((p) => p[i] == 0);
        if (allFilled || allEmpty) determined++;
      }
      final blockSum = clues.fold<int>(0, (a, b) => a + b);
      final density = blockSum / n;

      if (determined == 0 && density > maxUseless) {
        maxUseless = density;
        example = clues;
      }
    }

    stdout.writeln('  ${n.toString().padLeft(4)}  '
        '${maxUseless.toStringAsFixed(3).padRight(12)}  '
        '${example.join(' ')}');
  }

  stdout.writeln('\n## 结论检验：密度是否是「有确定格」的充分/必要条件');
  stdout.writeln('  检验同密度下确定格是否恒定（若不恒定，说明密度不足以作为判据）');
  stdout.writeln('  行长  密度    确定格取值    是否恒定');
  stdout.writeln('  ----  ------  ------------  --------');

  for (var n = 5; n <= 12; n++) {
    final patterns = allCluePatterns(n);
    final byDensity = <String, Set<int>>{};

    for (final clues in patterns) {
      if (clues.isEmpty) continue;
      final placements = enumeratePlacements(n, clues);
      if (placements.isEmpty) continue;

      var determined = 0;
      for (var i = 0; i < n; i++) {
        final allFilled = placements.every((p) => p[i] == 1);
        final allEmpty = placements.every((p) => p[i] == 0);
        if (allFilled || allEmpty) determined++;
      }
      final blockSum = clues.fold<int>(0, (a, b) => a + b);
      final key = (blockSum / n).toStringAsFixed(3);
      byDensity.putIfAbsent(key, () => <int>{}).add(determined);
    }

    for (final entry in byDensity.entries) {
      final values = entry.value.toList()..sort();
      if (values.length > 1) {
        stdout.writeln('  ${n.toString().padLeft(4)}  ${entry.key}  '
            '${values.toString().padRight(12)}  否');
      }
    }
  }
}
