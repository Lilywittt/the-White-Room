class_name SetupDraftView
extends Control

## 《白屋 · 逃离圣心医院》v2.1.1 开局轮抽与同屏选配台（1920 × 1080）
## 严格还原《白屋总纲》第 206~224 行与 white_house_setup.svg：
## 1. 轮抽阶段（setup_draft_*）：上半区展示当前传阅包，下半区常驻展示自己的【角色与天赋】及【已留手牌】，彻底杜绝盲抽
## 2. 最终选定阶段（setup_select）：同一画面同时呈现【1 选择角色】【2 选择天赋】【3 购买起始手牌】与右侧实时体力/属性总览
## 3. 悬停任意实体卡牌平滑放大至 1.22x~1.26x 置顶高清阅读，边缘自动防裁切，支持联机等待对手状态与顶栏病历入口

signal draft_card_picked(item_id: String)
signal loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal peek_board_toggled(peeking: bool)
signal back_to_title_requested()
signal open_archive_requested()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")

var phase: String = "setup_draft_hand_1"
var active_player_name: String = "玩家"
var dual_role_mode: bool = false
var draft_pack: Array = []
var draft_kind: String = "card"
var drafted_Summary_text: String = ""
var context_pools: Dictionary = {}
var waiting_opponent: bool = false
var ref_tab: String = "roles_talents" # "roles_talents" | "drafted_cards"

var role_pool: Array = []
var talent_pool: Array = []
var hand_pool: Array = []

var selected_roles: Array = []
var selected_talents: Array = []
var selected_cards: Array = []
var preview_result: Dictionary = {}
var peeking_board: bool = false
var select_step: int = 1
var hand_sort_key: String = "default"

var _pick_selected_id: String = ""
var _card_container: Control
var _badge_overlay: Control
var _spawned_cards: Array = []
var _hand_card_nodes: Dictionary = {}

var _confirm_rect: Rect2 = Rect2()
var _peek_rect: Rect2 = Rect2()
var _back_box_rect: Rect2 = Rect2()
var _archive_rect: Rect2 = Rect2()
var _ref_tab_rects: Dictionary = {}
var _hand_sort_rects: Dictionary = {}

var _hover_btn: String = ""
var _anim_t: float = 0.0
var _stamina_pulse: float = 0.0
var _last_rem_stamina: int = -999


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card_container = Control.new()
	_card_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_container.mouse_filter = Control.MOUSE_FILTER_PASS
	_card_container.z_index = 20
	add_child(_card_container)

	_badge_overlay = Control.new()
	_badge_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_overlay.z_index = 75
	_badge_overlay.draw.connect(_draw_top_badges)
	add_child(_badge_overlay)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	var dirty := waiting_opponent
	if _stamina_pulse > 0.0:
		_stamina_pulse = maxf(0.0, _stamina_pulse - delta * 3.8)
		dirty = true
	if dirty:
		queue_redraw()


func set_waiting_opponent(waiting: bool) -> void:
	waiting_opponent = waiting
	queue_redraw()


func show_draft_step(
	p_phase: String,
	p_name: String,
	kind: String,
	pack_items: Array,
	summary_str: String,
	p_context_pools: Dictionary = {}
) -> void:
	visible = true
	peeking_board = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	phase = p_phase
	active_player_name = p_name
	draft_kind = kind
	draft_pack = pack_items
	drafted_Summary_text = summary_str
	if not p_context_pools.is_empty():
		context_pools = p_context_pools.duplicate(true)
	waiting_opponent = bool(context_pools.get("waiting_opponent", false))
	_pick_selected_id = String(pack_items[0]["id"]) if not pack_items.is_empty() else ""
	_rebuild_physical_cards(true)
	queue_redraw()


func show_final_select(
	p_name: String,
	dual_flag: bool,
	roles: Array,
	talents: Array,
	cards: Array,
	initial_preview: Dictionary
) -> void:
	visible = true
	peeking_board = false
	waiting_opponent = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	phase = "setup_select"
	select_step = 3
	active_player_name = p_name
	dual_role_mode = dual_flag
	role_pool = roles
	talent_pool = talents
	hand_pool = cards
	selected_roles.clear()
	selected_talents.clear()
	selected_cards.clear()

	var need_roles := 2 if dual_flag else 1
	for i in range(mini(need_roles, roles.size())):
		selected_roles.append(String(roles[i]["id"]))
	for i in range(mini(2, talents.size())):
		selected_talents.append(String(talents[i]["id"]))

	preview_result = initial_preview
	_last_rem_stamina = int(initial_preview.get("remaining_stamina", 40))
	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards(true)
	queue_redraw()


func set_select_step(step_num: int) -> void:
	# 兼容旧外部调用：同屏选配模式下三区已全部同屏展示，仅刷新选中态与角标
	select_step = clampi(step_num, 1, 3)
	if phase == "setup_select":
		_rebuild_physical_cards(false)
	queue_redraw()


func update_preview_result(prev: Dictionary) -> void:
	var new_rem := int(prev.get("remaining_stamina", 40))
	if _last_rem_stamina != -999 and new_rem != _last_rem_stamina:
		_stamina_pulse = 1.0
	_last_rem_stamina = new_rem
	preview_result = prev
	if phase == "setup_select":
		for c_it in hand_pool:
			var cid := String((c_it as Dictionary).get("id", ""))
			if _hand_card_nodes.has(cid):
				var pc: Control = _hand_card_nodes[cid]
				if pc != null and is_instance_valid(pc):
					var state_d := _build_setup_card_state(c_it as Dictionary, selected_cards.has(cid), false)
					pc.set_state_info(state_d)
	queue_redraw()
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _clear_spawned_cards() -> void:
	_hand_card_nodes.clear()
	if _card_container == null:
		return
	for c in _spawned_cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_spawned_cards.clear()


func _get_reference_roles() -> Array:
	var dr: Array = context_pools.get("drafted_roles", [])
	if not dr.is_empty():
		return dr
	var ir: Array = context_pools.get("initial_roles", [])
	if not ir.is_empty():
		return ir
	return role_pool


func _get_reference_talents() -> Array:
	var dt: Array = context_pools.get("drafted_talents", [])
	if not dt.is_empty():
		return dt
	var it: Array = context_pools.get("initial_talents", [])
	if not it.is_empty():
		return it
	return talent_pool


func _get_reference_cards() -> Array:
	var dc: Array = context_pools.get("drafted_cards", [])
	return dc


func _rebuild_physical_cards(animate_entrance: bool = false) -> void:
	_clear_spawned_cards()
	if _card_container == null:
		return
	_card_container.visible = not peeking_board
	if peeking_board:
		if _badge_overlay != null:
			_badge_overlay.queue_redraw()
		return

	var w := size.x if size.x > 400.0 else 1920.0
	if phase != "setup_select":
		_build_draft_stage_cards(w, animate_entrance)
	else:
		_build_simultaneous_select_cards(animate_entrance)

	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _build_draft_stage_cards(w: float, animate_entrance: bool) -> void:
	# 1. 上半区：当前正在传阅挑选的轮抽牌包
	var cnt := draft_pack.size()
	if cnt > 0:
		var sc := 1.12 if cnt <= 5 else 0.98
		var cw := 188.0 * sc
		var gap := 28.0 if cnt <= 5 else 18.0
		var total_w := float(cnt) * cw + float(maxi(0, cnt - 1)) * gap
		var sx := (w - total_w) * 0.5
		var sy := 152.0
		for i in range(cnt):
			var item: Dictionary = draft_pack[i]
			var iid := String(item.get("id", ""))
			var sel := _pick_selected_id == iid
			var pc := _make_item_card(draft_kind, item, sel)
			pc.pivot_offset = Vector2.ZERO
			var tpos := Vector2(sx + float(i) * (cw + gap), sy + (-12.0 if sel else 0.0))
			_place_card_top_left(pc, sc, tpos, i, animate_entrance)
			var cap_id := iid
			pc.card_pressed.connect(func(_cid: String):
				if waiting_opponent:
					return
				Sfx.play_card_hover()
				_pick_selected_id = cap_id
				_rebuild_physical_cards(false)
				queue_redraw()
			)
			_bind_clamped_hover_zoom(pc, sc, 1.24, tpos)
			_card_container.add_child(pc)
			_spawned_cards.append(pc)

	# 2. 下半区常驻参考席：随时看清自己的【角色与天赋】或【已留手牌】
	var dock_x := 52.0
	var dock_w := w - 104.0
	var dock_card_y := 654.0

	if ref_tab == "roles_talents":
		var r_list := _get_reference_roles()
		var t_list := _get_reference_talents()
		var total_n := r_list.size() + t_list.size()
		if total_n == 0:
			return
		var divider_space := 34.0 if (not r_list.is_empty() and not t_list.is_empty()) else 0.0
		var gap_r := 12.0
		var max_sc := (dock_w - divider_space - float(maxi(0, total_n - 1)) * gap_r) / (188.0 * float(total_n))
		var r_sc := clampf(max_sc, 0.72, 0.92)
		var rcw := 188.0 * r_sc
		var row_tot := float(total_n) * rcw + float(maxi(0, total_n - 1)) * gap_r + divider_space
		var rx := dock_x + (dock_w - row_tot) * 0.5
		var ry := dock_card_y + (386.0 - 268.0 * r_sc) * 0.5

		for ri in range(r_list.size()):
			var rd: Dictionary = r_list[ri]
			var rpc := _make_item_card("role", rd, false)
			rpc.pivot_offset = Vector2.ZERO
			var rpos := Vector2(rx, ry)
			rpc.scale = Vector2(r_sc, r_sc)
			rpc.position = rpos
			_bind_clamped_hover_zoom(rpc, r_sc, 1.22, rpos)
			_card_container.add_child(rpc)
			_spawned_cards.append(rpc)
			rx += rcw + gap_r

		if divider_space > 0.0:
			rx += divider_space - gap_r

		for ti in range(t_list.size()):
			var td: Dictionary = t_list[ti]
			var tpc := _make_item_card("talent", td, false)
			tpc.pivot_offset = Vector2.ZERO
			var tpos2 := Vector2(rx, ry)
			tpc.scale = Vector2(r_sc, r_sc)
			tpc.position = tpos2
			_bind_clamped_hover_zoom(tpc, r_sc, 1.22, tpos2)
			_card_container.add_child(tpc)
			_spawned_cards.append(tpc)
			rx += rcw + gap_r
	else:
		var c_list := _get_reference_cards()
		if c_list.is_empty():
			return
		var c_n := c_list.size()
		var c_gap := 12.0
		var c_sc := clampf((dock_w - float(maxi(0, c_n - 1)) * c_gap) / (188.0 * float(c_n)), 0.72, 0.92)
		var ccw := 188.0 * c_sc
		var c_tot := float(c_n) * ccw + float(maxi(0, c_n - 1)) * c_gap
		var cx := dock_x + (dock_w - c_tot) * 0.5
		var cy := dock_card_y + (386.0 - 268.0 * c_sc) * 0.5
		for ci in range(c_n):
			var cd: Dictionary = c_list[ci]
			var cpc := _make_item_card("card", cd, false)
			cpc.pivot_offset = Vector2.ZERO
			var cpos := Vector2(cx + float(ci) * (ccw + c_gap), cy)
			cpc.scale = Vector2(c_sc, c_sc)
			cpc.position = cpos
			_bind_clamped_hover_zoom(cpc, c_sc, 1.22, cpos)
			_card_container.add_child(cpc)
			_spawned_cards.append(cpc)


func _build_simultaneous_select_cards(animate_entrance: bool) -> void:
	# 区域 1（左上 Rect2(24, 74, 1108, 340)）：1 选择角色
	var r_cnt := role_pool.size()
	if r_cnt > 0:
		var avail_rw := 1076.0
		var r_gap := 18.0 if r_cnt <= 5 else 10.0
		var r_sc := clampf((avail_rw - float(maxi(0, r_cnt - 1)) * r_gap) / (188.0 * float(r_cnt)), 0.74, 0.96)
		var rw := 188.0 * r_sc
		var rh := 268.0 * r_sc
		var r_tot := float(r_cnt) * rw + float(maxi(0, r_cnt - 1)) * r_gap
		var rx0 := 24.0 + (1108.0 - r_tot) * 0.5
		var ry0 := 116.0 + (292.0 - rh) * 0.5
		for i in range(r_cnt):
			var r_it: Dictionary = role_pool[i]
			var rid := String(r_it.get("id", ""))
			var r_sel := selected_roles.has(rid)
			var rpc := _make_item_card("role", r_it, r_sel)
			rpc.pivot_offset = Vector2.ZERO
			var rpos := Vector2(rx0 + float(i) * (rw + r_gap), ry0 + (-8.0 if r_sel else 0.0))
			_place_card_top_left(rpc, r_sc, rpos, i, animate_entrance)
			var cap_r := rid
			rpc.card_pressed.connect(func(_cid: String):
				if waiting_opponent:
					return
				Sfx.play_card_hover()
				_toggle_pool_item("role", cap_r)
			)
			_bind_clamped_hover_zoom(rpc, r_sc, 1.26, rpos)
			_card_container.add_child(rpc)
			_spawned_cards.append(rpc)

	# 区域 2（右上 Rect2(1146, 74, 750, 340)）：2 选择天赋
	var t_cnt := talent_pool.size()
	if t_cnt > 0:
		var avail_tw := 722.0
		var t_gap := 12.0
		var t_sc := clampf((avail_tw - float(maxi(0, t_cnt - 1)) * t_gap) / (188.0 * float(t_cnt)), 0.76, 0.90)
		var tw := 188.0 * t_sc
		var th := 268.0 * t_sc
		var t_tot := float(t_cnt) * tw + float(maxi(0, t_cnt - 1)) * t_gap
		var tx0 := 1146.0 + (750.0 - t_tot) * 0.5
		var ty0 := 116.0 + (292.0 - th) * 0.5
		for j in range(t_cnt):
			var t_it: Dictionary = talent_pool[j]
			var tid := String(t_it.get("id", ""))
			var t_sel := selected_talents.has(tid)
			var tpc := _make_item_card("talent", t_it, t_sel)
			tpc.pivot_offset = Vector2.ZERO
			var tpos := Vector2(tx0 + float(j) * (tw + t_gap), ty0 + (-8.0 if t_sel else 0.0))
			_place_card_top_left(tpc, t_sc, tpos, r_cnt + j, animate_entrance)
			var cap_t := tid
			tpc.card_pressed.connect(func(_cid: String):
				if waiting_opponent:
					return
				Sfx.play_card_hover()
				_toggle_pool_item("talent", cap_t)
			)
			_bind_clamped_hover_zoom(tpc, t_sc, 1.26, tpos)
			_card_container.add_child(tpc)
			_spawned_cards.append(tpc)

	# 区域 3（左下 Rect2(24, 426, 1412, 634)）：3 购买起始手牌（2×5 矩阵，支持快捷排序）
	var sorted_hand := _get_sorted_hand_pool()
	var c_cnt := sorted_hand.size()
	if c_cnt > 0:
		var cols := 5
		var c_sc := 0.96
		var cw2 := 188.0 * c_sc
		var ch2 := 268.0 * c_sc
		var gx := 42.0
		var gy := 28.0
		var row_w := float(cols) * cw2 + float(cols - 1) * gx
		var sx2 := 24.0 + (1412.0 - row_w) * 0.5
		var sy2 := 486.0
		for idx in range(c_cnt):
			var c_it: Dictionary = sorted_hand[idx]
			var cid := String(c_it.get("id", ""))
			var c_sel := selected_cards.has(cid)
			var cpc := _make_item_card("card", c_it, c_sel)
			cpc.pivot_offset = Vector2.ZERO
			var col_i := idx % cols
			var row_i := idx / cols
			var cpos := Vector2(
				sx2 + float(col_i) * (cw2 + gx),
				sy2 + float(row_i) * (ch2 + gy) + (-8.0 if c_sel else 0.0)
			)
			_place_card_top_left(cpc, c_sc, cpos, idx, animate_entrance)
			var cap_c := cid
			cpc.card_pressed.connect(func(_cid2: String):
				if waiting_opponent:
					return
				Sfx.play_chip_clink(1)
				_toggle_pool_item("card", cap_c)
			)
			_bind_clamped_hover_zoom(cpc, c_sc, 1.26, cpos)
			_card_container.add_child(cpc)
			_spawned_cards.append(cpc)
			_hand_card_nodes[cid] = cpc


func _get_sorted_hand_pool() -> Array:
	var arr := hand_pool.duplicate()
	if hand_sort_key == "default" or arr.size() <= 1:
		return arr
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match hand_sort_key:
			"tag":
				var ta := _card_primary_tag_order(a)
				var tb := _card_primary_tag_order(b)
				if ta != tb:
					return ta < tb
				return int(a.get("cost", 0)) < int(b.get("cost", 0))
			"cost":
				var ca := int(a.get("cost", 0))
				var cb := int(b.get("cost", 0))
				if ca != cb:
					return ca < cb
				return String(a.get("id", "")) < String(b.get("id", ""))
			"type":
				var tya := _card_type_order(String(a.get("type", "green")))
				var tyb := _card_type_order(String(b.get("type", "green")))
				if tya != tyb:
					return tya < tyb
				return int(a.get("cost", 0)) < int(b.get("cost", 0))
			"vp":
				var va := PhysicalCardScript.calc_dict_vp_sort_weight(a)
				var vb := PhysicalCardScript.calc_dict_vp_sort_weight(b)
				if va != vb:
					return va > vb
				return int(a.get("cost", 0)) > int(b.get("cost", 0))
		return false
	)
	return arr


func _card_primary_tag_order(c: Dictionary) -> int:
	for t in c.get("tags", []):
		var ts := String(t)
		if ts != "event":
			var idx := GameDB.TAG_ORDER.find(ts)
			return idx if idx >= 0 else 98
	return 99


func _card_type_order(t: String) -> int:
	match t:
		"green": return 0
		"blue": return 1
		"red": return 2
	return 3


func _place_card_top_left(pc: Control, sc: float, target_pos: Vector2, idx: int, animate: bool) -> void:
	pc.scale = Vector2(sc, sc)
	if not animate or DisplayServer.get_name() == "headless":
		pc.position = target_pos
		return
	pc.position = target_pos + Vector2(0.0, 26.0)
	pc.modulate = Color(1, 1, 1, 0.0)
	var tw := pc.create_tween()
	tw.tween_interval(minf(0.28, float(idx) * 0.025))
	tw.tween_property(pc, "position", target_pos, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pc, "modulate:a", 1.0, 0.16)


func _bind_clamped_hover_zoom(pc: Control, base_sc: float, hover_sc: float, rest_pos: Vector2) -> void:
	pc.z_index = 5
	pc.card_hovered.connect(func(cid: String, hov: bool):
		if not is_instance_valid(pc):
			return
		pc.z_index = 95 if hov else 5
		if pc.get_card_kind() == "card":
			var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
			if not cdef.is_empty():
				var is_sel := selected_cards.has(cid) or (_pick_selected_id == cid and phase != "setup_select")
				pc.set_state_info(_build_setup_card_state(cdef, is_sel, hov))
		var tw := pc.create_tween()
		if hov:
			var center_pt := rest_pos + Vector2(188.0, 268.0) * (base_sc * 0.5)
			var zoom_sz := Vector2(188.0, 268.0) * hover_sc
			var hx := clampf(center_pt.x - zoom_sz.x * 0.5, 16.0, 1920.0 - zoom_sz.x - 16.0)
			var hy := clampf(center_pt.y - zoom_sz.y * 0.5, 70.0, 1080.0 - zoom_sz.y - 14.0)
			tw.tween_property(pc, "scale", Vector2(hover_sc, hover_sc), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "position", Vector2(hx, hy), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(pc, "scale", Vector2(base_sc, base_sc), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "position", rest_pos, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)


func _build_setup_card_state(data: Dictionary, sel: bool, hov: bool) -> Dictionary:
	var st := {
		"playable": true,
		"selected": sel,
		"show_quote": hov
	}
	if phase == "setup_select":
		var req: Dictionary = data.get("requirements", {})
		if not req.is_empty():
			st["req_met"] = _eval_setup_card_req_met(req)
	return st


func _eval_setup_card_req_met(req: Dictionary) -> bool:
	var p: Dictionary = preview_result.get("player", {})
	var tags: Dictionary = _compute_preview_tags()
	var san := int(p.get("sanity", 70))
	var bond_v := int(p.get("bond", 25))
	var res: Dictionary = p.get("resources", {})

	if req.has("minTruth") and int(tags.get("truth", 0)) < int(req["minTruth"]):
		return false
	if req.has("minTag"):
		var mt: Dictionary = req["minTag"]
		if int(tags.get(String(mt.get("tag", "")), 0)) < int(mt.get("count", 1)):
			return false
	if req.has("minSanity") and san < int(req["minSanity"]):
		return false
	if req.has("minBond") and bond_v < int(req["minBond"]):
		return false
	if req.has("minChaos") and 0 < int(req["minChaos"]):
		return false
	if req.has("maxChaos") and 0 > int(req["maxChaos"]):
		return false
	if req.has("minAuthority") and 0 < int(req["minAuthority"]):
		return false
	if req.has("minRoute") and 0 < int(req["minRoute"]):
		return false
	if req.has("minResource"):
		var mr: Dictionary = req["minResource"]
		if int(res.get(String(mr.get("resource", "")), 0)) < int(mr.get("count", 1)):
			return false
	if req.has("minPersonRelations") and int(req["minPersonRelations"]) > 0:
		return false
	if req.has("familiarWithPanelOrMinTag"):
		var fp: Dictionary = req["familiarWithPanelOrMinTag"]
		if int(tags.get(String(fp.get("tag", "")), 0)) < int(fp.get("count", 1)):
			return false
	return true


func _compute_preview_tags() -> Dictionary:
	var p: Dictionary = preview_result.get("player", {})
	var tags: Dictionary = {}
	for rid in selected_roles:
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid), {})
		for tg in rdef.get("tags", []):
			tags[String(tg)] = int(tags.get(String(tg), 0)) + 1
	for tid in selected_talents:
		var tdef: Dictionary = GameDB.talents_by_id.get(String(tid), {})
		for tg2 in tdef.get("tags", []):
			tags[String(tg2)] = int(tags.get(String(tg2), 0)) + 1
	for btg in p.get("bonusTags", []):
		tags[String(btg)] = int(tags.get(String(btg), 0)) + 1
	return tags


func _make_item_card(kind: String, data: Dictionary, sel: bool) -> Control:
	var pc := PhysicalCardScript.new()
	match kind:
		"role":
			pc.setup_role_card(data, sel)
		"talent":
			pc.setup_talent_card(data, sel)
		_:
			pc.setup_card(data, _build_setup_card_state(data, sel, false))
	return pc


func _toggle_pool_item(kind: String, id_str: String) -> void:
	var need_r := 2 if dual_role_mode else 1
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	match kind:
		"role":
			if selected_roles.has(id_str):
				if selected_roles.size() > 1:
					selected_roles.erase(id_str)
			else:
				if selected_roles.size() >= need_r:
					selected_roles.pop_front()
				selected_roles.append(id_str)
		"talent":
			if selected_talents.has(id_str):
				selected_talents.erase(id_str)
			else:
				if selected_talents.size() >= 2:
					selected_talents.pop_front()
				selected_talents.append(id_str)
		"card":
			if selected_cards.has(id_str):
				selected_cards.erase(id_str)
			else:
				var start_sta := int(preview_result.get("starting_stamina", 40))
				if (selected_cards.size() + 1) * buy_cost <= start_sta:
					selected_cards.append(id_str)
				else:
					Sfx.play_error()
					return
	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards(false)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _peek_rect.has_point(mpos):
			h = "peek"
		elif not peeking_board and _back_box_rect.has_point(mpos):
			h = "back_box"
		elif not peeking_board and _archive_rect.has_point(mpos):
			h = "archive"
		elif not peeking_board and _confirm_rect.has_point(mpos):
			h = "confirm"
		elif not peeking_board:
			for k in _ref_tab_rects.keys():
				if (_ref_tab_rects[k] as Rect2).has_point(mpos):
					h = "rtab:" + String(k)
					break
			if h == "":
				for sk in _hand_sort_rects.keys():
					if (_hand_sort_rects[sk] as Rect2).has_point(mpos):
						h = "hsort:" + String(sk)
						break
		if h != _hover_btn:
			_hover_btn = h
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _peek_rect.has_point(mpos):
			Sfx.play_button()
			peeking_board = not peeking_board
			_rebuild_physical_cards(false)
			peek_board_toggled.emit(peeking_board)
			queue_redraw()
			return
		if peeking_board:
			return

		if _back_box_rect.has_point(mpos):
			Sfx.play_button()
			back_to_title_requested.emit()
			return

		if _archive_rect.has_point(mpos):
			Sfx.play_button()
			open_archive_requested.emit()
			return

		for k in _ref_tab_rects.keys():
			if (_ref_tab_rects[k] as Rect2).has_point(mpos):
				Sfx.play_button()
				ref_tab = String(k)
				_rebuild_physical_cards(false)
				queue_redraw()
				return

		for sk in _hand_sort_rects.keys():
			if (_hand_sort_rects[sk] as Rect2).has_point(mpos):
				Sfx.play_card_hover(0.06)
				hand_sort_key = String(sk)
				_rebuild_physical_cards(false)
				queue_redraw()
				return

		if _confirm_rect.has_point(mpos):
			if waiting_opponent:
				return
			if phase != "setup_select":
				if not _pick_selected_id.is_empty():
					Sfx.play_card_draw()
					draft_card_picked.emit(_pick_selected_id)
				return
			var need_r := 2 if dual_role_mode else 1
			var roles_ok := selected_roles.size() == need_r
			var talents_ok := selected_talents.size() == mini(2, talent_pool.size())
			var sta_ok := bool(preview_result.get("valid", true))
			if roles_ok and talents_ok and sta_ok:
				Sfx.play_stamp()
				loadout_confirmed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
			else:
				Sfx.play_error()


func _get_active_livery() -> Dictionary:
	var rid := "R01"
	if not selected_roles.is_empty():
		rid = String(selected_roles[0])
	elif draft_kind == "role" and not _pick_selected_id.is_empty():
		rid = _pick_selected_id
	else:
		var r_refs := _get_reference_roles()
		if not r_refs.is_empty():
			rid = String((r_refs[0] as Dictionary).get("id", "R01"))
	return GameDB.get_role_livery(rid)


func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_ref_tab_rects.clear()
	_hand_sort_rects.clear()

	var liv := _get_active_livery()
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]

	_peek_rect = Rect2(w - 196.0, 11.0, 172.0, 42.0)
	if peeking_board:
		GameDB.draw_panel_pod(self, _peek_rect, role_prim, role_acc, 12, 16, 0.42, 2)
		draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 28.0), "◂ 返回准备", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 16, Color("#FFFFFF"))
		return

	# 全屏深石墨台面 + 角色专属涂装微光
	draw_rect(Rect2(0, 0, w, h), Color("#11151D"), true)
	draw_circle(Vector2(w * 0.48, h * 0.44), 560.0, Color(role_prim.r, role_prim.g, role_prim.b, 0.14))

	# 顶部锚定导航栏（64px）
	draw_rect(Rect2(0, 0, w, 64.0), Color("#0C0F15"), true)
	draw_line(Vector2(0, 64.0), Vector2(w, 64.0), role_prim, 2.0)

	_back_box_rect = Rect2(24.0, 11.0, 118.0, 42.0)
	var b_hov := _hover_btn == "back_box"
	GameDB.draw_pill(self, _back_box_rect, Color("#242C3B") if b_hov else Color("#181D27"), role_acc if b_hov else Color("#333E52"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_back_box_rect.position.x, _back_box_rect.position.y + 27.5), "◂ 主菜单", HORIZONTAL_ALIGNMENT_CENTER, _back_box_rect.size.x, 15, Color("#E2E8F0"))

	_archive_rect = Rect2(152.0, 11.0, 88.0, 42.0)
	var a_hov := _hover_btn == "archive"
	GameDB.draw_pill(self, _archive_rect, Color("#242C3B") if a_hov else Color("#181D27"), role_acc if a_hov else Color("#333E52"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_archive_rect.position.x, _archive_rect.position.y + 27.5), "病历", HORIZONTAL_ALIGNMENT_CENTER, _archive_rect.size.x, 15, Color("#E2E8F0"))

	var pk_hov := _hover_btn == "peek"
	GameDB.draw_pill(self, _peek_rect, role_prim if pk_hov else Color("#181D27"), role_acc if pk_hov else Color("#333E52"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 27.5), "预览医院地图", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 15, Color("#F8FAFC"))

	if phase != "setup_select":
		_draw_draft_chrome(w, h, role_prim, role_acc)
	else:
		_draw_simultaneous_select_chrome(w, h, role_prim, role_acc)


func _draw_draft_chrome(w: float, h: float, role_prim: Color, role_acc: Color) -> void:
	var step_title := "第 1 轮手牌轮抽"
	var sub_hint := "从当前牌包留下 1 张，其余传给对手（下方随时可对照自己的角色与天赋）"
	match phase:
		"setup_draft_hand_2":
			step_title = "第 2 轮手牌轮抽"
			sub_hint = "继续留下 1 张起始候选牌，其余传给对手"
		"setup_draft_talent":
			step_title = "天赋轮抽"
			sub_hint = "从手头的天赋中留下 1 张，其余传给对手"
		"setup_draft_role":
			step_title = "角色轮抽"
			sub_hint = "从手头的角色中留下 1 张，其余传给对手"

	draw_string(GameDB.font_bold, Vector2(0, 43.0), "%s  ·  %s" % [step_title, active_player_name], HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color("#F8FAFC"))
	draw_string(GameDB.font_sans, Vector2(0, 106.0), sub_hint, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color("#93C5FD"))

	_confirm_rect = Rect2((w - 308.0) * 0.5, 496.0, 308.0, 56.0)
	var chov := _hover_btn == "confirm" and not waiting_opponent
	if waiting_opponent:
		var pulse_w := 0.5 + 0.5 * sin(_anim_t * 4.0)
		GameDB.draw_panel_pod(self, _confirm_rect, Color("#1E293B"), Color("#60A5FA", 0.5 + 0.4 * pulse_w), 14, 12, 0.30, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 36.0), "等待对手选牌...", HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 19, Color("#93C5FD"))
	else:
		GameDB.draw_panel_pod(self, _confirm_rect, role_prim.lightened(0.10) if chov else role_prim, role_acc, 14, 16, 0.40, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 36.0), "留下这张 ▸", HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 20, Color("#FFFFFF"))

	# 下半区常驻参考席底舱（彻底告别盲抽！）
	var dock := Rect2(36.0, 576.0, w - 72.0, h - 594.0)
	GameDB.draw_panel_pod(self, dock, Color("#171C26", 0.94), Color("#364154"), 16, 18, 0.36, 1)
	var dock_hdr := Rect2(dock.position.x, dock.position.y, dock.size.x, 50.0)
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = Color("#0F131B")
	d_sb.corner_radius_top_left = 16
	d_sb.corner_radius_top_right = 16
	d_sb.border_width_bottom = 1
	d_sb.border_color = Color("#2E384B")
	d_sb.anti_aliasing = true
	draw_style_box(d_sb, dock_hdr)

	var r_cnt := _get_reference_roles().size()
	var t_cnt := _get_reference_talents().size()
	var c_cnt := _get_reference_cards().size()

	var t1_r := Rect2(dock.position.x + 18.0, dock.position.y + 8.0, 206.0, 34.0)
	var t2_r := Rect2(t1_r.end.x + 10.0, dock.position.y + 8.0, 174.0, 34.0)
	_ref_tab_rects["roles_talents"] = t1_r
	_ref_tab_rects["drafted_cards"] = t2_r

	var sel1 := (ref_tab == "roles_talents")
	GameDB.draw_pill(self, t1_r, role_prim if sel1 else Color("#1D2432"), role_acc if sel1 else Color("#3E4A5E"), 1, 9)
	draw_string(GameDB.font_bold, Vector2(t1_r.position.x, t1_r.position.y + 22.5), "角色 %d · 天赋 %d" % [r_cnt, t_cnt], HORIZONTAL_ALIGNMENT_CENTER, t1_r.size.x, 13, Color("#FFFFFF") if sel1 else Color("#CBD5E1"))

	var sel2 := (ref_tab == "drafted_cards")
	GameDB.draw_pill(self, t2_r, role_prim if sel2 else Color("#1D2432"), role_acc if sel2 else Color("#3E4A5E"), 1, 9)
	draw_string(GameDB.font_bold, Vector2(t2_r.position.x, t2_r.position.y + 22.5), "已留手牌 %d" % c_cnt, HORIZONTAL_ALIGNMENT_CENTER, t2_r.size.x, 13, Color("#FFFFFF") if sel2 else Color("#CBD5E1"))

	var clean_sum := drafted_Summary_text.replace("记忆", "手牌").replace("特质", "天赋").replace("身份", "角色")
	if not clean_sum.is_empty():
		draw_string(GameDB.font_bold, Vector2(dock.end.x - 460.0, dock.position.y + 31.0), clean_sum, HORIZONTAL_ALIGNMENT_RIGHT, 438.0, 14, role_acc)

	if ref_tab == "drafted_cards" and c_cnt == 0:
		draw_string(GameDB.font_sans, Vector2(dock.position.x, dock.get_center().y + 16.0), "尚未留下手牌，可在上方挑选第 1 张", HORIZONTAL_ALIGNMENT_CENTER, dock.size.x, 15, Color("#94A3B8"))


func _draw_section_header(pod: Rect2, step_num: String, title_str: String, right_str: String, accent_col: Color) -> void:
	var hdr := Rect2(pod.position.x, pod.position.y, pod.size.x, 36.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0E131B")
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.border_width_bottom = 2
	sb.border_color = accent_col
	sb.anti_aliasing = true
	draw_style_box(sb, hdr)

	var c_pt := Vector2(hdr.position.x + 22.0, hdr.get_center().y)
	draw_circle(c_pt, 11.0, accent_col)
	draw_string(GameDB.font_num, Vector2(c_pt.x - 11.0, c_pt.y + 5.0), step_num, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 13, Color("#FFFFFF"))
	draw_string(GameDB.font_bold, Vector2(hdr.position.x + 40.0, hdr.position.y + 24.0), title_str, HORIZONTAL_ALIGNMENT_LEFT, 320.0, 16, Color("#F8FAFC"))
	if not right_str.is_empty():
		draw_string(GameDB.font_bold, Vector2(hdr.end.x - 320.0, hdr.position.y + 23.5), right_str, HORIZONTAL_ALIGNMENT_RIGHT, 304.0, 13, accent_col.lightened(0.25))


func _draw_simultaneous_select_chrome(w: float, _h: float, role_prim: Color, role_acc: Color) -> void:
	draw_string(GameDB.font_bold, Vector2(0, 42.0), "开局准备  ·  %s" % active_player_name, HORIZONTAL_ALIGNMENT_CENTER, w, 23, Color("#F8FAFC"))

	var need_r := 2 if dual_role_mode else 1
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	var start_sta := int(preview_result.get("starting_stamina", 40))
	var spend_sta := selected_cards.size() * buy_cost
	var rem_sta := int(preview_result.get("remaining_stamina", start_sta - spend_sta))
	var valid := bool(preview_result.get("valid", rem_sta >= 0)) and selected_roles.size() == need_r and selected_talents.size() == mini(2, talent_pool.size())

	# 1. 左上角色池舱
	var pod_role := Rect2(24.0, 74.0, 1108.0, 340.0)
	GameDB.draw_panel_pod(self, pod_role, Color("#171C26", 0.92), role_prim.lerp(Color("#475569"), 0.4), 14, 14, 0.28, 1)
	_draw_section_header(pod_role, "1", "选择角色", "已选 %d / %d" % [selected_roles.size(), need_r], role_prim)

	# 2. 右上天赋池舱
	var pod_talent := Rect2(1146.0, 74.0, 750.0, 340.0)
	GameDB.draw_panel_pod(self, pod_talent, Color("#171C26", 0.92), Color("#7C3AED", 0.55), 14, 14, 0.28, 1)
	_draw_section_header(pod_talent, "2", "选择天赋", "免费选 %d / %d" % [selected_talents.size(), mini(2, talent_pool.size())], Color("#7C3AED"))

	# 3. 左下起始手牌池舱（带快捷整理按钮）
	var pod_hand := Rect2(24.0, 426.0, 1412.0, 634.0)
	GameDB.draw_panel_pod(self, pod_hand, Color("#171C26", 0.92), Color("#D97706", 0.55), 14, 14, 0.28, 1)
	_draw_section_header(pod_hand, "3", "购买起始手牌", "每张 %d 体力  ·  已选 %d 张（-%d 体力）" % [buy_cost, selected_cards.size(), spend_sta], Color("#D97706"))

	var sort_opts := [
		{"k": "default", "l": "默认"},
		{"k": "tag", "l": "牌标"},
		{"k": "cost", "l": "费用"},
		{"k": "type", "l": "类型"},
		{"k": "vp", "l": "因果力"}
	]
	var spx := pod_hand.position.x + 216.0
	for so in sort_opts:
		var sk := String(so["k"])
		var sl := String(so["l"])
		var sw_b := GameDB.font_bold.get_string_size(sl, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x + 18.0
		var srect := Rect2(spx, pod_hand.position.y + 7.0, sw_b, 22.0)
		_hand_sort_rects[sk] = srect
		var ssel := (hand_sort_key == sk)
		var shov := (_hover_btn == ("hsort:" + sk))
		var sbg := Color("#D97706") if ssel else (Color("#263145") if shov else Color("#181E2A"))
		GameDB.draw_pill(self, srect, sbg, Color("#FEF08A") if ssel else Color("#3E4A5E"), 1, 11)
		draw_string(GameDB.font_bold, Vector2(srect.position.x, srect.position.y + 15.2), sl, HORIZONTAL_ALIGNMENT_CENTER, sw_b, 11, Color("#FFFFFF") if ssel else Color("#CBD5E1"))
		spx += sw_b + 5.0

	# 4. 右下实时属性与体力总览台（Rect2(1450, 426, 446, 634)）
	var sum_pod := Rect2(1450.0, 426.0, 446.0, 634.0)
	GameDB.draw_panel_pod(self, sum_pod, Color("#151923", 0.96), role_acc, 16, 18, 0.38, 2)

	var shdr := Rect2(sum_pod.position.x, sum_pod.position.y, sum_pod.size.x, 46.0)
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color("#0D1118")
	ssb.corner_radius_top_left = 16
	ssb.corner_radius_top_right = 16
	ssb.border_width_bottom = 2
	ssb.border_color = role_prim
	ssb.anti_aliasing = true
	draw_style_box(ssb, shdr)
	draw_string(GameDB.font_bold, Vector2(shdr.position.x + 20.0, shdr.position.y + 30.0), "当前配置与第 1 天起点", HORIZONTAL_ALIGNMENT_LEFT, 360.0, 17, Color("#F8FAFC"))

	var sy := sum_pod.position.y + 60.0
	var sx := sum_pod.position.x + 18.0
	var sw := sum_pod.size.x - 36.0

	# 已选角色头像与名称条
	var role_box := Rect2(sx, sy, sw, 74.0)
	GameDB.draw_pill(self, role_box, Color("#1D2330"), role_prim, 1, 12)
	if not selected_roles.is_empty():
		var r0 := String(selected_roles[0])
		var ptex := GameDB.get_role_portrait(r0)
		if ptex != null:
			draw_texture_rect(ptex, Rect2(role_box.position.x + 10.0, role_box.position.y + 9.0, 56.0, 56.0), false)
		var rnames: Array[String] = []
		for r_id_v in selected_roles:
			var rd: Dictionary = GameDB.roles_by_id.get(String(r_id_v), {})
			rnames.append(String(rd.get("name", r_id_v)))
		draw_string(GameDB.font_bold, Vector2(role_box.position.x + 78.0, role_box.position.y + 32.0), " / ".join(rnames), HORIZONTAL_ALIGNMENT_LEFT, sw - 90.0, 16, Color("#FFFFFF"))
		var tnames: Array[String] = []
		for t_id_v in selected_talents:
			var td: Dictionary = GameDB.talents_by_id.get(String(t_id_v), {})
			tnames.append(String(td.get("name", t_id_v)))
		var t_line := ("天赋：" + " · ".join(tnames)) if not tnames.is_empty() else "请选择 2 项天赋"
		draw_string(GameDB.font_sans, Vector2(role_box.position.x + 78.0, role_box.position.y + 56.0), t_line, HORIZONTAL_ALIGNMENT_LEFT, sw - 90.0, 13, Color("#C4B5FD"))
	sy += 86.0

	# 体力账本三栏（起始体力 - 买牌花费 = 剩余体力）
	var sta_box := Rect2(sx, sy, sw, 98.0)
	GameDB.draw_pill(self, sta_box, Color("#211C16"), Color("#F59E0B") if _stamina_pulse > 0.1 else Color("#92400E"), 1, 12)
	var col3 := sw / 3.0
	draw_string(GameDB.font_bold, Vector2(sx, sy + 28.0), "起始体力", HORIZONTAL_ALIGNMENT_CENTER, col3, 13, Color("#CBD5E1"))
	draw_string(GameDB.font_num, Vector2(sx, sy + 68.0), str(start_sta), HORIZONTAL_ALIGNMENT_CENTER, col3, 26, Color("#F8FAFC"))

	draw_string(GameDB.font_bold, Vector2(sx + col3, sy + 28.0), "买牌花费", HORIZONTAL_ALIGNMENT_CENTER, col3, 13, Color("#CBD5E1"))
	draw_string(GameDB.font_num, Vector2(sx + col3, sy + 68.0), "-%d" % spend_sta, HORIZONTAL_ALIGNMENT_CENTER, col3, 26, Color("#FCA5A5") if spend_sta > 0 else Color("#94A3B8"))

	var p_scale := 1.0 + _stamina_pulse * 0.12
	draw_string(GameDB.font_bold, Vector2(sx + col3 * 2.0, sy + 28.0), "剩余体力", HORIZONTAL_ALIGNMENT_CENTER, col3, 13, Color("#FDE68A"))
	draw_string(GameDB.font_num, Vector2(sx + col3 * 2.0, sy + 70.0), str(rem_sta), HORIZONTAL_ALIGNMENT_CENTER, col3, int(30.0 * p_scale), Color("#FDE047") if rem_sta >= 0 else Color("#FB7185"))
	sy += 112.0

	# 起始三围（实验价值 / 理智 / 羁绊）与六项属性一览
	var p_prev: Dictionary = preview_result.get("player", {})
	var exp_v := int(p_prev.get("expValue", 20))
	var san_v := int(p_prev.get("sanity", 70))
	var bond_v := int(p_prev.get("bond", 25))
	var vit_box := Rect2(sx, sy, sw, 52.0)
	GameDB.draw_pill(self, vit_box, Color("#1A202C"), Color("#334155"), 1, 10)
	var v_items := [
		{"ic": "expValue", "lbl": "实验价值", "v": exp_v, "c": Color("#FDE047")},
		{"ic": "sanity", "lbl": "理智", "v": san_v, "c": Color("#5EEAD4")},
		{"ic": "bond", "lbl": "羁绊", "v": bond_v, "c": Color("#F9A8D4")}
	]
	for vi in range(3):
		var vd: Dictionary = v_items[vi]
		var vx := sx + float(vi) * col3 + 12.0
		var vic := GameDB.get_res_icon(String(vd["ic"]))
		if vic != null:
			draw_texture_rect(vic, Rect2(vx, sy + 15.0, 20.0, 20.0), false)
		draw_string(GameDB.font_bold, Vector2(vx + 24.0, sy + 30.0), "%s %d" % [String(vd["lbl"]), int(vd["v"])], HORIZONTAL_ALIGNMENT_LEFT, col3 - 28.0, 13, vd["c"] as Color)
	sy += 64.0

	# 六项初始属性与非零起始资源（除体力外）
	var attrs: Dictionary = p_prev.get("attributes", {})
	var res_p: Dictionary = p_prev.get("resources", {})
	var attr_box := Rect2(sx, sy, sw, 106.0)
	GameDB.draw_pill(self, attr_box, Color("#1A202C"), Color("#334155"), 1, 10)
	var acw := (sw - 24.0) / 3.0
	for ai in range(6):
		var akey: String = GameDB.ATTR_ORDER[ai]
		var rkey: String = GameDB.RES_ORDER[ai]
		var aval := int(attrs.get(akey, 0))
		var rval := int(res_p.get(rkey, 0))
		var acol := ai % 3
		var arow := ai / 3
		var ax := sx + 8.0 + float(acol) * (acw + 4.0)
		var ay := sy + 9.0 + float(arow) * 46.0
		var ar_pill := Rect2(ax, ay, acw, 40.0)
		GameDB.draw_pill(self, ar_pill, Color("#111620"), Color("#2D384B"), 1, 7)
		var ric := GameDB.get_res_icon(rkey)
		if ric != null:
			draw_texture_rect(ric, Rect2(ax + 7.0, ay + 10.0, 20.0, 20.0), false)
		var as_txt := ("+%d" % aval) if aval >= 0 else str(aval)
		var extra_r := (" · 现%d" % rval) if (ai > 0 and rval > 0) else ""
		draw_string(GameDB.font_bold, Vector2(ax + 31.0, ay + 25.0), "%s %s%s" % [GameDB.attr_label(akey), as_txt, extra_r], HORIZONTAL_ALIGNMENT_LEFT, acw - 34.0, 12, Color("#93C5FD") if aval > 0 else (Color("#FCA5A5") if aval < 0 else Color("#CBD5E1")))
	sy += 118.0

	# 拥有的起始标志圆章条
	var p_tags := _compute_preview_tags()
	var tag_strip := Rect2(sx, sy, sw, 48.0)
	GameDB.draw_pill(self, tag_strip, Color("#1A202C"), Color("#334155"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(sx + 12.0, sy + 30.0), "起始标志", HORIZONTAL_ALIGNMENT_LEFT, 74.0, 13, Color("#94A3B8"))
	var t_x := sx + 88.0
	var any_tag := false
	for tk in GameDB.TAG_ORDER:
		var tc := int(p_tags.get(tk, 0))
		if tc > 0:
			any_tag = true
			var tic := GameDB.get_tag_icon(tk)
			if tic != null:
				draw_texture_rect(tic, Rect2(t_x, sy + 12.0, 24.0, 24.0), false)
			if tc > 1:
				draw_string(GameDB.font_num, Vector2(t_x + 25.0, sy + 30.0), "×%d" % tc, HORIZONTAL_ALIGNMENT_LEFT, 26.0, 12, Color("#FDE047"))
				t_x += 50.0
			else:
				t_x += 32.0
	if not any_tag:
		draw_string(GameDB.font_sans, Vector2(t_x, sy + 30.0), "无", HORIZONTAL_ALIGNMENT_LEFT, 80.0, 13, Color("#64748B"))

	# 底部确认出发大按钮
	_confirm_rect = Rect2(sx, sum_pod.end.y - 78.0, sw, 60.0)
	var chov := _hover_btn == "confirm" and not waiting_opponent
	if waiting_opponent:
		var pw := 0.5 + 0.5 * sin(_anim_t * 4.0)
		GameDB.draw_panel_pod(self, _confirm_rect, Color("#1E293B"), Color("#60A5FA", 0.5 + 0.4 * pw), 14, 12, 0.30, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 38.0), "等待对手确认...", HORIZONTAL_ALIGNMENT_CENTER, sw, 19, Color("#93C5FD"))
	else:
		var btn_fill := (role_prim.lightened(0.10) if chov else role_prim) if valid else Color("#334155")
		GameDB.draw_panel_pod(self, _confirm_rect, btn_fill, role_acc if valid else Color("#475569"), 14, 18 if valid else 0, 0.42, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 38.5), "开始第 1 天 ▸", HORIZONTAL_ALIGNMENT_CENTER, sw, 21, Color("#FFFFFF"))

	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _draw_top_badges() -> void:
	if phase != "setup_select" or peeking_board:
		return
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	for cid_v in selected_cards:
		var cid := String(cid_v)
		if _hand_card_nodes.has(cid):
			var node: Control = _hand_card_nodes[cid]
			if node != null and is_instance_valid(node):
				var cw := 188.0 * node.scale.x
				var tag_r := Rect2(node.position.x + (cw - 82.0) * 0.5, node.position.y - 21.0, 82.0, 22.0)
				GameDB.draw_pill(_badge_overlay, tag_r, Color("#D97706"), Color("#FEF08A"), 2, 11)
				_badge_overlay.draw_string(GameDB.font_bold, Vector2(tag_r.position.x, tag_r.position.y + 15.5), "✓ -%d 体力" % buy_cost, HORIZONTAL_ALIGNMENT_CENTER, 82.0, 12, Color("#FFFFFF"))
