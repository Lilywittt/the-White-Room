class_name RightTacticalRail
extends Control

## 右侧战术行动与实体牌叠操控舱（圆角独立舱体 · 344 × 724）
## 与左侧病患监护舱严格对称，集成：里程碑奖项速览卡、5 项圆角标准行动键、3D 叠层牌堆与回收槽、床头熄灯开关

signal standard_action_clicked(action_key: String)
signal open_milestones_drawer()
signal open_discard_viewer()
signal pass_turn_clicked()

var milestones_summary: Array = []
var awards_summary: Array = []
var std_actions: Array = []
var deck_count: int = 0
var discard_count: int = 0
var event_count: int = 0
var can_pass: bool = true
var actions_taken_in_turn: int = 0
var unused_opp_count: int = 0
var madness_active: bool = false
var shred_hovered: bool = false

var _std_rects: Dictionary = {}
var _shred_rect: Rect2 = Rect2()
var _deck_rect: Rect2 = Rect2()
var _discard_rect: Rect2 = Rect2()
var _pass_rect: Rect2 = Rect2()
var _ms_plaque_rect: Rect2 = Rect2()
var _hover_key: String = ""
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(344, 724)

func sync_rail(data: Dictionary) -> void:
	milestones_summary = data.get("milestones", [])
	awards_summary = data.get("awards", [])
	std_actions = data.get("std_actions", [])
	deck_count = int(data.get("deck_count", 0))
	discard_count = int(data.get("discard_count", 0))
	event_count = int(data.get("event_count", 0))
	can_pass = bool(data.get("can_pass", true))
	actions_taken_in_turn = int(data.get("actions_taken_in_turn", 0))
	unused_opp_count = int(data.get("unused_opp", 0))
	madness_active = bool(data.get("madness", false))
	queue_redraw()

func set_shred_hovered(flag: bool) -> void:
	if shred_hovered != flag:
		shred_hovered = flag
		queue_redraw()

func get_deck_global_pos() -> Vector2:
	return global_position + _deck_rect.get_center()

func get_discard_global_pos() -> Vector2:
	return global_position + _discard_rect.get_center()

func get_shred_global_rect() -> Rect2:
	return Rect2(global_position + _shred_rect.position, _shred_rect.size)

func _process(delta: float) -> void:
	_pulse_t += delta
	if madness_active or shred_hovered or actions_taken_in_turn >= 1:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var hk := ""
		if _ms_plaque_rect.has_point(mpos):
			hk = "ms_plaque"
		elif _pass_rect.has_point(mpos):
			hk = "pass"
		elif _discard_rect.has_point(mpos):
			hk = "discard_view"
		elif _shred_rect.has_point(mpos):
			hk = "shred"
		else:
			for ak in _std_rects.keys():
				if _std_rects[ak].has_point(mpos):
					hk = "std:" + String(ak)
					break
		if hk != _hover_key:
			_hover_key = hk
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _ms_plaque_rect.has_point(mpos):
			Sfx.play_button()
			open_milestones_drawer.emit()
			return
		if _discard_rect.has_point(mpos):
			Sfx.play_button()
			open_discard_viewer.emit()
			return
		if _shred_rect.has_point(mpos):
			Sfx.play_button()
			standard_action_clicked.emit("discard_card")
			return
		if _pass_rect.has_point(mpos):
			if can_pass:
				Sfx.play_button()
				pass_turn_clicked.emit()
			else:
				Sfx.play_error()
			return
		for item in std_actions:
			var ak := String(item.get("key", ""))
			if _std_rects.has(ak) and _std_rects[ak].has_point(mpos):
				if bool(item.get("ok", false)):
					Sfx.play_button()
					standard_action_clicked.emit(ak)
				else:
					Sfx.play_error()
				return

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_key = ""
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	_std_rects.clear()

	# 圆角独立舱体底板
	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, Color("#b9c9d6"), 14, 14, 0.20, 1)

	# 顶部深石板头盖
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = Color("#0d1821")
	head_sb.corner_radius_top_left = 14
	head_sb.corner_radius_top_right = 14
	head_sb.border_width_bottom = 2
	head_sb.border_color = Color("#2bb7b0")
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(0, 0, w, 46))

	draw_string(GameDB.font_bold, Vector2(16, 29), "病房日常行动", HORIZONTAL_ALIGNMENT_LEFT, 220, 15, Color("#f8fafc"))
	if madness_active:
		draw_string(GameDB.font_bold, Vector2(w - 138, 29), "失常 · 仅限日常行动", HORIZONTAL_ALIGNMENT_RIGHT, 124, 11, Color("#fb7185"))

	var y := 56.0

	# 1. 里程碑与奖项圆角速览卡
	_ms_plaque_rect = Rect2(12, y, w - 24, 92)
	var ms_hov := _hover_key == "ms_plaque"
	var claimed_cnt := 0
	var ready_cnt := 0
	for m in milestones_summary:
		if not String(m.get("claimed_by", "")).is_empty():
			claimed_cnt += 1
		elif bool(m.get("can_claim", false)):
			ready_cnt += 1
	var funded_cnt := 0
	for a in awards_summary:
		if not String(a.get("funded_by", "")).is_empty():
			funded_cnt += 1

	var ms_bg := Color("#edf8fa") if ms_hov else Color("#ffffff")
	var ms_bd := Color("#10b981") if ready_cnt > 0 else (GameDB.COL_TEAL_PRIMARY if ms_hov else Color("#c5d4e0"))
	GameDB.draw_pill(self, _ms_plaque_rect, ms_bg, ms_bd, 2 if (ms_hov or ready_cnt > 0) else 1, 10)

	var tree_ic := GameDB.get_icon("tree_emblem")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(22, y + 9, 19, 19), false)
	draw_string(GameDB.font_bold, Vector2(46, y + 24), "里程碑 %d/3  ·  奖项 %d/3" % [claimed_cnt, funded_cnt], HORIZONTAL_ALIGNMENT_LEFT, 196, 13, GameDB.COL_INK)
	var open_lbl := ("可达成 %d 项 ▸" % ready_cnt) if ready_cnt > 0 else "查看详情 ▸"
	draw_string(GameDB.font_bold, Vector2(w - 108, y + 24), open_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 92, 11, Color("#059669") if ready_cnt > 0 else GameDB.COL_TEAL_PRIMARY)

	var mx := 22.0
	var mw_each := (w - 52.0) * 0.5
	for idx in range(mini(4, milestones_summary.size())):
		var m: Dictionary = milestones_summary[idx]
		var px := mx + float(idx % 2) * (mw_each + 8.0)
		var py := y + 36.0 + float(idx / 2) * 24.0
		var mname := String(m.get("name", ""))
		var cur_v := int(m.get("current", 0))
		var tgt_v := maxi(1, int(m.get("target", 1)))
		var owner_id := String(m.get("claimed_by", ""))
		var tag_txt := "已夺" if not owner_id.is_empty() else ("%d/%d" % [cur_v, tgt_v])
		draw_string(GameDB.font_sans, Vector2(px, py + 12), mname, HORIZONTAL_ALIGNMENT_LEFT, mw_each - 42, 11, GameDB.COL_TEXT)
		draw_string(GameDB.font_num, Vector2(px + mw_each - 40, py + 12), tag_txt, HORIZONTAL_ALIGNMENT_RIGHT, 38, 11, Color("#059669") if cur_v >= tgt_v else GameDB.COL_MUTED)
		var pb := Rect2(px, py + 16, mw_each, 4.0)
		GameDB.draw_pill(self, pb, Color("#dde6ee"), Color(0, 0, 0, 0), 0, 2)
		var ratio := 1.0 if not owner_id.is_empty() else clampf(float(cur_v) / float(tgt_v), 0.0, 1.0)
		if ratio > 0.01:
			GameDB.draw_pill(self, Rect2(pb.position, Vector2(maxf(4.0, pb.size.x * ratio), 4.0)), Color("#0ea5e9") if not owner_id.is_empty() else Color("#10b981"), Color(0, 0, 0, 0), 0, 2)

	y += 104.0

	# 2. 五项日常行动圆角按键
	draw_string(GameDB.font_bold, Vector2(14, y + 13), "日常行动", HORIZONTAL_ALIGNMENT_LEFT, 180, 12, GameDB.COL_MUTED)
	y += 20.0

	var std_h := 48.0
	for item in std_actions:
		var ak := String(item.get("key", ""))
		if ak == "discard_card":
			continue
		var srect := Rect2(12, y, w - 24, std_h - 5.0)
		_std_rects[ak] = srect
		var ok := bool(item.get("ok", false))
		var hov := _hover_key == ("std:" + ak) and ok
		var cost_v := int(item.get("cost", 10))
		var base_cost_v := int(item.get("base_cost", cost_v))
		var disc := cost_v < base_cost_v

		var bg := Color("#ffffff")
		if not ok:
			bg = Color("#eaeff4")
		elif hov:
			bg = Color("#e3f5f4")
		elif madness_active and ak == "meditate":
			bg = Color("#e6faf6")

		var bc := GameDB.COL_TEAL_PRIMARY if (hov or (madness_active and ak == "meditate" and ok)) else (Color("#c2d1de") if ok else Color("#d8e2ea"))
		GameDB.draw_pill(self, srect, bg, bc, 2 if hov else 1, 9)

		var plate := GameDB.get_icon("plate_stamina_mint" if disc else ("plate_stamina_gold" if ok else "plate_stamina_muted"))
		if plate != null:
			draw_texture_rect(plate, Rect2(srect.position.x + 8, srect.position.y + 6, 30, 30), false)
		var cs_txt := str(cost_v)
		var cs_w := GameDB.font_num.get_string_size(cs_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x
		draw_string(GameDB.font_num, Vector2(srect.position.x + 23.0 - cs_w * 0.5, srect.position.y + 26), cs_txt, HORIZONTAL_ALIGNMENT_LEFT, 28, 14, Color("#064e3b") if disc else GameDB.COL_INK)

		draw_string(GameDB.font_bold, Vector2(srect.position.x + 46, srect.position.y + 18), String(item.get("name", ak)), HORIZONTAL_ALIGNMENT_LEFT, 120, 13, GameDB.COL_INK if ok else GameDB.COL_MUTED)
		draw_string(GameDB.font_sans, Vector2(srect.position.x + 46, srect.position.y + 35), String(item.get("effect_label", "")), HORIZONTAL_ALIGNMENT_LEFT, srect.size.x - 92, 11, GameDB.COL_TEAL_PRIMARY if ok else GameDB.COL_MUTED)

		var out_icon_key := String(item.get("icon", "stamina"))
		var out_ic := GameDB.get_res_icon(out_icon_key)
		if out_ic != null:
			draw_texture_rect(out_ic, Rect2(srect.end.x - 32, srect.position.y + 10, 22, 22), false, Color(1, 1, 1, 1.0 if ok else 0.32))

		y += std_h

	y += 6.0

	# 3. 3D 记忆牌堆与平复思绪槽
	draw_string(GameDB.font_bold, Vector2(14, y + 13), "记忆牌堆", HORIZONTAL_ALIGNMENT_LEFT, 200, 12, GameDB.COL_MUTED)
	y += 20.0

	var stack_h := 114.0
	var col_w := (w - 36.0) / 3.0
	_deck_rect = Rect2(12, y, col_w, stack_h)
	_discard_rect = Rect2(18 + col_w, y, col_w, stack_h)
	_shred_rect = Rect2(24 + col_w * 2.0, y, col_w, stack_h)

	for layer in range(3, -1, -1):
		var off := Vector2(-layer * 1.8, -layer * 2.0)
		var r := Rect2(_deck_rect.position + Vector2(10, 10) + off, Vector2(col_w - 20, stack_h - 16))
		GameDB.draw_pill(self, r, Color("#0d1a24") if layer == 0 else Color("#1c3242"), Color("#395870"), 1, 8)
	var tree_back := GameDB.get_icon("tree_emblem")
	if tree_back != null:
		draw_texture_rect(tree_back, Rect2(_deck_rect.get_center().x - 12, _deck_rect.position.y + 20, 24, 24), false, Color(1, 1, 1, 0.72))
	draw_string(GameDB.font_bold, Vector2(_deck_rect.position.x, _deck_rect.end.y - 34), "待抽记忆", HORIZONTAL_ALIGNMENT_CENTER, col_w, 12, Color("#cbd5e1"))
	draw_string(GameDB.font_num, Vector2(_deck_rect.position.x, _deck_rect.end.y - 14), "%d 张" % deck_count, HORIZONTAL_ALIGNMENT_CENTER, col_w, 14, Color("#38bdf8"))

	var disc_hov := _hover_key == "discard_view"
	var d_box := Rect2(_discard_rect.position + Vector2(6, 8), Vector2(col_w - 12, stack_h - 14))
	GameDB.draw_pill(self, d_box, Color("#edf6fa") if disc_hov else Color("#ffffff"), GameDB.COL_TEAL_PRIMARY if disc_hov else Color("#b8c9d6"), 2 if disc_hov else 1, 8)
	var disc_ic := GameDB.get_res_icon("discard")
	if disc_ic != null:
		draw_texture_rect(disc_ic, Rect2(_discard_rect.get_center().x - 12, _discard_rect.position.y + 18, 24, 24), false)
	draw_string(GameDB.font_bold, Vector2(_discard_rect.position.x, _discard_rect.end.y - 34), "遗忘 %d" % discard_count, HORIZONTAL_ALIGNMENT_CENTER, col_w, 12, GameDB.COL_INK)
	draw_string(GameDB.font_sans, Vector2(_discard_rect.position.x, _discard_rect.end.y - 15), "事件 %d" % event_count, HORIZONTAL_ALIGNMENT_CENTER, col_w, 11, Color("#be344b"))

	var sh_active := shred_hovered or _hover_key == "shred"
	var s_box := Rect2(_shred_rect.position + Vector2(4, 8), Vector2(col_w - 8, stack_h - 14))
	GameDB.draw_pill(self, s_box, Color("#fef3c7") if sh_active else Color("#f8fafc"), Color("#f59e0b") if sh_active else Color("#b8c9d6"), 2 if sh_active else 1, 8)
	var sta_ic := GameDB.get_res_icon("stamina")
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(_shred_rect.get_center().x - 13, _shred_rect.position.y + 18, 26, 26), false)
	draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x, _shred_rect.end.y - 34), "平复思绪", HORIZONTAL_ALIGNMENT_CENTER, col_w, 12, Color("#92400e") if sh_active else GameDB.COL_INK)
	draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x, _shred_rect.end.y - 15), "+1 体力", HORIZONTAL_ALIGNMENT_CENTER, col_w, 13, Color("#d97706"))

	# 4. 底部圆角床头熄灯开关
	_pass_rect = Rect2(12, h - 80, w - 24, 66)
	var p_hov := _hover_key == "pass" and can_pass
	var pulse_ready := 0.5 + 0.5 * sin(_pulse_t * 4.2) if actions_taken_in_turn >= 1 else 0.0
	var pass_bg := Color("#138784") if p_hov else Color("#0f2432")
	if not can_pass:
		pass_bg = Color("#dbe4ec")
	var pass_bd := Color("#5eead4") if (p_hov or pulse_ready > 0.5) else (Color("#2bb7b0") if can_pass else Color("#cbd5e1"))
	GameDB.draw_panel_pod(self, _pass_rect, pass_bg, pass_bd, 12, 8 if can_pass else 0, 0.24, 2 if p_hov else 1)

	var main_pass_title := "回床休息 · 等待熄灯"
	if actions_taken_in_turn == 1:
		main_pass_title = "提前回床 · 结束今日"
	var sub_pass := "剩余 %d 点机会将在夜间平复 +%d 理智" % [unused_opp_count, unused_opp_count]
	draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x + 16, _pass_rect.position.y + 28), main_pass_title, HORIZONTAL_ALIGNMENT_LEFT, _pass_rect.size.x - 32, 15, Color("#ffffff") if can_pass else Color("#64748b"))
	draw_string(GameDB.font_sans, Vector2(_pass_rect.position.x + 16, _pass_rect.position.y + 50), sub_pass, HORIZONTAL_ALIGNMENT_LEFT, _pass_rect.size.x - 32, 11, Color("#99f6e4") if can_pass else Color("#64748b"))
