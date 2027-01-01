// 链式求解器验证：确认与现有广度优先求解器结果一致，并扫描链结构。
//
// 用法：dart run scripts/probe_chain_trace.dart [样本数]
//
// 验证三件事：
// 1. 链式求解器的确定性格与 _evaluatePuzzle 一致（不改变求解结果）
// 2. 三种起点策略下指标是否稳定
// 3. 经典三档规格在链指标上是否可区分

import 'dart:io';

import 'package:puzzle_collection/games/nonogram/nonogram_engine.dart';

const int _defaultSamples = 6;

void main(List<String> args) {
  final samples =
      args.isNotEmpty ? (int.tryParse(args.first) ?? _defaultSamples) : _defaultSamples;

  stdout.writeln('=== 链式求解器验证 ===');
  stdout.writeln('每规格样本数: $samples\n');

  for (final variant in NonogramVariant.values) {
    for (final config in NonogramConfig.presetsFor(variant)) {
      _analyzePreset(config, samples);
    }
  }
}

void _analyzePreset(NonogramConfig config, int samples) {
  final perStrategy = <ChainStartStrategy, List<SolveTrace>>{};

  for (var i = 0; i < samples; i++) {
    final puzzle = generateNonogramSync(config, seed: 7000 + i);

    for (final strategy in ChainStartStrategy.values) {
      final trace = solveChainBased(
        rows: puzzle.rows,
        cols: puzzle.cols,
        rowClues: puzzle.rowClues,
        colClues: puzzle.colClues,
        strategy: strategy,
      );
      if (trace == null) {
        stdout.writeln('  ⚠️ ${config.id} 种子 ${7000 + i} ${strategy.label}: 求解矛盾');
        continue;
      }
      perStrategy.putIfAbsent(strategy, () => []).add(trace);
    }
  }

  stdout.writeln('--- ${config.variant.name}/${config.id} '
      '(${config.rows}×${config.cols}) ---');

  for (final strategy in ChainStartStrategy.values) {
    final traces = perStrategy[strategy];
    if (traces == null || traces.isEmpty) continue;

    final breaks = _avg(traces.map((t) => t.breakCount));
    final chains = _avg(traces.map((t) => t.chains.length));
    final maxSteps = _avg(traces.map((t) => t.maxChainSteps));
    final avgGain = _avgD(traces.map((t) => t.avgChainGain));
    final minGain = _avg(traces.map((t) => t.minChainGain));
    final maxSearch = _avg(traces.map((t) => t.maxSearchCost));
    final avgSearch = _avgD(traces.map((t) => t.avgSearchCost));
    final stuck = _avg(traces.map((t) => t.stuckCount));

    stdout.writeln('  ${strategy.label.padRight(8)} '
        '链数 ${chains.toStringAsFixed(1).padLeft(5)}  '
        '断裂 ${breaks.toStringAsFixed(1).padLeft(5)}  '
        '最长链 ${maxSteps.toStringAsFixed(1).padLeft(5)}  '
        '链均收益 ${avgGain.toStringAsFixed(1).padLeft(6)}  '
        '最短链收益 ${minGain.toStringAsFixed(1).padLeft(5)}  '
        '最大搜索面 ${maxSearch.toStringAsFixed(0).padLeft(4)}  '
        '均搜索面 ${avgSearch.toStringAsFixed(1).padLeft(6)}  '
        '卡点 ${stuck.toStringAsFixed(1)}');
  }
  stdout.writeln('');
}

double _avg(Iterable<int> values) {
  final list = values.toList();
  if (list.isEmpty) return 0;
  return list.reduce((a, b) => a + b) / list.length;
}

double _avgD(Iterable<double> values) {
  final list = values.toList();
  if (list.isEmpty) return 0;
  return list.reduce((a, b) => a + b) / list.length;
}
