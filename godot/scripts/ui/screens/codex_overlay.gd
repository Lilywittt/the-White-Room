class_name CodexOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1 实体卡牌与八角色立绘图鉴画廊
## 去墨绿纯石墨底衬，全部采用真实 PhysicalCard 节点陈列，支持滚轮翻页与侧置原著台词浮签

signal closed()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const PER_PAGE := 12

var filter_key: String = "all"
var page_index: int = 0

var _filtered_items: Array = []
var _card_container: Control
var _spawned_cards: Array = []
var _filter_rects: Dictionary = {}
var _close_rect: Rect2 = Rect2()
var _prev_rect: Rect2 = Rect2()
var _next_rect: Rect2 = Rect2()
var _hover_id: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 220
	_card_container = Control.new()
	_card_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_card_container)
	_rebuild_list()

func open_codex() -> void:
	visible = true
	page_index = 0
	_rebuild_list()
	_rebuild_page_cards()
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

func _rebuild_page_cards() -> void:
	if _card_container == null:
		return
	for c in _spawned_cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_spawned_cards.clear()
	if not visible:
		return

	var start_i := page_index * PER_PAGE
	var end_i := mini(_filtered_items.size(), start_i + PER_PAGE)
	var cols := 6
	var sc := 1.04
	var cw := 188.0 * sc
	var ch := 268.0 * sc
	var gap_x := 36.0
	var gap_y := 32.0
	var tot_w := float(cols) * cw + float(cols - 1) * gap_x
	var sx := (1920.0 - tot_w) * 0.5
	var sy := 156.0

	for idx in range(start_i, end_i):
		var local_i := idx - start_i
		var entry: Dictionary = _filtered_items[idx]
		var kind := String(entry["kind"])
		var d: Dictionary = entry["data"]
		var pc := PhysicalCardScript.new()
		match kind:
			"role":
				pc.setup_role_card(d, false)
			"talent":
				pc.setup_talent_card(d, false)
			_:
				pc.setup_card(d, {"playable": true, "show_quote": false})
		pc.scale = Vector2(sc, sc)
		pc.position = Vector2(
			sx + float(local_i % cols) * (cw + gap_x) + (cw - 188.0) * 0.5,
			sy + float(local_i / cols) * (ch + gap_y)
		)
		pc.z_index = 5
		pc.card_hovered.connect(func(_cid: String, hov: bool):
			pc.z_index = 50 if hov else 5
			if pc.get_card_kind() == "card":
				pc.set_state_info({"playable": true, "show_quote": hov})
			var tw := create_tween()
			var tgt := sc * 1.15 if hov else sc
			tw.tween_property(pc, "scale", Vector2(tgt, tgt), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		_card_container.add_child(pc)
		_spawned_cards.append(pc)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _close_rect.has_point(mpos): h = "close"
		elif _prev_rect.has_point(mpos): h = "prev"
		elif _next_rect.has_point(mpos): h = "next"
		else:
			for k in _filter_rects.keys():
				if _filter_rects[k].has_point(mpos): h = "f:" + String(k)
		if h != _hover_id:
			_hover_id = h
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed:
		var max_p := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and page_index < max_p:
			Sfx.play_card_hover()
			page_index += 1
			_rebuild_page_cards()
			queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and page_index > 0:
			Sfx.play_card_hover()
			page_index -= 1
			_rebuild_page_cards()
			queue_redraw()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position
		if _close_rect.has_point(mpos):
			Sfx.play_button()
			visible = false
			_rebuild_page_cards()
			closed.emit()
			return
		if _prev_rect.has_point(mpos) and page_index > 0:
			Sfx.play_card_hover()
			page_index -= 1
			_rebuild_page_cards()
			queue_redraw()
			return
		if _next_rect.has_point(mpos) and page_index < max_p:
			Sfx.play_card_hover()
			page_index += 1
			_rebuild_page_cards()
			queue_redraw()
			return
		for k in _filter_rects.keys():
			if _filter_rects[k].has_point(mpos):
				Sfx.play_button()
				filter_key = String(k)
				page_index = 0
				_rebuild_list()
				_rebuild_page_cards()
				queue_redraw()
				return

func _draw() -> void:
	var w := size.x
	var h := size.y
	_filter_rects.clear()

	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.08, 0.82), true)
	var box := Rect2(96, 42, w - 192, h - 84)
	GameDB.draw_panel_pod(self, box, Color("#151922", 0.97), Color("#60A5FA"), 16, 26, 0.45, 2)

	var head := Rect2(box.position.x, box.position.y, box.size.x, 72)
	GameDB.draw_panel_pod(self, head, Color("#0E1117"), Color("#293242"), 14, 0, 0.0, 1)
	draw_line(Vector2(box.position.x + 14, head.end.y), Vector2(box.end.x - 14, head.end.y), Color("#3B82B6"), 2.0)

	draw_string(GameDB.font_bold, Vector2(box.position.x + 28, box.position.y + 45), "记忆与人物图鉴  %d" % _filtered_items.size(), HORIZONTAL_ALIGNMENT_LEFT, 320, 22, Color("#F8FAFC"))

	var filters := [
		{"k": "all", "l": "全部 148"},
		{"k": "base", "l": "医院日常 60"},
		{"k": "s1", "l": "圣心本篇 48"},
		{"k": "exp", "l": "深层记忆 40"},
		{"k": "green", "l": "即时绿牌"},
		{"k": "blue", "l": "常驻蓝牌"},
		{"k": "red", "l": "事件红牌"},
		{"k": "roles", "l": "人物与特质 22"}
	]
	var fx := box.position.x + 356.0
	for f in filters:
		var fk := String(f["k"])
		var fl := String(f["l"])
		var fw := GameDB.font_bold.get_string_size(fl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 26.0
		var fr := Rect2(fx, box.position.y + 18, fw, 36)
		_filter_rects[fk] = fr
		var fsel := filter_key == fk
		var fhov := _hover_id == ("f:" + fk)
		var fbg := Color("#286684") if fsel else (Color("#242D3E") if fhov else Color("#191E29"))
		if fsel and fk == "green":
			fbg = Color("#1F7358")
		elif fsel and fk == "red":
			fbg = Color("#A82638")
		GameDB.draw_pill(self, fr, fbg, Color("#93C5FD") if fsel else Color("#364153"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(fr.position.x, fr.position.y + 23), fl, HORIZONTAL_ALIGNMENT_CENTER, fw, 13, Color("#FFFFFF") if fsel else Color("#CBD5E1"))
		fx += fw + 8.0

	_close_rect = Rect2(box.end.x - 108, box.position.y + 16, 84, 40)
	GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#242C3B"), Color("#93C5FD"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 26), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 84, 14, Color("#FFFFFF"))

	var max_p := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
	var nav_y := box.end.y - 54.0
	_prev_rect = Rect2(w * 0.5 - 168, nav_y, 108, 38)
	_next_rect = Rect2(w * 0.5 + 60, nav_y, 108, 38)

	GameDB.draw_pill(self, _prev_rect, Color("#286684") if (_hover_id == "prev" and page_index > 0) else Color("#1D2330"), Color("#475569"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_prev_rect.position.x, _prev_rect.position.y + 25), "◂ 上一页", HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#FFFFFF") if page_index > 0 else Color("#64748B"))

	draw_string(GameDB.font_num, Vector2(w * 0.5 - 52, nav_y + 26), "%d / %d" % [page_index + 1, max_p + 1], HORIZONTAL_ALIGNMENT_CENTER, 104, 16, Color("#93C5FD"))

	GameDB.draw_pill(self, _next_rect, Color("#286684") if (_hover_id == "next" and page_index < max_p) else Color("#1D2330"), Color("#475569"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 25), "下一页 ▸", HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#FFFFFF") if page_index < max_p else Color("#64748B"))
