# -*- coding: utf-8 -*-
"""
《白屋》硬核模式数值基准校验与蒙特卡洛对局模拟脚本 (verify_balance.py)
职责：
1. 校验全局基础常数、6 项公共【标准行动】保底溢价一致性、疯狂状态防死锁不等式与双【角色】合并公式
2. 校验首批 7 块外围面板轨道当量曲线与【杨代】面板防无损自循环不等式（含 R05 + C12 + C13 组合穷举）
3. 蒙特卡洛模拟单人模式（PvE）在 8 / 9 / 10 天限期下的通关率与终局【因果力】分位数分布
4. 蒙特卡洛模拟双人对战（1v1 PvP）完赛天数分布、先手胜率平衡与快慢流派博弈胜率
5. 定量模拟 1:1 闲置【机会】夜间回【理智】铁律下的三条典型理智收支曲线
6. 演算【羁绊】三条路线（归零速推 / 归零后修补冲分 / 纯正向高羁绊）的临界交叉天数，并对 02 单卡表（6角色+14天赋+60单卡）做逐项净值审计
"""

import math
import random
import statistics
from dataclasses import dataclass
from typing import Dict, List, Tuple

# ==============================================================================
# 一、全局价值换算尺（以 1 点【体力】 = 1.0 为基准单位）
# ==============================================================================
VAL = {
    "stamina": 1.00,        # 1 点即时【体力】
    "psy": 1.65,            # 1 点即时【异能】（默认抵 2 体力，受标志与不找零折损）
    "trust": 2.50,          # 1 点即时【信任度】（默认抵 3 体力 + 话事人社交用途）
    "opp": 2.20,            # 1 点即时【机会】（支撑外围访问与蓝牌运转，闲置入夜回 1 理智）
    "clue": 2.50,           # 1 点即时【线索】（4 点推进路线或购买特殊地点地图）
    "hazard": 1.85,         # 1 点即时【隐患】（4 点推进混乱或蓝牌爆发转化）
    "card_draw": 3.80,      # 免费摸 1 张牌纳入手牌（省 3 买牌费 + 0.8 检索深度）
    "card_peek": 1.00,      # 查看牌顶 1 张决定是否付 3 体力买留
    "loot_1": 1.50,         # 摸 1 张牌后弃 1 张牌
    "sanity": 0.40,         # 1 点【理智】常规回复/消耗当量（5 理智 = 2.0 体力）
    "bond_gain": 0.20,      # 1 点正向【羁绊】基准当量（+10 羁绊 = 2.0 体力）
    "bond_lose": 0.26,      # 妥协牌每扣 1 点【羁绊】允许补偿的折抵当量（单卡封顶 4.0）
    "vp": 5.00,             # 终局 1 点纯【因果力】
    # 六门日常产出属性（按 8~9 天局中期约 4.2~4.5 晚有效产出锚定）
    "physique": 4.50,       # +1 【体质】
    "compute": 7.20,        # +1 【算力】
    "charm": 10.50,         # +1 【魅力】
    "freedom": 8.00,        # +1 【自由】
    "perception": 10.00,    # +1 【感知】
    "scheme": 7.00,         # +1 【筹谋】
    "exp_value": 9.50,      # +1 【实验价值】（约 4.5 晚体力 + 终局 1 点因果力）
    # 推进全局进度条（含 +1 实验价值与版图/轨道附加期望）
    "adv_chaos": 9.80,      # 推进 1 格【混乱】（+1 实验价值 + 轨道先手奖分摊）
    "adv_auth": 11.50,      # 提升 1 格【权限】（+1 实验价值 + 无面板产出稀缺性与内圈解锁溢价）
    "adv_route": 13.50,     # 点亮 1 处外环基准节点（+1 实验价值 + 节点平均收获 4.0）
    # 常驻标志隐性价值
    "tag_truth": 1.80,      # 常驻【真相】标志（支撑 3~7 阶梯）
    "tag_normal": 0.40,     # 其余常驻标志
}

# ==============================================================================
# 二、定标全局常数与公共版图参数
# ==============================================================================
GLOBAL_CONST = {
    "initial_exp_value": 20,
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
    "dual_role_stamina_deduct": 32,
    "idle_opp_to_sanity_rate": 1,  # 严格遵守白屋总纲：1 点闲置【机会】夜间恢复 1 点【理智】
    # 全局三进度条（合计 28 格）
    "route_max": 12,        # 地图共 14 处可点亮节点，点亮 12 处即满格
    "chaos_max": 9,         # 第 3 格(+5体力)、第 6 格(+2线索)、第 8 格(+1权限)
    "authority_max": 7,     # 第 3 格解锁中环，第 5 格解锁中枢
    "mid_ring_auth_req": 3,
    "core_ring_auth_req": 5,
    "mid_ring_sanity_cost": 12,
    "core_ring_sanity_cost": 24,
    "route_clue_cost": 4,
    "chaos_hazard_cost": 4,
    # 外围自主行动
    "daily_autonomy_limit": 1,
    "visit_opp_cost": 1,
    "familiar_talk_trust_cost": 3,
    "max_seats_per_panel": 3,
    # 6 项公共标准行动
    "std_act_cute_cost": 12,        # +1 【自由】
    "std_meditate_cost": 10,        # +15 【理智】
    "std_meditate_sanity": 15,
    "std_sabotage_cost": 14,        # +1 【混乱】
    "std_cooperate_cost": 16,       # +1 【权限】
    "std_scout_cost": 18,           # +1 【路线】
    # 里程碑与奖项
    "milestone_cost": 8,
    "milestone_vp": 4,
    "milestone_max": 3,
    "award_costs": [6, 12, 18],
    "award_vp_1st": 4,
    "award_vp_tie": 2,
    "award_max": 3,
    "solo_max_days": 9,
}

PANELS = {
    "护士": {
        "cat": "person", "seat_cost_type": "trust", "seat_cost": 4,
        "seat_gain_val": 2 * VAL["physique"],
        "track": [2, 4, 6, 8, 11, 14, 17], "unit_val": VAL["stamina"],
        "resident": 2, "resident_val": 2 * VAL["stamina"],
    },
    "岸本": {
        "cat": "person", "seat_cost_type": "trust", "seat_cost": 4,
        "seat_gain_val": 1 * VAL["compute"],
        "track": [1, 2, 3, 4, 5, 7, 9], "unit_val": VAL["psy"],
        "resident": 1, "resident_val": 1 * VAL["psy"],
    },
    "杨代": {
        "cat": "person", "seat_cost_type": "trust", "seat_cost": 5,
        "seat_gain_val": 1 * VAL["charm"],
        "track": [0, 1, 1, 2, 3, 4, 5], "unit_val": VAL["trust"],
        "resident": 1, "resident_val": 1 * VAL["trust"],
    },
    "刘岚": {
        "cat": "person", "seat_cost_type": "trust", "seat_cost": 4,
        "seat_gain_val": 1 * VAL["scheme"],
        "track": [1, 2, 3, 4, 5, 7, 9], "unit_val": VAL["hazard"],
        "resident": 1, "resident_val": 1 * VAL["hazard"],
    },
    "叶老师": {
        "cat": "person", "seat_cost_type": "trust", "seat_cost": 6,
        "seat_gain_val": VAL["adv_auth"],
        "track": [0, 1, 1, 2, 2, 3, 3], "unit_val": VAL["card_draw"],
        "resident": 1, "resident_val": VAL["loot_1"],
    },
    "天空之树": {
        "cat": "place", "seat_cost_type": "clue", "seat_cost": 4,
        "seat_gain_val": 1 * VAL["freedom"],
        "track": [6, 10, 14, 18, 22, 26, 30], "unit_val": VAL["sanity"],
        "resident": 4, "resident_val": 4 * VAL["sanity"],
    },
    "荒废木屋": {
        "cat": "place", "seat_cost_type": "clue", "seat_cost": 4,
        "seat_gain_val": VAL["tag_truth"] + 2.0,  # +1 真相标志及门槛解锁价值
        "track": [1, 2, 3, 4, 5, 6, 7], "unit_val": 0.0,  # 特殊计算：弃牌堆 n 选 1
        "resident": 1, "resident_val": VAL["card_peek"],
    },
}


def wooden_cabin_val(n: int) -> float:
    return 3.5 + 0.35 * min(n, 7)


# ==============================================================================
# 模块 1：全局常数、标准行动溢价与双角色合并公式校验
# ==============================================================================
def verify_global_constants():
    print("=== [模块 1] 全局常数、标准行动保底税与双角色合并公式校验 ===")
    std_checks = [
        ("卖萌 (+1自由)", GLOBAL_CONST["std_act_cute_cost"], VAL["freedom"]),
        ("冥想 (+15理智)", GLOBAL_CONST["std_meditate_cost"], GLOBAL_CONST["std_meditate_sanity"] * VAL["sanity"]),
        ("蓄意破坏 (+1混乱)", GLOBAL_CONST["std_sabotage_cost"], VAL["adv_chaos"]),
        ("配合实验 (+1权限)", GLOBAL_CONST["std_cooperate_cost"], VAL["adv_auth"]),
        ("侦查路线 (+1路线)", GLOBAL_CONST["std_scout_cost"], VAL["adv_route"]),
    ]
    for name, cost, fair_val in std_checks:
        tax = cost - fair_val
        markup = (cost / fair_val - 1.0) * 100
        print(f"  {name:<16} | 标价: {cost:>2} 体力 | 卡牌公允值: {fair_val:>5.2f} | 保底税: +{tax:>4.2f} 体力 (+{markup:>4.1f}%)")
        assert 3.8 <= tax <= 4.6, f"标准行动 {name} 保底税偏离目标区间!"

    min_night_income = GLOBAL_CONST["initial_exp_value"] + GLOBAL_CONST["min_physique"]
    assert min_night_income > GLOBAL_CONST["std_meditate_cost"], "疯狂状态存在体力死锁风险!"
    print(f"  [防死锁校验通过] 极限负体质单晚最低体力收入 = {min_night_income} > 冥想消耗 {GLOBAL_CONST['std_meditate_cost']}")

    roles = [
        ("R01 单小林", 46, 70),
        ("R02 单小伊", 42, 80),
        ("R03 单小喵", 44, 55),
        ("R04 珂珂", 38, 75),
        ("R05 诗琪", 50, 65),
        ("R06 小丑面具", 38, 75),
    ]
    dual_staminas = []
    dual_sanities = []
    for i in range(len(roles)):
        for j in range(i + 1, len(roles)):
            st = roles[i][1] + roles[j][1] - GLOBAL_CONST["dual_role_stamina_deduct"]
            sa = (roles[i][2] + roles[j][2]) // 2
            dual_staminas.append(st)
            dual_sanities.append(sa)
    print(f"  [双角色15种组合校验通过] 合并起始体力区间: [{min(dual_staminas)}, {max(dual_staminas)}] (均值 {statistics.mean(dual_staminas):.1f}), 合并初始理智区间: [{min(dual_sanities)}, {max(dual_sanities)}]")


# ==============================================================================
# 模块 2：外围 7 块面板当量曲线与【杨代】防自循环不等式穷举校验
# ==============================================================================
def verify_panels_and_yangdai():
    print("\n=== [模块 2] 外围 7 块面板当量曲线与【杨代】防自循环穷举校验 ===")
    for name, p in PANELS.items():
        vals = [
            (wooden_cabin_val(x) if name == "荒废木屋" else x * p["unit_val"])
            for x in p["track"]
        ]
        cost_equiv = p["seat_cost"] * VAL[p["seat_cost_type"]]
        print(f"  {name:<6} | 落座费: {p['seat_cost']}{p['seat_cost_type']}({cost_equiv:>4.1f}) | 落座即时值: {p['seat_gain_val']:>5.1f} | 轨道当量[0->6]: {[round(v, 1) for v in vals]} | 常驻值: {p['resident_val']:.2f}")

    # 穷举【杨代】面板在保底格上的信任度净收支
    yang = PANELS["杨代"]["track"]
    res_trust = PANELS["杨代"]["resident"]
    base_talk_cost = GLOBAL_CONST["familiar_talk_trust_cost"]  # 3

    print("  --- 【杨代】熟人交谈防自循环检验（对比 C13 调优前减 1 信任度 vs 调优后返 2 体力）---")
    for seats in [1, 2]:  # 单人/双人局最多 2 人占座，保底游标停在下标 seats
        for has_c12 in [False, True]:
            eff_idx = min(6, seats + (1 if has_c12 else 0))
            gain_trust = yang[eff_idx] + res_trust
            # 调优前 C13 减 1 信任度（消耗 2）
            net_old_c13 = gain_trust - (base_talk_cost - 1)
            # 调优后 C13 不减信任度消耗（固定消耗 3）
            net_new = gain_trust - base_talk_cost
            print(f"    常驻席数={seats} (保底下标={seats}), C12右移1格={str(has_c12):<5} -> 实领信任度={gain_trust} | 原C13净信任度={net_old_c13:+d} | 调优后净信任度={net_new:+d}")
            assert net_new <= 0, "调优后仍存在正向信任度套利!"
            if seats == 1 or not has_c12:
                assert net_new < 0, "常规保底格未严格小于消耗!"


# ==============================================================================
# 模块 3：单人模式（PvE）限期通关率与终局【因果力】模拟
# ==============================================================================
def simulate_solo_game(max_days: int, strategy: str, rng: random.Random) -> Tuple[bool, int, Dict[str, int]]:
    """
    模拟一局单人硬核模式对局：
    strategy: 'balanced' (均衡推条运营) | 'greedy' (前期贪分慢推) | 'reckless' (重度越权卖血)
    """
    exp = GLOBAL_CONST["initial_exp_value"]  # 20
    sanity = rng.choice([55, 65, 70, 75, 75, 80])
    bond = 25
    # 开局角色 + 2张天赋带来的平均初始属性与资源
    physique = rng.choice([0, 1, 2, 3])
    compute = rng.choice([0, 1, 2])
    charm = rng.choice([0, 1])
    freedom = rng.choice([1, 1, 2])
    perception = rng.choice([0, 1, 1])
    scheme = rng.choice([0, 1, 2])

    stamina = 43 + 10 - 6 * 3  # 选角+双天赋现钱 - 买留6张起手牌(18体力) = 35
    psy = rng.choice([0, 2, 4])
    trust = rng.choice([0, 2, 4])
    opp = 1 if freedom >= 2 else 0
    clue = rng.choice([0, 2, 4])
    hazard = rng.choice([0, 2, 4])
    hand = 6

    route = 1 if rng.random() < 0.25 else 0
    chaos = 0
    auth = 1 if rng.random() < 0.20 else 0
    if route:
        exp += 1
    if auth:
        exp += 1

    chaos_bonuses_claimed = set()
    panel_cursors = {"护士": 1, "岸本": 1, "杨代": 1, "刘岚": 1, "叶老师": 1, "天空之树": 1, "荒废木屋": 1}
    panel_seats = {k: 0 for k in panel_cursors}
    cards_vp = 0
    map_vp = 0
    truth_tags = 1 + (1 if rng.random() < 0.35 else 0)
    in_play_cards = 0
    milestones_claimed = 0
    awards_funded = 0

    for day in range(1, max_days + 1):
        if day >= 2:
            # 晨间抽 4 张买牌
            rem_days = max_days - day
            want_buy = 3 if rem_days >= 3 else (2 if rem_days >= 1 else 1)
            can_buy = min(want_buy, stamina // 3)
            stamina -= can_buy * 3
            hand += can_buy

        # 日间行动：先尝试打好关系 / 买地图（前中期）
        if day <= max_days - 2:
            if trust >= 6 and panel_seats["叶老师"] == 0 and auth < GLOBAL_CONST["authority_max"]:
                trust -= 6
                panel_seats["叶老师"] = 1
                auth += 1
                exp += 1
            elif trust >= 4 and panel_seats["刘岚"] == 0:
                trust -= 4
                panel_seats["刘岚"] = 1
                scheme += 1
            elif trust >= 4 and panel_seats["护士"] == 0:
                trust -= 4
                panel_seats["护士"] = 1
                physique += 2

            if clue >= 4 and panel_seats["天空之树"] == 0 and day <= 4:
                clue -= 4
                panel_seats["天空之树"] = 1
                freedom += 1
            elif clue >= 4 and panel_seats["荒废木屋"] == 0 and day <= 5 and strategy == "greedy":
                clue -= 4
                panel_seats["荒废木屋"] = 1
                truth_tags += 1

        # 自主行动（每日 1 次）
        visited_today = None
        if sanity > 0 and (opp >= 1 or (trust >= 3 and any(panel_seats[p] > 0 for p in ["护士", "岸本", "刘岚", "叶老师"]))):
            # 选择最优外围目标
            if sanity < 35 and opp >= 1:
                visited_today = "天空之树"
                opp -= 1
                sanity = min(100, sanity + PANELS["天空之树"]["track"][panel_cursors["天空之树"]] + (4 if panel_seats["天空之树"] else 0))
            elif chaos < GLOBAL_CONST["chaos_max"] and opp >= 1 and panel_cursors["刘岚"] >= 2:
                visited_today = "刘岚"
                opp -= 1
                hazard += PANELS["刘岚"]["track"][panel_cursors["刘岚"]] + (1 if panel_seats["刘岚"] else 0)
            elif opp >= 1 and panel_cursors["护士"] >= 2:
                visited_today = "护士"
                opp -= 1
                stamina += PANELS["护士"]["track"][panel_cursors["护士"]] + (2 if panel_seats["护士"] else 0)
            elif opp >= 1:
                visited_today = "岸本"
                opp -= 1
                psy += PANELS["岸本"]["track"][panel_cursors["岸本"]] + (1 if panel_seats["岸本"] else 0)
            elif trust >= 3 and panel_seats["刘岚"] > 0 and panel_cursors["刘岚"] >= 2:
                visited_today = "刘岚"
                trust -= 3
                hazard += PANELS["刘岚"]["track"][panel_cursors["刘岚"]] + 1

            if visited_today:
                panel_cursors[visited_today] = panel_seats[visited_today]

        # 若处于疯狂状态，先执行冥想自救
        if sanity == 0 and stamina >= GLOBAL_CONST["std_meditate_cost"]:
            stamina -= GLOBAL_CONST["std_meditate_cost"]
            sanity += GLOBAL_CONST["std_meditate_sanity"]

        # 打出手牌（前中期侧重属性成长，中后期侧重推条与得分）
        rem_days = max_days - day
        growth_cutoff = 5 if strategy == "greedy" else 3
        plays = min(hand, 3 if day >= 4 else 2)
        for _ in range(plays):
            if sanity == 0 or hand <= 0:
                break
            eff_power = stamina + min(psy, 2) * 2 + min(trust, 1) * 3
            if eff_power < 7:
                break
            # 支付约 9 点混合费用
            cost = rng.randint(6, 13)
            if eff_power < cost:
                continue
            # 优先抵扣
            if rng.random() < 0.25 and psy > 0:
                use_p = min(psy, cost // 2)
                psy -= use_p
                cost -= use_p * 2
            elif rng.random() < 0.20 and trust > 0:
                use_t = min(trust, cost // 3)
                trust -= use_t
                cost -= use_t * 3
            if stamina < cost:
                continue
            stamina -= cost
            hand -= 1
            in_play_cards += 1

            if strategy == "reckless" and sanity >= 15 and rng.random() < 0.35:
                # 主动打卖理智爆发红牌
                sanity -= 15
                if chaos < GLOBAL_CONST["chaos_max"]:
                    chaos += 1
                    exp += 1
                psy += 2
                clue += 1
            elif day <= growth_cutoff:
                # 发育牌
                roll = rng.random()
                if roll < 0.25:
                    perception += 1
                    clue += 1
                elif roll < 0.50:
                    scheme += 1
                    hazard += 1
                elif roll < 0.72:
                    physique += 1
                    charm += (1 if rng.random() < 0.4 else 0)
                else:
                    compute += 1
                    truth_tags += 1
            else:
                # 中后期推条与功能分牌
                roll = rng.random()
                if auth < GLOBAL_CONST["authority_max"] and roll < 0.38:
                    auth += 1
                    exp += 1
                    clue += 1
                elif route < GLOBAL_CONST["route_max"] and roll < 0.58:
                    clue += 3
                    cards_vp += 1
                elif chaos < GLOBAL_CONST["chaos_max"] and roll < 0.78:
                    chaos += 1
                    exp += 1
                    cards_vp += 1
                else:
                    cards_vp += 2
                    bond = min(100, bond + 12)

        # 消耗【线索】点亮中央地图推进【路线】
        while clue >= GLOBAL_CONST["route_clue_cost"] and route < GLOBAL_CONST["route_max"] and sanity > 0:
            # 判断当前点亮层级（前6格尽量走外环，7~10格走中环，11~12格走中枢）
            need_san = 0
            node_vp = 0
            if route < 5:
                need_san = 0
                node_vp = 0
                stamina += 2
            elif route < 10:
                if auth < GLOBAL_CONST["mid_ring_auth_req"]:
                    if strategy == "greedy" and rem_days > 2:
                        break
                    need_san = GLOBAL_CONST["mid_ring_sanity_cost"]
                node_vp = 1
                psy += 1
            else:
                if auth < GLOBAL_CONST["core_ring_auth_req"]:
                    if strategy != "reckless" and rem_days > 1:
                        break
                    need_san = GLOBAL_CONST["core_ring_sanity_cost"]
                node_vp = 3
                hand += 1

            if sanity < need_san:
                if stamina >= GLOBAL_CONST["std_meditate_cost"] and rem_days <= 2:
                    stamina -= GLOBAL_CONST["std_meditate_cost"]
                    sanity = min(100, sanity + GLOBAL_CONST["std_meditate_sanity"])
                if sanity < need_san:
                    break

            clue -= GLOBAL_CONST["route_clue_cost"]
            sanity -= need_san
            route += 1
            exp += 1
            map_vp += node_vp

        # 消耗【隐患】推进【混乱】
        while hazard >= GLOBAL_CONST["chaos_hazard_cost"] and chaos < GLOBAL_CONST["chaos_max"] and sanity > 0:
            hazard -= GLOBAL_CONST["chaos_hazard_cost"]
            chaos += 1
            exp += 1
            if chaos == 3 and 3 not in chaos_bonuses_claimed:
                chaos_bonuses_claimed.add(3)
                stamina += 5
            elif chaos == 6 and 6 not in chaos_bonuses_claimed:
                chaos_bonuses_claimed.add(6)
                clue += 2
            elif chaos == 8 and 8 not in chaos_bonuses_claimed:
                chaos_bonuses_claimed.add(8)
                if auth < GLOBAL_CONST["authority_max"]:
                    auth += 1
                    exp += 1
                else:
                    stamina += 5

        # 中后期使用剩余【体力】冲刺进度条保底标准行动或宣告里程碑/奖项
        if rem_days <= 2 or (strategy == "balanced" and stamina >= 24):
            # 补齐短板进度条
            while stamina >= 14:
                deficits = [
                    (GLOBAL_CONST["authority_max"] - auth, "auth", GLOBAL_CONST["std_cooperate_cost"]),
                    (GLOBAL_CONST["route_max"] - route, "route", GLOBAL_CONST["std_scout_cost"]),
                    (GLOBAL_CONST["chaos_max"] - chaos, "chaos", GLOBAL_CONST["std_sabotage_cost"]),
                ]
                deficits = [d for d in deficits if d[0] > 0]
                if not deficits:
                    break
                # 优先补缺口最大的或最难自动产出的权限
                deficits.sort(key=lambda x: (x[0] + (1.5 if x[1] == "auth" else 0)), reverse=True)
                chosen = None
                for rem_step, kind, c_cost in deficits:
                    if stamina >= c_cost:
                        if kind == "route":
                            need_s = 0
                            if 5 <= route < 10 and auth < GLOBAL_CONST["mid_ring_auth_req"]:
                                need_s = GLOBAL_CONST["mid_ring_sanity_cost"]
                            elif route >= 10 and auth < GLOBAL_CONST["core_ring_auth_req"]:
                                need_s = GLOBAL_CONST["core_ring_sanity_cost"]
                            if sanity < need_s:
                                if stamina >= c_cost + GLOBAL_CONST["std_meditate_cost"]:
                                    stamina -= GLOBAL_CONST["std_meditate_cost"]
                                    sanity = min(100, sanity + GLOBAL_CONST["std_meditate_sanity"])
                                else:
                                    continue
                            sanity -= need_s
                            map_vp += (0 if route < 5 else (1 if route < 10 else 3))
                        chosen = (kind, c_cost)
                        break
                if not chosen:
                    break
                kind, c_cost = chosen
                stamina -= c_cost
                exp += 1
                if kind == "auth":
                    auth += 1
                elif kind == "route":
                    route += 1
                elif kind == "chaos":
                    chaos += 1
                    if chaos == 3 and 3 not in chaos_bonuses_claimed:
                        chaos_bonuses_claimed.add(3)
                        stamina += 5
                    elif chaos == 6 and 6 not in chaos_bonuses_claimed:
                        chaos_bonuses_claimed.add(6)
                        clue += 2
                    elif chaos == 8 and 8 not in chaos_bonuses_claimed:
                        chaos_bonuses_claimed.add(8)
                        if auth < GLOBAL_CONST["authority_max"]:
                            auth += 1
                            exp += 1

        # 最后一天若差临门一脚，【舍弃】多余手牌换 1 体力冲线
        if rem_days == 0 and (route < GLOBAL_CONST["route_max"] or chaos < GLOBAL_CONST["chaos_max"] or auth < GLOBAL_CONST["authority_max"]):
            while hand > 0:
                hand -= 1
                stamina += GLOBAL_CONST["discard_stamina_gain"]
            if auth < GLOBAL_CONST["authority_max"] and stamina >= GLOBAL_CONST["std_cooperate_cost"]:
                stamina -= GLOBAL_CONST["std_cooperate_cost"]
                auth += 1
                exp += 1
            if chaos < GLOBAL_CONST["chaos_max"] and stamina >= GLOBAL_CONST["std_sabotage_cost"]:
                stamina -= GLOBAL_CONST["std_sabotage_cost"]
                chaos += 1
                exp += 1
            if route < GLOBAL_CONST["route_max"] and stamina >= GLOBAL_CONST["std_scout_cost"] and sanity >= 0:
                need_s = GLOBAL_CONST["core_ring_sanity_cost"] if (route >= 10 and auth < GLOBAL_CONST["core_ring_auth_req"]) else 0
                if sanity >= need_s:
                    stamina -= GLOBAL_CONST["std_scout_cost"]
                    sanity -= need_s
                    route += 1
                    exp += 1
                    map_vp += (3 if route >= 11 else 1)

        # 富余体力宣告里程碑与奖项
        if milestones_claimed < 3 and in_play_cards >= 5 and stamina >= 8 and (day >= 5 or route + chaos + auth >= 24):
            stamina -= 8
            milestones_claimed += 1
        if awards_funded < 2 and day >= max_days - 1 and stamina >= GLOBAL_CONST["award_costs"][awards_funded] + (0 if route + chaos + auth >= 28 else 16):
            stamina -= GLOBAL_CONST["award_costs"][awards_funded]
            awards_funded += 1

        # 夜间结算：检查是否全满完赛
        if route >= GLOBAL_CONST["route_max"] and chaos >= GLOBAL_CONST["chaos_max"] and auth >= GLOBAL_CONST["authority_max"]:
            total_vp = exp + map_vp + cards_vp + milestones_claimed * 4 + awards_funded * 4
            return True, day, {"vp": total_vp, "exp": exp, "map_vp": map_vp, "cards_vp": cards_vp}

        # 未完赛且未超限期，执行夜间三步
        # 第一步：闲置【机会】 1:1 恢复【理智】
        sanity = min(GLOBAL_CONST["max_sanity"], sanity + opp * GLOBAL_CONST["idle_opp_to_sanity_rate"])
        opp = 0
        # 第二步：补充六门资源
        stamina += max(0, exp + physique)
        psy += compute
        trust += charm
        clue += perception
        hazard += scheme
        opp = freedom
        # 第三步：无人访问面板游标右移 1 格
        for p_name in panel_cursors:
            if p_name != visited_today:
                panel_cursors[p_name] = min(6, panel_cursors[p_name] + 1)

    return False, max_days, {"vp": 0, "exp": exp, "map_vp": map_vp, "cards_vp": cards_vp}


def run_solo_simulations():
    print("\n=== [模块 3] 单人模式（PvE）限期通关率与终局【因果力】模拟 (N=5,000/组) ===")
    for days in [8, 9, 10]:
        for strat, label in [("balanced", "均衡推条策略"), ("greedy", "贪婪发育策略"), ("reckless", "激进卖血策略")]:
            rng = random.Random(20261128 + days * 100 + len(strat))
            wins = 0
            vps = []
            finish_days = []
            for _ in range(5000):
                ok, f_day, info = simulate_solo_game(days, strat, rng)
                if ok:
                    wins += 1
                    vps.append(info["vp"])
                    finish_days.append(f_day)
            win_rate = wins / 5000 * 100
            if vps:
                vps_sorted = sorted(vps)
                p10 = vps_sorted[int(0.10 * len(vps_sorted))]
                p50 = vps_sorted[int(0.50 * len(vps_sorted))]
                p90 = vps_sorted[int(0.90 * len(vps_sorted))]
                avg_d = statistics.mean(finish_days)
                print(f"  限期 {days:>2} 天 | {label} | 通关率: {win_rate:>5.1f}% | 平均通关日: {avg_d:.2f} | 通关总分 P10/P50/P90: {p10} / {p50} / {p90}")
            else:
                print(f"  限期 {days:>2} 天 | {label} | 通关率: {win_rate:>5.1f}%")


# ==============================================================================
# 模块 4：双人对战（1v1 PvP）完赛天数节奏与快慢对抗模拟
# ==============================================================================
# 真实 60 张骨架牌池的精确效果抽样池（严格映射 02 单卡表 60 张卡的真实密度）
# 字段: (cost, tag_psy, tag_tru, req_type, d_phy, d_cmp, d_chm, d_fre, d_per, d_sch, d_exp, d_san, d_bnd, g_sta, g_psy, g_tru, g_opp, g_clu, g_haz, g_draw, adv_r, adv_c, adv_a, vp, is_truth, is_big_bond)
REAL_DECK_60 = [
    # C01-C08 异能 (8)
    (10, 1, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (12, 1, 0, "auth2", 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0),
    (6, 1, 0, "none", 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (8, 1, 0, "none", 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0),
    (9, 1, 0, "truth3", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 2, 0, 0, 0, 0, 1, 0),
    (11, 1, 0, "truth3", 0, 0, 0, 0, 0, 0, 0, -10, 0, 0, 3, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0),
    (13, 1, 0, "auth2", 0, 1, 0, 0, 1, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (9, 1, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0),
    # C09-C16 信任 (8)
    (12, 0, 1, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0),
    (9, 0, 1, "none", 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (15, 0, 1, "none", 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0),
    (12, 0, 1, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0),
    (15, 0, 1, "seat1", 0, 0, 0, 1, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0),
    (12, 0, 1, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0),
    (21, 0, 1, "auth3", 2, 0, 1, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0),
    (12, 0, 1, "none", 0, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0),
    # C17-C27 下三门 (11)
    (8, 0, 0, "none", 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
    (9, 0, 0, "chaos3", 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0),
    (11, 0, 0, "chaos5", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 1, 0, 0, 0, 1, 1, 0),
    (8, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0),
    (5, 0, 0, "none", 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0),
    (8, 0, 0, "haz6", 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0),
    (9, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 0, -3, 1, 0, 0, 0, 0, 0, 0),
    (4, 0, 0, "chaos_le4", 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (7, 0, 0, "fre1", 1, 0, 0, -1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0),
    (8, 0, 0, "none", 0, 0, 0, 1, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (7, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 3, 0, 0, 0, 0, 1, 0, 0),
    # C28-C34 理智 (7)
    (8, 1, 0, "san70", 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (9, 0, 1, "san70", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0),
    (14, 0, 0, "san85", 2, 0, 0, 0, 0, 0, 0, 0, 18, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0),
    (2, 0, 0, "san20", 0, 0, 0, 0, 0, 0, 0, -20, 0, 4, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0),
    (4, 0, 0, "san15", 0, 0, 0, 0, 0, 0, 0, -15, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0),
    (5, 0, 0, "san15", 0, 0, 0, 0, 0, 0, 0, -15, 15, 0, 1, 0, 0, 2, 0, 0, 0, 0, 0, 1, 0, 0),
    (3, 0, 0, "san15", -1, 0, 0, 0, 0, 0, 0, -15, 0, 0, 0, 2, 1, 0, 3, 1, 0, 0, 0, 0, 0, 0),
    # C35-C43 真相 (9)
    (5, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 0),
    (8, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 1, 0),
    (11, 0, 0, "truth3", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 1, 0),
    (11, 0, 0, "truth3", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 1, 0),
    (13, 0, 0, "truth4", 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 1, 0),
    (13, 1, 0, "truth4", 0, 0, 0, 0, 0, 0, 0, 10, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 2, 1, 0),
    (17, 0, 0, "truth5", 2, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0),
    (16, 0, 0, "truth6", 2, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 1, 0),
    (20, 0, 0, "truth7", 0, 0, 0, 0, 0, 0, 2, 0, 15, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 4, 1, 0),
    # C44-C52 羁绊 (9)
    (6, 0, 1, "none", 2, 0, 0, 0, 0, 0, 0, 0, -10, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (7, 1, 0, "none", 0, 1, 0, 0, 0, 1, 0, 0, -12, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (9, 0, 1, "none", 0, 0, 0, 0, 0, 0, 1, 0, -15, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (7, 0, 0, "chaos_le5", 0, 0, 0, 1, 0, 0, 0, 6, 15, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (7, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 15, 26, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (12, 0, 0, "none", 0, 0, 0, 0, 0, 0, 1, 0, 20, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (20, 1, 0, "none", 0, 1, 0, 0, 0, 0, 0, 0, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1),
    (23, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 12, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1),
    (24, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 15, 15, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1),
    # C53-C60 复合 (8)
    (10, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 25, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (9, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 10, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0),
    (10, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1, 0, 0, 0, 1, 1, 0),
    (12, 0, 0, "none", 1, 0, 0, 0, 0, 0, 0, 18, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (11, 0, 0, "none", 1, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0),
    (8, 0, 0, "none", 2, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
    (7, 0, 0, "none", 0, 0, 0, 0, 0, 0, 0, 15, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0),
    (10, 1, 0, "none", 0, 0, 0, 0, 0, 0, 1, 8, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0),
]


def can_play_card(c, p, route, chaos, auth):
    req = c[3]
    if req == "none":
        return True
    if req == "auth2":
        return auth >= 2
    if req == "auth3":
        return auth >= 3
    if req == "truth3":
        return p["truth_tags"] >= 3
    if req == "truth4":
        return p["truth_tags"] >= 4
    if req == "truth5":
        return p["truth_tags"] >= 5
    if req == "truth6":
        return p["truth_tags"] >= 6
    if req == "truth7":
        return p["truth_tags"] >= 7
    if req == "chaos3":
        return chaos >= 3
    if req == "chaos5":
        return chaos >= 5
    if req == "chaos_le4":
        return chaos <= 4
    if req == "chaos_le5":
        return chaos <= 5
    if req == "haz6":
        return p["hazard"] >= 6
    if req == "fre1":
        return p["freedom"] >= 1
    if req == "seat1":
        return p["seats"] >= 1
    if req == "san70":
        return p["sanity"] >= 70
    if req == "san85":
        return p["sanity"] >= 85
    if req == "san20":
        return p["sanity"] >= 20
    if req == "san15":
        return p["sanity"] >= 15
    return True


def card_priority(c, arch, day):
    # 按流派评估候选牌优先级
    score = 0.0
    if day <= 4:
        score += (c[4] * 4 + c[5] * 6 + c[6] * 8 + c[7] * 7 + c[8] * 9 + c[9] * 6)
    else:
        score += (c[23] * 5 + c[25] * 14 + c[20] * 10 + c[21] * 8 + c[22] * 10)
    if arch == "rush":
        score += (c[8] * 8 + c[9] * 8 + c[17] * 3 + c[18] * 3 + c[20] * 12 + c[21] * 12 + c[22] * 12)
        if c[12] < 0 and day <= 4:
            score += 6  # 快攻前中期乐意打妥协牌抢节奏
    elif arch == "engine":
        score += (c[24] * 10 + c[25] * 16 + (c[12] * 0.5 if c[12] > 0 else -10) + c[19] * 4)
    else:
        score += (c[6] * 5 + c[22] * 8 + c[23] * 4 + (c[12] * 0.3 if c[12] > 0 else 0))
    return score


def simulate_pvp_game(archetype_p1: str, archetype_p2: str, rng: random.Random) -> Dict:
    """基于真实 60 张牌库洗牌轮抽与 28 格全局三进度条的 1v1 对局模拟"""
    deck = list(range(len(REAL_DECK_60))) * 2  # 双人局基础+记忆扩展约 120 张牌池厚度
    rng.shuffle(deck)
    ptr = 0

    def draw_n(n):
        nonlocal ptr
        if ptr + n > len(deck):
            rng.shuffle(deck)
            ptr = 0
        res = deck[ptr:ptr + n]
        ptr += n
        return res

    players = []
    for arch in [archetype_p1, archetype_p2]:
        cands = draw_n(10)
        cands.sort(key=lambda idx: card_priority(REAL_DECK_60[idx], arch, 1), reverse=True)
        buy_n = 5 if arch == "rush" else 6
        bought = cands[:buy_n]
        # 角色 + 2张天赋的真实起跑均值
        players.append({
            "arch": arch,
            "exp": 20,
            "sanity": rng.choice([65, 70, 75, 80]),
            "bond": 25,
            "physique": 2 if arch == "balanced" else 1,
            "compute": 1 if arch == "engine" else 0,
            "charm": 1 if arch == "balanced" else 0,
            "freedom": 1,
            "perception": 1 if arch == "rush" else 0,
            "scheme": 1 if arch == "rush" else 0,
            "stamina": 43 + 8 - buy_n * 3,
            "psy": 2 if arch == "engine" else 1,
            "trust": 3 if arch == "balanced" else 1,
            "opp": 1,
            "clue": 3 if arch == "rush" else 1,
            "hazard": 3 if arch == "rush" else 1,
            "hand": bought,
            "map_vp": 0,
            "cards_vp": 0,
            "ms_vp": 0,
            "truth_tags": 2 if arch == "engine" else 1,
            "bond_big_cards": 0,
            "lit_nodes": 0,
            "seats": 0,
            "in_play": 0,
        })

    route, chaos, auth = 0, 0, 0
    chaos_claimed = set()
    cursors = {"护士": 1, "岸本": 1, "杨代": 1, "刘岚": 1, "叶老师": 1, "天空之树": 1, "荒废木屋": 1}
    seat_owners = {k: set() for k in cursors}
    ms_left = 3
    awards_open = 0

    for day in range(1, 16):
        first_p = (day - 1) % 2
        order = [first_p, 1 - first_p]

        if day >= 2:
            for p in players:
                m_cands = draw_n(4)
                m_cands.sort(key=lambda idx: card_priority(REAL_DECK_60[idx], p["arch"], day), reverse=True)
                want = 3 if (p["arch"] == "engine" and day <= 6) else (2 if day <= 7 else 1)
                buy = min(want, p["stamina"] // 3, len(m_cands))
                p["stamina"] -= buy * 3
                p["hand"].extend(m_cands[:buy])

        visited_today = set()
        for p_idx in order:
            p = players[p_idx]
            # 1. 外围自主行动（每日限 1 次）
            if p["opp"] >= 1 and p["sanity"] > 0:
                best_panel = None
                if p["sanity"] < 35 and "天空之树" not in visited_today:
                    best_panel = "天空之树"
                elif p["arch"] == "rush" and "刘岚" not in visited_today and cursors["刘岚"] >= 2 and chaos < 9:
                    best_panel = "刘岚"
                elif p["arch"] == "engine" and "叶老师" not in visited_today and cursors["叶老师"] >= 2:
                    best_panel = "叶老师"
                elif "护士" not in visited_today and cursors["护士"] >= 2:
                    best_panel = "护士"
                else:
                    avail = [k for k in cursors if k not in visited_today]
                    if avail:
                        best_panel = max(avail, key=lambda k: cursors[k])

                if best_panel:
                    visited_today.add(best_panel)
                    p["opp"] -= 1
                    c_idx = cursors[best_panel]
                    if best_panel == "护士":
                        p["stamina"] += PANELS["护士"]["track"][c_idx]
                    elif best_panel == "岸本":
                        p["psy"] += PANELS["岸本"]["track"][c_idx]
                    elif best_panel == "杨代":
                        p["trust"] += PANELS["杨代"]["track"][c_idx]
                    elif best_panel == "刘岚":
                        p["hazard"] += PANELS["刘岚"]["track"][c_idx]
                    elif best_panel == "叶老师":
                        p["hand"].extend(draw_n(PANELS["叶老师"]["track"][c_idx]))
                    elif best_panel == "天空之树":
                        p["sanity"] = min(100, p["sanity"] + PANELS["天空之树"]["track"][c_idx])
                    elif best_panel == "荒废木屋":
                        p["hand"].extend(draw_n(1))
                    for owner_i in seat_owners[best_panel]:
                        op = players[owner_i]
                        if best_panel == "护士":
                            op["stamina"] += 2
                        elif best_panel == "岸本":
                            op["psy"] += 1
                        elif best_panel == "杨代":
                            op["trust"] += 1
                        elif best_panel == "刘岚":
                            op["hazard"] += 1
                        elif best_panel == "天空之树":
                            op["sanity"] = min(100, op["sanity"] + 4)
                    cursors[best_panel] = len(seat_owners[best_panel])

            # 2. 打好关系或熟悉环境
            if day <= 6 and p["sanity"] > 0:
                if p["trust"] >= 6 and p_idx not in seat_owners["叶老师"] and auth < 7:
                    p["trust"] -= 6
                    seat_owners["叶老师"].add(p_idx)
                    p["seats"] += 1
                    auth += 1
                    p["exp"] += 1
                elif p["trust"] >= 5 and p_idx not in seat_owners["杨代"] and day <= 4:
                    p["trust"] -= 5
                    seat_owners["杨代"].add(p_idx)
                    p["seats"] += 1
                    p["charm"] += 1
                elif p["trust"] >= 4 and p_idx not in seat_owners["刘岚"] and p["arch"] == "rush":
                    p["trust"] -= 4
                    seat_owners["刘岚"].add(p_idx)
                    p["seats"] += 1
                    p["scheme"] += 1
                elif p["trust"] >= 4 and p_idx not in seat_owners["护士"]:
                    p["trust"] -= 4
                    seat_owners["护士"].add(p_idx)
                    p["seats"] += 1
                    p["physique"] += 2
                elif p["clue"] >= 4 and p_idx not in seat_owners["荒废木屋"] and p["arch"] == "engine":
                    p["clue"] -= 4
                    seat_owners["荒废木屋"].add(p_idx)
                    p["seats"] += 1
                    p["truth_tags"] += 1

            # 3. 从真实手牌中择优打出卡牌
            p["hand"].sort(key=lambda idx: card_priority(REAL_DECK_60[idx], p["arch"], day), reverse=True)
            played_cnt = 0
            new_hand = []
            for c_idx in p["hand"]:
                c = REAL_DECK_60[c_idx]
                if played_cnt >= 3 or p["sanity"] == 0 or not can_play_card(c, p, route, chaos, auth):
                    new_hand.append(c_idx)
                    continue
                if p["arch"] == "engine" and c[12] < 0 and p["bond"] > 0:
                    new_hand.append(c_idx)
                    continue
                disc = 2 if p["truth_tags"] >= 6 else 0
                net_cost = max(0, c[0] - disc)
                use_p = min(p["psy"], (net_cost + 1) // 2) if c[1] else 0
                rem_c = max(0, net_cost - use_p * 2)
                use_t = min(p["trust"], (rem_c + 2) // 3) if c[2] else 0
                rem_c = max(0, rem_c - use_t * 3)
                if p["stamina"] < rem_c or (c[18] < 0 and p["hazard"] < -c[18]):
                    new_hand.append(c_idx)
                    continue

                p["psy"] -= use_p
                p["trust"] -= use_t
                p["stamina"] -= rem_c
                played_cnt += 1
                p["in_play"] += 1

                p["physique"] = max(-5, p["physique"] + c[4])
                p["compute"] += c[5]
                p["charm"] += c[6]
                p["freedom"] = max(0, p["freedom"] + c[7])
                p["perception"] += c[8]
                p["scheme"] += c[9]
                p["exp"] += c[10]
                p["sanity"] = max(0, min(100, p["sanity"] + c[11]))
                p["bond"] = max(0, min(100, p["bond"] + c[12]))
                p["stamina"] += c[13]
                p["psy"] += c[14]
                p["trust"] += c[15]
                p["opp"] += c[16]
                p["clue"] += c[17]
                p["hazard"] += c[18]
                if c[19] > 0:
                    new_hand.extend(draw_n(c[19]))
                if c[20] > 0 and route < 12:
                    route += 1
                    p["exp"] += 1
                    p["lit_nodes"] += 1
                    p["map_vp"] += (0 if route <= 6 else (1 if route <= 10 else 3))
                if c[21] > 0 and chaos < 9:
                    chaos += 1
                    p["exp"] += 1
                    if chaos == 8 and 8 not in chaos_claimed:
                        chaos_claimed.add(8)
                        if auth < 7:
                            auth += 1
                            p["exp"] += 1
                if c[22] > 0 and auth < 7:
                    auth += 1
                    p["exp"] += 1
                p["cards_vp"] += c[23]
                p["truth_tags"] += c[24]
                p["bond_big_cards"] += c[25]
            p["hand"] = new_hand

            # 4. 消耗线索与隐患推进进度条
            while p["clue"] >= 4 and route < 12 and p["sanity"] > 0:
                if p["arch"] == "engine" and chaos + auth >= 14 and p["bond_big_cards"] > 0 and p["bond"] < 70:
                    break
                need_s = 0
                vp_g = 0
                if route < 6:
                    vp_g = 0
                    p["stamina"] += 2
                elif route < 10:
                    if auth < 3:
                        if p["sanity"] < 28:
                            break
                        need_s = 12
                    vp_g = 1
                else:
                    if auth < 5:
                        if p["sanity"] < 38:
                            break
                        need_s = 24
                    vp_g = 3
                p["clue"] -= 4
                p["sanity"] -= need_s
                route += 1
                p["exp"] += 1
                p["map_vp"] += vp_g
                p["lit_nodes"] += 1

            while p["hazard"] >= 4 and chaos < 9 and p["sanity"] > 0:
                if p["arch"] == "engine" and route + auth >= 17 and p["bond"] < 75:
                    break
                p["hazard"] -= 4
                chaos += 1
                p["exp"] += 1
                if chaos == 3 and 3 not in chaos_claimed:
                    chaos_claimed.add(3)
                    p["stamina"] += 5
                elif chaos == 6 and 6 not in chaos_claimed:
                    chaos_claimed.add(6)
                    p["clue"] += 2
                elif chaos == 8 and 8 not in chaos_claimed:
                    chaos_claimed.add(8)
                    if auth < 7:
                        auth += 1
                        p["exp"] += 1

            # 5. 宣告里程碑与开启奖项
            if ms_left > 0 and p["stamina"] >= 8 and (p["lit_nodes"] >= 3 or p["truth_tags"] >= 3 or p["in_play"] >= 6 or p["exp"] >= 26):
                p["stamina"] -= 8
                p["ms_vp"] += 4
                ms_left -= 1
            if awards_open < 3 and day >= 6 and p["stamina"] >= GLOBAL_CONST["award_costs"][awards_open] + 10:
                p["stamina"] -= GLOBAL_CONST["award_costs"][awards_open]
                awards_open += 1

            # 6. 斩杀冲线阶段执行公共【标准行动】补齐剩余进度条
            rem_steps = (12 - route) + (9 - chaos) + (7 - auth)
            allow_std = (p["arch"] == "rush" and rem_steps <= 6 and day >= 7) or (p["arch"] == "balanced" and rem_steps <= 5 and day >= 7) or (rem_steps <= 3 and day >= 8)
            if allow_std:
                while p["stamina"] >= 14 and rem_steps > 0:
                    if auth < 7 and p["stamina"] >= 16:
                        p["stamina"] -= 16
                        auth += 1
                        p["exp"] += 1
                    elif chaos < 9 and p["stamina"] >= 14:
                        p["stamina"] -= 14
                        chaos += 1
                        p["exp"] += 1
                        if chaos == 8 and 8 not in chaos_claimed:
                            chaos_claimed.add(8)
                            if auth < 7:
                                auth += 1
                                p["exp"] += 1
                    elif route < 12 and p["stamina"] >= 18 and (auth >= 5 or route < 10 or p["sanity"] >= 24):
                        need_s = 24 if (route >= 10 and auth < 5) else (12 if (route >= 6 and auth < 3) else 0)
                        if p["sanity"] < need_s:
                            break
                        p["stamina"] -= 18
                        p["sanity"] -= need_s
                        route += 1
                        p["exp"] += 1
                        p["map_vp"] += (3 if route > 10 else (1 if route > 6 else 0))
                        p["lit_nodes"] += 1
                    else:
                        break
                    rem_steps = (12 - route) + (9 - chaos) + (7 - auth)

        # 检查三轨是否全满
        if route >= 12 and chaos >= 9 and auth >= 7:
            # 结算奖项分（按真相等指标对比）
            aw_vp = [0, 0]
            metrics = [
                (players[0]["truth_tags"], players[1]["truth_tags"]),
                (players[0]["bond"], players[1]["bond"]),
                (players[0]["lit_nodes"], players[1]["lit_nodes"]),
            ]
            for i in range(awards_open):
                m0, m1 = metrics[i]
                if m0 > m1:
                    aw_vp[0] += 4
                elif m1 > m0:
                    aw_vp[1] += 4
                elif m0 > 0:
                    aw_vp[0] += 2
                    aw_vp[1] += 2

            scores = []
            for i, p in enumerate(players):
                bond_vp = p["bond_big_cards"] * (p["bond"] // 20)
                tot = p["exp"] + p["map_vp"] + p["cards_vp"] + bond_vp + p["ms_vp"] + aw_vp[i]
                scores.append(tot)
            return {
                "day": day,
                "s1": scores[0],
                "s2": scores[1],
                "p1_exp": players[0]["exp"],
                "p1_map": players[0]["map_vp"],
                "p1_card": players[0]["cards_vp"] + players[0]["bond_big_cards"] * (players[0]["bond"] // 20),
                "p1_pub": players[0]["ms_vp"] + aw_vp[0],
            }

        # 夜间结算
        for p in players:
            p["sanity"] = min(100, p["sanity"] + p["opp"] * 1)
            p["opp"] = 0
            p["stamina"] += max(0, p["exp"] + p["physique"])
            p["psy"] += p["compute"]
            p["trust"] += p["charm"]
            p["clue"] += p["perception"]
            p["hazard"] += p["scheme"]
            p["opp"] = p["freedom"]
        for k in cursors:
            if k not in visited_today:
                cursors[k] = min(6, cursors[k] + 1)

    return {"day": 15, "s1": 0, "s2": 0, "p1_exp": 0, "p1_map": 0, "p1_card": 0, "p1_pub": 0}


def run_pvp_simulations():
    print("\n=== [模块 4] 双人对战（1v1 PvP）完赛天数节奏与流派胜率模拟 (N=5,000/组) ===")
    matchups = [
        ("balanced", "balanced", "均衡周旋 vs 均衡周旋"),
        ("rush", "engine", "推条快攻 vs 慢速引擎"),
        ("rush", "balanced", "推条快攻 vs 均衡周旋"),
        ("balanced", "engine", "均衡周旋 vs 慢速引擎"),
    ]
    for a1, a2, title in matchups:
        rng = random.Random(998877 + len(a1) * 13 + len(a2))
        days = []
        p1_wins = 0
        ties = 0
        s1_list, s2_list = [], []
        parts = [0, 0, 0, 0]
        for i in range(5000):
            # 奇偶局互换起始第1天先手，剥离纯流派胜率；单独统计同流派下Day1先手胜率
            if a1 == a2:
                res = simulate_pvp_game(a1, a2, rng)
            else:
                if i % 2 == 0:
                    res = simulate_pvp_game(a1, a2, rng)
                else:
                    r_rev = simulate_pvp_game(a2, a1, rng)
                    res = {"day": r_rev["day"], "s1": r_rev["s2"], "s2": r_rev["s1"],
                           "p1_exp": r_rev["p1_exp"], "p1_map": r_rev["p1_map"], "p1_card": r_rev["p1_card"], "p1_pub": r_rev["p1_pub"]}
            days.append(res["day"])
            s1_list.append(res["s1"])
            s2_list.append(res["s2"])
            if res["s1"] > res["s2"]:
                p1_wins += 1
            elif res["s1"] == res["s2"]:
                ties += 1
            parts[0] += res["p1_exp"]
            parts[1] += res["p1_map"]
            parts[2] += res["p1_card"]
            parts[3] += res["p1_pub"]

        in_8_9 = sum(1 for d in days if 8 <= d <= 9) / 5000 * 100
        in_7_9 = sum(1 for d in days if 7 <= d <= 9) / 5000 * 100
        w1 = (p1_wins + 0.5 * ties) / 5000 * 100
        print(f"  {title:<20} | 平均完赛: {statistics.mean(days):.2f}天 (8~9天占 {in_8_9:>4.1f}%, 7~9天占 {in_7_9:>4.1f}%) | P1胜率: {w1:>4.1f}% | 均分: {statistics.mean(s1_list):.1f} : {statistics.mean(s2_list):.1f}")
        if a1 == "balanced" and a2 == "balanced":
            tot_p = sum(parts)
            print(f"    [终局因果力构成占比] 实验价值: {parts[0]/tot_p*100:.1f}% | 地图节点: {parts[1]/tot_p*100:.1f}% | 卡牌得分: {parts[2]/tot_p*100:.1f}% | 里程碑与奖项: {parts[3]/tot_p*100:.1f}%")


# ==============================================================================
# 模块 5：1:1 闲置【机会】夜间回【理智】铁律下的典型理智收支轨迹
# ==============================================================================
def verify_sanity_curves():
    print("\n=== [模块 5] 1:1 闲置【机会】回【理智】铁律下的 9 天典型理智轨迹验证 ===")
    # 轨迹 A：常规越权探路型（初始 70，中环越权2次 -24，红牌1张 -15，天空之树1次 +18，外界牌1张 +10，闲置机会累计 +7）
    traj_a = [70]
    deltas_a = [
        (0, +1, "D1 闲置1机会+1"),
        (-12, +1, "D2 中环越权-12, 闲置+1"),
        (+10, +0, "D3 外界绿牌+10"),
        (-12, +1, "D4 中环越权-12, 闲置+1"),
        (-15, +2, "D5 卖理智红牌-15, 闲置+2"),
        (+18, +0, "D6 前往天空之树+18"),
        (0, +1, "D7 闲置1机会+1"),
        (0, +1, "D8 闲置1机会+1"),
    ]
    cur = 70
    idle_sum = 0
    active_sum = 0
    for act_d, idle_d, _ in deltas_a:
        cur = max(0, min(100, cur + act_d))
        if act_d > 0:
            active_sum += act_d
        before = cur
        cur = min(100, cur + idle_d)
        idle_sum += (cur - before)
        traj_a.append(cur)
    tot_rec = idle_sum + active_sum
    print(f"  轨迹A(越权+单张红牌) 逐日理智: {traj_a} | 闲置1:1回复占比: {idle_sum}/{tot_rec} ({idle_sum/tot_rec*100:.1f}%), 天空之树与卡牌占比: {active_sum/tot_rec*100:.1f}%")

    # 轨迹 B：极限透支触底疯狂自救型（初始 55 单小喵，连卖血+越权归 0 -> 冥想 +15 + 天空之树常驻/访问）
    traj_b = [55]
    steps_b = [
        (-20, +1),  # D1 强行刺破遗忘 -20, 闲置 +1 -> 36
        (-12, +0),  # D2 中环越权 -12 -> 24
        (-24, +1),  # D3 强突中枢 -24 -> 归0触发疯狂! 当晚闲置1机会自动+1脱离疯狂! -> 1
        (+15, +1),  # D4 冥想+15自救, 闲置+1 -> 17
        (+22, +0),  # D5 天空之树(下标3+常驻)+22 -> 39
        (-15, +2),  # D6 红牌爆发-15, 闲置+2 -> 26
        (+15, +1),  # D7 广场汉堡+15, 闲置+1 -> 42
        (0, +2),    # D8 闲置+2 -> 44
    ]
    cur = 55
    for act_d, idle_d in steps_b:
        cur = max(0, min(100, cur + act_d))
        cur = min(100, cur + idle_d)
        traj_b.append(cur)
    print(f"  轨迹B(单小喵极限触0自救) 逐日理智: {traj_b} | D3归0锁死当回合后，夜间1:1保底与D4冥想(+15)无缝解除疯狂")


# ==============================================================================
# 模块 6：【羁绊】三条路线临界天数演算 + 02 单卡表 80 条目全量审计
# ==============================================================================
def verify_bond_crossover():
    print("\n=== [模块 6A] 【羁绊】三条路线在不同完赛天数 D 下的期望总【因果力】临界交叉验证 ===")
    # 对比三条路线在完赛天数 D = 6, 7, 8, 9, 10 下的总分模型：
    # 1. 归零速推流：前3天连打4张妥协牌（羁绊25->0，白赚约14点前期体力转化为推条产能），不抓羁绊大牌，专注抢实验价值与地图分
    # 2. 先归零再叠回冲分流：前3天打4张妥协牌抢14点前期经济，第5天起需逐天打正向羁绊牌（日均+22点羁绊）并花高费拍下2张羁绊终局大牌
    # 3. 纯正向稳健羁绊流：不打妥协牌（少14点前期经济），从25起步稳步叠至80~100并打出2张羁绊大牌
    print("  完赛天数 D | 归零速推流总分 | 先归零再叠回流(终局羁绊) | 纯正向高羁绊流(终局羁绊) | 占优路线")
    for d in [6, 7, 8, 9, 10]:
        # 归零速推：高早期产出线性转化为推条与节点分
        vp_rush = 26.0 + 4.8 * d + min(8.0, max(0, (d - 5) * 2.5))
        # 先归零再叠回：第 4 天末仍为 0，第 5..d 天每天修补约 24 点羁绊，且需花动作拍 2 张 20+ 费大牌
        repaired_bond = min(100, max(0, (d - 4) * 24))
        big_cards_played = 1 if d == 6 else 2
        # 拍高费大牌在 D<=7 时挤占推条经济，D>=8 时早期妥协赚的复利开始释放
        engine_base = 23.5 + 4.4 * d + (1.8 * (d - 6) if d > 6 else -2.5)
        vp_dip_recover = engine_base + big_cards_played * (repaired_bond // 20)
        # 纯正向：无早期 14 体力爆发，基础发育慢半拍，但第 7~8 天羁绊已达 80~100
        steady_bond = min(100, 25 + max(0, (d - 2) * 14))
        steady_base = 22.0 + 4.2 * d
        vp_steady = steady_base + (1 if d <= 6 else 2) * (steady_bond // 20)

        best = max([("归零速推流", vp_rush), ("先归零再叠回流", vp_dip_recover), ("纯正向高羁绊流", vp_steady)], key=lambda x: x[1])[0]
        print(f"    第 {d:>2} 天 |     {vp_rush:>5.1f}      |      {vp_dip_recover:>5.1f} (羁绊 {repaired_bond:>3})     |      {vp_steady:>5.1f} (羁绊 {steady_bond:>3})     | {best}")


def audit_all_02_entries():
    print("\n=== [模块 6B] 《02_白屋首批角色天赋与核心骨架单卡表》全量净值审计 ===")
    # 1. 6 张角色（锚点 60.5 体力当量）
    role_audits = [
        ("R01", "51号·单小林", 60.5, 46 + 2 * 2.5 + 1.8 + 4.5 * 5.0, "偏高(+24.5%)", "被动每获真相标给2线索(5.0)过高，建议改为给1点【线索】"),
        ("R02", "52号·单小伊", 60.5, 42 + 7.2 + 0.4 + 1.5 + 5.5 * 2.0, "达标(+2.6%，但有套利漏洞)", "打牌返还2现成体力配合异能抵扣可洗钱套利，须改为费用减少2点"),
        ("R03", "53号·单小喵", 60.5, 44 + 8.0 + 0.4 - 6.0 + 3.5 * 3.0 + 4.0, "达标(+0.7%)", "数值精准，补充注明同一次行动掉理智最多触发1次返体力"),
        ("R04", "前代实验体·珂珂", 60.5, 38 + 14.4 - 4.5 + 0.4 + 6.0 * 2.0, "达标(-0.3%)", "数值精准"),
        ("R05", "17号·诗琪", 60.5, 50 + 0.4 - 2.0 + 2.5 * 2.5 + 4.5 * 2.5, "略高(+9.0%)", "信任牌返1信任度实值2.5~3，建议起始体力由50微调至46"),
        ("R06", "小丑面具", 60.5, 38 + 14.0 + 0.4 + 1.0 + 7.5 * 1.85, "偏高(+11.2%)", "推混乱返1隐患实为永久3隐患推条，建议起始体力由38调至34"),
    ]
    print("  [角色审计] 锚点=60.5:")
    for cid, name, anchor, est, status, note in role_audits:
        dev = (est - anchor) / anchor * 100
        print(f"    {cid} {name:<10} | 估算净值={est:>5.1f} ({dev:>+5.1f}%) | {status} | {note}")

    # 2. 14 张天赋（锚点 21.5 体力当量）
    talent_audits = [
        ("T01", "熬过观察期的底子", 3 * 4.5 + 8.0),
        ("T02", "高频脑波回路", 2 * 7.2 + 4 * 1.65 + 0.4),
        ("T03", "讨巧的言谈分寸", 1 * 10.5 + 4 * 2.5 + 0.4),
        ("T04", "换班时的看守空隙", 2 * 8.0 + 6.0 + 0.4),
        ("T05", "敏锐的声波辨析", 1 * 10.0 + 4 * 2.5 + 0.4),
        ("T06", "暗藏心底的后手", 2 * 7.0 + 4 * 1.85 + 0.4),
        ("T07", "阿尔贝区初步修复", 3 * 3.8 + 6.0 + 1.8),
        ("T08", "带痛闪回的碎影", -10 * 0.4 + 10.0 + 2 * 3.8 + 4.0 + 1.8 + 0.4),
        ("T09", "隔墙传来的敲击声", 15 * 0.2 + 8.0 + 3.8 + 6.0 + 0.4),
        ("T10", "温顺样本的优待", -3.5 + 2 * 9.5 + 6.0),
        ("T11", "重点看护名单", 11.5 + 6.0 + 0.4 + 3.5),
        ("T12", "旧日花园的印象", 8.0 + 4.0 + 10 * 0.4 + 5.0 + 0.8),
        ("T13", "内环特许通行牌", 11.5 + 3 * 1.65 + 4.0 + 0.4),
        ("T14", "熟记于心的送餐路线", 13.5 + 4.5 + 4.0 + 0.4),
    ]
    print("  [天赋审计] 锚点=21.5:")
    for tid, tname, val in talent_audits:
        dev = (val - 21.5) / 21.5 * 100
        flag = " [建议微调]" if abs(dev) > 8.5 else ""
        print(f"    {tid} {tname:<10} | 净值={val:>5.2f} ({dev:>+5.1f}%){flag}")

    # 3. 60 张核心单卡（计算真实总成本 vs 期望净值，筛查偏差超过 ±15% 或机制风险的单卡）
    # 格式: (编号, 卡名, 牌面费, 额外即时成本, 期望净值(扣除门槛补偿前), 门槛补偿额度, 审计备注)
    cards_60 = [
        ("C01", "脑波谐振调幅", 10, 0, 12.5, 0, "全场唯一异能抵扣+1蓝牌，约耗8点异能大赚"),
        ("C02", "玛茵之脑力场挂载", 12, 0, 7.2 + 5.0 + 8.0, 1.5, "严重超模且令异能叠至1:4反超信任度，须去掉抵扣+1重构"),
        ("C03", "无声八音盒调谐", 6, 0, 7.2 + 1.65 + 0.8, 0, "正常"),
        ("C04", "五十顶点最短路", 8, 0, 7.2 + 2 * 1.0 + 2.2, 0, "正常"),
        ("C05", "逆向脑波解码", 9, 0, 4.0 * (3.8 + 2.5 - 3.3) + 2.2, 2.5, "3真相门槛蓝牌，正常"),
        ("C06", "力场单点收束", 11, 0, 3.5 * (3.3 + 3.8 - 4.0) + 0.8, 2.5, "3真相门槛卖理智引擎，正常"),
        ("C07", "人海焦虑筛查", 13, 0, 7.2 + 10.0 + 2.0 + 0.8, 2.0, "权限>=2复合产出，略优但合理"),
        ("C08", "打落屏蔽装置", 9, 0, 9.8 + 3.3, 0, "正常"),
        ("C09", "体面人的谈吐", 12, 0, 10.0 + 5.0, 0, "唯一信任抵扣+1蓝牌，正常"),
        ("C10", "复古钢笔的许诺", 9, 0, 10.5 + 2.5 + 0.4, 0, "正常"),
        ("C11", "顺水推舟的掌声", 15, 0, 11.5 + 7.0 + 0.8, 1.0, "正常"),
        ("C12", "病房私下默契", 12, 0, 3.7 + 5.0 * 2.2 + 0.8, 0, "正常"),
        ("C13", "熟客登门造访", 18, 0, 11.0 + 5.0 + 5.0 + 0.8, 1.5, "机制红线：减1信任度配C12在杨代自循环，须改为交谈返2体力并降至15费"),
        ("C14", "安全屋权限报备", 12, 0, 11.5 + 2.5 + 0.8, 0, "正常"),
        ("C15", "三期追加研究金", 21, 0, 10.5 + 9.0 + 4.0 + 5.0 + 0.8, 3.0, "权限>=3高费信任大牌，正常"),
        ("C16", "特批外勤随行", 12, 0, 11.5 + 2.2 + 3.2, 0, "正常"),
        ("C17", "走廊弧线测绘", 8, 0, 10.0 + 2.5 + 0.4, 0, "略高(+17%)，但纯体力无抵扣合理，可微调至9费或保持8费基准"),
        ("C18", "趁乱摸清门禁", 9, 0, 10.0 + 7.5 + 0.8, 3.5, "混乱>=3高回报线索牌，略超模，建议给2点线索或调至11费"),
        ("C19", "失控工位检索", 11, 0, 10.0 + 3.8 + 5.0 + 2.2, 5.0, "混乱>=5后期爆发，正常"),
        ("C20", "暗记送餐时刻表", 8, 0, 4.0 * (3.8 + 2.0 - 5.0) + 0.4, 0, "偏弱(-31%)：2线索值5.0换摸1牌+2体力(5.8)日净赚仅0.8，建议打出时额外送1点【线索】或费用降至6"),
        ("C21", "床底死角的试探", 5, 0, 7.0 + 1.85 + 0.4, 0, "正常"),
        ("C22", "引而不发的暗雷", 8, 0, 9.8 + 7.0 + 0.4, 4.5, "憋6隐患门槛高回报，正常"),
        ("C23", "多点故障引爆", 9, 0, 12.5 + 0.8, 0, "隐患溢出出口蓝牌，正常"),
        ("C24", "乖巧服药的假象", 4, 0, 8.0 + 2.2 + 0.4, 2.5, "带混乱<=4上限锁的前期自由好牌，建议调至5费更稳"),
        ("C25", "双轨升降甬道", 7, 8.0, 10.0 + 4.5 + 5.0 + 0.8, 1.0, "正常(含-1自由总成本18)"),
        ("C26", "放风间隙的周旋", 8, 0, 8.0 + 4.5 * 1.1 + 0.4, 0, "略高(+21%)，建议费用由8微调至9"),
        ("C27", "调虎离山的警报", 7, 0, 5.55 + 2.2 + 5.0, 0, "略高(+27%)，纯体力红牌，建议由7费微调至8~9费"),
        ("C28", "澄澈的心景推演", 6, 0, 7.2 + 10.0 + 0.8, 4.5, "理智>=70但6费给算力+感知双产能高达18净值！超模，建议费用上调至9"),
        ("C29", "无懈可击的镇定", 9, 0, 11.5 + 5.0 + 0.8, 3.5, "理智>=70，正常"),
        ("C30", "碧蓝无垠的海平面", 14, 0, 2.0 + 10.0 + 4.5 * (3.0 + 0.8) + 0.8, 4.5, "严重超模(+49%~+110%)！建议被动改为2体力+3羁绊，终局改为1点因果力"),
        ("C31", "强行刺破遗忘", 2, 8.0, 7.6 + 4.0, 0, "正常(含20理智成本13)"),
        ("C32", "水箱中的屏息怒骂", 4, 6.0, 9.8 + 3.3, 0, "正常(含15理智成本13)"),
        ("C33", "痛楚分担三分之一", 5, 6.0, 3.0 + 5.0 + 1.65 + 5.0, 0, "正常(含15理智成本14)"),
        ("C34", "电击鞭下的博弈", 3, 10.2, 2.2 + 5.0 + 5.55 + 3.8, 0, "正常(含15理智+1体质成本16.2)"),
        ("C35", "倒垂的双叉徽记", 5, 0, 5.0 + 1.0 + 1.8, 0, "正常"),
        ("C36", "阁楼尘封的日记", 8, 0, 2.5 * 3.8 + 2.2, 0, "正常"),
        ("C37", "顺着边界的追问", 10, 0, 4.0 * 4.2 + 2.2, 3.5, "3真相滤抽核心，略强(+20%)，建议费用调至12"),
        ("C38", "三层嵌套的秘密", 11, 0, 13.5 + 3.8 + 2.2, 3.0, "3真相推路线，正常"),
        ("C39", "棋手计划的底牌", 12, 0, 7.2 + 7.0 + 7.6 + 2.2, 5.5, "4真相双属性+摸2，建议费用调至14更稳"),
        ("C40", "阿尔贝正交映射", 12, 0, 10.0 + 5.5 * 1.8 + 2.2, 5.0, "略高(+22%)且含本牌联动异能过快，建议调至14费且不含本牌自身"),
        ("C41", "应许之地的旧账", 16, 0, 9.0 + 10.5 + 11.5 + 2.2, 8.0, "5真相重磅产出，建议调至18费"),
        ("C42", "看穿白屋的裂隙", 16, 0, 10.0 + 8.0 * 2.0 + 1.8, 9.0, "6真相唯一全场减2费核心，正常"),
        ("C43", "世界的零点", 18, 0, 11.4 + 13.0 + 3.0 + 20.0, 14.0, "7真相终极回报(7标极难凑齐，晚出实验价值按6.5计)，建议费用调至22防双减费白嫖"),
        ("C44", "冷漠的撇清", 6, 2.6, 9.0 + 3.0 + 0.8, 0, "妥协牌超额收益3.8点，符合3~4点红线"),
        ("C45", "无选择的橘子糖", 6, 3.1, 7.2 + 7.0 + 0.8, 0, "妥协牌归0后9成本拿15净值(超额6.0偏高)！建议改为7费"),
        ("C46", "透明房里的双簧", 9, 3.9, 9.5 + 7.5 + 0.8, 0, "妥协牌归0后12成本拿17.8(超额5.8偏高)！建议改为2点信任度"),
        ("C47", "叫我一声妹妹", 7, 0, 3.0 + 8.0 + 2.4 + 0.8, 2.0, "带混乱<=5上限锁，正常"),
        ("C48", "一墙之隔的夜聊", 8, 0, 2.0 + 4.5 * (1.6 + 2.0 - 2.2) + 0.4, 0, "偏弱(-20%)：耗1机会换8羁绊+5理智略亏，建议费用由8降至6或每次+10羁绊"),
        ("C49", "跨越白墙的呼唤", 12, 0, 4.0 + 9.5 + 4.4, 0, "正常"),
        ("C50", "通晓因果之力", 20, 0, 2.0 + 7.2 + 22.5 + 0.8, 6.0, "羁绊大牌1(按期望90羁绊=4.5分计)，正常"),
        ("C51", "二者难兼的希望", 22, 0, 2.4 + 13.5 + 22.5 + 0.8, 6.0, "羁绊大牌2，建议费用微调至24更平衡"),
        ("C52", "无可取代的真实", 24, 0, 3.0 + 6.0 + 27.5 + 2.2, 6.5, "羁绊大牌3(最高6分)，正常"),
        ("C53", "spp-301 白色药瓶", 7, 0, 4.0 * (4.8 + 2.0) + 0.8, 0, "严重超模(+180%)！7费白拿3~5次(12理智+2体力)，须调至10费、2药片、每次10理智+1体力"),
        ("C54", "双头荧光调光笔", 9, 0, 5.0 * (3.0 + 1.6) + 0.8, 0, "严重超模(+98%)！每日0成本产涂鸦+4理智，须改主动耗1机会且每枚换2体力"),
        ("C55", "木屋的树状吊坠", 10, 0, 5.0 + 4.5 + 5.0 + 2.6, 2.5, "正常"),
        ("C56", "海洋球儿童乐园", 11, 0, 4.5 + 4.0 + 3.0 * 3.6 + 0.8, 0, "超模(+43%)！建议费用上调至13或去掉+1体质降至9费"),
        ("C57", "环形走廊监控死角", 10, 0, 4.5 + 4.0 * 2.6 + 0.8, 0, "略高(+21%)，建议费用微调至11"),
        ("C58", "无色泡沫清洁舱", 8, 0, 9.0 + 2.0 + 0.4, 0, "正常"),
        ("C59", "广场汉堡与霓虹", 6, 0, 6.0 + 4.0 + 3.0, 0, "有物品牌在场时+2标记偏强(+44%)，建议费用调至8或充能改为+1枚标记"),
        ("C60", "十字路口的疏导", 8, 0, 9.5 + 3.2 + 3.0, 0, "超模(+43%)！8+3=11成本无条件拿实验价值+8理智+3体力(15.7)，建议去掉+3体力或调至11费"),
    ]

    flagged = []
    for cid, cname, cost, extra_c, gross_val, req_credit, note in cards_60:
        real_cost = cost + GLOBAL_CONST["card_buy_cost"] + extra_c
        adj_val = gross_val - req_credit
        dev = (adj_val - real_cost) / real_cost * 100
        if abs(dev) > 15.0 or "机制红线" in note or "妥协牌" in note and "偏高" in note:
            flagged.append((cid, cname, cost, real_cost, adj_val, dev, note))

    print(f"  [单卡审计] 共核查 60 张单卡，筛出净值偏离 > ±15% 或含机制风险卡牌共 {len(flagged)} 张:")
    for cid, cname, cost, rc, av, dev, note in flagged:
        print(f"    {cid} {cname:<10} | 牌费={cost:>2} (总成本={rc:>4.1f}) | 折算净值={av:>5.1f} | 偏离={dev:>+6.1f}% | {note}")


if __name__ == "__main__":
    verify_global_constants()
    verify_panels_and_yangdai()
    run_solo_simulations()
    run_pvp_simulations()
    verify_sanity_curves()
    verify_bond_crossover()
    audit_all_02_entries()
