class_name PlayerMonitorHud
extends Control

## 左侧圣心医院病患临床监护面板（圆角独立舱体 · 344 × 724）
## 集成：角色实绘肖像框与主动技能键、天赋胶囊、今日外出配额、核心三体征舱、六门属性产能与库存筹码槽、12标志减费统计栏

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
	clip_contents = false
	custom_minimum_size = Vector2(344, 724)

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
	return global_position + Vector2(size.x * 0.5, 168.0)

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
					resource_chip_drag_started.emit(_dragging_res_key, global_position + mpos)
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
					lines.append("常驻能力：" + String(ui_t["passiveText"]))
				if not String(ui_t.get("actionText", "")).is_empty():
					lines.append("每日技能：" + String(ui_t["actionText"]))
				if not String(rdef.get("quote", "")).is_empty():
					lines.append("「" + String(rdef["quote"]) + "」")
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

func _compute_tag_discounts() -> Dictionary:
	var disc := {}
	for rid_v in player_data.get("roleIds", []):
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
		var pas: Dictionary = rdef.get("passive", {})
		for tk in pas.get("tagCostDiscounts", {}).keys():
			disc[String(tk)] = int(disc.get(String(tk), 0)) + int(pas["tagCostDiscounts"][tk])
		for any_it in pas.get("anyTagDiscounts", []):
			var amt_r := int(any_it.get("amount", 0))
			for tk_a in any_it.get("tags", []):
				disc[String(tk_a)] = int(disc.get(String(tk_a), 0)) + amt_r
	for cid_v in player_data.get("inPlayBlues", []):
		var cdef: Dictionary = GameDB.cards_by_id.get(String(cid_v), {})
		var bpas: Dictionary = cdef.get("passive", cdef.get("bluePassive", {}))
		for tk2 in bpas.get("tagCostDiscounts", {}).keys():
			disc[String(tk2)] = int(disc.get(String(tk2), 0)) + int(bpas["tagCostDiscounts"][tk2])
		for any_it2 in bpas.get("anyTagDiscounts", []):
			var amt_b := int(any_it2.get("amount", 0))
			for tk_b in any_it2.get("tags", []):
				disc[String(tk_b)] = int(disc.get(String(tk_b), 0)) + amt_b
	return disc

func _draw() -> void:
	var w := size.x
	var h := size.y
	_res_rects.clear()
	_vital_rects.clear()
	_role_skill_rects.clear()
	_tab_rects.clear()
	var role_rects := {}
	var talent_rects := {}

	# 1. 圆角临床监护舱底板
	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, Color("#b9c9d6"), 14, 14, 0.20, 1)

	# 顶部深石板档案头盖（带立绘肖像框）
	var head_h := 134.0 if is_multiplayer else 108.0
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = Color("#0d1821")
	head_sb.corner_radius_top_left = 14
	head_sb.corner_radius_top_right = 14
	head_sb.border_width_bottom = 2
	head_sb.border_color = Color("#2bb7b0")
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(0, 0, w, head_h))

	var role_ids: Array = player_data.get("roleIds", [])
	var talent_ids: Array = player_data.get("talentIds", [])
	var used_role_skills: Array = player_data.get("usedRoleActionsToday", [])
	var primary_rid := String(role_ids[0]) if not role_ids.is_empty() else "R01"

	# 左侧角色实绘肖像框
	var port_rect := Rect2(12, 12, 68, 68)
	GameDB.draw_pill(self, port_rect, Color("#152836"), Color("#2dd4bf"), 2, 10)
	var port_tex := GameDB.get_role_portrait(primary_rid)
	if port_tex != null:
		draw_texture_rect(port_tex, Rect2(14, 14, 64, 64), false)
	role_rects[primary_rid] = port_rect

	# 右侧病患名称、状态与角色主动技能键
	var p_name := String(player_data.get("name", "51号病患"))
	var is_first := bool(player_data.get("isFirstPlayer", true))
	var x_cur := 90.0
	if is_first:
		var fp_tex := GameDB.get_icon("res_firstPlayer")
		if fp_tex != null:
			draw_texture_rect(fp_tex, Rect2(x_cur, 12, 20, 16), false)
			x_cur += 24.0
	draw_string(GameDB.font_bold, Vector2(x_cur, 26), p_name, HORIZONTAL_ALIGNMENT_LEFT, 146, 15, Color("#f8fafc"))

	var status_str := "行动中" if viewed_player_id == active_player_id else "观察中"
	if bool(player_data.get("passedToday", false)):
		status_str = "已熄灯"
	var st_pill := Rect2(w - 72, 10, 60, 22)
	var st_act := viewed_player_id == active_player_id and not bool(player_data.get("passedToday", false))
	GameDB.draw_pill(self, st_pill, Color("#0f5e5b") if st_act else Color("#1e303e"), Color("#46d6c9") if st_act else Color("#334c5e"), 1, 11)
	draw_string(GameDB.font_bold, Vector2(st_pill.position.x, st_pill.position.y + 15), status_str, HORIZONTAL_ALIGNMENT_CENTER, 60, 11, Color("#5eead4") if st_act else Color("#94a3b8"))

	# 角色名与每日主动技能按钮
	var ry := 36.0
	for idx_r in range(mini(2, role_ids.size())):
		var rid := String(role_ids[idx_r])
		var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
		var rname := String(rdef.get("name", rid))
		var has_act := rdef.has("roleAction") or rdef.has("activeAction")
		var can_act := has_act and (not used_role_skills.has(rid)) and st_act
		var r_bar := Rect2(90, ry, w - 102, 22)
		role_rects[rid] = r_bar
		draw_string(GameDB.font_bold, Vector2(90, ry + 16), rname, HORIZONTAL_ALIGNMENT_LEFT, 168, 12, Color("#cbd5e1") if idx_r > 0 else Color("#5eead4"))
		if has_act:
			var sbtn := Rect2(w - 74, ry + 1, 62, 20)
			if can_act:
				_role_skill_rects[rid] = sbtn
				var glow := 0.80 + 0.20 * sin(_pulse_time * 5.0)
				GameDB.draw_pill(self, sbtn, Color(0.08, 0.58, 0.55, glow), Color("#5eead4"), 1, 10)
				draw_string(GameDB.font_bold, Vector2(sbtn.position.x, sbtn.position.y + 14), "发动技能", HORIZONTAL_ALIGNMENT_CENTER, 62, 10, Color("#ffffff"))
			else:
				GameDB.draw_pill(self, sbtn, Color("#1b2c38"), Color("#2c4354"), 1, 10)
				draw_string(GameDB.font_sans, Vector2(sbtn.position.x, sbtn.position.y + 14), "今日已用", HORIZONTAL_ALIGNMENT_CENTER, 62, 10, Color("#64748b"))
		ry += 22.0

	# 天赋胶囊条 + 今日外出配额提示
	var ty_pill := 84.0
	var tx_pill := 12.0
	for tid_v in talent_ids:
		var tid := String(tid_v)
		var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
		var tname := String(tdef.get("name", tid))
		var tw_p := minf(132.0, GameDB.font_sans.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 24.0)
		var trect := Rect2(tx_pill, ty_pill, tw_p, 19)
		talent_rects[tid] = trect
		GameDB.draw_pill(self, trect, Color("#172a38"), Color("#2f4b5e"), 1, 9)
		draw_string(GameDB.font_sans, Vector2(trect.position.x, trect.position.y + 14), tname, HORIZONTAL_ALIGNMENT_CENTER, tw_p, 10, Color("#cbd5e1"))
		tx_pill += tw_p + 5.0

	var auto_used := int(player_data.get("autonomyUsedToday", 0))
	var auto_lim := int(action_hints.get("autonomy_limit", 2))
	var auto_txt := "外出 %d/%d" % [auto_used, auto_lim]
	draw_string(GameDB.font_sans, Vector2(w - 82, ty_pill + 14), auto_txt, HORIZONTAL_ALIGNMENT_RIGHT, 70, 11, Color("#94a3b8"))

	if is_multiplayer:
		var t1 := Rect2(12, 106, (w - 30) * 0.5, 22)
		var t2 := Rect2(18 + (w - 30) * 0.5, 106, (w - 30) * 0.5, 22)
		_tab_rects["p1"] = t1
		_tab_rects["p2"] = t2
		for pid_s: String in ["p1", "p2"]:
			var tr: Rect2 = _tab_rects[pid_s]
			var sel: bool = viewed_player_id == pid_s
			GameDB.draw_pill(self, tr, Color("#118480") if sel else Color("#182b38"), Color("#5eead4") if sel else Color("#2d4556"), 1, 7)
			var opp_ref := other_player_data if viewed_player_id == "p1" else player_data
			var lbl := "我方病历" if pid_s == "p1" else ("对方 · 体力%d 理智%d" % [
				int(opp_ref.get("resources", {}).get("stamina", 0)),
				int(opp_ref.get("sanity", 0))
			])
			draw_string(GameDB.font_sans, Vector2(tr.position.x, tr.position.y + 15), lbl, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 11, Color("#ffffff") if sel else Color("#cbd5e1"))

	set_meta("role_rects", role_rects)
	set_meta("talent_rects", talent_rects)

	var y := head_h + 10.0

	# 2. 核心三项体征圆角深色舱（实验价值 + 理智 + 羁绊）
	var exp_val := int(player_data.get("expValue", 20))
	var sanity_val := int(player_data.get("sanity", 70))
	var bond_val := int(player_data.get("bond", 25))
	var attrs: Dictionary = player_data.get("attributes", {})
	var physique_val := int(attrs.get("physique", 0))

	var v_box := Rect2(12, y, w - 24, 86)
	GameDB.draw_pill(self, v_box, Color("#101e28"), Color("#294152"), 1, 11)

	var exp_rect := Rect2(18, y + 7, 96, 72)
	_vital_rects["expValue"] = exp_rect
	GameDB.draw_pill(self, exp_rect, Color("#182d3b"), Color("#2bb7b0"), 1, 9)
	var exp_tex := GameDB.get_res_icon("expValue")
	if exp_tex != null:
		draw_texture_rect(exp_tex, Rect2(exp_rect.position.x + 8, exp_rect.position.y + 7, 22, 18), false)
	draw_string(GameDB.font_sans, Vector2(exp_rect.position.x + 33, exp_rect.position.y + 20), "实验价值", HORIZONTAL_ALIGNMENT_LEFT, 58, 11, Color("#94a3b8"))
	draw_string(GameDB.font_num, Vector2(exp_rect.position.x + 10, exp_rect.position.y + 50), str(exp_val), HORIZONTAL_ALIGNMENT_LEFT, 78, 24, Color("#f8fafc"))
	draw_string(GameDB.font_sans, Vector2(exp_rect.position.x + 10, exp_rect.position.y + 66), "每晚体力 +%d" % maxi(0, exp_val + physique_val), HORIZONTAL_ALIGNMENT_LEFT, 82, 10, Color("#5eead4"))

	var san_rect := Rect2(124, y + 10, w - 144, 31)
	_vital_rects["sanity"] = san_rect
	var san_ratio := clampf(float(sanity_val) / 100.0, 0.0, 1.0)
	var is_mad := sanity_val <= 0
	var san_icon := GameDB.get_res_icon("sanity")
	if san_icon != null:
		draw_texture_rect(san_icon, Rect2(san_rect.position.x, san_rect.position.y, 17, 17), false)
	draw_string(GameDB.font_bold, Vector2(san_rect.position.x + 21, san_rect.position.y + 13), "理智" + (" · 疯狂" if is_mad else ""), HORIZONTAL_ALIGNMENT_LEFT, 96, 12, Color("#fb7185") if is_mad else Color("#e2e8f0"))
	draw_string(GameDB.font_num, Vector2(san_rect.end.x - 68, san_rect.position.y + 13), "%d / 100" % sanity_val, HORIZONTAL_ALIGNMENT_RIGHT, 68, 12, Color("#5eead4"))
	var bar_bg1 := Rect2(san_rect.position.x, san_rect.position.y + 19, san_rect.size.x, 8)
	GameDB.draw_pill(self, bar_bg1, Color("#081016"), Color(0, 0, 0, 0), 0, 4)
	if san_ratio > 0.005:
		GameDB.draw_pill(self, Rect2(bar_bg1.position, Vector2(maxf(8.0, bar_bg1.size.x * san_ratio), 8)), Color("#e11d48") if sanity_val < 20 else Color("#14b8a6"), Color(0, 0, 0, 0), 0, 4)

	var bond_rect := Rect2(124, y + 47, w - 144, 31)
	_vital_rects["bond"] = bond_rect
	var bond_ratio := clampf(float(bond_val) / 100.0, 0.0, 1.0)
	var bond_icon := GameDB.get_res_icon("bond")
	if bond_icon != null:
		draw_texture_rect(bond_icon, Rect2(bond_rect.position.x, bond_rect.position.y, 17, 17), false)
	draw_string(GameDB.font_bold, Vector2(bond_rect.position.x + 21, bond_rect.position.y + 13), "羁绊" + (" · 疏离" if bond_val <= 0 else ""), HORIZONTAL_ALIGNMENT_LEFT, 96, 12, Color("#f472b6") if bond_val > 0 else Color("#94a3b8"))
	draw_string(GameDB.font_num, Vector2(bond_rect.end.x - 68, bond_rect.position.y + 13), "%d / 100" % bond_val, HORIZONTAL_ALIGNMENT_RIGHT, 68, 12, Color("#f9a8d4"))
	var bar_bg2 := Rect2(bond_rect.position.x, bond_rect.position.y + 19, bond_rect.size.x, 8)
	GameDB.draw_pill(self, bar_bg2, Color("#081016"), Color(0, 0, 0, 0), 0, 4)
	if bond_ratio > 0.005:
		GameDB.draw_pill(self, Rect2(bar_bg2.position, Vector2(maxf(8.0, bar_bg2.size.x * bond_ratio), 8)), Color("#ec4899"), Color(0, 0, 0, 0), 0, 4)

	y += 96.0

	# 3. 六门「属性每晚恢复 → 随身筹码」圆角交互槽
	draw_string(GameDB.font_bold, Vector2(14, y + 13), "每晚恢复与随身筹码", HORIZONTAL_ALIGNMENT_LEFT, 180, 12, GameDB.COL_MUTED)
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	draw_string(GameDB.font_sans, Vector2(w - 156, y + 13), "异能抵 %d · 信任抵 %d" % [psy_rate, trust_rate], HORIZONTAL_ALIGNMENT_RIGHT, 142, 11, GameDB.COL_MUTED)
	y += 20.0

	var resources: Dictionary = player_data.get("resources", {})
	var row_h := 45.0
	for i in range(6):
		var akey: String = GameDB.ATTR_ORDER[i]
		var rkey: String = GameDB.RES_ORDER[i]
		var aval := int(attrs.get(akey, 0))
		var rval := int(resources.get(rkey, 0))
		var pop_v := float(_slot_pop.get(rkey, 0.0))

		var rrect := Rect2(12, y, w - 24, row_h - 4.0)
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
			badge_txt = "外出"

		var row_bg := Color("#ffffff") if not is_hov else Color("#edf8fa")
		var b_col := GameDB.res_color(rkey) if (is_hov or actionable or pop_v > 0.0) else Color("#cfdbe5")
		GameDB.draw_pill(self, rrect, row_bg, b_col, 2 if (is_hov or actionable) else 1, 9)

		var attr_box := Rect2(rrect.position.x + 5, rrect.position.y + 5, 118, rrect.size.y - 10)
		GameDB.draw_pill(self, attr_box, Color("#12202a"), Color("#2c4354"), 1, 7)
		var sign_s := ("+%d" % aval) if aval >= 0 else str(aval)
		draw_string(GameDB.font_sans, Vector2(attr_box.position.x + 8, attr_box.position.y + 20), GameDB.attr_label(akey), HORIZONTAL_ALIGNMENT_LEFT, 48, 12, Color("#cbd5e1"))
		draw_string(GameDB.font_num, Vector2(attr_box.end.x - 54, attr_box.position.y + 21), sign_s + "/夜", HORIZONTAL_ALIGNMENT_RIGHT, 48, 12, Color("#fca5a5") if aval < 0 else Color("#f8fafc"))

		var arr_tex := GameDB.get_icon("action_arrow")
		if arr_tex != null:
			draw_texture_rect(arr_tex, Rect2(attr_box.end.x + 6, rrect.position.y + 14, 16, 12), false)

		var r_icon := GameDB.get_res_icon(rkey)
		var icon_sz := 23.0 + pop_v * 6.0
		if r_icon != null:
			draw_texture_rect(r_icon, Rect2(attr_box.end.x + 28 - pop_v * 3.0, rrect.position.y + 9 - pop_v * 3.0, icon_sz, icon_sz), false)
		draw_string(GameDB.font_sans, Vector2(attr_box.end.x + 56, rrect.position.y + 26), GameDB.res_label(rkey), HORIZONTAL_ALIGNMENT_LEFT, 52, 13, GameDB.COL_TEXT)

		if not badge_txt.is_empty():
			var pulse_a := 0.80 + 0.20 * sin(_pulse_time * 5.2)
			var pill_c := GameDB.res_color(rkey)
			pill_c.a = pulse_a
			var prect := Rect2(rrect.end.x - 88, rrect.position.y + 10, 42, 21)
			GameDB.draw_pill(self, prect, pill_c, Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(prect.position.x, prect.position.y + 15), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, 42, 11, Color("#ffffff"))

		draw_string(GameDB.font_num, Vector2(rrect.end.x - 46, rrect.position.y + 27), str(rval), HORIZONTAL_ALIGNMENT_RIGHT, 38, 18, GameDB.COL_INK)
		y += row_h

	y += 6.0

	# 4. 底部 12 类已唤醒印记与减耗统计矩阵（6 × 2）
	draw_string(GameDB.font_bold, Vector2(14, y + 13), "已唤醒印记", HORIZONTAL_ALIGNMENT_LEFT, 168, 12, GameDB.COL_MUTED)
	var hand_cnt := int(player_data.get("hand", []).size())
	draw_string(GameDB.font_sans, Vector2(w - 110, y + 13), "手牌 %d 张" % hand_cnt, HORIZONTAL_ALIGNMENT_RIGHT, 96, 12, GameDB.COL_TEAL_PRIMARY)
	y += 19.0

	var tag_counts: Dictionary = player_data.get("tagCounts", {})
	var tag_disc := _compute_tag_discounts()
	var cols := 6
	var cell_w := (w - 24.0) / float(cols)
	var cell_h := 36.0
	for idx in range(GameDB.TAG_ORDER.size()):
		var tkey: String = GameDB.TAG_ORDER[idx]
		var cnt := int(tag_counts.get(tkey, 0))
		var d_val := int(tag_disc.get(tkey, 0))
		var cx := 12.0 + float(idx % cols) * cell_w
		var cy := y + float(idx / cols) * (cell_h + 5.0)
		var crect := Rect2(cx + 1.5, cy, cell_w - 3.0, cell_h)
		var active_tag := cnt > 0 or d_val > 0
		var c_bg := Color("#ffffff") if active_tag else Color(0.91, 0.94, 0.96, 0.55)
		var c_bd := Color("#10b981") if d_val > 0 else (Color("#94a3b8") if active_tag else Color(0.80, 0.85, 0.90, 0.5))
		GameDB.draw_pill(self, crect, c_bg, c_bd, 1, 7)

		var t_tex := GameDB.get_tag_icon(tkey)
		var modulate_c := Color(1, 1, 1, 1) if active_tag else Color(1, 1, 1, 0.24)
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(crect.position.x + 5, crect.position.y + 7, 21, 21), false, modulate_c)
		draw_string(
			GameDB.font_num,
			Vector2(crect.position.x + 28, crect.position.y + 24),
			str(cnt),
			HORIZONTAL_ALIGNMENT_LEFT,
			22,
			14,
			GameDB.COL_INK if active_tag else Color(0.55, 0.62, 0.68, 0.45)
		)
		if d_val > 0:
			var dbadge := Rect2(crect.end.x - 22, crect.position.y - 3, 22, 14)
			GameDB.draw_pill(self, dbadge, Color("#059669"), Color(0, 0, 0, 0), 0, 7)
			draw_string(GameDB.font_num, Vector2(dbadge.position.x, dbadge.position.y + 11), "-%d" % d_val, HORIZONTAL_ALIGNMENT_CENTER, 22, 9, Color("#ffffff"))

	# 悬停角色肖像或天赋胶囊浮窗
	if not _hover_tooltip_title.is_empty():
		_draw_floating_tooltip(_hover_pos + Vector2(20, 10), _hover_tooltip_title, _hover_tooltip_body)

func _draw_floating_tooltip(pos: Vector2, title: String, body: String) -> void:
	var box_w := 296.0
	var tp := TextParagraph.new()
	tp.width = box_w - 28.0
	tp.add_string(body, GameDB.font_sans, 13)
	var box_h := 44.0 + tp.get_size().y + 14.0
	var bx := clampf(pos.x, 8.0, 1920.0 - box_w - 16.0)
	var by := clampf(pos.y, 8.0, 980.0 - box_h)
	var r := Rect2(bx, by, box_w, box_h)
	GameDB.draw_panel_pod(self, r, Color(0.05, 0.10, 0.14, 0.97), Color("#2dd4bf"), 10, 14, 0.42, 1)
	draw_string(GameDB.font_bold, Vector2(bx + 14, by + 25), title, HORIZONTAL_ALIGNMENT_LEFT, box_w - 28, 14, Color("#5eead4"))
	tp.draw(get_canvas_item(), Vector2(bx + 14, by + 36), Color("#e2e8f0"))
