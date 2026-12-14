class_name EndgameView
extends Control

## 《白屋 · 逃离圣心医院》v2.2.0 终局结算与策略复盘台（1920 × 1080）
## 对标《殖民火星》GameEnd 核心复盘体验：
## 1. 平实直白的胜负标题与下一级挑战目标，零口号、零凑四字废话
## 2. 总览页：横向对齐总分对比表 + 三轨推进贡献表 + 高分单卡与奖项真实结算明细 + 纯粹量纲双折线生长图
## 3. 牌面页：支持双方玩家切换、6 类极简筛选、3 维排序，0 分牌顶零文字污染，仅得分牌挂分值标
## 4. 地图与日志页：双方真实角色色盘三环地图快照 + 全部/关键节点日志过滤，完整支持往期病历复盘

signal play_again_requested()
signal back_to_box_requested()
signal back_to_archive_requested()
signal start_first_standard_match_requested()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const HospitalMapBoardScript := preload("res://scripts/ui/board/hospital_map_board.gd")

var match_state: Dictionary = {}
var full_engine_state: Dictionary = {}
var scores: Array = []
var history_context: Dictionary = {}

var active_tab: String = "overview"
var viewed_deck_pid: String = "p1"
var deck_filter: String = "all"
var deck_sort: String = "order"
var deck_page: int = 0
var log_filter: String = "all"
var log_page: int = 0
var detail_scroll: int = 0

var _enriched_scores: Array[Dictionary] = []
var _tab_rects: Dictionary = {}
var _player_switch_rects: Dictionary = {}
var _filter_rects: Dictionary = {}
var _sort_rects: Dictionary = {}
var _log_filter_rects: Dictionary = {}
var _page_rects: Dictionary = {}
var _again_rect: Rect2 = Rect2()
var _box_rect: Rect2 = Rect2()
var _archive_back_rect: Rect2 = Rect2()
var _copy_code_rect: Rect2 = Rect2()
var _detail_box_rect: Rect2 = Rect2()
var _vp_chart_rect: Rect2 = Rect2()
var _track_chart_rect: Rect2 = Rect2()

var _hover_id: String = ""
var _hover_mouse: Vector2 = Vector2(-999.0, -999.0)
var _copy_notice: String = ""
var _copy_notice_timer: float = 0.0

var _anim_t: float = 0.0
var _entrance_prog: float = 0.0
var _chart_prog: float = 0.0
var _stamp_scale: float = 2.6
var _stamp_alpha: float = 0.0
var _particles: Array[Dictionary] = []

var _deck_container: Control
var _badge_overlay: Control
var _spawned_cards: Array[Control] = []
var _recap_map: HospitalMapBoardScript = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 200

	_deck_container = Control.new()
	_deck_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_deck_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_deck_container)

	_badge_overlay = Control.new()
	_badge_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_overlay.z_index = 60
	_badge_overlay.draw.connect(_draw_deck_card_badges)
	add_child(_badge_overlay)

	_init_particles()


func _init_particles() -> void:
	_particles.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	for _i in range(52):
		_particles.append({
			"x": rng.randf_range(0.0, 1920.0),
			"y": rng.randf_range(0.0, 1080.0),
			"vx": rng.randf_range(-14.0, 18.0),
			"vy": rng.randf_range(-28.0, -9.0),
			"r": rng.randf_range(1.6, 4.2),
			"phase": rng.randf_range(0.0, TAU),
			"alpha": rng.randf_range(0.26, 0.78)
		})


func show_results(state_data: Dictionary, score_list: Array, engine_state: Dictionary = {}, history_ctx: Dictionary = {}) -> void:
	match_state = state_data
	scores = score_list
	full_engine_state = engine_state
	history_context = history_ctx.duplicate(true)

	active_tab = "overview"
	viewed_deck_pid = "p1"
	deck_filter = "all"
	deck_sort = "order"
	deck_page = 0
	log_filter = "all"
	log_page = 0
	detail_scroll = 0
	_copy_notice = ""
	_copy_notice_timer = 0.0
	_build_enriched_scores()

	visible = true
	var is_hist := bool(history_context.get("is_history", false))
	_entrance_prog = 0.0
	_chart_prog = 0.0
	_stamp_scale = 1.35 if is_hist else 2.4
	_stamp_alpha = 0.0

	var tw := create_tween()
	if is_hist:
		tw.tween_property(self, "_entrance_prog", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "_chart_prog", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "_stamp_scale", 1.0, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "_stamp_alpha", 1.0, 0.16)
	else:
		tw.tween_property(self, "_entrance_prog", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "_chart_prog", 1.0, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "_stamp_scale", 1.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "_stamp_alpha", 1.0, 0.18)
		tw.tween_callback(func():
			Sfx.play_stamp()
		)

	_rebuild_sub_views()
	var init_w := size.x if size.x > 400.0 else 1920.0
	_sync_footer_button_rects(init_w)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	if _copy_notice_timer > 0.0:
		_copy_notice_timer = maxf(0.0, _copy_notice_timer - delta)
		if _copy_notice_timer <= 0.0:
			_copy_notice = ""
	for pt in _particles:
		var nx := float(pt["x"]) + float(pt["vx"]) * delta + sin(_anim_t * 0.9 + float(pt["phase"])) * 4.5 * delta
		var ny := float(pt["y"]) + float(pt["vy"]) * delta
		if ny < -10.0:
			ny = 1090.0
		if nx < -10.0:
			nx = 1930.0
		elif nx > 1930.0:
			nx = -10.0
		pt["x"] = nx
		pt["y"] = ny
	queue_redraw()


# ==================== 数据权威提取与向后兼容兜底 ====================

func is_tutorial_v247_result() -> bool:
	return bool(full_engine_state.get("isTutorialV247", match_state.get("is_tutorial_v247", false)))


func get_start_formal_button_rect() -> Rect2:
	return _again_rect


func get_back_box_button_rect() -> Rect2:
	return _box_rect


func _get_player_dict(pid: String) -> Dictionary:
	var players: Array = full_engine_state.get("players", [])
	for p in players:
		if typeof(p) == TYPE_DICTIONARY and String(p.get("id", "")) == pid:
			return p
	if pid == "p1" and not players.is_empty() and typeof(players[0]) == TYPE_DICTIONARY:
		return players[0]
	return {}


func _count_p_tags(p_dict: Dictionary) -> Dictionary:
	var counts: Dictionary = {}
	for rid in p_dict.get("roleIds", []):
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid), {})
		for tg in rdef.get("tags", []):
			counts[String(tg)] = int(counts.get(String(tg), 0)) + 1
	for tid in p_dict.get("talentIds", []):
		var tdef: Dictionary = GameDB.talents_by_id.get(String(tid), {})
		for tg2 in tdef.get("tags", []):
			counts[String(tg2)] = int(counts.get(String(tg2), 0)) + 1
	for gid in p_dict.get("inPlayGreens", []):
		var gdef: Dictionary = GameDB.cards_by_id.get(String(gid), {})
		for tg3 in gdef.get("tags", []):
			counts[String(tg3)] = int(counts.get(String(tg3), 0)) + 1
	for bid in p_dict.get("inPlayBlues", []):
		var bdef: Dictionary = GameDB.cards_by_id.get(String(bid), {})
		for tg4 in bdef.get("tags", []):
			counts[String(tg4)] = int(counts.get(String(tg4), 0)) + 1
	for btg in p_dict.get("bonusTags", []):
		counts[String(btg)] = int(counts.get(String(btg), 0)) + 1
	return counts


func _estimate_single_card_vp(p_dict: Dictionary, cdef: Dictionary) -> int:
	if not cdef.has("vp") or typeof(cdef["vp"]) != TYPE_DICTIONARY:
		return 0
	var vp_d: Dictionary = cdef["vp"]
	if vp_d.is_empty():
		return 0
	var score := int(vp_d.get("fixed", 0))
	var mult := int(vp_d.get("multiplier", 1))
	if vp_d.has("perSelfToken") and int(vp_d["perSelfToken"]) > 0:
		var cid := String(cdef.get("id", ""))
		var toks := int((p_dict.get("cardTokens", {}) as Dictionary).get(cid, 0))
		score += int(toks / maxi(1, int(vp_d["perSelfToken"]))) * mult
	if vp_d.has("perBond") and int(vp_d["perBond"]) > 0:
		var b_val := int(p_dict.get("bond", 0))
		score += int(b_val / maxi(1, int(vp_d["perBond"]))) * mult
	if vp_d.has("perSanity") and int(vp_d["perSanity"]) > 0:
		var s_val := int(p_dict.get("sanity", 0))
		score += int(s_val / maxi(1, int(vp_d["perSanity"]))) * mult
	if vp_d.has("perSettledEvent") and int(vp_d["perSettledEvent"]) > 0:
		var ev_cnt := (p_dict.get("settledEvents", []) as Array).size()
		score += int(ev_cnt / maxi(1, int(vp_d["perSettledEvent"]))) * mult
	if vp_d.has("perAllAutonomySeats") and int(vp_d["perAllAutonomySeats"]) > 0:
		var all_seats := 0
		var pans_all: Dictionary = full_engine_state.get("autonomyPanels", {})
		for pk in pans_all.keys():
			all_seats += ((pans_all[pk] as Dictionary).get("seats", []) as Array).size()
		score += int(all_seats / maxi(1, int(vp_d["perAllAutonomySeats"]))) * mult
	if vp_d.has("perOwnAutonomySeats") and int(vp_d["perOwnAutonomySeats"]) > 0:
		var own_seats := 0
		var pid_s := String(p_dict.get("id", ""))
		var pans_own: Dictionary = full_engine_state.get("autonomyPanels", {})
		for pk2 in pans_own.keys():
			for s_owner in (pans_own[pk2] as Dictionary).get("seats", []):
				if String(s_owner) == pid_s:
					own_seats += 1
		score += int(own_seats / maxi(1, int(vp_d["perOwnAutonomySeats"]))) * mult
	if vp_d.has("perTag") and typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
		var pt: Dictionary = vp_d["perTag"]
		var per_n := maxi(1, int(pt.get("per", 1)))
		var t_cnt := int(_count_p_tags(p_dict).get(String(pt.get("tag", "")), 0))
		score += int(t_cnt / per_n) * mult
	if vp_d.has("maxTotal"):
		score = mini(int(vp_d["maxTotal"]), score)
	elif vp_d.has("maxVp"):
		score = mini(int(vp_d["maxVp"]), score)
	return score


func _build_enriched_scores() -> void:
	_enriched_scores.clear()
	for raw_sc in scores:
		if typeof(raw_sc) != TYPE_DICTIONARY:
			continue
		var sc: Dictionary = (raw_sc as Dictionary).duplicate(true)
		var pid := String(sc.get("player_id", sc.get("playerId", "p1")))
		var p_dict := _get_player_dict(pid)

		if not sc.has("role_ids"):
			sc["role_ids"] = p_dict.get("roleIds", [match_state.get("primary_role_id", "R01")])
		if not sc.has("talent_ids"):
			sc["talent_ids"] = p_dict.get("talentIds", [])
		if not sc.has("stamina_tiebreaker"):
			sc["stamina_tiebreaker"] = int((p_dict.get("resources", {}) as Dictionary).get("stamina", 0))

		if not sc.has("track_steps") or typeof(sc["track_steps"]) != TYPE_DICTIONARY:
			var pst: Dictionary = (full_engine_state.get("playerStats", {}) as Dictionary).get(pid, {})
			var rs := int(pst.get("routeSteps", 0))
			var aus := int(pst.get("authoritySteps", 0))
			var cs := int(pst.get("chaosSteps", 0))
			sc["track_steps"] = {
				"route": rs,
				"authority": aus,
				"chaos": cs,
				"total": rs + aus + cs,
				"actions": int(pst.get("actionsTaken", 0)),
				"visits": int(pst.get("autonomyVisits", 0)),
				"seats": int(pst.get("relationsBuilt", 0)),
				"stamina_spent": int(pst.get("staminaSpent", 0))
			}

		if not sc.has("card_details"):
			var c_details: Array[Dictionary] = []
			var played_all: Array = []
			played_all.append_array(p_dict.get("inPlayGreens", []))
			played_all.append_array(p_dict.get("inPlayBlues", []))
			played_all.append_array(p_dict.get("settledEvents", []))
			for cid_v in played_all:
				var cid := String(cid_v)
				if GameDB.cards_by_id.has(cid):
					var cdef: Dictionary = GameDB.cards_by_id[cid]
					var cvp := _estimate_single_card_vp(p_dict, cdef)
					if cvp != 0:
						c_details.append({
							"id": cid,
							"name": String(cdef.get("name", cid)),
							"type": String(cdef.get("type", "green")),
							"cost": int(cdef.get("cost", 0)),
							"vp": cvp,
							"basis": ""
						})
			c_details.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if int(a["vp"]) != int(b["vp"]):
					return int(a["vp"]) > int(b["vp"])
				return int(a["cost"]) > int(b["cost"])
			)
			sc["card_details"] = c_details

		if not sc.has("milestone_details"):
			var m_details: Array[Dictionary] = []
			for cm in full_engine_state.get("claimedMilestones", []):
				if typeof(cm) == TYPE_DICTIONARY and String(cm.get("playerId", "")) == pid:
					var mid := String(cm.get("milestoneId", ""))
					var mdef: Dictionary = GameDB.milestones_by_id.get(mid, {})
					m_details.append({"id": mid, "name": String(mdef.get("name", mid)), "vp": int(mdef.get("vp", 6))})
			sc["milestone_details"] = m_details

		if not sc.has("award_details"):
			sc["award_details"] = []

		_enriched_scores.append(sc)


func _get_score_for_pid(pid: String) -> Dictionary:
	for sc in _enriched_scores:
		if String(sc.get("player_id", sc.get("playerId", ""))) == pid:
			return sc
	if not _enriched_scores.is_empty():
		return _enriched_scores[0]
	return {}


# ==================== 子视图与实体卡牌陈列 ====================

func _clear_sub_views() -> void:
	for c in _spawned_cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_spawned_cards.clear()
	if _recap_map != null and is_instance_valid(_recap_map):
		_recap_map.queue_free()
	_recap_map = null
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _collect_deck_items(pid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p_dict := _get_player_dict(pid)
	if p_dict.is_empty():
		return out

	var sc_entry := _get_score_for_pid(pid)
	var vp_map: Dictionary = {}
	for cd in sc_entry.get("card_details", []):
		if typeof(cd) == TYPE_DICTIONARY:
			vp_map[String(cd.get("id", ""))] = int(cd.get("vp", 0))

	var seq_idx := 0
	if deck_filter == "all" or deck_filter == "role_talent":
		for rid in p_dict.get("roleIds", []):
			var rs := String(rid)
			if GameDB.roles_by_id.has(rs):
				out.append({"kind": "role", "data": GameDB.roles_by_id[rs], "vp": 0, "cost": 999, "seq": seq_idx})
				seq_idx += 1
		for tid in p_dict.get("talentIds", []):
			var ts := String(tid)
			if GameDB.talents_by_id.has(ts):
				out.append({"kind": "talent", "data": GameDB.talents_by_id[ts], "vp": 0, "cost": 998, "seq": seq_idx})
				seq_idx += 1

	var ordered_cids: Array[String] = []
	var seen: Dictionary = {}
	for raw_ord in p_dict.get("playedCardOrder", []):
		var os := String(raw_ord)
		if not seen.has(os):
			seen[os] = true
			ordered_cids.append(os)
	for bid in p_dict.get("inPlayBlues", []):
		var bs := String(bid)
		if not seen.has(bs):
			seen[bs] = true
			ordered_cids.append(bs)
	for gid in p_dict.get("inPlayGreens", []):
		var gs := String(gid)
		if not seen.has(gs):
			seen[gs] = true
			ordered_cids.append(gs)
	for eid in p_dict.get("settledEvents", []):
		var es := String(eid)
		if not seen.has(es):
			seen[es] = true
			ordered_cids.append(es)

	var tok_map: Dictionary = p_dict.get("cardTokens", {})
	for cid in ordered_cids:
		if not GameDB.cards_by_id.has(cid):
			continue
		var cdef: Dictionary = GameDB.cards_by_id[cid]
		var ctype := String(cdef.get("type", "green"))
		var cvp := int(vp_map.get(cid, _estimate_single_card_vp(p_dict, cdef)))
		var keep := false
		match deck_filter:
			"all":
				keep = true
			"blue", "green", "red":
				keep = (ctype == deck_filter)
			"vp_only":
				keep = (cvp != 0)
		if keep:
			var toks := int(tok_map.get(cid, -1)) if ctype == "blue" else -1
			out.append({
				"kind": "card",
				"data": cdef,
				"vp": cvp,
				"cost": int(cdef.get("cost", 0)),
				"tokens": toks,
				"seq": seq_idx
			})
			seq_idx += 1

	if deck_sort == "vp":
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["vp"]) != int(b["vp"]):
				return int(a["vp"]) > int(b["vp"])
			if String(a["kind"]) != String(b["kind"]):
				return String(a["kind"]) == "card"
			return int(a["cost"]) > int(b["cost"])
		)
	elif deck_sort == "cost":
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ak := 0 if String(a["kind"]) == "card" else 1
			var bk := 0 if String(b["kind"]) == "card" else 1
			if ak != bk:
				return ak < bk
			if int(a["cost"]) != int(b["cost"]):
				return int(a["cost"]) > int(b["cost"])
			return int(a["vp"]) > int(b["vp"])
		)

	return out


func _count_player_total_cards(pid: String) -> Dictionary:
	var p := _get_player_dict(pid)
	var rt_cnt := (p.get("roleIds", []) as Array).size() + (p.get("talentIds", []) as Array).size()
	var b_cnt := (p.get("inPlayBlues", []) as Array).size()
	var g_cnt := (p.get("inPlayGreens", []) as Array).size()
	var r_cnt := (p.get("settledEvents", []) as Array).size()
	var sc_entry := _get_score_for_pid(pid)
	var vp_cnt := (sc_entry.get("card_details", []) as Array).size()
	return {
		"all": rt_cnt + b_cnt + g_cnt + r_cnt,
		"rt": rt_cnt,
		"blue": b_cnt,
		"green": g_cnt,
		"red": r_cnt,
		"vp": vp_cnt
	}


func _rebuild_sub_views() -> void:
	_clear_sub_views()
	if not visible:
		return

	if active_tab == "deck":
		var items := _collect_deck_items(viewed_deck_pid)
		var per_page := 10
		var total_pages := maxi(1, int(ceil(float(items.size()) / float(per_page))))
		deck_page = clampi(deck_page, 0, total_pages - 1)
		var start_i := deck_page * per_page
		var end_i := mini(items.size(), start_i + per_page)

		var cols := 5
		var sc := 0.94
		var cw := 188.0 * sc
		var ch := 268.0 * sc
		var gx := 48.0
		var gy := 38.0
		var tot_w := float(cols) * cw + float(cols - 1) * gx
		var sx := (1920.0 - tot_w) * 0.5
		var sy := 304.0
		var skip_anim := (_entrance_prog >= 0.99 and DisplayServer.get_name() == "headless")

		for idx in range(start_i, end_i):
			var local_i := idx - start_i
			var it: Dictionary = items[idx]
			var kind := String(it["kind"])
			var d: Dictionary = it["data"]
			var pc := PhysicalCardScript.new()
			_deck_container.add_child(pc)
			match kind:
				"role":
					pc.setup_role_card(d, false)
				"talent":
					pc.setup_talent_card(d, false)
				_:
					var st_d := {"playable": true, "show_quote": false}
					if int(it.get("tokens", -1)) >= 0:
						st_d["tokens"] = int(it["tokens"])
					pc.setup_card(d, st_d)
			pc.pivot_offset = Vector2.ZERO
			pc.scale = Vector2(sc, sc)
			var target_pos := Vector2(sx + float(local_i % cols) * (cw + gx), sy + float(local_i / cols) * (ch + gy))
			if skip_anim:
				pc.position = target_pos
			else:
				pc.position = target_pos + Vector2(0.0, 22.0)
				pc.modulate = Color(1, 1, 1, 0.0)
				var tw_in := pc.create_tween()
				tw_in.tween_interval(float(local_i) * 0.024)
				tw_in.tween_property(pc, "position", target_pos, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw_in.parallel().tween_property(pc, "modulate:a", 1.0, 0.16)
				tw_in.tween_callback(func():
					if _badge_overlay != null:
						_badge_overlay.queue_redraw()
				)

			pc.set_meta("recap_vp", int(it.get("vp", 0)))
			pc.set_meta("recap_cw", cw)
			pc.set_meta("recap_target_y", target_pos.y)
			var cap_toks := int(it.get("tokens", -1))
			pc.mouse_entered.connect(func():
				pc.z_index = 45
				if pc.get_card_kind() == "card":
					var h_st := {"playable": true, "show_quote": true}
					if cap_toks >= 0:
						h_st["tokens"] = cap_toks
					pc.set_state_info(h_st)
				var tw := pc.create_tween()
				tw.tween_property(pc, "scale", Vector2(1.04, 1.04), 0.10)
			)
			pc.mouse_exited.connect(func():
				pc.z_index = 0
				if pc.get_card_kind() == "card":
					var u_st := {"playable": true, "show_quote": false}
					if cap_toks >= 0:
						u_st["tokens"] = cap_toks
					pc.set_state_info(u_st)
				var tw := pc.create_tween()
				tw.tween_property(pc, "scale", Vector2(sc, sc), 0.12)
			)
			_spawned_cards.append(pc)
		if _badge_overlay != null:
			_badge_overlay.queue_redraw()

	elif active_tab == "map_logs":
		_recap_map = HospitalMapBoardScript.new()
		_recap_map.position = Vector2(104.0, 286.0)
		_recap_map.size = Vector2(780.0, 654.0)
		_deck_container.add_child(_recap_map)

		var p1_d := _get_player_dict("p1")
		var p2_d := _get_player_dict("p2")
		var p1_rids: Array = p1_d.get("roleIds", [])
		var p2_rids: Array = p2_d.get("roleIds", [])
		var p1_r := String(p1_rids[0]) if not p1_rids.is_empty() else String(match_state.get("primary_role_id", "R01"))
		var p2_r := String(p2_rids[0]) if not p2_rids.is_empty() else ("R02" if p1_r != "R02" else "R03")
		_recap_map.set_player_roles(p1_r, p2_r)

		var trks: Dictionary = full_engine_state.get("tracks", match_state.get("tracks", {}))
		var is_2p := (String(full_engine_state.get("mode", match_state.get("mode", "solo"))) != "solo") or (full_engine_state.get("players", []) as Array).size() >= 2
		_recap_map.set_perspective("p1", is_2p, "")
		if is_tutorial_v247_result() and _recap_map.has_method("set_track_caps_and_locks"):
			_recap_map.set_track_caps_and_locks(
				int(full_engine_state.get("route_max", 3)),
				int(full_engine_state.get("authority_max", 2)),
				int(full_engine_state.get("chaos_max", 2)),
				int(full_engine_state.get("mid_ring_authority_req", 1)),
				true
			)
		_recap_map.sync_board_state(
			full_engine_state.get("mapNodeOwners", {}),
			int(trks.get("route", 0)),
			int(trks.get("authority", 0)),
			int(trks.get("chaos", 0)),
			full_engine_state.get("claimedChaosSteps", [])
		)
		_recap_map.sync_outside_from_raw_state(
			full_engine_state.get("activeOutsideNodeIds", []),
			full_engine_state.get("outsideNodeOwners", {})
		)
		_recap_map.set_frontier_nodes([], false)


func _draw_deck_card_badges() -> void:
	# 严格铁律：0 分卡牌头顶绝不画任何分类文字胶囊，仅 vp != 0 的卡牌显示纯净分值标
	if active_tab != "deck" or not visible:
		return
	for pc in _spawned_cards:
		if pc == null or not is_instance_valid(pc):
			continue
		var vp_v := int(pc.get_meta("recap_vp", 0))
		if vp_v == 0:
			continue
		var cw := float(pc.get_meta("recap_cw", 176.7))
		var cpos := pc.position
		var badge_r := Rect2(cpos.x + (cw - 74.0) * 0.5, cpos.y - 23.0, 74.0, 20.0)
		if vp_v > 0:
			GameDB.draw_pill(_badge_overlay, badge_r, Color("#D97706"), Color("#FEF08A"), 1, 10)
			_badge_overlay.draw_string(GameDB.font_bold, Vector2(badge_r.position.x, badge_r.position.y + 14.5), "因果力 +%d" % vp_v, HORIZONTAL_ALIGNMENT_CENTER, 74.0, 11, Color("#FFFFFF"))
		else:
			GameDB.draw_pill(_badge_overlay, badge_r, Color("#BE123C"), Color("#FDA4AF"), 1, 10)
			_badge_overlay.draw_string(GameDB.font_bold, Vector2(badge_r.position.x, badge_r.position.y + 14.5), "因果力 %d" % vp_v, HORIZONTAL_ALIGNMENT_CENTER, 74.0, 11, Color("#FFFFFF"))


# ==================== 交互事件 ====================

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if bool(history_context.get("is_history", false)):
			get_viewport().set_input_as_handled()
			Sfx.play_button()
			_clear_sub_views()
			visible = false
			back_to_archive_requested.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		_hover_mouse = mpos
		var h := _hit_test(mpos)
		if h != _hover_id or _vp_chart_rect.has_point(mpos) or _track_chart_rect.has_point(mpos) or (active_tab == "overview" and mpos.y < 520.0):
			_hover_id = h
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed:
		var mpos: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if active_tab == "overview" and _detail_box_rect.has_point(mpos):
				detail_scroll += 1
				queue_redraw()
			elif active_tab == "deck":
				deck_page += 1
				_rebuild_sub_views()
				queue_redraw()
			elif active_tab == "map_logs":
				log_page += 1
				queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if active_tab == "overview" and _detail_box_rect.has_point(mpos):
				detail_scroll = maxi(0, detail_scroll - 1)
				queue_redraw()
			elif active_tab == "deck":
				deck_page = maxi(0, deck_page - 1)
				_rebuild_sub_views()
				queue_redraw()
			elif active_tab == "map_logs":
				log_page = maxi(0, log_page - 1)
				queue_redraw()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return

		if _archive_back_rect.size.x > 0.0 and _archive_back_rect.has_point(mpos):
			Sfx.play_button()
			_clear_sub_views()
			visible = false
			back_to_archive_requested.emit()
			return
		if _again_rect.has_point(mpos):
			Sfx.play_button()
			_clear_sub_views()
			if is_tutorial_v247_result() and not bool(history_context.get("is_history", false)):
				visible = false
				start_first_standard_match_requested.emit()
			else:
				play_again_requested.emit()
			return
		if _box_rect.size.x > 0.0 and _box_rect.has_point(mpos):
			Sfx.play_button()
			_clear_sub_views()
			back_to_box_requested.emit()
			return
		if _copy_code_rect.size.x > 0.0 and _copy_code_rect.has_point(mpos):
			_copy_match_code()
			return

		for k in _tab_rects.keys():
			if _tab_rects[k].has_point(mpos):
				Sfx.play_button()
				active_tab = String(k)
				_rebuild_sub_views()
				queue_redraw()
				return
		for pk_sw in _player_switch_rects.keys():
			if _player_switch_rects[pk_sw].has_point(mpos):
				Sfx.play_button()
				viewed_deck_pid = String(pk_sw)
				deck_page = 0
				_rebuild_sub_views()
				queue_redraw()
				return
		for fk in _filter_rects.keys():
			if _filter_rects[fk].has_point(mpos):
				Sfx.play_button()
				deck_filter = String(fk)
				deck_page = 0
				_rebuild_sub_views()
				queue_redraw()
				return
		for sk in _sort_rects.keys():
			if _sort_rects[sk].has_point(mpos):
				Sfx.play_button()
				deck_sort = String(sk)
				deck_page = 0
				_rebuild_sub_views()
				queue_redraw()
				return
		for lfk in _log_filter_rects.keys():
			if _log_filter_rects[lfk].has_point(mpos):
				Sfx.play_button()
				log_filter = String(lfk)
				log_page = 0
				queue_redraw()
				return
		for pk in _page_rects.keys():
			if _page_rects[pk].has_point(mpos):
				Sfx.play_button()
				var dir := -1 if String(pk).begins_with("prev") else 1
				if active_tab == "deck":
					deck_page += dir
					_rebuild_sub_views()
				elif active_tab == "map_logs":
					log_page += dir
				queue_redraw()
				return


func _hit_test(mpos: Vector2) -> String:
	if _archive_back_rect.size.x > 0.0 and _archive_back_rect.has_point(mpos):
		return "archive_back"
	if _again_rect.has_point(mpos):
		return "again"
	if _box_rect.size.x > 0.0 and _box_rect.has_point(mpos):
		return "box"
	if _copy_code_rect.size.x > 0.0 and _copy_code_rect.has_point(mpos):
		return "copy_code"
	for k in _tab_rects.keys():
		if _tab_rects[k].has_point(mpos):
			return "tab:" + String(k)
	for psw in _player_switch_rects.keys():
		if _player_switch_rects[psw].has_point(mpos):
			return "psw:" + String(psw)
	for fk in _filter_rects.keys():
		if _filter_rects[fk].has_point(mpos):
			return "flt:" + String(fk)
	for sk in _sort_rects.keys():
		if _sort_rects[sk].has_point(mpos):
			return "srt:" + String(sk)
	for lfk in _log_filter_rects.keys():
		if _log_filter_rects[lfk].has_point(mpos):
			return "lflt:" + String(lfk)
	for pk in _page_rects.keys():
		if _page_rects[pk].has_point(mpos):
			return "pg:" + String(pk)
	return ""


func _copy_match_code() -> void:
	var rkey := String(history_context.get("record_key", ""))
	if rkey.is_empty():
		var hist_list := SaveManager.list_history_cases()
		if not hist_list.is_empty():
			rkey = String(hist_list[0].get("record_key", ""))
	if not rkey.is_empty():
		var res := SaveManager.export_record_save_code(rkey)
		if bool(res.get("ok", false)):
			DisplayServer.clipboard_set(String(res["code"]))
			Sfx.play_button()
			_copy_notice = "已复制病历码"
			_copy_notice_timer = 2.4
			queue_redraw()
			return
	Sfx.play_error()
	_copy_notice = "暂无可导出记录"
	_copy_notice_timer = 2.0
	queue_redraw()


# ==================== 主舞台渲染 ====================

func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_tab_rects.clear()
	_player_switch_rects.clear()
	_filter_rects.clear()
	_sort_rects.clear()
	_log_filter_rects.clear()
	_page_rects.clear()
	_archive_back_rect = Rect2()
	_box_rect = Rect2()
	_copy_code_rect = Rect2()
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()

	var mode := String(full_engine_state.get("mode", match_state.get("mode", "solo")))
	var escaped := bool(match_state.get("escaped", full_engine_state.get("escapeSucceeded", false)))
	var win_id := String(_enriched_scores[0].get("winner_id", "")) if not _enriched_scores.is_empty() else ""
	var visual_win := escaped if mode == "solo" else (win_id == "p1" or win_id == "tie")

	# 1. 全画幅破晓逃出 / 封锁医院主视觉舞台
	draw_rect(Rect2(0, 0, w, h), Color("#0A0D14"), true)
	var art_tex := GameDB.get_endgame_art(visual_win)
	if art_tex != null:
		var zoom := 1.16 + 0.014 * sin(_anim_t * 0.35)
		var dw := w * zoom
		var dh := h * zoom
		var dy_focus := -235.0 if visual_win else -120.0
		draw_texture_rect(art_tex, Rect2((w - dw) * 0.5, dy_focus, dw, dh), false, Color(1.0, 0.99, 0.96, 1.0))

	if visual_win:
		var sun_pt := Vector2(w * 0.52, 224.0)
		draw_circle(sun_pt, 200.0, Color(1.0, 0.93, 0.68, 0.13 + 0.04 * sin(_anim_t * 1.6)))
		draw_circle(sun_pt, 104.0, Color(1.0, 0.97, 0.82, 0.17))
		for bi in range(4):
			var bx := 680.0 + float(bi) * 190.0 + sin(_anim_t * 0.5 + float(bi)) * 15.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx, 0.0),
				Vector2(bx + 92.0, 0.0),
				Vector2(bx - 96.0, 324.0),
				Vector2(bx - 204.0, 324.0)
			]), Color(1.0, 0.93, 0.70, 0.07))
	else:
		draw_rect(Rect2(0, 0, w, 324.0), Color(0.28, 0.04, 0.09, 0.22), true)

	var mote_col := Color("#FEF08A") if visual_win else Color("#FB7185")
	for pt in _particles:
		var pa := float(pt["alpha"]) * (0.60 + 0.40 * sin(_anim_t * 2.1 + float(pt["phase"])))
		draw_circle(Vector2(float(pt["x"]), float(pt["y"])), float(pt["r"]), Color(mote_col.r, mote_col.g, mote_col.b, pa))

	for gi in range(16):
		var u0 := float(gi) / 16.0
		var u1 := float(gi + 1) / 16.0
		var y0 := 280.0 + u0 * (h - 280.0)
		var yh := (u1 - u0) * (h - 280.0) + 1.5
		var ga := lerpf(0.02, 0.72, pow(u0, 0.75))
		draw_rect(Rect2(0.0, y0, w, yh), Color(0.04, 0.06, 0.10, ga), true)

	var hero_sc := _get_score_for_pid("p1")
	if mode != "solo" and win_id != "tie" and not _enriched_scores.is_empty():
		hero_sc = _enriched_scores[0]
	var p1_roles: Array = hero_sc.get("role_ids", [match_state.get("primary_role_id", "R01")])
	var p1_role := String(p1_roles[0]) if not p1_roles.is_empty() else "R01"
	var liv := GameDB.get_role_livery(p1_role)
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]

	# 2. 左上结案铭牌（平实标题 + 针对性挑战目标/未满轨道提示 + 三大页签）
	var hero_bar := Rect2(76.0, 22.0, 836.0, 172.0)
	GameDB.draw_panel_pod(self, hero_bar, Color(0.06, 0.08, 0.13, 0.74), Color("#F59E0B", 0.82) if visual_win else Color("#E11D48", 0.82), 18, 20, 0.36, 1)

	var port_r := Rect2(hero_bar.position.x + 18.0, hero_bar.position.y + 22.0, 126.0, 126.0)
	GameDB.draw_pill(self, port_r, Color("#141923", 0.95), Color("#FBBF24") if visual_win else role_acc, 2, 16)
	if p1_roles.size() >= 2:
		var t1 := GameDB.get_role_portrait(String(p1_roles[0]))
		var t2 := GameDB.get_role_portrait(String(p1_roles[1]))
		if t1 != null:
			draw_texture_rect(t1, Rect2(port_r.position + Vector2(5, 8), Vector2(76, 76)), false)
		if t2 != null:
			GameDB.draw_pill(self, Rect2(port_r.position + Vector2(44, 44), Vector2(76, 76)), Color("#0F141E"), role_acc, 1, 10)
			draw_texture_rect(t2, Rect2(port_r.position + Vector2(46, 46), Vector2(72, 72)), false)
	else:
		var port_tex := GameDB.get_role_portrait(p1_role)
		if port_tex != null:
			draw_texture_rect(port_tex, Rect2(port_r.position + Vector2(4, 4), Vector2(118, 118)), false)

	var headline := "逃出圣心医院" if escaped else "未能逃出"
	if mode != "solo" and not _enriched_scores.is_empty():
		headline = "双方平局" if win_id == "tie" else ("%s 获胜" % String(_enriched_scores[0].get("player_name", "玩家")))

	draw_string_outline(GameDB.font_bold, Vector2(hero_bar.position.x + 162.0, hero_bar.position.y + 58.0), headline, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 32, 5, Color(0.04, 0.05, 0.08, 0.85))
	draw_string(GameDB.font_bold, Vector2(hero_bar.position.x + 162.0, hero_bar.position.y + 58.0), headline, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 32, Color("#FEF08A") if visual_win else Color("#FDA4AF"))

	if bool(history_context.get("is_history", false)):
		var saved_t := String(history_context.get("saved_at_text", ""))
		var note_t := String(history_context.get("note", ""))
		var hist_tag := saved_t + ((" · " + note_t) if not note_t.is_empty() else "")
		if not hist_tag.is_empty():
			draw_string(GameDB.font_sans, Vector2(hero_bar.end.x - 310.0, hero_bar.position.y + 30.0), hist_tag, HORIZONTAL_ALIGNMENT_RIGHT, 292.0, 12, Color("#93C5FD"))

	var sub_line := _build_hero_subtitle(mode, escaped)
	draw_string(GameDB.font_bold, Vector2(hero_bar.position.x + 164.0, hero_bar.position.y + 92.0), sub_line, HORIZONTAL_ALIGNMENT_LEFT, 652.0, 15, Color("#F1F5F9"))

	var p1_counts := _count_player_total_cards(viewed_deck_pid)
	var tabs := [
		{"k": "overview", "l": "总览"},
		{"k": "deck", "l": "牌面 %d" % int(p1_counts["all"])},
		{"k": "map_logs", "l": "地图与日志"}
	]
	var tx := hero_bar.position.x + 162.0
	for tb in tabs:
		var tk := String(tb["k"])
		var tl := String(tb["l"])
		var tw_b := 162.0
		var tr := Rect2(tx, hero_bar.position.y + 114.0, tw_b, 38.0)
		_tab_rects[tk] = tr
		var sel := active_tab == tk
		var hov := _hover_id == ("tab:" + tk)
		var t_fill := (Color("#D97706") if visual_win else role_prim) if sel else (Color("#283449", 0.92) if hov else Color("#141A24", 0.88))
		var t_bd := Color("#FEF08A") if sel else Color("#64748B", 0.75)
		GameDB.draw_pill(self, tr, t_fill, t_bd, 2 if sel else 1, 11)
		draw_string(GameDB.font_bold, Vector2(tr.position.x, tr.position.y + 25.0), tl, HORIZONTAL_ALIGNMENT_CENTER, tw_b, 14, Color("#FFFFFF") if sel else Color("#E2E8F0"))
		tx += tw_b + 10.0

	# 3. 右上角八角金属大印章（S / A / B / C / F 或 胜 / 平 / 负）
	if not _enriched_scores.is_empty():
		var grade := String(_enriched_scores[0].get("rank", "C"))
		var is_cjk_grade := false
		if mode != "solo":
			is_cjk_grade = true
			grade = "平" if win_id == "tie" else ("胜" if win_id == "p1" else "负")
		elif not escaped:
			grade = "F"
		var seal_center := Vector2(w - 164.0, 108.0)
		var seal_sz := Vector2(146.0, 124.0) * _stamp_scale
		var seal_r := Rect2(seal_center - seal_sz * 0.5, seal_sz)
		var seal_bg := Color("#D97706") if grade == "S" else (Color("#1F7A5C") if (grade == "A" or grade == "胜") else (Color("#286684") if (grade == "B" or grade == "平") else (Color("#475569") if grade == "C" else Color("#9F1239"))))
		seal_bg.a = _stamp_alpha
		draw_circle(seal_center, 82.0 * _stamp_scale, Color(seal_bg.r, seal_bg.g, seal_bg.b, 0.32 * _stamp_alpha))
		GameDB.draw_octagon_badge(self, seal_r, seal_bg, Color(1.0, 0.96, 0.78, _stamp_alpha), 3.0)
		GameDB.draw_octagon_badge(self, Rect2(seal_r.position + Vector2(6, 6), seal_r.size - Vector2(12, 12)), seal_bg.darkened(0.14), Color(1.0, 1.0, 1.0, 0.55 * _stamp_alpha), 1.3)
		var seal_font := GameDB.font_bold if is_cjk_grade else GameDB.font_num
		var seal_fsz := int((48.0 if is_cjk_grade else 56.0) * _stamp_scale)
		draw_string(seal_font, Vector2(seal_r.position.x, seal_center.y + 19.0 * _stamp_scale), grade, HORIZONTAL_ALIGNMENT_CENTER, seal_r.size.x, seal_fsz, Color(1, 1, 1, _stamp_alpha))

	# 4. 下半屏通透曜石复盘舱
	var panel_y_off := (1.0 - _entrance_prog) * 24.0
	var box_top := 318.0 if active_tab == "overview" else 212.0
	var box := Rect2(76.0, box_top + panel_y_off, w - 152.0, 992.0 - box_top)
	GameDB.draw_panel_pod(self, box, Color(0.08, 0.10, 0.15, 0.84), Color("#F59E0B", 0.76) if visual_win else Color("#BE123C", 0.76), 20, 28, 0.50, 2)

	match active_tab:
		"overview":
			_draw_overview_tab(box, mode, escaped)
		"deck":
			_draw_deck_showcase_tab(box, mode, role_prim)
		"map_logs":
			_draw_map_and_logs_tab(box)

	# 5. 底部导航按钮栏（支持常规结算与历史病历复盘自适应）
	_draw_footer_buttons(w)


func _build_hero_subtitle(mode: String, escaped: bool) -> String:
	var trks: Dictionary = full_engine_state.get("tracks", match_state.get("tracks", {}))
	var day_n := int(full_engine_state.get("day", match_state.get("day", 1)))
	var r_v := int(trks.get("route", 0))
	var a_v := int(trks.get("authority", 0))
	var c_v := int(trks.get("chaos", 0))
	var r_max := int(full_engine_state.get("route_max", match_state.get("route_max", GameDB.balance.get("routeMax", 12))))
	var a_max := int(full_engine_state.get("authority_max", match_state.get("authority_max", GameDB.balance.get("authorityMax", 8))))
	var c_max := int(full_engine_state.get("chaos_max", match_state.get("chaos_max", GameDB.balance.get("chaosMax", 14))))
	var solo_days := int(full_engine_state.get("max_days", GameDB.balance.get("soloMaxDays", 10)))

	if is_tutorial_v247_result():
		var tut_pts := int(_enriched_scores[0].get("total_vp", 0)) if not _enriched_scores.is_empty() else 0
		return "第 %d 天完成三日逃脱序章  ·  总分 %d 分  ·  路线 %d/%d  权限 %d/%d  混乱 %d/%d" % [day_n, tut_pts, r_v, r_max, a_v, a_max, c_v, c_max]

	if mode != "solo":
		var s0 := int(_enriched_scores[0].get("total_vp", 0)) if _enriched_scores.size() >= 1 else 0
		var s1 := int(_enriched_scores[1].get("total_vp", 0)) if _enriched_scores.size() >= 2 else 0
		return "第 %d 天  ·  比分 %d : %d  ·  路线 %d/%d  权限 %d/%d  混乱 %d/%d" % [day_n, s0, s1, r_v, r_max, a_v, a_max, c_v, c_max]

	var total_pts := int(_enriched_scores[0].get("total_vp", 0)) if not _enriched_scores.is_empty() else 0
	if not escaped:
		var lacking: Array[String] = []
		if r_v < r_max:
			lacking.append("路线 %d/%d" % [r_v, r_max])
		if a_v < a_max:
			lacking.append("权限 %d/%d" % [a_v, a_max])
		if c_v < c_max:
			lacking.append("混乱 %d/%d" % [c_v, c_max])
		var lack_txt := "  ".join(lacking) if not lacking.is_empty() else "时限已到"
		return "第 %d/%d 天  ·  %d 分  ·  未满进度：%s" % [day_n, solo_days, total_pts, lack_txt]

	var th := _get_solo_thresholds()
	var next_goal := ""
	if total_pts < int(th["B"]):
		next_goal = "冲击 B 级 %d 分" % int(th["B"])
	elif total_pts < int(th["A"]):
		next_goal = "冲击 A 级 %d 分" % int(th["A"])
	elif total_pts < int(th["S"]):
		next_goal = "冲击 S 级 %d 分" % int(th["S"])
	else:
		next_goal = "冲击 %d 分新纪录" % (total_pts + 8)
	if day_n > 5:
		next_goal = ("第 %d 天前逃出 或 " % (day_n - 1)) + next_goal
	return "第 %d/%d 天  ·  总分 %d 分  ·  挑战目标：%s" % [day_n, solo_days, total_pts, next_goal]


func _get_solo_thresholds() -> Dictionary:
	var out := {"B": 92, "A": 108, "S": 124}
	var raw_th = GameDB.balance.get("soloRankThresholds", [])
	if typeof(raw_th) == TYPE_ARRAY:
		for item in raw_th:
			if typeof(item) == TYPE_DICTIONARY:
				var rk := String(item.get("rank", ""))
				if out.has(rk):
					out[rk] = int(item.get("minVp", out[rk]))
	return out


func _sync_footer_button_rects(w: float) -> void:
	var foot_y := 1006.0
	var is_hist := bool(history_context.get("is_history", false))
	if is_hist:
		_archive_back_rect = Rect2(w * 0.5 - 328.0, foot_y, 212.0, 52.0)
		_again_rect = Rect2(w * 0.5 - 100.0, foot_y, 200.0, 52.0)
		_copy_code_rect = Rect2(w * 0.5 + 116.0, foot_y, 196.0, 52.0)
		_box_rect = Rect2()
	elif is_tutorial_v247_result():
		_archive_back_rect = Rect2()
		_again_rect = Rect2(w * 0.5 - 246.0, foot_y, 240.0, 54.0)
		_box_rect = Rect2(w * 0.5 + 10.0, foot_y, 212.0, 54.0)
		_copy_code_rect = Rect2()
	else:
		_archive_back_rect = Rect2()
		_again_rect = Rect2(w * 0.5 - 328.0, foot_y, 208.0, 52.0)
		_box_rect = Rect2(w * 0.5 - 104.0, foot_y, 208.0, 52.0)
		_copy_code_rect = Rect2(w * 0.5 + 120.0, foot_y, 196.0, 52.0)


func _draw_footer_buttons(w: float) -> void:
	var foot_y := 1006.0
	var is_hist := bool(history_context.get("is_history", false))
	_sync_footer_button_rects(w)
	if is_hist:
		GameDB.draw_pill(self, _archive_back_rect, Color("#286684") if _hover_id == "archive_back" else Color("#1F7A5C"), Color("#93C5FD") if _hover_id == "archive_back" else Color("#6EE7B7"), 2, 14)
		draw_string(GameDB.font_bold, Vector2(_archive_back_rect.position.x, foot_y + 33.0), "◂ 返回病历档案", HORIZONTAL_ALIGNMENT_CENTER, _archive_back_rect.size.x, 17, Color("#FFFFFF"))

		GameDB.draw_pill(self, _again_rect, Color("#D97706") if _hover_id == "again" else Color("#202838", 0.94), Color("#FEF08A") if _hover_id == "again" else Color("#64748B"), 1, 14)
		draw_string(GameDB.font_bold, Vector2(_again_rect.position.x, foot_y + 33.0), "再来一局", HORIZONTAL_ALIGNMENT_CENTER, _again_rect.size.x, 17, Color("#FFFFFF"))

		GameDB.draw_pill(self, _copy_code_rect, Color("#286684") if _hover_id == "copy_code" else Color("#181E2A", 0.94), Color("#93C5FD") if _hover_id == "copy_code" else Color("#475569"), 1, 14)
		var clbl := _copy_notice if not _copy_notice.is_empty() else "复制病历码"
		draw_string(GameDB.font_bold, Vector2(_copy_code_rect.position.x, foot_y + 33.0), clbl, HORIZONTAL_ALIGNMENT_CENTER, _copy_code_rect.size.x, 16, Color("#6EE7B7") if not _copy_notice.is_empty() else Color("#E2E8F0"))
	elif is_tutorial_v247_result():
		GameDB.draw_pill(self, _again_rect, Color("#3B82B6") if _hover_id == "again" else Color("#286684"), Color("#BAE6FD") if _hover_id == "again" else Color("#7DD3FC"), 2, 14)
		draw_string(GameDB.font_bold, Vector2(_again_rect.position.x, foot_y + 34.0), "开启第一场正式逃脱", HORIZONTAL_ALIGNMENT_CENTER, _again_rect.size.x, 18, Color("#FFFFFF"))

		GameDB.draw_pill(self, _box_rect, Color("#283449") if _hover_id == "box" else Color("#181E2A", 0.94), Color("#93C5FD") if _hover_id == "box" else Color("#64748B"), 1, 14)
		draw_string(GameDB.font_bold, Vector2(_box_rect.position.x, foot_y + 34.0), "返回主界面", HORIZONTAL_ALIGNMENT_CENTER, _box_rect.size.x, 18, Color("#F8FAFC"))
	else:
		GameDB.draw_pill(self, _again_rect, Color("#D97706") if _hover_id == "again" else Color("#1F7A5C"), Color("#FEF08A") if _hover_id == "again" else Color("#6EE7B7"), 2, 14)
		draw_string(GameDB.font_bold, Vector2(_again_rect.position.x, foot_y + 33.0), "再来一局", HORIZONTAL_ALIGNMENT_CENTER, _again_rect.size.x, 18, Color("#FFFFFF"))

		GameDB.draw_pill(self, _box_rect, Color("#286684") if _hover_id == "box" else Color("#181E2A", 0.94), Color("#93C5FD") if _hover_id == "box" else Color("#64748B"), 1, 14)
		draw_string(GameDB.font_bold, Vector2(_box_rect.position.x, foot_y + 33.0), "返回主菜单", HORIZONTAL_ALIGNMENT_CENTER, _box_rect.size.x, 18, Color("#F8FAFC"))

		GameDB.draw_pill(self, _copy_code_rect, Color("#286684") if _hover_id == "copy_code" else Color("#181E2A", 0.94), Color("#93C5FD") if _hover_id == "copy_code" else Color("#475569"), 1, 14)
		var clbl2 := _copy_notice if not _copy_notice.is_empty() else "复制病历码"
		draw_string(GameDB.font_bold, Vector2(_copy_code_rect.position.x, foot_y + 33.0), clbl2, HORIZONTAL_ALIGNMENT_CENTER, _copy_code_rect.size.x, 16, Color("#6EE7B7") if not _copy_notice.is_empty() else Color("#E2E8F0"))


# ==================== 分页 ①：总览（横向总分表 + 推进贡献表 + 得分明细 + 双折线图） ====================

func _draw_overview_tab(box: Rect2, mode: String, escaped: bool) -> void:
	var left_x := box.position.x + 28.0
	var top_y := box.position.y + 18.0
	var left_w := 872.0
	var row_cnt := mini(2, maxi(1, _enriched_scores.size()))

	# 1. 左上：横向对齐因果力对比表
	draw_string(GameDB.font_bold, Vector2(left_x, top_y + 18.0), "因果力总览", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 18, Color("#F8FAFC"))
	var tbl1_y := top_y + 28.0
	var has_rank_ruler := (mode == "solo")
	var tbl1_h := 36.0 + float(row_cnt) * 44.0 + (36.0 if has_rank_ruler else 8.0)
	var tbl1_r := Rect2(left_x, tbl1_y, left_w, tbl1_h)
	GameDB.draw_panel_pod(self, tbl1_r, Color("#F6F5F0", 0.96), Color("#CBD5E1"), 14, 8, 0.20, 1)

	var cols_vp := [
		{"k": "name", "l": "玩家", "w": 176.0, "ic": ""},
		{"k": "exp_vp", "l": "实验价值", "w": 92.0, "ic": "expValue"},
		{"k": "map_vp", "l": "地图", "w": 76.0, "ic": "route"},
		{"k": "milestone_vp", "l": "里程碑", "w": 82.0, "ic": "karma"},
		{"k": "award_vp", "l": "奖项", "w": 76.0, "ic": "trust"},
		{"k": "card_vp", "l": "卡牌", "w": 76.0, "ic": "card"},
		{"k": "total_vp", "l": "因果力", "w": 92.0, "ic": "", "hi": true},
		{"k": "stamina_tiebreaker", "l": "体力", "w": 68.0, "ic": "stamina"},
		{"k": "actions", "l": "行动", "w": 68.0, "ic": ""}
	]

	var cx := left_x + 14.0
	var hdr_y := tbl1_y + 24.0
	for col in cols_vp:
		var cw := float(col["w"])
		var is_hi := bool(col.get("hi", false))
		if is_hi:
			GameDB.draw_pill(self, Rect2(cx + 2.0, tbl1_y + 4.0, cw - 4.0, 36.0 + float(row_cnt) * 44.0 - 2.0), Color("#FEF3C7", 0.65), Color("#F59E0B", 0.45), 1, 8)
		var align := HORIZONTAL_ALIGNMENT_LEFT if String(col["k"]) == "name" else HORIZONTAL_ALIGNMENT_CENTER
		draw_string(GameDB.font_bold, Vector2(cx + (6.0 if align == HORIZONTAL_ALIGNMENT_LEFT else 0.0), hdr_y), String(col["l"]), align, cw, 12, Color("#92400E") if is_hi else GameDB.COL_MUTED)
		cx += cw
	draw_line(Vector2(left_x + 12.0, tbl1_y + 34.0), Vector2(tbl1_r.end.x - 12.0, tbl1_y + 34.0), Color("#CBD5E1"), 1.0)

	for r_i in range(row_cnt):
		var sc: Dictionary = _enriched_scores[r_i]
		var ry := tbl1_y + 36.0 + float(r_i) * 44.0
		var rids: Array = sc.get("role_ids", ["R01"])
		var rid0 := String(rids[0]) if not rids.is_empty() else "R01"
		var r_liv := GameDB.get_role_livery(rid0)
		var r_col: Color = r_liv["primary"]

		if r_i == 0 and row_cnt > 1:
			GameDB.draw_pill(self, Rect2(left_x + 8.0, ry + 2.0, left_w - 16.0, 40.0), Color("#FEF9C3", 0.45), Color.TRANSPARENT, 0, 8)
		elif r_i > 0:
			draw_line(Vector2(left_x + 12.0, ry), Vector2(tbl1_r.end.x - 12.0, ry), Color("#E2E8F0"), 1.0)

		var rx := left_x + 14.0
		var ts_d: Dictionary = sc.get("track_steps", {})
		for col in cols_vp:
			var ck := String(col["k"])
			var cw2 := float(col["w"])
			if ck == "name":
				var av_r := Rect2(rx + 4.0, ry + 7.0, 30.0, 30.0)
				GameDB.draw_pill(self, av_r, r_liv["dark_bg"] as Color, r_col, 1, 8)
				var ptex := GameDB.get_role_portrait(rid0)
				if ptex != null:
					draw_texture_rect(ptex, Rect2(av_r.position + Vector2(2, 2), Vector2(26, 26)), false)
				draw_string(GameDB.font_bold, Vector2(rx + 40.0, ry + 27.5), String(sc.get("player_name", "玩家")), HORIZONTAL_ALIGNMENT_LEFT, cw2 - 44.0, 15, GameDB.COL_INK)
			elif ck == "total_vp":
				draw_string(GameDB.font_num, Vector2(rx, ry + 29.0), str(int(sc.get("total_vp", 0))), HORIZONTAL_ALIGNMENT_CENTER, cw2, 21, Color("#B45309"))
			elif ck == "actions":
				draw_string(GameDB.font_num, Vector2(rx, ry + 28.0), str(int(ts_d.get("actions", 0))), HORIZONTAL_ALIGNMENT_CENTER, cw2, 16, GameDB.COL_MUTED)
			elif ck == "stamina_tiebreaker":
				draw_string(GameDB.font_num, Vector2(rx, ry + 28.0), str(int(sc.get("stamina_tiebreaker", 0))), HORIZONTAL_ALIGNMENT_CENTER, cw2, 16, Color("#92400E"))
			else:
				var v := int(sc.get(ck, 0))
				draw_string(GameDB.font_num, Vector2(rx, ry + 28.0), str(v), HORIZONTAL_ALIGNMENT_CENTER, cw2, 17, GameDB.COL_INK if v > 0 else Color("#94A3B8"))
			rx += cw2

	if has_rank_ruler and not _enriched_scores.is_empty():
		var ruler_y := tbl1_r.end.y - 28.0
		var th := _get_solo_thresholds()
		var cur_pts := int(_enriched_scores[0].get("total_vp", 0))
		draw_string(GameDB.font_bold, Vector2(left_x + 18.0, ruler_y + 15.0), "评级刻度", HORIZONTAL_ALIGNMENT_LEFT, 72.0, 12, GameDB.COL_MUTED)
		var bar_x := left_x + 92.0
		var bar_w := left_w - 230.0
		var max_sc := float(maxi(124, maxi(int(th["S"]) + 12, cur_pts + 6)))
		var bar_r := Rect2(bar_x, ruler_y + 6.0, bar_w, 8.0)
		GameDB.draw_pill(self, bar_r, Color("#DCE4EE"), Color.TRANSPARENT, 0, 4)
		var fill_w := clampf(float(cur_pts) / max_sc, 0.0, 1.0) * bar_w
		if fill_w > 2.0:
			GameDB.draw_pill(self, Rect2(bar_x, ruler_y + 6.0, fill_w, 8.0), Color("#D97706") if escaped else Color("#E11D48"), Color.TRANSPARENT, 0, 4)
		for rk_k in ["B", "A", "S"]:
			var tv := int(th[rk_k])
			var tx_m := bar_x + (float(tv) / max_sc) * bar_w
			draw_line(Vector2(tx_m, ruler_y + 2.0), Vector2(tx_m, ruler_y + 18.0), Color("#475569"), 1.5)
			draw_string(GameDB.font_num, Vector2(tx_m - 22.0, ruler_y + 2.0), "%s %d" % [rk_k, tv], HORIZONTAL_ALIGNMENT_CENTER, 44.0, 10, GameDB.COL_TEXT)
		draw_string(GameDB.font_bold, Vector2(bar_r.end.x + 12.0, ruler_y + 15.0), ("当前 %d 分" % cur_pts) if escaped else "未逃出记 F", HORIZONTAL_ALIGNMENT_LEFT, 120.0, 12, Color("#B45309") if escaped else Color("#BE123C"))

	# 2. 左中：全局三轨推进贡献表
	var sec2_y := tbl1_r.end.y + 12.0
	draw_string(GameDB.font_bold, Vector2(left_x, sec2_y + 16.0), "推进贡献", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 18, Color("#F8FAFC"))
	var tbl2_y := sec2_y + 24.0
	var tbl2_h := 34.0 + float(row_cnt) * 38.0 + 6.0
	var tbl2_r := Rect2(left_x, tbl2_y, left_w, tbl2_h)
	GameDB.draw_panel_pod(self, tbl2_r, Color("#F6F5F0", 0.96), Color("#CBD5E1"), 14, 8, 0.18, 1)

	var cols_tr := [
		{"k": "name", "l": "玩家", "w": 200.0, "c": GameDB.COL_INK},
		{"k": "route", "l": "路线", "w": 106.0, "c": Color("#059669")},
		{"k": "authority", "l": "权限", "w": 106.0, "c": Color("#2563EB")},
		{"k": "chaos", "l": "混乱", "w": 106.0, "c": Color("#E11D48")},
		{"k": "total", "l": "合计", "w": 112.0, "c": Color("#B45309"), "hi": true},
		{"k": "visits", "l": "交谈", "w": 106.0, "c": GameDB.COL_TEXT},
		{"k": "seats", "l": "常驻", "w": 106.0, "c": GameDB.COL_TEXT}
	]
	var cx2 := left_x + 14.0
	for c2 in cols_tr:
		var cw_t := float(c2["w"])
		if bool(c2.get("hi", false)):
			GameDB.draw_pill(self, Rect2(cx2 + 4.0, tbl2_y + 4.0, cw_t - 8.0, tbl2_h - 8.0), Color("#FEF3C7", 0.55), Color.TRANSPARENT, 0, 7)
		var al2 := HORIZONTAL_ALIGNMENT_LEFT if String(c2["k"]) == "name" else HORIZONTAL_ALIGNMENT_CENTER
		draw_string(GameDB.font_bold, Vector2(cx2 + (6.0 if al2 == HORIZONTAL_ALIGNMENT_LEFT else 0.0), tbl2_y + 22.0), String(c2["l"]), al2, cw_t, 12, GameDB.COL_MUTED)
		cx2 += cw_t
	draw_line(Vector2(left_x + 12.0, tbl2_y + 31.0), Vector2(tbl2_r.end.x - 12.0, tbl2_y + 31.0), Color("#CBD5E1"), 1.0)

	for r_i2 in range(row_cnt):
		var sc2: Dictionary = _enriched_scores[r_i2]
		var ts2: Dictionary = sc2.get("track_steps", {})
		var ry2 := tbl2_y + 33.0 + float(r_i2) * 38.0
		if r_i2 > 0:
			draw_line(Vector2(left_x + 12.0, ry2), Vector2(tbl2_r.end.x - 12.0, ry2), Color("#E2E8F0"), 1.0)
		var rx2 := left_x + 14.0
		for c2 in cols_tr:
			var ck2 := String(c2["k"])
			var cw_t2 := float(c2["w"])
			if ck2 == "name":
				draw_string(GameDB.font_bold, Vector2(rx2 + 6.0, ry2 + 25.0), String(sc2.get("player_name", "玩家")), HORIZONTAL_ALIGNMENT_LEFT, cw_t2 - 10.0, 14, GameDB.COL_INK)
			else:
				var tv2 := int(ts2.get(ck2, 0))
				var col_num: Color = c2["c"]
				draw_string(GameDB.font_num, Vector2(rx2, ry2 + 25.5), str(tv2), HORIZONTAL_ALIGNMENT_CENTER, cw_t2, 17 if ck2 == "total" else 16, col_num if tv2 > 0 else Color("#94A3B8"))
			rx2 += cw_t2

	# 3. 左下：得分明细双栏滚动舱（高分单卡排行榜 + 里程碑与奖项真实结算）
	var sec3_y := tbl2_r.end.y + 12.0
	var det_y := sec3_y + 24.0
	var det_h := maxf(130.0, box.end.y - 18.0 - det_y)
	_detail_box_rect = Rect2(left_x, det_y, left_w, det_h)
	draw_string(GameDB.font_bold, Vector2(left_x, sec3_y + 16.0), "因果力明细", HORIZONTAL_ALIGNMENT_LEFT, 240.0, 18, Color("#F8FAFC"))
	GameDB.draw_panel_pod(self, _detail_box_rect, Color("#F6F5F0", 0.96), Color("#CBD5E1"), 14, 8, 0.18, 1)

	_draw_vp_details_columns(_detail_box_rect, mode)

	# 4. 右半屏：上下两张纯粹量纲动态折线图
	var right_x := left_x + left_w + 24.0
	var right_w := box.end.x - right_x - 28.0
	var half_chart_h := (box.size.y - 84.0) * 0.5

	draw_string(GameDB.font_bold, Vector2(right_x, top_y + 18.0), "因果力走势", HORIZONTAL_ALIGNMENT_LEFT, 220.0, 18, Color("#F8FAFC"))
	var c1_box := Rect2(right_x, top_y + 28.0, right_w, half_chart_h)
	GameDB.draw_panel_pod(self, c1_box, Color("#111621", 0.95), Color("#475569"), 14, 10, 0.28, 1)
	_vp_chart_rect = Rect2(c1_box.position.x + 48.0, c1_box.position.y + 38.0, c1_box.size.x - 68.0, c1_box.size.y - 66.0)
	_draw_vp_race_chart(c1_box, _vp_chart_rect, mode)

	var c2_title_y := c1_box.end.y + 12.0
	draw_string(GameDB.font_bold, Vector2(right_x, c2_title_y + 16.0), "三轨进度", HORIZONTAL_ALIGNMENT_LEFT, 220.0, 18, Color("#F8FAFC"))
	var c2_box := Rect2(right_x, c2_title_y + 24.0, right_w, box.end.y - 18.0 - (c2_title_y + 24.0))
	GameDB.draw_panel_pod(self, c2_box, Color("#111621", 0.95), Color("#475569"), 14, 10, 0.28, 1)
	_track_chart_rect = Rect2(c2_box.position.x + 48.0, c2_box.position.y + 38.0, c2_box.size.x - 68.0, c2_box.size.y - 66.0)
	_draw_tracks_progress_chart(c2_box, _track_chart_rect)

	var map_col_x := left_x + 14.0 + 176.0 + 92.0
	for r_ih in range(row_cnt):
		var map_cell := Rect2(map_col_x, tbl1_y + 36.0 + float(r_ih) * 44.0, 76.0, 44.0)
		if map_cell.has_point(_hover_mouse):
			var sch: Dictionary = _enriched_scores[r_ih]
			var in_vp := int(sch.get("inner_map_vp", int(sch.get("map_vp", 0)) - int(sch.get("outside_vp", 0))))
			var out_vp := int(sch.get("outside_vp", 0))
			if in_vp > 0 or out_vp > 0:
				var tip_s := "院内房间 %d + 院外探明 %d" % [in_vp, out_vp]
				var tw_m := GameDB.font_sans.get_string_size(tip_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0
				var tip_r := Rect2(map_cell.get_center().x - tw_m * 0.5, map_cell.position.y - 28.0, tw_m, 24.0)
				GameDB.draw_pill(self, tip_r, Color("#141923", 0.96), Color("#38BDF8"), 1, 7)
				draw_string(GameDB.font_sans, Vector2(tip_r.position.x, tip_r.position.y + 16.5), tip_s, HORIZONTAL_ALIGNMENT_CENTER, tw_m, 12, Color("#F8FAFC"))
			break


func _build_player_detail_rows(sc: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for cd in sc.get("card_details", []):
		if typeof(cd) == TYPE_DICTIONARY:
			var ctype := String(cd.get("type", "green"))
			var t_col := Color("#1D334A") if ctype == "blue" else (Color("#B83342") if ctype == "red" else Color("#23785E"))
			rows.append({
				"vp": int(cd.get("vp", 0)),
				"title": String(cd.get("name", "")),
				"sub": String(cd.get("basis", "")),
				"dot": t_col
			})
	for od in sc.get("outside_details", []):
		if typeof(od) == TYPE_DICTIONARY:
			rows.append({
				"vp": int(od.get("vp", 2)),
				"title": "院外 · " + String(od.get("name", "")),
				"sub": "",
				"dot": Color("#0EA5E9")
			})
	for md in sc.get("milestone_details", []):
		if typeof(md) == TYPE_DICTIONARY:
			rows.append({
				"vp": int(md.get("vp", 4)),
				"title": "里程碑 · " + String(md.get("name", "")),
				"sub": "",
				"dot": Color("#2563EB")
			})
	for ad in sc.get("award_details", []):
		if typeof(ad) == TYPE_DICTIONARY:
			var avp := int(ad.get("vp", 0))
			var rk_lbl := String(ad.get("rank_label", ""))
			var sub_a := rk_lbl
			if ad.has("target"):
				sub_a = "%d/%d %s" % [int(ad.get("val", 0)), int(ad.get("target", 1)), rk_lbl]
			elif ad.has("val") and not rk_lbl.is_empty():
				sub_a = "%d · %s" % [int(ad.get("val", 0)), rk_lbl]
			rows.append({
				"vp": avp,
				"title": "奖项 · " + String(ad.get("name", "")),
				"sub": sub_a,
				"dot": Color("#D97706") if avp > 0 else Color("#94A3B8")
			})
	return rows


func _draw_vp_details_columns(r: Rect2, mode: String) -> void:
	var col_w := (r.size.x - 42.0) * 0.5
	var left_col_x := r.position.x + 14.0
	var right_col_x := left_col_x + col_w + 14.0
	draw_line(Vector2(left_col_x + col_w + 7.0, r.position.y + 12.0), Vector2(left_col_x + col_w + 7.0, r.end.y - 12.0), Color("#CBD5E1"), 1.0)

	var left_rows: Array[Dictionary] = []
	var right_rows: Array[Dictionary] = []
	var left_hdr := "卡牌得分"
	var right_hdr := "院外 · 里程碑 · 奖项"

	if mode == "solo" or _enriched_scores.size() < 2:
		var sc0 := _enriched_scores[0] if not _enriched_scores.is_empty() else {}
		for r_it in _build_player_detail_rows(sc0):
			var rt_s := String(r_it["title"])
			if rt_s.begins_with("院外") or rt_s.begins_with("里程碑") or rt_s.begins_with("奖项"):
				right_rows.append(r_it)
			else:
				left_rows.append(r_it)
	else:
		left_hdr = String(_enriched_scores[0].get("player_name", "第 1 名"))
		right_hdr = String(_enriched_scores[1].get("player_name", "第 2 名"))
		left_rows = _build_player_detail_rows(_enriched_scores[0])
		right_rows = _build_player_detail_rows(_enriched_scores[1])

	draw_string(GameDB.font_bold, Vector2(left_col_x + 4.0, r.position.y + 24.0), left_hdr, HORIZONTAL_ALIGNMENT_LEFT, col_w - 8.0, 13, GameDB.COL_MUTED)
	draw_string(GameDB.font_bold, Vector2(right_col_x + 4.0, r.position.y + 24.0), right_hdr, HORIZONTAL_ALIGNMENT_LEFT, col_w - 8.0, 13, GameDB.COL_MUTED)

	var row_h := 30.0
	var vis_rows := maxi(1, int(floor((r.size.y - 40.0) / row_h)))
	var max_len := maxi(left_rows.size(), right_rows.size())
	var max_scroll := maxi(0, max_len - vis_rows)
	detail_scroll = clampi(detail_scroll, 0, max_scroll)

	if max_scroll > 0:
		draw_string(GameDB.font_sans, Vector2(r.end.x - 120.0, r.position.y + 23.0), "滚轮翻看 %d/%d" % [detail_scroll + 1, max_scroll + 1], HORIZONTAL_ALIGNMENT_RIGHT, 106.0, 11, Color("#64748B"))

	_draw_single_detail_list(left_rows, left_col_x, r.position.y + 32.0, col_w, vis_rows, detail_scroll, "暂无卡牌得分")
	_draw_single_detail_list(right_rows, right_col_x, r.position.y + 32.0, col_w, vis_rows, detail_scroll, "未探明院外、宣告里程碑或开启奖项")


func _draw_single_detail_list(rows: Array[Dictionary], x: float, y0: float, w: float, vis_cnt: int, scroll_off: int, empty_txt: String) -> void:
	if rows.is_empty():
		draw_string(GameDB.font_sans, Vector2(x + 6.0, y0 + 28.0), empty_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 12.0, 13, GameDB.COL_MUTED)
		return
	var start_i := mini(scroll_off, maxi(0, rows.size() - 1))
	var end_i := mini(rows.size(), start_i + vis_cnt)
	for i in range(start_i, end_i):
		var it: Dictionary = rows[i]
		var ry := y0 + float(i - start_i) * 30.0
		var row_r := Rect2(x, ry, w, 26.0)
		GameDB.draw_pill(self, row_r, Color("#FFFFFF") if i % 2 == 0 else Color("#EEF2F7"), Color("#DCE4EE"), 1, 7)

		var vp_v := int(it["vp"])
		var vp_pill := Rect2(x + 5.0, ry + 3.0, 38.0, 20.0)
		var vp_bg := Color("#FEF3C7") if vp_v > 0 else (Color("#FFE4E6") if vp_v < 0 else Color("#E2E8F0"))
		var vp_fg := Color("#B45309") if vp_v > 0 else (Color("#BE123C") if vp_v < 0 else Color("#64748B"))
		GameDB.draw_pill(self, vp_pill, vp_bg, Color.TRANSPARENT, 0, 5)
		var vp_s := ("+%d" % vp_v) if vp_v >= 0 else str(vp_v)
		draw_string(GameDB.font_num, Vector2(vp_pill.position.x, ry + 18.0), vp_s, HORIZONTAL_ALIGNMENT_CENTER, 38.0, 13, vp_fg)

		draw_circle(Vector2(x + 52.0, ry + 13.0), 3.6, it["dot"] as Color)
		var sub_s := String(it.get("sub", ""))
		var title_max := (w - 142.0) if not sub_s.is_empty() else (w - 68.0)
		draw_string(GameDB.font_bold, Vector2(x + 61.0, ry + 18.0), String(it["title"]), HORIZONTAL_ALIGNMENT_LEFT, title_max, 13, GameDB.COL_INK if vp_v != 0 else Color("#64748B"))
		if not sub_s.is_empty():
			draw_string(GameDB.font_sans, Vector2(x + w - 82.0, ry + 17.5), sub_s, HORIZONTAL_ALIGNMENT_RIGHT, 74.0, 11, GameDB.COL_MUTED)


# ==================== 右半屏纯粹量纲双折线图 ====================

func _extract_timeline_series() -> Dictionary:
	var snaps: Array = full_engine_state.get("dailySnapshots", [])
	var x_labels: Array[String] = []
	var p1_vp: Array[float] = []
	var p2_vp: Array[float] = []
	var r_vals: Array[int] = []
	var a_vals: Array[int] = []
	var c_vals: Array[int] = []
	var last_day := -1

	for raw_s in snaps:
		if typeof(raw_s) != TYPE_DICTIONARY:
			continue
		var d_num := int(raw_s.get("day", x_labels.size() + 1))
		last_day = d_num
		x_labels.append("D%d" % d_num)
		var pmap: Dictionary = raw_s.get("players", {})
		p1_vp.append(float((pmap.get("p1", {}) as Dictionary).get("karma", 20)))
		if pmap.has("p2"):
			p2_vp.append(float((pmap.get("p2", {}) as Dictionary).get("karma", 20)))
		var t_s: Dictionary = raw_s.get("tracks", {})
		r_vals.append(int(t_s.get("route", 0)))
		a_vals.append(int(t_s.get("authority", 0)))
		c_vals.append(int(t_s.get("chaos", 0)))

	var sc_p1 := _get_score_for_pid("p1")
	var sc_p2 := _get_score_for_pid("p2")
	var end_p1 := float(sc_p1.get("total_vp", 20))
	var end_p2 := float(sc_p2.get("total_vp", 20))
	var end_trks: Dictionary = full_engine_state.get("tracks", match_state.get("tracks", {}))
	var er := int(end_trks.get("route", 0))
	var ea := int(end_trks.get("authority", 0))
	var ec := int(end_trks.get("chaos", 0))
	var cur_day := int(full_engine_state.get("day", match_state.get("day", 1)))

	if x_labels.is_empty():
		x_labels = ["开局", "终局"]
		p1_vp = [20.0, end_p1]
		p2_vp = [20.0, end_p2]
		r_vals = [0, er]
		a_vals = [0, ea]
		c_vals = [0, ec]
	elif last_day == cur_day and x_labels.size() >= 2:
		x_labels[x_labels.size() - 1] = "终局"
		p1_vp[p1_vp.size() - 1] = end_p1
		if not p2_vp.is_empty():
			p2_vp[p2_vp.size() - 1] = end_p2
		r_vals[r_vals.size() - 1] = er
		a_vals[a_vals.size() - 1] = ea
		c_vals[c_vals.size() - 1] = ec
	else:
		x_labels.append("终局")
		p1_vp.append(end_p1)
		if not p2_vp.is_empty() or _enriched_scores.size() >= 2:
			if p2_vp.is_empty():
				p2_vp.append(20.0)
			p2_vp.append(end_p2)
		r_vals.append(er)
		a_vals.append(ea)
		c_vals.append(ec)

	if x_labels.size() >= 2 and x_labels[0] == x_labels[1]:
		x_labels[0] = "开局"

	return {
		"labels": x_labels,
		"p1_vp": p1_vp,
		"p2_vp": p2_vp,
		"route": r_vals,
		"authority": a_vals,
		"chaos": c_vals
	}


func _draw_progressive_polyline(pts: PackedVector2Array, col: Color, width: float, prog: float, fill_bottom_y: float = -1.0) -> void:
	if pts.size() < 2 or prog <= 0.001:
		return
	var p := clampf(prog, 0.0, 1.0)
	var total_segs := float(pts.size() - 1)
	var scaled := p * total_segs
	var full_cnt := int(floor(scaled))
	var frac := scaled - float(full_cnt)

	var sub := PackedVector2Array()
	for i in range(mini(pts.size(), full_cnt + 1)):
		sub.append(pts[i])
	if full_cnt < pts.size() - 1 and frac > 0.001:
		sub.append(pts[full_cnt].lerp(pts[full_cnt + 1], frac))

	if fill_bottom_y > 0.0 and sub.size() >= 2:
		var poly := PackedVector2Array()
		for sp in sub:
			poly.append(sp)
		poly.append(Vector2(sub[sub.size() - 1].x, fill_bottom_y))
		poly.append(Vector2(sub[0].x, fill_bottom_y))
		draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.11))

	if sub.size() >= 2:
		draw_polyline(sub, col, width, true)
	for i in range(mini(pts.size(), full_cnt + 1)):
		draw_circle(pts[i], 3.8, col)
		draw_circle(pts[i], 1.6, Color("#111621"))


func _draw_vp_race_chart(card_box: Rect2, plot_r: Rect2, mode: String) -> void:
	var tl := _extract_timeline_series()
	var x_labels: Array = tl["labels"]
	var p1_arr: Array = tl["p1_vp"]
	var p2_arr: Array = tl["p2_vp"]
	var cnt := x_labels.size()
	var prog := 1.0 if _entrance_prog >= 0.99 else _chart_prog

	var max_v := 105.0
	for v1 in p1_arr:
		max_v = maxf(max_v, float(v1) + 8.0)
	for v2 in p2_arr:
		max_v = maxf(max_v, float(v2) + 8.0)
	var min_v := 10.0

	for gi in range(5):
		var ratio := float(gi) / 4.0
		var gy := plot_r.end.y - ratio * plot_r.size.y
		draw_line(Vector2(plot_r.position.x, gy), Vector2(plot_r.end.x, gy), Color("#334155", 0.50), 1.0)
		var val_lbl := int(round(lerpf(min_v, max_v, ratio)))
		draw_string(GameDB.font_num, Vector2(plot_r.position.x - 42.0, gy + 4.0), str(val_lbl), HORIZONTAL_ALIGNMENT_RIGHT, 36.0, 11, Color("#94A3B8"))

	if mode == "solo":
		var th := _get_solo_thresholds()
		for rk_k in ["B", "A", "S"]:
			var tv := float(th[rk_k])
			if tv <= max_v:
				var ty := plot_r.end.y - clampf((tv - min_v) / (max_v - min_v), 0.0, 1.0) * plot_r.size.y
				_draw_chart_dashed_h(plot_r.position.x, plot_r.end.x, ty, Color("#FBBF24", 0.30))
				draw_string(GameDB.font_num, Vector2(plot_r.end.x - 42.0, ty - 3.0), "%s %d" % [rk_k, int(tv)], HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 10, Color("#FDE68A", 0.80))

	var p1_sc := _get_score_for_pid("p1")
	var p1_rids: Array = p1_sc.get("role_ids", ["R01"])
	var p1_col: Color = GameDB.get_role_livery(String(p1_rids[0]) if not p1_rids.is_empty() else "R01")["accent"]
	if mode == "solo":
		p1_col = Color("#FBBF24")

	var pts1 := PackedVector2Array()
	for i in range(cnt):
		var u := float(i) / float(maxi(1, cnt - 1))
		var px := plot_r.position.x + u * plot_r.size.x
		var py := plot_r.end.y - clampf((float(p1_arr[i]) - min_v) / (max_v - min_v), 0.0, 1.0) * plot_r.size.y
		pts1.append(Vector2(px, py))

	if mode != "solo" and p2_arr.size() == cnt and _enriched_scores.size() >= 2:
		var p2_sc := _get_score_for_pid("p2")
		var p2_rids: Array = p2_sc.get("role_ids", ["R02"])
		var p2_col: Color = GameDB.get_role_livery(String(p2_rids[0]) if not p2_rids.is_empty() else "R02")["accent"]
		if p2_col.is_equal_approx(p1_col):
			p2_col = Color("#F472B6")
		var pts2 := PackedVector2Array()
		for j in range(cnt):
			var u2 := float(j) / float(maxi(1, cnt - 1))
			var px2 := plot_r.position.x + u2 * plot_r.size.x
			var py2 := plot_r.end.y - clampf((float(p2_arr[j]) - min_v) / (max_v - min_v), 0.0, 1.0) * plot_r.size.y
			pts2.append(Vector2(px2, py2))
		_draw_progressive_polyline(pts2, p2_col, 2.6, prog)
		_draw_progressive_polyline(pts1, p1_col, 3.0, prog)

		var leg_x := card_box.end.x - 240.0
		var leg_y := card_box.position.y + 18.0
		draw_circle(Vector2(leg_x, leg_y), 4.5, p1_col)
		draw_string(GameDB.font_bold, Vector2(leg_x + 9.0, leg_y + 4.5), String(p1_sc.get("player_name", "P1")), HORIZONTAL_ALIGNMENT_LEFT, 96.0, 12, Color("#E2E8F0"))
		draw_circle(Vector2(leg_x + 114.0, leg_y), 4.5, p2_col)
		draw_string(GameDB.font_bold, Vector2(leg_x + 123.0, leg_y + 4.5), String(p2_sc.get("player_name", "P2")), HORIZONTAL_ALIGNMENT_LEFT, 96.0, 12, Color("#E2E8F0"))
	else:
		_draw_progressive_polyline(pts1, p1_col, 3.0, prog, plot_r.end.y)
		draw_circle(Vector2(card_box.end.x - 102.0, card_box.position.y + 18.0), 4.5, p1_col)
		draw_string(GameDB.font_bold, Vector2(card_box.end.x - 92.0, card_box.position.y + 22.5), "总分", HORIZONTAL_ALIGNMENT_LEFT, 72.0, 12, Color("#E2E8F0"))

	_draw_x_axis_labels(plot_r, x_labels)

	if plot_r.grow(10.0).has_point(_hover_mouse) and cnt >= 2:
		var h_idx := clampi(int(round(((_hover_mouse.x - plot_r.position.x) / plot_r.size.x) * float(cnt - 1))), 0, cnt - 1)
		var hx := pts1[h_idx].x
		draw_line(Vector2(hx, plot_r.position.y), Vector2(hx, plot_r.end.y), Color("#93C5FD", 0.45), 1.2)
		var tip := "%s  ·  %d 分" % [String(x_labels[h_idx]), int(round(float(p1_arr[h_idx])))]
		if mode != "solo" and h_idx < p2_arr.size():
			tip = "%s  ·  %d : %d" % [String(x_labels[h_idx]), int(round(float(p1_arr[h_idx]))), int(round(float(p2_arr[h_idx])))]
		_draw_chart_hover_pill(card_box, hx, plot_r.position.y + 6.0, tip)


func _draw_tracks_progress_chart(card_box: Rect2, plot_r: Rect2) -> void:
	var tl := _extract_timeline_series()
	var x_labels: Array = tl["labels"]
	var r_arr: Array = tl["route"]
	var a_arr: Array = tl["authority"]
	var c_arr: Array = tl["chaos"]
	var cnt := x_labels.size()
	var prog := 1.0 if _entrance_prog >= 0.99 else _chart_prog

	for gi in range(3):
		var ratio := float(gi) * 0.5
		var gy := plot_r.end.y - ratio * plot_r.size.y
		draw_line(Vector2(plot_r.position.x, gy), Vector2(plot_r.end.x, gy), Color("#334155", 0.50), 1.0)
		draw_string(GameDB.font_num, Vector2(plot_r.position.x - 44.0, gy + 4.0), "%d%%" % int(ratio * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 11, Color("#94A3B8"))

	var r_max_i := int(full_engine_state.get("route_max", match_state.get("route_max", GameDB.balance.get("routeMax", 12))))
	var a_max_i := int(full_engine_state.get("authority_max", match_state.get("authority_max", GameDB.balance.get("authorityMax", 8))))
	var c_max_i := int(full_engine_state.get("chaos_max", match_state.get("chaos_max", GameDB.balance.get("chaosMax", 14))))
	var specs := [
		{"arr": r_arr, "max": float(maxi(1, r_max_i)), "col": Color("#10B981"), "lbl": "路线", "y_off": -2.6, "w": 3.2},
		{"arr": a_arr, "max": float(maxi(1, a_max_i)), "col": Color("#3B82F6"), "lbl": "权限", "y_off": 0.0, "w": 2.6},
		{"arr": c_arr, "max": float(maxi(1, c_max_i)), "col": Color("#F43F5E"), "lbl": "混乱", "y_off": 2.6, "w": 2.2}
	]
	for si in range(specs.size()):
		var sp: Dictionary = specs[si]
		var vals: Array = sp["arr"]
		var max_d := float(sp["max"])
		var scol: Color = sp["col"]
		var y_off := float(sp["y_off"])
		var lw := float(sp["w"])
		var pts := PackedVector2Array()
		for i in range(cnt):
			var u := float(i) / float(maxi(1, cnt - 1))
			var px := plot_r.position.x + u * plot_r.size.x
			var py := plot_r.end.y - clampf(float(vals[i]) / max_d, 0.0, 1.0) * plot_r.size.y + y_off
			pts.append(Vector2(px, clampf(py, plot_r.position.y - 3.0, plot_r.end.y + 3.0)))
		_draw_progressive_polyline(pts, scol, lw, prog)

		var lx := card_box.end.x - 236.0 + float(si) * 76.0
		var ly := card_box.position.y + 18.0
		draw_circle(Vector2(lx, ly), 4.5, scol)
		draw_string(GameDB.font_bold, Vector2(lx + 9.0, ly + 4.5), String(sp["lbl"]), HORIZONTAL_ALIGNMENT_LEFT, 56.0, 12, Color("#E2E8F0"))

	_draw_x_axis_labels(plot_r, x_labels)

	if plot_r.grow(10.0).has_point(_hover_mouse) and cnt >= 2:
		var h_idx := clampi(int(round(((_hover_mouse.x - plot_r.position.x) / plot_r.size.x) * float(cnt - 1))), 0, cnt - 1)
		var hx := plot_r.position.x + (float(h_idx) / float(maxi(1, cnt - 1))) * plot_r.size.x
		draw_line(Vector2(hx, plot_r.position.y), Vector2(hx, plot_r.end.y), Color("#93C5FD", 0.45), 1.2)
		var tip := "%s · 路线 %d/%d · 权限 %d/%d · 混乱 %d/%d" % [String(x_labels[h_idx]), int(r_arr[h_idx]), r_max_i, int(a_arr[h_idx]), a_max_i, int(c_arr[h_idx]), c_max_i]
		_draw_chart_hover_pill(card_box, hx, plot_r.position.y + 6.0, tip)


func _draw_x_axis_labels(plot_r: Rect2, x_labels: Array) -> void:
	var cnt := x_labels.size()
	var stride := maxi(1, int(ceil(float(cnt) / 8.0)))
	for xi in range(0, cnt, stride):
		var ux := float(xi) / float(maxi(1, cnt - 1))
		var lx := plot_r.position.x + ux * plot_r.size.x
		draw_string(GameDB.font_num, Vector2(lx - 22.0, plot_r.end.y + 18.0), String(x_labels[xi]), HORIZONTAL_ALIGNMENT_CENTER, 44.0, 11, Color("#CBD5E1"))
	if (cnt - 1) % stride != 0 and cnt >= 2:
		draw_string(GameDB.font_num, Vector2(plot_r.end.x - 22.0, plot_r.end.y + 18.0), String(x_labels[cnt - 1]), HORIZONTAL_ALIGNMENT_CENTER, 44.0, 11, Color("#FDE68A"))


func _draw_chart_dashed_h(x0: float, x1: float, y: float, col: Color) -> void:
	var cx := x0
	while cx < x1:
		draw_line(Vector2(cx, y), Vector2(minf(x1, cx + 6.0), y), col, 1.0)
		cx += 11.0


func _draw_chart_hover_pill(card_box: Rect2, cx: float, y: float, txt: String) -> void:
	var pw := GameDB.font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x + 20.0
	var px := clampf(cx - pw * 0.5, card_box.position.x + 12.0, card_box.end.x - pw - 12.0)
	var pr := Rect2(px, y, pw, 22.0)
	GameDB.draw_pill(self, pr, Color("#0B0F17", 0.94), Color("#60A5FA"), 1, 7)
	draw_string(GameDB.font_bold, Vector2(pr.position.x, pr.position.y + 15.0), txt, HORIZONTAL_ALIGNMENT_CENTER, pw, 11, Color("#F8FAFC"))


# ==================== 分页 ②：牌面陈列（玩家切换 + 6 筛选 + 3 排序） ====================

func _draw_deck_showcase_tab(box: Rect2, mode: String, role_prim: Color) -> void:
	var fx := box.position.x + 32.0
	var fy := box.position.y + 18.0

	if mode != "solo" and _enriched_scores.size() >= 2:
		for pid_s: String in ["p1", "p2"]:
			var p_d := _get_player_dict(pid_s)
			var p_nm := String(p_d.get("name", pid_s.to_upper()))
			var cnt_d := _count_player_total_cards(pid_s)
			var plbl := "%s %d" % [p_nm, int(cnt_d["all"])]
			var pw := GameDB.font_bold.get_string_size(plbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 26.0
			var pr := Rect2(fx, fy, pw, 36.0)
			_player_switch_rects[pid_s] = pr
			var psel: bool = (viewed_deck_pid == pid_s)
			GameDB.draw_pill(self, pr, Color("#D97706") if psel else Color("#181E2B"), Color("#FEF08A") if psel else Color("#475569"), 2 if psel else 1, 10)
			draw_string(GameDB.font_bold, Vector2(fx, fy + 24.0), plbl, HORIZONTAL_ALIGNMENT_CENTER, pw, 13, Color("#FFFFFF") if psel else Color("#CBD5E1"))
			fx += pw + 8.0
		fx += 10.0

	var c_map := _count_player_total_cards(viewed_deck_pid)
	var filters := [
		{"k": "all", "l": "全部 %d" % int(c_map["all"])},
		{"k": "role_talent", "l": "角色与天赋 %d" % int(c_map["rt"])},
		{"k": "blue", "l": "蓝牌 %d" % int(c_map["blue"])},
		{"k": "green", "l": "绿牌 %d" % int(c_map["green"])},
		{"k": "red", "l": "红牌 %d" % int(c_map["red"])},
		{"k": "vp_only", "l": "因果力牌 %d" % int(c_map["vp"])}
	]
	for f in filters:
		var fk := String(f["k"])
		var fl := String(f["l"])
		var fw := GameDB.font_bold.get_string_size(fl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 26.0
		var fr := Rect2(fx, fy, fw, 36.0)
		_filter_rects[fk] = fr
		var sel := deck_filter == fk
		var hov := _hover_id == ("flt:" + fk)
		var f_bg := role_prim if sel else (Color("#253044") if hov else Color("#1B2230", 0.92))
		GameDB.draw_pill(self, fr, f_bg, Color("#FEF08A") if sel else Color("#475569"), 2 if sel else 1, 18)
		draw_string(GameDB.font_bold, Vector2(fx, fy + 23.5), fl, HORIZONTAL_ALIGNMENT_CENTER, fw, 13, Color("#FFFFFF") if sel else Color("#E2E8F0"))
		fx += fw + 8.0

	var sorts := [
		{"k": "order", "l": "顺序"},
		{"k": "vp", "l": "因果力"},
		{"k": "cost", "l": "费用"}
	]
	var sx_r := box.end.x - 32.0
	for i in range(sorts.size() - 1, -1, -1):
		var sd: Dictionary = sorts[i]
		var sk := String(sd["k"])
		var sl := String(sd["l"])
		var sw := 68.0
		sx_r -= sw
		var sr := Rect2(sx_r, fy, sw, 36.0)
		_sort_rects[sk] = sr
		var ssel := deck_sort == sk
		var shov := _hover_id == ("srt:" + sk)
		GameDB.draw_pill(self, sr, Color("#286684") if ssel else (Color("#242E40") if shov else Color("#181E2B")), Color("#93C5FD") if ssel else Color("#3B475C"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(sr.position.x, fy + 23.5), sl, HORIZONTAL_ALIGNMENT_CENTER, sw, 13, Color("#FFFFFF") if ssel else Color("#CBD5E1"))
		sx_r -= 6.0
	draw_string(GameDB.font_sans, Vector2(sx_r - 48.0, fy + 23.5), "排序", HORIZONTAL_ALIGNMENT_RIGHT, 42.0, 12, Color("#94A3B8"))

	var items := _collect_deck_items(viewed_deck_pid)
	if items.is_empty():
		draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), "暂无卡牌", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 17, Color("#CBD5E1"))
		return

	var total_pages := maxi(1, int(ceil(float(items.size()) / 10.0)))
	if total_pages > 1:
		var py := box.end.y - 44.0
		var prev_r := Rect2(box.get_center().x - 156.0, py, 98.0, 32.0)
		var next_r := Rect2(box.get_center().x + 58.0, py, 98.0, 32.0)
		if deck_page > 0:
			_page_rects["prev_deck"] = prev_r
		if deck_page < total_pages - 1:
			_page_rects["next_deck"] = next_r
		GameDB.draw_pill(self, prev_r, Color("#286684") if deck_page > 0 else Color("#232A38"), Color("#60A5FA") if deck_page > 0 else Color("#3B465A"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(prev_r.position.x, prev_r.position.y + 21.0), "上一页", HORIZONTAL_ALIGNMENT_CENTER, 98.0, 13, Color("#FFFFFF") if deck_page > 0 else Color("#64748B"))
		draw_string(GameDB.font_num, Vector2(box.get_center().x - 48.0, py + 22.0), "%d / %d" % [deck_page + 1, total_pages], HORIZONTAL_ALIGNMENT_CENTER, 96.0, 15, Color("#F8FAFC"))
		GameDB.draw_pill(self, next_r, Color("#286684") if deck_page < total_pages - 1 else Color("#232A38"), Color("#60A5FA") if deck_page < total_pages - 1 else Color("#3B465A"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(next_r.position.x, next_r.position.y + 21.0), "下一页", HORIZONTAL_ALIGNMENT_CENTER, 98.0, 13, Color("#FFFFFF") if deck_page < total_pages - 1 else Color("#64748B"))


# ==================== 分页 ③：三环地图与对局日志 ====================

func _draw_map_and_logs_tab(box: Rect2) -> void:
	var owners: Dictionary = full_engine_state.get("mapNodeOwners", {})
	var out_owners: Dictionary = full_engine_state.get("outsideNodeOwners", {})
	var active_out: Array = full_engine_state.get("activeOutsideNodeIds", [])
	var p1_sc := _get_score_for_pid("p1")
	var lit_cnt := owners.size()
	var map_hdr := "三环地图  ·  点亮 %d 处  ·  地图 %d 分" % [lit_cnt, int(p1_sc.get("map_vp", 0))]
	if not active_out.is_empty():
		map_hdr = "三环地图  ·  点亮 %d 处  ·  院外 %d 处  ·  地图 %d 分" % [lit_cnt, out_owners.size(), int(p1_sc.get("map_vp", 0))]
	draw_string(GameDB.font_bold, Vector2(104.0, 266.0), map_hdr, HORIZONTAL_ALIGNMENT_LEFT, 580.0, 18, Color("#F8FAFC"))

	var log_x := 912.0
	var log_w := box.end.x - log_x - 28.0
	var log_box := Rect2(log_x, 286.0, log_w, 654.0)
	draw_string(GameDB.font_bold, Vector2(log_x, 266.0), "对局日志", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 18, Color("#F8FAFC"))

	var l_filters := [
		{"k": "all", "l": "全部"},
		{"k": "key", "l": "关键节点"}
	]
	var lfx := log_box.end.x - 188.0
	for lf in l_filters:
		var lfk := String(lf["k"])
		var lfl := String(lf["l"])
		var lfw := 90.0
		var lfr := Rect2(lfx, 244.0, lfw, 32.0)
		_log_filter_rects[lfk] = lfr
		var lsel := log_filter == lfk
		GameDB.draw_pill(self, lfr, Color("#286684") if lsel else Color("#1B2230"), Color("#93C5FD") if lsel else Color("#475569"), 1, 9)
		draw_string(GameDB.font_bold, Vector2(lfx, 265.0), lfl, HORIZONTAL_ALIGNMENT_CENTER, lfw, 12, Color("#FFFFFF") if lsel else Color("#CBD5E1"))
		lfx += lfw + 8.0

	GameDB.draw_panel_pod(self, log_box, Color("#F6F5F0", 0.96), Color("#94A3B8"), 14, 10, 0.22, 1)

	var entries: Array = []
	if log_filter == "key":
		var km: Array = full_engine_state.get("keyMoments", [])
		if not km.is_empty():
			entries = km.duplicate()
		else:
			for raw_item in full_engine_state.get("logs", []):
				var s_txt := String(raw_item) if typeof(raw_item) != TYPE_DICTIONARY else String(raw_item.get("text", ""))
				if s_txt.find("里程碑") >= 0 or s_txt.find("奖项") >= 0 or s_txt.find("推进") >= 0 or s_txt.find("点亮") >= 0 or s_txt.find("院外坐标") >= 0 or s_txt.find("第 ") == 0:
					entries.append(raw_item)
	else:
		entries = (full_engine_state.get("logs", []) as Array).duplicate()

	if entries.is_empty():
		draw_string(GameDB.font_sans, Vector2(log_box.position.x, log_box.get_center().y), "暂无记录", HORIZONTAL_ALIGNMENT_CENTER, log_box.size.x, 15, GameDB.COL_MUTED)
		return

	var per_p := 14
	var total_lp := maxi(1, int(ceil(float(entries.size()) / float(per_p))))
	log_page = clampi(log_page, 0, total_lp - 1)
	var start_l := log_page * per_p
	var end_l := mini(entries.size(), start_l + per_p)

	var ly := log_box.position.y + 16.0
	for idx in range(start_l, end_l):
		var raw_l = entries[entries.size() - 1 - idx]
		var txt := String(raw_l) if typeof(raw_l) != TYPE_DICTIONARY else ("第 %d 天 · %s" % [int(raw_l.get("day", 1)), String(raw_l.get("text", ""))])
		var lrow := Rect2(log_box.position.x + 16.0, ly, log_box.size.x - 32.0, 36.0)
		GameDB.draw_pill(self, lrow, Color("#FFFFFF") if idx % 2 == 0 else Color("#EEF2F7"), Color("#DCE4EE"), 1, 8)
		draw_string(GameDB.font_sans, Vector2(lrow.position.x + 12.0, lrow.position.y + 23.5), txt, HORIZONTAL_ALIGNMENT_LEFT, lrow.size.x - 24.0, 13, GameDB.COL_INK)
		ly += 40.0

	if total_lp > 1:
		var py := log_box.end.y - 42.0
		var prev_r := Rect2(log_box.get_center().x - 140.0, py, 88.0, 30.0)
		var next_r := Rect2(log_box.get_center().x + 52.0, py, 88.0, 30.0)
		if log_page > 0:
			_page_rects["prev_log"] = prev_r
		if log_page < total_lp - 1:
			_page_rects["next_log"] = next_r
		GameDB.draw_pill(self, prev_r, GameDB.COL_SLATE_MID if log_page > 0 else Color("#CBD5E1"), Color.TRANSPARENT, 0, 8)
		draw_string(GameDB.font_bold, Vector2(prev_r.position.x, prev_r.position.y + 20.0), "上一页", HORIZONTAL_ALIGNMENT_CENTER, 88.0, 12, Color("#FFFFFF"))
		draw_string(GameDB.font_num, Vector2(log_box.get_center().x - 44.0, py + 21.0), "%d / %d" % [log_page + 1, total_lp], HORIZONTAL_ALIGNMENT_CENTER, 88.0, 14, Color("#181B20"))
		GameDB.draw_pill(self, next_r, GameDB.COL_SLATE_MID if log_page < total_lp - 1 else Color("#CBD5E1"), Color.TRANSPARENT, 0, 8)
		draw_string(GameDB.font_bold, Vector2(next_r.position.x, next_r.position.y + 20.0), "下一页", HORIZONTAL_ALIGNMENT_CENTER, 88.0, 12, Color("#FFFFFF"))
