extends Control

signal start_game_requested()
signal continue_game_requested()
signal jump_chapter_requested(ep_idx: int)
signal slot_loaded_requested()
signal fast_toggle_requested()
signal skip_requested()
signal return_title_requested()
signal modal_visibility_changed(is_blocking: bool)

const TAG_ORDER: Array[String] = [
	"psy",
	"trust",
	"clue",
	"scheme",
	"freedom",
	"sanity",
	"truth",
	"bond",
	"outside",
	"place",
	"item",
	"event",
]

const STAT_ORDER: Array[String] = [
	"exp_value",
	"authority",
	"sanity",
	"bond",
	"truth",
]

var _in_title_mode: bool = true
var _in_ending_mode: bool = false
var _active_modal: String = ""
var _selected_mem_ep: String = "Episode-01"
var _save_panel_mode: String = "save"
var _save_from_title: bool = false

var _title_root: Control = null
var _top_bar: PanelContainer = null
var _btn_fast: Button = null

var _modal_backdrop: ColorRect = null
var _status_panel: PanelContainer = null
var _status_body: VBoxContainer = null

var _memory_panel: PanelContainer = null
var _memory_count_lbl: Label = null
var _memory_tab_row: HBoxContainer = null
var _memory_grid: GridContainer = null

var _chapters_panel: PanelContainer = null
var _chapters_list: VBoxContainer = null

var _saveload_panel: PanelContainer = null
var _saveload_title_lbl: Label = null
var _btn_tab_save: Button = null
var _btn_tab_load: Button = null
var _slots_grid: GridContainer = null

var _ending_root: ColorRect = null
var _ending_quotes_box: VBoxContainer = null
var _ending_stats_row: HBoxContainer = null


func _ready() -> void:
	_fill_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_top_right_bar()
	_build_title_overlay()
	_build_ending_overlay()
	_build_modal_backdrop_and_panels()
	show_title_mode()


func _fill_full_rect(ctrl: Control) -> void:
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


func is_blocking_world() -> bool:
	return _in_title_mode or _in_ending_mode or not _active_modal.is_empty()


func get_active_panel_name() -> String:
	if not _active_modal.is_empty():
		return _active_modal
	if _in_ending_mode:
		return "ending"
	if _in_title_mode:
		return "title"
	return ""


func set_fast_button_active(enabled: bool) -> void:
	if _btn_fast == null:
		return
	if enabled:
		_btn_fast.add_theme_color_override("font_color", Color(0.48, 0.92, 1.0, 1.0))
	else:
		_btn_fast.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98, 1.0))


func show_title_mode() -> void:
	_in_title_mode = true
	_in_ending_mode = false
	_active_modal = ""
	_sync_visibility()


func enter_gameplay_mode() -> void:
	_in_title_mode = false
	_in_ending_mode = false
	_active_modal = ""
	_sync_visibility()


func show_ending_mode() -> void:
	_in_title_mode = false
	_in_ending_mode = true
	_active_modal = ""
	_refresh_ending_content()
	_sync_visibility()


func open_panel(panel_name: String) -> void:
	var clean := panel_name.strip_edges().to_lower()
	if clean.is_empty() or clean == "none" or clean == "close":
		close_modal()
		return
	if clean == "title":
		show_title_mode()
		return
	if clean == "ending":
		show_ending_mode()
		return

	match clean:
		"status":
			_active_modal = "status"
			_refresh_status_panel()
		"memory":
			_active_modal = "memory"
			_selected_mem_ep = RpgDB.get_episode_key(StoryState.current_episode_idx)
			_refresh_memory_panel()
		"chapters", "chapter":
			_active_modal = "chapters"
			_refresh_chapters_panel()
		"save":
			_active_modal = "saveload"
			_save_panel_mode = "save"
			_save_from_title = false
			_refresh_saveload_panel()
		"load":
			_active_modal = "saveload"
			_save_panel_mode = "load"
			_save_from_title = _in_title_mode
			_refresh_saveload_panel()
	_sync_visibility()


func close_modal() -> void:
	_active_modal = ""
	_sync_visibility()


func _sync_visibility() -> void:
	if _title_root != null:
		_title_root.visible = _in_title_mode and _active_modal.is_empty()
	if _ending_root != null:
		_ending_root.visible = _in_ending_mode and _active_modal.is_empty()
	if _top_bar != null:
		_top_bar.visible = (not _in_title_mode) and (not _in_ending_mode)

	if _modal_backdrop != null:
		_modal_backdrop.visible = not _active_modal.is_empty()
	if _status_panel != null:
		_status_panel.visible = (_active_modal == "status")
	if _memory_panel != null:
		_memory_panel.visible = (_active_modal == "memory")
	if _chapters_panel != null:
		_chapters_panel.visible = (_active_modal == "chapters")
	if _saveload_panel != null:
		_saveload_panel.visible = (_active_modal == "saveload")

	modal_visibility_changed.emit(is_blocking_world())


func _build_top_right_bar() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopRightToolbar"
	_top_bar.anchor_left = 1.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = -24.0
	_top_bar.offset_right = -24.0
	_top_bar.offset_top = 18.0
	_top_bar.offset_bottom = 66.0
	_top_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_top_bar.add_theme_stylebox_override(
		"panel",
		RpgDB.make_panel_style(Color(0.042, 0.054, 0.078, 0.86), Color(0.54, 0.66, 0.80, 0.42), 1, 6, 10, 6)
	)
	add_child(_top_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_top_bar.add_child(row)

	var defs := [
		{"text": "状态", "act": "status"},
		{"text": "记忆", "act": "memory"},
		{"text": "章节", "act": "chapters"},
		{"text": "存档", "act": "save"},
		{"text": "快进", "act": "fast"},
		{"text": "跳过", "act": "skip"},
		{"text": "返回", "act": "return"},
	]
	for d in defs:
		var btn := _make_compact_button(str(d["text"]), Vector2(72.0, 36.0), 18)
		var act := str(d["act"])
		if act == "fast":
			_btn_fast = btn
		btn.pressed.connect(func() -> void:
			RpgSfx.play_sfx("click")
			match act:
				"status", "memory", "chapters", "save":
					open_panel(act)
				"fast":
					fast_toggle_requested.emit()
				"skip":
					skip_requested.emit()
				"return":
					return_title_requested.emit()
		)
		row.add_child(btn)


func _build_title_overlay() -> void:
	_title_root = Control.new()
	_title_root.name = "TitleOverlay"
	_title_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_title_root)
	_fill_full_rect(_title_root)

	var top_vignette := ColorRect.new()
	top_vignette.anchor_left = 0.0
	top_vignette.anchor_right = 1.0
	top_vignette.anchor_top = 0.0
	top_vignette.anchor_bottom = 0.0
	top_vignette.offset_top = 0.0
	top_vignette.offset_bottom = 248.0
	top_vignette.color = Color(0.025, 0.032, 0.046, 0.72)
	top_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(top_vignette)

	var bottom_vignette := ColorRect.new()
	bottom_vignette.anchor_left = 0.0
	bottom_vignette.anchor_right = 1.0
	bottom_vignette.anchor_top = 1.0
	bottom_vignette.anchor_bottom = 1.0
	bottom_vignette.offset_top = -236.0
	bottom_vignette.offset_bottom = 0.0
	bottom_vignette.color = Color(0.025, 0.032, 0.046, 0.78)
	bottom_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(bottom_vignette)

	var title_lbl := Label.new()
	title_lbl.text = "白屋"
	if RpgDB.font_bold != null:
		title_lbl.add_theme_font_override("font", RpgDB.font_bold)
	title_lbl.add_theme_font_size_override("font_size", 76)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.98))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.anchor_left = 0.0
	title_lbl.anchor_right = 1.0
	title_lbl.anchor_top = 0.0
	title_lbl.anchor_bottom = 0.0
	title_lbl.offset_top = 68.0
	title_lbl.offset_bottom = 186.0
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(title_lbl)

	var thin_line := ColorRect.new()
	thin_line.anchor_left = 0.5
	thin_line.anchor_right = 0.5
	thin_line.anchor_top = 0.0
	thin_line.anchor_bottom = 0.0
	thin_line.offset_left = -120.0
	thin_line.offset_right = 120.0
	thin_line.offset_top = 194.0
	thin_line.offset_bottom = 196.0
	thin_line.color = Color(0.62, 0.80, 0.96, 0.50)
	thin_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(thin_line)

	var menu_center := CenterContainer.new()
	menu_center.anchor_left = 0.0
	menu_center.anchor_right = 1.0
	menu_center.anchor_top = 1.0
	menu_center.anchor_bottom = 1.0
	menu_center.offset_top = -188.0
	menu_center.offset_bottom = -64.0
	menu_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(menu_center)

	var menu_row := HBoxContainer.new()
	menu_row.add_theme_constant_override("separation", 22)
	menu_center.add_child(menu_row)

	var items := [
		{"text": "开始", "act": "start"},
		{"text": "继续", "act": "continue"},
		{"text": "章节", "act": "chapters"},
		{"text": "记忆", "act": "memory"},
		{"text": "读档", "act": "load"},
	]
	for item in items:
		var btn := _make_compact_button(str(item["text"]), Vector2(156.0, 56.0), 24)
		var act := str(item["act"])
		btn.pressed.connect(func() -> void:
			RpgSfx.play_sfx("click")
			match act:
				"start":
					start_game_requested.emit()
				"continue":
					continue_game_requested.emit()
				"chapters":
					open_panel("chapters")
				"memory":
					open_panel("memory")
				"load":
					open_panel("load")
		)
		menu_row.add_child(btn)


func _build_ending_overlay() -> void:
	_ending_root = ColorRect.new()
	_ending_root.name = "EndingOverlay"
	_ending_root.color = Color(0.024, 0.030, 0.044, 0.86)
	_ending_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_ending_root.visible = false
	add_child(_ending_root)
	_fill_full_rect(_ending_root)

	var center := CenterContainer.new()
	_ending_root.add_child(center)
	_fill_full_rect(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1180.0, 640.0)
	var sb := RpgDB.make_panel_style(
		Color(0.042, 0.055, 0.082, 0.96),
		Color(0.62, 0.82, 0.98, 0.78),
		2,
		8,
		48,
		40
	)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	sb.shadow_size = 24
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 32)
	card.add_child(col)

	var header_lbl := Label.new()
	header_lbl.text = "Episode-07  夜色喧嚣落幕"
	if RpgDB.font_bold != null:
		header_lbl.add_theme_font_override("font", RpgDB.font_bold)
	header_lbl.add_theme_font_size_override("font_size", 26)
	header_lbl.add_theme_color_override("font_color", Color(0.72, 0.86, 0.98, 0.92))
	header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(header_lbl)

	var sep1 := ColorRect.new()
	sep1.custom_minimum_size = Vector2(0.0, 1.0)
	sep1.color = Color(0.52, 0.68, 0.84, 0.35)
	col.add_child(sep1)

	_ending_quotes_box = VBoxContainer.new()
	_ending_quotes_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ending_quotes_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_ending_quotes_box.add_theme_constant_override("separation", 18)
	col.add_child(_ending_quotes_box)

	var sep2 := ColorRect.new()
	sep2.custom_minimum_size = Vector2(0.0, 1.0)
	sep2.color = Color(0.52, 0.68, 0.84, 0.35)
	col.add_child(sep2)

	var stats_center := CenterContainer.new()
	col.add_child(stats_center)

	_ending_stats_row = HBoxContainer.new()
	_ending_stats_row.add_theme_constant_override("separation", 28)
	stats_center.add_child(_ending_stats_row)

	var btn_center := CenterContainer.new()
	col.add_child(btn_center)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 24)
	btn_center.add_child(btn_row)

	var btn_ch := _make_compact_button("章节", Vector2(148.0, 48.0), 22)
	btn_ch.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		open_panel("chapters")
	)
	btn_row.add_child(btn_ch)

	var btn_mem := _make_compact_button("记忆", Vector2(148.0, 48.0), 22)
	btn_mem.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		open_panel("memory")
	)
	btn_row.add_child(btn_mem)

	var btn_ret := _make_compact_button("返回", Vector2(148.0, 48.0), 22)
	btn_ret.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		return_title_requested.emit()
	)
	btn_row.add_child(btn_ret)


func _refresh_ending_content() -> void:
	for c in _ending_quotes_box.get_children():
		c.queue_free()
	for c in _ending_stats_row.get_children():
		c.queue_free()

	var summary := StoryState.get_ending_summary()
	var quotes: Array = summary.get("quotes", [])
	for q in quotes:
		var qlbl := Label.new()
		qlbl.text = str(q)
		if RpgDB.font_regular != null:
			qlbl.add_theme_font_override("font", RpgDB.font_regular)
		qlbl.add_theme_font_size_override("font_size", 32)
		qlbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
		qlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qlbl.clip_text = false
		qlbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		_ending_quotes_box.add_child(qlbl)

	for sk in STAT_ORDER:
		var val := StoryState.get_stat_value(sk)
		_ending_stats_row.add_child(_make_stat_chip(sk, RpgDB.get_stat_label(sk), str(val)))

	var mem_str := "%d / %d" % [int(summary.get("unlocked_count", 0)), int(summary.get("total_fragments", 60))]
	_ending_stats_row.add_child(_make_stat_chip("memory", "记忆", mem_str))


func _make_stat_chip(icon_key: String, label_txt: String, val_txt: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override(
		"panel",
		RpgDB.make_panel_style(Color(0.068, 0.088, 0.125, 0.92), Color(0.46, 0.60, 0.76, 0.45), 1, 5, 14, 10)
	)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	chip.add_child(row)

	var tex := RpgDB.get_stat_icon(icon_key)
	if tex != null:
		var ir := TextureRect.new()
		ir.texture = tex
		ir.custom_minimum_size = Vector2(22.0, 22.0)
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ir)

	var nl := Label.new()
	nl.text = label_txt
	nl.add_theme_font_size_override("font_size", 19)
	nl.add_theme_color_override("font_color", Color(0.78, 0.86, 0.94, 0.95))
	row.add_child(nl)

	var vl := Label.new()
	vl.text = val_txt
	if RpgDB.font_bold != null:
		vl.add_theme_font_override("font", RpgDB.font_bold)
	vl.add_theme_font_size_override("font_size", 21)
	vl.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	row.add_child(vl)
	return chip


func _build_modal_backdrop_and_panels() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.name = "ModalBackdrop"
	_modal_backdrop.color = Color(0.018, 0.024, 0.036, 0.76)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	add_child(_modal_backdrop)
	_fill_full_rect(_modal_backdrop)

	var center := CenterContainer.new()
	_modal_backdrop.add_child(center)
	_fill_full_rect(center)

	_build_status_panel(center)
	_build_memory_panel(center)
	_build_chapters_panel(center)
	_build_saveload_panel(center)


func _make_modal_frame(min_sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_sz
	var sb := RpgDB.make_panel_style(
		Color(0.044, 0.056, 0.082, 0.97),
		Color(0.58, 0.74, 0.90, 0.72),
		2,
		8,
		32,
		26
	)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	sb.shadow_size = 20
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	return p


func _make_modal_header(title_text: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var t_lbl := Label.new()
	t_lbl.text = title_text
	if RpgDB.font_bold != null:
		t_lbl.add_theme_font_override("font", RpgDB.font_bold)
	t_lbl.add_theme_font_size_override("font_size", 28)
	t_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t_lbl)

	var extra_lbl := Label.new()
	extra_lbl.add_theme_font_size_override("font_size", 21)
	extra_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.98, 0.95))
	row.add_child(extra_lbl)

	var btn_close := _make_compact_button("关闭", Vector2(88.0, 40.0), 19)
	btn_close.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		close_modal()
	)
	row.add_child(btn_close)

	return {
		"row": row,
		"title": t_lbl,
		"extra": extra_lbl,
		"close": btn_close,
	}


func _build_status_panel(parent_center: CenterContainer) -> void:
	_status_panel = _make_modal_frame(Vector2(980.0, 620.0))
	parent_center.add_child(_status_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	_status_panel.add_child(col)

	var hdr := _make_modal_header("状态")
	col.add_child(hdr["row"])

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.48, 0.62, 0.78, 0.32)
	col.add_child(sep)

	_status_body = VBoxContainer.new()
	_status_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_body.add_theme_constant_override("separation", 18)
	col.add_child(_status_body)


func _refresh_status_panel() -> void:
	for c in _status_body.get_children():
		c.queue_free()

	var bars_box := VBoxContainer.new()
	bars_box.add_theme_constant_override("separation", 14)
	_status_body.add_child(bars_box)

	var max_map := {
		"exp_value": 100,
		"authority": 20,
		"sanity": 100,
		"bond": 100,
		"truth": 12,
	}
	var color_map := {
		"exp_value": Color(0.48, 0.80, 0.96, 0.92),
		"authority": Color(0.92, 0.76, 0.44, 0.92),
		"sanity": Color(0.46, 0.88, 0.76, 0.92),
		"bond": Color(0.62, 0.86, 1.0, 0.95),
		"truth": Color(0.78, 0.66, 0.98, 0.92),
	}

	for sk in STAT_ORDER:
		var val := StoryState.get_stat_value(sk)
		var max_v: int = int(max_map.get(sk, 100))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		bars_box.add_child(row)

		var ic := RpgDB.get_stat_icon(sk)
		if ic != null:
			var ir := TextureRect.new()
			ir.texture = ic
			ir.custom_minimum_size = Vector2(26.0, 26.0)
			ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(ir)

		var n_lbl := Label.new()
		n_lbl.text = RpgDB.get_stat_label(sk)
		n_lbl.custom_minimum_size = Vector2(128.0, 0.0)
		n_lbl.add_theme_font_size_override("font_size", 21)
		row.add_child(n_lbl)

		var bar_bg := PanelContainer.new()
		bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_bg.custom_minimum_size = Vector2(400.0, 18.0)
		bar_bg.add_theme_stylebox_override(
			"panel",
			RpgDB.make_panel_style(Color(0.08, 0.10, 0.14, 0.95), Color(0.36, 0.46, 0.58, 0.45), 1, 4, 0, 0)
		)
		row.add_child(bar_bg)

		var bar_holder := Control.new()
		bar_bg.add_child(bar_holder)
		_fill_full_rect(bar_holder)

		var ratio := clampf(float(val) / float(maxi(1, max_v)), 0.0, 1.0)
		var fill := ColorRect.new()
		fill.anchor_left = 0.0
		fill.anchor_top = 0.0
		fill.anchor_bottom = 1.0
		fill.anchor_right = ratio
		fill.color = color_map.get(sk, Color(0.55, 0.85, 1.0, 0.9))
		bar_holder.add_child(fill)

		var v_lbl := Label.new()
		if sk == "sanity" or sk == "bond":
			v_lbl.text = "%d / 100" % val
		else:
			v_lbl.text = str(val)
		if RpgDB.font_bold != null:
			v_lbl.add_theme_font_override("font", RpgDB.font_bold)
		v_lbl.custom_minimum_size = Vector2(110.0, 0.0)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.add_theme_font_size_override("font_size", 21)
		row.add_child(v_lbl)

	var sep2 := ColorRect.new()
	sep2.custom_minimum_size = Vector2(0.0, 1.0)
	sep2.color = Color(0.48, 0.62, 0.78, 0.30)
	_status_body.add_child(sep2)

	var mem_row := HBoxContainer.new()
	mem_row.add_theme_constant_override("separation", 10)
	_status_body.add_child(mem_row)

	var m_ic := RpgDB.get_stat_icon("memory")
	if m_ic != null:
		var mr := TextureRect.new()
		mr.texture = m_ic
		mr.custom_minimum_size = Vector2(24.0, 24.0)
		mr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mem_row.add_child(mr)

	var m_lbl := Label.new()
	m_lbl.text = "记忆  %d / %d" % [StoryState.unlocked_fragments.size(), RpgDB.fragments.size()]
	if RpgDB.font_bold != null:
		m_lbl.add_theme_font_override("font", RpgDB.font_bold)
	m_lbl.add_theme_font_size_override("font_size", 22)
	m_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0, 1.0))
	mem_row.add_child(m_lbl)

	var tag_counts: Dictionary = {}
	for tk in TAG_ORDER:
		tag_counts[tk] = 0
	for fid in StoryState.unlocked_fragments:
		var frag := RpgDB.get_fragment(fid)
		var ftags: Array = frag.get("tags", [])
		for tg in ftags:
			var ts := str(tg)
			tag_counts[ts] = int(tag_counts.get(ts, 0)) + 1

	var tag_grid := GridContainer.new()
	tag_grid.columns = 4
	tag_grid.add_theme_constant_override("h_separation", 16)
	tag_grid.add_theme_constant_override("v_separation", 12)
	_status_body.add_child(tag_grid)

	for tk in TAG_ORDER:
		var t_card := PanelContainer.new()
		t_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_card.add_theme_stylebox_override(
			"panel",
			RpgDB.make_panel_style(Color(0.065, 0.082, 0.118, 0.90), Color(0.42, 0.54, 0.68, 0.38), 1, 5, 12, 8)
		)
		var trow := HBoxContainer.new()
		trow.add_theme_constant_override("separation", 8)
		t_card.add_child(trow)

		var t_tex := RpgDB.get_tag_icon(tk)
		if t_tex != null:
			var tr := TextureRect.new()
			tr.texture = t_tex
			tr.custom_minimum_size = Vector2(22.0, 22.0)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			trow.add_child(tr)

		var t_name := Label.new()
		t_name.text = str(RpgDB.tag_labels.get(tk, tk))
		t_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_name.add_theme_font_size_override("font_size", 19)
		trow.add_child(t_name)

		var t_cnt := Label.new()
		t_cnt.text = str(tag_counts.get(tk, 0))
		if RpgDB.font_bold != null:
			t_cnt.add_theme_font_override("font", RpgDB.font_bold)
		t_cnt.add_theme_font_size_override("font_size", 19)
		t_cnt.add_theme_color_override("font_color", Color(0.76, 0.92, 1.0, 1.0))
		trow.add_child(t_cnt)

		tag_grid.add_child(t_card)


func _build_memory_panel(parent_center: CenterContainer) -> void:
	_memory_panel = _make_modal_frame(Vector2(1540.0, 860.0))
	parent_center.add_child(_memory_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_memory_panel.add_child(col)

	var hdr := _make_modal_header("记忆")
	_memory_count_lbl = hdr["extra"]
	col.add_child(hdr["row"])

	_memory_tab_row = HBoxContainer.new()
	_memory_tab_row.add_theme_constant_override("separation", 10)
	col.add_child(_memory_tab_row)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.48, 0.62, 0.78, 0.32)
	col.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_memory_grid = GridContainer.new()
	_memory_grid.columns = 3
	_memory_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_memory_grid.add_theme_constant_override("h_separation", 18)
	_memory_grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(_memory_grid)


func _refresh_memory_panel() -> void:
	_memory_count_lbl.text = "%d / %d" % [StoryState.unlocked_fragments.size(), RpgDB.fragments.size()]

	for c in _memory_tab_row.get_children():
		c.queue_free()
	for c in _memory_grid.get_children():
		c.queue_free()

	for i in range(1, 8):
		var ep_k := "Episode-%02d" % i
		var ep_frags := RpgDB.get_episode_fragments(ep_k)
		var unl := StoryState.get_unlocked_count_for_episode(ep_k)
		var btn := _make_compact_button("%s  %d/%d" % [ep_k, unl, ep_frags.size()], Vector2(186.0, 40.0), 17)
		if ep_k == _selected_mem_ep:
			btn.add_theme_stylebox_override(
				"normal",
				RpgDB.make_panel_style(Color(0.18, 0.27, 0.38, 0.98), Color(0.62, 0.88, 1.0, 0.95), 2, 5, 12, 6)
			)
		var cap_k := ep_k
		btn.pressed.connect(func() -> void:
			RpgSfx.play_sfx("click")
			_selected_mem_ep = cap_k
			_refresh_memory_panel()
		)
		_memory_tab_row.add_child(btn)

	var list := RpgDB.get_episode_fragments(_selected_mem_ep)
	var mem_icon := RpgDB.get_stat_icon("memory")

	for item in list:
		if not (item is Dictionary):
			continue
		var fid := str(item.get("id", ""))
		var unlocked := StoryState.is_fragment_unlocked(fid)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(468.0, 178.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if unlocked:
			card.add_theme_stylebox_override(
				"panel",
				RpgDB.make_panel_style(Color(0.062, 0.084, 0.125, 0.95), Color(0.56, 0.82, 0.98, 0.78), 1, 6, 18, 14)
			)
		else:
			card.add_theme_stylebox_override(
				"panel",
				RpgDB.make_panel_style(Color(0.042, 0.048, 0.064, 0.82), Color(0.28, 0.32, 0.40, 0.35), 1, 6, 18, 14)
			)

		var c_vbox := VBoxContainer.new()
		c_vbox.add_theme_constant_override("separation", 10)
		card.add_child(c_vbox)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		c_vbox.add_child(top)

		if mem_icon != null:
			var mr := TextureRect.new()
			mr.texture = mem_icon
			mr.custom_minimum_size = Vector2(22.0, 22.0)
			mr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mr.modulate = Color(1.0, 1.0, 1.0, 0.95) if unlocked else Color(0.4, 0.45, 0.5, 0.45)
			top.add_child(mr)

		var name_lbl := Label.new()
		name_lbl.text = str(item.get("name", fid)) if unlocked else "?"
		if RpgDB.font_bold != null:
			name_lbl.add_theme_font_override("font", RpgDB.font_bold)
		name_lbl.add_theme_font_size_override("font_size", 21)
		name_lbl.add_theme_color_override(
			"font_color",
			Color(0.84, 0.95, 1.0, 1.0) if unlocked else Color(0.44, 0.48, 0.55, 0.65)
		)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_lbl)

		var tags: Array = item.get("tags", [])
		for tg in tags:
			var t_tex := RpgDB.get_tag_icon(str(tg))
			if t_tex != null:
				var tr := TextureRect.new()
				tr.texture = t_tex
				tr.custom_minimum_size = Vector2(20.0, 20.0)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				tr.modulate = Color(1.0, 1.0, 1.0, 0.95) if unlocked else Color(0.35, 0.40, 0.46, 0.32)
				top.add_child(tr)

		var q_str := str(item.get("memory_quote", "")) if unlocked else "—"
		var metrics := RpgDB.measure_text_paragraph(q_str, RpgDB.font_regular, 18, 424.0)
		var q_sz: Vector2 = metrics.get("size", Vector2(424.0, 48.0))
		var q_lines: int = int(metrics.get("line_count", 1))
		card.custom_minimum_size.y = maxf(168.0, q_sz.y + float(q_lines) * 6.0 + 74.0)

		var q_lbl := Label.new()
		q_lbl.text = q_str
		q_lbl.add_theme_font_size_override("font_size", 18)
		q_lbl.add_theme_constant_override("line_spacing", 5)
		q_lbl.add_theme_color_override(
			"font_color",
			Color(0.88, 0.92, 0.97, 0.96) if unlocked else Color(0.38, 0.42, 0.48, 0.55)
		)
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_lbl.clip_text = false
		q_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c_vbox.add_child(q_lbl)

		_memory_grid.add_child(card)


func _build_chapters_panel(parent_center: CenterContainer) -> void:
	_chapters_panel = _make_modal_frame(Vector2(1140.0, 760.0))
	parent_center.add_child(_chapters_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	_chapters_panel.add_child(col)

	var hdr := _make_modal_header("章节")
	col.add_child(hdr["row"])

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.48, 0.62, 0.78, 0.32)
	col.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_chapters_list = VBoxContainer.new()
	_chapters_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapters_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_chapters_list)


func _refresh_chapters_panel() -> void:
	for c in _chapters_list.get_children():
		c.queue_free()

	var mem_icon := RpgDB.get_stat_icon("memory")

	for i in range(RpgDB.get_episode_count()):
		var ep_key := RpgDB.get_episode_key(i)
		var ep_title := RpgDB.get_episode_title(i)
		var is_cur := (not _in_title_mode and not _in_ending_mode and StoryState.current_episode_idx == i)
		var is_read := StoryState.is_episode_read(i)

		var row_card := PanelContainer.new()
		row_card.custom_minimum_size = Vector2(0.0, 74.0)
		var b_col := Color(0.58, 0.88, 1.0, 0.90) if is_cur else (Color(0.48, 0.66, 0.84, 0.52) if is_read else Color(0.32, 0.38, 0.48, 0.38))
		row_card.add_theme_stylebox_override(
			"panel",
			RpgDB.make_panel_style(Color(0.058, 0.074, 0.108, 0.94), b_col, 1, 6, 22, 12)
		)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 18)
		row_card.add_child(hbox)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10.0, 10.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = Color(0.54, 0.90, 1.0, 0.95) if is_read else Color(0.30, 0.35, 0.42, 0.50)
		hbox.add_child(dot)

		var code_lbl := Label.new()
		code_lbl.text = ep_key
		code_lbl.custom_minimum_size = Vector2(138.0, 0.0)
		code_lbl.add_theme_font_size_override("font_size", 20)
		code_lbl.add_theme_color_override("font_color", Color(0.68, 0.84, 0.96, 0.95))
		hbox.add_child(code_lbl)

		var title_lbl := Label.new()
		title_lbl.text = ep_title
		if RpgDB.font_bold != null:
			title_lbl.add_theme_font_override("font", RpgDB.font_bold)
		title_lbl.add_theme_font_size_override("font_size", 23)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(title_lbl)

		var ep_frags := RpgDB.get_episode_fragments(ep_key)
		var unl := StoryState.get_unlocked_count_for_episode(ep_key)

		if mem_icon != null:
			var mr := TextureRect.new()
			mr.texture = mem_icon
			mr.custom_minimum_size = Vector2(20.0, 20.0)
			mr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hbox.add_child(mr)

		var prog_lbl := Label.new()
		prog_lbl.text = "%d / %d" % [unl, ep_frags.size()]
		prog_lbl.custom_minimum_size = Vector2(78.0, 0.0)
		prog_lbl.add_theme_font_size_override("font_size", 19)
		prog_lbl.add_theme_color_override("font_color", Color(0.78, 0.88, 0.96, 0.92))
		hbox.add_child(prog_lbl)

		var btn_go := _make_compact_button("开始", Vector2(108.0, 42.0), 20)
		var cap_ep := i
		btn_go.pressed.connect(func() -> void:
			RpgSfx.play_sfx("click")
			close_modal()
			jump_chapter_requested.emit(cap_ep)
		)
		hbox.add_child(btn_go)

		_chapters_list.add_child(row_card)


func _build_saveload_panel(parent_center: CenterContainer) -> void:
	_saveload_panel = _make_modal_frame(Vector2(1180.0, 680.0))
	parent_center.add_child(_saveload_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	_saveload_panel.add_child(col)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	col.add_child(hdr_row)

	_saveload_title_lbl = Label.new()
	_saveload_title_lbl.text = "存档"
	if RpgDB.font_bold != null:
		_saveload_title_lbl.add_theme_font_override("font", RpgDB.font_bold)
	_saveload_title_lbl.add_theme_font_size_override("font_size", 28)
	_saveload_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(_saveload_title_lbl)

	_btn_tab_save = _make_compact_button("存档", Vector2(96.0, 40.0), 19)
	_btn_tab_save.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		_save_panel_mode = "save"
		_refresh_saveload_panel()
	)
	hdr_row.add_child(_btn_tab_save)

	_btn_tab_load = _make_compact_button("读档", Vector2(96.0, 40.0), 19)
	_btn_tab_load.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		_save_panel_mode = "load"
		_refresh_saveload_panel()
	)
	hdr_row.add_child(_btn_tab_load)

	var btn_close := _make_compact_button("关闭", Vector2(88.0, 40.0), 19)
	btn_close.pressed.connect(func() -> void:
		RpgSfx.play_sfx("click")
		close_modal()
	)
	hdr_row.add_child(btn_close)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.48, 0.62, 0.78, 0.32)
	col.add_child(sep)

	_slots_grid = GridContainer.new()
	_slots_grid.columns = 2
	_slots_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_grid.add_theme_constant_override("h_separation", 20)
	_slots_grid.add_theme_constant_override("v_separation", 18)
	col.add_child(_slots_grid)


func _refresh_saveload_panel() -> void:
	var is_save := (_save_panel_mode == "save") and (not _save_from_title)
	_saveload_title_lbl.text = "存档" if is_save else "读档"
	_btn_tab_save.visible = not _save_from_title
	_btn_tab_load.visible = not _save_from_title

	for c in _slots_grid.get_children():
		c.queue_free()

	for slot_i in range(StoryState.SLOT_COUNT):
		var info := StoryState.get_slot_info(slot_i)
		var has_data := not info.is_empty() and info.has("episode_idx")

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(540.0, 152.0)
		card.add_theme_stylebox_override(
			"panel",
			RpgDB.make_panel_style(
				Color(0.058, 0.075, 0.110, 0.94) if has_data else Color(0.042, 0.050, 0.068, 0.82),
				Color(0.50, 0.68, 0.86, 0.56) if has_data else Color(0.30, 0.36, 0.44, 0.35),
				1,
				6,
				20,
				16
			)
		)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		card.add_child(hbox)

		var left_col := VBoxContainer.new()
		left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_col.add_theme_constant_override("separation", 8)
		hbox.add_child(left_col)

		var slot_hdr := HBoxContainer.new()
		slot_hdr.add_theme_constant_override("separation", 12)
		left_col.add_child(slot_hdr)

		var num_lbl := Label.new()
		num_lbl.text = "%02d" % (slot_i + 1)
		if RpgDB.font_bold != null:
			num_lbl.add_theme_font_override("font", RpgDB.font_bold)
		num_lbl.add_theme_font_size_override("font_size", 22)
		num_lbl.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0, 0.95))
		slot_hdr.add_child(num_lbl)

		var time_lbl := Label.new()
		time_lbl.text = str(info.get("saved_at", "")) if has_data else ""
		time_lbl.add_theme_font_size_override("font_size", 17)
		time_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80, 0.85))
		slot_hdr.add_child(time_lbl)

		var ch_lbl := Label.new()
		if has_data:
			var ep_i := int(info.get("episode_idx", 0))
			ch_lbl.text = "%s  %s" % [RpgDB.get_episode_key(ep_i), RpgDB.get_episode_title(ep_i)]
		else:
			ch_lbl.text = "—"
		if RpgDB.font_bold != null and has_data:
			ch_lbl.add_theme_font_override("font", RpgDB.font_bold)
		ch_lbl.add_theme_font_size_override("font_size", 21)
		ch_lbl.add_theme_color_override(
			"font_color",
			Color(0.94, 0.97, 1.0, 1.0) if has_data else Color(0.45, 0.50, 0.58, 0.65)
		)
		left_col.add_child(ch_lbl)

		if has_data:
			var st: Dictionary = info.get("stats", {})
			var meta_lbl := Label.new()
			meta_lbl.text = "理智 %d    羁绊 %d    真相 %d    记忆 %d" % [
				int(st.get("sanity", 70)),
				int(st.get("bond", 25)),
				int(st.get("truth", 0)),
				int(info.get("unlocked_count", 0)),
			]
			meta_lbl.add_theme_font_size_override("font_size", 17)
			meta_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92, 0.90))
			left_col.add_child(meta_lbl)

		var act_btn := _make_compact_button("存档" if is_save else "读档", Vector2(96.0, 44.0), 20)
		act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act_btn.disabled = (not is_save) and (not has_data)
		var cap_slot := slot_i
		act_btn.pressed.connect(func() -> void:
			RpgSfx.play_sfx("click")
			if is_save:
				StoryState.save_to_slot(cap_slot)
				_refresh_saveload_panel()
			else:
				if StoryState.load_from_slot(cap_slot):
					close_modal()
					slot_loaded_requested.emit()
		)
		hbox.add_child(act_btn)

		_slots_grid.add_child(card)


func _make_compact_button(txt: String, min_sz: Vector2, fsize: int = 20) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = min_sz
	btn.add_theme_font_size_override("font_size", fsize)
	return btn
