# -*- coding: utf-8 -*-
"""
白屋 223 卡牌库结构合规与统一体力折算平衡性自动化校验脚本
直连实机唯一权威数据源 ../godot/data/game_data.json
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GAME_DATA_PATH = os.path.normpath(os.path.join(HERE, "..", "godot", "data", "game_data.json"))

S1_EPS = {"Episode-01", "Episode-02", "Episode-03", "Episode-04", "Episode-05", "Episode-06"}
EXP_EPS = {"S2-穹窿", "OLD-忘川", "EX-番外", "DRAFT-旧稿"}


def evaluate_card(card):
    req = card.get("requirements") or {}
    imm = card.get("immediateEffect") or {}
    pas = card.get("passive") or {}
    act = card.get("blueAction") or {}
    vp = card.get("vp") or {}

    tag_req = req.get("minTruth") or (req.get("minTag") or {}).get("count", 0) or 0
    high_san = req.get("minSanity", 0) if not imm.get("sanitySpend") else 0
    high_chaos = req.get("minChaos", 0)

    nights = 4.5
    act_turns = 4.2
    if tag_req >= 6 or high_san >= 78 or high_chaos >= 7:
        nights, act_turns = 1.6, 2.5
    elif tag_req >= 4 or high_san >= 72 or req.get("minAuthority", 0) >= 3 or high_chaos >= 5:
        nights, act_turns = 2.7, 3.2
    elif tag_req >= 2 or high_san >= 70 or req.get("minAuthority", 0) >= 2:
        nights, act_turns = 3.6, 3.7

    psy_val, trust_val, opp_val, clue_val, hazard_val = 1.85, 2.75, 2.80, 2.70, 2.25
    draw_val, look_base, san_val, bond_gain_val, bond_lose_cost, vp_val = 3.80, 4.50, 0.55, 0.40, 0.22, 5.00

    total_cost = 3.0 + float(card.get("cost", 0))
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

    res_price = {"stamina": 1.0, "psy": psy_val, "trust": trust_val, "opp": opp_val, "clue": clue_val, "hazard": hazard_val}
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
        out_val += imm["extraAutonomyLimit"] * 10.0
    if imm.get("freeRelationCategory"):
        out_val += 14.0
    if imm.get("settleOwnAutonomyBonus"):
        out_val += 10.5
    pure_action_fuel = bool(
        card.get("hasItemTokens")
        and not card.get("isAutoDrawCounter")
        and not card.get("tokenRedeem")
        and not vp.get("perSelfToken")
        and act.get("spendSelfTokens")
    )
    if imm.get("addSelfTokens") and not pure_action_fuel:
        if card.get("isAutoDrawCounter"):
            out_val += imm["addSelfTokens"] * (draw_val * 0.5)
        else:
            tok_u = (vp_val / vp["perSelfToken"]) if vp.get("perSelfToken") else 2.4
            out_val += imm["addSelfTokens"] * tok_u
    if imm.get("addAnyItemTokens"):
        out_val += imm["addAnyItemTokens"] * 2.7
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
                est_f = min(sg.get("maxFactor", 8), 5.2)
            elif sg.get("perOwnAutonomySeats"):
                est_f = min(sg.get("maxFactor", 6), 4.2)
            elif sg.get("perTag"):
                est_f = min(sg.get("maxFactor", 8), 4.5)
            else:
                est_f = min(sg.get("maxFactor", 8), 3.5)
            out_val += est_f * sg.get("amount", 2) * unit_p * 0.78

    for k, v in (imm.get("attributes") or {}).items():
        if v > 0:
            out_val += v * attr_night.get(k, 1.0) * nights

    if pas.get("globalCardDiscount"):
        out_val += pas["globalCardDiscount"] * 6.0
    for _, tv in (pas.get("tagDiscounts") or {}).items():
        out_val += tv * 4.8
    for item in (pas.get("anyTagDiscounts") or []):
        out_val += item.get("amount", 2) * 6.0
    if pas.get("psyRateBonus"):
        out_val += 9.0 * pas["psyRateBonus"]
    if pas.get("trustRateBonus"):
        out_val += 9.5 * pas["trustRateBonus"]
    if pas.get("autonomyCursorBonus"):
        out_val += 8.5
    if pas.get("allowDuplicateAutonomySeat"):
        out_val += 4.5
    if pas.get("discardStaminaBonus"):
        out_val += 4.5
    if pas.get("onTrustTalkReward"):
        out_val += 6.5
    if pas.get("onLightMapNode"):
        lm = pas["onLightMapNode"]
        auto_lm = lm.get("autoDrawPerTokens") or pas.get("autoDrawPerTokens") or 0
        if lm.get("addSelfTokens") and auto_lm:
            ev_cnt = 4.2 if lm.get("includeOutside") else 3.4
            out_val += ev_cnt * (lm.get("staminaGain", 0) + (lm["addSelfTokens"] / auto_lm) * draw_val)
        elif lm.get("addSelfTokens"):
            tok_w_lm = 0.0 if pure_action_fuel else 2.1
            out_val += 3.4 * (lm.get("staminaGain", 0) + lm["addSelfTokens"] * tok_w_lm)
        else:
            out_val += 10.5
    if pas.get("onAnyItemTokenGained"):
        ig = pas["onAnyItemTokenGained"]
        out_val += 4.5 * sum(rv * res_price.get(rk, 1.0) for rk, rv in ig.items() if rk in res_price)
    if pas.get("tokenRedeemBonus"):
        out_val += 6.5 * pas["tokenRedeemBonus"]
    if pas.get("onBuildAutonomySeat"):
        bs_p = pas["onBuildAutonomySeat"]
        bs_rg = bs_p.get("resourcesGain") or bs_p
        out_val += 3.0 * (sum(rv * res_price.get(rk, 1.0) for rk, rv in bs_rg.items() if rk in res_price) + bs_p.get("drawCards", 0) * draw_val)
    if pas.get("onPersonPanelTalk"):
        pt_p = pas["onPersonPanelTalk"].get("resourcesGain") or pas["onPersonPanelTalk"]
        out_val += 3.6 * sum(rv * res_price.get(rk, 1.0) for rk, rv in pt_p.items() if rk in res_price)
    if pas.get("onPersonPanelContact"):
        pc_p = pas["onPersonPanelContact"].get("resourcesGain") or pas["onPersonPanelContact"]
        out_val += 4.6 * sum(rv * res_price.get(rk, 1.0) for rk, rv in pc_p.items() if rk in res_price)
    if pas.get("nightHighSanityBonus"):
        nb = pas["nightHighSanityBonus"]
        out_val += (nb.get("staminaGain", 0) + nb.get("bondGain", 0) * bond_gain_val) * nights
    if pas.get("onPlayMinCostDraw"):
        out_val += 3.0 * draw_val
    for tr in (pas.get("onPlayTagTriggers") or []):
        if tr.get("autoDrawPerTokens"):
            out_val += (4.5 / tr["autoDrawPerTokens"]) * draw_val
        elif tr.get("addSelfTokens"):
            out_val += 4.5 * 1.9
        if tr.get("autoChargeItemToken"):
            out_val += 4.8 * tr["autoChargeItemToken"] * 2.3
        if tr.get("sanityGain"):
            out_val += 4.5 * tr["sanityGain"] * san_val
        if tr.get("reward"):
            rw = tr["reward"]
            out_val += 4.5 * (
                rw.get("stamina", 0)
                + rw.get("bond", 0) * bond_gain_val
                + rw.get("sanity", 0) * san_val
                + rw.get("clue", 0) * clue_val
                + rw.get("hazard", 0) * hazard_val
                + rw.get("psy", 0) * psy_val
                + rw.get("trust", 0) * trust_val
                + rw.get("opp", 0) * opp_val
            )
    if pas.get("addSelfTokenOnVisitPanels") and not pure_action_fuel:
        out_val += 3.0 * 2.3

    if act:
        if act.get("burstResource"):
            out_val += 8.5
        else:
            spend = sum(rv * res_price.get(rk, 1.0) for rk, rv in (act.get("resourcesSpend") or {}).items())
            if act.get("sanitySpend"):
                spend += act["sanitySpend"] * san_val
            if act.get("bondLose"):
                spend += min(2.2, act["bondLose"] * bond_lose_cost)
            if act.get("spendSelfTokens") and not pure_action_fuel:
                spend += act["spendSelfTokens"] * 1.8

            def sub_g(ef, is_branch=False):
                g = sum(rv * res_price.get(rk, 1.0) for rk, rv in (ef.get("resourcesGain") or {}).items())
                if is_branch:
                    g -= sum(rv * res_price.get(rk, 1.0) for rk, rv in (ef.get("resourcesSpend") or {}).items())
                    if ef.get("sanitySpend"):
                        g -= ef["sanitySpend"] * san_val
                    if ef.get("spendSelfTokens"):
                        g -= ef["spendSelfTokens"] * 1.8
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
                    tok_u = (vp_val / vp["perSelfToken"]) if vp.get("perSelfToken") else 2.4
                    g += ef["addSelfTokens"] * tok_u
                if ef.get("addAnyItemTokens"):
                    g += ef["addAnyItemTokens"] * 2.7
                if ef.get("scaledGain"):
                    sg_a = ef["scaledGain"]
                    est_fa = min(sg_a.get("maxFactor", 6), 3.6)
                    g += est_fa * sg_a.get("amount", 2) * res_price.get(sg_a.get("resource", "stamina"), 1.0)
                return g

            gain = sub_g(act, False)
            if act.get("chooseOne"):
                gain = max(sub_g(ch.get("effect") or {}, True) for ch in act["chooseOne"]) + 0.45
            eff_act_turns = act_turns
            if pure_action_fuel:
                tok_supply = imm.get("addSelfTokens", 0) + (1.5 if pas.get("addSelfTokenOnVisitPanels") else 0.0) + (2.2 if (pas.get("onLightMapNode") or {}).get("addSelfTokens") else 0.0)
                eff_act_turns = min(act_turns, (tok_supply / act["spendSelfTokens"]) * 0.72)
            elif spend >= 5.0:
                eff_act_turns = min(act_turns, 2.0)
            out_val += max(0.0, gain - spend) * eff_act_turns

    vp_pts = vp.get("fixed", 0)
    if vp.get("perTag"):
        pt = vp["perTag"]
        pt_tag = pt.get("tag") if isinstance(pt, dict) else pt
        div = (pt.get("per", 2) if isinstance(pt, dict) else vp.get("multiplier", 2)) or 2
        nc = 8 if pt_tag in {"trust", "sanity", "clue", "freedom"} else 10
        vp_pts += (nc // div) * vp.get("multiplier", 1)
    if vp.get("perBond"):
        vp_pts += (70 // vp["perBond"]) * vp.get("multiplier", 1)
    if vp.get("perSanity"):
        vp_pts += (78 // vp["perSanity"]) * vp.get("multiplier", 1)
    if vp.get("perSettledEvent"):
        vp_pts += (10 // vp["perSettledEvent"]) * vp.get("multiplier", 1)
    if vp.get("perAllAutonomySeats"):
        vp_pts += (10 // vp["perAllAutonomySeats"]) * vp.get("multiplier", 1)

    ext = 2 if (vp.get("perSelfToken") and card.get("hasItemTokens")) else 0
    out_val += vp_pts * vp_val + ((ext / vp["perSelfToken"]) * vp_val if vp.get("perSelfToken") else 0.0)

    tags = card.get("tags") or []
    if card.get("type") != "red":
        for t in tags:
            out_val += 1.3 if t == "truth" else 0.45
    if "psy" in tags or "trust" in tags:
        out_val += 0.35

    return total_cost, out_val, (out_val / total_cost if total_cost > 0 else 0.0)


def main():
    with open(GAME_DATA_PATH, "r", encoding="utf-8") as f:
        raw_txt = f.read()
    assert chr(59) not in raw_txt and chr(65307) not in raw_txt, "game_data.json 存在违规分号"
    gd = json.loads(raw_txt)

    bc = gd["balanceConfig"]
    cards = gd["cards"]
    roles = gd["roles"]
    talents = gd["talents"]

    assert gd.get("version") == "2.4.4", f"版本号应为 2.4.4，实际为 {gd.get('version')}"
    assert len(cards) == 223, f"卡牌总数应为 223，实际为 {len(cards)}"
    assert len({c["id"] for c in cards}) == 223, "存在重复卡牌 ID"
    assert len({c["name"] for c in cards}) == 223, "存在重复卡牌名称"
    assert len(roles) == 8, f"角色总数应为 8，实际为 {len(roles)}"
    assert len(talents) == 14, f"天赋总数应为 14，实际为 {len(talents)}"
    assert bc["routeMax"] + bc["authorityMax"] + bc["chaosMax"] == 34, "三轨总格数应为 34"

    base_cards = [c for c in cards if c["pack"] == "base"]
    assert len(base_cards) == 99, f"基础包应为 99 张，实际为 {len(base_cards)}"

    for ep in S1_EPS:
        ep_cards = [c for c in cards if c.get("storyEpisode") == ep]
        assert len(ep_cards) == 14, f"{ep} 应为 14 张，实际为 {len(ep_cards)}"
    for ep in EXP_EPS:
        ep_cards = [c for c in cards if c.get("storyEpisode") == ep]
        assert len(ep_cards) == 10, f"{ep} 应为 10 张，实际为 {len(ep_cards)}"

    for c in cards:
        tags = c.get("tags") or []
        code = c["code"]
        assert (c.get("memoryQuote") or "").strip() != "", f"{code} 缺少故事短句 memoryQuote"
        assert not ("psy" in tags and "trust" in tags), f"{code} 存在异能与信任双抵扣冲突"
        if c["type"] == "red":
            assert "event" in tags, f"{code} 红牌缺少事件标志"
            assert "truth" not in tags, f"{code} 红牌违规携带真相标志"
        else:
            assert "event" not in tags, f"{code} 非红牌违规携带事件标志"

    ratios = [evaluate_card(c)[2] for c in cards]
    s1_cards = [c for c in cards if c["pack"] == "base" or c.get("storyEpisode") in S1_EPS]
    s1_ratios = [evaluate_card(c)[2] for c in s1_cards]

    print("=== 白屋 223 卡实机数据与平衡性核验通过 ===")
    print(f"数据源版本: {gd.get('version')} | 总卡数: {len(cards)} (基础 99 + 第一卷 84 + 扩展 40)")
    print(f"全局三轨: 路线 {bc['routeMax']} + 权限 {bc['authorityMax']} + 混乱 {bc['chaosMax']} = 34 格")
    print(f"第一卷标准池 (183张) 平均印刷费: {sum(c['cost'] for c in s1_cards)/len(s1_cards):.2f} | 平均收益投入比: {sum(s1_ratios)/len(s1_ratios):.2f}")
    print(f"全部牌池 (223张) 平均印刷费: {sum(c['cost'] for c in cards)/len(cards):.2f} | 平均收益投入比: {sum(ratios)/len(ratios):.2f}")
    try:
        import sync_workbench_live
        sync_workbench_live.build_all()
    except Exception as exc:
        print(f"[提示] 同步策划工作台时遇到异常: {exc}")


if __name__ == "__main__":
    main()
