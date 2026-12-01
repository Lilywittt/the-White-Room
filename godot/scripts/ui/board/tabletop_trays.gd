extends RefCounted

## 牌桌原位非遮挡圆角交互浮层集合
## 全部卡牌选配与查阅统一实例化真实 PhysicalCard 节点，彻底杜绝空白矩形占位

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
		var bw := 340.0
		var bh := 224.0
		var bx := target_rect.end.x + 12.0
		if bx + bw > 1540.0:
			bx = target_rect.position.x - bw - 12.0
		var by := clampf(target_rect.position.y - 12.0, 78.0, 740.0 - bh)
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
		GameDB.draw_panel_pod(self, r, GameDB.COL_PORCELAIN, Color("#2dd4bf"), 14, 18, 0.36, 2)

		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = Color("#0d1821")
		head_sb.corner_radius_top_left = 14
		head_sb.corner_radius_top_right = 14
		head_sb.border_width_bottom = 2
		head_sb.border_color = Color("#2bb7b0")
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, Rect2(r.position.x, r.position.y, r.size.x, 42))

		var pname := String(info.get("name", panel_id))
		draw_string(GameDB.font_bold, Vector2(r.position.x + 16, r.position.y + 27), pname, HORIZONTAL_ALIGNMENT_LEFT, 260, 15, Color("#f8fafc"))
		var close_r := Rect2(r.end.x - 36, r.position.y + 8, 26, 26)
		_btn_rects["close"] = close_r
		GameDB.draw_pill(self, close_r, Color("#1e3242") if _hover_k != "close" else Color("#be344b"), Color(0, 0, 0, 0), 0, 8)
		draw_string(GameDB.font_bold, Vector2(close_r.position.x, close_r.position.y + 18), "✕", HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color("#ffffff"))

		var y := r.position.y + 52.0
		var v_reward := String(info.get("visit_reward_text", ""))
		draw_string(GameDB.font_sans, Vector2(r.position.x + 14, y + 13), "本次接触收获：" + v_reward, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, 12, GameDB.COL_TEAL_PRIMARY)
		y += 22.0

		var can_opp := bool(info.get("can_visit_opp", false))
		var b_opp := Rect2(r.position.x + 14, y, (r.size.x - 34) * 0.5, 42)
		_btn_rects["visit_opp"] = b_opp
		GameDB.draw_pill(self, b_opp, (Color("#159e9a") if _hover_k == "visit_opp" else GameDB.COL_TEAL_PRIMARY) if can_opp else Color("#dde6ee"), Color(0, 0, 0, 0), 0, 10)
		draw_string(GameDB.font_bold, Vector2(b_opp.position.x, b_opp.position.y + 26), "趁机会前往", HORIZONTAL_ALIGNMENT_CENTER, b_opp.size.x, 13, Color("#ffffff") if can_opp else Color("#64748b"))

		var is_person := String(info.get("category", "person")) == "person"
		var can_tr := bool(info.get("can_visit_trust", false))
		var tr_cost := int(info.get("visit_trust_cost", 3))
		var b_tr := Rect2(b_opp.end.x + 6, y, (r.size.x - 34) * 0.5, 42)
		_btn_rects["visit_trust"] = b_tr
		GameDB.draw_pill(self, b_tr, (Color("#0891b2") if _hover_k == "visit_trust" else Color("#0e7490")) if can_tr else Color("#dde6ee"), Color(0, 0, 0, 0), 0, 10)
		var tr_lbl := ("花 %d 信任交谈" % tr_cost) if is_person else "仅限趁机会前往"
		draw_string(GameDB.font_bold, Vector2(b_tr.position.x, b_tr.position.y + 26), tr_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_tr.size.x, 13, Color("#ffffff") if can_tr else Color("#64748b"))

		y += 54.0
		var seat_rw := String(info.get("seat_reward_text", ""))
		draw_string(GameDB.font_sans, Vector2(r.position.x + 14, y + 12), "熟络后永久获得：" + seat_rw, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, 12, GameDB.COL_TEXT)
		y += 20.0

		var can_seat := bool(info.get("can_build_seat", false))
		var seat_lbl := String(info.get("seat_button_label", "建立常驻关系"))
		var b_seat := Rect2(r.position.x + 14, y, r.size.x - 28, 42)
		_btn_rects["seat"] = b_seat
		GameDB.draw_pill(self, b_seat, (Color("#2563eb") if _hover_k == "seat" else Color("#1d4ed8")) if can_seat else Color("#dde6ee"), Color(0, 0, 0, 0), 0, 10)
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
		z_index = 152
		visible = false

	func open_for_card(cid: String, cname: String, play_check: Dictionary, plan: Dictionary) -> void:
		card_id = cid
		card_name = cname
		max_psy = int(play_check.get("max_psy", 0))
		max_trust = int(play_check.get("max_trust", 0))
		psy_rate = int(play_check.get("psy_rate", 2))
		trust_rate = int(play_check.get("trust_rate", 3))
		cur_plan = plan
		var has_mixed := (max_psy > 0 or max_trust > 0)
		var bar_w := 796.0 if has_mixed else 468.0
		position = Vector2((1920.0 - bar_w) * 0.5, 626.0)
		size = Vector2(bar_w, 58.0)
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
		GameDB.draw_panel_pod(self, r, Color(0.05, 0.11, 0.16, 0.96), Color("#2dd4bf"), 16, 18, 0.42, 2)

		var p_dict: Dictionary = cur_plan.get("plan", cur_plan)
		var sta := int(p_dict.get("stamina", cur_plan.get("stamina", 0)))
		var psy_u := int(p_dict.get("psy", cur_plan.get("psy", 0)))
		var tr_u := int(p_dict.get("trust", cur_plan.get("trust", 0)))
		var valid := bool(cur_plan.get("valid", true))

		draw_string(GameDB.font_bold, Vector2(20, 24), "《%s》" % card_name, HORIZONTAL_ALIGNMENT_LEFT, 220, 15, Color("#f8fafc"))
		draw_string(GameDB.font_sans, Vector2(20, 44), "实付体力 %d  ·  再点卡牌即出" % sta if (max_psy == 0 and max_trust == 0) else ("实付体力 %d" % sta), HORIZONTAL_ALIGNMENT_LEFT, 260, 12, Color("#fde047"))

		var x := 224.0
		if max_psy > 0:
			x = _draw_stepper(x, "psy", "异能(-%d)" % psy_rate, psy_u, max_psy)
		if max_trust > 0:
			x = _draw_stepper(x, "trust", "信任(-%d)" % trust_rate, tr_u, max_trust)

		var play_r := Rect2(size.x - 188, 9, 108, 40)
		var cancel_r := Rect2(size.x - 72, 9, 58, 40)
		_btn_rects["play"] = play_r
		_btn_rects["cancel"] = cancel_r

		GameDB.draw_pill(self, play_r, (Color("#159e9a") if _hover_k == "play" else GameDB.COL_TEAL_PRIMARY) if valid else Color("#475569"), Color("#5eead4") if valid else Color(0, 0, 0, 0), 1, 10)
		draw_string(GameDB.font_bold, Vector2(play_r.position.x, play_r.position.y + 25), "确认打出", HORIZONTAL_ALIGNMENT_CENTER, 108, 14, Color("#ffffff"))

		GameDB.draw_pill(self, cancel_r, Color("#334155") if _hover_k == "cancel" else Color("#1e2d3b"), Color("#475569"), 1, 10)
		draw_string(GameDB.font_sans, Vector2(cancel_r.position.x, cancel_r.position.y + 25), "取消", HORIZONTAL_ALIGNMENT_CENTER, 58, 13, Color("#cbd5e1"))

	func _draw_stepper(sx: float, prefix: String, lbl: String, val: int, max_v: int) -> float:
		var ic := GameDB.get_res_icon(prefix)
		if ic != null:
			draw_texture_rect(ic, Rect2(sx, 19, 20, 20), false)
		draw_string(GameDB.font_sans, Vector2(sx + 24, 34), lbl, HORIZONTAL_ALIGNMENT_LEFT, 72, 12, Color("#cbd5e1"))
		var m_r := Rect2(sx + 94, 15, 28, 28)
		var p_r := Rect2(sx + 152, 15, 28, 28)
		_btn_rects[prefix + "_minus"] = m_r
		_btn_rects[prefix + "_plus"] = p_r
		GameDB.draw_pill(self, m_r, Color("#243b4a"), Color("#3b586e"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(m_r.position.x, m_r.position.y + 19), "-", HORIZONTAL_ALIGNMENT_CENTER, 28, 16, Color("#ffffff") if val > 0 else Color("#64748b"))
		draw_string(GameDB.font_num, Vector2(sx + 122, 35), str(val), HORIZONTAL_ALIGNMENT_CENTER, 30, 15, Color("#5eead4"))
		GameDB.draw_pill(self, p_r, Color("#243b4a"), Color("#3b586e"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(p_r.position.x, p_r.position.y + 19), "+", HORIZONTAL_ALIGNMENT_CENTER, 28, 16, Color("#ffffff") if val < max_v else Color("#64748b"))
		return sx + 192.0


class ClinicalPromptTray extends Control:
	signal morning_draft_submitted(card_id: String)
	signal morning_buy_submitted(card_ids: Array)
	signal prompt_resolved(payload: Dictionary)

	var mode: String = ""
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
	var _card_nodes: Array[PhysicalCard] = []
	var _opt_rects: Dictionary = {}
	var _submit_rect: Rect2 = Rect2()
	var _collapse_rect: Rect2 = Rect2()
	var _minimized: bool = false
	var _hover_id: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false
		z_index = 135
		visible = false

	func open_morning_draft(player_name: String, pack_cards: Array) -> void:
		mode = "morning_draft"
		_minimized = false
		title_text = "清晨查房 · 传阅记忆（%s）" % player_name
		subtitle_text = "留下 1 张记忆牌，其余传给同院病友"
		candidate_cards = pack_cards
		options_list.clear()
		multi_select = false
		required_count = 1
		allow_zero = false
		cost_per_card = 0
		selected_ids = [String(pack_cards[0]["id"])] if not pack_cards.is_empty() else []
		_layout_tray()

	func open_morning_buy(player_name: String, drawn_cards: Array, cur_stamina: int, buy_cost: int) -> void:
		mode = "morning_buy"
		_minimized = false
		title_text = "清晨查房 · 整理思绪（%s）" % player_name
		subtitle_text = "每留下 1 张记忆消耗 %d 体力（当前体力 %d），未留下的暂归遗忘" % [buy_cost, cur_stamina]
		candidate_cards = drawn_cards
		options_list.clear()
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
				subtitle_text = "点击下方任一选项立即生效"
				options_list = prompt.get("options", [])
			"discard_hand":
				mode = "card_pick"
				var cnt := int(prompt.get("count", 1))
				title_text = "%s · 请选择舍弃 %d 张手牌" % [src, cnt]
				subtitle_text = "点击勾选 %d 张手牌后点击下方确认" % cnt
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
				title_text = "%s · 查看牌堆顶记忆" % src
				subtitle_text = "可花 %d 体力将其留下，或不选任其遗忘" % bcost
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
				subtitle_text = "直接入驻并立即领取常驻奖励（也可直接点击牌桌上发光的话事人或地点卡槽）"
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

	func _clear_cards() -> void:
		for c in _card_nodes:
			if is_instance_valid(c):
				c.queue_free()
		_card_nodes.clear()

	func _layout_tray() -> void:
		_clear_cards()
		position = Vector2(390, 250 if not _minimized else 666)
		size = Vector2(1140, 464 if not _minimized else 52)
		visible = true

		if not _minimized and mode != "choose_effect" and not candidate_cards.is_empty():
			var cnt := candidate_cards.size()
			var base_w := 188.0
			var base_h := 268.0
			var sc := minf(1.0, (size.x - 56.0 - 14.0 * float(maxi(0, cnt - 1))) / (base_w * float(cnt)))
			sc = clampf(sc, 0.56, 1.0)
			var cw := base_w * sc
			var gap := 14.0 * sc
			var total_w := cw * float(cnt) + gap * float(maxi(0, cnt - 1))
			var sx := (size.x - total_w) * 0.5
			var sy := 96.0 + (276.0 - base_h * sc) * 0.5

			for i in range(cnt):
				var cdef: Dictionary = candidate_cards[i]
				var cid := String(cdef.get("id", ""))
				var is_sel := selected_ids.has(cid)
				var pcard := PhysicalCard.new()
				add_child(pcard)
				pcard.setup_card(cdef, {
					"playable": true,
					"selected": is_sel,
					"show_quote": false
				})
				pcard.pivot_offset = Vector2.ZERO
				pcard.scale = Vector2(sc, sc)
				var rest_y := sy - (10.0 if is_sel else 0.0)
				pcard.position = Vector2(sx + float(i) * (cw + gap), rest_y)

				var cap_id := cid
				var cap_sc := sc
				var cap_y := rest_y
				pcard.card_pressed.connect(func(_id: String):
					_on_tray_card_clicked(cap_id)
				)
				pcard.mouse_entered.connect(func():
					Sfx.play_card_hover(0.05)
					pcard.z_index = 40
					var tw := pcard.create_tween()
					tw.tween_property(pcard, "scale", Vector2(minf(1.08, cap_sc * 1.12), minf(1.08, cap_sc * 1.12)), 0.10)
				)
				pcard.mouse_exited.connect(func():
					pcard.z_index = 0
					var tw := pcard.create_tween()
					tw.tween_property(pcard, "scale", Vector2(cap_sc, cap_sc), 0.12)
					pcard.position.y = cap_y
				)
				_card_nodes.append(pcard)

		queue_redraw()

	func _on_tray_card_clicked(cid: String) -> void:
		Sfx.play_button()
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
		_layout_tray()

	func is_minimized() -> bool:
		return _minimized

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
			if _collapse_rect.has_point(mpos):
				h = "collapse"
			elif _submit_rect.has_point(mpos):
				h = "submit"
			else:
				for k in _opt_rects.keys():
					if _opt_rects[k].has_point(mpos):
						h = "o:" + k
			if h != _hover_id:
				_hover_id = h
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
					_clear_cards()
					visible = false
					if prompt_kind == "free_relation":
						prompt_resolved.emit({"panelId": String(k)})
					elif prompt_kind == "choose_burst_amount":
						prompt_resolved.emit({"amount": int(k)})
					else:
						prompt_resolved.emit({"optionId": String(k)})
					return

			if _submit_rect.has_point(mpos):
				if not _can_submit():
					Sfx.play_error()
					return
				Sfx.play_stamp()
				_clear_cards()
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
		_opt_rects.clear()
		var w := size.x
		var h := size.y

		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), Color(0.06, 0.12, 0.17, 0.95), Color("#2dd4bf"), 16, 24, 0.48, 2)

		draw_string(GameDB.font_bold, Vector2(22, 32), title_text, HORIZONTAL_ALIGNMENT_LEFT, w - 220, 17, Color("#f8fafc"))
		_collapse_rect = Rect2(w - 146, 10, 128, 32)
		GameDB.draw_pill(self, _collapse_rect, Color("#1b3344") if _hover_id != "collapse" else GameDB.COL_TEAL_PRIMARY, Color("#3b5c73"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_collapse_rect.position.x, _collapse_rect.position.y + 21), "返回选牌 ▲" if _minimized else "查看桌面 ▼", HORIZONTAL_ALIGNMENT_CENTER, 128, 12, Color("#ffffff"))

		if _minimized:
			return

		draw_line(Vector2(20, 48), Vector2(w - 20, 48), Color("#213b4d"), 1.0)
		draw_string(GameDB.font_sans, Vector2(22, 74), subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, w - 44, 13, Color("#99f6e4"))

		if mode == "choose_effect":
			var oy := 98.0
			for opt in options_list:
				var oid := String(opt.get("id", ""))
				var olbl := String(opt.get("label", opt.get("text", oid)))
				var orect := Rect2(28, oy, w - 56, 54)
				_opt_rects[oid] = orect
				var ohov := _hover_id == ("o:" + oid)
				GameDB.draw_pill(self, orect, Color("#134e4a") if ohov else Color("#122432"), Color("#2dd4bf") if ohov else Color("#2d4a5e"), 2 if ohov else 1, 12)
				draw_string(GameDB.font_bold, Vector2(orect.position.x + 20, orect.position.y + 33), "▸  " + olbl, HORIZONTAL_ALIGNMENT_LEFT, orect.size.x - 40, 15, Color("#f8fafc"))
				oy += 64.0
			return

		var ok := _can_submit()
		_submit_rect = Rect2((w - 310.0) * 0.5, h - 58.0, 310.0, 44.0)
		var btn_txt := "确认"
		if mode == "morning_buy":
			btn_txt = ("花 %d 体力留下 %d 张" % [selected_ids.size() * cost_per_card, selected_ids.size()]) if not selected_ids.is_empty() else "不留下 · 开始白昼"
		elif prompt_kind == "peek_buy_top":
			btn_txt = ("花 %d 体力留下" % cost_per_card) if not selected_ids.is_empty() else "任其遗忘"

		GameDB.draw_pill(self, _submit_rect, (Color("#159e9a") if _hover_id == "submit" else GameDB.COL_TEAL_PRIMARY) if ok else Color("#334155"), Color("#5eead4") if ok else Color(0, 0, 0, 0), 1, 12)
		draw_string(GameDB.font_bold, Vector2(_submit_rect.position.x, _submit_rect.position.y + 28), btn_txt, HORIZONTAL_ALIGNMENT_CENTER, 310, 15, Color("#ffffff"))


class MilestonesAndArchiveDrawer extends Control:
	signal milestone_claim_requested(milestone_id: String)
	signal award_fund_requested(award_id: String)

	var tab: String = "milestones" # "milestones" | "played" | "discard" | "logs"
	var milestones_data: Array = []
	var awards_data: Array = []
	var played_cards: Array = []
	var discard_cards: Array = []
	var logs_data: Array = []
	var card_page: int = 0

	var _card_nodes: Array[PhysicalCard] = []
	var _action_rects: Dictionary = {}
	var _tab_rects: Dictionary = {}
	var _page_rects: Dictionary = {}
	var _close_rect: Rect2 = Rect2()
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 175
		visible = false

	func open_drawer(which_tab: String, ms: Array, aws: Array, p_cards: Array, d_cards: Array, logs: Array = []) -> void:
		tab = which_tab
		milestones_data = ms
		awards_data = aws
		played_cards = p_cards
		discard_cards = d_cards
		logs_data = logs
		card_page = 0
		visible = true
		_rebuild_archive_cards()
		queue_redraw()

	func _clear_cards() -> void:
		for c in _card_nodes:
			if is_instance_valid(c):
				c.queue_free()
		_card_nodes.clear()

	func _rebuild_archive_cards() -> void:
		_clear_cards()
		if not visible or (tab != "played" and tab != "discard"):
			return
		var src_list: Array = played_cards if tab == "played" else discard_cards
		if src_list.is_empty():
			return

		var per_page := 12
		var total_pages := maxi(1, int(ceil(float(src_list.size()) / float(per_page))))
		card_page = clampi(card_page, 0, total_pages - 1)
		var start_idx := card_page * per_page
		var end_idx := mini(src_list.size(), start_idx + per_page)

		var cols := 6
		var sc := 0.95
		var cw := 188.0 * sc
		var ch := 268.0 * sc
		var gx := 24.0
		var gy := 22.0
		var total_w := float(cols) * cw + float(cols - 1) * gx
		var sx := 260.0 + (1400.0 - total_w) * 0.5
		var sy := 180.0

		for idx in range(start_idx, end_idx):
			var local_i := idx - start_idx
			var raw = src_list[idx]
			var cid := String(raw) if typeof(raw) != TYPE_DICTIONARY else String(raw.get("id", ""))
			var cdef: Dictionary = GameDB.cards_by_id.get(cid, {})
			if cdef.is_empty():
				continue
			var pcard := PhysicalCard.new()
			add_child(pcard)
			pcard.setup_card(cdef, {"playable": true, "show_quote": false})
			pcard.pivot_offset = Vector2.ZERO
			pcard.scale = Vector2(sc, sc)
			pcard.position = Vector2(sx + float(local_i % cols) * (cw + gx), sy + float(local_i / cols) * (ch + gy))
			pcard.mouse_entered.connect(func():
				pcard.z_index = 40
				pcard.set_state_info({"playable": true, "show_quote": true})
				var tw := pcard.create_tween()
				tw.tween_property(pcard, "scale", Vector2(1.10, 1.10), 0.10)
			)
			pcard.mouse_exited.connect(func():
				pcard.z_index = 0
				pcard.set_state_info({"playable": true, "show_quote": false})
				var tw := pcard.create_tween()
				tw.tween_property(pcard, "scale", Vector2(sc, sc), 0.12)
			)
			_card_nodes.append(pcard)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			if _close_rect.has_point(mpos):
				hk = "close"
			else:
				for k in _tab_rects.keys():
					if _tab_rects[k].has_point(mpos):
						hk = "t:" + k
				for k in _action_rects.keys():
					if _action_rects[k].has_point(mpos):
						hk = "a:" + k
				for k in _page_rects.keys():
					if _page_rects[k].has_point(mpos):
						hk = "p:" + k
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()

		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			var box := Rect2(260, 86, 1400, 888)
			if _close_rect.has_point(mpos) or not box.has_point(mpos):
				Sfx.play_button()
				_clear_cards()
				visible = false
				return
			for k in _tab_rects.keys():
				if _tab_rects[k].has_point(mpos):
					Sfx.play_button()
					tab = String(k)
					card_page = 0
					_rebuild_archive_cards()
					queue_redraw()
					return
			for pk in _page_rects.keys():
				if _page_rects[pk].has_point(mpos):
					Sfx.play_button()
					card_page += (-1 if String(pk) == "prev" else 1)
					_rebuild_archive_cards()
					queue_redraw()
					return
			for k in _action_rects.keys():
				if _action_rects[k].has_point(mpos):
					var parts := String(k).split(":")
					_clear_cards()
					visible = false
					if parts[0] == "ms":
						milestone_claim_requested.emit(parts[1])
					elif parts[0] == "aw":
						award_fund_requested.emit(parts[1])
					return

	func _draw() -> void:
		_action_rects.clear()
		_tab_rects.clear()
		_page_rects.clear()
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.03, 0.06, 0.10, 0.72), true)

		var box := Rect2(260, 86, 1400, 888)
		GameDB.draw_panel_pod(self, box, GameDB.COL_PORCELAIN, Color("#2dd4bf"), 18, 28, 0.50, 2)

		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = Color("#0c1720")
		head_sb.corner_radius_top_left = 18
		head_sb.corner_radius_top_right = 18
		head_sb.border_width_bottom = 2
		head_sb.border_color = Color("#2bb7b0")
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, Rect2(box.position.x, box.position.y, box.size.x, 62))

		var tabs := [
			{"k": "milestones", "l": "里程碑与终局奖项"},
			{"k": "played", "l": "已唤醒记忆 (%d)" % played_cards.size()},
			{"k": "discard", "l": "遗忘弃牌 (%d)" % discard_cards.size()},
			{"k": "logs", "l": "病房记录 (%d)" % logs_data.size()}
		]
		var tx := box.position.x + 24.0
		for tb in tabs:
			var tk := String(tb["k"])
			var tl := String(tb["l"])
			var tw := GameDB.font_bold.get_string_size(tl, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x + 34.0
			var tr := Rect2(tx, box.position.y + 13, tw, 36)
			_tab_rects[tk] = tr
			var sel := (tab == tk)
			GameDB.draw_pill(self, tr, GameDB.COL_TEAL_PRIMARY if sel else Color("#182c3a"), Color("#5eead4") if sel else Color("#2d475a"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(tx, tr.position.y + 24), tl, HORIZONTAL_ALIGNMENT_CENTER, tw, 14, Color("#ffffff"))
			tx += tw + 10.0

		_close_rect = Rect2(box.end.x - 102, box.position.y + 13, 78, 36)
		GameDB.draw_pill(self, _close_rect, Color("#be344b") if _hover_k == "close" else Color("#233949"), Color("#fb7185") if _hover_k == "close" else Color("#385468"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 24), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 78, 14, Color("#ffffff"))

		match tab:
			"milestones":
				_draw_ms_and_awards(box)
			"logs":
				_draw_clinical_logs(box)
			_:
				_draw_card_pagination(box, played_cards if tab == "played" else discard_cards)

	const METRIC_LABELS := {
		"lit_nodes": "已点亮医院房间",
		"truth_tags": "真相印记数",
		"autonomy_seats": "熟络人物与地点",
		"in_play_cards": "已用非事件记忆数",
		"bond_value": "当前羁绊",
		"sanity_value": "当前理智",
		"sub_resources_stock": "体力外五项筹码总数",
		"exp_value": "当前实验价值",
		"settled_events": "已历事件数",
		"algebraic_attributes": "六项属性总和",
		"inner_lit_nodes": "中环与中枢房间数",
		"item_outside_tags": "物品与外界印记数"
	}

	func _draw_ms_and_awards(box: Rect2) -> void:
		var y := box.position.y + 84.0
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32, y + 16), "本局里程碑（全场共限宣告 3 项，每项耗 8 体力，终局每项 +4 分）", HORIZONTAL_ALIGNMENT_LEFT, 740, 16, GameDB.COL_INK)
		y += 32.0
		var cols := 3
		var cw := (box.size.x - 64.0 - 16.0 * 2.0) / 3.0
		for i in range(milestones_data.size()):
			var m: Dictionary = milestones_data[i]
			var mid := String(m.get("id", ""))
			var rx := box.position.x + 32.0 + float(i % cols) * (cw + 16.0)
			var ry := y + float(i / cols) * 118.0
			var mr := Rect2(rx, ry, cw, 106)
			var owner_s := String(m.get("claimed_by", ""))
			var can_c := bool(m.get("can_claim", false))
			var bd := Color("#0ea5e9") if not owner_s.is_empty() else (Color("#10b981") if can_c else Color("#cbd8e4"))
			GameDB.draw_pill(self, mr, Color("#ffffff"), bd, 2 if (can_c or not owner_s.is_empty()) else 1, 12)
			draw_string(GameDB.font_bold, Vector2(rx + 16, ry + 30), String(m.get("name", mid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 124, 16, GameDB.COL_INK)
			var cur_v := int(m.get("current", 0))
			var tgt_v := maxi(1, int(m.get("target", 1)))
			var m_lbl := String(METRIC_LABELS.get(String(m.get("metric", "")), "当前进度"))
			draw_string(GameDB.font_sans, Vector2(rx + 16, ry + 56), "%s：%d / %d" % [m_lbl, cur_v, tgt_v], HORIZONTAL_ALIGNMENT_LEFT, cw - 140, 13, GameDB.COL_TEXT)
			var pbar := Rect2(rx + 16, ry + 76, cw - 156, 6)
			GameDB.draw_pill(self, pbar, Color("#e2eaf2"), Color(0, 0, 0, 0), 0, 3)
			var ratio := clampf(float(cur_v) / float(tgt_v), 0.0, 1.0)
			if ratio > 0.01:
				GameDB.draw_pill(self, Rect2(pbar.position, Vector2(maxf(6.0, pbar.size.x * ratio), 6)), Color("#10b981"), Color(0, 0, 0, 0), 0, 3)

			if not owner_s.is_empty():
				draw_string(GameDB.font_bold, Vector2(mr.end.x - 114, ry + 30), "已由 %s 夺取" % owner_s.to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, 98, 12, Color("#0284c7"))
			elif can_c:
				var brect := Rect2(mr.end.x - 122, ry + 58, 108, 34)
				_action_rects["ms:" + mid] = brect
				GameDB.draw_pill(self, brect, GameDB.COL_TEAL_PRIMARY, Color("#5eead4"), 1, 10)
				draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 22), "8体力宣告", HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#ffffff"))

		y += ceil(float(maxi(1, milestones_data.size())) / 3.0) * 118.0 + 28.0
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32, y + 16), "本局终局奖项（全场共限资助 3 项，阶梯费用 6 / 12 / 18 体力，终局第一名 +4 分）", HORIZONTAL_ALIGNMENT_LEFT, 780, 16, GameDB.COL_INK)
		y += 32.0
		for i in range(awards_data.size()):
			var a: Dictionary = awards_data[i]
			var aid := String(a.get("id", ""))
			var rx := box.position.x + 32.0 + float(i % cols) * (cw + 16.0)
			var ry := y + float(i / cols) * 118.0
			var ar := Rect2(rx, ry, cw, 106)
			var f_by := String(a.get("funded_by", ""))
			var can_f := bool(a.get("can_fund", false))
			var f_cost := int(a.get("next_cost", 6))
			GameDB.draw_pill(self, ar, Color("#ffffff"), Color("#f59e0b") if not f_by.is_empty() else Color("#cbd8e4"), 2 if not f_by.is_empty() else 1, 12)
			draw_string(GameDB.font_bold, Vector2(rx + 16, ry + 30), String(a.get("name", aid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 124, 16, GameDB.COL_INK)
			var a_lbl := String(METRIC_LABELS.get(String(a.get("metric", "")), ""))
			var a_desc := (a_lbl + " · " if not a_lbl.is_empty() else "") + String(a.get("desc", "当前数值：%d" % int(a.get("current", 0))))
			draw_string(GameDB.font_sans, Vector2(rx + 16, ry + 58), a_desc, HORIZONTAL_ALIGNMENT_LEFT, cw - 144, 13, GameDB.COL_TEXT)
			if not f_by.is_empty():
				draw_string(GameDB.font_bold, Vector2(ar.end.x - 114, ry + 30), "已开启资助", HORIZONTAL_ALIGNMENT_RIGHT, 98, 12, Color("#d97706"))
			elif can_f:
				var brect2 := Rect2(ar.end.x - 128, ry + 58, 114, 34)
				_action_rects["aw:" + aid] = brect2
				GameDB.draw_pill(self, brect2, Color("#d97706"), Color("#fde68a"), 1, 10)
				draw_string(GameDB.font_bold, Vector2(brect2.position.x, brect2.position.y + 22), "%d体力资助" % f_cost, HORIZONTAL_ALIGNMENT_CENTER, 114, 13, Color("#ffffff"))

	func _draw_card_pagination(box: Rect2, list: Array) -> void:
		if list.is_empty():
			draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), "当前区域暂无卡牌记录", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, GameDB.COL_MUTED)
			return
		var per_page := 12
		var total_pages := maxi(1, int(ceil(float(list.size()) / float(per_page))))
		if total_pages > 1:
			var prev_r := Rect2(box.get_center().x - 150, box.end.y - 54, 96, 36)
			var next_r := Rect2(box.get_center().x + 54, box.end.y - 54, 96, 36)
			if card_page > 0:
				_page_rects["prev"] = prev_r
			if card_page < total_pages - 1:
				_page_rects["next"] = next_r
			GameDB.draw_pill(self, prev_r, GameDB.COL_SLATE_MID if card_page > 0 else Color("#cbd5e1"), Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(prev_r.position.x, prev_r.position.y + 23), "上一页", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color("#ffffff"))
			draw_string(GameDB.font_num, Vector2(box.get_center().x - 48, box.end.y - 30), "%d / %d" % [card_page + 1, total_pages], HORIZONTAL_ALIGNMENT_CENTER, 96, 15, GameDB.COL_INK)
			GameDB.draw_pill(self, next_r, GameDB.COL_SLATE_MID if card_page < total_pages - 1 else Color("#cbd5e1"), Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(next_r.position.x, next_r.position.y + 23), "下一页", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color("#ffffff"))

	func _draw_clinical_logs(box: Rect2) -> void:
		if logs_data.is_empty():
			draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), "本局尚无临床行动记录", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, GameDB.COL_MUTED)
			return
		var y := box.position.y + 84.0
		var recent_count := mini(18, logs_data.size())
		for idx in range(recent_count):
			var raw_item = logs_data[logs_data.size() - 1 - idx]
			var line_txt := ""
			if typeof(raw_item) == TYPE_DICTIONARY:
				line_txt = "第 %d 天 · %s" % [int(raw_item.get("day", 1)), String(raw_item.get("text", raw_item.get("msg", "")))]
			else:
				line_txt = String(raw_item)
			var row := Rect2(box.position.x + 32, y, box.size.x - 64, 38)
			GameDB.draw_pill(self, row, Color("#ffffff") if idx % 2 == 0 else Color("#eef4f9"), Color("#d6e2ec"), 1, 8)
			draw_string(GameDB.font_sans, Vector2(row.position.x + 16, row.position.y + 24), line_txt, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 32, 13, GameDB.COL_INK if idx == 0 else GameDB.COL_TEXT)
			y += 42.0
