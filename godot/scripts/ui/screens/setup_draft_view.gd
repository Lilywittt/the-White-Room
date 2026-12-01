class_name SetupDraftView
extends Control

## 《白屋 · 逃离圣心医院》v2.1 全屏三步苏醒准备舞台（1920 × 1080 中轴对称）
## 去墨绿纯石墨底幕 + 选中角色专属故事涂装光晕联动 + 零括号算术废话

signal draft_card_picked(item_id: String)
signal loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal peek_board_toggled(peeking: bool)
signal back_to_title_requested()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")

var phase: String = "setup_draft_hand_1"
var active_player_name: String = "病患"
var dual_role_mode: bool = false
var draft_pack: Array = []
var draft_kind: String = "card"
var drafted_Summary_text: String = ""

var role_pool: Array = []
var talent_pool: Array = []
var hand_pool: Array = []

var selected_roles: Array = []
var selected_talents: Array = []
var selected_cards: Array = []
var preview_result: Dictionary = {}
var peeking_board: bool = false
var select_step: int = 1

var _pick_selected_id: String = ""
var _card_container: Control
var _badge_overlay: Control
var _spawned_cards: Array = []
var _confirm_rect: Rect2 = Rect2()
var _prev_step_rect: Rect2 = Rect2()
var _step_tabs_rects: Dictionary = {}
var _peek_rect: Rect2 = Rect2()
var _back_box_rect: Rect2 = Rect2()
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
	add_child(_card_container)

	_badge_overlay = Control.new()
	_badge_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badge_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_overlay.z_index = 55
	_badge_overlay.draw.connect(_draw_top_badges)
	add_child(_badge_overlay)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	if _stamina_pulse > 0.0:
		_stamina_pulse = maxf(0.0, _stamina_pulse - delta * 3.8)
		queue_redraw()

func show_draft_step(p_phase: String, p_name: String, kind: String, pack_items: Array, summary_str: String) -> void:
	visible = true
	peeking_board = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	phase = p_phase
	active_player_name = p_name
	draft_kind = kind
	draft_pack = pack_items
	drafted_Summary_text = summary_str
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
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	for i in range(mini(2, talents.size())):
		selected_talents.append(String(talents[i]["id"]))
	preview_result = initial_preview
	_last_rem_stamina = int(initial_preview.get("remaining_stamina", 40))
	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards(true)
	queue_redraw()

func set_select_step(step_num: int) -> void:
	var clamped := clampi(step_num, 1, 3)
	var changed := (clamped != select_step)
	select_step = clamped
	_rebuild_physical_cards(changed)
	queue_redraw()

func update_preview_result(prev: Dictionary) -> void:
	var new_rem := int(prev.get("remaining_stamina", 40))
	if _last_rem_stamina != -999 and new_rem != _last_rem_stamina:
		_stamina_pulse = 1.0
	_last_rem_stamina = new_rem
	preview_result = prev
	if phase == "setup_select" and select_step == 3:
		for idx in range(mini(hand_pool.size(), _spawned_cards.size())):
			var pc: Control = _spawned_cards[idx]
			if pc != null and is_instance_valid(pc) and pc.get_card_kind() == "card":
				var c_it: Dictionary = hand_pool[idx]
				var cid := String(c_it.get("id", ""))
				var state_d := _build_setup_card_state(c_it, selected_cards.has(cid), false)
				pc.set_state_info(state_d)
	queue_redraw()
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()

func _clear_spawned_cards() -> void:
	if _card_container == null:
		return
	for c in _spawned_cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_spawned_cards.clear()

func _rebuild_physical_cards(animate_entrance: bool = false) -> void:
	_clear_spawned_cards()
	if _card_container == null:
		return
	_card_container.visible = not peeking_board
	if peeking_board:
		return

	var w := size.x if size.x > 400.0 else 1920.0

	if phase != "setup_select":
		var cnt := draft_pack.size()
		if cnt == 0:
			return
		var sc := 1.28 if cnt <= 5 else 1.08
		var cw := 188.0 * sc
		var gap := 34.0
		var total_w := float(cnt) * cw + float(maxi(0, cnt - 1)) * gap
		var sx := (w - total_w) * 0.5
		var sy := 278.0
		for i in range(cnt):
			var item: Dictionary = draft_pack[i]
			var iid := String(item["id"])
			var sel := _pick_selected_id == iid
			var pc := _make_item_card(draft_kind, item, sel)
			var target_pos := Vector2(sx + float(i) * (cw + gap) + (cw - 188.0) * 0.5, sy + (-16.0 if sel else 0.0))
			_place_card_with_motion(pc, sc, target_pos, i, animate_entrance)
			var cap_id := iid
			pc.card_pressed.connect(func(_cid: String):
				Sfx.play_card_hover()
				_pick_selected_id = cap_id
				_rebuild_physical_cards(false)
				queue_redraw()
			)
			_bind_hover_zoom(pc, sc)
			_card_container.add_child(pc)
			_spawned_cards.append(pc)
		return

	if select_step == 1:
		var r_cnt := role_pool.size()
		if r_cnt == 0:
			return
		var r_sc := 1.38 if r_cnt <= 5 else 1.16
		var rw := 188.0 * r_sc
		var r_gap := 46.0 if r_cnt <= 5 else 24.0
		var r_tot := float(r_cnt) * rw + float(maxi(0, r_cnt - 1)) * r_gap
		var rx0 := (w - r_tot) * 0.5
		var ry0 := 284.0
		for i in range(r_cnt):
			var r_it: Dictionary = role_pool[i]
			var rid := String(r_it["id"])
			var r_sel := selected_roles.has(rid)
			var rpc := _make_item_card("role", r_it, r_sel)
			var tpos := Vector2(rx0 + float(i) * (rw + r_gap) + (rw - 188.0) * 0.5, ry0 + (-16.0 if r_sel else 0.0))
			_place_card_with_motion(rpc, r_sc, tpos, i, animate_entrance)
			var cap_r := rid
			rpc.card_pressed.connect(func(_cid: String):
				Sfx.play_card_hover()
				_toggle_pool_item("role", cap_r)
			)
			_bind_hover_zoom(rpc, r_sc)
			_card_container.add_child(rpc)
			_spawned_cards.append(rpc)

	elif select_step == 2:
		var t_cnt := talent_pool.size()
		if t_cnt == 0:
			return
		var t_sc := 1.34
		var tw := 188.0 * t_sc
		var t_gap := 48.0
		var t_tot := float(t_cnt) * tw + float(maxi(0, t_cnt - 1)) * t_gap
		var tx0 := (w - t_tot) * 0.5
		var ty0 := 292.0
		for j in range(t_cnt):
			var t_it: Dictionary = talent_pool[j]
			var tid := String(t_it["id"])
			var t_sel := selected_talents.has(tid)
			var tpc := _make_item_card("talent", t_it, t_sel)
			var tpos2 := Vector2(tx0 + float(j) * (tw + t_gap) + (tw - 188.0) * 0.5, ty0 + (-16.0 if t_sel else 0.0))
			_place_card_with_motion(tpc, t_sc, tpos2, j, animate_entrance)
			var cap_t := tid
			tpc.card_pressed.connect(func(_cid: String):
				Sfx.play_card_hover()
				_toggle_pool_item("talent", cap_t)
			)
			_bind_hover_zoom(tpc, t_sc)
			_card_container.add_child(tpc)
			_spawned_cards.append(tpc)

	else:
		var cols := 5
		var c_sc := 1.06
		var cw2 := 188.0 * c_sc
		var ch2 := 268.0 * c_sc
		var gap_x := 44.0
		var gap_y := 28.0
		var row_w := float(cols) * cw2 + float(cols - 1) * gap_x
		var sx2 := (w - row_w) * 0.5
		var sy2 := 196.0
		for idx in range(hand_pool.size()):
			var c_it: Dictionary = hand_pool[idx]
			var cid := String(c_it["id"])
			var c_sel := selected_cards.has(cid)
			var cpc := _make_item_card("card", c_it, c_sel)
			var col_i := idx % cols
			var row_i := idx / cols
			var tpos3 := Vector2(
				sx2 + float(col_i) * (cw2 + gap_x) + (cw2 - 188.0) * 0.5,
				sy2 + float(row_i) * (ch2 + gap_y) + (-12.0 if c_sel else 0.0)
			)
			_place_card_with_motion(cpc, c_sc, tpos3, idx, animate_entrance)
			var cap_c := cid
			cpc.card_pressed.connect(func(_cid2: String):
				Sfx.play_chip_clink(1)
				_toggle_pool_item("card", cap_c)
			)
			_bind_hover_zoom(cpc, c_sc)
			_card_container.add_child(cpc)
			_spawned_cards.append(cpc)

func _place_card_with_motion(pc: Control, sc: float, target_pos: Vector2, idx: int, animate: bool) -> void:
	pc.scale = Vector2(sc, sc)
	if not animate:
		pc.position = target_pos
		return
	pc.position = target_pos + Vector2(0.0, 52.0)
	pc.modulate = Color(1, 1, 1, 0.0)
	var tw := pc.create_tween()
	tw.tween_interval(float(idx) * 0.04)
	tw.tween_property(pc, "position", target_pos, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pc, "modulate:a", 1.0, 0.18)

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

func _bind_hover_zoom(pc: Control, base_sc: float) -> void:
	pc.z_index = 5
	pc.card_hovered.connect(func(cid: String, hov: bool):
		pc.z_index = 50 if hov else 5
		if pc.get_card_kind() == "card":
			var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
			var is_sel := selected_cards.has(cid) or (_pick_selected_id == cid and phase != "setup_select")
			pc.set_state_info(_build_setup_card_state(cdef, is_sel, hov))
		var tw := create_tween()
		var tgt := base_sc * 1.10 if hov else base_sc
		tw.tween_property(pc, "scale", Vector2(tgt, tgt), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)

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
		elif not peeking_board and _prev_step_rect.has_point(mpos):
			h = "prev_step"
		elif not peeking_board and _confirm_rect.has_point(mpos):
			h = "confirm"
		elif not peeking_board:
			for k in _step_tabs_rects.keys():
				if _step_tabs_rects[k].has_point(mpos):
					h = "tab:" + String(k)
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

		if _prev_step_rect.has_point(mpos) and phase == "setup_select" and select_step > 1:
			Sfx.play_button()
			set_select_step(select_step - 1)
			return

		for k in _step_tabs_rects.keys():
			if _step_tabs_rects[k].has_point(mpos):
				Sfx.play_button()
				set_select_step(int(k))
				return

		if _confirm_rect.has_point(mpos):
			if phase != "setup_select":
				if not _pick_selected_id.is_empty():
					Sfx.play_card_draw()
					draft_card_picked.emit(_pick_selected_id)
				return
			var need_r := 2 if dual_role_mode else 1
			if select_step == 1:
				if selected_roles.size() == need_r:
					Sfx.play_button()
					set_select_step(2)
				else:
					Sfx.play_error()
				return
			if select_step == 2:
				if selected_talents.size() == 2:
					Sfx.play_button()
					set_select_step(3)
				else:
					Sfx.play_error()
				return
			if bool(preview_result.get("valid", false)):
				Sfx.play_stamp()
				loadout_confirmed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
			else:
				Sfx.play_error()

func _get_active_livery() -> Dictionary:
	var rid := String(selected_roles[0]) if not selected_roles.is_empty() else (_pick_selected_id if draft_kind == "role" else "R01")
	return GameDB.get_role_livery(rid)

func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_step_tabs_rects.clear()
	_prev_step_rect = Rect2()

	var liv := _get_active_livery()
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]

	_peek_rect = Rect2(w - 224, 18, 196, 48)
	if peeking_board:
		GameDB.draw_panel_pod(self, _peek_rect, role_prim, role_acc, 12, 16, 0.42, 2)
		draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 32), "◂ 返回准备", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 18, Color("#FFFFFF"))
		return

	# 全屏纯净深石墨舞台底幕 + 角色专属主题色光晕
	draw_rect(Rect2(0, 0, w, h), Color("#12151D"), true)
	draw_circle(Vector2(w * 0.5, h * 0.46), 540.0, Color(role_prim.r, role_prim.g, role_prim.b, 0.16))
	GameDB.draw_role_crest(self, Vector2(w * 0.5, h * 0.48), 220.0, String(selected_roles[0]) if not selected_roles.is_empty() else "R01", 0.05)

	var head := Rect2(0, 0, w, 84)
	draw_rect(head, Color("#0C0F15"), true)
	draw_line(Vector2(0, 84), Vector2(w, 84), role_prim, 2.5)

	_back_box_rect = Rect2(28, 18, 128, 48)
	var b_hov := _hover_btn == "back_box"
	GameDB.draw_panel_pod(self, _back_box_rect, Color("#242C3B") if b_hov else Color("#181D27"), role_acc if b_hov else Color("#333E52"), 12, 0, 0.0, 1)
	draw_string(GameDB.font_bold, Vector2(_back_box_rect.position.x, _back_box_rect.position.y + 32), "◂ 主菜单", HORIZONTAL_ALIGNMENT_CENTER, 128, 17, Color("#E2E8F0"))

	var pk_hov := _hover_btn == "peek"
	GameDB.draw_panel_pod(self, _peek_rect, role_prim if pk_hov else Color("#181D27"), role_acc if pk_hov else Color("#333E52"), 12, 0, 0.0, 1)
	draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 32), "预览医院地图", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 17, Color("#F8FAFC"))

	if phase != "setup_select":
		_draw_draft_chrome(w, h, role_prim, role_acc)
	else:
		_draw_select_chrome(w, h, role_prim, role_acc)

func _draw_draft_chrome(w: float, h: float, role_prim: Color, role_acc: Color) -> void:
	var step_title := "传阅初始记忆"
	match phase:
		"setup_draft_hand_2": step_title = "传阅第二批记忆"
		"setup_draft_talent": step_title = "传阅伴生特质"
		"setup_draft_role": step_title = "确认病患身份"

	draw_string(GameDB.font_bold, Vector2(0, 54), "%s  ·  %s" % [step_title, active_player_name], HORIZONTAL_ALIGNMENT_CENTER, w, 28, Color("#F8FAFC"))
	if not drafted_Summary_text.is_empty():
		draw_string(GameDB.font_bold, Vector2(0, 156), drafted_Summary_text, HORIZONTAL_ALIGNMENT_CENTER, w, 19, role_acc)

	_confirm_rect = Rect2((w - 320.0) * 0.5, h - 118.0, 320.0, 66.0)
	var chov := _hover_btn == "confirm"
	GameDB.draw_panel_pod(self, _confirm_rect, role_prim.lightened(0.10) if chov else role_prim, role_acc, 16, 18, 0.42, 2)
	draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 42), "留下这张 ▸", HORIZONTAL_ALIGNMENT_CENTER, 320, 22, Color("#FFFFFF"))

func _draw_select_chrome(w: float, h: float, role_prim: Color, role_acc: Color) -> void:
	var need_r := 2 if dual_role_mode else 1
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	var start_sta := int(preview_result.get("starting_stamina", 40))
	var rem_sta := int(preview_result.get("remaining_stamina", start_sta - selected_cards.size() * buy_cost))
	var valid := bool(preview_result.get("valid", false))

	var step_defs := [
		{"k": "1", "lbl": "1  病患身份"},
		{"k": "2", "lbl": "2  伴生特质"},
		{"k": "3", "lbl": "3  初始记忆"}
	]
	var tab_w := 206.0
	var tab_gap := 18.0
	var tx0 := (w - (tab_w * 3.0 + tab_gap * 2.0)) * 0.5
	for i in range(3):
		var sd: Dictionary = step_defs[i]
		var s_num := i + 1
		var tr := Rect2(tx0 + float(i) * (tab_w + tab_gap), 18, tab_w, 48)
		_step_tabs_rects[String(sd["k"])] = tr
		var cur := (select_step == s_num)
		var done := (s_num < select_step)
		var bg := role_prim if cur else (Color("#1F2A38") if done else Color("#161A23"))
		var bd := role_acc if cur else (role_prim if done else Color("#2F384A"))
		GameDB.draw_pill(self, tr, bg, bd, 2 if cur else 1, 24)
		draw_string(GameDB.font_bold, Vector2(tr.position.x, tr.position.y + 32), String(sd["lbl"]), HORIZONTAL_ALIGNMENT_CENTER, tab_w, 18, Color("#FFFFFF") if (cur or done) else Color("#94A3B8"))

	if select_step == 1:
		draw_string(GameDB.font_bold, Vector2(0, 174), "唤醒病患身份" if need_r == 1 else "唤醒双人身份", HORIZONTAL_ALIGNMENT_CENTER, w, 38, Color("#F8FAFC"))
		if need_r > 1:
			_draw_slot_dots(w * 0.5, 214.0, selected_roles.size(), need_r, role_acc)
	elif select_step == 2:
		draw_string(GameDB.font_bold, Vector2(0, 170), "点亮两项伴生特质", HORIZONTAL_ALIGNMENT_CENTER, w, 38, Color("#F8FAFC"))
		_draw_slot_dots(w * 0.5, 214.0, selected_talents.size(), 2, Color("#A78BFA"))
		_draw_chosen_role_chip(role_prim, role_acc)
	else:
		draw_string(GameDB.font_bold, Vector2(0, 148), "留存脑海中的初始记忆", HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color("#F8FAFC"))
		_draw_chosen_role_chip(role_prim, role_acc)
	if _badge_overlay != null:
		_badge_overlay.queue_redraw()

	var foot_y := h - 108.0
	var sta_pod := Rect2(88.0, foot_y, 286.0, 74.0)
	var p_scale := 1.0 + _stamina_pulse * 0.14
	GameDB.draw_panel_pod(self, sta_pod, Color("#181C26"), Color("#F59E0B") if _stamina_pulse > 0.1 else Color("#3A4559"), 18, 16, 0.38, 2)
	var sta_ic := GameDB.get_res_icon("stamina")
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(sta_pod.position.x + 20, sta_pod.position.y + 17, 40, 40), false)
	draw_string(GameDB.font_bold, Vector2(sta_pod.position.x + 72, sta_pod.position.y + 46), "苏醒体力", HORIZONTAL_ALIGNMENT_LEFT, 108, 19, Color("#CBD5E1"))
	draw_string(
		GameDB.font_num,
		Vector2(sta_pod.end.x - 104, sta_pod.position.y + 49),
		str(rem_sta),
		HORIZONTAL_ALIGNMENT_RIGHT,
		84,
		int(32.0 * p_scale),
		Color("#FDE047") if valid else Color("#FB7185")
	)

	if select_step > 1:
		_prev_step_rect = Rect2(w - 576.0, foot_y + 6.0, 164.0, 62.0)
		var phov := _hover_btn == "prev_step"
		GameDB.draw_panel_pod(self, _prev_step_rect, Color("#242E3F") if phov else Color("#181D27"), role_acc if phov else Color("#343F52"), 14, 0, 0.0, 1)
		draw_string(GameDB.font_bold, Vector2(_prev_step_rect.position.x, _prev_step_rect.position.y + 40), "◂ 上一步", HORIZONTAL_ALIGNMENT_CENTER, 164.0, 20, Color("#E2E8F0"))

	_confirm_rect = Rect2(w - 392.0, foot_y + 4.0, 304.0, 66.0)
	var chov := _hover_btn == "confirm"
	var btn_fill := role_prim.lightened(0.10) if chov else role_prim
	if select_step == 1:
		var ok1 := selected_roles.size() == need_r
		var rname := _primary_selected_role_short_name()
		var btn1 := ("以此身份苏醒 · %s ▸" % rname) if (need_r == 1 and not rname.is_empty()) else "确认身份 ▸"
		GameDB.draw_panel_pod(self, _confirm_rect, btn_fill if ok1 else Color("#334155"), role_acc if ok1 else Color("#475569"), 16, 18, 0.42, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 42), btn1, HORIZONTAL_ALIGNMENT_CENTER, 304.0, 21, Color("#FFFFFF"))
	elif select_step == 2:
		var ok2 := selected_talents.size() == 2
		GameDB.draw_panel_pod(self, _confirm_rect, btn_fill if ok2 else Color("#334155"), role_acc if ok2 else Color("#475569"), 16, 18, 0.42, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 42), "继续 · 初始记忆 ▸", HORIZONTAL_ALIGNMENT_CENTER, 304.0, 21, Color("#FFFFFF"))
	else:
		GameDB.draw_panel_pod(self, _confirm_rect, btn_fill if valid else Color("#334155"), role_acc if valid else Color("#475569"), 16, 20, 0.45, 2)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 42), "推开房门 · 第 1 天", HORIZONTAL_ALIGNMENT_CENTER, 304.0, 22, Color("#FFFFFF"))

func _primary_selected_role_short_name() -> String:
	if selected_roles.is_empty():
		return ""
	var rdef: Dictionary = GameDB.roles_by_id.get(String(selected_roles[0]), {})
	var full := String(rdef.get("name", ""))
	if full.contains("·"):
		var parts := full.split("·")
		return parts[parts.size() - 1].strip_edges()
	return full

func _draw_slot_dots(cx: float, cy: float, filled_cnt: int, total_cnt: int, col: Color) -> void:
	var gap := 28.0
	var sx := cx - float(total_cnt - 1) * gap * 0.5
	for i in range(total_cnt):
		var pt := Vector2(sx + float(i) * gap, cy)
		if i < filled_cnt:
			draw_circle(pt, 9.0, col)
			draw_circle(pt, 14.0, Color(col.r, col.g, col.b, 0.25))
		else:
			draw_arc(pt, 8.5, 0.0, TAU, 24, Color("#475569"), 2.0, true)

func _draw_chosen_role_chip(role_prim: Color, role_acc: Color) -> void:
	if selected_roles.is_empty():
		return
	var rid := String(selected_roles[0])
	var chip := Rect2(88.0, 108.0, 256.0, 64.0)
	GameDB.draw_panel_pod(self, chip, Color("#181C26"), role_acc, 14, 10, 0.30, 1)
	var ptex := GameDB.get_role_portrait(rid)
	if ptex != null:
		draw_texture_rect(ptex, Rect2(chip.position.x + 8, chip.position.y + 6, 52, 52), false)
	var shown := _primary_selected_role_short_name()
	if selected_roles.size() > 1:
		var r2: Dictionary = GameDB.roles_by_id.get(String(selected_roles[1]), {})
		var n2 := String(r2.get("name", ""))
		if n2.contains("·"):
			var p2 := n2.split("·")
			n2 = p2[p2.size() - 1].strip_edges()
		shown += " & " + n2
	draw_string(GameDB.font_bold, Vector2(chip.position.x + 70, chip.position.y + 40), shown, HORIZONTAL_ALIGNMENT_LEFT, 174, 20, role_prim.lightened(0.45))

func _draw_top_badges() -> void:
	if phase != "setup_select" or select_step != 3 or peeking_board:
		return
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	for idx in range(mini(hand_pool.size(), _spawned_cards.size())):
		var c_it: Dictionary = hand_pool[idx]
		var cid := String(c_it.get("id", ""))
		if selected_cards.has(cid):
			var node: Control = _spawned_cards[idx]
			if node != null and is_instance_valid(node):
				var card_center_x := node.position.x + 94.0
				var card_top_y := node.position.y - (node.scale.y - 1.0) * 134.0
				var tag_r := Rect2(card_center_x - 44.0, card_top_y - 16.0, 88.0, 25.0)
				GameDB.draw_pill(_badge_overlay, tag_r, Color("#D97706"), Color("#FEF08A"), 2, 12)
				_badge_overlay.draw_string(GameDB.font_bold, Vector2(tag_r.position.x, tag_r.position.y + 17.5), "✓ -%d 体力" % buy_cost, HORIZONTAL_ALIGNMENT_CENTER, 88.0, 13, Color("#FFFFFF"))
