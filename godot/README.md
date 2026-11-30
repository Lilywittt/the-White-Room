# 《白屋 · 逃离圣心医院》Godot 4 实体卡牌牌桌工程

本目录为《白屋》策略卡牌模式的 **Godot 4.7 引擎正式工程**，完整承载 148 张模块化卡牌、8 名实验体角色、14 张起始天赋、单人模式与单机智能 AI 对手及双人对战。

## 在线试玩与客户端下载

- **浏览器在线版（Godot 4 WebAssembly）**：[https://lilywittt.github.io/the-White-Room/](https://lilywittt.github.io/the-White-Room/)
- **Windows 64 位单文件独立客户端**：[WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip)

## 工程目录结构

- `data/game_data.json`：全量 148 张卡牌、8 名角色、14 张天赋、16 处三环医院房间、7 块外围面板、8 项里程碑与 8 项终局奖项数据。
- `assets/icons/` 与 `assets/fonts/`：38 枚纯矢量零文字临床图标与精简内嵌中文字体库，确保桌面端与网页端文字显示一致。
- `shaders/`：
  - `tabletop_bg.gdshader`：圣心医院建筑测绘网格、顶置冷白灯管与 22:00 熄灯入夜冷蓝光影过渡着色器。
  - `card_foil.gdshader`：冷瓷棉浆卡纸纹理与鼠标驱动斜向扫光折射着色器。
- `scripts/core/`：
  - `game_db.gd`：全局临床色板、图标缓存与静态数据加载单例。
  - `game_engine.gd`：纯 GDScript 状态机引擎，支持混合抵扣计算、子步骤等待队列、确定性安全撤回与视觉事件派发。
  - `ai_bot.gd`：覆盖开局轮抽、选配、晨间留牌与日间行动评估的智能对手决策器。
- `scripts/ui/`：
  - `cards/`：`PhysicalCard` 实体卡牌渲染、`HandFan` 二阶弹簧扇形手牌容器与 `BezierArrow` 双层发光磁吸瞄准曲线。
  - `board/`：`HospitalMapBoard` 冰瓷三环医院蓝图、`AutonomyMatSlot` 话事人与特殊地点卡槽、`TopTracksBar` 顶栏三轨、`RightTacticalRail` 标准行动与牌叠区、`BlueTableauDock` 常驻蓝牌区及非遮挡原位交互托盘。
  - `hud/` 与 `screens/`：`PlayerMonitorHud` 临床个人监护仪（支持资源筹码直拖上桌）、档案牌盒主界面、开局轮抽选配台、终局结算与全卡池图鉴。
- `scripts/fx/`：`ProceduralAudio` 10 声道 44.1kHz 实时波形合成音效系统与 `VfxDirector` 弧线筹码飞行及昼夜转场导演。
- `tests/`：无头规则引擎测试套件（`engine_headless_test.gd`）与视觉组件压力测试套件（`ui_components_test.gd`）。
- `publish_release.ps1`：一键重打 Windows 与 Web 双端正式发布包并自动同步 GitHub Releases、GitHub Pages 与 `../demo/` 显眼入口的发布脚本。

## 实机画面预览

| 模块化 148 卡档案牌盒 | 开局选配与左侧监护仪实时联动 |
| :---: | :---: |
| ![档案牌盒](./screenshots/01_deck_box.png) | ![开局选配](./screenshots/02_setup_loadout.png) |
| **圣心医院日间实体牌桌** | **里程碑与终局奖项面板** |
| ![日间牌桌](./screenshots/03_tabletop_day.png) | ![里程碑面板](./screenshots/08_milestones_drawer.png) |
