class_name RightTacticalRail
extends Control

## 右侧病房日常行动与记忆牌叠面板（344 × 724）
## 1. 去墨绿纯石墨头栏与暖骨瓷底衬
## 2. 标准行动支持寻源联动双环柔和脉冲描边
## 3. 底部【舍弃】实时响应在场废纸篓（+1 / +2 体力动态显示与暖金微光）

signal standard_action_clicked(action_key: String)
signal open_milestones_drawer()
signal open_discard_viewer()
signal pass_turn_clicked()

var milestones_summary: Array = []
var awards_summary: Array = []
var std_actions: Array = []
var deck_count: int = 0
var discard_count: int = 0
var event_count: int = 0
var discard_stamina_gain: int = 1
var can_pass: bool = true
var actions_taken_in_turn: int = 0
var unused_opp_count: int = 0
var madness_active: bool = false
var shred_hovered: bool = false
var batch_discard_active: bool = false
var _local_player_id: String = "p1"
var _is_two_player: bool = false
var _highlighted_actions: Dictionary = {}

var _std_rects: Dictionary = {}
var _shred_rect: Rect2 = Rect2()
var _deck_rect: Rect2 = Rect2()
var _discard_rect: Rect2 = Rect2()
var _pass_rect: Rect2 = Rect2()
var _ms_plaque_rect: Rect2 = Rect2()
var _hover_key: String = ""
var _hover_pos: Vector2 = Vector2.ZERO
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(344, 724)

static func _normalize_action_key(raw_key: String) -> String:
	var k := raw_key.strip_edges()
	match k:
		"cooperate", "cooperate_exp": return "cooperate_exp"
		"scout", "scout_route": return "scout_route"
		"cute", "act_cute": return "act_cute"
		"discard", "discard_card", "discard_cards": return "discard_card"
	return k

func _resolve_discard_stamina_gain(data: Dictionary) -> int:
	var sa_cfg: Dictionary = GameDB.balance.get("standardActions", {})
	var base_gain := maxi(1, int(sa_cfg.get("discardCardStaminaGain", GameDB.balance.get("discardCardStaminaGain", 1))))

	for item in std_actions:
		if typeof(item) == TYPE_DICTIONARY:
			var d: Dictionary = item
			var ak := _normalize_action_key(String(d.get("key", d.get("action_key", ""))))
			if ak == "discard_card":
				var g := int(d.get("staminaGain", d.get("stamina_gain", d.get("gain_per_card", 0))))
				if g > 0:
					return g

	if data.has("std_status") and typeof(data["std_status"]) == TYPE_DICTIONARY:
		var st_dict: Dictionary = data["std_status"]
		var dc_raw: Variant = st_dict.get("discard_cards", st_dict.get("discard_card", null))
		if typeof(dc_raw) == TYPE_DICTIONARY:
			var dc: Dictionary = dc_raw
			var g2 := int(dc.get("staminaGain", dc.get("stamina_gain", dc.get("gain_per_card", 0))))
			if g2 > 0:
				return g2

	var direct_g := int(data.get("discard_stamina_gain", data.get("stamina_per_card", 0)))
	if direct_g > 0:
		return direct_g

	var bonus := int(data.get("discardStaminaBonus", data.get("discard_stamina_bonus", 0)))
	if bonus > 0:
		return base_gain + bonus

	return base_gain

func sync_rail(data: Dictionary) -> void:
	milestones_summary = data.get("milestones", [])
	awards_summary = data.get("awards", [])
	std_actions = data.get("std_actions", [])
	deck_count = int(data.get("deck_count", 0))
	discard_count = int(data.get("discard_count", 0))
	event_count = int(data.get("event_count", 0))
	can_pass = bool(data.get("can_pass", true))
	actions_taken_in_turn = int(data.get("actions_taken_in_turn", 0))
	unused_opp_count = int(data.get("unused_opp", 0))
	madness_active = bool(data.get("madness", false))
	batch_discard_active = bool(data.get("batch_discard_active", false))
	discard_stamina_gain = _resolve_discard_stamina_gain(data)
	if data.has("local_player_id"):
		_local_player_id = String(data["local_player_id"])
	if data.has("two_player"):
		_is_two_player = bool(data["two_player"])
	if data.has("highlighted_actions") and typeof(data["highlighted_actions"]) == TYPE_ARRAY:
		set_highlighted_actions(data["highlighted_actions"])
	queue_redraw()

func set_highlighted_actions(action_ids: Array) -> void:
	var next_map: Dictionary = {}
	for raw_id in action_ids:
		var norm := _normalize_action_key(String(raw_id))
		if not norm.is_empty():
			next_map[norm] = true
	if _highlighted_actions.size() == next_map.size():
		var same := true
		for k in next_map.keys():
			if not _highlighted_actions.has(k):
				same = false
				break
		if same:
			return
	_highlighted_actions = next_map
	queue_redraw()

func set_perspective(local_pid: String = "p1", two_player: bool = false) -> void:
	var norm := local_pid if local_pid != "" else "p1"
	if _local_player_id == norm and _is_two_player == two_player:
		return
	_local_player_id = norm
	_is_two_player = two_player
	queue_redraw()

func _is_self_owner(owner_key: String) -> bool:
	var low := owner_key.strip_edges().to_lower()
	if low == "":
		return true
	if low == _local_player_id.to_lower():
		return true
	if _local_player_id.to_lower() == "p1" and (low == "1" or low == "teal" or low == "blue"):
		return true
	if _local_player_id.to_lower() == "p2" and (low == "2" or low == "amber" or low == "pink" or low == "orange"):
		return true
	return false

func _draw_owner_pip(center: Vector2, owner_key: String) -> void:
	if owner_key.is_empty():
		draw_arc(center, 4.4, 0.0, TAU, 16, Color("#94A3B8"), 1.3, true)
		return
	if _is_self_owner(owner_key):
		draw_circle(center, 5.4, Color("#FFFFFF"))
		draw_circle(center, 4.2, Color("#2563EB"))
	else:
		var r_out := 5.8
		var r_in := 4.4
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -r_out),
			center + Vector2(r_out, 0),
			center + Vector2(0, r_out),
			center + Vector2(-r_out, 0)
		]), Color("#FFFFFF"))
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -r_in),
			center + Vector2(r_in, 0),
			center + Vector2(0, r_in),
			center + Vector2(-r_in, 0)
		]), Color("#EA580C"))

func set_shred_hovered(flag: bool) -> void:
	if shred_hovered != flag:
		shred_hovered = flag
		queue_redraw()

func get_deck_global_pos() -> Vector2:
	return global_position + _deck_rect.get_center()

func get_discard_global_pos() -> Vector2:
	return global_position + _discard_rect.get_center()

func get_shred_global_rect() -> Rect2:
	return Rect2(global_position + _shred_rect.position, _shred_rect.size)

func _process(delta: float) -> void:
	_pulse_t += delta
	if (
		madness_active
		or shred_hovered
		or batch_discard_active
		or actions_taken_in_turn >= 1
		or discard_stamina_gain >= 2
		or not _highlighted_actions.is_empty()
	):
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		_hover_pos = mpos
		var hk := ""
		if _ms_plaque_rect.has_point(mpos):
			hk = "ms_plaque"
		elif _pass_rect.has_point(mpos):
			hk = "pass"
		elif _discard_rect.has_point(mpos):
			hk = "discard_view"
		elif _shred_rect.has_point(mpos):
			hk = "shred"
		else:
			for ak in _std_rects.keys():
				if (_std_rects[ak] as Rect2).has_point(mpos):
					hk = "std:" + String(ak)
					break
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hk.is_empty() else Control.CURSOR_ARROW
		if hk != _hover_key:
			_hover_key = hk
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _ms_plaque_rect.has_point(mpos):
			Sfx.play_button()
			open_milestones_drawer.emit()
			return
		if _discard_rect.has_point(mpos):
			Sfx.play_button()
			open_discard_viewer.emit()
			return
		if _shred_rect.has_point(mpos):
			Sfx.play_button()
			standard_action_clicked.emit("discard_card")
			return
		if _pass_rect.has_point(mpos):
			if can_pass:
				Sfx.play_button()
				pass_turn_clicked.emit()
			else:
				Sfx.play_error()
			return
		for item in std_actions:
			var ak := String(item.get("key", ""))
			if _std_rects.has(ak) and (_std_rects[ak] as Rect2).has_point(mpos):
				if bool(item.get("ok", false)):
					Sfx.play_button()
					standard_action_clicked.emit(ak)
				else:
					Sfx.play_error()
				return

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_key = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()

func _std_gain_badge(ak: String) -> Dictionary:
	match _normalize_action_key(ak):
		"act_cute":
			return {"icon": "opp", "text": "自由+1", "col": Color("#4F46E5"), "hi_col": Color("#6366F1")}
		"meditate":
			var med_gain := int((GameDB.balance.get("standardActions", {}) as Dictionary).get("meditateSanityGain", 15))
			return {"icon": "sanity", "text": "+%d" % med_gain, "col": Color("#0D9488"), "hi_col": Color("#14B8A6")}
		"cooperate_exp":
			return {"icon": "authority", "text": "+1", "col": Color("#2563EB"), "hi_col": Color("#3B82F6")}
		"scout_route":
			return {"icon": "route", "text": "+1", "col": Color("#059669"), "hi_col": Color("#10B981")}
		"sabotage":
			return {"icon": "chaos", "text": "+1", "col": Color("#E11D48"), "hi_col": Color("#F43F5E")}
	return {"icon": "stamina", "text": "+1", "col": GameDB.COL_TEAL_PRIMARY, "hi_col": Color("#F59E0B")}

func _draw_dual_ring_highlight(rect: Rect2, col: Color, radius: int, breath: float) -> void:
	var outer_r := Rect2(rect.position - Vector2(4.0, 4.0), rect.size + Vector2(8.0, 8.0))
	GameDB.draw_pill(self, outer_r, Color(col.r, col.g, col.b, 0.08 + 0.10 * breath), Color(col.r, col.g, col.b, lerpf(0.28, 0.62, breath)), 1, radius + 4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(col.r, col.g, col.b, lerpf(0.74, 1.0, breath))
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	draw_style_box(sb, rect)

func _draw() -> void:
	var w := size.x
	var h := size.y
	_std_rects.clear()
	var breath := 0.5 + 0.5 * sin(_pulse_t * 4.5)

	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, Color("#C4CDD8"), 16, 14, 0.22, 1)

	# 顶部纯石墨金属头栏
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = GameDB.COL_SLATE_DARK
	head_sb.corner_radius_top_left = 16
	head_sb.corner_radius_top_right = 16
	head_sb.border_width_bottom = 2
	head_sb.border_color = Color("#3B82B6")
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(0, 0, w, 52))

	draw_string(GameDB.font_bold, Vector2(18, 34), "标准行动", HORIZONTAL_ALIGNMENT_LEFT, 196, 19, Color("#F8FAFC"))
	if madness_active:
		draw_string(GameDB.font_bold, Vector2(w - 138, 34), "疯狂状态", HORIZONTAL_ALIGNMENT_RIGHT, 120, 16, Color("#FB7185"))

	var y := 64.0

	# 1. 里程碑与奖项入口卡
	_ms_plaque_rect = Rect2(12, y, w - 24, 60)
	var ms_hov := _hover_key == "ms_plaque"
	var claimed_cnt := 0
	var ready_cnt := 0
	var ms_owners: Array[String] = []
	for m in milestones_summary:
		var cb := String(m.get("claimed_by", ""))
		if not cb.is_empty():
			claimed_cnt += 1
			ms_owners.append(cb)
		elif bool(m.get("can_claim", false)):
			ready_cnt += 1
	var funded_cnt := 0
	var aw_owners: Array[String] = []
	for a in awards_summary:
		var fb := String(a.get("funded_by", ""))
		if not fb.is_empty():
			funded_cnt += 1
			aw_owners.append(fb)

	var ms_bg := Color("#EFF6FC") if ms_hov else Color("#FFFFFF")
	var ms_bd := Color("#10B981") if ready_cnt > 0 else (Color("#286684") if ms_hov else Color("#CBD5E1"))
	GameDB.draw_pill(self, _ms_plaque_rect, ms_bg, ms_bd, 2 if (ms_hov or ready_cnt > 0) else 1, 12)

	var tree_ic := GameDB.get_icon("tree_emblem")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(22, y + 16, 28, 28), false)
	draw_string(GameDB.font_bold, Vector2(56, y + 28), "里程碑 %d/3  ·  奖项 %d/3" % [claimed_cnt, funded_cnt], HORIZONTAL_ALIGNMENT_LEFT, 206, 15, GameDB.COL_INK)
	for mi in range(3):
		var m_own := ms_owners[mi] if mi < ms_owners.size() else ""
		_draw_owner_pip(Vector2(62.0 + float(mi) * 15.0, y + 45.0), m_own)
	draw_line(Vector2(113.0, y + 39.0), Vector2(113.0, y + 51.0), Color("#CBD5E1"), 1.0)
	for ai in range(3):
		var a_own := aw_owners[ai] if ai < aw_owners.size() else ""
		_draw_owner_pip(Vector2(126.0 + float(ai) * 15.0, y + 45.0), a_own)
	if ready_cnt > 0:
		var r_pill := Rect2(w - 86, y + 15, 64, 30)
		GameDB.draw_pill(self, r_pill, Color("#059669"), Color(0, 0, 0, 0), 0, 15)
		draw_string(GameDB.font_bold, Vector2(r_pill.position.x, r_pill.position.y + 21), "可宣告", HORIZONTAL_ALIGNMENT_CENTER, 64, 13, Color("#FFFFFF"))
	else:
		draw_string(GameDB.font_bold, Vector2(w - 46, y + 37), "▸", HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color("#286684"))

	y += 74.0

	# 2. 五项日常行动大按钮
	var std_h := 62.0
	var hovered_std_item: Dictionary = {}
	for item in std_actions:
		var ak := String(item.get("key", ""))
		var norm_ak := _normalize_action_key(ak)
		if norm_ak == "discard_card":
			continue
		var srect := Rect2(12, y, w - 24, std_h - 8.0)
		_std_rects[ak] = srect
		var ok := bool(item.get("ok", false))
		var is_h := _hover_key == ("std:" + ak)
		if is_h:
			hovered_std_item = item
		var hov := is_h and ok
		var cost_v := int(item.get("cost", 10))
		var base_cost_v := int(item.get("base_cost", cost_v))
		var disc := cost_v < base_cost_v
		var gain := _std_gain_badge(norm_ak)
		var gcol: Color = gain["col"]
		var hi_col: Color = gain["hi_col"]
		var is_filter_hi := _highlighted_actions.has(norm_ak)

		var bg := Color("#FFFFFF")
		if is_filter_hi:
			bg = hi_col.lerp(Color("#FFFFFF"), 0.90 if ok else 0.93)
		elif not ok:
			bg = Color("#EAEEF3")
		elif hov:
			bg = Color("#EEF6FB")
		elif madness_active and norm_ak == "meditate":
			bg = Color("#ECFDF5")

		var bc := hi_col if is_filter_hi else (Color("#286684") if (hov or (madness_active and norm_ak == "meditate" and ok)) else (Color("#C4CDD8") if ok else Color("#DCE3EC")))
		GameDB.draw_pill(self, srect, bg, bc, 2 if (hov or is_filter_hi) else 1, 12)
		if is_filter_hi:
			_draw_dual_ring_highlight(srect, hi_col, 12, breath)

		var plate := GameDB.get_icon("plate_stamina_mint" if disc else ("plate_stamina_gold" if ok else "plate_stamina_muted"))
		if plate != null:
			draw_texture_rect(plate, Rect2(srect.position.x + 10, srect.position.y + 9, 36, 36), false)
		draw_string(GameDB.font_num, Vector2(srect.position.x + 10, srect.position.y + 34), str(cost_v), HORIZONTAL_ALIGNMENT_CENTER, 36, 17, Color("#064E3B") if disc else GameDB.COL_INK)

		draw_string(GameDB.font_bold, Vector2(srect.position.x + 56, srect.position.y + 34), String(item.get("name", ak)), HORIZONTAL_ALIGNMENT_LEFT, 132, 18, GameDB.COL_INK if ok else GameDB.COL_MUTED)

		var gpill := Rect2(srect.end.x - 104, srect.position.y + 10, 92, 34)
		GameDB.draw_pill(self, gpill, Color(gcol.r, gcol.g, gcol.b, 0.12 if ok else 0.05), Color(gcol.r, gcol.g, gcol.b, 0.45 if ok else 0.15), 1, 17)
		var gic := GameDB.get_res_icon(String(gain["icon"]))
		if gic != null:
			draw_texture_rect(gic, Rect2(gpill.position.x + 8, gpill.position.y + 5, 24, 24), false, Color(1, 1, 1, 1.0 if ok else 0.35))
		draw_string(GameDB.font_bold, Vector2(gpill.position.x + 34, gpill.position.y + 23), String(gain["text"]), HORIZONTAL_ALIGNMENT_CENTER, 52, 15, gcol if ok else GameDB.COL_MUTED)

		y += std_h

	y += 10.0

	# 3. 抽牌堆 · 弃牌堆 · 舍弃（实时反映废纸篓 +2 体力与暖金微光）
	var stack_h := 132.0
	var col_w := (w - 36.0) / 3.0
	_deck_rect = Rect2(12, y, col_w, stack_h)
	_discard_rect = Rect2(18 + col_w, y, col_w, stack_h)
	_shred_rect = Rect2(24 + col_w * 2.0, y, col_w, stack_h)

	for layer in range(3, -1, -1):
		var off := Vector2(-layer * 1.8, -layer * 2.0)
		var r := Rect2(_deck_rect.position + Vector2(8, 8) + off, Vector2(col_w - 16, stack_h - 14))
		GameDB.draw_pill(self, r, Color("#171B24") if layer == 0 else Color("#272F3F"), Color("#4E5D73"), 1, 10)
	var tree_back := GameDB.get_icon("tree_emblem")
	if tree_back != null:
		draw_texture_rect(tree_back, Rect2(_deck_rect.get_center().x - 15, _deck_rect.position.y + 20, 30, 30), false, Color(1, 1, 1, 0.82))
	draw_string(GameDB.font_bold, Vector2(_deck_rect.position.x, _deck_rect.end.y - 40), "抽牌堆", HORIZONTAL_ALIGNMENT_CENTER, col_w, 15, Color("#CBD5E1"))
	draw_string(GameDB.font_num, Vector2(_deck_rect.position.x, _deck_rect.end.y - 16), str(deck_count), HORIZONTAL_ALIGNMENT_CENTER, col_w, 20, Color("#93C5FD"))

	var disc_hov := _hover_key == "discard_view"
	var d_box := Rect2(_discard_rect.position + Vector2(4, 6), Vector2(col_w - 8, stack_h - 12))
	GameDB.draw_pill(self, d_box, Color("#EEF4FA") if disc_hov else Color("#FFFFFF"), Color("#286684") if disc_hov else Color("#C4CDD8"), 2 if disc_hov else 1, 10)
	var disc_ic := GameDB.get_res_icon("discard")
	if disc_ic != null:
		draw_texture_rect(disc_ic, Rect2(_discard_rect.get_center().x - 15, _discard_rect.position.y + 18, 30, 30), false)
	draw_string(GameDB.font_bold, Vector2(_discard_rect.position.x, _discard_rect.end.y - 40), "弃牌堆", HORIZONTAL_ALIGNMENT_CENTER, col_w, 15, GameDB.COL_INK)
	draw_string(GameDB.font_num, Vector2(_discard_rect.position.x, _discard_rect.end.y - 16), str(discard_count), HORIZONTAL_ALIGNMENT_CENTER, col_w, 20, Color("#286684"))

	var sh_active := shred_hovered or batch_discard_active or _hover_key == "shred"
	var sh_boosted := discard_stamina_gain >= 2
	var sh_filter_hi := _highlighted_actions.has("discard_card")
	var s_box := Rect2(_shred_rect.position + Vector2(4, 6), Vector2(col_w - 8, stack_h - 12))
	if sh_boosted and not sh_filter_hi:
		GameDB.draw_pill(self, Rect2(s_box.position - Vector2(3.0, 3.0), s_box.size + Vector2(6.0, 6.0)), Color("#F59E0B", lerpf(0.14, 0.28, breath)), Color(0, 0, 0, 0), 0, 13)
	var s_bg := Color("#FEF3C7") if sh_active else (Color("#FFFBEB") if sh_boosted else Color("#FBF8F1"))
	var s_bd := Color("#D97706") if sh_active else (Color("#F59E0B") if sh_boosted else Color("#D6CBB8"))
	GameDB.draw_pill(self, s_box, s_bg, s_bd, 2 if (sh_active or sh_boosted or sh_filter_hi) else 1, 10)
	if sh_filter_hi:
		_draw_dual_ring_highlight(s_box, Color("#F59E0B"), 10, breath)

	var sta_ic := GameDB.get_res_icon("stamina")
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(_shred_rect.get_center().x - 15, _shred_rect.position.y + 16, 30, 30), false)
	draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x, _shred_rect.end.y - 44), "选牌中" if batch_discard_active else "舍弃", HORIZONTAL_ALIGNMENT_CENTER, col_w, 15, Color("#92400E") if (sh_active or sh_boosted) else GameDB.COL_INK)

	var card_ic_sh := GameDB.get_res_icon("card")
	var eq_y := _shred_rect.end.y - 31.0
	var card_chip := Rect2(_shred_rect.position.x + 8.0, eq_y - 2.0, 22.0, 20.0)
	GameDB.draw_pill(self, card_chip, Color("#EEF2F7"), Color("#94A3B8"), 1, 6)
	if card_ic_sh != null:
		draw_texture_rect(card_ic_sh, Rect2(card_chip.position.x + 3.0, card_chip.position.y + 2.0, 16.0, 16.0), false)
	draw_string(GameDB.font_bold, Vector2(card_chip.end.x + 2.0, eq_y + 13.0), "➔", HORIZONTAL_ALIGNMENT_CENTER, 14.0, 12, Color("#92400E"))
	var sta_chip_x := card_chip.end.x + 17.0
	var sta_chip_w := maxf(40.0, _shred_rect.end.x - 8.0 - sta_chip_x)
	var sta_chip := Rect2(sta_chip_x, eq_y - 2.0, sta_chip_w, 20.0)
	GameDB.draw_pill(
		self,
		sta_chip,
		Color("#78350F") if sh_boosted else Color("#FEF3C7"),
		Color("#FBBF24") if sh_boosted else Color("#F59E0B", 0.72),
		1,
		6
	)
	if sta_ic != null:
		draw_texture_rect(sta_ic, Rect2(sta_chip.position.x + 3.0, sta_chip.position.y + 2.0, 16.0, 16.0), false)
	draw_string(
		GameDB.font_num,
		Vector2(sta_chip.position.x + 19.0, eq_y + 13.5),
		"+%d" % discard_stamina_gain,
		HORIZONTAL_ALIGNMENT_CENTER,
		sta_chip.size.x - 20.0,
		13,
		Color("#FEF08A") if sh_boosted else Color("#B45309")
	)

	# 4. 底部结束今日行动开关
	_pass_rect = Rect2(12, h - 84, w - 24, 70)
	var p_hov := _hover_key == "pass" and can_pass
	var pulse_ready := 0.5 + 0.5 * sin(_pulse_t * 4.2) if actions_taken_in_turn >= 1 else 0.0
	var pass_bg := Color("#286684") if p_hov else Color("#181D27")
	if not can_pass:
		pass_bg = Color("#DCE3EC")
	var pass_bd := Color("#93C5FD") if (p_hov or pulse_ready > 0.5) else (Color("#4B6482") if can_pass else Color("#CBD5E1"))
	GameDB.draw_panel_pod(self, _pass_rect, pass_bg, pass_bd, 14, 10 if can_pass else 0, 0.28, 2 if p_hov else 1)

	var main_pass_title := "结束今日行动"
	if unused_opp_count > 0 and can_pass:
		draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x + 20, _pass_rect.position.y + 43), main_pass_title, HORIZONTAL_ALIGNMENT_LEFT, 178, 20, Color("#FFFFFF"))
		var san_pill := Rect2(_pass_rect.end.x - 114, _pass_rect.position.y + 18, 96, 34)
		GameDB.draw_pill(self, san_pill, Color("#14B8A6", 0.22), Color("#5EEAD4"), 1, 17)
		draw_string(GameDB.font_bold, Vector2(san_pill.position.x, san_pill.position.y + 23), "+%d 理智" % unused_opp_count, HORIZONTAL_ALIGNMENT_CENTER, 96, 16, Color("#99F6E4"))
	else:
		draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x, _pass_rect.position.y + 43), main_pass_title, HORIZONTAL_ALIGNMENT_CENTER, _pass_rect.size.x, 21, Color("#FFFFFF") if can_pass else Color("#64748B"))

	if not hovered_std_item.is_empty():
		var tip_title := String(hovered_std_item.get("name", ""))
		var tip_body := String(hovered_std_item.get("effect_label", ""))
		_draw_left_tooltip(_hover_pos, tip_title, tip_body)

func _draw_left_tooltip(mpos: Vector2, title: String, body: String) -> void:
	var bw := 292.0
	var tp := TextParagraph.new()
	tp.width = bw - 32.0
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.add_string(body, GameDB.font_sans, 15)
	var bh := 48.0 + tp.get_size().y + 16.0
	var bx := -bw - 14.0
	var by := clampf(mpos.y - bh * 0.5, 10.0, size.y - bh - 10.0)
	var r := Rect2(bx, by, bw, bh)
	GameDB.draw_panel_pod(self, r, Color("#161A22", 0.98), Color("#60A5FA"), 12, 16, 0.42, 2)
	draw_string(GameDB.font_bold, Vector2(bx + 16, by + 29), title, HORIZONTAL_ALIGNMENT_LEFT, bw - 32, 17, Color("#93C5FD"))
	tp.draw(get_canvas_item(), Vector2(bx + 16, by + 42), Color("#F1F5F9"))
