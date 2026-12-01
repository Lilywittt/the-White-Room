class_name PlayerMonitorHud
extends Control

## 左侧病患专属监护与资源引擎面板 v2.1（344 × 724）
## 1. 八名实验体独立故事涂装头栏 + 专属几何纹章水印
## 2. 对标《殖民火星》双层三宫格资源舱：上舱【出牌金库：体力 · 异能 · 信任度】内嵌零文字金八边形抵扣等式，下舱【行动筹码：机会 · 线索 · 隐患】
## 3. 悬停手牌双向共鸣发光与扣减预览，底部新增【个人本局用牌：绿牌 · 蓝牌 · 事件红牌】独立档案栏（与公共遗忘堆彻底分离）

signal switch_viewed_player(player_id: String)
signal role_skill_requested(role_id: String)
signal resource_chip_clicked(res_key: String, global_pos: Vector2)
signal resource_chip_drag_started(res_key: String, global_pos: Vector2)
signal resource_chip_drag_updated(res_key: String, global_pos: Vector2)
signal resource_chip_drag_released(res_key: String, global_pos: Vector2)
signal open_played_pile_requested()

var viewed_player_id: String = "p1"
var active_player_id: String = "p1"
var is_multiplayer: bool = false
var player_data: Dictionary = {}
var other_player_data: Dictionary = {}
var action_hints: Dictionary = {}

var _res_rects: Dictionary = {}
var _vital_rects: Dictionary = {}
var _role_skill_rects: Dictionary = {}
var _tab_rects: Dictionary = {}
var _personal_cards_rect: Rect2 = Rect2()

var _hover_tooltip_title: String = ""
var _hover_tooltip_body: String = ""
var _hover_pos: Vector2 = Vector2.ZERO
var _hover_res_key: String = ""
var _dragging_res_key: String = ""
var _drag_start_pos: Vector2 = Vector2.ZERO
var _pulse_time: float = 0.0
var _slot_pop: Dictionary = {}

# 悬停手牌时的双向费用抵扣联动预览状态
var _preview_payable_tags: Dictionary = {}
var _preview_pay_plan: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(344, 578)
	size = Vector2(344, 578)

func update_hud(
	p_data: Dictionary,
	other_data: Dictionary,
	viewed_id: String,
	active_id: String,
	multiplayer_flag: bool,
	hints: Dictionary = {}
) -> void:
	player_data = p_data
	other_player_data = other_data
	viewed_player_id = viewed_id
	active_player_id = active_id
	is_multiplayer = multiplayer_flag
	action_hints = hints
	var target_h := 574.0 if is_multiplayer else 578.0
	custom_minimum_size = Vector2(344.0, target_h)
	size = Vector2(344.0, target_h)
	queue_redraw()

func set_hovered_card_payment_preview(card_tags: Array, pay_plan: Dictionary) -> void:
	_preview_payable_tags.clear()
	for t in card_tags:
		var ts := String(t)
		if ts == "psy" or ts == "trust":
			_preview_payable_tags[ts] = true
	_preview_pay_plan = pay_plan.duplicate(false)
	queue_redraw()

func clear_hovered_card_payment_preview() -> void:
	if _preview_payable_tags.is_empty() and _preview_pay_plan.is_empty():
		return
	_preview_payable_tags.clear()
	_preview_pay_plan.clear()
	queue_redraw()

func pop_slot(key: String) -> void:
	_slot_pop[key] = 1.0
	queue_redraw()

func get_res_slot_global_pos(res_key: String) -> Vector2:
	if _res_rects.has(res_key):
		var r: Rect2 = _res_rects[res_key]
		return global_position + r.get_center()
	return global_position + size * 0.5

func get_vital_slot_global_pos(vital_key: String) -> Vector2:
	if _vital_rects.has(vital_key):
		var r: Rect2 = _vital_rects[vital_key]
		return global_position + r.get_center()
	return global_position + Vector2(size.x * 0.5, 168.0)

func _process(delta: float) -> void:
	_pulse_time += delta
	var dirty := not _preview_payable_tags.is_empty() or not _preview_pay_plan.is_empty()
	if bool(action_hints.get("can_scout_clue", false)) or bool(action_hints.get("can_chaos_hazard", false)) or not _role_skill_rects.is_empty():
		dirty = true
	for k in _slot_pop.keys():
		var v := float(_slot_pop[k]) - delta * 4.2
		if v <= 0.0:
			_slot_pop.erase(k)
		else:
			_slot_pop[k] = v
		dirty = true
	if dirty:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		_hover_pos = mpos
		if not _dragging_res_key.is_empty():
			if mpos.distance_to(_drag_start_pos) > 10.0:
				resource_chip_drag_updated.emit(_dragging_res_key, global_position + mpos)
			return
		_update_hover_state(mpos)
		queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = event.position
		if event.pressed:
			if _personal_cards_rect.has_point(mpos):
				Sfx.play_button()
				open_played_pile_requested.emit()
				return
			for pid in _tab_rects.keys():
				if _tab_rects[pid].has_point(mpos):
					Sfx.play_button()
					switch_viewed_player.emit(String(pid))
					return
			for rid in _role_skill_rects.keys():
				if _role_skill_rects[rid].has_point(mpos):
					Sfx.play_button()
					role_skill_requested.emit(String(rid))
					return
			for rkey in _res_rects.keys():
				if _res_rects[rkey].has_point(mpos):
					_dragging_res_key = String(rkey)
					_drag_start_pos = mpos
					resource_chip_drag_started.emit(_dragging_res_key, global_position + mpos)
					return
		else:
			if not _dragging_res_key.is_empty():
				var rk := _dragging_res_key
				_dragging_res_key = ""
				if mpos.distance_to(_drag_start_pos) > 14.0:
					resource_chip_drag_released.emit(rk, global_position + mpos)
				else:
					resource_chip_clicked.emit(rk, global_position + mpos)
				queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_res_key = ""
		_hover_tooltip_title = ""
		_hover_tooltip_body = ""
		queue_redraw()

func _update_hover_state(mpos: Vector2) -> void:
	_hover_res_key = ""
	_hover_tooltip_title = ""
	_hover_tooltip_body = ""

	if _personal_cards_rect.has_point(mpos):
		_hover_res_key = "personal_cards"
		_hover_tooltip_title = "个人已打出牌堆"
		_hover_tooltip_body = "点击查看本局已打出的即时绿牌、常驻蓝牌与个人突发事件红牌。已打出的事件红牌计入你自己的红卡与终局算分，不会混入公共遗忘牌堆。"
		return

	for rkey in _res_rects.keys():
		if _res_rects[rkey].has_point(mpos):
			_hover_res_key = String(rkey)
			_build_res_tooltip(String(rkey))
			return

	var role_rects: Dictionary = get_meta("role_rects", {})
	for rid in role_rects.keys():
		if role_rects[rid].has_point(mpos):
			var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
			if not rdef.is_empty():
				_hover_tooltip_title = String(rdef.get("name", rid))
				var ui_t: Dictionary = rdef.get("uiText", {})
				var lines: Array[String] = []
				if not String(ui_t.get("passiveText", "")).is_empty():
					lines.append(String(ui_t["passiveText"]))
				if not String(ui_t.get("actionText", "")).is_empty():
					lines.append(String(ui_t["actionText"]))
				if not String(rdef.get("quote", "")).is_empty():
					lines.append("「" + String(rdef["quote"]) + "」")
				_hover_tooltip_body = "\n".join(lines)
			return

	var talent_rects: Dictionary = get_meta("talent_rects", {})
	for tid in talent_rects.keys():
		if talent_rects[tid].has_point(mpos):
			var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
			if not tdef.is_empty():
				_hover_tooltip_title = String(tdef.get("name", tid))
				var ui_t2: Dictionary = tdef.get("uiText", {})
				_hover_tooltip_body = String(ui_t2.get("effectText", ""))
			return

func _build_res_tooltip(rkey: String) -> void:
	var exp_val := int(player_data.get("expValue", 20))
	var attrs: Dictionary = player_data.get("attributes", {})
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	match rkey:
		"stamina":
			var phy := int(attrs.get("physique", 0))
			_hover_tooltip_title = "体力"
			_hover_tooltip_body = "打出卡牌与执行日常行动的通用主费。每晚熄灯恢复 %d 点，等于实验价值 %d 加体质 %d。" % [maxi(0, exp_val + phy), exp_val, phy]
		"psy":
			_hover_tooltip_title = "异能"
			_hover_tooltip_body = "打出带金色八边形异能标志的卡牌时，每 1 点异能可自动抵扣 %d 点体力。" % psy_rate
		"trust":
			_hover_tooltip_title = "信任度"
			_hover_tooltip_body = "打出带金色八边形信任标志的卡牌时，每 1 点信任度可抵扣 %d 点体力，也可用于与话事人打好关系。" % trust_rate
		"opp":
			_hover_tooltip_title = "机会"
			_hover_tooltip_body = "拖向院内人物或特殊地点前往接触，每晚未用完的机会将等额恢复理智。"
		"clue":
			_hover_tooltip_title = "线索"
			_hover_tooltip_body = "点击或拖向中央地图前线房间进行探路，或熟悉特殊地点。"
		"hazard":
			_hover_tooltip_title = "隐患"
			_hover_tooltip_body = "点击或拖向混乱槽引爆，推进医院混乱进度。"

func _compute_live_tag_counts() -> Dictionary:
	if action_hints.has("tag_counts") and typeof(action_hints["tag_counts"]) == TYPE_DICTIONARY:
		return action_hints["tag_counts"]
	var counts: Dictionary = {}
	for t_init in GameDB.TAG_ORDER:
		counts[t_init] = 0
	for rid_v in player_data.get("roleIds", []):
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
		for tg in rdef.get("tags", []):
			counts[String(tg)] = int(counts.get(String(tg), 0)) + 1
	for tid_v in player_data.get("talentIds", []):
		var tdef: Dictionary = GameDB.talents_by_id.get(String(tid_v), {})
		for tg2 in tdef.get("tags", []):
			counts[String(tg2)] = int(counts.get(String(tg2), 0)) + 1
	for gid_v in player_data.get("inPlayGreens", []):
		var gdef: Dictionary = GameDB.cards_by_id.get(String(gid_v), {})
		for tg3 in gdef.get("tags", []):
			counts[String(tg3)] = int(counts.get(String(tg3), 0)) + 1
	for bid_v in player_data.get("inPlayBlues", []):
		var bdef: Dictionary = GameDB.cards_by_id.get(String(bid_v), {})
		for tg4 in bdef.get("tags", []):
			counts[String(tg4)] = int(counts.get(String(tg4), 0)) + 1
	for btg in player_data.get("bonusTags", []):
		counts[String(btg)] = int(counts.get(String(btg), 0)) + 1
	return counts

func _compute_tag_discounts() -> Dictionary:
	var disc := {}
	for rid_v in player_data.get("roleIds", []):
		var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
		var pas: Dictionary = rdef.get("passive", {})
		for tk in pas.get("tagDiscounts", pas.get("tagCostDiscounts", {})).keys():
			var dmap: Dictionary = pas.get("tagDiscounts", pas.get("tagCostDiscounts", {}))
			disc[String(tk)] = int(disc.get(String(tk), 0)) + int(dmap[tk])
		for any_it in pas.get("anyTagDiscounts", []):
			var amt_r := int(any_it.get("amount", 0))
			for tk_a in any_it.get("tags", []):
				disc[String(tk_a)] = int(disc.get(String(tk_a), 0)) + amt_r
	for cid_v in player_data.get("inPlayBlues", []):
		var cdef: Dictionary = GameDB.cards_by_id.get(String(cid_v), {})
		var bpas: Dictionary = cdef.get("passive", cdef.get("bluePassive", {}))
		for tk2 in bpas.get("tagDiscounts", bpas.get("tagCostDiscounts", {})).keys():
			var dmap2: Dictionary = bpas.get("tagDiscounts", bpas.get("tagCostDiscounts", {}))
			disc[String(tk2)] = int(disc.get(String(tk2), 0)) + int(dmap2[tk2])
		for any_it2 in bpas.get("anyTagDiscounts", []):
			var amt_b := int(any_it2.get("amount", 0))
			for tk_b in any_it2.get("tags", []):
				disc[String(tk_b)] = int(disc.get(String(tk_b), 0)) + amt_b
	return disc

func _draw() -> void:
	var w := size.x
	var h := size.y
	_res_rects.clear()
	_vital_rects.clear()
	_role_skill_rects.clear()
	_tab_rects.clear()
	var role_rects := {}
	var talent_rects := {}

	var role_ids: Array = player_data.get("roleIds", [])
	var talent_ids: Array = player_data.get("talentIds", [])
	var used_role_skills: Array = player_data.get("usedRoleActionsToday", [])
	var primary_rid := String(role_ids[0]) if not role_ids.is_empty() else "R01"
	var liv := GameDB.get_role_livery(primary_rid)
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]
	var role_dark: Color = liv["dark_bg"]
	var role_paper: Color = liv["paper_bg"]

	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), role_paper, role_prim.lerp(Color("#94A3B8"), 0.55), 16, 14, 0.22, 1)

	# 1. 顶部角色专属涂装档案头栏 + 几何纹章水印
	var head_h := 132.0 if is_multiplayer else 108.0
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = role_dark
	head_sb.corner_radius_top_left = 16
	head_sb.corner_radius_top_right = 16
	head_sb.border_width_bottom = 3
	head_sb.border_color = role_prim
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(0, 0, w, head_h))

	GameDB.draw_role_crest(self, Vector2(w - 52.0, 52.0), 34.0, primary_rid, 0.18)

	var port_rect := Rect2(12, 12, 66, 66)
	GameDB.draw_pill(self, port_rect, role_dark.lightened(0.10), role_acc, 2, 12)
	var port_tex := GameDB.get_role_portrait(primary_rid)
	if port_tex != null:
		draw_texture_rect(port_tex, Rect2(14, 14, 62, 62), false)
	role_rects[primary_rid] = port_rect

	var p_name := String(player_data.get("name", "单小林"))
	var st_act := viewed_player_id == active_player_id and not bool(player_data.get("passedToday", false))
	draw_string(GameDB.font_bold, Vector2(88, 35), p_name, HORIZONTAL_ALIGNMENT_LEFT, 158, 20, Color("#FFFFFF"))

	var auto_used := int(player_data.get("autonomyUsedToday", 0))
	var auto_lim := int(action_hints.get("autonomy_limit", 2))
	var auto_rem := maxi(0, auto_lim - auto_used)
	var out_pill := Rect2(w - 92, 12, 80, 26)
	GameDB.draw_pill(self, out_pill, role_prim if auto_rem > 0 else Color("#28303D"), role_acc if auto_rem > 0 else Color("#475569"), 1, 13)
	draw_string(GameDB.font_bold, Vector2(out_pill.position.x, out_pill.position.y + 18), "外出 %d/%d" % [auto_rem, auto_lim], HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color("#FFFFFF") if auto_rem > 0 else Color("#94A3B8"))

	var drawn_skill := false
	for idx_r in range(mini(2, role_ids.size())):
		var rid := String(role_ids[idx_r])
		var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
		var has_act := rdef.has("roleAction") or rdef.has("activeAction")
		if has_act:
			drawn_skill = true
			var can_act := (not used_role_skills.has(rid)) and st_act
			var sbtn := Rect2(88, 44, 112, 28)
			if can_act:
				_role_skill_rects[rid] = sbtn
				var glow := 0.85 + 0.15 * sin(_pulse_time * 5.0)
				var sc_c := role_prim
				sc_c.a = glow
				GameDB.draw_pill(self, sbtn, sc_c, role_acc, 1, 14)
				draw_string(GameDB.font_bold, Vector2(sbtn.position.x, sbtn.position.y + 19), "专属技能 ▸", HORIZONTAL_ALIGNMENT_CENTER, 112, 14, Color("#FFFFFF"))
			else:
				GameDB.draw_pill(self, sbtn, Color("#262C38"), Color("#3F495B"), 1, 14)
				draw_string(GameDB.font_bold, Vector2(sbtn.position.x, sbtn.position.y + 19), "今日已用", HORIZONTAL_ALIGNMENT_CENTER, 112, 13, Color("#94A3B8"))
			break

	if not drawn_skill:
		draw_string(GameDB.font_bold, Vector2(88, 61), String(liv.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 180, 13, role_acc)

	var ty_pill := 81.0
	var tx_pill := 12.0
	for tid_v in talent_ids:
		var tid := String(tid_v)
		var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
		var tname := String(tdef.get("name", tid))
		var tw_p := minf(156.0, GameDB.font_bold.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0)
		var trect := Rect2(tx_pill, ty_pill, tw_p, 21)
		talent_rects[tid] = trect
		GameDB.draw_pill(self, trect, Color(1.0, 1.0, 1.0, 0.11), role_acc * Color(1, 1, 1, 0.55), 1, 10)
		draw_string(GameDB.font_bold, Vector2(trect.position.x, trect.position.y + 15), tname, HORIZONTAL_ALIGNMENT_CENTER, tw_p, 12, Color("#F1F5F9"))
		tx_pill += tw_p + 6.0

	if is_multiplayer:
		var t1 := Rect2(12, 105, (w - 30) * 0.5, 22)
		var t2 := Rect2(18 + (w - 30) * 0.5, 105, (w - 30) * 0.5, 22)
		_tab_rects["p1"] = t1
		_tab_rects["p2"] = t2
		for pid_s: String in ["p1", "p2"]:
			var tr: Rect2 = _tab_rects[pid_s]
			var sel: bool = viewed_player_id == pid_s
			GameDB.draw_pill(self, tr, role_prim if sel else Color("#232936"), role_acc if sel else Color("#3E4859"), 1, 8)
			var opp_ref := other_player_data if viewed_player_id == "p1" else player_data
			var lbl := "我方" if pid_s == "p1" else ("病友 · 体力 %d" % int(opp_ref.get("resources", {}).get("stamina", 0)))
			draw_string(GameDB.font_bold, Vector2(tr.position.x, tr.position.y + 15.5), lbl, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 12, Color("#FFFFFF") if sel else Color("#CBD5E1"))

	set_meta("role_rects", role_rects)
	set_meta("talent_rects", talent_rects)

	var gap_step := 6.0 if is_multiplayer else 8.0
	var y := head_h + gap_step

	# 2. 核心三体征深石墨舱（价值 / 理智 / 羁绊）
	var exp_val := int(player_data.get("expValue", 20))
	var sanity_val := int(player_data.get("sanity", 70))
	var bond_val := int(player_data.get("bond", 25))
	var attrs: Dictionary = player_data.get("attributes", {})

	var v_h := 78.0 if is_multiplayer else 82.0
	var v_box := Rect2(10, y, w - 20, v_h)
	GameDB.draw_pill(self, v_box, Color("#181C24"), Color("#364052"), 1, 12)

	var exp_rect := Rect2(16, y + 6, 90, v_h - 12.0)
	_vital_rects["expValue"] = exp_rect
	GameDB.draw_pill(self, exp_rect, Color("#222834"), role_acc * Color(1, 1, 1, 0.72), 1, 10)
	var exp_tex := GameDB.get_res_icon("expValue")
	if exp_tex != null:
		draw_texture_rect(exp_tex, Rect2(exp_rect.position.x + 8, exp_rect.position.y + 6, 20, 18), false)
	draw_string(GameDB.font_bold, Vector2(exp_rect.position.x + 30, exp_rect.position.y + 20), "价值", HORIZONTAL_ALIGNMENT_LEFT, 54, 14, Color("#E2E8F0"))
	draw_string(GameDB.font_num, Vector2(exp_rect.position.x, exp_rect.position.y + 53), str(exp_val), HORIZONTAL_ALIGNMENT_CENTER, 90, 28, Color("#FFFFFF"))

	var san_rect := Rect2(116, y + 7, w - 134, 29)
	_vital_rects["sanity"] = san_rect
	var san_ratio := clampf(float(sanity_val) / 100.0, 0.0, 1.0)
	var is_mad := sanity_val <= 0
	var san_icon := GameDB.get_res_icon("sanity")
	if san_icon != null:
		draw_texture_rect(san_icon, Rect2(san_rect.position.x, san_rect.position.y, 18, 18), false)
	draw_string(GameDB.font_bold, Vector2(san_rect.position.x + 22, san_rect.position.y + 15), "理智" + ("·失常" if is_mad else ""), HORIZONTAL_ALIGNMENT_LEFT, 96, 14, Color("#FB7185") if is_mad else Color("#F1F5F9"))
	draw_string(GameDB.font_num, Vector2(san_rect.end.x - 82, san_rect.position.y + 15), "%d / 100" % sanity_val, HORIZONTAL_ALIGNMENT_RIGHT, 82, 15, Color("#5EEAD4"))
	var bar_bg1 := Rect2(san_rect.position.x, san_rect.position.y + 20, san_rect.size.x, 8)
	GameDB.draw_pill(self, bar_bg1, Color("#0D1016"), Color(0, 0, 0, 0), 0, 4)
	if san_ratio > 0.005:
		GameDB.draw_pill(self, Rect2(bar_bg1.position, Vector2(maxf(8.0, bar_bg1.size.x * san_ratio), 8)), Color("#E11D48") if sanity_val < 20 else Color("#14B8A6"), Color(0, 0, 0, 0), 0, 4)

	var bond_rect := Rect2(116, y + (41 if is_multiplayer else 43), w - 134, 29)
	_vital_rects["bond"] = bond_rect
	var bond_ratio := clampf(float(bond_val) / 100.0, 0.0, 1.0)
	var bond_icon := GameDB.get_res_icon("bond")
	if bond_icon != null:
		draw_texture_rect(bond_icon, Rect2(bond_rect.position.x, bond_rect.position.y, 18, 18), false)
	draw_string(GameDB.font_bold, Vector2(bond_rect.position.x + 22, bond_rect.position.y + 15), "羁绊", HORIZONTAL_ALIGNMENT_LEFT, 96, 14, Color("#F472B6") if bond_val > 0 else Color("#94A3B8"))
	draw_string(GameDB.font_num, Vector2(bond_rect.end.x - 82, bond_rect.position.y + 15), "%d / 100" % bond_val, HORIZONTAL_ALIGNMENT_RIGHT, 82, 15, Color("#F9A8D4"))
	var bar_bg2 := Rect2(bond_rect.position.x, bond_rect.position.y + 20, bond_rect.size.x, 8)
	GameDB.draw_pill(self, bar_bg2, Color("#0D1016"), Color(0, 0, 0, 0), 0, 4)
	if bond_ratio > 0.005:
		GameDB.draw_pill(self, Rect2(bar_bg2.position, Vector2(maxf(8.0, bar_bg2.size.x * bond_ratio), 8)), Color("#EC4899"), Color(0, 0, 0, 0), 0, 4)

	y += v_h + gap_step

	# 3. 对标《殖民火星》双层三宫格资源舱
	# 上舱：【出牌支付金库：体力 · 异能 · 信任度】—— 暖金外框聚合 + 零文字八边形等式
	var resources: Dictionary = player_data.get("resources", {})
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	var pulse_pay := 0.5 + 0.5 * sin(_pulse_time * 5.0)

	var vault_h := 112.0 if is_multiplayer else 118.0
	var vault_rect := Rect2(10, y, w - 20, vault_h)
	GameDB.draw_pill(self, vault_rect, Color("#FBF8F1"), Color("#D97706", 0.68), 1, 12)

	var tile_w := (vault_rect.size.x - 20.0) / 3.0
	for col_i in range(3):
		var akey := GameDB.ATTR_ORDER[col_i]
		var rkey := GameDB.RES_ORDER[col_i]
		var aval := int(attrs.get(akey, 0))
		var night_prod := maxi(0, exp_val + aval) if col_i == 0 else aval
		var rval := int(resources.get(rkey, 0))
		var pop_v := float(_slot_pop.get(rkey, 0.0))

		var trect := Rect2(vault_rect.position.x + 5.0 + float(col_i) * (tile_w + 5.0), vault_rect.position.y + 5.0, tile_w, vault_rect.size.y - 10.0)
		_res_rects[rkey] = trect

		var is_hov := _hover_res_key == rkey
		var is_resonating := (rkey == "stamina" and int(_preview_pay_plan.get("stamina", 0)) > 0) or _preview_payable_tags.has(rkey)
		var spend_amt := int(_preview_pay_plan.get(rkey, 0))

		var t_bg := Color("#FFFBEB") if is_resonating else (Color("#FFFFFF") if not is_hov else Color("#FEF9E7"))
		var t_bd := Color("#F59E0B") if is_resonating else (GameDB.res_color(rkey) if (is_hov or pop_v > 0.0) else Color("#D6CBB8"))
		if is_resonating:
			GameDB.draw_pill(self, Rect2(trect.position - Vector2(2, 2), trect.size + Vector2(4, 4)), Color("#F59E0B", 0.18 + 0.16 * pulse_pay), Color(0, 0, 0, 0), 0, 11)
		GameDB.draw_pill(self, trect, t_bg, t_bd, 2 if (is_hov or is_resonating) else 1, 10)

		var r_icon := GameDB.get_res_icon(rkey)
		var ic_sz := 26.0 + pop_v * 5.0
		if r_icon != null:
			draw_texture_rect(r_icon, Rect2(trect.position.x + 7.0, trect.position.y + 6.0, ic_sz, ic_sz), false)

		draw_string(GameDB.font_num, Vector2(trect.position.x + 36.0, trect.position.y + 28.0), str(rval), HORIZONTAL_ALIGNMENT_RIGHT, trect.size.x - 43.0, 24, GameDB.COL_INK)
		draw_string(GameDB.font_bold, Vector2(trect.position.x + 8.0, trect.position.y + 47.0), GameDB.res_label(rkey), HORIZONTAL_ALIGNMENT_LEFT, 48.0, 12, GameDB.COL_MUTED)

		# 零文字出牌抵扣换算等式（异能金八边形 = 2体力，信任金八边形 = 3体力）
		if rkey == "psy" or rkey == "trust":
			var rate_v := psy_rate if rkey == "psy" else trust_rate
			var eq_x := trect.end.x - 48.0
			var eq_y := trect.position.y + 35.0
			GameDB.draw_octagon_badge(self, Rect2(eq_x, eq_y, 14.0, 14.0), Color("#291F0E"), Color("#F59E0B"), 1.2)
			var tag_ic := GameDB.get_tag_icon(rkey)
			if tag_ic != null:
				draw_texture_rect(tag_ic, Rect2(eq_x + 1.5, eq_y + 1.5, 11.0, 11.0), false)
			draw_string(GameDB.font_num, Vector2(eq_x + 15.0, eq_y + 11.2), "=", HORIZONTAL_ALIGNMENT_CENTER, 8.0, 10, Color("#92400E"))
			var gold_p := GameDB.get_icon("plate_stamina_gold")
			if gold_p != null:
				draw_texture_rect(gold_p, Rect2(eq_x + 23.5, eq_y - 1.0, 16.0, 16.0), false)
			draw_string(GameDB.font_num, Vector2(eq_x + 23.5, eq_y + 11.5), str(rate_v), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 10, Color("#181B20"))
		elif rkey == "stamina":
			var gp := GameDB.get_icon("plate_stamina_gold")
			if gp != null:
				draw_texture_rect(gp, Rect2(trect.end.x - 23.0, trect.position.y + 34.0, 16.0, 16.0), false)

		# 若当前悬停手牌将消耗本项资源，右上角浮现直观预扣角标（-N）
		if spend_amt > 0:
			var sp_pill := Rect2(trect.end.x - 32.0, trect.position.y - 6.0, 30.0, 17.0)
			GameDB.draw_pill(self, sp_pill, Color("#D97706"), Color("#FFFFFF"), 1, 8)
			draw_string(GameDB.font_num, Vector2(sp_pill.position.x, sp_pill.position.y + 13.0), "-%d" % spend_amt, HORIZONTAL_ALIGNMENT_CENTER, 30.0, 11, Color("#FFFFFF"))

		# 底部深色《殖民火星》产能棕色盒
		var prod_box := Rect2(trect.position.x + 5.0, trect.end.y - 30.0, trect.size.x - 10.0, 25.0)
		GameDB.draw_pill(self, prod_box, Color("#1D222D"), Color("#3D485C"), 1, 6)
		var sign_s := ("+%d" % night_prod) if night_prod >= 0 else str(night_prod)
		draw_string(GameDB.font_bold, Vector2(prod_box.position.x + 6.0, prod_box.position.y + 17.5), GameDB.attr_label(akey), HORIZONTAL_ALIGNMENT_LEFT, 36.0, 12, Color("#CBD5E1"))
		draw_string(GameDB.font_num, Vector2(prod_box.end.x - 44.0, prod_box.position.y + 18.0), sign_s, HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 14, Color("#FDE047") if col_i == 0 else (Color("#FCA5A5") if night_prod < 0 else Color("#93C5FD")))

	y += vault_h + gap_step

	# 下舱：【现场行动筹码：机会 · 线索 · 隐患】
	var field_h := 100.0 if is_multiplayer else 104.0
	var field_rect := Rect2(10, y, w - 20, field_h)
	GameDB.draw_pill(self, field_rect, Color("#EDF1F6"), Color("#C4CDD8"), 1, 12)

	for col_j in range(3):
		var idx2 := col_j + 3
		var akey2 := GameDB.ATTR_ORDER[idx2]
		var rkey2 := GameDB.RES_ORDER[idx2]
		var aval2 := int(attrs.get(akey2, 0))
		var rval2 := int(resources.get(rkey2, 0))
		var pop_v2 := float(_slot_pop.get(rkey2, 0.0))

		var frect := Rect2(field_rect.position.x + 5.0 + float(col_j) * (tile_w + 5.0), field_rect.position.y + 5.0, tile_w, field_rect.size.y - 10.0)
		_res_rects[rkey2] = frect

		var is_hov2 := _hover_res_key == rkey2
		var actionable2 := false
		if rkey2 == "clue" and bool(action_hints.get("can_scout_clue", false)):
			actionable2 = true
		elif rkey2 == "hazard" and bool(action_hints.get("can_chaos_hazard", false)):
			actionable2 = true
		elif rkey2 == "opp" and bool(action_hints.get("can_visit_any", false)) and rval2 > 0:
			actionable2 = true

		var f_bg := Color("#FFFFFF") if not is_hov2 else Color("#F1F7FC")
		var f_bd := GameDB.res_color(rkey2) if (is_hov2 or actionable2 or pop_v2 > 0.0) else Color("#CBD5E1")
		GameDB.draw_pill(self, frect, f_bg, f_bd, 2 if (is_hov2 or actionable2) else 1, 10)

		var r_icon2 := GameDB.get_res_icon(rkey2)
		var ic_sz2 := 24.0 + pop_v2 * 5.0
		if r_icon2 != null:
			draw_texture_rect(r_icon2, Rect2(frect.position.x + 7.0, frect.position.y + 6.0, ic_sz2, ic_sz2), false)
		draw_string(GameDB.font_num, Vector2(frect.position.x + 35.0, frect.position.y + 27.0), str(rval2), HORIZONTAL_ALIGNMENT_RIGHT, frect.size.x - 42.0, 23, GameDB.COL_INK)
		draw_string(GameDB.font_bold, Vector2(frect.position.x + 8.0, frect.position.y + 45.0), GameDB.res_label(rkey2), HORIZONTAL_ALIGNMENT_LEFT, 54.0, 12, GameDB.COL_MUTED)

		if actionable2:
			var dc := GameDB.res_color(rkey2)
			dc.a = 0.55 + 0.45 * sin(_pulse_time * 5.2)
			draw_circle(Vector2(frect.end.x - 13.0, frect.position.y + 41.0), 4.5, dc)

		var prod_box2 := Rect2(frect.position.x + 5.0, frect.end.y - 28.0, frect.size.x - 10.0, 23.0)
		GameDB.draw_pill(self, prod_box2, Color("#1D222D"), Color("#3D485C"), 1, 6)
		var sign_s2 := ("+%d" % aval2) if aval2 >= 0 else str(aval2)
		draw_string(GameDB.font_bold, Vector2(prod_box2.position.x + 6.0, prod_box2.position.y + 16.5), GameDB.attr_label(akey2), HORIZONTAL_ALIGNMENT_LEFT, 36.0, 12, Color("#CBD5E1"))
		draw_string(GameDB.font_num, Vector2(prod_box2.end.x - 44.0, prod_box2.position.y + 17.0), sign_s2, HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 14, Color("#FCA5A5") if aval2 < 0 else Color("#93C5FD"))

	y += field_h + gap_step

	# 4. 12 枚已唤醒标志徽章矩阵（6×2，未激活标志隐藏数字 0 噪音，异能/信任嵌金八边形）
	var tag_counts: Dictionary = _compute_live_tag_counts()
	var tag_disc := _compute_tag_discounts()
	var cols := 6
	var cell_w := (w - 20.0) / float(cols)
	var cell_h := 36.0 if is_multiplayer else 38.0
	var tag_row_gap := 5.0 if is_multiplayer else 6.0
	for idx in range(GameDB.TAG_ORDER.size()):
		var tkey: String = GameDB.TAG_ORDER[idx]
		var cnt := int(tag_counts.get(tkey, 0))
		var d_val := int(tag_disc.get(tkey, 0))
		var cx := 10.0 + float(idx % cols) * cell_w
		var cy := y + float(idx / cols) * (cell_h + tag_row_gap)
		var crect := Rect2(cx + 1.5, cy, cell_w - 3.0, cell_h)
		var active_tag := cnt > 0 or d_val > 0
		var c_bg := Color("#FFFFFF") if active_tag else Color(0.89, 0.91, 0.94, 0.45)
		var c_bd := Color("#10B981") if d_val > 0 else (Color("#94A3B8") if active_tag else Color(0.78, 0.82, 0.88, 0.45))
		GameDB.draw_pill(self, crect, c_bg, c_bd, 1, 8)

		var t_tex := GameDB.get_tag_icon(tkey)
		var modulate_c := Color(1, 1, 1, 1) if active_tag else Color(1, 1, 1, 0.22)
		var ic_x := crect.position.x + (5.0 if cnt > 0 else (crect.size.x - 22.0) * 0.5)
		if (tkey == "psy" or tkey == "trust") and active_tag:
			GameDB.draw_octagon_badge(self, Rect2(ic_x - 1.5, crect.position.y + (cell_h - 25.0) * 0.5, 25.0, 25.0), Color("#FEF3C7"), Color("#D97706"), 1.2)
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(ic_x, crect.position.y + (cell_h - 22.0) * 0.5, 22.0, 22.0), false, modulate_c)
		if cnt > 0:
			draw_string(GameDB.font_num, Vector2(crect.position.x + 29.0, crect.position.y + cell_h * 0.68), str(cnt), HORIZONTAL_ALIGNMENT_LEFT, 22.0, 15, GameDB.COL_INK)
		if d_val > 0:
			var dbadge := Rect2(crect.end.x - 24.0, crect.position.y - 4.0, 24.0, 16.0)
			GameDB.draw_octagon_badge(self, dbadge, Color("#059669"), Color("#A7F3D0"), 1.0)
			draw_string(GameDB.font_num, Vector2(dbadge.position.x, dbadge.position.y + 12.0), "-%d" % d_val, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 11, Color("#FFFFFF"))

	y += cell_h * 2.0 + tag_row_gap + gap_step

	# 5. 底部【个人已打出牌堆：绿牌 · 蓝牌 · 事件红牌】（明确事件红牌归属自己而非公共遗忘堆！）
	var green_cnt: int = (player_data.get("inPlayGreens", player_data.get("playedGreens", [])) as Array).size()
	var blue_cnt: int = (player_data.get("inPlayBlues", []) as Array).size()
	var red_cnt: int = (player_data.get("settledEvents", []) as Array).size()
	_personal_cards_rect = Rect2(10.0, y, w - 20.0, 34.0)
	var pc_hov := _hover_res_key == "personal_cards"
	GameDB.draw_pill(self, _personal_cards_rect, Color("#FFFFFF") if not pc_hov else Color("#F1F5F9"), role_prim if pc_hov else Color("#CBD5E1"), 1, 10)

	var py_mid := _personal_cards_rect.position.y + 22.5
	draw_string(GameDB.font_bold, Vector2(20.0, py_mid), "已出卡牌", HORIZONTAL_ALIGNMENT_LEFT, 68.0, 13, GameDB.COL_INK)

	var pill_specs := [
		{"lbl": "绿 %d" % green_cnt, "bg": Color("#E4F5EC"), "fg": Color("#134E3A"), "bd": Color("#23785E")},
		{"lbl": "蓝 %d" % blue_cnt, "bg": Color("#E6EEF8"), "fg": Color("#1E3A5F"), "bd": Color("#2B5482")},
		{"lbl": "红 %d" % red_cnt, "bg": Color("#FCE8EC"), "fg": Color("#9F1239"), "bd": Color("#B83342")}
	]
	var px_c := 92.0
	for ps in pill_specs:
		var pr := Rect2(px_c, _personal_cards_rect.position.y + 5.5, 68.0, 23.0)
		GameDB.draw_pill(self, pr, ps["bg"] as Color, ps["bd"] as Color, 1, 11)
		draw_string(GameDB.font_bold, Vector2(pr.position.x, pr.position.y + 16.5), String(ps["lbl"]), HORIZONTAL_ALIGNMENT_CENTER, 68.0, 12, ps["fg"] as Color)
		px_c += 74.0
	draw_string(GameDB.font_bold, Vector2(_personal_cards_rect.end.x - 22.0, py_mid), "▸", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, role_prim)

	if not _hover_tooltip_title.is_empty():
		_draw_floating_tooltip(_hover_pos + Vector2(22, 8), _hover_tooltip_title, _hover_tooltip_body)

func _draw_floating_tooltip(pos: Vector2, title: String, body: String) -> void:
	var box_w := 336.0
	var tp := TextParagraph.new()
	tp.width = box_w - 32.0
	tp.add_string(body, GameDB.font_sans, 15)
	var box_h := 48.0 + tp.get_size().y + 16.0
	var bx := clampf(pos.x, 8.0, 1920.0 - box_w - 16.0)
	var by := clampf(pos.y, 8.0, 960.0 - box_h)
	var r := Rect2(bx, by, box_w, box_h)
	GameDB.draw_panel_pod(self, r, Color("#161A22", 0.98), Color("#60A5FA"), 12, 16, 0.42, 2)
	draw_string(GameDB.font_bold, Vector2(bx + 16, by + 29), title, HORIZONTAL_ALIGNMENT_LEFT, box_w - 32, 17, Color("#93C5FD"))
	tp.draw(get_canvas_item(), Vector2(bx + 16, by + 42), Color("#F1F5F9"))
