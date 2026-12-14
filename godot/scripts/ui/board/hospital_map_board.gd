class_name HospitalMapBoard
extends Control

## 《白屋 · 逃离圣心医院》中央三环医院建筑平面图棋盘 v2.1
## 1. 强对比三态视觉：已占领领地（角色专属实心色盘 + 白勾印记 + 实线脉冲走廊）/ 当前可探路前线（1.12x 纯白高亮盘 + 翠绿呼吸光环 + 动态虚线引导 + 越权理智盾标）/ 未连通迷雾区（0.86x 冷灰雾化缩盘 + 26% 降饱和图标 + 微弱虚线）
## 2. 外围整合三大越狱轨道仪表：顶冠 12 格路线信标拱弧、左侧 7 格门禁权限光纤锁链弧、右侧 9 格混乱警报首达奖章弧

signal map_node_clicked(node_id: String)
signal map_node_hovered(node_id: String, global_pos: Vector2)

const AUTHORED_VIEW_SIZE := Vector2(620.0, 404.0)
const AUTHORED_CENTER := Vector2(310.0, 202.0)
const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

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

const COL_SELF_MAIN := Color("#2563EB")
const COL_SELF_BRIGHT := Color("#60A5FA")
const COL_SELF_DARK := Color("#1E3A8A")
const COL_OPP_MAIN := Color("#EA580C")
const COL_OPP_BRIGHT := Color("#FB923C")
const COL_OPP_DARK := Color("#7C2D12")
const COL_P2_AMBER := Color("#EA580C")
const COL_P2_BRIGHT := Color("#FB923C")

const RING_STROKE := {
	1: Color("#64748B"),
	2: Color("#2563EB"),
	3: Color("#BE123C")
}

var _nodes: Array[Dictionary] = []
var _nodes_by_id: Dictionary = {}
var _edges: Array[Array] = []
var _outside_defs_by_id: Dictionary = {}
var _active_outside_ids: Array[String] = []
var _outside_owners: Dictionary = {}
var _outside_status_by_id: Dictionary = {}
var _outside_expose_flashes: Dictionary = {}
const OUTSIDE_CARD_SIZE := Vector2(152.0, 94.0)

var _node_owners: Dictionary = {}
var _selectable_set: Dictionary = {}
var _frontier_set: Dictionary = {}
var _can_afford_scout: bool = false
var _p1_role_id: String = "R01"
var _p2_role_id: String = "R03"
var _local_pid: String = "p1"
var _two_player: bool = false
var _last_opp_nid: String = ""

var _current_authority: int = 0
var _route_val: int = 0
var _chaos_val: int = 0
var _claimed_chaos_steps: Dictionary = {}

var _override_route_max: int = 0
var _override_auth_max: int = 0
var _override_chaos_max: int = 0
var _override_mid_ring_req: int = -1
var hide_outside_nodes: bool = false

var _std_scout_mode: bool = false
var _std_scout_cost: int = 18
var _std_scout_base_cost: int = 18

var _hovered_node_id: String = ""
var _anim_time: float = 0.0
var _unlock_ripples: Dictionary = {}
var _idle_redraw_accum: float = 0.0

func _init() -> void:
	custom_minimum_size = Vector2(560.0, 372.0)
	size = AUTHORED_VIEW_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false

func _ready() -> void:
	_load_topology_from_db()
	mouse_exited.connect(_on_mouse_exited)
	set_process(true)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _has_animated_board_elements() -> bool:
	if _std_scout_mode or not _unlock_ripples.is_empty() or not _outside_expose_flashes.is_empty() or not _selectable_set.is_empty() or _can_afford_scout or _last_opp_nid != "":
		return true
	if not hide_outside_nodes:
		for oid in _active_outside_ids:
			var ost: Dictionary = _outside_status_by_id.get(oid, {})
			if bool(ost.get("can_explore", false)):
				return true
	for pair in _edges:
		var na: Dictionary = pair[0]
		var nb: Dictionary = pair[1]
		var own_a := _effective_node_owner(na)
		if own_a != "" and own_a == _effective_node_owner(nb):
			return true
	return false

func _is_board_within_viewport() -> bool:
	if not is_inside_tree():
		return false
	var vp_sz := get_viewport_rect().size
	var gr := get_global_rect()
	return gr.end.y >= -20.0 and gr.position.y <= vp_sz.y + 20.0 and gr.end.x >= -20.0 and gr.position.x <= vp_sz.x + 20.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_time += delta
	var has_ripples := not _unlock_ripples.is_empty()
	if has_ripples:
		var finished: Array[String] = []
		for rk in _unlock_ripples.keys():
			var rem := float(_unlock_ripples[rk]) - delta * 1.75
			if rem <= 0.0:
				finished.append(String(rk))
			else:
				_unlock_ripples[rk] = rem
		for fk in finished:
			_unlock_ripples.erase(fk)
	var has_flashes := not _outside_expose_flashes.is_empty()
	if has_flashes:
		var fin_fl: Array[String] = []
		for ok_f in _outside_expose_flashes.keys():
			var rem_f := float(_outside_expose_flashes[ok_f]) - delta * 2.08
			if rem_f <= 0.0:
				fin_fl.append(String(ok_f))
			else:
				_outside_expose_flashes[ok_f] = rem_f
		for fk_f in fin_fl:
			_outside_expose_flashes.erase(fk_f)
	if not _is_board_within_viewport():
		return
	if has_ripples or has_flashes or not _selectable_set.is_empty():
		_idle_redraw_accum = 0.0
		queue_redraw()
		return
	if _has_animated_board_elements():
		_idle_redraw_accum += delta
		if _idle_redraw_accum >= 0.042:
			_idle_redraw_accum = fmod(_idle_redraw_accum, 0.042)
			queue_redraw()

func _load_topology_from_db() -> void:
	_nodes.clear()
	_nodes_by_id.clear()
	_edges.clear()
	_outside_defs_by_id.clear()

	for raw_on in _db().outside_nodes_list:
		if typeof(raw_on) == TYPE_DICTIONARY:
			var ond: Dictionary = raw_on
			var onid := String(ond.get("id", ""))
			if onid != "":
				_outside_defs_by_id[onid] = ond

	var raw_nodes: Array = _db().balance.get("mapNodes", [])
	for item in raw_nodes:
		if typeof(item) == TYPE_DICTIONARY:
			var nd: Dictionary = item
			var nid := String(nd.get("id", ""))
			_nodes.append(nd)
			_nodes_by_id[nid] = nd

	var seen_edges: Dictionary = {}
	for nd in _nodes:
		var id_a := String(nd.get("id", ""))
		var neighbors: Array = nd.get("neighbors", [])
		for nb in neighbors:
			var id_b := String(nb)
			if not _nodes_by_id.has(id_b):
				continue
			var pair_key := id_a + "--" + id_b if id_a < id_b else id_b + "--" + id_a
			if not seen_edges.has(pair_key):
				seen_edges[pair_key] = true
				_edges.append([nd, _nodes_by_id[id_b]])

# ==================== 公共状态与坐标接口 ====================

func set_player_roles(p1_role: String, p2_role: String = "R03") -> void:
	if p1_role != "":
		_p1_role_id = p1_role
	if p2_role != "":
		_p2_role_id = p2_role
	queue_redraw()

func set_perspective(local_pid: String = "p1", two_player: bool = false, last_opp_nid: String = "") -> void:
	_local_pid = local_pid if local_pid != "" else "p1"
	_two_player = two_player
	_last_opp_nid = last_opp_nid
	queue_redraw()

func set_frontier_nodes(node_ids: Array, can_afford_scout: bool = false) -> void:
	_frontier_set.clear()
	for item in node_ids:
		var s := String(item)
		if s != "":
			_frontier_set[s] = true
	_can_afford_scout = can_afford_scout
	queue_redraw()

func set_track_caps_and_locks(route_max_v: int = 0, auth_max_v: int = 0, chaos_max_v: int = 0, mid_ring_req_v: int = -1, hide_outside: bool = false) -> void:
	_override_route_max = route_max_v
	_override_auth_max = auth_max_v
	_override_chaos_max = chaos_max_v
	_override_mid_ring_req = mid_ring_req_v
	hide_outside_nodes = hide_outside
	queue_redraw()

func set_std_scout_mode(active: bool, eff_cost: int = 18, base_cost: int = 18) -> void:
	_std_scout_mode = active
	_std_scout_cost = maxi(0, eff_cost)
	_std_scout_base_cost = maxi(0, base_cost)
	queue_redraw()

func is_std_scout_mode() -> bool:
	return _std_scout_mode

func is_can_afford_clue_scout() -> bool:
	return _can_afford_scout

func is_frontier_node(node_id: String) -> bool:
	if _frontier_set.has(node_id):
		return true
	if _frontier_set.is_empty():
		return _compute_fallback_frontier().has(node_id)
	return false

func _compute_fallback_frontier() -> Dictionary:
	var out := {}
	for nd in _nodes:
		var nid := String(nd.get("id", ""))
		if nd.has("isStartAnchor") or _node_owners.has(nid):
			continue
		for nb in nd.get("neighbors", []):
			var nbs := String(nb)
			if _normalize_pid(String(_node_owners.get(nbs, ""))) == _local_pid:
				out[nid] = true
				break
			if _nodes_by_id.has(nbs) and _normalize_pid(String((_nodes_by_id[nbs] as Dictionary).get("isStartAnchor", ""))) == _local_pid:
				out[nid] = true
				break
	return out

func set_selectable_nodes(node_ids: Array[String], current_authority: int = 0) -> void:
	_selectable_set.clear()
	for nid in node_ids:
		if nid != "":
			_selectable_set[nid] = true
	_current_authority = current_authority
	queue_redraw()

func set_selectable_from_array(node_ids: Array, current_authority: int = 0) -> void:
	var typed_ids: Array[String] = []
	for item in node_ids:
		typed_ids.append(String(item))
	set_selectable_nodes(typed_ids, current_authority)

func clear_selectable_nodes() -> void:
	_selectable_set.clear()
	queue_redraw()

func is_node_selectable(node_id: String) -> bool:
	return _selectable_set.has(node_id)

func set_node_owners(owners: Dictionary) -> void:
	for k in owners.keys():
		var ks := String(k)
		if not _node_owners.has(ks) and String(owners[k]) != "":
			_unlock_ripples[ks] = 1.0
	_node_owners = owners.duplicate(false)
	queue_redraw()

func play_node_unlock_fx(node_id: String) -> void:
	if node_id != "":
		_unlock_ripples[node_id] = 1.0
		queue_redraw()

func set_tracks(route_val: int, authority_val: int, chaos_val: int, claimed_chaos: Array = []) -> void:
	_route_val = route_val
	_current_authority = authority_val
	_chaos_val = chaos_val
	_claimed_chaos_steps.clear()
	for st in claimed_chaos:
		_claimed_chaos_steps[int(st)] = true
	queue_redraw()

func sync_board_state(owners: Dictionary, route_val: int, authority_val: int, chaos_val: int, claimed_chaos: Array = []) -> void:
	set_node_owners(owners)
	set_tracks(route_val, authority_val, chaos_val, claimed_chaos)

func sync_outside_nodes(status_list: Array, outside_owners: Dictionary = {}) -> void:
	if _outside_defs_by_id.is_empty():
		_load_topology_from_db()
	for ok_k in outside_owners.keys():
		var oks := String(ok_k)
		if not _outside_owners.has(oks) and String(outside_owners[ok_k]) != "":
			_outside_expose_flashes[oks] = 1.0
	_outside_owners = outside_owners.duplicate(false)
	_active_outside_ids.clear()
	_outside_status_by_id.clear()
	for raw_st in status_list:
		if typeof(raw_st) == TYPE_DICTIONARY:
			var st_d: Dictionary = raw_st
			var oid := String(st_d.get("id", ""))
			if oid != "":
				_active_outside_ids.append(oid)
				_outside_status_by_id[oid] = st_d
				var own_s := String(st_d.get("owner_id", ""))
				if own_s != "" and not _outside_owners.has(oid):
					_outside_owners[oid] = own_s
	queue_redraw()

func sync_outside_from_raw_state(active_ids: Array, outside_owners: Dictionary = {}) -> void:
	if _outside_defs_by_id.is_empty():
		_load_topology_from_db()
	_outside_owners = outside_owners.duplicate(false)
	_active_outside_ids.clear()
	_outside_status_by_id.clear()
	for idx in range(active_ids.size()):
		var oid := String(active_ids[idx])
		if not _outside_defs_by_id.has(oid):
			continue
		var nd: Dictionary = _outside_defs_by_id[oid]
		var own_id := String(_outside_owners.get(oid, ""))
		_active_outside_ids.append(oid)
		_outside_status_by_id[oid] = {
			"id": oid,
			"name": String(nd.get("name", oid)),
			"req_tag": String(nd.get("reqTag", "outside")),
			"req_count": int(nd.get("reqCount", 3)),
			"current_tag_count": int(nd.get("reqCount", 3)) if own_id != "" else 0,
			"tag_met": own_id != "",
			"clue_cost": int(nd.get("clueCost", 6)),
			"clue_met": false,
			"can_explore": false,
			"vp": int(nd.get("vp", 2)),
			"reward": nd.get("reward", {}),
			"owner_id": own_id,
			"motif": String(nd.get("motif", "")),
			"accent_color": String(nd.get("accentColor", "#58B2B8")),
			"lore_text": String(nd.get("loreText", "")),
			"slot_index": idx
		}
	queue_redraw()

func play_outside_expose_fx(node_id: String) -> void:
	if node_id != "":
		_outside_expose_flashes[node_id] = 1.0
		queue_redraw()

func _get_outside_slot_index(node_id: String) -> int:
	return _active_outside_ids.find(node_id)

func _get_outside_slot_rect(slot_idx: int) -> Rect2:
	var cw := OUTSIDE_CARD_SIZE.x
	var ch := OUTSIDE_CARD_SIZE.y
	var pad_x := 22.0
	var top_y := 54.0
	var bot_y := maxf(top_y + ch + 24.0, size.y - ch - 20.0)
	match slot_idx:
		0:
			return Rect2(pad_x, top_y, cw, ch)
		1:
			return Rect2(pad_x, bot_y, cw, ch)
		2:
			return Rect2(maxf(pad_x + cw + 40.0, size.x - cw - pad_x), top_y, cw, ch)
		_:
			return Rect2(maxf(pad_x + cw + 40.0, size.x - cw - pad_x), bot_y, cw, ch)

func is_outside_node(node_id: String) -> bool:
	return _outside_defs_by_id.has(node_id)

func get_node_global_pos(node_id: String) -> Vector2:
	if _nodes_by_id.is_empty():
		_load_topology_from_db()
	var out_slot := _get_outside_slot_index(node_id)
	if out_slot >= 0:
		var orect := _get_outside_slot_rect(out_slot)
		return get_global_transform() * orect.get_center()
	if not _nodes_by_id.has(node_id):
		return global_position + size * 0.5
	var local_pt := _node_local_pos(_nodes_by_id[node_id])
	return get_global_transform() * local_pt

func get_node_global_rect(node_id: String) -> Rect2:
	var out_slot := _get_outside_slot_index(node_id)
	if out_slot >= 0:
		var orect := _get_outside_slot_rect(out_slot)
		var g_tl := get_global_transform() * orect.position
		return Rect2(g_tl, orect.size)
	var g_pos := get_node_global_pos(node_id)
	if node_id == "o_n":
		return Rect2(g_pos - Vector2(38.0, 48.0), Vector2(76.0, 86.0))
	return Rect2(g_pos - Vector2(38.0, 38.0), Vector2(76.0, 86.0))

func get_node_at_global_pos(gpos: Vector2) -> String:
	if _nodes_by_id.is_empty():
		_load_topology_from_db()
	var local_pt := get_global_transform().affine_inverse() * gpos
	var filter_active := not _selectable_set.is_empty()

	if not hide_outside_nodes:
		for s_idx in range(_active_outside_ids.size()):
			var oid := _active_outside_ids[s_idx]
			var orect := _get_outside_slot_rect(s_idx)
			if filter_active:
				if _selectable_set.has(oid) and orect.grow(6.0).has_point(local_pt):
					return oid
			else:
				var ost: Dictionary = _outside_status_by_id.get(oid, {})
				if bool(ost.get("can_explore", false)) and orect.has_point(local_pt):
					return oid

	var k := _get_scale_k()
	var snap_radius := 30.0 * k
	var best_id := ""
	var best_dist := snap_radius
	var active_front := _frontier_set if not _frontier_set.is_empty() else _compute_fallback_frontier()

	for nd in _nodes:
		var nid := String(nd.get("id", ""))
		if filter_active:
			if not _selectable_set.has(nid):
				continue
		else:
			if nd.has("isStartAnchor") or _node_owners.has(nid):
				continue
			if not active_front.has(nid):
				continue
		var npos := _node_local_pos(nd)
		var d := local_pt.distance_to(npos)
		if d <= best_dist:
			best_dist = d
			best_id = nid
	return best_id

func get_any_node_at_global_pos(gpos: Vector2) -> String:
	if _nodes_by_id.is_empty():
		_load_topology_from_db()
	var local_pt := get_global_transform().affine_inverse() * gpos
	if not hide_outside_nodes:
		for s_idx in range(_active_outside_ids.size()):
			var oid := _active_outside_ids[s_idx]
			if _get_outside_slot_rect(s_idx).has_point(local_pt):
				return oid
	var k := _get_scale_k()
	var best_id := ""
	var best_dist := 24.0 * k
	for nd in _nodes:
		var nid := String(nd.get("id", ""))
		var d := local_pt.distance_to(_node_local_pos(nd))
		if d <= best_dist:
			best_dist = d
			best_id = nid
	return best_id

func get_node_summary_text(node_id: String) -> String:
	if _nodes_by_id.is_empty():
		_load_topology_from_db()
	if _outside_defs_by_id.has(node_id):
		var ond: Dictionary = _outside_defs_by_id[node_id]
		var oname := String(ond.get("name", node_id))
		var oparts: Array[String] = []
		oparts.append("线索 -" + str(int(ond.get("clueCost", 6))))
		oparts.append("因果力 +" + str(int(ond.get("vp", 2))))
		var orw := _describe_reward_short(ond.get("reward", {}))
		if orw != "":
			oparts.append(orw)
		return oname + "\n" + " · ".join(oparts)
	if not _nodes_by_id.has(node_id):
		return ""
	var nd: Dictionary = _nodes_by_id[node_id]
	var room_name := String(nd.get("name", node_id))
	if node_id == "m_nw" and room_name == "测试室":
		room_name = "测试室 · 心感评估厅"
	var parts: Array[String] = []
	var rw_str := _describe_reward_short(nd.get("reward", {}))
	if rw_str != "":
		parts.append(rw_str)
	var vp_num := int(nd.get("vp", 0))
	if vp_num > 0:
		parts.append("因果力 +" + str(vp_num))
	var pen := _compute_sanity_penalty(nd)
	if pen > 0 and not _node_owners.has(node_id):
		parts.append("越权理智 -" + str(pen))
	if parts.is_empty():
		return room_name
	return room_name + "\n" + " · ".join(parts)

# ==================== 输入交互 ====================

func _on_mouse_exited() -> void:
	if _hovered_node_id != "":
		_hovered_node_id = ""
		map_node_hovered.emit("", Vector2.ZERO)
		queue_redraw()

func _is_node_actionable_for_cursor(node_id: String) -> bool:
	if node_id.is_empty():
		return false
	if not _selectable_set.is_empty():
		return _selectable_set.has(node_id)
	if _outside_defs_by_id.has(node_id):
		if hide_outside_nodes:
			return false
		var ost: Dictionary = _outside_status_by_id.get(node_id, {})
		return bool(ost.get("can_explore", false))
	if not _can_afford_scout:
		return false
	var active_front := _frontier_set if not _frontier_set.is_empty() else _compute_fallback_frontier()
	return active_front.has(node_id)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gpos := get_global_transform() * mm.position
		var hit_id := get_any_node_at_global_pos(gpos)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _is_node_actionable_for_cursor(hit_id) else Control.CURSOR_ARROW
		if hit_id != _hovered_node_id:
			_hovered_node_id = hit_id
			if hit_id != "":
				_sfx().play_card_hover(0.06)
				map_node_hovered.emit(hit_id, get_node_global_pos(hit_id))
			else:
				map_node_hovered.emit("", gpos)
			queue_redraw()

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var gpos2 := get_global_transform() * mb.position
			var hit_click := get_node_at_global_pos(gpos2)
			if hit_click != "":
				if _outside_defs_by_id.has(hit_click):
					_sfx().play_stamp()
				elif not _selectable_set.is_empty() or _can_afford_scout:
					var ring_i := int(_nodes_by_id[hit_click].get("ring", 1))
					_sfx().play_map_unlock(ring_i)
				map_node_clicked.emit(hit_click)
				accept_event()

# ==================== 坐标映射与规则换算 ====================

func _get_scale_k() -> float:
	return minf(maxf(size.x, 120.0) / AUTHORED_VIEW_SIZE.x, maxf(size.y, 120.0) / AUTHORED_VIEW_SIZE.y)

func _get_disc_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 + 8.0 * _get_scale_k())

func _map_pt(authored_x: float, authored_y: float) -> Vector2:
	return _get_disc_center() + (Vector2(authored_x, authored_y) - AUTHORED_CENTER) * _get_scale_k()

func _node_local_pos(nd: Dictionary) -> Vector2:
	return _map_pt(float(nd.get("x", 310.0)), float(nd.get("y", 202.0)))

func _get_ring_req_authority(ring_num: int) -> int:
	if ring_num == 2:
		if _override_mid_ring_req >= 0:
			return _override_mid_ring_req
		return int(_db().balance.get("midRingAuthorityReq", 3))
	if ring_num == 3:
		return int(_db().balance.get("coreRingAuthorityReq", 5))
	return 0

func _compute_sanity_penalty(nd: Dictionary) -> int:
	var ring_num := int(nd.get("ring", 1))
	var req := _get_ring_req_authority(ring_num)
	if _current_authority >= req:
		return 0
	if ring_num == 2:
		return int(_db().balance.get("midRingSanityPenalty", 12))
	if ring_num == 3:
		return int(_db().balance.get("coreRingSanityPenalty", 24))
	return 0

func _normalize_pid(owner_key: String) -> String:
	var low := owner_key.strip_edges().to_lower()
	if low == "p1" or low == "0" or low == "blue" or low == "teal" or low == "player1":
		return "p1"
	if low == "p2" or low == "1" or low == "amber" or low == "pink" or low == "player2" or low == "ai":
		return "p2"
	return ""

func _has_any_opp_node() -> bool:
	for k in _node_owners.keys():
		var np := _normalize_pid(String(_node_owners[k]))
		if np != "" and np != _local_pid:
			return true
	for ok_i in _outside_owners.keys():
		var np2 := _normalize_pid(String(_outside_owners[ok_i]))
		if np2 != "" and np2 != _local_pid:
			return true
	return false

func _effective_node_owner(nd: Dictionary) -> String:
	if nd.has("isStartAnchor"):
		var aw := _normalize_pid(String(nd["isStartAnchor"]))
		if not _two_player and not _has_any_opp_node() and aw != _local_pid:
			return ""
		return aw
	return _normalize_pid(String(_node_owners.get(String(nd.get("id", "")), "")))

func _owner_palette(owner_key: String) -> Dictionary:
	var norm := _normalize_pid(owner_key)
	if norm == "":
		return {}
	var is_self := (norm == _local_pid)
	if _two_player or _has_any_opp_node():
		if is_self:
			return {"main": COL_SELF_MAIN, "bright": COL_SELF_BRIGHT, "dark": COL_SELF_DARK, "is_opp": false}
		return {"main": COL_OPP_MAIN, "bright": COL_OPP_BRIGHT, "dark": COL_OPP_DARK, "is_opp": true}
	var rid := _p1_role_id if norm == "p1" else _p2_role_id
	var liv := GameDBType.get_role_livery(rid)
	return {"main": liv["primary"] as Color, "bright": liv["accent"] as Color, "dark": liv["dark_bg"] as Color, "is_opp": not is_self}

# ==================== 三环建筑图纸与三态迷雾绘制 ====================

func _draw() -> void:
	if _db() == null:
		return
	if _nodes.is_empty():
		_load_topology_from_db()

	var w := size.x
	var h := size.y
	var k := _get_scale_k()
	var center := _get_disc_center()
	var active_frontier := _selectable_set if not _selectable_set.is_empty() else (_frontier_set if not _frontier_set.is_empty() else _compute_fallback_frontier())

	# 1. 微暖硫酸建筑图纸实体板与克制测绘细线（镶嵌于深石板沙盘槽内）
	_draw_rrect_filled(Rect2(1.5, 5.0, w, h), 14.0, Color(0.04, 0.07, 0.12, 0.22))
	_draw_rrect_filled(Rect2(0.0, 3.0, w, h), 14.0, Color("#8693A5"))
	_draw_rrect_filled(Rect2(0.0, 0.0, w, h), 14.0, Color("#ECEAE4"))

	var grid_step := maxf(20.0, 28.0 * k)
	var grid_col := Color("#526071", 0.05)
	var gx := grid_step
	while gx < w - 4.0:
		draw_line(Vector2(gx, 4.0), Vector2(gx, h - 4.0), grid_col, 1.0)
		gx += grid_step
	var gy := grid_step
	while gy < h - 4.0:
		draw_line(Vector2(4.0, gy), Vector2(w - 4.0, gy), grid_col, 1.0)
		gy += grid_step

	draw_line(Vector2(12.0, 1.2), Vector2(w - 12.0, 1.2), Color(1, 1, 1, 0.90), 1.3)
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), 14.0, Color("#8290A2"), 1.6)
	_draw_blueprint_corners(w, h)

	# 2. 中央三环建筑圆盘（未达权限的中环/中枢叠加门禁雾化层，解锁后通透亮起）
	var r_disc := 165.0 * k
	var r_ticks := 158.0 * k
	var r_outer := 140.0 * k
	var r_mid := 87.0 * k
	var r_core := 42.5 * k
	var mid_open := _current_authority >= _get_ring_req_authority(2)
	var core_open := _current_authority >= _get_ring_req_authority(3)

	draw_circle(center + Vector2(0, 2.0), r_disc + 1.5, Color(0.06, 0.09, 0.14, 0.08))
	draw_circle(center, r_disc, Color("#E4EAF2"))
	draw_circle(center, r_outer, Color("#EEF2F7"))
	draw_arc(center, r_disc, 0.0, TAU, 96, Color("#94A3B8"), 1.6, true)

	for deg_i in range(72):
		var ang := deg_to_rad(float(deg_i) * 5.0)
		var is_major := (deg_i % 6) == 0
		var r_in := r_ticks - (4.2 * k if is_major else 2.0 * k)
		var r_out := r_ticks + (2.2 * k if is_major else 1.0 * k)
		var t_col := Color("#64748B", 0.44 if is_major else 0.22)
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(center + dir * r_in, center + dir * r_out, t_col, 1.3 if is_major else 1.0, true)

	_draw_dashed_circle(center, r_outer, Color("#64748B", 0.58), 1.3, 64)

	draw_circle(center, r_mid, Color("#10B981", 0.08) if mid_open else Color("#2563EB", 0.09))
	_draw_dashed_circle(center, r_mid, Color("#059669" if mid_open else "#2563EB", 0.78), 1.7, 48)

	draw_circle(center, r_core, Color("#10B981", 0.11) if core_open else Color("#BE123C", 0.13))
	_draw_dashed_circle(center, r_core, Color("#059669" if core_open else "#BE123C", 0.86), 1.8, 34)
	_draw_ring_sector_marks(center, r_outer, r_mid, r_core, k, mid_open, core_open)

	# 3. 外围三大越狱轨道仪表（顶冠 12 路线信标弧 + 左 7 格权限门禁弧 + 右 9 格混乱奖章弧）
	_draw_global_tracks(center, r_mid, r_core, k)

	# 4. 三态拓扑走廊（已通电实线脉冲 / 可探路前线动态行军虚线 / 迷雾区暗淡细虚线）
	_draw_corridor_edges(k, active_frontier)

	# 5. 16 枚医院房间节点（强三态对比渲染 + 敌我圆/菱形区分）
	_draw_all_nodes(k, active_frontier)

	# 5.5 四角卫星位：回形针夹附的切角暗房黑白银盐相纸（院外真实世界坐标）
	if not hide_outside_nodes and not _active_outside_ids.is_empty():
		_draw_outside_photo_nodes(center, k)

	# 6. 双人模式左上角纯图形阵营对比图例（钴蓝圆章 + 角色 + 房间数 vs 朱红橙菱形章 + 角色 + 房间数）
	if _two_player or _has_any_opp_node():
		_draw_faction_legend(k)

	# 7. 悬停房间或院外相纸详情独立检查浮层
	if _hovered_node_id != "":
		if _outside_defs_by_id.has(_hovered_node_id):
			_draw_hovered_outside_inspector(_hovered_node_id)
		elif _nodes_by_id.has(_hovered_node_id):
			_draw_hovered_node_inspector(_nodes_by_id[_hovered_node_id], active_frontier.has(_hovered_node_id))

func _draw_blueprint_corners(w: float, h: float) -> void:
	var c_col := Color("#64748B", 0.62)
	var m := 9.0
	var len_c := 11.0
	draw_polyline(PackedVector2Array([Vector2(m, m + len_c), Vector2(m, m), Vector2(m + len_c, m)]), c_col, 1.4)
	draw_polyline(PackedVector2Array([Vector2(w - m - len_c, m), Vector2(w - m, m), Vector2(w - m, m + len_c)]), c_col, 1.4)
	draw_polyline(PackedVector2Array([Vector2(m, h - m - len_c), Vector2(m, h - m), Vector2(m + len_c, h - m)]), c_col, 1.4)
	draw_polyline(PackedVector2Array([Vector2(w - m - len_c, h - m), Vector2(w - m, h - m), Vector2(w - m, h - m - len_c)]), c_col, 1.4)

func _draw_global_tracks(center: Vector2, r_mid: float, r_core: float, k: float) -> void:
	var route_max := maxi(1, _override_route_max if _override_route_max > 0 else int(_db().balance.get("routeMax", 12)))
	var auth_max := maxi(1, _override_auth_max if _override_auth_max > 0 else int(_db().balance.get("authorityMax", 7)))
	var chaos_max := maxi(1, _override_chaos_max if _override_chaos_max > 0 else int(_db().balance.get("chaosMax", 9)))
	var arc_r := 181.0 * k

	# A. 顶冠【路线信标拱弧】（角度 -PI*0.72 -> -PI*0.28）
	var top_a0 := -PI * 0.72
	var top_a1 := -PI * 0.28
	var seg_span := (top_a1 - top_a0) / float(route_max)
	for ri in range(route_max):
		var sa0 := top_a0 + float(ri) * seg_span + 0.008
		var sa1 := top_a0 + float(ri + 1) * seg_span - 0.008
		var lit := (ri + 1) <= _route_val
		var scol := Color("#10B981") if lit else Color("#CBD5E1")
		draw_arc(center, arc_r, sa0, sa1, 8, scol, (8.5 if lit else 6.5) * k, true)
	var route_ic := _db().get_res_icon("route")
	var top_mid := center + Vector2(0, -arc_r - 12.0 * k)
	if route_ic != null:
		draw_texture_rect(route_ic, Rect2(top_mid + Vector2(-24.0 * k, -6.5 * k), Vector2(13.0 * k, 13.0 * k)), false)
	if _db().font_num != null:
		var rfsz := maxi(10, int(round(11.0 * k)))
		draw_string(_db().font_num, top_mid + Vector2(-8.0 * k, rfsz * 0.36), "%d/%d" % [_route_val, route_max], HORIZONTAL_ALIGNMENT_LEFT, 48.0 * k, rfsz, Color("#065F46" if _route_val >= route_max else "#1E293B"))

	# B. 左侧【权限门禁弧】（下 -> 上：PI*0.76 -> PI*1.24）+ 环锁光纤连接线
	var left_a0 := PI * 0.76
	var left_a1 := PI * 1.24
	var auth_span := (left_a1 - left_a0) / float(auth_max)
	for ai in range(auth_max):
		var aa0 := left_a0 + float(ai) * auth_span + 0.010
		var aa1 := left_a0 + float(ai + 1) * auth_span - 0.010
		var alit := (ai + 1) <= _current_authority
		draw_arc(center, arc_r, aa0, aa1, 8, Color("#2563EB") if alit else Color("#CBD5E1"), (9.0 if alit else 7.0) * k, true)

	var mid_req := _get_ring_req_authority(2)
	var core_req := _get_ring_req_authority(3)
	var auth_tex: Texture2D = _db().get_res_icon("authority")
	var auth_locks := []
	if mid_req <= auth_max:
		auth_locks.append({"step": mid_req, "ring_r": r_mid, "col": Color("#2563EB")})
	if core_req <= auth_max:
		auth_locks.append({"step": core_req, "ring_r": r_core, "col": Color("#BE123C")})
	for lk in auth_locks:
		var lreq := int(lk["step"])
		var lang := lerpf(left_a0, left_a1, float(lreq) / float(auth_max))
		var dir_l := Vector2(cos(lang), sin(lang))
		var badge_pt := center + dir_l * (arc_r + 16.0 * k)
		var ring_pt := center + dir_l * float(lk["ring_r"])
		var open := _current_authority >= lreq
		var lcol: Color = Color("#059669") if open else (lk["col"] as Color)
		_draw_dashed_line(badge_pt - dir_l * 11.0 * k, ring_pt, Color(lcol.r, lcol.g, lcol.b, 0.45), 1.3 * k, 4.0 * k, 3.5 * k)
		draw_circle(badge_pt, 11.5 * k, Color("#ECFDF5") if open else Color("#FFFFFF"))
		draw_arc(badge_pt, 11.5 * k, 0.0, TAU, 24, lcol, 1.7 * k, true)
		if auth_tex != null:
			draw_texture_rect(auth_tex, Rect2(badge_pt - Vector2(5.5 * k, 5.5 * k), Vector2(11.0 * k, 11.0 * k)), false)
		if _db().font_num != null:
			var lfsz := maxi(9, int(round(10.5 * k)))
			draw_string(_db().font_num, badge_pt + Vector2(-23.0 * k, lfsz * 0.36), str(lreq), HORIZONTAL_ALIGNMENT_RIGHT, 10.0 * k, lfsz, lcol)

	# C. 右侧【混乱警报弧】（下 -> 上：PI*0.24 -> -PI*0.24）+ 首达奖励大徽章
	var right_a0 := PI * 0.24
	var right_a1 := -PI * 0.24
	var chaos_span := (right_a1 - right_a0) / float(chaos_max)
	for ci in range(chaos_max):
		var ca0 := right_a0 + float(ci) * chaos_span
		var ca1 := right_a0 + float(ci + 1) * chaos_span
		var clit := (ci + 1) <= _chaos_val
		draw_arc(center, arc_r, minf(ca0, ca1) + 0.010, maxf(ca0, ca1) - 0.010, 8, Color("#E11D48") if clit else Color("#CBD5E1"), (9.0 if clit else 7.0) * k, true)

	var chaos_bonuses: Array = _db().balance.get("chaosTrackBonuses", [])
	for b_idx in range(chaos_bonuses.size()):
		var b_dict: Dictionary = chaos_bonuses[b_idx]
		var b_step := int(b_dict.get("step", 0))
		if b_step <= 0 or b_step > chaos_max:
			continue
		var bang := lerpf(right_a0, right_a1, float(b_step) / float(chaos_max))
		var bdir := Vector2(cos(bang), sin(bang))
		var bp := center + bdir * (arc_r + 17.5 * k)
		var claimed := _claimed_chaos_steps.has(b_step)
		var alpha_b := 0.36 if claimed else 1.0
		draw_circle(bp, 11.8 * k, Color(1, 1, 1, alpha_b))
		draw_arc(bp, 11.8 * k, 0.0, TAU, 24, Color(0.88, 0.11, 0.28, alpha_b), 1.6 * k, true)
		var b_rw: Dictionary = b_dict.get("reward", {})
		var b_icon_key := "stamina"
		var b_amt := "+5"
		if int(b_rw.get("advanceAuthority", 0)) > 0:
			b_icon_key = "authority"
			b_amt = "+" + str(int(b_rw["advanceAuthority"]))
		elif int((b_rw.get("resourcesGain", {}) as Dictionary).get("clue", 0)) > 0:
			b_icon_key = "clue"
			b_amt = "+" + str(int((b_rw["resourcesGain"] as Dictionary)["clue"]))
		elif int((b_rw.get("resourcesGain", {}) as Dictionary).get("stamina", 0)) > 0:
			b_amt = "+" + str(int((b_rw["resourcesGain"] as Dictionary)["stamina"]))
		var b_tex: Texture2D = _db().get_res_icon(b_icon_key)
		if b_tex != null:
			draw_texture_rect(b_tex, Rect2(bp - Vector2(6.0 * k, 6.0 * k), Vector2(12.0 * k, 12.0 * k)), false, Color(1, 1, 1, alpha_b))
		if _db().font_num != null:
			var bfsz := maxi(9, int(round(10.0 * k)))
			draw_string(_db().font_num, bp + Vector2(14.0 * k, bfsz * 0.36), b_amt if not claimed else "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, bfsz, Color(0.62, 0.07, 0.22, alpha_b))

func _draw_corridor_edges(k: float, active_frontier: Dictionary) -> void:
	var pulse_u := fmod(_anim_time * 0.65, 1.0)

	for pair in _edges:
		var na: Dictionary = pair[0]
		var nb: Dictionary = pair[1]
		var pa := _node_local_pos(na)
		var pb := _node_local_pos(nb)
		var id_a := String(na.get("id", ""))
		var id_b := String(nb.get("id", ""))
		var own_a := _effective_node_owner(na)
		var own_b := _effective_node_owner(nb)
		var lit_a := own_a != ""
		var lit_b := own_b != ""
		var is_lit := lit_a and lit_b
		var self_lit_a := (own_a == _local_pid)
		var self_lit_b := (own_b == _local_pid)
		var is_frontier_edge := (self_lit_a and active_frontier.has(id_b)) or (self_lit_b and active_frontier.has(id_a))

		if is_lit:
			var pal_a := _owner_palette(own_a)
			var pal_b := _owner_palette(own_b)
			var col_a: Color = pal_a.get("main", COL_SELF_MAIN)
			var acc_a: Color = pal_a.get("bright", COL_SELF_BRIGHT)
			if own_a == own_b:
				draw_line(pa, pb, Color(col_a.r, col_a.g, col_a.b, 0.28), 7.5 * k, true)
				draw_line(pa, pb, col_a, 3.2 * k, true)
				var bead := pa.lerp(pb, pulse_u)
				draw_circle(bead, 3.2 * k, acc_a)
			else:
				# 敌我交界走廊：从中点一分为二绘制钴蓝与朱红橙双色光束 + 分界印记
				var col_b: Color = pal_b.get("main", COL_OPP_MAIN)
				var mid := pa.lerp(pb, 0.5)
				draw_line(pa, mid, Color(col_a.r, col_a.g, col_a.b, 0.26), 7.2 * k, true)
				draw_line(mid, pb, Color(col_b.r, col_b.g, col_b.b, 0.26), 7.2 * k, true)
				draw_line(pa, mid, col_a, 3.2 * k, true)
				draw_line(mid, pb, col_b, 3.2 * k, true)
				draw_circle(mid, 4.2 * k, Color("#FFFFFF"))
				draw_circle(mid, 2.5 * k, Color("#FBBF24"))
		elif is_frontier_edge:
			var from_pt := pa if self_lit_a else pb
			var to_pt := pb if self_lit_a else pa
			var target_nid := id_b if self_lit_a else id_a
			if _std_scout_mode and _selectable_set.has(target_nid):
				draw_line(from_pt, to_pt, Color("#F59E0B", 0.20), 6.0 * k, true)
				_draw_animated_dashed_line(from_pt, to_pt, Color("#D97706", 0.92), 2.4 * k, 6.0 * k, 4.0 * k, _anim_time * 18.0 * k)
			elif _selectable_set.has(target_nid) or _can_afford_scout:
				draw_line(from_pt, to_pt, Color("#10B981", 0.18), 6.0 * k, true)
				_draw_animated_dashed_line(from_pt, to_pt, Color("#10B981", 0.92), 2.4 * k, 6.0 * k, 4.0 * k, _anim_time * 16.0 * k)
			else:
				_draw_dashed_line(from_pt, to_pt, Color("#94A3B8", 0.55), 1.5 * k, 4.5 * k, 4.0 * k)
		else:
			_draw_dashed_line(pa, pb, Color("#94A3B8", 0.32), 1.3 * k, 3.5 * k, 4.5 * k)

func _draw_diamond_poly(center: Vector2, rad: float, fill: Color, stroke: Color, sw: float) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -rad),
		center + Vector2(rad, 0.0),
		center + Vector2(0.0, rad),
		center + Vector2(-rad, 0.0)
	])
	if fill.a > 0.001:
		draw_colored_polygon(pts, fill)
	if sw > 0.05:
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), stroke, sw, true)

func _draw_all_nodes(k: float, active_frontier: Dictionary) -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.4)
	var ripple := fmod(_anim_time * 0.65, 1.0)
	var multi_visual := _two_player or _has_any_opp_node()

	for nd in _nodes:
		var nid := String(nd.get("id", ""))
		var pos := _node_local_pos(nd)
		var room_name := String(nd.get("name", nid))
		var is_hov := (nid == _hovered_node_id)

		if nd.has("isStartAnchor"):
			var anchor_who := _effective_node_owner(nd)
			var ar := 15.5 * k
			if anchor_who == "":
				draw_circle(pos, ar * 0.88, Color("#DCE4EE", 0.80))
				_draw_dashed_circle(pos, ar * 0.88, Color("#94A3B8"), 1.3 * k, 16)
				_draw_room_name_tag(pos, ar * 0.88, room_name, nid, k, "fog", is_hov, false)
				continue
			var pal := _owner_palette(anchor_who)
			var ac: Color = pal.get("main", COL_SELF_MAIN)
			var ab: Color = pal.get("bright", COL_SELF_BRIGHT)
			var a_opp := bool(pal.get("is_opp", false))

			if a_opp and multi_visual:
				_draw_diamond_poly(pos, ar * 1.26, Color(ac.r, ac.g, ac.b, 0.22), Color(0, 0, 0, 0), 0.0)
				_draw_diamond_poly(pos, ar * 1.12, ac, Color("#FFFFFF"), 2.2 * k)
				_draw_diamond_poly(pos, ar * 1.24, Color(0, 0, 0, 0), ab if is_hov else ac, 1.4 * k)
				_draw_diamond_poly(pos, 5.2 * k, Color("#FFFFFF"), Color(0, 0, 0, 0), 0.0)
			else:
				draw_circle(pos, ar + 4.5 * k, Color(ac.r, ac.g, ac.b, 0.22))
				draw_circle(pos, ar, ac)
				draw_arc(pos, ar, 0.0, TAU, 32, Color("#FFFFFF"), 2.2 * k, true)
				draw_arc(pos, ar + 2.0 * k, 0.0, TAU, 32, ab if is_hov else ac, 1.4 * k, true)
				draw_circle(pos, 4.5 * k, Color("#FFFFFF"))
			_draw_room_name_tag(pos, ar, room_name, nid, k, "claimed", is_hov, a_opp and multi_visual)
			continue

		var ring_num := int(nd.get("ring", 1))
		var raw_r := (17.5 if ring_num == 3 else (16.2 if ring_num == 2 else 15.2)) * k
		var owner_id := String(_node_owners.get(nid, ""))
		var owner_pal := _owner_palette(owner_id)
		var has_owner := not owner_pal.is_empty()
		var is_opp_owner := bool(owner_pal.get("is_opp", false))
		var is_sel := _selectable_set.has(nid)
		var is_frontier := (not has_owner) and (is_sel or active_frontier.has(nid))

		if _unlock_ripples.has(nid):
			var u_rem := float(_unlock_ripples[nid])
			var u_prog := 1.0 - u_rem
			var rip_col: Color = owner_pal.get("bright", Color("#34D399"))
			draw_arc(pos, raw_r + (4.0 + u_prog * 24.0) * k, 0.0, TAU, 40, Color(rip_col.r, rip_col.g, rip_col.b, u_rem * 0.85), 2.5 * k, true)

		if has_owner:
			var om: Color = owner_pal["main"]
			var ob: Color = owner_pal["bright"]
			if is_opp_owner and multi_visual:
				# 对手占领房间：朱红琥珀橙 45° 外切双层菱形外框 + 左上菱形阵营章 + 最新落子呼吸瞄准环！
				var d_rad := raw_r * 1.24
				_draw_diamond_poly(pos + Vector2(0, 2.0 * k), d_rad, Color(0.05, 0.08, 0.12, 0.22), Color(0, 0, 0, 0), 0.0)
				_draw_diamond_poly(pos, d_rad + 3.8 * k, Color(om.r, om.g, om.b, 0.22), Color(0, 0, 0, 0), 0.0)
				_draw_diamond_poly(pos, d_rad, om, Color("#FFFFFF"), 2.2 * k)
				_draw_diamond_poly(pos, d_rad + 2.4 * k, Color(0, 0, 0, 0), ob if is_hov else om, 1.5 * k)
				_draw_node_reward_icons(pos, nd.get("reward", {}), k, 0.34, true)

				var crest_c := pos + Vector2(-raw_r * 0.78, -raw_r * 0.78)
				_draw_diamond_poly(crest_c, 8.2 * k, COL_OPP_MAIN, Color("#FFFFFF"), 1.5 * k)
				_draw_diamond_poly(crest_c, 3.4 * k, Color("#FEF08A"), Color(0, 0, 0, 0), 0.0)

				if _last_opp_nid != "" and nid == _last_opp_nid:
					var ret_r := d_rad + (5.5 + pulse * 3.2) * k
					var rot_base := _anim_time * 1.15
					for seg_i in range(4):
						var a0 := rot_base + float(seg_i) * (PI * 0.5) + 0.18
						var a1 := a0 + (PI * 0.5) - 0.36
						draw_arc(pos, ret_r, a0, a1, 12, Color("#FB923C", 0.72 + 0.26 * pulse), 2.4 * k, true)
			else:
				# 我方占领房间：冷冽钴蓝（或单人角色色）实心圆盘 + 左上圆章印记
				draw_circle(pos + Vector2(0, 1.8 * k), raw_r, Color(0.05, 0.08, 0.12, 0.20))
				draw_circle(pos, raw_r + 3.5 * k, Color(om.r, om.g, om.b, 0.22))
				draw_circle(pos, raw_r, om)
				draw_arc(pos, raw_r, 0.0, TAU, 36, Color("#FFFFFF"), 2.2 * k, true)
				draw_arc(pos, raw_r + 2.2 * k, 0.0, TAU, 36, ob if is_hov else om, 1.4 * k, true)
				_draw_node_reward_icons(pos, nd.get("reward", {}), k, 0.34, true)

				var chk_c := pos + Vector2(-raw_r * 0.72, -raw_r * 0.72)
				var chk_bg := COL_SELF_MAIN if multi_visual else Color("#059669")
				draw_circle(chk_c, 7.2 * k, chk_bg)
				draw_arc(chk_c, 7.2 * k, 0.0, TAU, 20, Color("#FFFFFF"), 1.5 * k, true)
				if multi_visual:
					draw_circle(chk_c, 3.0 * k, Color("#FFFFFF"))
				else:
					draw_polyline(PackedVector2Array([
						chk_c + Vector2(-3.0 * k, 0.2 * k),
						chk_c + Vector2(-0.8 * k, 2.4 * k),
						chk_c + Vector2(3.2 * k, -2.4 * k)
					]), Color("#FFFFFF"), 1.8 * k, true)

			_draw_vp_badge(pos, raw_r, int(nd.get("vp", 0)), k, 1.0)
			_draw_room_name_tag(pos, raw_r, room_name, nid, k, "claimed", is_hov, is_opp_owner and multi_visual)

		elif is_frontier:
			var san_pen := _compute_sanity_penalty(nd)
			if _std_scout_mode and is_sel:
				# 态 3：【侦查路线】琥珀金双层虚线旋转瞄准圈 + 体力消耗八角小盾
				var scout_r := raw_r * 1.12
				var outer_ret_r := raw_r * 1.46
				var inner_ret_r := raw_r * 1.25
				var outer_rot := _anim_time * 0.85
				var inner_rot := -_anim_time * 1.25
				var outer_step := TAU / 12.0
				for si in range(12):
					var a0_o := outer_rot + float(si) * outer_step
					draw_arc(pos, outer_ret_r, a0_o, a0_o + outer_step * 0.58, 5, Color("#F59E0B", 0.94), 2.2 * k, true)
				var inner_step := TAU / 8.0
				for si2 in range(8):
					var a0_i := inner_rot + float(si2) * inner_step
					draw_arc(pos, inner_ret_r, a0_i, a0_i + inner_step * 0.54, 4, Color("#FBBF24", 0.90), 1.5 * k, true)
				for ti in range(4):
					var tang := inner_rot + float(ti) * (PI * 0.5)
					var tdir := Vector2(cos(tang), sin(tang))
					draw_line(pos + tdir * (inner_ret_r + 1.0 * k), pos + tdir * (inner_ret_r - 4.2 * k), Color("#F59E0B", 0.95), 1.6 * k, true)

				draw_circle(pos + Vector2(0, 2.2 * k), scout_r, Color(0.04, 0.08, 0.14, 0.22))
				draw_circle(pos, scout_r, Color("#FFFBEB"))
				draw_arc(pos, scout_r, 0.0, TAU, 36, Color("#D97706"), 2.6 * k, true)

				_draw_node_reward_icons(pos, nd.get("reward", {}), k * 1.06, 1.0, false)
				_draw_vp_badge(pos, scout_r, int(nd.get("vp", 0)), k, 1.0)
				_draw_std_scout_cost_shield(pos, scout_r, k)

				if san_pen > 0 and _db().font_num != null:
					var pen_r3 := Rect2(pos.x - scout_r - 12.0 * k, pos.y + scout_r * 0.15, 26.0 * k, 13.5 * k)
					_draw_rrect_filled(pen_r3, 6.5 * k, Color("#9F1239"))
					_draw_rrect_stroke(pen_r3, 6.5 * k, Color("#FDA4AF"), 1.0)
					var pfsz3 := maxi(8, int(round(8.8 * k)))
					draw_string(_db().font_num, Vector2(pen_r3.position.x, pen_r3.position.y + pfsz3 + 1.2 * k), "-" + str(san_pen), HORIZONTAL_ALIGNMENT_CENTER, pen_r3.size.x, pfsz3, Color("#FFFFFF"))

				_draw_room_name_tag(pos, scout_r, room_name, nid, k, "std_scout", is_hov, false)

			elif is_sel or _can_afford_scout:
				# 态 1：线索 >= 4（或卡牌/提示选点）翠绿呼吸可探路态（越权时外圈仍保持翠绿 #10B981，不与琥珀瞄准圈撞色）
				var front_r := raw_r * 1.12
				var breath_e := 0.5 + 0.5 * sin(_anim_time * 3.8)
				var halo_col := Color("#10B981")
				var expand_r := front_r + (3.5 + ripple * 11.5) * k
				draw_arc(pos, expand_r, 0.0, TAU, 36, Color(halo_col.r, halo_col.g, halo_col.b, (1.0 - ripple) * 0.72), 1.9 * k, true)
				draw_circle(pos, front_r + (4.2 + breath_e * 2.0) * k, Color(halo_col.r, halo_col.g, halo_col.b, 0.20))
				draw_arc(pos, front_r + (3.2 + breath_e * 1.4) * k, 0.0, TAU, 36, Color(halo_col.r, halo_col.g, halo_col.b, lerpf(0.42, 0.88, breath_e)), 2.2 * k, true)

				draw_circle(pos + Vector2(0, 2.2 * k), front_r, Color(0.04, 0.08, 0.14, 0.22))
				draw_circle(pos, front_r, Color("#FFFFFF"))
				draw_arc(pos, front_r, 0.0, TAU, 36, Color("#059669"), 2.8 * k, true)

				_draw_node_reward_icons(pos, nd.get("reward", {}), k * 1.08, 1.0, false)
				_draw_vp_badge(pos, front_r, int(nd.get("vp", 0)), k, 1.0)

				if san_pen > 0 and _db().font_num != null:
					var pen_rect := Rect2(pos.x - front_r - 12.0 * k, pos.y + front_r * 0.15, 26.0 * k, 13.5 * k)
					_draw_rrect_filled(pen_rect, 6.5 * k, Color("#9F1239"))
					_draw_rrect_stroke(pen_rect, 6.5 * k, Color("#FDA4AF"), 1.0)
					var pfsz := maxi(8, int(round(8.8 * k)))
					draw_string(_db().font_num, Vector2(pen_rect.position.x, pen_rect.position.y + pfsz + 1.2 * k), "-" + str(san_pen), HORIZONTAL_ALIGNMENT_CENTER, pen_rect.size.x, pfsz, Color("#FFFFFF"))

				_draw_room_name_tag(pos, front_r, room_name, nid, k, "frontier", is_hov or is_sel, false)

			else:
				# 态 2：线索 < 4 安静白色连通态（零呼吸光圈、零波纹、静态灰边）
				var quiet_r := raw_r * 1.02
				draw_circle(pos + Vector2(0, 1.5 * k), quiet_r, Color(0.04, 0.07, 0.12, 0.12))
				draw_circle(pos, quiet_r, Color("#F8FAFC"))
				draw_arc(pos, quiet_r, 0.0, TAU, 32, Color("#64748B") if is_hov else Color("#94A3B8"), 1.8 * k, true)

				_draw_node_reward_icons(pos, nd.get("reward", {}), k * 0.96, 0.92 if is_hov else 0.76, false)
				_draw_vp_badge(pos, quiet_r, int(nd.get("vp", 0)), k, 0.90)

				if san_pen > 0 and _db().font_num != null:
					var pen_q := Rect2(pos.x - quiet_r - 11.0 * k, pos.y + quiet_r * 0.15, 25.0 * k, 13.0 * k)
					_draw_rrect_filled(pen_q, 6.2 * k, Color("#9F1239", 0.86))
					_draw_rrect_stroke(pen_q, 6.2 * k, Color("#FDA4AF", 0.85), 1.0)
					var pfsz_q := maxi(8, int(round(8.5 * k)))
					draw_string(_db().font_num, Vector2(pen_q.position.x, pen_q.position.y + pfsz_q + 1.1 * k), "-" + str(san_pen), HORIZONTAL_ALIGNMENT_CENTER, pen_q.size.x, pfsz_q, Color("#FFFFFF", 0.94))

				_draw_room_name_tag(pos, quiet_r, room_name, nid, k, "frontier_quiet", is_hov, false)

		else:
			var fog_r := raw_r * 0.86
			draw_circle(pos, fog_r, Color("#DCE4EE", 0.78) if not is_hov else Color("#E8EEF5", 0.92))
			_draw_dashed_circle(pos, fog_r, RING_STROKE.get(ring_num, Color("#94A3B8")) * Color(1, 1, 1, 0.45), 1.3 * k, 16)
			_draw_node_reward_icons(pos, nd.get("reward", {}), k * 0.82, 0.28 if not is_hov else 0.70, false)
			if is_hov:
				_draw_vp_badge(pos, fog_r, int(nd.get("vp", 0)), k, 0.92)
			_draw_room_name_tag(pos, fog_r, room_name, nid, k, "fog", is_hov, false)

func _role_short_label(rid: String) -> String:
	var rdef: Dictionary = _db().roles_by_id.get(rid, {})
	var full := String(rdef.get("name", rid))
	if full.contains("·"):
		var parts := full.split("·")
		return parts[parts.size() - 1].strip_edges()
	return full

func _draw_faction_legend(_k: float) -> void:
	if _db().font_num == null:
		return
	var self_cnt := 0
	var opp_cnt := 0
	for nk in _node_owners.keys():
		var np := _normalize_pid(String(_node_owners[nk]))
		if np == _local_pid:
			self_cnt += 1
		elif np != "":
			opp_cnt += 1

	var leg_r := Rect2(12.0, 12.0, 106.0, 32.0)
	_draw_rrect_filled(leg_r, 16.0, Color("#141923", 0.90))
	_draw_rrect_stroke(leg_r, 16.0, Color("#475569"), 1.2)

	var mid_y := leg_r.get_center().y
	draw_circle(Vector2(25.0, mid_y), 5.6, COL_SELF_MAIN)
	draw_arc(Vector2(25.0, mid_y), 5.6, 0.0, TAU, 16, Color("#FFFFFF"), 1.3, true)
	draw_string(_db().font_num, Vector2(34.0, mid_y + 5.5), str(self_cnt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#93C5FD"))

	_draw_diamond_poly(Vector2(70.0, mid_y), 6.2, COL_OPP_MAIN, Color("#FFFFFF"), 1.3)
	draw_string(_db().font_num, Vector2(80.0, mid_y + 5.5), str(opp_cnt), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#FDBA74"))

func _draw_std_scout_cost_shield(pos: Vector2, rad: float, k: float) -> void:
	var sk := clampf(k, 0.92, 1.10)
	var sw := 48.0 * sk
	var sh := 22.0 * sk
	var sx := pos.x + rad * 0.65
	var sy := pos.y - rad - sh * 0.78
	if sx + sw > size.x - 8.0:
		sx = pos.x - rad * 0.65 - sw
	if sy < 6.0:
		sy = pos.y - sh * 0.5
	var sh_rect := Rect2(sx, sy, sw, sh)
	var is_disc := _std_scout_cost < _std_scout_base_cost
	var bd_col := Color("#6EE7B7") if is_disc else Color("#F59E0B")
	var fg_col := Color("#6EE7B7") if is_disc else Color("#FDE68A")
	GameDBType.draw_octagon_badge(self, sh_rect, Color("#1E1B16", 0.96), bd_col, 1.6)
	var sta_ic := _db().get_res_icon("stamina")
	var ic_sz := 13.5 * sk
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(sh_rect.position.x + 4.5 * sk, sh_rect.position.y + (sh - ic_sz) * 0.5, ic_sz, ic_sz), false)
	if _db().font_num != null:
		var cfsz := maxi(11, int(round(12.5 * sk)))
		draw_string(_db().font_num, Vector2(sh_rect.position.x + 18.5 * sk, sh_rect.position.y + sh * 0.5 + cfsz * 0.36), "-%d" % _std_scout_cost, HORIZONTAL_ALIGNMENT_CENTER, sw - 20.5 * sk, cfsz, fg_col)

func _draw_vp_badge(pos: Vector2, rad: float, vp_val: int, k: float, alpha: float) -> void:
	if vp_val <= 0:
		return
	var vp_c := pos + Vector2(rad * 0.74, -rad * 0.74)
	var vp_r := 8.2 * k
	draw_circle(vp_c, vp_r, Color(0.09, 0.11, 0.15, alpha))
	draw_arc(vp_c, vp_r, 0.0, TAU, 20, Color(0.98, 0.75, 0.14, alpha), 1.2 * k, true)
	if _db().font_num != null:
		var vfsz := maxi(10, int(round(10.5 * k)))
		var v_str := str(vp_val)
		var vsz := _db().font_num.get_string_size(v_str, HORIZONTAL_ALIGNMENT_CENTER, -1, vfsz)
		draw_string(_db().font_num, Vector2(vp_c.x - vsz.x * 0.5, vp_c.y + vfsz * 0.36), v_str, HORIZONTAL_ALIGNMENT_LEFT, -1, vfsz, Color(0.99, 0.88, 0.28, alpha))

func _draw_node_reward_icons(center: Vector2, rw: Dictionary, k: float, alpha: float, on_dark: bool) -> void:
	if rw.is_empty():
		return
	var icons_to_draw: Array[Texture2D] = []
	var draw_cnt := int(rw.get("drawCards", 0))
	for _i in range(mini(draw_cnt, 2)):
		var ct: Texture2D = _db().get_res_icon("card")
		if ct != null:
			icons_to_draw.append(ct)

	if int(rw.get("sanityGain", 0)) > 0:
		var st: Texture2D = _db().get_res_icon("sanity")
		if st != null:
			icons_to_draw.append(st)

	var rg: Dictionary = rw.get("resourcesGain", {})
	for rk in ["stamina", "psy", "trust", "opp", "clue", "hazard"]:
		if int(rg.get(rk, 0)) > 0:
			var rt: Texture2D = _db().get_res_icon(rk)
			if rt != null:
				icons_to_draw.append(rt)

	if icons_to_draw.is_empty():
		return
	var mod := Color(1.0, 1.0, 1.0, alpha) if not on_dark else Color(1.0, 1.0, 1.0, alpha)
	if icons_to_draw.size() == 1:
		var isz := 18.0 * k
		draw_texture_rect(icons_to_draw[0], Rect2(center - Vector2(isz * 0.5, isz * 0.5), Vector2(isz, isz)), false, mod)
	else:
		var isz2 := 13.8 * k
		var dx := 6.0 * k
		draw_texture_rect(icons_to_draw[0], Rect2(center + Vector2(-dx - isz2 * 0.5, -isz2 * 0.5), Vector2(isz2, isz2)), false, mod)
		draw_texture_rect(icons_to_draw[1], Rect2(center + Vector2(dx - isz2 * 0.5, -isz2 * 0.5), Vector2(isz2, isz2)), false, mod)

func _draw_ring_sector_marks(center: Vector2, r_outer: float, r_mid: float, r_core: float, k: float, mid_open: bool, core_open: bool) -> void:
	var fnt: Font = _db().font_bold
	if fnt == null:
		return
	var fsz := maxi(10, int(round(10.0 * k)))
	var marks := [
		{"lbl": "外环", "pt": center + Vector2(cos(deg_to_rad(-111.0)), sin(deg_to_rad(-111.0))) * r_outer, "fg": Color("#334155"), "bd": Color("#94A3B8")},
		{"lbl": "中环", "pt": center + Vector2(cos(deg_to_rad(-118.0)), sin(deg_to_rad(-118.0))) * r_mid, "fg": Color("#065F46") if mid_open else Color("#1D4ED8"), "bd": Color("#10B981") if mid_open else Color("#60A5FA")},
		{"lbl": "中枢", "pt": center + Vector2(cos(deg_to_rad(180.0)), sin(deg_to_rad(180.0))) * (r_core + 6.0 * k), "fg": Color("#065F46") if core_open else Color("#9F1239"), "bd": Color("#10B981") if core_open else Color("#FDA4AF")}
	]
	for mk in marks:
		var lbl := String(mk["lbl"])
		var pt: Vector2 = mk["pt"]
		var tw := fnt.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var pw := tw + 8.0 * k
		var ph := float(fsz) + 4.0 * k
		var rr := Rect2(pt.x - pw * 0.5, pt.y - ph * 0.5, pw, ph)
		_draw_rrect_filled(rr, ph * 0.48, Color("#F8FAFC", 0.92))
		_draw_rrect_stroke(rr, ph * 0.48, mk["bd"] as Color, 1.0)
		draw_string(fnt, Vector2(rr.position.x, rr.position.y + float(fsz) + 0.8 * k), lbl, HORIZONTAL_ALIGNMENT_CENTER, pw, fsz, mk["fg"] as Color)

func _draw_room_name_tag(node_pos: Vector2, radius: float, room_name: String, nid: String, k: float, state_kind: String, hovered: bool, is_opp_claimed: bool = false) -> void:
	# 渐进呈现：未探索迷雾房间仅在悬停时显示名称胶囊，主视野聚焦于已点亮与可探路前线房间
	if state_kind == "fog" and not hovered:
		return
	var fnt: Font = _db().font_bold
	if fnt == null:
		return
	var fsz := maxi(11, int(round((10.5 if (nid == "c_n" or nid == "c_s") else 11.2) * k)))
	var tw := fnt.get_string_size(room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var pw := tw + 10.0 * k
	var ph := float(fsz) + 5.0 * k

	var pill_rect := Rect2(node_pos.x - pw * 0.5, node_pos.y + radius + 2.5 * k, pw, ph)
	if nid == "o_n":
		pill_rect = Rect2(node_pos.x - pw * 0.5, node_pos.y - radius - ph - 2.8 * k, pw, ph)
	elif nid == "m_n":
		pill_rect = Rect2(node_pos.x + radius + 5.5 * k, node_pos.y - ph * 0.5 - 1.5 * k, pw, ph)
	elif nid == "c_n":
		pill_rect = Rect2(node_pos.x - pw * 0.5, node_pos.y + radius + 1.2 * k, pw, ph)
	elif nid == "c_s":
		pill_rect = Rect2(node_pos.x - pw * 0.5, node_pos.y + radius + 1.0 * k, pw, ph)
	elif nid == "m_s":
		pill_rect = Rect2(node_pos.x + radius + 5.5 * k, node_pos.y + 3.5 * k, pw, ph)

	var bg_col := Color("#FFFFFF", 0.95)
	var fg_col := Color("#181B20")
	var bd_col := Color("#10B981", 0.90)

	if state_kind == "claimed":
		if is_opp_claimed:
			bg_col = Color("#7C2D12", 0.94)
			fg_col = Color("#FFF7ED")
			bd_col = Color("#FB923C", 0.92)
		elif _two_player or _has_any_opp_node():
			bg_col = Color("#1E3A8A", 0.94)
			fg_col = Color("#EFF6FF")
			bd_col = Color("#60A5FA", 0.92)
		else:
			bg_col = Color("#181C24", 0.92)
			fg_col = Color("#F8FAFC")
			bd_col = Color("#64748B", 0.80)
	elif state_kind == "std_scout":
		bg_col = Color("#78350F", 0.95) if hovered else Color("#FFFBEB", 0.97)
		fg_col = Color("#FFFFFF") if hovered else Color("#92400E")
		bd_col = Color("#F59E0B")
	elif state_kind == "frontier":
		bg_col = Color("#064E3B", 0.94) if hovered else Color("#FFFFFF", 0.96)
		fg_col = Color("#FFFFFF") if hovered else Color("#064E3B")
		bd_col = Color("#10B981")
	elif state_kind == "frontier_quiet":
		bg_col = Color("#1E293B", 0.90) if hovered else Color("#F8FAFC", 0.92)
		fg_col = Color("#F8FAFC") if hovered else Color("#334155")
		bd_col = Color("#94A3B8", 0.85)
	else:
		bg_col = Color("#E2E8F0", 0.65) if not hovered else Color("#181C24", 0.90)
		fg_col = Color("#64748B", 0.78) if not hovered else Color("#F1F5F9")
		bd_col = Color("#CBD5E1", 0.55)

	_draw_rrect_filled(pill_rect, ph * 0.45, bg_col)
	_draw_rrect_stroke(pill_rect, ph * 0.45, bd_col, 1.0)
	draw_string(fnt, Vector2(pill_rect.position.x + 4.2 * k, pill_rect.position.y + float(fsz) + 1.0 * k), room_name, HORIZONTAL_ALIGNMENT_LEFT, pw, fsz, fg_col)

func _draw_hovered_node_inspector(nd: Dictionary, is_frontier: bool) -> void:
	if _db().font_bold == null or _db().font_sans == null:
		return

	var nid := String(nd.get("id", ""))
	var room_name := String(nd.get("name", nid))
	var ring_num := int(nd.get("ring", 1))
	var ring_label := "中枢" if ring_num == 3 else ("中环" if ring_num == 2 else "外环")
	var req_auth := _get_ring_req_authority(ring_num)
	var san_pen := _compute_sanity_penalty(nd)
	var vp_num := int(nd.get("vp", 0))
	var rw_text := _describe_reward_short(nd.get("reward", {}))
	var owner_id := _normalize_pid(String(_node_owners.get(nid, "")))

	var lines: Array[String] = []
	if nd.has("isStartAnchor"):
		lines.append("起始病房 · " + ring_label)
	else:
		if owner_id != "":
			var who_txt := "我方已点亮" if owner_id == _local_pid else "对手已点亮"
			lines.append(who_txt + " · " + ring_label)
		elif is_frontier:
			lines.append("可点亮 · 需权限 " + str(req_auth))
			if san_pen > 0:
				lines.append("越权扣除理智 -" + str(san_pen))
			else:
				lines.append("权限已满足，不扣理智")
		else:
			lines.append("未连通 · 需先点亮相邻房间")

		if rw_text != "":
			lines.append("即时收获 " + rw_text)
		if vp_num > 0:
			lines.append("因果力 +" + str(vp_num))

	var box_w := 192.0
	for ln in lines:
		var lw := _db().font_sans.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0
		box_w = maxf(box_w, lw)
	if not _active_outside_ids.is_empty():
		box_w = minf(box_w, 194.0)
	var box_h := 34.0 + float(lines.size()) * 16.5

	var npos := _node_local_pos(nd)
	var box_pos := Vector2(maxf(8.0, size.x - box_w - 8.0), 10.0) if (_two_player or _has_any_opp_node()) else Vector2(8.0, 10.0)
	if not _active_outside_ids.is_empty():
		var prefer_right := npos.x < size.x * 0.5
		var bx_in := maxf(8.0, size.x - box_w - 8.0) if prefer_right else 8.0
		var top_lim_in := 152.0
		var bot_lim_in := maxf(top_lim_in, size.y - 118.0 - box_h)
		var by_in := clampf((top_lim_in + bot_lim_in) * 0.5, top_lim_in, maxf(top_lim_in, size.y - box_h - 12.0))
		box_pos = Vector2(bx_in, by_in)
	elif npos.distance_to(box_pos + Vector2(box_w, box_h) * 0.5) < box_w * 0.58:
		box_pos.x = 10.0 if box_pos.x > 40.0 else maxf(10.0, size.x - box_w - 10.0)

	var rect := Rect2(box_pos, Vector2(box_w, box_h))
	_draw_rrect_filled(Rect2(rect.position + Vector2(2.0, 4.0), rect.size), 8.0, Color(0, 0, 0, 0.24))
	_draw_rrect_filled(rect, 8.0, Color("#161A22", 0.96))
	_draw_rrect_stroke(rect, 8.0, Color("#10B981") if is_frontier else Color("#64748B"), 1.3)
	_draw_rrect_filled(Rect2(rect.position.x + 2.0, rect.position.y + 1.5, rect.size.x - 4.0, 3.0), 2.0, RING_STROKE.get(ring_num, Color("#3B82B6")))

	draw_string(_db().font_bold, rect.position + Vector2(10.0, 21.5), room_name, HORIZONTAL_ALIGNMENT_LEFT, box_w - 20.0, 13, Color("#F8FAFC"))

	for i in range(lines.size()):
		var l_col := Color("#CBD5E1")
		if lines[i].find("扣除理智") >= 0:
			l_col = Color("#FDA4AF")
		elif lines[i].find("对手已点亮") >= 0:
			l_col = Color("#FDBA74")
		elif lines[i].find("我方已点亮") >= 0:
			l_col = Color("#93C5FD")
		elif lines[i].find("可点亮") >= 0 or lines[i].find("即时收获") >= 0:
			l_col = Color("#6EE7B7")
		elif lines[i].find("因果力") >= 0:
			l_col = Color("#FDE047")
		draw_string(_db().font_sans, rect.position + Vector2(10.0, 40.0 + float(i) * 17.5), lines[i], HORIZONTAL_ALIGNMENT_LEFT, box_w - 16.0, 11, l_col)

func _describe_reward_short(rw: Dictionary) -> String:
	if rw.is_empty():
		return ""
	var items: Array[String] = []
	var dc := int(rw.get("drawCards", 0))
	if dc > 0:
		items.append("摸牌 +" + str(dc))
	var sg := int(rw.get("sanityGain", 0))
	if sg > 0:
		items.append("理智 +" + str(sg))
	var bg := int(rw.get("bondGain", 0))
	if bg > 0:
		items.append("羁绊 +" + str(bg))
	var rg: Dictionary = rw.get("resourcesGain", {})
	for rk in rg.keys():
		var amt := int(rg[rk])
		if amt > 0:
			items.append(_db().res_label(String(rk)) + " +" + str(amt))
	return "  ".join(items)

# ==================== 基础几何绘制辅助 ====================

func _draw_dashed_line(from_pt: Vector2, to_pt: Vector2, col: Color, width: float, dash_len: float, gap_len: float) -> void:
	var total := from_pt.distance_to(to_pt)
	if total <= 0.5:
		return
	var dir := (to_pt - from_pt) / total
	var d := 0.0
	var step := maxf(2.0, dash_len + gap_len)
	while d < total:
		var d_end := minf(d + dash_len, total)
		draw_line(from_pt + dir * d, from_pt + dir * d_end, col, width, true)
		d += step

func _draw_animated_dashed_line(from_pt: Vector2, to_pt: Vector2, col: Color, width: float, dash_len: float, gap_len: float, offset_px: float) -> void:
	var total := from_pt.distance_to(to_pt)
	if total <= 0.5:
		return
	var dir := (to_pt - from_pt) / total
	var step := maxf(3.0, dash_len + gap_len)
	var d := -fmod(offset_px, step)
	while d < total:
		var s0 := maxf(0.0, d)
		var s1 := minf(total, d + dash_len)
		if s1 > s0:
			draw_line(from_pt + dir * s0, from_pt + dir * s1, col, width, true)
		d += step

func _draw_dashed_circle(center: Vector2, radius: float, col: Color, width: float, dash_count: int) -> void:
	var step_ang := TAU / float(maxi(8, dash_count))
	for i in range(dash_count):
		var a0 := float(i) * step_ang
		var a1 := a0 + step_ang * 0.56
		draw_arc(center, radius, a0, a1, 5, col, width, true)

func _draw_rrect_filled(rect: Rect2, radius: float, col: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)

func _draw_rrect_stroke(rect: Rect2, radius: float, col: Color, width: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(maxi(1, int(round(width))))
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)


# ==================== 四角卫星位：切角暗房黑白银盐相纸（院外真实坐标） ====================

func _build_chamfer_points(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := clampf(cut, 0.0, minf(rect.size.x, rect.size.y) * 0.45)
	return PackedVector2Array([
		Vector2(rect.position.x + c, rect.position.y),
		Vector2(rect.end.x - c, rect.position.y),
		Vector2(rect.end.x, rect.position.y + c),
		Vector2(rect.end.x, rect.end.y - c),
		Vector2(rect.end.x - c, rect.end.y),
		Vector2(rect.position.x + c, rect.end.y),
		Vector2(rect.position.x, rect.end.y - c),
		Vector2(rect.position.x, rect.position.y + c)
	])


func _draw_chamfer_rect(rect: Rect2, cut: float, fill_col: Color, stroke_col: Color, stroke_w: float, dashed: bool = false) -> void:
	var pts := _build_chamfer_points(rect, cut)
	if fill_col.a > 0.001:
		draw_colored_polygon(pts, fill_col)
	if stroke_col.a > 0.001 and stroke_w > 0.05:
		if dashed:
			for i in range(pts.size()):
				var p0 := pts[i]
				var p1 := pts[(i + 1) % pts.size()]
				_draw_dashed_line(p0, p1, stroke_col, stroke_w, 4.5, 3.5)
		else:
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, stroke_col, stroke_w, true)


func _draw_surgical_paperclip(card_rect: Rect2, on_left: bool, alpha: float) -> void:
	var cy := card_rect.position.y + 25.0
	var dir_x := 1.0 if on_left else -1.0
	var edge_x := card_rect.position.x if on_left else card_rect.end.x
	var outer_x := edge_x - 5.2 * dir_x
	var inner_x := edge_x + 8.2 * dir_x
	var mid_x := edge_x + 4.2 * dir_x
	var sh_col := Color(0.04, 0.06, 0.10, 0.24 * alpha)
	var rim_col := Color("#0F172A", 0.52 * alpha)
	var steel_col := Color("#B4C0CE", 0.98 * alpha)
	var hi_col := Color("#FFFFFF", 0.90 * alpha)

	var pts := PackedVector2Array([
		Vector2(mid_x, cy - 4.5),
		Vector2(inner_x, cy - 4.5),
		Vector2(inner_x, cy + 6.2),
		Vector2(outer_x, cy + 6.2),
		Vector2(outer_x, cy - 8.2),
		Vector2(inner_x + 2.8 * dir_x, cy - 8.2),
		Vector2(inner_x + 2.8 * dir_x, cy + 2.2)
	])
	var sh_pts := PackedVector2Array()
	for p in pts:
		sh_pts.append(p + Vector2(1.0, 1.6))
	draw_polyline(sh_pts, sh_col, 2.4, true)
	draw_polyline(pts, rim_col, 2.8, true)
	draw_polyline(pts, steel_col, 1.75, true)
	draw_line(pts[3] + Vector2(0.0, -0.5), pts[4] + Vector2(0.0, 0.5), hi_col, 1.0, true)


func _draw_vector_padlock(center: Vector2, col: Color) -> void:
	draw_arc(center + Vector2(0.0, -2.6), 3.4, PI, TAU, 12, col, 1.5, true)
	var body_r := Rect2(center.x - 5.2, center.y - 2.2, 10.4, 7.8)
	_draw_rrect_filled(body_r, 2.0, col)
	draw_circle(center + Vector2(0.0, 1.5), 1.2, Color("#F1F5F9"))


func _extract_single_micro_reward(rw: Dictionary) -> Dictionary:
	if rw.is_empty():
		return {}
	if int(rw.get("sanityGain", 0)) > 0:
		return {"icon_key": "sanity", "text": "+" + str(int(rw["sanityGain"])), "col": Color("#0D9488")}
	if int(rw.get("bondGain", 0)) > 0:
		return {"icon_key": "bond", "text": "+" + str(int(rw["bondGain"])), "col": Color("#DB2777")}
	var rg: Dictionary = rw.get("resourcesGain", {})
	for rk in ["stamina", "psy", "trust", "opp", "clue", "hazard"]:
		if int(rg.get(rk, 0)) > 0:
			return {"icon_key": rk, "text": "+" + str(int(rg[rk])), "col": _db().res_color(rk)}
	return {}


func _draw_outside_motif_scene(win_r: Rect2, motif: String, accent: Color, mode_state: String) -> void:
	# mode_state: "fog" (未显影银盐灰) | "ready" (石板半显影) | "developed" (破晓微光显影成片)
	var sky_col := Color("#CED7E2", 0.72)
	var glow_col := Color("#DDE5EE", 0.30)
	var sil_far := Color("#9AA7B8", 0.52)
	var sil_near := Color("#7B899B", 0.62)
	var detail_col := Color("#B8C4D2", 0.65)

	if mode_state == "ready":
		sky_col = Color("#C9D6E4", 0.94)
		glow_col = Color(accent.r, accent.g, accent.b, 0.22)
		sil_far = Color("#475569", 0.78)
		sil_near = Color("#1E293B", 0.90)
		detail_col = Color("#E2E8F0", 0.85)
	elif mode_state == "developed":
		sky_col = Color("#162130").lerp(accent, 0.24)
		glow_col = Color(accent.r, accent.g, accent.b, 0.56)
		sil_far = Color("#243346").lerp(accent, 0.16)
		sil_near = Color("#0F1724")
		detail_col = accent.lightened(0.32)

	_draw_chamfer_rect(win_r, 4.0, sky_col, Color.TRANSPARENT, 0.0)

	var x0 := win_r.position.x
	var y0 := win_r.position.y
	var ww := win_r.size.x
	var wh := win_r.size.y
	var y_bot := win_r.end.y

	# 天际破晓柔光层
	draw_rect(Rect2(x0 + 2.0, y0 + wh * 0.36, ww - 4.0, wh * 0.42), Color(glow_col.r, glow_col.g, glow_col.b, glow_col.a * 0.55), true)

	match motif:
		"bridge":
			# 忘忧大桥：月亮河水面金波、主斜拉桥塔、扇形钢索与东桥头临街旧楼
			draw_rect(Rect2(x0 + 1.0, y0 + wh * 0.68, ww - 2.0, wh * 0.32 - 1.0), sil_far.darkened(0.12), true)
			var tower_x := x0 + ww * 0.60
			var deck_y := y0 + wh * 0.60
			for ci in range(5):
				var tx_l := tower_x - 12.0 - float(ci) * 12.5
				var tx_r := tower_x + 10.0 + float(ci) * 10.5
				var ty_t := y0 + 9.0 + float(ci) * 2.2
				if tx_l > x0 + 4.0:
					draw_line(Vector2(tower_x, ty_t), Vector2(tx_l, deck_y), detail_col, 1.0, true)
				if tx_r < x0 + ww - 4.0:
					draw_line(Vector2(tower_x, ty_t), Vector2(tx_r, deck_y), detail_col, 1.0, true)
			draw_rect(Rect2(tower_x - 2.2, y0 + 7.0, 4.4, wh * 0.72), sil_near, true)
			draw_rect(Rect2(x0 + 1.0, deck_y, ww - 2.0, 3.2), sil_near, true)
			draw_rect(Rect2(x0 + ww - 24.0, deck_y - 13.0, 18.0, 13.0), sil_far, true)
			for wi in range(4):
				var wx := x0 + 20.0 + float(wi) * 26.0
				draw_line(Vector2(wx, y0 + wh * 0.78 + float(wi % 2) * 4.0), Vector2(wx + 13.0, y0 + wh * 0.78 + float(wi % 2) * 4.0), detail_col, 1.1, true)

		"customs":
			# 月庭海关：高耸拱形海关廊柱闸门、远港薄雾与穹顶斜落天光束
			if mode_state != "fog":
				var beam := PackedVector2Array([
					Vector2(x0 + ww * 0.68, y0 + 1.0),
					Vector2(x0 + ww * 0.84, y0 + 1.0),
					Vector2(x0 + ww * 0.52, y_bot - 1.0),
					Vector2(x0 + ww * 0.30, y_bot - 1.0)
				])
				draw_colored_polygon(beam, Color(detail_col.r, detail_col.g, detail_col.b, 0.24 if mode_state == "developed" else 0.12))
			draw_rect(Rect2(x0 + 1.0, y_bot - 9.0, ww - 2.0, 8.0), sil_near, true)
			for pi in range(3):
				var px := x0 + 34.0 + float(pi) * 28.0
				draw_rect(Rect2(px, y0 + 12.0, 6.5, wh - 20.0), sil_near, true)
				if pi < 2:
					draw_arc(Vector2(px + 17.2, y0 + 18.0), 10.8, PI, TAU, 14, sil_near, 3.5, true)
			draw_rect(Rect2(x0 + 28.0, y0 + 8.0, 72.0, 4.5), sil_far, true)

		"bonfire":
			# 阡陵城：苍茫旷野地平线、残垣与迁徙营帐、夜风中跃动的暗红篝火与火星
			var hill := PackedVector2Array([
				Vector2(x0 + 1.0, y_bot - 1.0),
				Vector2(x0 + 1.0, y0 + wh * 0.66),
				Vector2(x0 + ww * 0.36, y0 + wh * 0.58),
				Vector2(x0 + ww * 0.72, y0 + wh * 0.64),
				Vector2(x0 + ww - 1.0, y0 + wh * 0.56),
				Vector2(x0 + ww - 1.0, y_bot - 1.0)
			])
			draw_colored_polygon(hill, sil_near)
			var tent := PackedVector2Array([
				Vector2(x0 + 34.0, y0 + wh * 0.62),
				Vector2(x0 + 45.0, y0 + wh * 0.44),
				Vector2(x0 + 56.0, y0 + wh * 0.62)
			])
			draw_colored_polygon(tent, sil_far)
			var fx := x0 + ww * 0.62
			var fy := y0 + wh * 0.64
			if mode_state == "developed":
				draw_circle(Vector2(fx, fy - 4.0), 11.0, Color(accent.r, accent.g, accent.b, 0.30))
			var flame := PackedVector2Array([
				Vector2(fx - 5.5, fy + 1.0),
				Vector2(fx - 2.0, fy - 10.5),
				Vector2(fx + 1.2, fy - 5.0),
				Vector2(fx + 3.8, fy - 12.5),
				Vector2(fx + 6.0, fy + 1.0)
			])
			draw_colored_polygon(flame, detail_col if mode_state != "fog" else sil_far)
			for si in range(3):
				draw_circle(Vector2(fx + 4.0 + float(si) * 4.5, fy - 14.0 - float(si) * 3.8), 1.1, detail_col)

		"rooftop":
			# 朝海大厦：脚下层叠中心城区摩天楼海、单轨弧线与近景高空天台护栏避雷针
			var b_heights := [16.0, 24.0, 19.0, 29.0, 21.0, 15.0]
			for bi in range(b_heights.size()):
				var bx := x0 + 14.0 + float(bi) * 20.0
				var bh := float(b_heights[bi])
				draw_rect(Rect2(bx, y_bot - bh, 15.0, bh - 1.0), sil_far, true)
			draw_line(Vector2(x0 + ww * 0.74, y0 + 6.0), Vector2(x0 + ww * 0.74, y_bot - 2.0), sil_near, 2.0, true)
			draw_rect(Rect2(x0 + 1.0, y_bot - 9.0, ww * 0.56, 8.0), sil_near, true)
			draw_line(Vector2(x0 + 4.0, y_bot - 16.0), Vector2(x0 + ww * 0.56, y_bot - 16.0), sil_near, 1.4, true)
			for ri in range(5):
				var rx := x0 + 10.0 + float(ri) * 15.0
				draw_line(Vector2(rx, y_bot - 16.0), Vector2(rx, y_bot - 9.0), sil_near, 1.2, true)
			draw_arc(Vector2(x0 + ww * 0.65, y_bot + 16.0), 34.0, -PI * 0.78, -PI * 0.25, 16, detail_col, 1.2, true)

		"apartment":
			# 白夜花园：都市住宅高楼群与二十八层唯一亮起暖橘色灯光的小窗
			var apts := [
				Rect2(x0 + 16.0, y0 + 24.0, 22.0, wh - 25.0),
				Rect2(x0 + 42.0, y0 + 17.0, 26.0, wh - 18.0),
				Rect2(x0 + 73.0, y0 + 10.0, 30.0, wh - 11.0),
				Rect2(x0 + 107.0, y0 + 21.0, 21.0, wh - 22.0)
			]
			for ai in range(apts.size()):
				draw_rect(apts[ai], sil_near if ai == 2 else sil_far, true)
			var win_pt := Vector2(x0 + 84.0, y0 + 16.0)
			if mode_state == "developed":
				draw_circle(win_pt + Vector2(3.5, 2.5), 9.5, Color("#FBBF24", 0.34))
			draw_rect(Rect2(win_pt, Vector2(7.0, 5.0)), Color("#FDE047") if mode_state == "developed" else detail_col, true)

		"ridge":
			# 梧桐岭：双层陡峭山脊线、林间青绿山雾、带刺围栏缺口与斜落夏夜细雨
			var ridge_far_fill := Color("#2D524A") if mode_state == "developed" else sil_far
			var ridge_near_fill := Color("#122623") if mode_state == "developed" else sil_near
			if mode_state == "developed":
				draw_rect(Rect2(x0 + 2.0, y0 + wh * 0.22, ww - 4.0, wh * 0.42), Color("#5E9E7E", 0.32), true)
			var m_far := PackedVector2Array([
				Vector2(x0 + 1.0, y_bot - 1.0),
				Vector2(x0 + 1.0, y0 + wh * 0.58),
				Vector2(x0 + ww * 0.34, y0 + wh * 0.30),
				Vector2(x0 + ww * 0.68, y0 + wh * 0.48),
				Vector2(x0 + ww - 1.0, y0 + wh * 0.26),
				Vector2(x0 + ww - 1.0, y_bot - 1.0)
			])
			draw_colored_polygon(m_far, ridge_far_fill)
			if mode_state == "developed":
				draw_polyline(PackedVector2Array([m_far[1], m_far[2], m_far[3], m_far[4]]), Color("#A7F3D0", 0.52), 1.25, true)
				draw_rect(Rect2(x0 + 2.0, y0 + wh * 0.46, ww - 4.0, wh * 0.18), Color("#6EE7B7", 0.18), true)
			var m_near := PackedVector2Array([
				Vector2(x0 + 1.0, y_bot - 1.0),
				Vector2(x0 + 1.0, y0 + wh * 0.72),
				Vector2(x0 + ww * 0.22, y0 + wh * 0.54),
				Vector2(x0 + ww * 0.56, y0 + wh * 0.42),
				Vector2(x0 + ww - 1.0, y0 + wh * 0.66),
				Vector2(x0 + ww - 1.0, y_bot - 1.0)
			])
			draw_colored_polygon(m_near, ridge_near_fill)
			if mode_state == "developed":
				draw_polyline(PackedVector2Array([m_near[1], m_near[2], m_near[3], m_near[4]]), Color("#86EFAC", 0.64), 1.3, true)
			var rain_c := Color("#D1FAE5", 0.72) if mode_state == "developed" else Color(detail_col.r, detail_col.g, detail_col.b, 0.48)
			for ri in range(5):
				var rx2 := x0 + 24.0 + float(ri) * 23.0
				draw_line(Vector2(rx2 + 5.5, y0 + 7.0), Vector2(rx2, y0 + 24.0), rain_c, 1.05, true)
			draw_line(Vector2(x0 + ww * 0.72, y_bot - 19.0), Vector2(x0 + ww * 0.74, y_bot - 2.0), Color("#E2E8F0", 0.78) if mode_state == "developed" else ridge_near_fill, 1.8, true)
			draw_line(Vector2(x0 + ww * 0.73, y_bot - 14.0), Vector2(x0 + ww - 4.0, y_bot - 17.0), Color("#F8FAFC", 0.72) if mode_state == "developed" else detail_col, 1.05, true)

		"pier":
			# 星落码头：静谧夜海、左侧延伸木栈桥、停泊跨海轮渡与裂云碎星
			var sea_y := y0 + wh * 0.66
			draw_rect(Rect2(x0 + 1.0, sea_y, ww - 2.0, y_bot - sea_y - 1.0), sil_far.darkened(0.14), true)
			draw_rect(Rect2(x0 + 2.0, sea_y - 3.5, 48.0, 3.5), sil_near, true)
			for pi2 in range(3):
				var px2 := x0 + 12.0 + float(pi2) * 15.0
				draw_rect(Rect2(px2, sea_y - 6.0, 2.6, 12.0), sil_near, true)
			var boat_x := x0 + 72.0
			var hull := PackedVector2Array([
				Vector2(boat_x, sea_y - 2.0),
				Vector2(boat_x + 34.0, sea_y - 2.0),
				Vector2(boat_x + 29.0, sea_y + 3.5),
				Vector2(boat_x + 4.0, sea_y + 3.5)
			])
			draw_colored_polygon(hull, sil_near)
			draw_rect(Rect2(boat_x + 8.0, sea_y - 8.5, 16.0, 6.5), sil_near, true)
			var stars := [Vector2(0.58, 0.22), Vector2(0.70, 0.16), Vector2(0.81, 0.26), Vector2(0.65, 0.32)]
			for st_v in stars:
				draw_circle(Vector2(x0 + ww * st_v.x, y0 + wh * st_v.y), 1.35, detail_col)

		"orphanage":
			# 七彩之家：温和低矮坡顶屋檐、门框夏夜风铃与静水边两只小纸船
			var eave := PackedVector2Array([
				Vector2(x0 + 1.0, y0 + 4.0),
				Vector2(x0 + ww * 0.62, y0 + 4.0),
				Vector2(x0 + ww * 0.44, y0 + 18.0),
				Vector2(x0 + 1.0, y0 + 22.0)
			])
			draw_colored_polygon(eave, sil_far)
			var chime_x := x0 + ww * 0.42
			draw_line(Vector2(chime_x, y0 + 17.0), Vector2(chime_x, y0 + 26.0), detail_col, 1.1, true)
			draw_circle(Vector2(chime_x, y0 + 27.5), 2.8, detail_col)
			draw_line(Vector2(chime_x, y0 + 30.0), Vector2(chime_x + 2.0, y0 + 37.0), detail_col, 1.1, true)
			draw_rect(Rect2(x0 + 1.0, y_bot - 10.0, ww - 2.0, 9.0), sil_near, true)
			for bi2 in range(2):
				var bx2 := x0 + 74.0 + float(bi2) * 24.0
				var by2 := y_bot - 10.0
				var boat_p := PackedVector2Array([
					Vector2(bx2, by2 - 3.5),
					Vector2(bx2 + 7.0, by2 - 9.0),
					Vector2(bx2 + 14.0, by2 - 3.5),
					Vector2(bx2 + 11.0, by2),
					Vector2(bx2 + 3.0, by2)
				])
				draw_colored_polygon(boat_p, detail_col if mode_state != "fog" else sil_far)


func _draw_outside_photo_nodes(disc_center: Vector2, k: float) -> void:
	var fnt_b: Font = _db().font_bold
	var fnt_n: Font = _db().font_num
	if fnt_b == null or fnt_n == null:
		return

	var multi_visual := _two_player or _has_any_opp_node()
	var slow_pulse := 0.5 + 0.5 * sin(_anim_time * (TAU / 3.2))
	var fast_pulse := 0.5 + 0.5 * sin(_anim_time * 4.4)
	var arc_r := 181.0 * k

	for slot_idx in range(mini(4, _active_outside_ids.size())):
		var oid := _active_outside_ids[slot_idx]
		if not _outside_defs_by_id.has(oid):
			continue
		var nd: Dictionary = _outside_defs_by_id[oid]
		var st: Dictionary = _outside_status_by_id.get(oid, {})
		var base_rect := _get_outside_slot_rect(slot_idx)
		var on_left := (slot_idx == 0 or slot_idx == 1)
		var is_hov := (_hovered_node_id == oid)
		var is_sel_target := _selectable_set.has(oid)

		var raw_owner := String(_outside_owners.get(oid, st.get("owner_id", "")))
		var owner_pal := _owner_palette(raw_owner)
		var has_owner := not owner_pal.is_empty()
		var is_opp_owner := bool(owner_pal.get("is_opp", false))
		var can_explore := (not has_owner) and (bool(st.get("can_explore", false)) or is_sel_target)
		var tag_met := bool(st.get("tag_met", false))
		var clue_met := bool(st.get("clue_met", false))

		# 1. 底层硫酸图纸极淡罗盘远眺方位准星刻度（零走廊连线，明确传达高墙之外）
		var inner_corner := Vector2(
			base_rect.end.x if on_left else base_rect.position.x,
			base_rect.end.y if (slot_idx == 0 or slot_idx == 2) else base_rect.position.y
		)
		var dir_out := (inner_corner - disc_center).normalized()
		var tick_p0 := disc_center + dir_out * (arc_r + 12.0 * k)
		var tick_p1 := tick_p0 + dir_out * 18.0
		var compass_col := Color("#64748B", 0.24)
		draw_line(tick_p0, tick_p1, compass_col, 1.1, true)
		var perp := Vector2(-dir_out.y, dir_out.x)
		draw_line(tick_p0 + dir_out * 9.0 - perp * 3.5, tick_p0 + dir_out * 9.0 + perp * 3.5, compass_col, 1.0, true)

		# 2. 相纸外框尺寸、阴影与三态边框材质
		var card_r := base_rect
		if not has_owner and not can_explore:
			# 状态 1：0.97x 内敛平贴图纸，零投影退居背景
			var shrink := Vector2(base_rect.size.x * 0.015, base_rect.size.y * 0.015)
			card_r = Rect2(base_rect.position + shrink, base_rect.size - shrink * 2.0)

		var paper_fill := Color("#E4E9F0", 0.76) if not is_hov else Color("#EDF1F6", 0.90)
		var paper_stroke := Color("#94A3B8", 0.56) if not is_hov else Color("#64748B", 0.80)
		var stroke_w := 1.2
		var use_dashed := true
		var scene_mode := "fog"

		if has_owner:
			scene_mode = "developed"
			use_dashed = false
			stroke_w = 2.1
			var om: Color = owner_pal["main"]
			var ob: Color = owner_pal["bright"]
			_draw_chamfer_rect(Rect2(card_r.position + Vector2(1.2, 2.6), card_r.size), 6.5, Color(0.04, 0.07, 0.12, 0.18), Color.TRANSPARENT, 0.0)
			if multi_visual:
				paper_fill = Color("#FFF7ED") if is_opp_owner else Color("#EFF6FF")
			else:
				paper_fill = Color("#F8FAFC")
			paper_stroke = ob if is_hov else om

			if is_opp_owner and multi_visual and _last_opp_nid == oid:
				var glow_r := card_r.grow(3.5 + fast_pulse * 1.8)
				_draw_chamfer_rect(glow_r, 8.0, Color.TRANSPARENT, Color("#FB923C", 0.68 + 0.25 * fast_pulse), 2.0, true)

		elif can_explore:
			scene_mode = "ready"
			use_dashed = false
			stroke_w = 1.9
			paper_fill = Color("#F8FAFC")
			paper_stroke = Color("#3B82B6") if (is_hov or is_sel_target) else Color("#286684")
			_draw_chamfer_rect(Rect2(card_r.position + Vector2(1.0, 2.2), card_r.size), 6.5, Color(0.04, 0.07, 0.12, 0.16), Color.TRANSPARENT, 0.0)
			# 克制的 3.2 秒慢周期冷青微光边（严格低于院内翠绿声呐波纹权重）
			var breath_a := (0.44 if (is_hov or is_sel_target) else (0.16 + 0.24 * slow_pulse))
			_draw_chamfer_rect(card_r.grow(2.4), 7.5, Color.TRANSPARENT, Color("#286684", breath_a), 2.4, false)

		_draw_chamfer_rect(card_r, 6.5, paper_fill, paper_stroke, stroke_w, use_dashed)

		# 3. 上半部暗房取景窗与原著零文字实景剪影
		var pad := 4.5
		var win_h := card_r.size.y * 0.565
		var win_r := Rect2(card_r.position.x + pad, card_r.position.y + pad, card_r.size.x - pad * 2.0, win_h)
		var accent_col := Color(String(nd.get("accentColor", "#58B2B8")))
		var motif_key := String(nd.get("motif", "bridge"))
		_draw_outside_motif_scene(win_r, motif_key, accent_col, scene_mode)
		_draw_chamfer_rect(win_r, 4.0, Color.TRANSPARENT, Color("#475569", 0.35) if scene_mode != "fog" else Color("#94A3B8", 0.35), 1.0, false)

		if _outside_expose_flashes.has(oid):
			var fl := clampf(float(_outside_expose_flashes[oid]), 0.0, 1.0)
			_draw_chamfer_rect(win_r, 4.0, Color(1.0, 1.0, 1.0, fl * 0.78), Color("#FDE047", fl * 0.85), 1.6, false)

		# 4. 外缘手术不锈钢回形针
		_draw_surgical_paperclip(card_r, on_left, 1.0 if (has_owner or can_explore or is_hov) else 0.72)

		# 5. 极简原生四要素排版（死守图文分离红线：零解释文字、零括号备注）
		var node_name := String(nd.get("name", oid))
		var vp_val := int(nd.get("vp", 2))
		var req_tag := String(nd.get("reqTag", "outside"))
		var req_cnt := int(nd.get("reqCount", 3))
		var clue_cost := int(nd.get("clueCost", 6))

		# (a) 左上角原著纯地名（3~4 字）
		var nm_fsz := 13
		var nm_w := fnt_b.get_string_size(node_name, HORIZONTAL_ALIGNMENT_LEFT, -1, nm_fsz).x
		var nm_pill := Rect2(win_r.position.x + 3.5, win_r.position.y + 3.0, nm_w + 10.0, 19.0)
		var nm_bg := Color("#0F172A", 0.74) if has_owner else (Color("#FFFFFF", 0.90) if can_explore else Color("#E2E8F0", 0.78))
		var nm_fg := Color("#F8FAFC") if has_owner else (Color("#0F172A") if can_explore else Color("#334155", 0.88))
		_draw_rrect_filled(nm_pill, 5.0, nm_bg)
		draw_string(fnt_b, Vector2(nm_pill.position.x + 5.0, nm_pill.position.y + 14.2), node_name, HORIZONTAL_ALIGNMENT_LEFT, nm_w + 4.0, nm_fsz, nm_fg)

		# (b) 右上角常驻因果力切角章（✦ +2 / +3）
		var vp_rect := Rect2(win_r.end.x - 41.5, win_r.position.y + 3.0, 38.0, 19.5)
		var vp_fill := Color("#475569", 0.58)
		var vp_bd := Color("#CBD5E1", 0.60)
		var vp_fg := Color("#F1F5F9", 0.82)
		if has_owner:
			vp_fill = owner_pal.get("dark", Color("#1E3A8A")) as Color
			vp_bd = Color("#FBBF24")
			vp_fg = Color("#FEF08A")
		elif can_explore:
			vp_fill = Color("#141923", 0.94)
			vp_bd = Color("#FBBF24")
			vp_fg = Color("#FDE047")
		GameDBType.draw_octagon_badge(self, vp_rect, vp_fill, vp_bd, 1.3)
		var karma_ic: Texture2D = _db().get_res_icon("karma")
		if karma_ic != null:
			draw_texture_rect(karma_ic, Rect2(vp_rect.position.x + 3.5, vp_rect.position.y + 3.8, 12.0, 12.0), false, Color(1, 1, 1, 1.0 if (has_owner or can_explore) else 0.72))
		draw_string(fnt_n, Vector2(vp_rect.position.x + 15.5, vp_rect.position.y + 14.5), "+" + str(vp_val), HORIZONTAL_ALIGNMENT_CENTER, 21.0, 12, vp_fg)

		# (c) 左下角单一前置精神标志胶囊
		var t_col := GameDBType.tag_color(req_tag)
		var t_ic: Texture2D = _db().get_tag_icon(req_tag)
		if has_owner:
			# 已归档态：收起门槛数字，仅留安静的 17px 圆形精神标志微印
			var badge_c := Vector2(win_r.position.x + 12.5, win_r.end.y - 11.5)
			draw_circle(badge_c, 8.5, Color("#0F172A", 0.72))
			draw_arc(badge_c, 8.5, 0.0, TAU, 20, t_col.lightened(0.18), 1.3, true)
			if t_ic != null:
				draw_texture_rect(t_ic, Rect2(badge_c - Vector2(6.2, 6.2), Vector2(12.4, 12.4)), false)
		else:
			var req_pill := Rect2(win_r.position.x + 3.5, win_r.end.y - 22.5, 61.0, 19.5)
			var rp_bg := Color("#DCFCE7", 0.92) if tag_met else Color("#FFE4E6", 0.88)
			var rp_bd := Color("#059669", 0.62) if tag_met else Color("#BE123C", 0.48)
			var sym_str := "✓" if tag_met else "✕"
			var sym_col := Color("#047857") if tag_met else Color("#BE123C")
			_draw_rrect_filled(req_pill, 6.0, rp_bg)
			_draw_rrect_stroke(req_pill, 6.0, rp_bd, 1.0)
			draw_string(fnt_b, Vector2(req_pill.position.x + 4.0, req_pill.position.y + 14.2), sym_str, HORIZONTAL_ALIGNMENT_LEFT, 12.0, 11, sym_col)

			var tc_pt := Vector2(req_pill.position.x + 24.5, req_pill.get_center().y)
			# 关键细节：缺标时依然保留 75% 色彩饱和度，确保隔着半米也能一眼认出缺哪个标志
			var ring_c := t_col if tag_met else Color(t_col.r, t_col.g, t_col.b, 0.78)
			draw_circle(tc_pt, 7.6, Color("#FFFFFF", 0.95))
			draw_arc(tc_pt, 7.6, 0.0, TAU, 20, ring_c, 1.4, true)
			if t_ic != null:
				draw_texture_rect(t_ic, Rect2(tc_pt - Vector2(5.8, 5.8), Vector2(11.6, 11.6)), false, Color(1, 1, 1, 1.0 if tag_met else 0.82))
			draw_string(fnt_n, Vector2(req_pill.position.x + 34.0, req_pill.position.y + 14.3), "≥" + str(req_cnt), HORIZONTAL_ALIGNMENT_LEFT, 25.0, 12, Color("#065F46") if tag_met else Color("#881337"))

			# (d) 取景窗右下角单项一次性即时微回馈（仅 7 线索档 3 处拥有，已探明进入状态 3 后 100% 彻底隐去）
			var micro_rw := _extract_single_micro_reward(nd.get("reward", {}))
			if not micro_rw.is_empty():
				var rw_pill := Rect2(win_r.end.x - 49.5, win_r.end.y - 22.5, 46.0, 19.5)
				var rw_c: Color = micro_rw["col"]
				var rw_bg := Color("#FFFFFF", 0.94) if can_explore else Color("#F1F5F9", 0.78)
				var rw_bd := Color(rw_c.r, rw_c.g, rw_c.b, 0.70 if can_explore else 0.36)
				_draw_rrect_filled(rw_pill, 6.0, rw_bg)
				_draw_rrect_stroke(rw_pill, 6.0, rw_bd, 1.0)
				var rw_tex: Texture2D = _db().get_res_icon(String(micro_rw["icon_key"]))
				if rw_tex != null:
					draw_texture_rect(rw_tex, Rect2(rw_pill.position.x + 4.0, rw_pill.position.y + 3.2, 13.0, 13.0), false, Color(1, 1, 1, 1.0 if can_explore else 0.72))
				draw_string(fnt_n, Vector2(rw_pill.position.x + 18.0, rw_pill.position.y + 14.3), String(micro_rw["text"]), HORIZONTAL_ALIGNMENT_CENTER, 25.0, 12, rw_c.darkened(0.15) if can_explore else Color("#475569", 0.85))

		# 6. 底部暗房相纸白边栏（线索消耗 & 锁头 / 探明微钮 / 阵营归属印章）
		var bot_y := win_r.end.y + 3.0
		var bot_h := card_r.end.y - bot_y - 3.0
		var bot_cy := bot_y + bot_h * 0.5

		if has_owner:
			# 状态 3：线索消耗图标与数字彻底隐去，左侧留纯净暗房相纸白边，右侧钉入阵营归属印章
			var seal_c := Vector2(card_r.end.x - 19.0, bot_cy)
			var seal_main: Color = owner_pal["main"]
			if is_opp_owner and multi_visual:
				_draw_diamond_poly(seal_c, 9.6, seal_main, Color("#FFFFFF"), 1.6)
				_draw_diamond_poly(seal_c, 4.0, Color("#FEF08A"), Color.TRANSPARENT, 0.0)
			else:
				draw_circle(seal_c, 8.8, seal_main)
				draw_arc(seal_c, 8.8, 0.0, TAU, 22, Color("#FFFFFF"), 1.6, true)
				draw_polyline(PackedVector2Array([
					seal_c + Vector2(-3.5, 0.3),
					seal_c + Vector2(-1.0, 2.8),
					seal_c + Vector2(3.8, -2.8)
				]), Color("#FFFFFF"), 1.9, true)
		else:
			# 状态 1 & 2：左侧显示原生【线索】图标与消耗数字
			var clue_ic: Texture2D = _db().get_res_icon("clue")
			var ic_alpha := 1.0 if (can_explore or clue_met) else 0.58
			if clue_ic != null:
				draw_texture_rect(clue_ic, Rect2(card_r.position.x + 9.0, bot_cy - 9.0, 18.0, 18.0), false, Color(1, 1, 1, ic_alpha))
			var cost_col := Color("#065F46") if can_explore else (Color("#1E293B", 0.85) if clue_met else Color("#64748B", 0.78))
			draw_string(fnt_n, Vector2(card_r.position.x + 30.0, bot_cy + 5.5), str(clue_cost), HORIZONTAL_ALIGNMENT_LEFT, 28.0, 15, cost_col)

			if can_explore:
				var btn_r := Rect2(card_r.end.x - 53.0, bot_cy - 10.5, 45.0, 21.0)
				var btn_bg := Color("#3B82B6") if (is_hov or is_sel_target) else Color("#286684")
				_draw_rrect_filled(btn_r, 6.0, btn_bg)
				_draw_rrect_stroke(btn_r, 6.0, Color("#93C5FD"), 1.0)
				draw_string(fnt_b, Vector2(btn_r.position.x, btn_r.position.y + 14.8), "探明", HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 12, Color("#FFFFFF"))
			else:
				_draw_vector_padlock(Vector2(card_r.end.x - 18.0, bot_cy + 0.5), Color("#94A3B8", 0.78))


func _wrap_inspector_lore(text: String, fnt: Font, fsz: int, max_w: float) -> Array[String]:
	var lines: Array[String] = []
	if text.is_empty():
		return lines
	var cur := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		var test := cur + ch
		if fnt.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > max_w and not cur.is_empty():
			lines.append(cur)
			cur = ch
		else:
			cur = test
	if not cur.is_empty():
		lines.append(cur)
	return lines


func _draw_hovered_outside_inspector(node_id: String) -> void:
	if _db().font_bold == null or _db().font_sans == null:
		return
	var nd: Dictionary = _outside_defs_by_id.get(node_id, {})
	if nd.is_empty():
		return
	var st: Dictionary = _outside_status_by_id.get(node_id, {})
	var slot_idx := _get_outside_slot_index(node_id)
	var on_left := (slot_idx == 0 or slot_idx == 1)

	var node_name := String(nd.get("name", node_id))
	var req_tag := String(nd.get("reqTag", "outside"))
	var req_lbl := _db().tag_label(req_tag)
	var req_cnt := int(nd.get("reqCount", 3))
	var cur_cnt := int(st.get("current_tag_count", 0))
	var clue_cost := int(nd.get("clueCost", 6))
	var vp_val := int(nd.get("vp", 2))
	var rw_short := _describe_reward_short(nd.get("reward", {}))
	var lore_txt := String(nd.get("loreText", ""))
	var owner_id := _normalize_pid(String(_outside_owners.get(node_id, st.get("owner_id", ""))))
	var can_exp := bool(st.get("can_explore", false))

	var box_w := 192.0
	var lines: Array[Dictionary] = []

	if owner_id != "":
		var who_s := "我方已探明" if owner_id == _local_pid else "对手已探明"
		var who_c := Color("#93C5FD") if owner_id == _local_pid else Color("#FDBA74")
		lines.append({"txt": who_s + " · 因果力 +" + str(vp_val), "col": who_c})
	else:
		var tag_ok := cur_cnt >= req_cnt
		lines.append({
			"txt": "%s标志 %d/%d · 需 %d 线索" % [req_lbl, cur_cnt, req_cnt, clue_cost],
			"col": Color("#6EE7B7") if can_exp else (Color("#CBD5E1") if tag_ok else Color("#FDA4AF"))
		})
		var gain_s := "因果力 +" + str(vp_val)
		if rw_short != "":
			gain_s += " · " + rw_short
		lines.append({"txt": gain_s, "col": Color("#FDE047")})

	var lore_lines := _wrap_inspector_lore(lore_txt, _db().font_sans, 11, box_w - 20.0)
	for ll in lore_lines:
		lines.append({"txt": ll, "col": Color("#94A3B8")})

	var line_step := 14.8
	var box_h := 32.0 + float(lines.size()) * line_step + 6.0
	# 精准嵌在对侧上下两张相纸之间的赤道空白腰带（y = 152..320），零遮挡全部 4 张相纸与左右弧轨徽章
	var box_x := maxf(8.0, size.x - box_w - 8.0) if on_left else 8.0
	var top_lim := 152.0
	var bot_lim := maxf(top_lim, size.y - 118.0 - box_h)
	var box_y := clampf((top_lim + bot_lim) * 0.5, top_lim, maxf(top_lim, size.y - box_h - 12.0))
	var rect := Rect2(Vector2(box_x, box_y), Vector2(box_w, box_h))

	var accent_c := Color(String(nd.get("accentColor", "#58B2B8")))
	_draw_rrect_filled(Rect2(rect.position + Vector2(2.0, 4.0), rect.size), 8.0, Color(0, 0, 0, 0.26))
	_draw_rrect_filled(rect, 8.0, Color("#161A22", 0.96))
	_draw_rrect_stroke(rect, 8.0, Color("#3B82B6") if can_exp else accent_c, 1.3)
	_draw_rrect_filled(Rect2(rect.position.x + 2.0, rect.position.y + 1.5, rect.size.x - 4.0, 3.0), 2.0, accent_c)

	draw_string(_db().font_bold, rect.position + Vector2(10.0, 20.5), "院外坐标 · " + node_name, HORIZONTAL_ALIGNMENT_LEFT, box_w - 20.0, 12, Color("#F8FAFC"))
	for i in range(lines.size()):
		var item_d: Dictionary = lines[i]
		draw_string(_db().font_sans, rect.position + Vector2(10.0, 38.0 + float(i) * line_step), String(item_d["txt"]), HORIZONTAL_ALIGNMENT_LEFT, box_w - 18.0, 11, item_d["col"] as Color)
