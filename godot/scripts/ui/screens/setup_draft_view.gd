class_name SetupDraftView
extends Control

## 《白屋 · 逃离圣心医院》v2.0 实体卡牌两步式开局选配台
## 全程采用真实 PhysicalCard 实体卡牌渲染（带角色立绘、场景原画、斜向光泽着色器与悬停放大），彻底消灭平涂大白框

signal draft_card_picked(item_id: String)
signal loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal peek_board_toggled(peeking: bool)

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
var _spawned_cards: Array = []
var _confirm_rect: Rect2 = Rect2()
var _step_tabs_rects: Dictionary = {}
var _peek_rect: Rect2 = Rect2()
var _hover_btn: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card_container = Control.new()
	_card_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_card_container)

func show_draft_step(p_phase: String, p_name: String, kind: String, pack_items: Array, summary_str: String) -> void:
	visible = true
	peeking_board = false
	phase = p_phase
	active_player_name = p_name
	draft_kind = kind
	draft_pack = pack_items
	drafted_Summary_text = summary_str
	_pick_selected_id = String(pack_items[0]["id"]) if not pack_items.is_empty() else ""
	_rebuild_physical_cards()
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
	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards()
	queue_redraw()

func set_select_step(step_num: int) -> void:
	select_step = clampi(step_num, 1, 2)
	_rebuild_physical_cards()
	queue_redraw()

func update_preview_result(prev: Dictionary) -> void:
	preview_result = prev
	queue_redraw()

func _clear_spawned_cards() -> void:
	if _card_container == null:
		return
	for c in _spawned_cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_spawned_cards.clear()

func _rebuild_physical_cards() -> void:
	_clear_spawned_cards()
	if _card_container == null:
		return
	_card_container.visible = not peeking_board
	if peeking_board:
		return

	var w := maxf(size.x, 1480.0)
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))

	if phase != "setup_select":
		var cnt := draft_pack.size()
		if cnt == 0:
			return
		var sc := 1.12 if cnt <= 5 else 0.98
		var cw := 188.0 * sc
		var gap := 22.0
		var total_w := float(cnt) * cw + float(maxi(0, cnt - 1)) * gap
		var sx := (w - total_w) * 0.5
		var sy := 240.0
		for i in range(cnt):
			var item: Dictionary = draft_pack[i]
			var iid := String(item["id"])
			var sel := _pick_selected_id == iid
			var pc := _make_item_card(draft_kind, item, sel, "")
			pc.scale = Vector2(sc, sc)
			pc.position = Vector2(sx + float(i) * (cw + gap) + (cw - 188.0) * 0.5, sy + (0.0 if not sel else -12.0))
			var cap_id := iid
			pc.card_pressed.connect(func(_cid: String):
				Sfx.play_card_hover()
				_pick_selected_id = cap_id
				_rebuild_physical_cards()
				queue_redraw()
			)
			_bind_hover_zoom(pc, sc)
			_card_container.add_child(pc)
			_spawned_cards.append(pc)
		return

	if select_step == 1:
		# 第一步：上半排 4 张角色立绘档案卡 + 下半排 4 张起始天赋卡
		var r_cnt := role_pool.size()
		if r_cnt > 0:
			var r_sc := 1.06
			var rw := 188.0 * r_sc
			var r_gap := 32.0
			var r_tot := float(r_cnt) * rw + float(maxi(0, r_cnt - 1)) * r_gap
			var rx0 := (w - r_tot) * 0.5
			for i in range(r_cnt):
				var r_it: Dictionary = role_pool[i]
				var rid := String(r_it["id"])
				var r_sel := selected_roles.has(rid)
				var rpc := _make_item_card("role", r_it, r_sel, "已选角色" if r_sel else "点击选用")
				rpc.scale = Vector2(r_sc, r_sc)
				rpc.position = Vector2(rx0 + float(i) * (rw + r_gap) + (rw - 188.0) * 0.5, 162.0 + (-8.0 if r_sel else 0.0))
				var cap_r := rid
				rpc.card_pressed.connect(func(_cid: String):
					Sfx.play_card_hover()
					_toggle_pool_item("role", cap_r)
				)
				_bind_hover_zoom(rpc, r_sc)
				_card_container.add_child(rpc)
				_spawned_cards.append(rpc)

		var t_cnt := talent_pool.size()
		if t_cnt > 0:
			var t_sc := 1.02
			var tw := 188.0 * t_sc
			var t_gap := 34.0
			var t_tot := float(t_cnt) * tw + float(maxi(0, t_cnt - 1)) * t_gap
			var tx0 := (w - t_tot) * 0.5
			for j in range(t_cnt):
				var t_it: Dictionary = talent_pool[j]
				var tid := String(t_it["id"])
				var t_sel := selected_talents.has(tid)
				var tpc := _make_item_card("talent", t_it, t_sel, "免费携带" if t_sel else "点击勾选")
				tpc.scale = Vector2(t_sc, t_sc)
				tpc.position = Vector2(tx0 + float(j) * (tw + t_gap) + (tw - 188.0) * 0.5, 524.0 + (-8.0 if t_sel else 0.0))
				var cap_t := tid
				tpc.card_pressed.connect(func(_cid: String):
					Sfx.play_card_hover()
					_toggle_pool_item("talent", cap_t)
				)
				_bind_hover_zoom(tpc, t_sc)
				_card_container.add_child(tpc)
				_spawned_cards.append(tpc)
	else:
		# 第二步：10 张真实实体候选起手牌（5 × 2 宽敞陈列）
		var cols := 5
		var c_sc := 1.02
		var cw2 := 188.0 * c_sc
		var ch2 := 268.0 * c_sc
		var gap_x := 36.0
		var gap_y := 26.0
		var row_w := float(cols) * cw2 + float(cols - 1) * gap_x
		var sx2 := (w - row_w) * 0.5
		var sy2 := 162.0
		for idx in range(hand_pool.size()):
			var c_it: Dictionary = hand_pool[idx]
			var cid := String(c_it["id"])
			var c_sel := selected_cards.has(cid)
			var cpc := _make_item_card("card", c_it, c_sel, "")
			cpc.scale = Vector2(c_sc, c_sc)
			var col_i := idx % cols
			var row_i := idx / cols
			cpc.position = Vector2(
				sx2 + float(col_i) * (cw2 + gap_x) + (cw2 - 188.0) * 0.5,
				sy2 + float(row_i) * (ch2 + gap_y) + (-8.0 if c_sel else 0.0)
			)
			var cap_c := cid
			cpc.card_pressed.connect(func(_cid2: String):
				Sfx.play_card_hover()
				_toggle_pool_item("card", cap_c)
			)
			_bind_hover_zoom(cpc, c_sc)
			_card_container.add_child(cpc)
			_spawned_cards.append(cpc)

func _make_item_card(kind: String, data: Dictionary, sel: bool, _act_lbl: String) -> Control:
	var pc := PhysicalCardScript.new()
	match kind:
		"role":
			pc.setup_role_card(data, sel)
		"talent":
			pc.setup_talent_card(data, sel)
		_:
			pc.setup_card(data, {
				"playable": true,
				"selected": sel,
				"show_quote": false
			})
	return pc

func _bind_hover_zoom(pc: Control, base_sc: float) -> void:
	pc.z_index = 5
	pc.card_hovered.connect(func(cid: String, hov: bool):
		pc.z_index = 45 if hov else 5
		if pc.get_card_kind() == "card":
			pc.set_state_info({
				"playable": true,
				"selected": selected_cards.has(cid) or (_pick_selected_id == cid and phase != "setup_select"),
				"show_quote": hov
			})
		var tw := create_tween()
		var tgt := base_sc * 1.12 if hov else base_sc
		tw.tween_property(pc, "scale", Vector2(tgt, tgt), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)

func _toggle_pool_item(kind: String, id_str: String) -> void:
	var need_r := 2 if dual_role_mode else 1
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
				selected_cards.append(id_str)
	loadout_changed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
	_rebuild_physical_cards()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _peek_rect.has_point(mpos): h = "peek"
		elif _confirm_rect.has_point(mpos): h = "confirm"
		else:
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
			_rebuild_physical_cards()
			peek_board_toggled.emit(peeking_board)
			queue_redraw()
			return
		if peeking_board:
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
			if select_step == 1:
				var need_r := 2 if dual_role_mode else 1
				if selected_roles.size() == need_r and selected_talents.size() == 2:
					Sfx.play_button()
					set_select_step(2)
				else:
					Sfx.play_error()
				return
			if bool(preview_result.get("valid", false)):
				Sfx.play_stamp()
				loadout_confirmed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
			else:
				Sfx.play_error()

func _draw() -> void:
	var w := size.x
	var h := size.y
	_step_tabs_rects.clear()

	_peek_rect = Rect2(w - 216, 12, 198, 40)
	if peeking_board:
		GameDB.draw_panel_pod(self, _peek_rect, GameDB.COL_TEAL_PRIMARY, Color("#99f6e4"), 10, 12, 0.35, 2)
		draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 26), "◂ 返回苏醒准备", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 14, Color("#ffffff"))
		return

	var pod := Rect2(0, 0, w, h)
	GameDB.draw_panel_pod(self, pod, Color(0.08, 0.14, 0.20, 0.94), Color("#2c4658"), 16, 22, 0.42, 2)

	var head := Rect2(0, 0, w, 64)
	GameDB.draw_panel_pod(self, head, Color("#0a131a"), Color("#1e3444"), 14, 0, 0.0, 1)
	draw_line(Vector2(14, 64), Vector2(w - 14, 64), Color("#2bb7b0"), 2.0)

	var pk_hov := _hover_btn == "peek"
	GameDB.draw_panel_pod(self, _peek_rect, Color("#138784") if pk_hov else Color("#162a38"), Color("#5eead4"), 8, 0, 0.0, 1)
	draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x, _peek_rect.position.y + 26), "查看医院平面图", HORIZONTAL_ALIGNMENT_CENTER, _peek_rect.size.x, 13, Color("#f8fafc"))

	if phase != "setup_select":
		_draw_draft_chrome(w, h)
	else:
		_draw_select_chrome(w, h)

func _draw_draft_chrome(w: float, h: float) -> void:
	var step_title := "回溯初始记忆（第 1 轮）"
	match phase:
		"setup_draft_hand_2": step_title = "回溯初始记忆（第 2 轮）"
		"setup_draft_talent": step_title = "回溯伴生特质"
		"setup_draft_role": step_title = "确认病患身份"

	draw_string(GameDB.font_bold, Vector2(26, 40), "%s  ·  %s" % [step_title, active_player_name], HORIZONTAL_ALIGNMENT_LEFT, 760, 20, Color("#f8fafc"))
	draw_string(GameDB.font_sans, Vector2(28, 102), "选择 1 张留下，其余交由同院病友过目。", HORIZONTAL_ALIGNMENT_LEFT, 980, 14, Color("#cbd5e1"))
	if not drafted_Summary_text.is_empty():
		draw_string(GameDB.font_bold, Vector2(28, 132), drafted_Summary_text, HORIZONTAL_ALIGNMENT_LEFT, 820, 14, Color("#5eead4"))

	_confirm_rect = Rect2((w - 280.0) * 0.5, h - 86.0, 280.0, 54.0)
	var chov := _hover_btn == "confirm"
	GameDB.draw_panel_pod(self, _confirm_rect, Color("#16a39e") if chov else GameDB.COL_TEAL_PRIMARY, Color("#99f6e4"), 12, 14, 0.35, 2)
	draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 34), "留下这张", HORIZONTAL_ALIGNMENT_CENTER, 280, 16, Color("#ffffff"))

func _draw_select_chrome(w: float, h: float) -> void:
	var need_r := 2 if dual_role_mode else 1
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	var shown_name := active_player_name
	if preview_result.has("player") and typeof(preview_result["player"]) == TYPE_DICTIONARY:
		shown_name = String(preview_result["player"].get("name", active_player_name))
	draw_string(GameDB.font_bold, Vector2(26, 40), "苏醒前夕  ·  %s" % shown_name, HORIZONTAL_ALIGNMENT_LEFT, 340, 20, Color("#f8fafc"))

	var t1 := Rect2(360, 13, 296, 38)
	var t2 := Rect2(668, 13, 336, 38)
	_step_tabs_rects["1"] = t1
	_step_tabs_rects["2"] = t2
	GameDB.draw_pill(self, t1, GameDB.COL_TEAL_PRIMARY if select_step == 1 else Color("#162836"), Color("#5eead4") if select_step == 1 else Color("#334c5e"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(t1.position.x, t1.position.y + 25), "① 身份 (%d/%d) 与特质 (%d/2)" % [selected_roles.size(), need_r, selected_talents.size()], HORIZONTAL_ALIGNMENT_CENTER, t1.size.x, 13, Color("#ffffff") if select_step == 1 else Color("#94a3b8"))

	GameDB.draw_pill(self, t2, GameDB.COL_TEAL_PRIMARY if select_step == 2 else Color("#162836"), Color("#5eead4") if select_step == 2 else Color("#334c5e"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(t2.position.x, t2.position.y + 25), "② 初始记忆 (已留 %d 张 · -%d 体力)" % [selected_cards.size(), selected_cards.size() * buy_cost], HORIZONTAL_ALIGNMENT_CENTER, t2.size.x, 13, Color("#ffffff") if select_step == 2 else Color("#94a3b8"))

	if select_step == 1:
		draw_string(GameDB.font_bold, Vector2(36, 114), "病患身份（选择 %d 名身份苏醒）" % need_r, HORIZONTAL_ALIGNMENT_LEFT, 760, 15, Color("#5eead4"))
		draw_string(GameDB.font_bold, Vector2(36, 488), "伴生特质（选择 2 项与生俱来的特质）", HORIZONTAL_ALIGNMENT_LEFT, 680, 15, Color("#a5b4fc"))
	else:
		draw_string(GameDB.font_bold, Vector2(36, 116), "脑海中的零碎记忆（每留下 1 张消耗 %d 点体力，未留下的暂归遗忘）" % buy_cost, HORIZONTAL_ALIGNMENT_LEFT, 1080, 15, Color("#5eead4"))

	var foot := Rect2(18, h - 78, w - 36, 62)
	GameDB.draw_panel_pod(self, foot, Color("#0b151d"), Color("#274254"), 12, 0, 0.0, 1)

	var start_sta := int(preview_result.get("starting_stamina", 40))
	var spent_sta := selected_cards.size() * buy_cost
	var rem_sta := int(preview_result.get("remaining_stamina", start_sta - spent_sta))
	var valid := bool(preview_result.get("valid", false))

	var formula_txt := "初始体力 %d   −   留下 %d 张记忆消耗 %d   ＝   苏醒时体力 %d" % [start_sta, selected_cards.size(), spent_sta, rem_sta]
	if not valid:
		formula_txt = String(preview_result.get("reason", "请先选定身份与 2 项伴生特质"))
	draw_string(GameDB.font_bold, Vector2(foot.position.x + 24, foot.position.y + 37), formula_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 420, 15, Color("#5eead4") if valid else Color("#fda4af"))

	_confirm_rect = Rect2(foot.end.x - 312, foot.position.y + 8, 296, 46)
	var chov := _hover_btn == "confirm"
	if select_step == 1:
		var step1_ok := selected_roles.size() == need_r and selected_talents.size() == 2
		GameDB.draw_panel_pod(self, _confirm_rect, (Color("#16a39e") if chov else GameDB.COL_TEAL_PRIMARY) if step1_ok else Color("#334155"), Color("#99f6e4") if step1_ok else Color("#475569"), 10, 0, 0.0, 1)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29), "下一步：唤醒初始记忆 ▸", HORIZONTAL_ALIGNMENT_CENTER, 296, 15, Color("#ffffff"))
	else:
		GameDB.draw_panel_pod(self, _confirm_rect, (Color("#16a39e") if chov else GameDB.COL_TEAL_PRIMARY) if valid else Color("#334155"), Color("#99f6e4") if valid else Color("#475569"), 10, 0, 0.0, 1)
		draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 29), "睁开双眼 · 开始第 1 天", HORIZONTAL_ALIGNMENT_CENTER, 296, 15, Color("#ffffff"))
