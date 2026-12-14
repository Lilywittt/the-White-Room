class_name VfxDirector
extends Control

## 《白屋 · 逃离圣心医院》v2.4.7 全局纯视觉演出与病房环境微演出导演（z_index = 260）
## 职责：统一收口六组全局系统动画与三天十二步新手序章病房微演出，坚守画面内零说明文字准则

const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")
const Painters := preload("res://scripts/fx/vfx_canvas_painters.gd")

const DEFAULT_ZONE_RECTS := {
	"role_header": Rect2(16.0, 76.0, 344.0, 156.0),
	"vital_exp": Rect2(32.0, 240.0, 102.0, 70.0),
	"vital_sanity": Rect2(138.0, 239.0, 208.0, 34.0),
	"vital_bond": Rect2(138.0, 276.0, 208.0, 34.0),
	"res_stamina": Rect2(31.0, 327.0, 101.0, 79.0),
	"res_psy": Rect2(137.0, 327.0, 101.0, 79.0),
	"res_trust": Rect2(243.0, 327.0, 101.0, 79.0),
	"res_opp": Rect2(31.0, 453.0, 101.0, 72.0),
	"res_clue": Rect2(137.0, 453.0, 101.0, 72.0),
	"res_hazard": Rect2(243.0, 453.0, 101.0, 72.0),
	"attr_physique": Rect2(31.0, 408.0, 101.0, 26.0),
	"attr_compute": Rect2(137.0, 408.0, 101.0, 26.0),
	"attr_charm": Rect2(243.0, 408.0, 101.0, 26.0),
	"attr_freedom": Rect2(31.0, 525.0, 101.0, 25.0),
	"attr_perception": Rect2(137.0, 525.0, 101.0, 25.0),
	"attr_scheme": Rect2(243.0, 525.0, 101.0, 25.0),
	"tag_matrix": Rect2(26.0, 566.0, 324.0, 96.0),
	"personal_cards_bar": Rect2(26.0, 668.0, 324.0, 38.0),
	"deck_discard_pod": Rect2(26.0, 886.0, 324.0, 110.0),
	"pass_turn_btn": Rect2(26.0, 1004.0, 324.0, 54.0),
	"score_capsule": Rect2(220.0, 9.0, 144.0, 50.0),
	"track_route": Rect2(376.0, 9.0, 304.0, 50.0),
	"track_authority": Rect2(690.0, 9.0, 304.0, 50.0),
	"track_chaos": Rect2(1004.0, 9.0, 304.0, 50.0),
	"tracks_auth": Rect2(690.0, 9.0, 304.0, 50.0),
	"map_board": Rect2(692.0, 78.0, 896.0, 438.0),
	"std_action_strip": Rect2(404.0, 528.0, 1472.0, 50.0),
	"blue_strip": Rect2(404.0, 586.0, 1472.0, 118.0),
	"prompt_tray": Rect2(510.0, 226.0, 1260.0, 486.0)
}

var bg_shader_mat: ShaderMaterial = null
var board_shake_target: Control = null
var hud_target: Control = null
var _right_night_targets: Array[Control] = []
var _right_target_base_x: Dictionary = {}
var _cached_db: GameDBType = null
var _cached_sfx: SfxType = null

var _clock_time: float = 0.0

# 既有瞬态队列
var _flying_cards: Array[Dictionary] = []
var _draw_arc_cards: Array[Dictionary] = []
var _discard_flight_cards: Array[Dictionary] = []
var _flying_chips: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _card_impacts: Array[Dictionary] = []
var _synergy_tethers: Array[Dictionary] = []
var _blue_flares: Array[Dictionary] = []
var _float_texts: Array[Dictionary] = []

# 动画 01：心电苏醒与区域磨砂遮罩
var _awakening_active: bool = false
var _awakening_dark: float = 0.0
var _awakening_ecg: float = -1.0
var _awakening_ecg_alpha: float = 0.0
var _awakening_eyelid: float = 0.0
var _awakening_white_flash: float = 0.0

var _locked_zone_masks: Dictionary = {}
var _zone_unlock_anims: Array[Dictionary] = []
var _zone_mask_canvas: Control = null
var _monitor_interlace_timer: float = 0.0
var _monitor_interlace_rect: Rect2 = Rect2()
var _monitor_filament_alpha: float = 0.0

# 动画 02：异能/信任飞入牌头与滚轮跳减
var _offset_preview_active: bool = false
var _offset_preview_card: Control = null
var _offset_preview_hud_rims: Array[Dictionary] = []
var _offset_preview_chips: Array[Dictionary] = []
var _offset_preview_zero_mint: bool = false
var _offset_fallback_prev_cost: int = 0
var _offset_fallback_cur_cost: int = 0
var _offset_fallback_roll_t: float = 1.0
var _offset_fallback_bump_t: float = 1.0
var _offset_use_fallback_shield: bool = false

# 动画 03：绿、蓝、红三色牌各自落地状态机
var _green_resolutions: Array[Dictionary] = []
var _green_streams: Array[Dictionary] = []
var _slot_pop_rings: Array[Dictionary] = []
var _blue_resolutions: Array[Dictionary] = []
var _blue_rivet_sparks: Array[Dictionary] = []
var _red_resolutions: Array[Dictionary] = []

# 动画 04：在场蓝牌被动错峰上跳、返还筹码与满标天蓝彗星
var _blue_hop_plates: Array[Dictionary] = []
var _blue_refund_chips: Array[Dictionary] = []
var _blue_token_flashes: Array[Dictionary] = []
var _blue_comet_streams: Array[Dictionary] = []

# 动画 05：入夜理智微光与六属性心脏搏动
var _sanity_wisps: Array[Dictionary] = []
var _attr_heartbeats: Array[Dictionary] = []
var _night_prod_particles: Array[Dictionary] = []
var _night_tween: Tween = null

# 动画 06A：2.5s 停顿无字纯白光迹引导
var _idle_guide_kind: String = "none"
var _idle_from_rect: Rect2 = Rect2()
var _idle_to_pos: Vector2 = Vector2(1148.0, 468.0)
var _idle_delay_standard: float = 2.50
var _idle_delay_current: float = 2.50
var _idle_elapsed: float = 0.0
var _idle_cycle_t: float = 0.0
var _idle_guide_alpha: float = 0.0

# 动画 06B：三轨满格光束汇聚冲击波与纯白双叉树重型气密门
var _tritrack_bursts: Array[Dictionary] = []
var _breakout_active: bool = false
var _breakout_door_close: float = 0.0
var _breakout_lock_green: float = 0.0
var _breakout_lock_rot: float = 0.0
var _breakout_bolt_retract: float = 0.0
var _breakout_lock_pulse: float = 0.0
var _breakout_seam_light: float = 0.0
var _breakout_dawn_flash: float = 0.0
var _breakout_steam_puffs: Array[Dictionary] = []

# 新手序章十二步专属病房场景微演出状态
var _vignette_tweens: Array[Tween] = []
var _wall_ripples: Array[Dictionary] = []
var _wall_seam_glow: float = 0.0
var _wall_shudder_t: float = 0.0
var _sakura_glide_cards: Array[Dictionary] = []
var _corridor_shadow_active: bool = false
var _corridor_shadow_x: float = 1580.0
var _corridor_shadow_alpha: float = 0.0
var _dawn_shaft_alpha: float = 0.0
var _dawn_shaft_time: float = 0.0
var _dawn_flip_cards: Array[Dictionary] = []
var _morning_parked_chips: Dictionary = {}
var _morning_dissolve_sparks: Array[Dictionary] = []
var _listening_dark_alpha: float = 0.0
var _ghost_clue_previews: Array[Dictionary] = []
var _avatar_pulses: Array[Dictionary] = []
var _midring_lock_active: bool = false
var _midring_lock_pos: Vector2 = Vector2.ZERO
var _midring_lock_alpha: float = 0.0
var _midring_lock_arc_alpha: float = 0.0
var _midring_lock_shackle_u: float = 0.0
var _midring_lock_arc_timer: float = 0.0
var _midring_lock_zap_timer: float = 0.0
var _midring_lock_arcs: Array = []
var _midring_lock_map_ctrl: Control = null
var _midring_sanity_rect: Rect2 = Rect2(138.0, 239.0, 208.0, 34.0)
var _midring_sanity_rim_weight: float = 0.0
var _midring_sanity_soothe_alpha: float = 0.0
var _midring_laser_beams: Array[Dictionary] = []
var _midring_shatter_shards: Array[Dictionary] = []
var _alert_edge_red_alpha: float = 0.0
var _sanity_peel_motes: Array[Dictionary] = []
var _truth_nails: Array[Dictionary] = []
var _req_flip_flashes: Array[Dictionary] = []

# 兼容旧门转场与阶段横幅
var _door_active: bool = false
var _door_close_ratio: float = 0.0
var _scan_ring_progress: float = -1.0
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_alpha: float = 0.0
var _banner_night: bool = false
var _drag_zone_active: bool = false

var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_amp: float = 0.0
var _base_board_pos: Vector2 = Vector2.ZERO
var _active_transition_tween: Tween = null
var _banner_tween: Tween = null

var night_blend: float = 0.0:
	set(v):
		night_blend = clampf(v, 0.0, 1.0)
		if bg_shader_mat != null:
			bg_shader_mat.set_shader_parameter("night_blend", night_blend)
		_apply_night_modulation()
		queue_redraw()

var chaos_pulse: float = 0.0:
	set(v):
		chaos_pulse = clampf(v, 0.0, 1.0)
		if bg_shader_mat != null:
			bg_shader_mat.set_shader_parameter("chaos_pulse", chaos_pulse)


func _db() -> GameDBType:
	if _cached_db != null and is_instance_valid(_cached_db):
		return _cached_db
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		_cached_db = (ml as SceneTree).root.get_node_or_null("GameDB") as GameDBType
	return _cached_db


func _sfx() -> SfxType:
	if _cached_sfx != null and is_instance_valid(_cached_sfx):
		return _cached_sfx
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		_cached_sfx = (ml as SceneTree).root.get_node_or_null("Sfx") as SfxType
	return _cached_sfx


var force_simulate_in_headless: bool = false


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless" and not force_simulate_in_headless


func _invoke_cb(cb: Callable, arg0: Variant = null, arg1: Variant = null) -> void:
	if not cb.is_valid():
		return
	var argc := cb.get_argument_count()
	if argc >= 2:
		cb.call(arg0, arg1)
	elif argc == 1:
		cb.call(arg0)
	else:
		cb.call()


func _track_vignette_tween(tw: Tween) -> Tween:
	for i in range(_vignette_tweens.size() - 1, -1, -1):
		if _vignette_tweens[i] == null or not _vignette_tweens[i].is_valid():
			_vignette_tweens.remove_at(i)
	_vignette_tweens.append(tw)
	return tw


func _kill_vignette_tweens() -> void:
	for tw in _vignette_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_vignette_tweens.clear()


func _ensure_zone_mask_canvas() -> void:
	if _zone_mask_canvas != null and is_instance_valid(_zone_mask_canvas):
		return
	_zone_mask_canvas = Control.new()
	_zone_mask_canvas.name = "ZoneMaskCanvas"
	_zone_mask_canvas.position = Vector2.ZERO
	_zone_mask_canvas.size = Vector2(1920.0, 1080.0)
	_zone_mask_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_zone_mask_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_mask_canvas.clip_contents = false
	_zone_mask_canvas.z_as_relative = false
	_zone_mask_canvas.z_index = 61
	_zone_mask_canvas.draw.connect(_draw_zone_mask_canvas)
	add_child(_zone_mask_canvas)


func _queue_all_vfx_redraws() -> void:
	queue_redraw()
	if _zone_mask_canvas != null and is_instance_valid(_zone_mask_canvas):
		_zone_mask_canvas.queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 260
	_ensure_zone_mask_canvas()
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if _idle_guide_kind == "none":
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.relative.length_squared() >= 4.0:
			notify_pointer_activity()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			notify_pointer_activity()
	elif event is InputEventKey:
		var mk := event as InputEventKey
		if mk.pressed and not mk.echo:
			notify_pointer_activity()


# ==================== 绑定与全局状态 ====================

## 绑定着色器、全屏震动根节点、左侧个人监护面板与右侧桌面夜色受控节点组
## 入夜仅压暗右侧桌面，保持左侧 hud 与顶栏 top_bar 100% 原生明亮可读
func bind_targets(
	shader_mat: ShaderMaterial,
	shake_ctrl: Control,
	hud_ctrl: Control = null,
	right_night_targets: Array = []
) -> void:
	bg_shader_mat = shader_mat
	board_shake_target = shake_ctrl
	hud_target = hud_ctrl
	if board_shake_target != null:
		_base_board_pos = board_shake_target.position
		board_shake_target.modulate = Color.WHITE

	_right_night_targets.clear()
	_right_target_base_x.clear()
	for item in right_night_targets:
		if item is Control and is_instance_valid(item):
			var c := item as Control
			_right_night_targets.append(c)
			_right_target_base_x[c.get_instance_id()] = c.position.x

	if _right_night_targets.is_empty() and board_shake_target != null:
		_auto_discover_right_night_targets()

	_apply_night_modulation()


func _auto_discover_right_night_targets() -> void:
	if board_shake_target == null or not is_instance_valid(board_shake_target):
		return
	for child in board_shake_target.get_children():
		if child is Control and child != hud_target and child != self:
			var ctrl := child as Control
			if ctrl.position.x >= 360.0 and ctrl.position.y >= 60.0:
				_right_night_targets.append(ctrl)
				_right_target_base_x[ctrl.get_instance_id()] = ctrl.position.x


func _apply_night_modulation() -> void:
	if board_shake_target != null and is_instance_valid(board_shake_target):
		board_shake_target.modulate = Color.WHITE
	if hud_target != null and is_instance_valid(hud_target):
		hud_target.modulate = Color.WHITE
	if _right_night_targets.is_empty() and board_shake_target != null:
		_auto_discover_right_night_targets()
	var night_tint := Color.WHITE.lerp(Color(0.58, 0.72, 0.90, 1.0), night_blend)
	for ctrl in _right_night_targets:
		if ctrl != null and is_instance_valid(ctrl):
			ctrl.modulate = night_tint


## 任意鼠标移动（>= 2.0px）、按键或滚轮事件发生时重置 2.5s 停顿计时并在 <= 60ms 内隐藏纯白光迹虚影
func notify_pointer_activity() -> void:
	_idle_elapsed = 0.0
	_idle_delay_current = _idle_delay_standard
	_idle_cycle_t = 0.0


func clear_transient_fx() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = null
	if _night_tween != null and _night_tween.is_valid():
		_night_tween.kill()
	_night_tween = null
	_kill_vignette_tweens()

	if not _awakening_active and not _breakout_active:
		if _active_transition_tween != null and _active_transition_tween.is_valid():
			_active_transition_tween.kill()
		_active_transition_tween = null
		_door_active = false
		_door_close_ratio = 0.0
		_scan_ring_progress = -1.0
		night_blend = 0.0
		chaos_pulse = 0.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	clear_hand_card_offset_preview()
	_flying_cards.clear()
	_draw_arc_cards.clear()
	_discard_flight_cards.clear()
	_flying_chips.clear()
	_ripples.clear()
	_card_impacts.clear()
	_synergy_tethers.clear()
	_blue_flares.clear()
	_float_texts.clear()
	_green_resolutions.clear()
	_green_streams.clear()
	_slot_pop_rings.clear()
	_blue_resolutions.clear()
	_blue_rivet_sparks.clear()
	_red_resolutions.clear()
	_blue_hop_plates.clear()
	_blue_refund_chips.clear()
	_blue_token_flashes.clear()
	_blue_comet_streams.clear()
	_sanity_wisps.clear()
	_attr_heartbeats.clear()
	_night_prod_particles.clear()
	_tritrack_bursts.clear()
	_wall_ripples.clear()
	_sakura_glide_cards.clear()
	_dawn_flip_cards.clear()
	_morning_parked_chips.clear()
	_morning_dissolve_sparks.clear()
	_ghost_clue_previews.clear()
	_avatar_pulses.clear()
	_midring_laser_beams.clear()
	_midring_shatter_shards.clear()
	_sanity_peel_motes.clear()
	_truth_nails.clear()
	_req_flip_flashes.clear()
	_wall_seam_glow = 0.0
	_reset_wall_shudder()
	_corridor_shadow_active = false
	_corridor_shadow_alpha = 0.0
	_dawn_shaft_alpha = 0.0
	_listening_dark_alpha = 0.0
	_alert_edge_red_alpha = 0.0
	_monitor_interlace_timer = 0.0
	_monitor_filament_alpha = 0.0
	_drag_zone_active = false
	_banner_text = ""
	_banner_sub = ""
	_banner_alpha = 0.0
	queue_redraw()


func hide_phase_banner() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = null
	_banner_text = ""
	_banner_sub = ""
	_banner_alpha = 0.0
	queue_redraw()


func force_abort_all_transitions() -> void:
	if _active_transition_tween != null and _active_transition_tween.is_valid():
		_active_transition_tween.kill()
	_active_transition_tween = null
	if _night_tween != null and _night_tween.is_valid():
		_night_tween.kill()
	_night_tween = null
	_kill_vignette_tweens()

	_awakening_active = false
	_awakening_dark = 0.0
	_awakening_ecg = -1.0
	_awakening_ecg_alpha = 0.0
	_awakening_eyelid = 0.0
	_awakening_white_flash = 0.0
	_door_active = false
	_door_close_ratio = 0.0
	_scan_ring_progress = -1.0
	_breakout_active = false
	_breakout_door_close = 0.0
	_breakout_lock_green = 0.0
	_breakout_lock_rot = 0.0
	_breakout_bolt_retract = 0.0
	_breakout_lock_pulse = 0.0
	_breakout_seam_light = 0.0
	_breakout_dawn_flash = 0.0
	_breakout_steam_puffs.clear()
	_locked_zone_masks.clear()
	_zone_unlock_anims.clear()
	set_idle_guide_target("none")
	clear_midring_electronic_lock()
	if _zone_mask_canvas != null and is_instance_valid(_zone_mask_canvas):
		_zone_mask_canvas.queue_redraw()

	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_amp = 0.0
	if board_shake_target != null and is_instance_valid(board_shake_target):
		board_shake_target.position = _base_board_pos
	_reset_wall_shudder()
	night_blend = 0.0
	chaos_pulse = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clear_transient_fx()


func _reset_wall_shudder() -> void:
	_wall_shudder_t = 0.0
	for ctrl in _right_night_targets:
		if ctrl != null and is_instance_valid(ctrl):
			var cid := ctrl.get_instance_id()
			if _right_target_base_x.has(cid):
				ctrl.position.x = float(_right_target_base_x[cid])


# ==================== 动画 01：苏醒睁眼与未解锁区域磨砂遮罩滑盖 ====================

## 动画 01A：全屏纯黑 + 青绿 P-QRS-T 心电亮线横扫 + 峰值监护仪嘀声 + 麻药苏醒微睁畏光回缩再彻底对焦（总长 1680ms）
func play_hospital_awakening(
	on_switch_screen: Callable,
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_switch_screen)
		_invoke_cb(on_finished)
		return

	if _active_transition_tween != null and _active_transition_tween.is_valid():
		_active_transition_tween.kill()

	_awakening_active = true
	_awakening_dark = 0.0
	_awakening_ecg = -1.0
	_awakening_ecg_alpha = 1.0
	_awakening_eyelid = 1.0
	_awakening_white_flash = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP

	var tw := create_tween()
	_active_transition_tween = tw

	# 0 ~ 180ms：沉入 #04080D 纯黑底幕，120 ~ 700ms 心电亮线横扫全屏
	tw.tween_property(self, "_awakening_dark", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void:
		_awakening_ecg = 0.0
	).set_delay(0.12)
	tw.parallel().tween_property(self, "_awakening_ecg", 1.15, 0.58).set_delay(0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_ecg_monitor_beep()
	).set_delay(0.36)

	# 700ms 暗场峰值：无缝切换底层牌桌，心电余迹 80ms 淡出，触发冷白眩光与低通耳鸣呼吸声
	tw.tween_callback(func() -> void:
		_awakening_dark = 0.0
		_awakening_white_flash = 0.74
		if _sfx() != null:
			_sfx().play_anesthesia_focus_swell()
		_invoke_cb(on_switch_screen)
	)

	# 700 ~ 960ms（260ms）：第一次微睁窄缝
	tw.tween_property(self, "_awakening_eyelid", 0.62, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.42, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_ecg_alpha", 0.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 960 ~ 1140ms（180ms）：被病房顶灯白光晃眼本能畏光回缩
	tw.tween_property(self, "_awakening_eyelid", 0.78, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.48, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.40, 0.09).set_delay(0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	# 1140 ~ 1680ms（540ms）：彻底睁开清晰对焦
	tw.tween_property(self, "_awakening_eyelid", 0.0, 0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tw.tween_callback(func() -> void:
		_awakening_active = false
		_awakening_ecg = -1.0
		_awakening_ecg_alpha = 0.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_invoke_cb(on_finished)
		queue_redraw()
	)
	queue_redraw()


func _resolve_zone_radius(zone_key: String) -> int:
	if zone_key == "prompt_tray" or zone_key == "role_header":
		return 16
	if zone_key == "map_board":
		return 14
	if zone_key == "vital_sanity" or zone_key == "vital_bond":
		return 8
	if zone_key.begins_with("attr_"):
		return 6
	if zone_key.begins_with("res_") or zone_key.begins_with("track") or zone_key == "vital_exp" or zone_key == "personal_cards_bar" or zone_key == "score_capsule":
		return 10
	return 12


static func _is_hud_frosted_zone(zone_key: String) -> bool:
	if zone_key.begins_with("vital_") or zone_key.begins_with("res_") or zone_key.begins_with("attr_"):
		return true
	return zone_key == "tag_matrix" or zone_key == "personal_cards_bar"


static func _parent_res_zone_for_attr(zone_key: String) -> String:
	match zone_key:
		"attr_charm": return "res_trust"
		"attr_freedom": return "res_opp"
		"attr_scheme": return "res_hazard"
	return ""


## 设置当前处于未解锁状态的区域字典（桌面与顶栏独立模块采用 alpha 显影，左监控台局部子格采用底层白瓷浅雾盖板）
func set_locked_zone_masks(zone_rects: Dictionary) -> void:
	_ensure_zone_mask_canvas()
	_locked_zone_masks.clear()
	if zone_rects.is_empty():
		_zone_unlock_anims.clear()
	for raw_k in zone_rects.keys():
		var zk := String(raw_k)
		var val: Variant = zone_rects[raw_k]
		var r := Rect2()
		var rad := _resolve_zone_radius(zk)
		if typeof(val) == TYPE_RECT2:
			r = val as Rect2
		elif typeof(val) == TYPE_DICTIONARY:
			var vd := val as Dictionary
			r = vd.get("rect", DEFAULT_ZONE_RECTS.get(zk, Rect2()))
			rad = int(vd.get("radius", rad))
		_locked_zone_masks[zk] = {"rect": r, "radius": rad}
		for i in range(_zone_unlock_anims.size() - 1, -1, -1):
			if String(_zone_unlock_anims[i].get("key", "")) == zk:
				_zone_unlock_anims.remove_at(i)
	_queue_all_vfx_redraws()


## 动态刷新已锁定区域的实时全局矩形
func sync_locked_zone_rect(zone_key: String, global_rect: Rect2) -> void:
	if _locked_zone_masks.has(zone_key):
		var entry: Dictionary = _locked_zone_masks[zone_key]
		entry["rect"] = global_rect
	for anim in _zone_unlock_anims:
		if String(anim.get("key", "")) == zone_key:
			anim["rect"] = global_rect
	_queue_all_vfx_redraws()


func is_zone_locked(zone_key: String) -> bool:
	return _locked_zone_masks.has(zone_key)


func has_pending_zone_unlocks() -> bool:
	return not _zone_unlock_anims.is_empty()


func get_zone_reveal_alpha(zone_key: String) -> float:
	if _locked_zone_masks.has(zone_key):
		return 0.0
	for za in _zone_unlock_anims:
		if String(za.get("key", "")) == zone_key:
			var zt := float(za.get("t", 0.0))
			if zt <= 0.0:
				return 0.0
			var s_dur := maxf(0.01, float(za.get("scan_dur", 0.38)))
			if zt >= s_dur:
				return 1.0
			var raw_su := clampf(zt / s_dur, 0.0, 1.0)
			return _ease_cubic_in_out(raw_su) if bool(za.get("going_up", false)) else _ease_quart_in_out(raw_su)
	return 1.0


func get_locked_zone_keys() -> Array[String]:
	var out: Array[String] = []
	for k in _locked_zone_masks.keys():
		out.append(String(k))
	return out


## 动画 01B：按列表顺序（间隔 stagger_sec = 0.11s）执行亮青扫描光束自上沿滑至底边、白瓷浅雾消融 / 模块显影与金属滑轨解锁声
func play_zone_scan_unlock(
	zone_keys: Array,
	stagger_sec: float = 0.11,
	on_all_unlocked: Callable = Callable()
) -> void:
	if zone_keys.is_empty():
		_invoke_cb(on_all_unlocked)
		return
	if _is_headless():
		for raw_k in zone_keys:
			_locked_zone_masks.erase(String(raw_k))
		_invoke_cb(on_all_unlocked)
		_queue_all_vfx_redraws()
		return

	var valid_items: Array[Dictionary] = []
	for raw_k in zone_keys:
		var zk := String(raw_k)
		var rect := Rect2()
		var rad := _resolve_zone_radius(zk)
		if _locked_zone_masks.has(zk):
			var info: Dictionary = _locked_zone_masks[zk]
			rect = info.get("rect", Rect2())
			rad = int(info.get("radius", rad))
			_locked_zone_masks.erase(zk)
		elif DEFAULT_ZONE_RECTS.has(zk):
			rect = DEFAULT_ZONE_RECTS[zk]
		if rect.size.x > 2.0 and rect.size.y > 10.0:
			valid_items.append({"key": zk, "rect": rect, "radius": rad})

	if valid_items.is_empty():
		_invoke_cb(on_all_unlocked)
		_queue_all_vfx_redraws()
		return

	for idx in range(valid_items.size()):
		var it := valid_items[idx]
		var is_last := idx == valid_items.size() - 1
		_zone_unlock_anims.append({
			"key": String(it["key"]),
			"rect": it["rect"] as Rect2,
			"radius": int(it["radius"]),
			"idx": idx,
			"t": -float(idx) * maxf(0.0, stagger_sec),
			"scan_dur": 0.38,
			"total_dur": 0.46,
			"going_up": false,
			"sfx_played": false,
			"on_done": on_all_unlocked if is_last else Callable()
		})
	_queue_all_vfx_redraws()


# ==================== 动画 02：异能/信任飞入牌头与费用机械滚轮跳减 ====================

func _resolve_hud_res_box_rect(res_key: String) -> Rect2:
	if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_res_card_global_rect"):
		var r: Variant = hud_target.call("get_res_card_global_rect", res_key)
		if typeof(r) == TYPE_RECT2 and (r as Rect2).size.x > 4.0:
			return r as Rect2
	match res_key:
		"stamina": return Rect2(26.0, 327.0, 101.0, 110.0)
		"psy": return Rect2(132.0, 327.0, 101.0, 110.0)
		"trust": return Rect2(238.0, 327.0, 101.0, 110.0)
		"opp": return Rect2(26.0, 453.0, 101.0, 104.0)
		"clue": return Rect2(132.0, 453.0, 101.0, 104.0)
		"hazard": return Rect2(238.0, 453.0, 101.0, 104.0)
	return Rect2(132.0, 327.0, 101.0, 110.0)


func _resolve_hud_res_pos(res_key: String) -> Vector2:
	if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_res_slot_global_pos"):
		var p: Variant = hud_target.call("get_res_slot_global_pos", res_key)
		if typeof(p) == TYPE_VECTOR2:
			return p as Vector2
	return _resolve_hud_res_box_rect(res_key).get_center()


func _resolve_card_shield_pos(card_node: Control) -> Vector2:
	if card_node == null or not is_instance_valid(card_node):
		return Vector2(960.0, 780.0)
	if card_node.has_method("get_cost_shield_global_pos"):
		var p: Variant = card_node.call("get_cost_shield_global_pos")
		if typeof(p) == TYPE_VECTOR2:
			return p as Vector2
	return card_node.get_global_transform() * Vector2(20.5, 19.2)


## 动画 02：拿起或点选带异能/信任标志手牌时触发，每帧动态追踪移动中的牌头左上角费用盾坐标
func start_hand_card_offset_preview(
	card_node: Control,
	base_effective_cost: int,
	pay_plan: Dictionary,
	psy_rate: int = 2,
	trust_rate: int = 3
) -> void:
	clear_hand_card_offset_preview()
	if card_node == null or not is_instance_valid(card_node):
		return

	var psy_used := maxi(0, int(pay_plan.get("psy", 0)))
	var trust_used := maxi(0, int(pay_plan.get("trust", 0)))
	var total_units := psy_used + trust_used
	if total_units <= 0:
		return

	_offset_preview_active = true
	_offset_preview_card = card_node
	_offset_use_fallback_shield = not card_node.has_method("step_cost_roller_to")
	_offset_fallback_prev_cost = maxi(0, base_effective_cost)
	_offset_fallback_cur_cost = maxi(0, base_effective_cost)
	_offset_fallback_roll_t = 1.0
	_offset_fallback_bump_t = 1.0
	_offset_preview_zero_mint = false

	if psy_used > 0:
		_offset_preview_hud_rims.append({
			"rect": _resolve_hud_res_box_rect("psy"),
			"inner_col": Color("#F59E0B").lerp(Color("#A855F7"), 0.25),
			"halo_col": Color("#FBBF24")
		})
	if trust_used > 0:
		_offset_preview_hud_rims.append({
			"rect": _resolve_hud_res_box_rect("trust"),
			"inner_col": Color("#F59E0B").lerp(Color("#0EA5E9"), 0.25),
			"halo_col": Color("#FBBF24")
		})

	var final_cost := maxi(0, base_effective_cost - psy_used * maxi(1, psy_rate) - trust_used * maxi(1, trust_rate))
	if pay_plan.has("stamina"):
		final_cost = maxi(0, int(pay_plan.get("stamina", final_cost)))

	var unit_steps: Array[Dictionary] = []
	if total_units <= 6:
		var running := maxi(0, base_effective_cost)
		for i in range(psy_used):
			running = maxi(final_cost, running - maxi(1, psy_rate))
			unit_steps.append({"res_key": "psy", "target_cost": running})
		for j in range(trust_used):
			running = maxi(final_cost, running - maxi(1, trust_rate))
			unit_steps.append({"res_key": "trust", "target_cost": running})
		if not unit_steps.is_empty():
			unit_steps[unit_steps.size() - 1]["target_cost"] = final_cost
	else:
		var total_drop := maxi(0, base_effective_cost - final_cost)
		var running_m := maxi(0, base_effective_cost)
		for k in range(6):
			var rk_m := "psy" if (k * total_units < psy_used * 6) else "trust"
			var step_drop := int(round(float(total_drop) * float(k + 1) / 6.0)) - int(round(float(total_drop) * float(k) / 6.0))
			running_m = maxi(final_cost, running_m - step_drop)
			unit_steps.append({"res_key": rk_m, "target_cost": final_cost if k == 5 else running_m})

	var stagger := 0.095 if unit_steps.size() <= 3 else 0.065
	var db := _db()
	for idx in range(unit_steps.size()):
		var st := unit_steps[idx]
		var rk := String(st["res_key"])
		var tex: Texture2D = db.get_res_icon(rk) if db != null else null
		var col := Color("#A855F7") if rk == "psy" else Color("#0EA5E9")
		_offset_preview_chips.append({
			"res_key": rk,
			"tex": tex,
			"color": col,
			"p0": _resolve_hud_res_pos(rk),
			"lift_offset": Vector2(-24.0, -78.0 - float(idx) * 10.0),
			"step_idx": idx,
			"target_cost": int(st["target_cost"]),
			"t": -float(idx) * stagger,
			"dur": 0.240
		})
	queue_redraw()


## 松手取消选牌或卡牌已打出时清理左侧资源格呼吸金边与在途抵扣筹码
func clear_hand_card_offset_preview() -> void:
	_offset_preview_active = false
	_offset_preview_card = null
	_offset_preview_hud_rims.clear()
	_offset_preview_chips.clear()
	_offset_preview_zero_mint = false
	_offset_use_fallback_shield = false
	queue_redraw()


# ==================== 动画 03：绿、蓝、红三色牌差异化落地去向 ====================

## 动画 03A（绿牌，780ms）：飞抵中央绽开翠绿波纹 -> 化光分流钻入左侧属性/资源/标志格弹跳 -> 凝缩滑入已出绿牌叠
func play_green_card_resolution(
	card_def: Dictionary,
	from_pos: Vector2,
	stage_pos: Vector2,
	stream_targets: Array,
	stack_dest_pos: Vector2,
	on_stream_hit: Callable = Callable(),
	on_archived: Callable = Callable()
) -> void:
	if _is_headless():
		for idx in range(stream_targets.size()):
			_invoke_cb(on_stream_hit, idx, stream_targets[idx])
		_invoke_cb(on_archived)
		return

	var eff_stage := stage_pos if stage_pos != Vector2.ZERO else Vector2(clampf(from_pos.x, 680.0, 1420.0), 470.0)
	var eff_dest := stack_dest_pos
	if eff_dest == Vector2.ZERO:
		if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_personal_card_pill_global_pos"):
			eff_dest = hud_target.call("get_personal_card_pill_global_pos", "green")
		else:
			eff_dest = Vector2(144.0, 687.0)

	# 按 ① 属性增益 -> ② 资源/体征增益 -> ③ 非事件标志 排序
	var ordered_streams: Array[Dictionary] = []
	for tier: String in ["attr", "res_vital", "tag"]:
		for raw_item in stream_targets:
			if typeof(raw_item) != TYPE_DICTIONARY:
				continue
			var d := raw_item as Dictionary
			var kd := String(d.get("kind", "res"))
			var match_tier: bool = (
				(tier == "attr" and kd == "attr")
				or (tier == "res_vital" and (kd == "res" or kd == "vital"))
				or (tier == "tag" and kd != "attr" and kd != "res" and kd != "vital")
			)
			if match_tier:
				ordered_streams.append(d)

	_green_resolutions.append({
		"style": _resolve_card_vfx_style(card_def),
		"from_pos": from_pos,
		"ctrl_in": (from_pos + eff_stage) * 0.5 + Vector2(0.0, -84.0),
		"stage_pos": eff_stage,
		"stack_dest_pos": eff_dest,
		"streams": ordered_streams,
		"on_stream_hit": on_stream_hit,
		"on_archived": on_archived,
		"slapped": false,
		"streams_spawned": false,
		"t": 0.0,
		"dur": 0.780
	})
	queue_redraw()


## 动画 03B（蓝牌，740ms）：飞至槽位上方 -> 188x268 折叠变形为 172x108 深石板金属仪器板 -> 垂直落锁 -> 四角铆钉火花与顶边蓝监测光带
func play_blue_card_resolution(
	card_def: Dictionary,
	from_pos: Vector2,
	slot_center_pos: Vector2,
	tag_targets: Array,
	on_latched: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_latched)
		return

	var eff_slot := slot_center_pos if slot_center_pos != Vector2.ZERO else Vector2(490.0, 640.0)
	var hover_pos := eff_slot + Vector2(0.0, -34.0)
	_blue_resolutions.append({
		"style": _resolve_card_vfx_style(card_def),
		"from_pos": from_pos,
		"ctrl_in": (from_pos + hover_pos) * 0.5 + Vector2(0.0, -78.0),
		"hover_pos": hover_pos,
		"slot_pos": eff_slot,
		"tag_targets": tag_targets.duplicate(),
		"on_latched": on_latched,
		"fold_sfx_played": false,
		"latched_fired": false,
		"t": 0.0,
		"dur": 0.740
	})
	queue_redraw()


## 动画 03C（红牌，920ms）：蓄势重拍猩红双波纹微震 -> 原地 3D 余弦翻面露倒垂双叉树深红牌背 -> 滑入左侧已结算事件红胶囊 (290, 687)
func play_red_card_resolution(
	card_def: Dictionary,
	from_pos: Vector2,
	slam_pos: Vector2,
	settled_pill_pos: Vector2,
	on_slam_impact: Callable = Callable(),
	on_archived: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_slam_impact)
		_invoke_cb(on_archived)
		return

	var eff_slam := slam_pos if slam_pos != Vector2.ZERO else Vector2(1060.0, 430.0)
	var eff_pill := settled_pill_pos
	if eff_pill == Vector2.ZERO:
		if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_personal_card_pill_global_pos"):
			eff_pill = hud_target.call("get_personal_card_pill_global_pos", "red")
		else:
			eff_pill = Vector2(290.0, 687.0)

	_red_resolutions.append({
		"style": _resolve_card_vfx_style(card_def),
		"from_pos": from_pos,
		"lift_pos": from_pos + Vector2(0.0, -22.0),
		"slam_pos": eff_slam,
		"settled_pill_pos": eff_pill,
		"on_slam_impact": on_slam_impact,
		"on_archived": on_archived,
		"slap_fired": false,
		"impact_cb_fired": false,
		"flip_sfx_fired": false,
		"tuck_sfx_fired": false,
		"t": 0.0,
		"dur": 0.920
	})
	queue_redraw()


# ==================== 动画 04：在场蓝牌被动触发与多卡错峰和弦 ====================

## 动画 04：在场蓝牌被动触发，按左到右槽位顺序与 stagger_sec（5 张以上自动收紧至 0.090s）错峰奏出递进大九和弦
func play_blue_passive_chain(
	trigger_entries: Array,
	deck_pos: Vector2,
	stagger_sec: float = 0.105,
	on_each_trigger: Callable = Callable()
) -> void:
	if trigger_entries.is_empty():
		return
	if _is_headless():
		for idx in range(trigger_entries.size()):
			_invoke_cb(on_each_trigger, idx, trigger_entries[idx])
		return

	var sorted_entries: Array[Dictionary] = []
	for raw_e in trigger_entries:
		if typeof(raw_e) == TYPE_DICTIONARY:
			sorted_entries.append(raw_e as Dictionary)
	sorted_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector2 = a.get("blue_pos", Vector2.ZERO)
		var pb: Vector2 = b.get("blue_pos", Vector2.ZERO)
		if absf(pa.x - pb.x) > 4.0:
			return pa.x < pb.x
		return pa.y < pb.y
	)

	var eff_stagger := minf(stagger_sec, 0.090) if sorted_entries.size() >= 5 else maxf(0.04, stagger_sec)
	var eff_deck := deck_pos if deck_pos != Vector2.ZERO else Vector2(78.0, 941.0)
	var db := _db()

	for i in range(sorted_entries.size()):
		var entry := sorted_entries[i]
		var t_i := float(i) * eff_stagger
		var b_pos: Vector2 = entry.get("blue_pos", Vector2(490.0, 640.0))
		var trig_pos: Vector2 = entry.get("trigger_origin_pos", Vector2.ZERO)
		var tok_add := int(entry.get("token_added", 0))
		var tok_cur := int(entry.get("token_current", 0))
		var tok_max := int(entry.get("token_threshold", 0))
		var auto_draws: Array = entry.get("auto_draw_cards", [])
		var refunds: Array = entry.get("refund_chips", [])
		var is_auto_draw := not auto_draws.is_empty()

		# 1. 自身向上轻跳 -11px + 外框高光 + 递进大九和弦琶音
		_blue_hop_plates.append({
			"pos": b_pos,
			"combo_idx": i,
			"is_auto_draw": is_auto_draw,
			"entry": entry,
			"on_trigger": on_each_trigger,
			"started": false,
			"t": -t_i,
			"dur": 0.340
		})

		# 2. t_i + 20ms：连向触发源的纤细能量弧线
		if trig_pos != Vector2.ZERO and trig_pos.distance_to(b_pos) > 8.0:
			var span := trig_pos - b_pos
			var arc_lift := Vector2(span.y * 0.08, -absf(span.x) * 0.10 - 34.0)
			_synergy_tethers.append({
				"p0": b_pos,
				"p1": (b_pos + trig_pos) * 0.5 + arc_lift,
				"p2": trig_pos,
				"color": Color("#38BDF8"),
				"t": -(t_i + 0.020),
				"dur": 0.300
			})

		# 3. 分支 A（t_i + 80ms）：从该蓝牌原位直接向上蹦起筹码飞向左侧面板
		for r_idx in range(refunds.size()):
			var raw_rc: Variant = refunds[r_idx]
			if typeof(raw_rc) != TYPE_DICTIONARY:
				continue
			var rc := raw_rc as Dictionary
			var rk := String(rc.get("res_key", "stamina"))
			var delta_v := int(rc.get("delta", 1))
			if delta_v == 0:
				continue
			var dest_p: Vector2 = rc.get("to_pos", _resolve_hud_res_pos(rk))
			var chip_cnt := mini(absi(delta_v), 3)
			var tex: Texture2D = db.get_res_icon(rk) if db != null else null
			var col: Color = db.res_color(rk) if db != null else Color("#F59E0B")
			var cb_rc: Callable = rc.get("on_arrive", Callable())
			for ci in range(chip_cnt):
				_blue_refund_chips.append({
					"res_key": rk,
					"tex": tex,
					"color": col,
					"origin": b_pos + Vector2(float(ci - (chip_cnt - 1) * 0.5) * 10.0, 0.0),
					"to_pos": dest_p,
					"combo_idx": i,
					"is_last": ci == chip_cnt - 1,
					"on_arrive": cb_rc if ci == chip_cnt - 1 else Callable(),
					"t": -(t_i + 0.080 + float(r_idx) * 0.035 + float(ci) * 0.028),
					"dur": 0.360
				})

		# 4. 分支 B1（攒标未满）与 B2（满标化天蓝彗星流光直射抽牌堆飞出新牌）
		if is_auto_draw:
			_blue_token_flashes.append({
				"blue_pos": b_pos,
				"count": clampi(maxi(2, tok_max), 1, 5),
				"full_burst": true,
				"cur": tok_cur,
				"max": maxi(1, tok_max),
				"sfx_played": true,
				"t": -(t_i + 0.060),
				"dur": 0.140
			})
			_blue_comet_streams.append({
				"p0": b_pos + Vector2(-48.0, 34.0),
				"p1": (b_pos + eff_deck) * 0.5 + Vector2(-36.0, -52.0),
				"p2": eff_deck,
				"combo_idx": i,
				"auto_draws": auto_draws.duplicate(),
				"t": -(t_i + 0.200),
				"dur": 0.260
			})
		elif tok_add > 0:
			_blue_token_flashes.append({
				"blue_pos": b_pos,
				"slot_idx": clampi(maxi(0, tok_cur - 1), 0, 5),
				"full_burst": false,
				"cur": tok_cur,
				"max": maxi(1, tok_max),
				"sfx_played": false,
				"t": -(t_i + 0.060),
				"dur": 0.160
			})
	queue_redraw()


# ==================== 动画 05：入夜熄灯、条件回理智与六属性依次心脏搏动 ====================

func _resolve_default_attr_box_rect(res_key: String) -> Rect2:
	if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_attr_box_global_rect"):
		var attr_map := {
			"stamina": "physique",
			"psy": "compute",
			"trust": "charm",
			"opp": "freedom",
			"clue": "perception",
			"hazard": "scheme"
		}
		var ak := String(attr_map.get(res_key, res_key))
		var r: Variant = hud_target.call("get_attr_box_global_rect", ak)
		if typeof(r) == TYPE_RECT2 and (r as Rect2).size.x > 4.0:
			return r as Rect2
	match res_key:
		"stamina": return Rect2(31.0, 408.0, 95.0, 26.0)
		"psy": return Rect2(137.0, 408.0, 95.0, 26.0)
		"trust": return Rect2(243.0, 408.0, 95.0, 26.0)
		"opp": return Rect2(31.0, 525.0, 95.0, 25.0)
		"clue": return Rect2(137.0, 525.0, 95.0, 25.0)
		"hazard": return Rect2(243.0, 525.0, 95.0, 25.0)
	return Rect2(31.0, 408.0, 95.0, 26.0)


func _resolve_default_stock_num_pos(res_key: String) -> Vector2:
	if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_res_number_global_pos"):
		var p: Variant = hud_target.call("get_res_number_global_pos", res_key)
		if typeof(p) == TYPE_VECTOR2:
			return p as Vector2
	return _resolve_hud_res_pos(res_key) + Vector2(20.0, -14.0)


## 动画 05：顶灯熄灭切幽蓝夜色（左面板保持常亮） -> 仅当 unused_opp > 0 时化青绿微光入理智 -> 有效深色属性格依次双脉冲心脏搏动吐资源颗粒
func play_night_production_sequence(
	_from_day: int,
	_to_day: int,
	unused_opp: int,
	sanity_recovered: int,
	opp_slot_pos: Vector2,
	sanity_bar_pos: Vector2,
	exp_box_rect: Rect2,
	beat_entries: Array,
	on_dawn_reveal: Callable = Callable(),
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		night_blend = 0.0
		_invoke_cb(on_dawn_reveal)
		_invoke_cb(on_finished)
		return

	if _night_tween != null and _night_tween.is_valid():
		_night_tween.kill()

	mouse_filter = Control.MOUSE_FILTER_STOP
	hide_phase_banner()
	if _sfx() != null:
		_sfx().play_lights_out()

	var tw := create_tween()
	_night_tween = tw

	# 阶段 1（0 ~ 420ms）：模拟日光灯管断电微闪后沉入幽蓝夜色（左侧面板保持明亮）
	tw.tween_property(self, "night_blend", 0.28, 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "night_blend", 0.14, 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "night_blend", 0.94, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 阶段 2：闲置机会化光回理智（严格条件门控：unused_opp <= 0 或 sanity_recovered <= 0 时耗时 0ms 直接跳过）
	var has_sanity_wisp := (unused_opp > 0 and sanity_recovered > 0)
	var t_beat0 := 0.460
	if has_sanity_wisp:
		t_beat0 = 0.920
		var eff_opp := opp_slot_pos if opp_slot_pos != Vector2.ZERO else Vector2(82.0, 498.0)
		var eff_san := sanity_bar_pos if sanity_bar_pos != Vector2.ZERO else Vector2(242.0, 256.0)
		var wisp_cnt := mini(unused_opp, 4)
		for k in range(wisp_cnt):
			_sanity_wisps.append({
				"p0": eff_opp,
				"c1": eff_opp + Vector2(-22.0 + float(k) * 10.0, -90.0),
				"c2": eff_san + Vector2(-46.0 + float(k) * 12.0, 74.0),
				"p3": eff_san,
				"idx": k,
				"t": -(0.420 + float(k) * 0.055),
				"dur": 0.360
			})

	# 阶段 3：六个深色属性格自上而下依次双脉冲心脏搏动（过滤未解锁与 gain <= 0 的格，零空拍停顿）
	var active_beats: Array[Dictionary] = []
	for raw_b in beat_entries:
		if typeof(raw_b) != TYPE_DICTIONARY:
			continue
		var bd := raw_b as Dictionary
		if bool(bd.get("unlocked", true)) and int(bd.get("gain", 0)) > 0:
			active_beats.append(bd)

	var eff_exp_rect := exp_box_rect if exp_box_rect.size.x > 4.0 else Rect2(32.0, 240.0, 102.0, 70.0)
	var db := _db()

	for active_idx in range(active_beats.size()):
		var entry := active_beats[active_idx]
		var rk := String(entry.get("res_key", "stamina"))
		var gain := int(entry.get("gain", 1))
		var old_stock := int(entry.get("old_stock", 0))
		var new_stock := int(entry.get("new_stock", old_stock + gain))
		var attr_r: Rect2 = entry.get("attr_box_rect", Rect2())
		if attr_r.size.x <= 2.0:
			attr_r = _resolve_default_attr_box_rect(rk)
		var stock_p: Vector2 = entry.get("stock_num_pos", Vector2.ZERO)
		if stock_p == Vector2.ZERO:
			stock_p = _resolve_default_stock_num_pos(rk)
		var col: Color = db.res_color(rk) if db != null else Color("#F59E0B")
		var tex: Texture2D = db.get_res_icon(rk) if db != null else null
		var t_start := t_beat0 + float(active_idx) * 0.165
		var on_roll_cb: Callable = entry.get("on_stock_roll", Callable())

		_attr_heartbeats.append({
			"res_key": rk,
			"rect": attr_r,
			"exp_rect": eff_exp_rect if rk == "stamina" else Rect2(),
			"stock_pos": stock_p,
			"color": col,
			"active_idx": active_idx,
			"old_stock": old_stock,
			"new_stock": new_stock,
			"on_stock_roll": on_roll_cb,
			"pulse_sfx_fired": false,
			"roll_sfx_fired": false,
			"t": -t_start,
			"dur": 0.380
		})

		var p_cnt := clampi(gain, 1, 5)
		var emit_origin := Vector2(attr_r.get_center().x, attr_r.position.y)
		for pi in range(p_cnt):
			var spread_x := 0.0 if p_cnt == 1 else lerpf(-11.0, 11.0, float(pi) / float(p_cnt - 1))
			_night_prod_particles.append({
				"tex": tex,
				"color": col,
				"p0": emit_origin + Vector2(spread_x * 0.4, 0.0),
				"p1": emit_origin.lerp(stock_p, 0.45) + Vector2(spread_x, -12.0),
				"p2": stock_p,
				"t": -(t_start + 0.105 + float(pi) * 0.024),
				"dur": 0.165
			})

	# 阶段 4：末格搏动结束后 +180ms 起破晓恢复（历时 440ms）
	var t_dawn0 := (t_beat0 + 0.120) if active_beats.is_empty() else (t_beat0 + float(active_beats.size() - 1) * 0.165 + 0.380 + 0.180)
	var wait_before_dawn := maxf(0.02, t_dawn0 - 0.420)
	tw.tween_interval(wait_before_dawn)
	tw.tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_morning_chime()
	)
	tw.tween_property(self, "night_blend", 0.0, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_dawn_reveal)
	).set_delay(0.16)
	tw.tween_callback(func() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_invoke_cb(on_finished)
		queue_redraw()
	)
	queue_redraw()


# ==================== 动画 06：2.5 秒停顿纯白光迹虚影与三轨满格破门 ====================

## 动画 06A：注册或更新无字纯白光迹引导目标（"card_drag" | "point_pulse" | "none"）
func set_idle_guide_target(
	guide_kind: String,
	from_rect: Rect2 = Rect2(),
	to_pos: Vector2 = Vector2.ZERO,
	idle_delay_sec: float = 2.50
) -> void:
	if guide_kind != "card_drag" and guide_kind != "point_pulse":
		_idle_guide_kind = "none"
		_idle_elapsed = 0.0
		_idle_cycle_t = 0.0
		queue_redraw()
		return

	_idle_guide_kind = guide_kind
	_idle_from_rect = from_rect
	_idle_to_pos = to_pos if to_pos != Vector2.ZERO else Vector2(1148.0, 468.0)
	_idle_delay_standard = 2.50
	_idle_delay_current = maxf(0.10, idle_delay_sec)
	_idle_elapsed = 0.0
	_idle_cycle_t = 0.0
	queue_redraw()


## 动画 06B（局部冲击波，720ms）：日间刚推满三轨解锁【贴贴】但尚未进终局账单时触发
func play_tritrack_max_convergence_burst(
	route_pos: Vector2,
	auth_pos: Vector2,
	chaos_pos: Vector2,
	map_hub_pos: Vector2
) -> void:
	if _is_headless():
		return
	var r_pt := route_pos if route_pos != Vector2.ZERO else Vector2(528.0, 34.0)
	var a_pt := auth_pos if auth_pos != Vector2.ZERO else Vector2(842.0, 34.0)
	var c_pt := chaos_pos if chaos_pos != Vector2.ZERO else Vector2(1156.0, 34.0)
	var hub_pt := map_hub_pos if map_hub_pos != Vector2.ZERO else Vector2(1140.0, 297.0)
	if _sfx() != null:
		_sfx().play_tritrack_convergence_beam()
	_tritrack_bursts.append({
		"route_pos": r_pt,
		"auth_pos": a_pt,
		"chaos_pos": c_pt,
		"hub_pos": hub_pt,
		"shock_fired": false,
		"t": 0.0,
		"dur": 0.720
	})
	queue_redraw()


## 动画 06B（完整破门转场，总长 2640ms）：三轨光束汇聚冲击波 -> 纯白双叉树重型气密门合拢 -> 红锁转绿旋转弹开 -> 气压滑开与温暖晨光铺满
func play_three_track_breakout_door(
	route_pos: Vector2,
	auth_pos: Vector2,
	chaos_pos: Vector2,
	map_hub_pos: Vector2,
	on_reveal_endgame: Callable,
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_reveal_endgame)
		_invoke_cb(on_finished)
		return

	if _active_transition_tween != null and _active_transition_tween.is_valid():
		_active_transition_tween.kill()

	set_idle_guide_target("none")
	hide_phase_banner()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_breakout_active = true
	_breakout_door_close = 0.0
	_breakout_lock_green = 0.0
	_breakout_lock_rot = 0.0
	_breakout_bolt_retract = 0.0
	_breakout_lock_pulse = 0.0
	_breakout_seam_light = 0.0
	_breakout_dawn_flash = 0.0
	_breakout_steam_puffs.clear()

	# 0 ~ 720ms：三轨三色光束汇聚与中央银白冲击波
	play_tritrack_max_convergence_burst(route_pos, auth_pos, chaos_pos, map_hub_pos)

	var tw := create_tween()
	_active_transition_tween = tw

	# 640 ~ 1020ms（380ms）：纯白双叉树浮雕重型气密门从左右合拢咬合
	tw.tween_interval(0.64)
	tw.tween_property(self, "_breakout_door_close", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_airlock_seal_clank()
		trigger_shake(3.4, 0.14)
	).set_delay(0.36)

	# 1020 ~ 1180ms（160ms）：中央暗红锁蓄压微闪
	tw.tween_property(self, "_breakout_lock_pulse", 1.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_breakout_lock_pulse", 0.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	# 1180 ~ 1460ms（280ms）：红锁转翡翠绿 + 机械锁盘顺时针旋转 90 度 + 精钢锁舌弹退 22px
	tw.tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_airlock_green_unlatch()
	)
	tw.tween_property(self, "_breakout_lock_green", 1.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_breakout_lock_rot", PI * 0.5, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_breakout_bolt_retract", 22.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 1420ms（大门尚闭合时）在门后挂载终局因果力总分账单
	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_reveal_endgame)
	).set_delay(0.24)

	# 1460 ~ 2240ms：高压泄气滑开 + 通高暖金晨光窄缝 + 温暖地上晨光铺满全屏
	tw.tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_airlock_pneumatic_open()
		_spawn_airlock_steam_puffs()
	)
	tw.tween_property(self, "_breakout_seam_light", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_breakout_door_close", 0.0, 0.68).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_breakout_dawn_flash", 0.92, 0.58).set_delay(0.02).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_breakout_seam_light", 0.0, 0.34).set_delay(0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2060 ~ 2640ms（580ms）：满屏温暖晨光柔和消散，自然显露因果力账单
	tw.tween_property(self, "_breakout_dawn_flash", 0.0, 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_breakout_active = false
		_breakout_steam_puffs.clear()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_invoke_cb(on_finished)
		queue_redraw()
	)
	queue_redraw()


func _spawn_airlock_steam_puffs() -> void:
	_breakout_steam_puffs.clear()
	var cx := size.x * 0.5 if size.x > 10.0 else 960.0
	var vh := size.y if size.y > 10.0 else 1080.0
	for i in range(10):
		var py := lerpf(110.0, vh - 110.0, float(i) / 9.0)
		var dir_x := -1.0 if (i % 2 == 0) else 1.0
		_breakout_steam_puffs.append({
			"origin": Vector2(cx + dir_x * 6.0, py),
			"pos": Vector2(cx + dir_x * 6.0, py),
			"vel": Vector2(dir_x * randf_range(48.0, 96.0), randf_range(-28.0, 28.0)),
			"t": -float(i) * 0.018,
			"dur": 0.62,
			"u": 0.0
		})


# ==================== 新手序章十二步病房场景微演出统一入口与原子方法 ====================

## 三天十二步新手序章专属病房微演出统一调度入口
func play_tutorial_ward_vignette(
	step_num: int,
	context: Dictionary = {},
	on_vignette_ready: Callable = Callable()
) -> void:
	var phase := String(context.get("phase", "enter"))
	if _is_headless():
		match step_num:
			1:
				if phase != "passive_clue":
					var hz1: Array = context.get("unlock_zones", ["res_stamina", "res_psy", "res_clue"])
					play_zone_scan_unlock(hz1, 0.0)
			2:
				var hz2: Array = ["map_board", "track_route"] if bool(context.get("unlock_route_track", true)) else ["map_board"]
				play_zone_scan_unlock(hz2, 0.0)
			3:
				if context.has("on_inject_card"):
					_invoke_cb(context["on_inject_card"] as Callable)
				play_zone_scan_unlock(["blue_strip", "res_opp", "vital_bond"], 0.0)
			4:
				if phase != "lights_out":
					var hz4: Array = context.get("unlock_zones", [
						"attr_physique", "attr_compute", "attr_freedom", "attr_perception", "pass_turn_btn"
					])
					play_zone_scan_unlock(hz4, 0.0)
			5:
				if _locked_zone_masks.has("prompt_tray"):
					_locked_zone_masks.erase("prompt_tray")
			8:
				if phase != "shatter":
					var hz8: Array = context.get("unlock_zones", ["track_authority", "vital_sanity"])
					play_zone_scan_unlock(hz8, 0.0)
			9:
				if phase == "enter":
					var hz9: Array = context.get("unlock_zones", ["track_chaos", "personal_cards_bar"])
					play_zone_scan_unlock(hz9, 0.0)
			10:
				play_zone_scan_unlock(["tag_matrix"], 0.0)
			11:
				set_locked_zone_masks({})
			12:
				set_locked_zone_masks({})
				if context.has("on_reveal_endgame"):
					_invoke_cb(context["on_reveal_endgame"] as Callable)
		_invoke_cb(on_vignette_ready)
		return
	match step_num:
		1:
			if phase == "passive_clue":
				play_role_avatar_passive_clue(
					context.get("avatar_rect", Rect2(28.0, 86.0, 62.0, 62.0)),
					context.get("clue_slot_pos", _resolve_hud_res_pos("clue")),
					on_vignette_ready
				)
			elif bool(context.get("skip_awakening", false)):
				var z1: Array = context.get("unlock_zones", ["res_stamina", "res_psy", "res_clue"])
				play_zone_scan_unlock(z1, 0.08, on_vignette_ready)
			else:
				var on_sw: Callable = context.get("on_switch_screen", Callable())
				var z1_init: Array = context.get("unlock_zones", ["res_stamina", "res_psy", "res_clue"])
				play_hospital_awakening(on_sw, func() -> void:
					play_zone_scan_unlock(z1_init, 0.08, on_vignette_ready)
				)
		2:
			play_old_monitor_map_scan(
				context.get("map_rect", DEFAULT_ZONE_RECTS["map_board"]),
				bool(context.get("unlock_route_track", true)),
				on_vignette_ready
			)
		3:
			var cdef_s3: Dictionary = context.get("card_def", {})
			if cdef_s3.is_empty() and _db() != null:
				cdef_s3 = _db().cards_by_id.get("C48", {})
			play_wall_knock_sakura_card_glide(
				cdef_s3,
				context.get("card_dest_pos", Vector2(960.0, 882.0)),
				context.get("on_inject_card", Callable()),
				on_vignette_ready
			)
		4:
			if phase == "lights_out":
				play_tutorial_corridor_patrol_pre_night(on_vignette_ready)
			else:
				var z4: Array = context.get("unlock_zones", [
					"attr_physique", "attr_compute", "attr_freedom", "attr_perception", "pass_turn_btn"
				])
				play_zone_scan_unlock(z4, 0.09, on_vignette_ready)
		5:
			if _locked_zone_masks.has("prompt_tray"):
				_locked_zone_masks.erase("prompt_tray")
			play_dawn_window_cards_flip(
				context.get("card_nodes", []),
				context.get("card_defs", []),
				context.get("card_rects", []),
				on_vignette_ready
			)
		6:
			if phase == "ghost_preview":
				play_perception_ghost_clue_preview(
					context.get("attr_box_rect", _resolve_default_attr_box_rect("clue")),
					on_vignette_ready
				)
			elif phase == "passive_clue":
				play_role_avatar_passive_clue(
					context.get("avatar_rect", Rect2(28.0, 86.0, 62.0, 62.0)),
					context.get("clue_slot_pos", _resolve_hud_res_pos("clue")),
					on_vignette_ready
				)
			else:
				_play_step6_nurse_whisper_vignette(on_vignette_ready)
		7:
			if context.has("card_node") and context["card_node"] is Control:
				start_hand_card_offset_preview(
					context["card_node"] as Control,
					int(context.get("base_effective_cost", 4)),
					context.get("pay_plan", {"stamina": 0, "psy": 2, "trust": 0}),
					int(context.get("psy_rate", 2)),
					int(context.get("trust_rate", 3))
				)
			_invoke_cb(on_vignette_ready)
		8:
			if phase == "shatter":
				play_midring_lock_shatter(
					context.get("auth_origin_pos", Vector2(770.0, 44.0)),
					float(context.get("beam_delay_sec", 0.28)),
					on_vignette_ready
				)
			else:
				var z8: Array = context.get("unlock_zones", ["track_authority", "vital_sanity"])
				play_zone_scan_unlock(z8, 0.11)
				var gate_pos: Vector2 = context.get("gate_pos", Vector2(1018.0, 224.0))
				var map_c: Control = context.get("map_board", null) as Control
				if map_c != null and is_instance_valid(map_c) and not context.has("gate_pos") and map_c.has_method("get_node_global_pos"):
					gate_pos = map_c.call("get_node_global_pos", "m_nw")
				mount_midring_electronic_lock(
					gate_pos,
					map_c,
					context.get("sanity_rect", Rect2(138.0, 239.0, 208.0, 34.0))
				)
				var tw8 := _track_vignette_tween(create_tween())
				tw8.tween_interval(0.36)
				tw8.tween_callback(func() -> void: _invoke_cb(on_vignette_ready))
		9:
			if phase == "sanity_peel":
				play_sanity_peel_particles(
					context.get("sanity_rect", Rect2(138.0, 239.0, 208.0, 34.0)),
					float(context.get("fill_ratio", 0.58))
				)
				_invoke_cb(on_vignette_ready)
			else:
				var z9: Array = context.get("unlock_zones", ["track_chaos", "personal_cards_bar"])
				play_zone_scan_unlock(z9, 0.11)
				_play_step9_medical_cart_red_pulse(on_vignette_ready)
		10:
			var truth_p: Vector2 = context.get("truth_pos", Vector2.ZERO)
			if truth_p == Vector2.ZERO:
				if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("get_tag_slot_global_pos"):
					truth_p = hud_target.call("get_tag_slot_global_pos", "truth")
				else:
					truth_p = Vector2(51.0, 633.5)
			if _locked_zone_masks.has("tag_matrix"):
				play_zone_scan_unlock(["tag_matrix"], 0.08)
			play_truth_nails_and_req_flips(
				truth_p,
				context.get("card_nodes", []),
				context.get("eligible_card_indices", [0, 1, 3]),
				context.get("on_nail_hit", Callable()),
				on_vignette_ready
			)
		11:
			_play_step11_iron_gate_and_full_unlock(context, on_vignette_ready)
		12:
			if _sfx() != null:
				_sfx().set_tutorial_ambience_stage("silent", 0.60)
			play_three_track_breakout_door(
				context.get("route_pos", Vector2(528.0, 34.0)),
				context.get("auth_pos", Vector2(842.0, 34.0)),
				context.get("chaos_pos", Vector2(1156.0, 34.0)),
				context.get("map_hub_pos", Vector2(1140.0, 297.0)),
				context.get("on_reveal_endgame", Callable()),
				on_vignette_ready
			)
		_:
			_invoke_cb(on_vignette_ready)


## 序章第 1 / 6 步：单小林头像框缩放微闪并吐出 +1 翠绿线索筹码（零飘字）
func play_role_avatar_passive_clue(
	avatar_rect: Rect2 = Rect2(28.0, 86.0, 62.0, 62.0),
	clue_slot_pos: Vector2 = Vector2(187.5, 489.0),
	on_arrive: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_arrive)
		return
	if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("pulse_role_avatar"):
		hud_target.call("pulse_role_avatar")
	if _sfx() != null:
		_sfx().play_role_passive_glint()
	_avatar_pulses.append({
		"rect": avatar_rect,
		"t": 0.0,
		"dur": 0.280
	})
	spawn_chip_flight("clue", 1, avatar_rect.get_center(), clue_slot_pos, 0.0, on_arrive, "", false)


## 序章第 2 步：病房旧屏幕自下而上通电荧光扫描点亮医院平面图（680ms）
func play_old_monitor_map_scan(
	map_rect: Rect2 = Rect2(692.0, 78.0, 896.0, 438.0),
	unlock_route_track: bool = true,
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		_locked_zone_masks.erase("map_board")
		if unlock_route_track:
			_locked_zone_masks.erase("track_route")
		_invoke_cb(on_finished)
		return

	_locked_zone_masks.erase("map_board")
	_monitor_interlace_rect = map_rect
	_monitor_filament_alpha = 1.0
	if _sfx() != null:
		_sfx().play_old_monitor_boot()

	_zone_unlock_anims.append({
		"key": "map_board",
		"rect": map_rect,
		"radius": 14,
		"idx": 0,
		"t": -0.070,
		"scan_dur": 0.490,
		"total_dur": 0.610,
		"going_up": true,
		"sfx_played": true,
		"on_done": Callable()
	})

	var tw := _track_vignette_tween(create_tween())
	tw.tween_property(self, "_monitor_filament_alpha", 0.0, 0.14).set_delay(0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void:
		_monitor_interlace_timer = 0.180
		if unlock_route_track and _locked_zone_masks.has("track_route"):
			play_zone_scan_unlock(["track_route"], 0.0)
	).set_delay(0.52)
	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_finished)
	).set_delay(0.68)
	queue_redraw()


## 序章第 3 步：左墙三声闷响、右半平面三圈樱粉声波涟漪与《贴墙夜谈》S 曲线滑入手牌（1420ms）
func play_wall_knock_sakura_card_glide(
	card_def: Dictionary = {},
	card_dest_pos: Vector2 = Vector2(960.0, 882.0),
	on_inject_card: Callable = Callable(),
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_inject_card)
		_locked_zone_masks.erase("blue_strip")
		_locked_zone_masks.erase("res_opp")
		_locked_zone_masks.erase("vital_bond")
		_invoke_cb(on_finished)
		return

	var wall_origin := Vector2(376.0, 468.0)
	var knock_delays: Array[float] = [0.0, 0.310, 0.640]
	var ripple_specs := [
		{"col": Color("#F9A8D4"), "r0": 12.0, "r1": 210.0, "w0": 3.2, "a0": 0.78, "dur": 0.560, "dual": false},
		{"col": Color("#F472B6"), "r0": 14.0, "r1": 280.0, "w0": 3.6, "a0": 0.84, "dur": 0.620, "dual": false},
		{"col": Color("#EC4899"), "r0": 16.0, "r1": 380.0, "w0": 4.2, "a0": 0.90, "dur": 0.700, "dual": true}
	]

	var tw := _track_vignette_tween(create_tween())
	for k in range(3):
		var kd := knock_delays[k]
		var rspec: Dictionary = ripple_specs[k]
		var cap_k := k
		tw.parallel().tween_callback(func() -> void:
			if _sfx() != null:
				_sfx().play_wall_muffled_knock(cap_k)
			_wall_seam_glow = 1.0
			_wall_shudder_t = 0.090
			_wall_ripples.append({
				"origin": wall_origin,
				"color": rspec["col"] as Color,
				"r0": float(rspec["r0"]),
				"r1": float(rspec["r1"]),
				"w0": float(rspec["w0"]),
				"a0": float(rspec["a0"]),
				"dual": bool(rspec["dual"]),
				"t": 0.0,
				"dur": float(rspec["dur"])
			})
			queue_redraw()
		).set_delay(kd)

	# 760ms：注入《贴墙夜谈》并顺着第 3 圈樱粉涟漪滑入手牌，同步解锁蓝牌台、机会格与羁绊条
	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_inject_card)
		if _sfx() != null:
			_sfx().play_sakura_ripple_glide()
		var unlock_s3: Array = []
		for zk: String in ["blue_strip", "res_opp", "vital_bond"]:
			if _locked_zone_masks.has(zk):
				unlock_s3.append(zk)
		if not unlock_s3.is_empty():
			play_zone_scan_unlock(unlock_s3, 0.11)
		_sakura_glide_cards.append({
			"style": _resolve_card_vfx_style(card_def),
			"p0": Vector2(418.0, 468.0),
			"p1": Vector2(560.0, 520.0),
			"p2": card_dest_pos,
			"t": 0.0,
			"glide_dur": 0.580,
			"total_dur": 0.840
		})
		queue_redraw()
	).set_delay(0.760)

	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_finished)
	).set_delay(1.420)


## 序章第 4 步（熄灯前奏，840ms）：走廊看守四步巡逻脚步声与门缝暗影横掠，结束后无缝接动画 05
func play_tutorial_corridor_patrol_pre_night(on_lights_out: Callable = Callable()) -> void:
	if _is_headless():
		_invoke_cb(on_lights_out)
		return
	if _sfx() != null:
		_sfx().play_corridor_patrol_footsteps()
	_corridor_shadow_active = true
	_corridor_shadow_x = 1580.0
	_corridor_shadow_alpha = 0.0

	var tw := _track_vignette_tween(create_tween())
	tw.tween_property(self, "_corridor_shadow_alpha", 1.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_corridor_shadow_x", 480.0, 0.82).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_corridor_shadow_alpha", 0.0, 0.16).set_delay(0.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_corridor_shadow_active = false
		_invoke_cb(on_lights_out)
		queue_redraw()
	)
	queue_redraw()


## 序章第 5 步：高窗灰白梯形体积晨光束与四张候选牌依次余弦翻开（940ms）
func play_dawn_window_cards_flip(
	card_nodes: Array = [],
	card_defs: Array = [],
	card_rects: Array = [],
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_finished)
		return
	if _sfx() != null:
		_sfx().play_dawn_window_breeze()

	_dawn_shaft_alpha = 0.0
	_dawn_shaft_time = 0.0
	_dawn_flip_cards.clear()

	var count := maxi(card_nodes.size(), card_rects.size())
	for i in range(count):
		var cnode: Control = (card_nodes[i] as Control) if (i < card_nodes.size() and card_nodes[i] is Control) else null
		var crect := Rect2()
		if cnode != null and is_instance_valid(cnode):
			crect = cnode.get_global_rect()
			cnode.modulate.a = 0.0
		elif i < card_rects.size() and typeof(card_rects[i]) == TYPE_RECT2:
			crect = card_rects[i] as Rect2
		var cdef: Dictionary = (card_defs[i] as Dictionary) if (i < card_defs.size() and typeof(card_defs[i]) == TYPE_DICTIONARY) else {}
		if cdef.is_empty() and cnode != null and "card_def" in cnode:
			var raw_cd: Variant = cnode.get("card_def")
			if typeof(raw_cd) == TYPE_DICTIONARY:
				cdef = raw_cd as Dictionary
		if crect.size.x > 10.0:
			_dawn_flip_cards.append({
				"idx": i,
				"node": cnode,
				"rect": crect,
				"style": _resolve_card_vfx_style(cdef),
				"flip_start": 0.280 + float(i) * 0.095,
				"flip_dur": 0.240,
				"sfx_fired": false,
				"node_revealed": false,
				"t": 0.0
			})

	var tw := _track_vignette_tween(create_tween())
	tw.tween_property(self, "_dawn_shaft_alpha", 1.0, 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.18)
	tw.tween_property(self, "_dawn_shaft_alpha", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		for fc in _dawn_flip_cards:
			var cn: Control = fc.get("node", null) as Control
			if cn != null and is_instance_valid(cn):
				cn.modulate.a = 1.0
		_dawn_flip_cards.clear()
		_invoke_cb(on_finished)
		queue_redraw()
	)
	queue_redraw()


func clear_dawn_window_cards_flip() -> void:
	for fc in _dawn_flip_cards:
		var cn: Control = fc.get("node", null) as Control
		if cn != null and is_instance_valid(cn):
			cn.modulate.a = 1.0
	_dawn_flip_cards.clear()
	_dawn_shaft_alpha = 0.0
	queue_redraw()


func has_active_transient_card_fx() -> bool:
	return (
		not _green_resolutions.is_empty()
		or not _blue_resolutions.is_empty()
		or not _red_resolutions.is_empty()
		or not _flying_cards.is_empty()
		or not _draw_arc_cards.is_empty()
		or not _discard_flight_cards.is_empty()
		or not _dawn_flip_cards.is_empty()
		or not _sakura_glide_cards.is_empty()
		or not _truth_nails.is_empty()
		or not _req_flip_flashes.is_empty()
		or not _tritrack_bursts.is_empty()
		or _dawn_shaft_alpha > 0.01
	)


## 序章第 5 步交互联动：勾选候选牌时在牌底正下方 18px 处整齐排列 3 颗琥珀体力筹码，取消勾选飞回体力格
func set_morning_card_stamina_chips(
	card_id: String,
	selected: bool,
	card_bottom_center: Vector2,
	stamina_slot_pos: Vector2 = Vector2(82.0, 366.0),
	chip_count: int = 3
) -> void:
	if card_id.is_empty() or _is_headless():
		return
	var db := _db()
	var tex: Texture2D = db.get_res_icon("stamina") if db != null else null
	var col := Color("#F59E0B")
	var eff_cnt := clampi(chip_count, 1, 5)

	if selected:
		var chips: Array[Dictionary] = []
		for i in range(eff_cnt):
			var dx := (float(i) - float(eff_cnt - 1) * 0.5) * 22.0
			var dest := card_bottom_center + Vector2(dx, 18.0)
			chips.append({
				"tex": tex,
				"color": col,
				"p0": stamina_slot_pos,
				"p1": (stamina_slot_pos + dest) * 0.5 + Vector2(0.0, -54.0),
				"p2": dest,
				"t": -float(i) * 0.028,
				"dur": 0.220,
				"returning": false
			})
		_morning_parked_chips[card_id] = chips
	else:
		if not _morning_parked_chips.has(card_id):
			return
		var old_chips: Array = _morning_parked_chips[card_id]
		_morning_parked_chips.erase(card_id)
		for i in range(old_chips.size()):
			var oc: Dictionary = old_chips[i]
			var cur_p: Vector2 = oc.get("p2", card_bottom_center)
			spawn_chip_flight("stamina", 1, cur_p, stamina_slot_pos, float(i) * 0.025, Callable(), "", false)
	queue_redraw()


## 序章第 5 步点击【购买】确认后：牌底排好的体力筹码原位化作琥珀金光点消散（180ms）
func consume_morning_parked_stamina_chips(dissolve: bool = true) -> void:
	if dissolve and not _is_headless():
		for cid in _morning_parked_chips.keys():
			var arr: Array = _morning_parked_chips[cid]
			for item in arr:
				var cd: Dictionary = item
				var p: Vector2 = cd.get("p2", Vector2.ZERO)
				for si in range(4):
					var ang := float(si) * (TAU / 4.0) + randf_range(-0.3, 0.3)
					_morning_dissolve_sparks.append({
						"pos": p,
						"vel": Vector2(cos(ang), sin(ang)) * randf_range(34.0, 68.0) + Vector2(0.0, -18.0),
						"t": 0.0,
						"dur": 0.180
					})
	_morning_parked_chips.clear()
	queue_redraw()


func _play_step6_nurse_whisper_vignette(on_finished: Callable) -> void:
	_listening_dark_alpha = 0.0
	var tw := _track_vignette_tween(create_tween())
	tw.tween_property(self, "_listening_dark_alpha", 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_corridor_nurse_whisper()
	).set_delay(0.08)
	tw.tween_interval(0.54)
	tw.tween_property(self, "_listening_dark_alpha", 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_finished)
	)
	queue_redraw()


## 序章第 6 步：感知深色盒顶边虚放两颗半透明线索图标上飘再倒退缩回（580ms，画面内零文字）
func play_perception_ghost_clue_preview(
	attr_box_rect: Rect2 = Rect2(142.0, 525.0, 91.0, 25.0),
	on_done: Callable = Callable()
) -> void:
	if _is_headless():
		_invoke_cb(on_done)
		return
	var db := _db()
	var tex: Texture2D = db.get_res_icon("clue") if db != null else null
	var top_c := Vector2(attr_box_rect.get_center().x, attr_box_rect.position.y)
	_ghost_clue_previews.append({
		"tex": tex,
		"box_rect": attr_box_rect,
		"origin": top_c,
		"on_done": on_done,
		"retract_sfx_fired": false,
		"t": 0.0,
		"dur": 0.625
	})
	queue_redraw()


## 序章第 8 步：在中环入口挂载暗红电子挂锁与细微红电流，并联动左侧理智条红边同频呼吸
func mount_midring_electronic_lock(
	gate_pos: Vector2,
	map_ctrl: Control = null,
	sanity_rect: Rect2 = Rect2(138.0, 239.0, 208.0, 34.0)
) -> void:
	_midring_lock_active = true
	_midring_lock_pos = gate_pos
	_midring_lock_alpha = 1.0
	_midring_lock_arc_alpha = 1.0
	_midring_lock_shackle_u = 0.0
	_midring_lock_arc_timer = 0.0
	_midring_lock_zap_timer = 0.12
	_midring_sanity_rect = sanity_rect
	_midring_sanity_rim_weight = 1.0
	_midring_sanity_soothe_alpha = 0.0
	_refresh_midring_electric_arcs()

	if map_ctrl != null and is_instance_valid(map_ctrl):
		_midring_lock_map_ctrl = map_ctrl
		var local_piv := gate_pos - map_ctrl.global_position
		map_ctrl.pivot_offset = Vector2(
			clampf(local_piv.x, 0.0, maxf(1.0, map_ctrl.size.x)),
			clampf(local_piv.y, 0.0, maxf(1.0, map_ctrl.size.y))
		)
		var tw := _track_vignette_tween(create_tween())
		tw.tween_property(map_ctrl, "scale", Vector2(1.035, 1.035), 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _refresh_midring_electric_arcs() -> void:
	_midring_lock_arcs.clear()
	for ai in range(3):
		var base_ang := float(ai) * (TAU / 3.0) + randf_range(-0.35, 0.35)
		var pts := PackedVector2Array()
		for si in range(6):
			var ang := base_ang + (float(si) - 2.5) * 0.21
			var rad := randf_range(18.0, 26.0)
			pts.append(_midring_lock_pos + Vector2(cos(ang), sin(ang)) * rad)
		_midring_lock_arcs.append(pts)


## 序章第 8 步：顶部权限轨射出高能冷蓝光束击碎中环暗红电子锁，红电流与理智条红边同步彻底熄灭
func play_midring_lock_shatter(
	auth_origin_pos: Vector2 = Vector2(770.0, 44.0),
	beam_delay_sec: float = 0.28,
	on_shattered: Callable = Callable()
) -> void:
	if _is_headless():
		clear_midring_electronic_lock()
		_invoke_cb(on_shattered)
		return

	var target_pt := _midring_lock_pos if _midring_lock_pos != Vector2.ZERO else Vector2(1018.0, 224.0)
	_midring_laser_beams.append({
		"from_pos": auth_origin_pos,
		"to_pos": target_pt,
		"t": -maxf(0.0, beam_delay_sec),
		"dur": 0.190
	})

	var impact_delay := maxf(0.0, beam_delay_sec) + 0.190
	var tw := _track_vignette_tween(create_tween())
	tw.tween_interval(impact_delay)
	tw.tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_electronic_lock_shatter()
		spawn_ripple(target_pt, Color("#60A5FA"), 72.0, 0.29, 3.2)
		_midring_sanity_soothe_alpha = 1.0
		for si in range(8):
			var ang := float(si) * (TAU / 8.0) + randf_range(-0.24, 0.24)
			var spd := randf_range(75.0, 140.0)
			_midring_shatter_shards.append({
				"pos": target_pt + Vector2(cos(ang), sin(ang)) * 6.0,
				"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0.0, -38.0),
				"rot": randf_range(0.0, TAU),
				"vrot": randf_range(-9.0, 9.0),
				"rad": randf_range(3.2, 5.6),
				"t": 0.0,
				"dur": 0.240
			})
	)
	tw.tween_property(self, "_midring_lock_shackle_u", 1.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_midring_lock_arc_alpha", 0.0, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_midring_sanity_rim_weight", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_midring_sanity_soothe_alpha", 0.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _midring_lock_map_ctrl != null and is_instance_valid(_midring_lock_map_ctrl):
		tw.parallel().tween_property(_midring_lock_map_ctrl, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_midring_lock_alpha", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		clear_midring_electronic_lock()
		_invoke_cb(on_shattered)
	)
	queue_redraw()


func clear_midring_electronic_lock() -> void:
	_midring_lock_active = false
	_midring_lock_alpha = 0.0
	_midring_lock_arc_alpha = 0.0
	_midring_lock_shackle_u = 0.0
	_midring_sanity_rim_weight = 0.0
	_midring_sanity_soothe_alpha = 0.0
	_midring_lock_arcs.clear()
	if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("set_sanity_warning_rim"):
		hud_target.call("set_sanity_warning_rim", 0.0)
	if _midring_lock_map_ctrl != null and is_instance_valid(_midring_lock_map_ctrl):
		_midring_lock_map_ctrl.scale = Vector2.ONE
	_midring_lock_map_ctrl = null
	queue_redraw()


func _play_step9_medical_cart_red_pulse(on_finished: Callable) -> void:
	if _sfx() != null:
		_sfx().play_distant_medical_cart_roll()
	var tw := _track_vignette_tween(create_tween())
	# 第 1 闪：0 ~ 220ms 升至 0.62，220 ~ 520ms 回落至 0.08
	tw.tween_property(self, "chaos_pulse", 0.62, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_alert_edge_red_alpha", 0.62, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "chaos_pulse", 0.08, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_alert_edge_red_alpha", 0.08, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 第 2 闪：540 ~ 760ms 升至 0.68，760 ~ 1140ms 缓消归零
	tw.tween_interval(0.02)
	tw.tween_property(self, "chaos_pulse", 0.68, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_alert_edge_red_alpha", 0.68, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "chaos_pulse", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_alert_edge_red_alpha", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_invoke_cb(on_finished)
	)
	queue_redraw()


## 序章第 9 步：消耗理智时从理智条末端剥落 6 颗细碎白光微粒轻坠消融
func play_sanity_peel_particles(
	sanity_bar_rect: Rect2 = Rect2(138.0, 239.0, 208.0, 34.0),
	fill_ratio: float = 0.58
) -> void:
	if _is_headless():
		return
	if _sfx() != null:
		_sfx().play_sanity_peel_shimmer()
	var tip_x := lerpf(sanity_bar_rect.position.x + 24.0, sanity_bar_rect.end.x - 12.0, clampf(fill_ratio, 0.1, 0.95))
	var base_y := sanity_bar_rect.get_center().y
	for i in range(6):
		var col := Color("#F1F5F9") if (i % 2 == 0) else Color("#99F6E4")
		_sanity_peel_motes.append({
			"origin": Vector2(tip_x + randf_range(-10.0, 8.0), base_y + randf_range(-5.0, 6.0)),
			"drift_x": randf_range(-12.0, 12.0),
			"drop_y": randf_range(18.0, 34.0),
			"rad": randf_range(2.2, 3.6),
			"color": col,
			"t": -float(i) * 0.022,
			"dur": 0.380
		})
	queue_redraw()


## 序章第 10 步：三枚真相标志依次钉入点亮 + 达标候选牌灰条件格依次翻成翡翠绿勾（1140ms）
func play_truth_nails_and_req_flips(
	truth_pos: Vector2 = Vector2(51.0, 633.5),
	card_nodes: Array = [],
	eligible_indices: Array = [0, 1, 3],
	on_nail_hit: Callable = Callable(),
	on_finished: Callable = Callable()
) -> void:
	if _is_headless():
		for k in range(3):
			_invoke_cb(on_nail_hit, k + 1)
		_invoke_cb(on_finished)
		return

	# 初始帧将全部候选牌条件条置为冷灰未激活态
	for raw_cn in card_nodes:
		if raw_cn is Control and is_instance_valid(raw_cn):
			var cn := raw_cn as Control
			if cn.has_method("set_req_chip_locked_grey_override"):
				cn.call("set_req_chip_locked_grey_override", true)

	var db := _db()
	var truth_tex: Texture2D = db.get_tag_icon("truth") if db != null else null
	for k in range(3):
		_truth_nails.append({
			"tex": truth_tex,
			"target_pos": truth_pos,
			"nail_idx": k,
			"on_hit": on_nail_hit,
			"hit_fired": false,
			"t": -(0.120 + float(k) * 0.180),
			"fall_dur": 0.110,
			"total_dur": 0.240
		})

	var tw := _track_vignette_tween(create_tween())
	# 560ms：冰蓝共鸣流光从真相格掠向选牌托盘
	tw.parallel().tween_callback(func() -> void:
		var tray_target := Vector2(620.0, 352.0)
		if not card_nodes.is_empty() and card_nodes[0] is Control and is_instance_valid(card_nodes[0]):
			tray_target = (card_nodes[0] as Control).get_global_rect().get_center()
		spawn_synergy_tether(truth_pos, tray_target, Color("#38BDF8"), 0.28)
	).set_delay(0.560)

	# 620 / 730 / 840ms：满足 3 真相门槛的候选牌条件条依次纵向 3D 翻出翡翠绿勾
	for flip_i in range(eligible_indices.size()):
		var c_idx := int(eligible_indices[flip_i])
		var cap_flip := flip_i
		var cap_cidx := c_idx
		tw.parallel().tween_callback(func() -> void:
			if _sfx() != null:
				_sfx().play_req_check_flip(cap_flip)
			var req_r := Rect2(560.0 + float(cap_cidx) * 280.0, 412.0, 172.0, 23.5)
			if cap_cidx >= 0 and cap_cidx < card_nodes.size() and card_nodes[cap_cidx] is Control and is_instance_valid(card_nodes[cap_cidx]):
				var cn := card_nodes[cap_cidx] as Control
				if cn.has_method("set_req_chip_locked_grey_override"):
					cn.call("set_req_chip_locked_grey_override", false)
				if cn.has_method("play_req_chip_green_flip"):
					cn.call("play_req_chip_green_flip")
				if cn.has_method("get_req_chip_global_rect"):
					req_r = cn.call("get_req_chip_global_rect")
				else:
					var gp := cn.get_global_transform() * Vector2(8.0, 104.5)
					req_r = Rect2(gp, Vector2(172.0 * cn.scale.x, 23.5 * cn.scale.y))
			_req_flip_flashes.append({
				"rect": req_r,
				"t": 0.0,
				"dur": 0.240
			})
			queue_redraw()
		).set_delay(0.620 + float(flip_i) * 0.110)

	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_finished)
	).set_delay(1.140)
	queue_redraw()


func _play_step11_iron_gate_and_full_unlock(context: Dictionary, on_finished: Callable) -> void:
	var rem_keys: Array = context.get("unlock_zones", [])
	if rem_keys.is_empty():
		for k in _locked_zone_masks.keys():
			rem_keys.append(String(k))
		for std_k: String in ["std_action_strip", "deck_discard_pod", "res_trust", "res_hazard", "score_capsule"]:
			if _locked_zone_masks.has(std_k) and not rem_keys.has(std_k):
				rem_keys.append(std_k)
	if not rem_keys.is_empty():
		play_zone_scan_unlock(rem_keys, 0.08)

	if _sfx() != null:
		_sfx().play_distant_iron_gate_echo()
	trigger_shake(1.5, 0.18)

	var tw := _track_vignette_tween(create_tween())
	tw.tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().set_tutorial_ambience_stage("chain_pulse", 0.85)
	).set_delay(0.300)
	tw.tween_callback(func() -> void:
		_invoke_cb(on_finished)
	).set_delay(0.360)


# ==================== 既有通用转场、飞行卡牌、筹码与飘字兼容接口 ====================

func play_ward_door_transition(day_num: int, on_switch_to_board: Callable, on_finished: Callable = Callable(), show_banner: bool = true) -> void:
	if _is_headless():
		_invoke_cb(on_switch_to_board)
		_invoke_cb(on_finished)
		return
	_door_active = true
	_door_close_ratio = 0.0
	_scan_ring_progress = -1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _sfx() != null:
		_sfx().play_stamp()

	var tw := create_tween()
	_active_transition_tween = tw
	tw.tween_property(self, "_door_close_ratio", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_invoke_cb(on_switch_to_board)
		if _sfx() != null:
			_sfx().play_morning_chime()
		_scan_ring_progress = 0.0
	)
	tw.tween_interval(0.10)
	tw.tween_property(self, "_door_close_ratio", 0.0, 0.46).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_scan_ring_progress", 1.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_door_active = false
		_scan_ring_progress = -1.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if show_banner:
			show_phase_banner("第 %d 天 · 日间阶段" % day_num, "", false, 0.90)
		_invoke_cb(on_finished)
		queue_redraw()
	)


func play_endgame_curtain(escaped: bool, on_reveal: Callable) -> void:
	if _is_headless():
		_invoke_cb(on_reveal)
		return
	_awakening_active = true
	_awakening_eyelid = 0.0
	_awakening_ecg = -1.0
	_awakening_ecg_alpha = 0.0
	_awakening_dark = 0.0
	_awakening_white_flash = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _sfx() != null:
		if escaped:
			_sfx().play_morning_chime()
		else:
			_sfx().play_chaos_alarm()
	var tw := create_tween()
	_active_transition_tween = tw
	if escaped:
		tw.tween_property(self, "_awakening_white_flash", 0.92, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(self, "_awakening_dark", 0.94, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_invoke_cb(on_reveal)
	)
	tw.tween_property(self, "_awakening_white_flash", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_dark", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_awakening_active = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()
	)


func set_drag_drop_zone(_active: bool, _card_title: String = "", _cost_hint: String = "", _in_play: bool = false, _in_shred: bool = false) -> void:
	_drag_zone_active = false


func trigger_shake(amplitude: float = 4.5, duration: float = 0.22) -> void:
	_shake_amp = maxf(_shake_amp, amplitude)
	_shake_duration = maxf(duration, 0.05)
	_shake_time = _shake_duration


func flash_chaos_alarm(intensity: float = 0.85) -> void:
	chaos_pulse = intensity
	var tw := create_tween()
	tw.tween_property(self, "chaos_pulse", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func spawn_ripple(pos: Vector2, color: Color, max_radius: float = 95.0, duration: float = 0.42, start_width: float = 3.6) -> void:
	_ripples.append({
		"pos": pos,
		"color": color,
		"max_r": max_radius,
		"start_w": start_width,
		"t": 0.0,
		"dur": duration
	})
	queue_redraw()


func _resolve_card_vfx_style(card_def: Dictionary) -> Dictionary:
	var db := _db()
	var has_def := not card_def.is_empty()
	var ctype := String(card_def.get("type", "green")) if has_def else "back"
	var tags: Array = card_def.get("tags", []) if has_def else []
	var art: Texture2D = db.get_card_art(tags, ctype) if (has_def and db != null) else null
	var primary_tag := String(tags[0]) if (has_def and not tags.is_empty()) else ""
	var tag_ic: Texture2D = db.get_tag_icon(primary_tag) if (db != null and not primary_tag.is_empty()) else null
	var col := Color("#3B82B6")
	if ctype == "green":
		col = GameDBType.COL_GREEN_CARD
	elif ctype == "blue":
		col = Color("#0EA5E9")
	elif ctype == "red":
		col = GameDBType.COL_RED_CARD
	var vp_num := 0
	if has_def:
		var vp_raw: Variant = card_def.get("vp", card_def.get("victoryPoints", 0))
		if typeof(vp_raw) == TYPE_INT or typeof(vp_raw) == TYPE_FLOAT:
			vp_num = int(vp_raw)
		elif typeof(vp_raw) == TYPE_DICTIONARY:
			vp_num = int((vp_raw as Dictionary).get("fixed", 0))
	return {
		"has_def": has_def,
		"name": String(card_def.get("name", "")) if has_def else "",
		"cost": int(card_def.get("cost", 0)) if has_def else 0,
		"vp": vp_num,
		"type": ctype,
		"color": col,
		"art": art,
		"tag_icon": tag_ic
	}


func spawn_card_draw_arc(card_def: Dictionary, from_pos: Vector2, to_pos: Vector2, on_arrive: Callable = Callable(), delay: float = 0.0) -> void:
	var st := _resolve_card_vfx_style(card_def)
	var launch_now := delay <= 0.0
	if launch_now:
		spawn_ripple(from_pos, Color("#7DD3FC"), 64.0, 0.34, 2.2)
		spawn_ripple(from_pos, Color("#38BDF8"), 38.0, 0.24, 1.5)
	_draw_arc_cards.append({
		"has_def": bool(st["has_def"]),
		"name": String(st["name"]),
		"cost": int(st["cost"]),
		"vp": int(st["vp"]),
		"type": String(st["type"]),
		"color": st["color"] as Color,
		"art": st["art"],
		"tag_icon": st["tag_icon"],
		"p0": from_pos,
		"p1": (from_pos + to_pos) * 0.5 + Vector2(0.0, -108.0),
		"p2": to_pos,
		"t": -delay,
		"dur": 0.44,
		"launched": launch_now,
		"on_arrive": on_arrive
	})
	queue_redraw()


func spawn_card_discard_flight(card_def: Dictionary, from_pos: Vector2, to_pos: Vector2, on_arrive: Callable = Callable(), delay: float = 0.0) -> void:
	var st := _resolve_card_vfx_style(card_def)
	var launch_now := delay <= 0.0
	if launch_now and _sfx() != null:
		_sfx().play_card_discard_slide(0)
	_discard_flight_cards.append({
		"has_def": bool(st["has_def"]),
		"type": String(st["type"]),
		"color": st["color"] as Color,
		"art": st["art"],
		"from_pos": from_pos,
		"to_pos": to_pos,
		"t": -delay,
		"dur": 0.48,
		"launched": launch_now,
		"on_arrive": on_arrive
	})
	queue_redraw()


func _eval_discard_trajectory(from_pos: Vector2, to_pos: Vector2, u: float) -> Dictionary:
	var clamped_u := clampf(u, 0.0, 1.0)
	var lift_peak := from_pos + Vector2(0.0, -76.0)
	var lift_split := 0.28
	if clamped_u <= lift_split:
		var lu := clamped_u / lift_split
		var ease_lift := 1.0 - pow(1.0 - lu, 2.2)
		return {
			"pos": from_pos.lerp(lift_peak, ease_lift),
			"scale": lerpf(0.94, 1.02, ease_lift)
		}
	var au := (clamped_u - lift_split) / (1.0 - lift_split)
	var ease_arc := au * au * (3.0 - 2.0 * au)
	var ctrl := lift_peak.lerp(to_pos, 0.46) + Vector2(0.0, -64.0)
	var pos := lift_peak.bezier_interpolate(lift_peak, ctrl, to_pos, ease_arc)
	return {
		"pos": pos,
		"scale": lerpf(1.02, 0.58, ease_arc)
	}


func spawn_card_flight(card_def: Dictionary, from_pos: Vector2, to_pos: Vector2, on_arrive: Callable = Callable(), delay: float = 0.0) -> void:
	var st := _resolve_card_vfx_style(card_def)
	_flying_cards.append({
		"name": String(st["name"]),
		"cost": int(st["cost"]),
		"vp": int(st["vp"]),
		"type": String(st["type"]),
		"color": st["color"] as Color,
		"art": st["art"],
		"tag_icon": st["tag_icon"],
		"p0": from_pos,
		"p1": (from_pos + to_pos) * 0.5 + Vector2(0.0, -94.0),
		"p2": to_pos,
		"t": -delay,
		"dur": 0.44,
		"on_arrive": on_arrive
	})
	queue_redraw()


func spawn_card_play_burst(pos: Vector2, card_type: String) -> void:
	match card_type:
		"blue":
			spawn_ripple(pos, Color("#1E3A8A"), 88.0, 0.34, 3.2)
			spawn_ripple(pos, Color("#38BDF8"), 128.0, 0.46, 3.8)
			_card_impacts.append({"kind": "blue", "pos": pos, "t": 0.0, "dur": 0.32})
			trigger_shake(3.2, 0.16)
		"red":
			spawn_ripple(pos, Color("#E11D48"), 180.0, 0.54, 4.8)
			spawn_ripple(pos, Color("#FB7185"), 116.0, 0.36, 3.4)
			_card_impacts.append({"kind": "red", "pos": pos, "t": 0.0, "dur": 0.42})
			flash_chaos_alarm(0.72)
			trigger_shake(6.0, 0.28)
		_:
			spawn_ripple(pos, Color("#10B981"), 116.0, 0.42, 3.4)
			spawn_ripple(pos, Color("#34D399"), 72.0, 0.28, 2.4)
			_card_impacts.append({"kind": "green", "pos": pos, "t": 0.0, "dur": 0.36})
			trigger_shake(2.5, 0.14)
	queue_redraw()


func spawn_synergy_tether(from_pos: Vector2, to_pos: Vector2, color: Color = Color("#38BDF8"), duration: float = 0.42) -> void:
	var span := to_pos - from_pos
	var arc_lift := Vector2(span.y * 0.10, -absf(span.x) * 0.12 - 36.0)
	var ctrl := (from_pos + to_pos) * 0.5 + arc_lift
	_synergy_tethers.append({
		"p0": from_pos,
		"p1": ctrl,
		"p2": to_pos,
		"color": color,
		"t": 0.0,
		"dur": maxf(0.12, duration)
	})
	queue_redraw()


func spawn_blue_trigger_flare(pos: Vector2, color: Color = Color("#38BDF8")) -> void:
	_blue_flares.append({
		"pos": pos,
		"color": color,
		"t": 0.0,
		"dur": 0.44
	})
	spawn_ripple(pos, color, 118.0, 0.40, 2.8)
	queue_redraw()


func _parse_signed_delta_text(txt: String) -> Dictionary:
	var s := txt.strip_edges()
	if s.length() < 2:
		return {"valid": false}
	var sign_ch := s.substr(0, 1)
	if sign_ch != "+" and sign_ch != "-":
		return {"valid": false}
	var idx := 1
	while idx < s.length():
		var code := s.unicode_at(idx)
		if code >= 48 and code <= 57:
			idx += 1
		else:
			break
	if idx <= 1:
		return {"valid": false}
	var num_val := int(s.substr(1, idx - 1))
	if num_val <= 0:
		return {"valid": false}
	var suffix := s.substr(idx)
	if suffix.strip_edges().is_empty():
		return {"valid": false}
	return {
		"valid": true,
		"sign": 1 if sign_ch == "+" else -1,
		"amount": num_val,
		"suffix": suffix
	}


func _try_merge_signed_delta_texts(old_txt: String, new_txt: String) -> String:
	var p_old := _parse_signed_delta_text(old_txt)
	var p_new := _parse_signed_delta_text(new_txt)
	if not bool(p_old.get("valid", false)) or not bool(p_new.get("valid", false)):
		return ""
	if int(p_old["sign"]) != int(p_new["sign"]) or String(p_old["suffix"]) != String(p_new["suffix"]):
		return ""
	var total_amt := int(p_old["amount"]) + int(p_new["amount"])
	var sign_prefix := "+" if int(p_new["sign"]) > 0 else "-"
	return "%s%d%s" % [sign_prefix, total_amt, String(p_new["suffix"])]


func _cascade_shift_desktop_float_texts(new_pos: Vector2) -> void:
	var active_indices: Array[int] = []
	for idx in range(_float_texts.size()):
		var it: Dictionary = _float_texts[idx]
		if bool(it.get("is_hud_micro", false)):
			continue
		if float(it["t"]) < float(it["dur"]) * 0.72:
			var p_it: Vector2 = it["pos"]
			if absf(p_it.x - new_pos.x) < 90.0:
				active_indices.append(idx)
	if active_indices.is_empty():
		return
	var pass_guard := 0
	var moved := true
	while moved and pass_guard < 8:
		pass_guard += 1
		moved = false
		for idx in active_indices:
			var it_a: Dictionary = _float_texts[idx]
			var pa: Vector2 = it_a["pos"]
			if absf(pa.y - new_pos.y) < 30.0:
				it_a["pos"] = Vector2(pa.x, new_pos.y - 30.0)
				moved = true
		for i in range(active_indices.size()):
			for j in range(i + 1, active_indices.size()):
				var it1: Dictionary = _float_texts[active_indices[i]]
				var it2: Dictionary = _float_texts[active_indices[j]]
				var p1: Vector2 = it1["pos"]
				var p2: Vector2 = it2["pos"]
				if absf(p1.y - p2.y) < 30.0:
					if p1.y <= p2.y:
						it1["pos"] = Vector2(p1.x, p2.y - 30.0)
					else:
						it2["pos"] = Vector2(p2.x, p1.y - 30.0)
					moved = true


func spawn_floating_text(pos: Vector2, text: String, color: Color, delay: float = 0.0) -> void:
	if pos.x <= 360.0 and pos.y >= 72.0 and hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("resolve_float_slot"):
		var slot_info: Dictionary = hud_target.call("resolve_float_slot", pos)
		var slot_id := String(slot_info.get("slot_id", "left_misc:0"))
		var align_mode := String(slot_info.get("align", "right"))
		var anchor_x := float(slot_info.get("anchor_x", clampf(pos.x, 64.0, 316.0)))
		var slot0_cy := float(slot_info.get("slot0_cy", clampf(pos.y - 16.0, 88.0, 1056.0)))
		var slot1_cy := float(slot_info.get("slot1_cy", clampf(pos.y - 36.0, 88.0, 1056.0)))
		var micro_dur := 1.20
		var is_single_slot := absf(slot0_cy - slot1_cy) < 1.0

		var active_same: Array[int] = []
		for idx in range(_float_texts.size()):
			var it: Dictionary = _float_texts[idx]
			if bool(it.get("is_hud_micro", false)) and String(it.get("slot_id", "")) == slot_id:
				if float(it.get("t", 99.0)) < float(it.get("dur", micro_dur)) * 0.78:
					active_same.append(idx)

		if active_same.size() == 1:
			var only_it: Dictionary = _float_texts[active_same[0]]
			if is_single_slot:
				var merged_single := _try_merge_signed_delta_texts(String(only_it.get("text", "")), text)
				if not merged_single.is_empty():
					only_it["text"] = merged_single
					only_it["color"] = color
					only_it["t"] = -delay
					only_it["dur"] = micro_dur
					queue_redraw()
					return
				_float_texts.remove_at(active_same[0])
			else:
				for clean_i in range(_float_texts.size() - 1, -1, -1):
					var cand_c: Dictionary = _float_texts[clean_i]
					if clean_i != active_same[0] and bool(cand_c.get("is_hud_micro", false)) and String(cand_c.get("slot_id", "")) == slot_id and int(cand_c.get("slot_tier", 0)) >= 1:
						_float_texts.remove_at(clean_i)
				only_it["slot_tier"] = 1
		elif active_same.size() >= 2:
			var tier0_idx := -1
			for a_idx in active_same:
				var a_it: Dictionary = _float_texts[a_idx]
				if int(a_it.get("slot_tier", 0)) == 0:
					tier0_idx = a_idx
			if tier0_idx < 0:
				tier0_idx = active_same[active_same.size() - 1]

			var t0_dict: Dictionary = _float_texts[tier0_idx]
			var merged_t0 := _try_merge_signed_delta_texts(String(t0_dict.get("text", "")), text)
			if not merged_t0.is_empty():
				t0_dict["text"] = merged_t0
				t0_dict["color"] = color
				t0_dict["t"] = -delay
				t0_dict["dur"] = micro_dur
				queue_redraw()
				return

			var survivor_ref: Dictionary = t0_dict
			for rem_i in range(_float_texts.size() - 1, -1, -1):
				var rem_it: Dictionary = _float_texts[rem_i]
				if bool(rem_it.get("is_hud_micro", false)) and String(rem_it.get("slot_id", "")) == slot_id and rem_it != survivor_ref:
					_float_texts.remove_at(rem_i)
			if is_single_slot:
				_float_texts.erase(survivor_ref)
			else:
				survivor_ref["slot_tier"] = 1

		_float_texts.append({
			"is_hud_micro": true,
			"slot_id": slot_id,
			"align": align_mode,
			"anchor_x": anchor_x,
			"slot0_cy": slot0_cy,
			"slot1_cy": slot1_cy,
			"slot_tier": 0,
			"display_cy": slot0_cy,
			"pos": pos,
			"text": text,
			"color": color,
			"t": -delay,
			"dur": micro_dur
		})
		queue_redraw()
		return

	var text_len := text.length()
	var dur := 1.15 if text_len <= 7 else clampf(1.35 + float(text_len) * 0.05, 1.65, 2.40)
	for existing in _float_texts:
		var ex_dict := existing as Dictionary
		if bool(ex_dict.get("is_hud_micro", false)):
			continue
		if String(ex_dict.get("text", "")) == text:
			var ex_pos: Vector2 = ex_dict.get("pos", Vector2.ZERO)
			var ex_t := float(ex_dict.get("t", 99.0))
			if pos.distance_to(ex_pos) < 32.0 and ex_t < 0.45:
				ex_dict["pos"] = pos
				ex_dict["color"] = color
				ex_dict["t"] = -delay
				ex_dict["dur"] = dur
				queue_redraw()
				return
	_cascade_shift_desktop_float_texts(pos)
	_float_texts.append({
		"is_hud_micro": false,
		"pos": pos,
		"text": text,
		"color": color,
		"t": -delay,
		"dur": dur
	})
	queue_redraw()


## 新增末参 show_float_label（默认 true，纯视觉演出传 false 彻底抑制飘字胶囊）
func spawn_chip_flight(
	res_key: String,
	delta: int,
	from_pos: Vector2,
	to_pos: Vector2,
	base_delay: float = 0.0,
	on_arrive: Callable = Callable(),
	override_label: String = "",
	show_float_label: bool = true
) -> void:
	if delta == 0:
		return
	var db := _db()
	var tex: Texture2D = db.get_res_icon(res_key) if db != null else null
	var col: Color = db.res_color(res_key) if db != null else Color.WHITE
	var count := mini(absi(delta), 4)
	var rlbl := override_label if not override_label.is_empty() else (db.res_label(res_key) if db != null else res_key)
	var sign_txt := ("+%d %s" % [delta, rlbl]) if delta > 0 else ("%d %s" % [delta, rlbl])

	for i in range(count):
		var spread := Vector2(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0))
		var mid := (from_pos + to_pos) * 0.5 + Vector2(randf_range(-40.0, 40.0), -56.0 - float(i) * 9.0)
		_flying_chips.append({
			"tex": tex,
			"color": col,
			"p0": from_pos + spread * 0.35,
			"p1": mid,
			"p2": to_pos,
			"t": -(base_delay + float(i) * 0.038),
			"dur": 0.40,
			"step": i,
			"is_last": i == count - 1,
			"show_float_label": show_float_label,
			"label_text": sign_txt,
			"on_arrive": on_arrive if i == count - 1 else Callable()
		})
	queue_redraw()


func show_phase_banner(title: String, subtitle: String = "", is_night: bool = false, hold: float = 0.90, fade_in: float = 0.18, fade_out: float = 0.20) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_text = title
	_banner_sub = subtitle
	_banner_night = is_night
	var tw := create_tween()
	_banner_tween = tw
	tw.tween_property(self, "_banner_alpha", 1.0, fade_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, "_banner_alpha", 0.0, fade_out).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func play_night_transition(_from_day: int, _to_day: int, _summary_line: String, on_midpoint: Callable, on_finished: Callable, on_dawn_reveal: Callable = Callable()) -> void:
	if _is_headless():
		_invoke_cb(on_midpoint)
		_invoke_cb(on_dawn_reveal)
		_invoke_cb(on_finished)
		return
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide_phase_banner()
	if _sfx() != null:
		_sfx().play_lights_out()
	var tw := create_tween()
	_active_transition_tween = tw
	tw.tween_property(self, "night_blend", 0.94, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_invoke_cb(on_midpoint)
	)
	tw.tween_interval(0.58)
	tw.tween_callback(func() -> void:
		if _sfx() != null:
			_sfx().play_morning_chime()
	)
	tw.tween_property(self, "night_blend", 0.0, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func() -> void:
		_invoke_cb(on_dawn_reveal)
	).set_delay(0.16)
	tw.tween_interval(0.76)
	tw.tween_callback(func() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_invoke_cb(on_finished)
	)


# ==================== 数学曲线与心电波形工具 ====================

func _bezier_tangent_tilt(p0: Vector2, p1: Vector2, p2: Vector2, s: float, max_rad: float = 0.24) -> float:
	var s0 := maxf(0.0, s - 0.025)
	var s1 := minf(1.0, s + 0.025)
	var v := p0.bezier_interpolate(p0, p1, p2, s1) - p0.bezier_interpolate(p0, p1, p2, s0)
	var sgn := 1.0 if v.x >= 0.0 else -1.0
	var slope := atan2(v.y, maxf(46.0, absf(v.x))) * sgn
	return clampf(slope * 0.44 + v.x * 0.0016, -max_rad, max_rad)


func _cubic_bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: float) -> Vector2:
	var inv := 1.0 - u
	return inv * inv * inv * p0 + 3.0 * inv * inv * u * p1 + 3.0 * inv * u * u * p2 + u * u * u * p3


func _ease_quart_in_out(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	if x < 0.5:
		return 8.0 * x * x * x * x
	return 1.0 - pow(-2.0 * x + 2.0, 4.0) * 0.5


func _ease_cubic_in_out(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	if x < 0.5:
		return 4.0 * x * x * x
	return 1.0 - pow(-2.0 * x + 2.0, 3.0) * 0.5


func _ease_back_out(u: float, overshoot: float = 1.70158) -> float:
	var x := clampf(u, 0.0, 1.0) - 1.0
	return 1.0 + (overshoot + 1.0) * x * x * x + overshoot * x * x


func _ecg_wave_offset(norm_x: float) -> float:
	if norm_x >= -0.42 and norm_x < -0.24:
		return -7.5 * sin(((norm_x + 0.42) / 0.18) * PI)
	if norm_x >= -0.24 and norm_x < -0.14:
		return lerpf(0.0, 13.0, (norm_x + 0.24) / 0.10)
	if norm_x >= -0.14 and norm_x < -0.02:
		return lerpf(13.0, -48.0, (norm_x + 0.14) / 0.12)
	if norm_x >= -0.02 and norm_x < 0.09:
		return lerpf(-48.0, 22.0, (norm_x + 0.02) / 0.11)
	if norm_x >= 0.09 and norm_x < 0.18:
		return lerpf(22.0, 0.0, (norm_x - 0.09) / 0.09)
	if norm_x >= 0.22 and norm_x <= 0.46:
		return -11.0 * sin(((norm_x - 0.22) / 0.24) * PI)
	return 0.0


## 动画 01A 标准临床 P-QRS-T 心电脉冲（波峰锚定 x = 920px，R 波上冲 -68px，S 波下探 +28px）
func _awakening_ecg_offset(fx: float, peak_x: float) -> float:
	var d := (fx - peak_x) / 160.0
	if d >= -0.46 and d < -0.24:
		return -11.0 * sin(((d + 0.46) / 0.22) * PI)
	if d >= -0.18 and d < -0.10:
		return lerpf(0.0, 15.0, (d + 0.18) / 0.08)
	if d >= -0.10 and d < 0.0:
		return lerpf(15.0, -68.0, (d + 0.10) / 0.10)
	if d >= 0.0 and d < 0.09:
		return lerpf(-68.0, 28.0, d / 0.09)
	if d >= 0.09 and d < 0.17:
		return lerpf(28.0, 0.0, (d - 0.09) / 0.08)
	if d >= 0.24 and d <= 0.52:
		return -16.0 * sin(((d - 0.24) / 0.28) * PI)
	return 0.0


# ==================== 逐帧状态机推进 (_process) ====================

func _process(delta: float) -> void:
	_clock_time += delta
	var dirty := _awakening_active or _door_active or _breakout_active or _offset_preview_active or (not _locked_zone_masks.is_empty())

	# 1. 全屏微震与序章第 3 步右桌面隔墙水平微颤
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if board_shake_target != null and is_instance_valid(board_shake_target):
			if _shake_time <= 0.001:
				board_shake_target.position = _base_board_pos
				_shake_amp = 0.0
			else:
				var ratio := _shake_time / _shake_duration
				var cur := _shake_amp * ratio * ratio
				board_shake_target.position = _base_board_pos + Vector2(
					sin(Time.get_ticks_msec() * 0.065) * cur,
					cos(Time.get_ticks_msec() * 0.082) * cur
				)

	if _wall_shudder_t > 0.0:
		_wall_shudder_t = maxf(0.0, _wall_shudder_t - delta)
		dirty = true
		var u_sh := 1.0 - (_wall_shudder_t / 0.090)
		var dx_sh := 0.0
		if _wall_shudder_t > 0.001:
			if u_sh < 0.45:
				dx_sh = lerpf(0.0, 2.4, u_sh / 0.45)
			elif u_sh < 0.78:
				dx_sh = lerpf(2.4, -1.0, (u_sh - 0.45) / 0.33)
			else:
				dx_sh = lerpf(-1.0, 0.0, (u_sh - 0.78) / 0.22)
		for ctrl in _right_night_targets:
			if ctrl != null and is_instance_valid(ctrl):
				var cid := ctrl.get_instance_id()
				if _right_target_base_x.has(cid):
					ctrl.position.x = float(_right_target_base_x[cid]) + dx_sh

	# 2. 动画 01B 区域青色扫描解锁队列
	for i in range(_zone_unlock_anims.size() - 1, -1, -1):
		var za: Dictionary = _zone_unlock_anims[i]
		za["t"] = float(za["t"]) + delta
		var zt := float(za["t"])
		dirty = true
		if zt >= 0.0 and not bool(za["sfx_played"]):
			za["sfx_played"] = true
			if _sfx() != null:
				_sfx().play_zone_rail_unlock(int(za["idx"]))
		if zt >= float(za["total_dur"]):
			var zcb: Callable = za["on_done"]
			_zone_unlock_anims.remove_at(i)
			_invoke_cb(zcb)

	if _monitor_interlace_timer > 0.0:
		_monitor_interlace_timer = maxf(0.0, _monitor_interlace_timer - delta)
		dirty = true
	if _monitor_filament_alpha > 0.004:
		dirty = true

	# 3. 动画 02 异能/信任动态追踪抵扣筹码与兜底滚轮
	if _offset_preview_active:
		if _offset_preview_card == null or not is_instance_valid(_offset_preview_card) or not _offset_preview_card.is_visible_in_tree():
			clear_hand_card_offset_preview()
		else:
			if _offset_fallback_roll_t < 1.0:
				_offset_fallback_roll_t = minf(1.0, _offset_fallback_roll_t + delta / 0.090)
			if _offset_fallback_bump_t < 1.0:
				_offset_fallback_bump_t = minf(1.0, _offset_fallback_bump_t + delta / 0.155)
			for i in range(_offset_preview_chips.size() - 1, -1, -1):
				var oc: Dictionary = _offset_preview_chips[i]
				oc["t"] = float(oc["t"]) + delta
				if float(oc["t"]) >= float(oc["dur"]):
					var sh_pos := _resolve_card_shield_pos(_offset_preview_card)
					var next_cost := int(oc["target_cost"])
					var step_i := int(oc["step_idx"])
					var hits_zero := (next_cost == 0)
					if _sfx() != null:
						_sfx().play_cost_roller_tick(step_i, hits_zero)
					spawn_ripple(sh_pos, oc["color"] as Color, 26.0, 0.155, 2.4)
					if hits_zero:
						_offset_preview_zero_mint = true
						spawn_ripple(sh_pos, Color("#6EE7B7"), 42.0, 0.320, 3.2)
					if _offset_preview_card.has_method("step_cost_roller_to"):
						_offset_preview_card.call("step_cost_roller_to", next_cost, hits_zero)
					else:
						_offset_fallback_prev_cost = _offset_fallback_cur_cost
						_offset_fallback_cur_cost = next_cost
						_offset_fallback_roll_t = 0.0
						_offset_fallback_bump_t = 0.0
					_offset_preview_chips.remove_at(i)

	# 4. 动画 03A 绿牌落地与分流化光
	for i in range(_green_resolutions.size() - 1, -1, -1):
		var gr: Dictionary = _green_resolutions[i]
		gr["t"] = float(gr["t"]) + delta
		var gt := float(gr["t"])
		dirty = true
		if gt >= 0.260 and not bool(gr["slapped"]):
			gr["slapped"] = true
			var sp: Vector2 = gr["stage_pos"]
			if _sfx() != null:
				_sfx().play_card_slap("green")
			spawn_ripple(sp, Color("#10B981"), 124.0, 0.40, 3.6)
			spawn_ripple(sp, Color("#6EE7B7"), 76.0, 0.26, 2.4)
			_card_impacts.append({"kind": "green", "pos": sp, "t": 0.0, "dur": 0.32})
			trigger_shake(2.2, 0.12)
		if gt >= 0.280 and not bool(gr["streams_spawned"]):
			gr["streams_spawned"] = true
			var sp2: Vector2 = gr["stage_pos"]
			var st_list: Array = gr["streams"]
			var hit_cb: Callable = gr["on_stream_hit"]
			for s_idx in range(st_list.size()):
				var target_d: Dictionary = st_list[s_idx]
				var to_p: Vector2 = target_d.get("to_pos", Vector2(180.0, 400.0))
				var col_s: Color = target_d.get("color", Color("#10B981"))
				_green_streams.append({
					"p0": sp2,
					"p1": (sp2 + to_p) * 0.5 + Vector2(-42.0, -48.0 - float(s_idx) * 12.0),
					"p2": to_p,
					"color": col_s,
					"idx": s_idx,
					"target": target_d,
					"on_hit": hit_cb,
					"t": -float(s_idx) * 0.035,
					"dur": 0.280
				})
		if gt >= float(gr["dur"]):
			var arch_p: Vector2 = gr["stack_dest_pos"]
			if _sfx() != null:
				_sfx().play_discard_settle(-6.0)
			_slot_pop_rings.append({
				"pos": arch_p,
				"rect": Rect2(arch_p.x - 32.0, arch_p.y - 13.0, 64.0, 26.0),
				"color": Color("#10B981"),
				"peak_scale": 1.16,
				"t": 0.0,
				"dur": 0.160
			})
			var arch_cb: Callable = gr["on_archived"]
			_green_resolutions.remove_at(i)
			_invoke_cb(arch_cb)

	for i in range(_green_streams.size() - 1, -1, -1):
		var gs: Dictionary = _green_streams[i]
		gs["t"] = float(gs["t"]) + delta
		dirty = true
		if float(gs["t"]) >= float(gs["dur"]):
			var hit_p: Vector2 = gs["p2"]
			var hit_col: Color = gs["color"]
			var s_idx := int(gs["idx"])
			var td: Dictionary = gs["target"]
			if _sfx() != null:
				_sfx().play_hud_slot_pop(s_idx)
			_slot_pop_rings.append({
				"pos": hit_p,
				"rect": Rect2(hit_p.x - 28.0, hit_p.y - 16.0, 56.0, 32.0),
				"color": hit_col,
				"peak_scale": 1.22,
				"t": 0.0,
				"dur": 0.210
			})
			if String(td.get("kind", "")) == "res" and hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("pop_slot"):
				hud_target.call("pop_slot", String(td.get("key", "")))
			var hcb: Callable = gs["on_hit"]
			_green_streams.remove_at(i)
			_invoke_cb(hcb, s_idx, td)

	for i in range(_slot_pop_rings.size() - 1, -1, -1):
		var spr: Dictionary = _slot_pop_rings[i]
		spr["t"] = float(spr["t"]) + delta
		dirty = true
		if float(spr["t"]) >= float(spr["dur"]):
			_slot_pop_rings.remove_at(i)

	# 5. 动画 03B 蓝牌折叠变形与落锁铆钉火花
	for i in range(_blue_resolutions.size() - 1, -1, -1):
		var br: Dictionary = _blue_resolutions[i]
		br["t"] = float(br["t"]) + delta
		var bt := float(br["t"])
		dirty = true
		if bt >= 0.250 and not bool(br["fold_sfx_played"]):
			br["fold_sfx_played"] = true
			if _sfx() != null:
				_sfx().play_blue_fold_morph()
		if bt >= 0.520 and not bool(br["latched_fired"]):
			br["latched_fired"] = true
			var sl_pos: Vector2 = br["slot_pos"]
			if _sfx() != null:
				_sfx().play_blue_latch_lock()
			trigger_shake(2.8, 0.13)
			_spawn_blue_latch_rivet_sparks(sl_pos)
			var tag_list: Array = br["tag_targets"]
			for ti in range(tag_list.size()):
				var raw_tt: Variant = tag_list[ti]
				if typeof(raw_tt) == TYPE_DICTIONARY:
					var ttd := raw_tt as Dictionary
					var tp: Vector2 = ttd.get("to_pos", Vector2.ZERO)
					if tp != Vector2.ZERO:
						spawn_synergy_tether(sl_pos, tp, ttd.get("color", Color("#38BDF8")), 0.34)
				elif typeof(raw_tt) == TYPE_VECTOR2:
					spawn_synergy_tether(sl_pos, raw_tt as Vector2, Color("#38BDF8"), 0.34)
			_invoke_cb(br["on_latched"] as Callable)
		if bt >= float(br["dur"]):
			_blue_resolutions.remove_at(i)

	for i in range(_blue_rivet_sparks.size() - 1, -1, -1):
		var rs: Dictionary = _blue_rivet_sparks[i]
		rs["t"] = float(rs["t"]) + delta
		dirty = true
		if float(rs["t"]) >= float(rs["dur"]):
			_blue_rivet_sparks.remove_at(i)

	# 6. 动画 03C 红牌重拍、3D 余弦翻面露双叉树深红牌背与归入已结算事件胶囊
	for i in range(_red_resolutions.size() - 1, -1, -1):
		var rr: Dictionary = _red_resolutions[i]
		rr["t"] = float(rr["t"]) + delta
		var rt := float(rr["t"])
		dirty = true
		if rt >= 0.210 and not bool(rr["slap_fired"]):
			rr["slap_fired"] = true
			var slm: Vector2 = rr["slam_pos"]
			if _sfx() != null:
				_sfx().play_card_slap("red")
			spawn_ripple(slm, Color("#E11D48"), 196.0, 0.48, 5.0)
			spawn_ripple(slm, Color("#FB7185"), 122.0, 0.32, 3.4)
			_card_impacts.append({"kind": "red", "pos": slm, "t": 0.0, "dur": 0.38})
			trigger_shake(5.5, 0.24)
		if rt >= 0.230 and not bool(rr["impact_cb_fired"]):
			rr["impact_cb_fired"] = true
			_invoke_cb(rr["on_slam_impact"] as Callable)
		if rt >= 0.360 and not bool(rr["flip_sfx_fired"]):
			rr["flip_sfx_fired"] = true
			if _sfx() != null:
				_sfx().play_red_card_flip_seal()
		if rt >= 0.900 and not bool(rr["tuck_sfx_fired"]):
			rr["tuck_sfx_fired"] = true
			if _sfx() != null:
				_sfx().play_red_event_archive_tuck()
		if rt >= float(rr["dur"]):
			var pill_p: Vector2 = rr["settled_pill_pos"]
			_slot_pop_rings.append({
				"pos": pill_p,
				"rect": Rect2(pill_p.x - 34.0, pill_p.y - 13.0, 68.0, 26.0),
				"color": Color("#FB7185"),
				"peak_scale": 1.24,
				"t": 0.0,
				"dur": 0.180
			})
			var r_arch_cb: Callable = rr["on_archived"]
			_red_resolutions.remove_at(i)
			_invoke_cb(r_arch_cb)

	# 7. 动画 04 在场蓝牌错峰弹跳、原位蹦筹码、攒标与天蓝彗星摸牌
	for i in range(_blue_hop_plates.size() - 1, -1, -1):
		var bhp: Dictionary = _blue_hop_plates[i]
		bhp["t"] = float(bhp["t"]) + delta
		var bht := float(bhp["t"])
		dirty = true
		if bht >= 0.0 and not bool(bhp["started"]):
			bhp["started"] = true
			var c_idx := int(bhp["combo_idx"])
			var is_ad := bool(bhp["is_auto_draw"])
			if _sfx() != null:
				_sfx().play_blue_passive_chord(c_idx, is_ad)
			_invoke_cb(bhp["on_trigger"] as Callable, c_idx, bhp["entry"])
		if bht >= float(bhp["dur"]):
			_blue_hop_plates.remove_at(i)

	for i in range(_blue_refund_chips.size() - 1, -1, -1):
		var brc: Dictionary = _blue_refund_chips[i]
		brc["t"] = float(brc["t"]) + delta
		dirty = true
		if float(brc["t"]) >= float(brc["dur"]):
			var dest_r: Vector2 = brc["to_pos"]
			var rk_r := String(brc["res_key"])
			if _sfx() != null:
				_sfx().play_chip_clink(int(brc["combo_idx"]))
			spawn_ripple(dest_r, brc["color"] as Color, 26.0, 0.20, 2.2)
			if bool(brc["is_last"]):
				if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("pop_slot"):
					hud_target.call("pop_slot", rk_r)
				_invoke_cb(brc["on_arrive"] as Callable)
			_blue_refund_chips.remove_at(i)

	for i in range(_blue_token_flashes.size() - 1, -1, -1):
		var btf: Dictionary = _blue_token_flashes[i]
		btf["t"] = float(btf["t"]) + delta
		var tft := float(btf["t"])
		dirty = true
		if tft >= 0.0 and not bool(btf["sfx_played"]):
			btf["sfx_played"] = true
			if _sfx() != null:
				_sfx().play_token_charge_tick(int(btf["cur"]), int(btf["max"]))
		if tft >= float(btf["dur"]):
			_blue_token_flashes.remove_at(i)

	for i in range(_blue_comet_streams.size() - 1, -1, -1):
		var bcs: Dictionary = _blue_comet_streams[i]
		bcs["t"] = float(bcs["t"]) + delta
		dirty = true
		if float(bcs["t"]) >= float(bcs["dur"]):
			var dk_pos: Vector2 = bcs["p2"]
			var c_idx2 := int(bcs["combo_idx"])
			spawn_ripple(dk_pos, Color("#7DD3FC"), 64.0, 0.34, 2.6)
			spawn_ripple(dk_pos, Color("#38BDF8"), 34.0, 0.22, 1.8)
			if _sfx() != null:
				_sfx().play_card_draw(c_idx2)
			var ad_list: Array = bcs["auto_draws"]
			for di in range(ad_list.size()):
				var raw_ad: Variant = ad_list[di]
				if typeof(raw_ad) == TYPE_DICTIONARY:
					var add := raw_ad as Dictionary
					var cdef_d: Dictionary = add.get("card_def", add)
					var hand_p: Vector2 = add.get("to_pos", Vector2(960.0 + float(di) * 120.0, 882.0))
					var cb_ad: Callable = add.get("on_arrive", Callable())
					spawn_card_draw_arc(cdef_d, dk_pos, hand_p, cb_ad, float(di) * 0.055)
			_blue_comet_streams.remove_at(i)

	# 8. 动画 05 入夜青绿理智微光与六属性心脏搏动
	for i in range(_sanity_wisps.size() - 1, -1, -1):
		var sw: Dictionary = _sanity_wisps[i]
		sw["t"] = float(sw["t"]) + delta
		dirty = true
		if float(sw["t"]) >= float(sw["dur"]):
			var san_p: Vector2 = sw["p3"]
			if _sfx() != null:
				_sfx().play_sanity_wisp_absorb(int(sw["idx"]))
			spawn_ripple(san_p, Color("#2DD4BF"), 34.0, 0.24, 2.2)
			_sanity_wisps.remove_at(i)

	for i in range(_attr_heartbeats.size() - 1, -1, -1):
		var ah: Dictionary = _attr_heartbeats[i]
		ah["t"] = float(ah["t"]) + delta
		var aht := float(ah["t"])
		dirty = true
		if aht >= 0.0 and not bool(ah["pulse_sfx_fired"]):
			ah["pulse_sfx_fired"] = true
			if _sfx() != null:
				_sfx().play_attr_heartbeat_pulse(int(ah["active_idx"]))
		if aht >= 0.270 and not bool(ah["roll_sfx_fired"]):
			ah["roll_sfx_fired"] = true
			var act_i := int(ah["active_idx"])
			var rk_a := String(ah["res_key"])
			if _sfx() != null:
				_sfx().play_stock_counter_roll(act_i)
			spawn_ripple(ah["stock_pos"] as Vector2, ah["color"] as Color, 28.0, 0.22, 2.2)
			if hud_target != null and is_instance_valid(hud_target):
				if hud_target.has_method("roll_res_display_value"):
					hud_target.call("roll_res_display_value", rk_a, int(ah["old_stock"]), int(ah["new_stock"]), 0.11)
				elif hud_target.has_method("pop_slot"):
					hud_target.call("pop_slot", rk_a)
			_invoke_cb(ah["on_stock_roll"] as Callable)
		if aht >= float(ah["dur"]):
			_attr_heartbeats.remove_at(i)

	for i in range(_night_prod_particles.size() - 1, -1, -1):
		var npp: Dictionary = _night_prod_particles[i]
		npp["t"] = float(npp["t"]) + delta
		dirty = true
		if float(npp["t"]) >= float(npp["dur"]):
			_night_prod_particles.remove_at(i)

	# 9. 动画 06A 2.5s 停顿无字纯白光迹虚影（移动后 <= 50ms 彻底归零）
	var can_accumulate_idle := (
		_idle_guide_kind != "none"
		and not _awakening_active
		and not _door_active
		and not _breakout_active
		and mouse_filter == Control.MOUSE_FILTER_IGNORE
	)
	if can_accumulate_idle:
		_idle_elapsed += delta
		if _idle_elapsed >= _idle_delay_current:
			_idle_guide_alpha = move_toward(_idle_guide_alpha, 1.0, delta / 0.180)
			_idle_cycle_t += delta
			dirty = true
		elif _idle_guide_alpha > 0.0:
			_idle_guide_alpha = move_toward(_idle_guide_alpha, 0.0, delta / 0.050)
			dirty = true
	elif _idle_guide_alpha > 0.0:
		_idle_guide_alpha = move_toward(_idle_guide_alpha, 0.0, delta / 0.050)
		dirty = true

	# 10. 动画 06B 三轨光束冲击波与气密门泄压气雾
	for i in range(_tritrack_bursts.size() - 1, -1, -1):
		var tb: Dictionary = _tritrack_bursts[i]
		tb["t"] = float(tb["t"]) + delta
		var tbt := float(tb["t"])
		dirty = true
		if tbt >= 0.360 and not bool(tb["shock_fired"]):
			tb["shock_fired"] = true
			if _sfx() != null:
				_sfx().play_breakout_shockwave()
			trigger_shake(7.2, 0.28)
		if tbt >= float(tb["dur"]):
			_tritrack_bursts.remove_at(i)

	for i in range(_breakout_steam_puffs.size() - 1, -1, -1):
		var spf: Dictionary = _breakout_steam_puffs[i]
		spf["t"] = float(spf["t"]) + delta
		var spt := float(spf["t"])
		dirty = true
		if spt >= 0.0:
			var vel_s: Vector2 = spf["vel"]
			spf["pos"] = (spf["origin"] as Vector2) + vel_s * spt
			spf["u"] = clampf(spt / float(spf["dur"]), 0.0, 1.0)
		if spt >= float(spf["dur"]):
			_breakout_steam_puffs.remove_at(i)

	# 11. 新手序章十二步微演出队列推进
	if _wall_seam_glow > 0.001:
		_wall_seam_glow = maxf(0.0, _wall_seam_glow - delta / 0.240)
		dirty = true

	for i in range(_wall_ripples.size() - 1, -1, -1):
		var wr: Dictionary = _wall_ripples[i]
		wr["t"] = float(wr["t"]) + delta
		dirty = true
		if float(wr["t"]) >= float(wr["dur"]):
			_wall_ripples.remove_at(i)

	for i in range(_sakura_glide_cards.size() - 1, -1, -1):
		var sgc: Dictionary = _sakura_glide_cards[i]
		sgc["t"] = float(sgc["t"]) + delta
		dirty = true
		if float(sgc["t"]) >= float(sgc["total_dur"]):
			_sakura_glide_cards.remove_at(i)

	if _corridor_shadow_active or _corridor_shadow_alpha > 0.003:
		dirty = true

	if _dawn_shaft_alpha > 0.003:
		_dawn_shaft_time += delta
		dirty = true

	for i in range(_dawn_flip_cards.size() - 1, -1, -1):
		var dfc: Dictionary = _dawn_flip_cards[i]
		var cn_chk: Control = dfc.get("node", null) as Control
		if cn_chk != null and is_instance_valid(cn_chk) and not cn_chk.is_visible_in_tree():
			cn_chk.modulate.a = 1.0
			_dawn_flip_cards.remove_at(i)
			if _dawn_flip_cards.is_empty():
				_dawn_shaft_alpha = 0.0
			dirty = true
			continue
		dfc["t"] = float(dfc["t"]) + delta
		var dft := float(dfc["t"])
		var f_start := float(dfc["flip_start"])
		var f_dur := float(dfc["flip_dur"])
		dirty = true
		if dft >= f_start and not bool(dfc["sfx_fired"]):
			dfc["sfx_fired"] = true
			if _sfx() != null:
				_sfx().play_card_dawn_flip(int(dfc["idx"]))
		if dft >= f_start + f_dur and not bool(dfc["node_revealed"]):
			dfc["node_revealed"] = true
			var cn_f: Control = dfc.get("node", null) as Control
			if cn_f != null and is_instance_valid(cn_f):
				cn_f.modulate.a = 1.0

	if not _morning_parked_chips.is_empty():
		for cid in _morning_parked_chips.keys():
			var arr_m: Array = _morning_parked_chips[cid]
			for item_m in arr_m:
				var cmd := item_m as Dictionary
				if float(cmd["t"]) < float(cmd["dur"]):
					cmd["t"] = minf(float(cmd["dur"]), float(cmd["t"]) + delta)
					dirty = true

	for i in range(_morning_dissolve_sparks.size() - 1, -1, -1):
		var mds: Dictionary = _morning_dissolve_sparks[i]
		mds["t"] = float(mds["t"]) + delta
		mds["pos"] = (mds["pos"] as Vector2) + (mds["vel"] as Vector2) * delta
		dirty = true
		if float(mds["t"]) >= float(mds["dur"]):
			_morning_dissolve_sparks.remove_at(i)

	if _listening_dark_alpha > 0.003 or _alert_edge_red_alpha > 0.003:
		dirty = true

	for i in range(_ghost_clue_previews.size() - 1, -1, -1):
		var gcp: Dictionary = _ghost_clue_previews[i]
		gcp["t"] = float(gcp["t"]) + delta
		var gct := float(gcp["t"])
		dirty = true
		if gct >= 0.420 and not bool(gcp["retract_sfx_fired"]):
			gcp["retract_sfx_fired"] = true
			if _sfx() != null:
				_sfx().play_ghost_yield_preview()
		if gct >= float(gcp["dur"]):
			var gcb: Callable = gcp["on_done"]
			_ghost_clue_previews.remove_at(i)
			_invoke_cb(gcb)

	for i in range(_avatar_pulses.size() - 1, -1, -1):
		var ap: Dictionary = _avatar_pulses[i]
		ap["t"] = float(ap["t"]) + delta
		dirty = true
		if float(ap["t"]) >= float(ap["dur"]):
			_avatar_pulses.remove_at(i)

	if _midring_lock_active or _midring_lock_alpha > 0.003 or _midring_sanity_soothe_alpha > 0.003:
		dirty = true
		if _midring_lock_arc_alpha > 0.05:
			_midring_lock_arc_timer += delta
			if _midring_lock_arc_timer >= 0.055:
				_midring_lock_arc_timer = 0.0
				_refresh_midring_electric_arcs()
			_midring_lock_zap_timer += delta
			if _midring_lock_zap_timer >= 0.680:
				_midring_lock_zap_timer = 0.0
				if _sfx() != null:
					_sfx().play_red_lock_static_zap()
		if hud_target != null and is_instance_valid(hud_target) and hud_target.has_method("set_sanity_warning_rim"):
			var rim_pulse := (0.22 + 0.24 * (0.5 + 0.5 * sin(_clock_time * 5.2))) * _midring_sanity_rim_weight
			hud_target.call("set_sanity_warning_rim", rim_pulse)

	for i in range(_midring_laser_beams.size() - 1, -1, -1):
		var mlb: Dictionary = _midring_laser_beams[i]
		mlb["t"] = float(mlb["t"]) + delta
		dirty = true
		if float(mlb["t"]) >= float(mlb["dur"]) + 0.08:
			_midring_laser_beams.remove_at(i)

	for i in range(_midring_shatter_shards.size() - 1, -1, -1):
		var mss: Dictionary = _midring_shatter_shards[i]
		mss["t"] = float(mss["t"]) + delta
		var vel_sh: Vector2 = mss["vel"]
		vel_sh.y += 240.0 * delta
		mss["vel"] = vel_sh
		mss["pos"] = (mss["pos"] as Vector2) + vel_sh * delta
		mss["rot"] = float(mss["rot"]) + float(mss["vrot"]) * delta
		dirty = true
		if float(mss["t"]) >= float(mss["dur"]):
			_midring_shatter_shards.remove_at(i)

	for i in range(_sanity_peel_motes.size() - 1, -1, -1):
		var spm: Dictionary = _sanity_peel_motes[i]
		spm["t"] = float(spm["t"]) + delta
		dirty = true
		if float(spm["t"]) >= float(spm["dur"]):
			_sanity_peel_motes.remove_at(i)

	for i in range(_truth_nails.size() - 1, -1, -1):
		var tn: Dictionary = _truth_nails[i]
		tn["t"] = float(tn["t"]) + delta
		var tnt := float(tn["t"])
		dirty = true
		if tnt >= float(tn["fall_dur"]) and not bool(tn["hit_fired"]):
			tn["hit_fired"] = true
			var n_idx := int(tn["nail_idx"])
			var tp_n: Vector2 = tn["target_pos"]
			if _sfx() != null:
				_sfx().play_truth_nail_pin(n_idx)
			trigger_shake(1.6, 0.08)
			spawn_ripple(tp_n, Color("#38BDF8"), 34.0, 0.24, 2.4)
			_invoke_cb(tn["on_hit"] as Callable, n_idx + 1)
		if tnt >= float(tn["total_dur"]):
			_truth_nails.remove_at(i)

	for i in range(_req_flip_flashes.size() - 1, -1, -1):
		var rff: Dictionary = _req_flip_flashes[i]
		rff["t"] = float(rff["t"]) + delta
		dirty = true
		if float(rff["t"]) >= float(rff["dur"]):
			_req_flip_flashes.remove_at(i)

	# 12. 既有通用飞行卡牌、筹码与飘字队列
	for i in range(_flying_cards.size() - 1, -1, -1):
		var fc: Dictionary = _flying_cards[i]
		fc["t"] = float(fc["t"]) + delta
		dirty = true
		if float(fc["t"]) >= float(fc["dur"]):
			var dest_c: Vector2 = fc["p2"]
			spawn_card_play_burst(dest_c, String(fc["type"]))
			var cb_c: Callable = fc["on_arrive"]
			_flying_cards.remove_at(i)
			_invoke_cb(cb_c)

	for i in range(_draw_arc_cards.size() - 1, -1, -1):
		var dc: Dictionary = _draw_arc_cards[i]
		var cur_t := float(dc["t"]) + delta
		dc["t"] = cur_t
		dirty = true
		if not bool(dc["launched"]) and cur_t >= 0.0:
			dc["launched"] = true
			var origin_d: Vector2 = dc["p0"]
			spawn_ripple(origin_d, Color("#7DD3FC"), 64.0, 0.34, 2.2)
			spawn_ripple(origin_d, Color("#38BDF8"), 38.0, 0.24, 1.5)
		if cur_t >= float(dc["dur"]):
			var dest_d: Vector2 = dc["p2"]
			spawn_ripple(dest_d, Color("#32C9DC"), 50.0, 0.26, 1.8)
			var cb_d: Callable = dc["on_arrive"]
			_draw_arc_cards.remove_at(i)
			_invoke_cb(cb_d)

	for i in range(_discard_flight_cards.size() - 1, -1, -1):
		var df: Dictionary = _discard_flight_cards[i]
		var cur_td := float(df["t"]) + delta
		df["t"] = cur_td
		dirty = true
		if not bool(df["launched"]) and cur_td >= 0.0:
			df["launched"] = true
			if _sfx() != null:
				_sfx().play_card_discard_slide(0)
		if cur_td >= float(df["dur"]):
			var dest_df: Vector2 = df["to_pos"]
			spawn_ripple(dest_df, Color("#94A3B8"), 68.0, 0.36, 1.8)
			spawn_ripple(dest_df, Color("#64748B"), 42.0, 0.26, 1.3)
			if _sfx() != null:
				_sfx().play_discard_settle()
			var cb_df: Callable = df["on_arrive"]
			_discard_flight_cards.remove_at(i)
			_invoke_cb(cb_df)

	for i in range(_flying_chips.size() - 1, -1, -1):
		var c: Dictionary = _flying_chips[i]
		c["t"] = float(c["t"]) + delta
		dirty = true
		if float(c["t"]) >= float(c["dur"]):
			var dest: Vector2 = c["p2"]
			if _sfx() != null:
				_sfx().play_chip_clink(int(c["step"]))
			spawn_ripple(dest, c["color"] as Color, 28.0, 0.22)
			if bool(c["is_last"]):
				if bool(c.get("show_float_label", true)):
					var ft_anchor := dest if (dest.x <= 360.0 and dest.y >= 72.0) else Vector2(dest.x, maxf(54.0, dest.y - 16.0))
					spawn_floating_text(ft_anchor, String(c["label_text"]), c["color"] as Color)
				var cb: Callable = c["on_arrive"]
				_flying_chips.remove_at(i)
				_invoke_cb(cb)
			else:
				_flying_chips.remove_at(i)

	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r["t"] = float(r["t"]) + delta
		dirty = true
		if float(r["t"]) >= float(r["dur"]):
			_ripples.remove_at(i)

	for i in range(_card_impacts.size() - 1, -1, -1):
		var imp: Dictionary = _card_impacts[i]
		imp["t"] = float(imp["t"]) + delta
		dirty = true
		if float(imp["t"]) >= float(imp["dur"]):
			_card_impacts.remove_at(i)

	for i in range(_synergy_tethers.size() - 1, -1, -1):
		var st_e: Dictionary = _synergy_tethers[i]
		st_e["t"] = float(st_e["t"]) + delta
		dirty = true
		if float(st_e["t"]) >= float(st_e["dur"]):
			_synergy_tethers.remove_at(i)

	for i in range(_blue_flares.size() - 1, -1, -1):
		var bf: Dictionary = _blue_flares[i]
		bf["t"] = float(bf["t"]) + delta
		dirty = true
		if float(bf["t"]) >= float(bf["dur"]):
			_blue_flares.remove_at(i)

	for i in range(_float_texts.size() - 1, -1, -1):
		var ft: Dictionary = _float_texts[i]
		ft["t"] = float(ft["t"]) + delta
		if bool(ft.get("is_hud_micro", false)):
			var target_cy := float(ft["slot1_cy"]) if int(ft.get("slot_tier", 0)) >= 1 else float(ft["slot0_cy"])
			ft["display_cy"] = lerpf(float(ft["display_cy"]), target_cy, 1.0 - exp(-delta * 18.0))
		dirty = true
		if float(ft["t"]) >= float(ft["dur"]):
			_float_texts.remove_at(i)

	if _banner_alpha > 0.005:
		dirty = true

	if dirty:
		_queue_all_vfx_redraws()


func _spawn_blue_latch_rivet_sparks(slot_center: Vector2) -> void:
	var tl := slot_center - Vector2(86.0, 54.0)
	var corners := [
		{"pt": tl + Vector2(4.5, 26.5), "dir": Vector2(-1.0, -0.6).normalized()},
		{"pt": tl + Vector2(167.5, 26.5), "dir": Vector2(1.0, -0.6).normalized()},
		{"pt": tl + Vector2(4.5, 103.5), "dir": Vector2(-1.0, 0.6).normalized()},
		{"pt": tl + Vector2(167.5, 103.5), "dir": Vector2(1.0, 0.6).normalized()}
	]
	for c_info: Dictionary in corners:
		var cpt: Vector2 = c_info["pt"]
		var cdir: Vector2 = c_info["dir"]
		_blue_rivet_sparks.append({
			"pos": cpt,
			"dir1": cdir.rotated(-0.28) * randf_range(13.0, 20.0),
			"dir2": cdir.rotated(0.32) * randf_range(12.0, 18.0),
			"t": 0.0,
			"dur": 0.160
		})


# ==================== 底层白瓷磨砂盖板层 (z_index = 61) 与顶层纯光效批渲染 (z_index = 260) ====================

func _draw_zone_mask_canvas() -> void:
	if _zone_mask_canvas == null:
		return
	for raw_k in _locked_zone_masks.keys():
		var zk := String(raw_k)
		if not _is_hud_frosted_zone(zk):
			continue
		var parent_res := _parent_res_zone_for_attr(zk)
		if not parent_res.is_empty() and _locked_zone_masks.has(parent_res):
			continue
		var zinfo: Dictionary = _locked_zone_masks[zk]
		var zrect: Rect2 = zinfo.get("rect", Rect2())
		if zrect.size.x > 2.0 and zrect.size.y > 10.0:
			Painters.draw_porcelain_frosted_cover(_zone_mask_canvas, zrect, int(zinfo.get("radius", 12)), 1.0)

	for za in _zone_unlock_anims:
		var zk_a := String(za.get("key", ""))
		if not _is_hud_frosted_zone(zk_a):
			continue
		var parent_res_a := _parent_res_zone_for_attr(zk_a)
		if not parent_res_a.is_empty() and _locked_zone_masks.has(parent_res_a):
			continue
		var zt_a := float(za["t"])
		var zrect_a: Rect2 = za["rect"]
		if zrect_a.size.x <= 2.0 or zrect_a.size.y <= 10.0:
			continue
		var zrad_a := int(za["radius"])
		var going_up_a := bool(za["going_up"])
		if zt_a < 0.0:
			Painters.draw_porcelain_frosted_cover(_zone_mask_canvas, zrect_a, zrad_a, 1.0)
		else:
			var s_dur_a := float(za["scan_dur"])
			if zt_a <= s_dur_a:
				var raw_su_a := clampf(zt_a / s_dur_a, 0.0, 1.0)
				var ease_su_a := _ease_cubic_in_out(raw_su_a) if going_up_a else _ease_quart_in_out(raw_su_a)
				var scan_y_a := lerpf(zrect_a.end.y, zrect_a.position.y, ease_su_a) if going_up_a else lerpf(zrect_a.position.y, zrect_a.end.y, ease_su_a)
				var rem_rect_a := (
					Rect2(zrect_a.position.x, zrect_a.position.y, zrect_a.size.x, maxf(0.0, scan_y_a - zrect_a.position.y))
					if going_up_a
					else Rect2(zrect_a.position.x, scan_y_a, zrect_a.size.x, maxf(0.0, zrect_a.end.y - scan_y_a))
				)
				if rem_rect_a.size.y >= 2.0:
					Painters.draw_porcelain_frosted_cover(_zone_mask_canvas, rem_rect_a, zrad_a, 1.0)


func _draw() -> void:
	var db := _db()
	if db == null:
		return
	if _zone_mask_canvas != null and is_instance_valid(_zone_mask_canvas):
		_zone_mask_canvas.queue_redraw()
	var vp := size if size.x > 10.0 else Vector2(1920.0, 1080.0)
	var tree_back_ic := db.get_icon("tree_emblem")

	# 层 1：入夜时左侧个人监护面板临床冷青背光细描边（确保夜间属性搏动清晰醒目）
	if night_blend > 0.01:
		var hud_r := Rect2(15.0, 75.0, 346.0, 670.0)
		if hud_target != null and is_instance_valid(hud_target):
			hud_r = hud_target.get_global_rect().grow(1.0)
		GameDBType.draw_pill(self, hud_r, Color(0, 0, 0, 0), Color("#38BDF8", 0.24 * night_blend), 2, 16)

	# 层 2：动画 01B 青色激光扫描光束与解锁边缘星芒（遮罩盖板已下沉至 z_index=61 ZoneMaskCanvas，顶层仅绘制纯光效）
	for za in _zone_unlock_anims:
		var zt := float(za["t"])
		var zrect: Rect2 = za["rect"]
		if zrect.size.x <= 2.0 or zrect.size.y <= 10.0 or zt < 0.0:
			continue
		var zrad := int(za["radius"])
		var going_up := bool(za["going_up"])
		var s_dur := float(za["scan_dur"])
		var t_dur := float(za["total_dur"])
		if zt <= s_dur:
			var raw_su := clampf(zt / s_dur, 0.0, 1.0)
			var ease_su := _ease_cubic_in_out(raw_su) if going_up else _ease_quart_in_out(raw_su)
			var scan_y := lerpf(zrect.end.y, zrect.position.y, ease_su) if going_up else lerpf(zrect.position.y, zrect.end.y, ease_su)
			Painters.draw_cyan_scan_beam(self, zrect, scan_y, going_up, 1.0)
		if zt >= s_dur - 0.04:
			var tail_u := clampf((zt - (s_dur - 0.04)) / maxf(0.04, t_dur - (s_dur - 0.04)), 0.0, 1.0)
			var rim_a := 0.78 * (1.0 - tail_u) * (1.0 - tail_u)
			GameDBType.draw_pill(self, zrect, Color(0, 0, 0, 0), Color("#38BDF8", rim_a), 2, zrad)
			var arm := lerpf(14.0, 3.5, tail_u)
			var corner_y := zrect.position.y + 2.0 if going_up else zrect.end.y - 2.0
			for cx_pt: float in [zrect.position.x + 4.0, zrect.end.x - 4.0]:
				var st_poly := Painters.build_star_poly(Vector2(cx_pt, corner_y), 4, arm, arm, 2.2, 0.0)
				draw_colored_polygon(st_poly, Color("#E0F2FE", rim_a))

	if _monitor_filament_alpha > 0.004 and _monitor_interlace_rect.size.x > 4.0:
		var fy := _monitor_interlace_rect.end.y - 1.5
		draw_line(
			Vector2(_monitor_interlace_rect.position.x, fy),
			Vector2(_monitor_interlace_rect.end.x, fy),
			Color("#5EEAD4", 0.92 * _monitor_filament_alpha),
			3.0,
			true
		)
	if _monitor_interlace_timer > 0.001 and _monitor_interlace_rect.size.x > 4.0:
		var il_a := (_monitor_interlace_timer / 0.180) * 0.12
		var ly := _monitor_interlace_rect.position.y + 2.0
		while ly < _monitor_interlace_rect.end.y:
			draw_line(Vector2(_monitor_interlace_rect.position.x, ly), Vector2(_monitor_interlace_rect.end.x, ly), Color(0.88, 1.0, 0.96, il_a), 1.0)
			ly += 6.0

	# 层 3：病房环境氛围微演出（第 4 步走廊看守门缝暗影、第 5 步高窗晨光束、第 6 步微暗倾听、第 9 步四边警戒红晕）
	if _corridor_shadow_alpha > 0.003:
		var sx := _corridor_shadow_x
		var sw := 180.0
		for si in range(6):
			var pad := float(si) * 10.0
			draw_rect(
				Rect2(sx - pad * 0.5, 68.0, sw + pad, 44.0 - float(si) * 3.0),
				Color(0.02, 0.04, 0.08, 0.045 * _corridor_shadow_alpha),
				true
			)

	if _dawn_shaft_alpha > 0.003:
		Painters.draw_dawn_window_light_shaft(self, _dawn_shaft_alpha, _dawn_shaft_time)

	if _listening_dark_alpha > 0.003:
		Painters.draw_four_edge_feather_glow(self, vp, Color(0.04, 0.07, 0.12), 160.0, _listening_dark_alpha * 0.72)

	if _alert_edge_red_alpha > 0.003:
		Painters.draw_four_edge_feather_glow(self, vp, Color("#E11D48"), 96.0, _alert_edge_red_alpha * 0.85)

	# 层 4：常驻局部视觉联动（动画 02 库存格呼吸金边与 0 费薄荷绿环、第 5 步牌底排筹码、第 8 步中环暗红电子锁与理智红边）
	if _offset_preview_active:
		var breath_o := 0.20 + 0.18 * sin(_clock_time * TAU / 0.90)
		for rim_d in _offset_preview_hud_rims:
			var r_box: Rect2 = rim_d["rect"]
			var in_c: Color = rim_d["inner_col"]
			var ha_c: Color = rim_d["halo_col"]
			GameDBType.draw_pill(self, r_box.grow(5.0), Color(0, 0, 0, 0), Color(ha_c.r, ha_c.g, ha_c.b, breath_o), 3, 13)
			GameDBType.draw_pill(self, r_box, Color(0, 0, 0, 0), Color(in_c.r, in_c.g, in_c.b, 0.88), 2, 10)
		if _offset_preview_zero_mint and _offset_preview_card != null and is_instance_valid(_offset_preview_card):
			var sh_c := _resolve_card_shield_pos(_offset_preview_card)
			var mint_a := lerpf(0.55, 0.95, 0.5 + 0.5 * sin(_clock_time * 5.2))
			draw_arc(sh_c, 18.5, 0.0, TAU, 32, Color("#34D399", mint_a), 2.4, true)

	for cid in _morning_parked_chips.keys():
		var arr_p: Array = _morning_parked_chips[cid]
		for item_p in arr_p:
			var pc := item_p as Dictionary
			var pt_t := float(pc["t"])
			if pt_t < 0.0:
				continue
			var pu := clampf(pt_t / float(pc["dur"]), 0.0, 1.0)
			var ease_pu := 1.0 - pow(1.0 - pu, 2.4)
			var p0_m: Vector2 = pc["p0"]
			var p1_m: Vector2 = pc["p1"]
			var p2_m: Vector2 = pc["p2"]
			var cur_mp := p0_m.bezier_interpolate(p0_m, p1_m, p2_m, ease_pu)
			draw_circle(cur_mp, 12.0, Color("#F59E0B", 0.24))
			var tex_m: Texture2D = pc["tex"] as Texture2D
			if tex_m != null:
				draw_texture_rect(tex_m, Rect2(cur_mp - Vector2(10.0, 10.0), Vector2(20.0, 20.0)), false)
			else:
				draw_circle(cur_mp, 8.5, Color("#F59E0B"))

	for mds in _morning_dissolve_sparks:
		var mu := clampf(float(mds["t"]) / float(mds["dur"]), 0.0, 1.0)
		var ma := 1.0 - mu
		var mp: Vector2 = mds["pos"]
		draw_circle(mp, lerpf(4.5, 1.2, mu), Color("#FDE047", ma))

	if _midring_sanity_rim_weight > 0.005:
		var san_a := (0.22 + 0.24 * (0.5 + 0.5 * sin(_clock_time * 5.2))) * _midring_sanity_rim_weight
		GameDBType.draw_pill(self, _midring_sanity_rect.grow(1.5), Color(0, 0, 0, 0), Color("#F43F5E", san_a), 2, 8)
	if _midring_sanity_soothe_alpha > 0.005:
		GameDBType.draw_pill(self, _midring_sanity_rect.grow(2.0), Color(0, 0, 0, 0), Color("#5EEAD4", 0.55 * _midring_sanity_soothe_alpha), 2, 9)

	if _midring_lock_alpha > 0.005:
		Painters.draw_midring_electronic_lock(
			self,
			_midring_lock_pos,
			_clock_time,
			_midring_lock_shackle_u,
			_midring_lock_alpha,
			_midring_lock_arcs,
			_midring_lock_arc_alpha
		)

	for mlb in _midring_laser_beams:
		var lt := float(mlb["t"])
		if lt < 0.0:
			continue
		var lu := clampf(lt / float(mlb["dur"]), 0.0, 1.0)
		var fade_l := 1.0 if lt <= float(mlb["dur"]) else clampf(1.0 - (lt - float(mlb["dur"])) / 0.08, 0.0, 1.0)
		var l_from: Vector2 = mlb["from_pos"]
		var l_to: Vector2 = l_from.lerp(mlb["to_pos"] as Vector2, pow(lu, 3.0))
		draw_line(l_from, l_to, Color("#3B82F6", 0.42 * fade_l), 9.0, true)
		draw_line(l_from, l_to, Color("#60A5FA", 0.85 * fade_l), 4.2, true)
		draw_line(l_from, l_to, Color("#EFF6FF", 0.98 * fade_l), 2.0, true)

	for mss in _midring_shatter_shards:
		var su := clampf(float(mss["t"]) / float(mss["dur"]), 0.0, 1.0)
		var sa := 1.0 - su
		var spos: Vector2 = mss["pos"]
		var srad := float(mss["rad"])
		var srot := float(mss["rot"])
		var scol := Color("#881337").lerp(Color("#64748B"), su)
		scol.a = sa
		var spts := PackedVector2Array([
			spos + Vector2(cos(srot), sin(srot)) * srad,
			spos + Vector2(cos(srot + 1.8), sin(srot + 1.8)) * (srad * 0.85),
			spos + Vector2(cos(srot + 3.5), sin(srot + 3.5)) * srad,
			spos + Vector2(cos(srot + 5.0), sin(srot + 5.0)) * (srad * 0.72)
		])
		draw_colored_polygon(spts, scol)

	# 层 5：波纹、第 3 步右半平面樱粉敲墙声波、流光弧线、蓝牌弹跳高光框与属性心脏搏动
	if _wall_seam_glow > 0.005:
		GameDBType.draw_pill(self, Rect2(372.0, 404.0, 10.0, 128.0), Color("#F472B6", 0.58 * _wall_seam_glow), Color(0, 0, 0, 0), 0, 5)

	for wr in _wall_ripples:
		var wu := clampf(float(wr["t"]) / float(wr["dur"]), 0.0, 1.0)
		var we := 1.0 - pow(1.0 - wu, 2.6)
		var worg: Vector2 = wr["origin"]
		var wcol: Color = wr["color"]
		var wrad := lerpf(float(wr["r0"]), float(wr["r1"]), we)
		var ww := lerpf(float(wr["w0"]), 0.9, wu)
		var wa := float(wr["a0"]) * (1.0 - wu)
		draw_arc(worg, wrad, -PI * 0.48, PI * 0.48, 44, Color(wcol.r, wcol.g, wcol.b, wa), ww, true)
		if bool(wr["dual"]):
			var rad_in := lerpf(10.0, 290.0, we)
			draw_arc(worg, rad_in, -PI * 0.48, PI * 0.48, 40, Color("#FBCFE8", wa * 0.75), maxf(0.8, ww * 0.68), true)

	for r in _ripples:
		var u := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var rad := lerpf(10.0, float(r["max_r"]), 1.0 - pow(1.0 - u, 3.0))
		var col: Color = r["color"]
		col.a = (1.0 - u) * 0.72
		var sw := float(r.get("start_w", 3.6))
		draw_arc(r["pos"] as Vector2, rad, 0.0, TAU, 48, col, lerpf(sw, maxf(0.8, sw * 0.30), u), true)

	for st_e in _synergy_tethers:
		var st_t := float(st_e["t"])
		if st_t < 0.0:
			continue
		var u_s := clampf(st_t / float(st_e["dur"]), 0.0, 1.0)
		var env_s := minf(1.0, u_s / 0.16) * (1.0 - pow(maxf(0.0, (u_s - 0.30) / 0.70), 1.6))
		if env_s <= 0.005:
			continue
		var sp0: Vector2 = st_e["p0"]
		var sp1: Vector2 = st_e["p1"]
		var sp2: Vector2 = st_e["p2"]
		var scol: Color = st_e["color"]
		var s_segs := 20
		var s_prev := sp0
		for si in range(1, s_segs + 1):
			var sf := float(si) / float(s_segs)
			var s_cur := sp0.bezier_interpolate(sp0, sp1, sp2, sf)
			draw_line(s_prev, s_cur, Color(scol.r, scol.g, scol.b, 0.32 * env_s), 4.8, true)
			var core_sc := scol.lightened(0.45)
			core_sc.a = 0.88 * env_s
			draw_line(s_prev, s_cur, core_sc, 1.8, true)
			s_prev = s_cur
		for pi in range(3):
			var pu := u_s * 1.48 - float(pi) * 0.20
			if pu > 0.0 and pu < 1.0:
				var p_pos := sp0.bezier_interpolate(sp0, sp1, sp2, pu)
				draw_circle(p_pos, 6.8, Color(scol.r, scol.g, scol.b, 0.35 * env_s))
				draw_circle(p_pos, 2.8, Color(0.95, 0.99, 1.0, 0.96 * env_s))

	for gs in _green_streams:
		var gst := float(gs["t"])
		if gst < 0.0:
			continue
		var gu := clampf(gst / float(gs["dur"]), 0.0, 1.0)
		var ge := _ease_quart_in_out(gu)
		var gp0: Vector2 = gs["p0"]
		var gp1: Vector2 = gs["p1"]
		var gp2: Vector2 = gs["p2"]
		var gcol: Color = gs["color"]
		var u_tail := maxf(0.0, ge - 0.34)
		var g_prev := gp0.bezier_interpolate(gp0, gp1, gp2, u_tail)
		var g_segs := 10
		for gi in range(1, g_segs + 1):
			var gf := float(gi) / float(g_segs)
			var g_cur := gp0.bezier_interpolate(gp0, gp1, gp2, lerpf(u_tail, ge, gf))
			draw_line(g_prev, g_cur, Color(gcol.r, gcol.g, gcol.b, 0.42 * gf), 7.5 * gf, true)
			draw_line(g_prev, g_cur, Color("#ECFDF5", 0.95 * gf), 2.6 * gf, true)
			g_prev = g_cur
		var head_g := gp0.bezier_interpolate(gp0, gp1, gp2, ge)
		draw_circle(head_g, 11.0, Color(gcol.r, gcol.g, gcol.b, 0.36))
		draw_circle(head_g, 5.8, Color("#ECFDF5", 0.98))

	for bcs in _blue_comet_streams:
		var bc_t := float(bcs["t"])
		if bc_t < 0.0:
			continue
		var bcu := clampf(bc_t / float(bcs["dur"]), 0.0, 1.0)
		var bce := pow(bcu, 3.2)
		var cp0: Vector2 = bcs["p0"]
		var cp1: Vector2 = bcs["p1"]
		var cp2: Vector2 = bcs["p2"]
		var cu_tail := maxf(0.0, bce - 0.38)
		var c_prev := cp0.bezier_interpolate(cp0, cp1, cp2, cu_tail)
		for ci in range(1, 13):
			var cf := float(ci) / 12.0
			var c_cur := cp0.bezier_interpolate(cp0, cp1, cp2, lerpf(cu_tail, bce, cf))
			draw_line(c_prev, c_cur, Color("#38BDF8", 0.56 * cf), 8.5 * cf, true)
			draw_line(c_prev, c_cur, Color("#E0F7FA", 0.96 * cf), 3.2 * cf, true)
			c_prev = c_cur
		var comet_head := cp0.bezier_interpolate(cp0, cp1, cp2, bce)
		var star_c := Painters.build_star_poly(comet_head, 8, 16.0, 9.0, 3.5, bcu * 2.4)
		draw_colored_polygon(star_c, Color("#E0F7FA", 0.96))

	for bhp in _blue_hop_plates:
		var bht := float(bhp["t"])
		if bht < 0.0:
			continue
		var bhu := clampf(bht / float(bhp["dur"]), 0.0, 1.0)
		var hop_dy := 0.0
		var hop_sc := 1.0
		if bht <= 0.085:
			var u_up := 1.0 - pow(1.0 - bht / 0.085, 2.0)
			hop_dy = lerpf(0.0, -11.0, u_up)
			hop_sc = lerpf(1.0, 1.07, u_up)
		elif bht <= 0.250:
			var u_dn := _ease_back_out((bht - 0.085) / 0.165)
			hop_dy = lerpf(-11.0, 0.0, u_dn)
			hop_sc = lerpf(1.07, 1.0, u_dn)
		var frame_a := 1.0 - pow(bhu, 1.5)
		var rim_col := Color("#FBBF24").lerp(Color("#38BDF8"), bhu) if bool(bhp["is_auto_draw"]) else Color("#38BDF8")
		var bp: Vector2 = (bhp["pos"] as Vector2) + Vector2(0.0, hop_dy)
		var hw := 86.0 * hop_sc
		var hh := 54.0 * hop_sc
		GameDBType.draw_pill(self, Rect2(bp - Vector2(hw, hh), Vector2(hw * 2.0, hh * 2.0)), Color(rim_col.r, rim_col.g, rim_col.b, 0.10 * frame_a), Color(rim_col.r, rim_col.g, rim_col.b, 0.92 * frame_a), 3, 9)
		var star_b := Painters.build_star_poly(bp + Vector2(hw - 10.0, -hh + 10.0), 8, 18.0 * frame_a, 10.0 * frame_a, 2.8, bhu * 0.6)
		draw_colored_polygon(star_b, Color("#F8FAFC", 0.92 * frame_a))

	for btf in _blue_token_flashes:
		var tft := float(btf["t"])
		if tft < 0.0:
			continue
		var tfu := clampf(tft / float(btf["dur"]), 0.0, 1.0)
		var b_center: Vector2 = btf["blue_pos"]
		if bool(btf["full_burst"]):
			var cnt := int(btf["count"])
			var sc_f := 1.30
			var col_f := Color("#FEF08A").lerp(Color("#FFFFFF"), sin(tfu * PI))
			for ti in range(cnt):
				var tc := b_center + Vector2(-68.0 + float(ti) * 16.0, 34.0)
				var sz_t := 12.0 * sc_f
				GameDBType.draw_pill(self, Rect2(tc - Vector2(sz_t * 0.5, sz_t * 0.5), Vector2(sz_t, sz_t)), col_f, Color("#FFFFFF"), 1, 3)
		else:
			var s_idx := int(btf["slot_idx"])
			var tc2 := b_center + Vector2(-68.0 + float(s_idx) * 16.0, 34.0)
			var sc_c := lerpf(1.35, 1.0, _ease_back_out(tfu))
			var sz_c := 12.0 * sc_c
			GameDBType.draw_pill(self, Rect2(tc2 - Vector2(sz_c * 0.5, sz_c * 0.5), Vector2(sz_c, sz_c)), Color("#F59E0B", 1.0 - tfu * 0.4), Color("#FDE047"), 2, 3)

	for spr in _slot_pop_rings:
		var spu := clampf(float(spr["t"]) / float(spr["dur"]), 0.0, 1.0)
		var spa := 1.0 - spu
		var sp_col: Color = spr["color"]
		var sp_rect: Rect2 = spr["rect"]
		var peak_s := float(spr["peak_scale"])
		var cur_s := lerpf(1.0, peak_s, spu / 0.35) if spu < 0.35 else lerpf(peak_s, 1.0, _ease_back_out((spu - 0.35) / 0.65))
		var sc_sz := sp_rect.size * cur_s
		var sc_r := Rect2(sp_rect.get_center() - sc_sz * 0.5, sc_sz)
		GameDBType.draw_pill(self, sc_r, Color(sp_col.r, sp_col.g, sp_col.b, 0.16 * spa), Color(sp_col.r, sp_col.g, sp_col.b, 0.88 * spa), 2, 9)
		draw_arc(spr["pos"] as Vector2, lerpf(8.0, 26.0, 1.0 - pow(1.0 - spu, 2.4)), 0.0, TAU, 28, Color(sp_col.r, sp_col.g, sp_col.b, 0.72 * spa), 2.0, true)

	for sw in _sanity_wisps:
		var swt := float(sw["t"])
		if swt < 0.0:
			continue
		var swu := clampf(swt / float(sw["dur"]), 0.0, 1.0)
		var swe := 0.5 - 0.5 * cos(swu * PI)
		var wp := _cubic_bezier(sw["p0"], sw["c1"], sw["c2"], sw["p3"], swe)
		var wp_prev := _cubic_bezier(sw["p0"], sw["c1"], sw["c2"], sw["p3"], maxf(0.0, swe - 0.12))
		draw_line(wp_prev, wp, Color("#2DD4BF", 0.42), 4.0, true)
		draw_circle(wp, 14.0, Color("#2DD4BF", 0.36))
		draw_circle(wp, 5.5, Color("#99F6E4", 0.96))

	for ah in _attr_heartbeats:
		var aht := float(ah["t"])
		if aht < 0.0 or aht > 0.250:
			continue
		var beat_sc := 1.0
		if aht < 0.055:
			beat_sc = lerpf(1.00, 1.16, 1.0 - pow(1.0 - aht / 0.055, 2.0))
		elif aht < 0.095:
			beat_sc = lerpf(1.16, 1.05, (aht - 0.055) / 0.040)
		elif aht < 0.135:
			beat_sc = lerpf(1.05, 1.20, 1.0 - pow(1.0 - (aht - 0.095) / 0.040, 2.0))
		else:
			beat_sc = lerpf(1.20, 1.00, _ease_back_out((aht - 0.135) / 0.115))
		var ah_col: Color = ah["color"]
		var ah_a := 1.0 - clampf((aht - 0.180) / 0.070, 0.0, 1.0)
		var ar: Rect2 = ah["rect"]
		var ar_sz := ar.size * beat_sc
		var ar_scaled := Rect2(ar.get_center() - ar_sz * 0.5, ar_sz)
		GameDBType.draw_pill(self, ar_scaled, Color("#1D222D", 0.72 * ah_a), Color(ah_col.r, ah_col.g, ah_col.b, 0.95 * ah_a), 2, 6)
		var exp_r: Rect2 = ah["exp_rect"]
		if exp_r.size.x > 4.0:
			var er_sz := exp_r.size * (1.0 + (beat_sc - 1.0) * 0.65)
			var er_scaled := Rect2(exp_r.get_center() - er_sz * 0.5, er_sz)
			GameDBType.draw_pill(self, er_scaled, Color(ah_col.r, ah_col.g, ah_col.b, 0.12 * ah_a), Color("#F59E0B", 0.88 * ah_a), 2, 10)
			var ec0 := exp_r.get_center()
			var ec2 := ar.get_center()
			var ec1 := (ec0 + ec2) * 0.5 + Vector2(-24.0, 0.0)
			var prev_e := ec0
			for ei in range(1, 9):
				var ef := float(ei) / 8.0
				var cur_e := ec0.bezier_interpolate(ec0, ec1, ec2, ef)
				draw_line(prev_e, cur_e, Color("#FDE047", 0.75 * ah_a), 2.2, true)
				prev_e = cur_e

	for npp in _night_prod_particles:
		var npt := float(npp["t"])
		if npt < 0.0:
			continue
		var npu := clampf(npt / float(npp["dur"]), 0.0, 1.0)
		var npe := pow(npu, 2.4)
		var np_pos := (npp["p0"] as Vector2).bezier_interpolate(npp["p0"], npp["p1"], npp["p2"], npe)
		var np_col: Color = npp["color"]
		draw_circle(np_pos, 9.0, Color(np_col.r, np_col.g, np_col.b, 0.34))
		var np_tex: Texture2D = npp["tex"] as Texture2D
		if np_tex != null:
			draw_texture_rect(np_tex, Rect2(np_pos - Vector2(7.5, 7.5), Vector2(15.0, 15.0)), false)
		else:
			draw_circle(np_pos, 5.5, np_col)

	for gcp in _ghost_clue_previews:
		var gct := float(gcp["t"])
		var gtex: Texture2D = gcp["tex"] as Texture2D
		var gorg: Vector2 = gcp["origin"]
		var gbox: Rect2 = gcp["box_rect"]
		for gi in range(2):
			var sub_t := gct - float(gi) * 0.045
			if sub_t < 0.0 or sub_t > 0.580:
				continue
			var dy_g := 0.0
			var a_g := 0.52
			if sub_t < 0.280:
				var u_up := sin((sub_t / 0.280) * PI * 0.5)
				dy_g = lerpf(0.0, -44.0, u_up)
				a_g = 0.52 * u_up
			elif sub_t < 0.360:
				dy_g = -44.0
				a_g = 0.52
			else:
				var u_ret := clampf((sub_t - 0.360) / 0.220, 0.0, 1.0)
				dy_g = lerpf(-44.0, 0.0, u_ret * u_ret * u_ret)
				a_g = 0.52 * (1.0 - u_ret)
			var dx_g := -10.0 if gi == 0 else 10.0
			var gpt := gorg + Vector2(dx_g, dy_g)
			draw_arc(gpt, 11.5, 0.0, TAU, 24, Color("#6EE7B7", 0.65 * (a_g / 0.52)), 1.2, true)
			if gtex != null:
				draw_texture_rect(gtex, Rect2(gpt - Vector2(9.0, 9.0), Vector2(18.0, 18.0)), false, Color(1.0, 1.0, 1.0, a_g))
			else:
				draw_circle(gpt, 7.5, Color("#10B981", a_g))
		if gct >= 0.420:
			var rim_u := clampf((gct - 0.420) / 0.205, 0.0, 1.0)
			GameDBType.draw_pill(self, gbox.grow(1.5), Color(0, 0, 0, 0), Color("#34D399", 0.86 * (1.0 - rim_u)), 2, 6)

	for ap in _avatar_pulses:
		var apu := clampf(float(ap["t"]) / float(ap["dur"]), 0.0, 1.0)
		var ar_p: Rect2 = ap["rect"]
		var asc := lerpf(1.0, 1.08, sin(apu * PI))
		var asz := ar_p.size * asc
		GameDBType.draw_pill(self, Rect2(ar_p.get_center() - asz * 0.5, asz), Color(0, 0, 0, 0), Color("#38BDF8", 0.88 * (1.0 - apu)), 2, 14)

	for spm in _sanity_peel_motes:
		var spt := float(spm["t"])
		if spt < 0.0:
			continue
		var spu := clampf(spt / float(spm["dur"]), 0.0, 1.0)
		var sp_org: Vector2 = spm["origin"]
		var sp_pos := sp_org + Vector2(float(spm["drift_x"]) * spu, float(spm["drop_y"]) * spu * spu)
		var sp_col2: Color = spm["color"]
		sp_col2.a = 1.0 - spu
		draw_circle(sp_pos, float(spm["rad"]) * (1.0 - spu * 0.35), sp_col2)

	for tn in _truth_nails:
		var tnt := float(tn["t"])
		if tnt < 0.0:
			continue
		var f_dur := float(tn["fall_dur"])
		var t_pos: Vector2 = tn["target_pos"]
		var cur_np := t_pos
		var cur_ns := 1.0
		var cur_na := 1.0
		if tnt < f_dur:
			var fu := pow(tnt / f_dur, 3.0)
			cur_np = (t_pos + Vector2(0.0, -24.0)).lerp(t_pos, fu)
			cur_ns = lerpf(1.55, 1.0, fu)
		else:
			var hu := clampf((tnt - f_dur) / (float(tn["total_dur"]) - f_dur), 0.0, 1.0)
			cur_na = 1.0 - hu
		var nsz := 28.0 * cur_ns
		draw_circle(cur_np, nsz * 0.62, Color("#38BDF8", 0.34 * cur_na))
		var t_tex: Texture2D = tn["tex"] as Texture2D
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(cur_np - Vector2(nsz * 0.5, nsz * 0.5), Vector2(nsz, nsz)), false, Color(1.0, 1.0, 1.0, cur_na))
		else:
			draw_circle(cur_np, nsz * 0.38, Color("#2563EB", cur_na))

	for rff in _req_flip_flashes:
		var rfu := clampf(float(rff["t"]) / float(rff["dur"]), 0.0, 1.0)
		var rfa := 1.0 - rfu
		var rrect: Rect2 = rff["rect"]
		GameDBType.draw_pill(self, rrect.grow(2.0), Color("#10B981", 0.22 * rfa), Color("#6EE7B7", 0.92 * rfa), 2, 6)
		draw_arc(rrect.get_center(), lerpf(10.0, 22.0, 1.0 - pow(1.0 - rfu, 2.2)), 0.0, TAU, 28, Color("#6EE7B7", 0.85 * rfa), 2.0, true)

	for bf in _blue_flares:
		var u_b := clampf(float(bf["t"]) / float(bf["dur"]), 0.0, 1.0)
		var b_alpha := 1.0 - pow(u_b, 1.65)
		if b_alpha <= 0.005:
			continue
		var b_pos: Vector2 = bf["pos"]
		var b_col: Color = bf["color"]
		var ease_b := 1.0 - pow(1.0 - u_b, 3.0)
		var r_outer := lerpf(16.0, 108.0, ease_b)
		var r_inner := lerpf(10.0, 68.0, 1.0 - pow(1.0 - u_b, 2.2))
		draw_arc(b_pos, r_outer, 0.0, TAU, 48, Color(0.04, 0.08, 0.16, 0.56 * b_alpha), 5.4, true)
		draw_arc(b_pos, r_outer, 0.0, TAU, 48, Color(b_col.r, b_col.g, b_col.b, 0.94 * b_alpha), 2.8, true)
		draw_arc(b_pos, r_inner, 0.0, TAU, 40, Color(0.93, 0.98, 1.0, 0.90 * b_alpha), 2.2, true)
		var burst_scale := 0.65 + 0.35 * sin(minf(1.0, u_b * 3.2) * PI * 0.5)
		var p_len := lerpf(62.0, 26.0, u_b) * burst_scale
		var s_len := p_len * 0.68
		var waist := lerpf(9.5, 3.2, u_b)
		var rot_b := u_b * 0.26
		draw_colored_polygon(Painters.build_star_poly(b_pos, 8, p_len * 1.24, s_len * 1.24, waist * 1.35, rot_b), Color(b_col.r, b_col.g, b_col.b, 0.38 * b_alpha))
		draw_colored_polygon(Painters.build_star_poly(b_pos, 8, p_len, s_len, waist, rot_b), Color(0.96, 0.99, 1.0, 0.95 * b_alpha))
		draw_circle(b_pos, lerpf(8.5, 3.0, u_b), Color(1.0, 1.0, 1.0, 0.98 * b_alpha))

	for imp in _card_impacts:
		var u_i := clampf(float(imp["t"]) / float(imp["dur"]), 0.0, 1.0)
		var i_alpha := 1.0 - pow(u_i, 1.75)
		if i_alpha <= 0.005:
			continue
		var ipos: Vector2 = imp["pos"]
		var ikind := String(imp["kind"])
		if ikind == "green":
			var sweep_u := minf(1.0, u_i / 0.58)
			var x_left := ipos.x - 120.0
			var x_head := x_left + 240.0 * sweep_u
			var ecg_pts := PackedVector2Array()
			var px := x_left
			while px <= x_head + 0.5:
				var cl_x := minf(px, x_head)
				var nx := (cl_x - ipos.x) / 120.0
				ecg_pts.append(Vector2(cl_x, ipos.y + _ecg_wave_offset(nx)))
				px += 4.0
			if ecg_pts.size() >= 2:
				draw_polyline(ecg_pts, Color("#10B981", 0.38 * i_alpha), 6.2, true)
				draw_polyline(ecg_pts, Color("#6EE7B7", 0.96 * i_alpha), 2.5, true)
				var tip_p := ecg_pts[ecg_pts.size() - 1]
				draw_circle(tip_p, 11.0, Color("#34D399", 0.34 * i_alpha))
				draw_circle(tip_p, 4.2, Color("#ECFDF5", 0.98 * i_alpha))
		elif ikind == "blue":
			var b_hw := 78.0
			var b_hh := 108.0
			var scan_ease := 1.0 - pow(1.0 - u_i, 2.0)
			var scan_y := lerpf(ipos.y + b_hh, ipos.y - b_hh, scan_ease)
			var scan_env := sin(u_i * PI)
			var trail_h := minf(28.0, (ipos.y + b_hh) - scan_y)
			if trail_h > 1.0:
				draw_rect(Rect2(ipos.x - b_hw, scan_y, b_hw * 2.0, trail_h), Color("#0EA5E9", 0.20 * scan_env), true)
			draw_line(Vector2(ipos.x - b_hw - 8.0, scan_y), Vector2(ipos.x + b_hw + 8.0, scan_y), Color("#38BDF8", 0.52 * scan_env), 6.0, true)
			draw_line(Vector2(ipos.x - b_hw - 6.0, scan_y), Vector2(ipos.x + b_hw + 6.0, scan_y), Color("#E0F2FE", 0.96 * scan_env), 2.2, true)
		elif ikind == "red":
			var slash_u := minf(1.0, u_i / 0.30)
			var s_start := ipos + Vector2(-112.0, -78.0)
			var s_end := s_start.lerp(ipos + Vector2(112.0, 78.0), slash_u)
			draw_line(s_start, s_end, Color("#E11D48", 0.44 * i_alpha), lerpf(12.0, 5.0, u_i), true)
			draw_line(s_start, s_end, Color("#FB7185", 0.90 * i_alpha), 4.2, true)
			draw_line(s_start, s_end, Color("#FFE4E6", 0.98 * i_alpha), 1.8, true)
			var seal_r := lerpf(18.0, 58.0, 1.0 - pow(1.0 - u_i, 2.4))
			var seal_pts := PackedVector2Array([
				ipos + Vector2(0.0, -seal_r),
				ipos + Vector2(seal_r * 1.15, 0.0),
				ipos + Vector2(0.0, seal_r),
				ipos + Vector2(-seal_r * 1.15, 0.0),
				ipos + Vector2(0.0, -seal_r)
			])
			draw_polyline(seal_pts, Color("#FB7185", 0.72 * i_alpha), 2.0, true)

	# 层 6：飞行实体卡牌（第 5 步晨光翻牌、第 3 步樱粉滑入牌、动画 03A/03B/03C 绿蓝红差异化落地、通用摸弃牌）与飞行筹码
	for dfc in _dawn_flip_cards:
		var dft := float(dfc["t"])
		if dft < 0.220 or bool(dfc["node_revealed"]):
			continue
		var drect_f: Rect2 = dfc["rect"]
		var cn_df: Control = dfc.get("node", null) as Control
		if cn_df != null and is_instance_valid(cn_df):
			drect_f = cn_df.get_global_rect()
		var enter_u := clampf((dft - 0.220) / 0.140, 0.0, 1.0)
		var enter_dy := lerpf(18.0, 0.0, 1.0 - pow(1.0 - enter_u, 2.0))
		var enter_a := enter_u
		var f_start := float(dfc["flip_start"])
		var f_dur := float(dfc["flip_dur"])
		var flip_x_d := 1.0
		var show_front_d := false
		var glint_env_d := 0.0
		if dft >= f_start:
			var fu_d := clampf((dft - f_start) / f_dur, 0.0, 1.0)
			var ease_f := 0.5 - 0.5 * cos(fu_d * PI)
			flip_x_d = maxf(0.04, absf(cos(ease_f * PI)))
			show_front_d = ease_f >= 0.5
			glint_env_d = sin(fu_d * PI)
		var center_df := drect_f.get_center() + Vector2(0.0, enter_dy)
		draw_set_transform(center_df, 0.0, Vector2(flip_x_d, 1.0))
		if not show_front_d:
			Painters.draw_deck_card_back(self, tree_back_ic, drect_f.size.x, drect_f.size.y, enter_a)
		else:
			Painters.draw_standard_card_front(self, db, dfc["style"] as Dictionary, drect_f.size.x, drect_f.size.y, enter_a)
		if glint_env_d > 0.02:
			draw_rect(Rect2(-24.0, -drect_f.size.y * 0.48, 48.0, drect_f.size.y * 0.96), Color(0.95, 0.98, 1.0, 0.48 * glint_env_d), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for sgc in _sakura_glide_cards:
		var sgt := float(sgc["t"])
		var g_dur := float(sgc["glide_dur"])
		var u_sg := clampf(sgt / g_dur, 0.0, 1.0)
		var ease_sg := 1.0 - pow(1.0 - u_sg, 3.0)
		var sp_p := (sgc["p0"] as Vector2).bezier_interpolate(sgc["p0"], sgc["p1"], sgc["p2"], ease_sg)
		var alpha_sg := clampf(sgt / 0.140, 0.0, 1.0)
		if sgt > g_dur:
			alpha_sg = 1.0 - clampf((sgt - g_dur) / 0.260, 0.0, 1.0)
		var rim_a_sg := 1.0 - clampf((sgt - g_dur) / 0.260, 0.0, 1.0)
		var rot_sg := _bezier_tangent_tilt(sgc["p0"], sgc["p1"], sgc["p2"], ease_sg, 0.18) * (1.0 - u_sg)
		draw_set_transform(sp_p, rot_sg, Vector2.ONE)
		GameDBType.draw_pill(self, Rect2(-98.0, -138.0, 196.0, 276.0), Color("#F472B6", 0.16 * rim_a_sg), Color("#F472B6", 0.82 * rim_a_sg), 3, 13)
		if sgt <= g_dur:
			Painters.draw_standard_card_front(self, db, sgc["style"] as Dictionary, 188.0, 268.0, alpha_sg)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 动画 03A 绿牌飞行与化光归叠
	for gr in _green_resolutions:
		var gt := float(gr["t"])
		var g_pos: Vector2
		var g_sc := 1.0
		var g_rot := 0.0
		var g_alpha := 1.0
		var glow_tint := 0.0
		if gt < 0.260:
			var u_in := 1.0 - pow(1.0 - gt / 0.260, 3.0)
			g_pos = (gr["from_pos"] as Vector2).bezier_interpolate(gr["from_pos"], gr["ctrl_in"], gr["stage_pos"], u_in)
			g_sc = lerpf(1.00, 0.96, u_in)
			g_rot = _bezier_tangent_tilt(gr["from_pos"], gr["ctrl_in"], gr["stage_pos"], u_in, 0.18) * (1.0 - u_in)
		elif gt < 0.420:
			g_pos = gr["stage_pos"]
			g_sc = 0.96
			glow_tint = sin(((gt - 0.260) / 0.160) * PI)
		else:
			var u_out := _ease_cubic_in_out((gt - 0.420) / 0.360)
			var stg: Vector2 = gr["stage_pos"]
			var dst: Vector2 = gr["stack_dest_pos"]
			g_pos = _cubic_bezier(stg, stg + Vector2(-120.0, -34.0), dst + Vector2(110.0, -48.0), dst, u_out)
			g_sc = lerpf(0.96, 0.42, u_out)
			if gt > 0.700:
				g_alpha = 0.94 * (1.0 - (gt - 0.700) / 0.080)
			else:
				g_alpha = 0.94
		draw_set_transform(g_pos, g_rot, Vector2(g_sc, g_sc))
		Painters.draw_standard_card_front(self, db, gr["style"] as Dictionary, 188.0, 268.0, g_alpha)
		if glow_tint > 0.02:
			GameDBType.draw_pill(self, Rect2(-94.0, -134.0, 188.0, 268.0), Color("#A7F3D0", 0.34 * glow_tint), Color("#6EE7B7", 0.85 * glow_tint), 2, 10)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 动画 03B 蓝牌折叠变形为深石板金属仪器板、落锁铆钉火花与顶边蓝监测光带
	for br in _blue_resolutions:
		var bt := float(br["t"])
		var sl_pos: Vector2 = br["slot_pos"]
		var hv_pos: Vector2 = br["hover_pos"]
		if bt < 0.560:
			var b_center := hv_pos
			var morph_u := 0.0
			var press_dy := 0.0
			var b_rot := 0.0
			if bt < 0.250:
				var u_fly := 1.0 - pow(1.0 - bt / 0.280, 3.0)
				b_center = (br["from_pos"] as Vector2).bezier_interpolate(br["from_pos"], br["ctrl_in"], hv_pos, u_fly)
				b_rot = _bezier_tangent_tilt(br["from_pos"], br["ctrl_in"], hv_pos, u_fly, 0.18) * (1.0 - u_fly)
			elif bt < 0.440:
				if bt < 0.280:
					var u_fly2 := 1.0 - pow(1.0 - bt / 0.280, 3.0)
					b_center = (br["from_pos"] as Vector2).bezier_interpolate(br["from_pos"], br["ctrl_in"], hv_pos, u_fly2)
				morph_u = _ease_quart_in_out((bt - 0.250) / 0.190)
			elif bt < 0.520:
				morph_u = 1.0
				var u_drop := pow((bt - 0.440) / 0.080, 4.0)
				b_center = hv_pos.lerp(sl_pos, u_drop)
			else:
				morph_u = 1.0
				b_center = sl_pos
				var u_reb := (bt - 0.520) / 0.040
				press_dy = lerpf(2.5, 0.0, 1.0 - (1.0 - u_reb) * (1.0 - u_reb))
			if absf(b_rot) > 0.002 and morph_u < 0.02:
				draw_set_transform(b_center, b_rot, Vector2.ONE)
				Painters.draw_standard_card_front(self, db, br["style"] as Dictionary, 188.0, 268.0, 1.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				Painters.draw_blue_morphing_plate(self, db, br["style"] as Dictionary, b_center, morph_u, press_dy, 1.0)

		# 530 ~ 740ms：沿 172x108 仪器板顶栏上沿扫过蓝色监测光带
		if bt >= 0.530:
			var u_band := 1.0 - pow(1.0 - clampf((bt - 0.530) / 0.210, 0.0, 1.0), 3.0)
			var slot_tl := sl_pos - Vector2(86.0, 54.0)
			var band_y := slot_tl.y + 2.5
			var x_min_b := slot_tl.x + 6.0
			var x_max_b := slot_tl.x + 166.0
			var head_bx := lerpf(x_min_b, x_max_b, u_band)
			var fade_b := 1.0 - pow(u_band, 3.0) * 0.65
			var tail_start := maxf(x_min_b, head_bx - 46.0)
			var segs_b := 6
			for sbi in range(segs_b):
				var f0 := float(sbi) / float(segs_b)
				var f1 := float(sbi + 1) / float(segs_b)
				var sx0 := lerpf(tail_start, head_bx, f0)
				var sx1 := lerpf(tail_start, head_bx, f1)
				draw_rect(Rect2(sx0, band_y - 1.6, maxf(0.5, sx1 - sx0), 3.2), Color("#0EA5E9", 0.85 * f1 * fade_b), true)
			draw_rect(Rect2(maxf(x_min_b, head_bx - 8.0), band_y - 1.8, 8.0, 3.6), Color("#E0F2FE", 0.96 * fade_b), true)

	for rs in _blue_rivet_sparks:
		var rsu := clampf(float(rs["t"]) / float(rs["dur"]), 0.0, 1.0)
		var rse := 1.0 - pow(1.0 - rsu, 3.0)
		var rsa := 1.0 - rsu
		var rpt: Vector2 = rs["pos"]
		var arm_rs := lerpf(15.0, 3.5, rse)
		draw_colored_polygon(Painters.build_star_poly(rpt, 4, arm_rs * 1.3, arm_rs * 1.3, 3.0, 0.0), Color("#38BDF8", 0.48 * rsa))
		draw_colored_polygon(Painters.build_star_poly(rpt, 4, arm_rs, arm_rs, 2.0, 0.0), Color("#F8FAFC", 0.96 * rsa))
		draw_circle(rpt + (rs["dir1"] as Vector2) * rse, lerpf(2.2, 0.7, rsu), Color("#7DD3FC", rsa))
		draw_circle(rpt + (rs["dir2"] as Vector2) * rse, lerpf(2.0, 0.6, rsu), Color("#E0F2FE", rsa))

	# 动画 03C 红牌蓄势重拍 -> 原地 3D 余弦翻面露出倒垂双叉树深红牌背 -> 滑入已结算事件区 (290, 687)
	for rr in _red_resolutions:
		var rt := float(rr["t"])
		var r_pos: Vector2
		var r_sc := 1.0
		var flip_x_r := 1.0
		var skew_y_r := 0.0
		var show_back_r := false
		var r_alpha := 1.0
		var sheen_u_r := -1.0

		if rt < 0.070:
			var u1 := 1.0 - (1.0 - rt / 0.070) * (1.0 - rt / 0.070)
			r_pos = (rr["from_pos"] as Vector2).lerp(rr["lift_pos"] as Vector2, u1)
			r_sc = lerpf(1.00, 1.12, u1)
		elif rt < 0.210:
			var u2 := pow((rt - 0.070) / 0.140, 4.0)
			r_pos = (rr["lift_pos"] as Vector2).lerp(rr["slam_pos"] as Vector2, u2)
			r_sc = lerpf(1.12, 1.00, u2)
		elif rt < 0.360:
			r_pos = rr["slam_pos"]
			r_sc = 1.00
		elif rt < 0.600:
			var raw_fu := (rt - 0.360) / 0.240
			var flip_u := 0.5 - 0.5 * cos(raw_fu * PI)
			var slm_p: Vector2 = rr["slam_pos"]
			var float_dy := -14.0 * sin(raw_fu * PI) - 4.0 * raw_fu
			r_pos = slm_p + Vector2(0.0, float_dy)
			flip_x_r = maxf(0.04, absf(cos(flip_u * PI)))
			skew_y_r = sin(flip_u * PI) * 0.08
			show_back_r = flip_u >= 0.5
			sheen_u_r = raw_fu
		else:
			show_back_r = true
			var u_arc := _ease_cubic_in_out((rt - 0.600) / 0.320)
			var p_start: Vector2 = (rr["slam_pos"] as Vector2) + Vector2(0.0, -4.0)
			var p_end: Vector2 = rr["settled_pill_pos"]
			var p_ctrl := p_start.lerp(p_end, 0.45) + Vector2(-46.0, -52.0)
			r_pos = p_start.bezier_interpolate(p_start, p_ctrl, p_end, u_arc)
			r_sc = lerpf(1.00, 0.36, u_arc)
			if rt > 0.860:
				r_alpha = 1.0 - (rt - 0.860) / 0.060

		var xform_r := Transform2D(
			Vector2(r_sc * flip_x_r, skew_y_r * r_sc * flip_x_r),
			Vector2(0.0, r_sc),
			r_pos
		)
		draw_set_transform_matrix(xform_r)
		if not show_back_r:
			Painters.draw_standard_card_front(self, db, rr["style"] as Dictionary, 188.0, 268.0, r_alpha)
		else:
			Painters.draw_red_event_tree_card_back(self, xform_r, tree_back_ic, 188.0, 268.0, r_alpha)
		if sheen_u_r >= 0.0:
			var sh_env := sin(sheen_u_r * PI)
			var sx_r := lerpf(-80.0, 80.0, sheen_u_r)
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx_r - 22.0, -130.0),
				Vector2(sx_r + 8.0, -130.0),
				Vector2(sx_r + 28.0, 130.0),
				Vector2(sx_r - 2.0, 130.0)
			]), Color(1.0, 0.88, 0.92, 0.46 * sh_env * r_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 既有通用出牌飞行、摸牌翻面弧线与弃牌轨迹
	for fc in _flying_cards:
		var tf := float(fc["t"])
		if tf < 0.0:
			continue
		var u_c := clampf(tf / float(fc["dur"]), 0.0, 1.0)
		var ease_c := 1.0 - pow(1.0 - u_c, 2.5)
		var p0_c: Vector2 = fc["p0"]
		var p1_c: Vector2 = fc["p1"]
		var p2_c: Vector2 = fc["p2"]
		var c_col: Color = fc["color"]
		var wake_span := 0.28
		var w_prev := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, maxf(0.0, ease_c - wake_span))
		for wi in range(1, 9):
			var wf := float(wi) / 8.0
			var wu := lerpf(maxf(0.0, ease_c - wake_span), ease_c, wf)
			var w_cur := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, wu)
			var w_fade := wf * (1.0 - u_c * 0.35)
			draw_line(w_prev, w_cur, Color(c_col.r, c_col.g, c_col.b, 0.22 * w_fade), lerpf(4.0, 18.0, wf), true)
			w_prev = w_cur
		var pos_c := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, ease_c)
		var sc_c := lerpf(0.98, 0.72, u_c)
		var rot_c := _bezier_tangent_tilt(p0_c, p1_c, p2_c, ease_c, 0.22) * (1.0 - pow(u_c, 3.0) * 0.65)
		draw_set_transform(pos_c, rot_c, Vector2(sc_c, sc_c))
		Painters.draw_standard_card_front(self, db, fc, 156.0, 220.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for dc in _draw_arc_cards:
		var td := float(dc["t"])
		if td < 0.0:
			continue
		var u_d := clampf(td / float(dc["dur"]), 0.0, 1.0)
		var ease_d := 1.0 - pow(1.0 - u_d, 2.4)
		var p0_d: Vector2 = dc["p0"]
		var p1_d: Vector2 = dc["p1"]
		var p2_d: Vector2 = dc["p2"]
		var tail_span := 0.34
		var prev_pt := p0_d.bezier_interpolate(p0_d, p1_d, p2_d, maxf(0.0, ease_d - tail_span))
		for si in range(1, 11):
			var frac := float(si) / 10.0
			var su := lerpf(maxf(0.0, ease_d - tail_span), ease_d, frac)
			var cur_pt := p0_d.bezier_interpolate(p0_d, p1_d, p2_d, su)
			var fade := frac * (1.0 - u_d * 0.35)
			draw_line(prev_pt, cur_pt, Color("#38BDF8", 0.24 * fade), lerpf(2.0, 13.0, frac), true)
			var core_c := Color("#32C9DC").lerp(Color("#E0F7FA"), frac * 0.65)
			core_c.a = 0.68 * fade
			draw_line(prev_pt, cur_pt, core_c, lerpf(1.0, 4.8, frac), true)
			prev_pt = cur_pt

		var pos_d := p0_d.bezier_interpolate(p0_d, p1_d, p2_d, ease_d)
		var sc_d := lerpf(0.58, 0.94, ease_d)
		var rot_d := _bezier_tangent_tilt(p0_d, p1_d, p2_d, ease_d, 0.26) * (1.0 - pow(u_d, 3.2) * 0.72)
		var flip_x := 1.0
		var show_front := false
		if u_d < 0.48:
			flip_x = 1.0
			show_front = false
		elif u_d <= 0.64:
			var flip_u2 := (u_d - 0.48) / 0.16
			flip_x = maxf(0.06, absf(cos(flip_u2 * PI)))
			show_front = (flip_u2 >= 0.5) and bool(dc["has_def"])
		else:
			flip_x = 1.0
			show_front = bool(dc["has_def"])

		draw_set_transform(pos_d, rot_d, Vector2(sc_d * flip_x, sc_d))
		if not show_front:
			Painters.draw_deck_card_back(self, tree_back_ic, 142.0, 200.0, 1.0)
		else:
			Painters.draw_standard_card_front(self, db, dc, 142.0, 200.0, 1.0)
		if u_d >= 0.46 and u_d <= 0.66:
			var glint_u := (u_d - 0.46) / 0.20
			var glint_env := sin(glint_u * PI)
			var gx := lerpf(-64.0, 64.0, glint_u)
			draw_colored_polygon(PackedVector2Array([
				Vector2(gx - 22.0, -96.0),
				Vector2(gx + 6.0, -96.0),
				Vector2(gx + 26.0, 96.0),
				Vector2(gx - 2.0, 96.0)
			]), Color(0.86, 0.98, 1.0, 0.68 * glint_env))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if u_d >= 0.47 and u_d <= 0.65:
			var blade_env := sin(((u_d - 0.47) / 0.18) * PI)
			var b_dir := Vector2(74.0, -96.0) * sc_d
			draw_line(pos_d - b_dir, pos_d + b_dir, Color("#38BDF8", 0.46 * blade_env), 7.5, true)
			draw_line(pos_d - b_dir * 0.92, pos_d + b_dir * 0.92, Color("#E0F7FA", 0.95 * blade_env), 2.4, true)

	for df in _discard_flight_cards:
		var tdf := float(df["t"])
		if tdf < 0.0:
			continue
		var u_f := clampf(tdf / float(df["dur"]), 0.0, 1.0)
		var f_from: Vector2 = df["from_pos"]
		var f_to: Vector2 = df["to_pos"]
		var f_col: Color = df["color"]
		for gi: int in [3, 2, 1]:
			var lag_u := u_f - float(gi) * 0.062
			if lag_u <= 0.01:
				continue
			var g_state := _eval_discard_trajectory(f_from, f_to, lag_u)
			var g_pos2: Vector2 = g_state["pos"]
			var g_sc2 := float(g_state["scale"])
			var gw := 142.0 * g_sc2
			var gh := 200.0 * g_sc2
			var grect := Rect2(g_pos2 - Vector2(gw * 0.5, gh * 0.5), Vector2(gw, gh))
			var g_alpha2 := (0.31 - float(gi) * 0.07) * (1.0 - u_f * 0.30)
			GameDBType.draw_pill(self, grect, Color(0.96, 0.965, 0.98, g_alpha2), Color(0.58, 0.64, 0.72, g_alpha2 * 0.85), 1, maxi(4, int(round(8.5 * g_sc2))))
		var cur_state := _eval_discard_trajectory(f_from, f_to, u_f)
		var c_pos: Vector2 = cur_state["pos"]
		var c_sc := float(cur_state["scale"])
		var fw := 142.0 * c_sc
		var fh := 200.0 * c_sc
		var frect := Rect2(c_pos - Vector2(fw * 0.5, fh * 0.5), Vector2(fw, fh))
		var f_body := Color("#F6F5F0") if bool(df["has_def"]) else Color("#171B24")
		GameDBType.draw_panel_pod(self, frect, f_body, f_col, maxi(4, int(round(9.0 * c_sc))), 12, 0.30, 2)
		if bool(df["has_def"]):
			GameDBType.draw_pill(self, Rect2(frect.position + Vector2(3.0, 3.0), Vector2(fw - 6.0, 20.0 * c_sc)), f_col, Color(0, 0, 0, 0), 0, maxi(3, int(round(6.0 * c_sc))))
			var f_art: Texture2D = df["art"] as Texture2D
			if f_art != null:
				draw_texture_rect(f_art, Rect2(frect.position + Vector2(5.5, 25.5 * c_sc), Vector2(fw - 11.0, 72.0 * c_sc)), false)

	# 动画 02 动态追踪牌头盾章的异能/信任抵扣筹码与兜底滚轮盾
	if _offset_preview_active and _offset_preview_card != null and is_instance_valid(_offset_preview_card):
		var cur_shield_pos := _resolve_card_shield_pos(_offset_preview_card)
		if _offset_use_fallback_shield:
			var bump_s := 1.0
			if _offset_fallback_bump_t < 1.0:
				if _offset_fallback_bump_t < 0.29:
					bump_s = lerpf(1.0, 1.24, _offset_fallback_bump_t / 0.29)
				else:
					bump_s = lerpf(1.24, 1.0, _ease_back_out((_offset_fallback_bump_t - 0.29) / 0.71))
			Painters.draw_cost_shield_roller_fallback(
				self,
				db,
				cur_shield_pos,
				_offset_fallback_prev_cost,
				_offset_fallback_cur_cost,
				_offset_fallback_roll_t,
				bump_s,
				_offset_preview_zero_mint
			)

		for oc in _offset_preview_chips:
			var oct := float(oc["t"])
			if oct < 0.0:
				continue
			var ocu := clampf(oct / float(oc["dur"]), 0.0, 1.0)
			var oce := 1.0 - pow(1.0 - ocu, 2.3)
			var op0: Vector2 = oc["p0"]
			var op2 := cur_shield_pos
			var op1 := (op0 + op2) * 0.5 + (oc["lift_offset"] as Vector2)
			var opos := op0.bezier_interpolate(op0, op1, op2, oce)
			var oprev := op0.bezier_interpolate(op0, op1, op2, maxf(0.0, oce - 0.12))
			var ocol: Color = oc["color"]
			draw_line(oprev, opos, Color(ocol.r, ocol.g, ocol.b, 0.52), 3.6, true)
			draw_circle(opos, 14.0, Color(ocol.r, ocol.g, ocol.b, 0.30))
			draw_arc(opos, 11.5, 0.0, TAU, 24, Color("#FBBF24", 0.65), 1.4, true)
			var otex: Texture2D = oc["tex"] as Texture2D
			if otex != null:
				draw_texture_rect(otex, Rect2(opos - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), false)
			else:
				draw_circle(opos, 9.0, ocol)

	# 动画 04 从蓝牌原位直接向上蹦起再飞入左面板的返还筹码
	for brc in _blue_refund_chips:
		var brt := float(brc["t"])
		if brt < 0.0:
			continue
		var b_org: Vector2 = brc["origin"]
		var b_peak := b_org + Vector2(0.0, -28.0)
		var b_dest: Vector2 = brc["to_pos"]
		var cur_bp: Vector2
		if brt < 0.070:
			var u_hop := 1.0 - (1.0 - brt / 0.070) * (1.0 - brt / 0.070)
			cur_bp = b_org.lerp(b_peak, u_hop)
		else:
			var u_arc_b := 1.0 - pow(1.0 - clampf((brt - 0.070) / 0.290, 0.0, 1.0), 3.0)
			var b_ctrl := (b_peak + b_dest) * 0.5 + Vector2(-28.0, -48.0)
			cur_bp = b_peak.bezier_interpolate(b_peak, b_ctrl, b_dest, u_arc_b)
		var brc_col: Color = brc["color"]
		draw_circle(cur_bp, 12.5, Color(brc_col.r, brc_col.g, brc_col.b, 0.26))
		var brc_tex: Texture2D = brc["tex"] as Texture2D
		if brc_tex != null:
			draw_texture_rect(brc_tex, Rect2(cur_bp - Vector2(11.0, 11.0), Vector2(22.0, 22.0)), false)
		else:
			draw_circle(cur_bp, 9.0, brc_col)

	# 通用飞行筹码
	for c in _flying_chips:
		var t_val := float(c["t"])
		if t_val < 0.0:
			continue
		var u := clampf(t_val / float(c["dur"]), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.4)
		var p0: Vector2 = c["p0"]
		var p1: Vector2 = c["p1"]
		var p2: Vector2 = c["p2"]
		var pos := p0.bezier_interpolate(p0, p1, p2, ease_u)
		var prev_pos := p0.bezier_interpolate(p0, p1, p2, maxf(0.0, ease_u - 0.10))
		var trail_col: Color = c["color"]
		trail_col.a = 0.44 * (1.0 - u * 0.5)
		draw_line(prev_pos, pos, trail_col, 3.2, true)
		var glow_col: Color = c["color"]
		glow_col.a = 0.24
		draw_circle(pos, 12.0, glow_col)
		var tex: Texture2D = c["tex"] as Texture2D
		var sz := lerpf(20.0, 24.0, sin(u * PI))
		if tex != null:
			draw_texture_rect(tex, Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)
		else:
			draw_circle(pos, sz * 0.42, c["color"] as Color)

	# 层 7：动画 06A 2.5s 停顿无字纯白光迹与卡牌虚影示范（即动即消）
	if _idle_guide_alpha > 0.005 and _idle_guide_kind != "none":
		if _idle_guide_kind == "card_drag":
			var ct_d := fmod(_idle_cycle_t, 2.20)
			if ct_d <= 1.65:
				var p0_g := _idle_from_rect.get_center() if _idle_from_rect.size.x > 1.0 else Vector2(960.0, 882.0)
				var p2_g := _idle_to_pos
				var p1_g := (p0_g + p2_g) * 0.5 + Vector2(0.0, -64.0)
				var fade_in_g := 1.0
				var glide_u := 0.0
				var end_u_g := 0.0
				if ct_d < 0.28:
					fade_in_g = sin((ct_d / 0.28) * PI * 0.5)
					glide_u = 0.0
				elif ct_d < 1.28:
					var raw_gu := (ct_d - 0.28) / 1.00
					glide_u = 0.5 - 0.5 * cos(raw_gu * PI)
				else:
					glide_u = 1.0
					end_u_g = clampf((ct_d - 1.28) / 0.37, 0.0, 1.0)
				Painters.draw_idle_white_card_ghost(self, p0_g, p1_g, p2_g, glide_u, fade_in_g, end_u_g, _idle_guide_alpha)
		elif _idle_guide_kind == "point_pulse":
			var ct_p := fmod(_idle_cycle_t, 1.65)
			if ct_p <= 1.20:
				Painters.draw_idle_point_pulse(self, _idle_from_rect, _idle_to_pos, ct_p / 1.20, _idle_guide_alpha)

	# 层 8：既有显式数值飘字胶囊与阶段提示框
	for ft in _float_texts:
		var t_val2 := float(ft["t"])
		if t_val2 < 0.0:
			continue
		var txt := String(ft["text"])
		var dur_val := float(ft["dur"])
		var u2 := clampf(t_val2 / dur_val, 0.0, 1.0)
		var f := db.font_bold
		if bool(ft.get("is_hud_micro", false)):
			var pill_h := 18.0
			var fsize_m := 11 if txt.length() >= 7 else 12
			var tsize_m := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize_m)
			var pill_w_m := maxf(50.0, tsize_m.x + 14.0)
			var anchor_x := float(ft.get("anchor_x", 200.0))
			var align_m := String(ft.get("align", "right"))
			var pill_x := (anchor_x - pill_w_m) if align_m == "right" else (anchor_x - pill_w_m * 0.5)
			pill_x = clampf(pill_x, 20.0, 354.0 - pill_w_m)
			var y_settle := 3.0 * pow(1.0 - clampf(t_val2 / 0.16, 0.0, 1.0), 2.0)
			var cy_m := float(ft.get("display_cy", 200.0)) + y_settle
			var alpha_m := 1.0
			if t_val2 < 0.10:
				alpha_m = clampf(t_val2 / 0.10, 0.0, 1.0)
			elif u2 > 0.76:
				alpha_m = clampf(1.0 - (u2 - 0.76) / 0.24, 0.0, 1.0)
			var pill_m := Rect2(pill_x, cy_m - pill_h * 0.5, pill_w_m, pill_h)
			var raw_col: Color = ft["color"]
			var bg_m: Color
			var bd_m: Color
			var fg_m: Color
			if txt.begins_with("-"):
				bg_m = Color("#2B1219", 0.94 * alpha_m)
				bd_m = Color("#FB7185").lerp(raw_col, 0.35)
				bd_m.a = 0.94 * alpha_m
				fg_m = Color("#FFE8EA", alpha_m)
			else:
				bg_m = Color("#0F1724", 0.93 * alpha_m)
				bd_m = raw_col.lightened(0.15)
				bd_m.a = 0.95 * alpha_m
				fg_m = Color("#F8FCFF", alpha_m)
			GameDBType.draw_pill(self, pill_m, bg_m, bd_m, 1, 9)
			draw_string(f, Vector2(pill_m.position.x, pill_m.position.y + 13.2), txt, HORIZONTAL_ALIGNMENT_CENTER, pill_m.size.x, fsize_m, fg_m)
		else:
			var raw_pos: Vector2 = ft["pos"]
			var lift_px := 26.0 if txt.length() > 7 else 42.0
			var y_off := -lift_px * (1.0 - pow(1.0 - u2, 2.2))
			var alpha := 1.0 if u2 < 0.74 else (1.0 - (u2 - 0.74) / 0.26)
			var fsize := 17
			var tsize := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			var pill_w := tsize.x + 32.0
			var pill_h_d := tsize.y + 12.0
			var p := raw_pos + Vector2(0.0, y_off)
			var pill := Rect2(p.x - pill_w * 0.5, p.y - tsize.y - 4.0, pill_w, pill_h_d)
			pill.position.y = clampf(pill.position.y, 8.0, 1072.0 - pill_h_d)
			var border_c: Color = ft["color"]
			border_c.a = 0.92 * alpha
			GameDBType.draw_pill(self, pill, Color(0.05, 0.10, 0.14, 0.92 * alpha), border_c, 1, 14)
			draw_string(f, Vector2(pill.position.x, pill.position.y + tsize.y + 5.0), txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, fsize, Color(1, 1, 1, alpha))

	if _banner_alpha > 0.01 and not _banner_text.is_empty():
		var bx := 706.0
		var by := 84.0
		var bw := 268.0
		var has_sub := not _banner_sub.is_empty()
		var bh := 54.0 if has_sub else 38.0
		var rect_b := Rect2(bx, by, bw, bh)
		var bg_b := Color(0.06, 0.08, 0.13, 0.90 * _banner_alpha) if _banner_night else Color(0.09, 0.11, 0.16, 0.88 * _banner_alpha)
		var accent_b := Color("#60A5FA") if _banner_night else Color("#F59E0B")
		GameDBType.draw_panel_pod(self, rect_b, bg_b, Color(accent_b.r, accent_b.g, accent_b.b, 0.84 * _banner_alpha), 10, 12, 0.30 * _banner_alpha, 2)
		draw_string(db.font_bold, Vector2(bx, by + 25.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 17, Color(0.98, 1.0, 1.0, _banner_alpha))
		if has_sub:
			draw_string(db.font_sans, Vector2(bx, by + 44.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(0.80, 0.86, 0.94, 0.92 * _banner_alpha))

	# 层 9：全屏叙事与破门转场（三轨满格光束冲击波、纯白双叉树重型气密门与温暖晨光、心电睁眼苏醒）
	for tb in _tritrack_bursts:
		var tbt := float(tb["t"])
		var hub: Vector2 = tb["hub_pos"]
		if tbt <= 0.420:
			var bu := clampf(tbt / 0.360, 0.0, 1.0)
			var be := pow(bu, 4.0)
			var beam_fade := 1.0 if tbt <= 0.360 else (1.0 - (tbt - 0.360) / 0.060)
			var beams := [
				{"from": tb["route_pos"] as Vector2, "outer": Color("#10B981"), "core": Color("#A7F3D0")},
				{"from": tb["auth_pos"] as Vector2, "outer": Color("#3B82F6"), "core": Color("#DBEAFE")},
				{"from": tb["chaos_pos"] as Vector2, "outer": Color("#E11D48"), "core": Color("#FFE4E6")}
			]
			for bm: Dictionary in beams:
				var b_from: Vector2 = bm["from"]
				var b_tip := b_from.lerp(hub, be)
				var b_out: Color = bm["outer"]
				var b_core: Color = bm["core"]
				draw_line(b_from, b_tip, Color(b_out.r, b_out.g, b_out.b, 0.42 * beam_fade), 11.0, true)
				draw_line(b_from, b_tip, Color(b_core.r, b_core.g, b_core.b, 0.96 * beam_fade), 3.6, true)
		if tbt >= 0.360:
			var su_b := clampf((tbt - 0.360) / 0.360, 0.0, 1.0)
			var se_b := 1.0 - pow(1.0 - su_b, 3.0)
			var sa_b := 1.0 - su_b
			var main_r := lerpf(20.0, 960.0, se_b)
			var main_w := lerpf(9.0, 1.5, su_b)
			draw_arc(hub, main_r, 0.0, TAU, 72, Color("#7DD3FC", 0.46 * sa_b), main_w * 1.8, true)
			draw_arc(hub, main_r, 0.0, TAU, 72, Color("#F8FAFC", 0.95 * sa_b), main_w, true)
			var sub_r := lerpf(14.0, 540.0, se_b)
			draw_arc(hub, sub_r, 0.0, TAU, 60, Color("#34D399", 0.44 * sa_b), lerpf(4.0, 1.0, su_b), true)
			var star_12 := Painters.build_star_poly(hub, 12, lerpf(110.0, 28.0, su_b), lerpf(64.0, 16.0, su_b), lerpf(18.0, 4.0, su_b), su_b * 0.35)
			draw_colored_polygon(star_12, Color("#FFFFFF", 0.92 * sa_b * sa_b))
			draw_circle(hub, lerpf(36.0, 8.0, su_b), Color("#FFFFFF", 0.96 * sa_b))

	if _door_active:
		if _scan_ring_progress >= 0.0 and _scan_ring_progress <= 1.0:
			var s_rad := lerpf(40.0, 820.0, _scan_ring_progress)
			var s_a := (1.0 - _scan_ring_progress) * 0.65
			draw_arc(Vector2(960.0, 322.0), s_rad, 0.0, TAU, 64, Color(0.38, 0.65, 0.98, s_a), 5.0, true)
		if _door_close_ratio > 0.005:
			var half_w := vp.x * 0.5 * _door_close_ratio
			draw_rect(Rect2(0, 0, half_w, vp.y), Color("#EEF2F7"), true)
			draw_rect(Rect2(vp.x - half_w, 0, half_w, vp.y), Color("#EEF2F7"), true)
			draw_rect(Rect2(half_w - 6.0, 0, 6.0, vp.y), Color("#3B82B6"), true)
			draw_rect(Rect2(vp.x - half_w, 0, 6.0, vp.y), Color("#3B82B6"), true)
			if tree_back_ic != null and _door_close_ratio > 0.65:
				var ic_a := (_door_close_ratio - 0.65) / 0.35
				draw_texture_rect(tree_back_ic, Rect2(vp.x * 0.5 - 42.0, vp.y * 0.5 - 42.0, 84.0, 84.0), false, Color(1, 1, 1, ic_a))

	if _breakout_active:
		Painters.draw_pure_white_breakout_airlock(
			self,
			vp,
			tree_back_ic,
			_breakout_door_close,
			_breakout_lock_green,
			_breakout_lock_rot,
			_breakout_bolt_retract,
			_breakout_lock_pulse,
			_breakout_seam_light,
			_breakout_steam_puffs
		)
		if _breakout_dawn_flash > 0.004:
			var df_a := _breakout_dawn_flash
			draw_rect(Rect2(0.0, 0.0, vp.x, vp.y), Color(1.0, 0.96, 0.86, df_a), true)
			var dawn_c := vp * 0.5
			draw_circle(dawn_c, vp.x * 0.52, Color("#FDE68A", 0.34 * df_a))
			draw_circle(dawn_c, vp.x * 0.34, Color("#FEF3C7", 0.48 * df_a))
			draw_circle(dawn_c, vp.x * 0.18, Color("#FFFFFF", 0.62 * df_a))

	if _awakening_active:
		if _awakening_white_flash > 0.005:
			draw_rect(Rect2(0.0, 0.0, vp.x, vp.y), Color(0.94, 0.98, 1.0, _awakening_white_flash), true)

		if _awakening_eyelid > 0.005:
			var lid_h := vp.y * 0.54 * _awakening_eyelid
			draw_rect(Rect2(0.0, 0.0, vp.x, lid_h), Color("#04080D"), true)
			draw_rect(Rect2(0.0, vp.y - lid_h, vp.x, lid_h), Color("#04080D"), true)
			for gi in range(8):
				var gu2 := float(gi) / 8.0
				var ga := (1.0 - gu2) * 0.58 * _awakening_eyelid
				draw_rect(Rect2(0.0, lid_h + float(gi) * 6.0, vp.x, 6.5), Color(0.02, 0.03, 0.06, ga), true)
				draw_rect(Rect2(0.0, vp.y - lid_h - float(gi + 1) * 6.0, vp.x, 6.5), Color(0.02, 0.03, 0.06, ga), true)

		if _awakening_dark > 0.005:
			draw_rect(Rect2(0.0, 0.0, vp.x, vp.y), Color("#04080D", _awakening_dark), true)

		if _awakening_ecg >= 0.0 and _awakening_ecg_alpha > 0.005:
			var head_x := vp.x * _awakening_ecg
			var peak_x := 920.0 * (vp.x / 1920.0)
			var cy := vp.y * 0.5
			var x_start := maxf(0.0, head_x - 640.0)
			var x_end := minf(vp.x, head_x)
			if x_end - x_start >= 4.0:
				var prev_ecg := Vector2(x_start, cy + _awakening_ecg_offset(x_start, peak_x))
				var fx := x_start + 4.0
				while fx <= x_end + 3.9:
					var cl_fx := minf(fx, x_end)
					var cur_ecg := Vector2(cl_fx, cy + _awakening_ecg_offset(cl_fx, peak_x))
					var decay := exp(-(head_x - cl_fx) / 210.0) * _awakening_ecg_alpha
					if decay > 0.01:
						draw_line(prev_ecg, cur_ecg, Color("#10B981", 0.42 * decay), 7.2, true)
						draw_line(prev_ecg, cur_ecg, Color("#72FACA", 0.96 * decay), 2.8, true)
					prev_ecg = cur_ecg
					if cl_fx >= x_end:
						break
					fx += 4.0
				if head_x <= vp.x + 8.0:
					var tip_pt := Vector2(x_end, cy + _awakening_ecg_offset(x_end, peak_x))
					draw_circle(tip_pt, 24.0, Color("#10B981", 0.34 * _awakening_ecg_alpha))
					draw_circle(tip_pt, 8.5, Color("#ECFDF5", 0.98 * _awakening_ecg_alpha))
