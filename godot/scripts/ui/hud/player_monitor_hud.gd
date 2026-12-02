class_name PlayerMonitorHud
extends Control

## 左侧病患专属监护与资源引擎面板 v2.1.1（344 × 632）
## 1. 八名角色独立故事涂装头栏 + 专属几何纹章水印 + 《白屋总纲》标准用词（自主 / 实验价值 / 对手 / 疯狂）
## 2. 独立全宽【角色技能舱】：主动角色展示图形公式与高对比呼吸绿【▶ 发动技能】按钮，被动角色清晰常驻展示核心能力
## 3. 对标《殖民火星》双层三宫格资源舱：修正【体质】严格显示纯粹属性点，【体力】格独立标注每晚总恢复（+N/夜）
## 4. 升级版 6×2 十二标志矩阵：高对比彩底剪影 + 中文双字标志名 + 点击锁定高亮手牌与蓝牌 + 顶层 z=240 零裁切浮窗

signal switch_viewed_player(player_id: String)
signal role_skill_requested(role_id: String)
signal resource_chip_clicked(res_key: String, global_pos: Vector2)
signal resource_chip_drag_started(res_key: String, global_pos: Vector2)
signal resource_chip_drag_updated(res_key: String, global_pos: Vector2)
signal resource_chip_drag_released(res_key: String, global_pos: Vector2)
signal open_played_pile_requested()
signal tag_filter_toggled(tag_key: String)
signal tag_hovered_changed(tag_key: String)

var viewed_player_id: String = "p1"
var active_player_id: String = "p1"
var is_multiplayer: bool = false
var player_data: Dictionary = {}
var other_player_data: Dictionary = {}
var action_hints: Dictionary = {}
var selected_tag_filter: String = ""

var _res_rects: Dictionary = {}
var _vital_rects: Dictionary = {}
var _role_skill_rects: Dictionary = {}
var _role_pod_rect: Rect2 = Rect2()
var _tab_rects: Dictionary = {}
var _tag_rects: Dictionary = {}
var _personal_cards_rect: Rect2 = Rect2()

var _hover_tooltip_title: String = ""
var _hover_tooltip_body: String = ""
var _hover_tooltip_accent: Color = Color("#60A5FA")
var _hover_pos: Vector2 = Vector2.ZERO
var _hover_res_key: String = ""
var _hover_tag_key: String = ""
var _dragging_res_key: String = ""
var _drag_start_pos: Vector2 = Vector2.ZERO
var _pulse_time: float = 0.0
var _slot_pop: Dictionary = {}

var _preview_payable_tags: Dictionary = {}
var _preview_pay_plan: Dictionary = {}
var _tooltip_overlay: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(344, 620)
	size = Vector2(344, 620)

	_tooltip_overlay = Control.new()
	_tooltip_overlay.name = "HudTooltipOverlay"
	_tooltip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_overlay.z_index = 240
	_tooltip_overlay.draw.connect(_draw_tooltip_overlay)
	add_child(_tooltip_overlay)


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
	custom_minimum_size = Vector2(344.0, 620.0)
	size = Vector2(344.0, 620.0)
	queue_redraw()
	if _tooltip_overlay != null:
		_tooltip_overlay.queue_redraw()


func set_selected_tag_filter(tag_key: String) -> void:
	if selected_tag_filter == tag_key:
		return
	selected_tag_filter = tag_key
	queue_redraw()


func get_selected_tag_filter() -> String:
	return selected_tag_filter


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
	var dirty := not _preview_payable_tags.is_empty() or not _preview_pay_plan.is_empty() or selected_tag_filter != ""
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
		if _tooltip_overlay != null:
			_tooltip_overlay.queue_redraw()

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
			for tkey in _tag_rects.keys():
				if _tag_rects[tkey].has_point(mpos):
					Sfx.play_chip_clink(1)
					var next_filter := "" if selected_tag_filter == String(tkey) else String(tkey)
					selected_tag_filter = next_filter
					tag_filter_toggled.emit(selected_tag_filter)
					_update_hover_state(mpos)
					queue_redraw()
					if _tooltip_overlay != null:
						_tooltip_overlay.queue_redraw()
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
		if _hover_tag_key != "":
			_hover_tag_key = ""
			tag_hovered_changed.emit("")
		_hover_tooltip_title = ""
		_hover_tooltip_body = ""
		queue_redraw()
		if _tooltip_overlay != null:
			_tooltip_overlay.queue_redraw()


func _update_hover_state(mpos: Vector2) -> void:
	_hover_res_key = ""
	_hover_tooltip_title = ""
	_hover_tooltip_body = ""
	_hover_tooltip_accent = Color("#60A5FA")
	var new_tag_hov := ""

	for tkey in _tag_rects.keys():
		if _tag_rects[tkey].has_point(mpos):
			new_tag_hov = String(tkey)
			break

	if new_tag_hov != _hover_tag_key:
		_hover_tag_key = new_tag_hov
		tag_hovered_changed.emit(_hover_tag_key)

	if new_tag_hov != "":
		var tag_counts := _compute_live_tag_counts()
		var tag_disc := _compute_tag_discounts()
		var cnt := int(tag_counts.get(new_tag_hov, 0))
		var d_v := int(tag_disc.get(new_tag_hov, 0))
		var t_lbl := GameDB.tag_label(new_tag_hov)
		_hover_tooltip_accent = GameDB.tag_color(new_tag_hov).lightened(0.18)
		_hover_tooltip_title = "%s标志  ·  已拥有 %d 枚" % [t_lbl, cnt]
		var lines_t: Array[String] = [GameDB.tag_role_hint(new_tag_hov)]
		if d_v > 0:
			lines_t.append("当前减费加成：打出带%s标志的卡牌费用 -%d 体力。" % [t_lbl, d_v])
		lines_t.append("再次点击取消手牌高亮筛选。" if selected_tag_filter == new_tag_hov else "点击可锁定高亮手中与场上带【%s】标志的卡牌。" % t_lbl)
		_hover_tooltip_body = "\n".join(lines_t)
		return

	if _personal_cards_rect.has_point(mpos):
		_hover_res_key = "personal_cards"
		_hover_tooltip_title = "已打出卡牌"
		_hover_tooltip_body = "点击查看本局已打出的绿牌、蓝牌与红牌。\n已结算的红牌归入你自己的牌面参与终局算分，不会进入公共弃牌堆。"
		return

	for rkey in _res_rects.keys():
		if _res_rects[rkey].has_point(mpos):
			_hover_res_key = String(rkey)
			_build_res_tooltip(String(rkey))
			return

	for vkey in _vital_rects.keys():
		if _vital_rects[vkey].has_point(mpos):
			_build_vital_tooltip(String(vkey))
			return

	var role_rects: Dictionary = get_meta("role_rects", {})
	for rid in role_rects.keys():
		if role_rects[rid].has_point(mpos) or _role_pod_rect.has_point(mpos):
			var target_rid := String(rid)
			var rdef: Dictionary = GameDB.roles_by_id.get(target_rid, {})
			if not rdef.is_empty():
				var liv := GameDB.get_role_livery(target_rid)
				_hover_tooltip_accent = liv["accent"]
				_hover_tooltip_title = String(rdef.get("name", target_rid))
				var ui_t: Dictionary = rdef.get("uiText", {})
				var lines: Array[String] = []
				if not String(ui_t.get("passiveText", "")).is_empty():
					lines.append("被动能力：" + String(ui_t["passiveText"]))
				if not String(ui_t.get("actionText", "")).is_empty():
					lines.append("主动技能：" + String(ui_t["actionText"]))
				if not String(rdef.get("quote", "")).is_empty():
					lines.append("「" + String(rdef["quote"]) + "」")
				_hover_tooltip_body = "\n".join(lines)
			return

	var talent_rects: Dictionary = get_meta("talent_rects", {})
	for tid in talent_rects.keys():
		if talent_rects[tid].has_point(mpos):
			var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
			if not tdef.is_empty():
				_hover_tooltip_accent = Color("#C4B5FD")
				_hover_tooltip_title = "天赋 · " + String(tdef.get("name", tid))
				var ui_t2: Dictionary = tdef.get("uiText", {})
				_hover_tooltip_body = String(ui_t2.get("effectText", ""))
			return


func _build_vital_tooltip(vkey: String) -> void:
	var exp_val := int(player_data.get("expValue", 20))
	var phy := int(player_data.get("attributes", {}).get("physique", 0))
	match vkey:
		"expValue":
			_hover_tooltip_title = "实验价值"
			_hover_tooltip_body = "每推进 1 格全局进度条立即提升 1 点实验价值。\n实验价值既是终局因果力的基础底分，也会在每晚与体质相加恢复 %d 点体力。" % maxi(0, exp_val + phy)
		"sanity":
			_hover_tooltip_title = "理智"
			_hover_tooltip_body = "维持清醒行动的精神防线，也可主动燃烧换取爆发收益。\n每晚闲置的机会将等额恢复理智。一旦理智降至 0 进入疯狂状态，日间只能执行标准行动。"
		"bond":
			_hover_tooltip_title = "羁绊"
			_hover_tooltip_body = "与同伴隔墙守望的情感联结。\n迎合院方的妥协牌最多将羁绊扣至 0 照常生效，高羁绊则可解锁里程碑、奖项与终局高分记忆牌。"


func _build_res_tooltip(rkey: String) -> void:
	var exp_val := int(player_data.get("expValue", 20))
	var attrs: Dictionary = player_data.get("attributes", {})
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	match rkey:
		"stamina":
			var phy := int(attrs.get("physique", 0))
			_hover_tooltip_title = "体力与体质"
			_hover_tooltip_body = "购买手牌、打出卡牌与执行标准行动消耗体力。\n当前体质为 %d，每晚恢复 %d 点体力（实验价值 %d + 体质 %d）。" % [phy, maxi(0, exp_val + phy), exp_val, phy]
		"psy":
			_hover_tooltip_title = "异能与算力"
			_hover_tooltip_body = "打出带【异能】标志的卡牌时，可用每 1 点异能抵扣 %d 点体力，也可用于发动角色或蓝牌技能。" % psy_rate
		"trust":
			_hover_tooltip_title = "信任度与魅力"
			_hover_tooltip_body = "打出带【信任】标志的卡牌时，可用每 1 点信任度抵扣 %d 点体力，也可用于与话事人打好关系及交谈。" % trust_rate
		"opp":
			_hover_tooltip_title = "机会与自由"
			_hover_tooltip_body = "日间前往接触外围话事人或特殊地点的行动机会。\n每晚未用完的机会将 1:1 自动恢复理智。"
		"clue":
			_hover_tooltip_title = "线索与感知"
			_hover_tooltip_body = "满 4 点可点击中央平面图上的发光房间探路，也可花 4 点购买特殊地点地图熟悉环境。"
		"hazard":
			_hover_tooltip_title = "隐患与筹谋"
			_hover_tooltip_body = "满 4 点可点击顶部混乱槽引爆，推进 1 格医院全局混乱并提升 1 点实验价值。"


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


func _find_active_role_skill_entry(role_ids: Array) -> Dictionary:
	var role_skills_hint: Dictionary = action_hints.get("role_skills", {})
	var used_roles: Array = player_data.get("activatedRolesToday", player_data.get("usedRoleActionsToday", []))
	var st_act := viewed_player_id == active_player_id and not bool(player_data.get("passedToday", false))
	for rid_v in role_ids:
		var rid := String(rid_v)
		var rdef: Dictionary = GameDB.roles_by_id.get(rid, {})
		var act: Dictionary = rdef.get("activeAction", rdef.get("roleAction", {}))
		if not act.is_empty():
			if role_skills_hint.has(rid) and typeof(role_skills_hint[rid]) == TYPE_DICTIONARY:
				var sk: Dictionary = role_skills_hint[rid]
				return {
					"has_active": true,
					"role_id": rid,
					"role_def": rdef,
					"act": act,
					"used_today": bool(sk.get("used_today", used_roles.has(rid))),
					"can_activate": bool(sk.get("can_activate", sk.get("ok", false))),
					"reason": String(sk.get("reason", ""))
				}
			var p_res: Dictionary = player_data.get("resources", {})
			var sp_ok := true
			var short_need := ""
			if act.has("resourcesSpend"):
				var sp: Dictionary = act["resourcesSpend"]
				for rk in sp.keys():
					if int(p_res.get(String(rk), 0)) < int(sp[rk]):
						sp_ok = false
						short_need = "需 %d %s" % [int(sp[rk]), GameDB.res_label(String(rk))]
						break
			var is_used := used_roles.has(rid)
			return {
				"has_active": true,
				"role_id": rid,
				"role_def": rdef,
				"act": act,
				"used_today": is_used,
				"can_activate": (not is_used) and st_act and sp_ok and int(player_data.get("sanity", 70)) > 0,
				"reason": short_need
			}
	return {"has_active": false}


func _draw() -> void:
	var w := size.x
	var h := size.y
	_res_rects.clear()
	_vital_rects.clear()
	_role_skill_rects.clear()
	_tab_rects.clear()
	_tag_rects.clear()
	var role_rects := {}
	var talent_rects := {}

	var role_ids: Array = player_data.get("roleIds", [])
	var talent_ids: Array = player_data.get("talentIds", [])
	var primary_rid := String(role_ids[0]) if not role_ids.is_empty() else "R01"
	var primary_rdef: Dictionary = GameDB.roles_by_id.get(primary_rid, {})
	var liv := GameDB.get_role_livery(primary_rid)
	var role_prim: Color = liv["primary"]
	var role_acc: Color = liv["accent"]
	var role_dark: Color = liv["dark_bg"]
	var role_paper: Color = liv["paper_bg"]

	GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), role_paper, role_prim.lerp(Color("#94A3B8"), 0.55), 16, 14, 0.22, 1)

	# 1. 顶部角色专属涂装档案头栏（常驻锁定本机玩家，对手独立展示于左下常驻舱）
	var head_h := 98.0
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = role_dark
	head_sb.corner_radius_top_left = 16
	head_sb.corner_radius_top_right = 16
	head_sb.border_width_bottom = 3
	head_sb.border_color = role_prim
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(0, 0, w, head_h))

	GameDB.draw_role_crest(self, Vector2(w - 48.0, 48.0), 30.0, primary_rid, 0.16)

	var port_rect := Rect2(12, 10, 58, 58)
	GameDB.draw_pill(self, port_rect, role_dark.lightened(0.10), role_acc, 2, 12)
	var port_tex := GameDB.get_role_portrait(primary_rid)
	if port_tex != null:
		draw_texture_rect(port_tex, Rect2(14, 12, 54, 54), false)
	role_rects[primary_rid] = Rect2(10, 8, 224, 62)

	var p_name := String(player_data.get("name", "单小林"))
	draw_string(GameDB.font_bold, Vector2(80, 33), p_name, HORIZONTAL_ALIGNMENT_LEFT, 162, 20, Color("#FFFFFF"))
	draw_string(GameDB.font_bold, Vector2(80, 56), String(liv.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 162, 12, role_acc)

	var auto_used := int(player_data.get("autonomyUsedToday", 0))
	var auto_lim := int(action_hints.get("autonomy_limit", 2))
	var auto_rem := maxi(0, auto_lim - auto_used)
	var out_pill := Rect2(w - 96, 12, 84, 26)
	GameDB.draw_pill(self, out_pill, role_prim if auto_rem > 0 else Color("#28303D"), role_acc if auto_rem > 0 else Color("#475569"), 1, 13)
	draw_string(GameDB.font_bold, Vector2(out_pill.position.x, out_pill.position.y + 18), "自主 %d/%d" % [auto_rem, auto_lim], HORIZONTAL_ALIGNMENT_CENTER, 84, 12, Color("#FFFFFF") if auto_rem > 0 else Color("#94A3B8"))

	var ty_pill := 72.0
	var tx_pill := 12.0
	for tid_v in talent_ids:
		var tid := String(tid_v)
		var tdef: Dictionary = GameDB.talents_by_id.get(tid, {})
		var tname := String(tdef.get("name", tid))
		var tw_p := minf(156.0, GameDB.font_bold.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 20.0)
		var trect := Rect2(tx_pill, ty_pill, tw_p, 20)
		talent_rects[tid] = trect
		GameDB.draw_pill(self, trect, Color(1.0, 1.0, 1.0, 0.12), role_acc * Color(1, 1, 1, 0.58), 1, 10)
		draw_string(GameDB.font_bold, Vector2(trect.position.x, trect.position.y + 14.5), tname, HORIZONTAL_ALIGNMENT_CENTER, tw_p, 11, Color("#F1F5F9"))
		tx_pill += tw_p + 6.0

	set_meta("role_rects", role_rects)
	set_meta("talent_rects", talent_rects)

	var gap_step := 5.0
	var y := head_h + gap_step

	# 2. 独立全宽【角色技能与核心能力舱】—— 彻底解决专属技能存在感低的问题！
	var pod_h := 46.0
	_role_pod_rect = Rect2(10.0, y, w - 20.0, pod_h)
	var active_sk := _find_active_role_skill_entry(role_ids)
	if bool(active_sk.get("has_active", false)):
		var sk_rid := String(active_sk["role_id"])
		var sk_rdef: Dictionary = active_sk["role_def"]
		var can_act := bool(active_sk["can_activate"])
		var is_used := bool(active_sk["used_today"])
		var pulse_sk := 0.5 + 0.5 * sin(_pulse_time * 5.2)

		if can_act:
			GameDB.draw_pill(self, Rect2(_role_pod_rect.position - Vector2(2, 2), _role_pod_rect.size + Vector2(4, 4)), Color("#10B981", 0.18 + 0.18 * pulse_sk), Color(0, 0, 0, 0), 0, 13)
		GameDB.draw_pill(self, _role_pod_rect, Color("#152420") if can_act else Color("#181D27"), Color("#34D399") if can_act else Color("#3A4558"), 2 if can_act else 1, 11)

		var sk_act: Dictionary = active_sk["act"]
		var fx := _role_pod_rect.position.x + 10.0
		var fy := _role_pod_rect.position.y + 11.0
		var sp_dict: Dictionary = sk_act.get("resourcesSpend", {})
		for rk_sp in sp_dict.keys():
			var ic_sp := GameDB.get_res_icon(String(rk_sp))
			var sp_pill := Rect2(fx, fy, 46.0, 24.0)
			GameDB.draw_pill(self, sp_pill, Color("#2E1D47"), Color("#A78BFA"), 1, 8)
			if ic_sp != null:
				draw_texture_rect(ic_sp, Rect2(fx + 4.0, fy + 3.0, 18.0, 18.0), false)
			draw_string(GameDB.font_num, Vector2(fx + 23.0, fy + 17.5), "-%d" % int(sp_dict[rk_sp]), HORIZONTAL_ALIGNMENT_LEFT, 22.0, 13, Color("#EDE9FE"))
			fx += 50.0

		draw_string(GameDB.font_bold, Vector2(fx, fy + 17.0), "➔", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 13, Color("#6EE7B7") if can_act else Color("#94A3B8"))
		fx += 18.0
		var card_ic_sk := GameDB.get_res_icon("card")
		if card_ic_sk != null:
			draw_texture_rect(card_ic_sk, Rect2(fx, fy + 3.0, 18.0, 18.0), false)
			fx += 21.0
		var ui_sk: Dictionary = sk_rdef.get("uiText", {})
		var short_act := "看2选1免费上手" if int(sk_act.get("lookTopPickOne", 0)) == 2 else String(ui_sk.get("actionText", "专属主动技能"))
		draw_string(GameDB.font_bold, Vector2(fx, fy + 17.0), short_act, HORIZONTAL_ALIGNMENT_LEFT, 112.0, 12, Color("#ECFDF5") if can_act else Color("#CBD5E1"))

		var btn_r := Rect2(_role_pod_rect.end.x - 106.0, _role_pod_rect.position.y + 6.0, 98.0, 34.0)
		if can_act:
			_role_skill_rects[sk_rid] = _role_pod_rect
			var btn_bg := Color("#059669").lerp(Color("#10B981"), pulse_sk * 0.45)
			GameDB.draw_pill(self, btn_r, btn_bg, Color("#A7F3D0"), 2, 10)
			draw_string(GameDB.font_bold, Vector2(btn_r.position.x, btn_r.position.y + 22.5), "▶ 发动技能", HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 13, Color("#FFFFFF"))
		elif is_used:
			GameDB.draw_pill(self, btn_r, Color("#262E3D"), Color("#475569"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(btn_r.position.x, btn_r.position.y + 22.5), "今日已用", HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 12, Color("#94A3B8"))
		else:
			var r_txt := String(active_sk.get("reason", ""))
			if r_txt.find("资源") >= 0 or r_txt.begins_with("需"):
				r_txt = "需 2 异能"
			elif r_txt == "" or r_txt.find("轮到") >= 0:
				r_txt = "等待回合"
			else:
				r_txt = "暂不可用"
			GameDB.draw_pill(self, btn_r, Color("#242B38"), Color("#475569"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(btn_r.position.x, btn_r.position.y + 22.5), r_txt, HORIZONTAL_ALIGNMENT_CENTER, btn_r.size.x, 12, Color("#CBD5E1"))
	else:
		GameDB.draw_pill(self, _role_pod_rect, Color("#1A202C"), role_prim.lerp(Color("#475569"), 0.45), 1, 11)
		var pas_badge := Rect2(_role_pod_rect.position.x + 8.0, _role_pod_rect.position.y + 11.0, 44.0, 24.0)
		GameDB.draw_pill(self, pas_badge, role_prim.darkened(0.18), role_acc, 1, 8)
		draw_string(GameDB.font_bold, Vector2(pas_badge.position.x, pas_badge.position.y + 16.5), "被动", HORIZONTAL_ALIGNMENT_CENTER, 44.0, 11, Color("#FFFFFF"))
		var pas_str := String(primary_rdef.get("uiText", {}).get("passiveText", "角色固有能力常驻生效"))
		var ptp := TextParagraph.new()
		ptp.width = _role_pod_rect.size.x - 66.0
		ptp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		ptp.max_lines_visible = 2
		ptp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ptp.add_string(pas_str, GameDB.font_bold, 11)
		var py_off := _role_pod_rect.position.y + maxf(6.0, (_role_pod_rect.size.y - ptp.get_size().y) * 0.5)
		ptp.draw(get_canvas_item(), Vector2(_role_pod_rect.position.x + 58.0, py_off), Color("#E2E8F0"))

	y += pod_h + gap_step

	# 3. 核心三体征深石墨舱（实验价值 / 理智 / 羁绊）
	var exp_val := int(player_data.get("expValue", 20))
	var sanity_val := int(player_data.get("sanity", 70))
	var bond_val := int(player_data.get("bond", 25))
	var attrs: Dictionary = player_data.get("attributes", {})

	var v_h := 76.0
	var v_box := Rect2(10, y, w - 20, v_h)
	GameDB.draw_pill(self, v_box, Color("#181C24"), Color("#364052"), 1, 12)

	var exp_rect := Rect2(16, y + 6, 98, v_h - 12.0)
	_vital_rects["expValue"] = exp_rect
	GameDB.draw_pill(self, exp_rect, Color("#222834"), role_acc * Color(1, 1, 1, 0.72), 1, 10)
	var exp_tex := GameDB.get_res_icon("expValue")
	if exp_tex != null:
		draw_texture_rect(exp_tex, Rect2(exp_rect.position.x + 6, exp_rect.position.y + 6, 18, 16), false)
	draw_string(GameDB.font_bold, Vector2(exp_rect.position.x + 26, exp_rect.position.y + 19), "实验价值", HORIZONTAL_ALIGNMENT_LEFT, 68, 12, Color("#E2E8F0"))
	draw_string(GameDB.font_num, Vector2(exp_rect.position.x, exp_rect.position.y + 52), str(exp_val), HORIZONTAL_ALIGNMENT_CENTER, 98, 27, Color("#FFFFFF"))

	var san_rect := Rect2(122, y + 6, w - 140, 29)
	_vital_rects["sanity"] = san_rect
	var san_ratio := clampf(float(sanity_val) / 100.0, 0.0, 1.0)
	var is_mad := sanity_val <= 0
	var san_icon := GameDB.get_res_icon("sanity")
	if san_icon != null:
		draw_texture_rect(san_icon, Rect2(san_rect.position.x, san_rect.position.y, 18, 18), false)
	draw_string(GameDB.font_bold, Vector2(san_rect.position.x + 22, san_rect.position.y + 15), "理智" + ("·疯狂" if is_mad else ""), HORIZONTAL_ALIGNMENT_LEFT, 96, 13, Color("#FB7185") if is_mad else Color("#F1F5F9"))
	draw_string(GameDB.font_num, Vector2(san_rect.end.x - 82, san_rect.position.y + 15), "%d / 100" % sanity_val, HORIZONTAL_ALIGNMENT_RIGHT, 82, 14, Color("#5EEAD4"))
	var bar_bg1 := Rect2(san_rect.position.x, san_rect.position.y + 20, san_rect.size.x, 7)
	GameDB.draw_pill(self, bar_bg1, Color("#0D1016"), Color(0, 0, 0, 0), 0, 4)
	if san_ratio > 0.005:
		GameDB.draw_pill(self, Rect2(bar_bg1.position, Vector2(maxf(8.0, bar_bg1.size.x * san_ratio), 7)), Color("#E11D48") if sanity_val < 20 else Color("#14B8A6"), Color(0, 0, 0, 0), 0, 4)

	var bond_rect := Rect2(122, y + 40, w - 140, 29)
	_vital_rects["bond"] = bond_rect
	var bond_ratio := clampf(float(bond_val) / 100.0, 0.0, 1.0)
	var bond_icon := GameDB.get_res_icon("bond")
	if bond_icon != null:
		draw_texture_rect(bond_icon, Rect2(bond_rect.position.x, bond_rect.position.y, 18, 18), false)
	draw_string(GameDB.font_bold, Vector2(bond_rect.position.x + 22, bond_rect.position.y + 15), "羁绊", HORIZONTAL_ALIGNMENT_LEFT, 96, 13, Color("#F472B6") if bond_val > 0 else Color("#94A3B8"))
	draw_string(GameDB.font_num, Vector2(bond_rect.end.x - 82, bond_rect.position.y + 15), "%d / 100" % bond_val, HORIZONTAL_ALIGNMENT_RIGHT, 82, 14, Color("#F9A8D4"))
	var bar_bg2 := Rect2(bond_rect.position.x, bond_rect.position.y + 20, bond_rect.size.x, 7)
	GameDB.draw_pill(self, bar_bg2, Color("#0D1016"), Color(0, 0, 0, 0), 0, 4)
	if bond_ratio > 0.005:
		GameDB.draw_pill(self, Rect2(bar_bg2.position, Vector2(maxf(8.0, bar_bg2.size.x * bond_ratio), 7)), Color("#EC4899"), Color(0, 0, 0, 0), 0, 4)

	y += v_h + gap_step

	# 4. 对标《殖民火星》双层三宫格资源舱
	# 上舱：【体力 · 异能 · 信任度】—— 修正【体质】严格显示纯粹属性值，并在体力格单独标注 +N/夜
	var resources: Dictionary = player_data.get("resources", {})
	var psy_rate := int(action_hints.get("psy_rate", 2))
	var trust_rate := int(action_hints.get("trust_rate", 3))
	var pulse_pay := 0.5 + 0.5 * sin(_pulse_time * 5.0)

	var vault_h := 115.0
	var vault_rect := Rect2(10, y, w - 20, vault_h)
	GameDB.draw_pill(self, vault_rect, Color("#FBF8F1"), Color("#D97706", 0.68), 1, 12)

	var tile_w := (vault_rect.size.x - 20.0) / 3.0
	for col_i in range(3):
		var akey := GameDB.ATTR_ORDER[col_i]
		var rkey := GameDB.RES_ORDER[col_i]
		var aval := int(attrs.get(akey, 0))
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
		var ic_sz := 25.0 + pop_v * 5.0
		if r_icon != null:
			draw_texture_rect(r_icon, Rect2(trect.position.x + 7.0, trect.position.y + 6.0, ic_sz, ic_sz), false)

		draw_string(GameDB.font_num, Vector2(trect.position.x + 35.0, trect.position.y + 27.5), str(rval), HORIZONTAL_ALIGNMENT_RIGHT, trect.size.x - 42.0, 23, GameDB.COL_INK)
		draw_string(GameDB.font_bold, Vector2(trect.position.x + 8.0, trect.position.y + 46.5), GameDB.res_label(rkey), HORIZONTAL_ALIGNMENT_LEFT, 44.0, 12, GameDB.COL_MUTED)

		if rkey == "psy" or rkey == "trust":
			var rate_v := psy_rate if rkey == "psy" else trust_rate
			var eq_x := trect.end.x - 48.0
			var eq_y := trect.position.y + 34.5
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
			var night_sta := maxi(0, exp_val + aval)
			var np_pill := Rect2(trect.end.x - 52.0, trect.position.y + 33.5, 46.0, 16.5)
			GameDB.draw_pill(self, np_pill, Color("#FEF3C7"), Color("#F59E0B", 0.72), 1, 8)
			draw_string(GameDB.font_num, Vector2(np_pill.position.x, np_pill.position.y + 12.2), "+%d/夜" % night_sta, HORIZONTAL_ALIGNMENT_CENTER, np_pill.size.x, 10, Color("#92400E"))

		if spend_amt > 0:
			var sp_pill2 := Rect2(trect.end.x - 32.0, trect.position.y - 6.0, 30.0, 17.0)
			GameDB.draw_pill(self, sp_pill2, Color("#D97706"), Color("#FFFFFF"), 1, 8)
			draw_string(GameDB.font_num, Vector2(sp_pill2.position.x, sp_pill2.position.y + 13.0), "-%d" % spend_amt, HORIZONTAL_ALIGNMENT_CENTER, 30.0, 11, Color("#FFFFFF"))

		# 底部深色属性产能盒：6 项属性全部严格显示纯粹属性点（体质不再错误叠加实验价值！）
		var prod_box := Rect2(trect.position.x + 5.0, trect.end.y - 29.0, trect.size.x - 10.0, 24.0)
		GameDB.draw_pill(self, prod_box, Color("#1D222D"), Color("#3D485C"), 1, 6)
		var sign_s := ("+%d" % aval) if aval >= 0 else str(aval)
		draw_string(GameDB.font_bold, Vector2(prod_box.position.x + 6.0, prod_box.position.y + 16.8), GameDB.attr_label(akey), HORIZONTAL_ALIGNMENT_LEFT, 36.0, 12, Color("#CBD5E1"))
		draw_string(GameDB.font_num, Vector2(prod_box.end.x - 44.0, prod_box.position.y + 17.5), sign_s, HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 14, Color("#FCA5A5") if aval < 0 else (Color("#FDE047") if col_i == 0 else Color("#93C5FD")))

	y += vault_h + gap_step

	# 下舱：【机会 · 线索 · 隐患】
	var field_h := 99.0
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
		var ic_sz2 := 23.0 + pop_v2 * 5.0
		if r_icon2 != null:
			draw_texture_rect(r_icon2, Rect2(frect.position.x + 7.0, frect.position.y + 5.5, ic_sz2, ic_sz2), false)
		draw_string(GameDB.font_num, Vector2(frect.position.x + 34.0, frect.position.y + 26.0), str(rval2), HORIZONTAL_ALIGNMENT_RIGHT, frect.size.x - 41.0, 22, GameDB.COL_INK)
		draw_string(GameDB.font_bold, Vector2(frect.position.x + 8.0, frect.position.y + 43.5), GameDB.res_label(rkey2), HORIZONTAL_ALIGNMENT_LEFT, 54.0, 12, GameDB.COL_MUTED)

		if actionable2:
			var dc := GameDB.res_color(rkey2)
			dc.a = 0.55 + 0.45 * sin(_pulse_time * 5.2)
			draw_circle(Vector2(frect.end.x - 13.0, frect.position.y + 39.5), 4.5, dc)

		var prod_box2 := Rect2(frect.position.x + 5.0, frect.end.y - 27.0, frect.size.x - 10.0, 22.0)
		GameDB.draw_pill(self, prod_box2, Color("#1D222D"), Color("#3D485C"), 1, 6)
		var sign_s2 := ("+%d" % aval2) if aval2 >= 0 else str(aval2)
		draw_string(GameDB.font_bold, Vector2(prod_box2.position.x + 6.0, prod_box2.position.y + 15.8), GameDB.attr_label(akey2), HORIZONTAL_ALIGNMENT_LEFT, 36.0, 12, Color("#CBD5E1"))
		draw_string(GameDB.font_num, Vector2(prod_box2.end.x - 44.0, prod_box2.position.y + 16.5), sign_s2, HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 13, Color("#FCA5A5") if aval2 < 0 else Color("#93C5FD"))

	y += field_h + gap_step

	# 5. 升级版 12 枚标志矩阵（6×2，带原生中文名 + 高对比图标 + 点击锁定高亮手牌）
	var tag_counts: Dictionary = _compute_live_tag_counts()
	var tag_disc := _compute_tag_discounts()
	var cols := 6
	var cell_w := (w - 20.0) / float(cols)
	var cell_h := 46.5
	var tag_row_gap := 5.0
	for idx in range(GameDB.TAG_ORDER.size()):
		var tkey: String = GameDB.TAG_ORDER[idx]
		var cnt := int(tag_counts.get(tkey, 0))
		var d_val := int(tag_disc.get(tkey, 0))
		var cx := 10.0 + float(idx % cols) * cell_w
		var cy := y + float(idx / cols) * (cell_h + tag_row_gap)
		var crect := Rect2(cx + 1.5, cy, cell_w - 3.0, cell_h)
		_tag_rects[tkey] = crect

		var active_tag := cnt > 0 or d_val > 0
		var is_sel_filter := selected_tag_filter == tkey
		var is_hov_tag := _hover_tag_key == tkey
		var t_col := GameDB.tag_color(tkey)

		var c_bg := Color("#FFFFFF") if active_tag else Color(0.93, 0.95, 0.97, 0.78)
		if is_sel_filter:
			c_bg = t_col.lerp(Color("#FFFFFF"), 0.80)
		elif is_hov_tag:
			c_bg = t_col.lerp(Color("#FFFFFF"), 0.90)

		var c_bd := Color("#CBD5E1")
		if is_sel_filter:
			c_bd = t_col
		elif is_hov_tag:
			c_bd = t_col.lightened(0.10)
		elif d_val > 0:
			c_bd = Color("#10B981")
		elif active_tag:
			c_bd = t_col.lerp(Color("#94A3B8"), 0.45)

		if is_sel_filter:
			GameDB.draw_pill(self, Rect2(crect.position - Vector2(2, 2), crect.size + Vector2(4, 4)), Color(t_col.r, t_col.g, t_col.b, 0.25 + 0.15 * pulse_pay), Color(0, 0, 0, 0), 0, 10)
		GameDB.draw_pill(self, crect, c_bg, c_bd, 2 if (is_sel_filter or is_hov_tag) else 1, 8)

		var t_tex := GameDB.get_tag_icon(tkey)
		var modulate_c := Color(1, 1, 1, 1.0) if (active_tag or is_sel_filter or is_hov_tag) else Color(1, 1, 1, 0.62)
		var ic_sz_t := 21.0
		var ic_x := crect.position.x + (5.0 if cnt > 0 else (crect.size.x - ic_sz_t) * 0.5)
		var ic_y := crect.position.y + 4.5
		if tkey == "psy" or tkey == "trust":
			GameDB.draw_octagon_badge(self, Rect2(ic_x - 1.5, ic_y - 1.5, ic_sz_t + 3.0, ic_sz_t + 3.0), Color("#291F0E") if active_tag else Color("#FEF3C7"), Color("#D97706"), 1.2)
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(ic_x, ic_y, ic_sz_t, ic_sz_t), false, modulate_c)
		if cnt > 0:
			draw_string(GameDB.font_num, Vector2(crect.position.x + 27.5, crect.position.y + 20.5), str(cnt), HORIZONTAL_ALIGNMENT_CENTER, crect.size.x - 28.5, 14, GameDB.COL_INK)
		var short_lbl := GameDB.tag_label(tkey)
		var lbl_col := t_col.darkened(0.25) if (active_tag or is_sel_filter) else Color("#475569")
		draw_string(GameDB.font_bold, Vector2(crect.position.x, crect.end.y - 5.5), short_lbl, HORIZONTAL_ALIGNMENT_CENTER, crect.size.x, 10, lbl_col)

		if d_val > 0:
			var dbadge := Rect2(crect.end.x - 22.0, crect.position.y - 4.0, 22.0, 15.0)
			GameDB.draw_octagon_badge(self, dbadge, Color("#059669"), Color("#A7F3D0"), 1.0)
			draw_string(GameDB.font_num, Vector2(dbadge.position.x, dbadge.position.y + 11.5), "-%d" % d_val, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 10, Color("#FFFFFF"))

	y += cell_h * 2.0 + tag_row_gap + gap_step

	# 6. 底部【个人已打出卡牌：绿牌 · 蓝牌 · 红牌】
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

	if _tooltip_overlay != null:
		_tooltip_overlay.queue_redraw()


func _draw_tooltip_overlay() -> void:
	if _hover_tooltip_title.is_empty() or _tooltip_overlay == null:
		return
	var box_w := 356.0
	var inner_w := box_w - 32.0
	var raw_lines := _hover_tooltip_body.split("\n")
	var paragraphs: Array[TextParagraph] = []
	var body_h := 0.0
	for i in range(raw_lines.size()):
		var ln := String(raw_lines[i]).strip_edges()
		if ln.is_empty():
			continue
		var tp := TextParagraph.new()
		tp.width = inner_w
		tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		tp.add_string(ln, GameDB.font_sans, 14)
		paragraphs.append(tp)
		body_h += tp.get_size().y + (6.0 if i + 1 < raw_lines.size() else 0.0)

	var box_h := 46.0 + body_h + 14.0
	var desired_global := global_position + _hover_pos + Vector2(22.0, 6.0)
	var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1920.0, 1080.0)
	if vp_sz.x < 100.0:
		vp_sz = Vector2(1920.0, 1080.0)
	var gx := clampf(desired_global.x, 12.0, vp_sz.x - box_w - 16.0)
	var gy := clampf(desired_global.y, 12.0, vp_sz.y - box_h - 16.0)
	var local_pt := Vector2(gx, gy) - global_position
	var r := Rect2(local_pt, Vector2(box_w, box_h))

	GameDB.draw_panel_pod(_tooltip_overlay, r, Color("#131720", 0.98), _hover_tooltip_accent, 12, 18, 0.48, 2)
	_tooltip_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 16.0, r.position.y + 28.0), _hover_tooltip_title, HORIZONTAL_ALIGNMENT_LEFT, inner_w, 16, _hover_tooltip_accent.lightened(0.22))
	_tooltip_overlay.draw_line(Vector2(r.position.x + 14.0, r.position.y + 37.0), Vector2(r.end.x - 14.0, r.position.y + 37.0), Color("#2E384B"), 1.0)

	var py := r.position.y + 44.0
	for tp_item in paragraphs:
		tp_item.draw(_tooltip_overlay.get_canvas_item(), Vector2(r.position.x + 16.0, py), Color("#F1F5F9"))
		py += tp_item.get_size().y + 6.0
