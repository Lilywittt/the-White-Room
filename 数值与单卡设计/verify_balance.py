# -*- coding: utf-8 -*-
"""
《白屋》硬核模式全量卡池净值审计与多牌盒蒙特卡洛验证器 (verify_balance.py)
核心功能：
1. 动态读取 cards_v1.json 全量角色、天赋与单卡（支持 90 张旧池与 108 张新池全字段自动解析）
2. 校验全局基础常数、标准行动保底税、双角色合并公式(-42)、【杨代】防自循环不等式与 04 配比规范合规度
3. 对全量角色（8张）、天赋（14张）与全部单卡（108张）执行自动化静态净值与 ±15% 护栏审计
4. 针对「纯基础包(60张)」「基础+前3幕(84张)」「全开卡池(108张)」三种牌盒配置，分别运行：
   - 单人模式（PvE 10天限期）通关率与终局【因果力】分位数模拟
   - 双人对战（1v1 PvP）完赛天数分布、先后手胜率、四部分得分占比与 8 角色胜率极差模拟
"""

import collections
import json
import math
import os
import random
import statistics
from typing import Any, Dict, List, Optional, Set, Tuple

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
CARDS_JSON_PATH = os.path.join(BASE_DIR, "cards_v1.json")

# ==============================================================================
# 一、全局价值换算标尺（严格对齐 01_白屋数值基准与公共版图定标草案）
# ==============================================================================
VAL = {
    "stamina": 1.00,
    "psy": 1.65,
    "trust": 2.50,
    "opp": 2.20,
    "clue": 2.50,
    "hazard": 1.85,
    "card_draw": 3.80,
    "card_peek": 1.00,
    "loot_1": 1.50,
    "sanity": 0.40,
    "bond_gain": 0.20,
    "bond_lose": 0.26,
    "vp": 5.00,
    "physique": 4.50,
    "physique_neg": 4.20,
    "compute": 7.20,
    "charm": 10.50,
    "freedom": 8.00,
    "perception": 10.00,
    "scheme": 7.00,
    "exp_value": 9.50,
    "adv_chaos": 9.80,
    "adv_auth": 11.50,
    "adv_route": 13.50,
    "tag_truth": 1.80,
    "tag_normal": 0.40,
}

# ==============================================================================
# 二、实机正式定标常数、同心三环 14 节点拓扑与外围 7 面板（对齐 demo/balanceConfig.ts）
# ==============================================================================
GLOBAL_CONST = {
    "initial_exp_value": 20,
    "solo_challenge_exp_value": 18,
    "max_sanity": 100,
    "initial_bond": 25,
    "max_bond": 100,
    "min_physique": -5,
    "card_buy_cost": 3,
    "discard_stamina_gain": 1,
    "morning_draw": 4,
    "setup_hand_candidates": 10,
    "setup_talents_deal": 4,
    "setup_talents_pick": 2,
    "dual_role_stamina_deduct": 42,
    "idle_opp_to_sanity_rate": 1,
    "route_max": 12,
    "chaos_max": 9,
    "authority_max": 7,
    "mid_ring_auth_req": 3,
    "core_ring_auth_req": 5,
    "mid_ring_sanity_cost": 12,
    "core_ring_sanity_cost": 24,
    "route_clue_cost": 4,
    "chaos_hazard_cost": 4,
    "daily_autonomy_limit": 1,
    "visit_opp_cost": 1,
    "familiar_talk_trust_cost": 3,
    "std_act_cute_cost": 12,
    "std_meditate_cost": 10,
    "std_meditate_sanity": 15,
    "std_sabotage_cost": 14,
    "std_cooperate_cost": 16,
    "std_scout_cost": 18,
    "milestone_cost": 8,
    "milestone_vp": 4,
    "milestone_max": 3,
    "award_costs": [6, 12, 18],
    "award_vp_1st": 4,
    "award_vp_tie": 2,
    "award_max": 3,
    "solo_max_days": 10,
}

MAP_NODES = {
    "anchor_left": {"ring": 1, "start": 0, "neighbors": ["o_nw", "o_sw"], "vp": 0, "reward": {}},
    "anchor_right": {"ring": 1, "start": 1, "neighbors": ["o_ne", "o_se"], "vp": 0, "reward": {}},
    "o_nw": {"ring": 1, "neighbors": ["anchor_left", "o_n", "m_nw"], "vp": 0, "reward": {"stamina": 4}},
    "o_n": {"ring": 1, "neighbors": ["o_nw", "o_ne", "m_n"], "vp": 0, "reward": {"draw": 1}},
    "o_ne": {"ring": 1, "neighbors": ["o_n", "anchor_right", "m_ne"], "vp": 0, "reward": {"sanity": 5, "clue": 1}},
    "o_se": {"ring": 1, "neighbors": ["anchor_right", "o_s", "m_se"], "vp": 0, "reward": {"stamina": 4}},
    "o_s": {"ring": 1, "neighbors": ["o_se", "o_sw", "m_s"], "vp": 0, "reward": {"draw": 1}},
    "o_sw": {"ring": 1, "neighbors": ["o_s", "anchor_left", "m_sw"], "vp": 0, "reward": {"sanity": 5, "clue": 1}},
    "m_nw": {"ring": 2, "neighbors": ["o_nw", "m_n", "m_sw", "c_n"], "vp": 1, "reward": {"psy": 3}},
    "m_n": {"ring": 2, "neighbors": ["o_n", "m_nw", "m_ne", "c_n"], "vp": 1, "reward": {"draw": 1, "stamina": 2}},
    "m_ne": {"ring": 2, "neighbors": ["o_ne", "m_n", "m_se", "c_n"], "vp": 1, "reward": {"trust": 2}},
    "m_se": {"ring": 2, "neighbors": ["o_se", "m_ne", "m_s", "c_s"], "vp": 1, "reward": {"psy": 3}},
    "m_s": {"ring": 2, "neighbors": ["o_s", "m_se", "m_sw", "c_s"], "vp": 1, "reward": {"draw": 1, "stamina": 2}},
    "m_sw": {"ring": 2, "neighbors": ["o_sw", "m_s", "m_nw", "c_s"], "vp": 1, "reward": {"trust": 2}},
    "c_n": {"ring": 3, "neighbors": ["m_nw", "m_n", "m_ne", "c_s"], "vp": 3, "reward": {"draw": 2}},
    "c_s": {"ring": 3, "neighbors": ["m_sw", "m_s", "m_se", "c_n"], "vp": 3, "reward": {"psy": 2, "trust": 2}},
}

PANELS = {
    "nurse": {"name": "护士", "cat": "person", "max_seats": 2, "cost_res": "trust", "cost": 4, "track": [2, 4, 6, 8, 11, 14, 17], "unit": "stamina", "res_gain": 2},
    "kishimoto": {"name": "岸本", "cat": "person", "max_seats": 2, "cost_res": "trust", "cost": 4, "track": [1, 2, 3, 4, 5, 7, 9], "unit": "psy", "res_gain": 1},
    "yangdai": {"name": "杨代", "cat": "person", "max_seats": 2, "cost_res": "trust", "cost": 5, "track": [0, 1, 1, 2, 3, 4, 5], "unit": "trust", "res_gain": 1},
    "liulan": {"name": "刘岚", "cat": "person", "max_seats": 2, "cost_res": "trust", "cost": 4, "track": [1, 2, 3, 4, 5, 7, 9], "unit": "hazard", "res_gain": 1},
    "teacher_ye": {"name": "叶老师", "cat": "person", "max_seats": 1, "cost_res": "trust", "cost": 6, "track": [0, 1, 1, 2, 2, 3, 3], "unit": "draw", "res_gain": 1},
    "sky_tree": {"name": "天空之树", "cat": "place", "max_seats": 2, "cost_res": "clue", "cost": 4, "track": [6, 10, 14, 18, 22, 26, 30], "unit": "sanity", "res_gain": 4},
    "wooden_cabin": {"name": "荒废木屋", "cat": "place", "max_seats": 2, "cost_res": "clue", "cost": 4, "track": [1, 2, 3, 4, 5, 6, 7], "unit": "salvage", "res_gain": 1},
}


# ==============================================================================
# 三、动态解析 cards_v1.json 与静态净值精确评估器
# ==============================================================================
def load_card_pool(json_path: str = CARDS_JSON_PATH) -> Dict[str, Any]:
    with open(json_path, "r", encoding="utf-8") as f:
        return json.load(f)


def eval_effect_value(eff: Optional[Dict[str, Any]], is_late_card: bool = False) -> Tuple[float, float]:
    """返回 (正向毛收益当量, 额外负面消耗成本当量)"""
    if not eff:
        return 0.0, 0.0
    gain = 0.0
    extra_cost = 0.0

    # 属性变化
    for attr_k, delta in (eff.get("attributes") or {}).items():
        if delta > 0:
            gain += delta * VAL[attr_k]
        elif delta < 0:
            if attr_k == "physique":
                extra_cost += (-delta) * VAL["physique_neg"]
            else:
                extra_cost += (-delta) * VAL[attr_k]

    # 即时资源获得与消耗
    for res_k, amt in (eff.get("resourcesGain") or {}).items():
        gain += amt * VAL[res_k]
    for res_k, amt in (eff.get("resourcesSpend") or {}).items():
        extra_cost += amt * VAL[res_k]

    # 多选一获得 (chooseOneGain / chooseOne)
    if "chooseOneGain" in eff and eff["chooseOneGain"]:
        opts = [sum(v * VAL[k] for k, v in opt.items()) for opt in eff["chooseOneGain"]]
        gain += max(opts) + 0.35  # 多模态灵活溢价
    if "chooseOne" in eff and eff["chooseOne"]:
        opts = [eval_effect_value(opt.get("effect"))[0] for opt in eff["chooseOne"]]
        gain += max(opts) + 0.35

    # 核心状态与手牌
    if eff.get("expValue"):
        exp_unit = 7.20 if is_late_card else VAL["exp_value"]
        gain += eff["expValue"] * exp_unit
    if eff.get("sanityGain"):
        gain += eff["sanityGain"] * VAL["sanity"]
    if eff.get("sanitySpend"):
        extra_cost += eff["sanitySpend"] * VAL["sanity"]
    if eff.get("bondGain"):
        gain += eff["bondGain"] * VAL["bond_gain"]
    if eff.get("bondLose"):
        extra_cost += min(4.0, eff["bondLose"] * VAL["bond_lose"])

    if eff.get("drawCards"):
        gain += eff["drawCards"] * VAL["card_draw"]
    if eff.get("drawThenDiscard"):
        gain += eff["drawThenDiscard"] * VAL["loot_1"]
    if eff.get("peekTopBuyOrDiscard"):
        gain += VAL["card_peek"]
    if eff.get("peekTopBuyCount"):
        gain += eff["peekTopBuyCount"] * VAL["card_peek"]
    if eff.get("peekTopCount"):
        gain += eff["peekTopCount"] * VAL["card_peek"]
    if eff.get("peekTop2Pick1Free"):
        gain += 4.20
    if eff.get("lookTopPickFree"):
        lk = eff["lookTopPickFree"]
        n_look = lk.get("look", 2) if isinstance(lk, dict) else int(lk)
        gain += 3.50 + 0.35 * min(n_look, 5)
    if eff.get("lookTopPickOne"):
        gain += 3.50 + 0.35 * min(int(eff["lookTopPickOne"]), 5)
    if eff.get("salvageFromDiscard"):
        n_sal = int(eff["salvageFromDiscard"])
        gain += 3.50 + 0.35 * min(n_sal, 7)

    # 进度条推进与外围
    if eff.get("advanceChaos"):
        gain += eff["advanceChaos"] * VAL["adv_chaos"]
    if eff.get("advanceAuthority"):
        gain += eff["advanceAuthority"] * VAL["adv_auth"]
    if eff.get("lightMapNodes") or eff.get("lightOuterMapNodes"):
        cnt = (eff.get("lightMapNodes") or 0) + (eff.get("lightOuterMapNodes") or 0)
        gain += cnt * VAL["adv_route"]
    if eff.get("extraAutonomyLimit"):
        gain += eff["extraAutonomyLimit"] * 10.50
    if eff.get("freeRelationCategory") == "person_except_ye":
        gain += 15.0
    elif eff.get("freeRelationCategory") == "place":
        gain += 12.0

    # 按标志或资源缩放收益
    if eff.get("scaledGain"):
        sg = eff["scaledGain"]
        u_val = VAL["sanity"] if sg["resource"] == "sanity" else (VAL["exp_value"] if sg["resource"] == "expValue" else VAL[sg["resource"]])
        gain += 3.5 * sg["amount"] * u_val

    # 为其他物品牌充能
    if eff.get("addAnyItemTokens"):
        gain += eff["addAnyItemTokens"] * 2.00

    # 集中引爆隐患/资源
    if eff.get("spendHazardRange") or eff.get("burstResource"):
        gain += 3.00  # 单次主动净转化溢价（在蓝牌中乘回合数约合 12.0~12.6）

    return gain, extra_cost


def eval_requirement_credit(req: Optional[Dict[str, Any]], has_per_bond_vp: bool = False) -> float:
    """评估前置条件带来的卡手/晚出补偿额度 Δ_req"""
    credit = 0.0
    if req:
        if "minTruth" in req:
            mt = req["minTruth"]
            credit += {1: 0.8, 2: 1.5, 3: 3.0, 4: 5.0, 5: 7.5, 6: 9.0, 7: 13.0}.get(mt, mt * 1.8)
        if "minAuthority" in req:
            ma = req["minAuthority"]
            credit += {1: 1.0, 2: 2.0, 3: 3.2, 4: 4.8, 5: 6.5}.get(ma, ma * 1.3)
        if "minChaos" in req:
            mc = req["minChaos"]
            credit += {1: 0.8, 2: 1.5, 3: 2.8, 4: 3.6, 5: 4.8, 6: 6.0}.get(mc, mc * 0.9)
        if "maxChaos" in req:
            mxc = req["maxChaos"]
            credit += 2.5 if mxc <= 4 else 2.0
        if "minRoute" in req:
            credit += req["minRoute"] * 0.6
        if "minSanity" in req:
            ms = req["minSanity"]
            if ms >= 85:
                credit += 4.2
            elif ms >= 70:
                credit += 3.0
        if "minBond" in req:
            mb = req["minBond"]
            if mb >= 60:
                credit += 3.5
            elif mb >= 40:
                credit += 2.0
        if "minHazard" in req or "minHazardStock" in req:
            mh = req.get("minHazard") or req.get("minHazardStock") or 0
            credit += 4.2 if mh >= 6 else 2.2
        if "minPersonRelations" in req or req.get("hasPersonRelation"):
            n_rel = req.get("minPersonRelations", 1)
            credit += 1.5 * n_rel
        if "minTag" in req:
            cnt = req["minTag"].get("count", 1)
            credit += 1.2 * cnt
        if "or" in req or "familiarWithPanelOrMinTag" in req:
            credit += 2.0
    if has_per_bond_vp:
        # 终局按最终羁绊换分的大牌需要玩家投入大量动作维持/修补高羁绊至 80~100
        credit += 6.0
    return credit


def audit_single_card(card: Dict[str, Any]) -> Dict[str, Any]:
    cost = card["cost"]
    ctype = card["type"]
    tags = card.get("tags") or []
    req = card.get("requirements") or {}
    imm = card.get("immediateEffect") or {}
    blue = card.get("blueAction") or {}
    pas = card.get("passive") or {}
    vp = card.get("vp") or {}

    is_late = (req.get("minTruth", 0) >= 6) or (req.get("minAuthority", 0) >= 4) or (req.get("minChaos", 0) >= 6)
    imm_gain, imm_extra_cost = eval_effect_value(imm, is_late_card=is_late)
    real_cost = cost + GLOBAL_CONST["card_buy_cost"] + imm_extra_cost

    gross_val = imm_gain

    # 常驻标志价值（红牌不留标志）
    if ctype in ("green", "blue"):
        for t in tags:
            if t == "truth":
                gross_val += VAL["tag_truth"]
            elif t != "event":
                gross_val += VAL["tag_normal"]

    # 决定蓝牌持续生效期望次数
    act_turns = 4.2
    if req.get("minTruth", 0) >= 5 or req.get("minAuthority", 0) >= 4:
        act_turns = 2.8
    elif req.get("minTruth", 0) >= 3 or req.get("minChaos", 0) >= 3 or req.get("minSanity", 0) >= 80:
        act_turns = 3.5

    # 物品标记型蓝牌特殊精确核算
    init_tokens = imm.get("addSelfTokens", 0)
    passive_tokens = 0.0
    if pas.get("onTalkPanelsAddToken") or pas.get("addSelfTokenOnVisitPanels"):
        spec = pas.get("onTalkPanelsAddToken") or pas.get("addSelfTokenOnVisitPanels")
        passive_tokens += 1.6 * spec.get("amount", 1)
    if pas.get("onVisitCabinOrPlayTruthAddToken"):
        passive_tokens += 3.5 * pas["onVisitCabinOrPlayTruthAddToken"]
    if pas.get("onPlayTagTrigger") and pas["onPlayTagTrigger"].get("addSelfTokens"):
        passive_tokens += 3.5 * pas["onPlayTagTrigger"]["addSelfTokens"]
    for trig in (pas.get("onPlayTagTriggers") or []):
        if trig.get("addSelfTokens"):
            passive_tokens += 3.5 * trig["addSelfTokens"]

    if blue:
        b_gain, b_spend = eval_effect_value(blue)
        if blue.get("spendSelfTokens"):
            spend_n = blue["spendSelfTokens"]
            total_tokens = init_tokens + passive_tokens
            uses = min(act_turns, total_tokens / max(1, spend_n))
            gross_val += uses * max(0.0, b_gain - b_spend)
        elif blue.get("addSelfTokens"):
            # 主动攒标记（用于终局 vp.perSelfToken 或 tokenRedeem）
            added_per_use = blue["addSelfTokens"]
            per_tok_val = 0.0
            if vp.get("perSelfToken"):
                per_tok_val = max(per_tok_val, (vp.get("multiplier", 1) * VAL["vp"]) / vp["perSelfToken"])
            if card.get("tokenRedeem"):
                per_tok_val = max(per_tok_val, card["tokenRedeem"]["staminaPerToken"] * 1.0)
            net_per_use = b_gain + added_per_use * per_tok_val - b_spend
            gross_val += act_turns * max(0.0, net_per_use)
        else:
            gross_val += act_turns * max(0.0, b_gain - b_spend)
    elif (init_tokens + passive_tokens) > 0 and vp.get("perSelfToken"):
        per_tok_val = (vp.get("multiplier", 1) * VAL["vp"]) / vp["perSelfToken"]
        max_vp_val = (vp.get("maxVp") or vp.get("maxTotal") or 6) * VAL["vp"]
        gross_val += min(max_vp_val, (init_tokens + passive_tokens) * per_tok_val)

    # 常驻被动核算
    if pas.get("psyRateBonus"):
        gross_val += (9.5 if req else 10.2) * pas["psyRateBonus"]
    if pas.get("trustRateBonus"):
        gross_val += 10.0 * pas["trustRateBonus"]
    if pas.get("globalCardDiscount"):
        gross_val += 8.0 * pas["globalCardDiscount"]
    if pas.get("tagDiscounts"):
        for _t, d_amt in pas["tagDiscounts"].items():
            gross_val += 4.2 * d_amt
    if pas.get("anyOfTagDiscount"):
        d_spec = pas["anyOfTagDiscount"]
        n_t = len(d_spec.get("tags") or [])
        gross_val += (4.2 if n_t == 1 else 5.2) * d_spec.get("discount", 1)
    for d_spec in (pas.get("anyTagDiscounts") or []):
        n_t = len(d_spec.get("tags") or [])
        gross_val += (4.2 if n_t == 1 else 5.2) * d_spec.get("amount", 1)
    if pas.get("autonomyCursorBonus") or pas.get("autonomyTrackOffset"):
        off = pas.get("autonomyCursorBonus") or pas.get("autonomyTrackOffset") or 1
        gross_val += 5.0 * 2.2 * off
    if pas.get("extraAutonomyLimit"):
        gross_val += 10.5 * pas["extraAutonomyLimit"]
    if pas.get("onTrustTalkReward"):
        rw = sum(v * VAL[k] for k, v in pas["onTrustTalkReward"].items())
        gross_val += 2.8 * rw
    if pas.get("onLightMapNodeReward") or pas.get("onLightMapNode"):
        spec = pas.get("onLightMapNodeReward") or pas.get("onLightMapNode")
        sta_g = spec.get("stamina") or spec.get("staminaGain") or 0
        clu_g = spec.get("innerRingExtraClue") or spec.get("innerRingClueGain") or 0
        gross_val += 3.8 * sta_g + 2.2 * clu_g * VAL["clue"]
    if pas.get("nightIfMinSanity") or pas.get("nightHighSanityBonus"):
        ns = pas.get("nightIfMinSanity") or pas.get("nightHighSanityBonus")
        per_night = ns.get("staminaGain", 0) * VAL["stamina"] + ns.get("bondGain", 0) * VAL["bond_gain"]
        gross_val += 3.8 * per_night
    if pas.get("onPlayOtherAnyOfTagsChoose"):
        ch = pas["onPlayOtherAnyOfTagsChoose"]
        opts = [eval_effect_value({"resourcesGain": o.get("resourcesGain"), "sanityGain": o.get("sanityGain"), "bondGain": o.get("bondGain")})[0] for o in ch.get("options", [])]
        best_o = max(opts) if opts else 1.8
        gross_val += 4.5 * best_o
    if pas.get("onPlayTagTrigger"):
        tr = pas["onPlayTagTrigger"]
        rw = tr.get("reward") or {}
        rw_val = sum(v * (VAL["sanity"] if k == "sanity" else (VAL["bond_gain"] if k == "bond" else VAL[k])) for k, v in rw.items())
        if rw_val > 0:
            gross_val += 4.2 * rw_val
    for tr in (pas.get("onPlayTagTriggers") or []):
        rw = tr.get("reward") or {}
        rw_val = sum(v * (VAL["sanity"] if k == "sanity" else (VAL["bond_gain"] if k == "bond" else VAL[k])) for k, v in rw.items())
        if tr.get("chooseOne"):
            rw_val = max(eval_effect_value(o.get("effect"))[0] for o in tr["chooseOne"])
        cnt_est = (4.5 if len(tr.get("tags", [])) >= 2 else 3.8) + (1.0 if tr.get("includeSelf") else 0.0)
        gross_val += cnt_est * rw_val

    # 终局固定分与条件分
    if vp.get("fixed"):
        gross_val += vp["fixed"] * VAL["vp"]
    has_per_bond = bool(vp.get("perBond"))
    if has_per_bond:
        expected_bond_units = 90.0 / vp["perBond"]
        max_b_vp = vp.get("maxVp") or vp.get("maxTotal") or 5
        gross_val += min(max_b_vp, expected_bond_units * vp.get("multiplier", 1)) * VAL["vp"]
    if vp.get("perTag"):
        pt = vp["perTag"]
        gross_val += (4.5 / max(1, pt.get("per", 1))) * vp.get("multiplier", 1) * VAL["vp"]

    req_credit = eval_requirement_credit(req, has_per_bond_vp=has_per_bond)
    adj_val = gross_val - req_credit
    dev_pct = (adj_val - real_cost) / real_cost * 100.0

    # 妥协牌归零超额检查
    zero_bond_surplus = 0.0
    if imm.get("bondLose", 0) > 0:
        zero_cost = cost + GLOBAL_CONST["card_buy_cost"] + (imm_extra_cost - min(4.0, imm["bondLose"] * VAL["bond_lose"]))
        zero_bond_surplus = adj_val - zero_cost

    return {
        "id": card["id"],
        "name": card["name"],
        "pack": card["pack"],
        "episode": card.get("storyEpisode", "BASE"),
        "type": ctype,
        "cost": cost,
        "real_cost": round(real_cost, 2),
        "gross_val": round(gross_val, 2),
        "req_credit": round(req_credit, 2),
        "adj_val": round(adj_val, 2),
        "dev_pct": round(dev_pct, 1),
        "zero_bond_surplus": round(zero_bond_surplus, 2),
    }


# ==============================================================================
# 四、模块 1 & 2：配比规范合规检验与全量条目静态净值审计
# ==============================================================================
def verify_structure_and_static_balance(pool: Dict[str, Any]):
    cards = pool["cards"]
    roles = pool["roles"]
    talents = pool["talents"]

    print("=== [模块 1] 全局常数、防死锁、【杨代】防自循环与卡池配比结构检验 ===")
    min_income = GLOBAL_CONST["initial_exp_value"] + GLOBAL_CONST["min_physique"]
    assert min_income > GLOBAL_CONST["std_meditate_cost"]
    # 双角色 8 选 2 共 28 种组合合并体力检验 (-42)
    dual_sta = [
        roles[i]["startingStamina"] + roles[j]["startingStamina"] - GLOBAL_CONST["dual_role_stamina_deduct"]
        for i in range(len(roles)) for j in range(i + 1, len(roles))
    ]
    print(f"  [常数校验] 单晚极限保底体力={min_income} > 冥想10 | 双角色(-42)共{len(dual_sta)}种组合起始体力区间: [{min(dual_sta)}, {max(dual_sta)}] (均值 {statistics.mean(dual_sta):.1f})")

    # 【杨代】防自循环穷举
    yang_track = PANELS["yangdai"]["track"]
    for seats in [1, 2]:
        for has_c12 in [False, True]:
            idx = min(6, seats + (1 if has_c12 else 0))
            gain_t = yang_track[idx] + PANELS["yangdai"]["res_gain"]
            assert gain_t <= GLOBAL_CONST["familiar_talk_trust_cost"], "杨代自循环超标!"
            if seats == 1 or not has_c12:
                assert gain_t < GLOBAL_CONST["familiar_talk_trust_cost"]
    print("  [外围校验] 【杨代】面板在 1~2 席及 C12 叠加下净信任度变动 <= 0，无损自循环严格为 0")

    # 卡池结构统计
    base_cards = [c for c in cards if c["pack"] == "base"]
    mem_cards = [c for c in cards if c["pack"] == "memory"]

    def summarize_subset(title: str, sub: List[Dict[str, Any]]):
        n = len(sub)
        if n == 0:
            return
        tc = collections.Counter(c["type"] for c in sub)
        pure = sum(1 for c in sub if "psy" not in c["tags"] and "trust" not in c["tags"])
        psy_c = [c["cost"] for c in sub if "psy" in c["tags"]]
        tru_c = [c["cost"] for c in sub if "trust" in c["tags"]]
        overlap = sum(1 for c in sub if "psy" in c["tags"] and "trust" in c["tags"])
        truth_perm = sum(1 for c in sub if "truth" in c["tags"] and c["type"] in ("green", "blue"))
        truth_red = sum(1 for c in sub if "truth" in c["tags"] and c["type"] == "red")
        low = sum(1 for c in sub if c["cost"] <= 6)
        mid = sum(1 for c in sub if 7 <= c["cost"] <= 15)
        high = sum(1 for c in sub if c["cost"] >= 16)
        assert overlap == 0, f"{title} 存在【异能】与【信任】双抵扣重叠!"
        assert truth_red == 0, f"{title} 存在贴【真相】标的红牌!"
        print(
            f"  {title:<22} | 总数={n:>3} | 绿:蓝:红={tc['green']:>2}:{tc['blue']:>2}:{tc['red']:>2} "
            f"({tc['green']/n*100:>4.1f}%:{tc['blue']/n*100:>4.1f}%:{tc['red']/n*100:>4.1f}%) | "
            f"纯体力={pure:>2}({pure/n*100:>4.1f}%) | 低:中:高费={low}:{mid}:{high} | 常驻真相={truth_perm}({truth_perm/n*100:>4.1f}%)"
        )
        if psy_c and tru_c:
            print(f"    -> 【异能】牌 {len(psy_c)} 张(均价 {statistics.mean(psy_c):.2f}) vs 【信任】牌 {len(tru_c)} 张(均价 {statistics.mean(tru_c):.2f})")

    s1_eps = {"Episode-01", "Episode-02", "Episode-03", "Episode-04", "Episode-05", "Episode-06"}
    ext4_eps = {"S2-穹窿", "OLD-忘川", "EX-番外", "DRAFT-旧稿"}
    s1_cards = [c for c in mem_cards if c.get("storyEpisode") in s1_eps]
    ext4_cards = [c for c in mem_cards if c.get("storyEpisode") in ext4_eps]

    summarize_subset("系统基础牌包 (base)", base_cards)
    summarize_subset("第一卷前六幕 (S1)", s1_cards)
    if ext4_cards:
        summarize_subset("四套外传旧稿 (EXT4)", ext4_cards)
    summarize_subset("全开总卡池 (total)", cards)

    by_ep = collections.defaultdict(list)
    for c in mem_cards:
        by_ep[c.get("storyEpisode", "UNKNOWN")].append(c)
    for ep_k in sorted(by_ep.keys()):
        sub_ep = by_ep[ep_k]
        summarize_subset(f"  包 {ep_k}", sub_ep)
        if ep_k in ext4_eps:
            tc_ep = collections.Counter(c["type"] for c in sub_ep)
            pure_ep = sum(1 for c in sub_ep if "psy" not in c["tags"] and "trust" not in c["tags"])
            psy_ep = [c for c in sub_ep if "psy" in c["tags"]]
            tru_ep = [c for c in sub_ep if "trust" in c["tags"]]
            low_ep = sum(1 for c in sub_ep if c["cost"] <= 6)
            mid_ep = sum(1 for c in sub_ep if 7 <= c["cost"] <= 14)
            high_ep = sum(1 for c in sub_ep if c["cost"] >= 15)
            noreq_ep = sum(1 for c in sub_ep if not c.get("requirements"))
            maxc_ep = sum(1 for c in sub_ep if (c.get("requirements") or {}).get("maxChaos") is not None)
            minreq_ep = len(sub_ep) - noreq_ep - maxc_ep
            truth_ep = sum(1 for c in sub_ep if "truth" in c["tags"] and c["type"] in ("green", "blue"))
            assert len(sub_ep) == 10, f"{ep_k} 张数应为 10，实际为 {len(sub_ep)}"
            assert (tc_ep["green"], tc_ep["blue"], tc_ep["red"]) == (5, 3, 2), f"{ep_k} 绿蓝红应为 5:3:2，实际为 {dict(tc_ep)}"
            assert 6 <= pure_ep <= 7 and len(psy_ep) == 2 and 1 <= len(tru_ep) <= 2, f"{ep_k} 抵扣配比越界: 纯体={pure_ep}, 异能={len(psy_ep)}, 信任={len(tru_ep)}"
            assert all(c["cost"] % 3 == 0 for c in tru_ep), f"{ep_k} 存在非 3 倍数费用的【信任】牌: {[c['id'] for c in tru_ep if c['cost'] % 3 != 0]}"
            assert 2 <= low_ep <= 3 and 5 <= mid_ep <= 6 and 1 <= high_ep <= 2, f"{ep_k} 费用段(<=6/7-14/>=15)越界: {low_ep}:{mid_ep}:{high_ep}"
            assert 6 <= noreq_ep <= 7 and 2 <= minreq_ep <= 3 and 0 <= maxc_ep <= 1, f"{ep_k} 前提条件配比越界: 无门槛={noreq_ep}, 下限/消耗={minreq_ep}, 混乱上限={maxc_ep}"
            assert truth_ep == 2, f"{ep_k} 常驻【真相】牌应为 2 张，实际为 {truth_ep}"

    # 稀有机制硬上限统计与 148 张防膨胀红线断言
    psy_rate_cards = [c["id"] for c in cards if (c.get("passive") or {}).get("psyRateBonus")]
    tru_rate_cards = [c["id"] for c in cards if (c.get("passive") or {}).get("trustRateBonus")]
    global_disc_cards = [c["id"] for c in cards if (c.get("passive") or {}).get("globalCardDiscount")]
    extra_auto_cards = [c["id"] for c in cards if (c.get("immediateEffect") or {}).get("extraAutonomyLimit") or (c.get("passive") or {}).get("extraAutonomyLimit")]
    big_bond_cards = [c["id"] for c in cards if (c.get("vp") or {}).get("perBond")]
    print(f"  [稀有机制统计] 异能转率+1={psy_rate_cards} | 信任转率+1={tru_rate_cards} | 全场减费={global_disc_cards} | 自主次数+1={extra_auto_cards} | 羁绊终局大牌={big_bond_cards}")

    assert len(psy_rate_cards) == 2 and all(c["pack"] == "base" for c in cards if c["id"] in psy_rate_cards), f"异能转率+1 必须锁死基础包 2 张: {psy_rate_cards}"
    assert len(tru_rate_cards) == 1 and all(c["pack"] == "base" for c in cards if c["id"] in tru_rate_cards), f"信任转率+1 必须锁死基础包 1 张: {tru_rate_cards}"
    assert len(global_disc_cards) == 1 and all(c["pack"] == "base" for c in cards if c["id"] in global_disc_cards), f"全场减费必须锁死基础包 1 张: {global_disc_cards}"
    ext4_auto = [c for c in ext4_cards if (c.get("immediateEffect") or {}).get("extraAutonomyLimit") or (c.get("passive") or {}).get("extraAutonomyLimit")]
    assert len(ext4_auto) <= 1, f"四套新扩展包自主次数+1 最多 1 张: {[c['id'] for c in ext4_auto]}"
    for c in ext4_auto:
        assert c["cost"] >= 18 and bool(c.get("requirements")), f"新扩展包自主次数+1 蓝牌必须 >=18 费且带严苛门槛: {c['id']}"
    ext4_big_bond = [c["id"] for c in ext4_cards if (c.get("vp") or {}).get("perBond")]
    assert len(ext4_big_bond) <= 1 and len(big_bond_cards) <= 4, f"按最终【羁绊】换分大牌超上限: 新包={ext4_big_bond}, 总池={big_bond_cards}"

    disc_tag_owners = collections.defaultdict(list)
    for c in cards:
        pas = c.get("passive") or {}
        covered_tags = set((pas.get("tagDiscounts") or {}).keys())
        for grp in (pas.get("anyTagDiscounts") or []):
            covered_tags.update(grp.get("tags") or [])
        if c in ext4_cards:
            assert "psy" not in covered_tags and "bond" not in covered_tags, f"新扩展包严禁设计【异能】或【羁绊】减费蓝牌: {c['id']} ({covered_tags})"
        for t_k in covered_tags:
            disc_tag_owners[t_k].append(c["id"])
    dup_disc = {k: v for k, v in disc_tag_owners.items() if len(v) > 1}
    assert not dup_disc, f"存在同一标志跨包重复减费蓝牌叠加风险: {dup_disc}"

    print(f"\n=== [模块 2] 8 角色 + 14 天赋 + {len(cards)} 单卡 静态净值与 ±15% 护栏审计 ===")
    # 角色静态起跑净值估算（锚点 60.5 体力当量）
    role_passive_est = {
        "R01": 5.0 * VAL["clue"],            # 整局约获5个真相标送5线索
        "R02": 5.5 * 2.0,                    # 整局约打5.5张异能/羁绊牌减2费
        "R03": 3.5 * 3.0 + 4.0,              # 掉理智补体力 + 标准行动减4费
        "R04": 4.5 * (4.20 - 2 * VAL["psy"]) + 1.5,  # 每日看2选1精滤引擎溢价(扣除动作机会成本)
        "R05": 2.2 * VAL["trust"] + 3.0 * VAL["trust"],  # 关系减1信任 + 打信任牌返1信任
        "R06": 7.5 * VAL["hazard"],          # 筹谋牌与推混乱返隐患
        "R07": 3.5 * (2.0 + 3 * VAL["sanity"]),  # 外界牌减2费回3理智
        "R08": 5.0 * 2.0,                    # 物品/地点牌减2费
    }
    r_vals = []
    for r in roles:
        rid = r["id"]
        rv = float(r["startingStamina"]) + (r["startingSanity"] - 70) * VAL["sanity"]
        for ak, av in (r.get("startingAttributes") or {}).items():
            rv += av * (VAL[ak] if av > 0 else VAL["physique_neg"])
        for rk, r_amt in (r.get("startingResources") or {}).items():
            rv += r_amt * VAL[rk]
        for t in (r.get("tags") or []):
            rv += VAL["tag_truth"] if t == "truth" else VAL["tag_normal"]
        rv += role_passive_est.get(rid, 10.0)
        r_vals.append((rid, r["name"], rv))
    print("  [8角色静态起跑净值] (基准锚点 60.5):")
    for rid, rname, rv in r_vals:
        print(f"    - {rid} {rname:<14}: 静态估算={rv:>5.1f} ({(rv-60.5)/60.5*100:>+5.1f}%)")

    # 14 张天赋静态净值估算（锚点 21.5 体力当量）
    t_vals = []
    for tal in talents:
        tg, tc = eval_effect_value(tal.get("effect"))
        tv = tg - tc + sum(VAL["tag_truth"] if t == "truth" else VAL["tag_normal"] for t in (tal.get("tags") or []))
        t_vals.append((tal["id"], tal["name"], tv))
    t_devs = [(tv - 21.5) / 21.5 * 100 for _, _, tv in t_vals]
    print(f"  [14天赋静态起跑净值] (基准锚点 21.5): 均值={statistics.mean(tv for _,_,tv in t_vals):.2f}, 偏离极值=[{min(t_devs):+.1f}%, {max(t_devs):+.1f}%]")

    results = [audit_single_card(c) for c in cards]
    outliers_15 = [r for r in results if abs(r["dev_pct"]) > 15.0 or r["zero_bond_surplus"] > 4.2]
    outliers_18 = [r for r in results if abs(r["dev_pct"]) > 18.0 or r["zero_bond_surplus"] > 4.5]
    devs = [r["dev_pct"] for r in results]
    print(f"  全池 {len(results)} 张单卡净值偏离均值: {statistics.mean(devs):+.2f}%, 标准差: {statistics.stdev(devs):.2f}%, 极值区间: [{min(devs):+.1f}%, {max(devs):+.1f}%]")
    print(f"  超出 ±15.0% 护栏(或妥协超额>4.2)张数: {len(outliers_15)} 张 | 超出 ±18.0% 强红线张数: {len(outliers_18)} 张")
    for r in outliers_15:
        extra_note = f", 归零超额={r['zero_bond_surplus']}" if r["zero_bond_surplus"] > 0 else ""
        print(f"    [待核对] {r['id']} {r['name']:<11} ({r['episode']:<10}) | 费={r['cost']:>2} 总成本={r['real_cost']:>5.1f} | 有效净值={r['adj_val']:>5.1f} | 偏离={r['dev_pct']:>+6.1f}%{extra_note}")
    return results


# ==============================================================================
# 五、实机规则级对局仿真引擎（支持三种牌盒配置 × 单人模式 / 双人 8 角色对战）
# ==============================================================================
def build_deck_subset(cards: List[Dict[str, Any]], box_mode: str) -> List[Dict[str, Any]]:
    s1_eps = {"Episode-01", "Episode-02", "Episode-03", "Episode-04", "Episode-05", "Episode-06"}
    ext4_eps = {"S2-穹窿", "OLD-忘川", "EX-番外", "DRAFT-旧稿"}
    if box_mode == "base_only":
        return [c for c in cards if c["pack"] == "base"]
    if box_mode == "base_s1":
        return [c for c in cards if c["pack"] == "base" or c.get("storyEpisode") in s1_eps]
    if box_mode == "base_ext4":
        return [c for c in cards if c["pack"] == "base" or c.get("storyEpisode") in ext4_eps or (c["pack"] == "memory" and c.get("storyEpisode") not in s1_eps)]
    if box_mode == "full_all":
        return list(cards)
    return list(cards)


def check_card_req(c: Dict[str, Any], p: Dict[str, Any], tracks: Dict[str, int], seat_owners: Dict[str, Set[int]], p_idx: int) -> bool:
    req = c.get("requirements") or {}
    if not req:
        return True
    if "minTruth" in req and p["tags"]["truth"] < req["minTruth"]:
        return False
    if "minAuthority" in req and tracks["authority"] < req["minAuthority"]:
        return False
    if "minChaos" in req and tracks["chaos"] < req["minChaos"]:
        return False
    if "maxChaos" in req and tracks["chaos"] > req["maxChaos"]:
        return False
    if "minRoute" in req and tracks["route"] < req["minRoute"]:
        return False
    if "minSanity" in req and p["sanity"] < req["minSanity"]:
        return False
    if "minBond" in req and p["bond"] < req["minBond"]:
        return False
    if ("minHazard" in req and p["res"]["hazard"] < req["minHazard"]) or ("minHazardStock" in req and p["res"]["hazard"] < req["minHazardStock"]):
        return False
    if "minAttribute" in req:
        ma = req["minAttribute"]
        if p["attr"][ma["key"]] < ma["value"]:
            return False
    if "minFreedomAttr" in req and p["attr"]["freedom"] < req["minFreedomAttr"]:
        return False
    if "minPersonRelations" in req:
        person_cnt = sum(1 for k, v in PANELS.items() if v["cat"] == "person" and p_idx in seat_owners[k])
        if person_cnt < req["minPersonRelations"]:
            return False
    if req.get("hasPersonRelation"):
        person_cnt = sum(1 for k, v in PANELS.items() if v["cat"] == "person" and p_idx in seat_owners[k])
        if person_cnt < 1:
            return False
    if "minTag" in req:
        mt = req["minTag"]
        if p["tags"][mt["tag"]] < mt["count"]:
            return False
    if "or" in req:
        ok_any = False
        for cond in req["or"]:
            if "hasPlaceSeat" in cond and p_idx in seat_owners.get(cond["hasPlaceSeat"], set()):
                ok_any = True
            if "minTag" in cond and p["tags"][cond["minTag"]["tag"]] >= cond["minTag"]["count"]:
                ok_any = True
        if not ok_any:
            return False
    if "familiarWithPanelOrMinTag" in req:
        fw = req["familiarWithPanelOrMinTag"]
        if p_idx not in seat_owners.get(fw["panelId"], set()) and p["tags"][fw["tag"]] < fw["count"]:
            return False
    # 检查即时负面代价是否够付
    imm = c.get("immediateEffect") or {}
    if imm.get("sanitySpend", 0) > p["sanity"]:
        return False
    if (imm.get("attributes") or {}).get("freedom", 0) < 0 and p["attr"]["freedom"] < -(imm["attributes"]["freedom"]):
        return False
    if (imm.get("attributes") or {}).get("physique", 0) < 0 and p["attr"]["physique"] + imm["attributes"]["physique"] < -5:
        return False
    for rk, rv in (imm.get("resourcesSpend") or {}).items():
        if p["res"][rk] < rv:
            return False
    return True


def calc_effective_cost(c: Dict[str, Any], p: Dict[str, Any]) -> int:
    disc = p["global_disc"]
    ctags = c.get("tags") or []
    for t in ctags:
        disc += p["tag_disc"].get(t, 0)
    for group_tags, amt in p["any_tag_disc"]:
        if any(t in ctags for t in group_tags):
            disc += amt
    return max(0, c["cost"] - disc)


def can_afford_card(c: Dict[str, Any], p: Dict[str, Any]) -> Optional[Tuple[int, int, int]]:
    net_c = calc_effective_cost(c, p)
    if net_c == 0:
        return (0, 0, 0)
    ctags = c.get("tags") or []
    use_p = 0
    use_t = 0
    rem = net_c
    if "psy" in ctags and p["res"]["psy"] > 0:
        rate_p = 2 + p["psy_rate_bonus"]
        # 先尽量不浪费，不够体力时允许溢出1~2点
        exact_p = min(p["res"]["psy"], rem // rate_p)
        if p["res"]["stamina"] >= rem - exact_p * rate_p:
            use_p = exact_p
        else:
            use_p = min(p["res"]["psy"], (rem + rate_p - 1) // rate_p)
        rem = max(0, rem - use_p * rate_p)
    if "trust" in ctags and p["res"]["trust"] > 0 and rem > 0:
        rate_t = 3 + p["trust_rate_bonus"]
        exact_t = min(p["res"]["trust"], rem // rate_t)
        if p["res"]["stamina"] >= rem - exact_t * rate_t:
            use_t = exact_t
        else:
            use_t = min(p["res"]["trust"], (rem + rate_t - 1) // rate_t)
        rem = max(0, rem - use_t * rate_t)
    if p["res"]["stamina"] < rem:
        return None
    return (rem, use_p, use_t)


def score_card_for_ai(c: Dict[str, Any], p: Dict[str, Any], day: int, max_day_est: int = 9, is_solo: bool = False, tracks: Optional[Dict[str, int]] = None) -> float:
    rem_nights = max(0.5, max_day_est - day)
    imm = c.get("immediateEffect") or {}
    pas = c.get("passive") or {}
    vp = c.get("vp") or {}
    ctags = c.get("tags") or []
    val = 0.0
    for ak, dv in (imm.get("attributes") or {}).items():
        u = {"physique": 1.05, "compute": 1.65, "charm": 2.5, "freedom": 1.95, "perception": 2.45, "scheme": 1.75}[ak]
        if is_solo and ak in ("perception", "scheme", "freedom"):
            u *= 1.25
        val += dv * u * rem_nights
    for rk, rv in (imm.get("resourcesGain") or {}).items():
        w = VAL[rk] * (1.25 if (is_solo and rk in ("clue", "hazard", "opp")) else 1.0)
        val += rv * w
    val += (imm.get("expValue") or 0) * (rem_nights + 5.0)
    val += (imm.get("drawCards") or 0) * (3.8 if len(p["hand"]) <= 5 else 2.2)
    auth_bonus = 10.5 if is_solo else 7.0
    chaos_bonus = 8.0 if is_solo else 5.5
    route_bonus = 11.0 if is_solo else 8.5
    if tracks:
        if tracks["authority"] >= 7:
            auth_bonus = 0.0
        if tracks["chaos"] >= 9:
            chaos_bonus = 0.0
        if tracks["route"] >= 12:
            route_bonus = 2.0
    val += (imm.get("advanceAuthority") or 0) * (rem_nights + auth_bonus)
    val += (imm.get("advanceChaos") or 0) * (rem_nights + chaos_bonus)
    val += ((imm.get("lightMapNodes") or 0) + (imm.get("lightOuterMapNodes") or 0)) * (rem_nights + route_bonus)
    val += (imm.get("sanityGain") or 0) * (0.60 if p["sanity"] < 50 else 0.25)
    val -= (imm.get("sanitySpend") or 0) * (0.25 if p["role_id"] == "R03" else 0.42)
    if c["type"] == "blue":
        val += rem_nights * 2.5
        if pas.get("psyRateBonus") and (p["attr"]["compute"] >= 1 or p["role_id"] in ("R02", "R04")):
            val += 6.0
        if pas.get("trustRateBonus") and (p["attr"]["charm"] >= 1 or p["role_id"] == "R05"):
            val += 6.0
    # 8 名角色各自的流派协同估值（公平无偏）
    rid = p["role_id"]
    if c["type"] != "red" and "truth" in ctags:
        val += 3.0 if rid == "R01" else 1.8
    if rid == "R02" and ("psy" in ctags or "bond" in ctags):
        val += 2.2
    if rid == "R04" and "psy" in ctags:
        val += 2.0
    if rid == "R05" and "trust" in ctags:
        val += 2.8
    if rid == "R06" and "scheme" in ctags:
        val += 2.2
    if rid == "R07" and "outside" in ctags:
        val += 3.2
    if rid == "R08" and ("item" in ctags or "place" in ctags):
        val += 2.2
    if vp.get("fixed"):
        if is_solo and day <= 6:
            val += vp["fixed"] * 1.5
        else:
            val += vp["fixed"] * (3.5 if day <= 3 else 5.2)
    if vp.get("perBond"):
        if is_solo and day <= 7:
            val += 4.0
        else:
            val += (20.0 if p["bond"] >= 30 else 8.0) if day >= 4 else 10.0
    eff_c = calc_effective_cost(c, p)
    return val - eff_c * 0.85


def init_sim_player(role: Dict[str, Any], picked_talents: List[Dict[str, Any]], init_exp: int) -> Dict[str, Any]:
    p = {
        "role_id": role["id"],
        "role_name": role["name"],
        "role_def": role,
        "exp": init_exp,
        "sanity": role["startingSanity"],
        "bond": GLOBAL_CONST["initial_bond"],
        "attr": {k: 0 for k in ["physique", "compute", "charm", "freedom", "perception", "scheme"]},
        "res": {k: 0 for k in ["stamina", "psy", "trust", "opp", "clue", "hazard"]},
        "tags": collections.Counter(),
        "hand": [],
        "in_play_greens": [],
        "in_play_blues": [],
        "settled_events": [],
        "tokens": collections.Counter(),
        "psy_rate_bonus": 0,
        "trust_rate_bonus": 0,
        "global_disc": 0,
        "tag_disc": collections.Counter(),
        "any_tag_disc": [],
        "std_disc": collections.Counter(),
        "rel_trust_disc": 0,
        "cursor_bonus": 0,
        "extra_auto": 0,
        "trust_talk_sta": 0,
        "on_san_lost_sta": 0,
        "on_scheme_haz": 0,
        "on_truth_clue": 0,
        "light_node_bonus": None,
        "night_high_san": [],
        "play_triggers": [],
        "talk_token_triggers": [],
        "cabin_truth_token_cards": [],
        "lit_nodes": set(),
        "inner_lit": 0,
        "map_vp": 0,
        "ms_vp": 0,
    }
    p["res"]["stamina"] = role["startingStamina"]
    for ak, av in (role.get("startingAttributes") or {}).items():
        p["attr"][ak] += av
    for rk, rv in (role.get("startingResources") or {}).items():
        p["res"][rk] += rv
    for t in (role.get("tags") or []):
        p["tags"][t] += 1

    # 注册角色被动
    rpas = role.get("passive") or {}
    for tk, tv in (rpas.get("tagDiscounts") or {}).items():
        p["tag_disc"][tk] += tv
    if rpas.get("anyTagDiscounts"):
        for d in rpas["anyTagDiscounts"]:
            p["any_tag_disc"].append((d["tags"], d["amount"]))
    if rpas.get("anyOfTagDiscount"):
        d = rpas["anyOfTagDiscount"]
        p["any_tag_disc"].append((d["tags"], d.get("discount", 2)))
    if rpas.get("standardActionDiscounts"):
        for sk, sv in rpas["standardActionDiscounts"].items():
            p["std_disc"][sk] += sv
    if rpas.get("scoutSabotageDiscount"):
        p["std_disc"]["scout_route"] += rpas["scoutSabotageDiscount"]
        p["std_disc"]["sabotage"] += rpas["scoutSabotageDiscount"]
    if rpas.get("buildRelationTrustDiscount") or rpas.get("relationTrustDiscount"):
        p["rel_trust_disc"] += (rpas.get("buildRelationTrustDiscount") or rpas.get("relationTrustDiscount") or 0)
    if rpas.get("onSanityLostGainStamina") or rpas.get("onSanityLossStamina"):
        p["on_san_lost_sta"] += (rpas.get("onSanityLostGainStamina") or rpas.get("onSanityLossStamina") or 0)
    if rpas.get("onSchemeOrAdvanceChaosGainHazard") or rpas.get("onChaosAdvanceHazard"):
        p["on_scheme_haz"] += (rpas.get("onSchemeOrAdvanceChaosGainHazard") or rpas.get("onChaosAdvanceHazard") or 0)
    if rpas.get("onGainBonusTagTrigger") and rpas["onGainBonusTagTrigger"].get("tag") == "truth":
        p["on_truth_clue"] += rpas["onGainBonusTagTrigger"]["reward"].get("clue", 0)
    for tr in (rpas.get("onPlayTagTriggers") or []):
        p["play_triggers"].append((tr["tags"], tr.get("reward") or {}))
    if rpas.get("onPlayTagTrigger"):
        tr = rpas["onPlayTagTrigger"]
        tlist = tr.get("tags") or ([tr["tag"]] if tr.get("tag") else [])
        p["play_triggers"].append((tlist, tr.get("reward") or {}))

    # 结算两张天赋的基础属性与标志（需版图联动的在开局统一结算）
    for tal in picked_talents:
        for t in (tal.get("tags") or []):
            p["tags"][t] += 1
            if t == "truth" and p["on_truth_clue"]:
                p["res"]["clue"] += p["on_truth_clue"]
        teff = tal.get("effect") or {}
        for ak, av in (teff.get("attributes") or {}).items():
            p["attr"][ak] += av
        for rk, rv in (teff.get("resourcesGain") or {}).items():
            p["res"][rk] += rv
        if teff.get("expValue"):
            p["exp"] += teff["expValue"]
        if teff.get("sanityGain"):
            p["sanity"] = min(100, p["sanity"] + teff["sanityGain"])
        if teff.get("sanitySpend"):
            p["sanity"] = max(0, p["sanity"] - teff["sanitySpend"])
            if p["on_san_lost_sta"]:
                p["res"]["stamina"] += p["on_san_lost_sta"]
        if teff.get("bondGain"):
            p["bond"] = min(100, p["bond"] + teff["bondGain"])
        if teff.get("bondLose"):
            p["bond"] = max(0, p["bond"] - teff["bondLose"])
    return p


def light_one_adjacent_node(p: Dict[str, Any], p_idx: int, map_owners: Dict[str, int], tracks: Dict[str, int], draw_fn, allow_inner_penalty: bool = True) -> bool:
    anchor = "anchor_left" if p_idx == 0 else "anchor_right"
    owned = set(p["lit_nodes"]) | {anchor}
    cands = []
    for nid, ndef in MAP_NODES.items():
        if nid.startswith("anchor_") or nid in map_owners:
            continue
        if any(nb in owned for nb in ndef["neighbors"]):
            ring = ndef["ring"]
            pen = 0
            if ring == 2 and tracks["authority"] < GLOBAL_CONST["mid_ring_auth_req"]:
                pen = GLOBAL_CONST["mid_ring_sanity_cost"]
            elif ring == 3 and tracks["authority"] < GLOBAL_CONST["core_ring_auth_req"]:
                pen = GLOBAL_CONST["core_ring_sanity_cost"]
            if pen > 0 and (not allow_inner_penalty or p["sanity"] < pen + (0 if p["role_id"] == "R03" else 10)):
                continue
            # 评分：优先抢中枢与中环高分节点
            score = ndef["vp"] * 5.5 + (3.0 if ring >= 2 else 1.0) - pen * (0.20 if p["role_id"] == "R03" else 0.42)
            cands.append((score, nid, ndef, pen))
    if not cands:
        return False
    cands.sort(key=lambda x: x[0], reverse=True)
    _, nid, ndef, pen = cands[0]
    if pen > 0:
        p["sanity"] = max(0, p["sanity"] - pen)
        if p["on_san_lost_sta"]:
            p["res"]["stamina"] += p["on_san_lost_sta"]
    map_owners[nid] = p_idx
    p["lit_nodes"].add(nid)
    if ndef["ring"] >= 2:
        p["inner_lit"] += 1
    p["map_vp"] += ndef["vp"]
    if tracks["route"] < GLOBAL_CONST["route_max"]:
        tracks["route"] += 1
        p["exp"] += 1
    # 节点即时奖励
    rw = ndef["reward"]
    for rk in ["stamina", "psy", "trust", "clue"]:
        if rk in rw:
            p["res"][rk] += rw[rk]
    if "sanity" in rw:
        p["sanity"] = min(100, p["sanity"] + rw["sanity"])
    if "draw" in rw:
        p["hand"].extend(draw_fn(rw["draw"]))
    if p["light_node_bonus"]:
        p["res"]["stamina"] += p["light_node_bonus"][0]
        if ndef["ring"] >= 2:
            p["res"]["clue"] += p["light_node_bonus"][1]
    return True


def advance_chaos_step(p: Dict[str, Any], tracks: Dict[str, int], chaos_claimed: Set[int]):
    if tracks["chaos"] < GLOBAL_CONST["chaos_max"]:
        tracks["chaos"] += 1
        p["exp"] += 1
        if p["on_scheme_haz"]:
            p["res"]["hazard"] += p["on_scheme_haz"]
        c_step = tracks["chaos"]
        if c_step == 3 and 3 not in chaos_claimed:
            chaos_claimed.add(3)
            p["res"]["stamina"] += 5
        elif c_step == 6 and 6 not in chaos_claimed:
            chaos_claimed.add(6)
            p["res"]["clue"] += 2
        elif c_step == 8 and 8 not in chaos_claimed:
            chaos_claimed.add(8)
            if tracks["authority"] < GLOBAL_CONST["authority_max"]:
                tracks["authority"] += 1
                p["exp"] += 1
            else:
                p["res"]["stamina"] += 5


def apply_card_play(c: Dict[str, Any], p: Dict[str, Any], p_idx: int, map_owners: Dict[str, int], tracks: Dict[str, int], chaos_claimed: Set[int], draw_fn):
    ctags = c.get("tags") or []
    # 触发在场打出标志被动（不含自身）
    for trig_tags, rw in p["play_triggers"]:
        if any(t in ctags for t in trig_tags):
            for rk, rv in rw.items():
                if rk == "sanity":
                    p["sanity"] = min(100, p["sanity"] + rv)
                elif rk == "bond":
                    p["bond"] = min(100, p["bond"] + rv)
                else:
                    p["res"][rk] += rv
    if "scheme" in ctags and p["on_scheme_haz"]:
        p["res"]["hazard"] += p["on_scheme_haz"]
    if "truth" in ctags:
        for cid in p["cabin_truth_token_cards"]:
            p["tokens"][cid] += 1

    # 叠放标志
    if c["type"] == "green":
        p["in_play_greens"].append(c)
        for t in ctags:
            p["tags"][t] += 1
    elif c["type"] == "blue":
        p["in_play_blues"].append(c)
        for t in ctags:
            p["tags"][t] += 1
    else:
        p["settled_events"].append(c)

    # 结算即时效果
    imm = c.get("immediateEffect") or {}
    for ak, av in (imm.get("attributes") or {}).items():
        if ak == "physique":
            p["attr"][ak] = max(-5, p["attr"][ak] + av)
        else:
            p["attr"][ak] = max(0, p["attr"][ak] + av)
    for rk, rv in (imm.get("resourcesGain") or {}).items():
        p["res"][rk] += rv
    for rk, rv in (imm.get("resourcesSpend") or {}).items():
        p["res"][rk] = max(0, p["res"][rk] - rv)
    if imm.get("expValue"):
        p["exp"] += imm["expValue"]
    if imm.get("sanitySpend"):
        p["sanity"] = max(0, p["sanity"] - imm["sanitySpend"])
        if p["on_san_lost_sta"]:
            p["res"]["stamina"] += p["on_san_lost_sta"]
    if imm.get("sanityGain"):
        p["sanity"] = min(100, p["sanity"] + imm["sanityGain"])
    if imm.get("bondLose"):
        p["bond"] = max(0, p["bond"] - imm["bondLose"])
    if imm.get("bondGain"):
        p["bond"] = min(100, p["bond"] + imm["bondGain"])
    if imm.get("drawCards"):
        p["hand"].extend(draw_fn(imm["drawCards"]))
    if imm.get("peekTopBuyCount") or imm.get("peekTopBuyOrDiscard"):
        n_peek = imm.get("peekTopBuyCount", 1)
        peeked = draw_fn(n_peek)
        for pc in peeked:
            if p["res"]["stamina"] >= 3 and pc["cost"] <= 14:
                p["res"]["stamina"] -= 3
                p["hand"].append(pc)
    if imm.get("salvageFromDiscard"):
        p["hand"].extend(draw_fn(1))
    if imm.get("lookTopPickFree") or imm.get("lookTopPickOne") or imm.get("peekTop2Pick1Free"):
        p["hand"].extend(draw_fn(1))
    if imm.get("advanceAuthority") and tracks["authority"] < GLOBAL_CONST["authority_max"]:
        steps = min(imm["advanceAuthority"], GLOBAL_CONST["authority_max"] - tracks["authority"])
        tracks["authority"] += steps
        p["exp"] += steps
    if imm.get("advanceChaos"):
        for _ in range(imm["advanceChaos"]):
            advance_chaos_step(p, tracks, chaos_claimed)
    if imm.get("lightMapNodes") or imm.get("lightOuterMapNodes"):
        cnt = (imm.get("lightMapNodes") or 0) + (imm.get("lightOuterMapNodes") or 0)
        for _ in range(cnt):
            light_one_adjacent_node(p, p_idx, map_owners, tracks, draw_fn)
    if imm.get("extraAutonomyLimit"):
        p["extra_auto"] += imm["extraAutonomyLimit"]
    if imm.get("addSelfTokens"):
        p["tokens"][c["id"]] += imm["addSelfTokens"]
    if imm.get("addAnyItemTokens") and p["in_play_blues"]:
        for bc in p["in_play_blues"]:
            if bc.get("hasItemTokens"):
                p["tokens"][bc["id"]] += imm["addAnyItemTokens"]
                break

    # 注册蓝牌常驻被动
    if c["type"] == "blue":
        pas = c.get("passive") or {}
        if pas.get("psyRateBonus"):
            p["psy_rate_bonus"] += pas["psyRateBonus"]
        if pas.get("trustRateBonus"):
            p["trust_rate_bonus"] += pas["trustRateBonus"]
        if pas.get("globalCardDiscount"):
            p["global_disc"] += pas["globalCardDiscount"]
        for tk, tv in (pas.get("tagDiscounts") or {}).items():
            p["tag_disc"][tk] += tv
        if pas.get("anyOfTagDiscount"):
            d = pas["anyOfTagDiscount"]
            p["any_tag_disc"].append((d["tags"], d.get("discount", 2)))
        for d in (pas.get("anyTagDiscounts") or []):
            p["any_tag_disc"].append((d["tags"], d["amount"]))
        if pas.get("autonomyCursorBonus") or pas.get("autonomyTrackOffset"):
            p["cursor_bonus"] += (pas.get("autonomyCursorBonus") or pas.get("autonomyTrackOffset") or 1)
        if pas.get("extraAutonomyLimit"):
            p["extra_auto"] += pas["extraAutonomyLimit"]
        if pas.get("onTrustTalkReward"):
            p["trust_talk_sta"] += pas["onTrustTalkReward"].get("stamina", 0)
        if pas.get("onLightMapNodeReward") or pas.get("onLightMapNode"):
            sp = pas.get("onLightMapNodeReward") or pas.get("onLightMapNode")
            p["light_node_bonus"] = (sp.get("stamina") or sp.get("staminaGain") or 0, sp.get("innerRingExtraClue") or sp.get("innerRingClueGain") or 0)
        if pas.get("nightIfMinSanity") or pas.get("nightHighSanityBonus"):
            p["night_high_san"].append(pas.get("nightIfMinSanity") or pas.get("nightHighSanityBonus"))
        if pas.get("onPlayOtherAnyOfTagsChoose"):
            ch = pas["onPlayOtherAnyOfTagsChoose"]
            p["play_triggers"].append((ch["tags"], {"psy": 1}))
        if pas.get("onPlayTagTrigger"):
            tr = pas["onPlayTagTrigger"]
            tlist = tr.get("tags") or ([tr["tag"]] if tr.get("tag") else [])
            if tr.get("reward"):
                p["play_triggers"].append((tlist, tr["reward"]))
        for tr in (pas.get("onPlayTagTriggers") or []):
            if tr.get("reward"):
                p["play_triggers"].append((tr["tags"], tr["reward"]))
        if pas.get("onTalkPanelsAddToken") or pas.get("addSelfTokenOnVisitPanels"):
            sp = pas.get("onTalkPanelsAddToken") or pas.get("addSelfTokenOnVisitPanels")
            p["talk_token_triggers"].append((c["id"], set(sp.get("panels") or sp.get("panelIds") or []), sp.get("amount", 1)))
        if pas.get("onVisitCabinOrPlayTruthAddToken"):
            p["cabin_truth_token_cards"].append(c["id"])


def calc_final_cards_vp(p: Dict[str, Any]) -> int:
    vp_sum = 0
    all_played = p["in_play_greens"] + p["in_play_blues"] + p["settled_events"]
    for c in all_played:
        vp = c.get("vp") or {}
        c_vp = vp.get("fixed", 0)
        if vp.get("perBond"):
            b_vp = (p["bond"] // vp["perBond"]) * vp.get("multiplier", 1)
            c_vp += b_vp
        if vp.get("perSelfToken"):
            t_vp = (p["tokens"][c["id"]] // vp["perSelfToken"]) * vp.get("multiplier", 1)
            c_vp += t_vp
        if vp.get("perTag"):
            pt = vp["perTag"]
            c_vp += (p["tags"][pt["tag"]] // max(1, pt.get("per", 1))) * vp.get("multiplier", 1)
        max_c = vp.get("maxVp") or vp.get("maxTotal")
        if max_c is not None:
            c_vp = min(c_vp, max_c)
        vp_sum += c_vp
    return vp_sum


def simulate_match(mode: str, deck_cards: List[Dict[str, Any]], roles: List[Dict[str, Any]], talents: List[Dict[str, Any]], rng: random.Random, forced_roles: Optional[Tuple[int, int]] = None, solo_init_exp: int = 20) -> Dict[str, Any]:
    deck = list(deck_cards)
    rng.shuffle(deck)
    discard_pile: List[Dict[str, Any]] = []

    def draw_cards_fn(n: int) -> List[Dict[str, Any]]:
        nonlocal deck, discard_pile
        out = []
        for _ in range(n):
            if not deck:
                if not discard_pile:
                    break
                deck = list(discard_pile)
                discard_pile = []
                rng.shuffle(deck)
            out.append(deck.pop())
        return out

    n_players = 1 if mode == "solo" else 2
    if forced_roles and mode == "pvp":
        chosen_roles = [roles[forced_roles[0]], roles[forced_roles[1]]]
    else:
        chosen_roles = rng.sample(roles, n_players)

    tal_pool = list(talents)
    rng.shuffle(tal_pool)

    tracks = {"route": 0, "chaos": 0, "authority": 0}
    chaos_claimed: Set[int] = set()
    map_owners: Dict[str, int] = {}
    cursors = {k: 1 for k in PANELS}
    seat_owners: Dict[str, Set[int]] = {k: set() for k in PANELS}

    players = []
    for i in range(n_players):
        t_cands = tal_pool[i * 4:(i + 1) * 4]
        picked_t = t_cands[:2]
        init_e = solo_init_exp if mode == "solo" else GLOBAL_CONST["initial_exp_value"]
        p = init_sim_player(chosen_roles[i], picked_t, init_e)
        # 处理天赋版图与抽牌效果
        for tal in picked_t:
            teff = tal.get("effect") or {}
            if teff.get("drawCards"):
                p["hand"].extend(draw_cards_fn(teff["drawCards"]))
            if teff.get("advanceAuthority") and tracks["authority"] < 7:
                tracks["authority"] += 1
                p["exp"] += 1
            if teff.get("lightOuterMapNodes") or teff.get("lightMapNodes"):
                light_one_adjacent_node(p, i, map_owners, tracks, draw_cards_fn, allow_inner_penalty=False)
            if teff.get("freeRelationCategory") == "person_except_ye" or tal["id"] == "T11":
                for pk in ["yangdai", "nurse", "liulan"]:
                    if len(seat_owners[pk]) < PANELS[pk]["max_seats"]:
                        seat_owners[pk].add(i)
                        if pk == "yangdai":
                            p["attr"]["charm"] += 1
                        elif pk == "nurse":
                            p["attr"]["physique"] += 2
                        else:
                            p["attr"]["scheme"] += 1
                        break
            if teff.get("freeRelationCategory") == "place" or tal["id"] == "T12":
                seat_owners["sky_tree"].add(i)
                p["attr"]["freedom"] += 1

        # 开局 10 张候选牌择优购买（全角色统一公平选牌策略）
        is_solo_flag = (mode == "solo")
        cands_10 = draw_cards_fn(10)
        cands_10.sort(key=lambda c: score_card_for_ai(c, p, 1, 10 if is_solo_flag else 9, is_solo_flag, tracks), reverse=True)
        max_buy = min(5, (p["res"]["stamina"] - 14) // 3)
        max_buy = max(3, max_buy)
        for idx_c, c in enumerate(cands_10):
            if idx_c < max_buy and p["res"]["stamina"] >= 3 and score_card_for_ai(c, p, 1, 10 if is_solo_flag else 9, is_solo_flag, tracks) > 0:
                p["res"]["stamina"] -= 3
                p["hand"].append(c)
            else:
                discard_pile.append(c)
        players.append(p)

    ms_claimed = 0
    awards_funded: List[str] = []
    yangdai_loop_detected = 0
    madness_deadlock_detected = 0
    max_days = GLOBAL_CONST["solo_max_days"] if mode == "solo" else 15

    for day in range(1, max_days + 1):
        first_p = 0 if mode == "solo" else ((day - 1) % 2)
        order = [0] if mode == "solo" else [first_p, 1 - first_p]
        is_solo_flag = (mode == "solo")

        if day >= 2:
            for p in players:
                m_cands = draw_cards_fn(4)
                m_cands.sort(key=lambda c: score_card_for_ai(c, p, day, 10 if is_solo_flag else 9, is_solo_flag, tracks), reverse=True)
                if is_solo_flag:
                    want = 2 if day <= 5 else (1 if day <= 8 else 0)
                else:
                    want = 3 if day <= 5 else (2 if day <= 7 else 1)
                bought_n = 0
                for c in m_cands:
                    sc = score_card_for_ai(c, p, day, 10 if is_solo_flag else 9, is_solo_flag, tracks)
                    min_sc = 2.5 if (is_solo_flag and day >= 6) else 0.5
                    if bought_n < want and len(p["hand"]) < 7 and p["res"]["stamina"] >= 9 and sc > min_sc:
                        p["res"]["stamina"] -= 3
                        p["hand"].append(c)
                        bought_n += 1
                    else:
                        discard_pile.append(c)

        visited_panels: Set[str] = set()
        auto_used = [0] * n_players
        role_used = [False] * n_players
        blues_used: List[Set[str]] = [set() for _ in range(n_players)]
        passed = [False] * n_players

        # 严格执行日间交替「满 2 动保留行动权，只做 1 动直接结束今日」
        safety_loops = 0
        while not all(passed) and safety_loops < 30:
            safety_loops += 1
            for p_idx in order:
                if passed[p_idx]:
                    continue
                p = players[p_idx]
                acts_this_turn = 0
                for _slot in range(2):
                    did_act = False
                    # 疯狂状态自救检测
                    if p["sanity"] == 0:
                        if p["res"]["stamina"] >= GLOBAL_CONST["std_meditate_cost"]:
                            p["res"]["stamina"] -= GLOBAL_CONST["std_meditate_cost"]
                            p["sanity"] += GLOBAL_CONST["std_meditate_sanity"]
                            did_act = True
                        else:
                            # 当日无力冥想则结束今日，检查次日是否仍卡死
                            break
                    else:
                        # 动作优先级 1：抢高收益外围自主行动
                        auto_lim = GLOBAL_CONST["daily_autonomy_limit"] + p["extra_auto"]
                        if auto_used[p_idx] < auto_lim:
                            best_pk = None
                            use_trust_talk = False
                            best_val = 3.2
                            for pk, pdef in PANELS.items():
                                if pk in visited_panels:
                                    continue
                                can_opp = p["res"]["opp"] >= 1
                                can_tru = (pdef["cat"] == "person" and p_idx in seat_owners[pk] and p["res"]["trust"] >= 3)
                                if not can_opp and not can_tru:
                                    continue
                                eff_cur = min(6, cursors[pk] + p["cursor_bonus"])
                                t_amt = pdef["track"][eff_cur]
                                if pk == "sky_tree":
                                    v = t_amt * (0.65 if p["sanity"] < 45 else 0.22)
                                elif pk == "wooden_cabin":
                                    v = 4.2 if discard_pile else 1.5
                                elif pk == "teacher_ye":
                                    v = t_amt * 3.8
                                else:
                                    v = t_amt * VAL[pdef["unit"]]
                                if p_idx in seat_owners[pk]:
                                    v += 1.8
                                cost_v = 2.0 if can_opp else (7.5 - p["trust_talk_sta"])
                                if v - cost_v > best_val - 2.0:
                                    best_val = v
                                    best_pk = pk
                                    use_trust_talk = (not can_opp) and can_tru
                            if best_pk:
                                visited_panels.add(best_pk)
                                auto_used[p_idx] += 1
                                trust_before = p["res"]["trust"]
                                if use_trust_talk:
                                    p["res"]["trust"] -= 3
                                    p["res"]["stamina"] += p["trust_talk_sta"]
                                else:
                                    p["res"]["opp"] -= 1
                                eff_cur = min(6, cursors[best_pk] + p["cursor_bonus"])
                                t_amt = PANELS[best_pk]["track"][eff_cur]
                                u_type = PANELS[best_pk]["unit"]
                                if u_type in ("stamina", "psy", "trust", "hazard"):
                                    p["res"][u_type] += t_amt
                                elif u_type == "sanity":
                                    p["sanity"] = min(100, p["sanity"] + t_amt)
                                elif u_type == "draw":
                                    p["hand"].extend(draw_cards_fn(t_amt))
                                elif u_type == "salvage" and discard_pile:
                                    k_pick = min(len(discard_pile), t_amt)
                                    picked_salv = discard_pile[-k_pick:]
                                    picked_salv.sort(key=lambda c: score_card_for_ai(c, p, day), reverse=True)
                                    best_c = picked_salv[0]
                                    discard_pile.remove(best_c)
                                    p["hand"].append(best_c)
                                    for cid in p["cabin_truth_token_cards"]:
                                        p["tokens"][cid] += 1
                                # 常驻奖励
                                for owner_i in seat_owners[best_pk]:
                                    op = players[owner_i]
                                    if best_pk == "nurse":
                                        op["res"]["stamina"] += 2
                                    elif best_pk == "kishimoto":
                                        op["res"]["psy"] += 1
                                    elif best_pk == "yangdai":
                                        op["res"]["trust"] += 1
                                    elif best_pk == "liulan":
                                        op["res"]["hazard"] += 1
                                    elif best_pk == "teacher_ye" and op["hand"]:
                                        op["hand"].extend(draw_cards_fn(1))
                                        op["hand"].sort(key=lambda c: score_card_for_ai(c, op, day))
                                        discard_pile.append(op["hand"].pop(0))
                                    elif best_pk == "sky_tree":
                                        op["sanity"] = min(100, op["sanity"] + 4)
                                    elif best_pk == "wooden_cabin":
                                        top1 = draw_cards_fn(1)
                                        if top1:
                                            if op["res"]["stamina"] >= 3 and score_card_for_ai(top1[0], op, day) > 1.0:
                                                op["res"]["stamina"] -= 3
                                                op["hand"].append(top1[0])
                                            else:
                                                discard_pile.append(top1[0])
                                for cid, pset, amt_tok in p["talk_token_triggers"]:
                                    if best_pk in pset:
                                        p["tokens"][cid] += amt_tok
                                if best_pk == "yangdai" and use_trust_talk and cursors["yangdai"] <= len(seat_owners["yangdai"]):
                                    if p["res"]["trust"] > trust_before:
                                        yangdai_loop_detected += 1
                                cursors[best_pk] = len(seat_owners[best_pk])
                                did_act = True

                        # 动作优先级 2：前中期打好关系或买地图
                        if not did_act and day <= 6:
                            for pk in ["teacher_ye", "yangdai", "nurse", "liulan", "kishimoto"]:
                                if p_idx in seat_owners[pk] or len(seat_owners[pk]) >= PANELS[pk]["max_seats"]:
                                    continue
                                req_t = max(1, PANELS[pk]["cost"] - p["rel_trust_disc"])
                                if pk == "teacher_ye" and tracks["authority"] >= 7:
                                    continue
                                if p["res"]["trust"] >= req_t:
                                    p["res"]["trust"] -= req_t
                                    seat_owners[pk].add(p_idx)
                                    if pk == "teacher_ye":
                                        tracks["authority"] += 1
                                        p["exp"] += 1
                                    elif pk == "yangdai":
                                        p["attr"]["charm"] += 1
                                    elif pk == "nurse":
                                        p["attr"]["physique"] += 2
                                    elif pk == "liulan":
                                        p["attr"]["scheme"] += 1
                                    elif pk == "kishimoto":
                                        p["attr"]["compute"] += 1
                                    cursors[pk] = max(cursors[pk], len(seat_owners[pk]))
                                    did_act = True
                                    break
                            if not did_act and p["res"]["clue"] >= 4 and day <= 4:
                                target_pl = "wooden_cabin" if p["role_id"] == "R01" else "sky_tree"
                                if p_idx not in seat_owners[target_pl] and len(seat_owners[target_pl]) < 2:
                                    p["res"]["clue"] -= 4
                                    seat_owners[target_pl].add(p_idx)
                                    if target_pl == "sky_tree":
                                        p["attr"]["freedom"] += 1
                                    else:
                                        p["tags"]["truth"] += 1
                                        if p["on_truth_clue"]:
                                            p["res"]["clue"] += p["on_truth_clue"]
                                    cursors[target_pl] = max(cursors[target_pl], len(seat_owners[target_pl]))
                                    did_act = True

                        # 动作优先级 3：激活角色主动（动态读取 activeAction / roleAction 异能消耗）与在场蓝牌主动
                        r_act = p["role_def"].get("activeAction") or p["role_def"].get("roleAction")
                        r_psy_cost = ((r_act or {}).get("resourcesSpend") or {}).get("psy", 2)
                        if not did_act and r_act and not role_used[p_idx] and p["res"]["psy"] >= r_psy_cost and (len(p["hand"]) <= 4 or p["res"]["psy"] >= r_psy_cost + 2) and day <= max_days - 1:
                            p["res"]["psy"] -= r_psy_cost
                            role_used[p_idx] = True
                            top2 = draw_cards_fn(2)
                            if top2:
                                top2.sort(key=lambda c: score_card_for_ai(c, p, day, 10 if is_solo_flag else 9, is_solo_flag, tracks), reverse=True)
                                p["hand"].append(top2[0])
                                for extra_c in top2[1:]:
                                    discard_pile.append(extra_c)
                            did_act = True

                        if not did_act:
                            for bc in p["in_play_blues"]:
                                bid = bc["id"]
                                if bid in blues_used[p_idx] or not bc.get("blueAction"):
                                    continue
                                ba = bc["blueAction"]
                                if ba.get("spendSelfTokens", 0) > p["tokens"][bid]:
                                    continue
                                if ba.get("sanitySpend", 0) >= p["sanity"]:
                                    continue
                                can_sp = all(p["res"][rk] >= rv for rk, rv in (ba.get("resourcesSpend") or {}).items())
                                if not can_sp:
                                    continue
                                if ba.get("spendHazardRange"):
                                    hr = ba["spendHazardRange"]
                                    if p["res"]["hazard"] < hr["min"] or (tracks["chaos"] < 9 and p["res"]["hazard"] < 6):
                                        continue
                                    use_h = min(hr["max"], p["res"]["hazard"])
                                    p["res"]["hazard"] -= use_h
                                    p["res"]["stamina"] += use_h * hr.get("staminaPerHazard", 2)
                                    if use_h >= hr.get("bonusDrawThreshold", 6):
                                        p["hand"].extend(draw_cards_fn(1))
                                    blues_used[p_idx].add(bid)
                                    did_act = True
                                    break
                                # 常规蓝牌主动
                                for rk, rv in (ba.get("resourcesSpend") or {}).items():
                                    p["res"][rk] -= rv
                                if ba.get("spendSelfTokens"):
                                    p["tokens"][bid] -= ba["spendSelfTokens"]
                                if ba.get("addSelfTokens"):
                                    p["tokens"][bid] += ba["addSelfTokens"]
                                if ba.get("sanitySpend"):
                                    p["sanity"] -= ba["sanitySpend"]
                                    if p["on_san_lost_sta"]:
                                        p["res"]["stamina"] += p["on_san_lost_sta"]
                                if ba.get("sanityGain"):
                                    p["sanity"] = min(100, p["sanity"] + ba["sanityGain"])
                                if ba.get("bondGain"):
                                    p["bond"] = min(100, p["bond"] + ba["bondGain"])
                                for rk, rv in (ba.get("resourcesGain") or {}).items():
                                    p["res"][rk] += rv
                                if ba.get("chooseOneGain"):
                                    p["res"]["psy"] += 2
                                if ba.get("drawCards"):
                                    p["hand"].extend(draw_cards_fn(ba["drawCards"]))
                                if ba.get("lookTopPickFree") or ba.get("lookTopPickOne"):
                                    top2 = draw_cards_fn(2)
                                    if top2:
                                        top2.sort(key=lambda c: score_card_for_ai(c, p, day), reverse=True)
                                        p["hand"].append(top2[0])
                                        for extra_c in top2[1:]:
                                            discard_pile.append(extra_c)
                                blues_used[p_idx].add(bid)
                                did_act = True
                                break

                        # 动作优先级 4：打出高性价比手牌（单人模式后半程若进度条缺口紧迫，优先保留体力推进进度条而非打纯分牌）
                        rem_total = (12 - tracks["route"]) + (9 - tracks["chaos"]) + (7 - tracks["authority"])
                        rem_days_left = max_days - day
                        solo_urgent = (mode == "solo" and rem_total > rem_days_left * 3 + 2)
                        if not did_act and p["hand"]:
                            playable = []
                            for c in p["hand"]:
                                if check_card_req(c, p, tracks, seat_owners, p_idx):
                                    pay = can_afford_card(c, p)
                                    if pay is not None:
                                        imm_c = c.get("immediateEffect") or {}
                                        advances_any = bool(imm_c.get("advanceAuthority") or imm_c.get("advanceChaos") or imm_c.get("lightMapNodes") or imm_c.get("lightOuterMapNodes"))
                                        if solo_urgent and not advances_any and day >= 6 and pay[0] >= 8:
                                            continue
                                        sc = score_card_for_ai(c, p, day, 10 if is_solo_flag else 9, is_solo_flag, tracks)
                                        if sc > (1.5 if mode == "solo" and day >= 7 else -0.5) or advances_any or (mode == "pvp" and day >= 7 and c.get("vp")):
                                            playable.append((sc, c, pay))
                            if playable:
                                playable.sort(key=lambda x: x[0], reverse=True)
                                _, best_c, (pay_s, pay_p, pay_t) = playable[0]
                                p["res"]["stamina"] -= pay_s
                                p["res"]["psy"] -= pay_p
                                p["res"]["trust"] -= pay_t
                                p["hand"].remove(best_c)
                                apply_card_play(best_c, p, p_idx, map_owners, tracks, chaos_claimed, draw_cards_fn)
                                did_act = True

                        # 动作优先级 5：消耗线索推路线、消耗隐患推混乱
                        if not did_act and p["res"]["clue"] >= 4 and tracks["route"] < 12:
                            if light_one_adjacent_node(p, p_idx, map_owners, tracks, draw_cards_fn):
                                p["res"]["clue"] -= 4
                                did_act = True
                        if not did_act and p["res"]["hazard"] >= 4 and tracks["chaos"] < 9:
                            p["res"]["hazard"] -= 4
                            advance_chaos_step(p, tracks, chaos_claimed)
                            did_act = True

                        # 动作优先级 6：抢里程碑与开启奖项（单人模式仅在越狱进度充裕时才分出体力锁里程碑/开奖项！）
                        rem_total = (12 - tracks["route"]) + (9 - tracks["chaos"]) + (7 - tracks["authority"])
                        solo_safe_for_vp = (mode == "pvp") or (rem_total == 0) or (day >= 8 and p["res"]["stamina"] >= rem_total * 16 + 10)
                        if not did_act and ms_claimed < 3 and p["res"]["stamina"] >= 8 and solo_safe_for_vp:
                            total_seats = sum(1 for pk in PANELS if p_idx in seat_owners[pk])
                            in_play_n = len(p["in_play_greens"]) + len(p["in_play_blues"])
                            sub_stock = p["res"]["psy"] + p["res"]["trust"] + p["res"]["clue"] + p["res"]["hazard"]
                            if len(p["lit_nodes"]) >= 3 or p["tags"]["truth"] >= 3 or total_seats >= 3 or in_play_n >= 6 or p["bond"] >= 55 or p["sanity"] >= 85 or sub_stock >= 8 or p["exp"] >= 26:
                                p["res"]["stamina"] -= 8
                                p["ms_vp"] += 4
                                ms_claimed += 1
                                did_act = True
                        if not did_act and len(awards_funded) < 3 and day >= 6 and solo_safe_for_vp and p["res"]["stamina"] >= GLOBAL_CONST["award_costs"][len(awards_funded)] + 6:
                            aw_cost = GLOBAL_CONST["award_costs"][len(awards_funded)]
                            cand_metrics = ["truth", "bond", "events", "attrs", "inner"]
                            pick_m = cand_metrics[len(awards_funded) % len(cand_metrics)]
                            p["res"]["stamina"] -= aw_cost
                            awards_funded.append(pick_m)
                            did_act = True

                        # 动作优先级 7：公共标准行动推进进度条（单人模式从第4天起富余体力即稳步补短板）
                        rem_total = (12 - tracks["route"]) + (9 - tracks["chaos"]) + (7 - tracks["authority"])
                        should_push_std = (mode == "solo" and (day >= 5 or p["res"]["stamina"] >= 20)) or (mode == "pvp" and (rem_total <= 5 or day >= 7 or p["role_id"] == "R03"))
                        if not did_act and should_push_std and rem_total > 0:
                            coop_c = GLOBAL_CONST["std_cooperate_cost"]
                            sab_c = max(1, GLOBAL_CONST["std_sabotage_cost"] - p["std_disc"]["sabotage"])
                            scout_c = max(1, GLOBAL_CONST["std_scout_cost"] - p["std_disc"]["scout_route"])
                            # 优先补缺口最大的进度条，且中环/中枢未解锁前优先升权限到3/5避免扣理智!
                            need_auth_unlock = (tracks["route"] >= 5 and tracks["authority"] < 3) or (tracks["route"] >= 10 and tracks["authority"] < 5)
                            if (need_auth_unlock or (7 - tracks["authority"]) >= max(12 - tracks["route"], 9 - tracks["chaos"])) and tracks["authority"] < 7 and p["res"]["stamina"] >= coop_c:
                                p["res"]["stamina"] -= coop_c
                                tracks["authority"] += 1
                                p["exp"] += 1
                                did_act = True
                            elif tracks["chaos"] < 9 and p["res"]["stamina"] >= sab_c and (9 - tracks["chaos"] >= 12 - tracks["route"] or tracks["chaos"] == 7):
                                p["res"]["stamina"] -= sab_c
                                advance_chaos_step(p, tracks, chaos_claimed)
                                did_act = True
                            elif tracks["route"] < 12 and p["res"]["stamina"] >= scout_c:
                                if light_one_adjacent_node(p, p_idx, map_owners, tracks, draw_cards_fn):
                                    p["res"]["stamina"] -= scout_c
                                    did_act = True
                            elif tracks["authority"] < 7 and p["res"]["stamina"] >= coop_c:
                                p["res"]["stamina"] -= coop_c
                                tracks["authority"] += 1
                                p["exp"] += 1
                                did_act = True
                            elif tracks["chaos"] < 9 and p["res"]["stamina"] >= sab_c:
                                p["res"]["stamina"] -= sab_c
                                advance_chaos_step(p, tracks, chaos_claimed)
                                did_act = True

                        # 单人前2天若缺自由(0点)且有富余体力，点1次【卖萌】开启外围循环
                        if not did_act and mode == "solo" and day <= 2 and p["attr"]["freedom"] == 0 and p["res"]["stamina"] >= 15:
                            p["res"]["stamina"] -= GLOBAL_CONST["std_act_cute_cost"]
                            p["attr"]["freedom"] += 1
                            did_act = True

                        # 单人最后两天舍弃无用牌凑钱冲线
                        if not did_act and mode == "solo" and day >= max_days - 1 and rem_total > 0 and p["hand"]:
                            p["hand"].sort(key=lambda c: score_card_for_ai(c, p, day, 10, True, tracks))
                            discard_pile.append(p["hand"].pop(0))
                            p["res"]["stamina"] += 1
                            did_act = True

                    if did_act:
                        acts_this_turn += 1
                    else:
                        break
                if acts_this_turn < 2:
                    passed[p_idx] = True

        # 夜间检查是否三轨全满
        if tracks["route"] >= 12 and tracks["chaos"] >= 9 and tracks["authority"] >= 7:
            # 结算奖项
            aw_vp = [0] * n_players
            for m_name in awards_funded:
                vals = []
                for pi, pl in enumerate(players):
                    if m_name == "truth":
                        vals.append((pl["tags"]["truth"], 5))
                    elif m_name == "bond":
                        vals.append((pl["bond"], 75))
                    elif m_name == "events":
                        vals.append((len(pl["settled_events"]), 4))
                    elif m_name == "attrs":
                        vals.append((sum(pl["attr"].values()), 10))
                    else:
                        vals.append((pl["inner_lit"], 4))
                if mode == "solo":
                    if vals[0][0] >= vals[0][1]:
                        aw_vp[0] += 4
                else:
                    v0, v1 = vals[0][0], vals[1][0]
                    if v0 > v1:
                        aw_vp[0] += 4
                    elif v1 > v0:
                        aw_vp[1] += 4
                    elif v0 > 0:
                        aw_vp[0] += 2
                        aw_vp[1] += 2

            totals = []
            parts = []
            for pi, pl in enumerate(players):
                cvp = calc_final_cards_vp(pl)
                pub_vp = pl["ms_vp"] + aw_vp[pi]
                tot = pl["exp"] + pl["map_vp"] + cvp + pub_vp
                totals.append(tot)
                parts.append((pl["exp"], pl["map_vp"], cvp, pub_vp))
            return {
                "escaped": True,
                "day": day,
                "totals": totals,
                "parts": parts,
                "roles": [pl["role_id"] for pl in players],
                "yangdai_loops": yangdai_loop_detected,
                "deadlocks": madness_deadlock_detected,
            }

        # 未完赛则执行夜间三步
        for pl in players:
            for ns in pl["night_high_san"]:
                if pl["sanity"] >= ns.get("minSanity", 80):
                    pl["res"]["stamina"] += ns.get("staminaGain", 0)
                    pl["bond"] = min(100, pl["bond"] + ns.get("bondGain", 0))
            pl["sanity"] = min(100, pl["sanity"] + pl["res"]["opp"] * GLOBAL_CONST["idle_opp_to_sanity_rate"])
            pl["res"]["opp"] = 0
            pl["res"]["stamina"] += max(0, pl["exp"] + pl["attr"]["physique"])
            pl["res"]["psy"] += pl["attr"]["compute"]
            pl["res"]["trust"] += pl["attr"]["charm"]
            pl["res"]["clue"] += pl["attr"]["perception"]
            pl["res"]["hazard"] += pl["attr"]["scheme"]
            pl["res"]["opp"] = pl["attr"]["freedom"]
            if pl["sanity"] == 0 and pl["res"]["stamina"] < GLOBAL_CONST["std_meditate_cost"]:
                madness_deadlock_detected += 1
        for pk in cursors:
            if pk not in visited_panels:
                cursors[pk] = min(6, cursors[pk] + 1)

    return {
        "escaped": False,
        "day": max_days,
        "totals": [0] * n_players,
        "parts": [(0, 0, 0, 0)] * n_players,
        "roles": [pl["role_id"] for pl in players],
        "yangdai_loops": yangdai_loop_detected,
        "deadlocks": madness_deadlock_detected,
    }


def run_three_box_monte_carlo(pool: Dict[str, Any], n_solo: int = 1000, n_pvp: int = 2240):
    cards = pool["cards"]
    roles = pool["roles"]
    talents = pool["talents"]

    has_ext4 = any(c.get("storyEpisode") in {"S2-穹窿", "OLD-忘川", "EX-番外", "DRAFT-旧稿"} for c in cards)
    if has_ext4:
        box_configs = [
            ("base_only", "① 纯基础牌包"),
            ("base_s1", "② 基础+第一卷前六幕"),
            ("base_ext4", "③ 基础+四套外传旧稿"),
            ("full_all", "④ 全开大满贯总池"),
        ]
    else:
        box_configs = [
            ("base_only", "① 纯基础牌包"),
            ("base_s1", "② 基础+第一卷前六幕"),
        ]

    print(f"\n=== [模块 3] 典型牌盒配置下单人模式（PvE 10天限期）蒙特卡洛模拟 (N={n_solo}/组) ===")
    for b_key, b_title in box_configs:
        sub_deck = build_deck_subset(cards, b_key)
        for init_e, diff_label in [(20, "标准档(初始价值20)"), (18, "挑战档(初始价值18)")]:
            rng = random.Random(20261130 + len(sub_deck) * 17 + init_e)
            wins = 0
            vps = []
            days = []
            for _ in range(n_solo):
                res = simulate_match("solo", sub_deck, roles, talents, rng, solo_init_exp=init_e)
                if res["escaped"]:
                    wins += 1
                    vps.append(res["totals"][0])
                    days.append(res["day"])
            wr = wins / n_solo * 100
            if vps:
                sv = sorted(vps)
                p10, p50, p90 = sv[int(0.1 * len(sv))], sv[int(0.5 * len(sv))], sv[int(0.9 * len(sv))]
                print(f"  {b_title}({len(sub_deck):>3}张) | {diff_label} | 通关率: {wr:>5.1f}% | 均通关日: {statistics.mean(days):.2f} | 总分 P10/P50/P90: {p10}/{p50}/{p90}")

    print(f"\n=== [模块 4] 四种典型牌盒配置下双人对战（1v1 PvP）蒙特卡洛与 8 角色极差模拟 (N={n_pvp}/组) ===")
    all_pairs = [(i, j) for i in range(len(roles)) for j in range(len(roles)) if i != j]  # 8*7=56 种有序先后手角色对
    loops_per_pair = max(1, n_pvp // len(all_pairs))
    actual_n = loops_per_pair * len(all_pairs)

    for b_key, b_title in box_configs:
        sub_deck = build_deck_subset(cards, b_key)
        rng = random.Random(889900 + len(sub_deck) * 31)
        days = []
        p1_wins = 0
        p2_wins = 0
        ties = 0
        role_wins = collections.Counter()
        role_games = collections.Counter()
        role_scores = collections.defaultdict(list)
        sum_parts = [0.0, 0.0, 0.0, 0.0]
        total_loops = 0
        total_deadlocks = 0

        for _ in range(loops_per_pair):
            for r1_i, r2_i in all_pairs:
                res = simulate_match("pvp", sub_deck, roles, talents, rng, forced_roles=(r1_i, r2_i))
                days.append(res["day"])
                s0, s1 = res["totals"]
                r0, r1 = res["roles"]
                total_loops += res["yangdai_loops"]
                total_deadlocks += res["deadlocks"]

                role_games[r0] += 1
                role_games[r1] += 1
                role_scores[r0].append(s0)
                role_scores[r1].append(s1)

                if s0 > s1:
                    p1_wins += 1
                    role_wins[r0] += 1.0
                elif s1 > s0:
                    p2_wins += 1
                    role_wins[r1] += 1.0
                else:
                    ties += 1
                    role_wins[r0] += 0.5
                    role_wins[r1] += 0.5

                for pi in range(2):
                    for k_p in range(4):
                        sum_parts[k_p] += res["parts"][pi][k_p]

        avg_d = statistics.mean(days)
        med_d = statistics.median(days)
        in_8_9 = sum(1 for d in days if 8 <= d <= 9) / actual_n * 100
        in_7_9 = sum(1 for d in days if 7 <= d <= 9) / actual_n * 100
        d_dist = collections.Counter(days)
        p1_wr = p1_wins / actual_n * 100
        p2_wr = p2_wins / actual_n * 100
        tie_r = ties / actual_n * 100

        tot_vp_sum = sum(sum_parts)
        part_pcts = [x / tot_vp_sum * 100 for x in sum_parts]
        avg_score = tot_vp_sum / (2 * actual_n)

        role_wrs = {rid: role_wins[rid] / role_games[rid] * 100 for rid in role_games}
        role_avgs = {rid: statistics.mean(role_scores[rid]) for rid in role_scores}
        wr_spread = max(role_wrs.values()) - min(role_wrs.values())
        sc_spread = max(role_avgs.values()) - min(role_avgs.values())

        print(f"  [{b_title} ({len(sub_deck)}张, N={actual_n})]")
        print(f"    完赛天数: 均值={avg_d:.2f}天, 中位数={med_d:.1f}天 | 8~9天占比={in_8_9:.1f}% (7~9天={in_7_9:.1f}%) | 分布={dict(sorted(d_dist.items()))}")
        print(f"    先后手公平性: 一号位胜={p1_wr:.1f}% vs 二号位胜={p2_wr:.1f}% (平局={tie_r:.1f}%) | 场均总分={avg_score:.1f}")
        print(f"    得分构成占比: 实验价值={part_pcts[0]:.1f}% | 地图节点={part_pcts[1]:.1f}% | 卡牌得分={part_pcts[2]:.1f}% | 里程碑与奖项={part_pcts[3]:.1f}%")
        print(f"    安全监控: 【杨代】自循环次数={total_loops} | 0理智死档次数={total_deadlocks}")
        print(f"    8角色平衡度: 胜率极差={wr_spread:.1f}% ({min(role_wrs.values()):.1f}% ~ {max(role_wrs.values()):.1f}%), 场均分极差={sc_spread:.2f}分")
        for r in roles:
            rid = r["id"]
            print(f"      - {rid} {r['name']:<14}: 胜率={role_wrs[rid]:>5.1f}%, 场均分={role_avgs[rid]:>5.2f}")


if __name__ == "__main__":
    pool_data = load_card_pool()
    verify_structure_and_static_balance(pool_data)
    run_three_box_monte_carlo(pool_data)
