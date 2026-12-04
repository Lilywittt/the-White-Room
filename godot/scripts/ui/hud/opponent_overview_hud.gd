class_name OpponentOverviewHud
extends RefCounted

## 《白屋 · 逃离圣心医院》双人模式精简对手胶囊、对手牌面抽屉与瞬态播报条
## 1. OpponentOverviewPod（左下 344×116）：L1 仅展示头像、因果力总值、体力、手牌数与三叠已出牌，悬停弹出 L2 完整属性详情，点击展开 L3 牌面抽屉
## 2. OpponentTableauDrawer（中央偏上 1180×624）：大尺寸陈列对手角色、天赋与打出的牌
## 3. ActionFeedPod（轻量化瞬态单行播报条）：彻底释放右下角桌面留白，仅在对手新行动发生时短暂浮现 2.4 秒后自动隐去


class OpponentOverviewPod extends Control:
	signal inspect_tableau_requested()

	const COL_OPP_MAIN := Color("#EA580C")
	const COL_OPP_BRIGHT := Color("#FB923C")
	const COL_OPP_DARK := Color("#7C2D12")
	const COL_GOLD_GLOW := Color("#FBBF24")

	var opp_data: Dictionary = {}
	var score_info: Dictionary = {}
	var is_opp_turn: bool = false
	var is_first_player: bool = false
	var action_hints: Dictionary = {}

	var _res_rects: Dictionary = {}
	var _vital_rects: Dictionary = {}
	var _tableau_dock_rect: Rect2 = Rect2()
	var _slot_pop: Dictionary = {}
	var _pulse_t: float = 0.0
	var _hovered: bool = false
	var _hover_amt: float = 0.0
	var _detail_overlay: Control = null

	func _init() -> void:
		custom_minimum_size = Vector2(344.0, 116.0)
		size = Vector2(344.0, 116.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false

	func _ready() -> void:
		_detail_overlay = Control.new()
		_detail_overlay.name = "OpponentHoverDetail"
		_detail_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail_overlay.z_index = 240
		_detail_overlay.draw.connect(_draw_hover_detail)
		add_child(_detail_overlay)
		set_process(true)
		queue_redraw()

	func update_opponent(
		p_opp_data: Dictionary,
		p_score_info: Variant = {},
		p_is_opp_turn: bool = false,
		p_is_first_player: bool = false,
		p_hints: Dictionary = {}
	) -> void:
		var resolved_score: Dictionary = p_score_info if typeof(p_score_info) == TYPE_DICTIONARY else {}
		if p_opp_data.has("player") and typeof(p_opp_data["player"]) == TYPE_DICTIONARY:
			opp_data = p_opp_data["player"]
			score_info = p_opp_data.get("score", resolved_score)
			is_opp_turn = bool(p_opp_data.get("is_turn", p_is_opp_turn))
			is_first_player = bool(p_opp_data.get("is_first_player", p_is_first_player))
			action_hints = p_opp_data.get("hints", p_hints)
		else:
			opp_data = p_opp_data
			score_info = resolved_score
			is_opp_turn = p_is_opp_turn
			is_first_player = p_is_first_player if p_is_first_player else bool(p_opp_data.get("isFirstPlayer", false))
			action_hints = p_hints
		custom_minimum_size = Vector2(344.0, 116.0)
		size = Vector2(344.0, 116.0)
		queue_redraw()
		if _detail_overlay != null:
			_detail_overlay.queue_redraw()

	func sync_opponent(
		p_opp_data: Dictionary,
		p_score_info: Variant = {},
		p_is_opp_turn: bool = false,
		p_is_first_player: bool = false,
		p_hints: Dictionary = {}
	) -> void:
		update_opponent(p_opp_data, p_score_info, p_is_opp_turn, p_is_first_player, p_hints)

	func pop_slot(res_key: String) -> void:
		_slot_pop[res_key] = 1.0
		queue_redraw()

	func get_res_slot_global_pos(res_key: String) -> Vector2:
		if _res_rects.has(res_key):
			var r: Rect2 = _res_rects[res_key]
			return global_position + r.get_center()
		return global_position + Vector2(68.0, 86.0)

	func get_vital_slot_global_pos(vital_key: String) -> Vector2:
		if _vital_rects.has(vital_key):
			var r: Rect2 = _vital_rects[vital_key]
			return global_position + r.get_center()
		return global_position + Vector2(size.x - 52.0, 30.0)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse_t += delta
		var dirty := is_opp_turn
		var target_h := 1.0 if _hovered else 0.0
		if absf(_hover_amt - target_h) > 0.005:
			_hover_amt = lerpf(_hover_amt, target_h, minf(1.0, delta * 14.0))
			dirty = true
		for k in _slot_pop.keys():
			var nv := float(_slot_pop[k]) - delta * 4.2
			if nv <= 0.0:
				_slot_pop.erase(k)
			else:
				_slot_pop[k] = nv
			dirty = true
		if dirty:
			queue_redraw()
			if _detail_overlay != null:
				_detail_overlay.queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_hovered = false
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()
			if _detail_overlay != null:
				_detail_overlay.queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var inside := Rect2(Vector2.ZERO, size).has_point(event.position)
			if inside != _hovered:
				_hovered = inside
				if inside:
					Sfx.play_card_hover(0.04)
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if inside else Control.CURSOR_ARROW
				queue_redraw()
				if _detail_overlay != null:
					_detail_overlay.queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			Sfx.play_button()
			inspect_tableau_requested.emit()
			accept_event()

	func _compute_opp_tags() -> Array[Dictionary]:
		var counts: Dictionary = {}
		if action_hints.has("tag_counts") and typeof(action_hints["tag_counts"]) == TYPE_DICTIONARY:
			counts = action_hints["tag_counts"]
		elif opp_data.has("tagCounts") and typeof(opp_data["tagCounts"]) == TYPE_DICTIONARY:
			counts = opp_data["tagCounts"]
		else:
			for rid in opp_data.get("roleIds", []):
				var rdef: Dictionary = GameDB.roles_by_id.get(String(rid), {})
				for tg in rdef.get("tags", []):
					counts[String(tg)] = int(counts.get(String(tg), 0)) + 1
			for tid in opp_data.get("talentIds", []):
				var tdef: Dictionary = GameDB.talents_by_id.get(String(tid), {})
				for tg2 in tdef.get("tags", []):
					counts[String(tg2)] = int(counts.get(String(tg2), 0)) + 1
			for gid in opp_data.get("inPlayGreens", []):
				var gdef: Dictionary = GameDB.cards_by_id.get(String(gid), {})
				for tg3 in gdef.get("tags", []):
					counts[String(tg3)] = int(counts.get(String(tg3), 0)) + 1
			for bid in opp_data.get("inPlayBlues", []):
				var bdef: Dictionary = GameDB.cards_by_id.get(String(bid), {})
				for tg4 in bdef.get("tags", []):
					counts[String(tg4)] = int(counts.get(String(tg4), 0)) + 1
			for btg in opp_data.get("bonusTags", []):
				counts[String(btg)] = int(counts.get(String(btg), 0)) + 1
		var out: Array[Dictionary] = []
		for tkey in GameDB.TAG_ORDER:
			var c := int(counts.get(tkey, 0))
			if c > 0:
				out.append({"tag": tkey, "count": c})
		return out

	func _draw_diamond_badge(center: Vector2, rad: float, fill: Color, stroke: Color, sw: float = 1.8) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0.0, -rad),
			center + Vector2(rad, 0.0),
			center + Vector2(0.0, rad),
			center + Vector2(-rad, 0.0)
		])
		draw_colored_polygon(pts, fill)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), stroke, sw, true)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		_res_rects.clear()
		_vital_rects.clear()

		var role_ids: Array = opp_data.get("roleIds", [])
		var raw_rid: Variant = role_ids[0] if not role_ids.is_empty() else opp_data.get("roleId", "R02")
		var prim_rid := String(raw_rid) if raw_rid != null and not String(raw_rid).is_empty() else "R02"
		var passed := bool(opp_data.get("passedToday", false))
		var active_now := is_opp_turn and not passed
		var pulse := 0.5 + 0.5 * sin(_pulse_t * 4.8)

		if active_now or _hover_amt > 0.05:
			var glow_c := COL_OPP_BRIGHT if active_now else COL_GOLD_GLOW
			var glow_a := (0.18 + 0.16 * pulse) if active_now else (0.20 * _hover_amt)
			GameDB.draw_pill(self, Rect2(-3.0, -3.0, w + 6.0, h + 6.0), Color(glow_c.r, glow_c.g, glow_c.b, glow_a), Color(0, 0, 0, 0), 0, 18)

		var pod_bg := Color("#191D26") if not passed else Color("#161A22")
		var pod_bd := COL_OPP_BRIGHT if active_now else (COL_GOLD_GLOW if _hover_amt > 0.2 else (Color("#475569") if passed else COL_OPP_MAIN))
		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), pod_bg, pod_bd, 16, 14, 0.28, 2 if (active_now or _hover_amt > 0.2) else 1)

		# 左侧 5px 朱红橙阵营色条
		var bar_col := COL_OPP_BRIGHT.lerp(COL_OPP_MAIN, 0.4 + 0.4 * pulse) if active_now else (Color("#64748B") if passed else COL_OPP_MAIN)
		GameDB.draw_pill(self, Rect2(1.5, 9.0, 5.5, h - 18.0), bar_col, Color(0, 0, 0, 0), 0, 3)

		# 1. 上半行（0..60px）：大头像 + 名字 + 因果力大数字胶囊
		var port_r := Rect2(14.0, 9.0, 46.0, 46.0)
		GameDB.draw_pill(self, port_r, Color("#10131A"), COL_OPP_BRIGHT if active_now else COL_OPP_MAIN, 2, 10)
		var port_tex := GameDB.get_role_portrait(prim_rid)
		if port_tex != null:
			draw_texture_rect(port_tex, Rect2(port_r.position + Vector2(2, 2), Vector2(42, 42)), false, Color(0.75, 0.78, 0.82, 0.85) if passed else Color.WHITE)
		_draw_diamond_badge(port_r.end - Vector2(4.0, 4.0), 7.5, COL_OPP_MAIN, Color("#FFFFFF"), 1.8)

		var p_name := String(opp_data.get("name", "对手"))
		var opp_liv := GameDB.get_role_livery(prim_rid)
		var r_short := String(opp_liv.get("title", "病患"))

		var name_x := 68.0
		if is_first_player:
			var fp_ic := GameDB.get_res_icon("firstPlayer")
			if fp_ic != null:
				draw_texture_rect(fp_ic, Rect2(name_x, 11.0, 18.0, 18.0), false)
				name_x += 21.0
		draw_string(GameDB.font_bold, Vector2(name_x, 28.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, 102.0, 17, Color("#FFFFFF") if not passed else Color("#CBD5E1"))
		var status_sub := (r_short + " · 休息") if passed else (r_short + (" · 行动中" if active_now else ""))
		draw_string(GameDB.font_bold, Vector2(68.0, 49.0), status_sub, HORIZONTAL_ALIGNMENT_LEFT, 114.0, 12, COL_OPP_BRIGHT if not passed else Color("#94A3B8"))

		# 理智与羁绊紧凑对偶展示（方便直接对比里程碑与奖项）
		var san_opp := int(opp_data.get("sanity", 60))
		var bond_opp := int(opp_data.get("bond", 25))
		var san_ic_o := GameDB.get_res_icon("sanity")
		if san_ic_o != null:
			draw_texture_rect(san_ic_o, Rect2(182.0, 11.0, 16.0, 16.0), false)
		draw_string(GameDB.font_num, Vector2(200.0, 24.5), str(san_opp), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#5EEAD4"))
		var bond_ic_o := GameDB.get_res_icon("bond")
		if bond_ic_o != null:
			draw_texture_rect(bond_ic_o, Rect2(182.0, 33.0, 16.0, 16.0), false)
		draw_string(GameDB.font_num, Vector2(200.0, 46.5), str(bond_opp), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#F9A8D4"))

		var total_vp := int(score_info.get("total_vp", score_info.get("totalVp", opp_data.get("expValue", 20))))
		var vp_pill := Rect2(w - 98.0, 11.0, 86.0, 40.0)
		_vital_rects["expValue"] = vp_pill
		_vital_rects["sanity"] = vp_pill
		_vital_rects["bond"] = vp_pill
		GameDB.draw_pill(self, vp_pill, Color("#2A1D17") if active_now else Color("#11151E"), COL_GOLD_GLOW if (active_now or _hover_amt > 0.2) else Color("#475569"), 1, 11)
		var karma_ic := GameDB.get_res_icon("karma")
		if karma_ic != null:
			draw_texture_rect(karma_ic, Rect2(vp_pill.position.x + 8.0, vp_pill.position.y + 9.0, 22.0, 22.0), false)
		var vp_s := str(total_vp)
		var vp_fs := 17 if total_vp >= 100 else 20
		var vp_sw := GameDB.font_num.get_string_size(vp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, vp_fs).x
		var vp_left := vp_pill.position.x + 31.0
		var vp_avail := maxf(vp_sw, vp_pill.end.x - 4.0 - vp_left)
		draw_string(GameDB.font_num, Vector2(vp_left + (vp_avail - vp_sw) * 0.5, vp_pill.position.y + (26.8 if total_vp >= 100 else 28.0)), vp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, vp_fs, Color("#FDE047"))

		draw_line(Vector2(14.0, 61.0), Vector2(w - 14.0, 61.0), Color("#2B3445"), 1.0)

		# 2. 下半行（64..110px）：L1 关键三要素（体力 · 手牌数 · 绿/蓝/红三牌叠）
		var res_map: Dictionary = opp_data.get("resources", {})
		var sta_val := int(res_map.get("stamina", 0))
		var hand_cnt := int(opp_data.get("handCount", (opp_data.get("hand", []) as Array).size()))

		var sta_r := Rect2(14.0, 67.0, 78.0, 40.0)
		_res_rects["stamina"] = sta_r
		GameDB.draw_pill(self, sta_r, Color("#12161F"), Color("#D97706", 0.65), 1, 9)
		var sta_ic := GameDB.get_res_icon("stamina")
		if sta_ic != null:
			draw_texture_rect(sta_ic, Rect2(sta_r.position.x + 7.0, sta_r.position.y + 9.0, 22.0, 22.0), false)
		var sta_s := str(sta_val)
		var sta_fs := 15 if sta_val >= 100 else 19
		var sta_sw := GameDB.font_num.get_string_size(sta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, sta_fs).x
		var sta_left := sta_r.position.x + 30.0
		var sta_avail := maxf(sta_sw, sta_r.end.x - 4.0 - sta_left)
		draw_string(GameDB.font_num, Vector2(sta_left + (sta_avail - sta_sw) * 0.5, sta_r.position.y + (26.2 if sta_val >= 100 else 27.5)), sta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, sta_fs, Color("#FDE68A"))

		var hand_r := Rect2(98.0, 67.0, 68.0, 40.0)
		GameDB.draw_pill(self, hand_r, Color("#12161F"), Color("#475569"), 1, 9)
		var card_ic := GameDB.get_res_icon("card")
		if card_ic != null:
			draw_texture_rect(card_ic, Rect2(hand_r.position.x + 7.0, hand_r.position.y + 9.0, 22.0, 22.0), false)
		var hc_s := str(hand_cnt)
		var hc_fs := 16 if hand_cnt >= 10 else 19
		var hc_sw := GameDB.font_num.get_string_size(hc_s, HORIZONTAL_ALIGNMENT_LEFT, -1, hc_fs).x
		var hc_left := hand_r.position.x + 29.5
		var hc_avail := maxf(hc_sw, hand_r.end.x - 4.0 - hc_left)
		draw_string(GameDB.font_num, Vector2(hc_left + (hc_avail - hc_sw) * 0.5, hand_r.position.y + (26.5 if hand_cnt >= 10 else 27.5)), hc_s, HORIZONTAL_ALIGNMENT_LEFT, -1, hc_fs, Color("#F8FAFC"))

		# 右侧绿/蓝/红三色微缩牌叠（点击打开对手牌面抽屉）
		_tableau_dock_rect = Rect2(172.0, 67.0, w - 184.0, 40.0)
		GameDB.draw_pill(self, _tableau_dock_rect, Color("#12161F"), COL_GOLD_GLOW if _hover_amt > 0.2 else Color("#3B475C"), 1, 9)

		var g_cnt := (opp_data.get("inPlayGreens", []) as Array).size()
		var b_cnt := (opp_data.get("inPlayBlues", []) as Array).size()
		var r_cnt := (opp_data.get("settledEvents", []) as Array).size()
		var mini_pills := [
			{"cnt": g_cnt, "bg": Color("#064E3B"), "bd": Color("#34D399"), "fg": Color("#A7F3D0")},
			{"cnt": b_cnt, "bg": Color("#1E3A5F"), "bd": Color("#60A5FA"), "fg": Color("#BFDBFE")},
			{"cnt": r_cnt, "bg": Color("#881337"), "bd": Color("#FDA4AF"), "fg": Color("#FECDD3")}
		]
		var mx := _tableau_dock_rect.position.x + 7.0
		var mw := (_tableau_dock_rect.size.x - 22.0) / 3.0
		for mp in mini_pills:
			var mrect := Rect2(mx, _tableau_dock_rect.position.y + 6.0 - _hover_amt * 2.0, mw, 28.0)
			GameDB.draw_pill(self, mrect, mp["bg"] as Color, mp["bd"] as Color, 1, 7)
			var mp_s := str(int(mp["cnt"]))
			var mp_sw := GameDB.font_num.get_string_size(mp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(GameDB.font_num, Vector2(mrect.position.x + (mw - mp_sw) * 0.5, mrect.position.y + 20.0), mp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, mp["fg"] as Color)
			mx += mw + 4.0

		if _detail_overlay != null:
			_detail_overlay.queue_redraw()

	func _draw_hover_detail() -> void:
		if not _hovered or _detail_overlay == null or opp_data.is_empty():
			return
		var bw := 356.0
		var bh := 256.0
		var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1920.0, 1080.0)
		if vp_sz.x < 100.0:
			vp_sz = Vector2(1920.0, 1080.0)
		var gx := global_position.x + size.x + 14.0
		var gy := clampf(global_position.y + size.y - bh, 76.0, vp_sz.y - bh - 16.0)
		var r := Rect2(Vector2(gx, gy) - global_position, Vector2(bw, bh))

		GameDB.draw_panel_pod(_detail_overlay, r, Color("#12161F", 0.98), COL_OPP_BRIGHT, 14, 20, 0.50, 2)

		var p_name := String(opp_data.get("name", "对手"))
		var exp_v := int(opp_data.get("expValue", 20))
		var san_v := int(opp_data.get("sanity", 60))
		var bond_v := int(opp_data.get("bond", 25))
		_detail_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 16.0, r.position.y + 29.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, bw - 132.0, 16, Color("#F8FAFC"))
		var view_pill := Rect2(r.end.x - 104.0, r.position.y + 9.0, 90.0, 24.0)
		GameDB.draw_pill(_detail_overlay, view_pill, Color("#2A1D17"), COL_OPP_BRIGHT, 1, 12)
		_detail_overlay.draw_string(GameDB.font_bold, Vector2(view_pill.position.x, view_pill.position.y + 16.8), "查看牌面 ▸", HORIZONTAL_ALIGNMENT_CENTER, view_pill.size.x, 12, Color("#FED7AA"))
		_detail_overlay.draw_line(Vector2(r.position.x + 14.0, r.position.y + 40.0), Vector2(r.end.x - 14.0, r.position.y + 40.0), Color("#2D384B"), 1.0)

		_detail_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 16.0, r.position.y + 66.0), "实验价值 %d   ·   理智 %d/100   ·   羁绊 %d/100" % [exp_v, san_v, bond_v], HORIZONTAL_ALIGNMENT_LEFT, bw - 32.0, 14, Color("#F1F5F9"))

		# 六项资源与纯粹属性点（严格纯属性点，绝不把实验价值混入体质！）
		var res_map: Dictionary = opp_data.get("resources", {})
		var attr_map: Dictionary = opp_data.get("attributes", {})
		var cw := (bw - 40.0) / 3.0
		var cy0 := r.position.y + 80.0
		for idx in range(6):
			var rkey: String = GameDB.RES_ORDER[idx]
			var akey: String = GameDB.ATTR_ORDER[idx]
			var rval := int(res_map.get(rkey, 0))
			var aval := int(attr_map.get(akey, 0))
			var col_i := idx % 3
			var row_i := idx / 3
			var cell := Rect2(r.position.x + 16.0 + float(col_i) * (cw + 4.0), cy0 + float(row_i) * 58.0, cw, 52.0)
			GameDB.draw_pill(_detail_overlay, cell, Color("#1A202D"), Color("#334155"), 1, 8)
			var ric := GameDB.get_res_icon(rkey)
			if ric != null:
				_detail_overlay.draw_texture_rect(ric, Rect2(cell.position.x + 6.0, cell.position.y + 6.0, 20.0, 20.0), false)
			var rv_s := str(rval)
			var rv_sw := GameDB.font_num.get_string_size(rv_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			_detail_overlay.draw_string(GameDB.font_num, Vector2(cell.end.x - 6.0 - rv_sw, cell.position.y + 22.0), rv_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#FFFFFF"))
			var sign_a := ("+%d" % aval) if aval >= 0 else str(aval)
			_detail_overlay.draw_string(GameDB.font_bold, Vector2(cell.position.x + 6.0, cell.position.y + 44.0), "%s %s" % [GameDB.attr_label(akey), sign_a], HORIZONTAL_ALIGNMENT_LEFT, cw - 12.0, 12, Color("#93C5FD") if aval >= 0 else Color("#FCA5A5"))

		var opp_tags := _compute_opp_tags()
		var ty := cy0 + 126.0
		_detail_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 16.0, ty + 20.0), "标志", HORIZONTAL_ALIGNMENT_LEFT, 48.0, 13, Color("#94A3B8"))
		var tx := r.position.x + 62.0
		for ti in range(mini(opp_tags.size(), 7)):
			var td: Dictionary = opp_tags[ti]
			var tic := GameDB.get_tag_icon(String(td["tag"]))
			if tic != null:
				_detail_overlay.draw_texture_rect(tic, Rect2(tx, ty + 3.0, 22.0, 22.0), false)
			var tcnt := int(td["count"])
			if tcnt > 1:
				_detail_overlay.draw_string(GameDB.font_num, Vector2(tx + 23.0, ty + 20.0), "×%d" % tcnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FDE047"))
				tx += 49.0 if tcnt >= 10 else 43.0
			else:
				tx += 28.0


class OpponentTableauDrawer extends Control:
	signal closed()

	const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
	const COL_OPP_MAIN := Color("#EA580C")
	const COL_OPP_BRIGHT := Color("#FB923C")
	const PER_PAGE := 10

	var opp_data: Dictionary = {}
	var score_info: Dictionary = {}
	var filter_key: String = "all"
	var page_index: int = 0

	var _card_container: Control
	var _spawned_cards: Array[Control] = []
	var _filter_rects: Dictionary = {}
	var _close_rect: Rect2 = Rect2()
	var _prev_rect: Rect2 = Rect2()
	var _next_rect: Rect2 = Rect2()
	var _hover_id: String = ""
	var _closing: bool = false
	var _open_tween: Tween

	func _init() -> void:
		position = Vector2(376.0, 76.0)
		size = Vector2(1172.0, 636.0)
		pivot_offset = size * 0.5
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false
		z_index = 185
		visible = false

	func _ready() -> void:
		_card_container = Control.new()
		_card_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_card_container.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_card_container)

	func open_tableau(p_opp_data: Dictionary, p_score_info: Dictionary = {}) -> void:
		opp_data = p_opp_data
		score_info = p_score_info
		filter_key = "all"
		page_index = 0
		_closing = false
		visible = true
		pivot_offset = size * 0.5
		if _open_tween != null and _open_tween.is_valid():
			_open_tween.kill()
		if DisplayServer.get_name() == "headless":
			scale = Vector2.ONE
			modulate = Color(1, 1, 1, 1)
		else:
			scale = Vector2(0.95, 0.95)
			modulate = Color(1, 1, 1, 0.0)
			_open_tween = create_tween()
			_open_tween.tween_property(self, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_open_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.16)
		_rebuild_cards(true)
		queue_redraw()

	func sync_tableau(p_opp_data: Dictionary, p_score_info: Dictionary = {}) -> void:
		opp_data = p_opp_data
		score_info = p_score_info
		if visible and not _closing:
			_rebuild_cards(false)
			queue_redraw()

	func open_for_opponent(p_opp_data: Dictionary, p_score_info: Dictionary = {}) -> void:
		open_tableau(p_opp_data, p_score_info)

	func sync_if_open(p_opp_data: Dictionary, p_score_info: Dictionary = {}) -> void:
		sync_tableau(p_opp_data, p_score_info)

	func close_drawer() -> void:
		close_tableau()

	func close_tableau() -> void:
		if not visible or _closing:
			return
		_closing = true
		if _open_tween != null and _open_tween.is_valid():
			_open_tween.kill()
		if DisplayServer.get_name() == "headless":
			_clear_cards()
			visible = false
			_closing = false
			closed.emit()
			return
		_open_tween = create_tween()
		_open_tween.tween_property(self, "scale", Vector2(0.96, 0.96), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_open_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.13)
		_open_tween.tween_callback(func():
			_clear_cards()
			visible = false
			_closing = false
			scale = Vector2.ONE
			modulate = Color(1, 1, 1, 1)
			closed.emit()
		)

	func _clear_cards() -> void:
		for c in _spawned_cards:
			if c != null and is_instance_valid(c):
				c.queue_free()
		_spawned_cards.clear()

	func _collect_items() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		if filter_key == "all" or filter_key == "role_talent":
			for rid in opp_data.get("roleIds", []):
				var rs := String(rid)
				if GameDB.roles_by_id.has(rs):
					out.append({"kind": "role", "data": GameDB.roles_by_id[rs]})
			for tid in opp_data.get("talentIds", []):
				var ts := String(tid)
				if GameDB.talents_by_id.has(ts):
					out.append({"kind": "talent", "data": GameDB.talents_by_id[ts]})

		var tok_map: Dictionary = opp_data.get("cardTokens", {})
		var used_blues: Array = opp_data.get("usedBlueCardsToday", [])
		if filter_key == "all" or filter_key == "blue":
			for bid in opp_data.get("inPlayBlues", []):
				var bs := String(bid)
				if GameDB.cards_by_id.has(bs):
					out.append({
						"kind": "card",
						"data": GameDB.cards_by_id[bs],
						"tokens": int(tok_map.get(bs, -1)),
						"blue_used": used_blues.has(bs),
						"blue_ready": not used_blues.has(bs)
					})
		if filter_key == "all" or filter_key == "green":
			for gid in opp_data.get("inPlayGreens", []):
				var gs := String(gid)
				if GameDB.cards_by_id.has(gs):
					out.append({"kind": "card", "data": GameDB.cards_by_id[gs], "tokens": -1, "blue_used": false, "blue_ready": false})
		if filter_key == "all" or filter_key == "red":
			for eid in opp_data.get("settledEvents", []):
				var es := String(eid)
				if GameDB.cards_by_id.has(es):
					out.append({"kind": "card", "data": GameDB.cards_by_id[es], "tokens": -1, "blue_used": false, "blue_ready": false})
		return out

	func _rebuild_cards(animate_wave: bool) -> void:
		_clear_cards()
		if not visible or _card_container == null:
			return
		var items := _collect_items()
		if items.is_empty():
			return
		var total_pages := maxi(1, int(ceil(float(items.size()) / float(PER_PAGE))))
		page_index = clampi(page_index, 0, total_pages - 1)
		var start_i := page_index * PER_PAGE
		var end_i := mini(items.size(), start_i + PER_PAGE)

		var cols := 5
		var sc := 0.92
		var cw := 188.0 * sc
		var ch := 268.0 * sc
		var gx := 36.0
		var gy := 18.0
		var row_w := float(cols) * cw + float(cols - 1) * gx
		var sx := (size.x - row_w) * 0.5
		var sy := 74.0
		var headless := DisplayServer.get_name() == "headless"

		for idx in range(start_i, end_i):
			var local_i := idx - start_i
			var it: Dictionary = items[idx]
			var kind := String(it["kind"])
			var d: Dictionary = it["data"]
			var pc := PhysicalCardScript.new()
			_card_container.add_child(pc)
			match kind:
				"role":
					pc.setup_role_card(d, false)
				"talent":
					pc.setup_talent_card(d, false)
				_:
					var st := {
						"playable": true,
						"show_quote": false,
						"blue_used": bool(it.get("blue_used", false)),
						"blue_ready": bool(it.get("blue_ready", false))
					}
					if int(it.get("tokens", -1)) >= 0:
						st["tokens"] = int(it["tokens"])
					pc.setup_card(d, st)
			pc.pivot_offset = Vector2.ZERO
			pc.scale = Vector2(sc, sc)
			var tpos := Vector2(sx + float(local_i % cols) * (cw + gx), sy + float(local_i / cols) * (ch + gy))
			if animate_wave and not headless:
				pc.position = tpos + Vector2(0.0, 18.0)
				pc.modulate = Color(1, 1, 1, 0.0)
				var tw := pc.create_tween()
				tw.tween_interval(float(local_i) * 0.022)
				tw.tween_property(pc, "position", tpos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.parallel().tween_property(pc, "modulate:a", 1.0, 0.14)
			else:
				pc.position = tpos

			var cap_it := it
			pc.mouse_entered.connect(func():
				pc.z_index = 45
				pc.set_hovered_visual(true)
				if pc.get_card_kind() == "card":
					var hst := {
						"playable": true,
						"show_quote": true,
						"blue_used": bool(cap_it.get("blue_used", false)),
						"blue_ready": bool(cap_it.get("blue_ready", false))
					}
					if int(cap_it.get("tokens", -1)) >= 0:
						hst["tokens"] = int(cap_it["tokens"])
					pc.set_state_info(hst)
				var tw2 := pc.create_tween()
				tw2.tween_property(pc, "scale", Vector2(1.16, 1.16), 0.10)
			)
			pc.mouse_exited.connect(func():
				pc.z_index = 0
				pc.set_hovered_visual(false)
				if pc.get_card_kind() == "card":
					var ust := {
						"playable": true,
						"show_quote": false,
						"blue_used": bool(cap_it.get("blue_used", false)),
						"blue_ready": bool(cap_it.get("blue_ready", false))
					}
					if int(cap_it.get("tokens", -1)) >= 0:
						ust["tokens"] = int(cap_it["tokens"])
					pc.set_state_info(ust)
				var tw3 := pc.create_tween()
				tw3.tween_property(pc, "scale", Vector2(sc, sc), 0.12)
			)
			_spawned_cards.append(pc)

	func _unhandled_input(event: InputEvent) -> void:
		if not visible or _closing:
			return
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			Sfx.play_button()
			close_tableau()

	func _gui_input(event: InputEvent) -> void:
		if _closing:
			return
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var h := ""
			if _close_rect.has_point(mpos):
				h = "close"
			elif _prev_rect.has_point(mpos):
				h = "prev"
			elif _next_rect.has_point(mpos):
				h = "next"
			else:
				for fk in _filter_rects.keys():
					if (_filter_rects[fk] as Rect2).has_point(mpos):
						h = "f:" + String(fk)
						break
			if h != _hover_id:
				_hover_id = h
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				Sfx.play_button()
				close_tableau()
				return
			var items := _collect_items()
			var max_p := maxi(0, (items.size() - 1) / PER_PAGE)
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and page_index < max_p:
				page_index += 1
				_rebuild_cards(false)
				queue_redraw()
				return
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP and page_index > 0:
				page_index -= 1
				_rebuild_cards(false)
				queue_redraw()
				return
			if event.button_index != MOUSE_BUTTON_LEFT:
				return
			var mpos: Vector2 = event.position
			if _close_rect.has_point(mpos):
				Sfx.play_button()
				close_tableau()
				return
			if _prev_rect.has_point(mpos) and page_index > 0:
				Sfx.play_button()
				page_index -= 1
				_rebuild_cards(false)
				queue_redraw()
				return
			if _next_rect.has_point(mpos) and page_index < max_p:
				Sfx.play_button()
				page_index += 1
				_rebuild_cards(false)
				queue_redraw()
				return
			for fk in _filter_rects.keys():
				if (_filter_rects[fk] as Rect2).has_point(mpos):
					Sfx.play_button()
					filter_key = String(fk)
					page_index = 0
					_rebuild_cards(true)
					queue_redraw()
					return

	func _draw() -> void:
		var w := size.x
		var h := size.y
		_filter_rects.clear()
		_prev_rect = Rect2()
		_next_rect = Rect2()

		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), Color("#141821", 0.97), COL_OPP_BRIGHT, 18, 28, 0.52, 2)

		var head := Rect2(0, 0, w, 60)
		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = Color("#1F171A")
		head_sb.corner_radius_top_left = 18
		head_sb.corner_radius_top_right = 18
		head_sb.border_width_bottom = 2
		head_sb.border_color = COL_OPP_MAIN
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, head)

		var c_d := Vector2(28.0, 30.0)
		var d_pts := PackedVector2Array([c_d + Vector2(0, -9), c_d + Vector2(9, 0), c_d + Vector2(0, 9), c_d + Vector2(-9, 0)])
		draw_colored_polygon(d_pts, COL_OPP_MAIN)
		draw_polyline(PackedVector2Array([d_pts[0], d_pts[1], d_pts[2], d_pts[3], d_pts[0]]), Color("#FFFFFF"), 1.8, true)

		var p_name := String(opp_data.get("name", "对手"))
		draw_string(GameDB.font_bold, Vector2(48.0, 38.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, 190.0, 20, Color("#F8FAFC"))

		var rt_cnt := (opp_data.get("roleIds", []) as Array).size() + (opp_data.get("talentIds", []) as Array).size()
		var b_cnt := (opp_data.get("inPlayBlues", []) as Array).size()
		var g_cnt := (opp_data.get("inPlayGreens", []) as Array).size()
		var r_cnt := (opp_data.get("settledEvents", []) as Array).size()
		var filters := [
			{"k": "all", "l": "全部 %d" % (rt_cnt + b_cnt + g_cnt + r_cnt)},
			{"k": "role_talent", "l": "角色与天赋 %d" % rt_cnt},
			{"k": "blue", "l": "蓝牌 %d" % b_cnt},
			{"k": "green", "l": "绿牌 %d" % g_cnt},
			{"k": "red", "l": "红牌 %d" % r_cnt}
		]
		var fx := 240.0
		for f in filters:
			var fk := String(f["k"])
			var fl := String(f["l"])
			var fw := GameDB.font_bold.get_string_size(fl, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x + 28.0
			var fr := Rect2(fx, 12.0, fw, 36.0)
			_filter_rects[fk] = fr
			var fsel := filter_key == fk
			var fhov := _hover_id == ("f:" + fk)
			var fbg := COL_OPP_MAIN if fsel else (Color("#2D252C") if fhov else Color("#181D27"))
			GameDB.draw_pill(self, fr, fbg, Color("#FED7AA") if fsel else Color("#475569"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(fr.position.x, fr.position.y + 24.0), fl, HORIZONTAL_ALIGNMENT_CENTER, fw, 14, Color("#FFFFFF") if fsel else Color("#CBD5E1"))
			fx += fw + 8.0

		_close_rect = Rect2(w - 58.0, 12.0, 40.0, 36.0)
		GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#28303E"), Color("#FDA4AF") if _hover_id == "close" else Color("#475569"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 24.0), "✕", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 15, Color("#FFFFFF"))

		var items := _collect_items()
		if items.is_empty():
			draw_string(GameDB.font_sans, Vector2(0, h * 0.54), "暂无卡牌", HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color("#94A3B8"))
			return

		var max_p := maxi(0, (items.size() - 1) / PER_PAGE)
		if max_p > 0:
			var ny := h - 44.0
			_prev_rect = Rect2(w * 0.5 - 140.0, ny, 90.0, 32.0)
			_next_rect = Rect2(w * 0.5 + 50.0, ny, 90.0, 32.0)
			GameDB.draw_pill(self, _prev_rect, COL_OPP_MAIN if page_index > 0 else Color("#1E2430"), Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(_prev_rect.position.x, _prev_rect.position.y + 21.5), "◂ 上一页", HORIZONTAL_ALIGNMENT_CENTER, 90.0, 13, Color("#FFFFFF") if page_index > 0 else Color("#64748B"))
			draw_string(GameDB.font_num, Vector2(w * 0.5 - 46.0, ny + 22.0), "%d / %d" % [page_index + 1, max_p + 1], HORIZONTAL_ALIGNMENT_CENTER, 92.0, 15, Color("#FDE68A"))
			GameDB.draw_pill(self, _next_rect, COL_OPP_MAIN if page_index < max_p else Color("#1E2430"), Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 21.5), "下一页 ▸", HORIZONTAL_ALIGNMENT_CENTER, 90.0, 13, Color("#FFFFFF") if page_index < max_p else Color("#64748B"))


class ActionFeedPod extends Control:
	## 轻量化瞬态单行播报胶囊（平时完全透明不占主界面，仅对手产生新动作时短暂提示 2.4 秒）
	const COL_OPP := Color("#EA580C")

	var entries: Array[Dictionary] = []
	var local_pid: String = "p1"
	var _toast_text: String = ""
	var _toast_timer: float = 0.0
	var _last_count: int = -1

	func _init() -> void:
		custom_minimum_size = Vector2(560.0, 42.0)
		size = Vector2(560.0, 42.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 145

	func _ready() -> void:
		set_process(true)

	func set_perspective(p_local_pid: String = "p1") -> void:
		if p_local_pid != "":
			local_pid = p_local_pid

	func sync_feed(raw_entries: Array, p_local_pid: String = "") -> void:
		if p_local_pid != "":
			local_pid = p_local_pid
		entries.clear()
		for item in raw_entries:
			if typeof(item) == TYPE_DICTIONARY:
				entries.append(item as Dictionary)
			else:
				entries.append({"actor": "sys", "text": String(item), "day": 0})
		_last_count = entries.size()
		queue_redraw()

	func push_entry(entry: Dictionary) -> void:
		entries.append(entry)
		_last_count = entries.size()
		var txt := String(entry.get("text", entry.get("msg", ""))).strip_edges()
		if not txt.is_empty():
			_toast_text = txt
			_toast_timer = 2.4
		queue_redraw()

	func clear_feed() -> void:
		entries.clear()
		_last_count = 0
		_toast_text = ""
		_toast_timer = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if _toast_timer > 0.0:
			_toast_timer = maxf(0.0, _toast_timer - delta)
			queue_redraw()

	func _draw() -> void:
		if _toast_timer <= 0.01 or _toast_text.is_empty():
			return
		var alpha := clampf(_toast_timer / 0.45, 0.0, 1.0)
		var w := size.x
		var h := size.y
		GameDB.draw_pill(self, Rect2(0, 0, w, h), Color(0.08, 0.10, 0.15, 0.92 * alpha), Color(COL_OPP.r, COL_OPP.g, COL_OPP.b, 0.85 * alpha), 1, 21)
		var dm := Vector2(22.0, h * 0.5)
		draw_colored_polygon(PackedVector2Array([dm + Vector2(0, -6), dm + Vector2(6, 0), dm + Vector2(0, 6), dm + Vector2(-6, 0)]), Color(COL_OPP.r, COL_OPP.g, COL_OPP.b, alpha))
		draw_string(GameDB.font_bold, Vector2(36.0, 27.0), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, w - 52.0, 15, Color(0.98, 0.99, 1.0, alpha))
