# 《白屋 · 逃离圣心医院》最新 Godot 4 引擎发布版入口

> **当前最新发布版本**：`v1.0.0`（Godot 4.7 实体卡牌牌桌正式版）

## 一键试玩与下载直达

1. **浏览器在线即点即玩（Godot 4 WebAssembly 正式版，免安装直开）**  
   👉 **[点击进入在线实体牌桌试玩：https://lilywittt.github.io/the-White-Room/](https://lilywittt.github.io/the-White-Room/)**

2. **Windows 64 位独立客户端下载（单文件免安装 `.exe`，满帧原生运行）**  
   👉 **[点击直接下载最新客户端压缩包 WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip)**  
   👉 **[查看 GitHub Releases 发布页与版本更新记录](https://github.com/Lilywittt/the-White-Room/releases/latest)**

3. **Godot 4 引擎工程源码目录**  
   👉 **[前往 `../godot/` 查看引擎工程源码与着色器实现](../godot)**

---

## 本版核心升级亮点

- **实体卡牌与弹簧扇形手牌**：1 至 14 张手牌自适应圆弧排布，搭载 60 帧二阶弹簧阻尼物理、悬停抬升放大、相邻卡牌自动避让推开、卡面纸纹斜向反光着色器与横向拖拽惯性倾斜。
- **发光贝塞尔指向箭头与筹码直拖**：打出目标卡牌或从左侧监护仪直接拖出线索、机会、信任度、隐患筹码时，生成双层发光贝塞尔瞄准曲线并自动磁吸锁定医院地图房间与外围面板。
- **冰瓷圣心医院三环平面图与昼夜灯光切换**：遵循临床深石板与冷瓷白视觉规范绘制 16 处医院房间、7 块外围话事人与特殊地点亚克力卡槽，每晚 22:00 熄灯结算时整张牌桌平滑切换至午夜病房冷蓝灯光并播放弧线筹码飞入动画。
- **全量 148 张卡牌与单机智能对手**：完整覆盖 60 张通用基础牌包与 88 张原著章节记忆牌包、8 名角色、14 张天赋，支持单人模式、单人对抗 AI 与双人对战，并内置 44.1kHz 实时程序化合成音效与全卡池临床图鉴。

![圣心医院日间完整牌桌实机画面](../godot/screenshots/03_tabletop_day.png)
