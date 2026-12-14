# -*- coding: utf-8 -*-
"""
白屋卡牌、角色、天赋与院外坐标单一权威文案合成与一致性校验模块
数据源：../godot/data/game_data.json
约束：零分号、零生造词，统一采用《白屋总纲》正式术语与平实日常汉语
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_GAME_DATA_PATH = os.path.normpath(os.path.join(HERE, "..", "godot", "data", "game_data.json"))

SEMI_ASCII = chr(59)
SEMI_FULLWIDTH = chr(65307)
FORBIDDEN_WORDS = ("实扣", "扣除最多", "含多个对应标志")

DEPRECATED_SCHEMA_KEYS = {
    "bondSpend",
    "peekTop2Pick1Free",
    "peekTopBuyCount",
    "familiarWithPanelOrMinTag",
    "onPlayTagTrigger",
    "perAllSpendResource",
    "consumeAllResource",
    "bonusDrawAtLeast",
    "innerRingClueGain",
    "discardCardStaminaBonus",
    "discardHand",
    "autoDrawCards",
    "drawCardsOnThreshold",
    "tokenMultiplier",
    "tokenRedeemBonus",
}

STANDARD_ACTION_NAMES = {
    "scout_route": "侦查路线",
    "sabotage": "蓄意破坏",
    "cooperate": "配合实验",
    "meditate": "冥想",
    "act_cute": "卖萌",
    "cuddle": "贴贴",
    "discard_card": "舍弃",
}


def strip_leading_prefix(text, prefixes):
    s = str(text or "").strip()
    for p in prefixes:
        if s.startswith(p):
            s = s[len(p):].strip()
    return s


def _build_panel_name_map(autonomy_panels=None):
    out = {}
    for p in (autonomy_panels or []):
        if isinstance(p, dict) and p.get("id"):
            out[str(p["id"])] = str(p.get("name") or p["id"])
    return out


def synthesize_effect_parts(ef, labels, is_action=False, allow_legacy_snapshot=False):
    if not isinstance(ef, dict) or not ef:
        return []
    t_lab = (labels or {}).get("tags") or {}
    a_lab = (labels or {}).get("attributes") or {}
    r_lab = (labels or {}).get("resources") or {}
    parts = []

    if ef.get("burstResource"):
        br = ef["burstResource"]
        rnm = r_lab.get(br.get("resource", "hazard"), "隐患")
        bmin = br.get("min", 1)
        bmax = br.get("max", 99)
        spu = br.get("staminaPerUnit", 4)
        if bmax >= 50:
            s_br = f"消耗至少 {bmin} 点{rnm}，每点换 {spu} 体力"
        else:
            s_br = f"消耗 {bmin} 至 {bmax} 点{rnm}，每点换 {spu} 体力"
        if allow_legacy_snapshot and br.get("bonusDrawAtLeast"):
            s_br += f"，满 {br['bonusDrawAtLeast']} 点额外摸 1 张牌"
        parts.append(s_br)
        return parts

    if is_action:
        sps = []
        for rk, rv in (ef.get("resourcesSpend") or {}).items():
            if rv > 0:
                sps.append(f"消耗 {rv} {r_lab.get(rk, rk)}")
        if ef.get("sanitySpend"):
            sps.append(f"消耗 {ef['sanitySpend']} 理智")
        if ef.get("bondLose"):
            sps.append(f"扣减 {ef['bondLose']} 羁绊")
        if ef.get("spendSelfTokens"):
            sps.append(f"移去本牌 {ef['spendSelfTokens']} 枚专属标记")
        if sps:
            parts.append("，".join(sps))
    else:
        for rk, rv in (ef.get("resourcesSpend") or {}).items():
            if rv > 0:
                parts.append(f"消耗 {rv} {r_lab.get(rk, rk)}")
        if ef.get("sanitySpend"):
            parts.append(f"消耗 {ef['sanitySpend']} 理智")
        if ef.get("bondLose"):
            parts.append(f"扣减 {ef['bondLose']} 羁绊")

    for ak, av in (ef.get("attributes") or {}).items():
        if av > 0:
            parts.append(f"提升 {av} {a_lab.get(ak, ak)}属性")
        elif av < 0:
            parts.append(f"降低 {abs(av)} {a_lab.get(ak, ak)}属性")

    for rk, rv in (ef.get("resourcesGain") or {}).items():
        if rv > 0:
            parts.append(f"获得 {rv} {r_lab.get(rk, rk)}")

    if ef.get("sanityGain"):
        parts.append(f"回复 {ef['sanityGain']} 理智")
    if ef.get("bondGain"):
        parts.append(f"提升 {ef['bondGain']} 羁绊")
    if ef.get("expValue"):
        parts.append(f"提升 {ef['expValue']} 实验价值")
    if ef.get("advanceAuthority"):
        parts.append(f"提升 {ef['advanceAuthority']} 格权限")
    if ef.get("advanceChaos"):
        parts.append(f"推进 {ef['advanceChaos']} 格混乱")
    if ef.get("lightMapNodes"):
        parts.append(f"免费点亮 {ef['lightMapNodes']} 处相邻地图节点")
    if ef.get("lightOuterMapNodes"):
        parts.append(f"免费点亮 {ef['lightOuterMapNodes']} 处外环相邻地图节点")
    if ef.get("drawCards"):
        parts.append(f"摸 {ef['drawCards']} 张牌")
    if ef.get("drawThenDiscard"):
        n_dtd = ef["drawThenDiscard"]
        parts.append(f"摸 {n_dtd} 张牌后弃 {n_dtd} 张手牌")
    if ef.get("lookTopPickOne"):
        parts.append(f"看牌堆顶 {ef['lookTopPickOne']} 张，选 1 张免费拿进手牌")
    if ef.get("salvageFromDiscard"):
        parts.append(f"从弃牌堆查看 {ef['salvageFromDiscard']} 张并选 1 张拿回手牌")
    if ef.get("peekTopBuyOrDiscard"):
        parts.append("看牌堆顶 1 张，可花 3 体力买进手牌或弃置")
    if ef.get("extraAutonomyLimit"):
        parts.append(f"每日自主行动次数上限 +{ef['extraAutonomyLimit']}")
    if ef.get("freeRelationCategory"):
        fc = ef["freeRelationCategory"]
        if fc == "person_except_ye":
            parts.append("免费与除叶老师外的任一话事人打好关系")
        elif fc == "person":
            parts.append("免费与任一话事人打好关系")
        elif fc == "place":
            parts.append("免费在任一特殊地点放置 1 枚常驻标记")
        else:
            parts.append("免费放置 1 枚外围常驻标记")
    if ef.get("settleOwnAutonomyBonus"):
        parts.append("立即结算一次名下全部外围常驻收获")
    if ef.get("addSelfTokens"):
        parts.append(f"在本牌放 {ef['addSelfTokens']} 枚专属标记")
    if ef.get("addAnyItemTokens"):
        parts.append(f"任选场上 1 张可放标记的物品牌放 {ef['addAnyItemTokens']} 枚标记")

    if ef.get("scaledGain"):
        sg = ef["scaledGain"]
        cap = f"，最多计 {sg['maxFactor']} 项" if sg.get("maxFactor") else ""
        fd = "每满足 1 项"
        if sg.get("perTag"):
            fd = f"在场每有 1 枚{t_lab.get(sg['perTag'], sg['perTag'])}标志"
        elif sg.get("perOwnLitNodes"):
            fd = "每点亮 1 处院内或院外节点" if sg.get("includeOutside", True) else "每点亮 1 处院内节点"
        elif sg.get("perSettledEvent"):
            fd = "每有 1 张已结算事件牌"
        elif sg.get("perAllAutonomySeats"):
            fd = "全场每有 1 枚外围常驻标记"
        elif sg.get("perOwnAutonomySeats"):
            fd = "名下每有 1 枚外围常驻标记"
        elif allow_legacy_snapshot and (sg.get("consumeAllResource") or sg.get("perAllSpendResource")):
            rk0 = sg.get("consumeAllResource") or sg.get("perAllSpendResource")
            fd = f"消耗当前全部{r_lab.get(rk0, rk0)}，每消耗 1 点"

        if sg.get("attribute"):
            parts.append(f"{fd}提升 {sg.get('amount', 1)} {a_lab.get(sg['attribute'], sg['attribute'])}属性{cap}")
        else:
            res_k = sg.get("resource", "stamina")
            if res_k == "sanity":
                tr = "理智"
            elif res_k == "bond":
                tr = "羁绊"
            else:
                tr = r_lab.get(res_k, "体力")
            parts.append(f"{fd}获得 {sg.get('amount', 2)} {tr}{cap}")

    return parts


def synthesize_requirements_text(req, imm, labels):
    if not isinstance(req, dict) or not req:
        return ""
    t_lab = (labels or {}).get("tags") or {}
    r_lab = (labels or {}).get("resources") or {}
    imm = imm or {}
    parts = []

    if req.get("minTruth"):
        parts.append(f"需要至少 {req['minTruth']} 枚真相标志")
    if req.get("minTag"):
        mt = req["minTag"]
        parts.append(f"需要至少 {mt['count']} 枚{t_lab.get(mt['tag'], mt['tag'])}标志")
    if req.get("minSanity") and not (imm.get("sanitySpend") and req["minSanity"] <= imm["sanitySpend"]):
        parts.append(f"需要当前理智达到 {req['minSanity']}")
    if "maxSanity" in req:
        parts.append(f"需要当前理智不超过 {req['maxSanity']}")
    if req.get("minBond"):
        parts.append(f"需要当前羁绊达到 {req['minBond']}")
    if "maxBond" in req:
        parts.append(f"需要当前羁绊不超过 {req['maxBond']}")
    if req.get("minAuthority"):
        parts.append(f"需要全局权限达到 {req['minAuthority']}")
    if "maxAuthority" in req:
        parts.append(f"需要全局权限不超过 {req['maxAuthority']}")
    if req.get("minChaos"):
        parts.append(f"需要全局混乱达到 {req['minChaos']}")
    if "maxChaos" in req:
        parts.append(f"需要全局混乱不超过 {req['maxChaos']}")
    if req.get("minRoute"):
        parts.append(f"需要路线总进度达到 {req['minRoute']}")
    if req.get("minOwnLitNodes"):
        parts.append(f"需要本人已点亮至少 {req['minOwnLitNodes']} 处地图节点")
    if req.get("minPersonRelations"):
        parts.append(f"需要已与至少 {req['minPersonRelations']} 名话事人打好关系")
    if req.get("minResource"):
        mr = req["minResource"]
        if isinstance(mr, dict) and "resource" in mr:
            r_key = str(mr["resource"])
            r_cnt = int(mr.get("count", 1))
            parts.append(f"需要拥有至少 {r_cnt} {r_lab.get(r_key, r_key)}")
        elif isinstance(mr, dict):
            for rk, rv in mr.items():
                parts.append(f"需要拥有至少 {rv} {r_lab.get(rk, rk)}")

    return "，".join(parts)


def synthesize_passive_body(pas, labels, autonomy_panels=None, allow_legacy_snapshot=False):
    if not isinstance(pas, dict) or not pas:
        return ""
    t_lab = (labels or {}).get("tags") or {}
    r_lab = (labels or {}).get("resources") or {}
    panel_name_map = _build_panel_name_map(autonomy_panels)
    parts = []

    if pas.get("globalCardDiscount"):
        parts.append(f"打所有牌少花 {pas['globalCardDiscount']} 体力")
    for tk, tv in (pas.get("tagDiscounts") or {}).items():
        if tv:
            parts.append(f"打{t_lab.get(tk, tk)}牌少花 {tv} 体力")
    for it in (pas.get("anyTagDiscounts") or []):
        tns = "或".join(t_lab.get(t, t) for t in (it.get("tags") or []))
        if tns and it.get("amount"):
            parts.append(f"打含{tns}标志的牌少花 {it['amount']} 体力")
    if pas.get("psyRateBonus"):
        parts.append(f"打异能牌时每点异能多抵 {pas['psyRateBonus']} 体力")
    if pas.get("trustRateBonus"):
        parts.append(f"打信任牌时每点信任度多抵 {pas['trustRateBonus']} 体力")
    if pas.get("autonomyCursorBonus"):
        parts.append(f"访问外围面板时游标右移 {pas['autonomyCursorBonus']} 格结算")
    if pas.get("allowDuplicateAutonomySeat"):
        parts.append("允许在同一外围面板放置第 2 枚己方常驻标记")
    if pas.get("discardStaminaBonus"):
        parts.append(f"执行舍弃时每张手牌额外获得 {pas['discardStaminaBonus']} 体力")
    if pas.get("extraAutonomyLimit"):
        parts.append(f"每日自主行动次数上限 +{pas['extraAutonomyLimit']}")
    if pas.get("buildRelationTrustDiscount"):
        parts.append(f"与话事人打好关系少花 {pas['buildRelationTrustDiscount']} 信任度")
    if pas.get("standardActionDiscounts"):
        for sk, sv in pas["standardActionDiscounts"].items():
            parts.append(f"标准行动{STANDARD_ACTION_NAMES.get(sk, sk)}少花 {sv} 体力")
    if pas.get("onSanityLostGainStamina"):
        parts.append(f"每次行动因效果或越权扣理智时，得 {pas['onSanityLostGainStamina']} 体力")
    if pas.get("onSchemeOrAdvanceChaosGainHazard"):
        parts.append(f"打出筹谋牌或推进混乱时，得 {pas['onSchemeOrAdvanceChaosGainHazard']} 隐患")
    if pas.get("onGainBonusTagTrigger"):
        gt = pas["onGainBonusTagTrigger"]
        rw = "，".join(f"得 {v} {r_lab.get(k, k)}" for k, v in (gt.get("reward") or {}).items())
        parts.append(f"获得常驻{t_lab.get(gt.get('tag', ''), gt.get('tag', ''))}标志时，{rw}")
    if pas.get("onTrustTalkReward"):
        rw = "，".join(f"获得 {v} {r_lab.get(k, k)}" for k, v in pas["onTrustTalkReward"].items())
        parts.append(f"花信任度与话事人交谈时，{rw}")
    if pas.get("onLightMapNode"):
        lm = pas["onLightMapNode"]
        sub = []
        if lm.get("staminaGain"):
            sub.append(f"获得 {lm['staminaGain']} 体力")
        if allow_legacy_snapshot and lm.get("innerRingClueGain"):
            sub.append(f"点亮中环或中枢额外获得 {lm['innerRingClueGain']} 线索")
        auto_n = lm.get("autoDrawPerTokens") or pas.get("autoDrawPerTokens") or 0
        if lm.get("addSelfTokens") and auto_n:
            sub.append(f"在本牌放 {lm['addSelfTokens']} 枚专属标记，满 {auto_n} 枚时自动移去并摸 1 张牌")
        elif lm.get("addSelfTokens"):
            sub.append(f"在本牌放 {lm['addSelfTokens']} 枚专属标记")
        pfx = "每当你点亮地图节点或探明院外坐标时" if lm.get("includeOutside") else "每当你点亮地图节点时"
        parts.append(f"{pfx}，{'，'.join(sub)}")
    if pas.get("onAnyItemTokenGained"):
        rw = "，".join(f"获得 {v} {r_lab.get(k, k)}" for k, v in pas["onAnyItemTokenGained"].items())
        parts.append(f"每当任意在场物品牌获得标记时，{rw}")
    if pas.get("dailyFirstItemRedeemBonus"):
        parts.append(f"每张物品牌每天首次移去标记兑现体力时，额外获得 {pas['dailyFirstItemRedeemBonus']} 体力")
    elif allow_legacy_snapshot and pas.get("tokenRedeemBonus"):
        parts.append(f"所有物品牌移去标记兑现体力时，每枚额外获得 {pas['tokenRedeemBonus']} 体力")

    def _fmt_hook(pfx, spec):
        rg = spec.get("resourcesGain") or spec
        s = []
        for k, v in rg.items():
            if k in r_lab and v > 0:
                s.append(f"获得 {v} {r_lab[k]}")
        if spec.get("drawCards"):
            s.append(f"摸 {spec['drawCards']} 张牌")
        if spec.get("addSelfTokens"):
            s.append(f"在本牌放 {spec['addSelfTokens']} 枚专属标记")
        if s:
            parts.append(f"{pfx}，{'，'.join(s)}")

    if pas.get("onBuildAutonomySeat"):
        _fmt_hook("每当你放置外围常驻标记时", pas["onBuildAutonomySeat"])
    if pas.get("onPersonPanelTalk"):
        _fmt_hook("每当你与话事人交谈时", pas["onPersonPanelTalk"])
    if pas.get("onPersonPanelContact"):
        _fmt_hook("每当你与话事人建立关系或交谈时", pas["onPersonPanelContact"])

    if pas.get("nightHighSanityBonus"):
        nb = pas["nightHighSanityBonus"]
        s = []
        if nb.get("staminaGain"):
            s.append(f"{nb['staminaGain']} 体力")
        if nb.get("bondGain"):
            s.append(f"{nb['bondGain']} 羁绊")
        parts.append(f"夜间理智达到 {nb.get('minSanity', 75)} 时，每晚获得 {'与'.join(s)}")
    if pas.get("onPlayMinCostDraw"):
        mcd = pas["onPlayMinCostDraw"]
        parts.append(f"每当你打出原价不低于 {mcd['minBaseCost']} 费的牌时，摸 {mcd['drawCards']} 张牌")
    for tr in (pas.get("onPlayTagTriggers") or []):
        other_word = "" if tr.get("includeSelf") else "其他"
        t_names = "或".join(t_lab.get(t, t) for t in (tr.get("tags") or []))
        effs = []
        for rk, rv in (tr.get("reward") or {}).items():
            nm = "羁绊" if rk == "bond" else ("理智" if rk == "sanity" else r_lab.get(rk, rk))
            effs.append(f"获得 {rv} {nm}")
        if tr.get("sanityGain"):
            effs.append(f"回复 {tr['sanityGain']} 理智")
        if tr.get("bondGain"):
            effs.append(f"提升 {tr['bondGain']} 羁绊")
        if tr.get("drawCards"):
            effs.append(f"摸 {tr['drawCards']} 张牌")
        if tr.get("autoChargeItemToken"):
            effs.append(f"为标记最少的在场物品牌放 {tr['autoChargeItemToken']} 枚标记")
        auto_n = tr.get("autoDrawPerTokens") or pas.get("autoDrawPerTokens") or 0
        if tr.get("addSelfTokens") and auto_n:
            effs.append(f"在本牌放 {tr['addSelfTokens']} 枚专属标记，满 {auto_n} 枚时自动移去并摸 1 张牌")
        elif tr.get("addSelfTokens"):
            effs.append(f"在本牌放 {tr['addSelfTokens']} 枚专属标记")
        parts.append(f"每当你打出{other_word}含{t_names}标志的牌时，{'，'.join(effs)}")
    if pas.get("addSelfTokenOnVisitPanels"):
        ap = pas["addSelfTokenOnVisitPanels"]
        p_ids = ap.get("panelIds") or []
        p_names = "或".join(panel_name_map.get(pid, pid) for pid in p_ids) or "关联外围面板"
        parts.append(f"访问{p_names}时，在本牌放 {ap.get('amount', 1)} 枚专属标记")

    return "，".join(parts)


def synthesize_blue_action_text(act, labels, allow_legacy_snapshot=False):
    if not isinstance(act, dict) or not act:
        return ""
    if act.get("burstResource"):
        return "，".join(synthesize_effect_parts(act, labels, is_action=True, allow_legacy_snapshot=allow_legacy_snapshot))
    if act.get("chooseOne"):
        base_spends = synthesize_effect_parts(
            {
                "resourcesSpend": act.get("resourcesSpend"),
                "sanitySpend": act.get("sanitySpend"),
                "bondLose": act.get("bondLose"),
                "spendSelfTokens": act.get("spendSelfTokens"),
            },
            labels,
            is_action=True,
            allow_legacy_snapshot=allow_legacy_snapshot,
        )
        branches = []
        for ch in act["chooseOne"]:
            b_eff = ch.get("effect") if isinstance(ch, dict) else {}
            b_txt = "，".join(synthesize_effect_parts(b_eff or {}, labels, is_action=True, allow_legacy_snapshot=allow_legacy_snapshot))
            if not b_txt and isinstance(ch, dict):
                b_txt = str(ch.get("label") or "")
            if b_txt:
                branches.append(b_txt)
        branch_str = "，或".join(branches)
        if base_spends:
            return f"{'，'.join(base_spends)}，择一：{branch_str}"
        return f"择一：{branch_str}"
    return "，".join(synthesize_effect_parts(act, labels, is_action=True, allow_legacy_snapshot=allow_legacy_snapshot))


def synthesize_redeem_text(red):
    if isinstance(red, dict) and red.get("minTokens"):
        return f"满 {red['minTokens']} 枚标记可移去全部标记，每枚换 {red['staminaPerToken']} 体力"
    return ""


def synthesize_vp_text(vp, labels):
    if not isinstance(vp, dict) or not vp:
        return ""
    t_lab = (labels or {}).get("tags") or {}
    parts = []
    if vp.get("fixed"):
        parts.append(f"固定 {vp['fixed']} 点因果力")
    if vp.get("perTag"):
        pt = vp["perTag"]
        pt_tag = pt["tag"] if isinstance(pt, dict) else pt
        div = (pt.get("per", 1) if isinstance(pt, dict) else vp.get("multiplier", 2)) or 1
        mult = (pt.get("multiplier", vp.get("multiplier", 1)) if isinstance(pt, dict) else 1)
        if div == 1:
            parts.append(f"在场每有 1 枚{t_lab.get(pt_tag, pt_tag)}标志得 {mult} 点因果力")
        else:
            parts.append(f"在场每满 {div} 枚{t_lab.get(pt_tag, pt_tag)}标志得 {mult} 点因果力")
    if vp.get("perBond"):
        parts.append(f"最终羁绊每满 {vp['perBond']} 点得 {vp.get('multiplier', 1)} 点因果力")
    if vp.get("perSanity"):
        parts.append(f"最终理智每满 {vp['perSanity']} 点得 {vp.get('multiplier', 1)} 点因果力")
    if vp.get("perSettledEvent"):
        parts.append(f"每满 {vp['perSettledEvent']} 张已结算事件牌得 {vp.get('multiplier', 1)} 点因果力")
    if vp.get("perAllAutonomySeats"):
        parts.append(f"全场外围每满 {vp['perAllAutonomySeats']} 枚常驻标记得 {vp.get('multiplier', 1)} 点因果力")
    if vp.get("perSelfToken"):
        div_t = vp["perSelfToken"]
        if div_t == 1:
            parts.append(f"本牌每有 1 枚专属标记得 {vp.get('multiplier', 1)} 点因果力")
        else:
            parts.append(f"本牌每满 {div_t} 枚专属标记得 {vp.get('multiplier', 1)} 点因果力")
    return "，".join(parts)


def synthesize_card_ui_text(card, labels, autonomy_panels=None, allow_legacy_snapshot=False):
    req = (card or {}).get("requirements") or {}
    imm = (card or {}).get("immediateEffect") or {}
    pas = (card or {}).get("passive") or {}
    act = (card or {}).get("blueAction") or {}
    red = (card or {}).get("tokenRedeem") or {}
    vp = (card or {}).get("vp") or {}

    pas_body = synthesize_passive_body(pas, labels, autonomy_panels, allow_legacy_snapshot=allow_legacy_snapshot)
    return {
        "reqText": synthesize_requirements_text(req, imm, labels),
        "immediateText": "，".join(synthesize_effect_parts(imm, labels, is_action=False, allow_legacy_snapshot=allow_legacy_snapshot)),
        "blueActionText": synthesize_blue_action_text(act, labels, allow_legacy_snapshot=allow_legacy_snapshot),
        "passiveText": f"被动：{pas_body}" if pas_body else "",
        "vpText": synthesize_vp_text(vp, labels),
        "redeemText": synthesize_redeem_text(red),
    }


def synthesize_card_clean_ui(card, labels, autonomy_panels=None, allow_legacy_snapshot=False):
    ui = synthesize_card_ui_text(card, labels, autonomy_panels, allow_legacy_snapshot=allow_legacy_snapshot)
    return {
        "reqText": strip_leading_prefix(ui["reqText"], ("条件：",)),
        "immediateText": strip_leading_prefix(ui["immediateText"], ("打出：",)),
        "passiveText": strip_leading_prefix(ui["passiveText"], ("被动：",)),
        "actionText": strip_leading_prefix(ui["blueActionText"], ("行动：", "行动（每日1次）：")),
        "redeemText": strip_leading_prefix(ui["redeemText"], ("兑现：",)),
        "vpText": strip_leading_prefix(ui["vpText"], ("终局：",)),
    }


def synthesize_role_skill_text(role, labels, autonomy_panels=None):
    r_ui = (role or {}).get("uiText") or {}
    raw = strip_leading_prefix(r_ui.get("passiveText") or r_ui.get("actionText") or "", ("被动：", "行动："))
    if raw:
        return raw
    pas_body = synthesize_passive_body((role or {}).get("passive") or {}, labels, autonomy_panels)
    if pas_body:
        return pas_body
    return synthesize_blue_action_text((role or {}).get("activeAction") or {}, labels)


def synthesize_talent_effect_text(talent, labels):
    t_ui = (talent or {}).get("uiText") or {}
    if t_ui.get("effectText"):
        return str(t_ui["effectText"]).strip()
    return "，".join(synthesize_effect_parts((talent or {}).get("effect") or {}, labels, is_action=False))


def synthesize_outside_node_reward_text(node, labels):
    vp_part = [f"+{int((node or {}).get('vp', 0))} 因果力"]
    eff_parts = synthesize_effect_parts((node or {}).get("reward") or {}, labels, is_action=False)
    return " · ".join(vp_part + eff_parts)


def _find_deprecated_keys(obj, path=""):
    hits = []
    if isinstance(obj, dict):
        for k, v in obj.items():
            cur = f"{path}.{k}" if path else str(k)
            if k in DEPRECATED_SCHEMA_KEYS:
                hits.append(cur)
            hits.extend(_find_deprecated_keys(v, cur))
    elif isinstance(obj, list):
        for idx, item in enumerate(obj):
            hits.extend(_find_deprecated_keys(item, f"{path}[{idx}]"))
    return hits


def validate_game_data_texts(gd, raw_txt=None):
    if raw_txt is not None:
        assert SEMI_ASCII not in raw_txt and SEMI_FULLWIDTH not in raw_txt, "game_data.json 存在违规分号"
        for bad_w in FORBIDDEN_WORDS:
            assert bad_w not in raw_txt, f"game_data.json 存在违规生造词或程序黑话: {bad_w}"

    dep_hits = _find_deprecated_keys(gd)
    assert not dep_hits, f"game_data.json 残留已废弃旧机制字段: {dep_hits[:10]}"

    labels = gd.get("labels") or {}
    panels = (gd.get("balanceConfig") or {}).get("autonomyPanels") or []
    cards = gd.get("cards") or []
    bare_eng_pat = re.compile(r"[A-Za-z_]{2,}")

    for c in cards:
        code = c.get("code", c.get("id", "?"))
        ut = c.get("uiText")
        assert isinstance(ut, dict), f"{code} 缺少 uiText 字典"
        non_empty_vals = [str(v).strip() for v in ut.values() if str(v).strip()]
        assert non_empty_vals, f"{code} 的 uiText 全部为空"

        expected = synthesize_card_ui_text(c, labels, panels, allow_legacy_snapshot=False)
        for field_k, exp_val in expected.items():
            act_val = str(ut.get(field_k, "")).strip()
            assert SEMI_ASCII not in act_val and SEMI_FULLWIDTH not in act_val, f"{code}.uiText.{field_k} 含违规分号"
            for bad_w in FORBIDDEN_WORDS:
                assert bad_w not in act_val, f"{code}.uiText.{field_k} 含禁用词 {bad_w}"
            assert not bare_eng_pat.search(act_val), f"{code}.uiText.{field_k} 残留未翻译英文字段: {act_val}"
            assert act_val == exp_val, (
                f"{code} ({c.get('name', '')}) uiText.{field_k} 与结构化字段不一致:\n"
                f"  实际: {act_val}\n"
                f"  期望: {exp_val}"
            )

    for r in (gd.get("roles") or []):
        rcode = r.get("code", "?")
        rut = r.get("uiText") or {}
        has_r_txt = any(str(v).strip() for v in rut.values())
        assert has_r_txt, f"角色 {rcode} 的 uiText 为空"
        for k, v in rut.items():
            sv = str(v)
            assert SEMI_ASCII not in sv and SEMI_FULLWIDTH not in sv, f"角色 {rcode}.uiText.{k} 含违规分号"
            assert not bare_eng_pat.search(sv), f"角色 {rcode}.uiText.{k} 残留英文: {sv}"

    for t in (gd.get("talents") or []):
        tcode = t.get("code", "?")
        tut = t.get("uiText") or {}
        eff_txt = str(tut.get("effectText", "")).strip()
        assert eff_txt != "", f"天赋 {tcode} 的 uiText.effectText 为空"
        assert SEMI_ASCII not in eff_txt and SEMI_FULLWIDTH not in eff_txt, f"天赋 {tcode} 含违规分号"
        assert not bare_eng_pat.search(eff_txt), f"天赋 {tcode} 残留英文: {eff_txt}"


if __name__ == "__main__":
    with open(DEFAULT_GAME_DATA_PATH, "r", encoding="utf-8") as f:
        raw = f.read()
    data = json.loads(raw)
    validate_game_data_texts(data, raw)
    print(f"[OK] card_text_synthesizer 权威校验通过: {len(data.get('cards', []))} 张卡 uiText 与结构化字段 100% 一致")
