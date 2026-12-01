class_name HandFan
extends Control

## 《白屋 · 逃离圣心医院》扇形手牌容器 v2.1
## 支持 1~30+ 张手牌自适应扇面、56px 红海分流大避让、超多手牌滚轮横向平移浏览，以及平复思绪批量多选舍弃模式

signal card_targeting_started(card_id: String, anchor_global_pos: Vector2, target_mode: String)
signal card_targeting_updated(card_id: String, pointer_global_pos: Vector2)
signal card_targeting_released(card_id: String, pointer_global_pos: Vector2)
signal card_dropped_to_play(card_id: String, drop_global_pos: Vector2)
signal card_dropped_to_discard(card_id: String)
signal card_clicked(card_id: String, card_global_pos: Vector2)
signal card_hovered_changed(card_id: String)
signal card_interaction_cancelled(card_id: String)
signal card_drag_state_changed(card_id: String, dragging: bool, pointer_global_pos: Vector2, in_play_zone: bool, in_shred_zone: bool)

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

const SPRING_STIFFNESS := 265.0
const SPRING_DAMPING := 25.0
const HOVER_LIFT_PX := 52.0
const HOVER_SCALE := 1.24
const NEIGHBOR_PUSH_PX := 56.0
const DRAG_OUT_LOCAL_Y := 42.0
const CLICK_DRAG_THRESHOLD := 8.0

class CardSlotEntry:
	var card_id: String = ""
	var node: PhysicalCardScript = null
	var cur_center: Vector2 = Vector2.ZERO
	var vel_center: Vector2 = Vector2.ZERO
	var cur_rot: float = 0.0
	var vel_rot: float = 0.0
	var cur_scale: Vector2 = Vector2.ONE
	var vel_scale: Vector2 = Vector2.ZERO
	var deal_wait: float = 0.0
	var deal_order: int = 0
	var flipped_on_deal: bool = true

var _entries: Array[CardSlotEntry] = []
var _cached_db: GameDBType
var _cached_sfx: SfxType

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

var _hover_idx: int = -1
var _selected_card_id: String = ""
var _batch_select_mode: bool = false
var _batch_selected_map: Dictionary = {}
var _pan_offset_x: float = 0.0
var input_enabled: bool = true

var _shred_rect: Rect2 = Rect2()
var _has_shred_rect: bool = false

var _pressed_idx: int = -1
var _pressed_card_id: String = ""
var _press_start_global: Vector2 = Vector2.ZERO
var _last_pointer_global: Vector2 = Vector2.ZERO
var _pointer_velocity: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _is_targeting: bool = false
var _targeting_anchor_local: Vector2 = Vector2.ZERO

func _init() -> void:
	custom_minimum_size = Vector2(820.0, 250.0)
	size = Vector2(960.0, 260.0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = false

func _ready() -> void:
	set_process(true)
	set_process_input(true)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_clamp_pan_offset()
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		if _pressed_idx < 0:
			_set_hover_index(-1)

# ==================== 公共手牌管理接口 ====================

func set_shred_rect(global_rect: Rect2) -> void:
	_shred_rect = global_rect
	_has_shred_rect = global_rect.size.x > 1.0 and global_rect.size.y > 1.0

func clear_shred_rect() -> void:
	_shred_rect = Rect2()
	_has_shred_rect = false

func set_batch_select_mode(enabled: bool, selected_ids: Array = []) -> void:
	_batch_select_mode = enabled
	_batch_selected_map.clear()
	for raw_id in selected_ids:
		_batch_selected_map[String(raw_id)] = true
	if _batch_select_mode:
		cancel_interaction()
	_sync_card_selection_flags()
	queue_redraw()

func _sync_card_selection_flags() -> void:
	for e in _entries:
		if e.node != null and is_instance_valid(e.node):
			if _batch_select_mode:
				e.node.set_selected(_batch_selected_map.has(e.card_id))
			else:
				e.node.set_selected(e.card_id != "" and e.card_id == _selected_card_id)

func set_hand(card_models: Array) -> void:
	var old_map: Dictionary = {}
	for entry in _entries:
		if entry.card_id != "" and not old_map.has(entry.card_id):
			old_map[entry.card_id] = entry

	var next_entries: Array[CardSlotEntry] = []
	var spawn_origin := Vector2(size.x * 0.5, size.y + 80.0)

	for i in range(card_models.size()):
		var parsed := _parse_model(card_models[i])
		var cid := String(parsed["id"])
		var cdata: Dictionary = parsed["card"]
		var sinfo: Dictionary = parsed["state"]

		var slot: CardSlotEntry
		if old_map.has(cid):
			slot = old_map[cid]
			old_map.erase(cid)
			slot.node.setup_card(cdata, sinfo)
		else:
			slot = _create_slot_entry(cid, cdata, sinfo, spawn_origin)
		next_entries.append(slot)

	for leftover_key in old_map.keys():
		var dead_slot: CardSlotEntry = old_map[leftover_key]
		if dead_slot.node != null and is_instance_valid(dead_slot.node):
			dead_slot.node.queue_free()

	_entries = next_entries
	_clamp_pan_offset()
	_sync_card_selection_flags()
	if _pressed_idx >= _entries.size():
		cancel_interaction()
	_refresh_hover_from_pointer()
	queue_redraw()

func deal_cards_from(deck_global_pos: Vector2, card_models: Array, stagger_sec: float = 0.07) -> void:
	if card_models.is_empty():
		return

	var deck_local := get_global_transform().affine_inverse() * deck_global_pos
	var existing_ids: Dictionary = {}
	for e in _entries:
		existing_ids[e.card_id] = true

	var has_overlap := false
	for m in card_models:
		var p := _parse_model(m)
		if existing_ids.has(String(p["id"])):
			has_overlap = true
			break

	if has_overlap:
		var old_map: Dictionary = {}
		for e in _entries:
			old_map[e.card_id] = e
		var rebuilt: Array[CardSlotEntry] = []
		var deal_seq := 0
		for m in card_models:
			var p := _parse_model(m)
			var cid := String(p["id"])
			if old_map.has(cid):
				var kept: CardSlotEntry = old_map[cid]
				old_map.erase(cid)
				kept.node.setup_card(p["card"], p["state"])
				rebuilt.append(kept)
			else:
				var created := _create_dealt_slot(cid, p["card"], p["state"], deck_local, deal_seq, stagger_sec)
				deal_seq += 1
				rebuilt.append(created)
		for rem_id in old_map.keys():
			var rem_slot: CardSlotEntry = old_map[rem_id]
			if rem_slot.node != null and is_instance_valid(rem_slot.node):
				rem_slot.node.queue_free()
		_entries = rebuilt
	else:
		var deal_seq2 := 0
		for m in card_models:
			var p := _parse_model(m)
			var cid := String(p["id"])
			var created := _create_dealt_slot(cid, p["card"], p["state"], deck_local, deal_seq2, stagger_sec)
			deal_seq2 += 1
			_entries.append(created)

	_clamp_pan_offset()
	_sync_card_selection_flags()
	queue_redraw()

func clear_hand() -> void:
	cancel_interaction()
	for e in _entries:
		if e.node != null and is_instance_valid(e.node):
			e.node.queue_free()
	_entries.clear()
	_hover_idx = -1
	_pan_offset_x = 0.0
	queue_redraw()

func remove_card(card_id: String) -> void:
	for i in range(_entries.size()):
		if _entries[i].card_id == card_id:
			if _pressed_idx == i:
				cancel_interaction()
			var victim := _entries[i]
			_entries.remove_at(i)
			if victim.node != null and is_instance_valid(victim.node):
				victim.node.queue_free()
			break
	_clamp_pan_offset()
	_refresh_hover_from_pointer()
	queue_redraw()

func set_selected_card(card_id: String) -> void:
	_selected_card_id = card_id
	_sync_card_selection_flags()

func cancel_interaction() -> void:
	if _pressed_idx >= 0 and _pressed_idx < _entries.size():
		var e := _entries[_pressed_idx]
		if e.node != null:
			e.node.set_elevated(false)
			e.node.modulate = Color.WHITE
	_pressed_idx = -1
	_pressed_card_id = ""
	_is_dragging = false
	_is_targeting = false
	_pointer_velocity = Vector2.ZERO
	queue_redraw()

func get_card_count() -> int:
	return _entries.size()

func get_card_node(card_id: String) -> PhysicalCardScript:
	for e in _entries:
		if e.card_id == card_id:
			return e.node
	return null

func get_card_global_pos(card_id: String) -> Vector2:
	for e in _entries:
		if e.card_id == card_id and e.node != null:
			return get_global_transform() * e.cur_center
	return global_position + size * 0.5

func get_hovered_index() -> int:
	return _hover_idx

func set_hovered_card_by_id(card_id: String) -> void:
	if card_id.is_empty():
		_set_hover_index(-1)
		return
	for i in range(_entries.size()):
		if _entries[i].card_id == card_id:
			_set_hover_index(i)
			return
	_set_hover_index(-1)

# ==================== 内部构造与横向平移 ====================

func _get_max_pan_x() -> float:
	var total := _entries.size()
	if total <= 12:
		return 0.0
	var natural_span := float(total - 1) * 62.0
	var avail_w := maxf(320.0, size.x - 160.0)
	return maxf(0.0, (natural_span - avail_w) * 0.5)

func _clamp_pan_offset() -> void:
	var max_p := _get_max_pan_x()
	_pan_offset_x = clampf(_pan_offset_x, -max_p, max_p)

func _parse_model(raw_item: Variant) -> Dictionary:
	if typeof(raw_item) == TYPE_STRING:
		var sid := String(raw_item)
		var cdict: Dictionary = _db().cards_by_id.get(sid, {"id": sid, "name": sid, "type": "green", "cost": 0, "tags": []})
		return {"id": sid, "card": cdict, "state": {}}

	if typeof(raw_item) == TYPE_DICTIONARY:
		var d: Dictionary = raw_item
		if d.has("card") and typeof(d["card"]) == TYPE_DICTIONARY:
			var inner_c: Dictionary = d["card"]
			var inner_s: Dictionary = d.get("state", d.get("state_info", {}))
			return {"id": String(inner_c.get("id", "")), "card": inner_c, "state": inner_s}
		if d.has("card") and typeof(d["card"]) == TYPE_STRING:
			var cid_s := String(d["card"])
			var db_c: Dictionary = _db().cards_by_id.get(cid_s, {"id": cid_s})
			var inner_s2: Dictionary = d.get("state", d.get("state_info", {}))
			return {"id": cid_s, "card": db_c, "state": inner_s2}

		var cid := String(d.get("id", ""))
		var base_c: Dictionary = d
		if not d.has("name") and cid != "" and _db().cards_by_id.has(cid):
			base_c = _db().cards_by_id[cid]
		var state_d: Dictionary = {}
		for sk in ["playable", "disabled", "req_met", "effective_cost", "pay_plan", "reason", "tokens", "blue_ready", "blue_used", "selected", "show_quote", "action_label", "target_mode"]:
			if d.has(sk):
				state_d[sk] = d[sk]
		return {"id": cid, "card": base_c, "state": state_d}

	return {"id": "", "card": {}, "state": {}}

func _create_slot_entry(cid: String, cdata: Dictionary, sinfo: Dictionary, start_local: Vector2) -> CardSlotEntry:
	var card: PhysicalCardScript = PhysicalCardScript.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.setup_card(cdata, sinfo)
	add_child(card)

	var slot := CardSlotEntry.new()
	slot.card_id = cid
	slot.node = card
	slot.cur_center = start_local
	slot.cur_rot = 0.0
	slot.cur_scale = Vector2(0.86, 0.86)
	slot.flipped_on_deal = true
	_apply_slot_transform(slot, 1)
	return slot

func _create_dealt_slot(cid: String, cdata: Dictionary, sinfo: Dictionary, deck_local: Vector2, order_idx: int, stagger_sec: float) -> CardSlotEntry:
	var slot := _create_slot_entry(cid, cdata, sinfo, deck_local)
	slot.cur_scale = Vector2(0.56, 0.56)
	slot.cur_rot = -0.24
	slot.deal_order = order_idx
	slot.deal_wait = float(order_idx) * stagger_sec
	slot.flipped_on_deal = false
	slot.node.set_face_down(true)
	if slot.deal_wait <= 0.0001:
		slot.flipped_on_deal = true
		slot.node.flip_reveal(0.0)
		_sfx().play_card_draw(order_idx)
	_apply_slot_transform(slot, 30 + order_idx)
	return slot

# ==================== 圆弧几何与 20+ 手牌红海分流避让 ====================

func compute_slot_rest_pose(index: int, total: int, hover_index: int) -> Dictionary:
	var fan_cx := size.x * 0.5 + _pan_offset_x
	var base_cy := maxf(92.0, size.y - 168.0)

	var u := 0.0
	var angle_deg := 0.0
	var arc_x := fan_cx
	var arc_y := base_cy

	if total >= 2:
		u = (float(index) / float(total - 1)) * 2.0 - 1.0
		var max_half_deg := minf(15.0, float(total - 1) * 2.2)
		if total > 14:
			max_half_deg = minf(9.0, max_half_deg)
		angle_deg = u * max_half_deg

		var avail_w := maxf(300.0, size.x - 160.0)
		var step_x := clampf(avail_w / float(total - 1), 46.0 if total <= 16 else 56.0, 114.0)
		if total <= 16:
			step_x = clampf(avail_w / float(total - 1), 42.0, 114.0)
		else:
			step_x = 62.0
		var span := step_x * float(total - 1)
		arc_x = fan_cx - span * 0.5 + step_x * float(index)
		arc_y = base_cy + (u * u) * minf(11.0, 3.0 + float(total) * 0.9)

	var target_pos := Vector2(arc_x, arc_y)
	var target_rot := deg_to_rad(angle_deg)
	var target_scl := Vector2.ONE
	var target_z := index + 1

	# 批量弃牌模式下被勾选的手牌自动抬升并摆正，清晰标识待舍弃状态
	if _batch_select_mode and index >= 0 and index < _entries.size():
		if _batch_selected_map.has(_entries[index].card_id):
			target_pos.y -= 28.0
			target_rot = 0.0
			target_scl = Vector2(1.05, 1.05)

	if hover_index >= 0 and hover_index < total:
		var dist := absi(index - hover_index)
		if index == hover_index:
			target_pos = Vector2(arc_x, base_cy - HOVER_LIFT_PX)
			target_rot = 0.0
			target_scl = Vector2(HOVER_SCALE, HOVER_SCALE)
			target_z = 68
		else:
			var push := NEIGHBOR_PUSH_PX
			if dist == 2:
				push = NEIGHBOR_PUSH_PX * 0.65
			elif dist >= 3:
				push = NEIGHBOR_PUSH_PX * 0.42
			if index < hover_index:
				target_pos.x -= push
			else:
				target_pos.x += push

	return {
		"center": target_pos,
		"rot": target_rot,
		"scale": target_scl,
		"z_index": target_z
	}

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if dt <= 0.0:
		return

	_pointer_velocity = _pointer_velocity.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	if not input_enabled:
		if _pressed_idx >= 0:
			cancel_interaction()
		if _hover_idx >= 0:
			_set_hover_index(-1)
	elif _pressed_idx < 0 and is_visible_in_tree():
		_refresh_hover_from_pointer()

	var total := _entries.size()
	var effective_hover := _hover_idx if _pressed_idx < 0 else -1
	if effective_hover < 0 and _pressed_idx < 0 and not _batch_select_mode and not _selected_card_id.is_empty():
		for si in range(total):
			if _entries[si].card_id == _selected_card_id:
				effective_hover = si
				break

	for i in range(total):
		var slot := _entries[i]
		if slot.node == null or not is_instance_valid(slot.node):
			continue

		if not slot.flipped_on_deal:
			slot.deal_wait -= delta
			if slot.deal_wait <= 0.0:
				slot.flipped_on_deal = true
				slot.node.flip_reveal(0.0)
				_sfx().play_card_draw(slot.deal_order)
			else:
				_apply_slot_transform(slot, 30 + i)
				continue

		var target_center: Vector2
		var target_rot: float
		var target_scl: Vector2
		var target_z: int

		if i == _pressed_idx and _is_dragging and not _batch_select_mode:
			var local_mouse := get_local_mouse_position()
			var global_mouse := get_global_mouse_position()
			if _is_targeting:
				target_center = _targeting_anchor_local
				target_rot = 0.0
				target_scl = Vector2(1.12, 1.12)
				target_z = 75
				slot.node.modulate = Color.WHITE
			else:
				target_center = local_mouse
				target_rot = clampf(_pointer_velocity.x * 0.00034, -0.22, 0.22)
				if _has_shred_rect and _shred_rect.has_point(global_mouse):
					target_scl = Vector2(0.94, 0.94)
					slot.node.modulate = Color(1.0, 0.88, 0.90, 0.96)
				else:
					target_scl = Vector2(1.14, 1.14)
					slot.node.modulate = Color.WHITE
				target_z = 80
			slot.node.set_elevated(true)
			slot.node.set_hovered_visual(false)
		else:
			var pose := compute_slot_rest_pose(i, total, effective_hover)
			target_center = pose["center"]
			target_rot = float(pose["rot"])
			target_scl = pose["scale"]
			target_z = int(pose["z_index"])
			var is_hov := (i == effective_hover)
			slot.node.set_hovered_visual(is_hov)
			slot.node.set_elevated(is_hov or (_batch_select_mode and _batch_selected_map.has(slot.card_id)))
			slot.node.modulate = Color.WHITE

		var force_p := (target_center - slot.cur_center) * SPRING_STIFFNESS - slot.vel_center * SPRING_DAMPING
		slot.vel_center += force_p * dt
		slot.cur_center += slot.vel_center * dt

		var rot_diff := wrapf(target_rot - slot.cur_rot, -PI, PI)
		var force_r := rot_diff * SPRING_STIFFNESS - slot.vel_rot * SPRING_DAMPING
		slot.vel_rot += force_r * dt
		slot.cur_rot += slot.vel_rot * dt

		var force_s := (target_scl - slot.cur_scale) * SPRING_STIFFNESS - slot.vel_scale * SPRING_DAMPING
		slot.vel_scale += force_s * dt
		slot.cur_scale += slot.vel_scale * dt

		_apply_slot_transform(slot, target_z)

	if _is_dragging:
		queue_redraw()

func _apply_slot_transform(slot: CardSlotEntry, z_val: int) -> void:
	var c := slot.node
	c.pivot_offset = c.size * 0.5
	c.position = slot.cur_center - c.size * 0.5
	c.rotation = slot.cur_rot
	if c.is_face_down() or c.scale.x < 0.82:
		c.scale = Vector2(c.scale.x, slot.cur_scale.y)
	else:
		c.scale = slot.cur_scale
	c.z_index = z_val

# ==================== 指针命中与双模拖拽交互 ====================

func _event_canvas_pos(ev: InputEventMouse) -> Vector2:
	if DisplayServer.get_name() == "headless":
		return ev.global_position
	return get_global_mouse_position()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not input_enabled:
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gpos := _event_canvas_pos(mm)
		_pointer_velocity = mm.velocity
		_last_pointer_global = gpos

		if _pressed_idx >= 0 and _pressed_idx < _entries.size() and not _batch_select_mode:
			_handle_drag_motion(gpos)
		else:
			_refresh_hover_at_global(gpos)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var bpos := _event_canvas_pos(mb)

		# 超多手牌 (>12张) 支持鼠标滚轮丝滑横向平移
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _get_max_pan_x() > 1.0:
				var local_b := get_global_transform().affine_inverse() * bpos
				if Rect2(Vector2(-40, -60), size + Vector2(80, 90)).has_point(local_b):
					var dir := 1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
					_pan_offset_x += dir * 92.0
					_clamp_pan_offset()
					_refresh_hover_at_global(bpos)
					queue_redraw()
					get_viewport().set_input_as_handled()
					return

		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _hit_test_card(bpos)
				if hit >= 0:
					if _batch_select_mode:
						var hit_cid := _entries[hit].card_id
						var cgp := get_global_transform() * _entries[hit].cur_center
						card_clicked.emit(hit_cid, cgp)
						get_viewport().set_input_as_handled()
						return
					_begin_press(hit, bpos)
					get_viewport().set_input_as_handled()
			else:
				if _pressed_idx >= 0:
					_finish_release(bpos)
					get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and _pressed_idx >= 0:
			_abort_active_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and kev.keycode == KEY_ESCAPE and _pressed_idx >= 0:
			_abort_active_drag()
			get_viewport().set_input_as_handled()

func _abort_active_drag() -> void:
	var cid := _pressed_card_id
	var was_targeting := _is_targeting
	cancel_interaction()
	card_drag_state_changed.emit(cid, false, Vector2.ZERO, false, false)
	if was_targeting and cid != "":
		card_targeting_released.emit(cid, Vector2(-99999.0, -99999.0))
	if cid != "":
		card_interaction_cancelled.emit(cid)

func _begin_press(idx: int, gpos: Vector2) -> void:
	_pressed_idx = idx
	_pressed_card_id = _entries[idx].card_id
	_press_start_global = gpos
	_last_pointer_global = gpos
	_is_dragging = false
	_is_targeting = false

func _handle_drag_motion(gpos: Vector2) -> void:
	if _pressed_idx < 0 or _pressed_idx >= _entries.size():
		return

	if not _is_dragging and gpos.distance_to(_press_start_global) > CLICK_DRAG_THRESHOLD:
		_is_dragging = true

	if not _is_dragging:
		return

	var slot := _entries[_pressed_idx]
	var local_pos := get_global_transform().affine_inverse() * gpos
	var t_mode := slot.node.get_target_mode()
	var in_shred := _has_shred_rect and _shred_rect.has_point(gpos)
	var in_play := (not in_shred) and local_pos.y < DRAG_OUT_LOCAL_Y
	card_drag_state_changed.emit(slot.card_id, true, gpos, in_play, in_shred)

	if t_mode != "none":
		if not _is_targeting and local_pos.y < DRAG_OUT_LOCAL_Y and not in_shred:
			_is_targeting = true
			var clamped_x := clampf(slot.cur_center.x, 120.0, maxf(120.0, size.x - 120.0))
			_targeting_anchor_local = Vector2(clamped_x, -26.0)
			var anchor_global := get_global_transform() * _targeting_anchor_local
			card_targeting_started.emit(slot.card_id, anchor_global, t_mode)
			card_targeting_updated.emit(slot.card_id, gpos)
		elif _is_targeting:
			card_targeting_updated.emit(slot.card_id, gpos)

func _finish_release(gpos: Vector2) -> void:
	var idx := _pressed_idx
	var cid := _pressed_card_id
	var was_dragging := _is_dragging
	var was_targeting := _is_targeting

	var card_center_global := gpos
	if idx >= 0 and idx < _entries.size():
		card_center_global = get_global_transform() * _entries[idx].cur_center

	cancel_interaction()
	card_drag_state_changed.emit(cid, false, gpos, false, false)

	if cid == "":
		return

	if not was_dragging:
		card_clicked.emit(cid, card_center_global)
		return

	if was_targeting:
		card_targeting_released.emit(cid, gpos)
		return

	if _has_shred_rect and _shred_rect.has_point(gpos):
		card_dropped_to_discard.emit(cid)
		return

	var local_release := get_global_transform().affine_inverse() * gpos
	if local_release.y < DRAG_OUT_LOCAL_Y:
		card_dropped_to_play.emit(cid, gpos)

func _refresh_hover_from_pointer() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_refresh_hover_at_global(get_global_mouse_position())

func _refresh_hover_at_global(gpos: Vector2) -> void:
	var hit := _hit_test_card(gpos)
	_set_hover_index(hit)

func _set_hover_index(new_idx: int) -> void:
	if _hover_idx == new_idx:
		return
	_hover_idx = new_idx
	if _hover_idx >= 0 and _hover_idx < _entries.size():
		_sfx().play_card_hover(randf_range(-0.035, 0.035))
		card_hovered_changed.emit(_entries[_hover_idx].card_id)
	else:
		card_hovered_changed.emit("")

func _hit_test_card(gpos: Vector2) -> int:
	if _entries.is_empty():
		return -1

	if _hover_idx >= 0 and _hover_idx < _entries.size():
		var h_node := _entries[_hover_idx].node
		if h_node != null and is_instance_valid(h_node):
			var h_local := h_node.get_global_transform().affine_inverse() * gpos
			var pad_rect := Rect2(Vector2(-6.0, -6.0), h_node.size + Vector2(12.0, 12.0))
			if pad_rect.has_point(h_local):
				return _hover_idx

	var best_idx := -1
	var best_z := -9999
	for i in range(_entries.size()):
		var c := _entries[i].node
		if c == null or not is_instance_valid(c):
			continue
		var lp := c.get_global_transform().affine_inverse() * gpos
		if Rect2(Vector2.ZERO, c.size).has_point(lp):
			if c.z_index >= best_z:
				best_z = c.z_index
				best_idx = i
	return best_idx

func set_simulated_hover_index(idx: int) -> void:
	_set_hover_index(idx)

# ==================== 扇形托盘底座轻绘 ====================

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return

	var arc_pts := PackedVector2Array()
	var steps := 36
	for i in range(steps + 1):
		var u := (float(i) / float(steps)) * 2.0 - 1.0
		var px := w * 0.5 + u * minf(w * 0.45, 440.0)
		var py := h - 18.0 + (u * u) * 14.0
		arc_pts.append(Vector2(px, py))
	var rail_col := Color("#D97706", 0.55) if _batch_select_mode else Color("#94A3B8", 0.35)
	draw_polyline(arc_pts, rail_col, 2.0, true)

	# 当手牌超过 12 张可滚轮平移时，在两侧显示轻巧导轨箭头提示
	var max_p := _get_max_pan_x()
	if max_p > 1.0 and _db() != null and _db().font_bold != null:
		if _pan_offset_x < max_p - 4.0:
			_db().draw_pill(self, Rect2(-28.0, h * 0.42, 34.0, 46.0), Color("#181C24", 0.86), Color("#60A5FA"), 1, 10)
			draw_string(_db().font_bold, Vector2(-28.0, h * 0.42 + 31.0), "‹", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 24, Color("#FFFFFF"))
		if _pan_offset_x > -max_p + 4.0:
			_db().draw_pill(self, Rect2(w - 6.0, h * 0.42, 34.0, 46.0), Color("#181C24", 0.86), Color("#60A5FA"), 1, 10)
			draw_string(_db().font_bold, Vector2(w - 6.0, h * 0.42 + 31.0), "›", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 24, Color("#FFFFFF"))

	if _is_dragging and not _is_targeting:
		var dash_y := DRAG_OUT_LOCAL_Y
		var x0 := w * 0.15
		var x1 := w * 0.85
		var cur_x := x0
		while cur_x < x1:
			draw_line(Vector2(cur_x, dash_y), Vector2(minf(cur_x + 10.0, x1), dash_y), Color("#286684", 0.42), 1.5)
			cur_x += 18.0
