extends Control

signal advance_requested()
signal choice_selected(opt_idx: int)

const DEFAULT_BOX_HEIGHT: float = 240.0
const CHARS_PER_SEC: float = 42.0
const FAST_CHARS_PER_SEC: float = 260.0

var fast_mode: bool = false

var _bottom_panel: PanelContainer = null
var _telepathy_stars: Control = null
var _hbox: HBoxContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_rect: TextureRect = null
var _text_col: VBoxContainer = null
var _speaker_label: Label = null
var _body_label: Label = null
var _next_indicator: Control = null

var _choice_overlay: ColorRect = null
var _choice_box: VBoxContainer = null
var _choice_buttons: Array[Button] = []

var _style_normal: StyleBoxFlat = null
var _style_monologue: StyleBoxFlat = null
var _style_telepathy: StyleBoxFlat = null
var _style_portrait: StyleBoxFlat = null

var _current_text: String = ""
var _current_mode: String = "normal"
var _char_cursor: float = 0.0
var _total_chars: int = 0
var _typing_active: bool = false
var _last_sfx_char: int = -1
var _anim_time: float = 0.0


func _ready() -> void:
	_fill_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_styles()
	_build_dialogue_bar()
	_build_choice_overlay()
	hide_all()


func _fill_full_rect(ctrl: Control) -> void:
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


func _build_styles() -> void:
	_style_normal = RpgDB.make_panel_style(
		Color(0.045, 0.058, 0.084, 0.94),
		Color(0.76, 0.83, 0.90, 0.68),
		2,
		6,
		26,
		22
	)
	_style_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	_style_normal.shadow_size = 12

	_style_monologue = RpgDB.make_panel_style(
		Color(0.036, 0.045, 0.068, 0.91),
		Color(0.46, 0.56, 0.68, 0.50),
		1,
		6,
		26,
		22
	)
	_style_monologue.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	_style_monologue.shadow_size = 10

	_style_telepathy = RpgDB.make_panel_style(
		Color(0.030, 0.075, 0.138, 0.94),
		Color(0.44, 0.84, 1.0, 0.92),
		2,
		6,
		26,
		22
	)
	_style_telepathy.shadow_color = Color(0.20, 0.68, 0.98, 0.34)
	_style_telepathy.shadow_size = 16

	_style_portrait = RpgDB.make_panel_style(
		Color(0.065, 0.082, 0.115, 0.96),
		Color(0.52, 0.64, 0.78, 0.55),
		1,
		4,
		4,
		4
	)


func _build_dialogue_bar() -> void:
	_bottom_panel = PanelContainer.new()
	_bottom_panel.name = "BottomDialoguePanel"
	_bottom_panel.anchor_left = 0.0
	_bottom_panel.anchor_right = 1.0
	_bottom_panel.anchor_top = 1.0
	_bottom_panel.anchor_bottom = 1.0
	_bottom_panel.offset_left = 140.0
	_bottom_panel.offset_right = -140.0
	_bottom_panel.offset_bottom = -28.0
	_bottom_panel.offset_top = -28.0 - DEFAULT_BOX_HEIGHT
	_bottom_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom_panel.add_theme_stylebox_override("panel", _style_normal)
	_bottom_panel.gui_input.connect(_on_panel_gui_input)
	add_child(_bottom_panel)

	var inner_layer := Control.new()
	inner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_panel.add_child(inner_layer)

	_telepathy_stars = Control.new()
	_telepathy_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_telepathy_stars.visible = false
	_telepathy_stars.draw.connect(_draw_telepathy_stars)
	inner_layer.add_child(_telepathy_stars)
	_fill_full_rect(_telepathy_stars)

	_hbox = HBoxContainer.new()
	_hbox.add_theme_constant_override("separation", 26)
	_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_panel.add_child(_hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(176.0, 176.0)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_theme_stylebox_override("panel", _style_portrait)
	_hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(168.0, 168.0)
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(_portrait_rect)

	_text_col = VBoxContainer.new()
	_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_col.add_theme_constant_override("separation", 10)
	_text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hbox.add_child(_text_col)

	_speaker_label = Label.new()
	if RpgDB.font_bold != null:
		_speaker_label.add_theme_font_override("font", RpgDB.font_bold)
	_speaker_label.add_theme_font_size_override("font_size", 24)
	_speaker_label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_col.add_child(_speaker_label)

	_body_label = Label.new()
	if RpgDB.font_regular != null:
		_body_label.add_theme_font_override("font", RpgDB.font_regular)
	_body_label.add_theme_font_size_override("font_size", 26)
	_body_label.add_theme_constant_override("line_spacing", 8)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.clip_text = false
	_body_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_body_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_col.add_child(_body_label)

	_next_indicator = Control.new()
	_next_indicator.anchor_left = 1.0
	_next_indicator.anchor_right = 1.0
	_next_indicator.anchor_top = 1.0
	_next_indicator.anchor_bottom = 1.0
	_next_indicator.offset_left = -28.0
	_next_indicator.offset_right = -4.0
	_next_indicator.offset_top = -24.0
	_next_indicator.offset_bottom = -2.0
	_next_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_indicator.draw.connect(_draw_next_indicator)
	inner_layer.add_child(_next_indicator)


func _build_choice_overlay() -> void:
	_choice_overlay = ColorRect.new()
	_choice_overlay.name = "ChoiceOverlay"
	_choice_overlay.color = Color(0.02, 0.03, 0.05, 0.46)
	_choice_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_choice_overlay.visible = false
	add_child(_choice_overlay)
	_fill_full_rect(_choice_overlay)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_overlay.add_child(center)
	_fill_full_rect(center)
	center.offset_bottom = -230.0

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(960.0, 0.0)
	var card_sb := RpgDB.make_panel_style(
		Color(0.048, 0.062, 0.092, 0.95),
		Color(0.62, 0.78, 0.94, 0.72),
		2,
		8,
		28,
		24
	)
	card_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	card_sb.shadow_size = 18
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 14)
	card.add_child(_choice_box)


func _process(delta: float) -> void:
	_anim_time += delta
	if _typing_active:
		var spd := FAST_CHARS_PER_SEC if fast_mode else CHARS_PER_SEC
		_char_cursor += spd * delta
		var vis := int(_char_cursor)
		if vis >= _total_chars:
			complete_typing()
		else:
			_body_label.visible_characters = vis
			if vis - _last_sfx_char >= 2:
				_last_sfx_char = vis
				if not fast_mode:
					RpgSfx.play_sfx("type")

	if _bottom_panel != null and _bottom_panel.visible:
		if _next_indicator != null:
			_next_indicator.visible = (not _typing_active) and (not is_showing_choices())
			if _next_indicator.visible:
				_next_indicator.queue_redraw()
		if _telepathy_stars != null and _telepathy_stars.visible:
			_telepathy_stars.queue_redraw()


func show_line(
	text: String,
	speaker_id: String = "",
	speaker_label: String = "",
	portrait_expr: String = "normal",
	mode: String = "normal",
	instant: bool = false
) -> void:
	_choice_overlay.visible = false
	_bottom_panel.visible = true

	_current_text = text
	_current_mode = _normalize_mode(mode, speaker_id)

	var portrait_tex := RpgDB.get_portrait(speaker_id, portrait_expr)
	if portrait_tex != null:
		_portrait_rect.texture = portrait_tex
		_portrait_frame.visible = true
	else:
		_portrait_rect.texture = null
		_portrait_frame.visible = false

	var clean_spk := speaker_label.strip_edges()
	if not clean_spk.is_empty():
		_speaker_label.text = clean_spk
		_speaker_label.visible = true
	else:
		_speaker_label.text = ""
		_speaker_label.visible = false

	_apply_mode_visuals(_current_mode, not _portrait_frame.visible)

	var avail_text_width := 1580.0
	if _portrait_frame.visible:
		avail_text_width = 1378.0

	var metrics := RpgDB.measure_text_paragraph(
		_current_text,
		RpgDB.font_regular,
		26,
		avail_text_width
	)
	var para_sz: Vector2 = metrics.get("size", Vector2(avail_text_width, 64.0))
	var line_cnt: int = int(metrics.get("line_count", 1))
	var spk_extra := 38.0 if _speaker_label.visible else 0.0
	var needed_h := maxf(DEFAULT_BOX_HEIGHT, para_sz.y + float(line_cnt) * 10.0 + spk_extra + 68.0)
	_bottom_panel.offset_top = -28.0 - needed_h

	_body_label.text = _current_text
	_total_chars = _current_text.length()
	_last_sfx_char = -1

	if instant or _total_chars <= 0:
		complete_typing()
	else:
		_char_cursor = 0.0
		_body_label.visible_characters = 0
		_typing_active = true


func _normalize_mode(raw_mode: String, speaker_id: String) -> String:
	var m := raw_mode.strip_edges().to_lower()
	if m == "telepathy" or m == "mind" or m == "psy":
		return "telepathy"
	if m == "monologue" or m == "thought" or m == "inner" or m == "narration":
		return "monologue"
	if speaker_id.is_empty() or speaker_id == "narrator":
		return "monologue"
	return "normal"


func _apply_mode_visuals(mode: String, is_narration_wide: bool) -> void:
	if mode == "telepathy":
		_bottom_panel.add_theme_stylebox_override("panel", _style_telepathy)
		_speaker_label.add_theme_color_override("font_color", Color(0.58, 0.90, 1.0, 1.0))
		_body_label.add_theme_color_override("font_color", Color(0.88, 0.97, 1.0, 1.0))
		_telepathy_stars.visible = true
	elif mode == "monologue":
		_bottom_panel.add_theme_stylebox_override("panel", _style_monologue)
		_speaker_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.95))
		_body_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.95, 1.0))
		_telepathy_stars.visible = false
	else:
		_bottom_panel.add_theme_stylebox_override("panel", _style_normal)
		_speaker_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
		_body_label.add_theme_color_override("font_color", Color(0.94, 0.96, 0.99, 1.0))
		_telepathy_stars.visible = false

	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if is_narration_wide and _current_text.length() <= 34 and not _speaker_label.visible:
		_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		_body_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func show_choices(options: Array, current_sanity: int) -> void:
	for child in _choice_box.get_children():
		child.queue_free()
	_choice_buttons.clear()

	var arrow_tex := RpgDB.load_tex("res://assets/icons/action_arrow.svg", 2.0)

	for i in range(options.size()):
		var opt_raw = options[i]
		if not (opt_raw is Dictionary):
			continue
		var opt: Dictionary = opt_raw
		var lbl_txt := str(opt.get("label_text", opt.get("text", opt.get("label", ""))))
		var min_san := int(opt.get("min_sanity", opt.get("req_sanity", 0)))
		var can_pick := current_sanity >= min_san

		var btn := Button.new()
		btn.text = ""
		btn.disabled = not can_pick
		btn.focus_mode = Control.FOCUS_ALL

		var metrics := RpgDB.measure_text_paragraph(lbl_txt, RpgDB.font_regular, 23, 820.0)
		var sz: Vector2 = metrics.get("size", Vector2(820.0, 32.0))
		var lines_n: int = int(metrics.get("line_count", 1))
		btn.custom_minimum_size = Vector2(896.0, maxf(64.0, sz.y + float(lines_n) * 6.0 + 28.0))

		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 20)
		margin.add_theme_constant_override("margin_right", 20)
		margin.add_theme_constant_override("margin_top", 12)
		margin.add_theme_constant_override("margin_bottom", 12)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(margin)
		_fill_full_rect(margin)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(row)

		if arrow_tex != null:
			var icon_rect := TextureRect.new()
			icon_rect.texture = arrow_tex
			icon_rect.custom_minimum_size = Vector2(22.0, 22.0)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_rect.modulate = Color(0.68, 0.88, 1.0, 0.92) if can_pick else Color(0.45, 0.48, 0.52, 0.45)
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon_rect)

		var opt_lbl := Label.new()
		opt_lbl.text = lbl_txt
		if RpgDB.font_regular != null:
			opt_lbl.add_theme_font_override("font", RpgDB.font_regular)
		opt_lbl.add_theme_font_size_override("font_size", 23)
		opt_lbl.add_theme_constant_override("line_spacing", 6)
		opt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		opt_lbl.clip_text = false
		opt_lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		opt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		opt_lbl.add_theme_color_override(
			"font_color",
			Color(0.95, 0.97, 1.0, 1.0) if can_pick else Color(0.46, 0.50, 0.56, 0.65)
		)
		opt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(opt_lbl)

		var idx_capture := i
		btn.pressed.connect(func() -> void:
			RpgSfx.play_sfx("click")
			_choice_overlay.visible = false
			choice_selected.emit(idx_capture)
		)
		_choice_box.add_child(btn)
		_choice_buttons.append(btn)

	_choice_overlay.visible = true


func complete_typing() -> void:
	_typing_active = false
	if _body_label != null:
		_body_label.visible_characters = -1


func is_typing() -> bool:
	return _typing_active


func is_dialogue_visible() -> bool:
	return _bottom_panel != null and _bottom_panel.visible


func is_showing_choices() -> bool:
	return _choice_overlay != null and _choice_overlay.visible


func get_choice_button_count() -> int:
	return _choice_buttons.size()


func is_choice_enabled(opt_idx: int) -> bool:
	if opt_idx < 0 or opt_idx >= _choice_buttons.size():
		return false
	return not _choice_buttons[opt_idx].disabled


func get_displayed_text() -> String:
	return _current_text


func get_body_label() -> Label:
	return _body_label


func hide_dialogue_box() -> void:
	_typing_active = false
	if _bottom_panel != null:
		_bottom_panel.visible = false


func hide_all() -> void:
	_typing_active = false
	if _bottom_panel != null:
		_bottom_panel.visible = false
	if _choice_overlay != null:
		_choice_overlay.visible = false


func handle_confirm_action() -> bool:
	if is_showing_choices():
		return true
	if not is_dialogue_visible():
		return false
	if _typing_active:
		complete_typing()
	else:
		advance_requested.emit()
	return true


func _on_panel_gui_input(event: InputEvent) -> void:
	if is_showing_choices():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			handle_confirm_action()
			accept_event()


func _draw_next_indicator() -> void:
	var bob := sin(_anim_time * 5.2) * 3.0
	var cx := 12.0
	var cy := 10.0 + bob
	var col := Color(0.58, 0.90, 1.0, 0.92) if _current_mode == "telepathy" else Color(0.86, 0.92, 0.98, 0.85)
	var pts := PackedVector2Array([
		Vector2(cx - 7.0, cy - 4.0),
		Vector2(cx + 7.0, cy - 4.0),
		Vector2(cx, cy + 5.0),
	])
	_next_indicator.draw_colored_polygon(pts, col)


func _draw_telepathy_stars() -> void:
	var sz := _telepathy_stars.size
	var anchors := [
		Vector2(14.0, 14.0),
		Vector2(sz.x - 16.0, 16.0),
		Vector2(18.0, sz.y - 16.0),
		Vector2(sz.x - 44.0, 22.0),
	]
	for i in range(anchors.size()):
		var p: Vector2 = anchors[i]
		var alpha := 0.35 + 0.45 * (0.5 + 0.5 * sin(_anim_time * 3.1 + float(i) * 1.7))
		var c := Color(0.62, 0.92, 1.0, alpha)
		_telepathy_stars.draw_line(p + Vector2(-5.0, 0.0), p + Vector2(5.0, 0.0), c, 1.5)
		_telepathy_stars.draw_line(p + Vector2(0.0, -5.0), p + Vector2(0.0, 5.0), c, 1.5)
