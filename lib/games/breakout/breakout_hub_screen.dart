import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'package:flutter/services.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'breakout_engine.dart';
import 'breakout_guide.dart';
import 'breakout_screen.dart';

class BreakoutHubScreen extends StatefulWidget {
  const BreakoutHubScreen({super.key});

  @override
  State<BreakoutHubScreen> createState() => _BreakoutHubScreenState();
}

class _BreakoutHubScreenState extends State<BreakoutHubScreen> {
  BreakoutVariant _variant = BreakoutVariant.macro;

  Future<void> _openPlay(BreakoutConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BreakoutScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = BreakoutConfig.presetsFor(_variant);

    var highScore = 0;
    var bestStage = 0;
    var bestCombo = 0;
    var totalBricks = 0;
    for (final p in presets) {
      final r = StorageService.instance.getArcadeRecord(p.recordKey);
      if (r.highScore > highScore) highScore = r.highScore;
      if (r.bestStage > bestStage) bestStage = r.bestStage;
      if (r.bestCombo > bestCombo) bestCombo = r.bestCombo;
      totalBricks += r.totalBricksDestroyed;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('极简打砖块'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: () {
              HapticService.selection();
              showBreakoutGuideSheet(context);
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
              const BreakoutEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '打砖块',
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

          // Variant selector
          Row(
            children: [
              for (final v in BreakoutVariant.values) ...[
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
                        HapticFeedback.selectionClick();
                        setState(() => _variant = v);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 4,
                        ),
                        child: Center(
                          child: Text(
                            v.label,
                            style: TextStyle(
                              fontSize: 12.5,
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
                if (v != BreakoutVariant.values.last) const SizedBox(width: 8),
              ],
            ],
          ),

          const SizedBox(height: 14),

          // Arcade Metrics Panel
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
                    child: _HubMetric(
                      label: '最高分',
                      value: '$highScore',
                      accent: true,
                    ),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(label: '最高波次', value: 'S$bestStage'),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(label: '最大连击', value: '×$bestCombo'),
                  ),
                  VerticalDivider(width: 1, color: cs.outlineVariant),
                  Expanded(
                    child: _HubMetric(label: '击碎砖块', value: '$totalBricks'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          Text(
            '选择模式',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),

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
                  _ModeRow(
                    config: presets[i],
                    record: StorageService.instance
                        .getArcadeRecord(presets[i].recordKey),
                    onTap: () => _openPlay(presets[i]),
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

class _HubMetric extends StatelessWidget {
  const _HubMetric({
    required this.label,
    required this.value,
    this.accent = false,
  });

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
              fontSize: 14.5,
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

class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.config,
    required this.record,
    required this.onTap,
  });

  final BreakoutConfig config;
  final ArcadeRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    config.label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    config.subtitle,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (record.highScore > 0) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${record.highScore}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.primary,
                    ),
                  ),
                  Text(
                    'STAGE ${record.bestStage}',
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(width: 10),
            ],
            Icon(Icons.arrow_forward_rounded,
                size: 16, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
