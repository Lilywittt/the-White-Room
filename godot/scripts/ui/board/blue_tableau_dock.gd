class_name BlueTableauDock
extends Control

## 中央牌桌在场蓝牌停驻台（v2.1.1 零挤压重叠 + 优先置顶可发动牌 + 分页滚轮 + 全展开抽屉）
## 专为卡牌构筑后期 8~20 张蓝牌设计，每张紧凑蓝牌恒定保持 152×92 黄金清晰尺寸，绝不重叠遮挡或缩成邮票

signal blue_card_action_clicked(card_id: String, global_pos: Vector2)
signal item_tokens_redeem_clicked(card_id: String, global_pos: Vector2)

const PAGE_SIZE := 6
const CARD_W := 152.0
const CARD_H := 92.0
const CARD_GAP := 10.0

var in_play_blue_cards: Array = []
var _sorted_entries: Array = []
var _page_index: int = 0
var _expanded_drawer_open: bool = false
var _highlighted_tag_key: String = ""

var _card_nodes: Array[PhysicalCard] = []
var _drawer_panel: PanelContainer = null
var _drawer_cards: Array[PhysicalCard] = []
var _preview_card: PhysicalCard = null
var _prev_btn: Button
var _next_btn: Button
var _expand_btn: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = false
	_build_nav_controls()

func _build_nav_controls() -> void:
	_prev_btn = Button.new()
	_prev_btn.text = "‹"
	_prev_btn.visible = false
	_prev_btn.custom_minimum_size = Vector2(26, 64)
	_prev_btn.add_theme_font_size_override("font_size", 18)
	_prev_btn.add_theme_stylebox_override("normal", GameDB.make_box(Color("#1E2430"), Color("#4B5B73"), 1, 8, 4, 4))
	_prev_btn.add_theme_stylebox_override("hover", GameDB.make_box(Color("#286684"), Color("#60A5FA"), 1, 8, 4, 4))
	_prev_btn.pressed.connect(func():
		Sfx.play_button()
		_set_page(_page_index - 1)
	)
	add_child(_prev_btn)

	_next_btn = Button.new()
	_next_btn.text = "›"
	_next_btn.visible = false
	_next_btn.custom_minimum_size = Vector2(26, 64)
	_next_btn.add_theme_font_size_override("font_size", 18)
	_next_btn.add_theme_stylebox_override("normal", GameDB.make_box(Color("#1E2430"), Color("#4B5B73"), 1, 8, 4, 4))
	_next_btn.add_theme_stylebox_override("hover", GameDB.make_box(Color("#286684"), Color("#60A5FA"), 1, 8, 4, 4))
	_next_btn.pressed.connect(func():
		Sfx.play_button()
		_set_page(_page_index + 1)
	)
	add_child(_next_btn)

	_expand_btn = Button.new()
	_expand_btn.visible = false
	_expand_btn.custom_minimum_size = Vector2(78, 22)
	_expand_btn.add_theme_font_size_override("font_size", 11)
	_expand_btn.add_theme_stylebox_override("normal", GameDB.make_box(Color("#1E2430"), Color("#526580"), 1, 11, 8, 2))
	_expand_btn.add_theme_stylebox_override("hover", GameDB.make_box(Color("#286684"), Color("#93C5FD"), 1, 11, 8, 2))
	_expand_btn.pressed.connect(func():
		Sfx.play_button()
		_toggle_drawer()
	)
	add_child(_expand_btn)

func sync_dock(blue_entries: Array) -> void:
	in_play_blue_cards = blue_entries.duplicate()
	_sorted_entries = _sort_blue_entries(in_play_blue_cards)
	var max_page := maxi(0, int(ceil(float(_sorted_entries.size()) / float(PAGE_SIZE))) - 1)
	_page_index = clampi(_page_index, 0, max_page)
	if _sorted_entries.size() <= PAGE_SIZE and _expanded_drawer_open:
		_close_drawer()
	_hide_preview()
	_rebuild_compact_cards()
	if _expanded_drawer_open:
		_rebuild_drawer_contents()
	queue_redraw()

func _sort_blue_entries(entries: Array) -> Array:
	var ready_list: Array = []
	var redeem_list: Array = []
	var rest_list: Array = []
	for raw_e in entries:
		var e: Dictionary = raw_e
		var can_act := bool(e.get("can_act", false)) and not bool(e.get("used_today", false))
		var can_red := bool(e.get("can_redeem", false))
		if can_act:
			ready_list.append(e)
		elif can_red:
			redeem_list.append(e)
		else:
			rest_list.append(e)
	var out: Array = []
	out.append_array(ready_list)
	out.append_array(redeem_list)
	out.append_array(rest_list)
	return out

func _set_page(new_page: int) -> void:
	var max_page := maxi(0, int(ceil(float(_sorted_entries.size()) / float(PAGE_SIZE))) - 1)
	var clamped := clampi(new_page, 0, max_page)
	if clamped == _page_index:
		return
	_page_index = clamped
	_hide_preview()
	_rebuild_compact_cards()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if _sorted_entries.size() <= PAGE_SIZE:
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			_set_page(_page_index + 1)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			_set_page(_page_index - 1)
			accept_event()

func get_blue_card_global_pos(card_id: String) -> Vector2:
	for c in _card_nodes:
		if is_instance_valid(c) and c.get_card_id() == card_id:
			return c.global_position + c.size * 0.5
	return global_position + size * 0.5

func _show_preview(cdef: Dictionary, st_info: Dictionary, anchor_node: Control) -> void:
	_hide_preview()
	_preview_card = PhysicalCard.new()
	add_child(_preview_card)
	var full_st := st_info.duplicate()
	full_st["show_quote"] = true
	_preview_card.setup_card(cdef, full_st)
	_preview_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_card.scale = Vector2(1.16, 1.16)
	_preview_card.z_index = 140
	var local_anchor := get_global_transform().affine_inverse() * anchor_node.global_position
	var px := clampf(local_anchor.x - 24.0, 4.0, maxf(4.0, size.x - 188.0 * 1.16 - 8.0))
	var py := local_anchor.y - 322.0
	if global_position.y + py < 56.0:
		py = 56.0 - global_position.y
	_preview_card.position = Vector2(px, py)

func _hide_preview() -> void:
	if _preview_card != null and is_instance_valid(_preview_card):
		_preview_card.queue_free()
	_preview_card = null

func _spawn_compact_card(e: Dictionary, parent_node: Control) -> PhysicalCard:
	var cid := String(e.get("id", ""))
	var cdef: Dictionary = GameDB.cards_by_id.get(cid, e)
	var can_act := bool(e.get("can_act", false))
	var used_today := bool(e.get("used_today", false))
	var toks := int(e.get("tokens", -1))
	var can_red := bool(e.get("can_redeem", false))

	var st_info := {
		"playable": true,
		"blue_ready": can_act,
		"blue_used": used_today,
		"can_redeem": can_red
	}
	if toks >= 0:
		st_info["tokens"] = toks

	var pcard := PhysicalCard.new()
	parent_node.add_child(pcard)
	pcard.setup_card(cdef, st_info)
	pcard.set_compact_mode(true)
	pcard.set_highlighted_tag(_highlighted_tag_key)

	var captured_cid := cid
	var captured_act := can_act
	var captured_used := used_today
	var captured_def := cdef
	var captured_st := st_info
	pcard.card_pressed.connect(func(_id: String):
		if captured_act and not captured_used:
			Sfx.play_button()
			blue_card_action_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
		else:
			Sfx.play_error()
	)
	pcard.blue_action_requested.connect(func(_id: String):
		if captured_act and not captured_used:
			Sfx.play_button()
			blue_card_action_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
		else:
			Sfx.play_error()
	)
	pcard.token_redeem_requested.connect(func(_id: String):
		Sfx.play_chip_clink(2)
		item_tokens_redeem_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
	)
	pcard.mouse_entered.connect(func():
		var tw := pcard.create_tween()
		tw.tween_property(pcard, "scale", Vector2(1.05, 1.05), 0.10)
		pcard.z_index = 28
		_show_preview(captured_def, captured_st, pcard)
	)
	pcard.mouse_exited.connect(func():
		var tw := pcard.create_tween()
		tw.tween_property(pcard, "scale", Vector2.ONE, 0.12)
		pcard.z_index = 0
		_hide_preview()
	)
	return pcard

func _rebuild_compact_cards() -> void:
	for c in _card_nodes:
		if is_instance_valid(c):
			c.queue_free()
	_card_nodes.clear()

	var total_cnt := _sorted_entries.size()
	if total_cnt == 0:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _prev_btn != null:
			_prev_btn.visible = false
			_next_btn.visible = false
			_expand_btn.visible = false
		return

	mouse_filter = Control.MOUSE_FILTER_PASS
	var has_pages := total_cnt > PAGE_SIZE
	var total_pages := int(ceil(float(total_cnt) / float(PAGE_SIZE)))
	var start_idx := _page_index * PAGE_SIZE
	var end_idx := mini(total_cnt, start_idx + PAGE_SIZE)
	var page_cnt := end_idx - start_idx

	var nav_pad := 34.0 if has_pages else 10.0
	var avail_w := maxf(200.0, size.x - nav_pad * 2.0)
	var gap := minf(12.0, maxf(6.0, (avail_w - CARD_W * float(page_cnt)) / float(maxi(1, page_cnt - 1))))
	var row_w := CARD_W * float(page_cnt) + gap * float(maxi(0, page_cnt - 1))
	var sx := (size.x - row_w) * 0.5

	for idx in range(page_cnt):
		var e: Dictionary = _sorted_entries[start_idx + idx]
		var pcard := _spawn_compact_card(e, self)
		pcard.position = Vector2(sx + float(idx) * (CARD_W + gap), 13.0)
		_card_nodes.append(pcard)

	if _prev_btn != null:
		_prev_btn.visible = has_pages
		_next_btn.visible = has_pages
		_expand_btn.visible = has_pages
		if has_pages:
			_prev_btn.disabled = (_page_index <= 0)
			_next_btn.disabled = (_page_index >= total_pages - 1)
			_prev_btn.position = Vector2(4.0, 26.0)
			_next_btn.position = Vector2(size.x - 30.0, 26.0)
			_expand_btn.text = ("收起 " if _expanded_drawer_open else "全部 ") + str(total_cnt)
			_expand_btn.position = Vector2(size.x - 90.0, -10.0)
			_prev_btn.z_index = 35
			_next_btn.z_index = 35
			_expand_btn.z_index = 40

func _toggle_drawer() -> void:
	if _expanded_drawer_open:
		_close_drawer()
	else:
		_open_drawer()
	if _expand_btn != null and _expand_btn.visible:
		_expand_btn.text = ("收起 " if _expanded_drawer_open else "全部 ") + str(_sorted_entries.size())

func _open_drawer() -> void:
	_close_drawer()
	_expanded_drawer_open = true
	_drawer_panel = PanelContainer.new()
	_drawer_panel.z_index = 95
	_drawer_panel.add_theme_stylebox_override("panel", GameDB.make_box(Color("#F2F4F8", 0.98), Color("#3B5575"), 2, 14, 14, 12))
	add_child(_drawer_panel)
	_rebuild_drawer_contents()
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		_drawer_panel.pivot_offset = Vector2(_drawer_panel.size.x * 0.5, _drawer_panel.size.y)
		_drawer_panel.scale = Vector2(0.95, 0.95)
		_drawer_panel.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_drawer_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_drawer_panel, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _close_drawer() -> void:
	_expanded_drawer_open = false
	_drawer_cards.clear()
	if _drawer_panel != null and is_instance_valid(_drawer_panel):
		_drawer_panel.queue_free()
	_drawer_panel = null

func set_highlighted_tag(tag_key: String) -> void:
	if _highlighted_tag_key == tag_key:
		return
	_highlighted_tag_key = tag_key
	for c in _card_nodes:
		if is_instance_valid(c):
			c.set_highlighted_tag(tag_key)
	for dc in _drawer_cards:
		if is_instance_valid(dc):
			dc.set_highlighted_tag(tag_key)

func _rebuild_drawer_contents() -> void:
	if _drawer_panel == null or not is_instance_valid(_drawer_panel):
		return
	for ch in _drawer_panel.get_children():
		ch.queue_free()
	_drawer_cards.clear()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_drawer_panel.add_child(vb)

	var top_hb := HBoxContainer.new()
	vb.add_child(top_hb)
	var title_lbl := Label.new()
	title_lbl.text = "蓝牌 · %d 张" % _sorted_entries.size()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_override("font", GameDB.font_bold)
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", GameDB.COL_INK)
	top_hb.add_child(title_lbl)

	var close_b := Button.new()
	close_b.text = "收起"
	close_b.custom_minimum_size = Vector2(64, 26)
	close_b.add_theme_font_size_override("font_size", 12)
	close_b.pressed.connect(func():
		Sfx.play_button()
		_close_drawer()
		if _expand_btn != null and _expand_btn.visible:
			_expand_btn.text = "全部 " + str(_sorted_entries.size())
	)
	top_hb.add_child(close_b)

	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)

	for raw_e in _sorted_entries:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(CARD_W, CARD_H)
		grid.add_child(holder)
		var pc := _spawn_compact_card(raw_e as Dictionary, holder)
		pc.position = Vector2.ZERO
		_drawer_cards.append(pc)

	var rows := int(ceil(float(_sorted_entries.size()) / 6.0))
	var dw := 6.0 * CARD_W + 5.0 * 10.0 + 28.0
	var dh := float(rows) * CARD_H + float(maxi(0, rows - 1)) * 10.0 + 62.0
	_drawer_panel.size = Vector2(dw, dh)
	_drawer_panel.position = Vector2((size.x - dw) * 0.5, -dh - 14.0)

func _draw() -> void:
	if _sorted_entries.is_empty():
		return
	var tray := Rect2(4, 6, size.x - 8, size.y - 8)
	GameDB.draw_pill(self, tray, Color(0.11, 0.14, 0.20, 0.07), Color(0.42, 0.50, 0.62, 0.34), 1, 14)

	if _sorted_entries.size() > PAGE_SIZE and GameDB.font_num != null:
		var total_pages := int(ceil(float(_sorted_entries.size()) / float(PAGE_SIZE)))
		var ptxt := "%d / %d" % [_page_index + 1, total_pages]
		var pill_r := Rect2(14.0, -8.0, 48.0, 18.0)
		GameDB.draw_pill(self, pill_r, Color("#1E2430"), Color("#526580"), 1, 9)
		draw_string(GameDB.font_num, Vector2(pill_r.position.x, pill_r.position.y + 13.0), ptxt, HORIZONTAL_ALIGNMENT_CENTER, pill_r.size.x, 11, Color("#E2E8F0"))
