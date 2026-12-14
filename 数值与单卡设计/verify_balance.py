# -*- coding: utf-8 -*-
"""
白屋 235 卡牌库（v2.4.7）结构纯度合规与统一体力折算平衡性自动化校验脚本
直连实机唯一权威数据源 ../godot/data/game_data.json
"""
import json
import os
import sys

from card_text_synthesizer import validate_game_data_texts

HERE = os.path.dirname(os.path.abspath(__file__))
GAME_DATA_PATH = os.path.normpath(os.path.join(HERE, "..", "godot", "data", "game_data.json"))

S1_EPS = {"Episode-01", "Episode-02", "Episode-03", "Episode-04", "Episode-05", "Episode-06"}
EXP_EPS = {"S2-穹窿", "OLD-忘川", "EX-番外", "DRAFT-旧稿"}
AWARD_TRACKED_TAGS = {"bond", "truth", "sanity", "freedom", "item", "outside"}


def _pool_union_prob(tags, pool):
    tset = set(tags or [])
    if not tset or not pool:
        return 0.0
    return sum(1 for c in pool if set(c.get("tags") or []) & tset) / float(len(pool))


def _biased_play_prob(p0, gamma=1.55):
    if p0 <= 0.0:
        return 0.0
    return (gamma * p0) / (1.0 + (gamma - 1.0) * p0)


def _gate_horizon(card):
    """
    v2.4.7 平衡态双模组加权周期参数（加权总出牌 ~48 张/局）：
    返回: (nights, act_turns, rem_plays, entry_disc_credit, rem_lights)
    """
    req = card.get("requirements") or {}
    imm = card.get("immediateEffect") or {}
    tag_req = req.get("minTruth") or (req.get("minTag") or {}).get("count", 0) or 0
    high_san = req.get("minSanity", 0) if not imm.get("sanitySpend") else 0
    high_chaos = req.get("minChaos", 0)
    min_auth = req.get("minAuthority", 0)
    min_bond = req.get("minBond", 0)

    if tag_req >= 7 or min_bond >= 90:
        return 1.4, 2.1, 12.5, 2.4, 1.8
    if tag_req >= 6 or high_san >= 78 or high_chaos >= 7 or min_bond >= 75:
        return 1.7, 2.4, 15.0, 2.2, 2.3
    if tag_req >= 5 or high_san >= 75 or min_bond >= 50:
        return 2.3, 2.9, 19.5, 1.9, 3.2
    if tag_req >= 4 or high_san >= 72 or min_auth >= 3 or high_chaos >= 5 or min_bond >= 40:
        return 2.8, 3.2, 24.0, 1.6, 4.2
    if "maxBond" in req:
        return 3.2, 3.5, 27.0, 1.2, 4.8
    if tag_req >= 3 or req.get("minRoute", 0) >= 3 or req.get("minOwnLitNodes", 0) >= 3:
        return 3.5, 3.7, 29.0, 1.3, 5.2
    if (
        tag_req >= 2
        or high_san >= 70
        or min_auth >= 2
        or req.get("minPersonRelations", 0) >= 1
        or req.get("minOwnLitNodes", 0) >= 2
        or min_bond >= 25
    ):
        return 3.9, 4.0, 33.0, 1.0, 6.0
    return 4.6, 4.5, 38.0, 0.7, 7.2


def evaluate_card(card, ref_pool=None):
    if ref_pool is None:
        with open(GAME_DATA_PATH, "r", encoding="utf-8") as f:
            gd = json.load(f)
        ref_pool = [c for c in gd["cards"] if c["pack"] == "base" or c.get("storyEpisode") in S1_EPS]

    req = card.get("requirements") or {}
    imm = card.get("immediateEffect") or {}
    pas = card.get("passive") or {}
    act = card.get("blueAction") or {}
    red = card.get("tokenRedeem") or {}
    vp = card.get("vp") or {}

    nights, act_turns, rem_plays, entry_disc, rem_lights = _gate_horizon(card)

    psy_val, trust_val, opp_val, clue_val, hazard_val = 1.85, 2.75, 2.80, 2.70, 2.25
    draw_val, look_base, san_val, bond_gain_val, bond_lose_cost, vp_val = 4.70, 5.30, 0.55, 0.44, 0.22, 5.00
    res_price = {"stamina": 1.0, "psy": psy_val, "trust": trust_val, "opp": opp_val, "clue": clue_val, "hazard": hazard_val}

    raw_cost = float(card.get("cost", 0))
    eff_print_cost = max(0.0, raw_cost - (entry_disc * 0.60 if card.get("type") == "blue" and raw_cost >= 6 else 0.0))
    total_cost = 3.0 + eff_print_cost

    for rk_s, rv_s in (imm.get("resourcesSpend") or {}).items():
        if rv_s > 0:
            total_cost += rv_s * res_price.get(rk_s, 1.0)
    if imm.get("sanitySpend"):
        total_cost += imm["sanitySpend"] * san_val
    if imm.get("bondLose"):
        total_cost += min(4.2, imm["bondLose"] * bond_lose_cost)

    attr_night = {
        "physique": 1.0,
        "compute": psy_val,
        "charm": trust_val,
        "freedom": opp_val * 0.85,
        "perception": clue_val * 0.90,
        "scheme": hazard_val * 0.92,
    }
    for k, v in (imm.get("attributes") or {}).items():
        if v < 0:
            total_cost += abs(v) * attr_night.get(k, 1.0) * nights

    redeem_spt = float(red.get("staminaPerToken", 0))
    if vp.get("perSelfToken"):
        self_tok_val = max(redeem_spt, vp_val / float(vp["perSelfToken"]))
    elif redeem_spt > 0:
        self_tok_val = redeem_spt + 0.45
    else:
        self_tok_val = 2.35

    any_item_tok_val = 3.35

    out_val = 0.0
    for rk, rv in (imm.get("resourcesGain") or {}).items():
        if rv > 0:
            out_val += rv * res_price.get(rk, 1.0)
    if imm.get("sanityGain"):
        out_val += imm["sanityGain"] * san_val
    if imm.get("bondGain"):
        out_val += imm["bondGain"] * bond_gain_val
    if imm.get("drawCards"):
        out_val += imm["drawCards"] * draw_val
    if imm.get("lookTopPickOne"):
        out_val += look_base + max(0, imm["lookTopPickOne"] - 2) * 0.5
    if imm.get("salvageFromDiscard"):
        out_val += look_base + 0.2 * imm["salvageFromDiscard"]
    if imm.get("expValue"):
        out_val += imm["expValue"] * (1.0 * nights + vp_val)
    if imm.get("lightMapNodes"):
        out_val += imm["lightMapNodes"] * 13.5
    if imm.get("advanceAuthority"):
        out_val += imm["advanceAuthority"] * 12.0
    if imm.get("advanceChaos"):
        out_val += imm["advanceChaos"] * 10.2
    if imm.get("extraAutonomyLimit"):
        out_val += imm["extraAutonomyLimit"] * 10.5
    if imm.get("freeRelationCategory"):
        out_val += 14.0
    if imm.get("settleOwnAutonomyBonus"):
        out_val += 15.5
    if imm.get("burstResource"):
        br = imm["burstResource"]
        brk = br.get("resource", "hazard")
        est_u = 2.8 if brk == "opp" else 3.6
        total_cost += est_u * (res_price.get(brk, 2.25) * 0.72)
        out_val += est_u * br.get("staminaPerUnit", 4)

    pure_action_fuel = bool(
        card.get("hasItemTokens")
        and not card.get("isAutoDrawCounter")
        and not red
        and not vp.get("perSelfToken")
        and act.get("spendSelfTokens")
    )
    if imm.get("addSelfTokens") and not pure_action_fuel:
        if card.get("isAutoDrawCounter"):
            auto_k = pas.get("autoDrawPerTokens") or 2
            for tr0 in (pas.get("onPlayTagTriggers") or []):
                if tr0.get("autoDrawPerTokens"):
                    auto_k = tr0["autoDrawPerTokens"]
            if (pas.get("onLightMapNode") or {}).get("autoDrawPerTokens"):
                auto_k = pas["onLightMapNode"]["autoDrawPerTokens"]
            out_val += (imm["addSelfTokens"] / float(auto_k)) * draw_val
        else:
            out_val += imm["addSelfTokens"] * self_tok_val
    if imm.get("addAnyItemTokens"):
        out_val += imm["addAnyItemTokens"] * any_item_tok_val
    if imm.get("scaledGain"):
        sg = imm["scaledGain"]
        if sg.get("attribute"):
            attr_k = sg["attribute"]
            est_f = min(sg.get("maxFactor", 6), 4.5)
            out_val += est_f * sg.get("amount", 1) * attr_night.get(attr_k, 1.0) * nights
        else:
            target_r = sg.get("resource", "stamina")
            unit_p = san_val if target_r == "sanity" else (bond_gain_val if target_r == "bond" else res_price.get(target_r, 1.0))
            if sg.get("perOwnLitNodes") or sg.get("perSettledEvent"):
                est_f = min(sg.get("maxFactor", 8), 5.4)
            elif sg.get("perAllAutonomySeats"):
                est_f = min(sg.get("maxFactor", 8), 5.0)
            elif sg.get("perOwnAutonomySeats"):
                est_f = min(sg.get("maxFactor", 6), 4.2)
            elif sg.get("perTag"):
                est_f = min(sg.get("maxFactor", 8), 4.6)
            else:
                est_f = min(sg.get("maxFactor", 8), 3.6)
            out_val += est_f * sg.get("amount", 2) * unit_p * 0.80

    for k, v in (imm.get("attributes") or {}).items():
        if v > 0:
            out_val += v * attr_night.get(k, 1.0) * nights

    disc_eff = 0.72
    if pas.get("globalCardDiscount"):
        out_val += pas["globalCardDiscount"] * rem_plays * 0.76
    for tk, tv in (pas.get("tagDiscounts") or {}).items():
        pe = _biased_play_prob(_pool_union_prob([tk], ref_pool))
        out_val += tv * (rem_plays * pe) * disc_eff
    for item in (pas.get("anyTagDiscounts") or []):
        pe = _biased_play_prob(_pool_union_prob(item.get("tags") or [], ref_pool))
        out_val += item.get("amount", 2) * (rem_plays * pe) * disc_eff

    if pas.get("psyRateBonus"):
        out_val += (2.5 * nights) * pas["psyRateBonus"]
    if pas.get("trustRateBonus"):
        out_val += (2.4 * nights) * pas["trustRateBonus"]
    if pas.get("autonomyCursorBonus"):
        out_val += 2.6 * act_turns
    if pas.get("extraAutonomyLimit"):
        out_val += 2.4 * act_turns * pas["extraAutonomyLimit"]
    if pas.get("allowDuplicateAutonomySeat"):
        out_val += 7.0
    if pas.get("discardStaminaBonus"):
        out_val += 1.3 * act_turns * pas["discardStaminaBonus"]
    if pas.get("onTrustTalkReward"):
        tr_rw = pas["onTrustTalkReward"]
        unit_tr = sum(rv * res_price.get(rk, 1.0) for rk, rv in tr_rw.items() if rk in res_price)
        out_val += (0.95 * act_turns) * unit_tr
    if pas.get("onLightMapNode"):
        lm = pas["onLightMapNode"]
        ev_cnt = rem_lights + (1.2 if lm.get("includeOutside") else 0.0)
        auto_lm = lm.get("autoDrawPerTokens") or pas.get("autoDrawPerTokens") or 0
        if lm.get("addSelfTokens") and auto_lm:
            out_val += ev_cnt * (lm.get("staminaGain", 0) + (lm["addSelfTokens"] / float(auto_lm)) * draw_val)
        elif lm.get("addSelfTokens"):
            tok_w_lm = 0.0 if pure_action_fuel else self_tok_val
            out_val += ev_cnt * (lm.get("staminaGain", 0) + lm["addSelfTokens"] * tok_w_lm)
        else:
            out_val += ev_cnt * lm.get("staminaGain", 0)
    if pas.get("onAnyItemTokenGained"):
        ig = pas["onAnyItemTokenGained"]
        est_tok_events = 2.8 * act_turns
        out_val += est_tok_events * sum(rv * res_price.get(rk, 1.0) for rk, rv in ig.items() if rk in res_price)
    if pas.get("dailyFirstItemRedeemBonus"):
        out_val += (1.25 * act_turns) * pas["dailyFirstItemRedeemBonus"]
    if pas.get("onBuildAutonomySeat"):
        bs_p = pas["onBuildAutonomySeat"]
        bs_rg = bs_p.get("resourcesGain") or bs_p
        out_val += 3.0 * (sum(rv * res_price.get(rk, 1.0) for rk, rv in bs_rg.items() if rk in res_price) + bs_p.get("drawCards", 0) * draw_val)
    if pas.get("onPersonPanelTalk"):
        pt_p = pas["onPersonPanelTalk"].get("resourcesGain") or pas["onPersonPanelTalk"]
        out_val += (1.10 * act_turns) * sum(rv * res_price.get(rk, 1.0) for rk, rv in pt_p.items() if rk in res_price)
    if pas.get("onPersonPanelContact"):
        pc_p = pas["onPersonPanelContact"].get("resourcesGain") or pas["onPersonPanelContact"]
        out_val += (1.35 * act_turns) * sum(rv * res_price.get(rk, 1.0) for rk, rv in pc_p.items() if rk in res_price)
    if pas.get("nightHighSanityBonus"):
        nb = pas["nightHighSanityBonus"]
        out_val += (nb.get("staminaGain", 0) + nb.get("bondGain", 0) * bond_gain_val) * nights
    if pas.get("onPlayMinCostDraw"):
        min_c = (pas["onPlayMinCostDraw"] or {}).get("minBaseCost", 16)
        p_hi = sum(1 for c in ref_pool if c.get("cost", 0) >= min_c) / float(max(1, len(ref_pool)))
        pe_hi = _biased_play_prob(p_hi, 1.45)
        out_val += (rem_plays * pe_hi) * (pas["onPlayMinCostDraw"].get("drawCards", 1)) * draw_val

    trig_fuel_tokens = 0.0
    for tr in (pas.get("onPlayTagTriggers") or []):
        p0 = _pool_union_prob(tr.get("tags") or [], ref_pool)
        pe = _biased_play_prob(p0)
        hits = rem_plays * pe
        auto_k = tr.get("autoDrawPerTokens") or pas.get("autoDrawPerTokens") or 0
        if auto_k:
            loop_m = 1.0 / max(0.5, 1.0 - (0.78 * p0) / float(auto_k))
            tot_hits = hits * loop_m
            draws = (tot_hits * tr.get("addSelfTokens", 1)) / float(auto_k)
            out_val += draws * draw_val
        elif tr.get("addSelfTokens"):
            if pure_action_fuel:
                trig_fuel_tokens += hits * tr["addSelfTokens"]
            else:
                out_val += hits * tr["addSelfTokens"] * self_tok_val
        if tr.get("autoChargeItemToken"):
            out_val += hits * tr["autoChargeItemToken"] * any_item_tok_val * 0.85
        if tr.get("sanityGain"):
            out_val += hits * tr["sanityGain"] * san_val * 0.72
        if tr.get("reward"):
            rw = tr["reward"]
            unit_rw = (
                rw.get("stamina", 0)
                + rw.get("bond", 0) * bond_gain_val
                + rw.get("sanity", 0) * san_val * 0.72
                + rw.get("clue", 0) * clue_val
                + rw.get("hazard", 0) * hazard_val
                + rw.get("psy", 0) * psy_val
                + rw.get("trust", 0) * trust_val
                + rw.get("opp", 0) * opp_val
            )
            hits_for_rw = hits
            if auto_k:
                loop_m = 1.0 / max(0.5, 1.0 - (0.78 * p0) / float(auto_k))
                hits_for_rw = hits * loop_m
            out_val += hits_for_rw * unit_rw

    if pas.get("addSelfTokenOnVisitPanels") and not pure_action_fuel:
        out_val += (1.10 * act_turns) * self_tok_val

    if act:
        if act.get("burstResource"):
            out_val += 10.5
        else:
            spend = sum(rv * res_price.get(rk, 1.0) for rk, rv in (act.get("resourcesSpend") or {}).items())
            if act.get("sanitySpend"):
                spend += act["sanitySpend"] * san_val
            if act.get("bondLose"):
                spend += min(2.2, act["bondLose"] * bond_lose_cost)
            if act.get("spendSelfTokens") and not pure_action_fuel:
                spend += act["spendSelfTokens"] * max(1.8, redeem_spt)

            def sub_g(ef, is_branch=False):
                g = sum(rv * res_price.get(rk, 1.0) for rk, rv in (ef.get("resourcesGain") or {}).items())
                if is_branch:
                    g -= sum(rv * res_price.get(rk, 1.0) for rk, rv in (ef.get("resourcesSpend") or {}).items())
                    if ef.get("sanitySpend"):
                        g -= ef["sanitySpend"] * san_val
                    if ef.get("spendSelfTokens"):
                        g -= ef["spendSelfTokens"] * max(1.8, redeem_spt)
                if ef.get("sanityGain"):
                    g += ef["sanityGain"] * san_val
                if ef.get("bondGain"):
                    g += ef["bondGain"] * bond_gain_val
                if ef.get("drawCards"):
                    g += ef["drawCards"] * draw_val
                if ef.get("lookTopPickOne"):
                    g += look_base + max(0, ef["lookTopPickOne"] - 2) * 0.5
                if ef.get("advanceAuthority"):
                    g += ef["advanceAuthority"] * 12.0
                if ef.get("advanceChaos"):
                    g += ef["advanceChaos"] * 10.2
                if ef.get("lightMapNodes"):
                    g += ef["lightMapNodes"] * 13.5
                if ef.get("addSelfTokens"):
                    g += ef["addSelfTokens"] * self_tok_val
                if ef.get("addAnyItemTokens"):
                    g += ef["addAnyItemTokens"] * any_item_tok_val
                if ef.get("scaledGain"):
                    sg_a = ef["scaledGain"]
                    est_fa = min(sg_a.get("maxFactor", 6), 3.8)
                    g += est_fa * sg_a.get("amount", 2) * res_price.get(sg_a.get("resource", "stamina"), 1.0)
                return g

            gain = sub_g(act, False)
            if act.get("chooseOne"):
                gain = max(sub_g(ch.get("effect") or {}, True) for ch in act["chooseOne"]) + 0.45
            eff_act_turns = act_turns
            if pure_action_fuel:
                tok_supply = (
                    imm.get("addSelfTokens", 0)
                    + trig_fuel_tokens
                    + (1.20 * act_turns if pas.get("addSelfTokenOnVisitPanels") else 0.0)
                    + (rem_lights if (pas.get("onLightMapNode") or {}).get("addSelfTokens") else 0.0)
                )
                eff_act_turns = min(act_turns, (tok_supply / float(act["spendSelfTokens"])) * 0.88)
            elif spend >= 5.0:
                eff_act_turns = min(act_turns, 2.2)
            out_val += max(0.0, gain - spend) * eff_act_turns

    tags = card.get("tags") or []
    vp_pts = vp.get("fixed", 0)
    if vp.get("perTag"):
        pt = vp["perTag"]
        pt_tag = pt.get("tag") if isinstance(pt, dict) else pt
        div = (pt.get("per", 2) if isinstance(pt, dict) else vp.get("multiplier", 2)) or 2
        self_same_cnt = sum(1 for t in tags if t == pt_tag) if card.get("type") != "red" else 0
        base_other = 8 if pt_tag in {"trust", "sanity", "clue", "freedom"} else 10
        nc = base_other + self_same_cnt
        vp_pts += (nc // div) * vp.get("multiplier", 1)
    if vp.get("perBond"):
        est_bond = 86 if (req.get("minBond", 0) >= 45 or (req.get("minTag") or {}).get("count", 0) >= 4) else 60
        vp_pts += (est_bond // vp["perBond"]) * vp.get("multiplier", 1)
    if vp.get("perSanity"):
        vp_pts += (84 // vp["perSanity"]) * vp.get("multiplier", 1)
    if vp.get("perSettledEvent"):
        vp_pts += (11 // vp["perSettledEvent"]) * vp.get("multiplier", 1)
    if vp.get("perAllAutonomySeats"):
        vp_pts += (8 // vp["perAllAutonomySeats"]) * vp.get("multiplier", 1)

    ext = 2.6 if (vp.get("perSelfToken") and card.get("hasItemTokens")) else 0.0
    out_val += vp_pts * vp_val + ((ext / vp["perSelfToken"]) * vp_val if vp.get("perSelfToken") else 0.0)

    if card.get("type") != "red":
        tag_freq = {}
        for t in tags:
            out_val += 1.3 if t == "truth" else 0.45
            tag_freq[t] = tag_freq.get(t, 0) + 1
        for t, k in tag_freq.items():
            if k >= 2:
                other_rate_sum = 0.0
                for oc in ref_pool:
                    if oc.get("id") == card.get("id"):
                        continue
                    ovp = oc.get("vp") or {}
                    opt = ovp.get("perTag")
                    if not opt:
                        continue
                    otag = opt.get("tag") if isinstance(opt, dict) else opt
                    if otag == t:
                        odiv = float((opt.get("per", 2) if isinstance(opt, dict) else ovp.get("multiplier", 2)) or 2)
                        omul = float(ovp.get("multiplier", 1))
                        other_rate_sum += omul / odiv
                expected_cross_vp = k * (0.42 * other_rate_sum)
                expected_award_vp = (k - 1) * (0.36 if t in AWARD_TRACKED_TAGS else 0.0)
                out_val += (expected_cross_vp + expected_award_vp) * vp_val
    if "psy" in tags or "trust" in tags:
        out_val += 0.35

    return total_cost, out_val, (out_val / total_cost if total_cost > 0 else 0.0)


def main():
    with open(GAME_DATA_PATH, "r", encoding="utf-8") as f:
        raw_txt = f.read()
    assert chr(59) not in raw_txt and chr(65307) not in raw_txt, "game_data.json 存在违规分号"
    gd = json.loads(raw_txt)
    validate_game_data_texts(gd, raw_txt)

    bc = gd["balanceConfig"]
    cards = gd["cards"]
    roles = gd["roles"]
    talents = gd["talents"]

    assert gd.get("version") == "2.4.7", f"版本号应为 2.4.7，实际为 {gd.get('version')}"
    assert len(cards) == 235, f"卡牌总数应为 235，实际为 {len(cards)}"
    assert len({c["id"] for c in cards}) == 235, "存在重复卡牌 ID"
    assert len({c["name"] for c in cards}) == 235, "存在重复卡牌名称"
    assert len({(c.get("memoryQuote") or "").strip() for c in cards}) == 235, "存在重复卡牌台词 memoryQuote"
    assert len(roles) == 8, f"角色总数应为 8，实际为 {len(roles)}"
    assert len(talents) == 14, f"天赋总数应为 14，实际为 {len(talents)}"
    assert bc["routeMax"] + bc["authorityMax"] + bc["chaosMax"] == 34, "三轨总格数应为 34"
    for bad_w in ("实扣", "扣除最多", "含多个对应标志"):
        assert bad_w not in raw_txt, f"game_data.json 存在违规生造词或程序黑话: {bad_w}"

    ms_by_id = {m["id"]: m for m in bc.get("milestones", [])}
    assert ms_by_id["ms_stock"]["targetValue"] == 20 and ms_by_id["ms_stock"].get("soloTargetValue") == 22, "ms_stock 目标阈值应为 20 / solo 22"
    sa = bc.get("standardActions", {})
    assert sa.get("cuddleStaminaCost") == 12 and sa.get("cuddleBondGain") == 10, "标准行动贴贴参数应为 12 体力 / +10 羁绊"

    base_cards = [c for c in cards if c["pack"] == "base"]
    assert len(base_cards) == 105, f"基础包应为 105 张，实际为 {len(base_cards)}"

    expected_s1_counts = {
        "Episode-01": 15,
        "Episode-02": 15,
        "Episode-03": 15,
        "Episode-04": 15,
        "Episode-05": 15,
        "Episode-06": 15,
    }
    for ep, exp_cnt in expected_s1_counts.items():
        ep_cards = [c for c in cards if c.get("storyEpisode") == ep]
        assert len(ep_cards) == exp_cnt, f"{ep} 应为 {exp_cnt} 张，实际为 {len(ep_cards)}"
    for ep in EXP_EPS:
        ep_cards = [c for c in cards if c.get("storyEpisode") == ep]
        assert len(ep_cards) == 10, f"{ep} 应为 10 张，实际为 {len(ep_cards)}"

    allowed_starter_pairs = {
        ("physique", "stamina"),
        ("compute", "psy"),
        ("charm", "trust"),
        ("freedom", "opp"),
        ("perception", "clue"),
        ("scheme", "hazard"),
    }

    mech_sigs = {}
    max_bond_codes = set()
    for c in cards:
        tags = c.get("tags") or []
        code = c["code"]
        req = c.get("requirements") or {}
        imm = c.get("immediateEffect") or {}
        pas = c.get("passive") or {}
        act = c.get("blueAction") or {}
        red = c.get("tokenRedeem") or {}
        rg = imm.get("resourcesGain") or {}

        assert not imm.get("bondSpend") and not act.get("bondSpend"), f"{code} 残留已废除的 bondSpend"
        assert not ("minSanity" in req and req["minSanity"] < 70), f"{code} 残留程序员式伪理智前置条件 {req}"
        if "maxBond" in req:
            assert c["type"] == "red", f"{code} 非红牌不可携带 maxBond 低羁绊锁"
            max_bond_codes.add(code)

        sig_k = json.dumps({"req": req, "imm": imm, "pas": pas, "act": act, "red": red}, sort_keys=True, ensure_ascii=False)
        assert sig_k not in mech_sigs, f"{code} 与 {mech_sigs[sig_k]} 发生机械克隆"
        mech_sigs[sig_k] = code

        assert (c.get("memoryQuote") or "").strip() != "", f"{code} 缺少故事短句 memoryQuote"
        assert not ("psy" in tags and "trust" in tags), f"{code} 存在异能与信任双抵扣冲突"
        if c["type"] == "red":
            assert "event" in tags, f"{code} 红牌缺少事件标志"
            assert "truth" not in tags, f"{code} 红牌违规携带真相标志"
        else:
            assert "event" not in tags, f"{code} 非红牌违规携带事件标志"

        sta_g = rg.get("stamina", 0)
        assert not (1 <= sta_g <= 3), f"{code} 存在违规的 {sta_g} 点碎体力找零"
        act_sta = (act.get("resourcesGain") or {}).get("stamina", 0)
        assert not (1 <= act_sta <= 2), f"{code} 蓝牌每日行动存在 {act_sta} 点碎体力找零"
        if "psy" in tags:
            assert rg.get("psy", 0) == 0, f"{code} 异能抵扣牌存在异能库存空转"
        if "trust" in tags:
            assert rg.get("trust", 0) == 0, f"{code} 信任抵扣牌存在信任度库存空转"

        pos_attrs = [k for k, v in (imm.get("attributes") or {}).items() if v > 0]
        pos_res = [k for k, v in rg.items() if v > 0]
        pos_clauses = (
            len(pos_attrs)
            + len(pos_res)
            + sum(
                1
                for k in (
                    "sanityGain",
                    "bondGain",
                    "drawCards",
                    "lookTopPickOne",
                    "salvageFromDiscard",
                    "expValue",
                    "lightMapNodes",
                    "advanceAuthority",
                    "advanceChaos",
                    "extraAutonomyLimit",
                    "freeRelationCategory",
                    "settleOwnAutonomyBonus",
                    "addAnyItemTokens",
                    "scaledGain",
                    "burstResource",
                )
                if imm.get(k)
            )
        )
        has_cost = bool(
            imm.get("sanitySpend")
            or imm.get("bondLose")
            or imm.get("resourcesSpend")
            or any(v < 0 for v in (imm.get("attributes") or {}).values())
        )
        if has_cost:
            assert pos_clauses == 1, f"{code} 显式代价牌正向产出未聚焦单一维度 ({pos_clauses})"
        if c["type"] == "blue":
            assert pos_clauses == 0, f"{code} 蓝牌进场违规携带非标记杂糅收益 ({pos_clauses})"
            pas_clean = {k: v for k, v in pas.items() if v and k != "autoDrawPerTokens"}
            assert len(pas_clean) <= 1, f"{code} 蓝牌违规混合多套常驻被动 ({list(pas_clean.keys())})"
            disc_keys = {"tagDiscounts", "anyTagDiscounts", "globalCardDiscount", "psyRateBonus", "trustRateBonus"}
            if set(pas_clean.keys()) & disc_keys:
                assert not act and not red, f"{code} 减费或汇率蓝牌违规混入主动行动或兑现"
        elif len(pos_attrs) == 1 and len(pos_res) == 1 and pos_clauses == 2:
            assert (pos_attrs[0], pos_res[0]) in allowed_starter_pairs, f"{code} 存在跨轴属性资源杂糅"

    assert max_bond_codes == {"C190", "C211"}, f"maxBond 低羁绊红牌集合应为 C190 与 C211，实际为 {max_bond_codes}"

    s1_cards = [c for c in cards if c["pack"] == "base" or c.get("storyEpisode") in S1_EPS]
    ratios = [evaluate_card(c, s1_cards)[2] for c in cards]
    s1_ratios = [evaluate_card(c, s1_cards)[2] for c in s1_cards]

    print("=== 白屋 235 卡（v2.4.7）实机数据、结构纯度与平衡性核验通过 ===")
    print(f"数据源版本: {gd.get('version')} | 总卡数: {len(cards)} (基础 105 + 第一卷 90 + 扩展 40)")
    print(f"全局三轨: 路线 {bc['routeMax']} + 权限 {bc['authorityMax']} + 混乱 {bc['chaosMax']} = 34 格")
    print(f"第一卷标准池 (195张) ROI: min={min(s1_ratios):.2f}x | mean={sum(s1_ratios)/len(s1_ratios):.2f}x | max={max(s1_ratios):.2f}x")
    print(f"全牌池 (235张)       ROI: min={min(ratios):.2f}x | mean={sum(ratios)/len(ratios):.2f}x | max={max(ratios):.2f}x")

    if "--no-sync" not in sys.argv:
        sync_script = os.path.join(HERE, "sync_workbench_live.py")
        if os.path.exists(sync_script):
            import subprocess
            subprocess.run([sys.executable, sync_script, "--once"], check=True)


if __name__ == "__main__":
    main()
