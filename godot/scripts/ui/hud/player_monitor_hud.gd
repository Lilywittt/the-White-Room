class_name PlayerMonitorHud
extends Control

## 左侧病患专属监护与资源引擎面板（344 × 668）
## 1. 八名角色独立故事涂装头栏 + 大头像 + 大字号角色名与天赋胶囊
## 2. 独立全宽【角色技能舱】：主动角色展示大图标公式与高对比【▶ 发动技能】按钮，支持寻源双环脉冲高亮
## 3. 双层三宫格资源舱：单击（位移 < 10px）触发寻源筛选，按住拖动（位移 > 14px）保留筹码拖拽支付
## 4. 纯净 6×2 十二标志矩阵：单击发射 tag:<id> 寻源信号，悬停保留详情框

signal switch_viewed_player(player_id: String)
signal role_skill_requested(role_id: String)
signal resource_chip_clicked(res_key: String, global_pos: Vector2)
signal resource_chip_drag_started(res_key: String, global_pos: Vector2)
signal resource_chip_drag_updated(res_key: String, global_pos: Vector2)
signal resource_chip_drag_released(res_key: String, global_pos: Vector2)
signal open_played_pile_requested()
signal tag_filter_toggled(tag_key: String)
signal tag_hovered_changed(tag_key: String)
signal filter_target_clicked(target_key: String)

var viewed_player_id: String = "p1"
var active_player_id: String = "p1"
var is_multiplayer: bool = false
var player_data: Dictionary = {}
var other_player_data: Dictionary = {}
var action_hints: Dictionary = {}
var selected_tag_filter: String = ""

var _active_filter_target: String = ""
var _hero_skill_filter_highlight: bool = false

var _res_rects: Dictionary = {}
var _vital_rects: Dictionary = {}
var _role_skill_rects: Dictionary = {}
var _role_pod_rect: Rect2 = Rect2()
var _tab_rects: Dictionary = {}
var _tag_rects: Dictionary = {}
var _personal_cards_rect: Rect2 = Rect2()

var _hover_tooltip_title: String = ""
var _hover_tooltip_body: String = ""
var _hover_tooltip_accent: Color = Color("#60A5FA")
var _hover_pos: Vector2 = Vector2.ZERO
var _hover_res_key: String = ""
var _hover_vital_key: String = ""
var _hover_tag_key: String = ""
var _dragging_res_key: String = ""
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_started_emitted: bool = false
var _pulse_time: float = 0.0
var _slot_pop: Dictionary = {}
var _pulse_redraw_accum: float = 0.0
var _role_skill_can_act_cached: bool = false
var _cached_head_sb: StyleBoxFlat = null
var _cached_head_bg: Color = Color(0, 0, 0, 0)
var _cached_head_bd: Color = Color(0, 0, 0, 0)

var _preview_payable_tags: Dictionary = {}
var _preview_pay_plan: Dictionary = {}
var _external_hint_tag: String = ""
var _tooltip_overlay: Control = null

var _header_rect: Rect2 = Rect2(0.0, 0.0, 344.0, 80.0)
var _vitals_box_rect: Rect2 = Rect2(10.0, 134.0, 324.0, 82.0)
var _upper_vault_rect: Rect2 = Rect2(10.0, 222.0, 324.0, 120.0)
var _lower_vault_rect: Rect2 = Rect2(10.0, 348.0, 324.0, 112.0)
var _tags_matrix_rect: Rect2 = Rect2(10.0, 466.0, 324.0, 96.0)
var _attr_rects: Dictionary = {}
var _personal_pill_rects: Dictionary = {}
var _avatar_pulse_t: float = 0.0
var _sanity_warning_rim_weight: float = 0.0
var _res_roll_anims: Dictionary = {}
var _zone_alphas: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(344, 668)
	size = Vector2(344, 668)

	_tooltip_overlay = Control.new()
	_tooltip_overlay.name = "HudTooltipOverlay"
	_tooltip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_overlay.z_index = 240
	_tooltip_overlay.draw.connect(_draw_tooltip_overlay)
	add_child(_tooltip_overlay)


func update_hud(
	p_data: Dictionary,
	other_data: Dictionary,
	viewed_id: String,
	active_id: String,
	multiplayer_flag: bool,
	hints: Dictionary = {}
) -> void:
	player_data = p_data
	other_player_data = other_data
	viewed_player_id = viewed_id
	active_player_id = active_id
	is_multiplayer = multiplayer_flag
	action_hints = hints
	custom_minimum_size = Vector2(344.0, 668.0)
	size = Vector2(344.0, 668.0)
	queue_redraw()
	if _tooltip_overlay != null:
		_tooltip_overlay.queue_redraw()


static func _normalize_target_key(raw_key: String) -> String:
	if raw_key == "opportunity":
		return "opp"
	return raw_key


func set_active_filter_target(target_key: String) -> void:
	var norm := _normalize_target_key(target_key)
	var next_tag := norm.substr(4) if norm.begins_with("tag:") else ""
	if _active_filter_target == norm and selected_tag_filter == next_tag:
		return
	_active_filter_target = norm
	selected_tag_filter = next_tag
	queue_redraw()
	if _tooltip_overlay != null:
		_tooltip_overlay.queue_redraw()


func get_active_filter_target() -> String:
	return _active_filter_target


func set_hero_skill_filter_highlight(active: bool) -> void:
	if _hero_skill_filter_highlight == active:
		return
	_hero_skill_filter_highlight = active
	queue_redraw()


func set_external_hint_tag(tag_key: String) -> void:
	if _external_hint_tag == tag_key:
		return
	_external_hint_tag = tag_key
	queue_redraw()


func set_selected_tag_filter(tag_key: String) -> void:
	var next_target := ("tag:" + tag_key) if not tag_key.is_empty() else ("" if _active_filter_target.begins_with("tag:") else _active_filter_target)
	if selected_tag_filter == tag_key and _active_filter_target == next_target:
		return
	selected_tag_filter = tag_key
	_active_filter_target = next_target
	queue_redraw()


func get_selected_tag_filter() -> String:
	return selected_tag_filter


func _is_res_slot_filter_active(res_key: String) -> bool:
	if _active_filter_target.is_empty():
		return false
	match res_key:
		"stamina":
			return _active_filter_target == "stamina" or _active_filter_target == "physique"
		"psy":
			return _active_filter_target == "psy" or _active_filter_target == "compute"
		"trust":
			return _active_filter_target == "trust" or _active_filter_target == "charm"
		"opp":
			return _active_filter_target == "opp" or _active_filter_target == "opportunity" or _active_filter_target == "freedom"
		"clue":
			return _active_filter_target == "clue" or _active_filter_target == "perception"
		"hazard":
			return _active_filter_target == "hazard" or _active_filter_target == "scheme"
	return _active_filter_target == res_key


func set_hovered_card_payment_preview(card_tags: Array, pay_plan: Dictionary) -> void:
	_preview_payable_tags.clear()
	for t in card_tags:
		var ts := String(t)
		if ts == "psy" or ts == "trust":
			_preview_payable_tags[ts] = true
	_preview_pay_plan = pay_plan.duplicate(false)
	queue_redraw()


func clear_hovered_card_payment_preview() -> void:
	if _preview_payable_tags.is_empty() and _preview_pay_plan.is_empty():
		return
	_preview_payable_tags.clear()
	_preview_pay_plan.clear()
	queue_redraw()


func pop_slot(key: String) -> void:
	_slot_pop[key] = 1.0
	queue_redraw()


func get_res_slot_global_pos(res_key: String) -> Vector2:
	var norm := _normalize_target_key(res_key)
	if _res_rects.has(norm):
		var r: Rect2 = _res_rects[norm]
		return global_position + r.get_center()
	return global_position + size * 0.5


func get_vital_slot_global_pos(vital_key: String) -> Vector2:
	if _vital_rects.has(vital_key):
		var r: Rect2 = _vital_rects[vital_key]
		return global_position + r.get_center()
	return global_position + Vector2(size.x * 0.5, 180.0)


func get_attr_slot_global_pos(attr_key: String) -> Vector2:
	var res_map := {
		"physique": "stamina",
		"compute": "psy",
		"charm": "trust",
		"freedom": "opp",
		"perception": "clue",
		"scheme": "hazard"
	}
	var rk := String(res_map.get(attr_key, "stamina"))
	if _res_rects.has(rk):
		var r: Rect2 = _res_rects[rk]
		return global_position + Vector2(r.get_center().x, r.end.y - 14.0)
	return global_position + Vector2(size.x * 0.5, 360.0)


func get_tag_slot_global_pos(tag_key: String) -> Vector2:
	if _tag_rects.has(tag_key):
		var r: Rect2 = _tag_rects[tag_key]
		return global_position + r.get_center()
	return global_position + Vector2(size.x * 0.5, 560.0)


func get_res_card_global_rect(res_key: String) -> Rect2:
	var norm := _normalize_target_key(res_key)
	if _res_rects.has(norm):
		var r: Rect2 = _res_rects[norm]
		return Rect2(global_position + r.position, r.size)
	return Rect2(global_position + Vector2(15.0, 227.0), Vector2(101.0, 110.0))


func get_res_number_global_pos(res_key: String) -> Vector2:
	var norm := _normalize_target_key(res_key)
	if _res_rects.has(norm):
		var r: Rect2 = _res_rects[norm]
		return global_position + Vector2(r.end.x - 18.0, r.position.y + 20.0)
	return get_res_slot_global_pos(res_key) + Vector2(20.0, -14.0)


func get_attr_box_global_rect(attr_key: String) -> Rect2:
	var res_map := {
		"physique": "stamina",
		"compute": "psy",
		"charm": "trust",
		"freedom": "opp",
		"perception": "clue",
		"scheme": "hazard"
	}
	if _attr_rects.has(attr_key):
		var ar: Rect2 = _attr_rects[attr_key]
		return Rect2(global_position + ar.position, ar.size)
	var rk := String(res_map.get(attr_key, attr_key))
	if _res_rects.has(rk):
		var r: Rect2 = _res_rects[rk]
		var h_box := 26.0 if (rk == "stamina" or rk == "psy" or rk == "trust") else 25.0
		return Rect2(global_position + Vector2(r.position.x + 5.0, r.end.y - h_box - 5.0), Vector2(r.size.x - 10.0, h_box))
	return Rect2(global_position + Vector2(20.0, 316.0), Vector2(91.0, 26.0))


func get_personal_card_pill_global_pos(kind: String) -> Vector2:
	if _personal_pill_rects.has(kind):
		var pr: Rect2 = _personal_pill_rects[kind]
		return global_position + pr.get_center()
	var off_x := 128.0
	if kind == "blue":
		off_x = 201.0
	elif kind == "red":
		off_x = 274.0
	return global_position + Vector2(off_x, _personal_cards_rect.position.y + 19.0)


func get_header_global_rect() -> Rect2:
	return Rect2(global_position + _header_rect.position, _header_rect.size)


func get_role_skill_pod_global_rect() -> Rect2:
	return Rect2(global_position + _role_pod_rect.position, _role_pod_rect.size)


func get_vitals_box_global_rect() -> Rect2:
	return Rect2(global_position + _vitals_box_rect.position, _vitals_box_rect.size)


func get_vital_global_rect(vital_key: String) -> Rect2:
	if _vital_rects.has(vital_key):
		var vr: Rect2 = _vital_rects[vital_key]
		return Rect2(global_position + vr.position, vr.size)
	return get_vitals_box_global_rect()


func get_upper_vault_global_rect() -> Rect2:
	return Rect2(global_position + _upper_vault_rect.position, _upper_vault_rect.size)


func get_lower_vault_global_rect() -> Rect2:
	return Rect2(global_position + _lower_vault_rect.position, _lower_vault_rect.size)


func get_tags_matrix_global_rect() -> Rect2:
	return Rect2(global_position + _tags_matrix_rect.position, _tags_matrix_rect.size)


func get_personal_cards_global_rect() -> Rect2:
	return Rect2(global_position + _personal_cards_rect.position, _personal_cards_rect.size)


func get_avatar_global_rect() -> Rect2:
	return Rect2(global_position + Vector2(12.0, 10.0), Vector2(62.0, 62.0))


func pulse_role_avatar() -> void:
	_avatar_pulse_t = 1.0
	queue_redraw()


func set_zone_reveal_alphas(alphas: Dictionary) -> void:
	var changed := false
	if _zone_alphas.size() != alphas.size():
		changed = true
	else:
		for k in alphas.keys():
			if absf(float(_zone_alphas.get(k, 1.0)) - float(alphas[k])) > 0.004:
				changed = true
				break
	if not changed:
		return
	_zone_alphas = alphas.duplicate()
	queue_redraw()
	if _tooltip_overlay != null:
		_tooltip_overlay.queue_redraw()


func _get_zone_alpha(zone_key: String) -> float:
	return clampf(float(_zone_alphas.get(zone_key, 1.0)), 0.0, 1.0)


func _vital_zone_alpha(vital_key: String) -> float:
	match vital_key:
		"expValue": return _get_zone_alpha("vital_exp")
		"sanity": return _get_zone_alpha("vital_sanity")
		"bond": return _get_zone_alpha("vital_bond")
	return 1.0


static func _mod_alpha(col: Color, mult: float) -> Color:
	return Color(col.r, col.g, col.b, col.a * mult)


func set_sanity_warning_rim(alpha_weight: float) -> void:
	var clamped := clampf(alpha_weight, 0.0, 1.0)
	if is_equal_approx(_sanity_warning_rim_weight, clamped):
		return
	_sanity_warning_rim_weight = clamped
	queue_redraw()


func roll_res_display_value(res_key: String, from_val: int, to_val: int, dur_sec: float = 0.14) -> void:
	var norm := _normalize_target_key(res_key)
	_res_roll_anims[norm] = {
		"from": from_val,
		"to": to_val,
		"t": 0.0,
		"dur": maxf(0.05, dur_sec)
	}
	pop_slot(norm)
	queue_redraw()


func _resolve_displayed_res_val(res_key: String, actual_val: int) -> int:
	if not _res_roll_anims.has(res_key):
		return actual_val
	var rd: Dictionary = _res_roll_anims[res_key]
	var u := clampf(float(rd.get("t", 1.0)) / maxf(0.01, float(rd.get("dur", 0.14))), 0.0, 1.0)
	return int(round(lerpf(float(rd.get("from", actual_val)), float(rd.get("to", actual_val)), u)))


func resolve_float_slot(world_pos: Vector2) -> Dictionary:
	var local_pos := world_pos - global_position
	for vkey in ["sanity", "bond"]:
		if _vital_rects.has(vkey):
			var vrect: Rect2 = _vital_rects[vkey]
			if vrect.grow(4.0).has_point(local_pos):
				return {
					"slot_id": "vital:" + vkey,
					"align": "center",
					"anchor_x": global_position.x + 214.5,
					"slot0_cy": global_position.y + vrect.position.y + 12.5,
					"slot1_cy": global_position.y + vrect.position.y - 7.5
				}
	if _vital_rects.has("expValue"):
		var erect: Rect2 = _vital_rects["expValue"]
		if erect.grow(4.0).has_point(local_pos):
			return {
				"slot_id": "vital:expValue",
				"align": "center",
				"anchor_x": global_position.x + erect.get_center().x,
				"slot0_cy": global_position.y + erect.end.y - 1.0,
				"slot1_cy": global_position.y + erect.end.y - 20.5
			}
	for rkey_v in _res_rects.keys():
		var rkey := String(rkey_v)
		var tr: Rect2 = _res_rects[rkey]
		if tr.grow(6.0).has_point(local_pos):
			var is_upper := (rkey == "stamina" or rkey == "psy" or rkey == "trust")
			if local_pos.y >= tr.end.y - 28.0:
				var attr_off := 5.5 if is_upper else 5.0
				return {
					"slot_id": "attr:" + rkey,
					"align": "right",
					"anchor_x": global_position.x + tr.end.x - 5.5,
					"slot0_cy": global_position.y + tr.end.y + attr_off,
					"slot1_cy": global_position.y + tr.end.y + attr_off
				}
			return {
				"slot_id": "res:" + rkey,
				"align": "right",
				"anchor_x": global_position.x + tr.end.x - 5.5,
				"slot0_cy": global_position.y + tr.position.y + (68.0 if is_upper else 61.5),
				"slot1_cy": global_position.y + tr.position.y + (48.0 if is_upper else 42.0)
			}
	return {
		"slot_id": "left_misc:" + str(int(round(world_pos.y / 24.0))),
		"align": "center",
		"anchor_x": clampf(world_pos.x, 64.0, 316.0),
		"slot0_cy": clampf(world_pos.y - 16.0, 88.0, 1056.0),
		"slot1_cy": clampf(world_pos.y - 36.0, 88.0, 1056.0)
	}


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_pulse_time += delta
	var has_pop := false
	if _avatar_pulse_t > 0.0:
		_avatar_pulse_t = maxf(0.0, _avatar_pulse_t - delta / 0.24)
		has_pop = true
	for rk_roll in _res_roll_anims.keys():
		var rinfo: Dictionary = _res_roll_anims[rk_roll]
		var nt := float(rinfo.get("t", 0.0)) + delta
		if nt >= float(rinfo.get("dur", 0.14)):
			_res_roll_anims.erase(rk_roll)
		else:
			rinfo["t"] = nt
		has_pop = true
	for k in _slot_pop.keys():
		var v := float(_slot_pop[k]) - delta * 4.2
		if v <= 0.0:
			_slot_pop.erase(k)
		else:
			_slot_pop[k] = v
		has_pop = true
	if has_pop:
		_pulse_redraw_accum = 0.0
		queue_redraw()
		return
	var opp_val := int((player_data.get("resources", {}) as Dictionary).get("opp", 0))
	var has_pulse := (
		not _preview_payable_tags.is_empty()
		or not _preview_pay_plan.is_empty()
		or _sanity_warning_rim_weight > 0.005
		or selected_tag_filter != ""
		or _active_filter_target != ""
		or _hero_skill_filter_highlight
		or bool(action_hints.get("can_scout_clue", false))
		or bool(action_hints.get("can_chaos_hazard", false))
		or (bool(action_hints.get("can_visit_any", false)) and opp_val > 0)
		or _role_skill_can_act_cached
	)
	if has_pulse:
		_pulse_redraw_accum += delta
		if _pulse_redraw_accum >= 0.042:
			_pulse_redraw_accum = fmod(_pulse_redraw_accum, 0.042)
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		_hover_pos = mpos
		if not _dragging_res_key.is_empty():
			var dist := mpos.distance_to(_drag_start_pos)
			if not _drag_started_emitted and dist > 14.0:
				_drag_started_emitted = true
				resource_chip_drag_started.emit(_dragging_res_key, global_position + _drag_start_pos)
				resource_chip_drag_updated.emit(_dragging_res_key, global_position + mpos)
			elif _drag_started_emitted:
				resource_chip_drag_updated.emit(_dragging_res_key, global_position + mpos)
			return
		_update_hover_state(mpos)
		queue_redraw()
		if _tooltip_overlay != null:
			_tooltip_overlay.queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = event.position
		if event.pressed:
			if _get_zone_alpha("personal_cards_bar") >= 0.98 and _personal_cards_rect.has_point(mpos):
				Sfx.play_button()
				open_played_pile_requested.emit()
				accept_event()
				return
			for pid in _tab_rects.keys():
				if (_tab_rects[pid] as Rect2).has_point(mpos):
					Sfx.play_button()
					switch_viewed_player.emit(String(pid))
					accept_event()
					return
			for rid in _role_skill_rects.keys():
				if (_role_skill_rects[rid] as Rect2).has_point(mpos):
					Sfx.play_button()
					role_skill_requested.emit(String(rid))
					accept_event()
					return
			for vkey in _vital_rects.keys():
				if _vital_zone_alpha(String(vkey)) >= 0.98 and (_vital_rects[vkey] as Rect2).has_point(mpos):
					Sfx.play_chip_clink(1)
					filter_target_clicked.emit(String(vkey))
					_update_hover_state(mpos)
					queue_redraw()
					if _tooltip_overlay != null:
						_tooltip_overlay.queue_redraw()
					accept_event()
					return
			if _get_zone_alpha("tag_matrix") >= 0.98:
				for tkey in _tag_rects.keys():
					if (_tag_rects[tkey] as Rect2).has_point(mpos):
						Sfx.play_chip_clink(1)
						var tag_str := String(tkey)
						var next_filter := "" if selected_tag_filter == tag_str else tag_str
						selected_tag_filter = next_filter
						_active_filter_target = ("tag:" + next_filter) if not next_filter.is_empty() else ""
						tag_filter_toggled.emit(selected_tag_filter)
						filter_target_clicked.emit("tag:" + tag_str)
						_update_hover_state(mpos)
						queue_redraw()
						if _tooltip_overlay != null:
							_tooltip_overlay.queue_redraw()
						accept_event()
						return
			for rkey in _res_rects.keys():
				if _get_zone_alpha("res_" + String(rkey)) >= 0.98 and (_res_rects[rkey] as Rect2).has_point(mpos):
					_dragging_res_key = String(rkey)
					_drag_start_pos = mpos
					_drag_started_emitted = false
					accept_event()
					return
		else:
			if not _dragging_res_key.is_empty():
				var rk := _dragging_res_key
				var was_dragging := _drag_started_emitted
				var dist := mpos.distance_to(_drag_start_pos)
				_dragging_res_key = ""
				_drag_started_emitted = false
				if was_dragging:
					resource_chip_drag_released.emit(rk, global_position + mpos)
				elif dist < 10.0:
					Sfx.play_chip_clink(1)
					filter_target_clicked.emit(rk)
				accept_event()
				queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_res_key = ""
		_hover_vital_key = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		if _hover_tag_key != "":
			_hover_tag_key = ""
			tag_hovered_changed.emit("")
		_hover_tooltip_title = ""
		_hover_tooltip_body = ""
		queue_redraw()
		if _tooltip_overlay != null:
			_tooltip_overlay.queue_redraw()


func _strip_ability_prefix(txt: String) -> String:
	var s := txt.strip_edges()
	for pref in ["被动：", "被动:", "主动：", "主动:"]:
		if s.begins_with(pref):
			s = s.substr(pref.length()).strip_edges()
	return s


func _update_hover_state(mpos: Vector2) -> void:
	_hover_res_key = ""
	_hover_vital_key = ""
	_hover_tooltip_title = ""
	_hover_tooltip_body = ""
	_hover_tooltip_accent = Color("#60A5FA")
	var new_tag_hov := ""
	var pointing := false

	for rid_c in _role_skill_rects.keys():
		if (_role_skill_rects[rid_c] as Rect2).has_point(mpos):
			pointing = true
			break

	if _get_zone_alpha("tag_matrix") >= 0.98:
		for tkey in _tag_rects.keys():
			if (_tag_rects[tkey] as Rect2).has_point(mpos):
				new_tag_hov = String(tkey)
				pointing = true
				break

	if new_tag_hov != _hover_tag_key:
		_hover_tag_key = new_tag_hov
		tag_hovered_changed.emit(_hover_tag_key)

	if new_tag_hov != "":
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var tag_counts := _compute_live_tag_counts()
		var tag_disc := _compute_tag_discounts()
		var cnt := int(tag_counts.get(new_tag_hov, 0))
		var d_v := int(tag_disc.get(new_tag_hov, 0))
		var t_lbl := GameDB.tag_label(new_tag_hov)
		var is_tag_sel := (_active_filter_target == ("tag:" + new_tag_hov)) or (selected_tag_filter == new_tag_hov)
		_hover_tooltip_accent = GameDB.tag_color(new_tag_hov).lightened(0.18)
		_hover_tooltip_title = "%s标志  ·  已拥有 %d 枚" % [t_lbl, cnt]
		var lines_t: Array[String] = [GameDB.tag_role_hint(new_tag_hov)]
		if d_v > 0:
			lines_t.append("当前减费加成：打出带%s标志的卡牌费用 -%d 体力。" % [t_lbl, d_v])
		lines_t.append("再次点击退出筛选。" if is_tag_sel else "点击筛选含【%s】标志的手牌与在场蓝牌。" % t_lbl)
		_hover_tooltip_body = "\n".join(lines_t)
		return

	if _get_zone_alpha("personal_cards_bar") >= 0.98 and _personal_cards_rect.has_point(mpos):
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_hover_res_key = "personal_cards"
		_hover_tooltip_title = "在场与已打出卡牌"
		_hover_tooltip_body = "点击平滑定位到长桌面下方的在场蓝牌、常驻绿牌与已结算红牌区。\n已结算的红牌归入你自己的牌面参与终局因果力结算，不会进入公共弃牌堆。"
		return

	for rkey in _res_rects.keys():
		if _get_zone_alpha("res_" + String(rkey)) >= 0.98 and (_res_rects[rkey] as Rect2).has_point(mpos):
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_hover_res_key = String(rkey)
			_hover_tooltip_accent = GameDB.target_color(String(rkey)).lightened(0.16)
			_build_res_tooltip(String(rkey))
			return

	for vkey in _vital_rects.keys():
		if _vital_zone_alpha(String(vkey)) >= 0.98 and (_vital_rects[vkey] as Rect2).has_point(mpos):
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_hover_vital_key = String(vkey)
			_hover_tooltip_accent = GameDB.target_color(String(vkey)).lightened(0.16)
			_build_vital_tooltip(String(vkey))
			return

	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if pointing else Control.CURSOR_ARROW

	var talent_rects: Dictionary = get_meta("talent_rects", {})
	for tid in talent_rects.keys():
		if (talent_rects[tid] as Rect2).has_point(mpos):
			var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
			if not tdef.is_empty():
				_hover_tooltip_accent = Color("#C4B5FD")
				_hover_tooltip_title = "天赋 · " + String(tdef.get("name", tid))
				var ui_t2: Dictionary = tdef.get("uiText", {})
				var t_lines: Array[String] = []
				var eff_s := String(ui_t2.get("effectText", "")).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
				if not eff_s.is_empty():
					t_lines.append(eff_s)
				var t_tags: Array = tdef.get("tags", [])
				if not t_tags.is_empty():
					var t_names: Array[String] = []
					for tg_v in t_tags:
						t_names.append(GameDB.tag_label(String(tg_v)))
					t_lines.append("附带标志：" + "、".join(t_names))
				var t_quote := String(tdef.get("quote", "")).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
				if not t_quote.is_empty():
					t_lines.append("「" + t_quote + "」")
				_hover_tooltip_body = "\n".join(t_lines)
			return

	var role_rects: Dictionary = get_meta("role_rects", {})
	var matched_rid := ""
	for rid in role_rects.keys():
		if (role_rects[rid] as Rect2).has_point(mpos):
			matched_rid = String(rid)
			break
	if matched_rid.is_empty() and _role_pod_rect.has_point(mpos):
		var rids_cur: Array = player_data.get("roleIds", [])
		if not rids_cur.is_empty():
			matched_rid = String(rids_cur[0])
	if not matched_rid.is_empty():
		var rdef: Dictionary = GameDB.roles_by_id.get(matched_rid, {})
		if not rdef.is_empty():
			var liv := GameDB.get_role_livery(matched_rid)
			_hover_tooltip_accent = liv["accent"]
			_hover_tooltip_title = String(rdef.get("name", matched_rid))
			var ui_t: Dictionary = rdef.get("uiText", {})
			var lines: Array[String] = []
			var st_sta := int(rdef.get("startingStamina", 40)) + int((rdef.get("startingResources", {}) as Dictionary).get("stamina", 0))
			var st_san := int(rdef.get("startingSanity", 55))
			lines.append("起始体力 %d · 起始理智 %d" % [st_sta, st_san])
			var p_clean := _strip_ability_prefix(String(ui_t.get("passiveText", ""))).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
			var a_clean := _strip_ability_prefix(String(ui_t.get("actionText", ""))).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
			if not p_clean.is_empty():
				lines.append("被动能力：" + p_clean)
			if not a_clean.is_empty():
				lines.append("主动技能：" + a_clean)
			if not String(rdef.get("quote", "")).is_empty():
				lines.append("「" + String(rdef["quote"]).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，") + "」")
			_hover_tooltip_body = "\n".join(lines)
		return


func _build_vital_tooltip(vkey: String) -> void:
	var exp_val := int(player_data.get("expValue", 20))
	var phy := int(player_data.get("attributes", {}).get("physique", 0))
	var bond_cur := int(player_data.get("bond", 25))
	match vkey:
		"expValue":
			_hover_tooltip_title = "实验价值"
			_hover_tooltip_body = "每推进 1 格全局进度条立即提升 1 点实验价值。\n实验价值既是终局因果力的基础数值，也会在每晚与体质相加恢复 %d 点体力。" % maxi(0, exp_val + phy)
		"sanity":
			_hover_tooltip_title = "理智"
			_hover_tooltip_body = "维持清醒行动的精神防线，也可主动燃烧换取爆发收益。\n每晚未用完的机会将按 1 比 3 恢复理智。一旦理智降至 0 进入疯狂状态，日间只能执行标准行动。"
		"bond":
			_hover_tooltip_title = "羁绊"
			_hover_tooltip_body = "与同伴隔墙守望的情感联结（当前 %d / 100）。\n高羁绊可支撑《冲向阳光》《只要能出去》《失去了会伤心》等羁绊高分牌在终局结算大量因果力，三条越狱进度推满逃出后还可解锁标准行动【贴贴】继续拉升羁绊。迎合院方的牌最多将羁绊扣至 0 照常生效。" % bond_cur


func _build_res_tooltip(rkey: String) -> void:
	var exp_val := int(player_data.get("expValue", 20))
	var attrs: Dictionary = player_data.get("attributes", {})
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	match rkey:
		"stamina":
			var phy := int(attrs.get("physique", 0))
			_hover_tooltip_title = "体力与体质"
			_hover_tooltip_body = "购买手牌、打出卡牌与执行标准行动消耗体力。\n当前体质为 %d，每晚恢复 %d 点体力（实验价值 %d + 体质 %d）。" % [phy, maxi(0, exp_val + phy), exp_val, phy]
		"psy":
			_hover_tooltip_title = "异能与算力"
			_hover_tooltip_body = "打出带【异能】标志的卡牌时，每 1 点异能可抵扣 %d 点体力，也可用于发动角色或蓝牌技能。" % psy_rate
		"trust":
			_hover_tooltip_title = "信任度与魅力"
			_hover_tooltip_body = "打出带【信任】标志的卡牌时，每 1 点信任度可抵扣 %d 点体力，也可用于与话事人打好关系及交谈。" % trust_rate
		"opp":
			_hover_tooltip_title = "机会与自由"
			_hover_tooltip_body = "日间前往接触外围话事人或特殊地点的行动机会。\n每晚未用完的机会将按 1 比 3 自动恢复理智。"
		"clue":
			_hover_tooltip_title = "线索与感知"
			_hover_tooltip_body = "满 4 点可点击中央平面图上的发光房间探路，也可用于购买特殊地点地图熟悉环境。"
		"hazard":
			_hover_tooltip_title = "隐患与筹谋"
			_hover_tooltip_body = "满 4 点可点击顶部混乱槽引爆，推进 1 格医院全局混乱并提升 1 点实验价值。"


func _compute_live_tag_counts() -> Dictionary:
	if action_hints.has("tag_counts") and typeof(action_hints["tag_counts"]) == TYPE_DICTIONARY:
		return action_hints["tag_counts"]
	var counts: Dictionary = {}
	for t_init in GameDB.TAG_ORDER:
		counts[t_init] = 0
	for rid_v in player_data.get("roleIds", []):
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
		for tg in rdef.get("tags", []):
			counts[String(tg)] = int(counts.get(String(tg), 0)) + 1
	for tid_v in player_data.get("talentIds", []):
		var tdef: Dictionary = GameDB.talents_by_id.get(String(tid_v), {})
		for tg2 in tdef.get("tags", []):
			counts[String(tg2)] = int(counts.get(String(tg2), 0)) + 1
	for gid_v in player_data.get("inPlayGreens", []):
		var gdef: Dictionary = GameDB.cards_by_id.get(String(gid_v), {})
		for tg3 in gdef.get("tags", []):
			counts[String(tg3)] = int(counts.get(String(tg3), 0)) + 1
	for bid_v in player_data.get("inPlayBlues", []):
		var bdef: Dictionary = GameDB.cards_by_id.get(String(bid_v), {})
		for tg4 in bdef.get("tags", []):
			counts[String(tg4)] = int(counts.get(String(tg4), 0)) + 1
	for btg in player_data.get("bonusTags", []):
		counts[String(btg)] = int(counts.get(String(btg), 0)) + 1
	return counts


func _compute_tag_discounts() -> Dictionary:
	var disc := {}
	for rid_v in player_data.get("roleIds", []):
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
		var pas: Dictionary = rdef.get("passive", {})
		for tk in pas.get("tagDiscounts", pas.get("tagCostDiscounts", {})).keys():
			var dmap: Dictionary = pas.get("tagDiscounts", pas.get("tagCostDiscounts", {}))
			disc[String(tk)] = int(disc.get(String(tk), 0)) + int(dmap[tk])
		for any_it in pas.get("anyTagDiscounts", []):
			var amt_r := int(any_it.get("amount", 0))
			for tk_a in any_it.get("tags", []):
				disc[String(tk_a)] = int(disc.get(String(tk_a), 0)) + amt_r
	for cid_v in player_data.get("inPlayBlues", []):
		var cdef: Dictionary = GameDB.cards_by_id.get(String(cid_v), {})
		var bpas: Dictionary = cdef.get("passive", cdef.get("bluePassive", {}))
		for tk2 in bpas.get("tagDiscounts", bpas.get("tagCostDiscounts", {})).keys():
			var dmap2: Dictionary = bpas.get("tagDiscounts", bpas.get("tagCostDiscounts", {}))
			disc[String(tk2)] = int(disc.get(String(tk2), 0)) + int(dmap2[tk2])
		for any_it2 in bpas.get("anyTagDiscounts", []):
			var amt_b := int(any_it2.get("amount", 0))
			for tk_b in any_it2.get("tags", []):
				disc[String(tk_b)] = int(disc.get(String(tk_b), 0)) + amt_b
	return disc


func _find_active_role_skill_entry(role_ids: Array) -> Dictionary:
	var role_skills_hint: Dictionary = action_hints.get("role_skills", {})
	var used_roles: Array = player_data.get("activatedRolesToday", player_data.get("usedRoleActionsToday", []))
	var st_act := viewed_player_id == active_player_id and not bool(player_data.get("passedToday", false))
	for rid_v in role_ids:
		var rid := String(rid_v)
		var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
		var act: Dictionary = rdef.get("activeAction", rdef.get("roleAction", {}))
		if not act.is_empty():
			if role_skills_hint.has(rid) and typeof(role_skills_hint[rid]) == TYPE_DICTIONARY:
				var sk: Dictionary = role_skills_hint[rid]
				return {
					"has_active": true,
					"role_id": rid,
					"role_def": rdef,
					"act": act,
					"used_today": bool(sk.get("used_today", used_roles.has(rid))),
					"can_activate": bool(sk.get("can_activate", sk.get("ok", false))),
					"reason": String(sk.get("reason", ""))
				}
			var p_res: Dictionary = player_data.get("resources", {})
			var sp_ok := true
			var short_need := ""
			if act.has("resourcesSpend"):
				var sp: Dictionary = act["resourcesSpend"]
				for rk in sp.keys():
					if int(p_res.get(String(rk), 0)) < int(sp[rk]):
						sp_ok = false
						short_need = "需 %d %s" % [int(sp[rk]), GameDB.res_label(String(rk))]
						break
			var is_used := used_roles.has(rid)
			return {
				"has_active": true,
				"role_id": rid,
				"role_def": rdef,
				"act": act,
				"used_today": is_used,
				"can_activate": (not is_used) and st_act and sp_ok and int(player_data.get("sanity", 70)) > 0,
				"reason": short_need
			}
	return {"has_active": false}


func _draw_filter_glow_and_stroke(rect: Rect2, col: Color, radius: int, breath: float) -> void:
	var glow_r := Rect2(rect.position - Vector2(6.0, 6.0), rect.size + Vector2(12.0, 12.0))
	GameDB.draw_pill(self, glow_r, Color(col.r, col.g, col.b, lerpf(0.16, 0.34, breath)), Color(0, 0, 0, 0), 0, radius + 6)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	draw_style_box(sb, rect)


func _draw_dual_ring_pulse(rect: Rect2, col: Color, radius: int, pulse: float) -> void:
	var outer_r := Rect2(rect.position - Vector2(5.0, 5.0), rect.size + Vector2(10.0, 10.0))
	GameDB.draw_pill(self, outer_r, Color(col.r, col.g, col.b, 0.10 + 0.10 * pulse), Color(col.r, col.g, col.b, lerpf(0.28, 0.62, pulse)), 1, radius + 5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(col.r, col.g, col.b, lerpf(0.72, 1.0, pulse)).lightened(0.12)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	draw_style_box(sb, rect)


func _draw() -> void:
	var w := size.x
	var h := size.y
	_res_rects.clear()
	_vital_rects.clear()
	_role_skill_rects.clear()
	_tab_rects.clear()
	_tag_rects.clear()
	var role_rects := {}
	var talent_rects := {}

	var role_ids: Array = player_data.get("roleIds", [])
	var talent_ids: Array = player_data.get("talentIds", [])
	var primary_rid := String(role_ids[0]) if not role_ids.is_empty() else "R01"
	var primary_rdef: Dictionary = GameDB.roles_by_id.get(primary_rid, {})
	var liv := GameDB.get_role_livery(primary_rid)
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]
	var role_dark: Color = liv["dark_bg"]
	var role_paper: Color = liv["paper_bg"]
	var breath := 0.5 + 0.5 * sin(_pulse_time * 4.6)

	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), role_paper, role_prim.lerp(Color("#94A3B8"), 0.55), 16, 14, 0.22, 1)

	# 1. 顶部角色专属涂装头栏（104px）
	var head_h := 104.0
	if _cached_head_sb == null or _cached_head_bg != role_dark or _cached_head_bd != role_prim:
		if _cached_head_sb == null:
			_cached_head_sb = StyleBoxFlat.new()
			_cached_head_sb.corner_radius_top_left = 16
			_cached_head_sb.corner_radius_top_right = 16
			_cached_head_sb.border_width_bottom = 3
			_cached_head_sb.anti_aliasing = true
		_cached_head_sb.bg_color = role_dark
		_cached_head_sb.border_color = role_prim
		_cached_head_bg = role_dark
		_cached_head_bd = role_prim
	draw_style_box(_cached_head_sb, Rect2(0, 0, w, head_h))
	_header_rect = Rect2(0.0, 0.0, w, head_h)

	GameDB.draw_role_crest(self, Vector2(w - 48.0, 50.0), 30.0, primary_rid, 0.15)

	var av_scale := 1.0 + (0.08 * sin((1.0 - _avatar_pulse_t) * PI) if _avatar_pulse_t > 0.0 else 0.0)
	var av_center := Vector2(43.0, 41.0)
	var port_rect := Rect2(av_center - Vector2(31.0, 31.0) * av_scale, Vector2(62.0, 62.0) * av_scale)
	GameDB.draw_pill(self, port_rect, role_dark.lightened(0.10), role_acc, 2, 12)
	var port_tex := GameDB.get_role_portrait(primary_rid)
	if port_tex != null:
		draw_texture_rect(port_tex, port_rect.grow(-2.0), false)
	role_rects[primary_rid] = Rect2(10, 8, 192 if role_ids.size() > 1 else 228, 66)

	if role_ids.size() > 1:
		var sec_rid := String(role_ids[1])
		var sec_liv := GameDB.get_role_livery(sec_rid)
		var sec_rect := Rect2(204, 34, 36, 36)
		GameDB.draw_pill(self, sec_rect, Color("#111620"), sec_liv.get("accent", role_acc), 2, 9)
		var sec_tex := GameDB.get_role_portrait(sec_rid)
		if sec_tex != null:
			draw_texture_rect(sec_tex, Rect2(206, 36, 32, 32), false)
		role_rects[sec_rid] = Rect2(200, 30, 44, 44)

	var p_name := String(player_data.get("name", "单小林"))
	draw_string(GameDB.font_bold, Vector2(84, 36), p_name, HORIZONTAL_ALIGNMENT_LEFT, 116 if role_ids.size() > 1 else 160, 21, Color("#FFFFFF"))
	draw_string(GameDB.font_bold, Vector2(84, 60), String(liv.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 116 if role_ids.size() > 1 else 160, 13, role_acc)

	var is_tut_v247 := bool(action_hints.get("is_tutorial_v247", false))
	if not is_tut_v247:
		var auto_used := int(player_data.get("autonomyUsedToday", 0))
		var auto_lim := int(action_hints.get("autonomy_limit", 2))
		var auto_rem := maxi(0, auto_lim - auto_used)
		var out_pill := Rect2(w - 98, 12, 86, 28)
		GameDB.draw_pill(self, out_pill, role_prim if auto_rem > 0 else Color("#28303D"), role_acc if auto_rem > 0 else Color("#475569"), 1, 14)
		draw_string(GameDB.font_bold, Vector2(out_pill.position.x, out_pill.position.y + 19.5), "自主 %d/%d" % [auto_rem, auto_lim], HORIZONTAL_ALIGNMENT_CENTER, 86, 13, Color("#FFFFFF") if auto_rem > 0 else Color("#94A3B8"))

	var ty_pill := 76.0
	var tx_pill := 12.0
	for tid_v in talent_ids:
		var tid := String(tid_v)
		var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
		var tname := String(tdef.get("name", tid))
		var tw_p := minf(158.0, GameDB.font_bold.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0)
		var trect := Rect2(tx_pill, ty_pill, tw_p, 22)
		talent_rects[tid] = trect
		GameDB.draw_pill(self, trect, Color(1.0, 1.0, 1.0, 0.14), role_acc * Color(1, 1, 1, 0.62), 1, 11)
		draw_string(GameDB.font_bold, Vector2(trect.position.x, trect.position.y + 16.0), tname, HORIZONTAL_ALIGNMENT_CENTER, tw_p, 12, Color("#F1F5F9"))
		tx_pill += tw_p + 6.0

	set_meta("role_rects", role_rects)
	set_meta("talent_rects", talent_rects)

	var gap_step := 6.0
	var y := head_h + gap_step

	# 2. 独立全宽【角色技能与核心能力舱】
	var active_sk := _find_active_role_skill_entry(role_ids)
	var has_active_sk := bool(active_sk.get("has_active", false))
	_role_skill_can_act_cached = has_active_sk and bool(active_sk.get("can_activate", false))
	var pod_h := 48.0 if has_active_sk else 42.0
	_role_pod_rect = Rect2(10.0, y, w - 20.0, pod_h)
	var pulse_sk := 0.5 + 0.5 * sin(_pulse_time * 5.2)
	if has_active_sk:
		var sk_rid := String(active_sk["role_id"])
		var sk_rdef: Dictionary = active_sk["role_def"]
		var can_act := bool(active_sk["can_activate"])
		var is_used := bool(active_sk["used_today"])

		if can_act and not _hero_skill_filter_highlight:
			GameDB.draw_pill(self, Rect2(_role_pod_rect.position - Vector2(2, 2), _role_pod_rect.size + Vector2(4, 4)), Color("#10B981", 0.18 + 0.18 * pulse_sk), Color(0, 0, 0, 0), 0, 13)
		GameDB.draw_pill(self, _role_pod_rect, Color("#152420") if can_act else Color("#181D27"), Color("#34D399") if can_act else Color("#3A4558"), 2 if can_act else 1, 11)

		var sk_act: Dictionary = active_sk["act"]
		var fx := _role_pod_rect.position.x + 10.0
		var fy := _role_pod_rect.position.y + 11.0
		var sp_dict: Dictionary = sk_act.get("resourcesSpend", {})
		for rk_sp in sp_dict.keys():
			var ic_sp := GameDB.get_res_icon(String(rk_sp))
			var sp_pill := Rect2(fx, fy, 48.0, 26.0)
			GameDB.draw_pill(self, sp_pill, Color("#2E1D47"), Color("#A78BFA"), 1, 8)
			if ic_sp != null:
				draw_texture_rect(ic_sp, Rect2(fx + 4.0, fy + 3.0, 20.0, 20.0), false)
			draw_string(GameDB.font_num, Vector2(fx + 25.0, fy + 18.5), "-%d" % int(sp_dict[rk_sp]), HORIZONTAL_ALIGNMENT_LEFT, 22.0, 14, Color("#EDE9FE"))
			fx += 52.0

		draw_string(GameDB.font_bold, Vector2(fx, fy + 18.5), "➔", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, Color("#6EE7B7") if can_act else Color("#94A3B8"))
		fx += 18.0
		if int(sk_act.get("lookTopPickOne", 0)) > 0:
			var n_look := int(sk_act["lookTopPickOne"])
			var deck_ic := GameDB.get_icon("tree_emblem")
			var look_pill := Rect2(fx, fy, 42.0, 26.0)
			GameDB.draw_pill(self, look_pill, Color("#172334"), Color("#60A5FA"), 1, 8)
			if deck_ic != null:
				draw_texture_rect(deck_ic, Rect2(fx + 4.0, fy + 4.0, 18.0, 18.0), false)
			draw_string(GameDB.font_num, Vector2(fx + 23.0, fy + 18.5), str(n_look), HORIZONTAL_ALIGNMENT_LEFT, 18.0, 14, Color("#BAE6FD"))
			fx += 46.0
			var pick_pill := Rect2(fx, fy, 48.0, 26.0)
			GameDB.draw_pill(self, pick_pill, Color("#0F2E28"), Color("#34D399"), 1, 8)
			var card_ic_sk := GameDB.get_res_icon("card")
			if card_ic_sk != null:
				draw_texture_rect(card_ic_sk, Rect2(fx + 4.0, fy + 3.0, 20.0, 20.0), false)
			draw_string(GameDB.font_num, Vector2(fx + 25.0, fy + 18.5), "+1", HORIZONTAL_ALIGNMENT_LEFT, 22.0, 14, Color("#A7F3D0"))
		else:
			var rg_sk: Dictionary = sk_act.get("resourcesGain", {})
			for rk_g in rg_sk.keys():
				var ic_g := GameDB.get_res_icon(String(rk_g))
				var g_pill := Rect2(fx, fy, 50.0, 26.0)
				GameDB.draw_pill(self, g_pill, Color("#0F2E28"), Color("#34D399"), 1, 8)
				if ic_g != null:
					draw_texture_rect(ic_g, Rect2(fx + 4.0, fy + 3.0, 20.0, 20.0), false)
				draw_string(GameDB.font_num, Vector2(fx + 25.0, fy + 18.5), "+%d" % int(rg_sk[rk_g]), HORIZONTAL_ALIGNMENT_LEFT, 24.0, 14, Color("#A7F3D0"))
				fx += 54.0

		var btn_r := Rect2(_role_pod_rect.end.x - 86.0, _role_pod_rect.position.y + 6.0, 78.0, 36.0)
		if can_act:
			_role_skill_rects[sk_rid] = _role_pod_rect
			var btn_bg := Color("#059669").lerp(Color("#10B981"), pulse_sk * 0.45)
			GameDB.draw_pill(self, btn_r, btn_bg, Color("#A7F3D0"), 2, 10)
			draw_string(GameDB.font_bold, Vector2(btn_r.position.x, btn_r.position.y + 24.0), "▶ 发动", HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 14, Color("#FFFFFF"))
		elif is_used:
			GameDB.draw_pill(self, btn_r, Color("#262E3D"), Color("#475569"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(btn_r.position.x, btn_r.position.y + 24.0), "✓ 已用", HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 13, Color("#94A3B8"))
		else:
			GameDB.draw_pill(self, btn_r, Color("#202632"), Color("#3F4B5E"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(btn_r.position.x, btn_r.position.y + 24.0), "发动", HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 13, Color("#64748B"))
	else:
		GameDB.draw_pill(self, _role_pod_rect, Color("#1A202C"), role_prim.lerp(Color("#475569"), 0.45), 1, 11)
		var pas_badge := Rect2(_role_pod_rect.position.x + 8.0, _role_pod_rect.position.y + 8.0, 46.0, 26.0)
		GameDB.draw_pill(self, pas_badge, role_prim.darkened(0.18), role_acc, 1, 8)
		draw_string(GameDB.font_bold, Vector2(pas_badge.position.x, pas_badge.position.y + 18.0), "被动", HORIZONTAL_ALIGNMENT_CENTER, 46.0, 12, Color("#FFFFFF"))
		_draw_role_passive_formula(primary_rid, primary_rdef, Rect2(_role_pod_rect.position.x + 62.0, _role_pod_rect.position.y + 8.0, _role_pod_rect.size.x - 72.0, 26.0))

	if _hero_skill_filter_highlight:
		var hero_hi_col := GameDB.target_color(_active_filter_target) if not _active_filter_target.is_empty() else Color("#34D399")
		_draw_dual_ring_pulse(_role_pod_rect, hero_hi_col, 11, pulse_sk)

	y += pod_h + gap_step

	# 3. 核心三体征深石墨舱（实验价值 / 理智 / 羁绊，82px）
	var exp_val := int(player_data.get("expValue", 20))
	var sanity_val := int(player_data.get("sanity", 70))
	var bond_val := int(player_data.get("bond", 25))
	var attrs: Dictionary = player_data.get("attributes", {})

	var v_h := 82.0
	var v_box := Rect2(10, y, w - 20, v_h)
	_vitals_box_rect = v_box
	var a_exp := _get_zone_alpha("vital_exp")
	var a_san := _get_zone_alpha("vital_sanity")
	var a_bond := _get_zone_alpha("vital_bond")
	var all_vitals_full := (a_exp >= 0.995 and a_san >= 0.995 and a_bond >= 0.995)
	if all_vitals_full:
		GameDB.draw_pill(self, v_box, Color("#181C24"), Color("#364052"), 1, 12)
	else:
		GameDB.draw_pill(self, v_box, Color("#E3EAF2", 0.65), Color("#CBD5E1", 0.45), 1, 12)

	var exp_rect := Rect2(16, y + 6, 102, v_h - 12.0)
	_vital_rects["expValue"] = exp_rect
	if a_exp > 0.004:
		var exp_sel := (_active_filter_target == "expValue")
		var exp_hov := (_hover_vital_key == "expValue") and a_exp >= 0.98
		GameDB.draw_pill(
			self,
			exp_rect,
			_mod_alpha(Color("#2A3242") if (exp_sel or exp_hov) else Color("#222834"), a_exp),
			_mod_alpha(GameDB.target_color("expValue") if exp_sel else (role_acc if exp_hov else role_acc * Color(1, 1, 1, 0.72)), a_exp),
			2 if exp_sel else 1,
			10
		)
		if exp_sel:
			_draw_filter_glow_and_stroke(exp_rect, GameDB.target_color("expValue"), 10, breath)
		var exp_tex := GameDB.get_res_icon("expValue")
		if exp_tex != null:
			draw_texture_rect(exp_tex, Rect2(exp_rect.position.x + 6, exp_rect.position.y + 7, 20, 18), false, Color(1, 1, 1, a_exp))
		draw_string(GameDB.font_bold, Vector2(exp_rect.position.x + 28, exp_rect.position.y + 21), "实验价值", HORIZONTAL_ALIGNMENT_LEFT, 70, 13, _mod_alpha(Color("#E2E8F0"), a_exp))
		var exp_s := str(exp_val)
		var exp_fs := 24 if exp_val >= 100 else 29
		var exp_sw := GameDB.font_num.get_string_size(exp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, exp_fs).x
		draw_string(GameDB.font_num, Vector2(exp_rect.position.x + (exp_rect.size.x - exp_sw) * 0.5, exp_rect.position.y + (55.0 if exp_val >= 100 else 57.0)), exp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, exp_fs, _mod_alpha(Color("#FFFFFF"), a_exp))

	var san_hit := Rect2(122, y + 5, w - 136, 34)
	_vital_rects["sanity"] = san_hit
	if a_san > 0.004:
		var san_sel := (_active_filter_target == "sanity")
		var san_hov := (_hover_vital_key == "sanity") and a_san >= 0.98
		if not all_vitals_full:
			GameDB.draw_pill(self, san_hit, _mod_alpha(Color("#202938") if san_sel else (Color("#1D2532") if san_hov else Color("#181C24")), a_san), _mod_alpha(Color("#2DD4BF", 0.45) if san_hov else Color("#364052"), a_san), 1, 8)
		elif san_sel or san_hov:
			GameDB.draw_pill(self, san_hit, Color("#202938") if san_sel else Color("#1D2532"), Color("#2DD4BF", 0.45) if san_hov else Color(0, 0, 0, 0), 1 if san_hov else 0, 8)
		if san_sel:
			_draw_filter_glow_and_stroke(san_hit, GameDB.target_color("sanity"), 8, breath)
		elif _sanity_warning_rim_weight > 0.01:
			var warn_a := (0.28 + 0.34 * (0.5 + 0.5 * sin(_pulse_time * 5.6))) * _sanity_warning_rim_weight * a_san
			GameDB.draw_pill(self, san_hit.grow(1.5), Color("#E11D48", warn_a * 0.35), Color("#FB7185", warn_a), 2, 9)
		var san_rect := Rect2(126, y + 7, w - 144, 31)
		var san_ratio := clampf(float(sanity_val) / 100.0, 0.0, 1.0)
		var is_mad := sanity_val <= 0
		var san_icon := GameDB.get_res_icon("sanity")
		if san_icon != null:
			draw_texture_rect(san_icon, Rect2(san_rect.position.x, san_rect.position.y, 20, 20), false, Color(1, 1, 1, a_san))
		draw_string(GameDB.font_bold, Vector2(san_rect.position.x + 24, san_rect.position.y + 16), "理智", HORIZONTAL_ALIGNMENT_LEFT, 96, 14, _mod_alpha(Color("#FB7185") if is_mad else Color("#F1F5F9"), a_san))
		var san_txt := "%d / 100" % sanity_val
		var san_tw := GameDB.font_num.get_string_size(san_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(GameDB.font_num, Vector2(san_rect.end.x - san_tw, san_rect.position.y + 16), san_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _mod_alpha(Color("#5EEAD4"), a_san))
		var bar_bg1 := Rect2(san_rect.position.x, san_rect.position.y + 22, san_rect.size.x, 7.5)
		GameDB.draw_pill(self, bar_bg1, _mod_alpha(Color("#0D1016"), a_san), Color(0, 0, 0, 0), 0, 4)
		if san_ratio > 0.005:
			GameDB.draw_pill(self, Rect2(bar_bg1.position, Vector2(maxf(8.0, bar_bg1.size.x * san_ratio), 7.5)), _mod_alpha(Color("#E11D48") if sanity_val < 20 else Color("#14B8A6"), a_san), Color(0, 0, 0, 0), 0, 4)

	var bond_hit := Rect2(122, y + 42, w - 136, 34)
	_vital_rects["bond"] = bond_hit
	if a_bond > 0.004:
		var bond_sel := (_active_filter_target == "bond")
		var bond_hov := (_hover_vital_key == "bond") and a_bond >= 0.98
		if not all_vitals_full:
			GameDB.draw_pill(self, bond_hit, _mod_alpha(Color("#242032") if bond_sel else (Color("#1F1D2C") if bond_hov else Color("#181C24")), a_bond), _mod_alpha(Color("#F472B6", 0.45) if bond_hov else Color("#364052"), a_bond), 1, 8)
		elif bond_sel or bond_hov:
			GameDB.draw_pill(self, bond_hit, Color("#242032") if bond_sel else Color("#1F1D2C"), Color("#F472B6", 0.45) if bond_hov else Color(0, 0, 0, 0), 1 if bond_hov else 0, 8)
		if bond_sel:
			_draw_filter_glow_and_stroke(bond_hit, GameDB.target_color("bond"), 8, breath)
		var bond_rect := Rect2(126, y + 44, w - 144, 31)
		var bond_ratio := clampf(float(bond_val) / 100.0, 0.0, 1.0)
		var bond_icon := GameDB.get_res_icon("bond")
		if bond_icon != null:
			draw_texture_rect(bond_icon, Rect2(bond_rect.position.x, bond_rect.position.y, 20, 20), false, Color(1, 1, 1, a_bond))
		draw_string(GameDB.font_bold, Vector2(bond_rect.position.x + 24, bond_rect.position.y + 16), "羁绊", HORIZONTAL_ALIGNMENT_LEFT, 96, 14, _mod_alpha(Color("#F472B6") if bond_val > 0 else Color("#94A3B8"), a_bond))
		var bond_txt := "%d / 100" % bond_val
		var bond_tw := GameDB.font_num.get_string_size(bond_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(GameDB.font_num, Vector2(bond_rect.end.x - bond_tw, bond_rect.position.y + 16), bond_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _mod_alpha(Color("#F9A8D4"), a_bond))
		var bar_bg2 := Rect2(bond_rect.position.x, bond_rect.position.y + 22, bond_rect.size.x, 7.5)
		GameDB.draw_pill(self, bar_bg2, _mod_alpha(Color("#0D1016"), a_bond), Color(0, 0, 0, 0), 0, 4)
		if bond_ratio > 0.005:
			GameDB.draw_pill(self, Rect2(bar_bg2.position, Vector2(maxf(8.0, bar_bg2.size.x * bond_ratio), 7.5)), _mod_alpha(Color("#EC4899"), a_bond), Color(0, 0, 0, 0), 0, 4)

	y += v_h + gap_step

	# 4. 双层三宫格大图标大数字资源舱
	var resources: Dictionary = player_data.get("resources", {})
	var pulse_pay := 0.5 + 0.5 * sin(_pulse_time * 5.0)

	var vault_h := 120.0
	var vault_rect := Rect2(10, y, w - 20, vault_h)
	_upper_vault_rect = vault_rect
	GameDB.draw_pill(self, vault_rect, Color("#FBF8F1"), Color("#D97706", 0.68), 1, 12)

	var tile_w := (vault_rect.size.x - 20.0) / 3.0
	for col_i in range(3):
		var akey := GameDB.ATTR_ORDER[col_i]
		var rkey := GameDB.RES_ORDER[col_i]
		var aval := int(attrs.get(akey, 0))
		var rval := _resolve_displayed_res_val(rkey, int(resources.get(rkey, 0)))
		var pop_v := float(_slot_pop.get(rkey, 0.0))

		var trect := Rect2(vault_rect.position.x + 5.0 + float(col_i) * (tile_w + 5.0), vault_rect.position.y + 5.0, tile_w, vault_rect.size.y - 10.0)
		_res_rects[rkey] = trect
		var prod_box := Rect2(trect.position.x + 5.0, trect.end.y - 31.0, trect.size.x - 10.0, 26.0)
		_attr_rects[akey] = prod_box

		var a_res := _get_zone_alpha("res_" + rkey)
		var a_attr := _get_zone_alpha("attr_" + akey)
		if a_res > 0.004:
			var is_hov := (_hover_res_key == rkey) and a_res >= 0.98
			var is_filter_sel := _is_res_slot_filter_active(rkey)
			var is_resonating := (rkey == "stamina" and int(_preview_pay_plan.get("stamina", 0)) > 0) or _preview_payable_tags.has(rkey)
			var spend_amt := int(_preview_pay_plan.get(rkey, 0))
			var filter_col := GameDB.target_color(rkey)

			var t_bg := Color("#FFFBEB") if is_resonating else (filter_col.lerp(Color("#FFFFFF"), 0.88) if is_filter_sel else (Color("#FFFFFF") if not is_hov else Color("#FEF9E7")))
			var t_bd := filter_col if is_filter_sel else (Color("#F59E0B") if is_resonating else (GameDB.res_color(rkey) if (is_hov or pop_v > 0.0) else Color("#D6CBB8")))
			if is_resonating and not is_filter_sel:
				GameDB.draw_pill(self, Rect2(trect.position - Vector2(2, 2), trect.size + Vector2(4, 4)), _mod_alpha(Color("#F59E0B", 0.18 + 0.16 * pulse_pay), a_res), Color(0, 0, 0, 0), 0, 11)
			GameDB.draw_pill(self, trect, _mod_alpha(t_bg, a_res), _mod_alpha(t_bd, a_res), 2 if (is_filter_sel or is_hov or is_resonating) else 1, 10)
			if is_filter_sel:
				_draw_filter_glow_and_stroke(trect, filter_col, 10, breath)

			var r_icon := GameDB.get_res_icon(rkey)
			var ic_sz := 28.0 + pop_v * 5.0
			if r_icon != null:
				draw_texture_rect(r_icon, Rect2(trect.position.x + 8.0, trect.position.y + 7.0, ic_sz, ic_sz), false, Color(1, 1, 1, a_res))

			var r_s := str(rval)
			var r_fs := 20 if rval >= 100 else 26
			var r_sw := GameDB.font_num.get_string_size(r_s, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs).x
			draw_string(GameDB.font_num, Vector2(trect.end.x - 8.0 - r_sw, trect.position.y + (29.0 if rval >= 100 else 31.0)), r_s, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs, _mod_alpha(GameDB.COL_INK, a_res))
			draw_string(GameDB.font_bold, Vector2(trect.position.x + 9.0, trect.position.y + 54.0), GameDB.res_label(rkey), HORIZONTAL_ALIGNMENT_LEFT, 54.0, 13, _mod_alpha(GameDB.COL_MUTED, a_res))

			if rkey == "stamina" and a_attr > 0.004:
				var night_sta := maxi(0, exp_val + aval)
				var np_txt := "+%d/夜" % night_sta
				var np_tw := GameDB.font_num.get_string_size(np_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				var np_w := maxf(48.0, np_tw + 10.0)
				var np_pill := Rect2(trect.end.x - np_w - 6.0, trect.position.y + 38.5, np_w, 19.0)
				var np_a := minf(a_res, a_attr)
				GameDB.draw_pill(self, np_pill, _mod_alpha(Color("#FEF3C7"), np_a), _mod_alpha(Color("#F59E0B", 0.72), np_a), 1, 8)
				draw_string(GameDB.font_num, Vector2(np_pill.position.x + (np_w - np_tw) * 0.5, np_pill.position.y + 14.2), np_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _mod_alpha(Color("#92400E"), np_a))

			if spend_amt > 0:
				var sp_txt := "-%d" % spend_amt
				var sp_tw := GameDB.font_num.get_string_size(sp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var sp_w := maxf(32.0, sp_tw + 10.0)
				var sp_pill2 := Rect2(trect.end.x - sp_w - 2.0, trect.position.y - 6.0, sp_w, 19.0)
				GameDB.draw_pill(self, sp_pill2, _mod_alpha(Color("#D97706"), a_res), _mod_alpha(Color("#FFFFFF"), a_res), 1, 8)
				draw_string(GameDB.font_num, Vector2(sp_pill2.position.x + (sp_w - sp_tw) * 0.5, sp_pill2.position.y + 14.5), sp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _mod_alpha(Color("#FFFFFF"), a_res))

		if a_attr > 0.004:
			GameDB.draw_pill(self, prod_box, _mod_alpha(Color("#1D222D"), a_attr), _mod_alpha(Color("#3D485C"), a_attr), 1, 6)
			var sign_s := ("+%d" % aval) if aval >= 0 else str(aval)
			draw_string(GameDB.font_bold, Vector2(prod_box.position.x + 7.0, prod_box.position.y + 18.2), GameDB.attr_label(akey), HORIZONTAL_ALIGNMENT_LEFT, 40.0, 13, _mod_alpha(Color("#CBD5E1"), a_attr))
			var sign_sw := GameDB.font_num.get_string_size(sign_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(GameDB.font_num, Vector2(prod_box.end.x - 6.0 - sign_sw, prod_box.position.y + 19.0), sign_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _mod_alpha(Color("#FCA5A5") if aval < 0 else (Color("#FDE047") if col_i == 0 else Color("#93C5FD")), a_attr))

	y += vault_h + gap_step

	# 下舱：【机会 · 线索 · 隐患】（112px）
	var field_h := 112.0
	var field_rect := Rect2(10, y, w - 20, field_h)
	_lower_vault_rect = field_rect
	GameDB.draw_pill(self, field_rect, Color("#EDF1F6"), Color("#C4CDD8"), 1, 12)

	for col_j in range(3):
		var idx2 := col_j + 3
		var akey2 := GameDB.ATTR_ORDER[idx2]
		var rkey2 := GameDB.RES_ORDER[idx2]
		var aval2 := int(attrs.get(akey2, 0))
		var rval2 := _resolve_displayed_res_val(rkey2, int(resources.get(rkey2, 0)))
		var pop_v2 := float(_slot_pop.get(rkey2, 0.0))

		var frect := Rect2(field_rect.position.x + 5.0 + float(col_j) * (tile_w + 5.0), field_rect.position.y + 5.0, tile_w, field_rect.size.y - 10.0)
		_res_rects[rkey2] = frect
		var prod_box2 := Rect2(frect.position.x + 5.0, frect.end.y - 30.0, frect.size.x - 10.0, 25.0)
		_attr_rects[akey2] = prod_box2

		var a_res2 := _get_zone_alpha("res_" + rkey2)
		var a_attr2 := _get_zone_alpha("attr_" + akey2)
		if a_res2 > 0.004:
			var is_hov2 := (_hover_res_key == rkey2) and a_res2 >= 0.98
			var is_filter_sel2 := _is_res_slot_filter_active(rkey2)
			var filter_col2 := GameDB.target_color(rkey2)
			var actionable2 := false
			if rkey2 == "clue" and bool(action_hints.get("can_scout_clue", false)):
				actionable2 = true
			elif rkey2 == "hazard" and bool(action_hints.get("can_chaos_hazard", false)):
				actionable2 = true
			elif rkey2 == "opp" and bool(action_hints.get("can_visit_any", false)) and rval2 > 0:
				actionable2 = true

			var f_bg := filter_col2.lerp(Color("#FFFFFF"), 0.88) if is_filter_sel2 else (Color("#FFFFFF") if not is_hov2 else Color("#F1F7FC"))
			var f_bd := filter_col2 if is_filter_sel2 else (GameDB.res_color(rkey2) if (is_hov2 or actionable2 or pop_v2 > 0.0) else Color("#CBD5E1"))
			GameDB.draw_pill(self, frect, _mod_alpha(f_bg, a_res2), _mod_alpha(f_bd, a_res2), 2 if (is_filter_sel2 or is_hov2 or actionable2) else 1, 10)
			if is_filter_sel2:
				_draw_filter_glow_and_stroke(frect, filter_col2, 10, breath)

			var r_icon2 := GameDB.get_res_icon(rkey2)
			var ic_sz2 := 27.0 + pop_v2 * 5.0
			if r_icon2 != null:
				draw_texture_rect(r_icon2, Rect2(frect.position.x + 8.0, frect.position.y + 6.5, ic_sz2, ic_sz2), false, Color(1, 1, 1, a_res2))
			var r_s2 := str(rval2)
			var r_fs2 := 20 if rval2 >= 100 else 25
			var r_sw2 := GameDB.font_num.get_string_size(r_s2, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs2).x
			draw_string(GameDB.font_num, Vector2(frect.end.x - 8.0 - r_sw2, frect.position.y + (28.5 if rval2 >= 100 else 30.0)), r_s2, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs2, _mod_alpha(GameDB.COL_INK, a_res2))
			draw_string(GameDB.font_bold, Vector2(frect.position.x + 9.0, frect.position.y + 51.0), GameDB.res_label(rkey2), HORIZONTAL_ALIGNMENT_LEFT, 54.0, 13, _mod_alpha(GameDB.COL_MUTED, a_res2))

			if actionable2:
				var dc := GameDB.res_color(rkey2)
				dc.a = (0.55 + 0.45 * sin(_pulse_time * 5.2)) * a_res2
				draw_circle(Vector2(frect.end.x - 14.0, frect.position.y + 45.0), 5.0, dc)

		if a_attr2 > 0.004:
			GameDB.draw_pill(self, prod_box2, _mod_alpha(Color("#1D222D"), a_attr2), _mod_alpha(Color("#3D485C"), a_attr2), 1, 6)
			var sign_s2 := ("+%d" % aval2) if aval2 >= 0 else str(aval2)
			draw_string(GameDB.font_bold, Vector2(prod_box2.position.x + 7.0, prod_box2.position.y + 17.8), GameDB.attr_label(akey2), HORIZONTAL_ALIGNMENT_LEFT, 40.0, 13, _mod_alpha(Color("#CBD5E1"), a_attr2))
			var sign_sw2 := GameDB.font_num.get_string_size(sign_s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(GameDB.font_num, Vector2(prod_box2.end.x - 6.0 - sign_sw2, prod_box2.position.y + 18.5), sign_s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _mod_alpha(Color("#FCA5A5") if aval2 < 0 else Color("#93C5FD"), a_attr2))

	y += field_h + gap_step

	# 5. 纯图形大图标 12 枚标志矩阵（6×2，零文字标签，26px 图标 + 17px 粗体计数，悬停弹出详情）
	var tag_counts: Dictionary = _compute_live_tag_counts()
	var tag_disc := _compute_tag_discounts()
	var cols := 6
	var cell_w := (w - 20.0) / float(cols)
	var cell_h := 45.0
	var tag_row_gap := 6.0
	_tags_matrix_rect = Rect2(10.0, y, w - 20.0, cell_h * 2.0 + tag_row_gap)
	var a_tags := _get_zone_alpha("tag_matrix")
	for idx in range(GameDB.TAG_ORDER.size()):
		var tkey: String = GameDB.TAG_ORDER[idx]
		var cnt := int(tag_counts.get(tkey, 0))
		var d_val := int(tag_disc.get(tkey, 0))
		var cx := 10.0 + float(idx % cols) * cell_w
		var cy := y + float(idx / cols) * (cell_h + tag_row_gap)
		var crect := Rect2(cx + 2.0, cy, cell_w - 4.0, cell_h)
		_tag_rects[tkey] = crect
		if a_tags <= 0.004:
			continue

		var active_tag := cnt > 0 or d_val > 0
		var is_sel_filter := (_active_filter_target == ("tag:" + tkey)) or (selected_tag_filter == tkey)
		var is_ext_hint := (_external_hint_tag == tkey)
		var is_hov_tag := ((_hover_tag_key == tkey) and a_tags >= 0.98) or is_ext_hint
		var t_col := GameDB.target_color("tag:" + tkey)

		var c_bg := Color("#FFFFFF") if active_tag else Color(0.92, 0.94, 0.96, 0.52)
		if is_sel_filter:
			c_bg = t_col.lerp(Color("#FFFFFF"), 0.78)
		elif is_hov_tag:
			c_bg = t_col.lerp(Color("#FFFFFF"), 0.88)

		var c_bd := Color("#CBD5E1", 0.55)
		if is_sel_filter:
			c_bd = t_col
		elif is_hov_tag:
			c_bd = t_col.lightened(0.10)
		elif d_val > 0:
			c_bd = Color("#10B981")
		elif active_tag:
			c_bd = t_col.lerp(Color("#94A3B8"), 0.35)

		if is_sel_filter or is_ext_hint:
			GameDB.draw_pill(self, Rect2(crect.position - Vector2(4.0, 4.0), crect.size + Vector2(8.0, 8.0)), _mod_alpha(Color(t_col.r, t_col.g, t_col.b, lerpf(0.18, 0.36, breath)), a_tags), Color(0, 0, 0, 0), 0, 12)
		GameDB.draw_pill(self, crect, _mod_alpha(c_bg, a_tags), _mod_alpha(c_bd, a_tags), 2 if (is_sel_filter or is_hov_tag or active_tag) else 1, 9)

		var t_tex := GameDB.get_tag_icon(tkey)
		var modulate_c := _mod_alpha(Color(1, 1, 1, 1.0) if (active_tag or is_sel_filter or is_hov_tag) else Color(1, 1, 1, 0.28), a_tags)
		var two_digits := cnt >= 10
		var ic_sz_t := 22.0 if two_digits else 25.0
		var ic_x := crect.position.x + ((3.0 if two_digits else 4.5) if cnt > 0 else (crect.size.x - ic_sz_t) * 0.5)
		var ic_y := crect.position.y + (crect.size.y - ic_sz_t) * 0.5
		if tkey == "psy" or tkey == "trust":
			GameDB.draw_octagon_badge(self, Rect2(ic_x - 1.5, ic_y - 1.5, ic_sz_t + 3.0, ic_sz_t + 3.0), _mod_alpha(Color("#291F0E") if active_tag else Color("#FEF3C7", 0.45), a_tags), _mod_alpha(Color("#D97706", 1.0 if active_tag else 0.45), a_tags), 1.2)
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(ic_x, ic_y, ic_sz_t, ic_sz_t), false, modulate_c)
		if cnt > 0:
			var cnt_s := str(cnt)
			var num_fs := 15 if two_digits else 17
			var text_left := ic_x + ic_sz_t + (1.0 if two_digits else 2.0)
			var avail_w := maxf(18.0, crect.end.x - text_left - 1.5)
			var str_w := GameDB.font_num.get_string_size(cnt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs).x
			var draw_x := text_left + maxf(0.0, (avail_w - str_w) * 0.5)
			var draw_y := crect.position.y + (28.5 if two_digits else 29.0)
			draw_string(GameDB.font_num, Vector2(draw_x, draw_y), cnt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs, _mod_alpha(GameDB.COL_INK, a_tags))

		if d_val > 0:
			var dbadge := Rect2(crect.end.x - 22.0, crect.position.y - 6.0, 22.0, 16.0)
			GameDB.draw_octagon_badge(self, dbadge, _mod_alpha(Color("#059669"), a_tags), _mod_alpha(Color("#A7F3D0"), a_tags), 1.0)
			draw_string(GameDB.font_num, Vector2(dbadge.position.x, dbadge.position.y + 12.2), "-%d" % d_val, HORIZONTAL_ALIGNMENT_CENTER, dbadge.size.x, 11, _mod_alpha(Color("#FFFFFF"), a_tags))

	y += cell_h * 2.0 + tag_row_gap + gap_step

	# 6. 底部【已出卡牌：绿 · 蓝 · 红】（38px）
	var green_cnt: int = (player_data.get("inPlayGreens", player_data.get("playedGreens", [])) as Array).size()
	var blue_cnt: int = (player_data.get("inPlayBlues", []) as Array).size()
	var red_cnt: int = (player_data.get("settledEvents", []) as Array).size()
	_personal_cards_rect = Rect2(10.0, y, w - 20.0, 38.0)
	var a_pc := _get_zone_alpha("personal_cards_bar")
	var pill_specs := [
		{"key": "green", "lbl": "绿 %d" % green_cnt, "bg": Color("#E4F5EC"), "fg": Color("#134E3A"), "bd": Color("#23785E")},
		{"key": "blue", "lbl": "蓝 %d" % blue_cnt, "bg": Color("#E6EEF8"), "fg": Color("#1E3A5F"), "bd": Color("#2B5482")},
		{"key": "red", "lbl": "红 %d" % red_cnt, "bg": Color("#FCE8EC"), "fg": Color("#9F1239"), "bd": Color("#B83342")}
	]
	_personal_pill_rects.clear()
	var px_c := 94.0
	for ps in pill_specs:
		var pr_slot := Rect2(px_c, _personal_cards_rect.position.y + 6.0, 68.0, 26.0)
		_personal_pill_rects[String(ps["key"])] = pr_slot
		px_c += 73.0

	if a_pc > 0.004:
		var pc_hov := (_hover_res_key == "personal_cards") and a_pc >= 0.98
		GameDB.draw_pill(self, _personal_cards_rect, _mod_alpha(Color("#FFFFFF") if not pc_hov else Color("#F1F5F9"), a_pc), _mod_alpha(role_prim if pc_hov else Color("#CBD5E1"), a_pc), 1, 10)
		var py_mid := _personal_cards_rect.position.y + 25.0
		draw_string(GameDB.font_bold, Vector2(18.0, py_mid), "已出卡牌", HORIZONTAL_ALIGNMENT_LEFT, 72.0, 14, _mod_alpha(GameDB.COL_INK, a_pc))
		for ps2 in pill_specs:
			var pr := _personal_pill_rects[String(ps2["key"])] as Rect2
			GameDB.draw_pill(self, pr, _mod_alpha(ps2["bg"] as Color, a_pc), _mod_alpha(ps2["bd"] as Color, a_pc), 1, 12)
			draw_string(GameDB.font_bold, Vector2(pr.position.x, pr.position.y + 18.5), String(ps2["lbl"]), HORIZONTAL_ALIGNMENT_CENTER, 68.0, 13, _mod_alpha(ps2["fg"] as Color, a_pc))
		draw_string(GameDB.font_bold, Vector2(_personal_cards_rect.end.x - 22.0, py_mid), "▸", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 15, _mod_alpha(role_prim, a_pc))

	if _tooltip_overlay != null:
		_tooltip_overlay.queue_redraw()


func _draw_tooltip_overlay() -> void:
	if _hover_tooltip_title.is_empty() or _tooltip_overlay == null:
		return
	var box_w := 376.0
	var inner_w := box_w - 34.0
	var raw_lines := _hover_tooltip_body.split("\n")
	var paragraphs: Array[TextParagraph] = []
	var body_h := 0.0
	for i in range(raw_lines.size()):
		var ln := String(raw_lines[i]).strip_edges()
		if ln.is_empty():
			continue
		var tp := TextParagraph.new()
		tp.width = inner_w
		tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		tp.add_string(ln, GameDB.font_sans, 15)
		paragraphs.append(tp)
		body_h += tp.get_size().y + (7.0 if i + 1 < raw_lines.size() else 0.0)

	var box_h := 48.0 + body_h + 16.0
	var desired_global := global_position + _hover_pos + Vector2(22.0, 6.0)
	var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1920.0, 1080.0)
	if vp_sz.x < 100.0:
		vp_sz = Vector2(1920.0, 1080.0)
	var gx := clampf(desired_global.x, 12.0, vp_sz.x - box_w - 16.0)
	var gy := clampf(desired_global.y, 12.0, vp_sz.y - box_h - 16.0)
	var local_pt := Vector2(gx, gy) - global_position
	var r := Rect2(local_pt, Vector2(box_w, box_h))

	GameDB.draw_panel_pod(_tooltip_overlay, r, Color("#131720", 0.98), _hover_tooltip_accent, 12, 18, 0.48, 2)
	_tooltip_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 17.0, r.position.y + 30.0), _hover_tooltip_title, HORIZONTAL_ALIGNMENT_LEFT, inner_w, 17, _hover_tooltip_accent.lightened(0.22))
	_tooltip_overlay.draw_line(Vector2(r.position.x + 14.0, r.position.y + 39.0), Vector2(r.end.x - 14.0, r.position.y + 39.0), Color("#2E384B"), 1.0)

	var py := r.position.y + 46.0
	for tp_item in paragraphs:
		tp_item.draw(_tooltip_overlay.get_canvas_item(), Vector2(r.position.x + 17.0, py), Color("#F1F5F9"))
		py += tp_item.get_size().y + 7.0


func _draw_role_passive_formula(role_id: String, rdef: Dictionary, box: Rect2) -> void:
	var x := box.position.x + 4.0
	var cy := box.position.y + box.size.y * 0.5
	var pas: Dictionary = rdef.get("passive", {})
	match role_id:
		"R01":
			x = _draw_hud_tag_icon(x, cy, "truth")
			x = _draw_hud_sym(x, cy, "➔")
			_draw_hud_res_pill(x, cy, "clue", "+1", Color("#0F2E28"), Color("#34D399"), Color("#A7F3D0"))
		"R02":
			x = _draw_hud_tag_icon(x, cy, "psy")
			x = _draw_hud_sym(x, cy, "/")
			x = _draw_hud_tag_icon(x, cy, "bond")
			x = _draw_hud_sym(x, cy, ":")
			_draw_hud_res_pill(x, cy, "stamina", "-2", Color("#0F2E28"), Color("#34D399"), Color("#A7F3D0"))
		"R03":
			x = _draw_hud_res_pill(x, cy, "route", "-4", Color("#0F2E28"), Color("#34D399"), Color("#A7F3D0"))
			x = _draw_hud_sym(x, cy, "·")
			x = _draw_hud_res_pill(x, cy, "sanity", "-1", Color("#3B1420"), Color("#FB7185"), Color("#FECDD3"))
			x = _draw_hud_sym(x, cy, "➔")
			_draw_hud_res_pill(x, cy, "stamina", "+3", Color("#2E2312"), Color("#FBBF24"), Color("#FEF08A"))
		"R05":
			x = _draw_hud_res_pill(x, cy, "seat", "1", Color("#1E293B"), Color("#60A5FA"), Color("#BAE6FD"))
			x = _draw_hud_sym(x, cy, ":")
			x = _draw_hud_res_pill(x, cy, "trust", "-1", Color("#0F2E28"), Color("#34D399"), Color("#A7F3D0"))
			x = _draw_hud_sym(x, cy, "·")
			x = _draw_hud_tag_icon(x, cy, "trust")
			x = _draw_hud_sym(x, cy, "➔")
			_draw_hud_res_pill(x, cy, "trust", "+1", Color("#132A42"), Color("#60A5FA"), Color("#BAE6FD"))
		"R06":
			x = _draw_hud_tag_icon(x, cy, "scheme")
			x = _draw_hud_sym(x, cy, "/")
			x = _draw_hud_res_pill(x, cy, "chaos", "1", Color("#3B1420"), Color("#FB7185"), Color("#FECDD3"))
			x = _draw_hud_sym(x, cy, "➔")
			_draw_hud_res_pill(x, cy, "hazard", "+1", Color("#3B1420"), Color("#FB7185"), Color("#FECDD3"))
		"R07":
			x = _draw_hud_tag_icon(x, cy, "outside")
			x = _draw_hud_sym(x, cy, ":")
			x = _draw_hud_res_pill(x, cy, "stamina", "-2", Color("#0F2E28"), Color("#34D399"), Color("#A7F3D0"))
			x = _draw_hud_sym(x, cy, "·")
			x = _draw_hud_sym(x, cy, "➔")
			_draw_hud_res_pill(x, cy, "stamina", "+2", Color("#2E2312"), Color("#FBBF24"), Color("#FEF08A"))
		"R08":
			x = _draw_hud_tag_icon(x, cy, "item")
			x = _draw_hud_sym(x, cy, "/")
			x = _draw_hud_tag_icon(x, cy, "place")
			x = _draw_hud_sym(x, cy, ":")
			_draw_hud_res_pill(x, cy, "stamina", "-2", Color("#0F2E28"), Color("#34D399"), Color("#A7F3D0"))
		_:
			var pas_str := _strip_ability_prefix(String(rdef.get("uiText", {}).get("passiveText", "固有能力常驻生效")))
			if pas.is_empty() and pas_str == "":
				pas_str = "固有能力常驻生效"
			draw_string(GameDB.font_bold, Vector2(x, cy + 5.0), pas_str, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 8.0, 13, Color("#E2E8F0"))


func _draw_hud_tag_icon(x: float, cy: float, tag_key: String) -> float:
	var sz := 22.0
	var c := Vector2(x + sz * 0.5, cy)
	draw_circle(c, sz * 0.5 + 1.2, Color("#F8FAFC", 0.94))
	draw_arc(c, sz * 0.5 + 1.2, 0.0, TAU, 20, GameDB.tag_color(tag_key), 1.3, true)
	var tex := GameDB.get_tag_icon(tag_key)
	if tex != null:
		draw_texture_rect(tex, Rect2(c.x - sz * 0.5, c.y - sz * 0.5, sz, sz), false)
	return x + sz + 5.0


func _draw_hud_sym(x: float, cy: float, sym: String) -> float:
	var sw := 14.0 if sym == "➔" else 11.0
	draw_string(GameDB.font_bold, Vector2(x, cy + 5.0), sym, HORIZONTAL_ALIGNMENT_CENTER, sw, 14, Color("#94A3B8"))
	return x + sw + 3.0


func _draw_hud_res_pill(x: float, cy: float, res_key: String, num_txt: String, bg: Color, bd: Color, fg: Color) -> float:
	var tw := GameDB.font_num.get_string_size(num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var pw := 23.0 + tw + 9.0
	var r := Rect2(x, cy - 12.0, pw, 24.0)
	GameDB.draw_pill(self, r, bg, bd, 1, 12)
	var tex := GameDB.get_res_icon(res_key)
	if tex != null:
		draw_texture_rect(tex, Rect2(r.position.x + 3.5, r.position.y + 3.0, 18.0, 18.0), false)
	draw_string(GameDB.font_num, Vector2(r.position.x + 23.5, cy + 5.2), num_txt, HORIZONTAL_ALIGNMENT_LEFT, tw + 6.0, 14, fg)
	return x + pw + 5.0
