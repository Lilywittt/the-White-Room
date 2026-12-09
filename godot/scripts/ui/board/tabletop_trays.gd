extends RefCounted

## 牌桌原位非遮挡圆角交互浮层集合 v2.3
## 1. AutonomyPopover：头栏右侧 4 态微章 + 三颗访问钮精简置灰缺口后缀 + 熟悉环境奖励与牌库已空微签
## 2. BatchDiscardBar：防撞车原位接管 Rect2(384, 680/476, 980, 40) + 严格事件消费防穿透 + 废纸篓动态倍率
## 3. ClinicalPromptTray：v2.3 第四章逐字准入精简文案与无副标题呼吸留白布局
## 4. MilestonesAndArchiveDrawer：里程碑与奖项实时进度因果力标题 + 清晰分离绿蓝牌/红牌/弃牌堆

class AutonomyPopover extends Control:
	signal visit_requested(panel_id: String, pay_mode: String)
	signal build_seat_requested(panel_id: String, pay_mode: String)
	signal closed()

	var panel_id: String = ""
	var info: Dictionary = {}
	var local_player_id: String = "p1"
	var tutorial_restrict_seat_stamina_only: bool = false
	var _box_rect: Rect2 = Rect2()
	var _btn_rects: Dictionary = {}
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z_index = 140
		visible = false

	func set_perspective(local_pid: String = "p1", _two_player: bool = false) -> void:
		local_player_id = local_pid if not local_pid.is_empty() else "p1"
		if visible:
			queue_redraw()

	func open_near(p_id: String, target_rect: Rect2, action_info: Dictionary) -> void:
		panel_id = p_id
		info = action_info
		var is_person := String(info.get("category", "person")) == "person"
		var bw := 396.0
		var bh := 272.0 if is_person else 226.0
		var bx := target_rect.end.x + 12.0
		if bx + bw > 1904.0:
			bx = target_rect.position.x - bw - 12.0
		var by := clampf(target_rect.position.y - 8.0, 76.0, 1064.0 - bh)
		_box_rect = Rect2(bx, by, bw, bh)
		visible = true
		queue_redraw()

	func get_box_global_rect() -> Rect2:
		return Rect2(global_position + _box_rect.position, _box_rect.size)

	func get_button_global_rect(btn_key: String) -> Rect2:
		if _btn_rects.has(btn_key):
			var cached: Rect2 = _btn_rects[btn_key]
			if cached.size.x > 1.0 and cached.size.y > 1.0:
				return Rect2(global_position + cached.position, cached.size)
		var r := _box_rect
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return Rect2()
		var is_person := String(info.get("category", "person")) == "person"
		var half_w := (r.size.x - 34.0) * 0.5
		var y_visit := r.position.y + 74.0
		var y_seat := y_visit + 46.0 + (48.0 if is_person else 8.0) + 20.0
		var local_r := Rect2()
		match btn_key:
			"close":
				local_r = Rect2(r.end.x - 36.0, r.position.y + 8.0, 26.0, 26.0)
			"visit_opp":
				local_r = Rect2(r.position.x + 14.0, y_visit, half_w, 40.0)
			"visit_stamina":
				local_r = Rect2(r.position.x + 14.0 + half_w + 6.0, y_visit, half_w, 40.0)
			"visit_trust":
				local_r = Rect2(r.position.x + 14.0, y_visit + 46.0, r.size.x - 28.0, 38.0)
			"seat_primary":
				local_r = Rect2(r.position.x + 14.0, y_seat, half_w, 42.0)
			"seat_stamina":
				local_r = Rect2(r.position.x + 14.0 + half_w + 6.0, y_seat, half_w, 42.0)
			_:
				local_r = Rect2(r.position.x + 14.0 + half_w + 6.0, y_seat, half_w, 42.0)
		return Rect2(global_position + local_r.position, local_r.size)

	func _resolve_local_pid() -> String:
		var from_info := String(info.get("local_player_id", info.get("player_id", ""))).strip_edges()
		if not from_info.is_empty():
			return from_info
		var par := get_parent()
		if par != null:
			if par.has_method("_get_local_player_id"):
				var lp := String(par.call("_get_local_player_id"))
				if not lp.is_empty():
					return lp
			var vp_raw: Variant = par.get("viewed_player_id")
			if typeof(vp_raw) == TYPE_STRING and not String(vp_raw).is_empty():
				return String(vp_raw)
		return local_player_id if not local_player_id.is_empty() else "p1"

	func _is_self_visitor(visitor_id: String, self_pid: String) -> bool:
		var low := visitor_id.strip_edges().to_lower()
		var s_low := self_pid.strip_edges().to_lower()
		if low.is_empty():
			return false
		if low == s_low:
			return true
		if s_low == "p1" and (low == "1" or low == "teal" or low == "blue"):
			return true
		if s_low == "p2" and (low == "2" or low == "amber" or low == "pink" or low == "orange"):
			return true
		return false

	func _resolve_player_resource(res_key: String, self_pid: String) -> int:
		if res_key == "stamina":
			if info.has("player_stamina"):
				return int(info["player_stamina"])
			if info.has("current_stamina"):
				return int(info["current_stamina"])
		if res_key == "trust":
			if info.has("player_trust"):
				return int(info["player_trust"])
			if info.has("current_trust"):
				return int(info["current_trust"])
		if info.has("resources") and typeof(info["resources"]) == TYPE_DICTIONARY:
			var r_dict: Dictionary = info["resources"]
			if r_dict.has(res_key):
				return int(r_dict[res_key])
		var par := get_parent()
		if par != null:
			var eng: Variant = par.get("engine")
			if eng != null and typeof(eng) == TYPE_OBJECT and eng.has_method("get_player"):
				var p_dict: Variant = eng.call("get_player", self_pid)
				if typeof(p_dict) == TYPE_DICTIONARY:
					var pres: Dictionary = (p_dict as Dictionary).get("resources", {})
					return int(pres.get(res_key, 0))
		return 0

	func _resolve_deck_plus_discard_count() -> int:
		if info.has("deck_and_discard_count"):
			return int(info["deck_and_discard_count"])
		if info.has("cards_in_piles"):
			return int(info["cards_in_piles"])
		if info.has("deck_count") and info.has("discard_count"):
			return int(info["deck_count"]) + int(info["discard_count"])
		var par := get_parent()
		if par != null:
			var eng: Variant = par.get("engine")
			if eng != null and typeof(eng) == TYPE_OBJECT:
				var st_raw: Variant = eng.get("state")
				if typeof(st_raw) == TYPE_DICTIONARY:
					var st: Dictionary = st_raw
					var dp: Array = st.get("drawPile", st.get("deck", []))
					var dc: Array = st.get("discardPile", [])
					return dp.size() + dc.size()
		return -1

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			for k in _btn_rects.keys():
				if (_btn_rects[k] as Rect2).has_point(mpos):
					hk = String(k)
					break
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hk.is_empty() else Control.CURSOR_ARROW
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			Sfx.play_button()
			visible = false
			closed.emit()
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			if not _box_rect.has_point(mpos):
				Sfx.play_button()
				visible = false
				closed.emit()
				accept_event()
				return
			for k in _btn_rects.keys():
				if (_btn_rects[k] as Rect2).has_point(mpos):
					if tutorial_restrict_seat_stamina_only and String(k) != "seat_stamina" and String(k) != "close":
						Sfx.play_error()
						var par_t := get_parent()
						if par_t != null and par_t.get("vfx") != null:
							par_t.get("vfx").call("spawn_floating_text", _box_rect.get_center(), "请点击右下【18 体力打好关系】", GameDB.COL_TEAL_BRIGHT)
						accept_event()
						return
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
						"visit_stamina":
							if bool(info.get("can_visit_stamina", false)):
								Sfx.play_button()
								visible = false
								visit_requested.emit(panel_id, "stamina")
							else:
								Sfx.play_error()
						"seat_primary":
							if bool(info.get("can_build_seat_primary", false)):
								Sfx.play_stamp()
								visible = false
								build_seat_requested.emit(panel_id, "primary")
							else:
								Sfx.play_error()
						"seat_stamina":
							if bool(info.get("can_build_seat_stamina", false)):
								Sfx.play_stamp()
								visible = false
								build_seat_requested.emit(panel_id, "stamina")
							else:
								Sfx.play_error()
						"close":
							visible = false
							closed.emit()
					accept_event()
					return
			accept_event()

	func _draw_empty_deck_tag(right_x: float, center_y: float) -> float:
		var lbl := "牌库已空"
		var tw := GameDB.font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
		var pw := tw + 14.0
		var pr := Rect2(right_x - pw, center_y - 10.0, pw, 20.0)
		GameDB.draw_pill(self, pr, Color("#E2E8F0"), Color("#94A3B8"), 1, 6)
		draw_string(GameDB.font_bold, Vector2(pr.position.x, pr.position.y + 14.2), lbl, HORIZONTAL_ALIGNMENT_CENTER, pw, 11, Color("#475569"))
		return pw + 6.0

	func _draw() -> void:
		_btn_rects.clear()
		var r := _box_rect
		GameDB.draw_panel_pod(self, r, GameDB.COL_PORCELAIN, Color("#60A5FA"), 14, 18, 0.36, 2)

		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = GameDB.COL_SLATE_DARK
		head_sb.corner_radius_top_left = 14
		head_sb.corner_radius_top_right = 14
		head_sb.border_width_bottom = 2
		head_sb.border_color = Color("#3B82B6")
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, Rect2(r.position.x, r.position.y, r.size.x, 42))

		var close_r := Rect2(r.end.x - 36, r.position.y + 8, 26, 26)
		_btn_rects["close"] = close_r
		GameDB.draw_pill(self, close_r, Color("#28303E") if _hover_k != "close" else Color("#BE344B"), Color(0, 0, 0, 0), 0, 8)
		draw_string(GameDB.font_bold, Vector2(close_r.position.x, close_r.position.y + 18), "✕", HORIZONTAL_ALIGNMENT_CENTER, 26, 13, Color("#FFFFFF"))

		var self_pid := _resolve_local_pid()
		var vis_raw: Variant = info.get("visited_today_by", null)
		var vis_str := "" if vis_raw == null else String(vis_raw).strip_edges()
		var used_today := int(info.get("autonomy_used_today", 0))
		var daily_limit := int(info.get("autonomy_daily_limit", 1))
		var rem_auto := maxi(0, daily_limit - used_today)

		var status_txt := ""
		var status_bg := Color("#064E3B")
		var status_bd := Color("#34D399")
		var status_fg := Color("#D1FAE5")
		if not vis_str.is_empty() and not _is_self_visitor(vis_str, self_pid):
			status_txt = "今日对手已访"
			status_bg = Color("#431407")
			status_bd = Color("#FB923C")
			status_fg = Color("#FED7AA")
		elif not vis_str.is_empty():
			status_txt = "今日已访问"
			status_bg = Color("#172554")
			status_bd = Color("#60A5FA")
			status_fg = Color("#DBEAFE")
		elif rem_auto <= 0:
			status_txt = "自主次数已满"
			status_bg = Color("#1E293B")
			status_bd = Color("#94A3B8")
			status_fg = Color("#E2E8F0")
		else:
			status_txt = "剩余自主 %d" % rem_auto

		var badge_w := GameDB.font_bold.get_string_size(status_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x + 18.0
		var badge_r := Rect2(close_r.position.x - 8.0 - badge_w, r.position.y + 9.0, badge_w, 24.0)
		GameDB.draw_pill(self, badge_r, status_bg, status_bd, 1, 6)
		draw_string(GameDB.font_bold, Vector2(badge_r.position.x, badge_r.position.y + 16.8), status_txt, HORIZONTAL_ALIGNMENT_CENTER, badge_w, 12, status_fg)

		var pname := String(info.get("name", panel_id))
		var max_title_w := maxf(80.0, badge_r.position.x - (r.position.x + 16.0) - 8.0)
		draw_string(GameDB.font_bold, Vector2(r.position.x + 16, r.position.y + 27), pname, HORIZONTAL_ALIGNMENT_LEFT, max_title_w, 16, Color("#F8FAFC"))

		var y := r.position.y + 52.0
		var is_person := String(info.get("category", "person")) == "person"
		var v_reward := String(info.get("visit_reward_text", ""))
		var rew_type := String(info.get("track_reward_type", ""))
		var piles_cnt := _resolve_deck_plus_discard_count()
		var visit_draws_cards := (rew_type == "draw" or rew_type == "salvage" or v_reward.find("摸") >= 0 or v_reward.find("抽") >= 0)
		var empty_tag_w := 0.0
		if piles_cnt == 0 and visit_draws_cards:
			empty_tag_w = _draw_empty_deck_tag(r.end.x - 14.0, y + 8.0)
		draw_string(GameDB.font_bold, Vector2(r.position.x + 14, y + 13), ("交谈收获  " if is_person else "前往收获  ") + v_reward, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28.0 - empty_tag_w, 13, Color("#1E40AF"))
		y += 22.0

		var can_opp := bool(info.get("can_visit_opp", false))
		var can_sta := bool(info.get("can_visit_stamina", false))
		var opp_cost := int(info.get("opp_cost", 1))
		var sta_cost := int(info.get("visit_stamina_cost", 8))
		var verb := "交谈" if is_person else "前往"

		var opp_lbl := "%d 机会%s" % [opp_cost, verb]
		var sta_lbl := "%d 体力%s" % [sta_cost, verb]
		var half_w := (r.size.x - 34.0) * 0.5

		var b_opp := Rect2(r.position.x + 14.0, y, half_w, 40.0)
		_btn_rects["visit_opp"] = b_opp
		GameDB.draw_pill(self, b_opp, (Color("#4F46E5") if _hover_k == "visit_opp" else Color("#4338CA")) if can_opp else Color("#DDE4EE"), Color(0, 0, 0, 0), 0, 10)
		draw_string(GameDB.font_bold, Vector2(b_opp.position.x, b_opp.position.y + 25), opp_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_opp.size.x, 13, Color("#FFFFFF") if can_opp else Color("#64748B"))

		var b_sta := Rect2(b_opp.end.x + 6.0, y, half_w, 40.0)
		_btn_rects["visit_stamina"] = b_sta
		GameDB.draw_pill(self, b_sta, (Color("#D97706") if _hover_k == "visit_stamina" else Color("#B45309")) if can_sta else Color("#DDE4EE"), Color(0, 0, 0, 0), 0, 10)
		draw_string(GameDB.font_bold, Vector2(b_sta.position.x, b_sta.position.y + 25), sta_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_sta.size.x, 13, Color("#FFFFFF") if can_sta else Color("#64748B"))
		y += 46.0

		var has_seat := bool(info.get("has_seat", false))
		if is_person:
			var can_tr := bool(info.get("can_visit_trust", false))
			var tr_cost := int(info.get("visit_trust_cost", 3))
			var b_tr := Rect2(r.position.x + 14.0, y, r.size.x - 28.0, 38.0)
			_btn_rects["visit_trust"] = b_tr
			GameDB.draw_pill(self, b_tr, (Color("#0891B2") if _hover_k == "visit_trust" else Color("#0E7490")) if can_tr else Color("#DDE4EE"), Color(0, 0, 0, 0), 0, 10)
			var tr_lbl := "%d 信任度交谈" % tr_cost
			draw_string(GameDB.font_bold, Vector2(b_tr.position.x, b_tr.position.y + 24), tr_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_tr.size.x, 13, Color("#FFFFFF") if can_tr else Color("#64748B"))
			y += 48.0
		else:
			y += 8.0

		var seat_rw := String(info.get("seat_reward_text", ""))
		var seat_empty_w := 0.0
		if piles_cnt == 0 and not visit_draws_cards and (seat_rw.find("摸") >= 0 or seat_rw.find("抽") >= 0):
			seat_empty_w = _draw_empty_deck_tag(r.end.x - 14.0, y + 7.0)
		draw_string(GameDB.font_sans, Vector2(r.position.x + 14, y + 12), ("打好关系奖励  " if is_person else "熟悉环境奖励  ") + seat_rw, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28.0 - seat_empty_w, 12, GameDB.COL_TEXT)
		y += 20.0

		var max_s := int(info.get("max_seats", 3))
		var cur_s := (info.get("seats", []) as Array).size()
		if has_seat or cur_s >= max_s:
			var status_lbl := ("已打好关系" if is_person else "已熟悉环境") if has_seat else "位置已满"
			var b_done := Rect2(r.position.x + 14, y, r.size.x - 28, 42)
			GameDB.draw_pill(self, b_done, Color("#E2E8F0"), Color("#94A3B8"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(b_done.position.x, b_done.position.y + 26), status_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_done.size.x, 13, Color("#334155"))
		else:
			var can_prim := bool(info.get("can_build_seat_primary", false))
			var can_s_sta := bool(info.get("can_build_seat_stamina", false))
			var seat_cost_num := int(info.get("seat_cost", 4))
			var seat_sta_num := int(info.get("seat_stamina_cost", 14))
			var seat_verb := "打好关系" if is_person else "熟悉环境"
			var seat_res_lbl := "信任度" if is_person else "线索"

			var prim_lbl := "%d %s%s" % [seat_cost_num, seat_res_lbl, seat_verb]
			var s_sta_lbl := "%d 体力%s" % [seat_sta_num, seat_verb]

			var b_seat1 := Rect2(r.position.x + 14.0, y, half_w, 42.0)
			var b_seat2 := Rect2(b_seat1.end.x + 6.0, y, half_w, 42.0)
			_btn_rects["seat_primary"] = b_seat1
			_btn_rects["seat_stamina"] = b_seat2

			GameDB.draw_pill(self, b_seat1, (Color("#2563EB") if _hover_k == "seat_primary" else Color("#1D4ED8")) if can_prim else Color("#DDE4EE"), Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(b_seat1.position.x, b_seat1.position.y + 26), prim_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_seat1.size.x, 12, Color("#FFFFFF") if can_prim else Color("#64748B"))

			GameDB.draw_pill(self, b_seat2, (Color("#D97706") if _hover_k == "seat_stamina" else Color("#B45309")) if can_s_sta else Color("#DDE4EE"), Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(b_seat2.position.x, b_seat2.position.y + 26), s_sta_lbl, HORIZONTAL_ALIGNMENT_CENTER, b_seat2.size.x, 12, Color("#FFFFFF") if can_s_sta else Color("#64748B"))


class BatchDiscardBar extends Control:
	signal select_all_requested()
	signal clear_all_requested()
	signal confirm_batch_discard()
	signal cancel_batch_discard()

	var selected_count: int = 0
	var total_hand_count: int = 0
	var stamina_per_card: int = 1
	var _drawer_expanded: bool = false
	var _btn_rects: Dictionary = {}
	var _hover_k: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 154
		visible = false
		_sync_bar_rect()

	func _sync_bar_rect() -> void:
		position = Vector2(404.0, 702.0)
		size = Vector2(1310.0, 40.0)

	func set_drawer_expanded(expanded: bool) -> void:
		if _drawer_expanded == expanded:
			return
		_drawer_expanded = expanded
		_sync_bar_rect()
		queue_redraw()

	func is_drawer_expanded() -> bool:
		return _drawer_expanded

	func _resolve_live_stamina_per_card(passed_sta: int) -> int:
		if passed_sta >= 2:
			return passed_sta
		var par := get_parent()
		if par != null:
			var eng: Variant = par.get("engine")
			if eng != null and typeof(eng) == TYPE_OBJECT and eng.has_method("get_player_discard_stamina_gain") and eng.has_method("get_active_player_id"):
				var act_pid := String(eng.call("get_active_player_id"))
				var dyn_sta := int(eng.call("get_player_discard_stamina_gain", act_pid))
				if dyn_sta > passed_sta:
					return dyn_sta
		return maxi(1, passed_sta)

	func open_bar(sel_cnt: int, hand_cnt: int, sta_per: int = 1) -> void:
		selected_count = sel_cnt
		total_hand_count = hand_cnt
		stamina_per_card = _resolve_live_stamina_per_card(sta_per)
		_sync_bar_rect()
		visible = true
		queue_redraw()

	func _consume_input() -> void:
		accept_event()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			for k in _btn_rects.keys():
				if (_btn_rects[k] as Rect2).has_point(mpos):
					hk = String(k)
					break
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hk.is_empty() else Control.CURSOR_ARROW
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()
			_consume_input()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				var mpos: Vector2 = mb.position
				for k in _btn_rects.keys():
					if (_btn_rects[k] as Rect2).has_point(mpos):
						match String(k):
							"all":
								Sfx.play_button()
								select_all_requested.emit()
							"clear":
								Sfx.play_button()
								clear_all_requested.emit()
							"confirm":
								if selected_count > 0:
									Sfx.play_stamp()
									confirm_batch_discard.emit()
								else:
									Sfx.play_error()
							"cancel":
								Sfx.play_button()
								cancel_batch_discard.emit()
						break
			_consume_input()

	func _draw() -> void:
		_btn_rects.clear()
		var r := Rect2(Vector2.ZERO, size)
		GameDB.draw_panel_pod(self, r, Color("#181C24", 0.98), Color("#F59E0B"), 12, 16, 0.42, 2)

		var gain_sta := selected_count * stamina_per_card
		var left_txt := "舍弃 · %d 张" % selected_count
		var l_tw := GameDB.font_bold.get_string_size(left_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(
			GameDB.font_bold,
			Vector2(16.0, 26.0),
			left_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			l_tw + 8.0,
			14,
			Color("#F8FAFC")
		)
		var sta_chip_x := 28.0 + l_tw
		var sta_ic := GameDB.get_res_icon("stamina")
		if sta_ic != null:
			draw_texture_rect(sta_ic, Rect2(sta_chip_x, 11.0, 18.0, 18.0), false)
		draw_string(
			GameDB.font_num,
			Vector2(sta_chip_x + 21.0, 26.5),
			"+%d" % gain_sta,
			HORIZONTAL_ALIGNMENT_LEFT,
			80.0,
			15,
			Color("#FDE047") if selected_count > 0 else Color("#94A3B8")
		)

		var can_r := Rect2(size.x - 8.0 - 62.0, 4.0, 62.0, 32.0)
		var cfm_r := Rect2(can_r.position.x - 6.0 - 88.0, 4.0, 88.0, 32.0)
		var clr_r := Rect2(cfm_r.position.x - 6.0 - 66.0, 5.0, 66.0, 30.0)
		var all_r := Rect2(clr_r.position.x - 6.0 - 66.0, 5.0, 66.0, 30.0)
		_btn_rects["all"] = all_r
		_btn_rects["clear"] = clr_r
		_btn_rects["confirm"] = cfm_r
		_btn_rects["cancel"] = can_r

		GameDB.draw_pill(self, all_r, Color("#286684") if _hover_k == "all" else Color("#252D3D"), Color("#60A5FA"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(all_r.position.x, all_r.position.y + 20.5), "全选", HORIZONTAL_ALIGNMENT_CENTER, all_r.size.x, 13, Color("#FFFFFF"))

		GameDB.draw_pill(self, clr_r, Color("#3B4559") if _hover_k == "clear" else Color("#252D3D"), Color("#64748B"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(clr_r.position.x, clr_r.position.y + 20.5), "清空", HORIZONTAL_ALIGNMENT_CENTER, clr_r.size.x, 13, Color("#E2E8F0"))

		var ok := selected_count > 0
		GameDB.draw_pill(self, cfm_r, (Color("#D97706") if _hover_k == "confirm" else Color("#B45309")) if ok else Color("#374151"), Color("#FDE68A") if ok else Color(0, 0, 0, 0), 1, 9)
		draw_string(GameDB.font_bold, Vector2(cfm_r.position.x, cfm_r.position.y + 21.5), "确认", HORIZONTAL_ALIGNMENT_CENTER, cfm_r.size.x, 13, Color("#FFFFFF") if ok else Color("#9CA3AF"))

		GameDB.draw_pill(self, can_r, Color("#BE344B") if _hover_k == "cancel" else Color("#2B3344"), Color("#64748B"), 1, 9)
		draw_string(GameDB.font_bold, Vector2(can_r.position.x, can_r.position.y + 21.5), "取消", HORIZONTAL_ALIGNMENT_CENTER, can_r.size.x, 13, Color("#F1F5F9"))


class FloatingPaymentBar extends Control:
	signal payment_adjusted(psy_units: int, trust_units: int, prefer_changed: String)
	signal preset_requested(preset_mode: String)
	signal confirm_play(card_id: String, plan: Dictionary)
	signal cancel_play()

	var card_id: String = ""
	var card_name: String = ""
	var max_psy: int = 0
	var max_trust: int = 0
	var max_stamina: int = 0
	var effective_cost: int = 0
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
		max_psy = int(play_check.get("useful_max_psy", play_check.get("max_psy", 0)))
		max_trust = int(play_check.get("useful_max_trust", play_check.get("max_trust", 0)))
		max_stamina = int(play_check.get("max_stamina", 0))
		effective_cost = int(play_check.get("effective_cost", 0))
		psy_rate = int(play_check.get("psy_rate", 2))
		trust_rate = int(play_check.get("trust_rate", 3))
		cur_plan = plan
		_recompute_bar_height()
		visible = true
		queue_redraw()

	func update_plan(plan: Dictionary) -> void:
		cur_plan = plan
		_recompute_bar_height()
		queue_redraw()

	func _recompute_bar_height() -> void:
		var has_offsets := max_psy > 0 or max_trust > 0
		var row_cnt := (1 if max_psy > 0 else 0) + (1 if max_trust > 0 else 0)
		var preset_h := 34.0 if has_offsets else 0.0
		var notice_h := 28.0 if int(cur_plan.get("overpaid", 0)) > 0 else 0.0
		var bar_h := 102.0 + preset_h + float(row_cnt) * 38.0 + notice_h
		position = Vector2(16.0, minf(712.0, 1068.0 - bar_h))
		size = Vector2(344.0, bar_h)

	func get_confirm_button_global_rect() -> Rect2:
		return Rect2(global_position + Vector2(14.0, size.y - 46.0), Vector2(214.0, 34.0))

	func get_bar_global_rect() -> Rect2:
		return Rect2(global_position, size)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			Sfx.play_button()
			visible = false
			cancel_play.emit()
			accept_event()
			return
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			for k in _btn_rects.keys():
				if (_btn_rects[k] as Rect2).has_point(mpos):
					hk = String(k)
					break
			if hk != _hover_k:
				_hover_k = hk
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			for k in _btn_rects.keys():
				if (_btn_rects[k] as Rect2).has_point(mpos):
					var p_dict: Dictionary = cur_plan.get("plan", cur_plan)
					var p_u := int(p_dict.get("psy", cur_plan.get("psy", 0)))
					var t_u := int(p_dict.get("trust", cur_plan.get("trust", 0)))
					var can_add_p := bool(cur_plan.get("can_add_psy", p_u < max_psy))
					var can_add_t := bool(cur_plan.get("can_add_trust", t_u < max_trust))
					match String(k):
						"preset_max":
							Sfx.play_chip_clink(1)
							preset_requested.emit("max_offset")
						"preset_pure_sta":
							if max_stamina >= effective_cost:
								Sfx.play_chip_clink(0)
								preset_requested.emit("pure_stamina")
							else:
								Sfx.play_error()
						"psy_minus":
							if p_u > 0:
								Sfx.play_chip_clink(0)
								payment_adjusted.emit(p_u - 1, t_u, "psy")
							else:
								Sfx.play_error()
						"psy_plus":
							if can_add_p:
								Sfx.play_chip_clink(1)
								payment_adjusted.emit(p_u + 1, t_u, "psy")
							else:
								Sfx.play_error()
						"trust_minus":
							if t_u > 0:
								Sfx.play_chip_clink(0)
								payment_adjusted.emit(p_u, t_u - 1, "trust")
							else:
								Sfx.play_error()
						"trust_plus":
							if can_add_t:
								Sfx.play_chip_clink(1)
								payment_adjusted.emit(p_u, t_u + 1, "trust")
							else:
								Sfx.play_error()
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
					accept_event()
					return
			accept_event()

	func _draw() -> void:
		_btn_rects.clear()
		var r := Rect2(Vector2.ZERO, size)
		GameDB.draw_panel_pod(self, r, Color("#161A22", 0.98), Color("#F59E0B"), 16, 18, 0.42, 2)

		var p_dict: Dictionary = cur_plan.get("plan", cur_plan)
		var sta := int(p_dict.get("stamina", cur_plan.get("stamina", 0)))
		var psy_u := int(p_dict.get("psy", cur_plan.get("psy", 0)))
		var tr_u := int(p_dict.get("trust", cur_plan.get("trust", 0)))
		var valid := bool(cur_plan.get("valid", true))
		var overpaid := int(cur_plan.get("overpaid", 0))
		var underpaid := bool(cur_plan.get("underpaid", false))
		var can_add_p := bool(cur_plan.get("can_add_psy", psy_u < max_psy))
		var can_add_t := bool(cur_plan.get("can_add_trust", tr_u < max_trust))

		draw_string(GameDB.font_bold, Vector2(16, 29), "《%s》" % card_name, HORIZONTAL_ALIGNMENT_LEFT, 186, 15, Color("#F8FAFC"))
		draw_string(GameDB.font_bold, Vector2(size.x - 144, 29), "费用 %d · 实付 %d" % [effective_cost, sta], HORIZONTAL_ALIGNMENT_RIGHT, 128, 13, Color("#FDE047") if not underpaid else Color("#FB7185"))
		draw_line(Vector2(14, 40), Vector2(size.x - 14, 40), Color("#2E3748"), 1.0)

		var row_y := 48.0
		if max_psy > 0 or max_trust > 0:
			var half_w := (size.x - 36.0) * 0.5
			var b_max := Rect2(14.0, row_y, half_w, 26.0)
			var b_pure := Rect2(b_max.end.x + 8.0, row_y, half_w, 26.0)
			_btn_rects["preset_max"] = b_max
			_btn_rects["preset_pure_sta"] = b_pure
			var is_pure_now := (psy_u == 0 and tr_u == 0)
			var can_pure := max_stamina >= effective_cost

			GameDB.draw_pill(self, b_max, Color("#286684") if not is_pure_now else Color("#222938"), Color("#93C5FD") if not is_pure_now else Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(b_max.position.x, b_max.position.y + 18), "默认选满", HORIZONTAL_ALIGNMENT_CENTER, half_w, 12, Color("#FFFFFF"))

			GameDB.draw_pill(self, b_pure, (Color("#B45309") if is_pure_now else Color("#222938")) if can_pure else Color("#1A1F2B"), Color("#FCD34D") if is_pure_now else Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(b_pure.position.x, b_pure.position.y + 18), "纯体力", HORIZONTAL_ALIGNMENT_CENTER, half_w, 12, Color("#FFFFFF") if can_pure else Color("#64748B"))
			row_y += 34.0

		if max_psy > 0:
			_draw_stepper_row(row_y, "psy", psy_rate, psy_u, can_add_p)
			row_y += 38.0
		if max_trust > 0:
			_draw_stepper_row(row_y, "trust", trust_rate, tr_u, can_add_t)
			row_y += 38.0

		if overpaid > 0:
			var ov_r := Rect2(14.0, row_y, size.x - 28.0, 22.0)
			GameDB.draw_pill(self, ov_r, Color("#422006"), Color("#F59E0B"), 1, 7)
			draw_string(GameDB.font_bold, Vector2(ov_r.position.x, ov_r.position.y + 15.5), "溢出 %d" % overpaid, HORIZONTAL_ALIGNMENT_CENTER, ov_r.size.x, 11, Color("#FDE68A"))
			row_y += 28.0

		var btn_y := size.y - 46.0
		var play_r := Rect2(14, btn_y, 214, 34)
		var cancel_r := Rect2(236, btn_y, 94, 34)
		_btn_rects["play"] = play_r
		_btn_rects["cancel"] = cancel_r

		GameDB.draw_pill(self, play_r, (Color("#1F7A5C") if _hover_k == "play" else Color("#23785E")) if valid else Color("#475569"), Color("#6EE7B7") if valid else Color(0, 0, 0, 0), 1, 10)
		draw_string(GameDB.font_bold, Vector2(play_r.position.x, play_r.position.y + 22), "确认打出", HORIZONTAL_ALIGNMENT_CENTER, play_r.size.x, 14, Color("#FFFFFF"))

		GameDB.draw_pill(self, cancel_r, Color("#3B4559") if _hover_k == "cancel" else Color("#252C3B"), Color("#64748B"), 1, 10)
		draw_string(GameDB.font_sans, Vector2(cancel_r.position.x, cancel_r.position.y + 22), "取消", HORIZONTAL_ALIGNMENT_CENTER, cancel_r.size.x, 13, Color("#CBD5E1"))

	func _draw_stepper_row(ry: float, prefix: String, rate_v: int, val: int, can_plus: bool) -> void:
		var left_chip := Rect2(16.0, ry + 3.0, 44.0, 26.0)
		GameDB.draw_pill(self, left_chip, Color("#291F0E"), Color("#F59E0B"), 1, 7)
		var ic := GameDB.get_res_icon(prefix)
		if ic != null:
			draw_texture_rect(ic, Rect2(left_chip.position.x + 5.0, ry + 7.0, 18.0, 18.0), false)
		draw_string(GameDB.font_num, Vector2(left_chip.position.x + 26.0, ry + 21.5), "1", HORIZONTAL_ALIGNMENT_LEFT, 16.0, 14, Color("#FDE68A"))

		draw_string(GameDB.font_bold, Vector2(64.0, ry + 21.0), "=", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 14, Color("#94A3B8"))

		var right_chip := Rect2(84.0, ry + 3.0, 48.0, 26.0)
		GameDB.draw_pill(self, right_chip, Color("#242B38"), Color("#64748B"), 1, 7)
		var sta_ic := GameDB.get_res_icon("stamina")
		if sta_ic != null:
			draw_texture_rect(sta_ic, Rect2(right_chip.position.x + 5.0, ry + 7.0, 18.0, 18.0), false)
		draw_string(GameDB.font_num, Vector2(right_chip.position.x + 25.0, ry + 21.5), str(rate_v), HORIZONTAL_ALIGNMENT_LEFT, 22.0, 14, Color("#FDE68A"))

		var m_r := Rect2(size.x - 118, ry + 2, 30, 28)
		var p_r := Rect2(size.x - 44, ry + 2, 30, 28)
		_btn_rects[prefix + "_minus"] = m_r
		_btn_rects[prefix + "_plus"] = p_r
		GameDB.draw_pill(self, m_r, Color("#263042") if val > 0 else Color("#1B212E"), Color("#60A5FA") if val > 0 else Color("#334155"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(m_r.position.x, m_r.position.y + 19), "-", HORIZONTAL_ALIGNMENT_CENTER, 30, 16, Color("#FFFFFF") if val > 0 else Color("#475569"))
		draw_string(GameDB.font_num, Vector2(size.x - 88, ry + 22), str(val), HORIZONTAL_ALIGNMENT_CENTER, 44, 15, Color("#FDE047"))
		GameDB.draw_pill(self, p_r, Color("#263042") if can_plus else Color("#1B212E"), Color("#60A5FA") if can_plus else Color("#334155"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(p_r.position.x, p_r.position.y + 19), "+", HORIZONTAL_ALIGNMENT_CENTER, 30, 16, Color("#FFFFFF") if can_plus else Color("#475569"))


class ClinicalPromptTray extends Control:
	signal morning_draft_submitted(card_id: String)
	signal morning_buy_submitted(card_ids: Array)
	signal prompt_resolved(payload: Dictionary)

	const PAGE_LIMIT := 6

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
	var tray_page: int = 0
	var tutorial_lock_minimize_and_require_pick: bool = false

	var selected_ids: Array = []
	var _card_nodes: Array[PhysicalCard] = []
	var _opt_rects: Dictionary = {}
	var _submit_rect: Rect2 = Rect2()
	var _collapse_rect: Rect2 = Rect2()
	var _prev_page_rect: Rect2 = Rect2()
	var _next_page_rect: Rect2 = Rect2()
	var _minimized: bool = false
	var _hover_id: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false
		z_index = 135
		visible = false

	func _is_hotseat_pvp() -> bool:
		var par := get_parent()
		if par == null:
			return false
		var eng: Variant = par.get("engine")
		var net: Variant = par.get("net_mgr")
		var online := false
		if net != null and typeof(net) == TYPE_OBJECT and net.has_method("is_online"):
			online = bool(net.call("is_online"))
		if online:
			return false
		if eng != null and typeof(eng) == TYPE_OBJECT:
			var st_raw: Variant = eng.get("state")
			if typeof(st_raw) == TYPE_DICTIONARY:
				return String((st_raw as Dictionary).get("mode", "solo")) == "pvp"
		return false

	func open_morning_draft(player_name: String, pack_cards: Array, is_hotseat: bool = false) -> void:
		mode = "morning_draft"
		prompt_kind = ""
		_minimized = false
		tray_page = 0
		var show_name := is_hotseat or _is_hotseat_pvp()
		title_text = ("晨间轮抽 · %s" % player_name) if (show_name and not player_name.is_empty()) else "晨间轮抽"
		subtitle_text = ""
		candidate_cards = pack_cards
		options_list.clear()
		multi_select = false
		required_count = 1
		allow_zero = false
		cost_per_card = 0
		selected_ids = [String(pack_cards[0]["id"])] if not pack_cards.is_empty() else []
		_layout_tray()

	func open_morning_buy(_player_name: String, drawn_cards: Array, cur_stamina: int, buy_cost: int) -> void:
		mode = "morning_buy"
		prompt_kind = ""
		_minimized = false
		tray_page = 0
		title_text = "晨间留牌"
		subtitle_text = ""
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
		tray_page = 0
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
				title_text = src
				subtitle_text = ""
				options_list = prompt.get("options", [])
			"discard_hand":
				mode = "card_pick"
				var cnt := int(prompt.get("count", 1))
				title_text = "%s · 舍弃 %d" % [src, cnt]
				for cid in cur_player.get("hand", []):
					if GameDB.cards_by_id.has(String(cid)):
						candidate_cards.append(GameDB.cards_by_id[String(cid)])
				multi_select = cnt > 1
				required_count = mini(cnt, candidate_cards.size())
				allow_zero = false
				subtitle_text = ("%d / %d" % [selected_ids.size(), required_count]) if multi_select else ""
			"salvage_discard", "peek_two_pick_one":
				mode = "card_pick"
				title_text = src
				subtitle_text = ""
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
				title_text = src
				subtitle_text = ""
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
				title_text = src
				subtitle_text = ""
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
				title_text = src
				subtitle_text = ""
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
				title_text = src
				subtitle_text = ""
				for amt in range(b_min, b_max + 1):
					var desc := "%s -%d  ➔  体力 +%d" % [r_lbl, amt, amt * sta_per]
					if bonus_at > 0 and amt >= bonus_at:
						desc += "  ·  牌 +1"
					options_list.append({"id": str(amt), "label": desc})

		_layout_tray()

	func _clear_cards() -> void:
		for c in _card_nodes:
			if is_instance_valid(c):
				c.queue_free()
		_card_nodes.clear()

	func _layout_tray() -> void:
		_clear_cards()
		_prev_page_rect = Rect2()
		_next_page_rect = Rect2()
		if mode == "card_pick" and prompt_kind == "discard_hand":
			subtitle_text = ("%d / %d" % [selected_ids.size(), required_count]) if multi_select else ""

		position = Vector2(510, 226 if not _minimized else 1012)
		size = Vector2(1260, 486 if not _minimized else 52)
		visible = true

		if not _minimized and mode != "choose_effect" and not candidate_cards.is_empty():
			var total_cnt := candidate_cards.size()
			var total_pages := maxi(1, int(ceil(float(total_cnt) / float(PAGE_LIMIT))))
			tray_page = clampi(tray_page, 0, total_pages - 1)
			var start_idx := tray_page * PAGE_LIMIT
			var end_idx := mini(total_cnt, start_idx + PAGE_LIMIT)
			var cnt := end_idx - start_idx

			var base_w := 188.0
			var base_h := 268.0
			var has_sub := not subtitle_text.is_empty()
			var max_sc := 1.0 if has_sub else 1.06
			var nav_pad := 96.0 if total_pages > 1 else 44.0
			var sc := minf(max_sc, (size.x - nav_pad - 14.0 * float(maxi(0, cnt - 1))) / (base_w * float(cnt)))
			sc = clampf(sc, 0.84, max_sc)
			var cw := base_w * sc
			var gap := 14.0 * sc
			var total_w := cw * float(cnt) + gap * float(maxi(0, cnt - 1))
			var sx := (size.x - total_w) * 0.5
			var stage_top := 98.0 if has_sub else 66.0
			var stage_h := 282.0 if has_sub else 318.0
			var sy := stage_top + (stage_h - base_h * sc) * 0.5

			for i in range(cnt):
				var cdef: Dictionary = candidate_cards[start_idx + i]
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
				var rest_y := sy - (12.0 if is_sel else 0.0)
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
					tw.tween_property(pcard, "scale", Vector2(minf(1.12, cap_sc * 1.12), minf(1.12, cap_sc * 1.12)), 0.10)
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

	func get_morning_spotlight_global_rect() -> Rect2:
		var w := size.x if size.x > 100.0 else 1260.0
		var h := size.y if size.y > 100.0 else 486.0
		var pad_x := 168.0
		if candidate_cards.size() > 4:
			pad_x = 122.0
		return Rect2(global_position + Vector2(pad_x, 52.0), Vector2(w - pad_x * 2.0, h - 62.0))

	func get_submit_button_global_rect() -> Rect2:
		return Rect2(global_position + Vector2((size.x - 220.0) * 0.5, size.y - 58.0), Vector2(220.0, 44.0))

	func get_selected_card_count() -> int:
		return selected_ids.size()

	func get_card_global_center(card_id: String) -> Vector2:
		for pcard in _card_nodes:
			if is_instance_valid(pcard) and pcard.get_card_id() == card_id:
				return pcard.get_global_transform() * (pcard.size * 0.5)
		if not _card_nodes.is_empty() and is_instance_valid(_card_nodes[0]):
			return _card_nodes[0].get_global_transform() * (_card_nodes[0].size * 0.5)
		return global_position + Vector2(size.x * 0.5, size.y * 0.45)

	func _can_submit() -> bool:
		if mode == "choose_effect":
			return false
		if cost_per_card > 0 and selected_ids.size() * cost_per_card > available_stamina:
			return false
		if tutorial_lock_minimize_and_require_pick and mode == "morning_buy":
			return not selected_ids.is_empty()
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
			elif _prev_page_rect.has_point(mpos):
				h = "prev_p"
			elif _next_page_rect.has_point(mpos):
				h = "next_p"
			else:
				for k in _opt_rects.keys():
					if (_opt_rects[k] as Rect2).has_point(mpos):
						h = "o:" + k
			if h != _hover_id:
				_hover_id = h
				queue_redraw()

		elif event is InputEventMouseButton and event.pressed:
			if not _minimized and candidate_cards.size() > PAGE_LIMIT:
				if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					tray_page += 1
					_layout_tray()
					return
				elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
					tray_page -= 1
					_layout_tray()
					return

			if event.button_index != MOUSE_BUTTON_LEFT:
				return
			var mpos: Vector2 = event.position
			if not tutorial_lock_minimize_and_require_pick and _collapse_rect.has_point(mpos):
				Sfx.play_button()
				_minimized = not _minimized
				var old_y := position.y
				_layout_tray()
				if is_inside_tree() and DisplayServer.get_name() != "headless":
					var target_y := position.y
					position.y = old_y
					var tw_c := create_tween()
					tw_c.tween_property(self, "position:y", target_y, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				return
			if _minimized:
				return
			if _prev_page_rect.has_point(mpos):
				Sfx.play_button()
				tray_page -= 1
				_layout_tray()
				return
			if _next_page_rect.has_point(mpos):
				Sfx.play_button()
				tray_page += 1
				_layout_tray()
				return

			for k in _opt_rects.keys():
				if (_opt_rects[k] as Rect2).has_point(mpos):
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
					if tutorial_lock_minimize_and_require_pick and mode == "morning_buy" and selected_ids.is_empty():
						var par_m := get_parent()
						if par_m != null and par_m.get("vfx") != null:
							par_m.get("vfx").call("spawn_floating_text", global_position + Vector2(size.x * 0.5, size.y - 76.0), "请先勾选至少 1 张心仪卡牌体验晨间留牌", GameDB.COL_TEAL_BRIGHT)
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

		if not _minimized:
			var inv := get_global_transform().affine_inverse()
			var vp_dim := Rect2(inv * Vector2(0.0, 68.0), Vector2(1920.0, 1012.0))
			draw_rect(vp_dim, Color(0.04, 0.07, 0.12, 0.34), true)

		GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), Color("#161A22", 0.96), Color("#60A5FA"), 16, 24, 0.48, 2)

		draw_string(GameDB.font_bold, Vector2(22, 32), title_text, HORIZONTAL_ALIGNMENT_LEFT, w - 220, 17, Color("#F8FAFC"))
		if tutorial_lock_minimize_and_require_pick:
			_collapse_rect = Rect2()
		else:
			_collapse_rect = Rect2(w - 114, 10, 96, 32)
			var col_bg := Color("#1F7A5C") if _minimized else (Color("#286684") if _hover_id == "collapse" else Color("#242B38"))
			var col_bd := Color("#6EE7B7") if _minimized else Color("#60A5FA")
			GameDB.draw_pill(self, _collapse_rect, col_bg, col_bd, 1, 10)
			draw_string(GameDB.font_bold, Vector2(_collapse_rect.position.x, _collapse_rect.position.y + 21), "展开 ▲" if _minimized else "牌桌 ▼", HORIZONTAL_ALIGNMENT_CENTER, 96, 12, Color("#FFFFFF"))

		if _minimized:
			return

		draw_line(Vector2(20, 48), Vector2(w - 20, 48), Color("#2E3748"), 1.0)
		var has_sub := not subtitle_text.is_empty()
		if has_sub:
			draw_string(GameDB.font_sans, Vector2(22, 74), subtitle_text, HORIZONTAL_ALIGNMENT_LEFT, w - 44, 13, Color("#93C5FD"))

		if mode == "choose_effect":
			var oy := 98.0 if has_sub else 70.0
			for opt in options_list:
				var oid := String(opt.get("id", ""))
				var olbl := String(opt.get("label", opt.get("text", oid)))
				var orect := Rect2(28, oy, w - 56, 54)
				_opt_rects[oid] = orect
				var ohov := _hover_id == ("o:" + oid)
				GameDB.draw_pill(self, orect, Color("#286684") if ohov else Color("#202634"), Color("#93C5FD") if ohov else Color("#3B465A"), 2 if ohov else 1, 12)
				draw_string(GameDB.font_bold, Vector2(orect.position.x + 20, orect.position.y + 33), "▸  " + olbl, HORIZONTAL_ALIGNMENT_LEFT, orect.size.x - 40, 15, Color("#F8FAFC"))
				oy += 64.0
			return

		var total_pages := maxi(1, int(ceil(float(candidate_cards.size()) / float(PAGE_LIMIT))))
		if total_pages > 1:
			_prev_page_rect = Rect2(10, 200, 34, 68)
			_next_page_rect = Rect2(w - 44, 200, 34, 68)
			GameDB.draw_pill(self, _prev_page_rect, Color("#286684") if _hover_id == "prev_p" else Color("#242B38"), Color("#60A5FA"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(_prev_page_rect.position.x, _prev_page_rect.position.y + 42), "‹", HORIZONTAL_ALIGNMENT_CENTER, 34, 22, Color("#FFFFFF"))
			GameDB.draw_pill(self, _next_page_rect, Color("#286684") if _hover_id == "next_p" else Color("#242B38"), Color("#60A5FA"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(_next_page_rect.position.x, _next_page_rect.position.y + 42), "›", HORIZONTAL_ALIGNMENT_CENTER, 34, 22, Color("#FFFFFF"))
			draw_string(GameDB.font_num, Vector2(w - 130, 74 if has_sub else 32), "%d / %d 页" % [tray_page + 1, total_pages], HORIZONTAL_ALIGNMENT_RIGHT, 108, 13, Color("#CBD5E1"))

		var ok := _can_submit()
		_submit_rect = Rect2((w - 220.0) * 0.5, h - 58.0, 220.0, 44.0)
		GameDB.draw_pill(self, _submit_rect, (Color("#1F7A5C") if _hover_id == "submit" else Color("#23785E")) if ok else Color("#334155"), Color("#6EE7B7") if ok else Color(0, 0, 0, 0), 1, 12)
		if (mode == "morning_buy" or prompt_kind == "peek_buy_top") and not selected_ids.is_empty():
			var pay_sta := selected_ids.size() * cost_per_card if mode == "morning_buy" else cost_per_card
			var b_lbl := "购买"
			var b_tw := GameDB.font_bold.get_string_size(b_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var c_str := "-%d" % pay_sta
			var c_tw := GameDB.font_num.get_string_size(c_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var tot_bw := b_tw + 8.0 + 18.0 + 4.0 + c_tw
			var bsx := _submit_rect.position.x + (_submit_rect.size.x - tot_bw) * 0.5
			draw_string(GameDB.font_bold, Vector2(bsx, _submit_rect.position.y + 28.0), b_lbl, HORIZONTAL_ALIGNMENT_LEFT, b_tw + 4.0, 15, Color("#FFFFFF"))
			var sta_ic_b := GameDB.get_res_icon("stamina")
			if sta_ic_b != null:
				draw_texture_rect(sta_ic_b, Rect2(bsx + b_tw + 8.0, _submit_rect.position.y + 13.0, 18.0, 18.0), false)
			draw_string(GameDB.font_num, Vector2(bsx + b_tw + 30.0, _submit_rect.position.y + 28.5), c_str, HORIZONTAL_ALIGNMENT_LEFT, c_tw + 6.0, 15, Color("#FDE047"))
		else:
			var btn_txt := "跳过" if (mode == "morning_buy" or prompt_kind == "peek_buy_top") else "确认"
			var btn_fg := Color("#FFFFFF")
			if tutorial_lock_minimize_and_require_pick and mode == "morning_buy" and selected_ids.is_empty():
				btn_txt = "请先选牌"
				btn_fg = Color("#94A3B8")
			draw_string(GameDB.font_bold, Vector2(_submit_rect.position.x, _submit_rect.position.y + 28.0), btn_txt, HORIZONTAL_ALIGNMENT_CENTER, _submit_rect.size.x, 15, btn_fg)


class MilestonesAndArchiveDrawer extends Control:
	signal milestone_claim_requested(milestone_id: String)
	signal award_fund_requested(award_id: String)

	var tab: String = "milestones"
	var milestones_data: Array = []
	var awards_data: Array = []
	var played_cards: Array = []
	var personal_red_cards: Array = []
	var discard_cards: Array = []
	var logs_data: Array = []
	var card_page: int = 0
	var local_player_id: String = "p1"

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

	func open_drawer(which_tab: String, ms: Array, aws: Array, p_cards: Array, d_cards: Array, logs: Array = [], red_cards: Array = []) -> void:
		tab = which_tab
		milestones_data = ms
		awards_data = aws
		played_cards = []
		personal_red_cards = red_cards.duplicate()
		if personal_red_cards.is_empty():
			for raw_c in p_cards:
				var cs := String(raw_c) if typeof(raw_c) != TYPE_DICTIONARY else String(raw_c.get("id", ""))
				var cdef: Dictionary = GameDB.cards_by_id.get(cs, {})
				if String(cdef.get("type", "")) == "red":
					personal_red_cards.append(cs)
				else:
					played_cards.append(cs)
		else:
			played_cards = p_cards.duplicate()
		discard_cards = d_cards
		logs_data = logs
		card_page = 0
		visible = true
		_rebuild_archive_cards()
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			modulate.a = 0.0
			var tw_o := create_tween()
			tw_o.tween_property(self, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			modulate.a = 1.0
		queue_redraw()

	func set_perspective(local_pid: String = "p1", _two_player: bool = false) -> void:
		local_player_id = local_pid if local_pid != "" else "p1"
		if visible:
			queue_redraw()

	func _is_self_owner(owner_key: String) -> bool:
		var low := owner_key.strip_edges().to_lower()
		if low == "" or low == local_player_id.to_lower():
			return true
		if local_player_id.to_lower() == "p1" and (low == "1" or low == "teal" or low == "blue"):
			return true
		if local_player_id.to_lower() == "p2" and (low == "2" or low == "amber" or low == "pink" or low == "orange"):
			return true
		return false

	func _draw_owner_badge(center: Vector2, is_self: bool) -> void:
		if is_self:
			draw_circle(center, 6.2, Color("#FFFFFF"))
			draw_circle(center, 4.8, Color("#2563EB"))
		else:
			var r_out := 6.6
			var r_in := 5.0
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

	func _clear_cards() -> void:
		for c in _card_nodes:
			if is_instance_valid(c):
				c.queue_free()
		_card_nodes.clear()

	func _current_card_list() -> Array:
		if tab == "played":
			return played_cards
		if tab == "played_red":
			return personal_red_cards
		if tab == "discard":
			return discard_cards
		return []

	func _rebuild_archive_cards() -> void:
		_clear_cards()
		if not visible or (tab != "played" and tab != "played_red" and tab != "discard"):
			return
		var src_list := _current_card_list()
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
					if (_tab_rects[k] as Rect2).has_point(mpos):
						hk = "t:" + k
				for k in _action_rects.keys():
					if (_action_rects[k] as Rect2).has_point(mpos):
						hk = "a:" + k
				for k in _page_rects.keys():
					if (_page_rects[k] as Rect2).has_point(mpos):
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
				if (_tab_rects[k] as Rect2).has_point(mpos):
					Sfx.play_button()
					tab = String(k)
					card_page = 0
					_rebuild_archive_cards()
					queue_redraw()
					return
			for pk in _page_rects.keys():
				if (_page_rects[pk] as Rect2).has_point(mpos):
					Sfx.play_button()
					card_page += (-1 if String(pk) == "prev" else 1)
					_rebuild_archive_cards()
					queue_redraw()
					return
			for k in _action_rects.keys():
				if (_action_rects[k] as Rect2).has_point(mpos):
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
		draw_rect(Rect2(0, 0, size.x, size.y), Color(0.03, 0.05, 0.09, 0.74), true)

		var box := Rect2(260, 86, 1400, 888)
		GameDB.draw_panel_pod(self, box, GameDB.COL_PORCELAIN, Color("#60A5FA"), 18, 28, 0.50, 2)

		var head_sb := StyleBoxFlat.new()
		head_sb.bg_color = GameDB.COL_SLATE_DARK
		head_sb.corner_radius_top_left = 18
		head_sb.corner_radius_top_right = 18
		head_sb.border_width_bottom = 2
		head_sb.border_color = Color("#3B82B6")
		head_sb.anti_aliasing = true
		draw_style_box(head_sb, Rect2(box.position.x, box.position.y, box.size.x, 62))

		var tabs := [
			{"k": "milestones", "l": "里程碑与奖项"},
			{"k": "played", "l": "绿牌与蓝牌 %d" % played_cards.size()},
			{"k": "played_red", "l": "红牌 %d" % personal_red_cards.size()},
			{"k": "discard", "l": "弃牌堆 %d" % discard_cards.size()},
			{"k": "logs", "l": "行动记录 %d" % logs_data.size()}
		]
		var tx := box.position.x + 22.0
		for tb in tabs:
			var tk := String(tb["k"])
			var tl := String(tb["l"])
			var tw := GameDB.font_bold.get_string_size(tl, HORIZONTAL_ALIGNMENT_CENTER, -1, 14).x + 30.0
			var tr := Rect2(tx, box.position.y + 13, tw, 36)
			_tab_rects[tk] = tr
			var sel := (tab == tk)
			var tab_bg := Color("#B83342") if (sel and tk == "played_red") else (Color("#286684") if sel else Color("#232A38"))
			GameDB.draw_pill(self, tr, tab_bg, Color("#93C5FD") if sel else Color("#3B465A"), 1, 10)
			draw_string(GameDB.font_bold, Vector2(tx, tr.position.y + 24), tl, HORIZONTAL_ALIGNMENT_CENTER, tw, 14, Color("#FFFFFF"))
			tx += tw + 8.0

		_close_rect = Rect2(box.end.x - 102, box.position.y + 13, 78, 36)
		GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_k == "close" else Color("#262E3D"), Color("#FB7185") if _hover_k == "close" else Color("#475569"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 24), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 78, 14, Color("#FFFFFF"))

		match tab:
			"milestones":
				_draw_ms_and_awards(box)
			"logs":
				_draw_clinical_logs(box)
			_:
				_draw_card_pagination(box, _current_card_list())

	const METRIC_LABELS := {
		"total_lit_and_outside_nodes": "点亮房间与院外坐标",
		"lit_nodes": "点亮房间",
		"truth_tags": "真相标志",
		"autonomy_seats": "常驻标记",
		"in_play_cards": "在场绿牌与蓝牌",
		"bond_value": "羁绊值",
		"bond_tags": "在场羁绊标志",
		"sanity_value": "理智值",
		"sanity_freedom_tags": "在场理智与自由标志",
		"sub_resources_stock": "四项副资源库存",
		"exp_value": "实验价值",
		"settled_events": "已打出红牌",
		"algebraic_attributes": "六项属性总和",
		"inner_lit_nodes": "中环与中枢房间",
		"map_total_vp": "房间与院外坐标因果力",
		"item_outside_tags": "物品与外界标志"
	}

	func _draw_karma_vp_badge(x: float, cy: float, vp_gain: int = 6) -> void:
		var br := Rect2(x, cy - 11.5, 54.0, 23.0)
		GameDB.draw_pill(self, br, Color("#341B08"), Color("#F59E0B"), 1, 11)
		var km_ic := GameDB.get_res_icon("karma")
		if km_ic == null:
			km_ic = GameDB.get_icon("tree_emblem")
		if km_ic != null:
			draw_texture_rect(km_ic, Rect2(br.position.x + 6.5, cy - 7.5, 15.0, 15.0), false)
		draw_string(GameDB.font_num, Vector2(br.position.x + 23.5, cy + 5.0), "+%d" % vp_gain, HORIZONTAL_ALIGNMENT_LEFT, 26.0, 13, Color("#FEF08A"))

	func _draw_ms_and_awards(box: Rect2) -> void:
		var claimed_cnt := 0
		for m_chk in milestones_data:
			if not String((m_chk as Dictionary).get("claimed_by", "")).is_empty():
				claimed_cnt += 1
		var funded_cnt := 0
		for a_chk in awards_data:
			if not String((a_chk as Dictionary).get("funded_by", "")).is_empty():
				funded_cnt += 1

		var ms_vp_disp := int((milestones_data[0] as Dictionary).get("vp", 6)) if not milestones_data.is_empty() else 6
		var aw_vp_disp := int((awards_data[0] as Dictionary).get("first_place_vp", 6)) if not awards_data.is_empty() else 6
		var inner_w := box.size.x - 64.0

		var y := box.position.y + 84.0
		var ms_hdr_txt := "里程碑 · %d/3" % claimed_cnt
		var ms_hdr_w := GameDB.font_bold.get_string_size(ms_hdr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32.0, y + 16.0), ms_hdr_txt, HORIZONTAL_ALIGNMENT_LEFT, ms_hdr_w + 10.0, 16, GameDB.COL_INK)
		_draw_karma_vp_badge(box.position.x + 42.0 + ms_hdr_w, y + 10.0, ms_vp_disp)
		y += 32.0
		var ms_cnt := milestones_data.size()
		var ms_row0_cnt := 3 if ms_cnt == 5 else mini(3, maxi(1, ms_cnt))
		if ms_cnt > 6:
			ms_row0_cnt = int(ceil(float(ms_cnt) / 3.0))
			ms_row0_cnt = 3
		for i in range(ms_cnt):
			var row_i := i / 3
			var col_i := i % 3
			var cols_here := mini(3, ms_cnt - row_i * 3)
			var cw := (inner_w - 16.0 * float(maxi(0, cols_here - 1))) / float(maxi(1, cols_here))
			var m: Dictionary = milestones_data[i]
			var mid := String(m.get("id", ""))
			var m_cost := int(m.get("stamina_cost", 8))
			var rx := box.position.x + 32.0 + float(col_i) * (cw + 16.0)
			var ry := y + float(row_i) * 118.0
			var mr := Rect2(rx, ry, cw, 106)
			var owner_s := String(m.get("claimed_by", ""))
			var is_self_ms := _is_self_owner(owner_s)
			var own_col_ms := Color("#2563EB") if is_self_ms else Color("#EA580C")
			var can_c := bool(m.get("can_claim", false))
			var bd := own_col_ms if not owner_s.is_empty() else (Color("#10B981") if can_c else Color("#CBD5E1"))
			GameDB.draw_pill(self, mr, Color("#FFFFFF"), bd, 2 if (can_c or not owner_s.is_empty()) else 1, 12)
			draw_string(GameDB.font_bold, Vector2(rx + 16, ry + 30), String(m.get("name", mid)), HORIZONTAL_ALIGNMENT_LEFT, cw - 124, 16, GameDB.COL_INK)
			var cur_v := int(m.get("current", 0))
			var tgt_v := maxi(1, int(m.get("target", 1)))
			var m_lbl := String(METRIC_LABELS.get(String(m.get("metric", "")), "进度"))
			draw_string(GameDB.font_sans, Vector2(rx + 16, ry + 56), "%s：%d / %d" % [m_lbl, cur_v, tgt_v], HORIZONTAL_ALIGNMENT_LEFT, cw - 140, 13, GameDB.COL_TEXT)
			var pbar := Rect2(rx + 16, ry + 76, cw - 156, 6)
			GameDB.draw_pill(self, pbar, Color("#E2E8F0"), Color(0, 0, 0, 0), 0, 3)
			var ratio := clampf(float(cur_v) / float(tgt_v), 0.0, 1.0)
			if ratio > 0.01:
				GameDB.draw_pill(self, Rect2(pbar.position, Vector2(maxf(6.0, pbar.size.x * ratio), 6)), Color("#10B981"), Color(0, 0, 0, 0), 0, 3)

			if not owner_s.is_empty():
				_draw_owner_badge(Vector2(mr.end.x - 68.0, ry + 25.0), is_self_ms)
				draw_string(GameDB.font_bold, Vector2(mr.end.x - 56, ry + 30), "已宣告", HORIZONTAL_ALIGNMENT_RIGHT, 42, 12, own_col_ms)
			elif can_c:
				var brect := Rect2(mr.end.x - 122, ry + 58, 108, 34)
				_action_rects["ms:" + mid] = brect
				GameDB.draw_pill(self, brect, Color("#1F7A5C"), Color("#6EE7B7"), 1, 10)
				draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 22), "%d体力宣告" % m_cost, HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#FFFFFF"))

		y += ceil(float(maxi(1, ms_cnt)) / 3.0) * 118.0 + 28.0
		var aw_hdr_txt := "奖项 · %d/3" % funded_cnt
		var aw_hdr_w := GameDB.font_bold.get_string_size(aw_hdr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32.0, y + 16.0), aw_hdr_txt, HORIZONTAL_ALIGNMENT_LEFT, aw_hdr_w + 10.0, 16, GameDB.COL_INK)
		_draw_karma_vp_badge(box.position.x + 42.0 + aw_hdr_w, y + 10.0, aw_vp_disp)
		y += 32.0
		var aw_cnt := awards_data.size()
		for i in range(aw_cnt):
			var row_a := i / 3
			var col_a := i % 3
			var cols_a := mini(3, aw_cnt - row_a * 3)
			var cw_a := (inner_w - 16.0 * float(maxi(0, cols_a - 1))) / float(maxi(1, cols_a))
			var a: Dictionary = awards_data[i]
			var aid := String(a.get("id", ""))
			var rx := box.position.x + 32.0 + float(col_a) * (cw_a + 16.0)
			var ry := y + float(row_a) * 118.0
			var ar := Rect2(rx, ry, cw_a, 106)
			var f_by := String(a.get("funded_by", ""))
			var is_self_aw := _is_self_owner(f_by)
			var own_col_aw := Color("#2563EB") if is_self_aw else Color("#EA580C")
			var can_f := bool(a.get("can_fund", false))
			var f_cost := int(a.get("next_cost", 6))
			GameDB.draw_pill(self, ar, Color("#FFFFFF"), own_col_aw if not f_by.is_empty() else Color("#CBD5E1"), 2 if not f_by.is_empty() else 1, 12)
			draw_string(GameDB.font_bold, Vector2(rx + 16, ry + 30), String(a.get("name", aid)), HORIZONTAL_ALIGNMENT_LEFT, cw_a - 124, 16, GameDB.COL_INK)
			var a_lbl := String(METRIC_LABELS.get(String(a.get("metric", "")), ""))
			var a_desc := (a_lbl + " · " if not a_lbl.is_empty() else "") + String(a.get("desc", "数值：%d" % int(a.get("current", 0))))
			draw_string(GameDB.font_sans, Vector2(rx + 16, ry + 58), a_desc, HORIZONTAL_ALIGNMENT_LEFT, cw_a - 144, 13, GameDB.COL_TEXT)
			if not f_by.is_empty():
				_draw_owner_badge(Vector2(ar.end.x - 68.0, ry + 25.0), is_self_aw)
				draw_string(GameDB.font_bold, Vector2(ar.end.x - 56, ry + 30), "已锁定", HORIZONTAL_ALIGNMENT_RIGHT, 42, 12, own_col_aw)
			elif can_f:
				var brect2 := Rect2(ar.end.x - 128, ry + 58, 114, 34)
				_action_rects["aw:" + aid] = brect2
				GameDB.draw_pill(self, brect2, Color("#D97706"), Color("#FDE68A"), 1, 10)
				draw_string(GameDB.font_bold, Vector2(brect2.position.x, brect2.position.y + 22), "%d体力锁定" % f_cost, HORIZONTAL_ALIGNMENT_CENTER, 114, 13, Color("#FFFFFF"))

	func _draw_card_pagination(box: Rect2, list: Array) -> void:
		if list.is_empty():
			var empty_msg := "尚未打出红牌" if tab == "played_red" else ("弃牌堆为空" if tab == "discard" else "尚未打出绿牌或蓝牌")
			draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), empty_msg, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, GameDB.COL_MUTED)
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
			GameDB.draw_pill(self, prev_r, GameDB.COL_SLATE_MID if card_page > 0 else Color("#CBD5E1"), Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(prev_r.position.x, prev_r.position.y + 23), "上一页", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color("#FFFFFF"))
			draw_string(GameDB.font_num, Vector2(box.get_center().x - 48, box.end.y - 30), "%d / %d" % [card_page + 1, total_pages], HORIZONTAL_ALIGNMENT_CENTER, 96, 15, GameDB.COL_INK)
			GameDB.draw_pill(self, next_r, GameDB.COL_SLATE_MID if card_page < total_pages - 1 else Color("#CBD5E1"), Color(0, 0, 0, 0), 0, 10)
			draw_string(GameDB.font_bold, Vector2(next_r.position.x, next_r.position.y + 23), "下一页", HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color("#FFFFFF"))

	func _draw_clinical_logs(box: Rect2) -> void:
		if logs_data.is_empty():
			draw_string(GameDB.font_sans, Vector2(box.position.x, box.get_center().y), "本局尚无行动记录", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, GameDB.COL_MUTED)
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
			GameDB.draw_pill(self, row, Color("#FFFFFF") if idx % 2 == 0 else Color("#EEF2F7"), Color("#D6DEE8"), 1, 8)
			draw_string(GameDB.font_sans, Vector2(row.position.x + 16, row.position.y + 24), line_txt, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 32, 13, GameDB.COL_INK if idx == 0 else GameDB.COL_TEXT)
			y += 42.0
