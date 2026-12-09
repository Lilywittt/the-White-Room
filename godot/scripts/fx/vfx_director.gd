class_name VfxDirector
extends Control

## 圣心医院全局叙事转场与桌面特效导演（z_index = 260，覆盖全流程转场）
## 集成：昏迷心电唤醒与沉重眼睑睁开演出、病房气密门开启扫描转场、昼夜灯光切换、实体卡牌弧线飞行、筹码流光与圆角飘字

const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

var bg_shader_mat: ShaderMaterial = null
var board_shake_target: Control = null
var hud_target: Control = null
var _cached_db: GameDBType = null
var _cached_sfx: SfxType = null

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

var _flying_cards: Array[Dictionary] = []
var _draw_arc_cards: Array[Dictionary] = []
var _discard_flight_cards: Array[Dictionary] = []
var _flying_chips: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _card_impacts: Array[Dictionary] = []
var _synergy_tethers: Array[Dictionary] = []
var _blue_flares: Array[Dictionary] = []
var _float_texts: Array[Dictionary] = []

var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_alpha: float = 0.0
var _banner_night: bool = false

# 圣心医院昏迷苏醒转场参数
var _awakening_active: bool = false
var _awakening_dark: float = 0.0
var _awakening_ecg: float = -1.0
var _awakening_eyelid: float = 0.0 # 1.0 = 双眼紧闭，0.0 = 完全睁开
var _awakening_white_flash: float = 0.0

# 病房气密门滑开与三环扫描转场参数
var _door_active: bool = false
var _door_close_ratio: float = 0.0 # 0.0 = 全开，1.0 = 闭合
var _scan_ring_progress: float = -1.0

var _drag_zone_active: bool = false
var _drag_in_play: bool = false
var _drag_in_shred: bool = false
var _drag_card_title: String = ""
var _drag_cost_hint: String = ""
var _drag_pulse: float = 0.0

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
		if board_shake_target != null:
			board_shake_target.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(0.64, 0.77, 0.90, 1.0), night_blend)
		queue_redraw()

var chaos_pulse: float = 0.0:
	set(v):
		chaos_pulse = clampf(v, 0.0, 1.0)
		if bg_shader_mat != null:
			bg_shader_mat.set_shader_parameter("chaos_pulse", chaos_pulse)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 260

func clear_transient_fx() -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = null
	if not _awakening_active:
		if _active_transition_tween != null and _active_transition_tween.is_valid():
			_active_transition_tween.kill()
		_active_transition_tween = null
		_door_active = false
		_door_close_ratio = 0.0
		_scan_ring_progress = -1.0
		night_blend = 0.0
		chaos_pulse = 0.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flying_cards.clear()
	_draw_arc_cards.clear()
	_discard_flight_cards.clear()
	_flying_chips.clear()
	_ripples.clear()
	_card_impacts.clear()
	_synergy_tethers.clear()
	_blue_flares.clear()
	_float_texts.clear()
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
	_awakening_active = false
	_awakening_dark = 0.0
	_awakening_ecg = -1.0
	_awakening_eyelid = 0.0
	_awakening_white_flash = 0.0
	_door_active = false
	_door_close_ratio = 0.0
	_scan_ring_progress = -1.0
	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_amp = 0.0
	if board_shake_target != null:
		board_shake_target.position = _base_board_pos
	night_blend = 0.0
	chaos_pulse = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clear_transient_fx()

func play_hospital_awakening(on_switch_screen: Callable, on_finished: Callable = Callable()) -> void:
	_awakening_active = true
	_awakening_dark = 0.0
	_awakening_ecg = 0.0
	_awakening_eyelid = 1.0
	_awakening_white_flash = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _sfx() != null:
		_sfx().play_morning_chime()

	var tw := create_tween()
	_active_transition_tween = tw
	# 1. 沉入圣心暗场 + 青绿心电图扫描线划破黑暗
	tw.tween_property(self, "_awakening_dark", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_ecg", 1.15, 0.56).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 2. 暗场峰值无缝切换底层界面并触发苏醒冷白微光
	tw.tween_callback(func():
		_awakening_dark = 0.0
		_awakening_ecg = -1.0
		_awakening_white_flash = 0.65
		if on_switch_screen.is_valid():
			on_switch_screen.call()
	)
	# 3. 模拟沉重眼睑先微睁一丝、轻轻回落、再彻底睁开聚焦
	tw.tween_property(self, "_awakening_eyelid", 0.58, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.28, 0.24)
	tw.tween_property(self, "_awakening_eyelid", 0.74, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_awakening_eyelid", 0.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.0, 0.48)
	tw.tween_callback(func():
		_awakening_active = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on_finished.is_valid():
			on_finished.call()
		queue_redraw()
	)

func play_ward_door_transition(day_num: int, on_switch_to_board: Callable, on_finished: Callable = Callable(), show_banner: bool = true) -> void:
	_door_active = true
	_door_close_ratio = 0.0
	_scan_ring_progress = -1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _sfx() != null:
		_sfx().play_stamp()

	var tw := create_tween()
	_active_transition_tween = tw
	# 1. 纯白气密隔离门合拢切场
	tw.tween_property(self, "_door_close_ratio", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if on_switch_to_board.is_valid():
			on_switch_to_board.call()
		if _sfx() != null:
			_sfx().play_morning_chime()
		_scan_ring_progress = 0.0
	)
	tw.tween_interval(0.10)
	# 2. 隔离门向两侧滑开，露出圣心医院三环桌面并扩散青绿脉冲环
	tw.tween_property(self, "_door_close_ratio", 0.0, 0.46).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_scan_ring_progress", 1.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_door_active = false
		_scan_ring_progress = -1.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if show_banner:
			show_phase_banner("第 %d 天 · 日间阶段" % day_num, "", false, 0.90)
		if on_finished.is_valid():
			on_finished.call()
		queue_redraw()
	)

func play_endgame_curtain(escaped: bool, on_reveal: Callable) -> void:
	_awakening_active = true
	_awakening_eyelid = 0.0
	_awakening_ecg = -1.0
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
	tw.tween_callback(func():
		if on_reveal.is_valid():
			on_reveal.call()
	)
	tw.tween_property(self, "_awakening_white_flash", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_dark", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_awakening_active = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()
	)

func set_drag_drop_zone(_active: bool, _card_title: String = "", _cost_hint: String = "", _in_play: bool = false, _in_shred: bool = false) -> void:
	_drag_zone_active = false

func bind_targets(shader_mat: ShaderMaterial, shake_ctrl: Control, hud_ctrl: Control = null) -> void:
	bg_shader_mat = shader_mat
	board_shake_target = shake_ctrl
	hud_target = hud_ctrl
	if board_shake_target != null:
		_base_board_pos = board_shake_target.position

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
		col = Color("#0ea5e9")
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
			_card_impacts.append({
				"kind": "blue",
				"pos": pos,
				"t": 0.0,
				"dur": 0.32
			})
			trigger_shake(3.2, 0.16)
		"red":
			spawn_ripple(pos, Color("#E11D48"), 180.0, 0.54, 4.8)
			spawn_ripple(pos, Color("#FB7185"), 116.0, 0.36, 3.4)
			_card_impacts.append({
				"kind": "red",
				"pos": pos,
				"t": 0.0,
				"dur": 0.42
			})
			flash_chaos_alarm(0.72)
			trigger_shake(6.0, 0.28)
		_:
			spawn_ripple(pos, Color("#10B981"), 116.0, 0.42, 3.4)
			spawn_ripple(pos, Color("#34D399"), 72.0, 0.28, 2.4)
			_card_impacts.append({
				"kind": "green",
				"pos": pos,
				"t": 0.0,
				"dur": 0.36
			})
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
			var oldest_tier1_idx := -1
			for a_idx in active_same:
				var a_it: Dictionary = _float_texts[a_idx]
				if int(a_it.get("slot_tier", 0)) == 0:
					tier0_idx = a_idx
				elif oldest_tier1_idx < 0:
					oldest_tier1_idx = a_idx
			if tier0_idx < 0:
				tier0_idx = active_same[active_same.size() - 1]
			if oldest_tier1_idx < 0:
				oldest_tier1_idx = active_same[0]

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

func spawn_chip_flight(
	res_key: String,
	delta: int,
	from_pos: Vector2,
	to_pos: Vector2,
	base_delay: float = 0.0,
	on_arrive: Callable = Callable(),
	override_label: String = ""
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

func play_night_transition(_from_day: int, to_day: int, _summary_line: String, on_midpoint: Callable, on_finished: Callable, on_dawn_reveal: Callable = Callable()) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _sfx() != null:
		_sfx().play_lights_out()
	show_phase_banner("夜间阶段  ·  22:00 熄灯", "", true, 0.62, 0.18, 0.20)
	var tw := create_tween()
	_active_transition_tween = tw
	tw.tween_property(self, "night_blend", 0.92, 0.46).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if on_midpoint.is_valid():
			on_midpoint.call()
	)
	tw.tween_interval(0.58)
	tw.tween_callback(func():
		if _sfx() != null:
			_sfx().play_morning_chime()
		show_phase_banner("第 %d 天  ·  晨间阶段" % to_day, "", false, 0.54, 0.16, 0.20)
	)
	tw.tween_property(self, "night_blend", 0.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func():
		if on_dawn_reveal.is_valid():
			on_dawn_reveal.call()
	).set_delay(0.16)
	tw.tween_interval(0.96)
	tw.tween_callback(func():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on_finished.is_valid():
			on_finished.call()
	)

func _bezier_tangent_tilt(p0: Vector2, p1: Vector2, p2: Vector2, s: float, max_rad: float = 0.24) -> float:
	var s0 := maxf(0.0, s - 0.025)
	var s1 := minf(1.0, s + 0.025)
	var v := p0.bezier_interpolate(p0, p1, p2, s1) - p0.bezier_interpolate(p0, p1, p2, s0)
	var sgn := 1.0 if v.x >= 0.0 else -1.0
	var slope := atan2(v.y, maxf(46.0, absf(v.x))) * sgn
	return clampf(slope * 0.44 + v.x * 0.0016, -max_rad, max_rad)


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


func _build_star_poly(center: Vector2, rays: int, r_primary: float, r_secondary: float, r_inner: float, rot_rad: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var total_verts := rays * 2
	for i in range(total_verts):
		var ang := rot_rad + float(i) * (TAU / float(total_verts))
		var rad := r_inner
		if i % 2 == 0:
			var ray_idx := i / 2
			rad = r_primary if (ray_idx % 2 == 0) else r_secondary
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	return pts


func _process(delta: float) -> void:
	var dirty := _awakening_active or _door_active

	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if board_shake_target != null:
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

	for i in range(_flying_cards.size() - 1, -1, -1):
		var fc: Dictionary = _flying_cards[i]
		fc["t"] = float(fc["t"]) + delta
		dirty = true
		if float(fc["t"]) >= float(fc["dur"]):
			var dest_c: Vector2 = fc["p2"]
			spawn_card_play_burst(dest_c, String(fc["type"]))
			var cb_c: Callable = fc["on_arrive"]
			if cb_c.is_valid():
				cb_c.call()
			_flying_cards.remove_at(i)

	for i in range(_draw_arc_cards.size() - 1, -1, -1):
		var dc: Dictionary = _draw_arc_cards[i]
		var prev_t := float(dc["t"])
		var cur_t := prev_t + delta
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
			if cb_d.is_valid():
				cb_d.call()
			_draw_arc_cards.remove_at(i)

	for i in range(_discard_flight_cards.size() - 1, -1, -1):
		var df: Dictionary = _discard_flight_cards[i]
		var prev_td := float(df["t"])
		var cur_td := prev_td + delta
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
			if cb_df.is_valid():
				cb_df.call()
			_discard_flight_cards.remove_at(i)

	for i in range(_flying_chips.size() - 1, -1, -1):
		var c: Dictionary = _flying_chips[i]
		c["t"] = float(c["t"]) + delta
		dirty = true
		if float(c["t"]) >= float(c["dur"]):
			var dest: Vector2 = c["p2"]
			if _sfx() != null:
				_sfx().play_chip_clink(int(c["step"]))
			spawn_ripple(dest, c["color"], 28.0, 0.22)
			if bool(c["is_last"]):
				var ft_anchor := dest if (dest.x <= 360.0 and dest.y >= 72.0) else Vector2(dest.x, maxf(54.0, dest.y - 16.0))
				spawn_floating_text(ft_anchor, String(c["label_text"]), c["color"])
				var cb: Callable = c["on_arrive"]
				if cb.is_valid():
					cb.call()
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
		queue_redraw()

func _draw() -> void:
	var db := _db()
	if db == null:
		return
	var vp := size

	# 1. 波纹扩散
	for r in _ripples:
		var u := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var rad := lerpf(10.0, float(r["max_r"]), 1.0 - pow(1.0 - u, 3.0))
		var col: Color = r["color"]
		col.a = (1.0 - u) * 0.72
		var sw := float(r.get("start_w", 3.6))
		draw_arc(r["pos"], rad, 0.0, TAU, 48, col, lerpf(sw, maxf(0.8, sw * 0.30), u), true)

	# 1b. 在场蓝牌联动贝塞尔能量牵引丝线（流动光粒，零文字）
	for st_e in _synergy_tethers:
		var u_s := clampf(float(st_e["t"]) / float(st_e["dur"]), 0.0, 1.0)
		var env_s := minf(1.0, u_s / 0.16) * (1.0 - pow(maxf(0.0, (u_s - 0.30) / 0.70), 1.6))
		if env_s <= 0.005:
			continue
		var sp0: Vector2 = st_e["p0"]
		var sp1: Vector2 = st_e["p1"]
		var sp2: Vector2 = st_e["p2"]
		var scol: Color = st_e["color"]
		var s_segs := 22
		var s_prev := sp0
		for si in range(1, s_segs + 1):
			var sf := float(si) / float(s_segs)
			var s_cur := sp0.bezier_interpolate(sp0, sp1, sp2, sf)
			draw_line(s_prev, s_cur, Color(scol.r, scol.g, scol.b, 0.25 * env_s), 5.2, true)
			var core_sc := scol.lightened(0.36)
			core_sc.a = 0.86 * env_s
			draw_line(s_prev, s_cur, core_sc, 1.8, true)
			s_prev = s_cur

		draw_arc(sp0, 5.5, 0.0, TAU, 20, Color(scol.r, scol.g, scol.b, 0.65 * env_s), 1.6, true)
		draw_arc(sp2, 6.5, 0.0, TAU, 20, Color(scol.r, scol.g, scol.b, 0.75 * env_s), 1.8, true)

		for pi in range(3):
			var pu := u_s * 1.48 - float(pi) * 0.20
			if pu > 0.0 and pu < 1.0:
				var p_pos := sp0.bezier_interpolate(sp0, sp1, sp2, pu)
				draw_circle(p_pos, 7.6, Color(scol.r, scol.g, scol.b, 0.36 * env_s))
				draw_circle(p_pos, 3.1, Color(0.96, 0.99, 1.0, 0.96 * env_s))

	# 1c. 在场蓝牌触发八芒几何星闪与双层高对比能量环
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
		var halo_poly := _build_star_poly(b_pos, 8, p_len * 1.24, s_len * 1.24, waist * 1.35, rot_b)
		var core_poly := _build_star_poly(b_pos, 8, p_len, s_len, waist, rot_b)
		draw_colored_polygon(halo_poly, Color(b_col.r, b_col.g, b_col.b, 0.38 * b_alpha))
		draw_colored_polygon(core_poly, Color(0.96, 0.99, 1.0, 0.95 * b_alpha))
		draw_circle(b_pos, lerpf(8.5, 3.0, u_b), Color(1.0, 1.0, 1.0, 0.98 * b_alpha))

	# 1d. 三色差异化落桌打击演出脉冲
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

			var arm_r := lerpf(17.0, 7.0, u_i)
			var corners := [
				ipos + Vector2(-b_hw, -b_hh),
				ipos + Vector2(b_hw, -b_hh),
				ipos + Vector2(-b_hw, b_hh),
				ipos + Vector2(b_hw, b_hh)
			]
			for cpt in corners:
				var c_halo := _build_star_poly(cpt, 4, arm_r * 1.28, arm_r * 1.28, 3.6, 0.0)
				var c_star := _build_star_poly(cpt, 4, arm_r, arm_r, 2.4, 0.0)
				draw_colored_polygon(c_halo, Color("#38BDF8", 0.44 * i_alpha))
				draw_colored_polygon(c_star, Color("#F8FAFC", 0.96 * i_alpha))
		elif ikind == "red":
			var slash_u := minf(1.0, u_i / 0.30)
			var s_start := ipos + Vector2(-112.0, -78.0)
			var s_end := s_start.lerp(ipos + Vector2(112.0, 78.0), slash_u)
			draw_line(s_start, s_end, Color("#E11D48", 0.44 * i_alpha), lerpf(12.0, 5.0, u_i), true)
			draw_line(s_start, s_end, Color("#FB7185", 0.90 * i_alpha), 4.2, true)
			draw_line(s_start, s_end, Color("#FFE4E6", 0.98 * i_alpha), 1.8, true)

			var c_start := ipos + Vector2(-54.0, 62.0)
			var c_end := c_start.lerp(ipos + Vector2(54.0, -62.0), slash_u)
			draw_line(c_start, c_end, Color("#F43F5E", 0.56 * i_alpha), 2.6, true)

			var seal_r := lerpf(18.0, 58.0, 1.0 - pow(1.0 - u_i, 2.4))
			var seal_pts := PackedVector2Array([
				ipos + Vector2(0.0, -seal_r),
				ipos + Vector2(seal_r * 1.15, 0.0),
				ipos + Vector2(0.0, seal_r),
				ipos + Vector2(-seal_r * 1.15, 0.0),
				ipos + Vector2(0.0, -seal_r)
			])
			draw_polyline(seal_pts, Color("#FB7185", 0.72 * i_alpha), 2.0, true)

	# 2. 实体出牌飞行残影与带牌头色带、牌名、插画、角标、边缘高光的实体卡牌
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
		var wake_segs := 8
		var w_prev := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, maxf(0.0, ease_c - wake_span))
		for wi in range(1, wake_segs + 1):
			var wf := float(wi) / float(wake_segs)
			var wu := lerpf(maxf(0.0, ease_c - wake_span), ease_c, wf)
			var w_cur := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, wu)
			var w_fade := wf * (1.0 - u_c * 0.35)
			draw_line(w_prev, w_cur, Color(c_col.r, c_col.g, c_col.b, 0.22 * w_fade), lerpf(4.0, 18.0, wf), true)
			w_prev = w_cur

		for gi in [3, 2, 1]:
			var g_u := u_c - float(gi) * 0.052
			if g_u <= 0.01:
				continue
			var g_ease := 1.0 - pow(1.0 - g_u, 2.5)
			var g_pos := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, g_ease)
			var g_sc := lerpf(0.98, 0.72, g_u)
			var g_rot := _bezier_tangent_tilt(p0_c, p1_c, p2_c, g_ease, 0.22) * (1.0 - pow(g_u, 3.0) * 0.65)
			var g_alpha := (0.28 - float(gi) * 0.065) * (1.0 - u_c * 0.25)
			draw_set_transform(g_pos, g_rot, Vector2(g_sc, g_sc))
			GameDBType.draw_pill(self, Rect2(-78.0, -110.0, 156.0, 220.0), Color(0.97, 0.98, 1.0, g_alpha), Color(c_col.r, c_col.g, c_col.b, g_alpha * 0.9), 1, 10)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var pos_c := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, ease_c)
		var sc_c := lerpf(0.98, 0.72, u_c)
		var rot_c := _bezier_tangent_tilt(p0_c, p1_c, p2_c, ease_c, 0.22) * (1.0 - pow(u_c, 3.0) * 0.65)
		draw_set_transform(pos_c, rot_c, Vector2(sc_c, sc_c))

		var cw := 156.0
		var ch := 220.0
		var crect := Rect2(-cw * 0.5, -ch * 0.5, cw, ch)
		GameDBType.draw_pill(self, Rect2(crect.position + Vector2(4.0, 8.0), crect.size), Color(0.02, 0.05, 0.10, 0.26), Color(0, 0, 0, 0), 0, 11)
		GameDBType.draw_panel_pod(self, crect, Color("#F8FAFC"), c_col, 10, 14, 0.36, 2)

		var hdr_r := Rect2(crect.position + Vector2(4.0, 4.0), Vector2(cw - 8.0, 28.0))
		GameDBType.draw_pill(self, hdr_r, c_col, Color(1.0, 1.0, 1.0, 0.25), 1, 7)

		var c_cost := int(fc.get("cost", 0))
		var cost_c := hdr_r.position + Vector2(14.0, 14.0)
		draw_circle(cost_c, 10.0, Color(0.06, 0.10, 0.16, 0.86))
		draw_arc(cost_c, 10.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.72), 1.2, true)
		draw_string(db.font_bold, Vector2(cost_c.x - 10.0, cost_c.y + 4.5), str(c_cost), HORIZONTAL_ALIGNMENT_CENTER, 20.0, 12, Color("#FFFFFF"))

		var c_name := String(fc.get("name", ""))
		if not c_name.is_empty():
			draw_string(db.font_bold, Vector2(hdr_r.position.x + 28.0, hdr_r.position.y + 19.0), c_name, HORIZONTAL_ALIGNMENT_LEFT, hdr_r.size.x - 34.0, 13, Color("#FFFFFF"))

		var art_r := Rect2(crect.position + Vector2(6.0, 36.0), Vector2(cw - 12.0, 88.0))
		draw_rect(art_r, Color("#E2E8F0"), true)
		var art_tex: Texture2D = fc["art"] as Texture2D
		if art_tex != null:
			draw_texture_rect(art_tex, art_r, false)
		draw_rect(art_r, Color("#CBD5E1"), false, 1.0)

		var f_tag_ic: Texture2D = fc.get("tag_icon", null) as Texture2D
		if f_tag_ic != null:
			var tic_c := Vector2(art_r.end.x - 13.0, art_r.position.y + 13.0)
			draw_circle(tic_c, 10.5, Color(0.08, 0.12, 0.18, 0.82))
			draw_texture_rect(f_tag_ic, Rect2(tic_c.x - 8.5, tic_c.y - 8.5, 17.0, 17.0), false)

		var rules_r := Rect2(crect.position + Vector2(6.0, 128.0), Vector2(cw - 12.0, 84.0))
		GameDBType.draw_pill(self, rules_r, Color("#FFFFFF"), Color("#E2E8F0"), 1, 6)
		draw_line(rules_r.position + Vector2(10.0, 18.0), rules_r.position + Vector2(rules_r.size.x - 18.0, 18.0), Color("#CBD5E1", 0.85), 2.5)
		draw_line(rules_r.position + Vector2(10.0, 30.0), rules_r.position + Vector2(rules_r.size.x - 42.0, 30.0), Color("#E2E8F0", 0.90), 2.5)

		var vp_val := int(fc.get("vp", 0))
		var badge_r := Rect2(crect.end.x - 40.0, crect.end.y - 30.0, 32.0, 22.0)
		if vp_val != 0:
			GameDBType.draw_pill(self, badge_r, Color("#FEF3C7"), Color("#F59E0B"), 1, 8)
			draw_string(db.font_bold, Vector2(badge_r.position.x, badge_r.position.y + 15.5), str(vp_val), HORIZONTAL_ALIGNMENT_CENTER, badge_r.size.x, 12, Color("#B45309"))
		else:
			GameDBType.draw_pill(self, badge_r, c_col.darkened(0.18), c_col.lightened(0.28), 1, 8)
			var dm_c := badge_r.position + badge_r.size * 0.5
			var dm_pts := PackedVector2Array([
				dm_c + Vector2(0.0, -5.0),
				dm_c + Vector2(5.0, 0.0),
				dm_c + Vector2(0.0, 5.0),
				dm_c + Vector2(-5.0, 0.0)
			])
			draw_colored_polygon(dm_pts, Color("#FFFFFF", 0.92))

		draw_line(crect.position + Vector2(10.0, 1.5), Vector2(crect.end.x - 10.0, crect.position.y + 1.5), Color(1.0, 1.0, 1.0, 0.85), 1.6)
		draw_line(crect.position + Vector2(1.5, 10.0), Vector2(crect.position.x + 1.5, crect.end.y - 10.0), Color(1.0, 1.0, 1.0, 0.62), 1.3)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2b. 摸牌飞行（真实速度倾角 + 空中 180 度余弦翻面 + 冷青银斜向刀光）
	var tree_back_ic := db.get_icon("tree_emblem")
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
		var seg_cnt := 10
		var prev_pt := p0_d.bezier_interpolate(p0_d, p1_d, p2_d, maxf(0.0, ease_d - tail_span))
		for si in range(1, seg_cnt + 1):
			var frac := float(si) / float(seg_cnt)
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
			var flip_u := (u_d - 0.48) / 0.16
			flip_x = maxf(0.06, absf(cos(flip_u * PI)))
			show_front = (flip_u >= 0.5) and bool(dc["has_def"])
		else:
			flip_x = 1.0
			show_front = bool(dc["has_def"])

		draw_set_transform(pos_d, rot_d, Vector2(sc_d * flip_x, sc_d))
		var dw := 142.0
		var dh := 200.0
		var drect := Rect2(-dw * 0.5, -dh * 0.5, dw, dh)
		var d_col: Color = dc["color"]

		if not show_front:
			GameDBType.draw_panel_pod(self, drect, Color("#141923"), Color("#38BDF8"), 9, 12, 0.32, 2)
			var inner_b := drect.grow(-7.0)
			draw_rect(inner_b, Color("#334155", 0.90), false, 1.2)
			var b_dm := PackedVector2Array([
				Vector2(0.0, -56.0),
				Vector2(38.0, 0.0),
				Vector2(0.0, 56.0),
				Vector2(-38.0, 0.0),
				Vector2(0.0, -56.0)
			])
			draw_polyline(b_dm, Color("#38BDF8", 0.34), 1.2, true)
			if tree_back_ic != null:
				draw_texture_rect(tree_back_ic, Rect2(-26.0, -26.0, 52.0, 52.0), false, Color(0.74, 0.93, 1.0, 0.88))
			else:
				draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 24, Color("#7DD3FC", 0.72), 2.0, true)
		else:
			GameDBType.draw_panel_pod(self, drect, Color("#F8FAFC"), d_col, 9, 12, 0.32, 2)
			var d_hdr := Rect2(drect.position + Vector2(3.5, 3.5), Vector2(dw - 7.0, 22.0))
			GameDBType.draw_pill(self, d_hdr, d_col, Color(0, 0, 0, 0), 0, 6)
			var d_name := String(dc.get("name", ""))
			if not d_name.is_empty():
				draw_string(db.font_bold, Vector2(d_hdr.position.x + 8.0, d_hdr.position.y + 15.5), d_name, HORIZONTAL_ALIGNMENT_LEFT, d_hdr.size.x - 14.0, 11, Color("#FFFFFF"))
			var d_art_r := Rect2(drect.position + Vector2(5.5, 29.0), Vector2(dw - 11.0, 82.0))
			draw_rect(d_art_r, Color("#E2E8F0"), true)
			var d_art: Texture2D = dc["art"] as Texture2D
			if d_art != null:
				draw_texture_rect(d_art, d_art_r, false)
			draw_rect(d_art_r, Color("#CBD5E1"), false, 1.0)
			var d_rules := Rect2(drect.position + Vector2(5.5, 115.0), Vector2(dw - 11.0, 78.0))
			GameDBType.draw_pill(self, d_rules, Color("#FFFFFF"), Color("#E2E8F0"), 1, 6)
			draw_line(d_rules.position + Vector2(9.0, 16.0), d_rules.position + Vector2(d_rules.size.x - 16.0, 16.0), Color("#CBD5E1", 0.82), 2.2)
			draw_line(d_rules.position + Vector2(9.0, 27.0), d_rules.position + Vector2(d_rules.size.x - 36.0, 27.0), Color("#E2E8F0", 0.88), 2.2)

		if u_d >= 0.46 and u_d <= 0.66:
			var glint_u := (u_d - 0.46) / 0.20
			var glint_env := sin(glint_u * PI)
			var gx := lerpf(-dw * 0.45, dw * 0.45, glint_u)
			var sheen_pts := PackedVector2Array([
				Vector2(gx - 22.0, -dh * 0.48),
				Vector2(gx + 6.0, -dh * 0.48),
				Vector2(gx + 26.0, dh * 0.48),
				Vector2(gx - 2.0, dh * 0.48)
			])
			draw_colored_polygon(sheen_pts, Color(0.86, 0.98, 1.0, 0.68 * glint_env))

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if u_d >= 0.47 and u_d <= 0.65:
			var blade_u := (u_d - 0.47) / 0.18
			var blade_env := sin(blade_u * PI)
			var b_dir := Vector2(74.0, -96.0) * sc_d
			draw_line(pos_d - b_dir, pos_d + b_dir, Color("#38BDF8", 0.46 * blade_env), 7.5, true)
			draw_line(pos_d - b_dir * 0.92, pos_d + b_dir * 0.92, Color("#E0F7FA", 0.95 * blade_env), 2.4, true)

	# 2c. 弃牌提拉离桌弧线与 3 帧无文字圆角骨瓷剪影残像
	for df in _discard_flight_cards:
		var tdf := float(df["t"])
		if tdf < 0.0:
			continue
		var u_f := clampf(tdf / float(df["dur"]), 0.0, 1.0)
		var f_from: Vector2 = df["from_pos"]
		var f_to: Vector2 = df["to_pos"]
		var f_col: Color = df["color"]

		for gi in [3, 2, 1]:
			var lag_u := u_f - float(gi) * 0.062
			if lag_u <= 0.01:
				continue
			var g_state := _eval_discard_trajectory(f_from, f_to, lag_u)
			var g_pos: Vector2 = g_state["pos"]
			var g_sc := float(g_state["scale"])
			var gw := 142.0 * g_sc
			var gh := 200.0 * g_sc
			var grect := Rect2(g_pos - Vector2(gw * 0.5, gh * 0.5), Vector2(gw, gh))
			var g_alpha := (0.31 - float(gi) * 0.07) * (1.0 - u_f * 0.30)
			var g_rad := maxi(4, int(round(8.5 * g_sc)))
			GameDBType.draw_pill(
				self,
				grect,
				Color(0.96, 0.965, 0.98, g_alpha),
				Color(0.58, 0.64, 0.72, g_alpha * 0.85),
				1,
				g_rad
			)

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
			var f_art: Texture2D = df["art"]
			if f_art != null:
				draw_texture_rect(f_art, Rect2(frect.position + Vector2(5.5, 25.5 * c_sc), Vector2(fw - 11.0, 72.0 * c_sc)), false)

	# 3. 飞行筹码与尾迹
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
		var prev_u := maxf(0.0, ease_u - 0.10)
		var prev_pos := p0.bezier_interpolate(p0, p1, p2, prev_u)
		var trail_col: Color = c["color"]
		trail_col.a = 0.44 * (1.0 - u * 0.5)
		draw_line(prev_pos, pos, trail_col, 3.2, true)

		var glow_col: Color = c["color"]
		glow_col.a = 0.24
		draw_circle(pos, 12.0, glow_col)

		var tex: Texture2D = c["tex"]
		var sz := lerpf(20.0, 24.0, sin(u * PI))
		if tex != null:
			draw_texture_rect(tex, Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)
		else:
			draw_circle(pos, sz * 0.42, c["color"])

	# 4. 飘字提示：左面板原位右对齐微胶囊双槽渲染 + 桌面居中圆角胶囊
	for ft in _float_texts:
		var t_val := float(ft["t"])
		if t_val < 0.0:
			continue
		var txt := String(ft["text"])
		var dur_val := float(ft["dur"])
		var u := clampf(t_val / dur_val, 0.0, 1.0)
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
			var y_settle := 3.0 * pow(1.0 - clampf(t_val / 0.16, 0.0, 1.0), 2.0)
			var cy_m := float(ft.get("display_cy", 200.0)) + y_settle
			var alpha_m := 1.0
			if t_val < 0.10:
				alpha_m = clampf(t_val / 0.10, 0.0, 1.0)
			elif u > 0.76:
				alpha_m = clampf(1.0 - (u - 0.76) / 0.24, 0.0, 1.0)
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
			var y_off := -lift_px * (1.0 - pow(1.0 - u, 2.2))
			var alpha := 1.0 if u < 0.74 else (1.0 - (u - 0.74) / 0.26)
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

	# 5. 轻盈阶段横幅（停靠中央平面图左上角纯空白区 Rect2(706, 84, 268, 38)，零遮挡外环走廊）
	if _banner_alpha > 0.01 and not _banner_text.is_empty():
		var bx := 706.0
		var by := 84.0
		var bw := 268.0
		var has_sub := not _banner_sub.is_empty()
		var bh := 54.0 if has_sub else 38.0
		var rect := Rect2(bx, by, bw, bh)
		var bg := Color(0.06, 0.08, 0.13, 0.90 * _banner_alpha) if _banner_night else Color(0.09, 0.11, 0.16, 0.88 * _banner_alpha)
		var accent := Color("#60A5FA") if _banner_night else Color("#F59E0B")
		GameDBType.draw_panel_pod(self, rect, bg, Color(accent.r, accent.g, accent.b, 0.84 * _banner_alpha), 10, 12, 0.30 * _banner_alpha, 2)
		draw_string(db.font_bold, Vector2(bx, by + 25.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 17, Color(0.98, 1.0, 1.0, _banner_alpha))
		if has_sub:
			draw_string(db.font_sans, Vector2(bx, by + 44.0), _banner_sub, HORIZONTAL_ALIGNMENT_CENTER, bw, 12, Color(0.80, 0.86, 0.94, 0.92 * _banner_alpha))

	# 6. 圣心医院气密门滑开与三环扫描波
	if _door_active:
		if _scan_ring_progress >= 0.0 and _scan_ring_progress <= 1.0:
			var s_rad := lerpf(40.0, 820.0, _scan_ring_progress)
			var s_a := (1.0 - _scan_ring_progress) * 0.65
			draw_arc(Vector2(960.0, 322.0), s_rad, 0.0, TAU, 64, Color(0.38, 0.65, 0.98, s_a), 5.0, true)

		if _door_close_ratio > 0.005:
			var half_w := vp.x * 0.5 * _door_close_ratio
			var left_door := Rect2(0, 0, half_w, vp.y)
			var right_door := Rect2(vp.x - half_w, 0, half_w, vp.y)
			draw_rect(left_door, Color("#EEF2F7"), true)
			draw_rect(right_door, Color("#EEF2F7"), true)
			draw_rect(Rect2(half_w - 6.0, 0, 6.0, vp.y), Color("#3B82B6"), true)
			draw_rect(Rect2(vp.x - half_w, 0, 6.0, vp.y), Color("#3B82B6"), true)
			var tree_ic := db.get_icon("tree_emblem")
			if tree_ic != null and _door_close_ratio > 0.65:
				var ic_a := (_door_close_ratio - 0.65) / 0.35
				draw_texture_rect(tree_ic, Rect2(vp.x * 0.5 - 42.0, vp.y * 0.5 - 42.0, 84.0, 84.0), false, Color(1, 1, 1, ic_a))

	# 7. 昏迷心电唤醒与沉重眼睑睁开全屏叙事特效
	if _awakening_active:
		if _awakening_white_flash > 0.005:
			draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.92, 0.97, 1.0, _awakening_white_flash), true)

		if _awakening_eyelid > 0.005:
			var lid_h := vp.y * 0.54 * _awakening_eyelid
			draw_rect(Rect2(0, 0, vp.x, lid_h), Color("#050b10"), true)
			draw_rect(Rect2(0, vp.y - lid_h, vp.x, lid_h), Color("#050b10"), true)
			# 柔和眼睑边缘暗影过渡
			for gi in range(8):
				var gu := float(gi) / 8.0
				var ga := (1.0 - gu) * 0.55 * _awakening_eyelid
				draw_rect(Rect2(0, lid_h + gu * 44.0, vp.x, 6.5), Color(0.02, 0.05, 0.08, ga), true)
				draw_rect(Rect2(0, vp.y - lid_h - (gu + 1.0) * 5.5, vp.x, 6.5), Color(0.02, 0.05, 0.08, ga), true)

		if _awakening_dark > 0.005:
			draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.03, 0.07, 0.10, _awakening_dark), true)

		if _awakening_ecg >= 0.0:
			var head_x := vp.x * _awakening_ecg
			var pts := PackedVector2Array()
			var cy := vp.y * 0.5
			for ix in range(0, int(minf(vp.x, head_x)), 6):
				var fx := float(ix)
				var d := fx - (vp.x * 0.48)
				var beat := 0.0
				if absf(d) < 90.0:
					beat = -sin(d * 0.14) * exp(-absf(d) * 0.035) * 86.0
				pts.append(Vector2(fx, cy + beat))
			if pts.size() >= 2:
				draw_polyline(pts, Color(0.22, 0.96, 0.88, 0.92), 3.4, true)
				var tip := pts[pts.size() - 1]
				draw_circle(tip, 8.0, Color(0.75, 1.0, 0.96, 0.95))
				draw_circle(tip, 22.0, Color(0.22, 0.96, 0.88, 0.28))
