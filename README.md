# 谜题集 · Logic Grid

> 一套瑞士网格极简美学、离线零广告、专为手机高刷触控打磨的个人逻辑谜题与街机小游戏合集（Flutter / Android）。

## 设计理念

- **极简瑞士网格风**：4px 硬朗圆角、1px 高对比细线、等宽表格数字、浅色纸面 / 深色仪器双基底 + 4 套主题主色（墨蓝 / 松绿 / 琥珀 / 绯红）。
- **零延迟触控哲学**：底层原始指针 `Listener` 驱动画布，双指捏合缩放时自动回滚单指误触；为每类游戏定制专属手感（模式反转、首格锁态连涂、长按反切、轴向锁定、全域滑控与削球伪物理）。
- **纯逻辑与后台求解**：核心出题与唯一解校验全部运行在后台 `Isolate`，主线程恒定高刷不掉帧。
- **离线灵感点 (`◆`)**：通关小额获取 `+1 ~ +4 ◆`，用于分层逻辑提示或关键失误撤回；常规撤销永远免费。
- **三级清晰架构**：分类大厅 → 游戏专属中枢（变体切换 / 规格选择 / 专属战绩指标 / `?` 图文玩法与算法原理）→ 极简沉浸游玩页。

---

## 当前已上线（18 款）

| # | 游戏 | 分类 | 状态 | 变体与核心特性 |
| :-: | :--- | :--- | :-: | :--- |
| 01 | **无猜扫雷** | 逻辑推理 | ✅ 已精修 | 经典 / 烧脑 / 地狱残局、4 层证明求解器、分层逻辑提示、踩雷 1◆ 撤回、图文指南（[详见文档](docs/minesweeper.md)） |
| 02 | **数织 (Nonogram)** | 逻辑推理 | ✅ 已精修 | 经典 / 残局（5×5–12×8）、O(L·K) DP + 人类体感筛选、320ms 防抖自动补×、实时冲突标红、悬浮提示与图文指南（[详见文档](docs/nonogram.md)） |
| 03 | **数回 (Slitherlink)** | 逻辑推理 | 🚧 待打磨 | 唯一闭合回路、5×5–10×10 & 自定义、沿边磁吸划动、长按反切、分叉实时提醒 |
| 04 | **旋转接线 (Net)** | 逻辑推理 | 🚧 待打磨 | 经典边界、环面穿边、点按旋转、长按锁定方块、实时通电与环路检测 |
| 05 | **解线结 (Untangle)** | 消除益智 | 🚧 待打磨 | 平面图保证可解、7–30 节点 & 自定义、实时线段交叉变色 |
| 06 | **同色消除 (SameGame)** | 消除益智 | 🚧 待打磨 | 经典清盘、无尽补块（含主动结算）、3/4/5 色、点击预览得分、几何辨色纹样 |
| 07 | **连连看 (Tile Link)** | 消除益智 | 🚧 待打磨 | 禅意模式、限时挑战（连消补时）、12 种高对比几何符号、≤2 折弯路径闪现、自动重排 |
| 08 | **分色试管 (Water Sort)** | 消除益智 | 🚧 待打磨 | 经典模式、盲盒模式（下层隐藏揭晓）、4–10 色、无限撤销 |
| 09 | **六角连消 (Hex Link)** | 消除益智 | 🚧 待打磨 | 蜂窝连连看（轴向坐标 6 向 ≤2 折弯）、蜂窝群消（6 邻域连消） |
| 10 | **打砖块 (Breakout)** | 街机反应 | 🚧 待打磨 | 大砖闯关、24×18 微粒矩阵、无尽波次、道具图标/字母切换、全域滑控与削球伪物理 |
| 11 | **贪吃蛇 (Snake)** | 街机反应 | 🚧 待打磨 | 经典边界、穿墙循环、3 档速度、全域轻扫 + 双槽转向缓冲 |
| 12 | **数独 (Sudoku)** | 逻辑推理 | 🆕 基础版 | 入门/标准/困难 9×9 唯一解、2×5 大键、笔记候选数联动高亮与自动清理 |
| 13 | **黑白平衡 (Binairo)** | 逻辑推理 | 🆕 基础版 | 6×6–10×10 纯逻辑无猜、行列双色各半与禁三连实时检错 |
| 14 | **同色连线 (Numberlink)** | 逻辑推理 | 🆕 基础版 | 5×5–8×8 哈密顿路径密铺生成、顺滑一笔画连线与自动截断 |
| 15 | **拼块密铺 (Polyomino)** | 消除益智 | 🆕 基础版 | 4×4–6×5 & 今日留空、拖拽防遮挡落点预览、单击旋转 90° / 双击镜像 |
| 16 | **数字华容道 (Fifteen)** | 消除益智 | 🆕 基础版 | 3×3–5×5 偶排列可解、整排连推、四向轻扫与丝滑位移动效 |
| 17 | **环面滑块 (Loopover)** | 消除益智 | 🆕 基础版 | 3×3–5×5 无空格像素级跟手循环平移 + 对边环绕幽灵块 |
| 18 | **舒尔特方格 (Schulte)** | 街机反应 | 🆕 基础版 | 3×3–6×6 专注力速点、0.01s 精确计时与失误反馈 |

完整预期游戏总集与开发路线见：[docs/GAME_CATALOG.md](docs/GAME_CATALOG.md)，轻量 UI 与交互规范见：[docs/UI_SPEC.md](docs/UI_SPEC.md)，难度评价与标定方法论见：[docs/DIFFICULTY.md](docs/DIFFICULTY.md)。

---

## 技术栈与目录结构

```text
lib/
├── main.dart                  # 应用入口与主题绑定
├── theme/app_theme.dart       # 瑞士网格深浅主题与 4 套主色
├── services/
│   ├── storage_service.dart   # 主题、偏好、残局存档、PB 与街机战绩持久化
│   ├── currency_service.dart  # 离线灵感点 (◆) 余额与收支服务
│   ├── rating_service.dart    # 单游戏 Elo 排位分与成就（影子模式下不落盘）
│   ├── puzzle_rating.dart     # 跨游戏统一难度协议与分位数标定曲线
│   ├── checkpoint_bookmarks.dart  # DFS 试探书签叠加层（不改动引擎 undo/redo）
│   ├── calibration_service.dart   # 难度标定体感采集（开发期，不对玩家开放）
│   └── haptic_service.dart    # 全局触感震动封装
├── widgets/
│   ├── zoomable_board.dart    # 双指缩放平移 + 原始单指指针路由画布
│   ├── game_modals.dart       # 统一 '?' 玩法/算法说明页 & 结算弹窗
│   ├── game_hub_scaffold.dart # 统一中枢页骨架（战绩面板 / 规格列表 / 帮助入口）
│   ├── rating_widgets.dart    # 排位分展示组件
│   ├── timeline_dock.dart     # 深度推演类游戏的时间轴 Dock
│   └── game_icons.dart        # 定制瑞士矢量 Logo 与游戏徽章
├── home/home_screen.dart      # Level 1 分类大厅与置顶收藏
├── settings/settings_screen.dart
└── games/                     # 独立模块化游戏（共 18 款）
    ├── minesweeper/  nonogram/  slitherlink/  net/
    ├── sudoku/       binairo/   numberlink/   polyomino/
    ├── untangle/     samegame/  tilelink/     watersort/
    ├── hexlink/      fifteen/   loopover/     schulte/
    └── breakout/     snake/

scripts/
├── deploy_phone.ps1           # 一键构建 arm64 Release 并推送手机
├── sync_github.ps1            # analyze + test 后提交并推送
├── calibrate_rating.dart      # 分位数标定：原始分 → 统一 Elo 量纲
├── fit_difficulty_weights.dart # 体感标注 → 难度权重拟合（含验证集）
├── probe_chain_trace.dart     # 链式求解器验证与链结构扫描
├── probe_effort_volume.dart   # 推理长度 / 操作量探针
├── probe_lookahead_cost.dart  # L3 反证人力可行性探针
├── probe_density_threshold.dart # 黑块密度阈值 vs 行长
└── probe_line_gain.dart       # 单行信息收益独立枚举验证
```

## 本地运行与构建

```bash
flutter pub get
flutter analyze
flutter test
# 精简 ARM64 Release 安装包（约 18 MB）
flutter build apk --release --target-platform android-arm64
# 或一键构建并推送手机（需先连接设备）
powershell -File scripts/deploy_phone.ps1
```
