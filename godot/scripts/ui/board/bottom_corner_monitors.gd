extends RefCounted

## 牌桌四角辅助临床监护组件（补齐左下常驻/悬停审阅台、右下实时计分与病历流、外围快捷状态卡）

class LoadoutAndCardInspector extends Control:
	var player_data: Dictionary = {}
	var hovered_card_id: String = ""
	var hovered_card_check: Dictionary = {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func sync_inspector(p_data: Dictionary, hov_cid: String = "", hov_check: Dictionary = {}) -> void:
		player_data = p_data
		hovered_card_id = hov_cid
		hovered_card_check = hov_check
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(3, 5, w, h), Color(0.04, 0.08, 0.12, 0.16), true)
		draw_rect(Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, true)
		draw_rect(Rect2(0, 0, w, h), GameDB.COL_LINE, false, 1.5)
		draw_rect(Rect2(0, 0, w, 36), GameDB.COL_SLATE_DARK, true)
		draw_line(Vector2(0, 36), Vector2(w, 36), Color("#2bb7b0"), 2.0)

		if not hovered_card_id.is_empty() and GameDB.cards_by_id.has(hovered_card_id):
			_draw_hovered_card_detail(w, h, GameDB.cards_by_id[hovered_card_id])
			return

		draw_string(GameDB.font_bold, Vector2(12, 24), "本局角色与天赋常驻速览", HORIZONTAL_ALIGNMENT_LEFT, w - 24, 14, Color("#f8fafc"))
		var y := 46.0
		var role_ids: Array = player_data.get("roleIds", [])
		for rid_v in role_ids:
			var rdef: Dictionary = GameDB.roles_by_id.get(String(rid_v), {})
			if rdef.is_empty():
				continue
			var ui_t: Dictionary = rdef.get("uiText", {})
			draw_string(GameDB.font_bold, Vector2(12, y + 14), "角色 · " + String(rdef.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, w - 24, 13, GameDB.COL_TEAL_PRIMARY)
			y += 18.0
			var desc := String(ui_t.get("passiveText", "")).trim_prefix("被动：")
			if not String(ui_t.get("actionText", "")).is_empty():
				desc += ("\n" if not desc.is_empty() else "") + "每日技能：" + String(ui_t["actionText"])
			var tp := TextParagraph.new()
			tp.width = w - 24.0
			tp.max_lines_visible = 3
			tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tp.add_string(desc, GameDB.font_sans, 12)
			tp.draw(get_canvas_item(), Vector2(12, y), GameDB.COL_TEXT)
			y += tp.get_size().y + 8.0

		var talent_ids: Array = player_data.get("talentIds", [])
		for tid_v in talent_ids:
			if y > h - 38.0:
				break
			var tdef: Dictionary = GameDB.talents_by_id.get(String(tid_v), {})
			if tdef.is_empty():
				continue
			var tui: Dictionary = tdef.get("uiText", {})
			draw_string(GameDB.font_bold, Vector2(12, y + 14), "天赋 · " + String(tdef.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, w - 24, 12, Color("#475569"))
			y += 17.0
			var tp2 := TextParagraph.new()
			tp2.width = w - 24.0
			tp2.max_lines_visible = 2
			tp2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tp2.add_string(String(tui.get("effectText", tui.get("descText", ""))), GameDB.font_sans, 12)
			tp2.draw(get_canvas_item(), Vector2(12, y), GameDB.COL_TEXT)
			y += tp2.get_size().y + 7.0

	func _draw_hovered_card_detail(w: float, h: float, c: Dictionary) -> void:
		var cname := String(c.get("name", ""))
		var ctype := String(c.get("type", "green"))
		var type_lbl := "绿牌 · 即时与常驻产出"
		if ctype == "blue":
			type_lbl = "蓝牌 · 在场主动与联动"
		elif ctype == "red":
			type_lbl = "红牌 · 一次性事件结算"

		draw_string(GameDB.font_bold, Vector2(12, 24), "卡牌审阅 · 《%s》" % cname, HORIZONTAL_ALIGNMENT_LEFT, w - 110, 14, Color("#5eead4"))
		var eff_c := int(hovered_card_check.get("effective_cost", c.get("cost", 0)))
		var base_c := int(c.get("cost", 0))
		var cost_str := ("折后 %d 体力" % eff_c) if eff_c < base_c else ("费用 %d 体力" % base_c)
		draw_string(GameDB.font_bold, Vector2(w - 102, 24), cost_str, HORIZONTAL_ALIGNMENT_RIGHT, 90, 12, Color("#fde68a"))

		var y := 46.0
		draw_string(GameDB.font_sans, Vector2(12, y + 12), type_lbl, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 12, GameDB.COL_MUTED)
		y += 20.0

		var ui_t: Dictionary = c.get("uiText", {})
		var lines: Array[String] = []
		if not String(ui_t.get("reqText", "")).is_empty():
			lines.append("准入条件：" + String(ui_t["reqText"]))
		if not String(ui_t.get("immediateText", "")).is_empty():
			lines.append("打出效果：" + String(ui_t["immediateText"]))
		if not String(ui_t.get("blueActionText", "")).is_empty():
			lines.append("每日主动：" + String(ui_t["blueActionText"]))
		if not String(ui_t.get("passiveText", "")).is_empty():
			lines.append("在场常驻：" + String(ui_t["passiveText"]).trim_prefix("被动："))
		if not String(ui_t.get("vpText", "")).is_empty():
			lines.append("终局计分：" + String(ui_t["vpText"]))
		if not bool(hovered_card_check.get("ok", true)) and not String(hovered_card_check.get("reason", "")).is_empty():
			lines.append("当前受限：" + String(hovered_card_check["reason"]))

		var tp := TextParagraph.new()
		tp.width = w - 24.0
		tp.max_lines_visible = 7
		tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tp.add_string("\n".join(lines), GameDB.font_sans, 12)
		tp.draw(get_canvas_item(), Vector2(12, y), GameDB.COL_INK)
		y += tp.get_size().y + 8.0

		var quote := String(c.get("quote", ""))
		if not quote.is_empty() and y < h - 28.0:
			draw_line(Vector2(12, y), Vector2(w - 12, y), Color("#cbd5e1"), 1.0)
			var tp_q := TextParagraph.new()
			tp_q.width = w - 24.0
			tp_q.max_lines_visible = 2
			tp_q.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tp_q.add_string("「" + quote + "」", GameDB.font_sans, 11)
			tp_q.draw(get_canvas_item(), Vector2(12, y + 6.0), GameDB.COL_MUTED)


class LiveKarmaAndLogMonitor extends Control:
	var mode: String = "solo"
	var p1_score: Dictionary = {}
	var p2_score: Dictionary = {}
	var logs: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func sync_monitor(game_mode: String, all_scores: Array, log_lines: Array) -> void:
		mode = game_mode
		p1_score = {}
		p2_score = {}
		for sc in all_scores:
			if String(sc.get("player_id", "")) == "p1":
				p1_score = sc
			elif String(sc.get("player_id", "")) == "p2":
				p2_score = sc
		logs = log_lines
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(3, 5, w, h), Color(0.04, 0.08, 0.12, 0.16), true)
		draw_rect(Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, true)
		draw_rect(Rect2(0, 0, w, h), GameDB.COL_LINE, false, 1.5)
		draw_rect(Rect2(0, 0, w, 36), GameDB.COL_SLATE_DARK, true)
		draw_line(Vector2(0, 36), Vector2(w, 36), Color("#2bb7b0"), 2.0)

		var total_1 := int(p1_score.get("total_vp", 0))
		draw_string(GameDB.font_bold, Vector2(12, 24), "实时因果力总分监测", HORIZONTAL_ALIGNMENT_LEFT, 200, 14, Color("#f8fafc"))
		if mode == "solo":
			draw_string(GameDB.font_num, Vector2(w - 132, 24), "当前 %d 分" % total_1, HORIZONTAL_ALIGNMENT_RIGHT, 120, 15, Color("#5eead4"))
		else:
			var total_2 := int(p2_score.get("total_vp", 0))
			draw_string(GameDB.font_num, Vector2(w - 176, 24), "我方 %d : %d 对手" % [total_1, total_2], HORIZONTAL_ALIGNMENT_RIGHT, 164, 14, Color("#5eead4"))

		# 五项分源胶囊排布
		var parts := [
			{"l": "实验价值", "v": int(p1_score.get("exp_vp", 0))},
			{"l": "地图节点", "v": int(p1_score.get("map_vp", 0))},
			{"l": "里程碑", "v": int(p1_score.get("milestone_vp", 0))},
			{"l": "奖项", "v": int(p1_score.get("award_vp", 0))},
			{"l": "牌面分", "v": int(p1_score.get("card_vp", 0))}
		]
		var cw := (w - 24.0 - 16.0) / 5.0
		for i in range(parts.size()):
			var rx := 12.0 + float(i) * (cw + 4.0)
			var box := Rect2(rx, 44.0, cw, 46.0)
			draw_rect(box, Color("#ffffff"), true)
			draw_rect(box, Color("#cbd5e1"), false, 1.0)
			draw_string(GameDB.font_sans, Vector2(rx, 60.0), String(parts[i]["l"]), HORIZONTAL_ALIGNMENT_CENTER, cw, 11, GameDB.COL_MUTED)
			draw_string(GameDB.font_num, Vector2(rx, 82.0), str(int(parts[i]["v"])), HORIZONTAL_ALIGNMENT_CENTER, cw, 15, GameDB.COL_INK)

		# 病历记录流
		draw_line(Vector2(12, 98), Vector2(w - 12, 98), Color("#d4dfe8"), 1.0)
		draw_string(GameDB.font_bold, Vector2(12, 115), "圣心医院实时行动记录", HORIZONTAL_ALIGNMENT_LEFT, 160, 12, GameDB.COL_MUTED)
		if mode == "solo":
			draw_string(GameDB.font_sans, Vector2(w - 196, 115), "单人评级 C:55 · B:70 · A:85 · S:100", HORIZONTAL_ALIGNMENT_RIGHT, 184, 11, GameDB.COL_TEAL_PRIMARY)

		var start_idx := maxi(0, logs.size() - 5)
		var ly := 124.0
		for idx in range(logs.size() - 1, start_idx - 1, -1):
			if ly > h - 22.0:
				break
			var line_str := String(logs[idx])
			var is_latest := (idx == logs.size() - 1)
			var tp := TextParagraph.new()
			tp.width = w - 24.0
			tp.max_lines_visible = 2
			tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tp.add_string(("▸ " if is_latest else "· ") + line_str, GameDB.font_bold if is_latest else GameDB.font_sans, 12)
			tp.draw(get_canvas_item(), Vector2(12, ly), GameDB.COL_INK if is_latest else GameDB.COL_TEXT)
			ly += tp.get_size().y + 5.0


class AutonomyQuotaPlaque extends Control:
	signal quick_clue_scout_pressed()
	signal quick_hazard_chaos_pressed()

	var side: String = "left" # "left" | "right"
	var used_today: int = 0
	var daily_limit: int = 2
	var unused_opp: int = 0
	var authority_val: int = 0
	var can_clue_scout: bool = false
	var can_hazard_chaos: bool = false
	var _clue_rect: Rect2 = Rect2()
	var _haz_rect: Rect2 = Rect2()
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func sync_plaque(u_today: int, d_lim: int, opp_cnt: int, auth_v: int, c_scout: bool, c_haz: bool) -> void:
		used_today = u_today
		daily_limit = d_lim
		unused_opp = opp_cnt
		authority_val = auth_v
		can_clue_scout = c_scout
		can_hazard_chaos = c_haz
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if side != "right":
			return
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var h := ""
			if _clue_rect.has_point(mpos): h = "clue"
			elif _haz_rect.has_point(mpos): h = "haz"
			if h != _hover_k:
				_hover_k = h
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			if _clue_rect.has_point(mpos):
				if can_clue_scout:
					Sfx.play_button()
					quick_clue_scout_pressed.emit()
				else:
					Sfx.play_error()
			elif _haz_rect.has_point(mpos):
				if can_hazard_chaos:
					Sfx.play_button()
					quick_hazard_chaos_pressed.emit()
				else:
					Sfx.play_error()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(2, 3, w, h), Color(0.04, 0.08, 0.12, 0.10), true)
		draw_rect(Rect2(0, 0, w, h), Color("#f1f6fa"), true)
		draw_rect(Rect2(0, 0, w, h), Color("#bfd0dc"), false, 1.2)

		if side == "left":
			draw_rect(Rect2(0, 0, w, 26), GameDB.COL_SLATE_MID, true)
			draw_string(GameDB.font_bold, Vector2(10, 18), "今日外出配额", HORIZONTAL_ALIGNMENT_LEFT, 110, 12, Color("#f8fafc"))
			var rem := maxi(0, daily_limit - used_today)
			draw_string(GameDB.font_num, Vector2(w - 64, 18), "剩 %d/%d" % [rem, daily_limit], HORIZONTAL_ALIGNMENT_RIGHT, 56, 12, Color("#5eead4") if rem > 0 else Color("#94a3b8"))
			var tp := TextParagraph.new()
			tp.width = w - 16.0
			tp.add_string("未用完的 %d 点机会将在入夜时等额恢复理智" % unused_opp, GameDB.font_sans, 11)
			tp.draw(get_canvas_item(), Vector2(8, 33), GameDB.COL_TEXT)
		else:
			draw_rect(Rect2(0, 0, w, 26), GameDB.COL_SLATE_MID, true)
			draw_string(GameDB.font_bold, Vector2(10, 18), "门禁与资源直兑", HORIZONTAL_ALIGNMENT_LEFT, 160, 12, Color("#f8fafc"))
			var mid_txt := "中环已免罚" if authority_val >= 3 else "中环越权 -12 理智 (需权限3)"
			var core_txt := "中枢已免罚" if authority_val >= 5 else "中枢越权 -24 理智 (需权限5)"
			draw_string(GameDB.font_sans, Vector2(8, 44), mid_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 11, Color("#059669") if authority_val >= 3 else GameDB.COL_TEXT)
			draw_string(GameDB.font_sans, Vector2(8, 62), core_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 11, Color("#059669") if authority_val >= 5 else GameDB.COL_TEXT)

			_clue_rect = Rect2(8, 76, w - 16, 46)
			draw_rect(_clue_rect, (Color("#0d9488") if _hover_k == "clue" else Color("#059669")) if can_clue_scout else Color("#dfe7ee"), true)
			draw_string(GameDB.font_bold, Vector2(_clue_rect.position.x, _clue_rect.position.y + 20), "花 4 线索点亮房间", HORIZONTAL_ALIGNMENT_CENTER, _clue_rect.size.x, 12, Color("#ffffff") if can_clue_scout else Color("#64748b"))
			draw_string(GameDB.font_sans, Vector2(_clue_rect.position.x, _clue_rect.position.y + 37), "推进 1 格路线 · 价值 +1", HORIZONTAL_ALIGNMENT_CENTER, _clue_rect.size.x, 10, Color("#ccfbf1") if can_clue_scout else Color("#94a3b8"))

			_haz_rect = Rect2(8, 130, w - 16, 46)
			draw_rect(_haz_rect, (Color("#f43f5e") if _hover_k == "haz" else Color("#e11d48")) if can_hazard_chaos else Color("#dfe7ee"), true)
			draw_string(GameDB.font_bold, Vector2(_haz_rect.position.x, _haz_rect.position.y + 20), "花 4 隐患引爆混乱", HORIZONTAL_ALIGNMENT_CENTER, _haz_rect.size.x, 12, Color("#ffffff") if can_hazard_chaos else Color("#64748b"))
			draw_string(GameDB.font_sans, Vector2(_haz_rect.position.x, _haz_rect.position.y + 37), "推进 1 格混乱 · 价值 +1", HORIZONTAL_ALIGNMENT_CENTER, _haz_rect.size.x, 10, Color("#ffe4e6") if can_hazard_chaos else Color("#94a3b8"))
