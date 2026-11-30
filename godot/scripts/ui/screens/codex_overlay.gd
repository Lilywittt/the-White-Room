class_name CodexOverlay
extends Control

## 内置全卡池（148张卡 + 8角色 + 14天赋）临床档案图鉴浮层

signal closed()

var filter_key: String = "all"
var page_index: int = 0
const PER_PAGE := 12

var _filtered_items: Array = []
var _filter_rects: Dictionary = {}
var _close_rect: Rect2 = Rect2()
var _prev_rect: Rect2 = Rect2()
var _next_rect: Rect2 = Rect2()
var _hover_id: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 220
	_rebuild_list()

func open_codex() -> void:
	visible = true
	page_index = 0
	_rebuild_list()
	queue_redraw()

func _rebuild_list() -> void:
	_filtered_items.clear()
	if filter_key == "roles":
		for r in GameDB.roles_list:
			_filtered_items.append({"kind": "role", "data": r})
		for t in GameDB.talents_list:
			_filtered_items.append({"kind": "talent", "data": t})
		return

	for c in GameDB.cards_list:
		var ok := false
		match filter_key:
			"all": ok = true
			"base": ok = String(c.get("pack", "")) == "base"
			"s1": ok = String(c.get("pack", "")) == "memory" and String(c.get("storyEpisode", "")).begins_with("Episode")
			"exp": ok = String(c.get("pack", "")) == "memory" and not String(c.get("storyEpisode", "")).begins_with("Episode")
			"green", "blue", "red": ok = String(c.get("type", "")) == filter_key
		if ok:
			_filtered_items.append({"kind": "card", "data": c})

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _close_rect.has_point(mpos): h = "close"
		elif _prev_rect.has_point(mpos): h = "prev"
		elif _next_rect.has_point(mpos): h = "next"
		else:
			for k in _filter_rects.keys():
				if _filter_rects[k].has_point(mpos): h = "f:" + k
		if h != _hover_id:
			_hover_id = h
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _close_rect.has_point(mpos):
			Sfx.play_button()
			visible = false
			closed.emit()
			return
		if _prev_rect.has_point(mpos) and page_index > 0:
			Sfx.play_card_hover()
			page_index -= 1
			queue_redraw()
			return
		var max_p := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
		if _next_rect.has_point(mpos) and page_index < max_p:
			Sfx.play_card_hover()
			page_index += 1
			queue_redraw()
			return
		for k in _filter_rects.keys():
			if _filter_rects[k].has_point(mpos):
				Sfx.play_button()
				filter_key = String(k)
				page_index = 0
				_rebuild_list()
				queue_redraw()
				return

	elif event is InputEventMouseButton and event.pressed:
		var max_p2 := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and page_index < max_p2:
			page_index += 1
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and page_index > 0:
			page_index -= 1
			queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	_filter_rects.clear()

	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.08, 0.12, 0.78), true)
	var box := Rect2(70, 44, w - 140, h - 88)
	draw_rect(box, GameDB.COL_PORCELAIN, true)
	draw_rect(box, Color("#2bb7b0"), false, 2.0)
	draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 66), GameDB.COL_SLATE_DARK, true)

	draw_string(GameDB.font_bold, Vector2(box.position.x + 28, box.position.y + 41), "圣心医院临床档案图鉴（共 %d 项）" % _filtered_items.size(), HORIZONTAL_ALIGNMENT_LEFT, 360, 20, Color("#f8fafc"))

	var tabs := [
		{"k": "all", "l": "全部卡牌"},
		{"k": "base", "l": "通用基础 (60)"},
		{"k": "s1", "l": "第一卷记忆 (48)"},
		{"k": "exp", "l": "外传与旧稿 (40)"},
		{"k": "green", "l": "即时绿牌"},
		{"k": "blue", "l": "常驻蓝牌"},
		{"k": "red", "l": "事件红牌"},
		{"k": "roles", "l": "角色与天赋 (22)"}
	]
	var tx := box.position.x + 380.0
	for tb in tabs:
		var tk := String(tb["k"])
		var tl := String(tb["l"])
		var tw := GameDB.font_bold.get_string_size(tl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 24.0
		var tr := Rect2(tx, box.position.y + 15, tw, 36)
		_filter_rects[tk] = tr
		var sel := filter_key == tk
		draw_rect(tr, GameDB.COL_TEAL_PRIMARY if sel else Color("#192c38"), true)
		draw_rect(tr, Color("#5eead4") if sel else Color("#334c5e"), false, 1.2)
		draw_string(GameDB.font_bold, Vector2(tx + 12, tr.position.y + 23), tl, HORIZONTAL_ALIGNMENT_LEFT, tw, 13, Color("#ffffff"))
		tx += tw + 8.0

	_close_rect = Rect2(box.end.x - 108, box.position.y + 14, 84, 38)
	draw_rect(_close_rect, Color("#be344b") if _hover_id == "close" else Color("#243948"), true)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x + 24, _close_rect.position.y + 25), "关闭", HORIZONTAL_ALIGNMENT_LEFT, 60, 14, Color("#ffffff"))

	# 网格展示 6 × 2 = 12 张档案卡
	var cols := 6
	var cw := (box.size.x - 56.0 - 16.0 * 5.0) / 6.0
	var ch := (box.size.y - 144.0 - 16.0) * 0.5
	var start_idx := page_index * PER_PAGE
	for i in range(PER_PAGE):
		var idx := start_idx + i
		if idx >= _filtered_items.size():
			break
		var entry: Dictionary = _filtered_items[idx]
		var d: Dictionary = entry["data"]
		var kind := String(entry["kind"])
		var cx := box.position.x + 28.0 + float(i % cols) * (cw + 16.0)
		var cy := box.position.y + 82.0 + float(i / cols) * (ch + 16.0)
		_draw_codex_entry(Rect2(cx, cy, cw, ch), kind, d)

	# 底部分页控制
	var max_page := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
	var fy := box.end.y - 44.0
	_prev_rect = Rect2(box.get_center().x - 170, fy, 96, 32)
	_next_rect = Rect2(box.get_center().x + 74, fy, 96, 32)
	draw_rect(_prev_rect, GameDB.COL_SLATE_MID if page_index > 0 else Color("#cbd5e1"), true)
	draw_string(GameDB.font_bold, Vector2(_prev_rect.position.x + 22, _prev_rect.position.y + 21), "◀ 上一页", HORIZONTAL_ALIGNMENT_LEFT, 80, 13, Color("#ffffff") if page_index > 0 else Color("#64748b"))

	draw_string(GameDB.font_num, Vector2(box.get_center().x - 64, fy + 22), "%d / %d" % [page_index + 1, max_page + 1], HORIZONTAL_ALIGNMENT_CENTER, 128, 15, GameDB.COL_INK)

	draw_rect(_next_rect, GameDB.COL_SLATE_MID if page_index < max_page else Color("#cbd5e1"), true)
	draw_string(GameDB.font_bold, Vector2(_next_rect.position.x + 22, _next_rect.position.y + 21), "下一页 ▶", HORIZONTAL_ALIGNMENT_LEFT, 80, 13, Color("#ffffff") if page_index < max_page else Color("#64748b"))

func _draw_codex_entry(r: Rect2, kind: String, d: Dictionary) -> void:
	draw_rect(r, Color("#ffffff"), true)
	var head_col := GameDB.COL_SLATE_MID
	if kind == "card":
		match String(d.get("type", "green")):
			"green": head_col = GameDB.COL_GREEN_CARD
			"blue": head_col = GameDB.COL_BLUE_CARD
			"red": head_col = GameDB.COL_RED_CARD
	elif kind == "role":
		head_col = Color("#0e6b6c")
	else:
		head_col = Color("#4f46e5")

	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 36), head_col, true)
	draw_rect(r, head_col.lightened(0.2), false, 1.3)

	if kind == "card":
		var pl := GameDB.get_icon("plate_stamina_gold")
		if pl != null:
			draw_texture_rect(pl, Rect2(r.position.x + 6, r.position.y + 4, 28, 28), false)
		var cstr := str(int(d.get("cost", 0)))
		var cw_num := GameDB.font_num.get_string_size(cstr, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
		draw_string(GameDB.font_num, Vector2(r.position.x + 20.0 - cw_num * 0.5, r.position.y + 23), cstr, HORIZONTAL_ALIGNMENT_LEFT, 26, 13, GameDB.COL_INK)
		draw_string(GameDB.font_bold, Vector2(r.position.x + 38, r.position.y + 24), String(d.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 96, 14, Color("#ffffff"))
	else:
		draw_string(GameDB.font_bold, Vector2(r.position.x + 12, r.position.y + 24), String(d.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 66, 14, Color("#ffffff"))

	var tags: Array = d.get("tags", [])
	var tx := r.end.x - 8.0
	for t_v in tags:
		tx -= 22.0
		var tic := GameDB.get_tag_icon(String(t_v))
		if tic != null:
			draw_texture_rect(tic, Rect2(tx, r.position.y + 7, 22, 22), false)
		tx -= 3.0

	var ui_t: Dictionary = d.get("uiText", {})
	var lines: Array[String] = []
	if kind == "card":
		if not String(ui_t.get("reqText", "")).is_empty():
			lines.append("条件：" + String(ui_t["reqText"]))
		if not String(ui_t.get("immediateText", "")).is_empty():
			lines.append("效果：" + String(ui_t["immediateText"]))
		if not String(ui_t.get("blueActionText", "")).is_empty():
			lines.append("行动：" + String(ui_t["blueActionText"]))
		if not String(ui_t.get("passiveText", "")).is_empty():
			lines.append("常驻：" + String(ui_t["passiveText"]).trim_prefix("被动："))
		if not String(ui_t.get("redeemText", "")).is_empty():
			lines.append(String(ui_t["redeemText"]))
		if not String(ui_t.get("vpText", "")).is_empty():
			lines.append("终局分：" + String(ui_t["vpText"]))
	elif kind == "role":
		lines.append("体力 %d  ·  理智 %d" % [int(d.get("startingStamina", 0)), int(d.get("startingSanity", 0))])
		if not String(ui_t.get("passiveText", "")).is_empty():
			lines.append("常驻：" + String(ui_t["passiveText"]).trim_prefix("被动："))
		if not String(ui_t.get("actionText", "")).is_empty():
			lines.append("每日技能：" + String(ui_t["actionText"]))
	else:
		lines.append(String(ui_t.get("effectText", "")))

	var tp := TextParagraph.new()
	tp.width = r.size.x - 20.0
	tp.add_string("\n".join(lines), GameDB.font_sans, 13)
	tp.draw(get_canvas_item(), Vector2(r.position.x + 10, r.position.y + 46), GameDB.COL_TEXT)

	var q := String(d.get("memoryQuote", d.get("quote", "")))
	if not q.is_empty():
		var qp := TextParagraph.new()
		qp.width = r.size.x - 20.0
		qp.max_lines_visible = 2
		qp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		qp.add_string(q, GameDB.font_sans, 11)
		qp.draw(get_canvas_item(), Vector2(r.position.x + 10, r.end.y - 36), GameDB.COL_MUTED)
