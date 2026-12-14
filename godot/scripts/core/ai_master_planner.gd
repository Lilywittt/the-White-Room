class_name WhiteRoomAiMasterPlanner
extends RefCounted

## 《白屋 · 逃离圣心医院》大师级零硬编码系统规划人机（Master AI v1.0）
## 四层核心架构：
## 1. 第一层：零硬编码动态解析跨天流量与蓝卡机器仿真器（100% Schema-Driven）
## 2. 第二层：跨天多周期手牌排程求解器（统一求解铺蓝卡引擎、晨间买牌与杜绝乱卖手牌）
## 3. 第三层：内生完赛节奏偏导与双人零和博弈控制器（双方跨天轨迹偏导驱动推轨与锁奖）
## 4. 第四层：日内 2 动微回合战术树搜索（信息优先、公共抢位优先、私人出牌拓扑序）


const TACTICAL_BEAM_DEPTH1: int = 2
const TACTICAL_BEAM_DEPTH2: int = 2
const MAX_LEAF_PORTFOLIO_CARDS: int = 11
const MAX_TACTICAL_LEAF_HORIZON: int = 2
const MAX_D1_FORK_CANDS: int = 9

var _pool_sig: String = ""
var _pool_model: Dictionary = {}
var _card_schema_cache: Dictionary = {}
var _active_public_discard: Array = []


# ==================== 零作弊公平视角克隆与外部统一接口 ====================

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

	var out_s: Dictionary = {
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
		"activeOutsideNodeIds": (canon_state.get("activeOutsideNodeIds", []) as Array).duplicate(),
		"outsideNodeOwners": (canon_state.get("outsideNodeOwners", {}) as Dictionary).duplicate(),
		"activeMilestoneIds": (canon_state.get("activeMilestoneIds", []) as Array).duplicate(),
		"activeAwardIds": (canon_state.get("activeAwardIds", []) as Array).duplicate(),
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
	for extra_k in canon_state.keys():
		var eks: String = String(extra_k)
		if not out_s.has(eks):
			var ev_val: Variant = canon_state[extra_k]
			if typeof(ev_val) == TYPE_ARRAY:
				out_s[eks] = (ev_val as Array).duplicate(true)
			elif typeof(ev_val) == TYPE_DICTIONARY:
				out_s[eks] = (ev_val as Dictionary).duplicate(true)
			else:
				out_s[eks] = ev_val
	return out_s


static func _other_pid_from_state(s: Dictionary, my_pid: String) -> String:
	for raw_p in s.get("players", []):
		var pd: Dictionary = raw_p
		if String(pd.get("id", "")) != my_pid:
			return String(pd.get("id", ""))
	return ""


static func make_worker_redacted_engine(real_engine: WhiteRoomEngine, viewer_pid: String) -> WhiteRoomEngine:
	var raw_canon: Dictionary = real_engine._clone_canonical_state(real_engine.state)
	var real_draw_cnt: int = (raw_canon.get("drawPile", []) as Array).size()
	var real_disc_cnt: int = (raw_canon.get("discardPile", []) as Array).size()
	var fair_s: Dictionary = build_fair_virtual_state(raw_canon, viewer_pid, false)
	var sim: WhiteRoomEngine = real_engine.fork_for_simulation(fair_s, false, real_draw_cnt + real_disc_cnt, real_disc_cnt)
	var opp_id: String = _other_pid_from_state(sim.state, viewer_pid)
	if not opp_id.is_empty():
		var p_view: Dictionary = sim.get_player(opp_id)
		var orig_opp: Dictionary = real_engine.get_player(opp_id)
		if not p_view.is_empty() and not orig_opp.is_empty():
			var pub_hc: int = (orig_opp.get("hand", []) as Array).size()
			if orig_opp.has("publicHandCount") and pub_hc == 0:
				pub_hc = int(orig_opp.get("publicHandCount", 0))
			p_view["publicHandCount"] = pub_hc
	return sim


func choose_next_step(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	return step_ai(engine, ai_player_id)


func step_ai(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
	var eval_eng: WhiteRoomEngine = engine
	var need_redact: bool = not (engine.state.get("drawPile", []) as Array).is_empty()
	if not need_redact:
		var opp_id: String = _other_pid_from_state(engine.state, ai_player_id)
		if not opp_id.is_empty():
			var opp_p: Dictionary = engine.get_player(opp_id)
			if not (opp_p.get("hand", []) as Array).is_empty() or not (opp_p.get("draftPack", []) as Array).is_empty() or not (opp_p.get("morningCandidates", []) as Array).is_empty():
				need_redact = true
	if need_redact:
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

	_active_public_discard = (engine.state.get("discardPile", []) as Array).duplicate()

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
	for k in ["picked_id", "buy_card_ids", "role_ids", "talent_ids", "keep_card_ids", "prompt_kind", "payload", "card_ids"]:
		if decision.has(k):
			out[k] = decision[k]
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
		"explore_outside":
			return engine.explore_outside_node(pid, String(act.get("id", act.get("node_id", ""))))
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


# ==================== 零硬编码牌库统计与单卡数据结构动态解析 ====================

func _get_public_deck_avail(engine: WhiteRoomEngine) -> int:
	if engine.sim_blind_mode:
		return maxi(0, engine.sim_blind_deck_avail)
	var draw_cnt: int = (engine.state.get("drawPile", []) as Array).size()
	var disc_cnt: int = (engine.state.get("discardPile", []) as Array).size()
	if draw_cnt + disc_cnt > 0:
		return maxi(draw_cnt + disc_cnt, engine.sim_blind_deck_avail)
	return maxi(0, engine.sim_blind_deck_avail)


func _get_pool_model(engine: WhiteRoomEngine) -> Dictionary:
	var mem_ids: Array = engine.state.get("enabledMemoryIds", [])
	var sig: String = "%d|%d|%s" % [
		engine._cards_list.size(),
		mem_ids.size(),
		String(mem_ids[0]) if not mem_ids.is_empty() else "base"
	]
	if mem_ids.size() > 1:
		sig += "|" + String(mem_ids[mem_ids.size() - 1])
	if sig == _pool_sig and not _pool_model.is_empty():
		return _pool_model

	_card_schema_cache.clear()
	var enabled_set: Dictionary = {}
	for mid in mem_ids:
		enabled_set[String(mid)] = true

	var total_cnt: int = 0
	var perm_cnt: int = 0
	var blue_cnt: int = 0
	var red_cnt: int = 0
	var bond_gate_cnt: int = 0
	var rebound_card_cnt: int = 0
	var compromise_card_cnt: int = 0
	var sum_cost: float = 0.0
	var all_tag_cnt: Dictionary = {}
	var perm_tag_cnt: Dictionary = {}
	var cost_list: Array = []

	for tk in WhiteRoomEngine.ALL_TAG_KEYS:
		all_tag_cnt[tk] = 0
		perm_tag_cnt[tk] = 0

	for raw_c in engine._cards_list:
		var c: Dictionary = raw_c
		var cid: String = String(c.get("id", ""))
		if String(c.get("pack", "")) != "base" and not enabled_set.has(cid):
			continue
		total_cnt += 1
		var ctype: String = String(c.get("type", "green"))
		var c_cost: int = int(c.get("cost", 0))
		sum_cost += float(c_cost)
		cost_list.append(c_cost)
		if ctype == "red":
			red_cnt += 1
		else:
			perm_cnt += 1
			if ctype == "blue":
				blue_cnt += 1
		var req_p: Dictionary = c.get("requirements", {}) if typeof(c.get("requirements", null)) == TYPE_DICTIONARY else {}
		var imm_p: Dictionary = c.get("immediateEffect", {}) if typeof(c.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
		var ba_p: Dictionary = c.get("blueAction", {}) if typeof(c.get("blueAction", null)) == TYPE_DICTIONARY else {}
		if int(req_p.get("minBond", 0)) >= 25:
			bond_gate_cnt += 1
		if req_p.has("maxBond"):
			rebound_card_cnt += 1
		if int(imm_p.get("bondLose", 0)) > 0 or int(ba_p.get("bondLose", 0)) > 0:
			compromise_card_cnt += 1
		for raw_tg in c.get("tags", []):
			var ts: String = String(raw_tg)
			all_tag_cnt[ts] = int(all_tag_cnt.get(ts, 0)) + 1
			if ctype != "red":
				perm_tag_cnt[ts] = int(perm_tag_cnt.get(ts, 0)) + 1

	var safe_total: float = maxf(1.0, float(total_cnt))
	var safe_perm: float = maxf(1.0, float(perm_cnt))
	var all_tag_prob: Dictionary = {}
	var perm_tag_prob: Dictionary = {}
	for tk2 in all_tag_cnt.keys():
		var ts2: String = String(tk2)
		all_tag_prob[ts2] = float(all_tag_cnt[ts2]) / safe_total
		perm_tag_prob[ts2] = float(perm_tag_cnt.get(ts2, 0)) / safe_perm

	var cost_ge_prob: Dictionary = {}
	for th_c in range(0, 28):
		var hit_c: int = 0
		for cv in cost_list:
			if int(cv) >= th_c:
				hit_c += 1
		cost_ge_prob[th_c] = float(hit_c) / safe_total

	_pool_sig = sig
	_pool_model = {
		"total_cards": total_cnt,
		"perm_cards": perm_cnt,
		"blue_ratio": float(blue_cnt) / safe_total,
		"red_ratio": float(red_cnt) / safe_total,
		"avg_cost": sum_cost / safe_total,
		"all_tag_prob": all_tag_prob,
		"perm_tag_prob": perm_tag_prob,
		"cost_list": cost_list,
		"cost_ge_prob": cost_ge_prob,
		"bond_gate_prob": float(bond_gate_cnt) / safe_total,
		"rebound_card_prob": float(rebound_card_cnt) / safe_total,
		"compromise_card_prob": float(compromise_card_cnt) / safe_total
	}
	return _pool_model


func _prob_any_tag_in_pool(pool: Dictionary, tags: Array) -> float:
	if tags.is_empty():
		return 0.0
	var all_probs: Dictionary = pool.get("all_tag_prob", {})
	var p_none: float = 1.0
	for tg in tags:
		var p_t: float = clampf(float(all_probs.get(String(tg), 0.08)), 0.0, 0.95)
		p_none *= (1.0 - p_t)
	return clampf(1.0 - p_none, 0.0, 1.0)


func _prob_min_cost_in_pool(pool: Dictionary, min_cost: int) -> float:
	var cgp: Dictionary = pool.get("cost_ge_prob", {})
	var clamped_c: int = clampi(min_cost, 0, 27)
	if cgp.has(clamped_c):
		return float(cgp[clamped_c])
	return 0.15


func _effect_reveals_hidden_info(eff: Dictionary) -> bool:
	if eff.is_empty():
		return false
	if int(eff.get("drawCards", 0)) > 0:
		return true
	if int(eff.get("lookTopPickOne", 0)) > 0:
		return true
	if int(eff.get("salvageFromDiscard", 0)) > 0:
		return true
	if int(eff.get("drawThenDiscard", 0)) > 0:
		return true
	if bool(eff.get("peekTopBuyOrDiscard", false)):
		return true
	if eff.has("chooseOne") and typeof(eff["chooseOne"]) == TYPE_ARRAY:
		for raw_o in eff["chooseOne"]:
			if typeof(raw_o) == TYPE_DICTIONARY and _effect_reveals_hidden_info((raw_o as Dictionary).get("effect", {})):
				return true
	return false


func _analyze_card_schema(engine: WhiteRoomEngine, cid: String) -> Dictionary:
	if _card_schema_cache.has(cid):
		return _card_schema_cache[cid]
	if not engine._cards_by_id.has(cid):
		return {}

	var cdef: Dictionary = engine._cards_by_id[cid]
	var ctype: String = String(cdef.get("type", "green"))
	var cost: int = int(cdef.get("cost", 0))
	var tags: Array = cdef.get("tags", [])
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	var pas: Dictionary = cdef.get("passive", {}) if typeof(cdef.get("passive", null)) == TYPE_DICTIONARY else {}
	var ba: Dictionary = cdef.get("blueAction", {}) if typeof(cdef.get("blueAction", null)) == TYPE_DICTIONARY else {}
	var tr: Dictionary = cdef.get("tokenRedeem", {}) if typeof(cdef.get("tokenRedeem", null)) == TYPE_DICTIONARY else {}
	var vp: Dictionary = cdef.get("vp", {}) if typeof(cdef.get("vp", null)) == TYPE_DICTIONARY else {}
	var req: Dictionary = cdef.get("requirements", {}) if typeof(cdef.get("requirements", null)) == TYPE_DICTIONARY else {}
	var has_tok: bool = bool(cdef.get("hasItemTokens", false))

	var has_discount_pas: bool = (
		int(pas.get("globalCardDiscount", 0)) > 0
		or pas.has("tagDiscounts")
		or pas.has("anyTagDiscounts")
		or int(pas.get("psyRateBonus", 0)) > 0
		or int(pas.get("trustRateBonus", 0)) > 0
		or pas.has("standardActionDiscounts")
		or int(pas.get("buildRelationTrustDiscount", 0)) > 0
	)
	var has_trigger_pas: bool = (
		pas.has("onPlayTagTriggers")
		or pas.has("onPlayMinCostDraw")
		or pas.has("onLightMapNode")
		or pas.has("onGainBonusTagTrigger")
		or pas.has("onTrustTalkReward")
		or pas.has("addSelfTokenOnVisitPanels")
		or pas.has("onAnyItemTokenGained")
		or pas.has("onBuildAutonomySeat")
		or pas.has("onPersonPanelTalk")
		or pas.has("onPersonPanelContact")
		or int(pas.get("dailyFirstItemRedeemBonus", 0)) > 0
		or int(pas.get("autonomyCursorBonus", 0)) > 0
		or int(pas.get("extraAutonomyLimit", 0)) > 0
		or int(pas.get("discardStaminaBonus", 0)) > 0
		or bool(pas.get("allowDuplicateAutonomySeat", false))
	)
	if not has_trigger_pas and not pas.is_empty():
		for pk in pas.keys():
			var pks: String = String(pk)
			if pks != "nightHighSanityBonus":
				has_trigger_pas = true
				break

	var pos_attr_sum: int = 0
	if imm.has("attributes") and typeof(imm["attributes"]) == TYPE_DICTIONARY:
		var atd: Dictionary = imm["attributes"]
		for ak in atd.keys():
			var av: int = int(atd[ak])
			if av > 0:
				pos_attr_sum += av

	var has_night_prod: bool = (
		pos_attr_sum > 0
		or int(imm.get("expValue", 0)) > 0
		or int(imm.get("advanceAuthority", 0)) > 0
		or int(imm.get("extraAutonomyLimit", 0)) > 0
		or imm.has("freeRelationCategory")
		or pas.has("nightHighSanityBonus")
	)
	var has_active_engine: bool = not ba.is_empty() or not tr.is_empty()
	var imm_draws: bool = _effect_reveals_hidden_info(imm)
	var ba_draws: bool = _effect_reveals_hidden_info(ba)

	var tier: int = 2
	if ctype == "blue" and (has_discount_pas or has_trigger_pas or has_tok):
		tier = 0
	elif (ctype == "blue" and has_active_engine) or imm_draws or int(imm.get("extraAutonomyLimit", 0)) > 0 or imm.has("freeRelationCategory") or pos_attr_sum >= 2:
		tier = 1
	elif has_night_prod or imm.has("resourcesGain") or imm.has("lightMapNodes") or imm.has("lightOuterMapNodes") or int(imm.get("advanceChaos", 0)) > 0:
		tier = 2
	else:
		tier = 3

	var is_pure_terminal: bool = (
		ctype != "blue"
		and pas.is_empty()
		and ba.is_empty()
		and pos_attr_sum == 0
		and not imm_draws
		and not imm.has("freeRelationCategory")
		and int(imm.get("extraAutonomyLimit", 0)) <= 0
		and not imm.has("resourcesGain")
		and int(imm.get("advanceAuthority", 0)) <= 0
		and int(imm.get("advanceChaos", 0)) <= 0
		and int(imm.get("lightMapNodes", 0)) <= 0
		and int(imm.get("lightOuterMapNodes", 0)) <= 0
	)

	var is_bond_sac: bool = (
		int(imm.get("bondLose", 0)) > 0
		or int(ba.get("bondLose", 0)) > 0
	)

	var bsp_sch: Dictionary = ba.get("resourcesSpend", {}) if typeof(ba.get("resourcesSpend", null)) == TYPE_DICTIONARY else {}
	var ba_opp_need: int = int(bsp_sch.get("opp", 0))
	var ba_no_opp_cached: Dictionary = ba
	if ba_opp_need > 0:
		ba_no_opp_cached = ba.duplicate(true)
		var sp_cl_sch: Dictionary = (ba_no_opp_cached["resourcesSpend"] as Dictionary).duplicate()
		sp_cl_sch.erase("opp")
		ba_no_opp_cached["resourcesSpend"] = sp_cl_sch

	var has_haz_burst_sch: bool = ba.has("burstResource") and typeof(ba["burstResource"]) == TYPE_DICTIONARY and String((ba["burstResource"] as Dictionary).get("resource", "")) == "hazard"

	# 预计算该卡被动对牌库单抽期望增幅的静态等价体力（每局每张牌只算 1 次，避免每次编译被动重扫牌库）
	var pool_sch: Dictionary = _get_pool_model(engine)
	var all_p_sch: Dictionary = pool_sch.get("all_tag_prob", {})
	var amp_sta_sch: float = float(pas.get("globalCardDiscount", 0))
	if pas.has("tagDiscounts") and typeof(pas["tagDiscounts"]) == TYPE_DICTIONARY:
		var td_s: Dictionary = pas["tagDiscounts"]
		for tk_s in td_s.keys():
			amp_sta_sch += float(all_p_sch.get(String(tk_s), 0.1)) * float(td_s[tk_s])
	if pas.has("anyTagDiscounts") and typeof(pas["anyTagDiscounts"]) == TYPE_ARRAY:
		for raw_rs in pas["anyTagDiscounts"]:
			if typeof(raw_rs) == TYPE_DICTIONARY:
				amp_sta_sch += _prob_any_tag_in_pool(pool_sch, (raw_rs as Dictionary).get("tags", [])) * float((raw_rs as Dictionary).get("amount", 0))
	if pas.has("onPlayTagTriggers") and typeof(pas["onPlayTagTriggers"]) == TYPE_ARRAY:
		for raw_ts in pas["onPlayTagTriggers"]:
			if typeof(raw_ts) == TYPE_DICTIONARY:
				var tr_s: Dictionary = raw_ts
				var p_hs: float = _prob_any_tag_in_pool(pool_sch, tr_s.get("tags", []))
				var auto_ks: int = int(tr_s.get("autoDrawPerTokens", pas.get("autoDrawPerTokens", 0)))
				var tok_eq_s: float = (float(tr_s.get("addSelfTokens", 0)) / float(auto_ks)) * 4.7 if auto_ks > 0 else float(tr_s.get("addSelfTokens", 0)) * 2.2
				var u_s: float = (
					float(tr_s.get("drawCards", 0)) * 4.7
					+ float(tr_s.get("drawThenDiscard", 0)) * 1.8
					+ tok_eq_s
					+ float(tr_s.get("autoChargeItemToken", 0)) * 2.85
					+ float(tr_s.get("sanityGain", 0)) * 0.42
					+ float(tr_s.get("bondGain", 0)) * 0.44
				)
				if tr_s.has("reward") and typeof(tr_s["reward"]) == TYPE_DICTIONARY:
					var rws: Dictionary = tr_s["reward"]
					for rks_s in rws.keys():
						var ks_s: String = String(rks_s)
						var vs_s: float = float(rws[rks_s])
						if ks_s == "drawCards":
							u_s += vs_s * 4.7
						elif ks_s == "trust" or ks_s == "opp" or ks_s == "clue":
							u_s += vs_s * 2.7
						elif ks_s == "hazard":
							u_s += vs_s * 2.25
						elif ks_s == "psy":
							u_s += vs_s * 1.85
						elif ks_s == "bond" or ks_s == "sanity":
							u_s += vs_s * 0.44
						else:
							u_s += vs_s * 1.0
				amp_sta_sch += p_hs * u_s
	if pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
		var mcs: Dictionary = pas["onPlayMinCostDraw"]
		amp_sta_sch += _prob_min_cost_in_pool(pool_sch, int(mcs.get("minBaseCost", 16))) * float(mcs.get("drawCards", 1)) * 4.7

	var info: Dictionary = {
		"id": cid,
		"type": ctype,
		"cost": cost,
		"tags": tags,
		"has_item_tokens": has_tok,
		"grants_perm_tags": ctype != "red",
		"has_passive": not pas.is_empty(),
		"has_discount_pas": has_discount_pas,
		"has_trigger_pas": has_trigger_pas,
		"has_blue_action": not ba.is_empty(),
		"ba_opp_need": ba_opp_need,
		"ba_no_opp": ba_no_opp_cached,
		"has_hazard_burst": has_haz_burst_sch,
		"amp_base_sta": amp_sta_sch,
		"has_token_redeem": not tr.is_empty(),
		"has_vp": not vp.is_empty(),
		"has_req": not req.is_empty(),
		"tier": tier,
		"pos_attr_sum": pos_attr_sum,
		"is_pure_terminal": is_pure_terminal,
		"is_bond_sacrifice": is_bond_sac,
		"imm_draws_info": imm_draws,
		"ba_draws_info": ba_draws
	}
	_card_schema_cache[cid] = info
	return info


# ==================== 第一层：零硬编码跨天流量与蓝卡机器动态仿真器 ====================

func _estimate_unit_sta_vp(rem_nights: int) -> float:
	if rem_nights <= 0:
		return 0.205
	if rem_nights == 1:
		return 0.225
	if rem_nights == 2:
		return 0.245
	return minf(0.30, 0.245 + 0.014 * float(rem_nights - 2))


func _make_sim_state(engine: WhiteRoomEngine, player: Dictionary, s_ref: Dictionary, candidate_hand: Array = []) -> Dictionary:
	var pid: String = String(player.get("id", "p2"))
	var p_attrs: Dictionary = player.get("attributes", {})
	var p_res: Dictionary = player.get("resources", {})
	var attrs: Dictionary = {}
	for ak in WhiteRoomEngine.ALL_ATTR_KEYS:
		attrs[ak] = float(p_attrs.get(ak, 0))
	var res: Dictionary = {}
	for rk in WhiteRoomEngine.ALL_RES_KEYS:
		res[rk] = float(p_res.get(rk, 0))

	var raw_tags: Dictionary = engine._count_player_in_play_tags(player)
	var tags: Dictionary = {}
	for tk in WhiteRoomEngine.ALL_TAG_KEYS:
		tags[tk] = int(raw_tags.get(tk, 0))
	for tk_extra in raw_tags.keys():
		var tks: String = String(tk_extra)
		if not tags.has(tks):
			tags[tks] = int(raw_tags[tk_extra])

	var blues: Array = []
	for bc in player.get("inPlayBlues", []):
		blues.append(String(bc))

	var greens: Array = player.get("inPlayGreens", [])
	var events: Array = player.get("settledEvents", [])
	var vp_cids: Array = []
	for cid_g in greens:
		var cs_g: String = String(cid_g)
		if engine._cards_by_id.has(cs_g) and typeof(engine._cards_by_id[cs_g].get("vp", null)) == TYPE_DICTIONARY and not (engine._cards_by_id[cs_g]["vp"] as Dictionary).is_empty():
			vp_cids.append(cs_g)
	for cs_b in blues:
		if engine._cards_by_id.has(cs_b) and typeof(engine._cards_by_id[cs_b].get("vp", null)) == TYPE_DICTIONARY and not (engine._cards_by_id[cs_b]["vp"] as Dictionary).is_empty():
			vp_cids.append(cs_b)
	for cid_e in events:
		var cs_e: String = String(cid_e)
		if engine._cards_by_id.has(cs_e) and typeof(engine._cards_by_id[cs_e].get("vp", null)) == TYPE_DICTIONARY and not (engine._cards_by_id[cs_e]["vp"] as Dictionary).is_empty():
			vp_cids.append(cs_e)

	var c_toks: Dictionary = {}
	var src_toks: Dictionary = player.get("cardTokens", {})
	for tk_c in src_toks.keys():
		c_toks[String(tk_c)] = int(src_toks[tk_c])

	var used_blues: Dictionary = {}
	for ub in player.get("activatedBluesToday", []):
		used_blues[String(ub)] = true
	var used_roles: Dictionary = {}
	for ur in player.get("activatedRolesToday", []):
		used_roles[String(ur)] = true

	var role_ids: Array = []
	for r_obj in engine._get_player_roles(player):
		role_ids.append(String((r_obj as Dictionary).get("id", "")))

	var own_seats: Dictionary = {}
	var opp_seats: Dictionary = {}
	var panel_cursors: Dictionary = {}
	var panel_total_seats: Dictionary = {}
	var panel_visited_d0: Dictionary = {}
	var total_own_seats: int = 0
	var total_all_seats: int = 0
	var person_rels: int = 0
	var pans_st: Dictionary = s_ref.get("autonomyPanels", {})

	for raw_pdef in engine._balance.get("autonomyPanels", []):
		var pdef: Dictionary = raw_pdef
		var pan_id: String = String(pdef.get("id", ""))
		var pst: Dictionary = pans_st.get(pan_id, {})
		var seats: Array = pst.get("seats", [])
		var my_cnt: int = engine._count_pid_in_seats(seats, pid)
		var tot_cnt: int = seats.size()
		own_seats[pan_id] = my_cnt
		opp_seats[pan_id] = maxi(0, tot_cnt - my_cnt)
		panel_total_seats[pan_id] = tot_cnt
		panel_cursors[pan_id] = int(pst.get("cursorIndex", pdef.get("initialCursor", 1)))
		panel_visited_d0[pan_id] = pst.get("visitedTodayBy", null) != null
		total_own_seats += my_cnt
		total_all_seats += tot_cnt
		if my_cnt > 0 and String(pdef.get("category", "")) == "person":
			person_rels += 1

	var lit_nodes: int = 0
	var inner_lit_nodes: int = 0
	var inner_map_vp: float = 0.0
	var owners: Dictionary = s_ref.get("mapNodeOwners", {})
	for nid_k in owners.keys():
		if String(owners[nid_k]) == pid:
			lit_nodes += 1
			var ns: String = String(nid_k)
			if engine._map_nodes_by_id.has(ns):
				var ndef: Dictionary = engine._map_nodes_by_id[ns]
				inner_map_vp += float(ndef.get("vp", 0))
				var r_ring: int = int(ndef.get("ring", 1))
				if r_ring == 2 or r_ring == 3:
					inner_lit_nodes += 1

	var outside_vp: float = 0.0
	var outside_lit_cnt: int = 0
	var out_owners: Dictionary = s_ref.get("outsideNodeOwners", {})
	var claimed_outside: Dictionary = {}
	for onid_k in out_owners.keys():
		var ons: String = String(onid_k)
		var ow: String = String(out_owners[onid_k])
		if not ow.is_empty():
			claimed_outside[ons] = ow
		if ow == pid:
			outside_lit_cnt += 1
			if engine._outside_nodes_by_id.has(ons):
				outside_vp += float(engine._outside_nodes_by_id[ons].get("vp", 0))

	var ms_vp: float = 0.0
	var claimed_ms_list: Array = s_ref.get("claimedMilestones", [])
	var claimed_ms_ids: Dictionary = {}
	for raw_cm in claimed_ms_list:
		var cm: Dictionary = raw_cm
		var mid_c: String = String(cm.get("milestoneId", ""))
		if not mid_c.is_empty():
			claimed_ms_ids[mid_c] = true
		if String(cm.get("playerId", "")) == pid:
			ms_vp += float(engine._milestones_by_id.get(mid_c, {}).get("vp", 4))

	var bond_ms_target: int = 0
	var bond_ms_vp: float = 0.0
	var max_ms_cnt: int = int(engine._balance.get("maxClaimedMilestones", 3))
	if claimed_ms_list.size() < max_ms_cnt:
		for raw_amid in s_ref.get("activeMilestoneIds", []):
			var amid: String = String(raw_amid)
			if not claimed_ms_ids.has(amid) and engine._milestones_by_id.has(amid):
				var mdef_b: Dictionary = engine._milestones_by_id[amid]
				if String(mdef_b.get("metric", "")) == "bond_value":
					bond_ms_target = int(mdef_b.get("targetValue", 75))
					bond_ms_vp = float(mdef_b.get("vp", 6))

	var bond_slope: float = 0.0
	var sanity_slope: float = 0.0
	var high_bond_req: int = 0
	var low_bond_rebound_req: int = -1
	var inspect_pool: Array = vp_cids.duplicate()
	for h_cid in candidate_hand:
		inspect_pool.append(String(h_cid))
	for raw_ic in inspect_pool:
		var ic: String = String(raw_ic)
		if not engine._cards_by_id.has(ic):
			continue
		var cdef: Dictionary = engine._cards_by_id[ic]
		if typeof(cdef.get("vp", null)) == TYPE_DICTIONARY:
			var vpd: Dictionary = cdef["vp"]
			var mult: float = float(vpd.get("multiplier", 1))
			if int(vpd.get("perBond", 0)) > 0:
				var w_b: float = 1.0 if vp_cids.has(ic) else 0.65
				bond_slope += w_b * (mult / float(maxi(1, int(vpd["perBond"]))))
			if int(vpd.get("perSanity", 0)) > 0:
				var w_s: float = 1.0 if vp_cids.has(ic) else 0.65
				sanity_slope += w_s * (mult / float(maxi(1, int(vpd["perSanity"]))))
		if candidate_hand.has(ic) and typeof(cdef.get("requirements", null)) == TYPE_DICTIONARY:
			var req_d: Dictionary = cdef["requirements"]
			var imm_d: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
			var is_bsac: bool = int(imm_d.get("bondLose", 0)) > 0
			if not is_bsac and int(req_d.get("minBond", 0)) >= 25 and int(player.get("bond", 25)) + 45 >= int(req_d["minBond"]):
				high_bond_req = maxi(high_bond_req, int(req_d["minBond"]))
			if req_d.has("maxBond"):
				low_bond_rebound_req = maxi(low_bond_rebound_req, int(req_d["maxBond"]))

	for raw_fa in s_ref.get("fundedAwards", []):
		if typeof(raw_fa) == TYPE_DICTIONARY:
			var aid: String = String((raw_fa as Dictionary).get("awardId", ""))
			if engine._awards_by_id.has(aid):
				var m_str: String = String(engine._awards_by_id[aid].get("metric", ""))
				if m_str == "bond_value":
					bond_slope += 0.065
				elif m_str == "sanity_value":
					sanity_slope += 0.055

	var tracks: Dictionary = s_ref.get("tracks", {})
	return {
		"pid": pid,
		"exp_val": float(player.get("expValue", 20)),
		"sanity": float(player.get("sanity", 70)),
		"bond": float(player.get("bond", 25)),
		"attrs": attrs,
		"res": res,
		"tags": tags,
		"in_play_blues": blues,
		"in_play_greens_cnt": greens.size(),
		"settled_events_cnt": events.size(),
		"vp_card_ids": vp_cids,
		"card_tokens": c_toks,
		"used_blues": used_blues,
		"used_roles": used_roles,
		"role_ids": role_ids,
		"auto_used": int(player.get("autonomyUsedToday", 0)),
		"extra_auto_lim": int(player.get("extraAutonomyLimit", 0)),
		"own_seats": own_seats,
		"opp_seats": opp_seats,
		"panel_cursors": panel_cursors,
		"panel_total_seats": panel_total_seats,
		"panel_visited": panel_visited_d0,
		"total_own_seats": total_own_seats,
		"total_all_seats": total_all_seats,
		"person_relations": person_rels,
		"lit_nodes": lit_nodes,
		"inner_lit_nodes": inner_lit_nodes,
		"map_vp": inner_map_vp,
		"outside_vp": outside_vp,
		"outside_lit_cnt": outside_lit_cnt,
		"claimed_outside": claimed_outside,
		"milestone_vp": ms_vp,
		"bond_vp_slope": bond_slope,
		"sanity_vp_slope": sanity_slope,
		"high_bond_req": high_bond_req,
		"low_bond_rebound_req": low_bond_rebound_req,
		"bond_ms_target": bond_ms_target,
		"bond_ms_vp": bond_ms_vp,
		"route_track": int(tracks.get("route", 0)),
		"auth_track": int(tracks.get("authority", 0)),
		"chaos_track": int(tracks.get("chaos", 0)),
		"claimed_chaos_steps": (s_ref.get("claimedChaosSteps", []) as Array).duplicate()
	}


func _clone_sim_state(src: Dictionary) -> Dictionary:
	return {
		"pid": String(src["pid"]),
		"exp_val": float(src["exp_val"]),
		"sanity": float(src["sanity"]),
		"bond": float(src["bond"]),
		"attrs": (src["attrs"] as Dictionary).duplicate(),
		"res": (src["res"] as Dictionary).duplicate(),
		"tags": (src["tags"] as Dictionary).duplicate(),
		"in_play_blues": (src["in_play_blues"] as Array).duplicate(),
		"in_play_greens_cnt": int(src["in_play_greens_cnt"]),
		"settled_events_cnt": int(src["settled_events_cnt"]),
		"vp_card_ids": (src["vp_card_ids"] as Array).duplicate(),
		"card_tokens": (src["card_tokens"] as Dictionary).duplicate(),
		"used_blues": (src["used_blues"] as Dictionary).duplicate(),
		"used_roles": (src["used_roles"] as Dictionary).duplicate(),
		"role_ids": (src["role_ids"] as Array).duplicate(),
		"auto_used": int(src["auto_used"]),
		"extra_auto_lim": int(src["extra_auto_lim"]),
		"own_seats": (src["own_seats"] as Dictionary).duplicate(),
		"opp_seats": (src["opp_seats"] as Dictionary).duplicate(),
		"panel_cursors": (src["panel_cursors"] as Dictionary).duplicate(),
		"panel_total_seats": (src["panel_total_seats"] as Dictionary).duplicate(),
		"panel_visited": (src["panel_visited"] as Dictionary).duplicate(),
		"total_own_seats": int(src["total_own_seats"]),
		"total_all_seats": int(src["total_all_seats"]),
		"person_relations": int(src["person_relations"]),
		"lit_nodes": int(src["lit_nodes"]),
		"inner_lit_nodes": int(src["inner_lit_nodes"]),
		"map_vp": float(src["map_vp"]),
		"outside_vp": float(src["outside_vp"]),
		"outside_lit_cnt": int(src.get("outside_lit_cnt", 0)),
		"claimed_outside": (src["claimed_outside"] as Dictionary).duplicate(),
		"milestone_vp": float(src["milestone_vp"]),
		"bond_vp_slope": float(src["bond_vp_slope"]),
		"sanity_vp_slope": float(src["sanity_vp_slope"]),
		"high_bond_req": int(src["high_bond_req"]),
		"low_bond_rebound_req": int(src.get("low_bond_rebound_req", -1)),
		"bond_ms_target": int(src.get("bond_ms_target", 0)),
		"bond_ms_vp": float(src.get("bond_ms_vp", 0.0)),
		"route_track": int(src["route_track"]),
		"auth_track": int(src["auth_track"]),
		"chaos_track": int(src["chaos_track"]),
		"claimed_chaos_steps": (src["claimed_chaos_steps"] as Array).duplicate()
	}


func _compile_sim_passives(engine: WhiteRoomEngine, sim: Dictionary) -> Dictionary:
	var global_disc: int = 0
	var tag_discs: Dictionary = {}
	var any_tag_discs: Array = []
	var psy_bonus: int = 0
	var trust_bonus: int = 0
	var disc_sta_bonus: int = 0
	var std_discs: Dictionary = {}
	var rel_trust_disc: int = 0
	var cursor_bonus: int = 0
	var extra_auto: int = 0
	var daily_first_redeem_bonus: int = 0
	var allow_dup_seat: bool = false
	var on_trust_talk: Dictionary = {}
	var light_node_sta: int = 0
	var light_node_toks: Array = []
	var sanity_lost_sta: int = 0
	var scheme_chaos_haz: int = 0
	var bonus_tag_trigs: Array = []
	var play_tag_trigs: Array = []
	var play_min_cost_trigs: Array = []
	var visit_panel_toks: Array = []
	var on_item_token_gained: Array = []
	var on_build_seat: Array = []
	var on_person_talk: Array = []
	var on_person_contact: Array = []
	var night_hi_san: Array = []
	var non_opp_action_blues: Array = []
	var opp_action_blues: Array = []
	var opp_blues_demand: int = 0
	var opp_blues_cnt: int = 0
	var has_hazard_burst: bool = false
	var sum_amp_sta: float = 0.0
	var extra_custom_pas_score: float = 0.0

	var sources: Array = []
	for rid in sim["role_ids"]:
		var rs: String = String(rid)
		if engine._roles_by_id.has(rs):
			var rdef: Dictionary = engine._roles_by_id[rs]
			if typeof(rdef.get("passive", null)) == TYPE_DICTIONARY:
				sources.append({"pas": rdef["passive"], "cid": ""})
				sum_amp_sta += 1.1
	for bcid in sim["in_play_blues"]:
		var cs: String = String(bcid)
		if engine._cards_by_id.has(cs):
			var cdef: Dictionary = engine._cards_by_id[cs]
			var sch_b: Dictionary = _analyze_card_schema(engine, cs)
			sum_amp_sta += float(sch_b.get("amp_base_sta", 0.0))
			if bool(sch_b.get("has_hazard_burst", false)):
				has_hazard_burst = true
			if bool(sch_b.get("has_blue_action", false)):
				var opp_n_b: int = int(sch_b.get("ba_opp_need", 0))
				if opp_n_b > 0:
					opp_action_blues.append(cs)
					opp_blues_demand += opp_n_b
					opp_blues_cnt += 1
				else:
					non_opp_action_blues.append(cs)
			if typeof(cdef.get("passive", null)) == TYPE_DICTIONARY:
				sources.append({"pas": cdef["passive"], "cid": cs})

	var known_keys: Dictionary = {
		"globalCardDiscount": true, "tagDiscounts": true, "anyTagDiscounts": true,
		"psyRateBonus": true, "trustRateBonus": true, "discardStaminaBonus": true,
		"standardActionDiscounts": true,
		"buildRelationTrustDiscount": true, "autonomyCursorBonus": true,
		"extraAutonomyLimit": true, "allowDuplicateAutonomySeat": true,
		"onTrustTalkReward": true, "onLightMapNode": true, "onSanityLostGainStamina": true,
		"onSchemeOrAdvanceChaosGainHazard": true, "onGainBonusTagTrigger": true,
		"onPlayTagTriggers": true, "autoDrawPerTokens": true,
		"onPlayMinCostDraw": true, "addSelfTokenOnVisitPanels": true, "nightHighSanityBonus": true,
		"dailyFirstItemRedeemBonus": true, "onAnyItemTokenGained": true, "onBuildAutonomySeat": true,
		"onPersonPanelTalk": true, "onPersonPanelContact": true
	}

	for item in sources:
		var pas: Dictionary = item["pas"]
		var src_cid: String = String(item["cid"])
		global_disc += int(pas.get("globalCardDiscount", 0))
		psy_bonus += int(pas.get("psyRateBonus", 0))
		trust_bonus += int(pas.get("trustRateBonus", 0))
		disc_sta_bonus += int(pas.get("discardStaminaBonus", 0))
		rel_trust_disc += int(pas.get("buildRelationTrustDiscount", 0))
		cursor_bonus += int(pas.get("autonomyCursorBonus", 0))
		extra_auto += int(pas.get("extraAutonomyLimit", 0))
		daily_first_redeem_bonus += int(pas.get("dailyFirstItemRedeemBonus", 0))
		if bool(pas.get("allowDuplicateAutonomySeat", false)):
			allow_dup_seat = true
		sanity_lost_sta += int(pas.get("onSanityLostGainStamina", 0))
		scheme_chaos_haz += int(pas.get("onSchemeOrAdvanceChaosGainHazard", 0))

		if pas.has("tagDiscounts") and typeof(pas["tagDiscounts"]) == TYPE_DICTIONARY:
			var td: Dictionary = pas["tagDiscounts"]
			for tk in td.keys():
				var ts: String = String(tk)
				tag_discs[ts] = int(tag_discs.get(ts, 0)) + int(td[tk])

		if pas.has("anyTagDiscounts") and typeof(pas["anyTagDiscounts"]) == TYPE_ARRAY:
			for raw_rule in pas["anyTagDiscounts"]:
				if typeof(raw_rule) == TYPE_DICTIONARY:
					any_tag_discs.append(raw_rule)

		if pas.has("standardActionDiscounts") and typeof(pas["standardActionDiscounts"]) == TYPE_DICTIONARY:
			var sad: Dictionary = pas["standardActionDiscounts"]
			for ak in sad.keys():
				var aks: String = String(ak)
				std_discs[aks] = int(std_discs.get(aks, 0)) + int(sad[ak])

		if pas.has("onTrustTalkReward") and typeof(pas["onTrustTalkReward"]) == TYPE_DICTIONARY:
			var trw: Dictionary = pas["onTrustTalkReward"]
			for rk in trw.keys():
				var rks: String = String(rk)
				on_trust_talk[rks] = int(on_trust_talk.get(rks, 0)) + int(trw[rk])

		if pas.has("onLightMapNode") and typeof(pas["onLightMapNode"]) == TYPE_DICTIONARY:
			var lmn: Dictionary = pas["onLightMapNode"]
			light_node_sta += int(lmn.get("staminaGain", 0))
			if int(lmn.get("addSelfTokens", 0)) > 0 or bool(lmn.get("includeOutside", false)):
				light_node_toks.append({"src_cid": src_cid, "spec": lmn})

		if pas.has("onAnyItemTokenGained") and typeof(pas["onAnyItemTokenGained"]) == TYPE_DICTIONARY:
			on_item_token_gained.append(pas["onAnyItemTokenGained"])

		if pas.has("onBuildAutonomySeat") and typeof(pas["onBuildAutonomySeat"]) == TYPE_DICTIONARY:
			on_build_seat.append(pas["onBuildAutonomySeat"])

		if pas.has("onPersonPanelTalk") and typeof(pas["onPersonPanelTalk"]) == TYPE_DICTIONARY:
			on_person_talk.append(pas["onPersonPanelTalk"])

		if pas.has("onPersonPanelContact") and typeof(pas["onPersonPanelContact"]) == TYPE_DICTIONARY:
			on_person_contact.append(pas["onPersonPanelContact"])

		if pas.has("onGainBonusTagTrigger") and typeof(pas["onGainBonusTagTrigger"]) == TYPE_DICTIONARY:
			bonus_tag_trigs.append(pas["onGainBonusTagTrigger"])

		if pas.has("onPlayTagTriggers") and typeof(pas["onPlayTagTriggers"]) == TYPE_ARRAY:
			for raw_tr in pas["onPlayTagTriggers"]:
				if typeof(raw_tr) == TYPE_DICTIONARY:
					var tr_d: Dictionary = raw_tr
					play_tag_trigs.append({
						"src_cid": src_cid,
						"tags": tr_d.get("tags", []),
						"include_self": bool(tr_d.get("includeSelf", false)),
						"trig": tr_d
					})

		if pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
			play_min_cost_trigs.append({
				"src_cid": src_cid,
				"spec": pas["onPlayMinCostDraw"]
			})

		if pas.has("addSelfTokenOnVisitPanels") and typeof(pas["addSelfTokenOnVisitPanels"]) == TYPE_DICTIONARY:
			visit_panel_toks.append({
				"src_cid": src_cid,
				"spec": pas["addSelfTokenOnVisitPanels"]
			})

		if pas.has("nightHighSanityBonus") and typeof(pas["nightHighSanityBonus"]) == TYPE_DICTIONARY:
			night_hi_san.append(pas["nightHighSanityBonus"])

		for raw_k in pas.keys():
			var ks: String = String(raw_k)
			if not known_keys.has(ks):
				var v_unk: Variant = pas[raw_k]
				if typeof(v_unk) == TYPE_INT or typeof(v_unk) == TYPE_FLOAT:
					extra_custom_pas_score += float(v_unk) * 0.22
				elif typeof(v_unk) == TYPE_BOOL and bool(v_unk):
					extra_custom_pas_score += 0.35
				elif typeof(v_unk) == TYPE_DICTIONARY or typeof(v_unk) == TYPE_ARRAY:
					extra_custom_pas_score += 0.45

	var sa_cfg: Dictionary = engine._balance.get("standardActions", {})
	var base_psy: int = int(engine._balance.get("basePsyRate", 2))
	var base_trust: int = int(engine._balance.get("baseTrustRate", 3))
	var base_disc: int = int(sa_cfg.get("discardCardStaminaGain", 1))
	var base_auto: int = int(engine._balance.get("baseAutonomyDailyLimit", 2))

	var eff_psy_rate: int = maxi(1, base_psy + psy_bonus)
	var eff_trust_rate: int = maxi(1, base_trust + trust_bonus)
	var eff_disc_gain: int = maxi(1, base_disc + disc_sta_bonus)

	var pool_p: Dictionary = _get_pool_model(engine)
	var all_probs_p: Dictionary = pool_p.get("all_tag_prob", {})
	var exp_disc_sta: float = float(global_disc)
	for tk_d in tag_discs.keys():
		var p_td0: float = float(all_probs_p.get(String(tk_d), 0.12))
		var p_td_b: float = (1.45 * p_td0) / (1.0 + 0.45 * p_td0)
		exp_disc_sta += p_td_b * float(tag_discs[tk_d])
	for raw_ar_d in any_tag_discs:
		var ar_d: Dictionary = raw_ar_d
		var p_ad0: float = _prob_any_tag_in_pool(pool_p, ar_d.get("tags", []))
		var p_ad_b: float = (1.45 * p_ad0) / (1.0 + 0.45 * p_ad0)
		exp_disc_sta += p_ad_b * float(ar_d.get("amount", 0))
	var rate_amp_p: float = 0.35 * float(maxi(0, eff_psy_rate - base_psy)) + 0.28 * float(maxi(0, eff_trust_rate - base_trust))
	exp_disc_sta += rate_amp_p

	var exp_autodraw: float = 0.0
	var exp_rebate_sta: float = float(all_probs_p.get("scheme", 0.12)) * float(scheme_chaos_haz) * 2.25
	for raw_pt_c in play_tag_trigs:
		var pt_c: Dictionary = raw_pt_c
		var tr_c: Dictionary = pt_c["trig"]
		var src_c: String = String(pt_c.get("src_cid", ""))
		var p0_c: float = _prob_any_tag_in_pool(pool_p, pt_c.get("tags", []))
		var pe_c: float = (1.45 * p0_c) / (1.0 + 0.45 * p0_c)
		exp_autodraw += pe_c * float(tr_c.get("drawCards", 0))
		var auto_kc: int = int(tr_c.get("autoDrawPerTokens", engine._get_card_auto_draw_per_tokens(src_c) if not src_c.is_empty() else 0))
		if auto_kc > 0 and int(tr_c.get("addSelfTokens", 0)) > 0:
			exp_autodraw += pe_c * (float(tr_c["addSelfTokens"]) / float(auto_kc))
		elif int(tr_c.get("addSelfTokens", 0)) > 0:
			exp_rebate_sta += pe_c * float(tr_c["addSelfTokens"]) * 2.2
		if int(tr_c.get("autoChargeItemToken", 0)) > 0:
			exp_rebate_sta += pe_c * float(tr_c["autoChargeItemToken"]) * (3.1 + 0.85 * float(on_item_token_gained.size()))
		exp_rebate_sta += pe_c * (float(tr_c.get("sanityGain", 0)) * 0.42 + float(tr_c.get("bondGain", 0)) * 0.44)
		if tr_c.has("reward") and typeof(tr_c["reward"]) == TYPE_DICTIONARY:
			var rwc: Dictionary = tr_c["reward"]
			for rkc in rwc.keys():
				var kcs: String = String(rkc)
				var vcs: float = float(rwc[rkc])
				if kcs == "drawCards":
					exp_autodraw += pe_c * vcs
				elif kcs == "trust" or kcs == "opp" or kcs == "clue":
					exp_rebate_sta += pe_c * vcs * 2.7
				elif kcs == "hazard":
					exp_rebate_sta += pe_c * vcs * 2.25
				elif kcs == "psy":
					exp_rebate_sta += pe_c * vcs * 1.85
				elif kcs == "bond" or kcs == "sanity":
					exp_rebate_sta += pe_c * vcs * 0.44
				else:
					exp_rebate_sta += pe_c * vcs
	for raw_mc_c in play_min_cost_trigs:
		var mc_spec: Dictionary = (raw_mc_c as Dictionary)["spec"]
		var p_mc: float = _prob_min_cost_in_pool(pool_p, int(mc_spec.get("minBaseCost", 16))) * 1.38
		exp_autodraw += p_mc * float(mc_spec.get("drawCards", 1))

	var cached_amp: float = minf(2.15, 0.16 * (sum_amp_sta + rate_amp_p))

	return {
		"global_discount": global_disc,
		"tag_discounts": tag_discs,
		"any_tag_discounts": any_tag_discs,
		"psy_rate": eff_psy_rate,
		"trust_rate": eff_trust_rate,
		"discard_gain": eff_disc_gain,
		"std_discounts": std_discs,
		"rel_trust_discount": rel_trust_disc,
		"cursor_bonus": cursor_bonus,
		"auto_limit": maxi(1, base_auto + int(sim["extra_auto_lim"]) + extra_auto),
		"daily_first_redeem_bonus": daily_first_redeem_bonus,
		"allow_dup_seat": allow_dup_seat,
		"on_trust_talk": on_trust_talk,
		"light_node_sta": light_node_sta,
		"light_node_toks": light_node_toks,
		"sanity_lost_sta": sanity_lost_sta,
		"scheme_chaos_haz": scheme_chaos_haz,
		"bonus_tag_trigs": bonus_tag_trigs,
		"play_tag_trigs": play_tag_trigs,
		"play_min_cost_trigs": play_min_cost_trigs,
		"visit_panel_toks": visit_panel_toks,
		"on_item_token_gained": on_item_token_gained,
		"on_build_seat": on_build_seat,
		"on_person_talk": on_person_talk,
		"on_person_contact": on_person_contact,
		"night_hi_san": night_hi_san,
		"non_opp_action_blues": non_opp_action_blues,
		"opp_action_blues": opp_action_blues,
		"opp_blues_demand": opp_blues_demand,
		"opp_blues_cnt": opp_blues_cnt,
		"has_hazard_burst": has_hazard_burst,
		"extra_custom_pas_score": extra_custom_pas_score,
		"exp_disc_sta_per_card": exp_disc_sta,
		"exp_autodraw_per_play": exp_autodraw,
		"exp_rebate_sta_eq_per_play": exp_rebate_sta,
		"cached_engine_amp_vp": cached_amp
	}


func _sim_effective_card_cost(pas: Dictionary, cdef: Dictionary) -> int:
	var disc: int = int(pas["global_discount"])
	var c_tags: Array = cdef.get("tags", [])
	var unique_tags: Array[String] = []
	for raw_tg in c_tags:
		var ts_u: String = String(raw_tg)
		if not unique_tags.has(ts_u):
			unique_tags.append(ts_u)
	var td: Dictionary = pas["tag_discounts"]
	for tg in unique_tags:
		disc += int(td.get(tg, 0))
	for raw_rule in pas["any_tag_discounts"]:
		var rule: Dictionary = raw_rule
		var r_tags: Array = rule.get("tags", [])
		var matched: bool = false
		for tg2 in unique_tags:
			if r_tags.has(tg2):
				matched = true
				break
		if matched:
			disc += int(rule.get("amount", 0))
	return maxi(0, int(cdef.get("cost", 0)) - disc)


func _expected_free_draw_vp(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, rem_nights: int) -> float:
	var deck_left: int = _get_public_deck_avail(engine)
	if deck_left <= 0 and not engine.state.is_empty() and (engine.state.get("drawPile", []) as Array).is_empty() and (engine.state.get("discardPile", []) as Array).is_empty() and engine.sim_blind_deck_avail <= 0:
		return 0.05

	var disc_bonus_vp: float = float(maxi(0, int(pas["discard_gain"]) - 1)) * 0.16
	var exp_disc: float = float(pas.get("exp_disc_sta_per_card", 0.0))
	var exp_auto: float = float(pas.get("exp_autodraw_per_play", 0.0))
	var exp_reb: float = float(pas.get("exp_rebate_sta_eq_per_play", 0.0))
	var chain_mult: float = 1.0 / maxf(0.45, 1.0 - 0.80 * exp_auto)
	var sta_u: float = _estimate_unit_sta_vp(rem_nights)
	var res_d: Dictionary = sim["res"]
	var cur_pow: float = float(res_d.get("stamina", 0.0)) + float(res_d.get("psy", 0.0)) * float(pas["psy_rate"]) + float(res_d.get("trust", 0.0)) * float(pas["trust_rate"])

	if rem_nights <= 0:
		if cur_pow < 4.0:
			return 0.12 + disc_bonus_vp
		var eff_avg_c: float = maxf(3.0, 9.0 - exp_disc)
		var fin_scale: float = clampf(cur_pow / (eff_avg_c * 1.8), 0.28, 1.0)
		var fin_amp: float = (exp_disc * 0.16 + exp_reb * 0.15)
		return minf(3.2, (0.48 + fin_amp) * chain_mult * fin_scale + disc_bonus_vp)

	var attrs_d: Dictionary = sim["attrs"]
	var nightly_pow: float = float(sim["exp_val"]) + float(attrs_d.get("physique", 0.0)) + float(attrs_d.get("compute", 0.0)) * float(pas["psy_rate"]) + float(attrs_d.get("charm", 0.0)) * float(pas["trust_rate"])
	var play_prob: float = clampf((cur_pow + float(rem_nights) * nightly_pow * 0.55) / maxf(18.0, (9.4 - minf(5.5, exp_disc)) * 4.5), 0.58, 0.94)
	var base_vp: float = 0.84 + minf(0.40, 0.095 * float(rem_nights))
	var engine_per_play_vp: float = (exp_disc * sta_u * 0.86 + exp_reb * sta_u * 0.82) * play_prob
	return minf(3.6, (base_vp + engine_per_play_vp) * chain_mult + disc_bonus_vp)


func _expected_salvage_vp(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, rem_nights: int, sample_cnt: int) -> float:
	if _active_public_discard.is_empty():
		if engine.sim_blind_mode and engine.sim_blind_discard_avail > 0:
			return _expected_free_draw_vp(engine, sim, pas, rem_nights) * (0.88 + 0.08 * minf(4.0, float(sample_cnt)))
		return 0.0
	var base_draw: float = _expected_free_draw_vp(engine, sim, pas, rem_nights)
	var eff_k: float = float(mini(sample_cnt, _active_public_discard.size()))
	return base_draw * (0.94 + 0.10 * log(maxf(1.0, eff_k)))


func _marginal_resource_vp(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, rkey: String, rem_nights: int, pace_ctx: Dictionary) -> float:
	var sta_u: float = _estimate_unit_sta_vp(rem_nights)
	var res_d: Dictionary = sim["res"]
	match rkey:
		"stamina":
			return sta_u
		"psy":
			var p_stock: float = float(res_d.get("psy", 0.0))
			var sat_p: float = 0.92 if p_stock <= 6.0 else (0.72 if p_stock <= 12.0 else 0.48)
			return float(pas["psy_rate"]) * sta_u * sat_p
		"trust":
			var t_stock: float = float(res_d.get("trust", 0.0))
			var sat_t: float = 0.90 if t_stock <= 6.0 else (0.72 if t_stock <= 12.0 else 0.50)
			return float(pas["trust_rate"]) * sta_u * sat_t
		"opp":
			var opp_blues_n: int = int(pas.get("opp_blues_demand", 0))
			var tot_demand: float = float(pas["auto_limit"]) + float(opp_blues_n)
			var cur_free: float = float((sim["attrs"] as Dictionary).get("freedom", 0.0))
			if cur_free < tot_demand:
				return 1.12 if rem_nights >= 1 else 0.72
			if float(res_d.get("opp", 0.0)) <= float(opp_blues_n + 1):
				return 0.52
			var san_gap: float = maxf(0.0, 85.0 - float(sim["sanity"]))
			var idle_rate: float = float(engine._balance.get("idleOpportunitySanityRate", 3))
			return maxf(0.16, minf(san_gap, idle_rate) * (0.025 + float(sim["sanity_vp_slope"])))
		"clue":
			var pace_adj: float = float(pace_ctx.get("track_step_pace_vp", 0.0))
			var route_max: int = int(engine._balance.get("routeMax", 12))
			var route_val: float = (1.0 + float(rem_nights) * sta_u + pace_adj + 0.22) / 4.0 if int(sim["route_track"]) < route_max else 0.16
			var out_val: float = 0.36 if rem_nights >= 1 else 0.28
			return maxf(route_val, out_val)
		"hazard":
			var pace_adj_c: float = float(pace_ctx.get("track_step_pace_vp", 0.0))
			var chaos_max: int = int(engine._balance.get("chaosMax", 14))
			var chaos_val: float = (1.0 + float(rem_nights) * sta_u + pace_adj_c + 0.15) / 4.0 if int(sim["chaos_track"]) < chaos_max else 0.08
			if bool(pas.get("has_hazard_burst", false)):
				return maxf(chaos_val, 3.0 * sta_u + 0.18)
			return chaos_val
		"bond":
			return _marginal_vital_or_token_vp(engine, sim, pas, "", 0.0, 1.0, 0.0, rem_nights)
		"sanity":
			return _marginal_vital_or_token_vp(engine, sim, pas, "", 1.0, 0.0, 0.0, rem_nights)
	return 0.2


func _marginal_vital_or_token_vp(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, cid: String, delta_san: float, delta_bond: float, delta_tok: float, rem_nights: int) -> float:
	var val: float = 0.0
	var max_san: float = float(engine._balance.get("maxSanity", 100))
	var max_bond: float = float(engine._balance.get("maxBond", 100))

	if delta_san != 0.0:
		var before_s: float = float(sim["sanity"])
		var after_s: float = clampf(before_s + delta_san, 0.0, max_san)
		var real_ds: float = after_s - before_s
		val += real_ds * float(sim["sanity_vp_slope"])
		if after_s <= 0.0 and before_s > 0.0:
			val -= 4.5
		elif after_s < 18.0 and real_ds < 0.0:
			val -= (18.0 - after_s) * 0.08
		elif before_s < 35.0 and real_ds > 0.0:
			val += minf(real_ds, 35.0 - before_s) * 0.045
		for raw_nb in pas["night_hi_san"]:
			var nb: Dictionary = raw_nb
			var req_s: float = float(nb.get("minSanity", 80))
			if before_s < req_s and after_s >= req_s and rem_nights >= 1:
				val += 0.55
			elif before_s >= req_s and after_s < req_s and rem_nights >= 1:
				val -= 0.55

	if delta_bond != 0.0:
		var before_b: float = float(sim["bond"])
		var after_b: float = clampf(before_b + delta_bond, 0.0, max_bond)
		var real_db: float = after_b - before_b
		val += real_db * float(sim["bond_vp_slope"])
		var hb_req: int = int(sim["high_bond_req"])
		var lb_reb: int = int(sim.get("low_bond_rebound_req", -1))
		var ms_t: int = int(sim.get("bond_ms_target", 0))
		var ms_v: float = float(sim.get("bond_ms_vp", 0.0))

		# 左翼：手握低羁绊反转牌时，压进低羁绊窗口获得解锁红利，未打出前严禁提前拉高羁绊卡死自己
		if lb_reb >= 0:
			if before_b > float(lb_reb) and after_b <= float(lb_reb):
				val += 1.35
			elif before_b <= float(lb_reb) and after_b > float(lb_reb):
				val -= 1.25
			elif real_db < 0.0 and before_b > float(lb_reb):
				val += minf(-real_db, before_b - float(lb_reb)) * 0.025

		# 右翼：手握中高羁绊门槛牌或冲刺活跃羁绊里程碑时，赋予羁绊解锁与冲线期权价值
		if hb_req > 0 and lb_reb < 0:
			if before_b >= float(hb_req) and after_b < float(hb_req):
				val -= 1.45
			elif before_b < float(hb_req) and real_db > 0.0:
				val += minf(real_db, float(hb_req) - before_b) * 0.048

		if ms_t > 0 and lb_reb < 0 and (before_b >= 35.0 or after_b >= 45.0):
			if before_b < float(ms_t) and after_b >= float(ms_t):
				val += ms_v * 0.35
			elif before_b >= float(ms_t) and after_b < float(ms_t):
				val -= ms_v * 0.40
			elif real_db > 0.0 and before_b >= 38.0 and before_b < float(ms_t):
				val += minf(real_db, float(ms_t) - before_b) * (ms_v * 0.25 / 35.0)
		elif hb_req <= 0 and lb_reb < 0 and rem_nights >= 2 and before_b >= 18.0:
			var pool_b: Dictionary = _get_pool_model(engine)
			var gate_opt_slope: float = float(pool_b.get("bond_gate_prob", 0.08)) * 0.16
			if after_b < 45.0 or before_b < 45.0:
				var span_mid: float = clampf(after_b, 15.0, 45.0) - clampf(before_b, 15.0, 45.0)
				val += span_mid * gate_opt_slope

	if delta_tok != 0.0 and not cid.is_empty() and engine._cards_by_id.has(cid):
		var cdef: Dictionary = engine._cards_by_id[cid]
		var auto_n: int = engine._get_card_auto_draw_per_tokens(cid)
		if auto_n > 0 and delta_tok > 0.0:
			val += (delta_tok / float(auto_n)) * _expected_free_draw_vp(engine, sim, pas, rem_nights)
		else:
			var tok_unit: float = 0.0
			if typeof(cdef.get("vp", null)) == TYPE_DICTIONARY:
				var vpd: Dictionary = cdef["vp"]
				if int(vpd.get("perSelfToken", 0)) > 0:
					tok_unit = maxf(tok_unit, float(vpd.get("multiplier", 1)) / float(vpd["perSelfToken"]))
			if typeof(cdef.get("tokenRedeem", null)) == TYPE_DICTIONARY:
				var trd: Dictionary = cdef["tokenRedeem"]
				var min_tr: float = maxf(2.0, float(trd.get("minTokens", 2)))
				var eff_sta_tok: float = maxf(0.0, float(trd.get("staminaPerToken", 3)) + float(pas.get("daily_first_redeem_bonus", 0)) / min_tr)
				tok_unit = maxf(tok_unit, eff_sta_tok * _estimate_unit_sta_vp(rem_nights))
			if typeof(cdef.get("blueAction", null)) == TYPE_DICTIONARY:
				var bad: Dictionary = cdef["blueAction"]
				if int(bad.get("spendSelfTokens", 0)) > 0:
					tok_unit = maxf(tok_unit, 0.72)
			val += delta_tok * maxf(0.45, tok_unit)
		if delta_tok > 0.0 and _is_chargeable_item_card(cdef):
			for raw_itg in pas.get("on_item_token_gained", []):
				val += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_itg, rem_nights, {}, false)

	return val


func _is_chargeable_item_card(cdef: Dictionary) -> bool:
	return bool(cdef.get("hasItemTokens", false)) and not bool(cdef.get("isAutoDrawCounter", false))


func _sim_has_chargeable_item_in_play(engine: WhiteRoomEngine, sim: Dictionary) -> bool:
	for raw_bc in sim["in_play_blues"]:
		var bc: String = String(raw_bc)
		if engine._cards_by_id.has(bc) and _is_chargeable_item_card(engine._cards_by_id[bc]):
			return true
	return false


func _sim_eval_or_apply_passive_reward_spec(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	spec: Dictionary,
	rem_nights: int,
	pace_ctx: Dictionary,
	apply_mut: bool
) -> float:
	if spec.is_empty():
		return 0.0
	var v_vp: float = 0.0
	var t_res: Dictionary = sim["res"]
	var max_san: float = float(engine._balance.get("maxSanity", 100))
	var max_bond: float = float(engine._balance.get("maxBond", 100))

	if spec.has("resourcesGain") and typeof(spec["resourcesGain"]) == TYPE_DICTIONARY:
		var rg: Dictionary = spec["resourcesGain"]
		for rk in rg.keys():
			var rks: String = String(rk)
			var gv: float = float(rg[rk])
			if apply_mut:
				t_res[rks] = float(t_res.get(rks, 0.0)) + gv
			else:
				v_vp += gv * _marginal_resource_vp(engine, sim, pas, rks, rem_nights, pace_ctx)
	for rk_flat in WhiteRoomEngine.ALL_RES_KEYS:
		if spec.has(rk_flat):
			var gvf: float = float(spec[rk_flat])
			if apply_mut:
				t_res[rk_flat] = float(t_res.get(rk_flat, 0.0)) + gvf
			else:
				v_vp += gvf * _marginal_resource_vp(engine, sim, pas, rk_flat, rem_nights, pace_ctx)
	var ds: float = float(spec.get("sanityGain", spec.get("sanity", 0)))
	if ds != 0.0:
		if apply_mut:
			sim["sanity"] = clampf(float(sim["sanity"]) + ds, 0.0, max_san)
		else:
			v_vp += _marginal_vital_or_token_vp(engine, sim, pas, "", ds, 0.0, 0.0, rem_nights)
	var db: float = float(spec.get("bondGain", spec.get("bond", 0)))
	if db != 0.0:
		if apply_mut:
			sim["bond"] = clampf(float(sim["bond"]) + db, 0.0, max_bond)
		else:
			v_vp += _marginal_vital_or_token_vp(engine, sim, pas, "", 0.0, db, 0.0, rem_nights)
	var de: float = float(spec.get("expValue", 0))
	if de != 0.0:
		if apply_mut:
			sim["exp_val"] = float(sim["exp_val"]) + de
		else:
			v_vp += de * (1.0 + float(rem_nights) * _estimate_unit_sta_vp(maxi(0, rem_nights - 1)))
	var dr_n: int = int(spec.get("drawCards", 0))
	if dr_n > 0:
		v_vp += float(dr_n) * _expected_free_draw_vp(engine, sim, pas, rem_nights)
	return v_vp


func _sim_add_tokens_with_autodraw(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, cid: String, add_n: int, rem_nights: int, pace_ctx: Dictionary = {}) -> float:
	if cid.is_empty() or add_n <= 0:
		return 0.0
	var c_toks: Dictionary = sim["card_tokens"]
	var cur_t: int = int(c_toks.get(cid, 0)) + add_n
	var auto_n: int = engine._get_card_auto_draw_per_tokens(cid)
	var bonus_vp: float = 0.0
	if auto_n > 0:
		while cur_t >= auto_n:
			cur_t -= auto_n
			bonus_vp += _expected_free_draw_vp(engine, sim, pas, rem_nights)
	c_toks[cid] = cur_t
	if engine._cards_by_id.has(cid) and _is_chargeable_item_card(engine._cards_by_id[cid]):
		for raw_itg in pas.get("on_item_token_gained", []):
			bonus_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_itg, rem_nights, pace_ctx, true)
	return bonus_vp


func _sim_auto_charge_lowest_item_token(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, charge_cnt: int, rem_nights: int, pace_ctx: Dictionary, apply_mut: bool) -> float:
	if charge_cnt <= 0:
		return 0.0
	var item_blues: Array = []
	for raw_bc in sim["in_play_blues"]:
		var bc: String = String(raw_bc)
		if engine._cards_by_id.has(bc) and _is_chargeable_item_card(engine._cards_by_id[bc]):
			item_blues.append(bc)
	if item_blues.is_empty():
		return 0.0
	var c_toks: Dictionary = sim["card_tokens"]
	var v_vp: float = 0.0
	for _i in range(charge_cnt):
		var best_cid: String = ""
		var best_cnt: int = 999999
		for bc2 in item_blues:
			var cur_c: int = int(c_toks.get(String(bc2), 0))
			if cur_c < best_cnt:
				best_cnt = cur_c
				best_cid = String(bc2)
		if best_cid.is_empty():
			break
		if apply_mut:
			v_vp += _sim_add_tokens_with_autodraw(engine, sim, pas, best_cid, 1, rem_nights, pace_ctx)
		else:
			v_vp += _marginal_vital_or_token_vp(engine, sim, pas, best_cid, 0.0, 0.0, 1.0, rem_nights)
	return v_vp


func _sim_pick_best_item_token_target(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, add_n: int, rem_nights: int) -> String:
	var best_cid: String = ""
	var best_val: float = -1e9
	var c_toks: Dictionary = sim["card_tokens"]
	for raw_bc in sim["in_play_blues"]:
		var bc: String = String(raw_bc)
		if not engine._cards_by_id.has(bc):
			continue
		var cdef: Dictionary = engine._cards_by_id[bc]
		if not _is_chargeable_item_card(cdef):
			continue
		var cur_t: int = int(c_toks.get(bc, 0))
		var auto_n: int = engine._get_card_auto_draw_per_tokens(bc)
		var sc: float = 0.0
		if auto_n > 0:
			var crosses: int = int((cur_t + add_n) / auto_n) - int(cur_t / auto_n)
			sc = float(crosses) * _expected_free_draw_vp(engine, sim, pas, rem_nights) + float((cur_t + add_n) % auto_n) * 0.45
		else:
			sc = _marginal_vital_or_token_vp(engine, sim, pas, bc, 0.0, 0.0, float(add_n), rem_nights)
			if typeof(cdef.get("vp", null)) == TYPE_DICTIONARY and int((cdef["vp"] as Dictionary).get("perSelfToken", 0)) > 0:
				var per_t: int = int((cdef["vp"] as Dictionary)["perSelfToken"])
				var step_gain: int = int((cur_t + add_n) / per_t) - int(cur_t / per_t)
				sc += float(step_gain) * 0.25
		if sc > best_val:
			best_val = sc
			best_cid = bc
	return best_cid


func _sim_eval_effect_readonly(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	eff: Dictionary,
	self_cid: String,
	rem_nights: int,
	pace_ctx: Dictionary
) -> float:
	if eff.is_empty():
		return 0.0

	var t_res: Dictionary = sim["res"]
	var t_attrs: Dictionary = sim["attrs"]
	var virtual_vp: float = 0.0
	var min_phy: float = float(engine._balance.get("minPhysique", -5))
	var pace_step_vp: float = float(pace_ctx.get("track_step_pace_vp", 0.0))
	var sta_u: float = _estimate_unit_sta_vp(rem_nights)
	var sta_u_next: float = _estimate_unit_sta_vp(maxi(0, rem_nights - 1))

	if eff.has("sanitySpend"):
		var sp_s: float = float(eff["sanitySpend"])
		virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, -sp_s, 0.0, 0.0, rem_nights)
		if sp_s > 0.0 and float(sim["sanity"]) > 0.0 and int(pas["sanity_lost_sta"]) > 0:
			virtual_vp += float(pas["sanity_lost_sta"]) * sta_u

	if eff.has("resourcesSpend") and typeof(eff["resourcesSpend"]) == TYPE_DICTIONARY:
		var r_sp: Dictionary = eff["resourcesSpend"]
		for rk in r_sp.keys():
			var rks: String = String(rk)
			virtual_vp -= float(r_sp[rk]) * _marginal_resource_vp(engine, sim, pas, rks, rem_nights, pace_ctx)

	if eff.has("spendSelfTokens") and not self_cid.is_empty():
		virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, 0.0, 0.0, -float(eff["spendSelfTokens"]), rem_nights)

	var b_lose: float = float(eff.get("bondLose", 0))
	if b_lose > 0.0:
		virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, 0.0, -b_lose, 0.0, rem_nights)

	if eff.has("bondGain"):
		virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, 0.0, float(eff["bondGain"]), 0.0, rem_nights)

	if eff.has("sanityGain"):
		virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, float(eff["sanityGain"]), 0.0, 0.0, rem_nights)

	if eff.has("expValue"):
		virtual_vp += float(eff["expValue"]) * (1.0 + float(rem_nights) * sta_u_next)

	if eff.has("attributes") and typeof(eff["attributes"]) == TYPE_DICTIONARY:
		var at_d: Dictionary = eff["attributes"]
		for ak in at_d.keys():
			var aks: String = String(ak)
			var da: float = float(at_d[ak])
			var fl: float = min_phy if aks == "physique" else 0.0
			var old_a: float = float(t_attrs.get(aks, 0.0))
			var new_a: float = maxf(fl, old_a + da)
			var prod_rk: String = "stamina"
			match aks:
				"physique": prod_rk = "stamina"
				"compute": prod_rk = "psy"
				"charm": prod_rk = "trust"
				"freedom": prod_rk = "opp"
				"perception": prod_rk = "clue"
				"scheme": prod_rk = "hazard"
			virtual_vp += (new_a - old_a) * float(rem_nights) * _marginal_resource_vp(engine, sim, pas, prod_rk, maxi(0, rem_nights - 1), pace_ctx)

	if eff.has("resourcesGain") and typeof(eff["resourcesGain"]) == TYPE_DICTIONARY:
		var rg_d: Dictionary = eff["resourcesGain"]
		for rk2 in rg_d.keys():
			var rks2: String = String(rk2)
			virtual_vp += float(rg_d[rk2]) * _marginal_resource_vp(engine, sim, pas, rks2, rem_nights, pace_ctx)

	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		var sgd: Dictionary = eff["scaledGain"]
		var factor: float = 0.0
		if sgd.has("perTag"):
			factor = float((sim["tags"] as Dictionary).get(String(sgd["perTag"]), 0))
		elif bool(sgd.get("perOwnLitNodes", false)):
			factor = float(int(sim["lit_nodes"]) + int(sim.get("outside_lit_cnt", 0)) + int(eff.get("lightMapNodes", 0)) + int(eff.get("lightOuterMapNodes", 0)))
		elif bool(sgd.get("perAllAutonomySeats", false)):
			factor = float(sim["total_all_seats"])
		elif bool(sgd.get("perOwnAutonomySeats", false)):
			factor = float(sim["total_own_seats"])
		elif bool(sgd.get("perSettledEvent", false)):
			factor = float(sim["settled_events_cnt"])
		if sgd.has("maxFactor"):
			factor = minf(factor, float(sgd["maxFactor"]))
		var tot_g: float = maxf(0.0, factor) * float(sgd.get("amount", 0))
		if tot_g > 0.0:
			var attr_target: String = String(sgd.get("attribute", ""))
			var tr_res: String = attr_target if not attr_target.is_empty() else String(sgd.get("resource", "stamina"))
			if tr_res == "sanity":
				virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, tot_g, 0.0, 0.0, rem_nights)
			elif tr_res == "bond":
				virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, 0.0, tot_g, 0.0, rem_nights)
			elif tr_res == "expValue":
				virtual_vp += tot_g * (1.0 + float(rem_nights) * sta_u_next)
			elif WhiteRoomEngine.ALL_ATTR_KEYS.has(tr_res):
				var prod_rk_sg: String = "stamina"
				match tr_res:
					"physique": prod_rk_sg = "stamina"
					"compute": prod_rk_sg = "psy"
					"charm": prod_rk_sg = "trust"
					"freedom": prod_rk_sg = "opp"
					"perception": prod_rk_sg = "clue"
					"scheme": prod_rk_sg = "hazard"
				virtual_vp += tot_g * float(rem_nights) * _marginal_resource_vp(engine, sim, pas, prod_rk_sg, maxi(0, rem_nights - 1), pace_ctx)
			else:
				virtual_vp += tot_g * _marginal_resource_vp(engine, sim, pas, tr_res, rem_nights, pace_ctx)

	if eff.has("addSelfTokens") and not self_cid.is_empty():
		virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, self_cid, 0.0, 0.0, float(eff["addSelfTokens"]), rem_nights)

	if eff.has("addAnyItemTokens"):
		var add_any: int = int(eff["addAnyItemTokens"])
		var best_it: String = _sim_pick_best_item_token_target(engine, sim, pas, add_any, rem_nights)
		if not best_it.is_empty():
			virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, best_it, 0.0, 0.0, float(add_any), rem_nights)

	if eff.has("extraAutonomyLimit"):
		virtual_vp += float(eff["extraAutonomyLimit"]) * float(rem_nights + 1) * 0.65

	if eff.has("advanceAuthority"):
		var auth_max: int = int(engine._balance.get("authorityMax", 8))
		var avail_a: int = maxi(0, mini(int(eff["advanceAuthority"]), auth_max - int(sim["auth_track"])))
		if avail_a > 0:
			virtual_vp += float(avail_a) * (1.0 + float(rem_nights) * sta_u_next + pace_step_vp)

	if eff.has("advanceChaos"):
		var chaos_max: int = int(engine._balance.get("chaosMax", 14))
		var auth_max2: int = int(engine._balance.get("authorityMax", 8))
		var cur_ch: int = int(sim["chaos_track"])
		var steps_c: int = int(eff["advanceChaos"])
		var cl_steps: Array = sim["claimed_chaos_steps"]
		var did_adv: bool = false
		for _j in range(steps_c):
			if cur_ch < chaos_max:
				cur_ch += 1
				did_adv = true
				virtual_vp += 1.0 + float(rem_nights) * sta_u_next + pace_step_vp
				for raw_cb in engine._balance.get("chaosTrackBonuses", []):
					var cb: Dictionary = raw_cb
					var b_step: int = int(cb.get("step", -1))
					if b_step == cur_ch and not cl_steps.has(b_step):
						var rew_c: Dictionary = cb.get("reward", {})
						var use_fb: bool = int(rew_c.get("advanceAuthority", 0)) > 0 and int(sim["auth_track"]) >= auth_max2 and cb.has("fallbackReward")
						var chosen_cb: Dictionary = cb["fallbackReward"] if use_fb else rew_c
						virtual_vp += _sim_eval_effect_readonly(engine, sim, pas, chosen_cb, "", rem_nights, pace_ctx)
		if did_adv and int(pas["scheme_chaos_haz"]) > 0:
			virtual_vp += float(pas["scheme_chaos_haz"]) * _marginal_resource_vp(engine, sim, pas, "hazard", rem_nights, pace_ctx)

	var map_lights: int = int(eff.get("lightOuterMapNodes", 0)) + int(eff.get("lightMapNodes", 0))
	if map_lights > 0:
		var outer_only: bool = int(eff.get("lightOuterMapNodes", 0)) > 0 and int(eff.get("lightMapNodes", 0)) <= 0
		var route_max2: int = int(engine._balance.get("routeMax", 12))
		var cur_rt: int = int(sim["route_track"])
		for _m in range(map_lights):
			if not outer_only and int(sim["auth_track"]) >= int(engine._balance.get("midRingAuthorityReq", 3)):
				virtual_vp += 1.25
			if int(pas["light_node_sta"]) > 0:
				virtual_vp += float(pas["light_node_sta"]) * sta_u
			for raw_lmt in pas.get("light_node_toks", []):
				var lmt: Dictionary = raw_lmt
				var add_lt: int = int((lmt["spec"] as Dictionary).get("addSelfTokens", 0))
				if add_lt > 0 and not String(lmt["src_cid"]).is_empty():
					virtual_vp += _marginal_vital_or_token_vp(engine, sim, pas, String(lmt["src_cid"]), 0.0, 0.0, float(add_lt), rem_nights)
			virtual_vp += 0.55
			if cur_rt < route_max2:
				cur_rt += 1
				virtual_vp += 1.0 + float(rem_nights) * sta_u_next + pace_step_vp

	if int(eff.get("drawCards", 0)) > 0:
		virtual_vp += float(eff["drawCards"]) * _expected_free_draw_vp(engine, sim, pas, rem_nights)

	if int(eff.get("lookTopPickOne", 0)) > 0:
		var look_k: int = maxi(1, int(eff["lookTopPickOne"]))
		virtual_vp += _expected_free_draw_vp(engine, sim, pas, rem_nights) * (1.0 + 0.24 * log(float(look_k)))

	if int(eff.get("salvageFromDiscard", 0)) > 0:
		virtual_vp += _expected_salvage_vp(engine, sim, pas, rem_nights, int(eff["salvageFromDiscard"]))

	if int(eff.get("drawThenDiscard", 0)) > 0:
		virtual_vp += float(eff["drawThenDiscard"]) * maxf(0.22, _expected_free_draw_vp(engine, sim, pas, rem_nights) * 0.42)

	if bool(eff.get("peekTopBuyOrDiscard", false)):
		var buy_c: float = float(engine._balance.get("cardBuyCost", 3))
		if float(t_res.get("stamina", 0.0)) >= buy_c:
			virtual_vp += maxf(0.08, _expected_free_draw_vp(engine, sim, pas, rem_nights) - buy_c * sta_u)

	if bool(eff.get("settleOwnAutonomyBonus", false)):
		var own_s_map: Dictionary = sim["own_seats"]
		for raw_pdef in engine._balance.get("autonomyPanels", []):
			var pdef: Dictionary = raw_pdef
			var my_sc: int = int(own_s_map.get(String(pdef.get("id", "")), 0))
			if my_sc > 0:
				virtual_vp += float(my_sc) * _sim_eval_effect_readonly(engine, sim, pas, pdef.get("residentBonus", {}), "", rem_nights, pace_ctx)

	if eff.has("freeRelationCategory"):
		var best_pan: String = _sim_pick_best_seat_panel(engine, sim, pas, String(eff["freeRelationCategory"]), rem_nights, pace_ctx, true)
		if not best_pan.is_empty() and engine._panels_by_id.has(best_pan):
			virtual_vp += _sim_eval_seat_gain_vp(engine, sim, pas, engine._panels_by_id[best_pan], rem_nights, pace_ctx)

	if eff.has("chooseOne") and typeof(eff["chooseOne"]) == TYPE_ARRAY:
		var best_opt_sc: float = -1e9
		var found_opt: bool = false
		var has_chg_ro: bool = _sim_has_chargeable_item_in_play(engine, sim)
		for raw_opt in eff["chooseOne"]:
			if typeof(raw_opt) != TYPE_DICTIONARY:
				continue
			var opt: Dictionary = raw_opt
			if opt.has("minBond") and float(sim["bond"]) < float(opt["minBond"]):
				continue
			if opt.has("minSanity") and float(sim["sanity"]) < float(opt["minSanity"]):
				continue
			var o_eff: Dictionary = opt.get("effect", {})
			if o_eff.has("sanitySpend") and float(sim["sanity"]) < float(o_eff["sanitySpend"]):
				continue
			if o_eff.has("spendSelfTokens") and (self_cid.is_empty() or int((sim["card_tokens"] as Dictionary).get(self_cid, 0)) < int(o_eff["spendSelfTokens"])):
				continue
			if o_eff.has("addAnyItemTokens") and not has_chg_ro:
				continue
			if o_eff.has("resourcesSpend") and typeof(o_eff["resourcesSpend"]) == TYPE_DICTIONARY:
				var ok_rs_ro: bool = true
				var rsp_ro: Dictionary = o_eff["resourcesSpend"]
				for rk_ro in rsp_ro.keys():
					if float(t_res.get(String(rk_ro), 0.0)) < float(rsp_ro[rk_ro]):
						ok_rs_ro = false
						break
				if not ok_rs_ro:
					continue
			var sc_o: float = _sim_eval_effect_readonly(engine, sim, pas, o_eff, self_cid, rem_nights, pace_ctx)
			if sc_o > best_opt_sc:
				best_opt_sc = sc_o
				found_opt = true
		if found_opt:
			virtual_vp += best_opt_sc

	if eff.has("burstResource") and typeof(eff["burstResource"]) == TYPE_DICTIONARY:
		var bs: Dictionary = eff["burstResource"]
		var b_rk: String = String(bs.get("resource", "hazard"))
		var b_min: int = int(bs.get("min", 1))
		var b_max: int = int(bs.get("max", 7))
		var sta_per: float = float(bs.get("staminaPerUnit", 3))
		var avail_b: int = int(floor(float(t_res.get(b_rk, 0.0))))
		if b_rk == "clue" and int(sim["route_track"]) < engine.get_route_max():
			avail_b -= int(engine._balance.get("advanceRouteClueCost", 4))
		if avail_b >= b_min:
			var chosen_amt: int = mini(b_max, avail_b)
			virtual_vp += float(chosen_amt) * (sta_per * sta_u - _marginal_resource_vp(engine, sim, pas, b_rk, rem_nights, pace_ctx) * 0.72)

	return virtual_vp


func _sim_apply_or_eval_effect(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	eff: Dictionary,
	self_cid: String,
	rem_nights: int,
	pace_ctx: Dictionary,
	apply_mut: bool
) -> float:
	if eff.is_empty():
		return 0.0
	if not apply_mut:
		return _sim_eval_effect_readonly(engine, sim, pas, eff, self_cid, rem_nights, pace_ctx)

	var target: Dictionary = sim
	var t_res: Dictionary = target["res"]
	var t_attrs: Dictionary = target["attrs"]
	var virtual_vp: float = 0.0
	var max_san: float = float(engine._balance.get("maxSanity", 100))
	var max_bond: float = float(engine._balance.get("maxBond", 100))
	var min_phy: float = float(engine._balance.get("minPhysique", -5))
	var pace_step_vp: float = float(pace_ctx.get("track_step_pace_vp", 0.0))

	if eff.has("sanitySpend"):
		var sp_s: float = float(eff["sanitySpend"])
		if not apply_mut:
			virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, self_cid, -sp_s, 0.0, 0.0, rem_nights)
		var before_s: float = float(target["sanity"])
		target["sanity"] = clampf(before_s - sp_s, 0.0, max_san)
		if target["sanity"] < before_s and int(pas["sanity_lost_sta"]) > 0:
			t_res["stamina"] = float(t_res.get("stamina", 0.0)) + float(pas["sanity_lost_sta"])
			if not apply_mut:
				virtual_vp += float(pas["sanity_lost_sta"]) * _estimate_unit_sta_vp(rem_nights)

	if eff.has("resourcesSpend") and typeof(eff["resourcesSpend"]) == TYPE_DICTIONARY:
		var r_sp: Dictionary = eff["resourcesSpend"]
		for rk in r_sp.keys():
			var rks: String = String(rk)
			var amt_sp: float = float(r_sp[rk])
			if not apply_mut:
				virtual_vp -= amt_sp * _marginal_resource_vp(engine, target, pas, rks, rem_nights, pace_ctx)
			t_res[rks] = maxf(0.0, float(t_res.get(rks, 0.0)) - amt_sp)

	if eff.has("spendSelfTokens") and not self_cid.is_empty():
		var sp_t: int = int(eff["spendSelfTokens"])
		if not apply_mut:
			virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, self_cid, 0.0, 0.0, -float(sp_t), rem_nights)
		var c_toks: Dictionary = target["card_tokens"]
		c_toks[self_cid] = maxi(0, int(c_toks.get(self_cid, 0)) - sp_t)

	var b_lose: float = float(eff.get("bondLose", 0))
	if b_lose > 0.0:
		if not apply_mut:
			virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, self_cid, 0.0, -b_lose, 0.0, rem_nights)
		target["bond"] = clampf(float(target["bond"]) - b_lose, 0.0, max_bond)

	if eff.has("bondGain"):
		var bg: float = float(eff["bondGain"])
		if not apply_mut:
			virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, self_cid, 0.0, bg, 0.0, rem_nights)
		target["bond"] = clampf(float(target["bond"]) + bg, 0.0, max_bond)

	if eff.has("sanityGain"):
		var sg_v: float = float(eff["sanityGain"])
		if not apply_mut:
			virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, self_cid, sg_v, 0.0, 0.0, rem_nights)
		target["sanity"] = clampf(float(target["sanity"]) + sg_v, 0.0, max_san)

	if eff.has("expValue"):
		var ev_d: float = float(eff["expValue"])
		target["exp_val"] = float(target["exp_val"]) + ev_d
		if not apply_mut:
			virtual_vp += ev_d * (1.0 + float(rem_nights) * _estimate_unit_sta_vp(maxi(0, rem_nights - 1)))

	if eff.has("attributes") and typeof(eff["attributes"]) == TYPE_DICTIONARY:
		var at_d: Dictionary = eff["attributes"]
		for ak in at_d.keys():
			var aks: String = String(ak)
			var da: float = float(at_d[ak])
			var fl: float = min_phy if aks == "physique" else 0.0
			var old_a: float = float(t_attrs.get(aks, 0.0))
			var new_a: float = maxf(fl, old_a + da)
			t_attrs[aks] = new_a
			if not apply_mut:
				var prod_rk: String = "stamina"
				match aks:
					"physique": prod_rk = "stamina"
					"compute": prod_rk = "psy"
					"charm": prod_rk = "trust"
					"freedom": prod_rk = "opp"
					"perception": prod_rk = "clue"
					"scheme": prod_rk = "hazard"
				virtual_vp += (new_a - old_a) * float(rem_nights) * _marginal_resource_vp(engine, target, pas, prod_rk, maxi(0, rem_nights - 1), pace_ctx)

	if eff.has("resourcesGain") and typeof(eff["resourcesGain"]) == TYPE_DICTIONARY:
		var rg_d: Dictionary = eff["resourcesGain"]
		for rk2 in rg_d.keys():
			var rks2: String = String(rk2)
			var gv: float = float(rg_d[rk2])
			if not apply_mut:
				virtual_vp += gv * _marginal_resource_vp(engine, target, pas, rks2, rem_nights, pace_ctx)
			t_res[rks2] = float(t_res.get(rks2, 0.0)) + gv

	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		var sgd: Dictionary = eff["scaledGain"]
		var factor: float = 0.0
		if sgd.has("perTag"):
			factor = float((target["tags"] as Dictionary).get(String(sgd["perTag"]), 0))
		elif bool(sgd.get("perOwnLitNodes", false)):
			factor = float(int(target["lit_nodes"]) + int(target.get("outside_lit_cnt", 0)) + int(eff.get("lightMapNodes", 0)) + int(eff.get("lightOuterMapNodes", 0)))
		elif bool(sgd.get("perAllAutonomySeats", false)):
			factor = float(target["total_all_seats"])
		elif bool(sgd.get("perOwnAutonomySeats", false)):
			factor = float(target["total_own_seats"])
		elif bool(sgd.get("perSettledEvent", false)):
			factor = float(target["settled_events_cnt"])
		if sgd.has("maxFactor"):
			factor = minf(factor, float(sgd["maxFactor"]))
		var tot_g: float = maxf(0.0, factor) * float(sgd.get("amount", 0))
		if tot_g > 0.0:
			var attr_t2: String = String(sgd.get("attribute", ""))
			var tr_res: String = attr_t2 if not attr_t2.is_empty() else String(sgd.get("resource", "stamina"))
			if tr_res == "sanity":
				target["sanity"] = clampf(float(target["sanity"]) + tot_g, 0.0, max_san)
			elif tr_res == "bond":
				target["bond"] = clampf(float(target["bond"]) + tot_g, 0.0, max_bond)
			elif tr_res == "expValue":
				target["exp_val"] = float(target["exp_val"]) + tot_g
			elif WhiteRoomEngine.ALL_ATTR_KEYS.has(tr_res):
				var fl2: float = min_phy if tr_res == "physique" else 0.0
				t_attrs[tr_res] = maxf(fl2, float(t_attrs.get(tr_res, 0.0)) + tot_g)
			else:
				t_res[tr_res] = float(t_res.get(tr_res, 0.0)) + tot_g

	if eff.has("addSelfTokens") and not self_cid.is_empty():
		var add_st: int = int(eff["addSelfTokens"])
		var ad_vp: float = _sim_add_tokens_with_autodraw(engine, target, pas, self_cid, add_st, rem_nights)
		virtual_vp += ad_vp
		if not apply_mut and engine._get_card_auto_draw_per_tokens(self_cid) <= 0:
			virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, self_cid, 0.0, 0.0, float(add_st), rem_nights)

	if eff.has("addAnyItemTokens"):
		var add_any: int = int(eff["addAnyItemTokens"])
		var best_it: String = _sim_pick_best_item_token_target(engine, target, pas, add_any, rem_nights)
		if not best_it.is_empty():
			var ad_any_vp: float = _sim_add_tokens_with_autodraw(engine, target, pas, best_it, add_any, rem_nights)
			virtual_vp += ad_any_vp
			if not apply_mut and engine._get_card_auto_draw_per_tokens(best_it) <= 0:
				virtual_vp += _marginal_vital_or_token_vp(engine, target, pas, best_it, 0.0, 0.0, float(add_any), rem_nights)

	if eff.has("extraAutonomyLimit"):
		var ex_lim: int = int(eff["extraAutonomyLimit"])
		target["extra_auto_lim"] = int(target["extra_auto_lim"]) + ex_lim
		if not apply_mut:
			virtual_vp += float(ex_lim) * float(rem_nights + 1) * 0.65

	if eff.has("advanceAuthority"):
		var auth_max: int = int(engine._balance.get("authorityMax", 8))
		var steps_a: int = int(eff["advanceAuthority"])
		for _i in range(steps_a):
			if int(target["auth_track"]) < auth_max:
				target["auth_track"] = int(target["auth_track"]) + 1
				target["exp_val"] = float(target["exp_val"]) + 1.0
				virtual_vp += pace_step_vp
				if not apply_mut:
					virtual_vp += 1.0 + float(rem_nights) * _estimate_unit_sta_vp(maxi(0, rem_nights - 1))

	if eff.has("advanceChaos"):
		var chaos_max: int = int(engine._balance.get("chaosMax", 14))
		var auth_max2: int = int(engine._balance.get("authorityMax", 8))
		var steps_c: int = int(eff["advanceChaos"])
		var adv_any_c: bool = false
		var cl_steps: Array = target["claimed_chaos_steps"]
		for _j in range(steps_c):
			if int(target["chaos_track"]) < chaos_max:
				var nv: int = int(target["chaos_track"]) + 1
				target["chaos_track"] = nv
				adv_any_c = true
				target["exp_val"] = float(target["exp_val"]) + 1.0
				virtual_vp += pace_step_vp
				if not apply_mut:
					virtual_vp += 1.0 + float(rem_nights) * _estimate_unit_sta_vp(maxi(0, rem_nights - 1))
				for raw_cb in engine._balance.get("chaosTrackBonuses", []):
					var cb: Dictionary = raw_cb
					var b_step: int = int(cb.get("step", -1))
					if b_step == nv and not cl_steps.has(b_step):
						cl_steps.append(b_step)
						var rew_c: Dictionary = cb.get("reward", {})
						var use_fb: bool = int(rew_c.get("advanceAuthority", 0)) > 0 and int(target["auth_track"]) >= auth_max2 and cb.has("fallbackReward")
						var chosen_cb: Dictionary = cb["fallbackReward"] if use_fb else rew_c
						virtual_vp += _sim_apply_or_eval_effect(engine, target, pas, chosen_cb, "", rem_nights, pace_ctx, true)
						if not apply_mut:
							virtual_vp += _sim_apply_or_eval_effect(engine, target, pas, chosen_cb, "", rem_nights, pace_ctx, false)
		if adv_any_c and int(pas["scheme_chaos_haz"]) > 0:
			var hg: float = float(pas["scheme_chaos_haz"])
			t_res["hazard"] = float(t_res.get("hazard", 0.0)) + hg
			if not apply_mut:
				virtual_vp += hg * _marginal_resource_vp(engine, target, pas, "hazard", rem_nights, pace_ctx)

	var map_lights: int = int(eff.get("lightOuterMapNodes", 0)) + int(eff.get("lightMapNodes", 0))
	if map_lights > 0:
		var outer_only: bool = int(eff.get("lightOuterMapNodes", 0)) > 0 and int(eff.get("lightMapNodes", 0)) <= 0
		var route_max2: int = int(engine._balance.get("routeMax", 12))
		for _m in range(map_lights):
			target["lit_nodes"] = int(target["lit_nodes"]) + 1
			if not outer_only and int(target["auth_track"]) >= int(engine._balance.get("midRingAuthorityReq", 3)):
				target["inner_lit_nodes"] = int(target["inner_lit_nodes"]) + 1
				target["map_vp"] = float(target["map_vp"]) + 1.25
				if not apply_mut:
					virtual_vp += 1.25
			if int(pas["light_node_sta"]) > 0:
				t_res["stamina"] = float(t_res.get("stamina", 0.0)) + float(pas["light_node_sta"])
			for raw_lmt2 in pas.get("light_node_toks", []):
				var lmt2: Dictionary = raw_lmt2
				var add_lt2: int = int((lmt2["spec"] as Dictionary).get("addSelfTokens", 0))
				if add_lt2 > 0 and not String(lmt2["src_cid"]).is_empty():
					virtual_vp += _sim_add_tokens_with_autodraw(engine, target, pas, String(lmt2["src_cid"]), add_lt2, rem_nights, pace_ctx)
			t_res["stamina"] = float(t_res.get("stamina", 0.0)) + 2.5
			if not apply_mut:
				virtual_vp += 0.55
			if int(target["route_track"]) < route_max2:
				target["route_track"] = int(target["route_track"]) + 1
				target["exp_val"] = float(target["exp_val"]) + 1.0
				virtual_vp += pace_step_vp
				if not apply_mut:
					virtual_vp += 1.0 + float(rem_nights) * _estimate_unit_sta_vp(maxi(0, rem_nights - 1))

	if int(eff.get("drawCards", 0)) > 0:
		virtual_vp += float(eff["drawCards"]) * _expected_free_draw_vp(engine, target, pas, rem_nights)

	if int(eff.get("lookTopPickOne", 0)) > 0:
		var look_k: int = maxi(1, int(eff["lookTopPickOne"]))
		var mult_k: float = 1.0 + 0.24 * log(float(look_k))
		virtual_vp += _expected_free_draw_vp(engine, target, pas, rem_nights) * mult_k

	if int(eff.get("salvageFromDiscard", 0)) > 0:
		virtual_vp += _expected_salvage_vp(engine, target, pas, rem_nights, int(eff["salvageFromDiscard"]))

	if int(eff.get("drawThenDiscard", 0)) > 0:
		var loot_n: int = int(eff["drawThenDiscard"])
		virtual_vp += float(loot_n) * maxf(0.22, _expected_free_draw_vp(engine, target, pas, rem_nights) * 0.42)

	if bool(eff.get("peekTopBuyOrDiscard", false)):
		var buy_c: float = float(engine._balance.get("cardBuyCost", 3))
		if float(t_res.get("stamina", 0.0)) >= buy_c:
			virtual_vp += maxf(0.08, _expected_free_draw_vp(engine, target, pas, rem_nights) - buy_c * _estimate_unit_sta_vp(rem_nights))

	if bool(eff.get("settleOwnAutonomyBonus", false)):
		var own_s_map: Dictionary = target["own_seats"]
		for raw_pdef in engine._balance.get("autonomyPanels", []):
			var pdef: Dictionary = raw_pdef
			var pan_id: String = String(pdef.get("id", ""))
			var my_sc: int = int(own_s_map.get(pan_id, 0))
			if my_sc > 0:
				var r_bon: Dictionary = pdef.get("residentBonus", {})
				for _s_i in range(my_sc):
					virtual_vp += _sim_apply_or_eval_effect(engine, target, pas, r_bon, "", rem_nights, pace_ctx, apply_mut)

	if eff.has("freeRelationCategory"):
		var cat_req: String = String(eff["freeRelationCategory"])
		var best_pan: String = _sim_pick_best_seat_panel(engine, target, pas, cat_req, rem_nights, pace_ctx, true)
		if not best_pan.is_empty():
			virtual_vp += _sim_place_seat(engine, target, pas, best_pan, rem_nights, pace_ctx, apply_mut)

	if eff.has("chooseOne") and typeof(eff["chooseOne"]) == TYPE_ARRAY:
		var best_opt_eff: Dictionary = {}
		var best_opt_sc: float = -1e9
		var has_chg_m: bool = _sim_has_chargeable_item_in_play(engine, target)
		for raw_opt in eff["chooseOne"]:
			if typeof(raw_opt) != TYPE_DICTIONARY:
				continue
			var opt: Dictionary = raw_opt
			if opt.has("minBond") and float(target["bond"]) < float(opt["minBond"]):
				continue
			if opt.has("minSanity") and float(target["sanity"]) < float(opt["minSanity"]):
				continue
			var o_eff: Dictionary = opt.get("effect", {})
			if o_eff.has("sanitySpend") and float(target["sanity"]) < float(o_eff["sanitySpend"]):
				continue
			if o_eff.has("spendSelfTokens") and (self_cid.is_empty() or int((target["card_tokens"] as Dictionary).get(self_cid, 0)) < int(o_eff["spendSelfTokens"])):
				continue
			if o_eff.has("addAnyItemTokens") and not has_chg_m:
				continue
			if o_eff.has("resourcesSpend") and typeof(o_eff["resourcesSpend"]) == TYPE_DICTIONARY:
				var ok_rs_m: bool = true
				var rsp_m: Dictionary = o_eff["resourcesSpend"]
				for rk_m in rsp_m.keys():
					if float(t_res.get(String(rk_m), 0.0)) < float(rsp_m[rk_m]):
						ok_rs_m = false
						break
				if not ok_rs_m:
					continue
			var sc_o: float = _sim_eval_effect_readonly(engine, target, pas, o_eff, self_cid, rem_nights, pace_ctx)
			if sc_o > best_opt_sc:
				best_opt_sc = sc_o
				best_opt_eff = o_eff
		if not best_opt_eff.is_empty():
			virtual_vp += _sim_apply_or_eval_effect(engine, target, pas, best_opt_eff, self_cid, rem_nights, pace_ctx, true)

	if eff.has("burstResource") and typeof(eff["burstResource"]) == TYPE_DICTIONARY:
		var bs: Dictionary = eff["burstResource"]
		var b_rk: String = String(bs.get("resource", "hazard"))
		var b_min: int = int(bs.get("min", 1))
		var b_max: int = int(bs.get("max", 7))
		var sta_per: float = float(bs.get("staminaPerUnit", 3))
		var avail_b: int = int(floor(float(t_res.get(b_rk, 0.0))))
		if b_rk == "clue" and int(target["route_track"]) < engine.get_route_max():
			avail_b -= int(engine._balance.get("advanceRouteClueCost", 4))
		if avail_b >= b_min:
			var chosen_amt: int = mini(b_max, avail_b)
			if not apply_mut:
				virtual_vp += float(chosen_amt) * (sta_per * _estimate_unit_sta_vp(rem_nights) - _marginal_resource_vp(engine, target, pas, b_rk, rem_nights, pace_ctx) * 0.72)
			else:
				t_res[b_rk] = maxf(0.0, float(t_res.get(b_rk, 0.0)) - float(chosen_amt))
				t_res["stamina"] = float(t_res.get("stamina", 0.0)) + float(chosen_amt) * sta_per

	return virtual_vp


func _sim_pick_best_seat_panel(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	cat_filter: String,
	rem_nights: int,
	pace_ctx: Dictionary,
	is_free: bool
) -> String:
	var allow_dup: bool = (cat_filter == "any_allow_duplicate") or bool(pas["allow_dup_seat"])
	var max_own: int = 2 if allow_dup else 1
	var own_s: Dictionary = sim["own_seats"]
	var tot_s: Dictionary = sim["panel_total_seats"]
	var best_id: String = ""
	var best_sc: float = -1e9

	for raw_pdef in engine._balance.get("autonomyPanels", []):
		var pdef: Dictionary = raw_pdef
		var pan_id: String = String(pdef.get("id", ""))
		var pcat: String = String(pdef.get("category", "person"))
		var max_p_seats: int = engine._get_panel_max_seats(pdef)
		if int(own_s.get(pan_id, 0)) >= max_own or int(tot_s.get(pan_id, 0)) >= max_p_seats:
			continue
		if cat_filter == "person" and pcat != "person":
			continue
		if cat_filter == "place" and pcat != "place":
			continue
		if cat_filter == "person_except_ye" and (pcat != "person" or String(pdef.get("trackRewardType", "")) == "draw"):
			continue

		var val: float = _sim_eval_seat_gain_vp(engine, sim, pas, pdef, rem_nights, pace_ctx)
		if not is_free:
			var cost_res: String = "trust" if pcat == "person" else "clue"
			var base_c: int = int(pdef.get("relationCost", 4))
			if pcat == "person":
				base_c = maxi(0, base_c - int(pas["rel_trust_discount"]))
			val -= float(base_c) * _marginal_resource_vp(engine, sim, pas, cost_res, rem_nights, pace_ctx)
		if val > best_sc:
			best_sc = val
			best_id = pan_id
	return best_id


func _player_has_dedicated_seat_synergy(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary) -> bool:
	if bool(pas.get("allow_dup_seat", false)) or not (pas.get("on_build_seat", []) as Array).is_empty():
		return true
	for raw_vc in sim.get("vp_card_ids", []):
		var vc: String = String(raw_vc)
		if engine._cards_by_id.has(vc):
			var vpd: Dictionary = engine._cards_by_id[vc].get("vp", {})
			if int(vpd.get("perAllAutonomySeats", 0)) > 0 or int(vpd.get("perOwnAutonomySeats", 0)) > 0:
				return true
	var p_real: Dictionary = engine.get_player(String(sim.get("pid", "")))
	for raw_hc in p_real.get("hand", []):
		var hc: String = String(raw_hc)
		if engine._cards_by_id.has(hc):
			var hc_def: Dictionary = engine._cards_by_id[hc]
			if hc == "C193" or hc == "C210" or hc == "C197":
				return true
			var imm_h: Dictionary = hc_def.get("immediateEffect", {})
			if imm_h.has("scaledGain") and typeof(imm_h["scaledGain"]) == TYPE_DICTIONARY:
				var sg_h: Dictionary = imm_h["scaledGain"]
				if bool(sg_h.get("perOwnAutonomySeats", false)) or bool(sg_h.get("perAllAutonomySeats", false)):
					return true
			var vp_h: Dictionary = hc_def.get("vp", {}) if typeof(hc_def.get("vp", null)) == TYPE_DICTIONARY else {}
			if int(vp_h.get("perAllAutonomySeats", 0)) > 0 or int(vp_h.get("perOwnAutonomySeats", 0)) > 0:
				return true
	return false


func _count_sim_distinct_own_seated_panels(sim: Dictionary) -> int:
	var cnt: int = 0
	var own_s: Dictionary = sim["own_seats"]
	for pk in own_s.keys():
		if int(own_s[pk]) > 0:
			cnt += 1
	return cnt


func _sim_eval_seat_gain_vp(engine: WhiteRoomEngine, sim: Dictionary, pas: Dictionary, pdef: Dictionary, rem_nights: int, pace_ctx: Dictionary) -> float:
	var pan_id: String = String(pdef.get("id", ""))
	var val: float = 0.0
	var rel_rew: Dictionary = pdef.get("relationReward", {})
	if rel_rew.has("grantTag"):
		var gt: String = String(rel_rew["grantTag"])
		val += 0.75 + 0.12 * float(rem_nights)
		for raw_bt in pas["bonus_tag_trigs"]:
			var bt: Dictionary = raw_bt
			if String(bt.get("tag", "")) == gt:
				var rw: Dictionary = bt.get("reward", {})
				for rk in rw.keys():
					val += float(rw[rk]) * _marginal_resource_vp(engine, sim, pas, String(rk), rem_nights, pace_ctx)
	if rel_rew.has("effect") and typeof(rel_rew["effect"]) == TYPE_DICTIONARY:
		val += _sim_apply_or_eval_effect(engine, sim, pas, rel_rew["effect"], "", rem_nights, pace_ctx, false)

	# 按每日真实自主访问配额（基础 2 次 + extraAutonomyLimit）计算常驻位边际自访衰减
	var own_s_map: Dictionary = sim["own_seats"]
	var my_cur_on_pan: int = int(own_s_map.get(pan_id, 0))
	var cur_distinct_panels: int = _count_sim_distinct_own_seated_panels(sim)
	var daily_quota: int = maxi(1, int(pas["auto_limit"]))
	var is_top_draw_panel: bool = (pan_id == "teacher_ye" or pan_id == "wooden_cabin")
	var marginal_daily_self_visit: float = 0.0
	if my_cur_on_pan >= 1:
		# C193 同面板双席复利：搭便车吃已有高优面板访问，不额外占用每日访问配额
		marginal_daily_self_visit = 0.65 if is_top_draw_panel else 0.56
	elif cur_distinct_panels < daily_quota:
		marginal_daily_self_visit = (0.78 if is_top_draw_panel else 0.68) if cur_distinct_panels == 0 else (0.68 if is_top_draw_panel else 0.58)
	elif cur_distinct_panels == daily_quota:
		# 第 quota+1 席仅提供游标轮换缓冲，高优抽牌/看顶面板可替代旧席位
		marginal_daily_self_visit = 0.36 if is_top_draw_panel else 0.22
	else:
		# 第 4~7 席超出每日配额后边际自访趋近 0
		var over_k: int = cur_distinct_panels - daily_quota
		marginal_daily_self_visit = (0.08 if is_top_draw_panel else 0.04) * pow(0.32, float(over_k - 1))

	var is_solo_mode: bool = String(engine.state.get("mode", "vs_ai")) == "solo"
	var opp_passive_visits: float = 0.0 if is_solo_mode else (0.16 * float(rem_nights))

	var res_bon: Dictionary = pdef.get("residentBonus", {})
	if not res_bon.is_empty():
		var one_bon: float = _sim_apply_or_eval_effect(engine, sim, pas, res_bon, "", maxi(0, rem_nights - 1), pace_ctx, false)
		var exp_self_visits: float = minf(float(rem_nights + 1) * marginal_daily_self_visit, 3.8)
		val += one_bon * (exp_self_visits + opp_passive_visits)

	# 奖项 aw_seats（长袖善舞 / aw_social）争奖边际控制：领先对手 >=2 席稳居第一时不再叠加任何争奖溢价
	var my_total_seats: int = int(sim["total_own_seats"])
	var opp_total_seats: int = maxi(0, int(sim["total_all_seats"]) - my_total_seats)
	var seat_lead: int = my_total_seats - opp_total_seats
	for raw_aid in engine.state.get("activeAwardIds", []):
		var aid_s: String = String(raw_aid)
		if engine._awards_by_id.has(aid_s) and String(engine._awards_by_id[aid_s].get("metric", "")) == "autonomy_seats":
			var is_funded_seat_aw: bool = false
			for raw_fa in engine.state.get("fundedAwards", []):
				if typeof(raw_fa) == TYPE_DICTIONARY and String((raw_fa as Dictionary).get("awardId", "")) == aid_s:
					is_funded_seat_aw = true
					break
			if is_solo_mode:
				var solo_th_s: int = int(engine._awards_by_id[aid_s].get("soloThreshold", 5))
				if my_total_seats < solo_th_s:
					val += 0.55 if is_funded_seat_aw else 0.18
			else:
				if seat_lead < 2:
					val += 0.58 if is_funded_seat_aw else 0.18
			break

	# 外围专精构筑（C193 / C210 / C197 及外围席位计分卡）正常展开增益
	for raw_vc2 in sim.get("vp_card_ids", []):
		var vc2: String = String(raw_vc2)
		if engine._cards_by_id.has(vc2):
			var vpd2: Dictionary = engine._cards_by_id[vc2].get("vp", {})
			if int(vpd2.get("perOwnAutonomySeats", 0)) > 0:
				val += float(vpd2.get("multiplier", 1)) / float(vpd2["perOwnAutonomySeats"])
			elif int(vpd2.get("perAllAutonomySeats", 0)) > 0:
				val += float(vpd2.get("multiplier", 1)) / float(vpd2["perAllAutonomySeats"])
	var p_hand_ref: Dictionary = engine.get_player(String(sim.get("pid", "")))
	for raw_hc2 in p_hand_ref.get("hand", []):
		var hc2: String = String(raw_hc2)
		if hc2 == "C197" and my_total_seats < 6:
			val += 0.95

	var max_p_seats: int = engine._get_panel_max_seats(pdef)
	var cur_tot: int = int((sim["panel_total_seats"] as Dictionary).get(pan_id, 0))
	if cur_tot == max_p_seats - 1 and (cur_distinct_panels < daily_quota or is_top_draw_panel):
		val += 0.42
	for raw_bs in pas.get("on_build_seat", []):
		val += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_bs, rem_nights, pace_ctx, false)
	if String(pdef.get("category", "")) == "person":
		for raw_pc in pas.get("on_person_contact", []):
			val += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_pc, rem_nights, pace_ctx, false)
	return val


func _sim_place_seat(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	pan_id: String,
	rem_nights: int,
	pace_ctx: Dictionary,
	apply_mut: bool
) -> float:
	if not engine._panels_by_id.has(pan_id):
		return 0.0
	var pdef: Dictionary = engine._panels_by_id[pan_id]
	if not apply_mut:
		return _sim_eval_seat_gain_vp(engine, sim, pas, pdef, rem_nights, pace_ctx)

	var own_s: Dictionary = sim["own_seats"]
	var tot_s: Dictionary = sim["panel_total_seats"]
	var curs: Dictionary = sim["panel_cursors"]
	var prev_my: int = int(own_s.get(pan_id, 0))
	own_s[pan_id] = prev_my + 1
	tot_s[pan_id] = int(tot_s.get(pan_id, 0)) + 1
	sim["total_own_seats"] = int(sim["total_own_seats"]) + 1
	sim["total_all_seats"] = int(sim["total_all_seats"]) + 1
	if prev_my == 0 and String(pdef.get("category", "")) == "person":
		sim["person_relations"] = int(sim["person_relations"]) + 1
	if int(curs.get(pan_id, 0)) < int(tot_s[pan_id]):
		curs[pan_id] = int(tot_s[pan_id])

	var v_vp: float = 0.0
	var rel_rew: Dictionary = pdef.get("relationReward", {})
	if rel_rew.has("grantTag"):
		var gt: String = String(rel_rew["grantTag"])
		var tgs: Dictionary = sim["tags"]
		tgs[gt] = int(tgs.get(gt, 0)) + 1
		for raw_bt in pas["bonus_tag_trigs"]:
			var bt: Dictionary = raw_bt
			if String(bt.get("tag", "")) == gt:
				var rw: Dictionary = bt.get("reward", {})
				var t_res: Dictionary = sim["res"]
				for rk in rw.keys():
					var rks: String = String(rk)
					t_res[rks] = float(t_res.get(rks, 0.0)) + float(rw[rk])
	if rel_rew.has("effect") and typeof(rel_rew["effect"]) == TYPE_DICTIONARY:
		v_vp += _sim_apply_or_eval_effect(engine, sim, pas, rel_rew["effect"], "", rem_nights, pace_ctx, true)
	for raw_bs2 in pas.get("on_build_seat", []):
		v_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_bs2, rem_nights, pace_ctx, true)
	if String(pdef.get("category", "")) == "person":
		for raw_pc2 in pas.get("on_person_contact", []):
			v_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_pc2, rem_nights, pace_ctx, true)
	return v_vp


func _sim_eval_panel_visit(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	pdef: Dictionary,
	rem_nights: int,
	pace_ctx: Dictionary
) -> Dictionary:
	var pan_id: String = String(pdef.get("id", ""))
	var curs: Dictionary = sim["panel_cursors"]
	var eff_cur: int = mini(6, int(curs.get(pan_id, 1)) + int(pas["cursor_bonus"]))
	var t_vals: Array = pdef.get("trackValues", [0, 0, 0, 0, 0, 0, 0])
	var track_val: int = int(t_vals[clampi(eff_cur, 0, t_vals.size() - 1)])
	var rew_type: String = String(pdef.get("trackRewardType", "stamina"))

	if rew_type == "salvage" and _active_public_discard.is_empty() and (not engine.sim_blind_mode or engine.sim_blind_discard_avail <= 0) and rem_nights >= 5:
		return {"gain_vp": -1.0, "eff": {}}

	var visit_eff: Dictionary = {}
	if track_val > 0:
		if rew_type == "sanity":
			visit_eff = {"sanityGain": track_val}
		elif rew_type == "draw":
			visit_eff = {"drawCards": track_val}
		elif rew_type == "salvage":
			visit_eff = {"salvageFromDiscard": track_val}
		else:
			visit_eff = {"resourcesGain": {rew_type: track_val}}

	var gain_vp: float = _sim_apply_or_eval_effect(engine, sim, pas, visit_eff, "", rem_nights, pace_ctx, false)
	var my_sc: int = int((sim["own_seats"] as Dictionary).get(pan_id, 0))
	var opp_sc: int = int((sim["opp_seats"] as Dictionary).get(pan_id, 0))
	var res_bon: Dictionary = pdef.get("residentBonus", {})
	if not res_bon.is_empty():
		var one_bon: float = _sim_apply_or_eval_effect(engine, sim, pas, res_bon, "", rem_nights, pace_ctx, false)
		gain_vp += float(my_sc) * one_bon
		if String(engine.state.get("mode", "vs_ai")) != "solo":
			gain_vp -= float(opp_sc) * one_bon * 0.85

	for raw_vt in pas["visit_panel_toks"]:
		var vt_spec: Dictionary = raw_vt["spec"]
		var vt_cid: String = String(raw_vt["src_cid"])
		if (vt_spec.get("panelIds", []) as Array).has(pan_id):
			gain_vp += _marginal_vital_or_token_vp(engine, sim, pas, vt_cid, 0.0, 0.0, float(vt_spec.get("amount", 1)), rem_nights)

	if String(pdef.get("category", "")) == "person":
		for raw_ptk in pas.get("on_person_talk", []):
			gain_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_ptk, rem_nights, pace_ctx, false)
		for raw_pco in pas.get("on_person_contact", []):
			gain_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_pco, rem_nights, pace_ctx, false)

	return {"gain_vp": gain_vp, "eff": visit_eff}


func _sim_execute_panel_visit(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	pdef: Dictionary,
	visit_eff: Dictionary,
	pay_mode: String,
	rem_nights: int,
	pace_ctx: Dictionary
) -> float:
	var pan_id: String = String(pdef.get("id", ""))
	var t_res: Dictionary = sim["res"]
	if pay_mode == "opp":
		var opp_c: float = float(engine._balance.get("talkOpportunityCost", 1)) if String(pdef.get("category", "")) == "person" else float(engine._balance.get("placeVisitOpportunityCost", 1))
		t_res["opp"] = maxf(0.0, float(t_res.get("opp", 0.0)) - opp_c)
	elif pay_mode == "trust":
		var tr_c: float = float(engine._balance.get("talkTrustCost", 3))
		t_res["trust"] = maxf(0.0, float(t_res.get("trust", 0.0)) - tr_c)
		var ott: Dictionary = pas["on_trust_talk"]
		for rk in ott.keys():
			var rks: String = String(rk)
			t_res[rks] = float(t_res.get(rks, 0.0)) + float(ott[rk])

	sim["auto_used"] = int(sim["auto_used"]) + 1
	(sim["panel_visited"] as Dictionary)[pan_id] = true

	var v_vp: float = _sim_apply_or_eval_effect(engine, sim, pas, visit_eff, "", rem_nights, pace_ctx, true)
	var my_sc: int = int((sim["own_seats"] as Dictionary).get(pan_id, 0))
	var opp_sc: int = int((sim["opp_seats"] as Dictionary).get(pan_id, 0))
	var res_bon: Dictionary = pdef.get("residentBonus", {})
	if not res_bon.is_empty():
		for _i in range(my_sc):
			v_vp += _sim_apply_or_eval_effect(engine, sim, pas, res_bon, "", rem_nights, pace_ctx, true)
		if opp_sc > 0 and String(engine.state.get("mode", "vs_ai")) != "solo":
			var opp_bon: float = _sim_apply_or_eval_effect(engine, sim, pas, res_bon, "", rem_nights, pace_ctx, false)
			v_vp -= float(opp_sc) * opp_bon * 0.85

	for raw_vt in pas["visit_panel_toks"]:
		var vt_spec: Dictionary = raw_vt["spec"]
		var vt_cid: String = String(raw_vt["src_cid"])
		if (vt_spec.get("panelIds", []) as Array).has(pan_id):
			v_vp += _sim_add_tokens_with_autodraw(engine, sim, pas, vt_cid, int(vt_spec.get("amount", 1)), rem_nights, pace_ctx)

	if String(pdef.get("category", "")) == "person":
		for raw_ptk2 in pas.get("on_person_talk", []):
			v_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_ptk2, rem_nights, pace_ctx, true)
		for raw_pco2 in pas.get("on_person_contact", []):
			v_vp += _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, raw_pco2, rem_nights, pace_ctx, true)

	var tot_seats: int = int((sim["panel_total_seats"] as Dictionary).get(pan_id, 0))
	(sim["panel_cursors"] as Dictionary)[pan_id] = mini(6, tot_seats)
	return v_vp


func _sim_can_use_blue_action(engine: WhiteRoomEngine, sim: Dictionary, cid: String, rem_nights: int) -> bool:
	if float(sim["sanity"]) <= 0.0 or (sim["used_blues"] as Dictionary).has(cid):
		return false
	if not engine._cards_by_id.has(cid):
		return false
	var cdef: Dictionary = engine._cards_by_id[cid]
	if typeof(cdef.get("blueAction", null)) != TYPE_DICTIONARY:
		return false
	var ba: Dictionary = cdef["blueAction"]
	if ba.is_empty():
		return false
	var san_sp: float = float(ba.get("sanitySpend", 0))
	var min_safe_san: float = 1.0 if rem_nights <= 0 else 8.0
	if san_sp > 0.0 and (float(sim["sanity"]) - san_sp) < min_safe_san:
		return false
	if ba.has("spendSelfTokens"):
		if int((sim["card_tokens"] as Dictionary).get(cid, 0)) < int(ba["spendSelfTokens"]):
			return false
	if ba.has("resourcesSpend") and typeof(ba["resourcesSpend"]) == TYPE_DICTIONARY:
		var rsp: Dictionary = ba["resourcesSpend"]
		var t_res: Dictionary = sim["res"]
		for rk in rsp.keys():
			if float(t_res.get(String(rk), 0.0)) < float(rsp[rk]):
				return false
	if ba.has("burstResource") and typeof(ba["burstResource"]) == TYPE_DICTIONARY:
		var bs: Dictionary = ba["burstResource"]
		var brk: String = String(bs.get("resource", "hazard"))
		var cur_b: float = float((sim["res"] as Dictionary).get(brk, 0.0))
		var b_min: int = int(bs.get("min", 1))
		if cur_b < float(b_min):
			return false
	if ba.has("addAnyItemTokens") and not _sim_has_chargeable_item_in_play(engine, sim):
		return false
	if ba.has("chooseOne") and typeof(ba["chooseOne"]) == TYPE_ARRAY:
		var ok_opt: bool = false
		var has_chg_ba: bool = _sim_has_chargeable_item_in_play(engine, sim)
		var t_res_ba: Dictionary = sim["res"]
		for raw_o in ba["chooseOne"]:
			if typeof(raw_o) != TYPE_DICTIONARY:
				continue
			var od: Dictionary = raw_o
			if od.has("minBond") and float(sim["bond"]) < float(od["minBond"]):
				continue
			if od.has("minSanity") and float(sim["sanity"]) < float(od["minSanity"]):
				continue
			var oe: Dictionary = od.get("effect", {})
			if oe.has("sanitySpend") and float(sim["sanity"]) - float(oe["sanitySpend"]) < min_safe_san:
				continue
			if oe.has("spendSelfTokens") and int((sim["card_tokens"] as Dictionary).get(cid, 0)) < int(oe["spendSelfTokens"]):
				continue
			if oe.has("addAnyItemTokens") and not has_chg_ba:
				continue
			if oe.has("resourcesSpend") and typeof(oe["resourcesSpend"]) == TYPE_DICTIONARY:
				var ok_rs_ba: bool = true
				var rsp_ba: Dictionary = oe["resourcesSpend"]
				for rk_ba in rsp_ba.keys():
					if float(t_res_ba.get(String(rk_ba), 0.0)) < float(rsp_ba[rk_ba]):
						ok_rs_ba = false
						break
				if not ok_rs_ba:
					continue
			ok_opt = true
			break
		if not ok_opt:
			return false
	return true


func _sim_run_daily_converters(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	rem_nights: int,
	pace_ctx: Dictionary,
	allow_panel_visits: bool
) -> float:
	if float(sim["sanity"]) <= 0.0:
		return 0.0
	var virtual_vp: float = 0.0
	var t_res: Dictionary = sim["res"]

	# 1. 角色主动技能
	for rid in sim["role_ids"]:
		var rs: String = String(rid)
		if (sim["used_roles"] as Dictionary).has(rs) or not engine._roles_by_id.has(rs):
			continue
		var rdef: Dictionary = engine._roles_by_id[rs]
		var ract: Dictionary = rdef.get("activeAction", rdef.get("roleAction", {})) if typeof(rdef.get("activeAction", rdef.get("roleAction", null))) == TYPE_DICTIONARY else {}
		if ract.is_empty():
			continue
		var can_r: bool = true
		if ract.has("sanitySpend") and float(sim["sanity"]) - float(ract["sanitySpend"]) < 6.0:
			can_r = false
		if can_r and ract.has("resourcesSpend") and typeof(ract["resourcesSpend"]) == TYPE_DICTIONARY:
			var rrsp: Dictionary = ract["resourcesSpend"]
			for rk in rrsp.keys():
				if float(t_res.get(String(rk), 0.0)) < float(rrsp[rk]):
					can_r = false
					break
		if can_r:
			var net_r: float = _sim_apply_or_eval_effect(engine, sim, pas, ract, "", rem_nights, pace_ctx, false)
			if net_r > 0.02:
				(sim["used_roles"] as Dictionary)[rs] = true
				virtual_vp += _sim_apply_or_eval_effect(engine, sim, pas, ract, "", rem_nights, pace_ctx, true)

	# 2. 不消耗机会的在场蓝卡主动技能（直接遍历预筛非机会技能列表，跳过无主动技能的常驻蓝牌）
	for raw_bc in pas.get("non_opp_action_blues", []):
		var bc: String = String(raw_bc)
		if not _sim_can_use_blue_action(engine, sim, bc, rem_nights):
			continue
		var ba: Dictionary = engine._cards_by_id[bc]["blueAction"]
		var net_ba: float = _sim_eval_effect_readonly(engine, sim, pas, ba, bc, rem_nights, pace_ctx)
		if net_ba > 0.02:
			(sim["used_blues"] as Dictionary)[bc] = true
			virtual_vp += _sim_apply_or_eval_effect(engine, sim, pas, ba, bc, rem_nights, pace_ctx, true)

	# 3. 耦合机会分配器：将当日可用 opp 按边际产出分配给最优花机会蓝卡与外围面板访问
	var opp_guard: int = 0
	var opp_blues_list: Array = pas.get("opp_action_blues", [])
	while float(t_res.get("opp", 0.0)) >= 1.0 and opp_guard < 12:
		opp_guard += 1
		var best_kind: String = ""
		var best_id: String = ""
		var best_gain: float = 0.08
		var best_visit_eff: Dictionary = {}

		for raw_bc2 in opp_blues_list:
			var bc2: String = String(raw_bc2)
			if not _sim_can_use_blue_action(engine, sim, bc2, rem_nights):
				continue
			var sch_b2: Dictionary = _analyze_card_schema(engine, bc2)
			var opp_need: int = int(sch_b2.get("ba_opp_need", 1))
			if opp_need <= 0 or float(t_res.get("opp", 0.0)) < float(opp_need):
				continue
			var ba_no_opp2: Dictionary = sch_b2["ba_no_opp"]
			var gross_b: float = _sim_eval_effect_readonly(engine, sim, pas, ba_no_opp2, bc2, rem_nights, pace_ctx)
			var per_opp_b: float = gross_b / float(opp_need)
			if per_opp_b > best_gain:
				best_gain = per_opp_b
				best_kind = "blue"
				best_id = bc2

		if allow_panel_visits and int(sim["auto_used"]) < int(pas["auto_limit"]):
			var visited_map: Dictionary = sim["panel_visited"]
			for raw_pdef in engine._balance.get("autonomyPanels", []):
				var pdef: Dictionary = raw_pdef
				var pan_id: String = String(pdef.get("id", ""))
				if bool(visited_map.get(pan_id, false)):
					continue
				var v_info: Dictionary = _sim_eval_panel_visit(engine, sim, pas, pdef, rem_nights, pace_ctx)
				var v_gain: float = float(v_info["gain_vp"])
				if v_gain > best_gain:
					best_gain = v_gain
					best_kind = "panel"
					best_id = pan_id
					best_visit_eff = v_info["eff"]

		if best_kind == "blue":
			(sim["used_blues"] as Dictionary)[best_id] = true
			var ba_exec: Dictionary = engine._cards_by_id[best_id]["blueAction"]
			virtual_vp += _sim_apply_or_eval_effect(engine, sim, pas, ba_exec, best_id, rem_nights, pace_ctx, true)
		elif best_kind == "panel":
			var pdef_exec: Dictionary = engine._panels_by_id[best_id]
			virtual_vp += _sim_execute_panel_visit(engine, sim, pas, pdef_exec, best_visit_eff, "opp", rem_nights, pace_ctx)
		else:
			break

	# 4. 若机会耗尽仍有自主访问额度，检查已建交话事人是否值得花 3 信任访问
	if allow_panel_visits and int(sim["auto_used"]) < int(pas["auto_limit"]):
		var tr_cost: float = float(engine._balance.get("talkTrustCost", 3))
		while int(sim["auto_used"]) < int(pas["auto_limit"]) and float(t_res.get("trust", 0.0)) >= tr_cost:
			var best_pan_t: String = ""
			var best_eff_t: Dictionary = {}
			var tr_opp_cost: float = tr_cost * _marginal_resource_vp(engine, sim, pas, "trust", rem_nights, pace_ctx)
			var ott_bonus: float = 0.0
			var ott_d: Dictionary = pas["on_trust_talk"]
			for rk_t in ott_d.keys():
				ott_bonus += float(ott_d[rk_t]) * _marginal_resource_vp(engine, sim, pas, String(rk_t), rem_nights, pace_ctx)
			var best_net_t: float = 0.08
			var visited_map2: Dictionary = sim["panel_visited"]
			var own_s2: Dictionary = sim["own_seats"]
			for raw_pdef2 in engine._balance.get("autonomyPanels", []):
				var pdef2: Dictionary = raw_pdef2
				var pan_id2: String = String(pdef2.get("id", ""))
				if String(pdef2.get("category", "")) != "person" or int(own_s2.get(pan_id2, 0)) <= 0 or bool(visited_map2.get(pan_id2, false)):
					continue
				var v_info2: Dictionary = _sim_eval_panel_visit(engine, sim, pas, pdef2, rem_nights, pace_ctx)
				var net_t: float = float(v_info2["gain_vp"]) + ott_bonus - tr_opp_cost
				if net_t > best_net_t:
					best_net_t = net_t
					best_pan_t = pan_id2
					best_eff_t = v_info2["eff"]
			if best_pan_t.is_empty():
				break
			virtual_vp += _sim_execute_panel_visit(engine, sim, pas, engine._panels_by_id[best_pan_t], best_eff_t, "trust", rem_nights, pace_ctx)

	return virtual_vp


# ==================== 第二层：跨天多周期手牌排程求解器 ====================

func _sim_check_card_requirements(engine: WhiteRoomEngine, sim: Dictionary, cdef: Dictionary, day_idx: int, horizon_H: int) -> bool:
	var req: Dictionary = cdef.get("requirements", {}) if typeof(cdef.get("requirements", null)) == TYPE_DICTIONARY else {}
	var tags: Dictionary = sim["tags"]
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}

	if not req.is_empty():
		var pool_req: Dictionary = _get_pool_model(engine) if day_idx > 0 else {}
		var perm_probs_req: Dictionary = pool_req.get("perm_tag_prob", {}) if day_idx > 0 else {}
		var fut_perm_plays: float = float(day_idx) * 1.95 if day_idx > 0 else 0.0

		if req.has("minTruth"):
			var cur_tr_cnt: int = int(tags.get("truth", 0))
			if day_idx > 0:
				var p_tr: float = float(perm_probs_req.get("truth", 0.19))
				var bp_tr: float = (1.65 * p_tr) / (1.0 + 0.65 * p_tr)
				cur_tr_cnt += int(floor(fut_perm_plays * bp_tr + 0.35 * float(mini(day_idx, 2))))
			if cur_tr_cnt < int(req["minTruth"]):
				return false
		if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
			var mt: Dictionary = req["minTag"]
			var req_tk: String = String(mt.get("tag", ""))
			var cur_mt_cnt: int = int(tags.get(req_tk, 0))
			if day_idx > 0:
				var p_mt: float = float(perm_probs_req.get(req_tk, 0.15))
				var bp_mt: float = (1.65 * p_mt) / (1.0 + 0.65 * p_mt)
				cur_mt_cnt += int(floor(fut_perm_plays * bp_mt + 0.35 * float(mini(day_idx, 2))))
			if cur_mt_cnt < int(mt.get("count", 0)):
				return false
		if req.has("minSanity"):
			var eff_san_chk: float = float(sim["sanity"])
			if day_idx > 0:
				var free_attr: float = maxf(1.0, float((sim["attrs"] as Dictionary).get("freedom", 1.0)))
				eff_san_chk = minf(100.0, eff_san_chk + float(day_idx) * (free_attr * 1.8 + 1.5))
			if eff_san_chk < float(req["minSanity"]):
				return false
		if req.has("maxSanity") and float(sim["sanity"]) > float(req["maxSanity"]):
			return false

		var est_chaos: int = int(sim["chaos_track"]) + day_idx * 2
		var est_auth: int = int(sim["auth_track"]) + int(floor(float(day_idx) * 1.1))
		var est_route: int = int(sim["route_track"]) + int(floor(float(day_idx) * 1.6))
		if day_idx == 0:
			est_chaos = int(sim["chaos_track"])
			est_auth = int(sim["auth_track"])
			est_route = int(sim["route_track"])

		if req.has("minChaos") and est_chaos < int(req["minChaos"]):
			return false
		if req.has("maxChaos") and int(sim["chaos_track"]) > int(req["maxChaos"]):
			return false
		if day_idx > 0 and req.has("maxChaos") and (int(sim["chaos_track"]) + day_idx) > int(req["maxChaos"]):
			return false
		if req.has("minAuthority") and est_auth < int(req["minAuthority"]):
			return false
		if req.has("maxAuthority") and int(sim["auth_track"]) > int(req["maxAuthority"]):
			return false
		if day_idx > 0 and req.has("maxAuthority") and (int(sim["auth_track"]) + int(floor(float(day_idx) * 0.8))) > int(req["maxAuthority"]):
			return false
		if req.has("minRoute") and est_route < int(req["minRoute"]):
			return false
		if req.has("minOwnLitNodes"):
			var est_own_lit: int = int(sim["lit_nodes"]) + int(sim.get("outside_lit_cnt", 0)) + (day_idx if day_idx > 0 else 0)
			if est_own_lit < int(req["minOwnLitNodes"]):
				return false

		var is_bsac: bool = int(imm.get("bondLose", 0)) > 0
		var eff_bond_chk: float = float(sim["bond"])
		if day_idx > 0 and int(sim.get("low_bond_rebound_req", -1)) < 0 and eff_bond_chk >= 18.0:
			eff_bond_chk = minf(100.0, eff_bond_chk + float(day_idx) * 3.8)
		if req.has("minBond") and not is_bsac and eff_bond_chk < float(req["minBond"]):
			return false
		if req.has("maxBond") and float(sim["bond"]) > float(req["maxBond"]):
			return false
		if req.has("minResource") and typeof(req["minResource"]) == TYPE_DICTIONARY:
			var mr: Dictionary = req["minResource"]
			if float((sim["res"] as Dictionary).get(String(mr.get("resource", "")), 0.0)) < float(mr.get("count", 0)):
				return false
		if req.has("minPersonRelations") and int(sim["person_relations"]) < int(req["minPersonRelations"]):
			return false

	var san_sp: float = float(imm.get("sanitySpend", 0))
	var min_san_after: float = 1.0 if day_idx >= horizon_H else 4.0
	if san_sp > 0.0 and (float(sim["sanity"]) - san_sp) < min_san_after:
		return false

	if imm.has("attributes") and typeof(imm["attributes"]) == TYPE_DICTIONARY:
		var atd: Dictionary = imm["attributes"]
		var s_attrs: Dictionary = sim["attrs"]
		var min_phy: float = float(engine._balance.get("minPhysique", -5))
		for ak in atd.keys():
			var aks: String = String(ak)
			var fl: float = min_phy if aks == "physique" else 0.0
			if float(s_attrs.get(aks, 0.0)) + float(atd[ak]) < fl:
				return false

	return true


func _sim_can_pay_card(sim: Dictionary, pas: Dictionary, cdef: Dictionary) -> Dictionary:
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	var rsp: Dictionary = imm.get("resourcesSpend", {}) if typeof(imm.get("resourcesSpend", null)) == TYPE_DICTIONARY else {}
	var s_res: Dictionary = sim["res"]
	for rk in rsp.keys():
		var rks: String = String(rk)
		if float(s_res.get(rks, 0.0)) < float(rsp[rk]):
			return {"ok": false}

	var avail_sta: float = float(s_res.get("stamina", 0.0)) - float(rsp.get("stamina", 0))
	var c_tags: Array = cdef.get("tags", [])
	var avail_psy: int = int(floor(float(s_res.get("psy", 0.0)) - float(rsp.get("psy", 0)))) if c_tags.has("psy") else 0
	var avail_trust: int = int(floor(float(s_res.get("trust", 0.0)) - float(rsp.get("trust", 0)))) if c_tags.has("trust") else 0
	avail_psy = maxi(0, avail_psy)
	avail_trust = maxi(0, avail_trust)

	var eff_cost: int = _sim_effective_card_cost(pas, cdef)
	if eff_cost <= 0:
		return {"ok": true, "eff_cost": 0, "sta": 0.0, "psy": 0, "trust": 0}

	var psy_r: int = int(pas["psy_rate"])
	var trust_r: int = int(pas["trust_rate"])
	if avail_sta + float(avail_psy * psy_r + avail_trust * trust_r) < float(eff_cost):
		return {"ok": false}

	var use_psy: int = mini(avail_psy, int(eff_cost / psy_r))
	var rem_after_p: int = eff_cost - use_psy * psy_r
	var use_trust: int = mini(avail_trust, int(rem_after_p / trust_r))
	var rem_sta: int = rem_after_p - use_trust * trust_r

	if float(rem_sta) > avail_sta:
		if avail_psy > use_psy and rem_sta > 0:
			use_psy += 1
			rem_sta = maxi(0, eff_cost - use_psy * psy_r - use_trust * trust_r)
		if float(rem_sta) > avail_sta and avail_trust > use_trust and rem_sta > 0:
			use_trust += 1
			rem_sta = maxi(0, eff_cost - use_psy * psy_r - use_trust * trust_r)
	if float(rem_sta) > avail_sta:
		return {"ok": false}

	return {
		"ok": true,
		"eff_cost": eff_cost,
		"sta": float(rem_sta),
		"psy": use_psy,
		"trust": use_trust
	}


func _build_hand_fast_summary(engine: WhiteRoomEngine, sim: Dictionary, hand_arr: Array) -> Dictionary:
	var tag_hist: Dictionary = {}
	var req_need_tags: Dictionary = {}
	var cost14_cnt: int = 0
	var cost16_cnt: int = 0
	var cur_tags: Dictionary = sim["tags"]

	for raw_c in hand_arr:
		var cid: String = String(raw_c)
		if not engine._cards_by_id.has(cid):
			continue
		var cdef: Dictionary = engine._cards_by_id[cid]
		var c_cost: int = int(cdef.get("cost", 0))
		if c_cost >= 14:
			cost14_cnt += 1
		if c_cost >= 16:
			cost16_cnt += 1
		var seen_card_tags: Dictionary = {}
		for raw_t in cdef.get("tags", []):
			var ts: String = String(raw_t)
			if not seen_card_tags.has(ts):
				seen_card_tags[ts] = true
				tag_hist[ts] = int(tag_hist.get(ts, 0)) + 1
		if typeof(cdef.get("requirements", null)) == TYPE_DICTIONARY:
			var req: Dictionary = cdef["requirements"]
			if req.has("minTruth"):
				var cur_tr: int = int(cur_tags.get("truth", 0))
				if cur_tr < int(req["minTruth"]) and cur_tr + 4 >= int(req["minTruth"]):
					req_need_tags["truth"] = int(req_need_tags.get("truth", 0)) + 1
			if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
				var mt: Dictionary = req["minTag"]
				var r_tg: String = String(mt.get("tag", ""))
				var cur_rt: int = int(cur_tags.get(r_tg, 0))
				if cur_rt < int(mt.get("count", 0)) and cur_rt + 3 >= int(mt.get("count", 0)):
					req_need_tags[r_tg] = int(req_need_tags.get(r_tg, 0)) + 1

	var out_need_tags: Dictionary = {}
	var cl_out: Dictionary = sim["claimed_outside"]
	for raw_oid in engine.state.get("activeOutsideNodeIds", []):
		var oid: String = String(raw_oid)
		if not cl_out.has(oid) and engine._outside_nodes_by_id.has(oid):
			var odef: Dictionary = engine._outside_nodes_by_id[oid]
			var otg: String = String(odef.get("reqTag", ""))
			if int(cur_tags.get(otg, 0)) < int(odef.get("reqCount", 3)):
				out_need_tags[otg] = int(out_need_tags.get(otg, 0)) + 1

	return {
		"count": hand_arr.size(),
		"tag_hist": tag_hist,
		"req_need_tags": req_need_tags,
		"out_need_tags": out_need_tags,
		"cost14_cnt": cost14_cnt,
		"cost16_cnt": cost16_cnt
	}


func _sim_estimate_card_lifetime_gross_vp(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	cid: String,
	cdef: Dictionary,
	schema: Dictionary,
	rem_nights: int,
	pace_ctx: Dictionary,
	remaining_hand: Array,
	hand_summary_opt: Dictionary = {}
) -> float:
	var hsum: Dictionary = hand_summary_opt if not hand_summary_opt.is_empty() else _build_hand_fast_summary(engine, sim, remaining_hand)
	var tag_hist: Dictionary = hsum.get("tag_hist", {})
	var req_need: Dictionary = hsum.get("req_need_tags", {})
	var out_need: Dictionary = hsum.get("out_need_tags", {})
	var other_hand_cnt: int = maxi(0, int(hsum.get("count", remaining_hand.size())) - 1)

	var gross_vp: float = 0.0
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	if not imm.is_empty():
		gross_vp += _sim_apply_or_eval_effect(engine, sim, pas, imm, cid, rem_nights, pace_ctx, false)

	var c_tags: Array = cdef.get("tags", [])
	if bool(schema.get("grants_perm_tags", false)) and not c_tags.is_empty():
		for raw_tg in c_tags:
			var tg: String = String(raw_tg)
			gross_vp += float(mini(2, int(req_need.get(tg, 0)))) * 0.36
			gross_vp += float(int(out_need.get(tg, 0))) * 0.30

	if String(schema.get("type", "")) == "blue":
		var c_pas: Dictionary = cdef.get("passive", {}) if typeof(cdef.get("passive", null)) == TYPE_DICTIONARY else {}
		var pool: Dictionary = _get_pool_model(engine)
		var sta_u: float = _estimate_unit_sta_vp(maxi(0, rem_nights - 1))
		var draw_vp_u: float = _expected_free_draw_vp(engine, sim, pas, maxi(0, rem_nights - 1))

		if not c_pas.is_empty():
			var plays_per_night: float = 4.8 + minf(2.4, float(pas.get("exp_disc_sta_per_card", 0.0)) * 0.42 + float(pas.get("exp_autodraw_per_play", 0.0)) * 3.0)
			var est_total_future_plays: float = float(other_hand_cnt) * 0.82 + float(rem_nights) * plays_per_night

			if int(c_pas.get("globalCardDiscount", 0)) > 0:
				gross_vp += float(c_pas["globalCardDiscount"]) * est_total_future_plays * sta_u * 0.82
			if c_pas.has("tagDiscounts") and typeof(c_pas["tagDiscounts"]) == TYPE_DICTIONARY:
				var td: Dictionary = c_pas["tagDiscounts"]
				for tk in td.keys():
					var ts: String = String(tk)
					var self_has: int = 1 if c_tags.has(ts) else 0
					var hand_hits: int = maxi(0, int(tag_hist.get(ts, 0)) - self_has)
					var p_pool: float = float((pool.get("all_tag_prob", {}) as Dictionary).get(ts, 0.12))
					var pe_pool: float = (1.50 * p_pool) / (1.0 + 0.50 * p_pool)
					gross_vp += float(td[tk]) * (float(hand_hits) * 0.90 + float(rem_nights) * plays_per_night * pe_pool) * sta_u * 0.78
			if c_pas.has("anyTagDiscounts") and typeof(c_pas["anyTagDiscounts"]) == TYPE_ARRAY:
				for raw_ar in c_pas["anyTagDiscounts"]:
					if typeof(raw_ar) == TYPE_DICTIONARY:
						var ar: Dictionary = raw_ar
						var r_tgs: Array = ar.get("tags", [])
						var hand_hits_a: int = 0
						for rtg_s in r_tgs:
							var rts: String = String(rtg_s)
							hand_hits_a += maxi(0, int(tag_hist.get(rts, 0)) - (1 if c_tags.has(rts) else 0))
						hand_hits_a = mini(other_hand_cnt, hand_hits_a)
						var p_any: float = _prob_any_tag_in_pool(pool, r_tgs)
						var pe_any: float = (1.50 * p_any) / (1.0 + 0.50 * p_any)
						gross_vp += float(ar.get("amount", 0)) * (float(hand_hits_a) * 0.88 + float(rem_nights) * plays_per_night * pe_any) * sta_u * 0.78

			if int(c_pas.get("psyRateBonus", 0)) > 0:
				var psy_flow: float = float((sim["res"] as Dictionary).get("psy", 0.0)) + float(rem_nights) * maxf(1.4, float((sim["attrs"] as Dictionary).get("compute", 0.0)) + 1.0)
				gross_vp += float(c_pas["psyRateBonus"]) * psy_flow * sta_u * 0.88
			if int(c_pas.get("trustRateBonus", 0)) > 0:
				var tr_flow: float = float((sim["res"] as Dictionary).get("trust", 0.0)) + float(rem_nights) * maxf(1.2, float((sim["attrs"] as Dictionary).get("charm", 0.0)) + 0.9)
				gross_vp += float(c_pas["trustRateBonus"]) * tr_flow * sta_u * 0.88
			if int(c_pas.get("autonomyCursorBonus", 0)) > 0:
				gross_vp += float(c_pas["autonomyCursorBonus"]) * float(rem_nights + 1) * float(pas["auto_limit"]) * 0.36
			if int(c_pas.get("extraAutonomyLimit", 0)) > 0:
				gross_vp += float(c_pas["extraAutonomyLimit"]) * float(rem_nights + 1) * 0.68
			if bool(c_pas.get("allowDuplicateAutonomySeat", false)):
				gross_vp += 0.48 * float(mini(3, rem_nights + 1))
			if int(c_pas.get("discardStaminaBonus", 0)) > 0:
				gross_vp += float(c_pas["discardStaminaBonus"]) * float(rem_nights + 1) * 0.30
			if c_pas.has("onLightMapNode") and typeof(c_pas["onLightMapNode"]) == TYPE_DICTIONARY:
				var lmn: Dictionary = c_pas["onLightMapNode"]
				var rem_r: int = maxi(0, int(engine._balance.get("routeMax", 12)) - int(sim["route_track"]))
				var exp_my_lights: float = minf(float(rem_r) * 0.55, float(rem_nights + 1) * 1.15)
				if bool(lmn.get("includeOutside", false)):
					exp_my_lights += 0.9
				var lmn_unit_vp: float = float(lmn.get("staminaGain", 0)) * sta_u
				if int(lmn.get("addSelfTokens", 0)) > 0:
					var auto_lm: int = int(lmn.get("autoDrawPerTokens", engine._get_card_auto_draw_per_tokens(cid)))
					if auto_lm > 0:
						lmn_unit_vp += (float(lmn["addSelfTokens"]) / float(auto_lm)) * draw_vp_u
					else:
						lmn_unit_vp += float(lmn["addSelfTokens"]) * 0.58
				gross_vp += exp_my_lights * lmn_unit_vp
			if int(c_pas.get("dailyFirstItemRedeemBonus", 0)) > 0:
				var item_cnt_tr: int = 0
				for raw_ib in sim["in_play_blues"]:
					var ibs: String = String(raw_ib)
					if engine._cards_by_id.has(ibs) and engine._cards_by_id[ibs].has("tokenRedeem"):
						item_cnt_tr += 1
				for raw_hb in remaining_hand:
					var hbs: String = String(raw_hb)
					if hbs != cid and engine._cards_by_id.has(hbs) and engine._cards_by_id[hbs].has("tokenRedeem"):
						item_cnt_tr += 1
				gross_vp += float(c_pas["dailyFirstItemRedeemBonus"]) * sta_u * (1.15 + float(item_cnt_tr) * 1.10) * float(mini(4, rem_nights + 1)) * 0.72
			if c_pas.has("onAnyItemTokenGained") and typeof(c_pas["onAnyItemTokenGained"]) == TYPE_DICTIONARY:
				var itg_unit: float = _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, c_pas["onAnyItemTokenGained"], maxi(0, rem_nights - 1), pace_ctx, false)
				gross_vp += itg_unit * (1.8 + float(rem_nights) * 1.1)
			if c_pas.has("onBuildAutonomySeat") and typeof(c_pas["onBuildAutonomySeat"]) == TYPE_DICTIONARY:
				var obs_unit: float = _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, c_pas["onBuildAutonomySeat"], maxi(0, rem_nights - 1), pace_ctx, false)
				gross_vp += obs_unit * minf(5.0, 1.0 + float(rem_nights) * 0.85)
			if c_pas.has("onPersonPanelTalk") and typeof(c_pas["onPersonPanelTalk"]) == TYPE_DICTIONARY:
				var opt_unit: float = _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, c_pas["onPersonPanelTalk"], maxi(0, rem_nights - 1), pace_ctx, false)
				gross_vp += opt_unit * float(rem_nights + 1) * 1.15
			if c_pas.has("onPersonPanelContact") and typeof(c_pas["onPersonPanelContact"]) == TYPE_DICTIONARY:
				var opc_unit: float = _sim_eval_or_apply_passive_reward_spec(engine, sim, pas, c_pas["onPersonPanelContact"], maxi(0, rem_nights - 1), pace_ctx, false)
				gross_vp += opc_unit * float(rem_nights + 1) * 1.45
			if c_pas.has("onTrustTalkReward") and typeof(c_pas["onTrustTalkReward"]) == TYPE_DICTIONARY:
				gross_vp += float(rem_nights + 1) * 0.45
			if c_pas.has("nightHighSanityBonus") and typeof(c_pas["nightHighSanityBonus"]) == TYPE_DICTIONARY:
				var nhb: Dictionary = c_pas["nightHighSanityBonus"]
				if float(sim["sanity"]) >= float(nhb.get("minSanity", 80)) - 12.0:
					gross_vp += float(rem_nights) * (float(nhb.get("staminaGain", 0)) * sta_u + float(nhb.get("bondGain", 0)) * float(sim["bond_vp_slope"]))
			if c_pas.has("addSelfTokenOnVisitPanels"):
				gross_vp += float(rem_nights + 1) * 0.48

			if c_pas.has("onPlayTagTriggers") and typeof(c_pas["onPlayTagTriggers"]) == TYPE_ARRAY:
				for raw_tr in c_pas["onPlayTagTriggers"]:
					if typeof(raw_tr) != TYPE_DICTIONARY:
						continue
					var tr_d: Dictionary = raw_tr
					var t_tgs: Array = tr_d.get("tags", [])
					var h_hits: int = 0
					for ttg_s in t_tgs:
						var tts: String = String(ttg_s)
						h_hits += maxi(0, int(tag_hist.get(tts, 0)) - (1 if c_tags.has(tts) else 0))
					h_hits = mini(other_hand_cnt, h_hits)
					var p0_tr: float = _prob_any_tag_in_pool(pool, t_tgs)
					var pe_tr: float = (1.50 * p0_tr) / (1.0 + 0.50 * p0_tr)
					var exp_hits: float = float(h_hits) * 0.88 + float(rem_nights) * plays_per_night * pe_tr
					var per_hit_vp: float = 0.0
					if tr_d.has("reward") and typeof(tr_d["reward"]) == TYPE_DICTIONARY:
						var rw2: Dictionary = tr_d["reward"]
						for rk_w in rw2.keys():
							var rks_w: String = String(rk_w)
							if rks_w == "drawCards":
								per_hit_vp += float(rw2[rk_w]) * draw_vp_u
							else:
								per_hit_vp += float(rw2[rk_w]) * _marginal_resource_vp(engine, sim, pas, rks_w, maxi(0, rem_nights - 1), pace_ctx)
					per_hit_vp += float(tr_d.get("drawCards", 0)) * draw_vp_u
					per_hit_vp += float(tr_d.get("sanityGain", 0)) * 0.045
					per_hit_vp += float(tr_d.get("bondGain", 0)) * float(sim["bond_vp_slope"])
					if int(tr_d.get("addSelfTokens", 0)) > 0:
						var auto_n2: int = int(tr_d.get("autoDrawPerTokens", engine._get_card_auto_draw_per_tokens(cid)))
						if auto_n2 > 0:
							per_hit_vp += (float(tr_d["addSelfTokens"]) / float(auto_n2)) * draw_vp_u
						else:
							per_hit_vp += float(tr_d["addSelfTokens"]) * 0.56
					if int(tr_d.get("autoChargeItemToken", 0)) > 0:
						per_hit_vp += float(tr_d["autoChargeItemToken"]) * 0.68
					gross_vp += exp_hits * per_hit_vp

			if c_pas.has("onPlayMinCostDraw") and typeof(c_pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
				var mcd: Dictionary = c_pas["onPlayMinCostDraw"]
				var min_c: int = int(mcd.get("minBaseCost", 16))
				var self_hi: int = 1 if int(cdef.get("cost", 0)) >= min_c else 0
				var h_hi: int = maxi(0, int(hsum.get("cost16_cnt" if min_c >= 16 else "cost14_cnt", 0)) - self_hi)
				var p_hi0: float = _prob_min_cost_in_pool(pool, min_c)
				var pe_hi0: float = (1.45 * p_hi0) / (1.0 + 0.45 * p_hi0)
				var exp_hi: float = float(h_hi) * 0.88 + float(rem_nights) * plays_per_night * pe_hi0
				gross_vp += exp_hi * float(mcd.get("drawCards", 1)) * draw_vp_u

		var ba: Dictionary = cdef.get("blueAction", {}) if typeof(cdef.get("blueAction", null)) == TYPE_DICTIONARY else {}
		if not ba.is_empty():
			var bsp: Dictionary = ba.get("resourcesSpend", {}) if typeof(ba.get("resourcesSpend", null)) == TYPE_DICTIONARY else {}
			var opp_need_b: int = int(bsp.get("opp", 0))
			if ba.has("burstResource") and typeof(ba["burstResource"]) == TYPE_DICTIONARY:
				var bs_d: Dictionary = ba["burstResource"]
				var brk_s: String = String(bs_d.get("resource", "hazard"))
				var cur_b_st: float = float((sim["res"] as Dictionary).get(brk_s, 0.0))
				var sch_prod: float = float((sim["attrs"] as Dictionary).get("scheme", 0.0)) if brk_s == "hazard" else 1.0
				var total_b_flow: float = cur_b_st + float(rem_nights) * maxf(0.8, sch_prod + 0.6)
				if total_b_flow >= float(bs_d.get("min", 2)):
					var net_per_u: float = float(bs_d.get("staminaPerUnit", 3)) * sta_u - 0.24
					gross_vp += total_b_flow * net_per_u
			elif opp_need_b > 0:
				# 剥离 opp 避免双重扣减，按真实自由盈余度计入跨天激活净收益
				var ba_no_opp: Dictionary = schema["ba_no_opp"]
				var raw_act_vp: float = _sim_eval_effect_readonly(engine, sim, pas, ba_no_opp, cid, maxi(0, rem_nights - 1), pace_ctx)
				var cur_freedom: float = float((sim["attrs"] as Dictionary).get("freedom", 0.0))
				var opp_blues_cnt: int = int(pas.get("opp_blues_cnt", 0))
				var opp_slot_cost: float = 0.20 if cur_freedom > float(opp_blues_cnt + 1) else (0.38 if cur_freedom >= float(opp_blues_cnt) else 0.56)
				var net_opp_act: float = raw_act_vp - float(opp_need_b) * opp_slot_cost
				var today_frac: float = 1.0 if float((sim["res"] as Dictionary).get("opp", 0.0)) >= float(opp_need_b) else 0.25
				var feed_ratio: float = clampf((cur_freedom + 1.8) / maxf(1.0, float(opp_blues_cnt + 2)), 0.55, 1.0)
				if net_opp_act > 0.0:
					gross_vp += net_opp_act * (today_frac + float(rem_nights) * feed_ratio)
			elif ba.has("spendSelfTokens") and not c_pas.is_empty():
				var ba_no_tok: Dictionary = ba.duplicate(true)
				ba_no_tok.erase("spendSelfTokens")
				var raw_tok_act: float = _sim_apply_or_eval_effect(engine, sim, pas, ba_no_tok, cid, maxi(0, rem_nights - 1), pace_ctx, false)
				if raw_tok_act > 0.0:
					gross_vp += raw_tok_act * float(rem_nights) * 0.55
			else:
				var one_act_vp: float = _sim_apply_or_eval_effect(engine, sim, pas, ba, cid, maxi(0, rem_nights - 1), pace_ctx, false)
				if one_act_vp > 0.0:
					gross_vp += one_act_vp * (float(rem_nights) + 0.90)

	# 卡牌自身 VP 贡献估算
	if bool(schema.get("has_vp", false)):
		gross_vp += _sim_estimate_single_card_vp(engine, sim, cid, cdef, rem_nights)

	# 计入当前在场被动对该张牌触发的即时回馈
	for raw_pt in pas["play_tag_trigs"]:
		var pt: Dictionary = raw_pt
		var t_tgs2: Array = pt.get("tags", [])
		var matched_t: bool = false
		for ct in c_tags:
			if t_tgs2.has(String(ct)):
				matched_t = true
				break
		if matched_t:
			var tr_d2: Dictionary = pt["trig"]
			if tr_d2.has("reward") and typeof(tr_d2["reward"]) == TYPE_DICTIONARY:
				var rw3: Dictionary = tr_d2["reward"]
				for rk3 in rw3.keys():
					var rks3: String = String(rk3)
					if rks3 == "drawCards":
						gross_vp += float(rw3[rk3]) * _expected_free_draw_vp(engine, sim, pas, rem_nights)
					else:
						gross_vp += float(rw3[rk3]) * _marginal_resource_vp(engine, sim, pas, rks3, rem_nights, pace_ctx)
			gross_vp += float(tr_d2.get("drawCards", 0)) * _expected_free_draw_vp(engine, sim, pas, rem_nights)
			if int(tr_d2.get("addSelfTokens", 0)) > 0:
				gross_vp += _marginal_vital_or_token_vp(engine, sim, pas, String(pt.get("src_cid", "")), 0.0, 0.0, float(tr_d2["addSelfTokens"]), rem_nights)
			if int(tr_d2.get("autoChargeItemToken", 0)) > 0:
				gross_vp += _sim_auto_charge_lowest_item_token(engine, sim, pas, int(tr_d2["autoChargeItemToken"]), rem_nights, pace_ctx, false)

	for raw_mc2 in pas["play_min_cost_trigs"]:
		var mc2: Dictionary = raw_mc2["spec"]
		if int(cdef.get("cost", 0)) >= int(mc2.get("minBaseCost", 16)):
			gross_vp += float(mc2.get("drawCards", 1)) * _expected_free_draw_vp(engine, sim, pas, rem_nights)

	return gross_vp


func _sim_estimate_single_card_vp(engine: WhiteRoomEngine, sim: Dictionary, cid: String, cdef: Dictionary, rem_nights: int = 0) -> float:
	if typeof(cdef.get("vp", null)) != TYPE_DICTIONARY:
		return 0.0
	var vp: Dictionary = cdef["vp"]
	if vp.is_empty():
		return 0.0
	var score: float = float(vp.get("fixed", 0))
	var mult: float = float(vp.get("multiplier", 1))

	if int(vp.get("perBond", 0)) > 0:
		var proj_bond: float = minf(100.0, float(sim["bond"]) + float(rem_nights) * 5.0)
		score += floor(proj_bond / float(vp["perBond"])) * mult
	if int(vp.get("perSanity", 0)) > 0:
		var proj_san: float = clampf(float(sim["sanity"]) + float(rem_nights) * 2.0, 0.0, 100.0)
		score += floor(proj_san / float(vp["perSanity"])) * mult
	if int(vp.get("perSettledEvent", 0)) > 0:
		var ev_c: float = float(sim["settled_events_cnt"]) + (1.0 if String(cdef.get("type", "")) == "red" else 0.0) + float(rem_nights) * 0.45
		score += floor(ev_c / float(vp["perSettledEvent"])) * mult
	if int(vp.get("perAllAutonomySeats", 0)) > 0:
		var all_s: float = float(sim["total_all_seats"]) + float(rem_nights) * 0.75
		score += floor(all_s / float(vp["perAllAutonomySeats"])) * mult
	if int(vp.get("perOwnAutonomySeats", 0)) > 0:
		var own_s: float = float(sim["total_own_seats"]) + float(rem_nights) * 0.35
		score += floor(own_s / float(vp["perOwnAutonomySeats"])) * mult
	if int(vp.get("perSelfToken", 0)) > 0:
		var cur_t: float = float((sim["card_tokens"] as Dictionary).get(cid, 0))
		var ba: Dictionary = cdef.get("blueAction", {}) if typeof(cdef.get("blueAction", null)) == TYPE_DICTIONARY else {}
		if int(ba.get("addSelfTokens", 0)) > 0:
			cur_t += float(ba["addSelfTokens"]) * float(rem_nights + 1) * 0.75
		score += floor(cur_t / float(vp["perSelfToken"])) * mult
	if vp.has("perTag") and typeof(vp["perTag"]) == TYPE_DICTIONARY:
		var ptd: Dictionary = vp["perTag"]
		var tg_k: String = String(ptd.get("tag", ""))
		var per_n: float = float(maxi(1, int(ptd.get("per", 1))))
		var cur_tg: float = float((sim["tags"] as Dictionary).get(tg_k, 0))
		if String(cdef.get("type", "")) != "red":
			for ctg in cdef.get("tags", []):
				if String(ctg) == tg_k:
					cur_tg += 1.0
		cur_tg += float(rem_nights) * 0.45
		score += floor(cur_tg / per_n) * mult

	if vp.has("maxTotal"):
		score = minf(float(vp["maxTotal"]), score)
	elif vp.has("maxVp"):
		score = minf(float(vp["maxVp"]), score)
	return score


func _sim_play_card_mutable(
	engine: WhiteRoomEngine,
	sim: Dictionary,
	pas: Dictionary,
	cid: String,
	cdef: Dictionary,
	pay_info: Dictionary,
	rem_nights: int,
	pace_ctx: Dictionary
) -> float:
	var t_res: Dictionary = sim["res"]
	t_res["stamina"] = maxf(0.0, float(t_res.get("stamina", 0.0)) - float(pay_info["sta"]))
	t_res["psy"] = maxf(0.0, float(t_res.get("psy", 0.0)) - float(pay_info["psy"]))
	t_res["trust"] = maxf(0.0, float(t_res.get("trust", 0.0)) - float(pay_info["trust"]))

	var ctype: String = String(cdef.get("type", "green"))
	var c_tags: Array = cdef.get("tags", [])
	if ctype == "blue":
		(sim["in_play_blues"] as Array).append(cid)
		if bool(cdef.get("hasItemTokens", false)):
			var c_toks: Dictionary = sim["card_tokens"]
			if not c_toks.has(cid):
				c_toks[cid] = 0
	elif ctype == "green":
		sim["in_play_greens_cnt"] = int(sim["in_play_greens_cnt"]) + 1
	else:
		sim["settled_events_cnt"] = int(sim["settled_events_cnt"]) + 1

	if ctype != "red":
		var s_tags: Dictionary = sim["tags"]
		for tg in c_tags:
			var tgs: String = String(tg)
			s_tags[tgs] = int(s_tags.get(tgs, 0)) + 1

	if typeof(cdef.get("vp", null)) == TYPE_DICTIONARY and not (cdef["vp"] as Dictionary).is_empty():
		(sim["vp_card_ids"] as Array).append(cid)
		var vpd: Dictionary = cdef["vp"]
		var mult: float = float(vpd.get("multiplier", 1))
		if int(vpd.get("perBond", 0)) > 0:
			sim["bond_vp_slope"] = float(sim["bond_vp_slope"]) + 0.35 * (mult / float(vpd["perBond"]))
		if int(vpd.get("perSanity", 0)) > 0:
			sim["sanity_vp_slope"] = float(sim["sanity_vp_slope"]) + 0.35 * (mult / float(vpd["perSanity"]))

	var chaos_before: int = int(sim["chaos_track"])
	var v_vp: float = 0.0
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	if not imm.is_empty():
		v_vp += _sim_apply_or_eval_effect(engine, sim, pas, imm, cid, rem_nights, pace_ctx, true)

	if (c_tags.has("scheme") or int(sim["chaos_track"]) > chaos_before) and int(pas["scheme_chaos_haz"]) > 0 and int(imm.get("advanceChaos", 0)) <= 0:
		t_res["hazard"] = float(t_res.get("hazard", 0.0)) + float(pas["scheme_chaos_haz"])

	# 触发在场蓝牌与角色的打牌被动
	for raw_pt in pas["play_tag_trigs"]:
		var pt: Dictionary = raw_pt
		var src_cid: String = String(pt.get("src_cid", ""))
		var inc_self: bool = bool(pt.get("include_self", false))
		if not inc_self and src_cid == cid:
			continue
		var t_tags: Array = pt.get("tags", [])
		var hit: bool = false
		for ct in c_tags:
			if t_tags.has(String(ct)):
				hit = true
				break
		if not hit:
			continue
		var tr_d: Dictionary = pt["trig"]
		if tr_d.has("reward") and typeof(tr_d["reward"]) == TYPE_DICTIONARY:
			var rw: Dictionary = tr_d["reward"]
			for rk in rw.keys():
				var rks: String = String(rk)
				var rv: float = float(rw[rk])
				if rks == "sanity":
					sim["sanity"] = clampf(float(sim["sanity"]) + rv, 0.0, float(engine._balance.get("maxSanity", 100)))
				elif rks == "bond":
					sim["bond"] = clampf(float(sim["bond"]) + rv, 0.0, float(engine._balance.get("maxBond", 100)))
				elif rks == "drawCards":
					v_vp += rv * _expected_free_draw_vp(engine, sim, pas, rem_nights)
				else:
					t_res[rks] = float(t_res.get(rks, 0.0)) + rv
		if int(tr_d.get("sanityGain", 0)) > 0:
			sim["sanity"] = clampf(float(sim["sanity"]) + float(tr_d["sanityGain"]), 0.0, float(engine._balance.get("maxSanity", 100)))
		if int(tr_d.get("bondGain", 0)) > 0:
			sim["bond"] = clampf(float(sim["bond"]) + float(tr_d["bondGain"]), 0.0, float(engine._balance.get("maxBond", 100)))
		if int(tr_d.get("drawCards", 0)) > 0:
			v_vp += float(tr_d["drawCards"]) * _expected_free_draw_vp(engine, sim, pas, rem_nights)
		if int(tr_d.get("drawThenDiscard", 0)) > 0:
			v_vp += float(tr_d["drawThenDiscard"]) * _expected_free_draw_vp(engine, sim, pas, rem_nights) * 0.40
		if int(tr_d.get("addSelfTokens", 0)) > 0 and not src_cid.is_empty():
			v_vp += _sim_add_tokens_with_autodraw(engine, sim, pas, src_cid, int(tr_d["addSelfTokens"]), rem_nights, pace_ctx)
		if int(tr_d.get("autoChargeItemToken", 0)) > 0:
			v_vp += _sim_auto_charge_lowest_item_token(engine, sim, pas, int(tr_d["autoChargeItemToken"]), rem_nights, pace_ctx, true)
		if tr_d.has("chooseOne"):
			v_vp += _sim_apply_or_eval_effect(engine, sim, pas, {"chooseOne": tr_d["chooseOne"]}, src_cid, rem_nights, pace_ctx, true)

	for raw_mc in pas["play_min_cost_trigs"]:
		var mc_src: String = String(raw_mc.get("src_cid", ""))
		var mcd: Dictionary = raw_mc["spec"]
		var inc_mc: bool = bool(mcd.get("includeSelf", false))
		if (inc_mc or mc_src != cid) and int(cdef.get("cost", 0)) >= int(mcd.get("minBaseCost", 16)):
			v_vp += float(mcd.get("drawCards", 1)) * _expected_free_draw_vp(engine, sim, pas, rem_nights)

	return v_vp


func _sim_calculate_terminal_cards_vp(engine: WhiteRoomEngine, sim: Dictionary) -> float:
	var total_cvp: float = 0.0
	for raw_cid in sim["vp_card_ids"]:
		var cid: String = String(raw_cid)
		if engine._cards_by_id.has(cid):
			total_cvp += _sim_estimate_single_card_vp(engine, sim, cid, engine._cards_by_id[cid], 0)
	return total_cvp


func _sim_get_metric_value(engine: WhiteRoomEngine, sim: Dictionary, metric: String) -> float:
	match metric:
		"lit_nodes":
			return float(sim["lit_nodes"])
		"total_lit_and_outside_nodes":
			return float(int(sim["lit_nodes"]) + int(sim.get("outside_lit_cnt", 0)))
		"inner_lit_nodes":
			return float(sim["inner_lit_nodes"])
		"map_total_vp":
			return float(sim["map_vp"]) + float(sim["outside_vp"])
		"truth_tags":
			return float((sim["tags"] as Dictionary).get("truth", 0))
		"bond_tags":
			return float((sim["tags"] as Dictionary).get("bond", 0))
		"sanity_freedom_tags":
			var sf_t: Dictionary = sim["tags"]
			return float(sf_t.get("sanity", 0)) + float(sf_t.get("freedom", 0))
		"autonomy_seats":
			return float(sim["total_own_seats"])
		"in_play_cards":
			return float((sim["in_play_blues"] as Array).size() + int(sim["in_play_greens_cnt"]))
		"bond_value":
			return float(sim["bond"])
		"sanity_value":
			return float(sim["sanity"])
		"exp_value":
			return float(sim["exp_val"])
		"settled_events":
			return float(sim["settled_events_cnt"])
		"total_attributes":
			var at: Dictionary = sim["attrs"]
			return maxf(0.0, float(at["physique"])) + float(at["compute"]) + float(at["charm"]) + float(at["freedom"]) + float(at["perception"]) + float(at["scheme"])
		"algebraic_attributes":
			var at2: Dictionary = sim["attrs"]
			return float(at2["physique"]) + float(at2["compute"]) + float(at2["charm"]) + float(at2["freedom"]) + float(at2["perception"]) + float(at2["scheme"])
		"item_outside_tags":
			var tgs: Dictionary = sim["tags"]
			return float(tgs.get("item", 0)) + float(tgs.get("outside", 0))
		"sub_resources_stock":
			var rs: Dictionary = sim["res"]
			return float(rs["psy"]) + float(rs["trust"]) + float(rs["clue"]) + float(rs["hazard"])
		"item_tokens":
			var tok_s: float = 0.0
			var ct: Dictionary = sim["card_tokens"]
			for bc in sim["in_play_blues"]:
				var bcs: String = String(bc)
				if engine._cards_by_id.has(bcs) and bool(engine._cards_by_id[bcs].get("hasItemTokens", false)):
					tok_s += float(ct.get(bcs, 0))
			return tok_s
	return 0.0


func _run_portfolio_scheduler(
	engine: WhiteRoomEngine,
	base_sim: Dictionary,
	hand_cids: Array,
	horizon_H: int,
	pace_ctx: Dictionary,
	skip_day_0: bool = false
) -> Dictionary:
	var sim: Dictionary = _clone_sim_state(base_sim)
	var unplayed: Array = []
	for raw_c in hand_cids:
		var cs: String = String(raw_c)
		if engine._cards_by_id.has(cs):
			unplayed.append(cs)

	var s_by_day: Array = []
	for _d_init in range(horizon_H + 1):
		s_by_day.append([])
	var scheduled_day: Dictionary = {}
	var accum_virtual_vp: float = 0.0
	var max_san: float = float(engine._balance.get("maxSanity", 100))
	var max_bond: float = float(engine._balance.get("maxBond", 100))
	var idle_opp_rate: float = float(engine._balance.get("idleOpportunitySanityRate", 3))
	var pace_step_vp: float = float(pace_ctx.get("track_step_pace_vp", 0.0))
	var pas: Dictionary = _compile_sim_passives(engine, sim)

	for d in range(horizon_H + 1):
		var rem_nights: int = horizon_H - d

		if d == 0 and skip_day_0:
			continue

		if d > 0:
			for raw_nb in pas["night_hi_san"]:
				var nb: Dictionary = raw_nb
				if float(sim["sanity"]) >= float(nb.get("minSanity", 80)):
					(sim["res"] as Dictionary)["stamina"] = float((sim["res"] as Dictionary)["stamina"]) + float(nb.get("staminaGain", 0))
					sim["bond"] = clampf(float(sim["bond"]) + float(nb.get("bondGain", 0)), 0.0, max_bond)

			var n_res: Dictionary = sim["res"]
			var unused_opp: float = float(n_res.get("opp", 0.0))
			if unused_opp > 0.0:
				sim["sanity"] = clampf(float(sim["sanity"]) + unused_opp * idle_opp_rate, 0.0, max_san)
			var n_attrs: Dictionary = sim["attrs"]
			n_res["stamina"] = float(n_res["stamina"]) + maxf(0.0, float(sim["exp_val"]) + float(n_attrs["physique"]))
			n_res["psy"] = float(n_res["psy"]) + maxf(0.0, float(n_attrs["compute"]))
			n_res["trust"] = float(n_res["trust"]) + maxf(0.0, float(n_attrs["charm"]))
			n_res["clue"] = float(n_res["clue"]) + maxf(0.0, float(n_attrs["perception"]))
			n_res["hazard"] = float(n_res["hazard"]) + maxf(0.0, float(n_attrs["scheme"]))
			n_res["opp"] = maxf(0.0, float(n_attrs["freedom"]))

			(sim["used_blues"] as Dictionary).clear()
			(sim["used_roles"] as Dictionary).clear()
			sim["auto_used"] = 0
			var vis_d: Dictionary = sim["panel_visited"]
			var curs_d: Dictionary = sim["panel_cursors"]
			for pan_k in curs_d.keys():
				vis_d[pan_k] = false
				curs_d[pan_k] = mini(6, int(curs_d[pan_k]) + 1)

		# 若手牌中有当日可打出的蓝卡或高产引擎，先拍下引擎再统一分配今日机会与技能转换器
		if not unplayed.is_empty():
			var hsum: Dictionary = _build_hand_fast_summary(engine, sim, unplayed)
			var sta_u_d: float = _estimate_unit_sta_vp(rem_nights)
			var pending_max_bond_cap: int = -1
			for cid_mb in unplayed:
				var req_mb: Dictionary = engine._cards_by_id[String(cid_mb)].get("requirements", {})
				if typeof(req_mb) == TYPE_DICTIONARY and req_mb.has("maxBond"):
					pending_max_bond_cap = maxi(pending_max_bond_cap, int(req_mb["maxBond"]))
			sim["low_bond_rebound_req"] = pending_max_bond_cap

			var scored_today: Array = []
			for cid_u in unplayed:
				var cs_u: String = String(cid_u)
				var cdef_u: Dictionary = engine._cards_by_id[cs_u]
				var sch_u: Dictionary = _analyze_card_schema(engine, cs_u)
				var gross_u: float = _sim_estimate_card_lifetime_gross_vp(engine, sim, pas, cs_u, cdef_u, sch_u, rem_nights, pace_ctx, unplayed, hsum)
				var eff_cu: int = _sim_effective_card_cost(pas, cdef_u)
				var net_u: float = gross_u - float(eff_cu) * sta_u_d * 0.90
				var pure_term_u: bool = bool(sch_u.get("is_pure_terminal", false))
				if pure_term_u and rem_nights >= 2 and eff_cu >= 8:
					net_u -= 0.25 * float(mini(3, rem_nights - 1))
				var tier_u: int = int(sch_u.get("tier", 2))
				var topo_u: float = 2.8 if tier_u == 0 else (1.5 if tier_u == 1 else (0.45 if tier_u == 2 else 0.0))
				# V 型反转拓扑序：手握未打出的低羁绊反转牌时，先打扣羁绊牌压进窗口，再打低羁绊反转牌，最后才打加羁绊牌
				if pending_max_bond_cap >= 0:
					var req_u: Dictionary = cdef_u.get("requirements", {}) if typeof(cdef_u.get("requirements", null)) == TYPE_DICTIONARY else {}
					var imm_u: Dictionary = cdef_u.get("immediateEffect", {}) if typeof(cdef_u.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
					if req_u.has("maxBond"):
						topo_u += 2.25
					elif int(imm_u.get("bondLose", 0)) > 0 and float(sim["bond"]) > float(pending_max_bond_cap):
						topo_u += 1.70
					elif int(imm_u.get("bondGain", 0)) > 0 and float(sim["bond"]) <= float(pending_max_bond_cap) + 12.0:
						topo_u -= 1.45
				scored_today.append({
					"cid": cs_u,
					"gross": gross_u,
					"eff_cost": eff_cu,
					"net": net_u,
					"prio": net_u + topo_u,
					"tier": tier_u,
					"pure_term": pure_term_u
				})

			scored_today.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return float(a["prio"]) > float(b["prio"])
			)

			# 第一轮：先拍 Tier 0/1 引擎卡
			for it1 in scored_today:
				if int(it1["tier"]) > 1:
					continue
				if float(it1["gross"]) < float(it1["eff_cost"]) * 0.165 and float(it1["net"]) < -0.45:
					continue
				var cid1: String = String(it1["cid"])
				var cdef1: Dictionary = engine._cards_by_id[cid1]
				if not _sim_check_card_requirements(engine, sim, cdef1, d, horizon_H):
					continue
				var pay1: Dictionary = _sim_can_pay_card(sim, pas, cdef1)
				if not bool(pay1.get("ok", false)):
					continue
				unplayed.erase(cid1)
				var prev_auto1: int = int(sim["extra_auto_lim"])
				accum_virtual_vp += _sim_play_card_mutable(engine, sim, pas, cid1, cdef1, pay1, rem_nights, pace_ctx)
				(s_by_day[d] as Array).append(cid1)
				scheduled_day[cid1] = d
				if String(cdef1.get("type", "")) == "blue" or int(sim["extra_auto_lim"]) != prev_auto1:
					pas = _compile_sim_passives(engine, sim)

			# 运行当日全部技能与面板/花机会蓝卡转换器
			accum_virtual_vp += _sim_run_daily_converters(engine, sim, pas, rem_nights, pace_ctx, true)

			var has_pending_tier01: bool = false
			if rem_nights >= 2:
				for rem_c in unplayed:
					var rem_sch: Dictionary = _analyze_card_schema(engine, String(rem_c))
					if int(rem_sch.get("tier", 2)) <= 1:
						has_pending_tier01 = true
						break

			# 第二轮：按实际混合支付的尾盘折算底线，将所有正净值手牌排入当日周期（杜绝把能用异能/信任划算打出的好牌误判入 U）
			for it2 in scored_today:
				var cid2: String = String(it2["cid"])
				if not unplayed.has(cid2):
					continue
				var cdef2: Dictionary = engine._cards_by_id[cid2]
				if not _sim_check_card_requirements(engine, sim, cdef2, d, horizon_H):
					continue
				var pay2: Dictionary = _sim_can_pay_card(sim, pas, cdef2)
				if not bool(pay2.get("ok", false)):
					continue
				var liq_floor: float = (
					float(pay2["sta"]) * 0.205
					+ float(int(pay2["psy"]) * int(pas["psy_rate"]) + int(pay2["trust"]) * int(pas["trust_rate"])) * 0.105
				)
				var reserve_margin: float = 0.36 if (bool(it2["pure_term"]) and rem_nights >= 2 and has_pending_tier01) else 0.04
				if float(it2["gross"]) < liq_floor + reserve_margin:
					continue
				unplayed.erase(cid2)
				var prev_auto2: int = int(sim["extra_auto_lim"])
				accum_virtual_vp += _sim_play_card_mutable(engine, sim, pas, cid2, cdef2, pay2, rem_nights, pace_ctx)
				(s_by_day[d] as Array).append(cid2)
				scheduled_day[cid2] = d
				if String(cdef2.get("type", "")) == "blue" or int(sim["extra_auto_lim"]) != prev_auto2:
					pas = _compile_sim_passives(engine, sim)
					if cdef2.has("blueAction"):
						accum_virtual_vp += _sim_run_daily_converters(engine, sim, pas, rem_nights, pace_ctx, false)
		else:
			accum_virtual_vp += _sim_run_daily_converters(engine, sim, pas, rem_nights, pace_ctx, true)

		# 当日盈余线索探明院外坐标（零推轨高净分）
		var s_res: Dictionary = sim["res"]
		var s_tags: Dictionary = sim["tags"]
		var cl_out: Dictionary = sim["claimed_outside"]
		for raw_oid in engine.state.get("activeOutsideNodeIds", []):
			var oid: String = String(raw_oid)
			if cl_out.has(oid) or not engine._outside_nodes_by_id.has(oid):
				continue
			var odef: Dictionary = engine._outside_nodes_by_id[oid]
			var r_tg: String = String(odef.get("reqTag", ""))
			var r_cnt: int = int(odef.get("reqCount", 3))
			var c_cost: float = float(odef.get("clueCost", 6))
			if int(s_tags.get(r_tg, 0)) >= r_cnt and float(s_res.get("clue", 0.0)) >= c_cost:
				s_res["clue"] = float(s_res["clue"]) - c_cost
				cl_out[oid] = String(sim["pid"])
				sim["outside_lit_cnt"] = int(sim.get("outside_lit_cnt", 0)) + 1
				sim["outside_vp"] = float(sim["outside_vp"]) + float(odef.get("vp", 2))
				var orw: Dictionary = odef.get("reward", {})
				if not orw.is_empty():
					accum_virtual_vp += _sim_apply_or_eval_effect(engine, sim, pas, orw, "", rem_nights, pace_ctx, true)
				for raw_lmo in pas.get("light_node_toks", []):
					var lmo: Dictionary = raw_lmo
					var lmo_spec: Dictionary = lmo["spec"]
					if bool(lmo_spec.get("includeOutside", false)):
						s_res["stamina"] = float(s_res.get("stamina", 0.0)) + float(lmo_spec.get("staminaGain", 0))
						var add_lto: int = int(lmo_spec.get("addSelfTokens", 0))
						if add_lto > 0 and not String(lmo["src_cid"]).is_empty():
							accum_virtual_vp += _sim_add_tokens_with_autodraw(engine, sim, pas, String(lmo["src_cid"]), add_lto, rem_nights, pace_ctx)

		# 前中期盈余信任/线索建设常驻席位
		if rem_nights >= 1:
			if float(s_res.get("trust", 0.0)) >= 4.0:
				var pan_p: String = _sim_pick_best_seat_panel(engine, sim, pas, "person", rem_nights, pace_ctx, false)
				if not pan_p.is_empty():
					var pdef_p: Dictionary = engine._panels_by_id[pan_p]
					var t_need: float = float(maxi(0, int(pdef_p.get("relationCost", 4)) - int(pas["rel_trust_discount"])))
					if float(s_res["trust"]) >= t_need and _sim_eval_seat_gain_vp(engine, sim, pas, pdef_p, rem_nights, pace_ctx) > t_need * _marginal_resource_vp(engine, sim, pas, "trust", rem_nights, pace_ctx):
						s_res["trust"] = float(s_res["trust"]) - t_need
						accum_virtual_vp += _sim_place_seat(engine, sim, pas, pan_p, rem_nights, pace_ctx, true)
			if float(s_res.get("clue", 0.0)) >= 2.0:
				var pan_pl: String = _sim_pick_best_seat_panel(engine, sim, pas, "place", rem_nights, pace_ctx, false)
				if not pan_pl.is_empty():
					var pdef_pl: Dictionary = engine._panels_by_id[pan_pl]
					var c_need: float = float(pdef_pl.get("relationCost", 4))
					if float(s_res["clue"]) >= c_need and _sim_eval_seat_gain_vp(engine, sim, pas, pdef_pl, rem_nights, pace_ctx) > c_need * _marginal_resource_vp(engine, sim, pas, "clue", rem_nights, pace_ctx):
						s_res["clue"] = float(s_res["clue"]) - c_need
						accum_virtual_vp += _sim_place_seat(engine, sim, pas, pan_pl, rem_nights, pace_ctx, true)

	var end_pas: Dictionary = pas
	var end_res: Dictionary = sim["res"]
	var terminal_liquid_vp: float = float(end_res.get("stamina", 0.0)) * 0.002

	# 若并非在终局满轨当日直接停手，才允许在未来终局日把尾盘盈余线索/隐患/体力折算为终局行动
	if not (skip_day_0 and horizon_H == 0):
		var route_max_f: int = int(engine._balance.get("routeMax", 12))
		var chaos_max_f: int = int(engine._balance.get("chaosMax", 14))
		var clue_step_c: float = float(engine._balance.get("advanceRouteClueCost", 4))
		var haz_step_c: float = float(engine._balance.get("advanceChaosHazardCost", 4))

		if float(end_res.get("clue", 0.0)) >= clue_step_c and int(sim["route_track"]) < route_max_f:
			var c_steps: int = mini(route_max_f - int(sim["route_track"]), int(floor(float(end_res["clue"]) / clue_step_c)))
			end_res["clue"] = float(end_res["clue"]) - float(c_steps) * clue_step_c
			sim["route_track"] = int(sim["route_track"]) + c_steps
			sim["exp_val"] = float(sim["exp_val"]) + float(c_steps)
			sim["lit_nodes"] = int(sim["lit_nodes"]) + c_steps
			accum_virtual_vp += float(c_steps) * (0.35 + pace_step_vp)

		if float(end_res.get("hazard", 0.0)) >= haz_step_c and int(sim["chaos_track"]) < chaos_max_f:
			var h_steps: int = mini(chaos_max_f - int(sim["chaos_track"]), int(floor(float(end_res["hazard"]) / haz_step_c)))
			end_res["hazard"] = float(end_res["hazard"]) - float(h_steps) * haz_step_c
			sim["chaos_track"] = int(sim["chaos_track"]) + h_steps
			sim["exp_val"] = float(sim["exp_val"]) + float(h_steps)
			accum_virtual_vp += float(h_steps) * (0.15 + pace_step_vp)

		var c_toks_end: Dictionary = sim["card_tokens"]
		for raw_bc_e in sim["in_play_blues"]:
			var bce: String = String(raw_bc_e)
			if not engine._cards_by_id.has(bce):
				continue
			var cdef_e: Dictionary = engine._cards_by_id[bce]
			if typeof(cdef_e.get("tokenRedeem", null)) == TYPE_DICTIONARY:
				var tr_e: Dictionary = cdef_e["tokenRedeem"]
				var cur_te: int = int(c_toks_end.get(bce, 0))
				if cur_te >= int(tr_e.get("minTokens", 2)):
					var eff_spt: int = maxi(0, int(tr_e.get("staminaPerToken", 3)))
					var sta_from_t: float = float(cur_te * eff_spt + int(end_pas.get("daily_first_redeem_bonus", 0)))
					var vp_from_t: float = 0.0
					if typeof(cdef_e.get("vp", null)) == TYPE_DICTIONARY and int((cdef_e["vp"] as Dictionary).get("perSelfToken", 0)) > 0:
						var per_st: int = int((cdef_e["vp"] as Dictionary)["perSelfToken"])
						vp_from_t = floor(float(cur_te) / float(per_st)) * float((cdef_e["vp"] as Dictionary).get("multiplier", 1))
					if sta_from_t * 0.21 > vp_from_t:
						c_toks_end[bce] = 0
						end_res["stamina"] = float(end_res["stamina"]) + sta_from_t

		var rem_sta_end: float = float(end_res.get("stamina", 0.0))
		var sa_cfg2: Dictionary = engine._balance.get("standardActions", {})
		var cuddle_cost: float = maxf(4.0, float(int(sa_cfg2.get("cuddleStaminaCost", 12)) - int((end_pas["std_discounts"] as Dictionary).get("cuddle", 0))))
		var cuddle_gain: float = float(sa_cfg2.get("cuddleBondGain", 10))
		var sta_vp_acc: float = rem_sta_end * 0.002

		if horizon_H >= 1:
			var base_liq_rate: float = 0.205
			var has_high_bond_sink: bool = float(sim["bond_vp_slope"]) > 0.06
			if has_high_bond_sink:
				base_liq_rate = maxf(base_liq_rate, minf(0.32, (cuddle_gain * float(sim["bond_vp_slope"])) / cuddle_cost))
				sta_vp_acc += rem_sta_end * base_liq_rate
			else:
				var absorb_cap: float = 16.0 + float(horizon_H) * 21.0
				var tier1_sta: float = minf(rem_sta_end, absorb_cap)
				var tier2_sta: float = clampf(rem_sta_end - absorb_cap, 0.0, 18.0)
				var tier3_sta: float = maxf(0.0, rem_sta_end - absorb_cap - 18.0)
				sta_vp_acc += tier1_sta * base_liq_rate + tier2_sta * 0.115 + tier3_sta * 0.042
		else:
			var max_bond_end: float = float(engine._balance.get("maxBond", 100))
			if float(sim["bond_vp_slope"]) > 0.04 and float(sim["bond"]) < max_bond_end:
				var max_cuddles: float = ceil((max_bond_end - float(sim["bond"])) / maxf(1.0, cuddle_gain))
				var used_cuddle_sta: float = minf(rem_sta_end, max_cuddles * cuddle_cost)
				var c_rate: float = minf(0.40, (cuddle_gain * float(sim["bond_vp_slope"])) / cuddle_cost)
				sta_vp_acc += used_cuddle_sta * c_rate
				rem_sta_end -= used_cuddle_sta
			sta_vp_acc += minf(rem_sta_end, 18.0) * 0.08

		terminal_liquid_vp = (
			sta_vp_acc
			+ float(end_res.get("psy", 0.0)) * float(end_pas["psy_rate"]) * (0.105 if horizon_H >= 1 else 0.02)
			+ float(end_res.get("trust", 0.0)) * float(end_pas["trust_rate"]) * (0.105 if horizon_H >= 1 else 0.02)
			+ float(end_res.get("clue", 0.0)) * (0.135 if horizon_H >= 1 else 0.02)
			+ float(end_res.get("hazard", 0.0)) * (0.095 if horizon_H >= 1 else 0.02)
		)

	var cards_vp: float = _sim_calculate_terminal_cards_vp(engine, sim)
	var awards_vp: float = _sim_estimate_funded_awards_vp(engine, sim, pace_ctx)
	var bond_opt_vp: float = _sim_evaluate_terminal_bond_option_vp(engine, sim, horizon_H)
	var total_vp: float = (
		float(sim["exp_val"])
		+ float(sim["map_vp"])
		+ float(sim["outside_vp"])
		+ float(sim["milestone_vp"])
		+ cards_vp
		+ awards_vp
		+ bond_opt_vp
		+ accum_virtual_vp
		+ terminal_liquid_vp
		+ float(end_pas["extra_custom_pas_score"])
	)

	for u_cid in unplayed:
		scheduled_day[String(u_cid)] = -1

	return {
		"total_vp": total_vp,
		"s_by_day": s_by_day,
		"unscheduled_u": unplayed,
		"scheduled_day": scheduled_day,
		"end_sim": sim,
		"cards_vp": cards_vp,
		"virtual_vp": accum_virtual_vp
	}


func _sim_evaluate_terminal_bond_option_vp(engine: WhiteRoomEngine, sim: Dictionary, horizon_H: int) -> float:
	var end_b: float = float(sim["bond"])
	var opt_vp: float = 0.0
	var ms_t: int = int(sim.get("bond_ms_target", 0))
	var ms_v: float = float(sim.get("bond_ms_vp", 0.0))
	if ms_t > 0 and end_b >= 50.0:
		var net_ms: float = maxf(0.0, ms_v - 8.0 * 0.21)
		if end_b >= float(ms_t):
			opt_vp += net_ms * 0.65
		elif horizon_H >= 1:
			opt_vp += net_ms * clampf((end_b - 50.0) / maxf(1.0, float(ms_t) - 50.0), 0.0, 1.0) * 0.35
	if horizon_H >= 1 and end_b <= 10.0:
		var pool_o: Dictionary = _get_pool_model(engine)
		var low_wing_prob: float = float(pool_o.get("compromise_card_prob", 0.06)) + float(pool_o.get("rebound_card_prob", 0.02)) * 1.5
		opt_vp += float(mini(3, horizon_H)) * low_wing_prob * 1.8 * (1.0 - end_b / 12.0)
	return opt_vp


func _sim_estimate_funded_awards_vp(engine: WhiteRoomEngine, sim: Dictionary, pace_ctx: Dictionary) -> float:
	var funded_list: Array = engine.state.get("fundedAwards", [])
	if funded_list.is_empty():
		return 0.0
	var is_solo: bool = String(engine.state.get("mode", "vs_ai")) == "solo"
	var opp_end_metrics: Dictionary = pace_ctx.get("opp_end_metrics", {})
	var tau: float = maxf(1.2, float(pace_ctx.get("award_uncertainty", 2.0)))
	var sum_aw_vp: float = 0.0

	for raw_fa in funded_list:
		if typeof(raw_fa) != TYPE_DICTIONARY:
			continue
		var aid: String = String((raw_fa as Dictionary).get("awardId", ""))
		if not engine._awards_by_id.has(aid):
			continue
		var adef: Dictionary = engine._awards_by_id[aid]
		var metric: String = String(adef.get("metric", ""))
		var first_vp: float = float(adef.get("firstPlaceVp", 4))
		var my_v: float = _sim_get_metric_value(engine, sim, metric)
		if is_solo:
			var th: float = float(adef.get("soloThreshold", 1))
			if my_v >= th:
				sum_aw_vp += first_vp
			else:
				sum_aw_vp += first_vp * clampf(my_v / maxf(1.0, th), 0.0, 0.7) * 0.4
		else:
			var opp_v: float = float(opp_end_metrics.get(metric, 0.0))
			var eff_diff: float = my_v - opp_v
			if metric == "autonomy_seats" and eff_diff >= 2.0:
				# 长袖善舞（aw_seats）领先 >=2 席时胜率已锁定，封顶边际斜率防止继续无意义堆席位
				eff_diff = 2.0
			var scale_m: float = 12.0 if (metric == "bond_value" or metric == "sanity_value") else (3.5 if metric == "exp_value" else 1.6)
			var funded_by_pid: String = String((raw_fa as Dictionary).get("fundedByPlayerId", ""))
			var tie_bias: float = 0.25 if funded_by_pid == String(sim["pid"]) else (-0.25 if not funded_by_pid.is_empty() else 0.0)
			var z: float = (eff_diff + tie_bias) / (tau * scale_m * 0.55)
			var p_win: float = 1.0 / (1.0 + exp(-clampf(z, -8.0, 8.0)))
			if my_v <= 0.01 and opp_v <= 0.01:
				sum_aw_vp += 0.0
			else:
				# 严格双人零和折算：我赢净拉 +W 分差，对手赢净亏 -W 分差，杜绝 55% 五五开时花体力替对手开奖
				sum_aw_vp += first_vp * (2.0 * p_win - 1.0)
	return sum_aw_vp


# ==================== 第三层：内生完赛节奏偏导与双人零和博弈控制器 ====================

func _remaining_track_steps(engine: WhiteRoomEngine) -> int:
	var tracks: Dictionary = engine.state.get("tracks", {})
	var r_rem: int = maxi(0, engine.get_route_max() - int(tracks.get("route", 0)))
	var a_rem: int = maxi(0, engine.get_authority_max() - int(tracks.get("authority", 0)))
	var c_rem: int = maxi(0, engine.get_chaos_max() - int(tracks.get("chaos", 0)))
	return r_rem + a_rem + c_rem


func _must_reserve_route_clues_for_player(engine: WhiteRoomEngine, pid: String) -> int:
	var tracks: Dictionary = engine.state.get("tracks", {})
	if int(tracks.get("route", 0)) < engine.get_route_max() and not engine.get_legal_map_nodes(pid, false).is_empty():
		return int(engine._balance.get("advanceRouteClueCost", 4))
	return 0


func _simulate_opponent_fair_belief(engine: WhiteRoomEngine, opp_p: Dictionary, s_ref: Dictionary, horizon_H: int) -> Dictionary:
	var opp_sim: Dictionary = _make_sim_state(engine, opp_p, s_ref, [])
	var base_res: Dictionary = _run_portfolio_scheduler(engine, opp_sim, [], horizon_H, {"track_step_pace_vp": 0.0})
	var end_sim: Dictionary = base_res["end_sim"]
	var end_pas: Dictionary = _compile_sim_passives(engine, end_sim)

	# 基于对手公开手牌张数 + 公开在场蓝卡减费/触发器，零作弊估算对手未知手牌流的跨天转化收益
	var pub_hc: int = int(opp_p.get("publicHandCount", (opp_p.get("hand", []) as Array).size()))
	var pool: Dictionary = _get_pool_model(engine)
	var all_probs: Dictionary = pool.get("all_tag_prob", {})
	var avg_disc: float = float(end_pas["global_discount"])
	var td: Dictionary = end_pas["tag_discounts"]
	for tk in td.keys():
		avg_disc += float(all_probs.get(String(tk), 0.1)) * float(td[tk])
	for raw_rule in end_pas["any_tag_discounts"]:
		var rule: Dictionary = raw_rule
		avg_disc += _prob_any_tag_in_pool(pool, rule.get("tags", [])) * float(rule.get("amount", 0))

	var avg_eff_cost: float = maxf(4.5, float(pool.get("avg_cost", 11.8)) - avg_disc)
	var opp_attrs: Dictionary = opp_p.get("attributes", {})
	var daily_buy_pow: float = (
		float(opp_p.get("expValue", 20))
		+ float(opp_attrs.get("physique", 0))
		+ float(opp_attrs.get("compute", 0)) * float(end_pas["psy_rate"])
		+ float(opp_attrs.get("charm", 0)) * float(end_pas["trust_rate"])
		+ float((opp_p.get("inPlayBlues", []) as Array).size()) * 1.35
	)
	var cur_res: Dictionary = opp_p.get("resources", {})
	var total_pow: float = (
		float(cur_res.get("stamina", 0))
		+ float(cur_res.get("psy", 0)) * float(end_pas["psy_rate"])
		+ float(cur_res.get("trust", 0)) * float(end_pas["trust_rate"])
		+ float(horizon_H) * daily_buy_pow
	)
	var card_supply: float = float(pub_hc) + float(horizon_H) * (1.8 + 0.22 * float((opp_p.get("inPlayBlues", []) as Array).size()))
	var playable_unknown_cards: float = minf(card_supply * 0.78, total_pow / avg_eff_cost)

	var per_card_draw_eq: float = _expected_free_draw_vp(engine, end_sim, end_pas, maxi(0, horizon_H - 1))
	var unknown_hand_vp: float = playable_unknown_cards * (0.58 + 0.42 * per_card_draw_eq)

	# 同步推进对手预测终局奖项指标（供零和奖项开启胜率预判）
	var perm_ratio: float = 1.0 - float(pool.get("red_ratio", 0.22))
	var perm_added: float = playable_unknown_cards * perm_ratio
	var end_tags: Dictionary = end_sim["tags"]
	var perm_probs: Dictionary = pool.get("perm_tag_prob", {})
	for tk2 in perm_probs.keys():
		var ts2: String = String(tk2)
		end_tags[ts2] = int(round(float(end_tags.get(ts2, 0)) + perm_added * float(perm_probs[tk2]) * 1.25))
	end_sim["in_play_greens_cnt"] = int(end_sim["in_play_greens_cnt"]) + int(round(perm_added * 0.65))
	end_sim["settled_events_cnt"] = int(end_sim["settled_events_cnt"]) + int(round(playable_unknown_cards * float(pool.get("red_ratio", 0.22))))

	var metrics: Dictionary = {}
	for raw_aw in engine._balance.get("awards", []):
		if typeof(raw_aw) == TYPE_DICTIONARY:
			var m_key: String = String((raw_aw as Dictionary).get("metric", ""))
			if not m_key.is_empty():
				metrics[m_key] = _sim_get_metric_value(engine, end_sim, m_key)

	return {
		"total_vp": float(base_res["total_vp"]) + unknown_hand_vp,
		"end_sim": end_sim,
		"metrics": metrics
	}


func _build_pace_and_opponent_context(engine: WhiteRoomEngine, my_pid: String) -> Dictionary:
	var rem_steps: int = _remaining_track_steps(engine)
	var is_solo: bool = String(engine.state.get("mode", "vs_ai")) == "solo"
	var cur_day: int = int(engine.state.get("day", 1))
	var daily_vel: float = 4.4 if is_solo else 5.2

	var player: Dictionary = engine.get_player(my_pid)
	var opp_id: String = _other_pid_from_state(engine.state, my_pid)
	var opp_p: Dictionary = engine.get_player(opp_id) if not opp_id.is_empty() else {}

	var p_res: Dictionary = player.get("resources", {})
	var o_res: Dictionary = opp_p.get("resources", {})
	var ready_track_pushes: float = (
		floor(float(p_res.get("clue", 0)) / 4.0)
		+ floor(float(p_res.get("hazard", 0)) / 4.0)
		+ floor(float(o_res.get("clue", 0)) / 4.0)
		+ floor(float(o_res.get("hazard", 0)) / 4.0)
	)
	var eff_rem: float = maxf(0.0, float(rem_steps) - ready_track_pushes * 0.45)

	var horizon_H: int = 0
	if rem_steps > 0:
		if not is_solo and (rem_steps <= 2 or (rem_steps == 3 and not bool(opp_p.get("passedToday", true)) and ready_track_pushes >= 2.0)):
			horizon_H = 0
		else:
			var raw_h: int = maxi(1, int(round(eff_rem / daily_vel)))
			var max_rem_d: int = maxi(0, int(engine._balance.get("soloMaxDays", 10)) - cur_day) if is_solo else maxi(1, 10 - cur_day)
			horizon_H = clampi(raw_h, 1, maxi(1, mini(6, max_rem_d)))

	var hand_cids: Array = player.get("hand", [])
	var pace_hand: Array = hand_cids.slice(0, MAX_LEAF_PORTFOLIO_CARDS) if hand_cids.size() > MAX_LEAF_PORTFOLIO_CARDS else hand_cids
	var pace_h: int = mini(3, horizon_H)
	var my_sim_base: Dictionary = _make_sim_state(engine, player, engine.state, pace_hand)
	var neutral_ctx: Dictionary = {"track_step_pace_vp": 0.0, "opp_end_metrics": {}, "award_uncertainty": 1.4 + 0.55 * float(horizon_H)}

	var opp_h0: Dictionary = {"total_vp": 0.0, "metrics": {}}
	var opp_h1: Dictionary = {"total_vp": 0.0, "metrics": {}}
	if not is_solo and not opp_p.is_empty():
		opp_h0 = _simulate_opponent_fair_belief(engine, opp_p, engine.state, pace_h)
		opp_h1 = _simulate_opponent_fair_belief(engine, opp_p, engine.state, pace_h + 1)
		neutral_ctx["opp_end_metrics"] = opp_h0["metrics"]

	var self_h0: Dictionary = _run_portfolio_scheduler(engine, my_sim_base, pace_hand, pace_h, neutral_ctx)
	var self_h1: Dictionary = _run_portfolio_scheduler(engine, my_sim_base, pace_hand, pace_h + 1, neutral_ctx)

	var pace_deriv: float = 0.0
	var track_step_pace_vp: float = 0.0
	if is_solo:
		var solo_max_d: int = int(engine._balance.get("soloMaxDays", 10))
		var slack_days: int = solo_max_d - (cur_day + horizon_H)
		if slack_days <= 0:
			track_step_pace_vp = 0.75
		elif slack_days == 1:
			track_step_pace_vp = 0.25
		else:
			track_step_pace_vp = -0.15
	else:
		var diff_h0: float = float(self_h0["total_vp"]) - float(opp_h0["total_vp"])
		var diff_h1: float = float(self_h1["total_vp"]) - float(opp_h1["total_vp"])
		pace_deriv = diff_h1 - diff_h0
		track_step_pace_vp = clampf(-pace_deriv / daily_vel, -0.75, 1.45)
		var deck_left_now: int = _get_public_deck_avail(engine)
		# 当已建立显著胜势或进入第 7 天后/牌库见底时，赋予推轨足够越过标准行动体力成本的关门紧迫度，杜绝双方不推轨死局
		if diff_h0 >= 22.0 and cur_day >= 6:
			track_step_pace_vp = maxf(track_step_pace_vp, 2.35)
		elif diff_h0 >= 10.0 and rem_steps <= 8:
			track_step_pace_vp = maxf(track_step_pace_vp, 1.85)
		if cur_day >= 7 or deck_left_now <= 16:
			track_step_pace_vp = maxf(track_step_pace_vp, 2.45 + 0.35 * float(maxi(0, cur_day - 7)))

	var opp_pub_hc: int = int(opp_p.get("publicHandCount", (opp_p.get("hand", []) as Array).size())) if not opp_p.is_empty() else 0
	var uncertainty: float = 1.15 + 0.48 * float(horizon_H) + 0.08 * float(mini(12, opp_pub_hc))

	return {
		"horizon_H": horizon_H,
		"rem_steps": rem_steps,
		"pace_deriv": pace_deriv,
		"track_step_pace_vp": track_step_pace_vp,
		"opp_id": opp_id,
		"opp_passed": bool(opp_p.get("passedToday", true)) if not opp_p.is_empty() else true,
		"opp_end_metrics": opp_h0.get("metrics", {}),
		"opp_projected_vp": float(opp_h0.get("total_vp", 0.0)),
		"award_uncertainty": uncertainty
	}


# ==================== 第四层：日内 2 动微回合战术树搜索 ====================

func _fork_blind_virtual_engine(src_engine: WhiteRoomEngine, viewer_pid: String) -> WhiteRoomEngine:
	var deck_avail: int = _get_public_deck_avail(src_engine)
	var disc_avail: int = src_engine.sim_blind_discard_avail if src_engine.sim_blind_mode else (src_engine.state.get("discardPile", []) as Array).size()
	var fair_s: Dictionary = build_fair_virtual_state(src_engine.state, viewer_pid, true)
	var sim: WhiteRoomEngine = src_engine.fork_for_simulation(fair_s, true, deck_avail, disc_avail)
	var opp_id: String = _other_pid_from_state(src_engine.state, viewer_pid)
	if not opp_id.is_empty():
		var src_opp: Dictionary = src_engine.get_player(opp_id)
		var sim_opp: Dictionary = sim.get_player(opp_id)
		if not src_opp.is_empty() and not sim_opp.is_empty():
			sim_opp["publicHandCount"] = int(src_opp.get("publicHandCount", (src_opp.get("hand", []) as Array).size()))
	return sim


func _simulate_action_and_resolve_prompts(sim_eng: WhiteRoomEngine, pid: String, act: Dictionary, pre_pace_ctx: Dictionary = {}) -> bool:
	var res: Dictionary = _execute_raw_action(sim_eng, pid, act)
	if not bool(res.get("ok", false)):
		return false
	var guard: int = 0
	while sim_eng.get_pending_prompt() != null and guard < 10:
		guard += 1
		var raw_pr: Variant = sim_eng.get_pending_prompt()
		if typeof(raw_pr) != TYPE_DICTIONARY:
			break
		var pr: Dictionary = raw_pr
		var pr_pid: String = String(pr.get("player_id", pr.get("playerId", "")))
		if pr_pid != pid:
			break
		var pr_dec: Dictionary = _decide_prompt(sim_eng, sim_eng.get_player(pid), pr, pre_pace_ctx)
		if not bool(pr_dec.get("valid", false)):
			break
		var r_pr: Dictionary = sim_eng.resolve_pending_prompt(pr_dec.get("payload", {}))
		if not bool(r_pr.get("ok", false)):
			break
	return sim_eng.get_pending_prompt() == null


func _pick_best_map_node_for_player(engine: WhiteRoomEngine, player: Dictionary, valid_node_ids: Array, pace_ctx: Dictionary) -> String:
	if valid_node_ids.is_empty():
		return ""
	var best_nid: String = String(valid_node_ids[0])
	var best_sc: float = -1e9
	var my_sim: Dictionary = _make_sim_state(engine, player, engine.state, player.get("hand", []))
	var pas: Dictionary = _compile_sim_passives(engine, my_sim)
	var rem_h: int = int(pace_ctx.get("horizon_H", 2))
	var opp_id: String = String(pace_ctx.get("opp_id", ""))
	var opp_legal: Array = engine.get_legal_map_nodes(opp_id, false) if (not opp_id.is_empty() and not bool(pace_ctx.get("opp_passed", true))) else []
	var owners: Dictionary = engine.state.get("mapNodeOwners", {})

	for raw_nid in valid_node_ids:
		var nid: String = String(raw_nid)
		if not engine._map_nodes_by_id.has(nid):
			continue
		var ndef: Dictionary = engine._map_nodes_by_id[nid]
		var ring: int = int(ndef.get("ring", 1))
		var san_cost: int = engine.get_map_node_sanity_cost(nid, 0)
		var sc: float = float(ndef.get("vp", 0))
		if ndef.has("reward") and typeof(ndef["reward"]) == TYPE_DICTIONARY:
			sc += _sim_apply_or_eval_effect(engine, my_sim, pas, ndef["reward"], "", rem_h, pace_ctx, false)
		if san_cost > 0:
			sc += _marginal_vital_or_token_vp(engine, my_sim, pas, "", -float(san_cost), 0.0, 0.0, rem_h)

		# 向中枢推进连通性加分 + 双人公共节点抢占价值
		for nb in ndef.get("neighbors", []):
			var nbs: String = String(nb)
			if not owners.has(nbs) and engine._map_nodes_by_id.has(nbs):
				var nb_ring: int = int(engine._map_nodes_by_id[nbs].get("ring", 1))
				if nb_ring == 3:
					sc += 0.42
				elif nb_ring == 2 and ring == 1:
					sc += 0.18
		if opp_legal.has(nid) and (ring >= 2 or float(ndef.get("vp", 0)) > 0.0):
			sc += 0.55 + float(ndef.get("vp", 0)) * 0.45

		if sc > best_sc:
			best_sc = sc
			best_nid = nid
	return best_nid


func _compute_blind_events_net_vp(sim_eng: WhiteRoomEngine, my_pid: String, my_sim: Dictionary, pas: Dictionary, rem_h: int) -> float:
	if sim_eng.sim_blind_events.is_empty():
		return 0.0
	var unit_draw: float = _expected_free_draw_vp(sim_eng, my_sim, pas, rem_h)
	var net_vp: float = 0.0
	for ev in sim_eng.sim_blind_events:
		var ev_pid: String = String(ev.get("pid", ""))
		var kind: String = String(ev.get("kind", ""))
		var cnt: int = int(ev.get("count", 0))
		if cnt <= 0:
			continue
		var v: float = 0.0
		match kind:
			"draw":
				v = float(cnt) * unit_draw
			"look_top":
				v = unit_draw * (1.0 + 0.24 * log(float(maxi(1, cnt))))
			"salvage":
				v = _expected_salvage_vp(sim_eng, my_sim, pas, rem_h, cnt)
			"looting":
				v = float(cnt) * maxf(0.24, unit_draw * 0.45)
			"peek_buy":
				var b_cost: float = float(sim_eng._balance.get("cardBuyCost", 3))
				if float((my_sim["res"] as Dictionary).get("stamina", 0.0)) >= b_cost:
					v = maxf(0.10, unit_draw - b_cost * _estimate_unit_sta_vp(rem_h)) * minf(float(cnt), 1.4)
		if ev_pid == my_pid:
			net_vp += v
		elif not ev_pid.is_empty():
			net_vp -= v * 0.85
	return net_vp


func _tactical_leaf_horizon(engine: WhiteRoomEngine, player: Dictionary, pace_ctx: Dictionary) -> int:
	if _remaining_track_steps(engine) <= 0:
		return 0
	var base_h: int = int(pace_ctx.get("horizon_H", 2))
	var blues_cnt: int = (player.get("inPlayBlues", []) as Array).size()
	if blues_cnt >= 16:
		return mini(MAX_TACTICAL_LEAF_HORIZON, base_h)
	if blues_cnt >= 9:
		return mini(3, base_h)
	return mini(4, base_h)


func _filter_hand_with_exclusions(raw_hand: Array, excluded_cids: Dictionary) -> Array:
	if excluded_cids.is_empty():
		return raw_hand
	var out: Array = []
	for raw_c in raw_hand:
		var cs: String = String(raw_c)
		if not excluded_cids.has(cs):
			out.append(cs)
	return out


func _evaluate_tactical_leaf(
	sim_eng: WhiteRoomEngine,
	my_pid: String,
	pace_ctx: Dictionary,
	excluded_hand_cids: Dictionary,
	fixed_leaf_h: int
) -> float:
	var me: Dictionary = sim_eng.get_player(my_pid)
	if me.is_empty():
		return -1e9
	var eval_hand: Array = _filter_hand_with_exclusions(me.get("hand", []), excluded_hand_cids)
	var rem_now: int = _remaining_track_steps(sim_eng)
	var eff_h: int = 0 if rem_now <= 0 else fixed_leaf_h
	var my_sim: Dictionary = _make_sim_state(sim_eng, me, sim_eng.state, eval_hand)
	var pas: Dictionary = _compile_sim_passives(sim_eng, my_sim)
	var sched: Dictionary = _run_portfolio_scheduler(sim_eng, my_sim, eval_hand, eff_h, pace_ctx)
	var val: float = float(sched["total_vp"])

	# 加上盲抽虚拟事件净期望收益（含扣除喂给对手常驻席位的零和损失）
	val += _compute_blind_events_net_vp(sim_eng, my_pid, my_sim, pas, int(pace_ctx.get("horizon_H", eff_h)))

	# 奖项零和净收益校准：对本步新开启的奖项按双方预测终局指标算零和净分差
	var opp_id: String = String(pace_ctx.get("opp_id", ""))
	if not opp_id.is_empty() and String(sim_eng.state.get("mode", "vs_ai")) != "solo":
		var opp_p: Dictionary = sim_eng.get_player(opp_id)
		if not opp_p.is_empty():
			# 终局防自杀关门：若本步主动推满最后一格越狱轨导致本夜立即完赛，但我方预计终局分落后对手实时分，严厉拒止替对手关门
			if int(pace_ctx.get("rem_steps", 0)) > 0 and rem_now == 0:
				var live_scs: Array[Dictionary] = sim_eng.compute_all_scores()
				var opp_live_vp: float = 0.0
				for lsc in live_scs:
					if String(lsc.get("player_id", "")) == opp_id:
						opp_live_vp = float(lsc.get("total_vp", 0))
						break
				var opp_buf: float = 0.0 if bool(opp_p.get("passedToday", false)) else 2.5
				if val <= opp_live_vp + opp_buf:
					val -= 16.0

			# 防喂混乱轨先手奖励：若回合已交给未停手对手，且混乱恰好停在未领奖励格前 1 格
			if sim_eng.get_active_player_id() == opp_id and not bool(opp_p.get("passedToday", false)):
				var cur_chaos: int = int((sim_eng.state.get("tracks", {}) as Dictionary).get("chaos", 0))
				var cl_steps: Array = sim_eng.state.get("claimedChaosSteps", [])
				var opp_res: Dictionary = opp_p.get("resources", {})
				var opp_can_chaos: bool = int(opp_res.get("hazard", 0)) >= int(sim_eng._balance.get("advanceChaosHazardCost", 4)) or int(opp_res.get("stamina", 0)) >= 14 or int(opp_p.get("publicHandCount", 0)) >= 2
				if opp_can_chaos:
					for raw_cb in sim_eng._balance.get("chaosTrackBonuses", []):
						var b_step: int = int((raw_cb as Dictionary).get("step", -1))
						if cur_chaos == b_step - 1 and not cl_steps.has(b_step):
							val -= 1.15
							break

	return val


func _compute_action_axiom_bonus(
	engine: WhiteRoomEngine,
	player: Dictionary,
	act: Dictionary,
	is_first_subaction: bool,
	rem_turn_actions: int,
	s0_set: Dictionary,
	pace_ctx: Dictionary
) -> float:
	var bonus: float = 0.0
	var kind: String = String(act.get("kind", ""))
	var target_id: String = String(act.get("id", act.get("node_id", "")))
	var opp_active: bool = not bool(pace_ctx.get("opp_passed", true)) and String(engine.state.get("mode", "vs_ai")) != "solo"
	var opp_id: String = String(pace_ctx.get("opp_id", ""))
	var opp_p: Dictionary = engine.get_player(opp_id) if not opp_id.is_empty() else {}

	# 公理一：信息优先公理（低成本/零成本看牌与抽牌排在不可逆花钱动作之前）
	if is_first_subaction and rem_turn_actions >= 2:
		if kind == "role_action":
			var rdef: Dictionary = engine._roles_by_id.get(target_id, {})
			if _effect_reveals_hidden_info(rdef.get("activeAction", rdef.get("roleAction", {}))):
				bonus += 0.32
		elif kind == "blue_action" and engine._cards_by_id.has(target_id):
			var ba: Dictionary = engine._cards_by_id[target_id].get("blueAction", {})
			if _effect_reveals_hidden_info(ba):
				bonus += 0.30
		elif kind == "visit_panel" and engine._panels_by_id.has(target_id):
			var rt: String = String(engine._panels_by_id[target_id].get("trackRewardType", ""))
			if (rt == "draw" or rt == "salvage") and String(act.get("pay_mode", "")) != "stamina":
				bonus += 0.26

	# 公理二：公共抢位优先公理（对手未停手且同样可抢的高游标面板、院外坐标、最后席位与里程碑名额）
	if opp_active and not opp_p.is_empty():
		var opp_res: Dictionary = opp_p.get("resources", {})
		if kind == "visit_panel" and engine._panels_by_id.has(target_id):
			var p_info: Dictionary = engine.get_panel_action_info(String(player["id"]), target_id)
			var opp_lim: int = engine.get_player_autonomy_limit(opp_id)
			var opp_can_v: bool = int(opp_p.get("autonomyUsedToday", 0)) < opp_lim and (int(opp_res.get("opp", 0)) >= 1 or int(opp_res.get("trust", 0)) >= 3 or int(opp_res.get("stamina", 0)) >= 10)
			if opp_can_v and int(p_info.get("effective_cursor", 0)) >= 3:
				bonus += 0.22 + 0.08 * float(int(p_info.get("effective_cursor", 3)) - 2)
		elif kind == "build_seat" and engine._panels_by_id.has(target_id):
			var p_info2: Dictionary = engine.get_panel_action_info(String(player["id"]), target_id)
			var seats_left: int = int(p_info2.get("max_seats", 2)) - (p_info2.get("seats", []) as Array).size()
			if seats_left == 1:
				bonus += 0.38
		elif kind == "explore_outside":
			var opp_chk: Dictionary = engine.can_explore_outside_node(opp_id, target_id)
			if bool(opp_chk.get("tag_met", false)) and int(opp_chk.get("current_clues", 0)) + 2 >= int(opp_chk.get("clue_cost", 6)):
				bonus += float(opp_chk.get("vp", 2)) * 0.72
		elif kind == "claim_milestone":
			var claimed_cnt: int = (engine.state.get("claimedMilestones", []) as Array).size()
			var max_ms: int = int(engine._balance.get("maxClaimedMilestones", 3))
			var mdef: Dictionary = engine._milestones_by_id.get(target_id, {})
			var opp_m_val: int = engine._get_milestone_metric_value(engine.state, opp_p, String(mdef.get("metric", "")))
			var m_target: int = engine._get_milestone_target(engine.state, mdef)
			var opp_threat: bool = (claimed_cnt >= max_ms - 1 and int(opp_res.get("stamina", 0)) >= 6) or (opp_m_val >= m_target and int(opp_res.get("stamina", 0)) >= 6)
			if opp_threat:
				bonus += 1.65

	# 公理三：私人出牌拓扑序公理（先拍减费/触发器蓝卡，再拍吃减费与触发的后续牌）
	if kind == "play_card" and engine._cards_by_id.has(target_id):
		var schema: Dictionary = _analyze_card_schema(engine, target_id)
		if s0_set.has(target_id):
			bonus += 0.14
		if is_first_subaction and int(schema.get("tier", 2)) == 0:
			var cdef: Dictionary = engine._cards_by_id[target_id]
			var pas_c: Dictionary = cdef.get("passive", {}) if typeof(cdef.get("passive", null)) == TYPE_DICTIONARY else {}
			var syn_hits: int = 0
			for raw_h in player.get("hand", []):
				var hc: String = String(raw_h)
				if hc == target_id or not engine._cards_by_id.has(hc):
					continue
				var h_tags: Array = engine._cards_by_id[hc].get("tags", [])
				if int(pas_c.get("globalCardDiscount", 0)) > 0:
					syn_hits += 1
				elif pas_c.has("tagDiscounts") and typeof(pas_c["tagDiscounts"]) == TYPE_DICTIONARY:
					for tk in (pas_c["tagDiscounts"] as Dictionary).keys():
						if h_tags.has(String(tk)):
							syn_hits += 1
							break
				elif pas_c.has("anyTagDiscounts") and typeof(pas_c["anyTagDiscounts"]) == TYPE_ARRAY:
					for raw_r in pas_c["anyTagDiscounts"]:
						if typeof(raw_r) == TYPE_DICTIONARY:
							for rtg in (raw_r as Dictionary).get("tags", []):
								if h_tags.has(String(rtg)):
									syn_hits += 1
									break
				elif pas_c.has("onPlayTagTriggers") and typeof(pas_c["onPlayTagTriggers"]) == TYPE_ARRAY:
					for raw_t in pas_c["onPlayTagTriggers"]:
						if typeof(raw_t) == TYPE_DICTIONARY:
							for ttg in (raw_t as Dictionary).get("tags", []):
								if h_tags.has(String(ttg)):
									syn_hits += 1
									break
			if syn_hits > 0:
				bonus += minf(0.48, 0.16 * float(syn_hits))

	# 防巨款空过公理：当体力 > 42 时积极将过剩现金转化为里程碑、优势奖项与标准行动推轨
	var cur_sta_ax: int = int((player.get("resources", {}) as Dictionary).get("stamina", 0))
	if cur_sta_ax > 42:
		if kind == "claim_milestone":
			bonus += 0.85
		elif kind == "fund_award":
			bonus += 0.65
		elif kind == "standard_action" and (target_id == "scout_route" or target_id == "cooperate_exp" or target_id == "sabotage" or target_id == "act_cute"):
			bonus += 0.55

	return bonus


func _build_smart_payment_plans_for_card(engine: WhiteRoomEngine, player: Dictionary, cid: String, chk: Dictionary) -> Array:
	var pid: String = String(player["id"])
	var auto_p: Dictionary = chk.get("auto_plan", {})
	var plans: Array = [auto_p]

	# 若存在尚未发动且需要异能或信任的主动技能，同时体力充裕，额外提供保留技能燃料的支付方案
	var psy_used: int = int(auto_p.get("psy", 0))
	var trust_used: int = int(auto_p.get("trust", 0))
	var p_res: Dictionary = player.get("resources", {})
	if psy_used > 0:
		var need_reserve_psy: int = 0
		for sk in engine.get_activatable_skills(pid):
			if bool(sk.get("ok", false)) and not bool(sk.get("used_today", false)):
				var eff_s: Dictionary = sk.get("effect", {}) if typeof(sk.get("effect", null)) == TYPE_DICTIONARY else {}
				var rsp_s: Dictionary = eff_s.get("resourcesSpend", {}) if typeof(eff_s.get("resourcesSpend", null)) == TYPE_DICTIONARY else {}
				if int(rsp_s.get("psy", 0)) > 0:
					need_reserve_psy = maxi(need_reserve_psy, int(rsp_s["psy"]))
		var cur_psy: int = int(p_res.get("psy", 0))
		if need_reserve_psy > 0 and (cur_psy - psy_used) < need_reserve_psy:
			var alt_psy: int = maxi(0, cur_psy - need_reserve_psy)
			var alt_res: Dictionary = engine.compute_payment_plan(pid, cid, alt_psy, trust_used)
			if bool(alt_res.get("ok", false)):
				plans.append(alt_res["plan"])
	return plans


func _generate_tactical_candidates(
	engine: WhiteRoomEngine,
	player: Dictionary,
	pace_ctx: Dictionary,
	root_sched: Dictionary,
	allow_controlled_discard: bool,
	is_depth2: bool = false
) -> Array:
	var pid: String = String(player["id"])
	var scored_cands: Array = []
	var rem_h: int = int(pace_ctx.get("horizon_H", 2))
	var pace_step_vp: float = float(pace_ctx.get("track_step_pace_vp", 0.0))
	var sta_u: float = _estimate_unit_sta_vp(rem_h)

	var my_sim_tmp: Dictionary = _make_sim_state(engine, player, engine.state, player.get("hand", []))
	var pas_tmp: Dictionary = _compile_sim_passives(engine, my_sim_tmp)
	var hsum_tmp: Dictionary = _build_hand_fast_summary(engine, my_sim_tmp, player.get("hand", []))
	var p_res_now: Dictionary = player.get("resources", {})
	var cur_sta_now: int = int(p_res_now.get("stamina", 0))
	var cur_clue_now: int = int(p_res_now.get("clue", 0))
	var rich_cash_mode: bool = cur_sta_now > 42
	var reserve_route_clues: int = _must_reserve_route_clues_for_player(engine, pid)

	# 1. 主动技能（预评分去冗：保留信息揭示技能与净收益最高的 3 项主动技能，避免 30+ 蓝牌时全量分叉）
	var info_skills: Array = []
	var regular_skills: Array = []
	for sk in engine.get_activatable_skills(pid):
		if not bool(sk.get("ok", false)):
			continue
		var sk_kind: String = String(sk.get("kind", ""))
		var sk_id: String = String(sk.get("id", ""))
		if sk_kind == "role_action":
			var rdef_s: Dictionary = engine._roles_by_id.get(sk_id, {})
			var reff_s: Dictionary = rdef_s.get("activeAction", rdef_s.get("roleAction", {})) if typeof(rdef_s.get("activeAction", rdef_s.get("roleAction", null))) == TYPE_DICTIONARY else {}
			var r_sc: float = _sim_eval_effect_readonly(engine, my_sim_tmp, pas_tmp, reff_s, "", rem_h, pace_ctx)
			var act_r: Dictionary = {"kind": "role_action", "id": sk_id}
			if _effect_reveals_hidden_info(reff_s):
				info_skills.append({"act": act_r, "sc": r_sc + 1.8})
			else:
				regular_skills.append({"act": act_r, "sc": r_sc})
		elif sk_kind == "blue_action" and engine._cards_by_id.has(sk_id):
			var ba_s: Dictionary = engine._cards_by_id[sk_id].get("blueAction", {}) if typeof(engine._cards_by_id[sk_id].get("blueAction", null)) == TYPE_DICTIONARY else {}
			var b_sc: float = _sim_eval_effect_readonly(engine, my_sim_tmp, pas_tmp, ba_s, sk_id, rem_h, pace_ctx)
			var act_b: Dictionary = {"kind": "blue_action", "id": sk_id}
			if _effect_reveals_hidden_info(ba_s):
				info_skills.append({"act": act_b, "sc": b_sc + 1.6})
			else:
				regular_skills.append({"act": act_b, "sc": b_sc})

	info_skills.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sc"]) > float(b["sc"])
	)
	regular_skills.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sc"]) > float(b["sc"])
	)
	var max_info_sk: int = mini(2 if not is_depth2 else 1, info_skills.size())
	for idx_i in range(max_info_sk):
		scored_cands.append(info_skills[idx_i])
	var max_reg_sk: int = mini(3 if not is_depth2 else 2, regular_skills.size())
	for idx_r in range(max_reg_sk):
		scored_cands.append(regular_skills[idx_r])

	# 2. 手牌打出（保留 S_0/S_1、蓝卡引擎及最高净收益前 5 张，深度 2 保留前 3 张）
	var playable_cards: Array = []
	var s_day_map: Dictionary = root_sched.get("scheduled_day", {})
	var seen_hand_cid: Dictionary = {}

	for raw_cid in player.get("hand", []):
		var cid: String = String(raw_cid)
		if seen_hand_cid.has(cid) or not engine._cards_by_id.has(cid):
			continue
		seen_hand_cid[cid] = true
		var cdef: Dictionary = engine._cards_by_id[cid]
		var imm_c: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
		# 防昏招守卫一：路线未满且存在可点相邻节点时，禁止用 C155 强迫观念烧穿最后 4 点探路刚需线索
		if reserve_route_clues > 0 and imm_c.has("burstResource") and typeof(imm_c["burstResource"]) == TYPE_DICTIONARY:
			var br_c: Dictionary = imm_c["burstResource"]
			if String(br_c.get("resource", "")) == "clue":
				var b_min_c: int = maxi(1, int(br_c.get("min", 1)))
				if cur_clue_now - b_min_c < reserve_route_clues:
					continue
		if not engine._can_afford_card_dict(player, cdef):
			continue
		if not bool(engine._check_card_requirements(engine.state, player, cdef).get("ok", false)):
			continue
		var chk: Dictionary = engine.can_play_card(pid, cid)
		if not bool(chk.get("ok", false)):
			continue
		var schema: Dictionary = _analyze_card_schema(engine, cid)
		var gross: float = _sim_estimate_card_lifetime_gross_vp(engine, my_sim_tmp, pas_tmp, cid, cdef, schema, rem_h, pace_ctx, player.get("hand", []), hsum_tmp)
		var s_d: int = int(s_day_map.get(cid, 99))
		var tier_c: int = int(schema.get("tier", 2))
		var rank_sc: float = gross - float(chk.get("effective_cost", 0)) * 0.21 + (2.4 if s_d == 0 else (0.9 if s_d == 1 else 0.0)) + (1.8 if tier_c == 0 else (1.0 if tier_c == 1 else 0.0))
		playable_cards.append({"cid": cid, "chk": chk, "rank": rank_sc})

	playable_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["rank"]) > float(b["rank"])
	)

	var max_card_cands: int = mini(5 if not is_depth2 else 3, playable_cards.size())
	for i in range(max_card_cands):
		var item: Dictionary = playable_cards[i]
		var cid_p: String = String(item["cid"])
		var chk_p: Dictionary = item["chk"]
		var rank_p: float = float(item["rank"])
		var t_mode: String = String(chk_p.get("target_mode", "none"))
		var best_node: String = ""
		if t_mode != "none":
			var legal_n: Array = engine.get_legal_map_nodes(pid, t_mode == "map_outer")
			best_node = _pick_best_map_node_for_player(engine, player, legal_n, pace_ctx)
		var plans: Array = _build_smart_payment_plans_for_card(engine, player, cid_p, chk_p) if (i < 2 and not is_depth2) else [chk_p.get("auto_plan", {})]
		for p_idx in range(plans.size()):
			var pl_copy: Dictionary = (plans[p_idx] as Dictionary).duplicate()
			if not best_node.is_empty():
				pl_copy["target_node_id"] = best_node
			scored_cands.append({"act": {"kind": "play_card", "id": cid_p, "plan": pl_copy}, "sc": rank_p - float(p_idx) * 0.15})

	# 3. 院外世界坐标探明（零推轨纯因果力与微奖励）
	for out_st in engine.get_outside_nodes_status(pid):
		if bool(out_st.get("ok", false)):
			var oid_s: String = String(out_st["id"])
			var odef_s: Dictionary = engine._outside_nodes_by_id.get(oid_s, {})
			var out_sc: float = float(odef_s.get("vp", 2)) + _sim_eval_effect_readonly(engine, my_sim_tmp, pas_tmp, odef_s.get("reward", {}), "", rem_h, pace_ctx) - float(odef_s.get("clueCost", 6)) * 0.25 + 1.2
			scored_cands.append({"act": {"kind": "explore_outside", "id": oid_s}, "sc": out_sc})

	# 4. 外围自主面板访问与常驻席位建设（预排截取前 3 访问 + 前 2 建座）
	var panel_visits: Array = []
	var panel_seats: Array = []
	for raw_pdef in engine._balance.get("autonomyPanels", []):
		var pdef_c: Dictionary = raw_pdef
		var pan_id: String = String(pdef_c.get("id", ""))
		var p_info: Dictionary = engine.get_panel_action_info(pid, pan_id)
		if not bool(p_info.get("ok", false)):
			continue
		if bool(p_info.get("can_visit", false)):
			var rt_s: String = String(p_info.get("track_reward_type", ""))
			var skip_empty_salvage: bool = rt_s == "salvage" and _active_public_discard.is_empty() and (not engine.sim_blind_mode or engine.sim_blind_discard_avail <= 0)
			if not skip_empty_salvage:
				var v_eval: Dictionary = _sim_eval_panel_visit(engine, my_sim_tmp, pas_tmp, pdef_c, rem_h, pace_ctx)
				var v_gross: float = float(v_eval["gain_vp"])
				if bool(p_info.get("can_visit_opp", false)):
					panel_visits.append({"act": {"kind": "visit_panel", "id": pan_id, "pay_mode": "opp"}, "sc": v_gross - 0.35})
				elif bool(p_info.get("can_visit_trust", false)):
					panel_visits.append({"act": {"kind": "visit_panel", "id": pan_id, "pay_mode": "trust"}, "sc": v_gross - 1.35})
				if bool(p_info.get("can_visit_stamina", false)) and not bool(p_info.get("can_visit_opp", false)) and int(p_info.get("effective_cursor", 0)) >= 4:
					panel_visits.append({"act": {"kind": "visit_panel", "id": pan_id, "pay_mode": "stamina"}, "sc": v_gross - 10.0 * sta_u})

		if bool(p_info.get("can_build_seat", false)):
			var s_gross: float = _sim_eval_seat_gain_vp(engine, my_sim_tmp, pas_tmp, pdef_c, rem_h, pace_ctx)
			var cur_dist_seats: int = _count_sim_distinct_own_seated_panels(my_sim_tmp)
			var is_dup_target: bool = int((my_sim_tmp["own_seats"] as Dictionary).get(pan_id, 0)) >= 1
			var has_seat_syn: bool = _player_has_dedicated_seat_synergy(engine, my_sim_tmp, pas_tmp)
			if bool(p_info.get("can_build_seat_primary", false)):
				var p_cat_s: String = String(pdef_c.get("category", "person"))
				var p_cost_s: float = float(p_info.get("seat_cost", p_info.get("seat_primary_cost", 4)))
				if p_cat_s == "place" and reserve_route_clues > 0 and float(cur_clue_now) - p_cost_s < float(reserve_route_clues) and cur_dist_seats >= int(pas_tmp["auto_limit"]):
					pass
				else:
					var u_res_s: float = _marginal_resource_vp(engine, my_sim_tmp, pas_tmp, "trust" if p_cat_s == "person" else "clue", rem_h, pace_ctx)
					panel_seats.append({"act": {"kind": "build_seat", "id": pan_id, "pay_mode": "primary"}, "sc": s_gross - p_cost_s * u_res_s})
			elif bool(p_info.get("can_build_seat_stamina", false)) and (rem_h >= 2 or int(p_info.get("seat_stamina_cost", 14)) <= 10):
				if cur_dist_seats < int(pas_tmp["auto_limit"]) or is_dup_target or has_seat_syn:
					panel_seats.append({"act": {"kind": "build_seat", "id": pan_id, "pay_mode": "stamina"}, "sc": s_gross - float(p_info.get("seat_stamina_cost", 14)) * sta_u})

	panel_visits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sc"]) > float(b["sc"])
	)
	panel_seats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sc"]) > float(b["sc"])
	)
	for iv in range(mini(3 if not is_depth2 else 2, panel_visits.size())):
		scored_cands.append(panel_visits[iv])
	for is_idx in range(mini(2 if not is_depth2 else 1, panel_seats.size())):
		scored_cands.append(panel_seats[is_idx])

	# 5. 线索探路与隐患推混乱
	var clue_chk: Dictionary = engine.can_advance_route_with_clues(pid)
	if bool(clue_chk.get("ok", false)):
		var best_r_node: String = _pick_best_map_node_for_player(engine, player, clue_chk.get("valid_node_ids", []), pace_ctx)
		scored_cands.append({"act": {"kind": "clue_route", "node_id": best_r_node}, "sc": 1.1 + pace_step_vp})

	var haz_chk: Dictionary = engine.can_advance_chaos_with_hazards(pid)
	if bool(haz_chk.get("ok", false)):
		scored_cands.append({"act": {"kind": "hazard_chaos"}, "sc": 0.95 + pace_step_vp})

	# 6. 里程碑宣告与终局奖项开启（体力 > 42 时动态放开并降低过剩体力机会成本）
	var eff_cash_sta_u: float = (sta_u * 0.45) if rich_cash_mode else sta_u
	for ms in engine.get_milestones_status(pid):
		if bool(ms.get("ok", false)):
			var ms_sc: float = float(ms.get("vp", 6)) - float(ms.get("stamina_cost", 8)) * eff_cash_sta_u + (1.6 if rich_cash_mode else 0.8)
			scored_cands.append({"act": {"kind": "claim_milestone", "id": String(ms["id"])}, "sc": ms_sc})

	var cur_day: int = int(engine.state.get("day", 1))
	if rem_h <= 2 or cur_day >= 4 or rich_cash_mode:
		var opp_metrics: Dictionary = pace_ctx.get("opp_end_metrics", {})
		var end_self: Dictionary = root_sched.get("end_sim", my_sim_tmp)
		var is_solo_m: bool = String(engine.state.get("mode", "vs_ai")) == "solo"
		for aw in engine.get_awards_status(pid):
			if not bool(aw.get("ok", false)):
				continue
			var metric_a: String = String(aw.get("metric", ""))
			var my_proj: float = _sim_get_metric_value(engine, end_self, metric_a)
			var aw_vp_w: float = float(aw.get("first_place_vp", 6))
			var aw_cost_s: float = float(aw.get("fund_cost", 6))
			if is_solo_m:
				var solo_req_ratio: float = 0.85 if (rich_cash_mode and rem_h >= 2) else 1.0
				if my_proj >= float(aw.get("solo_threshold", 1)) * solo_req_ratio:
					scored_cands.append({"act": {"kind": "fund_award", "id": String(aw["id"])}, "sc": aw_vp_w - aw_cost_s * eff_cash_sta_u})
			else:
				var opp_proj: float = float(opp_metrics.get(metric_a, 0.0))
				if (my_proj > opp_proj or (rich_cash_mode and my_proj >= opp_proj)) and my_proj > 0.0:
					scored_cands.append({"act": {"kind": "fund_award", "id": String(aw["id"])}, "sc": aw_vp_w * 0.78 - aw_cost_s * eff_cash_sta_u})

	# 7. 标准行动（体力 > 42 时动态放开标准行动推轨评估，杜绝怀揣巨款空过）
	var rem_steps_now: int = int(pace_ctx.get("rem_steps", 20))
	var allow_heavy_std_push: bool = rich_cash_mode or pace_step_vp >= 0.35 or rem_steps_now <= 6 or scored_cands.size() <= 2
	for sa_st in engine.get_standard_actions_status(pid):
		if not bool(sa_st.get("ok", false)):
			continue
		var a_key: String = String(sa_st.get("key", ""))
		var sa_cost: float = float(sa_st.get("stamina_cost", 14))
		if a_key == "discard_card":
			continue
		if a_key == "meditate" and int(player.get("sanity", 70)) >= (55 if rich_cash_mode else 32):
			continue
		if (a_key == "scout_route" or a_key == "cooperate_exp" or a_key == "sabotage") and not allow_heavy_std_push and sa_cost >= 12.0:
			continue
		if a_key == "act_cute" and (rem_h < 2 or float((player.get("attributes", {}) as Dictionary).get("freedom", 0)) >= 5.0):
			continue
		if a_key == "scout_route":
			var best_sc_node: String = _pick_best_map_node_for_player(engine, player, engine.get_legal_map_nodes(pid, false), pace_ctx)
			scored_cands.append({"act": {"kind": "standard_action", "id": a_key, "node_id": best_sc_node}, "sc": 1.6 + float(rem_h) * 0.18 + pace_step_vp - sa_cost * eff_cash_sta_u})
		elif a_key == "cuddle":
			scored_cands.append({"act": {"kind": "standard_action", "id": a_key}, "sc": 10.0 * float(my_sim_tmp["bond_vp_slope"]) - sa_cost * 0.08 + 0.5})
		else:
			scored_cands.append({"act": {"kind": "standard_action", "id": a_key}, "sc": 1.15 + float(rem_h) * 0.18 + pace_step_vp - sa_cost * eff_cash_sta_u})

	scored_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["sc"]) > float(b["sc"])
	)

	var blues_in_play_n: int = (player.get("inPlayBlues", []) as Array).size()
	var base_d1_cap: int = 6 if blues_in_play_n >= 24 else MAX_D1_FORK_CANDS
	if rich_cash_mode and not is_depth2:
		base_d1_cap += 2
	var max_total_cands: int = 4 if is_depth2 else base_d1_cap
	var cands: Array = []
	var kept_idx: Dictionary = {}
	var seen_major_kind: Dictionary = {}

	# 先保送高影响类别的榜首代表（体力 > 42 时同步保送奖项与标准行动推轨榜首进入精确搜索）
	for idx_k in range(scored_cands.size()):
		if cands.size() >= max_total_cands:
			break
		var act_k: Dictionary = scored_cands[idx_k]["act"]
		var k_str: String = String(act_k.get("kind", ""))
		var is_major_k: bool = (
			k_str == "play_card"
			or k_str == "explore_outside"
			or k_str == "claim_milestone"
			or k_str == "blue_action"
			or k_str == "role_action"
			or k_str == "visit_panel"
			or (rich_cash_mode and (k_str == "fund_award" or k_str == "standard_action"))
		)
		if is_major_k and not seen_major_kind.has(k_str):
			seen_major_kind[k_str] = true
			kept_idx[idx_k] = true
			cands.append(act_k)

	for idx_fill in range(scored_cands.size()):
		if cands.size() >= max_total_cands:
			break
		if not kept_idx.has(idx_fill):
			cands.append(scored_cands[idx_fill]["act"])

	# 8. 受控解锁式弃牌：仅当弃置未入排程余集 U 中的真废牌（或收官日/有废纸篓加成时的最低保留损失牌）恰好补齐差额解锁第 2 动高价值出牌时生成
	if allow_controlled_discard and not is_depth2 and not (player.get("hand", []) as Array).is_empty():
		var disc_gain: int = engine.get_player_discard_stamina_gain(pid)
		var u_list: Array = root_sched.get("unscheduled_u", [])
		var fodder_pool: Array = []
		for u_c in u_list:
			fodder_pool.append(String(u_c))
		if fodder_pool.is_empty() and (rem_h == 0 or disc_gain >= 2):
			var ranked_fodder: Array = _rank_hand_by_keep_loss(engine, player, pace_ctx)
			for rf in ranked_fodder:
				if float(rf["keep_loss"]) <= (0.35 if rem_h == 0 else 0.42):
					fodder_pool.append(String(rf["id"]))

		if not fodder_pool.is_empty():
			var needed_gaps: Dictionary = {}
			for raw_h_cid in player.get("hand", []):
				var h_cid: String = String(raw_h_cid)
				if fodder_pool.has(h_cid):
					continue
				var chk_h: Dictionary = engine.can_play_card(pid, h_cid)
				if bool(chk_h.get("ok", false)) or not bool(chk_h.get("req_met", false)):
					continue
				var eff_c: int = int(chk_h.get("effective_cost", 0))
				var max_cov: int = int(chk_h.get("max_stamina", 0)) + int(chk_h.get("useful_max_psy", 0)) * int(chk_h.get("psy_rate", 2)) + int(chk_h.get("useful_max_trust", 0)) * int(chk_h.get("trust_rate", 3))
				var sta_gap: int = eff_c - max_cov
				if sta_gap > 0:
					var cards_need: int = int(ceil(float(sta_gap) / float(disc_gain)))
					if cards_need >= 1 and cards_need <= mini(2, fodder_pool.size()):
						needed_gaps[cards_need] = true
			if rem_h == 0 and disc_gain >= 2 and fodder_pool.size() >= 1:
				needed_gaps[mini(2, fodder_pool.size())] = true

			for k_need in needed_gaps.keys():
				var cnt_d: int = int(k_need)
				cands.append({
					"kind": "batch_discard",
					"card_ids": fodder_pool.slice(0, cnt_d)
				})

	return cands


func _try_endgame_lethal_closeout(engine: WhiteRoomEngine, player: Dictionary, pace_ctx: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var rem_tracks: int = _remaining_track_steps(engine)
	if rem_tracks <= 0 or rem_tracks > 4 or String(engine.state.get("mode", "vs_ai")) == "solo":
		return {}
	var opp_id: String = String(pace_ctx.get("opp_id", ""))
	if opp_id.is_empty():
		return {}
	var opp_passed: bool = bool(pace_ctx.get("opp_passed", false))
	var max_my_consecutive: int = 8 if opp_passed else (2 - int(player.get("actionsTakenThisTurn", 0)))
	if rem_tracks > max_my_consecutive + 1:
		return {}

	var sim: WhiteRoomEngine = _fork_blind_virtual_engine(engine, pid)
	var first_act: Dictionary = {}
	var step_guard: int = 0
	while step_guard < max_my_consecutive and sim.get_phase() == "day_action" and sim.get_active_player_id() == pid and _remaining_track_steps(sim) > 0:
		step_guard += 1
		var me_s: Dictionary = sim.get_player(pid)
		var best_push: Dictionary = _pick_fastest_track_push(sim, me_s, pace_ctx)
		if best_push.is_empty():
			break
		if not _simulate_action_and_resolve_prompts(sim, pid, best_push):
			break
		if first_act.is_empty():
			first_act = best_push

	if first_act.is_empty() or _remaining_track_steps(sim) > 0:
		return {}

	var scores: Array[Dictionary] = sim.compute_all_scores()
	var my_vp: int = 0
	var opp_vp: int = 0
	for sc in scores:
		if String(sc.get("player_id", "")) == pid:
			my_vp = int(sc.get("total_vp", 0))
		else:
			opp_vp = maxi(opp_vp, int(sc.get("total_vp", 0)))

	var safety_margin: int = 0 if opp_passed else 3
	if my_vp > opp_vp + safety_margin:
		var out_act: Dictionary = first_act.duplicate(true)
		out_act["valid"] = true
		return out_act
	return {}


func _pick_fastest_track_push(sim_eng: WhiteRoomEngine, player: Dictionary, pace_ctx: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var tracks: Dictionary = sim_eng.state.get("tracks", {})
	var r_rem: int = maxi(0, int(sim_eng._balance.get("routeMax", 12)) - int(tracks.get("route", 0)))
	var a_rem: int = maxi(0, int(sim_eng._balance.get("authorityMax", 8)) - int(tracks.get("authority", 0)))
	var c_rem: int = maxi(0, int(sim_eng._balance.get("chaosMax", 14)) - int(tracks.get("chaos", 0)))

	# 优先用低费推轨手牌（可一牌多推！）
	var best_card_act: Dictionary = {}
	var best_steps: int = 0
	var best_cost: int = 999
	for raw_cid in player.get("hand", []):
		var cid: String = String(raw_cid)
		var chk: Dictionary = sim_eng.can_play_card(pid, cid)
		if not bool(chk.get("ok", false)):
			continue
		var cdef: Dictionary = sim_eng._cards_by_id[cid]
		var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
		var st_r: int = mini(r_rem, int(imm.get("lightMapNodes", 0)) + int(imm.get("lightOuterMapNodes", 0)))
		var st_a: int = mini(a_rem, int(imm.get("advanceAuthority", 0)))
		var st_c: int = mini(c_rem, int(imm.get("advanceChaos", 0)))
		var tot_st: int = st_r + st_a + st_c
		if tot_st <= 0:
			continue
		var eff_c: int = int(chk.get("effective_cost", 0))
		if tot_st > best_steps or (tot_st == best_steps and eff_c < best_cost):
			best_steps = tot_st
			best_cost = eff_c
			var pl: Dictionary = (chk.get("auto_plan", {}) as Dictionary).duplicate()
			var t_mode: String = String(chk.get("target_mode", "none"))
			if t_mode != "none":
				var leg_n: Array = sim_eng.get_legal_map_nodes(pid, t_mode == "map_outer")
				pl["target_node_id"] = _pick_best_map_node_for_player(sim_eng, player, leg_n, pace_ctx)
			best_card_act = {"kind": "play_card", "id": cid, "plan": pl}

	if best_steps >= 2:
		return best_card_act
	if r_rem > 0 and bool(sim_eng.can_advance_route_with_clues(pid).get("ok", false)):
		var leg_r: Array = sim_eng.get_legal_map_nodes(pid, false)
		return {"kind": "clue_route", "node_id": _pick_best_map_node_for_player(sim_eng, player, leg_r, pace_ctx)}
	if c_rem > 0 and bool(sim_eng.can_advance_chaos_with_hazards(pid).get("ok", false)):
		return {"kind": "hazard_chaos"}
	if not best_card_act.is_empty():
		return best_card_act

	for sa in sim_eng.get_standard_actions_status(pid):
		if not bool(sa.get("ok", false)):
			continue
		var ak: String = String(sa.get("key", ""))
		if ak == "sabotage" and c_rem > 0:
			return {"kind": "standard_action", "id": "sabotage"}
		if ak == "cooperate_exp" and a_rem > 0:
			return {"kind": "standard_action", "id": "cooperate_exp"}
		if ak == "scout_route" and r_rem > 0:
			var leg_s: Array = sim_eng.get_legal_map_nodes(pid, false)
			return {"kind": "standard_action", "id": "scout_route", "node_id": _pick_best_map_node_for_player(sim_eng, player, leg_s, pace_ctx)}
	return {}


func _action_base_sig(act: Dictionary) -> String:
	var k: String = String(act.get("kind", ""))
	return k + ":" + String(act.get("id", act.get("node_id", "")))


func _decide_day_action(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var pace_ctx: Dictionary = _build_pace_and_opponent_context(engine, pid)
	var rem_h: int = int(pace_ctx.get("horizon_H", 2))

	# 0. 检查终局最后 4 格可否直接关门锁胜
	var lethal_act: Dictionary = _try_endgame_lethal_closeout(engine, player, pace_ctx)
	if not lethal_act.is_empty():
		return lethal_act

	var raw_hand: Array = player.get("hand", [])
	var blues_root_n: int = (player.get("inPlayBlues", []) as Array).size()
	var leaf_h: int = _tactical_leaf_horizon(engine, player, pace_ctx)
	var root_sched_h: int = mini(3, rem_h) if (blues_root_n >= 20 or raw_hand.size() >= 18) else rem_h
	var my_root_sim: Dictionary = _make_sim_state(engine, player, engine.state, raw_hand)
	var root_sched: Dictionary = _run_portfolio_scheduler(engine, my_root_sim, raw_hand, root_sched_h, pace_ctx, false)

	# 当手牌极厚超过上限时，统一在基线与所有叶节点剔除固定余集尾部牌，彻底消除 12/13 张边界跳变且保留打捞新牌收益
	var excluded_hand_cids: Dictionary = {}
	if raw_hand.size() > MAX_LEAF_PORTFOLIO_CARDS:
		var keep_whitelist: Dictionary = {}
		var s_by_d: Array = root_sched.get("s_by_day", [])
		for day_arr in s_by_d:
			for sc_cid in (day_arr as Array):
				if keep_whitelist.size() < MAX_LEAF_PORTFOLIO_CARDS:
					keep_whitelist[String(sc_cid)] = true
		for raw_hc in raw_hand:
			var hcs: String = String(raw_hc)
			if keep_whitelist.size() < MAX_LEAF_PORTFOLIO_CARDS:
				keep_whitelist[hcs] = true
			elif not keep_whitelist.has(hcs):
				excluded_hand_cids[hcs] = true

	var eval_root_hand: Array = _filter_hand_with_exclusions(raw_hand, excluded_hand_cids)

	# 1. 检查 0 动作消耗的器物标记兑现：仅当兑现体力使跨天排程总分上升时立即免费兑现
	for sk in engine.get_activatable_skills(pid):
		if bool(sk.get("ok", false)) and String(sk.get("kind", "")) == "token_redeem":
			var tr_cid: String = String(sk["id"])
			var sim_tr: WhiteRoomEngine = _fork_blind_virtual_engine(engine, pid)
			var act_tr: Dictionary = {"kind": "redeem_tokens", "id": tr_cid}
			if _simulate_action_and_resolve_prompts(sim_tr, pid, act_tr, pace_ctx):
				var v_before_tr: float = float(_run_portfolio_scheduler(engine, my_root_sim, eval_root_hand, leaf_h, pace_ctx, false)["total_vp"])
				var v_after_tr: float = _evaluate_tactical_leaf(sim_tr, pid, pace_ctx, excluded_hand_cids, leaf_h)
				if v_after_tr > v_before_tr + 0.06:
					return {"valid": true, "kind": "redeem_tokens", "id": tr_cid}

	# 2. 精确计算今日立即停手（跳过 d=0 全部剩余动作直入夜晚）的同尺度基线分 V_pass
	var pass_sched: Dictionary = _run_portfolio_scheduler(engine, my_root_sim, eval_root_hand, leaf_h, pace_ctx, true)
	var v_pass: float = float(pass_sched["total_vp"])

	var s0_set: Dictionary = {}
	var s_days: Array = root_sched.get("s_by_day", [])
	if not s_days.is_empty():
		for c0 in (s_days[0] as Array):
			s0_set[String(c0)] = true

	var rem_turn_actions: int = maxi(1, 2 - int(player.get("actionsTakenThisTurn", 0)))
	var opp_passed_now: bool = bool(pace_ctx.get("opp_passed", false))
	var allow_disc: bool = rem_turn_actions >= 2 or opp_passed_now
	var d1_cands: Array = _generate_tactical_candidates(engine, player, pace_ctx, root_sched, allow_disc, false)
	if d1_cands.is_empty():
		return {"valid": true, "kind": "pass_turn"}

	var root_legal_sigs: Dictionary = {}
	for c_root in d1_cands:
		if String((c_root as Dictionary).get("kind", "")) != "batch_discard":
			root_legal_sigs[_action_base_sig(c_root)] = true

	# 3. 第 1 动推演与束搜索评分
	var d1_branches: Array = []
	for act1 in d1_cands:
		var sim1: WhiteRoomEngine = _fork_blind_virtual_engine(engine, pid)
		if not _simulate_action_and_resolve_prompts(sim1, pid, act1, pace_ctx):
			continue
		var leaf1_vp: float = _evaluate_tactical_leaf(sim1, pid, pace_ctx, excluded_hand_cids, leaf_h)
		var axiom1_vp: float = _compute_action_axiom_bonus(engine, player, act1, true, rem_turn_actions, s0_set, pace_ctx)

		var disc_guard_pen: float = 0.0
		if String(act1.get("kind", "")) == "batch_discard":
			var d_cnt: int = (act1.get("card_ids", []) as Array).size()
			var d_gain: int = engine.get_player_discard_stamina_gain(pid)
			disc_guard_pen = float(d_cnt) * (1.15 if (d_gain == 1 and rem_h >= 1) else 0.16)

		d1_branches.append({
			"act1": act1,
			"sim1": sim1,
			"d1_score": leaf1_vp + axiom1_vp - disc_guard_pen,
			"raw_leaf1": leaf1_vp,
			"axiom1": axiom1_vp,
			"disc_pen": disc_guard_pen
		})

	if d1_branches.is_empty():
		return {"valid": true, "kind": "pass_turn"}

	d1_branches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["d1_score"]) > float(b["d1_score"])
	)

	# 4. 第 2 动微回合深度搜索（提取前 K 个常规束分支 + 受控解锁弃牌分支做精准二步连招检验）
	var target_non_disc_beam: int = 1 if (blues_root_n >= 24 or opp_passed_now) else TACTICAL_BEAM_DEPTH1
	var selected_branches: Array = []
	var non_disc_added: int = 0
	var disc_added: int = 0
	for br_cand in d1_branches:
		var is_d_br: bool = String((br_cand["act1"] as Dictionary).get("kind", "")) == "batch_discard"
		if not is_d_br and non_disc_added < target_non_disc_beam:
			selected_branches.append(br_cand)
			non_disc_added += 1
		elif is_d_br and disc_added < 1:
			selected_branches.append(br_cand)
			disc_added += 1

	var best_branch_act: Dictionary = {}
	var best_total_score: float = v_pass + 0.03
	var fallback_acts: Array = []

	for br in selected_branches:
		var act1_b: Dictionary = br["act1"]
		var sim1_b: WhiteRoomEngine = br["sim1"]
		var is_disc_a1: bool = String(act1_b.get("kind", "")) == "batch_discard"
		var best_seq_score: float = (v_pass - 2.0) if is_disc_a1 else float(br["d1_score"])

		if sim1_b.get_phase() == "day_action" and sim1_b.get_active_player_id() == pid and not bool(sim1_b.get_player(pid).get("passedToday", false)):
			var me1: Dictionary = sim1_b.get_player(pid)
			var eval_h1: Array = _filter_hand_with_exclusions(me1.get("hand", []), excluded_hand_cids)
			var sim1_p: Dictionary = _make_sim_state(sim1_b, me1, sim1_b.state, eval_h1)
			var sched1: Dictionary = _run_portfolio_scheduler(sim1_b, sim1_p, eval_h1, leaf_h, pace_ctx, false)
			var raw_d2_cands: Array = _generate_tactical_candidates(sim1_b, me1, pace_ctx, sched1, false, true)

			var filtered_d2: Array = []
			for cand2 in raw_d2_cands:
				if is_disc_a1:
					var k2: String = String((cand2 as Dictionary).get("kind", ""))
					var uses_sta: bool = k2 == "play_card" or k2 == "claim_milestone" or k2 == "fund_award" or k2 == "build_seat" or k2 == "standard_action"
					if not uses_sta or root_legal_sigs.has(_action_base_sig(cand2)):
						continue
				filtered_d2.append(cand2)
				if filtered_d2.size() >= TACTICAL_BEAM_DEPTH2:
					break

			for act2 in filtered_d2:
				var sim2: WhiteRoomEngine = _fork_blind_virtual_engine(sim1_b, pid)
				sim2.sim_blind_events = sim1_b.sim_blind_events.duplicate(true)
				if not _simulate_action_and_resolve_prompts(sim2, pid, act2, pace_ctx):
					continue
				var leaf2_vp: float = _evaluate_tactical_leaf(sim2, pid, pace_ctx, excluded_hand_cids, leaf_h)
				var axiom2_vp: float = 0.0 if is_disc_a1 else (_compute_action_axiom_bonus(sim1_b, me1, act2, false, 1, s0_set, pace_ctx) * 0.45)
				var seq_sc: float = leaf2_vp + float(br["axiom1"]) + axiom2_vp - float(br["disc_pen"])
				if seq_sc > best_seq_score:
					best_seq_score = seq_sc

		if not is_disc_a1 and fallback_acts.size() < 3:
			fallback_acts.append(act1_b)

		if best_seq_score > best_total_score:
			best_total_score = best_seq_score
			best_branch_act = act1_b

	if best_branch_act.is_empty():
		return {"valid": true, "kind": "pass_turn"}

	var out_dec: Dictionary = best_branch_act.duplicate(true)
	out_dec["valid"] = true
	if not fallback_acts.is_empty():
		out_dec["fallbacks"] = fallback_acts
	return out_dec


# ==================== 开局轮抽、苏醒配装、晨间选买与待决子步骤求解 ====================

func _rank_hand_by_keep_loss(engine: WhiteRoomEngine, player: Dictionary, pace_ctx: Dictionary) -> Array:
	var hand: Array = player.get("hand", [])
	var out: Array = []
	if hand.is_empty():
		return out
	var rem_h: int = int(pace_ctx.get("horizon_H", 2))
	var base_sim: Dictionary = _make_sim_state(engine, player, engine.state, hand)
	var base_sched: Dictionary = _run_portfolio_scheduler(engine, base_sim, hand, rem_h, pace_ctx)
	var base_vp: float = float(base_sched["total_vp"])
	var s_day_map: Dictionary = base_sched.get("scheduled_day", {})

	var seen: Dictionary = {}
	for i in range(hand.size()):
		var cid: String = String(hand[i])
		var keep_loss: float = 0.0
		if seen.has(cid):
			keep_loss = float(seen[cid])
		else:
			if int(s_day_map.get(cid, -1)) < 0:
				var schema_u: Dictionary = _analyze_card_schema(engine, cid)
				keep_loss = 0.02 + (0.04 if int(schema_u.get("tier", 3)) <= 1 else 0.0)
			else:
				var reduced: Array = hand.duplicate()
				reduced.remove_at(i)
				var red_sim: Dictionary = _make_sim_state(engine, player, engine.state, reduced)
				var red_sched: Dictionary = _run_portfolio_scheduler(engine, red_sim, reduced, rem_h, pace_ctx)
				keep_loss = maxf(0.06, base_vp - float(red_sched["total_vp"]))
			seen[cid] = keep_loss
		out.append({"id": cid, "keep_loss": keep_loss})

	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["keep_loss"]) < float(b["keep_loss"])
	)
	return out


func _decide_morning_buy(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var cands: Array = player.get("morningCandidates", [])
	if cands.is_empty():
		return {"valid": true, "kind": "morning_buy", "buy_card_ids": []}

	var pid: String = String(player["id"])
	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))
	var cur_sta: int = int((player.get("resources", {}) as Dictionary).get("stamina", 0))
	if cur_sta < buy_cost:
		return {"valid": true, "kind": "morning_buy", "buy_card_ids": []}

	var pace_ctx: Dictionary = _build_pace_and_opponent_context(engine, pid)
	var rem_h: int = int(pace_ctx.get("horizon_H", 2))
	var base_hand: Array = (player.get("hand", []) as Array).duplicate()
	var base_sim: Dictionary = _make_sim_state(engine, player, engine.state, base_hand + cands)

	# 若候选超过 5 张，先按单卡边际增量取前 5 张再做精确子集枚举
	var eval_cands: Array = []
	for raw_c in cands:
		eval_cands.append(String(raw_c))
	if eval_cands.size() > 5:
		var base_only_sc: float = float(_run_portfolio_scheduler(engine, base_sim, base_hand, rem_h, pace_ctx)["total_vp"])
		var scored_c: Array = []
		for cid_s in eval_cands:
			var sim_1: Dictionary = _clone_sim_state(base_sim)
			(sim_1["res"] as Dictionary)["stamina"] = maxf(0.0, float((sim_1["res"] as Dictionary)["stamina"]) - float(buy_cost))
			var sc_1: float = float(_run_portfolio_scheduler(engine, sim_1, base_hand + [cid_s], rem_h, pace_ctx)["total_vp"]) - base_only_sc
			scored_c.append({"cid": cid_s, "sc": sc_1})
		scored_c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["sc"]) > float(b["sc"])
		)
		eval_cands.clear()
		for k in range(5):
			eval_cands.append(String(scored_c[k]["cid"]))

	# 检查对手是否拥有打捞弃牌堆席位（防将极品引擎白送进公共弃牌堆）
	var opp_has_salvage_seat: bool = false
	var opp_id: String = String(pace_ctx.get("opp_id", ""))
	if not opp_id.is_empty():
		var pans_st: Dictionary = engine.state.get("autonomyPanels", {})
		for raw_pdef in engine._balance.get("autonomyPanels", []):
			var pdef: Dictionary = raw_pdef
			if String(pdef.get("trackRewardType", "")) == "salvage":
				var pst: Dictionary = pans_st.get(String(pdef["id"]), {})
				if engine._count_pid_in_seats(pst.get("seats", []), opp_id) > 0:
					opp_has_salvage_seat = true
					break

	var m: int = eval_cands.size()
	var total_masks: int = 1 << m
	var best_subset: Array = []
	var best_score: float = -1e9

	for mask in range(total_masks):
		var subset: Array = []
		for bit in range(m):
			if (mask & (1 << bit)) != 0:
				subset.append(eval_cands[bit])
		var cost_b: int = subset.size() * buy_cost
		if cost_b > cur_sta:
			continue

		var test_hand: Array = base_hand.duplicate()
		test_hand.append_array(subset)
		var sim_b: Dictionary = _clone_sim_state(base_sim)
		(sim_b["res"] as Dictionary)["stamina"] = float(cur_sta - cost_b)
		var sched_b: Dictionary = _run_portfolio_scheduler(engine, sim_b, test_hand, rem_h, pace_ctx)
		var sc_b: float = float(sched_b["total_vp"])
		var s_day_b: Dictionary = sched_b.get("scheduled_day", {})

		# 任何买进来却落入未排程余集 U 的废牌拒买（中前期对长线蓝牌引擎放宽，手牌稀薄且体力充裕时鼓励补牌防断牌）
		for b_cid in subset:
			if int(s_day_b.get(String(b_cid), -1)) < 0:
				sc_b -= 1.25
		if rem_h >= 2 and cur_sta - cost_b >= 14 and base_hand.size() < 4:
			sc_b += float(mini(subset.size(), 4 - base_hand.size())) * 0.24

		if opp_has_salvage_seat and rem_h >= 1:
			for bit2 in range(m):
				if (mask & (1 << bit2)) == 0:
					var drop_cid: String = String(eval_cands[bit2])
					var drop_sch: Dictionary = _analyze_card_schema(engine, drop_cid)
					if int(drop_sch.get("tier", 2)) == 0:
						sc_b -= 0.16

		if sc_b > best_score:
			best_score = sc_b
			best_subset = subset

	return {
		"valid": true,
		"kind": "morning_buy",
		"buy_card_ids": best_subset
	}


func _build_setup_preview_sim(engine: WhiteRoomEngine, player: Dictionary, role_ids: Array, talent_ids: Array, cand_cards: Array) -> Dictionary:
	var pid: String = String(player.get("id", "p2"))
	var prev: Dictionary = engine.preview_setup_loadout(pid, role_ids, talent_ids, [])
	var p_dict: Dictionary = prev.get("player", player)
	var sim: Dictionary = _make_sim_state(engine, p_dict, engine.state, cand_cards)
	var pas: Dictionary = _compile_sim_passives(engine, sim)
	var talent_extra_vp: float = 0.0
	var neutral_ctx: Dictionary = {"track_step_pace_vp": 0.0}

	for raw_tid in talent_ids:
		var tid: String = String(raw_tid)
		if not engine._talents_by_id.has(tid):
			continue
		var teff: Dictionary = engine._talents_by_id[tid].get("effect", {})
		if int(teff.get("drawCards", 0)) > 0:
			talent_extra_vp += float(teff["drawCards"]) * _expected_free_draw_vp(engine, sim, pas, 6)
		if teff.has("freeRelationCategory"):
			var f_cat: String = String(teff["freeRelationCategory"])
			var best_p: String = _sim_pick_best_seat_panel(engine, sim, pas, f_cat, 6, neutral_ctx, true)
			if not best_p.is_empty():
				talent_extra_vp += _sim_place_seat(engine, sim, pas, best_p, 6, neutral_ctx, true)
		var l_nodes: int = int(teff.get("lightOuterMapNodes", 0)) + int(teff.get("lightMapNodes", 0))
		if l_nodes > 0:
			sim["lit_nodes"] = int(sim["lit_nodes"]) + l_nodes
			sim["route_track"] = mini(int(engine._balance.get("routeMax", 12)), int(sim["route_track"]) + l_nodes)
			talent_extra_vp += float(l_nodes) * 0.65

	return {"sim": sim, "talent_extra_vp": talent_extra_vp, "starting_stamina": int(prev.get("starting_stamina", 40))}


func _optimize_setup_keep_cards(engine: WhiteRoomEngine, base_sim: Dictionary, drafted_cards: Array, start_sta: int) -> Dictionary:
	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))
	var max_keep: int = mini(drafted_cards.size(), int(start_sta / maxi(1, buy_cost)))
	var neutral_ctx: Dictionary = {"track_step_pace_vp": -0.10, "opp_end_metrics": {}, "award_uncertainty": 3.5}
	var horizon_setup: int = 6

	if max_keep <= 0 or drafted_cards.is_empty():
		var empty_res: Dictionary = _run_portfolio_scheduler(engine, base_sim, [], horizon_setup, neutral_ctx)
		return {"keep_ids": [], "total_vp": float(empty_res["total_vp"])}

	# 第一步：按在当前角色/天赋下的单卡跨天排程净贡献排序
	var pas0: Dictionary = _compile_sim_passives(engine, base_sim)
	var ranked: Array = []
	for raw_cid in drafted_cards:
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			continue
		var cdef: Dictionary = engine._cards_by_id[cid]
		var schema: Dictionary = _analyze_card_schema(engine, cid)
		var gross: float = _sim_estimate_card_lifetime_gross_vp(engine, base_sim, pas0, cid, cdef, schema, horizon_setup, neutral_ctx, drafted_cards)
		var eff_c: int = _sim_effective_card_cost(pas0, cdef)
		var net_est: float = gross - float(eff_c + buy_cost) * 0.25 + (1.2 if int(schema.get("tier", 2)) <= 1 else 0.0)
		ranked.append({"cid": cid, "est": net_est})

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["est"]) > float(b["est"])
	)

	# 第二步：沿排序前缀与贪心增删做跨天多周期排程寻优，自动剔除落入 U 或拖累引擎启动的大砖牌
	var current_keep: Array = []
	var sim_cur: Dictionary = _clone_sim_state(base_sim)
	var best_vp: float = float(_run_portfolio_scheduler(engine, sim_cur, [], horizon_setup, neutral_ctx)["total_vp"])

	for item in ranked:
		if current_keep.size() >= max_keep:
			break
		var cand_cid: String = String(item["cid"])
		var trial_keep: Array = current_keep.duplicate()
		trial_keep.append(cand_cid)
		var rem_sta: int = start_sta - trial_keep.size() * buy_cost
		if rem_sta < 0:
			continue
		var trial_sim: Dictionary = _clone_sim_state(base_sim)
		(trial_sim["res"] as Dictionary)["stamina"] = float(rem_sta)
		var sched: Dictionary = _run_portfolio_scheduler(engine, trial_sim, trial_keep, horizon_setup, neutral_ctx)
		var s_day: Dictionary = sched.get("scheduled_day", {})
		if int(s_day.get(cand_cid, -1)) < 0:
			continue
		var trial_vp: float = float(sched["total_vp"])
		if trial_vp > best_vp + 0.04:
			best_vp = trial_vp
			current_keep = trial_keep

	# 反向修剪校验：若删掉已选中的某张边缘牌能因释放第 1 天体力提速蓝卡而使总排程分更高，则剔除该牌
	var improved: bool = true
	var prune_guard: int = 0
	while improved and prune_guard < 4 and current_keep.size() >= 2:
		prune_guard += 1
		improved = false
		for idx in range(current_keep.size() - 1, -1, -1):
			var sub_keep: Array = current_keep.duplicate()
			sub_keep.remove_at(idx)
			var sub_sim: Dictionary = _clone_sim_state(base_sim)
			(sub_sim["res"] as Dictionary)["stamina"] = float(start_sta - sub_keep.size() * buy_cost)
			var sub_sched: Dictionary = _run_portfolio_scheduler(engine, sub_sim, sub_keep, horizon_setup, neutral_ctx)
			var sub_vp: float = float(sub_sched["total_vp"])
			if sub_vp > best_vp + 0.05:
				best_vp = sub_vp
				current_keep = sub_keep
				improved = true
				break

	return {"keep_ids": current_keep, "total_vp": best_vp}


func _enumerate_combinations(items: Array, k: int) -> Array:
	var out: Array = []
	var n: int = items.size()
	if k <= 0 or n == 0:
		return [[]]
	if k >= n:
		return [items.duplicate()]
	if k == 1:
		for it in items:
			out.append([it])
		return out
	if k == 2:
		for i in range(n):
			for j in range(i + 1, n):
				out.append([items[i], items[j]])
		return out
	for idx in range(n - k + 1):
		var head: Variant = items[idx]
		var tails: Array = _enumerate_combinations(items.slice(idx + 1, n), k - 1)
		for t in tails:
			var row: Array = [head]
			row.append_array(t)
			out.append(row)
	return out


func _fast_score_setup_loadout(engine: WhiteRoomEngine, base_sim: Dictionary, drafted_cards: Array, start_sta: int) -> Dictionary:
	var buy_cost: int = int(engine._balance.get("cardBuyCost", 3))
	var max_keep: int = mini(drafted_cards.size(), int(start_sta / maxi(1, buy_cost)))
	var neutral_ctx: Dictionary = {"track_step_pace_vp": -0.10, "opp_end_metrics": {}, "award_uncertainty": 3.5}
	var horizon_setup: int = 6

	if max_keep <= 0 or drafted_cards.is_empty():
		var empty_res: Dictionary = _run_portfolio_scheduler(engine, base_sim, [], horizon_setup, neutral_ctx)
		return {"keep_ids": [], "total_vp": float(empty_res["total_vp"])}

	var pas0: Dictionary = _compile_sim_passives(engine, base_sim)
	var hsum0: Dictionary = _build_hand_fast_summary(engine, base_sim, drafted_cards)
	var ranked: Array = []
	for raw_cid in drafted_cards:
		var cid: String = String(raw_cid)
		if not engine._cards_by_id.has(cid):
			continue
		var cdef: Dictionary = engine._cards_by_id[cid]
		var schema: Dictionary = _analyze_card_schema(engine, cid)
		var gross: float = _sim_estimate_card_lifetime_gross_vp(engine, base_sim, pas0, cid, cdef, schema, horizon_setup, neutral_ctx, drafted_cards, hsum0)
		var eff_c: int = _sim_effective_card_cost(pas0, cdef)
		var net_est: float = gross - float(eff_c + buy_cost) * 0.23 + (1.2 if int(schema.get("tier", 2)) <= 1 else 0.0)
		if net_est > 0.10:
			ranked.append({"cid": cid, "est": net_est})

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["est"]) > float(b["est"])
	)

	var keep_fast: Array = []
	var target_k: int = mini(max_keep, mini(ranked.size(), maxi(4, int(start_sta / 6))))
	for i in range(target_k):
		keep_fast.append(String(ranked[i]["cid"]))

	var sim_f: Dictionary = _clone_sim_state(base_sim)
	(sim_f["res"] as Dictionary)["stamina"] = float(start_sta - keep_fast.size() * buy_cost)
	var sched_f: Dictionary = _run_portfolio_scheduler(engine, sim_f, keep_fast, horizon_setup, neutral_ctx)
	return {"keep_ids": keep_fast, "total_vp": float(sched_f["total_vp"])}


func _decide_setup_loadout(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var drafted_roles: Array = player.get("draftedRoles", [])
	var drafted_talents: Array = player.get("draftedTalents", [])
	var drafted_cards: Array = player.get("draftedCards", [])
	var dual_role: bool = bool(engine.state.get("dualRoleMode", false))
	var req_roles: int = mini(2 if dual_role else 1, drafted_roles.size())
	var req_talents: int = mini(int(engine._balance.get("setupPickTalentsCount", 2)), drafted_talents.size())

	var role_combos: Array = _enumerate_combinations(drafted_roles, req_roles)
	var talent_combos: Array = _enumerate_combinations(drafted_talents, req_talents)

	# 第一阶段：全组合快速跨天仿真粗筛前 5 组最佳角色与天赋搭配
	var sieve_list: Array = []
	for r_combo in role_combos:
		for t_combo in talent_combos:
			var prev_info: Dictionary = _build_setup_preview_sim(engine, player, r_combo, t_combo, drafted_cards)
			var fast_res: Dictionary = _fast_score_setup_loadout(engine, prev_info["sim"], drafted_cards, int(prev_info["starting_stamina"]))
			sieve_list.append({
				"roles": r_combo,
				"talents": t_combo,
				"prev": prev_info,
				"fast_sc": float(fast_res["total_vp"]) + float(prev_info["talent_extra_vp"])
			})

	sieve_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["fast_sc"]) > float(b["fast_sc"])
	)

	# 第二阶段：对前 5 组搭配执行精确手牌子集寻优与修剪
	var best_roles: Array = drafted_roles.slice(0, req_roles)
	var best_talents: Array = drafted_talents.slice(0, req_talents)
	var best_keep: Array = []
	var best_total_vp: float = -1e9
	var top_k: int = mini(5, sieve_list.size())

	for idx in range(top_k):
		var item: Dictionary = sieve_list[idx]
		var prev_i: Dictionary = item["prev"]
		var opt_cards: Dictionary = _optimize_setup_keep_cards(engine, prev_i["sim"], drafted_cards, int(prev_i["starting_stamina"]))
		var tot_sc: float = float(opt_cards["total_vp"]) + float(prev_i["talent_extra_vp"])
		if tot_sc > best_total_vp:
			best_total_vp = tot_sc
			best_roles = item["roles"]
			best_talents = item["talents"]
			best_keep = opt_cards["keep_ids"]

	return {
		"valid": true,
		"kind": "confirm_setup",
		"role_ids": best_roles,
		"talent_ids": best_talents,
		"keep_card_ids": best_keep
	}


func _decide_card_draft(engine: WhiteRoomEngine, player: Dictionary, phase: String) -> Dictionary:
	var pack: Array = player.get("draftPack", [])
	if pack.size() == 1:
		return {"valid": true, "kind": "draft_pick", "phase": phase, "picked_id": String(pack[0])}

	var pid: String = String(player["id"])
	if phase == "morning_draft":
		var pace_ctx: Dictionary = _build_pace_and_opponent_context(engine, pid)
		var rem_h: int = int(pace_ctx.get("horizon_H", 2))
		var base_pool: Array = (player.get("hand", []) as Array) + (player.get("morningCandidates", []) as Array)
		var buy_cost: float = float(engine._balance.get("cardBuyCost", 3))
		var base_sim: Dictionary = _make_sim_state(engine, player, engine.state, base_pool + pack)
		var base_vp: float = float(_run_portfolio_scheduler(engine, base_sim, base_pool, rem_h, pace_ctx)["total_vp"])

		var opp_id: String = String(pace_ctx.get("opp_id", ""))
		var opp_p: Dictionary = engine.get_player(opp_id) if not opp_id.is_empty() else {}
		var has_opp: bool = not opp_p.is_empty() and String(engine.state.get("mode", "vs_ai")) != "solo" and pack.size() >= 2
		var opp_sim: Dictionary = _make_sim_state(engine, opp_p, engine.state, []) if has_opp else {}
		var opp_pas: Dictionary = _compile_sim_passives(engine, opp_sim) if has_opp else {}

		var best_cid: String = String(pack[0])
		var best_sc: float = -1e9
		for raw_c in pack:
			var cid: String = String(raw_c)
			if not engine._cards_by_id.has(cid):
				continue
			var trial_sim: Dictionary = _clone_sim_state(base_sim)
			var cur_sta: float = float((trial_sim["res"] as Dictionary).get("stamina", 0.0))
			if cur_sta >= buy_cost:
				(trial_sim["res"] as Dictionary)["stamina"] = cur_sta - buy_cost
			var sched_c: Dictionary = _run_portfolio_scheduler(engine, trial_sim, base_pool + [cid], rem_h, pace_ctx)
			var s_day_c: Dictionary = sched_c.get("scheduled_day", {})
			var my_gain: float = maxf(0.0, float(sched_c["total_vp"]) - base_vp)
			if int(s_day_c.get(cid, -1)) < 0:
				my_gain = 0.0

			var denial_gain: float = 0.0
			if has_opp:
				var cdef_o: Dictionary = engine._cards_by_id[cid]
				var sch_o: Dictionary = _analyze_card_schema(engine, cid)
				if _sim_check_card_requirements(engine, opp_sim, cdef_o, 1, rem_h):
					var opp_gross: float = _sim_estimate_card_lifetime_gross_vp(engine, opp_sim, opp_pas, cid, cdef_o, sch_o, rem_h, pace_ctx, [])
					var opp_cost_v: float = float(_sim_effective_card_cost(opp_pas, cdef_o) + int(buy_cost)) * _estimate_unit_sta_vp(rem_h)
					denial_gain = maxf(0.0, opp_gross - opp_cost_v) * 0.28

			var tot_pick_sc: float = my_gain + denial_gain
			if tot_pick_sc > best_sc:
				best_sc = tot_pick_sc
				best_cid = cid
		return {"valid": true, "kind": "draft_pick", "phase": phase, "picked_id": best_cid}

	# 开局两轮手牌轮抽：结合已知初始候选角色、初始候选天赋与已抓卡牌做 6 天引擎仿真评分
	var known_roles: Array = player.get("initialDealtRoles", [])
	var known_tals: Array = player.get("initialDealtTalents", [])
	var drafted_so_far: Array = player.get("draftedCards", [])
	var dual_r: bool = bool(engine.state.get("dualRoleMode", false))
	var sample_roles: Array = known_roles.slice(0, mini(2 if dual_r else 1, known_roles.size()))
	var sample_tals: Array = known_tals.slice(0, mini(2, known_tals.size()))

	var prev_setup: Dictionary = _build_setup_preview_sim(engine, player, sample_roles, sample_tals, drafted_so_far + pack)
	var setup_sim: Dictionary = prev_setup["sim"]
	# 把候选角色池中所有潜在被动折半注入标签亲和，避免开局过早锁死单一角色
	var role_tag_affinity: Dictionary = {}
	for raw_rid in known_roles:
		var rdef_k: Dictionary = engine._roles_by_id.get(String(raw_rid), {})
		for r_tg in rdef_k.get("tags", []):
			role_tag_affinity[String(r_tg)] = float(role_tag_affinity.get(String(r_tg), 0.0)) + 0.14
		var r_pas: Dictionary = rdef_k.get("passive", {}) if typeof(rdef_k.get("passive", null)) == TYPE_DICTIONARY else {}
		if r_pas.has("tagDiscounts") and typeof(r_pas["tagDiscounts"]) == TYPE_DICTIONARY:
			for tk_r in (r_pas["tagDiscounts"] as Dictionary).keys():
				role_tag_affinity[String(tk_r)] = float(role_tag_affinity.get(String(tk_r), 0.0)) + 0.20
		if r_pas.has("anyTagDiscounts") and typeof(r_pas["anyTagDiscounts"]) == TYPE_ARRAY:
			for ar_r in r_pas["anyTagDiscounts"]:
				if typeof(ar_r) == TYPE_DICTIONARY:
					for atk in (ar_r as Dictionary).get("tags", []):
						role_tag_affinity[String(atk)] = float(role_tag_affinity.get(String(atk), 0.0)) + 0.16

	var pas_setup: Dictionary = _compile_sim_passives(engine, setup_sim)
	var neutral_ctx2: Dictionary = {"track_step_pace_vp": -0.10}
	var best_setup_cid: String = String(pack[0])
	var best_setup_sc: float = -1e9

	for raw_sc in pack:
		var cid_s: String = String(raw_sc)
		if not engine._cards_by_id.has(cid_s):
			continue
		var cdef_s: Dictionary = engine._cards_by_id[cid_s]
		var sch_s: Dictionary = _analyze_card_schema(engine, cid_s)
		var pool_with_c: Array = drafted_so_far + [cid_s]
		var gross_s: float = _sim_estimate_card_lifetime_gross_vp(engine, setup_sim, pas_setup, cid_s, cdef_s, sch_s, 6, neutral_ctx2, pool_with_c)
		var eff_cs: int = _sim_effective_card_cost(pas_setup, cdef_s)
		var sc_s: float = gross_s - float(eff_cs + 3) * 0.25

		var tier_s: int = int(sch_s.get("tier", 2))
		if tier_s == 0:
			sc_s += 1.15
		elif tier_s == 1:
			sc_s += 0.65
		elif bool(sch_s.get("is_pure_terminal", false)) and eff_cs >= 14:
			sc_s -= 0.85

		var req_s: Dictionary = cdef_s.get("requirements", {}) if typeof(cdef_s.get("requirements", null)) == TYPE_DICTIONARY else {}
		if int(req_s.get("minTruth", 0)) >= 4 or int(req_s.get("minChaos", 0)) >= 8 or int(req_s.get("minAuthority", 0)) >= 5 or int(req_s.get("minBond", 0)) >= 60:
			sc_s -= 0.75

		for ctg_s in cdef_s.get("tags", []):
			sc_s += float(role_tag_affinity.get(String(ctg_s), 0.0))

		if sc_s > best_setup_sc:
			best_setup_sc = sc_s
			best_setup_cid = cid_s

	return {"valid": true, "kind": "draft_pick", "phase": phase, "picked_id": best_setup_cid}


func _decide_talent_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pack: Array = player.get("draftPack", [])
	if pack.size() == 1:
		return {"valid": true, "kind": "draft_talent", "picked_id": String(pack[0])}

	var drafted_cards: Array = player.get("draftedCards", [])
	var known_roles: Array = player.get("initialDealtRoles", [])
	var drafted_tals: Array = player.get("draftedTalents", [])
	var dual_r: bool = bool(engine.state.get("dualRoleMode", false))
	var sample_roles: Array = known_roles.slice(0, mini(2 if dual_r else 1, known_roles.size()))

	var best_tid: String = String(pack[0])
	var best_sc: float = -1e9
	for raw_tid in pack:
		var tid: String = String(raw_tid)
		var partner_tals: Array = [tid]
		if not drafted_tals.is_empty():
			partner_tals.append(String(drafted_tals[0]))
		var prev_t: Dictionary = _build_setup_preview_sim(engine, player, sample_roles, partner_tals, drafted_cards)
		var opt_t: Dictionary = _fast_score_setup_loadout(engine, prev_t["sim"], drafted_cards, int(prev_t["starting_stamina"]))
		var sc_t: float = float(opt_t["total_vp"]) + float(prev_t["talent_extra_vp"])
		if sc_t > best_sc:
			best_sc = sc_t
			best_tid = tid

	return {"valid": true, "kind": "draft_talent", "picked_id": best_tid}


func _decide_role_draft(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pack: Array = player.get("draftPack", [])
	if pack.size() == 1:
		return {"valid": true, "kind": "draft_role", "picked_id": String(pack[0])}

	var drafted_cards: Array = player.get("draftedCards", [])
	var drafted_tals: Array = player.get("draftedTalents", [])
	var drafted_roles: Array = player.get("draftedRoles", [])
	var dual_r: bool = bool(engine.state.get("dualRoleMode", false))
	var req_tals: int = mini(int(engine._balance.get("setupPickTalentsCount", 2)), drafted_tals.size())
	var tal_combos: Array = _enumerate_combinations(drafted_tals, req_tals)
	if tal_combos.size() > 3:
		tal_combos = tal_combos.slice(0, 3)

	var best_rid: String = String(pack[0])
	var best_sc: float = -1e9
	for raw_rid in pack:
		var rid: String = String(raw_rid)
		var role_trials: Array = []
		if dual_r and not drafted_roles.is_empty():
			for dr in drafted_roles:
				role_trials.append([rid, String(dr)])
		else:
			role_trials.append([rid])

		var max_r_sc: float = -1e9
		for rt in role_trials:
			for tc in tal_combos:
				var prev_r: Dictionary = _build_setup_preview_sim(engine, player, rt, tc, drafted_cards)
				var opt_r: Dictionary = _fast_score_setup_loadout(engine, prev_r["sim"], drafted_cards, int(prev_r["starting_stamina"]))
				var sc_r: float = float(opt_r["total_vp"]) + float(prev_r["talent_extra_vp"])
				if sc_r > max_r_sc:
					max_r_sc = sc_r
		if max_r_sc > best_sc:
			best_sc = max_r_sc
			best_rid = rid

	return {"valid": true, "kind": "draft_role", "picked_id": best_rid}


func _decide_prompt(engine: WhiteRoomEngine, player: Dictionary, prompt: Dictionary, pre_pace_ctx: Dictionary = {}) -> Dictionary:
	var p_kind: String = String(prompt.get("kind", ""))
	var pid: String = String(player["id"])
	var pace_ctx: Dictionary = pre_pace_ctx if not pre_pace_ctx.is_empty() else _build_pace_and_opponent_context(engine, pid)
	var rem_h: int = int(pace_ctx.get("horizon_H", 2))

	if p_kind == "discard_hand":
		var need_cnt: int = int(prompt.get("count", 1))
		var ranked: Array = _rank_hand_by_keep_loss(engine, player, pace_ctx)
		var pick_ids: Array = []
		for i in range(mini(need_cnt, ranked.size())):
			pick_ids.append(String(ranked[i]["id"]))
		if pick_ids.size() < need_cnt:
			for raw_h in player.get("hand", []):
				var hs: String = String(raw_h)
				if pick_ids.size() < need_cnt and not pick_ids.has(hs):
					pick_ids.append(hs)
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"card_ids": pick_ids}
		}

	if p_kind == "salvage_discard" or p_kind == "peek_two_pick_one":
		var cands: Array = prompt.get("candidate_card_ids", prompt.get("card_ids", []))
		if cands.is_empty():
			return {"valid": false, "kind": "idle", "reason": "无候选卡牌"}
		var best_cid: String = String(cands[0])
		var best_sc: float = -1e9
		var base_hand: Array = player.get("hand", [])
		for raw_c in cands:
			var cid: String = String(raw_c)
			var test_h: Array = base_hand + [cid]
			var sim_c: Dictionary = _make_sim_state(engine, player, engine.state, test_h)
			var sched_c: Dictionary = _run_portfolio_scheduler(engine, sim_c, test_h, rem_h, pace_ctx)
			var sc_c: float = float(sched_c["total_vp"])
			if int((sched_c.get("scheduled_day", {}) as Dictionary).get(cid, -1)) < 0:
				sc_c -= 0.35
			if sc_c > best_sc:
				best_sc = sc_c
				best_cid = cid
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"card_id": best_cid}
		}

	if p_kind == "peek_buy_top":
		var cand_cards: Array = prompt.get("card_ids", [])
		var buy_cost: int = int(prompt.get("buy_cost", engine._balance.get("cardBuyCost", 3)))
		var cur_sta: int = int((player.get("resources", {}) as Dictionary).get("stamina", 0))
		var base_hand2: Array = player.get("hand", [])
		var m_cnt: int = mini(4, cand_cards.size())
		var best_buy: Array = []
		var best_b_sc: float = -1e9
		for mask in range(1 << m_cnt):
			var sub: Array = []
			for b in range(m_cnt):
				if (mask & (1 << b)) != 0:
					sub.append(String(cand_cards[b]))
			var cost_s: int = sub.size() * buy_cost
			if cost_s > cur_sta:
				continue
			var th: Array = base_hand2 + sub
			var sim_s: Dictionary = _make_sim_state(engine, player, engine.state, th)
			(sim_s["res"] as Dictionary)["stamina"] = float(cur_sta - cost_s)
			var sched_s: Dictionary = _run_portfolio_scheduler(engine, sim_s, th, rem_h, pace_ctx)
			var sc_s: float = float(sched_s["total_vp"])
			var s_day_s: Dictionary = sched_s.get("scheduled_day", {})
			for scid in sub:
				if int(s_day_s.get(String(scid), -1)) < 0:
					sc_s -= 1.25
			if sc_s > best_b_sc:
				best_b_sc = sc_s
				best_buy = sub
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"buy_card_ids": best_buy}
		}

	if p_kind == "light_map_node":
		var valid_nids: Array = prompt.get("valid_node_ids", [])
		var best_nid: String = _pick_best_map_node_for_player(engine, player, valid_nids, pace_ctx)
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"node_id": best_nid}
		}

	if p_kind == "place_item_token":
		var valid_cids: Array = prompt.get("valid_card_ids", [])
		var add_n: int = int(prompt.get("tokens_to_add", 1))
		var my_sim: Dictionary = _make_sim_state(engine, player, engine.state, player.get("hand", []))
		var pas: Dictionary = _compile_sim_passives(engine, my_sim)
		var best_it: String = _sim_pick_best_item_token_target(engine, my_sim, pas, add_n, rem_h)
		if best_it.is_empty() or not valid_cids.has(best_it):
			best_it = String(valid_cids[0]) if not valid_cids.is_empty() else ""
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"card_id": best_it}
		}

	if p_kind == "free_relation":
		var valid_pans: Array = prompt.get("valid_panel_ids", [])
		var best_pan: String = String(valid_pans[0]) if not valid_pans.is_empty() else ""
		var best_p_sc: float = -1e9
		var my_sim2: Dictionary = _make_sim_state(engine, player, engine.state, player.get("hand", []))
		var pas2: Dictionary = _compile_sim_passives(engine, my_sim2)
		for raw_pan in valid_pans:
			var pan_id: String = String(raw_pan)
			if not engine._panels_by_id.has(pan_id):
				continue
			var sc_p: float = _sim_eval_seat_gain_vp(engine, my_sim2, pas2, engine._panels_by_id[pan_id], rem_h, pace_ctx)
			if sc_p > best_p_sc:
				best_p_sc = sc_p
				best_pan = pan_id
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"panel_id": best_pan}
		}

	if p_kind == "choose_effect":
		var opts: Array = prompt.get("options", [])
		var pr_self_cid: String = String(prompt.get("self_card_id", prompt.get("selfCardId", "")))
		var best_opt_id: String = String((opts[0] as Dictionary).get("id", "")) if not opts.is_empty() else ""
		var best_o_sc: float = -1e9
		var base_h: Array = player.get("hand", [])
		var base_sim3: Dictionary = _make_sim_state(engine, player, engine.state, base_h)
		var pas3: Dictionary = _compile_sim_passives(engine, base_sim3)
		for raw_o in opts:
			if typeof(raw_o) != TYPE_DICTIONARY:
				continue
			var od: Dictionary = raw_o
			var sim_o: Dictionary = _clone_sim_state(base_sim3)
			var imm_v: float = _sim_apply_or_eval_effect(engine, sim_o, pas3, od.get("effect", {}), pr_self_cid, rem_h, pace_ctx, true)
			var sched_o: Dictionary = _run_portfolio_scheduler(engine, sim_o, base_h, rem_h, pace_ctx)
			var sc_o: float = float(sched_o["total_vp"]) + imm_v
			if sc_o > best_o_sc:
				best_o_sc = sc_o
				best_opt_id = String(od.get("id", ""))
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"option_id": best_opt_id}
		}

	if p_kind == "choose_burst_amount":
		var b_min: int = int(prompt.get("min", 1))
		var b_max: int = int(prompt.get("max", b_min))
		var b_res: String = String(prompt.get("resource", "hazard"))
		var sta_per: int = int(prompt.get("stamina_per_unit", 3))
		var base_h4: Array = player.get("hand", [])
		var base_sim4: Dictionary = _make_sim_state(engine, player, engine.state, base_h4)
		if b_res == "clue":
			var res_clues_req: int = _must_reserve_route_clues_for_player(engine, String(player.get("id", "")))
			if res_clues_req > 0:
				var cur_clue_pr: int = int((player.get("resources", {}) as Dictionary).get("clue", 0))
				b_max = maxi(b_min, mini(b_max, cur_clue_pr - res_clues_req))

		var best_amt: int = b_max
		var best_a_sc: float = -1e9
		for amt in range(b_min, b_max + 1):
			var sim_a: Dictionary = _clone_sim_state(base_sim4)
			var r_d: Dictionary = sim_a["res"]
			r_d[b_res] = maxf(0.0, float(r_d.get(b_res, 0.0)) - float(amt))
			r_d["stamina"] = float(r_d.get("stamina", 0.0)) + float(amt * sta_per)
			var sched_a: Dictionary = _run_portfolio_scheduler(engine, sim_a, base_h4, rem_h, pace_ctx)
			var sc_a: float = float(sched_a["total_vp"])
			if sc_a > best_a_sc:
				best_a_sc = sc_a
				best_amt = amt
		return {
			"valid": true,
			"kind": "resolve_prompt",
			"prompt_kind": p_kind,
			"payload": {"amount": best_amt}
		}

	return {"valid": false, "kind": "idle", "reason": "未识别的子步骤类型"}
