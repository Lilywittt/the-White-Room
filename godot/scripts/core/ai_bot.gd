class_name WhiteRoomAiBot
extends RefCounted

## 《白屋 · 逃离圣心医院》单机智能对手全局决策器（v3.0 全系统精算版）
## 核心支柱：
## 1. 多货币真实自付成本折算（打通异能与信赖库存及产能抵扣，根治高费大牌漏抓与资源囤积）
## 2. 全量词条估值对齐（完整覆盖爆发转化与全部常驻被动词条）
## 3. 羁绊战略路线一致性锁定（高羁绊终局流严禁自残掉羁绊，零羁绊妥协流最大化免费仪式收益）
## 4. 单日五阶段严格先后手排序（免费过牌与净赚体力仪式 -> 减费触发蓝核与早访木屋补牌 -> 产能与高分大牌 -> 线索隐患转分与锁奖 -> 尾盘控速推轨收官）


const HardPlannerLib := preload("res://scripts/core/ai_hard_planner.gd")
const MasterPlannerLib := preload("res://scripts/core/ai_master_planner.gd")

var difficulty_override: String = ""
var _hard_planner: RefCounted = null
var _master_planner: RefCounted = null
var _cache_active: bool = false
var _eval_cache: Dictionary = {}


static func normalize_difficulty(raw_diff: String) -> String:
	if raw_diff == "master":
		return "master"
	if raw_diff == "hard":
		return "hard"
	return "normal"


func _get_effective_difficulty(engine: WhiteRoomEngine) -> String:
	if not difficulty_override.is_empty():
		return normalize_difficulty(difficulty_override)
	return normalize_difficulty(String(engine.state.get("aiDifficulty", "normal")))


func _ensure_hard_planner() -> RefCounted:
	if _hard_planner == null:
		_hard_planner = HardPlannerLib.new()
	return _hard_planner


func _ensure_master_planner() -> RefCounted:
	if _master_planner == null:
		_master_planner = MasterPlannerLib.new()
	return _master_planner


func compute_decision(sim_engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	if _get_effective_difficulty(sim_engine) == "master":
		return _ensure_master_planner().call("compute_decision", sim_engine, ai_player_id)
	return _ensure_hard_planner().call("compute_decision", sim_engine, ai_player_id)


func apply_decision(engine: WhiteRoomEngine, ai_player_id: String, decision: Dictionary) -> Dictionary:
	if _get_effective_difficulty(engine) == "master":
		return _ensure_master_planner().call("apply_decision", engine, ai_player_id, decision)
	return _ensure_hard_planner().call("apply_decision", engine, ai_player_id, decision)


func _is_live_player(engine: WhiteRoomEngine, player: Dictionary) -> bool:
	if not _cache_active:
		return false
	var pid: String = String(player.get("id", ""))
	if pid.is_empty():
		return false
	return is_same(player, engine.get_player(pid))


func step_ai(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	var eff_diff := _get_effective_difficulty(engine)
	if eff_diff == "master":
		return _ensure_master_planner().call("step_ai", engine, ai_player_id)
	if eff_diff == "hard":
		return _ensure_hard_planner().call("step_ai", engine, ai_player_id)
	_eval_cache.clear()
	_cache_active = true
	var out: Dictionary = _step_ai_inner(engine, ai_player_id)
	_cache_active = false
	_eval_cache.clear()
	return out


func _step_ai_inner(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	var phase: String = engine.get_phase()
	if phase == "game_over" or phase == "deck_box":
		return {
			"ok": false,
			"acted": false,
			"action_type": "idle",
			"reason": "对局未开始或已结束",
			"phase": phase,
			"active_player_id": engine.get_active_player_id()
		}

	var player: Dictionary = engine.get_player(ai_player_id)
	if player.is_empty():
		return {
			"ok": false,
			"acted": false,
			"action_type": "idle",
			"reason": "未找到 AI 玩家数据",
			"phase": phase,
			"active_player_id": engine.get_active_player_id()
		}

	var prompt: Variant = engine.get_pending_prompt()
	if prompt != null:
		var pr_dict: Dictionary = prompt
		var pr_pid: String = String(pr_dict.get("player_id", pr_dict.get("playerId", "")))
		if pr_pid != ai_player_id:
			return {
				"ok": false,
				"acted": false,
				"action_type": "wait_prompt",
				"reason": "正在等待另一名玩家完成子步骤选择",
				"phase": phase,
				"active_player_id": pr_pid
			}
		return _resolve_ai_prompt(engine, player, pr_dict)

	if phase == "setup_draft_hand_1" or phase == "setup_draft_hand_2" or phase == "morning_draft":
		if player["draftPickedId"] != null or (player["draftPack"] as Array).is_empty():
			return {"ok": false, "acted": false, "action_type": "wait_draft", "reason": "已完成本轮选牌", "phase": phase, "active_player_id": engine.get_active_player_id()}
		return _step_card_draft(engine, player, phase)

	if phase == "setup_draft_talent":
		if player["draftPickedId"] != null or (player["draftPack"] as Array).is_empty():
			return {"ok": false, "acted": false, "action_type": "wait_draft", "reason": "已完成本轮天赋选牌", "phase": phase, "active_player_id": engine.get_active_player_id()}
		return _step_talent_draft(engine, player)

	if phase == "setup_draft_role":
		if player["draftPickedId"] != null or (player["draftPack"] as Array).is_empty():
			return {"ok": false, "acted": false, "action_type": "wait_draft", "reason": "已完成本轮角色选牌", "phase": phase, "active_player_id": engine.get_active_player_id()}
		return _step_role_draft(engine, player)

	if phase == "setup_select":
		if bool((player["setupSelection"] as Dictionary)["confirmed"]):
			return {"ok": false, "acted": false, "action_type": "wait_setup", "reason": "已完成苏醒准备", "phase": phase, "active_player_id": engine.get_active_player_id()}
		return _step_setup_loadout(engine, player)

	if phase == "morning_buy":
		if bool((player["morningSelection"] as Dictionary)["confirmed"]):
			return {"ok": false, "acted": false, "action_type": "wait_morning", "reason": "已确认晨间买牌", "phase": phase, "active_player_id": engine.get_active_player_id()}
		return _step_morning_buy(engine, player)

	if phase == "day_action":
		if engine.get_active_player_id() != ai_player_id or bool(player["passedToday"]):
			return {"ok": false, "acted": false, "action_type": "wait_turn", "reason": "当前未轮到该 AI 行动", "phase": phase, "active_player_id": engine.get_active_player_id()}
		return _step_day_action(engine, player)

	return {"ok": false, "acted": false, "action_type": "idle", "reason": "未知阶段", "phase": phase, "active_player_id": engine.get_active_player_id()}


# ==================== 态势感知与全局路线工具 ====================

func _expected_remaining_nights(engine: WhiteRoomEngine) -> float:
	if _cache_active and _eval_cache.has("nights"):
		return float(_eval_cache["nights"])
	var cur_day: int = int(engine.state.get("day", 1))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var route_max: int = int(engine._balance.get("routeMax", 12))
	var auth_max: int = int(engine._balance.get("authorityMax", 8))
	var chaos_max: int = int(engine._balance.get("chaosMax", 14))
	var rem_steps: int = maxi(0, route_max - int(tracks.get("route", 0))) + maxi(0, auth_max - int(tracks.get("authority", 0))) + maxi(0, chaos_max - int(tracks.get("chaos", 0)))
	if rem_steps <= 0:
		if _cache_active:
			_eval_cache["nights"] = 0.0
		return 0.0
	var is_solo: bool = String(engine.state.get("mode", "solo")) == "solo"
	var pace_div: float = 4.2 if is_solo else 5.2
	var est_by_tracks: float = clampf(float(rem_steps) / pace_div, 0.45, 8.5)
	var max_d: float = float(engine._balance.get("soloMaxDays", 10)) if is_solo else 11.0
	var est_by_day: float = maxf(0.0, max_d - float(cur_day))
	var res_n: float = minf(est_by_tracks, est_by_day)
	if _cache_active:
		_eval_cache["nights"] = res_n
	return res_n


func _count_person_relations(engine: WhiteRoomEngine, pid: String) -> int:
	var ckey: String = "rels:" + pid
	if _cache_active and _eval_cache.has(ckey):
		return int(_eval_cache[ckey])
	var cnt: int = 0
	var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
	for pan_def in engine._balance.get("autonomyPanels", []):
		if String(pan_def.get("category", "")) == "person":
			var pan_id: String = String(pan_def.get("id", ""))
			var pst: Dictionary = pans_st.get(pan_id, {})
			if engine._count_pid_in_seats(pst.get("seats", []), pid) > 0:
				cnt += 1
	if _cache_active:
		_eval_cache[ckey] = cnt
	return cnt


func _has_open_person_seat_for(engine: WhiteRoomEngine, player: Dictionary) -> bool:
	var pid: String = String(player.get("id", "p2"))
	var allow_dup: bool = engine._player_allows_duplicate_autonomy_seat(player)
	var max_own: int = 2 if allow_dup else 1
	var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
	for pan_def in engine._balance.get("autonomyPanels", []):
		if String(pan_def.get("category", "")) != "person":
			continue
		var pan_id: String = String(pan_def.get("id", ""))
		var pst: Dictionary = pans_st.get(pan_id, {})
		var seats: Array = pst.get("seats", [])
		if engine._count_pid_in_seats(seats, pid) < max_own and seats.size() < engine._get_panel_max_seats(pan_def):
			return true
	return false


func _is_award_funded(engine: WhiteRoomEngine, award_id: String) -> bool:
	var ckey: String = "aw:" + award_id
	if _cache_active and _eval_cache.has(ckey):
		return bool(_eval_cache[ckey])
	var funded := false
	for fa in engine.state.get("fundedAwards", []):
		if typeof(fa) == TYPE_DICTIONARY and String((fa as Dictionary).get("awardId", "")) == award_id:
			funded = true
			break
	if _cache_active:
		_eval_cache[ckey] = funded
	return funded


func _get_bond_vp_mult(engine: WhiteRoomEngine, player: Dictionary) -> float:
	var live := _is_live_player(engine, player)
	var ckey: String = "bmult:" + String(player.get("id", ""))
	if live and _eval_cache.has(ckey):
		return float(_eval_cache[ckey])
	var bond_vp_mult: float = 0.0
	var all_pool: Array = (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array) + (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array)
	for b_cid in all_pool:
		var bc_def: Dictionary = engine._cards_by_id.get(String(b_cid), {})
		if bc_def.has("vp") and bc_def["vp"] != null and typeof(bc_def["vp"]) == TYPE_DICTIONARY:
			var vp_d: Dictionary = bc_def["vp"]
			var per_b: int = int(vp_d.get("perBond", 0))
			if per_b > 0:
				bond_vp_mult += float(vp_d.get("multiplier", 1)) / float(maxi(1, per_b))
	if live:
		_eval_cache[ckey] = bond_vp_mult
	return bond_vp_mult


func _determine_bond_strategy(engine: WhiteRoomEngine, player: Dictionary) -> String:
	var live := _is_live_player(engine, player)
	var ckey: String = "bstrat:" + String(player.get("id", ""))
	if live and _eval_cache.has(ckey):
		return String(_eval_cache[ckey])
	var cur_bond: int = int(player.get("bond", 30))
	var bond_mult: float = _get_bond_vp_mult(engine, player)
	var nights: float = _expected_remaining_nights(engine)
	var strat := "flexible"
	if bond_mult >= 0.08:
		strat = "high_bond"
	else:
		var has_hi_req := false
		for raw_cid in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
			var cdef: Dictionary = engine._cards_by_id.get(String(raw_cid), {})
			var req: Dictionary = cdef.get("requirements", {}) if cdef.get("requirements") != null else {}
			if int(req.get("minBond", 0)) >= 45 and cur_bond >= 25:
				has_hi_req = true
				break
		if has_hi_req:
			strat = "high_bond"
		elif cur_bond >= 58 and nights <= 4.5:
			strat = "high_bond"
		elif cur_bond <= 12 and bond_mult <= 0.01 and nights <= 5.0:
			strat = "zero_bond"
	if live:
		_eval_cache[ckey] = strat
	return strat


func _get_player_has_sanity_vp_card(engine: WhiteRoomEngine, player: Dictionary) -> bool:
	for s_cid in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
		var sc_def: Dictionary = engine._cards_by_id.get(String(s_cid), {})
		if sc_def.has("vp") and sc_def["vp"] != null and typeof(sc_def["vp"]) == TYPE_DICTIONARY:
			if int((sc_def["vp"] as Dictionary).get("perSanity", 0)) > 0:
				return true
	return false


func _get_opponent_player(engine: WhiteRoomEngine, my_pid: String) -> Dictionary:
	for p in engine.state.get("players", []):
		var pd: Dictionary = p as Dictionary
		if String(pd.get("id", "")) != my_pid:
			return pd
	return {}


func _get_live_vp_lead(engine: WhiteRoomEngine, my_pid: String) -> int:
	if String(engine.state.get("mode", "solo")) == "solo":
		return 0
	var ckey: String = "lead:" + my_pid
	if _cache_active and _eval_cache.has(ckey):
		return int(_eval_cache[ckey])
	var all_sc: Array[Dictionary] = engine.compute_all_scores()
	var my_vp: int = 0
	var opp_vp: int = 0
	for sc in all_sc:
		if String(sc.get("player_id", "")) == my_pid:
			my_vp = int(sc.get("total_vp", 0))
		else:
			opp_vp = maxi(opp_vp, int(sc.get("total_vp", 0)))
	var diff: int = my_vp - opp_vp
	if _cache_active:
		_eval_cache[ckey] = diff
	return diff


func _count_tag_in_card_list(engine: WhiteRoomEngine, card_ids: Array, tag_name: String) -> int:
	var cnt: int = 0
	for raw_id in card_ids:
		var cid: String = String(raw_id)
		if engine._cards_by_id.has(cid):
			var c_tags: Array = engine._cards_by_id[cid].get("tags", [])
			if c_tags.has(tag_name):
				cnt += 1
	return cnt


func _get_player_affinity_tags(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var live := _is_live_player(engine, player)
	var pid: String = String(player.get("id", "p2"))
	var ckey: String = "aff:" + pid
	if live and _eval_cache.has(ckey):
		return _eval_cache[ckey] as Dictionary
	var aff: Dictionary = {}
	var r_list: Array = player.get("roleIds", [])
	if r_list.is_empty():
		r_list = player.get("draftedRoles", [])
	for raw_r in r_list:
		var rid: String = String(raw_r)
		match rid:
			"R01": aff["truth"] = true
			"R02":
				aff["psy"] = true
				aff["bond"] = true
			"R04": aff["psy"] = true
			"R05": aff["trust"] = true
			"R06": aff["scheme"] = true
			"R07": aff["outside"] = true
			"R08":
				aff["item"] = true
				aff["place"] = true
	for entry in engine._get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		for tk in (pas.get("tagDiscounts", {}) as Dictionary).keys():
			aff[String(tk)] = true
		for atd in pas.get("anyTagDiscounts", []):
			for tg_a in (atd as Dictionary).get("tags", []):
				aff[String(tg_a)] = true
		for trig in pas.get("onPlayTagTriggers", []):
			for tg_t in (trig as Dictionary).get("tags", []):
				aff[String(tg_t)] = true
	var p_tags: Dictionary = engine.count_player_tags(pid)
	var hand_tag_map: Dictionary = {}
	for raw_hid in player.get("hand", []):
		var h_cid: String = String(raw_hid)
		if engine._cards_by_id.has(h_cid):
			for h_tg in engine._cards_by_id[h_cid].get("tags", []):
				var h_tgs: String = String(h_tg)
				hand_tag_map[h_tgs] = int(hand_tag_map.get(h_tgs, 0)) + 1
	for tk_chk in p_tags.keys():
		var t_s: String = String(tk_chk)
		if int(p_tags[tk_chk]) + int(hand_tag_map.get(t_s, 0)) >= 3:
			aff[t_s] = true
	if live:
		_eval_cache[ckey] = aff
	return aff


func _get_needed_prereq_tags_in_pool(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var live := _is_live_player(engine, player)
	var pid: String = String(player.get("id", "p2"))
	var ckey: String = "prereq:" + pid
	if live and _eval_cache.has(ckey):
		return _eval_cache[ckey] as Dictionary
	var needed: Dictionary = {}
	var p_tags: Dictionary = engine.count_player_tags(pid)
	var pool: Array = (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array)
	for raw_cid in pool:
		var cdef: Dictionary = engine._cards_by_id.get(String(raw_cid), {})
		var req: Dictionary = cdef.get("requirements", {}) if cdef.get("requirements") != null else {}
		if int(req.get("minTruth", 0)) > int(p_tags.get("truth", 0)):
			needed["truth"] = true
		if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
			var mt: Dictionary = req["minTag"]
			var t_k: String = String(mt.get("tag", ""))
			if not t_k.is_empty() and int(mt.get("count", 0)) > int(p_tags.get(t_k, 0)):
				needed[t_k] = true
		if cdef.has("vp") and cdef["vp"] != null and typeof(cdef["vp"]) == TYPE_DICTIONARY:
			var vp_d: Dictionary = cdef["vp"]
			if vp_d.has("perTag"):
				var raw_pt: Variant = vp_d["perTag"]
				var pt_tag: String = String((raw_pt as Dictionary).get("tag", "")) if typeof(raw_pt) == TYPE_DICTIONARY else String(raw_pt)
				if not pt_tag.is_empty():
					needed[pt_tag] = true
	if live:
		_eval_cache[ckey] = needed
	return needed


# ==================== 多货币真实自付成本折算模型 ====================

func _compute_real_out_of_pocket_cost(engine: WhiteRoomEngine, player: Dictionary, card: Dictionary, is_setup: bool, nights: float) -> Dictionary:
	var pid: String = String(player.get("id", "p2"))
	var eff_cost: float = float(engine._get_effective_card_cost(player, card))
	var c_tags: Array = card.get("tags", [])
	var p_res: Dictionary = player.get("resources", {})
	var p_attrs: Dictionary = player.get("attributes", {})

	var cur_psy: float = float(p_res.get("psy", 0))
	var cur_trust: float = float(p_res.get("trust", 0))
	var comp_prod: float = maxf(0.0, float(p_attrs.get("compute", 0)))
	var charm_prod: float = maxf(0.0, float(p_attrs.get("charm", 0)))

	if is_setup and (player.get("roleIds", []) as Array).is_empty():
		var r_cands: Array = player.get("draftedRoles", [])
		if r_cands.is_empty():
			r_cands = player.get("initialDealtRoles", [])
		for raw_r in r_cands:
			var rd: Dictionary = engine._roles_by_id.get(String(raw_r), {})
			var s_res: Dictionary = rd.get("startingResources", {})
			var s_att: Dictionary = rd.get("startingAttributes", {})
			cur_psy = maxf(cur_psy, float(s_res.get("psy", 0)))
			cur_trust = maxf(cur_trust, float(s_res.get("trust", 0)))
			comp_prod = maxf(comp_prod, float(s_att.get("compute", 0)))
			charm_prod = maxf(charm_prod, float(s_att.get("charm", 0)))

	var psy_rate: float = float(maxi(1, engine.get_psy_rate(pid)))
	var trust_rate: float = float(maxi(1, engine.get_trust_rate(pid)))

	var rem_for_cash: float = eff_cost
	var rem_for_econ: float = eff_cost
	var econ_cost: float = 0.0

	if c_tags.has("psy") and rem_for_econ > 0.0:
		var immediate_psy_cap: float = cur_psy * psy_rate
		var cash_psy_used: float = minf(rem_for_cash, immediate_psy_cap)
		rem_for_cash -= cash_psy_used

		var future_psy_units: float = cur_psy + comp_prod * minf(1.8, nights * 0.42)
		var econ_psy_cap: float = future_psy_units * psy_rate
		var econ_psy_used: float = minf(rem_for_econ, econ_psy_cap)
		var psy_opp_w: float = 0.24 if cur_psy >= 6.0 else 0.38
		econ_cost += econ_psy_used * psy_opp_w
		rem_for_econ -= econ_psy_used

	if c_tags.has("trust") and rem_for_econ > 0.0:
		var reserve_trust: float = 3.0 if (nights >= 2.5 and _has_open_person_seat_for(engine, player) and cur_trust <= 4.0) else 0.0
		var immediate_trust_cap: float = maxf(0.0, cur_trust - reserve_trust) * trust_rate
		var cash_trust_used: float = minf(rem_for_cash, immediate_trust_cap)
		rem_for_cash -= cash_trust_used

		var future_trust_units: float = maxf(0.0, cur_trust + charm_prod * minf(1.6, nights * 0.38) - reserve_trust * 0.5)
		var econ_trust_cap: float = future_trust_units * trust_rate
		var econ_trust_used: float = minf(rem_for_econ, econ_trust_cap)
		var trust_opp_w: float = 0.30 if cur_trust >= 6.0 else 0.48
		econ_cost += econ_trust_used * trust_opp_w
		rem_for_econ -= econ_trust_used

	econ_cost += rem_for_econ * 0.86
	return {
		"eff_cost": eff_cost,
		"cash_stamina_need": rem_for_cash,
		"economic_cost": econ_cost
	}


func _estimate_requirement_penalty(engine: WhiteRoomEngine, player: Dictionary, card: Dictionary, is_setup: bool = false) -> float:
	var req: Dictionary = card.get("requirements", {})
	if req.is_empty():
		return 0.0
	var req_chk: Dictionary = engine._check_card_requirements(engine.state, player, card)
	if bool(req_chk.get("ok", true)):
		return 0.0

	var penalty: float = 0.0
	var pid: String = String(player.get("id", "p2"))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var p_tags: Dictionary = engine.count_player_tags(pid)
	var hand_ids: Array = (player.get("draftedCards", []) as Array) if is_setup else (player.get("hand", []) as Array)
	var nights: float = 6.8 if is_setup else _expected_remaining_nights(engine)
	var aff_tags: Dictionary = _get_player_affinity_tags(engine, player)
	var bond_strat: String = _determine_bond_strategy(engine, player)

	if req.has("maxChaos") and int(tracks.get("chaos", 0)) > int(req["maxChaos"]):
		return 99.0
	if req.has("maxAuthority") and int(tracks.get("authority", 0)) > int(req["maxAuthority"]):
		return 99.0
	if req.has("maxSanity"):
		var san_over: int = int(player.get("sanity", 70)) - int(req["maxSanity"])
		if san_over > 0:
			penalty += 5.0 + float(san_over) * 0.48

	if req.has("maxBond"):
		var bond_over: int = int(player.get("bond", 25)) - int(req["maxBond"])
		if bond_over > 0:
			penalty += (24.0 if bond_strat == "high_bond" else 6.0) + float(bond_over) * 0.52

	if req.has("minSanity"):
		var san_gap: int = int(req["minSanity"]) - int(player.get("sanity", 70))
		if san_gap > 0:
			penalty += 3.8 + float(san_gap) * (0.40 if is_setup else (0.52 if nights >= 3.0 else 0.92))

	if req.has("minBond"):
		var bond_gap: int = int(req["minBond"]) - int(player.get("bond", 40))
		if bond_gap > 0:
			var low_bond_commit: bool = (not is_setup) and bond_strat == "zero_bond"
			penalty += (18.0 if low_bond_commit else 3.8) + float(bond_gap) * (0.34 if is_setup else (0.46 if nights >= 3.0 else 0.85))

	if req.has("minTruth"):
		var have_truth: int = int(p_tags.get("truth", 0))
		var hand_truth: int = _count_tag_in_card_list(engine, hand_ids, "truth")
		var truth_gap: int = int(req["minTruth"]) - have_truth
		if truth_gap > 0:
			var effective_gap: float = maxf(0.35, float(truth_gap) - float(hand_truth) * 0.82)
			var is_aff_t: bool = aff_tags.has("truth")
			var unit_p: float = (2.1 if is_aff_t else 3.0) if (is_setup or nights >= 3.0) else (4.0 if nights >= 1.6 else 6.5)
			penalty += 2.2 + effective_gap * unit_p

	if req.has("minTag"):
		var mt: Dictionary = req["minTag"]
		var tg_k: String = String(mt.get("tag", ""))
		var have_tg: int = int(p_tags.get(tg_k, 0))
		var hand_tg: int = _count_tag_in_card_list(engine, hand_ids, tg_k)
		var tg_gap: int = int(mt.get("count", 1)) - have_tg
		if tg_gap > 0:
			var eff_tg_gap: float = maxf(0.35, float(tg_gap) - float(hand_tg) * 0.82)
			var is_aff_g: bool = aff_tags.has(tg_k)
			var unit_pg: float = (2.0 if is_aff_g else 2.9) if (is_setup or nights >= 3.0) else (3.9 if nights >= 1.6 else 6.2)
			penalty += 2.0 + eff_tg_gap * unit_pg

	if req.has("minAuthority"):
		var auth_gap: int = int(req["minAuthority"]) - int(tracks.get("authority", 0))
		if auth_gap > 0:
			penalty += 2.4 + float(auth_gap) * (1.7 if (is_setup or nights >= 3.0) else 3.6)

	if req.has("minChaos"):
		var chaos_gap: int = int(req["minChaos"]) - int(tracks.get("chaos", 0))
		if chaos_gap > 0:
			penalty += 2.1 + float(chaos_gap) * (1.4 if (is_setup or nights >= 3.0) else 3.1)

	if req.has("minRoute"):
		var route_gap: int = int(req["minRoute"]) - int(tracks.get("route", 0))
		if route_gap > 0:
			penalty += 2.1 + float(route_gap) * (1.4 if (is_setup or nights >= 3.0) else 3.1)

	if req.has("minOwnLitNodes"):
		var cur_own_n: int = 1 if is_setup else engine._count_player_own_lit_nodes(engine.state, pid)
		var lit_gap_b: int = int(req["minOwnLitNodes"]) - cur_own_n
		if lit_gap_b > 0:
			penalty += 2.4 + float(lit_gap_b) * (1.8 if (is_setup or nights >= 3.0) else 3.8)

	if req.has("minPersonRelations"):
		var rel_gap: int = int(req["minPersonRelations"]) - _count_person_relations(engine, pid)
		if rel_gap > 0:
			penalty += 4.2 + float(rel_gap) * (3.0 if is_setup else 5.5)

	if req.has("minResource") and typeof(req["minResource"]) == TYPE_DICTIONARY:
		var mr: Dictionary = req["minResource"]
		var r_key: String = String(mr.get("resource", "hazard"))
		var r_have: int = int((player.get("resources", {}) as Dictionary).get(r_key, 0))
		var r_gap: int = int(mr.get("count", 1)) - r_have
		if r_gap > 0:
			penalty += 3.2 + float(r_gap) * (1.8 if is_setup else 3.0)

	return penalty


# ==================== 全词条即时与主动效果估值 ====================

func _score_effect_value(engine: WhiteRoomEngine, player: Dictionary, eff: Dictionary, nights_left: float, prospective_draft: bool = false) -> float:
	if eff.is_empty():
		return 0.0
	var score: float = 0.0
	var tracks: Dictionary = engine.state.get("tracks", {})
	var cur_san: int = int(player.get("sanity", 70))
	var pid: String = String(player.get("id", "p2"))
	var hand_sz: int = (player.get("hand", []) as Array).size()
	var has_r03: bool = (player.get("roleIds", []) as Array).has("R03")
	var route_max: int = int(engine._balance.get("routeMax", 12))
	var auth_max: int = int(engine._balance.get("authorityMax", 8))
	var chaos_max: int = int(engine._balance.get("chaosMax", 14))
	var is_final_closing: bool = nights_left <= 0.05
	var bond_strat: String = _determine_bond_strategy(engine, player)
	var bond_vp_mult: float = _get_bond_vp_mult(engine, player)
	var p_res: Dictionary = player.get("resources", {})
	var p_attrs: Dictionary = player.get("attributes", {})

	if eff.has("expValue"):
		score += float(eff["expValue"]) * (5.0 if is_final_closing else (3.8 + nights_left * 1.08))

	if eff.has("sanityGain"):
		var san_need: float = 1.05 if cur_san < 30 else (0.50 if cur_san < 62 else 0.16)
		if _get_player_has_sanity_vp_card(engine, player):
			san_need = maxf(san_need, 0.48)
		score += float(eff["sanityGain"]) * san_need

	if eff.has("sanitySpend"):
		var sp_san: int = int(eff["sanitySpend"])
		var after_san: int = cur_san - sp_san
		if after_san <= 0:
			score -= 62.0
		elif after_san < 14:
			score -= float(sp_san) * 1.35
		elif after_san < 28:
			score -= float(sp_san) * (0.35 if has_r03 else 0.58)
		else:
			# 理智充裕时理智本身就是节奏燃料，拒绝白白囤积满理智不花
			score -= float(sp_san) * (0.08 if has_r03 else 0.22)
		if has_r03 and after_san > 0:
			score += 2.4

	if eff.has("bondGain"):
		var cur_bond_g: int = int(player.get("bond", 35))
		var room_b: float = clampf(float(100 - cur_bond_g) / 16.0, 0.05, 1.0)
		var w_bg: float = (0.48 + bond_vp_mult * 5.6) if bond_strat == "high_bond" else (0.04 if (is_final_closing or bond_strat == "zero_bond") else 0.22)
		score += float(eff["bondGain"]) * w_bg * room_b

	if eff.has("bondLose"):
		var cur_bond_l: int = int(player.get("bond", 35))
		var raw_lose: int = int(eff["bondLose"])
		var actual_lose: int = mini(cur_bond_l, raw_lose)
		if bond_strat == "high_bond":
			score -= float(actual_lose) * (0.58 + bond_vp_mult * 6.2)
			if raw_lose >= 10 and actual_lose >= 8:
				score -= 18.0
		elif bond_strat == "zero_bond":
			score -= float(actual_lose) * 0.05
		else:
			var flex_w: float = 0.24 if (cur_bond_l >= 28 and nights_left >= 3.5) else 0.08
			score -= float(actual_lose) * flex_w

	if eff.has("attributes"):
		var at: Dictionary = eff["attributes"]
		var prod_horizon: float = 0.0 if is_final_closing else maxf(0.55, nights_left)
		var aw_attr_bonus: float = 2.0 if _is_award_funded(engine, "aw_attrs") else 0.0
		for ak in at.keys():
			var dv: float = float(at[ak])
			var w: float = 1.6
			match String(ak):
				"physique":
					w = 2.05 if nights_left >= 4.0 else 1.40
				"compute":
					w = 2.50
				"charm":
					w = 2.75
				"freedom":
					w = 3.10
				"perception":
					w = 2.70 if int(tracks.get("route", 0)) < route_max else 1.15
				"scheme":
					w = 2.45 if int(tracks.get("chaos", 0)) < chaos_max else 0.95
			score += dv * (w * prod_horizon + aw_attr_bonus)

	if eff.has("resourcesGain"):
		var rg: Dictionary = eff["resourcesGain"]
		for rk in rg.keys():
			var rv: float = float(rg[rk])
			if is_final_closing:
				match String(rk):
					"stamina": score += rv * 1.08
					"psy": score += rv * 1.45
					"trust": score += rv * 1.75
					"opp": score += rv * 1.45
					"clue", "hazard": score += rv * 0.30
			else:
				match String(rk):
					"stamina": score += rv * 1.08
					"psy": score += rv * 2.55
					"trust": score += rv * 2.90
					"opp": score += rv * 3.15
					"clue": score += rv * (2.95 if int(tracks.get("route", 0)) < route_max else 1.0)
					"hazard": score += rv * (2.65 if int(tracks.get("chaos", 0)) < chaos_max else 0.75)

	if eff.has("scaledGain"):
		var sg: Dictionary = eff["scaledGain"]
		var factor: float = 0.0
		if sg.has("perTag"):
			var p_tags: Dictionary = engine.count_player_tags(pid)
			factor = float(p_tags.get(String(sg["perTag"]), 0))
		elif sg.has("perAllSpendResource"):
			var sp_res: String = String(sg["perAllSpendResource"])
			factor = float(p_res.get(sp_res, 0))
			if sg.has("maxFactor"):
				factor = minf(factor, float(sg["maxFactor"]))
			var sp_cost_w: float = 1.70
			if sp_res == "opp":
				sp_cost_w = 2.20
			elif sp_res == "hazard":
				sp_cost_w = 1.95 if int(tracks.get("chaos", 0)) < chaos_max else 0.40
			score -= factor * sp_cost_w
		elif bool(sg.get("perSettledEvent", false)):
			factor = float((player.get("settledEvents", []) as Array).size()) + (1.0 if prospective_draft else 0.0)
		elif bool(sg.get("perOwnLitNodes", false)):
			factor = float(engine._count_player_own_lit_nodes(engine.state, pid)) + (1.0 if (int(eff.get("lightMapNodes", 0)) > 0 or int(eff.get("lightOuterMapNodes", 0)) > 0) else 0.0)
		elif bool(sg.get("perAllAutonomySeats", false)):
			factor = float(engine._count_all_autonomy_seats(engine.state))
		elif bool(sg.get("perOwnAutonomySeats", false)):
			factor = float(engine._count_player_own_autonomy_seats(engine.state, pid))
		if sg.has("maxFactor"):
			factor = minf(factor, float(sg["maxFactor"]))
		if sg.has("attribute"):
			var prod_h_sg: float = 0.0 if is_final_closing else maxf(0.55, nights_left)
			var aw_b_sg: float = 2.0 if _is_award_funded(engine, "aw_attrs") else 0.0
			score += factor * float(sg.get("amount", 0)) * (1.85 * prod_h_sg + aw_b_sg)
		else:
			score += factor * float(sg.get("amount", 0)) * 1.08

	var draw_w: float = 1.4 if is_final_closing else (3.9 if hand_sz <= 7 else (2.3 if hand_sz <= 11 else 0.85))

	if eff.has("burstResource") and typeof(eff["burstResource"]) == TYPE_DICTIONARY:
		var bs: Dictionary = eff["burstResource"]
		var b_rk: String = String(bs.get("resource", "hazard"))
		var b_min: int = maxi(1, int(bs.get("min", 2)))
		var b_max: int = maxi(b_min, int(bs.get("max", 4)))
		var sta_per: float = float(bs.get("staminaPerUnit", 3))
		var bonus_at: int = int(bs.get("bonusDrawAtLeast", 0))
		var cur_avail: int = int(p_res.get(b_rk, 0))
		var res_keep_w: float = 1.45
		match b_rk:
			"hazard":
				res_keep_w = 1.45 if int(tracks.get("chaos", 0)) < chaos_max else 0.35
			"clue":
				res_keep_w = 1.65 if int(tracks.get("route", 0)) < route_max else 0.40
			"opp":
				res_keep_w = 1.90
			"psy":
				res_keep_w = 1.55
			"trust":
				res_keep_w = 1.75
		if cur_avail >= b_min:
			var use_u: int = mini(b_max, cur_avail)
			var b_gain: float = float(use_u) * sta_per * 1.08 - float(use_u) * res_keep_w
			if bonus_at > 0 and use_u >= bonus_at:
				b_gain += draw_w
			score += maxf(1.5, b_gain)
		elif prospective_draft and nights_left >= 2.0:
			var match_attr: String = "scheme" if b_rk == "hazard" else ("perception" if b_rk == "clue" else ("freedom" if b_rk == "opp" else ("compute" if b_rk == "psy" else "charm")))
			var attr_v: float = float(p_attrs.get(match_attr, 0))
			var est_u: float = clampf(float(cur_avail) + attr_v * 1.15 + 1.2, 0.0, float(b_max))
			if est_u >= float(b_min) * 0.8:
				score += maxf(2.2, est_u * (sta_per * 1.02 - res_keep_w * 0.85) + (1.8 if bonus_at > 0 else 0.0))

	if eff.has("resourcesSpend"):
		var rsp: Dictionary = eff["resourcesSpend"]
		for rk2 in rsp.keys():
			var sv: float = float(rsp[rk2])
			match String(rk2):
				"stamina": score -= sv * 1.0
				"psy": score -= sv * 1.65
				"trust": score -= sv * 2.15
				"opp": score -= sv * 2.65
				"clue": score -= sv * (2.35 if int(tracks.get("route", 0)) < route_max else 0.8)
				"hazard": score -= sv * (2.05 if int(tracks.get("chaos", 0)) < chaos_max else 0.45)

	if eff.has("advanceAuthority"):
		var adv_a: int = int(eff["advanceAuthority"])
		if int(tracks.get("authority", 0)) < auth_max:
			score += float(adv_a) * (12.4 + nights_left * 0.95)
		else:
			score += float(adv_a) * 1.5

	if eff.has("advanceChaos"):
		var adv_c: int = int(eff["advanceChaos"])
		if int(tracks.get("chaos", 0)) < chaos_max:
			score += float(adv_c) * (11.4 + nights_left * 0.90)
		else:
			score += float(adv_c) * 1.2

	if eff.has("lightMapNodes") or eff.has("lightOuterMapNodes"):
		var lm: int = int(eff.get("lightMapNodes", 0)) + int(eff.get("lightOuterMapNodes", 0))
		if int(tracks.get("route", 0)) < route_max:
			score += float(lm) * (13.4 + nights_left * 0.95)
		else:
			score += float(lm) * 5.2

	if eff.has("drawCards"):
		score += float(eff["drawCards"]) * draw_w
	if eff.has("drawThenDiscard"):
		score += float(eff["drawThenDiscard"]) * 1.65
	if eff.has("lookTopPickOne") or bool(eff.get("peekTop2Pick1Free", false)):
		var look_n: int = maxi(2, int(eff.get("lookTopPickOne", 2)))
		score += draw_w + float(look_n - 1) * 0.90
	if eff.has("salvageFromDiscard"):
		var disc_non_empty: bool = not (engine.state.get("discardPile", []) as Array).is_empty()
		score += (draw_w + 1.2) if disc_non_empty else 0.5
	if int(eff.get("peekTopBuyCount", 0)) > 0 or bool(eff.get("peekTopBuyOrDiscard", false)):
		score += 2.6
	if eff.has("discardHand"):
		score -= float(eff["discardHand"]) * 2.0
	if eff.has("freeRelationCategory"):
		score += 16.5 if String(eff["freeRelationCategory"]) == "any_allow_duplicate" else 14.0
	if bool(eff.get("settleOwnAutonomyBonus", false)):
		var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
		for pan_def_s in engine._balance.get("autonomyPanels", []):
			var pan_id_s: String = String(pan_def_s["id"])
			var pst_s: Dictionary = pans_st.get(pan_id_s, {})
			var own_cnt_s: int = engine._count_pid_in_seats(pst_s.get("seats", []), pid)
			if own_cnt_s > 0:
				score += float(own_cnt_s) * _score_effect_value(engine, player, pan_def_s.get("residentBonus", {}), nights_left, prospective_draft)
	if eff.has("addSelfTokens") or eff.has("addAnyItemTokens"):
		score += 3.2
	if eff.has("spendSelfTokens"):
		score -= float(eff["spendSelfTokens"]) * 1.5
	if eff.has("extraAutonomyLimit"):
		score += float(eff["extraAutonomyLimit"]) * 3.8 * maxf(1.0, nights_left * 0.65)

	if eff.has("chooseOne"):
		var best_c_sub: float = -999.0
		var found_branch: bool = false
		for co in eff["chooseOne"]:
			var cod: Dictionary = co as Dictionary
			if cod.has("minBond") and int(player.get("bond", 35)) < int(cod["minBond"]):
				continue
			var branch_eff: Dictionary = cod.get("effect", cod)
			var c_sub: float = _score_effect_value(engine, player, branch_eff, nights_left, prospective_draft)
			if c_sub > best_c_sub:
				best_c_sub = c_sub
				found_branch = true
		if found_branch:
			score += best_c_sub

	return score


# ==================== 全词条常驻被动估值 ====================

func _score_passive_value(engine: WhiteRoomEngine, player: Dictionary, pas: Dictionary, nights: float, include_hand_synergy: bool = false) -> float:
	if pas.is_empty():
		return 0.0
	var score: float = 0.0
	var hand_ids: Array = player.get("hand", [])

	if pas.has("globalCardDiscount"):
		var gd: float = float(pas["globalCardDiscount"])
		score += gd * maxf(1.8, nights) * 5.4
		if include_hand_synergy:
			score += float(mini(7, hand_ids.size())) * gd * 1.0

	if pas.has("psyRateBonus") or pas.has("trustRateBonus"):
		var p_res_r: Dictionary = player.get("resources", {})
		var stock_b: float = float(p_res_r.get("psy", 0)) * (1.2 if pas.has("psyRateBonus") else 0.0) + float(p_res_r.get("trust", 0)) * (1.2 if pas.has("trustRateBonus") else 0.0)
		score += maxf(1.6, nights) * 3.5 + minf(10.0, stock_b)

	if pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
		var aff_d: Dictionary = _get_player_affinity_tags(engine, player)
		var matches_aff: bool = false
		for tk0 in (pas.get("tagDiscounts", {}) as Dictionary).keys():
			if aff_d.has(String(tk0)):
				matches_aff = true
		for atd0 in pas.get("anyTagDiscounts", []):
			for tg_a0 in (atd0 as Dictionary).get("tags", []):
				if aff_d.has(String(tg_a0)):
					matches_aff = true
		score += maxf(1.6, nights) * (4.0 if matches_aff else 2.9)
		if include_hand_synergy:
			var td: Dictionary = pas.get("tagDiscounts", {})
			for tk in td.keys():
				score += float(_count_tag_in_card_list(engine, hand_ids, String(tk))) * float(td[tk]) * 1.10
			for atd in pas.get("anyTagDiscounts", []):
				var tags_a: Array = (atd as Dictionary).get("tags", [])
				var amt_a: float = float((atd as Dictionary).get("amount", 2))
				var matched_h: int = 0
				for raw_cid in hand_ids:
					var hc: Dictionary = engine._cards_by_id.get(String(raw_cid), {})
					var h_tags: Array = hc.get("tags", [])
					for tg_x in tags_a:
						if h_tags.has(tg_x):
							matched_h += 1
							break
				score += float(matched_h) * amt_a * 1.10

	if pas.has("discardStaminaBonus"):
		var d_bonus: float = float(pas["discardStaminaBonus"])
		score += d_bonus * (maxf(1.5, nights) * 2.3 + float(maxi(0, hand_ids.size() - 4)) * 0.80)

	if pas.has("autonomyCursorBonus"):
		score += maxf(1.5, nights) * 3.1

	if pas.has("onLightMapNode"):
		var rem_r: int = maxi(0, int(engine._balance.get("routeMax", 12)) - int((engine.state.get("tracks", {}) as Dictionary).get("route", 0)))
		score += minf(float(rem_r), maxf(1.5, nights * 1.15)) * 2.8

	if bool(pas.get("allowDuplicateAutonomySeat", false)):
		score += maxf(1.5, nights) * 2.8

	if pas.has("addSelfTokenOnVisitPanels") and typeof(pas["addSelfTokenOnVisitPanels"]) == TYPE_DICTIONARY:
		var vt: Dictionary = pas["addSelfTokenOnVisitPanels"]
		var pan_cnt: float = clampf(float((vt.get("panelIds", []) as Array).size()), 1.0, 4.0)
		score += maxf(1.4, nights * (0.55 + pan_cnt * 0.12)) * float(vt.get("amount", 1)) * 3.3

	if pas.has("onTrustTalkReward"):
		score += maxf(1.4, nights * 0.80) * 3.5

	if pas.has("onAnyItemTokenGained"):
		score += maxf(1.5, nights) * 3.4

	if pas.has("tokenRedeemBonus"):
		score += maxf(1.4, nights * 0.85) * float(pas["tokenRedeemBonus"]) * 3.2

	if pas.has("onBuildAutonomySeat"):
		score += maxf(1.3, nights * 0.70) * 4.5

	if pas.has("onPersonPanelTalk"):
		score += maxf(1.4, nights * 0.80) * 3.2

	if pas.has("onPersonPanelContact"):
		score += maxf(1.4, nights * 0.85) * 3.6

	if pas.has("onSanityLostGainStamina"):
		score += maxf(1.5, nights) * float(pas["onSanityLostGainStamina"]) * 2.2

	if pas.has("onSchemeOrAdvanceChaosGainHazard"):
		score += maxf(1.5, nights) * float(pas["onSchemeOrAdvanceChaosGainHazard"]) * 2.6

	if pas.has("onGainBonusTagTrigger"):
		score += maxf(1.5, nights) * 3.0

	if pas.has("standardActionDiscounts"):
		score += maxf(1.2, nights * 0.65) * 2.8

	if pas.has("buildRelationTrustDiscount"):
		score += maxf(1.2, nights * 0.75) * float(pas["buildRelationTrustDiscount"]) * 2.8

	if pas.has("onPlayMinCostDraw"):
		var min_bc: int = int((pas["onPlayMinCostDraw"] as Dictionary).get("minBaseCost", 16))
		var dr_mc: float = float((pas["onPlayMinCostDraw"] as Dictionary).get("drawCards", 1))
		var hi_in_hand: int = 0
		if include_hand_synergy:
			for raw_h in hand_ids:
				if int((engine._cards_by_id.get(String(raw_h), {}) as Dictionary).get("cost", 0)) >= min_bc:
					hi_in_hand += 1
		score += (maxf(1.3, nights * 0.50) + float(hi_in_hand) * 0.90) * dr_mc * 3.9

	if pas.has("onPlayTagTriggers"):
		for trig_raw in pas["onPlayTagTriggers"]:
			var trig: Dictionary = trig_raw as Dictionary
			var t_tags: Array = trig.get("tags", [])
			var per_trig_val: float = 2.2
			if trig.has("chooseOne"):
				per_trig_val = _score_effect_value(engine, player, {"chooseOne": trig["chooseOne"]}, nights, true)
			elif trig.has("reward"):
				var rw: Dictionary = trig["reward"]
				per_trig_val = float(rw.get("stamina", 0)) * 1.08 + float(rw.get("clue", 0)) * 2.55 + float(rw.get("hazard", 0)) * 2.35 + float(rw.get("psy", 0)) * 2.30 + float(rw.get("trust", 0)) * 2.50 + float(rw.get("bond", 0)) * 0.42 + float(rw.get("sanity", 0)) * 0.42 + float(rw.get("drawCards", 0)) * 3.9
			elif int(trig.get("autoChargeItemToken", 0)) > 0:
				per_trig_val = float(trig["autoChargeItemToken"]) * 3.1
			elif int(trig.get("autoDrawPerTokens", 0)) > 0:
				per_trig_val = (float(trig.get("addSelfTokens", 1)) / float(maxi(1, int(trig["autoDrawPerTokens"])))) * 3.9
			elif trig.has("addSelfTokens"):
				per_trig_val = float(trig["addSelfTokens"]) * 2.4
			elif int(trig.get("drawCards", 0)) > 0:
				per_trig_val = float(trig["drawCards"]) * 3.9
			elif int(trig.get("drawThenDiscard", 0)) > 0:
				per_trig_val = float(trig["drawThenDiscard"]) * 1.65
			elif int(trig.get("sanityGain", 0)) > 0:
				per_trig_val = float(trig["sanityGain"]) * 0.50
			elif int(trig.get("bondGain", 0)) > 0:
				per_trig_val = float(trig["bondGain"]) * 0.45
			var expected_plays: float = maxf(1.3, nights * (1.0 if t_tags.size() >= 2 else 0.60))
			if include_hand_synergy:
				var hand_matches: int = 0
				for raw_cid2 in hand_ids:
					var hc2: Dictionary = engine._cards_by_id.get(String(raw_cid2), {})
					var h_tags2: Array = hc2.get("tags", [])
					for tg_y in t_tags:
						if h_tags2.has(tg_y):
							hand_matches += 1
							break
				expected_plays += float(hand_matches) * 0.80
			score += per_trig_val * expected_plays

	if pas.has("nightHighSanityBonus"):
		if int(player.get("sanity", 70)) >= 72:
			score += maxf(1.0, nights) * 2.8
		else:
			score += 1.5

	return score


# ==================== 选牌与留牌统一估值 ====================

func _score_card_for_draft(engine: WhiteRoomEngine, player: Dictionary, card_id: String) -> float:
	if not engine._cards_by_id.has(card_id):
		return -50.0
	var card: Dictionary = engine._cards_by_id[card_id]
	var is_setup: bool = String(engine.get_phase()).begins_with("setup")
	var nights: float = 6.8 if is_setup else _expected_remaining_nights(engine)
	var pid: String = String(player.get("id", "p2"))
	var bond_strat: String = _determine_bond_strategy(engine, player)

	var cost_info: Dictionary = _compute_real_out_of_pocket_cost(engine, player, card, is_setup, nights)
	var score: float = 4.8 - float(cost_info["economic_cost"])

	if card.has("immediateEffect") and card["immediateEffect"] != null:
		score += _score_effect_value(engine, player, card["immediateEffect"], nights, true)

	if card.has("passive") and card["passive"] != null:
		score += _score_passive_value(engine, player, card["passive"], nights, not is_setup)

	if card.has("blueAction") and card["blueAction"] != null:
		var ba_dict: Dictionary = card["blueAction"]
		var ba_val: float = _score_effect_value(engine, player, ba_dict, nights, true)
		if ba_val > 0.0:
			score += ba_val * maxf(1.25, nights * 0.82)
			if nights >= 2.5 and (int(ba_dict.get("drawCards", 0)) > 0 or int(ba_dict.get("lookTopPickOne", 0)) > 0 or bool(ba_dict.get("peekTop2Pick1Free", false))):
				score += 5.2

	var aff_tags_c: Dictionary = _get_player_affinity_tags(engine, player)
	var hand_or_draft: Array = (player.get("draftedCards", []) as Array) if is_setup else (player.get("hand", []) as Array)
	if card.has("vp") and card["vp"] != null and typeof(card["vp"]) == TYPE_DICTIONARY:
		var vp_d: Dictionary = card["vp"]
		var vp_w: float = 4.5 if nights >= 3.5 else 5.8
		var mult_f: float = float(vp_d.get("multiplier", 1))
		score += float(vp_d.get("fixed", 0)) * vp_w
		if vp_d.has("perTag"):
			var raw_pt: Variant = vp_d["perTag"]
			var tg_k: String = ""
			var div_n: float = maxf(1.0, float(vp_d.get("divisor", 1)))
			if typeof(raw_pt) == TYPE_DICTIONARY:
				var pt_dict: Dictionary = raw_pt
				tg_k = String(pt_dict.get("tag", ""))
				div_n = maxf(1.0, float(pt_dict.get("divisor", pt_dict.get("per", div_n))))
			else:
				tg_k = String(raw_pt)
			var cur_tg_cnt: float = float(engine.count_player_tags(pid).get(tg_k, 0)) if not tg_k.is_empty() else 0.0
			var hand_tg_cnt: float = 0.0
			if not tg_k.is_empty():
				var self_cid_s: String = String(card.get("id", ""))
				for raw_hid in hand_or_draft:
					var hid_s: String = String(raw_hid)
					if hid_s != self_cid_s and engine._cards_by_id.has(hid_s):
						var h_cdef: Dictionary = engine._cards_by_id[hid_s]
						if String(h_cdef.get("type", "")) != "red":
							for raw_ht in h_cdef.get("tags", []):
								if String(raw_ht) == tg_k:
									hand_tg_cnt += 1.0
			var self_tg_add: float = 0.0
			if String(card.get("type", "")) != "red":
				for raw_st in card.get("tags", []):
					if String(raw_st) == tg_k:
						self_tg_add += 1.0
			var growth_rate: float = 1.35 if aff_tags_c.has(tg_k) else 0.72
			var est_end_tags: float = cur_tg_cnt + self_tg_add + hand_tg_cnt * 0.85 + nights * growth_rate
			score += (est_end_tags / div_n) * mult_f * vp_w
		if vp_d.has("perBond"):
			if bond_strat == "zero_bond" and nights < 3.5:
				score += 2.0
			else:
				var cur_b: float = float(player.get("bond", 40))
				var est_b: float = clampf(cur_b + nights * 7.8 + (16.0 if cur_b >= 20.0 else 0.0), 30.0, 98.0)
				var div_b: float = maxf(1.0, float(vp_d.get("perBond", 10)))
				score += (est_b / div_b) * mult_f * vp_w
		if vp_d.has("perSanity"):
			var cur_s: float = float(player.get("sanity", 65))
			var est_s: float = clampf(cur_s + nights * 3.5, 55.0, 95.0)
			var div_s: float = maxf(1.0, float(vp_d.get("perSanity", 12)))
			score += (est_s / div_s) * mult_f * vp_w
		if vp_d.has("perSettledEvent"):
			var cur_ev: float = float((player.get("settledEvents", []) as Array).size()) + (1.0 if String(card.get("type", "")) == "red" else 0.0)
			var hand_ev: float = 0.0
			for raw_he in hand_or_draft:
				if String((engine._cards_by_id.get(String(raw_he), {}) as Dictionary).get("type", "")) == "red":
					hand_ev += 0.85
			var est_ev: float = cur_ev + hand_ev + maxf(1.2, nights * 0.90)
			var div_ev: float = maxf(1.0, float(vp_d.get("perSettledEvent", 2)))
			score += (est_ev / div_ev) * mult_f * vp_w
		if vp_d.has("perAllAutonomySeats"):
			var cur_all_seats: float = 0.0
			var pans_a: Dictionary = engine.state.get("autonomyPanels", {})
			for pk_a in pans_a.keys():
				cur_all_seats += float(((pans_a[pk_a] as Dictionary).get("seats", []) as Array).size())
			var est_all_seats: float = cur_all_seats + maxf(2.0, nights * 1.0)
			score += (est_all_seats / maxf(1.0, float(vp_d["perAllAutonomySeats"]))) * mult_f * vp_w
		if vp_d.has("perOwnAutonomySeats"):
			var cur_own_seats: float = 0.0
			var pans_o: Dictionary = engine.state.get("autonomyPanels", {})
			for pk_o in pans_o.keys():
				cur_own_seats += float(engine._count_pid_in_seats((pans_o[pk_o] as Dictionary).get("seats", []), pid))
			var est_own_seats: float = cur_own_seats + maxf(1.3, nights * 0.60)
			score += (est_own_seats / maxf(1.0, float(vp_d["perOwnAutonomySeats"]))) * mult_f * vp_w
		if vp_d.has("perSelfToken"):
			score += maxf(2.0, nights * 0.90) * mult_f * vp_w

	var req_pen: float = _estimate_requirement_penalty(engine, player, card, is_setup)
	score -= req_pen

	var c_tags: Array = card.get("tags", [])
	if String(card.get("type", "")) != "red":
		var needed_prereq: Dictionary = _get_needed_prereq_tags_in_pool(engine, player)
		for tg_step in c_tags:
			var tgs_str: String = String(tg_step)
			if needed_prereq.has(tgs_str):
				score += 3.0
			elif aff_tags_c.has(tgs_str):
				score += 1.4

	var active_roles: Array = engine._get_player_roles(player)
	if not active_roles.is_empty():
		for r in active_roles:
			score += _role_tag_synergy_bonus(String(r["id"]), c_tags, 1.0)
	else:
		var cand_role_ids: Array = player.get("draftedRoles", [])
		var weight_r: float = 0.85
		if cand_role_ids.is_empty():
			cand_role_ids = player.get("initialDealtRoles", [])
			weight_r = 0.55
		for raw_rid in cand_role_ids:
			score += _role_tag_synergy_bonus(String(raw_rid), c_tags, weight_r)

		var cand_tal_ids: Array = player.get("draftedTalents", [])
		if cand_tal_ids.is_empty():
			cand_tal_ids = player.get("initialDealtTalents", [])
		for raw_tid in cand_tal_ids:
			var tid_s: String = String(raw_tid)
			if engine._talents_by_id.has(tid_s):
				var t_tags: Array = engine._talents_by_id[tid_s].get("tags", [])
				for tg in t_tags:
					if c_tags.has(tg):
						score += 0.9

	return score


func _role_tag_synergy_bonus(rid: String, c_tags: Array, weight: float) -> float:
	if rid == "R01" and c_tags.has("truth"):
		return 3.3 * weight
	if rid == "R02" and (c_tags.has("psy") or c_tags.has("bond")):
		return 3.2 * weight
	if rid == "R04" and c_tags.has("psy"):
		return 2.6 * weight
	if rid == "R05" and c_tags.has("trust"):
		return 3.1 * weight
	if rid == "R06" and c_tags.has("scheme"):
		return 3.0 * weight
	if rid == "R07" and c_tags.has("outside"):
		return 3.0 * weight
	if rid == "R08" and (c_tags.has("item") or c_tags.has("place")):
		return 3.0 * weight
	return 0.0


func _score_talent(engine: WhiteRoomEngine, player: Dictionary, talent_id: String) -> float:
	if not engine._talents_by_id.has(talent_id):
		return 0.0
	var tal: Dictionary = engine._talents_by_id[talent_id]
	var eff: Dictionary = tal.get("effect", {})
	var score: float = _score_effect_value(engine, player, eff, 7.0, true)
	var t_tags: Array = tal.get("tags", [])
	score += float(t_tags.size()) * 1.6
	for cid in player.get("draftedCards", []):
		var cs: String = String(cid)
		if engine._cards_by_id.has(cs):
			var c_req: Dictionary = engine._cards_by_id[cs].get("requirements", {})
			if int(c_req.get("minTruth", 0)) > 0 and t_tags.has("truth"):
				score += 2.5
			if int(c_req.get("minBond", 0)) > 0 and (eff.has("bondGain") or t_tags.has("bond")):
				score += 1.9
	return score


func _score_role(engine: WhiteRoomEngine, player: Dictionary, role_id: String) -> float:
	if not engine._roles_by_id.has(role_id):
		return 0.0
	var r: Dictionary = engine._roles_by_id[role_id]
	var score: float = float(r.get("startingStamina", 40)) * 0.92 + float(r.get("startingSanity", 70)) * 0.22
	var s_attrs: Dictionary = r.get("startingAttributes", {})
	for ak in s_attrs.keys():
		score += float(s_attrs[ak]) * 11.8
	var s_res: Dictionary = r.get("startingResources", {})
	for rk in s_res.keys():
		score += float(s_res[rk]) * 2.7
	match role_id:
		"R04": score += 14.5
		"R02": score += 13.5
		"R05": score += 12.2
		"R01": score += 12.0
		"R08": score += 11.2
		"R03": score += 11.0
		"R06": score += 10.5
		"R07": score += 10.2
	for cid in player.get("draftedCards", []):
		var cs: String = String(cid)
		if engine._cards_by_id.has(cs):
			var c_tags: Array = engine._cards_by_id[cs].get("tags", [])
			score += _role_tag_synergy_bonus(role_id, c_tags, 0.90)
	return score


# ==================== 轮抽与晨间留牌决策 ====================

func _step_card_draft(engine: WhiteRoomEngine, player: Dictionary, phase: String) -> Dictionary:
	var pid: String = String(player["id"])
	var pack: Array = player["draftPack"]
	var opp: Dictionary = _get_opponent_player(engine, pid)
	var can_hate_draft: bool = (not opp.is_empty()) and pack.size() >= 2
	var best_cid: String = String(pack[0])
	var best_sc: float = -9999.0
	var keep_floor: float = 4.5 if phase == "morning_draft" else 3.8
	for cid in pack:
		var cs: String = String(cid)
		var my_raw: float = _score_card_for_draft(engine, player, cs)
		var total_sc: float = my_raw
		if can_hate_draft:
			var my_keep: float = maxf(0.0, my_raw - keep_floor)
			var opp_raw: float = _score_card_for_draft(engine, opp, cs)
			var opp_keep: float = maxf(0.0, opp_raw - keep_floor)
			var c_def_h: Dictionary = engine._cards_by_id.get(cs, {})
			var pas_h: Dictionary = c_def_h.get("passive", {}) if c_def_h.get("passive") != null else {}
			var is_opp_god_bomb: bool = opp_raw >= 23.0 and (pas_h.has("globalCardDiscount") or pas_h.has("tagDiscounts") or pas_h.has("anyTagDiscounts") or pas_h.has("onPlayTagTriggers") or (c_def_h.has("vp") and c_def_h["vp"] != null and not (c_def_h["vp"] as Dictionary).is_empty()))
			var hate_mult: float = (0.64 if phase == "morning_draft" else 0.46) if is_opp_god_bomb else 0.32
			total_sc = my_keep * 1.12 + opp_keep * hate_mult + my_raw * 0.06
		if total_sc > best_sc:
			best_sc = total_sc
			best_cid = cs
	var res: Dictionary = engine.submit_morning_draft_pick(pid, best_cid) if phase == "morning_draft" else engine.submit_draft_pick(pid, best_cid)
	return {
		"ok": bool(res.get("ok", false)),
		"acted": bool(res.get("ok", false)),
		"action_type": "draft_pick",
		"picked_id": best_cid,
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}


func _step_talent_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var pack: Array = player["draftPack"]
	var best_tid: String = String(pack[0])
	var best_sc: float = -9999.0
	for tid in pack:
		var ts: String = String(tid)
		var sc: float = _score_talent(engine, player, ts)
		if sc > best_sc:
			best_sc = sc
			best_tid = ts
	var res: Dictionary = engine.submit_draft_pick(pid, best_tid)
	return {
		"ok": bool(res.get("ok", false)),
		"acted": bool(res.get("ok", false)),
		"action_type": "draft_talent",
		"picked_id": best_tid,
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}


func _step_role_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var pack: Array = player["draftPack"]
	var best_rid: String = String(pack[0])
	var best_sc: float = -9999.0
	for rid in pack:
		var rs: String = String(rid)
		var sc: float = _score_role(engine, player, rs)
		if sc > best_sc:
			best_sc = sc
			best_rid = rs
	var res: Dictionary = engine.submit_draft_pick(pid, best_rid)
	return {
		"ok": bool(res.get("ok", false)),
		"acted": bool(res.get("ok", false)),
		"action_type": "draft_role",
		"picked_id": best_rid,
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}


func _step_setup_loadout(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var dual_role: bool = bool(engine.state.get("dualRoleMode", false))
	var drafted_roles: Array = player["draftedRoles"]
	var drafted_talents: Array = player["draftedTalents"]
	var drafted_cards: Array = player["draftedCards"]

	var scored_talents: Array[Dictionary] = []
	for tid in drafted_talents:
		var ts: String = String(tid)
		scored_talents.append({"id": ts, "score": _score_talent(engine, player, ts)})
	scored_talents.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)
	var req_tal_cnt: int = mini(int(engine._balance.get("setupPickTalentsCount", 2)), scored_talents.size())
	var chosen_talents: Array = []
	for i in range(req_tal_cnt):
		chosen_talents.append(String(scored_talents[i]["id"]))

	var chosen_roles: Array = []
	if dual_role and drafted_roles.size() >= 2:
		var best_pair_sc: float = -9999.0
		for i in range(drafted_roles.size()):
			for j in range(i + 1, drafted_roles.size()):
				var pair: Array = [String(drafted_roles[i]), String(drafted_roles[j])]
				var prev: Dictionary = engine.preview_setup_loadout(pid, pair, chosen_talents, [])
				if not bool(prev.get("ok", false)):
					continue
				var p_sc: float = _score_role(engine, player, String(pair[0])) + _score_role(engine, player, String(pair[1]))
				if int(prev.get("starting_stamina", 0)) < 32:
					p_sc -= 18.0
				if p_sc > best_pair_sc:
					best_pair_sc = p_sc
					chosen_roles = pair
		if chosen_roles.is_empty():
			chosen_roles = [String(drafted_roles[0]), String(drafted_roles[1])]
	else:
		var best_r_sc: float = -9999.0
		for rid in drafted_roles:
			var rs: String = String(rid)
			var r_sc: float = _score_role(engine, player, rs)
			if r_sc > best_r_sc:
				best_r_sc = r_sc
				chosen_roles = [rs]

	var base_preview: Dictionary = engine.preview_setup_loadout(pid, chosen_roles, chosen_talents, [])
	var preview_player: Dictionary = base_preview.get("player", player)
	var start_sta: int = int(base_preview.get("starting_stamina", 40))
	var buy_cost_each: int = int(engine._balance.get("cardBuyCost", 3))

	var scored_cards: Array[Dictionary] = []
	for cid in drafted_cards:
		var cs: String = String(cid)
		var c_def: Dictionary = engine._cards_by_id.get(cs, {})
		var c_sc: float = _score_card_for_draft(engine, preview_player, cs)
		if c_def.has("immediateEffect") and (c_def["immediateEffect"] as Dictionary).has("attributes"):
			c_sc += 3.8
		if c_def.has("passive"):
			c_sc += 3.0
		var c_info: Dictionary = _compute_real_out_of_pocket_cost(engine, preview_player, c_def, true, 6.8)
		scored_cards.append({"id": cs, "score": c_sc, "cash_cost": int(round(float(c_info["cash_stamina_need"])))})
	scored_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var keep_cards: Array = []
	var rem_sta: int = start_sta
	var planned_d1_cash_cost: int = 0
	for item in scored_cards:
		if keep_cards.size() >= 8:
			break
		var it_sc0: float = float(item["score"])
		var min_keep_sc: float = 5.4 + float(keep_cards.size()) * (0.78 if it_sc0 >= 15.5 else 1.08)
		if it_sc0 < min_keep_sc:
			break
		var after_buy_sta: int = rem_sta - buy_cost_each
		if after_buy_sta < 17 and keep_cards.size() >= 4:
			break
		if keep_cards.size() >= 6 and it_sc0 < 14.5 and after_buy_sta < maxi(17, int(float(planned_d1_cash_cost) * 0.35)):
			break
		if rem_sta >= buy_cost_each:
			keep_cards.append(String(item["id"]))
			rem_sta -= buy_cost_each
			planned_d1_cash_cost += int(item["cash_cost"])

	var res: Dictionary = engine.confirm_setup_loadout(pid, chosen_roles, chosen_talents, keep_cards)
	return {
		"ok": bool(res.get("ok", false)),
		"acted": bool(res.get("ok", false)),
		"action_type": "confirm_setup",
		"role_ids": chosen_roles,
		"talent_ids": chosen_talents,
		"keep_card_ids": keep_cards,
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}


func _step_morning_buy(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var cands: Array = player["morningCandidates"]
	var cur_sta: int = int((player["resources"] as Dictionary)["stamina"])
	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))
	var cur_day: int = int(engine.state.get("day", 2))
	var mode: String = String(engine.state.get("mode", "solo"))
	var hand_arr: Array = player["hand"]
	var nights: float = _expected_remaining_nights(engine)

	# 按扣除异能与信赖抵扣后的真实自付体力计算手牌留费，绝不因手握异能大牌而错误放弃晨间买牌
	var playable_in_hand: int = 0
	var cash_needs: Array[int] = []
	for h_raw in hand_arr:
		var h_cid: String = String(h_raw)
		if engine._cards_by_id.has(h_cid):
			var hc: Dictionary = engine._cards_by_id[h_cid]
			var r_chk: Dictionary = engine._check_card_requirements(engine.state, player, hc)
			if bool(r_chk.get("ok", false)):
				playable_in_hand += 1
				var c_inf: Dictionary = _compute_real_out_of_pocket_cost(engine, player, hc, false, nights)
				cash_needs.append(maxi(0, int(round(float(c_inf["cash_stamina_need"])))))
	cash_needs.sort()
	var top_hand_sta_need: int = 0
	for idx_c in range(mini(2, cash_needs.size())):
		top_hand_sta_need += cash_needs[idx_c]

	var base_reserve: int = 16 if (mode == "solo" and cur_day >= 5) else (10 if cur_day >= 6 else 9)
	var reserve_sta: int = maxi(base_reserve, mini(20, top_hand_sta_need))
	var base_min_sc: float = 9.5 if (mode == "solo" and cur_day >= 7) else (5.6 if cur_day >= 6 else 4.8)
	var wealth_bonus: float = clampf(float(cur_sta - 24) * 0.28, 0.0, 8.5)
	if cur_sta >= 36 and playable_in_hand <= 2:
		wealth_bonus += 2.5
	var hand_bloat_tax: float = float(maxi(0, hand_arr.size() - 6)) * 1.0 + float(maxi(0, playable_in_hand - 3)) * 0.75 - wealth_bonus

	var scored: Array[Dictionary] = []
	for cid in cands:
		var cs: String = String(cid)
		scored.append({"id": cs, "score": _score_card_for_draft(engine, player, cs)})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var buy_ids: Array = []
	var rem_sta: int = cur_sta
	for item in scored:
		var it_sc: float = float(item["score"])
		var is_core_bomb: bool = it_sc >= 15.0
		var floor_sc: float = 2.2 if (rem_sta >= 34 and playable_in_hand + buy_ids.size() <= 3) else 3.5
		var dynamic_min: float = maxf(floor_sc, base_min_sc + (hand_bloat_tax * 0.35 if is_core_bomb else hand_bloat_tax) + float(buy_ids.size()) * 1.10)
		if it_sc < dynamic_min:
			break
		var eff_reserve: int = maxi(6, reserve_sta - 6) if (is_core_bomb or rem_sta >= 34) else reserve_sta
		if rem_sta - buy_cost < eff_reserve and (not buy_ids.is_empty() or playable_in_hand >= 2 or mode == "solo"):
			break
		if rem_sta >= buy_cost:
			buy_ids.append(String(item["id"]))
			rem_sta -= buy_cost

	var res: Dictionary = engine.submit_morning_buy(pid, buy_ids)
	return {
		"ok": bool(res.get("ok", false)),
		"acted": bool(res.get("ok", false)),
		"action_type": "morning_buy",
		"buy_card_ids": buy_ids,
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}


# ==================== 待决子步骤智能响应 ====================

func _score_map_node_choice(engine: WhiteRoomEngine, player: Dictionary, node_id: String) -> float:
	if not engine._map_nodes_by_id.has(node_id):
		return -999.0
	var nd: Dictionary = engine._map_nodes_by_id[node_id]
	var ring: int = int(nd.get("ring", 1))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var score: float = 15.0 if int(tracks.get("route", 0)) < 12 else 4.0
	score += float(ring) * 3.4 + float(nd.get("vp", 0)) * 4.4

	if nd.has("reward"):
		score += _score_effect_value(engine, player, nd["reward"], _expected_remaining_nights(engine), false) * 1.20

	var owners: Dictionary = engine.state.get("mapNodeOwners", {})
	for nb_id in nd.get("neighbors", []):
		var nbs: String = String(nb_id)
		if not owners.has(nbs) and engine._map_nodes_by_id.has(nbs):
			var nb_ring: int = int(engine._map_nodes_by_id[nbs].get("ring", 1))
			if nb_ring > ring:
				score += 2.8

	var san_cost: int = engine.get_map_node_sanity_cost(node_id, 0)
	if san_cost > 0:
		var after_san: int = int(player["sanity"]) - san_cost
		var has_r03: bool = (player.get("roleIds", []) as Array).has("R03")
		if after_san <= 0:
			score -= 90.0
		elif after_san < 18:
			score -= float(san_cost) * 2.0
		else:
			score -= float(san_cost) * (0.55 if has_r03 else 1.05)
	else:
		score += 9.5

	return score


func _pick_best_map_node(engine: WhiteRoomEngine, player: Dictionary, valid_ids: Array) -> String:
	if valid_ids.is_empty():
		return ""
	var best_nid: String = String(valid_ids[0])
	var best_sc: float = -9999.0
	for nid in valid_ids:
		var ns: String = String(nid)
		var sc: float = _score_map_node_choice(engine, player, ns)
		if sc > best_sc:
			best_sc = sc
			best_nid = ns
	return best_nid


func _resolve_ai_prompt(engine: WhiteRoomEngine, player: Dictionary, prompt: Dictionary) -> Dictionary:
	var p_kind: String = String(prompt.get("kind", ""))
	var payload: Dictionary = {}

	if p_kind == "discard_hand":
		var need_cnt: int = int(prompt.get("count", 1))
		var scored_h: Array[Dictionary] = []
		for cid in player["hand"]:
			var cs: String = String(cid)
			scored_h.append({"id": cs, "score": _score_card_for_draft(engine, player, cs)})
		scored_h.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["score"]) < float(b["score"])
		)
		var disc_ids: Array = []
		for i in range(mini(need_cnt, scored_h.size())):
			disc_ids.append(String(scored_h[i]["id"]))
		payload = {"card_ids": disc_ids}

	elif p_kind == "salvage_discard" or p_kind == "peek_two_pick_one":
		var cands: Array = prompt.get("candidate_card_ids", [])
		var best_cid: String = String(cands[0]) if not cands.is_empty() else ""
		var best_sc: float = -9999.0
		for cid in cands:
			var cs: String = String(cid)
			var sc: float = _score_card_for_draft(engine, player, cs)
			if sc > best_sc:
				best_sc = sc
				best_cid = cs
		payload = {"card_id": best_cid}

	elif p_kind == "peek_buy_top":
		var cands_b: Array = prompt.get("card_ids", [])
		var b_cost: int = int(prompt.get("buy_cost", 3))
		var rem_sta: int = int((player["resources"] as Dictionary)["stamina"])
		var scored_b: Array[Dictionary] = []
		for cid in cands_b:
			var cs: String = String(cid)
			scored_b.append({"id": cs, "score": _score_card_for_draft(engine, player, cs)})
		scored_b.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["score"]) > float(b["score"])
		)
		var buy_list: Array = []
		for item in scored_b:
			var b_sc: float = float(item["score"])
			if rem_sta >= b_cost and ((b_sc >= 5.2 and rem_sta - b_cost >= 4) or b_sc >= 14.0):
				buy_list.append(String(item["id"]))
				rem_sta -= b_cost
		payload = {"buy_card_ids": buy_list}

	elif p_kind == "light_map_node":
		var v_nodes: Array = prompt.get("valid_node_ids", [])
		payload = {"node_id": _pick_best_map_node(engine, player, v_nodes)}

	elif p_kind == "place_item_token":
		var v_cards: Array = prompt.get("valid_card_ids", [])
		var add_toks_p: int = int(prompt.get("tokens_to_add", 1))
		var best_tcid: String = String(v_cards[0]) if not v_cards.is_empty() else ""
		var best_tsc: float = -999.0
		var c_toks: Dictionary = player.get("cardTokens", {})
		for cid in v_cards:
			var cs: String = String(cid)
			var card: Dictionary = engine._cards_by_id.get(cs, {})
			var cur_t: int = int(c_toks.get(cs, 0))
			var tsc: float = 1.0
			var auto_n: int = engine._get_card_auto_draw_per_tokens(cs)
			if auto_n > 0:
				tsc += 6.8 if (cur_t + add_toks_p >= auto_n) else 4.4
			if card.has("vp") and card["vp"] != null and (card["vp"] as Dictionary).has("perSelfToken"):
				var vp_d_t: Dictionary = card["vp"]
				var per_t: int = maxi(1, int(vp_d_t.get("perSelfToken", 2)))
				if not vp_d_t.has("maxTotal") or cur_t < int(vp_d_t["maxTotal"]) * per_t:
					tsc += 5.8
			if card.has("blueAction") and card["blueAction"] != null and (card["blueAction"] as Dictionary).has("spendSelfTokens"):
				tsc += 4.6
			if card.has("tokenRedeem") and card["tokenRedeem"] != null:
				tsc += float(engine._get_effective_stamina_per_token(player, card)) * 1.05
			if tsc > best_tsc:
				best_tsc = tsc
				best_tcid = cs
		payload = {"card_id": best_tcid}

	elif p_kind == "free_relation":
		var v_pans: Array = prompt.get("valid_panel_ids", [])
		var best_pan: String = String(v_pans[0]) if not v_pans.is_empty() else ""
		var best_psc: float = -999.0
		var prio_map: Dictionary = {
			"teacher_ye": 24.0,
			"wooden_cabin": 21.5,
			"nurse": 20.5,
			"sky_tree": 19.8,
			"kishimoto": 18.8,
			"liulan": 18.2,
			"yangdai": 17.8
		}
		for pan_id in v_pans:
			var ps: String = String(pan_id)
			var psc: float = float(prio_map.get(ps, 10.0))
			if psc > best_psc:
				best_psc = psc
				best_pan = ps
		payload = {"panel_id": best_pan}

	elif p_kind == "choose_effect":
		var opts: Array = prompt.get("options", [])
		var best_oid: String = String(opts[0]["id"]) if not opts.is_empty() else ""
		var best_osc: float = -9999.0
		var nights: float = _expected_remaining_nights(engine)
		for o in opts:
			var osc: float = _score_effect_value(engine, player, o.get("effect", {}), nights, false)
			if osc > best_osc:
				best_osc = osc
				best_oid = String(o["id"])
		payload = {"option_id": best_oid}

	elif p_kind == "choose_burst_amount":
		var b_max: int = int(prompt.get("max", 3))
		var b_min: int = int(prompt.get("min", 3))
		var chosen_amt: int = maxi(b_min, b_max)
		payload = {"amount": chosen_amt}

	var res: Dictionary = engine.resolve_pending_prompt(payload)
	return {
		"ok": bool(res.get("ok", false)),
		"acted": bool(res.get("ok", false)),
		"action_type": "resolve_prompt",
		"prompt_kind": p_kind,
		"payload": payload,
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}


# ==================== 日间行动综合精算与五阶段排序 ====================

func _build_smart_payment_plan(engine: WhiteRoomEngine, player: Dictionary, card_id: String, check_info: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var max_plan: Dictionary = check_info.get("max_offset_plan", check_info["auto_plan"])
	var p_res: Dictionary = player["resources"]
	var cur_trust: int = int(p_res["trust"])
	var cur_psy: int = int(p_res["psy"])
	var nights: float = _expected_remaining_nights(engine)

	# 仅当剩余轮次充裕、刚好握有 3~4 信赖且存在可立即建交的人物面板时，才保留 3 信赖建交，其余一律积极抵扣出牌
	var reserve_trust_amt: int = 0
	if int(max_plan.get("trust", 0)) > 0 and nights >= 2.2 and cur_trust >= 3 and cur_trust <= 4:
		for pan_id in ["teacher_ye", "nurse", "kishimoto", "liulan", "yangdai"]:
			var p_info: Dictionary = engine.get_panel_action_info(pid, pan_id)
			if bool(p_info.get("ok", false)) and bool(p_info.get("can_build_seat_primary", false)):
				reserve_trust_amt = 3
				break

	var target_psy: int = int(max_plan.get("psy", 0))
	var target_trust: int = mini(int(max_plan.get("trust", 0)), maxi(0, cur_trust - reserve_trust_amt))
	if (player.get("roleIds", []) as Array).has("R04") and not (player.get("activatedRolesToday", []) as Array).has("R04") and cur_psy - target_psy < 1:
		target_psy = maxi(0, cur_psy - 1)

	if target_psy != int(max_plan.get("psy", 0)) or target_trust != int(max_plan.get("trust", 0)):
		var alt: Dictionary = engine.compute_payment_plan(pid, card_id, target_psy, target_trust)
		if bool(alt.get("ok", false)) and int(p_res["stamina"]) - int(alt["stamina"]) >= 6:
			return alt["plan"]

	return max_plan


func _estimate_immediate_stamina_gain(engine: WhiteRoomEngine, player: Dictionary, eff: Dictionary) -> float:
	if eff.is_empty():
		return 0.0
	var gain: float = 0.0
	if eff.has("resourcesGain"):
		gain += float((eff["resourcesGain"] as Dictionary).get("stamina", 0))
	if eff.has("scaledGain"):
		var sg: Dictionary = eff["scaledGain"]
		if not sg.has("attribute") and String(sg.get("resource", "stamina")) == "stamina":
			var f_sta: int = engine._compute_scaled_gain_factor(engine.state, player, sg)
			gain += float(f_sta) * float(sg.get("amount", 0))
	return gain


func _score_play_card_now(engine: WhiteRoomEngine, player: Dictionary, card_id: String, check_info: Dictionary, pace_track_bias: float = 0.0) -> float:
	var card: Dictionary = engine._cards_by_id[card_id]
	var nights: float = _expected_remaining_nights(engine)
	var is_final_closing: bool = nights <= 0.05
	var plan: Dictionary = _build_smart_payment_plan(engine, player, card_id, check_info)
	var sta_paid: float = float(plan.get("stamina", 0))
	var psy_paid: float = float(plan.get("psy", 0))
	var trust_paid: float = float(plan.get("trust", 0))
	var p_res: Dictionary = player.get("resources", {})
	var bond_strat: String = _determine_bond_strategy(engine, player)

	# 异能与富余信赖在出牌时按低机会成本扣费，促使人机果断把囤积的异能与信赖拍成高价值大牌
	var psy_w: float = 0.45 if is_final_closing else (0.75 if int(p_res.get("psy", 0)) >= 6 else 1.15)
	var trust_w: float = 0.65 if is_final_closing else (1.05 if int(p_res.get("trust", 0)) >= 6 else 1.65)
	var score: float = 35.0 - sta_paid * (0.52 if is_final_closing else 1.0) - psy_paid * psy_w - trust_paid * trust_w

	var has_closing_vp_gain: bool = false
	var imm_d: Dictionary = card.get("immediateEffect", {}) if card.get("immediateEffect") != null else {}
	if not imm_d.is_empty():
		score += _score_effect_value(engine, player, imm_d, nights, false) * 1.44
		if int(imm_d.get("expValue", 0)) > 0 or int(imm_d.get("lightMapNodes", 0)) > 0 or int(imm_d.get("lightOuterMapNodes", 0)) > 0 or (int(imm_d.get("bondGain", 0)) > 0 and bond_strat == "high_bond"):
			has_closing_vp_gain = true
		if imm_d.has("attributes") and nights >= 3.2:
			score += 9.5
		if imm_d.has("advanceAuthority") or imm_d.has("advanceChaos") or imm_d.has("lightMapNodes") or imm_d.has("lightOuterMapNodes"):
			score += pace_track_bias

		# 阶段一先手铁律：净赚体力的妥协/仪式牌、低费过牌滤抽牌优先在回合初段打出，先扩充弹药与体力池
		var imm_sta_gain: float = _estimate_immediate_stamina_gain(engine, player, imm_d)
		var hurts_high_bond: bool = (bond_strat == "high_bond") and int(imm_d.get("bondLose", 0)) >= 10
		if imm_sta_gain > sta_paid + 1.5 and not hurts_high_bond:
			score += 22.0
		if not is_final_closing and sta_paid <= 3.0 and (int(imm_d.get("drawCards", 0)) > 0 or int(imm_d.get("lookTopPickOne", 0)) > 0 or bool(imm_d.get("peekTop2Pick1Free", false))):
			score += 13.5

	if card.has("passive") and card["passive"] != null and not is_final_closing:
		var pas: Dictionary = card["passive"]
		score += _score_passive_value(engine, player, pas, nights, true) * 1.38
		# 阶段二引擎先手铁律：减费、打标触发器、汇率翻倍、游标/点图/访问叠标蓝核抢在同回合普通行动前先上桌
		if pas.has("globalCardDiscount") or pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
			score += 19.0
		if pas.has("onPlayTagTriggers"):
			score += 21.0
		if pas.has("psyRateBonus") or pas.has("trustRateBonus"):
			score += 15.0
		if pas.has("autonomyCursorBonus") or pas.has("onLightMapNode") or pas.has("discardStaminaBonus") or pas.has("addSelfTokenOnVisitPanels") or pas.has("onTrustTalkReward") or bool(pas.get("allowDuplicateAutonomySeat", false)):
			score += 13.5
		if pas.has("onPlayMinCostDraw"):
			score += 14.5

	if card.has("blueAction") and card["blueAction"] != null:
		var ba_dict_now: Dictionary = card["blueAction"]
		var ba_now: float = _score_effect_value(engine, player, ba_dict_now, nights, false)
		var ba_future: float = _score_effect_value(engine, player, ba_dict_now, nights, true)
		if ba_now > 0.0 or ba_future > 0.0:
			score += maxf(0.0, ba_now) * 1.15
			if not is_final_closing:
				score += maxf(0.0, ba_future) * maxf(0.8, nights * 0.72)

	if card.has("vp") and card["vp"] != null:
		var vp_val: int = engine._calculate_card_vp(player, card)
		var vp_spec_now: Dictionary = card["vp"]
		if String(card.get("type", "")) == "red" and int(vp_spec_now.get("perSettledEvent", 0)) > 0:
			var per_se: int = maxi(1, int(vp_spec_now["perSettledEvent"]))
			var ev_now: int = (player.get("settledEvents", []) as Array).size()
			vp_val += (int((ev_now + 1) / per_se) - int(ev_now / per_se)) * int(vp_spec_now.get("multiplier", 1))
		if vp_val > 0:
			has_closing_vp_gain = true
		var vp_now_w: float = 11.8 if is_final_closing else (4.6 if nights >= 3.5 else 7.2)
		score += float(vp_val) * vp_now_w
		if vp_spec_now.has("perSelfToken") and not is_final_closing:
			score += nights * 3.2 + 5.2

	var c_tags: Array = card.get("tags", [])
	var c_type: String = String(card.get("type", "green"))
	if c_type != "red" and c_tags.has("truth") and _is_award_funded(engine, "aw_truth"):
		score += 7.5
		has_closing_vp_gain = true
	if c_type != "red" and c_tags.has("bond") and _is_award_funded(engine, "aw_bond"):
		score += 7.5
		has_closing_vp_gain = true
	if c_type != "red" and (c_tags.has("sanity") or c_tags.has("freedom")) and _is_award_funded(engine, "aw_sanity"):
		score += 7.0
		has_closing_vp_gain = true
	if c_type != "red" and (c_tags.has("item") or c_tags.has("outside")) and _is_award_funded(engine, "aw_items"):
		score += 7.0
		has_closing_vp_gain = true
	if c_type == "red" and _is_award_funded(engine, "aw_events"):
		score += 7.5
		has_closing_vp_gain = true

	if is_final_closing and not has_closing_vp_gain:
		if int(imm_d.get("drawCards", 0)) <= 0 and int(imm_d.get("lookTopPickOne", 0)) <= 0 and _estimate_immediate_stamina_gain(engine, player, imm_d) <= sta_paid:
			score -= 23.0

	for entry in engine._get_player_passive_entries(player):
		var p_d: Dictionary = entry["passive"]
		if p_d.has("onPlayTagTriggers"):
			for trig in p_d["onPlayTagTriggers"]:
				for tg in c_tags:
					if (trig.get("tags", []) as Array).has(String(tg)):
						score += 2.2 if is_final_closing else 5.8
						break

	return score


func _collect_disposable_cards(engine: WhiteRoomEngine, player: Dictionary, max_keep_score: float = 4.5) -> Array[String]:
	var scored_low: Array[Dictionary] = []
	for raw_cid in player["hand"]:
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			continue
		var card: Dictionary = engine._cards_by_id[cid]
		var req_pen: float = _estimate_requirement_penalty(engine, player, card, false)
		var draft_sc: float = _score_card_for_draft(engine, player, cid)
		if req_pen >= 22.0 or draft_sc <= max_keep_score:
			scored_low.append({"id": cid, "score": draft_sc - req_pen * 0.5})
	scored_low.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)
	var out: Array[String] = []
	for item in scored_low:
		out.append(String(item["id"]))
	return out


func _step_day_action(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var cur_san: int = int(player["sanity"])
	var p_res: Dictionary = player["resources"]
	var cur_sta: int = int(p_res["stamina"])
	var cur_day: int = int(engine.state.get("day", 1))
	var mode: String = String(engine.state.get("mode", "solo"))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var sta_per_discard: int = maxi(1, engine.get_player_discard_stamina_gain(pid))

	# 0. 理智归零疯狂状态紧急脱困
	if cur_san <= 0:
		var std_list: Array[Dictionary] = engine.get_standard_actions_status(pid)
		var med_cost: int = 12
		var med_ok: bool = false
		var disc_ok: bool = false
		for st_a in std_list:
			if String(st_a["key"]) == "meditate":
				med_cost = int(st_a["cost"])
				med_ok = bool(st_a["ok"])
			elif String(st_a["key"]) == "discard_card":
				disc_ok = bool(st_a["ok"])
		if med_ok:
			var m_res: Dictionary = engine.perform_standard_action(pid, "meditate")
			return {"ok": bool(m_res["ok"]), "acted": true, "action_type": "standard_action", "action_key": "meditate", "phase": engine.get_phase(), "active_player_id": engine.get_active_player_id()}
		var hand_sz_mad: int = (player["hand"] as Array).size()
		if disc_ok and cur_sta + hand_sz_mad * sta_per_discard >= med_cost:
			var need_cards: int = ceili(float(med_cost - cur_sta) / float(sta_per_discard))
			var all_low: Array[String] = _collect_disposable_cards(engine, player, 999.0)
			var batch_ids: Array = []
			for i in range(mini(need_cards, all_low.size())):
				batch_ids.append(all_low[i])
			if not batch_ids.is_empty():
				var b_res: Dictionary = engine.perform_batch_discard_cards(pid, batch_ids)
				if bool(b_res.get("ok", false)):
					return {"ok": true, "acted": true, "action_type": "batch_discard", "phase": engine.get_phase(), "active_player_id": engine.get_active_player_id()}
		var p_mad: Dictionary = engine.pass_turn(pid)
		return {"ok": bool(p_mad["ok"]), "acted": true, "action_type": "pass_turn", "phase": engine.get_phase(), "active_player_id": engine.get_active_player_id()}

	var candidates: Array[Dictionary] = []
	var route_max: int = int(engine._balance.get("routeMax", 12))
	var auth_max: int = int(engine._balance.get("authorityMax", 8))
	var chaos_max: int = int(engine._balance.get("chaosMax", 14))
	var core_auth_req: int = int(engine._balance.get("coreRingAuthorityReq", 6))
	var rem_route: int = maxi(0, route_max - int(tracks["route"]))
	var rem_auth: int = maxi(0, auth_max - int(tracks["authority"]))
	var rem_chaos: int = maxi(0, chaos_max - int(tracks["chaos"]))
	var rem_total_tracks: int = rem_route + rem_auth + rem_chaos
	var nights_rem: float = _expected_remaining_nights(engine)
	var vp_lead: int = _get_live_vp_lead(engine, pid)
	var opp_player: Dictionary = _get_opponent_player(engine, pid)
	var opp_passed: bool = opp_player.is_empty() or bool(opp_player.get("passedToday", false))
	var hand_sz: int = (player["hand"] as Array).size()

	# 分差控速偏置：领先时加速推满三轨锁定胜局，落后且临近终局时拒绝替对手推门自杀
	var pace_track_bias: float = 0.0
	if mode != "solo":
		if vp_lead >= 5 and rem_total_tracks <= 9:
			pace_track_bias = 16.0
		elif vp_lead <= -4 and rem_total_tracks <= 3:
			pace_track_bias = -72.0
		elif vp_lead <= -3 and rem_total_tracks <= 7:
			pace_track_bias = -24.0

	# 单次扫描手牌并缓存可打评分与付款方案，杜绝重复精算开销
	var playable_engine_in_hand: bool = false
	var playable_map_passive_in_hand: bool = false
	var playable_cursor_or_visit_passive_in_hand: bool = false
	var has_any_playable_card: bool = false
	var has_good_playable_card: bool = false
	var cached_hand_checks: Dictionary = {}
	var cached_play_scores: Dictionary = {}

	for h_raw2 in player["hand"]:
		var hc_id: String = String(h_raw2)
		var hc_chk: Dictionary = engine.can_play_card(pid, hc_id)
		cached_hand_checks[hc_id] = hc_chk
		if bool(hc_chk["ok"]):
			has_any_playable_card = true
			var hc_def: Dictionary = engine._cards_by_id.get(hc_id, {})
			var hc_imm: Dictionary = hc_def.get("immediateEffect", {}) if hc_def.get("immediateEffect") != null else {}
			var hc_pas: Dictionary = hc_def.get("passive", {}) if hc_def.get("passive") != null else {}
			if hc_imm.has("attributes") or not hc_pas.is_empty() or hc_def.get("blueAction") != null:
				playable_engine_in_hand = true
			if hc_pas.has("onLightMapNode"):
				playable_map_passive_in_hand = true
			if hc_pas.has("autonomyCursorBonus") or hc_pas.has("addSelfTokenOnVisitPanels") or hc_pas.has("onTrustTalkReward"):
				playable_cursor_or_visit_passive_in_hand = true
			var p_sc_cached: float = _score_play_card_now(engine, player, hc_id, hc_chk, pace_track_bias)
			cached_play_scores[hc_id] = p_sc_cached
			if p_sc_cached >= 46.0:
				has_good_playable_card = true

	# ==================== 阶段 1A：抢先宣告里程碑 ====================
	var raw_ms_list: Variant = engine.state.get("claimedMilestones", [])
	var claimed_cnt: int = (raw_ms_list as Array).size() if typeof(raw_ms_list) == TYPE_ARRAY else 0
	var opp_threatens_ms: bool = false
	if mode != "solo" and not opp_player.is_empty():
		var opp_id_ms: String = String(opp_player.get("id", ""))
		for opp_ms in engine.get_milestones_status(opp_id_ms):
			if bool(opp_ms.get("requirement_met", false)):
				opp_threatens_ms = true
				break
	for ms in engine.get_milestones_status(pid):
		if bool(ms["ok"]):
			if mode != "solo":
				var ms_urg: float = 106.0 if (claimed_cnt == 2 or opp_threatens_ms) else (94.0 if cur_day >= 4 or cur_sta >= 22 else 56.0)
				candidates.append({"score": ms_urg, "kind": "claim_milestone", "id": String(ms["id"])})
			elif rem_total_tracks == 0 or (rem_total_tracks <= 2 and cur_sta >= 26):
				candidates.append({"score": 86.0, "kind": "claim_milestone", "id": String(ms["id"])})
		elif mode != "solo" and claimed_cnt < 3 and bool(ms.get("requirement_met", false)) and cur_sta < 8:
			var gap_ms: int = 8 - cur_sta
			var disp_ms: Array[String] = _collect_disposable_cards(engine, player, 7.5)
			var need_disc_ms: int = ceili(float(gap_ms) / float(sta_per_discard))
			if disp_ms.size() >= need_disc_ms and need_disc_ms <= 4:
				var pick_d: Array = []
				for k in range(need_disc_ms):
					pick_d.append(disp_ms[k])
				candidates.append({"score": 94.0, "kind": "batch_discard", "card_ids": pick_d})

	# ==================== 阶段 1B：免费过牌/爆发换费/标记兑现主动技能优先开火 ====================
	for sk in engine.get_activatable_skills(pid):
		if not bool(sk["ok"]):
			continue
		var sk_kind: String = String(sk["kind"])
		var sk_id: String = String(sk["id"])
		if sk_kind == "token_redeem":
			var c_def: Dictionary = engine._cards_by_id.get(sk_id, {})
			if not c_def.has("vp") or c_def["vp"] == null or not (c_def["vp"] as Dictionary).has("perSelfToken"):
				candidates.append({"score": 88.0, "kind": "redeem_tokens", "id": sk_id})
		elif sk_kind == "role_action":
			var r_eff: Dictionary = sk.get("effect", {})
			var net_r: float = _score_effect_value(engine, player, r_eff, nights_rem, false)
			var r_sc: float = (50.0 + net_r * 1.50) if not r_eff.is_empty() else 62.0
			var r_draws: bool = int(r_eff.get("drawCards", 0)) > 0 or int(r_eff.get("lookTopPickOne", 0)) > 0 or bool(r_eff.get("peekTop2Pick1Free", false))
			if r_draws and (rem_total_tracks > 0 or cur_sta >= 6):
				r_sc += 26.0
			if r_sc > 22.0:
				candidates.append({"score": r_sc, "kind": "role_action", "id": sk_id})
		elif sk_kind == "blue_action":
			var b_eff: Dictionary = sk.get("effect", {})
			var net_b: float = _score_effect_value(engine, player, b_eff, nights_rem, false)
			if net_b > 0.4:
				var b_sc: float = 44.0 + net_b * 1.50
				var rsp_b: Dictionary = b_eff.get("resourcesSpend", {}) if b_eff.get("resourcesSpend") != null else {}
				var zero_sta_act: bool = int(rsp_b.get("stamina", 0)) == 0
				var draws_cards_b: bool = int(b_eff.get("drawCards", 0)) > 0 or int(b_eff.get("lookTopPickOne", 0)) > 0 or bool(b_eff.get("peekTop2Pick1Free", false)) or int(b_eff.get("salvageFromDiscard", 0)) > 0
				if zero_sta_act and draws_cards_b and (rem_total_tracks > 0 or cur_sta >= 6):
					# 先手过牌铁律：零体力抽牌滤牌蓝卡必须在花光体力或卖废牌之前率先启动
					b_sc += 28.0
				if b_eff.has("burstResource") and typeof(b_eff["burstResource"]) == TYPE_DICTIONARY:
					var bs_a: Dictionary = b_eff["burstResource"]
					var b_avail_a: int = int(p_res.get(String(bs_a.get("resource", "hazard")), 0))
					var b_bonus_at: int = int(bs_a.get("bonusDrawAtLeast", 99))
					if b_avail_a >= b_bonus_at or cur_sta <= 20 or rem_total_tracks <= 3:
						b_sc += 24.0
				if b_eff.has("sanitySpend") and cur_san - int(b_eff["sanitySpend"]) < 20:
					b_sc -= 32.0
				if rsp_b.has("opp") and cur_san < 30:
					b_sc -= 18.0
				candidates.append({"score": b_sc, "kind": "blue_action", "id": sk_id})

	# ==================== 阶段 2 & 3：外围自治面板建交与趁有体力早访木屋/叶老师补牌 ====================
	for pan_def in engine._balance.get("autonomyPanels", []):
		var pan_id: String = String(pan_def["id"])
		var p_info: Dictionary = engine.get_panel_action_info(pid, pan_id)
		if not bool(p_info.get("ok", false)):
			continue

		if bool(p_info["can_build_seat"]) and rem_total_tracks > 0:
			var is_prim_seat: bool = bool(p_info.get("can_build_seat_primary", false))
			var seat_sta_c: int = int(p_info.get("seat_stamina_cost", 14))
			var reserve_needed: int = 12 if playable_engine_in_hand else 7
			var allow_sta_seat: bool = (nights_rem >= 4.0 or _is_award_funded(engine, "aw_seats")) and cur_sta >= seat_sta_c + reserve_needed
			if is_prim_seat or allow_sta_seat:
				var seat_sc: float = 42.0 + nights_rem * 4.2
				if pan_id == "teacher_ye":
					var auth_need: bool = int(tracks.get("authority", 0)) < auth_max
					if is_prim_seat:
						seat_sc = (78.0 + pace_track_bias * 0.4) if auth_need else 58.0
					else:
						seat_sc = (58.0 + pace_track_bias * 0.4) if (auth_need and cur_day <= 2) else 45.0
				elif pan_id == "wooden_cabin":
					seat_sc = (64.0 if is_prim_seat else 48.0) + nights_rem * 3.5
				elif pan_id == "nurse":
					seat_sc = (63.0 if is_prim_seat else 46.0) + nights_rem * 3.4
				elif pan_id == "sky_tree":
					seat_sc = (59.0 if is_prim_seat else 44.0) + nights_rem * 3.2
				elif pan_id == "kishimoto" or pan_id == "liulan" or pan_id == "yangdai":
					seat_sc = (55.0 if is_prim_seat else 41.0) + nights_rem * 3.0
				if not is_prim_seat and playable_engine_in_hand:
					seat_sc -= 12.0
				if int(p_info.get("own_seat_count", 0)) >= 1:
					seat_sc -= 6.0
				if mode != "solo" and int(p_info["max_seats"]) - int((p_info["seats"] as Array).size()) == 1:
					seat_sc += 8.5
				if _is_award_funded(engine, "aw_seats"):
					seat_sc += 9.5
				candidates.append({"score": seat_sc, "kind": "build_seat", "id": pan_id, "pay_mode": "primary" if is_prim_seat else "stamina"})

		if bool(p_info["can_visit"]):
			var eff_cur: int = int(p_info["effective_cursor"])
			var rew_val: int = int(p_info["current_reward_value"])
			var rew_type: String = String(p_info["track_reward_type"])
			var own_seats_pan: int = int(p_info.get("own_seat_count", 1 if bool(p_info["has_seat"]) else 0))
			var vis_sc: float = 28.0 + float(eff_cur) * 4.8
			if rew_type == "sanity":
				if cur_san < 50:
					vis_sc = 52.0 + float(rew_val) * 1.0
				elif cur_san >= 86 and not _get_player_has_sanity_vp_card(engine, player):
					vis_sc = 8.0
			elif rew_type == "draw":
				var deck_left: int = (engine.state.get("drawPile", []) as Array).size() + (engine.state.get("discardPile", []) as Array).size()
				var draw_cap: int = 10 if nights_rem <= 2.5 else 13
				vis_sc = (46.0 + float(rew_val) * 7.2) if (deck_left > 0 and hand_sz < draw_cap and (rem_total_tracks > 0 or cur_sta >= 18)) else 8.0
				# 早访木屋/补牌铁律：趁手里体力充裕先访木屋看顶买牌，绝不等花干体力再去空看牌堆顶
				if pan_id == "wooden_cabin" and own_seats_pan > 0:
					if cur_sta >= 13:
						vis_sc += 12.0
					elif cur_sta < 6:
						vis_sc -= 14.0
				elif cur_sta >= 14 and hand_sz <= 7 and rem_total_tracks > 0:
					vis_sc += 8.0
			elif rew_type == "salvage":
				vis_sc = (43.0 + float(rew_val) * 3.8) if (not (engine.state["discardPile"] as Array).is_empty() and hand_sz < 11 and (rem_total_tracks > 0 or cur_sta >= 18)) else 6.0
			elif rew_type == "stamina":
				vis_sc = 35.0 + float(rew_val) * 1.95 + (8.0 if cur_sta <= 14 else 0.0)
			elif rew_type == "clue":
				vis_sc = (40.0 + float(rew_val) * 4.0) if rem_route > 0 else 12.0
			else:
				vis_sc = (36.0 + float(rew_val) * 3.4) if rem_total_tracks > 0 else 10.0

			if own_seats_pan > 0:
				vis_sc += 8.0 * float(own_seats_pan)
			if playable_cursor_or_visit_passive_in_hand and opp_passed:
				vis_sc -= 22.0

			var pay_mode: String = "auto"
			if bool(p_info["can_visit_opp"]):
				pay_mode = "opp"
				if cur_san < 28 and rew_type != "sanity" and int(p_res["opp"]) <= 2 and eff_cur < 4:
					if bool(p_info["can_visit_trust"]) and int(p_res["trust"]) >= 5:
						pay_mode = "trust"
					else:
						vis_sc -= 24.0
			elif bool(p_info["can_visit_trust"]):
				pay_mode = "trust"
				vis_sc -= 2.5 if int(p_res["trust"]) >= 5 else 5.0
			else:
				if (rew_type == "draw" or rew_type == "salvage") and cur_sta >= 24 and not playable_engine_in_hand:
					vis_sc += 5.0
				else:
					vis_sc -= 16.0 if playable_engine_in_hand else 7.5

			if rew_val > 0 or own_seats_pan > 0:
				candidates.append({"score": vis_sc, "kind": "visit_panel", "id": pan_id, "pay_mode": pay_mode})

	# ==================== 阶段 3：打出手牌与溢出废牌变现解锁大核 ====================
	var solo_late_urgency: bool = mode == "solo" and cur_day >= 7 and rem_total_tracks > 0
	var best_almost_playable_gap: int = 999
	var best_almost_playable_sc: float = 0.0
	var best_almost_playable_cid: String = ""
	var carry_cap: int = maxi(2, int(ceil(nights_rem * 2.3)) + 2)
	var max_sell_cards: int = maxi(3, hand_sz - 2) if hand_sz > carry_cap else 3

	for cid in player["hand"]:
		var cs: String = String(cid)
		var c_chk: Dictionary = cached_hand_checks.get(cs, engine.can_play_card(pid, cs))
		if bool(c_chk["ok"]):
			var play_sc: float = float(cached_play_scores.get(cs, _score_play_card_now(engine, player, cs, c_chk, pace_track_bias)))
			var imm_e: Dictionary = engine._cards_by_id[cs].get("immediateEffect", {}) if engine._cards_by_id[cs].get("immediateEffect") != null else {}
			var cur_auth_v: int = int(tracks.get("authority", 0))
			if int(imm_e.get("advanceAuthority", 0)) > 0 and (cur_auth_v == 2 or cur_auth_v == core_auth_req - 1) and rem_route > 0:
				play_sc += 12.0
			if solo_late_urgency:
				var pushes_needed_track: bool = (
					(rem_auth > 0 and int(imm_e.get("advanceAuthority", 0)) > 0)
					or (rem_chaos > 0 and int(imm_e.get("advanceChaos", 0)) > 0)
					or (rem_route > 0 and (int(imm_e.get("lightMapNodes", 0)) > 0 or int(imm_e.get("lightOuterMapNodes", 0)) > 0))
				)
				if pushes_needed_track:
					play_sc += 42.0
				elif cur_day >= 8:
					play_sc -= 26.0
			if play_sc > 20.0:
				var plan: Dictionary = _build_smart_payment_plan(engine, player, cs, c_chk)
				candidates.append({"score": play_sc, "kind": "play_card", "id": cs, "plan": plan})
		else:
			var fail_rsn: String = String(c_chk.get("reason", ""))
			var card_u: Dictionary = engine._cards_by_id.get(cs, {})
			var r_ok_u: Dictionary = engine._check_card_requirements(engine.state, player, card_u)
			var imm_u: Dictionary = card_u.get("immediateEffect", {}) if card_u.get("immediateEffect") != null else {}
			var san_ok_u: bool = int(player.get("sanity", 70)) - int(imm_u.get("sanitySpend", 0)) > 0
			var tgt_mode_u: String = String(c_chk.get("target_mode", "none"))
			var map_ok_u: bool = true
			if tgt_mode_u == "map_outer":
				map_ok_u = not engine.get_legal_map_nodes(pid, true).is_empty()
			elif tgt_mode_u == "map_any":
				map_ok_u = not engine.get_legal_map_nodes(pid, false).is_empty()
			if bool(r_ok_u.get("ok", false)) and san_ok_u and map_ok_u and fail_rsn.find("体力") >= 0:
				var eff_c_u: int = engine._get_effective_card_cost(player, card_u)
				var max_offset_u: int = 0
				var u_tags: Array = card_u.get("tags", [])
				if u_tags.has("psy"):
					max_offset_u += int(p_res["psy"]) * engine.get_psy_rate(pid)
				if u_tags.has("trust"):
					max_offset_u += int(p_res["trust"]) * engine.get_trust_rate(pid)
				var sta_needed_u: int = maxi(0, eff_c_u - max_offset_u)
				var gap_u: int = sta_needed_u - cur_sta
				if gap_u >= 1 and gap_u <= max_sell_cards * sta_per_discard:
					if rem_total_tracks == 0 and (not card_u.has("vp") or card_u["vp"] == null or (card_u["vp"] as Dictionary).is_empty()):
						pass
					else:
						var approx_sc: float = _score_card_for_draft(engine, player, cs) + 29.0
						if approx_sc > best_almost_playable_sc:
							best_almost_playable_sc = approx_sc
							best_almost_playable_gap = gap_u
							best_almost_playable_cid = cs

	var dyn_disp_thresh: float = 4.8 if sta_per_discard >= 2 else 2.5
	if hand_sz > carry_cap:
		dyn_disp_thresh = maxf(dyn_disp_thresh, minf(10.5, 4.5 + float(hand_sz - carry_cap) * 1.4))
	if rem_total_tracks == 0:
		dyn_disp_thresh = 99.0
	var disposable: Array[String] = _collect_disposable_cards(engine, player, dyn_disp_thresh)
	if not disposable.is_empty():
		var filtered_disp: Array[String] = []
		for dc in disposable:
			if dc != best_almost_playable_cid:
				if rem_total_tracks == 0 and bool(engine.can_play_card(pid, dc).get("ok", false)):
					continue
				filtered_disp.append(dc)
		if best_almost_playable_sc >= 37.0 and best_almost_playable_gap < 999:
			var need_n: int = ceili(float(best_almost_playable_gap) / float(sta_per_discard))
			if filtered_disp.size() >= need_n:
				var batch_u: Array = []
				for idx_u in range(need_n):
					batch_u.append(filtered_disp[idx_u])
				candidates.append({"score": best_almost_playable_sc - 3.0, "kind": "batch_discard", "card_ids": batch_u})
		elif sta_per_discard >= 2 and filtered_disp.size() >= 2 and cur_sta <= 15:
			var batch_w: Array = [filtered_disp[0], filtered_disp[1]]
			candidates.append({"score": 45.0, "kind": "batch_discard", "card_ids": batch_w})

	# ==================== 阶段 4：线索点图、隐患推乱与优势奖项锁定 ====================
	var route_chk: Dictionary = engine.can_advance_route_with_clues(pid)
	if bool(route_chk["ok"]):
		var best_nid: String = _pick_best_map_node(engine, player, route_chk["valid_node_ids"])
		if best_nid != "":
			var n_sc: float = _score_map_node_choice(engine, player, best_nid)
			if n_sc > -20.0:
				var clue_act_sc: float = (66.0 if rem_route > 0 else 42.0) + maxf(0.0, n_sc) * 0.74 + pace_track_bias * 0.9
				if playable_map_passive_in_hand:
					clue_act_sc -= 26.0
				candidates.append({"score": clue_act_sc, "kind": "clue_route", "node_id": best_nid})

	for out_st in engine.get_outside_nodes_status(pid):
		if bool(out_st.get("can_explore", false)):
			var out_vp: int = int(out_st.get("vp", 2))
			var out_cost: int = maxi(1, int(out_st.get("clue_cost", 6)))
			var out_base: float = 34.0 if (rem_route == 0 or not bool(route_chk["ok"])) else 22.0
			var out_sc: float = out_base + float(out_vp) * 4.0 - float(out_cost) * 0.4
			candidates.append({"score": out_sc, "kind": "explore_outside", "node_id": String(out_st["id"])})

	var chaos_chk: Dictionary = engine.can_advance_chaos_with_hazards(pid)
	if bool(chaos_chk["ok"]):
		var next_chaos: int = int(tracks["chaos"]) + 1
		var c_bonus: float = 0.0
		var claimed_c_steps: Array = engine.state.get("claimedChaosSteps", [])
		for cb in engine._balance.get("chaosTrackBonuses", []):
			var cb_step: int = int((cb as Dictionary).get("step", -1))
			if cb_step == next_chaos and not claimed_c_steps.has(cb_step):
				c_bonus = 16.0
				break
			elif mode != "solo" and not opp_passed and cb_step == next_chaos + 1 and not claimed_c_steps.has(cb_step):
				var opp_haz: int = int((opp_player.get("resources", {}) as Dictionary).get("hazard", 0))
				if opp_haz >= 4 and int(p_res.get("hazard", 0)) < 8:
					c_bonus = -14.0
		candidates.append({"score": 64.0 + c_bonus + pace_track_bias, "kind": "hazard_chaos"})

	if cur_day >= 3 or rem_total_tracks <= 9:
		for aw in engine.get_awards_status(pid):
			if not bool(aw["ok"]):
				continue
			var f_cost: int = int(aw["fund_cost"])
			var reserve_aw: int = 0 if rem_total_tracks == 0 else (3 if rem_total_tracks <= 5 else 6)
			if rem_total_tracks > 13 and f_cost > 6:
				continue
			var my_v: int = int(aw["current_value"])
			var wins_aw: bool = false
			if mode == "solo":
				wins_aw = (rem_total_tracks == 0 and my_v >= int(aw["solo_threshold"]))
			else:
				var p_vals: Dictionary = aw["player_values"]
				var opp_v: int = 0
				for op_k in p_vals.keys():
					if String(op_k) != pid:
						opp_v = maxi(opp_v, int(p_vals[op_k]))
				var base_margin: int = 16 if String(aw["metric"]) == "bond_value" else 2
				if rem_total_tracks == 0 and opp_passed:
					base_margin = 0
				elif rem_total_tracks > 10:
					base_margin += (8 if String(aw["metric"]) == "bond_value" else 1)
				wins_aw = (my_v >= opp_v + base_margin and my_v > 0)

			if wins_aw:
				if cur_sta >= f_cost + reserve_aw:
					var aw_sc: float = (68.0 if rem_total_tracks == 0 else 60.0) - float(f_cost) * 0.45
					candidates.append({"score": aw_sc, "kind": "fund_award", "id": String(aw["id"])})
				elif rem_total_tracks == 0 and cur_sta < f_cost:
					var unplayable_aw: Array = []
					for raw_ha in player["hand"]:
						var ha_s: String = String(raw_ha)
						if not bool(engine.can_play_card(pid, ha_s).get("ok", false)):
							unplayable_aw.append(ha_s)
					var need_aw: int = ceili(float(f_cost - cur_sta) / float(sta_per_discard))
					if need_aw >= 1 and unplayable_aw.size() >= need_aw:
						var sell_aw: Array = []
						for idx_aw in range(need_aw):
							sell_aw.append(unplayable_aw[idx_aw])
						candidates.append({"score": 62.0 - float(need_aw) * 1.5, "kind": "batch_discard", "card_ids": sell_aw})

	# ==================== 阶段 5：收官标准行动（严禁压过手里高收益好牌盲目砸高费标动） ====================
	var pvp_instant_close: bool = (mode != "solo") and (vp_lead >= 6 and rem_total_tracks == 1)
	var pvp_lethal_push: bool = (mode != "solo") and (vp_lead >= 6 and rem_total_tracks <= 4 and (not has_good_playable_card or pvp_instant_close))
	var pvp_post_card_push: bool = (mode != "solo") and (vp_lead >= 6 and rem_total_tracks <= 4 and has_good_playable_card and not pvp_instant_close)
	var pvp_stall_overflow: bool = (mode != "solo") and (cur_day >= 8 and not has_any_playable_card and cur_sta >= 24 and vp_lead >= -2)
	var late_push: bool = (mode == "solo" and cur_day >= 5) or pvp_lethal_push or pvp_stall_overflow
	var cuddle_cost_cfg: int = int((engine._balance.get("standardActions", {}) as Dictionary).get("cuddleStaminaCost", 10))
	var cuddle_gain_cfg: int = int((engine._balance.get("standardActions", {}) as Dictionary).get("cuddleBondGain", 15))
	var active_ms_list_for_end: Array[Dictionary] = engine.get_milestones_status(pid)
	var ms_bond_open: bool = false
	var ms_bond_target: int = 75
	var ms_bond_vp: int = 6
	for ms_e in active_ms_list_for_end:
		if String(ms_e.get("id", "")) == "ms_bond" and String(ms_e.get("claimed_by", "")).is_empty():
			ms_bond_open = true
			ms_bond_target = int(ms_e.get("target", 75))
			ms_bond_vp = int(ms_e.get("vp", 6))
			break

	if rem_total_tracks == 0 and int(player["bond"]) < 100 and cur_sta < cuddle_cost_cfg:
		var unplayable_end_cards: Array = []
		for raw_hc in player["hand"]:
			var hc_s: String = String(raw_hc)
			if not bool(engine.can_play_card(pid, hc_s).get("ok", false)):
				unplayable_end_cards.append(hc_s)
		var need_for_cuddle: int = ceili(float(cuddle_cost_cfg - cur_sta) / float(sta_per_discard))
		if need_for_cuddle >= 1 and unplayable_end_cards.size() >= need_for_cuddle:
			var b0: int = int(player["bond"])
			var b1: int = mini(100, b0 + cuddle_gain_cfg)
			var gain_vp_c: int = 0
			for pb_cid in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
				var pb_vp: Dictionary = (engine._cards_by_id.get(String(pb_cid), {}) as Dictionary).get("vp", {})
				if int(pb_vp.get("perBond", 0)) > 0:
					var div_pb: int = int(pb_vp["perBond"])
					gain_vp_c += (int(b1 / div_pb) - int(b0 / div_pb)) * int(pb_vp.get("multiplier", 1))
			if gain_vp_c >= 1:
				var sell_c: Array = []
				for si_c in range(need_for_cuddle):
					sell_c.append(unplayable_end_cards[si_c])
				candidates.append({"score": 38.0 + float(gain_vp_c) * 15.0, "kind": "batch_discard", "card_ids": sell_c})

	for st_item in engine.get_standard_actions_status(pid):
		if not bool(st_item["ok"]):
			continue
		var s_key: String = String(st_item["key"])
		var s_cost: int = int(st_item["cost"])

		if s_key == "cuddle":
			var b_before: int = int(player["bond"])
			var b_after: int = mini(100, b_before + cuddle_gain_cfg)
			var b_after_two: int = mini(100, b_before + cuddle_gain_cfg * 2)
			var vp_delta: int = 0
			var vp_delta_two: int = 0
			for pb_cid2 in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
				var pb_vp2: Dictionary = (engine._cards_by_id.get(String(pb_cid2), {}) as Dictionary).get("vp", {})
				if int(pb_vp2.get("perBond", 0)) > 0:
					var div_pb2: int = int(pb_vp2["perBond"])
					var mult_pb2: int = int(pb_vp2.get("multiplier", 1))
					vp_delta += (int(b_after / div_pb2) - int(b_before / div_pb2)) * mult_pb2
					vp_delta_two += (int(b_after_two / div_pb2) - int(b_before / div_pb2)) * mult_pb2
			if claimed_cnt < 3 and ms_bond_open and b_before < ms_bond_target and b_after >= ms_bond_target and cur_sta >= s_cost + 8:
				vp_delta += ms_bond_vp
			if vp_delta >= 1:
				candidates.append({"score": 34.0 + float(vp_delta) * 16.5, "kind": "standard_action", "id": "cuddle"})
			elif vp_delta_two >= 1 and cur_sta >= s_cost * 2:
				candidates.append({"score": 28.0 + float(vp_delta_two) * 8.5, "kind": "standard_action", "id": "cuddle"})
		elif s_key == "meditate":
			var unlocks_hand_san: bool = false
			if cur_san < 78 and cur_sta >= s_cost + 14:
				for h_s_id in player["hand"]:
					var hs_req: Dictionary = (engine._cards_by_id.get(String(h_s_id), {}) as Dictionary).get("requirements", {})
					var min_s_req: int = int(hs_req.get("minSanity", 0))
					if min_s_req > cur_san and min_s_req <= cur_san + 15:
						unlocks_hand_san = true
						break
			if cur_san < 18 or (late_push and rem_route > 0 and int(tracks["authority"]) < core_auth_req and cur_san <= 26):
				candidates.append({"score": 68.0, "kind": "standard_action", "id": "meditate"})
			elif unlocks_hand_san:
				candidates.append({"score": 46.0, "kind": "standard_action", "id": "meditate"})
			elif rem_total_tracks == 0 and cur_san < 100 and _get_player_has_sanity_vp_card(engine, player):
				candidates.append({"score": 30.0, "kind": "standard_action", "id": "meditate"})
		elif s_key == "cooperate_exp":
			var cur_auth: int = int(tracks["authority"])
			var need_ring_unlock: bool = (cur_auth == 2 or cur_auth == core_auth_req - 1) and rem_route > 0 and int(p_res.get("clue", 0)) >= 4
			var solo_mid_push: bool = (mode == "solo" and cur_day >= 4 and cur_sta >= s_cost + 10)
			var pvp_sink_ok: bool = (mode != "solo" and not has_any_playable_card and cur_sta >= s_cost + 4 and not (vp_lead <= -2 and rem_total_tracks <= 1))
			if late_push or solo_mid_push or (need_ring_unlock and cur_sta >= s_cost + 12 and not playable_engine_in_hand):
				var auth_sc: float = (62.0 if late_push else 36.0) + float(auth_max - cur_auth) * 2.2 + (10.0 if need_ring_unlock else 0.0) + pace_track_bias * 0.65
				if mode == "solo" and cur_day >= 8:
					auth_sc += 32.0
				candidates.append({"score": auth_sc, "kind": "standard_action", "id": "cooperate_exp"})
			elif pvp_post_card_push:
				candidates.append({"score": 43.0, "kind": "standard_action", "id": "cooperate_exp"})
			elif pvp_sink_ok:
				candidates.append({"score": 31.5, "kind": "standard_action", "id": "cooperate_exp"})
		elif s_key == "sabotage":
			var cur_ch: int = int(tracks["chaos"])
			var solo_ch_push: bool = (mode == "solo" and cur_day >= 4 and cur_sta >= s_cost + 10)
			var snipe_ch_bonus: bool = (mode != "solo" and not has_any_playable_card and cur_sta >= s_cost + 8 and [3, 6, 10, 13].has(cur_ch + 1) and not (engine.state.get("claimedChaosSteps", []) as Array).has(cur_ch + 1))
			var pvp_ch_sink: bool = (mode != "solo" and not has_any_playable_card and cur_sta >= s_cost + 4 and not (vp_lead <= -2 and rem_total_tracks <= 1))
			if late_push or solo_ch_push or snipe_ch_bonus:
				var ch_sc: float = (60.0 if late_push else 34.0) + float(chaos_max - cur_ch) * 1.9 + pace_track_bias * 0.65
				if mode == "solo" and cur_day >= 8:
					ch_sc += 32.0
				candidates.append({"score": ch_sc, "kind": "standard_action", "id": "sabotage"})
			elif pvp_post_card_push:
				candidates.append({"score": 42.0, "kind": "standard_action", "id": "sabotage"})
			elif pvp_ch_sink:
				candidates.append({"score": 30.5, "kind": "standard_action", "id": "sabotage"})
		elif s_key == "scout_route":
			var cur_rt: int = int(tracks["route"])
			var solo_rt_push: bool = (mode == "solo" and cur_day >= 3 and cur_sta >= s_cost + 8)
			var pvp_rt_sink: bool = (mode != "solo" and not has_any_playable_card and cur_sta >= s_cost + 4 and not (vp_lead <= -2 and rem_total_tracks <= 1))
			if cur_rt < route_max and (late_push or solo_rt_push or pvp_post_card_push or pvp_rt_sink):
				var valid_ns: Array[String] = engine.get_legal_map_nodes(pid, false)
				var best_sn: String = _pick_best_map_node(engine, player, valid_ns)
				if best_sn != "" and (_score_map_node_choice(engine, player, best_sn) > -35.0 or late_push):
					var rt_sc: float = 33.5
					if late_push:
						rt_sc = 63.0 + float(route_max - cur_rt) * 2.1 + pace_track_bias * 0.45
					elif solo_rt_push:
						rt_sc = 40.0 + float(route_max - cur_rt) * 2.1
					elif pvp_post_card_push:
						rt_sc = 43.5
					else:
						rt_sc = 33.5 + float(route_max - cur_rt) * 0.5
					if mode == "solo" and cur_day >= 8:
						rt_sc += 32.0
					candidates.append({"score": rt_sc, "kind": "standard_action", "id": "scout_route"})
		elif s_key == "act_cute":
			if cur_day <= 2 and cur_sta >= s_cost + 18 and int((player["attributes"] as Dictionary)["freedom"]) == 0 and not playable_engine_in_hand:
				candidates.append({"score": 26.0, "kind": "standard_action", "id": "act_cute"})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	for cand in candidates:
		if float(cand["score"]) < 20.0:
			break
		var c_kind: String = String(cand["kind"])
		var exec_res: Dictionary = {}
		match c_kind:
			"claim_milestone":
				exec_res = engine.claim_milestone(pid, String(cand["id"]))
			"batch_discard":
				exec_res = engine.perform_batch_discard_cards(pid, cand["card_ids"])
			"redeem_tokens":
				exec_res = engine.redeem_item_tokens(pid, String(cand["id"]))
			"role_action":
				exec_res = engine.activate_role_action(pid, String(cand["id"]))
			"blue_action":
				exec_res = engine.activate_blue_card(pid, String(cand["id"]))
			"build_seat":
				exec_res = engine.build_panel_seat(pid, String(cand["id"]), String(cand.get("pay_mode", "auto")))
			"visit_panel":
				exec_res = engine.visit_autonomy_panel(pid, String(cand["id"]), String(cand["pay_mode"]))
			"clue_route":
				exec_res = engine.advance_route_with_clues(pid, String(cand["node_id"]))
			"explore_outside":
				exec_res = engine.explore_outside_node(pid, String(cand["node_id"]))
			"hazard_chaos":
				exec_res = engine.advance_chaos_with_hazards(pid)
			"play_card":
				exec_res = engine.play_card(pid, String(cand["id"]), cand["plan"])
			"fund_award":
				exec_res = engine.fund_award(pid, String(cand["id"]))
			"standard_action":
				exec_res = engine.perform_standard_action(pid, String(cand["id"]))

		if bool(exec_res.get("ok", false)):
			return {
				"ok": true,
				"acted": true,
				"action_type": c_kind,
				"target_id": String(cand.get("id", cand.get("node_id", ""))),
				"phase": engine.get_phase(),
				"active_player_id": engine.get_active_player_id()
			}

	var pass_res: Dictionary = engine.pass_turn(pid)
	return {
		"ok": bool(pass_res.get("ok", false)),
		"acted": bool(pass_res.get("ok", false)),
		"action_type": "pass_turn",
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}
