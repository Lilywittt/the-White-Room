class_name SetupDraftView
extends Control

## 开局轮抽与选配台（x: 388..1904, y: 78..1064）
## 左侧保留完整 PlayerMonitorHud 实时联动预览，支持一键透视底层医院地图与话事人版图

signal draft_card_picked(item_id: String)
signal loadout_changed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal loadout_confirmed(role_ids: Array, talent_ids: Array, keep_card_ids: Array)
signal peek_board_toggled(peeking: bool)

var phase: String = "setup_draft_hand_1"
var active_player_name: String = "51号病患"
var dual_role_mode: bool = false
var draft_pack: Array = [] # Array of Dicts (card/role/talent)
var draft_kind: String = "card" # "card" | "talent" | "role"
var drafted_Summary_text: String = ""

# setup_select 候选池
var role_pool: Array = []
var talent_pool: Array = []
var hand_pool: Array = []

var selected_roles: Array = []
var selected_talents: Array = []
var selected_cards: Array = []
var preview_result: Dictionary = {}
var peeking_board: bool = false

var _pick_selected_id: String = ""
var _item_rects: Dictionary = {}
var _confirm_rect: Rect2 = Rect2()
var _peek_rect: Rect2 = Rect2()
var _hover_id: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func show_draft_step(p_phase: String, p_name: String, kind: String, pack_items: Array, summary_str: String) -> void:
	visible = true
	peeking_board = false
	phase = p_phase
	active_player_name = p_name
	draft_kind = kind
	draft_pack = pack_items
	drafted_Summary_text = summary_str
	_pick_selected_id = String(pack_items[0]["id"]) if not pack_items.is_empty() else ""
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
	queue_redraw()

func update_preview_result(prev: Dictionary) -> void:
	preview_result = prev
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _peek_rect.has_point(mpos): h = "peek"
		elif _confirm_rect.has_point(mpos): h = "confirm"
		else:
			for k in _item_rects.keys():
				if _item_rects[k].has_point(mpos):
					h = "it:" + String(k)
					break
		if h != _hover_id:
			_hover_id = h
			if h.begins_with("it:"):
				Sfx.play_card_hover()
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _peek_rect.has_point(mpos):
			Sfx.play_button()
			peeking_board = not peeking_board
			peek_board_toggled.emit(peeking_board)
			queue_redraw()
			return
		if peeking_board:
			return

		if phase != "setup_select":
			for k in _item_rects.keys():
				if _item_rects[k].has_point(mpos):
					Sfx.play_card_hover()
					_pick_selected_id = String(k)
					queue_redraw()
					return
			if _confirm_rect.has_point(mpos) and not _pick_selected_id.is_empty():
				Sfx.play_card_draw()
				draft_card_picked.emit(_pick_selected_id)
				return
		else:
			for k in _item_rects.keys():
				if _item_rects[k].has_point(mpos):
					var parts := String(k).split(":")
					if parts.size() == 2:
						Sfx.play_card_hover()
						_toggle_pool_item(parts[0], parts[1])
					return
			if _confirm_rect.has_point(mpos):
				if bool(preview_result.get("valid", false)):
					Sfx.play_stamp()
					loadout_confirmed.emit(selected_roles.duplicate(), selected_talents.duplicate(), selected_cards.duplicate())
				else:
					Sfx.play_error()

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
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	_item_rects.clear()

	# 右上常驻「透视桌面地图」按钮
	_peek_rect = Rect2(w - 220, 8, 208, 40)
	if peeking_board:
		draw_rect(_peek_rect, GameDB.COL_TEAL_PRIMARY, true)
		draw_rect(_peek_rect, Color("#99f6e4"), false, 1.8)
		draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x + 22, _peek_rect.position.y + 26), "返回开局选配夹板", HORIZONTAL_ALIGNMENT_LEFT, 180, 14, Color("#ffffff"))
		return

	draw_rect(Rect2(0, 0, w, h), Color(0.95, 0.97, 0.98, 0.96), true)
	draw_rect(Rect2(0, 0, w, h), Color("#2b4252"), false, 1.8)
	draw_rect(Rect2(0, 0, w, 56), GameDB.COL_SLATE_DARK, true)
	draw_line(Vector2(0, 56), Vector2(w, 56), Color("#2bb7b0"), 2.0)

	draw_rect(_peek_rect, Color("#1c3444") if _hover_id != "peek" else GameDB.COL_TEAL_PRIMARY, true)
	draw_rect(_peek_rect, Color("#46d6c9"), false, 1.2)
	draw_string(GameDB.font_bold, Vector2(_peek_rect.position.x + 16, _peek_rect.position.y + 26), "透视本局医院地图与奖项", HORIZONTAL_ALIGNMENT_LEFT, 186, 13, Color("#f8fafc"))

	if phase != "setup_select":
		_draw_draft_step(w, h)
	else:
		_draw_final_select(w, h)

func _draw_draft_step(w: float, h: float) -> void:
	var step_title := "开局手牌轮抽（第 1 轮）"
	match phase:
		"setup_draft_hand_2": step_title = "开局手牌轮抽（第 2 轮）"
		"setup_draft_talent": step_title = "开局天赋轮抽"
		"setup_draft_role": step_title = "开局角色轮抽"

	draw_string(GameDB.font_bold, Vector2(22, 36), "%s  ·  当前选牌：%s" % [step_title, active_player_name], HORIZONTAL_ALIGNMENT_LEFT, 720, 18, Color("#f8fafc"))
	draw_string(GameDB.font_sans, Vector2(24, 84), "请从当前传阅包中扣留 1 张，其余传给下家。左侧个人面板可随时对照属性体系。", HORIZONTAL_ALIGNMENT_LEFT, 900, 14, GameDB.COL_TEXT)
	if not drafted_Summary_text.is_empty():
		draw_string(GameDB.font_bold, Vector2(24, 110), "已扣留池：" + drafted_Summary_text, HORIZONTAL_ALIGNMENT_LEFT, w - 48, 13, GameDB.COL_TEAL_PRIMARY)

	var n := draft_pack.size()
	var cw := 236.0
	var ch := 340.0
	var gap := 20.0
	var total_w := float(n) * cw + float(maxi(0, n - 1)) * gap
	var sx := maxf(24.0, (w - total_w) * 0.5)
	var sy := 150.0

	for i in range(n):
		var item: Dictionary = draft_pack[i]
		var iid := String(item["id"])
		var r := Rect2(sx + float(i) * (cw + gap), sy, cw, ch)
		_item_rects[iid] = r
		var sel := _pick_selected_id == iid
		var hov := _hover_id == ("it:" + iid)
		if sel or hov:
			r.position.y -= 10.0
		_draw_dossier_card(r, draft_kind, item, sel, hov)

	_confirm_rect = Rect2((w - 300.0) * 0.5, h - 86.0, 300.0, 52.0)
	var chov := _hover_id == "confirm"
	draw_rect(_confirm_rect, Color("#159e9a") if chov else GameDB.COL_TEAL_PRIMARY, true)
	draw_rect(_confirm_rect, Color("#99f6e4"), false, 1.8)
	draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 33), "扣留选中项并继续传阅", HORIZONTAL_ALIGNMENT_CENTER, 300, 16, Color("#ffffff"))

func _draw_final_select(w: float, h: float) -> void:
	var need_r := 2 if dual_role_mode else 1
	var buy_cost := int(GameDB.balance.get("cardBuyCost", 3))
	draw_string(GameDB.font_bold, Vector2(22, 36), "开局最终选配（%s） · 选 %d 名角色 + 2 张免费天赋 + 按需花体力买留起手牌（每张 %d 体力）" % [active_player_name, need_r, buy_cost], HORIZONTAL_ALIGNMENT_LEFT, w - 260, 16, Color("#f8fafc"))

	var y := 68.0
	# 1. 角色候选排
	draw_string(GameDB.font_bold, Vector2(22, y + 16), "1. 选择角色（已选 %d / %d）" % [selected_roles.size(), need_r], HORIZONTAL_ALIGNMENT_LEFT, 320, 14, GameDB.COL_INK)
	y += 24.0
	var rc_w := (w - 44.0 - 12.0 * float(maxi(0, role_pool.size() - 1))) / float(maxi(1, role_pool.size()))
	rc_w = minf(rc_w, 290.0)
	for i in range(role_pool.size()):
		var ritem: Dictionary = role_pool[i]
		var rid := String(ritem["id"])
		var rrect := Rect2(22.0 + float(i) * (rc_w + 12.0), y, rc_w, 152)
		var key := "role:" + rid
		_item_rects[key] = rrect
		_draw_dossier_card(rrect, "role", ritem, selected_roles.has(rid), _hover_id == ("it:" + key))
	y += 164.0

	# 2. 天赋候选排
	draw_string(GameDB.font_bold, Vector2(22, y + 16), "2. 选择免费起始天赋（已选 %d / 2）" % selected_talents.size(), HORIZONTAL_ALIGNMENT_LEFT, 360, 14, GameDB.COL_INK)
	y += 24.0
	var tc_w := minf((w - 44.0 - 12.0 * float(maxi(0, talent_pool.size() - 1))) / float(maxi(1, talent_pool.size())), 290.0)
	for i in range(talent_pool.size()):
		var titem: Dictionary = talent_pool[i]
		var tid := String(titem["id"])
		var trect := Rect2(22.0 + float(i) * (tc_w + 12.0), y, tc_w, 126)
		var key2 := "talent:" + tid
		_item_rects[key2] = trect
		_draw_dossier_card(trect, "talent", titem, selected_talents.has(tid), _hover_id == ("it:" + key2))
	y += 138.0

	# 3. 10 张候选起手牌（5 × 2 紧凑排列）
	draw_string(GameDB.font_bold, Vector2(22, y + 16), "3. 勾选买留起手项目牌（已选 %d 张，共耗 %d 体力，未买卡牌进入弃牌堆）" % [selected_cards.size(), selected_cards.size() * buy_cost], HORIZONTAL_ALIGNMENT_LEFT, 680, 14, GameDB.COL_INK)
	y += 24.0
	var cols := 5
	var cc_w := (w - 44.0 - 12.0 * 4.0) / 5.0
	var cc_h := 204.0
	for i in range(hand_pool.size()):
		var citem: Dictionary = hand_pool[i]
		var cid := String(citem["id"])
		var cx := 22.0 + float(i % cols) * (cc_w + 12.0)
		var cy := y + float(i / cols) * (cc_h + 10.0)
		var crect := Rect2(cx, cy, cc_w, cc_h)
		var key3 := "card:" + cid
		_item_rects[key3] = crect
		_draw_dossier_card(crect, "card", citem, selected_cards.has(cid), _hover_id == ("it:" + key3))

	# 底部预算实时核算与总确认按钮
	var footer_y := h - 62.0
	draw_rect(Rect2(0, footer_y - 8, w, 70), Color("#e6eef4"), true)
	draw_line(Vector2(0, footer_y - 8), Vector2(w, footer_y - 8), Color("#b5c7d6"), 1.2)

	var valid := bool(preview_result.get("valid", false))
	var rem_sta := int(preview_result.get("remaining_stamina", 0))
	var reason := String(preview_result.get("reason", ""))
	var info_txt := "选配完成 · 买牌后剩余起始体力：%d（左侧监护仪已同步最终属性与标志）" % rem_sta if valid else ("待调整：" + reason)
	draw_string(GameDB.font_bold, Vector2(24, footer_y + 28), info_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 340, 15, GameDB.COL_TEAL_PRIMARY if valid else Color("#be344b"))

	_confirm_rect = Rect2(w - 296, footer_y + 2, 272, 46)
	var chov := _hover_id == "confirm" and valid
	draw_rect(_confirm_rect, (Color("#159e9a") if chov else GameDB.COL_TEAL_PRIMARY) if valid else Color("#94a3b8"), true)
	draw_string(GameDB.font_bold, Vector2(_confirm_rect.position.x, _confirm_rect.position.y + 30), "确认选配并进入第 1 天", HORIZONTAL_ALIGNMENT_CENTER, 272, 16, Color("#ffffff"))

func _draw_dossier_card(r: Rect2, kind: String, d: Dictionary, sel: bool, hov: bool) -> void:
	draw_rect(Rect2(r.position.x + 2, r.position.y + 3, r.size.x, r.size.y), Color(0.04, 0.08, 0.12, 0.14), true)
	draw_rect(r, Color("#e9f8f6") if sel else (Color("#f4f9fb") if hov else Color("#ffffff")), true)
	var head_col := GameDB.COL_SLATE_MID
	if kind == "card":
		match String(d.get("type", "green")):
			"green": head_col = GameDB.COL_GREEN_CARD
			"blue": head_col = GameDB.COL_BLUE_CARD
			"red": head_col = GameDB.COL_RED_CARD
	elif kind == "role":
		head_col = Color("#0e6b6c")
	else:
		head_col = Color("#4338ca")

	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 32), head_col, true)
	draw_rect(r, Color("#0d9488") if sel else (Color("#38bdf8") if hov else Color("#cbd5e1")), false, 2.4 if sel else 1.2)

	var x_title := r.position.x + 10.0
	if kind == "card":
		var pl := GameDB.get_icon("plate_stamina_gold")
		if pl != null:
			draw_texture_rect(pl, Rect2(r.position.x + 5, r.position.y + 3, 26, 26), false)
		var cs := str(int(d.get("cost", 0)))
		var csw := GameDB.font_num.get_string_size(cs, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
		draw_string(GameDB.font_num, Vector2(r.position.x + 18.0 - csw * 0.5, r.position.y + 21), cs, HORIZONTAL_ALIGNMENT_LEFT, 24, 13, GameDB.COL_INK)
		x_title = r.position.x + 35.0

	var prefix := "✓ " if sel else ""
	draw_string(GameDB.font_bold, Vector2(x_title, r.position.y + 22), prefix + String(d.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - (x_title - r.position.x) - 56.0, 13, Color("#ffffff"))

	var tags: Array = d.get("tags", [])
	var tx := r.end.x - 6.0
	for tv in tags:
		tx -= 20.0
		var tic := GameDB.get_tag_icon(String(tv))
		if tic != null:
			draw_texture_rect(tic, Rect2(tx, r.position.y + 6, 20, 20), false)
		tx -= 2.0

	var ui_t: Dictionary = d.get("uiText", {})
	var lines: Array[String] = []
	if kind == "role":
		var s_parts: Array[String] = ["体力 %d" % int(d.get("startingStamina", 0)), "理智 %d" % int(d.get("startingSanity", 0))]
		var s_attrs: Dictionary = d.get("startingAttributes", {})
		for ak in s_attrs.keys():
			var av := int(s_attrs[ak])
			if av != 0:
				s_parts.append("%s %s%d" % [GameDB.attr_label(String(ak)), "+" if av > 0 else "", av])
		var s_res: Dictionary = d.get("startingResources", {})
		for rk in s_res.keys():
			var rv := int(s_res[rk])
			if rv != 0:
				s_parts.append("%s +%d" % [GameDB.res_label(String(rk)), rv])
		lines.append(" · ".join(s_parts))
		if not String(ui_t.get("passiveText", "")).is_empty():
			lines.append("常驻：" + String(ui_t["passiveText"]).trim_prefix("被动："))
		if not String(ui_t.get("actionText", "")).is_empty():
			lines.append("每日技能：" + String(ui_t["actionText"]))
	elif kind == "talent":
		lines.append(String(ui_t.get("effectText", "")))
	else:
		if not String(ui_t.get("reqText", "")).is_empty():
			lines.append("条件：" + String(ui_t["reqText"]))
		if not String(ui_t.get("immediateText", "")).is_empty():
			lines.append(String(ui_t["immediateText"]))
		if not String(ui_t.get("blueActionText", "")).is_empty():
			lines.append("行动：" + String(ui_t["blueActionText"]))
		if not String(ui_t.get("passiveText", "")).is_empty():
			lines.append("常驻：" + String(ui_t["passiveText"]).trim_prefix("被动："))
		if not String(ui_t.get("vpText", "")).is_empty():
			lines.append("终局分：" + String(ui_t["vpText"]))

	var tp := TextParagraph.new()
	tp.width = r.size.x - 18.0
	tp.max_lines_visible = 7
	tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tp.add_string("\n".join(lines), GameDB.font_sans, 12)
	tp.draw(get_canvas_item(), Vector2(r.position.x + 9, r.position.y + 40), GameDB.COL_TEXT)
