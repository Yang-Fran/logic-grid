// 经典档「总推理长度 / 操作总数」探针。
//
// 目的：验证经典三档在链数恒为 1（无断裂、无卡点）的前提下，
// 总推理长度与操作总数是否仍随规格递增——若是，则经典档的难度
// 表达是「工作量递增」而非「结构变难」，符合「解压款」的设计定位。
//
// 用法：dart run scripts/probe_effort_volume.dart [样本数]

import 'dart:io';

import 'package:puzzle_collection/games/nonogram/nonogram_engine.dart';

const int _defaultSamples = 8;

void main(List<String> args) {
  final samples = args.isNotEmpty
      ? (int.tryParse(args.first) ?? _defaultSamples)
      : _defaultSamples;

  stdout.writeln('=== 推理长度 / 操作量探针 ===');
  stdout.writeln('每规格样本数: $samples\n');
  stdout.writeln(
    '规格'.padRight(18) +
        '格数'.padLeft(6) +
        '链数'.padLeft(7) +
        '断裂'.padLeft(7) +
        '卡点'.padLeft(7) +
        '推进步'.padLeft(8) +
        '确定格'.padLeft(8) +
        '步/格'.padLeft(8) +
        '规格分'.padLeft(8),
  );
  stdout.writeln('-' * 88);

  for (final variant in NonogramVariant.values) {
    for (final config in NonogramConfig.presetsFor(variant)) {
      _analyze(config, samples);
    }
  }
}

void _analyze(NonogramConfig config, int samples) {
  final chains = <int>[];
  final breaks = <int>[];
  final stucks = <int>[];
  final steps = <int>[];
  final gains = <int>[];
  final scores = <int>[];

  for (var i = 0; i < samples; i++) {
    final p = generateNonogramSync(config, seed: 7000 + i);
    final t = solveChainBased(
      rows: p.rows,
      cols: p.cols,
      rowClues: p.rowClues,
      colClues: p.colClues,
    );
    if (t == null) continue;

    chains.add(t.chains.length);
    breaks.add(t.breakCount);
    stucks.add(t.stuckCount);
    steps.add(t.chains.fold(0, (a, c) => a + c.steps));
    gains.add(t.chains.fold(0, (a, c) => a + c.totalGain));
    scores.add(p.difficultyScore);
  }

  if (steps.isEmpty) return;

  final cells = config.rows * config.cols;
  final avgSteps = _avg(steps);
  final avgGain = _avg(gains);

  stdout.writeln(
    '${config.variant.name}/${config.id}'.padRight(18) +
        '$cells'.padLeft(6) +
        _avg(chains).toStringAsFixed(1).padLeft(7) +
        _avg(breaks).toStringAsFixed(1).padLeft(7) +
        _avg(stucks).toStringAsFixed(1).padLeft(7) +
        avgSteps.toStringAsFixed(1).padLeft(8) +
        avgGain.toStringAsFixed(1).padLeft(8) +
        (avgSteps / cells).toStringAsFixed(3).padLeft(8) +
        _avg(scores).toStringAsFixed(0).padLeft(8),
  );
}

double _avg(List<int> xs) =>
    xs.isEmpty ? 0.0 : xs.reduce((a, b) => a + b) / xs.length;
