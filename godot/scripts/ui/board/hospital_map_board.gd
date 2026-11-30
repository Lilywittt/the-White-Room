class_name HospitalMapBoard
extends Control

## 《白屋 · 逃离圣心医院》中央三环医院建筑平面图棋盘
## 采用清冷浅冰灰蓝建筑测绘图纸底色，严格执行图文职责彻底分离，详细规则仅在悬停检查浮层呈现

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

const COL_P1_TEAL := Color("#118480")
const COL_P1_BRIGHT := Color("#22b8cf")
const COL_P2_AMBER := Color("#d97706")
const COL_P2_BRIGHT := Color("#fbbf24")

const RING_STROKE := {
	1: Color("#647c8e"),
	2: Color("#2b72b8"),
	3: Color("#c43652")
}

var _nodes: Array[Dictionary] = []
var _nodes_by_id: Dictionary = {}
var _edges: Array[Array] = []

var _node_owners: Dictionary = {} # node_id -> "p1" | "p2"
var _selectable_set: Dictionary = {}
var _current_authority: int = 0
var _route_val: int = 0
var _chaos_val: int = 0
var _claimed_chaos_steps: Dictionary = {}

var _hovered_node_id: String = ""
var _anim_time: float = 0.0
var _unlock_ripples: Dictionary = {} # node_id -> float (remaining progress 1.0 -> 0.0)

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

func _process(delta: float) -> void:
	_anim_time += delta
	if not _unlock_ripples.is_empty():
		var finished: Array[String] = []
		for rk in _unlock_ripples.keys():
			var rem := float(_unlock_ripples[rk]) - delta * 1.75
			if rem <= 0.0:
				finished.append(String(rk))
			else:
				_unlock_ripples[rk] = rem
		for fk in finished:
			_unlock_ripples.erase(fk)
	if is_visible_in_tree():
		queue_redraw()

func _load_topology_from_db() -> void:
	_nodes.clear()
	_nodes_by_id.clear()
	_edges.clear()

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

func get_node_global_pos(node_id: String) -> Vector2:
	if _nodes_by_id.is_empty():
		_load_topology_from_db()
	if not _nodes_by_id.has(node_id):
		return global_position + size * 0.5
	var local_pt := _node_local_pos(_nodes_by_id[node_id])
	return get_global_transform() * local_pt

func get_node_at_global_pos(gpos: Vector2) -> String:
	if _nodes_by_id.is_empty():
		_load_topology_from_db()
	var local_pt := get_global_transform().affine_inverse() * gpos
	var k := _get_scale_k()
	var snap_radius := 30.0 * k
	var best_id := ""
	var best_dist := snap_radius

	var filter_active := not _selectable_set.is_empty()
	for nd in _nodes:
		var nid := String(nd.get("id", ""))
		if filter_active and not _selectable_set.has(nid):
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
	if not _nodes_by_id.has(node_id):
		return ""
	var nd: Dictionary = _nodes_by_id[node_id]
	var room_name := String(nd.get("name", node_id))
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

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var gpos := get_global_transform() * mm.position
		var hit_id := get_any_node_at_global_pos(gpos)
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
				var ring_i := int(_nodes_by_id[hit_click].get("ring", 1))
				_sfx().play_map_unlock(ring_i)
				map_node_clicked.emit(hit_click)
				accept_event()

# ==================== 坐标映射与规则换算 ====================

func _get_scale_k() -> float:
	return minf(maxf(size.x, 120.0) / AUTHORED_VIEW_SIZE.x, maxf(size.y, 120.0) / AUTHORED_VIEW_SIZE.y)

func _get_disc_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 + 4.0 * _get_scale_k())

func _map_pt(authored_x: float, authored_y: float) -> Vector2:
	return _get_disc_center() + (Vector2(authored_x, authored_y) - AUTHORED_CENTER) * _get_scale_k()

func _node_local_pos(nd: Dictionary) -> Vector2:
	return _map_pt(float(nd.get("x", 310.0)), float(nd.get("y", 202.0)))

func _get_ring_req_authority(ring_num: int) -> int:
	if ring_num == 2:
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

func _owner_palette(owner_key: String) -> Dictionary:
	var low := owner_key.to_lower()
	if low == "p1" or low == "0" or low == "blue" or low == "teal" or low == "player1":
		return {"main": COL_P1_TEAL, "bright": COL_P1_BRIGHT}
	if low == "p2" or low == "1" or low == "amber" or low == "pink" or low == "player2":
		return {"main": COL_P2_AMBER, "bright": COL_P2_BRIGHT}
	return {}

# ==================== 冰瓷蓝建筑图纸多层次绘制 ====================

func _draw() -> void:
	if _db() == null:
		return
	if _nodes.is_empty():
		_load_topology_from_db()

	var w := size.x
	var h := size.y
	var k := _get_scale_k()
	var center := _get_disc_center()

	# 1. 浅冰灰蓝圣心医院建筑图纸底板与细测绘网格
	_draw_rrect_filled(Rect2(1.5, 4.0, w, h), 12.0, Color(0.05, 0.10, 0.15, 0.10))
	_draw_rrect_filled(Rect2(0.0, 0.0, w, h), 12.0, Color("#f3f8fc"))

	var grid_step := maxf(18.0, 26.0 * k)
	var grid_col := Color("#6a879c", 0.065)
	var gx := grid_step
	while gx < w - 4.0:
		draw_line(Vector2(gx, 4.0), Vector2(gx, h - 4.0), grid_col, 1.0)
		gx += grid_step
	var gy := grid_step
	while gy < h - 4.0:
		draw_line(Vector2(4.0, gy), Vector2(w - 4.0, gy), grid_col, 1.0)
		gy += grid_step

	draw_line(Vector2(12.0, 1.2), Vector2(w - 12.0, 1.2), Color(1, 1, 1, 0.94), 1.2)
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), 12.0, Color("#bfd0dc"), 1.4)
	_draw_blueprint_corners(w, h)

	# 2. 中央三环建筑圆盘与精密测绘刻度外环
	var r_disc := 168.0 * k
	var r_ticks := 160.0 * k
	var r_outer := 142.0 * k
	var r_mid := 88.0 * k
	var r_core := 43.0 * k

	draw_circle(center + Vector2(0, 2.0), r_disc + 1.5, Color(0.06, 0.12, 0.18, 0.08))
	draw_circle(center, r_disc, Color("#e1ebf3"))
	draw_circle(center, r_outer, Color("#eaf2f8"))
	draw_arc(center, r_disc, 0.0, TAU, 96, Color("#96aec2"), 1.6, true)

	# 72 格建筑测绘角度刻度环
	for deg_i in range(72):
		var ang := deg_to_rad(float(deg_i) * 5.0)
		var is_major := (deg_i % 6) == 0
		var r_in := r_ticks - (4.5 * k if is_major else 2.2 * k)
		var r_out := r_ticks + (2.5 * k if is_major else 1.2 * k)
		var t_col := Color("#5f7d94", 0.48 if is_major else 0.25)
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(center + dir * r_in, center + dir * r_out, t_col, 1.4 if is_major else 1.0, true)

	# 十字测绘基准虚线轴
	_draw_dashed_line(center + Vector2(-r_disc + 6.0, 0), center + Vector2(r_disc - 6.0, 0), Color("#859eb2", 0.28), 1.0, 4.0 * k, 5.0 * k)
	_draw_dashed_line(center + Vector2(0, -r_disc + 6.0), center + Vector2(0, r_disc - 6.0), Color("#859eb2", 0.28), 1.0, 4.0 * k, 5.0 * k)

	# 外环虚线环 + 中环门禁冰青虚线区 + 中枢浅绯红警戒环
	_draw_dashed_circle(center, r_outer, Color("#738d9f", 0.68), 1.35, 64)

	draw_circle(center, r_mid, Color("#2b72b8", 0.08))
	_draw_dashed_circle(center, r_mid, Color("#2b72b8", 0.76), 1.6, 52)

	draw_circle(center, r_core, Color("#c43652", 0.13))
	_draw_dashed_circle(center, r_core, Color("#c43652", 0.85), 1.75, 36)

	# 极简原生环区名
	if _db().font_bold != null:
		var ring_fsz := maxi(9, int(round(10.0 * k)))
		draw_string(_db().font_bold, _map_pt(262.0, 77.0), "外环", HORIZONTAL_ALIGNMENT_LEFT, -1, ring_fsz, Color("#4c6478"))
		draw_string(_db().font_bold, _map_pt(268.0, 139.0), "中环", HORIZONTAL_ALIGNMENT_LEFT, -1, ring_fsz, Color("#1f5a96"))
		draw_string(_db().font_bold, _map_pt(276.0, 205.0), "中枢", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, ring_fsz - 1), Color("#9c213b"))

	# 外围全局三轨（路线顶标 + 左侧权限弧轨 + 右侧混乱弧轨）
	_draw_global_tracks(center, k)

	# 3. 抗锯齿拓扑走廊连线（已点亮走廊呈现发光青绿脉冲）
	_draw_corridor_edges(k)

	# 4. 16 枚医院房间节点（严守图文职责分离）
	_draw_all_nodes(k)

	# 5. 悬停房间详情独立检查浮层
	if _hovered_node_id != "" and _nodes_by_id.has(_hovered_node_id):
		_draw_hovered_node_inspector(_nodes_by_id[_hovered_node_id])

func _draw_blueprint_corners(w: float, h: float) -> void:
	var c_col := Color("#7f99ad", 0.65)
	var m := 9.0
	var len_c := 11.0
	draw_polyline(PackedVector2Array([Vector2(m, m + len_c), Vector2(m, m), Vector2(m + len_c, m)]), c_col, 1.4)
	draw_polyline(PackedVector2Array([Vector2(w - m - len_c, m), Vector2(w - m, m), Vector2(w - m, m + len_c)]), c_col, 1.4)
	draw_polyline(PackedVector2Array([Vector2(m, h - m - len_c), Vector2(m, h - m), Vector2(m + len_c, h - m)]), c_col, 1.4)
	draw_polyline(PackedVector2Array([Vector2(w - m - len_c, h - m), Vector2(w - m, h - m), Vector2(w - m, h - m - len_c)]), c_col, 1.4)

func _draw_global_tracks(center: Vector2, k: float) -> void:
	var route_max := maxi(1, int(_db().balance.get("routeMax", 12)))
	var auth_max := maxi(1, int(_db().balance.get("authorityMax", 7)))
	var chaos_max := maxi(1, int(_db().balance.get("chaosMax", 9)))
	var arc_r := 184.0 * k

	# 顶部【路线】胶囊
	var route_c := _map_pt(310.0, 11.0)
	var rw := 118.0 * k
	var rh := 23.0 * k
	var route_rect := Rect2(route_c - Vector2(rw * 0.5, rh * 0.5), Vector2(rw, rh))
	_draw_rrect_filled(route_rect, rh * 0.5, Color("#dff3eb") if _route_val >= route_max else Color("#ffffff"))
	_draw_rrect_stroke(route_rect, rh * 0.5, Color("#158065"), 1.4)
	var route_tex: Texture2D = _db().get_res_icon("route")
	if route_tex != null:
		var isz := 15.0 * k
		draw_texture_rect(route_tex, Rect2(route_rect.position.x + 8.0 * k, route_c.y - isz * 0.5, isz, isz), false)
	if _db().font_bold != null:
		var fsz := maxi(10, int(round(11.0 * k)))
		var r_txt := "路线 " + str(_route_val) + "/" + str(route_max)
		draw_string(_db().font_bold, Vector2(route_rect.position.x + 26.0 * k, route_c.y + fsz * 0.36), r_txt, HORIZONTAL_ALIGNMENT_CENTER, rw - 32.0 * k, fsz, Color("#115e46"))

	# 左侧【权限】圆弧轨（下 -> 上：角度 PI*0.75 -> PI*1.25）
	var left_a0 := PI * 0.76
	var left_a1 := PI * 1.24
	draw_arc(center, arc_r, left_a0, left_a1, 36, Color("#d1dfe9"), 9.0 * k, true)
	var auth_ratio := clampf(float(_current_authority) / float(auth_max), 0.0, 1.0)
	if auth_ratio > 0.001:
		draw_arc(center, arc_r, left_a0, lerpf(left_a0, left_a1, auth_ratio), 32, Color("#2b72b8"), 9.0 * k, true)
	for step_i in range(1, auth_max):
		var ta := lerpf(left_a0, left_a1, float(step_i) / float(auth_max))
		var td := Vector2(cos(ta), sin(ta))
		draw_line(center + td * (arc_r - 5.0 * k), center + td * (arc_r + 5.0 * k), Color("#f5f9fc"), 1.5, true)

	var auth_pill_c := _map_pt(166.0, 358.0)
	var pw := 88.0 * k
	var ph := 21.0 * k
	var auth_rect := Rect2(auth_pill_c - Vector2(pw * 0.5, ph * 0.5), Vector2(pw, ph))
	_draw_rrect_filled(auth_rect, ph * 0.5, Color("#ffffff"))
	_draw_rrect_stroke(auth_rect, ph * 0.5, Color("#2b72b8"), 1.3)
	var auth_tex: Texture2D = _db().get_res_icon("authority")
	if auth_tex != null:
		var asz := 12.0 * k
		draw_texture_rect(auth_tex, Rect2(auth_rect.position.x + 6.0 * k, auth_pill_c.y - asz * 0.5, asz * 1.2, asz), false)
	if _db().font_bold != null:
		var afsz := maxi(9, int(round(10.5 * k)))
		draw_string(_db().font_bold, Vector2(auth_rect.position.x + 22.0 * k, auth_pill_c.y + afsz * 0.36), "权限 " + str(_current_authority) + "/" + str(auth_max), HORIZONTAL_ALIGNMENT_CENTER, pw - 26.0 * k, afsz, Color("#184778"))

	# 左侧门禁环锁阈值标记（纯图标 + 纯数字 3 / 5）
	var mid_req := int(_db().balance.get("midRingAuthorityReq", 3))
	var core_req := int(_db().balance.get("coreRingAuthorityReq", 5))
	var auth_locks := [
		{"pt": _map_pt(130.0, 245.0), "req": mid_req, "col": Color("#2b72b8")},
		{"pt": _map_pt(135.0, 142.0), "req": core_req, "col": Color("#c43652")}
	]
	for lk in auth_locks:
		var lp: Vector2 = lk["pt"]
		var lreq := int(lk["req"])
		var open := _current_authority >= lreq
		var lcol: Color = Color("#158065") if open else (lk["col"] as Color)
		draw_circle(lp, 10.5 * k, Color("#e5f5ee") if open else Color("#ffffff"))
		draw_arc(lp, 10.5 * k, 0.0, TAU, 24, lcol, 1.5 * k, true)
		if auth_tex != null:
			draw_texture_rect(auth_tex, Rect2(lp - Vector2(5.5 * k, 5.0 * k), Vector2(11.0 * k, 10.0 * k)), false)
		if _db().font_num != null:
			var lfsz := maxi(9, int(round(10.0 * k)))
			draw_string(_db().font_num, lp + Vector2(-21.0 * k, lfsz * 0.36), str(lreq), HORIZONTAL_ALIGNMENT_RIGHT, 10.0 * k, lfsz, lcol)

	# 右侧【混乱】圆弧轨（下 -> 上：角度 PI*0.24 -> -PI*0.24）
	var right_a0 := PI * 0.24
	var right_a1 := -PI * 0.24
	draw_arc(center, arc_r, right_a1, right_a0, 36, Color("#d1dfe9"), 9.0 * k, true)
	var chaos_ratio := clampf(float(_chaos_val) / float(chaos_max), 0.0, 1.0)
	if chaos_ratio > 0.001:
		var c_end := lerpf(right_a0, right_a1, chaos_ratio)
		draw_arc(center, arc_r, c_end, right_a0, 32, Color("#c43652"), 9.0 * k, true)
	for step_j in range(1, chaos_max):
		var ca := lerpf(right_a0, right_a1, float(step_j) / float(chaos_max))
		var cd := Vector2(cos(ca), sin(ca))
		draw_line(center + cd * (arc_r - 5.0 * k), center + cd * (arc_r + 5.0 * k), Color("#f5f9fc"), 1.5, true)

	# 右侧混乱阶段奖励标记（纯图标 + 纯格数 3 / 6 / 8）
	var chaos_bonuses: Array = _db().balance.get("chaosTrackBonuses", [])
	var bonus_coords := [_map_pt(490.0, 245.0), _map_pt(490.0, 159.0), _map_pt(457.0, 90.0)]
	for b_idx in range(mini(chaos_bonuses.size(), bonus_coords.size())):
		var b_dict: Dictionary = chaos_bonuses[b_idx]
		var b_step := int(b_dict.get("step", 0))
		var bp: Vector2 = bonus_coords[b_idx]
		var claimed := _claimed_chaos_steps.has(b_step)
		var alpha_b := 0.38 if claimed else 1.0
		draw_circle(bp, 10.2 * k, Color(1, 1, 1, alpha_b))
		draw_arc(bp, 10.2 * k, 0.0, TAU, 24, Color(0.77, 0.21, 0.32, alpha_b), 1.4 * k, true)
		var b_rw: Dictionary = b_dict.get("reward", {})
		var b_icon_key := "stamina"
		if int(b_rw.get("advanceAuthority", 0)) > 0:
			b_icon_key = "authority"
		elif int((b_rw.get("resourcesGain", {}) as Dictionary).get("clue", 0)) > 0:
			b_icon_key = "clue"
		var b_tex: Texture2D = _db().get_res_icon(b_icon_key)
		if b_tex != null:
			draw_texture_rect(b_tex, Rect2(bp - Vector2(5.5 * k, 5.5 * k), Vector2(11.0 * k, 11.0 * k)), false, Color(1, 1, 1, alpha_b))
		if _db().font_num != null:
			var bfsz := maxi(9, int(round(10.0 * k)))
			draw_string(_db().font_num, bp + Vector2(13.0 * k, bfsz * 0.36), str(b_step), HORIZONTAL_ALIGNMENT_LEFT, -1, bfsz, Color(0.61, 0.13, 0.23, alpha_b))

	var chaos_pill_c := _map_pt(454.0, 358.0)
	var chaos_rect := Rect2(chaos_pill_c - Vector2(pw * 0.5, ph * 0.5), Vector2(pw, ph))
	_draw_rrect_filled(chaos_rect, ph * 0.5, Color("#ffffff"))
	_draw_rrect_stroke(chaos_rect, ph * 0.5, Color("#c43652"), 1.3)
	var chaos_tex: Texture2D = _db().get_res_icon("chaos")
	if chaos_tex != null:
		var csz := 13.0 * k
		draw_texture_rect(chaos_tex, Rect2(chaos_rect.position.x + 6.0 * k, chaos_pill_c.y - csz * 0.5, csz, csz), false)
	if _db().font_bold != null:
		var cfsz := maxi(9, int(round(10.5 * k)))
		draw_string(_db().font_bold, Vector2(chaos_rect.position.x + 22.0 * k, chaos_pill_c.y + cfsz * 0.36), "混乱 " + str(_chaos_val) + "/" + str(chaos_max), HORIZONTAL_ALIGNMENT_CENTER, pw - 26.0 * k, cfsz, Color("#8f1e35"))

func _draw_corridor_edges(k: float) -> void:
	var pulse_u := fmod(_anim_time * 0.55, 1.0)
	for pair in _edges:
		var na: Dictionary = pair[0]
		var nb: Dictionary = pair[1]
		var pa := _node_local_pos(na)
		var pb := _node_local_pos(nb)
		var id_a := String(na.get("id", ""))
		var id_b := String(nb.get("id", ""))
		var lit_a := na.has("isStartAnchor") or _node_owners.has(id_a)
		var lit_b := nb.has("isStartAnchor") or _node_owners.has(id_b)
		var is_lit := lit_a and lit_b
		var same_ring := int(na.get("ring", 1)) == int(nb.get("ring", 1)) and int(na.get("ring", 1)) != 3

		# 建筑通道白衬底边
		draw_line(pa, pb, Color("#f7fafd", 0.90), (4.2 if same_ring else 4.8) * k, true)

		if is_lit:
			draw_line(pa, pb, Color("#138784", 0.26), 7.0 * k, true)
			draw_line(pa, pb, Color("#138784", 0.96), 3.0 * k, true)
			var bead := pa.lerp(pb, pulse_u)
			draw_circle(bead, 3.2 * k, Color("#5eead4", 0.88))
		else:
			var line_col := Color("#6a8396", 0.76) if same_ring else Color("#4b687d", 0.88)
			draw_line(pa, pb, line_col, (1.9 if same_ring else 2.35) * k, true)

func _draw_all_nodes(k: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.4)
	var ripple := fmod(_anim_time * 0.65, 1.0)

	for nd in _nodes:
		var nid := String(nd.get("id", ""))
		var pos := _node_local_pos(nd)
		var room_name := String(nd.get("name", nid))
		var is_hov := (nid == _hovered_node_id)

		if nd.has("isStartAnchor"):
			var anchor_who := String(nd["isStartAnchor"])
			var pal := _owner_palette(anchor_who)
			var ac: Color = pal.get("main", COL_P1_TEAL)
			var ab: Color = pal.get("bright", COL_P1_BRIGHT)
			var ar := 15.0 * k

			draw_circle(pos, ar + 4.5 * k, Color(ac.r, ac.g, ac.b, 0.18))
			draw_circle(pos + Vector2(0, 1.5), ar, Color(0.05, 0.10, 0.16, 0.15))
			draw_circle(pos, ar, Color("#ffffff"))
			draw_arc(pos, ar, 0.0, TAU, 32, ab if is_hov else ac, 2.6 * k, true)
			draw_circle(pos, 6.2 * k, ac)
			draw_circle(pos, 2.3 * k, Color("#ffffff"))
			_draw_room_name_tag(pos, ar, room_name, nid, k, is_hov)
			continue

		var ring_num := int(nd.get("ring", 1))
		var base_r := (18.0 if ring_num == 3 else (16.5 if ring_num == 2 else 15.5)) * k
		var is_sel := _selectable_set.has(nid)
		var owner_id := String(_node_owners.get(nid, ""))
		var owner_pal := _owner_palette(owner_id)
		var has_owner := not owner_pal.is_empty()

		# 合法目标呼吸扩散翠绿瞄准环
		if is_sel:
			var expand_r := base_r + (4.0 + ripple * 11.0) * k
			draw_arc(pos, expand_r, 0.0, TAU, 36, Color("#10b981", (1.0 - ripple) * 0.68), 1.8 * k, true)
			draw_circle(pos, base_r + (4.5 + pulse * 2.0) * k, Color("#10b981", 0.18))
			draw_arc(pos, base_r + (4.0 + pulse * 1.5) * k, 0.0, TAU, 36, Color("#10b981", 0.90), 2.0 * k, true)

		# 玩家点亮归属环标与新点亮波纹（P1 冷青绿、P2 琥珀金）
		if _unlock_ripples.has(nid):
			var u_rem := float(_unlock_ripples[nid])
			var u_prog := 1.0 - u_rem
			var rip_col: Color = owner_pal.get("bright", COL_P1_BRIGHT)
			draw_arc(pos, base_r + (4.0 + u_prog * 24.0) * k, 0.0, TAU, 40, Color(rip_col.r, rip_col.g, rip_col.b, u_rem * 0.82), 2.4 * k, true)
		if has_owner:
			var om: Color = owner_pal["main"]
			var ob: Color = owner_pal["bright"]
			draw_circle(pos, base_r + 4.0 * k, Color(om.r, om.g, om.b, 0.24))
			draw_arc(pos, base_r + 3.2 * k, 0.0, TAU, 36, ob, 1.6 * k, true)

		# 节点冷瓷圆盘主体
		draw_circle(pos + Vector2(0, 1.8 * k), base_r, Color(0.05, 0.10, 0.16, 0.16))
		draw_circle(pos, base_r, Color("#ffffff") if not is_hov else Color("#f0fdfa"))

		var stroke_col: Color = RING_STROKE.get(ring_num, Color("#647c8e"))
		if is_sel:
			stroke_col = Color("#059669")
		elif has_owner:
			stroke_col = owner_pal["main"]
		elif is_hov:
			stroke_col = Color("#22b8cf")

		draw_arc(pos, base_r, 0.0, TAU, 36, stroke_col, (3.0 if has_owner else 2.2) * k, true)
		if has_owner:
			var om2: Color = owner_pal["main"]
			draw_arc(pos, base_r - 3.2 * k, 0.0, TAU, 32, Color(om2.r, om2.g, om2.b, 0.52), 1.1 * k, true)

		# 节点内部纯图标（零文字）
		_draw_node_reward_icons(pos, nd.get("reward", {}), k)

		# 右上终局因果力纯数字小角标
		var vp_val := int(nd.get("vp", 0))
		if vp_val > 0:
			var vp_c := pos + Vector2(base_r * 0.74, -base_r * 0.74)
			var vp_r := 7.2 * k
			draw_circle(vp_c, vp_r, Color("#101b22"))
			draw_arc(vp_c, vp_r, 0.0, TAU, 20, Color("#fbbf24"), 1.1 * k, true)
			if _db().font_num != null:
				var vfsz := maxi(8, int(round(9.0 * k)))
				var v_str := str(vp_val)
				var vsz := _db().font_num.get_string_size(v_str, HORIZONTAL_ALIGNMENT_CENTER, -1, vfsz)
				draw_string(_db().font_num, Vector2(vp_c.x - vsz.x * 0.5, vp_c.y + vfsz * 0.36), v_str, HORIZONTAL_ALIGNMENT_LEFT, -1, vfsz, Color("#fde047"))

		# 极简原生房间名签
		_draw_room_name_tag(pos, base_r, room_name, nid, k, is_hov or is_sel)

func _draw_node_reward_icons(center: Vector2, rw: Dictionary, k: float) -> void:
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
	if icons_to_draw.size() == 1:
		var isz := 15.0 * k
		draw_texture_rect(icons_to_draw[0], Rect2(center - Vector2(isz * 0.5, isz * 0.5), Vector2(isz, isz)), false)
	else:
		var isz2 := 12.0 * k
		var dx := 5.2 * k
		draw_texture_rect(icons_to_draw[0], Rect2(center + Vector2(-dx - isz2 * 0.5, -isz2 * 0.5), Vector2(isz2, isz2)), false)
		draw_texture_rect(icons_to_draw[1], Rect2(center + Vector2(dx - isz2 * 0.5, -isz2 * 0.5), Vector2(isz2, isz2)), false)

func _draw_room_name_tag(node_pos: Vector2, radius: float, room_name: String, nid: String, k: float, highlighted: bool) -> void:
	var fnt: Font = _db().font_bold if highlighted else _db().font_sans
	if fnt == null:
		return
	var fsz := maxi(8, int(round(9.5 * k)))
	var tw := fnt.get_string_size(room_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var pw := tw + 8.0 * k
	var ph := float(fsz) + 5.0 * k

	# c_n 置于节点上方避免与 c_s 中轴线紧凑相邻重叠
	var place_above := (nid == "c_n" or nid == "o_n")
	var py := node_pos.y - radius - ph - 2.5 * k if place_above else node_pos.y + radius + 2.5 * k
	var pill_rect := Rect2(node_pos.x - pw * 0.5, py, pw, ph)

	var bg_col := Color("#0d171e", 0.90) if highlighted else Color("#f8fbfd", 0.88)
	var fg_col := Color("#f1f5f9") if highlighted else Color("#1e2f3d")
	var bd_col := Color("#10b981", 0.85) if _selectable_set.has(nid) else Color("#b8cad8", 0.85)

	_draw_rrect_filled(pill_rect, ph * 0.45, bg_col)
	_draw_rrect_stroke(pill_rect, ph * 0.45, bd_col, 1.0)
	draw_string(fnt, Vector2(pill_rect.position.x + 4.0 * k, pill_rect.position.y + float(fsz) + 1.0 * k), room_name, HORIZONTAL_ALIGNMENT_LEFT, pw, fsz, fg_col)

func _draw_hovered_node_inspector(nd: Dictionary) -> void:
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
	var owner_id := String(_node_owners.get(nid, ""))

	var lines: Array[String] = []
	if nd.has("isStartAnchor"):
		lines.append("起始病房锚点 · " + ring_label)
	else:
		lines.append(ring_label + "房间 · 准入权限 " + str(req_auth))
		if owner_id != "":
			var who_txt := "先手玩家已点亮" if owner_id.to_lower().begins_with("p1") else "对手玩家已点亮"
			lines.append(who_txt)
		elif san_pen > 0:
			lines.append("当前越权代价 理智 -" + str(san_pen))
		else:
			lines.append("门禁权限已满足 免扣理智")

		if rw_text != "":
			lines.append("即时奖励 " + rw_text)
		if vp_num > 0:
			lines.append("终局评级 因果力 +" + str(vp_num))

	var box_w := 184.0
	for ln in lines:
		var lw := _db().font_sans.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0
		box_w = maxf(box_w, lw)
	var box_h := 32.0 + float(lines.size()) * 17.0

	# 固定停靠在面板左上角，绝不遮挡圆盘中心走廊
	var box_pos := Vector2(10.0, 10.0)
	var npos := _node_local_pos(nd)
	if npos.x < box_w + 36.0 and npos.y < box_h + 36.0:
		box_pos.x = maxf(10.0, size.x - box_w - 10.0)

	var rect := Rect2(box_pos, Vector2(box_w, box_h))
	_draw_rrect_filled(Rect2(rect.position + Vector2(2.0, 4.0), rect.size), 8.0, Color(0, 0, 0, 0.22))
	_draw_rrect_filled(rect, 8.0, Color("#0d171e", 0.95))
	_draw_rrect_stroke(rect, 8.0, Color("#22b8cf", 0.78), 1.3)
	_draw_rrect_filled(Rect2(rect.position.x + 2.0, rect.position.y + 1.5, rect.size.x - 4.0, 3.0), 2.0, RING_STROKE.get(ring_num, Color("#22b8cf")))

	draw_string(_db().font_bold, rect.position + Vector2(10.0, 21.0), room_name, HORIZONTAL_ALIGNMENT_LEFT, box_w - 20.0, 13, Color("#f8fafc"))

	for i in range(lines.size()):
		var l_col := Color("#cbd5e1")
		if lines[i].find("越权代价") >= 0:
			l_col = Color("#fda4af")
		elif lines[i].find("即时奖励") >= 0:
			l_col = Color("#a7f3d0")
		elif lines[i].find("因果力") >= 0:
			l_col = Color("#fde047")
		draw_string(_db().font_sans, rect.position + Vector2(10.0, 39.0 + float(i) * 17.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, box_w - 16.0, 11, l_col)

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

func _draw_dashed_circle(center: Vector2, radius: float, col: Color, width: float, dash_count: int) -> void:
	var step_ang := TAU / float(maxi(8, dash_count))
	for i in range(dash_count):
		var a0 := float(i) * step_ang
		var a1 := a0 + step_ang * 0.56
		draw_arc(center, radius, a0, a1, 5, col, width, true)

func _build_rrect_pts(rect: Rect2, radius: float) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var segs := 4
	var centers := [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r)
	]
	var starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for ci in range(4):
		var cp: Vector2 = centers[ci]
		var a0: float = starts[ci]
		for s in range(segs + 1):
			var a := a0 + (PI * 0.5) * (float(s) / float(segs))
			pts.append(cp + Vector2(cos(a), sin(a)) * r)
	return pts

func _draw_rrect_filled(rect: Rect2, radius: float, col: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := _build_rrect_pts(rect, radius)
	if pts.size() >= 3:
		draw_colored_polygon(pts, col)

func _draw_rrect_stroke(rect: Rect2, radius: float, col: Color, width: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := _build_rrect_pts(rect, radius)
	if pts.size() >= 3:
		pts.append(pts[0])
		draw_polyline(pts, col, width, true)
