# 《白屋 · 逃离圣心医院》Godot 4 正式版工程 `v2.4.7`

本目录为《白屋 · 逃离圣心医院》策略卡牌桌面游戏的 **Godot 4.7 引擎正式工程**，完整承载 235 张模块化记忆卡牌、三天十二步渐进式新手序章与正式局首次情境轻提示、8 名病患角色专属涂装与立绘、14 项伴生特质、8 处院外探明坐标、单人模式、`常规 / 高难 / 大师` 三档智能人机对手及双人联机对战。

## 点击即玩入口

- **Windows 64 位单文件免解压客户端**：[WhiteRoom.exe](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom.exe) · 备用压缩包：[WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip)
- **本地体验入口**：仓库根目录与 `demo/` 目录下双击 `白屋 · 体验入口.exe`
- **浏览器在线即点即玩版**：[https://lilywittt.github.io/the-White-Room/](https://lilywittt.github.io/the-White-Room/)
- **完整版本更新日志**：[`../CHANGELOG.md`](../CHANGELOG.md)

## 工程目录结构

- `data/game_data.json`：全量 235 张记忆卡牌、8 名角色、14 项伴生特质、16 处三环医院房间、8 处院外探明坐标、7 处院内人物与地点轨道、8 项里程碑与 8 项终局奖项数据。
- `assets/art/`、`assets/icons/` 与 `assets/fonts/`：主视觉插画、终局主视觉原画、8 幅角色立绘、记忆场景插画、4 倍超采样纯矢量图标库与内嵌高清中文字体。
- `shaders/`：
  - `tabletop_bg.gdshader`：圣心医院浅冷测绘网格台面、角色专属氛围光晕与 22:00 熄灯入夜光影过渡着色器。
  - `card_foil.gdshader`：锐利骨瓷卡纸纹理与鼠标驱动斜向折射着色器。
  - `tutorial_spotlight.gdshader`：抗锯齿圆角 SDF 光学聚光灯镂空遮罩着色器。
- `scripts/core/`：`game_db.gd` 角色涂装色板与矢量徽章绘制库、`game_engine.gd` 纯 GDScript 规则引擎、`ai_bot.gd`、`ai_hard_planner.gd` 与 `ai_master_planner.gd` 常规、高难及大师三档精算推演人机、`net_match_manager.gd` 双人联机同步模块、`save_manager.gd` 病历码与存档管理。
- `scripts/ui/`：`PhysicalCard` 三色骨瓷卡牌与五态蓝牌操控舱、`HandFan` 平铺网格与无框扇面双形态手牌及原位弃牌交互、`HospitalMapBoard` 三态三环医院平面图、`PlayerMonitorHud` 多位数自适应监控台与 12 枚标志矩阵、`TutorialOverlay` 三天十二步渐进式新手序章与情境提示、`EndgameView` 三页式终局结算与构筑复盘台。
- `scripts/fx/`：`ProceduralAudio` 实时程序化合成音效、`VfxDirector` 与 `VfxCanvasPainters` 苏醒睁眼、磨砂遮罩扫描滑盖、滚轮抵扣、三色落位、蓝牌连锁光束、入夜属性搏动与气密门开启导演。
- `tests/`：无头规则引擎断言自测、视觉交互组件自测与蒙特卡洛对局基准测试。
- `tools/publish_release.ps1`：自动化构建与发布脚本，一键导出单文件客户端与在线版并同步至本地体验入口、GitHub Releases 与 GitHub Pages。

## `v2.4.7` 实机画面预览

| 圣心医院走廊主视觉（体验入口） | 初始记忆留存与实时条件核验 |
| :---: | :---: |
| ![主界面](./screenshots/01_deck_box.png) | ![初始记忆留存](./screenshots/04_setup_starting_hand.png) |
| **三段式白瓷长桌面首屏全景** | **终局结算总览与策略复盘** |
| ![白昼桌面](./screenshots/05_tabletop_day.png) | ![终局回顾](./screenshots/10_endgame_escape_overview.png) |
