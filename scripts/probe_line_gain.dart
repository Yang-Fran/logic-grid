// 验证「黑块密度」与「单行信息收益」的关系。
//
// 用法：dart run scripts/probe_line_gain.dart
//
// 独立枚举所有合法摆放，不依赖引擎私有 API，用于检验启发式假设。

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
      // 块后必须留至少 1 格间隔（除非是最后一个块）
      final next = start + len + 1;
      if (next > n && clueIdx != clues.length - 1) continue;
      if (start + len > n) continue;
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

class LineGain {
  LineGain(this.clues, this.arrangements, this.filled, this.crossed, this.density);

  final List<int> clues;
  final int arrangements;

  /// 所有方案中都涂黑的格数（交集）。
  final int filled;

  /// 所有方案中都留空的格数（补集的交集）。
  final int crossed;

  /// 黑块密度 = 块总长 / 行长。
  final double density;

  int get determined => filled + crossed;
}

LineGain analyze(int n, List<int> clues) {
  final placements = enumeratePlacements(n, clues);
  if (placements.isEmpty) {
    return LineGain(clues, 0, 0, 0, 0);
  }
  var filled = 0;
  var crossed = 0;
  for (var i = 0; i < n; i++) {
    final allFilled = placements.every((p) => p[i] == 1);
    final allEmpty = placements.every((p) => p[i] == 0);
    if (allFilled) filled++;
    if (allEmpty) crossed++;
  }
  final blockSum = clues.fold<int>(0, (a, b) => a + b);
  return LineGain(clues, placements.length, filled, crossed, blockSum / n);
}

void main() {
  stdout.writeln('=== 单行信息收益分析 ===\n');

  stdout.writeln('## 用户提出的例子：5 格里的「3」vs「1 2」');
  for (final clues in [
    [3],
    [1, 2],
    [4],
    [2, 1],
    [2],
    [1, 1],
  ]) {
    final g = analyze(5, clues);
    stdout.writeln('  线索 ${clues.join(' ').padRight(6)} '
        '方案数 ${g.arrangements.toString().padLeft(2)}  '
        '确定格 ${g.determined.toString().padLeft(2)} '
        '(涂 ${g.filled} / 空 ${g.crossed})  '
        '密度 ${g.density.toStringAsFixed(2)}');
  }

  stdout.writeln('\n## 密度 vs 确定格（行长 8，全线索组合）');
  stdout.writeln('  密度   方案数  确定格  线索');
  final rows = <LineGain>[];
  for (var n = 8; n >= 1; n--) {
    _collect(8, [n], rows);
  }
  // 补充多块组合
  for (var a = 1; a <= 5; a++) {
    for (var b = 1; b <= 4; b++) {
      if (a + b + 1 > 8) continue;
      rows.add(analyze(8, [a, b]));
    }
  }
  rows.sort((x, y) => x.density.compareTo(y.density));
  for (final g in rows) {
    if (g.arrangements == 0) continue;
    stdout.writeln('  ${g.density.toStringAsFixed(2)}   '
        '${g.arrangements.toString().padLeft(3)}     '
        '${g.determined.toString().padLeft(3)}     '
        '${g.clues.join(' ')}');
  }

  stdout.writeln('\n## 关键检验：密度相同但确定格不同的例子');
  final byDensity = <String, List<LineGain>>{};
  for (final g in rows) {
    if (g.arrangements == 0) continue;
    byDensity.putIfAbsent(g.density.toStringAsFixed(2), () => []).add(g);
  }
  for (final entry in byDensity.entries) {
    final determined = entry.value.map((g) => g.determined).toSet();
    if (determined.length > 1) {
      stdout.writeln('  密度 ${entry.key} → 确定格取值 ${determined.toList()..sort()}');
      for (final g in entry.value) {
        stdout.writeln('      线索 ${g.clues.join(' ').padRight(8)} '
            '方案 ${g.arrangements.toString().padLeft(3)}  '
            '确定 ${g.determined.toString().padLeft(2)}');
      }
    }
  }
}

void _collect(int n, List<int> clues, List<LineGain> out) {
  out.add(analyze(n, clues));
}
