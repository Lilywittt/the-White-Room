# 《白屋 · 逃离圣心医院》可玩版本入口与原型说明

## 最新更新发布版入口（Godot 4 实体卡牌牌桌版 · `v1.0.0`）

> **重要提示**：《白屋》卡牌玩法的最新主力版本已全面升级为 **Godot 4 引擎实体卡牌牌桌版**（工程位于 [`../godot/`](../godot)）。无论在线试玩还是本地运行，请优先使用下方最新发布版入口。

| 体验方式 | 适用环境 | 直达入口 |
| :--- | :--- | :--- |
| **浏览器在线即点即玩版** | 电脑浏览器免下载直开（Godot 4 WebAssembly） | **[立即在线启动《白屋》Godot 4 发布版](https://lilywittt.github.io/the-White-Room/)** |
| **Windows 独立客户端包** | Windows 10 / 11 60 帧原生单文件 `.exe`（约 41 MB） | **[一键下载最新客户端 WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip)** |
| **版本发布页与更新记录** | 查看历史归档与每次更新日志 | **[前往 GitHub Releases 最新发布页](https://github.com/Lilywittt/the-White-Room/releases/latest)** |
| **Godot 4 完整工程源码** | 查阅 GDScript 状态机、AI、着色器与自动化测试 | **[打开 `../godot/` 引擎工程目录](../godot)** |

### 最新 Godot 4 引擎发布版实机画面

| 圣心医院日间完整牌桌 | 手牌弹簧抬起与混合支付条 |
| :---: | :---: |
| ![日间完整牌桌](../godot/screenshots/03_tabletop_day.png) | ![手牌抬起与混合支付](../godot/screenshots/04_card_hover_and_payment.png) |
| **发光贝塞尔曲线磁吸瞄准房间** | **22:00 病房熄灯入夜光影与筹码飞入** |
| ![贝塞尔瞄准地图房间](../godot/screenshots/05_bezier_targeting_map.png) | ![夜间熄灯与筹码飞入](../godot/screenshots/06_night_lights_out_vfx.png) |

---

## 当前目录（`demo/`）早期 Web 规则验证原型说明

当前 `demo/` 子目录保留的是早期基于 TypeScript + React + Vite + Vitest 搭建的网页规则验证原型，主要用于前期验证 148 张卡牌数据配置、混合支付规则与单元测试对照，已完成历史使命并由上方 [`../godot/`](../godot) 引擎正式版接替。

### 早期网页原型目录结构

- `src/data/balanceConfig.ts`：解耦的全局数值配置表，包含同心三环房间连接与节点奖励、三条全局进度条刻度、基础定价与抵扣汇率、标准行动标价、外围 7 块面板常驻席位上限与轨道数据、8 项里程碑与 8 项奖项定义、单人天数上限与评级线。
- `src/data/cards.ts` 与 `src/data/cardDescriptions.ts`：包含 8 名可选实验体角色、14 张天赋与 148 张完整卡牌数据及原著台词。
- `lab/export-godot-assets.tsx`：向 [`../godot/`](../godot) 导出统一静态卡牌 JSON 数据库与 38 枚零文字纯矢量临床图标的资产同步工具。
- `src/engine/` 与 `src/engine/__tests__/gameEngine.test.ts`：早期 TypeScript 纯函数状态机与自动化单元测试套件。

### 本地运行早期网页原型（仅供代码对照）

如需在本地查看早期网页版，可进入 `demo` 目录运行：

```bash
cd demo
npm.cmd install
npm.cmd run dev
```
