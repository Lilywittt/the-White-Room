# -*- coding: utf-8 -*-
"""
白屋实时流派机制与数值策划工作台 · 实时数据桥接与工作台构建服务
唯一权威数据源：../godot/data/game_data.json
用法：
  1. python sync_workbench_live.py          # 同步生成 godot/data/game_data_live.js 与纯亮色实时工作台 HTML
  2. python sync_workbench_live.py --serve  # 启动本地零缓存实时热更新服务并自动打开浏览器
"""
import hashlib
import http.server
import json
import os
import re
import shutil
import socketserver
import subprocess
import sys
import threading
import time
import webbrowser

HERE = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.normpath(os.path.join(HERE, ".."))
GAME_DATA_PATH = os.path.join(REPO_ROOT, "godot", "data", "game_data.json")
LIVE_JS_PATH = os.path.join(REPO_ROOT, "godot", "data", "game_data_live.js")
WORKBENCH_MAIN_HTML = os.path.join(HERE, "04_白屋实时流派机制与数值策划工作台.html")
WORKBENCH_COMPAT_HTML = os.path.join(HERE, "04_白屋204卡流派机制与数值策划工作台.html")
LAUNCHER_BAT_PATH = os.path.join(HERE, "启动实时策划工作台.bat")
LEGACY_META_CACHE = os.path.join(HERE, ".workbench_meta_cache.json")
ARTIFACT_HTML = r"C:\Users\Lilywit\.gemini\antigravity\brain\741ce441-7f1b-42f1-aafe-f908d7752c38\whiteroom_design_workbench.html"

NEW_CARD_META = {
    "C205": {"primaryRoute": "scheme_event", "routeTier": "engine", "scene": "第五幕【1.5.3】紧急险情下借救援规程周旋调度换取喘息体力"},
    "C206": {"primaryRoute": "item", "routeTier": "engine", "scene": "通用基础牌包 · 病房日常器物与行为（走廊送餐手推车夹层递送物件）"},
    "C207": {"primaryRoute": "item", "routeTier": "engine", "scene": "通用基础牌包 · 病房日常器物与行为（熄灯查房后借黑暗悄悄清点储备物件）"},
    "C208": {"primaryRoute": "item", "routeTier": "engine", "scene": "通用基础牌包 · 病房日常器物与行为（病号服暗袋藏匿关键小物件随时周转）"},
    "C209": {"primaryRoute": "truth", "routeTier": "engine", "scene": "通用基础牌包 · 临床心理与推演方法（多源线索与真相记录交叉比对抽丝剥茧）"},
    "C210": {"primaryRoute": "trust", "routeTier": "engine", "scene": "通用基础牌包 · 病房日常器物与行为（顺应话事人话锋借交谈空当摸清动向）"},
    "C211": {"primaryRoute": "bond_high", "routeTier": "mid", "scene": "第四幕【1.4.4】隔阂冰释后重拾彼此信任与心理支撑"},
    "C212": {"primaryRoute": "trust", "routeTier": "engine", "scene": "通用基础牌包 · 临床心理与人际边界（每次建立外围关系或搭话时顺带套取线索）"},
    "C213": {"primaryRoute": "psy", "routeTier": "mid", "scene": "第二幕【1.2.4】单小林与单小伊感知到隔壁第三个心灵的存在"},
    "C214": {"primaryRoute": "scheme_event", "routeTier": "mid", "scene": "第一幕【1.1.4】默数一千秒卡准巡逻换岗空窗推动全局变数"},
    "C215": {"primaryRoute": "item", "routeTier": "engine", "scene": "第三幕【1.3.4】墙面荧光涂层在暗处显影提高各类储备器物兑现效率"},
    "C216": {"primaryRoute": "truth", "routeTier": "engine", "scene": "第一幕【1.1.2】摸清圣心医院环形同心走廊结构后大幅降低地点与自由行动消耗"},
    "C217": {"primaryRoute": "place_clue", "routeTier": "engine", "scene": "第五幕【1.5.1】走廊三岔路标指引突围方向并在自由穿行间持续累积抽牌"},
    "C218": {"primaryRoute": "scheme_event", "routeTier": "engine", "scene": "第六幕【1.6.3】潜入监控节点删改录像抹平事件痕迹并暗蓄隐患"},
    "C219": {"primaryRoute": "psy", "routeTier": "mid", "scene": "第三幕【1.3.3】极限测试逼近算力上限突破门禁并换取脱身自由"},
    "C220": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第四幕【1.4.2】以真相数据拟合实验曲线反哺算力并为异能牌减费"},
    "C221": {"primaryRoute": "place_clue", "routeTier": "engine", "scene": "第二幕【1.2.1】贴墙倾听隔壁与走廊突发事件动静从中捕捉线索与手牌"},
    "C222": {"primaryRoute": "outside_freedom", "routeTier": "mid", "scene": "第六幕【1.6.5】踏出囚笼汇入外界街头熙攘人潮将探明的路径化作持久活力"},
    "C223": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第六幕【1.6.4】亲手摘下遮蔽真相的黑布彻底打通通往外界的减费通道"},
}

REWORK_META_OVERRIDES = {
    "C41": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第五幕【1.5.2】看清真相后不再盲从安排，凭决断自行定夺"},
    "C42": {"primaryRoute": "truth", "routeTier": "engine", "scene": "第六幕【1.6.2】7枚真相汇聚后反向穿透脑机限制，打全场所有牌少花2体力"},
    "C43": {"primaryRoute": "truth", "routeTier": "mid", "scene": "第六幕【1.6.4】纪念碑走廊揭示过往实验体留下的痕迹并按真相标折算体力"},
    "C66": {"primaryRoute": "scheme_event", "routeTier": "mid", "scene": "第六幕【1.6.3】趁混乱过载约束力场一举突破门禁并推进混乱"},
    "C86": {"primaryRoute": "outside_freedom", "routeTier": "engine", "scene": "通用基础牌包 · 病房日常器物与行为（神游院外天地，每次打外界或自由牌返还体力与理智）"},
    "C89": {"primaryRoute": "item", "routeTier": "engine", "scene": "通用基础牌包 · 病房日常器物与行为（病房储物柜收纳个人器物，所有物品牌少花2体力）"},
    "C143": {"primaryRoute": "truth", "routeTier": "engine", "scene": "通用基础牌包 · 临床心理与推演方法（在白板上持续推演真相脉络，打真相牌得线索且可2线索换1牌）"},
    "C176": {"primaryRoute": "scheme_event", "routeTier": "base", "scene": "通用基础牌包 · 临床心理学经典效应（破窗效应撬动第一丝秩序裂隙换取即时体力与手牌）"},
    "C180": {"primaryRoute": "truth", "routeTier": "finisher", "scene": "第六幕【1.6.5】洞悉全局7枚真相后通晓因果之力，获得自由属性、路线推进、羁绊与高额因果力"},
}


def load_v240_baseline():
    try:
        raw = subprocess.check_output(
            ["git", "-C", REPO_ROOT, "show", "v2.4.0:godot/data/game_data.json"],
            stderr=subprocess.DEVNULL,
        ).decode("utf-8")
        old_gd = json.loads(raw)
        out = {}
        for c in old_gd.get("cards", []):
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
        scratch_legacy = r"C:\Users\Lilywit\.gemini\antigravity\brain\741ce441-7f1b-42f1-aafe-f908d7752c38\scratch\legacy_card_meta.json"
        if os.path.exists(scratch_legacy):
            with open(scratch_legacy, "r", encoding="utf-8") as f:
                cached = json.load(f)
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


def sync_live_js():
    with open(GAME_DATA_PATH, "r", encoding="utf-8") as f:
        raw_txt = f.read()
    gd = json.loads(raw_txt)
    digest = hashlib.sha1(raw_txt.encode("utf-8")).hexdigest()[:16]
    synced_at = time.strftime("%Y-%m-%d %H:%M:%S")
    compact_json = json.dumps(gd, ensure_ascii=False)
    js_payload = (
        "// 自动由 sync_workbench_live.py 与 verify_balance.py 从 godot/data/game_data.json 实时同步生成\n"
        f"window.__WHITEROOM_LIVE_HASH__ = {json.dumps(digest)};\n"
        f"window.__WHITEROOM_LIVE_SYNCED_AT__ = {json.dumps(synced_at)};\n"
        f"window.__WHITEROOM_LIVE_GAME_DATA__ = {compact_json};\n"
    )
    with open(LIVE_JS_PATH, "w", encoding="utf-8") as f:
        f.write(js_payload)
    return gd, digest, synced_at


ROUTE_DEFINITIONS = [
    {
        "id": "truth",
        "name": "真相路线",
        "short": "真相",
        "coreTags": ["truth"],
        "coreAttrs": ["感知", "算力", "自由"],
        "coreRes": ["线索", "异能", "机会"],
        "panels": ["荒废木屋", "叶老师"],
        "roles": ["R01 51号 · 单小林", "R04 前代实验体 · 珂珂", "R02 52号 · 单小伊"],
        "talents": ["T07 渐醒旧梦", "T08 记忆碎叶", "T12 荒芜花园"],
        "milestones": ["拼凑秘密（在场 7 枚真相标志）"],
        "awards": ["揭开黑幕（在场真相标志数）"],
        "desc": "以真相标志作为跨流派中枢科技树。前中期靠白板推演、交叉核验与荒废木屋累积真相标并摸牌滤牌，3至5枚真相依次解锁同心圆环、奥卡姆剃刀、拟合曲线与摘下黑布向地点、筹谋、事件、异能、外界五大体系跨界减费，7枚真相最终解锁穿透脑机全场减2费与通晓因果之力破局收官。",
    },
    {
        "id": "psy",
        "name": "异能路线",
        "short": "异能",
        "coreTags": ["psy"],
        "coreAttrs": ["算力"],
        "coreRes": ["异能"],
        "panels": ["岸本", "叶老师"],
        "roles": ["R04 前代实验体 · 珂珂", "R02 52号 · 单小伊"],
        "talents": ["T02 心灵光晕", "T13 内环许可"],
        "milestones": ["暗藏机锋（四项副资源库存合计 14 点）"],
        "awards": ["潜能开发（六项属性代数和）"],
        "desc": "前中期积累算力属性提升每晚异能收入，依靠感应头盔、观察室与玛茵之脑将每点异能抵扣率抬升至3至5体力，配合正交曲线打异能回理智、算力上限与力场单点收束在中高权限下持续推进门禁与自由属性。",
    },
    {
        "id": "trust",
        "name": "信任与外围路线",
        "short": "信任外围",
        "coreTags": ["trust"],
        "coreAttrs": ["魅力", "自由"],
        "coreRes": ["信任度", "机会"],
        "panels": ["杨代", "护士", "岸本", "刘岚", "叶老师"],
        "roles": ["R05 17号 · 诗琪"],
        "talents": ["T03 讨巧搭话", "T11 特殊关照", "T12 荒芜花园"],
        "milestones": ["熟稔院内（5 枚外围常驻标记）"],
        "awards": ["长袖善舞（外围常驻标记数）"],
        "desc": "积累魅力与信任度，借顺水推舟与保密边界在每次建立外围常驻标记或与话事人交谈时自动摸牌、返体力和拿线索，中期靠熟面孔、白名单漏洞与环形廊道喝彩按名下常驻席位持续领取现金流并铺满双席位。",
    },
    {
        "id": "bond_high",
        "name": "正向羁绊路线",
        "short": "正向羁绊",
        "coreTags": ["bond"],
        "coreAttrs": ["自由", "魅力"],
        "coreRes": ["机会", "体力"],
        "panels": ["天空之树", "护士"],
        "roles": ["R02 52号 · 单小伊", "R03 53号 · 单小喵", "R07 异乡少女 · 婕娜"],
        "talents": ["T09 隔墙敲击"],
        "milestones": ["隔墙交心（羁绊达到 75）"],
        "awards": ["生死相托（在场羁绊标志数）"],
        "desc": "既可用破镜重圆在低羁绊谷底实现V型反转，也可靠正向羁绊牌与苏醒呼唤（打羁绊牌少花2体力并返2体力3羁绊）持续抬升羁绊，终局由二者难兼、冲向阳光与失去了会伤心同时按在场羁绊标志数与面板羁绊值双向收分。",
    },
    {
        "id": "bond_spend",
        "name": "消耗羁绊快攻路线",
        "short": "耗羁绊快攻",
        "coreTags": ["event"],
        "coreAttrs": ["体质", "筹谋"],
        "coreRes": ["体力", "信任度"],
        "panels": ["叶老师", "杨代", "刘岚"],
        "roles": ["R02 52号 · 单小伊", "R05 17号 · 诗琪", "R06 小丑"],
        "talents": ["T10 乖巧配合"],
        "milestones": ["重点样本（实验价值达到 31 / 单人 38）"],
        "awards": ["风波推手（已结算事件牌数）"],
        "desc": "出卖与顺从类事件牌已全面剥离羁绊标志，既不会虚增在场羁绊标，也不会误吃正向羁绊红利。前期趁低羁绊快速换取体质、实验价值与即时体力，配合救援铁律与删改录像形成高周转事件快攻，中后期还可凭破镜重圆反转回高羁绊。",
    },
    {
        "id": "sanity_high",
        "name": "高理智路线",
        "short": "高理智",
        "coreTags": ["sanity"],
        "coreAttrs": ["自由", "算力"],
        "coreRes": ["机会", "体力"],
        "panels": ["天空之树"],
        "roles": ["R02 52号 · 单小伊", "R07 异乡少女 · 婕娜"],
        "talents": ["T04 看守空当", "T12 荒芜花园"],
        "milestones": ["清醒防线（理智达到 90）"],
        "awards": ["精神砥柱（在场理智与自由标志总数）"],
        "desc": "依靠恢复理智绿牌、天空之树以及闲置机会夜间1比3回理智维持70至100高理智区间，利用生长的枝叶与正交曲线获得减费、回理智与自动抽牌，终局由海平面按最终理智值结算高额因果力。",
    },
    {
        "id": "sanity_spend",
        "name": "消耗理智爆发路线",
        "short": "耗理智爆发",
        "coreTags": ["sanity", "event"],
        "coreAttrs": ["自由", "算力"],
        "coreRes": ["体力", "异能", "线索"],
        "panels": ["天空之树", "叶老师"],
        "roles": ["R03 53号 · 单小喵"],
        "talents": ["T08 记忆碎叶"],
        "milestones": ["重点样本（实验价值达到 31）", "暗藏机锋（四项副资源库存合计 14 点）"],
        "awards": ["风波推手（已结算事件牌数）"],
        "desc": "将理智作为可再生爆发燃料主动支出，如水箱在高实验价值下以16理智直接换取算力成长与5点异能，配合单小喵每次扣理智返3体力的被动高速滚雪球，再用天空之树或白色药片稳住防疯狂底线。",
    },
    {
        "id": "item",
        "name": "物品与专属标记路线",
        "short": "物品标记",
        "coreTags": ["item"],
        "coreAttrs": ["体质", "自由"],
        "coreRes": ["机会", "体力"],
        "panels": ["护士", "岸本", "刘岚", "荒废木屋"],
        "roles": ["R08 独行玩家 · 秋秋"],
        "talents": ["T01 自愈体质", "T11 特殊关照"],
        "milestones": ["筹码齐备（在场绿牌与蓝牌合计 15 张）"],
        "awards": ["器物巧思（在场物品与外界标志总数）"],
        "desc": "围绕微生物式充能共生运转。储物柜专职物品牌减2费，调光笔、手推餐车、熄灯暗夜自动为场上器物充能叠标，暗袋藏物在每次获得物品标记时返2体力，荧光漆墙将所有物品标记兑现单价提高1体力，九只猫与白兔兼顾双充能、应急拆标回理智抽牌与终局按标计分。",
    },
    {
        "id": "outside_freedom",
        "name": "外界与自由机会路线",
        "short": "外界自由",
        "coreTags": ["outside", "freedom"],
        "coreAttrs": ["自由", "体质"],
        "coreRes": ["机会", "体力"],
        "panels": ["天空之树"],
        "roles": ["R07 异乡少女 · 婕娜", "R03 53号 · 单小喵"],
        "talents": ["T04 看守空当", "T12 荒芜花园"],
        "milestones": ["筹码齐备（在场绿牌与蓝牌合计 15 张）"],
        "awards": ["器物巧思（在场物品与外界标志总数）", "精神砥柱（在场理智与自由标志总数）"],
        "desc": "通过做白日梦、同心圆环与摘下黑布建立外界与自由减费回馈链，把每日充沛的机会灌入查房间隙、充气城堡、逗弄白兔与手推餐车高速运转，中盘用街头人潮与向辉夜祈祷把外界标与地图节点直接转化为体质成长、权限与线索，并探明四角院外暗房坐标。",
    },
    {
        "id": "place_clue",
        "name": "地点与线索路线",
        "short": "地点线索",
        "coreTags": ["place", "clue"],
        "coreAttrs": ["感知", "体质"],
        "coreRes": ["线索", "体力"],
        "panels": ["荒废木屋", "天空之树"],
        "roles": ["R01 51号 · 单小林", "R08 独行玩家 · 秋秋", "R07 异乡少女 · 婕娜"],
        "talents": ["T05 敏锐听觉", "T14 熟悉走廊", "T12 荒芜花园"],
        "milestones": ["摸清外围（点亮院内与院外合计 5 处 / 单人 6 处）"],
        "awards": ["核心渗透（点亮院内与院外地图总得分）"],
        "desc": "积累感知与线索点亮中央医院三环14房与四角院外探明坐标，配合监控死角、三岔路标、隔墙听风在点亮节点与自由行动间持续返体力和抽牌，中期由都市的血管按已点亮节点数爆发体力并拉升感知与自由产出。",
    },
    {
        "id": "scheme_event",
        "name": "筹谋与事件路线",
        "short": "筹谋事件",
        "coreTags": ["scheme", "event"],
        "coreAttrs": ["筹谋"],
        "coreRes": ["隐患", "体力"],
        "panels": ["刘岚"],
        "roles": ["R06 小丑", "R03 53号 · 单小喵"],
        "talents": ["T06 暗留后手"],
        "milestones": ["重点样本（实验价值达到 31）", "暗藏机锋（四项副资源库存合计 14 点）"],
        "awards": ["风波推手（已结算事件牌数）"],
        "desc": "对标媒体团队与事件抽牌引擎。救援铁律与删改录像让每张事件红牌打出时返还3或2点体力，隔墙听风每打2张事件自动摸1张牌，私下交易在每次建立或访问话事人时产出体力与隐患，终局由向死而生与扯落屏蔽脑机在推进全局轨道的同时按已结算事件数爆发收益。",
    },
]


HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="color-scheme" content="light">
<title>白屋 · 实时流派机制与数值策划工作台</title>
<style>
:root {
  color-scheme: light;
  --bg: #f3f6fa;
  --surface: #ffffff;
  --surface-alt: #edf2f7;
  --surface-warm: #f8fafd;
  --fg: #182332;
  --fg-muted: #526275;
  --border-col: #d5e0ec;
  --primary: #1f6391;
  --primary-soft: rgba(31, 99, 145, 0.10);
  --green-col: #157a5c;
  --green-bg: rgba(21, 122, 92, 0.10);
  --blue-col: #1c6199;
  --blue-bg: rgba(28, 97, 153, 0.10);
  --red-col: #b93848;
  --red-bg: rgba(185, 56, 72, 0.10);
  --amber-col: #a66010;
  --amber-bg: rgba(166, 96, 16, 0.11);
  --purple-col: #6b46a8;
  --purple-bg: rgba(107, 70, 168, 0.10);
  --radius: 10px;
  --shadow: 0 2px 8px rgba(20, 35, 56, 0.05);
}
* { box-sizing: border-box; }
html, body {
  margin: 0;
  padding: 0;
  background: #f3f6fa !important;
  color: #182332 !important;
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", sans-serif;
  font-size: 14px;
  line-height: 1.55;
}
.app-shell {
  max-width: 1560px;
  margin: 0 auto;
  padding: 14px 20px 48px;
}
.topbar {
  background: var(--surface);
  border: 1px solid var(--border-col);
  border-radius: var(--radius);
  padding: 14px 18px;
  box-shadow: var(--shadow);
  margin-bottom: 12px;
  display: flex;
  flex-direction: column;
  gap: 12px;
}
.topbar-row1 {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}
.topbar-row2 {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 10px;
  padding-top: 10px;
  border-top: 1px solid var(--surface-alt);
}
.brand-title {
  font-size: 18.5px;
  font-weight: 700;
  letter-spacing: 0.2px;
  color: var(--fg);
}
.brand-sub {
  font-size: 12.5px;
  color: var(--fg-muted);
  margin-top: 2px;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}
.live-pill {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 3px 10px;
  border-radius: 999px;
  font-size: 12px;
  font-weight: 600;
  background: var(--green-bg);
  color: var(--green-col);
  border: 1px solid rgba(21, 122, 92, 0.28);
}
.live-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--green-col);
}
.search-wrap {
  position: relative;
  flex: 1;
  min-width: 280px;
  display: flex;
  align-items: center;
  gap: 6px;
}
.global-search-input {
  width: 100%;
  background: #f8fafd !important;
  color: var(--fg) !important;
  border: 1.5px solid #bfd0e2 !important;
  border-radius: 8px;
  padding: 8px 78px 8px 12px;
  font-size: 13.5px;
  font-weight: 500;
  transition: border-color 0.15s ease, box-shadow 0.15s ease;
}
.global-search-input:focus {
  outline: none;
  background: #ffffff !important;
  border-color: var(--primary) !important;
  box-shadow: 0 0 0 3px rgba(31, 99, 145, 0.12);
}
.search-clear-btn {
  position: absolute;
  right: 8px;
  border: 1px solid var(--border-col);
  background: var(--surface);
  color: var(--fg-muted);
  border-radius: 6px;
  padding: 2px 8px;
  font-size: 12px;
  cursor: pointer;
}
.search-clear-btn:hover { color: var(--fg); border-color: var(--primary); }
.search-dropdown {
  position: absolute;
  top: calc(100% + 6px);
  left: 0;
  right: 0;
  background: var(--surface);
  border: 1px solid #b8cade;
  border-radius: 10px;
  box-shadow: 0 10px 28px rgba(18, 35, 58, 0.14);
  z-index: 95;
  max-height: 420px;
  overflow-y: auto;
  display: none;
}
.search-dropdown.open { display: block; }
.search-dd-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding: 9px 13px;
  border-bottom: 1px solid var(--surface-alt);
  cursor: pointer;
}
.search-dd-item:hover { background: var(--primary-soft); }
.pool-bar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}
.seg-group {
  display: inline-flex;
  background: var(--surface-alt);
  border: 1px solid var(--border-col);
  border-radius: 8px;
  padding: 3px;
  gap: 3px;
}
.seg-btn {
  border: none;
  background: transparent;
  color: var(--fg-muted);
  padding: 6px 12px;
  border-radius: 6px;
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.15s ease;
}
.seg-btn:hover { color: var(--fg); }
.seg-btn.active {
  background: var(--primary);
  color: #ffffff;
}
.nav-tabs {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-bottom: 14px;
}
.nav-tab {
  border: 1px solid var(--border-col);
  background: var(--surface);
  color: var(--fg-muted);
  padding: 9px 16px;
  border-radius: 8px;
  font-size: 13.5px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.15s ease;
}
.nav-tab:hover {
  border-color: var(--primary);
  color: var(--fg);
}
.nav-tab.active {
  background: var(--primary);
  border-color: var(--primary);
  color: #ffffff;
}
.panel-box {
  background: var(--surface);
  border: 1px solid var(--border-col);
  border-radius: var(--radius);
  padding: 16px;
  box-shadow: var(--shadow);
  margin-bottom: 14px;
}
.grid-2 { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; }
.grid-3 { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; }
.grid-4 { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px; }
@media (max-width: 1100px) {
  .grid-4 { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .grid-3 { grid-template-columns: repeat(1, minmax(0, 1fr)); }
  .grid-2 { grid-template-columns: repeat(1, minmax(0, 1fr)); }
}
.route-Layout {
  display: grid;
  grid-template-columns: 252px minmax(0, 1fr);
  gap: 16px;
  align-items: start;
}
@media (max-width: 960px) {
  .route-Layout { grid-template-columns: 1fr; }
}
.route-list {
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.route-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 9px 12px;
  border-radius: 8px;
  border: 1px solid var(--border-col);
  background: var(--surface);
  color: var(--fg);
  cursor: pointer;
  font-size: 13px;
  font-weight: 600;
  text-align: left;
}
.route-item:hover { border-color: var(--primary); }
.route-item.active {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}
.badge {
  display: inline-flex;
  align-items: center;
  padding: 2px 8px;
  border-radius: 999px;
  font-size: 11.5px;
  font-weight: 600;
  border: 1px solid transparent;
  white-space: nowrap;
}
.badge-green { background: var(--green-bg); color: var(--green-col); border-color: rgba(21,122,92,0.26); }
.badge-blue { background: var(--blue-bg); color: var(--blue-col); border-color: rgba(28,97,153,0.26); }
.badge-red { background: var(--red-bg); color: var(--red-col); border-color: rgba(185,56,72,0.26); }
.badge-amber { background: var(--amber-bg); color: var(--amber-col); border-color: rgba(166,96,16,0.28); }
.badge-purple { background: var(--purple-bg); color: var(--purple-col); border-color: rgba(107,70,168,0.28); }
.badge-neutral { background: var(--surface-alt); color: var(--fg-muted); border-color: var(--border-col); }
.card-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
  gap: 12px;
}
.game-card {
  background: var(--surface);
  border: 1px solid var(--border-col);
  border-radius: 9px;
  padding: 12px 13px;
  cursor: pointer;
  transition: transform 0.12s ease, border-color 0.12s ease, box-shadow 0.12s ease;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  gap: 8px;
}
.game-card:hover {
  transform: translateY(-2px);
  border-color: var(--primary);
  box-shadow: 0 4px 12px rgba(24, 48, 78, 0.09);
}
.game-card.type-green { border-left: 4px solid var(--green-col); }
.game-card.type-blue { border-left: 4px solid var(--blue-col); }
.game-card.type-red { border-left: 4px solid var(--red-col); }
.card-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 8px;
}
.cost-orb {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 28px;
  height: 28px;
  padding: 0 7px;
  border-radius: 7px;
  font-weight: 700;
  font-size: 14px;
  background: var(--surface-alt);
  border: 1px solid var(--border-col);
  color: var(--fg);
}
.tag-row {
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
}
.eff-line {
  font-size: 12.5px;
  color: var(--fg);
  margin: 2.5px 0;
}
.eff-label {
  font-weight: 700;
  color: var(--fg-muted);
}
.card-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding-top: 7px;
  border-top: 1px dashed var(--border-col);
  font-size: 12px;
  color: var(--fg-muted);
}
.stat-card {
  background: var(--surface-warm);
  border: 1px solid var(--border-col);
  border-radius: 8px;
  padding: 10px 12px;
}
.stat-label { font-size: 12px; color: var(--fg-muted); }
.stat-val { font-size: 17.5px; font-weight: 700; margin-top: 2px; color: var(--fg); }
.bar-row {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 5px 0;
  font-size: 12.5px;
}
.bar-track {
  flex: 1;
  height: 10px;
  background: var(--surface-alt);
  border-radius: 99px;
  overflow: hidden;
  border: 1px solid var(--border-col);
}
.bar-fill {
  height: 100%;
  background: var(--primary);
  border-radius: 99px;
}
.data-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 13px;
}
.data-table th, .data-table td {
  padding: 8px 10px;
  border-bottom: 1px solid var(--border-col);
  text-align: left;
  vertical-align: top;
}
.data-table th {
  background: var(--surface-alt);
  font-weight: 700;
  color: var(--fg-muted);
  position: sticky;
  top: 0;
  z-index: 2;
}
.data-table tr.clickable-row { cursor: pointer; }
.data-table tr.clickable-row:hover { background: var(--primary-soft); }
input[type="text"], input[type="number"], select, textarea {
  background: #ffffff;
  color: var(--fg);
  border: 1px solid var(--border-col);
  border-radius: 7px;
  padding: 7px 10px;
  font-size: 13px;
  font-family: inherit;
}
input[type="text"]:focus, input[type="number"]:focus, select:focus, textarea:focus {
  outline: none;
  border-color: var(--primary);
}
.btn {
  border: 1px solid var(--border-col);
  background: var(--surface);
  color: var(--fg);
  padding: 6.5px 12px;
  border-radius: 7px;
  font-size: 12.8px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.12s ease;
}
.btn:hover { border-color: var(--primary); color: var(--primary); }
.btn-primary {
  background: var(--primary);
  border-color: var(--primary);
  color: #ffffff !important;
}
.btn-amber-active {
  background: var(--amber-bg);
  border-color: var(--amber-col);
  color: var(--amber-col) !important;
}
.btn-danger {
  background: var(--red-bg);
  border-color: var(--red-col);
  color: var(--red-col);
}
.drawer-backdrop {
  position: fixed;
  inset: 0;
  background: rgba(20, 34, 52, 0.34);
  display: none;
  justify-content: flex-end;
  z-index: 120;
}
.drawer-backdrop.open { display: flex; }
.drawer-panel {
  width: min(600px, 95vw);
  height: 100vh;
  background: var(--surface);
  border-left: 1px solid var(--border-col);
  padding: 20px 22px 36px;
  overflow-y: auto;
  box-shadow: -6px 0 24px rgba(18, 32, 52, 0.14);
}
.sec-title {
  font-size: 15px;
  font-weight: 700;
  margin: 14px 0 8px;
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.form-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(155px, 1fr));
  gap: 10px;
}
.form-field {
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.form-field label {
  font-size: 12px;
  color: var(--fg-muted);
  font-weight: 600;
}
.check-item {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  padding: 8px 10px;
  border-radius: 8px;
  border: 1px solid var(--border-col);
  background: var(--surface-warm);
  margin-bottom: 7px;
  font-size: 12.5px;
}
.dot {
  width: 10px;
  height: 10px;
  border-radius: 50%;
  margin-top: 5px;
  flex-shrink: 0;
}
.dot-ok { background: var(--green-col); }
.dot-warn { background: var(--amber-col); }
.dot-err { background: var(--red-col); }
.quote-box {
  padding: 10px 12px;
  border-left: 3px solid var(--primary);
  background: var(--surface-alt);
  border-radius: 0 7px 7px 0;
  font-size: 12.5px;
  color: var(--fg-muted);
}
.diff-box {
  padding: 10px 12px;
  border: 1px solid rgba(166, 96, 16, 0.32);
  background: rgba(254, 246, 232, 0.72);
  border-radius: 8px;
  font-size: 12.5px;
  margin-bottom: 12px;
}
mark.hl {
  background: #fff0b3;
  color: #182332;
  padding: 0 2px;
  border-radius: 3px;
}
.hidden { display: none !important; }
</style>
</head>
<body>
<div class="app-shell">
  <header class="topbar">
    <div class="topbar-row1">
      <div>
        <div class="brand-title" id="brandTitle">白屋 · 实时流派机制与数值策划工作台</div>
        <div class="brand-sub">
          <span class="live-pill" id="liveStatusPill"><span class="live-dot"></span><span id="liveStatusText">正在连接实机 game_data.json...</span></span>
          <span id="headerSummaryStats"></span>
        </div>
      </div>
      <div class="pool-bar">
        <button class="btn" id="reloadNowBtn" title="立即重新读取实机最新 game_data.json">重读最新数据</button>
        <button class="btn" id="watchDiskBtn" title="选择磁盘上的 godot/data/game_data.json 开启毫秒级保存自动刷新">直连磁盘 JSON 监听</button>
        <div class="seg-group" id="poolSelector">
          <button class="seg-btn active" data-pool="s1" id="poolBtnS1">第一卷标准池</button>
          <button class="seg-btn" data-pool="all" id="poolBtnAll">全部牌池</button>
          <button class="seg-btn" data-pool="base" id="poolBtnBase">纯基础牌包</button>
        </div>
      </div>
    </div>

    <div class="topbar-row2">
      <div class="search-wrap" id="globalSearchWrap">
        <input type="text" class="global-search-input" id="globalSearchInput" placeholder="全局搜索牌名、原名（如备用钥匙）、编号（如 C205）、标志、效果或台词...（按 / 键直达）" autocomplete="off">
        <button class="search-clear-btn hidden" id="globalSearchClearBtn">清空</button>
        <div class="search-dropdown" id="globalSearchDropdown"></div>
      </div>
      <button class="btn" id="onlyChangedToggleBtn">仅看本次重铸与新增</button>
      <span id="globalFilterSummary" style="font-size:12.5px;color:var(--fg-muted);font-weight:600;"></span>
    </div>
  </header>

  <nav class="nav-tabs" id="mainTabs">
    <button class="nav-tab active" data-tab="tab-routes">分流派审视看板</button>
    <button class="nav-tab" data-tab="tab-table">全卡牌档案与模型拆解表</button>
    <button class="nav-tab" data-tab="tab-board">角色、院外坐标与里程碑奖项</button>
    <button class="nav-tab" data-tab="tab-model">全局数值模型沙盘（可调单价）</button>
    <button class="nav-tab" data-tab="tab-designer">新卡与新流派设计试算器</button>
  </nav>

  <!-- TAB 1: 分流派审视看板 -->
  <section id="tab-routes" class="tab-pane">
    <div class="panel-box" style="display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:12px;">
      <div style="display:flex;flex-wrap:wrap;align-items:center;gap:10px;">
        <span style="font-weight:700;font-size:13px;">归类维度：</span>
        <div class="seg-group" id="routeModeGroup">
          <button class="seg-btn active" data-rmode="route">按 11 条构筑路线</button>
          <button class="seg-btn" data-rmode="tag">按 12 项牌面标志</button>
        </div>
        <label id="crossTagToggleWrap" style="display:inline-flex;align-items:center;gap:6px;font-size:13px;cursor:pointer;">
          <input type="checkbox" id="includeCrossCards">
          <span>同时展开兼修本路线核心标志的跨路线卡牌</span>
        </label>
      </div>
      <div style="font-size:12.5px;color:var(--fg-muted);">点击任意单卡可查看实时投入产出算式、版本改动对照与原著出处</div>
    </div>

    <div class="route-Layout">
      <aside class="route-list" id="routeSidebar"></aside>
      <main id="routeDetailArea"></main>
    </div>
  </section>

  <!-- TAB 2: 全卡牌档案与模型拆解表 -->
  <section id="tab-table" class="tab-pane hidden">
    <div class="panel-box">
      <div style="display:flex;flex-wrap:wrap;gap:10px;align-items:center;margin-bottom:10px;">
        <input type="text" id="tblSearch" placeholder="与顶部全局搜索实时双向同步..." style="min-width:230px;flex:1;">
        <select id="tblRouteFilter"><option value="all">全部 11 条路线</option></select>
        <select id="tblTypeFilter">
          <option value="all">全部牌型</option>
          <option value="green">绿牌（即时行动牌）</option>
          <option value="blue">蓝牌（常驻行动牌）</option>
          <option value="red">红牌（事件牌）</option>
        </select>
        <select id="tblOriginFilter">
          <option value="all">全部牌包与章节</option>
          <option value="pack_base">通用基础牌包</option>
          <option value="Episode-01">第一幕 · 苍白有瑕的囚笼</option>
          <option value="Episode-02">第二幕 · 铁锈晕染的喜欢</option>
          <option value="Episode-03">第三幕 · 二者难兼的希望</option>
          <option value="Episode-04">第四幕 · 无选择的糖</option>
          <option value="Episode-05">第五幕 · 墨色晕染的白纸</option>
          <option value="Episode-06">第六幕 · 光与暗的界限</option>
          <option value="S2-穹窿">扩展 · 第二卷穹窿</option>
          <option value="OLD-忘川">扩展 · 旧卷何以渡忘川</option>
          <option value="EX-番外">扩展 · 番外篇</option>
          <option value="DRAFT-旧稿">扩展 · 早期旧稿</option>
        </select>
        <select id="tblCondFilter">
          <option value="all">全部门槛与状态</option>
          <option value="changed_v243">仅本次重铸或新增卡</option>
          <option value="added_v243">仅本次新增卡</option>
          <option value="reworked_v243">仅本次重铸卡</option>
          <option value="free">无前置条件</option>
          <option value="cond">含前置条件</option>
          <option value="vp_dyn">含动态终局因果力</option>
          <option value="vp_any">含任意终局因果力</option>
        </select>
        <select id="tblSort">
          <option value="code">按编号排序</option>
          <option value="cost_desc">印刷费用：从高到低</option>
          <option value="cost_asc">印刷费用：从低到高</option>
          <option value="ratio_desc">收益投入比（常规）：从高到低</option>
          <option value="ratio_asc">收益投入比（常规）：从低到高</option>
          <option value="high_desc">大成总产出：从高到低</option>
          <option value="net_desc">常规净差值：从高到低</option>
        </select>
      </div>
      <div style="display:flex;flex-wrap:wrap;align-items:center;gap:6px;" id="tblTagPills"></div>
    </div>

    <div class="panel-box" style="padding:0;overflow:hidden;">
      <div style="padding:10px 14px;border-bottom:1px solid var(--border-col);display:flex;justify-content:space-between;align-items:center;">
        <span id="tblCountSummary" style="font-weight:700;font-size:13px;"></span>
        <span style="font-size:12px;color:var(--fg-muted);">点击任意行打开右侧完整数值拆解单</span>
      </div>
      <div style="max-height:72vh;overflow:auto;">
        <table class="data-table">
          <thead>
            <tr>
              <th>编号</th>
              <th>牌名</th>
              <th>牌型</th>
              <th>费用</th>
              <th>牌面标志</th>
              <th>主归属路线</th>
              <th>牌包与章节</th>
              <th>前置条件与实时解析效果</th>
              <th>总投入</th>
              <th>常规产出</th>
              <th>收益投入比</th>
            </tr>
          </thead>
          <tbody id="tblBody"></tbody>
        </table>
      </div>
    </div>
  </section>

  <!-- TAB 3: 角色、天赋、院外坐标与里程碑奖项 -->
  <section id="tab-board" class="tab-pane hidden">
    <div id="boardContent"></div>
  </section>

  <!-- TAB 4: 全局数值模型沙盘 -->
  <section id="tab-model" class="tab-pane hidden">
    <div class="panel-box">
      <div style="display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;gap:10px;margin-bottom:12px;">
        <div>
          <div style="font-size:15px;font-weight:700;">统一体力折算模型参数控制台（以 1 点即时体力 = 1.00 为基准）</div>
          <div style="font-size:12.5px;color:var(--fg-muted);">调整任意换算单价或剩余夜晚数后，全库全部实时卡牌、角色与新卡设计器的数值评估将同步重算</div>
        </div>
        <div style="display:flex;gap:8px;align-items:center;">
          <label style="display:inline-flex;align-items:center;gap:6px;font-size:13px;cursor:pointer;">
            <input type="checkbox" id="zeroBondToggle">
            <span>0 羁绊快攻视角（扣羁绊视为 0 代价）</span>
          </label>
          <button class="btn" id="resetModelBtn">恢复现行默认定标</button>
        </div>
      </div>
      <div class="form-grid" id="modelParamInputs"></div>
    </div>
    <div id="modelMacroArea"></div>
  </section>

  <!-- TAB 5: 新卡与新流派设计试算器 -->
  <section id="tab-designer" class="tab-pane hidden">
    <div class="grid-2" style="align-items:start;">
      <div class="panel-box">
        <div style="display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;gap:8px;margin-bottom:12px;">
          <div style="font-size:15px;font-weight:700;">新卡参数设计表单</div>
          <div style="display:flex;gap:6px;align-items:center;">
            <select id="cloneCardSelect" style="max-width:220px;"><option value="">从当前实机牌库载入模板...</option></select>
            <button class="btn" id="clearDraftFormBtn">清空重置</button>
          </div>
        </div>

        <div class="sec-title">1. 基础牌面属性</div>
        <div class="form-grid">
          <div class="form-field"><label>卡牌编号</label><input type="text" id="df_code" value="C224"></div>
          <div class="form-field"><label>卡牌名称</label><input type="text" id="df_name" value="新设计卡牌"></div>
          <div class="form-field"><label>卡牌类型</label>
            <select id="df_type">
              <option value="green">绿牌（即时行动牌）</option>
              <option value="blue">蓝牌（常驻行动牌）</option>
              <option value="red">红牌（事件牌）</option>
            </select>
          </div>
          <div class="form-field"><label>印刷费用（体力）</label><input type="number" id="df_cost" value="12" min="0" max="40"></div>
          <div class="form-field"><label>所属牌包</label>
            <select id="df_pack">
              <option value="base">通用基础牌包</option>
              <option value="Episode-01">第一幕记忆</option>
              <option value="Episode-02">第二幕记忆</option>
              <option value="Episode-03">第三幕记忆</option>
              <option value="Episode-04">第四幕记忆</option>
              <option value="Episode-05">第五幕记忆</option>
              <option value="Episode-06">第六幕记忆</option>
              <option value="S2-穹窿">第二卷 · 穹窿</option>
              <option value="OLD-忘川">旧卷 · 何以渡忘川</option>
              <option value="EX-番外">番外集</option>
              <option value="DRAFT-旧稿">早期旧稿</option>
              <option value="NEW-扩展">新章节或新流派扩展包</option>
            </select>
          </div>
          <div class="form-field"><label>主归属路线</label><select id="df_route"></select></div>
        </div>

        <div class="form-field" style="margin-top:10px;">
          <label>勾选牌面标志（建议 1 至 3 项）</label>
          <div class="tag-row" id="df_tags_box" style="margin-top:4px;"></div>
        </div>

        <div class="sec-title">2. 前置条件（无门槛请留 0）</div>
        <div class="form-grid">
          <div class="form-field"><label>所需真相标志数</label><input type="number" id="df_req_truth" value="0" min="0" max="10"></div>
          <div class="form-field"><label>所需其他指定标志</label><select id="df_req_tag_key"><option value="">无</option></select></div>
          <div class="form-field"><label>指定标志所需枚数</label><input type="number" id="df_req_tag_cnt" value="0" min="0" max="10"></div>
          <div class="form-field"><label>最低当前理智</label><input type="number" id="df_req_min_san" value="0" min="0" max="100"></div>
          <div class="form-field"><label>最高当前理智上限锁</label><input type="number" id="df_req_max_san" value="0" min="0" max="100"></div>
          <div class="form-field"><label>最低当前羁绊</label><input type="number" id="df_req_min_bond" value="0" min="0" max="100"></div>
          <div class="form-field"><label>最高当前羁绊上限锁</label><input type="number" id="df_req_max_bond" value="0" min="0" max="100"></div>
          <div class="form-field"><label>最低全局权限</label><input type="number" id="df_req_auth" value="0" min="0" max="8"></div>
          <div class="form-field"><label>最低全局混乱</label><input type="number" id="df_req_min_chaos" value="0" min="0" max="14"></div>
          <div class="form-field"><label>最高全局混乱上限锁</label><input type="number" id="df_req_max_chaos" value="0" min="0" max="14"></div>
          <div class="form-field"><label>已打好关系话事人数</label><input type="number" id="df_req_rel" value="0" min="0" max="5"></div>
        </div>

        <div class="sec-title">3. 打出即时效果（属性、资源、状态与全局推进）</div>
        <div class="form-grid">
          <div class="form-field"><label>体质属性变化</label><input type="number" id="df_att_physique" value="0" min="-3" max="4"></div>
          <div class="form-field"><label>算力属性变化</label><input type="number" id="df_att_compute" value="0" min="-2" max="4"></div>
          <div class="form-field"><label>魅力属性变化</label><input type="number" id="df_att_charm" value="0" min="-2" max="4"></div>
          <div class="form-field"><label>自由属性变化</label><input type="number" id="df_att_freedom" value="0" min="-2" max="4"></div>
          <div class="form-field"><label>感知属性变化</label><input type="number" id="df_att_perception" value="0" min="-2" max="4"></div>
          <div class="form-field"><label>筹谋属性变化</label><input type="number" id="df_att_scheme" value="0" min="-2" max="4"></div>

          <div class="form-field"><label>获得体力</label><input type="number" id="df_res_stamina" value="0" min="0" max="30"></div>
          <div class="form-field"><label>获得异能</label><input type="number" id="df_res_psy" value="0" min="0" max="15"></div>
          <div class="form-field"><label>获得信任度</label><input type="number" id="df_res_trust" value="0" min="0" max="15"></div>
          <div class="form-field"><label>获得机会</label><input type="number" id="df_res_opp" value="0" min="0" max="10"></div>
          <div class="form-field"><label>获得线索</label><input type="number" id="df_res_clue" value="0" min="0" max="12"></div>
          <div class="form-field"><label>获得隐患</label><input type="number" id="df_res_hazard" value="0" min="0" max="12"></div>

          <div class="form-field"><label>恢复理智</label><input type="number" id="df_san_gain" value="0" min="0" max="40"></div>
          <div class="form-field"><label>实扣理智（需够付）</label><input type="number" id="df_san_spend" value="0" min="0" max="40"></div>
          <div class="form-field"><label>提升羁绊</label><input type="number" id="df_bond_gain" value="0" min="0" max="40"></div>
          <div class="form-field"><label>扣除最多羁绊（0可打）</label><input type="number" id="df_bond_lose" value="0" min="0" max="40"></div>

          <div class="form-field"><label>直接摸牌张数</label><input type="number" id="df_draw" value="0" min="0" max="6"></div>
          <div class="form-field"><label>看牌顶 N 张选 1 免费拿</label><input type="number" id="df_look" value="0" min="0" max="6"></div>
          <div class="form-field"><label>提升实验价值</label><input type="number" id="df_exp" value="0" min="0" max="5"></div>
          <div class="form-field"><label>免费点亮相邻地图节点</label><input type="number" id="df_light" value="0" min="0" max="3"></div>
          <div class="form-field"><label>直接提升权限格数</label><input type="number" id="df_auth" value="0" min="0" max="3"></div>
          <div class="form-field"><label>直接推进混乱格数</label><input type="number" id="df_chaos" value="0" min="0" max="3"></div>
          <div class="form-field"><label>每日自主行动上限 +N</label><input type="number" id="df_autolim" value="0" min="0" max="2"></div>
          <div class="form-field"><label>免费放外围常驻标记</label><input type="number" id="df_freeseat" value="0" min="0" max="2"></div>
          <div class="form-field"><label>立即结算名下常驻收获</label><input type="number" id="df_settleseat" value="0" min="0" max="1"></div>
          <div class="form-field"><label>本牌放专属标记数</label><input type="number" id="df_selftok" value="0" min="0" max="5"></div>
          <div class="form-field"><label>任选物品牌放标记数</label><input type="number" id="df_anytok" value="0" min="0" max="5"></div>
        </div>

        <div class="sec-title">4. 蓝牌常驻被动与每日主动行动（仅蓝牌生效）</div>
        <div class="form-grid">
          <div class="form-field"><label>单标志打牌减费目标</label><select id="df_pas_disc_tag"><option value="">无</option></select></div>
          <div class="form-field"><label>单标志减费体力值</label><input type="number" id="df_pas_disc_val" value="0" min="0" max="4"></div>
          <div class="form-field"><label>全局所有牌减费值</label><input type="number" id="df_pas_global_disc" value="0" min="0" max="4"></div>
          <div class="form-field"><label>异能或信任抵扣率 +1</label>
            <select id="df_pas_rate">
              <option value="">无</option>
              <option value="psy">每点异能多抵 1 体力</option>
              <option value="trust">每点信任度多抵 1 体力</option>
            </select>
          </div>
          <div class="form-field"><label>特殊常驻机制</label>
            <select id="df_pas_special">
              <option value="">无</option>
              <option value="autoDraw2">打对应牌攒标每满2枚摸1张牌</option>
              <option value="minCost16Draw">每打原价不低于16费牌摸1张牌</option>
              <option value="tagStamina2">每打对应标志牌获得2体力</option>
              <option value="tagSanity2">每打对应标志牌恢复2理智</option>
              <option value="dupSeat">允许同一外围面板放第2枚常驻标记</option>
              <option value="cursorPlus1">访问外围面板游标右移1格结算</option>
              <option value="discardPlus1">执行舍弃时每张手牌多换1体力</option>
            </select>
          </div>
          <div class="form-field"><label>本牌承载物品标记可兑现</label>
            <select id="df_has_tok_redeem">
              <option value="0">否</option>
              <option value="1">是（满2枚可拆每枚3体力）</option>
            </select>
          </div>
        </div>
        <div class="form-grid" style="margin-top:8px;">
          <div class="form-field"><label>每日主动：消耗项</label>
            <select id="df_act_cost_type">
              <option value="">无每日主动行动</option>
              <option value="free">零消耗直接发动</option>
              <option value="opp1">消耗 1 机会</option>
              <option value="psy1">消耗 1 异能</option>
              <option value="psy2">消耗 2 异能</option>
              <option value="clue1">消耗 1 线索</option>
              <option value="san6">实扣 6 理智</option>
              <option value="bond10">扣除最多 10 羁绊</option>
              <option value="tok1">移去本牌 1 枚标记</option>
              <option value="tok2">移去本牌 2 枚标记</option>
            </select>
          </div>
          <div class="form-field"><label>主动产出：获得体力</label><input type="number" id="df_act_sta" value="0" min="0" max="15"></div>
          <div class="form-field"><label>主动产出：获得异能</label><input type="number" id="df_act_psy" value="0" min="0" max="6"></div>
          <div class="form-field"><label>主动产出：获得线索</label><input type="number" id="df_act_clue" value="0" min="0" max="6"></div>
          <div class="form-field"><label>主动产出：恢复理智</label><input type="number" id="df_act_san" value="0" min="0" max="20"></div>
          <div class="form-field"><label>主动产出：提升羁绊</label><input type="number" id="df_act_bond" value="0" min="0" max="25"></div>
          <div class="form-field"><label>主动产出：摸牌张数</label><input type="number" id="df_act_draw" value="0" min="0" max="3"></div>
          <div class="form-field"><label>主动产出：看顶N选1</label><input type="number" id="df_act_look" value="0" min="0" max="4"></div>
          <div class="form-field"><label>主动产出：放本牌标记</label><input type="number" id="df_act_tok" value="0" min="0" max="4"></div>
        </div>

        <div class="sec-title">5. 终局因果力计分与叙事台词</div>
        <div class="form-grid">
          <div class="form-field"><label>固定因果力</label><input type="number" id="df_vp_fixed" value="0" min="-2" max="10"></div>
          <div class="form-field"><label>动态因果力维度</label>
            <select id="df_vp_dyn_type">
              <option value="">无动态计分</option>
              <option value="perTag">在场每满 X 枚指定常驻标志得 1 点</option>
              <option value="perBond">最终羁绊每满 X 点得 1 点</option>
              <option value="perSanity">最终理智每满 X 点得 1 点</option>
              <option value="perSettledEvent">已结算事件牌每满 X 张得 1 点</option>
              <option value="perAllAutonomySeats">全场外围面板每满 X 枚常驻标记得 1 点</option>
              <option value="perSelfToken">本牌每满 X 枚专属标记得 1 点</option>
            </select>
          </div>
          <div class="form-field"><label>动态计分指定标志</label><select id="df_vp_tag"><option value="truth">真相</option></select></div>
          <div class="form-field"><label>动态计分分母 X</label><input type="number" id="df_vp_div" value="2" min="1" max="25"></div>
        </div>
        <div class="form-field" style="margin-top:8px;">
          <label>牌面台词或情境引言（严禁使用分号与非正式术语）</label>
          <textarea id="df_quote" rows="2">在纯白无瑕的病房里，每一次呼吸都在计算逃离的代价。</textarea>
        </div>
        <div style="display:flex;flex-wrap:wrap;gap:8px;margin-top:14px;">
          <button class="btn btn-primary" id="addBasketBtn">加入新流派或扩展包暂存篮</button>
          <button class="btn" id="copySingleJsonBtn">复制本卡 game_data.json 代码</button>
        </div>
      </div>

      <div>
        <div class="panel-box" id="liveDraftEvalBox"></div>
        <div class="panel-box" id="basketBox"></div>
      </div>
    </div>
  </section>
</div>

<!-- 单卡详情抽屉 -->
<div class="drawer-backdrop" id="cardDrawer">
  <div class="drawer-panel" id="cardDrawerBody"></div>
</div>

<!-- 实时桥接脚本（支持 file:// 协议直接读取 ../godot/data/game_data_live.js） -->
<script id="initialLiveFeed" src="../godot/data/game_data_live.js"></script>
<script>
const ROUTE_DEFS = __ROUTE_DEFS_JSON__;
const CARD_META_HINTS = __CARD_META_JSON__;
const BASELINE_V240 = __BASELINE_V240_JSON__;
const EMBEDDED_FALLBACK_DATA = __FALLBACK_GAME_DATA_JSON__;

const DEFAULT_MODEL = {
  buyCost: 3.0,
  psyVal: 1.85,
  trustVal: 2.75,
  oppVal: 2.80,
  clueVal: 2.70,
  hazardVal: 2.25,
  drawVal: 3.80,
  lookBase: 4.50,
  sanGainVal: 0.55,
  sanSpendCost: 0.55,
  bondGainVal: 0.40,
  bondLoseCost: 0.22,
  vpVal: 5.00,
  lightMapVal: 13.50,
  authVal: 12.00,
  chaosVal: 10.20,
  freeSeatVal: 14.00,
  autoLimitVal: 10.00,
  nightsBase: 4.50,
  zeroBondMode: false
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
let LIVE_SOURCE_MODE = "init";
let LAST_DATA_SIGNATURE = "";
let DISK_FILE_HANDLE = null;
let DISK_LAST_MODIFIED = 0;

try {
  const saved = localStorage.getItem("whiteroom_draft_basket_v24");
  if (saved) DRAFT_BASKET = JSON.parse(saved);
} catch (e) {}

const S1_EPISODES = new Set(["Episode-01","Episode-02","Episode-03","Episode-04","Episode-05","Episode-06"]);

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

// ---------------- 100% 实时动态文本与流派解析引擎 ----------------
function synthesizeEffectParts(ef, labels, isAction) {
  if (!ef || typeof ef !== "object") return [];
  const tLab = labels.tags, aLab = labels.attributes, rLab = labels.resources;
  const parts = [];

  if (isAction) {
    const spends = [];
    for (const [rk, rv] of Object.entries(ef.resourcesSpend || {})) {
      if (rv > 0) spends.push(`消耗 ${rv} ${rLab[rk] || rk}`);
    }
    if (ef.sanitySpend) spends.push(`实扣 ${ef.sanitySpend} 理智`);
    if (ef.bondLose) spends.push(`扣最多 ${ef.bondLose} 羁绊`);
    if (ef.spendSelfTokens) spends.push(`移去本牌 ${ef.spendSelfTokens} 枚标记`);
    if (spends.length) parts.push(spends.join("，"));
  } else {
    if (ef.sanitySpend) parts.push(`实扣 ${ef.sanitySpend} 理智`);
    if (ef.bondLose) parts.push(`扣除最多 ${ef.bondLose} 羁绊`);
  }

  for (const [ak, av] of Object.entries(ef.attributes || {})) {
    if (av > 0) parts.push(`提升 ${av} ${aLab[ak] || ak}属性`);
    else if (av < 0) parts.push(`降低 ${Math.abs(av)} ${aLab[ak] || ak}属性`);
  }
  for (const [rk, rv] of Object.entries(ef.resourcesGain || {})) {
    if (rv > 0) parts.push(`获得 ${rv} ${rLab[rk] || rk}`);
  }
  if (ef.sanityGain) parts.push(`恢复 ${ef.sanityGain} 理智`);
  if (ef.bondGain) parts.push(`提升 ${ef.bondGain} 羁绊`);
  if (ef.expValue) parts.push(`提升 ${ef.expValue} 实验价值`);
  if (ef.advanceAuthority) parts.push(`提升 ${ef.advanceAuthority} 格权限`);
  if (ef.advanceChaos) parts.push(`推进 ${ef.advanceChaos} 格混乱`);
  if (ef.lightMapNodes) parts.push(`免费点亮 ${ef.lightMapNodes} 处相邻地图节点`);
  if (ef.lightOuterMapNodes) parts.push(`免费点亮 ${ef.lightOuterMapNodes} 处外环相邻节点`);
  if (ef.drawCards) parts.push(`摸 ${ef.drawCards} 张牌`);
  if (ef.lookTopPickOne) parts.push(`看牌堆顶 ${ef.lookTopPickOne} 张选 1 张免费拿进手`);
  if (ef.salvageFromDiscard) parts.push(`从弃牌堆翻 ${ef.salvageFromDiscard} 张选 1 张拿回手牌`);
  if (ef.extraAutonomyLimit) parts.push(`每日自主行动上限 +${ef.extraAutonomyLimit}`);
  if (ef.freeRelationCategory) {
    const fc = ef.freeRelationCategory;
    if (fc === "person_except_ye") parts.push("免费与除叶老师外的任一话事人打好关系");
    else if (fc === "person") parts.push("免费与任一话事人打好关系");
    else if (fc === "place") parts.push("免费放置 1 枚特殊地点常驻标记");
    else parts.push("免费放置 1 枚外围常驻标记");
  }
  if (ef.settleOwnAutonomyBonus) parts.push("立即结算一次名下全部外围常驻收获");
  if (ef.addSelfTokens) parts.push(`本牌放置 ${ef.addSelfTokens} 枚专属标记`);
  if (ef.addAnyItemTokens) parts.push(`任选在场物品牌放置 ${ef.addAnyItemTokens} 枚标记`);

  if (ef.scaledGain) {
    const sg = ef.scaledGain;
    const maxCap = sg.maxFactor ? `（最多计 ${sg.maxFactor} 单位）` : "";
    let factorDesc = "每个单位";
    if (sg.perTag) factorDesc = `在场每有 1 枚【${tLab[sg.perTag] || sg.perTag}】标志`;
    else if (sg.perOwnLitNodes) factorDesc = sg.includeOutside ? "每点亮 1 处院内或院外节点" : "每点亮 1 处院内节点";
    else if (sg.perSettledEvent) factorDesc = "每有 1 张已结算事件牌";
    else if (sg.perOwnAutonomySeats) factorDesc = "名下每有 1 枚外围常驻标记";
    else if (sg.consumeAllResource) factorDesc = `清空当前全部${rLab[sg.consumeAllResource] || sg.consumeAllResource}，每清空 1 点`;
    if (sg.attribute) {
      parts.push(`${factorDesc}提升 ${sg.amount || 1} ${aLab[sg.attribute] || sg.attribute}属性${maxCap}`);
    } else {
      const targetName = sg.resource === "sanity" ? "理智" : (sg.resource === "bond" ? "羁绊" : (rLab[sg.resource || "stamina"] || "体力"));
      parts.push(`${factorDesc}获得 ${sg.amount || 2} ${targetName}${maxCap}`);
    }
  }
  return parts;
}

function synthesizeCardCleanUi(card, labels) {
  const tLab = labels.tags, aLab = labels.attributes, rLab = labels.resources;
  const req = card.requirements || {};
  const imm = card.immediateEffect || {};
  const pas = card.passive || {};
  const act = card.blueAction || {};
  const red = card.tokenRedeem || {};
  const vp = card.vp || {};

  const reqParts = [];
  if (req.minTruth) reqParts.push(`在场至少 ${req.minTruth} 枚【真相】标志`);
  if (req.minTag) reqParts.push(`在场至少 ${req.minTag.count} 枚【${tLab[req.minTag.tag] || req.minTag.tag}】标志`);
  if (req.minSanity && !(imm.sanitySpend && req.minSanity === imm.sanitySpend)) reqParts.push(`理智达到 ${req.minSanity}`);
  else if (req.minSanity && imm.sanitySpend && req.minSanity === imm.sanitySpend) reqParts.push(`理智不少于 ${req.minSanity}`);
  if (req.maxSanity !== undefined) reqParts.push(`理智不高于 ${req.maxSanity}`);
  if (req.minBond) reqParts.push(`羁绊达到 ${req.minBond}`);
  if (req.maxBond !== undefined) reqParts.push(`羁绊不高于 ${req.maxBond}`);
  if (req.minAuthority) reqParts.push(`权限达到 ${req.minAuthority}`);
  if (req.minChaos) reqParts.push(`混乱达到 ${req.minChaos}`);
  if (req.maxChaos !== undefined) reqParts.push(`混乱不高于 ${req.maxChaos}`);
  if (req.minPersonRelations) reqParts.push(`已与至少 ${req.minPersonRelations} 名话事人打好关系`);
  if (req.minResource) {
    for (const [rk, rv] of Object.entries(req.minResource)) reqParts.push(`拥有至少 ${rv} ${rLab[rk] || rk}`);
  }

  const immParts = synthesizeEffectParts(imm, labels, false);

  const pasParts = [];
  if (pas.globalCardDiscount) pasParts.push(`打所有牌少花 ${pas.globalCardDiscount} 体力`);
  for (const [tk, tv] of Object.entries(pas.tagDiscounts || {})) {
    pasParts.push(`打【${tLab[tk] || tk}】牌少花 ${tv} 体力`);
  }
  for (const it of (pas.anyTagDiscounts || [])) {
    const names = (it.tags || []).map(t => `【${tLab[t] || t}】`).join("或");
    pasParts.push(`打${names}牌少花 ${it.amount} 体力`);
  }
  if (pas.psyRateBonus) pasParts.push(`打异能牌时每点异能多抵 ${pas.psyRateBonus} 体力`);
  if (pas.trustRateBonus) pasParts.push(`打信任牌时每点信任度多抵 ${pas.trustRateBonus} 体力`);
  if (pas.autonomyCursorBonus) pasParts.push(`访问外围面板时游标右移 ${pas.autonomyCursorBonus} 格结算`);
  if (pas.allowDuplicateAutonomySeat) pasParts.push("允许在同一外围面板放置第 2 枚己方常驻标记");
  if (pas.discardStaminaBonus) pasParts.push(`执行舍弃时每张手牌额外获得 ${pas.discardStaminaBonus} 体力`);
  if (pas.buildRelationTrustDiscount) pasParts.push(`与话事人打好关系少花 ${pas.buildRelationTrustDiscount} 信任度`);
  if (pas.standardActionDiscounts) {
    const saNames = { scout_route: "侦查路线", sabotage: "蓄意破坏", cooperate: "配合实验" };
    for (const [sk, sv] of Object.entries(pas.standardActionDiscounts)) pasParts.push(`标准行动${saNames[sk] || sk}少花 ${sv} 体力`);
  }
  if (pas.onSanityLostGainStamina) pasParts.push(`每次因效果或越权扣理智时获得 ${pas.onSanityLostGainStamina} 体力`);
  if (pas.onSchemeOrAdvanceChaosGainHazard) pasParts.push(`打出筹谋牌或推进混乱时获得 ${pas.onSchemeOrAdvanceChaosGainHazard} 隐患`);
  if (pas.onGainBonusTagTrigger) {
    const gt = pas.onGainBonusTagTrigger;
    const rw = Object.entries(gt.reward || {}).map(([k,v]) => `${v} ${rLab[k] || k}`).join("、");
    pasParts.push(`获得常驻【${tLab[gt.tag] || gt.tag}】标志时获得 ${rw}`);
  }
  if (pas.onTrustTalkReward) {
    const rw = Object.entries(pas.onTrustTalkReward).map(([k,v]) => `${v} ${rLab[k] || k}`).join("、");
    pasParts.push(`花信任度与话事人交谈时返还 ${rw}`);
  }
  if (pas.onLightMapNode) {
    const lm = pas.onLightMapNode;
    const sub = [];
    if (lm.staminaGain) sub.push(`返还 ${lm.staminaGain} 体力`);
    if (lm.innerRingClueGain) sub.push(`中环与中枢额外得 ${lm.innerRingClueGain} 线索`);
    const autoN = lm.autoDrawPerTokens || pas.autoDrawPerTokens || 0;
    if (lm.addSelfTokens && autoN) sub.push(`本牌放 ${lm.addSelfTokens} 枚标记（每满 ${autoN} 枚自动移去摸 1 张牌）`);
    else if (lm.addSelfTokens) sub.push(`本牌放 ${lm.addSelfTokens} 枚标记`);
    const scope = lm.includeOutside ? "点亮院内或院外地图节点时" : "点亮地图节点时";
    pasParts.push(`${scope}${sub.join("，")}`);
  }
  if (pas.onAnyItemTokenGained) {
    const rw = Object.entries(pas.onAnyItemTokenGained).map(([k,v]) => `${v} ${rLab[k] || k}`).join("、");
    pasParts.push(`己方任意物品牌获得标记时，获得 ${rw}`);
  }
  if (pas.tokenRedeemBonus) {
    pasParts.push(`己方所有物品标记兑现时，每枚额外多换 ${pas.tokenRedeemBonus} 体力`);
  }
  const fmtPanelHook = (prefix, spec) => {
    const rg = spec.resourcesGain || spec;
    const s = [];
    for (const [k, v] of Object.entries(rg)) {
      if (rLab[k] && v > 0) s.push(`获得 ${v} ${rLab[k]}`);
    }
    if (spec.drawCards) s.push(`摸 ${spec.drawCards} 张牌`);
    if (spec.addSelfTokens) s.push(`本牌放 ${spec.addSelfTokens} 枚标记`);
    if (s.length) pasParts.push(`${prefix}${s.join("，")}`);
  };
  if (pas.onBuildAutonomySeat) fmtPanelHook("放置外围常驻标记时，", pas.onBuildAutonomySeat);
  if (pas.onPersonPanelTalk) fmtPanelHook("访问话事人面板交谈时，", pas.onPersonPanelTalk);
  if (pas.onPersonPanelContact) fmtPanelHook("与话事人建立关系或交谈时，", pas.onPersonPanelContact);
  if (pas.nightHighSanityBonus) {
    const nb = pas.nightHighSanityBonus;
    const s = [];
    if (nb.staminaGain) s.push(`${nb.staminaGain} 体力`);
    if (nb.bondGain) s.push(`${nb.bondGain} 羁绊`);
    pasParts.push(`夜间理智不低于 ${nb.minSanity || 75} 时，每晚额外获得 ${s.join("与")}`);
  }
  if (pas.onPlayMinCostDraw) {
    pasParts.push(`打出原价不低于 ${pas.onPlayMinCostDraw.minBaseCost} 费的牌时，摸 ${pas.onPlayMinCostDraw.drawCards} 张牌`);
  }
  for (const tr of (pas.onPlayTagTriggers || [])) {
    const tNames = (tr.tags || []).map(t => `【${tLab[t] || t}】`).join("或");
    const effs = [];
    if (tr.reward) {
      for (const [rk, rv] of Object.entries(tr.reward)) {
        const nm = rk === "bond" ? "羁绊" : (rk === "sanity" ? "理智" : (rLab[rk] || rk));
        effs.push(`获得 ${rv} ${nm}`);
      }
    }
    if (tr.sanityGain) effs.push(`恢复 ${tr.sanityGain} 理智`);
    if (tr.autoChargeItemToken) effs.push(`为标记最少的在场物品牌充能 ${tr.autoChargeItemToken} 枚标记`);
    const autoN = tr.autoDrawPerTokens || pas.autoDrawPerTokens || 0;
    if (tr.addSelfTokens && autoN) effs.push(`攒 ${tr.addSelfTokens} 枚标记（每满 ${autoN} 枚自动摸 1 张牌）`);
    else if (tr.addSelfTokens) effs.push(`本牌放 ${tr.addSelfTokens} 枚标记`);
    pasParts.push(`打出${tNames}牌时，${effs.join("，")}`);
  }
  if (pas.addSelfTokenOnVisitPanels) {
    pasParts.push(`访问指定外围面板时，本牌放 ${pas.addSelfTokenOnVisitPanels.amount || 1} 枚标记`);
  }

  let actText = "";
  if (Object.keys(act).length > 0) {
    if (act.burstResource) {
      const br = act.burstResource;
      actText = `行动：批量消耗${rLab[br.resource] || br.resource}兑换高额体力与摸牌`;
    } else if (act.chooseOne && act.chooseOne.length > 0) {
      const baseSpends = synthesizeEffectParts({ resourcesSpend: act.resourcesSpend, sanitySpend: act.sanitySpend, bondLose: act.bondLose, spendSelfTokens: act.spendSelfTokens }, labels, true);
      const branches = act.chooseOne.map(ch => synthesizeEffectParts(ch.effect || {}, labels, true).join("，")).join(" / 或 ");
      actText = `行动（每日1次）：${baseSpends.length ? baseSpends.join("，") + "，" : ""}择一执行：${branches}`;
    } else {
      actText = `行动（每日1次）：${synthesizeEffectParts(act, labels, true).join("，")}`;
    }
  }

  let redeemText = "";
  if (red && red.minTokens) {
    redeemText = `兑现：满 ${red.minTokens} 枚标记可随时全部移去，每枚换 ${red.staminaPerToken} 体力`;
  }

  const vpParts = [];
  if (vp.fixed) vpParts.push(`固定 ${vp.fixed} 点因果力`);
  if (vp.perTag) {
    const ptTag = typeof vp.perTag === "object" ? vp.perTag.tag : vp.perTag;
    const div = (typeof vp.perTag === "object" ? vp.perTag.per : vp.multiplier) || 2;
    const mult = (typeof vp.perTag === "object" ? (vp.multiplier || 1) : 1);
    vpParts.push(`在场每满 ${div} 枚【${tLab[ptTag] || ptTag}】标志得 ${mult} 点因果力`);
  }
  if (vp.perBond) vpParts.push(`最终羁绊每满 ${vp.perBond} 点得 ${vp.multiplier || 1} 点因果力`);
  if (vp.perSanity) vpParts.push(`最终理智每满 ${vp.perSanity} 点得 ${vp.multiplier || 1} 点因果力`);
  if (vp.perSettledEvent) vpParts.push(`每满 ${vp.perSettledEvent} 张已结算事件牌得 ${vp.multiplier || 1} 点因果力`);
  if (vp.perAllAutonomySeats) vpParts.push(`全场外围每满 ${vp.perAllAutonomySeats} 枚常驻标记得 ${vp.multiplier || 1} 点因果力`);
  if (vp.perSelfToken) vpParts.push(`本牌每满 ${vp.perSelfToken} 枚标记得 ${vp.multiplier || 1} 点因果力`);

  return {
    reqText: reqParts.join("，"),
    immediateText: immParts.join("，"),
    passiveText: pasParts.length ? `被动：${pasParts.join("，")}` : "",
    actionText: actText,
    redeemText: redeemText,
    vpText: vpParts.join("，")
  };
}

function classifyCardDynamic(card) {
  const hint = CARD_META_HINTS[card.code];
  const tags = card.tags || [];
  const imm = card.immediateEffect || {};
  const pas = card.passive || {};
  const act = card.blueAction || {};
  const vp = card.vp || {};
  const req = card.requirements || {};

  let primaryRoute = hint ? hint.primaryRoute : "";
  if (!primaryRoute) {
    if (imm.bondLose || req.maxBond !== undefined) primaryRoute = "bond_spend";
    else if (imm.sanitySpend) primaryRoute = "sanity_spend";
    else if (tags.includes("truth")) primaryRoute = "truth";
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
  const subCat = card.pack === "base"
    ? ((hint && hint.origin && hint.origin.subCategory) || "通用基础牌包")
    : (chapterMap[card.storyEpisode] || card.storyEpisode || "记忆牌包");
  const cat = card.pack === "base"
    ? ((hint && hint.origin && hint.origin.category) || "通用基础牌包")
    : `记忆牌包 · ${card.storyEpisode || ""}`;
  const scene = (hint && hint.origin && hint.origin.scene) || `${subCat} · 实机实时同步卡牌`;

  return {
    primaryRoute,
    routeTier,
    origin: { category: cat, subCategory: subCat, scene }
  };
}

function computeCardDiffVsBaseline(card) {
  const old = BASELINE_V240[card.code];
  if (!old) {
    return { kind: "added", badgeText: "本次新增", oldName: "", oldSummary: "" };
  }
  const cmpKeys = ["name", "type", "cost", "tags", "requirements", "immediateEffect", "passive", "blueAction", "tokenRedeem", "vp"];
  const changedKeys = cmpKeys.filter(k => JSON.stringify(old[k] || (Array.isArray(card[k]) ? [] : {})) !== JSON.stringify(card[k] || (Array.isArray(old[k]) ? [] : {})));
  if (changedKeys.length === 0) {
    return { kind: "unchanged", badgeText: "", oldName: old.name, oldSummary: "" };
  }
  const oldUi = synthesizeCardCleanUi(old, DB.labels);
  const oldParts = [
    `${old.cost}费`,
    old.type === "blue" ? "蓝牌" : (old.type === "green" ? "绿牌" : "红牌"),
    "标志：" + ((old.tags || []).map(t => TAG_LABELS[t] || t).join("/") || "无"),
    oldUi.reqText ? `条件：${oldUi.reqText}` : "无门槛",
    oldUi.immediateText,
    oldUi.passiveText,
    oldUi.actionText,
    oldUi.vpText ? `终局：${oldUi.vpText}` : ""
  ].filter(Boolean).join(" · ");
  return {
    kind: "reworked",
    badgeText: "本次重铸",
    oldName: old.name !== card.name ? old.name : "",
    oldFullName: old.name,
    changedKeys,
    oldSummary: oldParts
  };
}

function ingestLiveGameData(rawDb, sourceMode, syncNote) {
  const sig = JSON.stringify([rawDb.version, (rawDb.cards || []).length, rawDb.cards]);
  const isFirst = !DB;
  if (!isFirst && sig === LAST_DATA_SIGNATURE) {
    updateLiveHeaderBanner(sourceMode, syncNote);
    return;
  }
  LAST_DATA_SIGNATURE = sig;
  LIVE_SOURCE_MODE = sourceMode;

  const cloned = JSON.parse(JSON.stringify(rawDb));
  DB = cloned;
  TAG_LABELS = DB.labels.tags;
  ATTR_LABELS = DB.labels.attributes;
  RES_LABELS = DB.labels.resources;

  // 动态合成每张卡、角色、天赋的 UI 描述、流派归属与版本演进对比
  for (const c of DB.cards) {
    c.cleanUi = synthesizeCardCleanUi(c, DB.labels);
    const cls = classifyCardDynamic(c);
    c.primaryRoute = cls.primaryRoute;
    c.routeTier = cls.routeTier;
    c.origin = cls.origin;
    c.diffInfo = computeCardDiffVsBaseline(c);
  }
  for (const r of DB.roles) {
    const rUi = r.uiText || {};
    const syn = synthesizeCardCleanUi({ passive: r.passive || {}, blueAction: r.activeAction || {} }, DB.labels);
    r.cleanUi = {
      passiveText: rUi.passiveText || syn.passiveText || "",
      actionText: rUi.actionText || syn.actionText || ""
    };
  }
  for (const t of DB.talents) {
    const tUi = t.uiText || {};
    const synParts = synthesizeEffectParts(t.effect || {}, DB.labels, false);
    t.cleanUi = { effectText: tUi.effectText || synParts.join("，") };
  }

  // 动态构建 11 条构筑路线卡表（零遗漏）
  DB.routes = ROUTE_DEFS.map(rd => {
    const rCopy = JSON.parse(JSON.stringify(rd));
    rCopy.tiers = { base: [], engine: [], mid: [], finisher: [] };
    return rCopy;
  });
  const routeMap = new Map(DB.routes.map(r => [r.id, r]));
  for (const c of DB.cards) {
    const targetRoute = routeMap.get(c.primaryRoute) || DB.routes[0];
    const tierArr = targetRoute.tiers[c.routeTier] || targetRoute.tiers.base;
    tierArr.push(c.code);
  }

  updateDynamicCountsAndBanner(sourceMode, syncNote);
  if (isFirst) {
    initTableFilters();
    initModelInputs();
    initDesignerForm();
  } else {
    refreshCloneSelectOptions();
  }
  renderBoardTab();
  refreshAllViews();
  if (CURRENT_DRAWER_CODE && document.getElementById("cardDrawer").classList.contains("open")) {
    openCardDrawer(CURRENT_DRAWER_CODE);
  }
}

function updateLiveHeaderBanner(sourceMode, syncNote) {
  if (!DB) return;
  const pillText = document.getElementById("liveStatusText");
  const timeStr = new Date().toLocaleTimeString("zh-CN", { hour12: false });
  if (sourceMode === "http") {
    pillText.textContent = `实时直连 godot/data/game_data.json · v${DB.version}（每 2.5 秒热更新 · ${timeStr}）`;
  } else if (sourceMode === "disk") {
    pillText.textContent = `磁盘直连监听 game_data.json · v${DB.version}（保存即刷新 · ${timeStr}）`;
  } else if (sourceMode === "live_js") {
    pillText.textContent = `实时锚定 godot/data/game_data_live.js · v${DB.version}（同步于 ${syncNote || timeStr}）`;
  } else {
    pillText.textContent = `内置实机备份数据源 · v${DB.version}`;
  }
}

function updateDynamicCountsAndBanner(sourceMode, syncNote) {
  const allCnt = DB.cards.length;
  const baseCnt = DB.cards.filter(c => c.pack === "base").length;
  const s1Cnt = DB.cards.filter(c => c.pack === "base" || S1_EPISODES.has(c.storyEpisode)).length;
  const changedCnt = DB.cards.filter(c => c.diffInfo && c.diffInfo.kind !== "unchanged").length;
  const addedCnt = DB.cards.filter(c => c.diffInfo && c.diffInfo.kind === "added").length;
  const reworkedCnt = changedCnt - addedCnt;

  document.title = `白屋 · 实时流派机制与数值策划工作台（v${DB.version} · ${allCnt}张卡）`;
  document.getElementById("brandTitle").textContent = `白屋 · 实时流派机制与数值策划工作台（v${DB.version}）`;
  const bc = DB.balanceConfig;
  const outCnt = (DB.outsideNodes || []).length;
  document.getElementById("headerSummaryStats").textContent =
    `共 ${allCnt} 张卡牌 · ${DB.roles.length} 名角色 · ${DB.talents.length} 项天赋 · ${outCnt} 处院外坐标 · 里程碑与奖项各 ${bc.activeMilestonesPerMatch || 5}/${bc.milestones.length} 抽样`;

  document.getElementById("poolBtnS1").textContent = `第一卷标准池（${s1Cnt}张）`;
  document.getElementById("poolBtnAll").textContent = `全部牌池（${allCnt}张）`;
  document.getElementById("poolBtnBase").textContent = `纯基础牌包（${baseCnt}张）`;
  document.getElementById("onlyChangedToggleBtn").textContent = `★ 仅看本次重铸与新增（${changedCnt}张：新增${addedCnt} / 重铸${reworkedCnt}）`;

  updateLiveHeaderBanner(sourceMode, syncNote);
}

function refreshCloneSelectOptions() {
  const sel = document.getElementById("cloneCardSelect");
  if (!sel) return;
  const cur = sel.value;
  sel.innerHTML = `<option value="">从当前实机 ${DB.cards.length} 卡载入模板...</option>` +
    DB.cards.map(c => `<option value="${c.code}">${c.code} · ${c.name}（${c.cost}费）</option>`).join("");
  sel.value = cur;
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
    card.code,
    card.name,
    card.diffInfo ? card.diffInfo.oldName : "",
    card.diffInfo ? card.diffInfo.badgeText : "",
    tagWords,
    card.cleanUi.reqText,
    card.cleanUi.immediateText,
    card.cleanUi.passiveText,
    card.cleanUi.actionText,
    card.cleanUi.redeemText,
    card.cleanUi.vpText,
    card.memoryQuote,
    card.origin ? card.origin.scene : "",
    card.origin ? card.origin.subCategory : ""
  ].join(" ").toLowerCase();
  return hay.includes(q);
}

// ---------------- 统一体力折算精算模型（与 verify_balance.py 100% 同步） ----------------
function getCardGateTier(card) {
  const req = card.requirements || {};
  const keys = Object.keys(req);
  const imm = card.immediateEffect || {};
  const vp = card.vp || {};
  const hasDynVp = Boolean(vp.perTag || vp.perBond || vp.perSanity || vp.perSettledEvent || vp.perAllAutonomySeats || vp.perSelfToken);
  const tagReq = req.minTruth || (req.minTag ? req.minTag.count : 0) || 0;
  const highSan = req.minSanity && req.minSanity >= 75 && !imm.sanitySpend;
  const highChaos = req.minChaos && req.minChaos >= 7;
  if (tagReq >= 5 || highSan || highChaos) {
    return hasDynVp
      ? { tier: 4, name: "高门槛动态因果力主核", band: [1.85, 3.15], targetRatio: 2.15 }
      : { tier: 3, name: "高门槛突破或爆发主核", band: [1.55, 2.35], targetRatio: 1.82 };
  }
  if (keys.length > 0 || imm.sanitySpend) {
    return { tier: 2, name: "中门槛条件或消耗状态牌", band: [1.35, 1.90], targetRatio: 1.54 };
  }
  return { tier: 1, name: "无门槛基础与引擎牌", band: [1.18, 1.65], targetRatio: 1.38 };
}

function evaluateCard(card, m = MODEL) {
  const req = card.requirements || {};
  const imm = card.immediateEffect || {};
  const pas = card.passive || {};
  const act = card.blueAction || {};
  const vp = card.vp || {};
  const gate = getCardGateTier(card);

  const tagReq = req.minTruth || (req.minTag ? req.minTag.count : 0) || 0;
  const highSan = (req.minSanity && !imm.sanitySpend) ? req.minSanity : 0;
  let nights = m.nightsBase;
  let actTurns = 4.2;
  if (tagReq >= 6 || highSan >= 78 || (req.minChaos || 0) >= 7) {
    nights = Math.max(1.2, m.nightsBase * (1.6 / 4.5));
    actTurns = 2.5;
  } else if (tagReq >= 4 || highSan >= 72 || (req.minAuthority || 0) >= 3 || (req.minChaos || 0) >= 5) {
    nights = Math.max(2.0, m.nightsBase * 0.60);
    actTurns = 3.2;
  } else if (tagReq >= 2 || highSan >= 70 || (req.minAuthority || 0) >= 2) {
    nights = Math.max(2.8, m.nightsBase * 0.80);
    actTurns = 3.7;
  }

  const costItems = [];
  let totalCost = m.buyCost + (card.cost || 0);
  costItems.push({ label: "买牌留手成本", val: m.buyCost });
  costItems.push({ label: "牌面印刷费用", val: card.cost || 0 });

  if (imm.sanitySpend) {
    const c = imm.sanitySpend * m.sanSpendCost;
    totalCost += c;
    costItems.push({ label: `实扣 ${imm.sanitySpend} 点理智`, val: c });
  }
  if (imm.bondLose) {
    const c = m.zeroBondMode ? 0 : Math.min(4.2, imm.bondLose * m.bondLoseCost);
    totalCost += c;
    costItems.push({ label: m.zeroBondMode ? `扣除最多 ${imm.bondLose} 点羁绊（0羁绊视角）` : `扣除最多 ${imm.bondLose} 点羁绊`, val: c });
  }

  const attrUnitPerNight = {
    physique: 1.0,
    compute: m.psyVal,
    charm: m.trustVal,
    freedom: m.oppVal * 0.85,
    perception: m.clueVal * 0.90,
    scheme: m.hazardVal * 0.92
  };

  const atts = imm.attributes || {};
  for (const [k, v] of Object.entries(atts)) {
    if (v < 0) {
      const loss = Math.abs(v) * (attrUnitPerNight[k] || 1.0) * nights;
      totalCost += loss;
      costItems.push({ label: `降低 ${Math.abs(v)} 点${ATTR_LABELS[k] || k}属性`, val: loss });
    }
  }

  const outItems = [];
  let immVal = 0;
  const rg = imm.resourcesGain || {};
  const resPrice = { stamina: 1.0, psy: m.psyVal, trust: m.trustVal, opp: m.oppVal, clue: m.clueVal, hazard: m.hazardVal };
  for (const [rk, rv] of Object.entries(rg)) {
    if (rv > 0) {
      const v = rv * (resPrice[rk] || 1.0);
      immVal += v;
      outItems.push({ cat: "即时资源", label: `获得 ${rv} ${RES_LABELS[rk] || rk}`, val: v });
    }
  }
  if (imm.sanityGain) {
    const v = imm.sanityGain * m.sanGainVal;
    immVal += v;
    outItems.push({ cat: "即时状态", label: `恢复 ${imm.sanityGain} 点理智`, val: v });
  }
  if (imm.bondGain) {
    const v = imm.bondGain * m.bondGainVal;
    immVal += v;
    outItems.push({ cat: "即时状态", label: `提升 ${imm.bondGain} 点羁绊`, val: v });
  }
  if (imm.drawCards) {
    const v = imm.drawCards * m.drawVal;
    immVal += v;
    outItems.push({ cat: "即时牌流", label: `摸 ${imm.drawCards} 张牌`, val: v });
  }
  if (imm.lookTopPickOne) {
    const v = m.lookBase + Math.max(0, imm.lookTopPickOne - 2) * 0.5;
    immVal += v;
    outItems.push({ cat: "即时牌流", label: `看牌堆顶 ${imm.lookTopPickOne} 张选 1 张免费拿`, val: v });
  }
  if (imm.salvageFromDiscard) {
    const v = m.lookBase + 0.2 * imm.salvageFromDiscard;
    immVal += v;
    outItems.push({ cat: "即时牌流", label: `从弃牌堆翻 ${imm.salvageFromDiscard} 张选 1 张拿回`, val: v });
  }
  if (imm.expValue) {
    const v = imm.expValue * (1.0 * nights + m.vpVal);
    immVal += v;
    outItems.push({ cat: "全局进度", label: `提升 ${imm.expValue} 点实验价值`, val: v });
  }
  if (imm.lightMapNodes) {
    const v = imm.lightMapNodes * m.lightMapVal;
    immVal += v;
    outItems.push({ cat: "全局进度", label: `免费点亮 ${imm.lightMapNodes} 处相邻地图节点`, val: v });
  }
  if (imm.advanceAuthority) {
    const v = imm.advanceAuthority * m.authVal;
    immVal += v;
    outItems.push({ cat: "全局进度", label: `提升 ${imm.advanceAuthority} 格权限`, val: v });
  }
  if (imm.advanceChaos) {
    const v = imm.advanceChaos * m.chaosVal;
    immVal += v;
    outItems.push({ cat: "全局进度", label: `推进 ${imm.advanceChaos} 格混乱`, val: v });
  }
  if (imm.extraAutonomyLimit) {
    const v = imm.extraAutonomyLimit * m.autoLimitVal;
    immVal += v;
    outItems.push({ cat: "外围强化", label: `每日自主行动次数上限 +${imm.extraAutonomyLimit}`, val: v });
  }
  if (imm.freeRelationCategory) {
    const v = m.freeSeatVal;
    immVal += v;
    outItems.push({ cat: "外围强化", label: "免费放置 1 枚外围常驻标记", val: v });
  }
  if (imm.settleOwnAutonomyBonus) {
    const v = 10.5;
    immVal += v;
    outItems.push({ cat: "外围强化", label: "立即结算一次名下全部常驻收获", val: v });
  }

  const pureActionFuel = Boolean(
    card.hasItemTokens &&
    !card.isAutoDrawCounter &&
    !(card.tokenRedeem && card.tokenRedeem.minTokens) &&
    !vp.perSelfToken &&
    act.spendSelfTokens
  );

  if (imm.addSelfTokens && !pureActionFuel) {
    const v = card.isAutoDrawCounter
      ? imm.addSelfTokens * (m.drawVal * 0.5)
      : imm.addSelfTokens * (vp.perSelfToken ? (m.vpVal / vp.perSelfToken) : 2.4);
    immVal += v;
    outItems.push({ cat: "物品标记", label: `本牌放置 ${imm.addSelfTokens} 枚专属标记`, val: v });
  }
  if (imm.addAnyItemTokens) {
    const v = imm.addAnyItemTokens * 2.7;
    immVal += v;
    outItems.push({ cat: "物品标记", label: `任选物品牌放置 ${imm.addAnyItemTokens} 枚标记`, val: v });
  }
  if (imm.scaledGain) {
    const sg = imm.scaledGain;
    let v = 0;
    if (sg.attribute) {
      const estF = Math.min(sg.maxFactor || 6, 4.5);
      v = estF * (sg.amount || 1) * (attrUnitPerNight[sg.attribute] || 1.0) * nights;
      outItems.push({ cat: "动态属性成长", label: `按场上规模提升${ATTR_LABELS[sg.attribute] || sg.attribute}属性期望`, val: v });
    } else {
      const tr = sg.resource || "stamina";
      const unitP = tr === "sanity" ? m.sanGainVal : (tr === "bond" ? m.bondGainVal : (resPrice[tr] || 1.0));
      let estF = Math.min(sg.maxFactor || 8, 3.5);
      if (sg.perOwnLitNodes || sg.perSettledEvent) estF = Math.min(sg.maxFactor || 8, 5.2);
      else if (sg.perOwnAutonomySeats) estF = Math.min(sg.maxFactor || 6, 4.2);
      else if (sg.perTag) estF = Math.min(sg.maxFactor || 8, 4.5);
      v = estF * (sg.amount || 2) * unitP * 0.78;
      outItems.push({ cat: "动态即时", label: "按场上进度或标志规模换取即时收益期望", val: v });
    }
    immVal += v;
  }

  let attrVal = 0;
  for (const [k, v] of Object.entries(atts)) {
    if (v > 0) {
      const av = v * (attrUnitPerNight[k] || 1.0) * nights;
      attrVal += av;
      outItems.push({ cat: "夜间属性产出", label: `+${v} ${ATTR_LABELS[k] || k}（按 ${nights.toFixed(1)} 晚计）`, val: av });
    }
  }

  let pasVal = 0;
  if (pas.globalCardDiscount) {
    const v = pas.globalCardDiscount * 6.0;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: `打所有牌少花 ${pas.globalCardDiscount} 体力`, val: v });
  }
  if (pas.tagDiscounts) {
    for (const [tk, tv] of Object.entries(pas.tagDiscounts)) {
      const v = tv * 4.8;
      pasVal += v;
      outItems.push({ cat: "常驻被动", label: `打${TAG_LABELS[tk] || tk}牌少花 ${tv} 体力`, val: v });
    }
  }
  if (pas.anyTagDiscounts) {
    for (const item of pas.anyTagDiscounts) {
      const v = (item.amount || 2) * 6.0;
      pasVal += v;
      outItems.push({ cat: "常驻被动", label: `跨标志打牌减费 ${item.amount} 体力`, val: v });
    }
  }
  if (pas.psyRateBonus) {
    const v = 9.0 * pas.psyRateBonus;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: `异能抵扣体力效率 +${pas.psyRateBonus}`, val: v });
  }
  if (pas.trustRateBonus) {
    const v = 9.5 * pas.trustRateBonus;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: `信任度抵扣体力效率 +${pas.trustRateBonus}`, val: v });
  }
  if (pas.autonomyCursorBonus) {
    pasVal += 8.5;
    outItems.push({ cat: "常驻被动", label: "访问外围面板游标右移 1 格结算", val: 8.5 });
  }
  if (pas.allowDuplicateAutonomySeat) {
    pasVal += 4.5;
    outItems.push({ cat: "常驻被动", label: "允许同一面板放置第 2 枚己方常驻标记", val: 4.5 });
  }
  if (pas.discardStaminaBonus) {
    pasVal += 4.5;
    outItems.push({ cat: "常驻被动", label: "执行舍弃时每张手牌额外得 1 体力", val: 4.5 });
  }
  if (pas.onTrustTalkReward) {
    pasVal += 6.5;
    outItems.push({ cat: "常驻被动", label: "花信任度与话事人交谈返还体力", val: 6.5 });
  }
  if (pas.onLightMapNode) {
    const lm = pas.onLightMapNode;
    const autoLm = lm.autoDrawPerTokens || pas.autoDrawPerTokens || 0;
    let v = 10.5;
    if (lm.addSelfTokens && autoLm) {
      const evCnt = lm.includeOutside ? 4.2 : 3.4;
      v = evCnt * ((lm.staminaGain || 0) + (lm.addSelfTokens / autoLm) * m.drawVal);
    } else if (lm.addSelfTokens) {
      const tokW = pureActionFuel ? 0 : 2.1;
      v = 3.4 * ((lm.staminaGain || 0) + lm.addSelfTokens * tokW);
    }
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "点亮地图节点返利与自动攒标抽牌", val: v });
  }
  if (pas.onAnyItemTokenGained) {
    let sumUnit = 0;
    for (const [rk, rv] of Object.entries(pas.onAnyItemTokenGained)) {
      if (resPrice[rk]) sumUnit += rv * resPrice[rk];
    }
    const v = 4.5 * sumUnit;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "任意物品牌获标时触发资源回馈", val: v });
  }
  if (pas.tokenRedeemBonus) {
    const v = 6.5 * pas.tokenRedeemBonus;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: `全场物品标记兑现单价 +${pas.tokenRedeemBonus} 体力`, val: v });
  }
  if (pas.onBuildAutonomySeat) {
    const bsp = pas.onBuildAutonomySeat;
    const rgp = bsp.resourcesGain || bsp;
    let u = (bsp.drawCards || 0) * m.drawVal;
    for (const [rk, rv] of Object.entries(rgp)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = 3.0 * u;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "建立外围常驻标记时触发回馈", val: v });
  }
  if (pas.onPersonPanelTalk) {
    const rgp = pas.onPersonPanelTalk.resourcesGain || pas.onPersonPanelTalk;
    let u = 0;
    for (const [rk, rv] of Object.entries(rgp)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = 3.6 * u;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "访问话事人交谈时触发回馈", val: v });
  }
  if (pas.onPersonPanelContact) {
    const rgp = pas.onPersonPanelContact.resourcesGain || pas.onPersonPanelContact;
    let u = 0;
    for (const [rk, rv] of Object.entries(rgp)) if (resPrice[rk]) u += rv * resPrice[rk];
    const v = 4.6 * u;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "建立话事人关系或交谈时触发回馈", val: v });
  }
  if (pas.nightHighSanityBonus) {
    const nb = pas.nightHighSanityBonus;
    const v = ((nb.staminaGain || 0) + (nb.bondGain || 0) * m.bondGainVal) * nights;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: `夜间高理智奖励（按 ${nights.toFixed(1)} 晚计）`, val: v });
  }
  if (pas.onPlayMinCostDraw) {
    const v = 3.0 * m.drawVal;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "每打原价不低于 16 费卡牌摸 1 张牌", val: v });
  }
  if (pas.onPlayTagTriggers) {
    for (const tr of pas.onPlayTagTriggers) {
      const trigCnt = 4.5;
      if (tr.autoDrawPerTokens) {
        const v = (trigCnt / tr.autoDrawPerTokens) * m.drawVal;
        pasVal += v;
        outItems.push({ cat: "常驻被动", label: `每打满 ${tr.autoDrawPerTokens} 张对应标志牌自动摸 1 张牌`, val: v });
      } else if (tr.addSelfTokens) {
        const v = trigCnt * 1.9;
        pasVal += v;
        outItems.push({ cat: "常驻被动", label: "打出对应标志牌累积本牌标记", val: v });
      }
      if (tr.autoChargeItemToken) {
        const v = 4.8 * tr.autoChargeItemToken * 2.3;
        pasVal += v;
        outItems.push({ cat: "常驻被动", label: "打出对应标志牌自动为在场物品牌充能", val: v });
      }
      if (tr.sanityGain) {
        const v = trigCnt * tr.sanityGain * m.sanGainVal;
        pasVal += v;
        outItems.push({ cat: "常驻被动", label: `打出对应标志牌恢复 ${tr.sanityGain} 理智`, val: v });
      }
      if (tr.reward) {
        const rw = tr.reward;
        const single = (rw.stamina || 0)
          + (rw.bond || 0) * m.bondGainVal
          + (rw.sanity || 0) * m.sanGainVal
          + (rw.clue || 0) * m.clueVal
          + (rw.hazard || 0) * m.hazardVal
          + (rw.psy || 0) * m.psyVal
          + (rw.trust || 0) * m.trustVal
          + (rw.opp || 0) * m.oppVal;
        const v = trigCnt * single;
        pasVal += v;
        outItems.push({ cat: "常驻被动", label: "打出对应标志牌触发资源奖励", val: v });
      }
    }
  }
  if (pas.addSelfTokenOnVisitPanels && !pureActionFuel) {
    const v = 3.0 * 2.3;
    pasVal += v;
    outItems.push({ cat: "常驻被动", label: "访问关联外围面板自动累积本牌标记", val: v });
  }

  let actVal = 0;
  if (Object.keys(act).length > 0) {
    if (act.burstResource) {
      actVal += 8.5;
      outItems.push({ cat: "主动行动", label: "批量消耗隐患兑换高额体力与摸牌", val: 8.5 });
    } else {
      let spend = 0;
      for (const [rk, rv] of Object.entries(act.resourcesSpend || {})) spend += rv * (resPrice[rk] || 1.0);
      if (act.sanitySpend) spend += act.sanitySpend * m.sanSpendCost;
      if (act.bondLose) spend += m.zeroBondMode ? 0 : Math.min(2.2, act.bondLose * m.bondLoseCost);
      if (act.spendSelfTokens && !pureActionFuel) spend += act.spendSelfTokens * 1.8;

      const evalSubEffect = (ef, isBranch) => {
        let g = 0;
        for (const [rk, rv] of Object.entries(ef.resourcesGain || {})) g += rv * (resPrice[rk] || 1.0);
        if (isBranch) {
          for (const [rk, rv] of Object.entries(ef.resourcesSpend || {})) g -= rv * (resPrice[rk] || 1.0);
          if (ef.sanitySpend) g -= ef.sanitySpend * m.sanSpendCost;
          if (ef.spendSelfTokens) g -= ef.spendSelfTokens * 1.8;
        }
        if (ef.sanityGain) g += ef.sanityGain * m.sanGainVal;
        if (ef.bondGain) g += ef.bondGain * m.bondGainVal;
        if (ef.drawCards) g += ef.drawCards * m.drawVal;
        if (ef.lookTopPickOne) g += m.lookBase + Math.max(0, ef.lookTopPickOne - 2) * 0.5;
        if (ef.advanceAuthority) g += ef.advanceAuthority * m.authVal;
        if (ef.advanceChaos) g += ef.advanceChaos * m.chaosVal;
        if (ef.lightMapNodes) g += ef.lightMapNodes * m.lightMapVal;
        if (ef.addSelfTokens) {
          const tokUnit = vp.perSelfToken ? (m.vpVal / vp.perSelfToken) : 2.4;
          g += ef.addSelfTokens * tokUnit;
        }
        if (ef.addAnyItemTokens) g += ef.addAnyItemTokens * 2.7;
        if (ef.scaledGain) {
          const sga = ef.scaledGain;
          const estFa = Math.min(sga.maxFactor || 6, 3.6);
          g += estFa * (sga.amount || 2) * (resPrice[sga.resource || "stamina"] || 1.0);
        }
        return g;
      };

      let gain = evalSubEffect(act, false);
      if (act.chooseOne && act.chooseOne.length > 0) {
        let best = 0;
        for (const ch of act.chooseOne) {
          const gv = evalSubEffect(ch.effect || {}, true);
          if (gv > best) best = gv;
        }
        gain = best + 0.45;
      }
      let effTurns = actTurns;
      if (pureActionFuel) {
        const tokSupply = (imm.addSelfTokens || 0)
          + (pas.addSelfTokenOnVisitPanels ? 1.5 : 0)
          + ((pas.onLightMapNode && pas.onLightMapNode.addSelfTokens) ? 2.2 : 0);
        effTurns = Math.min(actTurns, (tokSupply / act.spendSelfTokens) * 0.72);
      } else if (spend >= 5.0) {
        effTurns = Math.min(actTurns, 2.0);
      }
      const netPerTurn = Math.max(0, gain - spend);
      const v = netPerTurn * effTurns;
      actVal += v;
      outItems.push({ cat: "主动行动", label: `每日主动净收益 ${netPerTurn.toFixed(2)} × ${effTurns.toFixed(1)} 次`, val: v });
    }
  }

  let nonSelfVpNormPts = vp.fixed || 0;
  let nonSelfVpHighPts = vp.fixed || 0;
  if (vp.perTag) {
    const ptTag = typeof vp.perTag === "object" ? vp.perTag.tag : vp.perTag;
    const div = (typeof vp.perTag === "object" ? vp.perTag.per : vp.multiplier) || 2;
    const mult = vp.multiplier || 1;
    const narrow = new Set(["trust","sanity","clue","freedom"]);
    const normCnt = narrow.has(ptTag) ? 8 : 10;
    const highCnt = narrow.has(ptTag) ? 12 : 16;
    nonSelfVpNormPts += Math.floor(normCnt / div) * mult;
    nonSelfVpHighPts += Math.floor(highCnt / div) * mult;
  }
  if (vp.perBond) {
    nonSelfVpNormPts += Math.floor(70 / vp.perBond) * (vp.multiplier || 1);
    nonSelfVpHighPts += Math.floor(96 / vp.perBond) * (vp.multiplier || 1);
  }
  if (vp.perSanity) {
    nonSelfVpNormPts += Math.floor(78 / vp.perSanity) * (vp.multiplier || 1);
    nonSelfVpHighPts += Math.floor(96 / vp.perSanity) * (vp.multiplier || 1);
  }
  if (vp.perSettledEvent) {
    nonSelfVpNormPts += Math.floor(10 / vp.perSettledEvent) * (vp.multiplier || 1);
    nonSelfVpHighPts += Math.floor(16 / vp.perSettledEvent) * (vp.multiplier || 1);
  }
  if (vp.perAllAutonomySeats) {
    nonSelfVpNormPts += Math.floor(10 / vp.perAllAutonomySeats) * (vp.multiplier || 1);
    nonSelfVpHighPts += Math.floor(16 / vp.perAllAutonomySeats) * (vp.multiplier || 1);
  }

  let vpNormPts = nonSelfVpNormPts;
  let vpHighPts = nonSelfVpHighPts;
  let selfTokExtraNormSE = 0;
  let selfTokExtraHighSE = 0;
  if (vp.perSelfToken) {
    const perActTok = act.addSelfTokens || 0;
    const initTok = imm.addSelfTokens || 0;
    const extNorm = card.hasItemTokens ? 2 : 0;
    const extHigh = card.hasItemTokens ? 5 : 0;
    const totalTokNorm = initTok + Math.round(perActTok * actTurns) + extNorm;
    const totalTokHigh = initTok + Math.round(perActTok * (actTurns + 1.5)) + extHigh;
    selfTokExtraNormSE = (extNorm / vp.perSelfToken) * m.vpVal;
    selfTokExtraHighSE = selfTokExtraNormSE + ((totalTokHigh - totalTokNorm) / vp.perSelfToken) * m.vpVal;
    vpNormPts += Math.floor(totalTokNorm / vp.perSelfToken) * (vp.multiplier || 1);
    vpHighPts += Math.floor(totalTokHigh / vp.perSelfToken) * (vp.multiplier || 1);
  }

  const vpValNorm = nonSelfVpNormPts * m.vpVal + selfTokExtraNormSE;
  const vpValHigh = nonSelfVpHighPts * m.vpVal + selfTokExtraHighSE;
  if (vpValNorm !== 0 || vpNormPts !== 0) {
    outItems.push({ cat: "终局因果力", label: `常规期望约 ${vpNormPts} 点因果力（大成可达 ${vpHighPts} 点）`, val: vpValNorm });
  }

  let tagVal = 0;
  const tags = card.tags || [];
  if (card.type !== "red") {
    for (const t of tags) tagVal += (t === "truth") ? 1.3 : 0.45;
  }
  if (tags.includes("psy") || tags.includes("trust")) tagVal += 0.35;
  if (tagVal > 0) {
    outItems.push({ cat: "常驻标志与支付弹性", label: card.type === "red" ? "专用资源抵扣灵活性" : "在场常驻标志协同与抵扣弹性", val: tagVal });
  }

  const totalNorm = immVal + attrVal + pasVal + actVal + vpValNorm + tagVal;
  const totalHigh = immVal + attrVal + pasVal + actVal + vpValHigh + tagVal;
  const ratioNorm = totalCost > 0 ? (totalNorm / totalCost) : 0;
  const ratioHigh = totalCost > 0 ? (totalHigh / totalCost) : 0;

  let status = "ok";
  let statusText = "处于同档均衡区间";
  if (ratioNorm > gate.band[1] || ratioHigh > 3.45) {
    status = "high";
    statusText = "高于同档常规上限";
  } else if (ratioNorm < gate.band[0]) {
    status = "low";
    statusText = "低于同档常规基准";
  }

  return {
    totalCost, totalNorm, totalHigh,
    netNorm: totalNorm - totalCost,
    ratioNorm, ratioHigh,
    vpNormPts, vpHighPts,
    nights, actTurns, gate,
    status, statusText,
    costItems, outItems
  };
}

function typeBadge(type) {
  if (type === "green") return '<span class="badge badge-green">绿牌 · 即时</span>';
  if (type === "blue") return '<span class="badge badge-blue">蓝牌 · 常驻</span>';
  return '<span class="badge badge-red">红牌 · 事件</span>';
}

function tagBadges(tags) {
  return (tags || []).map(t => `<span class="badge badge-neutral">${TAG_LABELS[t] || t}</span>`).join("");
}

function ratioBadge(ev) {
  const cls = ev.status === "high" ? "badge-red" : (ev.status === "low" ? "badge-amber" : "badge-green");
  return `<span class="badge ${cls}">${ev.ratioNorm.toFixed(2)} 倍</span>`;
}

function diffBadge(card) {
  if (!card.diffInfo || card.diffInfo.kind === "unchanged") return "";
  if (card.diffInfo.kind === "added") return '<span class="badge badge-purple">本次新增</span>';
  const oldNote = card.diffInfo.oldName ? `（原：${escapeHtml(card.diffInfo.oldName)}）` : "";
  return `<span class="badge badge-amber">本次重铸${oldNote}</span>`;
}

function renderCardTile(card) {
  const ev = evaluateCard(card);
  const ui = card.cleanUi;
  const q = GLOBAL_SEARCH_QUERY;
  const lines = [];
  if (ui.reqText) lines.push(`<div class="eff-line"><span class="eff-label">条件：</span>${highlightMatch(ui.reqText, q)}</div>`);
  if (ui.immediateText) lines.push(`<div class="eff-line"><span class="eff-label">打出：</span>${highlightMatch(ui.immediateText, q)}</div>`);
  if (ui.passiveText) lines.push(`<div class="eff-line"><span class="eff-label">${highlightMatch(ui.passiveText, q)}</span></div>`);
  if (ui.actionText) lines.push(`<div class="eff-line"><span class="eff-label">${highlightMatch(ui.actionText, q)}</span></div>`);
  if (ui.redeemText) lines.push(`<div class="eff-line"><span class="eff-label">${highlightMatch(ui.redeemText, q)}</span></div>`);
  if (ui.vpText) lines.push(`<div class="eff-line" style="color:var(--primary);font-weight:600;"><span class="eff-label">终局：</span>${highlightMatch(ui.vpText, q)}</div>`);

  return `
    <div class="game-card type-${card.type}" onclick="openCardDrawer('${card.code}')">
      <div>
        <div class="card-head">
          <div style="display:flex;align-items:center;gap:8px;">
            <span class="cost-orb">${card.cost}</span>
            <div>
              <div style="font-weight:700;font-size:14px;">${highlightMatch(card.code + " · " + card.name, q)}</div>
              <div style="font-size:11.5px;color:var(--fg-muted);">${escapeHtml(card.origin.subCategory)}</div>
            </div>
          </div>
          <div style="display:flex;flex-direction:column;align-items:flex-end;gap:4px;">
            ${typeBadge(card.type)}
            ${diffBadge(card)}
          </div>
        </div>
        <div class="tag-row" style="margin:7px 0;">${tagBadges(card.tags)}</div>
        <div>${lines.join("")}</div>
      </div>
      <div class="card-foot">
        <span>投入 <b>${ev.totalCost.toFixed(1)}</b> · 产出 <b>${ev.totalNorm.toFixed(1)}</b></span>
        ${ratioBadge(ev)}
      </div>
    </div>
  `;
}

// ---------------- 全局搜索下拉与跨页过滤 ----------------
function updateGlobalSearchSummary() {
  const poolCards = getPoolCards();
  const matched = poolCards.filter(c => matchesGlobalFilter(c));
  const summaryEl = document.getElementById("globalFilterSummary");
  if (GLOBAL_SEARCH_QUERY || ONLY_CHANGED_CARDS) {
    summaryEl.textContent = `当前筛选命中 ${matched.length} / ${poolCards.length} 张`;
  } else {
    summaryEl.textContent = "";
  }
  document.getElementById("globalSearchClearBtn").classList.toggle("hidden", !GLOBAL_SEARCH_QUERY);
  document.getElementById("onlyChangedToggleBtn").classList.toggle("btn-amber-active", ONLY_CHANGED_CARDS);
}

function renderSearchDropdown() {
  const dd = document.getElementById("globalSearchDropdown");
  const q = GLOBAL_SEARCH_QUERY;
  if (!q) {
    dd.classList.remove("open");
    dd.innerHTML = "";
    return;
  }
  const routeNameMap = Object.fromEntries(DB.routes.map(r => [r.id, r.name]));
  const allMatches = DB.cards.filter(c => matchesGlobalFilter(c, q, false));
  if (allMatches.length === 0) {
    dd.innerHTML = `<div style="padding:12px 14px;color:var(--fg-muted);font-size:13px;">未找到包含“${escapeHtml(q)}”的卡牌</div>`;
    dd.classList.add("open");
    return;
  }
  const topList = allMatches.slice(0, 14);
  dd.innerHTML = `
    <div style="padding:7px 13px;background:var(--surface-alt);font-size:12px;color:var(--fg-muted);display:flex;justify-content:space-between;">
      <span>全库共匹配 <b>${allMatches.length}</b> 张卡牌（点击任意项直接查看完整精算单）</span>
      <span>下方看板与总表已同步过滤</span>
    </div>
    ${topList.map(c => `
      <div class="search-dd-item" onclick="onPickSearchItem('${c.code}')">
        <div style="display:flex;align-items:center;gap:9px;">
          <span class="cost-orb" style="min-width:26px;height:26px;font-size:13px;">${c.cost}</span>
          <div>
            <div style="font-weight:700;font-size:13.5px;">${highlightMatch(c.code + " · " + c.name, q)} ${diffBadge(c)}</div>
            <div style="font-size:12px;color:var(--fg-muted);">${routeNameMap[c.primaryRoute] || ""} · ${escapeHtml(c.cleanUi.immediateText || c.cleanUi.passiveText || c.cleanUi.actionText || c.cleanUi.vpText)}</div>
          </div>
        </div>
        <div style="display:flex;align-items:center;gap:6px;">
          ${typeBadge(c.type)}
        </div>
      </div>
    `).join("")}
  `;
  dd.classList.add("open");
}

window.onPickSearchItem = function(code) {
  document.getElementById("globalSearchDropdown").classList.remove("open");
  openCardDrawer(code);
};

// ---------------- TAB 1: 分流派审视看板 ----------------
function renderRoutesTab() {
  const poolCards = getPoolCards();
  const filteredPool = poolCards.filter(c => matchesGlobalFilter(c));
  const filteredMap = new Map(filteredPool.map(c => [c.code, c]));
  const poolMap = new Map(poolCards.map(c => [c.code, c]));
  const sidebar = document.getElementById("routeSidebar");
  const detail = document.getElementById("routeDetailArea");
  document.getElementById("crossTagToggleWrap").style.display = ROUTE_VIEW_MODE === "route" ? "inline-flex" : "none";

  const hasActiveSearch = Boolean(GLOBAL_SEARCH_QUERY || ONLY_CHANGED_CARDS);

  if (ROUTE_VIEW_MODE === "route") {
    sidebar.innerHTML = (hasActiveSearch ? `
      <button class="route-item ${SELECTED_ROUTE_ID === '__ALL_MATCHES__' ? 'active' : ''}" onclick="selectRoute('__ALL_MATCHES__')">
        <span>全部筛选命中结果</span>
        <span class="badge badge-amber">${filteredPool.length} 张</span>
      </button>
    ` : "") + DB.routes.map(r => {
      const allCodes = [].concat(r.tiers.base, r.tiers.engine, r.tiers.mid, r.tiers.finisher);
      const totalCnt = allCodes.filter(cid => poolMap.has(cid)).length;
      const hitCnt = allCodes.filter(cid => filteredMap.has(cid)).length;
      const act = r.id === SELECTED_ROUTE_ID ? "active" : "";
      const badgeTxt = hasActiveSearch ? `${hitCnt} / ${totalCnt}` : `${totalCnt} 张`;
      return `<button class="route-item ${act}" onclick="selectRoute('${r.id}')">
        <span>${r.name}</span>
        <span class="badge ${hasActiveSearch && hitCnt > 0 ? 'badge-blue' : 'badge-neutral'}">${badgeTxt}</span>
      </button>`;
    }).join("");

    if (hasActiveSearch && SELECTED_ROUTE_ID === "__ALL_MATCHES__") {
      detail.innerHTML = `
        <div class="panel-box">
          <div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:8px;">
            <div>
              <div style="font-size:17px;font-weight:700;">跨全流派筛选结果（共 ${filteredPool.length} 张）</div>
              <div style="font-size:12.5px;color:var(--fg-muted);margin-top:2px;">点击左侧任意单一路线可只看该路线下的命中卡牌，点击右上角清空即可恢复常规四梯队全览</div>
            </div>
            <button class="btn" onclick="resetGlobalSearchAndFilter()">清除筛选条件</button>
          </div>
        </div>
        ${filteredPool.length ? `<div class="card-grid">${filteredPool.map(renderCardTile).join("")}</div>` : `<div class="panel-box" style="color:var(--fg-muted);">当前牌盒下没有匹配的卡牌，请尝试切换到“全部牌池”或换个关键词。</div>`}
      `;
      return;
    }

    const r = DB.routes.find(x => x.id === SELECTED_ROUTE_ID) || DB.routes[0];
    if (SELECTED_ROUTE_ID === "__ALL_MATCHES__") SELECTED_ROUTE_ID = r.id;
    const primarySet = new Set([].concat(r.tiers.base, r.tiers.engine, r.tiers.mid, r.tiers.finisher));
    const cardsBase = r.tiers.base.map(id => filteredMap.get(id)).filter(Boolean);
    const cardsEng = r.tiers.engine.map(id => filteredMap.get(id)).filter(Boolean);
    const cardsMid = r.tiers.mid.map(id => filteredMap.get(id)).filter(Boolean);
    const cardsFin = r.tiers.finisher.map(id => filteredMap.get(id)).filter(Boolean);
    const mainCards = [].concat(cardsBase, cardsEng, cardsMid, cardsFin);

    let crossCards = [];
    if (INCLUDE_CROSS) {
      crossCards = filteredPool.filter(c => !primarySet.has(c.code) && c.tags.some(t => r.coreTags.includes(t) && t !== "event"));
    }

    const gCnt = mainCards.filter(c => c.type === "green").length;
    const bCnt = mainCards.filter(c => c.type === "blue").length;
    const rCnt = mainCards.filter(c => c.type === "red").length;
    const avgCost = mainCards.length ? (mainCards.reduce((s, c) => s + c.cost, 0) / mainCards.length).toFixed(1) : "0.0";
    const avgRatio = mainCards.length ? (mainCards.reduce((s, c) => s + evaluateCard(c).ratioNorm, 0) / mainCards.length).toFixed(2) : "0.00";
    const mainTag = r.coreTags[0];
    const residentTagCount = poolCards.filter(c => c.type !== "red" && c.tags.includes(mainTag)).length;

    const tierBlock = (title, list) => list.length === 0 ? "" : `
      <div style="margin-top:16px;">
        <div class="sec-title"><span>${title}</span><span class="badge badge-neutral">${list.length} 张</span></div>
        <div class="card-grid">${list.map(renderCardTile).join("")}</div>
      </div>
    `;

    detail.innerHTML = `
      <div class="panel-box">
        <div style="display:flex;flex-wrap:wrap;justify-content:space-between;align-items:flex-start;gap:10px;">
          <div style="max-width:920px;">
            <div style="font-size:18px;font-weight:700;">${r.name}</div>
            <div style="font-size:13px;color:var(--fg-muted);margin-top:4px;">${r.desc}</div>
          </div>
          <span class="badge badge-blue">本路线显示 ${mainCards.length} 张 · 当前池常驻${TAG_LABELS[mainTag] || mainTag}标志共 ${residentTagCount} 张</span>
        </div>

        <div class="grid-4" style="margin-top:14px;">
          <div class="stat-card"><div class="stat-label">三色构成（绿 / 蓝 / 红）</div><div class="stat-val">${gCnt} / ${bCnt} / ${rCnt}</div></div>
          <div class="stat-card"><div class="stat-label">平均印刷费用</div><div class="stat-val">${avgCost} 体力</div></div>
          <div class="stat-card"><div class="stat-label">平均收益投入比</div><div class="stat-val">${avgRatio} 倍</div></div>
          <div class="stat-card"><div class="stat-label">核心属性与资源</div><div class="stat-val" style="font-size:14px;">${r.coreAttrs.join("·")} / ${r.coreRes.join("·")}</div></div>
        </div>

        <div class="grid-2" style="margin-top:12px;font-size:12.5px;">
          <div class="stat-card">
            <div><b>适配角色：</b>${r.roles.join("、")}</div>
            <div style="margin-top:4px;"><b>适配天赋：</b>${r.talents.join("、")}</div>
          </div>
          <div class="stat-card">
            <div><b>联动外围面板：</b>${r.panels.join("、")}</div>
            <div style="margin-top:4px;"><b>关联里程碑与奖项：</b>${r.milestones.concat(r.awards).join("、")}</div>
          </div>
        </div>
      </div>

      ${tierBlock("第一梯队：无门槛基础发育与铺垫牌", cardsBase)}
      ${tierBlock("第二梯队：常驻减费、充能、抽牌与中盘滚雪球蓝牌", cardsEng)}
      ${tierBlock("第三梯队：中门槛过渡、反转与全局突破牌", cardsMid)}
      ${tierBlock("第四梯队：高门槛终局收官与因果力核心牌", cardsFin)}
      ${INCLUDE_CROSS ? tierBlock("跨路线兼修牌（携带本路线核心标志的其他路线卡牌）", crossCards) : ""}
      ${mainCards.length === 0 ? `<div class="panel-box" style="color:var(--fg-muted);">当前筛选条件下本路线暂无命中卡牌，可点击左侧“全部筛选命中结果”查看跨路线匹配项。</div>` : ""}
    `;
  } else {
    const tagKeys = Object.keys(TAG_LABELS);
    sidebar.innerHTML = tagKeys.map(tk => {
      const cnt = filteredPool.filter(c => c.tags.includes(tk)).length;
      const resCnt = filteredPool.filter(c => c.type !== "red" && c.tags.includes(tk)).length;
      const act = tk === SELECTED_TAG_ID ? "active" : "";
      return `<button class="route-item ${act}" onclick="selectTagView('${tk}')">
        <span>【${TAG_LABELS[tk]}】标志</span>
        <span class="badge badge-neutral">常驻 ${resCnt} / 总 ${cnt}</span>
      </button>`;
    }).join("");

    const matched = filteredPool.filter(c => c.tags.includes(SELECTED_TAG_ID));
    const resCards = matched.filter(c => c.type !== "red");
    const redCards = matched.filter(c => c.type === "red");

    detail.innerHTML = `
      <div class="panel-box">
        <div style="font-size:17px;font-weight:700;">【${TAG_LABELS[SELECTED_TAG_ID]}】标志全量卡牌检视</div>
        <div class="grid-3" style="margin-top:10px;">
          <div class="stat-card"><div class="stat-label">当前视图匹配总张数</div><div class="stat-val">${matched.length} 张</div></div>
          <div class="stat-card"><div class="stat-label">在场常驻张数（绿牌 + 蓝牌）</div><div class="stat-val">${resCards.length} 张</div></div>
          <div class="stat-card"><div class="stat-label">一次性事件红牌张数</div><div class="stat-val">${redCards.length} 张</div></div>
        </div>
      </div>
      ${resCards.length ? `<div class="sec-title"><span>在场常驻卡牌（计入标志门槛与按标志计分）</span><span class="badge badge-neutral">${resCards.length} 张</span></div><div class="card-grid">${resCards.map(renderCardTile).join("")}</div>` : ""}
      ${redCards.length ? `<div class="sec-title" style="margin-top:16px;"><span>事件红牌（结算后进入已结算事件区，不计入在场常驻标志）</span><span class="badge badge-neutral">${redCards.length} 张</span></div><div class="card-grid">${redCards.map(renderCardTile).join("")}</div>` : ""}
    `;
  }
}

window.selectRoute = function(id) { SELECTED_ROUTE_ID = id; renderRoutesTab(); };
window.selectTagView = function(tk) { SELECTED_TAG_ID = tk; renderRoutesTab(); };

// ---------------- TAB 2: 全卡牌档案与模型拆解表 ----------------
function initTableFilters() {
  const rf = document.getElementById("tblRouteFilter");
  rf.innerHTML = '<option value="all">全部 11 条路线</option>' + DB.routes.map(r => `<option value="${r.id}">${r.name}</option>`).join("");

  const pills = document.getElementById("tblTagPills");
  pills.innerHTML = `<span style="font-size:12.5px;color:var(--fg-muted);font-weight:600;">标志多选筛选：</span>` +
    Object.entries(TAG_LABELS).map(([k, v]) =>
      `<button class="btn" style="padding:3px 9px;font-size:12px;" id="tpill_${k}" onclick="toggleTblTag('${k}')">${v}</button>`
    ).join("") +
    `<button class="btn" style="padding:3px 9px;font-size:12px;" onclick="clearTblTags()">清除标志</button>`;
}

window.toggleTblTag = function(k) {
  if (TBL_SELECTED_TAGS.has(k)) TBL_SELECTED_TAGS.delete(k);
  else TBL_SELECTED_TAGS.add(k);
  const el = document.getElementById("tpill_" + k);
  if (el) el.classList.toggle("btn-primary", TBL_SELECTED_TAGS.has(k));
  renderTableTab();
};
window.clearTblTags = function() {
  TBL_SELECTED_TAGS.clear();
  Object.keys(TAG_LABELS).forEach(k => {
    const el = document.getElementById("tpill_" + k);
    if (el) el.classList.remove("btn-primary");
  });
  renderTableTab();
};

function renderTableTab() {
  const rf = document.getElementById("tblRouteFilter").value;
  const tf = document.getElementById("tblTypeFilter").value;
  const of = document.getElementById("tblOriginFilter").value;
  const cf = document.getElementById("tblCondFilter").value;
  const sortMode = document.getElementById("tblSort").value;
  const q = GLOBAL_SEARCH_QUERY;

  const routeNameMap = Object.fromEntries(DB.routes.map(r => [r.id, r.short]));

  let list = getPoolCards().filter(c => {
    if (!matchesGlobalFilter(c)) return false;
    if (rf !== "all" && c.primaryRoute !== rf) return false;
    if (tf !== "all" && c.type !== tf) return false;
    if (of !== "all") {
      if (of === "pack_base" && c.pack !== "base") return false;
      if (of !== "pack_base" && c.storyEpisode !== of) return false;
    }
    if (TBL_SELECTED_TAGS.size > 0) {
      for (const tk of TBL_SELECTED_TAGS) {
        if (!c.tags.includes(tk)) return false;
      }
    }
    const reqKeys = Object.keys(c.requirements || {});
    const vp = c.vp || {};
    const hasDyn = Boolean(vp.perTag || vp.perBond || vp.perSanity || vp.perSettledEvent || vp.perAllAutonomySeats || vp.perSelfToken);
    if (cf === "changed_v243" && (!c.diffInfo || c.diffInfo.kind === "unchanged")) return false;
    if (cf === "added_v243" && (!c.diffInfo || c.diffInfo.kind !== "added")) return false;
    if (cf === "reworked_v243" && (!c.diffInfo || c.diffInfo.kind !== "reworked")) return false;
    if (cf === "free" && reqKeys.length > 0) return false;
    if (cf === "cond" && reqKeys.length === 0) return false;
    if (cf === "vp_dyn" && !hasDyn) return false;
    if (cf === "vp_any" && Object.keys(vp).length === 0) return false;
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
    if (sortMode === "net_desc") return eb.netNorm - ea.netNorm;
    return parseInt(a.code.slice(1), 10) - parseInt(b.code.slice(1), 10);
  });

  document.getElementById("tblCountSummary").textContent = `筛选结果：共 ${list.length} 张卡牌`;
  document.getElementById("tblBody").innerHTML = list.map(c => {
    const ev = evalMap.get(c.code);
    const ui = c.cleanUi;
    const parts = [];
    if (ui.reqText) parts.push(`<b>[${highlightMatch(ui.reqText, q)}]</b>`);
    if (ui.immediateText) parts.push(highlightMatch(ui.immediateText, q));
    if (ui.passiveText) parts.push(highlightMatch(ui.passiveText, q));
    if (ui.actionText) parts.push(highlightMatch(ui.actionText, q));
    if (ui.redeemText) parts.push(highlightMatch(ui.redeemText, q));
    if (ui.vpText) parts.push(`<span style="color:var(--primary);font-weight:600;">终局：${highlightMatch(ui.vpText, q)}</span>`);
    return `
      <tr class="clickable-row" onclick="openCardDrawer('${c.code}')">
        <td style="font-weight:700;">${highlightMatch(c.code, q)}</td>
        <td style="font-weight:700;">${highlightMatch(c.name, q)} ${diffBadge(c)}</td>
        <td>${typeBadge(c.type)}</td>
        <td style="font-weight:700;">${c.cost}</td>
        <td><div class="tag-row">${tagBadges(c.tags)}</div></td>
        <td>${routeNameMap[c.primaryRoute] || c.primaryRoute}</td>
        <td style="font-size:12px;color:var(--fg-muted);">${escapeHtml(c.origin.subCategory)}</td>
        <td style="font-size:12.5px;max-width:440px;">${parts.join(" · ")}</td>
        <td>${ev.totalCost.toFixed(1)}</td>
        <td>${ev.totalNorm.toFixed(1)}</td>
        <td>${ratioBadge(ev)}</td>
      </tr>
    `;
  }).join("");
}

// ---------------- 单卡详情抽屉（含 v2.4.0 -> 实时版本演进对比） ----------------
window.openCardDrawer = function(code) {
  const card = DB.cards.find(c => c.code === code);
  if (!card) return;
  CURRENT_DRAWER_CODE = code;
  const ev = evaluateCard(card);
  const ui = card.cleanUi;
  const routeObj = DB.routes.find(r => r.id === card.primaryRoute);

  const payHints = [];
  if (card.tags.includes("psy")) payHints.push(`支持【异能】抵扣（默认每点抵 2 体力，最高可抵 ${Math.floor(card.cost / 2)} 点异能）`);
  if (card.tags.includes("trust")) {
    const mod3 = card.cost % 3 === 0 ? "印刷费为 3 的整倍数，零找零浪费" : `印刷费除以 3 余 ${card.cost % 3}`;
    payHints.push(`支持【信任度】抵扣（默认每点抵 3 体力，${mod3}）`);
  }
  if (payHints.length === 0) payHints.push("纯【体力】支付卡牌（仅吃对应标志减费或全局减费）");

  let diffHtml = "";
  if (card.diffInfo && card.diffInfo.kind === "added") {
    diffHtml = `<div class="diff-box"><b>★ 本次版本新增卡牌（${card.code}）：</b>为补齐跨体系非对称中盘滚雪球引擎新增，实时读取自 <code>godot/data/game_data.json</code>。</div>`;
  } else if (card.diffInfo && card.diffInfo.kind === "reworked") {
    diffHtml = `
      <div class="diff-box">
        <div><b>★ 版本演进对照（v2.4.0 旧版 → 当前 v${DB.version} 实时版）：</b></div>
        <div style="margin-top:4px;color:var(--fg-muted);"><b>v2.4.0 原貌（${escapeHtml(card.diffInfo.oldFullName)}）：</b>${escapeHtml(card.diffInfo.oldSummary)}</div>
      </div>
    `;
  }

  document.getElementById("cardDrawerBody").innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">
      <div style="display:flex;align-items:center;gap:10px;">
        <span class="cost-orb" style="font-size:17px;min-width:36px;height:36px;">${card.cost}</span>
        <div>
          <div style="font-size:18px;font-weight:700;">${escapeHtml(card.code + " · " + card.name)}</div>
          <div style="font-size:12.5px;color:var(--fg-muted);">${routeObj ? routeObj.name : ""} · ${ev.gate.name}</div>
        </div>
      </div>
      <button class="btn" onclick="closeCardDrawer()">关闭</button>
    </div>

    <div style="display:flex;flex-wrap:wrap;gap:6px;margin-bottom:12px;">
      ${typeBadge(card.type)}
      ${tagBadges(card.tags)}
      <span class="badge badge-neutral">${escapeHtml(card.origin.subCategory)}</span>
      ${diffBadge(card)}
    </div>

    ${diffHtml}

    <div class="panel-box" style="background:var(--surface-warm);">
      <div class="eff-line"><span class="eff-label">前置条件：</span>${escapeHtml(ui.reqText || "无")}</div>
      ${ui.immediateText ? `<div class="eff-line"><span class="eff-label">即时效果：</span>${escapeHtml(ui.immediateText)}</div>` : ""}
      ${ui.passiveText ? `<div class="eff-line"><span class="eff-label">常驻效果：</span>${escapeHtml(ui.passiveText.replace(/^被动：/, ""))}</div>` : ""}
      ${ui.actionText ? `<div class="eff-line"><span class="eff-label">主动行动：</span>${escapeHtml(ui.actionText.replace(/^行动（每日1次）：|^行动：/, ""))}</div>` : ""}
      ${ui.redeemText ? `<div class="eff-line"><span class="eff-label">标记兑现：</span>${escapeHtml(ui.redeemText.replace(/^兑现：/, ""))}</div>` : ""}
      ${ui.vpText ? `<div class="eff-line" style="color:var(--primary);font-weight:700;"><span class="eff-label">终局因果力：</span>${escapeHtml(ui.vpText)}</div>` : ""}
      <div class="eff-line" style="margin-top:6px;font-size:12px;color:var(--fg-muted);"><span class="eff-label">支付特性：</span>${payHints.join("，")}</div>
    </div>

    <div class="sec-title"><span>逐项数值精算账单</span>${ratioBadge(ev)}</div>
    <div class="grid-3" style="margin-bottom:10px;">
      <div class="stat-card"><div class="stat-label">总投入折算体力</div><div class="stat-val">${ev.totalCost.toFixed(2)}</div></div>
      <div class="stat-card"><div class="stat-label">常规总产出（净差 ${ev.netNorm >= 0 ? "+" : ""}${ev.netNorm.toFixed(2)}）</div><div class="stat-val">${ev.totalNorm.toFixed(2)}</div></div>
      <div class="stat-card"><div class="stat-label">大成上限产出（${ev.ratioHigh.toFixed(2)} 倍）</div><div class="stat-val">${ev.totalHigh.toFixed(2)}</div></div>
    </div>
    <div style="font-size:12px;color:var(--fg-muted);margin-bottom:8px;">
      同门槛档位目标收益投入比区间：<b>${ev.gate.band[0].toFixed(2)} 倍 ～ ${ev.gate.band[1].toFixed(2)} 倍</b>（当前状态：<b>${ev.statusText}</b>）
    </div>

    <table class="data-table" style="margin-bottom:14px;">
      <thead><tr><th>收支方向</th><th>拆解项目</th><th>折算体力值</th></tr></thead>
      <tbody>
        ${ev.costItems.map(it => `<tr><td><span class="badge badge-red">投入成本</span></td><td>${escapeHtml(it.label)}</td><td>-${it.val.toFixed(2)}</td></tr>`).join("")}
        ${ev.outItems.map(it => `<tr><td><span class="badge badge-green">${escapeHtml(it.cat)}</span></td><td>${escapeHtml(it.label)}</td><td>+${it.val.toFixed(2)}</td></tr>`).join("")}
      </tbody>
    </table>

    <div class="sec-title">原著考据与词源场景</div>
    <div style="font-size:13px;margin-bottom:8px;"><b>出处定位：</b>${escapeHtml(card.origin.scene)}</div>
    ${card.memoryQuote ? `<div class="quote-box">${escapeHtml(card.memoryQuote)}</div>` : ""}

    <div style="margin-top:16px;display:flex;flex-wrap:wrap;gap:10px;">
      <button class="btn btn-primary" onclick="loadCardIntoDesigner('${card.code}')">以此牌为模板载入新卡设计器</button>
    </div>
  `;
  document.getElementById("cardDrawer").classList.add("open");
};

window.closeCardDrawer = function() {
  document.getElementById("cardDrawer").classList.remove("open");
};
document.getElementById("cardDrawer").addEventListener("click", (e) => {
  if (e.target.id === "cardDrawer") closeCardDrawer();
});

// ---------------- TAB 3: 角色、天赋、院外探明坐标与里程碑奖项 ----------------
function renderBoardTab() {
  const bc = DB.balanceConfig;
  const sa = bc.standardActions;
  const el = document.getElementById("boardContent");
  const outsideList = DB.outsideNodes || bc.outsideNodes || [];

  const roleOpts = DB.roles.map(r => `<option value="${r.code}">${r.code} · ${r.name}</option>`).join("");
  const talOpts = DB.talents.map(t => `<option value="${t.code}">${t.code} · ${t.name}</option>`).join("");

  const outsideHtml = outsideList.length ? `
    <div class="panel-box">
      <div class="sec-title" style="margin-top:0;">
        <span>8 处院外探明坐标（v2.4.1 新增 · 对标太空城 · 每局 A 组 4 选 2 + B 组 4 选 2 布置于地图四角）</span>
        <span class="badge badge-blue">冗余线索泄洪出口 · 不推进 12 格院内路线</span>
      </div>
      <div style="font-size:12.5px;color:var(--fg-muted);margin-bottom:8px;">
        设计定位：满足对应常驻标志门槛后可消耗冗余线索探明，单点线索性价比刻意低于点亮院内房间，每处全场先到先得限探明 1 次，计入【摸清外围】与【核心渗透】。
      </div>
      <div style="overflow:auto;">
        <table class="data-table">
          <thead><tr><th>抽样分组</th><th>坐标名称</th><th>暗房方位</th><th>常驻标志门槛</th><th>探明消耗</th><th>因果力与即时回馈</th><th>原著坐标考据</th></tr></thead>
          <tbody>
            ${outsideList.map(on => {
              const rq = on.requirements || {};
              const reqTxt = on.reqTag
                ? `在场至少 ${on.reqCount || 1} 枚【${TAG_LABELS[on.reqTag] || on.reqTag}】`
                : (rq.minTruth ? `在场至少 ${rq.minTruth} 枚【真相】` : (rq.minTag ? `在场至少 ${rq.minTag.count} 枚【${TAG_LABELS[rq.minTag.tag] || rq.minTag.tag}】` : "无"));
              const grp = on.group || on.poolGroup || "A";
              const rewParts = [`<b>+${on.vp || 0} 点因果力</b>`].concat(synthesizeEffectParts(on.reward || {}, DB.labels, false));
              return `<tr>
                <td><span class="badge ${grp === 'A' ? 'badge-blue' : 'badge-green'}">${grp} 组</span></td>
                <td style="font-weight:700;">${escapeHtml(on.name)}</td>
                <td>${escapeHtml(on.motif || on.subLabel || on.id)}</td>
                <td>${reqTxt}</td>
                <td><b>${on.clueCost} 线索</b></td>
                <td>${rewParts.join("，")}</td>
                <td style="font-size:12px;color:var(--fg-muted);">${escapeHtml(on.loreText || on.quote || "")}</td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>
    </div>
  ` : "";

  const mMap = {
    lit_nodes: "已点亮院内加院外节点数",
    truth_tags: "在场真相标志数",
    autonomy_seats: "己方外围常驻标记数",
    in_play_cards: "在场绿牌加蓝牌总数",
    bond_value: "当前羁绊点数",
    sanity_value: "当前理智点数",
    sub_resources_stock: "四项副资源库存总和",
    exp_value: "当前实验价值"
  };
  const aMap = {
    truth_tags: "在场真相标志数",
    autonomy_seats: "己方外围常驻标记数",
    bond_tags: "在场羁绊标志数（无上限）",
    bond_value: "最终羁绊点数",
    settled_events: "已结算事件牌数",
    algebraic_attributes: "六项属性代数和",
    map_total_vp: "院内加院外地图节点总得分",
    inner_lit_nodes: "中环加中枢己方节点数",
    sanity_freedom_tags: "在场理智加自由标志总数（无上限）",
    sanity_value: "最终理智点数",
    item_outside_tags: "在场物品加外界标志总数"
  };

  el.innerHTML = `
    <div class="panel-box">
      <div class="sec-title" style="margin-top:0;"><span>双角色合并与双天赋开局面板模拟器</span><span class="badge badge-blue">实机扣减 ${bc.dualRoleStaminaDeduction} 体力 · 理智算术均值四舍五入</span></div>
      <div class="grid-4">
        <div class="form-field"><label>主角色</label><select id="sim_r1" onchange="updateRoleSim()">${roleOpts}</select></div>
        <div class="form-field"><label>副角色（可选单角色）</label><select id="sim_r2" onchange="updateRoleSim()"><option value="">单角色模式（不选副角色）</option>${roleOpts}</select></div>
        <div class="form-field"><label>天赋一</label><select id="sim_t1" onchange="updateRoleSim()">${talOpts}</select></div>
        <div class="form-field"><label>天赋二</label><select id="sim_t2" onchange="updateRoleSim()">${talOpts}</select></div>
      </div>
      <div id="roleSimResult" style="margin-top:12px;"></div>
    </div>

    ${outsideHtml}

    <div class="grid-2">
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">
          <span>里程碑池（共 ${bc.milestones.length} 项 · 每局随机抽 ${bc.activeMilestonesPerMatch || 5} 项抢 ${bc.maxClaimedMilestones} 项）</span>
          <span class="badge badge-amber">花 ${bc.milestoneClaimStaminaCost} 体力得 ${(bc.milestones[0] || {}).vp || 6} 点因果力</span>
        </div>
        <table class="data-table">
          <thead><tr><th>里程碑名</th><th>标志</th><th>中盘达标门槛（双人 / 单人）</th><th>奖励</th></tr></thead>
          <tbody>
            ${bc.milestones.map(ms => {
              const soloNote = ms.soloTargetValue && ms.soloTargetValue !== ms.targetValue ? `（单人 ${ms.soloTargetValue}）` : "";
              return `<tr>
                <td style="font-weight:700;">${escapeHtml(ms.name)}</td>
                <td><span class="badge badge-neutral">${TAG_LABELS[ms.iconTag] || ms.iconTag}</span></td>
                <td>${mMap[ms.metric] || ms.metric} 达到 <b>${ms.targetValue}</b>${soloNote}</td>
                <td><b>${ms.vp} 点因果力</b></td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">
          <span>奖项池（共 ${bc.awards.length} 项 · 每局随机抽 ${bc.activeAwardsPerMatch || 5} 项开 ${bc.maxFundedAwards} 项）</span>
          <span class="badge badge-amber">费用 ${bc.awardFundStaminaCosts.join(" / ")} 体力 · 开启者守擂破平</span>
        </div>
        <table class="data-table">
          <thead><tr><th>奖项名</th><th>标志</th><th>终局比拼维度（平局由开启者独得）</th><th>头名奖励</th></tr></thead>
          <tbody>
            ${bc.awards.map(aw => `<tr>
              <td style="font-weight:700;">${escapeHtml(aw.name)}</td>
              <td><span class="badge badge-neutral">${TAG_LABELS[aw.iconTag] || aw.iconTag}</span></td>
              <td>${aMap[aw.metric] || aw.metric}（单人达标线 <b>${aw.soloThreshold}</b>）</td>
              <td><b>${aw.firstPlaceVp} 点因果力</b></td>
            </tr>`).join("")}
          </tbody>
        </table>
      </div>
    </div>

    <div class="panel-box">
      <div class="sec-title" style="margin-top:0;"><span>8 名可选角色完整面板基准（R01 ～ R08）</span></div>
      <div style="overflow:auto;">
        <table class="data-table">
          <thead><tr><th>编号</th><th>角色名称</th><th>起始体力</th><th>起始理智</th><th>自带标志</th><th>起始属性与资源</th><th>专属被动或每日主动技能</th></tr></thead>
          <tbody>
            ${DB.roles.map(r => {
              const atts = Object.entries(r.startingAttributes || {}).map(([k,v]) => `${ATTR_LABELS[k]}${v>=0?"+":""}${v}`).join("、");
              const res = Object.entries(r.startingResources || {}).map(([k,v]) => `${RES_LABELS[k]}+${v}`).join("、");
              const initStr = [atts, res].filter(Boolean).join("，") || "无";
              return `<tr>
                <td style="font-weight:700;">${r.code}</td>
                <td style="font-weight:700;">${escapeHtml(r.name)}</td>
                <td>${r.startingStamina}</td>
                <td>${r.startingSanity}</td>
                <td>${tagBadges(r.tags)}</td>
                <td>${initStr}</td>
                <td>${escapeHtml(r.cleanUi.passiveText || r.cleanUi.actionText)}</td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>
    </div>

    <div class="panel-box">
      <div class="sec-title" style="margin-top:0;"><span>14 项起始天赋完整数值基准（T01 ～ T14）</span></div>
      <div style="overflow:auto;">
        <table class="data-table">
          <thead><tr><th>编号</th><th>天赋名称</th><th>自带标志</th><th>即时效果</th><th>台词引言</th></tr></thead>
          <tbody>
            ${DB.talents.map(t => `<tr>
              <td style="font-weight:700;">${t.code}</td>
              <td style="font-weight:700;">${escapeHtml(t.name)}</td>
              <td>${tagBadges(t.tags) || '<span style="color:var(--fg-muted);">无</span>'}</td>
              <td>${escapeHtml(t.cleanUi.effectText)}</td>
              <td style="font-size:12px;color:var(--fg-muted);">${escapeHtml(t.quote)}</td>
            </tr>`).join("")}
          </tbody>
        </table>
      </div>
    </div>

    <div class="grid-2">
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;"><span>7 块外围自主行动面板（均开放 ${bc.maxSeatsPerPanel} 个常驻席位）</span></div>
        <div style="font-size:12.5px;color:var(--fg-muted);margin-bottom:8px;">
          每日默认可访问 <b>${bc.baseAutonomyDailyLimit} 次</b>，单次访问消耗 <b>1 机会</b>（或已打好关系话事人花 <b>${bc.talkTrustCost} 信任度</b>，或直接花 <b>${bc.talkStaminaCost} 体力</b>）
        </div>
        <table class="data-table">
          <thead><tr><th>面板</th><th>打好关系或购买地图</th><th>7 格轨道收获</th><th>常驻收获</th></tr></thead>
          <tbody>
            ${bc.autonomyPanels.map(p => {
              const staSeat = p.relationCost >= 6 ? 18 : (p.relationCost === 4 ? 14 : 9);
              const costUnit = p.category === "person" ? "信任度" : "线索";
              const trackUnitMap = { stamina: "体力", psy: "异能", trust: "信任度", hazard: "隐患", draw: "摸牌张数", sanity: "恢复理智", salvage: "弃牌堆翻N选1" };
              const rb = p.residentBonus || {};
              let rbText = "";
              if (rb.resourcesGain) rbText = Object.entries(rb.resourcesGain).map(([k,v]) => `获得 ${v} ${RES_LABELS[k] || k}`).join("、");
              else if (rb.drawThenDiscard) rbText = `摸 ${rb.drawThenDiscard} 张牌再弃 ${rb.drawThenDiscard} 张手牌`;
              else if (rb.sanityGain) rbText = `恢复 ${rb.sanityGain} 点理智`;
              else if (rb.peekTopBuyOrDiscard) rbText = "看牌堆顶 1 张，可付 3 体力买留否则弃置";
              return `<tr>
                <td style="font-weight:700;">${escapeHtml(p.name)}</td>
                <td>${p.relationCost} ${costUnit} 或 ${staSeat} 体力</td>
                <td>[${p.trackValues.join(", ")}] ${trackUnitMap[p.trackRewardType] || ""}</td>
                <td>${rbText}</td>
              </tr>`;
            }).join("")}
          </tbody>
        </table>
      </div>

      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;"><span>7 项公共标准行动与全局三条进度条（合计 ${bc.routeMax + bc.authorityMax + bc.chaosMax} 格）</span></div>
        <div style="font-size:12.5px;margin-bottom:8px;">
          全局进度条：<b>路线 ${bc.routeMax} 格</b> + <b>权限 ${bc.authorityMax} 格</b>（中环要求 ${bc.midRingAuthorityReq} 否则扣 ${bc.midRingSanityPenalty} 理智，中枢要求 ${bc.coreRingAuthorityReq} 否则扣 ${bc.coreRingSanityPenalty} 理智） + <b>混乱 ${bc.chaosMax} 格</b>（第 3 格 +5 体力，第 6 格 +2 线索，第 10 格摸 1 张牌，第 13 格 +1 权限）
        </div>
        <table class="data-table">
          <thead><tr><th>标准行动</th><th>消耗</th><th>直接效果</th><th>溢价定位</th></tr></thead>
          <tbody>
            <tr><td><b>舍弃</b></td><td>弃 1 张手牌</td><td>获得 ${sa.discardCardStaminaGain} 体力（有废纸篓时得 2 体力）</td><td>废牌回收保底出口</td></tr>
            <tr><td><b>冥想</b></td><td>${sa.meditateStaminaCost} 体力</td><td>恢复 ${sa.meditateSanityGain} 点理智（疯狂状态可用）</td><td>每点理智 0.67 体力兜底</td></tr>
            <tr><td><b>贴贴</b></td><td>${sa.cuddleStaminaCost} 体力</td><td>提升 ${sa.cuddleBondGain} 点羁绊（仅三轨全部推满后解锁）</td><td>收官日余钱转羁绊出口</td></tr>
            <tr><td><b>卖萌</b></td><td>${sa.actCuteStaminaCost} 体力</td><td>提升 ${sa.actCuteFreedomGain} 点自由属性</td><td>防机会断档保底</td></tr>
            <tr><td><b>蓄意破坏</b></td><td>${sa.sabotageStaminaCost} 体力</td><td>推进 1 格混乱（同时 +1 实验价值）</td><td>对比 4 点隐患推轨</td></tr>
            <tr><td><b>配合实验</b></td><td>${sa.cooperateStaminaCost} 体力</td><td>提升 1 格权限（同时 +1 实验价值）</td><td>无权限牌时的公共保底</td></tr>
            <tr><td><b>侦查路线</b></td><td>${sa.scoutRouteStaminaCost} 体力</td><td>点亮 1 处相邻地图节点（同时 +1 实验价值）</td><td>对比 4 点线索点亮节点</td></tr>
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
  let bond = bc.initialBond;
  let exp = bc.initialExpValue;
  const atts = { physique: 0, compute: 0, charm: 0, freedom: 0, perception: 0, scheme: 0 };
  const res = { psy: 0, trust: 0, opp: 0, clue: 0, hazard: 0 };
  const tags = [];

  for (const r of [r1, r2].filter(Boolean)) {
    tags.push(...(r.tags || []));
    for (const [k, v] of Object.entries(r.startingAttributes || {})) atts[k] = (atts[k] || 0) + v;
    for (const [k, v] of Object.entries(r.startingResources || {})) {
      if (k === "stamina") sta += v;
      else res[k] = (res[k] || 0) + v;
    }
  }
  for (const t of [t1, t2].filter(Boolean)) {
    tags.push(...(t.tags || []));
    const ef = t.effect || {};
    for (const [k, v] of Object.entries(ef.attributes || {})) atts[k] = (atts[k] || 0) + v;
    for (const [k, v] of Object.entries(ef.resourcesGain || {})) {
      if (k === "stamina") sta += v;
      else res[k] = (res[k] || 0) + v;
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
      <div class="stat-card"><div class="stat-label">买牌前可用体力（每留1张扣3）</div><div class="stat-val">${sta} 体力（全买10张剩 ${sta - 30}）</div></div>
      <div class="stat-card"><div class="stat-label">开局理智 / 羁绊 / 实验价值</div><div class="stat-val">${san} / ${bond} / ${exp}</div></div>
      <div class="stat-card"><div class="stat-label">首日六项属性</div><div class="stat-val" style="font-size:13px;">${Object.entries(atts).map(([k,v]) => `${ATTR_LABELS[k]}${v}`).join(" · ")}</div></div>
      <div class="stat-card"><div class="stat-label">自带常驻标志与首日机会</div><div class="stat-val" style="font-size:13px;">${tagBadges(tags)} 机会 ${res.opp}</div></div>
    </div>
  `;
};

// ---------------- TAB 4: 全局数值模型沙盘 ----------------
const MODEL_FIELDS = [
  { key: "buyCost", label: "买牌留手成本", step: 0.25 },
  { key: "psyVal", label: "1 点异能折算体力", step: 0.05 },
  { key: "trustVal", label: "1 点信任度折算体力", step: 0.05 },
  { key: "oppVal", label: "1 点机会折算体力", step: 0.10 },
  { key: "clueVal", label: "1 点线索折算体力", step: 0.10 },
  { key: "hazardVal", label: "1 点隐患折算体力", step: 0.10 },
  { key: "drawVal", label: "摸 1 张牌折算体力", step: 0.10 },
  { key: "sanGainVal", label: "恢复 1 点理智折算", step: 0.05 },
  { key: "sanSpendCost", label: "实扣 1 点理智成本", step: 0.05 },
  { key: "bondGainVal", label: "提升 1 点羁绊折算", step: 0.05 },
  { key: "bondLoseCost", label: "扣除 1 点羁绊成本", step: 0.05 },
  { key: "vpVal", label: "终局 1 点因果力折算", step: 0.25 },
  { key: "lightMapVal", label: "免费点亮地图节点折算", step: 0.50 },
  { key: "authVal", label: "提升 1 格权限折算", step: 0.50 },
  { key: "chaosVal", label: "推进 1 格混乱折算", step: 0.50 },
  { key: "nightsBase", label: "常规发育牌有效夜晚数", step: 0.25 }
];

function initModelInputs() {
  const box = document.getElementById("modelParamInputs");
  box.innerHTML = MODEL_FIELDS.map(f => `
    <div class="form-field">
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

  const psyCards = cards.filter(c => c.tags.includes("psy"));
  const trustCards = cards.filter(c => c.tags.includes("trust"));
  const pureSta = cards.filter(c => !c.tags.includes("psy") && !c.tags.includes("trust"));
  const dualOffset = cards.filter(c => c.tags.includes("psy") && c.tags.includes("trust"));

  const attrTotals = { physique: 0, compute: 0, charm: 0, freedom: 0, perception: 0, scheme: 0 };
  let sanPlusCnt = 0, sanPlusSum = 0, sanMinusCnt = 0, sanMinusSum = 0;
  let bondPlusCnt = 0, bondPlusSum = 0, bondMinusCnt = 0, bondMinusSum = 0;

  for (const c of cards) {
    const imm = c.immediateEffect || {};
    for (const [k, v] of Object.entries(imm.attributes || {})) {
      if (v > 0) attrTotals[k] += v;
    }
    if (imm.sanityGain) { sanPlusCnt++; sanPlusSum += imm.sanityGain; }
    if (imm.sanitySpend) { sanMinusCnt++; sanMinusSum += imm.sanitySpend; }
    if (imm.bondGain) { bondPlusCnt++; bondPlusSum += imm.bondGain; }
    if (imm.bondLose) { bondMinusCnt++; bondMinusSum += imm.bondLose; }
  }

  const evals = cards.map(c => ({ card: c, ev: evaluateCard(c) }));
  const topHigh = [...evals].sort((a, b) => b.ev.ratioNorm - a.ev.ratioNorm).slice(0, 12);
  const topLow = [...evals].sort((a, b) => a.ev.ratioNorm - b.ev.ratioNorm).slice(0, 12);
  const maxAttr = Math.max(1, ...Object.values(attrTotals));

  document.getElementById("modelMacroArea").innerHTML = `
    <div class="grid-3">
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">三色牌型比例（当前池 ${cards.length} 张）</div>
        <div class="bar-row"><span style="width:76px;">绿牌 ${gCnt}</span><div class="bar-track"><div class="bar-fill" style="width:${(gCnt/n*100).toFixed(1)}%;background:var(--green-col);"></div></div><span>${(gCnt/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:76px;">蓝牌 ${bCnt}</span><div class="bar-track"><div class="bar-fill" style="width:${(bCnt/n*100).toFixed(1)}%;background:var(--blue-col);"></div></div><span>${(bCnt/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:76px;">红牌 ${rCnt}</span><div class="bar-track"><div class="bar-fill" style="width:${(rCnt/n*100).toFixed(1)}%;background:var(--red-col);"></div></div><span>${(rCnt/n*100).toFixed(1)}%</span></div>
      </div>

      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">支付抵扣结构（双抵扣重叠 ${dualOffset.length} 张）</div>
        <div class="bar-row"><span style="width:92px;">纯体力 ${pureSta.length}</span><div class="bar-track"><div class="bar-fill" style="width:${(pureSta.length/n*100).toFixed(1)}%;"></div></div><span>${(pureSta.length/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:92px;">异能抵扣 ${psyCards.length}</span><div class="bar-track"><div class="bar-fill" style="width:${(psyCards.length/n*100).toFixed(1)}%;"></div></div><span>${(psyCards.length/n*100).toFixed(1)}%</span></div>
        <div class="bar-row"><span style="width:92px;">信任抵扣 ${trustCards.length}</span><div class="bar-track"><div class="bar-fill" style="width:${(trustCards.length/n*100).toFixed(1)}%;"></div></div><span>${(trustCards.length/n*100).toFixed(1)}%</span></div>
      </div>

      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">六项属性全池投放总点数</div>
        ${Object.entries(attrTotals).map(([k, v]) => `
          <div class="bar-row"><span style="width:68px;">${ATTR_LABELS[k]} +${v}</span><div class="bar-track"><div class="bar-fill" style="width:${(v/maxAttr*100).toFixed(1)}%;"></div></div></div>
        `).join("")}
      </div>
    </div>

    <div class="grid-2">
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">理智与羁绊一次性投放收支账本</div>
        <table class="data-table">
          <thead><tr><th>状态维度</th><th>正向恢复或提升卡牌</th><th>负向扣除卡牌</th><th>总点数对比</th></tr></thead>
          <tbody>
            <tr><td><b>理智（0 ～ 100）</b></td><td>${sanPlusCnt} 张</td><td>${sanMinusCnt} 张</td><td>+${sanPlusSum} 点 对 -${sanMinusSum} 点</td></tr>
            <tr><td><b>羁绊（0 ～ 100）</b></td><td>${bondPlusCnt} 张</td><td>${bondMinusCnt} 张</td><td>+${bondPlusSum} 点 对 -${bondMinusSum} 点</td></tr>
          </tbody>
        </table>
      </div>

      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">v2.4.1 ～ v2.4.4 体系结构重塑核验要点</div>
        <div style="font-size:12.5px;display:flex;flex-direction:column;gap:6px;">
          <div><b>1. 跨体系中枢减费树：</b>真相体系由同心圆环（3真相→地点或自由-2）、奥卡姆剃刀（4真相→筹谋或事件-3）、拟合曲线（4真相→异能-2）、摘下黑布（5真相→外界-4）、穿透脑机（7真相→全牌-2）构成阶梯式跨界引擎。</div>
          <div><b>2. 去同质化中盘滚雪球：</b>仅保留真相、正向羁绊与物品三套保留终局按标计分，事件、地点、外界、异能、信任五套终端卡已全部重铸为中盘返体力、抽牌、属性爆发与轨道推进引擎。</div>
          <div><b>3. 羁绊标志语义净化：</b>全部扣羁绊顺从事件牌均已剥离羁绊标志，不再虚增生死相托奖项或误吃苏醒呼唤红利，破镜重圆为低羁绊快攻提供中后期反转通路。</div>
        </div>
      </div>
    </div>

    <div class="grid-2">
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">当前参数下常规收益投入比最高前 12 张</div>
        <table class="data-table">
          <thead><tr><th>卡牌</th><th>费用</th><th>总投入</th><th>常规产出</th><th>大成产出</th><th>比值</th></tr></thead>
          <tbody>
            ${topHigh.map(({card, ev}) => `<tr class="clickable-row" onclick="openCardDrawer('${card.code}')"><td><b>${card.code} · ${escapeHtml(card.name)}</b> ${diffBadge(card)}</td><td>${card.cost}</td><td>${ev.totalCost.toFixed(1)}</td><td>${ev.totalNorm.toFixed(1)}</td><td>${ev.totalHigh.toFixed(1)}</td><td>${ratioBadge(ev)}</td></tr>`).join("")}
          </tbody>
        </table>
      </div>
      <div class="panel-box">
        <div class="sec-title" style="margin-top:0;">当前参数下常规收益投入比最低前 12 张</div>
        <table class="data-table">
          <thead><tr><th>卡牌</th><th>费用</th><th>总投入</th><th>常规产出</th><th>门槛档位</th><th>比值</th></tr></thead>
          <tbody>
            ${topLow.map(({card, ev}) => `<tr class="clickable-row" onclick="openCardDrawer('${card.code}')"><td><b>${card.code} · ${escapeHtml(card.name)}</b> ${diffBadge(card)}</td><td>${card.cost}</td><td>${ev.totalCost.toFixed(1)}</td><td>${ev.totalNorm.toFixed(1)}</td><td style="font-size:12px;">${ev.gate.name}</td><td>${ratioBadge(ev)}</td></tr>`).join("")}
          </tbody>
        </table>
      </div>
    </div>
  `;
}

// ---------------- TAB 5: 新卡与新流派设计试算器 ----------------
function initDesignerForm() {
  document.getElementById("df_route").innerHTML = DB.routes.map(r => `<option value="${r.id}">${r.name}</option>`).join("");
  const tagOpts = Object.entries(TAG_LABELS).map(([k, v]) => `<option value="${k}">${v}</option>`).join("");
  document.getElementById("df_req_tag_key").innerHTML = '<option value="">无</option>' + tagOpts;
  document.getElementById("df_pas_disc_tag").innerHTML = '<option value="">无</option>' + tagOpts;
  document.getElementById("df_vp_tag").innerHTML = tagOpts;

  document.getElementById("df_tags_box").innerHTML = Object.entries(TAG_LABELS).map(([k, v]) => `
    <label class="badge badge-neutral" style="cursor:pointer;padding:5px 10px;gap:5px;">
      <input type="checkbox" class="df-tag-chk" value="${k}" ${k === "truth" ? "checked" : ""} onchange="updateDesignerLive()">
      <span>${v}</span>
    </label>
  `).join("");

  document.getElementById("df_code").value = "C" + (DB.cards.length + 1);
  refreshCloneSelectOptions();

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
  ["physique","compute","charm","freedom","perception","scheme"].forEach(k => {
    const v = num("df_att_" + k);
    if (v !== 0) atts[k] = v;
  });
  if (Object.keys(atts).length) imm.attributes = atts;

  const rg = {};
  ["stamina","psy","trust","opp","clue","hazard"].forEach(k => {
    const v = num("df_res_" + k);
    if (v > 0) rg[k] = v;
  });
  if (Object.keys(rg).length) imm.resourcesGain = rg;

  if (num("df_san_gain") > 0) imm.sanityGain = num("df_san_gain");
  if (num("df_san_spend") > 0) {
    imm.sanitySpend = num("df_san_spend");
    if (!req.minSanity || req.minSanity < imm.sanitySpend) req.minSanity = imm.sanitySpend;
  }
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

  const pas = {};
  const ba = {};
  let hasTokRedeem = false;
  if (type === "blue") {
    const dt = str("df_pas_disc_tag"), dv = num("df_pas_disc_val");
    if (dt && dv > 0) pas.tagDiscounts = { [dt]: dv };
    if (num("df_pas_global_disc") > 0) pas.globalCardDiscount = num("df_pas_global_disc");
    const pr = str("df_pas_rate");
    if (pr === "psy") pas.psyRateBonus = 1;
    if (pr === "trust") pas.trustRateBonus = 1;
    const sp = str("df_pas_special");
    const mainT = tags[0] || "truth";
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
  const dynT = str("df_vp_dyn_type");
  const div = Math.max(1, num("df_vp_div"));
  if (dynT === "perTag") { vp.perTag = { tag: str("df_vp_tag") || "truth", per: div }; vp.multiplier = 1; }
  if (dynT === "perBond") { vp.perBond = div; vp.multiplier = 1; }
  if (dynT === "perSanity") { vp.perSanity = div; vp.multiplier = 1; }
  if (dynT === "perSettledEvent") { vp.perSettledEvent = div; vp.multiplier = 1; }
  if (dynT === "perAllAutonomySeats") { vp.perAllAutonomySeats = div; vp.multiplier = 1; }
  if (dynT === "perSelfToken") { vp.perSelfToken = div; vp.multiplier = 1; }

  const isBase = packVal === "base";
  const nextCode = str("df_code") || ("C" + (DB.cards.length + 1));
  return {
    id: nextCode,
    code: nextCode,
    name: str("df_name") || "未命名卡牌",
    pack: isBase ? "base" : "memory",
    storyEpisode: isBase ? "" : packVal,
    type,
    cost: num("df_cost"),
    tags,
    primaryRoute: str("df_route"),
    hasItemTokens: Boolean(hasTokRedeem || imm.addSelfTokens || ba.addSelfTokens || vp.perSelfToken),
    requirements: req,
    immediateEffect: imm,
    passive: pas,
    blueAction: ba,
    tokenRedeem: hasTokRedeem ? { minTokens: 2, staminaPerToken: 3 } : {},
    vp,
    memoryQuote: str("df_quote")
  };
}

function runDraftComplianceChecks(card) {
  const checks = [];
  const tags = card.tags || [];
  const poolCards = getPoolCards();

  if (tags.includes("psy") && tags.includes("trust")) {
    checks.push({ level: "err", text: "违规：同一张牌同时携带了【异能】与【信任】两项抵扣标志，会导致混合支付冲突。" });
  } else {
    checks.push({ level: "ok", text: "抵扣互斥通过：未同时携带【异能】与【信任】双抵扣标志。" });
  }

  if (tags.includes("trust")) {
    if (card.cost % 3 !== 0) {
      checks.push({ level: "warn", text: `信任度整倍提示：本牌携带【信任】标志（默认 1 点抵 3 体力），当前印刷费 ${card.cost} 不是 3 的整倍数，建议取 3、6、9、12、15、18、21、24。` });
    } else {
      checks.push({ level: "ok", text: `信任度整倍通过：印刷费 ${card.cost} 为 3 的整倍数。` });
    }
  }

  if (card.type === "red") {
    if (!tags.includes("event")) checks.push({ level: "err", text: "违规：红牌必须携带【事件】标志。" });
    if (tags.includes("truth")) checks.push({ level: "err", text: "违规：红牌结算后不留在场上，严禁携带【真相】常驻标志。" });
    if (tags.includes("event") && !tags.includes("truth")) checks.push({ level: "ok", text: "红牌标志合法：已带【事件】且未误挂【真相】。" });
  } else if (tags.includes("event")) {
    checks.push({ level: "err", text: "违规：绿牌与蓝牌留在场上，不能携带红牌专属的【事件】标志。" });
  }

  if ((card.immediateEffect || {}).bondLose && tags.includes("bond")) {
    checks.push({ level: "warn", text: "羁绊语义预警：扣羁绊的出卖或顺从卡牌建议不挂【羁绊】标志，防止虚增生死相托奖项与误吃正向羁绊减费。" });
  }

  const req = card.requirements || {};
  const reqTag = req.minTruth ? "truth" : (req.minTag ? req.minTag.tag : "");
  const reqCnt = req.minTruth || (req.minTag ? req.minTag.count : 0) || 0;
  if (reqTag && reqCnt >= 4) {
    const resSupply = poolCards.filter(c => c.type !== "red" && c.tags.includes(reqTag)).length;
    const minNeed = reqCnt >= 7 ? 28 : (reqCnt >= 6 ? 22 : (reqCnt >= 5 ? 18 : 14));
    if (resSupply < minNeed) {
      checks.push({ level: "warn", text: `标志供给偏紧：本牌要求 ${reqCnt} 枚常驻【${TAG_LABELS[reqTag]}】标志，但当前牌盒仅有 ${resSupply} 张绿蓝常驻牌（建议不少于 ${minNeed} 张）。` });
    } else {
      checks.push({ level: "ok", text: `标志可达率健康：当前牌盒共有 ${resSupply} 张常驻【${TAG_LABELS[reqTag]}】牌，足以支撑 ${reqCnt} 枚门槛。` });
    }
  }

  const rgSta = ((card.immediateEffect || {}).resourcesGain || {}).stamina || 0;
  const hasDraw = Boolean((card.immediateEffect || {}).drawCards || (card.immediateEffect || {}).lookTopPickOne);
  if (card.type !== "red" && rgSta >= card.cost && card.cost <= 6 && hasDraw) {
    checks.push({ level: "err", text: "循环膨胀风险：低费常驻牌返还体力不低于原价且附带抽牌，配合减费会形成零成本净赚体力与手牌。" });
  }

  const textToScan = `${card.name} ${card.memoryQuote}`;
  const badWords = ["体魄", "信赖", "谋略", "门禁权限", "VP", "副通货"];
  const hitBad = badWords.filter(w => textToScan.includes(w));
  if (textToScan.includes("\uff1b") || textToScan.includes("\u003b")) {
    checks.push({ level: "err", text: "文案规范拦截：名称或台词中出现了分号，请改为逗号或句号拆分为自然短句。" });
  } else if (hitBad.length > 0) {
    checks.push({ level: "err", text: `术语规范拦截：出现了非标准用词（${hitBad.join("、")}），请对照正式术语表修正。` });
  } else {
    checks.push({ level: "ok", text: "文案与术语规范通过：零分号，无禁用旧词。" });
  }

  return checks;
}

window.updateDesignerLive = function() {
  if (!DB) return;
  const card = buildDraftCardFromForm();
  const ev = evaluateCard(card);
  const checks = runDraftComplianceChecks(card);

  const drawbackOnly = ev.totalCost - MODEL.buyCost - card.cost;
  const recTotalCost = ev.totalNorm / ev.gate.targetRatio;
  let recPrintCost = Math.max(0, Math.round(recTotalCost - MODEL.buyCost - drawbackOnly));
  if (card.tags.includes("trust") && recPrintCost > 0) {
    recPrintCost = Math.max(3, Math.round(recPrintCost / 3) * 3);
  }

  document.getElementById("liveDraftEvalBox").innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;">
      <div style="font-size:16px;font-weight:700;">实时数值评估与建议定价</div>
      ${ratioBadge(ev)}
    </div>
    <div style="font-size:12.5px;color:var(--fg-muted);margin-top:2px;">自动识别档位：<b>${ev.gate.name}</b>（均衡比值带 ${ev.gate.band[0].toFixed(2)} ～ ${ev.gate.band[1].toFixed(2)} 倍）</div>

    <div class="grid-4" style="margin-top:12px;">
      <div class="stat-card"><div class="stat-label">总投入折算</div><div class="stat-val">${ev.totalCost.toFixed(1)}</div></div>
      <div class="stat-card"><div class="stat-label">常规总产出</div><div class="stat-val">${ev.totalNorm.toFixed(1)}</div></div>
      <div class="stat-card"><div class="stat-label">大成上限产出</div><div class="stat-val">${ev.totalHigh.toFixed(1)}</div></div>
      <div class="stat-card" style="border-color:var(--primary);"><div class="stat-label">模型建议印刷费</div><div class="stat-val" style="color:var(--primary);">${recPrintCost} 体力</div></div>
    </div>

    <div class="sec-title">分项产出构成</div>
    <table class="data-table">
      <tbody>
        ${ev.costItems.map(it => `<tr><td><span class="badge badge-red">投入</span></td><td>${escapeHtml(it.label)}</td><td>-${it.val.toFixed(2)}</td></tr>`).join("")}
        ${ev.outItems.map(it => `<tr><td><span class="badge badge-green">${escapeHtml(it.cat)}</span></td><td>${escapeHtml(it.label)}</td><td>+${it.val.toFixed(2)}</td></tr>`).join("")}
      </tbody>
    </table>

    <div class="sec-title">规则与平衡性自动检查</div>
    <div>
      ${checks.map(c => `<div class="check-item"><span class="dot dot-${c.level}"></span><div>${escapeHtml(c.text)}</div></div>`).join("")}
    </div>
  `;

  renderBasket();
};

window.loadCardIntoDesigner = function(code) {
  const c = DB.cards.find(x => x.code === code);
  if (!c) return;
  closeCardDrawer();
  switchMainTab("tab-designer");

  const setVal = (id, v) => { const el = document.getElementById(id); if (el) el.value = v; };
  setVal("df_code", c.code + "_改");
  setVal("df_name", c.name);
  setVal("df_type", c.type);
  setVal("df_cost", c.cost);
  setVal("df_pack", c.pack === "base" ? "base" : (c.storyEpisode || "Episode-01"));
  setVal("df_route", c.primaryRoute || "truth");

  document.querySelectorAll(".df-tag-chk").forEach(chk => {
    chk.checked = (c.tags || []).includes(chk.value);
  });

  const req = c.requirements || {};
  setVal("df_req_truth", req.minTruth || 0);
  setVal("df_req_tag_key", req.minTag ? req.minTag.tag : "");
  setVal("df_req_tag_cnt", req.minTag ? req.minTag.count : 0);
  setVal("df_req_min_san", req.minSanity || 0);
  setVal("df_req_max_san", req.maxSanity || 0);
  setVal("df_req_min_bond", req.minBond || 0);
  setVal("df_req_max_bond", req.maxBond || 0);
  setVal("df_req_auth", req.minAuthority || 0);
  setVal("df_req_min_chaos", req.minChaos || 0);
  setVal("df_req_max_chaos", req.maxChaos || 0);
  setVal("df_req_rel", req.minPersonRelations || 0);

  const imm = c.immediateEffect || {};
  const atts = imm.attributes || {};
  ["physique","compute","charm","freedom","perception","scheme"].forEach(k => setVal("df_att_" + k, atts[k] || 0));
  const rg = imm.resourcesGain || {};
  ["stamina","psy","trust","opp","clue","hazard"].forEach(k => setVal("df_res_" + k, rg[k] || 0));
  setVal("df_san_gain", imm.sanityGain || 0);
  setVal("df_san_spend", imm.sanitySpend || 0);
  setVal("df_bond_gain", imm.bondGain || 0);
  setVal("df_bond_lose", imm.bondLose || 0);
  setVal("df_draw", imm.drawCards || 0);
  setVal("df_look", imm.lookTopPickOne || 0);
  setVal("df_exp", imm.expValue || 0);
  setVal("df_light", imm.lightMapNodes || 0);
  setVal("df_auth", imm.advanceAuthority || 0);
  setVal("df_chaos", imm.advanceChaos || 0);
  setVal("df_autolim", imm.extraAutonomyLimit || 0);
  setVal("df_freeseat", imm.freeRelationCategory ? 1 : 0);
  setVal("df_settleseat", imm.settleOwnAutonomyBonus ? 1 : 0);
  setVal("df_selftok", imm.addSelfTokens || 0);
  setVal("df_anytok", imm.addAnyItemTokens || 0);

  const pas = c.passive || {};
  const tdKeys = Object.keys(pas.tagDiscounts || {});
  setVal("df_pas_disc_tag", tdKeys[0] || "");
  setVal("df_pas_disc_val", tdKeys[0] ? pas.tagDiscounts[tdKeys[0]] : 0);
  setVal("df_pas_global_disc", pas.globalCardDiscount || 0);
  setVal("df_pas_rate", pas.psyRateBonus ? "psy" : (pas.trustRateBonus ? "trust" : ""));
  setVal("df_pas_special", "");
  setVal("df_has_tok_redeem", (c.tokenRedeem && c.tokenRedeem.minTokens) ? "1" : "0");

  const ba = c.blueAction || {};
  ["sta","psy","clue","san","bond","draw","look","tok"].forEach(k => setVal("df_act_" + k, 0));
  if (Object.keys(ba).length === 0) {
    setVal("df_act_cost_type", "");
  } else {
    const rs = ba.resourcesSpend || {};
    if (rs.opp === 1) setVal("df_act_cost_type", "opp1");
    else if (rs.psy === 1) setVal("df_act_cost_type", "psy1");
    else if (rs.psy === 2) setVal("df_act_cost_type", "psy2");
    else if (rs.clue === 1) setVal("df_act_cost_type", "clue1");
    else if (ba.sanitySpend) setVal("df_act_cost_type", "san6");
    else if (ba.bondLose) setVal("df_act_cost_type", "bond10");
    else if (ba.spendSelfTokens === 1) setVal("df_act_cost_type", "tok1");
    else if (ba.spendSelfTokens === 2) setVal("df_act_cost_type", "tok2");
    else setVal("df_act_cost_type", "free");

    const srcEf = (ba.chooseOne && ba.chooseOne[0]) ? (ba.chooseOne[0].effect || {}) : ba;
    const brg = srcEf.resourcesGain || {};
    setVal("df_act_sta", brg.stamina || 0);
    setVal("df_act_psy", brg.psy || 0);
    setVal("df_act_clue", brg.clue || 0);
    setVal("df_act_san", srcEf.sanityGain || 0);
    setVal("df_act_bond", srcEf.bondGain || 0);
    setVal("df_act_draw", srcEf.drawCards || 0);
    setVal("df_act_look", srcEf.lookTopPickOne || 0);
    setVal("df_act_tok", srcEf.addSelfTokens || 0);
  }

  const vp = c.vp || {};
  setVal("df_vp_fixed", vp.fixed || 0);
  if (vp.perTag) {
    const ptTag = typeof vp.perTag === "object" ? vp.perTag.tag : vp.perTag;
    const ptDiv = typeof vp.perTag === "object" ? (vp.perTag.per || 2) : (vp.multiplier || 2);
    setVal("df_vp_dyn_type", "perTag"); setVal("df_vp_tag", ptTag); setVal("df_vp_div", ptDiv);
  }
  else if (vp.perBond) { setVal("df_vp_dyn_type", "perBond"); setVal("df_vp_div", vp.perBond); }
  else if (vp.perSanity) { setVal("df_vp_dyn_type", "perSanity"); setVal("df_vp_div", vp.perSanity); }
  else if (vp.perSettledEvent) { setVal("df_vp_dyn_type", "perSettledEvent"); setVal("df_vp_div", vp.perSettledEvent); }
  else if (vp.perAllAutonomySeats) { setVal("df_vp_dyn_type", "perAllAutonomySeats"); setVal("df_vp_div", vp.perAllAutonomySeats); }
  else if (vp.perSelfToken) { setVal("df_vp_dyn_type", "perSelfToken"); setVal("df_vp_div", vp.perSelfToken); }
  else { setVal("df_vp_dyn_type", ""); }

  setVal("df_quote", c.memoryQuote || "");
  updateDesignerLive();
};

function saveBasket() {
  try { localStorage.setItem("whiteroom_draft_basket_v24", JSON.stringify(DRAFT_BASKET)); } catch (e) {}
}

function renderBasket() {
  const box = document.getElementById("basketBox");
  const n = DRAFT_BASKET.length;
  if (n === 0) {
    box.innerHTML = `
      <div class="sec-title" style="margin-top:0;">新流派或新扩展包暂存篮（当前 0 张）</div>
      <div style="font-size:12.5px;color:var(--fg-muted);">将左侧设计好的新卡加入暂存篮后，此处会自动检验该批新卡的三色配比、支付结构、费用梯度以及闭环完备度，并支持一键导出标准 JSON。</div>
    `;
    return;
  }

  const g = DRAFT_BASKET.filter(c => c.type === "green").length;
  const b = DRAFT_BASKET.filter(c => c.type === "blue").length;
  const r = DRAFT_BASKET.filter(c => c.type === "red").length;
  const low = DRAFT_BASKET.filter(c => c.cost <= 6).length;
  const mid = DRAFT_BASKET.filter(c => c.cost >= 7 && c.cost <= 14).length;
  const high = DRAFT_BASKET.filter(c => c.cost >= 15).length;

  box.innerHTML = `
    <div style="display:flex;justify-content:space-between;align-items:center;">
      <div style="font-size:15px;font-weight:700;">新流派或新扩展包暂存篮（已加入 ${n} 张）</div>
      <div style="display:flex;gap:6px;">
        <button class="btn" onclick="copyBasketJson()">复制整包 JSON</button>
        <button class="btn btn-danger" onclick="clearBasket()">清空</button>
      </div>
    </div>

    <div class="grid-2" style="margin-top:10px;">
      <div class="stat-card"><div class="stat-label">三色配比（参考 5 : 3 : 2）</div><div class="stat-val" style="font-size:15px;">绿 ${g} · 蓝 ${b} · 红 ${r}</div></div>
      <div class="stat-card"><div class="stat-label">费用段（≤6 / 7~14 / ≥15）</div><div class="stat-val" style="font-size:15px;">低 ${low} · 中 ${mid} · 高 ${high}</div></div>
    </div>

    <table class="data-table" style="margin-top:10px;">
      <thead><tr><th>编号与牌名</th><th>牌型</th><th>费用</th><th>标志</th><th>比值</th><th>操作</th></tr></thead>
      <tbody>
        ${DRAFT_BASKET.map((c, idx) => {
          const ev = evaluateCard(c);
          return `<tr>
            <td><b>${escapeHtml(c.code + " · " + c.name)}</b></td>
            <td>${typeBadge(c.type)}</td>
            <td>${c.cost}</td>
            <td><div class="tag-row">${tagBadges(c.tags)}</div></td>
            <td>${ratioBadge(ev)}</td>
            <td><button class="btn" style="padding:2px 8px;font-size:12px;" onclick="removeBasketItem(${idx})">移除</button></td>
          </tr>`;
        }).join("")}
      </tbody>
    </table>
  `;
}

window.removeBasketItem = function(idx) {
  DRAFT_BASKET.splice(idx, 1);
  saveBasket();
  renderBasket();
};
window.clearBasket = function() {
  DRAFT_BASKET = [];
  saveBasket();
  renderBasket();
};
window.copyBasketJson = function() {
  navigator.clipboard.writeText(JSON.stringify(DRAFT_BASKET, null, 2));
  alert("已复制暂存篮全部新卡 JSON 数据到剪贴板");
};

document.getElementById("addBasketBtn").addEventListener("click", () => {
  const card = buildDraftCardFromForm();
  const existIdx = DRAFT_BASKET.findIndex(x => x.code === card.code);
  if (existIdx >= 0) DRAFT_BASKET[existIdx] = card;
  else DRAFT_BASKET.push(card);
  saveBasket();
  renderBasket();
});

document.getElementById("copySingleJsonBtn").addEventListener("click", () => {
  const card = buildDraftCardFromForm();
  navigator.clipboard.writeText(JSON.stringify(card, null, 2));
  alert("已复制当前单卡标准 game_data.json 代码到剪贴板");
});

document.getElementById("clearDraftFormBtn").addEventListener("click", () => {
  document.getElementById("cloneCardSelect").value = "";
  document.querySelectorAll("#tab-designer input[type='number']").forEach(el => {
    if (el.id === "df_cost") el.value = 12;
    else if (el.id === "df_vp_div") el.value = 2;
    else el.value = 0;
  });
  document.getElementById("df_code").value = "C" + ((DB ? DB.cards.length : 223) + 1 + DRAFT_BASKET.length);
  document.getElementById("df_name").value = "新设计卡牌";
  document.getElementById("df_vp_dyn_type").value = "";
  document.getElementById("df_act_cost_type").value = "";
  document.getElementById("df_pas_special").value = "";
  document.getElementById("df_pas_disc_tag").value = "";
  document.getElementById("df_pas_rate").value = "";
  updateDesignerLive();
});

// ---------------- 全局事件与实时轮询连接 ----------------
function switchMainTab(tabId) {
  document.querySelectorAll("#mainTabs .nav-tab").forEach(btn => {
    btn.classList.toggle("active", btn.dataset.tab === tabId);
  });
  document.querySelectorAll(".tab-pane").forEach(pane => {
    pane.classList.toggle("hidden", pane.id !== tabId);
  });
}

function setGlobalSearchQuery(val, showDropdown) {
  GLOBAL_SEARCH_QUERY = (val || "").trim();
  const gInp = document.getElementById("globalSearchInput");
  const tInp = document.getElementById("tblSearch");
  if (gInp.value !== val) gInp.value = val;
  if (tInp.value !== val) tInp.value = val;
  if (GLOBAL_SEARCH_QUERY && ROUTE_VIEW_MODE === "route") {
    SELECTED_ROUTE_ID = "__ALL_MATCHES__";
  } else if (!GLOBAL_SEARCH_QUERY && !ONLY_CHANGED_CARDS && SELECTED_ROUTE_ID === "__ALL_MATCHES__") {
    SELECTED_ROUTE_ID = "truth";
  }
  updateGlobalSearchSummary();
  renderRoutesTab();
  renderTableTab();
  if (showDropdown) renderSearchDropdown();
  else document.getElementById("globalSearchDropdown").classList.remove("open");
}

window.resetGlobalSearchAndFilter = function() {
  ONLY_CHANGED_CARDS = false;
  setGlobalSearchQuery("", false);
};

document.getElementById("globalSearchInput").addEventListener("input", (e) => {
  setGlobalSearchQuery(e.target.value, true);
});
document.getElementById("globalSearchInput").addEventListener("focus", () => {
  if (GLOBAL_SEARCH_QUERY) renderSearchDropdown();
});
document.getElementById("globalSearchClearBtn").addEventListener("click", () => {
  setGlobalSearchQuery("", false);
  document.getElementById("globalSearchInput").focus();
});
document.getElementById("tblSearch").addEventListener("input", (e) => {
  setGlobalSearchQuery(e.target.value, false);
});
document.getElementById("onlyChangedToggleBtn").addEventListener("click", () => {
  ONLY_CHANGED_CARDS = !ONLY_CHANGED_CARDS;
  if (ONLY_CHANGED_CARDS && ROUTE_VIEW_MODE === "route") {
    SELECTED_ROUTE_ID = "__ALL_MATCHES__";
  } else if (!ONLY_CHANGED_CARDS && !GLOBAL_SEARCH_QUERY && SELECTED_ROUTE_ID === "__ALL_MATCHES__") {
    SELECTED_ROUTE_ID = "truth";
  }
  updateGlobalSearchSummary();
  renderRoutesTab();
  renderTableTab();
});

document.addEventListener("click", (e) => {
  const wrap = document.getElementById("globalSearchWrap");
  if (wrap && !wrap.contains(e.target)) {
    document.getElementById("globalSearchDropdown").classList.remove("open");
  }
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

document.querySelectorAll("#mainTabs .nav-tab").forEach(btn => {
  btn.addEventListener("click", () => switchMainTab(btn.dataset.tab));
});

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

document.getElementById("includeCrossCards").addEventListener("change", (e) => {
  INCLUDE_CROSS = e.target.checked;
  renderRoutesTab();
});

["tblRouteFilter","tblTypeFilter","tblOriginFilter","tblCondFilter","tblSort"].forEach(id => {
  document.getElementById(id).addEventListener("change", renderTableTab);
});

document.getElementById("zeroBondToggle").addEventListener("change", (e) => {
  MODEL.zeroBondMode = e.target.checked;
  refreshAllViews();
});

document.getElementById("resetModelBtn").addEventListener("click", () => {
  MODEL = Object.assign({}, DEFAULT_MODEL);
  document.getElementById("zeroBondToggle").checked = false;
  initModelInputs();
  refreshAllViews();
});

function refreshAllViews() {
  if (!DB) return;
  updateGlobalSearchSummary();
  renderRoutesTab();
  renderTableTab();
  renderModelTab();
  updateDesignerLive();
}

// 实时数据通道 1：优先尝试 fetch ../godot/data/game_data.json
async function tryFetchLiveJson() {
  if (window.location.protocol === "file:") return false;
  try {
    const resp = await fetch("../godot/data/game_data.json?t=" + Date.now(), { cache: "no-store" });
    if (!resp.ok) return false;
    const data = await resp.json();
    if (data && Array.isArray(data.cards)) {
      ingestLiveGameData(data, "http", "");
      return true;
    }
  } catch (e) {}
  return false;
}

// 实时数据通道 2：file:// 协议下动态重注入 ../godot/data/game_data_live.js 实现无跨域实时轮询
function pollLiveJsScript() {
  return new Promise((resolve) => {
    const oldEl = document.getElementById("dynamicLiveFeedPoll");
    if (oldEl) oldEl.remove();
    const s = document.createElement("script");
    s.id = "dynamicLiveFeedPoll";
    s.src = "../godot/data/game_data_live.js?t=" + Date.now();
    s.onload = () => {
      if (window.__WHITEROOM_LIVE_GAME_DATA__) {
        ingestLiveGameData(window.__WHITEROOM_LIVE_GAME_DATA__, "live_js", window.__WHITEROOM_LIVE_SYNCED_AT__ || "");
        resolve(true);
      } else {
        resolve(false);
      }
    };
    s.onerror = () => resolve(false);
    document.body.appendChild(s);
  });
}

// 实时数据通道 3：File System Access API 毫秒级直连磁盘 game_data.json
async function pollDiskFileHandle() {
  if (!DISK_FILE_HANDLE) return false;
  try {
    const file = await DISK_FILE_HANDLE.getFile();
    if (file.lastModified !== DISK_LAST_MODIFIED) {
      DISK_LAST_MODIFIED = file.lastModified;
      const txt = await file.text();
      const parsed = JSON.parse(txt);
      if (parsed && Array.isArray(parsed.cards)) {
        ingestLiveGameData(parsed, "disk", "");
      }
    }
    return true;
  } catch (e) {
    return false;
  }
}

document.getElementById("watchDiskBtn").addEventListener("click", async () => {
  if (!window.showOpenFilePicker) {
    alert("当前浏览器环境不支持磁盘句柄直连，可直接双击《启动实时策划工作台.bat》开启零缓存自动热更新服务。");
    return;
  }
  try {
    const [handle] = await window.showOpenFilePicker({
      types: [{ description: "白屋实机 game_data.json", accept: { "application/json": [".json"] } }],
      multiple: false
    });
    if (handle) {
      DISK_FILE_HANDLE = handle;
      DISK_LAST_MODIFIED = 0;
      await pollDiskFileHandle();
    }
  } catch (e) {}
});

document.getElementById("reloadNowBtn").addEventListener("click", async () => {
  if (DISK_FILE_HANDLE) {
    DISK_LAST_MODIFIED = 0;
    await pollDiskFileHandle();
    return;
  }
  const okHttp = await tryFetchLiveJson();
  if (!okHttp) await pollLiveJsScript();
});

async function bootstrapWorkbench() {
  const okHttp = await tryFetchLiveJson();
  if (!okHttp) {
    if (window.__WHITEROOM_LIVE_GAME_DATA__) {
      ingestLiveGameData(window.__WHITEROOM_LIVE_GAME_DATA__, "live_js", window.__WHITEROOM_LIVE_SYNCED_AT__ || "");
    } else {
      ingestLiveGameData(EMBEDDED_FALLBACK_DATA, "fallback", "");
    }
  }

  setInterval(async () => {
    if (DISK_FILE_HANDLE) {
      await pollDiskFileHandle();
      return;
    }
    if (window.location.protocol !== "file:") {
      await tryFetchLiveJson();
    } else {
      await pollLiveJsScript();
    }
  }, 2500);
}

bootstrapWorkbench();
</script>
</body>
</html>
"""


def build_all():
    gd, digest, synced_at = sync_live_js()
    meta_cache = load_or_build_meta_cache()
    baseline_v240 = load_v240_baseline()

    html = (
        HTML_TEMPLATE
        .replace("__ROUTE_DEFS_JSON__", json.dumps(ROUTE_DEFINITIONS, ensure_ascii=False))
        .replace("__CARD_META_JSON__", json.dumps(meta_cache.get("cardMeta", {}), ensure_ascii=False))
        .replace("__BASELINE_V240_JSON__", json.dumps(baseline_v240, ensure_ascii=False))
        .replace("__FALLBACK_GAME_DATA_JSON__", json.dumps(gd, ensure_ascii=False))
    )

    with open(WORKBENCH_MAIN_HTML, "w", encoding="utf-8") as f:
        f.write(html)
    with open(WORKBENCH_COMPAT_HTML, "w", encoding="utf-8") as f:
        f.write(html)
    if os.path.exists(os.path.dirname(ARTIFACT_HTML)):
        with open(ARTIFACT_HTML, "w", encoding="utf-8") as f:
            f.write(html)

    bat_content = (
        "@echo off\r\n"
        "chcp 65001 >nul\r\n"
        "cd /d \"%~dp0\"\r\n"
        "echo 正在启动《白屋》实时策划工作台（直连 godot/data/game_data.json 零缓存热更新）...\r\n"
        "python sync_workbench_live.py --serve\r\n"
    )
    with open(LAUNCHER_BAT_PATH, "w", encoding="utf-8") as f:
        f.write(bat_content)

    print(f"[OK] 已实时同步 game_data.json (v{gd.get('version')} | {len(gd.get('cards', []))} 张卡 | hash={digest})")
    print(f"[OK] 实时桥接脚本: {LIVE_JS_PATH}")
    print(f"[OK] 纯亮色实时工作台: {WORKBENCH_MAIN_HTML}")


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
            time.sleep(1.2)
            try:
                cur = os.path.getmtime(GAME_DATA_PATH)
                if cur != last_mtime:
                    last_mtime = cur
                    sync_live_js()
                    print(f"[{time.strftime('%H:%M:%S')}] 检测到 game_data.json 更新，已自动同步实时数据源")
            except Exception:
                pass

    t = threading.Thread(target=watcher, daemon=True)
    t.start()

    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer(("127.0.0.1", port), NoCacheRepoHandler) as httpd:
        url = f"http://127.0.0.1:{port}/数值与单卡设计/04_白屋实时流派机制与数值策划工作台.html"
        print(f"实时策划工作台已启动: {url}", flush=True)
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
