// 难度权重拟合：读入手机导出的标定 JSON，产出难度权重与验证集准确率。
//
// 用法：
//   dart run scripts/fit_difficulty_weights.dart <标定.json> [--features]
//
// 流程：
//   1. 读入标注样本，用当前求解器为每题重算特征（题目定义已随样本保存）
//   2. 留出验证集（按时间顺序取最后 20%），只在训练集上拟合
//   3. 序数逻辑回归（3 档），梯度下降优化
//   4. 输出权重表 + 训练/验证准确率 + 逐特征单变量区分度
//
// 关键约束：验证集准确率才是真实预测能力。若验证准确率远低于训练准确率，
// 说明特征过多、样本过少，应当砍特征而不是继续调权重。

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:puzzle_collection/games/nonogram/nonogram_engine.dart';

class _Sample {
  _Sample({
    required this.features,
    required this.label,
    required this.configId,
    required this.resumed,
    required this.elapsed,
  });

  final Map<String, double> features;
  final int label; // 0 轻松 / 1 有点难 / 2 很难
  final String configId;
  final bool resumed;
  final int elapsed;
}

void main(List<String> args) {
  if (args.isEmpty) {
    stdout.writeln('用法: dart run scripts/fit_difficulty_weights.dart <标定.json> [--features]');
    exit(1);
  }

  final file = File(args.first);
  if (!file.existsSync()) {
    stdout.writeln('文件不存在: ${args.first}');
    exit(1);
  }

  final decoded = jsonDecode(file.readAsStringSync());
  final rawSamples = (decoded['samples'] as List?) ?? const [];

  stdout.writeln('=== 难度权重拟合 ===');
  stdout.writeln('读入样本: ${rawSamples.length} 条\n');

  if (rawSamples.length < 12) {
    stdout.writeln('样本太少（至少需要 12 条才能留出验证集）。');
    stdout.writeln('建议：先标 40 题跑一版，看哪些特征无效，砍掉后再补样本。');
    exit(1);
  }

  // 1) 重算特征
  final samples = <_Sample>[];
  for (final raw in rawSamples) {
    final s = raw as Map<String, dynamic>;
    final rowClues = _parseClues(s['rowClues']);
    final colClues = _parseClues(s['colClues']);
    if (rowClues.isEmpty || colClues.isEmpty) continue;

    final rows = (s['rows'] as num).toInt();
    final cols = (s['cols'] as num).toInt();
    final feats = _extractFeatures(
      rows: rows,
      cols: cols,
      rowClues: rowClues,
      colClues: colClues,
    );
    if (feats == null) continue;

    samples.add(_Sample(
      features: feats,
      label: (s['label'] as num).toInt(),
      configId: s['config'] as String? ?? '',
      resumed: s['resumed'] as bool? ?? false,
      elapsed: (s['elapsed'] as num?)?.toInt() ?? 0,
    ));
  }

  stdout.writeln('成功计算特征: ${samples.length} 条');
  if (samples.length < 12) {
    stdout.writeln('有效样本不足，退出。');
    exit(1);
  }

  // 标注分布
  final dist = <int, int>{0: 0, 1: 0, 2: 0};
  for (final s in samples) {
    dist[s.label] = (dist[s.label] ?? 0) + 1;
  }
  stdout.writeln('标注分布: 轻松 ${dist[0]} / 有点难 ${dist[1]} / 很难 ${dist[2]}');

  final resumedCount = samples.where((s) => s.resumed).length;
  if (resumedCount > 0) {
    stdout.writeln('⚠️ 其中 $resumedCount 条为续玩样本，用时不完整，'
        '已从用时特征中排除。');
  }

  // 2) 时间顺序切分：最后 20% 作验证集
  final valCount = max(4, (samples.length * 0.2).round());
  final train = samples.sublist(0, samples.length - valCount);
  final val = samples.sublist(samples.length - valCount);
  stdout.writeln('训练集 ${train.length} 条 / 验证集 ${val.length} 条\n');

  // 特征名（排除用时——它只在玩家通关时可得，不能用于给题目打分）
  final featureNames = samples.first.features.keys.toList();

  // 3) 单变量区分度
  stdout.writeln('--- 单特征区分度（与标注的相关性，绝对值越大越有预测力）---');
  final scored = <String, double>{};
  for (final name in featureNames) {
    final r = _pearson(
      [for (final s in samples) s.features[name]!],
      [for (final s in samples) s.label.toDouble()],
    );
    scored[name] = r;
  }
  final sorted = scored.entries.toList()
    ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
  for (final e in sorted) {
    final bar = '█' * (e.value.abs() * 30).round();
    stdout.writeln('  ${e.key.padRight(20)} ${e.value.toStringAsFixed(3).padLeft(7)}  $bar');
  }
  stdout.writeln('');

  if (args.contains('--features')) {
    stdout.writeln('（--features 模式：仅输出单变量区分度，不拟合）');
    return;
  }

  // 4) 标准化 + 序数逻辑回归
  final means = <String, double>{};
  final stds = <String, double>{};
  for (final name in featureNames) {
    final xs = [for (final s in samples) s.features[name]!];
    final m = xs.reduce((a, b) => a + b) / xs.length;
    final v = xs.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / xs.length;
    means[name] = m;
    stds[name] = v <= 1e-12 ? 1.0 : sqrt(v);
  }

  List<double> toVec(Map<String, double> f) => [
        for (final name in featureNames) (f[name]! - means[name]!) / stds[name]!,
      ];

  final trainX = [for (final s in train) toVec(s.features)];
  final trainY = [for (final s in train) s.label];
  final valX = [for (final s in val) toVec(s.features)];
  final valY = [for (final s in val) s.label];

  // 两个阈值：P(y>=1) 与 P(y>=2)
  final w1 = List<double>.filled(featureNames.length, 0.0);
  final w2 = List<double>.filled(featureNames.length, 0.0);
  var b1 = 0.0;
  var b2 = 0.0;

  const lr = 0.08;
  const epochs = 4000;
  const l2 = 0.02;

  for (var ep = 0; ep < epochs; ep++) {
    final g1 = List<double>.filled(featureNames.length, 0.0);
    final g2 = List<double>.filled(featureNames.length, 0.0);
    var gb1 = 0.0;
    var gb2 = 0.0;

    for (var i = 0; i < trainX.length; i++) {
      final x = trainX[i];
      final y = trainY[i];

      final p1 = _sigmoid(_dot(w1, x) + b1);
      final p2 = _sigmoid(_dot(w2, x) + b2);
      final t1 = y >= 1 ? 1.0 : 0.0;
      final t2 = y >= 2 ? 1.0 : 0.0;
      final e1 = p1 - t1;
      final e2 = p2 - t2;

      for (var j = 0; j < x.length; j++) {
        g1[j] += e1 * x[j];
        g2[j] += e2 * x[j];
      }
      gb1 += e1;
      gb2 += e2;
    }

    final n = trainX.length;
    for (var j = 0; j < w1.length; j++) {
      w1[j] -= lr * (g1[j] / n + l2 * w1[j]);
      w2[j] -= lr * (g2[j] / n + l2 * w2[j]);
    }
    b1 -= lr * gb1 / n;
    b2 -= lr * gb2 / n;
  }

  // 5) 评估
  int predict(List<double> x) {
    final p1 = _sigmoid(_dot(w1, x) + b1);
    final p2 = _sigmoid(_dot(w2, x) + b2);
    if (p2 >= 0.5) return 2;
    if (p1 >= 0.5) return 1;
    return 0;
  }

  var trainOk = 0;
  for (var i = 0; i < trainX.length; i++) {
    if (predict(trainX[i]) == trainY[i]) trainOk++;
  }
  var valOk = 0;
  for (var i = 0; i < valX.length; i++) {
    if (predict(valX[i]) == valY[i]) valOk++;
  }

  final trainAcc = trainOk / trainX.length;
  final valAcc = valOk / valX.length;

  // 多数类基线
  final trainMajority = _majority(trainY);
  final valBaseline =
      valY.where((y) => y == trainMajority).length / valY.length;

  // 验证集必须覆盖训练集的多数类，否则基线失真、准确率不可比。
  final trainDist = <int, int>{0: 0, 1: 0, 2: 0};
  for (final y in trainY) {
    trainDist[y] = (trainDist[y] ?? 0) + 1;
  }
  final valDist = <int, int>{0: 0, 1: 0, 2: 0};
  for (final y in valY) {
    valDist[y] = (valDist[y] ?? 0) + 1;
  }
  stdout.writeln('训练集分布: 轻松 ${trainDist[0]} / 有点难 ${trainDist[1]} / 很难 ${trainDist[2]}');
  stdout.writeln('验证集分布: 轻松 ${valDist[0]} / 有点难 ${valDist[1]} / 很难 ${valDist[2]}');
  if (valDist[trainMajority] == 0) {
    stdout.writeln('⚠️ 验证集没有训练集多数类样本，基线失真。');
    stdout.writeln('   标注时请打乱规格顺序，避免最后几局集中在同一档。');
  }
  stdout.writeln('');

  stdout.writeln('--- 拟合结果 ---');
  stdout.writeln('训练集准确率: ${(trainAcc * 100).toStringAsFixed(1)}%');
  stdout.writeln('验证集准确率: ${(valAcc * 100).toStringAsFixed(1)}%  ← 真实预测能力');
  stdout.writeln('验证集多数类基线: ${(valBaseline * 100).toStringAsFixed(1)}%');
  stdout.writeln('');

  if (valAcc - valBaseline < 0.08) {
    stdout.writeln('⚠️ 验证准确率未明显超过基线——现有特征没有抓住你的体感。');
    stdout.writeln('   应当新增特征，而不是继续调权重。');
    stdout.writeln('');
  }
  if (trainAcc - valAcc > 0.15) {
    stdout.writeln('⚠️ 训练/验证差距过大（过拟合）。');
    stdout.writeln('   应当砍掉权重接近 0 的特征，然后补样本。');
    stdout.writeln('');
  }

  stdout.writeln('--- 权重表（标准化空间，按重要性排序）---');
  final importance = <int, double>{};
  for (var j = 0; j < featureNames.length; j++) {
    importance[j] = (w1[j].abs() + w2[j].abs()) / 2;
  }
  final order = importance.keys.toList()
    ..sort((a, b) => importance[b]!.compareTo(importance[a]!));

  for (final j in order) {
    final name = featureNames[j];
    final mag = importance[j]!;
    final bar = '█' * min(30, (mag * 12).round());
    stdout.writeln('  ${name.padRight(20)} '
        'w1=${w1[j].toStringAsFixed(3).padLeft(7)} '
        'w2=${w2[j].toStringAsFixed(3).padLeft(7)}  $bar');
  }
  stdout.writeln('');
  stdout.writeln('截距: b1=${b1.toStringAsFixed(3)} b2=${b2.toStringAsFixed(3)}');
  stdout.writeln('');
  stdout.writeln('标准化参数（用于把权重移植到引擎）:');
  for (final name in featureNames) {
    stdout.writeln('  $name: mean=${means[name]!.toStringAsFixed(4)} '
        'std=${stds[name]!.toStringAsFixed(4)}');
  }

  // 用时辅助判断
  stdout.writeln('');
  stdout.writeln('--- 用时与标注的相关性（辅助判断，不进权重）---');
  final clean = samples.where((s) => !s.resumed).toList();
  if (clean.length >= 8) {
    final r = _pearson(
      [for (final s in clean) s.elapsed / (s.features['cells'] ?? 1)],
      [for (final s in clean) s.label.toDouble()],
    );
    stdout.writeln('  每格用时 vs 标注: r=${r.toStringAsFixed(3)}');
    if (r.abs() < 0.2) {
      stdout.writeln('  用时与体感几乎无关——可能你的标注更多反映「卡点」而非「耗时」。');
    } else {
      stdout.writeln('  用时与体感相关，可作为标注一致性的交叉校验。');
    }
  }
}

List<List<int>> _parseClues(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final line in raw)
      if (line is List) [for (final v in line) (v as num).toInt()],
  ];
}

/// 为一道题提取难度特征。
///
/// 全部来自链式求解器与反证成本测量，不含任何玩家数据——
/// 这样同一套权重可以给任何玩家评分。
Map<String, double>? _extractFeatures({
  required int rows,
  required int cols,
  required List<List<int>> rowClues,
  required List<List<int>> colClues,
}) {
  final trace = solveChainBased(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
  );
  if (trace == null) return null;

  final prof = analyzeLookaheadCost(
    rows: rows,
    cols: cols,
    rowClues: rowClues,
    colClues: colClues,
  );

  final totalCells = rows * cols;
  final steps = trace.chains.fold(0, (a, c) => a + c.steps);

  return {
    'cells': totalCells.toDouble(),
    'chains': trace.chains.length.toDouble(),
    'breaks': trace.breakCount.toDouble(),
    'stuck': trace.stuckCount.toDouble(),
    'steps': steps.toDouble(),
    'stepsPerCell': steps / totalCells,
    'maxChainSteps': trace.maxChainSteps.toDouble(),
    'avgChainGain': trace.avgChainGain,
    'minChainGain': trace.minChainGain.toDouble(),
    'maxSearchCost': trace.maxSearchCost.toDouble(),
    'avgSearchCost': trace.avgSearchCost,
    'avgProbes': prof.avgProbes,
    'maxProbes': prof.maxProbes.toDouble(),
    'avgRounds': prof.avgRounds,
    'maxRounds': prof.maxRounds.toDouble(),
    'avgUnsolvedRatio': prof.avgUnsolvedRatio,
  };
}

double _dot(List<double> w, List<double> x) {
  var s = 0.0;
  for (var i = 0; i < w.length; i++) {
    s += w[i] * x[i];
  }
  return s;
}

double _sigmoid(double z) => 1.0 / (1.0 + exp(-z.clamp(-30.0, 30.0)));

double _pearson(List<double> xs, List<double> ys) {
  if (xs.length != ys.length || xs.length < 2) return 0.0;
  final n = xs.length;
  final mx = xs.reduce((a, b) => a + b) / n;
  final my = ys.reduce((a, b) => a + b) / n;
  var num = 0.0;
  var dx = 0.0;
  var dy = 0.0;
  for (var i = 0; i < n; i++) {
    final a = xs[i] - mx;
    final b = ys[i] - my;
    num += a * b;
    dx += a * a;
    dy += b * b;
  }
  final den = sqrt(dx * dy);
  return den <= 1e-12 ? 0.0 : num / den;
}

int _majority(List<int> ys) {
  final counts = <int, int>{};
  for (final y in ys) {
    counts[y] = (counts[y] ?? 0) + 1;
  }
  var best = ys.first;
  var bestN = 0;
  counts.forEach((k, v) {
    if (v > bestN) {
      best = k;
      bestN = v;
    }
  });
  return best;
}
