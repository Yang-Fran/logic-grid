import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/game_icons.dart';
import 'hexlink_engine.dart';
import 'hexlink_guide.dart';
import 'hexlink_screen.dart';

class HexLinkHubScreen extends StatefulWidget {
  const HexLinkHubScreen({super.key});

  @override
  State<HexLinkHubScreen> createState() => _HexLinkHubScreenState();
}

class _HexLinkHubScreenState extends State<HexLinkHubScreen> {
  HexLinkVariant _variant = HexLinkVariant.pairLink;

  Future<void> _openPlay(HexLinkConfig config) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => HexLinkScreen(config: config)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final presets = HexLinkConfig.presetsFor(_variant);
    final isPair = _variant == HexLinkVariant.pairLink;

    var totalWins = 0;
    var highScore = 0;
    for (final p in presets) {
      if (isPair) {
        totalWins += StorageService.instance.getRecord(p.recordKey).wins;
      } else {
        final s = StorageService.instance.getArcadeRecord(p.recordKey).highScore;
        if (s > highScore) highScore = s;
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('六角连消'),
        actions: [
          IconButton(
            tooltip: '玩法与技巧说明',
            onPressed: () {
              HapticService.selection();
              showHexLinkGuideSheet(context);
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
              const HexLinkEmblem(size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '六角连消',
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
              for (final v in HexLinkVariant.values) ...[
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
                if (v != HexLinkVariant.values.last) const SizedBox(width: 8),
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
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Center(
                child: Text(
                  isPair ? '总通关 $totalWins 局' : '历史最高 $highScore 分',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: cs.primary,
                  ),
                ),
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
