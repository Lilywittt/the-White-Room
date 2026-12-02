class_name WhiteRoomAiBot
extends RefCounted

## 《白屋 · 逃离圣心医院》单机智能对手决策器
## 覆盖开局轮抽、角色天赋选配、晨间轮抽与买牌、子步骤响应及日间最优博弈行动


func step_ai(engine: WhiteRoomEngine, ai_player_id: String = "p2") -> Dictionary:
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


# ==================== 轮抽与选配评估 ====================

func _expected_remaining_nights(engine: WhiteRoomEngine) -> float:
	var cur_day: int = int(engine.state.get("day", 1))
	var tracks: Dictionary = engine.state.get("tracks", {})
	var rem_steps: int = (12 - int(tracks.get("route", 0))) + (7 - int(tracks.get("authority", 0))) + (9 - int(tracks.get("chaos", 0)))
	var est_by_tracks: float = clampf(float(rem_steps) / 3.5, 0.5, 8.0)
	var max_d: float = 10.0 if String(engine.state.get("mode", "solo")) == "solo" else 11.0
	var est_by_day: float = maxf(0.0, max_d - float(cur_day))
	return minf(est_by_tracks, est_by_day)


func _score_effect_value(engine: WhiteRoomEngine, player: Dictionary, eff: Dictionary, nights_left: float) -> float:
	if eff.is_empty():
		return 0.0
	var score: float = 0.0
	var tracks: Dictionary = engine.state.get("tracks", {})
	var cur_san: int = int(player.get("sanity", 70))

	if eff.has("expValue"):
		score += float(eff["expValue"]) * (2.6 + nights_left * 0.9)

	if eff.has("sanityGain"):
		var san_need: float = 0.75 if cur_san < 55 else (0.35 if cur_san < 85 else 0.1)
		score += float(eff["sanityGain"]) * san_need

	if eff.has("sanitySpend"):
		var sp_san: int = int(eff["sanitySpend"])
		var after_san: int = cur_san - sp_san
		if after_san <= 0:
			score -= 45.0
		elif after_san < 20:
			score -= float(sp_san) * 1.35
		else:
			score -= float(sp_san) * 0.45

	if eff.has("bondGain"):
		var cur_bond_g: int = int(player.get("bond", 25))
		var room_b: float = clampf(float(100 - cur_bond_g) / 30.0, 0.05, 1.0)
		score += float(eff["bondGain"]) * 0.22 * room_b
	if eff.has("bondLose"):
		score -= float(eff["bondLose"]) * (0.04 if int(player.get("bond", 25)) >= 80 else 0.14)
	if eff.has("bondSpend"):
		score -= float(eff["bondSpend"]) * (0.04 if int(player.get("bond", 25)) >= 80 else 0.16)
	if eff.has("chooseOne"):
		var best_c_sub: float = 0.0
		for co in eff["chooseOne"]:
			var cod: Dictionary = co as Dictionary
			if cod.has("minBond") and int(player.get("bond", 25)) < int(cod["minBond"]):
				continue
			var c_sub: float = _score_effect_value(engine, player, cod.get("effect", {}), nights_left)
			if c_sub > best_c_sub:
				best_c_sub = c_sub
		score += best_c_sub

	if eff.has("attributes"):
		var at: Dictionary = eff["attributes"]
		for ak in at.keys():
			var dv: float = float(at[ak])
			var w: float = 1.0
			match String(ak):
				"physique": w = 1.05
				"compute": w = 2.1
				"charm": w = 2.6
				"freedom": w = 3.1
				"perception": w = 2.4
				"scheme": w = 2.2
			score += dv * w * maxf(1.2, nights_left)

	if eff.has("resourcesGain"):
		var rg: Dictionary = eff["resourcesGain"]
		for rk in rg.keys():
			var rv: float = float(rg[rk])
			match String(rk):
				"stamina": score += rv * 1.0
				"psy": score += rv * 2.1
				"trust": score += rv * 2.7
				"opp": score += rv * 3.0
				"clue": score += rv * (2.8 if int(tracks.get("route", 0)) < 12 else 1.0)
				"hazard": score += rv * (2.6 if int(tracks.get("chaos", 0)) < 9 else 0.8)

	if eff.has("scaledGain"):
		var sg: Dictionary = eff["scaledGain"]
		var factor: float = 0.0
		if sg.has("perTag"):
			var p_tags: Dictionary = engine.count_player_tags(String(player.get("id", "p1")))
			factor = float(p_tags.get(String(sg["perTag"]), 0))
		elif sg.has("perAllSpendResource"):
			var sp_res: String = String(sg["perAllSpendResource"])
			factor = float((player.get("resources", {}) as Dictionary).get(sp_res, 0))
			var sp_cost_w: float = 1.8
			if sp_res == "opp":
				sp_cost_w = 2.2
			elif sp_res == "hazard":
				sp_cost_w = 2.0 if int(tracks.get("chaos", 0)) < 9 else 0.5
			score -= factor * sp_cost_w
		score += factor * float(sg.get("amount", 0)) * 1.05

	if eff.has("resourcesSpend"):
		var rsp: Dictionary = eff["resourcesSpend"]
		for rk2 in rsp.keys():
			var sv: float = float(rsp[rk2])
			match String(rk2):
				"stamina": score -= sv * 1.0
				"psy": score -= sv * 2.0
				"trust": score -= sv * 2.5
				"opp": score -= sv * 2.6
				"clue": score -= sv * 2.4
				"hazard": score -= sv * 2.2

	if eff.has("advanceAuthority"):
		var adv_a: int = int(eff["advanceAuthority"])
		if int(tracks.get("authority", 0)) < 7:
			score += float(adv_a) * (11.5 + nights_left * 0.8)
		else:
			score += float(adv_a) * 1.5

	if eff.has("advanceChaos"):
		var adv_c: int = int(eff["advanceChaos"])
		if int(tracks.get("chaos", 0)) < 9:
			score += float(adv_c) * (10.5 + nights_left * 0.8)
		else:
			score += float(adv_c) * 1.5

	if eff.has("lightMapNodes") or eff.has("lightOuterMapNodes"):
		var lm: int = int(eff.get("lightMapNodes", 0)) + int(eff.get("lightOuterMapNodes", 0))
		if int(tracks.get("route", 0)) < 12:
			score += float(lm) * (12.0 + nights_left * 0.8)
		else:
			score += float(lm) * 4.5

	if eff.has("drawCards"):
		score += float(eff["drawCards"]) * 4.2
	if eff.has("lookTopPickOne") or bool(eff.get("peekTop2Pick1Free", false)):
		score += 4.8
	if eff.has("salvageFromDiscard"):
		score += 4.2
	if int(eff.get("peekTopBuyCount", 0)) > 0 or bool(eff.get("peekTopBuyOrDiscard", false)):
		score += 2.6
	if eff.has("freeRelationCategory"):
		score += 11.5
	if eff.has("addSelfTokens") or eff.has("addAnyItemTokens"):
		score += 2.5
	if eff.has("extraAutonomyLimit"):
		score += float(eff["extraAutonomyLimit"]) * 3.5 * maxf(1.0, nights_left * 0.6)
	if eff.has("chooseOne"):
		var best_sub: float = 0.0
		for o in eff["chooseOne"]:
			best_sub = maxf(best_sub, _score_effect_value(engine, player, o.get("effect", {}), nights_left))
		score += best_sub

	return score


func _score_card_for_draft(engine: WhiteRoomEngine, player: Dictionary, card_id: String) -> float:
	if not engine._cards_by_id.has(card_id):
		return 0.0
	var card: Dictionary = engine._cards_by_id[card_id]
	var nights: float = _expected_remaining_nights(engine)
	if String(engine.get_phase()).begins_with("setup"):
		nights = 7.0

	var cost: float = float(engine._get_effective_card_cost(player, card))
	var score: float = 6.0 - cost * 0.72

	if card.has("immediateEffect"):
		score += _score_effect_value(engine, player, card["immediateEffect"], nights)

	if card.has("passive"):
		var pas: Dictionary = card["passive"]
		if pas.has("globalCardDiscount"):
			score += float(pas["globalCardDiscount"]) * nights * 2.8
		if pas.has("psyRateBonus") or pas.has("trustRateBonus"):
			score += nights * 2.4
		if pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
			score += nights * 1.9
		if pas.has("autonomyCursorBonus"):
			score += nights * 2.2
		if pas.has("onLightMapNode"):
			score += nights * 2.0
		if pas.has("onPlayTagTriggers"):
			score += nights * 1.8
		if pas.has("nightHighSanityBonus"):
			score += nights * 1.7

	if card.has("blueAction"):
		score += _score_effect_value(engine, player, card["blueAction"], maxf(1.0, nights * 0.5)) * 0.85

	if card.has("vp"):
		var vp_d: Dictionary = card["vp"]
		score += float(vp_d.get("fixed", 0)) * 2.8
		if vp_d.has("perBond") or vp_d.has("perSelfToken") or vp_d.has("perTag"):
			score += 5.5

	var req: Dictionary = card.get("requirements", {})
	if not req.is_empty():
		var req_chk: Dictionary = engine._check_card_requirements(engine.state, player, card)
		if not bool(req_chk["ok"]):
			if String(engine.get_phase()).begins_with("setup"):
				score -= 4.5
			else:
				score -= 6.5

	var c_tags: Array = card.get("tags", [])
	for r in engine._get_player_roles(player):
		var rid: String = String(r["id"])
		if rid == "R01" and c_tags.has("truth"):
			score += 3.0
		elif rid == "R02" and (c_tags.has("psy") or c_tags.has("bond")):
			score += 2.8
		elif rid == "R05" and c_tags.has("trust"):
			score += 2.8
		elif rid == "R06" and c_tags.has("scheme"):
			score += 2.8
		elif rid == "R07" and c_tags.has("outside"):
			score += 2.8
		elif rid == "R08" and (c_tags.has("item") or c_tags.has("place")):
			score += 2.8

	return score


func _score_talent(engine: WhiteRoomEngine, player: Dictionary, talent_id: String) -> float:
	if not engine._talents_by_id.has(talent_id):
		return 0.0
	var tal: Dictionary = engine._talents_by_id[talent_id]
	var eff: Dictionary = tal.get("effect", {})
	var score: float = _score_effect_value(engine, player, eff, 7.5)
	score += float((tal.get("tags", []) as Array).size()) * 1.5
	return score


func _score_role(engine: WhiteRoomEngine, _player: Dictionary, role_id: String) -> float:
	if not engine._roles_by_id.has(role_id):
		return 0.0
	var r: Dictionary = engine._roles_by_id[role_id]
	var score: float = float(r.get("startingStamina", 40)) * 0.9 + float(r.get("startingSanity", 70)) * 0.22
	var s_attrs: Dictionary = r.get("startingAttributes", {})
	for ak in s_attrs.keys():
		score += float(s_attrs[ak]) * 11.0
	var s_res: Dictionary = r.get("startingResources", {})
	for rk in s_res.keys():
		score += float(s_res[rk]) * 2.5
	match role_id:
		"R04": score += 14.0
		"R02": score += 12.0
		"R05": score += 11.5
		"R01": score += 11.0
		"R08": score += 10.5
		"R03": score += 10.0
		"R06": score += 9.5
		"R07": score += 9.5
	return score


func _step_card_draft(engine: WhiteRoomEngine, player: Dictionary, phase: String) -> Dictionary:
	var pid: String = String(player["id"])
	var pack: Array = player["draftPack"]
	var best_cid: String = String(pack[0])
	var best_sc: float = -9999.0
	for cid in pack:
		var cs: String = String(cid)
		var sc: float = _score_card_for_draft(engine, player, cs)
		if sc > best_sc:
			best_sc = sc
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
	var start_sta: int = int(base_preview.get("starting_stamina", 36))
	var buy_cost_each: int = int(engine._balance.get("cardBuyCost", 3))

	var scored_cards: Array[Dictionary] = []
	for cid in drafted_cards:
		var cs: String = String(cid)
		scored_cards.append({"id": cs, "score": _score_card_for_draft(engine, preview_player, cs)})
	scored_cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var keep_cards: Array = []
	var rem_sta: int = start_sta
	for item in scored_cards:
		if keep_cards.size() >= 6:
			break
		if float(item["score"]) < 6.5:
			break
		if rem_sta - buy_cost_each < 16 and keep_cards.size() >= 2:
			break
		if rem_sta >= buy_cost_each:
			keep_cards.append(String(item["id"]))
			rem_sta -= buy_cost_each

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
	var reserve_sta: int = 18 if (mode == "solo" and cur_day >= 5) else (16 if cur_day >= 6 else 10)
	var min_score: float = 12.0 if (mode == "solo" and cur_day >= 7) else (8.5 if cur_day >= 7 else 6.8)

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
		if float(item["score"]) < min_score:
			break
		if rem_sta - buy_cost < reserve_sta and (not buy_ids.is_empty() or not (player["hand"] as Array).is_empty() or mode == "solo"):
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
	var score: float = 12.0 if int(tracks.get("route", 0)) < 12 else 2.0
	score += float(ring) * 3.0 + float(nd.get("vp", 0)) * 3.5

	if nd.has("reward"):
		score += _score_effect_value(engine, player, nd["reward"], _expected_remaining_nights(engine))

	var owners: Dictionary = engine.state.get("mapNodeOwners", {})
	for nb_id in nd.get("neighbors", []):
		var nbs: String = String(nb_id)
		if not owners.has(nbs) and engine._map_nodes_by_id.has(nbs):
			var nb_ring: int = int(engine._map_nodes_by_id[nbs].get("ring", 1))
			if nb_ring > ring:
				score += 2.2

	var san_cost: int = engine.get_map_node_sanity_cost(node_id, 0)
	if san_cost > 0:
		var after_san: int = int(player["sanity"]) - san_cost
		var has_r03: bool = (player.get("roleIds", []) as Array).has("R03")
		if after_san <= 0:
			score -= 80.0
		elif after_san < 20:
			score -= float(san_cost) * 2.2
		else:
			score -= float(san_cost) * (0.9 if has_r03 else 1.55)
	else:
		score += 8.0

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
			if float(item["score"]) >= 7.2 and rem_sta - b_cost >= 6:
				buy_list.append(String(item["id"]))
				rem_sta -= b_cost
		payload = {"buy_card_ids": buy_list}

	elif p_kind == "light_map_node":
		var v_nodes: Array = prompt.get("valid_node_ids", [])
		payload = {"node_id": _pick_best_map_node(engine, player, v_nodes)}

	elif p_kind == "place_item_token":
		var v_cards: Array = prompt.get("valid_card_ids", [])
		var best_tcid: String = String(v_cards[0]) if not v_cards.is_empty() else ""
		var best_tsc: float = -999.0
		var c_toks: Dictionary = player.get("cardTokens", {})
		for cid in v_cards:
			var cs: String = String(cid)
			var card: Dictionary = engine._cards_by_id.get(cs, {})
			var cur_t: int = int(c_toks.get(cs, 0))
			var tsc: float = 1.0
			if card.has("vp") and (card["vp"] as Dictionary).has("perSelfToken"):
				var max_vp: int = int((card["vp"] as Dictionary).get("maxTotal", 4))
				var per_t: int = maxi(1, int((card["vp"] as Dictionary).get("perSelfToken", 2)))
				if cur_t < max_vp * per_t:
					tsc += 5.0
			if card.has("blueAction") and (card["blueAction"] as Dictionary).has("spendSelfTokens"):
				tsc += 4.0
			if tsc > best_tsc:
				best_tsc = tsc
				best_tcid = cs
		payload = {"card_id": best_tcid}

	elif p_kind == "free_relation":
		var v_pans: Array = prompt.get("valid_panel_ids", [])
		var best_pan: String = String(v_pans[0]) if not v_pans.is_empty() else ""
		var best_psc: float = -999.0
		var prio_map: Dictionary = {
			"sky_tree": 20.0,
			"nurse": 19.0,
			"kishimoto": 17.5,
			"liulan": 17.0,
			"yangdai": 16.5,
			"wooden_cabin": 15.5,
			"teacher_ye": 22.0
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
			var osc: float = _score_effect_value(engine, player, o.get("effect", {}), nights)
			if osc > best_osc:
				best_osc = osc
				best_oid = String(o["id"])
		payload = {"option_id": best_oid}

	elif p_kind == "choose_burst_amount":
		var b_max: int = int(prompt.get("max", 3))
		var b_min: int = int(prompt.get("min", 3))
		var bonus_at: int = int(prompt.get("bonus_draw_at_least", 0))
		var chosen_amt: int = b_max
		if bonus_at > 0 and b_max >= bonus_at:
			chosen_amt = b_max
		else:
			chosen_amt = maxi(b_min, b_max)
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


# ==================== 日间行动综合评分决策 ====================

func _build_smart_payment_plan(engine: WhiteRoomEngine, player: Dictionary, card_id: String, check_info: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var max_plan: Dictionary = check_info.get("max_offset_plan", check_info["auto_plan"])
	var p_res: Dictionary = player["resources"]
	var cur_trust: int = int(p_res["trust"])
	var cur_psy: int = int(p_res["psy"])

	var want_save_trust: bool = false
	if int(max_plan.get("trust", 0)) > 0 and cur_trust >= 3 and cur_trust <= 6:
		for pan_id in ["teacher_ye", "nurse", "kishimoto", "liulan", "yangdai"]:
			var p_info: Dictionary = engine.get_panel_action_info(pid, pan_id)
			if bool(p_info.get("ok", false)) and not bool(p_info["has_seat"]) and int(p_info["seats"].size()) < int(p_info["max_seats"]):
				want_save_trust = true
				break

	var target_psy: int = int(max_plan.get("psy", 0))
	var target_trust: int = 0 if want_save_trust else int(max_plan.get("trust", 0))
	# 若拥有珂珂且今日尚未发动主动技能，优先保留 2 点异能给技能摸牌
	if (player.get("roleIds", []) as Array).has("R04") and not (player.get("activatedRolesToday", []) as Array).has("R04") and cur_psy - target_psy < 2:
		target_psy = maxi(0, cur_psy - 2)

	var alt: Dictionary = engine.compute_payment_plan(pid, card_id, target_psy, target_trust)
	if bool(alt.get("ok", false)) and int(p_res["stamina"]) - int(alt["stamina"]) >= 3:
		return alt["plan"]

	return max_plan


func _score_play_card_now(engine: WhiteRoomEngine, player: Dictionary, card_id: String, check_info: Dictionary) -> float:
	var card: Dictionary = engine._cards_by_id[card_id]
	var nights: float = _expected_remaining_nights(engine)
	var eff_cost: float = float(check_info["effective_cost"])
	var plan: Dictionary = check_info.get("max_offset_plan", check_info["auto_plan"])
	var sta_paid: float = float(plan["stamina"])

	var score: float = 16.0 - sta_paid * 0.95 - float(plan["psy"]) * 1.4 - float(plan["trust"]) * 1.9
	if eff_cost <= 2.0:
		score += 4.0

	if card.has("immediateEffect"):
		score += _score_effect_value(engine, player, card["immediateEffect"], nights) * 1.35

	if card.has("passive"):
		var pas: Dictionary = card["passive"]
		if pas.has("globalCardDiscount"):
			score += float(pas["globalCardDiscount"]) * nights * 3.4 + 6.0
		if pas.has("psyRateBonus") or pas.has("trustRateBonus"):
			score += nights * 2.8 + 4.0
		if pas.has("tagDiscounts") or pas.has("anyTagDiscounts"):
			score += nights * 2.2 + 3.0
		if pas.has("autonomyCursorBonus"):
			score += nights * 2.6 + 3.0
		if pas.has("onLightMapNode"):
			score += nights * 2.5 + 3.0
		if pas.has("onPlayTagTriggers"):
			score += nights * 2.3 + 3.0
		if pas.has("nightHighSanityBonus") and int(player["sanity"]) >= 75:
			score += nights * 2.4 + 3.0

	if card.has("blueAction"):
		score += _score_effect_value(engine, player, card["blueAction"], maxf(1.0, nights * 0.5))

	if card.has("vp"):
		var vp_val: int = engine._calculate_card_vp(player, card)
		score += float(vp_val) * 3.5
		if (card["vp"] as Dictionary).has("perSelfToken"):
			score += nights * 2.0

	var c_tags: Array = card.get("tags", [])
	for entry in engine._get_player_passive_entries(player):
		var p_d: Dictionary = entry["passive"]
		if p_d.has("onPlayTagTriggers"):
			for trig in p_d["onPlayTagTriggers"]:
				for tg in c_tags:
					if (trig.get("tags", []) as Array).has(String(tg)):
						score += 3.5
						break

	return score


func _step_day_action(engine: WhiteRoomEngine, player: Dictionary) -> Dictionary:
	var pid: String = String(player["id"])
	var cur_san: int = int(player["sanity"])
	var p_res: Dictionary = player["resources"]
	var cur_sta: int = int(p_res["stamina"])
	var cur_day: int = int(engine.state.get("day", 1))
	var mode: String = String(engine.state.get("mode", "solo"))
	var tracks: Dictionary = engine.state.get("tracks", {})

	# 1. 理智归零疯狂状态紧急脱困
	if cur_san <= 0:
		var std_list: Array[Dictionary] = engine.get_standard_actions_status(pid)
		var med_cost: int = 10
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
		if disc_ok and cur_sta + (player["hand"] as Array).size() >= med_cost:
			var worst_cid: String = String((player["hand"] as Array)[0])
			var d_res: Dictionary = engine.perform_standard_action(pid, "discard_card", worst_cid)
			return {"ok": bool(d_res["ok"]), "acted": true, "action_type": "standard_action", "action_key": "discard_card", "phase": engine.get_phase(), "active_player_id": engine.get_active_player_id()}
		var p_mad: Dictionary = engine.pass_turn(pid)
		return {"ok": bool(p_mad["ok"]), "acted": true, "action_type": "pass_turn", "phase": engine.get_phase(), "active_player_id": engine.get_active_player_id()}

	# 收集全部候选日间动作并选最高分执行
	var candidates: Array[Dictionary] = []
	var rem_route: int = maxi(0, 12 - int(tracks["route"]))
	var rem_auth: int = maxi(0, 7 - int(tracks["authority"]))
	var rem_chaos: int = maxi(0, 9 - int(tracks["chaos"]))
	var rem_total_tracks: int = rem_route + rem_auth + rem_chaos

	# A. 抢先宣告已达标里程碑（双人抢位高优，单人优先确保三轨突围）
	for ms in engine.get_milestones_status(pid):
		if bool(ms["ok"]):
			if mode != "solo":
				candidates.append({"score": 96.0, "kind": "claim_milestone", "id": String(ms["id"])})
			elif rem_total_tracks == 0 or (rem_total_tracks <= 2 and cur_sta >= 26):
				candidates.append({"score": 84.0, "kind": "claim_milestone", "id": String(ms["id"])})

	# B. 兑现无计分用途的物品标记
	for sk in engine.get_activatable_skills(pid):
		if not bool(sk["ok"]):
			continue
		var sk_kind: String = String(sk["kind"])
		var sk_id: String = String(sk["id"])
		if sk_kind == "token_redeem":
			var c_def: Dictionary = engine._cards_by_id.get(sk_id, {})
			if not c_def.has("vp") or not (c_def["vp"] as Dictionary).has("perSelfToken"):
				candidates.append({"score": 88.0, "kind": "redeem_tokens", "id": sk_id})
		elif sk_kind == "role_action":
			candidates.append({"score": 63.0, "kind": "role_action", "id": sk_id})
		elif sk_kind == "blue_action":
			var b_eff: Dictionary = sk.get("effect", {})
			var b_sc: float = 46.0 + _score_effect_value(engine, player, b_eff, _expected_remaining_nights(engine))
			if b_eff.has("sanitySpend") and cur_san - int(b_eff["sanitySpend"]) < 25:
				b_sc -= 30.0
			if b_eff.has("resourcesSpend") and (b_eff["resourcesSpend"] as Dictionary).has("opp") and cur_san < 35:
				b_sc -= 18.0
			candidates.append({"score": b_sc, "kind": "blue_action", "id": sk_id})

	# C. 建立话事人关系或购买地点地图（卡位博弈）
	var nights_rem: float = _expected_remaining_nights(engine)
	for pan_def in engine._balance.get("autonomyPanels", []):
		var pan_id: String = String(pan_def["id"])
		var p_info: Dictionary = engine.get_panel_action_info(pid, pan_id)
		if not bool(p_info.get("ok", false)):
			continue

		if bool(p_info["can_build_seat"]):
			var is_prim_seat: bool = bool(p_info.get("can_build_seat_primary", true))
			var seat_sta_c: int = int(p_info.get("seat_stamina_cost", 14))
			if is_prim_seat or cur_sta >= seat_sta_c + 8 or pan_id == "teacher_ye":
				var seat_sc: float = 40.0 + nights_rem * 4.5
				if pan_id == "teacher_ye":
					seat_sc = 93.0 if int(tracks.get("authority", 0)) < 7 else 74.0
				elif pan_id == "nurse":
					seat_sc = 56.0 + nights_rem * 4.2
				elif pan_id == "sky_tree":
					seat_sc = 55.0 + nights_rem * 4.2
				elif pan_id == "kishimoto" or pan_id == "liulan" or pan_id == "yangdai":
					seat_sc = 50.0 + nights_rem * 3.8
				elif pan_id == "wooden_cabin":
					seat_sc = 52.0 + nights_rem * 3.0
				if not is_prim_seat:
					seat_sc -= 14.0
				if mode != "solo" and int(p_info["max_seats"]) - int((p_info["seats"] as Array).size()) == 1:
					seat_sc += 9.0
				candidates.append({"score": seat_sc, "kind": "build_seat", "id": pan_id, "pay_mode": "primary" if is_prim_seat else "stamina"})

		if bool(p_info["can_visit"]):
			var eff_cur: int = int(p_info["effective_cursor"])
			var rew_val: int = int(p_info["current_reward_value"])
			var rew_type: String = String(p_info["track_reward_type"])
			var vis_sc: float = 28.0 + float(eff_cur) * 5.2
			if rew_type == "sanity":
				if cur_san < 60:
					vis_sc = 52.0 + float(rew_val) * 0.9
				elif cur_san >= 90:
					vis_sc = 8.0
			elif rew_type == "draw":
				vis_sc = 45.0 + float(rew_val) * 8.5
			elif rew_type == "salvage":
				vis_sc = (42.0 + float(rew_val) * 3.5) if not (engine.state["discardPile"] as Array).is_empty() else 6.0
			elif rew_type == "stamina":
				vis_sc = 34.0 + float(rew_val) * 1.8
			else:
				vis_sc = 36.0 + float(rew_val) * 3.2

			if bool(p_info["has_seat"]):
				vis_sc += 7.5

			var pay_mode: String = "auto"
			if bool(p_info["can_visit_opp"]):
				pay_mode = "opp"
				# 低理智时若非前往天空之树恢复理智，且游标不高，保留机会在夜间恢复理智
				if cur_san < 32 and rew_type != "sanity" and int(p_res["opp"]) <= 2 and eff_cur < 4:
					if bool(p_info["can_visit_trust"]) and int(p_res["trust"]) >= 6:
						pay_mode = "trust"
					else:
						vis_sc -= 28.0
			elif bool(p_info["can_visit_trust"]):
				pay_mode = "trust"
				vis_sc -= 4.0

			if rew_val > 0 or bool(p_info["has_seat"]):
				candidates.append({"score": vis_sc, "kind": "visit_panel", "id": pan_id, "pay_mode": pay_mode})

	# D. 花 4 线索点亮地图推进路线
	var route_chk: Dictionary = engine.can_advance_route_with_clues(pid)
	if bool(route_chk["ok"]):
		var best_nid: String = _pick_best_map_node(engine, player, route_chk["valid_node_ids"])
		if best_nid != "":
			var n_sc: float = _score_map_node_choice(engine, player, best_nid)
			if n_sc > -25.0:
				var clue_act_sc: float = (70.0 if int(tracks["route"]) < 12 else 38.0) + maxf(0.0, n_sc) * 0.65
				candidates.append({"score": clue_act_sc, "kind": "clue_route", "node_id": best_nid})

	# E. 花 4 隐患推进全局混乱
	var chaos_chk: Dictionary = engine.can_advance_chaos_with_hazards(pid)
	if bool(chaos_chk["ok"]):
		var next_chaos: int = int(tracks["chaos"]) + 1
		var c_bonus: float = 10.0 if (next_chaos == 3 or next_chaos == 6 or next_chaos == 8) else 0.0
		candidates.append({"score": 68.0 + c_bonus, "kind": "hazard_chaos"})

	# F. 打出手牌（单人后期若未推三轨则降权，推轨牌大幅加权）
	var solo_late_urgency: bool = mode == "solo" and cur_day >= 7 and rem_total_tracks > 0
	for cid in player["hand"]:
		var cs: String = String(cid)
		var c_chk: Dictionary = engine.can_play_card(pid, cs)
		if bool(c_chk["ok"]):
			var play_sc: float = _score_play_card_now(engine, player, cs, c_chk)
			if solo_late_urgency:
				var imm_e: Dictionary = engine._cards_by_id[cs].get("immediateEffect", {})
				var pushes_needed_track: bool = (
					(rem_auth > 0 and int(imm_e.get("advanceAuthority", 0)) > 0)
					or (rem_chaos > 0 and int(imm_e.get("advanceChaos", 0)) > 0)
					or (rem_route > 0 and (int(imm_e.get("lightMapNodes", 0)) > 0 or int(imm_e.get("lightOuterMapNodes", 0)) > 0))
				)
				if pushes_needed_track:
					play_sc += 42.0
				elif cur_day >= 8:
					play_sc -= 26.0
			if play_sc > 14.0:
				var plan: Dictionary = _build_smart_payment_plan(engine, player, cs, c_chk)
				candidates.append({"score": play_sc, "kind": "play_card", "id": cs, "plan": plan})

	# G. 开启优势终局奖项
	if cur_day >= 4:
		for aw in engine.get_awards_status(pid):
			if not bool(aw["ok"]):
				continue
			var f_cost: int = int(aw["fund_cost"])
			if cur_sta < f_cost + 8:
				continue
			var my_v: int = int(aw["current_value"])
			if mode == "solo":
				if rem_total_tracks == 0 and my_v >= int(aw["solo_threshold"]):
					candidates.append({"score": 52.0 - float(f_cost) * 0.6, "kind": "fund_award", "id": String(aw["id"])})
			else:
				var p_vals: Dictionary = aw["player_values"]
				var opp_v: int = 0
				for op_k in p_vals.keys():
					if String(op_k) != pid:
						opp_v = maxi(opp_v, int(p_vals[op_k]))
				var margin_req: int = 15 if String(aw["metric"]) == "bond_value" else 2
				if my_v >= opp_v + margin_req and my_v > 0:
					candidates.append({"score": 56.0 - float(f_cost) * 0.5, "kind": "fund_award", "id": String(aw["id"])})

	# H. 标准行动（保命冥想与中后期富余体力冲刺三轨）
	var late_push: bool = (mode == "solo" and cur_day >= 5) or (mode != "solo" and cur_day >= 7)
	for st_item in engine.get_standard_actions_status(pid):
		if not bool(st_item["ok"]):
			continue
		var s_key: String = String(st_item["key"])
		var s_cost: int = int(st_item["cost"])

		if s_key == "meditate" and (cur_san < 20 or (late_push and rem_route > 0 and int(tracks["authority"]) < 5 and cur_san <= 24)):
			candidates.append({"score": 68.0, "kind": "standard_action", "id": "meditate"})
		elif s_key == "cooperate_exp":
			var cur_auth: int = int(tracks["authority"])
			var need_ring_unlock: bool = (cur_auth < 5 and rem_route > 0)
			if late_push or (cur_day >= 4 and cur_sta >= s_cost + 8) or (need_ring_unlock and cur_day >= 3 and cur_sta >= s_cost + 6):
				var auth_sc: float = (64.0 if late_push else 42.0) + float(7 - cur_auth) * 2.8 + (14.0 if need_ring_unlock else 0.0)
				if mode == "solo" and cur_day >= 8:
					auth_sc += 32.0
				candidates.append({"score": auth_sc, "kind": "standard_action", "id": "cooperate_exp"})
		elif s_key == "sabotage":
			var cur_ch: int = int(tracks["chaos"])
			if late_push or (cur_day >= 4 and cur_sta >= s_cost + 8):
				var ch_sc: float = (62.0 if late_push else 40.0) + float(9 - cur_ch) * 2.5
				if mode == "solo" and cur_day >= 8:
					ch_sc += 32.0
				candidates.append({"score": ch_sc, "kind": "standard_action", "id": "sabotage"})
		elif s_key == "scout_route":
			var cur_rt: int = int(tracks["route"])
			if cur_rt < 12 and (late_push or (cur_day >= 4 and cur_sta >= s_cost + 8)):
				var valid_ns: Array[String] = engine.get_legal_map_nodes(pid, false)
				var best_sn: String = _pick_best_map_node(engine, player, valid_ns)
				if best_sn != "" and (_score_map_node_choice(engine, player, best_sn) > -40.0 or late_push):
					var rt_sc: float = (63.0 if late_push else 41.0) + float(12 - cur_rt) * 2.6
					if mode == "solo" and cur_day >= 8:
						rt_sc += 32.0
					candidates.append({"score": rt_sc, "kind": "standard_action", "id": "scout_route"})
		elif s_key == "act_cute":
			if cur_day <= 2 and cur_sta >= s_cost + 16 and int((player["attributes"] as Dictionary)["freedom"]) == 0:
				candidates.append({"score": 26.0, "kind": "standard_action", "id": "act_cute"})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	for cand in candidates:
		if float(cand["score"]) < 15.0:
			break
		var c_kind: String = String(cand["kind"])
		var exec_res: Dictionary = {}
		match c_kind:
			"claim_milestone":
				exec_res = engine.claim_milestone(pid, String(cand["id"]))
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
