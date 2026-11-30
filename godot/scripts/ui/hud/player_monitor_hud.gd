class_name PlayerMonitorHud
extends Control

## 左侧圣心医院临床监护仪个人面板（唯一单面板准则）
## 集成：角色与天赋页签、对手切换预览、三项核心体征条、六门「属性产出 → 现成库存」交互槽、12 类标志零值降噪矩阵

signal switch_viewed_player(player_id: String)
signal role_skill_requested(role_id: String)
signal resource_chip_clicked(res_key: String, global_pos: Vector2)
signal resource_chip_drag_started(res_key: String, global_pos: Vector2)
signal resource_chip_drag_updated(res_key: String, global_pos: Vector2)
signal resource_chip_drag_released(res_key: String, global_pos: Vector2)

var viewed_player_id: String = "p1"
var active_player_id: String = "p1"
var is_multiplayer: bool = false
var player_data: Dictionary = {}
var other_player_data: Dictionary = {}
var action_hints: Dictionary = {}

var _res_rects: Dictionary = {}
var _vital_rects: Dictionary = {}
var _role_skill_rects: Dictionary = {}
var _tab_rects: Dictionary = {}
var _hover_tooltip_title: String = ""
var _hover_tooltip_body: String = ""
var _hover_pos: Vector2 = Vector2.ZERO
var _hover_res_key: String = ""
var _dragging_res_key: String = ""
var _drag_start_pos: Vector2 = Vector2.ZERO
var _pulse_time: float = 0.0
var _slot_pop: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(356, 680)

func update_hud(
	p_data: Dictionary,
	other_data: Dictionary,
	viewed_id: String,
	active_id: String,
	multiplayer_flag: bool,
	hints: Dictionary = {}
) -> void:
	player_data = p_data
	other_player_data = other_data
	viewed_player_id = viewed_id
	active_player_id = active_id
	is_multiplayer = multiplayer_flag
	action_hints = hints
	queue_redraw()

func pop_slot(key: String) -> void:
	_slot_pop[key] = 1.0
	queue_redraw()

func get_res_slot_global_pos(res_key: String) -> Vector2:
	if _res_rects.has(res_key):
		var r: Rect2 = _res_rects[res_key]
		return global_position + r.get_center()
	return global_position + size * 0.5

func get_vital_slot_global_pos(vital_key: String) -> Vector2:
	if _vital_rects.has(vital_key):
		var r: Rect2 = _vital_rects[vital_key]
		return global_position + r.get_center()
	return global_position + Vector2(size.x * 0.5, 140.0)

func _process(delta: float) -> void:
	_pulse_time += delta
	var dirty := false
	if bool(action_hints.get("can_scout_clue", false)) or bool(action_hints.get("can_chaos_hazard", false)) or not _role_skill_rects.is_empty():
		dirty = true
	for k in _slot_pop.keys():
		var v := float(_slot_pop[k]) - delta * 4.2
		if v <= 0.0:
			_slot_pop.erase(k)
		else:
			_slot_pop[k] = v
		dirty = true
	if dirty:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		_hover_pos = mpos
		if not _dragging_res_key.is_empty():
			if mpos.distance_to(_drag_start_pos) > 10.0:
				resource_chip_drag_updated.emit(_dragging_res_key, global_position + mpos)
			return
		_update_hover_state(mpos)
		queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = event.position
		if event.pressed:
			for pid in _tab_rects.keys():
				if _tab_rects[pid].has_point(mpos):
					Sfx.play_button()
					switch_viewed_player.emit(String(pid))
					return
			for rid in _role_skill_rects.keys():
				if _role_skill_rects[rid].has_point(mpos):
					Sfx.play_button()
					role_skill_requested.emit(String(rid))
					return
			for rkey in _res_rects.keys():
				if _res_rects[rkey].has_point(mpos):
					_dragging_res_key = String(rkey)
					_drag_start_pos = mpos
					return
		else:
			if not _dragging_res_key.is_empty():
				var rk := _dragging_res_key
				_dragging_res_key = ""
				if mpos.distance_to(_drag_start_pos) > 14.0:
					resource_chip_drag_released.emit(rk, global_position + mpos)
				else:
					resource_chip_clicked.emit(rk, global_position + mpos)
				queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_res_key = ""
		_hover_tooltip_title = ""
		_hover_tooltip_body = ""
		queue_redraw()

func _update_hover_state(mpos: Vector2) -> void:
	_hover_res_key = ""
	_hover_tooltip_title = ""
	_hover_tooltip_body = ""

	for rkey in _res_rects.keys():
		if _res_rects[rkey].has_point(mpos):
			_hover_res_key = String(rkey)
			return

	var role_rects: Dictionary = get_meta("role_rects", {})
	for rid in role_rects.keys():
		if role_rects[rid].has_point(mpos):
			var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
			if not rdef.is_empty():
				_hover_tooltip_title = String(rdef.get("name", rid))
				var ui_t: Dictionary = rdef.get("uiText", {})
				var lines: Array[String] = []
				if not String(ui_t.get("passiveText", "")).is_empty():
					lines.append("常驻：" + String(ui_t["passiveText"]))
				if not String(ui_t.get("actionText", "")).is_empty():
					lines.append("每日技能：" + String(ui_t["actionText"]))
				if not String(rdef.get("quote", "")).is_empty():
					lines.append(String(rdef["quote"]))
				_hover_tooltip_body = "\n".join(lines)
			return

	var talent_rects: Dictionary = get_meta("talent_rects", {})
	for tid in talent_rects.keys():
		if talent_rects[tid].has_point(mpos):
			var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
			if not tdef.is_empty():
				_hover_tooltip_title = "天赋 · " + String(tdef.get("name", tid))
				var ui_t2: Dictionary = tdef.get("uiText", {})
				_hover_tooltip_body = String(ui_t2.get("effectText", ""))
			return

func _draw() -> void:
	var w := size.x
	var h := size.y
	_res_rects.clear()
	_vital_rects.clear()
	_role_skill_rects.clear()
	_tab_rects.clear()
	var role_rects := {}
	var talent_rects := {}

	# 底层厚实临床监护仪外框与柔和阴影
	draw_rect(Rect2(4, 6, w, h), Color(0.04, 0.08, 0.12, 0.18), true)
	draw_rect(Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, true)
	draw_rect(Rect2(0, 0, w, h), GameDB.COL_LINE, false, 1.5)

	var y := 0.0
	# 1. 深石板顶部锚点栏
	var head_h := 72.0 if is_multiplayer else 48.0
	draw_rect(Rect2(0, 0, w, head_h), GameDB.COL_SLATE_DARK, true)
	draw_line(Vector2(0, head_h), Vector2(w, head_h), Color("#2bb7b0"), 2.0)

	var p_name := String(player_data.get("name", "51号病患"))
	var is_first := bool(player_data.get("isFirstPlayer", true))
	var fp_tex := GameDB.get_icon("res_firstPlayer")
	var x_cursor := 12.0
	if is_first and fp_tex != null:
		draw_texture_rect(fp_tex, Rect2(x_cursor, 11, 26, 21), false)
		x_cursor += 32.0
	draw_string(GameDB.font_bold, Vector2(x_cursor, 28), p_name, HORIZONTAL_ALIGNMENT_LEFT, 200, 16, Color("#f8fafc"))

	var status_str := "行动中" if viewed_player_id == active_player_id else "观察视角"
	if bool(player_data.get("passedToday", false)):
		status_str = "今日已歇息"
	var st_col := Color("#2dd4bf") if viewed_player_id == active_player_id else Color("#94a3b8")
	draw_string(GameDB.font_bold, Vector2(w - 98, 27), status_str, HORIZONTAL_ALIGNMENT_RIGHT, 86, 13, st_col)

	if is_multiplayer:
		var t1 := Rect2(10, 42, (w - 26) * 0.5, 24)
		var t2 := Rect2(16 + (w - 26) * 0.5, 42, (w - 26) * 0.5, 24)
		_tab_rects["p1"] = t1
		_tab_rects["p2"] = t2
		for pid: String in ["p1", "p2"]:
			var tr: Rect2 = _tab_rects[pid]
			var sel: bool = viewed_player_id == pid
			draw_rect(tr, Color("#138784") if sel else Color("#1e303c"), true)
			draw_rect(tr, Color("#5eead4") if sel else Color("#334c5e"), false, 1.0)
			var lbl := "我方面板" if pid == "p1" else ("对手 · 体力%d 理智%d" % [
				int(other_player_data.get("resources", {}).get("stamina", 0)) if viewed_player_id == "p1" else int(player_data.get("resources", {}).get("stamina", 0)),
				int(other_player_data.get("sanity", 0)) if viewed_player_id == "p1" else int(player_data.get("sanity", 0))
			])
			draw_string(GameDB.font_sans, Vector2(tr.position.x + 8, tr.position.y + 17), lbl, HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 12, 12, Color("#ffffff") if sel else Color("#cbd5e1"))

	y = head_h + 8.0

	# 2. 角色与天赋临床标签栏
	var role_ids: Array = player_data.get("roleIds", [])
	var talent_ids: Array = player_data.get("talentIds", [])
	var used_role_skills: Array = player_data.get("usedRoleActionsToday", [])
	var rx := 10.0
	for rid_v in role_ids:
		var rid := String(rid_v)
		var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
		var rname := String(rdef.get("name", rid))
		var has_act := rdef.has("roleAction") or rdef.has("activeAction")
		var can_act := has_act and (not used_role_skills.has(rid)) and viewed_player_id == active_player_id and not bool(player_data.get("passedToday", false))
		var rw := (w - 26.0) if role_ids.size() <= 1 else (w - 26.0) * 0.49
		var rrect := Rect2(rx, y, rw, 30)
		role_rects[rid] = rrect
		draw_rect(rrect, Color("#e6eff5"), true)
		draw_rect(rrect, GameDB.COL_TEAL_PRIMARY if can_act else Color("#b5c6d4"), false, 1.2)
		draw_string(GameDB.font_bold, Vector2(rrect.position.x + 8, rrect.position.y + 20), rname, HORIZONTAL_ALIGNMENT_LEFT, rw - (66.0 if has_act else 12.0), 13, GameDB.COL_INK)
		if has_act:
			var sbtn := Rect2(rrect.end.x - 58, rrect.position.y + 4, 52, 22)
			if can_act:
				_role_skill_rects[rid] = sbtn
				var glow := 0.75 + 0.25 * sin(_pulse_time * 5.0)
				draw_rect(sbtn, Color(0.07, 0.53, 0.51, glow), true)
				draw_string(GameDB.font_bold, Vector2(sbtn.position.x + 10, sbtn.position.y + 16), "发动", HORIZONTAL_ALIGNMENT_LEFT, 40, 12, Color("#ffffff"))
			else:
				draw_rect(sbtn, Color("#cbd5e1"), true)
				draw_string(GameDB.font_sans, Vector2(sbtn.position.x + 6, sbtn.position.y + 16), "已用", HORIZONTAL_ALIGNMENT_LEFT, 44, 11, Color("#64748b"))
		rx += rw + 6.0
	if not role_ids.is_empty():
		y += 35.0

	if not talent_ids.is_empty():
		var tx := 10.0
		var tw_each := (w - 20.0 - float(maxi(0, talent_ids.size() - 1)) * 6.0) / float(maxi(1, talent_ids.size()))
		for tid_v in talent_ids:
			var tid := String(tid_v)
			var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
			var tname := String(tdef.get("name", tid))
			var trect := Rect2(tx, y, tw_each, 24)
			talent_rects[tid] = trect
			draw_rect(trect, Color("#edf2f7"), true)
			draw_rect(trect, Color("#cbd5e1"), false, 1.0)
			draw_string(GameDB.font_sans, Vector2(tx + 7, y + 17), "天赋 · " + tname, HORIZONTAL_ALIGNMENT_LEFT, tw_each - 12, 12, GameDB.COL_TEXT)
			tx += tw_each + 6.0
		y += 30.0

	set_meta("role_rects", role_rects)
	set_meta("talent_rects", talent_rects)

	# 3. 核心三项体征：实验价值 + 理智条 + 羁绊条
	var exp_val := int(player_data.get("expValue", 20))
	var sanity_val := int(player_data.get("sanity", 70))
	var bond_val := int(player_data.get("bond", 25))
	var attrs: Dictionary = player_data.get("attributes", {})
	var physique_val := int(attrs.get("physique", 0))

	var v_box := Rect2(10, y, w - 20, 88)
	draw_rect(v_box, Color("#111e27"), true)
	draw_rect(v_box, Color("#2b4252"), false, 1.2)

	# 左块：实验价值大徽章
	var exp_rect := Rect2(16, y + 8, 98, 72)
	_vital_rects["expValue"] = exp_rect
	draw_rect(exp_rect, Color("#192c38"), true)
	draw_rect(exp_rect, Color("#2bb7b0"), false, 1.0)
	var exp_tex := GameDB.get_res_icon("expValue")
	if exp_tex != null:
		draw_texture_rect(exp_tex, Rect2(exp_rect.position.x + 8, exp_rect.position.y + 7, 26, 21), false)
	draw_string(GameDB.font_sans, Vector2(exp_rect.position.x + 37, exp_rect.position.y + 22), "实验价值", HORIZONTAL_ALIGNMENT_LEFT, 58, 12, Color("#94a3b8"))
	draw_string(GameDB.font_num, Vector2(exp_rect.position.x + 12, exp_rect.position.y + 52), str(exp_val), HORIZONTAL_ALIGNMENT_LEFT, 80, 24, Color("#f8fafc"))
	draw_string(GameDB.font_sans, Vector2(exp_rect.position.x + 10, exp_rect.position.y + 67), "每晚体力 +%d" % maxi(0, exp_val + physique_val), HORIZONTAL_ALIGNMENT_LEFT, 84, 11, Color("#5eead4"))

	# 右上：理智条
	var san_rect := Rect2(122, y + 10, w - 138, 32)
	_vital_rects["sanity"] = san_rect
	var san_ratio := clampf(float(sanity_val) / 100.0, 0.0, 1.0)
	var is_mad := sanity_val <= 0
	var san_icon := GameDB.get_res_icon("sanity")
	if san_icon != null:
		draw_texture_rect(san_icon, Rect2(san_rect.position.x, san_rect.position.y, 18, 18), false)
	draw_string(GameDB.font_bold, Vector2(san_rect.position.x + 22, san_rect.position.y + 14), "理智" + (" · 疯狂" if is_mad else ""), HORIZONTAL_ALIGNMENT_LEFT, 95, 13, Color("#fb7185") if is_mad else Color("#e2e8f0"))
	draw_string(GameDB.font_num, Vector2(san_rect.end.x - 68, san_rect.position.y + 14), "%d / 100" % sanity_val, HORIZONTAL_ALIGNMENT_RIGHT, 68, 13, Color("#5eead4"))
	var bar_bg1 := Rect2(san_rect.position.x, san_rect.position.y + 20, san_rect.size.x, 8)
	draw_rect(bar_bg1, Color("#091117"), true)
	draw_rect(Rect2(bar_bg1.position, Vector2(bar_bg1.size.x * san_ratio, 8)), Color("#e11d48") if sanity_val < 20 else Color("#14b8a6"), true)

	# 右下：羁绊条
	var bond_rect := Rect2(122, y + 48, w - 138, 32)
	_vital_rects["bond"] = bond_rect
	var bond_ratio := clampf(float(bond_val) / 100.0, 0.0, 1.0)
	var bond_icon := GameDB.get_res_icon("bond")
	if bond_icon != null:
		draw_texture_rect(bond_icon, Rect2(bond_rect.position.x, bond_rect.position.y, 18, 18), false)
	draw_string(GameDB.font_bold, Vector2(bond_rect.position.x + 22, bond_rect.position.y + 14), "羁绊" + (" · 疏离" if bond_val <= 0 else ""), HORIZONTAL_ALIGNMENT_LEFT, 95, 13, Color("#f472b6") if bond_val > 0 else Color("#94a3b8"))
	draw_string(GameDB.font_num, Vector2(bond_rect.end.x - 68, bond_rect.position.y + 14), "%d / 100" % bond_val, HORIZONTAL_ALIGNMENT_RIGHT, 68, 13, Color("#f9a8d4"))
	var bar_bg2 := Rect2(bond_rect.position.x, bond_rect.position.y + 20, bond_rect.size.x, 8)
	draw_rect(bar_bg2, Color("#091117"), true)
	draw_rect(Rect2(bar_bg2.position, Vector2(bar_bg2.size.x * bond_ratio, 8)), Color("#ec4899"), true)

	y += 96.0

	# 4. 六门「临床属性产能 → 现存资源库存」双层交互槽
	draw_string(GameDB.font_bold, Vector2(12, y + 14), "日常属性产出与现存库存", HORIZONTAL_ALIGNMENT_LEFT, 200, 12, GameDB.COL_MUTED)
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	draw_string(GameDB.font_sans, Vector2(w - 150, y + 14), "抵扣汇率 异能=%d 信任=%d" % [psy_rate, trust_rate], HORIZONTAL_ALIGNMENT_RIGHT, 140, 11, GameDB.COL_MUTED)
	y += 20.0

	var resources: Dictionary = player_data.get("resources", {})
	var row_h := 44.0
	for i in range(6):
		var akey: String = GameDB.ATTR_ORDER[i]
		var rkey: String = GameDB.RES_ORDER[i]
		var aval := int(attrs.get(akey, 0))
		var rval := int(resources.get(rkey, 0))
		var pop_v := float(_slot_pop.get(rkey, 0.0))

		var rrect := Rect2(10, y, w - 20, row_h - 4.0)
		_res_rects[rkey] = rrect

		var is_hov := _hover_res_key == rkey
		var actionable := false
		var badge_txt := ""
		if rkey == "clue" and bool(action_hints.get("can_scout_clue", false)):
			actionable = true
			badge_txt = "探路"
		elif rkey == "hazard" and bool(action_hints.get("can_chaos_hazard", false)):
			actionable = true
			badge_txt = "引爆"
		elif (rkey == "opp" or rkey == "trust") and bool(action_hints.get("can_visit_any", false)) and rval > 0:
			actionable = true
			badge_txt = "可外出"

		var row_bg := Color("#ffffff") if not is_hov else Color("#eef7fa")
		draw_rect(rrect, row_bg, true)
		var b_col := GameDB.res_color(rkey) if (is_hov or actionable) else Color("#cdd8e2")
		draw_rect(rrect, b_col, false, 1.6 if (is_hov or actionable or pop_v > 0.0) else 1.0)

		# 左半：深石板临床监护仪刻度属性盒
		var attr_box := Rect2(rrect.position.x + 5, rrect.position.y + 5, 128, rrect.size.y - 10)
		draw_rect(attr_box, Color("#13212b"), true)
		draw_rect(attr_box, Color("#334a5c"), false, 1.0)
		var sign_s := ("+%d" % aval) if aval >= 0 else str(aval)
		draw_string(GameDB.font_sans, Vector2(attr_box.position.x + 8, attr_box.position.y + 20), GameDB.attr_label(akey), HORIZONTAL_ALIGNMENT_LEFT, 52, 13, Color("#cbd5e1"))
		draw_string(GameDB.font_num, Vector2(attr_box.end.x - 54, attr_box.position.y + 21), sign_s + "/夜", HORIZONTAL_ALIGNMENT_RIGHT, 48, 13, Color("#fca5a5") if aval < 0 else Color("#f8fafc"))

		# 中间流向箭头
		var arr_tex := GameDB.get_icon("action_arrow")
		if arr_tex != null:
			draw_texture_rect(arr_tex, Rect2(attr_box.end.x + 8, rrect.position.y + 13, 18, 13), false)

		# 右半：现存库存图标 + 数值 + 快捷动作胶囊
		var r_icon := GameDB.get_res_icon(rkey)
		var icon_sz := 24.0 + pop_v * 6.0
		if r_icon != null:
			draw_texture_rect(r_icon, Rect2(attr_box.end.x + 33 - pop_v * 3.0, rrect.position.y + 8 - pop_v * 3.0, icon_sz, icon_sz), false)
		draw_string(GameDB.font_sans, Vector2(attr_box.end.x + 62, rrect.position.y + 25), GameDB.res_label(rkey), HORIZONTAL_ALIGNMENT_LEFT, 56, 13, GameDB.COL_TEXT)

		if not badge_txt.is_empty():
			var pulse_a := 0.78 + 0.22 * sin(_pulse_time * 5.2)
			var pill_c := GameDB.res_color(rkey)
			pill_c.a = pulse_a
			var prect := Rect2(rrect.end.x - 94, rrect.position.y + 9, 44, 22)
			draw_rect(prect, pill_c, true)
			draw_string(GameDB.font_bold, Vector2(prect.position.x + 6, prect.position.y + 16), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, 36, 11, Color("#ffffff"))

		draw_string(GameDB.font_num, Vector2(rrect.end.x - 48, rrect.position.y + 27), str(rval), HORIZONTAL_ALIGNMENT_RIGHT, 40, 19, GameDB.COL_INK)
		y += row_h

	y += 4.0

	# 5. 底部 12 类标志零值降噪统计矩阵（6 × 2）
	draw_string(GameDB.font_bold, Vector2(12, y + 13), "在场标志统计", HORIZONTAL_ALIGNMENT_LEFT, 160, 12, GameDB.COL_MUTED)
	var hand_cnt := int(player_data.get("hand", []).size())
	draw_string(GameDB.font_sans, Vector2(w - 110, y + 13), "当前手牌 %d 张" % hand_cnt, HORIZONTAL_ALIGNMENT_RIGHT, 98, 12, GameDB.COL_TEAL_PRIMARY)
	y += 18.0

	var tag_counts: Dictionary = player_data.get("tagCounts", {})
	var cols := 6
	var cell_w := (w - 20.0) / float(cols)
	var cell_h := 34.0
	for idx in range(GameDB.TAG_ORDER.size()):
		var tkey: String = GameDB.TAG_ORDER[idx]
		var cnt := int(tag_counts.get(tkey, 0))
		var cx := 10.0 + float(idx % cols) * cell_w
		var cy := y + float(idx / cols) * (cell_h + 4.0)
		var crect := Rect2(cx + 1.5, cy, cell_w - 3.0, cell_h)
		var active_tag := cnt > 0
		draw_rect(crect, Color("#ffffff") if active_tag else Color(0.91, 0.94, 0.96, 0.55), true)
		draw_rect(crect, Color("#94a3b8") if active_tag else Color(0.82, 0.86, 0.90, 0.5), false, 1.0)
		var t_tex := GameDB.get_tag_icon(tkey)
		var modulate_c := Color(1, 1, 1, 1) if active_tag else Color(1, 1, 1, 0.24)
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(crect.position.x + 5, crect.position.y + 6, 22, 22), false, modulate_c)
		draw_string(
			GameDB.font_num,
			Vector2(crect.position.x + 29, crect.position.y + 23),
			str(cnt),
			HORIZONTAL_ALIGNMENT_LEFT,
			24,
			14,
			GameDB.COL_INK if active_tag else Color(0.55, 0.62, 0.68, 0.45)
		)

	# 悬停角色/天赋详情浮层
	if not _hover_tooltip_title.is_empty():
		_draw_floating_tooltip(_hover_pos + Vector2(18, 12), _hover_tooltip_title, _hover_tooltip_body)

func _draw_floating_tooltip(pos: Vector2, title: String, body: String) -> void:
	var box_w := 280.0
	var tp := TextParagraph.new()
	tp.width = box_w - 24.0
	tp.add_string(body, GameDB.font_sans, 13)
	var box_h := 40.0 + tp.get_size().y + 12.0
	var bx := clampf(pos.x, 8.0, 1920.0 - box_w - 16.0)
	var by := clampf(pos.y, 8.0, 980.0 - box_h)
	var r := Rect2(bx, by, box_w, box_h)
	draw_rect(r, Color(0.06, 0.11, 0.15, 0.96), true)
	draw_rect(r, Color("#2bb7b0"), false, 1.4)
	draw_string(GameDB.font_bold, Vector2(bx + 12, by + 24), title, HORIZONTAL_ALIGNMENT_LEFT, box_w - 24, 14, Color("#5eead4"))
	tp.draw(get_canvas_item(), Vector2(bx + 12, by + 34), Color("#e2e8f0"))
