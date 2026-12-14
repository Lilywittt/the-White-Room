# -*- coding: utf-8 -*-
"""
白屋卡牌策划台 · 数据同步与本地零缓存服务
数据源：../godot/data/game_data.json
"""
import hashlib
import http.server
import json
import os
import socketserver
import subprocess
import sys
import threading
import time
import webbrowser

from card_text_synthesizer import (
    synthesize_card_clean_ui,
    synthesize_outside_node_reward_text,
    synthesize_role_skill_text,
    synthesize_talent_effect_text,
    validate_game_data_texts,
)

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.normpath(os.path.join(HERE, ".."))
GAME_DATA_PATH = os.path.join(REPO_ROOT, "godot", "data", "game_data.json")
LIVE_JS_PATH = os.path.join(REPO_ROOT, "godot", "data", "game_data_live.js")
WORKBENCH_MAIN_HTML = os.path.join(HERE, "04_白屋实时流派机制与数值策划工作台.html")
ROUTE_MD_PATH = os.path.join(HERE, "02_白屋流派体系划分、组件梯队与角色天赋配合总览.md")
MASTER_MD_PATH = os.path.join(HERE, "03_白屋角色天赋与全卡数值及原著词源总表.md")
LAUNCHER_BAT_PATH = os.path.join(HERE, "启动实时策划工作台.bat")
LEGACY_META_CACHE = os.path.join(HERE, ".workbench_meta_cache.json")
ARTIFACT_HTML = r"C:\Users\Lilywit\.gemini\antigravity\brain\741ce441-7f1b-42f1-aafe-f908d7752c38\whiteroom_design_workbench.html"

NEW_CARD_META = {
    "C205": {"primaryRoute": "scheme_event", "routeTier": "engine", "scene": "第五幕【1.5.3】紧急险情下借救援规程周旋调度换取喘息体力"},
    "C206": {"primaryRoute": "item", "routeTier": "engine", "scene": "基础牌包 · 走廊送餐手推车夹层递送物件"},
    "C207": {"primaryRoute": "item", "routeTier": "engine", "scene": "基础牌包 · 熄灯查房后借黑暗清点储备物件"},
    "C208": {"primaryRoute": "item", "routeTier": "engine", "scene": "基础牌包 · 病号服暗袋藏匿关键小物件周转"},
    "C209": {"primaryRoute": "truth", "routeTier": "engine", "scene": "基础牌包 · 多源线索与真相记录交叉比对"},
    "C210": {"primaryRoute": "trust", "routeTier": "engine", "scene": "基础牌包 · 顺应话事人话锋借交谈摸清动向"},
    "C211": {"primaryRoute": "bond_high", "routeTier": "mid", "scene": "第四幕【1.4.4】低羁绊绝境下隔阂冰释后重拾彼此信任与支撑"},
    "C212": {"primaryRoute": "trust", "routeTier": "engine", "scene": "基础牌包 · 建立外围关系或交谈时套取线索"},
    "C213": {"primaryRoute": "psy", "routeTier": "mid", "scene": "第二幕【1.2.4】感知到隔壁第三个心灵的存在"},
    "C214": {"primaryRoute": "scheme_event", "routeTier": "mid", "scene": "第一幕【1.1.4】默数一千秒卡准巡逻换岗空窗"},
    "C215": {"primaryRoute": "item", "routeTier": "engine", "scene": "第二幕【1.2.4】墙面荧光涂层在暗处显影"},
    "C216": {"primaryRoute": "truth", "routeTier": "engine", "scene": "第一幕【1.1.2】摸清圣心医院环形同心走廊结构"},
    "C217": {"primaryRoute": "place_clue", "routeTier": "engine", "scene": "第三幕【1.3.4】电梯三岔按键指引突围方向"},
    "C218": {"primaryRoute": "scheme_event", "routeTier": "engine", "scene": "第六幕【1.6.3】潜入监控节点删改录像抹平痕迹"},
    "C219": {"primaryRoute": "psy", "routeTier": "mid", "scene": "第三幕【1.3.3】极限测试逼近算力上限突破门禁"},
    "C220": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第四幕【1.4.2】以真相数据拟合实验曲线反哺算力"},
    "C221": {"primaryRoute": "place_clue", "routeTier": "engine", "scene": "第五幕【1.5.1】贴墙解析声波倾听隔壁与走廊事件动静"},
    "C222": {"primaryRoute": "outside_freedom", "routeTier": "mid", "scene": "第六幕【1.6.5】踏出囚笼汇入外界街头熙攘人潮"},
    "C223": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第六幕【1.6.4】亲手摘下遮蔽真相的黑布"},
    "C224": {"primaryRoute": "bond_high", "routeTier": "finisher", "scene": "旧卷《忘川 · 虚妄的还魂诗》暴风雨夜归家正面相拥，跨过最后的羞怯与心扉"},
    "C225": {"primaryRoute": "bond_spend", "routeTier": "base", "scene": "基础牌包 · 高压禁闭下暂作退让换取独自周旋空当"},
    "C226": {"primaryRoute": "bond_high", "routeTier": "mid", "scene": "基础牌包 · 压在心底的委屈与惊惧在深夜隔墙倾诉中化开"},
    "C227": {"primaryRoute": "bond_high", "routeTier": "engine", "scene": "基础牌包 · 知道墙那头始终有人守候，迈向未知走廊不再发抖"},
    "C228": {"primaryRoute": "sanity_high", "routeTier": "engine", "scene": "第六幕【1.6.4】顺应个体已有意志的可能分支推波助澜"},
    "C229": {"primaryRoute": "psy", "routeTier": "engine", "scene": "第五幕【1.5.2】濒死解离后将实验体心感力场与玛茵之脑调谐"},
    "C230": {"primaryRoute": "bond_high", "routeTier": "engine", "scene": "第一幕【1.1.4】深夜心里不断传来单小伊的呼唤回响"},
    "C231": {"primaryRoute": "item", "routeTier": "engine", "scene": "第二幕【1.2.4】调光笔在白墙画出九只猫争抢毛线团"},
    "C232": {"primaryRoute": "scheme_event", "routeTier": "base", "scene": "第三幕【1.3.4】手帕捂上来前深吸一口气屏息装晕争取走廊突围机会"},
    "C233": {"primaryRoute": "scheme_event", "routeTier": "base", "scene": "第四幕【1.4.2】顺着话锋装出懵懂无知模样套取底细与隐患筹码"},
    "C234": {"primaryRoute": "scheme_event", "routeTier": "base", "scene": "基础牌包 · 贴近门缝默算脚步折返拍点摸排换岗空当"},
    "C235": {"primaryRoute": "scheme_event", "routeTier": "engine", "scene": "基础牌包 · 穿过走廊转角时用余光暗记门禁读卡器闪烁规律"},
}

REWORK_META_OVERRIDES = {
    "C41": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第五幕【1.5.2】看清真相后凭决断自行定夺"},
    "C42": {"primaryRoute": "truth", "routeTier": "engine", "scene": "第六幕【1.6.2】7枚真相汇聚后反向穿透脑机限制"},
    "C43": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第六幕【1.6.4】纪念碑走廊揭示过往实验体痕迹"},
    "C66": {"primaryRoute": "scheme_event", "routeTier": "mid", "scene": "第六幕【1.6.3】趁混乱过载约束力场突破门禁"},
    "C86": {"primaryRoute": "outside_freedom", "routeTier": "engine", "scene": "基础牌包 · 神游院外天地，打外界或自由牌返体力与理智"},
    "C89": {"primaryRoute": "item", "routeTier": "engine", "scene": "基础牌包 · 病房储物柜收纳个人器物"},
    "C143": {"primaryRoute": "truth", "routeTier": "engine", "scene": "基础牌包 · 在白板上持续推演真相脉络"},
    "C176": {"primaryRoute": "scheme_event", "routeTier": "base", "scene": "基础牌包 · 破窗效应撬动第一丝秩序裂隙"},
    "C180": {"primaryRoute": "truth", "routeTier": "finisher", "scene": "第六幕【1.6.5】洞悉7枚真相后通晓因果之力"},
}


def load_v240_baseline(labels=None, panels=None):
    try:
        raw = subprocess.check_output(
            ["git", "-C", REPO_ROOT, "show", "v2.4.0:godot/data/game_data.json"],
            stderr=subprocess.DEVNULL,
        ).decode("utf-8")
        old_gd = json.loads(raw)
        use_labels = labels or old_gd.get("labels") or {}
        use_panels = panels or (old_gd.get("balanceConfig") or {}).get("autonomyPanels") or []
        tag_lab = use_labels.get("tags") or {}
        out = {}
        for c in old_gd.get("cards", []):
            old_ui = synthesize_card_clean_ui(c, use_labels, use_panels, allow_legacy_snapshot=True)
            type_cn = "蓝" if c.get("type") == "blue" else ("绿" if c.get("type") == "green" else "红")
            tag_str = "/".join(tag_lab.get(t, t) for t in (c.get("tags") or []))
            summary_parts = [
                f"{c.get('cost', 0)}费",
                type_cn,
                tag_str,
                old_ui["reqText"],
                old_ui["immediateText"],
                old_ui["passiveText"],
                old_ui["actionText"],
                old_ui["vpText"],
            ]
            out[c["code"]] = {
                "name": c.get("name", ""),
                "type": c.get("type", ""),
                "cost": c.get("cost", 0),
                "tags": c.get("tags", []),
                "requirements": c.get("requirements") or {},
                "immediateEffect": c.get("immediateEffect") or {},
                "passive": c.get("passive") or {},
                "blueAction": c.get("blueAction") or {},
                "tokenRedeem": c.get("tokenRedeem") or {},
                "vp": c.get("vp") or {},
                "oldSummary": " · ".join(p for p in summary_parts if p),
            }
        return out
    except Exception:
        return {}


def load_or_build_meta_cache():
    if os.path.exists(LEGACY_META_CACHE):
        with open(LEGACY_META_CACHE, "r", encoding="utf-8") as f:
            cached = json.load(f)
    else:
        cached = {"routes": [], "cardMeta": {}}
        with open(LEGACY_META_CACHE, "w", encoding="utf-8") as f:
            json.dump(cached, f, ensure_ascii=False, indent=2)

    card_meta = cached.get("cardMeta", {})
    for code, info in NEW_CARD_META.items():
        card_meta[code] = {
            "primaryRoute": info["primaryRoute"],
            "routeTier": info["routeTier"],
            "origin": {"category": "", "subCategory": "", "scene": info["scene"]},
        }
    for code, info in REWORK_META_OVERRIDES.items():
        prev = card_meta.get(code, {})
        prev_origin = dict(prev.get("origin") or {})
        prev_origin["scene"] = info["scene"]
        card_meta[code] = {
            "primaryRoute": info["primaryRoute"],
            "routeTier": info["routeTier"],
            "origin": prev_origin,
        }
    cached["cardMeta"] = card_meta
    return cached


def build_synthesized_ui_bundle(gd):
    labels = gd.get("labels") or {}
    panels = (gd.get("balanceConfig") or {}).get("autonomyPanels") or []
    outside_list = gd.get("outsideNodes") or (gd.get("balanceConfig") or {}).get("outsideNodes") or []
    return {
        "cards": {
            c["code"]: synthesize_card_clean_ui(c, labels, panels, allow_legacy_snapshot=False)
            for c in (gd.get("cards") or [])
        },
        "roles": {
            r["code"]: synthesize_role_skill_text(r, labels, panels)
            for r in (gd.get("roles") or [])
        },
        "talents": {
            t["code"]: synthesize_talent_effect_text(t, labels)
            for t in (gd.get("talents") or [])
        },
        "outsideRewards": {
            on["id"]: synthesize_outside_node_reward_text(on, labels)
            for on in outside_list
            if isinstance(on, dict) and on.get("id")
        },
    }


def sync_live_js():
    with open(GAME_DATA_PATH, "r", encoding="utf-8") as f:
        raw_txt = f.read()
    gd = json.loads(raw_txt)
    validate_game_data_texts(gd, raw_txt)
    ui_bundle = build_synthesized_ui_bundle(gd)
    digest = hashlib.sha1(raw_txt.encode("utf-8")).hexdigest()[:16]
    synced_at = time.strftime("%Y-%m-%d %H:%M:%S")
    compact_json = json.dumps(gd, ensure_ascii=False)
    compact_ui = json.dumps(ui_bundle, ensure_ascii=False)
    js_payload = (
        f"window.__WHITEROOM_LIVE_HASH__ = {json.dumps(digest)};\n"
        f"window.__WHITEROOM_LIVE_SYNCED_AT__ = {json.dumps(synced_at)};\n"
        f"window.__WHITEROOM_LIVE_UI_BUNDLE__ = {compact_ui};\n"
        f"window.__WHITEROOM_LIVE_GAME_DATA__ = {compact_json};\n"
    )
    with open(LIVE_JS_PATH, "w", encoding="utf-8") as f:
        f.write(js_payload)
    return gd, ui_bundle, digest, synced_at


ROUTE_DEFINITIONS = [
    {"id": "truth", "name": "真相", "short": "真相", "coreTags": ["truth"], "coreAttrs": ["感知", "算力", "自由"], "coreRes": ["线索", "异能", "机会"], "panels": ["荒废木屋", "叶老师"], "roles": ["单小林", "珂珂", "单小伊"], "talents": ["渐醒旧梦", "记忆碎叶", "荒芜花园"], "milestones": ["拼凑秘密"], "awards": ["揭开黑幕"], "desc": ""},
    {"id": "psy", "name": "异能", "short": "异能", "coreTags": ["psy"], "coreAttrs": ["算力"], "coreRes": ["异能"], "panels": ["岸本", "叶老师"], "roles": ["珂珂", "单小伊"], "talents": ["心灵光晕", "内环许可"], "milestones": ["暗藏机锋"], "awards": ["潜能开发"], "desc": ""},
    {"id": "trust", "name": "信任外围", "short": "信任外围", "coreTags": ["trust"], "coreAttrs": ["魅力", "自由"], "coreRes": ["信任度", "机会"], "panels": ["杨代", "护士", "岸本", "刘岚", "叶老师"], "roles": ["诗琪"], "talents": ["讨巧搭话", "特殊关照"], "milestones": ["熟稔院内"], "awards": ["长袖善舞"], "desc": ""},
    {"id": "bond_high", "name": "正向羁绊", "short": "正向羁绊", "coreTags": ["bond"], "coreAttrs": ["自由", "魅力"], "coreRes": ["机会", "体力"], "panels": ["天空之树", "护士"], "roles": ["单小伊", "单小喵", "婕娜"], "talents": ["隔墙敲击"], "milestones": ["隔墙交心"], "awards": ["生死相托"], "desc": ""},
    {"id": "bond_spend", "name": "耗羁绊快攻", "short": "耗羁绊快攻", "coreTags": ["event"], "coreAttrs": ["体质", "筹谋"], "coreRes": ["体力", "信任度"], "panels": ["叶老师", "杨代", "刘岚"], "roles": ["单小伊", "诗琪", "小丑"], "talents": ["乖巧配合"], "milestones": ["重点样本"], "awards": ["风波推手"], "desc": ""},
    {"id": "sanity_high", "name": "高理智", "short": "高理智", "coreTags": ["sanity"], "coreAttrs": ["自由", "算力"], "coreRes": ["机会", "体力"], "panels": ["天空之树"], "roles": ["单小伊", "婕娜"], "talents": ["看守空当", "荒芜花园"], "milestones": ["清醒防线"], "awards": ["精神砥柱"], "desc": ""},
    {"id": "sanity_spend", "name": "耗理智爆发", "short": "耗理智爆发", "coreTags": ["sanity", "event"], "coreAttrs": ["自由", "算力"], "coreRes": ["体力", "异能", "线索"], "panels": ["天空之树", "叶老师"], "roles": ["单小喵"], "talents": ["记忆碎叶"], "milestones": ["重点样本", "暗藏机锋"], "awards": ["风波推手"], "desc": ""},
    {"id": "item", "name": "物品标记", "short": "物品标记", "coreTags": ["item"], "coreAttrs": ["体质", "自由"], "coreRes": ["机会", "体力"], "panels": ["护士", "岸本", "荒废木屋"], "roles": ["秋秋"], "talents": ["自愈体质", "特殊关照"], "milestones": ["筹码齐备"], "awards": ["器物巧思"], "desc": ""},
    {"id": "outside_freedom", "name": "外界自由", "short": "外界自由", "coreTags": ["outside", "freedom"], "coreAttrs": ["自由", "体质"], "coreRes": ["机会", "体力"], "panels": ["天空之树"], "roles": ["婕娜", "单小喵"], "talents": ["看守空当", "荒芜花园"], "milestones": ["筹码齐备"], "awards": ["器物巧思", "精神砥柱"], "desc": ""},
    {"id": "place_clue", "name": "地点线索", "short": "地点线索", "coreTags": ["place", "clue"], "coreAttrs": ["感知", "体质"], "coreRes": ["线索", "体力"], "panels": ["荒废木屋", "天空之树"], "roles": ["单小林", "秋秋", "婕娜"], "talents": ["敏锐听觉", "熟悉走廊"], "milestones": ["摸清外围"], "awards": ["核心渗透"], "desc": ""},
    {"id": "scheme_event", "name": "筹谋事件", "short": "筹谋事件", "coreTags": ["scheme", "event"], "coreAttrs": ["筹谋"], "coreRes": ["隐患", "体力"], "panels": ["刘岚"], "roles": ["小丑", "单小喵"], "talents": ["暗留后手"], "milestones": ["重点样本", "暗藏机锋"], "awards": ["风波推手"], "desc": ""},
]


HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="color-scheme" content="light">
<title>白屋 · 卡牌策划台 v__GAME_VERSION__</title>
<style>
:root {
  color-scheme: light;
  --bg: #f4f6f9;
  --surface: #ffffff;
  --surface-alt: #edf1f6;
  --fg: #182230;
  --fg-sub: #4a5a6e;
  --fg-muted: #7b8a9c;
  --border: #dce3ec;
  --border-strong: #c5d1e0;
  --primary: #1d5f8a;
  --primary-soft: rgba(29, 95, 138, 0.09);
  --green: #16795b;
  --green-soft: rgba(22, 121, 91, 0.09);
  --blue: #1c6199;
  --blue-soft: rgba(28, 97, 153, 0.09);
  --red: #b83848;
  --red-soft: rgba(184, 56, 72, 0.09);
  --amber: #a35e10;
  --amber-soft: rgba(163, 94, 16, 0.10);
  --purple: #6743a5;
  --purple-soft: rgba(103, 67, 165, 0.10);
}
* { box-sizing: border-box; }
html, body {
  margin: 0;
  padding: 0;
  background: var(--bg) !important;
  color: var(--fg) !important;
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Microsoft YaHei", sans-serif;
  font-size: 13.5px;
  line-height: 1.45;
  -webkit-font-smoothing: antialiased;
}

/* 顶部单行极简导航栏 */
.header-bar {
  position: sticky;
  top: 0;
  z-index: 80;
  background: rgba(255, 255, 255, 0.96);
  backdrop-filter: blur(8px);
  border-bottom: 1px solid var(--border);
  padding: 0 20px;
}
.header-inner {
  max-width: 1640px;
  margin: 0 auto;
  min-height: 52px;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 6px 0;
}
.header-left {
  display: flex;
  align-items: center;
  gap: 18px;
}
.brand {
  display: inline-flex;
  align-items: baseline;
  gap: 7px;
  font-weight: 700;
  font-size: 16px;
  letter-spacing: 0.2px;
  white-space: nowrap;
}
.ver-chip {
  font-size: 11.5px;
  font-weight: 600;
  color: var(--fg-muted);
  background: var(--surface-alt);
  padding: 1px 6px;
  border-radius: 5px;
}
.nav-tabs {
  display: inline-flex;
  align-items: center;
  gap: 2px;
}
.nav-tab {
  border: none;
  background: transparent;
  color: var(--fg-sub);
  padding: 7px 13px;
  border-radius: 7px;
  font-size: 13.5px;
  font-weight: 600;
  cursor: pointer;
  transition: background 0.12s, color 0.12s;
}
.nav-tab:hover {
  background: var(--surface-alt);
  color: var(--fg);
}
.nav-tab.active {
  background: var(--primary-soft);
  color: var(--primary);
}

.header-right {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}
.search-box {
  position: relative;
  width: 230px;
}
.search-input {
  width: 100%;
  height: 32px;
  background: var(--surface-alt) !important;
  color: var(--fg) !important;
  border: 1px solid transparent !important;
  border-radius: 7px;
  padding: 0 28px 0 10px;
  font-size: 13px;
  transition: all 0.14s;
}
.search-input:focus {
  outline: none;
  background: #ffffff !important;
  border-color: var(--primary) !important;
  box-shadow: 0 0 0 3px rgba(29, 95, 138, 0.10);
}
.search-clear {
  position: absolute;
  right: 5px;
  top: 5px;
  width: 22px;
  height: 22px;
  border: none;
  background: transparent;
  color: var(--fg-muted);
  cursor: pointer;
  border-radius: 4px;
  font-size: 14px;
  line-height: 1;
}
.search-clear:hover { color: var(--fg); background: rgba(0,0,0,0.05); }
.search-pop {
  position: absolute;
  top: 38px;
  right: 0;
  width: 390px;
  max-width: 92vw;
  max-height: 380px;
  overflow-y: auto;
  background: var(--surface);
  border: 1px solid var(--border-strong);
  border-radius: 9px;
  box-shadow: 0 10px 28px rgba(16, 30, 48, 0.13);
  display: none;
  z-index: 100;
}
.search-pop.open { display: block; }
.search-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding: 7px 11px;
  border-bottom: 1px solid var(--surface-alt);
  cursor: pointer;
}
.search-item:last-child { border-bottom: none; }
.search-item:hover { background: var(--primary-soft); }

.seg {
  display: inline-flex;
  background: var(--surface-alt);
  border-radius: 7px;
  padding: 2px;
  gap: 2px;
}
.seg-btn {
  border: none;
  background: transparent;
  color: var(--fg-sub);
  padding: 4px 10px;
  border-radius: 5px;
  font-size: 12.5px;
  font-weight: 600;
  cursor: pointer;
  white-space: nowrap;
}
.seg-btn:hover { color: var(--fg); }
.seg-btn.active {
  background: var(--surface);
  color: var(--fg);
  box-shadow: 0 1px 3px rgba(15, 28, 46, 0.08);
}

.chip-toggle {
  height: 30px;
  padding: 0 10px;
  border-radius: 7px;
  border: 1px solid var(--border);
  background: var(--surface);
  color: var(--fg-sub);
  font-size: 12.5px;
  font-weight: 600;
  cursor: pointer;
  white-space: nowrap;
}
.chip-toggle:hover { border-color: var(--border-strong); color: var(--fg); }
.chip-toggle.active {
  background: var(--amber-soft);
  border-color: rgba(163, 94, 16, 0.35);
  color: var(--amber);
}

/* 主容器 */
.main-wrap {
  max-width: 1640px;
  margin: 0 auto;
  padding: 14px 20px 44px;
}

/* 流派视图双栏 */
.workspace-split {
  display: grid;
  grid-template-columns: 186px minmax(0, 1fr);
  gap: 16px;
  align-items: start;
}
@media (max-width: 920px) {
  .workspace-split { grid-template-columns: 1fr; }
}
.side-rail {
  position: sticky;
  top: 66px;
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.rail-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 6px;
}
.rail-list {
  display: flex;
  flex-direction: column;
  gap: 3px;
}
.rail-btn {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 7px 10px;
  border: 1px solid transparent;
  border-radius: 7px;
  background: transparent;
  color: var(--fg-sub);
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  text-align: left;
}
.rail-btn:hover { background: rgba(255,255,255,0.75); color: var(--fg); }
.rail-btn.active {
  background: var(--surface);
  border-color: var(--border);
  color: var(--primary);
  box-shadow: 0 1px 3px rgba(18, 32, 50, 0.04);
}
.rail-cnt {
  font-size: 11.5px;
  font-weight: 600;
  color: var(--fg-muted);
  font-variant-numeric: tabular-nums;
}
.rail-btn.active .rail-cnt { color: var(--primary); }

/* 流派顶条：单行紧凑摘要 */
.route-strip {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 9px 14px;
  margin-bottom: 12px;
}
.route-strip-left {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}
.route-title {
  font-size: 16px;
  font-weight: 700;
  margin-right: 4px;
}
.route-strip-right {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 14px;
  font-size: 12.5px;
  color: var(--fg-sub);
  font-variant-numeric: tabular-nums;
}
.metric-pair b {
  color: var(--fg);
  font-weight: 700;
}

.tier-head {
  display: flex;
  align-items: center;
  gap: 7px;
  margin: 14px 0 8px;
  font-size: 13px;
  font-weight: 700;
  color: var(--fg-sub);
}
.tier-head:first-of-type { margin-top: 2px; }
.tier-cnt {
  font-size: 11.5px;
  color: var(--fg-muted);
  font-weight: 600;
}

/* 卡牌网格与高颜值牌面 */
.card-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(272px, 1fr));
  gap: 10px;
}
.card-tile {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 10px 12px 9px;
  cursor: pointer;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  gap: 8px;
  transition: border-color 0.12s, box-shadow 0.12s, transform 0.12s;
  position: relative;
}
.card-tile:hover {
  border-color: #9cb6d1;
  box-shadow: 0 4px 14px rgba(20, 38, 62, 0.07);
  transform: translateY(-1px);
}
.card-tile.t-green { border-top: 3px solid var(--green); }
.card-tile.t-blue { border-top: 3px solid var(--blue); }
.card-tile.t-red { border-top: 3px solid var(--red); }

.ct-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}
.ct-title-group {
  display: flex;
  align-items: center;
  gap: 8px;
  min-width: 0;
}
.cost-box {
  width: 26px;
  height: 26px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-weight: 700;
  font-size: 13.5px;
  background: var(--surface-alt);
  color: var(--fg);
  border: 1px solid var(--border);
  flex-shrink: 0;
  font-variant-numeric: tabular-nums;
}
.cost-box.pay-psy {
  background: rgba(103, 67, 165, 0.09);
  border-color: rgba(103, 67, 165, 0.28);
  color: #553592;
}
.cost-box.pay-trust {
  background: rgba(20, 118, 110, 0.09);
  border-color: rgba(20, 118, 110, 0.28);
  color: #11665f;
}
.ct-name {
  font-weight: 700;
  font-size: 14px;
  color: var(--fg);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.ct-meta {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 11.5px;
  color: var(--fg-muted);
  flex-shrink: 0;
  font-variant-numeric: tabular-nums;
}

.tag-row {
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
}
.tag-pill {
  display: inline-flex;
  align-items: center;
  padding: 1px 6.5px;
  border-radius: 5px;
  font-size: 11px;
  font-weight: 600;
  background: var(--surface-alt);
  color: var(--fg-sub);
}
.tag-truth { background: #eef1f8; color: #364978; }
.tag-psy { background: #f2edf9; color: #5d3b9c; }
.tag-trust { background: #e9f5f3; color: #166a62; }
.tag-bond { background: #fbeff2; color: #a53856; }
.tag-sanity { background: #eaf3fa; color: #1e5f8e; }
.tag-item { background: #fbf3e6; color: #8f5310; }
.tag-place { background: #eef4ec; color: #356636; }
.tag-outside { background: #e9f6f9; color: #17697d; }
.tag-freedom { background: #eaf7f0; color: #18724c; }
.tag-clue { background: #eef2f6; color: #3e556e; }
.tag-scheme { background: #f9eee9; color: #964422; }
.tag-event { background: #fbecee; color: #ad3442; }

.ct-rows {
  display: flex;
  flex-direction: column;
  gap: 3px;
  margin-top: 2px;
}
.ct-row {
  display: grid;
  grid-template-columns: 38px minmax(0, 1fr);
  gap: 4px;
  align-items: baseline;
  font-size: 12.6px;
  line-height: 1.48;
}
.ct-k {
  font-size: 11px;
  font-weight: 700;
  color: var(--fg-muted);
}
.ct-k.k-req { color: var(--amber); }
.ct-k.k-pas, .ct-k.k-act { color: var(--blue); }
.ct-k.k-vp { color: var(--primary); }
.ct-v { color: var(--fg); }
.ct-v.v-vp { color: var(--primary); font-weight: 600; }

.ct-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding-top: 6px;
  border-top: 1px solid var(--surface-alt);
  font-size: 11.5px;
  color: var(--fg-muted);
  font-variant-numeric: tabular-nums;
}

.badge {
  display: inline-flex;
  align-items: center;
  padding: 1.5px 6.5px;
  border-radius: 5px;
  font-size: 11px;
  font-weight: 600;
  white-space: nowrap;
}
.b-green { background: var(--green-soft); color: var(--green); }
.b-blue { background: var(--blue-soft); color: var(--blue); }
.b-red { background: var(--red-soft); color: var(--red); }
.b-amber { background: var(--amber-soft); color: var(--amber); }
.b-purple { background: var(--purple-soft); color: var(--purple); }
.b-muted { background: var(--surface-alt); color: var(--fg-sub); }

/* 通用卡片容器与表格 */
.box {
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 14px 16px;
  margin-bottom: 12px;
}
.box-title {
  font-size: 14px;
  font-weight: 700;
  margin: 0 0 10px;
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.grid-2 { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px; }
.grid-3 { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px; }
.grid-4 { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px; }
@media (max-width: 1080px) {
  .grid-4 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .grid-3, .grid-2 { grid-template-columns: 1fr; }
}
.stat-cell {
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 7px;
  padding: 8px 11px;
}
.stat-k { font-size: 11.5px; color: var(--fg-muted); }
.stat-v { font-size: 16px; font-weight: 700; margin-top: 2px; font-variant-numeric: tabular-nums; }

.bar-row {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 5px 0;
  font-size: 12.5px;
  font-variant-numeric: tabular-nums;
}
.bar-track {
  flex: 1;
  height: 8px;
  background: var(--surface-alt);
  border-radius: 99px;
  overflow: hidden;
}
.bar-fill {
  height: 100%;
  background: var(--primary);
  border-radius: 99px;
}

.tbl {
  width: 100%;
  border-collapse: collapse;
  font-size: 12.8px;
}
.tbl th, .tbl td {
  padding: 7px 10px;
  border-bottom: 1px solid var(--surface-alt);
  text-align: left;
  vertical-align: middle;
}
.tbl th {
  background: #f8fafc;
  border-bottom: 1px solid var(--border);
  font-size: 12px;
  font-weight: 700;
  color: var(--fg-sub);
  position: sticky;
  top: 0;
  z-index: 2;
  white-space: nowrap;
}
.tbl tr.row-click { cursor: pointer; }
.tbl tr.row-click:hover { background: var(--primary-soft); }

input[type="text"], input[type="number"], select, textarea {
  background: #ffffff;
  color: var(--fg);
  border: 1px solid var(--border);
  border-radius: 6px;
  padding: 5.5px 9px;
  font-size: 12.8px;
  font-family: inherit;
}
input[type="text"]:focus, input[type="number"]:focus, select:focus, textarea:focus {
  outline: none;
  border-color: var(--primary);
}
.btn {
  border: 1px solid var(--border);
  background: var(--surface);
  color: var(--fg);
  padding: 5.5px 11px;
  border-radius: 6px;
  font-size: 12.5px;
  font-weight: 600;
  cursor: pointer;
}
.btn:hover { border-color: var(--primary); color: var(--primary); }
.btn-primary {
  background: var(--primary);
  border-color: var(--primary);
  color: #ffffff !important;
}
.btn-danger {
  background: var(--red-soft);
  border-color: rgba(184,56,72,0.3);
  color: var(--red);
}

.form-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(142px, 1fr));
  gap: 8px;
}
.field {
  display: flex;
  flex-direction: column;
  gap: 3px;
}
.field label {
  font-size: 11.5px;
  color: var(--fg-sub);
  font-weight: 600;
}

/* 抽屉 */
.drawer-mask {
  position: fixed;
  inset: 0;
  background: rgba(18, 30, 46, 0.28);
  display: none;
  justify-content: flex-end;
  z-index: 150;
}
.drawer-mask.open { display: flex; }
.drawer {
  width: min(540px, 94vw);
  height: 100vh;
  background: var(--surface);
  border-left: 1px solid var(--border);
  padding: 18px 20px 32px;
  overflow-y: auto;
  box-shadow: -8px 0 28px rgba(15, 28, 45, 0.12);
}
.quote {
  padding: 9px 12px;
  border-left: 3px solid var(--border-strong);
  background: var(--bg);
  border-radius: 0 6px 6px 0;
  font-size: 12.5px;
  color: var(--fg-sub);
}
.diff-note {
  padding: 8px 11px;
  background: #fdf8ef;
  border: 1px solid rgba(163, 94, 16, 0.24);
  border-radius: 7px;
  font-size: 12px;
  color: var(--fg-sub);
  margin-bottom: 10px;
}
.check-row {
  display: flex;
  align-items: center;
  gap: 7px;
  padding: 6px 9px;
  border-radius: 6px;
  background: var(--bg);
  margin-bottom: 5px;
  font-size: 12px;
}
.dot { width: 8px; height: 8px; border-radius: 50%; flex-shrink: 0; }
.dot-ok { background: var(--green); }
.dot-warn { background: var(--amber); }
.dot-err { background: var(--red); }
mark.hl {
  background: #ffeaa0;
  color: var(--fg);
  padding: 0 1px;
  border-radius: 2px;
}
.hidden { display: none !important; }
</style>
</head>
<body>

<header class="header-bar">
  <div class="header-inner">
    <div class="header-left">
      <div class="brand">
        <span>白屋</span>
        <span class="ver-chip" id="verChip">v__GAME_VERSION__</span>
      </div>
      <nav class="nav-tabs" id="mainTabs">
        <button class="nav-tab active" data-tab="tab-routes">流派</button>
        <button class="nav-tab" data-tab="tab-table">总表</button>
        <button class="nav-tab" data-tab="tab-board">版图</button>
        <button class="nav-tab" data-tab="tab-model">模型</button>
        <button class="nav-tab" data-tab="tab-designer">试算</button>
      </nav>
    </div>

    <div class="header-right">
      <div class="search-box" id="globalSearchWrap">
        <input type="text" class="search-input" id="globalSearchInput" placeholder="搜索牌名 / 编号" autocomplete="off">
        <button class="search-clear hidden" id="globalSearchClearBtn">×</button>
        <div class="search-pop" id="globalSearchDropdown"></div>
      </div>

      <button class="chip-toggle" id="onlyChangedToggleBtn">近期改动</button>

      <div class="seg" id="poolSelector">
        <button class="seg-btn active" data-pool="s1" id="poolBtnS1">标准</button>
        <button class="seg-btn" data-pool="all" id="poolBtnAll">全池</button>
        <button class="seg-btn" data-pool="base" id="poolBtnBase">基础</button>
      </div>
    </div>
  </div>
</header>

<div class="main-wrap">
  <!-- TAB 1: 流派 -->
  <section id="tab-routes" class="tab-pane">
    <div class="workspace-split">
      <aside class="side-rail">
        <div class="rail-top">
          <div class="seg" id="routeModeGroup" style="flex:1;">
            <button class="seg-btn active" data-rmode="route" style="flex:1;">流派</button>
            <button class="seg-btn" data-rmode="tag" style="flex:1;">标志</button>
          </div>
          <button class="chip-toggle" id="crossToggleBtn" style="height:28px;padding:0 8px;font-size:12px;">兼修</button>
        </div>
        <div class="rail-list" id="routeSidebar"></div>
      </aside>

      <main id="routeDetailArea"></main>
    </div>
  </section>

  <!-- TAB 2: 总表 -->
  <section id="tab-table" class="tab-pane hidden">
    <div class="box" style="padding:10px 12px;">
      <div style="display:flex;flex-wrap:wrap;gap:8px;align-items:center;">
        <select id="tblRouteFilter"><option value="all">全部流派</option></select>
        <select id="tblTypeFilter">
          <option value="all">全部牌型</option>
          <option value="green">绿牌</option>
          <option value="blue">蓝牌</option>
          <option value="red">红牌</option>
        </select>
        <select id="tblOriginFilter">
          <option value="all">全部牌包</option>
          <option value="pack_base">基础包</option>
          <option value="Episode-01">EP01 囚笼</option>
          <option value="Episode-02">EP02 铁锈</option>
          <option value="Episode-03">EP03 希望</option>
          <option value="Episode-04">EP04 糖</option>
          <option value="Episode-05">EP05 白纸</option>
          <option value="Episode-06">EP06 光暗</option>
          <option value="S2-穹窿">穹窿</option>
          <option value="OLD-忘川">忘川</option>
          <option value="EX-番外">番外</option>
          <option value="DRAFT-旧稿">旧稿</option>
        </select>
        <select id="tblCondFilter">
          <option value="all">全部状态</option>
          <option value="changed_v243">近期改动</option>
          <option value="added_v243">新增</option>
          <option value="reworked_v243">重铸</option>
          <option value="free">无门槛</option>
          <option value="cond">含门槛</option>
          <option value="vp_dyn">动态计分</option>
        </select>
        <select id="tblSort">
          <option value="code">编号</option>
          <option value="cost_desc">费用 ↓</option>
          <option value="cost_asc">费用 ↑</option>
          <option value="ratio_desc">比值 ↓</option>
          <option value="ratio_asc">比值 ↑</option>
          <option value="high_desc">上限 ↓</option>
        </select>
        <div style="display:flex;flex-wrap:wrap;gap:4px;margin-left:auto;" id="tblTagPills"></div>
      </div>
    </div>

    <div class="box" style="padding:0;overflow:hidden;">
      <div style="max-height:78vh;overflow:auto;">
        <table class="tbl">
          <thead>
            <tr>
              <th>编号</th>
              <th>牌名</th>
              <th>牌型</th>
              <th>费用</th>
              <th>标志</th>
              <th>流派</th>
              <th>牌包</th>
              <th>门槛</th>
              <th>效果</th>
              <th>投入</th>
              <th>产出</th>
              <th>比值</th>
            </tr>
          </thead>
          <tbody id="tblBody"></tbody>
        </table>
      </div>
    </div>
  </section>

  <!-- TAB 3: 版图 -->
  <section id="tab-board" class="tab-pane hidden">
    <div id="boardContent"></div>
  </section>

  <!-- TAB 4: 模型 -->
  <section id="tab-model" class="tab-pane hidden">
    <div class="box">
      <div class="box-title">
        <span>折算单价</span>
        <div style="display:flex;gap:8px;align-items:center;">
          <label style="display:inline-flex;align-items:center;gap:5px;font-size:12.5px;font-weight:600;cursor:pointer;color:var(--fg-sub);">
            <input type="checkbox" id="zeroBondToggle">
            <span>0 羁绊视角</span>
          </label>
          <button class="btn" id="resetModelBtn">重置</button>
        </div>
      </div>
      <div class="form-grid" id="modelParamInputs"></div>
    </div>
    <div id="modelMacroArea"></div>
  </section>

  <!-- TAB 5: 试算 -->
  <section id="tab-designer" class="tab-pane hidden">
    <div class="grid-2" style="align-items:start;">
      <div class="box">
        <div class="box-title">
          <span>单卡参数</span>
          <div style="display:flex;gap:6px;align-items:center;">
            <select id="cloneCardSelect" style="max-width:200px;"><option value="">载入现有卡牌</option></select>
            <button class="btn" id="clearDraftFormBtn">重置</button>
          </div>
        </div>

        <div class="form-grid">
          <div class="field"><label>编号</label><input type="text" id="df_code" value="C236"></div>
          <div class="field"><label>名称</label><input type="text" id="df_name" value="新卡牌"></div>
          <div class="field"><label>牌型</label>
            <select id="df_type">
              <option value="green">绿牌</option>
              <option value="blue">蓝牌</option>
              <option value="red">红牌</option>
            </select>
          </div>
          <div class="field"><label>费用</label><input type="number" id="df_cost" value="12" min="0" max="40"></div>
          <div class="field"><label>牌包</label>
            <select id="df_pack">
              <option value="base">基础包</option>
              <option value="Episode-01">EP01</option>
              <option value="Episode-02">EP02</option>
              <option value="Episode-03">EP03</option>
              <option value="Episode-04">EP04</option>
              <option value="Episode-05">EP05</option>
              <option value="Episode-06">EP06</option>
              <option value="S2-穹窿">穹窿</option>
              <option value="OLD-忘川">忘川</option>
              <option value="EX-番外">番外</option>
              <option value="DRAFT-旧稿">旧稿</option>
            </select>
          </div>
          <div class="field"><label>流派</label><select id="df_route"></select></div>
        </div>

        <div class="field" style="margin-top:8px;">
          <label>标志</label>
          <div class="tag-row" id="df_tags_box" style="margin-top:3px;"></div>
        </div>

        <div class="box-title" style="margin-top:14px;"><span>门槛</span></div>
        <div class="form-grid">
          <div class="field"><label>真相标</label><input type="number" id="df_req_truth" value="0" min="0" max="10"></div>
          <div class="field"><label>指定标志</label><select id="df_req_tag_key"><option value="">无</option></select></div>
          <div class="field"><label>指定枚数</label><input type="number" id="df_req_tag_cnt" value="0" min="0" max="10"></div>
          <div class="field"><label>最低理智</label><input type="number" id="df_req_min_san" value="0" min="0" max="100"></div>
          <div class="field"><label>最高理智</label><input type="number" id="df_req_max_san" value="0" min="0" max="100"></div>
          <div class="field"><label>最低羁绊</label><input type="number" id="df_req_min_bond" value="0" min="0" max="100"></div>
          <div class="field"><label>最高羁绊</label><input type="number" id="df_req_max_bond" value="0" min="0" max="100"></div>
          <div class="field"><label>最低权限</label><input type="number" id="df_req_auth" value="0" min="0" max="8"></div>
          <div class="field"><label>最低混乱</label><input type="number" id="df_req_min_chaos" value="0" min="0" max="14"></div>
          <div class="field"><label>最高混乱</label><input type="number" id="df_req_max_chaos" value="0" min="0" max="14"></div>
          <div class="field"><label>话事人关系</label><input type="number" id="df_req_rel" value="0" min="0" max="5"></div>
        </div>

        <div class="box-title" style="margin-top:14px;"><span>即时效果</span></div>
        <div class="form-grid">
          <div class="field"><label>体质</label><input type="number" id="df_att_physique" value="0" min="-3" max="4"></div>
          <div class="field"><label>算力</label><input type="number" id="df_att_compute" value="0" min="-2" max="4"></div>
          <div class="field"><label>魅力</label><input type="number" id="df_att_charm" value="0" min="-2" max="4"></div>
          <div class="field"><label>自由</label><input type="number" id="df_att_freedom" value="0" min="-2" max="4"></div>
          <div class="field"><label>感知</label><input type="number" id="df_att_perception" value="0" min="-2" max="4"></div>
          <div class="field"><label>筹谋</label><input type="number" id="df_att_scheme" value="0" min="-2" max="4"></div>
          <div class="field"><label>体力</label><input type="number" id="df_res_stamina" value="0" min="0" max="30"></div>
          <div class="field"><label>异能</label><input type="number" id="df_res_psy" value="0" min="0" max="15"></div>
          <div class="field"><label>信任度</label><input type="number" id="df_res_trust" value="0" min="0" max="15"></div>
          <div class="field"><label>机会</label><input type="number" id="df_res_opp" value="0" min="0" max="10"></div>
          <div class="field"><label>线索</label><input type="number" id="df_res_clue" value="0" min="0" max="12"></div>
          <div class="field"><label>隐患</label><input type="number" id="df_res_hazard" value="0" min="0" max="12"></div>
          <div class="field"><label>回理智</label><input type="number" id="df_san_gain" value="0" min="0" max="40"></div>
          <div class="field"><label>扣理智</label><input type="number" id="df_san_spend" value="0" min="0" max="40"></div>
          <div class="field"><label>加羁绊</label><input type="number" id="df_bond_gain" value="0" min="0" max="40"></div>
          <div class="field"><label>扣羁绊</label><input type="number" id="df_bond_lose" value="0" min="0" max="40"></div>
          <div class="field"><label>摸牌</label><input type="number" id="df_draw" value="0" min="0" max="6"></div>
          <div class="field"><label>看顶选1</label><input type="number" id="df_look" value="0" min="0" max="6"></div>
          <div class="field"><label>实验价值</label><input type="number" id="df_exp" value="0" min="0" max="5"></div>
          <div class="field"><label>点亮地图</label><input type="number" id="df_light" value="0" min="0" max="3"></div>
          <div class="field"><label>权限</label><input type="number" id="df_auth" value="0" min="0" max="3"></div>
          <div class="field"><label>混乱</label><input type="number" id="df_chaos" value="0" min="0" max="3"></div>
          <div class="field"><label>自主上限</label><input type="number" id="df_autolim" value="0" min="0" max="2"></div>
          <div class="field"><label>免费落席</label><input type="number" id="df_freeseat" value="0" min="0" max="2"></div>
          <div class="field"><label>结算常驻</label><input type="number" id="df_settleseat" value="0" min="0" max="1"></div>
          <div class="field"><label>本牌标记</label><input type="number" id="df_selftok" value="0" min="0" max="5"></div>
          <div class="field"><label>物品标记</label><input type="number" id="df_anytok" value="0" min="0" max="5"></div>
        </div>

        <div class="box-title" style="margin-top:14px;"><span>蓝牌常驻与行动</span></div>
        <div class="form-grid">
          <div class="field"><label>减费标志</label><select id="df_pas_disc_tag"><option value="">无</option></select></div>
          <div class="field"><label>减费值</label><input type="number" id="df_pas_disc_val" value="0" min="0" max="4"></div>
          <div class="field"><label>全牌减费</label><input type="number" id="df_pas_global_disc" value="0" min="0" max="4"></div>
          <div class="field"><label>抵扣率 +1</label>
            <select id="df_pas_rate">
              <option value="">无</option>
              <option value="psy">异能</option>
              <option value="trust">信任度</option>
            </select>
          </div>
          <div class="field"><label>触发机制</label>
            <select id="df_pas_special">
              <option value="">无</option>
              <option value="autoDraw2">每2标摸1牌</option>
              <option value="minCost16Draw">≥16费摸1牌</option>
              <option value="tagStamina2">同标+2体力</option>
              <option value="tagSanity2">同标+2理智</option>
              <option value="dupSeat">同面板双席</option>
              <option value="cursorPlus1">游标+1</option>
              <option value="discardPlus1">舍弃+1体力</option>
            </select>
          </div>
          <div class="field"><label>标记兑现</label>
            <select id="df_has_tok_redeem">
              <option value="0">无</option>
              <option value="1">1:3 体力</option>
            </select>
          </div>
          <div class="field"><label>行动消耗</label>
            <select id="df_act_cost_type">
              <option value="">无行动</option>
              <option value="free">免费</option>
              <option value="opp1">1 机会</option>
              <option value="psy1">1 异能</option>
              <option value="psy2">2 异能</option>
              <option value="clue1">1 线索</option>
              <option value="san6">6 理智</option>
              <option value="bond10">10 羁绊</option>
              <option value="tok1">1 标记</option>
              <option value="tok2">2 标记</option>
              <option value="tok3">3 标记</option>
            </select>
          </div>
          <div class="field"><label>行动体力</label><input type="number" id="df_act_sta" value="0" min="0" max="15"></div>
          <div class="field"><label>行动异能</label><input type="number" id="df_act_psy" value="0" min="0" max="6"></div>
          <div class="field"><label>行动线索</label><input type="number" id="df_act_clue" value="0" min="0" max="6"></div>
          <div class="field"><label>行动理智</label><input type="number" id="df_act_san" value="0" min="0" max="20"></div>
          <div class="field"><label>行动羁绊</label><input type="number" id="df_act_bond" value="0" min="0" max="25"></div>
          <div class="field"><label>行动摸牌</label><input type="number" id="df_act_draw" value="0" min="0" max="3"></div>
          <div class="field"><label>行动看顶</label><input type="number" id="df_act_look" value="0" min="0" max="4"></div>
          <div class="field"><label>行动放标</label><input type="number" id="df_act_tok" value="0" min="0" max="4"></div>
        </div>

        <div class="box-title" style="margin-top:14px;"><span>终局与台词</span></div>
        <div class="form-grid">
          <div class="field"><label>固定因果力</label><input type="number" id="df_vp_fixed" value="0" min="-2" max="10"></div>
          <div class="field"><label>动态维度</label>
            <select id="df_vp_dyn_type">
              <option value="">无</option>
              <option value="perTag">按标志</option>
              <option value="perBond">按羁绊</option>
              <option value="perSanity">按理智</option>
              <option value="perSettledEvent">按事件</option>
              <option value="perAllAutonomySeats">按外围席位</option>
              <option value="perSelfToken">按本牌标记</option>
            </select>
          </div>
          <div class="field"><label>计分标志</label><select id="df_vp_tag"><option value="truth">真相</option></select></div>
          <div class="field"><label>分母</label><input type="number" id="df_vp_div" value="2" min="1" max="25"></div>
        </div>
        <div class="field" style="margin-top:8px;">
          <label>台词</label>
          <textarea id="df_quote" rows="2"></textarea>
        </div>
        <div style="display:flex;gap:8px;margin-top:12px;">
          <button class="btn btn-primary" id="addBasketBtn">加入暂存篮</button>
          <button class="btn" id="copySingleJsonBtn">复制 JSON</button>
        </div>
      </div>

      <div>
        <div class="box" id="liveDraftEvalBox"></div>
        <div class="box" id="basketBox"></div>
      </div>
    </div>
  </section>
</div>

<div class="drawer-mask" id="cardDrawer">
  <div class="drawer" id="cardDrawerBody"></div>
</div>

<script src="../godot/data/game_data_live.js"></script>
<script>
const ROUTE_DEFS = __ROUTE_DEFS_JSON__;
const CARD_META_HINTS = __CARD_META_JSON__;
const BASELINE_V240 = __BASELINE_V240_JSON__;
const EMBEDDED_UI_BUNDLE = __SYNTH_UI_BUNDLE_JSON__;
const EMBEDDED_FALLBACK_DATA = __FALLBACK_GAME_DATA_JSON__;

const DEFAULT_MODEL = {
  buyCost: 3.0, psyVal: 1.85, trustVal: 2.75, oppVal: 2.80, clueVal: 2.70, hazardVal: 2.25,
  drawVal: 4.70, lookBase: 5.30, sanGainVal: 0.55, sanSpendCost: 0.55, bondGainVal: 0.44,
  bondLoseCost: 0.22, vpVal: 5.00, lightMapVal: 13.50, authVal: 12.00, chaosVal: 10.20,
  freeSeatVal: 14.00, autoLimitVal: 10.50, nightsBase: 4.60, zeroBondMode: false
};

let MODEL = Object.assign({}, DEFAULT_MODEL);
let ACTIVE_POOL = "s1";
let ROUTE_VIEW_MODE = "route";
let SELECTED_ROUTE_ID = "truth";
let SELECTED_TAG_ID = "truth";
let INCLUDE_CROSS = false;
let GLOBAL_SEARCH_QUERY = "";
let ONLY_CHANGED_CARDS = false;
let TBL_SELECTED_TAGS = new Set();
let DRAFT_BASKET = [];
let CURRENT_DRAWER_CODE = "";

try {
  const saved = localStorage.getItem("whiteroom_draft_basket_v24");
  if (saved) DRAFT_BASKET = JSON.parse(saved);
} catch (e) {}

const S1_EPISODES = new Set(["Episode-01","Episode-02","Episode-03","Episode-04","Episode-05","Episode-06"]);
const PACK_SHORT = {
  "Episode-01": "EP01", "Episode-02": "EP02", "Episode-03": "EP03",
  "Episode-04": "EP04", "Episode-05": "EP05", "Episode-06": "EP06",
  "S2-穹窿": "穹窿", "OLD-忘川": "忘川", "EX-番外": "番外", "DRAFT-旧稿": "旧稿"
};

let DB = null;
let TAG_LABELS = {};
let ATTR_LABELS = {};
let RES_LABELS = {};

function escapeHtml(s) {
  return String(s || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

function highlightMatch(text, q) {
  const clean = escapeHtml(text);
  if (!q) return clean;
  const esc = q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  try {
    return clean.replace(new RegExp("(" + esc + ")", "ig"), '<mark class="hl">$1</mark>');
  } catch (e) {
    return clean;
  }
}

// 单一真源文案读取（由 card_text_synthesizer.py 统一合成校验并写入 game_data.json 与 UI_BUNDLE）
function stripLeadingPrefix(txt, prefixes) {
  let s = String(txt || "").trim();
  for (const p of prefixes) {
    if (s.startsWith(p)) s = s.slice(p.length).trim();
  }
  return s;
}

function getActiveUiBundle() {
  return window.__WHITEROOM_LIVE_UI_BUNDLE__ || EMBEDDED_UI_BUNDLE || { cards: {}, roles: {}, talents: {}, outsideRewards: {} };
}

function extractCardCleanUi(card) {
  const ut = (card && card.uiText && typeof card.uiText === "object") ? card.uiText : null;
  if (ut) {
    return {
      reqText: stripLeadingPrefix(ut.reqText, ["条件："]),
      immediateText: stripLeadingPrefix(ut.immediateText, ["打出："]),
      passiveText: stripLeadingPrefix(ut.passiveText, ["被动："]),
      actionText: stripLeadingPrefix(ut.blueActionText, ["行动：", "行动（每日1次）："]),
      redeemText: stripLeadingPrefix(ut.redeemText, ["兑现："]),
      vpText: stripLeadingPrefix(ut.vpText, ["终局："])
    };
  }
  const bundle = getActiveUiBundle();
  if (card && card.code && bundle.cards && bundle.cards[card.code]) {
    return bundle.cards[card.code];
  }
  return { reqText: "", immediateText: "", passiveText: "", actionText: "", redeemText: "", vpText: "" };
}

function formatOutsideNodeReward(on) {
  const bundle = getActiveUiBundle();
  if (on && on.id && bundle.outsideRewards && bundle.outsideRewards[on.id]) {
    return bundle.outsideRewards[on.id];
  }
  const parts = [`+${(on && on.vp) || 0} 因果力`];
  const rw = (on && on.reward) || {};
  for (const [rk, rv] of Object.entries(rw.resourcesGain || {})) {
    if (rv > 0) parts.push(`获得 ${rv} ${RES_LABELS[rk] || rk}`);
  }
  if (rw.sanityGain) parts.push(`回复 ${rw.sanityGain} 理智`);
  if (rw.bondGain) parts.push(`提升 ${rw.bondGain} 羁绊`);
  return parts.join(" · ");
}

function classifyCardDynamic(card) {
  const hint = CARD_META_HINTS[card.code];
  const tags = card.tags || [];
  const imm = card.immediateEffect || {};
  const pas = card.passive || {};
  const act = card.blueAction || {};
  const vp = card.vp || {};
  const req = card.requirements || {};

  let primaryRoute = "";
  const isBondScorer = Boolean(vp.perBond || (vp.perTag && (vp.perTag.tag === "bond" || vp.perTag === "bond")));
  if (imm.bondLose || act.bondLose) primaryRoute = "bond_spend";
  else if (isBondScorer || (imm.bondGain && imm.bondGain >= 15) || (act.bondGain && act.bondGain >= 8 && !card.hasItemTokens) || req.maxBond !== undefined || (req.minBond && req.minBond >= 25)) primaryRoute = "bond_high";
  else if ((imm.sanitySpend || act.sanitySpend || req.maxSanity !== undefined) && !card.hasItemTokens) primaryRoute = "sanity_spend";
  else if (imm.sanityGain || act.sanityGain || vp.perSanity || (req.minSanity && req.minSanity >= 70 && !imm.sanitySpend)) primaryRoute = "sanity_high";
  else if ((card.hasItemTokens && !card.isAutoDrawCounter) || imm.addAnyItemTokens || (pas.tagDiscounts && pas.tagDiscounts.item) || pas.dailyFirstItemRedeemBonus || pas.onAnyItemTokenGained) primaryRoute = "item";
  else if (hint && hint.primaryRoute && !["bond_spend", "sanity_spend"].includes(hint.primaryRoute)) primaryRoute = hint.primaryRoute;

  if (!primaryRoute) {
    if (tags.includes("truth")) primaryRoute = "truth";
    else if (tags.includes("item") || card.hasItemTokens) primaryRoute = "item";
    else if (tags.includes("psy")) primaryRoute = "psy";
    else if (tags.includes("trust")) primaryRoute = "trust";
    else if (tags.includes("bond")) primaryRoute = "bond_high";
    else if (tags.includes("sanity")) primaryRoute = "sanity_high";
    else if (tags.includes("outside") || tags.includes("freedom")) primaryRoute = "outside_freedom";
    else if (tags.includes("place") || tags.includes("clue")) primaryRoute = "place_clue";
    else primaryRoute = "scheme_event";
  }

  const hasDynVp = Boolean(vp.perTag || vp.perBond || vp.perSanity || vp.perSettledEvent || vp.perAllAutonomySeats || vp.perSelfToken);
  let routeTier = hint ? hint.routeTier : "";
  if (!routeTier) {
    if (hasDynVp || (vp.fixed || 0) >= 4) routeTier = "finisher";
    else if (card.type === "blue") routeTier = "engine";
    else if (Object.keys(req).length > 0 || card.cost >= 13) routeTier = "mid";
    else routeTier = "base";
  }
  if (card.type === "blue" && !hasDynVp && routeTier === "mid") routeTier = "engine";

  const chapterMap = {};
  for (const ch of (DB.memoryChapters || [])) chapterMap[ch.key] = ch.title;
  const packShort = card.pack === "base" ? "基础包" : (PACK_SHORT[card.storyEpisode] || card.storyEpisode || "扩展");
  const fullSubCat = card.pack === "base" ? "通用基础牌包" : (chapterMap[card.storyEpisode] || card.storyEpisode || "记忆牌包");
  const scene = (hint && hint.origin && hint.origin.scene) || fullSubCat;

  return {
    primaryRoute,
    routeTier,
    packShort,
    origin: { subCategory: fullSubCat, scene }
  };
}

function computeCardDiffVsBaseline(card) {
  const old = BASELINE_V240[card.code];
  if (!old) return { kind: "added", shortTag: "新", oldName: "", oldSummary: "" };
  const cmpKeys = ["name", "type", "cost", "tags", "requirements", "immediateEffect", "passive", "blueAction", "tokenRedeem", "vp"];
  const changedKeys = cmpKeys.filter(k => JSON.stringify(old[k] || (Array.isArray(card[k]) ? [] : {})) !== JSON.stringify(card[k] || (Array.isArray(old[k]) ? [] : {})));
  if (changedKeys.length === 0) return { kind: "unchanged", shortTag: "", oldName: old.name, oldSummary: "" };
  return {
    kind: "reworked",
    shortTag: "改",
    oldName: old.name !== card.name ? old.name : "",
    oldFullName: old.name,
    oldSummary: old.oldSummary || ""
  };
}

function ingestGameData(rawDb) {
  DB = JSON.parse(JSON.stringify(rawDb));
  TAG_LABELS = DB.labels.tags;
  ATTR_LABELS = DB.labels.attributes;
  RES_LABELS = DB.labels.resources;
  const bundle = getActiveUiBundle();

  for (const c of DB.cards) {
    c.cleanUi = extractCardCleanUi(c);
    const cls = classifyCardDynamic(c);
    c.primaryRoute = cls.primaryRoute;
    c.routeTier = cls.routeTier;
    c.packShort = cls.packShort;
    c.origin = cls.origin;
    c.diffInfo = computeCardDiffVsBaseline(c);
  }
  for (const r of DB.roles) {
    const rUi = r.uiText || {};
    r.cleanSkill = stripLeadingPrefix(rUi.passiveText || rUi.actionText || "", ["被动：", "行动："]) || (bundle.roles && bundle.roles[r.code]) || "";
  }
  for (const t of DB.talents) {
    t.cleanEffect = (t.uiText && t.uiText.effectText) || (bundle.talents && bundle.talents[t.code]) || "";
  }

  DB.routes = ROUTE_DEFS.map(rd => {
    const rCopy = JSON.parse(JSON.stringify(rd));
    rCopy.tiers = { base: [], engine: [], mid: [], finisher: [] };
    return rCopy;
  });
  const routeMap = new Map(DB.routes.map(r => [r.id, r]));
  for (const c of DB.cards) {
    const targetRoute = routeMap.get(c.primaryRoute) || DB.routes[0];
    (targetRoute.tiers[c.routeTier] || targetRoute.tiers.base).push(c.code);
  }

  const allCnt = DB.cards.length;
  const baseCnt = DB.cards.filter(c => c.pack === "base").length;
  const s1Cnt = DB.cards.filter(c => c.pack === "base" || S1_EPISODES.has(c.storyEpisode)).length;
  const chgCnt = DB.cards.filter(c => c.diffInfo && c.diffInfo.kind !== "unchanged").length;

  document.title = `白屋 · 卡牌策划台 v${DB.version}`;
  document.getElementById("verChip").textContent = `v${DB.version}`;
  document.getElementById("poolBtnS1").textContent = `标准 ${s1Cnt}`;
  document.getElementById("poolBtnAll").textContent = `全池 ${allCnt}`;
  document.getElementById("poolBtnBase").textContent = `基础 ${baseCnt}`;
  document.getElementById("onlyChangedToggleBtn").textContent = `近期改动 ${chgCnt}`;

  initTableFilters();
  initModelInputs();
  initDesignerForm();
  renderBoardTab();
  refreshAllViews();
}

function isCardInPool(card, poolKey) {
  if (poolKey === "all") return true;
  if (poolKey === "base") return card.pack === "base";
  if (poolKey === "s1") return card.pack === "base" || S1_EPISODES.has(card.storyEpisode);
  return true;
}

function getPoolCards(poolKey = ACTIVE_POOL) {
  return DB.cards.filter(c => isCardInPool(c, poolKey));
}

function matchesGlobalFilter(card, queryStr = GLOBAL_SEARCH_QUERY, onlyChanged = ONLY_CHANGED_CARDS) {
  if (onlyChanged && (!card.diffInfo || card.diffInfo.kind === "unchanged")) return false;
  if (!queryStr) return true;
  const q = queryStr.toLowerCase();
  const tagWords = (card.tags || []).map(t => `${t} ${TAG_LABELS[t] || ""}`).join(" ");
  const hay = [
    card.code, card.name,
    card.diffInfo ? card.diffInfo.oldName : "",
    tagWords,
    card.cleanUi.reqText, card.cleanUi.immediateText, card.cleanUi.passiveText,
    card.cleanUi.actionText, card.cleanUi.redeemText, card.cleanUi.vpText,
    card.memoryQuote, card.packShort
  ].join(" ").toLowerCase();
  return hay.includes(q);
}

// 精算评估（与 verify_balance.py 同步）
const AWARD_TRACKED_TAGS = new Set(["bond", "truth", "sanity", "freedom", "item", "outside"]);

function getCardGateTier(card) {
  const req = card.requirements || {};
  const imm = card.immediateEffect || {};
  const vp = card.vp || {};
  const hasDynVp = Boolean(vp.perTag || vp.perBond || vp.perSanity || vp.perSettledEvent || vp.perAllAutonomySeats || vp.perSelfToken);
  const tagReq = req.minTruth || (req.minTag ? req.minTag.count : 0) || 0;
  const highSan = req.minSanity && req.minSanity >= 75 && !imm.sanitySpend;
  const highChaos = req.minChaos && req.minChaos >= 7;
  const highBond = req.minBond && req.minBond >= 50;
  if (tagReq >= 5 || highSan || highChaos || highBond) {
    return hasDynVp
      ? { tier: 4, name: "高门槛动态核", band: [1.80, 3.15], targetRatio: 2.15 }
      : { tier: 3, name: "高门槛突破牌", band: [1.50, 2.48], targetRatio: 1.82 };
  }
  if (Object.keys(req).length > 0 || imm.sanitySpend || imm.resourcesSpend) {
    return { tier: 2, name: "条件或消耗牌", band: [1.22, 2.38], targetRatio: 1.54 };
  }
  return { tier: 1, name: "无门槛牌", band: [1.18, 2.30], targetRatio: 1.38 };
}

function poolUnionProb(tags) {
  const pool = DB ? getPoolCards(ACTIVE_POOL) : [];
  if (!tags || !tags.length || !pool.length) return 0;
  const tset = new Set(tags);
  let cnt = 0;
  for (const c of pool) {
    if ((c.tags || []).some(t => tset.has(t))) cnt++;
  }
  return cnt / pool.length;
}

function biasedPlayProb(p0, gamma = 1.55) {
  if (p0 <= 0) return 0;
  return (gamma * p0) / (1 + (gamma - 1) * p0);
}

function getGateHorizon(card, m = MODEL) {
  const req = card.requirements || {};
  const imm = card.immediateEffect || {};
  const tagReq = req.minTruth || (req.minTag ? req.minTag.count : 0) || 0;
  const highSan = (req.minSanity && !imm.sanitySpend) ? req.minSanity : 0;
  const highChaos = req.minChaos || 0;
  const minAuth = req.minAuthority || 0;
  const minBond = req.minBond || 0;
  const scale = m.nightsBase / 4.6;

  if (tagReq >= 7 || minBond >= 90) return { nights: Math.max(1.1, 1.4 * scale), actTurns: 2.1, remPlays: 12.5 * scale, entryDisc: 2.4, remLights: 1.8 * scale };
  if (tagReq >= 6 || highSan >= 78 || highChaos >= 7 || minBond >= 75) return { nights: Math.max(1.2, 1.7 * scale), actTurns: 2.4, remPlays: 15.0 * scale, entryDisc: 2.2, remLights: 2.3 * scale };
  if (tagReq >= 5 || highSan >= 75 || minBond >= 50) return { nights: Math.max(1.8, 2.3 * scale), actTurns: 2.9, remPlays: 19.5 * scale, entryDisc: 1.9, remLights: 3.2 * scale };
  if (tagReq >= 4 || highSan >= 72 || minAuth >= 3 || highChaos >= 5 || minBond >= 40) return { nights: Math.max(2.0, 2.8 * scale), actTurns: 3.2, remPlays: 24.0 * scale, entryDisc: 1.6, remLights: 4.2 * scale };
  if (req.maxBond !== undefined) return { nights: Math.max(2.4, 3.2 * scale), actTurns: 3.5, remPlays: 27.0 * scale, entryDisc: 1.2, remLights: 4.8 * scale };
  if (tagReq >= 3 || (req.minRoute || 0) >= 3 || (req.minOwnLitNodes || 0) >= 3) return { nights: Math.max(2.7, 3.5 * scale), actTurns: 3.7, remPlays: 29.0 * scale, entryDisc: 1.3, remLights: 5.2 * scale };
  if (tagReq >= 2 || highSan >= 70 || minAuth >= 2 || (req.minPersonRelations || 0) >= 1 || (req.minOwnLitNodes || 0) >= 2 || minBond >= 25) {
    return { nights: Math.max(2.9, 3.9 * scale), actTurns: 4.0, remPlays: 33.0 * scale, entryDisc: 1.0, remLights: 6.0 * scale };
  }
  return { nights: m.nightsBase, actTurns: 4.5, remPlays: 38.0 * scale, entryDisc: 0.7, remLights: 7.2 * scale };
}

function evaluateCard(card, m = MODEL) {
  const req = card.requirements || {};
  const imm = card.immediateEffect || {};
  const pas = card.passive || {};
  const act = card.blueAction || {};
  const red = card.tokenRedeem || {};
  const vp = card.vp || {};
  const gate = getCardGateTier(card);
  const hz = getGateHorizon(card, m);
  const nights = hz.nights;
  const actTurns = hz.actTurns;
  const remPlays = hz.remPlays;
  const entryDisc = hz.entryDisc || 0;
  const remLights = hz.remLights || 5.0;

  const costItems = [];
  const rawCost = card.cost || 0;
  const effPrintCost = Math.max(0, rawCost - ((card.type === "blue" && rawCost >= 6) ? entryDisc * 0.60 : 0));
  let totalCost = m.buyCost + effPrintCost;
  costItems.push({ label: "买牌留手", val: m.buyCost });
  costItems.push({ label: "有效打出费用", val: effPrintCost });

  const resPrice = { stamina: 1.0, psy: m.psyVal, trust: m.trustVal, opp: m.oppVal, clue: m.clueVal, hazard: m.hazardVal };
  for (const [rkS, rvS] of Object.entries(imm.resourcesSpend || {})) {
    if (rvS > 0) {
      const cS = rvS * (resPrice[rkS] || 1.0);
      totalCost += cS; costItems.push({ label: `消耗 ${rvS} ${RES_LABELS[rkS] || rkS}`, val: cS });
    }
  }
  if (imm.sanitySpend) {
    const c = imm.sanitySpend * m.sanSpendCost;
    totalCost += c; costItems.push({ label: `消耗 ${imm.sanitySpend} 理智`, val: c });
  }
  if (imm.bondLose) {
    const c = m.zeroBondMode ? 0 : Math.min(4.2, imm.bondLose * m.bondLoseCost);
    totalCost += c; costItems.push({ label: `扣减 ${imm.bondLose} 羁绊`, val: c });
  }

  const attrUnit = { physique: 1.0, compute: m.psyVal, charm: m.trustVal, freedom: m.oppVal * 0.85, perception: m.clueVal * 0.90, scheme: m.hazardVal * 0.92 };
  const atts = imm.attributes || {};
  for (const [k, v] of Object.entries(atts)) {
    if (v < 0) {
      const loss = Math.abs(v) * (attrUnit[k] || 1.0) * nights;
      totalCost += loss; costItems.push({ label: `降低 ${Math.abs(v)} ${ATTR_LABELS[k] || k}`, val: loss });
    }
  }

  const redeemSpt = red.staminaPerToken || 0;
  let selfTokVal = 2.35;
  if (vp.perSelfToken) selfTokVal = Math.max(redeemSpt, m.vpVal / vp.perSelfToken);
  else if (redeemSpt > 0) selfTokVal = redeemSpt + 0.45;
  const anyItemTokVal = 3.35;

  const outItems = [];
  let immVal = 0;
  for (const [rk, rv] of Object.entries(imm.resourcesGain || {})) {
    if (rv > 0) {
      const v = rv * (resPrice[rk] || 1.0);
      immVal += v; outItems.push({ cat: "即时", label: `获得 ${rv} ${RES_LABELS[rk] || rk}`, val: v });
    }
  }
  if (imm.sanityGain) { const v = imm.sanityGain * m.sanGainVal; immVal += v; outItems.push({ cat: "即时", label: `回复 ${imm.sanityGain} 理智`, val: v }); }
  if (imm.bondGain) { const v = imm.bondGain * m.bondGainVal; immVal += v; outItems.push({ cat: "即时", label: `提升 ${imm.bondGain} 羁绊`, val: v }); }
  if (imm.drawCards) { const v = imm.drawCards * m.drawVal; immVal += v; outItems.push({ cat: "牌流", label: `摸 ${imm.drawCards} 张牌`, val: v }); }
  if (imm.lookTopPickOne) { const v = m.lookBase + Math.max(0, imm.lookTopPickOne - 2) * 0.5; immVal += v; outItems.push({ cat: "牌流", label: `看顶 ${imm.lookTopPickOne} 选 1 免费拿`, val: v }); }
  if (imm.salvageFromDiscard) { const v = m.lookBase + 0.2 * imm.salvageFromDiscard; immVal += v; outItems.push({ cat: "牌流", label: `弃牌堆翻 ${imm.salvageFromDiscard} 选 1`, val: v }); }
  if (imm.expValue) { const v = imm.expValue * (1.0 * nights + m.vpVal); immVal += v; outItems.push({ cat: "进度", label: `实验价值 +${imm.expValue}`, val: v }); }
  if (imm.lightMapNodes) { const v = imm.lightMapNodes * m.lightMapVal; immVal += v; outItems.push({ cat: "进度", label: `点亮地图节点 ×${imm.lightMapNodes}`, val: v }); }
  if (imm.advanceAuthority) { const v = imm.advanceAuthority * m.authVal; immVal += v; outItems.push({ cat: "进度", label: `权限 +${imm.advanceAuthority}`, val: v }); }
  if (imm.advanceChaos) { const v = imm.advanceChaos * m.chaosVal; immVal += v; outItems.push({ cat: "进度", label: `混乱 +${imm.advanceChaos}`, val: v }); }
  if (imm.extraAutonomyLimit) { const v = imm.extraAutonomyLimit * m.autoLimitVal; immVal += v; outItems.push({ cat: "外围", label: `自主行动上限 +${imm.extraAutonomyLimit}`, val: v }); }
  if (imm.freeRelationCategory) { immVal += m.freeSeatVal; outItems.push({ cat: "外围", label: "免费放置外围常驻标记", val: m.freeSeatVal }); }
  if (imm.settleOwnAutonomyBonus) { immVal += 15.5; outItems.push({ cat: "外围", label: "立即结算名下常驻收获", val: 15.5 }); }
  if (imm.burstResource) {
    const br = imm.burstResource;
    const brk = br.resource || "hazard";
    const estU = brk === "opp" ? 2.8 : 3.6;
    const c = estU * ((resPrice[brk] || 2.25) * 0.72);
    const v = estU * (br.staminaPerUnit || 4);
    totalCost += c; costItems.push({ label: `消耗当前全部${RES_LABELS[brk] || brk}`, val: c });
    immVal += v; outItems.push({ cat: "即时", label: `清空库存每点换 ${br.staminaPerUnit || 4} 体力`, val: v });
  }

  const pureActionFuel = Boolean(card.hasItemTokens && !card.isAutoDrawCounter && !(red && red.minTokens) && !vp.perSelfToken && act.spendSelfTokens);
  if (imm.addSelfTokens && !pureActionFuel) {
    let autoK = pas.autoDrawPerTokens || 2;
    for (const tr0 of (pas.onPlayTagTriggers || [])) if (tr0.autoDrawPerTokens) autoK = tr0.autoDrawPerTokens;
    if (pas.onLightMapNode && pas.onLightMapNode.autoDrawPerTokens) autoK = pas.onLightMapNode.autoDrawPerTokens;
    const v = card.isAutoDrawCounter ? (imm.addSelfTokens / autoK) * m.drawVal : imm.addSelfTokens * selfTokVal;
    immVal += v; outItems.push({ cat: "标记", label: `预置 ${imm.addSelfTokens} 枚本牌标记`, val: v });
  }
  if (imm.addAnyItemTokens) { const v = imm.addAnyItemTokens * anyItemTokVal; immVal += v; outItems.push({ cat: "标记", label: `任选物品牌 +${imm.addAnyItemTokens} 标`, val: v }); }
  if (imm.scaledGain) {
    const sg = imm.scaledGain;
    let v = 0;
    if (sg.attribute) {
      v = Math.min(sg.maxFactor || 6, 4.5) * (sg.amount || 1) * (attrUnit[sg.attribute] || 1.0) * nights;
    } else {
      const tr = sg.resource || "stamina";
      const unitP = tr === "sanity" ? m.sanGainVal : (tr === "bond" ? m.bondGainVal : (resPrice[tr] || 1.0));
      let estF = Math.min(sg.maxFactor || 8, 3.6);
      if (sg.perOwnLitNodes || sg.perSettledEvent) estF = Math.min(sg.maxFactor || 8, 5.4);
      else if (sg.perAllAutonomySeats) estF = Math.min(sg.maxFactor || 8, 5.0);
      else if (sg.perOwnAutonomySeats) estF = Math.min(sg.maxFactor || 6, 4.2);
      else if (sg.perTag) estF = Math.min(sg.maxFactor || 8, 4.6);
      v = estF * (sg.amount || 2) * unitP * 0.80;
    }
    immVal += v; outItems.push({ cat: "倍率", label: "按场上规模即时收益", val: v });
  }

  let attrVal = 0;
  for (const [k, v] of Object.entries(atts)) {
    if (v > 0) {
      const av = v * (attrUnit[k] || 1.0) * nights;
      attrVal += av; outItems.push({ cat: "属性", label: `${ATTR_LABELS[k] || k} +${v} × ${nights.toFixed(1)}晚`, val: av });
    }
  }

  let pasVal = 0;
  const discEff = 0.72;
  if (pas.globalCardDiscount) {
    const effCnt = remPlays * 0.76;
    const v = pas.globalCardDiscount * effCnt;
    pasVal += v; outItems.push({ cat: "常驻", label: `全牌 -${pas.globalCardDiscount} 费 × ${effCnt.toFixed(1)}张`, val: v });
  }
  if (pas.tagDiscounts) {
    for (const [tk, tv] of Object.entries(pas.tagDiscounts)) {
      const pe = biasedPlayProb(poolUnionProb([tk]));
      const hits = remPlays * pe;
      const v = tv * hits * discEff;
      pasVal += v; outItems.push({ cat: "常驻", label: `${TAG_LABELS[tk] || tk}牌 -${tv} 费 × ${hits.toFixed(1)}张`, val: v });
    }
  }
  if (pas.anyTagDiscounts) {
    for (const it of pas.anyTagDiscounts) {
      const pe = biasedPlayProb(poolUnionProb(it.tags || []));
      const hits = remPlays * pe;
      const v = (it.amount || 2) * hits * discEff;
      const tns = (it.tags || []).map(t => TAG_LABELS[t] || t).join("/");
      pasVal += v; outItems.push({ cat: "常驻", label: `${tns}牌 -${it.amount} 费 × ${hits.toFixed(1)}张`, val: v });
    }
  }
  if (pas.psyRateBonus) { const v = (2.5 * nights) * pas.psyRateBonus; pasVal += v; outItems.push({ cat: "常驻", label: `异能抵扣效率 +${pas.psyRateBonus}`, val: v }); }
  if (pas.trustRateBonus) { const v = (2.4 * nights) * pas.trustRateBonus; pasVal += v; outItems.push({ cat: "常驻", label: `信任抵扣效率 +${pas.trustRateBonus}`, val: v }); }
  if (pas.autonomyCursorBonus) { const v = 2.6 * actTurns; pasVal += v; outItems.push({ cat: "常驻", label: "访问面板游标 +1", val: v }); }
  if (pas.extraAutonomyLimit) { const v = 2.4 * actTurns * pas.extraAutonomyLimit; pasVal += v; outItems.push({ cat: "常驻", label: `自主行动上限 +${pas.extraAutonomyLimit}`, val: v }); }
  if (pas.allowDuplicateAutonomySeat) { pasVal += 7.0; outItems.push({ cat: "常驻", label: "同面板可放第 2 席", val: 7.0 }); }
  if (pas.discardStaminaBonus) { const v = 1.3 * actTurns * pas.discardStaminaBonus; pasVal += v; outItems.push({ cat: "常驻", label: "舍弃手牌额外体力", val: v }); }
  if (pas.onTrustTalkReward) {
    let unitTr = 0; for (const [rk, rv] of Object.entries(pas.onTrustTalkReward)) if (resPrice[rk]) unitTr += rv * resPrice[rk];
    const v = (0.95 * actTurns) * unitTr; pasVal += v; outItems.push({ cat: "常驻", label: "信任交谈回馈", val: v });
  }
  if (pas.onLightMapNode) {
    const lm = pas.onLightMapNode;
    const evCnt = remLights + (lm.includeOutside ? 1.2 : 0.0);
    const autoLm = lm.autoDrawPerTokens || pas.autoDrawPerTokens || 0;
    let v = evCnt * (lm.staminaGain || 0);
    if (lm.addSelfTokens && autoLm) v = evCnt * ((lm.staminaGain || 0) + (lm.addSelfTokens / autoLm) * m.drawVal);
    else if (lm.addSelfTokens) v = evCnt * ((lm.staminaGain || 0) + lm.addSelfTokens * (pureActionFuel ? 0 : selfTokVal));
    pasVal += v; outItems.push({ cat: "常驻", label: "点亮节点被动触发", val: v });
  }
  if (pas.onAnyItemTokenGained) {
    let u = 0; for (const [rk, rv] of Object.entries(pas.onAnyItemTokenGained)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = (2.8 * actTurns) * u; pasVal += v; outItems.push({ cat: "常驻", label: "物品牌获标联动", val: v });
  }
  if (pas.dailyFirstItemRedeemBonus) {
    const v = (1.25 * actTurns) * pas.dailyFirstItemRedeemBonus;
    pasVal += v; outItems.push({ cat: "常驻", label: `每张物品牌每日首次兑现 +${pas.dailyFirstItemRedeemBonus} 体力`, val: v });
  }
  if (pas.onBuildAutonomySeat) {
    const bsp = pas.onBuildAutonomySeat, rgp = bsp.resourcesGain || bsp;
    let u = (bsp.drawCards || 0) * m.drawVal;
    for (const [rk, rv] of Object.entries(rgp)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = 3.0 * u; pasVal += v; outItems.push({ cat: "常驻", label: "放常驻标记回馈", val: v });
  }
  if (pas.onPersonPanelTalk) {
    const rgp = pas.onPersonPanelTalk.resourcesGain || pas.onPersonPanelTalk;
    let u = 0; for (const [rk, rv] of Object.entries(rgp)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = (1.10 * actTurns) * u; pasVal += v; outItems.push({ cat: "常驻", label: "话事人交谈回馈", val: v });
  }
  if (pas.onPersonPanelContact) {
    const rgp = pas.onPersonPanelContact.resourcesGain || pas.onPersonPanelContact;
    let u = 0; for (const [rk, rv] of Object.entries(rgp)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = (1.35 * actTurns) * u; pasVal += v; outItems.push({ cat: "常驻", label: "结交与交谈回馈", val: v });
  }
  if (pas.nightHighSanityBonus) {
    const nb = pas.nightHighSanityBonus;
    const v = ((nb.staminaGain || 0) + (nb.bondGain || 0) * m.bondGainVal) * nights;
    pasVal += v; outItems.push({ cat: "常驻", label: "夜间高理智回馈", val: v });
  }
  if (pas.onPlayMinCostDraw) {
    const pool = DB ? getPoolCards(ACTIVE_POOL) : [];
    const minC = pas.onPlayMinCostDraw.minBaseCost || 16;
    const pHi = pool.length ? (pool.filter(c => c.cost >= minC).length / pool.length) : 0.13;
    const hitsHi = remPlays * biasedPlayProb(pHi, 1.45);
    const v = hitsHi * (pas.onPlayMinCostDraw.drawCards || 1) * m.drawVal;
    pasVal += v; outItems.push({ cat: "常驻", label: `高费牌摸牌 × ${hitsHi.toFixed(1)}次`, val: v });
  }

  let trigFuelTokens = 0;
  for (const tr of (pas.onPlayTagTriggers || [])) {
    const p0 = poolUnionProb(tr.tags || []);
    const pe = biasedPlayProb(p0);
    const hits = remPlays * pe;
    const autoK = tr.autoDrawPerTokens || pas.autoDrawPerTokens || 0;
    if (autoK) {
      const loopM = 1.0 / Math.max(0.5, 1.0 - (0.78 * p0) / autoK);
      const totHits = hits * loopM;
      const draws = (totHits * (tr.addSelfTokens || 1)) / autoK;
      const v = draws * m.drawVal;
      pasVal += v; outItems.push({ cat: "常驻", label: `期望触发 ${totHits.toFixed(1)} 次 → 摸 ${draws.toFixed(2)} 张牌`, val: v });
    } else if (tr.addSelfTokens) {
      if (pureActionFuel) {
        trigFuelTokens += hits * tr.addSelfTokens;
      } else {
        const v = hits * tr.addSelfTokens * selfTokVal;
        pasVal += v; outItems.push({ cat: "常驻", label: `期望触发 ${hits.toFixed(1)} 次叠标`, val: v });
      }
    }
    if (tr.autoChargeItemToken) {
      const v = hits * tr.autoChargeItemToken * anyItemTokVal * 0.85;
      pasVal += v; outItems.push({ cat: "常驻", label: `期望触发 ${hits.toFixed(1)} 次器物充能`, val: v });
    }
    if (tr.sanityGain) {
      const v = hits * tr.sanityGain * m.sanGainVal * 0.72;
      pasVal += v; outItems.push({ cat: "常驻", label: `期望触发 ${hits.toFixed(1)} 次回理智`, val: v });
    }
    if (tr.reward) {
      const rw = tr.reward;
      const s = (rw.stamina || 0) + (rw.bond || 0) * m.bondGainVal + (rw.sanity || 0) * m.sanGainVal * 0.72 + (rw.clue || 0) * m.clueVal + (rw.hazard || 0) * m.hazardVal + (rw.psy || 0) * m.psyVal + (rw.trust || 0) * m.trustVal + (rw.opp || 0) * m.oppVal;
      const loopM = autoK ? (1.0 / Math.max(0.5, 1.0 - (0.78 * p0) / autoK)) : 1.0;
      const effHits = hits * loopM;
      const v = effHits * s;
      pasVal += v; outItems.push({ cat: "常驻", label: `期望触发 ${effHits.toFixed(1)} 次资源回馈`, val: v });
    }
  }
  if (pas.addSelfTokenOnVisitPanels && !pureActionFuel) {
    const v = (1.10 * actTurns) * selfTokVal;
    pasVal += v; outItems.push({ cat: "常驻", label: "访问面板叠标", val: v });
  }

  let actVal = 0;
  if (Object.keys(act).length > 0) {
    if (act.burstResource) {
      actVal += 10.5; outItems.push({ cat: "行动", label: "批量隐患转化", val: 10.5 });
    } else {
      let spend = 0;
      for (const [rk, rv] of Object.entries(act.resourcesSpend || {})) spend += rv * (resPrice[rk] || 1.0);
      if (act.sanitySpend) spend += act.sanitySpend * m.sanSpendCost;
      if (act.bondLose) spend += m.zeroBondMode ? 0 : Math.min(2.2, act.bondLose * m.bondLoseCost);
      if (act.spendSelfTokens && !pureActionFuel) spend += act.spendSelfTokens * Math.max(1.8, redeemSpt);

      const evalSub = (ef, isBr) => {
        let g = 0;
        for (const [rk, rv] of Object.entries(ef.resourcesGain || {})) g += rv * (resPrice[rk] || 1.0);
        if (isBr) {
          for (const [rk, rv] of Object.entries(ef.resourcesSpend || {})) g -= rv * (resPrice[rk] || 1.0);
          if (ef.sanitySpend) g -= ef.sanitySpend * m.sanSpendCost;
          if (ef.spendSelfTokens) g -= ef.spendSelfTokens * Math.max(1.8, redeemSpt);
        }
        if (ef.sanityGain) g += ef.sanityGain * m.sanGainVal;
        if (ef.bondGain) g += ef.bondGain * m.bondGainVal;
        if (ef.drawCards) g += ef.drawCards * m.drawVal;
        if (ef.lookTopPickOne) g += m.lookBase + Math.max(0, ef.lookTopPickOne - 2) * 0.5;
        if (ef.advanceAuthority) g += ef.advanceAuthority * m.authVal;
        if (ef.advanceChaos) g += ef.advanceChaos * m.chaosVal;
        if (ef.lightMapNodes) g += ef.lightMapNodes * m.lightMapVal;
        if (ef.addSelfTokens) g += ef.addSelfTokens * selfTokVal;
        if (ef.addAnyItemTokens) g += ef.addAnyItemTokens * anyItemTokVal;
        if (ef.scaledGain) g += Math.min(ef.scaledGain.maxFactor || 6, 3.8) * (ef.scaledGain.amount || 2) * (resPrice[ef.scaledGain.resource || "stamina"] || 1.0);
        return g;
      };

      let gain = evalSub(act, false);
      if (act.chooseOne && act.chooseOne.length > 0) {
        let best = 0;
        for (const ch of act.chooseOne) { const gv = evalSub(ch.effect || {}, true); if (gv > best) best = gv; }
        gain = best + 0.45;
      }
      let effTurns = actTurns;
      if (pureActionFuel) {
        const sup = (imm.addSelfTokens || 0) + trigFuelTokens + (pas.addSelfTokenOnVisitPanels ? 1.20 * actTurns : 0) + ((pas.onLightMapNode && pas.onLightMapNode.addSelfTokens) ? remLights : 0);
        effTurns = Math.min(actTurns, (sup / act.spendSelfTokens) * 0.88);
      } else if (spend >= 5.0) {
        effTurns = Math.min(actTurns, 2.2);
      }
      const net = Math.max(0, gain - spend);
      const v = net * effTurns;
      actVal += v; outItems.push({ cat: "行动", label: `单次净值 ${net.toFixed(1)} × ${effTurns.toFixed(1)} 次`, val: v });
    }
  }

  const tags = card.tags || [];
  let nonSelfVpNorm = vp.fixed || 0, nonSelfVpHigh = vp.fixed || 0;
  if (vp.perTag) {
    const ptTag = typeof vp.perTag === "object" ? vp.perTag.tag : vp.perTag;
    const div = (typeof vp.perTag === "object" ? vp.perTag.per : vp.multiplier) || 2;
    const mult = vp.multiplier || 1;
    const narrow = new Set(["trust","sanity","clue","freedom"]);
    const selfSameCnt = card.type !== "red" ? tags.filter(t => t === ptTag).length : 0;
    const baseNorm = narrow.has(ptTag) ? 8 : 10;
    const baseHigh = narrow.has(ptTag) ? 12 : 16;
    nonSelfVpNorm += Math.floor((baseNorm + selfSameCnt) / div) * mult;
    nonSelfVpHigh += Math.floor((baseHigh + selfSameCnt) / div) * mult;
  }
  if (vp.perBond) {
    const estBond = ((req.minBond || 0) >= 45 || ((req.minTag && req.minTag.count) || 0) >= 4) ? 86 : 60;
    nonSelfVpNorm += Math.floor(estBond / vp.perBond) * (vp.multiplier || 1);
    nonSelfVpHigh += Math.floor(100 / vp.perBond) * (vp.multiplier || 1);
  }
  if (vp.perSanity) { nonSelfVpNorm += Math.floor(84 / vp.perSanity) * (vp.multiplier || 1); nonSelfVpHigh += Math.floor(96 / vp.perSanity) * (vp.multiplier || 1); }
  if (vp.perSettledEvent) { nonSelfVpNorm += Math.floor(11 / vp.perSettledEvent) * (vp.multiplier || 1); nonSelfVpHigh += Math.floor(16 / vp.perSettledEvent) * (vp.multiplier || 1); }
  if (vp.perAllAutonomySeats) { nonSelfVpNorm += Math.floor(8 / vp.perAllAutonomySeats) * (vp.multiplier || 1); nonSelfVpHigh += Math.floor(14 / vp.perAllAutonomySeats) * (vp.multiplier || 1); }

  let vpNormPts = nonSelfVpNorm, vpHighPts = nonSelfVpHigh;
  let extNormSE = 0, extHighSE = 0;
  if (vp.perSelfToken) {
    const extNorm = card.hasItemTokens ? 2.6 : 0, extHigh = card.hasItemTokens ? 5.5 : 0;
    const totNorm = (imm.addSelfTokens || 0) + Math.round((act.addSelfTokens || 0) * actTurns) + extNorm;
    const totHigh = (imm.addSelfTokens || 0) + Math.round((act.addSelfTokens || 0) * (actTurns + 1.5)) + extHigh;
    extNormSE = (extNorm / vp.perSelfToken) * m.vpVal;
    extHighSE = extNormSE + ((totHigh - totNorm) / vp.perSelfToken) * m.vpVal;
    vpNormPts += Math.floor(totNorm / vp.perSelfToken) * (vp.multiplier || 1);
    vpHighPts += Math.floor(totHigh / vp.perSelfToken) * (vp.multiplier || 1);
  }
  const vpValNorm = nonSelfVpNorm * m.vpVal + extNormSE;
  const vpValHigh = nonSelfVpHigh * m.vpVal + extHighSE;
  if (vpValNorm !== 0 || vpNormPts !== 0) outItems.push({ cat: "终局", label: `${vpNormPts} ～ ${vpHighPts} 因果力`, val: vpValNorm });

  let tagVal = 0;
  if (card.type !== "red") {
    const tagFreq = {};
    for (const t of tags) {
      tagVal += (t === "truth") ? 1.3 : 0.45;
      tagFreq[t] = (tagFreq[t] || 0) + 1;
    }
    const pool = DB ? getPoolCards(ACTIVE_POOL) : [];
    for (const [t, k] of Object.entries(tagFreq)) {
      if (k >= 2) {
        let otherRateSum = 0;
        for (const oc of pool) {
          if (oc.id === card.id) continue;
          const ovp = oc.vp || {};
          if (!ovp.perTag) continue;
          const otag = typeof ovp.perTag === "object" ? ovp.perTag.tag : ovp.perTag;
          if (otag === t) {
            const odiv = (typeof ovp.perTag === "object" ? ovp.perTag.per : ovp.multiplier) || 2;
            const omul = ovp.multiplier || 1;
            otherRateSum += omul / odiv;
          }
        }
        const crossVp = k * (0.42 * otherRateSum) + (k - 1) * (AWARD_TRACKED_TAGS.has(t) ? 0.36 : 0);
        const crossVal = crossVp * m.vpVal;
        tagVal += crossVal;
        outItems.push({ cat: "联动", label: `${k}枚${TAG_LABELS[t] || t}标对同系计分与奖项放大`, val: crossVal });
      }
    }
  }
  if (tags.includes("psy") || tags.includes("trust")) tagVal += 0.35;
  if (tagVal > 0) outItems.push({ cat: "标志", label: "标志与抵扣弹性", val: tagVal });

  const totalNorm = immVal + attrVal + pasVal + actVal + vpValNorm + tagVal;
  const totalHigh = immVal + attrVal + pasVal + actVal + vpValHigh + tagVal;
  const ratioNorm = totalCost > 0 ? (totalNorm / totalCost) : 0;
  const ratioHigh = totalCost > 0 ? (totalHigh / totalCost) : 0;
  const status = (ratioNorm > gate.band[1] || ratioHigh > 3.45) ? "high" : (ratioNorm < gate.band[0] ? "low" : "ok");

  return {
    totalCost, totalNorm, totalHigh, netNorm: totalNorm - totalCost,
    ratioNorm, ratioHigh, vpNormPts, vpHighPts, gate, status, costItems, outItems
  };
}

function typeBadge(type) {
  if (type === "green") return '<span class="badge b-green">绿牌</span>';
  if (type === "blue") return '<span class="badge b-blue">蓝牌</span>';
  return '<span class="badge b-red">红牌</span>';
}

function tagPills(tags) {
  const counts = {}, order = [];
  for (const t of (tags || [])) {
    if (!counts[t]) { counts[t] = 0; order.push(t); }
    counts[t]++;
  }
  return order.map(t => `<span class="tag-pill tag-${t}">${TAG_LABELS[t] || t}${counts[t] > 1 ? " ×" + counts[t] : ""}</span>`).join("");
}

function ratioBadge(ev) {
  const cls = ev.status === "high" ? "b-red" : (ev.status === "low" ? "b-amber" : "b-green");
  return `<span class="badge ${cls}">${ev.ratioNorm.toFixed(2)}x</span>`;
}

function diffMiniBadge(card) {
  if (!card.diffInfo || card.diffInfo.kind === "unchanged") return "";
  if (card.diffInfo.kind === "added") return '<span class="badge b-purple">新增</span>';
  const oldNote = card.diffInfo.oldName ? ` · 原${escapeHtml(card.diffInfo.oldName)}` : "";
  return `<span class="badge b-amber">重铸${oldNote}</span>`;
}

function renderCardTile(card) {
  const ev = evaluateCard(card);
  const ui = card.cleanUi;
  const q = GLOBAL_SEARCH_QUERY;
  const payCls = card.tags.includes("psy") ? "pay-psy" : (card.tags.includes("trust") ? "pay-trust" : "");
  const rows = [];
  if (ui.reqText) rows.push(`<div class="ct-row"><span class="ct-k k-req">条件：</span><span class="ct-v">${highlightMatch(ui.reqText, q)}</span></div>`);
  if (ui.immediateText) rows.push(`<div class="ct-row"><span class="ct-k">打出：</span><span class="ct-v">${highlightMatch(ui.immediateText, q)}</span></div>`);
  if (ui.passiveText) rows.push(`<div class="ct-row"><span class="ct-k k-pas">被动：</span><span class="ct-v">${highlightMatch(ui.passiveText, q)}</span></div>`);
  if (ui.actionText) rows.push(`<div class="ct-row"><span class="ct-k k-act">行动：</span><span class="ct-v">${highlightMatch(ui.actionText, q)}</span></div>`);
  if (ui.redeemText) rows.push(`<div class="ct-row"><span class="ct-k">兑现：</span><span class="ct-v">${highlightMatch(ui.redeemText, q)}</span></div>`);
  if (ui.vpText) rows.push(`<div class="ct-row"><span class="ct-k k-vp">终局：</span><span class="ct-v v-vp">${highlightMatch(ui.vpText, q)}</span></div>`);

  return `
    <div class="card-tile t-${card.type}" onclick="openCardDrawer('${card.code}')">
      <div>
        <div class="ct-top">
          <div class="ct-title-group">
            <span class="cost-box ${payCls}">${card.cost}</span>
            <div style="min-width:0;">
              <div class="ct-name">${highlightMatch(card.code + " · " + card.name, q)}</div>
              <div style="font-size:11.5px;color:var(--fg-muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(card.origin.subCategory)}</div>
            </div>
          </div>
          <div class="ct-meta" style="display:flex;flex-direction:column;align-items:flex-end;gap:3px;">
            ${typeBadge(card.type)}
            ${diffMiniBadge(card)}
          </div>
        </div>
        <div class="tag-row" style="margin:7px 0 6px;">${tagPills(card.tags)}</div>
        <div class="ct-rows">${rows.join("")}</div>
      </div>
      <div class="ct-foot">
        <span>投入 <b style="color:var(--fg);">${ev.totalCost.toFixed(1)}</b> · 产出 <b style="color:var(--fg);">${ev.totalNorm.toFixed(1)}</b></span>
        ${ratioBadge(ev)}
      </div>
    </div>
  `;
}

// 搜索下拉
function renderSearchDropdown() {
  const dd = document.getElementById("globalSearchDropdown");
  const q = GLOBAL_SEARCH_QUERY;
  if (!q) { dd.classList.remove("open"); dd.innerHTML = ""; return; }
  const routeMap = Object.fromEntries(DB.routes.map(r => [r.id, r.name]));
  const matches = DB.cards.filter(c => matchesGlobalFilter(c, q, false));
  if (!matches.length) {
    dd.innerHTML = `<div style="padding:10px 12px;color:var(--fg-muted);font-size:12.5px;">无匹配卡牌</div>`;
    dd.classList.add("open");
    return;
  }
  dd.innerHTML = matches.slice(0, 12).map(c => {
    const oldHint = (c.diffInfo && c.diffInfo.oldName) ? ` <span style="color:var(--fg-muted);font-size:11.5px;">原:${escapeHtml(c.diffInfo.oldName)}</span>` : "";
    return `
      <div class="search-item" onclick="onPickSearchItem('${c.code}')">
        <div style="display:flex;align-items:center;gap:8px;min-width:0;">
          <span class="cost-box" style="width:23px;height:23px;font-size:12px;">${c.cost}</span>
          <span style="font-weight:700;">${highlightMatch(c.name, q)}</span>
          ${oldHint}
          <span style="color:var(--fg-muted);font-size:11.5px;">${c.code}</span>
        </div>
        <div style="display:flex;align-items:center;gap:5px;flex-shrink:0;">
          <span style="font-size:11.5px;color:var(--fg-muted);">${routeMap[c.primaryRoute] || ""}</span>
          ${typeBadge(c.type)}
        </div>
      </div>
    `;
  }).join("");
  dd.classList.add("open");
}

window.onPickSearchItem = function(code) {
  document.getElementById("globalSearchDropdown").classList.remove("open");
  openCardDrawer(code);
};

// TAB 1: 流派
function renderRoutesTab() {
  const poolCards = getPoolCards();
  const filteredPool = poolCards.filter(c => matchesGlobalFilter(c));
  const filteredMap = new Map(filteredPool.map(c => [c.code, c]));
  const poolMap = new Map(poolCards.map(c => [c.code, c]));
  const sidebar = document.getElementById("routeSidebar");
  const detail = document.getElementById("routeDetailArea");
  const hasFilter = Boolean(GLOBAL_SEARCH_QUERY || ONLY_CHANGED_CARDS);

  document.getElementById("crossToggleBtn").classList.toggle("hidden", ROUTE_VIEW_MODE !== "route");
  document.getElementById("crossToggleBtn").classList.toggle("active", INCLUDE_CROSS);

  if (ROUTE_VIEW_MODE === "route") {
    sidebar.innerHTML = (hasFilter ? `
      <button class="rail-btn ${SELECTED_ROUTE_ID === '__ALL__' ? 'active' : ''}" onclick="selectRoute('__ALL__')">
        <span>全部命中</span>
        <span class="rail-cnt">${filteredPool.length}</span>
      </button>
    ` : "") + DB.routes.map(r => {
      const codes = [].concat(r.tiers.base, r.tiers.engine, r.tiers.mid, r.tiers.finisher);
      const tot = codes.filter(id => poolMap.has(id)).length;
      const hit = codes.filter(id => filteredMap.has(id)).length;
      const act = r.id === SELECTED_ROUTE_ID ? "active" : "";
      return `<button class="rail-btn ${act}" onclick="selectRoute('${r.id}')">
        <span>${r.name}</span>
        <span class="rail-cnt">${hasFilter ? (hit + "/" + tot) : tot}</span>
      </button>`;
    }).join("");

    if (hasFilter && SELECTED_ROUTE_ID === "__ALL__") {
      detail.innerHTML = `
        <div class="route-strip">
          <div class="route-strip-left">
            <span class="route-title">筛选结果</span>
            <span class="badge b-muted">${filteredPool.length} 张</span>
          </div>
          <button class="btn" onclick="resetGlobalSearchAndFilter()">清除筛选</button>
        </div>
        <div class="card-grid">${filteredPool.map(renderCardTile).join("")}</div>
      `;
      return;
    }

    const r = DB.routes.find(x => x.id === SELECTED_ROUTE_ID) || DB.routes[0];
    if (SELECTED_ROUTE_ID === "__ALL__") SELECTED_ROUTE_ID = r.id;
    const pSet = new Set([].concat(r.tiers.base, r.tiers.engine, r.tiers.mid, r.tiers.finisher));
    const cBase = r.tiers.base.map(id => filteredMap.get(id)).filter(Boolean);
    const cEng = r.tiers.engine.map(id => filteredMap.get(id)).filter(Boolean);
    const cMid = r.tiers.mid.map(id => filteredMap.get(id)).filter(Boolean);
    const cFin = r.tiers.finisher.map(id => filteredMap.get(id)).filter(Boolean);
    const mainCards = [].concat(cBase, cEng, cMid, cFin);
    const crossCards = INCLUDE_CROSS ? filteredPool.filter(c => !pSet.has(c.code) && c.tags.some(t => r.coreTags.includes(t) && t !== "event")) : [];

    const gCnt = mainCards.filter(c => c.type === "green").length;
    const bCnt = mainCards.filter(c => c.type === "blue").length;
    const rCnt = mainCards.filter(c => c.type === "red").length;
    const avgCost = mainCards.length ? (mainCards.reduce((s, c) => s + c.cost, 0) / mainCards.length).toFixed(1) : "0.0";
    const avgRatio = mainCards.length ? (mainCards.reduce((s, c) => s + evaluateCard(c).ratioNorm, 0) / mainCards.length).toFixed(2) : "0.00";
    const mainTag = r.coreTags[0];
    const resTagCnt = poolCards.filter(c => c.type !== "red" && c.tags.includes(mainTag)).length;

    const sec = (title, arr) => !arr.length ? "" : `
      <div class="tier-head"><span>${title}</span><span class="tier-cnt">${arr.length}</span></div>
      <div class="card-grid">${arr.map(renderCardTile).join("")}</div>
    `;

    detail.innerHTML = `
      <div class="route-strip" style="flex-direction:column;align-items:stretch;gap:7px;">
        <div style="display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:10px;">
          <div class="route-strip-left">
            <span class="route-title">${r.name}</span>
            <span class="badge b-muted">属性：${r.coreAttrs.join("、")}</span>
            <span class="badge b-muted">资源：${r.coreRes.join("、")}</span>
          </div>
          <div class="route-strip-right">
            <span class="metric-pair">绿/蓝/红 <b>${gCnt}/${bCnt}/${rCnt}</b></span>
            <span class="metric-pair">均费 <b>${avgCost}</b></span>
            <span class="metric-pair">均比 <b>${avgRatio}x</b></span>
            <span class="metric-pair">常驻${TAG_LABELS[mainTag] || ""}标 <b>${resTagCnt}</b></span>
          </div>
        </div>
        <div style="display:flex;flex-wrap:wrap;gap:14px;font-size:12.3px;color:var(--fg-sub);border-top:1px solid var(--surface-alt);padding-top:6px;">
          <span><b>角色：</b>${r.roles.join("、")}</span>
          <span><b>天赋：</b>${r.talents.join("、")}</span>
          <span><b>外围面板：</b>${r.panels.join("、")}</span>
          <span><b>里程碑与奖项：</b>${r.milestones.concat(r.awards).join("、")}</span>
        </div>
      </div>
      ${sec("基础发育牌", cBase)}
      ${sec("常驻引擎蓝牌", cEng)}
      ${sec("中门槛进阶牌", cMid)}
      ${sec("终局核心牌", cFin)}
      ${INCLUDE_CROSS ? sec("跨流派兼修牌", crossCards) : ""}
    `;
  } else {
    sidebar.innerHTML = Object.keys(TAG_LABELS).map(tk => {
      const cnt = filteredPool.filter(c => c.tags.includes(tk)).length;
      const resCnt = filteredPool.filter(c => c.type !== "red" && c.tags.includes(tk)).length;
      return `<button class="rail-btn ${tk === SELECTED_TAG_ID ? 'active' : ''}" onclick="selectTagView('${tk}')">
        <span>${TAG_LABELS[tk]}</span>
        <span class="rail-cnt">${resCnt}/${cnt}</span>
      </button>`;
    }).join("");

    const matched = filteredPool.filter(c => c.tags.includes(SELECTED_TAG_ID));
    const resCards = matched.filter(c => c.type !== "red");
    const redCards = matched.filter(c => c.type === "red");

    detail.innerHTML = `
      <div class="route-strip">
        <div class="route-strip-left">
          <span class="route-title">${TAG_LABELS[SELECTED_TAG_ID]}</span>
        </div>
        <div class="route-strip-right">
          <span class="metric-pair">常驻 <b>${resCards.length}</b></span>
          <span class="metric-pair">红牌 <b>${redCards.length}</b></span>
          <span class="metric-pair">合计 <b>${matched.length}</b></span>
        </div>
      </div>
      ${resCards.length ? `<div class="tier-head"><span>常驻</span><span class="tier-cnt">${resCards.length}</span></div><div class="card-grid">${resCards.map(renderCardTile).join("")}</div>` : ""}
      ${redCards.length ? `<div class="tier-head"><span>事件</span><span class="tier-cnt">${redCards.length}</span></div><div class="card-grid">${redCards.map(renderCardTile).join("")}</div>` : ""}
    `;
  }
}

window.selectRoute = function(id) { SELECTED_ROUTE_ID = id; renderRoutesTab(); };
window.selectTagView = function(tk) { SELECTED_TAG_ID = tk; renderRoutesTab(); };

// TAB 2: 总表
function initTableFilters() {
  document.getElementById("tblRouteFilter").innerHTML = '<option value="all">全部流派</option>' + DB.routes.map(r => `<option value="${r.id}">${r.name}</option>`).join("");
  document.getElementById("tblTagPills").innerHTML = Object.entries(TAG_LABELS).map(([k, v]) =>
    `<button class="btn" style="padding:3px 7px;font-size:11.5px;" id="tpill_${k}" onclick="toggleTblTag('${k}')">${v}</button>`
  ).join("");
}

window.toggleTblTag = function(k) {
  if (TBL_SELECTED_TAGS.has(k)) TBL_SELECTED_TAGS.delete(k);
  else TBL_SELECTED_TAGS.add(k);
  const el = document.getElementById("tpill_" + k);
  if (el) el.classList.toggle("btn-primary", TBL_SELECTED_TAGS.has(k));
  renderTableTab();
};

function renderTableTab() {
  const rf = document.getElementById("tblRouteFilter").value;
  const tf = document.getElementById("tblTypeFilter").value;
  const of = document.getElementById("tblOriginFilter").value;
  const cf = document.getElementById("tblCondFilter").value;
  const sortMode = document.getElementById("tblSort").value;
  const q = GLOBAL_SEARCH_QUERY;
  const routeMap = Object.fromEntries(DB.routes.map(r => [r.id, r.short]));

  let list = getPoolCards().filter(c => {
    if (!matchesGlobalFilter(c)) return false;
    if (rf !== "all" && c.primaryRoute !== rf) return false;
    if (tf !== "all" && c.type !== tf) return false;
    if (of !== "all") {
      if (of === "pack_base" && c.pack !== "base") return false;
      if (of !== "pack_base" && c.storyEpisode !== of) return false;
    }
    for (const tk of TBL_SELECTED_TAGS) if (!c.tags.includes(tk)) return false;
    const reqKeys = Object.keys(c.requirements || {});
    const vp = c.vp || {};
    const hasDyn = Boolean(vp.perTag || vp.perBond || vp.perSanity || vp.perSettledEvent || vp.perAllAutonomySeats || vp.perSelfToken);
    if (cf === "changed_v243" && (!c.diffInfo || c.diffInfo.kind === "unchanged")) return false;
    if (cf === "added_v243" && (!c.diffInfo || c.diffInfo.kind !== "added")) return false;
    if (cf === "reworked_v243" && (!c.diffInfo || c.diffInfo.kind !== "reworked")) return false;
    if (cf === "free" && reqKeys.length > 0) return false;
    if (cf === "cond" && reqKeys.length === 0) return false;
    if (cf === "vp_dyn" && !hasDyn) return false;
    return true;
  });

  const evalMap = new Map(list.map(c => [c.code, evaluateCard(c)]));
  list.sort((a, b) => {
    const ea = evalMap.get(a.code), eb = evalMap.get(b.code);
    if (sortMode === "cost_desc") return b.cost - a.cost;
    if (sortMode === "cost_asc") return a.cost - b.cost;
    if (sortMode === "ratio_desc") return eb.ratioNorm - ea.ratioNorm;
    if (sortMode === "ratio_asc") return ea.ratioNorm - eb.ratioNorm;
    if (sortMode === "high_desc") return eb.totalHigh - ea.totalHigh;
    return parseInt(a.code.slice(1), 10) - parseInt(b.code.slice(1), 10);
  });

  document.getElementById("tblBody").innerHTML = list.map(c => {
    const ev = evalMap.get(c.code);
    const ui = c.cleanUi;
    const effs = [
      ui.immediateText ? `打出：${highlightMatch(ui.immediateText, q)}` : "",
      ui.passiveText ? `被动：${highlightMatch(ui.passiveText, q)}` : "",
      ui.actionText ? `行动：${highlightMatch(ui.actionText, q)}` : "",
      ui.redeemText ? `兑现：${highlightMatch(ui.redeemText, q)}` : "",
      ui.vpText ? `终局：${highlightMatch(ui.vpText, q)}` : ""
    ].filter(Boolean).join("<br>");
    return `
      <tr class="row-click" onclick="openCardDrawer('${c.code}')">
        <td style="font-weight:700;font-variant-numeric:tabular-nums;">${highlightMatch(c.code, q)}</td>
        <td style="font-weight:700;">${highlightMatch(c.name, q)} ${diffMiniBadge(c)}</td>
        <td>${typeBadge(c.type)}</td>
        <td style="font-weight:700;">${c.cost}</td>
        <td><div class="tag-row">${tagPills(c.tags)}</div></td>
        <td>${routeMap[c.primaryRoute] || ""}</td>
        <td style="color:var(--fg-sub);">${escapeHtml(c.packShort)}</td>
        <td style="color:var(--amber);font-weight:600;">${ui.reqText ? highlightMatch(ui.reqText, q) : "-"}</td>
        <td style="max-width:440px;">${effs}</td>
        <td>${ev.totalCost.toFixed(1)}</td>
        <td>${ev.totalNorm.toFixed(1)}</td>
        <td>${ratioBadge(ev)}</td>
      </tr>
    `;
  }).join("");
}

// 抽屉
window.openCardDrawer = function(code) {
  const card = DB.cards.find(c => c.code === code);
  if (!card) return;
  CURRENT_DRAWER_CODE = code;
  const ev = evaluateCard(card);
  const ui = card.cleanUi;
  const routeObj = DB.routes.find(r => r.id === card.primaryRoute);
  const payStr = card.tags.includes("psy") ? `异能抵扣 1:${DB.balanceConfig.basePsyRate}` : (card.tags.includes("trust") ? `信任度抵扣 1:${DB.balanceConfig.baseTrustRate}` : "纯体力");

  let diffHtml = "";
  if (card.diffInfo && card.diffInfo.kind === "reworked") {
    diffHtml = `<div class="diff-note"><b>v2.4.0 ${escapeHtml(card.diffInfo.oldFullName)}：</b>${escapeHtml(card.diffInfo.oldSummary)}</div>`;
  }

  const row = (k, v) => v ? `<tr><td style="width:68px;color:var(--fg-muted);font-weight:700;">${k}</td><td>${escapeHtml(v)}</td></tr>` : "";

  document.getElementById("cardDrawerBody").innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px;">
      <div style="display:flex;align-items:center;gap:10px;">
        <span class="cost-box" style="width:34px;height:34px;font-size:16px;">${card.cost}</span>
        <div>
          <div style="font-size:17px;font-weight:700;">${escapeHtml(card.code + " · " + card.name)}</div>
          <div style="font-size:12px;color:var(--fg-muted);">${routeObj ? routeObj.name : ""} · ${escapeHtml(card.packShort)} · ${payStr}</div>
        </div>
      </div>
      <button class="btn" onclick="closeCardDrawer()">关闭</button>
    </div>

    <div style="display:flex;flex-wrap:wrap;gap:5px;margin-bottom:12px;">
      ${typeBadge(card.type)}
      ${tagPills(card.tags)}
      ${diffMiniBadge(card)}
    </div>

    ${diffHtml}

    <div class="box" style="padding:6px 10px;">
      <table class="tbl">
        <tbody>
          ${row("门槛", ui.reqText || "无")}
          ${row("即时", ui.immediateText)}
          ${row("常驻", ui.passiveText)}
          ${row("行动", ui.actionText)}
          ${row("兑现", ui.redeemText)}
          ${row("终局", ui.vpText)}
        </tbody>
      </table>
    </div>

    <div class="grid-3" style="margin-bottom:10px;">
      <div class="stat-cell"><div class="stat-k">总投入</div><div class="stat-v">${ev.totalCost.toFixed(2)}</div></div>
      <div class="stat-cell"><div class="stat-k">常规产出</div><div class="stat-v">${ev.totalNorm.toFixed(2)}</div></div>
      <div class="stat-cell"><div class="stat-k">比值 / 大成</div><div class="stat-v">${ev.ratioNorm.toFixed(2)}x / ${ev.totalHigh.toFixed(1)}</div></div>
    </div>

    <table class="tbl" style="margin-bottom:14px;">
      <thead><tr><th>类别</th><th>项目</th><th>折算</th></tr></thead>
      <tbody>
        ${ev.costItems.map(it => `<tr><td><span class="badge b-red">投入</span></td><td>${escapeHtml(it.label)}</td><td>-${it.val.toFixed(2)}</td></tr>`).join("")}
        ${ev.outItems.map(it => `<tr><td><span class="badge b-green">${escapeHtml(it.cat)}</span></td><td>${escapeHtml(it.label)}</td><td>+${it.val.toFixed(2)}</td></tr>`).join("")}
      </tbody>
    </table>

    <div style="font-size:12px;color:var(--fg-sub);margin-bottom:6px;">${escapeHtml(card.origin.scene)}</div>
    ${card.memoryQuote ? `<div class="quote">${escapeHtml(card.memoryQuote)}</div>` : ""}

    <div style="margin-top:14px;">
      <button class="btn btn-primary" onclick="loadCardIntoDesigner('${card.code}')">作为模板载入试算</button>
    </div>
  `;
  document.getElementById("cardDrawer").classList.add("open");
};

window.closeCardDrawer = function() { document.getElementById("cardDrawer").classList.remove("open"); };
document.getElementById("cardDrawer").addEventListener("click", (e) => { if (e.target.id === "cardDrawer") closeCardDrawer(); });

// TAB 3: 版图
function renderBoardTab() {
  const bc = DB.balanceConfig;
  const sa = bc.standardActions;
  const el = document.getElementById("boardContent");
  const outsideList = DB.outsideNodes || bc.outsideNodes || [];

  const roleOpts = DB.roles.map(r => `<option value="${r.code}">${r.code} · ${r.name}</option>`).join("");
  const talOpts = DB.talents.map(t => `<option value="${t.code}">${t.code} · ${t.name}</option>`).join("");

  const mMap = {
    lit_nodes: "院内外点亮节点", truth_tags: "在场真相标", autonomy_seats: "外围常驻标",
    in_play_cards: "在场绿蓝牌", bond_value: "当前羁绊", sanity_value: "当前理智",
    sub_resources_stock: "四项副资源库存", exp_value: "实验价值"
  };
  const aMap = {
    truth_tags: "在场真相标", autonomy_seats: "外围常驻标", bond_tags: "在场羁绊标",
    settled_events: "已结算事件牌", algebraic_attributes: "六项属性和",
    map_total_vp: "院内外地图总分", sanity_freedom_tags: "理智与自由标",
    item_outside_tags: "物品与外界标"
  };

  el.innerHTML = `
    <div class="box">
      <div class="box-title"><span>开局面板模拟</span></div>
      <div class="grid-4">
        <div class="field"><label>主角色</label><select id="sim_r1" onchange="updateRoleSim()">${roleOpts}</select></div>
        <div class="field"><label>副角色</label><select id="sim_r2" onchange="updateRoleSim()"><option value="">无</option>${roleOpts}</select></div>
        <div class="field"><label>天赋一</label><select id="sim_t1" onchange="updateRoleSim()">${talOpts}</select></div>
        <div class="field"><label>天赋二</label><select id="sim_t2" onchange="updateRoleSim()">${talOpts}</select></div>
      </div>
      <div id="roleSimResult" style="margin-top:10px;"></div>
    </div>

    ${outsideList.length ? `
    <div class="box">
      <div class="box-title"><span>院外探明坐标</span><span class="badge b-muted">每局 A2 + B2</span></div>
      <table class="tbl">
        <thead><tr><th>组别</th><th>名称</th><th>门槛</th><th>消耗</th><th>收益</th></tr></thead>
        <tbody>
          ${outsideList.map(on => {
            const grp = on.group || on.poolGroup || "A";
            const reqTxt = on.reqTag ? `${TAG_LABELS[on.reqTag] || on.reqTag} ≥ ${on.reqCount || 1}` : "-";
            const rew = formatOutsideNodeReward(on);
            return `<tr>
              <td><span class="badge ${grp === 'A' ? 'b-blue' : 'b-green'}">${grp}</span></td>
              <td style="font-weight:700;">${escapeHtml(on.name)}</td>
              <td>${reqTxt}</td>
              <td>${on.clueCost} 线索</td>
              <td>${rew}</td>
            </tr>`;
          }).join("")}
        </tbody>
      </table>
    </div>` : ""}

    <div class="grid-2">
      <div class="box">
        <div class="box-title"><span>里程碑</span><span class="badge b-muted">8 选 ${bc.activeMilestonesPerMatch || 5} · 抢 ${bc.maxClaimedMilestones} · ${bc.milestoneClaimStaminaCost} 体力</span></div>
        <table class="tbl">
          <thead><tr><th>名称</th><th>标志</th><th>门槛</th><th>因果力</th></tr></thead>
          <tbody>
            ${bc.milestones.map(ms => {
              const solo = ms.soloTargetValue && ms.soloTargetValue !== ms.targetValue ? ` / 单人 ${ms.soloTargetValue}` : "";
              return `<tr>
                <td style="font-weight:700;">${escapeHtml(ms.name)}</td>
                <td><span class="tag-pill tag-${ms.iconTag}">${TAG_LABELS[ms.iconTag] || ms.iconTag}</span></td>
                <td>${mMap[ms.metric] || ms.metric} ≥ ${ms.targetValue}${solo}</td>
                <td>+${ms.vp}</td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>

      <div class="box">
        <div class="box-title"><span>奖项</span><span class="badge b-muted">8 选 ${bc.activeAwardsPerMatch || 5} · 开 ${bc.maxFundedAwards} · ${bc.awardFundStaminaCosts.join("/")} 体力</span></div>
        <table class="tbl">
          <thead><tr><th>名称</th><th>标志</th><th>比拼维度</th><th>因果力</th></tr></thead>
          <tbody>
            ${bc.awards.map(aw => `<tr>
              <td style="font-weight:700;">${escapeHtml(aw.name)}</td>
              <td><span class="tag-pill tag-${aw.iconTag}">${TAG_LABELS[aw.iconTag] || aw.iconTag}</span></td>
              <td>${aMap[aw.metric] || aw.metric} · 单人≥${aw.soloThreshold}</td>
              <td>+${aw.firstPlaceVp}</td>
            </tr>`).join("")}
          </tbody>
        </table>
      </div>
    </div>

    <div class="box">
      <div class="box-title"><span>角色</span></div>
      <table class="tbl">
        <thead><tr><th>编号</th><th>名称</th><th>体力</th><th>理智</th><th>标志</th><th>起始属性与资源</th><th>技能</th></tr></thead>
        <tbody>
          ${DB.roles.map(r => {
            const atts = Object.entries(r.startingAttributes || {}).map(([k,v]) => `${ATTR_LABELS[k]}${v>=0?"+":""}${v}`);
            const res = Object.entries(r.startingResources || {}).map(([k,v]) => `${RES_LABELS[k]}+${v}`);
            return `<tr>
              <td style="font-weight:700;">${r.code}</td>
              <td style="font-weight:700;">${escapeHtml(r.name)}</td>
              <td>${r.startingStamina}</td>
              <td>${r.startingSanity}</td>
              <td>${tagPills(r.tags)}</td>
              <td>${atts.concat(res).join(" · ") || "-"}</td>
              <td>${escapeHtml(r.cleanSkill)}</td>
            </tr>`;
          }).join("")}
        </tbody>
      </table>
    </div>

    <div class="box">
      <div class="box-title"><span>天赋</span></div>
      <table class="tbl">
        <thead><tr><th>编号</th><th>名称</th><th>标志</th><th>即时效果</th></tr></thead>
        <tbody>
          ${DB.talents.map(t => `<tr>
            <td style="font-weight:700;">${t.code}</td>
            <td style="font-weight:700;">${escapeHtml(t.name)}</td>
            <td>${tagPills(t.tags) || "-"}</td>
            <td>${escapeHtml(t.cleanEffect)}</td>
          </tr>`).join("")}
        </tbody>
      </table>
    </div>

    <div class="grid-2">
      <div class="box">
        <div class="box-title"><span>外围面板</span></div>
        <table class="tbl">
          <thead><tr><th>名称</th><th>落席消耗</th><th>7 格轨道</th><th>常驻收获</th></tr></thead>
          <tbody>
            ${bc.autonomyPanels.map(p => {
              const staSeat = p.relationCost >= 6 ? 18 : (p.relationCost === 4 ? 14 : 9);
              const unit = p.category === "person" ? "信任度" : "线索";
              const tMap = { stamina: "体力", psy: "异能", trust: "信任度", hazard: "隐患", draw: "摸牌", sanity: "理智", salvage: "弃牌翻选" };
              const rb = p.residentBonus || {};
              let rbt = "";
              if (rb.resourcesGain) rbt = Object.entries(rb.resourcesGain).map(([k,v]) => `${RES_LABELS[k] || k} +${v}`).join(" · ");
              else if (rb.drawThenDiscard) rbt = `摸 ${rb.drawThenDiscard} 弃 ${rb.drawThenDiscard}`;
              else if (rb.sanityGain) rbt = `理智 +${rb.sanityGain}`;
              else if (rb.peekTopBuyOrDiscard) rbt = "看顶 1 可 3 体力买";
              return `<tr>
                <td style="font-weight:700;">${escapeHtml(p.name)}</td>
                <td>${p.relationCost} ${unit} / ${staSeat} 体力</td>
                <td>[${p.trackValues.join(", ")}] ${tMap[p.trackRewardType] || ""}</td>
                <td>${rbt}</td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>

      <div class="box">
        <div class="box-title"><span>标准行动</span><span class="badge b-muted">路线 ${bc.routeMax} · 权限 ${bc.authorityMax} · 混乱 ${bc.chaosMax}</span></div>
        <table class="tbl">
          <thead><tr><th>行动</th><th>消耗</th><th>效果</th></tr></thead>
          <tbody>
            <tr><td><b>舍弃</b></td><td>1 手牌</td><td>体力 +${sa.discardCardStaminaGain}</td></tr>
            <tr><td><b>冥想</b></td><td>${sa.meditateStaminaCost} 体力</td><td>理智 +${sa.meditateSanityGain}</td></tr>
            <tr><td><b>贴贴</b></td><td>${sa.cuddleStaminaCost} 体力</td><td>羁绊 +${sa.cuddleBondGain}</td></tr>
            <tr><td><b>卖萌</b></td><td>${sa.actCuteStaminaCost} 体力</td><td>自由 +${sa.actCuteFreedomGain}</td></tr>
            <tr><td><b>蓄意破坏</b></td><td>${sa.sabotageStaminaCost} 体力</td><td>混乱 +1</td></tr>
            <tr><td><b>配合实验</b></td><td>${sa.cooperateStaminaCost} 体力</td><td>权限 +1</td></tr>
            <tr><td><b>侦查路线</b></td><td>${sa.scoutRouteStaminaCost} 体力</td><td>点亮相邻节点 ×1</td></tr>
          </tbody>
        </table>
      </div>
    </div>
  `;

  const t2El = document.getElementById("sim_t2");
  if (t2El && t2El.options.length > 1) t2El.selectedIndex = 1;
  updateRoleSim();
}

window.updateRoleSim = function() {
  const r1 = DB.roles.find(r => r.code === document.getElementById("sim_r1").value);
  const r2Code = document.getElementById("sim_r2").value;
  const r2 = r2Code && r2Code !== r1.code ? DB.roles.find(r => r.code === r2Code) : null;
  const t1 = DB.talents.find(t => t.code === document.getElementById("sim_t1").value);
  const t2Code = document.getElementById("sim_t2").value;
  const t2 = t2Code && t2Code !== t1.code ? DB.talents.find(t => t.code === t2Code) : null;

  const bc = DB.balanceConfig;
  let sta = r2 ? Math.max(0, r1.startingStamina + r2.startingStamina - bc.dualRoleStaminaDeduction) : r1.startingStamina;
  let san = r2 ? Math.floor((r1.startingSanity + r2.startingSanity) / 2 + 0.5) : r1.startingSanity;
  let bond = bc.initialBond, exp = bc.initialExpValue;
  const atts = { physique: 0, compute: 0, charm: 0, freedom: 0, perception: 0, scheme: 0 };
  const res = { psy: 0, trust: 0, opp: 0, clue: 0, hazard: 0 };
  const tags = [];

  for (const r of [r1, r2].filter(Boolean)) {
    tags.push(...(r.tags || []));
    for (const [k, v] of Object.entries(r.startingAttributes || {})) atts[k] = (atts[k] || 0) + v;
    for (const [k, v] of Object.entries(r.startingResources || {})) {
      if (k === "stamina") sta += v; else res[k] = (res[k] || 0) + v;
    }
  }
  for (const t of [t1, t2].filter(Boolean)) {
    tags.push(...(t.tags || []));
    const ef = t.effect || {};
    for (const [k, v] of Object.entries(ef.attributes || {})) atts[k] = (atts[k] || 0) + v;
    for (const [k, v] of Object.entries(ef.resourcesGain || {})) {
      if (k === "stamina") sta += v; else res[k] = (res[k] || 0) + v;
    }
    if (ef.sanitySpend) san = Math.max(0, san - ef.sanitySpend);
    if (ef.sanityGain) san = Math.min(100, san + ef.sanityGain);
    if (ef.bondGain) bond = Math.min(100, bond + ef.bondGain);
    if (ef.bondLose) bond = Math.max(0, bond - ef.bondLose);
    if (ef.expValue) exp += ef.expValue;
    if (ef.advanceAuthority) exp += ef.advanceAuthority;
  }
  res.opp += Math.max(0, atts.freedom);

  document.getElementById("roleSimResult").innerHTML = `
    <div class="grid-4">
      <div class="stat-cell"><div class="stat-k">买牌前体力 / 全买10张</div><div class="stat-v">${sta} / ${sta - 30}</div></div>
      <div class="stat-cell"><div class="stat-k">理智 / 羁绊 / 实验价值</div><div class="stat-v">${san} / ${bond} / ${exp}</div></div>
      <div class="stat-cell"><div class="stat-k">六项属性</div><div class="stat-v" style="font-size:12.5px;">${Object.entries(atts).map(([k,v]) => `${ATTR_LABELS[k]}${v}`).join(" · ")}</div></div>
      <div class="stat-cell"><div class="stat-k">标志与首日机会</div><div class="stat-v" style="font-size:12.5px;">${tagPills(tags)} 机会 ${res.opp}</div></div>
    </div>
  `;
};

// TAB 4: 模型
const MODEL_FIELDS = [
  { key: "buyCost", label: "买牌成本", step: 0.25 },
  { key: "psyVal", label: "异能单价", step: 0.05 },
  { key: "trustVal", label: "信任单价", step: 0.05 },
  { key: "oppVal", label: "机会单价", step: 0.10 },
  { key: "clueVal", label: "线索单价", step: 0.10 },
  { key: "hazardVal", label: "隐患单价", step: 0.10 },
  { key: "drawVal", label: "摸牌单价", step: 0.10 },
  { key: "sanGainVal", label: "回理智单价", step: 0.05 },
  { key: "sanSpendCost", label: "扣理智成本", step: 0.05 },
  { key: "bondGainVal", label: "加羁绊单价", step: 0.05 },
  { key: "bondLoseCost", label: "扣羁绊成本", step: 0.05 },
  { key: "vpVal", label: "因果力单价", step: 0.25 },
  { key: "lightMapVal", label: "点亮地图", step: 0.50 },
  { key: "authVal", label: "权限单价", step: 0.50 },
  { key: "chaosVal", label: "混乱单价", step: 0.50 },
  { key: "nightsBase", label: "基准夜晚数", step: 0.25 }
];

function initModelInputs() {
  document.getElementById("modelParamInputs").innerHTML = MODEL_FIELDS.map(f => `
    <div class="field">
      <label>${f.label}</label>
      <input type="number" step="${f.step}" id="mp_${f.key}" value="${MODEL[f.key]}" onchange="onModelParamChange('${f.key}', this.value)">
    </div>
  `).join("");
}

window.onModelParamChange = function(k, val) {
  const num = parseFloat(val);
  if (!isNaN(num)) MODEL[k] = num;
  refreshAllViews();
};

function renderModelTab() {
  const cards = getPoolCards();
  const n = Math.max(1, cards.length);
  const gCnt = cards.filter(c => c.type === "green").length;
  const bCnt = cards.filter(c => c.type === "blue").length;
  const rCnt = cards.filter(c => c.type === "red").length;
  const psyCards = cards.filter(c => c.tags.includes("psy")).length;
  const trustCards = cards.filter(c => c.tags.includes("trust")).length;
  const pureSta = cards.filter(c => !c.tags.includes("psy") && !c.tags.includes("trust")).length;

  const attrTotals = { physique: 0, compute: 0, charm: 0, freedom: 0, perception: 0, scheme: 0 };
  for (const c of cards) {
    for (const [k, v] of Object.entries((c.immediateEffect || {}).attributes || {})) if (v > 0) attrTotals[k] += v;
  }
  const maxAttr = Math.max(1, ...Object.values(attrTotals));
  const evals = cards.map(c => ({ card: c, ev: evaluateCard(c) }));
  const topHigh = [...evals].sort((a, b) => b.ev.ratioNorm - a.ev.ratioNorm).slice(0, 12);
  const topLow = [...evals].sort((a, b) => a.ev.ratioNorm - b.ev.ratioNorm).slice(0, 12);

  document.getElementById("modelMacroArea").innerHTML = `
    <div class="grid-3">
      <div class="box">
        <div class="box-title"><span>牌型分布</span></div>
        <div class="bar-row"><span style="width:68px;">绿 ${gCnt}</span><div class="bar-track"><div class="bar-fill" style="width:${(gCnt/n*100).toFixed(1)}%;background:var(--green);"></div></div><span>${(gCnt/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:68px;">蓝 ${bCnt}</span><div class="bar-track"><div class="bar-fill" style="width:${(bCnt/n*100).toFixed(1)}%;background:var(--blue);"></div></div><span>${(bCnt/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:68px;">红 ${rCnt}</span><div class="bar-track"><div class="bar-fill" style="width:${(rCnt/n*100).toFixed(1)}%;background:var(--red);"></div></div><span>${(rCnt/n*100).toFixed(1)}%</span></div>
      </div>

      <div class="box">
        <div class="box-title"><span>抵扣分布</span></div>
        <div class="bar-row"><span style="width:84px;">纯体力 ${pureSta}</span><div class="bar-track"><div class="bar-fill" style="width:${(pureSta/n*100).toFixed(1)}%;"></div></div><span>${(pureSta/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:84px;">异能 ${psyCards}</span><div class="bar-track"><div class="bar-fill" style="width:${(psyCards/n*100).toFixed(1)}%;background:var(--purple);"></div></div><span>${(psyCards/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:84px;">信任 ${trustCards}</span><div class="bar-track"><div class="bar-fill" style="width:${(trustCards/n*100).toFixed(1)}%;background:var(--green);"></div></div><span>${(trustCards/n*100).toFixed(1)}%</span></div>
      </div>

      <div class="box">
        <div class="box-title"><span>属性投放</span></div>
        ${Object.entries(attrTotals).map(([k, v]) => `
          <div class="bar-row"><span style="width:68px;">${ATTR_LABELS[k]} +${v}</span><div class="bar-track"><div class="bar-fill" style="width:${(v/maxAttr*100).toFixed(1)}%;"></div></div></div>
        `).join("")}
      </div>
    </div>

    <div class="grid-2">
      <div class="box">
        <div class="box-title"><span>比值最高 Top 12</span></div>
        <table class="tbl">
          <thead><tr><th>卡牌</th><th>费用</th><th>投入</th><th>产出</th><th>比值</th></tr></thead>
          <tbody>
            ${topHigh.map(({card, ev}) => `<tr class="row-click" onclick="openCardDrawer('${card.code}')"><td><b>${card.code} · ${escapeHtml(card.name)}</b></td><td>${card.cost}</td><td>${ev.totalCost.toFixed(1)}</td><td>${ev.totalNorm.toFixed(1)}</td><td>${ratioBadge(ev)}</td></tr>`).join("")}
          </tbody>
        </table>
      </div>
      <div class="box">
        <div class="box-title"><span>比值最低 Top 12</span></div>
        <table class="tbl">
          <thead><tr><th>卡牌</th><th>费用</th><th>投入</th><th>产出</th><th>比值</th></tr></thead>
          <tbody>
            ${topLow.map(({card, ev}) => `<tr class="row-click" onclick="openCardDrawer('${card.code}')"><td><b>${card.code} · ${escapeHtml(card.name)}</b></td><td>${card.cost}</td><td>${ev.totalCost.toFixed(1)}</td><td>${ev.totalNorm.toFixed(1)}</td><td>${ratioBadge(ev)}</td></tr>`).join("")}
          </tbody>
        </table>
      </div>
    </div>
  `;
}

// TAB 5: 试算
function initDesignerForm() {
  document.getElementById("df_route").innerHTML = DB.routes.map(r => `<option value="${r.id}">${r.name}</option>`).join("");
  const tagOpts = Object.entries(TAG_LABELS).map(([k, v]) => `<option value="${k}">${v}</option>`).join("");
  document.getElementById("df_req_tag_key").innerHTML = '<option value="">无</option>' + tagOpts;
  document.getElementById("df_pas_disc_tag").innerHTML = '<option value="">无</option>' + tagOpts;
  document.getElementById("df_vp_tag").innerHTML = tagOpts;

  document.getElementById("df_tags_box").innerHTML = Object.entries(TAG_LABELS).map(([k, v]) => `
    <label class="tag-pill" style="cursor:pointer;padding:4px 8px;gap:4px;">
      <input type="checkbox" class="df-tag-chk" value="${k}" ${k === "truth" ? "checked" : ""} onchange="updateDesignerLive()">
      <span>${v}</span>
    </label>
  `).join("");

  document.getElementById("df_code").value = "C" + (DB.cards.length + 1);
  document.getElementById("cloneCardSelect").innerHTML = `<option value="">载入现有卡牌</option>` +
    DB.cards.map(c => `<option value="${c.code}">${c.code} · ${c.name}</option>`).join("");

  document.querySelectorAll("#tab-designer input, #tab-designer select, #tab-designer textarea").forEach(inp => {
    if (inp.id !== "cloneCardSelect") {
      inp.addEventListener("input", updateDesignerLive);
      inp.addEventListener("change", updateDesignerLive);
    }
  });
  document.getElementById("cloneCardSelect").addEventListener("change", (e) => {
    if (e.target.value) loadCardIntoDesigner(e.target.value);
  });
}

function buildDraftCardFromForm() {
  const num = (id) => parseInt(document.getElementById(id).value || "0", 10) || 0;
  const str = (id) => (document.getElementById(id).value || "").trim();
  const type = str("df_type");
  const tags = Array.from(document.querySelectorAll(".df-tag-chk:checked")).map(el => el.value);
  const packVal = str("df_pack");

  const req = {};
  if (num("df_req_truth") > 0) req.minTruth = num("df_req_truth");
  if (str("df_req_tag_key") && num("df_req_tag_cnt") > 0) req.minTag = { tag: str("df_req_tag_key"), count: num("df_req_tag_cnt") };
  if (num("df_req_min_san") > 0) req.minSanity = num("df_req_min_san");
  if (num("df_req_max_san") > 0) req.maxSanity = num("df_req_max_san");
  if (num("df_req_min_bond") > 0) req.minBond = num("df_req_min_bond");
  if (num("df_req_max_bond") > 0) req.maxBond = num("df_req_max_bond");
  if (num("df_req_auth") > 0) req.minAuthority = num("df_req_auth");
  if (num("df_req_min_chaos") > 0) req.minChaos = num("df_req_min_chaos");
  if (num("df_req_max_chaos") > 0) req.maxChaos = num("df_req_max_chaos");
  if (num("df_req_rel") > 0) req.minPersonRelations = num("df_req_rel");

  const imm = {};
  const atts = {};
  ["physique","compute","charm","freedom","perception","scheme"].forEach(k => { const v = num("df_att_" + k); if (v !== 0) atts[k] = v; });
  if (Object.keys(atts).length) imm.attributes = atts;
  const rg = {};
  ["stamina","psy","trust","opp","clue","hazard"].forEach(k => { const v = num("df_res_" + k); if (v > 0) rg[k] = v; });
  if (Object.keys(rg).length) imm.resourcesGain = rg;

  if (num("df_san_gain") > 0) imm.sanityGain = num("df_san_gain");
  if (num("df_san_spend") > 0) { imm.sanitySpend = num("df_san_spend"); if (!req.minSanity || req.minSanity < imm.sanitySpend) req.minSanity = imm.sanitySpend; }
  if (num("df_bond_gain") > 0) imm.bondGain = num("df_bond_gain");
  if (num("df_bond_lose") > 0) imm.bondLose = num("df_bond_lose");
  if (num("df_draw") > 0) imm.drawCards = num("df_draw");
  if (num("df_look") > 0) imm.lookTopPickOne = num("df_look");
  if (num("df_exp") > 0) imm.expValue = num("df_exp");
  if (num("df_light") > 0) imm.lightMapNodes = num("df_light");
  if (num("df_auth") > 0) imm.advanceAuthority = num("df_auth");
  if (num("df_chaos") > 0) imm.advanceChaos = num("df_chaos");
  if (num("df_autolim") > 0) imm.extraAutonomyLimit = num("df_autolim");
  if (num("df_freeseat") > 0) imm.freeRelationCategory = "any";
  if (num("df_settleseat") > 0) imm.settleOwnAutonomyBonus = true;
  if (num("df_selftok") > 0) imm.addSelfTokens = num("df_selftok");
  if (num("df_anytok") > 0) imm.addAnyItemTokens = num("df_anytok");

  const pas = {}, ba = {};
  let hasTokRedeem = false;
  if (type === "blue") {
    const dt = str("df_pas_disc_tag"), dv = num("df_pas_disc_val");
    if (dt && dv > 0) pas.tagDiscounts = { [dt]: dv };
    if (num("df_pas_global_disc") > 0) pas.globalCardDiscount = num("df_pas_global_disc");
    const pr = str("df_pas_rate");
    if (pr === "psy") pas.psyRateBonus = 1;
    if (pr === "trust") pas.trustRateBonus = 1;
    const sp = str("df_pas_special"), mainT = tags[0] || "truth";
    if (sp === "autoDraw2") pas.onPlayTagTriggers = [{ tags: [mainT], includeSelf: false, addSelfTokens: 1, autoDrawPerTokens: 2 }];
    if (sp === "minCost16Draw") pas.onPlayMinCostDraw = { minBaseCost: 16, drawCards: 1 };
    if (sp === "tagStamina2") pas.onPlayTagTriggers = [{ tags: [mainT], includeSelf: false, reward: { stamina: 2 } }];
    if (sp === "tagSanity2") pas.onPlayTagTriggers = [{ tags: [mainT], includeSelf: false, sanityGain: 2 }];
    if (sp === "dupSeat") pas.allowDuplicateAutonomySeat = true;
    if (sp === "cursorPlus1") pas.autonomyCursorBonus = 1;
    if (sp === "discardPlus1") pas.discardStaminaBonus = 1;
    hasTokRedeem = str("df_has_tok_redeem") === "1";

    const actType = str("df_act_cost_type");
    if (actType) {
      if (actType === "opp1") ba.resourcesSpend = { opp: 1 };
      if (actType === "psy1") ba.resourcesSpend = { psy: 1 };
      if (actType === "psy2") ba.resourcesSpend = { psy: 2 };
      if (actType === "clue1") ba.resourcesSpend = { clue: 1 };
      if (actType === "san6") ba.sanitySpend = 6;
      if (actType === "bond10") ba.bondLose = 10;
      if (actType === "tok1") ba.spendSelfTokens = 1;
      if (actType === "tok2") ba.spendSelfTokens = 2;
      if (actType === "tok3") ba.spendSelfTokens = 3;
      const arg = {};
      if (num("df_act_sta") > 0) arg.stamina = num("df_act_sta");
      if (num("df_act_psy") > 0) arg.psy = num("df_act_psy");
      if (num("df_act_clue") > 0) arg.clue = num("df_act_clue");
      if (Object.keys(arg).length) ba.resourcesGain = arg;
      if (num("df_act_san") > 0) ba.sanityGain = num("df_act_san");
      if (num("df_act_bond") > 0) ba.bondGain = num("df_act_bond");
      if (num("df_act_draw") > 0) ba.drawCards = num("df_act_draw");
      if (num("df_act_look") > 0) ba.lookTopPickOne = num("df_act_look");
      if (num("df_act_tok") > 0) ba.addSelfTokens = num("df_act_tok");
    }
  }

  const vp = {};
  if (num("df_vp_fixed") !== 0) vp.fixed = num("df_vp_fixed");
  const dynT = str("df_vp_dyn_type"), div = Math.max(1, num("df_vp_div"));
  if (dynT === "perTag") { vp.perTag = { tag: str("df_vp_tag") || "truth", per: div }; vp.multiplier = 1; }
  if (dynT === "perBond") { vp.perBond = div; vp.multiplier = 1; }
  if (dynT === "perSanity") { vp.perSanity = div; vp.multiplier = 1; }
  if (dynT === "perSettledEvent") { vp.perSettledEvent = div; vp.multiplier = 1; }
  if (dynT === "perAllAutonomySeats") { vp.perAllAutonomySeats = div; vp.multiplier = 1; }
  if (dynT === "perSelfToken") { vp.perSelfToken = div; vp.multiplier = 1; }

  const isBase = packVal === "base";
  const nextCode = str("df_code") || ("C" + (DB.cards.length + 1));
  return {
    id: nextCode, code: nextCode, name: str("df_name") || "未命名",
    pack: isBase ? "base" : "memory", storyEpisode: isBase ? "" : packVal,
    type, cost: num("df_cost"), tags, primaryRoute: str("df_route"),
    hasItemTokens: Boolean(hasTokRedeem || imm.addSelfTokens || ba.addSelfTokens || vp.perSelfToken),
    requirements: req, immediateEffect: imm, passive: pas, blueAction: ba,
    tokenRedeem: hasTokRedeem ? { minTokens: 2, staminaPerToken: 3 } : {},
    vp, memoryQuote: str("df_quote")
  };
}

function runDraftChecks(card) {
  const checks = [];
  const tags = card.tags || [];
  if (tags.includes("psy") && tags.includes("trust")) checks.push({ level: "err", text: "异能与信任双抵扣冲突" });
  if (tags.includes("trust") && card.cost % 3 !== 0) checks.push({ level: "warn", text: `信任牌费用 ${card.cost} 非 3 整倍数` });
  if (card.type === "red" && !tags.includes("event")) checks.push({ level: "err", text: "红牌缺少事件标志" });
  if (card.type === "red" && tags.includes("truth")) checks.push({ level: "err", text: "红牌不可带真相标志" });
  if (card.type !== "red" && tags.includes("event")) checks.push({ level: "err", text: "绿蓝牌不可带事件标志" });
  if ((card.immediateEffect || {}).bondLose && tags.includes("bond")) checks.push({ level: "warn", text: "扣羁绊牌建议剥离羁绊标志" });
  const txt = `${card.name} ${card.memoryQuote}`;
  if (txt.includes("\uff1b") || txt.includes("\u003b")) checks.push({ level: "err", text: "含分号" });
  if (!checks.length) checks.push({ level: "ok", text: "规则校验通过" });
  return checks;
}

window.updateDesignerLive = function() {
  if (!DB) return;
  const card = buildDraftCardFromForm();
  const ev = evaluateCard(card);
  const checks = runDraftChecks(card);

  const drawback = ev.totalCost - MODEL.buyCost - card.cost;
  let recCost = Math.max(0, Math.round((ev.totalNorm / ev.gate.targetRatio) - MODEL.buyCost - drawback));
  if (card.tags.includes("trust") && recCost > 0) recCost = Math.max(3, Math.round(recCost / 3) * 3);

  document.getElementById("liveDraftEvalBox").innerHTML = `
    <div class="box-title"><span>试算评估</span>${ratioBadge(ev)}</div>
    <div class="grid-4" style="margin-bottom:10px;">
      <div class="stat-cell"><div class="stat-k">投入</div><div class="stat-v">${ev.totalCost.toFixed(1)}</div></div>
      <div class="stat-cell"><div class="stat-k">常规产出</div><div class="stat-v">${ev.totalNorm.toFixed(1)}</div></div>
      <div class="stat-cell"><div class="stat-k">大成产出</div><div class="stat-v">${ev.totalHigh.toFixed(1)}</div></div>
      <div class="stat-cell"><div class="stat-k">建议费用</div><div class="stat-v" style="color:var(--primary);">${recCost}</div></div>
    </div>
    <table class="tbl" style="margin-bottom:10px;">
      <tbody>
        ${ev.costItems.map(it => `<tr><td><span class="badge b-red">投入</span></td><td>${escapeHtml(it.label)}</td><td>-${it.val.toFixed(2)}</td></tr>`).join("")}
        ${ev.outItems.map(it => `<tr><td><span class="badge b-green">${escapeHtml(it.cat)}</span></td><td>${escapeHtml(it.label)}</td><td>+${it.val.toFixed(2)}</td></tr>`).join("")}
      </tbody>
    </table>
    <div>${checks.map(c => `<div class="check-row"><span class="dot dot-${c.level}"></span><span>${escapeHtml(c.text)}</span></div>`).join("")}</div>
  `;
  renderBasket();
};

window.loadCardIntoDesigner = function(code) {
  const c = DB.cards.find(x => x.code === code);
  if (!c) return;
  closeCardDrawer();
  switchMainTab("tab-designer");
  const setVal = (id, v) => { const el = document.getElementById(id); if (el) el.value = v; };
  setVal("df_code", c.code + "_改"); setVal("df_name", c.name); setVal("df_type", c.type); setVal("df_cost", c.cost);
  setVal("df_pack", c.pack === "base" ? "base" : (c.storyEpisode || "Episode-01"));
  setVal("df_route", c.primaryRoute || "truth");
  document.querySelectorAll(".df-tag-chk").forEach(chk => { chk.checked = (c.tags || []).includes(chk.value); });

  const req = c.requirements || {};
  setVal("df_req_truth", req.minTruth || 0);
  setVal("df_req_tag_key", req.minTag ? req.minTag.tag : "");
  setVal("df_req_tag_cnt", req.minTag ? req.minTag.count : 0);
  setVal("df_req_min_san", req.minSanity || 0); setVal("df_req_max_san", req.maxSanity || 0);
  setVal("df_req_min_bond", req.minBond || 0); setVal("df_req_max_bond", req.maxBond || 0);
  setVal("df_req_auth", req.minAuthority || 0);
  setVal("df_req_min_chaos", req.minChaos || 0); setVal("df_req_max_chaos", req.maxChaos || 0);
  setVal("df_req_rel", req.minPersonRelations || 0);

  const imm = c.immediateEffect || {};
  ["physique","compute","charm","freedom","perception","scheme"].forEach(k => setVal("df_att_" + k, (imm.attributes || {})[k] || 0));
  ["stamina","psy","trust","opp","clue","hazard"].forEach(k => setVal("df_res_" + k, (imm.resourcesGain || {})[k] || 0));
  setVal("df_san_gain", imm.sanityGain || 0); setVal("df_san_spend", imm.sanitySpend || 0);
  setVal("df_bond_gain", imm.bondGain || 0); setVal("df_bond_lose", imm.bondLose || 0);
  setVal("df_draw", imm.drawCards || 0); setVal("df_look", imm.lookTopPickOne || 0);
  setVal("df_exp", imm.expValue || 0); setVal("df_light", imm.lightMapNodes || 0);
  setVal("df_auth", imm.advanceAuthority || 0); setVal("df_chaos", imm.advanceChaos || 0);
  setVal("df_autolim", imm.extraAutonomyLimit || 0);
  setVal("df_freeseat", imm.freeRelationCategory ? 1 : 0);
  setVal("df_settleseat", imm.settleOwnAutonomyBonus ? 1 : 0);
  setVal("df_selftok", imm.addSelfTokens || 0); setVal("df_anytok", imm.addAnyItemTokens || 0);

  const pas = c.passive || {}, tdKeys = Object.keys(pas.tagDiscounts || {});
  setVal("df_pas_disc_tag", tdKeys[0] || "");
  setVal("df_pas_disc_val", tdKeys[0] ? pas.tagDiscounts[tdKeys[0]] : 0);
  setVal("df_pas_global_disc", pas.globalCardDiscount || 0);
  setVal("df_pas_rate", pas.psyRateBonus ? "psy" : (pas.trustRateBonus ? "trust" : ""));
  setVal("df_pas_special", "");
  setVal("df_has_tok_redeem", (c.tokenRedeem && c.tokenRedeem.minTokens) ? "1" : "0");

  const ba = c.blueAction || {};
  ["sta","psy","clue","san","bond","draw","look","tok"].forEach(k => setVal("df_act_" + k, 0));
  if (!Object.keys(ba).length) setVal("df_act_cost_type", "");
  else {
    const rs = ba.resourcesSpend || {};
    if (rs.opp === 1) setVal("df_act_cost_type", "opp1");
    else if (rs.psy === 1) setVal("df_act_cost_type", "psy1");
    else if (rs.psy === 2) setVal("df_act_cost_type", "psy2");
    else if (rs.clue === 1) setVal("df_act_cost_type", "clue1");
    else if (ba.sanitySpend) setVal("df_act_cost_type", "san6");
    else if (ba.bondLose) setVal("df_act_cost_type", "bond10");
    else if (ba.spendSelfTokens === 1) setVal("df_act_cost_type", "tok1");
    else if (ba.spendSelfTokens === 2) setVal("df_act_cost_type", "tok2");
    else if (ba.spendSelfTokens === 3) setVal("df_act_cost_type", "tok3");
    else setVal("df_act_cost_type", "free");
    const srcEf = (ba.chooseOne && ba.chooseOne[0]) ? (ba.chooseOne[0].effect || {}) : ba;
    const brg = srcEf.resourcesGain || {};
    setVal("df_act_sta", brg.stamina || 0); setVal("df_act_psy", brg.psy || 0); setVal("df_act_clue", brg.clue || 0);
    setVal("df_act_san", srcEf.sanityGain || 0); setVal("df_act_bond", srcEf.bondGain || 0);
    setVal("df_act_draw", srcEf.drawCards || 0); setVal("df_act_look", srcEf.lookTopPickOne || 0); setVal("df_act_tok", srcEf.addSelfTokens || 0);
  }

  const vp = c.vp || {};
  setVal("df_vp_fixed", vp.fixed || 0);
  if (vp.perTag) {
    setVal("df_vp_dyn_type", "perTag");
    setVal("df_vp_tag", typeof vp.perTag === "object" ? vp.perTag.tag : vp.perTag);
    setVal("df_vp_div", typeof vp.perTag === "object" ? (vp.perTag.per || 2) : (vp.multiplier || 2));
  } else if (vp.perBond) { setVal("df_vp_dyn_type", "perBond"); setVal("df_vp_div", vp.perBond); }
  else if (vp.perSanity) { setVal("df_vp_dyn_type", "perSanity"); setVal("df_vp_div", vp.perSanity); }
  else if (vp.perSettledEvent) { setVal("df_vp_dyn_type", "perSettledEvent"); setVal("df_vp_div", vp.perSettledEvent); }
  else if (vp.perAllAutonomySeats) { setVal("df_vp_dyn_type", "perAllAutonomySeats"); setVal("df_vp_div", vp.perAllAutonomySeats); }
  else if (vp.perSelfToken) { setVal("df_vp_dyn_type", "perSelfToken"); setVal("df_vp_div", vp.perSelfToken); }
  else setVal("df_vp_dyn_type", "");

  setVal("df_quote", c.memoryQuote || "");
  updateDesignerLive();
};

function saveBasket() { try { localStorage.setItem("whiteroom_draft_basket_v24", JSON.stringify(DRAFT_BASKET)); } catch (e) {} }

function renderBasket() {
  const box = document.getElementById("basketBox");
  const n = DRAFT_BASKET.length;
  if (!n) {
    box.innerHTML = `<div class="box-title" style="margin:0;"><span>暂存篮</span><span class="badge b-muted">0</span></div>`;
    return;
  }
  box.innerHTML = `
    <div class="box-title">
      <span>暂存篮 · ${n} 张</span>
      <div style="display:flex;gap:6px;">
        <button class="btn" onclick="copyBasketJson()">复制 JSON</button>
        <button class="btn btn-danger" onclick="clearBasket()">清空</button>
      </div>
    </div>
    <table class="tbl">
      <thead><tr><th>卡牌</th><th>牌型</th><th>费用</th><th>标志</th><th>比值</th><th></th></tr></thead>
      <tbody>
        ${DRAFT_BASKET.map((c, idx) => `<tr>
          <td><b>${escapeHtml(c.code + " · " + c.name)}</b></td>
          <td>${typeBadge(c.type)}</td>
          <td>${c.cost}</td>
          <td><div class="tag-row">${tagPills(c.tags)}</div></td>
          <td>${ratioBadge(evaluateCard(c))}</td>
          <td><button class="btn" style="padding:2px 7px;font-size:11.5px;" onclick="removeBasketItem(${idx})">删</button></td>
        </tr>`).join("")}
      </tbody>
    </table>
  `;
}

window.removeBasketItem = function(idx) { DRAFT_BASKET.splice(idx, 1); saveBasket(); renderBasket(); };
window.clearBasket = function() { DRAFT_BASKET = []; saveBasket(); renderBasket(); };
window.copyBasketJson = function() { navigator.clipboard.writeText(JSON.stringify(DRAFT_BASKET, null, 2)); };

document.getElementById("addBasketBtn").addEventListener("click", () => {
  const card = buildDraftCardFromForm();
  const idx = DRAFT_BASKET.findIndex(x => x.code === card.code);
  if (idx >= 0) DRAFT_BASKET[idx] = card; else DRAFT_BASKET.push(card);
  saveBasket(); renderBasket();
});
document.getElementById("copySingleJsonBtn").addEventListener("click", () => {
  navigator.clipboard.writeText(JSON.stringify(buildDraftCardFromForm(), null, 2));
});
document.getElementById("clearDraftFormBtn").addEventListener("click", () => {
  document.getElementById("cloneCardSelect").value = "";
  document.querySelectorAll("#tab-designer input[type='number']").forEach(el => {
    el.value = el.id === "df_cost" ? 12 : (el.id === "df_vp_div" ? 2 : 0);
  });
  document.getElementById("df_code").value = "C" + ((DB ? DB.cards.length : 235) + 1 + DRAFT_BASKET.length);
  document.getElementById("df_name").value = "新卡牌";
  document.getElementById("df_vp_dyn_type").value = "";
  document.getElementById("df_act_cost_type").value = "";
  document.getElementById("df_pas_special").value = "";
  document.getElementById("df_pas_disc_tag").value = "";
  document.getElementById("df_pas_rate").value = "";
  updateDesignerLive();
});

// 导航与搜索事件
function switchMainTab(tabId) {
  document.querySelectorAll("#mainTabs .nav-tab").forEach(btn => btn.classList.toggle("active", btn.dataset.tab === tabId));
  document.querySelectorAll(".tab-pane").forEach(pane => pane.classList.toggle("hidden", pane.id !== tabId));
}

function setGlobalSearchQuery(val, showPop) {
  GLOBAL_SEARCH_QUERY = (val || "").trim();
  const inp = document.getElementById("globalSearchInput");
  if (inp.value !== val) inp.value = val;
  document.getElementById("globalSearchClearBtn").classList.toggle("hidden", !GLOBAL_SEARCH_QUERY);
  if (GLOBAL_SEARCH_QUERY && ROUTE_VIEW_MODE === "route") SELECTED_ROUTE_ID = "__ALL__";
  else if (!GLOBAL_SEARCH_QUERY && !ONLY_CHANGED_CARDS && SELECTED_ROUTE_ID === "__ALL__") SELECTED_ROUTE_ID = "truth";
  renderRoutesTab();
  renderTableTab();
  if (showPop) renderSearchDropdown();
  else document.getElementById("globalSearchDropdown").classList.remove("open");
}

window.resetGlobalSearchAndFilter = function() {
  ONLY_CHANGED_CARDS = false;
  document.getElementById("onlyChangedToggleBtn").classList.remove("active");
  setGlobalSearchQuery("", false);
};

document.getElementById("globalSearchInput").addEventListener("input", (e) => setGlobalSearchQuery(e.target.value, true));
document.getElementById("globalSearchInput").addEventListener("focus", () => { if (GLOBAL_SEARCH_QUERY) renderSearchDropdown(); });
document.getElementById("globalSearchClearBtn").addEventListener("click", () => {
  setGlobalSearchQuery("", false);
  document.getElementById("globalSearchInput").focus();
});

document.getElementById("onlyChangedToggleBtn").addEventListener("click", () => {
  ONLY_CHANGED_CARDS = !ONLY_CHANGED_CARDS;
  document.getElementById("onlyChangedToggleBtn").classList.toggle("active", ONLY_CHANGED_CARDS);
  if (ONLY_CHANGED_CARDS && ROUTE_VIEW_MODE === "route") SELECTED_ROUTE_ID = "__ALL__";
  else if (!ONLY_CHANGED_CARDS && !GLOBAL_SEARCH_QUERY && SELECTED_ROUTE_ID === "__ALL__") SELECTED_ROUTE_ID = "truth";
  renderRoutesTab();
  renderTableTab();
});

document.getElementById("crossToggleBtn").addEventListener("click", () => {
  INCLUDE_CROSS = !INCLUDE_CROSS;
  renderRoutesTab();
});

document.addEventListener("click", (e) => {
  const wrap = document.getElementById("globalSearchWrap");
  if (wrap && !wrap.contains(e.target)) document.getElementById("globalSearchDropdown").classList.remove("open");
});

document.addEventListener("keydown", (e) => {
  const tag = (document.activeElement && document.activeElement.tagName) || "";
  if (e.key === "/" && tag !== "INPUT" && tag !== "TEXTAREA" && tag !== "SELECT") {
    e.preventDefault();
    document.getElementById("globalSearchInput").focus();
  } else if (e.key === "Escape") {
    document.getElementById("globalSearchDropdown").classList.remove("open");
    if (document.getElementById("cardDrawer").classList.contains("open")) closeCardDrawer();
  }
});

document.querySelectorAll("#mainTabs .nav-tab").forEach(btn => btn.addEventListener("click", () => switchMainTab(btn.dataset.tab)));
document.querySelectorAll("#poolSelector .seg-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    ACTIVE_POOL = btn.dataset.pool;
    document.querySelectorAll("#poolSelector .seg-btn").forEach(b => b.classList.toggle("active", b === btn));
    refreshAllViews();
  });
});
document.querySelectorAll("#routeModeGroup .seg-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    ROUTE_VIEW_MODE = btn.dataset.rmode;
    document.querySelectorAll("#routeModeGroup .seg-btn").forEach(b => b.classList.toggle("active", b === btn));
    renderRoutesTab();
  });
});
["tblRouteFilter","tblTypeFilter","tblOriginFilter","tblCondFilter","tblSort"].forEach(id => {
  document.getElementById(id).addEventListener("change", renderTableTab);
});
document.getElementById("zeroBondToggle").addEventListener("change", (e) => { MODEL.zeroBondMode = e.target.checked; refreshAllViews(); });
document.getElementById("resetModelBtn").addEventListener("click", () => {
  MODEL = Object.assign({}, DEFAULT_MODEL);
  document.getElementById("zeroBondToggle").checked = false;
  initModelInputs(); refreshAllViews();
});

function refreshAllViews() {
  if (!DB) return;
  renderRoutesTab();
  renderTableTab();
  renderModelTab();
  updateDesignerLive();
}

// 仅在打开或手动刷新页面时加载一次最新 game_data.json，不做后台定时轮询
(async function initOnceOnLoad() {
  if (window.location.protocol !== "file:") {
    try {
      const resp = await fetch("../godot/data/game_data.json", { cache: "no-store" });
      if (resp.ok) {
        const data = await resp.json();
        if (data && Array.isArray(data.cards)) {
          ingestGameData(data);
          return;
        }
      }
    } catch (e) {}
  }
  if (window.__WHITEROOM_LIVE_GAME_DATA__) {
    ingestGameData(window.__WHITEROOM_LIVE_GAME_DATA__);
  } else {
    ingestGameData(EMBEDDED_FALLBACK_DATA);
  }
})();
</script>
</body>
</html>
"""


def _classify_primary_route_py(card, card_meta):
    hint = (card_meta or {}).get(card.get("code"), {})
    tags = card.get("tags") or []
    imm = card.get("immediateEffect") or {}
    pas = card.get("passive") or {}
    act = card.get("blueAction") or {}
    vp = card.get("vp") or {}
    req = card.get("requirements") or {}

    pt = vp.get("perTag")
    pt_tag = pt.get("tag") if isinstance(pt, dict) else pt
    is_bond_scorer = bool(vp.get("perBond") or pt_tag == "bond")
    primary_route = ""
    if imm.get("bondLose") or act.get("bondLose"):
        primary_route = "bond_spend"
    elif (
        is_bond_scorer
        or (imm.get("bondGain", 0) >= 15)
        or (act.get("bondGain", 0) >= 8 and not card.get("hasItemTokens"))
        or ("maxBond" in req)
        or (req.get("minBond", 0) >= 25)
    ):
        primary_route = "bond_high"
    elif (imm.get("sanitySpend") or act.get("sanitySpend") or ("maxSanity" in req)) and not card.get("hasItemTokens"):
        primary_route = "sanity_spend"
    elif imm.get("sanityGain") or act.get("sanityGain") or vp.get("perSanity") or (req.get("minSanity", 0) >= 70 and not imm.get("sanitySpend")):
        primary_route = "sanity_high"
    elif (
        (card.get("hasItemTokens") and not card.get("isAutoDrawCounter"))
        or imm.get("addAnyItemTokens")
        or ((pas.get("tagDiscounts") or {}).get("item"))
        or pas.get("dailyFirstItemRedeemBonus")
        or pas.get("onAnyItemTokenGained")
    ):
        primary_route = "item"
    elif hint.get("primaryRoute") and hint.get("primaryRoute") not in {"bond_spend", "sanity_spend"}:
        primary_route = hint["primaryRoute"]

    if not primary_route:
        if "truth" in tags:
            primary_route = "truth"
        elif "item" in tags or card.get("hasItemTokens"):
            primary_route = "item"
        elif "psy" in tags:
            primary_route = "psy"
        elif "trust" in tags:
            primary_route = "trust"
        elif "bond" in tags:
            primary_route = "bond_high"
        elif "sanity" in tags:
            primary_route = "sanity_high"
        elif "outside" in tags or "freedom" in tags:
            primary_route = "outside_freedom"
        elif "place" in tags or "clue" in tags:
            primary_route = "place_clue"
        else:
            primary_route = "scheme_event"
    return primary_route


def _classify_route_tier_py(card, card_meta):
    hint = (card_meta or {}).get(card.get("code"), {})
    vp = card.get("vp") or {}
    req = card.get("requirements") or {}
    has_dyn_vp = bool(
        vp.get("perTag")
        or vp.get("perBond")
        or vp.get("perSanity")
        or vp.get("perSettledEvent")
        or vp.get("perAllAutonomySeats")
        or vp.get("perSelfToken")
    )
    route_tier = hint.get("routeTier") or ""
    if not route_tier:
        if has_dyn_vp or (vp.get("fixed") or 0) >= 4:
            route_tier = "finisher"
        else:
            if card.get("type") == "blue":
                route_tier = "engine"
            elif len(req) > 0 or card.get("cost", 0) >= 13:
                route_tier = "mid"
            else:
                route_tier = "base"
    if card.get("type") == "blue" and not has_dyn_vp and route_tier == "mid":
        route_tier = "engine"
    return route_tier


def sync_markdown_route_overview(gd, meta_cache):
    from card_text_synthesizer import SEMI_ASCII, SEMI_FULLWIDTH

    labels = gd.get("labels") or {}
    t_lab = labels.get("tags") or {}
    panels = (gd.get("balanceConfig") or {}).get("autonomyPanels") or []
    cards = gd.get("cards") or []
    ver = gd.get("version", "2.4.7")
    card_meta = (meta_cache or {}).get("cardMeta") or {}

    route_buckets = {
        r["id"]: {"def": r, "tiers": {"base": [], "engine": [], "mid": [], "finisher": []}, "total": 0}
        for r in ROUTE_DEFINITIONS
    }

    for c in cards:
        rid = _classify_primary_route_py(c, card_meta)
        rtier = _classify_route_tier_py(c, card_meta)
        bucket = route_buckets.get(rid) or route_buckets["scheme_event"]
        if rtier not in bucket["tiers"]:
            rtier = "base"
        bucket["tiers"][rtier].append(c)
        bucket["total"] += 1

    counts_expr = " + ".join(str(route_buckets[r["id"]]["total"]) for r in ROUTE_DEFINITIONS)
    lines = [
        f"# 白屋流派体系划分、组件梯队与角色天赋配合总览（{len(cards)}卡 v{ver} 实时同步版）",
        "",
        (
            f"本文档由 `../godot/data/game_data.json` 实机唯一真源自动同步生成，"
            f"将全部 **{len(cards)} 张卡牌** 按非对称中盘滚雪球与终局机制划分为 **{len(ROUTE_DEFINITIONS)} 条构筑路线**"
            f"（`{counts_expr} = {len(cards)}` 张，零重复、零遗漏）。"
        ),
        "",
        "---",
        "",
        "## 一、十一条构筑路线宏观总览表",
        "",
        "| 序号 | 构筑路线名称 | 主归属张数 | 核心标志 | 夜间支撑属性 | 适配角色 | 联动外围面板 | 关联里程碑与奖项 |",
        "| :---: | :--- | :---: | :---: | :---: | :--- | :--- | :--- |",
    ]

    for idx, r in enumerate(ROUTE_DEFINITIONS, 1):
        b = route_buckets[r["id"]]
        ctags_cn = "·".join(t_lab.get(tg, tg) for tg in r["coreTags"])
        attrs_cn = "·".join(r["coreAttrs"])
        roles_cn = "、".join(r["roles"])
        panels_cn = "、".join(r["panels"])
        ma_cn = "、".join(list(r["milestones"]) + list(r["awards"]))
        lines.append(
            f"| {idx} | **{r['name']}** | `{b['total']}` 张 | {ctags_cn} | {attrs_cn} | {roles_cn} | {panels_cn} | {ma_cn} |"
        )

    lines.extend([
        "",
        "---",
        "",
        "## 二、十一条构筑路线逐项拆解与四级组件梯队",
    ])

    tier_titles = [
        ("base", "第一梯队：无门槛基础发育与铺垫牌"),
        ("engine", "第二梯队：常驻减费、充能、抽牌与中盘滚雪球蓝牌"),
        ("mid", "第三梯队：中门槛过渡、反转与全局突破牌"),
        ("finisher", "第四梯队：高门槛终局收官与因果力核心牌"),
    ]
    type_cn_map = {"green": "绿牌", "blue": "蓝牌", "red": "红牌"}

    for idx, r in enumerate(ROUTE_DEFINITIONS, 1):
        b = route_buckets[r["id"]]
        ma_cn = "、".join(list(r["milestones"]) + list(r["awards"]))
        lines.extend([
            "",
            f"### {idx}. {r['name']}（主归属 `{b['total']}` 张）",
            f"- **适配角色**：{'、'.join(r['roles'])}",
            f"- **适配天赋**：{'、'.join(r['talents'])}",
            f"- **联动外围面板**：{'、'.join(r['panels'])}",
            f"- **关联里程碑与奖项**：{ma_cn}",
        ])
        for tkey, tlabel in tier_titles:
            tcards = b["tiers"][tkey]
            lines.append(f"- **{tlabel}（`{len(tcards)}` 张）**：")
            for c in tcards:
                pack_lbl = "基础包" if c.get("pack") == "base" else (c.get("storyEpisode") or "扩展")
                ctype = type_cn_map.get(c.get("type", "green"), "绿牌")
                ctags = "·".join(t_lab.get(tg, tg) for tg in (c.get("tags") or [])) or "无"
                cui = synthesize_card_clean_ui(c, labels, panels, allow_legacy_snapshot=False)
                segs = []
                if cui["reqText"]:
                    segs.append(f"条件：{cui['reqText']}")
                if cui["immediateText"]:
                    segs.append(f"打出：{cui['immediateText']}")
                if cui["passiveText"]:
                    segs.append(f"被动：{cui['passiveText']}")
                if cui["actionText"]:
                    segs.append(f"行动：{cui['actionText']}")
                if cui["redeemText"]:
                    segs.append(f"兑现：{cui['redeemText']}")
                if cui["vpText"]:
                    segs.append(f"终局：{cui['vpText']}")
                eff_str = " / ".join(segs) or "无"
                lines.append(f"  - `{c['code']} {c['name']}`（{pack_lbl} · {ctype} · `{c.get('cost', 0)}` 费 · `{ctags}`）：{eff_str}")

    md_content = "\n".join(lines) + "\n"
    assert SEMI_ASCII not in md_content and SEMI_FULLWIDTH not in md_content, "02 流派总览生成结果包含违规分号"
    with open(ROUTE_MD_PATH, "w", encoding="utf-8") as f:
        f.write(md_content)


def sync_markdown_master_table(gd, meta_cache):
    from verify_balance import S1_EPS, evaluate_card
    from card_text_synthesizer import SEMI_ASCII, SEMI_FULLWIDTH, strip_leading_prefix

    labels = gd.get("labels") or {}
    t_lab = labels.get("tags") or {}
    a_lab = labels.get("attributes") or {}
    r_lab = labels.get("resources") or {}
    panels = (gd.get("balanceConfig") or {}).get("autonomyPanels") or []
    cards = gd.get("cards") or []
    roles = gd.get("roles") or []
    talents = gd.get("talents") or []
    outside_nodes = gd.get("outsideNodes") or []
    ver = gd.get("version", "2.4.7")

    base_cnt = sum(1 for c in cards if c.get("pack") == "base")
    s1_mem_cnt = sum(1 for c in cards if c.get("storyEpisode") in S1_EPS)
    s1_pool = [c for c in cards if c.get("pack") == "base" or c.get("storyEpisode") in S1_EPS]
    exp_cnt = len(cards) - len(s1_pool)
    last_code = cards[-1]["code"] if cards else "C235"

    route_name_map = {r["id"]: r["name"] for r in ROUTE_DEFINITIONS}
    chapter_map = {ch["key"]: ch["title"] for ch in (gd.get("memoryChapters") or []) if isinstance(ch, dict) and ch.get("key")}
    card_meta = (meta_cache or {}).get("cardMeta") or {}

    lines = [
        f"# 白屋角色天赋与全卡数值及原著词源总表（v{ver} 实时同步版）",
        "",
        (
            f"本表由 `../godot/data/game_data.json` 实机唯一权威真源直接生成。"
            f"全表涵盖 **{len(roles)} 名角色（`R01 ～ R0{len(roles)}`）**、**{len(talents)} 项起始天赋（`T01 ～ T{len(talents):02d}`）**、"
            f"**{len(outside_nodes)} 处院外探明坐标** 与 **{len(cards)} 张卡牌（`C01 ～ {last_code}`）**，"
            f"其中通用基础牌包 `{base_cnt}` 张、第一卷六幕主线记忆 `{s1_mem_cnt}` 张（与基础包组成 `{len(s1_pool)}` 张第一卷标准池）、四套外传扩展 `{exp_cnt}` 张。"
        ),
        "",
        "---",
        "",
        f"## 一、{len(roles)} 名可选角色实机面板总表（`R01 ～ R0{len(roles)}`）",
        "",
        "| 编号 | 角色名称 | 起始体力 | 起始理智 | 固有标志 | 起始属性与资源 | 专属被动或每日主动技能 | 牌面台词 |",
        "| :--- | :--- | :---: | :---: | :---: | :--- | :--- | :--- |",
    ]

    for r in roles:
        rcode = r["code"]
        rname = r["name"]
        sta = r.get("startingStamina", 40)
        san = r.get("startingSanity", 60)
        rtags = "·".join(t_lab.get(t, t) for t in (r.get("tags") or [])) or "无"
        ar_parts = []
        for ak, av in (r.get("startingAttributes") or {}).items():
            if av > 0:
                ar_parts.append(f"{a_lab.get(ak, ak)}+{av}")
            elif av < 0:
                ar_parts.append(f"{a_lab.get(ak, ak)}{av}")
        for rk, rv in (r.get("startingResources") or {}).items():
            if rk != "stamina" and rv != 0:
                sign = "+" if rv > 0 else ""
                ar_parts.append(f"{r_lab.get(rk, rk)}{sign}{rv}")
        ar_str = "、".join(ar_parts) or "无"
        rui = r.get("uiText") or {}
        if rui.get("passiveText"):
            skill_str = str(rui["passiveText"]).strip()
        elif rui.get("actionText"):
            skill_str = strip_leading_prefix(rui["actionText"], ("行动：", "行动（每日1次）："))
        else:
            skill_str = synthesize_role_skill_text(r, labels, panels)
        rquote = str(r.get("quote") or r.get("memoryQuote") or "").strip()
        lines.append(f"| `{rcode}` | **{rname}** | `{sta}` | `{san}` | {rtags} | {ar_str} | {skill_str} | {rquote} |")

    lines.extend([
        "",
        "---",
        "",
        f"## 二、{len(talents)} 项起始天赋实机数值总表（`T01 ～ T{len(talents):02d}`）",
        "",
        "| 编号 | 天赋名称 | 自带标志 | 开局即时效果 | 牌面台词 |",
        "| :--- | :--- | :---: | :--- | :--- |",
    ])

    for t in talents:
        tcode = t["code"]
        tname = t["name"]
        ttags = "·".join(t_lab.get(tg, tg) for tg in (t.get("tags") or [])) or "无"
        teff = synthesize_talent_effect_text(t, labels)
        tquote = str(t.get("quote") or t.get("memoryQuote") or "").strip()
        lines.append(f"| `{tcode}` | **{tname}** | {ttags} | {teff} | {tquote} |")

    lines.extend([
        "",
        "---",
        "",
        f"## 三、{len(cards)} 卡全牌库逐卡数值、路线、效果与原著词源总表（`C01 ～ {last_code}`）",
        "",
        "| 编号 | 牌名 | 牌型 | 费用 | 牌面标志 | 主路线 | 前置条件 | 完整实机效果与终局因果力 | 总投入 / 常规产出（比值） | 牌包与原著具体场景出处 |",
        "| :--- | :--- | :---: | :---: | :--- | :---: | :--- | :--- | :---: | :--- |",
    ])

    type_cn_map = {"green": "绿牌", "blue": "蓝牌", "red": "红牌"}
    for c in cards:
        ccode = c["code"]
        cname = c["name"]
        ctype = type_cn_map.get(c.get("type", "green"), "绿牌")
        ccost = c.get("cost", 0)
        ctags = "·".join(t_lab.get(tg, tg) for tg in (c.get("tags") or [])) or "无"
        proute_id = _classify_primary_route_py(c, card_meta)
        proute_cn = route_name_map.get(proute_id, "真相")
        cui = synthesize_card_clean_ui(c, labels, panels, allow_legacy_snapshot=False)
        req_str = cui["reqText"] or "无"

        eff_segs = []
        if cui["immediateText"]:
            eff_segs.append(f"打出：{cui['immediateText']}")
        if cui["passiveText"]:
            eff_segs.append(f"被动：{cui['passiveText']}")
        if cui["actionText"]:
            eff_segs.append(f"行动：{cui['actionText']}")
        if cui["redeemText"]:
            eff_segs.append(f"兑现：{cui['redeemText']}")
        if cui["vpText"]:
            eff_segs.append(f"**终局：{cui['vpText']}**")
        eff_str = " / ".join(eff_segs) or "无"

        tc, ov, ratio = evaluate_card(c, s1_pool)
        val_str = f"`{tc:.1f}` / `{ov:.1f}`（`{ratio:.2f}x`）"

        hint = card_meta.get(ccode) or {}
        origin = hint.get("origin") or {}
        full_sub_cat = "通用基础牌包" if c.get("pack") == "base" else (chapter_map.get(c.get("storyEpisode", "")) or c.get("storyEpisode") or "记忆牌包")
        scene_raw = str(origin.get("scene") or "").strip()
        if c.get("pack") == "base":
            if scene_raw.startswith(("通用基础牌包", "基础牌包", "第一幕", "第二幕", "第三幕", "第四幕", "第五幕", "第六幕", "第七幕", "旧卷", "第二卷", "番外", "旧稿")):
                scene_str = scene_raw
            elif scene_raw:
                scene_str = f"通用基础牌包 · {scene_raw}"
            else:
                scene_str = full_sub_cat
        else:
            scene_str = scene_raw or full_sub_cat

        lines.append(
            f"| `{ccode}` | **{cname}** | {ctype} | `{ccost}` | {ctags} | {proute_cn} | {req_str} | {eff_str} | {val_str} | {scene_str} |"
        )

    md_content = "\n".join(lines) + "\n"
    assert SEMI_ASCII not in md_content and SEMI_FULLWIDTH not in md_content, "03 总表生成结果包含违规分号"
    with open(MASTER_MD_PATH, "w", encoding="utf-8") as f:
        f.write(md_content)


def build_all():
    gd, ui_bundle, digest, _ = sync_live_js()
    meta_cache = load_or_build_meta_cache()
    sync_markdown_route_overview(gd, meta_cache)
    sync_markdown_master_table(gd, meta_cache)
    baseline_v240 = load_v240_baseline(
        gd.get("labels"),
        (gd.get("balanceConfig") or {}).get("autonomyPanels"),
    )

    html = (
        HTML_TEMPLATE
        .replace("__GAME_VERSION__", str(gd.get("version", "2.4.7")))
        .replace("__ROUTE_DEFS_JSON__", json.dumps(ROUTE_DEFINITIONS, ensure_ascii=False))
        .replace("__CARD_META_JSON__", json.dumps(meta_cache.get("cardMeta", {}), ensure_ascii=False))
        .replace("__BASELINE_V240_JSON__", json.dumps(baseline_v240, ensure_ascii=False))
        .replace("__SYNTH_UI_BUNDLE_JSON__", json.dumps(ui_bundle, ensure_ascii=False))
        .replace("__FALLBACK_GAME_DATA_JSON__", json.dumps(gd, ensure_ascii=False))
    )

    with open(WORKBENCH_MAIN_HTML, "w", encoding="utf-8") as f:
        f.write(html)
    if os.path.exists(os.path.dirname(ARTIFACT_HTML)):
        with open(ARTIFACT_HTML, "w", encoding="utf-8") as f:
            f.write(html)

    bat_content = (
        "@echo off\r\n"
        "chcp 65001 >nul\r\n"
        "cd /d \"%~dp0\"\r\n"
        "python sync_workbench_live.py --serve\r\n"
    )
    with open(LAUNCHER_BAT_PATH, "w", encoding="utf-8") as f:
        f.write(bat_content)

    print(f"[OK] 已生成极简卡牌策划台 (v{gd.get('version')} | {len(gd.get('cards', []))} 张卡 | hash={digest})")


class NoCacheRepoHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=REPO_ROOT, **kwargs)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate, max-age=0")
        self.send_header("Pragma", "no-cache")
        super().end_headers()

    def log_message(self, format, *args):
        pass


def serve_live(port=18765, open_browser=True):
    build_all()
    last_mtime = os.path.getmtime(GAME_DATA_PATH)

    def watcher():
        nonlocal last_mtime
        while True:
            time.sleep(2.0)
            try:
                cur = os.path.getmtime(GAME_DATA_PATH)
                if cur != last_mtime:
                    last_mtime = cur
                    sync_live_js()
            except Exception:
                pass

    t = threading.Thread(target=watcher, daemon=True)
    t.start()

    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(("127.0.0.1", port), NoCacheRepoHandler) as httpd:
        url = f"http://127.0.0.1:{port}/数值与单卡设计/04_白屋实时流派机制与数值策划工作台.html"
        print(f"服务已就绪: {url}", flush=True)
        if open_browser:
            try:
                webbrowser.open(url)
            except Exception:
                pass
        httpd.serve_forever()


if __name__ == "__main__":
    if "--serve" in sys.argv:
        serve_live(open_browser=("--no-open" not in sys.argv))
    else:
        build_all()
