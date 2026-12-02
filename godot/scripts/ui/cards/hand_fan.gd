class_name HandFan
extends Control

## 《白屋 · 逃离圣心医院》扇形手牌与平铺整理容器 v2.1.1
## 对标《殖民火星》CardSortButtons + SortableCards：
## 1. 扇面顶部内嵌快捷整理条（默认 / 可出 / 牌标 / 费用▲▼ / 类型 / 因果力▼▲），切换时手牌弹簧丝滑重排，牌标模式下同组浮现牌标簇头徽记
## 2. 一键【展开平铺】（按钮或 Tab 键）：升起零重叠多行实体卡牌矩阵（保留左右面板视野，自带 12 牌标快筛，支持直接选牌打出与批量多选舍弃）
## 3. 完整保留 1~35+ 张自适应圆弧几何、56px 邻牌分流避让、滚轮横向平移与双模拖拽状态机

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
	var card_data: Dictionary = {}
	var state_info: Dictionary = {}
	var original_seq: int = 0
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
var _next_seq_counter: int = 0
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
var _highlighted_tag_key: String = ""
var _batch_select_mode: bool = false
var _batch_selected_map: Dictionary = {}
var _pan_offset_x: float = 0.0
var input_enabled: bool = true

var sort_key: String = "default" # "default" | "playable" | "tag" | "cost" | "type" | "vp"
var sort_reversed: bool = false
var _grid_expanded: bool = false
var _grid_tag_filter: String = ""
var _grid_page: int = 0

var _chrome_overlay: Control = null
var _sort_btn_rects: Dictionary = {}
var _expand_btn_rect: Rect2 = Rect2()
var _hover_bar_key: String = ""
var _pulse_time: float = 0.0

var _grid_overlay: Control = null
var _grid_card_holder: Control = null
var _grid_cards: Array[PhysicalCardScript] = []
var _grid_sort_rects: Dictionary = {}
var _grid_tag_rects: Dictionary = {}
var _grid_close_rect: Rect2 = Rect2()
var _grid_prev_rect: Rect2 = Rect2()
var _grid_next_rect: Rect2 = Rect2()
var _grid_hover_key: String = ""
var _grid_tween: Tween = null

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

	_chrome_overlay = Control.new()
	_chrome_overlay.name = "HandSortChrome"
	_chrome_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chrome_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chrome_overlay.z_index = 60
	_chrome_overlay.draw.connect(_draw_sort_chrome)
	add_child(_chrome_overlay)

	_grid_overlay = Control.new()
	_grid_overlay.name = "ExpandedHandGrid"
	_grid_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_overlay.z_index = 108
	_grid_overlay.visible = false
	_grid_overlay.draw.connect(_draw_grid_overlay)
	add_child(_grid_overlay)

	_grid_card_holder = Control.new()
	_grid_card_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grid_card_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid_overlay.add_child(_grid_card_holder)

	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_clamp_pan_offset()
		queue_redraw()
		if _chrome_overlay != null:
			_chrome_overlay.queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		if _pressed_idx < 0:
			_set_hover_index(-1)


# ==================== 公共手牌与排序/平铺接口 ====================

func is_grid_expanded() -> bool:
	return _grid_expanded


func close_grid_view() -> void:
	set_grid_expanded(false)


func set_grid_expanded(expanded: bool) -> void:
	if _grid_expanded == expanded:
		return
	_grid_expanded = expanded
	for e in _entries:
		if e.node != null and is_instance_valid(e.node):
			e.node.visible = not _grid_expanded
	if _chrome_overlay != null:
		_chrome_overlay.visible = not _grid_expanded
	if _grid_expanded:
		cancel_interaction()
		_set_hover_index(-1)
		_grid_page = 0
		if _grid_overlay != null:
			_grid_overlay.visible = true
			if _grid_tween != null and _grid_tween.is_valid():
				_grid_tween.kill()
			if DisplayServer.get_name() == "headless":
				_grid_overlay.modulate = Color.WHITE
			else:
				_grid_overlay.modulate = Color(1, 1, 1, 0.0)
				_grid_tween = create_tween()
				_grid_tween.tween_property(_grid_overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_rebuild_grid_cards()
	else:
		_clear_grid_cards()
		card_hovered_changed.emit("")
		if _grid_overlay != null:
			if _grid_tween != null and _grid_tween.is_valid():
				_grid_tween.kill()
			_grid_overlay.visible = false
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()
	if _grid_overlay != null:
		_grid_overlay.queue_redraw()


func set_sort_mode(key: String, reversed_flag: bool = false) -> void:
	sort_key = key
	sort_reversed = reversed_flag
	_pan_offset_x = 0.0
	_apply_current_sort()
	if _grid_expanded:
		_grid_page = 0
		_rebuild_grid_cards()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()
	if _grid_overlay != null:
		_grid_overlay.queue_redraw()


func get_sort_mode() -> String:
	return sort_key


func _on_sort_pill_clicked(clicked_key: String) -> void:
	if clicked_key == "default":
		sort_key = "default"
		sort_reversed = false
	elif sort_key == clicked_key:
		if clicked_key in ["cost", "vp", "type", "tag"]:
			sort_reversed = not sort_reversed
		else:
			sort_key = "default"
			sort_reversed = false
	else:
		sort_key = clicked_key
		# 因果力默认把高分大哥排最前（降序），费用默认从低到高（升序）
		sort_reversed = false

	if _sfx() != null:
		_sfx().play_card_hover(0.08)
	_pan_offset_x = 0.0
	_apply_current_sort()
	if _grid_expanded:
		_grid_page = 0
		_rebuild_grid_cards()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()
	if _grid_overlay != null:
		_grid_overlay.queue_redraw()


func _tag_order_index(t_key: String) -> int:
	if _db() != null:
		var idx := _db().TAG_ORDER.find(t_key)
		if idx >= 0:
			return idx
	return 99


func _type_order_index(c_type: String) -> int:
	match c_type:
		"green": return 0
		"blue": return 1
		"red": return 2
	return 3


func _apply_current_sort() -> void:
	if _entries.size() <= 1:
		return
	if sort_key == "default":
		_entries.sort_custom(func(a: CardSlotEntry, b: CardSlotEntry) -> bool:
			return a.original_seq < b.original_seq
		)
		return

	_entries.sort_custom(func(a: CardSlotEntry, b: CardSlotEntry) -> bool:
		var na := a.node
		var nb := b.node
		if na == null or nb == null:
			return a.original_seq < b.original_seq
		match sort_key:
			"playable":
				var pa := 1 if na.is_playable() else 0
				var pb := 1 if nb.is_playable() else 0
				if pa != pb:
					return pa > pb
				var ca := na.get_effective_cost()
				var cb := nb.get_effective_cost()
				if ca != cb:
					return ca < cb
				return a.original_seq < b.original_seq
			"tag":
				var ta := _tag_order_index(na.get_primary_tag())
				var tb := _tag_order_index(nb.get_primary_tag())
				if ta != tb:
					return (ta > tb) if sort_reversed else (ta < tb)
				var vpa := na.get_vp_sort_weight()
				var vpb := nb.get_vp_sort_weight()
				if vpa != vpb:
					return vpa > vpb
				return na.get_effective_cost() < nb.get_effective_cost()
			"cost":
				var ca2 := na.get_effective_cost()
				var cb2 := nb.get_effective_cost()
				if ca2 != cb2:
					return (ca2 > cb2) if sort_reversed else (ca2 < cb2)
				return a.original_seq < b.original_seq
			"type":
				var tya := _type_order_index(na.get_card_type())
				var tyb := _type_order_index(nb.get_card_type())
				if tya != tyb:
					return (tya > tyb) if sort_reversed else (tya < tyb)
				return na.get_effective_cost() < nb.get_effective_cost()
			"vp":
				var va := na.get_vp_sort_weight()
				var vb := nb.get_vp_sort_weight()
				if va != vb:
					return (va < vb) if sort_reversed else (va > vb)
				var ca3 := na.get_effective_cost()
				var cb3 := nb.get_effective_cost()
				if ca3 != cb3:
					return ca3 > cb3
				return a.original_seq < b.original_seq
		return a.original_seq < b.original_seq
	)


func set_shred_rect(global_rect: Rect2) -> void:
	_shred_rect = global_rect
	_has_shred_rect = global_rect.size.x > 1.0 and global_rect.size.y > 1.0


func clear_shred_rect() -> void:
	_shred_rect = Rect2()
	_has_shred_rect = false


func set_batch_select_mode(enabled: bool, selected_ids: Array = []) -> void:
	var mode_changed := (_batch_select_mode != enabled)
	_batch_select_mode = enabled
	_batch_selected_map.clear()
	for raw_id in selected_ids:
		_batch_selected_map[String(raw_id)] = true
	if _batch_select_mode:
		cancel_interaction()
	_sync_card_selection_flags()
	if _grid_expanded:
		if mode_changed:
			_rebuild_grid_cards()
		else:
			_sync_grid_selection_flags()
		if _grid_overlay != null:
			_grid_overlay.queue_redraw()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()


func _sync_card_selection_flags() -> void:
	for e in _entries:
		if e.node != null and is_instance_valid(e.node):
			if _batch_select_mode:
				e.node.set_selected(_batch_selected_map.has(e.card_id))
			else:
				e.node.set_selected(e.card_id != "" and e.card_id == _selected_card_id)
			e.node.set_highlighted_tag(_highlighted_tag_key)
			if _pressed_idx < 0 or _entries[_pressed_idx] != e:
				if _highlighted_tag_key != "" and not e.node.has_tag(_highlighted_tag_key):
					e.node.modulate = Color(0.72, 0.76, 0.82, 0.82)
				else:
					e.node.modulate = Color.WHITE


func _sync_grid_selection_flags() -> void:
	for gc in _grid_cards:
		if gc != null and is_instance_valid(gc):
			var cid := gc.get_card_id()
			if _batch_select_mode:
				gc.set_selected(_batch_selected_map.has(cid))
			else:
				gc.set_selected(cid != "" and cid == _selected_card_id)
			gc.set_highlighted_tag(_highlighted_tag_key)


func set_highlighted_tag(tag_key: String) -> void:
	if _highlighted_tag_key == tag_key:
		return
	_highlighted_tag_key = tag_key
	_sync_card_selection_flags()
	if _grid_expanded:
		_sync_grid_selection_flags()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()


func count_matching_tag_cards(tag_key: String) -> int:
	if tag_key == "":
		return 0
	var cnt := 0
	for e in _entries:
		if e.node != null and is_instance_valid(e.node) and e.node.has_tag(tag_key):
			cnt += 1
	return cnt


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
			slot.card_data = cdata
			slot.state_info = sinfo
			slot.original_seq = i
			slot.node.setup_card(cdata, sinfo)
		else:
			slot = _create_slot_entry(cid, cdata, sinfo, spawn_origin, i)
		next_entries.append(slot)

	for leftover_key in old_map.keys():
		var dead_slot: CardSlotEntry = old_map[leftover_key]
		if dead_slot.node != null and is_instance_valid(dead_slot.node):
			dead_slot.node.queue_free()

	_entries = next_entries
	_next_seq_counter = _entries.size()
	if sort_key != "default":
		_apply_current_sort()
	_clamp_pan_offset()
	_sync_card_selection_flags()
	if _entries.is_empty() and _grid_expanded:
		set_grid_expanded(false)
	elif _grid_expanded:
		_rebuild_grid_cards()
	if _pressed_idx >= _entries.size():
		cancel_interaction()
	_refresh_hover_from_pointer()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()
	if _grid_overlay != null and _grid_expanded:
		_grid_overlay.queue_redraw()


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
		var seq_i := 0
		for m in card_models:
			var p := _parse_model(m)
			var cid := String(p["id"])
			if old_map.has(cid):
				var kept: CardSlotEntry = old_map[cid]
				old_map.erase(cid)
				kept.card_data = p["card"]
				kept.state_info = p["state"]
				kept.original_seq = seq_i
				kept.node.setup_card(p["card"], p["state"])
				rebuilt.append(kept)
			else:
				var created := _create_dealt_slot(cid, p["card"], p["state"], deck_local, deal_seq, stagger_sec, seq_i)
				deal_seq += 1
				rebuilt.append(created)
			seq_i += 1
		for rem_id in old_map.keys():
			var rem_slot: CardSlotEntry = old_map[rem_id]
			if rem_slot.node != null and is_instance_valid(rem_slot.node):
				rem_slot.node.queue_free()
		_entries = rebuilt
		_next_seq_counter = seq_i
	else:
		var deal_seq2 := 0
		for m in card_models:
			var p := _parse_model(m)
			var cid := String(p["id"])
			var created := _create_dealt_slot(cid, p["card"], p["state"], deck_local, deal_seq2, stagger_sec, _next_seq_counter)
			_next_seq_counter += 1
			deal_seq2 += 1
			_entries.append(created)

	if sort_key != "default":
		_apply_current_sort()
	_clamp_pan_offset()
	_sync_card_selection_flags()
	if _grid_expanded:
		_rebuild_grid_cards()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()


func clear_hand() -> void:
	cancel_interaction()
	set_grid_expanded(false)
	for e in _entries:
		if e.node != null and is_instance_valid(e.node):
			e.node.queue_free()
	_entries.clear()
	_hover_idx = -1
	_pan_offset_x = 0.0
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()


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
	if _grid_expanded:
		_rebuild_grid_cards()
	_refresh_hover_from_pointer()
	queue_redraw()
	if _chrome_overlay != null:
		_chrome_overlay.queue_redraw()


func set_selected_card(card_id: String) -> void:
	_selected_card_id = card_id
	_sync_card_selection_flags()
	if _grid_expanded:
		_sync_grid_selection_flags()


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


func _create_slot_entry(cid: String, cdata: Dictionary, sinfo: Dictionary, start_local: Vector2, seq_idx: int) -> CardSlotEntry:
	var card: PhysicalCardScript = PhysicalCardScript.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.setup_card(cdata, sinfo)
	add_child(card)
	if _chrome_overlay != null:
		move_child(_chrome_overlay, get_child_count() - 1)
	if _grid_overlay != null:
		move_child(_grid_overlay, get_child_count() - 1)

	var slot := CardSlotEntry.new()
	slot.card_id = cid
	slot.node = card
	slot.card_data = cdata
	slot.state_info = sinfo
	slot.original_seq = seq_idx
	slot.cur_center = start_local
	slot.cur_rot = 0.0
	slot.cur_scale = Vector2(0.86, 0.86)
	slot.flipped_on_deal = true
	_apply_slot_transform(slot, 1)
	return slot


func _create_dealt_slot(cid: String, cdata: Dictionary, sinfo: Dictionary, deck_local: Vector2, order_idx: int, stagger_sec: float, seq_idx: int) -> CardSlotEntry:
	var slot := _create_slot_entry(cid, cdata, sinfo, deck_local, seq_idx)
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
	elif _highlighted_tag_key != "" and index >= 0 and index < _entries.size():
		var h_node := _entries[index].node
		if h_node != null and is_instance_valid(h_node) and h_node.has_tag(_highlighted_tag_key):
			target_pos.y -= 24.0
			target_rot *= 0.35
			target_scl = Vector2(1.06, 1.06)
			target_z = 42 + index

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

	_pulse_time += dt
	if _entries.size() >= 9 and _chrome_overlay != null and is_visible_in_tree():
		_chrome_overlay.queue_redraw()

	_pointer_velocity = _pointer_velocity.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	if not input_enabled:
		if _pressed_idx >= 0:
			cancel_interaction()
		if _hover_idx >= 0:
			_set_hover_index(-1)
		if _grid_expanded:
			set_grid_expanded(false)
	elif _pressed_idx < 0 and is_visible_in_tree() and not _grid_expanded:
		_refresh_hover_from_pointer()

	var total := _entries.size()
	var effective_hover := (_hover_idx if not _grid_expanded else -1) if _pressed_idx < 0 else -1
	if effective_hover < 0 and _pressed_idx < 0 and not _batch_select_mode and not _grid_expanded and not _selected_card_id.is_empty():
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
			slot.node.set_spine_occluded(false)
		else:
			var pose := compute_slot_rest_pose(i, total, effective_hover)
			target_center = pose["center"]
			target_rot = float(pose["rot"])
			target_scl = pose["scale"]
			target_z = int(pose["z_index"])
			var is_hov := (i == effective_hover)
			slot.node.set_hovered_visual(is_hov)
			slot.node.set_elevated(is_hov or (_batch_select_mode and _batch_selected_map.has(slot.card_id)))
			slot.node.set_spine_occluded(total >= 7 and i < total - 1 and not is_hov and (effective_hover < 0 or i != effective_hover - 1))
			if _highlighted_tag_key != "" and not slot.node.has_tag(_highlighted_tag_key) and not is_hov:
				slot.node.modulate = Color(0.72, 0.76, 0.82, 0.82)
			else:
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

	if _is_dragging or sort_key == "tag":
		queue_redraw()
		if _chrome_overlay != null:
			_chrome_overlay.queue_redraw()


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


# ==================== 展开平铺零重叠手牌矩阵 ====================

func _get_grid_box_local() -> Rect2:
	var g_box := Rect2(376.0, 82.0, 1168.0, 592.0) if _batch_select_mode else Rect2(376.0, 96.0, 1168.0, 956.0)
	var inv := get_global_transform().affine_inverse()
	return Rect2(inv * g_box.position, g_box.size)


func _get_filtered_grid_entries() -> Array[CardSlotEntry]:
	var out: Array[CardSlotEntry] = []
	for e in _entries:
		if e.node == null or not is_instance_valid(e.node):
			continue
		if _grid_tag_filter != "" and not e.node.has_tag(_grid_tag_filter):
			continue
		out.append(e)
	return out


func _clear_grid_cards() -> void:
	for gc in _grid_cards:
		if gc != null and is_instance_valid(gc):
			gc.queue_free()
	_grid_cards.clear()


func _rebuild_grid_cards() -> void:
	_clear_grid_cards()
	if not _grid_expanded or _grid_card_holder == null:
		return

	var list := _get_filtered_grid_entries()
	if list.is_empty():
		return

	var box := _get_grid_box_local()
	var cols := 6
	var rows := 2 if _batch_select_mode else 3
	var per_page := cols * rows
	var total_pages := maxi(1, int(ceil(float(list.size()) / float(per_page))))
	_grid_page = clampi(_grid_page, 0, total_pages - 1)
	var start_i := _grid_page * per_page
	var end_i := mini(list.size(), start_i + per_page)

	var sc := 0.82 if _batch_select_mode else 0.90
	var cw := 188.0 * sc
	var ch := 268.0 * sc
	var gx := 18.0
	var gy := 16.0 if _batch_select_mode else 18.0
	var tot_w := float(cols) * cw + float(cols - 1) * gx
	var sx := box.position.x + (box.size.x - tot_w) * 0.5
	var sy := box.position.y + 104.0

	for idx in range(start_i, end_i):
		var local_i := idx - start_i
		var entry := list[idx]
		var pc := PhysicalCardScript.new()
		_grid_card_holder.add_child(pc)
		var st_copy := entry.state_info.duplicate(false)
		st_copy["show_quote"] = false
		if _batch_select_mode:
			st_copy["selected"] = _batch_selected_map.has(entry.card_id)
		else:
			st_copy["selected"] = (entry.card_id == _selected_card_id)
		pc.setup_card(entry.card_data, st_copy)
		pc.set_highlighted_tag(_highlighted_tag_key)
		pc.pivot_offset = Vector2.ZERO
		pc.scale = Vector2(sc, sc)
		var rest_pos := Vector2(sx + float(local_i % cols) * (cw + gx), sy + float(local_i / cols) * (ch + gy))
		pc.position = rest_pos

		var cap_cid := entry.card_id
		var cap_sc := sc
		var cap_pos := rest_pos
		pc.card_pressed.connect(func(_id: String):
			var fan_gp := get_card_global_pos(cap_cid)
			if _batch_select_mode:
				card_clicked.emit(cap_cid, fan_gp)
			else:
				set_grid_expanded(false)
				card_clicked.emit(cap_cid, fan_gp)
		)
		pc.mouse_entered.connect(func():
			if not is_instance_valid(pc):
				return
			pc.z_index = 60
			card_hovered_changed.emit(cap_cid)
			var h_st := entry.state_info.duplicate(false)
			h_st["show_quote"] = true
			h_st["selected"] = _batch_selected_map.has(cap_cid) if _batch_select_mode else (cap_cid == _selected_card_id)
			pc.set_state_info(h_st)
			var zoom := minf(1.12, cap_sc * 1.18)
			var center_pt := cap_pos + Vector2(188.0, 268.0) * (cap_sc * 0.5)
			var z_sz := Vector2(188.0, 268.0) * zoom
			var tw := pc.create_tween()
			tw.tween_property(pc, "scale", Vector2(zoom, zoom), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "position", center_pt - z_sz * 0.5, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		pc.mouse_exited.connect(func():
			if not is_instance_valid(pc):
				return
			pc.z_index = 0
			card_hovered_changed.emit("")
			var u_st := entry.state_info.duplicate(false)
			u_st["show_quote"] = false
			u_st["selected"] = _batch_selected_map.has(cap_cid) if _batch_select_mode else (cap_cid == _selected_card_id)
			pc.set_state_info(u_st)
			var tw2 := pc.create_tween()
			tw2.tween_property(pc, "scale", Vector2(cap_sc, cap_sc), 0.11)
			tw2.parallel().tween_property(pc, "position", cap_pos, 0.11)
		)
		_grid_cards.append(pc)


# ==================== 指针命中与双模拖拽交互 ====================

func _event_canvas_pos(ev: InputEventMouse) -> Vector2:
	if DisplayServer.get_name() == "headless":
		return ev.global_position
	return get_global_mouse_position()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not input_enabled:
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_TAB and _entries.size() > 0:
				var foc := get_viewport().gui_get_focus_owner()
				if foc == null or not (foc is LineEdit):
					if _sfx() != null:
						_sfx().play_button()
					set_grid_expanded(not _grid_expanded)
					get_viewport().set_input_as_handled()
					return
			elif kev.keycode == KEY_ESCAPE:
				if _grid_expanded:
					if _sfx() != null:
						_sfx().play_button()
					set_grid_expanded(false)
					get_viewport().set_input_as_handled()
					return
				elif _pressed_idx >= 0:
					_abort_active_drag()
					get_viewport().set_input_as_handled()
					return
		return

	# 若展开平铺面板打开，优先处理平铺面板顶栏、筛选胶囊、滚轮翻页与外部点击收起
	if _grid_expanded:
		_handle_grid_input(event)
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gpos := _event_canvas_pos(mm)
		_pointer_velocity = mm.velocity
		_last_pointer_global = gpos

		if _pressed_idx >= 0 and _pressed_idx < _entries.size() and not _batch_select_mode:
			_handle_drag_motion(gpos)
		else:
			var local_m := get_global_transform().affine_inverse() * gpos
			var bar_hit := _hit_test_sort_bar(local_m)
			if bar_hit != _hover_bar_key:
				_hover_bar_key = bar_hit
				if _chrome_overlay != null:
					_chrome_overlay.queue_redraw()
			if bar_hit != "":
				_set_hover_index(-1)
			else:
				_refresh_hover_at_global(gpos)

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var bpos := _event_canvas_pos(mb)
		var local_b := get_global_transform().affine_inverse() * bpos

		# 超多手牌 (>12张) 支持鼠标滚轮丝滑横向平移
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _get_max_pan_x() > 1.0:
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
				if _pressed_idx < 0 and _entries.size() >= 2:
					var bar_click := _hit_test_sort_bar(local_b)
					if bar_click == "expand":
						if _sfx() != null:
							_sfx().play_button()
						set_grid_expanded(true)
						get_viewport().set_input_as_handled()
						return
					elif bar_click.begins_with("sort:"):
						_on_sort_pill_clicked(bar_click.substr(5))
						get_viewport().set_input_as_handled()
						return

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


func _hit_test_sort_bar(local_pt: Vector2) -> String:
	if _entries.size() < 2 or _is_dragging:
		return ""
	if _expand_btn_rect.size.x > 0.0 and _expand_btn_rect.has_point(local_pt):
		return "expand"
	for sk in _sort_btn_rects.keys():
		if (_sort_btn_rects[sk] as Rect2).has_point(local_pt):
			return "sort:" + String(sk)
	return ""


func _handle_grid_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var gpos := _event_canvas_pos(event as InputEventMouse)
		var lpos := get_global_transform().affine_inverse() * gpos
		var hk := ""
		if _grid_close_rect.has_point(lpos):
			hk = "close"
		elif _grid_prev_rect.size.x > 0.0 and _grid_prev_rect.has_point(lpos):
			hk = "prev"
		elif _grid_next_rect.size.x > 0.0 and _grid_next_rect.has_point(lpos):
			hk = "next"
		else:
			for sk in _grid_sort_rects.keys():
				if (_grid_sort_rects[sk] as Rect2).has_point(lpos):
					hk = "s:" + String(sk)
					break
			if hk == "":
				for tk in _grid_tag_rects.keys():
					if (_grid_tag_rects[tk] as Rect2).has_point(lpos):
						hk = "t:" + String(tk)
						break
		if hk != _grid_hover_key:
			_grid_hover_key = hk
			if _grid_overlay != null:
				_grid_overlay.queue_redraw()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		var gpos := _event_canvas_pos(mb)
		var lpos := get_global_transform().affine_inverse() * gpos
		var box := _get_grid_box_local()

		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if _sfx() != null:
				_sfx().play_button()
			set_grid_expanded(false)
			get_viewport().set_input_as_handled()
			return

		var per_page := 12 if _batch_select_mode else 18
		var filtered := _get_filtered_grid_entries()
		var max_p := maxi(0, (filtered.size() - 1) / per_page)
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and box.has_point(lpos):
			if _grid_page < max_p:
				_grid_page += 1
				_rebuild_grid_cards()
				_grid_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and box.has_point(lpos):
			if _grid_page > 0:
				_grid_page -= 1
				_rebuild_grid_cards()
				_grid_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
			return

		if mb.button_index != MOUSE_BUTTON_LEFT:
			return

		# 若在批量舍弃模式下，允许点击下方 BatchDiscardBar 按钮而不误关平铺舱
		if not box.has_point(lpos):
			if _batch_select_mode and gpos.y >= 676.0 and gpos.y <= 738.0:
				return
			if _sfx() != null:
				_sfx().play_button()
			set_grid_expanded(false)
			get_viewport().set_input_as_handled()
			return

		if _grid_close_rect.has_point(lpos):
			if _sfx() != null:
				_sfx().play_button()
			set_grid_expanded(false)
			get_viewport().set_input_as_handled()
			return
		if _grid_prev_rect.size.x > 0.0 and _grid_prev_rect.has_point(lpos) and _grid_page > 0:
			if _sfx() != null:
				_sfx().play_button()
			_grid_page -= 1
			_rebuild_grid_cards()
			_grid_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if _grid_next_rect.size.x > 0.0 and _grid_next_rect.has_point(lpos) and _grid_page < max_p:
			if _sfx() != null:
				_sfx().play_button()
			_grid_page += 1
			_rebuild_grid_cards()
			_grid_overlay.queue_redraw()
			get_viewport().set_input_as_handled()
			return

		for sk in _grid_sort_rects.keys():
			if (_grid_sort_rects[sk] as Rect2).has_point(lpos):
				_on_sort_pill_clicked(String(sk))
				get_viewport().set_input_as_handled()
				return

		for tk in _grid_tag_rects.keys():
			if (_grid_tag_rects[tk] as Rect2).has_point(lpos):
				if _sfx() != null:
					_sfx().play_chip_clink(1)
				var chosen := String(tk)
				_grid_tag_filter = "" if (chosen == "all" or _grid_tag_filter == chosen) else chosen
				_grid_page = 0
				_rebuild_grid_cards()
				_grid_overlay.queue_redraw()
				get_viewport().set_input_as_handled()
				return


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


# ==================== 扇形底座、顶部整理条与平铺矩阵绘制 ====================

func _count_playable_cards() -> int:
	var c := 0
	for e in _entries:
		if e.node != null and is_instance_valid(e.node) and e.node.is_playable():
			c += 1
	return c


func _sort_option_label(key: String, base_lbl: String) -> String:
	if sort_key != key:
		return base_lbl
	if key == "cost" or key == "tag" or key == "type":
		return base_lbl + (" ▼" if sort_reversed else " ▲")
	if key == "vp":
		return base_lbl + (" ▲" if sort_reversed else " ▼")
	return base_lbl


func _draw_sort_chrome() -> void:
	_sort_btn_rects.clear()
	_expand_btn_rect = Rect2()
	if _chrome_overlay == null or _db() == null or _db().font_bold == null:
		return
	if _entries.size() < 2 or _is_dragging or _grid_expanded:
		return

	var base_cy := maxf(92.0, size.y - 168.0)
	var bar_y := maxf(-36.0, base_cy - 172.0)
	var bar_w := minf(size.x - 32.0, 816.0)
	var bar_h := 28.0
	var bar_x := (size.x - bar_w) * 0.5
	var bar_r := Rect2(bar_x, bar_y, bar_w, bar_h)

	# 轻盈克制的磨砂骨瓷窄条，与桌面冷灰蓝底板优雅分离
	_db().draw_panel_pod(_chrome_overlay, bar_r, Color("#F4F6FA", 0.90), Color("#B8C5D6", 0.88), 14, 8, 0.14, 1)

	var play_cnt := _count_playable_cards()
	var cnt_txt := "手牌 %d · 可出 %d" % [_entries.size(), play_cnt]
	_chrome_overlay.draw_string(_db().font_bold, Vector2(bar_x + 14.0, bar_y + 18.8), cnt_txt, HORIZONTAL_ALIGNMENT_LEFT, 132.0, 11, Color("#334155"))
	_chrome_overlay.draw_line(Vector2(bar_x + 144.0, bar_y + 6.5), Vector2(bar_x + 144.0, bar_y + 21.5), Color("#CBD5E1"), 1.0)

	var opts := [
		{"k": "default", "l": "默认"},
		{"k": "playable", "l": "可出"},
		{"k": "tag", "l": "牌标"},
		{"k": "cost", "l": "费用"},
		{"k": "type", "l": "类型"},
		{"k": "vp", "l": "因果力"}
	]
	var px := bar_x + 153.0
	for opt in opts:
		var ok_k := String(opt["k"])
		var olbl := _sort_option_label(ok_k, String(opt["l"]))
		var ow := _db().font_bold.get_string_size(olbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x + 18.0
		var orect := Rect2(px, bar_y + 3.0, ow, 22.0)
		_sort_btn_rects[ok_k] = orect
		var sel := (sort_key == ok_k)
		var hov := (_hover_bar_key == ("sort:" + ok_k))
		var bg := (Color("#92400E") if ok_k == "vp" else Color("#1E293B")) if sel else (Color("#E2E8F0") if hov else Color(1.0, 1.0, 1.0, 0.68))
		var bd := (Color("#F59E0B") if ok_k == "vp" else Color("#3B82B6")) if sel else Color("#CBD5E1", 0.85)
		_db().draw_pill(_chrome_overlay, orect, bg, bd, 1, 11)
		_chrome_overlay.draw_string(_db().font_bold, Vector2(orect.position.x, orect.position.y + 15.2), olbl, HORIZONTAL_ALIGNMENT_CENTER, ow, 11, Color("#FFFFFF") if sel else Color("#334155"))
		px += ow + 5.5

	# 右侧【⊞ 展开平铺】按钮（手牌较多时柔和呼吸描边提示）
	var exp_w := 104.0
	_expand_btn_rect = Rect2(bar_r.end.x - exp_w - 5.0, bar_y + 3.0, exp_w, 22.0)
	var exp_hov := (_hover_bar_key == "expand")
	var crowded := (_entries.size() >= 9)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 3.6)
	var exp_bg := Color("#1F7A5C") if exp_hov else (Color("#1B5E52").lerp(Color("#23785E"), pulse * 0.45) if crowded else Color("#286684"))
	var exp_bd := Color("#A7F3D0") if (exp_hov or crowded) else Color("#7DD3FC", 0.75)
	_db().draw_pill(_chrome_overlay, _expand_btn_rect, exp_bg, exp_bd, 1, 11)
	_chrome_overlay.draw_string(_db().font_bold, Vector2(_expand_btn_rect.position.x, _expand_btn_rect.position.y + 15.2), "⊞ 展开平铺", HORIZONTAL_ALIGNMENT_CENTER, exp_w, 11, Color("#FFFFFF"))

	# 按【牌标】归类排序时，在每簇手牌上方仅浮现纯图形珐琅圆章（零文字堆砌）
	if sort_key == "tag" and _hover_idx < 0:
		var last_tag := ""
		for i in range(_entries.size()):
			var sl := _entries[i]
			if sl.node == null or not is_instance_valid(sl.node):
				continue
			var ptag := sl.node.get_primary_tag()
			if ptag != last_tag and ptag != "none":
				last_tag = ptag
				var mc := Vector2(sl.cur_center.x - 52.0, sl.cur_center.y - 138.0)
				if mc.x >= -12.0 and mc.x <= size.x + 12.0:
					var tc := PhysicalCardScript.high_contrast_tag_color(ptag)
					_chrome_overlay.draw_circle(mc + Vector2(0.0, 1.5), 13.0, Color(0.04, 0.07, 0.12, 0.22))
					_chrome_overlay.draw_circle(mc, 12.6, Color("#F8FAFC", 0.96))
					_chrome_overlay.draw_circle(mc, 11.2, tc)
					var tic := _db().get_tag_icon(ptag)
					if tic != null:
						_chrome_overlay.draw_texture_rect(tic, Rect2(mc.x - 11.0, mc.y - 11.0, 22.0, 22.0), false)


func _draw_grid_overlay() -> void:
	_grid_sort_rects.clear()
	_grid_tag_rects.clear()
	_grid_prev_rect = Rect2()
	_grid_next_rect = Rect2()
	if not _grid_expanded or _grid_overlay == null or _db() == null:
		return

	var box := _get_grid_box_local()
	_db().draw_panel_pod(_grid_overlay, box, Color("#F3F6FA", 0.97), Color("#3B82B6"), 18, 28, 0.48, 2)

	# 顶部深石板整理头栏
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = GameDBType.COL_SLATE_DARK
	head_sb.corner_radius_top_left = 18
	head_sb.corner_radius_top_right = 18
	head_sb.border_width_bottom = 2
	head_sb.border_color = Color("#3B82B6")
	head_sb.anti_aliasing = true
	_grid_overlay.draw_style_box(head_sb, Rect2(box.position.x, box.position.y, box.size.x, 52.0))

	var title_s := ("选择要舍弃的手牌  ·  共 %d 张" % _entries.size()) if _batch_select_mode else ("手牌平铺  ·  共 %d 张（可出 %d 张）" % [_entries.size(), _count_playable_cards()])
	_grid_overlay.draw_string(_db().font_bold, Vector2(box.position.x + 22.0, box.position.y + 33.0), title_s, HORIZONTAL_ALIGNMENT_LEFT, 320.0, 17, Color("#F8FAFC"))

	var opts := [
		{"k": "default", "l": "默认"},
		{"k": "playable", "l": "可出"},
		{"k": "tag", "l": "牌标"},
		{"k": "cost", "l": "费用"},
		{"k": "type", "l": "类型"},
		{"k": "vp", "l": "因果力"}
	]
	var sx := box.position.x + 344.0
	for opt in opts:
		var ok_k := String(opt["k"])
		var olbl := _sort_option_label(ok_k, String(opt["l"]))
		var ow := _db().font_bold.get_string_size(olbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 24.0
		var orect := Rect2(sx, box.position.y + 10.0, ow, 32.0)
		_grid_sort_rects[ok_k] = orect
		var sel := (sort_key == ok_k)
		var hov := (_grid_hover_key == ("s:" + ok_k))
		var bg := (Color("#B45309") if ok_k == "vp" else Color("#286684")) if sel else (Color("#273349") if hov else Color("#1B212E"))
		var bd := (Color("#FDE047") if ok_k == "vp" else Color("#93C5FD")) if sel else Color("#3E4A5E")
		_db().draw_pill(_grid_overlay, orect, bg, bd, 1, 10)
		_grid_overlay.draw_string(_db().font_bold, Vector2(orect.position.x, orect.position.y + 21.5), olbl, HORIZONTAL_ALIGNMENT_CENTER, ow, 13, Color("#FFFFFF") if sel else Color("#CBD5E1"))
		sx += ow + 7.0

	_grid_close_rect = Rect2(box.end.x - 118.0, box.position.y + 10.0, 98.0, 32.0)
	var chov := (_grid_hover_key == "close")
	_db().draw_pill(_grid_overlay, _grid_close_rect, Color("#BE344B") if chov else Color("#263040"), Color("#FDA4AF") if chov else Color("#60A5FA"), 1, 10)
	_grid_overlay.draw_string(_db().font_bold, Vector2(_grid_close_rect.position.x, _grid_close_rect.position.y + 21.5), "收起 Tab", HORIZONTAL_ALIGNMENT_CENTER, 98.0, 12, Color("#FFFFFF"))

	# 第二栏：纯图标 + 纯数量快筛胶囊（悬停浮现标志名称提示，零文字拥挤）
	var strip_y := box.position.y + 58.0
	var all_r := Rect2(box.position.x + 22.0, strip_y, 78.0, 30.0)
	_grid_tag_rects["all"] = all_r
	var all_sel := (_grid_tag_filter == "")
	_db().draw_pill(_grid_overlay, all_r, Color("#1E293B") if all_sel else Color("#FFFFFF"), Color("#60A5FA") if all_sel else Color("#CBD5E1"), 1, 15)
	_grid_overlay.draw_string(_db().font_bold, Vector2(all_r.position.x, all_r.position.y + 20.0), "全部 %d" % _entries.size(), HORIZONTAL_ALIGNMENT_CENTER, 78.0, 12, Color("#FFFFFF") if all_sel else GameDBType.COL_INK)

	var tx := all_r.end.x + 10.0
	var hovered_filter_tag := ""
	var hovered_filter_rect := Rect2()
	for tk in _db().TAG_ORDER:
		var cnt := count_matching_tag_cards(tk)
		if cnt <= 0:
			continue
		var cnt_s := str(cnt)
		var tw := maxf(52.0, 28.0 + _db().font_num.get_string_size(cnt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12.0)
		if tx + tw > box.end.x - 20.0:
			break
		var tr := Rect2(tx, strip_y, tw, 30.0)
		_grid_tag_rects[tk] = tr
		var tsel := (_grid_tag_filter == tk)
		var thov := (_grid_hover_key == ("t:" + tk))
		if thov:
			hovered_filter_tag = tk
			hovered_filter_rect = tr
		var tcol := PhysicalCardScript.high_contrast_tag_color(tk)
		var tbg := tcol if tsel else (tcol.lerp(Color("#FFFFFF"), 0.86) if thov else Color("#FFFFFF"))
		_db().draw_pill(_grid_overlay, tr, tbg, tcol if (tsel or thov) else Color("#CBD5E1"), 2 if tsel else 1, 15)
		var ic_c := Vector2(tx + 15.0, strip_y + 15.0)
		_grid_overlay.draw_circle(ic_c, 10.6, Color("#F8FAFC", 0.95))
		_grid_overlay.draw_circle(ic_c, 9.6, tcol)
		var tic := _db().get_tag_icon(tk)
		if tic != null:
			_grid_overlay.draw_texture_rect(tic, Rect2(ic_c.x - 9.5, ic_c.y - 9.5, 19.0, 19.0), false)
		_grid_overlay.draw_string(_db().font_num, Vector2(tx + 28.0, strip_y + 20.5), cnt_s, HORIZONTAL_ALIGNMENT_CENTER, tw - 32.0, 13, Color("#FFFFFF") if tsel else GameDBType.COL_INK)
		tx += tw + 7.0

	if hovered_filter_tag != "":
		var tip_lbl := "%s标志 · %d 张" % [_db().tag_label(hovered_filter_tag), count_matching_tag_cards(hovered_filter_tag)]
		var tip_w := _db().font_bold.get_string_size(tip_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x + 22.0
		var tip_r := Rect2(hovered_filter_rect.get_center().x - tip_w * 0.5, hovered_filter_rect.position.y - 28.0, tip_w, 24.0)
		_db().draw_pill(_grid_overlay, tip_r, Color("#12161F", 0.96), PhysicalCardScript.high_contrast_tag_color(hovered_filter_tag).lightened(0.20), 1, 8)
		_grid_overlay.draw_string(_db().font_bold, Vector2(tip_r.position.x, tip_r.position.y + 16.5), tip_lbl, HORIZONTAL_ALIGNMENT_CENTER, tip_w, 12, Color("#F8FAFC"))

	var filtered := _get_filtered_grid_entries()
	var per_page := 12 if _batch_select_mode else 18
	var total_pages := maxi(1, int(ceil(float(filtered.size()) / float(per_page))))
	if total_pages > 1:
		var ny := box.end.y - 40.0
		_grid_prev_rect = Rect2(box.get_center().x - 136.0, ny, 86.0, 30.0)
		_grid_next_rect = Rect2(box.get_center().x + 50.0, ny, 86.0, 30.0)
		_db().draw_pill(_grid_overlay, _grid_prev_rect, GameDBType.COL_SLATE_MID if _grid_page > 0 else Color("#CBD5E1"), Color(0, 0, 0, 0), 0, 8)
		_grid_overlay.draw_string(_db().font_bold, Vector2(_grid_prev_rect.position.x, _grid_prev_rect.position.y + 20.0), "◂ 上一页", HORIZONTAL_ALIGNMENT_CENTER, 86.0, 12, Color("#FFFFFF"))
		_grid_overlay.draw_string(_db().font_num, Vector2(box.get_center().x - 44.0, ny + 20.5), "%d / %d" % [_grid_page + 1, total_pages], HORIZONTAL_ALIGNMENT_CENTER, 88.0, 14, GameDBType.COL_INK)
		_db().draw_pill(_grid_overlay, _grid_next_rect, GameDBType.COL_SLATE_MID if _grid_page < total_pages - 1 else Color("#CBD5E1"), Color(0, 0, 0, 0), 0, 8)
		_grid_overlay.draw_string(_db().font_bold, Vector2(_grid_next_rect.position.x, _grid_next_rect.position.y + 20.0), "下一页 ▸", HORIZONTAL_ALIGNMENT_CENTER, 86.0, 12, Color("#FFFFFF"))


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
	if max_p > 1.0 and not _grid_expanded and _db() != null and _db().font_bold != null:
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
