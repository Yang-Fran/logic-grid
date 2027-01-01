import 'package:flutter/material.dart';

import '../../widgets/game_modals.dart';

/// HexLink 的统一 `?` 玩法与算法说明。
///
/// 由 Hub 与游玩页共用，避免两处内容漂移。
Future<void> showHexLinkGuideSheet(BuildContext context) {
  return showGameGuideSheet(
      context,
      code: 'HEX LINK',
      title: '六角连消',
      subtitle: '蜂窝连连看与蜂窝群消说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '蜂窝连连看',
          body: '依次点击两个相同的六角图案；只要它们之间能沿六边形的 6 个方向、在 2 次转弯以内连通即可消除。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '蜂窝群消',
          body: '每个六边形有 6 个相邻方向！点击任意 2 个及以上相连同色六角块预览得分，再次点击即可消除。',
        ),
      ],
      algorithmSubtitle: '轴向坐标系 (q, r) 六向 ≤2 折弯 BFS',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '为什么用轴向坐标做六边形寻路？',
          body: '普通错位行列坐标在奇偶行上的邻居方向不同，难以定义“直线不拐弯”。转换为轴向坐标 (q, r) 后，6 个方向的单位向量恒定不变，外扩一圈虚拟边界即可精确做 ≤2 折弯广度优先搜索。',
        ),
      ],
    );
}
