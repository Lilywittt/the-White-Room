class_name TabletopStrips
extends RefCounted

## 《白屋 · 硬核模式》白瓷长桌面实体组件集
## 1. SandtableBoardTray：长桌面首屏一体式阳极氧化冷铝外包框与三仓下沉石板底盘
## 2. StickyTurnDeckPod：左侧固定悬浮的抽牌堆、弃牌堆、舍弃槽与结束今日行动开关
## 3. StandardActionStrip：50px 立体机械按键槽与骨瓷键帽公共行动条
## 4. FirstScreenBlueStrip：首屏 8 列 172×108 紧凑在场蓝牌仪器台（空时 0px）
## 5. MilestonesAwardsPlaqueStrip：末端默认折叠 42px / 展开 124px 深钢铭牌匣
## 6. TabletopTableauZone：7 列原尺寸（188×268）已打出绿牌与已结算红牌陈列槽（空时 0px）


class SandtableBoardTray extends Control:
	var left_rib_x: float = 282.0
	var right_rib_x: float = 1206.0

	func _init() -> void:
		custom_minimum_size = Vector2(1488.0, 452.0)
		size = Vector2(1488.0, 452.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = false

	func _ready() -> void:
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw_countersunk_rivet(c: Vector2) -> void:
		draw_circle(c + Vector2(0.0, 0.8), 4.2, Color(1.0, 1.0, 1.0, 0.45))
		draw_circle(c, 3.6, Color("#526071"))
		draw_arc(c, 3.6, 0.0, TAU, 20, Color("#3B4756"), 1.0, true)
		draw_circle(c - Vector2(0.8, 0.8), 1.1, Color("#8594A6"))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 8.0 or h <= 8.0:
			return

		# 底层冷瓷漫射接触阴影
		GameDB.draw_pill(self, Rect2(1.5, 3.5, w, h), Color(0.05, 0.08, 0.13, 0.14), Color(0, 0, 0, 0), 0, 16)

		# 一体式阳极氧化冷铝外包框 #9AA7B8（圆角 16px，外描边 #7A8799，顶高光 #EEF3F8）
		GameDB.draw_pill(self, Rect2(0.0, 0.0, w, h), Color("#9AA7B8"), Color("#7A8799"), 2, 16)
		draw_line(Vector2(16.0, 1.6), Vector2(w - 16.0, 1.6), Color("#EEF3F8"), 1.4, true)

		# 内缩 4px 深石板下沉凹槽底 #AEB9C7
		var basin := Rect2(4.0, 4.0, w - 8.0, h - 8.0)
		GameDB.draw_pill(self, basin, Color("#AEB9C7"), Color("#8694A6"), 1, 12)

		# 顶部 10px 内投暗影
		var sh_l := basin.position.x + 8.0
		var sh_r := basin.end.x - 8.0
		var sh_t := basin.position.y + 1.0
		var sh_b := sh_t + 10.0
		draw_polygon(
			PackedVector2Array([Vector2(sh_l, sh_t), Vector2(sh_r, sh_t), Vector2(sh_r, sh_b), Vector2(sh_l, sh_b)]),
			PackedColorArray([Color(0.06, 0.09, 0.14, 0.22), Color(0.06, 0.09, 0.14, 0.22), Color(0.06, 0.09, 0.14, 0.0), Color(0.06, 0.09, 0.14, 0.0)])
		)

		# 底沿 1px 受光白唇线
		draw_line(Vector2(14.0, h - 4.2), Vector2(w - 14.0, h - 4.2), Color(1.0, 1.0, 1.0, 0.76), 1.0, true)

		# 左右中三仓纵向 3px 金属分隔脊（x = 282.0 与 x = 1206.0）
		for rx in [left_rib_x, right_rib_x]:
			if rx > 12.0 and rx < w - 12.0:
				draw_rect(Rect2(rx - 1.5, basin.position.y + 1.0, 3.0, basin.size.y - 2.0), Color("#7F8EA1"), true)
				draw_line(Vector2(rx - 1.5, basin.position.y + 2.0), Vector2(rx - 1.5, basin.end.y - 2.0), Color("#DCE4EE", 0.72), 1.0)
				draw_line(Vector2(rx + 1.5, basin.position.y + 2.0), Vector2(rx + 1.5, basin.end.y - 2.0), Color("#526071", 0.58), 1.0)

		# 四角暗钢沉头铆钉 #526071
		for rv in [Vector2(11.5, 11.5), Vector2(w - 11.5, 11.5), Vector2(11.5, h - 11.5), Vector2(w - 11.5, h - 11.5)]:
			_draw_countersunk_rivet(rv)


class StickyTurnDeckPod extends Control:
	signal open_discard_viewer()
	signal shred_clicked()
	signal pass_turn_clicked()
	signal filter_target_clicked(target_key: String)

	var deck_count: int = 0
	var discard_count: int = 0
	var discard_stamina_gain: int = 1
	var can_pass: bool = true
	var actions_taken_in_turn: int = 0
	var unused_opp_count: int = 0
	var batch_discard_active: bool = false
	var shred_hovered: bool = false
	var discard_target_active: bool = false
	var _highlighted_actions: Dictionary = {}
	var _active_filter_target: String = ""

	var _deck_rect: Rect2 = Rect2()
	var _discard_rect: Rect2 = Rect2()
	var _shred_rect: Rect2 = Rect2()
	var _pass_rect: Rect2 = Rect2()
	var _hover_key: String = ""
	var _pulse_t: float = 0.0
	var _discard_pulse: float = 0.0
	var _pulse_accum: float = 0.0
	var _deck_reveal_alpha: float = 1.0
	var _pass_reveal_alpha: float = 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(344.0, 192.0)
		size = Vector2(344.0, 192.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false
		_sync_sub_rects()

	func _sync_sub_rects() -> void:
		var w := size.x if size.x > 40.0 else 344.0
		var col_w := (w - 32.0) / 3.0
		var stack_y := 10.0
		var stack_h := 110.0
		_deck_rect = Rect2(10.0, stack_y, col_w, stack_h)
		_discard_rect = Rect2(16.0 + col_w, stack_y, col_w, stack_h)
		_shred_rect = Rect2(22.0 + col_w * 2.0, stack_y, col_w, stack_h)
		_pass_rect = Rect2(10.0, 128.0, w - 20.0, 54.0)

	static func _mod_alpha(col: Color, mult: float) -> Color:
		return Color(col.r, col.g, col.b, col.a * mult)

	func set_zone_reveal_alphas(deck_a: float, pass_a: float) -> void:
		var da := clampf(deck_a, 0.0, 1.0)
		var pa := clampf(pass_a, 0.0, 1.0)
		if absf(da - _deck_reveal_alpha) <= 0.004 and absf(pa - _pass_reveal_alpha) <= 0.004:
			return
		_deck_reveal_alpha = da
		_pass_reveal_alpha = pa
		mouse_filter = Control.MOUSE_FILTER_IGNORE if maxf(da, pa) < 0.05 else Control.MOUSE_FILTER_STOP
		if maxf(da, pa) < 0.05:
			_hover_key = ""
		queue_redraw()

	func _ready() -> void:
		set_process(true)
		queue_redraw()

	func sync_pod(data: Dictionary) -> void:
		deck_count = int(data.get("deck_count", deck_count))
		var next_disc := int(data.get("discard_count", discard_count))
		if next_disc > discard_count and is_inside_tree():
			_discard_pulse = 1.0
		discard_count = next_disc
		discard_stamina_gain = maxi(1, int(data.get("discard_stamina_gain", discard_stamina_gain)))
		can_pass = bool(data.get("can_pass", can_pass))
		actions_taken_in_turn = int(data.get("actions_taken_in_turn", actions_taken_in_turn))
		unused_opp_count = int(data.get("unused_opp", unused_opp_count))
		batch_discard_active = bool(data.get("batch_discard_active", batch_discard_active))
		if data.has("discard_target_active"):
			discard_target_active = bool(data["discard_target_active"])
		if data.has("active_filter_target"):
			_active_filter_target = String(data["active_filter_target"])
		if data.has("highlighted_actions") and typeof(data["highlighted_actions"]) == TYPE_ARRAY:
			_highlighted_actions.clear()
			for raw_a in data["highlighted_actions"]:
				var s := String(raw_a).strip_edges()
				if s == "discard" or s == "discard_card" or s == "discard_cards":
					_highlighted_actions["discard_card"] = true
				elif not s.is_empty():
					_highlighted_actions[s] = true
		queue_redraw()

	func set_shred_hovered(flag: bool) -> void:
		if shred_hovered != flag:
			shred_hovered = flag
			queue_redraw()

	func set_discard_target_active(flag: bool) -> void:
		if discard_target_active != flag:
			discard_target_active = flag
			queue_redraw()

	func pulse_discard_pile() -> void:
		_discard_pulse = 1.0
		queue_redraw()

	func get_deck_global_pos() -> Vector2:
		return global_position + _deck_rect.get_center()

	func get_discard_global_pos() -> Vector2:
		return global_position + _discard_rect.get_center()

	func get_discard_global_rect() -> Rect2:
		return Rect2(global_position + _discard_rect.position, _discard_rect.size)

	func get_shred_global_rect() -> Rect2:
		return Rect2(global_position + _shred_rect.position, _shred_rect.size)

	func get_pass_button_global_rect() -> Rect2:
		return Rect2(global_position + Vector2(10.0, 128.0), Vector2(size.x - 20.0, 54.0))

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse_t += delta
		if _discard_pulse > 0.0:
			_discard_pulse = maxf(0.0, _discard_pulse - delta * 3.8)
			_pulse_accum = 0.0
			queue_redraw()
			return
		var dirty := (
			shred_hovered
			or batch_discard_active
			or discard_target_active
			or actions_taken_in_turn >= 1
			or discard_stamina_gain >= 2
			or not _highlighted_actions.is_empty()
			or _active_filter_target == "card"
		)
		if dirty:
			_pulse_accum += delta
			if _pulse_accum >= 0.042:
				_pulse_accum = fmod(_pulse_accum, 0.042)
				queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_hover_key = ""
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		_sync_sub_rects()
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			if _pass_reveal_alpha >= 0.98 and _pass_rect.has_point(mpos):
				hk = "pass"
			elif _deck_reveal_alpha >= 0.98 and _discard_rect.has_point(mpos):
				hk = "discard"
			elif _deck_reveal_alpha >= 0.98 and _shred_rect.has_point(mpos):
				hk = "shred"
			elif _deck_reveal_alpha >= 0.98 and _deck_rect.has_point(mpos):
				hk = "deck"
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hk.is_empty() else Control.CURSOR_ARROW
			if hk != _hover_key:
				_hover_key = hk
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			if _deck_reveal_alpha >= 0.98 and _deck_rect.has_point(mpos):
				Sfx.play_chip_clink(1)
				filter_target_clicked.emit("card")
				accept_event()
				return
			if _deck_reveal_alpha >= 0.98 and _discard_rect.has_point(mpos):
				Sfx.play_button()
				open_discard_viewer.emit()
				accept_event()
				return
			if _deck_reveal_alpha >= 0.98 and _shred_rect.has_point(mpos):
				Sfx.play_button()
				shred_clicked.emit()
				accept_event()
				return
			if _pass_reveal_alpha >= 0.98 and _pass_rect.has_point(mpos):
				if can_pass:
					Sfx.play_button()
					pass_turn_clicked.emit()
				else:
					Sfx.play_error()
				accept_event()
				return

	func _draw() -> void:
		var w := size.x
		var h := size.y
		_sync_sub_rects()
		var da := _deck_reveal_alpha
		var pa := _pass_reveal_alpha
		if da <= 0.004 and pa <= 0.004:
			return
		var breath := 0.5 + 0.5 * sin(_pulse_t * 4.6)
		var col_w := _deck_rect.size.x
		var stack_h := _deck_rect.size.y

		if da >= 0.995 and pa >= 0.995:
			GameDB.draw_panel_pod(self, Rect2(0, 0, w, h), GameDB.COL_PORCELAIN, Color("#C4CDD8"), 16, 14, 0.22, 1)
		elif da <= 0.004:
			GameDB.draw_panel_pod(self, Rect2(0.0, 118.0, w, h - 118.0), _mod_alpha(GameDB.COL_PORCELAIN, pa), _mod_alpha(Color("#C4CDD8"), pa), 16, 12, 0.20 * pa, 1)
		else:
			var shell_a := maxf(da, pa)
			var top_y := lerpf(118.0, 0.0, da)
			GameDB.draw_panel_pod(self, Rect2(0.0, top_y, w, h - top_y), _mod_alpha(GameDB.COL_PORCELAIN, shell_a), _mod_alpha(Color("#C4CDD8"), shell_a), 16, 14, 0.22 * shell_a, 1)

		if da > 0.004:
			# 1. 抽牌堆
			var deck_hov := (_hover_key == "deck") and da >= 0.98
			var deck_sel := (_active_filter_target == "card")
			if deck_sel:
				GameDB.draw_pill(self, Rect2(_deck_rect.position - Vector2(3, 3), _deck_rect.size + Vector2(6, 6)), _mod_alpha(Color("#38BDF8", lerpf(0.16, 0.34, breath)), da), _mod_alpha(Color("#38BDF8"), da), 1, 13)
			for layer in range(3, -1, -1):
				var off := Vector2(-layer * 1.5, -layer * 1.6)
				var r := Rect2(_deck_rect.position + Vector2(6, 6) + off, Vector2(col_w - 12, stack_h - 10))
				var bd_d := Color("#60A5FA") if (deck_hov or deck_sel) else Color("#4E5D73")
				GameDB.draw_pill(self, r, _mod_alpha(Color("#171B24") if layer == 0 else Color("#272F3F"), da), _mod_alpha(bd_d, da), 1, 10)
			var tree_back := GameDB.get_icon("tree_emblem")
			if tree_back != null:
				draw_texture_rect(tree_back, Rect2(_deck_rect.get_center().x - 13, _deck_rect.position.y + 15, 26, 26), false, Color(1, 1, 1, 0.86 * da))
			draw_string(GameDB.font_bold, Vector2(_deck_rect.position.x, _deck_rect.end.y - 34), "抽牌堆", HORIZONTAL_ALIGNMENT_CENTER, col_w, 14, _mod_alpha(Color("#CBD5E1"), da))
			draw_string(GameDB.font_num, Vector2(_deck_rect.position.x, _deck_rect.end.y - 12), str(deck_count), HORIZONTAL_ALIGNMENT_CENTER, col_w, 19, _mod_alpha(Color("#93C5FD"), da))

			# 2. 弃牌堆
			var disc_hov := (_hover_key == "discard") and da >= 0.98
			var pop_off := _discard_pulse * 3.0
			var d_box := Rect2(_discard_rect.position + Vector2(3.0 - pop_off * 0.5, 4.0 - pop_off * 0.5), Vector2(col_w - 6.0 + pop_off, stack_h - 8.0 + pop_off))
			if discard_target_active or _discard_pulse > 0.02:
				var ring_col := Color("#22B8CF") if discard_target_active else Color("#38BDF8")
				var ring_a := lerpf(0.20, 0.42, breath) if discard_target_active else (_discard_pulse * 0.42)
				GameDB.draw_pill(self, Rect2(d_box.position - Vector2(4, 4), d_box.size + Vector2(8, 8)), _mod_alpha(Color(ring_col.r, ring_col.g, ring_col.b, ring_a), da), _mod_alpha(ring_col, da), 2, 13)
			var d_bg := Color("#E6F7FA") if discard_target_active else (Color("#EEF4FA") if disc_hov else Color("#FFFFFF"))
			var d_bd := Color("#0891B2") if discard_target_active else (Color("#286684") if disc_hov else Color("#C4CDD8"))
			GameDB.draw_pill(self, d_box, _mod_alpha(d_bg, da), _mod_alpha(d_bd, da), 2 if (disc_hov or discard_target_active) else 1, 10)
			var disc_ic := GameDB.get_res_icon("discard")
			if disc_ic != null:
				draw_texture_rect(disc_ic, Rect2(_discard_rect.get_center().x - 13, _discard_rect.position.y + 15, 26, 26), false, Color(1, 1, 1, da))
			draw_string(GameDB.font_bold, Vector2(_discard_rect.position.x, _discard_rect.end.y - 34), "弃牌堆", HORIZONTAL_ALIGNMENT_CENTER, col_w, 14, _mod_alpha(Color("#0E7490") if discard_target_active else GameDB.COL_INK, da))
			draw_string(GameDB.font_num, Vector2(_discard_rect.position.x, _discard_rect.end.y - 12), str(discard_count), HORIZONTAL_ALIGNMENT_CENTER, col_w, 19, _mod_alpha(Color("#286684"), da))

			# 3. 舍弃槽
			var sh_active := (shred_hovered or batch_discard_active or (_hover_key == "shred")) and da >= 0.98
			var sh_boosted := discard_stamina_gain >= 2
			var sh_filter_hi := _highlighted_actions.has("discard_card")
			var s_box := Rect2(_shred_rect.position + Vector2(3, 4), Vector2(col_w - 6, stack_h - 8))
			if sh_boosted or sh_filter_hi or batch_discard_active or shred_hovered:
				var s_ring_col := Color("#D97706") if (batch_discard_active or shred_hovered) else Color("#F59E0B")
				GameDB.draw_pill(self, Rect2(s_box.position - Vector2(3.5, 3.5), s_box.size + Vector2(7.0, 7.0)), _mod_alpha(Color(s_ring_col.r, s_ring_col.g, s_ring_col.b, lerpf(0.16, 0.36, breath)), da), _mod_alpha(s_ring_col, da) if (batch_discard_active or shred_hovered) else Color(0, 0, 0, 0), 2 if (batch_discard_active or shred_hovered) else 0, 13)
			var s_bg := Color("#FEF3C7") if sh_active else (Color("#FFFBEB") if sh_boosted else Color("#FBF8F1"))
			var s_bd := Color("#D97706") if sh_active else (Color("#F59E0B") if (sh_boosted or sh_filter_hi) else Color("#D6CBB8"))
			GameDB.draw_pill(self, s_box, _mod_alpha(s_bg, da), _mod_alpha(s_bd, da), 2 if (sh_active or sh_boosted or sh_filter_hi) else 1, 10)
			var sta_ic := GameDB.get_res_icon("stamina")
			if sta_ic != null:
				draw_texture_rect(sta_ic, Rect2(_shred_rect.get_center().x - 13, _shred_rect.position.y + 13, 26, 26), false, Color(1, 1, 1, da))
			draw_string(GameDB.font_bold, Vector2(_shred_rect.position.x, _shred_rect.end.y - 36), "舍弃", HORIZONTAL_ALIGNMENT_CENTER, col_w, 14, _mod_alpha(Color("#92400E") if (sh_active or sh_boosted) else GameDB.COL_INK, da))

			var card_ic_sh := GameDB.get_res_icon("card")
			var eq_y := _shred_rect.end.y - 26.0
			var card_chip := Rect2(_shred_rect.position.x + 8.0, eq_y, 20.0, 18.0)
			GameDB.draw_pill(self, card_chip, _mod_alpha(Color("#EEF2F7"), da), _mod_alpha(Color("#94A3B8"), da), 1, 5)
			if card_ic_sh != null:
				draw_texture_rect(card_ic_sh, Rect2(card_chip.position.x + 2.0, card_chip.position.y + 1.0, 16.0, 16.0), false, Color(1, 1, 1, da))
			draw_string(GameDB.font_bold, Vector2(card_chip.end.x + 1.0, eq_y + 13.0), "➔", HORIZONTAL_ALIGNMENT_CENTER, 13.0, 11, _mod_alpha(Color("#92400E"), da))
			var sta_chip_x := card_chip.end.x + 15.0
			var sta_chip_w := maxf(38.0, _shred_rect.end.x - 7.0 - sta_chip_x)
			var sta_chip := Rect2(sta_chip_x, eq_y, sta_chip_w, 18.0)
			GameDB.draw_pill(self, sta_chip, _mod_alpha(Color("#78350F") if sh_boosted else Color("#FEF3C7"), da), _mod_alpha(Color("#FBBF24") if sh_boosted else Color("#F59E0B", 0.72), da), 1, 5)
			if sta_ic != null:
				draw_texture_rect(sta_ic, Rect2(sta_chip.position.x + 2.5, sta_chip.position.y + 1.5, 15.0, 15.0), false, Color(1, 1, 1, da))
			draw_string(GameDB.font_num, Vector2(sta_chip.position.x + 17.0, eq_y + 13.5), "+%d" % discard_stamina_gain, HORIZONTAL_ALIGNMENT_CENTER, sta_chip.size.x - 18.0, 12, _mod_alpha(Color("#FEF08A") if sh_boosted else Color("#B45309"), da))

		# 4. 结束今日行动按钮
		if pa > 0.004:
			var p_hov := (_hover_key == "pass") and can_pass and pa >= 0.98
			var pulse_ready := (0.5 + 0.5 * sin(_pulse_t * 4.2)) if actions_taken_in_turn >= 1 else 0.0
			var pass_bg := Color("#286684") if p_hov else Color("#181D27")
			if not can_pass:
				pass_bg = Color("#DCE3EC")
			var pass_bd := Color("#93C5FD") if (p_hov or pulse_ready > 0.5) else (Color("#4B6482") if can_pass else Color("#CBD5E1"))
			GameDB.draw_panel_pod(self, _pass_rect, _mod_alpha(pass_bg, pa), _mod_alpha(pass_bd, pa), 12, 8 if can_pass else 0, 0.24 * pa, 2 if p_hov else 1)

			var san_per_opp := maxi(1, int(GameDB.balance.get("idleOpportunitySanityRate", GameDB.balance.get("unusedOpportunitySanityRatio", 3))))
			var san_recover := unused_opp_count * san_per_opp
			if san_recover > 0 and can_pass:
				draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x + 18.0, _pass_rect.position.y + 34.0), "结束今日行动", HORIZONTAL_ALIGNMENT_LEFT, 172.0, 18, _mod_alpha(Color("#FFFFFF"), pa))
				var san_pill := Rect2(_pass_rect.end.x - 110.0, _pass_rect.position.y + 11.0, 96.0, 32.0)
				GameDB.draw_pill(self, san_pill, _mod_alpha(Color("#14B8A6", 0.22), pa), _mod_alpha(Color("#5EEAD4"), pa), 1, 16)
				draw_string(GameDB.font_bold, Vector2(san_pill.position.x, san_pill.position.y + 22.0), "+%d 理智" % san_recover, HORIZONTAL_ALIGNMENT_CENTER, 96.0, 14, _mod_alpha(Color("#99F6E4"), pa))
			else:
				draw_string(GameDB.font_bold, Vector2(_pass_rect.position.x, _pass_rect.position.y + 34.5), "结束今日行动", HORIZONTAL_ALIGNMENT_CENTER, _pass_rect.size.x, 19, _mod_alpha(Color("#FFFFFF") if can_pass else Color("#64748B"), pa))


class StandardActionStrip extends Control:
	signal standard_action_clicked(action_key: String)

	var std_actions: Array = []
	var madness_active: bool = false
	var breakout_ready: bool = false
	var active_action_key: String = ""
	var _highlighted_actions: Dictionary = {}
	var _std_rects: Dictionary = {}
	var _hover_ak: String = ""
	var _hover_pos: Vector2 = Vector2.ZERO
	var _pulse_t: float = 0.0
	var _tip_overlay: Control = null

	func _init() -> void:
		custom_minimum_size = Vector2(1472.0, 50.0)
		size = Vector2(1472.0, 50.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false

	func _ready() -> void:
		_tip_overlay = Control.new()
		_tip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_overlay.z_index = 230
		_tip_overlay.draw.connect(_draw_tip_overlay)
		add_child(_tip_overlay)
		set_process(true)
		queue_redraw()

	static func _normalize_ak(raw_key: String) -> String:
		var k := raw_key.strip_edges()
		match k:
			"cooperate", "cooperate_exp": return "cooperate_exp"
			"scout", "scout_route": return "scout_route"
			"cute", "act_cute": return "act_cute"
			"discard", "discard_card", "discard_cards": return "discard_card"
		return k

	func sync_strip(actions_list: Array, madness: bool = false, is_breakout_ready: bool = false, highlighted: Array = []) -> void:
		std_actions = actions_list.duplicate()
		madness_active = madness
		breakout_ready = is_breakout_ready
		_highlighted_actions.clear()
		for raw_id in highlighted:
			var nk := _normalize_ak(String(raw_id))
			if not nk.is_empty():
				_highlighted_actions[nk] = true
		queue_redraw()
		if _tip_overlay != null:
			_tip_overlay.queue_redraw()

	func set_highlighted_actions(action_ids: Array) -> void:
		_highlighted_actions.clear()
		for raw_id in action_ids:
			var nk := _normalize_ak(String(raw_id))
			if not nk.is_empty():
				_highlighted_actions[nk] = true
		queue_redraw()

	func set_active_action(ak: String) -> void:
		var norm := _normalize_ak(ak) if not ak.is_empty() else ""
		if active_action_key == norm:
			return
		active_action_key = norm
		queue_redraw()

	func get_action_button_global_rect(action_key: String) -> Rect2:
		var norm := _normalize_ak(action_key)
		for k in _std_rects.keys():
			if _normalize_ak(String(k)) == norm:
				var lr: Rect2 = _std_rects[k]
				return Rect2(global_position + lr.position, lr.size)
		var items := _visible_actions()
		if not items.is_empty():
			var cnt := items.size()
			var pad_x := 5.0
			var gap := 8.0
			var tile_w := (size.x - pad_x * 2.0 - gap * float(maxi(0, cnt - 1))) / float(cnt)
			for i in range(cnt):
				var it: Dictionary = items[i]
				if _normalize_ak(String(it.get("key", ""))) == norm:
					return Rect2(global_position + Vector2(pad_x + float(i) * (tile_w + gap), 4.0), Vector2(tile_w, size.y - 8.0))
		return Rect2(global_position, Vector2(220.0, size.y))

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var prev_t := _pulse_t
		_pulse_t += delta
		if madness_active or breakout_ready or not active_action_key.is_empty() or not _highlighted_actions.is_empty():
			if int(prev_t * 24.0) != int(_pulse_t * 24.0):
				queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_hover_ak = ""
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()
			if _tip_overlay != null:
				_tip_overlay.queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			_hover_pos = event.position
			var found := ""
			for ak in _std_rects.keys():
				if (_std_rects[ak] as Rect2).has_point(event.position):
					found = String(ak)
					break
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not found.is_empty() else Control.CURSOR_ARROW
			if found != _hover_ak:
				_hover_ak = found
				queue_redraw()
			if _tip_overlay != null:
				_tip_overlay.queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			for item in std_actions:
				var ak := String(item.get("key", ""))
				if _std_rects.has(ak) and (_std_rects[ak] as Rect2).has_point(event.position):
					if bool(item.get("ok", false)):
						Sfx.play_button()
						standard_action_clicked.emit(ak)
					else:
						Sfx.play_error()
					accept_event()
					return

	func _gain_spec(ak: String) -> Dictionary:
		var sa_cfg: Dictionary = GameDB.balance.get("standardActions", {}) if typeof(GameDB.balance.get("standardActions")) == TYPE_DICTIONARY else {}
		match _normalize_ak(ak):
			"meditate":
				var mg := int(sa_cfg.get("meditateSanityGain", 15))
				return {"icon": "sanity", "text": "+%d" % mg, "col": Color("#2DD4BF"), "hi_col": Color("#14B8A6")}
			"cuddle":
				var cg := int(sa_cfg.get("cuddleBondGain", 15))
				return {"icon": "bond", "text": "+%d" % cg, "col": Color("#F472B6"), "hi_col": Color("#EC4899")}
			"act_cute":
				return {"icon": "", "text": "自由 +1", "col": Color("#A5B4FC"), "hi_col": Color("#6366F1")}
			"sabotage":
				return {"icon": "chaos", "text": "+1", "col": Color("#FDA4AF"), "hi_col": Color("#F43F5E")}
			"cooperate_exp":
				return {"icon": "authority", "text": "+1", "col": Color("#93C5FD"), "hi_col": Color("#3B82F6")}
			"scout_route":
				return {"icon": "route", "text": "+1", "col": Color("#6EE7B7"), "hi_col": Color("#10B981")}
		return {"icon": "stamina", "text": "+1", "col": Color("#FDE68A"), "hi_col": Color("#F59E0B")}

	func _visible_actions() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for raw_it in std_actions:
			if typeof(raw_it) != TYPE_DICTIONARY:
				continue
			var it: Dictionary = raw_it
			var nk := _normalize_ak(String(it.get("key", "")))
			if nk == "discard_card":
				continue
			out.append(it)
		return out

	func _draw() -> void:
		_std_rects.clear()
		var items := _visible_actions()
		if items.is_empty():
			return
		var w := size.x
		var h := size.y
		var cnt := items.size()

		# 通长下沉暗槽 #B3BECC（圆角 12px，顶内阴影 + 底受光边）
		GameDB.draw_pill(self, Rect2(0.0, 0.0, w, h), Color("#B3BECC"), Color("#94A2B4"), 1, 12)
		draw_polygon(
			PackedVector2Array([Vector2(8.0, 1.0), Vector2(w - 8.0, 1.0), Vector2(w - 8.0, 7.0), Vector2(8.0, 7.0)]),
			PackedColorArray([Color(0.06, 0.09, 0.14, 0.18), Color(0.06, 0.09, 0.14, 0.18), Color(0.06, 0.09, 0.14, 0.0), Color(0.06, 0.09, 0.14, 0.0)])
		)
		draw_line(Vector2(10.0, h - 1.2), Vector2(w - 10.0, h - 1.2), Color(1.0, 1.0, 1.0, 0.68), 1.0, true)

		var pad_x := 5.0
		var gap := 8.0
		var tile_w := (w - pad_x * 2.0 - gap * float(maxi(0, cnt - 1))) / float(cnt)
		var breath := 0.5 + 0.5 * sin(_pulse_t * 4.5)

		for i in range(cnt):
			var it: Dictionary = items[i]
			var ak := String(it.get("key", ""))
			var nk := _normalize_ak(ak)
			var trect := Rect2(pad_x + float(i) * (tile_w + gap), 4.0, tile_w, h - 8.0)
			_std_rects[ak] = trect

			var ok := bool(it.get("ok", false))
			var is_hov := (_hover_ak == ak)
			var cost_v := int(it.get("cost", 10))
			var base_cost_v := int(it.get("base_cost", cost_v))
			var disc := cost_v < base_cost_v
			var gs := _gain_spec(nk)
			var gcol: Color = gs["col"]
			var hi_col: Color = gs["hi_col"]
			var is_filter_hi := _highlighted_actions.has(nk)
			var is_active_pick := (not active_action_key.is_empty() and nk == active_action_key)
			var is_cuddle_unlocked := (nk == "cuddle" and breakout_ready and ok)

			var face_r := trect
			if ok:
				# 底部 3.5px #8896A8 实体键座 + 微暖骨瓷键帽 #F5F3EE
				var base_col := Color("#D97706") if is_active_pick else (Color("#BE185D") if is_cuddle_unlocked else (Color("#1E526B") if is_hov else Color("#8896A8")))
				GameDB.draw_pill(self, trect, base_col, Color(0, 0, 0, 0), 0, 9)
				var press_y := 1.5 if is_active_pick else (1.0 if is_hov else 0.0)
				face_r = Rect2(trect.position.x, trect.position.y + press_y, trect.size.x, trect.size.y - 3.5)
				var cap_bg := Color("#F5F3EE")
				if is_active_pick:
					cap_bg = Color("#FEF3C7")
				elif is_filter_hi:
					cap_bg = hi_col.lerp(Color("#F5F3EE"), 0.86)
				elif is_cuddle_unlocked:
					cap_bg = Color("#FDF2F8") if not is_hov else Color("#FCE7F3")
				elif is_hov:
					cap_bg = Color("#FAF9F5")
				elif madness_active and nk == "meditate":
					cap_bg = Color("#ECFDF5")

				var cap_bd := Color("#C5D0DD")
				var cap_bw := 1
				if is_active_pick:
					cap_bd = Color("#F59E0B")
					cap_bw = 2
				elif is_filter_hi:
					cap_bd = hi_col
					cap_bw = 2
				elif is_cuddle_unlocked:
					cap_bd = Color("#EC4899").lerp(Color("#F472B6"), breath)
					cap_bw = 2
				elif is_hov:
					cap_bd = Color("#286684")
					cap_bw = 2
				GameDB.draw_pill(self, face_r, cap_bg, cap_bd, cap_bw, 9)
				draw_line(Vector2(face_r.position.x + 8.0, face_r.position.y + 1.0), Vector2(face_r.end.x - 8.0, face_r.position.y + 1.0), Color(1.0, 1.0, 1.0, 0.85), 1.0)
			else:
				# 不可执行按键平贴槽底 #CBD3DF
				var dis_bd := hi_col if is_filter_hi else Color("#B8C3D2")
				GameDB.draw_pill(self, trect, Color("#CBD3DF"), dis_bd, 2 if is_filter_hi else 1, 9)

			if is_active_pick:
				var glow_a := Rect2(trect.position - Vector2(2.5, 2.5), trect.size + Vector2(5.0, 5.0))
				GameDB.draw_pill(self, glow_a, Color(0.96, 0.62, 0.04, 0.14 + 0.14 * breath), Color("#F59E0B"), 2, 11)
			elif is_filter_hi:
				var glow_r := Rect2(trect.position - Vector2(2.5, 2.5), trect.size + Vector2(5.0, 5.0))
				GameDB.draw_pill(self, glow_r, Color(hi_col.r, hi_col.g, hi_col.b, 0.10 + 0.12 * breath), hi_col, 1, 11)

			var plate := GameDB.get_icon("plate_stamina_mint" if (disc and ok) else ("plate_stamina_gold" if ok else "plate_stamina_muted"))
			var pr_sz := 30.0
			var pr := Rect2(face_r.position.x + 7.0, face_r.position.y + (face_r.size.y - pr_sz) * 0.5, pr_sz, pr_sz)
			if plate != null:
				draw_texture_rect(plate, pr, false)
			draw_string(GameDB.font_num, Vector2(pr.position.x, pr.position.y + 20.5), str(cost_v), HORIZONTAL_ALIGNMENT_CENTER, pr_sz, 14, Color("#064E3B") if (disc and ok) else (GameDB.COL_INK if ok else GameDB.COL_MUTED))

			# 右侧 #18202C 深色内嵌收益窗（【卖萌】直接绘制深色属性微章 自由 +1 居中无混搭图标）
			var is_cute := (nk == "act_cute")
			var gpill_w := 70.0 if is_cute else 62.0
			var gpill_h := 26.0
			var gpill := Rect2(face_r.end.x - gpill_w - 7.0, face_r.position.y + (face_r.size.y - gpill_h) * 0.5, gpill_w, gpill_h)
			if ok:
				GameDB.draw_pill(self, gpill, Color("#18202C"), Color(hi_col.r, hi_col.g, hi_col.b, 0.80), 1, 7)
			else:
				GameDB.draw_pill(self, gpill, Color("#BCC6D4"), Color("#A6B2C3"), 1, 7)

			if is_cute:
				draw_string(GameDB.font_bold, Vector2(gpill.position.x, gpill.position.y + 17.8), "自由 +1", HORIZONTAL_ALIGNMENT_CENTER, gpill_w, 12, Color("#E0E7FF") if ok else Color("#526071"))
			else:
				var gic := GameDB.get_res_icon(String(gs["icon"]))
				if gic != null:
					draw_texture_rect(gic, Rect2(gpill.position.x + 5.5, gpill.position.y + 4.0, 18.0, 18.0), false, Color(1, 1, 1, 1.0 if ok else 0.38))
				draw_string(GameDB.font_num, Vector2(gpill.position.x + 24.0, gpill.position.y + 18.2), String(gs["text"]), HORIZONTAL_ALIGNMENT_CENTER, gpill_w - 26.0, 13, gcol if ok else Color("#526071"))

			var name_x := pr.end.x + 6.5
			var name_max_w := maxf(44.0, gpill.position.x - name_x - 5.0)
			var name_col := Color("#9D174D") if is_cuddle_unlocked else (GameDB.COL_INK if ok else Color("#526071"))
			draw_string(GameDB.font_bold, Vector2(name_x, face_r.position.y + face_r.size.y * 0.5 + 5.8), String(it.get("name", ak)), HORIZONTAL_ALIGNMENT_LEFT, name_max_w, 15, name_col)

		if _tip_overlay != null:
			_tip_overlay.queue_redraw()

	func _draw_tip_overlay() -> void:
		if _hover_ak.is_empty() or _tip_overlay == null:
			return
		var matched: Dictionary = {}
		for raw_it in std_actions:
			if typeof(raw_it) == TYPE_DICTIONARY and String((raw_it as Dictionary).get("key", "")) == _hover_ak:
				matched = raw_it
				break
		if matched.is_empty():
			return

		var nk := _normalize_ak(_hover_ak)
		var title := "%s  ·  %d 体力" % [String(matched.get("name", _hover_ak)), int(matched.get("cost", 10))]
		var body_lines: Array[String] = []
		var eff_lbl := String(matched.get("effect_label", "")).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
		if eff_lbl.is_empty():
			var sa_cfg: Dictionary = GameDB.balance.get("standardActions", {}) if typeof(GameDB.balance.get("standardActions")) == TYPE_DICTIONARY else {}
			match nk:
				"meditate": eff_lbl = "恢复 %d 点理智，疯狂状态下也可执行。" % int(sa_cfg.get("meditateSanityGain", 15))
				"cuddle": eff_lbl = "成功推满三条越狱进度逃出医院后，消耗体力与同伴贴贴，提升 %d 点羁绊。" % int(sa_cfg.get("cuddleBondGain", 15))
				"act_cute": eff_lbl = "永久提升 1 点自由属性，此后每晚自动多获得 1 点机会。"
				"sabotage": eff_lbl = "推进 1 格全局混乱进度并提升 1 点实验价值。"
				"cooperate_exp": eff_lbl = "推进 1 格全局权限进度并提升 1 点实验价值。"
				"scout_route": eff_lbl = "点亮 1 处相邻房间，推进 1 格全局路线进度并获得房间奖励。"
		if not eff_lbl.is_empty():
			body_lines.append(eff_lbl)
		if not bool(matched.get("ok", false)):
			var reason_s := String(matched.get("reason", "")).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
			if reason_s.is_empty() and nk == "cuddle" and not breakout_ready:
				reason_s = "需先将路线、权限、混乱三条越狱进度全部推满逃出医院后解锁"
			if not reason_s.is_empty():
				body_lines.append("当前不可执行：" + reason_s)

		var bw := 320.0
		var tp := TextParagraph.new()
		tp.width = bw - 28.0
		tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		tp.add_string("\n".join(body_lines), GameDB.font_sans, 14)
		var bh := 44.0 + tp.get_size().y + 14.0

		var anchor_r: Rect2 = _std_rects.get(_hover_ak, Rect2(_hover_pos, Vector2(120, 44)))
		var g_center := global_position + anchor_r.get_center()
		var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1920.0, 1080.0)
		var gx := clampf(g_center.x - bw * 0.5, 384.0, vp_sz.x - bw - 16.0)
		var gy := global_position.y - bh - 8.0
		if gy < 74.0:
			gy = global_position.y + size.y + 8.0
		var r := Rect2(Vector2(gx, gy) - global_position, Vector2(bw, bh))

		var bd_c := Color("#EC4899") if nk == "cuddle" else Color("#60A5FA")
		GameDB.draw_panel_pod(_tip_overlay, r, Color("#141923", 0.98), bd_c, 12, 18, 0.45, 2)
		_tip_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 14.0, r.position.y + 27.0), title, HORIZONTAL_ALIGNMENT_LEFT, bw - 28.0, 15, bd_c.lightened(0.24))
		_tip_overlay.draw_line(Vector2(r.position.x + 12.0, r.position.y + 35.0), Vector2(r.end.x - 12.0, r.position.y + 35.0), Color("#2D384B"), 1.0)
		tp.draw(_tip_overlay.get_canvas_item(), Vector2(r.position.x + 14.0, r.position.y + 42.0), Color("#F1F5F9"))


class FirstScreenBlueStrip extends Control:
	signal blue_card_action_clicked(card_id: String, global_pos: Vector2)
	signal item_tokens_redeem_clicked(card_id: String, global_pos: Vector2)
	signal item_token_target_clicked(card_id: String, global_pos: Vector2)
	signal layout_height_changed(new_height: float)
	signal card_hover_changed(card_node: Control, hovered: bool)

	const COLS := 8
	const CARD_W := 172.0
	const CARD_H := 108.0
	const GAP_X := 13.7
	const GAP_Y := 10.0

	var blue_entries: Array = []
	var use_external_hover_overlay: bool = true

	var _highlighted_tag_key: String = ""
	var _active_filter_target: String = ""
	var _targetable_item_ids: Dictionary = {}
	var _synergy_card_ids: Dictionary = {}
	var _hidden_latch_card_ids: Dictionary = {}

	var _blue_nodes: Array[PhysicalCard] = []
	var _slot_rects: Array[Rect2] = []
	var _last_signature: String = ""
	var _pulse_t: float = 0.0

	func _init() -> void:
		visible = false
		custom_minimum_size = Vector2(1472.0, 0.0)
		size = Vector2(1472.0, 0.0)
		mouse_filter = Control.MOUSE_FILTER_PASS
		clip_contents = false

	func _ready() -> void:
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse_t += delta
		if not _targetable_item_ids.is_empty():
			queue_redraw()

	func set_targetable_item_cards(card_ids: Array) -> void:
		var next_map: Dictionary = {}
		for cid in card_ids:
			next_map[String(cid)] = true
		if next_map.size() == _targetable_item_ids.size():
			var same := true
			for k in next_map.keys():
				if not _targetable_item_ids.has(k):
					same = false
					break
			if same:
				return
		_targetable_item_ids = next_map
		_last_signature = ""
		_rebuild_strip()

	func clear_targetable_item_cards() -> void:
		if _targetable_item_ids.is_empty():
			return
		_targetable_item_ids.clear()
		_last_signature = ""
		_rebuild_strip()

	func set_synergy_cards(card_ids: Array) -> void:
		_synergy_card_ids.clear()
		for cid in card_ids:
			var s := String(cid)
			if s != "":
				_synergy_card_ids[s] = true
		for pc in _blue_nodes:
			if is_instance_valid(pc) and pc.has_method("set_synergy_resonance"):
				pc.set_synergy_resonance(_synergy_card_ids.has(pc.get_card_id()))

	func pulse_card_trigger(card_id: String) -> void:
		for pc in _blue_nodes:
			if is_instance_valid(pc) and pc.get_card_id() == card_id:
				var rest_pos: Vector2 = pc.get_meta("rest_pos", pc.position)
				var base_z: int = int(pc.get_meta("base_z", 10))
				pc.z_index = 92
				var tw := pc.create_tween()
				tw.tween_property(pc, "position:y", rest_pos.y - 8.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.parallel().tween_property(pc, "scale", Vector2(1.08, 1.08), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(pc, "position:y", rest_pos.y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.parallel().tween_property(pc, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				var cap_pc := pc
				tw.tween_callback(func() -> void:
					if is_instance_valid(cap_pc):
						cap_pc.z_index = base_z
				)
				break

	func get_blue_card_global_pos(card_id: String) -> Vector2:
		for c in _blue_nodes:
			if is_instance_valid(c) and c.get_card_id() == card_id:
				return c.global_position + c.size * 0.5
		return global_position + Vector2(size.x * 0.5, 54.0)

	func get_blue_card_node(card_id: String) -> PhysicalCard:
		for c in _blue_nodes:
			if is_instance_valid(c) and c.get_card_id() == card_id:
				return c
		return null

	func get_blue_card_global_rect(card_id: String) -> Rect2:
		for pc in _blue_nodes:
			if is_instance_valid(pc) and pc.get_card_id() == card_id:
				var rest_pos: Vector2 = pc.get_meta("rest_pos", pc.position)
				return Rect2(get_global_transform() * rest_pos, Vector2(CARD_W, CARD_H)).grow_individual(6.0, 10.0, 6.0, 6.0)
		return Rect2(get_global_transform() * Vector2(0.0, 2.0), Vector2(CARD_W, CARD_H)).grow_individual(6.0, 10.0, 6.0, 6.0)

	func set_highlighted_tag(tag_key: String) -> void:
		if _highlighted_tag_key == tag_key:
			return
		_highlighted_tag_key = tag_key
		for c in _blue_nodes:
			if is_instance_valid(c):
				c.set_highlighted_tag(tag_key)

	func set_active_filter_target(target_key: String) -> void:
		var norm := "opp" if target_key == "opportunity" else target_key
		if _active_filter_target == norm:
			return
		_active_filter_target = norm
		_refresh_filter_visuals()

	func _card_matches_filter(cid: String, cdef: Dictionary) -> bool:
		if _active_filter_target.is_empty():
			return false
		var res_v: Variant = GameDB.call("card_grants_target", cdef if not cdef.is_empty() else cid, _active_filter_target)
		if typeof(res_v) == TYPE_BOOL:
			return bool(res_v)
		if typeof(res_v) == TYPE_INT or typeof(res_v) == TYPE_FLOAT:
			return float(res_v) > 0.0
		return false

	func set_card_hidden_for_latch(card_id: String, hidden: bool) -> void:
		if card_id.is_empty():
			return
		if hidden:
			_hidden_latch_card_ids[card_id] = true
		else:
			_hidden_latch_card_ids.erase(card_id)
		for pc in _blue_nodes:
			if is_instance_valid(pc) and pc.get_card_id() == card_id:
				_apply_card_filter(pc)

	func _apply_card_filter(pc: PhysicalCard) -> void:
		if pc == null or not is_instance_valid(pc):
			return
		var hidden_a := 0.0 if _hidden_latch_card_ids.has(pc.get_card_id()) else 1.0
		if _active_filter_target.is_empty():
			pc.modulate = Color(1.0, 1.0, 1.0, hidden_a)
			if pc.has_method("set_filter_highlight"):
				pc.call("set_filter_highlight", false)
			return
		var matched := _card_matches_filter(pc.get_card_id(), pc.get_card_data())
		var hi_col := GameDB.target_color(_active_filter_target)
		pc.modulate = Color(1.0, 1.0, 1.0, (1.0 if matched else 0.56) * hidden_a)
		if pc.has_method("set_filter_highlight"):
			pc.call("set_filter_highlight", matched, hi_col)

	func _refresh_filter_visuals() -> void:
		for c in _blue_nodes:
			_apply_card_filter(c)

	func sync_blues(p_blues: Array, player_ctx: Dictionary = {}) -> void:
		var ctx_res_sig := str(player_ctx.get("resources", {})) + ":" + str(player_ctx.get("sanity", -1)) + ":" + str(player_ctx.get("madness", false)) + ":" + str(player_ctx.get("daily_first_item_redeem_bonus", 0)) + ":" + str(player_ctx.get("redeemed_wall_bonus_cards_today", []))
		var sig_parts: Array[String] = [str(_targetable_item_ids.keys()), ctx_res_sig]
		for b in p_blues:
			var bd: Dictionary = b
			sig_parts.append("%s:%s:%s:%d:%s:%s:%d:%s:%s" % [
				String(bd.get("id", "")),
				str(bool(bd.get("can_act", false))),
				str(bool(bd.get("used_today", false))),
				int(bd.get("tokens", -1)),
				str(bool(bd.get("can_redeem", false))),
				String(bd.get("missing_res", "")),
				int(bd.get("missing_amt", 0)),
				String(bd.get("lock_tag", "")),
				str(bool(bd.get("can_claim_daily_redeem_bonus", false)))
			])
		var next_sig := "||".join(sig_parts)
		blue_entries = p_blues.duplicate(true)
		set_meta("player_context", player_ctx)
		if next_sig == _last_signature:
			_refresh_filter_visuals()
			for pc in _blue_nodes:
				if is_instance_valid(pc):
					pc.set_player_context(player_ctx)
					pc.set_synergy_resonance(_synergy_card_ids.has(pc.get_card_id()))
			return
		_last_signature = next_sig
		_rebuild_strip()

	func _clear_nodes() -> void:
		for c in _blue_nodes:
			if is_instance_valid(c):
				c.queue_free()
		_blue_nodes.clear()
		_slot_rects.clear()

	func _infer_missing_from_ctx(e: Dictionary, cdef: Dictionary, p_ctx: Dictionary, toks: int) -> Dictionary:
		var m_res := String(e.get("missing_res", ""))
		var m_amt := int(e.get("missing_amt", 0))
		var l_tag := String(e.get("lock_tag", ""))
		if m_res != "":
			return {"missing_res": m_res, "missing_amt": maxi(1, m_amt), "lock_tag": l_tag}
		var act: Dictionary = cdef.get("blueAction", {}) if typeof(cdef.get("blueAction", null)) == TYPE_DICTIONARY else {}
		if act.is_empty():
			return {"missing_res": "", "missing_amt": 0, "lock_tag": l_tag}
		if l_tag == "" and (bool(p_ctx.get("madness", false)) or (p_ctx.has("sanity") and int(p_ctx.get("sanity", 60)) <= 0)):
			l_tag = "疯狂"
		var need_tok := int(act.get("spendSelfTokens", 0))
		if need_tok > 0 and maxi(0, toks) < need_tok:
			return {"missing_res": "token", "missing_amt": need_tok - maxi(0, toks), "lock_tag": l_tag}
		if not p_ctx.is_empty():
			var p_res: Dictionary = p_ctx.get("resources", {})
			var sp: Dictionary = act.get("resourcesSpend", {})
			for rk in ["stamina", "psy", "trust", "opp", "clue", "hazard"]:
				if sp.has(rk) and int(sp[rk]) > int(p_res.get(rk, 0)):
					return {"missing_res": rk, "missing_amt": int(sp[rk]) - int(p_res.get(rk, 0)), "lock_tag": l_tag}
			if act.has("burstResource") and typeof(act["burstResource"]) == TYPE_DICTIONARY:
				var br: Dictionary = act["burstResource"]
				var br_key := String(br.get("resource", "hazard"))
				var br_min := int(br.get("min", 2))
				if int(p_res.get(br_key, 0)) < br_min:
					return {"missing_res": br_key, "missing_amt": br_min - int(p_res.get(br_key, 0)), "lock_tag": l_tag}
			if p_ctx.has("sanity") and int(act.get("sanitySpend", 0)) > int(p_ctx.get("sanity", 60)):
				return {"missing_res": "sanity", "missing_amt": int(act["sanitySpend"]) - int(p_ctx.get("sanity", 60)), "lock_tag": l_tag}
		return {"missing_res": "", "missing_amt": 0, "lock_tag": l_tag}

	func _classify_blue_state(e: Dictionary, cdef: Dictionary) -> int:
		var has_act := cdef.has("blueAction") and typeof(cdef["blueAction"]) == TYPE_DICTIONARY and not (cdef["blueAction"] as Dictionary).is_empty()
		var used_today := bool(e.get("used_today", false))
		var can_act := bool(e.get("can_act", false)) and not used_today
		var toks := int(e.get("tokens", -1))
		var has_tr := cdef.has("tokenRedeem") and typeof(cdef["tokenRedeem"]) == TYPE_DICTIONARY and not (cdef["tokenRedeem"] as Dictionary).is_empty()
		var min_red := maxi(1, int((cdef.get("tokenRedeem", {}) as Dictionary).get("minTokens", 2))) if has_tr else 2
		var qual_red := has_tr and toks >= min_red
		var can_red := bool(e.get("can_redeem", qual_red)) or qual_red
		if has_act and can_act:
			return 1
		if can_red:
			return 2
		if has_act and not used_today and not can_act:
			return 3
		if has_act and used_today:
			return 4
		return 5

	func _sort_blues_five_states(entries: Array) -> Array:
		var b0: Array = []
		var b1: Array = []
		var b2: Array = []
		var b3: Array = []
		var b4: Array = []
		var b5: Array = []
		for raw_e in entries:
			var e: Dictionary = raw_e
			var cid := String(e.get("id", ""))
			var cdef: Dictionary = GameDB.cards_by_id.get(cid, e)
			var st_rank := _classify_blue_state(e, cdef)
			var item := {"entry": e, "cdef": cdef, "rank": st_rank}
			if _targetable_item_ids.has(cid):
				b0.append(item)
			elif st_rank == 1:
				b1.append(item)
			elif st_rank == 2:
				b2.append(item)
			elif st_rank == 3:
				b3.append(item)
			elif st_rank == 4:
				b4.append(item)
			else:
				b5.append(item)
		var out: Array = []
		out.append_array(b0)
		out.append_array(b1)
		out.append_array(b2)
		out.append_array(b3)
		out.append_array(b4)
		out.append_array(b5)
		return out

	func _wire_compact_hover(pc: PhysicalCard, rest_pos: Vector2, base_z: int) -> void:
		pc.z_index = base_z
		pc.set_meta("rest_pos", rest_pos)
		pc.set_meta("base_z", base_z)
		if "use_external_hover_overlay" in pc:
			pc.set("use_external_hover_overlay", use_external_hover_overlay)
		if pc.has_method("set_elevation_amount"):
			pc.call("set_elevation_amount", 0.14)
		pc.card_hovered.connect(func(_id: String, hov: bool):
			if not is_instance_valid(pc):
				return
			var rp: Vector2 = pc.get_meta("rest_pos", rest_pos)
			pc.z_index = 86 if hov else base_z
			pc.set_hovered_visual(hov)
			if pc.has_method("set_elevation_amount"):
				pc.call("set_elevation_amount", 0.85 if hov else 0.14)
			var tw := pc.create_tween()
			tw.tween_property(pc, "position", rp + (Vector2(0.0, -6.0) if hov else Vector2.ZERO), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "scale", Vector2(1.04, 1.04) if hov else Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			card_hover_changed.emit(pc, hov)
		)

	func _rebuild_strip() -> void:
		_clear_nodes()
		if blue_entries.is_empty():
			var had_h := size.y > 0.1 or visible
			visible = false
			custom_minimum_size = Vector2(1472.0, 0.0)
			size = Vector2(1472.0, 0.0)
			queue_redraw()
			if had_h:
				layout_height_changed.emit(0.0)
			return

		visible = true
		var p_ctx: Dictionary = get_meta("player_context", {})
		var sorted_items := _sort_blues_five_states(blue_entries)
		var top_pad := 6.0

		for i in range(sorted_items.size()):
			var pack: Dictionary = sorted_items[i]
			var e: Dictionary = pack["entry"]
			var cid := String(e.get("id", ""))
			var cdef: Dictionary = (pack["cdef"] as Dictionary).duplicate(false)
			var rank_v := int(pack["rank"])

			var has_act := cdef.has("blueAction") and typeof(cdef["blueAction"]) == TYPE_DICTIONARY and not (cdef["blueAction"] as Dictionary).is_empty()
			var used_today := bool(e.get("used_today", false))
			var can_act := has_act and bool(e.get("can_act", false)) and not used_today
			var toks := int(e.get("tokens", -1))
			var has_tr := cdef.has("tokenRedeem") and typeof(cdef["tokenRedeem"]) == TYPE_DICTIONARY and not (cdef["tokenRedeem"] as Dictionary).is_empty()
			var min_red := maxi(1, int((cdef.get("tokenRedeem", {}) as Dictionary).get("minTokens", 2))) if has_tr else 2
			var qual_red := has_tr and toks >= min_red
			var can_red := bool(e.get("can_redeem", qual_red)) or qual_red
			var is_item_tgt := _targetable_item_ids.has(cid)
			var miss_info := _infer_missing_from_ctx(e, cdef, p_ctx, toks)

			var st_info := {
				"playable": true,
				"blue_ready": can_act,
				"blue_used": used_today,
				"can_redeem": can_red,
				"selected": is_item_tgt,
				"missing_res": String(miss_info["missing_res"]),
				"missing_amt": int(miss_info["missing_amt"]),
				"lock_tag": String(miss_info["lock_tag"]),
				"synergy_resonance": _synergy_card_ids.has(cid),
				"player_context": p_ctx
			}
			if e.has("daily_redeem_bonus") or p_ctx.has("daily_first_item_redeem_bonus"):
				st_info["daily_first_item_redeem_bonus"] = int(e.get("daily_redeem_bonus", p_ctx.get("daily_first_item_redeem_bonus", 0)))
			if e.has("can_claim_daily_redeem_bonus"):
				st_info["can_claim_daily_redeem_bonus"] = bool(e["can_claim_daily_redeem_bonus"])
			if toks >= 0:
				st_info["tokens"] = toks

			var slot_pos := Vector2(float(i % COLS) * (CARD_W + GAP_X), top_pad + float(i / COLS) * (CARD_H + GAP_Y))
			_slot_rects.append(Rect2(slot_pos - Vector2(3.5, 3.5), Vector2(CARD_W + 7.0, CARD_H + 7.0)))

			var lift_y := -4.0 if rank_v == 1 else (-3.0 if rank_v == 2 else 0.0)
			var rest_pos := slot_pos + Vector2(0.0, lift_y)

			var pc := PhysicalCard.new()
			add_child(pc)
			pc.set_compact_mode(true)
			pc.setup_card(cdef, st_info)
			pc.set_compact_mode(true)
			pc.set_highlighted_tag(_highlighted_tag_key)
			_apply_card_filter(pc)
			pc.position = rest_pos
			_wire_compact_hover(pc, rest_pos, 10 + i)

			var cap_cid := cid
			var cap_act := can_act
			var cap_red := can_red
			var cap_tgt := is_item_tgt
			pc.card_pressed.connect(func(_id: String):
				if cap_tgt:
					Sfx.play_chip_clink(2)
					item_token_target_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				elif cap_act:
					Sfx.play_button()
					blue_card_action_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				elif cap_red:
					Sfx.play_chip_clink(2)
					item_tokens_redeem_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				else:
					Sfx.play_error()
			)
			pc.blue_action_requested.connect(func(_id: String):
				if cap_tgt:
					Sfx.play_chip_clink(2)
					item_token_target_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				elif cap_act:
					Sfx.play_button()
					blue_card_action_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				else:
					Sfx.play_error()
			)
			pc.token_redeem_requested.connect(func(_id: String):
				if cap_tgt:
					Sfx.play_chip_clink(2)
					item_token_target_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				elif cap_red:
					Sfx.play_chip_clink(2)
					item_tokens_redeem_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
				else:
					Sfx.play_error()
			)
			_blue_nodes.append(pc)

		var rows_cnt := int(ceil(float(sorted_items.size()) / float(COLS)))
		var final_h := top_pad + float(rows_cnt) * CARD_H + float(maxi(0, rows_cnt - 1)) * GAP_Y + 6.0
		var changed := absf(size.y - final_h) > 0.5
		custom_minimum_size = Vector2(1472.0, final_h)
		size = Vector2(1472.0, final_h)
		queue_redraw()
		if changed:
			layout_height_changed.emit(final_h)

	func _draw() -> void:
		if _slot_rects.is_empty():
			return
		var breath := 0.5 + 0.5 * sin(_pulse_t * 4.8)
		for sr in _slot_rects:
			GameDB.draw_pill(self, sr, Color("#AFB9C6"), Color("#8F9CAA"), 1, 10)
			draw_line(Vector2(sr.position.x + 8.0, sr.position.y + 1.0), Vector2(sr.end.x - 8.0, sr.position.y + 1.0), Color(0.06, 0.09, 0.14, 0.18), 1.2)
			draw_line(Vector2(sr.position.x + 8.0, sr.end.y - 0.8), Vector2(sr.end.x - 8.0, sr.end.y - 0.8), Color(1.0, 1.0, 1.0, 0.62), 1.0)

		for b_pc in _blue_nodes:
			if is_instance_valid(b_pc) and _targetable_item_ids.has(b_pc.get_card_id()):
				var gr := Rect2(b_pc.position - Vector2(4.5, 4.5), Vector2(CARD_W + 9.0, CARD_H + 9.0))
				GameDB.draw_pill(self, gr, Color("#10B981", lerpf(0.16, 0.32, breath)), Color("#10B981"), 2, 12)


class MilestonesAwardsPlaqueStrip extends Control:
	signal milestone_claim_requested(milestone_id: String)
	signal award_fund_requested(award_id: String)
	signal open_full_drawer_requested()
	signal layout_height_changed(new_height: float)

	const COLLAPSED_H := 42.0
	const EXPANDED_H := 124.0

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

	var expanded: bool = false
	var milestones_data: Array = []
	var awards_data: Array = []
	var local_player_id: String = "p1"
	var is_two_player: bool = false

	var _ms_rects: Dictionary = {}
	var _aw_rects: Dictionary = {}
	var _ms_hdr_rect: Rect2 = Rect2()
	var _aw_hdr_rect: Rect2 = Rect2()
	var _hover_key: String = ""
	var _pulse_t: float = 0.0
	var _tip_overlay: Control = null

	func _init() -> void:
		custom_minimum_size = Vector2(1472.0, COLLAPSED_H)
		size = Vector2(1472.0, COLLAPSED_H)
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = false

	func _ready() -> void:
		_tip_overlay = Control.new()
		_tip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip_overlay.z_index = 230
		_tip_overlay.draw.connect(_draw_tip_overlay)
		add_child(_tip_overlay)
		set_process(true)
		queue_redraw()

	func set_expanded(flag: bool) -> void:
		if expanded == flag:
			return
		expanded = flag
		var next_h := EXPANDED_H if expanded else COLLAPSED_H
		_hover_key = ""
		custom_minimum_size = Vector2(size.x if size.x > 10.0 else 1472.0, next_h)
		size = Vector2(size.x if size.x > 10.0 else 1472.0, next_h)
		queue_redraw()
		if _tip_overlay != null:
			_tip_overlay.queue_redraw()
		layout_height_changed.emit(next_h)

	func sync_plaques(ms: Array, aws: Array, local_pid: String = "p1", two_p: bool = false) -> void:
		milestones_data = ms.duplicate()
		awards_data = aws.duplicate()
		local_player_id = local_pid if not local_pid.is_empty() else "p1"
		is_two_player = two_p
		queue_redraw()
		if _tip_overlay != null:
			_tip_overlay.queue_redraw()

	func _is_self_owner(owner_key: String) -> bool:
		var low := owner_key.strip_edges().to_lower()
		if low.is_empty() or low == local_player_id.to_lower():
			return true
		if local_player_id.to_lower() == "p1" and (low == "1" or low == "teal" or low == "blue"):
			return true
		if local_player_id.to_lower() == "p2" and (low == "2" or low == "amber" or low == "pink" or low == "orange"):
			return true
		return false

	func _draw_owner_piece(center: Vector2, owner_key: String) -> void:
		if _is_self_owner(owner_key):
			draw_circle(center, 6.2, Color("#FFFFFF"))
			draw_circle(center, 4.8, Color("#3B82F6"))
		else:
			var ro := 6.6
			var ri := 5.0
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -ro), center + Vector2(ro, 0), center + Vector2(0, ro), center + Vector2(-ro, 0)]), Color("#FFFFFF"))
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -ri), center + Vector2(ri, 0), center + Vector2(0, ri), center + Vector2(-ri, 0)]), Color("#F97316"))

	func get_milestone_global_pos(ms_id: String) -> Vector2:
		if expanded and _ms_rects.has(ms_id):
			return global_position + (_ms_rects[ms_id] as Rect2).get_center()
		return global_position + Vector2(size.x * 0.25, size.y * 0.5)

	func get_award_global_pos(aw_id: String) -> Vector2:
		if expanded and _aw_rects.has(aw_id):
			return global_position + (_aw_rects[aw_id] as Rect2).get_center()
		return global_position + Vector2(size.x * 0.75, size.y * 0.5)

	func _metric_icon_tex(metric_key: String) -> Texture2D:
		match metric_key:
			"total_lit_and_outside_nodes", "lit_nodes", "inner_lit_nodes":
				return GameDB.get_res_icon("route")
			"map_total_vp":
				var km_ic := GameDB.get_res_icon("karma")
				return km_ic if km_ic != null else GameDB.get_res_icon("route")
			"truth_tags":
				return GameDB.get_tag_icon("truth")
			"bond_tags":
				return GameDB.get_tag_icon("bond")
			"sanity_freedom_tags":
				return GameDB.get_tag_icon("sanity")
			"item_outside_tags":
				return GameDB.get_tag_icon("item")
			"autonomy_seats":
				return GameDB.get_res_icon("seat")
			"in_play_cards":
				return GameDB.get_res_icon("card")
			"bond_value":
				return GameDB.get_res_icon("bond")
			"sanity_value":
				return GameDB.get_res_icon("sanity")
			"sub_resources_stock":
				return GameDB.get_res_icon("psy")
			"exp_value":
				return GameDB.get_icon("tree_emblem")
			"settled_events":
				return GameDB.get_tag_icon("event")
			"algebraic_attributes":
				return GameDB.get_res_icon("stamina")
		var fallback := GameDB.get_res_icon("karma")
		return fallback if fallback != null else GameDB.get_icon("tree_emblem")

	func _draw_cost_to_karma_badge(right_x: float, cy: float, sta_cost: int, vp_gain: int, show_cost: bool) -> void:
		var sta_tex := GameDB.get_res_icon("stamina")
		var km_tex := GameDB.get_res_icon("karma")
		if km_tex == null:
			km_tex = GameDB.get_icon("tree_emblem")
		var vp_txt := "+%d" % vp_gain
		var bw := 98.0 if show_cost else 48.0
		var br := Rect2(right_x - bw, cy - 11.0, bw, 22.0)
		GameDB.draw_pill(self, br, Color("#131922"), Color("#3B4759"), 1, 11)
		if show_cost:
			if sta_tex != null:
				draw_texture_rect(sta_tex, Rect2(br.position.x + 6.0, cy - 7.0, 14.0, 14.0), false)
			draw_string(GameDB.font_num, Vector2(br.position.x + 21.5, cy + 4.8), str(sta_cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FDE68A"))
			draw_string(GameDB.font_bold, Vector2(br.position.x + 38.5, cy + 4.2), "➔", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color("#94A3B8"))
			if km_tex != null:
				draw_texture_rect(km_tex, Rect2(br.position.x + 53.5, cy - 7.0, 14.0, 14.0), false)
			draw_string(GameDB.font_num, Vector2(br.position.x + 69.5, cy + 4.8), vp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FEF08A"))
		else:
			if km_tex != null:
				draw_texture_rect(km_tex, Rect2(br.position.x + 6.5, cy - 7.0, 14.0, 14.0), false)
			draw_string(GameDB.font_num, Vector2(br.position.x + 22.5, cy + 4.8), vp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FEF08A"))

	func _process(delta: float) -> void:
		if not is_visible_in_tree() or not is_inside_tree():
			return
		var prev_t := _pulse_t
		_pulse_t += delta
		if int(prev_t * 24.0) == int(_pulse_t * 24.0):
			return
		var vp_sz := get_viewport_rect().size
		var gr := get_global_rect()
		if gr.end.y < -16.0 or gr.position.y > vp_sz.y + 16.0:
			return
		for m in milestones_data:
			if bool((m as Dictionary).get("can_claim", false)) and String((m as Dictionary).get("claimed_by", "")).is_empty():
				queue_redraw()
				break

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT:
			_hover_key = ""
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()
			if _tip_overlay != null:
				_tip_overlay.queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mpos: Vector2 = event.position
			var hk := ""
			if not expanded:
				if Rect2(Vector2.ZERO, size).has_point(mpos):
					hk = "bar"
			else:
				for mid in _ms_rects.keys():
					if (_ms_rects[mid] as Rect2).has_point(mpos):
						hk = "ms:" + String(mid)
						break
				if hk.is_empty():
					for aid in _aw_rects.keys():
						if (_aw_rects[aid] as Rect2).has_point(mpos):
							hk = "aw:" + String(aid)
							break
				if hk.is_empty() and Rect2(Vector2.ZERO, size).has_point(mpos):
					hk = "hdr"
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hk.is_empty() else Control.CURSOR_ARROW
			if hk != _hover_key:
				_hover_key = hk
				queue_redraw()
				if _tip_overlay != null:
					_tip_overlay.queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mpos: Vector2 = event.position
			if not expanded:
				Sfx.play_button()
				set_expanded(true)
				accept_event()
				return
			for m in milestones_data:
				var mid := String((m as Dictionary).get("id", ""))
				if _ms_rects.has(mid) and (_ms_rects[mid] as Rect2).has_point(mpos):
					if bool((m as Dictionary).get("can_claim", false)) and String((m as Dictionary).get("claimed_by", "")).is_empty():
						milestone_claim_requested.emit(mid)
					else:
						Sfx.play_button()
						open_full_drawer_requested.emit()
					accept_event()
					return
			for a in awards_data:
				var aid := String((a as Dictionary).get("id", ""))
				if _aw_rects.has(aid) and (_aw_rects[aid] as Rect2).has_point(mpos):
					if bool((a as Dictionary).get("can_fund", false)) and String((a as Dictionary).get("funded_by", "")).is_empty():
						award_fund_requested.emit(aid)
					else:
						Sfx.play_button()
						open_full_drawer_requested.emit()
					accept_event()
					return
			Sfx.play_button()
			set_expanded(false)
			accept_event()

	func _draw() -> void:
		_ms_rects.clear()
		_aw_rects.clear()
		var w := size.x
		var h := size.y
		var breath := 0.5 + 0.5 * sin(_pulse_t * 4.5)

		var claimed_owners: Array[String] = []
		var any_claimable := false
		for m_chk in milestones_data:
			var md: Dictionary = m_chk
			var cb := String(md.get("claimed_by", ""))
			if not cb.is_empty():
				claimed_owners.append(cb)
			elif bool(md.get("can_claim", false)):
				any_claimable = true

		var funded_owners: Array[String] = []
		var next_aw_cost := 6
		for a_chk in awards_data:
			var ad: Dictionary = a_chk
			var fb := String(ad.get("funded_by", ""))
			if not fb.is_empty():
				funded_owners.append(fb)
			else:
				next_aw_cost = int(ad.get("next_cost", next_aw_cost))

		if not expanded:
			# 默认折叠态：42.0px 深钢铭牌匣 #1E2532
			var bar_bd := Color("#10B981").lerp(Color("#60A5FA"), 0.45) if any_claimable else (Color("#60A5FA") if _hover_key == "bar" else Color("#3B4759"))
			GameDB.draw_panel_pod(self, Rect2(0.0, 0.0, w, h), Color("#1E2532"), bar_bd, 11, 8, 0.24, 2 if (_hover_key == "bar" or any_claimable) else 1)
			draw_line(Vector2(12.0, 1.2), Vector2(w - 12.0, 1.2), Color(1.0, 1.0, 1.0, 0.12), 1.0)

			var mid_x := w * 0.5
			draw_line(Vector2(mid_x, 8.0), Vector2(mid_x, h - 8.0), Color("#364256"), 1.5)

			var cy := h * 0.5
			var km_ic := GameDB.get_res_icon("karma")
			if km_ic == null:
				km_ic = GameDB.get_icon("tree_emblem")
			if km_ic != null:
				draw_texture_rect(km_ic, Rect2(14.0, cy - 9.0, 18.0, 18.0), false)

			var ms_lbl := "里程碑 %d/3" % claimed_owners.size()
			draw_string(GameDB.font_bold, Vector2(38.0, cy + 5.2), ms_lbl, HORIZONTAL_ALIGNMENT_LEFT, 110.0, 14, Color("#F1F5F9"))
			var px_l := 44.0 + GameDB.font_bold.get_string_size(ms_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			for own_m in claimed_owners:
				_draw_owner_piece(Vector2(px_l + 7.0, cy), own_m)
				px_l += 17.0
			if any_claimable:
				var cb_r := Rect2(px_l + 6.0, cy - 10.5, 52.0, 21.0)
				GameDB.draw_pill(self, cb_r, Color("#059669", lerpf(0.82, 1.0, breath)), Color("#6EE7B7"), 1, 10)
				draw_string(GameDB.font_bold, Vector2(cb_r.position.x, cb_r.position.y + 15.0), "可宣告", HORIZONTAL_ALIGNMENT_CENTER, 52.0, 11, Color("#FFFFFF"))

			var aw_lbl := "奖项 %d/3" % funded_owners.size()
			draw_string(GameDB.font_bold, Vector2(mid_x + 18.0, cy + 5.2), aw_lbl, HORIZONTAL_ALIGNMENT_LEFT, 100.0, 14, Color("#F1F5F9"))
			var px_r := mid_x + 24.0 + GameDB.font_bold.get_string_size(aw_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			for own_a in funded_owners:
				_draw_owner_piece(Vector2(px_r + 7.0, cy), own_a)
				px_r += 17.0

			var exp_pill := Rect2(w - 78.0, cy - 11.5, 64.0, 23.0)
			GameDB.draw_pill(self, exp_pill, Color("#286684") if _hover_key == "bar" else Color("#283244"), Color("#60A5FA") if _hover_key == "bar" else Color("#475569"), 1, 8)
			draw_string(GameDB.font_bold, Vector2(exp_pill.position.x, exp_pill.position.y + 16.0), "▾ 展开", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 12, Color("#F8FAFC"))
			if _tip_overlay != null:
				_tip_overlay.queue_redraw()
			return

		# 展开态：124.0px 深钢铭牌匣 #1E2532（零说明文字，纯图标微章与原生四字名 + 数值）
		var half_w := (w - 14.0) * 0.5
		var ms_box := Rect2(0.0, 0.0, half_w, h)
		var aw_box := Rect2(half_w + 14.0, 0.0, half_w, h)
		_ms_hdr_rect = Rect2(ms_box.position, Vector2(half_w, 32.0))
		_aw_hdr_rect = Rect2(aw_box.position, Vector2(half_w, 32.0))

		var ms_vp_disp := int((milestones_data[0] as Dictionary).get("vp", 6)) if not milestones_data.is_empty() else 6
		var ms_cost_disp := int((milestones_data[0] as Dictionary).get("stamina_cost", 8)) if not milestones_data.is_empty() else 8
		var aw_vp_disp := int((awards_data[0] as Dictionary).get("first_place_vp", 6)) if not awards_data.is_empty() else 6

		# 1. 左侧：里程碑深钢匣
		GameDB.draw_panel_pod(self, ms_box, Color("#1E2532"), Color("#3B4759"), 12, 10, 0.24, 1)
		draw_string(GameDB.font_bold, Vector2(ms_box.position.x + 14.0, ms_box.position.y + 22.0), "里程碑 · %d/3" % claimed_owners.size(), HORIZONTAL_ALIGNMENT_LEFT, 160.0, 14, Color("#F1F5F9"))
		_draw_cost_to_karma_badge(ms_box.end.x - 10.0, 16.5, ms_cost_disp, ms_vp_disp, claimed_owners.size() < 3)
		draw_line(Vector2(ms_box.position.x + 10.0, 31.5), Vector2(ms_box.end.x - 10.0, 31.5), Color("#323E52"), 1.0)

		var ms_cnt := milestones_data.size()
		if ms_cnt > 0:
			var single_row_ms := ms_cnt <= 5
			var m_rows := 1 if single_row_ms else 2
			var row0_ms_cnt := ms_cnt if single_row_ms else int(ceil(float(ms_cnt) / 2.0))
			var gx := 7.0
			var gy := 6.0
			var th := (h - 42.0 - gy * float(m_rows - 1)) / float(m_rows)
			for i in range(ms_cnt):
				var row_idx := 0 if (single_row_ms or i < row0_ms_cnt) else 1
				var col_idx := i if row_idx == 0 else (i - row0_ms_cnt)
				var cols_in_row := row0_ms_cnt if row_idx == 0 else maxi(1, ms_cnt - row0_ms_cnt)
				var tw := (half_w - 20.0 - gx * float(maxi(0, cols_in_row - 1))) / float(cols_in_row)
				var m: Dictionary = milestones_data[i]
				var mid := String(m.get("id", ""))
				var mr := Rect2(ms_box.position.x + 10.0 + float(col_idx) * (tw + gx), 36.0 + float(row_idx) * (th + gy), tw, th)
				_ms_rects[mid] = mr
				var own_s := String(m.get("claimed_by", ""))
				var can_c := bool(m.get("can_claim", false)) and own_s.is_empty()
				var is_hov := (_hover_key == "ms:" + mid)
				var own_col := Color("#3B82F6") if _is_self_owner(own_s) else Color("#F97316")
				var bg_m := Color("#064E3B") if can_c else (Color("#1E3A8A", 0.55) if (not own_s.is_empty() and _is_self_owner(own_s)) else (Color("#431407", 0.58) if not own_s.is_empty() else (Color("#313D52") if is_hov else Color("#273042"))))
				var bd_m := Color("#10B981").lerp(Color("#6EE7B7"), breath) if can_c else (own_col if not own_s.is_empty() else (Color("#60A5FA") if is_hov else Color("#3E4C63")))
				GameDB.draw_pill(self, mr, bg_m, bd_m, 2 if (can_c or not own_s.is_empty() or is_hov) else 1, 8)

				var cur_v := int(m.get("current", 0))
				var tgt_v := maxi(1, int(m.get("target", 1)))
				var m_tex_ms := _metric_icon_tex(String(m.get("metric", "")))
				if single_row_ms:
					draw_string(GameDB.font_bold, Vector2(mr.position.x + 9.0, mr.position.y + 23.0), String(m.get("name", mid)), HORIZONTAL_ALIGNMENT_LEFT, tw - (28.0 if not own_s.is_empty() else 16.0), 13, Color("#F8FAFC"))
					if not own_s.is_empty():
						_draw_owner_piece(Vector2(mr.end.x - 14.0, mr.position.y + 18.0), own_s)
					var mid_cy := mr.position.y + 49.0
					if m_tex_ms != null:
						draw_texture_rect(m_tex_ms, Rect2(mr.position.x + 9.0, mid_cy - 7.5, 15.0, 15.0), false)
					if can_c:
						draw_string(GameDB.font_num, Vector2(mr.position.x + 27.0, mid_cy + 5.0), "%d/%d" % [cur_v, tgt_v], HORIZONTAL_ALIGNMENT_LEFT, tw - 76.0, 13, Color("#6EE7B7"))
						var cp := Rect2(mr.end.x - 45.0, mid_cy - 9.5, 37.0, 19.0)
						GameDB.draw_pill(self, cp, Color("#10B981"), Color(0, 0, 0, 0), 0, 9)
						draw_string(GameDB.font_bold, Vector2(cp.position.x, cp.position.y + 14.0), "宣告", HORIZONTAL_ALIGNMENT_CENTER, 37.0, 11, Color("#FFFFFF"))
					else:
						var prog_col := Color("#6EE7B7") if cur_v >= tgt_v else Color("#CBD5E1")
						draw_string(GameDB.font_num, Vector2(mr.end.x - 62.0, mid_cy + 5.0), "%d/%d" % [cur_v, tgt_v], HORIZONTAL_ALIGNMENT_RIGHT, 53.0, 13, prog_col)
				else:
					draw_string(GameDB.font_bold, Vector2(mr.position.x + 9.0, mr.position.y + 20.0), String(m.get("name", mid)), HORIZONTAL_ALIGNMENT_LEFT, tw - 58.0, 13, Color("#F8FAFC"))
					if not own_s.is_empty():
						_draw_owner_piece(Vector2(mr.end.x - 15.0, mr.position.y + 15.5), own_s)
					elif can_c:
						var cp2 := Rect2(mr.end.x - 45.0, mr.position.y + 5.5, 37.0, 19.0)
						GameDB.draw_pill(self, cp2, Color("#10B981"), Color(0, 0, 0, 0), 0, 9)
						draw_string(GameDB.font_bold, Vector2(cp2.position.x, cp2.position.y + 14.0), "宣告", HORIZONTAL_ALIGNMENT_CENTER, 37.0, 11, Color("#FFFFFF"))
					else:
						draw_string(GameDB.font_num, Vector2(mr.end.x - 52.0, mr.position.y + 20.0), "%d/%d" % [cur_v, tgt_v], HORIZONTAL_ALIGNMENT_RIGHT, 44.0, 12, Color("#CBD5E1"))

				var pb := Rect2(mr.position.x + 9.0, mr.end.y - (9.0 if single_row_ms else 7.5), tw - 18.0, 4.0 if single_row_ms else 3.5)
				GameDB.draw_pill(self, pb, Color("#151B26"), Color(0, 0, 0, 0), 0, 2)
				var ratio := clampf(float(cur_v) / float(tgt_v), 0.0, 1.0)
				if ratio > 0.01:
					GameDB.draw_pill(self, Rect2(pb.position, Vector2(maxf(4.0, pb.size.x * ratio), pb.size.y)), own_col if not own_s.is_empty() else Color("#10B981"), Color(0, 0, 0, 0), 0, 2)

		# 2. 右侧：奖项深钢匣
		GameDB.draw_panel_pod(self, aw_box, Color("#1E2532"), Color("#3B4759"), 12, 10, 0.24, 1)
		draw_string(GameDB.font_bold, Vector2(aw_box.position.x + 14.0, aw_box.position.y + 22.0), "奖项 · %d/3" % funded_owners.size(), HORIZONTAL_ALIGNMENT_LEFT, 150.0, 14, Color("#F1F5F9"))
		var col_btn := Rect2(aw_box.end.x - 68.0, 5.5, 58.0, 22.0)
		GameDB.draw_pill(self, col_btn, Color("#286684") if _hover_key == "hdr" else Color("#283244"), Color("#60A5FA") if _hover_key == "hdr" else Color("#475569"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(col_btn.position.x, col_btn.position.y + 15.2), "▴ 收起", HORIZONTAL_ALIGNMENT_CENTER, 58.0, 11, Color("#F8FAFC"))
		_draw_cost_to_karma_badge(col_btn.position.x - 8.0, 16.5, next_aw_cost, aw_vp_disp, funded_owners.size() < 3)
		draw_line(Vector2(aw_box.position.x + 10.0, 31.5), Vector2(aw_box.end.x - 10.0, 31.5), Color("#323E52"), 1.0)

		var aw_cnt := awards_data.size()
		if aw_cnt > 0:
			var single_row_aw := aw_cnt <= 5
			var a_rows := 1 if single_row_aw else 2
			var row0_aw_cnt := aw_cnt if single_row_aw else int(ceil(float(aw_cnt) / 2.0))
			var gx2 := 7.0
			var gy2 := 6.0
			var th2 := (h - 42.0 - gy2 * float(a_rows - 1)) / float(a_rows)
			var opp_pid := "p2" if local_player_id == "p1" else "p1"
			for j in range(aw_cnt):
				var row_idx2 := 0 if (single_row_aw or j < row0_aw_cnt) else 1
				var col_idx2 := j if row_idx2 == 0 else (j - row0_aw_cnt)
				var cols_in_row2 := row0_aw_cnt if row_idx2 == 0 else maxi(1, aw_cnt - row0_aw_cnt)
				var tw2 := (half_w - 20.0 - gx2 * float(maxi(0, cols_in_row2 - 1))) / float(cols_in_row2)
				var a: Dictionary = awards_data[j]
				var aid := String(a.get("id", ""))
				var ar := Rect2(aw_box.position.x + 10.0 + float(col_idx2) * (tw2 + gx2), 36.0 + float(row_idx2) * (th2 + gy2), tw2, th2)
				_aw_rects[aid] = ar
				var f_by := String(a.get("funded_by", ""))
				var can_f := bool(a.get("can_fund", false)) and f_by.is_empty()
				var is_hov2 := (_hover_key == "aw:" + aid)
				var own_col2 := Color("#3B82F6") if _is_self_owner(f_by) else Color("#F97316")
				var bg_a := Color("#1E3A8A", 0.55) if (not f_by.is_empty() and _is_self_owner(f_by)) else (Color("#431407", 0.58) if not f_by.is_empty() else (Color("#451A03", 0.72) if (is_hov2 and can_f) else (Color("#313D52") if is_hov2 else Color("#273042"))))
				var bd_a := own_col2 if not f_by.is_empty() else (Color("#F59E0B") if (is_hov2 and can_f) else (Color("#60A5FA") if is_hov2 else Color("#3E4C63")))
				GameDB.draw_pill(self, ar, bg_a, bd_a, 2 if (not f_by.is_empty() or is_hov2) else 1, 8)

				var cur_aw := int(a.get("current", 0))
				var solo_th := maxi(1, int(a.get("solo_threshold", 1)))
				var p_vals: Dictionary = a.get("player_values", {})
				var my_v := int(p_vals.get(local_player_id, cur_aw))
				var opp_v := int(p_vals.get(opp_pid, 0))
				var m_tex := _metric_icon_tex(String(a.get("metric", "")))

				if single_row_aw:
					var title_right_pad := 48.0 if (can_f and is_hov2) else (26.0 if not f_by.is_empty() else 14.0)
					draw_string(GameDB.font_bold, Vector2(ar.position.x + 9.0, ar.position.y + 23.0), String(a.get("name", aid)), HORIZONTAL_ALIGNMENT_LEFT, tw2 - title_right_pad, 13, Color("#F8FAFC"))
					if not f_by.is_empty():
						_draw_owner_piece(Vector2(ar.end.x - 14.0, ar.position.y + 18.0), f_by)
					elif can_f and is_hov2:
						var fp_top := Rect2(ar.end.x - 43.0, ar.position.y + 8.5, 35.0, 19.0)
						GameDB.draw_pill(self, fp_top, Color("#D97706"), Color(0, 0, 0, 0), 0, 9)
						draw_string(GameDB.font_bold, Vector2(fp_top.position.x, fp_top.position.y + 14.0), "锁定", HORIZONTAL_ALIGNMENT_CENTER, 35.0, 11, Color("#FFFFFF"))

					var sc_cy := ar.position.y + 55.0
					if m_tex != null:
						draw_texture_rect(m_tex, Rect2(ar.position.x + 9.0, sc_cy - 7.5, 15.0, 15.0), false)
					if is_two_player:
						var my_s := str(my_v)
						var sep_s := ":"
						var opp_s := str(opp_v)
						var fsz_sc := 15
						var w_my := GameDB.font_num.get_string_size(my_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz_sc).x
						var w_sep := GameDB.font_bold.get_string_size(sep_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
						var w_opp := GameDB.font_num.get_string_size(opp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz_sc).x
						var gap_sc := 3.5
						var rx_opp := ar.end.x - 9.0 - w_opp
						var rx_sep := rx_opp - gap_sc - w_sep
						var rx_my := rx_sep - gap_sc - w_my
						draw_string(GameDB.font_num, Vector2(rx_my, sc_cy + 5.5), my_s, HORIZONTAL_ALIGNMENT_LEFT, w_my + 4.0, fsz_sc, Color("#60A5FA"))
						draw_string(GameDB.font_bold, Vector2(rx_sep, sc_cy + 4.8), sep_s, HORIZONTAL_ALIGNMENT_LEFT, w_sep + 4.0, 13, Color("#94A3B8"))
						draw_string(GameDB.font_num, Vector2(rx_opp, sc_cy + 5.5), opp_s, HORIZONTAL_ALIGNMENT_LEFT, w_opp + 4.0, fsz_sc, Color("#FB923C"))
					else:
						var solo_s := "%d/%d" % [cur_aw, solo_th]
						var solo_w := GameDB.font_num.get_string_size(solo_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
						var solo_col := Color("#6EE7B7") if cur_aw >= solo_th else Color("#FDE68A")
						draw_string(GameDB.font_num, Vector2(ar.end.x - 9.0 - solo_w, sc_cy + 5.2), solo_s, HORIZONTAL_ALIGNMENT_LEFT, solo_w + 4.0, 14, solo_col)
				else:
					var cy_a := ar.position.y + ar.size.y * 0.5
					draw_string(GameDB.font_bold, Vector2(ar.position.x + 9.0, cy_a + 5.0), String(a.get("name", aid)), HORIZONTAL_ALIGNMENT_LEFT, tw2 - 86.0, 13, Color("#F8FAFC"))
					if can_f and is_hov2:
						var fp := Rect2(ar.end.x - 45.0, cy_a - 9.5, 37.0, 19.0)
						GameDB.draw_pill(self, fp, Color("#D97706"), Color(0, 0, 0, 0), 0, 9)
						draw_string(GameDB.font_bold, Vector2(fp.position.x, fp.position.y + 14.0), "锁定", HORIZONTAL_ALIGNMENT_CENTER, 37.0, 11, Color("#FFFFFF"))
					else:
						var right_cur := ar.end.x - 9.0
						if not f_by.is_empty():
							_draw_owner_piece(Vector2(right_cur - 5.5, cy_a), f_by)
							right_cur -= 16.0
						if is_two_player:
							var my_s2 := str(my_v)
							var opp_s2 := str(opp_v)
							var w_my2 := GameDB.font_num.get_string_size(my_s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
							var w_sep2 := GameDB.font_bold.get_string_size(":", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
							var w_opp2 := GameDB.font_num.get_string_size(opp_s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
							var rx_opp2 := right_cur - w_opp2
							var rx_sep2 := rx_opp2 - 2.5 - w_sep2
							var rx_my2 := rx_sep2 - 2.5 - w_my2
							draw_string(GameDB.font_num, Vector2(rx_my2, cy_a + 5.2), my_s2, HORIZONTAL_ALIGNMENT_LEFT, w_my2 + 4.0, 14, Color("#60A5FA"))
							draw_string(GameDB.font_bold, Vector2(rx_sep2, cy_a + 4.5), ":", HORIZONTAL_ALIGNMENT_LEFT, w_sep2 + 4.0, 12, Color("#94A3B8"))
							draw_string(GameDB.font_num, Vector2(rx_opp2, cy_a + 5.2), opp_s2, HORIZONTAL_ALIGNMENT_LEFT, w_opp2 + 4.0, 14, Color("#FB923C"))
							if m_tex != null:
								draw_texture_rect(m_tex, Rect2(rx_my2 - 18.0, cy_a - 7.5, 15.0, 15.0), false)
						else:
							var num_s := "%d/%d" % [cur_aw, solo_th]
							var num_w := GameDB.font_num.get_string_size(num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
							draw_string(GameDB.font_num, Vector2(right_cur - num_w, cy_a + 5.0), num_s, HORIZONTAL_ALIGNMENT_LEFT, num_w + 4.0, 13, Color("#6EE7B7") if cur_aw >= solo_th else Color("#FDE68A"))
							if m_tex != null:
								draw_texture_rect(m_tex, Rect2(right_cur - num_w - 18.0, cy_a - 7.5, 15.0, 15.0), false)

		if _tip_overlay != null:
			_tip_overlay.queue_redraw()

	func _draw_tip_overlay() -> void:
		if not expanded or _hover_key.is_empty() or _hover_key == "hdr" or _hover_key == "bar" or _tip_overlay == null:
			return
		var title := ""
		var lines: Array[String] = []
		var anchor_r := Rect2()
		var bd_c := Color("#60A5FA")

		if _hover_key.begins_with("ms:"):
			var mid := _hover_key.substr(3)
			anchor_r = _ms_rects.get(mid, Rect2())
			for m_raw in milestones_data:
				var m: Dictionary = m_raw
				if String(m.get("id", "")) == mid:
					title = "里程碑 · " + String(m.get("name", mid))
					var m_lbl := String(METRIC_LABELS.get(String(m.get("metric", "")), "达成条件"))
					var m_cost := int(m.get("stamina_cost", 8))
					var m_vp := int(m.get("vp", 6))
					lines.append("条件：%s达到 %d（当前 %d / %d）" % [m_lbl, int(m.get("target", 1)), int(m.get("current", 0)), int(m.get("target", 1))])
					lines.append("奖励：花费 %d 体力宣告，终局稳定获得 +%d 因果力（全场限 3 项）。" % [m_cost, m_vp])
					var cb := String(m.get("claimed_by", ""))
					if not cb.is_empty():
						lines.append("状态：已被宣告。")
					elif bool(m.get("can_claim", false)):
						lines.append("状态：条件已满足，左键点击即可直接宣告。")
						bd_c = Color("#10B981")
					break
		elif _hover_key.begins_with("aw:"):
			var aid := _hover_key.substr(3)
			anchor_r = _aw_rects.get(aid, Rect2())
			bd_c = Color("#F59E0B")
			for a_raw in awards_data:
				var a: Dictionary = a_raw
				if String(a.get("id", "")) == aid:
					title = "奖项 · " + String(a.get("name", aid))
					var a_lbl := String(METRIC_LABELS.get(String(a.get("metric", "")), "比拼项"))
					var a_vp := int(a.get("first_place_vp", 6))
					var desc_s := String(a.get("desc", "")).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
					lines.append("比拼项：%s（%s）" % [a_lbl, desc_s if not desc_s.is_empty() else ("当前 %d" % int(a.get("current", 0)))])
					if is_two_player:
						lines.append("奖励：终局该项第一名获得 +%d 因果力，若并列第一则由锁定该奖项的一方独得。" % a_vp)
					else:
						lines.append("奖励：终局达到目标线获得 +%d 因果力。" % a_vp)
					var fb := String(a.get("funded_by", ""))
					if not fb.is_empty():
						lines.append("状态：已锁定。")
					elif bool(a.get("can_fund", false)):
						lines.append("状态：左键点击可花 %d 体力锁定奖项。" % int(a.get("next_cost", 6)))
					break

		if title.is_empty() or lines.is_empty():
			return
		var bw := 336.0
		var tp := TextParagraph.new()
		tp.width = bw - 28.0
		tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		tp.add_string("\n".join(lines), GameDB.font_sans, 14)
		var bh := 44.0 + tp.get_size().y + 14.0

		var g_center := global_position + anchor_r.get_center()
		var vp_sz := get_viewport_rect().size if is_inside_tree() else Vector2(1920.0, 1080.0)
		var gx := clampf(g_center.x - bw * 0.5, 384.0, vp_sz.x - bw - 16.0)
		var gy := global_position.y - bh - 8.0
		if gy < 74.0:
			gy = global_position.y + size.y + 8.0
		var r := Rect2(Vector2(gx, gy) - global_position, Vector2(bw, bh))

		GameDB.draw_panel_pod(_tip_overlay, r, Color("#141923", 0.98), bd_c, 12, 18, 0.45, 2)
		_tip_overlay.draw_string(GameDB.font_bold, Vector2(r.position.x + 14.0, r.position.y + 27.0), title, HORIZONTAL_ALIGNMENT_LEFT, bw - 28.0, 15, bd_c.lightened(0.22))
		_tip_overlay.draw_line(Vector2(r.position.x + 12.0, r.position.y + 35.0), Vector2(r.end.x - 12.0, r.position.y + 35.0), Color("#2D384B"), 1.0)
		tp.draw(_tip_overlay.get_canvas_item(), Vector2(r.position.x + 14.0, r.position.y + 42.0), Color("#F1F5F9"))


class TabletopTableauZone extends Control:
	signal blue_card_action_clicked(card_id: String, global_pos: Vector2)
	signal item_tokens_redeem_clicked(card_id: String, global_pos: Vector2)
	signal item_token_target_clicked(card_id: String, global_pos: Vector2)
	signal layout_height_changed(new_height: float)
	signal card_hover_changed(card_node: Control, hovered: bool)

	const COLS := 7
	const CARD_W := 188.0
	const CARD_H := 268.0
	const GAP_X := 26.0
	const GAP_Y := 22.0

	var blue_entries: Array = []
	var green_ids: Array = []
	var red_ids: Array = []
	var compact_green_stack: bool = false
	var use_external_hover_overlay: bool = true

	var _highlighted_tag_key: String = ""
	var _active_filter_target: String = ""
	var _targetable_item_ids: Dictionary = {}
	var _synergy_card_ids: Dictionary = {}
	var _hidden_latch_card_ids: Dictionary = {}

	var _blue_nodes: Array[PhysicalCard] = []
	var _green_nodes: Array[PhysicalCard] = []
	var _red_nodes: Array[PhysicalCard] = []
	var _card_slot_rects: Array[Rect2] = []
	var _stack_toggle_rect: Rect2 = Rect2()
	var _hover_toggle: bool = false
	var _section_headers: Array[Dictionary] = []
	var _last_signature: String = ""
	var _pulse_t: float = 0.0

	func _init() -> void:
		visible = false
		custom_minimum_size = Vector2(1472.0, 0.0)
		size = Vector2(1472.0, 0.0)
		mouse_filter = Control.MOUSE_FILTER_PASS
		clip_contents = false

	func _ready() -> void:
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_pulse_t += delta
		if not _targetable_item_ids.is_empty():
			queue_redraw()

	func set_targetable_item_cards(card_ids: Array) -> void:
		var next_map: Dictionary = {}
		for cid in card_ids:
			next_map[String(cid)] = true
		if next_map.size() == _targetable_item_ids.size():
			var same := true
			for k in next_map.keys():
				if not _targetable_item_ids.has(k):
					same = false
					break
			if same:
				return
		_targetable_item_ids = next_map
		_last_signature = ""
		_rebuild_tableau()

	func clear_targetable_item_cards() -> void:
		if _targetable_item_ids.is_empty():
			return
		_targetable_item_ids.clear()
		_last_signature = ""
		_rebuild_tableau()

	func set_synergy_cards(card_ids: Array) -> void:
		_synergy_card_ids.clear()
		for cid in card_ids:
			var s := String(cid)
			if s != "":
				_synergy_card_ids[s] = true
		for arr in [_blue_nodes, _green_nodes, _red_nodes]:
			for pc in arr:
				if is_instance_valid(pc) and pc.has_method("set_synergy_resonance"):
					pc.set_synergy_resonance(_synergy_card_ids.has(pc.get_card_id()))

	func sync_tableau(p_blues: Array, p_greens: Array, p_reds: Array, player_ctx: Dictionary = {}) -> void:
		var sig_parts: Array[String] = [str(compact_green_stack), str(_targetable_item_ids.keys())]
		for b in p_blues:
			var bd: Dictionary = b
			sig_parts.append("%s:%s:%s:%d:%s" % [
				String(bd.get("id", "")),
				str(bool(bd.get("can_act", false))),
				str(bool(bd.get("used_today", false))),
				int(bd.get("tokens", -1)),
				str(bool(bd.get("can_redeem", false)))
			])
		sig_parts.append("|G:" + ",".join(PackedStringArray(p_greens)))
		sig_parts.append("|R:" + ",".join(PackedStringArray(p_reds)))
		var next_sig := "||".join(sig_parts)
		blue_entries = p_blues.duplicate(true)
		green_ids = p_greens.duplicate()
		red_ids = p_reds.duplicate()
		set_meta("player_context", player_ctx)
		if next_sig == _last_signature:
			_refresh_filter_visuals()
			return
		_last_signature = next_sig
		_rebuild_tableau()

	func set_highlighted_tag(tag_key: String) -> void:
		if _highlighted_tag_key == tag_key:
			return
		_highlighted_tag_key = tag_key
		for arr in [_blue_nodes, _green_nodes, _red_nodes]:
			for c in arr:
				if is_instance_valid(c):
					c.set_highlighted_tag(tag_key)

	func set_active_filter_target(target_key: String) -> void:
		var norm := "opp" if target_key == "opportunity" else target_key
		if _active_filter_target == norm:
			return
		_active_filter_target = norm
		_refresh_filter_visuals()

	func get_blue_card_global_pos(card_id: String) -> Vector2:
		for c in _blue_nodes:
			if is_instance_valid(c) and c.get_card_id() == card_id:
				return c.global_position + c.size * 0.5
		return global_position + Vector2(size.x * 0.5, 90.0)

	func _card_matches_filter(cid: String, cdef: Dictionary) -> bool:
		if _active_filter_target.is_empty():
			return false
		var res_v: Variant = GameDB.call("card_grants_target", cdef if not cdef.is_empty() else cid, _active_filter_target)
		if typeof(res_v) == TYPE_BOOL:
			return bool(res_v)
		if typeof(res_v) == TYPE_INT or typeof(res_v) == TYPE_FLOAT:
			return float(res_v) > 0.0
		return false

	func set_card_hidden_for_latch(card_id: String, hidden: bool) -> void:
		if card_id.is_empty():
			return
		if hidden:
			_hidden_latch_card_ids[card_id] = true
		else:
			_hidden_latch_card_ids.erase(card_id)
		for pc in _blue_nodes:
			if is_instance_valid(pc) and pc.get_card_id() == card_id:
				_apply_card_filter(pc)

	func _apply_card_filter(pc: PhysicalCard) -> void:
		if pc == null or not is_instance_valid(pc):
			return
		var hidden_a := 0.0 if _hidden_latch_card_ids.has(pc.get_card_id()) else 1.0
		if _active_filter_target.is_empty():
			pc.modulate = Color(1.0, 1.0, 1.0, hidden_a)
			if pc.has_method("set_filter_highlight"):
				pc.call("set_filter_highlight", false)
			return
		var matched := _card_matches_filter(pc.get_card_id(), pc.get_card_data())
		var hi_col := GameDB.target_color(_active_filter_target)
		pc.modulate = Color(1.0, 1.0, 1.0, (1.0 if matched else 0.56) * hidden_a)
		if pc.has_method("set_filter_highlight"):
			pc.call("set_filter_highlight", matched, hi_col)

	func _refresh_filter_visuals() -> void:
		for arr in [_blue_nodes, _green_nodes, _red_nodes]:
			for c in arr:
				_apply_card_filter(c)

	func _clear_all_nodes() -> void:
		for arr in [_blue_nodes, _green_nodes, _red_nodes]:
			for c in arr:
				if is_instance_valid(c):
					c.queue_free()
			arr.clear()
		_card_slot_rects.clear()

	func _sort_blues(entries: Array) -> Array:
		var target_list: Array = []
		var ready_list: Array = []
		var redeem_list: Array = []
		var rest_list: Array = []
		for raw_e in entries:
			var e: Dictionary = raw_e
			var cid := String(e.get("id", ""))
			if _targetable_item_ids.has(cid):
				target_list.append(e)
			elif bool(e.get("can_act", false)) and not bool(e.get("used_today", false)):
				ready_list.append(e)
			elif bool(e.get("can_redeem", false)):
				redeem_list.append(e)
			else:
				rest_list.append(e)
		var out: Array = []
		out.append_array(target_list)
		out.append_array(ready_list)
		out.append_array(redeem_list)
		out.append_array(rest_list)
		return out

	func _wire_card_hover(pc: PhysicalCard, base_pos: Vector2, base_z: int) -> void:
		pc.z_index = base_z
		if "use_external_hover_overlay" in pc:
			pc.set("use_external_hover_overlay", use_external_hover_overlay)
		if pc.has_method("set_elevation_amount"):
			pc.call("set_elevation_amount", 0.16)
		pc.card_hovered.connect(func(_id: String, hov: bool):
			if not is_instance_valid(pc):
				return
			pc.z_index = 85 if hov else base_z
			pc.set_hovered_visual(hov)
			if pc.has_method("set_elevation_amount"):
				pc.call("set_elevation_amount", 0.85 if hov else 0.16)
			var tw := pc.create_tween()
			tw.tween_property(pc, "position", base_pos + (Vector2(0.0, -8.0) if hov else Vector2.ZERO), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pc, "scale", Vector2(1.04, 1.04) if hov else Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			card_hover_changed.emit(pc, hov)
		)

	func _rebuild_tableau() -> void:
		_clear_all_nodes()
		_section_headers.clear()
		_stack_toggle_rect = Rect2()

		var combined: Array[Dictionary] = []
		var g_cnt := 0
		var r_cnt := 0
		for gid in green_ids:
			var gd: Dictionary = GameDB.cards_by_id.get(String(gid), {})
			if not gd.is_empty():
				combined.append(gd)
				g_cnt += 1
		for rid in red_ids:
			var rd: Dictionary = GameDB.cards_by_id.get(String(rid), {})
			if not rd.is_empty():
				combined.append(rd)
				r_cnt += 1

		if blue_entries.is_empty() and combined.is_empty():
			var had_h := size.y > 0.1 or visible
			visible = false
			custom_minimum_size = Vector2(1472.0, 0.0)
			size = Vector2(1472.0, 0.0)
			queue_redraw()
			if had_h:
				layout_height_changed.emit(0.0)
			return

		visible = true
		var p_ctx: Dictionary = get_meta("player_context", {})
		var cur_y := 0.0

		# 1. 在场蓝牌子区（若 p_blues 为空则占严格 0.0px）
		if not blue_entries.is_empty():
			var sorted_b := _sort_blues(blue_entries)
			_section_headers.append({
				"kind": "blue",
				"y": cur_y,
				"blue_count": sorted_b.size(),
				"has_toggle": false
			})
			cur_y += 38.0

			for i in range(sorted_b.size()):
				var e: Dictionary = sorted_b[i]
				var cid := String(e.get("id", ""))
				var cdef: Dictionary = GameDB.cards_by_id.get(cid, e).duplicate(false)
				var can_act := bool(e.get("can_act", false))
				var used_today := bool(e.get("used_today", false))
				var toks := int(e.get("tokens", -1))
				var has_tr := cdef.has("tokenRedeem") and typeof(cdef["tokenRedeem"]) == TYPE_DICTIONARY
				var min_red := 2
				var per_sta := 3
				if has_tr:
					var tr_d: Dictionary = cdef["tokenRedeem"]
					min_red = maxi(2, int(tr_d.get("minTokens", 2)))
					per_sta = maxi(1, int(tr_d.get("staminaPerToken", 3)))
				var qual_red := has_tr and toks >= min_red
				var can_red := bool(e.get("can_redeem", qual_red))
				var is_item_tgt := _targetable_item_ids.has(cid)

				var st_info := {
					"playable": true,
					"blue_ready": can_act or is_item_tgt,
					"blue_used": used_today and not is_item_tgt,
					"can_redeem": can_red or qual_red,
					"selected": is_item_tgt,
					"synergy_resonance": _synergy_card_ids.has(cid),
					"player_context": p_ctx
				}
				if toks >= 0:
					st_info["tokens"] = toks
				if (can_red or qual_red) and toks > 0:
					st_info["redeem_label"] = "兑 +%d" % (toks * per_sta)

				var pos := Vector2(float(i % COLS) * (CARD_W + GAP_X), cur_y + float(i / COLS) * (CARD_H + GAP_Y))
				_card_slot_rects.append(Rect2(pos - Vector2(4.0, 4.0), Vector2(CARD_W + 8.0, CARD_H + 8.0)))

				var pc := PhysicalCard.new()
				add_child(pc)
				pc.setup_card(cdef, st_info)
				pc.set_compact_mode(false)
				pc.set_highlighted_tag(_highlighted_tag_key)
				_apply_card_filter(pc)
				pc.position = pos
				_wire_card_hover(pc, pos, 8 + i)

				var cap_cid := cid
				var cap_act := can_act and not used_today
				var cap_red := can_red
				var cap_tgt := is_item_tgt
				pc.card_pressed.connect(func(_id: String):
					if cap_tgt:
						Sfx.play_chip_clink(2)
						item_token_target_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					elif cap_act:
						Sfx.play_button()
						blue_card_action_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					elif cap_red:
						Sfx.play_chip_clink(2)
						item_tokens_redeem_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					else:
						Sfx.play_error()
				)
				pc.blue_action_requested.connect(func(_id: String):
					if cap_tgt:
						Sfx.play_chip_clink(2)
						item_token_target_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					elif cap_act:
						Sfx.play_button()
						blue_card_action_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					else:
						Sfx.play_error()
				)
				pc.token_redeem_requested.connect(func(_id: String):
					if cap_tgt:
						Sfx.play_chip_clink(2)
						item_token_target_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					elif cap_red:
						Sfx.play_chip_clink(2)
						item_tokens_redeem_clicked.emit(cap_cid, pc.global_position + pc.size * 0.5)
					else:
						Sfx.play_error()
				)
				_blue_nodes.append(pc)

			var b_rows := int(ceil(float(sorted_b.size()) / float(COLS)))
			cur_y += float(b_rows) * CARD_H + float(maxi(0, b_rows - 1)) * GAP_Y + (22.0 if not combined.is_empty() else 12.0)

		# 2. 已打出绿牌与已结算红牌子区（全空时占 0.0px，无空灰框，无说明文字）
		if not combined.is_empty():
			var total_gr := combined.size()
			var show_toggle := total_gr > COLS
			_section_headers.append({
				"kind": "green_red",
				"y": cur_y,
				"green_count": g_cnt,
				"red_count": r_cnt,
				"has_toggle": show_toggle
			})
			if show_toggle:
				_stack_toggle_rect = Rect2(1472.0 - 78.0, cur_y, 78.0, 28.0)
			cur_y += 38.0

			if compact_green_stack and total_gr > COLS:
				var row_step_y := 74.0
				for j in range(total_gr):
					var cd: Dictionary = combined[j]
					var cid2 := String(cd.get("id", ""))
					var pos2 := Vector2(float(j % COLS) * (CARD_W + GAP_X), cur_y + float(j / COLS) * row_step_y)
					_card_slot_rects.append(Rect2(pos2 - Vector2(4.0, 4.0), Vector2(CARD_W + 8.0, CARD_H + 8.0)))

					var pc2 := PhysicalCard.new()
					add_child(pc2)
					pc2.setup_card(cd, {"playable": true, "in_play_mode": true, "synergy_resonance": _synergy_card_ids.has(cid2), "player_context": p_ctx})
					pc2.set_in_play_mode(true)
					pc2.set_highlighted_tag(_highlighted_tag_key)
					_apply_card_filter(pc2)
					pc2.position = pos2
					_wire_card_hover(pc2, pos2, 12 + j)
					if String(cd.get("type", "")) == "red":
						_red_nodes.append(pc2)
					else:
						_green_nodes.append(pc2)
				var c_rows := int(ceil(float(total_gr) / float(COLS)))
				cur_y += float(maxi(0, c_rows - 1)) * row_step_y + CARD_H + 14.0
			else:
				for j in range(total_gr):
					var cd2: Dictionary = combined[j]
					var cid3 := String(cd2.get("id", ""))
					var pos3 := Vector2(float(j % COLS) * (CARD_W + GAP_X), cur_y + float(j / COLS) * (CARD_H + GAP_Y))
					_card_slot_rects.append(Rect2(pos3 - Vector2(4.0, 4.0), Vector2(CARD_W + 8.0, CARD_H + 8.0)))

					var pc3 := PhysicalCard.new()
					add_child(pc3)
					pc3.setup_card(cd2, {"playable": true, "in_play_mode": true, "synergy_resonance": _synergy_card_ids.has(cid3), "player_context": p_ctx})
					pc3.set_in_play_mode(true)
					pc3.set_highlighted_tag(_highlighted_tag_key)
					_apply_card_filter(pc3)
					pc3.position = pos3
					_wire_card_hover(pc3, pos3, 12 + j)
					if String(cd2.get("type", "")) == "red":
						_red_nodes.append(pc3)
					else:
						_green_nodes.append(pc3)
				var g_rows := int(ceil(float(total_gr) / float(COLS)))
				cur_y += float(g_rows) * CARD_H + float(maxi(0, g_rows - 1)) * GAP_Y + 14.0

		var final_h := maxf(0.0, cur_y)
		var changed := absf(size.y - final_h) > 0.5
		custom_minimum_size = Vector2(1472.0, final_h)
		size = Vector2(1472.0, final_h)
		queue_redraw()
		if changed:
			layout_height_changed.emit(final_h)

	func _gui_input(event: InputEvent) -> void:
		if _stack_toggle_rect.size.x <= 0.0:
			return
		if event is InputEventMouseMotion:
			var hov := _stack_toggle_rect.has_point(event.position)
			if hov != _hover_toggle:
				_hover_toggle = hov
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hov else Control.CURSOR_ARROW
				queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if _stack_toggle_rect.has_point(event.position):
				Sfx.play_button()
				compact_green_stack = not compact_green_stack
				_last_signature = ""
				_rebuild_tableau()
				accept_event()

	func _draw() -> void:
		if _section_headers.is_empty() and _card_slot_rects.is_empty():
			return
		var w := size.x
		var breath := 0.5 + 0.5 * sin(_pulse_t * 4.8)

		# 专属下沉卡槽 #AFB9C6（有几张牌只画几个凹槽）
		for sr in _card_slot_rects:
			GameDB.draw_pill(self, sr, Color("#AFB9C6"), Color("#8F9CAA"), 1, 12)
			draw_line(Vector2(sr.position.x + 10.0, sr.position.y + 1.2), Vector2(sr.end.x - 10.0, sr.position.y + 1.2), Color(0.06, 0.09, 0.14, 0.18), 1.2)
			draw_line(Vector2(sr.position.x + 10.0, sr.end.y - 0.8), Vector2(sr.end.x - 10.0, sr.end.y - 0.8), Color(1.0, 1.0, 1.0, 0.62), 1.0)

		# 28px 高嵌入式深石板冷钢小铭牌 #1E2633 + 右侧双层金属导轨刻线
		for hd in _section_headers:
			var hy := float(hd["y"])
			var kind := String(hd["kind"])
			var has_tog := bool(hd.get("has_toggle", false))
			var rail_end_x := (w - 88.0) if has_tog else w

			if kind == "blue":
				var b_txt := "蓝牌 %d" % int(hd.get("blue_count", 0))
				var b_tw := GameDB.font_bold.get_string_size(b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var pw := b_tw + 28.0
				var plq := Rect2(0.0, hy, pw, 28.0)
				GameDB.draw_pill(self, plq, Color("#1E2633"), Color("#3B495E"), 1, 7)
				GameDB.draw_pill(self, Rect2(8.0, hy + 7.0, 4.0, 14.0), Color("#3B82F6"), Color(0, 0, 0, 0), 0, 2)
				draw_string(GameDB.font_bold, Vector2(18.0, hy + 19.0), b_txt, HORIZONTAL_ALIGNMENT_LEFT, b_tw + 6.0, 13, Color("#DBEAFE"))
				draw_line(Vector2(plq.end.x + 10.0, hy + 13.0), Vector2(rail_end_x, hy + 13.0), Color("#8E9BA9"), 1.0)
				draw_line(Vector2(plq.end.x + 10.0, hy + 14.5), Vector2(rail_end_x, hy + 14.5), Color(1.0, 1.0, 1.0, 0.72), 1.0)
			else:
				var gc := int(hd.get("green_count", 0))
				var rc := int(hd.get("red_count", 0))
				var g_txt := "绿牌 %d" % gc
				var r_txt := "红牌 %d" % rc
				var g_tw := GameDB.font_bold.get_string_size(g_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if gc > 0 else 0.0
				var r_tw := GameDB.font_bold.get_string_size(r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if rc > 0 else 0.0
				var pw2 := 16.0
				if gc > 0:
					pw2 += 10.0 + g_tw
				if gc > 0 and rc > 0:
					pw2 += 16.0
				if rc > 0:
					pw2 += 10.0 + r_tw
				var plq2 := Rect2(0.0, hy, pw2, 28.0)
				GameDB.draw_pill(self, plq2, Color("#1E2633"), Color("#3B495E"), 1, 7)

				var cx := 8.0
				if gc > 0:
					GameDB.draw_pill(self, Rect2(cx, hy + 7.0, 4.0, 14.0), Color("#10B981"), Color(0, 0, 0, 0), 0, 2)
					draw_string(GameDB.font_bold, Vector2(cx + 10.0, hy + 19.0), g_txt, HORIZONTAL_ALIGNMENT_LEFT, g_tw + 6.0, 13, Color("#D1FAE5"))
					cx += 10.0 + g_tw
				if gc > 0 and rc > 0:
					draw_line(Vector2(cx + 8.0, hy + 7.5), Vector2(cx + 8.0, hy + 20.5), Color("#475569"), 1.0)
					cx += 16.0
				if rc > 0:
					GameDB.draw_pill(self, Rect2(cx, hy + 7.0, 4.0, 14.0), Color("#F43F5E"), Color(0, 0, 0, 0), 0, 2)
					draw_string(GameDB.font_bold, Vector2(cx + 10.0, hy + 19.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, r_tw + 6.0, 13, Color("#FFE4E6"))

				draw_line(Vector2(plq2.end.x + 10.0, hy + 13.0), Vector2(rail_end_x, hy + 13.0), Color("#8E9BA9"), 1.0)
				draw_line(Vector2(plq2.end.x + 10.0, hy + 14.5), Vector2(rail_end_x, hy + 14.5), Color(1.0, 1.0, 1.0, 0.72), 1.0)

		for b_pc in _blue_nodes:
			if is_instance_valid(b_pc) and _targetable_item_ids.has(b_pc.get_card_id()):
				var gr := Rect2(b_pc.position - Vector2(5.0, 5.0), Vector2(CARD_W + 10.0, CARD_H + 10.0))
				GameDB.draw_pill(self, gr, Color("#10B981", lerpf(0.14, 0.30, breath)), Color("#10B981"), 2, 16)

		if _stack_toggle_rect.size.x > 0.0:
			var t_bg := Color("#286684") if _hover_toggle else Color("#1E2633")
			var t_bd := Color("#93C5FD") if _hover_toggle else Color("#475569")
			GameDB.draw_pill(self, _stack_toggle_rect, t_bg, t_bd, 1, 7)
			draw_string(GameDB.font_bold, Vector2(_stack_toggle_rect.position.x, _stack_toggle_rect.position.y + 19.0), "平铺" if compact_green_stack else "叠放", HORIZONTAL_ALIGNMENT_CENTER, _stack_toggle_rect.size.x, 13, Color("#F8FAFC"))
