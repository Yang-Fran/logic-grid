// 残局档 L3 假设反证的「人力可行性」探针。
//
// 判据：L3 反证对人类是否可行，取决于两件事——
// 1. 试错成本：要假设多少个格才撞上可反证的那个（太高 → 人找不到突破口）
// 2. 反证链深度：假设成立后要传播几轮才矛盾（太深 → 找到了也推不到底）
//
// 用法：dart run scripts/probe_lookahead_cost.dart [样本数]

import 'dart:io';

import 'package:puzzle_collection/games/nonogram/nonogram_engine.dart';

const int _defaultSamples = 10;

void main(List<String> args) {
  final samples = args.isNotEmpty
      ? (int.tryParse(args.first) ?? _defaultSamples)
      : _defaultSamples;

  stdout.writeln('=== L3 假设反证的人力可行性 ===');
  stdout.writeln('每规格样本数: $samples\n');
  stdout.writeln(
    '规格'.padRight(20) +
        '卡点'.padLeft(6) +
        '试错/卡点'.padLeft(11) +
        '最大试错'.padLeft(9) +
        '反证轮'.padLeft(8) +
        '最大轮'.padLeft(8) +
        '搜索面'.padLeft(8) +
        '解完率'.padLeft(8),
  );
  stdout.writeln('-' * 80);

  for (final variant in NonogramVariant.values) {
    for (final config in NonogramConfig.presetsFor(variant)) {
      _analyze(config, samples);
    }
  }
}

void _analyze(NonogramConfig config, int samples) {
  final stucks = <int>[];
  final avgProbes = <double>[];
  final maxProbes = <int>[];
  final avgRounds = <double>[];
  final maxRounds = <int>[];
  final ratios = <double>[];
  var solved = 0;
  var total = 0;

  for (var i = 0; i < samples; i++) {
    final p = generateNonogramSync(config, seed: 7000 + i);
    final prof = analyzeLookaheadCost(
      rows: p.rows,
      cols: p.cols,
      rowClues: p.rowClues,
      colClues: p.colClues,
    );
    total++;
    if (prof.solvedCompletely) solved++;
    stucks.add(prof.stuckCount);
    if (prof.stuckCount > 0) {
      avgProbes.add(prof.avgProbes);
      maxProbes.add(prof.maxProbes);
      avgRounds.add(prof.avgRounds);
      maxRounds.add(prof.maxRounds);
      ratios.add(prof.avgUnsolvedRatio);
    }
  }

  if (stucks.isEmpty) return;

  String f(List<double> xs) =>
      xs.isEmpty ? '-' : (xs.reduce((a, b) => a + b) / xs.length).toStringAsFixed(1);
  String fi(List<int> xs) =>
      xs.isEmpty ? '-' : xs.reduce((a, b) => a > b ? a : b).toString();

  stdout.writeln(
    '${config.variant.name}/${config.id}'.padRight(20) +
        (stucks.reduce((a, b) => a + b) / stucks.length).toStringAsFixed(1).padLeft(6) +
        f(avgProbes).padLeft(11) +
        fi(maxProbes).padLeft(9) +
        f(avgRounds).padLeft(8) +
        fi(maxRounds).padLeft(8) +
        f(ratios).padLeft(8) +
        '$solved/$total'.padLeft(8),
  );
}
