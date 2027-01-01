import 'package:flutter/material.dart';

import '../../widgets/game_modals.dart';

/// Snake 的统一 `?` 玩法与算法说明。
///
/// 由 Hub 与游玩页共用，避免两处内容漂移。
Future<void> showSnakeGuideSheet(BuildContext context) {
  return showGameGuideSheet(
      context,
      code: 'SNAKE',
      title: '贪吃蛇',
      subtitle: '操作方式与模式说明',
      gameplaySections: const [
        GuideSection(
          indexLabel: '01',
          title: '全域轻扫转向',
          body: '在屏幕任意区域向上/下/左/右轻轻滑动即可控制蛇转向。支持连续快速预输入（如快滑「右→下」），急转弯不吞操作。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '经典边界 vs 穿墙循环',
          body: '经典边界模式撞墙即止；穿墙循环模式穿过边缘会从对面出现，适合练习长蛇盘绕。',
        ),
      ],
      algorithmSubtitle: '双槽输入缓冲队列 + 尾格释放判定',
      algorithmSections: const [
        GuideSection(
          indexLabel: '01',
          title: '为什么急转弯不会误判自撞？',
          body: '采用长度为 2 的方向输入缓冲队列，每次入队都以队列末尾方向做 180° 互斥检查，每步严格消费一个方向，杜绝同一帧内双拐自撞颈部的经典 Bug。',
        ),
        GuideSection(
          indexLabel: '02',
          title: '追尾合法性判定',
          body: '当蛇头即将进入当前蛇尾格且该步未吃到食物时，蛇尾会同步离开，碰撞检测排除末尾一节，允许完美的紧贴追尾盘绕。',
        ),
      ],
    );
}
