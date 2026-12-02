# 《白屋》(the White Room) 游戏策划案、Godot 4 正式版与原著《苍白有瑕的囚笼》企划库

本仓库收录 30 万字原创科幻悬疑小说 **《苍白有瑕的囚笼》** 全集，以及基于小说第一卷改编的策略卡牌游戏 **《白屋 · 逃离圣心医院》** 的系统策划总纲、数值与单卡设计、视觉美术规范与 **Godot 4 正式发布版 `v2.1.0`**。

## 最新发布版一键即玩入口（Godot 4 正式版 · `v2.1.0`）

- **⬇️ Windows 64 位单文件免解压客户端**：**[点击直接下载 WhiteRoom.exe](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom.exe)** · 备用压缩包：[WhiteRoom_Godot4_Win64.zip](https://github.com/Lilywittt/the-White-Room/releases/latest/download/WhiteRoom_Godot4_Win64.zip) · [查看 Releases 页](https://github.com/Lilywittt/the-White-Room/releases/latest)
- **🌐 浏览器免下载在线试玩**：**[https://lilywittt.github.io/the-White-Room/](https://lilywittt.github.io/the-White-Room/)**
- **📌 本地与 `demo/` 显眼入口**：**[`demo/`](./demo)** 目录与仓库根目录均已直接放置双击即玩的 `白屋 · 逃离圣心医院.exe`
- **📖 原著全书逐章实时赏析手记（置顶导读 PDF）**：**[`原作逐章概括（Gemini 4 Carbon彩虹屁版）.pdf`](./%E5%8E%9F%E4%BD%9C%E9%80%90%E7%AB%A0%E6%A6%82%E6%8B%AC%EF%BC%88Gemini%204%20Carbon%E5%BD%A9%E8%99%B9%E5%B1%81%E7%89%88%EF%BC%89.pdf)**（涵盖第一季新旧版、《何以渡忘川》、第二季《穹窿》、全部番外、设定手稿与《关于我》的完整逐字阅读手记）

| 圣心医院主界面 | 白昼完整桌面全景 |
| :---: | :---: |
| ![主界面](./godot/screenshots/01_deck_box.png) | ![白昼桌面](./godot/screenshots/05_tabletop_day.png) |
| **破晓终局结算与十日成长回顾** | **本局构筑高清陈列** |
| ![终局结算](./godot/screenshots/10_endgame_escape_overview.png) | ![构筑陈列](./godot/screenshots/11_endgame_recap_deck.png) |

---

## 仓库目录导航

1. **Godot 4 策略卡牌正式版工程：[`godot/`](./godot)**  
   基于 Godot 4.7 构建的《白屋 · 逃离圣心医院》完整客户端工程。实装去墨绿高对比纯石墨与暖骨瓷视觉层级、8 名病患专属涂装与立绘、即时绿卡与常驻蓝卡及个人事件红卡鲜明廓形、居中大号图标公式芯片、金色八边形费用抵扣联动、三态三环医院平面图、二十张以上手牌批量平复思绪、话事人体力交谈，以及破晓与封锁终局原画舞台和三页式对局深度回顾。

2. **最新发布版显眼入口与早期原型归档：[`demo/`](./demo)**  
   置顶提供最新单文件点击即玩 `.exe` 客户端与浏览器在线版直达入口，并归档早期规则验证代码与资产导出工具。

3. **核心系统策划总纲：[`白屋总纲（系统策划）.md`](./%E7%99%BD%E5%B1%8B%E6%80%BB%E7%BA%B2%EF%BC%88%E7%B3%BB%E7%BB%9F%E7%AD%96%E5%88%92%EF%BC%89.md)**  
   完整包含改编游戏《白屋》的受众与叙事定位、双模式架构、2D 像素箱庭剧情模式设计、策略卡牌硬核模式系统规则、设计取舍考量及全书七卷导读。

4. **数值基准与单卡体系设计：[`数值与单卡设计/`](./%E6%95%B0%E5%80%BC%E4%B8%8E%E5%8D%95%E5%8D%A1%E8%AE%BE%E8%AE%A1)**  
   - [`01_白屋数值基准与公共版图定标草案.md`](./%E6%95%B0%E5%80%BC%E4%B8%8E%E5%8D%95%E5%8D%A1%E8%AE%BE%E8%AE%A1/01_%E7%99%BD%E5%B1%8B%E6%95%B0%E5%80%BC%E5%9F%BA%E5%87%86%E4%B8%8E%E5%85%AC%E5%85%B1%E7%89%88%E5%9B%BE%E5%AE%9A%E6%A0%87%E8%8D%89%E6%A1%88.md)：六门属性产出与六类资源换算标尺、公共版图与终局分值定标
   - [`02_白屋首批角色天赋与核心骨架单卡表.md`](./%E6%95%B0%E5%80%BC%E4%B8%8E%E5%8D%95%E5%8D%A1%E8%AE%BE%E8%AE%A1/02_%E7%99%BD%E5%B1%8B%E9%A6%96%E6%89%B9%E8%A7%92%E8%89%B2%E5%A4%A9%E8%B5%8B%E4%B8%8E%E6%A0%B8%E5%BF%83%E9%AA%A8%E5%B9%B2%E5%8D%95%E5%8D%A1%E8%A1%A8.md)：角色、特质及核心卡牌完整效果与台词数据
   - [`04_基础牌包与章节扩充牌包体系化配比规范.md`](./%E6%95%B0%E5%80%BC%E4%B8%8E%E5%8D%95%E5%8D%A1%E8%AE%BE%E8%AE%A1/04_%E5%9F%BA%E7%A1%80%E7%89%8C%E5%8C%85%E4%B8%8E%E7%AB%A0%E8%8A%82%E6%89%A9%E5%85%85%E7%89%8C%E5%8C%85%E4%BD%93%E7%B3%BB%E5%8C%96%E9%85%8D%E6%AF%94%E8%A7%84%E8%8C%83.md)：60 张医院日常记忆与 10 个扩充篇章的构筑配比设计

5. **视觉规范与 UI/UX 重构方案：[`美术资产与规范/`](./%E7%BE%8E%E6%9C%AF%E8%B5%84%E4%BA%A7%E4%B8%8E%E8%A7%84%E8%8C%83)**  
   收录前端视觉设计规范、[`02_白屋图标体系独立设计图鉴.html`](./%E7%BE%8E%E6%9C%AF%E8%B5%84%E4%BA%A7%E4%B8%8E%E8%A7%84%E8%8C%83/02_%E7%99%BD%E5%B1%8B%E5%9B%BE%E6%A0%87%E4%BD%93%E7%B3%BB%E7%8B%AC%E7%AB%8B%E8%AE%BE%E8%AE%A1%E5%9B%BE%E9%89%B4.html)、牌面可读性逆向调研与 [`06_白屋Godot引擎版UI视觉与交互体验重构总案.md`](./%E7%BE%8E%E6%9C%AF%E8%B5%84%E4%BA%A7%E4%B8%8E%E8%A7%84%E8%8C%83/06_%E7%99%BD%E5%B1%8BGodot%E5%BC%95%E6%93%8E%E7%89%88UI%E8%A7%86%E8%A7%89%E4%B8%8E%E4%BA%A4%E4%BA%92%E4%BD%93%E9%AA%8C%E9%87%8D%E6%9E%84%E6%80%BB%E6%A1%88.md)。

6. **原著逐章实时赏析手记与原著小说设定集**  
   - **置顶全书导读 PDF：[`原作逐章概括（Gemini 4 Carbon彩虹屁版）.pdf`](./%E5%8E%9F%E4%BD%9C%E9%80%90%E7%AB%A0%E6%A6%82%E6%8B%AC%EF%BC%88Gemini%204%20Carbon%E5%BD%A9%E8%99%B9%E5%B1%81%E7%89%88%EF%BC%89.pdf)**：按一手读者视角逐字精读全书正篇、番外、废稿、压缩包初稿与幕后设定的完整实时赏析手记
   - **原著正文与档案目录：[`原著小说与设定集/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86)**
     - [`01_第一季_逃离圣心医院/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86/01_%E7%AC%AC%E4%B8%80%E5%AD%A3_%E9%80%83%E7%A6%BB%E5%9C%A3%E5%BF%83%E5%8C%BB%E9%99%A2)：游戏《白屋》改编蓝本 `Episode 01–07`
     - [`02_第二季_穹窿/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86/02_%E7%AC%AC%E4%BA%8C%E5%AD%A3_%E7%A9%B9%E7%AA%BF)：四层天幕虚拟现实群像篇
     - [`03_番外篇/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86/03_%E7%95%AA%E5%A4%96%E7%AF%87) · [`04_何以渡忘川/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86/04_%E4%BD%95%E4%BB%A5%E6%B8%A1%E5%BF%98%E5%B7%9D) · [`05_世界观与角色设定/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86/05_%E4%B8%96%E7%95%8C%E8%A7%82%E4%B8%8E%E8%A7%92%E8%89%B2%E8%AE%BE%E5%AE%9A) · [`06_早期版本与手稿/`](./%E5%8E%9F%E8%91%97%E5%B0%8F%E8%AF%B4%E4%B8%8E%E8%AE%BE%E5%AE%9A%E9%9B%86/06_%E6%97%A9%E6%9C%9F%E7%89%88%E6%9C%AC%E4%B8%8E%E6%89%8B%E7%A8%BF)

7. **竞品调研与辅助导读：[`竞品调研/`](./%E7%AB%9E%E5%93%81%E8%B0%83%E7%A0%94)**
