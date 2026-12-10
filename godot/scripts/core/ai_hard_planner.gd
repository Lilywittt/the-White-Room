class_name WhiteRoomAiHardPlanner
extends RefCounted

## 《白屋 · 逃离圣心医院》高级双人对战统一精算与短距推演核心（v2.5 双策划会签版）
## 1. 统一体力折算尺度与终局净因果力当量计价（严格对齐 1 因果力 = 5.00 体力精算基准）
## 2. 同源六维属性跨夜分段边际与饱和折减积分（消除自由属性虚高，耦合抵扣倍率与转化出口）
## 3. 贝尔曼手牌期权不变量、无废纸篓禁裸烧红线、晨间买满防喂荒废木屋与外围核心席位反垄断
## 4. 严苛奖项开启时间窗、零作弊未停牌对手反超射程、满百羁绊封顶保护与满轨贴贴锁奖
## 5. 开局已知十卡条件期望选角选天赋、全组合延迟效果补全联立求解与全局真实终局潜力差控轨

const MAX_LOOKAHEAD_NODES: int = 32
const CHAOS_BONUS_STEPS: Array[int] = [3, 6, 10, 13]
const OPP_BLUE_CARD_IDS: Array[String] = [
	"C26", "C48", "C51", "C54", "C56", "C100", "C102", "C114",
	"C124", "C134", "C145", "C146", "C160", "C173", "C175"
]
const CLUE_CONV_BLUE_IDS: Array[String] = ["C20", "C116", "C172"]

var _active_root_pid: String = ""
var _active_salvage_table: Dictionary = {}
var _active_root_discard: Array = []
var _pool_stats_sig: String = ""
var _pool_stats_cache: Dictionary = {}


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
		"aiDifficulty": String(canon_state.get("aiDifficulty", "hard")),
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
	var eval_eng: WhiteRoomEngine = engine
	if not (engine.state.get("drawPile", []) as Array).is_empty():
		eval_eng = make_worker_redacted_engine(engine, ai_player_id)
	var decision: Dictionary = compute_decision(eval_eng, ai_player_id)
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


# ==================== 零作弊公开视图、静态牌盒密度与时间轴校准 ====================

func _get_enabled_pool_stats(engine: WhiteRoomEngine) -> Dictionary:
	var mem_ids: Array = engine.state.get("enabledMemoryIds", [])
	var sig: String = "%d:%s" % [mem_ids.size(), String(mem_ids[0]) if not mem_ids.is_empty() else "base"]
	if mem_ids.size() > 1:
		sig += ":" + String(mem_ids[mem_ids.size() - 1])
	if sig == _pool_stats_sig and not _pool_stats_cache.is_empty():
		return _pool_stats_cache

	var enabled_set: Dictionary = {}
	for mid in mem_ids:
		enabled_set[String(mid)] = true

	var total_cnt: int = 0
	var perm_cnt: int = 0
	var red_cnt: int = 0
	var perm_tag_cnt: Dictionary = {}
	var all_tag_cnt: Dictionary = {}
	var pool_cards: Array = []
	for tk in WhiteRoomEngine.ALL_TAG_KEYS:
		perm_tag_cnt[tk] = 0
		all_tag_cnt[tk] = 0

	for raw_c in engine._cards_list:
		var c: Dictionary = raw_c
		var cid: String = String(c.get("id", ""))
		if String(c.get("pack", "")) != "base" and not enabled_set.has(cid):
			continue
		pool_cards.append(c)
		total_cnt += 1
		var is_red: bool = String(c.get("type", "green")) == "red"
		if is_red:
			red_cnt += 1
		else:
			perm_cnt += 1
		for tg in c.get("tags", []):
			var ts: String = String(tg)
			all_tag_cnt[ts] = int(all_tag_cnt.get(ts, 0)) + 1
			if not is_red:
				perm_tag_cnt[ts] = int(perm_tag_cnt.get(ts, 0)) + 1

	var perm_ratios: Dictionary = {}
	var all_ratios: Dictionary = {}
	var safe_total: float = maxf(1.0, float(total_cnt))
	var safe_perm: float = maxf(1.0, float(perm_cnt))
	for tk2 in WhiteRoomEngine.ALL_TAG_KEYS:
		perm_ratios[tk2] = float(perm_tag_cnt[tk2]) / safe_perm
		all_ratios[tk2] = float(all_tag_cnt[tk2]) / safe_total

	_pool_stats_sig = sig
	_pool_stats_cache = {
		"total_cards": total_cnt,
		"perm_cards": perm_cnt,
		"red_ratio": float(red_cnt) / safe_total,
		"perm_tag_ratio": perm_ratios,
		"all_tag_ratio": all_ratios,
		"pool_cards": pool_cards,
		"union_cache": {}
	}
	return _pool_stats_cache


func _get_pool_tag_union_ratio(engine: WhiteRoomEngine, tag_list: Array) -> float:
	if tag_list.is_empty():
		return 0.0
	var stats: Dictionary = _get_enabled_pool_stats(engine)
	if tag_list.size() == 1:
		return float((stats["all_tag_ratio"] as Dictionary).get(String(tag_list[0]), 0.15))
	var u_cache: Dictionary = stats["union_cache"]
	var sorted_t: Array[String] = []
	for t in tag_list:
		sorted_t.append(String(t))
	sorted_t.sort()
	var u_key: String = ",".join(PackedStringArray(sorted_t))
	if u_cache.has(u_key):
		return float(u_cache[u_key])
	var hits: int = 0
	var pool_cards: Array = stats["pool_cards"]
	for raw_c in pool_cards:
		var c_tgs: Array = (raw_c as Dictionary).get("tags", [])
		for st in sorted_t:
			if c_tgs.has(st):
				hits += 1
				break
	var ratio: float = float(hits) / maxf(1.0, float(pool_cards.size()))
	u_cache[u_key] = ratio
	return ratio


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
	return {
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

	var pace_speed: float = 6.20 + 0.14 * float(maxi(0, cur_day - 1))
	var n_by_tracks: float = float(rem_steps) / pace_speed
	var n_by_day: float = maxf(0.26, 7.35 - float(cur_day) * 0.94)
	var n_rem: float = n_by_tracks * 0.84 + minf(n_by_tracks, n_by_day) * 0.16
	if rem_steps == 1:
		n_rem = minf(n_rem, 0.24)
	elif rem_steps == 2:
		n_rem = minf(n_rem, 0.48)
	return clampf(n_rem, 0.0, 5.6)


func _base_lambda_at_nights(n_rem: float) -> float:
	return 0.180 + 0.0235 * clampf(n_rem, 0.0, 6.0)


func _future_avg_lambda(n_rem: float) -> float:
	return 0.174 + 0.0128 * clampf(n_rem, 0.0, 6.0)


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
		var cud_c: int = engine._get_standard_action_cost(player, "cuddle")
		if cud_c > 0 and int(player.get("bond", 25)) < 100 and (_is_award_funded(engine, "aw_bond") or _player_has_inplay_per_bond_card(engine, player)):
			return 0.185
		return 0.025

	var base_lam: float = _base_lambda_at_nights(n_rem)
	var scarcity: float = 0.0
	if hand_sta_demand > cur_sta:
		scarcity = clampf(float(hand_sta_demand - cur_sta) * 0.0020, 0.0, 0.030)
	elif cur_sta > hand_sta_demand + 18:
		scarcity = -clampf(float(cur_sta - hand_sta_demand - 18) * 0.0013, 0.0, 0.025)

	var target_lam: float = clampf(base_lam + scarcity, 0.185, 0.342)
	if n_rem >= 1.3 or good_playable_cnt >= 2:
		return target_lam

	var demand_keep: float = clampf(float(hand_sta_demand) / maxf(8.0, float(maxi(8, cur_sta))), 0.0, 1.0)
	if good_playable_cnt >= 1:
		demand_keep = maxf(demand_keep, 0.78)
	var time_keep: float = clampf(n_rem / 1.3, 0.0, 1.0)
	var keep_w: float = maxf(demand_keep, time_keep)
	return lerpf(std_floor, target_lam, keep_w)


# ==================== 同源六维属性分段边际与资源影子价格 ====================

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


func _player_has_inplay_per_bond_card(engine: WhiteRoomEngine, p: Dictionary) -> bool:
	for cid in (p.get("inPlayGreens", []) as Array) + (p.get("inPlayBlues", []) as Array):
		var cdef: Dictionary = engine._cards_by_id.get(String(cid), {})
		if cdef.has("vp") and typeof(cdef["vp"]) == TYPE_DICTIONARY and int((cdef["vp"] as Dictionary).get("perBond", 0)) > 0:
			return true
	return false


func _psy_net_efficiency(psy_rate: int) -> float:
	if psy_rate <= 2:
		return 0.925
	elif psy_rate == 3:
		return 0.880
	return 0.820


func _trust_net_efficiency(trust_rate: int) -> float:
	if trust_rate <= 3:
		return 0.9167
	elif trust_rate == 4:
		return 0.8625
	return 0.8100


func _card_blue_spends_opp(cdef: Dictionary) -> bool:
	if not cdef.has("blueAction") or typeof(cdef["blueAction"]) != TYPE_DICTIONARY:
		return false
	var ba: Dictionary = cdef["blueAction"]
	if not ba.has("resourcesSpend") or typeof(ba["resourcesSpend"]) != TYPE_DICTIONARY:
		return false
	return int((ba["resourcesSpend"] as Dictionary).get("opp", 0)) > 0


func _count_unused_opp_blues_today(engine: WhiteRoomEngine, player: Dictionary) -> int:
	if bool(player.get("passedToday", false)) or int(player.get("sanity", 70)) <= 0:
		return 0
	var used_b: Array = player.get("activatedBluesToday", [])
	var cnt: int = 0
	for raw_bid in player.get("inPlayBlues", []):
		var bs: String = String(raw_bid)
		if used_b.has(bs):
			continue
		var bdef: Dictionary = engine._cards_by_id.get(bs, {})
		if _card_blue_spends_opp(bdef) or OPP_BLUE_CARD_IDS.has(bs):
			cnt += 1
	return cnt


func _get_clue_hazard_sinks_cached(engine: WhiteRoomEngine, player: Dictionary, ctx: Dictionary) -> Dictionary:
	var pid: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "ch_sinks:" + pid
	if pid != "" and memo.has(mkey):
		return memo[mkey]

	var n_rem: float = float(ctx.get("n_rem", 4.0))
	var lam: float = float(ctx.get("lambda", 0.22))
	var p_passed: bool = bool(player.get("passedToday", false))
	var is_solo: bool = String(engine.state.get("mode", "solo")) == "solo"
	var is_my_turn: bool = (engine.get_active_player_id() == pid) and not p_passed
	var tracks: Dictionary = engine.state.get("tracks", {})
	var p_res: Dictionary = player.get("resources", {})
	var used_blues: Array = player.get("activatedBluesToday", [])

	var r_max: int = int(engine._balance.get("routeMax", 12))
	var rem_route: int = maxi(0, r_max - int(tracks.get("route", 0)))
	var owners: Dictionary = engine.state.get("mapNodeOwners", {})
	var unlit_nodes: int = 0
	for nid in engine._map_nodes_by_id.keys():
		if not owners.has(String(nid)):
			unlit_nodes += 1
	var raw_r_steps: int = mini(rem_route, unlit_nodes)
	var eff_r_steps: float = 0.0
	if raw_r_steps > 0:
		eff_r_steps = float(raw_r_steps) if is_solo else maxf(1.0 if is_my_turn else 0.5, 0.65 * float(raw_r_steps))
	elif unlit_nodes > 0:
		var has_inner_post: bool = false
		if int(tracks.get("authority", 0)) >= 3 or int(player.get("sanity", 70)) >= 45:
			for v_nd in engine._get_valid_next_map_nodes(engine.state, player, 0, false, 0):
				if int((v_nd as Dictionary).get("ring", 1)) >= 2:
					has_inner_post = true
					break
		if has_inner_post:
			eff_r_steps = 1.0 if is_solo else 0.5

	var cab_seat_need: float = 0.0
	var cab_def: Dictionary = engine._panels_by_id.get("wooden_cabin", {})
	if not cab_def.is_empty():
		var cab_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("wooden_cabin", {})
		var cab_seats: Array = cab_st.get("seats", [])
		var max_own_cab: int = 2 if engine._player_allows_duplicate_autonomy_seat(player) else 1
		if cab_seats.size() < engine._get_panel_max_seats(cab_def) and engine._count_pid_in_seats(cab_seats, pid) < max_own_cab:
			cab_seat_need = 2.0

	var inplay_clue_blue_sink: float = 0.0
	var has_c23_in: bool = false
	for raw_bid in player.get("inPlayBlues", []):
		var bs: String = String(raw_bid)
		if CLUE_CONV_BLUE_IDS.has(bs):
			inplay_clue_blue_sink += (1.0 if (not p_passed and not used_blues.has(bs)) else 0.0) + 0.85 * n_rem
		if bs == "C23":
			has_c23_in = true

	var max_clue_sink: float = 4.0 * eff_r_steps + cab_seat_need + inplay_clue_blue_sink
	var cur_clue: int = int(p_res.get("clue", 0))
	var rem_clue_headroom: float = maxf(0.0, max_clue_sink - float(cur_clue))

	var c_max: int = int(engine._balance.get("chaosMax", 14))
	var rem_chaos: int = maxi(0, c_max - int(tracks.get("chaos", 0)))
	var eff_ch_steps: float = 0.0
	if rem_chaos > 0:
		eff_ch_steps = float(rem_chaos) if is_solo else maxf(1.0 if is_my_turn else 0.5, 0.65 * float(rem_chaos))
	var c23_sink: float = ((7.0 if (not p_passed and not used_blues.has("C23")) else 0.0) + 5.2 * n_rem) if has_c23_in else 0.0
	var hand_has_c75: bool = (player.get("hand", []) as Array).has("C75") or (player.get("draftedCards", []) as Array).has("C75")
	var max_hazard_sink: float = 4.0 * eff_ch_steps + c23_sink + (7.0 if hand_has_c75 else 0.0)
	var cur_haz: int = int(p_res.get("hazard", 0))
	var rem_hazard_headroom: float = maxf(0.0, max_hazard_sink - float(cur_haz))

	var ms_stock_open: bool = (
		(engine.state.get("claimedMilestones", []) as Array).size() < 3
		and not _is_milestone_claimed(engine, "ms_stock")
		and n_rem > 0.10
		and engine._get_milestone_metric_value(engine.state, player, "sub_resources_stock") < 8
	)
	var over_sta: float = 0.18 if ms_stock_open else 0.03

	var res_d: Dictionary = {
		"rem_route": rem_route,
		"eff_r_steps": eff_r_steps,
		"inplay_clue_blue_sink": inplay_clue_blue_sink,
		"max_clue_sink": max_clue_sink,
		"rem_clue_headroom": rem_clue_headroom,
		"rem_chaos": rem_chaos,
		"eff_ch_steps": eff_ch_steps,
		"has_c23_in": has_c23_in,
		"max_hazard_sink": max_hazard_sink,
		"rem_hazard_headroom": rem_hazard_headroom,
		"over_sta": over_sta,
		"v_over_res": over_sta * lam
	}
	if pid != "":
		memo[mkey] = res_d
	return res_d


func _get_attr_caps_cached(engine: WhiteRoomEngine, player: Dictionary, ctx: Dictionary) -> Dictionary:
	var pid: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "attr_caps:" + pid
	if pid != "" and memo.has(mkey):
		return memo[mkey]

	var n_rem: float = maxf(0.5, float(ctx.get("n_rem", 4.0)))
	var f_lam: float = maxf(0.18, float(ctx.get("future_lambda", 0.22)))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var inplay_blues: Array = player.get("inPlayBlues", [])
	var hand_pool: Array = (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array)

	var auton_lim: int = engine._get_player_autonomy_limit_dict(player)
	var inplay_opp_b: int = 0
	var skill_psy: float = 1.0 if (player.get("roleIds", []) as Array).has("R04") else 0.0
	var k_cb: float = 0.0
	var has_c23_in: bool = false
	for bid in inplay_blues:
		var bs: String = String(bid)
		var bdef_in: Dictionary = engine._cards_by_id.get(bs, {})
		if _card_blue_spends_opp(bdef_in) or OPP_BLUE_CARD_IDS.has(bs):
			inplay_opp_b += 1
		if bs == "C05":
			skill_psy += 2.0
		elif bs == "C115" or bs == "C125" or bs == "C144":
			skill_psy += 1.0
		if CLUE_CONV_BLUE_IDS.has(bs):
			k_cb += 1.0
		if bs == "C23":
			has_c23_in = true

	var reachable_hand_opp_b: int = 0
	var h_psy_cnt: float = 0.0
	var h_tr_cnt: float = 0.0
	var has_conv_h: bool = false
	var is_pre_role_cap: bool = (player.get("roleIds", []) as Array).is_empty()
	for hid in hand_pool:
		var hs: String = String(hid)
		var hc: Dictionary = engine._cards_by_id.get(hs, {})
		if _card_blue_spends_opp(hc) or OPP_BLUE_CARD_IDS.has(hs):
			var dt_opp_b: float = _estimate_card_unlock_wait_nights(engine, player, hc, n_rem, is_pre_role_cap)
			if dt_opp_b <= n_rem * 0.78 + 0.25:
				reachable_hand_opp_b += 1
		if CLUE_CONV_BLUE_IDS.has(hs):
			k_cb += 0.5
		if hs == "C23" or hs == "C75":
			has_conv_h = true
		var h_tgs: Array = hc.get("tags", [])
		if h_tgs.has("psy"):
			h_psy_cnt += 1.0
		if h_tgs.has("trust"):
			h_tr_cnt += 1.0

	var hard_opp_cap: int = auton_lim + inplay_opp_b
	var full_opp_demand: int = hard_opp_cap + reachable_hand_opp_b
	var cur_san: float = float(player.get("sanity", 65))
	var w_san_ratio: float = clampf(float(ctx.get("w_san", 0.12)) / f_lam, 0.18, 0.90)
	var san_headroom: float = clampf((100.0 - cur_san + 12.0) / 30.0, 0.16, 1.0)
	var idle_sta: float = 3.0 * w_san_ratio * san_headroom

	var p_rate: int = maxi(2, int(ctx.get("psy_rate", engine._get_psy_conversion_rate(player))))
	var y_comp: float = float(p_rate) * _psy_net_efficiency(p_rate)
	var cap_comp: float = skill_psy + (5.5 + (2.8 * h_psy_cnt) / maxf(1.5, n_rem)) / float(p_rate)

	var t_rate: int = maxi(3, int(ctx.get("trust_rate", engine._get_trust_conversion_rate(player))))
	var y_chm: float = float(t_rate) * _trust_net_efficiency(t_rate)
	var p_rels: int = _count_person_relations(engine, pid)
	var cap_chm: float = 1.35 + 0.70 * float(mini(2, p_rels)) + (5.4 + (2.8 * h_tr_cnt) / maxf(1.5, n_rem)) / float(t_rate)

	var ch_sinks: Dictionary = _get_clue_hazard_sinks_cached(engine, player, ctx)
	var eff_horizon: float = maxf(0.80, float(ctx.get("n_rem", 4.0)))
	var cap_perc: float = float(ch_sinks["rem_clue_headroom"]) / eff_horizon
	var cap_sch: float = float(ch_sinks["rem_hazard_headroom"]) / eff_horizon
	var r_max: int = int(engine._balance.get("routeMax", 12))
	var cur_r: int = int(tracks.get("route", 0))
	var c_max: int = int(engine._balance.get("chaosMax", 14))
	var cur_ch: int = int(tracks.get("chaos", 0))

	var caps: Dictionary = {
		"inplay_opp_b": inplay_opp_b,
		"hard_opp_cap": hard_opp_cap,
		"full_opp_demand": full_opp_demand,
		"cur_san": cur_san,
		"idle_sta": idle_sta,
		"skill_psy": skill_psy,
		"cap_comp": cap_comp,
		"y_comp": y_comp,
		"cap_chm": cap_chm,
		"p_rels": p_rels,
		"y_chm": y_chm,
		"k_cb": k_cb,
		"cap_perc": cap_perc,
		"r_open": cur_r < r_max or float(ch_sinks["eff_r_steps"]) > 0.0,
		"has_c23_in": has_c23_in,
		"has_conv_h": has_conv_h,
		"cap_sch": cap_sch,
		"ch_open": cur_ch < c_max,
		"over_sta": float(ch_sinks["over_sta"])
	}
	if pid != "":
		memo[mkey] = caps
	return caps


func _marginal_attribute_nightly_sta(engine: WhiteRoomEngine, player: Dictionary, attr_key: String, k_idx: int, ctx: Dictionary) -> float:
	if attr_key == "physique":
		return 1.16
	var caps: Dictionary = _get_attr_caps_cached(engine, player, ctx)
	var kf: float = float(maxi(1, k_idx))

	match attr_key:
		"freedom":
			var inplay_opp_b: int = int(caps["inplay_opp_b"])
			var hard_opp_cap: int = int(caps["hard_opp_cap"])
			var full_opp_demand: int = int(caps["full_opp_demand"])
			var cur_san_f: float = float(caps["cur_san"])
			if k_idx <= inplay_opp_b:
				return 3.10
			elif k_idx == inplay_opp_b + 1 and k_idx <= hard_opp_cap:
				return 2.76
			elif k_idx <= hard_opp_cap:
				return 2.46
			elif k_idx <= full_opp_demand:
				return 2.15 * pow(0.82, float(k_idx - hard_opp_cap - 1))
			elif k_idx == full_opp_demand + 1:
				return 0.38 if cur_san_f < 68.0 else 0.12
			return 0.05

		"compute":
			var y_comp: float = float(caps["y_comp"])
			var cap_comp: float = float(caps["cap_comp"])
			if kf <= float(caps["skill_psy"]):
				return maxf(y_comp, 2.18)
			elif kf <= cap_comp:
				return y_comp
			elif kf <= cap_comp + 2.0:
				return 0.56 * y_comp
			return 0.30 * y_comp

		"charm":
			var y_chm: float = float(caps["y_chm"])
			if kf <= float(caps["cap_chm"]):
				return y_chm
			elif int(caps["p_rels"]) > 0:
				return maxf(2.20, 0.65 * y_chm)
			return 0.45 * y_chm

		"perception":
			var over_p: float = float(caps["over_sta"])
			var cap_p: float = float(caps["cap_perc"])
			if cap_p <= 0.01:
				return over_p
			var base_p: float = 2.75 if kf <= float(caps["k_cb"]) else (2.43 if bool(caps["r_open"]) else 2.20)
			var fl_p: float = floor(cap_p)
			if kf <= fl_p:
				return base_p
			elif kf <= fl_p + 1.0:
				var frac_p: float = clampf(cap_p - fl_p, 0.0, 1.0)
				return frac_p * base_p + (1.0 - frac_p) * over_p
			return over_p

		"scheme":
			var over_s: float = float(caps["over_sta"])
			var cap_s: float = float(caps["cap_sch"])
			if cap_s <= 0.01:
				return over_s
			var ks: int = maxi(1, k_idx)
			var base_s: float = 2.07
			if bool(caps["has_c23_in"]) and ks <= 5:
				base_s = 2.75
			elif bool(caps["has_conv_h"]) and ks <= 3:
				base_s = 2.35
			elif not bool(caps["ch_open"]):
				base_s = 1.85 if bool(caps["has_c23_in"]) else over_s
			var fl_s: float = floor(cap_s)
			if kf <= fl_s:
				return base_s
			elif kf <= fl_s + 1.0:
				var frac_s: float = clampf(cap_s - fl_s, 0.0, 1.0)
				return frac_s * base_s + (1.0 - frac_s) * over_s
			return over_s

	return 1.00


func _integrate_attribute_nightly_sta(engine: WhiteRoomEngine, player: Dictionary, attr_key: String, base_lvl: int, delta_lvl: int, ctx: Dictionary) -> float:
	if delta_lvl == 0:
		return 0.0
	if attr_key == "physique":
		return float(delta_lvl) * 1.16
	var pid: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "aint:%s:%s:%d:%d" % [pid, attr_key, base_lvl, delta_lvl]
	if pid != "" and memo.has(mkey):
		return float(memo[mkey])
	var b0: int = maxi(0, base_lvl)
	var sum_sta: float = 0.0
	if delta_lvl > 0:
		for step_i in range(1, delta_lvl + 1):
			sum_sta += _marginal_attribute_nightly_sta(engine, player, attr_key, b0 + step_i, ctx)
	else:
		var target_lvl: int = maxi(0, b0 + delta_lvl)
		for step_j in range(target_lvl + 1, b0 + 1):
			sum_sta -= _marginal_attribute_nightly_sta(engine, player, attr_key, step_j, ctx)
	if pid != "":
		memo[mkey] = sum_sta
	return sum_sta


func _base_sanity_sta_weight(s: int) -> float:
	if s <= 0:
		return 2.35
	elif s < 15:
		return 1.70
	elif s < 28:
		return 0.85
	elif s < 40:
		return 0.34
	elif s < 78:
		return 0.14
	return 0.08


func _integrate_base_sanity_sta(san_val: int) -> float:
	var s: int = clampi(san_val, 0, 100)
	if s <= 0:
		return -18.0
	var acc: float = 0.0
	var seg1: int = mini(s, 14)
	acc += float(seg1) * 1.70
	if s > 14:
		acc += float(mini(s, 27) - 14) * 0.85
	if s > 27:
		acc += float(mini(s, 39) - 27) * 0.34
	if s > 39:
		acc += float(mini(s, 77) - 39) * 0.14
	if s > 77:
		acc += float(s - 77) * 0.08
	return acc


func _compute_sanity_marginal_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, n_rem: float, lam: float, cur_san_override: int = -1) -> float:
	var s: int = int(player.get("sanity", 70)) if cur_san_override < 0 else cur_san_override
	var w: float = _base_sanity_sta_weight(s) * lam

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

	for raw_hid in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
		var hdef: Dictionary = engine._cards_by_id.get(String(raw_hid), {})
		if hdef.has("vp") and typeof(hdef["vp"]) == TYPE_DICTIONARY:
			var hvp: Dictionary = hdef["vp"]
			var h_per_s: int = int(hvp.get("perSanity", 0))
			if h_per_s > 0:
				w += 0.55 * (float(hvp.get("multiplier", 1)) / float(h_per_s))
		var req: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
		var min_s: int = int(req.get("minSanity", 0))
		if min_s >= 65 and s >= min_s - 15 and s <= min_s + 6:
			w = maxf(w, 0.155)

	if has_c30 and n_rem > 0.2 and s >= 68 and s <= 85:
		w += 0.11

	if _is_award_funded(engine, "aw_sanity"):
		var opp_s: int = int(opp_pub.get("sanity", 65))
		if absi(s - opp_s) <= 20:
			w += 0.135
		else:
			w += 0.055

	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_sanity") and s >= 68 and s < 85:
		w += 0.070

	return w


func _compute_bond_marginal_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, n_rem: float, f_lam: float) -> float:
	var cur_b: int = int(player.get("bond", 25))
	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	var base_sta: float = 0.40 if (claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_bond")) else 0.26
	var slope: float = base_sta * f_lam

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
				var prob_p: float = 0.78 if (req_ok or n_rem >= 2.6) else 0.45
				slope += prob_p * (float(hvp.get("multiplier", 1)) / float(h_per_b))
		var req_h: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
		var min_b: int = int(req_h.get("minBond", 0))
		var imm_h: Dictionary = hdef.get("immediateEffect", {}) if typeof(hdef.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var is_sac: bool = int(imm_h.get("bondLose", 0)) > 0
		if min_b > 0 and not is_sac and cur_b >= min_b - 16 and cur_b <= min_b + 8:
			slope = maxf(slope, 0.125)

	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_bond"):
		var ms_b_target: int = int(engine._milestones_by_id.get("ms_bond", {}).get("targetValue", 75))
		if cur_b >= ms_b_target - 30 and cur_b < ms_b_target:
			slope += 0.075

	return slope


func _compute_bond_drop_loss_vp(engine: WhiteRoomEngine, player: Dictionary, _opp_pub: Dictionary, raw_loss: int, ctx: Dictionary) -> float:
	var b0: int = int(player.get("bond", 25))
	var real_bl: int = mini(b0, maxi(0, raw_loss))
	if real_bl <= 0:
		return 0.0
	for raw_hid_mb in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
		var hdef_mb: Dictionary = engine._cards_by_id.get(String(raw_hid_mb), {})
		var req_mb: Dictionary = hdef_mb.get("requirements", {}) if typeof(hdef_mb.get("requirements")) == TYPE_DICTIONARY else {}
		if req_mb.has("maxBond") and b0 > int(req_mb["maxBond"]):
			return 0.0
	var b1: int = b0 - real_bl
	var n_rem: float = float(ctx["n_rem"])
	var f_lam: float = float(ctx["future_lambda"])
	var has_bond_core: bool = false
	var card_drop_vp: float = 0.0

	for cid in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
		var cdef: Dictionary = engine._cards_by_id.get(String(cid), {})
		if cdef.has("vp") and typeof(cdef["vp"]) == TYPE_DICTIONARY:
			var vp_d: Dictionary = cdef["vp"]
			var per_b: int = int(vp_d.get("perBond", 0))
			if per_b > 0:
				has_bond_core = true
				if n_rem <= 0.8:
					card_drop_vp += float((int(b0 / per_b) - int(b1 / per_b)) * int(vp_d.get("multiplier", 1)))
				else:
					card_drop_vp += float(real_bl) * (float(vp_d.get("multiplier", 1)) / float(per_b))

	for raw_hid in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
		var hdef: Dictionary = engine._cards_by_id.get(String(raw_hid), {})
		if hdef.has("vp") and typeof(hdef["vp"]) == TYPE_DICTIONARY:
			var hvp: Dictionary = hdef["vp"]
			var h_per_b: int = int(hvp.get("perBond", 0))
			if h_per_b > 0:
				has_bond_core = true
				card_drop_vp += float(real_bl) * 0.72 * (float(hvp.get("multiplier", 1)) / float(h_per_b))

	var ms_b_target2: int = int(engine._milestones_by_id.get("ms_bond", {}).get("targetValue", 75))
	if not has_bond_core:
		var fast_sta_pen: float = minf(float(real_bl) * 0.16, 3.20)
		var ms_loss: float = 0.0
		if (engine.state.get("claimedMilestones", []) as Array).size() < 3 and not _is_milestone_claimed(engine, "ms_bond") and b0 >= ms_b_target2 - 15 and b1 < ms_b_target2 - 15:
			ms_loss = 0.95
		return fast_sta_pen * f_lam + ms_loss

	return card_drop_vp + float(real_bl) * 0.32 * f_lam + (0.95 if has_bond_core and real_bl >= 8 else 0.0)


func _estimate_max_playable_hand_horizon(engine: WhiteRoomEngine, player: Dictionary, n_rem: float) -> int:
	var p_res: Dictionary = player.get("resources", {})
	var bp_now: float = (
		float(p_res.get("stamina", 0))
		+ float(p_res.get("psy", 0)) * float(engine._get_psy_conversion_rate(player))
		+ float(p_res.get("trust", 0)) * float(engine._get_trust_conversion_rate(player))
	)
	var at: Dictionary = player.get("attributes", {})
	var approx_night_bp: float = (
		float(int(player.get("expValue", 20)) + int(at.get("physique", 0)))
		+ float(at.get("compute", 0)) * 2.1
		+ float(at.get("charm", 0)) * 2.8
		+ float(mini(3, int(at.get("freedom", 0)))) * 2.4
		+ float((player.get("inPlayBlues", []) as Array).size()) * 1.2
	)
	var avg_c: float = maxf(4.2, 8.8 - _estimate_opponent_public_discount(engine, player) * 0.7)
	var play_cap: int = ceili((bp_now + maxf(0.0, n_rem) * approx_night_bp) / avg_c) + 2
	return clampi(play_cap, 6, 17)


func _compute_draw_stamina_equiv(engine: WhiteRoomEngine, player: Dictionary, n_rem: float, good_playable_cnt: int, lambda_val: float) -> float:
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
			return g_disc + 2.25
		elif buy_power >= 7.0:
			return g_disc + 1.05
		return g_disc + 0.10

	if hand_sz >= 22:
		return g_disc + 0.45
	elif hand_sz >= 18:
		return g_disc + 1.15

	var hunger: float = 1.0
	if good_playable_cnt <= 1 and buy_power >= 14.0:
		hunger = 1.32
	elif good_playable_cnt == 2 and buy_power >= 12.0:
		hunger = 1.14
	elif good_playable_cnt == 3:
		hunger = 1.00
	elif good_playable_cnt >= 5 or hand_sz >= 11:
		hunger = 0.68
	elif hand_sz >= 9:
		hunger = 0.84

	var raw_s: float = g_disc + hunger * (2.55 + 0.05 * n_rem)
	if lambda_val < 0.21 and buy_power >= 24.0:
		raw_s += 0.65
	return raw_s


# ==================== 零作弊对手购买力、反超射程与奖项胜率模型 ====================

func _estimate_opponent_public_discount(engine: WhiteRoomEngine, opp_pub: Dictionary) -> float:
	var disc: float = 0.0
	var r_ids: Array = opp_pub.get("roleIds", [])
	if r_ids.has("R02"):
		disc += 0.85
	if r_ids.has("R07"):
		disc += 0.75
	if r_ids.has("R08"):
		disc += 0.55
	for raw_bid in opp_pub.get("inPlayBlues", []):
		var bdef: Dictionary = engine._cards_by_id.get(String(raw_bid), {})
		var pas: Dictionary = bdef.get("passive", {}) if typeof(bdef.get("passive")) == TYPE_DICTIONARY else {}
		if pas.has("globalCardDiscount"):
			disc += float(pas["globalCardDiscount"])
		if pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
			disc += 0.55
	return clampf(disc, 0.0, 6.2)


func _estimate_opponent_today_buy_power(engine: WhiteRoomEngine, opp_pub: Dictionary) -> float:
	if opp_pub.is_empty() or bool(opp_pub.get("passedToday", false)):
		return 0.0
	var res: Dictionary = opp_pub.get("resources", {})
	var p_rate: float = float(maxi(2, engine._get_psy_conversion_rate(opp_pub)))
	var t_rate: float = float(maxi(3, engine._get_trust_conversion_rate(opp_pub)))
	var bp: float = float(res.get("stamina", 0)) + 0.85 * float(res.get("psy", 0)) * p_rate + 0.85 * float(res.get("trust", 0)) * t_rate
	var c_toks: Dictionary = opp_pub.get("cardTokens", {})
	for raw_bid in opp_pub.get("inPlayBlues", []):
		var bid: String = String(raw_bid)
		var bdef: Dictionary = engine._cards_by_id.get(bid, {})
		if bdef.has("tokenRedeem") and (not bdef.has("vp") or not (bdef["vp"] as Dictionary).has("perSelfToken")):
			var tk_n: int = int(c_toks.get(bid, 0))
			if tk_n >= int((bdef["tokenRedeem"] as Dictionary).get("minTokens", 2)):
				bp += float(tk_n * int((bdef["tokenRedeem"] as Dictionary).get("staminaPerToken", 3)))
		if bid == "C23" and not (opp_pub.get("activatedBluesToday", []) as Array).has("C23") and int(res.get("hazard", 0)) >= 2:
			bp += float(mini(7, int(res["hazard"])) * 3)
	return bp


func _estimate_opponent_playable_cards_today(engine: WhiteRoomEngine, opp_pub: Dictionary) -> float:
	if opp_pub.is_empty() or bool(opp_pub.get("passedToday", false)):
		return 0.0
	var h_cnt: int = int(opp_pub.get("publicHandCount", (opp_pub.get("hand", []) as Array).size()))
	var unused_draws: int = 0
	var used_r: Array = opp_pub.get("activatedRolesToday", [])
	if (opp_pub.get("roleIds", []) as Array).has("R04") and not used_r.has("R04") and int((opp_pub.get("resources", {}) as Dictionary).get("psy", 0)) >= 1:
		unused_draws += 1
	var used_b: Array = opp_pub.get("activatedBluesToday", [])
	for raw_bid in opp_pub.get("inPlayBlues", []):
		var bid: String = String(raw_bid)
		if used_b.has(bid):
			continue
		var ba: Dictionary = (engine._cards_by_id.get(bid, {}) as Dictionary).get("blueAction", {})
		if typeof(ba) == TYPE_DICTIONARY and (int(ba.get("drawCards", 0)) > 0 or int(ba.get("lookTopPickOne", 0)) > 0):
			unused_draws += 1
	var eff_hand: float = float(h_cnt) + float(mini(3, unused_draws)) * 0.75
	if eff_hand <= 0.0:
		return 0.0
	var bp: float = _estimate_opponent_today_buy_power(engine, opp_pub)
	var avg_c: float = maxf(3.6, 9.6 - _estimate_opponent_public_discount(engine, opp_pub))
	return minf(eff_hand, bp / avg_c)


func _estimate_opponent_award_reach(engine: WhiteRoomEngine, opp_pub: Dictionary, metric: String, n_rem: float) -> int:
	if opp_pub.is_empty():
		return 0
	var rem_t: int = _remaining_track_steps(engine)
	var opp_passed: bool = bool(opp_pub.get("passedToday", false))
	if rem_t == 0 and opp_passed:
		return 0

	var k_play: float = _estimate_opponent_playable_cards_today(engine, opp_pub)
	var opp_res: Dictionary = opp_pub.get("resources", {})
	var opp_sta: int = int(opp_res.get("stamina", 0))
	var opp_roles: Array = opp_pub.get("roleIds", [])
	var opp_blues: Array = opp_pub.get("inPlayBlues", [])

	match metric:
		"bond_value":
			var cur_b: int = int(opp_pub.get("bond", 25))
			var cuddle_add: int = 0
			if not opp_passed and (rem_t <= 2 or n_rem <= 0.6):
				cuddle_add = 15 * maxi(0, int((opp_sta - 8) / 10))
			elif n_rem > 0.6:
				cuddle_add = 15
			var role_add: int = (12 if opp_roles.has("R02") else 0) + (5 if (opp_roles.has("R03") or opp_roles.has("R07")) else 0)
			var blue_add: int = 0
			for bid in opp_blues:
				var bs: String = String(bid)
				if bs == "C51" or bs == "C97" or bs == "C189" or bs == "C48" or bs == "C114":
					blue_add += 7
			var raw_b_reach: int = ceili(5.8 * k_play + 12.5 * n_rem) + cuddle_add + role_add + mini(18, blue_add)
			return clampi(raw_b_reach, 0, maxi(0, 100 - cur_b))

		"sanity_value":
			var cur_s: int = int(opp_pub.get("sanity", 65))
			var idle_o_add: int = (3 * int(opp_res.get("opp", 0))) if n_rem > 0.05 else 0
			var med_add: int = (15 * maxi(0, int((opp_sta - 10) / 10))) if not opp_passed else 0
			var r_s_add: int = 7 if (opp_roles.has("R02") or opp_roles.has("R07")) else 0
			var raw_s_reach: int = ceili(3.2 * k_play + 7.5 * n_rem) + idle_o_add + mini(30, med_add) + r_s_add
			return clampi(raw_s_reach, 0, maxi(0, 100 - cur_s))

		"algebraic_attributes":
			var seat_add: int = 1 if (not opp_passed and (int(opp_res.get("trust", 0)) >= 4 or opp_sta >= 18)) else 0
			return ceili(0.58 * k_play + 1.85 * n_rem) + seat_add

		"truth_tags":
			var cab_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("wooden_cabin", {})
			var cab_open: int = 1 if ((cab_st.get("seats", []) as Array).size() < 3 and engine._count_pid_in_seats(cab_st.get("seats", []), String(opp_pub.get("id", ""))) == 0) else 0
			return ceili(0.28 * k_play + 0.85 * n_rem) + (2 if opp_roles.has("R01") else 0) + cab_open

		"item_outside_tags":
			var io_role: int = (2 if opp_roles.has("R07") else 0) + (2 if opp_roles.has("R08") else 0)
			return ceili(0.42 * k_play + 1.10 * n_rem) + io_role

		"settled_events":
			var ev_role: int = 2 if (opp_roles.has("R03") or opp_roles.has("R06")) else 0
			return ceili(0.30 * k_play + 0.82 * n_rem) + ev_role

		"autonomy_seats":
			var open_pans: int = 0
			var pans_a: Dictionary = engine.state.get("autonomyPanels", {})
			var opp_id: String = String(opp_pub.get("id", ""))
			var max_own_o: int = 2 if engine._player_allows_duplicate_autonomy_seat(opp_pub) else 1
			for pk in pans_a.keys():
				var st_a: Array = (pans_a[pk] as Dictionary).get("seats", [])
				if st_a.size() < 3 and engine._count_pid_in_seats(st_a, opp_id) < max_own_o:
					open_pans += 1
			var afford_s: int = ceili(float(int(opp_res.get("trust", 0)) / 3) + float(opp_sta / 15) + 0.65 * n_rem)
			if opp_roles.has("R05"):
				afford_s += 1
			return mini(open_pans, afford_s)

		"inner_lit_nodes":
			var owners: Dictionary = engine.state.get("mapNodeOwners", {})
			var unlit_inner: int = 0
			for nid in engine._map_nodes_by_id.keys():
				var nd: Dictionary = engine._map_nodes_by_id[nid]
				if int(nd.get("ring", 1)) >= 2 and not owners.has(String(nid)):
					unlit_inner += 1
			if unlit_inner <= 0:
				return 0
			var route_rem: int = maxi(0, int(engine._balance.get("routeMax", 12)) - int((engine.state.get("tracks", {}) as Dictionary).get("route", 0)))
			var max_possible: int = mini(unlit_inner, maxi(1, route_rem) if route_rem > 0 else unlit_inner)
			var clue_steps: int = int(int(opp_res.get("clue", 0)) / 4) + (1 if opp_sta >= 18 and not opp_passed else 0) + ceili(0.55 * n_rem)
			return mini(max_possible, maxi(1 if not opp_passed else 0, clue_steps))

	return ceili(0.35 * k_play + 0.90 * n_rem)


func _estimate_expected_metric_growth(engine: WhiteRoomEngine, p: Dictionary, metric: String, n_rem: float, is_self: bool) -> float:
	var rem_t: int = _remaining_track_steps(engine)
	var p_passed: bool = bool(p.get("passedToday", false))
	if rem_t == 0 and p_passed:
		return 0.0
	var roles: Array = p.get("roleIds", [])
	var blues: Array = p.get("inPlayBlues", [])
	var p_res: Dictionary = p.get("resources", {})
	var k_from_hand: float = 0.0
	if not is_self:
		var opp_h_cnt: float = float(p.get("publicHandCount", (p.get("hand", []) as Array).size()))
		if opp_h_cnt > 0.0:
			var avg_c_o: float = maxf(3.6, 9.6 - _estimate_opponent_public_discount(engine, p))
			var bp_tod_o: float = _estimate_opponent_today_buy_power(engine, p) if not p_passed else 0.0
			var bp_fut_o: float = (n_rem * _compute_nightly_production_sta(engine, p)) if n_rem > 0.05 else 0.0
			k_from_hand = minf(opp_h_cnt, (bp_tod_o + bp_fut_o) / avg_c_o)

	match metric:
		"bond_value":
			var b_add: float = 3.8 * n_rem + (7.2 * n_rem if roles.has("R02") else 0.0) + (2.4 * n_rem if (roles.has("R03") or roles.has("R07")) else 0.0)
			for bid in blues:
				var bs: String = String(bid)
				if bs == "C51" or bs == "C97" or bs == "C189" or bs == "C48" or bs == "C114" or bs == "C30":
					b_add += 2.6 * maxf(0.5, n_rem)
			if is_self and not p_passed:
				for raw_h in p.get("hand", []):
					var hc: Dictionary = engine._cards_by_id.get(String(raw_h), {})
					var imm_h: Dictionary = hc.get("immediateEffect", {}) if typeof(hc.get("immediateEffect")) == TYPE_DICTIONARY else {}
					b_add += float(imm_h.get("bondGain", 0)) * 0.58
			elif not is_self:
				b_add += 2.35 * k_from_hand
				if (not p_passed and int(p_res.get("stamina", 0)) >= 10) or n_rem >= 0.65:
					b_add += 11.5
			if _player_has_inplay_per_bond_card(engine, p) or _is_award_funded(engine, "aw_bond"):
				b_add += 7.5
			return b_add

		"sanity_value":
			var s_add: float = 1.6 * n_rem + (2.8 * n_rem if (roles.has("R02") or roles.has("R07")) else 0.0) - (3.2 * n_rem if roles.has("R03") else 0.0)
			if not p_passed and int(p_res.get("opp", 0)) >= 2:
				s_add += 3.0 * float(mini(3, maxi(1, int(p_res.get("opp", 0)) - 1)))
			var sky_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("sky_tree", {})
			var sky_own: int = engine._count_pid_in_seats(sky_st.get("seats", []), String(p.get("id", "")))
			if sky_own > 0:
				s_add += float(sky_own) * 4.2 * maxf(0.5, n_rem)
			if is_self and not p_passed:
				for raw_hs in p.get("hand", []):
					var hcs: Dictionary = engine._cards_by_id.get(String(raw_hs), {})
					var imms: Dictionary = hcs.get("immediateEffect", {}) if typeof(hcs.get("immediateEffect")) == TYPE_DICTIONARY else {}
					s_add += float(imms.get("sanityGain", 0)) * 0.45
			elif not is_self:
				s_add += 1.65 * k_from_hand
				if (not p_passed and int(p_res.get("stamina", 0)) >= 14) or n_rem >= 0.75:
					s_add += 11.0
			return maxf(-12.0, s_add)

		"algebraic_attributes":
			var at_add: float = 0.92 * n_rem
			if is_self and not p_passed:
				for raw_ha in p.get("hand", []):
					var hca: Dictionary = engine._cards_by_id.get(String(raw_ha), {})
					var imma: Dictionary = hca.get("immediateEffect", {}) if typeof(hca.get("immediateEffect")) == TYPE_DICTIONARY else {}
					if imma.has("attributes"):
						for av in (imma["attributes"] as Dictionary).values():
							at_add += float(av) * 0.45
			else:
				at_add += 0.34 * k_from_hand
			return at_add

		"truth_tags":
			var tr_add: float = (0.36 + (0.55 if roles.has("R01") else 0.0)) * n_rem
			if is_self and not p_passed:
				for raw_ht in p.get("hand", []):
					var hct: Dictionary = engine._cards_by_id.get(String(raw_ht), {})
					if String(hct.get("type", "")) != "red" and (hct.get("tags", []) as Array).has("truth"):
						tr_add += 0.58
			else:
				tr_add += 0.21 * k_from_hand
			return tr_add

		"item_outside_tags":
			var io_add: float = (0.46 + (0.52 if roles.has("R07") else 0.0) + (0.52 if roles.has("R08") else 0.0)) * n_rem
			if is_self and not p_passed:
				for raw_hi in p.get("hand", []):
					var hci: Dictionary = engine._cards_by_id.get(String(raw_hi), {})
					if String(hci.get("type", "")) != "red":
						var tgs_i: Array = hci.get("tags", [])
						if tgs_i.has("item"):
							io_add += 0.55
						if tgs_i.has("outside"):
							io_add += 0.55
			else:
				io_add += 0.29 * k_from_hand
			return io_add

		"settled_events":
			var ev_add: float = (0.38 + (0.40 if (roles.has("R03") or roles.has("R06")) else 0.0)) * n_rem
			if is_self and not p_passed:
				for raw_he in p.get("hand", []):
					var hce: Dictionary = engine._cards_by_id.get(String(raw_he), {})
					if String(hce.get("type", "")) == "red":
						ev_add += 0.58
			else:
				ev_add += 0.23 * k_from_hand
			return ev_add

		"autonomy_seats":
			var st_add: float = (0.40 + (0.35 if roles.has("R05") else 0.0)) * n_rem
			if not p_passed and int(p_res.get("trust", 0)) >= 3:
				st_add += 0.45
			if not is_self and k_from_hand >= 4.0:
				st_add += minf(1.2, 0.08 * k_from_hand)
			return st_add

		"inner_lit_nodes":
			var owners: Dictionary = engine.state.get("mapNodeOwners", {})
			var unlit_in: int = 0
			for nid in engine._map_nodes_by_id.keys():
				if int((engine._map_nodes_by_id[nid] as Dictionary).get("ring", 1)) >= 2 and not owners.has(String(nid)):
					unlit_in += 1
			if unlit_in <= 0:
				return 0.0
			var in_rate: float = 0.34 + (0.32 if (roles.has("R01") or roles.has("R03")) else 0.0)
			var raw_in: float = in_rate * n_rem + (0.55 if (not p_passed and int(p_res.get("clue", 0)) >= 4) else 0.0)
			if not is_self and k_from_hand >= 4.0:
				raw_in += minf(1.2, 0.07 * k_from_hand)
			return minf(float(unlit_in), raw_in)

	return 0.45 * n_rem


func _evaluate_award_win_probs(engine: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, metric: String, my_val_override: int = -1, n_rem_override: float = -1.0) -> Dictionary:
	var n_rem: float = _estimate_remaining_nights(engine) if n_rem_override < 0.0 else n_rem_override
	var rem_t: int = _remaining_track_steps(engine)
	var my_v: int = engine._get_milestone_metric_value(engine.state, me, metric) if my_val_override < 0 else my_val_override
	if opp_pub.is_empty():
		return {"p_win": 1.0 if my_v > 0 else 0.0, "p_tie": 0.0, "p_lose": 0.0}
	var op_v: int = engine._get_milestone_metric_value(engine.state, opp_pub, metric)
	var both_frozen: bool = (rem_t == 0) and bool(me.get("passedToday", false)) and bool(opp_pub.get("passedToday", false))
	var opp_reach: int = 0 if (rem_t == 0 and bool(opp_pub.get("passedToday", false))) else _estimate_opponent_award_reach(engine, opp_pub, metric, n_rem)

	if my_v <= 0 and op_v <= 0 and both_frozen:
		return {"p_win": 0.0, "p_tie": 0.0, "p_lose": 0.0}

	if both_frozen or (opp_reach == 0 and bool(me.get("passedToday", false))):
		if my_v > op_v and my_v > 0:
			return {"p_win": 1.0, "p_tie": 0.0, "p_lose": 0.0}
		elif my_v == op_v and my_v > 0:
			return {"p_win": 0.0, "p_tie": 1.0, "p_lose": 0.0}
		elif op_v > my_v and op_v > 0:
			return {"p_win": 0.0, "p_tie": 0.0, "p_lose": 1.0}
		return {"p_win": 0.0, "p_tie": 0.0, "p_lose": 0.0}

	# 数学必胜判定（如核心渗透剩余未点亮内圈节点不足以让对手追平）
	if opp_reach == 0 and my_v > op_v and my_v > 0:
		if metric != "bond_value" or not bool(me.get("passedToday", false)):
			return {"p_win": 1.0, "p_tie": 0.0, "p_lose": 0.0}

	var is_capped_100: bool = (metric == "bond_value" or metric == "sanity_value")
	if is_capped_100 and op_v >= 100:
		if my_v >= 100:
			return {"p_win": 0.0, "p_tie": 1.0, "p_lose": 0.0}
		var catch_p: float = clampf(float(my_v - 70) / 30.0, 0.0, 0.65) if not bool(me.get("passedToday", false)) else 0.0
		return {"p_win": 0.0, "p_tie": catch_p, "p_lose": 1.0 - catch_p}

	if is_capped_100 and my_v >= 100:
		if op_v + opp_reach < 100:
			return {"p_win": 1.0, "p_tie": 0.0, "p_lose": 0.0}
		var opp_hit_100: float = clampf(float(op_v + int(float(opp_reach) * 0.65) - 82) / 22.0, 0.08, 0.72)
		return {"p_win": 1.0 - opp_hit_100, "p_tie": opp_hit_100, "p_lose": 0.0}

	var me_is_self: bool = not (me.get("hand", []) as Array).is_empty()
	var opp_is_self: bool = not (opp_pub.get("hand", []) as Array).is_empty()
	var my_growth: float = _estimate_expected_metric_growth(engine, me, metric, n_rem, me_is_self)
	var opp_growth: float = _estimate_expected_metric_growth(engine, opp_pub, metric, n_rem, opp_is_self)

	var my_proj: float = float(my_v) + my_growth
	var opp_extra_tail: float = (0.10 * maxf(0.0, float(opp_reach) - opp_growth)) if (bool(me.get("passedToday", false)) and not bool(opp_pub.get("passedToday", false))) else 0.0
	var mu_opp: float = float(op_v) + opp_growth + opp_extra_tail
	if is_capped_100:
		my_proj = clampf(my_proj, 0.0, 100.0)
		mu_opp = clampf(mu_opp, 0.0, 100.0)
	var sigma: float = maxf(5.6 if is_capped_100 else 0.78, 0.20 * float(opp_reach))
	var half_band: float = 2.2 if is_capped_100 else 0.45
	var z_win: float = clampf((my_proj - mu_opp - half_band) / sigma, -8.0, 8.0)
	var z_not_lose: float = clampf((my_proj - mu_opp + half_band) / sigma, -8.0, 8.0)
	var p_win: float = 1.0 / (1.0 + exp(-z_win))
	var p_not_lose: float = 1.0 / (1.0 + exp(-z_not_lose))
	var p_tie: float = maxf(0.0, p_not_lose - p_win)
	var p_lose: float = maxf(0.0, 1.0 - p_not_lose)
	if my_v <= 0 and my_proj < 0.8:
		p_win *= 0.25
		p_tie = 0.0
		p_lose = 1.0 - p_win
	return {"p_win": p_win, "p_tie": p_tie, "p_lose": p_lose}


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
		elif int(rsp.get("opp", 0)) > 0:
			res_lock["opp"] = int(res_lock["opp"]) + int(rsp["opp"])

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
		return clampf((0.82 + 0.12 * float(mini(sample_m, 5))) * float(ctx["s_draw"]) * float(ctx["lambda"]), 0.0, 2.2)

	var k_req: int = clampi(sample_m, 1, 8)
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
		for m_empty in range(1, 9):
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

	for m_q in range(2, 9):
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


# ==================== 态势上下文构建与十二标志联动边际估值 ====================

func _build_eval_context(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, public_discard_snap: Array = [], fast_public_opp: bool = false) -> Dictionary:
	var pid: String = String(player.get("id", "p2"))
	var n_rem: float = _estimate_remaining_nights(engine)
	var rem_tracks: int = _remaining_track_steps(engine)
	var p_res: Dictionary = player.get("resources", {})
	var psy_rate: int = maxi(1, engine._get_psy_conversion_rate(player))
	var trust_rate: int = maxi(1, engine._get_trust_conversion_rate(player))
	var pre_tags: Dictionary = (player["tagCounts"] as Dictionary) if (player.has("tagCounts") and typeof(player["tagCounts"]) == TYPE_DICTIONARY) else engine._count_player_in_play_tags(player)
	var f_lam: float = _future_avg_lambda(n_rem)

	if fast_public_opp:
		var lam_opp: float = _compute_dynamic_lambda(engine, player, n_rem, 10, 2)
		var s_draw_opp: float = _compute_draw_stamina_equiv(engine, player, n_rem, 2, lam_opp)
		var w_san_opp: float = _base_sanity_sta_weight(int(player.get("sanity", 65))) * lam_opp
		var w_bond_opp: float = 0.085
		if _is_award_funded(engine, "aw_bond"):
			w_bond_opp = 0.16
		var fast_ctx: Dictionary = {
			"pid": pid,
			"n_rem": n_rem,
			"rem_tracks": rem_tracks,
			"lambda": lam_opp,
			"future_lambda": f_lam,
			"s_draw": s_draw_opp,
			"w_san": w_san_opp,
			"w_bond": w_bond_opp,
			"psy_rate": psy_rate,
			"trust_rate": trust_rate,
			"reserved_fuel": {"psy": 0, "clue": 0, "opp": 0},
			"reserve_trust_seat": 0,
			"pure_psy_demand": 8,
			"pure_trust_demand": 8,
			"dual_offset_demand": 0,
			"good_playable_cnt": 2,
			"hand_sta_demand": 10,
			"tags": pre_tags,
			"hand_perm_tags": {},
			"hand_red_cnt": 0,
			"hand_bond_gain_sum": 0,
			"hand_bond_commit": 0.0,
			"hand_pool_set": {},
			"passive_entries": engine._get_player_passive_entries(player),
			"public_discard": public_discard_snap if not public_discard_snap.is_empty() else (engine.state.get("discardPile", []) as Array),
			"tag_marginal_vp": {},
			"_memo": {}
		}
		fast_ctx["tag_marginal_vp"] = _compute_all_tag_marginal_vp(engine, player, opp_pub, fast_ctx)
		return fast_ctx

	var hand_sta_demand: int = 0
	var good_playable_cnt: int = 0
	var pure_psy_demand: int = 0
	var pure_trust_demand: int = 0
	var dual_offset_demand: int = 0
	var hand_perm_tags: Dictionary = {}
	var hand_red_cnt: int = 0
	var hand_bond_gain_sum: int = 0
	var hand_bond_commit: float = 0.0
	var hand_pool_set: Dictionary = {}

	for raw_hp in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
		var hp_id: String = String(raw_hp)
		if not engine._cards_by_id.has(hp_id):
			continue
		hand_pool_set[hp_id] = int(hand_pool_set.get(hp_id, 0)) + 1
		var hp_def: Dictionary = engine._cards_by_id[hp_id]
		var hp_red: bool = String(hp_def.get("type", "")) == "red"
		var hp_tgs: Array = hp_def.get("tags", [])
		if hp_red:
			hand_red_cnt += 1
		else:
			for hpt in hp_tgs:
				var hpts: String = String(hpt)
				hand_perm_tags[hpts] = int(hand_perm_tags.get(hpts, 0)) + 1
		var hp_imm: Dictionary = hp_def.get("immediateEffect", {}) if typeof(hp_def.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var hp_bg: int = int(hp_imm.get("bondGain", 0))
		hand_bond_gain_sum += hp_bg
		if hp_bg > 0 or hp_tgs.has("bond"):
			hand_bond_commit += 0.75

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
	var w_san: float = _compute_sanity_marginal_vp(engine, player, opp_pub, n_rem, lam)
	var w_bond: float = _compute_bond_marginal_vp(engine, player, opp_pub, n_rem, f_lam)
	var res_lock: Dictionary = _scan_reserved_skill_fuel(engine, player, n_rem)

	var reserve_trust_seat: int = 0
	if n_rem >= 2.0:
		var chm_now: int = int((player.get("attributes", {}) as Dictionary).get("charm", 0))
		for pan_id in ["teacher_ye", "yangdai", "nurse", "kishimoto", "liulan"]:
			var p_def: Dictionary = engine._panels_by_id.get(pan_id, {})
			if p_def.is_empty():
				continue
			var pst: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get(pan_id, {})
			var seats: Array = pst.get("seats", [])
			var max_own: int = 2 if engine._player_allows_duplicate_autonomy_seat(player) else 1
			if engine._count_pid_in_seats(seats, pid) < max_own and seats.size() < engine._get_panel_max_seats(p_def):
				var t_need: int = engine._get_build_relation_trust_cost(player, p_def)
				var cur_t: int = int(p_res.get("trust", 0))
				var pre_save: int = 1 if (pan_id == "teacher_ye" and chm_now >= 1 and engine._count_pid_in_seats(seats, pid) == 0) else 0
				if cur_t >= t_need - pre_save and cur_t <= t_need + 1:
					reserve_trust_seat = mini(cur_t, t_need)
					break

	var ctx: Dictionary = {
		"pid": pid,
		"n_rem": n_rem,
		"rem_tracks": rem_tracks,
		"lambda": lam,
		"future_lambda": f_lam,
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
		"hand_perm_tags": hand_perm_tags,
		"hand_red_cnt": hand_red_cnt,
		"hand_bond_gain_sum": hand_bond_gain_sum,
		"hand_bond_commit": hand_bond_commit,
		"hand_pool_set": hand_pool_set,
		"passive_entries": engine._get_player_passive_entries(player),
		"public_discard": public_discard_snap if not public_discard_snap.is_empty() else (engine.state.get("discardPile", []) as Array),
		"_memo": {}
	}
	ctx["tag_marginal_vp"] = _compute_all_tag_marginal_vp(engine, player, opp_pub, ctx)
	return ctx


func _player_roles_support_tag(player: Dictionary, tg_k: String) -> bool:
	var r_list: Array = player.get("roleIds", [])
	if r_list.is_empty():
		r_list = player.get("draftedRoles", [])
	if r_list.is_empty():
		r_list = player.get("initialDealtRoles", [])
	for raw_r in r_list:
		var rid: String = String(raw_r)
		if rid == "R01" and tg_k == "truth":
			return true
		if rid == "R02" and (tg_k == "psy" or tg_k == "bond"):
			return true
		if rid == "R04" and tg_k == "psy":
			return true
		if rid == "R05" and tg_k == "trust":
			return true
		if rid == "R06" and tg_k == "scheme":
			return true
		if rid == "R07" and tg_k == "outside":
			return true
		if rid == "R08" and (tg_k == "item" or tg_k == "place"):
			return true
	return false


func _estimate_card_unlock_wait_nights(engine: WhiteRoomEngine, player: Dictionary, card: Dictionary, n_rem: float, for_setup: bool, ctx: Dictionary = {}) -> float:
	var req: Dictionary = card.get("requirements", {}) if typeof(card.get("requirements")) == TYPE_DICTIONARY else {}
	if req.is_empty():
		return 0.0
	if not for_setup and bool(engine._check_card_requirements(engine.state, player, card).get("ok", false)):
		return 0.0

	var tracks: Dictionary = engine.state.get("tracks", {})
	if req.has("maxChaos") and int(tracks.get("chaos", 0)) > int(req["maxChaos"]):
		return 99.0
	if req.has("maxAuthority") and int(tracks.get("authority", 0)) > int(req["maxAuthority"]):
		return 99.0

	var tags: Dictionary = (player["tagCounts"] as Dictionary) if (not for_setup and player.has("tagCounts") and typeof(player["tagCounts"]) == TYPE_DICTIONARY) else engine._count_player_in_play_tags(player)
	var has_fast_pool: bool = (not for_setup) and ctx.has("hand_perm_tags")
	var hand_pool: Array = [] if has_fast_pool else ((player.get("draftedCards", []) as Array) if (for_setup and (player.get("hand", []) as Array).is_empty()) else ((player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array)))
	var cid_self: String = String(card.get("id", ""))
	var in_pool_self: bool = has_fast_pool and int((ctx["hand_pool_set"] as Dictionary).get(cid_self, 0)) > 0
	var self_not_red: bool = String(card.get("type", "")) != "red"
	var self_tags: Array = card.get("tags", [])
	var wait_t: float = 0.0

	if req.has("minTruth"):
		var k_tr: int = int(req["minTruth"])
		var cur_tr: int = int(tags.get("truth", 0))
		if k_tr > cur_tr:
			var h_tr: int = 0
			if has_fast_pool:
				h_tr = int((ctx["hand_perm_tags"] as Dictionary).get("truth", 0)) - (1 if (in_pool_self and self_not_red and self_tags.has("truth")) else 0)
			else:
				for hid in hand_pool:
					var hc: Dictionary = engine._cards_by_id.get(String(hid), {})
					if String(hid) != cid_self and String(hc.get("type", "")) != "red" and (hc.get("tags", []) as Array).has("truth"):
						h_tr += 1
			var d_perm_tr: float = float((_get_enabled_pool_stats(engine)["perm_tag_ratio"] as Dictionary).get("truth", 0.21))
			var tr_rate: float = clampf(0.85 + 3.40 * d_perm_tr + (0.25 if (player.get("roleIds", []) as Array).has("R01") else 0.0), 1.32, 1.85)
			wait_t = maxf(wait_t, maxf(0.20, float(k_tr - cur_tr) - 0.80 * float(maxi(0, h_tr))) / tr_rate)

	if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
		var mt: Dictionary = req["minTag"]
		var tg_k: String = String(mt.get("tag", ""))
		var k_tg: int = int(mt.get("count", 1))
		var cur_tg: int = int(tags.get(tg_k, 0))
		if k_tg > cur_tg:
			var h_tg: int = 0
			if has_fast_pool:
				h_tg = int((ctx["hand_perm_tags"] as Dictionary).get(tg_k, 0)) - (1 if (in_pool_self and self_not_red and self_tags.has(tg_k)) else 0)
			else:
				for hid2 in hand_pool:
					var hc2: Dictionary = engine._cards_by_id.get(String(hid2), {})
					if String(hid2) != cid_self and String(hc2.get("type", "")) != "red" and (hc2.get("tags", []) as Array).has(tg_k):
						h_tg += 1
			var d_perm_tg: float = float((_get_enabled_pool_stats(engine)["perm_tag_ratio"] as Dictionary).get(tg_k, 0.16))
			var role_sup_tg: int = 1 if _player_roles_support_tag(player, tg_k) else 0
			var c_sup_tg: int = cur_tg + maxi(0, h_tg) + role_sup_tg
			var raw_tg_gap: float = maxf(0.20, float(k_tg - cur_tg) - 0.80 * float(maxi(0, h_tg)))
			var low_tg_gap: float = minf(raw_tg_gap, 2.0)
			var high_tg_gap: float = maxf(0.0, raw_tg_gap - 2.0)
			var tg_rate_low: float = clampf(0.62 + 3.15 * d_perm_tg + 0.14 * float(role_sup_tg), 0.88, 1.85)
			var tg_rate_high: float = clampf(0.36 + 1.45 * d_perm_tg + 0.26 * float(mini(5, c_sup_tg)), 0.62, 1.68)
			wait_t = maxf(wait_t, low_tg_gap / tg_rate_low + high_tg_gap / tg_rate_high)

	if req.has("minAuthority"):
		var a_gap: int = int(req["minAuthority"]) - int(tracks.get("authority", 0))
		if a_gap > 0:
			wait_t = maxf(wait_t, float(a_gap) / 1.45)

	if req.has("minChaos"):
		var c_gap: int = int(req["minChaos"]) - int(tracks.get("chaos", 0))
		if c_gap > 0:
			wait_t = maxf(wait_t, float(c_gap) / 2.35)

	if req.has("minRoute"):
		var r_gap: int = int(req["minRoute"]) - int(tracks.get("route", 0))
		if r_gap > 0:
			wait_t = maxf(wait_t, float(r_gap) / 2.00)

	if req.has("minOwnLitNodes"):
		var cur_own_lit: int = 1 if for_setup else engine._count_player_own_lit_nodes(engine.state, String(player.get("id", "p2")))
		var lit_gap: int = int(req["minOwnLitNodes"]) - cur_own_lit
		if lit_gap > 0:
			wait_t = maxf(wait_t, float(lit_gap) / 1.35)

	if req.has("minBond"):
		var imm_b: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var is_sac: bool = int(imm_b.get("bondLose", 0)) > 0
		var b_gap: int = int(req["minBond"]) - int(player.get("bond", 25))
		if not is_sac and b_gap > 0:
			var h_bg: int = 0
			if has_fast_pool:
				h_bg = int(ctx.get("hand_bond_gain_sum", 0)) - (int(imm_b.get("bondGain", 0)) if in_pool_self else 0)
			else:
				for hid_b in hand_pool:
					if String(hid_b) == cid_self:
						continue
					var hcb: Dictionary = engine._cards_by_id.get(String(hid_b), {})
					var imm_hb: Dictionary = hcb.get("immediateEffect", {}) if typeof(hcb.get("immediateEffect")) == TYPE_DICTIONARY else {}
					h_bg += int(imm_hb.get("bondGain", 0))
			wait_t = maxf(wait_t, maxf(0.25, float(b_gap) - 0.75 * float(maxi(0, h_bg))) / 6.50)

	if req.has("minSanity"):
		var eff_san_now: int = int(player.get("sanity", 70))
		if for_setup and (player.get("roleIds", []) as Array).is_empty() and bool(engine.state.get("dualRoleMode", false)):
			eff_san_now = mini(eff_san_now, 60)
		var s_gap: int = int(req["minSanity"]) - eff_san_now
		if s_gap > 0:
			wait_t = maxf(wait_t, float(s_gap) / 5.40)

	if req.has("maxSanity"):
		var s_over: int = int(player.get("sanity", 70)) - int(req["maxSanity"])
		if s_over > 0:
			var has_san_burn: bool = (player.get("roleIds", []) as Array).has("R03")
			wait_t = maxf(wait_t, float(s_over) / (11.0 if has_san_burn else 5.5))

	if req.has("minPersonRelations"):
		var rel_gap: int = int(req["minPersonRelations"]) - _count_person_relations(engine, String(player.get("id", "p2")))
		if rel_gap > 0:
			wait_t = maxf(wait_t, float(rel_gap) / 0.85)

	if req.has("minResource") and typeof(req["minResource"]) == TYPE_DICTIONARY:
		var mr: Dictionary = req["minResource"]
		var rk_m: String = String(mr.get("resource", "hazard"))
		var rs_gap: int = int(mr.get("count", 1)) - int((player.get("resources", {}) as Dictionary).get(rk_m, 0))
		if rs_gap > 0:
			wait_t = maxf(wait_t, float(rs_gap) / 1.8)

	var _unused_n: float = n_rem
	if _unused_n < -99.0:
		return 0.0
	return wait_t


func _estimate_blue_action_fuel_rate(engine: WhiteRoomEngine, player: Dictionary, card_id: String, ba: Dictionary) -> float:
	var rsp: Dictionary = ba.get("resourcesSpend", {}) if typeof(ba.get("resourcesSpend")) == TYPE_DICTIONARY else {}
	var p_attrs: Dictionary = player.get("attributes", {})
	if int(rsp.get("opp", 0)) > 0:
		var other_in_opp: int = 0
		for bid_o in player.get("inPlayBlues", []):
			var bso: String = String(bid_o)
			if bso != card_id and (_card_blue_spends_opp(engine._cards_by_id.get(bso, {})) or OPP_BLUE_CARD_IDS.has(bso)):
				other_in_opp += 1
		var cur_free: int = int(p_attrs.get("freedom", 0))
		var auton_lim: int = engine._get_player_autonomy_limit_dict(player)
		if cur_free >= auton_lim + other_in_opp + 1:
			return 0.98
		elif cur_free >= other_in_opp + 1:
			return 0.93
		return 0.80
	if int(rsp.get("clue", 0)) > 0:
		return 0.95 if int(p_attrs.get("perception", 0)) >= int(rsp["clue"]) else 0.82
	if int(rsp.get("psy", 0)) > 0:
		return 0.95 if int(p_attrs.get("compute", 0)) >= int(rsp["psy"]) else 0.82
	if int(rsp.get("hazard", 0)) > 0:
		return 0.94 if int(p_attrs.get("scheme", 0)) >= int(rsp["hazard"]) else 0.78
	if int(ba.get("sanitySpend", 0)) > 0:
		return 0.95 if int(player.get("sanity", 70)) >= 36 else 0.76
	return 0.96


func _can_blue_fire_on_entry_today(player: Dictionary, card: Dictionary, ba: Dictionary) -> float:
	if bool(player.get("passedToday", false)):
		return 0.0
	var cur_san: int = int(player.get("sanity", 70))
	var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
	var imm_rg: Dictionary = imm.get("resourcesGain", {}) if typeof(imm.get("resourcesGain")) == TYPE_DICTIONARY else {}
	var after_san: int = cur_san + int(imm.get("sanityGain", 0)) - int(imm.get("sanitySpend", 0))
	if after_san <= int(ba.get("sanitySpend", 0)):
		return 0.0
	if int(ba.get("spendSelfTokens", 0)) > int(imm.get("addSelfTokens", 0)):
		return 0.35
	var rsp: Dictionary = ba.get("resourcesSpend", {}) if typeof(ba.get("resourcesSpend")) == TYPE_DICTIONARY else {}
	var p_res: Dictionary = player.get("resources", {})
	for rk in rsp.keys():
		var rks: String = String(rk)
		var avail: int = int(p_res.get(rks, 0)) + int(imm_rg.get(rks, 0))
		if avail < int(rsp[rk]):
			return 0.0
	return 0.98


func _estimate_card_intrinsic_vp_gain(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card: Dictionary, ctx: Dictionary, n_active_override: float = -1.0) -> float:
	var n_rem: float = float(ctx["n_rem"])
	var n_act: float = n_rem if n_active_override < 0.0 else n_active_override
	var sub_ctx: Dictionary = ctx
	if absf(n_act - n_rem) > 0.15:
		sub_ctx = ctx.duplicate()
		sub_ctx["n_rem"] = n_act
		sub_ctx["future_lambda"] = _future_avg_lambda(n_act)

	var val: float = 0.0
	var cid: String = String(card.get("id", ""))

	if card.has("immediateEffect") and typeof(card["immediateEffect"]) == TYPE_DICTIONARY:
		val += _score_effect_vp(engine, player, opp_pub, card["immediateEffect"], sub_ctx, cid, true)

	if card.has("passive") and typeof(card["passive"]) == TYPE_DICTIONARY and n_act > 0.05:
		val += _score_passive_vp(engine, player, card["passive"], sub_ctx, true, card)

	var ba_total: float = 0.0
	if card.has("blueAction") and typeof(card["blueAction"]) == TYPE_DICTIONARY:
		var ba: Dictionary = card["blueAction"]
		var once_v: float = maxf(0.0, _score_effect_vp(engine, player, opp_pub, ba, sub_ctx, cid, true))
		var fuel_r: float = _estimate_blue_action_fuel_rate(engine, player, cid, ba)
		var is_delayed_entry: bool = (n_rem - n_act) > 0.12 or String(engine.get_phase()).begins_with("setup_")
		var entry_day_use: float = (0.92 * fuel_r) if is_delayed_entry else _can_blue_fire_on_entry_today(player, card, ba)
		var uses: float = entry_day_use if n_act <= 0.05 else (entry_day_use + n_act * fuel_r)
		ba_total = once_v * uses

	var end_vp: float = 0.0
	if card.has("vp") and typeof(card["vp"]) == TYPE_DICTIONARY:
		end_vp = _estimate_endgame_card_vp(engine, player, card, ctx, false, n_act)
		var vp_d: Dictionary = card["vp"]
		if int(vp_d.get("perBond", 0)) > 0 and ba_total > 0.0:
			var max_bond_cap: float = float(vp_d.get("fixed", 0)) + (100.0 / float(vp_d["perBond"])) * float(vp_d.get("multiplier", 1)) + 0.45
			if end_vp + ba_total > max_bond_cap:
				ba_total = maxf(0.0, max_bond_cap - end_vp)

	return val + ba_total + end_vp


func _estimate_endgame_card_vp(engine: WhiteRoomEngine, player: Dictionary, card: Dictionary, ctx: Dictionary, already_in_play: bool = false, n_active_override: float = -1.0) -> float:
	var vp: Dictionary = card.get("vp", {})
	if vp.is_empty():
		return 0.0
	var n_rem: float = float(ctx["n_rem"])
	var n_act: float = n_rem if n_active_override < 0.0 else n_active_override
	var pid: String = String(player.get("id", "p2"))
	var tags: Dictionary = ctx["tags"]
	var mult: float = float(vp.get("multiplier", 1))
	var total: float = float(vp.get("fixed", 0))
	var cid: String = String(card.get("id", ""))
	var pool_st: Dictionary = _get_enabled_pool_stats(engine)
	var has_fast_pool: bool = ctx.has("hand_perm_tags")
	var hand_pool: Array = [] if has_fast_pool else ((player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array))
	var in_pool_self: bool = has_fast_pool and (not already_in_play) and int((ctx["hand_pool_set"] as Dictionary).get(cid, 0)) > 0
	var req: Dictionary = card.get("requirements", {}) if typeof(card.get("requirements")) == TYPE_DICTIONARY else {}
	var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}

	var pre_role_vp: bool = (player.get("roleIds", []) as Array).is_empty()
	if vp.has("perTag") and typeof(vp["perTag"]) == TYPE_DICTIONARY:
		var pt: Dictionary = vp["perTag"]
		var tg_k: String = String(pt.get("tag", ""))
		var per_n: float = maxf(1.0, float(pt.get("per", 1)))
		var cur_cnt: float = float(tags.get(tg_k, 0))
		var self_add: float = 0.0
		if not already_in_play and String(card.get("type", "")) != "red":
			for raw_st in card.get("tags", []):
				if String(raw_st) == tg_k:
					self_add += 1.0
		var hand_match: float = 0.0
		if has_fast_pool:
			hand_match = maxf(0.0, float(int((ctx["hand_perm_tags"] as Dictionary).get(tg_k, 0))) - (self_add if (in_pool_self and self_add > 0.5) else 0.0))
		else:
			for raw_h in hand_pool:
				var hc: Dictionary = engine._cards_by_id.get(String(raw_h), {})
				if String(raw_h) != cid and String(hc.get("type", "")) != "red":
					for raw_ht in hc.get("tags", []):
						if String(raw_ht) == tg_k:
							hand_match += 1.0
		var est_cnt: float = cur_cnt + self_add
		if n_rem > 0.05:
			var d_perm: float = float((pool_st["perm_tag_ratio"] as Dictionary).get(tg_k, 0.18))
			var c_commit: float = cur_cnt + 0.85 * hand_match
			var k_req_t: float = 0.0
			if tg_k == "truth" and req.has("minTruth"):
				k_req_t = float(req["minTruth"])
			elif req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY and String((req["minTag"] as Dictionary).get("tag", "")) == tg_k:
				k_req_t = float((req["minTag"] as Dictionary).get("count", 0))
			if pre_role_vp and k_req_t >= 5.0 and tg_k != "truth":
				var r_tag_pre: float = (0.50 + 1.75 * d_perm) + minf(0.75, 0.18 * c_commit)
				est_cnt = cur_cnt + self_add + 0.72 * hand_match + r_tag_pre * n_rem
			else:
				var r_tag: float = (0.95 + 2.20 * d_perm) + minf(0.95, 0.16 * c_commit)
				var floor_by_req: float = (k_req_t + self_add + 0.65 * n_act) if (not already_in_play and k_req_t > 0.0) else 0.0
				est_cnt = maxf(floor_by_req, cur_cnt + self_add + 0.80 * hand_match + r_tag * n_rem)
		var pts: float = floor(est_cnt / per_n) * mult if n_rem <= 0.05 else (est_cnt / per_n) * mult
		total += pts

	if vp.has("perBond") and int(vp["perBond"]) > 0:
		var div_b: float = float(vp["perBond"])
		var cur_b: float = float(player.get("bond", 25))
		var est_b: float = cur_b
		if n_rem > 0.05:
			var self_b: float = 0.0 if already_in_play else float(imm.get("bondGain", 0))
			var req_b: float = float(req.get("minBond", 0)) if not already_in_play else 0.0
			var b_commit: float = float(tags.get("bond", 0))
			if has_fast_pool:
				var self_bc: float = 0.75 if (in_pool_self and (int(imm.get("bondGain", 0)) > 0 or (card.get("tags", []) as Array).has("bond"))) else 0.0
				b_commit += maxf(0.0, float(ctx.get("hand_bond_commit", 0.0)) - self_bc)
			else:
				for raw_hb in hand_pool:
					var hcb: Dictionary = engine._cards_by_id.get(String(raw_hb), {})
					var imm_hb: Dictionary = hcb.get("immediateEffect", {}) if typeof(hcb.get("immediateEffect")) == TYPE_DICTIONARY else {}
					if String(raw_hb) != cid and (int(imm_hb.get("bondGain", 0)) > 0 or (hcb.get("tags", []) as Array).has("bond")):
						b_commit += 0.75
			var r02_b_flow: float = 6.2 * n_rem if (player.get("roleIds", []) as Array).has("R02") else 0.0
			est_b = clampf(maxf(cur_b, req_b) + self_b + 2.2 * n_rem + r02_b_flow + minf(28.0, 4.2 * b_commit), maxf(28.0, req_b + self_b), 98.0)
			var net_cud_sur: float = maxf(0.0, (15.0 / div_b) * mult - 1.85)
			if net_cud_sur > 0.0 and est_b < 96.0:
				var exp_cuds: float = minf((100.0 - est_b) / 15.0, 1.55 if b_commit >= 1.5 else 0.75)
				total += net_cud_sur * exp_cuds
		total += (floor(est_b / div_b) if n_rem <= 0.05 else (est_b / div_b)) * mult

	if vp.has("perSanity") and int(vp["perSanity"]) > 0:
		var div_s: float = float(vp["perSanity"])
		var cur_s: float = float(player.get("sanity", 70))
		var est_s: float = cur_s
		if n_rem > 0.05:
			var self_s: float = 0.0 if already_in_play else float(imm.get("sanityGain", 0))
			var req_s: float = float(req.get("minSanity", 0)) if not already_in_play else 0.0
			est_s = clampf(maxf(cur_s, req_s) + self_s + 2.6 * n_act, 55.0, 96.0)
		total += (floor(est_s / div_s) if n_rem <= 0.05 else (est_s / div_s)) * mult

	if vp.has("perSettledEvent") and int(vp["perSettledEvent"]) > 0:
		var div_e: float = float(vp["perSettledEvent"])
		var self_e: float = 0.0 if already_in_play else (1.0 if String(card.get("type", "")) == "red" else 0.0)
		var cur_e: float = float((player.get("settledEvents", []) as Array).size()) + self_e
		var hand_red: float = 0.0
		if has_fast_pool:
			hand_red = maxf(0.0, float(int(ctx.get("hand_red_cnt", 0))) - (1.0 if (in_pool_self and self_e > 0.5) else 0.0))
		else:
			for raw_hr in hand_pool:
				if String(raw_hr) != cid and String((engine._cards_by_id.get(String(raw_hr), {}) as Dictionary).get("type", "")) == "red":
					hand_red += 1.0
		var r_ev: float = (0.92 if (pre_role_vp and int(req.get("minChaos", 0)) >= 7) else (1.15 + 3.80 * float(pool_st["red_ratio"]))) + minf(0.80, 0.12 * (cur_e + hand_red))
		var est_e: float = cur_e if n_rem <= 0.05 else (cur_e + 0.80 * hand_red + r_ev * n_rem)
		total += (floor(est_e / div_e) if n_rem <= 0.05 else (est_e / div_e)) * mult

	if vp.has("perAllAutonomySeats") and int(vp["perAllAutonomySeats"]) > 0:
		var div_a: float = float(vp["perAllAutonomySeats"])
		var all_s: float = 0.0
		var pans_a: Dictionary = engine.state.get("autonomyPanels", {})
		for pk in pans_a.keys():
			all_s += float(((pans_a[pk] as Dictionary).get("seats", []) as Array).size())
		var self_seat: float = 0.0 if already_in_play else (1.0 if imm.has("freeRelationCategory") else 0.0)
		var r_seats: float = 0.82 if String(engine.state.get("mode", "solo")) == "solo" else 1.45
		var est_a: float = all_s if n_rem <= 0.05 else (all_s + self_seat + n_rem * r_seats)
		total += (floor(est_a / div_a) if n_rem <= 0.05 else (est_a / div_a)) * mult

	if vp.has("perOwnAutonomySeats") and int(vp["perOwnAutonomySeats"]) > 0:
		var div_o: float = float(vp["perOwnAutonomySeats"])
		var own_s: float = float(_count_own_total_seats(engine, pid))
		var self_o: float = 0.0 if already_in_play else (1.0 if imm.has("freeRelationCategory") else 0.0)
		var est_o: float = own_s if n_rem <= 0.05 else (own_s + self_o + n_rem * 0.62)
		total += (floor(est_o / div_o) if n_rem <= 0.05 else (est_o / div_o)) * mult

	if vp.has("perSelfToken") and int(vp["perSelfToken"]) > 0:
		var div_t: float = float(vp["perSelfToken"])
		if already_in_play:
			var cur_tok: float = float((player.get("cardTokens", {}) as Dictionary).get(cid, 0))
			total += (floor(cur_tok / div_t) if n_rem <= 0.05 else (cur_tok / div_t)) * mult
		else:
			# 自身进场标记与主动叠标均已在 immediateEffect 与 blueAction 计入，此处仅补外部物品牌注标期望
			var ext_tok: float = (0.36 * n_act) if (n_rem > 0.05 and bool(card.get("hasItemTokens", false))) else 0.0
			total += (ext_tok / div_t) * mult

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

	for tk in WhiteRoomEngine.ALL_TAG_KEYS:
		out[tk] = 0.0
	out["settled_event"] = 0.0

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

	var unlock_acc: Dictionary = {}
	for tk_u in WhiteRoomEngine.ALL_TAG_KEYS:
		unlock_acc[tk_u] = 0.0
	unlock_acc["settled_event"] = 0.0

	var pool: Array = (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array)
	for raw_hc in pool:
		var hdef: Dictionary = engine._cards_by_id.get(String(raw_hc), {})
		if hdef.is_empty():
			continue
		var eff_c: float = float(engine._get_effective_card_cost(player, hdef))
		var h_tags: Array = hdef.get("tags", [])
		var cost_vp: float = eff_c * lam * (0.74 if (h_tags.has("psy") or h_tags.has("trust")) else 0.92)
		var est_gain: float = float(hdef.get("cost", 8)) * 0.25 + (3.6 if hdef.has("vp") else 1.4) + (2.4 if (hdef.has("passive") or hdef.has("blueAction")) else 0.0)
		var pi_c: float = clampf(est_gain - cost_vp + 1.4, 0.6, 6.8)

		var req: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
		if int(req.get("minTruth", 0)) > int(tags.get("truth", 0)) and n_rem > 0.15:
			var k_tr: int = int(req["minTruth"]) - int(tags.get("truth", 0))
			if k_tr <= 7:
				unlock_acc["truth"] = float(unlock_acc["truth"]) + (pow(0.74, float(k_tr - 1)) / float(k_tr)) * pi_c

		if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY and n_rem > 0.15:
			var mt: Dictionary = req["minTag"]
			var req_tg: String = String(mt.get("tag", ""))
			var k_tg: int = int(mt.get("count", 1)) - int(tags.get(req_tg, 0))
			if not req_tg.is_empty() and k_tg >= 1 and k_tg <= 7:
				unlock_acc[req_tg] = float(unlock_acc.get(req_tg, 0.0)) + (pow(0.74, float(k_tg - 1)) / float(k_tg)) * pi_c

		if hdef.has("vp") and typeof(hdef["vp"]) == TYPE_DICTIONARY and n_rem >= 0.8:
			var hvp: Dictionary = hdef["vp"]
			if hvp.has("perTag") and typeof(hvp["perTag"]) == TYPE_DICTIONARY:
				var hpt: Dictionary = hvp["perTag"]
				var htg: String = String(hpt.get("tag", ""))
				var hper: float = maxf(1.0, float(hpt.get("per", 2)))
				if not htg.is_empty():
					unlock_acc[htg] = float(unlock_acc.get(htg, 0.0)) + 0.58 * (float(hvp.get("multiplier", 1)) / hper)
			if int(hvp.get("perSettledEvent", 0)) > 0:
				unlock_acc["settled_event"] = float(unlock_acc["settled_event"]) + 0.52 * (float(hvp.get("multiplier", 1)) / maxf(1.0, float(hvp["perSettledEvent"])))

	for tk_cap in unlock_acc.keys():
		var raw_u: float = float(unlock_acc[tk_cap])
		if raw_u > 0.001:
			out[tk_cap] = float(out.get(tk_cap, 0.0)) + 3.4 * (1.0 - exp(-raw_u / 3.4))

	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_truth"):
		var tr_target_ms: int = int(engine._milestones_by_id.get("ms_truth", {}).get("targetValue", 7))
		var tr_now: int = int(tags.get("truth", 0))
		if tr_now < tr_target_ms and tr_now >= tr_target_ms - 3:
			var k_ms: int = tr_target_ms - tr_now
			var ms_net: float = maxf(0.8, 6.0 - 8.0 * lam + (1.2 if claimed_cnt == 2 else 0.4))
			out["truth"] = float(out["truth"]) + (pow(0.78, float(k_ms - 1)) / float(k_ms)) * ms_net

	if _is_award_funded(engine, "aw_truth"):
		var d_tr: int = int(tags.get("truth", 0)) - int(opp_tags.get("truth", 0))
		out["truth"] = float(out["truth"]) + _award_unit_marginal_vp(d_tr, n_rem)
	if _is_award_funded(engine, "aw_bond"):
		var d_bd: int = int(tags.get("bond", 0)) - int(opp_tags.get("bond", 0))
		out["bond"] = float(out["bond"]) + _award_unit_marginal_vp(d_bd, n_rem)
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

	return out


func _award_unit_marginal_vp(diff_now: int, n_rem: float) -> float:
	if n_rem <= 0.08:
		if diff_now == -1 or diff_now == 0:
			return 4.0
		return 0.0
	if diff_now == -1 or diff_now == 0:
		return 2.45 if n_rem <= 1.8 else 1.75
	if diff_now == -2 or diff_now == 1:
		return 1.45 if n_rem <= 2.4 else 1.15
	if absi(diff_now) <= 3:
		return 0.65
	return 0.18


func _score_on_play_triggers_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card: Dictionary, ctx: Dictionary) -> float:
	var c_id: String = String(card.get("id", ""))
	var c_tags: Array = card.get("tags", [])
	var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
	var adv_ch: bool = int(imm.get("advanceChaos", 0)) > 0
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var gain_vp: float = 0.0

	var p_entries: Array = ctx["passive_entries"] if ctx.has("passive_entries") else engine._get_player_passive_entries(player)
	for entry in p_entries:
		var pas: Dictionary = entry["passive"]
		var src_cid: String = String(entry["sourceCardId"])
		if (c_tags.has("scheme") or adv_ch) and int(pas.get("onSchemeOrAdvanceChaosGainHazard", 0)) > 0:
			gain_vp += float(pas["onSchemeOrAdvanceChaosGainHazard"]) * _unit_resource_vp(engine, player, "hazard", ctx, true)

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
					gain_vp += float(rw.get("clue", 0)) * _unit_resource_vp(engine, player, "clue", ctx, true)
					gain_vp += float(rw.get("trust", 0)) * _unit_resource_vp(engine, player, "trust", ctx, true)
					gain_vp += float(rw.get("psy", 0)) * _unit_resource_vp(engine, player, "psy", ctx, true)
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
	var p_attrs: Dictionary = player.get("attributes", {})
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
			val -= 7.2
		elif after_s < 14:
			val -= float(sp_s) * maxf(0.26, w_san * 1.65)
		else:
			val -= float(sp_s) * w_san
		if has_r03 and after_s > 0:
			val += 3.0 * lam

	if eff.has("bondGain"):
		var real_bg: int = mini(100 - cur_bond, int(eff["bondGain"]))
		val += float(real_bg) * w_bond

	if eff.has("bondLose"):
		var raw_bl: int = int(eff.get("bondLose", 0))
		val -= _compute_bond_drop_loss_vp(engine, player, opp_pub, raw_bl, ctx)

	if eff.has("attributes") and typeof(eff["attributes"]) == TYPE_DICTIONARY:
		var at: Dictionary = eff["attributes"]
		var aw_attr_m: float = _award_unit_marginal_vp(
			engine._get_milestone_metric_value(engine.state, player, "algebraic_attributes") - engine._get_milestone_metric_value(engine.state, opp_pub, "algebraic_attributes"),
			n_rem
		) if (_is_award_funded(engine, "aw_attrs") and not opp_pub.is_empty()) else 0.0
		for ak in at.keys():
			var aks: String = String(ak)
			var dv_int: int = int(round(float(at[ak])))
			var cur_lvl: int = int(p_attrs.get(aks, 0))
			var delta_sta_per_night: float = _integrate_attribute_nightly_sta(engine, player, aks, cur_lvl, dv_int, ctx)
			val += delta_sta_per_night * n_rem * f_lam + float(dv_int) * aw_attr_m

	if eff.has("resourcesGain") and typeof(eff["resourcesGain"]) == TYPE_DICTIONARY:
		var rg: Dictionary = eff["resourcesGain"]
		for rk in rg.keys():
			var rks_g: String = String(rk)
			var amt_g: float = float(rg[rk])
			if rks_g == "opp":
				val += _score_opp_gain_vp(engine, player, int(round(amt_g)), ctx)
			elif rks_g == "clue" or rks_g == "hazard":
				val += _score_sub_resource_gain_vp(engine, player, rks_g, amt_g, ctx)
			else:
				val += amt_g * _unit_resource_vp(engine, player, rks_g, ctx, true)

	if eff.has("resourcesSpend") and typeof(eff["resourcesSpend"]) == TYPE_DICTIONARY:
		var rsp: Dictionary = eff["resourcesSpend"]
		for rk2 in rsp.keys():
			var rks2: String = String(rk2)
			if rks2 == "opp" and not self_cid.is_empty() and prospective:
				# 蓝牌主动消耗机会的动态边际成本：与自由供给 vs（自主上限 + 其余在场花机会蓝牌数）严格双向耦合
				var other_in_opp: int = 0
				for bid_o in player.get("inPlayBlues", []):
					var bso: String = String(bid_o)
					if bso != self_cid and (_card_blue_spends_opp(engine._cards_by_id.get(bso, {})) or OPP_BLUE_CARD_IDS.has(bso)):
						other_in_opp += 1
				var demand_before: int = engine._get_player_autonomy_limit_dict(player) + other_in_opp
				var cur_free_o: int = int(p_attrs.get("freedom", 0))
				var opp_unit_cost_vp: float = 0.0
				if cur_free_o >= demand_before + 1:
					opp_unit_cost_vp = maxf(0.18 * f_lam, minf(0.45 * f_lam, float(mini(100 - cur_san, 3)) * w_san))
				elif cur_free_o > other_in_opp:
					var panel_disp_sta: float = 1.42 if n_rem >= 2.2 else 1.82
					opp_unit_cost_vp = panel_disp_sta * f_lam
				else:
					var scarce_opp_sta: float = 1.62 if n_rem >= 2.5 else 2.18
					opp_unit_cost_vp = scarce_opp_sta * f_lam
				val -= float(rsp[rk2]) * opp_unit_cost_vp
			elif rks2 == "clue" or rks2 == "hazard":
				val -= _score_sub_resource_spend_vp(engine, player, rks2, float(rsp[rk2]), ctx)
			else:
				val -= float(rsp[rk2]) * _unit_resource_vp(engine, player, rks2, ctx, false)

	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		var sg: Dictionary = eff["scaledGain"]
		var factor: float = 0.0
		if sg.has("perTag"):
			factor = float((ctx["tags"] as Dictionary).get(String(sg["perTag"]), 0))
		elif sg.has("perAllSpendResource"):
			var sp_r: String = String(sg["perAllSpendResource"])
			factor = float(p_res.get(sp_r, 0))
			val -= factor * _unit_resource_vp(engine, player, sp_r, ctx, false)
		elif bool(sg.get("perSettledEvent", false)):
			factor = float((player.get("settledEvents", []) as Array).size())
		elif bool(sg.get("perOwnLitNodes", false)):
			factor = float(engine._count_player_own_lit_nodes(engine.state, String(player.get("id", "p2"))))
		elif bool(sg.get("perAllAutonomySeats", false)):
			factor = float(engine._count_all_autonomy_seats(engine.state))
		elif bool(sg.get("perOwnAutonomySeats", false)):
			factor = float(engine._count_player_own_autonomy_seats(engine.state, String(player.get("id", "p2"))))
		if sg.has("maxFactor"):
			factor = minf(factor, float(sg["maxFactor"]))
		if sg.has("attribute"):
			var ak_sg: String = String(sg["attribute"])
			var dv_sg: int = int(round(factor * float(sg.get("amount", 0))))
			if dv_sg > 0:
				var cur_lvl_sg: int = int(p_attrs.get(ak_sg, 0))
				val += _integrate_attribute_nightly_sta(engine, player, ak_sg, cur_lvl_sg, dv_sg, ctx) * n_rem * f_lam
		else:
			var t_res: String = String(sg.get("resource", "stamina"))
			var total_g: float = factor * float(sg.get("amount", 0))
			if t_res == "sanity":
				val += total_g * w_san
			elif t_res == "bond":
				val += total_g * w_bond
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
		var unit_keep: float = (2.25 * lam * 0.78) if (b_rk == "hazard" and int(tracks.get("chaos", 0)) < c_max) else (0.55 * lam)
		if avail_u >= b_min:
			var use_u: int = mini(b_max, avail_u)
			var bg_vp: float = float(use_u) * (sta_per * lam - unit_keep)
			if bonus_at > 0 and use_u >= bonus_at:
				bg_vp += s_draw * lam
			elif bonus_at > 0 and use_u == bonus_at - 1 and n_rem >= 1.4 and int(p_res.get("stamina", 0)) >= 14 and not prospective:
				bg_vp -= 0.72
			val += bg_vp
		elif prospective and n_rem >= 1.6:
			var sch_attr: float = float(p_attrs.get("scheme", 0))
			var est_u: float = clampf(float(avail_u) + sch_attr * 1.25 + 1.5, 0.0, float(b_max))
			if est_u >= float(b_min) * 0.85:
				val += maxf(0.48, est_u * (sta_per * f_lam - 0.36) + (0.68 * s_draw * lam if bonus_at > 0 else 0.0))

	if eff.has("advanceAuthority"):
		var pace_term_a: float = _compute_single_track_pace_vp(engine, player, opp_pub, ctx)
		var adv_a: int = int(eff["advanceAuthority"])
		var cur_a: int = int(tracks.get("authority", 0))
		var real_a: int = mini(adv_a, maxi(0, a_max - cur_a))
		val += float(real_a) * (1.0 + n_rem * f_lam + pace_term_a)
		if real_a > 0 and ((cur_a < 3 and cur_a + real_a >= 3) or (cur_a < 6 and cur_a + real_a >= 6)) and int(tracks.get("route", 0)) < r_max:
			val += 0.48

	if eff.has("advanceChaos"):
		var pace_term_c: float = _compute_single_track_pace_vp(engine, player, opp_pub, ctx)
		var adv_c: int = int(eff["advanceChaos"])
		var cur_c: int = int(tracks.get("chaos", 0))
		var claimed_ch: Array = engine.state.get("claimedChaosSteps", [])
		for step_i in range(1, adv_c + 1):
			var nc: int = cur_c + step_i
			if nc <= c_max:
				val += 1.0 + n_rem * f_lam + pace_term_c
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
		var mult_k: float = 1.32 + 0.16 * float(maxi(0, look_k - 2))
		val += mult_k * s_draw * lam

	if eff.has("drawThenDiscard"):
		var d_cnt: int = int(eff["drawThenDiscard"])
		var worst_v: float = _worst_hand_card_keep_vp(engine, player, opp_pub, ctx)
		var loot_one: float = maxf(0.16 * s_draw * lam, 1.12 * s_draw * lam - worst_v)
		val += float(d_cnt) * loot_one

	if eff.has("salvageFromDiscard"):
		val += _compute_salvage_expected_vp(engine, player, opp_pub, int(eff["salvageFromDiscard"]), ctx, ctx["public_discard"])

	if int(eff.get("peekTopBuyCount", 0)) > 0 or bool(eff.get("peekTopBuyOrDiscard", false)):
		var p_cnt: int = maxi(1, int(eff.get("peekTopBuyCount", 1)))
		if int(p_res.get("stamina", 0)) >= 3 or prospective:
			val += float(p_cnt) * maxf(0.20, 0.62 * maxf(0.0, s_draw - 3.0) * lam + 0.18)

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
		val += float(eff["addAnyItemTokens"]) * maxf(0.55, 0.55 * s_draw * lam)

	if eff.has("spendSelfTokens"):
		var sp_t: float = float(eff["spendSelfTokens"])
		if self_cid == "C36":
			val -= sp_t * 0.26 * s_draw * lam
		else:
			val -= sp_t * 3.0 * lam * 0.82

	if eff.has("extraAutonomyLimit"):
		val += float(eff["extraAutonomyLimit"]) * maxf(0.45, n_rem * 2.22 * f_lam)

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
			var br_bl: int = int(br_eff.get("bondLose", 0))
			if not prospective and _is_bond_sacrifice_forbidden(engine, player, opp_pub, br_bl, ctx):
				continue
			var b_v: float = _score_effect_vp(engine, player, opp_pub, br_eff, ctx, self_cid, prospective)
			if b_v > best_br:
				best_br = b_v
				found_br = true
		if found_br:
			val += best_br

	return val


func _score_passive_vp(engine: WhiteRoomEngine, player: Dictionary, pas: Dictionary, ctx: Dictionary, include_hand: bool, host_card: Dictionary = {}) -> float:
	if pas.is_empty():
		return 0.0
	var n_rem: float = float(ctx["n_rem"])
	if n_rem <= 0.05:
		return 0.0
	var host_cid: String = String(host_card.get("id", ""))
	var pid_m: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = ""
	if host_cid != "" and pid_m != "":
		mkey = "pas:%s:%s:%s:%.2f" % [pid_m, host_cid, "1" if include_hand else "0", n_rem]
		if memo.has(mkey):
			return float(memo[mkey])

	var lam: float = float(ctx["lambda"])
	var f_lam: float = float(ctx["future_lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var raw_hand: Array = player.get("hand", [])
	var hand_ids: Array = raw_hand if not raw_hand.is_empty() else (player.get("draftedCards", []) as Array)
	var p_res: Dictionary = player.get("resources", {})
	var p_attrs: Dictionary = player.get("attributes", {})
	var host_imm: Dictionary = host_card.get("immediateEffect", {}) if typeof(host_card.get("immediateEffect")) == TYPE_DICTIONARY else {}
	var host_rg: Dictionary = host_imm.get("resourcesGain", {}) if typeof(host_imm.get("resourcesGain")) == TYPE_DICTIONARY else {}
	var val: float = 0.0

	if pas.has("globalCardDiscount"):
		var gd: float = float(pas["globalCardDiscount"])
		var future_cards: float = n_rem * 2.72 + (float(mini(5, hand_ids.size())) * 0.62 if include_hand else 0.0)
		val += gd * future_cards * f_lam

	if pas.has("psyRateBonus"):
		var pr_b: float = float(pas["psyRateBonus"])
		var self_psy: float = float(host_rg.get("psy", 0))
		var stock_p: float = float(p_res.get("psy", 0)) + self_psy
		var comp_flow: float = maxf(float(p_attrs.get("compute", 0)) + 0.45, 1.65)
		val += pr_b * (minf(7.0, stock_p) * lam * 0.85 + n_rem * comp_flow * f_lam * 0.85)

	if pas.has("trustRateBonus"):
		var tr_b: float = float(pas["trustRateBonus"])
		var self_tr: float = float(host_rg.get("trust", 0))
		var stock_t: float = float(p_res.get("trust", 0)) + self_tr
		var chm_flow: float = maxf(float(p_attrs.get("charm", 0)) + 0.35, 1.15)
		val += tr_b * (minf(7.0, stock_t) * lam * 0.86 + n_rem * chm_flow * f_lam * 0.86)

	if pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
		var union_tags: Array = []
		var avg_amt: float = 2.0
		var td: Dictionary = pas.get("tagDiscounts", {})
		for tk in td.keys():
			avg_amt = maxf(avg_amt, float(td[tk]))
			if not union_tags.has(String(tk)):
				union_tags.append(String(tk))
		for atd in pas.get("anyTagDiscounts", []):
			var ad: Dictionary = atd
			avg_amt = maxf(avg_amt, float(ad.get("amount", 2)))
			for dt in ad.get("tags", []):
				if not union_tags.has(String(dt)):
					union_tags.append(String(dt))
		var hand_hits: int = 0
		if include_hand:
			for hid in hand_ids:
				if String(hid) == host_cid:
					continue
				var h_tgs: Array = (engine._cards_by_id.get(String(hid), {}) as Dictionary).get("tags", [])
				for ut in union_tags:
					if h_tgs.has(ut):
						hand_hits += 1
						break
		var pool_ratio: float = _get_pool_tag_union_ratio(engine, union_tags)
		var future_hits_per_night: float = clampf(2.72 * pool_ratio, 0.48, 1.52)
		var hand_w: float = 0.78 if (raw_hand.is_empty() and hand_ids.size() > 0) else 0.84
		var disc_scale: float = float(ctx.get("setup_role_disc_scale", 1.0)) if host_cid.begins_with("R") else 1.0
		val += (float(hand_hits) * hand_w * lam + n_rem * future_hits_per_night * f_lam) * avg_amt * disc_scale

	if pas.has("discardStaminaBonus"):
		var db: float = float(pas["discardStaminaBonus"])
		val += db * (n_rem * 2.38 * f_lam + float(maxi(0, hand_ids.size() - 3)) * 0.55 * lam)

	if pas.has("autonomyCursorBonus"):
		val += float(pas["autonomyCursorBonus"]) * n_rem * 2.85 * f_lam

	if pas.has("onLightMapNode"):
		var rem_r: int = maxi(0, int(engine._balance.get("routeMax", 12)) - int((engine.state.get("tracks", {}) as Dictionary).get("route", 0)))
		val += minf(float(rem_r) * 0.65, n_rem * 1.05) * 3.0 * f_lam

	if bool(pas.get("allowDuplicateAutonomySeat", false)):
		val += n_rem * 2.50 * f_lam

	if pas.has("addSelfTokenOnVisitPanels") and typeof(pas["addSelfTokenOnVisitPanels"]) == TYPE_DICTIONARY:
		var vt: Dictionary = pas["addSelfTokenOnVisitPanels"]
		var p_cnt: float = clampf(float((vt.get("panelIds", []) as Array).size()), 1.0, 3.0)
		val += n_rem * (0.45 + 0.14 * p_cnt) * float(vt.get("amount", 1)) * 3.0 * f_lam

	if pas.has("onTrustTalkReward"):
		val += n_rem * 0.58 * 3.0 * f_lam

	if pas.has("onSanityLostGainStamina"):
		var san_cards: int = 0
		if include_hand:
			for hid_s in hand_ids:
				var cd_s: Dictionary = engine._cards_by_id.get(String(hid_s), {})
				var imm_s: Dictionary = cd_s.get("immediateEffect", {}) if typeof(cd_s.get("immediateEffect")) == TYPE_DICTIONARY else {}
				var ba_s: Dictionary = cd_s.get("blueAction", {}) if typeof(cd_s.get("blueAction")) == TYPE_DICTIONARY else {}
				if int(imm_s.get("sanitySpend", 0)) > 0:
					san_cards += 1
				if int(ba_s.get("sanitySpend", 0)) > 0:
					san_cards += 2
		for bid_s in player.get("inPlayBlues", []):
			var ba_in: Dictionary = (engine._cards_by_id.get(String(bid_s), {}) as Dictionary).get("blueAction", {})
			if typeof(ba_in) == TYPE_DICTIONARY and int(ba_in.get("sanitySpend", 0)) > 0:
				san_cards += 2
		var san_headroom_r03: float = 0.28 if int(player.get("sanity", 60)) >= 56 else 0.0
		var trig_exp: float = float(san_cards) * 0.85 + n_rem * (1.82 + san_headroom_r03)
		val += trig_exp * float(pas["onSanityLostGainStamina"]) * f_lam

	if pas.has("onSchemeOrAdvanceChaosGainHazard"):
		var sch_hits: int = 0
		if include_hand:
			for hid_ch in hand_ids:
				var cd_ch: Dictionary = engine._cards_by_id.get(String(hid_ch), {})
				var imm_ch: Dictionary = cd_ch.get("immediateEffect", {}) if typeof(cd_ch.get("immediateEffect")) == TYPE_DICTIONARY else {}
				if (cd_ch.get("tags", []) as Array).has("scheme") or int(imm_ch.get("advanceChaos", 0)) > 0:
					sch_hits += 1
		var haz_u: float = 2.30 * f_lam
		val += (float(sch_hits) * 0.78 + n_rem * 0.96) * float(pas["onSchemeOrAdvanceChaosGainHazard"]) * haz_u

	if pas.has("onGainBonusTagTrigger"):
		val += n_rem * 0.36 * 2.70 * f_lam

	if pas.has("standardActionDiscounts"):
		var sad: Dictionary = pas["standardActionDiscounts"]
		var avg_sd: float = 0.0
		for sk_d in sad.values():
			avg_sd = maxf(avg_sd, float(sk_d))
		val += n_rem * 1.02 * avg_sd * f_lam

	if pas.has("buildRelationTrustDiscount"):
		var exp_rels: float = clampf(n_rem * 0.55, 0.5, 2.6)
		val += exp_rels * float(pas["buildRelationTrustDiscount"]) * 2.75 * f_lam

	if pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
		var mcd: Dictionary = pas["onPlayMinCostDraw"]
		var min_bc: int = int(mcd.get("minBaseCost", 16))
		var hi_cnt: int = 0
		if include_hand:
			for hid3 in hand_ids:
				if String(hid3) != host_cid and int((engine._cards_by_id.get(String(hid3), {}) as Dictionary).get("cost", 0)) >= min_bc:
					hi_cnt += 1
		val += (float(hi_cnt) * 0.78 + n_rem * 0.52) * float(mcd.get("drawCards", 1)) * s_draw * lam

	if pas.has("onPlayTagTriggers"):
		for trig_raw in pas["onPlayTagTriggers"]:
			var trig: Dictionary = trig_raw
			var t_tags: Array = trig.get("tags", [])
			var per_t: float = 0.45
			if int(trig.get("autoDrawPerTokens", 0)) > 0:
				per_t = (float(trig.get("addSelfTokens", 1)) / float(maxi(1, int(trig["autoDrawPerTokens"])))) * s_draw * lam
			elif int(trig.get("drawCards", 0)) > 0:
				per_t = float(trig["drawCards"]) * s_draw * lam
			elif trig.has("reward") and typeof(trig["reward"]) == TYPE_DICTIONARY:
				var rw: Dictionary = trig["reward"]
				per_t = (
					float(rw.get("stamina", 0)) * f_lam
					+ float(rw.get("clue", 0)) * 2.70 * f_lam
					+ float(rw.get("trust", 0)) * 2.75 * f_lam
					+ float(rw.get("psy", 0)) * 1.85 * f_lam
					+ float(rw.get("bond", 0)) * float(ctx["w_bond"])
					+ float(rw.get("sanity", 0)) * float(ctx["w_san"])
					+ float(rw.get("drawCards", 0)) * s_draw * lam
				)
			elif int(trig.get("addSelfTokens", 0)) > 0:
				per_t = float(trig["addSelfTokens"]) * 0.45 * s_draw * lam
			elif int(trig.get("sanityGain", 0)) > 0:
				per_t = float(trig["sanityGain"]) * float(ctx["w_san"])
			elif int(trig.get("bondGain", 0)) > 0:
				per_t = float(trig["bondGain"]) * float(ctx["w_bond"])
			var hits_h: int = 0
			if include_hand:
				for hid4 in hand_ids:
					if String(hid4) == host_cid:
						continue
					var ht4: Array = (engine._cards_by_id.get(String(hid4), {}) as Dictionary).get("tags", [])
					for tg_chk in t_tags:
						if ht4.has(tg_chk):
							hits_h += 1
							break
			var pool_tr_ratio: float = _get_pool_tag_union_ratio(engine, t_tags)
			var hand_w2: float = 0.75 if (raw_hand.is_empty() and hand_ids.size() > 0) else 0.82
			var exp_trigs: float = float(hits_h) * hand_w2 + n_rem * clampf(2.62 * pool_tr_ratio, 0.48, 1.42)
			val += per_t * exp_trigs

	if pas.has("nightHighSanityBonus"):
		var host_req: Dictionary = host_card.get("requirements", {}) if typeof(host_card.get("requirements")) == TYPE_DICTIONARY else {}
		var proj_san_on_play: int = maxi(int(player.get("sanity", 70)), int(host_req.get("minSanity", 0))) + int(host_imm.get("sanityGain", 0))
		if proj_san_on_play >= 76:
			val += 0.85 * n_rem * (3.0 * f_lam + 5.0 * float(ctx["w_bond"]))
		else:
			val += 0.35 * n_rem * (3.0 * f_lam + 5.0 * float(ctx["w_bond"]))

	if mkey != "":
		memo[mkey] = val
	return val


func _score_opp_gain_vp(engine: WhiteRoomEngine, player: Dictionary, gain_cnt: int, ctx: Dictionary) -> float:
	if gain_cnt <= 0:
		return 0.0
	var lam: float = float(ctx["lambda"])
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	var p_passed: bool = bool(player.get("passedToday", false))
	var rem_auton: int = 0 if p_passed else maxi(0, engine._get_player_autonomy_limit_dict(player) - int(player.get("autonomyUsedToday", 0)))
	var unused_opp_b: int = _count_unused_opp_blues_today(engine, player)
	var rem_sink: int = rem_auton + unused_opp_b
	var cur_o: int = int((player.get("resources", {}) as Dictionary).get("opp", 0))
	var cur_san: int = int(player.get("sanity", 70))
	var w_san: float = float(ctx["w_san"])
	var acc: float = 0.0
	for i in range(gain_cnt):
		var slot: int = cur_o + i
		if slot < unused_opp_b:
			acc += 3.10 * lam
		elif slot < rem_sink:
			acc += (2.45 * lam) if rem_t == 0 else (2.65 * lam)
		elif slot == rem_sink:
			if n_rem <= 0.05:
				acc += 0.02 * lam
			elif cur_san < 68:
				acc += minf(0.40 * lam, float(mini(100 - cur_san, 3)) * w_san)
			else:
				acc += minf(0.12 * lam, float(mini(100 - cur_san, 3)) * w_san * 0.35)
		else:
			acc += 0.03 * lam
	return acc


func _active_sub_resource_unit_vp(engine: WhiteRoomEngine, player: Dictionary, rkey: String, ctx: Dictionary, is_gain: bool) -> float:
	var lam: float = float(ctx["lambda"])
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	if rem_t == 0 and n_rem <= 0.05 and bool(player.get("passedToday", false)):
		return 0.02 * lam
	var ch_sinks: Dictionary = _get_clue_hazard_sinks_cached(engine, player, ctx)
	var v_over: float = float(ch_sinks["v_over_res"])
	var p_res: Dictionary = player.get("resources", {})
	if rkey == "clue":
		if float(ch_sinks["eff_r_steps"]) > 0.0 or int(ch_sinks["rem_route"]) > 0:
			return 2.70 * lam
		elif float(ch_sinks["inplay_clue_blue_sink"]) > 0.0:
			return 2.40 * lam
		return v_over
	elif rkey == "hazard":
		var cur_h: int = int(p_res.get("hazard", 0))
		var has_box_now: bool = bool(ch_sinks["has_c23_in"]) and not (player.get("activatedBluesToday", []) as Array).has("C23") and not bool(player.get("passedToday", false))
		if has_box_now and cur_h <= 6:
			if (is_gain and cur_h == 3) or (not is_gain and cur_h == 4):
				return 3.0 * lam + float(ctx["s_draw"]) * lam * 0.72
			return 2.85 * lam
		if int(ch_sinks["rem_chaos"]) > 0:
			return 2.25 * lam
		elif bool(ch_sinks["has_c23_in"]):
			return 1.85 * lam
		return v_over
	return v_over


func _score_sub_resource_gain_vp(engine: WhiteRoomEngine, player: Dictionary, rkey: String, amount: float, ctx: Dictionary) -> float:
	if amount <= 0.0:
		return 0.0
	var ch_sinks: Dictionary = _get_clue_hazard_sinks_cached(engine, player, ctx)
	var headroom: float = float(ch_sinks["rem_clue_headroom"]) if rkey == "clue" else float(ch_sinks["rem_hazard_headroom"])
	var v_over: float = float(ch_sinks["v_over_res"])
	var u_valid: float = clampf(headroom, 0.0, amount)
	var u_over: float = maxf(0.0, amount - u_valid)
	var base_u: float = _active_sub_resource_unit_vp(engine, player, rkey, ctx, true)
	return u_valid * base_u + u_over * v_over


func _score_sub_resource_spend_vp(engine: WhiteRoomEngine, player: Dictionary, rkey: String, spend_amt: float, ctx: Dictionary) -> float:
	if spend_amt <= 0.0:
		return 0.0
	var lam: float = float(ctx["lambda"])
	var p_res: Dictionary = player.get("resources", {})
	var cur_stock: int = int(p_res.get(rkey, 0))
	var ch_sinks: Dictionary = _get_clue_hazard_sinks_cached(engine, player, ctx)
	var max_sink: float = float(ch_sinks["max_clue_sink"]) if rkey == "clue" else float(ch_sinks["max_hazard_sink"])
	var excess_u: float = clampf(float(cur_stock) - max_sink, 0.0, spend_amt)
	var scarce_u: float = maxf(0.0, spend_amt - excess_u)
	if rkey == "clue":
		var lock_c: int = int((ctx["reserved_fuel"] as Dictionary).get("clue", 0))
		if cur_stock <= lock_c and lock_c > 0:
			var lock_u: float = maxf(2.85 * lam, (3.0 + float(ctx["s_draw"])) * lam * 0.85)
			return scarce_u * lock_u + excess_u * 0.03 * lam
	var base_u: float = _active_sub_resource_unit_vp(engine, player, rkey, ctx, false)
	return scarce_u * base_u + excess_u * 0.03 * lam


func _unit_resource_vp(engine: WhiteRoomEngine, player: Dictionary, rkey: String, ctx: Dictionary, is_gain: bool) -> float:
	var lam: float = float(ctx["lambda"])
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	var p_res: Dictionary = player.get("resources", {})
	var is_frozen: bool = (rem_t == 0) and bool(player.get("passedToday", false))

	match rkey:
		"stamina":
			return lam
		"psy":
			if is_frozen:
				return 0.0
			var cur_p: int = int(p_res.get("psy", 0))
			var lock_p: int = int((ctx["reserved_fuel"] as Dictionary).get("psy", 0))
			var p_rate: int = int(ctx["psy_rate"])
			if not is_gain and cur_p <= lock_p and lock_p > 0:
				return maxf(float(p_rate) * lam + 0.45, 1.18 * float(ctx["s_draw"]) * lam)
			var eta_p: float = _psy_net_efficiency(p_rate)
			var over_p: bool = (cur_p * p_rate) > (int(ctx["pure_psy_demand"]) + int(ctx["dual_offset_demand"]) + 8)
			return float(p_rate) * eta_p * (0.62 if over_p else 1.0) * lam
		"trust":
			if is_frozen:
				return 0.0
			var cur_t: int = int(p_res.get("trust", 0))
			var lock_t: int = int(ctx["reserve_trust_seat"])
			var t_rate: int = int(ctx["trust_rate"])
			if not is_gain and lock_t > 0 and cur_t <= lock_t:
				return float(t_rate) * lam * 0.98 + 0.22
			var eta_t: float = _trust_net_efficiency(t_rate)
			var over_t: bool = (cur_t * t_rate) > (int(ctx["pure_trust_demand"]) + int(ctx["dual_offset_demand"]) + 9)
			var s_trust: float = maxf(2.20, 0.65 * float(t_rate) * eta_t) if over_t else (float(t_rate) * eta_t)
			return s_trust * lam
		"opp":
			if is_gain:
				return _score_opp_gain_vp(engine, player, 1, ctx)
			var p_passed_o: bool = bool(player.get("passedToday", false))
			var rem_auton_o: int = 0 if p_passed_o else maxi(0, engine._get_player_autonomy_limit_dict(player) - int(player.get("autonomyUsedToday", 0)))
			var unused_opp_bo: int = _count_unused_opp_blues_today(engine, player)
			var rem_sink_o: int = rem_auton_o + unused_opp_bo
			var cur_o: int = int(p_res.get("opp", 0))
			var lock_o: int = int((ctx["reserved_fuel"] as Dictionary).get("opp", 0))
			if cur_o > rem_sink_o + 1:
				return 0.03 * lam
			elif cur_o == rem_sink_o + 1:
				if n_rem <= 0.05:
					return 0.02 * lam
				var cur_san_o: int = int(player.get("sanity", 70))
				var w_san_o: float = float(ctx["w_san"])
				return minf(0.40 * lam, float(mini(100 - cur_san_o, 3)) * w_san_o) if cur_san_o < 68 else minf(0.12 * lam, float(mini(100 - cur_san_o, 3)) * w_san_o * 0.35)
			if cur_o <= lock_o and lock_o > 0:
				return maxf(3.05 * lam, float(ctx["s_draw"]) * lam * 0.88)
			return (2.45 * lam) if rem_t == 0 else (2.65 * lam)
		"clue":
			if is_gain:
				return _score_sub_resource_gain_vp(engine, player, "clue", 1.0, ctx)
			return _score_sub_resource_spend_vp(engine, player, "clue", 1.0, ctx)
		"hazard":
			if is_gain:
				return _score_sub_resource_gain_vp(engine, player, "hazard", 1.0, ctx)
			return _score_sub_resource_spend_vp(engine, player, "hazard", 1.0, ctx)
	return 0.25


func _chaos_step_bonus_vp(engine: WhiteRoomEngine, step_num: int, ctx: Dictionary) -> float:
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var auth_open: bool = int((engine.state.get("tracks", {}) as Dictionary).get("authority", 0)) < int(engine._balance.get("authorityMax", 8))
	match step_num:
		3: return 5.0 * lam
		6: return 2.0 * 2.70 * lam
		10: return s_draw * lam
		13: return (1.0 + float(ctx["n_rem"]) * float(ctx["future_lambda"])) if auth_open else (6.0 * lam)
	return 0.5


func _compute_nightly_production_sta(engine: WhiteRoomEngine, p: Dictionary, ctx: Dictionary = {}) -> float:
	var pid: String = String(p.get("id", ""))
	if not ctx.is_empty() and pid != "":
		var memo_np: Dictionary = ctx.get("_memo", {})
		var np_key: String = "nprod:" + pid
		if memo_np.has(np_key):
			return float(memo_np[np_key])
	var at: Dictionary = p.get("attributes", {})
	var use_ctx: Dictionary = ctx if not ctx.is_empty() else {"n_rem": _estimate_remaining_nights(engine), "lambda": 0.22, "future_lambda": 0.22, "w_san": 0.12, "_memo": {}}
	var prod: float = maxf(0.0, float(int(p.get("expValue", 20)) + int(at.get("physique", 0))))
	for ak in ["compute", "charm", "freedom", "perception", "scheme"]:
		var lv: int = int(at.get(ak, 0))
		if lv > 0:
			prod += _integrate_attribute_nightly_sta(engine, p, ak, 0, lv, use_ctx)
	for bid in p.get("inPlayBlues", []):
		var bdef: Dictionary = engine._cards_by_id.get(String(bid), {})
		if bdef.has("blueAction"):
			prod += 2.3
		if bdef.has("passive"):
			prod += 1.8
	for r_obj in engine._get_player_roles(p):
		if r_obj.has("passive"):
			prod += 1.6
		if r_obj.has("activeAction"):
			prod += 2.0
	prod += float(_count_own_total_seats(engine, pid)) * 1.9
	if not ctx.is_empty() and pid != "":
		var memo_save: Dictionary = ctx.get("_memo", {})
		memo_save["nprod:" + pid] = prod
	return prod


# ==================== 零作弊双方真实终局潜力差与局势控轨 ====================

func _estimate_opponent_hand_latent_vp(engine: WhiteRoomEngine, opp_pub: Dictionary, n_rem: float, lam: float) -> float:
	if opp_pub.is_empty():
		return 0.0
	var rem_t: int = _remaining_track_steps(engine)
	var opp_passed: bool = bool(opp_pub.get("passedToday", false))
	if rem_t == 0 and opp_passed:
		return 0.0
	var opp_h_cnt: float = float(opp_pub.get("publicHandCount", (opp_pub.get("hand", []) as Array).size()))
	if opp_h_cnt <= 0.0:
		return 0.0

	var avg_c: float = maxf(3.6, 9.6 - _estimate_opponent_public_discount(engine, opp_pub))
	var bp_today: float = _estimate_opponent_today_buy_power(engine, opp_pub) if not opp_passed else 0.0
	var h_today: float = minf(opp_h_cnt, bp_today / avg_c)
	var p_night_opp: float = _compute_nightly_production_sta(engine, opp_pub)
	var h_future: float = minf(maxf(0.0, opp_h_cnt - h_today), (n_rem * p_night_opp) / avg_c) if n_rem > 0.05 else 0.0
	var h_scrap: float = maxf(0.0, opp_h_cnt - h_today - h_future)

	var opp_tags: Dictionary = engine._count_player_in_play_tags(opp_pub)
	var peak_t: int = int(float((opp_pub.get("settledEvents", []) as Array).size()) / 1.5)
	for tk in opp_tags.values():
		peak_t = maxi(peak_t, int(tk))

	var trig_cnt: int = 0
	for r_id in opp_pub.get("roleIds", []):
		var rs: String = String(r_id)
		if rs == "R01" or rs == "R05" or rs == "R07":
			trig_cnt += 1
	for bid in opp_pub.get("inPlayBlues", []):
		var bs: String = String(bid)
		if bs == "C40" or bs == "C199" or bs == "C204" or bs == "C97" or bs == "C86" or bs == "C186":
			trig_cnt += 1

	var delta_mu: float = clampf(0.58 + 0.065 * float(maxi(0, peak_t - 5)) + 0.16 * float(mini(4, trig_cnt)), 0.58, 1.85)
	var g_disc_opp: float = float(maxi(1, engine._get_discard_card_stamina_gain(opp_pub)))
	return (h_today + 0.82 * h_future) * delta_mu + h_scrap * g_disc_opp * lam


func _estimate_opponent_cuddle_upside_vp(engine: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary) -> float:
	if opp_pub.is_empty() or bool(opp_pub.get("passedToday", false)):
		return 0.0
	var b0: int = int(opp_pub.get("bond", 25))
	if b0 >= 100:
		return 0.0
	var opp_sta: int = int((opp_pub.get("resources", {}) as Dictionary).get("stamina", 0))
	if opp_sta < 10:
		return 0.0
	var cud_steps: int = mini(3, int(opp_sta / 10))
	var b1: int = mini(100, b0 + cud_steps * 15)
	var gain_vp: float = 0.0
	for pb_id in (opp_pub.get("inPlayGreens", []) as Array) + (opp_pub.get("inPlayBlues", []) as Array):
		var pb_vp: Dictionary = (engine._cards_by_id.get(String(pb_id), {}) as Dictionary).get("vp", {})
		if typeof(pb_vp) == TYPE_DICTIONARY and int(pb_vp.get("perBond", 0)) > 0:
			var div_b: int = int(pb_vp["perBond"])
			gain_vp += float((int(b1 / div_b) - int(b0 / div_b)) * int(pb_vp.get("multiplier", 1)))
	if _is_award_funded(engine, "aw_bond"):
		var my_b: int = int(me.get("bond", 25))
		if b0 < my_b and b1 > my_b:
			gain_vp += 4.0
		elif (b0 < my_b and b1 == my_b) or (b0 == my_b and b1 > my_b):
			gain_vp += 2.0
	return maxf(0.0, gain_vp - float(cud_steps) * 1.6)


func _estimate_total_potential_lead_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary) -> float:
	if opp_pub.is_empty():
		return 0.0
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "pot_lead:" + String(player.get("id", ""))
	if memo.has(mkey):
		return float(memo[mkey])

	var my_pid: String = String(player.get("id", ""))
	var my_sc: float = _fast_raw_score_vp(engine, player)
	var opp_sc: float = _fast_raw_score_vp(engine, opp_pub)

	var n_rem: float = float(ctx["n_rem"])
	var lam: float = float(ctx["lambda"])
	var f_lam: float = float(ctx["future_lambda"])
	var my_bp: float = _estimate_opponent_today_buy_power(engine, player)
	var op_bp: float = _estimate_opponent_today_buy_power(engine, opp_pub)
	var my_h_cnt: float = float((player.get("hand", []) as Array).size())
	var op_h_cnt: float = float(opp_pub.get("publicHandCount", (opp_pub.get("hand", []) as Array).size()))
	var p_me: float = _compute_nightly_production_sta(engine, player, ctx)
	var p_opp: float = _compute_nightly_production_sta(engine, opp_pub, ctx)

	var lead_res: float = (
		(my_sc - opp_sc)
		+ (my_bp - op_bp) * lam * 0.72
		+ (my_h_cnt - op_h_cnt) * 0.65
		+ (p_me - p_opp) * n_rem * f_lam * 0.42
	)
	if my_pid != "":
		memo[mkey] = lead_res
	return lead_res


func _fast_raw_score_vp(engine: WhiteRoomEngine, p: Dictionary) -> float:
	var pid: String = String(p.get("id", ""))
	var sc: float = float(p.get("expValue", 20))
	var owners: Dictionary = engine.state.get("mapNodeOwners", {})
	for nid in owners.keys():
		if String(owners[nid]) == pid and engine._map_nodes_by_id.has(String(nid)):
			sc += float((engine._map_nodes_by_id[String(nid)] as Dictionary).get("vp", 0))
	for pkey in ["inPlayGreens", "inPlayBlues", "settledEvents"]:
		for cid in p.get(pkey, []):
			var cdef: Dictionary = engine._cards_by_id.get(String(cid), {})
			if not cdef.is_empty():
				sc += float(engine._calculate_card_vp(p, cdef, engine.state))
	for cm in engine.state.get("claimedMilestones", []):
		if String((cm as Dictionary).get("playerId", "")) == pid:
			var mid: String = String((cm as Dictionary).get("milestoneId", ""))
			sc += float((engine._milestones_by_id.get(mid, {}) as Dictionary).get("vp", 4))
	var players_arr: Array = engine.state.get("players", [])
	for fa in engine.state.get("fundedAwards", []):
		var aid: String = String((fa as Dictionary).get("awardId", ""))
		if not engine._awards_by_id.has(aid):
			continue
		var adef: Dictionary = engine._awards_by_id[aid]
		var metric: String = String(adef["metric"])
		var fvp: int = int(adef.get("firstPlaceVp", 4))
		var my_v: int = engine._get_milestone_metric_value(engine.state, p, metric)
		var max_v: int = my_v
		var tie_cnt: int = 0
		for pl in players_arr:
			var pv: int = engine._get_milestone_metric_value(engine.state, pl, metric)
			if pv > max_v:
				max_v = pv
		if max_v > 0 and my_v == max_v:
			for pl2 in players_arr:
				if engine._get_milestone_metric_value(engine.state, pl2, metric) == max_v:
					tie_cnt += 1
			sc += float(int(floor(float(fvp) / 2.0)) if tie_cnt > 1 else fvp)
	return sc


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

	var p_me: float = _compute_nightly_production_sta(engine, player, ctx)
	var p_opp: float = _compute_nightly_production_sta(engine, opp_pub, ctx)
	var delta_n: float = 1.0 / 6.0
	var prod_diff_term: float = -delta_n * float(ctx["future_lambda"]) * (p_me - p_opp)

	var pot_lead: float = _estimate_total_potential_lead_vp(engine, player, opp_pub, ctx)
	var lead_term: float = 0.0
	if pot_lead >= 3.5 and rem_t <= 15:
		lead_term = clampf(0.15 * (pot_lead - 1.5) * (12.0 / float(maxi(4, rem_t))), 0.0, 2.0)
	elif pot_lead <= -3.0 and rem_t <= 12:
		var brake_mult: float = 0.36 if rem_t <= 4 else 0.17
		lead_term = -clampf((-pot_lead - 1.5) * brake_mult, 0.0, 3.8)

	var pace_res: float = clampf(prod_diff_term + lead_term, -4.2, 2.2)
	if rem_t <= 8:
		var my_raw_sc: float = _fast_raw_score_vp(engine, player)
		var opp_raw_sc: float = _fast_raw_score_vp(engine, opp_pub)
		var my_imm_up: float = float(_estimate_immediate_endgame_self_upside(engine, player))
		var opp_imm_up: float = float(_estimate_opponent_endgame_upside(engine, player, opp_pub))
		var close_today_lead: float = (my_raw_sc + my_imm_up) - (opp_raw_sc + opp_imm_up)
		var my_h_cnt_p: int = (player.get("hand", []) as Array).size()
		var op_h_cnt_p: int = int(opp_pub.get("publicHandCount", (opp_pub.get("hand", []) as Array).size()))
		if rem_t <= 6 and close_today_lead >= 6.0 and (op_h_cnt_p > my_h_cnt_p + 2 or p_opp > p_me + 3.0 or close_today_lead >= 16.0):
			var close_urg: float = clampf(1.25 + 0.08 * (close_today_lead - 6.0) + 0.12 * maxf(0.0, float(op_h_cnt_p - my_h_cnt_p)) + 1.80 / float(maxi(1, rem_t)), 1.85, 4.85)
			pace_res = maxf(pace_res, close_urg)
		elif close_today_lead <= -2.5 and pot_lead < -2.0:
			var brake_urg: float = -clampf(0.85 + (-close_today_lead - 2.5) * (0.36 if rem_t <= 3 else 0.18), 0.85, 4.60)
			pace_res = minf(pace_res, brake_urg)
	memo[mkey] = pace_res
	return pace_res


# ==================== 整手牌跨牌混合支付与单卡动态净盈余 ====================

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


func _evaluate_card_net_surplus_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card_id: String, ctx: Dictionary, for_setup: bool = false, include_tag_synergy: bool = true) -> float:
	if not engine._cards_by_id.has(card_id):
		return -10.0
	var memo: Dictionary = ctx.get("_memo", {})
	var pid_s: String = String(player.get("id", ""))
	var setup_s: String = "1" if for_setup else "0"
	var mkey: String = "sur:%s:%s:%s:%s" % [pid_s, card_id, setup_s, "1" if include_tag_synergy else "0"]
	if memo.has(mkey):
		return float(memo[mkey])

	var base_key: String = "sur_pair:%s:%s:%s" % [pid_s, card_id, setup_s]
	if memo.has(base_key):
		var pair_arr: Array = memo[base_key]
		return float(pair_arr[0] if include_tag_synergy else pair_arr[1])

	var re_key: String = "_eval_c:" + card_id
	if bool(ctx.get(re_key, false)):
		return 0.0
	ctx[re_key] = true

	var card: Dictionary = engine._cards_by_id[card_id]
	var pre_role_setup: bool = for_setup and (player.get("roleIds", []) as Array).is_empty()
	var req_c: Dictionary = card.get("requirements", {}) if typeof(card.get("requirements")) == TYPE_DICTIONARY else {}
	var heavy_pre_tag_brick: bool = pre_role_setup and (
		(req_c.has("minTag") and typeof(req_c["minTag"]) == TYPE_DICTIONARY and int((req_c["minTag"] as Dictionary).get("count", 0)) >= 5)
		or int(req_c.get("minChaos", 0)) >= 7
	)
	var n_rem: float = 5.35 if for_setup else float(ctx["n_rem"])
	var cur_lam: float = _base_lambda_at_nights(5.35) if for_setup else float(ctx["lambda"])
	var dt_unlock: float = _estimate_card_unlock_wait_nights(engine, player, card, n_rem, for_setup, ctx)
	if dt_unlock >= 90.0:
		ctx.erase(re_key)
		memo[base_key] = [-25.0, -25.0]
		return -25.0

	var n_active: float = maxf(0.0, n_rem - dt_unlock)
	var eff_cost: float = float(engine._get_effective_card_cost(player, card))
	var dt_wait: float = maxf(dt_unlock, minf(0.55 * n_rem, maxf(0.0, (eff_cost - 13.0) / 6.5)))
	var n_play: float = maxf(0.0, n_rem - dt_wait)
	var lam_play: float = cur_lam if (heavy_pre_tag_brick or dt_wait < 0.6) else _base_lambda_at_nights(n_play)
	var exp_disc: float = 0.0 if heavy_pre_tag_brick else (minf(3.5, 0.45 * dt_wait) if dt_wait >= 0.8 else 0.0)
	var rem_c: float = maxf(0.0, eff_cost - exp_disc)

	var c_tags: Array = card.get("tags", [])
	var p_res: Dictionary = player.get("resources", {})
	var p_att: Dictionary = player.get("attributes", {})
	var p_rate: float = float(ctx["psy_rate"])
	var t_rate: float = float(ctx["trust_rate"])
	var comp_base: float = float(p_att.get("compute", 0))
	var chm_base: float = float(p_att.get("charm", 0))
	if pre_role_setup:
		comp_base = maxf(comp_base, 1.15)
		chm_base = maxf(chm_base, 0.85)

	var wait_flow_w: float = 0.22 if heavy_pre_tag_brick else 0.55
	var psy_avail: float = float(p_res.get("psy", 0)) * p_rate + dt_wait * maxf(1.10, comp_base + 0.35 * dt_wait) * p_rate * wait_flow_w
	var trust_avail: float = float(p_res.get("trust", 0)) * t_rate + dt_wait * maxf(0.80, chm_base + 0.25 * dt_wait) * t_rate * wait_flow_w
	if for_setup:
		psy_avail += comp_base * 2.2
		trust_avail += chm_base * 2.6

	var cost_vp: float = 0.0
	if c_tags.has("psy") and rem_c > 0.0:
		var use_p: float = minf(rem_c, psy_avail)
		cost_vp += use_p * lam_play * 0.76
		rem_c -= use_p
	if c_tags.has("trust") and rem_c > 0.0:
		var use_t: float = minf(rem_c, trust_avail)
		cost_vp += use_t * lam_play * 0.80
		rem_c -= use_t
	cost_vp += rem_c * lam_play

	var eval_ctx: Dictionary = ctx
	if for_setup:
		eval_ctx = ctx.duplicate()
		eval_ctx["n_rem"] = n_rem
		eval_ctx["lambda"] = cur_lam
		eval_ctx["future_lambda"] = _future_avg_lambda(n_rem)

	var gain_intr: float = _estimate_card_intrinsic_vp_gain(engine, player, opp_pub, card, eval_ctx, n_active)
	gain_intr += _score_on_play_triggers_vp(engine, player, opp_pub, card, eval_ctx)

	var tag_syn_vp: float = 0.0
	var c_type: String = String(card.get("type", "green"))
	var tag_mv: Dictionary = eval_ctx["tag_marginal_vp"]
	if c_type != "red":
		for tg in c_tags:
			tag_syn_vp += float(tag_mv.get(String(tg), 0.0))
		if (engine.state.get("claimedMilestones", []) as Array).size() < 3 and not _is_milestone_claimed(engine, "ms_cards"):
			var ip_cnt: int = (player.get("inPlayGreens", []) as Array).size() + (player.get("inPlayBlues", []) as Array).size()
			if ip_cnt < 6:
				tag_syn_vp += 0.24
	else:
		tag_syn_vp += float(tag_mv.get("settled_event", 0.0))

	var action_slot_cost: float = 0.20 * lam_play
	var miss_frac: float = 0.0
	var base_req_pen: float = 0.0
	if dt_unlock > 0.01:
		var rho: float = dt_unlock / maxf(0.35, n_rem)
		if heavy_pre_tag_brick:
			miss_frac = clampf(0.24 * rho * rho + 0.60 * pow(maxf(0.0, rho - 0.52), 2.0), 0.0, 0.94)
			base_req_pen = 0.45 + 0.55 * dt_unlock + 2.40 * maxf(0.0, rho - 0.70)
		else:
			miss_frac = clampf(0.14 * rho * rho + 0.50 * pow(maxf(0.0, rho - 0.65), 2.0), 0.0, 0.94)
			base_req_pen = 0.18 * dt_unlock + 2.20 * maxf(0.0, rho - 0.85)

	var gain_full: float = gain_intr + tag_syn_vp
	var pen_full: float = (base_req_pen + maxf(0.0, gain_full - cost_vp) * miss_frac) if dt_unlock > 0.01 else 0.0
	var pen_intr: float = (base_req_pen + maxf(0.0, gain_intr - cost_vp) * miss_frac) if dt_unlock > 0.01 else 0.0
	var setup_hold_cost: float = 0.0
	if for_setup:
		var early_1d_setup: float = _compute_card_early_1day_delta_vp(engine, player, opp_pub, card, eval_ctx)
		var dt_defer_s: float = clampf((eff_cost - 7.0) * 0.16 * clampf(1.0 - early_1d_setup / 0.36, 0.0, 1.0), 0.0, 3.2) if early_1d_setup < 0.36 else 0.0
		var dt_hold_s: float = clampf(maxf(dt_wait, dt_defer_s), 0.0, 4.8)
		if dt_hold_s > 0.25:
			setup_hold_cost = (3.0 * cur_lam) * (pow(1.18, dt_hold_s) - 1.0) + 0.12 * maxf(0.0, dt_hold_s - 0.8) * maxf(0.0, 0.50 - early_1d_setup)
	var sur_full: float = gain_full - cost_vp - pen_full - action_slot_cost - setup_hold_cost
	var sur_intr: float = gain_intr - cost_vp - pen_intr - action_slot_cost - setup_hold_cost

	ctx.erase(re_key)
	memo[base_key] = [sur_full, sur_intr]
	return sur_full if include_tag_synergy else sur_intr


func _compute_card_playing_budget_cached(engine: WhiteRoomEngine, player: Dictionary, ctx: Dictionary) -> Dictionary:
	var pid: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "play_budget:" + pid
	if pid != "" and memo.has(mkey):
		return memo[mkey]

	var p_res: Dictionary = player.get("resources", {})
	var p_attrs: Dictionary = player.get("attributes", {})
	var cur_sta: int = int(p_res.get("stamina", 0))
	var lock_psy: int = int((ctx["reserved_fuel"] as Dictionary).get("psy", 0))
	var lock_trust: int = int(ctx["reserve_trust_seat"])
	var free_psy: int = maxi(0, int(p_res.get("psy", 0)) - lock_psy)
	var free_trust: int = maxi(0, int(p_res.get("trust", 0)) - lock_trust)
	var p_rate: int = int(ctx["psy_rate"])
	var t_rate: int = int(ctx["trust_rate"])
	var p_passed: bool = bool(player.get("passedToday", false))

	var redeem_sta: float = 0.0
	for raw_bid in player.get("inPlayBlues", []):
		var bs: String = String(raw_bid)
		var bdef: Dictionary = engine._cards_by_id.get(bs, {})
		if bdef.has("tokenRedeem") and (not bdef.has("vp") or int((bdef["vp"] as Dictionary).get("perSelfToken", 0)) == 0):
			var tk_n: int = int((player.get("cardTokens", {}) as Dictionary).get(bs, 0))
			if tk_n >= int((bdef["tokenRedeem"] as Dictionary).get("minTokens", 2)):
				redeem_sta += float(tk_n * int((bdef["tokenRedeem"] as Dictionary).get("staminaPerToken", 3)))
		if bs == "C23" and not p_passed and not (player.get("activatedBluesToday", []) as Array).has("C23") and int(p_res.get("hazard", 0)) >= 2:
			redeem_sta += float(mini(7, int(p_res["hazard"])) * 3)

	var b_today: float = float(cur_sta) + 0.78 * float(free_psy * p_rate) + 0.80 * float(free_trust * t_rate) + redeem_sta
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	var b_future: float = 0.0
	if rem_t > 0 and n_rem > 0.05:
		var comp_lv: int = int(p_attrs.get("compute", 0))
		var chm_lv: int = int(p_attrs.get("charm", 0))
		var free_lv: int = int(p_attrs.get("freedom", 0))
		var p_cast_night: float = maxf(0.0, float(int(player.get("expValue", 20)) + int(p_attrs.get("physique", 0))))
		if comp_lv > 0:
			p_cast_night += 0.90 * _integrate_attribute_nightly_sta(engine, player, "compute", 0, comp_lv, ctx)
		if chm_lv > 0:
			p_cast_night += 0.82 * _integrate_attribute_nightly_sta(engine, player, "charm", 0, chm_lv, ctx)
		if free_lv > 0:
			p_cast_night += 0.55 * _integrate_attribute_nightly_sta(engine, player, "freedom", 0, free_lv, ctx)
		for raw_bid2 in player.get("inPlayBlues", []):
			var bs2: String = String(raw_bid2)
			var bdef2: Dictionary = engine._cards_by_id.get(bs2, {})
			if bs2 == "C23":
				p_cast_night += 4.5
			elif bs2 == "C172":
				p_cast_night += 3.0
			elif bdef2.has("blueAction"):
				p_cast_night += 2.2
			if bdef2.has("passive") and typeof(bdef2["passive"]) == TYPE_DICTIONARY:
				var pas2: Dictionary = bdef2["passive"]
				if pas2.has("globalCardDiscount") or pas2.has("tagDiscounts") or pas2.has("anyTagDiscounts"):
					p_cast_night += 2.6
		if (player.get("roleIds", []) as Array).has("R03") and int(player.get("sanity", 50)) >= 25:
			p_cast_night += 4.8
		b_future = n_rem * maxf(14.0, p_cast_night + 3.6 * n_rem)

	var b_rem: float = (0.0 if (rem_t == 0 and p_passed) else b_today) + b_future
	var m_slots: int = maxi(4, roundi(4.5 + 5.2 * n_rem))
	var out_b: Dictionary = {
		"b_today": b_today,
		"b_future": b_future,
		"b_rem": b_rem,
		"m_slots": m_slots
	}
	if pid != "":
		memo[mkey] = out_b
	return out_b


func _compute_card_early_1day_delta_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, card: Dictionary, ctx: Dictionary) -> float:
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	if rem_t == 0 or n_rem <= 0.05:
		return 0.0
	var f_lam: float = float(ctx["future_lambda"])
	var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
	var p_attrs: Dictionary = player.get("attributes", {})
	var tracks: Dictionary = engine.state.get("tracks", {})
	var delta_1d: float = 0.0

	if imm.has("attributes") and typeof(imm["attributes"]) == TYPE_DICTIONARY:
		var at_d: Dictionary = imm["attributes"]
		for ak in at_d.keys():
			var aks: String = String(ak)
			var dv: int = int(round(float(at_d[ak])))
			delta_1d += maxf(0.0, _integrate_attribute_nightly_sta(engine, player, aks, int(p_attrs.get(aks, 0)), dv, ctx)) * f_lam

	var exp_steps: int = int(imm.get("expValue", 0))
	if int(imm.get("advanceAuthority", 0)) > 0:
		exp_steps += mini(int(imm["advanceAuthority"]), maxi(0, int(engine._balance.get("authorityMax", 8)) - int(tracks.get("authority", 0))))
	if int(imm.get("advanceChaos", 0)) > 0:
		exp_steps += mini(int(imm["advanceChaos"]), maxi(0, int(engine._balance.get("chaosMax", 14)) - int(tracks.get("chaos", 0))))
	if (int(imm.get("lightMapNodes", 0)) > 0 or int(imm.get("lightOuterMapNodes", 0)) > 0) and int(tracks.get("route", 0)) < int(engine._balance.get("routeMax", 12)):
		exp_steps += 1
	if exp_steps > 0:
		delta_1d += float(exp_steps) * f_lam

	if card.has("blueAction") and typeof(card["blueAction"]) == TYPE_DICTIONARY:
		var ba_d: Dictionary = card["blueAction"]
		var once_d: float = maxf(0.0, _score_effect_vp(engine, player, opp_pub, ba_d, ctx, String(card.get("id", "")), true))
		delta_1d += 0.88 * once_d

	if card.has("passive") and typeof(card["passive"]) == TYPE_DICTIONARY:
		var pas_d: float = _score_passive_vp(engine, player, card["passive"], ctx, true, card)
		delta_1d += pas_d / maxf(1.25, n_rem)

	if imm.has("freeRelationCategory"):
		delta_1d += 0.55
	if int(imm.get("extraAutonomyLimit", 0)) > 0:
		delta_1d += 2.22 * f_lam
	return delta_1d


func _compute_hand_keep_profile_cached(engine: WhiteRoomEngine, player: Dictionary, other_p: Dictionary, ctx: Dictionary) -> Dictionary:
	var pid: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var p_passed: bool = bool(player.get("passedToday", false))
	var mkey: String = "hand_prof:%s:%s" % [pid, "1" if p_passed else "0"]
	if pid != "" and memo.has(mkey):
		return memo[mkey]

	var hand_arr: Array = player.get("hand", [])
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	var lam: float = float(ctx["lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var side_frozen: bool = (rem_t == 0) and p_passed
	var g_scrap: float = 0.0 if side_frozen else (float(maxi(1, engine._get_discard_card_stamina_gain(player))) * lam)
	if hand_arr.is_empty():
		var empty_p: Dictionary = {"total_keep_vp": 0.0, "cards": []}
		if pid != "":
			memo[mkey] = empty_p
		return empty_p

	var b_info: Dictionary = _compute_card_playing_budget_cached(engine, player, ctx)
	var b_rem: float = float(b_info["b_rem"])
	var m_slots: int = int(b_info["m_slots"])
	var total_step6_vp: float = 0.0
	var card_entries: Array[Dictionary] = []
	var live_indices: Array[int] = []

	for raw_hid in hand_arr:
		var hid: String = String(raw_hid)
		if not engine._cards_by_id.has(hid):
			total_step6_vp += s_draw * lam
			continue
		var h_card: Dictionary = engine._cards_by_id[hid]
		var sur_intr: float = _evaluate_card_net_surplus_vp(engine, player, other_p, hid, ctx, false, false)
		var sur_full: float = _evaluate_card_net_surplus_vp(engine, player, other_p, hid, ctx, false, true)
		var pi_plus: float = maxf(0.0, sur_intr - g_scrap)
		var pi_full_plus: float = maxf(0.0, sur_full - g_scrap)

		if rem_t == 0 or n_rem <= 0.05:
			var can_now: bool = (not p_passed) and bool(engine.can_play_card(pid, hid).get("ok", false))
			var v_end: float = g_scrap + (0.16 * pi_plus if can_now else 0.0)
			card_entries.append({
				"id": hid,
				"v_step6": v_end,
				"v_hand": v_end,
				"p_budget": 1.0 if (can_now and sur_full > 0.0) else 0.0,
				"pi_plus": pi_plus,
				"pi_full_plus": pi_full_plus,
				"delta_1d": 0.0,
				"c_net": 1.0,
				"prio": pi_full_plus,
				"req_ok": can_now,
				"dead": not can_now
			})
			total_step6_vp += v_end
		else:
			var dt_u: float = _estimate_card_unlock_wait_nights(engine, player, h_card, n_rem, false, ctx)
			var is_dead: bool = (dt_u >= 90.0) or (dt_u > n_rem + 0.40)
			var req_ok_h: bool = (dt_u <= 0.01)
			var delta_1d: float = 0.0 if is_dead else _compute_card_early_1day_delta_vp(engine, player, other_p, h_card, ctx)
			var eff_c: float = float(engine._get_effective_card_cost(player, h_card))
			var imm_h: Dictionary = h_card.get("immediateEffect", {}) if typeof(h_card.get("immediateEffect")) == TYPE_DICTIONARY else {}
			var rebate_sta: float = float((imm_h.get("resourcesGain", {}) as Dictionary).get("stamina", 0)) if typeof(imm_h.get("resourcesGain")) == TYPE_DICTIONARY else 0.0
			var c_net: float = maxf(1.0, eff_c - rebate_sta)
			var prio: float = (pi_full_plus + 0.55 * delta_1d) / maxf(3.0, c_net)
			var idx_e: int = card_entries.size()
			var base_v_dead: float = g_scrap * (0.88 if is_dead else 1.0)
			card_entries.append({
				"id": hid,
				"v_step6": base_v_dead,
				"v_hand": base_v_dead,
				"p_budget": 0.0,
				"pi_plus": pi_plus,
				"pi_full_plus": pi_full_plus,
				"delta_1d": delta_1d,
				"c_net": c_net,
				"prio": prio,
				"req_ok": req_ok_h,
				"dead": is_dead
			})
			if (not is_dead) and pi_full_plus > 0.02:
				live_indices.append(idx_e)
			else:
				total_step6_vp += base_v_dead

	if not live_indices.is_empty():
		live_indices.sort_custom(func(ia: int, ib: int) -> bool:
			return float(card_entries[ia]["prio"]) > float(card_entries[ib]["prio"])
		)
		var cum_cost: float = 0.0
		var rank_pos: int = 0
		for idx_l in live_indices:
			rank_pos += 1
			var ent_l: Dictionary = card_entries[idx_l]
			var c_net_l: float = float(ent_l["c_net"])
			var req_l: bool = bool(ent_l["req_ok"])
			var p_cost: float = clampf((b_rem - cum_cost) / maxf(1.0, c_net_l), 0.0, 1.0)
			var p_slot: float = 1.0 if rank_pos <= m_slots else clampf(1.0 - 0.32 * float(rank_pos - m_slots), 0.0, 1.0)
			var p_b: float = p_cost * p_slot
			cum_cost += c_net_l * (1.0 if req_l else 0.80)
			var pi_l: float = float(ent_l["pi_plus"])
			var pi_full_l: float = float(ent_l["pi_full_plus"])
			var d1_l: float = float(ent_l["delta_1d"])
			var v_s6: float = g_scrap + p_b * pi_l * (0.22 if req_l else 0.16)
			var opt_true: float = maxf(0.18 * pi_full_l, 0.82 * pi_full_l - 0.70 * d1_l) if req_l else (0.74 * pi_full_l)
			var vh_true: float = g_scrap + p_b * opt_true
			ent_l["p_budget"] = p_b
			ent_l["v_step6"] = v_s6
			ent_l["v_hand"] = maxf(v_s6, vh_true)
			total_step6_vp += v_s6

	var res_prof: Dictionary = {
		"total_keep_vp": total_step6_vp,
		"cards": card_entries
	}
	if pid != "":
		memo[mkey] = res_prof
	return res_prof


# ==================== 地图节点与外围席位反垄断估值 ====================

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

	var p_entries: Array = ctx["passive_entries"] if ctx.has("passive_entries") else engine._get_player_passive_entries(player)
	for entry in p_entries:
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
				val += 0.58
			elif nb_ring == 2 and ring == 1:
				val += 0.26

	var san_cost: int = engine._get_map_node_sanity_cost_for_state(engine.state, nd, auth_boost)
	if san_cost > 0:
		var cur_san: int = int(player.get("sanity", 70))
		var after_s: int = cur_san - san_cost
		var has_r03: bool = (player.get("roleIds", []) as Array).has("R03")
		if after_s <= 0:
			val -= 18.0
		elif after_s < 16:
			val -= float(san_cost) * maxf(0.26, float(ctx["w_san"]) * 1.8)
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
	var pid: String = String(player.get("id", ""))
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "bmap:%s:%s:%d" % [pid, "1" if outer_only else "0", auth_boost]
	if pid != "" and memo.has(mkey):
		return float(memo[mkey])
	var v_defs: Array = engine._get_valid_next_map_nodes(engine.state, player, 0, outer_only, auth_boost)
	if v_defs.is_empty():
		if pid != "":
			memo[mkey] = 0.0
		return 0.0
	var best_v: float = -99.0
	for nd in v_defs:
		var v: float = _score_map_node_vp(engine, player, opp_pub, String((nd as Dictionary)["id"]), auth_boost, ctx)
		if v > best_v:
			best_v = v
	var out_v: float = maxf(0.0, best_v)
	if pid != "":
		memo[mkey] = out_v
	return out_v


func _score_panel_seat_gain_vp(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, pan_id: String, ctx: Dictionary) -> float:
	if not engine._panels_by_id.has(pan_id):
		return 0.0
	var memo: Dictionary = ctx.get("_memo", {})
	var mkey: String = "seat:%s:%s" % [String(player.get("id", "")), pan_id]
	if memo.has(mkey):
		return float(memo[mkey])
	if bool(ctx.get("_in_seat_eval", false)):
		return 1.9
	ctx["_in_seat_eval"] = true

	var pan_def: Dictionary = engine._panels_by_id[pan_id]
	var n_rem: float = float(ctx["n_rem"])
	var pid: String = String(player.get("id", "p2"))
	var pan_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get(pan_id, {})
	var seats_arr: Array = pan_st.get("seats", [])
	var own_here: int = engine._count_pid_in_seats(seats_arr, pid)
	var opp_here: int = seats_arr.size() - own_here
	var val: float = 0.0

	var rel_rew: Dictionary = pan_def.get("relationReward", {})
	if rel_rew.has("grantTag"):
		var gt: String = String(rel_rew["grantTag"])
		val += float((ctx["tag_marginal_vp"] as Dictionary).get(gt, 0.45)) + 0.35
		if gt == "truth" and (player.get("roleIds", []) as Array).has("R01"):
			val += _unit_resource_vp(engine, player, "clue", ctx, true)
	if rel_rew.has("effect") and typeof(rel_rew["effect"]) == TYPE_DICTIONARY:
		val += _score_effect_vp(engine, player, opp_pub, rel_rew["effect"], ctx, "", false)

	var res_bonus: Dictionary = pan_def.get("residentBonus", {})
	var per_vis_v: float = _score_effect_vp(engine, player, opp_pub, res_bonus, ctx, "", true)
	var is_hot_panel: bool = (pan_id == "teacher_ye" or pan_id == "wooden_cabin")
	var exp_visits: float = 0.28 if n_rem <= 0.05 else ((0.55 + n_rem * 0.56) if is_hot_panel else (0.38 + n_rem * 0.36))
	val += per_vis_v * exp_visits

	# 叶老师与荒废木屋核心战略基建价值（删除对 R04 的错误排斥）
	if pan_id == "teacher_ye" and own_here == 0 and n_rem >= 2.6:
		val += 1.20 + 0.22 * n_rem
		if (player.get("inPlayBlues", []) as Array).has("C13") or (player.get("hand", []) as Array).has("C13"):
			val += 0.35 * n_rem
	elif pan_id == "wooden_cabin" and own_here == 0 and n_rem >= 2.6:
		val += 1.08

	# 双人对战反双席垄断与末席封锁零和溢价
	if String(engine.state.get("mode", "solo")) != "solo" and not opp_pub.is_empty():
		var max_seats: int = engine._get_panel_max_seats(pan_def)
		var rem_seats: int = max_seats - seats_arr.size()
		if opp_here >= 1 and own_here == 0 and (is_hot_panel or pan_id == "yangdai" or pan_id == "nurse" or pan_id == "kishimoto"):
			var opp_dup_threat: bool = (opp_pub.get("roleIds", []) as Array).has("R05") or engine._player_allows_duplicate_autonomy_seat(opp_pub)
			val += (1.18 if opp_dup_threat else 0.75) * (1.15 if is_hot_panel else 0.85)
		if rem_seats == 1 and own_here == 0:
			val += 0.85 if is_hot_panel else 0.55

	if _is_award_funded(engine, "aw_seats") and not opp_pub.is_empty():
		var my_s: int = _count_own_total_seats(engine, pid)
		var op_s: int = _count_own_total_seats(engine, String(opp_pub["id"]))
		val += _award_unit_marginal_vp(my_s - op_s, n_rem)

	var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	if claimed_cnt < 3 and not _is_milestone_claimed(engine, "ms_social"):
		var own_s2: int = _count_own_total_seats(engine, pid)
		if own_s2 < 3:
			var k_s: int = 3 - own_s2
			val += (pow(0.76, float(k_s - 1)) / float(k_s)) * maxf(0.8, 4.0 - 8.0 * float(ctx["lambda"]))

	if String(pan_def.get("category", "")) == "person" and own_here == 0:
		var cur_rels: int = _count_person_relations(engine, pid)
		for hid in (player.get("hand", []) as Array) + (player.get("draftedCards", []) as Array):
			var hdef: Dictionary = engine._cards_by_id.get(String(hid), {})
			var req_h: Dictionary = hdef.get("requirements", {}) if typeof(hdef.get("requirements")) == TYPE_DICTIONARY else {}
			var min_pr: int = int(req_h.get("minPersonRelations", 0))
			if min_pr > cur_rels:
				var k_pr: int = min_pr - cur_rels
				val += (pow(0.76, float(k_pr - 1)) / float(k_pr)) * 2.5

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


func _compute_cabin_feed_loss_vp(engine: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, card_id: String, opp_ctx: Dictionary) -> float:
	if opp_pub.is_empty() or String(engine.state.get("mode", "solo")) == "solo":
		return 0.0
	var cab_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("wooden_cabin", {})
	var cab_seats: Array = cab_st.get("seats", [])
	var opp_id: String = String(opp_pub.get("id", ""))
	var my_id: String = String(me.get("id", ""))
	var opp_cab_cnt: int = engine._count_pid_in_seats(cab_seats, opp_id)
	if opp_cab_cnt <= 0:
		return 0.0
	var my_cab_cnt: int = engine._count_pid_in_seats(cab_seats, my_id)
	var gamma: float = 0.42 if int(cab_st.get("cursorIndex", 1)) >= 3 else 0.32
	if my_cab_cnt > 0:
		gamma *= 0.35
	var pi_opp: float = _evaluate_card_net_surplus_vp(engine, opp_pub, me, card_id, opp_ctx, false)
	return minf(0.55, gamma * maxf(0.0, pi_opp - 1.35))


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
				var mult_l: float = (1.184 + 0.132 * float(maxi(0, b_cnt - 2))) if b_cnt >= 2 else 1.0
				ev_vp = mult_l * b_sdraw * b_lam
			"looting":
				var w_keep: float = _worst_hand_card_keep_vp(sim_eng, b_player, b_other, side_ctx) if b_pid == my_pid else (b_sdraw * b_lam * 0.45)
				ev_vp = float(b_cnt) * maxf(0.16 * b_sdraw * b_lam, 1.12 * b_sdraw * b_lam - w_keep)
			"peek_buy":
				var sta_now: int = int((b_player.get("resources", {}) as Dictionary).get("stamina", 0))
				if sta_now >= 3:
					ev_vp = float(b_cnt) * maxf(0.20, 0.62 * maxf(0.0, b_sdraw - 3.0) * b_lam + 0.18)
				else:
					ev_vp = 0.04
			"salvage":
				ev_vp = _compute_salvage_expected_vp(sim_eng, b_player, b_other, b_cnt, side_ctx, public_discard_snap)
		if b_pid == my_pid:
			blind_ev_delta += ev_vp
		elif not is_solo:
			blind_ev_delta -= ev_vp

	# 本回合虚拟推演中被弃入公共弃牌堆的卡牌：同时计入喂荒废木屋资敌惩罚与跨天手牌期权烧毁净损失
	var feed_pen: float = 0.0
	if sim_eng.sim_blind_mode:
		var newly_disc: Array = sim_eng.state.get("discardPile", [])
		var n_rem_bd: float = float(my_ctx["n_rem"])
		var rem_t_bd: int = int(my_ctx["rem_tracks"])
		var g_scrap_bd: float = float(maxi(1, sim_eng._get_discard_card_stamina_gain(me))) * float(my_ctx["lambda"])
		var b_rem_bd: float = float(_compute_card_playing_budget_cached(sim_eng, me, my_ctx)["b_rem"])
		for raw_dc in newly_disc:
			var d_cid: String = String(raw_dc)
			if not is_solo and not opp_pub.is_empty():
				feed_pen += _compute_cabin_feed_loss_vp(sim_eng, me, opp_pub, d_cid, opp_ctx)
			if rem_t_bd > 0 and n_rem_bd > 0.05 and sim_eng._cards_by_id.has(d_cid):
				var dc_def: Dictionary = sim_eng._cards_by_id[d_cid]
				var dt_dc: float = _estimate_card_unlock_wait_nights(sim_eng, me, dc_def, n_rem_bd, false, my_ctx)
				if dt_dc < 90.0 and dt_dc <= n_rem_bd + 0.40:
					var sur_dc: float = _evaluate_card_net_surplus_vp(sim_eng, me, opp_pub, d_cid, my_ctx, false, true)
					var pi_dc: float = maxf(0.0, sur_dc - g_scrap_bd)
					if pi_dc > 0.05:
						var ec_dc: float = maxf(1.0, float(sim_eng._get_effective_card_cost(me, dc_def)))
						var p_aff_dc: float = clampf(b_rem_bd / maxf(8.0, ec_dc * 2.5), 0.25, 1.0)
						feed_pen += p_aff_dc * 0.56 * pi_dc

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
		var my_upside: int = _estimate_immediate_endgame_self_upside(sim_eng, me)
		var opp_upside: int = _estimate_opponent_endgame_upside(sim_eng, me, opp_pub, opp_ctx)
		if my_vp_end + my_upside < op_vp_end + opp_upside:
			suicide_pen = 115.0 + float((op_vp_end + opp_upside) - (my_vp_end + my_upside)) * 2.2
		elif my_vp_end + my_upside == op_vp_end + opp_upside and opp_upside == 0 and win_now != my_pid and win_now != "tie":
			suicide_pen = 115.0

	return (v_me - v_opp) + blind_ev_delta - feed_pen - snipe_risk - suicide_pen


func _evaluate_single_side_vp(engine: WhiteRoomEngine, p: Dictionary, other_p: Dictionary, ctx: Dictionary, is_self: bool) -> float:
	var pid: String = String(p.get("id", ""))
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	var lam: float = float(ctx["lambda"])
	var f_lam: float = float(ctx["future_lambda"])
	var s_draw: float = float(ctx["s_draw"])
	var p_passed: bool = bool(p.get("passedToday", false))
	var side_frozen: bool = (rem_t == 0) and p_passed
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

	# 2. 已在场牌预期终局 VP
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
			if rem_t == 0 and p_passed:
				total += float(engine._calculate_card_vp(p, cdef, engine.state))
			else:
				total += _estimate_endgame_card_vp(engine, p, cdef, ctx, true)

	# 3. 已宣告里程碑与已开启奖项平滑期望 VP（计入双人有限席位抢占零和价值与未停牌对手反超射程）
	var is_solo: bool = String(engine.state.get("mode", "solo")) == "solo"
	var both_sides_frozen: bool = (rem_t == 0) and p_passed and (other_p.is_empty() or bool(other_p.get("passedToday", false)))
	var ms_slot_lock_v: float = 0.0 if (is_solo or both_sides_frozen) else (1.35 * clampf(n_rem / 2.4, 0.25, 1.0))
	for cm in engine.state.get("claimedMilestones", []):
		if String((cm as Dictionary).get("playerId", "")) == pid:
			var mid: String = String((cm as Dictionary).get("milestoneId", ""))
			total += float((engine._milestones_by_id.get(mid, {}) as Dictionary).get("vp", 4)) + ms_slot_lock_v

	var funded_list: Array = engine.state.get("fundedAwards", [])
	for fa in funded_list:
		var aid: String = String((fa as Dictionary).get("awardId", ""))
		if not engine._awards_by_id.has(aid):
			continue
		var adef: Dictionary = engine._awards_by_id[aid]
		var metric: String = String(adef["metric"])
		var f_vp: float = float(adef.get("firstPlaceVp", 4))
		var my_v: int = engine._get_milestone_metric_value(engine.state, p, metric)
		if is_solo:
			var th: int = int(adef.get("soloThreshold", 1))
			if side_frozen:
				total += f_vp if my_v >= th else 0.0
			else:
				total += f_vp * clampf(float(my_v) / maxf(1.0, float(th)), 0.0, 1.0)
		elif not other_p.is_empty():
			var aw_probs: Dictionary = _evaluate_award_win_probs(engine, p, other_p, metric, my_v, n_rem)
			total += f_vp * float(aw_probs["p_win"]) + floor(f_vp * 0.5) * float(aw_probs["p_tie"])
			if not both_sides_frozen and String((fa as Dictionary).get("fundedByPlayerId", "")) == pid:
				total += 1.05

	# 4. 未来夜晚同源六维属性产能、角色被动与跨日主动技能、在场蓝牌引擎与常驻席位分红
	var p_attrs: Dictionary = p.get("attributes", {})
	var p_res: Dictionary = p.get("resources", {})
	if n_rem > 0.05:
		var night_sta: float = maxf(0.0, float(int(p.get("expValue", 20)) + int(p_attrs.get("physique", 0))))
		for ak in ["compute", "charm", "freedom", "perception", "scheme"]:
			var lv: int = int(p_attrs.get(ak, 0))
			if lv > 0:
				night_sta += _integrate_attribute_nightly_sta(engine, p, ak, 0, lv, ctx)
		var eta_dry: float = 1.0
		if rem_t <= 8:
			var h_cnt_dry: float = float((p.get("hand", []) as Array).size()) if is_self else float(p.get("publicHandCount", (p.get("hand", []) as Array).size()))
			var c_cards_dry: float = h_cnt_dry + 2.5 * n_rem
			var d_cards_dry: float = maxf(1.0, 3.6 * n_rem)
			eta_dry = clampf(0.70 + 0.30 * (c_cards_dry / d_cards_dry), 0.70, 1.00)
		total += night_sta * n_rem * f_lam * eta_dry

	for raw_bid in p.get("inPlayBlues", []):
		var bid: String = String(raw_bid)
		if not engine._cards_by_id.has(bid):
			continue
		var bdef: Dictionary = engine._cards_by_id[bid]
		if bdef.has("passive") and typeof(bdef["passive"]) == TYPE_DICTIONARY and n_rem > 0.05:
			total += _score_passive_vp(engine, p, bdef["passive"], ctx, is_self, bdef) + 0.28
		if bdef.has("blueAction") and typeof(bdef["blueAction"]) == TYPE_DICTIONARY:
			var ba_in_d: Dictionary = bdef["blueAction"]
			var ba_v: float = maxf(0.0, _score_effect_vp(engine, p, other_p, ba_in_d, ctx, bid, true))
			var fuel_in: float = _estimate_blue_action_fuel_rate(engine, p, bid, ba_in_d)
			if n_rem > 0.05:
				total += ba_v * n_rem * fuel_in
			if not p_passed and not (p.get("activatedBluesToday", []) as Array).has(bid):
				if bool(engine._check_blue_card_usable(engine.state, p, bid).get("ok", false)):
					total += ba_v * 0.98

	var is_setup_phase: bool = String(engine.get_phase()).begins_with("setup_")
	for r_obj in engine._get_player_roles(p):
		var rid_chk: String = String(r_obj["id"])
		if r_obj.has("passive") and typeof(r_obj["passive"]) == TYPE_DICTIONARY and n_rem > 0.05:
			total += _score_passive_vp(engine, p, r_obj["passive"], ctx, is_self, r_obj)
		var r_act: Dictionary = r_obj.get("activeAction", r_obj.get("roleAction", {}))
		if not r_act.is_empty():
			var ra_pros: float = maxf(0.0, _score_effect_vp(engine, p, other_p, r_act, ctx, "", true) - 0.12)
			if n_rem > 0.05:
				total += ra_pros * n_rem * 0.88
			if not is_setup_phase and not p_passed and not (p.get("activatedRolesToday", []) as Array).has(rid_chk):
				if bool(engine._check_role_action_usable(engine.state, p, rid_chk).get("ok", false)):
					var ra_now: float = maxf(0.0, _score_effect_vp(engine, p, other_p, r_act, ctx, "", false) - 0.12)
					total += ra_now * 0.90

	var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
	for pan_def in engine._balance.get("autonomyPanels", []):
		var pan_id: String = String(pan_def["id"])
		var own_cnt: int = engine._count_pid_in_seats((pans_st.get(pan_id, {}) as Dictionary).get("seats", []), pid)
		if own_cnt > 0 and n_rem > 0.05:
			var rb_v: float = _score_effect_vp(engine, p, other_p, pan_def.get("residentBonus", {}), ctx, "", true)
			var is_hot: bool = (pan_id == "teacher_ye" or pan_id == "wooden_cabin")
			var vis_freq: float = (0.55 + n_rem * 0.56) if is_hot else (0.38 + n_rem * 0.36)
			total += float(own_cnt) * rb_v * vis_freq

	# 5. 当前六维库存、连续理智积分、羁绊潜力与物品标记价值（消除 rem_tracks->0 悬崖跳变）
	var cur_sta: int = int(p_res.get("stamina", 0))
	total += float(cur_sta) * (0.0006 if side_frozen else lam) + float(cur_sta) * 0.0006

	if not side_frozen:
		var cur_psy: int = int(p_res.get("psy", 0))
		var p_rate: int = int(ctx["psy_rate"])
		var eta_p: float = _psy_net_efficiency(p_rate)
		var psy_cap_useful: float = float(int(ctx["pure_psy_demand"]) + int(ctx["dual_offset_demand"]) + 8) if is_self else 18.0
		var psy_cov: float = float(cur_psy * p_rate)
		var eff_psy_sta: float = minf(psy_cov, psy_cap_useful) * eta_p + maxf(0.0, psy_cov - psy_cap_useful) * eta_p * 0.62
		total += eff_psy_sta * lam

		var cur_trust: int = int(p_res.get("trust", 0))
		var t_rate: int = int(ctx["trust_rate"])
		var eta_t: float = _trust_net_efficiency(t_rate)
		var trust_cap_useful: float = float(int(ctx["pure_trust_demand"]) + int(ctx["dual_offset_demand"]) + 9) if is_self else 18.0
		var trust_cov: float = float(cur_trust * t_rate)
		var eff_trust_sta: float = minf(trust_cov, trust_cap_useful) * eta_t + maxf(0.0, trust_cov - trust_cap_useful) * eta_t * 0.65
		total += eff_trust_sta * lam

	var cur_san: int = int(p.get("sanity", 70))
	var cur_opp: int = int(p_res.get("opp", 0))
	var rem_auton: int = 0 if p_passed else maxi(0, engine._get_player_autonomy_limit_dict(p) - int(p.get("autonomyUsedToday", 0)))
	var unused_opp_b_st: int = _count_unused_opp_blues_today(engine, p)
	var rem_opp_sink: int = rem_auton + unused_opp_b_st
	var blue_opp_slots: int = mini(cur_opp, unused_opp_b_st)
	var panel_opp_slots: int = mini(maxi(0, cur_opp - blue_opp_slots), rem_auton)
	var idle_opp: int = maxi(0, cur_opp - rem_opp_sink)
	total += float(blue_opp_slots) * 3.10 * lam + float(panel_opp_slots) * ((2.45 * lam) if rem_t == 0 else (2.65 * lam))
	total += _integrate_base_sanity_sta(cur_san) * lam
	if idle_opp >= 1:
		if n_rem > 0.05:
			var w_san_st: float = float(ctx["w_san"])
			var first_idle_v: float = minf(0.40 * lam, float(mini(100 - cur_san, 3)) * w_san_st) if cur_san < 68 else minf(0.12 * lam, float(mini(100 - cur_san, 3)) * w_san_st * 0.35)
			total += first_idle_v + float(idle_opp - 1) * 0.03 * lam
		else:
			total += float(idle_opp) * 0.02 * lam
	var rec_san_c30: int = mini(100 - cur_san, idle_opp * 3) if n_rem > 0.05 else 0
	if (p.get("inPlayBlues", []) as Array).has("C30") and n_rem > 0.2 and (cur_san + rec_san_c30) >= 80:
		total += 3.0 * f_lam + 5.0 * float(ctx["w_bond"])

	if not side_frozen:
		var ch_sinks_st: Dictionary = _get_clue_hazard_sinks_cached(engine, p, ctx)
		var max_c_sink: float = float(ch_sinks_st["max_clue_sink"])
		var max_h_sink: float = float(ch_sinks_st["max_hazard_sink"])
		var v_over_st: float = float(ch_sinks_st["v_over_res"])

		var cur_clue: int = int(p_res.get("clue", 0))
		var lock_clue: int = int((ctx["reserved_fuel"] as Dictionary).get("clue", 0))
		var used_for_skill_c: int = mini(cur_clue, mini(lock_clue, int(ceil(max_c_sink))))
		var rem_clue: int = cur_clue - used_for_skill_c
		total += float(used_for_skill_c) * 2.85 * lam
		var valid_c_cap: int = maxi(0, int(round(max_c_sink)) - used_for_skill_c)
		var valid_clue: int = mini(rem_clue, valid_c_cap)
		var over_clue: int = maxi(0, rem_clue - valid_clue)
		if valid_clue > 0:
			var r_open_st: bool = int(ch_sinks_st["rem_route"]) > 0 or float(ch_sinks_st["eff_r_steps"]) > 0.0
			var unit_c_sta: float = 2.70 if r_open_st else 2.40
			var full_c4: int = int(valid_clue / 4)
			var mod_c4: int = valid_clue % 4
			var carry_c: float = 0.0 if (rem_t == 0 and n_rem <= 0.05) else clampf(0.45 + n_rem * 0.25, 0.45, 0.92)
			total += (float(full_c4 * 4) + float(mod_c4) * carry_c) * unit_c_sta * lam
		if over_clue > 0:
			total += float(over_clue) * v_over_st

		var cur_haz: int = int(p_res.get("hazard", 0))
		var has_box: bool = bool(ch_sinks_st["has_c23_in"]) and not (p.get("activatedBluesToday", []) as Array).has("C23") and not p_passed
		var rem_haz_after_box: int = cur_haz
		var rem_h_cap_after_box: int = int(round(max_h_sink))
		if has_box and cur_haz >= 2:
			var box_u: int = mini(7, cur_haz)
			total += float(box_u) * 2.85 * lam + (s_draw * lam * 0.80 if box_u >= 4 else 0.0)
			rem_haz_after_box -= box_u
			rem_h_cap_after_box = maxi(0, rem_h_cap_after_box - box_u)
		var valid_haz: int = mini(rem_haz_after_box, maxi(0, rem_h_cap_after_box))
		var over_haz: int = maxi(0, rem_haz_after_box - valid_haz)
		if valid_haz > 0:
			var c_open_st: bool = int(ch_sinks_st["rem_chaos"]) > 0
			var unit_h_sta: float = 2.25 if c_open_st else 1.85
			var full_h4: int = int(valid_haz / 4)
			var mod_h4: int = valid_haz % 4
			var carry_h: float = 0.0 if (rem_t == 0 and n_rem <= 0.05) else clampf(0.45 + n_rem * 0.25, 0.45, 0.92)
			total += (float(full_h4 * 4) + float(mod_h4) * carry_h) * unit_h_sta * lam
		if over_haz > 0:
			total += float(over_haz) * v_over_st

	var cur_bond: int = int(p.get("bond", 25))
	var claimed_ms_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
	var hand_bond_slope: float = (0.14 * f_lam) if (claimed_ms_cnt < 3 and not _is_milestone_claimed(engine, "ms_bond")) else (0.06 * f_lam)
	if is_self:
		for raw_hb in p.get("hand", []):
			var hb_def: Dictionary = engine._cards_by_id.get(String(raw_hb), {})
			if hb_def.has("vp") and typeof(hb_def["vp"]) == TYPE_DICTIONARY:
				var hb_vp: Dictionary = hb_def["vp"]
				var hb_per: int = int(hb_vp.get("perBond", 0))
				if hb_per > 0:
					hand_bond_slope += 0.65 * (float(hb_vp.get("multiplier", 1)) / float(hb_per))
	total += float(cur_bond) * hand_bond_slope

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
		elif tb_def.has("tokenRedeem") and not side_frozen:
			var per_tok_sta: float = float((tb_def["tokenRedeem"] as Dictionary).get("staminaPerToken", 3))
			total += float(tk_n) * per_tok_sta * lam * 0.88

	# 6. 跨天购买力容量耦合的手牌期权保留价值（出牌严格单调增分，同时准确反映手牌厚度跨天留存价值）
	if is_self:
		var h_prof: Dictionary = _compute_hand_keep_profile_cached(engine, p, other_p, ctx)
		total += float(h_prof["total_keep_vp"])
	else:
		total += _estimate_opponent_hand_latent_vp(engine, p, n_rem, lam)
		if rem_t == 0 and not p_passed:
			total += _estimate_opponent_cuddle_upside_vp(engine, other_p, p)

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
		if int(opp_res.get("hazard", 0)) >= 4 or int(opp_res.get("stamina", 0)) >= 14:
			risk += _chaos_step_bonus_vp(sim_eng, next_ch, ctx) * 1.55

	var claimed_ms: Array = sim_eng.state.get("claimedMilestones", [])
	if claimed_ms.size() < 3 and int(opp_res.get("stamina", 0)) >= 8:
		var opp_ms_ready: int = 0
		var shared_ms_ready: int = 0
		for ms_def in sim_eng._balance.get("milestones", []):
			var mid: String = String(ms_def["id"])
			if not _is_milestone_claimed(sim_eng, mid):
				var tgt_m: int = sim_eng._get_milestone_target(sim_eng.state, ms_def)
				var m_key_s: String = String(ms_def["metric"])
				if sim_eng._get_milestone_metric_value(sim_eng.state, opp_pub, m_key_s) >= tgt_m:
					opp_ms_ready += 1
					if sim_eng._get_milestone_metric_value(sim_eng.state, me, m_key_s) >= tgt_m:
						shared_ms_ready += 1
		if claimed_ms.size() == 2 and opp_ms_ready >= 1:
			risk += 3.20
		elif claimed_ms.size() == 1 and opp_ms_ready >= 2 and int(opp_res.get("stamina", 0)) >= 16:
			risk += 2.90
		elif shared_ms_ready >= 1:
			risk += 1.55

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
					risk += 1.40

	return risk


func _estimate_immediate_endgame_self_upside(sim_eng: WhiteRoomEngine, me: Dictionary) -> int:
	if bool(me.get("passedToday", false)):
		return 0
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
					var pv_a: Dictionary = aw.get("player_values", {})
					var my_va: int = int(aw.get("current_value", 0))
					var op_va: int = 0
					for pk_a in pv_a.keys():
						if String(pk_a) != pid:
							op_va = maxi(op_va, int(pv_a[pk_a]))
					if my_va > op_va and my_va > 0:
						upside += 4
						sta -= next_aw_c
						break

	var cud_cost: int = sim_eng._get_standard_action_cost(me, "cuddle")
	if cud_cost > 0 and sta >= cud_cost and int(me.get("bond", 25)) < 100:
		var cud_steps: int = mini(3, int(sta / cud_cost))
		var b_before: int = int(me.get("bond", 25))
		var b_after: int = mini(100, b_before + cud_steps * 15)
		for pb_id in (me.get("inPlayGreens", []) as Array) + (me.get("inPlayBlues", []) as Array):
			var pb_vp: Dictionary = (sim_eng._cards_by_id.get(String(pb_id), {}) as Dictionary).get("vp", {})
			if typeof(pb_vp) == TYPE_DICTIONARY and int(pb_vp.get("perBond", 0)) > 0:
				var div_b: int = int(pb_vp["perBond"])
				upside += (int(b_after / div_b) - int(b_before / div_b)) * int(pb_vp.get("multiplier", 1))
		if _is_award_funded(sim_eng, "aw_bond"):
			var opp_p_u: Dictionary = _build_public_opponent_view(sim_eng, pid)
			if not opp_p_u.is_empty():
				var op_bu: int = int(opp_p_u.get("bond", 25))
				if b_before < op_bu and b_after > op_bu:
					upside += 4
				elif (b_before < op_bu and b_after == op_bu) or (b_before == op_bu and b_after > op_bu):
					upside += 2
	return upside


func _estimate_opponent_endgame_upside(sim_eng: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, _opp_ctx: Dictionary = {}) -> int:
	if opp_pub.is_empty() or bool(opp_pub.get("passedToday", false)):
		return 0
	var k_play: float = _estimate_opponent_playable_cards_today(sim_eng, opp_pub)
	var opp_tags: Dictionary = sim_eng._count_player_in_play_tags(opp_pub)
	var peak_t: int = int(float((opp_pub.get("settledEvents", []) as Array).size()) / 1.5)
	for tk in opp_tags.values():
		peak_t = maxi(peak_t, int(tk))
	var direct_card_vp_each: float = clampf(1.35 + 0.10 * float(maxi(0, peak_t - 5)), 1.35, 2.15)
	var hand_vp_gain: float = minf(3.0, k_play) * direct_card_vp_each

	var opp_res_u: Dictionary = opp_pub.get("resources", {})
	var opp_sta: int = int(opp_res_u.get("stamina", 0))
	var ms_vp_gain: float = 0.0
	if (sim_eng.state.get("claimedMilestones", []) as Array).size() < 3 and opp_sta >= 8:
		for ms_def in sim_eng._balance.get("milestones", []):
			var mid: String = String(ms_def["id"])
			if not _is_milestone_claimed(sim_eng, mid):
				if sim_eng._get_milestone_metric_value(sim_eng.state, opp_pub, String(ms_def["metric"])) >= sim_eng._get_milestone_target(sim_eng.state, ms_def):
					ms_vp_gain = 4.0
					opp_sta -= 8
					break

	var aw_vp_gain: float = 0.0
	if (sim_eng.state.get("fundedAwards", []) as Array).size() < 3:
		var next_aw_o: int = sim_eng._get_next_award_fund_cost(sim_eng.state)
		if opp_sta >= next_aw_o:
			for aw_def in sim_eng._balance.get("awards", []):
				var aid_o: String = String(aw_def["id"])
				if not _is_award_funded(sim_eng, aid_o):
					var m_o: String = String(aw_def["metric"])
					var ov_m: int = sim_eng._get_milestone_metric_value(sim_eng.state, opp_pub, m_o)
					var mv_m: int = sim_eng._get_milestone_metric_value(sim_eng.state, me, m_o)
					if ov_m > mv_m and ov_m > 0:
						aw_vp_gain = 4.0
						break

	var cud_vp_gain: float = _estimate_opponent_cuddle_upside_vp(sim_eng, me, opp_pub)
	return ceili(hand_vp_gain + ms_vp_gain + aw_vp_gain + cud_vp_gain)


# ==================== 候选动作统一快筛、守奖纪律与跳板生成 ====================

func _min_effect_bond_loss(eff: Dictionary, cur_san: int = 70, cur_bond: int = 25) -> int:
	if eff.is_empty():
		return 0
	var direct_l: int = int(eff.get("bondLose", 0))
	if eff.has("chooseOne") and typeof(eff["chooseOne"]) == TYPE_ARRAY:
		var min_br: int = 9999
		var any_br: bool = false
		for co in eff["chooseOne"]:
			var cod: Dictionary = co
			if cod.has("minBond") and cur_bond < int(cod["minBond"]):
				continue
			if cod.has("minSanity") and cur_san < int(cod["minSanity"]):
				continue
			var br_eff: Dictionary = cod.get("effect", cod)
			if br_eff.has("sanitySpend") and cur_san < int(br_eff["sanitySpend"]):
				continue
			var bl_i: int = int(br_eff.get("bondLose", 0))
			if bl_i < min_br:
				min_br = bl_i
				any_br = true
		if any_br:
			direct_l += min_br
	return direct_l


func _is_bond_sacrifice_forbidden(engine: WhiteRoomEngine, player: Dictionary, _opp_pub: Dictionary, raw_loss: int, ctx: Dictionary) -> bool:
	if raw_loss <= 0:
		return false
	var cur_b: int = int(player.get("bond", 25))
	if cur_b <= 0:
		return false
	var n_rem: float = float(ctx["n_rem"])
	var rem_t: int = int(ctx["rem_tracks"])
	var has_bond_core: bool = _player_has_inplay_per_bond_card(engine, player)
	if not has_bond_core:
		return false

	if (n_rem <= 1.3 or rem_t <= 5) and cur_b >= 50:
		return true

	return false


func _generate_ranked_day_candidates(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary, include_jumpers: bool) -> Dictionary:
	var pid: String = String(player["id"])
	var cur_san: int = int(player["sanity"])
	var p_res: Dictionary = player["resources"]
	var cur_sta: int = int(p_res["stamina"])
	var n_rem: float = float(ctx["n_rem"])
	var rem_tracks: int = int(ctx["rem_tracks"])
	var lam: float = float(ctx["lambda"])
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
			var slot_bonus: float = 2.80 if (claimed_ms.size() == 2 or opp_threat_ms) else (1.75 if claimed_ms.size() == 1 else 1.35)
			if String(engine.state.get("mode", "solo")) == "solo":
				slot_bonus = 0.2 if rem_tracks == 0 else -0.8
			var ms_net: float = float(ms.get("vp", 4)) - ms_cost * lam + slot_bonus
			cands.append({"kind": "claim_milestone", "id": String(ms["id"]), "fast_vp": ms_net})
		elif include_jumpers and claimed_ms.size() < 3 and int(ms.get("current_value", 0)) >= int(ms.get("target_value", 99)) and cur_sta < int(ms_cost):
			var gap_ms: int = int(ms_cost) - cur_sta
			var need_dm: int = ceili(float(gap_ms) / float(sta_per_disc))
			var urgent_ms_race: bool = (claimed_ms.size() == 2 or opp_threat_ms or rem_tracks <= 2)
			var max_cnt_ms: int = 2 if (sta_per_disc == 1 and urgent_ms_race) else (0 if sta_per_disc == 1 else 2)
			if need_dm >= 1 and need_dm <= max_cnt_ms:
				var ranked_ms_d: Array[Dictionary] = _rank_disposable_hand_by_keep_loss(engine, player, opp_pub, ctx, "")
				if ranked_ms_d.size() >= need_dm:
					var loss_ms: float = 0.0
					var ids_ms: Array = []
					for ims in range(need_dm):
						loss_ms += float(ranked_ms_d[ims]["keep_loss"])
						ids_ms.append(String(ranked_ms_d[ims]["id"]))
					if loss_ms <= 1.85:
						jumpers.append({"kind": "batch_discard", "card_ids": ids_ms, "fast_vp": 2.4 - loss_ms})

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
			elif include_jumpers and n_rem >= 3.0 and int(ctx["hand_sta_demand"]) > cur_sta:
				jumpers.append({"kind": "redeem_tokens", "id": sk_id, "fast_vp": 0.1})
		elif sk_kind == "role_action":
			var r_eff: Dictionary = sk.get("effect", {})
			var r_vp: float = _score_effect_vp(engine, player, opp_pub, r_eff, ctx, "", false) - 0.16 * lam
			var r_draws: bool = int(r_eff.get("drawCards", 0)) > 0 or int(r_eff.get("lookTopPickOne", 0)) > 0
			if r_draws and _get_public_deck_available_count(engine) > 0:
				r_vp += 0.24
			if r_vp > -0.05:
				cands.append({"kind": "role_action", "id": sk_id, "fast_vp": r_vp, "is_draw_first": r_draws})
		elif sk_kind == "blue_action":
			var b_eff: Dictionary = sk.get("effect", {})
			var b_bl: int = _min_effect_bond_loss(b_eff, cur_san, int(player.get("bond", 25)))
			if _is_bond_sacrifice_forbidden(engine, player, opp_pub, b_bl, ctx):
				continue
			var b_vp: float = _score_effect_vp(engine, player, opp_pub, b_eff, ctx, sk_id, false) - 0.03 * lam
			var rsp_b: Dictionary = b_eff.get("resourcesSpend", {}) if typeof(b_eff.get("resourcesSpend")) == TYPE_DICTIONARY else {}
			var b_draws: bool = int(b_eff.get("drawCards", 0)) > 0 or int(b_eff.get("lookTopPickOne", 0)) > 0 or int(b_eff.get("salvageFromDiscard", 0)) > 0
			if b_draws and int(rsp_b.get("stamina", 0)) == 0 and _get_public_deck_available_count(engine) > 0:
				b_vp += 0.24
			if b_vp > 0.01:
				cands.append({"kind": "blue_action", "id": sk_id, "fast_vp": b_vp, "is_draw_first": b_draws})

	var opp_ctx_cached: Dictionary = {}

	# 3. 外围自主面板建常驻与访问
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
				var seats_pan: Array = p_info.get("seats", [])
				var rem_seats_pan: int = engine._get_panel_max_seats(pan_def) - seats_pan.size()
				var own_pan: int = engine._count_pid_in_seats(seats_pan, pid)
				var is_urgent_seat: bool = (
					(rem_seats_pan == 1 and own_pan == 0)
					or ((pan_id == "teacher_ye" or pan_id == "wooden_cabin") and seats_pan.size() >= 1 and own_pan == 0)
					or (pan_id == "teacher_ye" and int(tracks.get("authority", 0)) < int(engine._balance.get("authorityMax", 8)) and rem_tracks <= 5)
				)
				var cash_starve: bool = (n_rem >= 2.0) and (int(ctx["good_playable_cnt"]) >= 2) and (cur_sta - int(sta_c) < mini(12, int(ctx["hand_sta_demand"])))
				if not cash_starve or is_urgent_seat:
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
				if opp_ctx_cached.is_empty():
					if ctx.has("_opp_ctx"):
						opp_ctx_cached = ctx["_opp_ctx"]
					else:
						opp_ctx_cached = _build_eval_context(engine, opp_pub, player, ctx["public_discard"], true)
						ctx["_opp_ctx"] = opp_ctx_cached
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
				visit_cost_vp = maxf(idle_opp_v, 0.25)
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

	# 4. 手牌打出与欠费/差 1 步前置核心牌时间差跳板检测
	var g_scrap_now: float = float(sta_per_disc) * lam
	var is_post_escape_round: bool = (rem_tracks == 0)
	var best_sta_locked_early_gain: float = 0.0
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
		var imm_chk: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var c_bl: int = _min_effect_bond_loss(imm_chk, cur_san, int(player.get("bond", 25)))
		if _is_bond_sacrifice_forbidden(engine, player, opp_pub, c_bl, ctx):
			continue

		var chk: Dictionary = engine.can_play_card(pid, cid)
		if bool(chk["ok"]):
			var plan: Dictionary = _build_optimal_payment_plan(engine, player, cid, chk, ctx)
			var t_mode: String = String(chk.get("target_mode", "none"))
			if t_mode != "none":
				var outer_only: bool = (t_mode == "map_outer")
				var v_nodes: Array = engine._get_valid_next_map_nodes(engine.state, player, int(imm_chk.get("sanitySpend", 0)), outer_only, int(imm_chk.get("advanceAuthority", 0)))
				var nids_m: Array = []
				for nd_m in v_nodes:
					nids_m.append(String((nd_m as Dictionary)["id"]))
				var best_t_node: String = _pick_best_map_node_hard(engine, player, opp_pub, nids_m, int(imm_chk.get("advanceAuthority", 0)), ctx)
				if not best_t_node.is_empty():
					plan = plan.duplicate()
					plan["target_node_id"] = best_t_node

			var sur_vp: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
			var pas_c: Dictionary = card.get("passive", {}) if typeof(card.get("passive")) == TYPE_DICTIONARY else {}
			var c_draws: bool = int(imm_chk.get("drawCards", 0)) > 0 or int(imm_chk.get("lookTopPickOne", 0)) > 0
			var c_is_engine: bool = card.has("blueAction") or pas_c.has("globalCardDiscount") or pas_c.has("tagDiscounts") or pas_c.has("anyTagDiscounts") or pas_c.has("onPlayTagTriggers") or pas_c.has("psyRateBonus") or pas_c.has("trustRateBonus") or pas_c.has("onPlayMinCostDraw")
			var order_bonus: float = (0.28 if c_is_engine else 0.0) + (0.20 if (c_draws and int(plan.get("stamina", 0)) <= 4) else 0.0)
			var imm_sta: float = float((imm_chk.get("resourcesGain", {}) as Dictionary).get("stamina", 0)) if typeof(imm_chk.get("resourcesGain")) == TYPE_DICTIONARY else 0.0
			if imm_sta > float(plan.get("stamina", 0)) + 1.0:
				order_bonus += 0.26
			cands.append({
				"kind": "play_card",
				"id": cid,
				"plan": plan,
				"fast_vp": sur_vp + order_bonus,
				"tags": card.get("tags", []),
				"card_type": String(card.get("type", "green")),
				"adv_auth": int(imm_chk.get("advanceAuthority", 0)),
				"adv_chaos": int(imm_chk.get("advanceChaos", 0)),
				"is_draw_first": c_draws
			})
		elif include_jumpers:
			var req_chk: Dictionary = engine._check_card_requirements(engine.state, player, card)
			var san_ok: bool = cur_san > int(imm_chk.get("sanitySpend", 0))
			if bool(req_chk.get("ok", false)) and san_ok:
				var eff_cu: int = engine._get_effective_card_cost(player, card)
				var u_tags: Array = card.get("tags", [])
				var max_off: int = (int(p_res["psy"]) * int(ctx["psy_rate"]) if u_tags.has("psy") else 0) + (int(p_res["trust"]) * int(ctx["trust_rate"]) if u_tags.has("trust") else 0)
				var gap_u: int = maxi(0, eff_cu - max_off) - cur_sta
				var closes_last_step_u: bool = (
					rem_tracks == 1
					and (
						(int(imm_chk.get("advanceAuthority", 0)) > 0 and int(tracks.get("authority", 0)) < int(engine._balance.get("authorityMax", 8)))
						or (int(imm_chk.get("advanceChaos", 0)) > 0 and int(tracks.get("chaos", 0)) < int(engine._balance.get("chaosMax", 14)))
						or ((int(imm_chk.get("lightMapNodes", 0)) > 0 or int(imm_chk.get("lightOuterMapNodes", 0)) > 0) and int(tracks.get("route", 0)) < int(engine._balance.get("routeMax", 12)))
					)
				)
				var is_final_cast_u: bool = is_post_escape_round or closes_last_step_u
				var max_gap_allow: int = (mini(4, maxi(1, (player["hand"] as Array).size() - 1)) if is_final_cast_u else 2) if sta_per_disc == 1 else ((5 if is_final_cast_u else 3) * sta_per_disc)
				if gap_u >= 1 and gap_u <= max_gap_allow:
					var sur_u: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false)
					if sur_u > g_scrap_now + 0.15:
						var early_gain_u: float = 0.0
						if is_final_cast_u:
							early_gain_u = maxf(0.0, sur_u - g_scrap_now)
						else:
							var delta_1d_u: float = _compute_card_early_1day_delta_vp(engine, player, opp_pub, card, ctx)
							if delta_1d_u >= 0.30:
								early_gain_u = delta_1d_u + 0.16 * maxf(0.0, sur_u - g_scrap_now)
						if early_gain_u > best_sta_locked_early_gain:
							best_sta_locked_early_gain = early_gain_u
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
			var c_cost_vp: float = _score_sub_resource_spend_vp(engine, player, "clue", 4.0, ctx)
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
			ch_gain += float((ent_h["passive"] as Dictionary).get("onSchemeOrAdvanceChaosGainHazard", 0)) * _unit_resource_vp(engine, player, "hazard", ctx, true)
		var h_cost_vp: float = _score_sub_resource_spend_vp(engine, player, "hazard", 4.0, ctx)
		cands.append({"kind": "hazard_chaos", "fast_vp": ch_gain - h_cost_vp - 0.16 * lam})
		if include_jumpers and ((CHAOS_BONUS_STEPS.has(next_ch + 1) and not claimed_ch.has(next_ch + 1) and int(p_res["hazard"]) >= 8) or needed_one_step_chaos):
			jumpers.append({"kind": "hazard_chaos", "fast_vp": 1.2})

	# 6. 开启终局奖项（严格水位线 + 对手手牌厚度终局投影对比，杜绝低水位乱开劣势奖白送对手）
	var funded_cnt: int = (engine.state.get("fundedAwards", []) as Array).size()
	var cur_day: int = int(engine.state.get("day", 1))
	var day1_ban: bool = (cur_day <= 1 and rem_tracks > 10)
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
			elif not opp_pub.is_empty() and not day1_ban:
				var min_buf_aw: int = 8 if (cur_day >= 3 and f_cost <= 6.5) else (10 if (cur_day >= 4 and f_cost <= 12.5) else 14)
				var cash_safe_aw: bool = (rem_tracks <= 9) or (int(ctx["good_playable_cnt"]) == 0) or (cur_sta - int(f_cost) >= mini(min_buf_aw, int(ctx["hand_sta_demand"])))
				if not cash_safe_aw:
					continue
				var metric_a: String = String(aw["metric"])
				var op_v: int = int((aw.get("player_values", {}) as Dictionary).get(String(opp_pub["id"]), 0))
				var is_cap_m: bool = (metric_a == "bond_value" or metric_a == "sanity_value")
				var opp_frozen_end: bool = (rem_tracks == 0 and bool(opp_pub.get("passedToday", false)))
				if is_cap_m and op_v >= (100 if opp_frozen_end else 96):
					continue
				if cur_day == 2 and rem_tracks > 12 and is_cap_m and my_v < 95:
					continue

				var opp_reach_aw: int = 0 if opp_frozen_end else _estimate_opponent_award_reach(engine, opp_pub, metric_a, n_rem)
				var math_locked_win: bool = (opp_reach_aw == 0 and my_v > op_v and my_v > 0)
				if not opp_frozen_end and not math_locked_win:
					var waterline_ok: bool = true
					match metric_a:
						"sanity_value":
							waterline_ok = my_v >= (76 if f_cost <= 6.5 else 80)
						"bond_value":
							waterline_ok = my_v >= (65 if f_cost <= 6.5 else 74)
						"truth_tags":
							waterline_ok = my_v >= (4 if f_cost <= 6.5 else 5)
						"item_outside_tags":
							waterline_ok = my_v >= (5 if f_cost <= 6.5 else 6)
						"settled_events":
							waterline_ok = my_v >= (4 if f_cost <= 6.5 else 5)
						"algebraic_attributes":
							waterline_ok = my_v >= (15 if f_cost <= 6.5 else 19)
						"autonomy_seats":
							waterline_ok = my_v >= 3
						"inner_lit_nodes":
							waterline_ok = my_v >= 3
					if not waterline_ok:
						continue
					if is_cap_m and my_v < 100:
						var opp_proj_cap: float = float(op_v) + _estimate_expected_metric_growth(engine, opp_pub, metric_a, n_rem, false)
						if opp_proj_cap >= 96.0:
							continue

				var min_lead: int = 1
				if not opp_frozen_end and not math_locked_win and not (is_cap_m and my_v >= 100):
					if is_cap_m:
						min_lead = 15 if n_rem >= 1.6 else 10
					elif cur_day == 2 and rem_tracks > 12:
						min_lead = 2
					else:
						min_lead = 2 if n_rem >= 2.2 else 1
				var time_ok: bool = false
				var min_p_win: float = 0.72
				var min_ev_net: float = 0.22
				var slot_bonus_aw: float = 1.35 if funded_cnt == 2 else 0.95
				if f_cost <= 6.5:
					time_ok = true
					min_p_win = 0.76 if (cur_day == 2 and rem_tracks > 12) else 0.72
					min_ev_net = 0.25
				elif f_cost <= 12.5:
					time_ok = (cur_day >= 3 or n_rem <= 3.0 or rem_tracks <= 17)
					min_p_win = 0.75
					min_ev_net = 0.22
				else:
					time_ok = (n_rem <= 2.2 or rem_tracks <= 12 or opp_frozen_end)
					min_p_win = 0.78
					min_ev_net = 0.22
				if not time_ok or my_v < op_v + min_lead or my_v <= 0:
					continue
				var aw_probs: Dictionary = _evaluate_award_win_probs(engine, player, opp_pub, metric_a, my_v, n_rem)
				var p_win_est: float = float(aw_probs["p_win"])
				var p_lose_est: float = float(aw_probs["p_lose"])
				var net_diff_gain: float = 4.0 * (p_win_est - p_lose_est) + slot_bonus_aw - f_cost * lam
				var capped_unbeaten_ok: bool = is_cap_m and my_v >= 100 and p_win_est >= 0.62
				if (p_win_est >= min_p_win or capped_unbeaten_ok or math_locked_win) and net_diff_gain >= min_ev_net:
					cands.append({"kind": "fund_award", "id": String(aw["id"]), "fast_vp": net_diff_gain})

	# 7. 标准行动（满轨主动贴贴锁奖、手牌偏薄优势方果断关门 & 潜力落后最后 3 格禁苦力推轨）
	var pot_lead_now: float = _estimate_total_potential_lead_vp(engine, player, opp_pub, ctx) if (String(engine.state.get("mode", "solo")) != "solo" and not opp_pub.is_empty()) else 0.0
	var pace_now_std: float = _compute_single_track_pace_vp(engine, player, opp_pub, ctx)
	var block_std_track_push: bool = (String(engine.state.get("mode", "solo")) != "solo" and not opp_pub.is_empty() and rem_tracks <= 3 and pot_lead_now < -2.5 and pace_now_std < 0.0)

	for st_item in engine.get_standard_actions_status(pid):
		if not bool(st_item["ok"]):
			continue
		var s_key: String = String(st_item["key"])
		var s_cost: float = float(st_item["cost"])
		if s_key == "cuddle":
			var b0: int = int(player["bond"])
			if b0 >= 100:
				continue
			var b1: int = mini(100, b0 + 15)
			var cud_vp: float = 0.0
			for pb_id in (player.get("inPlayGreens", []) as Array) + (player.get("inPlayBlues", []) as Array):
				var pb_d: Dictionary = (engine._cards_by_id.get(String(pb_id), {}) as Dictionary).get("vp", {})
				if typeof(pb_d) == TYPE_DICTIONARY and int(pb_d.get("perBond", 0)) > 0:
					var div_c: int = int(pb_d["perBond"])
					cud_vp += float((int(b1 / div_c) - int(b0 / div_c)) * int(pb_d.get("multiplier", 1)))
			if _is_award_funded(engine, "aw_bond"):
				if String(engine.state.get("mode", "solo")) == "solo":
					if b0 < 75 and b1 >= 75:
						cud_vp += 4.0
				elif not opp_pub.is_empty():
					var op_b: int = int(opp_pub.get("bond", 0))
					var opp_passed_c: bool = bool(opp_pub.get("passedToday", false))
					if opp_passed_c:
						if b0 < op_b and b1 > op_b:
							cud_vp += 8.0
						elif (b0 < op_b and b1 == op_b) or (b0 == op_b and b1 > op_b):
							cud_vp += 4.0
					else:
						var opp_b_reach: int = _estimate_opponent_award_reach(engine, opp_pub, "bond_value", n_rem)
						if mini(100, op_b + opp_b_reach) >= b0:
							var p0_d: Dictionary = _evaluate_award_win_probs(engine, player, opp_pub, "bond_value", b0, n_rem)
							var p1_d: Dictionary = _evaluate_award_win_probs(engine, player, opp_pub, "bond_value", b1, n_rem)
							var lock_gain: float = 8.0 * (float(p1_d["p_win"]) - float(p0_d["p_win"])) + 4.0 * (float(p1_d["p_tie"]) - float(p0_d["p_tie"]))
							cud_vp += maxf(0.0, lock_gain)
							if b1 == 100 and b0 < 100:
								cud_vp += 0.65
			if cud_vp > s_cost * lam:
				cands.append({"kind": "standard_action", "id": "cuddle", "fast_vp": cud_vp - s_cost * lam})
		elif s_key == "meditate":
			var med_gain: float = float(mini(100 - cur_san, 15)) * float(ctx["w_san"])
			if cur_san < 16 or med_gain > s_cost * lam + 0.15:
				cands.append({"kind": "standard_action", "id": "meditate", "fast_vp": med_gain - s_cost * lam})
		elif s_key == "cooperate_exp":
			if block_std_track_push:
				continue
			var cur_auth_s: int = int(tracks["authority"])
			var ring_unlock_b: float = 0.85 if ((cur_auth_s == 2 or cur_auth_s == 5) and int(tracks["route"]) < int(engine._balance.get("routeMax", 12))) else 0.0
			var coop_v: float = 1.0 + n_rem * float(ctx["future_lambda"]) + ring_unlock_b + pace_now_std - s_cost * lam - 0.14 * lam
			if int(ctx["good_playable_cnt"]) == 0 or rem_tracks <= 4 or needed_one_step_auth or ring_unlock_b > 0.0 or coop_v > 0.35:
				cands.append({"kind": "standard_action", "id": "cooperate_exp", "fast_vp": coop_v})
		elif s_key == "sabotage":
			if block_std_track_push:
				continue
			var next_cs: int = int(tracks["chaos"]) + 1
			var sab_v: float = 1.0 + n_rem * float(ctx["future_lambda"]) + pace_now_std - s_cost * lam - 0.14 * lam
			if CHAOS_BONUS_STEPS.has(next_cs) and not (engine.state.get("claimedChaosSteps", []) as Array).has(next_cs):
				sab_v += _chaos_step_bonus_vp(engine, next_cs, ctx)
			if int(ctx["good_playable_cnt"]) == 0 or rem_tracks <= 4 or CHAOS_BONUS_STEPS.has(next_cs) or sab_v > 0.35:
				cands.append({"kind": "standard_action", "id": "sabotage", "fast_vp": sab_v})
		elif s_key == "scout_route":
			if block_std_track_push:
				continue
			var v_sn: Array[String] = engine.get_legal_map_nodes(pid, false)
			var best_sn: String = _pick_best_map_node_hard(engine, player, opp_pub, v_sn, 0, ctx)
			if not best_sn.is_empty():
				var sn_v: float = _score_map_node_vp(engine, player, opp_pub, best_sn, 0, ctx) - s_cost * lam - 0.14 * lam
				if int(ctx["good_playable_cnt"]) == 0 or rem_tracks <= 4 or sn_v > 0.30:
					cands.append({"kind": "standard_action", "id": "scout_route", "node_id": best_sn, "fast_vp": sn_v})
		elif s_key == "act_cute":
			var cur_free: int = int((player["attributes"] as Dictionary).get("freedom", 0))
			if n_rem >= 4.2 and cur_free == 0 and int(ctx["good_playable_cnt"]) == 0:
				var free_sta: float = _integrate_attribute_nightly_sta(engine, player, "freedom", cur_free, 1, ctx)
				var cute_v: float = free_sta * n_rem * float(ctx["future_lambda"]) - s_cost * lam - 0.18 * lam
				if cute_v > 0.05:
					cands.append({"kind": "standard_action", "id": "act_cute", "fast_vp": cute_v})

	# 8. 批量舍弃手牌（严格按早拍 1 天时间差增量 vs 未来购买力预算下保留期权净损失精算）
	var ranked_disc: Array[Dictionary] = _rank_disposable_hand_by_keep_loss(engine, player, opp_pub, ctx, best_sta_locked_id)
	if sta_per_disc >= 2:
		var pure_overflow_ids: Array = []
		for d_ent in ranked_disc:
			if bool(d_ent["dead"]) or float(d_ent["p_budget"]) <= 0.12 or float(d_ent["pi_full_plus"]) <= 0.05:
				pure_overflow_ids.append(String(d_ent["id"]))
				if pure_overflow_ids.size() >= 3:
					break
		if pure_overflow_ids.size() >= 1 and cur_sta <= 16:
			cands.append({"kind": "batch_discard", "card_ids": pure_overflow_ids, "fast_vp": 0.32 * float(pure_overflow_ids.size())})

	if include_jumpers and best_sta_locked_id != "" and best_sta_locked_early_gain > 0.22 and best_sta_locked_gap < 999:
		var need_sell_k: int = ceili(float(best_sta_locked_gap) / float(sta_per_disc))
		if ranked_disc.size() >= need_sell_k:
			var sum_keep_loss: float = 0.0
			var sell_batch_ids: Array = []
			for k_i in range(need_sell_k):
				sum_keep_loss += float(ranked_disc[k_i]["keep_loss"])
				sell_batch_ids.append(String(ranked_disc[k_i]["id"]))
			if best_sta_locked_early_gain > sum_keep_loss + 0.22:
				jumpers.append({"kind": "batch_discard", "card_ids": sell_batch_ids, "fast_vp": best_sta_locked_early_gain - sum_keep_loss})

	# 三轨全满终局清仓（仅清理无法打出或净负收益的死牌，变现用于贴贴、里程碑或对手已停牌时的同分体力破平）
	if rem_tracks == 0:
		var unplayable_end: Array = []
		for hid_e in player["hand"]:
			var hs_e: String = String(hid_e)
			if not bool(engine.can_play_card(pid, hs_e).get("ok", false)):
				unplayable_end.append(hs_e)
			elif _evaluate_card_net_surplus_vp(engine, player, opp_pub, hs_e, ctx, false) <= 0.0:
				unplayable_end.append(hs_e)
		if not unplayable_end.is_empty():
			var want_cuddle: bool = int(player["bond"]) < 100 and (_is_award_funded(engine, "aw_bond") or _player_has_inplay_per_bond_card(engine, player))
			var want_ms: bool = (engine.state.get("claimedMilestones", []) as Array).size() < 3 and cur_sta < 8 and cur_sta + unplayable_end.size() * sta_per_disc >= 8
			if (want_cuddle and cur_sta < 10 and cur_sta + unplayable_end.size() * sta_per_disc >= 10) or want_ms:
				cands.append({"kind": "batch_discard", "card_ids": unplayable_end, "fast_vp": 0.45})
			elif not opp_pub.is_empty() and bool(opp_pub.get("passedToday", false)) and cands.is_empty():
				var my_sc_tie: int = int(round(_fast_raw_score_vp(engine, player)))
				var op_sc_tie: int = int(round(_fast_raw_score_vp(engine, opp_pub)))
				var op_sta_tie: int = int((opp_pub.get("resources", {}) as Dictionary).get("stamina", 0))
				if my_sc_tie == op_sc_tie and cur_sta <= op_sta_tie and cur_sta + unplayable_end.size() * sta_per_disc > op_sta_tie:
					var need_tie_d: int = mini(unplayable_end.size(), ceili(float(op_sta_tie - cur_sta + 1) / float(sta_per_disc)))
					cands.append({"kind": "batch_discard", "card_ids": unplayable_end.slice(0, need_tie_d), "fast_vp": 0.25})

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


func _rank_disposable_hand_by_keep_loss(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary, exclude_cid: String = "") -> Array[Dictionary]:
	var pid: String = String(player["id"])
	var rem_t: int = int(ctx["rem_tracks"])
	var lam: float = float(ctx["lambda"])
	var g_scrap_now: float = float(maxi(1, engine._get_discard_card_stamina_gain(player))) * lam
	var h_prof: Dictionary = _compute_hand_keep_profile_cached(engine, player, opp_pub, ctx)
	var opp_ctx_d: Dictionary = {}
	var has_opp_cab: bool = false
	if not opp_pub.is_empty() and String(engine.state.get("mode", "solo")) != "solo":
		var cab_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("wooden_cabin", {})
		has_opp_cab = engine._count_pid_in_seats(cab_st.get("seats", []), String(opp_pub.get("id", ""))) > 0
		if has_opp_cab:
			if ctx.has("_opp_ctx"):
				opp_ctx_d = ctx["_opp_ctx"]
			else:
				opp_ctx_d = _build_eval_context(engine, opp_pub, player, ctx["public_discard"], true)
				ctx["_opp_ctx"] = opp_ctx_d

	var out: Array[Dictionary] = []
	for ent_raw in h_prof["cards"]:
		var ent: Dictionary = ent_raw
		var cid: String = String(ent["id"])
		if cid == exclude_cid:
			continue
		if rem_t == 0 and bool(engine.can_play_card(pid, cid).get("ok", false)):
			if _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false) > 0.05:
				continue
		var feed_l: float = _compute_cabin_feed_loss_vp(engine, player, opp_pub, cid, opp_ctx_d) if has_opp_cab else 0.0
		var keep_loss: float = maxf(0.0, float(ent["v_hand"]) - g_scrap_now) + feed_l
		out.append({
			"id": cid,
			"keep_loss": keep_loss,
			"p_budget": float(ent["p_budget"]),
			"pi_full_plus": float(ent["pi_full_plus"]),
			"dead": bool(ent["dead"])
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["keep_loss"]) < float(b["keep_loss"])
	)
	return out


func _rank_disposable_hand_cards(engine: WhiteRoomEngine, player: Dictionary, opp_pub: Dictionary, ctx: Dictionary, max_surplus_vp: float) -> Array[String]:
	var ranked: Array[Dictionary] = _rank_disposable_hand_by_keep_loss(engine, player, opp_pub, ctx, "")
	var out: Array[String] = []
	for it in ranked:
		var cid: String = String(it["id"])
		if _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, ctx, false) <= max_surplus_vp:
			out.append(cid)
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
	var used_bare_discard: bool = false
	var step_guard: int = 0
	var max_steps: int = 10 if opp_passed else (2 - int(player.get("actionsTakenThisTurn", 0)) + 1)

	while step_guard < max_steps and sim.get_phase() == "day_action" and sim.get_active_player_id() == pid:
		step_guard += 1
		var me_sim: Dictionary = sim.get_player(pid)
		var opp_sim: Dictionary = _build_public_opponent_view(sim, pid)
		var rem_now: int = _remaining_track_steps(sim)
		var chosen_step: Dictionary = {}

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
		if String(chosen_step.get("kind", "")) == "batch_discard" and sim._get_discard_card_stamina_gain(me_sim) == 1:
			used_bare_discard = true
		if not _simulate_action_and_resolve_prompts(sim, pid, chosen_step, public_discard_snap):
			break
		if first_action.is_empty():
			first_action = chosen_step

	if first_action.is_empty() or _remaining_track_steps(sim) > 0:
		return {}
	if used_bare_discard and rem_tracks > 2:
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

	var me_end: Dictionary = sim.get_player(pid)
	var opp_end: Dictionary = _build_public_opponent_view(sim, pid)
	var opp_ctx_end: Dictionary = _build_eval_context(sim, opp_end, me_end, public_discard_snap, true)
	var opp_burst: int = _estimate_opponent_endgame_upside(sim, me_end, opp_end, opp_ctx_end) + 1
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
		var c_bl: int = _min_effect_bond_loss(imm, int(me.get("sanity", 70)), int(me.get("bond", 25)))
		if _is_bond_sacrifice_forbidden(sim, me, opp_pub, c_bl, ctx):
			continue
		var steps_pushed: int = 0
		if need_a and int(imm.get("advanceAuthority", 0)) > 0:
			steps_pushed += mini(int(imm["advanceAuthority"]), int(sim._balance.get("authorityMax", 8)) - int(tracks["authority"]))
		if need_c and int(imm.get("advanceChaos", 0)) > 0:
			steps_pushed += mini(int(imm["advanceChaos"]), int(sim._balance.get("chaosMax", 14)) - int(tracks["chaos"]))
		if need_r and (int(imm.get("lightMapNodes", 0)) > 0 or int(imm.get("lightOuterMapNodes", 0)) > 0):
			steps_pushed += 1
		if steps_pushed > 0:
			var plan: Dictionary = _build_optimal_payment_plan(sim, me, cid, chk, ctx)
			var t_mode: String = String(chk.get("target_mode", "none"))
			if t_mode != "none":
				var outer_only: bool = (t_mode == "map_outer")
				var v_nodes: Array = sim._get_valid_next_map_nodes(sim.state, me, int(imm.get("sanitySpend", 0)), outer_only, int(imm.get("advanceAuthority", 0)))
				var nids_m: Array = []
				for nd_m in v_nodes:
					nids_m.append(String((nd_m as Dictionary)["id"]))
				var best_t_node: String = _pick_best_map_node_hard(sim, me, opp_pub, nids_m, int(imm.get("advanceAuthority", 0)), ctx)
				if not best_t_node.is_empty():
					plan = plan.duplicate()
					plan["target_node_id"] = best_t_node
			var eff_v: float = float(steps_pushed) * 4.0 + float(sim._calculate_card_vp(me, cdef, sim.state)) - float(plan.get("stamina", 0)) * 0.20
			if eff_v > best_card_eff:
				best_card_eff = eff_v
				best_card_step = {"kind": "play_card", "id": cid, "plan": plan}
	if not best_card_step.is_empty():
		return best_card_step

	if need_a:
		var p_ye: Dictionary = sim.get_panel_action_info(pid, "teacher_ye")
		if bool(p_ye.get("ok", false)):
			if bool(p_ye.get("can_build_seat_primary", false)):
				return {"kind": "build_seat", "id": "teacher_ye", "pay_mode": "primary"}
			if bool(p_ye.get("can_build_seat_stamina", false)):
				return {"kind": "build_seat", "id": "teacher_ye", "pay_mode": "stamina"}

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
	if min_push_sta < 99 and cur_sta < min_push_sta and _remaining_track_steps(sim) <= 2:
		var low_end: Array[String] = _rank_disposable_hand_cards(sim, me, opp_pub, ctx, 99.0)
		var need_d: int = ceili(float(min_push_sta - cur_sta) / float(g_disc))
		if low_end.size() >= need_d and need_d >= 1:
			return {"kind": "batch_discard", "card_ids": low_end.slice(0, need_d)}

	return {}


func _pick_best_post_escape_vp_step(sim: WhiteRoomEngine, me: Dictionary, opp_pub: Dictionary, public_discard_snap: Array) -> Dictionary:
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

	if cands.size() == 1 and jumpers.is_empty() and float((cands[0] as Dictionary).get("fast_vp", -1.0)) >= 0.30 and int(ctx["rem_tracks"]) > 3:
		var solo_cand: Dictionary = (cands[0] as Dictionary).duplicate(true)
		solo_cand["valid"] = true
		solo_cand["fallbacks"] = []
		return solo_cand

	if not cands.is_empty() and jumpers.is_empty() and int(ctx["rem_tracks"]) > 3:
		var top0: Dictionary = cands[0]
		var top0_k: String = String(top0.get("kind", ""))
		if bool(top0.get("is_draw_first", false)) and (top0_k == "role_action" or top0_k == "blue_action") and float(top0.get("fast_vp", 0.0)) >= 0.80:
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
		var is_bare_disc_s1: bool = String(step1.get("kind", "")) == "batch_discard" and engine._get_discard_card_stamina_gain(player) == 1
		var bare_pen_s1: float = 0.22
		var branch_best: float = (eval1 - bare_pen_s1) if (is_bare_disc_s1 and int(ctx["rem_tracks"]) > 0 and cur_san_safe(player)) else eval1

		var is_free_redeem: bool = String(step1.get("kind", "")) == "redeem_tokens"
		var is_jumper_s1: bool = jumper_sigs.has(_action_signature(step1)) or is_free_redeem
		var dominated_s1: bool = (not is_jumper_s1) and (best_total_eval > -9000.0) and (eval1 < best_total_eval - 3.6)
		var still_my_turn: bool = (not dominated_s1) and sim1.get_phase() == "day_action" and sim1.get_active_player_id() == pid and not bool(sim1.get_player(pid).get("passedToday", false))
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
				if is_bare_disc_s1 and String(step2.get("kind", "")) == "fund_award":
					continue
				if float(step2.get("fast_vp", -1.0)) < -0.10:
					break
				var sim2: WhiteRoomEngine = _fork_blind_virtual_engine(sim1, pid)
				sim2.sim_blind_events = sim1.sim_blind_events.duplicate(true)
				(sim2.state["discardPile"] as Array).append_array(sim1.state.get("discardPile", []))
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
	if best_total_eval < pass_eval - 0.08 and best_fast < 0.08:
		return {"valid": true, "kind": "pass_turn"}
	if int(ctx["rem_tracks"]) <= 2 and best_total_eval < pass_eval - 65.0:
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


func cur_san_safe(p: Dictionary) -> bool:
	return int(p.get("sanity", 70)) > 0


# ==================== 待决子步骤智能响应 ====================

func _decide_prompt(engine: WhiteRoomEngine, player: Dictionary, prompt: Dictionary, public_discard_override: Array = []) -> Dictionary:
	var pid: String = String(player["id"])
	var opp_pub: Dictionary = _build_public_opponent_view(engine, pid)
	var ctx: Dictionary = _build_eval_context(engine, player, opp_pub, public_discard_override)
	var opp_ctx: Dictionary = _build_eval_context(engine, opp_pub, player, public_discard_override, true) if not opp_pub.is_empty() else {}
	var p_kind: String = String(prompt.get("kind", ""))
	var payload: Dictionary = {}

	if p_kind == "discard_hand":
		var need_cnt: int = int(prompt.get("count", 1))
		var scored_h: Array[Dictionary] = []
		for raw_cid in player["hand"]:
			var cs: String = String(raw_cid)
			var sur: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cs, ctx, false)
			var feed_l: float = _compute_cabin_feed_loss_vp(engine, player, opp_pub, cs, opp_ctx)
			scored_h.append({"id": cs, "keep_v": sur + feed_l})
		scored_h.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["keep_v"]) < float(b["keep_v"])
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
			if p_kind == "salvage_discard" and not opp_pub.is_empty():
				sc += _compute_cabin_feed_loss_vp(engine, player, opp_pub, cs2, opp_ctx) * 0.45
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
			var sur_me: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, csb, ctx, false)
			var feed_b: float = _compute_cabin_feed_loss_vp(engine, player, opp_pub, csb, opp_ctx)
			scored_b.append({"id": csb, "sur": sur_me + feed_b})
		scored_b.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["sur"]) > float(b["sur"])
		)
		var buy_list: Array = []
		var reserve_s: int = mini(8, int(ctx["hand_sta_demand"]))
		for item in scored_b:
			var sur_b: float = float(item["sur"])
			var buy_thresh: float = float(b_cost) * lam * (0.38 if rem_sta - b_cost >= reserve_s else 0.85)
			if rem_sta >= b_cost and (sur_b > buy_thresh or sur_b >= 1.6):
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
		var found_safe_o: bool = false
		for o in opts:
			var od: Dictionary = o
			var o_eff: Dictionary = od.get("effect", {})
			var o_bl: int = int(o_eff.get("bondLose", 0))
			var is_forbid_o: bool = _is_bond_sacrifice_forbidden(engine, player, opp_pub, o_bl, ctx)
			if is_forbid_o and found_safe_o:
				continue
			var ov: float = _score_effect_vp(engine, player, opp_pub, o_eff, ctx, "", false) - (50.0 if is_forbid_o else 0.0)
			if (not is_forbid_o and not found_safe_o) or ov > best_ov:
				best_ov = ov
				best_oid = String(od["id"])
				if not is_forbid_o:
					found_safe_o = true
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


# ==================== 轮抽扣牌、已知十卡选角配装与晨间买满防喂 ====================

func _solve_draft_minimax_subgame(entries: Array[Dictionary], mask: int, my_turn: bool, memo: Dictionary) -> float:
	if mask == 0:
		return 0.0
	var key: int = (mask << 1) | (1 if my_turn else 0)
	if memo.has(key):
		return float(memo[key])
	var best_v: float = -99999.0 if my_turn else 99999.0
	var n: int = entries.size()
	for i in range(n):
		var bit: int = 1 << i
		if (mask & bit) == 0:
			continue
		var rem_mask: int = mask ^ bit
		var child_v: float = _solve_draft_minimax_subgame(entries, rem_mask, not my_turn, memo)
		var ent_i: Dictionary = entries[i]
		if my_turn:
			var v_me: float = float(ent_i["g_me"]) + child_v
			if v_me > best_v:
				best_v = v_me
		else:
			var v_opp: float = -float(ent_i["g_opp"]) + child_v
			if v_opp < best_v:
				best_v = v_opp
	memo[key] = best_v
	return best_v


func _decide_card_draft(engine: WhiteRoomEngine, player: Dictionary, phase: String) -> Dictionary:
	var pid: String = String(player["id"])
	var pack: Array = player["draftPack"]
	var pack_sz: int = pack.size()
	var is_setup: bool = phase != "morning_draft"
	var opp_pub: Dictionary = _build_public_opponent_view(engine, pid)
	var my_ctx: Dictionary = _build_eval_context(engine, player, opp_pub)
	var my_lam: float = _base_lambda_at_nights(5.35) if is_setup else float(my_ctx["lambda"])
	var my_buy_floor: float = 3.0 * my_lam

	var has_public_opp: bool = (not is_setup) and (not opp_pub.is_empty()) and pack_sz >= 2
	var opp_ctx: Dictionary = {}
	var opp_buy_floor: float = 0.65
	var opp_has_cab_d: bool = false
	var opp_sta: int = 15
	var opp_psy_cap: int = 0
	var opp_tr_cap: int = 0
	if has_public_opp:
		opp_ctx = _build_eval_context(engine, opp_pub, player, [], true)
		opp_buy_floor = 3.0 * float(opp_ctx["lambda"])
		var opp_res_d: Dictionary = opp_pub.get("resources", {})
		opp_sta = int(opp_res_d.get("stamina", 15))
		opp_psy_cap = int(opp_res_d.get("psy", 0)) * int(opp_ctx["psy_rate"])
		opp_tr_cap = int(opp_res_d.get("trust", 0)) * int(opp_ctx["trust_rate"])
		var cab_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("wooden_cabin", {})
		opp_has_cab_d = engine._count_pid_in_seats(cab_st.get("seats", []), String(opp_pub.get("id", ""))) > 0

	var my_hand_sz_d: int = (player.get("hand", []) as Array).size() + (player.get("morningCandidates", []) as Array).size()
	var my_sta_d: int = int((player.get("resources", {}) as Dictionary).get("stamina", 20))
	var my_buy_mult_d: float = 0.45 if is_setup else clampf(0.52 + 0.07 * float(maxi(0, my_hand_sz_d - 3)) - clampf(float(my_sta_d - 24) * 0.015, 0.0, 0.20), 0.42, 0.96)
	var n_rem_d: float = 5.35 if is_setup else float(my_ctx["n_rem"])

	var entries: Array[Dictionary] = []
	var best_u_me_in_pack: float = 0.0
	for raw_cid in pack:
		var cid: String = String(raw_cid)
		var cdef_d: Dictionary = engine._cards_by_id.get(cid, {})
		var pi_me: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cid, my_ctx, is_setup)
		if is_setup:
			pi_me += _setup_draft_role_synergy_vp(engine, player, cid)
			var imm_sd: Dictionary = cdef_d.get("immediateEffect", {}) if typeof(cdef_d.get("immediateEffect")) == TYPE_DICTIONARY else {}
			var req_sd: Dictionary = cdef_d.get("requirements", {}) if typeof(cdef_d.get("requirements")) == TYPE_DICTIONARY else {}
			if req_sd.is_empty() and (cdef_d.has("passive") or cdef_d.has("blueAction") or imm_sd.has("attributes")):
				pi_me += 0.25
		var dt_u_me: float = _estimate_card_unlock_wait_nights(engine, player, cdef_d, n_rem_d, is_setup, my_ctx)
		var dead_me: bool = (not is_setup) and ((int(my_ctx["rem_tracks"]) == 0 and dt_u_me > 0.01) or dt_u_me > n_rem_d + 0.40 or dt_u_me >= 90.0)
		var u_me: float = 0.0 if dead_me else maxf(0.0, pi_me - my_buy_floor * my_buy_mult_d)
		if u_me > best_u_me_in_pack:
			best_u_me_in_pack = u_me

		var u_opp: float = 0.0
		if has_public_opp:
			var pi_opp: float = _evaluate_card_net_surplus_vp(engine, opp_pub, player, cid, opp_ctx, false)
			var c_tgs_o: Array = cdef_d.get("tags", [])
			var eff_c_opp: int = engine._get_effective_card_cost(opp_pub, cdef_d)
			var opp_off_c: int = (opp_psy_cap if c_tgs_o.has("psy") else 0) + (opp_tr_cap if c_tgs_o.has("trust") else 0)
			var p_afford_opp_c: float = 0.75
			if opp_sta < 3:
				p_afford_opp_c = 0.65 if opp_has_cab_d else 0.22
			elif (opp_sta - 3 + opp_off_c) >= eff_c_opp:
				p_afford_opp_c = 1.00
				if bool(engine._check_card_requirements(engine.state, opp_pub, cdef_d).get("ok", false)):
					pi_opp += 0.35
			else:
				p_afford_opp_c = clampf(float(opp_sta + int(opp_off_c / 3) - 2) / 11.0, 0.48, 0.96)
			u_opp = p_afford_opp_c * maxf(0.0, pi_opp - opp_buy_floor * 0.48)
		entries.append({"id": cid, "pi_me": pi_me, "u_me": u_me, "u_opp": u_opp})

	# 晨间轮抽精确四人包博弈逆向归纳（自动识别安全回传轮次牌 + 中后期或自身无刚需引擎时精准扣下对手爆分核心）
	var opp_w_draft: float = 0.74 if (n_rem_d <= 2.1 or best_u_me_in_pack <= 1.25) else 0.56
	for ent_w in entries:
		var u_m_w: float = float(ent_w["u_me"])
		var u_o_w: float = float(ent_w["u_opp"])
		var pi_m_w: float = float(ent_w["pi_me"])
		var g_o_eff: float = opp_w_draft * u_o_w
		var cab_leak_w: float = (0.42 * g_o_eff) if (opp_has_cab_d and u_m_w <= 0.02) else 0.0
		var g_m_eff: float = (u_m_w + pi_m_w * 0.03) if u_m_w > 0.0 else (-cab_leak_w - (0.35 if (n_rem_d > 2.2 and best_u_me_in_pack >= 1.35) else 0.0))
		ent_w["g_me"] = g_m_eff
		ent_w["g_opp"] = g_o_eff

	var best_cid: String = String(pack[0])
	var best_sc: float = -99999.0

	if has_public_opp and pack_sz <= 5:
		var full_mask: int = (1 << pack_sz) - 1
		var sub_memo: Dictionary = {}
		for i in range(pack_sz):
			var bit: int = 1 << i
			var ent_m: Dictionary = entries[i]
			var sc_m: float = float(ent_m["g_me"]) + _solve_draft_minimax_subgame(entries, full_mask ^ bit, false, sub_memo)
			if sc_m > best_sc:
				best_sc = sc_m
				best_cid = String(ent_m["id"])
	else:
		for ent in entries:
			var total_sc: float = float(ent["u_me"]) + float(ent["pi_me"]) * 0.05
			if total_sc > best_sc:
				best_sc = total_sc
				best_cid = String(ent["id"])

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
	var w_r: float = 0.40
	if r_pool.is_empty():
		r_pool = player.get("initialDealtRoles", [])
		w_r = 0.24

	var syn_scores: Array[float] = []
	for raw_r in r_pool:
		var rid: String = String(raw_r)
		var syn: float = 0.0
		if rid == "R01" and c_tags.has("truth"):
			syn = 0.95
		elif rid == "R02" and (c_tags.has("psy") or c_tags.has("bond")):
			syn = 1.00
		elif rid == "R03":
			var imm: Dictionary = card.get("immediateEffect", {}) if typeof(card.get("immediateEffect")) == TYPE_DICTIONARY else {}
			var ba: Dictionary = card.get("blueAction", {}) if typeof(card.get("blueAction")) == TYPE_DICTIONARY else {}
			if int(imm.get("sanitySpend", 0)) > 0 or int(ba.get("sanitySpend", 0)) > 0:
				syn = 1.05
		elif rid == "R04" and c_tags.has("psy"):
			syn = 0.80
		elif rid == "R05" and c_tags.has("trust"):
			syn = 1.00
		elif rid == "R06" and c_tags.has("scheme"):
			syn = 0.92
		elif rid == "R07" and c_tags.has("outside"):
			syn = 1.05
		elif rid == "R08" and (c_tags.has("item") or c_tags.has("place")):
			syn = 0.95
		if syn > 0.0:
			syn_scores.append(syn)

	if syn_scores.is_empty():
		return 0.0
	syn_scores.sort()
	var top1: float = syn_scores[syn_scores.size() - 1]
	var top2: float = syn_scores[syn_scores.size() - 2] if (bool(engine.state.get("dualRoleMode", false)) and syn_scores.size() >= 2) else 0.0
	return (top1 + 0.45 * top2) * w_r


func _apply_setup_deferred_effects_for_eval(engine: WhiteRoomEngine, p_sim: Dictionary, talent_ids: Array, ctx_base: Dictionary) -> float:
	var pid: String = String(p_sim.get("id", "p2"))
	var lam: float = float(ctx_base["lambda"])
	var f_lam: float = float(ctx_base["future_lambda"])
	var n_rem: float = float(ctx_base["n_rem"])
	var s_draw: float = float(ctx_base["s_draw"])
	var deferred_vp: float = 0.0
	var p_attrs: Dictionary = p_sim["attributes"]
	var p_res: Dictionary = p_sim["resources"]
	var b_tags: Array = p_sim["bonusTags"]
	var d_cards: Array = p_sim.get("draftedCards", [])

	for raw_tid in talent_ids:
		var tid: String = String(raw_tid)
		if not engine._talents_by_id.has(tid):
			continue
		var eff: Dictionary = engine._talents_by_id[tid].get("effect", {})

		if int(eff.get("advanceAuthority", 0)) > 0:
			var auth_hits: int = 0
			for cid_a in d_cards:
				var req_a: Dictionary = (engine._cards_by_id.get(String(cid_a), {}) as Dictionary).get("requirements", {})
				if typeof(req_a) == TYPE_DICTIONARY and int(req_a.get("minAuthority", 0)) >= 2:
					auth_hits += 1
			deferred_vp += 0.26 + float(mini(3, auth_hits)) * 0.22

		if int(eff.get("lightOuterMapNodes", 0)) > 0 or int(eff.get("lightMapNodes", 0)) > 0:
			# preview_setup_loadout 已将 +1 expValue 写入 p_sim，此处补齐外环房间即时奖励与邻接探图收益
			var anchor_id: String = "anchor_right" if pid == "p2" else "anchor_left"
			var best_room_v: float = 4.0 * lam
			if engine._map_nodes_by_id.has(anchor_id):
				for nb_id in (engine._map_nodes_by_id[anchor_id] as Dictionary).get("neighbors", []):
					var nd: Dictionary = engine._map_nodes_by_id.get(String(nb_id), {})
					if nd.has("reward") and typeof(nd["reward"]) == TYPE_DICTIONARY:
						var rv: float = _score_effect_vp(engine, p_sim, {}, nd["reward"], ctx_base, "", true)
						if rv > best_room_v:
							best_room_v = rv
			deferred_vp += best_room_v + 0.28

		if eff.has("freeRelationCategory"):
			var cat: String = String(eff["freeRelationCategory"])
			if cat == "person_except_ye":
				var best_pan_v: float = 0.0
				var best_pan_id: String = ""
				var rel_cards: int = 0
				for cid_r in d_cards:
					var req_r: Dictionary = (engine._cards_by_id.get(String(cid_r), {}) as Dictionary).get("requirements", {})
					if typeof(req_r) == TYPE_DICTIONARY and int(req_r.get("minPersonRelations", 0)) > 0:
						rel_cards += 1
				for pan_id in ["yangdai", "kishimoto", "nurse", "liulan"]:
					var pdef: Dictionary = engine._panels_by_id.get(pan_id, {})
					if pdef.is_empty():
						continue
					var r_eff: Dictionary = (pdef.get("relationReward", {}) as Dictionary).get("effect", {})
					var pv: float = _score_effect_vp(engine, p_sim, {}, r_eff, ctx_base, "", true)
					var rb_v: float = _score_effect_vp(engine, p_sim, {}, pdef.get("residentBonus", {}), ctx_base, "", true)
					pv += rb_v * (0.28 + n_rem * 0.20) + float(mini(2, rel_cards)) * 0.55 + 0.25
					if pv > best_pan_v:
						best_pan_v = pv
						best_pan_id = pan_id
				if not best_pan_id.is_empty():
					var win_def: Dictionary = engine._panels_by_id[best_pan_id]
					var win_eff: Dictionary = (win_def.get("relationReward", {}) as Dictionary).get("effect", {})
					if win_eff.has("attributes"):
						var at_w: Dictionary = win_eff["attributes"]
						for ak_w in at_w.keys():
							p_attrs[String(ak_w)] = int(p_attrs.get(String(ak_w), 0)) + int(at_w[ak_w])
					if win_eff.has("resourcesGain"):
						var rg_w: Dictionary = win_eff["resourcesGain"]
						for rk_w in rg_w.keys():
							p_res[String(rk_w)] = int(p_res.get(String(rk_w), 0)) + int(rg_w[rk_w])
					var rb_win: float = _score_effect_vp(engine, p_sim, {}, win_def.get("residentBonus", {}), ctx_base, "", true)
					deferred_vp += rb_win * (0.28 + n_rem * 0.20) + float(mini(2, rel_cards)) * 0.55 + 0.25
			elif cat == "place":
				var cab_def: Dictionary = engine._panels_by_id.get("wooden_cabin", {})
				var sky_def: Dictionary = engine._panels_by_id.get("sky_tree", {})
				var tr_mv: float = float((ctx_base["tag_marginal_vp"] as Dictionary).get("truth", 0.55))
				var cab_rb: float = _score_effect_vp(engine, p_sim, {}, cab_def.get("residentBonus", {}), ctx_base, "", true)
				var cab_v: float = tr_mv + 0.35 + cab_rb * (0.35 + n_rem * 0.32) + 0.42
				if (p_sim.get("roleIds", []) as Array).has("R01"):
					cab_v += 2.70 * lam
				var sky_free_sta: float = _integrate_attribute_nightly_sta(engine, p_sim, "freedom", int(p_attrs.get("freedom", 0)), 1, ctx_base)
				var sky_rb: float = _score_effect_vp(engine, p_sim, {}, sky_def.get("residentBonus", {}), ctx_base, "", true)
				var sky_v: float = sky_free_sta * n_rem * f_lam + sky_rb * (0.30 + n_rem * 0.24)
				if cab_v >= sky_v:
					b_tags.append("truth")
					if (p_sim.get("roleIds", []) as Array).has("R01"):
						p_res["clue"] = int(p_res.get("clue", 0)) + 1
					deferred_vp += cab_rb * (0.35 + n_rem * 0.32) + 0.42
				else:
					p_attrs["freedom"] = int(p_attrs.get("freedom", 0)) + 1
					p_res["opp"] = int(p_res.get("opp", 0)) + 1
					deferred_vp += sky_rb * (0.30 + n_rem * 0.24)

		if int(eff.get("sanitySpend", 0)) > 0 and (p_sim.get("roleIds", []) as Array).has("R03") and int(p_sim.get("sanity", 50)) > 0:
			p_res["stamina"] = int(p_res.get("stamina", 0)) + 3

	p_sim.erase("_tagCacheSig")
	p_sim.erase("_pasCacheSig")
	return deferred_vp


func _evaluate_setup_combo_full_vp(engine: WhiteRoomEngine, pid: String, role_ids: Array, talent_ids: Array, d_cards: Array, allow_hypothetical: bool = false) -> Dictionary:
	var prev: Dictionary = engine.preview_setup_loadout(pid, role_ids, talent_ids, [])
	if (not allow_hypothetical and not bool(prev.get("ok", false))) or not prev.has("player"):
		return {"ok": false, "total_vp": -99999.0, "keep_cards": []}

	var p_sim: Dictionary = (prev["player"] as Dictionary).duplicate(true)
	p_sim["draftedCards"] = d_cards.duplicate()
	p_sim["hand"] = []
	p_sim["publicHandCount"] = 0

	var n_setup: float = 5.35
	var lam_setup: float = _base_lambda_at_nights(n_setup)
	var f_lam_setup: float = _future_avg_lambda(n_setup)
	var s_draw_setup: float = 3.32

	var ctx0: Dictionary = _build_eval_context(engine, p_sim, {})
	ctx0["n_rem"] = n_setup
	ctx0["lambda"] = lam_setup
	ctx0["future_lambda"] = f_lam_setup
	ctx0["s_draw"] = s_draw_setup
	ctx0["tag_marginal_vp"] = _compute_all_tag_marginal_vp(engine, p_sim, {}, ctx0)

	var deferred_vp: float = _apply_setup_deferred_effects_for_eval(engine, p_sim, talent_ids, ctx0)
	var start_sta: int = int((p_sim["resources"] as Dictionary).get("stamina", 38))

	var ctx_p: Dictionary = _build_eval_context(engine, p_sim, {})
	ctx_p["n_rem"] = n_setup
	ctx_p["lambda"] = lam_setup
	ctx_p["future_lambda"] = f_lam_setup
	ctx_p["s_draw"] = s_draw_setup
	ctx_p["tag_marginal_vp"] = _compute_all_tag_marginal_vp(engine, p_sim, {}, ctx_p)

	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))
	var p_res_prev: Dictionary = p_sim.get("resources", {})
	var psy_off_av: int = int(p_res_prev.get("psy", 0)) * engine._get_psy_conversion_rate(p_sim)
	var tr_off_av: int = int(p_res_prev.get("trust", 0)) * engine._get_trust_conversion_rate(p_sim)

	var talent_draws: int = 0
	for raw_td in talent_ids:
		var t_key: String = String(raw_td)
		if engine._talents_by_id.has(t_key):
			talent_draws += int((engine._talents_by_id[t_key].get("effect", {}) as Dictionary).get("drawCards", 0))

	var scored_c: Array[Dictionary] = []
	for raw_cid in d_cards:
		var cs: String = String(raw_cid)
		var cdef: Dictionary = engine._cards_by_id.get(cs, {})
		if cdef.is_empty():
			continue
		var sur: float = _evaluate_card_net_surplus_vp(engine, p_sim, {}, cs, ctx_p, true)
		var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var d1_ready: bool = bool(engine._check_card_requirements(engine.state, p_sim, cdef).get("ok", false))
		var is_eng_s: bool = imm.has("attributes") or cdef.has("passive") or cdef.has("blueAction")
		if is_eng_s:
			sur += 0.56 if d1_ready else 0.28
		var eff_c: int = engine._get_effective_card_cost(p_sim, cdef)
		var c_tgs: Array = cdef.get("tags", [])
		var cash_est: int = maxi(0, eff_c - (psy_off_av if c_tgs.has("psy") else 0) - (tr_off_av if c_tgs.has("trust") else 0))
		if not d1_ready:
			var dt_u_s: float = _estimate_card_unlock_wait_nights(engine, p_sim, cdef, n_setup, true, ctx_p)
			if dt_u_s >= 3.5:
				sur -= clampf((dt_u_s - 3.1) * 0.55, 0.25, 1.15)
		scored_c.append({"id": cs, "sur": sur, "cash": cash_est, "d1_ready": d1_ready, "eff_c": eff_c, "tags": c_tgs})

	scored_c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sur"]) > float(b["sur"])
	)

	var has_c177_top: bool = false
	for idx_c in range(mini(6, scored_c.size())):
		if String((scored_c[idx_c] as Dictionary)["id"]) == "C177" and float((scored_c[idx_c] as Dictionary)["sur"]) >= 0.8:
			has_c177_top = true
			break

	var keep_list: Array = []
	var rem_sta: int = start_sta
	var d1_top_cash: Array[int] = []
	var hand_gain_sum: float = 0.0
	var keep_psy_dem: int = 0
	var keep_tr_dem: int = 0
	var keep_dual_dem: int = 0
	var keep_tr_cnt: int = 0

	for item in scored_c:
		if keep_list.size() >= 8 or rem_sta < buy_cost:
			break
		var k_sz: int = keep_list.size()
		var sur_i: float = float(item["sur"])
		var after_s: int = rem_sta - buy_cost
		var buy_bar: float = float(buy_cost) * lam_setup * 0.52 + float(k_sz) * 0.08
		if not has_c177_top:
			var rich_s: bool = (not allow_hypothetical) and after_s >= 25
			if k_sz == 5:
				buy_bar = maxf(buy_bar, 1.15)
			elif k_sz == 6:
				buy_bar = maxf(buy_bar, 1.28 if rich_s else 1.72)
			elif k_sz >= 7:
				buy_bar = maxf(buy_bar, 1.62 if rich_s else 2.38)
			if k_sz + talent_draws >= (8 if rich_s else 7) and k_sz >= 4:
				buy_bar += float(k_sz + talent_draws - (7 if rich_s else 6)) * 0.42
		if sur_i < buy_bar:
			break
		var min_d1_cash: int = 16
		if d1_top_cash.size() >= 2:
			min_d1_cash = clampi(d1_top_cash[0] + int(float(d1_top_cash[1]) * 0.55), 15, 21)
		elif d1_top_cash.size() == 1:
			min_d1_cash = clampi(d1_top_cash[0] + 5, 15, 19)
		if after_s < min_d1_cash and k_sz >= 5 and sur_i < 2.4:
			break
		if after_s < 14 and k_sz >= 5 and sur_i < 3.2:
			break
		keep_list.append(String(item["id"]))
		rem_sta -= buy_cost
		var it_tgs: Array = item["tags"]
		if it_tgs.has("trust") and bool(item["d1_ready"]):
			keep_tr_cnt += 1
		var it_ec: int = int(item["eff_c"])
		if it_tgs.has("psy") and it_tgs.has("trust"):
			keep_dual_dem += it_ec
		elif it_tgs.has("psy"):
			keep_psy_dem += it_ec
		elif it_tgs.has("trust"):
			keep_tr_dem += it_ec
		if bool(item["d1_ready"]):
			d1_top_cash.append(int(item["cash"]))
			d1_top_cash.sort()
		var slot_w: float = 1.0
		if not has_c177_top:
			if k_sz == 5:
				slot_w = 0.84
			elif k_sz == 6:
				slot_w = 0.78 if not allow_hypothetical else 0.68
			elif k_sz >= 7:
				slot_w = 0.68 if not allow_hypothetical else 0.52
		hand_gain_sum += (sur_i - float(buy_cost) * lam_setup * 0.92) * slot_w

	var has_scrap_keep: bool = keep_list.has("C177")
	if talent_draws > 0:
		var draw_sta_sum: float = 0.0
		for di in range(talent_draws):
			var post_h_idx: int = keep_list.size() + di + 1
			if has_scrap_keep:
				draw_sta_sum += 2.75
			elif post_h_idx <= 6:
				draw_sta_sum += 2.05
			elif post_h_idx == 7:
				draw_sta_sum += 1.45
			elif post_h_idx == 8:
				draw_sta_sum += 0.85
			else:
				draw_sta_sum += 0.35
		deferred_vp += draw_sta_sum * lam_setup

	# 评估不含手牌保留项的纯净角色+天赋底座分（以实际保留手牌刷新自由/算力/魅力需求上限，避免未购买的轮抽废牌虚抬属性上限）
	ctx_p["pure_psy_demand"] = maxi(6, keep_psy_dem)
	ctx_p["pure_trust_demand"] = maxi(6, keep_tr_dem)
	ctx_p["dual_offset_demand"] = keep_dual_dem
	ctx_p["setup_role_disc_scale"] = 0.76
	(ctx_p["_memo"] as Dictionary).clear()
	p_sim["draftedCards"] = keep_list.duplicate()
	p_sim["hand"] = []
	p_sim["publicHandCount"] = 0
	var _refresh_caps: Dictionary = _get_attr_caps_cached(engine, p_sim, ctx_p)
	if _refresh_caps.is_empty():
		pass
	p_sim["draftedCards"] = []
	var base_v: float = _evaluate_single_side_vp(engine, p_sim, {}, ctx_p, true) + deferred_vp
	if start_sta < 26:
		base_v -= float(26 - start_sta) * 0.34
	var want_d1_cash: int = 16
	if d1_top_cash.size() >= 2:
		want_d1_cash = clampi(d1_top_cash[0] + int(float(d1_top_cash[1]) * 0.55), 15, 22)
	elif d1_top_cash.size() == 1:
		want_d1_cash = clampi(d1_top_cash[0] + 5, 15, 19)
	if rem_sta < want_d1_cash:
		base_v -= float(want_d1_cash - rem_sta) * 0.14

	if not allow_hypothetical:
		var start_free_lv: int = int((p_sim.get("attributes", {}) as Dictionary).get("freedom", 0))
		if start_free_lv == 0:
			base_v -= 1.10
		elif start_free_lv == 1:
			base_v -= 0.38
		if role_ids.has("R05") and keep_tr_cnt <= 1:
			base_v -= 1.65 if keep_tr_cnt == 0 else 0.85
		if talent_ids.has("T11") and keep_tr_cnt == 0:
			base_v -= 0.75
		if role_ids.has("R03") and int(p_sim.get("sanity", 52)) >= 42:
			base_v += 0.85

	# 双角色通道互补与体力吞吐平衡校准（避免双同标志异能角色抢夺同一窄通道，同时释放 R01+R04 真相滤牌流正常选配）
	if role_ids.size() >= 2:
		if role_ids.has("R02") and role_ids.has("R04"):
			base_v -= 2.45
		var econ_partners: int = 0
		for rid_e in role_ids:
			var rse: String = String(rid_e)
			if rse == "R02" or rse == "R03" or rse == "R05" or rse == "R07" or rse == "R08":
				econ_partners += 1
		var phy_lvl: int = int((p_sim.get("attributes", {}) as Dictionary).get("physique", 0))
		if econ_partners == 0 and not has_scrap_keep and phy_lvl < 1 and start_sta < 42:
			base_v -= 0.55
		elif econ_partners >= 1 and (role_ids.has("R01") or role_ids.has("R04") or econ_partners >= 2):
			base_v += 0.30

	return {
		"ok": true,
		"total_vp": base_v + hand_gain_sum,
		"keep_cards": keep_list
	}


func _score_talent_vp(engine: WhiteRoomEngine, player: Dictionary, talent_id: String) -> float:
	if not engine._talents_by_id.has(talent_id):
		return 0.0
	var pid: String = String(player.get("id", "p2"))
	var d_cards: Array = player.get("draftedCards", [])
	var r_pool: Array = player.get("draftedRoles", [])
	if r_pool.is_empty():
		r_pool = player.get("initialDealtRoles", [])
	var ref_role: Array = [String(r_pool[0])] if not r_pool.is_empty() else ["R01"]

	# 使用虚拟预览同源测算该天赋对当前 10 张已轮抽手牌的真实提升
	var saved_roles: Array = (player.get("draftedRoles", []) as Array).duplicate()
	var saved_tals: Array = (player.get("draftedTalents", []) as Array).duplicate()
	var already_tals: Array = []
	for t_ex in saved_tals:
		if String(t_ex) != talent_id:
			already_tals.append(String(t_ex))
	var test_tals: Array = [talent_id]
	if not already_tals.is_empty():
		test_tals.append(String(already_tals[0]))
	else:
		for fb_t in ["T01", "T05"]:
			if fb_t != talent_id:
				test_tals.append(fb_t)
				break

	player["draftedRoles"] = ref_role.duplicate()
	if bool(engine.state.get("dualRoleMode", false)):
		var second_r: String = String(r_pool[1]) if r_pool.size() >= 2 else ("R08" if ref_role[0] != "R08" else "R01")
		player["draftedRoles"] = [ref_role[0], second_r]
	player["draftedTalents"] = test_tals.duplicate()
	var eval_res: Dictionary = _evaluate_setup_combo_full_vp(engine, pid, player["draftedRoles"], test_tals, d_cards, true)
	player["draftedRoles"] = saved_roles
	player["draftedTalents"] = saved_tals

	if bool(eval_res.get("ok", false)):
		return float(eval_res["total_vp"])
	return 0.0


func _score_role_vp(engine: WhiteRoomEngine, player: Dictionary, role_id: String) -> float:
	if not engine._roles_by_id.has(role_id):
		return 0.0
	var pid: String = String(player.get("id", "p2"))
	var d_cards: Array = player.get("draftedCards", [])
	var d_tals: Array = player.get("draftedTalents", [])
	var dual_mode: bool = bool(engine.state.get("dualRoleMode", false))

	var tal_pairs: Array = []
	if d_tals.size() >= 2:
		for ti in range(mini(3, d_tals.size())):
			for tj in range(ti + 1, mini(4, d_tals.size())):
				tal_pairs.append([String(d_tals[ti]), String(d_tals[tj])])
	elif d_tals.size() == 1:
		tal_pairs.append([String(d_tals[0]), "T01" if String(d_tals[0]) != "T01" else "T05"])
	else:
		tal_pairs.append(["T01", "T05"])

	var saved_roles: Array = (player.get("draftedRoles", []) as Array).duplicate()
	var saved_tals: Array = (player.get("draftedTalents", []) as Array).duplicate()

	var best_v: float = -99999.0
	if dual_mode:
		var partners: Array = []
		for ex_r in saved_roles:
			if String(ex_r) != role_id:
				partners.append(String(ex_r))
		if partners.is_empty():
			for init_r in player.get("initialDealtRoles", []):
				if String(init_r) != role_id and not partners.has(String(init_r)):
					partners.append(String(init_r))
		if partners.is_empty():
			partners.append("R08" if role_id != "R08" else "R01")
		for p_rid in partners:
			var r_pair: Array = [role_id, String(p_rid)]
			player["draftedRoles"] = r_pair.duplicate()
			for tp in tal_pairs:
				player["draftedTalents"] = (tp as Array).duplicate()
				var res_p: Dictionary = _evaluate_setup_combo_full_vp(engine, pid, r_pair, tp, d_cards, true)
				if bool(res_p.get("ok", false)) and float(res_p["total_vp"]) > best_v:
					best_v = float(res_p["total_vp"])
	else:
		var r_single: Array = [role_id]
		player["draftedRoles"] = r_single.duplicate()
		for tp_s in tal_pairs:
			player["draftedTalents"] = (tp_s as Array).duplicate()
			var res_s: Dictionary = _evaluate_setup_combo_full_vp(engine, pid, r_single, tp_s, d_cards, true)
			if bool(res_s.get("ok", false)) and float(res_s["total_vp"]) > best_v:
				best_v = float(res_s["total_vp"])

	player["draftedRoles"] = saved_roles
	player["draftedTalents"] = saved_tals
	return best_v if best_v > -90000.0 else 0.0


func _decide_talent_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pack: Array = player["draftPack"]
	var best_tid: String = String(pack[0])
	var best_sc: float = -99999.0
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
	var best_sc: float = -99999.0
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

	var best_total_vp: float = -99999.0
	var best_roles: Array = role_combos[0]
	var best_tals: Array = tal_combos[0]
	var best_keeps: Array = []

	# 完整枚举全部合法角色×天赋组合（不预截断，完整补齐延迟天赋与角色被动协同）
	for rc in role_combos:
		for tc in tal_combos:
			var res_c: Dictionary = _evaluate_setup_combo_full_vp(engine, pid, rc, tc, d_cards)
			if not bool(res_c.get("ok", false)):
				continue
			var combo_total: float = float(res_c["total_vp"])
			if combo_total > best_total_vp:
				best_total_vp = combo_total
				best_roles = rc
				best_tals = tc
				best_keeps = res_c["keep_cards"]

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
	var rem_t: int = int(ctx["rem_tracks"])
	var g_disc: int = maxi(1, engine._get_discard_card_stamina_gain(player))

	var b_info_m: Dictionary = _compute_card_playing_budget_cached(engine, player, ctx)
	var b_rem_m: float = float(b_info_m["b_rem"])
	var m_slots_m: int = int(b_info_m["m_slots"])

	var p_res_m: Dictionary = player.get("resources", {})
	var psy_cap_m: int = int(p_res_m.get("psy", 0)) * int(ctx["psy_rate"])
	var tr_cap_m: int = int(p_res_m.get("trust", 0)) * int(ctx["trust_rate"])
	var cash_needs_m: Array[int] = []
	var pool_entries: Array[Dictionary] = []
	var today_engine_cash_need: int = 0
	var top_engine_delta_1d: float = 0.0

	for hid_m in player.get("hand", []):
		var hs_m: String = String(hid_m)
		var h_c: Dictionary = engine._cards_by_id.get(hs_m, {})
		if h_c.is_empty():
			continue
		var dt_uh: float = _estimate_card_unlock_wait_nights(engine, player, h_c, n_rem, false, ctx)
		if (rem_t == 0 and dt_uh > 0.01) or dt_uh >= 90.0 or (n_rem > 0.05 and dt_uh > n_rem + 0.35):
			continue
		var eff_cm: int = engine._get_effective_card_cost(player, h_c)
		var imm_hm: Dictionary = h_c.get("immediateEffect", {}) if typeof(h_c.get("immediateEffect")) == TYPE_DICTIONARY else {}
		var reb_hm: float = float((imm_hm.get("resourcesGain", {}) as Dictionary).get("stamina", 0)) if typeof(imm_hm.get("resourcesGain")) == TYPE_DICTIONARY else 0.0
		var c_net_h: float = maxf(1.0, float(eff_cm) - reb_hm)
		var sur_hm: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, hs_m, ctx, false)
		var d1_hm: float = _compute_card_early_1day_delta_vp(engine, player, opp_pub, h_c, ctx)
		var pi_hm: float = maxf(0.0, sur_hm - float(g_disc) * lam)
		var drain_hm: float = maxf(1.5, c_net_h - 3.0 * d1_hm / maxf(0.18, float(ctx["future_lambda"])))
		if pi_hm > 0.02:
			pool_entries.append({
				"prio": (pi_hm + 0.55 * d1_hm) / maxf(3.0, c_net_h),
				"c_net": drain_hm * (1.0 if dt_uh <= 0.01 else 0.78)
			})
		if dt_uh <= 0.01:
			var h_tgs: Array = h_c.get("tags", [])
			var c_need: int = maxi(0, eff_cm - (psy_cap_m if h_tgs.has("psy") else 0) - (tr_cap_m if h_tgs.has("trust") else 0))
			cash_needs_m.append(c_need)
			if d1_hm >= 0.42 and d1_hm > top_engine_delta_1d:
				top_engine_delta_1d = d1_hm
				today_engine_cash_need = c_need

	cash_needs_m.sort()
	var top2_cash: int = 0
	for ci_m in range(mini(2, cash_needs_m.size())):
		top2_cash += cash_needs_m[ci_m]

	var hand_playable_cnt: int = cash_needs_m.size()
	var reserve_sta: int = clampi(maxi(8, top2_cash), 8, 17)
	if n_rem <= 0.6:
		reserve_sta = maxi(reserve_sta, 11)

	var opp_has_cabin: bool = false
	var opp_ctx: Dictionary = {}
	if not opp_pub.is_empty() and String(engine.state.get("mode", "solo")) != "solo":
		var cab_st: Dictionary = (engine.state.get("autonomyPanels", {}) as Dictionary).get("wooden_cabin", {})
		opp_has_cabin = engine._count_pid_in_seats(cab_st.get("seats", []), String(opp_pub.get("id", ""))) > 0
		if opp_has_cabin:
			opp_ctx = _build_eval_context(engine, opp_pub, player, [], true)

	var scored: Array[Dictionary] = []
	for raw_cid in cands:
		var cs: String = String(raw_cid)
		var cdef_m: Dictionary = engine._cards_by_id.get(cs, {})
		if cdef_m.is_empty():
			continue
		var dt_um: float = _estimate_card_unlock_wait_nights(engine, player, cdef_m, n_rem, false, ctx)
		if (rem_t == 0 and dt_um > 0.01) or dt_um >= 90.0 or (n_rem > 0.05 and dt_um > n_rem + 0.35):
			continue
		var sur_m: float = _evaluate_card_net_surplus_vp(engine, player, opp_pub, cs, ctx, false)
		var d1_cm: float = _compute_card_early_1day_delta_vp(engine, player, opp_pub, cdef_m, ctx)
		var imm_m: Dictionary = cdef_m.get("immediateEffect", {}) if typeof(cdef_m.get("immediateEffect")) == TYPE_DICTIONARY else {}
		if n_rem >= 2.0 and (d1_cm >= 0.36 or cdef_m.has("passive") or cdef_m.has("blueAction") or imm_m.has("attributes")):
			sur_m += 0.42
		var eff_cm2: int = engine._get_effective_card_cost(player, cdef_m)
		var reb_m: float = float((imm_m.get("resourcesGain", {}) as Dictionary).get("stamina", 0)) if typeof(imm_m.get("resourcesGain")) == TYPE_DICTIONARY else 0.0
		var c_net_m: float = maxf(1.0, float(eff_cm2) - reb_m)
		var drain_cm: float = maxf(1.5, c_net_m - 3.0 * d1_cm / maxf(0.18, float(ctx["future_lambda"])))
		var pi_cm: float = maxf(0.0, sur_m - float(g_disc) * lam)
		var prio_m: float = (pi_cm + 0.55 * d1_cm) / maxf(3.0, c_net_m)
		var deny_bonus: float = 0.0
		if opp_has_cabin and sur_m >= 0.12:
			var pi_opp_m: float = _evaluate_card_net_surplus_vp(engine, opp_pub, player, cs, opp_ctx, false)
			if pi_opp_m >= 1.9:
				deny_bonus = minf(0.90, (pi_opp_m - 1.6) * 0.32)
		scored.append({
			"id": cs,
			"sur": sur_m,
			"d1": d1_cm,
			"c_net": drain_cm,
			"eff_c_w": drain_cm * (1.0 if dt_um <= 0.01 else 0.78),
			"prio": prio_m,
			"deny": deny_bonus,
			"rank_v": sur_m + deny_bonus * 0.5
		})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["rank_v"]) > float(b["rank_v"])
	)

	var buy_ids: Array = []
	var rem_sta: int = cur_sta
	var hand_sz_now: int = (player.get("hand", []) as Array).size()

	for item in scored:
		if rem_sta < buy_cost:
			break
		var sur_v: float = float(item["sur"])
		if sur_v < 0.12:
			continue
		var prio_v: float = float(item["prio"])
		var c_net_v: float = float(item["c_net"])
		var d1_v: float = float(item["d1"])
		var deny_v: float = float(item["deny"])

		var higher_cost: float = 0.0
		var rank_pos_m: int = 1
		for pe in pool_entries:
			if float(pe["prio"]) > prio_v:
				higher_cost += float(pe["c_net"])
				rank_pos_m += 1
		var avail_b_item: float = maxf(0.0, b_rem_m - float((buy_ids.size() + 1) * buy_cost) - higher_cost)
		var p_cost_m: float = clampf(avail_b_item / maxf(1.0, c_net_v), 0.0, 1.0)
		var p_slot_m: float = 1.0 if rank_pos_m <= m_slots_m else clampf(1.0 - 0.38 * float(rank_pos_m - m_slots_m), 0.0, 1.0)
		var p_play_slot: float = p_cost_m * p_slot_m
		if p_play_slot < 0.28:
			continue

		var hand_after: int = hand_sz_now + buy_ids.size() + 1
		var starving: bool = (hand_playable_cnt + buy_ids.size() <= 2) and rem_sta >= 15
		var sta_opp_mult: float = clampf(
			(0.35 if starving else 0.48)
			+ 0.05 * float(maxi(0, hand_after - 10))
			- clampf(float(rem_sta - 24) * 0.018, 0.0, 0.25),
			0.32,
			0.92
		)
		var crowding_cost: float = 0.0
		if today_engine_cash_need > 0 and (rem_sta - buy_cost) < today_engine_cash_need and d1_v < top_engine_delta_1d:
			crowding_cost = minf(0.75, (top_engine_delta_1d - d1_v) * 0.75)

		var eff_deny: float = deny_v if (rem_sta - buy_cost >= reserve_sta + 2) else 0.0
		var ev_buy: float = p_play_slot * sur_v + (1.0 - p_play_slot) * float(g_disc) * lam + eff_deny
		var req_bar: float = float(buy_cost) * lam * sta_opp_mult + crowding_cost
		if ev_buy < req_bar:
			continue

		var is_bomb: bool = (sur_v >= 2.0 and p_play_slot >= 0.72) or d1_v >= 0.65
		var eff_res: int = maxi(4, reserve_sta - 6) if (is_bomb or rem_sta >= 30) else reserve_sta
		if rem_sta - buy_cost < eff_res and (not buy_ids.is_empty() or hand_playable_cnt >= 2) and not is_bomb:
			continue

		buy_ids.append(String(item["id"]))
		rem_sta -= buy_cost
		pool_entries.append({"prio": prio_v, "c_net": float(item["eff_c_w"])})

	return {
		"valid": true,
		"kind": "morning_buy",
		"buy_card_ids": buy_ids
	}
