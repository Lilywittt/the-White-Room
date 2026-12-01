# 《白屋 · 逃离圣心医院》Godot 4 正式版工程 `v2.1.0`

本目录为《白屋 · 逃离圣心医院》策略卡牌模式的 **Godot 4.7 引擎正式工程**，完整承载 148 张模块化记忆卡牌、8 名病患角色专属涂装与立绘、14 项伴生特质、单人模式与智能 AI 对手及双人同屏对战。

## 点击即玩入口

- **Windows 64 位单文件免解压客户端**：[WhiteRoom.exe](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom.exe) · 备用压缩包：[WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip)
- **浏览器在线即点即玩版**：[https://lilywittt.github.io/the-White-Room/](https://lilywittt.github.io/the-White-Room/)

## 工程目录结构

- `data/game_data.json`：全量 148 张卡牌、8 名角色、14 项伴生特质、16 处三环医院房间、7 块院内人物与地点轨道、8 项里程碑与 8 项终局奖项数据。
- `assets/art/`、`assets/icons/` 与 `assets/fonts/`：主视觉插画、破晓与封锁终局主视觉原画、8 幅角色立绘、记忆场景插画、4 倍超采样纯矢量图标库与内嵌高清中文字体。
- `shaders/`：
  - `tabletop_bg.gdshader`：圣心医院浅冷测绘网格台面、角色专属氛围光晕与 22:00 熄灯入夜光影过渡着色器。
  - `card_foil.gdshader`：无雾感锐利卡纸纹理与鼠标驱动斜向折射着色器。
- `scripts/core/`：`game_db.gd` 角色涂装色板与矢量徽章绘制库、`game_engine.gd` 纯 GDScript 规则引擎、`ai_bot.gd` 单机对手决策器。
- `scripts/ui/`：`PhysicalCard` 三色高区分度双层公式卡牌、`BlueTableauDock` 钢蓝常驻器物分页台与全览抽屉、`HandFan` 支持二十张以上手牌扇面避让与批量平复勾选、`HospitalMapBoard` 三态三环医院平面图、`PlayerMonitorHud` 双层三宫格金库与现场筹码舱、`EndgameView` 破晓终局原画舞台与三页式本局深度回顾。
- `scripts/fx/`：`ProceduralAudio` 实时合成音效与 `VfxDirector` 苏醒睁眼、气密门滑开、熄灯入夜与终局帷幕转场导演。
- `tests/`：无头规则引擎 120 项断言自测 `engine_headless_test.gd` 与 6 大视觉交互组件自测 `ui_components_test.gd`。
- `tools/publish_release.ps1`：自动化构建与发布脚本，一键导出单文件 `WhiteRoom.exe` 与在线版并同步至 GitHub Releases 与 GitHub Pages。

## `v2.1.0` 实机画面预览

| 圣心医院走廊主视觉 | 初始记忆留存与实时条件核验 |
| :---: | :---: |
| ![主界面](./screenshots/01_deck_box.png) | ![初始记忆留存](./screenshots/04_setup_starting_hand.png) |
| **圣心医院白昼完整牌桌** | **破晓终局与十日成长回顾** |
| ![白昼桌面](./screenshots/05_tabletop_day.png) | ![终局回顾](./screenshots/10_endgame_escape_overview.png) |
