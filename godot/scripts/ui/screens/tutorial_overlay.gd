class_name TutorialOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.4.7 三天十二步渐进式新手序章与正式局首次情境提示总控
## 1. 渐进式冷石板磨砂遮罩（驱动 VfxDirector.set_locked_zone_masks / play_zone_scan_unlock）
## 2. 460px（第 11 步 440px）极简深石板两句引导卡（零空点下一步按钮、零分号、多禁区避让）
## 3. 2.5s（顺延日首次 0.8s）无字纯白光迹虚影示范 + 第 3 天未满轨无失败顺延与最优下一手决策器
## 4. 正式局首次遇到才浮现一次的 7 条非阻塞情境提示气泡 ContextTipBubble（z_index = 210）

signal finished()
signal exit_to_menu_requested()
signal continue_playing_requested()

const SAVE_PATH := "user://whiteroom_tutorial_v247.cfg"
const CONTEXT_TIPS_PATH := "user://whiteroom_context_tips_v247.cfg"
const SpotlightShader := preload("res://shaders/tutorial_spotlight.gdshader")

const VIEWPORT_W := 1920.0
const VIEWPORT_H := 1080.0
const CARD_W_DEFAULT := 460.0
const CARD_W_STEP11 := 440.0
const TOTAL_STEPS := 12

const COL_DIM_NORMAL := Color(0.05, 0.07, 0.11, 0.16)
const COL_DIM_LIGHT := Color(0.05, 0.07, 0.11, 0.07)

const COL_ACT_MAIN := Color("#34D399")
const COL_ACT_BRIGHT := Color("#6EE7B7")
const COL_ACT_CYAN := Color("#38BDF8")

const INITIAL_LOCKED_ZONES: Array[String] = [
	"map_board",
	"day_pod",
	"track_route",
	"vital_exp",
	"blue_strip",
	"res_opp",
	"vital_bond",
	"attr_physique",
	"attr_compute",
	"attr_freedom",
	"attr_perception",
	"pass_turn_btn",
	"track_authority",
	"vital_sanity",
	"track_chaos",
	"personal_cards_bar",
	"tag_matrix",
	"std_action_strip",
	"deck_discard_pod",
	"score_capsule",
	"top_nav_bar",
	"res_trust",
	"attr_charm",
	"res_hazard",
	"attr_scheme"
]

static var save_path_override: String = ""
static var context_tips_path_override: String = ""

var step_num: int = 1
var step_index: int = 0
var free_play_mode: bool = false
var tabletop_ref: Control = null

var _mask_rect: ColorRect = null
var _mask_mat: ShaderMaterial = null
var _frame_canvas: Control = null
var _coach_card: Control = null
var _confirm_exit_modal: Control = null

var _body_font_var: FontVariation = null
var _body_paragraph: TextParagraph = null
var _modal_body_paragraph: TextParagraph = null

var _cur_substate_sig: String = ""
var _cur_body: String = ""
var _cur_card_w: float = CARD_W_DEFAULT
var _card_height: float = 164.0
var _night_hidden: bool = false

var _target_spot_rect: Rect2 = Rect2(600.0, 620.0, 220.0, 290.0)
var _cur_spot_rect: Rect2 = Rect2(600.0, 620.0, 220.0, 290.0)
var _target_spot2_rect: Rect2 = Rect2()
var _cur_spot2_rect: Rect2 = Rect2()
var _secondary_rects: Array[Dictionary] = []
var _target_card_pos: Vector2 = Vector2(420.0, 380.0)
var _cur_card_pos: Vector2 = Vector2(420.0, 380.0)
var _cur_dim_color: Color = COL_DIM_NORMAL
var _anim_t: float = 0.0

var _entry_reveal_timer: float = 0.0
var _overlay_alpha: float = 1.0
var _input_guard_timer: float = 0.0
var _modal_guard_timer: float = 0.0
var _vignette_busy: bool = false
var _nudge_pulse: float = 0.0

var _c48_injected: bool = false
var _step9_auto_pass_triggered: bool = false
var _step9_auto_pass_timer: float = -1.0
var _step11_blue_hint_timer: float = 0.0
var _grace_fast_guide_pending: bool = false
var _was_grace_extended: bool = false
var _registered_guide_sig: String = ""

var _modal_box_rect: Rect2 = Rect2()
var _modal_quit_rect: Rect2 = Rect2()
var _modal_keep_rect: Rect2 = Rect2()
var _modal_hover_key: String = ""


func _init() -> void:
	z_index = 272
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	position = Vector2.ZERO
	custom_minimum_size = Vector2(VIEWPORT_W, VIEWPORT_H)
	size = Vector2(VIEWPORT_W, VIEWPORT_H)
	visible = false
	_ensure_child_nodes()


func _ready() -> void:
	z_index = 272
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_ensure_child_nodes()
	set_process(true)
	set_process_input(true)


static func get_save_path() -> String:
	return save_path_override if not save_path_override.is_empty() else SAVE_PATH


static func get_context_tips_path() -> String:
	return context_tips_path_override if not context_tips_path_override.is_empty() else CONTEXT_TIPS_PATH


static func has_completed_tutorial() -> bool:
	var p := get_save_path()
	var cfg := ConfigFile.new()
	if cfg.load(p) == OK:
		return bool(cfg.get_value("tutorial", "prologue_completed", false))
	return false


func has_completed_before() -> bool:
	return TutorialOverlay.has_completed_tutorial()


func mark_completed() -> void:
	var p := TutorialOverlay.get_save_path()
	var cfg := ConfigFile.new()
	cfg.load(p)
	cfg.set_value("tutorial", "prologue_completed", true)
	cfg.set_value("tutorial", "version", "2.4.7")
	cfg.save(p)


static func is_context_tip_shown(tip_key: String) -> bool:
	var p := get_context_tips_path()
	var cfg := ConfigFile.new()
	if cfg.load(p) == OK:
		return bool(cfg.get_value("shown_tips", tip_key, false))
	return false


static func mark_context_tip_shown(tip_key: String) -> void:
	if tip_key.is_empty():
		return
	var p := get_context_tips_path()
	var cfg := ConfigFile.new()
	cfg.load(p)
	cfg.set_value("shown_tips", tip_key, true)
	cfg.save(p)


static func reset_context_tips() -> void:
	var p := get_context_tips_path()
	var cfg := ConfigFile.new()
	if cfg.load(p) == OK and cfg.has_section("shown_tips"):
		cfg.erase_section("shown_tips")
	cfg.save(p)


func _is_headless() -> bool:
	if tabletop_ref != null and "vfx" in tabletop_ref and tabletop_ref.vfx != null:
		if bool(tabletop_ref.vfx.get("force_simulate_in_headless")):
			return false
	return DisplayServer.get_name() == "headless"


func _get_body_font() -> Font:
	if _body_font_var != null:
		return _body_font_var
	if GameDB != null and GameDB.font_sans != null:
		_body_font_var = FontVariation.new()
		_body_font_var.base_font = GameDB.font_sans
		_body_font_var.spacing_top = 2
		_body_font_var.spacing_bottom = 5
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
		_mask_mat.set_shader_parameter("spot2_pos", Vector2.ZERO)
		_mask_mat.set_shader_parameter("spot2_size", Vector2.ZERO)
		_mask_mat.set_shader_parameter("corner_radius", 14.0)
		_mask_mat.set_shader_parameter("feather", 2.5)
		_mask_mat.set_shader_parameter("dim_color", COL_DIM_NORMAL)
		_mask_rect.material = _mask_mat
		add_child(_mask_rect)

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
		_coach_card.size = Vector2(_cur_card_w, _card_height)
		_coach_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_coach_card.clip_contents = false
		_coach_card.z_index = 4
		_coach_card.draw.connect(_draw_coach_card)
		add_child(_coach_card)

	if _confirm_exit_modal == null:
		_confirm_exit_modal = Control.new()
		_confirm_exit_modal.name = "ConfirmExitModal"
		_confirm_exit_modal.position = Vector2.ZERO
		_confirm_exit_modal.size = Vector2(VIEWPORT_W, VIEWPORT_H)
		_confirm_exit_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_confirm_exit_modal.mouse_filter = Control.MOUSE_FILTER_STOP
		_confirm_exit_modal.z_as_relative = false
		_confirm_exit_modal.z_index = 290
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


# ==================== 启动、关闭与状态同步 ====================

func start_interactive_tutorial(tabletop: Control, _skip_awakening: bool = true) -> void:
	_ensure_child_nodes()
	tabletop_ref = tabletop
	step_num = 1
	step_index = 0
	free_play_mode = false
	_cur_substate_sig = ""
	_modal_hover_key = ""
	_night_hidden = false
	_vignette_busy = false
	_nudge_pulse = 0.0
	_c48_injected = false
	_step9_auto_pass_triggered = false
	_step9_auto_pass_timer = -1.0
	_step11_blue_hint_timer = 0.0
	_grace_fast_guide_pending = false
	_was_grace_extended = false
	_registered_guide_sig = ""
	_secondary_rects.clear()
	_confirm_exit_modal.visible = false

	var is_hl := _is_headless()
	_entry_reveal_timer = 0.0
	_overlay_alpha = 1.0 if is_hl else 0.0
	_input_guard_timer = 0.0 if is_hl else 0.18
	_modal_guard_timer = 0.0
	visible = true
	modulate = Color.WHITE

	_apply_initial_locked_zone_masks()
	if not is_hl and Sfx != null:
		Sfx.set_tutorial_ambience_stage("ward_quiet", 0.85)

	_refresh_step_and_geometry(0.0, true)
	_apply_overlay_alpha()
	_request_all_redraws()


func set_entry_reveal_duration(seconds: float) -> void:
	if _is_headless():
		_entry_reveal_timer = 0.0
		_overlay_alpha = 1.0
		_apply_overlay_alpha()
		return
	_entry_reveal_timer = maxf(0.0, seconds)
	if _entry_reveal_timer > 0.0:
		_overlay_alpha = 0.0
		_apply_overlay_alpha()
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
	var vfx := _get_vfx()
	if vfx != null:
		vfx.set_locked_zone_masks({})
		vfx.set_idle_guide_target("none")
		vfx.clear_midring_electronic_lock()
	if tabletop_ref != null and tabletop_ref.has_method("_sync_tutorial_zone_reveals"):
		tabletop_ref.call("_sync_tutorial_zone_reveals")
	if tabletop_ref != null and "prompt_tray" in tabletop_ref and tabletop_ref.prompt_tray != null:
		tabletop_ref.prompt_tray.tutorial_require_all_candidates = false
		tabletop_ref.prompt_tray.z_index = 135
	if tabletop_ref != null and "hud" in tabletop_ref and tabletop_ref.hud != null:
		if tabletop_ref.hud.has_method("set_sanity_warning_rim"):
			tabletop_ref.hud.call("set_sanity_warning_rim", 0.0)
	if Sfx != null:
		Sfx.set_tutorial_ambience_stage("silent", 0.50)
	visible = false
	free_play_mode = false
	_night_hidden = false
	_vignette_busy = false
	_step9_auto_pass_timer = -1.0
	_registered_guide_sig = ""
	_overlay_alpha = 1.0
	_modal_hover_key = ""


func close_tutorial() -> void:
	if not visible:
		return
	mark_completed()
	close_tutorial_silently()
	finished.emit()


func sync_from_tabletop() -> void:
	if not visible:
		return
	_refresh_step_and_geometry(0.0, _is_headless())
	_request_all_redraws()


func _get_vfx() -> VfxDirector:
	if tabletop_ref != null and "vfx" in tabletop_ref:
		return tabletop_ref.vfx as VfxDirector
	return null


func _get_engine() -> WhiteRoomEngine:
	if tabletop_ref != null and "engine" in tabletop_ref:
		return tabletop_ref.engine as WhiteRoomEngine
	return null


# ==================== 桌面分区磨砂遮罩与动态矩形同步 ====================

func _compute_zone_rect(zone_key: String) -> Rect2:
	if tabletop_ref == null:
		return VfxDirector.DEFAULT_ZONE_RECTS.get(zone_key, Rect2())
	var hud: Control = tabletop_ref.get("hud") as Control
	var top_bar: Control = tabletop_ref.get("top_bar") as Control
	var map_board: Control = tabletop_ref.get("map_board") as Control
	var std_strip: Control = tabletop_ref.get("std_action_strip") as Control
	var blue_strip: Control = tabletop_ref.get("blue_strip") as Control
	var sticky_pod: Control = tabletop_ref.get("sticky_deck_pod") as Control

	match zone_key:
		"map_board":
			if map_board != null:
				return map_board.get_global_rect()
			return Rect2(692.0, 78.0, 896.0, 438.0)
		"day_pod":
			if top_bar != null and top_bar.has_method("get_day_pod_global_rect"):
				return top_bar.call("get_day_pod_global_rect")
			return Rect2(14.0, 9.0, 198.0, 50.0)
		"score_capsule":
			if top_bar != null and top_bar.has_method("get_score_global_rect"):
				return top_bar.call("get_score_global_rect")
			return Rect2(220.0, 9.0, 144.0, 50.0)
		"track_route":
			if top_bar != null and top_bar.has_method("get_track_box_global_rect"):
				return top_bar.call("get_track_box_global_rect", "route")
			return Rect2(376.0, 9.0, 304.0, 50.0)
		"track_authority":
			if top_bar != null and top_bar.has_method("get_track_box_global_rect"):
				return top_bar.call("get_track_box_global_rect", "authority")
			return Rect2(690.0, 9.0, 304.0, 50.0)
		"track_chaos":
			if top_bar != null and top_bar.has_method("get_track_box_global_rect"):
				return top_bar.call("get_track_box_global_rect", "chaos")
			return Rect2(1004.0, 9.0, 304.0, 50.0)
		"top_nav_bar":
			return Rect2(1316.0, 9.0, 506.0, 50.0)
		"vital_exp":
			if hud != null and hud.has_method("get_vital_global_rect"):
				return hud.call("get_vital_global_rect", "expValue")
			return Rect2(32.0, 240.0, 102.0, 70.0)
		"vital_sanity":
			if hud != null and hud.has_method("get_vital_global_rect"):
				return hud.call("get_vital_global_rect", "sanity")
			return Rect2(138.0, 239.0, 208.0, 34.0)
		"vital_bond":
			if hud != null and hud.has_method("get_vital_global_rect"):
				return hud.call("get_vital_global_rect", "bond")
			return Rect2(138.0, 276.0, 208.0, 34.0)
		"res_opp", "res_trust", "res_hazard":
			var rk := zone_key.substr(4)
			if hud != null and hud.has_method("get_res_card_global_rect"):
				var full_r: Rect2 = hud.call("get_res_card_global_rect", rk)
				var vfx_chk := _get_vfx()
				if vfx_chk != null and vfx_chk.is_zone_locked(zone_key):
					return full_r
				return Rect2(full_r.position, Vector2(full_r.size.x, maxf(48.0, full_r.size.y - 31.0)))
			return VfxDirector.DEFAULT_ZONE_RECTS.get(zone_key, Rect2())
		"attr_physique", "attr_compute", "attr_charm", "attr_freedom", "attr_perception", "attr_scheme":
			var ak := zone_key.substr(5)
			if hud != null and hud.has_method("get_attr_box_global_rect"):
				return hud.call("get_attr_box_global_rect", ak)
			return VfxDirector.DEFAULT_ZONE_RECTS.get(zone_key, Rect2())
		"tag_matrix":
			if hud != null and hud.has_method("get_tags_matrix_global_rect"):
				return hud.call("get_tags_matrix_global_rect")
			return Rect2(26.0, 566.0, 324.0, 96.0)
		"personal_cards_bar":
			if hud != null and hud.visible and hud.has_method("get_personal_cards_global_rect"):
				var pcr: Rect2 = hud.call("get_personal_cards_global_rect")
				return pcr if pcr.size.y > 10.0 else Rect2()
			return Rect2()
		"std_action_strip":
			if std_strip != null:
				return std_strip.get_global_rect()
			return Rect2(404.0, 528.0, 1472.0, 50.0)
		"blue_strip":
			if blue_strip != null and blue_strip.visible and blue_strip.size.y > 10.0:
				return blue_strip.get_global_rect()
			return Rect2()
		"deck_discard_pod":
			if sticky_pod != null:
				return Rect2(sticky_pod.global_position + Vector2(10.0, 10.0), Vector2(324.0, 110.0))
			return Rect2(26.0, 886.0, 324.0, 110.0)
		"pass_turn_btn":
			if sticky_pod != null and sticky_pod.has_method("get_pass_button_global_rect"):
				return sticky_pod.call("get_pass_button_global_rect")
			return Rect2(26.0, 1004.0, 324.0, 54.0)
	return VfxDirector.DEFAULT_ZONE_RECTS.get(zone_key, Rect2())


func _apply_initial_locked_zone_masks() -> void:
	var vfx := _get_vfx()
	if vfx == null:
		return
	var masks := {}
	for zk in INITIAL_LOCKED_ZONES:
		masks[zk] = _compute_zone_rect(zk)
	vfx.set_locked_zone_masks(masks)


func _sync_locked_zone_rects() -> void:
	var vfx := _get_vfx()
	if vfx == null:
		return
	for zk in vfx.get_locked_zone_keys():
		vfx.sync_locked_zone_rect(zk, _compute_zone_rect(zk))


# ==================== 退出确认框与输入门控查询接口 ====================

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
		_modal_guard_timer = 0.0 if _is_headless() else 0.15
		if tabletop_ref != null and tabletop_ref.has_method("_clear_hover_card_and_preview"):
			tabletop_ref.call("_clear_hover_card_and_preview")
	else:
		_modal_guard_timer = 0.0
	_sync_layer_visibility()
	_request_all_redraws()


func request_escape_prompt() -> void:
	if not visible:
		return
	Sfx.play_button()
	_set_confirm_modal_open(not _confirm_exit_modal.visible)


func should_block_hand_gate() -> bool:
	if not visible:
		return false
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _step9_auto_pass_timer >= 0.0:
		return true
	if step_num == 11:
		return false
	return not (step_num in [1, 3, 6, 7, 8, 9])


func is_hand_card_allowed(card_id: String) -> bool:
	if not visible:
		return true
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _step9_auto_pass_timer >= 0.0:
		return false
	match step_num:
		1:
			return card_id == "C165"
		3:
			var eng := _get_engine()
			if eng != null:
				var blues: Array = eng.get_player("p1").get("inPlayBlues", [])
				if blues.has("C48"):
					return false
			return card_id == "C48"
		6:
			return card_id == "C108"
		7:
			return card_id == "C61"
		8:
			return card_id == "C11"
		9:
			return card_id == "C77"
		11:
			return true
	return false


func is_payment_adjustment_locked() -> bool:
	return visible and step_num == 7


func get_required_map_node() -> String:
	if visible and _entry_reveal_timer <= 0.0 and step_num == 2:
		return "o_nw"
	return ""


func is_map_node_allowed(node_id: String) -> bool:
	if not visible:
		return true
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _step9_auto_pass_timer >= 0.0:
		return false
	if step_num == 2:
		return node_id == "o_nw"
	if step_num == 11:
		return true
	return false


func is_autonomy_panel_allowed(_panel_id: String) -> bool:
	return not visible


func is_blue_card_allowed(card_id: String) -> bool:
	if not visible:
		return true
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _step9_auto_pass_timer >= 0.0:
		return false
	if step_num == 3:
		return card_id == "C48"
	if step_num == 11 or step_num == 12:
		return true
	return false


func is_pass_turn_allowed() -> bool:
	if not visible:
		return true
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0 or _step9_auto_pass_timer >= 0.0:
		return false
	return step_num == 4 or step_num == 11 or step_num == 12


func is_standard_action_allowed(_action_key: String) -> bool:
	if not visible:
		return true
	if is_confirm_modal_open() or _night_hidden or _entry_reveal_timer > 0.0:
		return false
	return step_num == 11


func is_undo_allowed() -> bool:
	if not visible:
		return true
	return step_num >= 11


func should_lock_first_screen_scroll() -> bool:
	return visible


func should_require_all_morning_candidates() -> bool:
	if not visible:
		return false
	var eng := _get_engine()
	if eng != null and int(eng.state.get("day", 1)) >= 4:
		return false
	return step_num == 5 or step_num == 10


func is_in_transition_or_dwell() -> bool:
	return _entry_reveal_timer > 0.001 or _vignette_busy or _step9_auto_pass_timer >= 0.0 or _overlay_alpha < 0.99


func is_input_guarded() -> bool:
	return _input_guard_timer > 0.001 or _modal_guard_timer > 0.001


func get_step_number() -> int:
	return step_num


func get_step_body_text() -> String:
	return _cur_body


func get_coach_card_global_rect() -> Rect2:
	return Rect2(_cur_card_pos, Vector2(_cur_card_w, _card_height))


func get_current_spot_global_rect() -> Rect2:
	return _cur_spot_rect


func get_target_spot_global_rect() -> Rect2:
	return _target_spot_rect


func get_confirm_keep_global_center() -> Vector2:
	_compute_modal_rects()
	return _modal_keep_rect.get_center()


func get_confirm_quit_global_center() -> Vector2:
	_compute_modal_rects()
	return _modal_quit_rect.get_center()


func snap_visuals_immediate() -> void:
	_entry_reveal_timer = 0.0
	_overlay_alpha = 1.0
	_input_guard_timer = 0.0
	_modal_guard_timer = 0.0
	_vignette_busy = false
	_refresh_step_and_geometry(0.0, true)
	_apply_overlay_alpha()
	_request_all_redraws()


# ==================== 温和拦截反馈与步内特殊演出联动 ====================

func on_non_target_clicked(kind: String = "", target_id: String = "", click_pos: Vector2 = Vector2.ZERO) -> void:
	if not visible:
		return
	_nudge_pulse = 1.0
	var vfx := _get_vfx()
	if step_num == 8 and kind == "map_node" and target_id == "m_nw":
		if Sfx != null:
			Sfx.play_red_lock_static_zap()
		if vfx != null and click_pos != Vector2.ZERO:
			vfx.spawn_ripple(click_pos, Color("#EF4444", 0.55), 42.0, 0.25, 2.0)
	elif vfx != null and click_pos != Vector2.ZERO:
		vfx.spawn_ripple(click_pos, Color("#94A3B8", 0.36), 38.0, 0.25, 1.8)

	if tabletop_ref != null and "blue_strip" in tabletop_ref and tabletop_ref.blue_strip != null:
		if step_num == 3:
			var eng := _get_engine()
			if eng != null and (eng.get_player("p1").get("inPlayBlues", []) as Array).has("C48"):
				tabletop_ref.blue_strip.pulse_card_trigger("C48")
	_request_all_redraws()


func notify_tutorial_card_played(card_id: String) -> void:
	if not visible:
		return
	var vfx := _get_vfx()
	if vfx == null or tabletop_ref == null:
		return
	var hud: Control = tabletop_ref.get("hud") as Control
	var top_bar: Control = tabletop_ref.get("top_bar") as Control

	if card_id == "C165" and step_num == 1:
		var av_r: Rect2 = (hud.call("get_avatar_global_rect") as Rect2) if (hud != null and hud.has_method("get_avatar_global_rect")) else Rect2(28.0, 86.0, 62.0, 62.0)
		var cl_p: Vector2 = (hud.call("get_res_slot_global_pos", "clue") as Vector2) if (hud != null and hud.has_method("get_res_slot_global_pos")) else Vector2(187.5, 489.0)
		vfx.play_tutorial_ward_vignette(1, {"phase": "passive_clue", "avatar_rect": av_r, "clue_slot_pos": cl_p})

	elif card_id == "C108" and step_num == 6:
		var perc_r := _compute_zone_rect("attr_perception")
		var av_r6: Rect2 = (hud.call("get_avatar_global_rect") as Rect2) if (hud != null and hud.has_method("get_avatar_global_rect")) else Rect2(28.0, 86.0, 62.0, 62.0)
		var cl_p6: Vector2 = (hud.call("get_res_slot_global_pos", "clue") as Vector2) if (hud != null and hud.has_method("get_res_slot_global_pos")) else Vector2(187.5, 489.0)
		vfx.play_tutorial_ward_vignette(6, {"phase": "ghost_preview", "attr_box_rect": perc_r})
		vfx.play_tutorial_ward_vignette(6, {"phase": "passive_clue", "avatar_rect": av_r6, "clue_slot_pos": cl_p6})

	elif card_id == "C11" and step_num == 8:
		var auth_origin: Vector2 = (top_bar.call("get_track_global_pos", "authority") as Vector2) if (top_bar != null and top_bar.has_method("get_track_global_pos")) else Vector2(770.0, 44.0)
		if hud != null and hud.has_method("set_sanity_warning_rim"):
			hud.call("set_sanity_warning_rim", 0.0)
		vfx.play_tutorial_ward_vignette(8, {"phase": "shatter", "auth_origin_pos": auth_origin, "beam_delay_sec": 0.24})

	elif card_id == "C77" and step_num == 9:
		var san_r := _compute_zone_rect("vital_sanity")
		vfx.play_tutorial_ward_vignette(9, {"phase": "sanity_peel", "sanity_rect": san_r, "fill_ratio": 0.54})


func _input(event: InputEvent) -> void:
	if not visible or is_confirm_modal_open() or _night_hidden:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var top_bar: Control = tabletop_ref.get("top_bar") as Control if tabletop_ref != null else null
			if top_bar != null and top_bar.get("_menu_open"):
				return
			if tabletop_ref != null:
				var prompt_tray: Control = tabletop_ref.get("prompt_tray") as Control
				if prompt_tray != null and prompt_tray.visible and prompt_tray.has_method("get_panel_global_rect"):
					if (prompt_tray.call("get_panel_global_rect") as Rect2).has_point(mb.global_position):
						return
				var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
				if payment_bar != null and payment_bar.visible and payment_bar.has_method("get_bar_global_rect"):
					if (payment_bar.call("get_bar_global_rect") as Rect2).has_point(mb.global_position):
						return
			var vfx := _get_vfx()
			if vfx != null:
				for zk in vfx.get_locked_zone_keys():
					if zk == "map_board" or zk == "std_action_strip" or zk == "blue_strip":
						continue
					var zr := _compute_zone_rect(zk)
					if zr.size.x > 2.0 and zr.size.y > 2.0 and zr.has_point(mb.global_position):
						on_non_target_clicked("locked_zone", zk, mb.global_position)
						get_viewport().set_input_as_handled()
						return


# ==================== 逐帧状态推进与步骤进入演出 ====================

func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	_modal_guard_timer = maxf(0.0, _modal_guard_timer - delta)
	_input_guard_timer = maxf(0.0, _input_guard_timer - delta)
	if _nudge_pulse > 0.0:
		_nudge_pulse = maxf(0.0, _nudge_pulse - delta * 3.2)
	if _step11_blue_hint_timer > 0.0:
		_step11_blue_hint_timer = maxf(0.0, _step11_blue_hint_timer - delta)

	if _step9_auto_pass_timer >= 0.0:
		_step9_auto_pass_timer -= delta
		if _step9_auto_pass_timer <= 0.0:
			_step9_auto_pass_timer = -1.0
			if tabletop_ref != null and tabletop_ref.has_method("_tutorial_auto_pass_turn"):
				tabletop_ref.call("_tutorial_auto_pass_turn")

	_sync_locked_zone_rects()
	_refresh_step_and_geometry(delta, _is_headless())
	_request_all_redraws()


func _sync_layer_visibility() -> void:
	var modal_open := is_confirm_modal_open()
	if _mask_rect != null:
		_mask_rect.visible = (not _night_hidden) and (not free_play_mode)
	if _frame_canvas != null:
		_frame_canvas.visible = (not _night_hidden) and (not modal_open)
	if _coach_card != null:
		_coach_card.visible = (not _night_hidden) and (not modal_open)


func _apply_overlay_alpha() -> void:
	var eff_a := clampf(_overlay_alpha, 0.0, 1.0)
	if _frame_canvas != null:
		_frame_canvas.modulate = Color(1.0, 1.0, 1.0, eff_a)
	if _coach_card != null:
		_coach_card.modulate = Color(1.0, 1.0, 1.0, eff_a)
	if _mask_mat != null:
		var dc := _cur_dim_color
		dc.a *= eff_a
		_mask_mat.set_shader_parameter("dim_color", dc)


func _request_all_redraws() -> void:
	if _frame_canvas != null and _frame_canvas.visible:
		_frame_canvas.queue_redraw()
	if _coach_card != null and _coach_card.visible:
		_coach_card.queue_redraw()
	if _confirm_exit_modal != null and _confirm_exit_modal.visible:
		_confirm_exit_modal.queue_redraw()


func _evaluate_target_step() -> int:
	var eng := _get_engine()
	if eng == null:
		return step_num
	var s: Dictionary = eng.state
	var p1: Dictionary = eng.get_player("p1")
	if p1.is_empty():
		return step_num
	var ph := eng.get_phase()
	var day := int(s.get("day", 1))
	var greens: Array = p1.get("inPlayGreens", [])
	var blues: Array = p1.get("inPlayBlues", [])
	var act_blues: Array = p1.get("activatedBluesToday", [])
	var settled: Array = p1.get("settledEvents", [])
	var map_owners: Dictionary = s.get("mapNodeOwners", {})
	var tracks: Dictionary = s.get("tracks", {})

	var cur := step_num
	var guard := 0
	while guard < 16:
		guard += 1
		var next_s := cur
		match cur:
			1:
				if greens.has("C165"):
					next_s = 2
			2:
				if String(map_owners.get("o_nw", "")) == "p1":
					next_s = 3
			3:
				if blues.has("C48") and act_blues.has("C48"):
					next_s = 4
			4:
				if day >= 2 and (ph == "morning_buy" or ph == "day_action"):
					next_s = 5
			5:
				if day >= 2 and ph == "day_action":
					next_s = 6
			6:
				if greens.has("C108"):
					next_s = 7
			7:
				if greens.has("C61"):
					next_s = 8
			8:
				if greens.has("C11") and int(tracks.get("authority", 0)) >= 1:
					next_s = 9
			9:
				if day >= 3 and (ph == "morning_buy" or ph == "day_action"):
					next_s = 10
			10:
				if day >= 3 and ph == "day_action":
					next_s = 11
			11:
				if (
					ph == "day_action"
					and eng.get_pending_prompt() == null
					and int(tracks.get("route", 0)) >= eng.get_route_max()
					and int(tracks.get("authority", 0)) >= eng.get_authority_max()
					and int(tracks.get("chaos", 0)) >= eng.get_chaos_max()
				):
					next_s = 12
		if next_s == cur:
			break
		cur = next_s
	return cur


func _enter_step(new_step: int, instant: bool) -> void:
	step_num = clampi(new_step, 1, TOTAL_STEPS)
	step_index = step_num - 1
	free_play_mode = (step_num == 11)
	_cur_substate_sig = ""
	_registered_guide_sig = ""

	var vfx := _get_vfx()
	var eng := _get_engine()
	var is_hl := instant or _is_headless()

	match step_num:
		2:
			if vfx != null:
				vfx.play_tutorial_ward_vignette(2, {"map_rect": _compute_zone_rect("map_board"), "unlock_route_track": true})
				vfx.play_zone_scan_unlock(["day_pod", "vital_exp"], 0.08)
			if tabletop_ref != null and tabletop_ref.has_method("_sync_board_and_hud_only"):
				tabletop_ref.call("_sync_board_and_hud_only", false)
		3:
			var inject_cb := func() -> void:
				if _c48_injected or eng == null:
					return
				var p1_now := eng.get_player("p1")
				if not (p1_now.get("hand", []) as Array).has("C48") and not (p1_now.get("inPlayBlues", []) as Array).has("C48"):
					eng.inject_tutorial_step_card("C48", "p1")
				_c48_injected = true
				if tabletop_ref != null and tabletop_ref.has_method("_sync_all_views"):
					tabletop_ref.call("_sync_all_views", false)
			if is_hl or vfx == null:
				inject_cb.call()
				if vfx != null:
					vfx.play_zone_scan_unlock(["blue_strip", "res_opp", "vital_bond"], 0.0)
			else:
				_vignette_busy = true
				var hand_dest := Vector2(960.0, 820.0)
				vfx.play_tutorial_ward_vignette(3, {
					"card_def": GameDB.cards_by_id.get("C48", {}),
					"card_dest_pos": hand_dest,
					"on_inject_card": inject_cb
				}, func() -> void:
					_vignette_busy = false
				)
		4:
			if vfx != null:
				vfx.play_tutorial_ward_vignette(4, {
					"phase": "enter",
					"unlock_zones": ["attr_physique", "attr_compute", "attr_freedom", "attr_perception", "pass_turn_btn"]
				})
		5:
			if tabletop_ref != null and "prompt_tray" in tabletop_ref and tabletop_ref.prompt_tray != null:
				tabletop_ref.prompt_tray.tutorial_require_all_candidates = true
				tabletop_ref.prompt_tray.z_index = 242
				if vfx != null and not is_hl:
					_vignette_busy = true
					var c_nodes: Array = tabletop_ref.prompt_tray.call("get_candidate_card_nodes")
					vfx.play_tutorial_ward_vignette(5, {"card_nodes": c_nodes}, func() -> void:
						_vignette_busy = false
					)
		6:
			if tabletop_ref != null and "prompt_tray" in tabletop_ref and tabletop_ref.prompt_tray != null:
				tabletop_ref.prompt_tray.tutorial_require_all_candidates = false
				tabletop_ref.prompt_tray.z_index = 135
			if vfx != null:
				vfx.clear_dawn_window_cards_flip()
				if not is_hl:
					vfx.play_tutorial_ward_vignette(6, {"phase": "enter"})
		8:
			var hud_ctrl: Control = tabletop_ref.get("hud") as Control if tabletop_ref != null else null
			var map_ctrl: Control = tabletop_ref.get("map_board") as Control if tabletop_ref != null else null
			if hud_ctrl != null and hud_ctrl.has_method("set_sanity_warning_rim"):
				hud_ctrl.call("set_sanity_warning_rim", 1.0)
			if vfx != null:
				if is_hl:
					vfx.play_zone_scan_unlock(["track_authority", "vital_sanity"], 0.0)
				else:
					vfx.play_tutorial_ward_vignette(8, {
						"phase": "enter",
						"unlock_zones": ["track_authority", "vital_sanity"],
						"map_board": map_ctrl,
						"sanity_rect": _compute_zone_rect("vital_sanity")
					})
		9:
			if vfx != null:
				if is_hl:
					vfx.play_zone_scan_unlock(["track_chaos", "personal_cards_bar"], 0.0)
				else:
					vfx.play_tutorial_ward_vignette(9, {
						"phase": "enter",
						"unlock_zones": ["track_chaos", "personal_cards_bar"]
					})
		10:
			if tabletop_ref != null and "prompt_tray" in tabletop_ref and tabletop_ref.prompt_tray != null:
				tabletop_ref.prompt_tray.tutorial_require_all_candidates = true
				tabletop_ref.prompt_tray.z_index = 242
			if vfx != null:
				if is_hl:
					vfx.play_zone_scan_unlock(["tag_matrix"], 0.0)
				else:
					_vignette_busy = true
					var c_nodes10: Array = []
					if tabletop_ref != null and "prompt_tray" in tabletop_ref and tabletop_ref.prompt_tray != null:
						c_nodes10 = tabletop_ref.prompt_tray.call("get_candidate_card_nodes")
					vfx.play_tutorial_ward_vignette(10, {
						"card_nodes": c_nodes10,
						"eligible_card_indices": [0, 1, 3]
					}, func() -> void:
						_vignette_busy = false
					)
		11:
			if tabletop_ref != null and "prompt_tray" in tabletop_ref and tabletop_ref.prompt_tray != null:
				tabletop_ref.prompt_tray.tutorial_require_all_candidates = false
				tabletop_ref.prompt_tray.z_index = 135
			_step11_blue_hint_timer = 1.80
			if vfx != null:
				vfx.clear_dawn_window_cards_flip()
				if is_hl:
					vfx.set_locked_zone_masks({})
				else:
					vfx.play_tutorial_ward_vignette(11, {})
		12:
			free_play_mode = false
			if vfx != null:
				vfx.set_locked_zone_masks({})

	_sync_layer_visibility()


func _refresh_step_and_geometry(delta: float, instant: bool) -> void:
	if tabletop_ref == null:
		return
	var eng := _get_engine()
	if eng == null:
		return

	var night_now := bool(tabletop_ref.get("_night_animating"))
	if night_now != _night_hidden:
		_night_hidden = night_now
		_sync_layer_visibility()
		if _night_hidden:
			var vfx_n := _get_vfx()
			if vfx_n != null:
				vfx_n.set_idle_guide_target("none")
			_registered_guide_sig = ""
			return
	if _night_hidden:
		return

	if eng.get_phase() == "game_over":
		mark_completed()
		close_tutorial_silently()
		finished.emit()
		return

	# Step 9 红牌 C77 结算后停顿 0.9s 自动入夜进入第 2 夜
	if step_num == 9 and not _step9_auto_pass_triggered:
		var p1_s9 := eng.get_player("p1")
		if (p1_s9.get("settledEvents", []) as Array).has("C77") and eng.get_phase() == "day_action":
			_step9_auto_pass_triggered = true
			if instant or _is_headless():
				if tabletop_ref.has_method("_tutorial_auto_pass_turn"):
					tabletop_ref.call("_tutorial_auto_pass_turn")
			else:
				_step9_auto_pass_timer = 0.90

	var target_step := _evaluate_target_step()
	if target_step > step_num:
		for s_it in range(step_num + 1, target_step + 1):
			_enter_step(s_it, instant)

	# 检测第 3 天未满轨顺延至第 4 天
	var grace_now := bool(eng.state.get("tutorialGraceExtended", false)) or int(eng.state.get("day", 1)) >= 4
	if grace_now and not _was_grace_extended:
		_was_grace_extended = true
		_grace_fast_guide_pending = true
	if step_num == 11 and tabletop_ref.prompt_tray != null:
		tabletop_ref.prompt_tray.tutorial_require_all_candidates = false
		tabletop_ref.prompt_tray.z_index = 135

	if _entry_reveal_timer > 0.0:
		_entry_reveal_timer = maxf(0.0, _entry_reveal_timer - delta)
		if _entry_reveal_timer <= 0.0:
			_overlay_alpha = 1.0 if instant else 0.02
	elif _overlay_alpha < 1.0:
		_overlay_alpha = 1.0 if instant else minf(1.0, _overlay_alpha + delta * 5.2)

	var desc := _describe_current_step()
	var next_body := String(desc["body"])
	var next_w := float(desc["card_w"])
	var next_sig := "%d|%s|%s" % [step_num, String(desc["sub"]), next_body]
	if next_sig != _cur_substate_sig or absf(next_w - _cur_card_w) > 0.5:
		_cur_substate_sig = next_sig
		_cur_body = next_body
		_cur_card_w = next_w
		_rebuild_coach_layout()

	_target_spot_rect = desc["spot_rect"] as Rect2
	_target_spot2_rect = desc.get("spot2_rect", Rect2()) as Rect2
	_secondary_rects.clear()
	for sr in desc.get("secondary_rects", []):
		if typeof(sr) == TYPE_DICTIONARY:
			_secondary_rects.append(sr as Dictionary)
	_cur_dim_color = desc["dim_color"] as Color
	_target_card_pos = _solve_safe_card_pos(desc["preferred_pos"] as Vector2, _target_spot_rect)

	if instant:
		_cur_spot_rect = _target_spot_rect
		_cur_spot2_rect = _target_spot2_rect
		_cur_card_pos = _target_card_pos
	else:
		var k := minf(1.0, delta * 18.0)
		_cur_spot_rect = Rect2(
			_cur_spot_rect.position.lerp(_target_spot_rect.position, k),
			_cur_spot_rect.size.lerp(_target_spot_rect.size, k)
		)
		if _target_spot2_rect.size.x > 2.0 and _cur_spot2_rect.size.x > 2.0:
			_cur_spot2_rect = Rect2(
				_cur_spot2_rect.position.lerp(_target_spot2_rect.position, k),
				_cur_spot2_rect.size.lerp(_target_spot2_rect.size, k)
			)
		else:
			_cur_spot2_rect = _target_spot2_rect
		_cur_card_pos = _cur_card_pos.lerp(_target_card_pos, minf(1.0, delta * 15.0))

	if _coach_card != null:
		_coach_card.position = _cur_card_pos
		_coach_card.size = Vector2(_cur_card_w, _card_height)

	if _mask_mat != null and not free_play_mode:
		_mask_mat.set_shader_parameter("spot_pos", _cur_spot_rect.position)
		_mask_mat.set_shader_parameter("spot_size", _cur_spot_rect.size)
		_mask_mat.set_shader_parameter("spot2_pos", _cur_spot2_rect.position)
		_mask_mat.set_shader_parameter("spot2_size", _cur_spot2_rect.size)

	_apply_overlay_alpha()
	_sync_idle_guide_target(desc)


# ==================== 十二步定稿文案、聚光灯与无字光迹目标 ====================

func _expand_rect(r: Rect2, pad: float) -> Rect2:
	return Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))


func _hand_card_substate(card_id: String) -> Dictionary:
	var hand_fan: Control = tabletop_ref.get("hand_fan") as Control
	var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
	var sel_id := String(tabletop_ref.get("selected_hand_card_id"))
	var dragging := false
	if hand_fan != null and "_is_dragging" in hand_fan:
		dragging = bool(hand_fan.get("_is_dragging"))
	elif hand_fan != null and "_dragging" in hand_fan:
		dragging = bool(hand_fan.get("_dragging"))

	var card_r := Rect2(404.0, 636.0, 188.0, 268.0)
	if hand_fan != null and hand_fan.has_method("get_card_spotlight_global_rect"):
		var cr: Rect2 = hand_fan.call("get_card_spotlight_global_rect", card_id)
		if cr.size.x > 10.0:
			card_r = cr

	if sel_id == card_id and payment_bar != null and payment_bar.visible:
		var confirm_r: Rect2 = payment_bar.call("get_confirm_button_global_rect")
		return {
			"sub": "B",
			"spot_rect": _expand_rect(confirm_r, 8.0),
			"spot2_rect": _expand_rect(card_r, 8.0),
			"selected_card_rect": _expand_rect(card_r, 6.0),
			"dim_color": COL_DIM_LIGHT,
			"guide_kind": "point_pulse",
			"guide_rect": confirm_r,
			"guide_to": confirm_r.get_center()
		}

	var spot_r := Rect2(404.0, 480.0, 1472.0, 580.0) if dragging else _expand_rect(card_r, 14.0)
	return {
		"sub": "A_drag" if dragging else "A",
		"spot_rect": spot_r,
		"spot2_rect": Rect2(),
		"guide_kind": "none" if dragging else "card_drag",
		"guide_rect": card_r,
		"guide_to": Vector2(1148.0, 468.0)
	}


func _apply_hand_substate(out: Dictionary, h_info: Dictionary) -> void:
	out["sub"] = h_info["sub"]
	out["spot_rect"] = h_info["spot_rect"]
	out["spot2_rect"] = h_info.get("spot2_rect", Rect2())
	out["guide_kind"] = h_info["guide_kind"]
	out["guide_rect"] = h_info["guide_rect"]
	out["guide_to"] = h_info["guide_to"]
	if h_info.has("dim_color"):
		out["dim_color"] = h_info["dim_color"]
	if h_info.has("selected_card_rect"):
		var sec_arr: Array = out.get("secondary_rects", [])
		sec_arr.append({"rect": h_info["selected_card_rect"], "color": Color("#34D399", 0.92)})
		out["secondary_rects"] = sec_arr


func _collect_visible_hand_card_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if tabletop_ref == null:
		return rects
	var eng := _get_engine()
	var hand_fan: Control = tabletop_ref.get("hand_fan") as Control
	if eng == null or hand_fan == null or not hand_fan.visible:
		return rects
	var hand_ids: Array = eng.get_player("p1").get("hand", [])
	for raw_cid in hand_ids:
		var cid := String(raw_cid)
		if hand_fan.has_method("get_card_spotlight_global_rect"):
			var cr: Rect2 = hand_fan.call("get_card_spotlight_global_rect", cid)
			if cr.size.x > 10.0 and cr.size.y > 10.0:
				rects.append(cr)
	return rects


func _compute_hand_dock_pos(card_w: float) -> Vector2:
	var vfx := _get_vfx()
	var map_hidden := (vfx != null and vfx.is_zone_locked("map_board"))
	if step_num == 1 or map_hidden:
		return Vector2(420.0, 380.0)
	var h_rects := _collect_visible_hand_card_rects()
	if not h_rects.is_empty():
		var max_right := 404.0
		var min_top := 1080.0
		for hr in h_rects:
			max_right = maxf(max_right, hr.end.x)
			min_top = minf(min_top, hr.position.y)
		if max_right + 36.0 + card_w <= VIEWPORT_W - 20.0:
			return Vector2(
				maxf(636.0, max_right + 36.0),
				clampf(min_top + 6.0, 636.0, VIEWPORT_H - _card_height - 20.0)
			)
	return Vector2(1284.0, 764.0)


func _describe_current_step() -> Dictionary:
	var eng := _get_engine()
	var prompt_tray: Control = tabletop_ref.get("prompt_tray") as Control
	var blue_strip: Control = tabletop_ref.get("blue_strip") as Control
	var map_board: Control = tabletop_ref.get("map_board") as Control
	var sticky_pod: Control = tabletop_ref.get("sticky_deck_pod") as Control
	var hud: Control = tabletop_ref.get("hud") as Control
	var hand_fan: Control = tabletop_ref.get("hand_fan") as Control

	var out := {
		"sub": "A",
		"body": "",
		"card_w": CARD_W_DEFAULT,
		"preferred_pos": Vector2(420.0, 380.0),
		"spot_rect": Rect2(404.0, 580.0, 220.0, 290.0),
		"spot2_rect": Rect2(),
		"secondary_rects": [],
		"dim_color": COL_DIM_NORMAL,
		"guide_kind": "none",
		"guide_rect": Rect2(),
		"guide_to": Vector2(1148.0, 468.0)
	}

	match step_num:
		1:
			out["body"] = "你在纯白的病房里醒来，手里的牌就是你能动用的办法。\n把它打出去试试。"
			out["preferred_pos"] = Vector2(420.0, 380.0)
			_apply_hand_substate(out, _hand_card_substate("C165"))

		2:
			out["body"] = "线索攒够 4 点，旁边的房间就会亮起来。\n点开它，看看外面有什么。"
			out["preferred_pos"] = Vector2(740.0, 642.0)
			var npos := map_board.call("get_node_global_pos", "o_nw") as Vector2 if map_board != null else Vector2(968.0, 174.0)
			var nrect := Rect2(npos - Vector2(46.0, 46.0), Vector2(92.0, 92.0))
			out["spot_rect"] = nrect
			out["guide_kind"] = "point_pulse"
			out["guide_rect"] = nrect
			out["guide_to"] = npos

		3:
			out["body"] = "墙那头是妹妹小伊，她在敲墙。\n蓝牌会一直留在桌上，每天都能用一次。"
			var p1_s3 := eng.get_player("p1") if eng != null else {}
			var in_blues3: Array = p1_s3.get("inPlayBlues", [])
			if in_blues3.has("C48"):
				var br := Rect2(404.0, 586.0, 172.0, 108.0)
				if blue_strip != null and blue_strip.has_method("get_blue_card_global_rect"):
					br = blue_strip.call("get_blue_card_global_rect", "C48")
				out["preferred_pos"] = Vector2(624.0, 550.0)
				out["sub"] = "C"
				out["spot_rect"] = _expand_rect(br, 10.0)
				out["guide_kind"] = "point_pulse"
				out["guide_rect"] = br
				out["guide_to"] = br.get_center()
			else:
				out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_DEFAULT)
				_apply_hand_substate(out, _hand_card_substate("C48"))

		4:
			out["body"] = "白天能做的事做完了，点这里睡一觉。\n留意左边那几个深色格子。"
			out["preferred_pos"] = Vector2(420.0, 820.0)
			var pr4 := sticky_pod.call("get_pass_button_global_rect") as Rect2 if sticky_pod != null else Rect2(26.0, 1004.0, 324.0, 54.0)
			out["spot_rect"] = _expand_rect(pr4, 10.0)
			var sec4: Array = []
			for ak4: String in ["attr_compute", "attr_perception", "attr_freedom"]:
				sec4.append({"rect": _compute_zone_rect(ak4), "color": Color("#38BDF8", 0.75)})
			out["secondary_rects"] = sec4
			out["guide_kind"] = "point_pulse"
			out["guide_rect"] = pr4
			out["guide_to"] = pr4.get_center()

		5, 10:
			if step_num == 5:
				out["body"] = "每天早上会冒出几个新念头。\n每张花 3 体力就能留下来。"
			else:
				out["body"] = "你已经在桌上攒下了 3 枚真相标志。\n这几张以前打不出来的牌，现在可以打了。"
				out["dim_color"] = COL_DIM_LIGHT
				out["secondary_rects"] = [{"rect": _compute_zone_rect("tag_matrix"), "color": Color("#38BDF8", 0.88)}]
			out["preferred_pos"] = Vector2(910.0, 736.0)
			var tray_r := Rect2(510.0, 226.0, 1260.0, 486.0)
			var sel_cnt := 0
			if prompt_tray != null and prompt_tray.visible:
				tray_r = prompt_tray.call("get_panel_global_rect")
				sel_cnt = int(prompt_tray.call("get_selected_card_count"))
			if sel_cnt >= 4 and prompt_tray != null:
				var sub_r: Rect2 = prompt_tray.call("get_submit_button_global_rect")
				out["sub"] = "B"
				out["spot_rect"] = _expand_rect(tray_r, 6.0)
				out["secondary_rects"].append({"rect": _expand_rect(sub_r, 6.0), "color": Color("#34D399", 0.95)})
				out["guide_kind"] = "point_pulse"
				out["guide_rect"] = sub_r
				out["guide_to"] = sub_r.get_center()
			else:
				out["sub"] = "A_%d" % sel_cnt
				out["spot_rect"] = _expand_rect(tray_r, 6.0)
				var first_unsel := _find_first_unselected_morning_card_rect()
				out["guide_kind"] = "point_pulse"
				out["guide_rect"] = first_unsel
				out["guide_to"] = first_unsel.get_center()

		6:
			out["body"] = "这张牌不会马上给你资源。\n但从今晚开始，你每晚都能多拿线索。"
			out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_DEFAULT)
			_apply_hand_substate(out, _hand_card_substate("C108"))

		7:
			out["body"] = "牌上带紫色八边形的，可以用异能付钱。\n1 点异能顶 2 点体力。"
			out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_DEFAULT)
			if hud != null and hud.has_method("get_res_card_global_rect"):
				out["secondary_rects"] = [{"rect": hud.call("get_res_card_global_rect", "psy"), "color": Color("#A855F7", 0.88)}]
			_apply_hand_substate(out, _hand_card_substate("C61"))

		8:
			out["body"] = "地图中间那圈房间上了锁，硬闯会伤理智。\n穿上白大褂，混进去。"
			out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_DEFAULT)
			_apply_hand_substate(out, _hand_card_substate("C11"))

		9:
			out["body"] = "查房的人快到了，制造一点动静把他们引开。\n红牌只能用一次，用完会收进左边。"
			out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_DEFAULT)
			_apply_hand_substate(out, _hand_card_substate("C77"))
			if _step9_auto_pass_triggered:
				out["guide_kind"] = "none"

		11:
			out["card_w"] = CARD_W_STEP11
			out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_STEP11)
			var is_ext := eng != null and (bool(eng.state.get("tutorialGraceExtended", false)) or int(eng.state.get("day", 1)) >= 4)
			if is_ext:
				out["body"] = "新的一天开始了，夜里恢复的体力和线索已经到账。\n跟着桌面上的白色光迹，把剩下的进度推满吧。"
			else:
				out["body"] = "先把两张蓝牌放上桌，它们会帮你省钱、帮你摸牌。\n今晚之前，把三条进度全部推满。"
			out["spot_rect"] = Rect2()
			if _step11_blue_hint_timer > 0.0 and hand_fan != null:
				var sec11: Array = []
				for bcid: String in ["C40", "C216"]:
					var br11: Rect2 = hand_fan.call("get_card_spotlight_global_rect", bcid)
					if br11.size.x > 10.0:
						sec11.append({"rect": _expand_rect(br11, 6.0), "color": Color("#38BDF8", 0.82)})
				out["secondary_rects"] = sec11
			var best := evaluate_tutorial_best_next_move()
			out["sub"] = "free_" + String(best.get("sig", "none"))
			out["guide_kind"] = String(best.get("guide_kind", "none"))
			out["guide_rect"] = best.get("from_rect", Rect2()) as Rect2
			out["guide_to"] = best.get("to_pos", Vector2(1148.0, 468.0)) as Vector2

		12:
			out["body"] = "你靠自己运转起来的这套牌，冲开了白屋的门。\n接下来，去打第一场正式的逃脱吧。"
			out["preferred_pos"] = _compute_hand_dock_pos(CARD_W_DEFAULT)
			var pr12 := sticky_pod.call("get_pass_button_global_rect") as Rect2 if sticky_pod != null else Rect2(26.0, 1004.0, 324.0, 54.0)
			out["spot_rect"] = _expand_rect(pr12, 10.0)
			out["guide_kind"] = "point_pulse"
			out["guide_rect"] = pr12
			out["guide_to"] = pr12.get_center()

	return out


func _find_first_unselected_morning_card_rect() -> Rect2:
	var eng := _get_engine()
	var prompt_tray: Control = tabletop_ref.get("prompt_tray") as Control
	if eng == null or prompt_tray == null:
		return Rect2(600.0, 340.0, 188.0, 268.0)
	var cands: Array = eng.get_player("p1").get("morningCandidates", [])
	var sel_ids: Array = prompt_tray.get("selected_ids") if "selected_ids" in prompt_tray else []
	for raw_cid in cands:
		var cid := String(raw_cid)
		if not sel_ids.has(cid):
			var cpos: Vector2 = prompt_tray.call("get_card_global_center", cid)
			return Rect2(cpos - Vector2(94.0, 134.0), Vector2(188.0, 268.0))
	return prompt_tray.call("get_submit_button_global_rect")


func _sync_idle_guide_target(desc: Dictionary) -> void:
	var vfx := _get_vfx()
	if vfx == null:
		return
	if _vignette_busy or _night_hidden or is_confirm_modal_open() or _step9_auto_pass_timer >= 0.0:
		if _registered_guide_sig != "none":
			vfx.set_idle_guide_target("none")
			_registered_guide_sig = "none"
		return

	var g_kind := String(desc.get("guide_kind", "none"))
	var g_rect: Rect2 = desc.get("guide_rect", Rect2())
	var g_to: Vector2 = desc.get("guide_to", Vector2(1148.0, 468.0))
	var sig := "%d|%s|%.0f,%.0f,%.0f,%.0f|%.0f,%.0f" % [
		step_num,
		g_kind,
		g_rect.position.x,
		g_rect.position.y,
		g_rect.size.x,
		g_rect.size.y,
		g_to.x,
		g_to.y
	]
	if sig != _registered_guide_sig:
		_registered_guide_sig = sig
		var delay_sec := 2.50
		if _grace_fast_guide_pending and g_kind != "none":
			delay_sec = 0.80
			_grace_fast_guide_pending = false
		vfx.set_idle_guide_target(g_kind, g_rect, g_to, delay_sec)


# ==================== 第 11 步与顺延日最优下一手决策器 ====================

func evaluate_tutorial_best_next_move() -> Dictionary:
	var eng := _get_engine()
	if eng == null or tabletop_ref == null:
		return {"guide_kind": "none", "sig": "none"}

	var s: Dictionary = eng.state
	var ph := eng.get_phase()
	var p1 := eng.get_player("p1")
	var hand: Array = p1.get("hand", [])
	var in_blues: Array = p1.get("inPlayBlues", [])
	var res: Dictionary = p1.get("resources", {})
	var stamina := int(res.get("stamina", 0))
	var tracks: Dictionary = s.get("tracks", {})
	var r_cur := int(tracks.get("route", 0))
	var a_cur := int(tracks.get("authority", 0))
	var c_cur := int(tracks.get("chaos", 0))
	var r_max := eng.get_route_max()
	var a_max := eng.get_authority_max()
	var c_max := eng.get_chaos_max()

	var hand_fan: Control = tabletop_ref.get("hand_fan") as Control
	var map_board: Control = tabletop_ref.get("map_board") as Control
	var prompt_tray: Control = tabletop_ref.get("prompt_tray") as Control
	var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
	var std_strip: Control = tabletop_ref.get("std_action_strip") as Control
	var sticky_pod: Control = tabletop_ref.get("sticky_deck_pod") as Control
	var top_bar: Control = tabletop_ref.get("top_bar") as Control

	# 0. 待决选点或已抬牌确认子状态优先收口
	var pr: Variant = eng.get_pending_prompt()
	if pr != null and typeof(pr) == TYPE_DICTIONARY:
		var pr_d := pr as Dictionary
		if String(pr_d.get("kind", "")) == "light_map_node":
			var valid_nodes: Array = pr_d.get("valid_node_ids", [])
			var pick_nid := _pick_preferred_tutorial_node(valid_nodes, a_cur >= eng.get_mid_ring_authority_req())
			if not pick_nid.is_empty() and map_board != null:
				var np: Vector2 = map_board.call("get_node_global_pos", pick_nid)
				return {
					"guide_kind": "point_pulse",
					"action": "prompt_map",
					"target_id": pick_nid,
					"sig": "prompt_map:" + pick_nid,
					"from_rect": Rect2(np - Vector2(36.0, 36.0), Vector2(72.0, 72.0)),
					"to_pos": np
				}

	var pick_mode := String(tabletop_ref.get("_board_pick_mode"))
	if pick_mode == "std_scout":
		var legal_sc := eng.get_legal_map_nodes("p1", false)
		var sc_nid := _pick_preferred_tutorial_node(legal_sc, a_cur >= eng.get_mid_ring_authority_req())
		if not sc_nid.is_empty() and map_board != null:
			var sp: Vector2 = map_board.call("get_node_global_pos", sc_nid)
			return {
				"guide_kind": "point_pulse",
				"action": "std_scout_target",
				"target_id": sc_nid,
				"sig": "std_scout:" + sc_nid,
				"from_rect": Rect2(sp - Vector2(36.0, 36.0), Vector2(72.0, 72.0)),
				"to_pos": sp
			}

	var sel_hand := String(tabletop_ref.get("selected_hand_card_id"))
	if not sel_hand.is_empty() and payment_bar != null and payment_bar.visible:
		var t_mode := String(tabletop_ref.get("selected_card_target_mode"))
		if t_mode != "none" and not t_mode.is_empty():
			var outer_only := (t_mode == "map_outer" or t_mode == "outer_map_node")
			var legal_ct := eng.get_legal_map_nodes("p1", outer_only)
			var ct_nid := _pick_preferred_tutorial_node(legal_ct, a_cur >= eng.get_mid_ring_authority_req())
			if not ct_nid.is_empty() and map_board != null:
				var cp: Vector2 = map_board.call("get_node_global_pos", ct_nid)
				return {
					"guide_kind": "point_pulse",
					"action": "card_map_target",
					"target_id": ct_nid,
					"sig": "card_target:" + ct_nid,
					"from_rect": Rect2(cp - Vector2(36.0, 36.0), Vector2(72.0, 72.0)),
					"to_pos": cp
				}
		var conf_r: Rect2 = payment_bar.call("get_confirm_button_global_rect")
		return {
			"guide_kind": "point_pulse",
			"action": "confirm_play",
			"target_id": sel_hand,
			"sig": "confirm:" + sel_hand,
			"from_rect": conf_r,
			"to_pos": conf_r.get_center()
		}

	# 1. 晨间选牌阶段
	if ph == "morning_buy" and prompt_tray != null:
		var cands: Array = p1.get("morningCandidates", [])
		var sel_ids: Array = prompt_tray.get("selected_ids") if "selected_ids" in prompt_tray else []
		var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
		var rem_sta := stamina - sel_ids.size() * buy_cost
		if rem_sta >= buy_cost:
			var prio_ids := ["C69", "C22", "C40", "C216", "C168", "C43"]
			for pid_c in prio_ids:
				if cands.has(pid_c) and not sel_ids.has(pid_c):
					var p_cpos: Vector2 = prompt_tray.call("get_card_global_center", pid_c)
					return {
						"guide_kind": "point_pulse",
						"action": "toggle_morning_card",
						"target_id": pid_c,
						"sig": "mbuy:" + pid_c,
						"from_rect": Rect2(p_cpos - Vector2(94.0, 134.0), Vector2(188.0, 268.0)),
						"to_pos": p_cpos
					}
			for raw_mc in cands:
				var mcid := String(raw_mc)
				if sel_ids.has(mcid):
					continue
				if _card_helps_missing_tracks(mcid, r_cur < r_max, a_cur < a_max, c_cur < c_max):
					var m_cpos: Vector2 = prompt_tray.call("get_card_global_center", mcid)
					return {
						"guide_kind": "point_pulse",
						"action": "toggle_morning_card",
						"target_id": mcid,
						"sig": "mbuy:" + mcid,
						"from_rect": Rect2(m_cpos - Vector2(94.0, 134.0), Vector2(188.0, 268.0)),
						"to_pos": m_cpos
					}
		var sub_btn: Rect2 = prompt_tray.call("get_submit_button_global_rect")
		return {
			"guide_kind": "point_pulse",
			"action": "submit_morning_buy",
			"target_id": "submit",
			"sig": "mbuy_submit",
			"from_rect": sub_btn,
			"to_pos": sub_btn.get_center()
		}

	if ph != "day_action":
		return {"guide_kind": "none", "sig": "none"}

	# 2. 核心引擎蓝牌未落桌
	for core_b: String in ["C40", "C216"]:
		if not in_blues.has(core_b) and hand.has(core_b) and bool(eng.can_play_card("p1", core_b).get("ok", false)):
			var br := _resolve_hand_card_rect(hand_fan, core_b)
			return {
				"guide_kind": "card_drag",
				"action": "play_card",
				"target_id": core_b,
				"sig": "play:" + core_b,
				"from_rect": br,
				"to_pos": Vector2(1148.0, 468.0)
			}

	# 3. 爆发回体力绿牌未打
	if hand.has("C43") and stamina < 24 and bool(eng.can_play_card("p1", "C43").get("ok", false)):
		var r43 := _resolve_hand_card_rect(hand_fan, "C43")
		return {
			"guide_kind": "card_drag",
			"action": "play_card",
			"target_id": "C43",
			"sig": "play:C43",
			"from_rect": r43,
			"to_pos": Vector2(1148.0, 468.0)
		}

	var std_status := eng.get_standard_actions_status("p1")

	# 4. 路线尚未满 (tracks.route < 3)
	if r_cur < r_max:
		if bool(eng.can_advance_route_with_clues("p1").get("ok", false)):
			var legal_r := eng.get_legal_map_nodes("p1", false)
			var rnid := _pick_preferred_tutorial_node(legal_r, a_cur >= eng.get_mid_ring_authority_req())
			if not rnid.is_empty() and map_board != null:
				var rp: Vector2 = map_board.call("get_node_global_pos", rnid)
				return {
					"guide_kind": "point_pulse",
					"action": "clue_scout",
					"target_id": rnid,
					"sig": "clue_scout:" + rnid,
					"from_rect": Rect2(rp - Vector2(36.0, 36.0), Vector2(72.0, 72.0)),
					"to_pos": rp
				}
		if hand.has("C69") and bool(eng.can_play_card("p1", "C69").get("ok", false)):
			var r69 := _resolve_hand_card_rect(hand_fan, "C69")
			return {
				"guide_kind": "card_drag",
				"action": "play_card",
				"target_id": "C69",
				"sig": "play:C69",
				"from_rect": r69,
				"to_pos": Vector2(1148.0, 468.0)
			}
		for raw_hc in hand:
			var hcid := String(raw_hc)
			var cdef_r: Dictionary = GameDB.cards_by_id.get(hcid, {})
			var imm_r: Dictionary = cdef_r.get("immediateEffect", {}) if typeof(cdef_r.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
			if (bool(imm_r.get("lightMapNode", false)) or int(imm_r.get("advanceRoute", 0)) > 0) and bool(eng.can_play_card("p1", hcid).get("ok", false)):
				var rh := _resolve_hand_card_rect(hand_fan, hcid)
				return {
					"guide_kind": "card_drag",
					"action": "play_card",
					"target_id": hcid,
					"sig": "play:" + hcid,
					"from_rect": rh,
					"to_pos": Vector2(1148.0, 468.0)
				}
		if _is_std_action_ok(std_status, "scout_route") and std_strip != null:
			var sr_btn: Rect2 = std_strip.call("get_action_button_global_rect", "scout_route")
			return {
				"guide_kind": "point_pulse",
				"action": "std_action",
				"target_id": "scout_route",
				"sig": "std:scout_route",
				"from_rect": sr_btn,
				"to_pos": sr_btn.get_center()
			}

	# 5. 权限尚未满 (tracks.authority < 2)
	if a_cur < a_max:
		if hand.has("C168") and bool(eng.can_play_card("p1", "C168").get("ok", false)):
			var r168 := _resolve_hand_card_rect(hand_fan, "C168")
			return {
				"guide_kind": "card_drag",
				"action": "play_card",
				"target_id": "C168",
				"sig": "play:C168",
				"from_rect": r168,
				"to_pos": Vector2(1148.0, 468.0)
			}
		for raw_ha in hand:
			var hacid := String(raw_ha)
			var cdef_a: Dictionary = GameDB.cards_by_id.get(hacid, {})
			var imm_a: Dictionary = cdef_a.get("immediateEffect", {}) if typeof(cdef_a.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
			if int(imm_a.get("advanceAuthority", 0)) > 0 and bool(eng.can_play_card("p1", hacid).get("ok", false)):
				var rha := _resolve_hand_card_rect(hand_fan, hacid)
				return {
					"guide_kind": "card_drag",
					"action": "play_card",
					"target_id": hacid,
					"sig": "play:" + hacid,
					"from_rect": rha,
					"to_pos": Vector2(1148.0, 468.0)
				}
		if _is_std_action_ok(std_status, "cooperate_exp") and std_strip != null:
			var ca_btn: Rect2 = std_strip.call("get_action_button_global_rect", "cooperate_exp")
			return {
				"guide_kind": "point_pulse",
				"action": "std_action",
				"target_id": "cooperate_exp",
				"sig": "std:cooperate_exp",
				"from_rect": ca_btn,
				"to_pos": ca_btn.get_center()
			}

	# 6. 混乱尚未满 (tracks.chaos < 2)
	if c_cur < c_max:
		if hand.has("C22") and bool(eng.can_play_card("p1", "C22").get("ok", false)):
			var r22 := _resolve_hand_card_rect(hand_fan, "C22")
			return {
				"guide_kind": "card_drag",
				"action": "play_card",
				"target_id": "C22",
				"sig": "play:C22",
				"from_rect": r22,
				"to_pos": Vector2(1148.0, 468.0)
			}
		for raw_hc2 in hand:
			var hccid := String(raw_hc2)
			var cdef_c: Dictionary = GameDB.cards_by_id.get(hccid, {})
			var imm_c: Dictionary = cdef_c.get("immediateEffect", {}) if typeof(cdef_c.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
			if int(imm_c.get("advanceChaos", 0)) > 0 and bool(eng.can_play_card("p1", hccid).get("ok", false)):
				var rhc := _resolve_hand_card_rect(hand_fan, hccid)
				return {
					"guide_kind": "card_drag",
					"action": "play_card",
					"target_id": hccid,
					"sig": "play:" + hccid,
					"from_rect": rhc,
					"to_pos": Vector2(1148.0, 468.0)
				}
		if bool(eng.can_advance_chaos_with_hazards("p1").get("ok", false)) and top_bar != null:
			var ch_box: Rect2 = top_bar.call("get_track_box_global_rect", "chaos")
			return {
				"guide_kind": "point_pulse",
				"action": "hazard_chaos",
				"target_id": "chaos",
				"sig": "hazard_chaos",
				"from_rect": ch_box,
				"to_pos": ch_box.get_center()
			}
		if _is_std_action_ok(std_status, "sabotage") and std_strip != null:
			var sb_btn: Rect2 = std_strip.call("get_action_button_global_rect", "sabotage")
			return {
				"guide_kind": "point_pulse",
				"action": "std_action",
				"target_id": "sabotage",
				"sig": "std:sabotage",
				"from_rect": sb_btn,
				"to_pos": sb_btn.get_center()
			}

	# 7. 当日体力与线索均不足以推进剩余缺口 -> 指向左下【结束今日行动】
	var pass_r := sticky_pod.call("get_pass_button_global_rect") as Rect2 if sticky_pod != null else Rect2(26.0, 1004.0, 324.0, 54.0)
	return {
		"guide_kind": "point_pulse",
		"action": "pass_turn",
		"target_id": "pass_turn",
		"sig": "pass_turn",
		"from_rect": pass_r,
		"to_pos": pass_r.get_center()
	}


func _pick_preferred_tutorial_node(valid_nodes: Array, mid_unlocked: bool) -> String:
	if valid_nodes.is_empty():
		return ""
	if valid_nodes.has("o_n"):
		return "o_n"
	if mid_unlocked and valid_nodes.has("m_nw"):
		return "m_nw"
	if valid_nodes.has("o_nw"):
		return "o_nw"
	if valid_nodes.has("o_sw"):
		return "o_sw"
	if valid_nodes.has("m_nw"):
		return "m_nw"
	return String(valid_nodes[0])


func _resolve_hand_card_rect(hand_fan: Control, card_id: String) -> Rect2:
	if hand_fan != null and hand_fan.has_method("get_card_spotlight_global_rect"):
		var r: Rect2 = hand_fan.call("get_card_spotlight_global_rect", card_id)
		if r.size.x > 10.0:
			return r
	return Rect2(600.0, 620.0, 188.0, 268.0)


func _is_std_action_ok(std_list: Array, action_key: String) -> bool:
	for raw_it in std_list:
		if typeof(raw_it) == TYPE_DICTIONARY:
			var d := raw_it as Dictionary
			if String(d.get("key", "")) == action_key:
				return bool(d.get("ok", false))
	return false


func _card_helps_missing_tracks(card_id: String, need_route: bool, need_auth: bool, need_chaos: bool) -> bool:
	var cdef: Dictionary = GameDB.cards_by_id.get(card_id, {})
	var imm: Dictionary = cdef.get("immediateEffect", {}) if typeof(cdef.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	if need_route and (bool(imm.get("lightMapNode", false)) or int(imm.get("advanceRoute", 0)) > 0 or int(imm.get("clue", 0)) >= 2):
		return true
	if need_auth and int(imm.get("advanceAuthority", 0)) > 0:
		return true
	if need_chaos and (int(imm.get("advanceChaos", 0)) > 0 or int(imm.get("hazard", 0)) >= 2):
		return true
	if int(imm.get("drawCards", 0)) > 0 or int(imm.get("stamina", 0)) >= 6:
		return true
	return false


# ==================== 提示卡排版与安全停靠避让求解器 ====================

func _rebuild_coach_layout() -> void:
	if _body_paragraph == null:
		_body_paragraph = TextParagraph.new()
	else:
		_body_paragraph.clear()
	_body_paragraph.width = _cur_card_w - 52.0
	_body_paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
	_body_paragraph.add_string(_cur_body, _get_body_font(), 18)
	var body_h := _body_paragraph.get_size().y
	_card_height = clampf(56.0 + body_h + 24.0, 138.0, 196.0)


func _solve_safe_card_pos(preferred: Vector2, spot_r: Rect2) -> Vector2:
	var card_sz := Vector2(_cur_card_w, _card_height)
	var clamped_pref := Vector2(
		clampf(preferred.x, 16.0, VIEWPORT_W - card_sz.x - 16.0),
		clampf(preferred.y, 76.0, VIEWPORT_H - card_sz.y - 16.0)
	)
	var forbidden: Array[Rect2] = []
	if spot_r.size.x > 4.0 and spot_r.size.y > 4.0:
		forbidden.append(_expand_rect(spot_r, 18.0))
	if _target_spot2_rect.size.x > 4.0 and _target_spot2_rect.size.y > 4.0:
		forbidden.append(_expand_rect(_target_spot2_rect, 14.0))
	for sec_d in _secondary_rects:
		var sr_fb: Rect2 = sec_d.get("rect", Rect2())
		if sr_fb.size.x > 4.0 and sr_fb.size.y > 4.0:
			forbidden.append(_expand_rect(sr_fb, 10.0))

	if tabletop_ref != null:
		var hud_c: Control = tabletop_ref.get("hud") as Control
		if hud_c != null and hud_c.visible:
			forbidden.append(_expand_rect(hud_c.get_global_rect(), 8.0))
		var payment_bar: Control = tabletop_ref.get("payment_bar") as Control
		if payment_bar != null and payment_bar.visible and payment_bar.has_method("get_bar_global_rect"):
			forbidden.append(_expand_rect(payment_bar.call("get_bar_global_rect"), 12.0))
		var hover_ov: Control = tabletop_ref.get("card_hover_overlay") as Control
		if hover_ov != null and hover_ov.has_method("is_detail_visible") and bool(hover_ov.call("is_detail_visible")):
			var hr: Rect2 = hover_ov.call("get_current_pod_rect")
			if hr.size.x > 10.0:
				forbidden.append(_expand_rect(hr, 10.0))
		var prompt_tray: Control = tabletop_ref.get("prompt_tray") as Control
		var tray_open := (prompt_tray != null and prompt_tray.visible)
		if not tray_open:
			var map_c: Control = tabletop_ref.get("map_board") as Control
			if map_c != null and map_c.visible and map_c.modulate.a > 0.05:
				forbidden.append(_expand_rect(map_c.get_global_rect(), 8.0))
			var blue_c: Control = tabletop_ref.get("blue_strip") as Control
			var eng_fb := _get_engine()
			if blue_c != null and blue_c.visible and blue_c.modulate.a > 0.05 and blue_c.has_method("get_blue_card_global_rect") and eng_fb != null:
				var in_blues_fb: Array = eng_fb.get_player("p1").get("inPlayBlues", [])
				for raw_bc in in_blues_fb:
					var br_fb: Rect2 = blue_c.call("get_blue_card_global_rect", String(raw_bc))
					if br_fb.size.x > 10.0 and br_fb.size.y > 10.0:
						forbidden.append(_expand_rect(br_fb, 10.0))
			for h_card_r in _collect_visible_hand_card_rects():
				forbidden.append(_expand_rect(h_card_r, 12.0))

	var pref_rect := Rect2(clamped_pref, card_sz)
	var has_hit := false
	for fb in forbidden:
		if pref_rect.intersects(fb):
			has_hit = true
			break
	if not has_hit:
		return clamped_pref

	var candidates: Array[Vector2] = [
		clamped_pref,
		Vector2(420.0, 380.0),
		Vector2(640.0, 764.0),
		Vector2(856.0, 764.0),
		Vector2(1070.0, 764.0),
		Vector2(1284.0, 764.0),
		Vector2(640.0, 650.0),
		Vector2(740.0, 642.0),
		Vector2(910.0, 736.0),
		Vector2(420.0, 820.0),
		Vector2(624.0, 550.0),
		Vector2(1424.0, 540.0),
		Vector2(1424.0, 84.0)
	]
	var best_pos := clamped_pref
	var best_overlap := 1e12
	for cand in candidates:
		var cp := Vector2(
			clampf(cand.x, 16.0, VIEWPORT_W - card_sz.x - 16.0),
			clampf(cand.y, 76.0, VIEWPORT_H - card_sz.y - 16.0)
		)
		var cr := Rect2(cp, card_sz)
		var ov := 0.0
		for fb2 in forbidden:
			if cr.intersects(fb2):
				var inter := cr.intersection(fb2)
				ov += inter.size.x * inter.size.y
		if ov < best_overlap:
			best_overlap = ov
			best_pos = cp
			if ov <= 0.01:
				break
	return best_pos


# ==================== 聚光灯外框、两句提示卡与退出确认框绘制 ====================

func _draw_frame_canvas() -> void:
	if _frame_canvas == null:
		return
	var pulse := 0.5 + 0.5 * sin(_anim_t * 4.4)
	var nudge_boost := _nudge_pulse * 5.0

	if _cur_spot_rect.size.x > 8.0 and _cur_spot_rect.size.y > 8.0:
		var sr := _expand_rect(_cur_spot_rect, nudge_boost)
		var glow_r := _expand_rect(sr, 4.0)
		var glow_a := lerpf(0.18, 0.36, pulse) + _nudge_pulse * 0.25
		GameDB.draw_pill(_frame_canvas, glow_r, Color.TRANSPARENT, Color(COL_ACT_MAIN.r, COL_ACT_MAIN.g, COL_ACT_MAIN.b, glow_a), 3, 16)
		var bd_col := COL_ACT_MAIN.lerp(COL_ACT_BRIGHT, pulse * 0.65 + _nudge_pulse * 0.35)
		GameDB.draw_pill(_frame_canvas, sr, Color.TRANSPARENT, bd_col, 2, 14)

	for sec in _secondary_rects:
		var r2: Rect2 = sec.get("rect", Rect2())
		if r2.size.x > 4.0 and r2.size.y > 4.0:
			var c2: Color = sec.get("color", COL_ACT_CYAN)
			c2.a *= lerpf(0.55, 0.95, pulse)
			GameDB.draw_pill(_frame_canvas, _expand_rect(r2, 3.0), Color.TRANSPARENT, c2, 2, 10)


func _draw_coach_card() -> void:
	if _coach_card == null:
		return
	var r := Rect2(Vector2.ZERO, Vector2(_cur_card_w, _card_height))
	GameDB.draw_panel_pod(_coach_card, r, Color("#11161F", 0.97), Color("#334155"), 14, 18, 0.42, 1)
	GameDB.draw_pill(_coach_card, Rect2(0.0, 12.0, 4.0, _card_height - 24.0), Color("#34D399"), Color.TRANSPARENT, 0, 2)

	var step_badge_txt := "%d / %d" % [step_num, TOTAL_STEPS]
	var badge_r := Rect2(24.0, 16.0, 68.0, 24.0)
	GameDB.draw_pill(_coach_card, badge_r, Color("#182432"), Color("#34D399", 0.62), 1, 8)
	if GameDB.font_num != null:
		_coach_card.draw_string(
			GameDB.font_num,
			Vector2(badge_r.position.x, badge_r.position.y + 17.2),
			step_badge_txt,
			HORIZONTAL_ALIGNMENT_CENTER,
			badge_r.size.x,
			13,
			Color("#6EE7B7")
		)

	if _body_paragraph == null:
		_rebuild_coach_layout()
	if _body_paragraph != null:
		_body_paragraph.draw(_coach_card.get_canvas_item(), Vector2(26.0, 54.0), Color("#F1F5F9"))


func _draw_confirm_exit_modal() -> void:
	if _confirm_exit_modal == null:
		return
	_compute_modal_rects()
	_confirm_exit_modal.draw_rect(Rect2(0.0, 0.0, VIEWPORT_W, VIEWPORT_H), Color(0.03, 0.05, 0.08, 0.66), true)
	GameDB.draw_panel_pod(_confirm_exit_modal, _modal_box_rect, Color("#131923", 0.98), Color("#475569"), 16, 24, 0.50, 2)
	GameDB.draw_pill(_confirm_exit_modal, Rect2(_modal_box_rect.position.x + 18.0, _modal_box_rect.position.y + 2.0, _modal_box_rect.size.x - 36.0, 3.0), Color("#38BDF8"), Color.TRANSPARENT, 0, 2)

	_confirm_exit_modal.draw_string(
		GameDB.font_bold,
		Vector2(_modal_box_rect.position.x + 24.0, _modal_box_rect.position.y + 42.0),
		"暂停新手序章",
		HORIZONTAL_ALIGNMENT_LEFT,
		380.0,
		19,
		Color("#F8FAFC")
	)
	if _modal_body_paragraph == null:
		_modal_body_paragraph = TextParagraph.new()
		_modal_body_paragraph.width = _modal_box_rect.size.x - 48.0
		_modal_body_paragraph.add_string("随时可以从主画面重新进入新手序章。", _get_body_font(), 15)
	_modal_body_paragraph.draw(_confirm_exit_modal.get_canvas_item(), Vector2(_modal_box_rect.position.x + 24.0, _modal_box_rect.position.y + 64.0), Color("#CBD5E1"))

	var q_hov := (_modal_hover_key == "quit")
	var k_hov := (_modal_hover_key == "keep")
	GameDB.draw_pill(_confirm_exit_modal, _modal_quit_rect, Color("#242E3E") if q_hov else Color("#1A2230"), Color("#94A3B8") if q_hov else Color("#475569"), 1, 10)
	_confirm_exit_modal.draw_string(GameDB.font_bold, Vector2(_modal_quit_rect.position.x, _modal_quit_rect.position.y + 25.0), "返回主界面", HORIZONTAL_ALIGNMENT_CENTER, _modal_quit_rect.size.x, 14, Color("#E2E8F0"))

	GameDB.draw_pill(_confirm_exit_modal, _modal_keep_rect, Color("#14B8A6") if k_hov else Color("#0D9488"), Color("#6EE7B7"), 1, 10)
	_confirm_exit_modal.draw_string(GameDB.font_bold, Vector2(_modal_keep_rect.position.x, _modal_keep_rect.position.y + 25.0), "继续序章", HORIZONTAL_ALIGNMENT_CENTER, _modal_keep_rect.size.x, 14, Color("#FFFFFF"))


func _on_confirm_modal_gui_input(event: InputEvent) -> void:
	if _modal_guard_timer > 0.0:
		return
	_compute_modal_rects()
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var hkey := ""
		if _modal_keep_rect.has_point(mpos):
			hkey = "keep"
		elif _modal_quit_rect.has_point(mpos):
			hkey = "quit"
		if hkey != _modal_hover_key:
			_modal_hover_key = hkey
			_confirm_exit_modal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hkey.is_empty() else Control.CURSOR_ARROW
			_confirm_exit_modal.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Sfx.play_button()
			_set_confirm_modal_open(false)
			_confirm_exit_modal.accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var p: Vector2 = event.position
			if _modal_keep_rect.has_point(p) or not _modal_box_rect.has_point(p):
				Sfx.play_button()
				_set_confirm_modal_open(false)
				_confirm_exit_modal.accept_event()
				return
			if _modal_quit_rect.has_point(p):
				Sfx.play_button()
				_set_confirm_modal_open(false)
				exit_to_menu_requested.emit()
				_confirm_exit_modal.accept_event()
				return


# ==================== 正式对局首次遇到才浮现一次的 7 条情境提示气泡 ====================

class ContextTipBubble extends Control:
	const BUBBLE_W := 368.0
	const AUTO_DISMISS_SEC := 8.0
	const MIN_GUARD_SEC := 1.20
	const COOLDOWN_AFTER_CLOSE_SEC := 1.50
	const FADE_OUT_SEC := 0.18

	var active_tip_key: String = ""
	var active_tip_text: String = ""
	var active_target_action: String = ""
	var arrow_dir: String = "down"

	var _alive_timer: float = 0.0
	var _cooldown_timer: float = 0.0
	var _setup_ready_timer: float = 0.0
	var _fading_out: bool = false
	var _fade_t: float = 0.0
	var _hover_close: bool = false
	var _close_rect: Rect2 = Rect2()
	var _para: TextParagraph = null
	var _font_var: FontVariation = null

	func _init() -> void:
		name = "ContextTipBubble"
		z_index = 210
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false
		size = Vector2(BUBBLE_W, 68.0)
		visible = false

	func _ready() -> void:
		z_index = 210
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false
		visible = false
		set_process(true)

	func _get_font() -> Font:
		if _font_var != null:
			return _font_var
		if GameDB != null and GameDB.font_sans != null:
			_font_var = FontVariation.new()
			_font_var.base_font = GameDB.font_sans
			_font_var.spacing_top = 1
			_font_var.spacing_bottom = 3
			return _font_var
		return ThemeDB.fallback_font

	func is_showing_tip() -> bool:
		return visible and not _fading_out and not active_tip_key.is_empty()

	func set_cooldown_for_test(sec: float) -> void:
		_cooldown_timer = maxf(0.0, sec)
		_setup_ready_timer = 0.36

	func reset_runtime_timers() -> void:
		hide_immediately()
		_cooldown_timer = 0.0
		_setup_ready_timer = 0.0

	func hide_immediately() -> void:
		visible = false
		_fading_out = false
		_fade_t = 0.0
		_alive_timer = 0.0
		active_tip_key = ""
		active_tip_text = ""
		active_target_action = ""
		modulate.a = 1.0

	func dismiss_tip(immediate: bool = false) -> void:
		if not visible:
			return
		if immediate or DisplayServer.get_name() == "headless":
			visible = false
			_fading_out = false
			active_tip_key = ""
			active_tip_text = ""
			active_target_action = ""
			_cooldown_timer = COOLDOWN_AFTER_CLOSE_SEC
			modulate.a = 1.0
			return
		if not _fading_out:
			_fading_out = true
			_fade_t = 0.0

	func notify_player_action(action_kind: String) -> void:
		if not is_showing_tip():
			return
		if not active_target_action.is_empty() and action_kind == active_target_action:
			dismiss_tip()
			return
		if _alive_timer >= MIN_GUARD_SEC:
			dismiss_tip()

	func show_tip(tip_key: String, text: String, target_pos: Vector2, p_arrow_dir: String = "down", target_action: String = "") -> void:
		active_tip_key = tip_key
		active_tip_text = text
		active_target_action = target_action
		arrow_dir = p_arrow_dir
		_alive_timer = 0.0
		_fading_out = false
		_fade_t = 0.0
		_hover_close = false

		if _para == null:
			_para = TextParagraph.new()
		else:
			_para.clear()
		_para.width = BUBBLE_W - 52.0
		_para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
		_para.add_string(text, _get_font(), 14)
		var bh := clampf(22.0 + _para.get_size().y + 18.0, 64.0, 82.0)
		size = Vector2(BUBBLE_W, bh)
		_close_rect = Rect2(BUBBLE_W - 32.0, 8.0, 24.0, 24.0)
		position = Vector2(
			clampf(target_pos.x, 16.0, 1920.0 - BUBBLE_W - 16.0),
			clampf(target_pos.y, 12.0, 1080.0 - bh - 16.0)
		)
		modulate.a = 1.0
		visible = true
		TutorialOverlay.mark_context_tip_shown(tip_key)
		queue_redraw()

	func _process(delta: float) -> void:
		if _cooldown_timer > 0.0:
			_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
		if not visible:
			return
		if _fading_out:
			_fade_t += delta
			var u := clampf(_fade_t / FADE_OUT_SEC, 0.0, 1.0)
			modulate.a = 1.0 - u
			if u >= 1.0:
				visible = false
				_fading_out = false
				active_tip_key = ""
				active_tip_text = ""
				active_target_action = ""
				_cooldown_timer = COOLDOWN_AFTER_CLOSE_SEC
				modulate.a = 1.0
			return
		_alive_timer += delta
		if _alive_timer >= AUTO_DISMISS_SEC:
			dismiss_tip()

	func evaluate_for_tabletop(tabletop: Control, delta: float = 0.0) -> void:
		if tabletop == null or not ("engine" in tabletop) or tabletop.engine == null:
			return
		var eng: WhiteRoomEngine = tabletop.engine
		if eng.is_tutorial_v247() or bool(tabletop.get("_in_tutorial_match")):
			if visible:
				hide_immediately()
			return
		if bool(tabletop.get("_in_capture_tour")) or bool(tabletop.get("_history_replay_mode")):
			return
		if tabletop.deck_box_view != null and tabletop.deck_box_view.visible:
			if visible:
				hide_immediately()
			return
		if tabletop.endgame_view != null and tabletop.endgame_view.visible:
			if visible:
				hide_immediately()
			return

		var ph := eng.get_phase()
		if ph != "setup_select":
			_setup_ready_timer = 0.0
			if is_showing_tip() and active_tip_key == "tip_01_setup_talent_buy":
				dismiss_tip()
		if is_showing_tip() or _fading_out or _cooldown_timer > 0.001:
			return

		# 1. 开局选天赋与买牌 tip_01_setup_talent_buy
		if ph == "setup_select" and tabletop.setup_view != null and tabletop.setup_view.visible and not tabletop.setup_view.waiting_opponent:
			if not TutorialOverlay.is_context_tip_shown("tip_01_setup_talent_buy"):
				_setup_ready_timer += delta
				if DisplayServer.get_name() == "headless" or _setup_ready_timer >= 0.35:
					show_tip(
						"tip_01_setup_talent_buy",
						"天赋只在开局生效一次，选牌时每留下一张都要花 3 体力。",
						Vector2(776.0, 76.0),
						"down",
						"setup_confirm"
					)
			return

		if ph != "day_action" or eng.get_pending_prompt() != null or bool(tabletop.get("_night_animating")):
			return
		var pid := String(tabletop.call("_current_human_turn_player_id"))
		if pid.is_empty():
			return
		var p := eng.get_player(pid)
		if p.is_empty():
			return
		var res: Dictionary = p.get("resources", {})
		var stamina := int(res.get("stamina", 0))
		var clue := int(res.get("clue", 0))
		var tracks: Dictionary = eng.state.get("tracks", {})

		# 2. 外围人物或地点可访问 tip_02_autonomy_visit
		if not TutorialOverlay.is_context_tip_shown("tip_02_autonomy_visit"):
			var auto_rem := eng.get_player_autonomy_limit(pid) - int(p.get("autonomyUsedToday", 0))
			if auto_rem > 0:
				var mat_slots: Dictionary = tabletop.get("mat_slots")
				var order_pids := ["nurse", "kishimoto", "yangdai", "teacher_ye", "liulan", "sky_tree", "wooden_cabin"]
				for pan_id in order_pids:
					var pinfo := eng.get_panel_action_info(pid, pan_id)
					if bool(pinfo.get("can_visit", false)) or bool(pinfo.get("can_build_relation", pinfo.get("can_build_seat", false))):
						var pos2 := Vector2(686.0, 140.0)
						var dir2 := "left"
						if mat_slots.has(pan_id):
							var slot_c: Control = mat_slots[pan_id]
							var sr := slot_c.get_global_rect()
							if pan_id in ["liulan", "sky_tree", "wooden_cabin"]:
								pos2 = Vector2(1226.0, sr.get_center().y - 34.0)
								dir2 = "right"
							else:
								pos2 = Vector2(sr.end.x + 14.0, sr.get_center().y - 34.0)
								dir2 = "left"
						show_tip(
							"tip_02_autonomy_visit",
							"每天最多外出 2 次，和话事人打好关系或占下地点，以后每次去都有奖励。",
							pos2,
							dir2,
							"autonomy"
						)
						return

		# 3. 里程碑达标亮起 tip_03_milestone_claim
		if not TutorialOverlay.is_context_tip_shown("tip_03_milestone_claim"):
			var claimed_ms: Array = eng.state.get("claimedMilestones", [])
			if claimed_ms.size() < 3:
				for ms in eng.get_milestones_status(pid):
					if bool((ms as Dictionary).get("can_claim", false)):
						var ms_id := String((ms as Dictionary).get("id", ""))
						var pos3 := Vector2(1516.0, 654.0)
						var plaques: Control = tabletop.get("plaques_strip") as Control
						if plaques != null and plaques.visible and plaques.has_method("get_milestone_global_pos"):
							var mp: Vector2 = plaques.call("get_milestone_global_pos", ms_id)
							if mp.y >= 120.0 and mp.y <= 1020.0:
								pos3 = Vector2(clampf(mp.x - 184.0, 404.0, 1528.0), mp.y - 84.0)
						show_tip(
							"tip_03_milestone_claim",
							"率先达成条件可以花 8 体力锁定里程碑，全场最多锁定 3 项。",
							pos3,
							"down",
							"milestone"
						)
						return

		# 4. 院外坐标达标且线索富余 tip_04_outside_coords
		if not TutorialOverlay.is_context_tip_shown("tip_04_outside_coords"):
			var out_chk := eng.can_explore_any_outside_node(pid)
			if bool(out_chk.get("ok", false)) and (int(tracks.get("route", 0)) >= eng.get_route_max() or clue >= 8):
				var valid_outs: Array = out_chk.get("valid_node_ids", [])
				var first_out := String(valid_outs[0]) if not valid_outs.is_empty() else "out_nw"
				var pos4 := Vector2(812.0, 96.0)
				var dir4 := "left"
				var map_b: Control = tabletop.get("map_board") as Control
				if map_b != null and map_b.has_method("get_node_global_pos"):
					var op: Vector2 = map_b.call("get_node_global_pos", first_out)
					if op.x < 1140.0:
						pos4 = Vector2(op.x + 68.0, clampf(op.y - 34.0, 76.0, 440.0))
						dir4 = "left"
					else:
						pos4 = Vector2(op.x - 68.0 - BUBBLE_W, clampf(op.y - 34.0, 76.0, 440.0))
						dir4 = "right"
				show_tip(
					"tip_04_outside_coords",
					"院内路线推满或线索有多的时候，可以点地图四角的院外坐标换因果力。",
					pos4,
					dir4,
					"outside_explore"
				)
				return

		# 5. 物品牌攒够标记亮起兑现 tip_05_item_token_redeem
		if not TutorialOverlay.is_context_tip_shown("tip_05_item_token_redeem"):
			for sk in eng.get_activatable_skills(pid):
				var sk_d := sk as Dictionary
				if String(sk_d.get("kind", "")) == "token_redeem" and bool(sk_d.get("ok", false)):
					var rcid := String(sk_d.get("card_id", sk_d.get("id", "")))
					var pos5 := Vector2(460.0, 508.0)
					var b_strip: Control = tabletop.get("blue_strip") as Control
					if b_strip != null and b_strip.visible and b_strip.has_method("get_blue_card_global_rect"):
						var br5: Rect2 = b_strip.call("get_blue_card_global_rect", rcid)
						pos5 = Vector2(clampf(br5.get_center().x - 184.0, 404.0, 1528.0), maxf(76.0, br5.position.y - 78.0))
					show_tip(
						"tip_05_item_token_redeem",
						"点物品牌上的兑现，可以随时把标记换成体力，不占外出次数。",
						pos5,
						"down",
						"redeem"
					)
					return

		# 6. 首次摸到扣羁绊的牌 tip_06_bond_zero_floor
		if not TutorialOverlay.is_context_tip_shown("tip_06_bond_zero_floor"):
			var hand_arr: Array = p.get("hand", [])
			for raw_h in hand_arr:
				var hcid := String(raw_h)
				var cdef6: Dictionary = GameDB.cards_by_id.get(hcid, {})
				var imm6: Dictionary = cdef6.get("immediateEffect", {}) if typeof(cdef6.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
				if int(imm6.get("bondLose", 0)) > 0:
					var pos6 := Vector2(640.0, 520.0)
					var hf: Control = tabletop.get("hand_fan") as Control
					if hf != null and hf.has_method("get_card_spotlight_global_rect"):
						var hr6: Rect2 = hf.call("get_card_spotlight_global_rect", hcid)
						if hr6.size.x > 10.0:
							pos6 = Vector2(clampf(hr6.get_center().x - 184.0, 404.0, 1528.0), clampf(hr6.position.y - 84.0, 76.0, 960.0))
					show_tip(
						"tip_06_bond_zero_floor",
						"羁绊扣到 0 以后不会再往下扣，0 羁绊时照样可以打出扣羁绊的牌拿资源。",
						pos6,
						"down",
						"play_card"
					)
					return

		# 7. 首次可用标准行动推进或周转 tip_07_standard_actions
		if not TutorialOverlay.is_context_tip_shown("tip_07_standard_actions"):
			if stamina >= 14:
				var has_paid_std := false
				for st_it in eng.get_standard_actions_status(pid):
					var std_d := st_it as Dictionary
					var ak := String(std_d.get("key", ""))
					if ak != "discard_card" and ak != "cuddle" and bool(std_d.get("ok", false)):
						has_paid_std = true
						break
				if has_paid_std:
					var any_playable_hand := false
					for raw_h7 in p.get("hand", []):
						if bool(eng.can_play_card(pid, String(raw_h7)).get("ok", false)):
							any_playable_hand = true
							break
					if (not any_playable_hand) or stamina >= 30:
						show_tip(
							"tip_07_standard_actions",
							"上方这排按钮不用打牌，花体力就能直接推进度或换资源。",
							Vector2(956.0, 444.0),
							"down",
							"std_action"
						)
						return

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var hov := _close_rect.has_point(event.position)
			if hov != _hover_close:
				_hover_close = hov
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
				Sfx.play_button()
				dismiss_tip()
				accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT and _hover_close:
			_hover_close = false
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GameDB.draw_panel_pod(self, r, Color("#141923", 0.97), Color("#334155"), 12, 16, 0.38, 1)
		GameDB.draw_pill(self, Rect2(14.0, 1.5, size.x - 28.0, 3.0), Color("#34D399"), Color.TRANSPARENT, 0, 2)

		var tri := PackedVector2Array()
		if arrow_dir == "down":
			var cx := size.x * 0.5
			tri = PackedVector2Array([Vector2(cx - 7.0, size.y), Vector2(cx + 7.0, size.y), Vector2(cx, size.y + 7.0)])
		elif arrow_dir == "up":
			var cx2 := size.x * 0.5
			tri = PackedVector2Array([Vector2(cx2 - 7.0, 0.0), Vector2(cx2 + 7.0, 0.0), Vector2(cx2, -7.0)])
		elif arrow_dir == "left":
			var cy := size.y * 0.5
			tri = PackedVector2Array([Vector2(0.0, cy - 7.0), Vector2(0.0, cy + 7.0), Vector2(-7.0, cy)])
		elif arrow_dir == "right":
			var cy2 := size.y * 0.5
			tri = PackedVector2Array([Vector2(size.x, cy2 - 7.0), Vector2(size.x, cy2 + 7.0), Vector2(size.x + 7.0, cy2)])
		if tri.size() == 3:
			draw_colored_polygon(tri, Color("#141923", 0.97))

		if _para != null:
			_para.draw(get_canvas_item(), Vector2(18.0, 19.0), Color("#F1F5F9"))

		if _hover_close:
			GameDB.draw_pill(self, _close_rect, Color("#263042"), Color.TRANSPARENT, 0, 8)
		draw_string(
			GameDB.font_bold,
			Vector2(_close_rect.position.x, _close_rect.position.y + 17.0),
			"×",
			HORIZONTAL_ALIGNMENT_CENTER,
			_close_rect.size.x,
			15,
			Color("#F8FAFC") if _hover_close else Color("#94A3B8")
		)
