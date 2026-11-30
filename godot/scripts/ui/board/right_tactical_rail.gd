class_name RightTacticalRail
extends Control

## 右侧战术操控面板与实体牌堆区（388 × 680）
## 包含：里程碑/奖项实时牌匾、5 项公共标准行动印章、实体抽牌堆/弃牌堆/拖牌换体力槽、床头熄灯结束开关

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
	custom_minimum_size = Vector2(388, 680)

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
	if madness_active or shred_hovered:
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

	# 底层临床夹板框
	draw_rect(Rect2(4, 6, w, h), Color(0.04, 0.08, 0.12, 0.16), true)
	draw_rect(Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, true)
	draw_rect(Rect2(0, 0, w, h), GameDB.COL_LINE, false, 1.5)

	# 顶栏标题
	draw_rect(Rect2(0, 0, w, 42), GameDB.COL_SLATE_DARK, true)
	draw_line(Vector2(0, 42), Vector2(w, 42), Color("#2bb7b0"), 2.0)
	draw_string(GameDB.font_bold, Vector2(14, 27), "院内公共行动与牌堆台", HORIZONTAL_ALIGNMENT_LEFT, 240, 15, Color("#f8fafc"))
	if madness_active:
		draw_string(GameDB.font_bold, Vector2(w - 136, 27), "理智归零 · 仅限标准行动", HORIZONTAL_ALIGNMENT_RIGHT, 126, 12, Color("#fb7185"))

	var y := 50.0

	# 1. 里程碑与奖项精简速览牌匾（点击展开宣告/资助面板）
	_ms_plaque_rect = Rect2(10, y, w - 20, 86)
	var ms_hov := _hover_key == "ms_plaque"
	draw_rect(_ms_plaque_rect, Color("#eef6f8") if ms_hov else Color("#ffffff"), true)
	draw_rect(_ms_plaque_rect, GameDB.COL_TEAL_PRIMARY if ms_hov else Color("#b8c9d6"), false, 1.4 if ms_hov else 1.0)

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

	var tree_ic := GameDB.get_icon("tree_emblem")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(18, y + 9, 20, 20), false)
	draw_string(GameDB.font_bold, Vector2(44, y + 24), "里程碑 (%d/3)  ·  终局奖项 (%d/3)" % [claimed_cnt, funded_cnt], HORIZONTAL_ALIGNMENT_LEFT, 248, 13, GameDB.COL_INK)
	var open_lbl := ("可宣告 %d 项 ▸" % ready_cnt) if ready_cnt > 0 else "查看与宣告 ▸"
	draw_string(GameDB.font_bold, Vector2(w - 108, y + 24), open_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 92, 12, Color("#059669") if ready_cnt > 0 else GameDB.COL_TEAL_PRIMARY)

	# 展示前 4 项里程碑实时微缩进度条
	var mx := 18.0
	var mw_each := (w - 44.0) * 0.5
	for idx in range(mini(4, milestones_summary.size())):
		var m: Dictionary = milestones_summary[idx]
		var px := mx + float(idx % 2) * (mw_each + 8.0)
		var py := y + 34.0 + float(idx / 2) * 23.0
		var mname := String(m.get("name", ""))
		var cur_v := int(m.get("current", 0))
		var tgt_v := maxi(1, int(m.get("target", 1)))
		var owner_id := String(m.get("claimed_by", ""))
		var tag_txt := "已夺" if not owner_id.is_empty() else ("%d/%d" % [cur_v, tgt_v])
		draw_string(GameDB.font_sans, Vector2(px, py + 12), mname, HORIZONTAL_ALIGNMENT_LEFT, mw_each - 46, 11, GameDB.COL_TEXT)
		draw_string(GameDB.font_num, Vector2(px + mw_each - 44, py + 12), tag_txt, HORIZONTAL_ALIGNMENT_RIGHT, 42, 11, Color("#059669") if cur_v >= tgt_v else GameDB.COL_MUTED)
		var pb := Rect2(px, py + 15, mw_each, 3.5)
		draw_rect(pb, Color("#dde5ec"), true)
		var ratio := 1.0 if not owner_id.is_empty() else clampf(float(cur_v) / float(tgt_v), 0.0, 1.0)
		draw_rect(Rect2(pb.position, Vector2(pb.size.x * ratio, 3.5)), Color("#0ea5e9") if not owner_id.is_empty() else Color("#10b981"), true)

	y += 96.0

	# 2. 五项公共标准行动印章按钮
	draw_string(GameDB.font_bold, Vector2(12, y + 13), "公共标准行动", HORIZONTAL_ALIGNMENT_LEFT, 180, 12, GameDB.COL_MUTED)
	y += 20.0

	var std_h := 46.0
	for item in std_actions:
		var ak := String(item.get("key", ""))
		if ak == "discard_card":
			continue
		var srect := Rect2(10, y, w - 20, std_h - 5.0)
		_std_rects[ak] = srect
		var ok := bool(item.get("ok", false))
		var hov := _hover_key == ("std:" + ak) and ok
		var cost_v := int(item.get("cost", 10))
		var base_cost_v := int(item.get("base_cost", cost_v))
		var disc := cost_v < base_cost_v

		var bg := Color("#ffffff")
		if not ok:
			bg = Color("#e9eef2")
		elif hov:
			bg = Color("#e4f4f3")
		elif madness_active and ak == "meditate":
			bg = Color("#e6faf6")

		draw_rect(srect, bg, true)
		var bc := GameDB.COL_TEAL_PRIMARY if (hov or (madness_active and ak == "meditate" and ok)) else (Color("#b8c8d4") if ok else Color("#d4dde4"))
		draw_rect(srect, bc, false, 1.5 if hov else 1.0)

		# 左侧体力费用八角章
		var plate := GameDB.get_icon("plate_stamina_mint" if disc else ("plate_stamina_gold" if ok else "plate_stamina_muted"))
		if plate != null:
			draw_texture_rect(plate, Rect2(srect.position.x + 8, srect.position.y + 5, 30, 30), false)
		var cs_txt := str(cost_v)
		var cs_w := GameDB.font_num.get_string_size(cs_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x
		draw_string(GameDB.font_num, Vector2(srect.position.x + 23.0 - cs_w * 0.5, srect.position.y + 25), cs_txt, HORIZONTAL_ALIGNMENT_LEFT, 28, 14, Color("#064e3b") if disc else GameDB.COL_INK)

		# 行动名称与简明收益
		draw_string(GameDB.font_bold, Vector2(srect.position.x + 46, srect.position.y + 18), String(item.get("name", ak)), HORIZONTAL_ALIGNMENT_LEFT, 110, 14, GameDB.COL_INK if ok else GameDB.COL_MUTED)
		draw_string(GameDB.font_sans, Vector2(srect.position.x + 46, srect.position.y + 34), String(item.get("effect_label", "")), HORIZONTAL_ALIGNMENT_LEFT, srect.size.x - 110, 12, GameDB.COL_TEAL_PRIMARY if ok else GameDB.COL_MUTED)

		var out_icon_key := String(item.get("icon", "stamina"))
		var out_ic := GameDB.get_res_icon(out_icon_key)
		if out_ic != null:
			draw_texture_rect(out_ic, Rect2(srect.end.x - 34, srect.position.y + 9, 22, 22), false, Color(1, 1, 1, 1.0 if ok else 0.35))

		y += std_h

	y += 4.0

	# 3. 实体抽牌堆 + 弃牌/事件堆 + 拖拽弃牌换体力槽
	draw_string(GameDB.font_bold, Vector2(12, y + 13), "实体牌叠与手牌回收槽", HORIZONTAL_ALIGNMENT_LEFT, 220, 12, GameDB.COL_MUTED)
	y += 20.0

	var stack_h := 112.0
	var col_w := (w - 32.0) / 3.0
	_deck_rect = Rect2(10, y, col_w, stack_h)
	_discard_rect = Rect2(16 + col_w, y, col_w, stack_h)
	_shred_rect = Rect2(22 + col_w * 2.0, y, col_w, stack_h)

	# 抽牌堆（多层卡背厚度感）
	for layer in range(3, -1, -1):
		var off := Vector2(-layer * 2.0, -layer * 2.2)
		var r := Rect2(_deck_rect.position + Vector2(16, 12) + off, Vector2(col_w - 32, stack_h - 22))
		draw_rect(r, Color("#0f1c26") if layer == 0 else Color("#1f3444"), true)
		draw_rect(r, Color("#3b5970"), false, 1.0)
	var card_ic := GameDB.get_res_icon("card")
	if card_ic != null:
		draw_texture_rect(card_ic, Rect2(_deck_rect.get_center().x - 13, _deck_rect.position.y + 22, 26, 26), false)
	draw_string(GameDB.font_bold, Vector2(_deck_rect.position.x + 8, _deck_rect.end.y - 34), "抽牌堆", HORIZONTAL_ALIGNMENT_CENTER, col_w - 16, 13, Color("#e2e8f0"))
	draw_string(GameDB.font_num, Vector2(_deck_rect.position.x + 8, _deck_rect.end.y - 15), "%d 张" % deck_count, HORIZONTAL_ALIGNMENT_CENTER, col_w - 16, 14, Color("#38bdf8"))

	# 弃牌与事件堆（点击可翻阅）
	var disc_hov := _hover_key == "discard_view"
	var d_box := Rect2(_discard_rect.position + Vector2(8, 8), Vector2(col_w - 16, stack_h - 14))
	draw_rect(d_box, Color("#eef4f8") if disc_hov else Color("#f8fafc"), true)
	draw_rect(d_box, GameDB.COL_TEAL_PRIMARY if disc_hov else Color("#94a3b8"), false, 1.4 if disc_hov else 1.1)
	var disc_ic := GameDB.get_res_icon("discard")
	if disc_ic != null:
		draw_texture_rect(disc_ic, Rect2(_discard_rect.get_center().x - 13, _discard_rect.position.y + 18, 26, 26), false)
	draw_string(GameDB.font_bold, Vector2(_discard_rect.position.x + 6, _discard_rect.end.y - 36), "弃牌 %d" % discard_count, HORIZONTAL_ALIGNMENT_CENTER, col_w - 12, 13, GameDB.COL_INK)
	draw_string(GameDB.font_sans, Vector2(_discard_rect.position.x + 6, _discard_rect.end.y - 16), "已结事件 %d" % event_count, HORIZONTAL_ALIGNMENT_CENTER, col_w - 12, 11, Color("#be344b"))

	# 右槽：拖拽手牌至此弃牌换 +1 体力（也可直接点击选牌弃置）
	var sh_active := shred_hovered or _hover_key == "shred"
	var s_box := Rect2(_shred_rect.position + Vector2(4, 8), Vector2(col_w - 8, stack_h - 14))
	draw_rect(s_box, Color("#fef3c7") if sh_active else Color("#f1f5f9"), true)
	draw_rect(s_box, Color("#f59e0b") if sh_active else Color("#94a3b8"), false, 2.2 if shred_hovered else 1.2)
	var sta_ic := GameDB.get_res_icon("stamina")
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(_shred_rect.get_center().x - 14, _shred_rect.position.y + 18, 28, 28), false)
	draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x + 4, _shred_rect.end.y - 36), "拖牌至此回收", HORIZONTAL_ALIGNMENT_CENTER, col_w - 8, 12, Color("#92400e") if sh_active else GameDB.COL_INK)
	draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x + 4, _shred_rect.end.y - 16), "换 +1 体力", HORIZONTAL_ALIGNMENT_CENTER, col_w - 8, 13, Color("#d97706"))

	y += stack_h + 14.0

	# 4. 底部醒目床头熄灯结束开关
	_pass_rect = Rect2(10, h - 78, w - 20, 66)
	var p_hov := _hover_key == "pass" and can_pass
	var pass_bg := Color("#112634") if not p_hov else Color("#138784")
	if not can_pass:
		pass_bg = Color("#cbd5e1")
	draw_rect(_pass_rect, pass_bg, true)
	draw_rect(_pass_rect, Color("#46d6c9") if p_hov else Color("#2bb7b0"), false, 1.8)

	var main_pass_title := "结束今日行动 · 熄灯入夜"
	if actions_taken_in_turn == 1:
		main_pass_title = "放弃第 2 动并结束今日行动"
	var sub_pass := "闲置 %d 点机会入夜将等额恢复 +%d 理智" % [unused_opp_count, unused_opp_count]
	draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x + 16, _pass_rect.position.y + 28), main_pass_title, HORIZONTAL_ALIGNMENT_LEFT, _pass_rect.size.x - 32, 16, Color("#ffffff") if can_pass else Color("#64748b"))
	draw_string(GameDB.font_sans, Vector2(_pass_rect.position.x + 16, _pass_rect.position.y + 50), sub_pass, HORIZONTAL_ALIGNMENT_LEFT, _pass_rect.size.x - 32, 12, Color("#99f6e4") if can_pass else Color("#64748b"))
