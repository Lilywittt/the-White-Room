# 《白屋 · 逃离圣心医院》Godot 4 正式版工程（`v2.0.0`）

本目录为《白屋 · 逃离圣心医院》策略卡牌模式的 **Godot 4.7 引擎正式工程**，完整承载 148 张模块化记忆卡牌、8 名病患角色立绘、14 项伴生特质、单人模式与智能 AI 对手及双人对战。

## 点击即玩入口

- **Windows 64 位单文件免解压客户端（双击即玩）**：[WhiteRoom.exe](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom.exe)（备用压缩包：[WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip)）
- **浏览器在线即点即玩版（Godot 4 WebAssembly）**：[https://lilywittt.github.io/the-White-Room/](https://lilywittt.github.io/the-White-Room/)

## 工程目录结构

- `data/game_data.json`：全量 148 张卡牌、8 名角色、14 项特质、16 处三环医院房间、7 块院内人物与地点轨道、8 项里程碑与 8 项终局奖项数据。
- `assets/art/`、`assets/icons/` 与 `assets/fonts/`：主视觉插画、8 幅角色立绘、5 幅记忆场景插画、38 枚零文字纯矢量图标与内嵌中文字体库。
- `shaders/`：
  - `tabletop_bg.gdshader`：圣心医院浅冷冰瓷坐标台面与 22:00 熄灯入夜冷蓝光影过渡着色器。
  - `card_foil.gdshader`：厚棉浆卡纸纹理与鼠标驱动斜向光泽折射着色器。
- `scripts/core/`：`game_db.gd` 临床色板与静态资源库、`game_engine.gd` 纯 GDScript 状态机引擎、`ai_bot.gd` 单机对手决策器。
- `scripts/ui/`：`PhysicalCard` 双层图标互译实体卡牌、`HandFan` 二阶弹簧扇形手牌、`BezierArrow` 双层发光磁吸瞄准弧线、`HospitalMapBoard` 三环医院平面图、对称圆角医疗面板与全流程沉浸界面。
- `scripts/fx/`：`ProceduralAudio` 实时合成音效与 `VfxDirector` 出牌飞行、筹码弧线与昼夜转场导演。
- `tests/`：无头规则引擎自测（`engine_headless_test.gd`）与视觉交互组件自测（`ui_components_test.gd`）。
- `tools/publish_release.ps1`：内部自动化构建与发布工具，用于导出单文件 `WhiteRoom.exe` 与在线版并同步至 GitHub Releases 与 GitHub Pages。

## 实机画面预览

| 圣心医院走廊主视觉与模式入口 | 病房生存守则 |
| :---: | :---: |
| ![主界面](./screenshots/01_deck_box.png) | ![病房生存守则](./screenshots/02_quick_guide.png) |
| **苏醒前夕：身份与特质准备** | **圣心医院白昼完整桌面** |
| ![苏醒准备](./screenshots/03_setup_roles_talents.png) | ![白昼桌面](./screenshots/05_tabletop_day.png) |
