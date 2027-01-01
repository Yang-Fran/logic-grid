import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'snake_engine.dart';
import 'snake_guide.dart';
import 'snake_screen.dart';

class SnakeHubScreen extends StatefulWidget {
  const SnakeHubScreen({super.key});

  @override
  State<SnakeHubScreen> createState() => _SnakeHubScreenState();
}

class _SnakeHubScreenState extends State<SnakeHubScreen> {
  SnakeVariant _variant = SnakeVariant.walled;

  Future<void> _openPlay(SnakeConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SnakeScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = SnakeConfig.presetsFor(_variant);

    var highScore = 0;
    var bestLen = 0;
    var totalApples = 0;
    for (final p in presets) {
      final r = StorageService.instance.getArcadeRecord(p.recordKey);
      if (r.highScore > highScore) highScore = r.highScore;
      if (r.bestStage > bestLen) bestLen = r.bestStage;
      totalApples += r.totalBricksDestroyed;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('贪吃蛇'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: () {
              HapticService.selection();
              showSnakeGuideSheet(context);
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
          Row(
            children: [
              const SnakeEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '贪吃蛇',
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
              for (final v in SnakeVariant.values) ...[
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
                if (v != SnakeVariant.values.last) const SizedBox(width: 8),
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
                      label: '最高分',
                      value: '$highScore',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(child: _Metric(label: '最长蛇身', value: '$bestLen')),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(child: _Metric(label: '累计得分果', value: '$totalApples')),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  presets[i].label,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  presets[i].subtitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (StorageService.instance
                                  .getArcadeRecord(presets[i].recordKey)
                                  .highScore >
                              0) ...[
                            Text(
                              '${StorageService.instance.getArcadeRecord(presets[i].recordKey).highScore}',
                              style: TextStyle(
                                fontSize: 13.5,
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
