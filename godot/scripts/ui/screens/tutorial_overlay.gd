class_name TutorialOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.3 临床白瓷光学镂空与 11 步实操教学浮层
## 1. 圆角 SDF 抗锯齿光学遮罩 + 四向零延迟输入拦截框 + 正对短直引线与框外呼吸微三角标
## 2. 460px 恒定宽度深石板教学提示卡 + 实时多禁区零重叠防碰撞停靠求解器
## 3. 状态驱动 11 步确定性单人教学剧本与统一临床深石板退出二次确认弹窗

signal finished()
signal exit_to_menu_requested()
signal continue_playing_requested()

const SAVE_PATH := "user://whiteroom_tutorial_v23.cfg"
const SpotlightShader := preload("res://shaders/tutorial_spotlight.gdshader")
const PhysicalCardType := preload("res://scripts/ui/cards/physical_card.gd")

const VIEWPORT_W := 1920.0
const VIEWPORT_H := 1080.0
const CARD_W := 460.0
const INNER_TEXT_W := 404.0
const TOTAL_STEPS := 11

const COL_DIM_READ := Color(0.07, 0.09, 0.13, 0.46)
const COL_DIM_ACT := Color(0.07, 0.09, 0.13, 0.36)

const COL_READ_MAIN := Color("#38BDF8")
const COL_READ_BRIGHT := Color("#7DD3FC")
const COL_READ_BORDER := Color("#3B82B6")

const COL_ACT_MAIN := Color("#2DD4BF")
const COL_ACT_BRIGHT := Color("#5EEAD4")
const COL_ACT_BORDER := Color("#2DD4BF")

var step_index: int = 0
var tabletop_ref: Control = null

var _mask_rect: ColorRect = null
var _mask_mat: ShaderMaterial = null
var _blockers: Array[Control] = []
var _frame_canvas: Control = null
var _coach_card: Control = null
var _confirm_exit_modal: Control = null

var _body_font_var: FontVariation = null
var _body_paragraph: TextParagraph = null
var _modal_body_paragraph: TextParagraph = null

var _cur_substate_sig: String = ""
var _cur_title: String = ""
var _cur_body: String = ""
var _cur_action_text: String = ""
var _cur_is_interactive: bool = false
var _cur_is_graduation: bool = false
var _night_hidden: bool = false

var _card_height: float = 216.0
var _target_spot_rect: Rect2 = Rect2(378.0, 8.0, 932.0, 52.0)
var _cur_spot_rect: Rect2 = Rect2(378.0, 8.0, 932.0, 52.0)
var _inner_highlight_rect: Rect2 = Rect2()
var _cur_inner_rect: Rect2 = Rect2()
var _target_card_pos: Vector2 = Vector2(614.0, 96.0)
var _cur_card_pos: Vector2 = Vector2(614.0, 96.0)
var _cur_dim_color: Color = COL_DIM_READ
var _bracket_offset: float = 3.0
var _anim_t: float = 0.0

var _entry_reveal_timer: float = 0.0
var _overlay_alpha: float = 1.0
var _sub_content_alpha: float = 1.0
var _input_guard_timer: float = 0.0
var _modal_guard_timer: float = 0.0
var _settling: bool = false
var _settle_elapsed: float = 0.0
var _settle_duration: float = 0.0
var _pending_step_index: int = -1
var _just_entered_from_hidden: bool = false
var _card_rise_offset_y: float = 0.0

var _next_btn_rect: Rect2 = Rect2()
var _skip_btn_rect: Rect2 = Rect2()
var _exit_menu_btn_rect: Rect2 = Rect2()
var _continue_play_btn_rect: Rect2 = Rect2()
var _card_hover_key: String = ""

var _modal_box_rect: Rect2 = Rect2()
var _modal_quit_rect: Rect2 = Rect2()
var _modal_keep_rect: Rect2 = Rect2()
var _modal_hover_key: String = ""


func _init() -> void:
	z_index = 240
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	position = Vector2.ZERO
	custom_minimum_size = Vector2(VIEWPORT_W, VIEWPORT_H)
	size = Vector2(VIEWPORT_W, VIEWPORT_H)
	visible = false
	_ensure_child_nodes()


func _ready() -> void:
	z_index = 240
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_ensure_child_nodes()
	set_process(true)
	set_process_unhandled_input(true)


static func has_completed_tutorial() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func has_completed_before() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func mark_completed() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("done=1\nversion=v2.3\n")
		f.close()


func _get_body_font() -> Font:
	if _body_font_var != null:
		return _body_font_var
	if GameDB != null and GameDB.font_sans != null:
		_body_font_var = FontVariation.new()
		_body_font_var.base_font = GameDB.font_sans
		_body_font_var.spacing_top = 1
		_body_font_var.spacing_bottom = 4
		return _body_font_var
	return ThemeDB.fallback_font


func _ensure_child_nodes() -> void:
	if _mask_rect == null:
		_mask_rect = ColorRect.new()
		_mask_rect.name = "SpotlightMask"
		_mask_rect.position = Vector2.ZERO
		_mask_rect.size = Vector2(VIEWPORT_W, VIEWPORT_H)
		_mask_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mask_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mask_rect.color = Color.WHITE
		_mask_rect.z_index = 0
		_mask_mat = ShaderMaterial.new()
		_mask_mat.shader = SpotlightShader
		_mask_mat.set_shader_parameter("viewport_size", Vector2(VIEWPORT_W, VIEWPORT_H))
		_mask_mat.set_shader_parameter("spot_pos", Vector2.ZERO)
		_mask_mat.set_shader_parameter("spot_size", Vector2.ZERO)
		_mask_mat.set_shader_parameter("corner_radius", 14.0)
		_mask_mat.set_shader_parameter("feather", 2.0)
		_mask_mat.set_shader_parameter("dim_color", COL_DIM_READ)
		_mask_rect.material = _mask_mat
		add_child(_mask_rect)

	if _blockers.is_empty():
		var names := ["BlockerTop", "BlockerBottom", "BlockerLeft", "BlockerRight"]
		for bi in range(4):
			var blk := Control.new()
			blk.name = names[bi]
			blk.mouse_filter = Control.MOUSE_FILTER_STOP
			blk.z_index = 1
			var cap_blk := blk
			blk.gui_input.connect(func(ev: InputEvent) -> void:
				_on_blocker_gui_input(ev, cap_blk)
			)
			add_child(blk)
			_blockers.append(blk)

	if _frame_canvas == null:
		_frame_canvas = Control.new()
		_frame_canvas.name = "SpotlightFrameCanvas"
		_frame_canvas.position = Vector2.ZERO
		_frame_canvas.size = Vector2(VIEWPORT_W, VIEWPORT_H)
		_frame_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_frame_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_frame_canvas.clip_contents = false
		_frame_canvas.z_index = 2
		_frame_canvas.draw.connect(_draw_frame_canvas)
		add_child(_frame_canvas)

	if _coach_card == null:
		_coach_card = Control.new()
		_coach_card.name = "CoachCard"
		_coach_card.position = _cur_card_pos
		_coach_card.size = Vector2(CARD_W, _card_height)
		_coach_card.mouse_filter = Control.MOUSE_FILTER_STOP
		_coach_card.clip_contents = false
		_coach_card.z_index = 4
		_coach_card.draw.connect(_draw_coach_card)
		_coach_card.gui_input.connect(_on_coach_card_gui_input)
		_coach_card.mouse_exited.connect(func() -> void:
			if _card_hover_key != "":
				_card_hover_key = ""
				_coach_card.mouse_default_cursor_shape = Control.CURSOR_ARROW
				_coach_card.queue_redraw()
		)
		add_child(_coach_card)

	if _confirm_exit_modal == null:
		_confirm_exit_modal = Control.new()
		_confirm_exit_modal.name = "ConfirmExitModal"
		_confirm_exit_modal.position = Vector2.ZERO
		_confirm_exit_modal.size = Vector2(VIEWPORT_W, VIEWPORT_H)
		_confirm_exit_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_confirm_exit_modal.mouse_filter = Control.MOUSE_FILTER_STOP
		_confirm_exit_modal.z_as_relative = false
		_confirm_exit_modal.z_index = 280
		_confirm_exit_modal.visible = false
		_confirm_exit_modal.draw.connect(_draw_confirm_exit_modal)
		_confirm_exit_modal.gui_input.connect(_on_confirm_modal_gui_input)
		_confirm_exit_modal.mouse_exited.connect(func() -> void:
			if _modal_hover_key != "":
				_modal_hover_key = ""
				_confirm_exit_modal.mouse_default_cursor_shape = Control.CURSOR_ARROW
				_confirm_exit_modal.queue_redraw()
		)
		add_child(_confirm_exit_modal)


# ==================== 启动、关闭与门控查询接口 ====================

func start_interactive_tutorial(tabletop: Control) -> void:
	_ensure_child_nodes()
	tabletop_ref = tabletop
	step_index = 0
	_cur_substate_sig = ""
	_card_hover_key = ""
	_modal_hover_key = ""
	_night_hidden = false
	_settling = false
	_settle_elapsed = 0.0
	_settle_duration = 0.0
	_pending_step_index = -1
	_just_entered_from_hidden = false
	_card_rise_offset_y = 0.0
	_sub_content_alpha = 1.0
	_inner_highlight_rect = Rect2()
	_cur_inner_rect = Rect2()
	_confirm_exit_modal.visible = false
	var is_hl := DisplayServer.get_name() == "headless"
	_entry_reveal_timer = 0.0 if is_hl else 0.60
	_overlay_alpha = 1.0 if is_hl else 0.0
	_input_guard_timer = 0.0 if is_hl else 0.35
	_modal_guard_timer = 0.0
	visible = true
	modulate = Color.WHITE
	_refresh_step_and_geometry(0.0, true)
	_bracket_offset = _initial_bracket_spread_for(_target_spot_rect)
	_apply_overlay_alpha()
	_request_all_redraws()


func set_entry_reveal_duration(seconds: float) -> void:
	if DisplayServer.get_name() == "headless":
		_entry_reveal_timer = 0.0
		_overlay_alpha = 1.0
		_apply_overlay_alpha()
		return
	_entry_reveal_timer = maxf(0.0, seconds)
	if _entry_reveal_timer > 0.0:
		_overlay_alpha = 0.0
		_apply_overlay_alpha()
		_update_blockers_layout()
		_request_all_redraws()


func open_tutorial(force_open: bool = false) -> void:
	if not force_open and has_completed_before():
		return
	var par := get_parent()
	if par is Control:
		start_interactive_tutorial(par as Control)


func close_tutorial_silently() -> void:
	if _confirm_exit_modal != null:
		_confirm_exit_modal.visible = false
	visible = false
	_night_hidden = false
	_settling = false
	_settle_elapsed = 0.0
	_settle_duration = 0.0
	_pending_step_index = -1
	_entry_reveal_timer = 0.0
	_input_guard_timer = 0.0
	_modal_guard_timer = 0.0
	_overlay_alpha = 1.0
	_sub_content_alpha = 1.0
	_card_rise_offset_y = 0.0
	_inner_highlight_rect = Rect2()
	_cur_inner_rect = Rect2()
	_card_hover_key = ""
	_modal_hover_key = ""


func close_tutorial() -> void:
	if not visible:
		return
	mark_completed()
	close_tutorial_silently()
	finished.emit()


func is_confirm_modal_open() -> bool:
	return visible and _confirm_exit_modal != null and _confirm_exit_modal.visible


func _compute_modal_rects() -> void:
	var w := size.x if size.x > 400.0 else VIEWPORT_W
	var h := size.y if size.y > 300.0 else VIEWPORT_H
	var bw := 448.0
	var bh := 178.0
	_modal_box_rect = Rect2((w - bw) * 0.5, (h - bh) * 0.5, bw, bh)
	var btn_h := 38.0
	var btn_y := _modal_box_rect.position.y + 122.0
	_modal_keep_rect = Rect2(_modal_box_rect.end.x - 24.0 - 132.0, btn_y, 132.0, btn_h)
	_modal_quit_rect = Rect2(_modal_keep_rect.position.x - 10.0 - 116.0, btn_y, 116.0, btn_h)


func _set_confirm_modal_open(open_flag: bool) -> void:
	if _confirm_exit_modal == null:
		return
	_modal_hover_key = ""
	_confirm_exit_modal.visible = open_flag
	if open_flag:
		_compute_modal_rects()
		_modal_guard_timer = 0.0 if DisplayServer.get_name() == "headless" else 0.15
		if tabletop_ref != null and tabletop_ref.has_method("_clear_hover_card_and_preview"):
			tabletop_ref.call("_clear_hover_card_and_preview")
	else:
		_modal_guard_timer = 0.0
	_sync_layer_visibility()
	_update_blockers_layout()
	_request_all_redraws()


func request_escape_prompt() -> void:
	if not visible:
		return
	Sfx.play_button()
	_set_confirm_modal_open(not _confirm_exit_modal.visible)


func should_block_hand_gate() -> bool:
	if not visible:
		return false
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _settling:
		return true
	return not (step_index == 2 or step_index == 4 or step_index == 7)


func is_hand_card_allowed(card_id: String) -> bool:
	if not visible:
		return true
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _settling:
		return false
	match step_index:
		2:
			return card_id == "C123"
		4:
			return card_id == "C95"
		7:
			return card_id == "C63"
	return false


func get_required_map_node() -> String:
	if visible and not _settling and _entry_reveal_timer <= 0.0 and step_index == 3:
		return "o_nw"
	return ""


func is_autonomy_panel_allowed(panel_id: String) -> bool:
	if not visible:
		return true
	if _settling or _entry_reveal_timer > 0.0:
		return false
	return step_index == 6 and panel_id == "teacher_ye"


func is_blue_card_allowed(card_id: String) -> bool:
	if not visible:
		return true
	if _settling or _entry_reveal_timer > 0.0:
		return false
	return step_index == 5 and card_id == "C95"


func is_pass_turn_allowed() -> bool:
	if not visible:
		return true
	if _settling or _entry_reveal_timer > 0.0:
		return false
	return step_index == 8


func is_in_transition_or_dwell() -> bool:
	return _entry_reveal_timer > 0.001 or _settling or _overlay_alpha < 0.99


func is_input_guarded() -> bool:
	return _input_guard_timer > 0.001 or _modal_guard_timer > 0.001


func should_lock_first_screen_scroll() -> bool:
	return visible and step_index >= 0 and step_index <= 9


func get_coach_card_global_rect() -> Rect2:
	return Rect2(_cur_card_pos, Vector2(CARD_W, _card_height))


func get_current_spot_global_rect() -> Rect2:
	return _cur_spot_rect


func get_target_spot_global_rect() -> Rect2:
	return _target_spot_rect


func get_next_button_global_center() -> Vector2:
	return _cur_card_pos + _next_btn_rect.get_center()


func get_skip_button_global_center() -> Vector2:
	return _cur_card_pos + _skip_btn_rect.get_center()


func get_exit_menu_button_global_center() -> Vector2:
	return _cur_card_pos + _exit_menu_btn_rect.get_center()


func get_continue_button_global_center() -> Vector2:
	return _cur_card_pos + _continue_play_btn_rect.get_center()


func get_confirm_keep_global_center() -> Vector2:
	_compute_modal_rects()
	return _modal_keep_rect.get_center()


func get_confirm_quit_global_center() -> Vector2:
	_compute_modal_rects()
	return _modal_quit_rect.get_center()


func snap_visuals_immediate() -> void:
	var reached := _compute_completed_target_step(step_index)
	if reached > step_index:
		_commit_step_index(reached, true)
	_settling = false
	_settle_elapsed = 0.0
	_settle_duration = 0.0
	_pending_step_index = -1
	_entry_reveal_timer = 0.0
	_overlay_alpha = 1.0
	_sub_content_alpha = 1.0
	_input_guard_timer = 0.0
	_modal_guard_timer = 0.0
	_just_entered_from_hidden = false
	_card_rise_offset_y = 0.0
	_refresh_step_and_geometry(0.0, true)
	_bracket_offset = _rest_bracket_spread_for(_target_spot_rect)
	_apply_overlay_alpha()
	_request_all_redraws()


# ==================== 逐帧状态求值与防碰撞几何求解 ====================

func _is_small_spot(r: Rect2) -> bool:
	return minf(r.size.x, r.size.y) < 100.0


func _rest_bracket_spread_for(r: Rect2) -> float:
	return 3.0 if _is_small_spot(r) else 5.0


func _initial_bracket_spread_for(r: Rect2) -> float:
	return 7.0 if _is_small_spot(r) else 11.0


func _sync_layer_visibility() -> void:
	var modal_open := is_confirm_modal_open()
	if _mask_rect != null:
		_mask_rect.visible = not _night_hidden
	if _frame_canvas != null:
		_frame_canvas.visible = (not _night_hidden) and (not modal_open)
	if _coach_card != null:
		_coach_card.visible = (not _night_hidden) and (not modal_open)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	_modal_guard_timer = maxf(0.0, _modal_guard_timer - delta)
	_input_guard_timer = maxf(0.0, _input_guard_timer - delta)
	_refresh_step_and_geometry(delta, DisplayServer.get_name() == "headless")
	_request_all_redraws()


func _request_all_redraws() -> void:
	if _frame_canvas != null and _frame_canvas.visible:
		_frame_canvas.queue_redraw()
	if _coach_card != null and _coach_card.visible:
		_coach_card.queue_redraw()
	if _confirm_exit_modal != null and _confirm_exit_modal.visible:
		_confirm_exit_modal.queue_redraw()


func _apply_overlay_alpha() -> void:
	var eff_a := clampf(_overlay_alpha, 0.0, 1.0)
	if _frame_canvas != null:
		_frame_canvas.modulate = Color(1.0, 1.0, 1.0, eff_a)
	if _coach_card != null:
		_coach_card.modulate = Color(1.0, 1.0, 1.0, eff_a)
	if _mask_mat != null:
		var vp_sz := size if (size.x > 400.0 and size.y > 300.0) else Vector2(VIEWPORT_W, VIEWPORT_H)
		_mask_mat.set_shader_parameter("viewport_size", vp_sz)
		_mask_mat.set_shader_parameter("spot_pos", _cur_spot_rect.position)
		_mask_mat.set_shader_parameter("spot_size", _cur_spot_rect.size)
		_mask_mat.set_shader_parameter("corner_radius", 14.0)
		_mask_mat.set_shader_parameter("feather", 2.0)
		_mask_mat.set_shader_parameter("dim_color", Color(_cur_dim_color.r, _cur_dim_color.g, _cur_dim_color.b, _cur_dim_color.a * eff_a))


func _get_settle_duration_for_transition(from_step: int, to_step: int) -> float:
	if to_step - from_step != 1:
		return 0.0
	match from_step:
		2:
			return 1.02
		3:
			return 0.92
		4:
			return 1.02
		5:
			return 0.96
		6:
			return 0.92
		7:
			return 1.06
		9:
			return 0.80
	return 0.0


func _commit_step_index(new_step: int, immediate_snap: bool) -> void:
	var prev := step_index
	step_index = new_step
	_settling = false
	_settle_elapsed = 0.0
	_settle_duration = 0.0
	_pending_step_index = -1
	_card_hover_key = ""
	if _coach_card != null:
		_coach_card.mouse_default_cursor_shape = Control.CURSOR_ARROW
	if step_index == 10:
		mark_completed()
	if prev != step_index and Sfx != null and step_index <= 10 and not immediate_snap:
		Sfx.play_card_hover(0.08)
	var is_hl := DisplayServer.get_name() == "headless" or immediate_snap
	if is_hl:
		_input_guard_timer = 0.0
	elif step_index == 0 or step_index == 1:
		_input_guard_timer = 0.35
	elif step_index == 10:
		_input_guard_timer = 0.45
	else:
		_input_guard_timer = 0.0
	if not immediate_snap and _overlay_alpha <= 0.08:
		_just_entered_from_hidden = true
		_card_rise_offset_y = 6.0


func _finish_settle_fast_forward() -> void:
	if not _settling or _pending_step_index < 0:
		return
	var target_s := _pending_step_index
	_overlay_alpha = 0.0
	_commit_step_index(target_s, false)
	_refresh_step_and_geometry(0.0, false)
	_request_all_redraws()


func _advance_reading_step() -> void:
	if step_index + 1 >= TOTAL_STEPS:
		return
	Sfx.play_button()
	step_index += 1
	_card_hover_key = ""
	if step_index == 1 and DisplayServer.get_name() != "headless":
		_input_guard_timer = 0.35
	else:
		_input_guard_timer = 0.0
	_sub_content_alpha = 0.25
	_refresh_step_and_geometry(0.0, false)
	_bracket_offset = _initial_bracket_spread_for(_target_spot_rect)
	_request_all_redraws()


func _refresh_step_and_geometry(delta: float, snap_now: bool) -> void:
	if tabletop_ref == null or not is_instance_valid(tabletop_ref):
		return

	var is_hl := DisplayServer.get_name() == "headless"
	var modal_open := is_confirm_modal_open()

	if not snap_now:
		if not modal_open and _entry_reveal_timer > 0.0:
			_entry_reveal_timer = maxf(0.0, _entry_reveal_timer - delta)
			if _entry_reveal_timer <= 0.0:
				_input_guard_timer = 0.35
				_card_rise_offset_y = 6.0
				_bracket_offset = _initial_bracket_spread_for(_target_spot_rect)
		if not modal_open:
			_sub_content_alpha = move_toward(_sub_content_alpha, 1.0, delta / 0.15)
			_card_rise_offset_y = move_toward(_card_rise_offset_y, 0.0, delta * (6.0 / 0.22))

	var reached_step := _compute_completed_target_step(step_index)
	if snap_now or is_hl or (reached_step - step_index) > 1:
		if reached_step > step_index:
			_commit_step_index(reached_step, true)
	elif not modal_open:
		if _settling:
			if reached_step > _pending_step_index:
				_commit_step_index(reached_step, true)
			else:
				_settle_elapsed += delta
				_overlay_alpha = move_toward(_overlay_alpha, 0.0, delta / 0.14)
				if _settle_elapsed >= _settle_duration:
					_commit_step_index(_pending_step_index, false)
		elif reached_step > step_index:
			var dur := _get_settle_duration_for_transition(step_index, reached_step)
			if dur > 0.0:
				_settling = true
				_settle_elapsed = 0.0
				_settle_duration = dur
				_pending_step_index = reached_step
				_card_hover_key = ""
				if _coach_card != null:
					_coach_card.mouse_default_cursor_shape = Control.CURSOR_ARROW
				_overlay_alpha = move_toward(_overlay_alpha, 0.0, delta / 0.14)
			else:
				_commit_step_index(reached_step, false)

	var night_anim := bool(tabletop_ref.get("_night_animating"))
	var eng: Variant = tabletop_ref.get("engine")
	var prompt_tray_ctrl: Control = tabletop_ref.get("prompt_tray") as Control
	var autonomy_pop_ctrl: Control = tabletop_ref.get("autonomy_popover") as Control
	if autonomy_pop_ctrl != null and "tutorial_restrict_seat_stamina_only" in autonomy_pop_ctrl:
		autonomy_pop_ctrl.set("tutorial_restrict_seat_stamina_only", step_index == 6)
	if prompt_tray_ctrl != null and "tutorial_lock_minimize_and_require_pick" in prompt_tray_ctrl:
		var lock_m := (step_index == 8 or step_index == 9)
		if bool(prompt_tray_ctrl.get("tutorial_lock_minimize_and_require_pick")) != lock_m:
			prompt_tray_ctrl.set("tutorial_lock_minimize_and_require_pick", lock_m)
			prompt_tray_ctrl.queue_redraw()

	var waiting_morning := false
	if step_index == 8 and eng != null:
		var st_d: Dictionary = eng.get("state")
		if int(st_d.get("day", 1)) >= 2 and (prompt_tray_ctrl == null or not prompt_tray_ctrl.visible):
			waiting_morning = true

	var hide_for_night := (step_index == 8) and (night_anim or waiting_morning)
	if hide_for_night != _night_hidden:
		_night_hidden = hide_for_night
		if not _night_hidden and not snap_now and not is_hl:
			_just_entered_from_hidden = true
			_card_rise_offset_y = 6.0

	_sync_layer_visibility()

	if _night_hidden:
		_overlay_alpha = 0.0
		_apply_overlay_alpha()
		_update_blockers_layout()
		return

	if _settling:
		_apply_overlay_alpha()
		_update_blockers_layout()
		return

	if not snap_now and not is_hl and not modal_open:
		if _entry_reveal_timer > 0.0:
			_overlay_alpha = 0.0
		else:
			var fade_in_dur := 0.24 if step_index == 0 else 0.22
			_overlay_alpha = move_toward(_overlay_alpha, 1.0, delta / fade_in_dur)

	var spec := _evaluate_current_step_spec()
	var next_spot: Rect2 = spec.get("spot_rect", Rect2(378.0, 8.0, 932.0, 52.0))
	var next_inner: Rect2 = spec.get("inner_rect", Rect2())
	var sub_sig := "%d|%s" % [step_index, String(spec.get("sub_id", "main"))]
	var prev_sig_step := -1
	if not _cur_substate_sig.is_empty():
		var pipe_idx := _cur_substate_sig.find("|")
		if pipe_idx > 0:
			prev_sig_step = int(_cur_substate_sig.substr(0, pipe_idx))

	if sub_sig != _cur_substate_sig:
		var same_step_sub_switch := (prev_sig_step == step_index) and not snap_now and not is_hl
		_cur_substate_sig = sub_sig
		_cur_title = String(spec.get("title", ""))
		_cur_body = String(spec.get("body", ""))
		_cur_action_text = String(spec.get("action", ""))
		_cur_is_interactive = bool(spec.get("interactive", false))
		_cur_is_graduation = bool(spec.get("graduation", false))
		_rebuild_coach_paragraphs_and_metrics()
		_bracket_offset = _initial_bracket_spread_for(next_spot)
		if same_step_sub_switch:
			_sub_content_alpha = 0.25
		else:
			_sub_content_alpha = 1.0

	_target_spot_rect = next_spot
	_inner_highlight_rect = next_inner
	var pref_pos: Vector2 = spec.get("card_pos", Vector2(614.0, 96.0))
	_target_card_pos = _solve_safe_card_pos(pref_pos, _target_spot_rect)
	var target_dim := COL_DIM_ACT if _cur_is_interactive else COL_DIM_READ
	var target_br := _rest_bracket_spread_for(_target_spot_rect)

	if snap_now or _just_entered_from_hidden:
		_just_entered_from_hidden = false
		_cur_spot_rect = _target_spot_rect
		_cur_inner_rect = _inner_highlight_rect
		_cur_card_pos = _target_card_pos
		_cur_dim_color = target_dim
		if snap_now:
			_bracket_offset = target_br
		else:
			_bracket_offset = _initial_bracket_spread_for(_target_spot_rect)
	else:
		var k_spot := minf(1.0, delta * 15.0)
		var k_card := minf(1.0, delta * 13.5)
		_cur_spot_rect = Rect2(
			_cur_spot_rect.position.lerp(_target_spot_rect.position, k_spot),
			_cur_spot_rect.size.lerp(_target_spot_rect.size, k_spot)
		)
		if _inner_highlight_rect.size.x > 1.0:
			if _cur_inner_rect.size.x <= 1.0:
				_cur_inner_rect = _inner_highlight_rect
			else:
				_cur_inner_rect = Rect2(
					_cur_inner_rect.position.lerp(_inner_highlight_rect.position, k_spot),
					_cur_inner_rect.size.lerp(_inner_highlight_rect.size, k_spot)
				)
		else:
			_cur_inner_rect = Rect2()
		_cur_card_pos = _cur_card_pos.lerp(_target_card_pos, k_card)
		_cur_dim_color = _cur_dim_color.lerp(target_dim, minf(1.0, delta * 10.0))
		_bracket_offset = lerpf(_bracket_offset, target_br, minf(1.0, delta * 11.5))

	_coach_card.position = (_cur_card_pos + Vector2(0.0, _card_rise_offset_y)).round()
	_coach_card.size = Vector2(CARD_W, _card_height)

	_apply_overlay_alpha()
	_update_blockers_layout()


func _compute_completed_target_step(from_step: int) -> int:
	if tabletop_ref == null:
		return from_step
	var eng: Variant = tabletop_ref.get("engine")
	if eng == null:
		return from_step

	var cur := from_step
	var guard := 0
	while guard < 12:
		guard += 1
		var st: Dictionary = eng.get("state")
		var tracks: Dictionary = st.get("tracks", {})
		var p1: Dictionary = eng.call("get_player", "p1") if eng.has_method("get_player") else {}
		var p1_hand: Array = p1.get("hand", [])
		var p1_blues: Array = p1.get("inPlayBlues", [])
		var p1_act_blues: Array = p1.get("activatedBluesToday", [])
		var p1_events: Array = p1.get("settledEvents", [])
		var night_anim := bool(tabletop_ref.get("_night_animating"))
		var prompt_tray_ctrl: Control = tabletop_ref.get("prompt_tray") as Control
		var tray_vis := prompt_tray_ctrl != null and prompt_tray_ctrl.visible

		if cur == 2 and not p1_hand.has("C123"):
			cur = 3
			continue
		if cur == 3 and int(tracks.get("route", 0)) >= 1:
			cur = 4
			continue
		if cur == 4 and p1_blues.has("C95"):
			cur = 5
			continue
		if cur == 5 and p1_act_blues.has("C95"):
			cur = 6
			continue
		if cur == 6 and int(tracks.get("authority", 0)) >= 1:
			cur = 7
			continue
		if cur == 7 and (p1_events.has("C63") or int(tracks.get("chaos", 0)) >= 1):
			cur = 8
			continue
		if cur == 8 and int(st.get("day", 1)) >= 2 and (not night_anim) and tray_vis:
			cur = 9
			continue
		if cur == 9 and int(st.get("day", 1)) >= 2 and String(eng.call("get_phase")) == "day_action" and not tray_vis:
			cur = 10
			continue
		break
	return cur


func _evaluate_current_step_spec() -> Dictionary:
	var hand_fan: Control = tabletop_ref.get("hand_fan") as Control
	var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
	var map_board: Control = tabletop_ref.get("map_board") as Control
	var blue_strip: Control = tabletop_ref.get("blue_strip") as Control
	var autonomy_popover: Control = tabletop_ref.get("autonomy_popover") as Control
	var sticky_deck_pod: Control = tabletop_ref.get("sticky_deck_pod") as Control
	var prompt_tray: Control = tabletop_ref.get("prompt_tray") as Control
	var std_action_strip: Control = tabletop_ref.get("std_action_strip") as Control
	var mat_slots_raw: Variant = tabletop_ref.get("mat_slots")
	var mat_slots: Dictionary = mat_slots_raw if typeof(mat_slots_raw) == TYPE_DICTIONARY else {}
	var sel_cid := String(tabletop_ref.get("selected_hand_card_id"))

	match step_index:
		0:
			return {
				"sub_id": "tracks",
				"interactive": false,
				"graduation": false,
				"spot_rect": Rect2(378.0, 8.0, 932.0, 52.0),
				"inner_rect": Rect2(),
				"card_pos": Vector2(614.0, 96.0),
				"title": "逃离目标：推满三条进度",
				"body": "单人模式需要在第 10 天结束前，把路线、权限、混乱三条进度全部推满才能逃出医院。每推进 1 格进度，左上角的实验价值基础分也会加 1 点。",
				"action": ""
			}
		1:
			return {
				"sub_id": "hud",
				"interactive": false,
				"graduation": false,
				"spot_rect": Rect2(16.0, 76.0, 344.0, 668.0),
				"inner_rect": Rect2(),
				"card_pos": Vector2(392.0, 176.0),
				"title": "个人面板：状态、产出与标志",
				"body": "实验价值与体质决定每晚恢复体力，理智归零会陷入疯狂，羁绊配合羁绊牌得分。六格白底数字是可用资源，深色条决定每晚产出量，点击下方标志可筛选手牌。",
				"action": ""
			}
		2:
			if sel_cid == "C123" and payment_bar != null and payment_bar.visible:
				var pay_r: Rect2 = payment_bar.call("get_bar_global_rect") if payment_bar.has_method("get_bar_global_rect") else Rect2(payment_bar.global_position, payment_bar.size)
				return {
					"sub_id": "pay_c123",
					"interactive": true,
					"graduation": false,
					"spot_rect": pay_r.grow(6.0),
					"inner_rect": Rect2(),
					"card_pos": Vector2(392.0, 336.0),
					"title": "确认打出绿牌",
					"body": "绿牌打出后立即生效，不占桌面上方位置。平时双击卡牌或拖向桌面能更快出牌，按右键可取消选牌。",
					"action": "▸ 点击左下【确认打出】，或再点一次该牌"
				}
			var c123_r := Rect2(404.0, 568.0, 188.0, 268.0)
			if hand_fan != null and hand_fan.has_method("get_card_spotlight_global_rect"):
				c123_r = hand_fan.call("get_card_spotlight_global_rect", "C123")
			return {
				"sub_id": "hand_c123",
				"interactive": true,
				"graduation": false,
				"spot_rect": c123_r,
				"inner_rect": Rect2(),
				"card_pos": Vector2(910.0, 248.0),
				"title": "打出绿牌：当场资源与每晚产出",
				"body": "左上角数字 9 是打牌体力费用。牌面深色框会永久提升感知属性，每晚自动产出线索。浅色框会当场拿到 2 点线索，加上单小林被动一共拿 3 点。",
				"action": "▸ 点击《脑部胶片》，或直接拖到桌面打出"
			}
		3:
			var node_r := Rect2(990.0, 152.0, 76.0, 86.0)
			if map_board != null and map_board.has_method("get_node_global_rect"):
				node_r = map_board.call("get_node_global_rect", "o_nw")
			return {
				"sub_id": "map_o_nw",
				"interactive": true,
				"graduation": false,
				"spot_rect": node_r,
				"inner_rect": Rect2(),
				"card_pos": Vector2(1108.0, 116.0),
				"title": "平面图探路",
				"body": "花 4 点线索可点亮绿圈相邻房间，推进 1 格路线并拿房间奖励。往内圈深入时，若权限不足会扣除理智。",
				"action": "▸ 点击平面图上亮绿圈的【配餐间】"
			}
		4:
			if sel_cid == "C95" and payment_bar != null and payment_bar.visible:
				var pay_r2: Rect2 = payment_bar.call("get_bar_global_rect") if payment_bar.has_method("get_bar_global_rect") else Rect2(payment_bar.global_position, payment_bar.size)
				return {
					"sub_id": "pay_c95",
					"interactive": true,
					"graduation": false,
					"spot_rect": pay_r2.grow(6.0),
					"inner_rect": Rect2(),
					"card_pos": Vector2(392.0, 336.0),
					"title": "异能自动抵扣费用",
					"body": "系统默认用 4 点异能抵掉全部 8 点费用，实付 0 点体力。想留着异能时，也可点加减号或【纯体力】调整。",
					"action": "▸ 点击左下【确认打出】，或再点一次该牌"
				}
			var c95_r := Rect2(404.0, 568.0, 188.0, 268.0)
			if hand_fan != null and hand_fan.has_method("get_card_spotlight_global_rect"):
				c95_r = hand_fan.call("get_card_spotlight_global_rect", "C95")
			return {
				"sub_id": "hand_c95",
				"interactive": true,
				"graduation": false,
				"spot_rect": c95_r,
				"inner_rect": Rect2(),
				"card_pos": Vector2(910.0, 248.0),
				"title": "费用抵扣与常驻蓝牌",
				"body": "带金色外框的异能标志代表 1 点异能可抵 2 点体力，信任标志代表 1 点信任度可抵 3 点体力。蓝牌打出后会常驻在桌面上方持续生效。",
				"action": "▸ 点击蓝牌《隔壁星光》，或直接拖到桌面打出"
			}
		5:
			var b_rect := Rect2(404.0, 586.0, 172.0, 108.0)
			if blue_strip != null and blue_strip.has_method("get_blue_card_global_rect"):
				b_rect = blue_strip.call("get_blue_card_global_rect", "C95")
			return {
				"sub_id": "act_c95",
				"interactive": true,
				"graduation": false,
				"spot_rect": b_rect,
				"inner_rect": Rect2(),
				"card_pos": Vector2(910.0, 248.0),
				"title": "发动在场蓝牌技能",
				"body": "常驻在桌面上方的蓝牌会持续提供牌面标志。带有【发动】按钮的蓝牌，每天白天还能点击发动 1 次主动效果。",
				"action": "▸ 点击桌面上方《隔壁星光》的【发动】"
			}
		6:
			if autonomy_popover != null and autonomy_popover.visible and String(autonomy_popover.get("panel_id")) == "teacher_ye":
				var box_r := Rect2(684.0, 406.0, 396.0, 272.0)
				if autonomy_popover.has_method("get_box_global_rect"):
					box_r = autonomy_popover.call("get_box_global_rect")
				var seat_r := Rect2(885.0, 594.0, 181.0, 42.0)
				if autonomy_popover.has_method("get_button_global_rect"):
					seat_r = autonomy_popover.call("get_button_global_rect", "seat_stamina")
				return {
					"sub_id": "ye_popover_seat",
					"interactive": true,
					"graduation": false,
					"spot_rect": box_r.grow(6.0),
					"inner_rect": seat_r.grow(4.0),
					"card_pos": Vector2(1114.0, 396.0),
					"title": "打好关系与常驻标记",
					"body": "放上常驻标记除了当场推进 1 格权限，今后每次与叶老师交谈，这枚标记都会让你额外多拿一次收获。",
					"action": "▸ 点击弹窗右下【18 体力打好关系】"
				}
			var ye_r := Rect2(404.0, 414.0, 268.0, 102.0)
			if mat_slots.has("teacher_ye"):
				var ye_ctrl := mat_slots["teacher_ye"] as Control
				if ye_ctrl != null:
					ye_r = ye_ctrl.get_global_rect().grow(6.0)
			return {
				"sub_id": "ye_panel",
				"interactive": true,
				"graduation": false,
				"spot_rect": ye_r,
				"inner_rect": Rect2(),
				"card_pos": Vector2(724.0, 336.0),
				"title": "人物与特殊地点",
				"body": "地图两侧是医院人物与特殊地点。平时可以花 1 点机会交谈或前往拿取资源，也可以打好关系放上自己的常驻标记。",
				"action": "▸ 点击平面图左侧的【叶老师】"
			}
		7:
			if sel_cid == "C63" and payment_bar != null and payment_bar.visible:
				var pay_r3: Rect2 = payment_bar.call("get_bar_global_rect") if payment_bar.has_method("get_bar_global_rect") else Rect2(payment_bar.global_position, payment_bar.size)
				return {
					"sub_id": "pay_c63",
					"interactive": true,
					"graduation": false,
					"spot_rect": pay_r3.grow(6.0),
					"inner_rect": Rect2(),
					"card_pos": Vector2(392.0, 336.0),
					"title": "混合抵扣补足差额",
					"body": "异能不够抵满的部分，系统会自动用体力补足差额。",
					"action": "▸ 点击左下【确认打出】，或再点一次该牌"
				}
			var c63_r := Rect2(404.0, 706.0, 188.0, 268.0)
			if hand_fan != null and hand_fan.has_method("get_card_spotlight_global_rect"):
				c63_r = hand_fan.call("get_card_spotlight_global_rect", "C63")
			return {
				"sub_id": "hand_c63",
				"interactive": true,
				"graduation": false,
				"spot_rect": c63_r,
				"inner_rect": Rect2(),
				"card_pos": Vector2(910.0, 248.0),
				"title": "前置条件与红牌归档",
				"body": "你在场已凑齐 2 枚异能标志，红牌《急诊警报》的条件已经亮起绿勾。红牌是一次性事件，结算后不留标志，会单独归档参与终局算分。",
				"action": "▸ 点击红牌《急诊警报》，或直接拖到桌面打出"
			}
		8:
			var pass_r := Rect2(26.0, 1004.0, 324.0, 54.0)
			if sticky_deck_pod != null and sticky_deck_pod.has_method("get_pass_button_global_rect"):
				pass_r = sticky_deck_pod.call("get_pass_button_global_rect")
			var in_spread_mode := true
			if hand_fan != null and hand_fan.has_method("is_table_spread_mode"):
				in_spread_mode = bool(hand_fan.call("is_table_spread_mode"))
			var s8_card_pos := Vector2(848.0, 736.0) if in_spread_mode else Vector2(880.0, 248.0)
			return {
				"sub_id": "pass_day1",
				"interactive": true,
				"graduation": false,
				"spot_rect": pass_r.grow(6.0),
				"inner_rect": Rect2(),
				"card_pos": s8_card_pos,
				"title": "结束今天与夜间恢复",
				"body": "没打完的手牌过夜会保留，缺体力时可点左下【舍弃】卖牌换体力。没用完的机会入夜会按 1 比 3 恢复理智。",
				"action": "▸ 点击左下【结束今日行动】进入夜晚"
			}
		9:
			var tray_box := Rect2(510.0, 226.0, 1260.0, 486.0)
			var morn_inner := Rect2()
			if prompt_tray != null and prompt_tray.size.x > 100.0:
				tray_box = Rect2(prompt_tray.global_position, prompt_tray.size)
				var sel_cnt := int(prompt_tray.call("get_selected_card_count")) if prompt_tray.has_method("get_selected_card_count") else 0
				if sel_cnt >= 1 and prompt_tray.has_method("get_submit_button_global_rect"):
					morn_inner = (prompt_tray.call("get_submit_button_global_rect") as Rect2).grow(4.0)
			return {
				"sub_id": "morning_buy",
				"interactive": true,
				"graduation": false,
				"spot_rect": tray_box.grow(6.0),
				"inner_rect": morn_inner,
				"card_pos": Vector2(910.0, 742.0),
				"title": "夜间产出与晨间留牌",
				"body": "昨晚已恢复体力并按各属性产出新资源。晨间每留 1 张牌花 3 点体力，正式局开局留牌也是同一规则。",
				"action": "▸ 勾选至少 1 张卡牌，点击底部【购买】"
			}
		_:
			var std_r := Rect2(404.0, 528.0, 1472.0, 50.0)
			if std_action_strip != null:
				std_r = std_action_strip.get_global_rect().grow(6.0)
			return {
				"sub_id": "graduation",
				"interactive": false,
				"graduation": true,
				"spot_rect": std_r,
				"inner_rect": Rect2(),
				"card_pos": Vector2(910.0, 292.0),
				"title": "准备就绪：破局与冲分",
				"body": "手牌缺少对应手段时可用这排标准行动推进进度，下滑桌面或点顶栏按钮可争抢里程碑与奖项。三条进度推满当天解锁【贴贴】提升羁绊，配合羁绊牌在当晚结算高分。",
				"action": ""
			}


func _rebuild_coach_paragraphs_and_metrics() -> void:
	_body_paragraph = TextParagraph.new()
	_body_paragraph.width = INNER_TEXT_W
	_body_paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	_body_paragraph.add_string(
		PhysicalCardType.bind_cjk_punctuation_static(_cur_body),
		_get_body_font(),
		15
	)

	var body_h := _body_paragraph.get_size().y
	var total_h := 56.0 + body_h
	if _cur_is_interactive and not _cur_action_text.is_empty():
		total_h += 12.0 + 34.0
	if _cur_is_interactive:
		total_h += 12.0 + 24.0 + 14.0
	else:
		total_h += 16.0 + 36.0 + 18.0
	_card_height = maxf(132.0, ceil(total_h))

	var bar_y := (_card_height - 14.0 - 24.0) if _cur_is_interactive else (_card_height - 18.0 - 36.0)
	var dot_cy := (bar_y + 12.0) if _cur_is_interactive else (bar_y + 18.0)
	var sk_tw := GameDB.font_sans.get_string_size("跳过教学", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if (GameDB != null and GameDB.font_sans != null) else 52.0
	_next_btn_rect = Rect2()
	_skip_btn_rect = Rect2()
	_exit_menu_btn_rect = Rect2()
	_continue_play_btn_rect = Rect2()
	if _cur_is_graduation:
		_continue_play_btn_rect = Rect2(CARD_W - 28.0 - 142.0, bar_y, 142.0, 36.0)
		_exit_menu_btn_rect = Rect2(_continue_play_btn_rect.position.x - 8.0 - 102.0, bar_y, 102.0, 36.0)
	elif _cur_is_interactive:
		var sk_tx := CARD_W - 28.0 - sk_tw
		_skip_btn_rect = Rect2(sk_tx - 8.0, dot_cy - 13.0, sk_tw + 16.0, 26.0)
	else:
		_next_btn_rect = Rect2(CARD_W - 28.0 - 112.0, bar_y, 112.0, 36.0)
		var sk_tx_r := _next_btn_rect.position.x - 14.0 - sk_tw
		_skip_btn_rect = Rect2(sk_tx_r - 8.0, dot_cy - 13.0, sk_tw + 16.0, 26.0)

	if _modal_body_paragraph == null:
		_modal_body_paragraph = TextParagraph.new()
		_modal_body_paragraph.width = 400.0
		_modal_body_paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		_modal_body_paragraph.add_string(
			PhysicalCardType.bind_cjk_punctuation_static("本次新手教学进度不会保存，退出后你随时可以在主界面或【规则说明】中重新开始教学。"),
			_get_body_font(),
			15
		)


func _clamp_card_pos(raw_pos: Vector2) -> Vector2:
	var max_x := VIEWPORT_W - CARD_W - 20.0
	var max_y := VIEWPORT_H - _card_height - 16.0
	return Vector2(
		clampf(raw_pos.x, 20.0, max_x),
		clampf(raw_pos.y, 76.0, max_y)
	)


func _build_forbidden_rects(spot_rect: Rect2, padded: bool) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if spot_rect.size.x > 1.0 and spot_rect.size.y > 1.0:
		out.append(spot_rect.grow(16.0 if padded else 2.0))
	if tabletop_ref == null:
		return out

	var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
	if payment_bar != null and payment_bar.visible:
		var pr: Rect2 = payment_bar.call("get_bar_global_rect") if payment_bar.has_method("get_bar_global_rect") else Rect2(payment_bar.global_position, payment_bar.size)
		if pr.size.x > 1.0 and pr.size.y > 1.0:
			out.append(pr.grow(12.0 if padded else 2.0))

	var autonomy_popover: Control = tabletop_ref.get("autonomy_popover") as Control
	if autonomy_popover != null and autonomy_popover.visible:
		var pop_r := Rect2()
		if autonomy_popover.has_method("get_box_global_rect"):
			pop_r = autonomy_popover.call("get_box_global_rect")
		if pop_r.size.x > 1.0 and pop_r.size.y > 1.0:
			out.append(pop_r.grow(12.0 if padded else 2.0))

	var hover_ov: Control = tabletop_ref.get("card_hover_overlay") as Control
	if hover_ov != null and hover_ov.has_method("get_current_pod_rect"):
		var hov_r: Rect2 = hover_ov.call("get_current_pod_rect")
		if hov_r.size.x > 1.0 and hov_r.size.y > 1.0:
			out.append(hov_r.grow(12.0 if padded else 2.0))

	if step_index == 3 or step_index == 8:
		var hand_fan: Control = tabletop_ref.get("hand_fan") as Control
		if hand_fan != null and hand_fan.visible and hand_fan.has_method("get_visible_card_global_rects"):
			var vis_rects: Array = hand_fan.call("get_visible_card_global_rects")
			for vr_item in vis_rects:
				if typeof(vr_item) == TYPE_RECT2:
					var vr := vr_item as Rect2
					if vr.size.x > 1.0 and vr.size.y > 1.0:
						out.append(vr.grow(10.0 if padded else 2.0))

	return out


func _rect_clear_of_all(cand_rect: Rect2, forbidden: Array[Rect2]) -> bool:
	for fr in forbidden:
		if cand_rect.intersects(fr):
			return false
	return true


func _solve_safe_card_pos(preferred_pos: Vector2, spot_rect: Rect2) -> Vector2:
	var card_sz := Vector2(CARD_W, _card_height)
	var clamped_pref := _clamp_card_pos(preferred_pos)
	var forbidden := _build_forbidden_rects(spot_rect, true)

	if _rect_clear_of_all(Rect2(clamped_pref, card_sz), forbidden):
		return clamped_pref

	var candidates: Array[Vector2] = [
		clamped_pref,
		Vector2(848.0, 736.0),
		Vector2(1108.0, 132.0),
		Vector2(1114.0, 396.0),
		Vector2(910.0, 248.0),
		Vector2(880.0, 248.0),
		Vector2(1380.0, 248.0),
		Vector2(416.0, 248.0),
		Vector2(392.0, 176.0),
		Vector2(392.0, 336.0),
		Vector2(1380.0, 112.0),
		Vector2(416.0, 108.0),
		Vector2(910.0, 544.0),
		Vector2(1380.0, 544.0),
		Vector2(416.0, 512.0),
		Vector2(910.0, 742.0),
		Vector2(1380.0, 736.0),
		Vector2(614.0, 96.0),
		Vector2(690.0, 236.0),
		Vector2(24.0, 96.0)
	]

	for fr in forbidden:
		candidates.append(Vector2(fr.end.x + 16.0, clamped_pref.y))
		candidates.append(Vector2(fr.position.x - CARD_W - 16.0, clamped_pref.y))
		candidates.append(Vector2(clamped_pref.x, fr.position.y - _card_height - 16.0))
		candidates.append(Vector2(clamped_pref.x, fr.end.y + 16.0))

	for gx in [24.0, 392.0, 650.0, 848.0, 910.0, 1114.0, 1436.0]:
		for gy in [82.0, 132.0, 210.0, 336.0, 456.0, 600.0, 742.0]:
			candidates.append(Vector2(gx, gy))

	var best_pos := clamped_pref
	var found_padded := false
	var best_score := 1e12

	for raw_c in candidates:
		var cp := _clamp_card_pos(raw_c)
		if _rect_clear_of_all(Rect2(cp, card_sz), forbidden):
			var sc := cp.distance_to(_cur_card_pos) * 0.62 + cp.distance_to(clamped_pref) * 0.38
			if sc < best_score:
				best_score = sc
				best_pos = cp
				found_padded = true

	if found_padded:
		return best_pos

	var raw_forbidden := _build_forbidden_rects(spot_rect, false)
	var min_overlap := 1e12
	for raw_c2 in candidates:
		var cp2 := _clamp_card_pos(raw_c2)
		var cr2 := Rect2(cp2, card_sz)
		var ov_sum := 0.0
		for rfr in raw_forbidden:
			var inter := cr2.intersection(rfr)
			ov_sum += inter.size.x * inter.size.y
		var tie := cp2.distance_to(_cur_card_pos) * 0.001
		if ov_sum + tie < min_overlap:
			min_overlap = ov_sum + tie
			best_pos = cp2

	return best_pos


func _update_blockers_layout() -> void:
	if _blockers.size() < 4:
		return
	var w := size.x if size.x > 400.0 else VIEWPORT_W
	var h := size.y if size.y > 300.0 else VIEWPORT_H

	var full_lock := (
		not _cur_is_interactive
		or _cur_is_graduation
		or _night_hidden
		or _entry_reveal_timer > 0.0
		or _settling
		or is_confirm_modal_open()
		or _target_spot_rect.size.x < 2.0
		or _target_spot_rect.size.y < 2.0
	)

	if full_lock:
		_blockers[0].position = Vector2.ZERO
		_blockers[0].size = Vector2(w, h)
		_blockers[0].visible = true
		for i in range(1, 4):
			_blockers[i].position = Vector2.ZERO
			_blockers[i].size = Vector2.ZERO
			_blockers[i].visible = false
		return

	var hx0 := clampf(_target_spot_rect.position.x, 0.0, w)
	var hy0 := clampf(_target_spot_rect.position.y, 0.0, h)
	var hx1 := clampf(_target_spot_rect.end.x, hx0, w)
	var hy1 := clampf(_target_spot_rect.end.y, hy0, h)

	_blockers[0].position = Vector2(0.0, 0.0)
	_blockers[0].size = Vector2(w, hy0)
	_blockers[0].visible = hy0 > 0.5

	_blockers[1].position = Vector2(0.0, hy1)
	_blockers[1].size = Vector2(w, maxf(0.0, h - hy1))
	_blockers[1].visible = (h - hy1) > 0.5

	_blockers[2].position = Vector2(0.0, hy0)
	_blockers[2].size = Vector2(hx0, maxf(0.0, hy1 - hy0))
	_blockers[2].visible = hx0 > 0.5 and (hy1 - hy0) > 0.5

	_blockers[3].position = Vector2(hx1, hy0)
	_blockers[3].size = Vector2(maxf(0.0, w - hx1), maxf(0.0, hy1 - hy0))
	_blockers[3].visible = (w - hx1) > 0.5 and (hy1 - hy0) > 0.5


# ==================== 输入拦截与按钮事件 ====================

func _try_cancel_active_substate() -> bool:
	if tabletop_ref == null or not is_instance_valid(tabletop_ref):
		return false
	var autonomy_popover: Control = tabletop_ref.get("autonomy_popover") as Control
	if autonomy_popover != null and autonomy_popover.visible:
		Sfx.play_button()
		autonomy_popover.visible = false
		if autonomy_popover.has_signal("closed"):
			autonomy_popover.emit_signal("closed")
		return true
	var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
	if payment_bar != null and payment_bar.visible:
		Sfx.play_button()
		if tabletop_ref.has_method("_clear_selection_and_targeting"):
			tabletop_ref.call("_clear_selection_and_targeting", true)
		if tabletop_ref.has_method("_sync_all_views"):
			tabletop_ref.call("_sync_all_views", false)
		return true
	return false


func _on_blocker_gui_input(event: InputEvent, blocker: Control) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if _entry_reveal_timer > 0.0:
			blocker.accept_event()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return
		if _settling:
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _settle_elapsed >= 0.32:
				_finish_settle_fast_forward()
			blocker.accept_event()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return

		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_try_cancel_active_substate()
			blocker.accept_event()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return

		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if tabletop_ref != null and is_instance_valid(tabletop_ref):
				var hf_rel: Control = tabletop_ref.get("hand_fan") as Control
				if hf_rel != null and int(hf_rel.get("_pressed_idx")) >= 0:
					return

		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and tabletop_ref != null and is_instance_valid(tabletop_ref):
			var gpos := mb.global_position
			var autonomy_popover: Control = tabletop_ref.get("autonomy_popover") as Control
			if step_index == 6 and autonomy_popover != null and autonomy_popover.visible:
				Sfx.play_button()
				autonomy_popover.visible = false
				if autonomy_popover.has_signal("closed"):
					autonomy_popover.emit_signal("closed")
				blocker.accept_event()
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				return

			var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
			var sel_cid := String(tabletop_ref.get("selected_hand_card_id"))
			if payment_bar != null and payment_bar.visible and not sel_cid.is_empty() and is_hand_card_allowed(sel_cid):
				var hf: Control = tabletop_ref.get("hand_fan") as Control
				if hf != null and hf.has_method("get_card_spotlight_global_rect"):
					var sel_r: Rect2 = hf.call("get_card_spotlight_global_rect", sel_cid)
					if sel_r.has_point(gpos):
						if tabletop_ref.has_method("_on_hand_card_clicked"):
							tabletop_ref.call("_on_hand_card_clicked", sel_cid, sel_r.get_center())
						blocker.accept_event()
						if is_inside_tree():
							get_viewport().set_input_as_handled()
						return

		blocker.accept_event()
		if is_inside_tree():
			get_viewport().set_input_as_handled()
	elif event is InputEventPanGesture or event is InputEventMagnifyGesture:
		blocker.accept_event()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if is_confirm_modal_open():
			if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_SPACE or kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
				if _modal_guard_timer <= 0.0:
					Sfx.play_button()
					_set_confirm_modal_open(false)
				get_viewport().set_input_as_handled()
			return

		if _night_hidden or _entry_reveal_timer > 0.0:
			if kev.keycode == KEY_SPACE or kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
				get_viewport().set_input_as_handled()
			return

		if _settling:
			if kev.keycode == KEY_SPACE or kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
				if _settle_elapsed >= 0.32:
					_finish_settle_fast_forward()
				get_viewport().set_input_as_handled()
			return

		if kev.keycode == KEY_SPACE or kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
			if step_index == 0 or step_index == 1:
				if _input_guard_timer <= 0.0:
					_advance_reading_step()
				get_viewport().set_input_as_handled()
			elif step_index == 10:
				if _input_guard_timer <= 0.0:
					Sfx.play_stamp()
					mark_completed()
					close_tutorial_silently()
					continue_playing_requested.emit()
					finished.emit()
				get_viewport().set_input_as_handled()


func _on_coach_card_gui_input(event: InputEvent) -> void:
	if is_confirm_modal_open() or _entry_reveal_timer > 0.0:
		_coach_card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		_coach_card.accept_event()
		return

	if _settling:
		_coach_card.mouse_default_cursor_shape = Control.CURSOR_ARROW
		if event is InputEventMouseButton:
			var mb_s := event as InputEventMouseButton
			if mb_s.pressed and mb_s.button_index == MOUSE_BUTTON_LEFT and _settle_elapsed >= 0.32:
				_finish_settle_fast_forward()
		_coach_card.accept_event()
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		var mpos := (event as InputEventMouseMotion).position
		var hk := ""
		if _cur_is_graduation:
			if _continue_play_btn_rect.has_point(mpos):
				hk = "continue_play"
			elif _exit_menu_btn_rect.has_point(mpos):
				hk = "exit_menu"
		else:
			if not _cur_is_interactive and _next_btn_rect.has_point(mpos):
				hk = "next"
			elif _skip_btn_rect.has_point(mpos):
				hk = "skip"
		_coach_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hk != "" else Control.CURSOR_ARROW
		if hk != _card_hover_key:
			_card_hover_key = hk
			_coach_card.queue_redraw()
		_coach_card.accept_event()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_try_cancel_active_substate()
			_coach_card.accept_event()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var mpos2 := mb.position
			if _cur_is_graduation:
				if _input_guard_timer <= 0.0:
					if _continue_play_btn_rect.has_point(mpos2):
						Sfx.play_stamp()
						mark_completed()
						close_tutorial_silently()
						continue_playing_requested.emit()
						finished.emit()
					elif _exit_menu_btn_rect.has_point(mpos2):
						Sfx.play_button()
						mark_completed()
						close_tutorial_silently()
						exit_to_menu_requested.emit()
			else:
				if not _cur_is_interactive and _next_btn_rect.has_point(mpos2):
					if _input_guard_timer <= 0.0:
						_advance_reading_step()
				elif _skip_btn_rect.has_point(mpos2):
					request_escape_prompt()
		_coach_card.accept_event()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func _on_confirm_modal_gui_input(event: InputEvent) -> void:
	_compute_modal_rects()
	if event is InputEventMouseMotion:
		var mpos := (event as InputEventMouseMotion).position
		var hk := ""
		if _modal_keep_rect.has_point(mpos):
			hk = "keep"
		elif _modal_quit_rect.has_point(mpos):
			hk = "quit"
		_confirm_exit_modal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hk != "" else Control.CURSOR_ARROW
		if hk != _modal_hover_key:
			_modal_hover_key = hk
			_confirm_exit_modal.queue_redraw()
		_confirm_exit_modal.accept_event()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if _modal_guard_timer > 0.0:
			_confirm_exit_modal.accept_event()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			Sfx.play_button()
			_set_confirm_modal_open(false)
			_confirm_exit_modal.accept_event()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var mpos2 := mb.position
			if _modal_keep_rect.has_point(mpos2):
				Sfx.play_button()
				_set_confirm_modal_open(false)
			elif _modal_quit_rect.has_point(mpos2):
				Sfx.play_button()
				close_tutorial_silently()
				exit_to_menu_requested.emit()
			elif not _modal_box_rect.has_point(mpos2):
				Sfx.play_button()
				_set_confirm_modal_open(false)
		_confirm_exit_modal.accept_event()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


# ==================== 聚焦框、刻度折角、正对短引线与呼吸微三角绘制 ====================

func _clamp_rect_to_viewport(r: Rect2, margin: float = 3.0) -> Rect2:
	var w := size.x if size.x > 400.0 else VIEWPORT_W
	var h := size.y if size.y > 300.0 else VIEWPORT_H
	var x0 := clampf(r.position.x, margin, w - margin)
	var y0 := clampf(r.position.y, margin, h - margin)
	var x1 := clampf(r.end.x, x0, w - margin)
	var y1 := clampf(r.end.y, y0, h - margin)
	return Rect2(Vector2(x0, y0), Vector2(x1 - x0, y1 - y0))


func _draw_rrect_stroke(canvas: CanvasItem, rect: Rect2, radius: float, col: Color, width: float) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = col
	sb.set_border_width_all(maxi(1, int(round(width))))
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	canvas.draw_style_box(sb, rect)


func _draw_rrect_filled(canvas: CanvasItem, rect: Rect2, radius: float, col: Color) -> void:
	if rect.size.x <= 0.5 or rect.size.y <= 0.5:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	canvas.draw_style_box(sb, rect)


func _draw_frame_canvas() -> void:
	if _night_hidden or is_confirm_modal_open() or _cur_spot_rect.size.x < 2.0 or _cur_spot_rect.size.y < 2.0:
		return

	var period := 1.8 if _cur_is_interactive else 3.6
	var wave := 0.5 + 0.5 * sin(_anim_t * TAU / period)
	var main_col := COL_ACT_MAIN if _cur_is_interactive else COL_READ_MAIN
	var bright_col := COL_ACT_BRIGHT if _cur_is_interactive else COL_READ_BRIGHT

	var safe_spot := _clamp_rect_to_viewport(_cur_spot_rect, 3.0)

	# 1. 双层光学聚焦框（全局视口 3px 安全钳制防削边）
	var halo_rect := _clamp_rect_to_viewport(safe_spot.grow(2.5), 3.0)
	var halo_a := lerpf(0.16, 0.34, wave) if _cur_is_interactive else lerpf(0.14, 0.26, wave)
	_draw_rrect_stroke(_frame_canvas, halo_rect, 16.0, Color(main_col.r, main_col.g, main_col.b, halo_a), 4.0)

	var inner_a := lerpf(0.76, 0.98, wave) if _cur_is_interactive else lerpf(0.68, 0.90, wave)
	var inner_w := 2.0 if _cur_is_interactive else 1.5
	_draw_rrect_stroke(_frame_canvas, safe_spot, 14.0, Color(bright_col.r, bright_col.g, bright_col.b, inner_a), inner_w)

	# 2. 四角临床刻度 L 折角（小框短边 < 100px 缩至外推 3px 与臂长 10px）
	var br := _clamp_rect_to_viewport(safe_spot.grow(_bracket_offset), 3.0)
	var max_arm := 10.0 if _is_small_spot(safe_spot) else 14.0
	var arm := minf(max_arm, minf(br.size.x, br.size.y) * 0.32)
	var br_col := Color(bright_col.r, bright_col.g, bright_col.b, 0.92)
	_frame_canvas.draw_polyline(PackedVector2Array([
		Vector2(br.position.x, br.position.y + arm),
		Vector2(br.position.x, br.position.y),
		Vector2(br.position.x + arm, br.position.y)
	]), br_col, 2.0, true)
	_frame_canvas.draw_polyline(PackedVector2Array([
		Vector2(br.end.x - arm, br.position.y),
		Vector2(br.end.x, br.position.y),
		Vector2(br.end.x, br.position.y + arm)
	]), br_col, 2.0, true)
	_frame_canvas.draw_polyline(PackedVector2Array([
		Vector2(br.position.x, br.end.y - arm),
		Vector2(br.position.x, br.end.y),
		Vector2(br.position.x + arm, br.end.y)
	]), br_col, 2.0, true)
	_frame_canvas.draw_polyline(PackedVector2Array([
		Vector2(br.end.x - arm, br.end.y),
		Vector2(br.end.x, br.end.y),
		Vector2(br.end.x, br.end.y - arm)
	]), br_col, 2.0, true)

	# 3. 整窗镂空内的关键子按钮薄荷青脉冲内框（叶老师 18 体力按钮 / 晨间购买按钮）
	if _cur_inner_rect.size.x > 2.0 and _cur_inner_rect.size.y > 2.0:
		var pulse_in := 0.5 + 0.5 * sin(_anim_t * TAU / 1.6)
		_draw_rrect_stroke(_frame_canvas, _cur_inner_rect.grow(2.0), 12.0, Color(0.176, 0.831, 0.749, lerpf(0.18, 0.42, pulse_in)), 4.0)
		_draw_rrect_stroke(_frame_canvas, _cur_inner_rect, 10.0, Color(0.369, 0.918, 0.831, lerpf(0.82, 1.0, pulse_in)), 2.0)

	# 4. 正对短直引线 + 远距/斜对角框外 10×6px 薄荷青呼吸实心小三角标
	var card_r := Rect2(_cur_card_pos, Vector2(CARD_W, _card_height))
	_draw_orthogonal_leader_or_triangle(_frame_canvas, card_r, safe_spot, main_col, bright_col)


func _draw_orthogonal_leader_or_triangle(canvas: CanvasItem, card_r: Rect2, spot_r: Rect2, main_col: Color, bright_col: Color) -> void:
	var spot_outer := _clamp_rect_to_viewport(spot_r.grow(6.0), 3.0)
	var line_drawn := false
	var p_start := Vector2.ZERO
	var p_end := Vector2.ZERO

	# 仅当两框正上/正下/正左/正右相对、净距在 14..72px 且去圆角平直边重叠 >= 48px 时画纯短直线
	var spot_inset_x := minf(28.0, maxf(16.0, spot_outer.size.x * 0.22))
	var spot_inset_y := minf(28.0, maxf(16.0, spot_outer.size.y * 0.22))

	if card_r.position.y >= spot_outer.end.y:
		var gap_b := card_r.position.y - spot_outer.end.y
		var ox0 := maxf(card_r.position.x + 28.0, spot_outer.position.x + spot_inset_x)
		var ox1 := minf(card_r.end.x - 28.0, spot_outer.end.x - spot_inset_x)
		if gap_b >= 14.0 and gap_b <= 72.0 and (ox1 - ox0) >= 48.0:
			var mx := (ox0 + ox1) * 0.5
			p_start = Vector2(mx, card_r.position.y)
			p_end = Vector2(mx, spot_outer.end.y)
			line_drawn = true
	elif spot_outer.position.y >= card_r.end.y:
		var gap_t := spot_outer.position.y - card_r.end.y
		var ox0_t := maxf(card_r.position.x + 28.0, spot_outer.position.x + spot_inset_x)
		var ox1_t := minf(card_r.end.x - 28.0, spot_outer.end.x - spot_inset_x)
		if gap_t >= 14.0 and gap_t <= 72.0 and (ox1_t - ox0_t) >= 48.0:
			var mx2 := (ox0_t + ox1_t) * 0.5
			p_start = Vector2(mx2, card_r.end.y)
			p_end = Vector2(mx2, spot_outer.position.y)
			line_drawn = true
	elif card_r.position.x >= spot_outer.end.x:
		var gap_r := card_r.position.x - spot_outer.end.x
		var oy0 := maxf(card_r.position.y + 28.0, spot_outer.position.y + spot_inset_y)
		var oy1 := minf(card_r.end.y - 28.0, spot_outer.end.y - spot_inset_y)
		if gap_r >= 14.0 and gap_r <= 72.0 and (oy1 - oy0) >= 48.0:
			var my := (oy0 + oy1) * 0.5
			p_start = Vector2(card_r.position.x, my)
			p_end = Vector2(spot_outer.end.x, my)
			line_drawn = true
	elif spot_outer.position.x >= card_r.end.x:
		var gap_l := spot_outer.position.x - card_r.end.x
		var oy0_l := maxf(card_r.position.y + 28.0, spot_outer.position.y + spot_inset_y)
		var oy1_l := minf(card_r.end.y - 28.0, spot_outer.end.y - spot_inset_y)
		if gap_l >= 14.0 and gap_l <= 72.0 and (oy1_l - oy0_l) >= 48.0:
			var my2 := (oy0_l + oy1_l) * 0.5
			p_start = Vector2(card_r.end.x, my2)
			p_end = Vector2(spot_outer.position.x, my2)
			line_drawn = true

	if line_drawn:
		var line_col := Color(bright_col.r, bright_col.g, bright_col.b, 0.78)
		canvas.draw_line(p_start, p_end, line_col, 1.5, true)
		canvas.draw_circle(p_start, 3.0, main_col)
		canvas.draw_circle(p_end, 4.5, Color("#0F172A", 0.88))
		canvas.draw_arc(p_end, 4.5, 0.0, TAU, 24, bright_col, 1.5, true)
		canvas.draw_circle(p_end, 2.0, Color("#F8FAFC"))
		return

	# 远距或斜对角：不画连接线，在聚焦框朝向提示卡/屏幕中心一侧平直边外推 8px 绘制 10×6px 呼吸实心小三角
	var tri_wave := 0.5 + 0.5 * sin(_anim_t * TAU / 1.8)
	var out_dist := 8.0 - 3.0 * tri_wave
	var tri_col := Color(COL_ACT_BRIGHT.r, COL_ACT_BRIGHT.g, COL_ACT_BRIGHT.b, lerpf(0.84, 1.0, tri_wave))
	var pts := PackedVector2Array()

	var min_tx := minf(spot_r.position.x + 24.0, spot_r.get_center().x)
	var max_tx := maxf(spot_r.end.x - 24.0, spot_r.get_center().x)
	var tip_x := clampf(card_r.get_center().x, min_tx, max_tx)

	var min_ty := minf(spot_r.position.y + 24.0, spot_r.get_center().y)
	var max_ty := maxf(spot_r.end.y - 24.0, spot_r.get_center().y)
	var tip_y := clampf(card_r.get_center().y, min_ty, max_ty)

	if spot_r.end.x <= 380.0:
		var tip_l := Vector2(spot_r.end.x + out_dist, tip_y)
		pts = PackedVector2Array([
			tip_l,
			tip_l + Vector2(6.0, -5.0),
			tip_l + Vector2(6.0, 5.0)
		])
	elif spot_r.position.y >= 500.0:
		var tip_d := Vector2(tip_x, spot_r.position.y - out_dist)
		pts = PackedVector2Array([
			tip_d,
			tip_d + Vector2(-5.0, -6.0),
			tip_d + Vector2(5.0, -6.0)
		])
	elif spot_r.end.y <= 500.0:
		var tip_u := Vector2(tip_x, spot_r.end.y + out_dist)
		pts = PackedVector2Array([
			tip_u,
			tip_u + Vector2(-5.0, 6.0),
			tip_u + Vector2(5.0, 6.0)
		])
	elif spot_r.get_center().x > 960.0:
		var tip_r := Vector2(spot_r.position.x - out_dist, tip_y)
		pts = PackedVector2Array([
			tip_r,
			tip_r + Vector2(-6.0, -5.0),
			tip_r + Vector2(-6.0, 5.0)
		])
	else:
		var tip_l2 := Vector2(spot_r.end.x + out_dist, tip_y)
		pts = PackedVector2Array([
			tip_l2,
			tip_l2 + Vector2(6.0, -5.0),
			tip_l2 + Vector2(6.0, 5.0)
		])

	canvas.draw_colored_polygon(pts, tri_col)
	canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), tri_col, 1.0, true)


# ==================== 460px 临床深石板教学提示卡绘制 ====================

func _draw_coach_card() -> void:
	if GameDB == null or GameDB.font_bold == null or GameDB.font_sans == null:
		return

	_next_btn_rect = Rect2()
	_skip_btn_rect = Rect2()
	_exit_menu_btn_rect = Rect2()
	_continue_play_btn_rect = Rect2()

	var w := CARD_W
	var h := _card_height
	var card_r := Rect2(Vector2.ZERO, Vector2(w, h))
	var bd_col := COL_ACT_BORDER if _cur_is_interactive else COL_READ_BORDER
	var eyebrow_col := COL_ACT_MAIN if _cur_is_interactive else COL_READ_MAIN
	var badge_fg := COL_ACT_BRIGHT if _cur_is_interactive else COL_READ_BRIGHT

	_draw_rrect_filled(_coach_card, Rect2(Vector2(0.0, 6.0), Vector2(w, h)), 14.0, Color(0.02, 0.04, 0.08, 0.42))
	_draw_rrect_filled(_coach_card, card_r, 14.0, Color("#161B24", 0.97))
	_draw_rrect_stroke(_coach_card, card_r, 14.0, bd_col, 1.5)
	_draw_rrect_filled(_coach_card, Rect2(28.0, 0.5, 56.0, 3.0), 1.5, eyebrow_col)

	var badge_r := Rect2(28.0, 20.0, 54.0, 22.0)
	_draw_rrect_filled(_coach_card, badge_r, 6.0, Color("#0F172A"))
	_draw_rrect_stroke(_coach_card, badge_r, 6.0, Color(eyebrow_col.r, eyebrow_col.g, eyebrow_col.b, 0.65), 1.0)
	var step_str := "%02d / %02d" % [step_index + 1, TOTAL_STEPS]
	var num_fnt := GameDB.font_num if GameDB.font_num != null else GameDB.font_bold
	_coach_card.draw_string(num_fnt, Vector2(badge_r.position.x, badge_r.position.y + 15.5), step_str, HORIZONTAL_ALIGNMENT_CENTER, badge_r.size.x, 12, badge_fg)

	var txt_a := clampf(_sub_content_alpha, 0.0, 1.0)
	_coach_card.draw_string(GameDB.font_bold, Vector2(92.0, 38.0), _cur_title, HORIZONTAL_ALIGNMENT_LEFT, w - 116.0, 19, Color(0.973, 0.98, 0.988, txt_a))

	var cy := 56.0
	if _body_paragraph != null:
		_body_paragraph.draw(_coach_card.get_canvas_item(), Vector2(28.0, cy), Color(0.886, 0.91, 0.941, txt_a))
		cy += _body_paragraph.get_size().y

	if _cur_is_interactive and not _cur_action_text.is_empty():
		cy += 12.0
		var act_r := Rect2(28.0, cy, INNER_TEXT_W, 34.0)
		_draw_rrect_filled(_coach_card, act_r, 8.0, Color(0.067, 0.157, 0.173, txt_a))
		_draw_rrect_stroke(_coach_card, act_r, 8.0, Color(0.176, 0.831, 0.749, 0.34 * txt_a), 1.0)
		_draw_rrect_filled(_coach_card, Rect2(act_r.position.x, act_r.position.y + 4.0, 3.0, act_r.size.y - 8.0), 1.5, Color(0.176, 0.831, 0.749, txt_a))
		_coach_card.draw_string(GameDB.font_bold, Vector2(act_r.position.x + 13.0, act_r.position.y + 22.5), _cur_action_text, HORIZONTAL_ALIGNMENT_LEFT, act_r.size.x - 20.0, 14, Color(0.8, 0.984, 0.945, txt_a))
		cy += 34.0

	var bar_y := (h - 14.0 - 24.0) if _cur_is_interactive else (h - 18.0 - 36.0)
	var dot_cy := (bar_y + 12.0) if _cur_is_interactive else (bar_y + 18.0)
	var dx := 28.0
	for i in range(TOTAL_STEPS):
		if i == step_index:
			_draw_rrect_filled(_coach_card, Rect2(dx, dot_cy - 2.6, 12.0, 5.2), 2.6, eyebrow_col)
			dx += 12.0 + 4.0
		elif i < step_index:
			_coach_card.draw_circle(Vector2(dx + 2.5, dot_cy), 2.5, Color(0.176, 0.831, 0.749, 0.72))
			dx += 5.0 + 4.0
		else:
			_coach_card.draw_circle(Vector2(dx + 2.5, dot_cy), 2.5, Color("#334155"))
			dx += 5.0 + 4.0

	if _cur_is_graduation:
		_continue_play_btn_rect = Rect2(w - 28.0 - 142.0, bar_y, 142.0, 36.0)
		_exit_menu_btn_rect = Rect2(_continue_play_btn_rect.position.x - 8.0 - 102.0, bar_y, 102.0, 36.0)

		var ex_hov := _card_hover_key == "exit_menu"
		GameDB.draw_pill(_coach_card, _exit_menu_btn_rect, Color("#2B3548") if ex_hov else Color("#202736"), Color("#475569"), 1, 9)
		_coach_card.draw_string(GameDB.font_bold, Vector2(_exit_menu_btn_rect.position.x, _exit_menu_btn_rect.position.y + 23.5), "返回主界面", HORIZONTAL_ALIGNMENT_CENTER, _exit_menu_btn_rect.size.x, 13, Color("#E2E8F0"))

		var cont_hov := _card_hover_key == "continue_play"
		GameDB.draw_pill(_coach_card, _continue_play_btn_rect, Color("#2B8A6B") if cont_hov else Color("#23785E"), Color("#6EE7B7"), 1, 9)
		_coach_card.draw_string(GameDB.font_bold, Vector2(_continue_play_btn_rect.position.x, _continue_play_btn_rect.position.y + 23.5), "继续打完本局 ▸", HORIZONTAL_ALIGNMENT_CENTER, _continue_play_btn_rect.size.x, 14, Color("#FFFFFF"))
		return

	var sk_tw := GameDB.font_sans.get_string_size("跳过教学", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var sk_tx := 0.0
	if _cur_is_interactive:
		sk_tx = w - 28.0 - sk_tw
		_skip_btn_rect = Rect2(sk_tx - 8.0, dot_cy - 13.0, sk_tw + 16.0, 26.0)
	else:
		_next_btn_rect = Rect2(w - 28.0 - 112.0, bar_y, 112.0, 36.0)
		sk_tx = _next_btn_rect.position.x - 14.0 - sk_tw
		_skip_btn_rect = Rect2(sk_tx - 8.0, dot_cy - 13.0, sk_tw + 16.0, 26.0)
		var nx_hov := _card_hover_key == "next"
		GameDB.draw_pill(_coach_card, _next_btn_rect, Color("#3B82B6") if nx_hov else Color("#286684"), Color("#7DD3FC"), 1, 9)
		_coach_card.draw_string(GameDB.font_bold, Vector2(_next_btn_rect.position.x, _next_btn_rect.position.y + 23.5), "下一步 ▸", HORIZONTAL_ALIGNMENT_CENTER, _next_btn_rect.size.x, 14, Color("#F8FAFC"))

	var sk_hov := _card_hover_key == "skip"
	if sk_hov:
		_draw_rrect_filled(_coach_card, _skip_btn_rect, 7.0, Color("#243044", 0.95))
	_coach_card.draw_string(
		GameDB.font_sans,
		Vector2(sk_tx, dot_cy + 4.8),
		"跳过教学",
		HORIZONTAL_ALIGNMENT_LEFT,
		sk_tw + 4.0,
		13,
		Color("#F1F5F9") if sk_hov else Color("#8A99AD")
	)


# ==================== 统一模态框家族语言：退出新手教学确认框 (448×178px) ====================

func _draw_confirm_exit_modal() -> void:
	if GameDB == null or GameDB.font_bold == null or GameDB.font_sans == null:
		return

	var w := size.x if size.x > 400.0 else VIEWPORT_W
	var h := size.y if size.y > 300.0 else VIEWPORT_H

	_confirm_exit_modal.draw_rect(Rect2(0.0, 0.0, w, h), Color(0.03, 0.05, 0.09, 0.58), true)

	_compute_modal_rects()
	var b := _modal_box_rect

	_draw_rrect_filled(_confirm_exit_modal, Rect2(b.position + Vector2(0.0, 8.0), b.size), 14.0, Color(0.02, 0.03, 0.06, 0.48))
	_draw_rrect_filled(_confirm_exit_modal, b, 14.0, Color("#161B24", 0.99))
	_draw_rrect_stroke(_confirm_exit_modal, b, 14.0, Color("#3B82B6"), 1.5)

	# 标题左侧 4×18px #38BDF8 冰青竖条
	_draw_rrect_filled(_confirm_exit_modal, Rect2(b.position.x + 24.0, b.position.y + 22.0, 4.0, 18.0), 2.0, Color("#38BDF8"))
	_confirm_exit_modal.draw_string(GameDB.font_bold, b.position + Vector2(36.0, 38.0), "退出新手教学？", HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 60.0, 18, Color("#F8FAFC"))

	if _modal_body_paragraph != null:
		_modal_body_paragraph.draw(_confirm_exit_modal.get_canvas_item(), b.position + Vector2(24.0, 58.0), Color("#CBD5E1"))

	# 右下对齐「左次右主」：左侧次按钮「退出教学」(116×38)，右侧主按钮「继续教学」(132×38)
	var qt_hov := _modal_hover_key == "quit"
	GameDB.draw_pill(_confirm_exit_modal, _modal_quit_rect, Color("#BE344B") if qt_hov else Color("#202736"), Color("#FDA4AF") if qt_hov else Color("#475569"), 1, 9)
	_confirm_exit_modal.draw_string(GameDB.font_bold, Vector2(_modal_quit_rect.position.x, _modal_quit_rect.position.y + 24.5), "退出教学", HORIZONTAL_ALIGNMENT_CENTER, _modal_quit_rect.size.x, 14, Color("#FFFFFF") if qt_hov else Color("#E2E8F0"))

	var kp_hov := _modal_hover_key == "keep"
	GameDB.draw_pill(_confirm_exit_modal, _modal_keep_rect, Color("#3B82B6") if kp_hov else Color("#286684"), Color("#7DD3FC"), 1, 9)
	_confirm_exit_modal.draw_string(GameDB.font_bold, Vector2(_modal_keep_rect.position.x, _modal_keep_rect.position.y + 24.5), "继续教学", HORIZONTAL_ALIGNMENT_CENTER, _modal_keep_rect.size.x, 14, Color("#FFFFFF"))
