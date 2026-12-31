import 'package:flutter/material.dart';
import '../games/binairo/binairo_engine.dart';
import '../games/binairo/binairo_hub_screen.dart';
import '../games/breakout/breakout_engine.dart';
import '../games/breakout/breakout_hub_screen.dart';
import '../games/fifteen/fifteen_engine.dart';
import '../games/fifteen/fifteen_hub_screen.dart';
import '../games/hexlink/hexlink_engine.dart';
import '../games/hexlink/hexlink_hub_screen.dart';
import '../games/loopover/loopover_engine.dart';
import '../games/loopover/loopover_hub_screen.dart';
import '../games/minesweeper/minesweeper_engine.dart';
import '../games/minesweeper/minesweeper_hub_screen.dart';
import '../games/minesweeper/minesweeper_screen.dart';
import '../games/net/net_engine.dart';
import '../games/net/net_hub_screen.dart';
import '../games/nonogram/nonogram_engine.dart';
import '../games/nonogram/nonogram_hub_screen.dart';
import '../games/nonogram/nonogram_screen.dart';
import '../games/numberlink/numberlink_engine.dart';
import '../games/numberlink/numberlink_hub_screen.dart';
import '../games/polyomino/polyomino_engine.dart';
import '../games/polyomino/polyomino_hub_screen.dart';
import '../games/samegame/samegame_engine.dart';
import '../games/samegame/samegame_hub_screen.dart';
import '../games/schulte/schulte_engine.dart';
import '../games/schulte/schulte_hub_screen.dart';
import '../games/slitherlink/slitherlink_engine.dart';
import '../games/slitherlink/slitherlink_hub_screen.dart';
import '../games/slitherlink/slitherlink_screen.dart';
import '../games/snake/snake_engine.dart';
import '../games/snake/snake_hub_screen.dart';
import '../games/sudoku/sudoku_engine.dart';
import '../games/sudoku/sudoku_hub_screen.dart';
import '../games/tilelink/tilelink_engine.dart';
import '../games/tilelink/tilelink_hub_screen.dart';
import '../games/untangle/untangle_engine.dart';
import '../games/untangle/untangle_hub_screen.dart';
import '../games/untangle/untangle_screen.dart';
import '../games/watersort/watersort_engine.dart';
import '../games/watersort/watersort_hub_screen.dart';
import '../services/currency_service.dart';
import '../services/haptic_service.dart';
import '../services/storage_service.dart';
import '../settings/settings_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/game_icons.dart';

enum _HomeCategory {
  all('全部'),
  logic('逻辑推理'),
  casual('消除益智'),
  arcade('街机反应');

  const _HomeCategory(this.label);

  final String label;
}

class _GameCatalogEntry {
  const _GameCatalogEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.tagline,
    required this.statLabel,
    required this.emblem,
    required this.hasSave,
    required this.onOpenHub,
    this.onResume,
  });

  final String id;
  final _HomeCategory category;
  final String title;
  final String tagline;
  final String statLabel;
  final Widget emblem;
  final bool hasSave;
  final VoidCallback onOpenHub;
  final VoidCallback? onResume;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.themeController});

  final ThemeController themeController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _HomeCategory _category = _HomeCategory.all;

  Future<void> _pushAndRefresh(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    if (mounted) setState(() {});
  }

  int _totalWinsForKeys(List<String> keys) {
    var total = 0;
    for (final k in keys) {
      total += StorageService.instance.getRecord(k).wins;
    }
    return total;
  }

  int _bestArcadeScore(List<String> keys) {
    var best = 0;
    for (final k in keys) {
      final s = StorageService.instance.getArcadeRecord(k).highScore;
      if (s > best) best = s;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final favorites = StorageService.instance.loadFavorites();

    final mineWins = _totalWinsForKeys(
      [for (final p in MinesweeperConfig.allPresets) p.recordKey],
    );
    final nonoWins = _totalWinsForKeys(
      [for (final p in NonogramConfig.presets) p.recordKey],
    );
    final slitherWins = _totalWinsForKeys(
      [for (final p in SlitherlinkConfig.presets) p.recordKey],
    );
    final untangleWins = _totalWinsForKeys(
      [for (final p in UntangleConfig.presets) p.recordKey],
    );
    final tileLinkWins = _totalWinsForKeys([
      for (final v in TileLinkVariant.values)
        for (final p in TileLinkConfig.presetsFor(v)) p.recordKey,
    ]);
    final netWins = _totalWinsForKeys([
      for (final v in NetVariant.values)
        for (final p in NetConfig.presetsFor(v)) p.recordKey,
    ]);
    final waterSortWins = _totalWinsForKeys([
      for (final v in WaterSortVariant.values)
        for (final p in WaterSortConfig.presetsFor(v)) p.recordKey,
    ]);
    final hexLinkWins = _totalWinsForKeys([
      for (final p in HexLinkConfig.presetsFor(HexLinkVariant.pairLink))
        p.recordKey,
    ]);
    final sameGameHigh = _bestArcadeScore([
      for (final v in SameGameVariant.values)
        for (final p in SameGameConfig.presetsFor(v)) p.recordKey,
    ]);
    final breakoutHigh = _bestArcadeScore([
      for (final v in BreakoutVariant.values)
        for (final p in BreakoutConfig.presetsFor(v)) p.recordKey,
    ]);
    final snakeHigh = _bestArcadeScore([
      for (final v in SnakeVariant.values)
        for (final p in SnakeConfig.presetsFor(v)) p.recordKey,
    ]);
    final schulteWins = _totalWinsForKeys(
      [for (final p in SchulteConfig.presets) p.recordKey],
    );
    final numberlinkWins = _totalWinsForKeys(
      [for (final p in NumberlinkConfig.presets) p.recordKey],
    );
    final polyominoWins = _totalWinsForKeys(
      [for (final p in PolyominoConfig.presets) p.recordKey],
    );
    final binairoWins = _totalWinsForKeys(
      [for (final p in BinairoConfig.presets) p.recordKey],
    );
    final sudokuWins = _totalWinsForKeys(
      [for (final p in SudokuConfig.presets) p.recordKey],
    );
    final fifteenWins = _totalWinsForKeys(
      [for (final p in FifteenConfig.presets) p.recordKey],
    );
    final loopoverWins = _totalWinsForKeys(
      [for (final p in LoopoverConfig.presets) p.recordKey],
    );

    final catalog = <_GameCatalogEntry>[
      _GameCatalogEntry(
        id: 'minesweeper',
        category: _HomeCategory.logic,
        title: '无猜扫雷',
        tagline: '纯逻辑排雷，翻开所有安全格',
        statLabel: mineWins > 0 ? '通关 $mineWins' : '',
        emblem: const MinesweeperEmblem(size: 44),
        hasSave: StorageService.instance.hasSave('minesweeper'),
        onOpenHub: () => _pushAndRefresh(const MinesweeperHubScreen()),
        onResume: () => _pushAndRefresh(
          const MinesweeperScreen(resumeSaved: true),
        ),
      ),
      _GameCatalogEntry(
        id: 'nonogram',
        category: _HomeCategory.logic,
        title: '数织',
        tagline: '按行列数字提示，还原隐藏图案',
        statLabel: nonoWins > 0 ? '通关 $nonoWins' : '',
        emblem: const NonogramEmblem(size: 44),
        hasSave: StorageService.instance.hasSave('nonogram'),
        onOpenHub: () => _pushAndRefresh(const NonogramHubScreen()),
        onResume: () => _pushAndRefresh(
          const NonogramScreen(resumeSaved: true),
        ),
      ),
      _GameCatalogEntry(
        id: 'slitherlink',
        category: _HomeCategory.logic,
        title: '数回',
        tagline: '沿格线画出唯一闭合回路',
        statLabel: slitherWins > 0 ? '通关 $slitherWins' : '',
        emblem: const SlitherlinkEmblem(size: 44),
        hasSave: StorageService.instance.hasSave('slitherlink'),
        onOpenHub: () => _pushAndRefresh(const SlitherlinkHubScreen()),
        onResume: () => _pushAndRefresh(
          const SlitherlinkScreen(resumeSaved: true),
        ),
      ),
      _GameCatalogEntry(
        id: 'net',
        category: _HomeCategory.logic,
        title: '旋转接线',
        tagline: '旋转管道，连通所有终端电源',
        statLabel: netWins > 0 ? '通关 $netWins' : '',
        emblem: const NetEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const NetHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'watersort',
        category: _HomeCategory.casual,
        title: '分色试管',
        tagline: '倒液分拣，让每支试管纯色',
        statLabel: waterSortWins > 0 ? '通关 $waterSortWins' : '',
        emblem: const WaterSortEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const WaterSortHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'hexlink',
        category: _HomeCategory.casual,
        title: '六角连消',
        tagline: '蜂窝棋盘上配对连线或群消',
        statLabel: hexLinkWins > 0 ? '通关 $hexLinkWins' : '',
        emblem: const HexLinkEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const HexLinkHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'untangle',
        category: _HomeCategory.casual,
        title: '解线结',
        tagline: '拖动节点理顺连线，消除交叉',
        statLabel: untangleWins > 0 ? '通关 $untangleWins' : '',
        emblem: const UntangleEmblem(size: 44),
        hasSave: StorageService.instance.hasSave('untangle'),
        onOpenHub: () => _pushAndRefresh(const UntangleHubScreen()),
        onResume: () => _pushAndRefresh(
          const UntangleScreen(resumeSaved: true),
        ),
      ),
      _GameCatalogEntry(
        id: 'samegame',
        category: _HomeCategory.casual,
        title: '同色消除',
        tagline: '消除相连同色块，连得越多分越高',
        statLabel: sameGameHigh > 0 ? '最高 $sameGameHigh' : '',
        emblem: const SameGameEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const SameGameHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'tilelink',
        category: _HomeCategory.casual,
        title: '连连看',
        tagline: '相同图案两折内连线消除',
        statLabel: tileLinkWins > 0 ? '通关 $tileLinkWins' : '',
        emblem: const TileLinkEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const TileLinkHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'breakout',
        category: _HomeCategory.arcade,
        title: '打砖块',
        tagline: '控板弹球，击碎全部砖块矩阵',
        statLabel: breakoutHigh > 0 ? '最高 $breakoutHigh' : '',
        emblem: const BreakoutEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const BreakoutHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'snake',
        category: _HomeCategory.arcade,
        title: '贪吃蛇',
        tagline: '滑动转向吃果子，不断变长',
        statLabel: snakeHigh > 0 ? '最高 $snakeHigh' : '',
        emblem: const SnakeEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const SnakeHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'sudoku',
        category: _HomeCategory.logic,
        title: '数独',
        tagline: '行列九宫不重复，唯一解推理',
        statLabel: sudokuWins > 0 ? '通关 $sudokuWins' : '',
        emblem: const SudokuEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const SudokuHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'binairo',
        category: _HomeCategory.logic,
        title: '黑白平衡',
        tagline: '行列双色各半，禁止三连',
        statLabel: binairoWins > 0 ? '通关 $binairoWins' : '',
        emblem: const BinairoEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const BinairoHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'numberlink',
        category: _HomeCategory.logic,
        title: '同色连线',
        tagline: '同色端点相连，不交叉密铺全盘',
        statLabel: numberlinkWins > 0 ? '通关 $numberlinkWins' : '',
        emblem: const NumberlinkEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const NumberlinkHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'polyomino',
        category: _HomeCategory.casual,
        title: '拼块密铺',
        tagline: '旋转翻转多连块，严丝合缝铺满',
        statLabel: polyominoWins > 0 ? '通关 $polyominoWins' : '',
        emblem: const PolyominoEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const PolyominoHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'fifteen',
        category: _HomeCategory.casual,
        title: '数字华容道',
        tagline: '滑动数字块归位，支持整排连推',
        statLabel: fifteenWins > 0 ? '通关 $fifteenWins' : '',
        emblem: const FifteenEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const FifteenHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'loopover',
        category: _HomeCategory.casual,
        title: '环面滑块',
        tagline: '无空格循环推行列，平面魔方',
        statLabel: loopoverWins > 0 ? '通关 $loopoverWins' : '',
        emblem: const LoopoverEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const LoopoverHubScreen()),
      ),
      _GameCatalogEntry(
        id: 'schulte',
        category: _HomeCategory.arcade,
        title: '舒尔特方格',
        tagline: '按序速点数字，刷新专注力纪录',
        statLabel: schulteWins > 0 ? '完成 $schulteWins' : '',
        emblem: const SchulteEmblem(size: 44),
        hasSave: false,
        onOpenHub: () => _pushAndRefresh(const SchulteHubScreen()),
      ),
    ];

    final filtered = catalog.where((g) {
      if (_category == _HomeCategory.all) return true;
      return g.category == _category;
    }).toList()
      ..sort((a, b) {
        final fa = favorites.contains(a.id) ? 0 : 1;
        final fb = favorites.contains(b.id) ? 0 : 1;
        return fa.compareTo(fb);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            AppLogoMark(size: 24),
            SizedBox(width: 10),
            Text('谜题集'),
          ],
        ),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: CurrencyService.instance.balanceNotifier,
            builder: (context, balance, _) => Container(
              margin: const EdgeInsets.symmetric(vertical: 11),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '◆',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$balance',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: '切换深浅模式',
            onPressed: () {
              HapticService.selection();
              widget.themeController.toggleDarkMode();
            },
            icon: Icon(
              widget.themeController.isDark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: '设置',
            onPressed: () {
              HapticService.selection();
              _pushAndRefresh(
                SettingsScreen(themeController: widget.themeController),
              );
            },
            icon: const Icon(Icons.settings_outlined, size: 20),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: cs.outlineVariant),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: cs.surfaceContainerLowest,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final cat in _HomeCategory.values) ...[
                    _CategoryTab(
                      label: cat.label,
                      selected: _category == cat,
                      onTap: () {
                        HapticService.selection();
                        setState(() => _category = cat);
                      },
                    ),
                    if (cat != _HomeCategory.values.last)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: cs.outlineVariant),

          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final g = filtered[i];
                final isFav = favorites.contains(g.id);
                return _GameCard(
                  entry: g,
                  isFavorite: isFav,
                  onToggleFavorite: () async {
                    HapticService.selection();
                    await StorageService.instance.toggleFavorite(g.id);
                    if (mounted) setState(() {});
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? cs.primary : cs.surfaceContainerLow,
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? cs.onPrimary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.entry,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  final _GameCatalogEntry entry;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        border: Border.all(
          color: isFavorite ? cs.primary.withValues(alpha: 0.65) : cs.outlineVariant,
          width: 1.1,
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: entry.onOpenHub,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
              child: Row(
                children: [
                  entry.emblem,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              entry.title,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: cs.onSurface,
                              ),
                            ),
                            if (entry.statLabel.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Text(
                                entry.statLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: cs.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          entry.tagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isFavorite ? '取消置顶' : '置顶',
                    visualDensity: VisualDensity.compact,
                    onPressed: onToggleFavorite,
                    icon: Icon(
                      isFavorite
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      size: 16,
                      color: isFavorite ? cs.primary : cs.outlineVariant,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (entry.hasSave && entry.onResume != null)
            InkWell(
              onTap: entry.onResume,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.09),
                  border: Border(
                    top: BorderSide(color: cs.outlineVariant, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.play_arrow_rounded, size: 15, color: cs.primary),
                    const SizedBox(width: 5),
                    Text(
                      '继续上次未完成的对局',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
