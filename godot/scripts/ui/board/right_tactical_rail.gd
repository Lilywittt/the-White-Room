class_name RightTacticalRail
extends Control

## 右侧病房日常行动与记忆牌叠面板 v2.1（344 × 724）
## 1. 去墨绿纯石墨头栏与暖骨瓷底衬
## 2. 公共【遗忘】牌堆使用无红叉纯叠牌图标，且绝不混入个人事件红牌
## 3. 【平复思绪】支持点击进入 1~20+ 张手牌批量多选舍弃模式（随时可取消），也支持单张拖入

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
var batch_discard_active: bool = false

var _std_rects: Dictionary = {}
var _shred_rect: Rect2 = Rect2()
var _deck_rect: Rect2 = Rect2()
var _discard_rect: Rect2 = Rect2()
var _pass_rect: Rect2 = Rect2()
var _ms_plaque_rect: Rect2 = Rect2()
var _hover_key: String = ""
var _hover_pos: Vector2 = Vector2.ZERO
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
	batch_discard_active = bool(data.get("batch_discard_active", false))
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
	if madness_active or shred_hovered or batch_discard_active or actions_taken_in_turn >= 1:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		_hover_pos = mpos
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

func _std_gain_badge(ak: String) -> Dictionary:
	match ak:
		"act_cute", "cute":
			return {"icon": "opp", "text": "自由+1", "col": Color("#4F46E5")}
		"meditate":
			return {"icon": "sanity", "text": "+15", "col": Color("#0D9488")}
		"cooperate_exp", "cooperate":
			return {"icon": "authority", "text": "+1", "col": Color("#2563EB")}
		"scout_route", "scout":
			return {"icon": "route", "text": "+1", "col": Color("#059669")}
		"sabotage":
			return {"icon": "chaos", "text": "+1", "col": Color("#E11D48")}
	return {"icon": "stamina", "text": "+1", "col": GameDB.COL_TEAL_PRIMARY}

func _draw() -> void:
	var w := size.x
	var h := size.y
	_std_rects.clear()

	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, Color("#C4CDD8"), 16, 14, 0.22, 1)

	# 顶部纯石墨金属头栏
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = GameDB.COL_SLATE_DARK
	head_sb.corner_radius_top_left = 16
	head_sb.corner_radius_top_right = 16
	head_sb.border_width_bottom = 2
	head_sb.border_color = Color("#3B82B6")
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(0, 0, w, 52))

	draw_string(GameDB.font_bold, Vector2(18, 34), "病房日常行动", HORIZONTAL_ALIGNMENT_LEFT, 196, 19, Color("#F8FAFC"))
	if madness_active:
		draw_string(GameDB.font_bold, Vector2(w - 138, 34), "心神失常", HORIZONTAL_ALIGNMENT_RIGHT, 120, 16, Color("#FB7185"))

	var y := 64.0

	# 1. 里程碑与奖项入口卡
	_ms_plaque_rect = Rect2(12, y, w - 24, 60)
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

	var ms_bg := Color("#EFF6FC") if ms_hov else Color("#FFFFFF")
	var ms_bd := Color("#10B981") if ready_cnt > 0 else (Color("#286684") if ms_hov else Color("#CBD5E1"))
	GameDB.draw_pill(self, _ms_plaque_rect, ms_bg, ms_bd, 2 if (ms_hov or ready_cnt > 0) else 1, 12)

	var tree_ic := GameDB.get_icon("tree_emblem")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(24, y + 16, 28, 28), false)
	draw_string(GameDB.font_bold, Vector2(60, y + 37), "里程碑 %d/3  ·  奖项 %d/3" % [claimed_cnt, funded_cnt], HORIZONTAL_ALIGNMENT_LEFT, 214, 17, GameDB.COL_INK)
	if ready_cnt > 0:
		var r_pill := Rect2(w - 78, y + 15, 54, 30)
		GameDB.draw_pill(self, r_pill, Color("#059669"), Color(0, 0, 0, 0), 0, 15)
		draw_string(GameDB.font_bold, Vector2(r_pill.position.x, r_pill.position.y + 21), "可领", HORIZONTAL_ALIGNMENT_CENTER, 54, 15, Color("#FFFFFF"))
	else:
		draw_string(GameDB.font_bold, Vector2(w - 46, y + 37), "▸", HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color("#286684"))

	y += 74.0

	# 2. 五项日常行动大按钮
	var std_h := 62.0
	var hovered_std_item: Dictionary = {}
	for item in std_actions:
		var ak := String(item.get("key", ""))
		if ak == "discard_card":
			continue
		var srect := Rect2(12, y, w - 24, std_h - 8.0)
		_std_rects[ak] = srect
		var ok := bool(item.get("ok", false))
		var is_h := _hover_key == ("std:" + ak)
		if is_h:
			hovered_std_item = item
		var hov := is_h and ok
		var cost_v := int(item.get("cost", 10))
		var base_cost_v := int(item.get("base_cost", cost_v))
		var disc := cost_v < base_cost_v

		var bg := Color("#FFFFFF")
		if not ok:
			bg = Color("#EAEEF3")
		elif hov:
			bg = Color("#EEF6FB")
		elif madness_active and ak == "meditate":
			bg = Color("#ECFDF5")

		var bc := Color("#286684") if (hov or (madness_active and ak == "meditate" and ok)) else (Color("#C4CDD8") if ok else Color("#DCE3EC"))
		GameDB.draw_pill(self, srect, bg, bc, 2 if hov else 1, 12)

		var plate := GameDB.get_icon("plate_stamina_mint" if disc else ("plate_stamina_gold" if ok else "plate_stamina_muted"))
		if plate != null:
			draw_texture_rect(plate, Rect2(srect.position.x + 10, srect.position.y + 9, 36, 36), false)
		draw_string(GameDB.font_num, Vector2(srect.position.x + 10, srect.position.y + 34), str(cost_v), HORIZONTAL_ALIGNMENT_CENTER, 36, 17, Color("#064E3B") if disc else GameDB.COL_INK)

		draw_string(GameDB.font_bold, Vector2(srect.position.x + 56, srect.position.y + 34), String(item.get("name", ak)), HORIZONTAL_ALIGNMENT_LEFT, 132, 18, GameDB.COL_INK if ok else GameDB.COL_MUTED)

		var gain := _std_gain_badge(ak)
		var gcol: Color = gain["col"]
		var gpill := Rect2(srect.end.x - 104, srect.position.y + 10, 92, 34)
		GameDB.draw_pill(self, gpill, Color(gcol.r, gcol.g, gcol.b, 0.12 if ok else 0.05), Color(gcol.r, gcol.g, gcol.b, 0.45 if ok else 0.15), 1, 17)
		var gic := GameDB.get_res_icon(String(gain["icon"]))
		if gic != null:
			draw_texture_rect(gic, Rect2(gpill.position.x + 8, gpill.position.y + 5, 24, 24), false, Color(1, 1, 1, 1.0 if ok else 0.35))
		draw_string(GameDB.font_bold, Vector2(gpill.position.x + 34, gpill.position.y + 23), String(gain["text"]), HORIZONTAL_ALIGNMENT_CENTER, 52, 15, gcol if ok else GameDB.COL_MUTED)

		y += std_h

	y += 10.0

	# 3. 牌库 · 遗忘（纯公共弃牌堆，无红叉，绝不混入事件红牌） · 平复思绪（支持批量多选弃牌）
	var stack_h := 132.0
	var col_w := (w - 36.0) / 3.0
	_deck_rect = Rect2(12, y, col_w, stack_h)
	_discard_rect = Rect2(18 + col_w, y, col_w, stack_h)
	_shred_rect = Rect2(24 + col_w * 2.0, y, col_w, stack_h)

	for layer in range(3, -1, -1):
		var off := Vector2(-layer * 1.8, -layer * 2.0)
		var r := Rect2(_deck_rect.position + Vector2(8, 8) + off, Vector2(col_w - 16, stack_h - 14))
		GameDB.draw_pill(self, r, Color("#171B24") if layer == 0 else Color("#272F3F"), Color("#4E5D73"), 1, 10)
	var tree_back := GameDB.get_icon("tree_emblem")
	if tree_back != null:
		draw_texture_rect(tree_back, Rect2(_deck_rect.get_center().x - 15, _deck_rect.position.y + 20, 30, 30), false, Color(1, 1, 1, 0.82))
	draw_string(GameDB.font_bold, Vector2(_deck_rect.position.x, _deck_rect.end.y - 40), "待抽记忆", HORIZONTAL_ALIGNMENT_CENTER, col_w, 14, Color("#CBD5E1"))
	draw_string(GameDB.font_num, Vector2(_deck_rect.position.x, _deck_rect.end.y - 16), str(deck_count), HORIZONTAL_ALIGNMENT_CENTER, col_w, 20, Color("#93C5FD"))

	var disc_hov := _hover_key == "discard_view"
	var d_box := Rect2(_discard_rect.position + Vector2(4, 6), Vector2(col_w - 8, stack_h - 12))
	GameDB.draw_pill(self, d_box, Color("#EEF4FA") if disc_hov else Color("#FFFFFF"), Color("#286684") if disc_hov else Color("#C4CDD8"), 2 if disc_hov else 1, 10)
	var disc_ic := GameDB.get_res_icon("discard")
	if disc_ic != null:
		draw_texture_rect(disc_ic, Rect2(_discard_rect.get_center().x - 15, _discard_rect.position.y + 18, 30, 30), false)
	draw_string(GameDB.font_bold, Vector2(_discard_rect.position.x, _discard_rect.end.y - 40), "遗忘", HORIZONTAL_ALIGNMENT_CENTER, col_w, 16, GameDB.COL_INK)
	draw_string(GameDB.font_num, Vector2(_discard_rect.position.x, _discard_rect.end.y - 16), str(discard_count), HORIZONTAL_ALIGNMENT_CENTER, col_w, 20, Color("#286684"))

	var sh_active := shred_hovered or batch_discard_active or _hover_key == "shred"
	var s_box := Rect2(_shred_rect.position + Vector2(4, 6), Vector2(col_w - 8, stack_h - 12))
	GameDB.draw_pill(self, s_box, Color("#FEF3C7") if sh_active else Color("#FBF8F1"), Color("#D97706") if sh_active else Color("#D6CBB8"), 2 if sh_active else 1, 10)
	var sta_ic := GameDB.get_res_icon("stamina")
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(_shred_rect.get_center().x - 15, _shred_rect.position.y + 18, 30, 30), false)
	draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x, _shred_rect.end.y - 42), "选牌中" if batch_discard_active else "平复思绪", HORIZONTAL_ALIGNMENT_CENTER, col_w, 15, Color("#92400E") if sh_active else GameDB.COL_INK)
	var card_ic_sh := GameDB.get_res_icon("card")
	var eq_x := _shred_rect.get_center().x - 32.0
	var eq_y := _shred_rect.end.y - 30.0
	if card_ic_sh != null:
		draw_texture_rect(card_ic_sh, Rect2(eq_x, eq_y, 16, 16), false)
	draw_string(GameDB.font_bold, Vector2(eq_x + 17.0, eq_y + 13.0), "➔", HORIZONTAL_ALIGNMENT_LEFT, 16, 12, Color("#92400E"))
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(eq_x + 31.0, eq_y, 16, 16), false)
	draw_string(GameDB.font_num, Vector2(eq_x + 48.0, eq_y + 13.5), "+1", HORIZONTAL_ALIGNMENT_LEFT, 24, 13, Color("#B45309"))

	# 4. 底部熄灯休息开关（去墨绿深石墨钢蓝质感）
	_pass_rect = Rect2(12, h - 84, w - 24, 70)
	var p_hov := _hover_key == "pass" and can_pass
	var pulse_ready := 0.5 + 0.5 * sin(_pulse_t * 4.2) if actions_taken_in_turn >= 1 else 0.0
	var pass_bg := Color("#286684") if p_hov else Color("#181D27")
	if not can_pass:
		pass_bg = Color("#DCE3EC")
	var pass_bd := Color("#93C5FD") if (p_hov or pulse_ready > 0.5) else (Color("#4B6482") if can_pass else Color("#CBD5E1"))
	GameDB.draw_panel_pod(self, _pass_rect, pass_bg, pass_bd, 14, 10 if can_pass else 0, 0.28, 2 if p_hov else 1)

	var main_pass_title := "熄灯休息" if actions_taken_in_turn != 1 else "结束今日"
	if unused_opp_count > 0 and can_pass:
		draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x + 24, _pass_rect.position.y + 43), main_pass_title, HORIZONTAL_ALIGNMENT_LEFT, 160, 22, Color("#FFFFFF"))
		var san_pill := Rect2(_pass_rect.end.x - 118, _pass_rect.position.y + 18, 98, 34)
		GameDB.draw_pill(self, san_pill, Color("#14B8A6", 0.22), Color("#5EEAD4"), 1, 17)
		draw_string(GameDB.font_bold, Vector2(san_pill.position.x, san_pill.position.y + 23), "+%d 理智" % unused_opp_count, HORIZONTAL_ALIGNMENT_CENTER, 98, 16, Color("#99F6E4"))
	else:
		draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x, _pass_rect.position.y + 43), main_pass_title, HORIZONTAL_ALIGNMENT_CENTER, _pass_rect.size.x, 22, Color("#FFFFFF") if can_pass else Color("#64748B"))

	if not hovered_std_item.is_empty():
		var tip_title := String(hovered_std_item.get("name", ""))
		var tip_body := String(hovered_std_item.get("effect_label", ""))
		_draw_left_tooltip(_hover_pos, tip_title, tip_body)

func _draw_left_tooltip(mpos: Vector2, title: String, body: String) -> void:
	var bw := 292.0
	var tp := TextParagraph.new()
	tp.width = bw - 32.0
	tp.add_string(body, GameDB.font_sans, 15)
	var bh := 48.0 + tp.get_size().y + 16.0
	var bx := -bw - 14.0
	var by := clampf(mpos.y - bh * 0.5, 10.0, size.y - bh - 10.0)
	var r := Rect2(bx, by, bw, bh)
	GameDB.draw_panel_pod(self, r, Color("#161A22", 0.98), Color("#60A5FA"), 12, 16, 0.42, 2)
	draw_string(GameDB.font_bold, Vector2(bx + 16, by + 29), title, HORIZONTAL_ALIGNMENT_LEFT, bw - 32, 17, Color("#93C5FD"))
	tp.draw(get_canvas_item(), Vector2(bx + 16, by + 42), Color("#F1F5F9"))
