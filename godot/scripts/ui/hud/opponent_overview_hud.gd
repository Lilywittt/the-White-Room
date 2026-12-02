class_name OpponentOverviewHud
extends RefCounted

## 《白屋 · 逃离圣心医院》v2.1.1 双人模式对手态势感知与行动流组件集
## 1. OpponentOverviewPod（左下 344×358）：朱红橙阵营色条 + 实时三围与 3×2 资源产能 + 手牌卡背叠 + 底部三叠微缩实体牌（悬停微抬发光，零说明字直觉点按展开）
## 2. OpponentTableauDrawer（中央偏上 1158×604）：不遮挡左侧敌我面板与底部我方手牌，真实 PhysicalCard 陈列对手角色、天赋与打出的牌
## 3. ActionFeedPod（右下 344×254）：钴蓝圆章 vs 朱红橙菱形章敌我行动记录流，支持滚轮翻阅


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
	var _stack_hovered: bool = false
	var _stack_hover_amt: float = 0.0
	var _hover_res_key: String = ""

	func _init() -> void:
		custom_minimum_size = Vector2(344.0, 358.0)
		size = Vector2(344.0, 358.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false

	func _ready() -> void:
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
		queue_redraw()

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
		return global_position + Vector2(size.x * 0.5, 174.0)

	func get_vital_slot_global_pos(vital_key: String) -> Vector2:
		if _vital_rects.has(vital_key):
			var r: Rect2 = _vital_rects[vital_key]
			return global_position + r.get_center()
		return global_position + Vector2(size.x * 0.5, 88.0)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse_t += delta
		var dirty := is_opp_turn
		var target_h := 1.0 if _stack_hovered else 0.0
		if absf(_stack_hover_amt - target_h) > 0.005:
			_stack_hover_amt = lerpf(_stack_hover_amt, target_h, minf(1.0, delta * 14.0))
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

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_stack_hovered = false
			_hover_res_key = ""
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var on_dock := _tableau_dock_rect.has_point(mpos)
			if on_dock != _stack_hovered:
				_stack_hovered = on_dock
				if on_dock:
					Sfx.play_card_hover(0.05)
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on_dock else Control.CURSOR_ARROW
				queue_redraw()
			var nr := ""
			for rk in _res_rects.keys():
				if (_res_rects[rk] as Rect2).has_point(mpos):
					nr = String(rk)
					break
			if nr != _hover_res_key:
				_hover_res_key = nr
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if _tableau_dock_rect.has_point(event.position):
				Sfx.play_button()
				inspect_tableau_requested.emit()
				accept_event()

	func _compute_opp_tags() -> Array[Dictionary]:
		var counts: Dictionary = {}
		if opp_data.has("tagCounts") and typeof(opp_data["tagCounts"]) == TYPE_DICTIONARY:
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
		var closed_pts := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(closed_pts, stroke, sw, true)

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

		# 外围呼吸光晕（对手正在思考/行动时醒目提示）
		if active_now:
			GameDB.draw_pill(
				self,
				Rect2(-3.0, -3.0, w + 6.0, h + 6.0),
				Color(COL_OPP_BRIGHT.r, COL_OPP_BRIGHT.g, COL_OPP_BRIGHT.b, 0.16 + 0.16 * pulse),
				Color(0, 0, 0, 0),
				0,
				18
			)

		var pod_bg := Color("#F4EFEA") if not passed else Color("#E6E9EE")
		var pod_bd := COL_OPP_BRIGHT if active_now else (Color("#94A3B8") if passed else COL_OPP_MAIN.lerp(Color("#94A3B8"), 0.35))
		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), pod_bg, pod_bd, 16, 14, 0.24, 2 if active_now else 1)

		# 1. 顶部深暖石板头栏（高 62px）
		var head_h := 62.0
		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = Color("#1F191C") if not passed else Color("#1E232B")
		head_sb.corner_radius_top_left = 16
		head_sb.corner_radius_top_right = 16
		head_sb.border_width_bottom = 2
		head_sb.border_color = COL_OPP_MAIN if not passed else Color("#475569")
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, Rect2(0, 0, w, head_h))

		# 左侧 5px 朱红橙阵营锚定条（对标《殖民火星》PlayersOverview 玩家色块）
		var bar_col := COL_OPP_BRIGHT.lerp(COL_OPP_MAIN, 0.4 + 0.4 * pulse) if active_now else (Color("#64748B") if passed else COL_OPP_MAIN)
		GameDB.draw_pill(self, Rect2(1.0, 8.0, 5.5, h - 16.0), bar_col, Color(0, 0, 0, 0), 0, 3)

		GameDB.draw_role_crest(self, Vector2(w - 44.0, 31.0), 22.0, prim_rid, 0.12)

		var port_r := Rect2(13.0, 8.0, 46.0, 46.0)
		GameDB.draw_pill(self, port_r, Color("#12151C"), COL_OPP_BRIGHT if active_now else COL_OPP_MAIN, 2, 10)
		var port_tex := GameDB.get_role_portrait(prim_rid)
		if port_tex != null:
			var mod_p := Color(0.75, 0.78, 0.82, 0.85) if passed else Color(1, 1, 1, 1)
			draw_texture_rect(port_tex, Rect2(port_r.position + Vector2(2, 2), Vector2(42, 42)), false, mod_p)

		# 头像右下角镶嵌朱红橙菱形阵营徽记
		_draw_diamond_badge(port_r.end - Vector2(4.0, 4.0), 7.5, COL_OPP_MAIN, Color("#FFFFFF"), 1.8)

		var p_name := String(opp_data.get("name", "对手"))
		var rdef_main: Dictionary = GameDB.roles_by_id.get(prim_rid, {})
		var r_short := String(rdef_main.get("name", prim_rid))
		if r_short.contains("·"):
			var sp := r_short.split("·")
			r_short = sp[sp.size() - 1].strip_edges()

		var name_x := 68.0
		if is_first_player:
			var fp_ic := GameDB.get_res_icon("firstPlayer")
			if fp_ic != null:
				draw_texture_rect(fp_ic, Rect2(name_x, 10.0, 18.0, 18.0), false)
				name_x += 21.0
		draw_string(GameDB.font_bold, Vector2(name_x, 26.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, 152.0, 16, Color("#FFFFFF") if not passed else Color("#CBD5E1"))
		draw_string(GameDB.font_bold, Vector2(68.0, 47.0), r_short, HORIZONTAL_ALIGNMENT_LEFT, 120.0, 12, COL_OPP_BRIGHT if not passed else Color("#94A3B8"))

		# 行动中动态脉冲点 / 已结束休息暗标 + 自主余量点
		var auto_used := int(opp_data.get("autonomyUsedToday", 0))
		var auto_lim := maxi(1, int(action_hints.get("autonomy_limit", 1 + int(opp_data.get("extraAutonomyLimit", 0)))))
		var auto_rem := maxi(0, auto_lim - auto_used)
		for ai in range(mini(auto_lim, 3)):
			var apt := Vector2(182.0 + float(ai) * 12.0, 42.5)
			if ai < auto_rem and not passed:
				draw_circle(apt, 4.0, COL_OPP_BRIGHT)
			else:
				draw_arc(apt, 3.6, 0.0, TAU, 16, Color("#64748B"), 1.3, true)

		# 右上实时总分胶囊（纯图标 + 分值）
		var total_vp := int(score_info.get("total_vp", score_info.get("totalVp", opp_data.get("expValue", 20))))
		var vp_pill := Rect2(w - 94.0, 11.0, 82.0, 38.0)
		GameDB.draw_pill(self, vp_pill, Color("#2A1D17") if active_now else Color("#141821"), COL_GOLD_GLOW if active_now else Color("#475569"), 1, 11)
		var karma_ic := GameDB.get_res_icon("karma")
		if karma_ic != null:
			draw_texture_rect(karma_ic, Rect2(vp_pill.position.x + 8.0, vp_pill.position.y + 9.0, 20.0, 20.0), false)
		draw_string(GameDB.font_num, Vector2(vp_pill.position.x + 30.0, vp_pill.position.y + 26.5), str(total_vp), HORIZONTAL_ALIGNMENT_CENTER, 46.0, 19, Color("#FDE047"))

		var y := head_h + 5.0

		# 2. 三项核心体征条（实验价值 / 理智 / 羁绊，纯图标 + 数值 + 微缩进度条）
		var exp_v := int(opp_data.get("expValue", 20))
		var san_v := int(opp_data.get("sanity", 70))
		var bond_v := int(opp_data.get("bond", 25))
		var v_box := Rect2(11.0, y, w - 20.0, 40.0)
		GameDB.draw_pill(self, v_box, Color("#181C24"), Color("#364052"), 1, 10)

		var vw := (v_box.size.x - 16.0) / 3.0
		var vitals_cfg := [
			{"k": "expValue", "val": exp_v, "max": 0, "col": Color("#FDE047")},
			{"k": "sanity", "val": san_v, "max": 100, "col": Color("#FB7185") if san_v <= 0 else Color("#2DD4BF")},
			{"k": "bond", "val": bond_v, "max": 100, "col": Color("#F472B6")}
		]
		for vi in range(3):
			var vc: Dictionary = vitals_cfg[vi]
			var vk := String(vc["k"])
			var vr := Rect2(v_box.position.x + 5.0 + float(vi) * (vw + 3.0), v_box.position.y + 4.0, vw, 32.0)
			_vital_rects[vk] = vr
			var vic := GameDB.get_res_icon(vk)
			if vic != null:
				draw_texture_rect(vic, Rect2(vr.position.x + 6.0, vr.position.y + 5.0, 18.0, 18.0), false)
			var vcol: Color = vc["col"]
			draw_string(GameDB.font_num, Vector2(vr.position.x + 26.0, vr.position.y + 20.5), str(int(vc["val"])), HORIZONTAL_ALIGNMENT_RIGHT, vr.size.x - 32.0, 16, vcol)
			if int(vc["max"]) > 0:
				var br := Rect2(vr.position.x + 6.0, vr.end.y - 6.0, vr.size.x - 12.0, 3.5)
				GameDB.draw_pill(self, br, Color("#0D1016"), Color(0, 0, 0, 0), 0, 2)
				var rat := clampf(float(int(vc["val"])) / float(int(vc["max"])), 0.0, 1.0)
				if rat > 0.01:
					GameDB.draw_pill(self, Rect2(br.position, Vector2(maxf(4.0, br.size.x * rat), 3.5)), vcol, Color(0, 0, 0, 0), 0, 2)

		y += 45.0

		# 3. 紧凑 3×2 资源库存与每晚产出矩阵
		var res_map: Dictionary = opp_data.get("resources", {})
		var attr_map: Dictionary = opp_data.get("attributes", {})
		var grid_box := Rect2(11.0, y, w - 20.0, 122.0)
		GameDB.draw_pill(self, grid_box, Color("#FBF8F3"), Color("#D6C7B8"), 1, 11)

		var cw := (grid_box.size.x - 18.0) / 3.0
		var ch := 54.0
		for idx in range(6):
			var rkey: String = GameDB.RES_ORDER[idx]
			var akey: String = GameDB.ATTR_ORDER[idx]
			var rval := int(res_map.get(rkey, 0))
			var aval := int(attr_map.get(akey, 0))
			var pop_v := float(_slot_pop.get(rkey, 0.0))
			var col_i := idx % 3
			var row_i := idx / 3
			var crect := Rect2(
				grid_box.position.x + 5.0 + float(col_i) * (cw + 4.0),
				grid_box.position.y + 5.0 + float(row_i) * (ch + 4.0),
				cw,
				ch
			)
			_res_rects[rkey] = crect
			var rhov := _hover_res_key == rkey
			var c_bd := GameDB.res_color(rkey) if (rhov or pop_v > 0.0) else Color("#DDD3C7")
			GameDB.draw_pill(self, crect, Color("#FFFFFF"), c_bd, 2 if (rhov or pop_v > 0.0) else 1, 8)

			var ric := GameDB.get_res_icon(rkey)
			var isz := 19.0 + pop_v * 4.0
			if ric != null:
				draw_texture_rect(ric, Rect2(crect.position.x + 6.0, crect.position.y + 5.0, isz, isz), false)
			draw_string(GameDB.font_num, Vector2(crect.position.x + 28.0, crect.position.y + 22.0), str(rval), HORIZONTAL_ALIGNMENT_RIGHT, crect.size.x - 34.0, 18, GameDB.COL_INK)

			var pbox := Rect2(crect.position.x + 4.0, crect.end.y - 21.0, crect.size.x - 8.0, 17.5)
			GameDB.draw_pill(self, pbox, Color("#1E232E"), Color("#3B4559"), 1, 5)
			var prod_num := maxi(0, exp_v + aval) if idx == 0 else aval
			var prod_str := ("+%d/夜" % prod_num) if idx == 0 else (("+%d" % prod_num) if prod_num >= 0 else str(prod_num))
			draw_string(GameDB.font_bold, Vector2(pbox.position.x + 5.0, pbox.position.y + 13.0), GameDB.attr_label(akey), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 10, Color("#CBD5E1"))
			draw_string(GameDB.font_num, Vector2(pbox.end.x - 50.0, pbox.position.y + 13.5), prod_str, HORIZONTAL_ALIGNMENT_RIGHT, 45.0, 11, Color("#FCA5A5") if prod_num < 0 else (Color("#FDE047") if idx == 0 else Color("#93C5FD")))

		y += 127.0

		# 4. 手牌卡背计数扇叠 + 非零标志圆章条（纯物象图形 + 数字）
		var strip_r := Rect2(11.0, y, w - 20.0, 38.0)
		GameDB.draw_pill(self, strip_r, Color("#EAEFF5"), Color("#CBD5E1"), 1, 9)

		var hand_cnt := int(opp_data.get("handCount", (opp_data.get("hand", []) as Array).size()))
		var hx := strip_r.position.x + 10.0
		var hy := strip_r.position.y + 6.0
		var fan_n := clampi(hand_cnt, 1, 3)
		for fi in range(fan_n):
			var back_r := Rect2(hx + float(fi) * 5.0, hy + float(2 - mini(fi, 2)) * 1.2, 18.0, 25.0)
			GameDB.draw_pill(self, back_r, Color("#161B24"), Color("#64748B"), 1, 4)
		var tree_mini := GameDB.get_icon("tree_emblem")
		if tree_mini != null:
			draw_texture_rect(tree_mini, Rect2(hx + float(fan_n - 1) * 5.0 + 3.0, hy + 6.5, 12.0, 12.0), false, Color(1, 1, 1, 0.78))
		draw_string(GameDB.font_num, Vector2(hx + 30.0, strip_r.position.y + 25.0), str(hand_cnt), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 16, GameDB.COL_INK)
		draw_line(Vector2(strip_r.position.x + 68.0, strip_r.position.y + 6.0), Vector2(strip_r.position.x + 68.0, strip_r.end.y - 6.0), Color("#CBD5E1"), 1.0)

		var opp_tags := _compute_opp_tags()
		var tx := strip_r.position.x + 75.0
		var max_tags := mini(opp_tags.size(), 7)
		for ti in range(max_tags):
			var td: Dictionary = opp_tags[ti]
			var tkey := String(td["tag"])
			var tcnt := int(td["count"])
			var tic := GameDB.get_tag_icon(tkey)
			if tic != null:
				draw_texture_rect(tic, Rect2(tx, strip_r.position.y + 9.0, 20.0, 20.0), false)
			if tcnt > 1:
				var c_pill := Rect2(tx + 12.0, strip_r.position.y + 4.0, 14.0, 13.0)
				GameDB.draw_pill(self, c_pill, Color("#14171D"), Color("#FFFFFF"), 1, 6)
				draw_string(GameDB.font_num, Vector2(c_pill.position.x, c_pill.position.y + 10.2), str(tcnt), HORIZONTAL_ALIGNMENT_CENTER, 14.0, 9, Color("#F8FAFC"))
			tx += 34.0

		y += 43.0

		# 5. 底部三叠立体微缩实体牌槽（零说明词！悬停时三叠牌向上微抬并发出暖金高光，点击展开对手牌面）
		_tableau_dock_rect = Rect2(11.0, y, w - 20.0, h - y - 7.0)
		var lift := _stack_hover_amt * 5.5
		var dock_bg := Color("#231D22") if _stack_hover_amt > 0.05 else Color("#181C24")
		var dock_bd := COL_GOLD_GLOW if _stack_hover_amt > 0.05 else Color("#384357")
		if _stack_hover_amt > 0.05:
			GameDB.draw_pill(
				self,
				Rect2(_tableau_dock_rect.position - Vector2(2, 2), _tableau_dock_rect.size + Vector2(4, 4)),
				Color(COL_GOLD_GLOW.r, COL_GOLD_GLOW.g, COL_GOLD_GLOW.b, 0.22 * _stack_hover_amt),
				Color(0, 0, 0, 0),
				0,
				13
			)
		GameDB.draw_pill(self, _tableau_dock_rect, dock_bg, dock_bd, 2 if _stack_hover_amt > 0.05 else 1, 11)

		var g_cnt := (opp_data.get("inPlayGreens", []) as Array).size()
		var b_arr: Array = opp_data.get("inPlayBlues", [])
		var b_cnt := b_arr.size()
		var r_cnt := (opp_data.get("settledEvents", []) as Array).size()
		var used_blues: Array = opp_data.get("usedBlueCardsToday", [])
		var has_ready_blue := false
		for bid_v in b_arr:
			if not used_blues.has(String(bid_v)):
				has_ready_blue = true
				break

		var stacks := [
			{"cnt": g_cnt, "hdr": Color("#23785E"), "body": Color("#ECFDF5"), "bd": Color("#34D399"), "ready": false},
			{"cnt": b_cnt, "hdr": Color("#1D334A"), "body": Color("#EFF6FF"), "bd": Color("#60A5FA"), "ready": has_ready_blue},
			{"cnt": r_cnt, "hdr": Color("#B83342"), "body": Color("#FFF1F2"), "bd": Color("#FDA4AF"), "ready": false}
		]
		var slot_w := (_tableau_dock_rect.size.x - 24.0) / 3.0
		for si in range(3):
			var st: Dictionary = stacks[si]
			var scnt := int(st["cnt"])
			var sx := _tableau_dock_rect.position.x + 12.0 + float(si) * slot_w
			var sy := _tableau_dock_rect.position.y + 11.0 - lift * (1.0 + float(si == 1) * 0.18)
			var layers := clampi(scnt, 1, 3)

			# 绘制 1~3 层带立体厚度的微缩实体卡牌叠
			for li in range(layers - 1, -1, -1):
				var off := Vector2(float(li) * 3.2, -float(li) * 2.4)
				var mini_r := Rect2(sx + 8.0 + off.x, sy + 2.0 + off.y, 30.0, 40.0)
				var alpha_m := 1.0 if scnt > 0 else 0.36
				var body_c: Color = st["body"]
				body_c.a = alpha_m
				var bd_c: Color = COL_GOLD_GLOW if (_stack_hover_amt > 0.25 and li == 0) else (st["bd"] as Color)
				bd_c.a = alpha_m
				GameDB.draw_pill(self, Rect2(mini_r.position + Vector2(1.0, 2.0), mini_r.size), Color(0, 0, 0, 0.28 * alpha_m), Color(0, 0, 0, 0), 0, 5)
				GameDB.draw_pill(self, mini_r, body_c, bd_c, 1, 5)
				var hdr_c: Color = st["hdr"]
				hdr_c.a = alpha_m
				GameDB.draw_pill(self, Rect2(mini_r.position.x + 2.0, mini_r.position.y + 2.0, mini_r.size.x - 4.0, 9.0), hdr_c, Color(0, 0, 0, 0), 0, 3)
				draw_line(Vector2(mini_r.position.x + 5.0, mini_r.position.y + 24.0), Vector2(mini_r.end.x - 5.0, mini_r.position.y + 24.0), Color(0.2, 0.25, 0.32, 0.25 * alpha_m), 1.2)
				draw_line(Vector2(mini_r.position.x + 5.0, mini_r.position.y + 30.0), Vector2(mini_r.end.x - 9.0, mini_r.position.y + 30.0), Color(0.2, 0.25, 0.32, 0.20 * alpha_m), 1.2)
				if bool(st["ready"]) and li == 0 and scnt > 0:
					draw_circle(mini_r.end - Vector2(6.0, 6.0), 3.2, Color("#38BDF8"))

			var num_col := Color("#FEF08A") if _stack_hover_amt > 0.25 else (Color("#F8FAFC") if scnt > 0 else Color("#64748B"))
			draw_string(GameDB.font_num, Vector2(sx + 48.0, _tableau_dock_rect.position.y + 37.0 - lift * 0.5), str(scnt), HORIZONTAL_ALIGNMENT_LEFT, 42.0, 20, num_col)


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
		position = Vector2(384.0, 80.0)
		size = Vector2(1158.0, 604.0)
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
		var sc := 0.85
		var cw := 188.0 * sc
		var ch := 268.0 * sc
		var gx := 38.0
		var gy := 18.0
		var row_w := float(cols) * cw + float(cols - 1) * gx
		var sx := (size.x - row_w) * 0.5
		var sy := 78.0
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
				tw2.tween_property(pc, "scale", Vector2(1.06, 1.06), 0.10)
			)
			pc.mouse_exited.connect(func():
				pc.z_index = 0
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

		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), Color("#141821", 0.96), COL_OPP_BRIGHT, 18, 28, 0.52, 2)

		var head := Rect2(0, 0, w, 58)
		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = Color("#1F171A")
		head_sb.corner_radius_top_left = 18
		head_sb.corner_radius_top_right = 18
		head_sb.border_width_bottom = 2
		head_sb.border_color = COL_OPP_MAIN
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, head)

		var c_d := Vector2(28.0, 29.0)
		var d_pts := PackedVector2Array([c_d + Vector2(0, -9), c_d + Vector2(9, 0), c_d + Vector2(0, 9), c_d + Vector2(-9, 0)])
		draw_colored_polygon(d_pts, COL_OPP_MAIN)
		draw_polyline(PackedVector2Array([d_pts[0], d_pts[1], d_pts[2], d_pts[3], d_pts[0]]), Color("#FFFFFF"), 1.8, true)

		var p_name := String(opp_data.get("name", "对手"))
		draw_string(GameDB.font_bold, Vector2(48.0, 36.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, 190.0, 19, Color("#F8FAFC"))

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
		var fx := 238.0
		for f in filters:
			var fk := String(f["k"])
			var fl := String(f["l"])
			var fw := GameDB.font_bold.get_string_size(fl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 26.0
			var fr := Rect2(fx, 12.0, fw, 34.0)
			_filter_rects[fk] = fr
			var fsel := filter_key == fk
			var fhov := _hover_id == ("f:" + fk)
			var fbg := COL_OPP_MAIN if fsel else (Color("#2D252C") if fhov else Color("#181D27"))
			GameDB.draw_pill(self, fr, fbg, Color("#FED7AA") if fsel else Color("#475569"), 1, 9)
			draw_string(GameDB.font_bold, Vector2(fr.position.x, fr.position.y + 22.5), fl, HORIZONTAL_ALIGNMENT_CENTER, fw, 13, Color("#FFFFFF") if fsel else Color("#CBD5E1"))
			fx += fw + 8.0

		_close_rect = Rect2(w - 54.0, 12.0, 36.0, 34.0)
		GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#28303E"), Color("#FDA4AF") if _hover_id == "close" else Color("#475569"), 1, 9)
		draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 22.5), "✕", HORIZONTAL_ALIGNMENT_CENTER, 36.0, 14, Color("#FFFFFF"))

		var items := _collect_items()
		if items.is_empty():
			draw_string(GameDB.font_sans, Vector2(0, h * 0.54), "暂无卡牌", HORIZONTAL_ALIGNMENT_CENTER, w, 16, Color("#94A3B8"))
			return

		var max_p := maxi(0, (items.size() - 1) / PER_PAGE)
		if max_p > 0:
			var ny := h - 42.0
			_prev_rect = Rect2(w * 0.5 - 134.0, ny, 84.0, 30.0)
			_next_rect = Rect2(w * 0.5 + 50.0, ny, 84.0, 30.0)
			GameDB.draw_pill(self, _prev_rect, COL_OPP_MAIN if page_index > 0 else Color("#1E2430"), Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(_prev_rect.position.x, _prev_rect.position.y + 20.0), "◂ 上一页", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, Color("#FFFFFF") if page_index > 0 else Color("#64748B"))
			draw_string(GameDB.font_num, Vector2(w * 0.5 - 44.0, ny + 20.5), "%d / %d" % [page_index + 1, max_p + 1], HORIZONTAL_ALIGNMENT_CENTER, 88.0, 14, Color("#FDE68A"))
			GameDB.draw_pill(self, _next_rect, COL_OPP_MAIN if page_index < max_p else Color("#1E2430"), Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 20.0), "下一页 ▸", HORIZONTAL_ALIGNMENT_CENTER, 84.0, 12, Color("#FFFFFF") if page_index < max_p else Color("#64748B"))


class ActionFeedPod extends Control:
	const COL_SELF := Color("#2563EB")
	const COL_OPP := Color("#EA580C")
	const VISIBLE_ROWS := 5

	var entries: Array[Dictionary] = []
	var local_pid: String = "p1"
	var scroll_offset: int = 0
	var _flash_timer: float = 0.0
	var _last_count: int = 0

	func _init() -> void:
		custom_minimum_size = Vector2(344.0, 254.0)
		size = Vector2(344.0, 254.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _ready() -> void:
		set_process(true)
		queue_redraw()

	func set_perspective(p_local_pid: String = "p1") -> void:
		if p_local_pid != "":
			local_pid = p_local_pid
		queue_redraw()

	func sync_feed(raw_entries: Array, p_local_pid: String = "") -> void:
		if p_local_pid != "":
			local_pid = p_local_pid
		entries.clear()
		for item in raw_entries:
			if typeof(item) == TYPE_DICTIONARY:
				entries.append(item as Dictionary)
			else:
				entries.append({"actor": "sys", "text": String(item), "day": 0})
		if entries.size() > _last_count:
			_flash_timer = 1.0
			scroll_offset = 0
		_last_count = entries.size()
		var max_off := maxi(0, entries.size() - VISIBLE_ROWS)
		scroll_offset = clampi(scroll_offset, 0, max_off)
		queue_redraw()

	func push_entry(entry: Dictionary) -> void:
		entries.append(entry)
		_last_count = entries.size()
		_flash_timer = 1.0
		scroll_offset = 0
		queue_redraw()

	func clear_feed() -> void:
		entries.clear()
		_last_count = 0
		scroll_offset = 0
		queue_redraw()

	func _process(delta: float) -> void:
		if _flash_timer > 0.0:
			_flash_timer = maxf(0.0, _flash_timer - delta * 1.4)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			var max_off := maxi(0, entries.size() - VISIBLE_ROWS)
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and scroll_offset < max_off:
				scroll_offset += 1
				queue_redraw()
				accept_event()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and scroll_offset > 0:
				scroll_offset -= 1
				queue_redraw()
				accept_event()

	func _normalize_actor(actor_str: String) -> String:
		var low := actor_str.to_lower()
		if low == "self" or low == "local" or low == local_pid.to_lower():
			return "self"
		if low == "opp" or low == "opponent" or low == "ai" or (low in ["p1", "p2"] and low != local_pid.to_lower()):
			return "opp"
		return "sys"

	func _draw() -> void:
		var w := size.x
		var h := size.y
		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, Color("#C4CDD8"), 14, 12, 0.20, 1)

		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = GameDB.COL_SLATE_DARK
		head_sb.corner_radius_top_left = 14
		head_sb.corner_radius_top_right = 14
		head_sb.border_width_bottom = 2
		head_sb.border_color = Color("#3B82B6")
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, Rect2(0, 0, w, 38.0))

		draw_circle(Vector2(20.0, 19.0), 4.5, COL_SELF)
		var dm := Vector2(34.0, 19.0)
		draw_colored_polygon(PackedVector2Array([dm + Vector2(0, -5), dm + Vector2(5, 0), dm + Vector2(0, 5), dm + Vector2(-5, 0)]), COL_OPP)
		draw_string(GameDB.font_bold, Vector2(47.0, 25.0), "行动记录", HORIZONTAL_ALIGNMENT_LEFT, 160.0, 15, Color("#F8FAFC"))

		if not entries.is_empty():
			draw_string(GameDB.font_num, Vector2(w - 86.0, 24.5), str(entries.size()), HORIZONTAL_ALIGNMENT_RIGHT, 70.0, 13, Color("#94A3B8"))

		if entries.is_empty():
			draw_string(GameDB.font_sans, Vector2(0, h * 0.56), "暂无行动", HORIZONTAL_ALIGNMENT_CENTER, w, 13, GameDB.COL_MUTED)
			return

		var ry := 45.0
		var rh := 38.0
		var newest_idx := entries.size() - 1 - scroll_offset
		for slot_i in range(VISIBLE_ROWS):
			var e_idx := newest_idx - slot_i
			if e_idx < 0 or e_idx >= entries.size():
				break
			var ed: Dictionary = entries[e_idx]
			var raw_actor := String(ed.get("actor", ed.get("player_id", ed.get("playerId", ed.get("pid", "sys")))))
			var kind := _normalize_actor(raw_actor)
			var txt := String(ed.get("text", ed.get("msg", ""))).strip_edges()
			var day_n := int(ed.get("day", 0))
			if day_n > 0 and not txt.begins_with("第"):
				txt = "D%d  %s" % [day_n, txt]

			var row_r := Rect2(8.0, ry, w - 16.0, rh)
			var is_latest := (e_idx == entries.size() - 1)
			var bg := Color("#FFFFFF")
			var bd := Color("#DCE3EC")
			var bar_c := Color("#64748B")
			if kind == "self":
				bg = Color("#EFF6FF") if is_latest else Color("#F8FAFC")
				bd = Color("#93C5FD") if is_latest else Color("#CBD5E1")
				bar_c = COL_SELF
			elif kind == "opp":
				bg = Color("#FFF7ED").lerp(Color("#FFEDD5"), _flash_timer) if is_latest else Color("#FDF8F4")
				bd = Color("#FDBA74") if is_latest else Color("#E2D5C8")
				bar_c = COL_OPP

			GameDB.draw_pill(self, row_r, bg, bd, 1, 8)
			GameDB.draw_pill(self, Rect2(row_r.position.x + 1.5, row_r.position.y + 4.0, 4.0, row_r.size.y - 8.0), bar_c, Color(0, 0, 0, 0), 0, 2)

			var pip_c := Vector2(row_r.position.x + 15.0, row_r.get_center().y)
			if kind == "self":
				draw_circle(pip_c, 4.6, COL_SELF)
				draw_arc(pip_c, 4.6, 0.0, TAU, 16, Color("#FFFFFF"), 1.3, true)
			elif kind == "opp":
				var dp := PackedVector2Array([pip_c + Vector2(0, -5.4), pip_c + Vector2(5.4, 0), pip_c + Vector2(0, 5.4), pip_c + Vector2(-5.4, 0)])
				draw_colored_polygon(dp, COL_OPP)
				draw_polyline(PackedVector2Array([dp[0], dp[1], dp[2], dp[3], dp[0]]), Color("#FFFFFF"), 1.3, true)
			else:
				draw_circle(pip_c, 3.2, Color("#64748B"))

			var tp := TextParagraph.new()
			tp.width = row_r.size.x - 32.0
			tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			tp.max_lines_visible = 2
			tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tp.add_string(txt, GameDB.font_bold if is_latest else GameDB.font_sans, 11)
			var ty := row_r.position.y + maxf(4.0, (row_r.size.y - tp.get_size().y) * 0.5)
			tp.draw(get_canvas_item(), Vector2(row_r.position.x + 25.0, ty), GameDB.COL_INK if is_latest else GameDB.COL_TEXT)
			ry += rh + 3.5
