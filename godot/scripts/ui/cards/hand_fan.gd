class_name HandFan
extends Control

## 《白屋 · 硬核模式》v2.2.0 无框双模式物理手牌系统
## 1. 形态 A（table_spread）：直接平铺在白瓷长桌面第二区（7 列 × N 排，1.00x 原尺寸），随手牌增多向下自然无限延伸，零黑框
## 2. 形态 B（fan）：底部无框经典弧形悬浮握牌，任意张数均保持开放弧线与邻牌推让，支持 Tab 或右上按钮随时自由切换
## 3. 原位零弹窗摸弃牌（inline_discard）：新摸牌冷青银微光标记，直接在原位手牌点选或拖入弃牌堆完成弃置

signal card_targeting_started(card_id: String, anchor_global_pos: Vector2, target_mode: String)
signal card_targeting_updated(card_id: String, pointer_global_pos: Vector2)
signal card_targeting_released(card_id: String, pointer_global_pos: Vector2)
signal card_dropped_to_play(card_id: String, drop_global_pos: Vector2)
signal card_dropped_to_discard(card_id: String)
signal card_clicked(card_id: String, card_global_pos: Vector2)
signal card_hovered_changed(card_id: String)
signal card_interaction_cancelled(card_id: String)
signal card_drag_state_changed(card_id: String, dragging: bool, pointer_global_pos: Vector2, in_play_zone: bool, in_shred_zone: bool)
signal drawer_expanded_changed(expanded: bool)
signal view_mode_changed(new_mode: String)
signal layout_height_changed(new_height: float)
signal target_filter_cleared()
signal inline_discard_confirmed(selected_ids: Array, card_positions: Dictionary)
signal inline_discard_selection_changed(selected_ids: Array)

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

const TABLETOP_LEFT_GLOBAL := 376.0
const CONTENT_PAD_X := 28.0
const CONTENT_WIDTH := 1472.0
const CORRIDOR_LEFT := 404.0
const CORRIDOR_RIGHT := 1876.0
const CORRIDOR_CENTER_X := 1140.0

const TABLE_COLS := 7
const CARD_W := 188.0
const CARD_H := 268.0
const TABLE_GAP_X := 26.0
const TABLE_GAP_Y := 22.0
const TABLE_HEADER_H := 38.0
const TABLE_CARDS_TOP := 48.0

const FAN_WIDGET_HEIGHT := 332.0
const FAN_HEADER_H := 36.0
const FAN_PLAY_LINE_GLOBAL_Y := 752.0

const SPRING_STIFFNESS := 270.0
const SPRING_DAMPING := 25.5
const CLICK_DRAG_THRESHOLD := 8.5

const ATTR_BY_TARGET := {
	"stamina": "physique",
	"physique": "physique",
	"psy": "compute",
	"compute": "compute",
	"trust": "charm",
	"charm": "charm",
	"opp": "freedom",
	"freedom": "freedom",
	"clue": "perception",
	"perception": "perception",
	"hazard": "scheme",
	"scheme": "scheme"
}

class CardSlotEntry:
	var card_id: String = ""
	var node: PhysicalCardScript = null
	var card_data: Dictionary = {}
	var state_info: Dictionary = {}
	var original_seq: int = 0
	var target_match_score: int = 0
	var cur_center: Vector2 = Vector2.ZERO
	var vel_center: Vector2 = Vector2.ZERO
	var cur_rot: float = 0.0
	var vel_rot: float = 0.0
	var cur_scale: Vector2 = Vector2.ONE
	var vel_scale: Vector2 = Vector2.ZERO
	var deal_wait: float = 0.0
	var deal_order: int = 0
	var flipped_on_deal: bool = true
	var flip_protect_timer: float = 0.0

var _entries: Array[CardSlotEntry] = []
var _visible_entry_indices: Array[int] = []
var _entry_to_vis_slot: PackedInt32Array = PackedInt32Array()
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

var hand_view_mode: String = "table_spread" # "table_spread" | "fan"
var use_external_hover_overlay: bool = true

var _hover_idx: int = -1
var _selected_card_id: String = ""
var _highlighted_tag_key: String = ""
var _target_filter: String = ""
var _target_match_count: int = 0

var _batch_select_mode: bool = false
var _batch_selected_map: Dictionary = {}

var _newly_drawn_map: Dictionary = {}
var _inline_discard_mode: bool = false
var _inline_discard_required: int = 1
var _inline_discard_source: String = ""
var _inline_discard_selected: Array[String] = []

var _modal_input_blocked: bool = false
var input_enabled: bool = true

var sort_key: String = "default"
var sort_reversed: bool = false
var _playable_only_collapsed: bool = false
var _playable_zero_flash: float = 0.0

var _pan_offset_x: float = 0.0
var _pulse_time: float = 0.0
var _amber_reminder_mode: bool = false

var _fan_scrim_layer: Control = null
var _chrome_bar: Control = null
var _cards_layer: Control = null
var _cluster_overlay: Control = null

var _bar_hit_rects: Dictionary = {}
var _hover_bar_key: String = ""

var _shred_rect: Rect2 = Rect2()
var _has_shred_rect: bool = false
var _discard_pile_rect: Rect2 = Rect2()
var _has_discard_pile_rect: bool = false

var _pressed_idx: int = -1
var _pressed_card_id: String = ""
var _press_start_global: Vector2 = Vector2.ZERO
var _last_pointer_global: Vector2 = Vector2.ZERO
var _pointer_velocity: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _is_targeting: bool = false
var _targeting_anchor_local: Vector2 = Vector2.ZERO

var _springs_at_rest: bool = false
var _hover_poll_dirty: bool = true
var _last_polled_mouse_global: Vector2 = Vector2(-99999.0, -99999.0)
var _last_polled_self_global: Vector2 = Vector2(-99999.0, -99999.0)
var _chrome_pulse_accum: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(CONTENT_WIDTH, FAN_WIDGET_HEIGHT)
	size = Vector2(CONTENT_WIDTH, FAN_WIDGET_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	clip_contents = false
	_ensure_sub_layers()


func _ready() -> void:
	set_process(true)
	set_process_input(true)
	_ensure_sub_layers()
	_recompute_container_metrics()
	_request_all_redraws()


func _ensure_sub_layers() -> void:
	if _fan_scrim_layer == null:
		_fan_scrim_layer = Control.new()
		_fan_scrim_layer.name = "FanScrimLayer"
		_fan_scrim_layer.position = Vector2.ZERO
		_fan_scrim_layer.size = size
		_fan_scrim_layer.clip_contents = false
		_fan_scrim_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fan_scrim_layer.z_index = 2
		_fan_scrim_layer.draw.connect(_draw_fan_scrim_layer)
		add_child(_fan_scrim_layer)
		move_child(_fan_scrim_layer, 0)

	if _cards_layer == null:
		_cards_layer = Control.new()
		_cards_layer.name = "HandCardsLayer"
		_cards_layer.position = Vector2.ZERO
		_cards_layer.size = size
		_cards_layer.clip_contents = false
		_cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cards_layer.z_index = 20
		add_child(_cards_layer)

	if _chrome_bar == null:
		_chrome_bar = Control.new()
		_chrome_bar.name = "HandHeaderBar"
		_chrome_bar.clip_contents = false
		_chrome_bar.mouse_filter = Control.MOUSE_FILTER_PASS
		_chrome_bar.z_index = 62
		_chrome_bar.draw.connect(_draw_chrome_bar)
		_chrome_bar.gui_input.connect(_on_chrome_bar_gui_input)
		_chrome_bar.mouse_exited.connect(_on_chrome_bar_mouse_exited)
		add_child(_chrome_bar)

	if _cluster_overlay == null:
		_cluster_overlay = Control.new()
		_cluster_overlay.name = "HandClusterOverlay"
		_cluster_overlay.position = Vector2.ZERO
		_cluster_overlay.size = size
		_cluster_overlay.clip_contents = false
		_cluster_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cluster_overlay.z_index = 66
		_cluster_overlay.draw.connect(_draw_cluster_badges)
		add_child(_cluster_overlay)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSFORM_CHANGED:
		if _fan_scrim_layer != null:
			_fan_scrim_layer.size = size
		if _cards_layer != null:
			_cards_layer.size = size
		if _cluster_overlay != null:
			_cluster_overlay.size = size
		_sync_header_rect()
		_request_all_redraws()
	elif what == NOTIFICATION_MOUSE_EXIT:
		if _pressed_idx < 0:
			_set_hover_index(-1)


func _is_input_active() -> bool:
	return input_enabled and not _modal_input_blocked


func _request_all_redraws() -> void:
	_springs_at_rest = false
	_hover_poll_dirty = true
	queue_redraw()
	if _fan_scrim_layer != null:
		_fan_scrim_layer.queue_redraw()
	if _chrome_bar != null:
		_chrome_bar.queue_redraw()
	if _cluster_overlay != null:
		_cluster_overlay.queue_redraw()


# ==================== 双形态切换（桌面物理平铺 ⇄ 底部无框扇形） ====================

func is_table_spread_mode() -> bool:
	return hand_view_mode == "table_spread"


func reset_all_card_cost_rollers() -> void:
	for entry in _entries:
		if entry != null and entry.node != null and is_instance_valid(entry.node):
			entry.node.reset_cost_roller()


func get_hand_view_mode() -> String:
	return hand_view_mode


func set_hand_view_mode(mode_str: String, emit_sig: bool = true) -> void:
	var norm := "fan" if mode_str == "fan" else "table_spread"
	if hand_view_mode == norm:
		_recompute_container_metrics()
		return
	hand_view_mode = norm
	_pan_offset_x = 0.0
	if not _is_dragging:
		cancel_interaction()
	_set_hover_index(-1)
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()
	if emit_sig:
		view_mode_changed.emit(hand_view_mode)
		drawer_expanded_changed.emit(hand_view_mode == "table_spread")


func toggle_hand_view_mode() -> void:
	set_hand_view_mode("fan" if hand_view_mode == "table_spread" else "table_spread", true)


func set_use_external_hover_overlay(enabled: bool) -> void:
	use_external_hover_overlay = enabled
	for e in _entries:
		if e.node != null and is_instance_valid(e.node) and ("use_external_hover_overlay" in e.node):
			e.node.set("use_external_hover_overlay", enabled)


# 兼容旧接口名称
func is_drawer_expanded() -> bool:
	return hand_view_mode == "table_spread"

func set_drawer_expanded(v: bool) -> void:
	set_hand_view_mode("table_spread" if v else "fan", true)

func is_grid_expanded() -> bool:
	return hand_view_mode == "table_spread"

func set_grid_expanded(expanded: bool) -> void:
	set_hand_view_mode("table_spread" if expanded else "fan", true)

func close_grid_view() -> void:
	pass

func set_manual_multirow(_v: bool) -> void:
	pass

func is_manual_multirow() -> bool:
	return hand_view_mode == "table_spread"

func get_scroll_row() -> int:
	return 0

func set_scroll_row(_row: int, _animate: bool = true) -> void:
	pass

func get_total_rows() -> int:
	var vis_cnt := _visible_entry_indices.size()
	if vis_cnt <= 0:
		return 0
	if is_table_spread_mode():
		return maxi(1, int(ceil(float(vis_cnt) / float(TABLE_COLS))))
	return 1


func _recompute_container_metrics() -> void:
	var prev_h := size.y
	if is_table_spread_mode():
		var vis_cnt := _visible_entry_indices.size()
		var target_h := 42.0
		if vis_cnt > 0:
			var rows := maxi(1, int(ceil(float(vis_cnt) / float(TABLE_COLS))))
			target_h = TABLE_CARDS_TOP + float(rows) * CARD_H + float(maxi(0, rows - 1)) * TABLE_GAP_Y + 16.0
		custom_minimum_size = Vector2(CONTENT_WIDTH, target_h)
		size = Vector2(CONTENT_WIDTH, target_h)
	else:
		custom_minimum_size = Vector2(1528.0, FAN_WIDGET_HEIGHT)
		size = Vector2(1528.0, FAN_WIDGET_HEIGHT)

	_sync_header_rect()
	if absf(size.y - prev_h) > 0.5:
		layout_height_changed.emit(size.y)


func _sync_header_rect() -> void:
	if _chrome_bar == null:
		return
	var active_in := _is_input_active()
	var show_bar := not _is_dragging
	if is_table_spread_mode():
		_chrome_bar.position = Vector2(0.0, 0.0)
		_chrome_bar.size = Vector2(size.x, 38.0)
	else:
		_chrome_bar.position = Vector2(0.0, size.y - 38.0)
		_chrome_bar.size = Vector2(size.x, 36.0)
	_chrome_bar.visible = show_bar
	_chrome_bar.mouse_filter = Control.MOUSE_FILTER_PASS if (show_bar and active_in) else Control.MOUSE_FILTER_IGNORE
	_rebuild_bar_hit_rects()


func get_sort_bar_global_rect() -> Rect2:
	if _chrome_bar != null:
		return Rect2(_local_to_global_pt(_chrome_bar.position), _chrome_bar.size)
	return Rect2(CORRIDOR_LEFT, global_position.y, CONTENT_WIDTH, TABLE_HEADER_H)


func get_viewport_global_rect() -> Rect2:
	return Rect2(global_position, size)


func _global_to_local_pt(gpt: Vector2) -> Vector2:
	if is_inside_tree():
		return get_global_transform().affine_inverse() * gpt
	return gpt - position


func _local_to_global_pt(lpt: Vector2) -> Vector2:
	if is_inside_tree():
		return get_global_transform() * lpt
	return position + lpt


# ==================== 原位零弹窗摸弃牌与新摸牌微光接口 ====================

func set_newly_drawn_cards(card_ids: Array) -> void:
	_newly_drawn_map.clear()
	for raw_id in card_ids:
		var cid := String(raw_id)
		if not cid.is_empty():
			_newly_drawn_map[cid] = true
	_sync_card_selection_flags()
	_request_all_redraws()


func clear_newly_drawn_cards() -> void:
	if _newly_drawn_map.is_empty():
		return
	_newly_drawn_map.clear()
	_sync_card_selection_flags()
	_request_all_redraws()


func is_newly_drawn(card_id: String) -> bool:
	return _newly_drawn_map.has(card_id)


func begin_inline_discard_prompt(required_count: int, source_label: String = "", newly_drawn_ids: Array = []) -> void:
	_inline_discard_mode = true
	_inline_discard_required = maxi(1, required_count)
	_inline_discard_source = source_label.strip_edges()
	_inline_discard_selected.clear()
	if not newly_drawn_ids.is_empty():
		for raw_id in newly_drawn_ids:
			var cid := String(raw_id)
			if not cid.is_empty():
				_newly_drawn_map[cid] = true
	if _playable_only_collapsed:
		_playable_only_collapsed = false
		if sort_key == "playable":
			sort_key = "default"
		_rebuild_visible_entries()
	cancel_interaction()
	_sync_card_selection_flags()
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


func end_inline_discard_prompt() -> void:
	if not _inline_discard_mode and _inline_discard_selected.is_empty():
		return
	_inline_discard_mode = false
	_inline_discard_required = 1
	_inline_discard_source = ""
	_inline_discard_selected.clear()
	_sync_card_selection_flags()
	_sync_header_rect()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


func is_inline_discard_active() -> bool:
	return _inline_discard_mode


func get_inline_discard_selected_ids() -> Array[String]:
	return _inline_discard_selected.duplicate()


func confirm_inline_discard_if_ready() -> bool:
	if not _inline_discard_mode:
		return false
	var need := mini(_inline_discard_required, _entries.size())
	if _inline_discard_selected.size() != need:
		return false
	var chosen := _inline_discard_selected.duplicate()
	var pos_map: Dictionary = {}
	for cid in chosen:
		pos_map[cid] = get_card_global_pos(cid)
		_newly_drawn_map.erase(cid)
	inline_discard_confirmed.emit(chosen, pos_map)
	return true


func _handle_inline_discard_card_click(cid: String) -> void:
	if cid.is_empty():
		return
	var need := mini(_inline_discard_required, _entries.size())
	if need <= 1:
		if _inline_discard_selected.size() == 1 and _inline_discard_selected[0] == cid:
			if _sfx() != null:
				_sfx().play_stamp()
			confirm_inline_discard_if_ready()
			return
		_inline_discard_selected.clear()
		_inline_discard_selected.append(cid)
		if _sfx() != null:
			_sfx().play_card_hover(0.06)
	else:
		if _inline_discard_selected.has(cid):
			_inline_discard_selected.erase(cid)
			if _sfx() != null:
				_sfx().play_card_hover(-0.04)
		else:
			if _inline_discard_selected.size() >= need:
				_inline_discard_selected.pop_front()
			_inline_discard_selected.append(cid)
			if _sfx() != null:
				_sfx().play_card_hover(0.06)
	_sync_card_selection_flags()
	_rebuild_bar_hit_rects()
	_request_all_redraws()
	inline_discard_selection_changed.emit(_inline_discard_selected.duplicate())


# ==================== 批量舍弃、遮挡锁与寻源筛选接口 ====================

func set_modal_input_blocked(blocked: bool) -> void:
	if _modal_input_blocked == blocked:
		return
	_modal_input_blocked = blocked
	if _modal_input_blocked:
		cancel_interaction()
		_set_hover_index(-1)
		_hover_bar_key = ""
	_sync_header_rect()
	_request_all_redraws()


func is_modal_input_blocked() -> bool:
	return _modal_input_blocked


func set_batch_discard_mode(active: bool) -> void:
	if _batch_select_mode == active:
		return
	_batch_select_mode = active
	if not active:
		_batch_selected_map.clear()
	else:
		cancel_interaction()
	_rebuild_visible_entries()
	_sync_card_selection_flags()
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


func set_batch_select_mode(enabled: bool, selected_ids: Array = []) -> void:
	_batch_select_mode = enabled
	_batch_selected_map.clear()
	for raw_id in selected_ids:
		_batch_selected_map[String(raw_id)] = true
	if _batch_select_mode:
		cancel_interaction()
	_rebuild_visible_entries()
	_sync_card_selection_flags()
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


func set_shred_rect(global_rect: Rect2) -> void:
	_shred_rect = global_rect
	_has_shred_rect = global_rect.size.x > 1.0 and global_rect.size.y > 1.0


func clear_shred_rect() -> void:
	_shred_rect = Rect2()
	_has_shred_rect = false


func set_discard_pile_rect(global_rect: Rect2) -> void:
	_discard_pile_rect = global_rect
	_has_discard_pile_rect = global_rect.size.x > 1.0 and global_rect.size.y > 1.0


func clear_discard_pile_rect() -> void:
	_discard_pile_rect = Rect2()
	_has_discard_pile_rect = false


func set_target_filter(target_key: String) -> int:
	var clean_key := target_key.strip_edges()
	_target_filter = clean_key
	if _target_filter != "" and _playable_only_collapsed:
		_playable_only_collapsed = false
		if sort_key == "playable":
			sort_key = "default"
	_refresh_target_scores()
	_apply_current_sort()
	_rebuild_visible_entries()
	_sync_card_selection_flags()
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()
	return _target_match_count


func get_target_filter() -> String:
	return _target_filter


func _clear_target_filter_from_ui() -> void:
	if _target_filter == "":
		return
	set_target_filter("")
	target_filter_cleared.emit()


func _refresh_target_scores() -> void:
	_target_match_count = 0
	for e in _entries:
		var sc := _score_entry_for_target(e, _target_filter)
		e.target_match_score = sc
		if sc > 0:
			_target_match_count += 1


func _score_entry_for_target(entry: CardSlotEntry, tk: String) -> int:
	if tk == "" or entry == null or entry.card_data.is_empty():
		return 0
	var cdef: Dictionary = entry.card_data
	if tk == "route":
		if GameDBType.card_grants_target(cdef, "route"):
			return 2
		if GameDBType.card_grants_target(cdef, "clue"):
			return 1
		return 0
	if not GameDBType.card_grants_target(cdef, tk):
		return 0
	if tk.begins_with("tag:"):
		var raw_tag := tk.substr(4)
		if entry.node != null and is_instance_valid(entry.node) and entry.node.get_primary_tag() == raw_tag:
			return 2
		return 1
	if ATTR_BY_TARGET.has(tk):
		var attr_k := String(ATTR_BY_TARGET[tk])
		var imm: Dictionary = cdef.get("immediateEffect", cdef.get("effect", {}))
		var attrs: Dictionary = imm.get("attributes", {})
		var pas: Dictionary = cdef.get("passive", {})
		var act: Dictionary = cdef.get("blueAction", {})
		if int(attrs.get(attr_k, 0)) > 0 or not pas.is_empty() or not act.is_empty():
			return 2
		return 1
	var imm_d: Dictionary = cdef.get("immediateEffect", cdef.get("effect", {}))
	if GameDBType._effect_grants_target(imm_d, tk):
		return 2
	var act_d: Dictionary = cdef.get("blueAction", {})
	if GameDBType._effect_grants_target(act_d, tk):
		return 2
	return 1


func set_sort_mode(key: String, reversed_flag: bool = false) -> void:
	if key == "playable":
		var p_cnt := _count_playable_cards()
		if p_cnt <= 0:
			_playable_zero_flash = 0.65
			_playable_only_collapsed = false
			if sort_key == "playable":
				sort_key = "default"
			_rebuild_visible_entries()
			_recompute_container_metrics()
			_request_all_redraws()
			return
		sort_key = "playable"
		sort_reversed = false
		_playable_only_collapsed = true
	else:
		sort_key = key
		sort_reversed = reversed_flag
		_playable_only_collapsed = false

	_pan_offset_x = 0.0
	_apply_current_sort()
	_rebuild_visible_entries()
	_sync_card_selection_flags()
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


func get_sort_mode() -> String:
	return sort_key


func _on_sort_pill_clicked(clicked_key: String) -> void:
	if clicked_key == "playable":
		if _playable_only_collapsed and sort_key == "playable":
			if _sfx() != null:
				_sfx().play_card_hover(0.06)
			set_sort_mode("default", false)
			return
		var p_cnt := _count_playable_cards()
		if p_cnt <= 0:
			_playable_zero_flash = 0.65
			if _sfx() != null:
				_sfx().play_error()
			_request_all_redraws()
			return
		if _sfx() != null:
			_sfx().play_card_hover(0.08)
		set_sort_mode("playable", false)
		return

	if clicked_key == "default":
		sort_key = "default"
		sort_reversed = false
		_playable_only_collapsed = false
	elif sort_key == clicked_key:
		if clicked_key in ["cost", "vp", "type", "tag"]:
			sort_reversed = not sort_reversed
		else:
			sort_key = "default"
			sort_reversed = false
			_playable_only_collapsed = false
	else:
		sort_key = clicked_key
		sort_reversed = false
		_playable_only_collapsed = false

	if _sfx() != null:
		_sfx().play_card_hover(0.08)
	_pan_offset_x = 0.0
	_apply_current_sort()
	_rebuild_visible_entries()
	_sync_card_selection_flags()
	_recompute_container_metrics()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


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


func _compare_entries_by_sort_key(a: CardSlotEntry, b: CardSlotEntry) -> bool:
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
			var ct_a := na.get_effective_cost()
			var ct_b := nb.get_effective_cost()
			if ct_a != ct_b:
				return ct_a < ct_b
			return a.original_seq < b.original_seq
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
			var ct2_a := na.get_effective_cost()
			var ct2_b := nb.get_effective_cost()
			if ct2_a != ct2_b:
				return ct2_a < ct2_b
			return a.original_seq < b.original_seq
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


func _apply_current_sort() -> void:
	if _entries.size() <= 1:
		return
	_entries.sort_custom(func(a: CardSlotEntry, b: CardSlotEntry) -> bool:
		if _target_filter != "":
			if a.target_match_score != b.target_match_score:
				return a.target_match_score > b.target_match_score
			if a.target_match_score > 0 and a.node != null and b.node != null:
				var pa := 1 if a.node.is_playable() else 0
				var pb := 1 if b.node.is_playable() else 0
				if pa != pb:
					return pa > pb
		if sort_key == "default":
			return a.original_seq < b.original_seq
		return _compare_entries_by_sort_key(a, b)
	)


func _rebuild_visible_entries() -> void:
	_visible_entry_indices.clear()
	_entry_to_vis_slot.resize(_entries.size())
	var collapse_unplayable := _playable_only_collapsed and not _batch_select_mode and not _inline_discard_mode and _target_filter == ""
	if collapse_unplayable and _count_playable_cards() <= 0:
		collapse_unplayable = false
		_playable_only_collapsed = false
		if sort_key == "playable":
			sort_key = "default"

	for i in range(_entries.size()):
		var e := _entries[i]
		var keep := true
		if collapse_unplayable and e.node != null and is_instance_valid(e.node):
			keep = e.node.is_playable()
		if keep:
			_entry_to_vis_slot[i] = _visible_entry_indices.size()
			_visible_entry_indices.append(i)
			if e.node != null and is_instance_valid(e.node):
				e.node.visible = true
		else:
			_entry_to_vis_slot[i] = -1
			if e.node != null and is_instance_valid(e.node):
				e.node.visible = false
				e.node.set_hovered_visual(false)
			if _hover_idx == i:
				_set_hover_index(-1)


func _sync_card_selection_flags() -> void:
	var t_col := _db().target_color(_target_filter) if (_target_filter != "" and _db() != null) else Color.WHITE
	for i in range(_entries.size()):
		var e := _entries[i]
		if e.node == null or not is_instance_valid(e.node):
			continue
		if _inline_discard_mode:
			var sel_in := _inline_discard_selected.has(e.card_id)
			e.node.set_selected(sel_in)
			if e.node.has_method("set_discard_mark"):
				e.node.call("set_discard_mark", sel_in, "effect")
		elif _batch_select_mode:
			var sel_b := _batch_selected_map.has(e.card_id)
			e.node.set_selected(sel_b)
			if e.node.has_method("set_discard_mark"):
				e.node.call("set_discard_mark", sel_b, "shred")
		else:
			if e.node.has_method("set_discard_mark"):
				e.node.call("set_discard_mark", false, "effect")
			e.node.set_selected(e.card_id != "" and e.card_id == _selected_card_id)

		if e.node.has_method("set_newly_drawn"):
			e.node.call("set_newly_drawn", _newly_drawn_map.has(e.card_id))
		if "use_external_hover_overlay" in e.node:
			e.node.set("use_external_hover_overlay", use_external_hover_overlay)

		var eff_tag := _highlighted_tag_key
		if eff_tag == "" and _target_filter.begins_with("tag:"):
			eff_tag = _target_filter.substr(4)
		e.node.set_highlighted_tag(eff_tag)

		var is_t_match := (_target_filter != "" and e.target_match_score > 0)
		if e.node.has_method("set_filter_highlight"):
			e.node.call("set_filter_highlight", is_t_match, t_col)

		if _pressed_idx != i:
			if _target_filter != "":
				e.node.modulate = Color.WHITE if is_t_match else Color(0.78, 0.82, 0.88, 0.44)
			elif _highlighted_tag_key != "" and not e.node.has_tag(_highlighted_tag_key):
				e.node.modulate = Color(0.78, 0.82, 0.88, 0.44)
			else:
				e.node.modulate = Color.WHITE


func set_highlighted_tag(tag_key: String) -> void:
	if _highlighted_tag_key == tag_key:
		return
	_highlighted_tag_key = tag_key
	_sync_card_selection_flags()
	_request_all_redraws()


func count_matching_tag_cards(tag_key: String) -> int:
	if tag_key == "":
		return 0
	var cnt := 0
	for e in _entries:
		if e.node != null and is_instance_valid(e.node) and e.node.has_tag(tag_key):
			cnt += 1
	return cnt


# ==================== 手牌同步、发牌与诊断接口 ====================

func set_hand(card_models: Array) -> void:
	var old_map: Dictionary = {}
	for entry in _entries:
		if entry.card_id != "" and not old_map.has(entry.card_id):
			old_map[entry.card_id] = entry

	var next_entries: Array[CardSlotEntry] = []
	var new_slots: Array[CardSlotEntry] = []
	var default_spawn := Vector2(CONTENT_WIDTH * 0.5, 156.0)

	for i in range(card_models.size()):
		var parsed := _parse_model(card_models[i])
		var cid := String(parsed["id"])
		var cdata: Dictionary = parsed["card"]
		var sinfo: Dictionary = parsed["state"]
		if _inline_discard_mode or _batch_select_mode:
			sinfo = sinfo.duplicate(false)
			sinfo["playable"] = true

		var slot: CardSlotEntry
		if old_map.has(cid):
			slot = old_map[cid]
			old_map.erase(cid)
			slot.card_data = cdata
			slot.state_info = sinfo
			slot.original_seq = i
			slot.node.set_state_info(sinfo)
		else:
			slot = _create_slot_entry(cid, cdata, sinfo, default_spawn, i)
			new_slots.append(slot)
		next_entries.append(slot)

	for leftover_key in old_map.keys():
		_newly_drawn_map.erase(String(leftover_key))
		var dead_slot: CardSlotEntry = old_map[leftover_key]
		if dead_slot.node != null and is_instance_valid(dead_slot.node):
			dead_slot.node.queue_free()

	_entries = next_entries
	_next_seq_counter = _entries.size()

	var valid_sel: Array[String] = []
	for sel_cid in _inline_discard_selected:
		for e_chk in _entries:
			if e_chk.card_id == sel_cid:
				valid_sel.append(sel_cid)
				break
	_inline_discard_selected = valid_sel

	_refresh_target_scores()
	if sort_key != "default" or _target_filter != "":
		_apply_current_sort()
	_rebuild_visible_entries()
	_recompute_container_metrics()
	_sync_card_selection_flags()

	if _pressed_idx >= _entries.size() or (_pressed_idx >= 0 and _entries[_pressed_idx].card_id != _pressed_card_id):
		cancel_interaction()

	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	elif not new_slots.is_empty():
		_place_new_slots_at_rest(new_slots)

	_refresh_hover_from_pointer()
	_request_all_redraws()


func deal_cards_from(deck_global_pos: Vector2, card_models: Array, stagger_sec: float = 0.07) -> void:
	if card_models.is_empty():
		return
	var deck_local := _global_to_local_pt(deck_global_pos)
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
			_newly_drawn_map.erase(String(rem_id))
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
			var created2 := _create_dealt_slot(cid, p["card"], p["state"], deck_local, deal_seq2, stagger_sec, _next_seq_counter)
			_next_seq_counter += 1
			deal_seq2 += 1
			_entries.append(created2)

	_refresh_target_scores()
	if sort_key != "default" or _target_filter != "":
		_apply_current_sort()
	_rebuild_visible_entries()
	_recompute_container_metrics()
	_sync_card_selection_flags()
	if DisplayServer.get_name() == "headless":
		_snap_all_slots_to_rest()
	_request_all_redraws()


func clear_hand() -> void:
	cancel_interaction()
	_newly_drawn_map.clear()
	_inline_discard_mode = false
	_inline_discard_selected.clear()
	for e in _entries:
		if e.node != null and is_instance_valid(e.node):
			e.node.queue_free()
	_entries.clear()
	_visible_entry_indices.clear()
	_entry_to_vis_slot.clear()
	_hover_idx = -1
	_pan_offset_x = 0.0
	_recompute_container_metrics()
	_request_all_redraws()


func remove_card(card_id: String) -> void:
	_newly_drawn_map.erase(card_id)
	_inline_discard_selected.erase(card_id)
	for i in range(_entries.size()):
		if _entries[i].card_id == card_id:
			if _pressed_idx == i:
				cancel_interaction()
			elif _pressed_idx > i:
				_pressed_idx -= 1
			if _hover_idx == i:
				_hover_idx = -1
			elif _hover_idx > i:
				_hover_idx -= 1
			var victim := _entries[i]
			_entries.remove_at(i)
			if victim.node != null and is_instance_valid(victim.node):
				victim.node.queue_free()
			break
	_refresh_target_scores()
	_rebuild_visible_entries()
	_recompute_container_metrics()
	_refresh_hover_from_pointer()
	_request_all_redraws()


func set_selected_card(card_id: String) -> void:
	_selected_card_id = card_id
	_sync_card_selection_flags()
	_request_all_redraws()


func cancel_interaction() -> void:
	if _pressed_idx >= 0 and _pressed_idx < _entries.size():
		var e := _entries[_pressed_idx]
		if e.node != null and is_instance_valid(e.node):
			e.node.set_elevated(false)
			if e.node.has_method("set_elevation_amount"):
				e.node.call("set_elevation_amount", 0.22 if is_table_spread_mode() else 0.62)
	_pressed_idx = -1
	_pressed_card_id = ""
	_is_dragging = false
	_is_targeting = false
	_pointer_velocity = Vector2.ZERO
	_sync_card_selection_flags()
	_sync_header_rect()
	_request_all_redraws()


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
			return _local_to_global_pt(e.cur_center)
	return Vector2(CORRIDOR_CENTER_X, 904.0)


func get_card_global_rect(card_id: String) -> Rect2:
	for e in _entries:
		if e.card_id == card_id and e.node != null and is_instance_valid(e.node):
			return e.node.get_global_rect_transformed()
	var c := get_card_global_pos(card_id)
	return Rect2(c - Vector2(CARD_W * 0.5, CARD_H * 0.5), Vector2(CARD_W, CARD_H))


func set_amber_reminder_mode(active: bool) -> void:
	if _amber_reminder_mode == active:
		return
	_amber_reminder_mode = active
	queue_redraw()
	if _fan_scrim_layer != null:
		_fan_scrim_layer.queue_redraw()


func is_amber_reminder_mode() -> bool:
	return _amber_reminder_mode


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


func set_simulated_hover_index(idx: int) -> void:
	_set_hover_index(idx)


func get_visible_card_global_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for vis_i in range(_visible_entry_indices.size()):
		var entry_i := _visible_entry_indices[vis_i]
		if entry_i < 0 or entry_i >= _entries.size():
			continue
		var slot := _entries[entry_i]
		if slot.node == null or not is_instance_valid(slot.node) or not slot.node.visible:
			continue
		out.append(_compute_slot_global_aabb(slot))
	return out


func _compute_slot_global_aabb(slot: CardSlotEntry) -> Rect2:
	var g_center := _local_to_global_pt(slot.cur_center)
	var sz := slot.node.size if (slot.node != null and is_instance_valid(slot.node)) else Vector2(CARD_W, CARD_H)
	var sc := slot.cur_scale
	var rot := slot.cur_rot
	var ca := absf(cos(rot))
	var sa := absf(sin(rot))
	var hw := (sz.x * absf(sc.x) * 0.5) * ca + (sz.y * absf(sc.y) * 0.5) * sa
	var hh := (sz.x * absf(sc.x) * 0.5) * sa + (sz.y * absf(sc.y) * 0.5) * ca
	return Rect2(g_center - Vector2(hw, hh), Vector2(hw * 2.0, hh * 2.0))


func _compute_pose_global_aabb(pose: Dictionary, sz: Vector2 = Vector2(CARD_W, CARD_H)) -> Rect2:
	var g_center := _local_to_global_pt(pose.get("center", Vector2.ZERO) as Vector2)
	var sc: Vector2 = pose.get("scale", Vector2.ONE)
	var rot := float(pose.get("rot", 0.0))
	var ca := absf(cos(rot))
	var sa := absf(sin(rot))
	var hw := (sz.x * absf(sc.x) * 0.5) * ca + (sz.y * absf(sc.y) * 0.5) * sa
	var hh := (sz.x * absf(sc.x) * 0.5) * sa + (sz.y * absf(sc.y) * 0.5) * ca
	return Rect2(g_center - Vector2(hw, hh), Vector2(hw * 2.0, hh * 2.0))


func get_card_spotlight_global_rect(card_id: String) -> Rect2:
	var total_vis := _visible_entry_indices.size()
	for vis_i in range(total_vis):
		var entry_i := _visible_entry_indices[vis_i]
		if entry_i < 0 or entry_i >= _entries.size():
			continue
		var slot := _entries[entry_i]
		if slot.card_id == card_id:
			if is_table_spread_mode():
				var pose := _compute_table_spread_pose(vis_i, -1, slot)
				var g_center := _local_to_global_pt(pose["center"] as Vector2)
				var base_r := Rect2(g_center - Vector2(CARD_W * 0.5, CARD_H * 0.5), Vector2(CARD_W, CARD_H))
				if card_id == _selected_card_id:
					return base_r.grow_individual(6.0, 16.0, 6.0, 6.0)
				return base_r.grow(6.0)
			return _compute_slot_global_aabb(slot).grow_individual(3.0, 5.0, 3.0, 5.0)
	return Rect2(Vector2(CORRIDOR_CENTER_X - CARD_W * 0.5, 760.0), Vector2(CARD_W, CARD_H))


# ==================== 内部构造与状态解析 ====================

func _parse_model(raw_item: Variant) -> Dictionary:
	var db := _db()
	if typeof(raw_item) == TYPE_STRING:
		var sid := String(raw_item)
		var cdict: Dictionary = db.cards_by_id.get(sid, {"id": sid, "name": sid, "type": "green", "cost": 0, "tags": []}) if db != null else {"id": sid, "name": sid, "type": "green", "cost": 0, "tags": []}
		return {"id": sid, "card": cdict, "state": {}}
	if typeof(raw_item) == TYPE_DICTIONARY:
		var d: Dictionary = raw_item
		if d.has("card") and typeof(d["card"]) == TYPE_DICTIONARY:
			var inner_c: Dictionary = d["card"]
			var inner_s: Dictionary = d.get("state", d.get("state_info", {}))
			return {"id": String(inner_c.get("id", "")), "card": inner_c, "state": inner_s}
		if d.has("card") and typeof(d["card"]) == TYPE_STRING:
			var cid_s := String(d["card"])
			var db_c: Dictionary = db.cards_by_id.get(cid_s, {"id": cid_s}) if db != null else {"id": cid_s}
			var inner_s2: Dictionary = d.get("state", d.get("state_info", {}))
			return {"id": cid_s, "card": db_c, "state": inner_s2}
		var cid := String(d.get("id", ""))
		var base_c: Dictionary = d
		if not d.has("name") and cid != "" and db != null and db.cards_by_id.has(cid):
			base_c = db.cards_by_id[cid]
		var state_d: Dictionary = {}
		for sk in ["playable", "disabled", "req_met", "effective_cost", "pay_plan", "reason", "tokens", "blue_ready", "blue_used", "selected", "show_quote", "action_label", "target_mode", "player_context"]:
			if d.has(sk):
				state_d[sk] = d[sk]
		return {"id": cid, "card": base_c, "state": state_d}
	return {"id": "", "card": {}, "state": {}}


func _create_slot_entry(cid: String, cdata: Dictionary, sinfo: Dictionary, start_local: Vector2, seq_idx: int) -> CardSlotEntry:
	var card: PhysicalCardScript = PhysicalCardScript.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if "use_external_hover_overlay" in card:
		card.set("use_external_hover_overlay", use_external_hover_overlay)
	card.setup_card(cdata, sinfo)
	if card.has_method("set_elevation_amount"):
		card.call("set_elevation_amount", 0.22 if is_table_spread_mode() else 0.62)
	var parent_target: Control = _cards_layer if _cards_layer != null else self
	parent_target.add_child(card)

	var slot := CardSlotEntry.new()
	slot.card_id = cid
	slot.node = card
	slot.card_data = cdata
	slot.state_info = sinfo
	slot.original_seq = seq_idx
	slot.cur_center = start_local
	slot.cur_rot = 0.0
	slot.cur_scale = Vector2.ONE
	slot.flipped_on_deal = true
	_apply_slot_transform(slot, 1)
	return slot


func _create_dealt_slot(cid: String, cdata: Dictionary, sinfo: Dictionary, deck_local: Vector2, order_idx: int, stagger_sec: float, seq_idx: int) -> CardSlotEntry:
	var slot := _create_slot_entry(cid, cdata, sinfo, deck_local, seq_idx)
	slot.cur_scale = Vector2(0.62, 0.62)
	slot.cur_rot = -0.16
	slot.deal_order = order_idx
	slot.deal_wait = float(order_idx) * stagger_sec
	slot.flipped_on_deal = false
	slot.node.set_face_down(true)
	if slot.deal_wait <= 0.0001:
		slot.flipped_on_deal = true
		slot.flip_protect_timer = 0.32
		slot.node.flip_reveal(0.0)
		if _sfx() != null:
			_sfx().play_card_draw(order_idx)
	_apply_slot_transform(slot, 30 + order_idx)
	return slot


# ==================== 双形态几何求解（桌面 7 列无框平铺 + 开放宽幅扇形） ====================

func _compute_table_spread_pose(vis_idx: int, hover_vis: int, entry: CardSlotEntry) -> Dictionary:
	var col := vis_idx % TABLE_COLS
	var row := vis_idx / TABLE_COLS
	var cx := float(col) * (CARD_W + TABLE_GAP_X) + CARD_W * 0.5
	var cy := TABLE_CARDS_TOP + float(row) * (CARD_H + TABLE_GAP_Y) + CARD_H * 0.5
	var scl := Vector2.ONE
	var rot := 0.0
	var z_val := vis_idx + 2

	var is_sel_discard := _inline_discard_mode and _inline_discard_selected.has(entry.card_id)
	var is_sel_batch := _batch_select_mode and _batch_selected_map.has(entry.card_id)
	if is_sel_discard or is_sel_batch:
		cy -= 14.0
		scl = Vector2(1.03, 1.03)
		z_val = 42 + col
	elif _newly_drawn_map.has(entry.card_id):
		cy -= 4.0

	if vis_idx == hover_vis:
		cy -= 10.0
		scl = Vector2(1.06, 1.06)
		z_val = 78

	return {
		"center": Vector2(cx, cy),
		"rot": rot,
		"scale": scl,
		"z_index": z_val
	}


func _compute_fan_pose(vis_idx: int, total_vis: int, hover_vis: int, entry: CardSlotEntry) -> Dictionary:
	var base_cy := 156.0
	var fan_cx := size.x * 0.5 + _pan_offset_x
	var u := 0.0
	var angle_deg := 0.0
	var lx := fan_cx
	var ly := base_cy

	if total_vis >= 2:
		u = (float(vis_idx) / float(total_vis - 1)) * 2.0 - 1.0
		var max_half_deg := minf(10.5, float(total_vis - 1) * (1.05 if total_vis <= 8 else 0.72))
		angle_deg = u * max_half_deg

		var step_x := 64.0
		if total_vis <= 8:
			var step_table: Array[float] = [0.0, 0.0, 186.0, 182.0, 178.0, 174.0, 168.0, 162.0, 156.0]
			step_x = step_table[total_vis]
		elif total_vis <= 20:
			step_x = clampf((CONTENT_WIDTH - 220.0) / float(total_vis - 1), 62.0, 152.0)
		else:
			step_x = 58.0
		var span := step_x * float(total_vis - 1)
		lx = fan_cx - span * 0.5 + step_x * float(vis_idx)
		ly = base_cy + (u * u) * minf(10.0, 2.0 + float(total_vis) * 0.65)

	var scl := Vector2.ONE
	var rot := deg_to_rad(angle_deg)
	var z_val := vis_idx + 2

	var is_sel_discard := _inline_discard_mode and _inline_discard_selected.has(entry.card_id)
	var is_sel_batch := _batch_select_mode and _batch_selected_map.has(entry.card_id)
	if is_sel_discard or is_sel_batch:
		ly -= 22.0
		rot = 0.0
		scl = Vector2(1.04, 1.04)
		z_val = 40 + vis_idx
	elif _newly_drawn_map.has(entry.card_id):
		ly -= 8.0
	elif _target_filter != "" and entry.target_match_score > 0:
		ly -= 12.0
		rot *= 0.35
		scl = Vector2(1.03, 1.03)
		z_val = 26 + vis_idx
	elif _highlighted_tag_key != "" and entry.node != null and entry.node.has_tag(_highlighted_tag_key):
		ly -= 12.0
		rot *= 0.35
		scl = Vector2(1.03, 1.03)
		z_val = 26 + vis_idx

	if hover_vis >= 0 and hover_vis < total_vis:
		var dist := absi(vis_idx - hover_vis)
		if vis_idx == hover_vis:
			ly = 102.0
			rot = 0.0
			scl = Vector2(1.18, 1.18)
			z_val = 80
		else:
			var push := 56.0 if dist == 1 else (34.0 if dist == 2 else 20.0)
			lx += (-push if vis_idx < hover_vis else push)

	var hw := CARD_W * scl.x * 0.5
	lx = clampf(lx, CONTENT_PAD_X + hw, size.x - CONTENT_PAD_X - hw)
	return {
		"center": Vector2(lx, ly),
		"rot": rot,
		"scale": scl,
		"z_index": z_val
	}


func compute_slot_rest_pose(index: int, total: int, hover_index: int) -> Dictionary:
	var dummy := _entries[index] if (index >= 0 and index < _entries.size()) else CardSlotEntry.new()
	if is_table_spread_mode():
		return _compute_table_spread_pose(index, hover_index, dummy)
	return _compute_fan_pose(index, total, hover_index, dummy)


func _place_new_slots_at_rest(new_slots: Array[CardSlotEntry]) -> void:
	var new_map: Dictionary = {}
	for ns in new_slots:
		new_map[ns] = true
	var in_spread := is_table_spread_mode()
	var total_vis := _visible_entry_indices.size()
	for vis_i in range(total_vis):
		var entry_i := _visible_entry_indices[vis_i]
		var slot := _entries[entry_i]
		if not new_map.has(slot):
			continue
		var pose := _compute_table_spread_pose(vis_i, -1, slot) if in_spread else _compute_fan_pose(vis_i, total_vis, -1, slot)
		slot.cur_center = pose["center"]
		slot.vel_center = Vector2.ZERO
		slot.cur_rot = float(pose["rot"])
		slot.vel_rot = 0.0
		slot.cur_scale = pose["scale"]
		slot.vel_scale = Vector2.ZERO
		_apply_slot_transform(slot, int(pose["z_index"]))


func _snap_all_slots_to_rest() -> void:
	_recompute_container_metrics()
	var in_spread := is_table_spread_mode()
	var total_vis := _visible_entry_indices.size()
	var hover_vis := -1
	if _hover_idx >= 0 and _hover_idx < _entry_to_vis_slot.size():
		hover_vis = _entry_to_vis_slot[_hover_idx]
	for vis_i in range(total_vis):
		var entry_i := _visible_entry_indices[vis_i]
		var slot := _entries[entry_i]
		if slot.node == null or not is_instance_valid(slot.node):
			continue
		var pose := _compute_table_spread_pose(vis_i, hover_vis, slot) if in_spread else _compute_fan_pose(vis_i, total_vis, hover_vis, slot)
		slot.cur_center = pose["center"]
		slot.vel_center = Vector2.ZERO
		slot.cur_rot = float(pose["rot"])
		slot.vel_rot = 0.0
		slot.cur_scale = pose["scale"]
		slot.vel_scale = Vector2.ZERO
		slot.node.visible = true
		_apply_slot_transform(slot, int(pose["z_index"]))


# ==================== 逐帧物理推进 ====================

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt := minf(delta, 0.05)
	if dt <= 0.0:
		return

	_pulse_time += dt
	if _playable_zero_flash > 0.0:
		_playable_zero_flash = maxf(0.0, _playable_zero_flash - dt)
		if _chrome_bar != null:
			_chrome_bar.queue_redraw()

	if _pointer_velocity.length_squared() > 0.001:
		_pointer_velocity = _pointer_velocity.lerp(Vector2.ZERO, minf(1.0, dt * 14.0))
	else:
		_pointer_velocity = Vector2.ZERO

	var active_in := _is_input_active()
	if not active_in:
		if _pressed_idx >= 0:
			cancel_interaction()
		if _hover_idx >= 0:
			_set_hover_index(-1)
	elif _pressed_idx < 0:
		if DisplayServer.get_name() != "headless" and is_inside_tree():
			var cur_m := get_global_mouse_position()
			var cur_self_g := global_position
			if _hover_poll_dirty or cur_m.distance_squared_to(_last_polled_mouse_global) > 0.25 or cur_self_g.distance_squared_to(_last_polled_self_global) > 0.25:
				_hover_poll_dirty = false
				_last_polled_mouse_global = cur_m
				_last_polled_self_global = cur_self_g
				_refresh_hover_from_pointer()

	if _target_filter != "" or _inline_discard_mode:
		_chrome_pulse_accum += dt
		if _chrome_pulse_accum >= 0.042:
			_chrome_pulse_accum = fmod(_chrome_pulse_accum, 0.042)
			if _chrome_bar != null:
				_chrome_bar.queue_redraw()

	if _pressed_idx >= 0 or _is_dragging:
		_springs_at_rest = false

	if _springs_at_rest:
		if _hover_idx >= 0 and _hover_idx < _entries.size() and DisplayServer.get_name() != "headless" and is_inside_tree():
			var h_node := _entries[_hover_idx].node
			if h_node != null and is_instance_valid(h_node) and h_node.visible:
				if h_node.has_method("set_pointer_uv"):
					var card_lp0 := h_node.get_local_mouse_position()
					var csz0 := h_node.size
					var uv0 := Vector2(clampf(card_lp0.x / maxf(1.0, csz0.x), 0.0, 1.0), clampf(card_lp0.y / maxf(1.0, csz0.y), 0.0, 1.0))
					h_node.call("set_pointer_uv", uv0)
		return

	var in_spread := is_table_spread_mode()
	var total_vis := _visible_entry_indices.size()
	var effective_hover_entry := _hover_idx if _pressed_idx < 0 else -1
	if effective_hover_entry < 0 and _pressed_idx < 0 and not _batch_select_mode and not _inline_discard_mode and not in_spread and not _selected_card_id.is_empty():
		for vi in range(total_vis):
			var ei := _visible_entry_indices[vi]
			if _entries[ei].card_id == _selected_card_id:
				effective_hover_entry = ei
				break

	var hover_vis := -1
	if effective_hover_entry >= 0 and effective_hover_entry < _entry_to_vis_slot.size():
		hover_vis = _entry_to_vis_slot[effective_hover_entry]

	var any_moving := false

	for vis_i in range(total_vis):
		var entry_i := _visible_entry_indices[vis_i]
		var slot := _entries[entry_i]
		if slot.node == null or not is_instance_valid(slot.node):
			continue

		if slot.flip_protect_timer > 0.0:
			slot.flip_protect_timer = maxf(0.0, slot.flip_protect_timer - dt)
			any_moving = true

		if not slot.flipped_on_deal:
			any_moving = true
			slot.deal_wait -= delta
			if slot.deal_wait <= 0.0:
				slot.flipped_on_deal = true
				slot.flip_protect_timer = 0.32
				slot.node.flip_reveal(0.0)
				if _sfx() != null:
					_sfx().play_card_draw(slot.deal_order)
			else:
				slot.node.visible = true
				_apply_slot_transform(slot, 30 + vis_i)
				continue

		var target_center: Vector2
		var target_rot: float
		var target_scl: Vector2
		var target_z: int

		if entry_i == _pressed_idx and _is_dragging and not _batch_select_mode:
			any_moving = true
			var local_mouse := get_local_mouse_position()
			var global_mouse := get_global_mouse_position()
			if _is_targeting:
				target_center = _targeting_anchor_local
				target_rot = 0.0
				target_scl = Vector2(1.10, 1.10)
				target_z = 88
				slot.node.modulate = Color.WHITE
			else:
				target_center = local_mouse
				target_rot = clampf(_pointer_velocity.x * 0.00032, -0.20, 0.20)
				var over_drop := (_has_shred_rect and _shred_rect.has_point(global_mouse)) or (_inline_discard_mode and _has_discard_pile_rect and _discard_pile_rect.has_point(global_mouse))
				if over_drop:
					target_scl = Vector2(0.92, 0.92)
					slot.node.modulate = Color(0.92, 0.98, 1.0, 0.96) if _inline_discard_mode else Color(1.0, 0.88, 0.90, 0.96)
				else:
					target_scl = Vector2(1.12, 1.12)
					slot.node.modulate = Color.WHITE
				target_z = 92
			slot.node.set_elevated(true)
			slot.node.elevation = 1.0
			slot.node.set_hovered_visual(false)
			slot.node.set_spine_occluded(false)
		else:
			var pose := _compute_table_spread_pose(vis_i, hover_vis, slot) if in_spread else _compute_fan_pose(vis_i, total_vis, hover_vis, slot)
			target_center = pose["center"]
			target_rot = float(pose["rot"])
			target_scl = pose["scale"]
			target_z = int(pose["z_index"])

			var is_hov := (vis_i == hover_vis)
			var is_sel_any := (_inline_discard_mode and _inline_discard_selected.has(slot.card_id)) or (_batch_select_mode and _batch_selected_map.has(slot.card_id))
			slot.node.set_hovered_visual(is_hov)
			slot.node.set_elevated(is_hov or is_sel_any)
			var rest_elev := 0.22 if in_spread else 0.62
			var hov_elev := 0.92 if in_spread else 1.0
			var sel_elev := 0.58 if in_spread else 0.78
			slot.node.elevation = hov_elev if is_hov else (sel_elev if is_sel_any else rest_elev)
			slot.node.set_spine_occluded(false)

			if _target_filter != "":
				slot.node.modulate = Color.WHITE if slot.target_match_score > 0 else Color(0.78, 0.82, 0.88, 0.44)
			elif _highlighted_tag_key != "" and not slot.node.has_tag(_highlighted_tag_key) and not is_hov:
				slot.node.modulate = Color(0.78, 0.82, 0.88, 0.44)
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

		var pos_settled := slot.cur_center.distance_squared_to(target_center) < 0.02 and slot.vel_center.length_squared() < 0.12
		var rot_settled := absf(wrapf(target_rot - slot.cur_rot, -PI, PI)) < 0.0008 and absf(slot.vel_rot) < 0.004
		var scl_settled := slot.cur_scale.distance_squared_to(target_scl) < 0.000016 and slot.vel_scale.length_squared() < 0.0001
		if pos_settled and rot_settled and scl_settled:
			slot.cur_center = target_center
			slot.vel_center = Vector2.ZERO
			slot.cur_rot = target_rot
			slot.vel_rot = 0.0
			slot.cur_scale = target_scl
			slot.vel_scale = Vector2.ZERO
		else:
			any_moving = true

		slot.node.visible = true
		_apply_slot_transform(slot, target_z)

	if _is_dragging:
		queue_redraw()
	if not in_spread and sort_key == "tag" and any_moving and _cluster_overlay != null:
		_cluster_overlay.queue_redraw()
	if not any_moving and _pressed_idx < 0 and not _is_dragging:
		_springs_at_rest = true
		_hover_poll_dirty = true


func _apply_slot_transform(slot: CardSlotEntry, z_val: int) -> void:
	var c := slot.node
	if c == null or not is_instance_valid(c):
		return
	c.pivot_offset = c.size * 0.5
	c.position = slot.cur_center - c.size * 0.5
	c.rotation = slot.cur_rot
	if c.is_face_down() or (slot.flip_protect_timer > 0.0 and c.scale.x < 0.82):
		c.scale = Vector2(c.scale.x, slot.cur_scale.y)
	else:
		c.scale = slot.cur_scale
	c.z_index = z_val


# ==================== 顶层遮挡检测与输入事件 ====================

func _event_canvas_pos(ev: InputEventMouse) -> Vector2:
	if DisplayServer.get_name() == "headless":
		return ev.global_position
	return get_global_mouse_position()


func _is_point_occluded_by_higher_control(gpos: Vector2) -> bool:
	if not is_inside_tree():
		return false
	var my_eff_z := _compute_effective_z(self)
	var root_vp := get_viewport()
	if root_vp == null:
		return false
	for top_ch in root_vp.get_children():
		if top_ch is Control:
			if _check_control_tree_occludes(top_ch as Control, gpos, my_eff_z):
				return true
	return false


func _compute_effective_z(ctrl: Control) -> int:
	var total := 0
	var cur: Node = ctrl
	while cur != null and cur is CanvasItem:
		var ci := cur as CanvasItem
		total += ci.z_index
		if not ci.z_as_relative:
			break
		cur = cur.get_parent()
	return total


func _check_control_tree_occludes(ctrl: Control, gpos: Vector2, my_z: int) -> bool:
	if not ctrl.visible or ctrl == self or is_ancestor_of(ctrl):
		return false
	if ctrl.is_ancestor_of(self):
		for sub_a in ctrl.get_children():
			if sub_a is Control and _check_control_tree_occludes(sub_a as Control, gpos, my_z):
				return true
		return false
	var eff_z := _compute_effective_z(ctrl)
	if eff_z > my_z and ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
		if ctrl.get_global_rect().has_point(gpos):
			return true
	for sub in ctrl.get_children():
		if sub is Control:
			if _check_control_tree_occludes(sub as Control, gpos, my_z):
				return true
	return false


func _on_chrome_bar_mouse_exited() -> void:
	if _hover_bar_key != "":
		_hover_bar_key = ""
		if _chrome_bar != null:
			_chrome_bar.queue_redraw()


func _on_chrome_bar_gui_input(event: InputEvent) -> void:
	if not _is_input_active() or _chrome_bar == null:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hk := _hit_test_bar_local(mm.position)
		_chrome_bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hk != "" else Control.CURSOR_ARROW
		if hk != _hover_bar_key:
			_hover_bar_key = hk
			_chrome_bar.queue_redraw()
		if hk != "":
			_set_hover_index(-1)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var hk := _hit_test_bar_local(mb.position)
			if hk != "":
				_activate_bar_action(hk)
				_chrome_bar.accept_event()


func _hit_test_bar_local(bar_pt: Vector2) -> String:
	for k in _bar_hit_rects.keys():
		if (_bar_hit_rects[k] as Rect2).has_point(bar_pt):
			return String(k)
	return ""


func _activate_bar_action(hk: String) -> void:
	if hk == "toggle_mode":
		if _sfx() != null:
			_sfx().play_button()
		toggle_hand_view_mode()
	elif hk == "confirm_inline_discard":
		if confirm_inline_discard_if_ready():
			if _sfx() != null:
				_sfx().play_stamp()
		else:
			if _sfx() != null:
				_sfx().play_error()
	elif hk == "clear_target":
		if _sfx() != null:
			_sfx().play_button()
		_clear_target_filter_from_ui()
	elif hk.begins_with("sort:"):
		_on_sort_pill_clicked(hk.substr(5))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _is_input_active():
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			var foc := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
			if foc != null and foc is LineEdit:
				return
			if kev.keycode == KEY_TAB:
				if _sfx() != null:
					_sfx().play_button()
				toggle_hand_view_mode()
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				return
			elif (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER) and _inline_discard_mode:
				if confirm_inline_discard_if_ready():
					if _sfx() != null:
						_sfx().play_stamp()
					if is_inside_tree():
						get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_ESCAPE:
				if _pressed_idx >= 0:
					_abort_active_drag()
					if is_inside_tree():
						get_viewport().set_input_as_handled()
					return
				if _target_filter != "":
					if _sfx() != null:
						_sfx().play_button()
					_clear_target_filter_from_ui()
					if is_inside_tree():
						get_viewport().set_input_as_handled()
					return
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gpos := _event_canvas_pos(mm)
		_pointer_velocity = mm.velocity
		_last_pointer_global = gpos

		if _pressed_idx >= 0 and _pressed_idx < _entries.size():
			if not _batch_select_mode:
				_handle_drag_motion(gpos)
			return

		if _is_point_occluded_by_higher_control(gpos):
			_set_hover_index(-1)
			return

		if _chrome_bar != null and _chrome_bar.visible:
			var bar_g := get_sort_bar_global_rect()
			if bar_g.has_point(gpos) and _hit_test_bar_local(gpos - bar_g.position) != "":
				_set_hover_index(-1)
				return

		_refresh_hover_at_global(gpos)
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var bpos := _event_canvas_pos(mb)

		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT and _pressed_idx >= 0:
				_finish_release(bpos)
				if is_inside_tree():
					get_viewport().set_input_as_handled()
			return

		if mb.button_index == MOUSE_BUTTON_RIGHT and _pressed_idx >= 0:
			_abort_active_drag()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			return

		if _is_point_occluded_by_higher_control(bpos):
			return

		# 悬浮扇形且牌数较多时，允许滚轮在扇形上左右平移浏览，桌面平铺模式绝不拦截滚轮，交由外层长桌面自由滚动
		if not is_table_spread_mode() and _visible_entry_indices.size() > 16 and get_global_rect().has_point(bpos):
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT:
				var max_pan := maxf(0.0, float(_visible_entry_indices.size() - 16) * 32.0)
				_pan_offset_x = clampf(_pan_offset_x + 72.0, -max_pan, max_pan)
				_springs_at_rest = false
				_hover_poll_dirty = true
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
				var max_pan2 := maxf(0.0, float(_visible_entry_indices.size() - 16) * 32.0)
				_pan_offset_x = clampf(_pan_offset_x - 72.0, -max_pan2, max_pan2)
				_springs_at_rest = false
				_hover_poll_dirty = true
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				return

		if mb.button_index != MOUSE_BUTTON_LEFT:
			return

		var bar_g := get_sort_bar_global_rect()
		if _chrome_bar != null and _chrome_bar.visible and bar_g.has_point(bpos):
			var bar_local := bpos - bar_g.position
			var hk := _hit_test_bar_local(bar_local)
			if hk != "":
				if DisplayServer.get_name() == "headless":
					_activate_bar_action(hk)
					if is_inside_tree():
						get_viewport().set_input_as_handled()
				return

		var hit := _hit_test_card(bpos)
		if hit >= 0:
			_begin_press(hit, bpos)
			if is_inside_tree():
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


func _is_drag_in_play_zone(gpos: Vector2) -> bool:
	if _inline_discard_mode:
		return false
	if is_table_spread_mode():
		var local_pos := _global_to_local_pt(gpos)
		if (_press_start_global.y - gpos.y) >= 92.0 and gpos.x >= TABLETOP_LEFT_GLOBAL:
			return true
		if local_pos.y < -12.0 and gpos.x >= TABLETOP_LEFT_GLOBAL:
			return true
		return false
	return gpos.y < FAN_PLAY_LINE_GLOBAL_Y and gpos.x >= TABLETOP_LEFT_GLOBAL


func _handle_drag_motion(gpos: Vector2) -> void:
	if _pressed_idx < 0 or _pressed_idx >= _entries.size():
		return
	if not _is_dragging and gpos.distance_to(_press_start_global) > CLICK_DRAG_THRESHOLD:
		_is_dragging = true
		_sync_header_rect()
	if not _is_dragging:
		return

	var slot := _entries[_pressed_idx]
	if _inline_discard_mode:
		var in_disc_pile := _has_discard_pile_rect and _discard_pile_rect.grow(10.0).has_point(gpos)
		card_drag_state_changed.emit(slot.card_id, true, gpos, false, in_disc_pile)
		return

	var t_mode := slot.node.get_target_mode()
	var in_shred := _has_shred_rect and _shred_rect.has_point(gpos)
	var in_play := (not in_shred) and _is_drag_in_play_zone(gpos)
	card_drag_state_changed.emit(slot.card_id, true, gpos, in_play, in_shred)

	if t_mode != "none":
		if not _is_targeting and in_play and not in_shred:
			_is_targeting = true
			var anchor_gx := clampf(_local_to_global_pt(slot.cur_center).x, CORRIDOR_LEFT + 110.0, CORRIDOR_RIGHT - 110.0)
			var anchor_global := Vector2(anchor_gx, 720.0)
			_targeting_anchor_local = _global_to_local_pt(anchor_global)
			card_targeting_started.emit(slot.card_id, anchor_global, t_mode)
			card_targeting_updated.emit(slot.card_id, gpos)
		elif _is_targeting:
			card_targeting_updated.emit(slot.card_id, gpos)


func _finish_release(gpos: Vector2) -> void:
	var idx := _pressed_idx
	var cid := _pressed_card_id
	var was_dragging := _is_dragging
	var was_targeting := _is_targeting
	var in_play_release := _is_drag_in_play_zone(gpos)

	var card_center_global := gpos
	if idx >= 0 and idx < _entries.size():
		card_center_global = _local_to_global_pt(_entries[idx].cur_center)

	cancel_interaction()
	card_drag_state_changed.emit(cid, false, gpos, false, false)

	if cid == "":
		return

	if _inline_discard_mode:
		if was_dragging and ((_has_discard_pile_rect and _discard_pile_rect.grow(14.0).has_point(gpos)) or (_has_shred_rect and _shred_rect.grow(10.0).has_point(gpos))):
			var need := mini(_inline_discard_required, _entries.size())
			if need <= 1:
				_inline_discard_selected.clear()
				_inline_discard_selected.append(cid)
				if _sfx() != null:
					_sfx().play_stamp()
				confirm_inline_discard_if_ready()
				return
			elif not _inline_discard_selected.has(cid):
				if _inline_discard_selected.size() >= need:
					_inline_discard_selected.pop_front()
				_inline_discard_selected.append(cid)
				_sync_card_selection_flags()
				_rebuild_bar_hit_rects()
				_request_all_redraws()
				inline_discard_selection_changed.emit(_inline_discard_selected.duplicate())
				if _inline_discard_selected.size() == need:
					if _sfx() != null:
						_sfx().play_stamp()
					confirm_inline_discard_if_ready()
				return
		if not was_dragging:
			_handle_inline_discard_card_click(cid)
		return

	if _batch_select_mode or not was_dragging:
		card_clicked.emit(cid, card_center_global)
		return

	if was_targeting:
		card_targeting_released.emit(cid, gpos)
		return

	if _has_shred_rect and _shred_rect.has_point(gpos):
		card_dropped_to_discard.emit(cid)
		return

	if in_play_release:
		card_dropped_to_play.emit(cid, gpos)


func _refresh_hover_from_pointer() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var gpos := get_global_mouse_position()
	if _is_point_occluded_by_higher_control(gpos):
		_set_hover_index(-1)
		return
	if _chrome_bar != null and _chrome_bar.visible:
		var bar_g := get_sort_bar_global_rect()
		if bar_g.has_point(gpos) and _hit_test_bar_local(gpos - bar_g.position) != "":
			_set_hover_index(-1)
			return
	_refresh_hover_at_global(gpos)


func _refresh_hover_at_global(gpos: Vector2) -> void:
	if gpos.x < TABLETOP_LEFT_GLOBAL or gpos.y < 68.0:
		_set_hover_index(-1)
		return
	var hit := _hit_test_card(gpos)
	_set_hover_index(hit)


func _set_hover_index(new_idx: int) -> void:
	if _hover_idx == new_idx:
		return
	_hover_idx = new_idx
	_springs_at_rest = false
	if _cluster_overlay != null and sort_key == "tag":
		_cluster_overlay.queue_redraw()
	if _hover_idx >= 0 and _hover_idx < _entries.size():
		if _sfx() != null:
			_sfx().play_card_hover(randf_range(-0.035, 0.035))
		card_hovered_changed.emit(_entries[_hover_idx].card_id)
	else:
		card_hovered_changed.emit("")


func _hit_test_card(gpos: Vector2) -> int:
	if _visible_entry_indices.is_empty():
		return -1
	if gpos.x < TABLETOP_LEFT_GLOBAL or gpos.y < 68.0:
		return -1

	if _hover_idx >= 0 and _hover_idx < _entries.size() and _entry_to_vis_slot[_hover_idx] >= 0:
		var hov_vis := _entry_to_vis_slot[_hover_idx]
		var total_vis := _visible_entry_indices.size()
		var right_neighbor_hit := false
		if not is_table_spread_mode():
			for r_vis in range(hov_vis + 1, total_vis):
				var r_entry := _visible_entry_indices[r_vis]
				var r_node := _entries[r_entry].node
				if r_node != null and is_instance_valid(r_node) and r_node.visible:
					var r_lp := r_node.get_global_transform().affine_inverse() * gpos
					if Rect2(Vector2.ZERO, r_node.size).has_point(r_lp):
						right_neighbor_hit = true
						break
		if not right_neighbor_hit:
			var h_slot := _entries[_hover_idx]
			var h_node := h_slot.node
			if h_node != null and is_instance_valid(h_node) and h_node.visible:
				var h_local := h_node.get_global_transform().affine_inverse() * gpos
				if Rect2(Vector2(-5.0, -5.0), h_node.size + Vector2(10.0, 10.0)).has_point(h_local):
					return _hover_idx
				if not is_table_spread_mode():
					var rest_pose := _compute_fan_pose(hov_vis, total_vis, -1, h_slot)
					var rest_center: Vector2 = rest_pose.get("center", h_slot.cur_center)
					var rest_rot := float(rest_pose.get("rot", 0.0))
					var rest_scl: Vector2 = rest_pose.get("scale", Vector2.ONE)
					var fan_lp := _global_to_local_pt(gpos)
					var rel := (fan_lp - rest_center).rotated(-rest_rot)
					var unscaled := Vector2(rel.x / maxf(0.01, rest_scl.x), rel.y / maxf(0.01, rest_scl.y))
					var c_sz := h_node.size
					if Rect2(-c_sz * 0.5 - Vector2(4.0, 4.0), c_sz + Vector2(8.0, 8.0)).has_point(unscaled):
						return _hover_idx

	var best_idx := -1
	var best_z := -9999
	for vis_i in range(_visible_entry_indices.size()):
		var entry_i := _visible_entry_indices[vis_i]
		var c := _entries[entry_i].node
		if c == null or not is_instance_valid(c) or not c.visible:
			continue
		var lp := c.get_global_transform().affine_inverse() * gpos
		if Rect2(Vector2.ZERO, c.size).has_point(lp):
			if c.z_index >= best_z:
				best_z = c.z_index
				best_idx = entry_i
	return best_idx


# ==================== 无框白瓷整理题头与原位弃牌条绘制 ====================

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


func _get_target_icon(tk: String) -> Texture2D:
	var db := _db()
	if db == null or tk == "":
		return null
	if tk.begins_with("tag:"):
		return db.get_tag_icon(tk.substr(4))
	match tk:
		"physique": return db.get_res_icon("stamina")
		"compute": return db.get_res_icon("psy")
		"charm": return db.get_res_icon("trust")
		"freedom": return db.get_res_icon("opp")
		"perception": return db.get_res_icon("clue")
		"scheme": return db.get_res_icon("hazard")
		"bond_spend": return db.get_res_icon("bond")
		"draw", "card": return db.get_res_icon("card")
	return db.get_res_icon(tk)


func _rebuild_bar_hit_rects() -> void:
	_bar_hit_rects.clear()
	if _chrome_bar == null or _is_dragging:
		return
	var db := _db()
	var fnt: Font = db.font_bold if db != null else null
	var bw := _chrome_bar.size.x
	var bh := _chrome_bar.size.y
	var in_spread := is_table_spread_mode()
	var pill_h := 28.0 if in_spread else 30.0
	var pill_y := 4.0 if in_spread else (bh - 30.0) * 0.5

	var mode_w := 78.0
	var mode_x := (bw - mode_w) if in_spread else (bw - 16.0 - mode_w)
	_bar_hit_rects["toggle_mode"] = Rect2(mode_x, pill_y, mode_w, pill_h)

	if _inline_discard_mode:
		var disc_x := (bw - 320.0) * 0.5
		_bar_hit_rects["confirm_inline_discard"] = Rect2(disc_x + 320.0 - 70.0, 5.0, 66.0, 26.0)
		return

	if _batch_select_mode:
		return

	var cursor_x := 108.0 if in_spread else 82.0
	var item_fsize := 12 if in_spread else 11
	var item_h := 26.0 if in_spread else 24.0
	var item_y := 5.0 if in_spread else (pill_y + 3.0)
	var item_gap := 5.0 if in_spread else 3.0

	if _target_filter != "":
		var t_lbl := db.target_label(_target_filter) if db != null else _target_filter
		var cap_txt := "%s · %d ✕" % [t_lbl, _target_match_count]
		var t_ic := _get_target_icon(_target_filter)
		var ic_pad := 20.0 if t_ic != null else 0.0
		var txt_w := fnt.get_string_size(cap_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, item_fsize).x if fnt != null else float(cap_txt.length()) * 10.5
		var cap_w := ic_pad + txt_w + 18.0
		_bar_hit_rects["clear_target"] = Rect2(cursor_x, item_y, cap_w, item_h)
		cursor_x += cap_w + item_gap

	if _entries.size() >= 1:
		var playable_cnt := _count_playable_cards()
		var opts := [
			{"k": "default", "l": "默认"},
			{"k": "playable", "l": "可出 %d" % playable_cnt},
			{"k": "tag", "l": "牌标"},
			{"k": "cost", "l": "费用"},
			{"k": "type", "l": "类型"},
			{"k": "vp", "l": "因果力"}
		]
		for opt in opts:
			var ok_k := String(opt["k"])
			var is_play_pill := (ok_k == "playable")
			var olbl := String(opt["l"]) if is_play_pill else _sort_option_label(ok_k, String(opt["l"]))
			var dot_pad := (12.0 if in_spread else 10.0) if is_play_pill else 0.0
			var h_pad := 15.0 if in_spread else 11.0
			var tw := fnt.get_string_size(olbl, HORIZONTAL_ALIGNMENT_LEFT, -1, item_fsize).x if fnt != null else float(olbl.length()) * float(item_fsize)
			var ow := dot_pad + tw + h_pad
			_bar_hit_rects["sort:" + ok_k] = Rect2(cursor_x, item_y, ow, item_h)
			cursor_x += ow + item_gap


func _draw_chrome_bar() -> void:
	_rebuild_bar_hit_rects()
	var db := _db()
	if _chrome_bar == null or db == null or db.font_bold == null or _is_dragging:
		return
	var bw := _chrome_bar.size.x
	var bh := _chrome_bar.size.y
	var fnt := db.font_bold
	var in_spread := is_table_spread_mode()
	var breath := 0.5 + 0.5 * sin(_pulse_time * 4.8)

	if in_spread:
		_chrome_bar.draw_line(Vector2(0.0, bh - 2.5), Vector2(bw, bh - 2.5), Color("#94A3B8", 0.48), 1.0)
		_chrome_bar.draw_line(Vector2(0.0, bh - 1.2), Vector2(bw, bh - 1.2), Color("#FFFFFF", 0.76), 1.0)
		var acc_col := Color("#0891B2") if _inline_discard_mode else Color("#286684")
		_chrome_bar.draw_line(Vector2(0.0, bh - 2.5), Vector2(102.0, bh - 2.5), Color(acc_col.r, acc_col.g, acc_col.b, 0.88), 1.5)

		var badge_r := Rect2(0.0, 4.0, 100.0, 28.0)
		db.draw_pill(_chrome_bar, badge_r, Color("#152432", 0.94), Color("#386786"), 1, 8)
		var bar_stripe := Color("#22D3EE") if _inline_discard_mode else Color("#38BDF8")
		db.draw_pill(_chrome_bar, Rect2(4.0, 9.0, 3.5, 18.0), bar_stripe, Color(0, 0, 0, 0), 0, 2)
		_chrome_bar.draw_string(fnt, Vector2(13.0, 23.0), "手牌 · %d" % _entries.size(), HORIZONTAL_ALIGNMENT_LEFT, 82.0, 13, Color("#F1F5F9"))
	else:
		var pill_y := (bh - 30.0) * 0.5
		var dock_right := 88.0
		if not _inline_discard_mode and not _batch_select_mode:
			for rk in _bar_hit_rects.keys():
				var rk_s := String(rk)
				if rk_s == "clear_target" or rk_s.begins_with("sort:"):
					var rr: Rect2 = _bar_hit_rects[rk]
					dock_right = maxf(dock_right, rr.end.x + 6.0)
		var dock_r := Rect2(16.0, pill_y, dock_right - 16.0, 30.0)
		db.draw_pill(_chrome_bar, dock_r, Color("#141923", 0.92), Color("#475569"), 1, 15)
		_chrome_bar.draw_string(fnt, Vector2(26.0, pill_y + 20.0), "手牌 %d" % _entries.size(), HORIZONTAL_ALIGNMENT_LEFT, 52.0, 12, Color("#E2E8F0"))
		if dock_right > 96.0:
			_chrome_bar.draw_line(Vector2(78.0, pill_y + 7.0), Vector2(78.0, pill_y + 23.0), Color("#334155"), 1.0)

	if _bar_hit_rects.has("toggle_mode"):
		var mr: Rect2 = _bar_hit_rects["toggle_mode"]
		var m_hov := (_hover_bar_key == "toggle_mode")
		var m_lbl := "扇形" if in_spread else "平铺"
		if in_spread:
			db.draw_pill(_chrome_bar, Rect2(mr.position.x, mr.position.y + 1.5, mr.size.x, mr.size.y), Color("#0F172A", 0.28), Color(0, 0, 0, 0), 0, 9)
			var m_bg := Color("#286684") if m_hov else Color("#1E293B", 0.94)
			var m_bd := Color("#7DD3FC") if m_hov else Color("#64748B")
			var m_fg := Color("#FFFFFF") if m_hov else Color("#E2E8F0")
			db.draw_pill(_chrome_bar, mr, m_bg, m_bd, 1, 9)
			_chrome_bar.draw_line(Vector2(mr.position.x + 8.0, mr.position.y + 1.5), Vector2(mr.end.x - 8.0, mr.position.y + 1.5), Color(1.0, 1.0, 1.0, 0.16), 1.0)
			_chrome_bar.draw_string(fnt, Vector2(mr.position.x, mr.position.y + 19.0), m_lbl, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 13, m_fg)
		else:
			var f_bg := Color("#286684", 0.96) if m_hov else Color("#141923", 0.92)
			var f_bd := Color("#7DD3FC") if m_hov else Color("#475569")
			var f_fg := Color("#FFFFFF") if m_hov else Color("#F1F5F9")
			db.draw_pill(_chrome_bar, mr, f_bg, f_bd, 1, 15)
			_chrome_bar.draw_string(fnt, Vector2(mr.position.x, mr.position.y + 20.0), m_lbl, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 13, f_fg)

	if _inline_discard_mode:
		var need := mini(_inline_discard_required, _entries.size())
		var sel_cnt := _inline_discard_selected.size()
		var ready := (sel_cnt == need)
		var disc_lbl := ("%s · 弃牌 %d/%d" % [_inline_discard_source, sel_cnt, need]) if not _inline_discard_source.is_empty() else ("弃牌 %d/%d" % [sel_cnt, need])

		var disc_r := Rect2((bw - 320.0) * 0.5, 2.0, 320.0, 32.0)
		var disc_bd := Color("#0891B2").lerp(Color("#38BDF8"), breath)
		db.draw_pill(_chrome_bar, disc_r, Color("#0F2430", 0.95), disc_bd, 1, 16)
		_chrome_bar.draw_string(fnt, Vector2(disc_r.position.x + 14.0, disc_r.position.y + 21.0), disc_lbl, HORIZONTAL_ALIGNMENT_LEFT, disc_r.size.x - 90.0, 13, Color("#E0F2FE"))

		var cfm_r: Rect2 = _bar_hit_rects.get("confirm_inline_discard", Rect2(disc_r.end.x - 70.0, 5.0, 66.0, 26.0))
		var cfm_hov := (_hover_bar_key == "confirm_inline_discard")
		var cfm_bg := (Color("#0F766E") if cfm_hov else Color("#0D9488")) if ready else Color("#1E293B")
		var cfm_bd := Color("#5EEAD4") if ready else Color("#475569")
		var cfm_fg := Color("#FFFFFF") if ready else Color("#94A3B8")
		db.draw_pill(_chrome_bar, cfm_r, cfm_bg, cfm_bd, 1, 13)
		_chrome_bar.draw_string(fnt, Vector2(cfm_r.position.x, cfm_r.position.y + 18.0), "确认", HORIZONTAL_ALIGNMENT_CENTER, cfm_r.size.x, 12, cfm_fg)
		return

	if _batch_select_mode:
		return

	var item_fsize := 12 if in_spread else 11
	var text_off_y := 17.6 if in_spread else 16.4

	if _target_filter != "" and _bar_hit_rects.has("clear_target"):
		var cap_r: Rect2 = _bar_hit_rects["clear_target"]
		var t_col := db.target_color(_target_filter)
		var t_lbl := db.target_label(_target_filter)
		var cap_txt := "%s · %d ✕" % [t_lbl, _target_match_count]
		var t_ic := _get_target_icon(_target_filter)
		var cap_hov := (_hover_bar_key == "clear_target")
		db.draw_pill(_chrome_bar, cap_r, Color("#1E293B") if cap_hov else Color("#0F172A", 0.92), t_col.lightened(0.14 if cap_hov else 0.0), 1, 12)
		var text_x := cap_r.position.x + 9.0
		if t_ic != null:
			_chrome_bar.draw_texture_rect(t_ic, Rect2(cap_r.position.x + 6.0, cap_r.position.y + (cap_r.size.y - 16.0) * 0.5, 16.0, 16.0), false)
			text_x = cap_r.position.x + 25.0
		_chrome_bar.draw_string(fnt, Vector2(text_x, cap_r.position.y + text_off_y), cap_txt, HORIZONTAL_ALIGNMENT_LEFT, cap_r.size.x - (text_x - cap_r.position.x) - 5.0, item_fsize, Color("#F8FAFC"))

	if _entries.size() >= 1:
		var playable_cnt := _count_playable_cards()
		var opts := [
			{"k": "default", "l": "默认"},
			{"k": "playable", "l": "可出 %d" % playable_cnt},
			{"k": "tag", "l": "牌标"},
			{"k": "cost", "l": "费用"},
			{"k": "type", "l": "类型"},
			{"k": "vp", "l": "因果力"}
		]
		for opt in opts:
			var ok_k := String(opt["k"])
			var rkey := "sort:" + ok_k
			if not _bar_hit_rects.has(rkey):
				continue
			var orect: Rect2 = _bar_hit_rects[rkey]
			var is_play_pill := (ok_k == "playable")
			var olbl := String(opt["l"]) if is_play_pill else _sort_option_label(ok_k, String(opt["l"]))
			var sel := (_playable_only_collapsed if is_play_pill else (sort_key == ok_k))
			var hov := (_hover_bar_key == rkey)

			var draw_pill_bg := in_spread or sel or hov or (is_play_pill and _playable_zero_flash > 0.0)
			var bg := Color("#1B2432", 0.90) if in_spread else Color(0, 0, 0, 0)
			var bd := Color("#475569") if in_spread else Color(0, 0, 0, 0)
			var fg := Color("#CBD5E1")
			if is_play_pill and _playable_zero_flash > 0.0:
				bg = Color("#881337", 0.94)
				bd = Color("#FB7185")
				fg = Color("#FFE4E6")
			elif sel:
				fg = Color("#FFFFFF")
				if is_play_pill:
					bg = Color("#059669")
					bd = Color("#34D399")
				elif ok_k == "vp":
					bg = Color("#B45309")
					bd = Color("#FBBF24")
				else:
					bg = Color("#2563EB")
					bd = Color("#60A5FA")
			elif hov:
				bg = Color("#283548", 0.95)
				bd = Color("#7DD3FC")
				fg = Color("#F8FAFC")

			if draw_pill_bg:
				db.draw_pill(_chrome_bar, orect, bg, bd, 1, 12)
			if is_play_pill:
				var dot_col := Color("#A7F3D0") if sel else (Color("#10B981") if playable_cnt > 0 else Color("#64748B"))
				var dot_x := orect.position.x + (9.5 if in_spread else 8.0)
				var txt_start_x := orect.position.x + (17.0 if in_spread else 14.5)
				_chrome_bar.draw_circle(Vector2(dot_x, orect.position.y + orect.size.y * 0.5), 3.2, dot_col)
				_chrome_bar.draw_string(fnt, Vector2(txt_start_x, orect.position.y + text_off_y), olbl, HORIZONTAL_ALIGNMENT_LEFT, orect.size.x - (txt_start_x - orect.position.x) - 3.0, item_fsize, fg)
			else:
				_chrome_bar.draw_string(fnt, Vector2(orect.position.x, orect.position.y + text_off_y), olbl, HORIZONTAL_ALIGNMENT_CENTER, orect.size.x, item_fsize, fg)


func _draw_cluster_badges() -> void:
	var db := _db()
	if _cluster_overlay == null or db == null:
		return
	if not is_table_spread_mode() and sort_key == "tag" and _hover_idx < 0:
		var last_tag := ""
		for vis_i in range(_visible_entry_indices.size()):
			var sl := _entries[_visible_entry_indices[vis_i]]
			if sl.node == null or not is_instance_valid(sl.node):
				continue
			var ptag := sl.node.get_primary_tag()
			if ptag != last_tag and ptag != "none":
				last_tag = ptag
				var mc := sl.cur_center + Vector2(-46.0, -138.0)
				var tc := PhysicalCardScript.high_contrast_tag_color(ptag)
				_cluster_overlay.draw_circle(mc + Vector2(0.0, 1.5), 13.0, Color(0.04, 0.07, 0.12, 0.20))
				_cluster_overlay.draw_circle(mc, 12.6, Color("#F8FAFC", 0.96))
				_cluster_overlay.draw_circle(mc, 11.2, tc)
				var tic := db.get_tag_icon(ptag)
				if tic != null:
					_cluster_overlay.draw_texture_rect(tic, Rect2(mc.x - 11.0, mc.y - 11.0, 22.0, 22.0), false)


func _draw_fan_scrim_layer() -> void:
	if _fan_scrim_layer == null:
		return
	if is_table_spread_mode() or _entries.is_empty():
		return

	var w := size.x
	var y_start := 36.0
	var y_end := maxf(332.0, size.y)
	var band_count := 24
	for i in range(band_count):
		var u := float(i) / float(band_count - 1)
		var y0 := y_start + (y_end - y_start) * (float(i) / float(band_count))
		var y1 := y_start + (y_end - y_start) * (float(i + 1) / float(band_count))
		var alpha := pow(u, 2.0) * 0.50
		if alpha > 0.0005:
			_fan_scrim_layer.draw_rect(Rect2(0.0, y0, w, y1 - y0), Color(0.05, 0.08, 0.13, alpha), true)

	var lip_shadow_pts := PackedVector2Array()
	var arc_pts := PackedVector2Array()
	var glint_pts := PackedVector2Array()
	var steps := 40
	var cx := w * 0.5
	for i in range(steps + 1):
		var ua := (float(i) / float(steps)) * 2.0 - 1.0
		var rx := cx + ua * 610.0
		var ry := 315.5 + (ua * ua) * 13.5
		arc_pts.append(Vector2(rx, ry))
		glint_pts.append(Vector2(rx, ry - 1.4))
		lip_shadow_pts.append(Vector2(rx, ry + 2.2))

	var rail_col := Color("#F59E0B", 0.84) if _amber_reminder_mode else (Color("#0891B2", 0.72) if _inline_discard_mode else (Color("#D97706", 0.72) if _batch_select_mode else Color("#64748B", 0.76)))
	_fan_scrim_layer.draw_polyline(lip_shadow_pts, Color(0.02, 0.04, 0.08, 0.42), 3.0, true)
	_fan_scrim_layer.draw_polyline(arc_pts, rail_col, 2.0, true)
	_fan_scrim_layer.draw_polyline(glint_pts, Color("#CBD5E1", 0.24), 1.0, true)


func _draw() -> void:
	var show_play_line := (_is_dragging or _amber_reminder_mode) and not _is_targeting and not _inline_discard_mode and not is_table_spread_mode()
	if show_play_line:
		var line_y := _global_to_local_pt(Vector2(CORRIDOR_LEFT, FAN_PLAY_LINE_GLOBAL_Y)).y
		var line_col := Color("#F59E0B", 0.82) if _amber_reminder_mode else Color("#38BDF8", 0.45)
		var line_w := 2.0 if _amber_reminder_mode else 1.5
		var cur_x := CONTENT_PAD_X + 60.0
		while cur_x < size.x - CONTENT_PAD_X - 60.0:
			draw_line(Vector2(cur_x, line_y), Vector2(minf(cur_x + 10.0, size.x - CONTENT_PAD_X - 60.0), line_y), line_col, line_w)
			cur_x += 18.0
