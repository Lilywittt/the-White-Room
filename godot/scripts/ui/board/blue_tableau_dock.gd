class_name BlueTableauDock
extends Control

## 中央牌桌下沿「在场常驻蓝牌与物品牌驻留槽」（x: 388..1500, y: 618..752）
## 每张在场蓝牌独立呈现：未激活主动技能带青色呼吸指示灯，物品牌显示标记堆叠，可直接点击发动技能或兑现标记

signal blue_card_action_clicked(card_id: String, global_pos: Vector2)
signal item_tokens_redeem_clicked(card_id: String, global_pos: Vector2)

var in_play_blue_cards: Array = [] # [{id, name, tags, action_text, passive_text, tokens, token_name, can_act, used_today, can_redeem, redeem_label}]
var _card_rects: Dictionary = {}
var _redeem_rects: Dictionary = {}
var _hover_id: String = ""
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func sync_dock(blue_entries: Array) -> void:
	in_play_blue_cards = blue_entries
	mouse_filter = Control.MOUSE_FILTER_STOP if not blue_entries.is_empty() else Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func get_blue_card_global_pos(card_id: String) -> Vector2:
	if _card_rects.has(card_id):
		return global_position + _card_rects[card_id].get_center()
	return global_position + size * 0.5

func _process(delta: float) -> void:
	_pulse_t += delta
	if not in_play_blue_cards.is_empty():
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		for cid in _redeem_rects.keys():
			if _redeem_rects[cid].has_point(mpos):
				h = "red:" + cid
				break
		if h.is_empty():
			for cid in _card_rects.keys():
				if _card_rects[cid].has_point(mpos):
					h = "c:" + cid
					break
		if h != _hover_id:
			_hover_id = h
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		for entry in in_play_blue_cards:
			var cid := String(entry["id"])
			if _redeem_rects.has(cid) and _redeem_rects[cid].has_point(mpos):
				Sfx.play_chip_clink(2)
				item_tokens_redeem_clicked.emit(cid, global_position + _redeem_rects[cid].get_center())
				return
			if _card_rects.has(cid) and _card_rects[cid].has_point(mpos):
				if bool(entry.get("can_act", false)):
					Sfx.play_button()
					blue_card_action_clicked.emit(cid, global_position + _card_rects[cid].get_center())
				else:
					Sfx.play_error()
				return

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_id = ""
		queue_redraw()

func _draw() -> void:
	_card_rects.clear()
	_redeem_rects.clear()
	var w := size.x
	var h := size.y

	# 浅半透明驻留台底线
	draw_rect(Rect2(0, 0, w, h), Color(0.08, 0.14, 0.19, 0.08), true)
	draw_rect(Rect2(0, 0, w, h), Color(0.55, 0.67, 0.76, 0.45), false, 1.0)
	draw_string(GameDB.font_bold, Vector2(12, 17), "在场常驻蓝牌与物品牌（%d）" % in_play_blue_cards.size(), HORIZONTAL_ALIGNMENT_LEFT, 260, 12, GameDB.COL_MUTED)

	if in_play_blue_cards.is_empty():
		draw_string(GameDB.font_sans, Vector2(0, h * 0.56), "打出的常驻蓝牌将停驻在此，每日可直接点击发动主动技能", HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(0.42, 0.52, 0.60, 0.72))
		return

	var cnt := in_play_blue_cards.size()
	var cw := minf(176.0, (w - 20.0 - 8.0 * float(maxi(0, cnt - 1))) / float(cnt))
	var ch := h - 28.0
	var sx := 10.0

	for i in range(cnt):
		var e: Dictionary = in_play_blue_cards[i]
		var cid := String(e["id"])
		var r := Rect2(sx + float(i) * (cw + 8.0), 22.0, cw, ch)
		_card_rects[cid] = r
		var can_act := bool(e.get("can_act", false))
		var used := bool(e.get("used_today", false))
		var can_red := bool(e.get("can_redeem", false))
		var hov := _hover_id == ("c:" + cid)

		draw_rect(Rect2(r.position.x + 2, r.position.y + 3, r.size.x, r.size.y), Color(0.04, 0.08, 0.12, 0.20), true)
		draw_rect(r, Color("#132836") if not hov else Color("#183446"), true)
		var pulse := 0.65 + 0.35 * sin(_pulse_t * 5.0)
		var bcol := Color(0.18, 0.84, 0.79, pulse) if can_act else Color("#355064")
		draw_rect(r, bcol, false, 2.0 if can_act else 1.1)

		draw_string(GameDB.font_bold, Vector2(r.position.x + 8, r.position.y + 19), String(e.get("name", cid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 48, 13, Color("#f8fafc"))

		var status_lbl := "可发动" if can_act else ("今日已用" if used else "常驻生效")
		var st_col := Color("#2dd4bf") if can_act else (Color("#94a3b8") if used else Color("#7dd3fc"))
		draw_string(GameDB.font_bold, Vector2(r.end.x - 56, r.position.y + 18), status_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 50, 11, st_col)

		var sub_txt := String(e.get("action_text", ""))
		if sub_txt.is_empty():
			sub_txt = String(e.get("passive_text", ""))
		var tp := TextParagraph.new()
		tp.width = cw - 16.0
		tp.max_lines_visible = 2
		tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tp.add_string(sub_txt, GameDB.font_sans, 11)
		tp.draw(get_canvas_item(), Vector2(r.position.x + 8, r.position.y + 26), Color("#cbd5e1"))

		var toks := int(e.get("tokens", -1))
		if toks >= 0:
			var tic := GameDB.get_res_icon("itemToken")
			if tic != null:
				draw_texture_rect(tic, Rect2(r.position.x + 8, r.end.y - 24, 18, 18), false)
			draw_string(GameDB.font_num, Vector2(r.position.x + 29, r.end.y - 10), "×%d" % toks, HORIZONTAL_ALIGNMENT_LEFT, 48, 13, Color("#fbbf24"))

		if can_red:
			var rr := Rect2(r.end.x - 74, r.end.y - 25, 68, 21)
			_redeem_rects[cid] = rr
			draw_rect(rr, Color("#d97706"), true)
			draw_string(GameDB.font_bold, Vector2(rr.position.x, rr.position.y + 15), "兑现体力", HORIZONTAL_ALIGNMENT_CENTER, 68, 11, Color("#ffffff"))
