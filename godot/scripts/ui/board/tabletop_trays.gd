extends RefCounted

## 牌桌原位非遮挡交互浮层集合（彻底告别全屏黑罩遮死牌桌）
## 包含：
##   1. AutonomyPopover（点击或拖拽筹码到话事人/地点卡垫时在旁侧浮出的极简行动气泡）
##   2. FloatingPaymentBar（出牌混合抵扣调节条，悬浮于手牌弧上方）
##   3. ClinicalPromptTray（晨间轮抽、晨间买牌、看牌顶、弃牌、二选一等半透原位托盘，不挡左侧HUD与顶栏）
##   4. MilestonesAndArchiveDrawer（里程碑宣告、奖项资助与已出牌/弃牌查阅抽屉）

class AutonomyPopover extends Control:
	signal visit_requested(panel_id: String, pay_mode: String)
	signal build_seat_requested(panel_id: String)
	signal closed()

	var panel_id: String = ""
	var info: Dictionary = {}
	var _box_rect: Rect2 = Rect2()
	var _btn_rects: Dictionary = {}
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 140
		visible = false

	func open_near(p_id: String, target_rect: Rect2, action_info: Dictionary) -> void:
		panel_id = p_id
		info = action_info
		var bw := 328.0
		var bh := 214.0
		var bx := target_rect.end.x + 10.0
		if bx + bw > 1500.0:
			bx = target_rect.position.x - bw - 10.0
		var by := clampf(target_rect.position.y - 12.0, 82.0, 740.0 - bh)
		_box_rect = Rect2(bx, by, bw, bh)
		visible = true
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			for k in _btn_rects.keys():
				if _btn_rects[k].has_point(mpos):
					hk = String(k)
					break
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			if not _box_rect.has_point(mpos):
				visible = false
				closed.emit()
				return
			for k in _btn_rects.keys():
				if _btn_rects[k].has_point(mpos):
					match String(k):
						"visit_opp":
							if bool(info.get("can_visit_opp", false)):
								Sfx.play_button()
								visible = false
								visit_requested.emit(panel_id, "opp")
							else:
								Sfx.play_error()
						"visit_trust":
							if bool(info.get("can_visit_trust", false)):
								Sfx.play_button()
								visible = false
								visit_requested.emit(panel_id, "trust")
							else:
								Sfx.play_error()
						"seat":
							if bool(info.get("can_build_seat", false)):
								Sfx.play_stamp()
								visible = false
								build_seat_requested.emit(panel_id)
							else:
								Sfx.play_error()
						"close":
							visible = false
							closed.emit()
					return

	func _draw() -> void:
		_btn_rects.clear()
		var r := _box_rect
		draw_rect(Rect2(r.position.x + 4, r.position.y + 6, r.size.x, r.size.y), Color(0.03, 0.07, 0.11, 0.28), true)
		draw_rect(r, GameDB.COL_PORCELAIN, true)
		draw_rect(r, Color("#2bb7b0"), false, 1.8)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 38), GameDB.COL_SLATE_DARK, true)

		var pname := String(info.get("name", panel_id))
		draw_string(GameDB.font_bold, Vector2(r.position.x + 14, r.position.y + 25), pname + " · 行动指令", HORIZONTAL_ALIGNMENT_LEFT, 240, 15, Color("#f8fafc"))
		var close_r := Rect2(r.end.x - 34, r.position.y + 6, 26, 26)
		_btn_rects["close"] = close_r
		draw_string(GameDB.font_bold, Vector2(close_r.position.x + 7, close_r.position.y + 19), "✕", HORIZONTAL_ALIGNMENT_LEFT, 20, 14, Color("#94a3b8"))

		var y := r.position.y + 46.0
		var v_reward := String(info.get("visit_reward_text", ""))
		draw_string(GameDB.font_sans, Vector2(r.position.x + 12, y + 14), "本次访问收益：" + v_reward, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 12, GameDB.COL_TEAL_PRIMARY)
		y += 22.0

		var can_opp := bool(info.get("can_visit_opp", false))
		var b_opp := Rect2(r.position.x + 12, y, (r.size.x - 30) * 0.5, 42)
		_btn_rects["visit_opp"] = b_opp
		draw_rect(b_opp, (Color("#159e9a") if _hover_k == "visit_opp" else GameDB.COL_TEAL_PRIMARY) if can_opp else Color("#dbe3ea"), true)
		draw_string(GameDB.font_bold, Vector2(b_opp.position.x, b_opp.position.y + 26), "花 1 机会外出", HORIZONTAL_ALIGNMENT_CENTER, b_opp.size.x, 13, Color("#ffffff") if can_opp else Color("#64748b"))

		var is_person := String(info.get("category", "person")) == "person"
		var can_tr := bool(info.get("can_visit_trust", false))
		var tr_cost := int(info.get("visit_trust_cost", 3))
		var b_tr := Rect2(b_opp.end.x + 6, y, (r.size.x - 30) * 0.5, 42)
		_btn_rects["visit_trust"] = b_tr
		draw_rect(b_tr, (Color("#0891b2") if _hover_k == "visit_trust" else Color("#0e7490")) if can_tr else Color("#dbe3ea"), true)
		var tr_lbl := ("花 %d 信任交谈" % tr_cost) if is_person else "仅限机会探访"
		draw_string(GameDB.font_bold, Vector2(b_tr.position.x, b_tr.position.y + 26), tr_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_tr.size.x, 13, Color("#ffffff") if can_tr else Color("#64748b"))

		y += 54.0
		var seat_rw := String(info.get("seat_reward_text", ""))
		draw_string(GameDB.font_sans, Vector2(r.position.x + 12, y + 12), "建立常驻奖励：" + seat_rw, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, 12, GameDB.COL_TEXT)
		y += 20.0

		var can_seat := bool(info.get("can_build_seat", false))
		var seat_lbl := String(info.get("seat_button_label", "建立常驻关系"))
		var b_seat := Rect2(r.position.x + 12, y, r.size.x - 24, 42)
		_btn_rects["seat"] = b_seat
		draw_rect(b_seat, (Color("#2563eb") if _hover_k == "seat" else Color("#1d4ed8")) if can_seat else Color("#dbe3ea"), true)
		draw_string(GameDB.font_bold, Vector2(b_seat.position.x, b_seat.position.y + 26), seat_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_seat.size.x, 13, Color("#ffffff") if can_seat else Color("#64748b"))


class FloatingPaymentBar extends Control:
	signal payment_adjusted(psy_units: int, trust_units: int)
	signal confirm_play(card_id: String, plan: Dictionary)
	signal cancel_play()

	var card_id: String = ""
	var card_name: String = ""
	var max_psy: int = 0
	var max_trust: int = 0
	var psy_rate: int = 2
	var trust_rate: int = 3
	var cur_plan: Dictionary = {"stamina": 0, "psy": 0, "trust": 0, "valid": true}
	var _btn_rects: Dictionary = {}
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 135
		visible = false

	func open_for_card(cid: String, cname: String, play_check: Dictionary, plan: Dictionary) -> void:
		card_id = cid
		card_name = cname
		max_psy = int(play_check.get("max_psy", 0))
		max_trust = int(play_check.get("max_trust", 0))
		psy_rate = int(play_check.get("psy_rate", 2))
		trust_rate = int(play_check.get("trust_rate", 3))
		cur_plan = plan
		position = Vector2(556, 594)
		size = Vector2(780, 68)
		visible = true
		queue_redraw()

	func update_plan(plan: Dictionary) -> void:
		cur_plan = plan
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			for k in _btn_rects.keys():
				if _btn_rects[k].has_point(mpos):
					hk = String(k)
					break
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			for k in _btn_rects.keys():
				if _btn_rects[k].has_point(mpos):
					var p_u := int(cur_plan.get("psy", 0))
					var t_u := int(cur_plan.get("trust", 0))
					match String(k):
						"psy_minus":
							if p_u > 0:
								Sfx.play_chip_clink(0)
								payment_adjusted.emit(p_u - 1, t_u)
						"psy_plus":
							if p_u < max_psy:
								Sfx.play_chip_clink(1)
								payment_adjusted.emit(p_u + 1, t_u)
						"trust_minus":
							if t_u > 0:
								Sfx.play_chip_clink(0)
								payment_adjusted.emit(p_u, t_u - 1)
						"trust_plus":
							if t_u < max_trust:
								Sfx.play_chip_clink(1)
								payment_adjusted.emit(p_u, t_u + 1)
						"play":
							if bool(cur_plan.get("valid", false)):
								visible = false
								confirm_play.emit(card_id, cur_plan.duplicate())
							else:
								Sfx.play_error()
						"cancel":
							Sfx.play_button()
							visible = false
							cancel_play.emit()
					return

	func _draw() -> void:
		_btn_rects.clear()
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(3, 5, size.x, size.y), Color(0.03, 0.06, 0.10, 0.30), true)
		draw_rect(r, Color("#0f1e28"), true)
		draw_rect(r, Color("#2dd4bf"), false, 1.8)

		var sta := int(cur_plan.get("stamina", 0))
		var psy_u := int(cur_plan.get("psy", 0))
		var tr_u := int(cur_plan.get("trust", 0))
		var valid := bool(cur_plan.get("valid", false))

		draw_string(GameDB.font_bold, Vector2(16, 27), "准备打出：《%s》" % card_name, HORIZONTAL_ALIGNMENT_LEFT, 230, 14, Color("#f8fafc"))
		draw_string(GameDB.font_sans, Vector2(16, 49), "实付体力 %d" % sta, HORIZONTAL_ALIGNMENT_LEFT, 160, 14, Color("#fbbf24"))

		var x := 230.0
		if max_psy > 0:
			x = _draw_stepper(x, "psy", "异能(-%d)" % psy_rate, psy_u, max_psy)
		if max_trust > 0:
			x = _draw_stepper(x, "trust", "信任(-%d)" % trust_rate, tr_u, max_trust)

		var play_r := Rect2(size.x - 194, 13, 108, 42)
		var cancel_r := Rect2(size.x - 78, 13, 64, 42)
		_btn_rects["play"] = play_r
		_btn_rects["cancel"] = cancel_r

		draw_rect(play_r, (Color("#159e9a") if _hover_k == "play" else GameDB.COL_TEAL_PRIMARY) if valid else Color("#475569"), true)
		draw_string(GameDB.font_bold, Vector2(play_r.position.x, play_r.position.y + 27), "确认打出", HORIZONTAL_ALIGNMENT_CENTER, 108, 14, Color("#ffffff"))

		draw_rect(cancel_r, Color("#334155") if _hover_k == "cancel" else Color("#1e293b"), true)
		draw_string(GameDB.font_sans, Vector2(cancel_r.position.x, cancel_r.position.y + 27), "取消", HORIZONTAL_ALIGNMENT_CENTER, 64, 13, Color("#cbd5e1"))

	func _draw_stepper(sx: float, prefix: String, lbl: String, val: int, max_v: int) -> float:
		var ic := GameDB.get_res_icon(prefix)
		if ic != null:
			draw_texture_rect(ic, Rect2(sx, 22, 22, 22), false)
		draw_string(GameDB.font_sans, Vector2(sx + 25, 38), lbl, HORIZONTAL_ALIGNMENT_LEFT, 74, 12, Color("#cbd5e1"))
		var m_r := Rect2(sx + 98, 19, 26, 28)
		var p_r := Rect2(sx + 154, 19, 26, 28)
		_btn_rects[prefix + "_minus"] = m_r
		_btn_rects[prefix + "_plus"] = p_r
		draw_rect(m_r, Color("#243b4a"), true)
		draw_string(GameDB.font_bold, Vector2(m_r.position.x, m_r.position.y + 20), "-", HORIZONTAL_ALIGNMENT_CENTER, 26, 16, Color("#ffffff") if val > 0 else Color("#64748b"))
		draw_string(GameDB.font_num, Vector2(sx + 124, 39), str(val), HORIZONTAL_ALIGNMENT_CENTER, 30, 15, Color("#5eead4"))
		draw_rect(p_r, Color("#243b4a"), true)
		draw_string(GameDB.font_bold, Vector2(p_r.position.x, p_r.position.y + 20), "+", HORIZONTAL_ALIGNMENT_CENTER, 26, 16, Color("#ffffff") if val < max_v else Color("#64748b"))
		return sx + 194.0


class ClinicalPromptTray extends Control:
	signal morning_draft_submitted(card_id: String)
	signal morning_buy_submitted(card_ids: Array)
	signal prompt_resolved(payload: Dictionary)

	var mode: String = "" # "morning_draft" | "morning_buy" | "choose_effect" | "card_pick"
	var title_text: String = ""
	var subtitle_text: String = ""
	var candidate_cards: Array = []
	var options_list: Array = []
	var multi_select: bool = false
	var required_count: int = 1
	var allow_zero: bool = false
	var cost_per_card: int = 0
	var available_stamina: int = 999
	var prompt_kind: String = ""

	var selected_ids: Array = []
	var _card_rects: Dictionary = {}
	var _opt_rects: Dictionary = {}
	var _submit_rect: Rect2 = Rect2()
	var _collapse_rect: Rect2 = Rect2()
	var _minimized: bool = false
	var _hover_id: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 130
		visible = false

	func open_morning_draft(player_name: String, pack_cards: Array) -> void:
		mode = "morning_draft"
		_minimized = false
		title_text = "晨间传阅轮抽 · %s" % player_name
		subtitle_text = "从当前传阅包扣留 1 张候选牌，其余传给对手（点击右上可折叠查看底层地图）"
		candidate_cards = pack_cards
		multi_select = false
		required_count = 1
		allow_zero = false
		cost_per_card = 0
		selected_ids = [String(pack_cards[0]["id"])] if not pack_cards.is_empty() else []
		_layout_tray()

	func open_morning_buy(player_name: String, drawn_cards: Array, cur_stamina: int, buy_cost: int) -> void:
		mode = "morning_buy"
		_minimized = false
		title_text = "晨间查房买牌 · %s" % player_name
		subtitle_text = "每买留 1 张消耗 %d 体力（当前可用体力 %d），未勾选卡牌归入弃牌堆" % [buy_cost, cur_stamina]
		candidate_cards = drawn_cards
		multi_select = true
		required_count = 0
		allow_zero = true
		cost_per_card = buy_cost
		available_stamina = cur_stamina
		selected_ids.clear()
		_layout_tray()

	func open_prompt(prompt: Dictionary, cur_player: Dictionary) -> void:
		_minimized = false
		prompt_kind = String(prompt.get("kind", ""))
		selected_ids.clear()
		candidate_cards.clear()
		options_list.clear()
		cost_per_card = 0
		available_stamina = int(cur_player.get("resources", {}).get("stamina", 0))
		var src := String(prompt.get("sourceLabel", "效果结算"))

		match prompt_kind:
			"choose_effect":
				mode = "choose_effect"
				title_text = "%s · 请选择一项执行" % src
				subtitle_text = "点击下方任一分支立即生效"
				options_list = prompt.get("options", [])
			"discard_hand":
				mode = "card_pick"
				var cnt := int(prompt.get("count", 1))
				title_text = "%s · 请选择舍弃 %d 张手牌" % [src, cnt]
				subtitle_text = "勾选 %d 张手牌后点击确认" % cnt
				for cid in cur_player.get("hand", []):
					if GameDB.cards_by_id.has(String(cid)):
						candidate_cards.append(GameDB.cards_by_id[String(cid)])
				multi_select = cnt > 1
				required_count = mini(cnt, candidate_cards.size())
				allow_zero = false
			"salvage_discard", "peek_two_pick_one":
				mode = "card_pick"
				title_text = "%s · 请挑选 1 张卡牌收入手牌" % src
				subtitle_text = "其余未选卡牌归入弃牌堆"
				for cid in prompt.get("candidateCardIds", []):
					if GameDB.cards_by_id.has(String(cid)):
						candidate_cards.append(GameDB.cards_by_id[String(cid)])
				multi_select = false
				required_count = mini(1, candidate_cards.size())
				allow_zero = candidate_cards.is_empty()
				if not candidate_cards.is_empty():
					selected_ids = [String(candidate_cards[0]["id"])]
			"peek_buy_top":
				mode = "card_pick"
				var bcost := int(GameDB.balance.get("cardBuyCost", 3))
				title_text = "%s · 检视牌堆顶卡牌" % src
				subtitle_text = "可花 %d 体力买留，或不勾选免费将其置入弃牌堆" % bcost
				var top_id := String(prompt.get("cardId", ""))
				var top_ids: Array = prompt.get("candidateCardIds", [top_id] if not top_id.is_empty() else [])
				for cid in top_ids:
					if GameDB.cards_by_id.has(String(cid)):
						candidate_cards.append(GameDB.cards_by_id[String(cid)])
				multi_select = true
				required_count = 0
				allow_zero = true
				cost_per_card = bcost
			"place_item_token":
				mode = "card_pick"
				title_text = "%s · 请选择一张在场物品牌放置标记" % src
				subtitle_text = "点击目标物品牌后确认"
				for cid in prompt.get("candidateCardIds", []):
					if GameDB.cards_by_id.has(String(cid)):
						candidate_cards.append(GameDB.cards_by_id[String(cid)])
				multi_select = false
				required_count = mini(1, candidate_cards.size())
				allow_zero = false
				if not candidate_cards.is_empty():
					selected_ids = [String(candidate_cards[0]["id"])]
			"free_relation":
				mode = "choose_effect"
				title_text = "%s · 请选择免费建立常驻的目标面板" % src
				subtitle_text = "直接入驻并立即领取永久奖励（也可直接点击牌桌上发光的话事人或地点卡槽）"
				for pid in prompt.get("candidatePanelIds", prompt.get("valid_panel_ids", [])):
					var pdef: Dictionary = GameDB.panels_by_id.get(String(pid), {})
					options_list.append({"id": String(pid), "label": String(pdef.get("name", pid))})
			"choose_burst_amount":
				mode = "choose_effect"
				var b_res := String(prompt.get("resource", "psy"))
				var b_min := int(prompt.get("min", 1))
				var b_max := int(prompt.get("max", 1))
				var sta_per := int(prompt.get("stamina_per_unit", 2))
				var bonus_at := int(prompt.get("bonus_draw_at_least", 0))
				var r_lbl := GameDB.res_label(b_res)
				title_text = "%s · 请选择本次消耗的%s数量" % [src, r_lbl]
				subtitle_text = "每消耗 1 点%s立即换取 %d 点体力" % [r_lbl, sta_per]
				for amt in range(b_min, b_max + 1):
					var desc := "消耗 %d 点%s → 换取 %d 点体力" % [amt, r_lbl, amt * sta_per]
					if bonus_at > 0 and amt >= bonus_at:
						desc += "（额外摸 1 张牌）"
					options_list.append({"id": str(amt), "label": desc})

		_layout_tray()

	func _layout_tray() -> void:
		position = Vector2(388, 396 if not _minimized else 704)
		size = Vector2(1112, 366 if not _minimized else 52)
		visible = true
		queue_redraw()

	func _can_submit() -> bool:
		if mode == "choose_effect":
			return false
		if cost_per_card > 0 and selected_ids.size() * cost_per_card > available_stamina:
			return false
		if allow_zero:
			return true
		return selected_ids.size() == required_count

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var h := ""
			if _collapse_rect.has_point(mpos): h = "collapse"
			elif _submit_rect.has_point(mpos): h = "submit"
			else:
				for k in _card_rects.keys():
					if _card_rects[k].has_point(mpos): h = "c:" + k
				for k in _opt_rects.keys():
					if _opt_rects[k].has_point(mpos): h = "o:" + k
			if h != _hover_id:
				_hover_id = h
				if h.begins_with("c:"):
					Sfx.play_card_hover()
				queue_redraw()

		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			if _collapse_rect.has_point(mpos):
				Sfx.play_button()
				_minimized = not _minimized
				_layout_tray()
				return
			if _minimized:
				return

			for k in _opt_rects.keys():
				if _opt_rects[k].has_point(mpos):
					Sfx.play_button()
					visible = false
					if prompt_kind == "free_relation":
						prompt_resolved.emit({"panelId": String(k)})
					elif prompt_kind == "choose_burst_amount":
						prompt_resolved.emit({"amount": int(k)})
					else:
						prompt_resolved.emit({"optionId": String(k)})
					return

			for k in _card_rects.keys():
				if _card_rects[k].has_point(mpos):
					var cid := String(k)
					Sfx.play_card_hover()
					if multi_select:
						if selected_ids.has(cid):
							selected_ids.erase(cid)
						else:
							if required_count > 0 and selected_ids.size() >= required_count:
								selected_ids.pop_front()
							if cost_per_card == 0 or (selected_ids.size() + 1) * cost_per_card <= available_stamina:
								selected_ids.append(cid)
							else:
								Sfx.play_error()
					else:
						selected_ids = [cid]
					queue_redraw()
					return

			if _submit_rect.has_point(mpos):
				if not _can_submit():
					Sfx.play_error()
					return
				Sfx.play_stamp()
				visible = false
				if mode == "morning_draft":
					morning_draft_submitted.emit(String(selected_ids[0]))
				elif mode == "morning_buy":
					morning_buy_submitted.emit(selected_ids.duplicate())
				else:
					match prompt_kind:
						"discard_hand":
							prompt_resolved.emit({"cardIds": selected_ids.duplicate()})
						"salvage_discard", "peek_two_pick_one", "place_item_token":
							prompt_resolved.emit({"cardId": String(selected_ids[0]) if not selected_ids.is_empty() else ""})
						"peek_buy_top":
							prompt_resolved.emit({"buy": not selected_ids.is_empty(), "cardIds": selected_ids.duplicate()})

	func _draw() -> void:
		_card_rects.clear()
		_opt_rects.clear()
		var w := size.x
		var h := size.y

		draw_rect(Rect2(4, 6, w, h), Color(0.03, 0.07, 0.11, 0.28), true)
		draw_rect(Rect2(0, 0, w, h), Color(0.95, 0.97, 0.99, 0.96), true)
		draw_rect(Rect2(0, 0, w, h), Color("#2bb7b0"), false, 2.0)
		draw_rect(Rect2(0, 0, w, 48), GameDB.COL_SLATE_DARK, true)

		draw_string(GameDB.font_bold, Vector2(18, 31), title_text, HORIZONTAL_ALIGNMENT_LEFT, w - 220, 16, Color("#f8fafc"))
		_collapse_rect = Rect2(w - 156, 9, 142, 30)
		draw_rect(_collapse_rect, Color("#1e3545") if _hover_id != "collapse" else GameDB.COL_TEAL_PRIMARY, true)
		draw_string(GameDB.font_bold, Vector2(_collapse_rect.position.x, _collapse_rect.position.y + 20), "展开选牌托盘 ▲" if _minimized else "折叠看底层版图 ▼", HORIZONTAL_ALIGNMENT_CENTER, 142, 12, Color("#ffffff"))

		if _minimized:
			return

		draw_string(GameDB.font_sans, Vector2(18, 72), subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, w - 260, 13, GameDB.COL_TEXT)

		if mode == "choose_effect":
			var oy := 96.0
			for opt in options_list:
				var oid := String(opt.get("id", ""))
				var olbl := String(opt.get("label", opt.get("text", oid)))
				var orect := Rect2(24, oy, w - 48, 52)
				_opt_rects[oid] = orect
				var ohov := _hover_id == ("o:" + oid)
				draw_rect(orect, Color("#e4f5f4") if ohov else Color("#ffffff"), true)
				draw_rect(orect, GameDB.COL_TEAL_PRIMARY if ohov else Color("#b8cbd8"), false, 1.8 if ohov else 1.1)
				draw_string(GameDB.font_bold, Vector2(orect.position.x + 18, orect.position.y + 32), "▸  " + olbl, HORIZONTAL_ALIGNMENT_LEFT, orect.size.x - 36, 15, GameDB.COL_INK)
				oy += 62.0
			return

		# 绘制候选卡牌横排
		var cnt := candidate_cards.size()
		if cnt > 0:
			var cw := minf(204.0, (w - 36.0 - 12.0 * float(maxi(0, cnt - 1))) / float(cnt))
			var ch := 218.0
			var total_w := float(cnt) * cw + float(maxi(0, cnt - 1)) * 12.0
			var sx := (w - total_w) * 0.5
			for i in range(cnt):
				var c: Dictionary = candidate_cards[i]
				var cid := String(c["id"])
				var cr := Rect2(sx + float(i) * (cw + 12.0), 84.0, cw, ch)
				_card_rects[cid] = cr
				var sel := selected_ids.has(cid)
				var hov := _hover_id == ("c:" + cid)
				if sel or hov:
					cr.position.y -= 6.0
				_draw_mini_card(cr, c, sel, hov)

		var ok := _can_submit()
		_submit_rect = Rect2((w - 280.0) * 0.5, h - 52.0, 280.0, 42.0)
		var btn_txt := "确认选择"
		if mode == "morning_buy":
			btn_txt = ("花 %d 体力买留 %d 张" % [selected_ids.size() * cost_per_card, selected_ids.size()]) if not selected_ids.is_empty() else "一张不买 · 直接进入白昼"
		elif prompt_kind == "peek_buy_top":
			btn_txt = ("花 %d 体力买下" % cost_per_card) if not selected_ids.is_empty() else "不买 · 弃置此牌"

		draw_rect(_submit_rect, (Color("#159e9a") if _hover_id == "submit" else GameDB.COL_TEAL_PRIMARY) if ok else Color("#94a3b8"), true)
		draw_string(GameDB.font_bold, Vector2(_submit_rect.position.x, _submit_rect.position.y + 27), btn_txt, HORIZONTAL_ALIGNMENT_CENTER, 280, 14, Color("#ffffff"))

	func _draw_mini_card(r: Rect2, c: Dictionary, sel: bool, hov: bool) -> void:
		draw_rect(r, Color("#e8f8f6") if sel else Color("#ffffff"), true)
		var hc := GameDB.COL_GREEN_CARD
		match String(c.get("type", "green")):
			"blue": hc = GameDB.COL_BLUE_CARD
			"red": hc = GameDB.COL_RED_CARD
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 30), hc, true)
		draw_rect(r, Color("#0d9488") if sel else (Color("#38bdf8") if hov else Color("#cbd5e1")), false, 2.4 if sel else 1.2)

		var pl := GameDB.get_icon("plate_stamina_gold")
		if pl != null:
			draw_texture_rect(pl, Rect2(r.position.x + 5, r.position.y + 3, 24, 24), false)
		var cs := str(int(c.get("cost", 0)))
		var csw := GameDB.font_num.get_string_size(cs, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
		draw_string(GameDB.font_num, Vector2(r.position.x + 17.0 - csw * 0.5, r.position.y + 20), cs, HORIZONTAL_ALIGNMENT_LEFT, 22, 12, GameDB.COL_INK)
		draw_string(GameDB.font_bold, Vector2(r.position.x + 33, r.position.y + 20), ("✓ " if sel else "") + String(c.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 76, 13, Color("#ffffff"))

		var tags: Array = c.get("tags", [])
		var tx := r.end.x - 5.0
		for tv in tags:
			tx -= 18.0
			var tic := GameDB.get_tag_icon(String(tv))
			if tic != null:
				draw_texture_rect(tic, Rect2(tx, r.position.y + 6, 18, 18), false)
			tx -= 2.0

		var ui_t: Dictionary = c.get("uiText", {})
		var lines: Array[String] = []
		if not String(ui_t.get("reqText", "")).is_empty():
			lines.append("条件：" + String(ui_t["reqText"]))
		if not String(ui_t.get("immediateText", "")).is_empty():
			lines.append(String(ui_t["immediateText"]))
		if not String(ui_t.get("blueActionText", "")).is_empty():
			lines.append("行动：" + String(ui_t["blueActionText"]))
		if not String(ui_t.get("passiveText", "")).is_empty():
			var p_str := String(ui_t["passiveText"]).trim_prefix("被动：")
			lines.append("常驻：" + p_str)
		if not String(ui_t.get("vpText", "")).is_empty():
			lines.append("终局分：" + String(ui_t["vpText"]))
		var tp := TextParagraph.new()
		tp.width = r.size.x - 16.0
		tp.max_lines_visible = 7
		tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tp.add_string("\n".join(lines), GameDB.font_sans, 12)
		tp.draw(get_canvas_item(), Vector2(r.position.x + 8, r.position.y + 38), GameDB.COL_TEXT)


class MilestonesAndArchiveDrawer extends Control:
	signal milestone_claim_requested(milestone_id: String)
	signal award_fund_requested(award_id: String)

	var tab: String = "milestones" # "milestones" | "played" | "discard"
	var milestones_data: Array = []
	var awards_data: Array = []
	var played_cards: Array = []
	var discard_cards: Array = []
	var _action_rects: Dictionary = {}
	var _tab_rects: Dictionary = {}
	var _close_rect: Rect2 = Rect2()
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 165
		visible = false

	func open_drawer(which_tab: String, ms: Array, aws: Array, p_cards: Array, d_cards: Array) -> void:
		tab = which_tab
		milestones_data = ms
		awards_data = aws
		played_cards = p_cards
		discard_cards = d_cards
		visible = true
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			if _close_rect.has_point(mpos): hk = "close"
			else:
				for k in _tab_rects.keys():
					if _tab_rects[k].has_point(mpos): hk = "t:" + k
				for k in _action_rects.keys():
					if _action_rects[k].has_point(mpos): hk = "a:" + k
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()

		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			var box := Rect2(260, 86, 1400, 880)
			if _close_rect.has_point(mpos) or not box.has_point(mpos):
				Sfx.play_button()
				visible = false
				return
			for k in _tab_rects.keys():
				if _tab_rects[k].has_point(mpos):
					Sfx.play_button()
					tab = String(k)
					queue_redraw()
					return
			for k in _action_rects.keys():
				if _action_rects[k].has_point(mpos):
					var parts := String(k).split(":")
					if parts[0] == "ms":
						visible = false
						milestone_claim_requested.emit(parts[1])
					elif parts[0] == "aw":
						visible = false
						award_fund_requested.emit(parts[1])
					return

	func _draw() -> void:
		_action_rects.clear()
		_tab_rects.clear()
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.04, 0.08, 0.12, 0.62), true)
		var box := Rect2(260, 86, 1400, 880)
		draw_rect(box, GameDB.COL_PORCELAIN, true)
		draw_rect(box, Color("#2bb7b0"), false, 2.0)
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 58), GameDB.COL_SLATE_DARK, true)

		var tabs := [
			{"k": "milestones", "l": "里程碑与终局奖项"},
			{"k": "played", "l": "我方已打出卡牌 (%d)" % played_cards.size()},
			{"k": "discard", "l": "公共弃牌堆 (%d)" % discard_cards.size()}
		]
		var tx := box.position.x + 24.0
		for tb in tabs:
			var tk := String(tb["k"])
			var tl := String(tb["l"])
			var tw := GameDB.font_bold.get_string_size(tl, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x + 32.0
			var tr := Rect2(tx, box.position.y + 11, tw, 36)
			_tab_rects[tk] = tr
			draw_rect(tr, GameDB.COL_TEAL_PRIMARY if tab == tk else Color("#192c38"), true)
			draw_string(GameDB.font_bold, Vector2(tx + 16, tr.position.y + 24), tl, HORIZONTAL_ALIGNMENT_LEFT, tw, 14, Color("#ffffff"))
			tx += tw + 10.0

		_close_rect = Rect2(box.end.x - 98, box.position.y + 11, 76, 36)
		draw_rect(_close_rect, Color("#be344b") if _hover_k == "close" else Color("#243948"), true)
		draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 24), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 76, 14, Color("#ffffff"))

		if tab == "milestones":
			_draw_ms_and_awards(box)
		else:
			_draw_card_grid(box, played_cards if tab == "played" else discard_cards)

	const METRIC_LABELS := {
		"lit_nodes": "已点亮地图节点",
		"truth_tags": "在场真相标志",
		"autonomy_seats": "外围常驻席位",
		"in_play_cards": "在场绿蓝牌总数",
		"bond_value": "当前羁绊值",
		"sanity_value": "当前理智值",
		"sub_resources_stock": "五种副资源总数",
		"exp_value": "当前实验价值",
		"settled_events": "已结算事件牌数",
		"algebraic_attributes": "六门属性总和",
		"inner_lit_nodes": "中环与中枢节点",
		"item_outside_tags": "物品与外界标志数"
	}

	func _draw_ms_and_awards(box: Rect2) -> void:
		var y := box.position.y + 78.0
		draw_string(GameDB.font_bold, Vector2(box.position.x + 28, y + 16), "本局里程碑（全场共限宣告 3 项，每项耗 8 体力，终局每项 4 分）", HORIZONTAL_ALIGNMENT_LEFT, 680, 16, GameDB.COL_INK)
		y += 30.0
		var cols := 3
		var cw := (box.size.x - 56.0 - 16.0 * 2.0) / 3.0
		for i in range(milestones_data.size()):
			var m: Dictionary = milestones_data[i]
			var mid := String(m.get("id", ""))
			var rx := box.position.x + 28.0 + float(i % cols) * (cw + 16.0)
			var ry := y + float(i / cols) * 116.0
			var mr := Rect2(rx, ry, cw, 104)
			draw_rect(mr, Color("#ffffff"), true)
			var owner_s := String(m.get("claimed_by", ""))
			var can_c := bool(m.get("can_claim", false))
			draw_rect(mr, Color("#0ea5e9") if not owner_s.is_empty() else (Color("#10b981") if can_c else Color("#cbd5e1")), false, 1.8 if (can_c or not owner_s.is_empty()) else 1.0)
			draw_string(GameDB.font_bold, Vector2(rx + 14, ry + 28), String(m.get("name", mid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 120, 16, GameDB.COL_INK)
			var m_lbl := String(METRIC_LABELS.get(String(m.get("metric", "")), "当前进度"))
			var m_desc := "%s：%d / %d" % [m_lbl, int(m.get("current", 0)), int(m.get("target", 1))]
			draw_string(GameDB.font_sans, Vector2(rx + 14, ry + 54), m_desc, HORIZONTAL_ALIGNMENT_LEFT, cw - 28, 13, GameDB.COL_TEXT)
			if not owner_s.is_empty():
				draw_string(GameDB.font_bold, Vector2(mr.end.x - 108, ry + 28), "已由 %s 夺取" % owner_s.to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, 96, 12, Color("#0284c7"))
			elif can_c:
				var brect := Rect2(mr.end.x - 118, ry + 62, 104, 32)
				_action_rects["ms:" + mid] = brect
				draw_rect(brect, GameDB.COL_TEAL_PRIMARY, true)
				draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 21), "8体力宣告", HORIZONTAL_ALIGNMENT_CENTER, 104, 13, Color("#ffffff"))

		y += ceil(float(maxi(1, milestones_data.size())) / 3.0) * 116.0 + 26.0
		draw_string(GameDB.font_bold, Vector2(box.position.x + 28, y + 16), "本局终局奖项（全场共限开启 3 项，阶梯费用 6 / 12 / 18 体力，终局第一名获 4 分）", HORIZONTAL_ALIGNMENT_LEFT, 760, 16, GameDB.COL_INK)
		y += 30.0
		for i in range(awards_data.size()):
			var a: Dictionary = awards_data[i]
			var aid := String(a.get("id", ""))
			var rx := box.position.x + 28.0 + float(i % cols) * (cw + 16.0)
			var ry := y + float(i / cols) * 116.0
			var ar := Rect2(rx, ry, cw, 104)
			draw_rect(ar, Color("#ffffff"), true)
			var f_by := String(a.get("funded_by", ""))
			var can_f := bool(a.get("can_fund", false))
			var f_cost := int(a.get("next_cost", 6))
			draw_rect(ar, Color("#f59e0b") if not f_by.is_empty() else Color("#cbd5e1"), false, 1.8 if not f_by.is_empty() else 1.0)
			draw_string(GameDB.font_bold, Vector2(rx + 14, ry + 28), String(a.get("name", aid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 120, 16, GameDB.COL_INK)
			var a_lbl := String(METRIC_LABELS.get(String(a.get("metric", "")), ""))
			var a_desc := (a_lbl + " · " if not a_lbl.is_empty() else "") + String(a.get("desc", "当前数值：%d" % int(a.get("current", 0))))
			draw_string(GameDB.font_sans, Vector2(rx + 14, ry + 54), a_desc, HORIZONTAL_ALIGNMENT_LEFT, cw - 28, 13, GameDB.COL_TEXT)
			if not f_by.is_empty():
				draw_string(GameDB.font_bold, Vector2(ar.end.x - 108, ry + 28), "已开启资助", HORIZONTAL_ALIGNMENT_RIGHT, 96, 12, Color("#d97706"))
			elif can_f:
				var brect2 := Rect2(ar.end.x - 126, ry + 62, 112, 32)
				_action_rects["aw:" + aid] = brect2
				draw_rect(brect2, Color("#d97706"), true)
				draw_string(GameDB.font_bold, Vector2(brect2.position.x, brect2.position.y + 21), "%d体力开启" % f_cost, HORIZONTAL_ALIGNMENT_CENTER, 112, 13, Color("#ffffff"))

	func _draw_card_grid(box: Rect2, list: Array) -> void:
		if list.is_empty():
			draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), "当前区域暂无卡牌记录", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, GameDB.COL_MUTED)
			return
		var cols := 6
		var cw := (box.size.x - 56.0 - 12.0 * 5.0) / 6.0
		var ch := 180.0
		for i in range(mini(24, list.size())):
			var cid := String(list[i]) if typeof(list[i]) != TYPE_DICTIONARY else String(list[i].get("id", ""))
			var c: Dictionary = GameDB.cards_by_id.get(cid, {})
			if c.is_empty():
				continue
			var cx := box.position.x + 28.0 + float(i % cols) * (cw + 12.0)
			var cy := box.position.y + 76.0 + float(i / cols) * (ch + 12.0)
			var r := Rect2(cx, cy, cw, ch)
			draw_rect(r, Color("#ffffff"), true)
			var hc := GameDB.COL_GREEN_CARD
			match String(c.get("type", "green")):
				"blue": hc = GameDB.COL_BLUE_CARD
				"red": hc = GameDB.COL_RED_CARD
			draw_rect(Rect2(cx, cy, cw, 28), hc, true)
			draw_rect(r, Color("#cbd5e1"), false, 1.0)
			draw_string(GameDB.font_bold, Vector2(cx + 10, cy + 19), String(c.get("name", cid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 20, 13, Color("#ffffff"))
			var ui_t: Dictionary = c.get("uiText", {})
			var body := String(ui_t.get("immediateText", ""))
			if not String(ui_t.get("blueActionText", "")).is_empty():
				body += ("\n" if not body.is_empty() else "") + "行动：" + String(ui_t["blueActionText"])
			if not String(ui_t.get("passiveText", "")).is_empty():
				body += ("\n" if not body.is_empty() else "") + "常驻：" + String(ui_t["passiveText"])
			var tp := TextParagraph.new()
			tp.width = cw - 16.0
			tp.max_lines_visible = 6
			tp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tp.add_string(body, GameDB.font_sans, 12)
			tp.draw(get_canvas_item(), Vector2(cx + 8, cy + 36), GameDB.COL_TEXT)
