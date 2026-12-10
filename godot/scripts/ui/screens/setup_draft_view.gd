class_name SetupDraftView
extends Control

## 《白屋 · 逃离圣心医院》开局轮抽与三步准备页（v2.3 规范定稿版 · 1920 × 1080）

signal draft_card_picked(item_id: String)
signal loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal peek_board_toggled(peeking: bool)
signal back_to_title_requested()
signal open_archive_requested()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const SETUP_TIP_CFG_PATH := "user://whiteroom_setup_tip_v23.cfg"

var phase: String = "setup_draft_hand_1"
var active_player_name: String = "玩家"
var dual_role_mode: bool = false
var draft_pack: Array = []
var draft_kind: String = "card"
var drafted_Summary_text: String = ""
var context_pools: Dictionary = {}
var waiting_opponent: bool = false
var ref_tab: String = "roles_talents"

var role_pool: Array = []
var talent_pool: Array = []
var hand_pool: Array = []

var selected_roles: Array = []
var selected_talents: Array = []
var selected_cards: Array = []
var preview_result: Dictionary = {}
var outside_preview_nodes: Array = []
var peeking_board: bool = false
var select_step: int = 1
var hand_sort_key: String = "default"

var _pick_selected_id: String = ""
var _card_container: Control
var _badge_overlay: Control
var _peek_return_hit: Control
var _spawned_cards: Array = []
var _hand_card_nodes: Dictionary = {}

var _confirm_rect: Rect2 = Rect2()
var _direct_start_rect: Rect2 = Rect2()
var _peek_rect: Rect2 = Rect2()
var _back_box_rect: Rect2 = Rect2()
var _archive_rect: Rect2 = Rect2()
var _help_btn_rect: Rect2 = Rect2()
var _tip_close_rect: Rect2 = Rect2()
var _ref_tab_rects: Dictionary = {}
var _step_tab_rects: Dictionary = {}
var _hand_sort_rects: Dictionary = {}

var _show_setup_tip: bool = true
var _hover_btn: String = ""
var _anim_t: float = 0.0

var _prev_vitals: Dictionary = {"stamina": -9999, "sanity": -9999, "bond": -9999}
var _vital_pulse: Dictionary = {"stamina": 0.0, "sanity": 0.0, "bond": 0.0}
var _vital_delta: Dictionary = {
	"stamina": {"val": 0, "t": 0.0},
	"sanity": {"val": 0, "t": 0.0},
	"bond": {"val": 0, "t": 0.0}
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_show_setup_tip = not FileAccess.file_exists(SETUP_TIP_CFG_PATH)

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

	_peek_return_hit = Control.new()
	_peek_return_hit.position = Vector2(1716.0, 11.0)
	_peek_return_hit.size = Vector2(176.0, 46.0)
	_peek_return_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_peek_return_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_peek_return_hit.z_index = 85
	_peek_return_hit.visible = false
	_peek_return_hit.gui_input.connect(_on_peek_return_gui_input)
	add_child(_peek_return_hit)


func _apply_peek_mouse_filter() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE if peeking_board else Control.MOUSE_FILTER_STOP
	if _peek_return_hit != null:
		var w := size.x if size.x > 400.0 else 1920.0
		_peek_return_hit.position = Vector2(w - 204.0, 11.0)
		_peek_return_hit.size = Vector2(176.0, 46.0)
		_peek_return_hit.visible = peeking_board


func _on_peek_return_gui_input(event: InputEvent) -> void:
	if not peeking_board:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Sfx.play_button()
		peeking_board = false
		_apply_peek_mouse_filter()
		_rebuild_physical_cards(false)
		peek_board_toggled.emit(false)
		queue_redraw()
		accept_event()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	var dirty := waiting_opponent
	for vk in ["stamina", "sanity", "bond"]:
		var pv := float(_vital_pulse[vk])
		if pv > 0.0:
			_vital_pulse[vk] = maxf(0.0, pv - delta / 0.18)
			dirty = true
		var dd: Dictionary = _vital_delta[vk]
		var dt := float(dd["t"])
		if dt > 0.0:
			dd["t"] = maxf(0.0, dt - delta)
			dirty = true
	if dirty:
		queue_redraw()


func set_waiting_opponent(waiting: bool) -> void:
	waiting_opponent = waiting
	queue_redraw()


func _mark_setup_tip_dismissed() -> void:
	_show_setup_tip = false
	var f := FileAccess.open(SETUP_TIP_CFG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("seen=1\n")
		f.close()


func show_draft_step(
	p_phase: String,
	p_name: String,
	kind: String,
	pack_items: Array,
	summary_str: String,
	p_context_pools: Dictionary = {}
) -> void:
	var was_visible := visible
	visible = true
	if not was_visible or phase != p_phase:
		peeking_board = false
	_apply_peek_mouse_filter()
	if not FileAccess.file_exists(SETUP_TIP_CFG_PATH):
		_show_setup_tip = true
	phase = p_phase
	active_player_name = p_name
	draft_kind = kind
	draft_pack = pack_items
	drafted_Summary_text = summary_str
	if not p_context_pools.is_empty():
		context_pools = p_context_pools.duplicate(true)
	if p_context_pools.has("dual_role"):
		dual_role_mode = bool(p_context_pools["dual_role"])
	elif get_parent() != null and "engine" in get_parent() and get_parent().engine != null:
		dual_role_mode = bool(get_parent().engine.state.get("dualRoleMode", dual_role_mode))
	waiting_opponent = bool(context_pools.get("waiting_opponent", false))
	_pick_selected_id = String(pack_items[0]["id"]) if pack_items.size() == 1 else ""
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
	_apply_peek_mouse_filter()
	if not FileAccess.file_exists(SETUP_TIP_CFG_PATH):
		_show_setup_tip = true
	phase = "setup_select"
	select_step = 1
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

	preview_result = initial_preview
	var init_v := _compute_live_net_vitals()
	for vk in ["stamina", "sanity", "bond"]:
		_prev_vitals[vk] = int(init_v[vk])
		_vital_pulse[vk] = 0.0
		_vital_delta[vk] = {"val": 0, "t": 0.0}

	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards(true)
	queue_redraw()


func set_select_step(step_num: int) -> void:
	select_step = clampi(step_num, 1, 3)
	if phase == "setup_select":
		_sync_vitals_feedback()
		_rebuild_physical_cards(true)
	queue_redraw()


func update_preview_result(prev: Dictionary) -> void:
	preview_result = prev
	_sync_vitals_feedback()
	if phase == "setup_select" and select_step == 3:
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


func _compute_live_net_vitals() -> Dictionary:
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	var max_san := int(GameDB.balance.get("maxSanity", 100))
	var max_bond := int(GameDB.balance.get("maxBond", 100))
	var base_bond := int(GameDB.balance.get("initialBond", 25))

	var chosen_rdefs: Array[Dictionary] = []
	for rid in selected_roles:
		var rs := String(rid)
		if GameDB.roles_by_id.has(rs):
			chosen_rdefs.append(GameDB.roles_by_id[rs] as Dictionary)

	var sta := 0
	var san := 0
	if chosen_rdefs.size() == 1:
		var r0 := chosen_rdefs[0]
		sta = int(r0.get("startingStamina", 40)) + int((r0.get("startingResources", {}) as Dictionary).get("stamina", 0))
		san = int(r0.get("startingSanity", 55))
	elif chosen_rdefs.size() >= 2:
		var sum_sta := 0
		var sum_san := 0
		var extra_sta := 0
		for rd in chosen_rdefs:
			sum_sta += int(rd.get("startingStamina", 40))
			sum_san += int(rd.get("startingSanity", 55))
			extra_sta += int((rd.get("startingResources", {}) as Dictionary).get("stamina", 0))
		sta = maxi(0, sum_sta - int(GameDB.balance.get("dualRoleStaminaDeduction", 42))) + extra_sta
		san = int(floor(float(sum_san) / float(chosen_rdefs.size()) + 0.5))

	var bond_v := base_bond
	for tid in selected_talents:
		var ts := String(tid)
		if not GameDB.talents_by_id.has(ts):
			continue
		var ef: Dictionary = (GameDB.talents_by_id[ts] as Dictionary).get("effect", {})
		var rg: Dictionary = ef.get("resourcesGain", {})
		sta += int(rg.get("stamina", 0))
		if not chosen_rdefs.is_empty():
			if ef.has("sanitySpend"):
				san = maxi(0, san - int(ef["sanitySpend"]))
			if ef.has("sanityGain"):
				san = mini(max_san, san + int(ef["sanityGain"]))
		if ef.has("bondLose"):
			bond_v = maxi(0, bond_v - int(ef["bondLose"]))
		if ef.has("bondGain"):
			bond_v = mini(max_bond, bond_v + int(ef["bondGain"]))

	sta -= selected_cards.size() * buy_cost

	var need_r := 2 if dual_role_mode else 1
	var need_t := mini(2, talent_pool.size())
	if selected_roles.size() == need_r and selected_talents.size() == need_t and preview_result.has("remaining_stamina"):
		var pr_p: Dictionary = preview_result.get("player", {})
		var pr_hand_sz := (pr_p.get("hand", []) as Array).size()
		if pr_hand_sz == selected_cards.size():
			var pr_roles: Array = pr_p.get("roleIds", [])
			var pr_tals: Array = pr_p.get("talentIds", [])
			if pr_roles.size() == selected_roles.size() and pr_tals.size() == selected_talents.size():
				var match_all := true
				for ri in range(selected_roles.size()):
					if String(pr_roles[ri]) != String(selected_roles[ri]):
						match_all = false
				for ti in range(selected_talents.size()):
					if String(pr_tals[ti]) != String(selected_talents[ti]):
						match_all = false
				if match_all:
					sta = int(preview_result.get("remaining_stamina", sta))
					san = int(preview_result.get("sanity", pr_p.get("sanity", san)))
					bond_v = int(preview_result.get("bond", pr_p.get("bond", bond_v)))

	return {
		"stamina": sta,
		"sanity": san,
		"bond": bond_v
	}


func _sync_vitals_feedback() -> void:
	if phase != "setup_select":
		return
	var cur := _compute_live_net_vitals()
	for vk in ["stamina", "sanity", "bond"]:
		var nv := int(cur[vk])
		var ov := int(_prev_vitals[vk])
		if ov != -9999 and nv != ov:
			_vital_pulse[vk] = 1.0
			_vital_delta[vk] = {"val": nv - ov, "t": 1.15}
		_prev_vitals[vk] = nv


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
	var r_any: Array = context_pools.get("roles", [])
	if not r_any.is_empty():
		return r_any
	return role_pool


func _get_reference_talents() -> Array:
	var dt: Array = context_pools.get("drafted_talents", [])
	if not dt.is_empty():
		return dt
	var it: Array = context_pools.get("initial_talents", [])
	if not it.is_empty():
		return it
	var t_any: Array = context_pools.get("talents", [])
	if not t_any.is_empty():
		return t_any
	return talent_pool


func _get_reference_cards() -> Array:
	var dc: Array = context_pools.get("drafted_cards", [])
	if not dc.is_empty():
		return dc
	return hand_pool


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
		_build_focused_select_cards(w, animate_entrance)

	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _build_draft_stage_cards(_w: float, animate_entrance: bool) -> void:
	var stage_r := Rect2(36.0, 82.0, 1848.0, 556.0)
	var cnt := draft_pack.size()
	if cnt > 0:
		var gap := 32.0 if cnt <= 5 else 18.0
		var max_sc := (stage_r.size.x - 80.0 - float(maxi(0, cnt - 1)) * gap) / (188.0 * float(cnt))
		var sc := minf(1.24, max_sc)
		var cw := 188.0 * sc
		var ch := 268.0 * sc
		var total_w := float(cnt) * cw + float(maxi(0, cnt - 1)) * gap
		var sx := stage_r.position.x + (stage_r.size.x - total_w) * 0.5
		var sy := stage_r.position.y + (stage_r.size.y - ch) * 0.5
		for i in range(cnt):
			var item: Dictionary = draft_pack[i]
			var iid := String(item.get("id", ""))
			var sel := _pick_selected_id == iid
			var pc := _make_item_card(draft_kind, item, sel)
			_card_container.add_child(pc)
			pc.pivot_offset = Vector2.ZERO
			var tpos := Vector2(sx + float(i) * (cw + gap), sy + (-12.0 if sel else 0.0))
			_place_card_top_left(pc, sc, tpos, i, animate_entrance)
			var cap_id := iid
			pc.card_pressed.connect(func(_cid: String):
				if waiting_opponent:
					return
				if _pick_selected_id == cap_id:
					Sfx.play_card_draw()
					draft_card_picked.emit(cap_id)
					return
				Sfx.play_card_hover()
				_pick_selected_id = cap_id
				_rebuild_physical_cards(false)
				queue_redraw()
			)
			_bind_clamped_hover_zoom(pc, sc, 1.36, tpos)
			_spawned_cards.append(pc)

	# 底部参考托盘 Rect2(36, 652, 1848, 404)：三栏并列展示候选角色 · 候选天赋 · 已留卡牌
	var tray_cols := _compute_draft_tray_columns()
	var r_list := _get_reference_roles()
	var t_list := _get_reference_talents()
	var c_list := _get_reference_cards()

	_spawn_tray_column_cards("role", r_list, tray_cols["roles"] as Rect2)
	_spawn_tray_column_cards("talent", t_list, tray_cols["talents"] as Rect2)
	_spawn_tray_column_cards("card", c_list, tray_cols["cards"] as Rect2)


func _compute_draft_tray_columns() -> Dictionary:
	var c_cnt := _get_reference_cards().size()
	var tray_x := 36.0
	var tray_y := 652.0
	var pad_x := 20.0
	var div_gap := 24.0
	var inner_w := 1848.0 - pad_x * 2.0
	var card_col_w := 240.0 if c_cnt == 0 else (420.0 if c_cnt <= 2 else 660.0)
	var rem_w := inner_w - card_col_w - div_gap * 2.0
	var rt_col_w := rem_w * 0.5
	var x0 := tray_x + pad_x
	var x1 := x0 + rt_col_w + div_gap
	var x2 := x1 + rt_col_w + div_gap
	return {
		"roles": Rect2(x0, tray_y, rt_col_w, 404.0),
		"talents": Rect2(x1, tray_y, rt_col_w, 404.0),
		"cards": Rect2(x2, tray_y, card_col_w, 404.0),
		"div1_x": x0 + rt_col_w + div_gap * 0.5,
		"div2_x": x1 + rt_col_w + div_gap * 0.5
	}


func _spawn_tray_column_cards(kind: String, items: Array, col_rect: Rect2) -> void:
	var n := items.size()
	if n <= 0:
		return
	var sc := 0.88 if n <= 3 else 0.84
	var cw := 188.0 * sc
	var ch := 268.0 * sc
	var cy := col_rect.position.y + 42.0 + maxf(0.0, (col_rect.size.y - 52.0 - ch) * 0.5)

	var gap := 12.0
	var full_w := float(n) * cw + float(maxi(0, n - 1)) * gap
	var start_x := col_rect.position.x
	var step_x := cw + gap
	if full_w <= col_rect.size.x:
		start_x = col_rect.position.x + (col_rect.size.x - full_w) * 0.5
	elif n > 1:
		step_x = (col_rect.size.x - cw) / float(n - 1)

	for i in range(n):
		var d: Dictionary = items[i]
		var pc := _make_item_card(kind, d, false)
		if kind == "card" and step_x < cw - 4.0 and i + 1 < n:
			pc.set_spine_occluded(true)
		_card_container.add_child(pc)
		pc.pivot_offset = Vector2.ZERO
		var pos := Vector2(start_x + float(i) * step_x, cy)
		pc.scale = Vector2(sc, sc)
		pc.position = pos
		_bind_clamped_hover_zoom(pc, sc, 1.30, pos, i)
		_spawned_cards.append(pc)


func _build_focused_select_cards(_w: float, animate_entrance: bool) -> void:
	var stage_r := Rect2(36.0, 170.0, 1848.0, 882.0)

	if select_step == 1:
		var r_cnt := role_pool.size()
		if r_cnt <= 0:
			return
		var r_gap := 48.0 if r_cnt <= 4 else 28.0
		var max_r_sc := (stage_r.size.x - 80.0 - float(maxi(0, r_cnt - 1)) * r_gap) / (188.0 * float(r_cnt))
		var r_sc := minf(1.38, max_r_sc)
		var rw := 188.0 * r_sc
		var rh := 268.0 * r_sc
		var r_tot := float(r_cnt) * rw + float(maxi(0, r_cnt - 1)) * r_gap
		var rx0 := stage_r.position.x + (stage_r.size.x - r_tot) * 0.5
		var ry0 := stage_r.position.y + (stage_r.size.y - rh) * 0.5
		for i in range(r_cnt):
			var r_it: Dictionary = role_pool[i]
			var rid := String(r_it.get("id", ""))
			var r_sel := selected_roles.has(rid)
			var rpc := _make_item_card("role", r_it, r_sel)
			_card_container.add_child(rpc)
			rpc.pivot_offset = Vector2.ZERO
			var rpos := Vector2(rx0 + float(i) * (rw + r_gap), ry0 + (-12.0 if r_sel else 0.0))
			_place_card_top_left(rpc, r_sc, rpos, i, animate_entrance)
			var cap_r := rid
			rpc.card_pressed.connect(func(_cid: String):
				if waiting_opponent:
					return
				Sfx.play_card_hover()
				_toggle_pool_item("role", cap_r)
			)
			_bind_clamped_hover_zoom(rpc, r_sc, 1.48, rpos, i)
			_spawned_cards.append(rpc)

	elif select_step == 2:
		var t_cnt := talent_pool.size()
		if t_cnt <= 0:
			return
		var t_gap := 34.0 if t_cnt <= 5 else 24.0
		var max_t_sc := (stage_r.size.x - 80.0 - float(maxi(0, t_cnt - 1)) * t_gap) / (188.0 * float(t_cnt))
		var t_sc := minf(1.28, max_t_sc)
		var tw := 188.0 * t_sc
		var th := 268.0 * t_sc
		var t_tot := float(t_cnt) * tw + float(maxi(0, t_cnt - 1)) * t_gap
		var tx0 := stage_r.position.x + (stage_r.size.x - t_tot) * 0.5
		var ty0 := stage_r.position.y + (stage_r.size.y - th) * 0.5
		for j in range(t_cnt):
			var t_it: Dictionary = talent_pool[j]
			var tid := String(t_it.get("id", ""))
			var t_sel := selected_talents.has(tid)
			var tpc := _make_item_card("talent", t_it, t_sel)
			_card_container.add_child(tpc)
			tpc.pivot_offset = Vector2.ZERO
			var tpos := Vector2(tx0 + float(j) * (tw + t_gap), ty0 + (-12.0 if t_sel else 0.0))
			_place_card_top_left(tpc, t_sc, tpos, j, animate_entrance)
			var cap_t := tid
			tpc.card_pressed.connect(func(_cid: String):
				if waiting_opponent:
					return
				Sfx.play_card_hover()
				_toggle_pool_item("talent", cap_t)
			)
			_bind_clamped_hover_zoom(tpc, t_sc, 1.42, tpos, j)
			_spawned_cards.append(tpc)

	else:
		var sorted_hand := _get_sorted_hand_pool()
		var c_cnt := sorted_hand.size()
		if c_cnt <= 0:
			return
		var cols := 5
		var rows_n := maxi(1, int(ceil(float(c_cnt) / float(cols))))
		var c_sc := 1.06
		var cw2 := 188.0 * c_sc
		var ch2 := 268.0 * c_sc
		var gx := 28.0
		var gy := 24.0
		var actual_cols := mini(cols, c_cnt)
		var row_w := float(actual_cols) * cw2 + float(maxi(0, actual_cols - 1)) * gx
		var grid_h := float(rows_n) * ch2 + float(maxi(0, rows_n - 1)) * gy
		var sx2 := stage_r.position.x + (stage_r.size.x - row_w) * 0.5
		var sy2 := stage_r.position.y + (stage_r.size.y - grid_h) * 0.5
		for idx in range(c_cnt):
			var c_it: Dictionary = sorted_hand[idx]
			var cid := String(c_it.get("id", ""))
			var c_sel := selected_cards.has(cid)
			var cpc := _make_item_card("card", c_it, c_sel)
			_card_container.add_child(cpc)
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
			_bind_clamped_hover_zoom(cpc, c_sc, 1.32, cpos, idx)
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
	pc.position = target_pos + Vector2(0.0, 24.0)
	pc.modulate = Color(1, 1, 1, 0.0)
	var tw := pc.create_tween()
	tw.tween_interval(minf(0.22, float(idx) * 0.022))
	tw.tween_property(pc, "position", target_pos, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pc, "modulate:a", 1.0, 0.15)


func _bind_clamped_hover_zoom(pc: Control, base_sc: float, hover_sc: float, rest_pos: Vector2, base_z: int = 5) -> void:
	pc.z_index = base_z
	pc.card_hovered.connect(func(cid: String, hov: bool):
		if not is_instance_valid(pc):
			return
		pc.z_index = 95 if hov else base_z
		if pc.get_card_kind() == "card":
			var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
			if not cdef.is_empty():
				var is_sel := selected_cards.has(cid) or (_pick_selected_id == cid and phase != "setup_select")
				pc.set_state_info(_build_setup_card_state(cdef, is_sel, hov))
		pc.set_hovered_visual(hov)
		var tw := pc.create_tween()
		if hov:
			var center_pt := rest_pos + Vector2(188.0, 268.0) * (base_sc * 0.5)
			var zoom_sz := Vector2(188.0, 268.0) * hover_sc
			var hx := clampf(center_pt.x - zoom_sz.x * 0.5, 20.0, 1920.0 - zoom_sz.x - 20.0)
			var hy := clampf(center_pt.y - zoom_sz.y * 0.5, 72.0, 1080.0 - zoom_sz.y - 16.0)
			tw.tween_property(pc, "scale", Vector2(hover_sc, hover_sc), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "position", Vector2(hx, hy), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(pc, "scale", Vector2(base_sc, base_sc), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "position", rest_pos, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)


func _build_setup_player_context() -> Dictionary:
	var vit := _compute_live_net_vitals()
	var p: Dictionary = preview_result.get("player", {})
	var res: Dictionary = (p.get("resources", {}) as Dictionary).duplicate(false)
	res["stamina"] = int(vit["stamina"])
	return {
		"sanity": int(vit["sanity"]),
		"bond": int(vit["bond"]),
		"authority": 0,
		"route": 0,
		"chaos": 0,
		"resources": res,
		"tags": _compute_preview_tags(),
		"person_relations": 0,
		"available_stamina": int(vit["stamina"])
	}


func _build_setup_card_state(data: Dictionary, sel: bool, hov: bool) -> Dictionary:
	var st := {
		"playable": true,
		"selected": sel,
		"show_quote": hov,
		"hide_top_selected_pill": phase == "setup_select"
	}
	if phase == "setup_select":
		st["player_context"] = _build_setup_player_context()
		var req: Dictionary = data.get("requirements", {})
		var imm_chk: Dictionary = data.get("immediateEffect", {}) if typeof(data.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
		if not req.is_empty() or int(imm_chk.get("sanitySpend", 0)) > 0:
			st["req_met"] = _eval_setup_card_req_met(req, data)
	return st


func _eval_setup_card_req_met(req: Dictionary, card_data: Dictionary = {}) -> bool:
	var vit := _compute_live_net_vitals()
	var p: Dictionary = preview_result.get("player", {})
	var tags: Dictionary = _compute_preview_tags()
	var san := int(vit["sanity"])
	var bond_v := int(vit["bond"])
	var res: Dictionary = p.get("resources", {})

	if req.has("minTruth") and int(tags.get("truth", 0)) < int(req["minTruth"]):
		return false
	if req.has("minTag"):
		var mt: Dictionary = req["minTag"]
		if int(tags.get(String(mt.get("tag", "")), 0)) < int(mt.get("count", 1)):
			return false
	if req.has("minSanity") and san < int(req["minSanity"]):
		return false
	if req.has("maxSanity") and san > int(req["maxSanity"]):
		return false
	if req.has("minBond") and bond_v < int(req["minBond"]):
		return false
	if req.has("maxBond") and bond_v > int(req["maxBond"]):
		return false
	var imm_sd: Dictionary = card_data.get("immediateEffect", {}) if typeof(card_data.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	if int(imm_sd.get("sanitySpend", 0)) > 0 and san < int(imm_sd["sanitySpend"]):
		return false
	if req.has("minChaos") and 0 < int(req["minChaos"]):
		return false
	if req.has("maxChaos") and 0 > int(req["maxChaos"]):
		return false
	if req.has("minAuthority") and 0 < int(req["minAuthority"]):
		return false
	if req.has("maxAuthority") and 0 > int(req["maxAuthority"]):
		return false
	if req.has("minRoute") and 0 < int(req["minRoute"]):
		return false
	if req.has("minOwnLitNodes") and int(req["minOwnLitNodes"]) > 0:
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
				var vit := _compute_live_net_vitals()
				if int(vit["stamina"]) >= buy_cost:
					selected_cards.append(id_str)
				else:
					Sfx.play_error()
					return
	_sync_vitals_feedback()
	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards(false)
	queue_redraw()


func _try_confirm_loadout() -> void:
	var need_r := 2 if dual_role_mode else 1
	var need_t := mini(2, talent_pool.size())
	var roles_ok := selected_roles.size() == need_r
	var talents_ok := selected_talents.size() == need_t
	var vit := _compute_live_net_vitals()
	var sta_ok := int(vit["stamina"]) >= 0 and bool(preview_result.get("valid", true))
	if roles_ok and talents_ok and sta_ok:
		_mark_setup_tip_dismissed()
		Sfx.play_stamp()
		loadout_confirmed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	else:
		if not roles_ok:
			set_select_step(1)
		elif not talents_ok:
			set_select_step(2)
		Sfx.play_error()


func _is_step_advance_ready() -> bool:
	var need_r := 2 if dual_role_mode else 1
	var need_t := mini(2, talent_pool.size())
	if select_step == 1:
		return selected_roles.size() >= need_r
	if select_step == 2:
		return selected_talents.size() >= need_t
	return selected_roles.size() >= need_r and selected_talents.size() >= need_t and int(_compute_live_net_vitals()["stamina"]) >= 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _peek_rect.size.x > 0.0 and _peek_rect.has_point(mpos):
			h = "peek"
		elif not peeking_board and _back_box_rect.has_point(mpos):
			h = "back_box"
		elif not peeking_board and _help_btn_rect.size.x > 0.0 and _help_btn_rect.has_point(mpos):
			h = "help_tip"
		elif not peeking_board and _show_setup_tip and _tip_close_rect.size.x > 0.0 and _tip_close_rect.has_point(mpos):
			h = "tip_close"
		elif not peeking_board and _confirm_rect.has_point(mpos):
			h = "confirm"
		elif not peeking_board:
			for st_k in _step_tab_rects.keys():
				if (_step_tab_rects[st_k] as Rect2).has_point(mpos):
					h = "stab:" + str(st_k)
					break
		if h != _hover_btn:
			_hover_btn = h
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _peek_rect.size.x > 0.0 and _peek_rect.has_point(mpos):
			Sfx.play_button()
			peeking_board = not peeking_board
			_apply_peek_mouse_filter()
			_rebuild_physical_cards(false)
			peek_board_toggled.emit(peeking_board)
			queue_redraw()
			return
		if peeking_board:
			return

		if _back_box_rect.has_point(mpos):
			_show_setup_tip = not FileAccess.file_exists(SETUP_TIP_CFG_PATH)
			Sfx.play_button()
			back_to_title_requested.emit()
			return

		if _help_btn_rect.size.x > 0.0 and _help_btn_rect.has_point(mpos):
			Sfx.play_button()
			_show_setup_tip = not _show_setup_tip
			queue_redraw()
			return

		if _show_setup_tip and _tip_close_rect.size.x > 0.0 and _tip_close_rect.has_point(mpos):
			Sfx.play_button()
			_mark_setup_tip_dismissed()
			queue_redraw()
			return

		for st_k in _step_tab_rects.keys():
			if (_step_tab_rects[st_k] as Rect2).has_point(mpos):
				Sfx.play_button()
				set_select_step(int(st_k))
				return

		if _confirm_rect.has_point(mpos):
			if waiting_opponent:
				return
			if phase != "setup_select":
				if not _pick_selected_id.is_empty():
					Sfx.play_card_draw()
					draft_card_picked.emit(_pick_selected_id)
				else:
					Sfx.play_error()
				return
			if select_step < 3:
				if _is_step_advance_ready():
					Sfx.play_button()
					set_select_step(select_step + 1)
				else:
					Sfx.play_error()
				return
			_try_confirm_loadout()


func _resolve_mode_label() -> String:
	var m := String(context_pools.get("mode", preview_result.get("mode", "")))
	if m.is_empty() and get_parent() != null and "engine" in get_parent() and get_parent().engine != null:
		m = String(get_parent().engine.state.get("mode", "solo"))
	match m:
		"vs_ai":
			return "单人对抗 AI"
		"pvp":
			return "双人对战"
		_:
			return "单人模式"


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


func _role_display_name(rdef: Dictionary) -> String:
	return String(rdef.get("name", "")).strip_edges()


func _role_short_name(rdef: Dictionary) -> String:
	var full := String(rdef.get("name", ""))
	if full.contains("·"):
		var sp := full.split("·")
		return sp[sp.size() - 1].strip_edges()
	return full


func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_ref_tab_rects.clear()
	_step_tab_rects.clear()
	_hand_sort_rects.clear()
	_direct_start_rect = Rect2()
	_archive_rect = Rect2()
	_peek_rect = Rect2()
	_help_btn_rect = Rect2()
	_tip_close_rect = Rect2()

	var liv := _get_active_livery()
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]

	if peeking_board:
		_peek_rect = Rect2(w - 204.0, 11.0, 176.0, 46.0)
		GameDB.draw_panel_pod(self, _peek_rect, role_prim, role_acc, 12, 16, 0.42, 2)
		draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 30.0), "‹ 返回准备", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 16, Color("#FFFFFF"))
		return

	# 全局底背景
	draw_rect(Rect2(0, 0, w, h), Color("#DDE5EF"), true)

	# 区域 A：顶栏 Rect2(0, 0, 1920, 68)，深石板 #161B24
	draw_rect(Rect2(0, 0, w, 68.0), Color("#161B24"), true)
	draw_line(Vector2(0, 68.0), Vector2(w, 68.0), Color("#2B3548"), 1.0)

	_back_box_rect = Rect2(24.0, 13.0, 96.0, 42.0)
	var b_hov := _hover_btn == "back_box"
	GameDB.draw_pill(self, _back_box_rect, Color("#242D3D") if b_hov else Color("#1E2533"), Color("#60A5FA") if b_hov else Color("#334155"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_back_box_rect.position.x, _back_box_rect.position.y + 27.5), "‹ 返回", HORIZONTAL_ALIGNMENT_CENTER, _back_box_rect.size.x, 16, Color("#F8FAFC"))

	if phase != "setup_select":
		_draw_draft_chrome(w, h)
	else:
		_draw_focused_select_chrome(w, h)
	_draw_peek_board_capsule()


func _draw_help_toggle_btn(x_pos: float) -> void:
	_help_btn_rect = Rect2(x_pos, 21.0, 26.0, 26.0)
	var h_hov := _hover_btn == "help_tip"
	var h_bg := Color("#286684") if h_hov else Color("#1E2533")
	var h_bd := Color("#7DD3FC") if (h_hov or _show_setup_tip) else Color("#475569")
	GameDB.draw_pill(self, _help_btn_rect, h_bg, h_bd, 1, 13)
	draw_string(GameDB.font_bold, Vector2(_help_btn_rect.position.x, _help_btn_rect.position.y + 18.2), "?", HORIZONTAL_ALIGNMENT_CENTER, 26.0, 14, Color("#FFFFFF") if h_hov else Color("#CBD5E1"))


func set_outside_preview_nodes(nodes: Array) -> void:
	outside_preview_nodes = nodes.duplicate(true)
	queue_redraw()


func _collect_selected_or_pooled_tags() -> Dictionary:
	var owned := {}
	if phase == "setup_select":
		for rid in selected_roles:
			var rdef: Dictionary = GameDB.roles_by_id.get(String(rid), {})
			for tg in rdef.get("tags", []):
				owned[String(tg)] = true
		for tid in selected_talents:
			var tdef: Dictionary = GameDB.talents_by_id.get(String(tid), {})
			for tg2 in tdef.get("tags", []):
				owned[String(tg2)] = true
		for cid in selected_cards:
			var cdef: Dictionary = GameDB.cards_by_id.get(String(cid), {})
			if String(cdef.get("type", "")) != "red":
				for tg3 in cdef.get("tags", []):
					owned[String(tg3)] = true
	else:
		for r_obj in _get_reference_roles():
			if typeof(r_obj) == TYPE_DICTIONARY:
				for tg4 in (r_obj as Dictionary).get("tags", []):
					owned[String(tg4)] = true
		for t_obj in _get_reference_talents():
			if typeof(t_obj) == TYPE_DICTIONARY:
				for tg5 in (t_obj as Dictionary).get("tags", []):
					owned[String(tg5)] = true
		for c_obj in _get_reference_cards():
			if typeof(c_obj) == TYPE_DICTIONARY and String((c_obj as Dictionary).get("type", "")) != "red":
				for tg6 in (c_obj as Dictionary).get("tags", []):
					owned[String(tg6)] = true
	return owned


func _draw_peek_board_capsule() -> void:
	_peek_rect = Rect2(1442.0, 11.0, 236.0, 46.0)
	var p_hov := (_hover_btn == "peek")
	var bg_c := Color("#243042") if p_hov else Color("#1C2432")
	var bd_c := Color("#7DD3FC") if p_hov else Color("#3B495E")
	GameDB.draw_pill(self, _peek_rect, bg_c, bd_c, 1, 10)

	var active_tags := _collect_selected_or_pooled_tags()
	var n_cnt := mini(4, outside_preview_nodes.size())
	if n_cnt > 0:
		for i in range(n_cnt):
			var item: Dictionary = outside_preview_nodes[i] if typeof(outside_preview_nodes[i]) == TYPE_DICTIONARY else {}
			var rtag := String(item.get("req_tag", "outside"))
			var matched := active_tags.has(rtag)
			var tcol := GameDB.tag_color(rtag)
			var cc := Vector2(_peek_rect.position.x + 22.0 + float(i) * 28.0, _peek_rect.get_center().y)
			if matched:
				draw_circle(cc, 11.5, Color(tcol.r, tcol.g, tcol.b, 0.24))
			draw_circle(cc, 9.6, Color("#0F172A") if matched else Color("#151C28", 0.85))
			draw_arc(cc, 9.6, 0.0, TAU, 20, tcol.lightened(0.18) if matched else Color(tcol.r, tcol.g, tcol.b, 0.62), 1.5 if matched else 1.2, true)
			var tic := GameDB.get_tag_icon(rtag)
			if tic != null:
				draw_texture_rect(tic, Rect2(cc - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), false, Color(1, 1, 1, 1.0 if matched else 0.68))
		var div_x := _peek_rect.position.x + 126.0
		draw_line(Vector2(div_x, _peek_rect.position.y + 10.0), Vector2(div_x, _peek_rect.end.y - 10.0), Color("#334155"), 1.0)
		draw_string(GameDB.font_bold, Vector2(div_x + 2.0, _peek_rect.position.y + 29.2), "查看桌面", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.end.x - div_x - 4.0, 15, Color("#FFFFFF") if p_hov else Color("#E2E8F0"))
	else:
		draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 29.2), "查看桌面", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 15, Color("#FFFFFF") if p_hov else Color("#E2E8F0"))


func _draw_draft_chrome(w: float, _h: float) -> void:
	var title_str := "开局轮抽 · 第 1 / 4 轮 · 手牌包一"
	var total_dots := 5
	var pill_txt := "选 1 张牌"
	var unpicked_txt := "点选 1 张牌"
	var picked_txt := "收入候选池 ▸"
	var draft_tip_txt := "每次挑 1 张牌收入候选池，此时暂不扣体力，余牌会传给对手。"

	if phase == "setup_draft_hand_2":
		title_str = "开局轮抽 · 第 2 / 4 轮 · 手牌包二"
	elif phase == "setup_draft_talent":
		title_str = "开局轮抽 · 第 3 / 4 轮 · 天赋"
		var init_t_cnt := (context_pools.get("initial_talents", []) as Array).size()
		total_dots = maxi(draft_pack.size(), init_t_cnt if init_t_cnt > 0 else 4)
		pill_txt = "选 1 项天赋"
		unpicked_txt = "点选 1 项天赋"
		picked_txt = "留下此天赋 ▸"
		draft_tip_txt = "每次挑 1 项天赋收入候选池，余下传给对手，稍后从候选池任选 2 项。"
	elif phase == "setup_draft_role":
		title_str = "开局轮抽 · 第 4 / 4 轮 · 角色"
		var init_r_cnt := (context_pools.get("initial_roles", []) as Array).size()
		total_dots = maxi(draft_pack.size(), init_r_cnt if init_r_cnt > 0 else 4)
		pill_txt = "选 1 名角色"
		unpicked_txt = "点选 1 名角色"
		picked_txt = "留下此角色 ▸"
		draft_tip_txt = "每次挑 1 名角色收入候选池，余下传给对手，稍后选定出战角色与起手牌。"

	draw_string(GameDB.font_bold, Vector2(136.0, 42.0), title_str, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 20, Color("#F8FAFC"))

	var title_w := GameDB.font_bold.get_string_size(title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_draw_help_toggle_btn(136.0 + title_w + 12.0)

	var dots_x := _help_btn_rect.end.x + 16.0
	var pack_n := draft_pack.size()
	var filled_dots := clampi(total_dots - pack_n + 1, 1, total_dots)
	for di in range(total_dots):
		var dc := Vector2(dots_x + float(di) * 16.0, 34.0)
		if di < filled_dots:
			draw_circle(dc, 5.2, Color("#14B8A6"))
		else:
			draw_arc(dc, 4.8, 0.0, TAU, 20, Color("#64748B"), 1.6, true)

	var status_x := dots_x + float(total_dots) * 16.0 + 10.0
	var pill_w := maxf(96.0, GameDB.font_bold.get_string_size(pill_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 28.0)
	var status_pill := Rect2(status_x, 20.0, pill_w, 28.0)
	GameDB.draw_pill(self, status_pill, Color("#1E293B"), Color("#38BDF8", 0.72), 1, 14)
	draw_string(GameDB.font_bold, Vector2(status_pill.position.x, status_pill.position.y + 19.2), pill_txt, HORIZONTAL_ALIGNMENT_CENTER, status_pill.size.x, 13, Color("#E0F2FE"))

	if _show_setup_tip:
		var min_tx := status_pill.end.x + 16.0
		var max_tend := 1428.0
		var d_txt_w := GameDB.font_sans.get_string_size(draft_tip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var d_tip_w := clampf(34.0 + d_txt_w + 46.0, 420.0, maxf(420.0, max_tend - min_tx))
		var d_tip_x := clampf(roundf((w - d_tip_w) * 0.5), min_tx, maxf(min_tx, max_tend - d_tip_w))
		var tip_r := Rect2(d_tip_x, 13.0, d_tip_w, 42.0)
		GameDB.draw_pill(self, tip_r, Color("#1E293B"), Color("#38BDF8"), 1, 21)
		draw_circle(Vector2(tip_r.position.x + 18.0, tip_r.get_center().y), 4.5, Color("#38BDF8"))
		draw_string(GameDB.font_sans, Vector2(tip_r.position.x + 30.0, tip_r.position.y + 26.5), draft_tip_txt, HORIZONTAL_ALIGNMENT_LEFT, d_tip_w - 70.0, 14, Color("#E2E8F0"))
		_tip_close_rect = Rect2(tip_r.end.x - 35.0, tip_r.position.y + 7.0, 28.0, 28.0)
		var dc_hov := _hover_btn == "tip_close"
		if dc_hov:
			GameDB.draw_pill(self, _tip_close_rect, Color("#334155"), Color.TRANSPARENT, 0, 14)
		draw_string(GameDB.font_bold, Vector2(_tip_close_rect.position.x, _tip_close_rect.position.y + 19.2), "✕", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 13, Color("#F8FAFC") if dc_hov else Color("#94A3B8"))

	# 右侧确认钮 Rect2(1708, 11, 188, 46)
	_confirm_rect = Rect2(1708.0, 11.0, 188.0, 46.0)
	var has_pick := not _pick_selected_id.is_empty()
	var chov := (_hover_btn == "confirm") and has_pick and not waiting_opponent
	if waiting_opponent:
		var pulse_w := 0.5 + 0.5 * sin(_anim_t * 4.0)
		GameDB.draw_pill(self, _confirm_rect, Color("#1E293B"), Color("#60A5FA", 0.5 + 0.4 * pulse_w), 2, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29.5), "等待对手...", HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 16, Color("#93C5FD"))
	elif not has_pick:
		GameDB.draw_pill(self, _confirm_rect, Color("#252D3B"), Color("#334155"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29.5), unpicked_txt, HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 16, Color("#64748B"))
	else:
		var ready_bg := Color("#14B8A6") if chov else Color("#0D9488")
		GameDB.draw_pill(self, _confirm_rect, ready_bg, Color("#5EEAD4"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29.5), picked_txt, HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 16, Color("#FFFFFF"))

	# 主选牌区 Rect2(36, 82, 1848, 556) 冷瓷底 #EEF3F8
	var stage_r := Rect2(36.0, 82.0, 1848.0, 556.0)
	GameDB.draw_panel_pod(self, stage_r, Color("#EEF3F8"), Color("#CBD5E1"), 16, 12, 0.14, 1)

	# 底部参考托盘 Rect2(36, 652, 1848, 404) 浅雾灰凹槽 #E3EAF2
	var tray_r := Rect2(36.0, 652.0, 1848.0, 404.0)
	GameDB.draw_panel_pod(self, tray_r, Color("#E3EAF2"), Color("#C5D1DF"), 16, 0, 0.0, 1)

	var cols := _compute_draft_tray_columns()
	var r_col: Rect2 = cols["roles"]
	var t_col: Rect2 = cols["talents"]
	var c_col: Rect2 = cols["cards"]
	var div1_x := float(cols["div1_x"])
	var div2_x := float(cols["div2_x"])

	draw_line(Vector2(div1_x, tray_r.position.y + 18.0), Vector2(div1_x, tray_r.end.y - 18.0), Color("#CBD5E1"), 1.0)
	draw_line(Vector2(div2_x, tray_r.position.y + 18.0), Vector2(div2_x, tray_r.end.y - 18.0), Color("#CBD5E1"), 1.0)

	var c_cnt := _get_reference_cards().size()
	draw_string(GameDB.font_bold, Vector2(r_col.position.x, tray_r.position.y + 28.0), "候选角色", HORIZONTAL_ALIGNMENT_LEFT, r_col.size.x, 14, Color("#475569"))
	draw_string(GameDB.font_bold, Vector2(t_col.position.x, tray_r.position.y + 28.0), "候选天赋", HORIZONTAL_ALIGNMENT_LEFT, t_col.size.x, 14, Color("#475569"))
	draw_string(GameDB.font_bold, Vector2(c_col.position.x, tray_r.position.y + 28.0), "已留卡牌 %d" % c_cnt, HORIZONTAL_ALIGNMENT_LEFT, c_col.size.x, 14, Color("#475569"))

	if c_cnt == 0:
		var slot_sc := 0.84
		var slot_sz := Vector2(188.0 * slot_sc, 268.0 * slot_sc)
		var slot_r := Rect2(
			c_col.position.x + (c_col.size.x - slot_sz.x) * 0.5,
			c_col.position.y + 42.0 + (c_col.size.y - 52.0 - slot_sz.y) * 0.5,
			slot_sz.x,
			slot_sz.y
		)
		GameDB.draw_pill(self, slot_r, Color("#D9E2EC", 0.65), Color("#94A3B8", 0.55), 1, 10)


func _draw_focused_select_chrome(w: float, _h: float) -> void:
	var mode_lbl := _resolve_mode_label()
	var full_title := "开局准备 · %s" % mode_lbl
	draw_string(GameDB.font_bold, Vector2(136.0, 42.0), full_title, HORIZONTAL_ALIGNMENT_LEFT, 520.0, 20, Color("#F8FAFC"))
	var full_title_w := GameDB.font_bold.get_string_size(full_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_draw_help_toggle_btn(136.0 + full_title_w + 14.0)

	var need_r := 2 if dual_role_mode else 1
	var need_t := mini(2, talent_pool.size())
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	var spend_sta := selected_cards.size() * buy_cost

	# 区域 A 右主推进钮 Rect2(1692, 11, 204, 46)
	_confirm_rect = Rect2(1692.0, 11.0, 204.0, 46.0)
	var btn_ready := _is_step_advance_ready()
	var btn_txt := "进入病房 ▸"
	if select_step == 1:
		btn_txt = "下一步：选择天赋 ▸" if btn_ready else "请选择角色"
	elif select_step == 2:
		var rem_t := maxi(1, need_t - selected_talents.size())
		btn_txt = "下一步：挑选起手牌 ▸" if btn_ready else ("还需选 %d 项天赋" % rem_t)
	else:
		btn_txt = "进入病房 ▸"

	if waiting_opponent:
		var pw := 0.5 + 0.5 * sin(_anim_t * 4.0)
		GameDB.draw_pill(self, _confirm_rect, Color("#1E293B"), Color("#60A5FA", 0.5 + 0.4 * pw), 2, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29.5), "等待对手...", HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 16, Color("#93C5FD"))
	elif not btn_ready:
		GameDB.draw_pill(self, _confirm_rect, Color("#252D3B"), Color("#334155"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29.5), btn_txt, HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 15, Color("#64748B"))
	else:
		var chov := (_hover_btn == "confirm")
		var rbg := Color("#14B8A6") if chov else Color("#0D9488")
		GameDB.draw_pill(self, _confirm_rect, rbg, Color("#5EEAD4"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29.5), btn_txt, HORIZONTAL_ALIGNMENT_CENTER, _confirm_rect.size.x, 15, Color("#FFFFFF"))

	# 区域 B：三步切换卡（y = 82, h = 74，无右上角多余胶囊标贴）
	var r_full_names: Array[String] = []
	for rid_v in selected_roles:
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
		r_full_names.append(_role_display_name(rdef) if not dual_role_mode else _role_short_name(rdef))
	var roles_done := selected_roles.size() >= need_r
	var sub_1 := (" · ".join(r_full_names)) if roles_done else ("请选择 %d 名" % need_r)
	var sub_1_col := Color("#34D399") if roles_done else Color("#94A3B8")

	var t_names: Array[String] = []
	for tid_v in selected_talents:
		var tdef: Dictionary = GameDB.talents_by_id.get(String(tid_v), {})
		t_names.append(String(tdef.get("name", tid_v)))
	var talents_done := selected_talents.size() >= need_t
	var sub_2 := (" · ".join(t_names)) if talents_done else ("已选 %d / %d" % [selected_talents.size(), need_t])
	var sub_2_col := Color("#C4B5FD") if talents_done else Color("#94A3B8")

	var cards_cnt := selected_cards.size()
	var sub_3 := ("已留 0 张  ·  每张 %d 体力" % buy_cost) if cards_cnt == 0 else ("已留 %d 张  ·  -%d 体力" % [cards_cnt, spend_sta])
	var sub_3_col := Color("#FDE047") if cards_cnt > 0 else Color("#94A3B8")

	var step_cards := [
		{"idx": 1, "rect": Rect2(36.0, 82.0, 420.0, 74.0), "main": "1  角色", "sub": sub_1, "sub_col": sub_1_col, "acc": Color("#10B981")},
		{"idx": 2, "rect": Rect2(472.0, 82.0, 420.0, 74.0), "main": "2  天赋", "sub": sub_2, "sub_col": sub_2_col, "acc": Color("#8B5CF6")},
		{"idx": 3, "rect": Rect2(908.0, 82.0, 420.0, 74.0), "main": "3  起手牌", "sub": sub_3, "sub_col": sub_3_col, "acc": Color("#F59E0B")}
	]

	for sc_d in step_cards:
		var s_idx := int(sc_d["idx"])
		var srect: Rect2 = sc_d["rect"]
		_step_tab_rects[s_idx] = srect
		var is_cur := (select_step == s_idx)
		var is_hov := (_hover_btn == ("stab:" + str(s_idx)))
		var acc_c: Color = sc_d["acc"]
		var sbg := Color("#1E293B") if is_cur else (Color("#1B2230") if is_hov else Color("#161B24"))
		var sbd := acc_c if is_cur else (Color("#64748B") if is_hov else Color("#334155"))
		GameDB.draw_panel_pod(self, srect, sbg, sbd, 12, 8 if is_cur else 0, 0.20, 2 if is_cur else 1)
		if is_cur:
			GameDB.draw_pill(self, Rect2(srect.position.x + 2.0, srect.position.y + 12.0, 4.0, srect.size.y - 24.0), acc_c, Color(0, 0, 0, 0), 0, 2)
		draw_string(GameDB.font_bold, Vector2(srect.position.x + 20.0, srect.position.y + 30.0), String(sc_d["main"]), HORIZONTAL_ALIGNMENT_LEFT, srect.size.x - 36.0, 17, Color("#F8FAFC"))
		draw_string(GameDB.font_bold, Vector2(srect.position.x + 20.0, srect.position.y + 56.0), String(sc_d["sub"]), HORIZONTAL_ALIGNMENT_LEFT, srect.size.x - 36.0, 15, sc_d["sub_col"] as Color)

	# 区域 C：右侧实时起始数值舱 Rect2(1348, 82, 536, 74)
	var vit_pod := Rect2(1348.0, 82.0, 536.0, 74.0)
	GameDB.draw_panel_pod(self, vit_pod, Color("#161B24"), Color("#334155"), 12, 6, 0.18, 1)

	var net_v := _compute_live_net_vitals()
	var chip_specs := [
		{
			"key": "stamina",
			"val": int(net_v["stamina"]),
			"icon_sz": 26.0,
			"font_sz": 26,
			"fg": Color("#FDE047") if int(net_v["stamina"]) >= 0 else Color("#FB7185"),
			"bg": Color("#241E14"),
			"bd": Color("#F59E0B", 0.72)
		},
		{
			"key": "sanity",
			"val": int(net_v["sanity"]),
			"icon_sz": 24.0,
			"font_sz": 22,
			"fg": Color("#5EEAD4"),
			"bg": Color("#132627"),
			"bd": Color("#2DD4BF", 0.72)
		},
		{
			"key": "bond",
			"val": int(net_v["bond"]),
			"icon_sz": 24.0,
			"font_sz": 22,
			"fg": Color("#F9A8D4"),
			"bg": Color("#281724"),
			"bd": Color("#F472B6", 0.72)
		}
	]

	var chip_w := 148.0
	var chip_h := 48.0
	var chip_gap := 22.0
	var row_tot_w := chip_w * 3.0 + chip_gap * 2.0
	var cx := vit_pod.position.x + (vit_pod.size.x - row_tot_w) * 0.5
	var cy := vit_pod.position.y + (vit_pod.size.y - chip_h) * 0.5

	for cs in chip_specs:
		var vk := String(cs["key"])
		var pulse_v := float(_vital_pulse[vk])
		var scale_bump := sin(pulse_v * PI) * 0.16 if pulse_v > 0.0 else 0.0
		var grow_w := chip_w * scale_bump * 0.35
		var grow_h := chip_h * scale_bump * 0.35
		var crect := Rect2(cx - grow_w * 0.5, cy - grow_h * 0.5, chip_w + grow_w, chip_h + grow_h)
		var bd_col: Color = (cs["fg"] as Color) if pulse_v > 0.05 else (cs["bd"] as Color)
		GameDB.draw_pill(self, crect, cs["bg"] as Color, bd_col, 2 if pulse_v > 0.05 else 1, 12)

		var ic_sz := float(cs["icon_sz"])
		var ic_tex := GameDB.get_res_icon(vk)
		var val_str := str(int(cs["val"]))
		var fsz := int(round(float(cs["font_sz"]) * (1.0 + scale_bump * 0.6)))
		var num_w := GameDB.font_num.get_string_size(val_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x if GameDB.font_num != null else 36.0
		var content_w := ic_sz + 10.0 + num_w
		var ix := crect.position.x + (crect.size.x - content_w) * 0.5
		if ic_tex != null:
			draw_texture_rect(ic_tex, Rect2(ix, crect.position.y + (crect.size.y - ic_sz) * 0.5, ic_sz, ic_sz), false)
		if GameDB.font_num != null:
			draw_string(GameDB.font_num, Vector2(ix + ic_sz + 10.0, crect.position.y + crect.size.y * 0.5 + float(fsz) * 0.35), val_str, HORIZONTAL_ALIGNMENT_LEFT, num_w + 16.0, fsz, cs["fg"] as Color)

		var dd: Dictionary = _vital_delta[vk]
		var dt := float(dd["t"])
		var dv := int(dd["val"])
		if dt > 0.01 and dv != 0 and GameDB.font_num != null:
			var prog := 1.0 - (dt / 1.15)
			var alpha := clampf(dt / 0.38, 0.0, 1.0)
			var d_str := ("+%d" % dv) if dv > 0 else str(dv)
			var d_col := Color("#4ADE80", alpha) if dv > 0 else Color("#FB7185", alpha)
			draw_string(
				GameDB.font_num,
				Vector2(crect.end.x - 42.0, crect.position.y + 8.0 - prog * 12.0),
				d_str,
				HORIZONTAL_ALIGNMENT_RIGHT,
				40.0,
				15,
				d_col
			)

		cx += chip_w + chip_gap

	# 区域 D：主卡牌舞台 Rect2(36, 170, 1848, 882)，冷瓷底 #EEF3F8，零区头横幅废话
	var stage_pod := Rect2(36.0, 170.0, 1848.0, 882.0)
	GameDB.draw_panel_pod(self, stage_pod, Color("#EEF3F8"), Color("#CBD5E1"), 18, 12, 0.14, 1)

	if _show_setup_tip:
		var badge_col := Color("#10B981")
		var tip_txt := ""
		if select_step == 1:
			badge_col = Color("#10B981")
			if dual_role_mode:
				tip_txt = "选择 2 名病患身份组合专属技能，起始体力为两人之和减 42，理智取两人均值。"
			else:
				tip_txt = "选择 1 名病患身份，决定本局的起始体力、理智与专属技能。"
		elif select_step == 2:
			badge_col = Color("#8B5CF6")
			tip_txt = "勾选 2 项天赋，为开局补充起始属性、资源或特殊效果。"
		else:
			badge_col = Color("#D97706")
			tip_txt = "每留 1 张起手牌花 3 点体力，未留下的牌会进入弃牌堆，请留足第 1 天打牌体力。"

		var txt_w := GameDB.font_bold.get_string_size(tip_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var tip_w := clampf(50.0 + txt_w + 52.0, 440.0, 880.0)
		var tip_x := roundf((w - tip_w) * 0.5)
		var tip_r := Rect2(tip_x, 188.0, tip_w, 44.0)
		GameDB.draw_panel_pod(self, tip_r, Color("#FFFFFF", 0.95), Color("#CBD5E1"), 22, 8, 0.08, 1)

		var badge_r := Rect2(tip_r.position.x + 10.0, tip_r.position.y + 8.0, 28.0, 28.0)
		GameDB.draw_pill(self, badge_r, badge_col, Color.TRANSPARENT, 0, 14)
		draw_string(GameDB.font_num, Vector2(badge_r.position.x, badge_r.position.y + 19.5), str(select_step), HORIZONTAL_ALIGNMENT_CENTER, 28.0, 15, Color("#FFFFFF"))
		draw_string(GameDB.font_bold, Vector2(tip_r.position.x + 50.0, tip_r.position.y + 27.5), tip_txt, HORIZONTAL_ALIGNMENT_LEFT, tip_w - 92.0, 15, Color("#1E293B"))

		_tip_close_rect = Rect2(tip_r.end.x - 36.0, tip_r.position.y + 8.0, 28.0, 28.0)
		var tc_hov := _hover_btn == "tip_close"
		if tc_hov:
			GameDB.draw_pill(self, _tip_close_rect, Color("#E2E8F0"), Color.TRANSPARENT, 0, 14)
		draw_string(GameDB.font_bold, Vector2(_tip_close_rect.position.x, _tip_close_rect.position.y + 19.2), "✕", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 14, Color("#0F172A") if tc_hov else Color("#64748B"))

	if _badge_overlay != null:
		_badge_overlay.queue_redraw()


func _draw_top_badges() -> void:
	if phase != "setup_select" or select_step != 3 or peeking_board:
		return
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	for cid_v in selected_cards:
		var cid := String(cid_v)
		if _hand_card_nodes.has(cid):
			var node: Control = _hand_card_nodes[cid]
			if node != null and is_instance_valid(node):
				var cw := 188.0 * node.scale.x
				var tag_r := Rect2(node.position.x + (cw - 92.0) * 0.5, node.position.y - 26.0, 92.0, 22.0)
				GameDB.draw_pill(_badge_overlay, tag_r, Color("#D97706"), Color("#FEF08A"), 2, 11)
				_badge_overlay.draw_string(GameDB.font_bold, Vector2(tag_r.position.x, tag_r.position.y + 16.0), "-%d 体力" % buy_cost, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 12, Color("#FFFFFF"))
