import 'package:flutter/material.dart';

import '../services/haptic_service.dart';
import '../services/storage_service.dart';

/// Hub 战绩面板里的一个指标格。
class HubMetricData {
  const HubMetricData({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;

  /// 是否用主题色强调该数值。
  final bool accent;
}

/// Hub 规格列表里的一行。
class HubPresetRowData {
  const HubPresetRowData({
    required this.title,
    required this.subtitle,
    required this.record,
    required this.onTap,
    this.winsLabel = '胜',
    this.winsSuffix = '',
    this.emptyLabel = '未通关',
  });

  final String title;
  final String subtitle;
  final GameRecord record;
  final VoidCallback onTap;

  /// 战绩文案前缀，如 `胜 12` / `完成 12 局`。
  final String winsLabel;

  /// 战绩文案后缀，如 `局`。
  final String winsSuffix;

  /// 无战绩时显示的占位文案。
  final String emptyLabel;
}

/// 统一的三级架构中枢页骨架。
///
/// 只负责**结构与视觉**：顶栏、`?` 帮助入口、徽章标题区、战绩面板、
/// 规格列表。各游戏通过 slot 与数据注入差异，不在骨架里写业务规则。
///
/// 设计约束：
/// - 不接管存档、结算、Rating 等业务逻辑，这些由各游戏自己声明；
/// - [metrics] 固定为 3 格，保持瑞士网格的对称性；
/// - 预留 [extraSections] 给需要变体切换、局内偏好、自定义弹窗的 Hub。
class GameHubScaffold extends StatelessWidget {
  const GameHubScaffold({
    super.key,
    required this.title,
    required this.tagline,
    required this.emblem,
    required this.onOpenGuide,
    required this.metrics,
    required this.presets,
    this.guideTooltip = '玩法与技巧',
    this.presetsTitle = '选择规格',
    this.extraSections = const <Widget>[],
  });

  final String title;
  final String tagline;
  final Widget emblem;

  /// 顶栏 `?` 的点击回调，由各游戏决定用统一弹窗还是自建图文页。
  final VoidCallback onOpenGuide;
  final String guideTooltip;

  /// 战绩面板的三格指标。
  final List<HubMetricData> metrics;

  final String presetsTitle;

  /// 规格列表。
  final List<HubPresetRowData> presets;

  /// 插在战绩面板与规格列表之间的额外区块（变体切换、局内偏好等）。
  final List<Widget> extraSections;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(title),
        actions: [
          IconButton(
            tooltip: guideTooltip,
            onPressed: () {
              HapticService.selection();
              onOpenGuide();
            },
            icon: const Icon(Icons.help_outline_rounded, size: 21),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: cs.outlineVariant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _HubHeader(emblem: emblem, title: title, tagline: tagline),
          const SizedBox(height: 16),
          HubMetricsBar(metrics: metrics),
          for (final section in extraSections) ...[
            const SizedBox(height: 18),
            section,
          ],
          if (presets.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              presetsTitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            HubPresetList(presets: presets),
          ],
        ],
      ),
    );
  }
}

class _HubHeader extends StatelessWidget {
  const _HubHeader({
    required this.emblem,
    required this.title,
    required this.tagline,
  });

  final Widget emblem;
  final String title;
  final String tagline;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        emblem,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tagline,
                style: TextStyle(
                  fontSize: 13,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 统一的三格战绩面板。
class HubMetricsBar extends StatelessWidget {
  const HubMetricsBar({super.key, required this.metrics});

  final List<HubMetricData> metrics;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(3),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < metrics.length; i++) ...[
              if (i > 0) VerticalDivider(width: 1, color: cs.outlineVariant),
              Expanded(child: HubMetricCell(data: metrics[i])),
            ],
          ],
        ),
      ),
    );
  }
}

class HubMetricCell extends StatelessWidget {
  const HubMetricCell({super.key, required this.data});

  final HubMetricData data;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
      child: Column(
        children: [
          Text(
            data.label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: data.accent ? cs.primary : cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// 统一的规格列表。
class HubPresetList extends StatelessWidget {
  const HubPresetList({super.key, required this.presets});

  final List<HubPresetRowData> presets;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        children: [
          for (var i = 0; i < presets.length; i++) ...[
            if (i > 0) Divider(height: 1, color: cs.outlineVariant),
            HubPresetRow(data: presets[i]),
          ],
        ],
      ),
    );
  }
}

class HubPresetRow extends StatelessWidget {
  const HubPresetRow({super.key, required this.data});

  final HubPresetRowData data;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final record = data.record;
    return InkWell(
      onTap: data.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Text(
                    data.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      data.subtitle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (record.bestSeconds != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDuration(record.bestSeconds!),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                  Text(
                    '${data.winsLabel} ${record.wins}${data.winsSuffix}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            else
              Text(
                data.emptyLabel,
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
