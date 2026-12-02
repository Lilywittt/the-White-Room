extends Control

const MAX_ACTIVE_ITEMS: int = 5
const STAT_DURATION: float = 2.8
const FRAG_DURATION: float = 4.0

var suppress_toasts: bool = false

var _vbox: VBoxContainer = null
var _items: Array[Dictionary] = []


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -436.0
	offset_right = -24.0
	offset_top = 74.0
	offset_bottom = 680.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 10)
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vbox)
	_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vbox.offset_left = 0.0
	_vbox.offset_top = 0.0
	_vbox.offset_right = 0.0
	_vbox.offset_bottom = 0.0

	if StoryState != null:
		if not StoryState.stat_changed.is_connected(_on_stat_changed):
			StoryState.stat_changed.connect(_on_stat_changed)
		if not StoryState.fragment_unlocked.is_connected(_on_fragment_unlocked):
			StoryState.fragment_unlocked.connect(_on_fragment_unlocked)


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	var idx := _items.size() - 1
	while idx >= 0:
		var entry := _items[idx]
		var node: Control = entry["node"]
		if not is_instance_valid(node):
			_items.remove_at(idx)
			idx -= 1
			continue
		var elapsed: float = float(entry["elapsed"]) + delta
		var total: float = float(entry["duration"])
		entry["elapsed"] = elapsed
		if elapsed >= total:
			node.queue_free()
			_items.remove_at(idx)
		elif elapsed > total - 0.45:
			var remain := (total - elapsed) / 0.45
			node.modulate.a = clampf(remain, 0.0, 1.0)
		elif elapsed < 0.18:
			node.modulate.a = clampf(elapsed / 0.18, 0.0, 1.0)
		else:
			node.modulate.a = 1.0
		idx -= 1


func clear_all() -> void:
	for entry in _items:
		var n: Control = entry["node"]
		if is_instance_valid(n):
			n.queue_free()
	_items.clear()


func _on_stat_changed(stat_key: String, delta_val: int, new_val: int) -> void:
	if suppress_toasts:
		return
	push_stat_delta(stat_key, delta_val, new_val)


func _on_fragment_unlocked(frag_id: String, is_new: bool) -> void:
	if suppress_toasts:
		return
	push_fragment_toast(frag_id, is_new)


func push_stat_delta(stat_key: String, delta_val: int, _new_val: int = 0) -> void:
	if delta_val == 0:
		return
	_trim_overflow()

	var is_pos := delta_val > 0
	var border_col := Color(0.46, 0.84, 0.78, 0.72) if is_pos else Color(0.88, 0.44, 0.48, 0.72)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel",
		RpgDB.make_panel_style(Color(0.048, 0.062, 0.090, 0.92), border_col, 1, 5, 14, 8)
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var icon_tex := RpgDB.get_stat_icon(stat_key)
	if icon_tex != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(22.0, 22.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_rect)

	var name_lbl := Label.new()
	name_lbl.text = RpgDB.get_stat_label(stat_key)
	name_lbl.add_theme_font_size_override("font_size", 19)
	name_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98, 1.0))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_lbl)

	var val_lbl := Label.new()
	var sign_prefix := "+" if delta_val > 0 else ""
	val_lbl.text = "%s%d" % [sign_prefix, delta_val]
	if RpgDB.font_bold != null:
		val_lbl.add_theme_font_override("font", RpgDB.font_bold)
	val_lbl.add_theme_font_size_override("font_size", 20)
	val_lbl.add_theme_color_override(
		"font_color",
		Color(0.52, 0.95, 0.84, 1.0) if is_pos else Color(0.98, 0.54, 0.56, 1.0)
	)
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(val_lbl)

	_vbox.add_child(card)
	_items.append({
		"node": card,
		"elapsed": 0.0,
		"duration": STAT_DURATION,
	})


func push_fragment_toast(frag_id: String, _is_new: bool = true) -> void:
	var frag := RpgDB.get_fragment(frag_id)
	if frag.is_empty():
		return
	_trim_overflow()

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(396.0, 0.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_END
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := RpgDB.make_panel_style(
		Color(0.042, 0.068, 0.112, 0.95),
		Color(0.56, 0.86, 1.0, 0.88),
		2,
		6,
		16,
		12
	)
	sb.shadow_color = Color(0.14, 0.52, 0.88, 0.28)
	sb.shadow_size = 10
	card.add_theme_stylebox_override("panel", sb)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(col)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_row)

	var mem_icon := RpgDB.get_stat_icon("memory")
	if mem_icon != null:
		var m_rect := TextureRect.new()
		m_rect.texture = mem_icon
		m_rect.custom_minimum_size = Vector2(22.0, 22.0)
		m_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(m_rect)

	var title_lbl := Label.new()
	title_lbl.text = str(frag.get("name", frag_id))
	if RpgDB.font_bold != null:
		title_lbl.add_theme_font_override("font", RpgDB.font_bold)
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", Color(0.76, 0.93, 1.0, 1.0))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(title_lbl)

	var tags: Array = frag.get("tags", [])
	for t in tags:
		var t_tex := RpgDB.get_tag_icon(str(t))
		if t_tex != null:
			var t_rect := TextureRect.new()
			t_rect.texture = t_tex
			t_rect.custom_minimum_size = Vector2(20.0, 20.0)
			t_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			t_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_row.add_child(t_rect)

	var quote_txt := str(frag.get("memory_quote", ""))
	if not quote_txt.is_empty():
		var metrics := RpgDB.measure_text_paragraph(quote_txt, RpgDB.font_regular, 17, 360.0)
		var q_sz: Vector2 = metrics.get("size", Vector2(360.0, 24.0))
		var q_lbl := Label.new()
		q_lbl.text = quote_txt
		q_lbl.add_theme_font_size_override("font_size", 17)
		q_lbl.add_theme_constant_override("line_spacing", 4)
		q_lbl.add_theme_color_override("font_color", Color(0.86, 0.91, 0.96, 0.95))
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_lbl.clip_text = false
		q_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		q_lbl.custom_minimum_size = Vector2(360.0, q_sz.y + 6.0)
		q_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(q_lbl)

	_vbox.add_child(card)
	_items.append({
		"node": card,
		"elapsed": 0.0,
		"duration": FRAG_DURATION,
	})


func _trim_overflow() -> void:
	while _items.size() >= MAX_ACTIVE_ITEMS:
		var oldest := _items[0]
		var n: Control = oldest["node"]
		if is_instance_valid(n):
			n.queue_free()
		_items.remove_at(0)
