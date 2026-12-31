import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import '../../widgets/game_modals.dart';
import 'watersort_engine.dart';
import 'watersort_prefs.dart';
import 'watersort_screen.dart';

class WaterSortHubScreen extends StatefulWidget {
  const WaterSortHubScreen({super.key});

  @override
  State<WaterSortHubScreen> createState() => _WaterSortHubScreenState();
}

class _WaterSortHubScreenState extends State<WaterSortHubScreen> {
  WaterSortVariant _variant = WaterSortVariant.classic;

  @override
  void initState() {
    super.initState();
    WaterSortPrefs.instance.ensureLoaded();
  }

  Future<void> _openPlay(WaterSortConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => WaterSortScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  void _openGuideSheet() {
    showGameGuideSheet(
      context,
      code: 'WATER SORT',
      title: '分色试管',
      subtitle: '倒水规则、盲盒模式与小容器道具',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '核心规则',
          body: '先轻点源试管（试管微微抬起），再轻点目标试管，即可将顶部同色液体倒入空管或顶部颜色相同的试管中。当所有非空试管均只剩单一纯色且装满 4 格即通关。每种颜色均配有独立几何辨色徽记，可在下方「局内偏好」中按需开关。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '盲盒模式',
          body: '盲盒模式下，试管下方的液体初始为未知状态（显示 ?），只有将上层液体倒走后才会逐层揭晓颜色。',
        ),
        GuideSection(
          indexLabel: '03',
          title: '临时小容器（灵感点 ◆）',
          body: '陷入僵局时可在底部操作栏借用临时迷你缓冲管，每局最多 2 次：第 1 次消耗 2 ◆ 新增 1 根 1 格小容器，第 2 次消耗 4 ◆ 将其扩容至 2 格。常规撤销永久免费，且撤销倒水时已激活的小容器会保持存在。',
        ),
      ],
      algorithmSubtitle: '双空管缓冲拓扑 + 独立容量与栈式回溯',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '双空管保证可解性',
          body: '每局均配备 2 根标准 4 格空试管作为中转缓冲，保证均衡分配的 N 色 4 层状态可经由有限步分拣归位。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '独立容量与无损撤销栈',
          body: '引擎为每根试管维护独立容量（标准管 4 格、临时缓冲管 1 或 2 格）。倒水与通关判定均按单管容量执行，撤销回溯时自动保留已购小容器，不重复扣费。',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = WaterSortConfig.presetsFor(_variant);

    var totalWins = 0;
    var bestStreak = 0;
    for (final p in presets) {
      final r = StorageService.instance.getRecord(p.recordKey);
      totalWins += r.wins;
      if (r.bestStreak > bestStreak) bestStreak = r.bestStreak;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('分色试管'),
        actions: [
          IconButton(
            tooltip: '玩法说明',
            onPressed: _openGuideSheet,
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
          Row(
            children: [
              const WaterSortEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '分色试管',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _variant.description,
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final v in WaterSortVariant.values) ...[
                Expanded(
                  child: Material(
                    color: _variant == v
                        ? cs.primary.withValues(alpha: 0.12)
                        : cs.surfaceContainerLowest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                      side: BorderSide(
                        color: _variant == v ? cs.primary : cs.outlineVariant,
                        width: _variant == v ? 1.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () {
                        HapticService.selection();
                        setState(() => _variant = v);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Center(
                          child: Text(
                            v.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  _variant == v ? cs.primary : cs.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (v != WaterSortVariant.values.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(4),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: '总通关',
                      value: '$totalWins',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(child: _Metric(label: '最长连胜', value: '$bestStreak')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              children: [
                for (var i = 0; i < presets.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: cs.outlineVariant),
                  InkWell(
                    onTap: () => _openPlay(presets[i]),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Text(
                                  presets[i].label,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  presets[i].sizeText,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (StorageService.instance
                                  .getRecord(presets[i].recordKey)
                                  .bestSeconds !=
                              null) ...[
                            Text(
                              formatDuration(
                                StorageService.instance
                                    .getRecord(presets[i].recordKey)
                                    .bestSeconds!,
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: cs.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Icon(Icons.arrow_forward_rounded,
                              size: 16, color: cs.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              '局内偏好',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(4),
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: WaterSortPrefs.instance.showColorSymbolsNotifier,
              builder: (_, showSymbols, _) => InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  HapticService.selection();
                  WaterSortPrefs.instance.setShowColorSymbols(!showSymbols);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '几何辨色徽记',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '在各色液体中叠加极简几何符号，提升 8–10 色辨识度',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Switch.adaptive(
                        value: showSymbols,
                        onChanged: (v) {
                          HapticService.selection();
                          WaterSortPrefs.instance.setShowColorSymbols(v);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
      child: Column(
        children: [
          Text(label,
              style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: accent ? cs.primary : cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
