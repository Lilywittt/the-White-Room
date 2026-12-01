class_name EndgameView
extends Control

## 《白屋 · 逃离圣心医院》v2.1 电影感破晓/封锁终局舞台与三页式本局深度回顾画廊（1920 × 1080）
## 1. 上半屏敞开 332px 全景破晓朝阳、城市天际线与飞舞病历原画舞台，配暖金晨曦光束、光尘粒子与金属大印章
## 2. 下半屏采用紧凑通透曜石毛玻璃画廊舱，三大回顾分页一键切换：
##    ① 本局得分与轨迹（五维计分柱 + 本局行动盘点 + 十日因果力/理智/羁绊成长折线 + 本局关键时刻）
##    ② 本局构筑陈列（真实实体卡牌展示身份·特质·常驻蓝牌·已打绿牌·个人红牌及顶层不遮挡单卡得分标）
##    ③ 最终版图与记录（实机三环医院终局版图快照 + 完整对局行动日志翻页）

signal play_again_requested()
signal back_to_box_requested()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const HospitalMapBoardScript := preload("res://scripts/ui/board/hospital_map_board.gd")

var match_state: Dictionary = {}
var full_engine_state: Dictionary = {}
var scores: Array = []

var active_tab: String = "overview"
var deck_filter: String = "all"
var deck_page: int = 0
var log_page: int = 0

var _tab_rects: Dictionary = {}
var _filter_rects: Dictionary = {}
var _page_rects: Dictionary = {}
var _again_rect: Rect2 = Rect2()
var _box_rect: Rect2 = Rect2()
var _hover_id: String = ""

var _anim_t: float = 0.0
var _entrance_prog: float = 0.0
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
	for _i in range(58):
		_particles.append({
			"x": rng.randf_range(0.0, 1920.0),
			"y": rng.randf_range(0.0, 1080.0),
			"vx": rng.randf_range(-16.0, 22.0),
			"vy": rng.randf_range(-32.0, -10.0),
			"r": rng.randf_range(1.8, 4.6),
			"phase": rng.randf_range(0.0, TAU),
			"alpha": rng.randf_range(0.30, 0.82)
		})


func show_results(state_data: Dictionary, score_list: Array, engine_state: Dictionary = {}) -> void:
	match_state = state_data
	scores = score_list
	full_engine_state = engine_state
	active_tab = "overview"
	deck_filter = "all"
	deck_page = 0
	log_page = 0
	visible = true

	_entrance_prog = 0.0
	_stamp_scale = 2.6
	_stamp_alpha = 0.0
	var tw := create_tween()
	tw.tween_property(self, "_entrance_prog", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_stamp_scale", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_stamp_alpha", 1.0, 0.18)
	tw.tween_callback(func():
		Sfx.play_stamp()
	)

	_rebuild_sub_views()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	for pt in _particles:
		var nx := float(pt["x"]) + float(pt["vx"]) * delta + sin(_anim_t * 0.9 + float(pt["phase"])) * 5.0 * delta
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


func _get_p1_dict() -> Dictionary:
	var players: Array = full_engine_state.get("players", [])
	for p in players:
		if typeof(p) == TYPE_DICTIONARY and String(p.get("id", "")) == "p1":
			return p
	if not players.is_empty() and typeof(players[0]) == TYPE_DICTIONARY:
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
	var score := int(vp_d.get("fixed", 0))
	var mult := int(vp_d.get("multiplier", 1))
	if vp_d.has("perSelfToken") and int(vp_d["perSelfToken"]) > 0:
		var cid := String(cdef.get("id", ""))
		var toks := int((p_dict.get("cardTokens", {}) as Dictionary).get(cid, 0))
		score += int(toks / maxi(1, int(vp_d["perSelfToken"]))) * mult
	if vp_d.has("perBond") and int(vp_d["perBond"]) > 0:
		var b_val := int(p_dict.get("bond", 0))
		score += int(b_val / maxi(1, int(vp_d["perBond"]))) * mult
	if vp_d.has("perTag"):
		var pt: Dictionary = vp_d["perTag"]
		var per_n := maxi(1, int(pt.get("per", 1)))
		var t_cnt := int(_count_p_tags(p_dict).get(String(pt.get("tag", "")), 0))
		score += int(t_cnt / per_n) * mult
	if vp_d.has("maxTotal"):
		score = mini(int(vp_d["maxTotal"]), score)
	elif vp_d.has("maxVp"):
		score = mini(int(vp_d["maxVp"]), score)
	return score


func _collect_deck_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p1 := _get_p1_dict()
	if p1.is_empty():
		return out

	if deck_filter == "all" or deck_filter == "role_talent":
		for rid in p1.get("roleIds", []):
			var rs := String(rid)
			if GameDB.roles_by_id.has(rs):
				out.append({"kind": "role", "data": GameDB.roles_by_id[rs], "vp": 0, "tag": "身份"})
		for tid in p1.get("talentIds", []):
			var ts := String(tid)
			if GameDB.talents_by_id.has(ts):
				out.append({"kind": "talent", "data": GameDB.talents_by_id[ts], "vp": 0, "tag": "特质"})

	if deck_filter == "all" or deck_filter == "blue":
		for bid in p1.get("inPlayBlues", []):
			var bs := String(bid)
			if GameDB.cards_by_id.has(bs):
				var bc: Dictionary = GameDB.cards_by_id[bs]
				out.append({"kind": "card", "data": bc, "vp": _estimate_single_card_vp(p1, bc), "tokens": int((p1.get("cardTokens", {}) as Dictionary).get(bs, -1)), "tag": "常驻蓝牌"})

	if deck_filter == "all" or deck_filter == "green":
		for gid in p1.get("inPlayGreens", []):
			var gs := String(gid)
			if GameDB.cards_by_id.has(gs):
				var gc: Dictionary = GameDB.cards_by_id[gs]
				out.append({"kind": "card", "data": gc, "vp": _estimate_single_card_vp(p1, gc), "tokens": -1, "tag": "已打绿牌"})

	if deck_filter == "all" or deck_filter == "red":
		for eid in p1.get("settledEvents", []):
			var es := String(eid)
			if GameDB.cards_by_id.has(es):
				var ec: Dictionary = GameDB.cards_by_id[es]
				out.append({"kind": "card", "data": ec, "vp": _estimate_single_card_vp(p1, ec), "tokens": -1, "tag": "个人红牌"})

	return out


func _rebuild_sub_views() -> void:
	_clear_sub_views()
	if not visible:
		return

	if active_tab == "deck":
		var items := _collect_deck_items()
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
		var gy := 40.0
		var tot_w := float(cols) * cw + float(cols - 1) * gx
		var sx := (1920.0 - tot_w) * 0.5
		var sy := 304.0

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
			pc.position = Vector2(sx + float(local_i % cols) * (cw + gx), sy + float(local_i / cols) * (ch + gy))
			pc.set_meta("recap_vp", int(it.get("vp", 0)))
			pc.set_meta("recap_tag", String(it.get("tag", "")))
			pc.set_meta("recap_cw", cw)
			var cap_toks := int(it.get("tokens", -1))
			pc.mouse_entered.connect(func():
				pc.z_index = 45
				if pc.get_card_kind() == "card":
					var h_st := {"playable": true, "show_quote": true}
					if cap_toks >= 0:
						h_st["tokens"] = cap_toks
					pc.set_state_info(h_st)
				var tw := pc.create_tween()
				tw.tween_property(pc, "scale", Vector2(1.02, 1.02), 0.10)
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
		_recap_map.position = Vector2(108.0, 290.0)
		_recap_map.size = Vector2(780.0, 650.0)
		_deck_container.add_child(_recap_map)
		var p1_r := String(match_state.get("primary_role_id", "R01"))
		_recap_map.set_player_roles(p1_r, "R03")
		var trks: Dictionary = full_engine_state.get("tracks", match_state.get("tracks", {}))
		_recap_map.sync_board_state(
			full_engine_state.get("mapNodeOwners", {}),
			int(trks.get("route", 0)),
			int(trks.get("authority", 0)),
			int(trks.get("chaos", 0)),
			full_engine_state.get("claimedChaosSteps", [])
		)
		_recap_map.set_frontier_nodes([], false)


func _draw_deck_card_badges() -> void:
	if active_tab != "deck" or not visible:
		return
	for pc in _spawned_cards:
		if pc == null or not is_instance_valid(pc):
			continue
		var vp_v := int(pc.get_meta("recap_vp", 0))
		var tag_s := String(pc.get_meta("recap_tag", ""))
		var cw := float(pc.get_meta("recap_cw", 150.4))
		var cpos := pc.position
		var badge_r := Rect2(cpos.x + (cw - 88.0) * 0.5, cpos.y - 24.0, 88.0, 20.0)
		if vp_v > 0:
			GameDB.draw_pill(_badge_overlay, badge_r, Color("#D97706"), Color("#FEF08A"), 1, 10)
			_badge_overlay.draw_string(GameDB.font_bold, Vector2(badge_r.position.x, badge_r.position.y + 14.5), "贡献 +%d 分" % vp_v, HORIZONTAL_ALIGNMENT_CENTER, 88.0, 11, Color("#FFFFFF"))
		elif tag_s != "":
			GameDB.draw_pill(_badge_overlay, badge_r, Color("#242C3D"), Color("#64748B"), 1, 10)
			_badge_overlay.draw_string(GameDB.font_bold, Vector2(badge_r.position.x, badge_r.position.y + 14.5), tag_s, HORIZONTAL_ALIGNMENT_CENTER, 88.0, 11, Color("#E2E8F0"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _again_rect.has_point(mpos):
			h = "again"
		elif _box_rect.has_point(mpos):
			h = "box"
		else:
			for k in _tab_rects.keys():
				if _tab_rects[k].has_point(mpos):
					h = "tab:" + String(k)
			for fk in _filter_rects.keys():
				if _filter_rects[fk].has_point(mpos):
					h = "flt:" + String(fk)
			for pk in _page_rects.keys():
				if _page_rects[pk].has_point(mpos):
					h = "pg:" + String(pk)
		if h != _hover_id:
			_hover_id = h
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if active_tab == "deck":
				deck_page += 1
				_rebuild_sub_views()
				queue_redraw()
			elif active_tab == "map_logs":
				log_page += 1
				queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if active_tab == "deck":
				deck_page = maxi(0, deck_page - 1)
				_rebuild_sub_views()
				queue_redraw()
			elif active_tab == "map_logs":
				log_page = maxi(0, log_page - 1)
				queue_redraw()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position
		if _again_rect.has_point(mpos):
			Sfx.play_button()
			_clear_sub_views()
			play_again_requested.emit()
			return
		if _box_rect.has_point(mpos):
			Sfx.play_button()
			_clear_sub_views()
			back_to_box_requested.emit()
			return
		for k in _tab_rects.keys():
			if _tab_rects[k].has_point(mpos):
				Sfx.play_button()
				active_tab = String(k)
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


func _draw() -> void:
	var w := size.x
	var h := size.y
	_tab_rects.clear()
	_filter_rects.clear()
	_page_rects.clear()
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()

	var mode := String(match_state.get("mode", "solo"))
	var escaped := bool(match_state.get("escaped", false))
	if mode != "solo" and not scores.is_empty():
		escaped = String(scores[0].get("winner_id", "p1")) == "p1"

	# 1. 全画幅破晓逃出 / 封锁滞留原画主视觉（上移取景构图，让破晓朝阳、远城天际线与飞舞病历完整展现在 y=0..332 天空舞台！）
	draw_rect(Rect2(0, 0, w, h), Color("#0A0D14"), true)
	var art_tex := GameDB.get_endgame_art(escaped)
	if art_tex != null:
		var zoom := 1.16 + 0.015 * sin(_anim_t * 0.35)
		var dw := w * zoom
		var dh := h * zoom
		var dy_focus := -235.0 if escaped else -120.0
		draw_texture_rect(art_tex, Rect2((w - dw) * 0.5, dy_focus, dw, dh), false, Color(1.0, 0.99, 0.96, 1.0))

	if escaped:
		var sun_pt := Vector2(w * 0.52, 232.0)
		draw_circle(sun_pt, 210.0, Color(1.0, 0.93, 0.68, 0.14 + 0.04 * sin(_anim_t * 1.6)))
		draw_circle(sun_pt, 110.0, Color(1.0, 0.97, 0.82, 0.18))
		for bi in range(4):
			var bx := 680.0 + float(bi) * 190.0 + sin(_anim_t * 0.5 + float(bi)) * 16.0
			var beam_pts := PackedVector2Array([
				Vector2(bx, 0.0),
				Vector2(bx + 96.0, 0.0),
				Vector2(bx - 100.0, 340.0),
				Vector2(bx - 210.0, 340.0)
			])
			draw_colored_polygon(beam_pts, Color(1.0, 0.93, 0.70, 0.07))
	else:
		draw_rect(Rect2(0, 0, w, 340.0), Color(0.28, 0.04, 0.09, 0.22), true)

	var mote_col := Color("#FEF08A") if escaped else Color("#FB7185")
	for pt in _particles:
		var pa := float(pt["alpha"]) * (0.60 + 0.40 * sin(_anim_t * 2.1 + float(pt["phase"])))
		draw_circle(Vector2(float(pt["x"]), float(pt["y"])), float(pt["r"]), Color(mote_col.r, mote_col.g, mote_col.b, pa))

	# 仅在 y=290 以下渐暗，让顶部 328px 的破晓朝阳、敞开白门与飞舞病历原画 100% 通透绽放！
	for gi in range(16):
		var u0 := float(gi) / 16.0
		var u1 := float(gi + 1) / 16.0
		var y0 := 288.0 + u0 * (h - 288.0)
		var yh := (u1 - u0) * (h - 288.0) + 1.5
		var ga := lerpf(0.02, 0.66, pow(u0, 0.75))
		draw_rect(Rect2(0.0, y0, w, yh), Color(0.04, 0.06, 0.10, ga), true)

	var p1_role := String(match_state.get("primary_role_id", "R01"))
	var liv := GameDB.get_role_livery(p1_role)
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]

	# 2. 左上轻量化半透明结案铭牌（宽 772px，把中央 x=850..1650 的破晓太阳、城市天际线与飞舞病历完整让出来！）
	var hero_bar := Rect2(76.0, 26.0, 772.0, 174.0)
	GameDB.draw_panel_pod(self, hero_bar, Color(0.06, 0.08, 0.13, 0.66), Color("#F59E0B", 0.82) if escaped else Color("#E11D48", 0.82), 18, 20, 0.36, 1)

	var port_r := Rect2(hero_bar.position.x + 20.0, hero_bar.position.y + 22.0, 128.0, 128.0)
	GameDB.draw_pill(self, port_r, Color("#141923", 0.94), Color("#FBBF24") if escaped else role_acc, 2, 16)
	var port_tex := GameDB.get_role_portrait(p1_role)
	if port_tex != null:
		draw_texture_rect(port_tex, Rect2(port_r.position + Vector2(4, 4), Vector2(120, 120)), false)

	var headline := "冲破白屋封锁 · 逃向破晓" if escaped else "十日时限已至 · 滞留圣心医院"
	if mode != "solo" and not scores.is_empty():
		var win_id := String(scores[0].get("winner_id", ""))
		headline = "终局平手 · 同院共振" if win_id == "tie" else ("终局胜出 · %s" % String(scores[0].get("player_name", "病患")))

	draw_string_outline(GameDB.font_bold, Vector2(hero_bar.position.x + 166.0, hero_bar.position.y + 64.0), headline, HORIZONTAL_ALIGNMENT_LEFT, 584.0, 34, 5, Color(0.04, 0.05, 0.08, 0.85))
	draw_string(GameDB.font_bold, Vector2(hero_bar.position.x + 166.0, hero_bar.position.y + 64.0), headline, HORIZONTAL_ALIGNMENT_LEFT, 584.0, 34, Color("#FEF08A") if escaped else Color("#FDA4AF"))

	var trks: Dictionary = match_state.get("tracks", {})
	var total_pts := int(scores[0].get("total_vp", 0)) if not scores.is_empty() else 0
	var sub_line := "结案第 %d 天  ·  路线 %d/12  ·  权限 %d/7  ·  混乱 %d/9  ·  %d 分" % [
		int(match_state.get("day", 1)),
		int(trks.get("route", 0)),
		int(trks.get("authority", 0)),
		int(trks.get("chaos", 0)),
		total_pts
	]
	draw_string(GameDB.font_bold, Vector2(hero_bar.position.x + 168.0, hero_bar.position.y + 98.0), sub_line, HORIZONTAL_ALIGNMENT_LEFT, 584.0, 16, Color("#F1F5F9"))

	var tabs := [
		{"k": "overview", "l": "本局得分与轨迹"},
		{"k": "deck", "l": "本局构筑陈列"},
		{"k": "map_logs", "l": "最终版图与记录"}
	]
	var tx := hero_bar.position.x + 166.0
	for tb in tabs:
		var tk := String(tb["k"])
		var tl := String(tb["l"])
		var tw_b := 182.0
		var tr := Rect2(tx, hero_bar.position.y + 116.0, tw_b, 38.0)
		_tab_rects[tk] = tr
		var sel := active_tab == tk
		var hov := _hover_id == ("tab:" + tk)
		var t_fill := (Color("#D97706") if escaped else role_prim) if sel else (Color("#283449", 0.92) if hov else Color("#141A24", 0.86))
		var t_bd := Color("#FEF08A") if sel else Color("#64748B", 0.75)
		GameDB.draw_pill(self, tr, t_fill, t_bd, 2 if sel else 1, 12)
		draw_string(GameDB.font_bold, Vector2(tr.position.x, tr.position.y + 25.0), tl, HORIZONTAL_ALIGNMENT_CENTER, tw_b, 14, Color("#FFFFFF") if sel else Color("#E2E8F0"))
		tx += tw_b + 10.0

	# 右上角悬浮金属浮雕评级大印章（S / A / B / C / F）
	if not scores.is_empty():
		var grade := String(scores[0].get("rank", "C"))
		if mode != "solo":
			grade = "WIN" if String(scores[0].get("winner_id", "")) == "p1" else "END"
		elif not escaped:
			grade = "F"
		var seal_center := Vector2(w - 168.0, 112.0)
		var seal_sz := Vector2(148.0, 126.0) * _stamp_scale
		var seal_r := Rect2(seal_center - seal_sz * 0.5, seal_sz)
		var seal_bg := Color("#D97706") if grade == "S" else (Color("#1F7A5C") if (grade == "A" or grade == "WIN") else (Color("#286684") if grade == "B" else (Color("#475569") if grade == "C" else Color("#9F1239"))))
		seal_bg.a = _stamp_alpha
		draw_circle(seal_center, 84.0 * _stamp_scale, Color(seal_bg.r, seal_bg.g, seal_bg.b, 0.34 * _stamp_alpha))
		GameDB.draw_octagon_badge(self, seal_r, seal_bg, Color(1.0, 0.96, 0.78, _stamp_alpha), 3.2)
		GameDB.draw_octagon_badge(self, Rect2(seal_r.position + Vector2(6, 6), seal_r.size - Vector2(12, 12)), seal_bg.darkened(0.14), Color(1.0, 1.0, 1.0, 0.55 * _stamp_alpha), 1.3)
		draw_string(GameDB.font_num, Vector2(seal_r.position.x, seal_center.y + 21.0 * _stamp_scale), grade, HORIZONTAL_ALIGNMENT_CENTER, seal_r.size.x, int(58.0 * _stamp_scale), Color(1, 1, 1, _stamp_alpha))

	# 3. 下半屏通透曜石毛玻璃复盘舱（首页保留 328px 破晓全景门洞，构筑与版图页上展至 y = 216 放大卡牌与地图！）
	var panel_y_off := (1.0 - _entrance_prog) * 28.0
	var box_top := 328.0 if active_tab == "overview" else 216.0
	var box := Rect2(76.0, box_top + panel_y_off, w - 152.0, 990.0 - box_top)
	GameDB.draw_panel_pod(self, box, Color(0.08, 0.10, 0.15, 0.78), Color("#F59E0B", 0.78) if escaped else Color("#BE123C", 0.78), 20, 28, 0.50, 2)

	match active_tab:
		"overview":
			_draw_overview_tab(box, role_prim)
		"deck":
			_draw_deck_showcase_tab(box, role_prim)
		"map_logs":
			_draw_map_and_logs_tab(box, role_prim)

	# 4. 底部悬浮主操作按钮
	var foot_y := 1004.0
	_again_rect = Rect2(w * 0.5 - 236.0, foot_y, 220.0, 54.0)
	_box_rect = Rect2(w * 0.5 + 16.0, foot_y, 220.0, 54.0)

	GameDB.draw_pill(self, _again_rect, Color("#D97706") if _hover_id == "again" else Color("#1F7A5C"), Color("#FEF08A") if _hover_id == "again" else Color("#6EE7B7"), 2, 14)
	draw_string(GameDB.font_bold, Vector2(_again_rect.position.x, _again_rect.position.y + 34.0), "再来一局", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 19, Color("#FFFFFF"))

	GameDB.draw_pill(self, _box_rect, Color("#286684") if _hover_id == "box" else Color("#181E2A", 0.94), Color("#93C5FD") if _hover_id == "box" else Color("#64748B"), 1, 14)
	draw_string(GameDB.font_bold, Vector2(_box_rect.position.x, _box_rect.position.y + 34.0), "返回主菜单", HORIZONTAL_ALIGNMENT_CENTER, 220.0, 19, Color("#F8FAFC"))


# ==================== 分页 ①：本局得分与逐日成长折线图 ====================

func _draw_overview_tab(box: Rect2, role_prim: Color) -> void:
	var left_x := box.position.x + 32.0
	var top_y := box.position.y + 20.0
	var left_w := 768.0

	draw_string(GameDB.font_bold, Vector2(left_x, top_y + 20.0), "终局因果力评分细目", HORIZONTAL_ALIGNMENT_LEFT, 360.0, 19, Color("#F8FAFC"))
	var sy := top_y + 32.0
	var score_rows := mini(2, scores.size())
	for s_idx in range(score_rows):
		var sc: Dictionary = scores[s_idx]
		var card_h := 136.0 if score_rows == 1 else 108.0
		var card_r := Rect2(left_x, sy, left_w, card_h)
		GameDB.draw_panel_pod(self, card_r, Color("#F6F5F0", 0.95), Color("#F59E0B") if s_idx == 0 else Color("#94A3B8"), 14, 10, 0.22, 2 if s_idx == 0 else 1)

		draw_string(GameDB.font_bold, Vector2(left_x + 20.0, sy + 32.0), String(sc.get("player_name", "病患")), HORIZONTAL_ALIGNMENT_LEFT, 240.0, 21, GameDB.COL_INK)
		draw_string(GameDB.font_num, Vector2(card_r.end.x - 196.0, sy + 34.0), "总计 %d 分" % int(sc.get("total_vp", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 176.0, 25, Color("#B45309") if s_idx == 0 else GameDB.COL_TEAL_PRIMARY)

		var pillars := [
			{"l": "实验价值", "v": int(sc.get("exp_vp", 0)), "ic": "expValue", "c": Color("#1E5678")},
			{"l": "点亮房间", "v": int(sc.get("map_vp", 0)), "ic": "route", "c": Color("#059669")},
			{"l": "里程碑", "v": int(sc.get("milestone_vp", 0)), "ic": "karma", "c": Color("#2563EB")},
			{"l": "终局奖项", "v": int(sc.get("award_vp", 0)), "ic": "trust", "c": Color("#D97706")},
			{"l": "构筑牌面", "v": int(sc.get("card_vp", 0)), "ic": "card", "c": Color("#7C3AED")}
		]
		var pw := (left_w - 40.0 - 40.0) / 5.0
		var ph := card_h - 62.0
		for pi in range(pillars.size()):
			var pl: Dictionary = pillars[pi]
			var px := left_x + 20.0 + float(pi) * (pw + 10.0)
			var pr := Rect2(px, sy + 48.0, pw, ph)
			var pcol: Color = pl["c"]
			GameDB.draw_pill(self, pr, Color(pcol.r, pcol.g, pcol.b, 0.10), Color(pcol.r, pcol.g, pcol.b, 0.42), 1, 10)
			var pic := GameDB.get_res_icon(String(pl["ic"]))
			if pic != null:
				draw_texture_rect(pic, Rect2(px + 10.0, sy + 55.0, 20.0, 20.0), false)
			draw_string(GameDB.font_bold, Vector2(px + 34.0, sy + 70.0), String(pl["l"]), HORIZONTAL_ALIGNMENT_LEFT, pw - 36.0, 12, GameDB.COL_TEXT)
			draw_string(GameDB.font_num, Vector2(px, pr.end.y - 11.0), "+%d" % int(pl["v"]), HORIZONTAL_ALIGNMENT_CENTER, pw, 22, pcol)

		sy += card_h + 12.0

	var p1 := _get_p1_dict()
	var stats: Dictionary = (full_engine_state.get("playerStats", {}) as Dictionary).get("p1", {})
	var stat_box := Rect2(left_x, sy, left_w, 194.0)
	GameDB.draw_panel_pod(self, stat_box, Color("#F6F5F0", 0.94), Color("#94A3B8", 0.75), 14, 8, 0.18, 1)
	draw_string(GameDB.font_bold, Vector2(left_x + 20.0, stat_box.position.y + 30.0), "本局行动数据盘点", HORIZONTAL_ALIGNMENT_LEFT, 320.0, 17, GameDB.COL_INK)

	var g_cnt := (p1.get("inPlayGreens", []) as Array).size()
	var b_cnt := (p1.get("inPlayBlues", []) as Array).size()
	var r_cnt := (p1.get("settledEvents", []) as Array).size()
	var stat_cells := [
		{"k": "总执行行动", "v": "%d 次" % int(stats.get("actionsTaken", 0))},
		{"k": "累计消耗体力", "v": "%d 点" % int(stats.get("staminaSpent", 0))},
		{"k": "外出接触人物", "v": "%d 次" % int(stats.get("autonomyVisits", 0))},
		{"k": "建立常驻关系", "v": "%d 处" % int(stats.get("relationsBuilt", 0))},
		{"k": "最终理智 / 羁绊", "v": "%d / %d" % [int(p1.get("sanity", 70)), int(p1.get("bond", 25))]},
		{"k": "已出绿 / 蓝 / 红牌", "v": "%d / %d / %d 张" % [g_cnt, b_cnt, r_cnt]}
	]
	var sc_w := (left_w - 56.0) / 3.0
	var cell_h := 58.0
	for si in range(stat_cells.size()):
		var scell: Dictionary = stat_cells[si]
		var cx := left_x + 20.0 + float(si % 3) * (sc_w + 8.0)
		var cy := stat_box.position.y + 44.0 + float(si / 3) * (cell_h + 10.0)
		var cr := Rect2(cx, cy, sc_w, cell_h)
		GameDB.draw_pill(self, cr, Color("#FFFFFF"), Color("#CBD5E1"), 1, 10)
		draw_string(GameDB.font_sans, Vector2(cx + 16.0, cy + 22.0), String(scell["k"]), HORIZONTAL_ALIGNMENT_LEFT, sc_w - 24.0, 13, GameDB.COL_MUTED)
		draw_string(GameDB.font_bold, Vector2(cx + 16.0, cy + 46.0), String(scell["v"]), HORIZONTAL_ALIGNMENT_LEFT, sc_w - 24.0, 18, GameDB.COL_INK)

	# 左下角新增：【本局荣誉档案：达成里程碑与终局奖项】（消除空洞底板并让得分项一目了然！）
	var ach_y := stat_box.end.y + 12.0
	var ach_h := box.end.y - 22.0 - ach_y
	if ach_h >= 120.0:
		var ach_box := Rect2(left_x, ach_y, left_w, ach_h)
		GameDB.draw_panel_pod(self, ach_box, Color("#F6F5F0", 0.94), Color("#94A3B8", 0.75), 14, 8, 0.18, 1)
		draw_string(GameDB.font_bold, Vector2(left_x + 20.0, ach_y + 30.0), "本局达成里程碑与终局奖项", HORIZONTAL_ALIGNMENT_LEFT, 360.0, 17, GameDB.COL_INK)

		var badges_list: Array[Dictionary] = []
		for ms_it in full_engine_state.get("claimedMilestones", []):
			if typeof(ms_it) == TYPE_DICTIONARY and String(ms_it.get("playerId", "")) == "p1":
				var mdef: Dictionary = GameDB.milestones_by_id.get(String(ms_it.get("milestoneId", "")), {})
				badges_list.append({"kind": "里程碑", "name": String(mdef.get("name", "里程碑")), "vp": int(mdef.get("vp", 4)), "col": Color("#2563EB")})
		for aw_it in full_engine_state.get("fundedAwards", []):
			if typeof(aw_it) == TYPE_DICTIONARY:
				var adef: Dictionary = GameDB.awards_by_id.get(String(aw_it.get("awardId", "")), {})
				badges_list.append({"kind": "终局奖项", "name": String(adef.get("name", "奖项")), "vp": int(adef.get("firstVp", 4)), "col": Color("#D97706")})

		if badges_list.is_empty():
			draw_string(GameDB.font_sans, Vector2(left_x + 20.0, ach_box.get_center().y + 14.0), "本局尚未宣告里程碑或资助终局奖项", HORIZONTAL_ALIGNMENT_LEFT, left_w - 40.0, 14, GameDB.COL_MUTED)
		else:
			var bw := (left_w - 56.0) / 3.0
			var bh := clampf((ach_h - 58.0) * 0.5 - 5.0, 44.0, 56.0)
			for bi in range(mini(6, badges_list.size())):
				var b_it: Dictionary = badges_list[bi]
				var bx := left_x + 20.0 + float(bi % 3) * (bw + 8.0)
				var by := ach_y + 44.0 + float(bi / 3) * (bh + 10.0)
				var br := Rect2(bx, by, bw, bh)
				var bcol: Color = b_it["col"]
				GameDB.draw_pill(self, br, Color("#FFFFFF"), Color(bcol.r, bcol.g, bcol.b, 0.55), 1, 10)
				var k_pill := Rect2(bx + 10.0, by + 8.0, 58.0, 18.0)
				GameDB.draw_pill(self, k_pill, Color(bcol.r, bcol.g, bcol.b, 0.14), Color(bcol.r, bcol.g, bcol.b, 0.45), 1, 6)
				draw_string(GameDB.font_bold, Vector2(k_pill.position.x, k_pill.position.y + 13.0), String(b_it["kind"]), HORIZONTAL_ALIGNMENT_CENTER, 58.0, 10, bcol)
				draw_string(GameDB.font_num, Vector2(br.end.x - 54.0, by + 22.0), "+%d" % int(b_it["vp"]), HORIZONTAL_ALIGNMENT_RIGHT, 44.0, 16, bcol)
				draw_string(GameDB.font_bold, Vector2(bx + 12.0, by + bh - 10.0), String(b_it["name"]), HORIZONTAL_ALIGNMENT_LEFT, bw - 22.0, 15, GameDB.COL_INK)

	var right_x := left_x + left_w + 28.0
	var right_w := box.end.x - right_x - 32.0
	var chart_box := Rect2(right_x, top_y + 32.0, right_w, 292.0)
	draw_string(GameDB.font_bold, Vector2(right_x, top_y + 20.0), "十日成长曲线回顾", HORIZONTAL_ALIGNMENT_LEFT, 280.0, 19, Color("#F8FAFC"))
	GameDB.draw_panel_pod(self, chart_box, Color("#121620", 0.94), Color("#475569"), 14, 10, 0.28, 1)

	var legends := [
		{"l": "总因果力", "c": Color("#FBBF24")},
		{"l": "理智", "c": Color("#2DD4BF")},
		{"l": "羁绊", "c": Color("#F472B6")}
	]
	for li in range(legends.size()):
		var lx := chart_box.end.x - 280.0 + float(li) * 92.0
		var ly := chart_box.position.y + 18.0
		draw_circle(Vector2(lx, ly + 6.0), 5.0, legends[li]["c"] as Color)
		draw_string(GameDB.font_bold, Vector2(lx + 10.0, ly + 11.0), String(legends[li]["l"]), HORIZONTAL_ALIGNMENT_LEFT, 74.0, 12, Color("#E2E8F0"))

	_draw_daily_growth_chart(Rect2(chart_box.position.x + 48.0, chart_box.position.y + 44.0, chart_box.size.x - 72.0, chart_box.size.y - 76.0))

	var mom_y := chart_box.end.y + 14.0
	var mom_h := box.end.y - 22.0 - mom_y
	var mom_box := Rect2(right_x, mom_y, right_w, maxf(160.0, mom_h))
	GameDB.draw_panel_pod(self, mom_box, Color("#F6F5F0", 0.94), Color("#94A3B8", 0.75), 14, 8, 0.18, 1)
	draw_string(GameDB.font_bold, Vector2(right_x + 20.0, mom_y + 30.0), "本局关键时刻", HORIZONTAL_ALIGNMENT_LEFT, 260.0, 17, GameDB.COL_INK)

	var moments: Array = (full_engine_state.get("keyMoments", []) as Array).duplicate()
	if moments.is_empty():
		var logs_fb: Array = full_engine_state.get("logs", [])
		for li2 in range(mini(5, logs_fb.size())):
			moments.append({"day": int(match_state.get("day", 1)), "text": String(logs_fb[logs_fb.size() - 1 - li2])})

	var my := mom_y + 44.0
	var max_m := mini(5, moments.size())
	for mi in range(max_m):
		var m_item = moments[moments.size() - max_m + mi]
		var m_txt := String(m_item) if typeof(m_item) != TYPE_DICTIONARY else ("第 %d 天  ·  %s" % [int(m_item.get("day", 1)), String(m_item.get("text", ""))])
		var mrow := Rect2(right_x + 18.0, my, right_w - 36.0, 36.0)
		GameDB.draw_pill(self, mrow, Color("#FFFFFF") if mi % 2 == 0 else Color("#EEF2F7"), Color("#CBD5E1"), 1, 8)
		draw_circle(Vector2(mrow.position.x + 13.0, mrow.get_center().y), 4.2, role_prim)
		draw_string(GameDB.font_sans, Vector2(mrow.position.x + 26.0, mrow.position.y + 23.5), m_txt, HORIZONTAL_ALIGNMENT_LEFT, mrow.size.x - 34.0, 13, GameDB.COL_INK)
		my += 40.0


func _draw_daily_growth_chart(plot_r: Rect2) -> void:
	var snaps: Array = full_engine_state.get("dailySnapshots", [])
	var pts_karma: Array[float] = []
	var pts_san: Array[float] = []
	var pts_bond: Array[float] = []
	var x_labels: Array[String] = []
	var last_snap_day := -1

	for raw_s in snaps:
		if typeof(raw_s) == TYPE_DICTIONARY:
			var pmap: Dictionary = raw_s.get("players", {})
			var p1s: Dictionary = pmap.get("p1", {})
			if not p1s.is_empty():
				last_snap_day = int(raw_s.get("day", pts_karma.size() + 1))
				pts_karma.append(float(p1s.get("karma", 20)))
				pts_san.append(float(p1s.get("sanity", 70)))
				pts_bond.append(float(p1s.get("bond", 25)))
				x_labels.append("D%d" % last_snap_day)

	var p1_now := _get_p1_dict()
	var final_vp := int(scores[0].get("total_vp", 20)) if not scores.is_empty() else 20
	var cur_day := int(match_state.get("day", 1))
	if pts_karma.is_empty():
		pts_karma = [20.0, float(final_vp)]
		pts_san = [70.0, float(p1_now.get("sanity", 70))]
		pts_bond = [25.0, float(p1_now.get("bond", 25))]
		x_labels = ["D1", "终局"]
	elif last_snap_day == cur_day:
		pts_karma[pts_karma.size() - 1] = float(final_vp)
		pts_san[pts_san.size() - 1] = float(p1_now.get("sanity", 70))
		pts_bond[pts_bond.size() - 1] = float(p1_now.get("bond", 25))
		x_labels[x_labels.size() - 1] = "终局"
	else:
		pts_karma.append(float(final_vp))
		pts_san.append(float(p1_now.get("sanity", 70)))
		pts_bond.append(float(p1_now.get("bond", 25)))
		x_labels.append("终局")

	var max_y_val := 110.0
	for kv in pts_karma:
		max_y_val = maxf(max_y_val, kv + 8.0)

	for gi in range(5):
		var ratio_g := float(gi) / 4.0
		var gy := plot_r.end.y - ratio_g * plot_r.size.y
		draw_line(Vector2(plot_r.position.x, gy), Vector2(plot_r.end.x, gy), Color("#334155", 0.55), 1.0)
		var y_num := int(round(ratio_g * max_y_val))
		draw_string(GameDB.font_num, Vector2(plot_r.position.x - 40.0, gy + 4.0), str(y_num), HORIZONTAL_ALIGNMENT_RIGHT, 34.0, 11, Color("#94A3B8"))

	var count := pts_karma.size()
	var series := [
		{"arr": pts_san, "col": Color("#2DD4BF"), "w": 2.3},
		{"arr": pts_bond, "col": Color("#F472B6"), "w": 2.3},
		{"arr": pts_karma, "col": Color("#FBBF24"), "w": 3.2}
	]
	for ser in series:
		var vals: Array = ser["arr"]
		var scol: Color = ser["col"]
		var poly := PackedVector2Array()
		for i in range(count):
			var u := float(i) / float(maxi(1, count - 1))
			var px := plot_r.position.x + u * plot_r.size.x
			var py := plot_r.end.y - clampf(float(vals[i]) / max_y_val, 0.0, 1.0) * plot_r.size.y
			poly.append(Vector2(px, py))
		if poly.size() >= 2:
			draw_polyline(poly, scol, float(ser["w"]), true)
		for pt in poly:
			draw_circle(pt, 4.0, scol)
			draw_circle(pt, 1.7, Color("#121620"))

	var stride := maxi(1, int(ceil(float(count) / 9.0)))
	for xi in range(0, count, stride):
		var ux := float(xi) / float(maxi(1, count - 1))
		var lx := plot_r.position.x + ux * plot_r.size.x
		draw_string(GameDB.font_num, Vector2(lx - 20.0, plot_r.end.y + 19.0), x_labels[xi], HORIZONTAL_ALIGNMENT_CENTER, 40.0, 11, Color("#CBD5E1"))
	if (count - 1) % stride != 0 and count >= 2:
		draw_string(GameDB.font_num, Vector2(plot_r.end.x - 20.0, plot_r.end.y + 19.0), x_labels[count - 1], HORIZONTAL_ALIGNMENT_CENTER, 40.0, 11, Color("#FDE68A"))


# ==================== 分页 ②：本局构筑实体卡牌全陈列 ====================

func _draw_deck_showcase_tab(box: Rect2, role_prim: Color) -> void:
	var p1 := _get_p1_dict()
	var rt_cnt := (p1.get("roleIds", []) as Array).size() + (p1.get("talentIds", []) as Array).size()
	var b_cnt := (p1.get("inPlayBlues", []) as Array).size()
	var g_cnt := (p1.get("inPlayGreens", []) as Array).size()
	var r_cnt := (p1.get("settledEvents", []) as Array).size()
	var all_cnt := rt_cnt + b_cnt + g_cnt + r_cnt

	var filters := [
		{"k": "all", "l": "全部构筑 %d" % all_cnt},
		{"k": "role_talent", "l": "身份与特质 %d" % rt_cnt},
		{"k": "blue", "l": "常驻蓝牌 %d" % b_cnt},
		{"k": "green", "l": "已打绿牌 %d" % g_cnt},
		{"k": "red", "l": "个人红牌 %d" % r_cnt}
	]
	var fx := box.position.x + 36.0
	var fy := box.position.y + 18.0
	for f in filters:
		var fk := String(f["k"])
		var fl := String(f["l"])
		var fw := GameDB.font_bold.get_string_size(fl, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x + 32.0
		var fr := Rect2(fx, fy, fw, 36.0)
		_filter_rects[fk] = fr
		var sel := deck_filter == fk
		GameDB.draw_pill(self, fr, role_prim if sel else Color("#1D2432", 0.90), Color("#FEF08A") if sel else Color("#475569"), 2 if sel else 1, 18)
		draw_string(GameDB.font_bold, Vector2(fx, fy + 24.0), fl, HORIZONTAL_ALIGNMENT_CENTER, fw, 14, Color("#FFFFFF") if sel else Color("#E2E8F0"))
		fx += fw + 10.0

	var items := _collect_deck_items()
	if items.is_empty():
		draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), "该分类下暂无构筑卡牌", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 17, Color("#CBD5E1"))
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


# ==================== 分页 ③：最终三环版图与完整行动记录 ====================

func _draw_map_and_logs_tab(box: Rect2, _role_prim: Color) -> void:
	draw_string(GameDB.font_bold, Vector2(108.0, 272.0), "终局圣心医院三环版图快照", HORIZONTAL_ALIGNMENT_LEFT, 360.0, 19, Color("#F8FAFC"))

	var log_x := 916.0
	var log_w := box.end.x - log_x - 32.0
	var log_box := Rect2(log_x, 290.0, log_w, 650.0)
	draw_string(GameDB.font_bold, Vector2(log_x, 272.0), "完整对局行动日志", HORIZONTAL_ALIGNMENT_LEFT, 320.0, 19, Color("#F8FAFC"))
	GameDB.draw_panel_pod(self, log_box, Color("#F6F5F0", 0.95), Color("#94A3B8"), 14, 10, 0.22, 1)

	var logs: Array = full_engine_state.get("logs", [])
	if logs.is_empty():
		draw_string(GameDB.font_sans, Vector2(log_box.position.x, log_box.get_center().y), "本局暂无日志记录", HORIZONTAL_ALIGNMENT_CENTER, log_box.size.x, 15, GameDB.COL_MUTED)
		return

	var per_p := 14
	var total_lp := maxi(1, int(ceil(float(logs.size()) / float(per_p))))
	log_page = clampi(log_page, 0, total_lp - 1)
	var start_l := log_page * per_p
	var end_l := mini(logs.size(), start_l + per_p)

	var ly := log_box.position.y + 16.0
	for idx in range(start_l, end_l):
		var raw_l = logs[logs.size() - 1 - idx]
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
		GameDB.draw_pill(self, prev_r, GameDB.COL_SLATE_MID if log_page > 0 else Color("#CBD5E1"), Color(0, 0, 0, 0), 0, 8)
		draw_string(GameDB.font_bold, Vector2(prev_r.position.x, prev_r.position.y + 20.0), "上一页", HORIZONTAL_ALIGNMENT_CENTER, 88.0, 12, Color("#FFFFFF"))
		draw_string(GameDB.font_num, Vector2(log_box.get_center().x - 44.0, py + 21.0), "%d / %d" % [log_page + 1, total_lp], HORIZONTAL_ALIGNMENT_CENTER, 88.0, 14, Color("#181B20"))
		GameDB.draw_pill(self, next_r, GameDB.COL_SLATE_MID if log_page < total_lp - 1 else Color("#CBD5E1"), Color(0, 0, 0, 0), 0, 8)
		draw_string(GameDB.font_bold, Vector2(next_r.position.x, next_r.position.y + 20.0), "下一页", HORIZONTAL_ALIGNMENT_CENTER, 88.0, 12, Color("#FFFFFF"))
