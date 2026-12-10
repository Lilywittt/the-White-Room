class_name BlueTableauDock
extends Control

## 中央牌桌在场蓝牌停驻台
## 1. 优先置顶可发动与可兑现蓝牌，支持滚轮翻页与展开抽屉
## 2. 支持全桌面寻源联动：匹配牌 2px 主题色呼吸高亮框（当前页无匹配时自动翻至首个匹配页），非匹配牌降暗至 0.58
## 3. 微缩卡同步支持 C177 废纸篓（舍弃 ➔ 2⚡/张）与 tokenRedeem 标记满 2 枚右上浮现 兑 +%d⚡ 微章

signal blue_card_action_clicked(card_id: String, global_pos: Vector2)
signal item_tokens_redeem_clicked(card_id: String, global_pos: Vector2)

const PAGE_SIZE := 6
const CARD_W := 168.0
const CARD_H := 102.0
const CARD_GAP := 10.0

var in_play_blue_cards: Array = []
var _sorted_entries: Array = []
var _page_index: int = 0
var _expanded_drawer_open: bool = false
var _highlighted_tag_key: String = ""
var _active_filter_target: String = ""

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

static func _normalize_target_key(raw_key: String) -> String:
	if raw_key == "opportunity":
		return "opp"
	return raw_key

func _card_matches_filter_target(cid: String, cdef: Dictionary, target_key: String) -> bool:
	if target_key.is_empty():
		return false
	var norm_tk := _normalize_target_key(target_key)
	var full_def: Dictionary = cdef
	if full_def.size() <= 2 and not cid.is_empty() and GameDB.cards_by_id.has(cid):
		full_def = GameDB.cards_by_id[cid]

	var scr: Script = GameDB.get_script() as Script
	var first_arg_type := TYPE_DICTIONARY
	if scr != null:
		for m in scr.get_script_method_list():
			if String(m.get("name", "")) == "card_grants_target":
				var m_args: Array = m.get("args", [])
				if not m_args.is_empty():
					first_arg_type = int((m_args[0] as Dictionary).get("type", TYPE_NIL))
				break

	var arg0: Variant = full_def
	if first_arg_type == TYPE_STRING:
		arg0 = cid
	elif first_arg_type == TYPE_NIL:
		arg0 = cid if not cid.is_empty() else full_def

	var raw_res: Variant = GameDB.call("card_grants_target", arg0, norm_tk)
	if typeof(raw_res) == TYPE_BOOL:
		return bool(raw_res)
	if typeof(raw_res) == TYPE_INT or typeof(raw_res) == TYPE_FLOAT:
		return float(raw_res) > 0.0
	return false

func _ensure_matching_page_if_needed() -> bool:
	if _active_filter_target.is_empty() or _sorted_entries.size() <= PAGE_SIZE:
		return false
	var total_cnt := _sorted_entries.size()
	var start_idx := _page_index * PAGE_SIZE
	var end_idx := mini(total_cnt, start_idx + PAGE_SIZE)
	for i in range(start_idx, end_idx):
		var e_cur: Dictionary = _sorted_entries[i]
		var cid_cur := String(e_cur.get("id", ""))
		var cdef_cur: Dictionary = GameDB.cards_by_id.get(cid_cur, e_cur)
		if _card_matches_filter_target(cid_cur, cdef_cur, _active_filter_target):
			return false

	for idx in range(total_cnt):
		var e_any: Dictionary = _sorted_entries[idx]
		var cid_any := String(e_any.get("id", ""))
		var cdef_any: Dictionary = GameDB.cards_by_id.get(cid_any, e_any)
		if _card_matches_filter_target(cid_any, cdef_any, _active_filter_target):
			var target_page := int(idx / PAGE_SIZE)
			if target_page != _page_index:
				_page_index = target_page
				return true
			return false
	return false

func _apply_filter_visual_to_card(pcard: PhysicalCard) -> void:
	if pcard == null or not is_instance_valid(pcard):
		return
	if _active_filter_target.is_empty():
		pcard.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if pcard.has_method("set_filter_highlight"):
			pcard.call("set_filter_highlight", false)
		return

	var cid := pcard.get_card_id()
	var cdef := pcard.get_card_data()
	var matched := _card_matches_filter_target(cid, cdef, _active_filter_target)
	var hi_col := GameDB.target_color(_active_filter_target)
	if matched:
		pcard.modulate = Color(1.0, 1.0, 1.0, 1.0)
		if pcard.has_method("set_filter_highlight"):
			pcard.call("set_filter_highlight", true, hi_col)
	else:
		pcard.modulate = Color(1.0, 1.0, 1.0, 0.58)
		if pcard.has_method("set_filter_highlight"):
			pcard.call("set_filter_highlight", false)

func set_active_filter_target(target_key: String) -> void:
	var norm := _normalize_target_key(target_key)
	if _active_filter_target == norm:
		return
	_active_filter_target = norm
	var page_jumped := _ensure_matching_page_if_needed()
	if page_jumped:
		_hide_preview()
		_rebuild_compact_cards()
	else:
		for c in _card_nodes:
			_apply_filter_visual_to_card(c)
	for dc in _drawer_cards:
		_apply_filter_visual_to_card(dc)
	queue_redraw()

func get_active_filter_target() -> String:
	return _active_filter_target

func sync_dock(blue_entries: Array) -> void:
	in_play_blue_cards = blue_entries.duplicate()
	_sorted_entries = _sort_blue_entries(in_play_blue_cards)
	var max_page := maxi(0, int(ceil(float(_sorted_entries.size()) / float(PAGE_SIZE))) - 1)
	_page_index = clampi(_page_index, 0, max_page)
	_ensure_matching_page_if_needed()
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
	var cdef: Dictionary = GameDB.cards_by_id.get(cid, e).duplicate(true)
	if cid == "C177":
		var pas_c: Dictionary = cdef.get("passive", {}).duplicate(true) if typeof(cdef.get("passive", null)) == TYPE_DICTIONARY else {}
		if int(pas_c.get("discardStaminaBonus", 0)) <= 0:
			pas_c["discardStaminaBonus"] = 1
			cdef["passive"] = pas_c
		var ui_c: Dictionary = cdef.get("uiText", {}).duplicate(true) if typeof(cdef.get("uiText", null)) == TYPE_DICTIONARY else {}
		if String(ui_c.get("passiveText", "")).is_empty():
			ui_c["passiveText"] = "舍弃 ➔ 2⚡/张"
			cdef["uiText"] = ui_c

	var can_act := bool(e.get("can_act", false))
	var used_today := bool(e.get("used_today", false))
	var toks := int(e.get("tokens", -1))

	var has_tr := cdef.has("tokenRedeem") and typeof(cdef["tokenRedeem"]) == TYPE_DICTIONARY
	var min_red_toks := 2
	var per_tok_sta := 3
	var red_bonus := int(e.get("token_redeem_bonus", 0))
	if has_tr:
		var tr_d: Dictionary = cdef["tokenRedeem"]
		min_red_toks = maxi(1, int(tr_d.get("minTokens", 2)))
		per_tok_sta = maxi(1, int(tr_d.get("staminaPerToken", 3)) + red_bonus)

	var qualified_redeem := has_tr and toks >= min_red_toks
	var can_red_action := bool(e.get("can_redeem", qualified_redeem))
	var show_red_badge := can_red_action or qualified_redeem

	var st_info := {
		"playable": true,
		"blue_ready": can_act,
		"blue_used": used_today,
		"can_redeem": show_red_badge,
		"player_context": {"token_redeem_bonus": red_bonus}
	}
	if toks >= 0:
		st_info["tokens"] = toks
	if show_red_badge and toks > 0:
		st_info["redeem_label"] = "兑 +%d⚡" % (toks * per_tok_sta)

	var pcard := PhysicalCard.new()
	parent_node.add_child(pcard)
	pcard.setup_card(cdef, st_info)
	pcard.set_compact_mode(true)
	pcard.set_highlighted_tag(_highlighted_tag_key)
	_apply_filter_visual_to_card(pcard)

	var captured_cid := cid
	var captured_act := can_act
	var captured_used := used_today
	var captured_red_ok := can_red_action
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
		if captured_red_ok:
			Sfx.play_chip_clink(2)
			item_tokens_redeem_clicked.emit(captured_cid, pcard.global_position + pcard.size * 0.5)
		else:
			Sfx.play_error()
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
