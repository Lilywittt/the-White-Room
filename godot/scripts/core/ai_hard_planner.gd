class_name WhiteRoomAiHardPlanner
extends RefCounted

## 《白屋 · 逃离圣心医院》高难双人对战统一精算与短距推演核心
## 1. 终局净胜分当量统一计价与双人动态剩余夜晚曲线
## 2. 六维资源影子价格、主动过牌技能启动费锁留与整手牌异能信任跨牌分配
## 3. 过牌第一优先级、公开弃牌堆极值抽样期望与五项标志联动估值
## 4. 严格脱敏零作弊本回合两步连招虚拟推演（硬上限 32 节点）与最后 4 格精确胜负求解

const MAX_LOOKAHEAD_NODES: int = 32
const CHAOS_BONUS_STEPS: Array[int] = [3, 6, 10, 13]

var _active_root_pid: String = ""
var _active_salvage_table: Dictionary = {}
var _active_root_discard: Array = []


static func build_fair_virtual_state(canon_state: Dictionary, viewer_pid: String, clear_public_discard: bool = false) -> Dictionary:
	var ph: String = String(canon_state.get("phase", ""))
	var cloned_players: Array = []
	for raw_p in canon_state.get("players", []):
		if typeof(raw_p) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = raw_p
		var is_me: bool = String(p.get("id", "")) == viewer_pid
		var pub_hc: int = int(p.get("publicHandCount", (p.get("hand", []) as Array).size()))
		var cp: Dictionary = {
			"id": String(p.get("id", "")),
			"name": String(p.get("name", "")),
			"color": String(p.get("color", "blue")),
			"isAi": bool(p.get("isAi", false)),
			"roleId": p.get("roleId", null) if (is_me or not ph.begins_with("setup_")) else null,
			"roleIds": (p.get("roleIds", []) as Array).duplicate() if (is_me or not ph.begins_with("setup_")) else [],
			"talentIds": (p.get("talentIds", []) as Array).duplicate() if (is_me or not ph.begins_with("setup_")) else [],
			"expValue": int(p.get("expValue", 20)),
			"sanity": int(p.get("sanity", 70)),
			"bond": int(p.get("bond", 25)),
			"attributes": (p.get("attributes", {}) as Dictionary).duplicate(),
			"resources": (p.get("resources", {}) as Dictionary).duplicate(),
			"hand": (p.get("hand", []) as Array).duplicate() if is_me else [],
			"publicHandCount": (p.get("hand", []) as Array).size() if is_me else pub_hc,
			"inPlayGreens": (p.get("inPlayGreens", []) as Array).duplicate(),
			"inPlayBlues": (p.get("inPlayBlues", []) as Array).duplicate(),
			"settledEvents": (p.get("settledEvents", []) as Array).duplicate(),
			"cardTokens": (p.get("cardTokens", {}) as Dictionary).duplicate(),
			"bonusTags": (p.get("bonusTags", []) as Array).duplicate(),
			"extraAutonomyLimit": int(p.get("extraAutonomyLimit", 0)),
			"autonomyUsedToday": int(p.get("autonomyUsedToday", 0)),
			"activatedBluesToday": (p.get("activatedBluesToday", []) as Array).duplicate(),
			"activatedRolesToday": (p.get("activatedRolesToday", []) as Array).duplicate(),
			"passedToday": bool(p.get("passedToday", false)),
			"actionsTakenThisTurn": int(p.get("actionsTakenThisTurn", 0)),
			"draftPack": (p.get("draftPack", []) as Array).duplicate() if is_me else [],
			"draftPickedId": p.get("draftPickedId", null) if is_me else null,
			"draftedCards": (p.get("draftedCards", []) as Array).duplicate() if (is_me or not ph.begins_with("setup_")) else [],
			"draftedTalents": (p.get("draftedTalents", []) as Array).duplicate() if (is_me or not ph.begins_with("setup_")) else [],
			"draftedRoles": (p.get("draftedRoles", []) as Array).duplicate() if (is_me or not ph.begins_with("setup_")) else [],
			"initialDealtRoles": (p.get("initialDealtRoles", []) as Array).duplicate() if is_me else [],
			"initialDealtTalents": (p.get("initialDealtTalents", []) as Array).duplicate() if is_me else [],
			"setupSelection": (p.get("setupSelection", {}) as Dictionary).duplicate(true) if is_me else {
				"roleId": null,
				"roleIds": [],
				"talentIds": [],
				"boughtCardIds": [],
				"confirmed": bool((p.get("setupSelection", {}) as Dictionary).get("confirmed", false))
			},
			"morningCandidates": (p.get("morningCandidates", []) as Array).duplicate() if is_me else [],
			"morningSelection": (p.get("morningSelection", {}) as Dictionary).duplicate(true) if is_me else {
				"boughtCardIds": [],
				"confirmed": bool((p.get("morningSelection", {}) as Dictionary).get("confirmed", false))
			}
		}
		cloned_players.append(cp)

	var cloned_panels: Dictionary = {}
	var src_panels: Dictionary = canon_state.get("autonomyPanels", {})
	for pan_k in src_panels.keys():
		var pan: Dictionary = src_panels[pan_k]
		cloned_panels[pan_k] = {
			"id": String(pan["id"]),
			"seats": (pan["seats"] as Array).duplicate(),
			"cursorIndex": int(pan["cursorIndex"]),
			"visitedTodayBy": pan["visitedTodayBy"]
		}

	var cloned_pr: Variant = null
	var pr: Variant = canon_state.get("pendingPrompt", null)
	if typeof(pr) == TYPE_DICTIONARY:
		var pd: Dictionary = (pr as Dictionary).duplicate(true)
		if String(pd.get("player_id", pd.get("playerId", ""))) != viewer_pid:
			if pd.has("candidate_card_ids"):
				pd["candidate_card_ids"] = []
			if pd.has("candidateCardIds"):
				pd["candidateCardIds"] = []
			if pd.has("card_ids"):
				pd["card_ids"] = []
			if pd.has("cardIds"):
				pd["cardIds"] = []
		cloned_pr = pd

	var cloned_stats: Dictionary = {}
	var src_stats: Dictionary = canon_state.get("playerStats", {})
	for sk in src_stats.keys():
		cloned_stats[sk] = (src_stats[sk] as Dictionary).duplicate()

	return {
		"mode": String(canon_state.get("mode", "vs_ai")),
		"aiDifficulty": "hard" if String(canon_state.get("aiDifficulty", "normal")) == "hard" else "normal",
		"dualRoleMode": bool(canon_state.get("dualRoleMode", false)),
		"isSetupResolution": bool(canon_state.get("isSetupResolution", false)),
		"seed": int(canon_state.get("seed", 0)),
		"rngState": 0x6d2b79f5,
		"enabledMemoryIds": (canon_state.get("enabledMemoryIds", []) as Array).duplicate(),
		"phase": ph,
		"day": int(canon_state.get("day", 1)),
		"firstPlayerIndex": int(canon_state.get("firstPlayerIndex", 0)),
		"activePlayerIndex": int(canon_state.get("activePlayerIndex", 0)),
		"drawPile": [],
		"discardPile": [] if clear_public_discard else (canon_state.get("discardPile", []) as Array).duplicate(),
		"tracks": (canon_state.get("tracks", {}) as Dictionary).duplicate(),
		"claimedChaosSteps": (canon_state.get("claimedChaosSteps", []) as Array).duplicate(),
		"mapNodeOwners": (canon_state.get("mapNodeOwners", {}) as Dictionary).duplicate(),
		"autonomyPanels": cloned_panels,
		"claimedMilestones": (canon_state.get("claimedMilestones", []) as Array).duplicate(true),
		"fundedAwards": (canon_state.get("fundedAwards", []) as Array).duplicate(true),
		"players": cloned_players,
		"pendingPrompt": cloned_pr,
		"deferredQueue": (canon_state.get("deferredQueue", []) as Array).duplicate(true),
		"logs": [],
		"escapeSucceeded": canon_state.get("escapeSucceeded", null),
		"dailySnapshots": [],
		"playerStats": cloned_stats,
		"keyMoments": []
	}


static func make_worker_redacted_engine(real_engine: WhiteRoomEngine, viewer_pid: String) -> WhiteRoomEngine:
	var raw_canon: Dictionary = real_engine._clone_canonical_state(real_engine.state)
	var real_draw_cnt: int = (raw_canon.get("drawPile", []) as Array).size()
	var real_disc_cnt: int = (raw_canon.get("discardPile", []) as Array).size()
	var fair_s: Dictionary = build_fair_virtual_state(raw_canon, viewer_pid, false)
	var sim: WhiteRoomEngine = real_engine.fork_for_simulation(fair_s, false, real_draw_cnt + real_disc_cnt, real_disc_cnt)
	var p_view: Dictionary = sim.get_player(_other_pid_from_state(sim.state, viewer_pid))
	if not p_view.is_empty():
		var orig_opp: Dictionary = real_engine.get_player(String(p_view["id"]))
		p_view["publicHandCount"] = (orig_opp.get("hand", []) as Array).size()
	return sim


static func _other_pid_from_state(s: Dictionary, my_pid: String) -> String:
	for p in s.get("players", []):
		var pd: Dictionary = p
		if String(pd.get("id", "")) != my_pid:
			return String(pd.get("id", ""))
	return ""


func step_ai(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	var decision: Dictionary = compute_decision(engine, ai_player_id)
	if not bool(decision.get("valid", false)):
		return {
			"ok": false,
			"acted": false,
			"action_type": String(decision.get("kind", "idle")),
			"reason": String(decision.get("reason", "无需行动")),
			"phase": engine.get_phase(),
			"active_player_id": engine.get_active_player_id()
		}
	return apply_decision(engine, ai_player_id, decision)


func compute_decision(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	var phase: String = engine.get_phase()
	if phase == "game_over" or phase == "deck_box":
		return {"valid": false, "kind": "idle", "reason": "对局未开始或已结束"}

	var player: Dictionary = engine.get_player(ai_player_id)
	if player.is_empty():
		return {"valid": false, "kind": "idle", "reason": "未找到 AI 玩家"}

	var prompt: Variant = engine.get_pending_prompt()
	if prompt != null and typeof(prompt) == TYPE_DICTIONARY:
		var pr_dict: Dictionary = prompt
		var pr_pid: String = String(pr_dict.get("player_id", pr_dict.get("playerId", "")))
		if pr_pid != ai_player_id:
			return {"valid": false, "kind": "wait_prompt", "reason": "等待对手响应"}
		return _decide_prompt(engine, player, pr_dict)

	if phase == "setup_draft_hand_1" or phase == "setup_draft_hand_2" or phase == "morning_draft":
		if player["draftPickedId"] != null or (player["draftPack"] as Array).is_empty():
			return {"valid": false, "kind": "wait_draft", "reason": "已完成本轮选牌"}
		return _decide_card_draft(engine, player, phase)

	if phase == "setup_draft_talent":
		if player["draftPickedId"] != null or (player["draftPack"] as Array).is_empty():
			return {"valid": false, "kind": "wait_draft", "reason": "已完成天赋选牌"}
		return _decide_talent_draft(engine, player)

	if phase == "setup_draft_role":
		if player["draftPickedId"] != null or (player["draftPack"] as Array).is_empty():
			return {"valid": false, "kind": "wait_draft", "reason": "已完成角色选牌"}
		return _decide_role_draft(engine, player)

	if phase == "setup_select":
		if bool((player["setupSelection"] as Dictionary)["confirmed"]):
			return {"valid": false, "kind": "wait_setup", "reason": "已完成苏醒准备"}
		return _decide_setup_loadout(engine, player)

	if phase == "morning_buy":
		if bool((player["morningSelection"] as Dictionary)["confirmed"]):
			return {"valid": false, "kind": "wait_morning", "reason": "已确认晨间买牌"}
		return _decide_morning_buy(engine, player)

	if phase == "day_action":
		if engine.get_active_player_id() != ai_player_id or bool(player["passedToday"]):
			return {"valid": false, "kind": "wait_turn", "reason": "当前未轮到行动"}
		return _decide_day_action(engine, player)

	return {"valid": false, "kind": "idle", "reason": "未知阶段"}


func apply_decision(engine: WhiteRoomEngine, ai_player_id: String, decision: Dictionary) -> Dictionary:
	if not bool(decision.get("valid", false)):
		return {
			"ok": false,
			"acted": false,
			"action_type": String(decision.get("kind", "idle")),
			"reason": String(decision.get("reason", "")),
			"phase": engine.get_phase(),
			"active_player_id": engine.get_active_player_id()
		}

	var kind: String = String(decision.get("kind", ""))
	var res: Dictionary = _execute_raw_action(engine, ai_player_id, decision)
	if bool(res.get("ok", false)):
		return _wrap_apply_result(engine, kind, decision, true)

	var fallbacks: Array = decision.get("fallbacks", [])
	for fb in fallbacks:
		if typeof(fb) == TYPE_DICTIONARY:
			var fb_d: Dictionary = fb
			var fb_res: Dictionary = _execute_raw_action(engine, ai_player_id, fb_d)
			if bool(fb_res.get("ok", false)):
				return _wrap_apply_result(engine, String(fb_d.get("kind", "")), fb_d, true)

	if engine.get_phase() == "day_action" and engine.get_pending_prompt() == null and engine.get_active_player_id() == ai_player_id:
		var pass_r: Dictionary = engine.pass_turn(ai_player_id)
		return {
			"ok": bool(pass_r.get("ok", false)),
			"acted": bool(pass_r.get("ok", false)),
			"action_type": "pass_turn",
			"phase": engine.get_phase(),
			"active_player_id": engine.get_active_player_id()
		}

	return _wrap_apply_result(engine, kind, decision, false)


func _wrap_apply_result(engine: WhiteRoomEngine, kind: String, decision: Dictionary, ok_flag: bool) -> Dictionary:
	var out: Dictionary = {
		"ok": ok_flag,
		"acted": ok_flag,
		"action_type": kind,
		"target_id": String(decision.get("id", decision.get("node_id", decision.get("picked_id", "")))),
		"phase": engine.get_phase(),
		"active_player_id": engine.get_active_player_id()
	}
	if decision.has("picked_id"):
		out["picked_id"] = decision["picked_id"]
	if decision.has("buy_card_ids"):
		out["buy_card_ids"] = decision["buy_card_ids"]
	if decision.has("role_ids"):
		out["role_ids"] = decision["role_ids"]
	if decision.has("talent_ids"):
		out["talent_ids"] = decision["talent_ids"]
	if decision.has("keep_card_ids"):
		out["keep_card_ids"] = decision["keep_card_ids"]
	if decision.has("prompt_kind"):
		out["prompt_kind"] = decision["prompt_kind"]
	if decision.has("payload"):
		out["payload"] = decision["payload"]
	return out


func _execute_raw_action(engine: WhiteRoomEngine, pid: String, act: Dictionary) -> Dictionary:
	var kind: String = String(act.get("kind", ""))
	match kind:
		"resolve_prompt":
			return engine.resolve_pending_prompt(act.get("payload", {}))
		"draft_pick":
			var ph: String = String(act.get("phase", engine.get_phase()))
			if ph == "morning_draft":
				return engine.submit_morning_draft_pick(pid, String(act.get("picked_id", "")))
			return engine.submit_draft_pick(pid, String(act.get("picked_id", "")))
		"draft_talent", "draft_role":
			return engine.submit_draft_pick(pid, String(act.get("picked_id", "")))
		"confirm_setup":
			return engine.confirm_setup_loadout(
				pid,
				act.get("role_ids", []),
				act.get("talent_ids", []),
				act.get("keep_card_ids", [])
			)
		"morning_buy":
			return engine.submit_morning_buy(pid, act.get("buy_card_ids", []))
		"claim_milestone":
			return engine.claim_milestone(pid, String(act.get("id", "")))
		"fund_award":
			return engine.fund_award(pid, String(act.get("id", "")))
		"redeem_tokens":
			return engine.redeem_item_tokens(pid, String(act.get("id", "")))
		"role_action":
			return engine.activate_role_action(pid, String(act.get("id", "")))
		"blue_action":
			return engine.activate_blue_card(pid, String(act.get("id", "")))
		"build_seat":
			return engine.build_panel_seat(pid, String(act.get("id", "")), String(act.get("pay_mode", "auto")))
		"visit_panel":
			return engine.visit_autonomy_panel(pid, String(act.get("id", "")), String(act.get("pay_mode", "auto")))
		"clue_route":
			return engine.advance_route_with_clues(pid, String(act.get("node_id", "")))
		"hazard_chaos":
			return engine.advance_chaos_with_hazards(pid)
		"play_card":
			return engine.play_card(pid, String(act.get("id", "")), act.get("plan", {}))
		"batch_discard":
			return engine.perform_batch_discard_cards(pid, act.get("card_ids", []))
		"standard_action":
			return engine.perform_standard_action(pid, String(act.get("id", "")), String(act.get("node_id", "")))
		"pass_turn":
			return engine.pass_turn(pid)
	return {"ok": false, "reason": "未知动作"}


# ==================== 零作弊公开视图与实盘时间轴精算 ====================

func _get_raw_opponent(engine: WhiteRoomEngine, my_pid: String) -> Dictionary:
	for p in engine.state.get("players", []):
		var pd: Dictionary = p
		if String(pd.get("id", "")) != my_pid:
			return pd
	return {}


func _build_public_opponent_view(engine: WhiteRoomEngine, my_pid: String) -> Dictionary:
	var raw_opp: Dictionary = _get_raw_opponent(engine, my_pid)
	if raw_opp.is_empty():
		return {}
	var ph: String = engine.get_phase()
	var pub_hand_cnt: int = int(raw_opp.get("publicHandCount", (raw_opp.get("hand", []) as Array).size()))
	var pub: Dictionary = {
		"id": String(raw_opp.get("id", "")),
		"name": String(raw_opp.get("name", "")),
		"isAi": bool(raw_opp.get("isAi", false)),
		"roleId": null if ph.begins_with("setup_") else raw_opp.get("roleId", null),
		"roleIds": [] if ph.begins_with("setup_") else (raw_opp.get("roleIds", []) as Array).duplicate(),
		"talentIds": [] if ph.begins_with("setup_") else (raw_opp.get("talentIds", []) as Array).duplicate(),
		"expValue": int(raw_opp.get("expValue", 20)),
		"sanity": int(raw_opp.get("sanity", 70)),
		"bond": int(raw_opp.get("bond", 25)),
		"attributes": (raw_opp.get("attributes", {}) as Dictionary).duplicate(true),
		"resources": (raw_opp.get("resources", {}) as Dictionary).duplicate(true),
		"hand": [],
		"publicHandCount": pub_hand_cnt,
		"inPlayGreens": (raw_opp.get("inPlayGreens", []) as Array).duplicate(),
		"inPlayBlues": (raw_opp.get("inPlayBlues", []) as Array).duplicate(),
		"settledEvents": (raw_opp.get("settledEvents", []) as Array).duplicate(),
		"cardTokens": (raw_opp.get("cardTokens", {}) as Dictionary).duplicate(true),
		"bonusTags": (raw_opp.get("bonusTags", []) as Array).duplicate(),
		"extraAutonomyLimit": int(raw_opp.get("extraAutonomyLimit", 0)),
		"autonomyUsedToday": int(raw_opp.get("autonomyUsedToday", 0)),
		"activatedBluesToday": (raw_opp.get("activatedBluesToday", []) as Array).duplicate(),
		"activatedRolesToday": (raw_opp.get("activatedRolesToday", []) as Array).duplicate(),
		"passedToday": bool(raw_opp.get("passedToday", false)),
		"actionsTakenThisTurn": int(raw_opp.get("actionsTakenThisTurn", 0)),
		"draftPack": [],
		"draftedCards": [],
		"draftedTalents": [],
		"draftedRoles": [],
		"initialDealtRoles": [],
		"initialDealtTalents": [],
		"morningCandidates": []
	}
	return pub


func _get_public_deck_available_count(engine: WhiteRoomEngine) -> int:
	if engine.sim_blind_mode:
		return maxi(0, engine.sim_blind_deck_avail)
	var dp_cnt: int = (engine.state.get("drawPile", []) as Array).size()
	var dc_cnt: int = (engine.state.get("discardPile", []) as Array).size()
	if dp_cnt == 0 and engine.sim_blind_deck_avail > 0:
		return engine.sim_blind_deck_avail
	return dp_cnt + dc_cnt


func _remaining_track_steps(engine: WhiteRoomEngine) -> int:
	var tracks: Dictionary = engine.state.get("tracks", {})
	var r_max: int = int(engine._balance.get("routeMax", 12))
	var a_max: int = int(engine._balance.get("authorityMax", 8))
	var c_max: int = int(engine._balance.get("chaosMax", 14))
	return maxi(0, r_max - int(tracks.get("route", 0))) + maxi(0, a_max - int(tracks.get("authority", 0))) + maxi(0, c_max - int(tracks.get("chaos", 0)))


func _estimate_remaining_nights(engine: WhiteRoomEngine) -> float:
	var rem_steps: int = _remaining_track_steps(engine)
	if rem_steps <= 0:
		return 0.0
	var cur_day: int = int(engine.state.get("day", 1))
	var is_solo: bool = String(engine.state.get("mode", "solo")) == "solo"
	if is_solo:
		var solo_max: float = float(engine._balance.get("soloMaxDays", 10))
		return clampf(minf(float(rem_steps) / 4.3, maxf(0.0, solo_max - float(cur_day))), 0.0, 8.0)

	var pace_speed: float = 5.75 + 0.12 * float(maxi(0, cur_day - 1))
	var n_by_tracks: float = float(rem_steps) / pace_speed
	var n_by_day: float = maxf(0.28, 7.85 - float(cur_day) * 0.94)
	var n_rem: float = n_by_tracks * 0.82 + minf(n_by_tracks, n_by_day) * 0.18
	if rem_steps == 1:
		n_rem = minf(n_rem, 0.26)
	elif rem_steps == 2:
		n_rem = minf(n_rem, 0.52)
	return clampf(n_rem, 0.0, 6.0)


func _future_avg_lambda(n_rem: float) -> float:
	return 0.165 + 0.0145 * clampf(n_rem, 0.0, 6.0)


func _compute_dynamic_lambda(engine: WhiteRoomEngine, player: Dictionary, n_rem: float, hand_sta_demand: int, good_playable_cnt: int) -> float:
	var cur_sta: int = int((player.get("resources", {}) as Dictionary).get("stamina", 0))
	var min_std_cost: int = mini(
		engine._get_standard_action_cost(player, "sabotage"),
		mini(
			engine._get_standard_action_cost(player, "cooperate_exp"),
			engine._get_standard_action_cost(player, "scout_route")
		)
	)
	var std_floor: float = 1.0 / float(maxi(8, min_std_cost))
	var rem_steps: int = _remaining_track_steps(engine)
	if rem_steps == 0 and good_playable_cnt == 0 and hand_sta_demand <= 0:
		return 0.025

	var base_lam: float = 0.178 + 0.0245 * n_rem
	var scarcity: float = 0.0
	if hand_sta_demand > cur_sta:
		scarcity = clampf(float(hand_sta_demand - cur_sta) * 0.0022, 0.0, 0.032)
	elif cur_sta > hand_sta_demand + 18:
		scarcity = -clampf(float(cur_sta - hand_sta_demand - 18) * 0.0014, 0.0, 0.028)

	var target_lam: float = clampf(base_lam + scarcity, 0.185, 0.348)
	if n_rem >= 1.4 or good_playable_cnt >= 2:
		return target_lam

	var demand_keep: float = clampf(float(hand_sta_demand) / maxf(8.0, float(maxi(8, cur_sta))), 0.0, 1.0)
	if good_playable_cnt >= 1:
		demand_keep = maxf(demand_keep, 0.78)
	var time_keep: float = clampf(n_rem / 1.4, 0.0, 1.0)
	var keep_w: float = maxf(demand_keep, time_keep)
	return lerpf(std_floor, target_lam, keep_w)


# ==================== 全资源影子价格、锁留层与联动指标 ====================

func _is_award_funded(engine: WhiteRoomEngine, award_id: String) -> bool:
	for fa in engine.state.get("fundedAwards", []):
		if typeof(fa) == TYPE_DICTIONARY and String((fa as Dictionary).get("awardId", "")) == award_id:
			return true
	return false


func _is_milestone_claimed(engine: WhiteRoomEngine, ms_id: String) -> bool:
	for cm in engine.state.get("claimedMilestones", []):
		if typeof(cm) == TYPE_DICTIONARY and String((cm as Dictionary).get("milestoneId", "")) == ms_id:
			return true
	return false


func _count_person_relations(engine: WhiteRoomEngine, pid: String) -> int:
	var cnt: int = 0
	var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
	for pan_def in engine._balance.get("autonomyPanels", []):
		if String(pan_def.get("category", "")) == "person":
			var pst: Dictionary = pans_st.get(String(pan_def.get("id", "")), {})
			if engine._count_pid_in_seats(pst.get("seats", []), pid) > 0:
				cnt += 1
	return cnt


func _count_own_total_seats(engine: WhiteRoomEngine, pid: String) -> int:
	var cnt: int = 0
	var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
	for pk in pans_st.keys():
		cnt += engine._count_pid_in_seats((pans_st[pk] as Dictionary).get("seats", []), pid)
	return cnt


func _compute_sanity_marginal_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, n_rem: float, cur_san_override: int = -1) -> float:
	var s: int = int(player.get("sanity", 70)) if cur_san_override < 0 else cur_san_override
	var w: float = 0.024
	if s <= 0:
		w = 0.48
	elif s < 15:
		w = 0.28
	elif s < 26:
		w = 0.14
	elif s < 48:
		w = 0.055
	elif s < 72:
		w = 0.034

	var has_c30: bool = false
	for cid in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
		var cs: String = String(cid)
		if cs == "C30":
			has_c30 = true
		var cdef: Dictionary = engine._cards_by_id.get(cs, {})
		if cdef.has("vp") and typeof(cdef["vp"]) == TYPE_DICTIONARY:
			var vp_d: Dictionary = cdef["vp"]
			var per_s: int = int(vp_d.get("perSanity", 0))
			if per_s > 0:
				w += float(vp_d.get("multiplier", 1)) / float(per_s)

	if has_c30 and n_rem > 0.2 and s >= 68 and s <= 84:
		w += 0.11

	if _is_award_funded(engine, "aw_sanity"):
		var opp_s: int = int(opp_pub.get("sanity", 65))
		if absi(s - opp_s) <= 18:
			w += 0.13
		else:
			w += 0.05

	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_sanity") and s >= 70 and s < 85:
		w += 0.065

	for raw_hid in player.get("hand", []):
		var hdef: Dictionary = engine._cards_by_id.get(String(raw_hid), {})
		var req: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
		var min_s: int = int(req.get("minSanity", 0))
		if min_s >= 65 and s >= min_s - 14 and s <= min_s + 6:
			w = maxf(w, 0.135)
	return w


func _compute_bond_marginal_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, n_rem: float) -> float:
	var cur_b: int = int(player.get("bond", 25))
	var slope: float = 0.012

	for cid in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
		var cdef: Dictionary = engine._cards_by_id.get(String(cid), {})
		if cdef.has("vp") and typeof(cdef["vp"]) == TYPE_DICTIONARY:
			var vp_d: Dictionary = cdef["vp"]
			var per_b: int = int(vp_d.get("perBond", 0))
			if per_b > 0:
				slope += float(vp_d.get("multiplier", 1)) / float(per_b)

	for raw_hid in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
		var hdef: Dictionary = engine._cards_by_id.get(String(raw_hid), {})
		if hdef.has("vp") and typeof(hdef["vp"]) == TYPE_DICTIONARY:
			var hvp: Dictionary = hdef["vp"]
			var h_per_b: int = int(hvp.get("perBond", 0))
			if h_per_b > 0:
				var req_ok: bool = bool(engine._check_card_requirements(engine.state, player, hdef).get("ok", false))
				var prob_p: float = 0.74 if (req_ok or n_rem >= 3.0) else 0.36
				slope += prob_p * (float(hvp.get("multiplier", 1)) / float(h_per_b))
		var req_h: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
		var min_b: int = int(req_h.get("minBond", 0))
		var imm_h: Dictionary = hdef.get("immediateEffect", {}) if typeof(hdef.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var is_sac: bool = int(imm_h.get("bondLose", 0)) > 0 or int(imm_h.get("bondSpend", 0)) > 0
		if min_b > 0 and not is_sac and cur_b >= min_b - 15 and cur_b <= min_b + 8:
			slope = maxf(slope, 0.115)

	if _is_award_funded(engine, "aw_bond"):
		var opp_b: int = int(opp_pub.get("bond", 30))
		if absi(cur_b - opp_b) <= 22:
			slope += 0.145
		else:
			slope += 0.055

	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_bond") and cur_b >= 36 and cur_b < 55:
		slope += 0.075

	if n_rem <= 0.05 and cur_b >= 98:
		return 0.005
	return slope


func _compute_draw_stamina_equiv(engine: WhiteRoomEngine, player: Dictionary, n_rem: float, good_playable_cnt: int, lambda_val: float) -> float:
	var pid: String = String(player.get("id", "p2"))
	var g_disc: float = float(maxi(1, engine._get_discard_card_stamina_gain(player)))
	if _get_public_deck_available_count(engine) <= 0:
		return 0.0

	var p_res: Dictionary = player.get("resources", {})
	var buy_power: float = (
		float(p_res.get("stamina", 0))
		+ float(p_res.get("psy", 0)) * float(engine._get_psy_conversion_rate(player))
		+ float(p_res.get("trust", 0)) * float(engine._get_trust_conversion_rate(player))
	)
	var hand_sz: int = (player.get("hand", []) as Array).size()

	if n_rem <= 0.05:
		if buy_power >= 12.0 and good_playable_cnt == 0:
			return g_disc + 2.35
		elif buy_power >= 7.0:
			return g_disc + 1.15
		return g_disc + 0.12

	var hunger: float = 1.0
	if good_playable_cnt <= 1 and buy_power >= 14.0:
		hunger = 1.46
	elif good_playable_cnt == 2 and buy_power >= 12.0:
		hunger = 1.25
	elif good_playable_cnt == 3:
		hunger = 1.04
	elif good_playable_cnt >= 5 or hand_sz >= 10:
		hunger = 0.66
	elif hand_sz >= 8:
		hunger = 0.82

	var raw_s: float = g_disc + hunger * (2.45 + 0.40 * n_rem)
	if lambda_val < 0.22 and buy_power >= 24.0:
		raw_s += 0.85
	return raw_s


func _scan_reserved_skill_fuel(engine: WhiteRoomEngine, player: Dictionary, n_rem: float) -> Dictionary:
	var res_lock: Dictionary = {"psy": 0, "clue": 0, "opp": 0}
	if int(player.get("sanity", 70)) <= 0:
		return res_lock
	var deck_ok: bool = _get_public_deck_available_count(engine) > 0
	var used_roles: Array = player.get("activatedRolesToday", [])
	var used_blues: Array = player.get("activatedBluesToday", [])
	var p_res: Dictionary = player.get("resources", {})

	if deck_ok:
		for r in engine._get_player_roles(player):
			var rid: String = String(r["id"])
			if used_roles.has(rid):
				continue
			if rid == "R04":
				res_lock["psy"] = int(res_lock["psy"]) + 1

	for raw_bid in player.get("inPlayBlues", []):
		var bid: String = String(raw_bid)
		if used_blues.has(bid) or not engine._cards_by_id.has(bid):
			continue
		var bdef: Dictionary = engine._cards_by_id[bid]
		var act: Dictionary = bdef.get("blueAction", {}) if typeof(bdef.get("blueAction")) == TYPE_DICTIONARY else {}
		if act.is_empty():
			continue
		var rsp: Dictionary = act.get("resourcesSpend", {}) if typeof(act.get("resourcesSpend")) == TYPE_DICTIONARY else {}
		var draws: bool = int(act.get("drawCards", 0)) > 0 or int(act.get("lookTopPickOne", 0)) > 0 or bool(act.get("peekTop2Pick1Free", false))
		if draws and deck_ok:
			if int(rsp.get("psy", 0)) > 0:
				res_lock["psy"] = int(res_lock["psy"]) + int(rsp["psy"])
			if int(rsp.get("clue", 0)) > 0:
				res_lock["clue"] = int(res_lock["clue"]) + int(rsp["clue"])
			if int(rsp.get("opp", 0)) > 0:
				res_lock["opp"] = int(res_lock["opp"]) + int(rsp["opp"])
		elif bid == "C172" and deck_ok:
			res_lock["clue"] = int(res_lock["clue"]) + 1
		elif (bid == "C54" or bid == "C145" or bid == "C183" or bid == "C51") and n_rem >= 0.8 and int(rsp.get("opp", 0)) > 0:
			res_lock["opp"] = int(res_lock["opp"]) + 1

	res_lock["psy"] = mini(int(p_res.get("psy", 0)), int(res_lock["psy"]))
	res_lock["clue"] = mini(int(p_res.get("clue", 0)), int(res_lock["clue"]))
	res_lock["opp"] = mini(int(p_res.get("opp", 0)), int(res_lock["opp"]))
	return res_lock


func _compute_salvage_expected_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, sample_m: int, ctx: Dictionary, public_discard_override: Array = []) -> float:
	var p_id_s: String = String(player.get("id", ""))
	if not _active_root_pid.is_empty() and p_id_s != _active_root_pid:
		var opp_disc_cnt: int = public_discard_override.size() if not public_discard_override.is_empty() else (engine.state.get("discardPile", []) as Array).size()
		if opp_disc_cnt <= 0 and not (engine.sim_blind_mode and engine.sim_blind_discard_avail > 0):
			return 0.0
		return clampf((0.78 + 0.12 * float(mini(sample_m, 5))) * float(ctx["s_draw"]) * float(ctx["lambda"]), 0.0, 2.2)

	var k_req: int = clampi(sample_m, 1, 6)
	if not _active_root_pid.is_empty() and p_id_s == _active_root_pid:
		if _active_salvage_table.is_empty():
			var d_src: Array = _active_root_discard if not _active_root_discard.is_empty() else (public_discard_override if not public_discard_override.is_empty() else (engine.state.get("discardPile", []) as Array))
			_active_salvage_table = _build_root_salvage_table(engine, player, opp_pub, ctx, d_src)
		if _active_salvage_table.has(k_req):
			return float(_active_salvage_table[k_req])

	var disc: Array = public_discard_override if not public_discard_override.is_empty() else (engine.state.get("discardPile", []) as Array)
	if disc.is_empty():
		if engine.sim_blind_mode and engine.sim_blind_discard_avail > 0:
			return float(ctx["s_draw"]) * float(ctx["lambda"]) * 0.88
		return 0.0
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "salv:%s:%d:%d" % [p_id_s, sample_m, disc.size()]
	if memo.has(mkey):
		return float(memo[mkey])
	if bool(ctx.get("_in_salvage", false)):
		return float(ctx["s_draw"]) * float(ctx["lambda"]) * 0.90
	ctx["_in_salvage"] = true
	var d_sz: int = disc.size()
	var k: int = clampi(sample_m, 1, d_sz)
	var g_floor: float = float(maxi(1, engine._get_discard_card_stamina_gain(player))) * float(ctx["lambda"])
	var vals: Array[float] = []
	for raw_cid in disc:
		var cid: String = String(raw_cid)
		var v: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
		vals.append(maxf(g_floor, v))
	ctx["_in_salvage"] = false
	vals.sort()

	if k == 1:
		var s_one: float = 0.0
		for v1 in vals:
			s_one += v1
		var res_one: float = s_one / float(d_sz)
		memo[mkey] = res_one
		return res_one

	var expected_max: float = 0.0
	for i in range(k - 1, d_sz):
		var weight: float = float(k) / float(d_sz)
		for r in range(1, k):
			weight *= float(i - r + 1) / float(d_sz - r)
		expected_max += vals[i] * weight
	memo[mkey] = expected_max
	return expected_max


func _build_root_salvage_table(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary, disc: Array) -> Dictionary:
	var table: Dictionary = {}
	if disc.is_empty():
		for m_empty in range(1, 7):
			table[m_empty] = 0.0
		return table
	var d_sz: int = disc.size()
	var g_floor: float = float(maxi(1, engine._get_discard_card_stamina_gain(player))) * float(ctx["lambda"])
	var vals: Array[float] = []
	for raw_cid in disc:
		var cid: String = String(raw_cid)
		var v: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
		vals.append(maxf(g_floor, v))
	vals.sort()

	var sum_all: float = 0.0
	for v1 in vals:
		sum_all += v1
	table[1] = sum_all / float(d_sz)

	for m_q in range(2, 7):
		var k: int = mini(m_q, d_sz)
		if k == 1:
			table[m_q] = float(table[1])
			continue
		var exp_m: float = 0.0
		for i in range(k - 1, d_sz):
			var weight: float = float(k) / float(d_sz)
			for r in range(1, k):
				weight *= float(i - r + 1) / float(d_sz - r)
			exp_m += vals[i] * weight
		table[m_q] = exp_m
	return table


# ==================== 态势上下文构建与五项体系标志联动估值 ====================

func _build_eval_context(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, public_discard_snap: Array = [], fast_public_opp: bool = false) -> Dictionary:
	var pid: String = String(player.get("id", "p2"))
	var n_rem: float = _estimate_remaining_nights(engine)
	var rem_tracks: int = _remaining_track_steps(engine)
	var p_res: Dictionary = player.get("resources", {})
	var psy_rate: int = maxi(1, engine._get_psy_conversion_rate(player))
	var trust_rate: int = maxi(1, engine._get_trust_conversion_rate(player))
	var pre_tags: Dictionary = (player["tagCounts"] as Dictionary) if (player.has("tagCounts") and typeof(player["tagCounts"]) == TYPE_DICTIONARY) else engine._count_player_in_play_tags(player)

	if fast_public_opp:
		var lam_opp: float = _compute_dynamic_lambda(engine, player, n_rem, 10, 2)
		var s_draw_opp: float = _compute_draw_stamina_equiv(engine, player, n_rem, 2, lam_opp)
		var w_san_opp: float = _compute_sanity_marginal_vp(engine, player, opp_pub, n_rem)
		var w_bond_opp: float = _compute_bond_marginal_vp(engine, player, opp_pub, n_rem)
		return {
			"pid": pid,
			"n_rem": n_rem,
			"rem_tracks": rem_tracks,
			"lambda": lam_opp,
			"future_lambda": _future_avg_lambda(n_rem),
			"s_draw": s_draw_opp,
			"w_san": w_san_opp,
			"w_bond": w_bond_opp,
			"psy_rate": psy_rate,
			"trust_rate": trust_rate,
			"reserved_fuel": {"psy": 0, "clue": 0, "opp": 0},
			"reserve_trust_seat": 0,
			"pure_psy_demand": 6,
			"pure_trust_demand": 6,
			"dual_offset_demand": 0,
			"good_playable_cnt": 2,
			"hand_sta_demand": 10,
			"tags": pre_tags,
			"public_discard": public_discard_snap if not public_discard_snap.is_empty() else (engine.state.get("discardPile", []) as Array),
			"tag_marginal_vp": {},
			"_memo": {}
		}

	var hand_sta_demand: int = 0
	var good_playable_cnt: int = 0
	var pure_psy_demand: int = 0
	var pure_trust_demand: int = 0
	var dual_offset_demand: int = 0

	for raw_cid in player.get("hand", []):
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			continue
		var card: Dictionary = engine._cards_by_id[cid]
		var req_ok: bool = bool(engine._check_card_requirements(engine.state, player, card).get("ok", false))
		var eff_cost: int = engine._get_effective_card_cost(player, card)
		var c_tags: Array = card.get("tags", [])
		var has_p: bool = c_tags.has("psy")
		var has_t: bool = c_tags.has("trust")
		if req_ok:
			if has_p and has_t:
				dual_offset_demand += eff_cost
			elif has_p:
				pure_psy_demand += eff_cost
			elif has_t:
				pure_trust_demand += eff_cost
			var approx_offset: int = (int(p_res.get("psy", 0)) * psy_rate if has_p else 0) + (int(p_res.get("trust", 0)) * trust_rate if has_t else 0)
			var cash_need: int = maxi(0, eff_cost - approx_offset)
			if cash_need <= int(p_res.get("stamina", 0)) + 6:
				good_playable_cnt += 1
				hand_sta_demand += cash_need

	var claimed_ms_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_ms_cnt < 3:
		for ms_def in engine._balance.get("milestones", []):
			var mid: String = String(ms_def["id"])
			if not _is_milestone_claimed(engine, mid):
				var mv: int = engine._get_milestone_metric_value(engine.state, player, String(ms_def["metric"]))
				if mv >= engine._get_milestone_target(engine.state, ms_def):
					hand_sta_demand += int(engine._balance.get("milestoneClaimStaminaCost", 8))
					good_playable_cnt += 1
					break

	var lam: float = _compute_dynamic_lambda(engine, player, n_rem, hand_sta_demand, good_playable_cnt)
	var s_draw: float = _compute_draw_stamina_equiv(engine, player, n_rem, good_playable_cnt, lam)
	var w_san: float = _compute_sanity_marginal_vp(engine, player, opp_pub, n_rem)
	var w_bond: float = _compute_bond_marginal_vp(engine, player, opp_pub, n_rem)
	var res_lock: Dictionary = _scan_reserved_skill_fuel(engine, player, n_rem)

	var reserve_trust_seat: int = 0
	if n_rem >= 2.2:
		for pan_id in ["teacher_ye", "nurse", "kishimoto", "yangdai", "liulan"]:
			var p_def: Dictionary = engine._panels_by_id.get(pan_id, {})
			if p_def.is_empty():
				continue
			var pst: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get(pan_id, {})
			var seats: Array = pst.get("seats", [])
			var max_own: int = 2 if engine._player_allows_duplicate_autonomy_seat(player) else 1
			if engine._count_pid_in_seats(seats, pid) < max_own and seats.size() < engine._get_panel_max_seats(p_def):
				var t_need: int = engine._get_build_relation_trust_cost(player, p_def)
				var cur_t: int = int(p_res.get("trust", 0))
				if cur_t >= t_need and cur_t <= t_need + 1:
					reserve_trust_seat = t_need
					break

	var ctx: Dictionary = {
		"pid": pid,
		"n_rem": n_rem,
		"rem_tracks": rem_tracks,
		"lambda": lam,
		"future_lambda": _future_avg_lambda(n_rem),
		"s_draw": s_draw,
		"w_san": w_san,
		"w_bond": w_bond,
		"psy_rate": psy_rate,
		"trust_rate": trust_rate,
		"reserved_fuel": res_lock,
		"reserve_trust_seat": reserve_trust_seat,
		"pure_psy_demand": pure_psy_demand,
		"pure_trust_demand": pure_trust_demand,
		"dual_offset_demand": dual_offset_demand,
		"good_playable_cnt": good_playable_cnt,
		"hand_sta_demand": hand_sta_demand,
		"tags": pre_tags,
		"public_discard": public_discard_snap if not public_discard_snap.is_empty() else (engine.state.get("discardPile", []) as Array),
		"_memo": {}
	}
	ctx["tag_marginal_vp"] = _compute_all_tag_marginal_vp(engine, player, opp_pub, ctx)
	return ctx


func _estimate_card_intrinsic_vp_gain(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card: Dictionary, ctx: Dictionary) -> float:
	var n_rem: float = float(ctx["n_rem"])
	var val: float = 0.0

	if card.has("immediateEffect") and typeof(card["immediateEffect"]) == TYPE_DICTIONARY:
		val += _score_effect_vp(engine, player, opp_pub, card["immediateEffect"], ctx, String(card.get("id", "")), true)

	if card.has("passive") and typeof(card["passive"]) == TYPE_DICTIONARY and n_rem > 0.05:
		val += _score_passive_vp(engine, player, card["passive"], ctx, true)

	if card.has("blueAction") and typeof(card["blueAction"]) == TYPE_DICTIONARY:
		var ba: Dictionary = card["blueAction"]
		var once_v: float = maxf(0.0, _score_effect_vp(engine, player, opp_pub, ba, ctx, String(card.get("id", "")), true) - 0.16)
		var uses: float = 1.0 if n_rem <= 0.05 else (0.92 + n_rem * 0.78)
		val += once_v * uses

	if card.has("vp") and typeof(card["vp"]) == TYPE_DICTIONARY:
		val += _estimate_endgame_card_vp(engine, player, card, ctx)

	return val


func _estimate_endgame_card_vp(engine: WhiteRoomEngine, player: Dictionary, card: Dictionary, ctx: Dictionary, already_in_play: bool = false) -> float:
	var vp: Dictionary = card.get("vp", {})
	if vp.is_empty():
		return 0.0
	var n_rem: float = float(ctx["n_rem"])
	var pid: String = String(player.get("id", "p2"))
	var tags: Dictionary = ctx["tags"]
	var mult: float = float(vp.get("multiplier", 1))
	var total: float = float(vp.get("fixed", 0))
	var cid: String = String(card.get("id", ""))

	if vp.has("perTag") and typeof(vp["perTag"]) == TYPE_DICTIONARY:
		var pt: Dictionary = vp["perTag"]
		var tg_k: String = String(pt.get("tag", ""))
		var per_n: float = maxf(1.0, float(pt.get("per", 1)))
		var cur_cnt: float = float(tags.get(tg_k, 0))
		var self_add: float = 0.0 if already_in_play else (1.0 if (String(card.get("type", "")) != "red" and (card.get("tags", []) as Array).has(tg_k)) else 0.0)
		var hand_match: float = 0.0
		for raw_h in player.get("hand", []):
			var hc: Dictionary = engine._cards_by_id.get(String(raw_h), {})
			if String(raw_h) != cid and String(hc.get("type", "")) != "red" and (hc.get("tags", []) as Array).has(tg_k):
				hand_match += 0.72
		var est_cnt: float = cur_cnt + self_add + (0.0 if n_rem <= 0.05 else (hand_match + n_rem * 0.85))
		var pts: float = floor(est_cnt / per_n) * mult if n_rem <= 0.05 else (est_cnt / per_n) * mult
		total += pts

	if vp.has("perBond") and int(vp["perBond"]) > 0:
		var div_b: float = float(vp["perBond"])
		var cur_b: float = float(player.get("bond", 25))
		var est_b: float = cur_b if n_rem <= 0.05 else clampf(cur_b + n_rem * 7.5 + 8.0, 20.0, 96.0)
		total += (floor(est_b / div_b) if n_rem <= 0.05 else (est_b / div_b)) * mult

	if vp.has("perSanity") and int(vp["perSanity"]) > 0:
		var div_s: float = float(vp["perSanity"])
		var cur_s: float = float(player.get("sanity", 70))
		var est_s: float = cur_s if n_rem <= 0.05 else clampf(cur_s + n_rem * 2.8, 52.0, 94.0)
		total += (floor(est_s / div_s) if n_rem <= 0.05 else (est_s / div_s)) * mult

	if vp.has("perSettledEvent") and int(vp["perSettledEvent"]) > 0:
		var div_e: float = float(vp["perSettledEvent"])
		var self_e: float = 0.0 if already_in_play else (1.0 if String(card.get("type", "")) == "red" else 0.0)
		var cur_e: float = float((player.get("settledEvents", []) as Array).size()) + self_e
		var hand_red: float = 0.0
		for raw_hr in player.get("hand", []):
			if String(raw_hr) != cid and String((engine._cards_by_id.get(String(raw_hr), {}) as Dictionary).get("type", "")) == "red":
				hand_red += 0.75
		var est_e: float = cur_e if n_rem <= 0.05 else (cur_e + hand_red + n_rem * 0.78)
		total += (floor(est_e / div_e) if n_rem <= 0.05 else (est_e / div_e)) * mult

	if vp.has("perAllAutonomySeats") and int(vp["perAllAutonomySeats"]) > 0:
		var div_a: float = float(vp["perAllAutonomySeats"])
		var all_s: float = 0.0
		var pans_a: Dictionary = engine.state.get("autonomyPanels", {})
		for pk in pans_a.keys():
			all_s += float(((pans_a[pk] as Dictionary).get("seats", []) as Array).size())
		var est_a: float = all_s if n_rem <= 0.05 else (all_s + n_rem * 0.95)
		total += (floor(est_a / div_a) if n_rem <= 0.05 else (est_a / div_a)) * mult

	if vp.has("perOwnAutonomySeats") and int(vp["perOwnAutonomySeats"]) > 0:
		var div_o: float = float(vp["perOwnAutonomySeats"])
		var own_s: float = float(_count_own_total_seats(engine, pid))
		var est_o: float = own_s if n_rem <= 0.05 else (own_s + n_rem * 0.52)
		total += (floor(est_o / div_o) if n_rem <= 0.05 else (est_o / div_o)) * mult

	if vp.has("perSelfToken") and int(vp["perSelfToken"]) > 0:
		var div_t: float = float(vp["perSelfToken"])
		var cur_tok: float = float((player.get("cardTokens", {}) as Dictionary).get(cid, 0)) if already_in_play else 0.0
		var add_per_act: float = 1.0
		var has_tok_act: bool = false
		if card.has("blueAction") and typeof(card["blueAction"]) == TYPE_DICTIONARY and (card["blueAction"] as Dictionary).has("addSelfTokens"):
			has_tok_act = true
			add_per_act = float((card["blueAction"] as Dictionary).get("addSelfTokens", 1))
		var today_avail: float = 0.0
		if has_tok_act and not bool(player.get("passedToday", false)):
			if not already_in_play or not (player.get("activatedBluesToday", []) as Array).has(cid):
				today_avail = add_per_act
		var future_tok: float = 0.0 if n_rem <= 0.05 else (n_rem * 0.85 * add_per_act)
		var est_tok: float = cur_tok + (0.0 if (already_in_play and n_rem <= 0.05) else (today_avail + future_tok))
		total += (floor(est_tok / div_t) if n_rem <= 0.05 else (est_tok / div_t)) * mult

	if vp.has("maxTotal"):
		total = minf(float(vp["maxTotal"]), total)
	elif vp.has("maxVp"):
		total = minf(float(vp["maxVp"]), total)
	return total


func _compute_all_tag_marginal_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var tags: Dictionary = ctx["tags"]
	var opp_tags: Dictionary = engine._count_player_in_play_tags(opp_pub) if not opp_pub.is_empty() else {}
	var n_rem: float = float(ctx["n_rem"])
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var psy_rate: float = float(ctx["psy_rate"])
	var trust_rate: float = float(ctx["trust_rate"])

	for tk in WhiteRoomEngine.ALL_TAG_KEYS:
		out[tk] = 0.0
	out["settled_event"] = 0.0

	# ② 已在场 perTag / perSettledEvent 终局分增量
	var all_in_play: Array = (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array) + (player.get("settledEvents", []) as Array)
	for raw_ip in all_in_play:
		var ip_def: Dictionary = engine._cards_by_id.get(String(raw_ip), {})
		if ip_def.has("vp") and typeof(ip_def["vp"]) == TYPE_DICTIONARY:
			var vp_d: Dictionary = ip_def["vp"]
			var mult: float = float(vp_d.get("multiplier", 1))
			if vp_d.has("perTag") and typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
				var pt: Dictionary = vp_d["perTag"]
				var tg_k: String = String(pt.get("tag", ""))
				var per_n: int = maxi(1, int(pt.get("per", 1)))
				var cur_t: int = int(tags.get(tg_k, 0))
				if n_rem <= 0.25:
					var step_vp: float = float(int((cur_t + 1) / per_n) - int(cur_t / per_n)) * mult
					out[tg_k] = float(out.get(tg_k, 0.0)) + step_vp
				else:
					out[tg_k] = float(out.get(tg_k, 0.0)) + (mult / float(per_n))
			if int(vp_d.get("perSettledEvent", 0)) > 0:
				var per_e: int = maxi(1, int(vp_d["perSettledEvent"]))
				var cur_e: int = (player.get("settledEvents", []) as Array).size()
				if n_rem <= 0.25:
					out["settled_event"] = float(out["settled_event"]) + float(int((cur_e + 1) / per_e) - int(cur_e / per_e)) * mult
				else:
					out["settled_event"] = float(out["settled_event"]) + (mult / float(per_e))

	# ③ & ④ 手牌及轮抽池中未解锁高门槛大牌分摊解锁价值 + 待上桌核心双向协同
	var pool: Array = (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array)
	for raw_hc in pool:
		var hdef: Dictionary = engine._cards_by_id.get(String(raw_hc), {})
		if hdef.is_empty():
			continue
		var eff_c: float = float(engine._get_effective_card_cost(player, hdef))
		var h_tags: Array = hdef.get("tags", [])
		var cost_vp: float = eff_c * lam * (0.76 if (h_tags.has("psy") or h_tags.has("trust")) else 0.94)
		var est_gain: float = float(hdef.get("cost", 8)) * 0.24 + (3.2 if hdef.has("vp") else 1.4) + (2.4 if (hdef.has("passive") or hdef.has("blueAction")) else 0.0)
		var pi_c: float = clampf(est_gain - cost_vp + 1.4, 0.6, 6.8)

		var req: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
		if int(req.get("minTruth", 0)) > int(tags.get("truth", 0)) and n_rem > 0.15:
			var k_tr: int = int(req["minTruth"]) - int(tags.get("truth", 0))
			if k_tr <= 5:
				out["truth"] = float(out["truth"]) + (pow(0.72, float(k_tr - 1)) / float(k_tr)) * pi_c

		if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY and n_rem > 0.15:
			var mt: Dictionary = req["minTag"]
			var req_tg: String = String(mt.get("tag", ""))
			var k_tg: int = int(mt.get("count", 1)) - int(tags.get(req_tg, 0))
			if not req_tg.is_empty() and k_tg >= 1 and k_tg <= 5:
				out[req_tg] = float(out.get(req_tg, 0.0)) + (pow(0.72, float(k_tg - 1)) / float(k_tg)) * pi_c

		if hdef.has("vp") and typeof(hdef["vp"]) == TYPE_DICTIONARY and n_rem >= 1.0:
			var hvp: Dictionary = hdef["vp"]
			if hvp.has("perTag") and typeof(hvp["perTag"]) == TYPE_DICTIONARY:
				var hpt: Dictionary = hvp["perTag"]
				var htg: String = String(hpt.get("tag", ""))
				var hper: float = maxf(1.0, float(hpt.get("per", 2)))
				if not htg.is_empty():
					out[htg] = float(out.get(htg, 0.0)) + 0.55 * (float(hvp.get("multiplier", 1)) / hper)
			if int(hvp.get("perSettledEvent", 0)) > 0:
				out["settled_event"] = float(out["settled_event"]) + 0.50 * (float(hvp.get("multiplier", 1)) / maxf(1.0, float(hvp["perSettledEvent"])))

	# ⑤ 未满里程碑与已开/争夺中奖项的边际名次期望分
	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_truth"):
		var tr_now: int = int(tags.get("truth", 0))
		if tr_now < 3:
			var k_ms: int = 3 - tr_now
			var ms_net: float = maxf(0.8, 4.0 - 8.0 * lam + (1.2 if claimed_cnt == 2 else 0.4))
			out["truth"] = float(out["truth"]) + (pow(0.76, float(k_ms - 1)) / float(k_ms)) * ms_net

	if _is_award_funded(engine, "aw_truth"):
		var d_tr: int = int(tags.get("truth", 0)) - int(opp_tags.get("truth", 0))
		out["truth"] = float(out["truth"]) + _award_unit_marginal_vp(d_tr, n_rem)
	if _is_award_funded(engine, "aw_items"):
		var my_io: int = int(tags.get("item", 0)) + int(tags.get("outside", 0))
		var op_io: int = int(opp_tags.get("item", 0)) + int(opp_tags.get("outside", 0))
		var m_io: float = _award_unit_marginal_vp(my_io - op_io, n_rem)
		out["item"] = float(out["item"]) + m_io
		out["outside"] = float(out["outside"]) + m_io
	if _is_award_funded(engine, "aw_events"):
		var my_ev: int = (player.get("settledEvents", []) as Array).size()
		var op_ev: int = (opp_pub.get("settledEvents", []) as Array).size()
		out["settled_event"] = float(out["settled_event"]) + _award_unit_marginal_vp(my_ev - op_ev, n_rem)

	var _unused_draw: float = s_draw + psy_rate + trust_rate
	if _unused_draw < -9999.0:
		out["psy"] = 0.0
	return out


func _award_unit_marginal_vp(diff_now: int, n_rem: float) -> float:
	if n_rem <= 0.08:
		if diff_now == -1 or diff_now == 0:
			return 4.0
		return 0.0
	if diff_now == -1 or diff_now == 0:
		return 2.35 if n_rem <= 1.6 else 1.45
	if diff_now == -2 or diff_now == 1:
		return 1.15 if n_rem <= 2.2 else 0.85
	if absi(diff_now) <= 3:
		return 0.45
	return 0.14


func _score_on_play_triggers_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card: Dictionary, ctx: Dictionary) -> float:
	var c_id: String = String(card.get("id", ""))
	var c_tags: Array = card.get("tags", [])
	var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
	var adv_ch: bool = int(imm.get("advanceChaos", 0)) > 0
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var gain_vp: float = 0.0

	for entry in engine._get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		var src_cid: String = String(entry["sourceCardId"])
		if (c_tags.has("scheme") or adv_ch) and int(pas.get("onSchemeOrAdvanceChaosGainHazard", 0)) > 0:
			gain_vp += float(pas["onSchemeOrAdvanceChaosGainHazard"]) * 0.56

		if pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
			var mcd: Dictionary = pas["onPlayMinCostDraw"]
			var inc_mc: bool = bool(mcd.get("includeSelf", false))
			if (inc_mc or src_cid != c_id) and int(card.get("cost", 0)) >= int(mcd.get("minBaseCost", 16)):
				gain_vp += float(mcd.get("drawCards", 1)) * s_draw * lam

		if pas.has("onPlayTagTriggers"):
			for trig_raw in pas["onPlayTagTriggers"]:
				var trig: Dictionary = trig_raw
				var inc_self: bool = bool(trig.get("includeSelf", false))
				if not inc_self and src_cid == c_id:
					continue
				var hit: bool = false
				for ct in c_tags:
					if (trig.get("tags", []) as Array).has(String(ct)):
						hit = true
						break
				if not hit:
					continue
				if trig.has("reward") and typeof(trig["reward"]) == TYPE_DICTIONARY:
					var rw: Dictionary = trig["reward"]
					gain_vp += float(rw.get("stamina", 0)) * lam
					gain_vp += float(rw.get("clue", 0)) * 0.68
					gain_vp += float(rw.get("trust", 0)) * float(ctx["trust_rate"]) * lam * 0.80
					gain_vp += float(rw.get("psy", 0)) * float(ctx["psy_rate"]) * lam * 0.78
					gain_vp += float(rw.get("sanity", 0)) * float(ctx["w_san"])
					gain_vp += float(rw.get("bond", 0)) * float(ctx["w_bond"])
					gain_vp += float(rw.get("drawCards", 0)) * s_draw * lam
				gain_vp += float(trig.get("sanityGain", 0)) * float(ctx["w_san"])
				gain_vp += float(trig.get("bondGain", 0)) * float(ctx["w_bond"])
				gain_vp += float(trig.get("drawCards", 0)) * s_draw * lam
				if int(trig.get("addSelfTokens", 0)) > 0:
					var auto_n: int = engine._get_card_auto_draw_per_tokens(src_cid)
					if auto_n > 0:
						var cur_tok: int = int((player.get("cardTokens", {}) as Dictionary).get(src_cid, 0))
						var fires: bool = cur_tok + int(trig["addSelfTokens"]) >= auto_n
						gain_vp += (1.0 if fires else 0.52) * s_draw * lam
					else:
						gain_vp += float(trig["addSelfTokens"]) * 0.45 * s_draw * lam
				if trig.has("chooseOne"):
					gain_vp += _score_effect_vp(engine, player, opp_pub, {"chooseOne": trig["chooseOne"]}, ctx, src_cid, true)
	return gain_vp


# ==================== 全词条效果与常驻被动精确净胜分折算 ====================

func _score_effect_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, eff: Dictionary, ctx: Dictionary, self_cid: String = "", prospective: bool = false) -> float:
	if eff.is_empty():
		return 0.0
	var val: float = 0.0
	var n_rem: float = float(ctx["n_rem"])
	var lam: float = float(ctx["lambda"])
	var f_lam: float = float(ctx["future_lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var w_san: float = float(ctx["w_san"])
	var w_bond: float = float(ctx["w_bond"])
	var pid: String = String(player.get("id", "p2"))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var r_max: int = int(engine._balance.get("routeMax", 12))
	var a_max: int = int(engine._balance.get("authorityMax", 8))
	var c_max: int = int(engine._balance.get("chaosMax", 14))
	var p_res: Dictionary = player.get("resources", {})
	var cur_san: int = int(player.get("sanity", 70))
	var cur_bond: int = int(player.get("bond", 25))
	var has_r03: bool = (player.get("roleIds", []) as Array).has("R03")

	if eff.has("expValue"):
		val += float(eff["expValue"]) * (1.0 + n_rem * f_lam)

	if eff.has("sanityGain"):
		var real_sg: int = mini(100 - cur_san, int(eff["sanityGain"]))
		val += float(real_sg) * w_san

	if eff.has("sanitySpend"):
		var sp_s: int = int(eff["sanitySpend"])
		var after_s: int = cur_san - sp_s
		if after_s <= 0:
			val -= 6.5
		elif after_s < 14:
			val -= float(sp_s) * maxf(0.24, w_san * 1.8)
		else:
			val -= float(sp_s) * w_san
		if has_r03 and after_s > 0:
			val += 3.0 * lam

	if eff.has("bondGain"):
		var real_bg: int = mini(100 - cur_bond, int(eff["bondGain"]))
		val += float(real_bg) * w_bond

	if eff.has("bondLose") or eff.has("bondSpend"):
		var raw_bl: int = int(eff.get("bondLose", 0)) + int(eff.get("bondSpend", 0))
		var real_bl: int = mini(cur_bond, raw_bl)
		val -= float(real_bl) * w_bond
		if w_bond >= 0.16 and real_bl >= 8:
			val -= 1.2

	if eff.has("attributes") and typeof(eff["attributes"]) == TYPE_DICTIONARY:
		var at: Dictionary = eff["attributes"]
		var aw_attr_m: float = _award_unit_marginal_vp(
			engine._get_milestone_metric_value(engine.state, player, "algebraic_attributes") - engine._get_milestone_metric_value(engine.state, opp_pub, "algebraic_attributes"),
			n_rem
		) if (_is_award_funded(engine, "aw_attrs") and not opp_pub.is_empty()) else 0.0
		for ak in at.keys():
			var dv: float = float(at[ak])
			var per_night_vp: float = f_lam
			match String(ak):
				"physique":
					per_night_vp = f_lam
				"compute":
					per_night_vp = float(ctx["psy_rate"]) * f_lam * 0.76
				"charm":
					per_night_vp = float(ctx["trust_rate"]) * f_lam * 0.78
				"freedom":
					per_night_vp = 1.15 if n_rem >= 1.5 else 0.55
				"perception":
					per_night_vp = 0.66 if int(tracks.get("route", 0)) < r_max else 0.22
				"scheme":
					per_night_vp = 0.58 if int(tracks.get("chaos", 0)) < c_max else 0.18
			val += dv * (n_rem * per_night_vp + aw_attr_m)

	if eff.has("resourcesGain") and typeof(eff["resourcesGain"]) == TYPE_DICTIONARY:
		var rg: Dictionary = eff["resourcesGain"]
		for rk in rg.keys():
			val += float(rg[rk]) * _unit_resource_vp(engine, player, String(rk), ctx, true)

	if eff.has("resourcesSpend") and typeof(eff["resourcesSpend"]) == TYPE_DICTIONARY:
		var rsp: Dictionary = eff["resourcesSpend"]
		for rk2 in rsp.keys():
			val -= float(rsp[rk2]) * _unit_resource_vp(engine, player, String(rk2), ctx, false)

	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		var sg: Dictionary = eff["scaledGain"]
		var factor: float = 0.0
		if sg.has("perTag"):
			factor = float((ctx["tags"] as Dictionary).get(String(sg["perTag"]), 0))
		elif sg.has("perAllSpendResource"):
			var sp_r: String = String(sg["perAllSpendResource"])
			factor = float(p_res.get(sp_r, 0))
			val -= factor * _unit_resource_vp(engine, player, sp_r, ctx, false)
		var t_res: String = String(sg.get("resource", "stamina"))
		var total_g: float = factor * float(sg.get("amount", 0))
		if t_res == "sanity":
			val += total_g * w_san
		elif t_res == "expValue":
			val += total_g * (1.0 + n_rem * f_lam)
		else:
			val += total_g * _unit_resource_vp(engine, player, t_res, ctx, true)

	if eff.has("burstResource") and typeof(eff["burstResource"]) == TYPE_DICTIONARY:
		var bs: Dictionary = eff["burstResource"]
		var b_rk: String = String(bs.get("resource", "hazard"))
		var b_min: int = maxi(1, int(bs.get("min", 2)))
		var b_max: int = maxi(b_min, int(bs.get("max", 7)))
		var sta_per: float = float(bs.get("staminaPerUnit", 3))
		var bonus_at: int = int(bs.get("bonusDrawAtLeast", 0))
		var avail_u: int = int(p_res.get(b_rk, 0))
		var unit_keep: float = 0.44 if (b_rk == "hazard" and int(tracks.get("chaos", 0)) < c_max) else 0.14
		if avail_u >= b_min:
			var use_u: int = mini(b_max, avail_u)
			var bg_vp: float = float(use_u) * (sta_per * lam - unit_keep)
			if bonus_at > 0 and use_u >= bonus_at:
				bg_vp += s_draw * lam
			elif bonus_at > 0 and use_u == bonus_at - 1 and n_rem >= 1.4 and int(p_res.get("stamina", 0)) >= 14 and not prospective:
				bg_vp -= 0.72
			val += bg_vp
		elif prospective and n_rem >= 1.8:
			var sch_attr: float = float((player.get("attributes", {}) as Dictionary).get("scheme", 0))
			var est_u: float = clampf(float(avail_u) + sch_attr * 1.2 + 1.4, 0.0, float(b_max))
			if est_u >= float(b_min) * 0.85:
				val += maxf(0.45, est_u * (sta_per * f_lam - 0.34) + (0.65 * s_draw * lam if bonus_at > 0 else 0.0))

	var pace_term: float = _compute_single_track_pace_vp(engine, player, opp_pub, ctx)

	if eff.has("advanceAuthority"):
		var adv_a: int = int(eff["advanceAuthority"])
		var cur_a: int = int(tracks.get("authority", 0))
		var real_a: int = mini(adv_a, maxi(0, a_max - cur_a))
		val += float(real_a) * (1.0 + n_rem * f_lam + pace_term)
		if real_a > 0 and (cur_a < 3 and cur_a + real_a >= 3 or cur_a < 6 and cur_a + real_a >= 6) and int(tracks.get("route", 0)) < r_max:
			val += 0.45

	if eff.has("advanceChaos"):
		var adv_c: int = int(eff["advanceChaos"])
		var cur_c: int = int(tracks.get("chaos", 0))
		var claimed_ch: Array = engine.state.get("claimedChaosSteps", [])
		for step_i in range(1, adv_c + 1):
			var nc: int = cur_c + step_i
			if nc <= c_max:
				val += 1.0 + n_rem * f_lam + pace_term
				if CHAOS_BONUS_STEPS.has(nc) and not claimed_ch.has(nc):
					val += _chaos_step_bonus_vp(engine, nc, ctx)

	if eff.has("lightMapNodes") or eff.has("lightOuterMapNodes"):
		var outer_only: bool = int(eff.get("lightOuterMapNodes", 0)) > 0 and int(eff.get("lightMapNodes", 0)) == 0
		var cnt_m: int = int(eff.get("lightMapNodes", 0)) + int(eff.get("lightOuterMapNodes", 0))
		var best_n_vp: float = _best_map_node_net_vp(engine, player, opp_pub, outer_only, int(eff.get("advanceAuthority", 0)), ctx)
		val += float(cnt_m) * best_n_vp

	if eff.has("drawCards"):
		val += float(eff["drawCards"]) * s_draw * lam

	if eff.has("lookTopPickOne") or bool(eff.get("peekTop2Pick1Free", false)):
		var look_k: int = maxi(2, int(eff.get("lookTopPickOne", 2)))
		var mult_k: float = 1.35 + 0.18 * float(maxi(0, look_k - 2))
		val += mult_k * s_draw * lam

	if eff.has("drawThenDiscard"):
		var d_cnt: int = int(eff["drawThenDiscard"])
		var worst_v: float = _worst_hand_card_keep_vp(engine, player, opp_pub, ctx)
		var loot_one: float = maxf(0.14 * s_draw * lam, 1.15 * s_draw * lam - worst_v)
		val += float(d_cnt) * loot_one

	if eff.has("salvageFromDiscard"):
		val += _compute_salvage_expected_vp(engine, player, opp_pub, int(eff["salvageFromDiscard"]), ctx, ctx["public_discard"])

	if int(eff.get("peekTopBuyCount", 0)) > 0 or bool(eff.get("peekTopBuyOrDiscard", false)):
		var p_cnt: int = maxi(1, int(eff.get("peekTopBuyCount", 1)))
		if int(p_res.get("stamina", 0)) >= 3 or prospective:
			val += float(p_cnt) * maxf(0.18, 0.56 * maxf(0.0, s_draw - 3.0) * lam + 0.16)

	if eff.has("freeRelationCategory"):
		var cat_s: String = String(eff["freeRelationCategory"])
		val += _best_free_relation_vp(engine, player, opp_pub, cat_s, ctx)

	if bool(eff.get("settleOwnAutonomyBonus", false)) and not bool(ctx.get("_in_settle_autonomy", false)):
		ctx["_in_settle_autonomy"] = true
		var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
		for pan_def in engine._balance.get("autonomyPanels", []):
			var pan_id: String = String(pan_def["id"])
			var own_c: int = engine._count_pid_in_seats((pans_st.get(pan_id, {}) as Dictionary).get("seats", []), pid)
			if own_c > 0:
				val += float(own_c) * _score_effect_vp(engine, player, opp_pub, pan_def.get("residentBonus", {}), ctx, "", prospective)
		ctx["_in_settle_autonomy"] = false

	if eff.has("addSelfTokens"):
		var add_t: float = float(eff["addSelfTokens"])
		var cdef_s: Dictionary = engine._cards_by_id.get(self_cid, {})
		if cdef_s.has("vp") and typeof(cdef_s["vp"]) == TYPE_DICTIONARY and int((cdef_s["vp"] as Dictionary).get("perSelfToken", 0)) > 0:
			var per_st: float = maxf(1.0, float((cdef_s["vp"] as Dictionary)["perSelfToken"]))
			val += (add_t / per_st) * float((cdef_s["vp"] as Dictionary).get("multiplier", 1))
		else:
			val += add_t * 3.0 * lam * 0.88

	if eff.has("addAnyItemTokens"):
		val += float(eff["addAnyItemTokens"]) * maxf(0.52, 0.52 * s_draw * lam)

	if eff.has("spendSelfTokens"):
		var sp_t: float = float(eff["spendSelfTokens"])
		if self_cid == "C36":
			val -= sp_t * 0.26 * s_draw * lam
		else:
			val -= sp_t * 3.0 * lam * 0.82

	if eff.has("extraAutonomyLimit"):
		val += float(eff["extraAutonomyLimit"]) * maxf(0.45, n_rem * 0.42)

	if eff.has("chooseOne"):
		var best_br: float = -999.0
		var found_br: bool = false
		for co in eff["chooseOne"]:
			var cod: Dictionary = co
			if cod.has("minBond") and cur_bond < int(cod["minBond"]):
				continue
			if cod.has("minSanity") and cur_san < int(cod["minSanity"]):
				continue
			var br_eff: Dictionary = cod.get("effect", cod)
			if br_eff.has("sanitySpend") and cur_san < int(br_eff["sanitySpend"]):
				continue
			var b_v: float = _score_effect_vp(engine, player, opp_pub, br_eff, ctx, self_cid, prospective)
			if b_v > best_br:
				best_br = b_v
				found_br = true
		if found_br:
			val += best_br

	return val


func _score_passive_vp(engine: WhiteRoomEngine, player: Dictionary, pas: Dictionary, ctx: Dictionary, include_hand: bool) -> float:
	if pas.is_empty():
		return 0.0
	var n_rem: float = float(ctx["n_rem"])
	if n_rem <= 0.05:
		return 0.0
	var lam: float = float(ctx["lambda"])
	var f_lam: float = float(ctx["future_lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var hand_ids: Array = player.get("hand", [])
	var p_res: Dictionary = player.get("resources", {})
	var val: float = 0.0

	if pas.has("globalCardDiscount"):
		var gd: float = float(pas["globalCardDiscount"])
		var future_cards: float = n_rem * 1.95 + (float(mini(5, hand_ids.size())) * 0.55 if include_hand else 0.0)
		val += gd * future_cards * f_lam

	if pas.has("psyRateBonus"):
		var pr_b: float = float(pas["psyRateBonus"])
		var stock_p: float = float(p_res.get("psy", 0))
		var comp_a: float = maxf(0.5, float((player.get("attributes", {}) as Dictionary).get("compute", 0)))
		val += pr_b * (minf(6.0, stock_p) * lam + n_rem * comp_a * f_lam * 0.85)

	if pas.has("trustRateBonus"):
		var tr_b: float = float(pas["trustRateBonus"])
		var stock_t: float = float(p_res.get("trust", 0))
		var chm_a: float = maxf(0.5, float((player.get("attributes", {}) as Dictionary).get("charm", 0)))
		val += tr_b * (minf(6.0, stock_t) * lam + n_rem * chm_a * f_lam * 0.85)

	if pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
		var hand_hits: int = 0
		var td: Dictionary = pas.get("tagDiscounts", {})
		var avg_amt: float = 2.0
		for tk in td.keys():
			avg_amt = maxf(avg_amt, float(td[tk]))
			if include_hand:
				for hid in hand_ids:
					if ((engine._cards_by_id.get(String(hid), {}) as Dictionary).get("tags", []) as Array).has(String(tk)):
						hand_hits += 1
		for atd in pas.get("anyTagDiscounts", []):
			var ad: Dictionary = atd
			avg_amt = maxf(avg_amt, float(ad.get("amount", 2)))
			if include_hand:
				for hid2 in hand_ids:
					var h_tgs: Array = (engine._cards_by_id.get(String(hid2), {}) as Dictionary).get("tags", [])
					for dt in ad.get("tags", []):
						if h_tgs.has(dt):
							hand_hits += 1
							break
		val += (float(hand_hits) * 0.82 * lam + n_rem * 1.15 * f_lam) * avg_amt

	if pas.has("discardStaminaBonus"):
		var db: float = float(pas["discardStaminaBonus"])
		val += db * (n_rem * 1.45 * f_lam + float(maxi(0, hand_ids.size() - 3)) * 0.45 * lam)

	if pas.has("autonomyCursorBonus"):
		val += float(pas["autonomyCursorBonus"]) * n_rem * 0.72

	if pas.has("onLightMapNode"):
		var rem_r: int = maxi(0, int(engine._balance.get("routeMax", 12)) - int((engine.state.get("tracks", {}) as Dictionary).get("route", 0)))
		val += minf(float(rem_r) * 0.65, n_rem * 1.05) * 0.68

	if bool(pas.get("allowDuplicateAutonomySeat", false)):
		val += n_rem * 0.58

	if pas.has("addSelfTokenOnVisitPanels") and typeof(pas["addSelfTokenOnVisitPanels"]) == TYPE_DICTIONARY:
		var vt: Dictionary = pas["addSelfTokenOnVisitPanels"]
		var p_cnt: float = clampf(float((vt.get("panelIds", []) as Array).size()), 1.0, 3.0)
		val += n_rem * (0.45 + 0.14 * p_cnt) * float(vt.get("amount", 1)) * 3.0 * f_lam

	if pas.has("onTrustTalkReward"):
		val += n_rem * 0.55 * 3.0 * f_lam

	if pas.has("onSanityLostGainStamina"):
		val += n_rem * 0.75 * float(pas["onSanityLostGainStamina"]) * f_lam

	if pas.has("onSchemeOrAdvanceChaosGainHazard"):
		val += n_rem * 0.85 * float(pas["onSchemeOrAdvanceChaosGainHazard"]) * 0.55

	if pas.has("onGainBonusTagTrigger"):
		val += n_rem * 0.50

	if pas.has("standardActionDiscounts"):
		val += n_rem * 0.42

	if pas.has("buildRelationTrustDiscount"):
		val += n_rem * 0.52 * float(pas["buildRelationTrustDiscount"])

	if pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
		var mcd: Dictionary = pas["onPlayMinCostDraw"]
		var min_bc: int = int(mcd.get("minBaseCost", 16))
		var hi_cnt: int = 0
		if include_hand:
			for hid3 in hand_ids:
				if int((engine._cards_by_id.get(String(hid3), {}) as Dictionary).get("cost", 0)) >= min_bc:
					hi_cnt += 1
		val += (float(hi_cnt) * 0.82 + n_rem * 0.48) * float(mcd.get("drawCards", 1)) * s_draw * lam

	if pas.has("onPlayTagTriggers"):
		for trig_raw in pas["onPlayTagTriggers"]:
			var trig: Dictionary = trig_raw
			var t_tags: Array = trig.get("tags", [])
			var per_t: float = 0.50
			if int(trig.get("autoDrawPerTokens", 0)) > 0:
				per_t = (float(trig.get("addSelfTokens", 1)) / float(maxi(1, int(trig["autoDrawPerTokens"])))) * s_draw * lam
			elif int(trig.get("drawCards", 0)) > 0:
				per_t = float(trig["drawCards"]) * s_draw * lam
			elif trig.has("reward") and typeof(trig["reward"]) == TYPE_DICTIONARY:
				var rw: Dictionary = trig["reward"]
				per_t = float(rw.get("stamina", 0)) * f_lam + float(rw.get("bond", 0)) * float(ctx["w_bond"]) + float(rw.get("sanity", 0)) * float(ctx["w_san"]) + float(rw.get("drawCards", 0)) * s_draw * lam
			elif int(trig.get("addSelfTokens", 0)) > 0:
				per_t = float(trig["addSelfTokens"]) * 0.45 * s_draw * lam
			elif int(trig.get("sanityGain", 0)) > 0:
				per_t = float(trig["sanityGain"]) * float(ctx["w_san"])
			elif int(trig.get("bondGain", 0)) > 0:
				per_t = float(trig["bondGain"]) * float(ctx["w_bond"])
			var hits_h: int = 0
			if include_hand:
				for hid4 in hand_ids:
					var ht4: Array = (engine._cards_by_id.get(String(hid4), {}) as Dictionary).get("tags", [])
					for tg_chk in t_tags:
						if ht4.has(tg_chk):
							hits_h += 1
							break
			var exp_trigs: float = float(hits_h) * 0.82 + n_rem * (1.05 if t_tags.size() >= 2 else 0.65)
			val += per_t * exp_trigs

	if pas.has("nightHighSanityBonus"):
		if int(player.get("sanity", 70)) >= 72:
			val += n_rem * (3.0 * f_lam + 5.0 * float(ctx["w_bond"]))
		else:
			val += 0.35

	return val


func _unit_resource_vp(engine: WhiteRoomEngine, player: Dictionary, rkey: String, ctx: Dictionary, is_gain: bool) -> float:
	var lam: float = float(ctx["lambda"])
	var n_rem: float = float(ctx["n_rem"])
	var p_res: Dictionary = player.get("resources", {})
	var tracks: Dictionary = engine.state.get("tracks", {})
	match rkey:
		"stamina":
			return lam
		"psy":
			var cur_p: int = int(p_res.get("psy", 0))
			var lock_p: int = int((ctx["reserved_fuel"] as Dictionary).get("psy", 0))
			if not is_gain and cur_p <= lock_p and lock_p > 0:
				return maxf(float(ctx["psy_rate"]) * lam + 0.52, 1.35 * float(ctx["s_draw"]) * lam)
			var w_p: float = 0.65 if (cur_p * int(ctx["psy_rate"]) > int(ctx["pure_psy_demand"]) + 4) else 0.84
			return float(ctx["psy_rate"]) * lam * (0.45 if n_rem <= 0.05 else w_p)
		"trust":
			var cur_t: int = int(p_res.get("trust", 0))
			var lock_t: int = int(ctx["reserve_trust_seat"])
			if not is_gain and lock_t > 0 and cur_t <= lock_t:
				return float(ctx["trust_rate"]) * lam * 0.98 + 0.25
			var w_t: float = 0.68 if (cur_t * int(ctx["trust_rate"]) > int(ctx["pure_trust_demand"]) + 5) else 0.86
			return float(ctx["trust_rate"]) * lam * (0.45 if n_rem <= 0.05 else w_t)
		"opp":
			var cur_san: int = int(player.get("sanity", 70))
			var idle_v: float = float(mini(100 - cur_san, 3)) * float(ctx["w_san"])
			if n_rem <= 0.05:
				var rem_lim0: int = maxi(0, engine._get_player_autonomy_limit_dict(player) - int(player.get("autonomyUsedToday", 0)))
				return 0.72 if rem_lim0 > 0 else 0.05
			var rem_lim: int = maxi(0, engine._get_player_autonomy_limit_dict(player) - int(player.get("autonomyUsedToday", 0)))
			var lock_o: int = int((ctx["reserved_fuel"] as Dictionary).get("opp", 0))
			var cur_o: int = int(p_res.get("opp", 0))
			if not is_gain and cur_o <= lock_o and lock_o > 0:
				return maxf(1.25, float(ctx["s_draw"]) * lam * 0.92)
			if cur_o >= rem_lim + lock_o + (1 if is_gain else 2):
				return maxf(idle_v, 0.22)
			return maxf(idle_v + 0.15, 1.18)
		"clue":
			var cur_c: int = int(p_res.get("clue", 0))
			var lock_c: int = int((ctx["reserved_fuel"] as Dictionary).get("clue", 0))
			if not is_gain and cur_c <= lock_c and lock_c > 0:
				return maxf(1.30, (3.0 + float(ctx["s_draw"])) * lam * 0.88)
			var r_open: bool = int(tracks.get("route", 0)) < int(engine._balance.get("routeMax", 12))
			if n_rem <= 0.05:
				if r_open and ((is_gain and (cur_c % 4) == 3) or (not is_gain and (cur_c % 4) == 0 and cur_c >= 4)):
					return 0.62
				return 0.04
			return 0.66 if r_open else 0.22
		"hazard":
			var cur_h: int = int(p_res.get("hazard", 0))
			var has_box: bool = (player.get("inPlayBlues", []) as Array).has("C23") and not (player.get("activatedBluesToday", []) as Array).has("C23")
			if has_box and cur_h <= 6:
				if (is_gain and cur_h == 3) or (not is_gain and cur_h == 4):
					return 3.0 * lam + float(ctx["s_draw"]) * lam * 0.72
				return 3.0 * lam * 0.88
			var c_open: bool = int(tracks.get("chaos", 0)) < int(engine._balance.get("chaosMax", 14))
			if n_rem <= 0.05:
				if c_open and ((is_gain and (cur_h % 4) == 3) or (not is_gain and (cur_h % 4) == 0 and cur_h >= 4)):
					return 0.52
				return 0.03
			return 0.56 if c_open else 0.14
	return 0.25


func _chaos_step_bonus_vp(engine: WhiteRoomEngine, step_num: int, ctx: Dictionary) -> float:
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var auth_open: bool = int((engine.state.get("tracks", {}) as Dictionary).get("authority", 0)) < int(engine._balance.get("authorityMax", 8))
	match step_num:
		3: return 5.0 * lam
		6: return 2.0 * 0.66
		10: return s_draw * lam
		13: return (1.0 + float(ctx["n_rem"]) * float(ctx["future_lambda"])) if auth_open else (6.0 * lam)
	return 0.5


func _compute_nightly_production_sta(engine: WhiteRoomEngine, p: Dictionary) -> float:
	var at: Dictionary = p.get("attributes", {})
	var prod: float = maxf(0.0, float(int(p.get("expValue", 20)) + int(at.get("physique", 0))))
	prod += maxf(0.0, float(at.get("compute", 0))) * float(engine._get_psy_conversion_rate(p)) * 0.80
	prod += maxf(0.0, float(at.get("charm", 0))) * float(engine._get_trust_conversion_rate(p)) * 0.82
	prod += maxf(0.0, float(at.get("freedom", 0))) * 3.4
	prod += maxf(0.0, float(at.get("perception", 0))) * 2.5
	prod += maxf(0.0, float(at.get("scheme", 0))) * 2.2
	for bid in p.get("inPlayBlues", []):
		var bdef: Dictionary = engine._cards_by_id.get(String(bid), {})
		if bdef.has("blueAction"):
			prod += 2.2
		if bdef.has("passive"):
			prod += 1.6
	prod += float(_count_own_total_seats(engine, String(p.get("id", "")))) * 1.7
	return prod


func _compute_single_track_pace_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary) -> float:
	if String(engine.state.get("mode", "solo")) == "solo" or opp_pub.is_empty():
		return 0.25
	var rem_t: int = int(ctx["rem_tracks"])
	if rem_t <= 0:
		return 0.0
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "pace:" + String(player.get("id", ""))
	if memo.has(mkey):
		return float(memo[mkey])
	var p_me: float = _compute_nightly_production_sta(engine, player)
	var p_opp: float = _compute_nightly_production_sta(engine, opp_pub)
	var delta_n: float = 1.0 / 5.8
	var prod_diff_term: float = -delta_n * float(ctx["future_lambda"]) * (p_me - p_opp)

	var my_sc: int = 0
	var opp_sc: int = 0
	for sc in engine.compute_all_scores():
		if String(sc.get("player_id", "")) == String(player.get("id", "")):
			my_sc = int(sc.get("total_vp", 0))
		else:
			opp_sc = maxi(opp_sc, int(sc.get("total_vp", 0)))
	var lead: int = my_sc - opp_sc
	var lead_term: float = 0.0
	if lead >= 4 and rem_t <= 12:
		lead_term = clampf(float(lead - 2) * 0.14, 0.0, 1.45)
	elif lead <= -3 and rem_t <= 10:
		lead_term = -clampf(float(-lead - 1) * (0.34 if rem_t <= 4 else 0.16), 0.0, 3.6)

	var pace_res: float = clampf(prod_diff_term + lead_term, -4.2, 2.2)
	memo[mkey] = pace_res
	return pace_res


# ==================== 整手牌跨牌混合支付规划 ====================

func _build_optimal_payment_plan(engine: WhiteRoomEngine, player: Dictionary, card_id: String, check_info: Dictionary, ctx: Dictionary) -> Dictionary:
	var pid: String = String(player.get("id", "p2"))
	var card: Dictionary = engine._cards_by_id.get(card_id, {})
	var max_plan: Dictionary = check_info.get("max_offset_plan", check_info.get("auto_plan", {}))
	if card.is_empty() or max_plan.is_empty():
		return max_plan

	var p_res: Dictionary = player.get("resources", {})
	var cur_sta: int = int(p_res.get("stamina", 0))
	var cur_psy: int = int(p_res.get("psy", 0))
	var cur_trust: int = int(p_res.get("trust", 0))
	var lock_psy: int = int((ctx["reserved_fuel"] as Dictionary).get("psy", 0))
	var lock_trust: int = int(ctx["reserve_trust_seat"])
	var psy_rate: int = int(ctx["psy_rate"])
	var trust_rate: int = int(ctx["trust_rate"])
	var eff_cost: int = int(check_info.get("effective_cost", engine._get_effective_card_cost(player, card)))
	var c_tags: Array = card.get("tags", [])

	var free_psy: int = maxi(0, cur_psy - lock_psy)
	var free_trust: int = maxi(0, cur_trust - lock_trust)

	var want_psy: int = mini(int(max_plan.get("psy", 0)), free_psy)
	var want_trust: int = mini(int(max_plan.get("trust", 0)), free_trust)

	if c_tags.has("psy") and c_tags.has("trust"):
		var sur_psy: int = free_psy * psy_rate - int(ctx["pure_psy_demand"])
		var sur_trust: int = free_trust * trust_rate - int(ctx["pure_trust_demand"])
		if sur_trust > sur_psy:
			var t_cap: int = mini(free_trust, int(eff_cost / maxi(1, trust_rate)))
			var rem_c: int = maxi(0, eff_cost - t_cap * trust_rate)
			var p_cap: int = mini(free_psy, int(rem_c / maxi(1, psy_rate)))
			var dual_try: Dictionary = engine.compute_payment_plan(pid, card_id, p_cap, t_cap, "trust")
			if bool(dual_try.get("ok", false)):
				return dual_try["plan"]

	if want_psy != int(max_plan.get("psy", 0)) or want_trust != int(max_plan.get("trust", 0)):
		var locked_try: Dictionary = engine.compute_payment_plan(pid, card_id, want_psy, want_trust)
		if bool(locked_try.get("ok", false)):
			var sta_after: int = cur_sta - int(locked_try.get("stamina", 999))
			if sta_after >= 2 or float(ctx["n_rem"]) <= 0.2:
				return locked_try["plan"]

	return max_plan


func _worst_hand_card_keep_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary) -> float:
	var hand_arr: Array = player.get("hand", [])
	var g_floor: float = float(maxi(1, engine._get_discard_card_stamina_gain(player))) * float(ctx["lambda"])
	if hand_arr.is_empty():
		return float(ctx["s_draw"]) * float(ctx["lambda"]) * 0.52
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "worst_hand:" + String(player.get("id", ""))
	if memo.has(mkey):
		return float(memo[mkey])
	if bool(ctx.get("_in_worst_hand", false)):
		return g_floor + 0.10
	ctx["_in_worst_hand"] = true
	var worst: float = 999.0
	for raw_cid in hand_arr:
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			ctx["_in_worst_hand"] = false
			memo[mkey] = g_floor
			return g_floor
		var v: float = maxf(g_floor, _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false))
		if v < worst:
			worst = v
	ctx["_in_worst_hand"] = false
	memo[mkey] = worst
	return worst


func _evaluate_card_net_surplus_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card_id: String, ctx: Dictionary, for_setup: bool = false) -> float:
	if not engine._cards_by_id.has(card_id):
		return -10.0
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "sur:%s:%s:%s" % [String(player.get("id", "")), card_id, "1" if for_setup else "0"]
	if memo.has(mkey):
		return float(memo[mkey])
	var re_key: String = "_eval_c:" + card_id
	if bool(ctx.get(re_key, false)):
		return 0.0
	ctx[re_key] = true
	var card: Dictionary = engine._cards_by_id[card_id]
	var n_rem: float = 5.9 if for_setup else float(ctx["n_rem"])
	var lam: float = 0.32 if for_setup else float(ctx["lambda"])
	var eff_cost: float = float(engine._get_effective_card_cost(player, card))
	var c_tags: Array = card.get("tags", [])
	var p_res: Dictionary = player.get("resources", {})

	var psy_avail: float = float(p_res.get("psy", 0)) * float(ctx["psy_rate"])
	var trust_avail: float = float(p_res.get("trust", 0)) * float(ctx["trust_rate"])
	if for_setup:
		var p_att: Dictionary = player.get("attributes", {})
		psy_avail += maxf(0.0, float(p_att.get("compute", 0))) * 3.0
		trust_avail += maxf(0.0, float(p_att.get("charm", 0))) * 3.5

	var rem_c: float = eff_cost
	var cost_vp: float = 0.0
	if c_tags.has("psy") and rem_c > 0.0:
		var use_p: float = minf(rem_c, psy_avail)
		cost_vp += use_p * lam * 0.68
		rem_c -= use_p
	if c_tags.has("trust") and rem_c > 0.0:
		var use_t: float = minf(rem_c, trust_avail)
		cost_vp += use_t * lam * 0.74
		rem_c -= use_t
	cost_vp += rem_c * lam

	var gain_vp: float = _estimate_card_intrinsic_vp_gain(engine, player, opp_pub, card, ctx)
	gain_vp += _score_on_play_triggers_vp(engine, player, opp_pub, card, ctx)

	var c_type: String = String(card.get("type", "green"))
	var tag_mv: Dictionary = ctx["tag_marginal_vp"]
	if c_type != "red":
		for tg in c_tags:
			gain_vp += float(tag_mv.get(String(tg), 0.0))
		if (engine.state.get("claimedMilestones", []) as Array).size() < 3 and not _is_milestone_claimed(engine, "ms_cards"):
			var ip_cnt: int = (player.get("inPlayGreens", []) as Array).size() + (player.get("inPlayBlues", []) as Array).size()
			if ip_cnt < 6:
				gain_vp += 0.24
	else:
		gain_vp += float(tag_mv.get("settled_event", 0.0))

	var req_pen_vp: float = _requirement_deficit_penalty_vp(engine, player, card, n_rem, for_setup)
	var action_slot_cost: float = 0.22 * lam
	var final_sur: float = gain_vp - cost_vp - req_pen_vp - action_slot_cost
	ctx.erase(re_key)
	memo[mkey] = final_sur
	return final_sur


func _requirement_deficit_penalty_vp(engine: WhiteRoomEngine, player: Dictionary, card: Dictionary, n_rem: float, for_setup: bool) -> float:
	var req: Dictionary = card.get("requirements", {}) if typeof(card.get("requirements")) == TYPE_DICTIONARY else {}
	if req.is_empty():
		return 0.0
	if not for_setup and bool(engine._check_card_requirements(engine.state, player, card).get("ok", false)):
		return 0.0

	var tracks: Dictionary = engine.state.get("tracks", {})
	if req.has("maxChaos") and int(tracks.get("chaos", 0)) > int(req["maxChaos"]):
		return 25.0
	if req.has("maxAuthority") and int(tracks.get("authority", 0)) > int(req["maxAuthority"]):
		return 25.0

	var tags: Dictionary = (player["tagCounts"] as Dictionary) if (not for_setup and player.has("tagCounts") and typeof(player["tagCounts"]) == TYPE_DICTIONARY) else engine._count_player_in_play_tags(player)
	var hand_pool: Array = (player.get("draftedCards", []) as Array) if for_setup else (player.get("hand", []) as Array)
	var pen: float = 0.0
	var time_mult: float = 1.0 if (for_setup or n_rem >= 3.0) else (1.75 if n_rem >= 1.2 else 4.2)

	if req.has("maxSanity"):
		var s_over: int = int(player.get("sanity", 70)) - int(req["maxSanity"])
		if s_over > 0:
			pen += (0.8 + float(s_over) * 0.09) * time_mult

	if req.has("minSanity"):
		var s_gap: int = int(req["minSanity"]) - int(player.get("sanity", 70))
		if s_gap > 0:
			pen += (0.55 + float(s_gap) * 0.085) * time_mult

	if req.has("minBond"):
		var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var is_sac: bool = int(imm.get("bondLose", 0)) > 0 or int(imm.get("bondSpend", 0)) > 0
		var b_gap: int = int(req["minBond"]) - int(player.get("bond", 25))
		if not is_sac and b_gap > 0:
			pen += (0.55 + float(b_gap) * 0.075) * time_mult

	if req.has("minTruth"):
		var tr_gap: int = int(req["minTruth"]) - int(tags.get("truth", 0))
		if tr_gap > 0:
			var h_tr: int = 0
			for hc_id in hand_pool:
				var hc: Dictionary = engine._cards_by_id.get(String(hc_id), {})
				if String(hc_id) != String(card.get("id", "")) and String(hc.get("type", "")) != "red" and (hc.get("tags", []) as Array).has("truth"):
					h_tr += 1
			var eff_g: float = maxf(0.30, float(tr_gap) - float(h_tr) * 0.75)
			pen += (0.45 + eff_g * 0.62) * time_mult

	if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
		var mt: Dictionary = req["minTag"]
		var tg_k: String = String(mt.get("tag", ""))
		var tg_gap: int = int(mt.get("count", 1)) - int(tags.get(tg_k, 0))
		if tg_gap > 0:
			var h_tg: int = 0
			for hc_id2 in hand_pool:
				var hc2: Dictionary = engine._cards_by_id.get(String(hc_id2), {})
				if String(hc_id2) != String(card.get("id", "")) and String(hc2.get("type", "")) != "red" and (hc2.get("tags", []) as Array).has(tg_k):
					h_tg += 1
			var eff_tg: float = maxf(0.30, float(tg_gap) - float(h_tg) * 0.75)
			pen += (0.42 + eff_tg * 0.60) * time_mult

	if req.has("minAuthority"):
		var a_gap: int = int(req["minAuthority"]) - int(tracks.get("authority", 0))
		if a_gap > 0:
			pen += (0.35 + float(a_gap) * 0.38) * time_mult

	if req.has("minChaos"):
		var c_gap: int = int(req["minChaos"]) - int(tracks.get("chaos", 0))
		if c_gap > 0:
			pen += (0.30 + float(c_gap) * 0.30) * time_mult

	if req.has("minRoute"):
		var r_gap: int = int(req["minRoute"]) - int(tracks.get("route", 0))
		if r_gap > 0:
			pen += (0.30 + float(r_gap) * 0.30) * time_mult

	if req.has("minPersonRelations"):
		var rel_gap: int = int(req["minPersonRelations"]) - _count_person_relations(engine, String(player.get("id", "p2")))
		if rel_gap > 0:
			pen += (0.65 + float(rel_gap) * 0.85) * time_mult

	if req.has("minResource") and typeof(req["minResource"]) == TYPE_DICTIONARY:
		var mr: Dictionary = req["minResource"]
		var rk_m: String = String(mr.get("resource", "hazard"))
		var rs_gap: int = int(mr.get("count", 1)) - int((player.get("resources", {}) as Dictionary).get(rk_m, 0))
		if rs_gap > 0:
			pen += (0.45 + float(rs_gap) * 0.45) * time_mult

	return pen


# ==================== 地图节点与免费常驻精确估值 ====================

func _score_map_node_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, node_id: String, auth_boost: int, ctx: Dictionary) -> float:
	if not engine._map_nodes_by_id.has(node_id):
		return -99.0
	var nd: Dictionary = engine._map_nodes_by_id[node_id]
	var ring: int = int(nd.get("ring", 1))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var r_max: int = int(engine._balance.get("routeMax", 12))
	var n_rem: float = float(ctx["n_rem"])
	var f_lam: float = float(ctx["future_lambda"])
	var lam: float = float(ctx["lambda"])

	var val: float = float(nd.get("vp", 0))
	if int(tracks.get("route", 0)) < r_max:
		val += 1.0 + n_rem * f_lam + _compute_single_track_pace_vp(engine, player, opp_pub, ctx)

	if nd.has("reward") and typeof(nd["reward"]) == TYPE_DICTIONARY:
		val += _score_effect_vp(engine, player, opp_pub, nd["reward"], ctx, "", false)

	for entry in engine._get_player_passive_entries(player):
		var pas: Dictionary = entry["passive"]
		if pas.has("onLightMapNode") and typeof(pas["onLightMapNode"]) == TYPE_DICTIONARY:
			var lm: Dictionary = pas["onLightMapNode"]
			val += float(lm.get("staminaGain", 0)) * lam
			if ring >= 2:
				val += float(lm.get("innerRingClueGain", 0)) * _unit_resource_vp(engine, player, "clue", ctx, true)

	if ring >= 2 and _is_award_funded(engine, "aw_inner") and not opp_pub.is_empty():
		var my_in: int = engine._get_milestone_metric_value(engine.state, player, "inner_lit_nodes")
		var op_in: int = engine._get_milestone_metric_value(engine.state, opp_pub, "inner_lit_nodes")
		val += _award_unit_marginal_vp(my_in - op_in, n_rem)

	var owners: Dictionary = engine.state.get("mapNodeOwners", {})
	for nb_id in nd.get("neighbors", []):
		var nbs: String = String(nb_id)
		if not owners.has(nbs) and engine._map_nodes_by_id.has(nbs):
			var nb_ring: int = int(engine._map_nodes_by_id[nbs].get("ring", 1))
			if nb_ring == 3 and ring == 2:
				val += 0.55
			elif nb_ring == 2 and ring == 1:
				val += 0.25

	var san_cost: int = engine._get_map_node_sanity_cost_for_state(engine.state, nd, auth_boost)
	if san_cost > 0:
		var cur_san: int = int(player.get("sanity", 70))
		var after_s: int = cur_san - san_cost
		var has_r03: bool = (player.get("roleIds", []) as Array).has("R03")
		if after_s <= 0:
			val -= 18.0
		elif after_s < 16:
			val -= float(san_cost) * maxf(0.24, float(ctx["w_san"]) * 1.9)
		else:
			val -= float(san_cost) * float(ctx["w_san"])
		if has_r03 and after_s > 0:
			val += 3.0 * lam

	return val


func _pick_best_map_node_hard(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, valid_ids: Array, auth_boost: int, ctx: Dictionary) -> String:
	if valid_ids.is_empty():
		return ""
	var best_id: String = String(valid_ids[0])
	var best_v: float = -999.0
	for nid in valid_ids:
		var ns: String = String(nid)
		var v: float = _score_map_node_vp(engine, player, opp_pub, ns, auth_boost, ctx)
		if v > best_v:
			best_v = v
			best_id = ns
	return best_id


func _best_map_node_net_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, outer_only: bool, auth_boost: int, ctx: Dictionary) -> float:
	var v_defs: Array = engine._get_valid_next_map_nodes(engine.state, player, 0, outer_only, auth_boost)
	if v_defs.is_empty():
		return 0.0
	var best_v: float = -99.0
	for nd in v_defs:
		var v: float = _score_map_node_vp(engine, player, opp_pub, String((nd as Dictionary)["id"]), auth_boost, ctx)
		if v > best_v:
			best_v = v
	return maxf(0.0, best_v)


func _score_panel_seat_gain_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, pan_id: String, ctx: Dictionary) -> float:
	if not engine._panels_by_id.has(pan_id):
		return 0.0
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "seat:%s:%s" % [String(player.get("id", "")), pan_id]
	if memo.has(mkey):
		return float(memo[mkey])
	if bool(ctx.get("_in_seat_eval", false)):
		return 1.8
	ctx["_in_seat_eval"] = true
	var pan_def: Dictionary = engine._panels_by_id[pan_id]
	var n_rem: float = float(ctx["n_rem"])
	var val: float = 0.0

	var rel_rew: Dictionary = pan_def.get("relationReward", {})
	if rel_rew.has("grantTag"):
		var gt: String = String(rel_rew["grantTag"])
		val += float((ctx["tag_marginal_vp"] as Dictionary).get(gt, 0.45)) + 0.35
	if rel_rew.has("effect") and typeof(rel_rew["effect"]) == TYPE_DICTIONARY:
		val += _score_effect_vp(engine, player, opp_pub, rel_rew["effect"], ctx, "", false)

	var res_bonus: Dictionary = pan_def.get("residentBonus", {})
	var per_vis_v: float = _score_effect_vp(engine, player, opp_pub, res_bonus, ctx, "", true)
	var exp_visits: float = 0.35 if n_rem <= 0.05 else (0.65 + n_rem * 0.72)
	val += per_vis_v * exp_visits

	if (pan_id == "teacher_ye" or pan_id == "wooden_cabin") and n_rem >= 3.4:
		var has_draw_role: bool = (player.get("roleIds", []) as Array).has("R04")
		if not has_draw_role:
			val += 0.85

	if _is_award_funded(engine, "aw_seats") and not opp_pub.is_empty():
		var my_s: int = _count_own_total_seats(engine, String(player["id"]))
		var op_s: int = _count_own_total_seats(engine, String(opp_pub["id"]))
		val += _award_unit_marginal_vp(my_s - op_s, n_rem)

	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_social"):
		var own_s2: int = _count_own_total_seats(engine, String(player["id"]))
		if own_s2 < 3:
			var k_s: int = 3 - own_s2
			val += (pow(0.75, float(k_s - 1)) / float(k_s)) * maxf(0.8, 4.0 - 8.0 * float(ctx["lambda"]))

	if String(pan_def.get("category", "")) == "person":
		var cur_rels: int = _count_person_relations(engine, String(player["id"]))
		var pan_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get(pan_id, {})
		var already_here: bool = engine._count_pid_in_seats(pan_st.get("seats", []), String(player["id"])) > 0
		if not already_here:
			for hid in player.get("hand", []):
				var hdef: Dictionary = engine._cards_by_id.get(String(hid), {})
				var req_h: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
				var min_pr: int = int(req_h.get("minPersonRelations", 0))
				if min_pr > cur_rels:
					var k_pr: int = min_pr - cur_rels
					val += (pow(0.75, float(k_pr - 1)) / float(k_pr)) * 2.4

	var pst2: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get(pan_id, {})
	var seats_now: int = (pst2.get("seats", []) as Array).size()
	if String(engine.state.get("mode", "solo")) != "solo" and engine._get_panel_max_seats(pan_def) - seats_now == 1:
		val += 0.55

	ctx["_in_seat_eval"] = false
	memo[mkey] = val
	return val


func _best_free_relation_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, rel_cat: String, ctx: Dictionary) -> float:
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "frel:%s:%s" % [String(player.get("id", "")), rel_cat]
	if memo.has(mkey):
		return float(memo[mkey])
	var pid: String = String(player.get("id", "p2"))
	var allow_dup: bool = (rel_cat == "any_allow_duplicate") or engine._player_allows_duplicate_autonomy_seat(player)
	var max_own: int = 2 if allow_dup else 1
	var best_v: float = 0.0
	for pd in engine._balance.get("autonomyPanels", []):
		var pan_id: String = String(pd["id"])
		var cat: String = String(pd.get("category", ""))
		if rel_cat == "person_except_ye" and (cat != "person" or pan_id == "teacher_ye"):
			continue
		elif rel_cat == "person" and cat != "person":
			continue
		elif rel_cat == "place" and cat != "place":
			continue
		var pst: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get(pan_id, {})
		var seats: Array = pst.get("seats", [])
		if engine._count_pid_in_seats(seats, pid) >= max_own or seats.size() >= engine._get_panel_max_seats(pd):
			continue
		var v: float = _score_panel_seat_gain_vp(engine, player, opp_pub, pan_id, ctx)
		if v > best_v:
			best_v = v
	memo[mkey] = best_v
	return best_v


# ==================== 双人全局盘面净胜分评估函数 E(s) ====================

func _evaluate_board_net_vp(sim_eng: WhiteRoomEngine, my_pid: String, public_discard_snap: Array, ref_lam: float = -1.0, ref_f_lam: float = -1.0) -> float:
	var me: Dictionary = sim_eng.get_player(my_pid)
	var opp_pub: Dictionary = _build_public_opponent_view(sim_eng, my_pid)
	if me.is_empty():
		return -9999.0

	var is_solo: bool = String(sim_eng.state.get("mode", "solo")) == "solo"
	var my_ctx: Dictionary = _build_eval_context(sim_eng, me, opp_pub, public_discard_snap)
	if ref_lam > 0.0:
		my_ctx["lambda"] = ref_lam
	if ref_f_lam > 0.0:
		my_ctx["future_lambda"] = ref_f_lam
	var v_me: float = _evaluate_single_side_vp(sim_eng, me, opp_pub, my_ctx, true)

	var v_opp: float = 0.0
	var opp_ctx: Dictionary = {}
	if not is_solo and not opp_pub.is_empty():
		opp_ctx = _build_eval_context(sim_eng, opp_pub, me, public_discard_snap, true)
		if ref_lam > 0.0:
			opp_ctx["lambda"] = ref_lam
		if ref_f_lam > 0.0:
			opp_ctx["future_lambda"] = ref_f_lam
		v_opp = _evaluate_single_side_vp(sim_eng, opp_pub, me, opp_ctx, false)

	var blind_ev_delta: float = 0.0
	for bev in sim_eng.sim_blind_events:
		var b_pid: String = String(bev.get("pid", ""))
		var b_kind: String = String(bev.get("kind", ""))
		var b_cnt: int = int(bev.get("count", 1))
		var side_ctx: Dictionary = my_ctx if (b_pid == my_pid or opp_ctx.is_empty()) else opp_ctx
		var b_lam: float = float(side_ctx["lambda"])
		var b_sdraw: float = float(side_ctx["s_draw"])
		var b_player: Dictionary = me if b_pid == my_pid else opp_pub
		var b_other: Dictionary = opp_pub if b_pid == my_pid else me
		var ev_vp: float = 0.0
		match b_kind:
			"draw":
				ev_vp = float(b_cnt) * b_sdraw * b_lam
			"look_top":
				var mult_l: float = 1.35 + 0.18 * float(maxi(0, b_cnt - 2)) if b_cnt >= 2 else 1.0
				ev_vp = mult_l * b_sdraw * b_lam
			"looting":
				var w_keep: float = _worst_hand_card_keep_vp(sim_eng, b_player, b_other, side_ctx) if b_pid == my_pid else (b_sdraw * b_lam * 0.45)
				ev_vp = float(b_cnt) * maxf(0.15 * b_sdraw * b_lam, 1.15 * b_sdraw * b_lam - w_keep)
			"peek_buy":
				var sta_now: int = int((b_player.get("resources", {}) as Dictionary).get("stamina", 0))
				if sta_now >= 3:
					ev_vp = float(b_cnt) * maxf(0.18, 0.56 * maxf(0.0, b_sdraw - 3.0) * b_lam + 0.16)
				else:
					ev_vp = 0.04
			"salvage":
				ev_vp = _compute_salvage_expected_vp(sim_eng, b_player, b_other, b_cnt, side_ctx, public_discard_snap)
		if b_pid == my_pid:
			blind_ev_delta += ev_vp
		elif not is_solo:
			blind_ev_delta -= ev_vp

	var snipe_risk: float = 0.0
	if not is_solo and not opp_pub.is_empty():
		snipe_risk = _compute_public_opponent_snipe_risk(sim_eng, me, opp_pub, my_ctx)

	var suicide_pen: float = 0.0
	if not is_solo and not opp_pub.is_empty() and int(my_ctx["rem_tracks"]) == 0:
		var scores_now: Array[Dictionary] = sim_eng.compute_all_scores()
		var win_now: String = String(scores_now[0].get("winner_id", "")) if not scores_now.is_empty() else ""
		var my_vp_end: int = 0
		var op_vp_end: int = 0
		for sc_e in scores_now:
			if String(sc_e.get("player_id", "")) == my_pid:
				my_vp_end = int(sc_e.get("total_vp", 0))
			else:
				op_vp_end = maxi(op_vp_end, int(sc_e.get("total_vp", 0)))
		if win_now != my_pid:
			var remaining_upside: int = _estimate_immediate_endgame_self_upside(sim_eng, me)
			if my_vp_end + remaining_upside < op_vp_end or (my_vp_end + remaining_upside == op_vp_end and win_now != my_pid and win_now != "tie"):
				suicide_pen = 115.0 - float(my_vp_end - op_vp_end) * 2.0

	return (v_me - v_opp) + blind_ev_delta - snipe_risk - suicide_pen


func _evaluate_single_side_vp(engine: WhiteRoomEngine, p: Dictionary, other_p: Dictionary, ctx: Dictionary, is_self: bool) -> float:
	var pid: String = String(p.get("id", ""))
	var n_rem: float = float(ctx["n_rem"])
	var lam: float = float(ctx["lambda"])
	var f_lam: float = float(ctx["future_lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var total: float = 0.0

	# 1. 已落袋实验价值与地图节点 VP
	total += float(p.get("expValue", 20))
	var owners: Dictionary = engine.state.get("mapNodeOwners", {})
	for nid in owners.keys():
		if String(owners[nid]) == pid and engine._map_nodes_by_id.has(String(nid)):
			var nd_o: Dictionary = engine._map_nodes_by_id[String(nid)]
			total += float(nd_o.get("vp", 0))
			if n_rem > 0.3:
				var ring_o: int = int(nd_o.get("ring", 1))
				for nb_k in nd_o.get("neighbors", []):
					var nbs_k: String = String(nb_k)
					if not owners.has(nbs_k) and engine._map_nodes_by_id.has(nbs_k):
						var nb_r: int = int(engine._map_nodes_by_id[nbs_k].get("ring", 1))
						if nb_r == 3 and ring_o == 2:
							total += 0.22
						elif nb_r == 2 and ring_o == 1:
							total += 0.09

	# 2. 已在场牌预期终局 VP（与手牌估值 1:1 连续对齐，快速跳过无 VP 与纯固定分卡）
	for pile_key in ["inPlayGreens", "inPlayBlues", "settledEvents"]:
		var pile_arr: Array = p.get(pile_key, [])
		for raw_cid in pile_arr:
			var cid: String = String(raw_cid)
			if not engine._cards_by_id.has(cid):
				continue
			var cdef: Dictionary = engine._cards_by_id[cid]
			total += 0.14
			if not cdef.has("vp") or typeof(cdef["vp"]) != TYPE_DICTIONARY:
				continue
			var vp_fast: Dictionary = cdef["vp"]
			if vp_fast.size() == 1 and vp_fast.has("fixed"):
				total += float(vp_fast["fixed"])
				continue
			if n_rem <= 0.05:
				total += float(engine._calculate_card_vp(p, cdef, engine.state))
			else:
				total += _estimate_endgame_card_vp(engine, p, cdef, ctx, true)

	# 3. 已宣告里程碑与已开启奖项平滑期望 VP
	for cm in engine.state.get("claimedMilestones", []):
		if String((cm as Dictionary).get("playerId", "")) == pid:
			var mid: String = String((cm as Dictionary).get("milestoneId", ""))
			total += float((engine._milestones_by_id.get(mid, {}) as Dictionary).get("vp", 4))

	var is_solo: bool = String(engine.state.get("mode", "solo")) == "solo"
	for fa in engine.state.get("fundedAwards", []):
		var aid: String = String((fa as Dictionary).get("awardId", ""))
		if not engine._awards_by_id.has(aid):
			continue
		var adef: Dictionary = engine._awards_by_id[aid]
		var metric: String = String(adef["metric"])
		var f_vp: float = float(adef.get("firstPlaceVp", 4))
		var my_v: int = engine._get_milestone_metric_value(engine.state, p, metric)
		if is_solo:
			var th: int = int(adef.get("soloThreshold", 1))
			if n_rem <= 0.05:
				total += f_vp if my_v >= th else 0.0
			else:
				total += f_vp * clampf(float(my_v) / maxf(1.0, float(th)), 0.0, 1.0)
		elif not other_p.is_empty():
			var op_v: int = engine._get_milestone_metric_value(engine.state, other_p, metric)
			var exact_aw: float = 0.0
			if my_v > 0 and my_v > op_v:
				exact_aw = f_vp
			elif my_v > 0 and my_v == op_v:
				exact_aw = floor(f_vp * 0.5)
			if n_rem <= 0.05:
				total += exact_aw
			else:
				var scale_m: float = (7.5 if (metric == "bond_value" or metric == "sanity_value") else 1.18) * sqrt(n_rem)
				var z: float = clampf(float(my_v - op_v) / maxf(0.55, scale_m), -8.0, 8.0)
				var sig: float = 1.0 / (1.0 + exp(-z))
				var blend_exact: float = clampf(1.0 - n_rem / 2.6, 0.15, 0.85)
				total += lerpf(f_vp * sig, exact_aw, blend_exact)

	# 4. 未来夜晚六维产能、在场蓝牌引擎与今日未发动主动技能期权、常驻席位未来分红
	var p_attrs: Dictionary = p.get("attributes", {})
	var p_res: Dictionary = p.get("resources", {})
	if n_rem > 0.05:
		var night_sta: float = maxf(0.0, float(int(p.get("expValue", 20)) + int(p_attrs.get("physique", 0))))
		total += night_sta * n_rem * f_lam
		total += maxf(0.0, float(p_attrs.get("compute", 0))) * n_rem * float(ctx["psy_rate"]) * f_lam * 0.76
		total += maxf(0.0, float(p_attrs.get("charm", 0))) * n_rem * float(ctx["trust_rate"]) * f_lam * 0.78
		total += maxf(0.0, float(p_attrs.get("freedom", 0))) * n_rem * 1.12
		var r_open_f: bool = int((engine.state.get("tracks", {}) as Dictionary).get("route", 0)) < int(engine._balance.get("routeMax", 12))
		var c_open_f: bool = int((engine.state.get("tracks", {}) as Dictionary).get("chaos", 0)) < int(engine._balance.get("chaosMax", 14))
		total += maxf(0.0, float(p_attrs.get("perception", 0))) * n_rem * (0.64 if r_open_f else 0.20)
		total += maxf(0.0, float(p_attrs.get("scheme", 0))) * n_rem * (0.56 if c_open_f else 0.16)

	for raw_bid in p.get("inPlayBlues", []):
		var bid: String = String(raw_bid)
		if not engine._cards_by_id.has(bid):
			continue
		var bdef: Dictionary = engine._cards_by_id[bid]
		if bdef.has("passive") and typeof(bdef["passive"]) == TYPE_DICTIONARY and n_rem > 0.05:
			total += _score_passive_vp(engine, p, bdef["passive"], ctx, is_self) * 1.02 + 0.32
		if bdef.has("blueAction") and typeof(bdef["blueAction"]) == TYPE_DICTIONARY:
			var ba_v: float = maxf(0.0, _score_effect_vp(engine, p, other_p, bdef["blueAction"], ctx, bid, true) - 0.16)
			if n_rem > 0.05:
				total += ba_v * n_rem * 0.78
			if not bool(p.get("passedToday", false)) and not (p.get("activatedBluesToday", []) as Array).has(bid):
				if bool(engine._check_blue_card_usable(engine.state, p, bid).get("ok", false)):
					total += ba_v * 0.90

	for r_obj in engine._get_player_roles(p):
		var rid_chk: String = String(r_obj["id"])
		var r_act: Dictionary = r_obj.get("activeAction", r_obj.get("roleAction", {}))
		if not r_act.is_empty() and not bool(p.get("passedToday", false)) and not (p.get("activatedRolesToday", []) as Array).has(rid_chk):
			if bool(engine._check_role_action_usable(engine.state, p, rid_chk).get("ok", false)):
				var ra_v: float = maxf(0.0, _score_effect_vp(engine, p, other_p, r_act, ctx, "", false) - 0.14)
				total += ra_v * 0.88

	var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
	for pan_def in engine._balance.get("autonomyPanels", []):
		var pan_id: String = String(pan_def["id"])
		var own_cnt: int = engine._count_pid_in_seats((pans_st.get(pan_id, {}) as Dictionary).get("seats", []), pid)
		if own_cnt > 0 and n_rem > 0.05:
			var rb_v: float = _score_effect_vp(engine, p, other_p, pan_def.get("residentBonus", {}), ctx, "", true)
			total += float(own_cnt) * rb_v * (0.65 + n_rem * 0.72)

	# 5. 当前六维库存、理智分段积分、羁绊手牌潜力与物品标记价值
	var cur_sta: int = int(p_res.get("stamina", 0))
	total += float(cur_sta) * lam + float(cur_sta) * 0.0006

	var cur_psy: int = int(p_res.get("psy", 0))
	var psy_cap_useful: float = float(int(ctx["pure_psy_demand"]) + int(ctx["dual_offset_demand"]) + 6) if is_self else 12.0
	var psy_cov: float = float(cur_psy * int(ctx["psy_rate"]))
	var eff_psy_cov: float = minf(psy_cov, psy_cap_useful) * 0.84 + maxf(0.0, psy_cov - psy_cap_useful) * 0.48
	total += eff_psy_cov * lam * (0.42 if n_rem <= 0.05 else 1.0)

	var cur_trust: int = int(p_res.get("trust", 0))
	var trust_cap_useful: float = float(int(ctx["pure_trust_demand"]) + int(ctx["dual_offset_demand"]) + 9) if is_self else 12.0
	var trust_cov: float = float(cur_trust * int(ctx["trust_rate"]))
	var eff_trust_cov: float = minf(trust_cov, trust_cap_useful) * 0.86 + maxf(0.0, trust_cov - trust_cap_useful) * 0.50
	total += eff_trust_cov * lam * (0.42 if n_rem <= 0.05 else 1.0)

	var cur_san: int = int(p.get("sanity", 70))
	var cur_opp: int = int(p_res.get("opp", 0))
	var rem_auton: int = 0 if bool(p.get("passedToday", false)) else maxi(0, engine._get_player_autonomy_limit_dict(p) - int(p.get("autonomyUsedToday", 0)))
	var lock_opp: int = int((ctx["reserved_fuel"] as Dictionary).get("opp", 0))
	var active_opp_slots: int = mini(cur_opp, rem_auton + lock_opp)
	var idle_opp: int = maxi(0, cur_opp - active_opp_slots)
	total += float(active_opp_slots) * (0.45 if n_rem <= 0.05 else 0.96)
	var rec_san: int = mini(100 - cur_san, idle_opp * 3)
	total += float(rec_san) * float(ctx["w_san"])

	var tracks: Dictionary = engine.state.get("tracks", {})
	var cur_clue: int = int(p_res.get("clue", 0))
	var lock_clue: int = int((ctx["reserved_fuel"] as Dictionary).get("clue", 0))
	var used_for_skill_c: int = mini(cur_clue, lock_clue)
	var rem_clue: int = cur_clue - used_for_skill_c
	total += float(used_for_skill_c) * (0.35 if n_rem <= 0.05 else 1.05)
	var r_open: bool = int(tracks.get("route", 0)) < int(engine._balance.get("routeMax", 12))
	var route_push_v: float = 2.25 if r_open else 0.85
	var full_c4: int = int(rem_clue / 4)
	var mod_c4: int = rem_clue % 4
	total += float(full_c4) * route_push_v * 0.86
	if n_rem > 0.08:
		var c_carry_w: float = clampf(n_rem / 2.4, 0.18, 0.84)
		total += (float(mod_c4) / 4.0) * route_push_v * 0.82 * c_carry_w

	var cur_haz: int = int(p_res.get("hazard", 0))
	var has_box: bool = (p.get("inPlayBlues", []) as Array).has("C23") and not (p.get("activatedBluesToday", []) as Array).has("C23") and not bool(p.get("passedToday", false))
	if has_box and cur_haz >= 2:
		var box_u: int = mini(7, cur_haz)
		total += float(box_u) * 3.0 * lam * 0.86 + (s_draw * lam * 0.82 if box_u >= 4 else 0.0)
	else:
		var c_open: bool = int(tracks.get("chaos", 0)) < int(engine._balance.get("chaosMax", 14))
		var ch_push_v: float = 1.95 if c_open else 0.35
		var full_h4: int = int(cur_haz / 4)
		var mod_h4: int = cur_haz % 4
		total += float(full_h4) * ch_push_v * 0.85
		if n_rem > 0.08:
			var h_carry_w: float = clampf(n_rem / 2.4, 0.16, 0.82)
			total += (float(mod_h4) / 4.0) * ch_push_v * 0.80 * h_carry_w

	if cur_san <= 0:
		total -= 4.2
	elif cur_san < 18:
		total -= float(18 - cur_san) * 0.18
	elif cur_san < 36:
		total -= float(36 - cur_san) * 0.045
	total += float(mini(cur_san, 85)) * 0.022
	if (p.get("inPlayBlues", []) as Array).has("C30") and n_rem > 0.2 and (cur_san + rec_san) >= 80:
		total += 3.0 * f_lam + 5.0 * float(ctx["w_bond"])

	var cur_bond: int = int(p.get("bond", 25))
	var claimed_ms_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_ms_cnt < 3 and not _is_milestone_claimed(engine, "ms_bond"):
		total += clampf(float(cur_bond) / 55.0, 0.0, 1.0) * 1.15

	var c_toks: Dictionary = p.get("cardTokens", {})
	for raw_tb in p.get("inPlayBlues", []):
		var tb_id: String = String(raw_tb)
		var tk_n: int = int(c_toks.get(tb_id, 0))
		if tk_n <= 0:
			continue
		var tb_def: Dictionary = engine._cards_by_id.get(tb_id, {})
		if tb_def.has("vp") and typeof(tb_def["vp"]) == TYPE_DICTIONARY and int((tb_def["vp"] as Dictionary).get("perSelfToken", 0)) > 0:
			continue
		var auto_d: int = engine._get_card_auto_draw_per_tokens(tb_id)
		if auto_d > 0:
			total += float(tk_n % auto_d) * (0.48 * s_draw * lam)
		elif tb_id == "C36":
			total += float(mini(tk_n, 6)) * 0.36 * s_draw * lam
		elif tb_def.has("tokenRedeem"):
			var per_tok_sta: float = float((tb_def["tokenRedeem"] as Dictionary).get("staminaPerToken", 3))
			total += float(tk_n) * per_tok_sta * lam * 0.88

	# 6. 手牌保留期权价值（仅我方读真实手牌，未上桌手牌仅计保底加低期权系数，激励果断拍出正收益好牌）
	if is_self:
		var g_scrap: float = float(maxi(1, engine._get_discard_card_stamina_gain(p))) * lam
		for raw_hid in p.get("hand", []):
			var hid: String = String(raw_hid)
			if not engine._cards_by_id.has(hid):
				total += s_draw * lam
				continue
			var h_card: Dictionary = engine._cards_by_id[hid]
			var sur: float = _evaluate_card_net_surplus_vp(engine, p, other_p, hid, ctx, false)
			if n_rem <= 0.05:
				var can_now: bool = bool(engine.can_play_card(pid, hid).get("ok", false))
				total += g_scrap + (maxf(0.0, sur) * 0.16 if can_now else 0.0)
			else:
				var req_ok_h: bool = bool(engine._check_card_requirements(engine.state, p, h_card).get("ok", false))
				var opt_beta: float = 0.18 if req_ok_h else 0.14
				total += g_scrap + maxf(0.0, sur) * opt_beta
	else:
		var opp_h_cnt: int = int(p.get("publicHandCount", (p.get("hand", []) as Array).size()))
		total += float(opp_h_cnt) * (0.20 if n_rem <= 0.05 else 0.56)

	return total


func _compute_public_opponent_snipe_risk(sim_eng: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, ctx: Dictionary) -> float:
	if bool(opp_pub.get("passedToday", false)):
		return 0.0
	var my_pid: String = String(me["id"])
	if sim_eng.get_active_player_id() == my_pid:
		return 0.0

	var risk: float = 0.0
	var tracks: Dictionary = sim_eng.state.get("tracks", {})
	var next_ch: int = int(tracks.get("chaos", 0)) + 1
	var claimed_ch: Array = sim_eng.state.get("claimedChaosSteps", [])
	var opp_res: Dictionary = opp_pub.get("resources", {})
	if CHAOS_BONUS_STEPS.has(next_ch) and not claimed_ch.has(next_ch):
		if int(opp_res.get("hazard", 0)) >= 4 or int(opp_res.get("stamina", 0)) >= 18:
			risk += _chaos_step_bonus_vp(sim_eng, next_ch, ctx) * 1.55

	var claimed_ms: Array = sim_eng.state.get("claimedMilestones", [])
	if claimed_ms.size() == 2:
		var opp_can_ms: bool = false
		if int(opp_res.get("stamina", 0)) >= 8:
			for ms_def in sim_eng._balance.get("milestones", []):
				var mid: String = String(ms_def["id"])
				if not _is_milestone_claimed(sim_eng, mid):
					if sim_eng._get_milestone_metric_value(sim_eng.state, opp_pub, String(ms_def["metric"])) >= sim_eng._get_milestone_target(sim_eng.state, ms_def):
						opp_can_ms = true
						break
		if opp_can_ms:
			risk += 2.8

	var owners: Dictionary = sim_eng.state.get("mapNodeOwners", {})
	for core_id in ["c_n", "c_s"]:
		if not owners.has(core_id) and sim_eng._map_nodes_by_id.has(core_id):
			var c_nd: Dictionary = sim_eng._map_nodes_by_id[core_id]
			var opp_adj: bool = false
			for nb in c_nd.get("neighbors", []):
				if String(owners.get(String(nb), "")) == String(opp_pub["id"]):
					opp_adj = true
					break
			if opp_adj and (int(opp_res.get("clue", 0)) >= 4 or int(opp_res.get("stamina", 0)) >= 18):
				if int(tracks.get("authority", 0)) >= 6 or int(opp_pub.get("sanity", 70)) > 28:
					risk += 1.35

	return risk


func _estimate_immediate_endgame_self_upside(sim_eng: WhiteRoomEngine, me: Dictionary) -> int:
	var pid: String = String(me["id"])
	var upside: int = 0
	var sta: int = int((me.get("resources", {}) as Dictionary).get("stamina", 0))
	for tb_id in me.get("inPlayBlues", []):
		var cs: String = String(tb_id)
		var cdef: Dictionary = sim_eng._cards_by_id.get(cs, {})
		if cdef.has("tokenRedeem") and (not cdef.has("vp") or not (cdef["vp"] as Dictionary).has("perSelfToken")):
			var tks: int = int((me.get("cardTokens", {}) as Dictionary).get(cs, 0))
			if tks >= int((cdef["tokenRedeem"] as Dictionary).get("minTokens", 2)):
				sta += tks * int((cdef["tokenRedeem"] as Dictionary).get("staminaPerToken", 3))

	var g_disc: int = maxi(1, sim_eng._get_discard_card_stamina_gain(me))
	for hid in me.get("hand", []):
		var hs: String = String(hid)
		if bool(sim_eng.can_play_card(pid, hs).get("ok", false)):
			var hc: Dictionary = sim_eng._cards_by_id.get(hs, {})
			upside += sim_eng._calculate_card_vp(me, hc, sim_eng.state)
			var imm: Dictionary = hc.get("immediateEffect", {}) if typeof(hc.get("immediateEffect")) == TYPE_DICTIONARY else {}
			upside += int(imm.get("expValue", 0))
		else:
			sta += g_disc

	if (sim_eng.state.get("claimedMilestones", []) as Array).size() < 3 and sta >= 8:
		for ms in sim_eng.get_milestones_status(pid):
			if bool(ms.get("ok", false)):
				upside += 4
				sta -= 8
				break

	if (sim_eng.state.get("fundedAwards", []) as Array).size() < 3:
		var next_aw_c: int = sim_eng._get_next_award_fund_cost(sim_eng.state)
		if sta >= next_aw_c:
			for aw in sim_eng.get_awards_status(pid):
				if bool(aw.get("ok", false)):
					var pv: Dictionary = aw.get("player_values", {})
					var my_v: int = int(aw.get("current_value", 0))
					var op_v: int = 0
					for pk in pv.keys():
						if String(pk) != pid:
							op_v = maxi(op_v, int(pv[pk]))
					if my_v > op_v and my_v > 0:
						upside += 4
						sta -= next_aw_c
						break

	var cud_cost: int = sim_eng._get_standard_action_cost(me, "cuddle")
	if cud_cost > 0 and sta >= cud_cost and int(me.get("bond", 25)) < 100:
		var cud_steps: int = mini(3, int(sta / cud_cost))
		var b_after: int = mini(100, int(me.get("bond", 25)) + cud_steps * 15)
		var b_before: int = int(me.get("bond", 25))
		for pb_id in (me.get("inPlayGreens", []) as Array) + (me.get("inPlayBlues", []) as Array):
			var pb_vp: Dictionary = (sim_eng._cards_by_id.get(String(pb_id), {}) as Dictionary).get("vp", {})
			if typeof(pb_vp) == TYPE_DICTIONARY and int(pb_vp.get("perBond", 0)) > 0:
				var div_b: int = int(pb_vp["perBond"])
				upside += (int(b_after / div_b) - int(b_before / div_b)) * int(pb_vp.get("multiplier", 1))
	return upside


# ==================== 候选动作统一快筛与跳板动作生成 ====================

func _generate_ranked_day_candidates(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary, include_jumpers: bool) -> Dictionary:
	var pid: String = String(player["id"])
	var cur_san: int = int(player["sanity"])
	var p_res: Dictionary = player["resources"]
	var cur_sta: int = int(p_res["stamina"])
	var n_rem: float = float(ctx["n_rem"])
	var rem_tracks: int = int(ctx["rem_tracks"])
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var sta_per_disc: int = maxi(1, engine._get_discard_card_stamina_gain(player))
	var tracks: Dictionary = engine.state.get("tracks", {})

	var cands: Array[Dictionary] = []
	var jumpers: Array[Dictionary] = []

	# 0. 理智归零疯狂状态处理
	if cur_san <= 0:
		for st_a in engine.get_standard_actions_status(pid):
			if String(st_a["key"]) == "meditate" and bool(st_a["ok"]):
				cands.append({"kind": "standard_action", "id": "meditate", "fast_vp": 10.0})
				return {"candidates": cands, "jumpers": jumpers}
		var med_c: int = engine._get_standard_action_cost(player, "meditate")
		var hand_m: Array = player["hand"]
		if cur_sta + hand_m.size() * sta_per_disc >= med_c and not hand_m.is_empty():
			var need_m: int = ceili(float(med_c - cur_sta) / float(sta_per_disc))
			var low_m: Array[String] = _rank_disposable_hand_cards(engine, player, opp_pub, ctx, 99.0)
			var pick_m: Array = []
			for i in range(mini(need_m, low_m.size())):
				pick_m.append(low_m[i])
			if not pick_m.is_empty():
				cands.append({"kind": "batch_discard", "card_ids": pick_m, "fast_vp": 8.0})
				return {"candidates": cands, "jumpers": jumpers}
		return {"candidates": cands, "jumpers": jumpers}

	# 1. 宣告里程碑
	var claimed_ms: Array = engine.state.get("claimedMilestones", [])
	var opp_threat_ms: bool = false
	if not opp_pub.is_empty() and int((opp_pub.get("resources", {}) as Dictionary).get("stamina", 0)) >= 6:
		for ms_d in engine._balance.get("milestones", []):
			var m_id_o: String = String(ms_d["id"])
			if not _is_milestone_claimed(engine, m_id_o):
				if engine._get_milestone_metric_value(engine.state, opp_pub, String(ms_d["metric"])) >= engine._get_milestone_target(engine.state, ms_d):
					opp_threat_ms = true
					break

	for ms in engine.get_milestones_status(pid):
		var ms_cost: float = float(ms.get("stamina_cost", 8))
		if bool(ms["ok"]):
			var slot_bonus: float = 2.6 if (claimed_ms.size() == 2 or opp_threat_ms) else (0.95 if claimed_ms.size() == 1 else 0.35)
			if String(engine.state.get("mode", "solo")) == "solo":
				slot_bonus = 0.2 if rem_tracks == 0 else -0.8
			var ms_net: float = float(ms.get("vp", 4)) - ms_cost * lam + slot_bonus
			cands.append({"kind": "claim_milestone", "id": String(ms["id"]), "fast_vp": ms_net})
		elif include_jumpers and claimed_ms.size() < 3 and int(ms.get("current_value", 0)) >= int(ms.get("target_value", 99)) and cur_sta < int(ms_cost):
			var gap_ms: int = int(ms_cost) - cur_sta
			var need_dm: int = ceili(float(gap_ms) / float(sta_per_disc))
			var low_ms: Array[String] = _rank_disposable_hand_cards(engine, player, opp_pub, ctx, 1.4)
			if low_ms.size() >= need_dm and need_dm <= 4:
				jumpers.append({"kind": "batch_discard", "card_ids": low_ms.slice(0, need_dm), "fast_vp": 2.2})

	# 2. 主动技能与标记兑现
	for sk in engine.get_activatable_skills(pid):
		if not bool(sk["ok"]):
			continue
		var sk_kind: String = String(sk["kind"])
		var sk_id: String = String(sk["id"])
		if sk_kind == "token_redeem":
			var c_def_t: Dictionary = engine._cards_by_id.get(sk_id, {})
			var has_tok_vp: bool = c_def_t.has("vp") and typeof(c_def_t["vp"]) == TYPE_DICTIONARY and int((c_def_t["vp"] as Dictionary).get("perSelfToken", 0)) > 0
			var tok_cnt: int = int(sk.get("tokens", 0))
			var sta_gain_t: int = tok_cnt * int((c_def_t.get("tokenRedeem", {}) as Dictionary).get("staminaPerToken", 3))
			if not has_tok_vp:
				var unused_c87: bool = sk_id == "C87" and not (player.get("activatedBluesToday", []) as Array).has("C87")
				if (int(ctx["hand_sta_demand"]) > cur_sta or rem_tracks <= 3 or n_rem <= 0.8) and not unused_c87:
					cands.append({"kind": "redeem_tokens", "id": sk_id, "fast_vp": float(sta_gain_t) * lam * 0.25 + 0.35})
				elif include_jumpers:
					jumpers.append({"kind": "redeem_tokens", "id": sk_id, "fast_vp": 0.4})
			elif include_jumpers and n_rem >= 3.2 and int(ctx["hand_sta_demand"]) > cur_sta:
				jumpers.append({"kind": "redeem_tokens", "id": sk_id, "fast_vp": 0.1})
		elif sk_kind == "role_action":
			var r_eff: Dictionary = sk.get("effect", {})
			var r_vp: float = _score_effect_vp(engine, player, opp_pub, r_eff, ctx, "", false) - 0.16 * lam
			var r_draws: bool = int(r_eff.get("drawCards", 0)) > 0 or int(r_eff.get("lookTopPickOne", 0)) > 0
			if r_draws and _get_public_deck_available_count(engine) > 0:
				r_vp += 0.24
			if r_vp > -0.1:
				cands.append({"kind": "role_action", "id": sk_id, "fast_vp": r_vp, "is_draw_first": r_draws})
		elif sk_kind == "blue_action":
			var b_eff: Dictionary = sk.get("effect", {})
			var b_vp: float = _score_effect_vp(engine, player, opp_pub, b_eff, ctx, sk_id, false) - 0.16 * lam
			var rsp_b: Dictionary = b_eff.get("resourcesSpend", {}) if typeof(b_eff.get("resourcesSpend")) == TYPE_DICTIONARY else {}
			var b_draws: bool = int(b_eff.get("drawCards", 0)) > 0 or int(b_eff.get("lookTopPickOne", 0)) > 0 or int(b_eff.get("salvageFromDiscard", 0)) > 0
			if b_draws and int(rsp_b.get("stamina", 0)) == 0 and _get_public_deck_available_count(engine) > 0:
				b_vp += 0.24
			if b_vp > 0.05:
				cands.append({"kind": "blue_action", "id": sk_id, "fast_vp": b_vp, "is_draw_first": b_draws})

	var opp_ctx_cached: Dictionary = {}
	if not opp_pub.is_empty():
		if ctx.has("_opp_ctx"):
			opp_ctx_cached = ctx["_opp_ctx"]
		else:
			opp_ctx_cached = _build_eval_context(engine, opp_pub, player, ctx["public_discard"], true)
			ctx["_opp_ctx"] = opp_ctx_cached

	# 3. 外围自主面板建常驻与访问（精确扣除对手同面板常驻蹭车收益）
	for pan_def in engine._balance.get("autonomyPanels", []):
		var pan_id: String = String(pan_def["id"])
		var p_info: Dictionary = engine.get_panel_action_info(pid, pan_id)
		if not bool(p_info.get("ok", false)):
			continue

		if bool(p_info["can_build_seat"]):
			var seat_gain: float = _score_panel_seat_gain_vp(engine, player, opp_pub, pan_id, ctx)
			if bool(p_info.get("can_build_seat_primary", false)):
				var s_res: String = String(p_info["seat_cost_res"])
				var s_cost: float = float(p_info["seat_cost"])
				var cost_vp_p: float = s_cost * _unit_resource_vp(engine, player, s_res, ctx, false)
				var net_p: float = seat_gain - cost_vp_p - 0.18 * lam
				if net_p > 0.05:
					cands.append({"kind": "build_seat", "id": pan_id, "pay_mode": "primary", "fast_vp": net_p})
			elif bool(p_info.get("can_build_seat_stamina", false)):
				var sta_c: float = float(p_info["seat_stamina_cost"])
				var net_s: float = seat_gain - sta_c * lam - 0.18 * lam
				if net_s > 0.05:
					cands.append({"kind": "build_seat", "id": pan_id, "pay_mode": "stamina", "fast_vp": net_s})

		if bool(p_info["can_visit"]):
			var rew_val: int = int(p_info["current_reward_value"])
			var rew_type: String = String(p_info["track_reward_type"])
			var vis_gain: float = 0.0
			if rew_val > 0:
				if rew_type == "sanity":
					vis_gain += _score_effect_vp(engine, player, opp_pub, {"sanityGain": rew_val}, ctx, "", false)
				elif rew_type == "draw":
					vis_gain += _score_effect_vp(engine, player, opp_pub, {"drawCards": rew_val}, ctx, "", false)
				elif rew_type == "salvage":
					vis_gain += _score_effect_vp(engine, player, opp_pub, {"salvageFromDiscard": rew_val}, ctx, "", false)
				else:
					vis_gain += _score_effect_vp(engine, player, opp_pub, {"resourcesGain": {rew_type: rew_val}}, ctx, "", false)

			var seats_arr: Array = p_info.get("seats", [])
			var own_seats: int = engine._count_pid_in_seats(seats_arr, pid)
			var opp_seats: int = seats_arr.size() - own_seats
			if own_seats > 0:
				vis_gain += float(own_seats) * _score_effect_vp(engine, player, opp_pub, pan_def.get("residentBonus", {}), ctx, "", false)
			if opp_seats > 0 and not opp_pub.is_empty():
				vis_gain -= float(opp_seats) * _score_effect_vp(engine, opp_pub, player, pan_def.get("residentBonus", {}), opp_ctx_cached, "", false)

			for bid_v in player.get("inPlayBlues", []):
				var b_pas: Dictionary = (engine._cards_by_id.get(String(bid_v), {}) as Dictionary).get("passive", {})
				if typeof(b_pas) == TYPE_DICTIONARY and b_pas.has("addSelfTokenOnVisitPanels"):
					var vt_d: Dictionary = b_pas["addSelfTokenOnVisitPanels"]
					if (vt_d.get("panelIds", []) as Array).has(pan_id):
						vis_gain += float(vt_d.get("amount", 1)) * 3.0 * lam * 0.88

			var pay_mode_v: String = ""
			var visit_cost_vp: float = 99.0
			if bool(p_info["can_visit_opp"]):
				pay_mode_v = "opp"
				var idle_opp_v: float = float(mini(100 - cur_san, 3)) * float(ctx["w_san"])
				visit_cost_vp = maxf(idle_opp_v, 0.28)
			elif bool(p_info["can_visit_trust"]):
				pay_mode_v = "trust"
				var t_cost_v: float = float(p_info.get("visit_trust_cost", 3))
				visit_cost_vp = t_cost_v * _unit_resource_vp(engine, player, "trust", ctx, false)
				for entry_t in engine._get_player_passive_entries(player):
					var pas_t: Dictionary = entry_t["passive"]
					if pas_t.has("onTrustTalkReward"):
						vis_gain += float((pas_t["onTrustTalkReward"] as Dictionary).get("stamina", 0)) * lam
			elif bool(p_info.get("can_visit_stamina", false)):
				pay_mode_v = "stamina"
				visit_cost_vp = float(p_info.get("visit_stamina_cost", 8)) * lam

			if not pay_mode_v.is_empty():
				var is_draw_pan: bool = (rew_type == "draw" or rew_type == "salvage") or (pan_id == "wooden_cabin" and own_seats > 0 and cur_sta >= 11)
				var net_vis: float = vis_gain - visit_cost_vp - 0.16 * lam + (0.20 if is_draw_pan else 0.0)
				if net_vis > -0.05:
					cands.append({"kind": "visit_panel", "id": pan_id, "pay_mode": pay_mode_v, "fast_vp": net_vis, "is_draw_first": is_draw_pan})

	# 4. 手牌打出与欠费/差 1 步前置核心牌跳板检测
	var best_sta_locked_surplus: float = 0.0
	var best_sta_locked_gap: int = 999
	var best_sta_locked_id: String = ""
	var needed_one_step_tags: Dictionary = {}
	var needed_one_step_auth: bool = false
	var needed_one_step_chaos: bool = false

	for raw_cid in player["hand"]:
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			continue
		var card: Dictionary = engine._cards_by_id[cid]
		var chk: Dictionary = engine.can_play_card(pid, cid)
		if bool(chk["ok"]):
			var plan: Dictionary = _build_optimal_payment_plan(engine, player, cid, chk, ctx)
			var t_mode: String = String(chk.get("target_mode", "none"))
			if t_mode != "none":
				var outer_only: bool = (t_mode == "map_outer")
				var imm_m: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
				var v_nodes: Array = engine._get_valid_next_map_nodes(engine.state, player, int(imm_m.get("sanitySpend", 0)), outer_only, int(imm_m.get("advanceAuthority", 0)))
				var nids_m: Array = []
				for nd_m in v_nodes:
					nids_m.append(String((nd_m as Dictionary)["id"]))
				var best_t_node: String = _pick_best_map_node_hard(engine, player, opp_pub, nids_m, int(imm_m.get("advanceAuthority", 0)), ctx)
				if not best_t_node.is_empty():
					plan = plan.duplicate()
					plan["target_node_id"] = best_t_node

			var sur_vp: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
			var imm_c: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
			var pas_c: Dictionary = card.get("passive", {}) if typeof(card.get("passive")) == TYPE_DICTIONARY else {}
			var c_draws: bool = int(imm_c.get("drawCards", 0)) > 0 or int(imm_c.get("lookTopPickOne", 0)) > 0
			var c_is_engine: bool = pas_c.has("globalCardDiscount") or pas_c.has("tagDiscounts") or pas_c.has("anyTagDiscounts") or pas_c.has("onPlayTagTriggers") or pas_c.has("psyRateBonus") or pas_c.has("trustRateBonus") or pas_c.has("onPlayMinCostDraw")
			var order_bonus: float = (0.28 if c_is_engine else 0.0) + (0.20 if (c_draws and int(plan.get("stamina", 0)) <= 4) else 0.0)
			var imm_sta: float = float((imm_c.get("resourcesGain", {}) as Dictionary).get("stamina", 0)) if typeof(imm_c.get("resourcesGain")) == TYPE_DICTIONARY else 0.0
			if imm_sta > float(plan.get("stamina", 0)) + 1.0:
				order_bonus += 0.26
			cands.append({
				"kind": "play_card",
				"id": cid,
				"plan": plan,
				"fast_vp": sur_vp + order_bonus,
				"tags": card.get("tags", []),
				"card_type": String(card.get("type", "green")),
				"adv_auth": int(imm_c.get("advanceAuthority", 0)),
				"adv_chaos": int(imm_c.get("advanceChaos", 0)),
				"is_draw_first": c_draws
			})
		elif include_jumpers:
			var req_chk: Dictionary = engine._check_card_requirements(engine.state, player, card)
			var imm_u: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
			var san_ok: bool = cur_san > int(imm_u.get("sanitySpend", 0))
			if bool(req_chk.get("ok", false)) and san_ok:
				var eff_cu: int = engine._get_effective_card_cost(player, card)
				var u_tags: Array = card.get("tags", [])
				var max_off: int = (int(p_res["psy"]) * int(ctx["psy_rate"]) if u_tags.has("psy") else 0) + (int(p_res["trust"]) * int(ctx["trust_rate"]) if u_tags.has("trust") else 0)
				var gap_u: int = maxi(0, eff_cu - max_off) - cur_sta
				if gap_u >= 1 and gap_u <= 6 * sta_per_disc:
					var sur_u: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
					if sur_u > best_sta_locked_surplus:
						best_sta_locked_surplus = sur_u
						best_sta_locked_gap = gap_u
						best_sta_locked_id = cid
			else:
				var req_d: Dictionary = card.get("requirements", {}) if typeof(card.get("requirements")) == TYPE_DICTIONARY else {}
				var tags_now: Dictionary = ctx["tags"]
				if int(req_d.get("minTruth", 0)) == int(tags_now.get("truth", 0)) + 1:
					needed_one_step_tags["truth"] = true
				if req_d.has("minTag") and typeof(req_d["minTag"]) == TYPE_DICTIONARY:
					var mt_u: Dictionary = req_d["minTag"]
					var tg_u: String = String(mt_u.get("tag", ""))
					if int(mt_u.get("count", 99)) == int(tags_now.get(tg_u, 0)) + 1:
						needed_one_step_tags[tg_u] = true
				if int(req_d.get("minAuthority", 0)) == int(tracks.get("authority", 0)) + 1:
					needed_one_step_auth = true
				if int(req_d.get("minChaos", 0)) == int(tracks.get("chaos", 0)) + 1:
					needed_one_step_chaos = true

	# 5. 线索点图与隐患推乱
	var r_chk: Dictionary = engine.can_advance_route_with_clues(pid)
	if bool(r_chk["ok"]):
		var best_rn: String = _pick_best_map_node_hard(engine, player, opp_pub, r_chk["valid_node_ids"], 0, ctx)
		if not best_rn.is_empty():
			var n_vp: float = _score_map_node_vp(engine, player, opp_pub, best_rn, 0, ctx)
			var c_cost_vp: float = 4.0 * _unit_resource_vp(engine, player, "clue", ctx, false)
			var lock_c_pen: float = 1.15 if (int(p_res["clue"]) - 4 < int((ctx["reserved_fuel"] as Dictionary).get("clue", 0))) else 0.0
			cands.append({"kind": "clue_route", "node_id": best_rn, "fast_vp": n_vp - c_cost_vp - lock_c_pen - 0.16 * lam})

	var ch_chk: Dictionary = engine.can_advance_chaos_with_hazards(pid)
	if bool(ch_chk["ok"]):
		var next_ch: int = int(tracks["chaos"]) + 1
		var ch_gain: float = 1.0 + n_rem * float(ctx["future_lambda"]) + _compute_single_track_pace_vp(engine, player, opp_pub, ctx)
		var claimed_ch: Array = engine.state.get("claimedChaosSteps", [])
		if CHAOS_BONUS_STEPS.has(next_ch) and not claimed_ch.has(next_ch):
			ch_gain += _chaos_step_bonus_vp(engine, next_ch, ctx)
		for ent_h in engine._get_player_passive_entries(player):
			ch_gain += float((ent_h["passive"] as Dictionary).get("onSchemeOrAdvanceChaosGainHazard", 0)) * 0.56
		var h_cost_vp: float = 4.0 * _unit_resource_vp(engine, player, "hazard", ctx, false)
		cands.append({"kind": "hazard_chaos", "fast_vp": ch_gain - h_cost_vp - 0.16 * lam})
		if include_jumpers and (CHAOS_BONUS_STEPS.has(next_ch + 1) and not claimed_ch.has(next_ch + 1) and int(p_res["hazard"]) >= 8 or needed_one_step_chaos):
			jumpers.append({"kind": "hazard_chaos", "fast_vp": 1.2})

	# 6. 开启终局奖项
	var funded_cnt: int = (engine.state.get("fundedAwards", []) as Array).size()
	if funded_cnt < 3:
		for aw in engine.get_awards_status(pid):
			if not bool(aw["ok"]):
				continue
			var f_cost: float = float(aw["fund_cost"])
			var my_v: int = int(aw["current_value"])
			var is_solo: bool = String(engine.state.get("mode", "solo")) == "solo"
			if is_solo:
				if rem_tracks == 0 and my_v >= int(aw["solo_threshold"]):
					cands.append({"kind": "fund_award", "id": String(aw["id"]), "fast_vp": 4.0 - f_cost * lam})
			elif not opp_pub.is_empty():
				var op_v: int = int((aw.get("player_values", {}) as Dictionary).get(String(opp_pub["id"]), 0))
				var metric_a: String = String(aw["metric"])
				var req_lead: int = (18 if n_rem >= 2.2 else 8) if (metric_a == "bond_value" or metric_a == "sanity_value") else (3 if n_rem >= 3.0 else (2 if n_rem >= 1.2 else 1))
				if rem_tracks == 0 and bool(opp_pub.get("passedToday", false)):
					req_lead = 1
				if my_v >= op_v + req_lead and my_v > 0 and (n_rem <= 3.6 or f_cost <= 6.0):
					var p_win_est: float = clampf(0.72 + float(my_v - op_v) * (0.012 if metric_a == "bond_value" else 0.08) - n_rem * 0.04, 0.58, 0.99)
					if rem_tracks == 0 and bool(opp_pub.get("passedToday", false)):
						p_win_est = 1.0
					var net_diff_gain: float = 4.0 * (2.0 * p_win_est - 1.0) + (0.65 if funded_cnt == 2 else 0.30) - f_cost * lam
					if net_diff_gain > 0.35:
						cands.append({"kind": "fund_award", "id": String(aw["id"]), "fast_vp": net_diff_gain})

	# 7. 标准行动与批量舍弃跳板
	for st_item in engine.get_standard_actions_status(pid):
		if not bool(st_item["ok"]):
			continue
		var s_key: String = String(st_item["key"])
		var s_cost: float = float(st_item["cost"])
		if s_key == "cuddle":
			var b0: int = int(player["bond"])
			var b1: int = mini(100, b0 + 15)
			var cud_vp: float = 0.0
			for pb_id in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
				var pb_d: Dictionary = (engine._cards_by_id.get(String(pb_id), {}) as Dictionary).get("vp", {})
				if typeof(pb_d) == TYPE_DICTIONARY and int(pb_d.get("perBond", 0)) > 0:
					var div_c: int = int(pb_d["perBond"])
					cud_vp += float((int(b1 / div_c) - int(b0 / div_c)) * int(pb_d.get("multiplier", 1)))
			if _is_award_funded(engine, "aw_bond") and not opp_pub.is_empty():
				var op_b: int = int(opp_pub.get("bond", 0))
				if b0 < op_b and b1 > op_b:
					cud_vp += 8.0
				elif b0 < op_b and b1 == op_b or b0 == op_b and b1 > op_b:
					cud_vp += 4.0
			if cud_vp > s_cost * lam:
				cands.append({"kind": "standard_action", "id": "cuddle", "fast_vp": cud_vp - s_cost * lam})
		elif s_key == "meditate":
			var med_gain: float = float(mini(100 - cur_san, 15)) * float(ctx["w_san"])
			if cur_san < 16 or med_gain > s_cost * lam + 0.15:
				cands.append({"kind": "standard_action", "id": "meditate", "fast_vp": med_gain - s_cost * lam})
		elif s_key == "cooperate_exp":
			var cur_auth_s: int = int(tracks["authority"])
			var ring_unlock_b: float = 0.85 if ((cur_auth_s == 2 or cur_auth_s == 5) and int(tracks["route"]) < int(engine._balance.get("routeMax", 12))) else 0.0
			var coop_v: float = 1.0 + n_rem * float(ctx["future_lambda"]) + ring_unlock_b + _compute_single_track_pace_vp(engine, player, opp_pub, ctx) - s_cost * lam - 0.14 * lam
			if int(ctx["good_playable_cnt"]) == 0 or rem_tracks <= 4 or needed_one_step_auth or ring_unlock_b > 0.0:
				cands.append({"kind": "standard_action", "id": "cooperate_exp", "fast_vp": coop_v})
		elif s_key == "sabotage":
			var next_cs: int = int(tracks["chaos"]) + 1
			var sab_v: float = 1.0 + n_rem * float(ctx["future_lambda"]) + _compute_single_track_pace_vp(engine, player, opp_pub, ctx) - s_cost * lam - 0.14 * lam
			if CHAOS_BONUS_STEPS.has(next_cs) and not (engine.state.get("claimedChaosSteps", []) as Array).has(next_cs):
				sab_v += _chaos_step_bonus_vp(engine, next_cs, ctx)
			if int(ctx["good_playable_cnt"]) == 0 or rem_tracks <= 4 or CHAOS_BONUS_STEPS.has(next_cs):
				cands.append({"kind": "standard_action", "id": "sabotage", "fast_vp": sab_v})
		elif s_key == "scout_route":
			var v_sn: Array[String] = engine.get_legal_map_nodes(pid, false)
			var best_sn: String = _pick_best_map_node_hard(engine, player, opp_pub, v_sn, 0, ctx)
			if not best_sn.is_empty():
				var sn_v: float = _score_map_node_vp(engine, player, opp_pub, best_sn, 0, ctx) - s_cost * lam - 0.14 * lam
				if int(ctx["good_playable_cnt"]) == 0 or rem_tracks <= 4 or sn_v > 0.30:
					cands.append({"kind": "standard_action", "id": "scout_route", "node_id": best_sn, "fast_vp": sn_v})
		elif s_key == "act_cute":
			if n_rem >= 4.5 and int((player["attributes"] as Dictionary).get("freedom", 0)) == 0 and int(ctx["good_playable_cnt"]) == 0:
				var cute_v: float = n_rem * 1.12 - s_cost * lam - 0.18 * lam
				if cute_v > 0.0:
					cands.append({"kind": "standard_action", "id": "act_cute", "fast_vp": cute_v})

	# 批量卖废牌：解锁大核跳板或废纸篓高产变现
	var low_cards: Array[String] = _rank_disposable_hand_cards(engine, player, opp_pub, ctx, 0.55 if sta_per_disc == 1 else 1.25)
	if best_sta_locked_id != "" and low_cards.has(best_sta_locked_id):
		low_cards.erase(best_sta_locked_id)

	if include_jumpers and best_sta_locked_surplus > 0.65 and best_sta_locked_gap < 999:
		var need_sell: int = ceili(float(best_sta_locked_gap) / float(sta_per_disc))
		var wide_low: Array[String] = _rank_disposable_hand_cards(engine, player, opp_pub, ctx, best_sta_locked_surplus * 0.55 + 0.6)
		if wide_low.has(best_sta_locked_id):
			wide_low.erase(best_sta_locked_id)
		if wide_low.size() >= need_sell:
			var batch_j: Array = wide_low.slice(0, need_sell)
			jumpers.append({"kind": "batch_discard", "card_ids": batch_j, "fast_vp": best_sta_locked_surplus * 0.72})

	if sta_per_disc >= 2 and low_cards.size() >= 2 and cur_sta <= 18:
		cands.append({"kind": "batch_discard", "card_ids": low_cards.slice(0, mini(3, low_cards.size())), "fast_vp": 0.65})
	elif rem_tracks == 0 and not low_cards.is_empty():
		var unplayable_end: Array = []
		for hid_e in player["hand"]:
			var hs_e: String = String(hid_e)
			if not bool(engine.can_play_card(pid, hs_e).get("ok", false)):
				unplayable_end.append(hs_e)
		if not unplayable_end.is_empty() and (cur_sta < 10 and int(player["bond"]) < 100 or cur_sta + unplayable_end.size() * sta_per_disc >= 6):
			cands.append({"kind": "batch_discard", "card_ids": unplayable_end, "fast_vp": 0.35})

	if include_jumpers and (not needed_one_step_tags.is_empty() or needed_one_step_auth):
		for cd in cands:
			if String(cd.get("kind", "")) == "play_card":
				var matches_prereq: bool = false
				if String(cd.get("card_type", "")) != "red":
					for tg_p in cd.get("tags", []):
						if needed_one_step_tags.has(String(tg_p)):
							matches_prereq = true
							break
				if needed_one_step_auth and int(cd.get("adv_auth", 0)) > 0:
					matches_prereq = true
				if matches_prereq:
					jumpers.append(cd)
					break

	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["fast_vp"]) > float(b["fast_vp"])
	)
	return {"candidates": cands, "jumpers": jumpers}


func _rank_disposable_hand_cards(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary, max_surplus_vp: float) -> Array[String]:
	var pid: String = String(player["id"])
	var rem_t: int = int(ctx["rem_tracks"])
	var scored: Array[Dictionary] = []
	for raw_cid in player["hand"]:
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			continue
		if rem_t == 0 and bool(engine.can_play_card(pid, cid).get("ok", false)):
			var sur_e: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
			if sur_e > 0.1:
				continue
		var sur: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
		if sur <= max_surplus_vp:
			scored.append({"id": cid, "sur": sur})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sur"]) < float(b["sur"])
	)
	var out: Array[String] = []
	for it in scored:
		out.append(String(it["id"]))
	return out


# ==================== 虚拟棋盘单步推演与终局最后 4 格必胜求解 ====================

func _fork_from_blind_template(src_engine: WhiteRoomEngine, fair_template: Dictionary, deck_avail: int, disc_avail: int, viewer_pid: String) -> WhiteRoomEngine:
	var fair_copy: Dictionary = build_fair_virtual_state(fair_template, viewer_pid, true)
	return src_engine.fork_for_simulation(fair_copy, true, deck_avail, disc_avail)


func _fork_blind_virtual_engine(src_engine: WhiteRoomEngine, viewer_pid: String) -> WhiteRoomEngine:
	var deck_avail: int = _get_public_deck_available_count(src_engine)
	var disc_avail: int = src_engine.sim_blind_discard_avail if src_engine.sim_blind_mode else (src_engine.state.get("discardPile", []) as Array).size()
	var fair_s: Dictionary = build_fair_virtual_state(src_engine.state, viewer_pid, true)
	return src_engine.fork_for_simulation(fair_s, true, deck_avail, disc_avail)


func _simulate_action_and_resolve_prompts(sim_eng: WhiteRoomEngine, pid: String, act: Dictionary, public_discard_snap: Array) -> bool:
	var res: Dictionary = _execute_raw_action(sim_eng, pid, act)
	if not bool(res.get("ok", false)):
		return false
	var guard: int = 0
	while sim_eng.get_pending_prompt() != null and guard < 8:
		guard += 1
		var pr: Dictionary = sim_eng.get_pending_prompt()
		var pr_pid: String = String(pr.get("player_id", pr.get("playerId", "")))
		if pr_pid != pid:
			break
		var pr_dec: Dictionary = _decide_prompt(sim_eng, sim_eng.get_player(pid), pr, public_discard_snap)
		if not bool(pr_dec.get("valid", false)):
			break
		var r_pr: Dictionary = sim_eng.resolve_pending_prompt(pr_dec.get("payload", {}))
		if not bool(r_pr.get("ok", false)):
			break
	return true


func _action_signature(act: Dictionary) -> String:
	var k: String = String(act.get("kind", ""))
	if k == "batch_discard":
		return k + ":" + ",".join(PackedStringArray(act.get("card_ids", [])))
	return k + ":" + String(act.get("id", act.get("node_id", ""))) + ":" + String(act.get("pay_mode", ""))


func _solve_endgame_lethal_if_available(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, public_discard_snap: Array) -> Dictionary:
	var pid: String = String(player["id"])
	var rem_tracks: int = _remaining_track_steps(engine)
	if rem_tracks > 4 or String(engine.state.get("mode", "solo")) == "solo" or opp_pub.is_empty():
		return {}

	var opp_passed: bool = bool(opp_pub.get("passedToday", false))
	var sim: WhiteRoomEngine = _fork_blind_virtual_engine(engine, pid)
	var first_action: Dictionary = {}
	var step_guard: int = 0
	var max_steps: int = 10 if opp_passed else (2 - int(player.get("actionsTakenThisTurn", 0)) + 1)

	while step_guard < max_steps and sim.get_phase() == "day_action" and sim.get_active_player_id() == pid:
		step_guard += 1
		var me_sim: Dictionary = sim.get_player(pid)
		var opp_sim: Dictionary = _build_public_opponent_view(sim, pid)
		var rem_now: int = _remaining_track_steps(sim)
		var chosen_step: Dictionary = {}

		# 先免费兑现纯电池标记扩充决胜体力
		for sk_t in sim.get_activatable_skills(pid):
			if bool(sk_t["ok"]) and String(sk_t["kind"]) == "token_redeem":
				var tc_def: Dictionary = sim._cards_by_id.get(String(sk_t["id"]), {})
				if not tc_def.has("vp") or not (tc_def["vp"] as Dictionary).has("perSelfToken"):
					chosen_step = {"kind": "redeem_tokens", "id": String(sk_t["id"])}
					break

		if chosen_step.is_empty() and rem_now > 0:
			chosen_step = _pick_cheapest_track_push_step(sim, me_sim, opp_sim, public_discard_snap)
		elif chosen_step.is_empty() and rem_now == 0:
			chosen_step = _pick_best_post_escape_vp_step(sim, me_sim, opp_sim, public_discard_snap)

		if chosen_step.is_empty():
			break
		if not _simulate_action_and_resolve_prompts(sim, pid, chosen_step, public_discard_snap):
			break
		if first_action.is_empty():
			first_action = chosen_step

	if first_action.is_empty() or _remaining_track_steps(sim) > 0:
		return {}

	var scores: Array[Dictionary] = sim.compute_all_scores()
	if scores.is_empty() or String(scores[0].get("winner_id", "")) != pid:
		return {}

	if opp_passed:
		first_action["valid"] = true
		return first_action

	var my_vp: int = 0
	var op_vp: int = 0
	for sc in scores:
		if String(sc["player_id"]) == pid:
			my_vp = int(sc["total_vp"])
		else:
			op_vp = maxi(op_vp, int(sc["total_vp"]))

	var opp_res_e: Dictionary = opp_pub.get("resources", {})
	var opp_sta_e: int = int(opp_res_e.get("stamina", 0))
	var opp_burst: int = int(opp_sta_e / 8) * 3 + mini(3, int(opp_pub.get("publicHandCount", 0))) * 2
	if my_vp > op_vp + opp_burst:
		first_action["valid"] = true
		return first_action

	return {}


func _pick_cheapest_track_push_step(sim: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, public_discard_snap: Array) -> Dictionary:
	var pid: String = String(me["id"])
	var tracks: Dictionary = sim.state.get("tracks", {})
	var need_r: bool = int(tracks["route"]) < int(sim._balance.get("routeMax", 12))
	var need_a: bool = int(tracks["authority"]) < int(sim._balance.get("authorityMax", 8))
	var need_c: bool = int(tracks["chaos"]) < int(sim._balance.get("chaosMax", 14))
	var ctx: Dictionary = _build_eval_context(sim, me, opp_pub, public_discard_snap)

	if need_r:
		var rc: Dictionary = sim.can_advance_route_with_clues(pid)
		if bool(rc["ok"]):
			var bn: String = _pick_best_map_node_hard(sim, me, opp_pub, rc["valid_node_ids"], 0, ctx)
			if not bn.is_empty():
				return {"kind": "clue_route", "node_id": bn}
	if need_c and bool(sim.can_advance_chaos_with_hazards(pid).get("ok", false)):
		return {"kind": "hazard_chaos"}

	var best_card_step: Dictionary = {}
	var best_card_eff: float = -999.0
	for raw_cid in me["hand"]:
		var cid: String = String(raw_cid)
		var chk: Dictionary = sim.can_play_card(pid, cid)
		if not bool(chk["ok"]):
			continue
		var cdef: Dictionary = sim._cards_by_id.get(cid, {})
		var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var steps_pushed: int = 0
		if need_a and int(imm.get("advanceAuthority", 0)) > 0:
			steps_pushed += mini(int(imm["advanceAuthority"]), int(sim._balance.get("authorityMax", 8)) - int(tracks["authority"]))
		if need_c and int(imm.get("advanceChaos", 0)) > 0:
			steps_pushed += mini(int(imm["advanceChaos"]), int(sim._balance.get("chaosMax", 14)) - int(tracks["chaos"]))
		if need_r and (int(imm.get("lightMapNodes", 0)) > 0 or int(imm.get("lightOuterMapNodes", 0)) > 0):
			steps_pushed += 1
		if steps_pushed > 0:
			var plan: Dictionary = _build_optimal_payment_plan(sim, me, cid, chk, ctx)
			var eff_v: float = float(steps_pushed) * 4.0 + float(sim._calculate_card_vp(me, cdef, sim.state)) - float(plan.get("stamina", 0)) * 0.22
			if eff_v > best_card_eff:
				best_card_eff = eff_v
				best_card_step = {"kind": "play_card", "id": cid, "plan": plan}
	if not best_card_step.is_empty():
		return best_card_step

	if need_a:
		var p_ye: Dictionary = sim.get_panel_action_info(pid, "teacher_ye")
		if bool(p_ye.get("ok", false)) and bool(p_ye.get("can_build_seat_primary", false)):
			return {"kind": "build_seat", "id": "teacher_ye", "pay_mode": "primary"}

	for st in sim.get_standard_actions_status(pid):
		if not bool(st["ok"]):
			continue
		var sk: String = String(st["key"])
		if sk == "sabotage" and need_c:
			return {"kind": "standard_action", "id": "sabotage"}
		if sk == "cooperate_exp" and need_a:
			return {"kind": "standard_action", "id": "cooperate_exp"}
		if sk == "scout_route" and need_r:
			var vn: Array[String] = sim.get_legal_map_nodes(pid, false)
			var bsn: String = _pick_best_map_node_hard(sim, me, opp_pub, vn, 0, ctx)
			if not bsn.is_empty():
				return {"kind": "standard_action", "id": "scout_route", "node_id": bsn}

	var min_push_sta: int = 99
	if need_c:
		min_push_sta = mini(min_push_sta, sim._get_standard_action_cost(me, "sabotage"))
	if need_a:
		min_push_sta = mini(min_push_sta, sim._get_standard_action_cost(me, "cooperate_exp"))
	if need_r and not sim.get_legal_map_nodes(pid, false).is_empty():
		min_push_sta = mini(min_push_sta, sim._get_standard_action_cost(me, "scout_route"))

	var cur_sta: int = int((me["resources"] as Dictionary)["stamina"])
	var g_disc: int = maxi(1, sim._get_discard_card_stamina_gain(me))
	if min_push_sta < 99 and cur_sta < min_push_sta:
		var unp: Array = []
		for hid in me["hand"]:
			unp.append(String(hid))
		var need_d: int = ceili(float(min_push_sta - cur_sta) / float(g_disc))
		if unp.size() >= need_d and need_d >= 1:
			return {"kind": "batch_discard", "card_ids": unp.slice(0, need_d)}

	return {}


func _pick_best_post_escape_vp_step(sim: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, public_discard_snap: Array) -> Dictionary:
	var pid: String = String(me["id"])
	var ctx: Dictionary = _build_eval_context(sim, me, opp_pub, public_discard_snap)
	var gen: Dictionary = _generate_ranked_day_candidates(sim, me, opp_pub, ctx, false)
	var cands: Array = gen["candidates"]
	for cd in cands:
		if float(cd.get("fast_vp", -1.0)) > 0.15:
			return cd
	return {}


# ==================== 日间行动两步连招搜索主入口 ====================

func _decide_day_action(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	_active_root_pid = String(player["id"])
	_active_salvage_table = {}
	_active_root_discard = (engine.state.get("discardPile", []) as Array).duplicate()
	var out_dec: Dictionary = _decide_day_action_inner(engine, player)
	_active_root_pid = ""
	_active_salvage_table = {}
	_active_root_discard = []
	return out_dec


func _decide_day_action_inner(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var opp_pub: Dictionary = _build_public_opponent_view(engine, pid)
	var public_discard_snap: Array = _active_root_discard
	var ctx: Dictionary = _build_eval_context(engine, player, opp_pub, public_discard_snap)

	# 1. 最后 4 格终局精确必胜求解器
	if int(ctx["rem_tracks"]) <= 4:
		var lethal_step: Dictionary = _solve_endgame_lethal_if_available(engine, player, opp_pub, public_discard_snap)
		if not lethal_step.is_empty():
			return lethal_step

	# 2. 统一计价候选快筛 + 跳板动作生成
	var can_two_step: bool = (int(player.get("actionsTakenThisTurn", 0)) == 0) or opp_pub.is_empty() or bool(opp_pub.get("passedToday", false))
	var gen: Dictionary = _generate_ranked_day_candidates(engine, player, opp_pub, ctx, true)
	var cands: Array = gen["candidates"]
	var jumpers: Array = gen["jumpers"]

	if cands.is_empty() and jumpers.is_empty():
		return {"valid": true, "kind": "pass_turn"}

	if cands.size() == 1 and jumpers.is_empty() and float((cands[0] as Dictionary).get("fast_vp", -1.0)) >= 0.25 and int(ctx["rem_tracks"]) > 2:
		var solo_cand: Dictionary = (cands[0] as Dictionary).duplicate(true)
		solo_cand["valid"] = true
		solo_cand["fallbacks"] = []
		return solo_cand

	# 先手高净值免费/低费过牌直通：真实翻开新牌后再做两步精算连招，既提速又严格更优
	if not cands.is_empty() and jumpers.is_empty() and int(ctx["rem_tracks"]) > 3:
		var top0: Dictionary = cands[0]
		var top0_k: String = String(top0.get("kind", ""))
		if bool(top0.get("is_draw_first", false)) and (top0_k == "role_action" or top0_k == "blue_action") and float(top0.get("fast_vp", 0.0)) >= 0.85:
			var next_v: float = float((cands[1] as Dictionary).get("fast_vp", 0.0)) if cands.size() >= 2 else -1.0
			if float(top0.get("fast_vp", 0.0)) >= next_v - 0.15:
				var fast_draw: Dictionary = top0.duplicate(true)
				fast_draw["valid"] = true
				fast_draw["fallbacks"] = []
				return fast_draw

	var beam_cap: int = 3 if can_two_step else (4 if int(ctx["rem_tracks"]) <= 4 else 3)
	var beam: Array[Dictionary] = []
	var seen_sigs: Dictionary = {}
	for i in range(mini(beam_cap, cands.size())):
		var c_item: Dictionary = cands[i]
		var sig: String = _action_signature(c_item)
		if not seen_sigs.has(sig):
			seen_sigs[sig] = true
			beam.append(c_item)

	var added_jumpers: int = 0
	var jumper_sigs: Dictionary = {}
	if can_two_step:
		for j_item in jumpers:
			if added_jumpers >= 2 or beam.size() >= 5:
				break
			var jsig: String = _action_signature(j_item)
			if not seen_sigs.has(jsig):
				seen_sigs[jsig] = true
				jumper_sigs[jsig] = true
				beam.append(j_item)
				added_jumpers += 1

	var ref_lam: float = float(ctx["lambda"])
	var ref_f_lam: float = float(ctx["future_lambda"])
	var root_deck_av: int = _get_public_deck_available_count(engine)
	var root_disc_av: int = public_discard_snap.size()
	var fair_template: Dictionary = build_fair_virtual_state(engine.state, pid, true)

	# 构造不触发跨夜结算的纯净放弃今日状态基准（真实反映放弃今日剩余机会、技能与出牌的损失）
	var pass_sim: WhiteRoomEngine = _fork_from_blind_template(engine, fair_template, root_deck_av, root_disc_av, pid)
	var me_pass: Dictionary = pass_sim.get_player(pid)
	me_pass["passedToday"] = true
	if not opp_pub.is_empty() and not bool(opp_pub.get("passedToday", false)):
		var opp_idx: int = pass_sim._find_player_index(pass_sim.state, String(opp_pub["id"]))
		if opp_idx >= 0:
			pass_sim.state["activePlayerIndex"] = opp_idx
	var pass_eval: float = _evaluate_board_net_vp(pass_sim, pid, public_discard_snap, ref_lam, ref_f_lam)

	var nodes_used: int = 1
	var best_decision: Dictionary = {}
	var best_total_eval: float = -99999.0
	var fallback_list: Array[Dictionary] = []

	for step1 in beam:
		if nodes_used >= MAX_LOOKAHEAD_NODES:
			break
		var sim1: WhiteRoomEngine = _fork_from_blind_template(engine, fair_template, root_deck_av, root_disc_av, pid)
		nodes_used += 1
		if not _simulate_action_and_resolve_prompts(sim1, pid, step1, public_discard_snap):
			continue

		var eval1: float = _evaluate_board_net_vp(sim1, pid, public_discard_snap, ref_lam, ref_f_lam)
		if bool(step1.get("is_draw_first", false)):
			eval1 += 0.22
		var branch_best: float = eval1

		var is_free_redeem: bool = String(step1.get("kind", "")) == "redeem_tokens"
		var is_jumper_s1: bool = jumper_sigs.has(_action_signature(step1)) or is_free_redeem
		var still_my_turn: bool = sim1.get_phase() == "day_action" and sim1.get_active_player_id() == pid and not bool(sim1.get_player(pid).get("passedToday", false))
		if still_my_turn and (can_two_step or is_free_redeem) and nodes_used < MAX_LOOKAHEAD_NODES:
			var me2: Dictionary = sim1.get_player(pid)
			var opp2: Dictionary = _build_public_opponent_view(sim1, pid)
			var ctx2: Dictionary = _build_eval_context(sim1, me2, opp2, public_discard_snap)
			var gen2: Dictionary = _generate_ranked_day_candidates(sim1, me2, opp2, ctx2, false)
			var cands2: Array = gen2["candidates"]
			var want_k2: int = 2 if is_jumper_s1 else 1
			var max_k2: int = mini(want_k2, mini(cands2.size(), MAX_LOOKAHEAD_NODES - nodes_used))
			for k2 in range(max_k2):
				var step2: Dictionary = cands2[k2]
				if float(step2.get("fast_vp", -1.0)) < -0.10:
					break
				var sim2: WhiteRoomEngine = _fork_blind_virtual_engine(sim1, pid)
				sim2.sim_blind_events = sim1.sim_blind_events.duplicate(true)
				nodes_used += 1
				if not _simulate_action_and_resolve_prompts(sim2, pid, step2, public_discard_snap):
					continue
				var eval2: float = _evaluate_board_net_vp(sim2, pid, public_discard_snap, ref_lam, ref_f_lam)
				if bool(step1.get("is_draw_first", false)):
					eval2 += 0.22
				if eval2 > branch_best:
					branch_best = eval2

		var copy_act: Dictionary = step1.duplicate(true)
		copy_act["eval_vp"] = branch_best
		fallback_list.append(copy_act)
		if branch_best > best_total_eval:
			best_total_eval = branch_best
			best_decision = copy_act

	if best_decision.is_empty():
		return {"valid": true, "kind": "pass_turn"}

	var best_fast: float = float(best_decision.get("fast_vp", -1.0))
	if best_total_eval < pass_eval - 0.12 and best_fast < 0.08:
		return {"valid": true, "kind": "pass_turn"}
	if best_total_eval < pass_eval - 40.0:
		return {"valid": true, "kind": "pass_turn"}

	fallback_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("eval_vp", -999.0)) > float(b.get("eval_vp", -999.0))
	)
	var clean_fbs: Array = []
	for fb_it in fallback_list:
		if _action_signature(fb_it) != _action_signature(best_decision) and float(fb_it.get("eval_vp", -999.0)) > pass_eval - 2.0:
			var fb_clean: Dictionary = fb_it.duplicate(true)
			fb_clean.erase("fallbacks")
			clean_fbs.append(fb_clean)
			if clean_fbs.size() >= 2:
				break

	best_decision["valid"] = true
	best_decision["fallbacks"] = clean_fbs
	return best_decision


# ==================== 待决子步骤智能响应 ====================

func _decide_prompt(engine: WhiteRoomEngine, player: Dictionary, prompt: Dictionary, public_discard_override: Array = []) -> Dictionary:
	var pid: String = String(player["id"])
	var opp_pub: Dictionary = _build_public_opponent_view(engine, pid)
	var ctx: Dictionary = _build_eval_context(engine, player, opp_pub, public_discard_override)
	var p_kind: String = String(prompt.get("kind", ""))
	var payload: Dictionary = {}

	if p_kind == "discard_hand":
		var need_cnt: int = int(prompt.get("count", 1))
		var scored_h: Array[Dictionary] = []
		for raw_cid in player["hand"]:
			var cs: String = String(raw_cid)
			var sur: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cs, ctx, false)
			scored_h.append({"id": cs, "sur": sur})
		scored_h.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["sur"]) < float(b["sur"])
		)
		var disc_ids: Array = []
		for i in range(mini(need_cnt, scored_h.size())):
			disc_ids.append(String(scored_h[i]["id"]))
		payload = {"card_ids": disc_ids}

	elif p_kind == "salvage_discard" or p_kind == "peek_two_pick_one":
		var cands: Array = prompt.get("candidate_card_ids", prompt.get("card_ids", []))
		var best_cid: String = String(cands[0]) if not cands.is_empty() else ""
		var best_sc: float = -9999.0
		for raw_c in cands:
			var cs2: String = String(raw_c)
			var sc: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cs2, ctx, false)
			if sc > best_sc:
				best_sc = sc
				best_cid = cs2
		payload = {"card_id": best_cid}

	elif p_kind == "peek_buy_top":
		var cands_b: Array = prompt.get("card_ids", [])
		var b_cost: int = int(prompt.get("buy_cost", 3))
		var rem_sta: int = int((player["resources"] as Dictionary)["stamina"])
		var lam: float = float(ctx["lambda"])
		var scored_b: Array[Dictionary] = []
		for raw_cb in cands_b:
			var csb: String = String(raw_cb)
			scored_b.append({"id": csb, "sur": _evaluate_card_net_surplus_vp(engine, player, opp_pub, csb, ctx, false)})
		scored_b.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["sur"]) > float(b["sur"])
		)
		var buy_list: Array = []
		var reserve_s: int = mini(9, int(ctx["hand_sta_demand"]))
		for item in scored_b:
			var sur_b: float = float(item["sur"])
			var buy_thresh: float = float(b_cost) * lam * (0.45 if rem_sta - b_cost >= reserve_s else 0.95)
			if rem_sta >= b_cost and (sur_b > buy_thresh or sur_b >= 1.8):
				buy_list.append(String(item["id"]))
				rem_sta -= b_cost
		payload = {"buy_card_ids": buy_list}

	elif p_kind == "light_map_node":
		var v_nodes: Array = prompt.get("valid_node_ids", [])
		payload = {"node_id": _pick_best_map_node_hard(engine, player, opp_pub, v_nodes, 0, ctx)}

	elif p_kind == "place_item_token":
		var v_cards: Array = prompt.get("valid_card_ids", [])
		var add_n: int = int(prompt.get("tokens_to_add", 1))
		var best_tc: String = String(v_cards[0]) if not v_cards.is_empty() else ""
		var best_tv: float = -999.0
		var c_toks: Dictionary = player.get("cardTokens", {})
		for raw_vc in v_cards:
			var vcs: String = String(raw_vc)
			var cdef: Dictionary = engine._cards_by_id.get(vcs, {})
			var cur_t: int = int(c_toks.get(vcs, 0))
			var tv: float = 0.2
			var auto_n: int = engine._get_card_auto_draw_per_tokens(vcs)
			if auto_n > 0:
				tv = (1.15 if (cur_t + add_n >= auto_n) else 0.62) * float(ctx["s_draw"]) * float(ctx["lambda"])
			elif cdef.has("vp") and typeof(cdef["vp"]) == TYPE_DICTIONARY and int((cdef["vp"] as Dictionary).get("perSelfToken", 0)) > 0:
				var per_t: float = maxf(1.0, float((cdef["vp"] as Dictionary)["perSelfToken"]))
				tv = (float(add_n) / per_t) * float((cdef["vp"] as Dictionary).get("multiplier", 1)) + (0.18 if ((cur_t + add_n) % int(per_t) == 0) else 0.0)
			elif vcs == "C36":
				tv = float(add_n) * 0.48 * float(ctx["s_draw"]) * float(ctx["lambda"])
			else:
				tv = float(add_n) * 3.0 * float(ctx["lambda"]) * 0.88
			if tv > best_tv:
				best_tv = tv
				best_tc = vcs
		payload = {"card_id": best_tc}

	elif p_kind == "free_relation":
		var v_pans: Array = prompt.get("valid_panel_ids", [])
		var best_pan: String = String(v_pans[0]) if not v_pans.is_empty() else ""
		var best_pv: float = -999.0
		for raw_pan in v_pans:
			var ps: String = String(raw_pan)
			var pv: float = _score_panel_seat_gain_vp(engine, player, opp_pub, ps, ctx)
			if pv > best_pv:
				best_pv = pv
				best_pan = ps
		payload = {"panel_id": best_pan}

	elif p_kind == "choose_effect":
		var opts: Array = prompt.get("options", [])
		var best_oid: String = String((opts[0] as Dictionary)["id"]) if not opts.is_empty() else ""
		var best_ov: float = -999.0
		for o in opts:
			var od: Dictionary = o
			var ov: float = _score_effect_vp(engine, player, opp_pub, od.get("effect", {}), ctx, "", false)
			if ov > best_ov:
				best_ov = ov
				best_oid = String(od["id"])
		payload = {"option_id": best_oid}

	elif p_kind == "choose_burst_amount":
		var b_min: int = int(prompt.get("min", 2))
		var b_max: int = int(prompt.get("max", 4))
		payload = {"amount": maxi(b_min, b_max)}

	return {
		"valid": true,
		"kind": "resolve_prompt",
		"prompt_kind": p_kind,
		"payload": payload
	}


# ==================== 轮抽、开局联立选配与晨间买牌 ====================

func _decide_card_draft(engine: WhiteRoomEngine, player: Dictionary, phase: String) -> Dictionary:
	var pid: String = String(player["id"])
	var pack: Array = player["draftPack"]
	var is_setup: bool = phase != "morning_draft"
	var opp_pub: Dictionary = _build_public_opponent_view(engine, pid)
	var my_ctx: Dictionary = _build_eval_context(engine, player, opp_pub)
	var my_buy_floor: float = 3.0 * (0.31 if is_setup else float(my_ctx["lambda"]))

	var has_public_opp: bool = (not is_setup) and (not opp_pub.is_empty()) and pack.size() >= 2
	var opp_ctx: Dictionary = {}
	var opp_buy_floor: float = 0.72
	if has_public_opp:
		opp_ctx = _build_eval_context(engine, opp_pub, player)
		opp_buy_floor = 3.0 * float(opp_ctx["lambda"])

	var best_cid: String = String(pack[0])
	var best_sc: float = -9999.0

	for raw_cid in pack:
		var cid: String = String(raw_cid)
		var pi_me: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, my_ctx, is_setup)
		if is_setup:
			pi_me += _setup_draft_role_synergy_vp(engine, player, cid)
		var u_me: float = maxf(0.0, pi_me - my_buy_floor * 0.45)
		var total_sc: float = u_me + pi_me * 0.05

		if has_public_opp:
			var pi_opp: float = _evaluate_card_net_surplus_vp(engine, opp_pub, player, cid, opp_ctx, false)
			var u_opp: float = maxf(0.0, pi_opp - opp_buy_floor * 0.45)
			var alpha: float = 0.30 if pack.size() == 2 else 0.18
			if u_opp >= 4.2:
				alpha += 0.18
			total_sc = u_me * 1.12 + alpha * u_opp + pi_me * 0.04

		if total_sc > best_sc:
			best_sc = total_sc
			best_cid = cid

	return {
		"valid": true,
		"kind": "draft_pick",
		"phase": phase,
		"picked_id": best_cid
	}


func _setup_draft_role_synergy_vp(engine: WhiteRoomEngine, player: Dictionary, card_id: String) -> float:
	var card: Dictionary = engine._cards_by_id.get(card_id, {})
	if card.is_empty():
		return 0.0
	var c_tags: Array = card.get("tags", [])
	var r_pool: Array = player.get("draftedRoles", [])
	var w_r: float = 0.42
	if r_pool.is_empty():
		r_pool = player.get("initialDealtRoles", [])
		w_r = 0.24

	var best_r_syn: float = 0.0
	for raw_r in r_pool:
		var rid: String = String(raw_r)
		var syn: float = 0.0
		if rid == "R01" and c_tags.has("truth"):
			syn = 1.05
		elif rid == "R02" and (c_tags.has("psy") or c_tags.has("bond")):
			syn = 0.95
		elif rid == "R03":
			var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
			var ba: Dictionary = card.get("blueAction", {}) if typeof(card.get("blueAction")) == TYPE_DICTIONARY else {}
			if int(imm.get("sanitySpend", 0)) > 0 or int(ba.get("sanitySpend", 0)) > 0:
				syn = 1.15
		elif rid == "R04" and c_tags.has("psy"):
			syn = 0.85
		elif rid == "R05" and c_tags.has("trust"):
			syn = 0.95
		elif rid == "R06" and c_tags.has("scheme"):
			syn = 0.95
		elif rid == "R07" and c_tags.has("outside"):
			syn = 1.05
		elif rid == "R08" and (c_tags.has("item") or c_tags.has("place")):
			syn = 0.95
		best_r_syn = maxf(best_r_syn, syn * w_r)
	return best_r_syn


func _score_talent_vp(engine: WhiteRoomEngine, player: Dictionary, talent_id: String) -> float:
	if not engine._talents_by_id.has(talent_id):
		return 0.0
	var tal: Dictionary = engine._talents_by_id[talent_id]
	var eff: Dictionary = tal.get("effect", {})
	var ctx: Dictionary = _build_eval_context(engine, player, {})
	ctx["n_rem"] = 5.9
	ctx["lambda"] = 0.32
	ctx["future_lambda"] = _future_avg_lambda(5.9)
	var sc: float = _score_effect_vp(engine, player, {}, eff, ctx, "", true)
	var t_tags: Array = tal.get("tags", [])
	sc += float(t_tags.size()) * 0.48
	for raw_cid in player.get("draftedCards", []):
		var cdef: Dictionary = engine._cards_by_id.get(String(raw_cid), {})
		var req: Dictionary = cdef.get("requirements", {}) if typeof(cdef.get("requirements")) == TYPE_DICTIONARY else {}
		if int(req.get("minTruth", 0)) > 0 and t_tags.has("truth"):
			sc += 0.72
		if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
			if t_tags.has(String((req["minTag"] as Dictionary).get("tag", ""))):
				sc += 0.65
		var c_tgs: Array = cdef.get("tags", [])
		if c_tgs.has("psy") and (eff.has("resourcesGain") and int((eff["resourcesGain"] as Dictionary).get("psy", 0)) > 0):
			sc += 0.25
		if c_tgs.has("trust") and (eff.has("resourcesGain") and int((eff["resourcesGain"] as Dictionary).get("trust", 0)) > 0):
			sc += 0.25
	return sc


func _score_role_vp(engine: WhiteRoomEngine, player: Dictionary, role_id: String) -> float:
	if not engine._roles_by_id.has(role_id):
		return 0.0
	var r: Dictionary = engine._roles_by_id[role_id]
	var n_rem: float = 5.9
	var f_lam: float = _future_avg_lambda(n_rem)
	var sc: float = float(r.get("startingStamina", 40)) * 0.31 + float(r.get("startingSanity", 65)) * 0.045
	var s_attrs: Dictionary = r.get("startingAttributes", {})
	for ak in s_attrs.keys():
		var av: float = float(s_attrs[ak])
		match String(ak):
			"physique": sc += av * n_rem * f_lam
			"compute": sc += av * n_rem * 2.0 * f_lam * 0.80
			"charm": sc += av * n_rem * 3.0 * f_lam * 0.82
			"freedom": sc += av * n_rem * 1.15
			"perception": sc += av * n_rem * 0.68
			"scheme": sc += av * n_rem * 0.60
	var s_res: Dictionary = r.get("startingResources", {})
	for rk in s_res.keys():
		var rv: float = float(s_res[rk])
		match String(rk):
			"stamina": sc += rv * 0.31
			"psy": sc += rv * 0.55
			"trust": sc += rv * 0.82
			"clue": sc += rv * 0.68
			"hazard": sc += rv * 0.58
			"opp": sc += rv * 1.15
	match role_id:
		"R04": sc += 4.6
		"R02": sc += 4.1
		"R05": sc += 3.9
		"R01": sc += 3.8
		"R07": sc += 3.6
		"R08": sc += 3.5
		"R03": sc += 3.5
		"R06": sc += 3.4

	for raw_cid in player.get("draftedCards", []):
		var cdef: Dictionary = engine._cards_by_id.get(String(raw_cid), {})
		var c_tgs: Array = cdef.get("tags", [])
		if role_id == "R01" and c_tgs.has("truth"):
			sc += 0.55
		elif role_id == "R02" and (c_tgs.has("psy") or c_tgs.has("bond")):
			sc += 0.55
		elif role_id == "R03":
			var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect")) == TYPE_DICTIONARY else {}
			if int(imm.get("sanitySpend", 0)) > 0:
				sc += 0.65
		elif role_id == "R04" and c_tgs.has("psy"):
			sc += 0.42
		elif role_id == "R05" and c_tgs.has("trust"):
			sc += 0.55
		elif role_id == "R06" and c_tgs.has("scheme"):
			sc += 0.52
		elif role_id == "R07" and c_tgs.has("outside"):
			sc += 0.62
		elif role_id == "R08" and (c_tgs.has("item") or c_tgs.has("place")):
			sc += 0.55
	return sc


func _decide_talent_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pack: Array = player["draftPack"]
	var best_tid: String = String(pack[0])
	var best_sc: float = -9999.0
	for raw_t in pack:
		var ts: String = String(raw_t)
		var sc: float = _score_talent_vp(engine, player, ts)
		if sc > best_sc:
			best_sc = sc
			best_tid = ts
	return {"valid": true, "kind": "draft_talent", "picked_id": best_tid}


func _decide_role_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pack: Array = player["draftPack"]
	var best_rid: String = String(pack[0])
	var best_sc: float = -9999.0
	for raw_r in pack:
		var rs: String = String(raw_r)
		var sc: float = _score_role_vp(engine, player, rs)
		if sc > best_sc:
			best_sc = sc
			best_rid = rs
	return {"valid": true, "kind": "draft_role", "picked_id": best_rid}


func _decide_setup_loadout(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var dual_role: bool = bool(engine.state.get("dualRoleMode", false))
	var d_roles: Array = player["draftedRoles"]
	var d_tals: Array = player["draftedTalents"]
	var d_cards: Array = player["draftedCards"]
	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))

	var role_combos: Array = []
	if dual_role and d_roles.size() >= 2:
		for i in range(d_roles.size()):
			for j in range(i + 1, d_roles.size()):
				role_combos.append([String(d_roles[i]), String(d_roles[j])])
	else:
		for r in d_roles:
			role_combos.append([String(r)])
	if role_combos.is_empty():
		role_combos.append([])

	var tal_combos: Array = []
	var req_tals: int = mini(int(engine._balance.get("setupPickTalentsCount", 2)), d_tals.size())
	if req_tals >= 2:
		for i in range(d_tals.size()):
			for j in range(i + 1, d_tals.size()):
				tal_combos.append([String(d_tals[i]), String(d_tals[j])])
	elif req_tals == 1:
		for t in d_tals:
			tal_combos.append([String(t)])
	else:
		tal_combos.append([])

	role_combos.sort_custom(func(a: Array, b: Array) -> bool:
		var sa: float = 0.0
		var sb: float = 0.0
		for r1 in a:
			sa += _score_role_vp(engine, player, String(r1))
		for r2 in b:
			sb += _score_role_vp(engine, player, String(r2))
		return sa > sb
	)
	if role_combos.size() > 3:
		role_combos = role_combos.slice(0, 3)

	tal_combos.sort_custom(func(a: Array, b: Array) -> bool:
		var ta: float = 0.0
		var tb: float = 0.0
		for t1 in a:
			ta += _score_talent_vp(engine, player, String(t1))
		for t2 in b:
			tb += _score_talent_vp(engine, player, String(t2))
		return ta > tb
	)
	if tal_combos.size() > 4:
		tal_combos = tal_combos.slice(0, 4)

	var best_total_vp: float = -99999.0
	var best_roles: Array = role_combos[0]
	var best_tals: Array = tal_combos[0]
	var best_keeps: Array = []

	for rc in role_combos:
		var r_intrinsic: float = 0.0
		for rid_c in rc:
			r_intrinsic += _score_role_vp(engine, player, String(rid_c))
		for tc in tal_combos:
			var prev: Dictionary = engine.preview_setup_loadout(pid, rc, tc, [])
			if not bool(prev.get("ok", false)):
				continue
			var p_prev: Dictionary = prev["player"]
			var start_sta: int = int(prev.get("starting_stamina", 38))
			var ctx_p: Dictionary = _build_eval_context(engine, p_prev, {})
			ctx_p["n_rem"] = 5.9
			ctx_p["lambda"] = 0.32
			ctx_p["future_lambda"] = _future_avg_lambda(5.9)

			var base_v: float = r_intrinsic * 0.45 + _evaluate_single_side_vp(engine, p_prev, {}, ctx_p, false)
			if start_sta < 28:
				base_v -= float(28 - start_sta) * 0.35

			var scored_c: Array[Dictionary] = []
			var p_res_prev: Dictionary = p_prev.get("resources", {})
			var psy_off_av: int = int(p_res_prev.get("psy", 0)) * engine._get_psy_conversion_rate(p_prev)
			var tr_off_av: int = int(p_res_prev.get("trust", 0)) * engine._get_trust_conversion_rate(p_prev)

			for raw_cid in d_cards:
				var cs: String = String(raw_cid)
				var cdef: Dictionary = engine._cards_by_id.get(cs, {})
				var sur: float = _evaluate_card_net_surplus_vp(engine, p_prev, {}, cs, ctx_p, true)
				var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect")) == TYPE_DICTIONARY else {}
				if imm.has("attributes") or cdef.has("passive") or cdef.has("blueAction"):
					sur += 0.65
				var eff_c: int = engine._get_effective_card_cost(p_prev, cdef)
				var c_tgs: Array = cdef.get("tags", [])
				var cash_est: int = maxi(0, eff_c - (psy_off_av if c_tgs.has("psy") else 0) - (tr_off_av if c_tgs.has("trust") else 0))
				var d1_ready: bool = bool(engine._check_card_requirements(engine.state, p_prev, cdef).get("ok", false))
				scored_c.append({"id": cs, "sur": sur, "cash": cash_est, "d1_ready": d1_ready})

			scored_c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return float(a["sur"]) > float(b["sur"])
			)

			var keep_list: Array = []
			var rem_sta: int = start_sta
			var d1_cash_sum: int = 0
			var hand_gain_sum: float = 0.0

			for item in scored_c:
				if keep_list.size() >= 8 or rem_sta < buy_cost:
					break
				var sur_i: float = float(item["sur"])
				var buy_bar: float = float(buy_cost) * 0.18 + float(keep_list.size()) * 0.10
				if sur_i < buy_bar:
					break
				var after_s: int = rem_sta - buy_cost
				if after_s < 16 and keep_list.size() >= 5 and sur_i < 2.2:
					break
				if keep_list.size() >= 6 and sur_i < 1.8 and after_s < maxi(16, int(float(d1_cash_sum) * 0.36)):
					break
				keep_list.append(String(item["id"]))
				rem_sta -= buy_cost
				if bool(item["d1_ready"]) and keep_list.size() <= 3:
					d1_cash_sum += int(item["cash"])
				hand_gain_sum += (sur_i - float(buy_cost) * 0.24)

			var combo_total: float = base_v + hand_gain_sum
			if combo_total > best_total_vp:
				best_total_vp = combo_total
				best_roles = rc
				best_tals = tc
				best_keeps = keep_list

	return {
		"valid": true,
		"kind": "confirm_setup",
		"role_ids": best_roles,
		"talent_ids": best_tals,
		"keep_card_ids": best_keeps
	}


func _decide_morning_buy(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var cands: Array = player["morningCandidates"]
	var cur_sta: int = int((player["resources"] as Dictionary)["stamina"])
	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))
	var opp_pub: Dictionary = _build_public_opponent_view(engine, pid)
	var ctx: Dictionary = _build_eval_context(engine, player, opp_pub)
	var lam: float = float(ctx["lambda"])
	var n_rem: float = float(ctx["n_rem"])

	var p_res_m: Dictionary = player.get("resources", {})
	var psy_cap_m: int = int(p_res_m.get("psy", 0)) * int(ctx["psy_rate"])
	var tr_cap_m: int = int(p_res_m.get("trust", 0)) * int(ctx["trust_rate"])
	var cash_needs_m: Array[int] = []
	for hid_m in player.get("hand", []):
		var h_c: Dictionary = engine._cards_by_id.get(String(hid_m), {})
		if not h_c.is_empty() and bool(engine._check_card_requirements(engine.state, player, h_c).get("ok", false)):
			var eff_cm: int = engine._get_effective_card_cost(player, h_c)
			var h_tgs: Array = h_c.get("tags", [])
			var c_need: int = maxi(0, eff_cm - (psy_cap_m if h_tgs.has("psy") else 0) - (tr_cap_m if h_tgs.has("trust") else 0))
			cash_needs_m.append(c_need)
	cash_needs_m.sort()
	var top2_cash: int = 0
	for ci_m in range(mini(2, cash_needs_m.size())):
		top2_cash += cash_needs_m[ci_m]

	var hand_playable_cnt: int = cash_needs_m.size()
	var reserve_sta: int = clampi(maxi(8, top2_cash), 8, 17)
	if n_rem <= 0.6:
		reserve_sta = maxi(reserve_sta, 11)

	var scored: Array[Dictionary] = []
	for raw_cid in cands:
		var cs: String = String(raw_cid)
		var cdef_m: Dictionary = engine._cards_by_id.get(cs, {})
		var sur_m: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cs, ctx, false)
		var imm_m: Dictionary = cdef_m.get("immediateEffect", {}) if typeof(cdef_m.get("immediateEffect")) == TYPE_DICTIONARY else {}
		if n_rem >= 2.2 and (cdef_m.has("passive") or cdef_m.has("blueAction") or imm_m.has("attributes")):
			sur_m += 0.45
		scored.append({"id": cs, "sur": sur_m})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sur"]) > float(b["sur"])
	)

	var buy_ids: Array = []
	var rem_sta: int = cur_sta
	var hand_sz_now: int = (player.get("hand", []) as Array).size()
	for item in scored:
		if rem_sta < buy_cost:
			break
		var sur_v: float = float(item["sur"])
		var is_bomb: bool = sur_v >= 2.0
		var starving: bool = (hand_playable_cnt + buy_ids.size() <= 2) and rem_sta >= 15
		var wealth_disc: float = clampf(float(rem_sta - 24) * 0.025, 0.0, 0.45)
		var bloat_pen: float = float(maxi(0, hand_sz_now + buy_ids.size() - 8)) * 0.16
		var min_bar: float = maxf(0.08 if starving else 0.22, float(buy_cost) * lam * (0.35 if starving else 0.56) + float(buy_ids.size()) * 0.12 + bloat_pen - wealth_disc)
		if sur_v < min_bar:
			break
		var eff_res: int = maxi(4, reserve_sta - 6) if (is_bomb or rem_sta >= 30) else reserve_sta
		if rem_sta - buy_cost < eff_res and (not buy_ids.is_empty() or hand_playable_cnt >= 2):
			break
		buy_ids.append(String(item["id"]))
		rem_sta -= buy_cost

	return {
		"valid": true,
		"kind": "morning_buy",
		"buy_card_ids": buy_ids
	}
