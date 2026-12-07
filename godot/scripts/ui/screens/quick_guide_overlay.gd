class_name QuickGuideOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1.1 规则说明（平实日常语言 · 自动识别牌局上下文 · 微缩图解 · 丝滑开关动效）

signal closed()
signal open_tutorial_requested()

var can_show_spotlight: bool = false
var in_active_match: bool = false
var is_online_match: bool = false
var _confirm_tut_open: bool = false
var _confirm_guard_t: float = 0.0
var _close_rect: Rect2 = Rect2()
var _tut_rect: Rect2 = Rect2()
var _confirm_box_rect: Rect2 = Rect2()
var _confirm_cancel_rect: Rect2 = Rect2()
var _confirm_ok_rect: Rect2 = Rect2()
var _card_rects: Array[Rect2] = []
var _hover_id: String = ""
var _hover_card_idx: int = -1
var _closing: bool = false
var _panel_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pivot_offset = Vector2(960.0, 540.0)
	z_index = 235
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if _confirm_guard_t > 0.0:
		_confirm_guard_t = maxf(0.0, _confirm_guard_t - delta)


func _detect_tabletop_active(explicit_flag: bool) -> bool:
	var p := get_parent()
	if p != null and ("deck_box_view" in p):
		var dbv: Control = p.get("deck_box_view")
		if dbv != null and dbv.visible:
			return false
		var sv: Control = p.get("setup_view") if ("setup_view" in p) else null
		if sv != null and sv.visible:
			return false
		var ev: Control = p.get("endgame_view") if ("endgame_view" in p) else null
		if ev != null and ev.visible:
			return false
		return true
	return explicit_flag


func _open_confirm_tutorial_modal() -> void:
	_confirm_tut_open = true
	_confirm_guard_t = 0.0 if DisplayServer.get_name() == "headless" else 0.35
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	var cx := (w - 448.0) * 0.5
	var cy := (h - 178.0) * 0.5
	_confirm_box_rect = Rect2(cx, cy, 448.0, 178.0)
	_confirm_cancel_rect = Rect2(cx + 168.0, cy + 122.0, 96.0, 36.0)
	_confirm_ok_rect = Rect2(cx + 276.0, cy + 122.0, 148.0, 36.0)


func _launch_tutorial_now() -> void:
	_confirm_tut_open = false
	_confirm_guard_t = 0.0
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	visible = false
	_closing = false
	scale = Vector2.ONE
	modulate = Color.WHITE
	open_tutorial_requested.emit()


func open_guide(in_tabletop: bool = false) -> void:
	_closing = false
	_confirm_tut_open = false
	_confirm_guard_t = 0.0
	can_show_spotlight = _detect_tabletop_active(in_tabletop)
	is_online_match = false
	in_active_match = can_show_spotlight
	var p := get_parent()
	if p != null:
		if "net_mgr" in p:
			var nm = p.get("net_mgr")
			if nm != null and nm.has_method("is_online") and bool(nm.is_online()):
				is_online_match = true
		if "deck_box_view" in p:
			var dbv: Control = p.get("deck_box_view")
			var sv: Control = p.get("setup_view") if ("setup_view" in p) else null
			var ev: Control = p.get("endgame_view") if ("endgame_view" in p) else null
			if dbv != null and dbv.visible:
				in_active_match = false
			elif ev != null and ev.visible:
				in_active_match = false
			elif sv != null and sv.visible:
				in_active_match = true
			else:
				in_active_match = true
			if "_in_tutorial_match" in p and bool(p.get("_in_tutorial_match")):
				in_active_match = false
	visible = true
	pivot_offset = (size if size.x > 400.0 else Vector2(1920.0, 1080.0)) * 0.5
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	if DisplayServer.get_name() == "headless":
		scale = Vector2.ONE
		modulate = Color.WHITE
	else:
		scale = Vector2(0.95, 0.95)
		modulate = Color(1, 1, 1, 0.0)
		_panel_tween = create_tween()
		_panel_tween.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_panel_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.16)
	queue_redraw()


func close_guide(emit_closed_sig: bool = true) -> void:
	if not visible or _closing:
		return
	_confirm_tut_open = false
	_confirm_guard_t = 0.0
	_closing = true
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	if DisplayServer.get_name() == "headless":
		visible = false
		_closing = false
		if emit_closed_sig:
			closed.emit()
		return
	_panel_tween = create_tween()
	_panel_tween.tween_property(self, "scale", Vector2(0.96, 0.96), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_panel_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.13)
	_panel_tween.tween_callback(func():
		visible = false
		_closing = false
		scale = Vector2.ONE
		modulate = Color.WHITE
		if emit_closed_sig:
			closed.emit()
	)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _confirm_tut_open:
			if _confirm_guard_t <= 0.0:
				Sfx.play_button()
				_confirm_tut_open = false
				queue_redraw()
		else:
			Sfx.play_button()
			close_guide(true)


func _gui_input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		var hc := -1
		if _confirm_tut_open:
			if _confirm_ok_rect.has_point(mpos):
				h = "conf_ok"
			elif _confirm_cancel_rect.has_point(mpos):
				h = "conf_cancel"
		else:
			if _close_rect.has_point(mpos):
				h = "close"
			elif not is_online_match and _tut_rect.size.x > 0.0 and _tut_rect.has_point(mpos):
				h = "tut"
			for i in range(_card_rects.size()):
				if _card_rects[i].has_point(mpos):
					hc = i
					break
		if h != _hover_id or hc != _hover_card_idx:
			_hover_id = h
			_hover_card_idx = hc
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if _confirm_tut_open:
				if _confirm_guard_t <= 0.0:
					Sfx.play_button()
					_confirm_tut_open = false
					queue_redraw()
			else:
				Sfx.play_button()
				close_guide(true)
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if _confirm_tut_open:
			if _confirm_guard_t > 0.0:
				return
			if _confirm_ok_rect.has_point(event.position):
				Sfx.play_stamp()
				_launch_tutorial_now()
				return
			if _confirm_cancel_rect.has_point(event.position) or not _confirm_box_rect.has_point(event.position):
				Sfx.play_button()
				_confirm_tut_open = false
				queue_redraw()
			return
		var box := Rect2(180.0, 68.0, 1560.0, 944.0)
		if not is_online_match and _tut_rect.size.x > 0.0 and _tut_rect.has_point(event.position):
			if in_active_match:
				Sfx.play_button()
				_open_confirm_tutorial_modal()
				queue_redraw()
			else:
				Sfx.play_stamp()
				_launch_tutorial_now()
			return
		if _close_rect.has_point(event.position) or not box.has_point(event.position):
			Sfx.play_button()
			close_guide(true)


func _draw_wrapped_text(txt: String, pos: Vector2, max_w: float, fsz: int, col: Color) -> void:
	var tp := TextParagraph.new()
	tp.width = max_w
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.add_string(PhysicalCard.bind_cjk_punctuation_static(txt), GameDB.font_sans, fsz)
	tp.draw(get_canvas_item(), pos, col)


func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_tut_rect = Rect2()
	_card_rects.clear()
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.09, 0.78), true)

	var box := Rect2(180.0, 68.0, 1560.0, 944.0)
	GameDB.draw_panel_pod(self, box, GameDB.COL_PORCELAIN, Color("#60A5FA"), 18, 26, 0.46, 2)

	var head := Rect2(box.position.x, box.position.y, box.size.x, 68.0)
	var h_sb := StyleBoxFlat.new()
	h_sb.bg_color = GameDB.COL_SLATE_DARK
	h_sb.corner_radius_top_left = 18
	h_sb.corner_radius_top_right = 18
	h_sb.border_width_bottom = 2
	h_sb.border_color = Color("#3B82B6")
	h_sb.anti_aliasing = true
	draw_style_box(h_sb, head)

	var tree_ic := GameDB.get_icon("res_expValue")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(box.position.x + 28.0, box.position.y + 19.0, 36.0, 30.0), false)
	draw_string(GameDB.font_bold, Vector2(box.position.x + 76.0, box.position.y + 44.0), "规则说明", HORIZONTAL_ALIGNMENT_LEFT, 360.0, 22, Color("#F8FAFC"))

	if not is_online_match:
		_tut_rect = Rect2(box.end.x - 256.0, box.position.y + 14.0, 128.0, 40.0)
		GameDB.draw_pill(self, _tut_rect, Color("#3B82B6") if _hover_id == "tut" else Color("#286684"), Color("#7DD3FC"), 1, 9)
		draw_string(GameDB.font_bold, Vector2(_tut_rect.position.x, _tut_rect.position.y + 26.0), "新手教学 ▸", HORIZONTAL_ALIGNMENT_CENTER, 128.0, 14, Color("#FFFFFF"))

	_close_rect = Rect2(box.end.x - 114.0, box.position.y + 14.0, 88.0, 40.0)
	GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#242C3B"), Color("#93C5FD"), 1, 9)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 26.0), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 88.0, 14, Color("#FFFFFF"))

	# 顶部圣心医院氛围窄幅横插画条
	var banner := Rect2(box.position.x + 28.0, box.position.y + 82.0, box.size.x - 56.0, 62.0)
	GameDB.draw_pill(self, banner, Color("#151C28"), Color("#3B4A62"), 1, 12)
	var title_art := GameDB.get_title_art()
	if title_art != null:
		var tw_a := float(title_art.get_width())
		var th_a := float(title_art.get_height())
		var sh_a := minf(th_a, tw_a * (banner.size.y / banner.size.x))
		draw_texture_rect_region(title_art, Rect2(banner.position + Vector2(2, 2), banner.size - Vector2(4, 4)), Rect2(0, (th_a - sh_a) * 0.42, tw_a, sh_a), Color(0.85, 0.90, 0.98, 0.34))
	draw_string(GameDB.font_bold, Vector2(banner.position.x + 24.0, banner.position.y + 38.0), "推满路线、权限、混乱三条进度逃出医院，终局凭实验价值、地图房间、里程碑、奖项与卡牌结算总分。", HORIZONTAL_ALIGNMENT_LEFT, banner.size.x - 48.0, 16, Color("#F1F5F9"))

	var cards := [
		{
			"num": "01",
			"title": "胜利条件",
			"icons": ["route", "authority", "chaos", "karma"],
			"body": "不论单人还是对战，把路线 12 格、权限 8 格、混乱 14 格全部推满后，都会在当晚入夜进入终局结算。单人模式需在第 10 天结束前推满并按总分评定 S、A、B、C 等级，对战模式不限天数，总分更高的一方获胜。"
		},
		{
			"num": "02",
			"title": "日间行动与双模式手牌",
			"icons": ["stamina", "card", "opp", "clue"],
			"body": "白天每轮最多做 2 次行动，对战时做满 2 次行动后轮到对手。若中途点击左下【结束今日行动】，则会直接结束你今天白天的全部行动。整张白瓷长桌面支持上下滚动，也可按 Tab 键或点右上按钮随时切换为底部悬浮扇形握牌。"
		},
		{
			"num": "03",
			"title": "打牌抵扣与三色牌",
			"icons": ["psy", "trust", "hazard", "seat"],
			"body": "买牌每张 3 体力，打牌默认花体力。带异能标志可用 1 异能抵 2 体力，带信任标志可用 1 信任度抵 3 体力，超出牌面费用的抵扣不返体力。绿牌打出生效，蓝牌常驻桌面提供被动或每天发动 1 次技能，红牌结算后单独归档计分，不进弃牌堆。"
		},
		{
			"num": "04",
			"title": "夜间结算、理智与贴贴",
			"icons": ["expValue", "sanity", "bond", "itemToken"],
			"body": "每晚自动按实验价值加体质恢复体力，按六项属性产出资源，没用完的机会按 1 比 3 恢复理智。权限不足强闯内圈房间会扣理智，降到 0 会陷入疯狂，白天只能做标准行动。推满进度当天还会解锁【贴贴】提升羁绊，配合羁绊牌拿高分。"
		}
	]

	var gx := box.position.x + 28.0
	var gy := banner.end.y + 16.0
	var cw := (box.size.x - 56.0 - 20.0) * 0.5
	var ch := 218.0

	for i in range(cards.size()):
		var c: Dictionary = cards[i]
		var rx := gx + float(i % 2) * (cw + 20.0)
		var is_hov_c := (_hover_card_idx == i)
		var ry := gy + float(i / 2) * (ch + 16.0) - (3.0 if is_hov_c else 0.0)
		var cr := Rect2(rx, ry, cw, ch)
		_card_rects.append(Rect2(rx, gy + float(i / 2) * (ch + 16.0), cw, ch))
		GameDB.draw_panel_pod(self, cr, Color("#FFFFFF"), Color("#3B82B6") if is_hov_c else Color("#CBD5E1"), 12, 12 if is_hov_c else 6, 0.14, 2 if is_hov_c else 1)

		var badge_r := Rect2(rx + 18.0, ry + 15.0, 42.0, 30.0)
		GameDB.draw_pill(self, badge_r, Color("#286684"), Color.TRANSPARENT, 0, 8)
		draw_string(GameDB.font_num, Vector2(badge_r.position.x, badge_r.position.y + 21.5), String(c["num"]), HORIZONTAL_ALIGNMENT_CENTER, 42.0, 15, Color("#FFFFFF"))
		draw_string(GameDB.font_bold, Vector2(rx + 70.0, ry + 37.0), String(c["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 220.0, 18, GameDB.COL_INK)

		var ix := cr.end.x - 20.0
		var ic_list: Array = c["icons"]
		for k in range(ic_list.size() - 1, -1, -1):
			ix -= 26.0
			var tex := GameDB.get_res_icon(String(ic_list[k]))
			if tex != null:
				draw_texture_rect(tex, Rect2(ix, ry + 17.0, 24.0, 24.0), false)
			ix -= 6.0

		draw_line(Vector2(rx + 18.0, ry + 56.0), Vector2(cr.end.x - 18.0, ry + 56.0), Color("#E2E8F0"), 1.0)
		_draw_wrapped_text(String(c["body"]), Vector2(rx + 18.0, ry + 68.0), cw - 36.0, 15, GameDB.COL_TEXT)

	# 底部牌面符号微缩图解舱（图解内部严格只画图标与纯数字，说明文字置于下方）
	var leg_y := gy + ch * 2.0 + 34.0
	var leg_r := Rect2(gx, leg_y, box.size.x - 56.0, 274.0)
	GameDB.draw_panel_pod(self, leg_r, Color("#EDF1F6"), Color("#C4CDD8"), 14, 0, 0.0, 1)
	draw_string(GameDB.font_bold, Vector2(leg_r.position.x + 22.0, leg_r.position.y + 32.0), "牌面图标速查", HORIZONTAL_ALIGNMENT_LEFT, 480.0, 17, GameDB.COL_INK)

	var shapes := [
		{
			"kind": "cost_offset",
			"title": "费用与抵扣",
			"desc": "左上八边形数字是打牌体力费用。带金色八边形外框的异能或信任标志，代表可用异能或信任度抵扣费用。"
		},
		{
			"kind": "attr_prod",
			"title": "每晚产出",
			"desc": "深色刻度框里的加号数字代表永久提升对应属性，此后每天夜晚都会自动产出这项资源。"
		},
		{
			"kind": "immediate_stock",
			"title": "立即获得",
			"desc": "浅色圆角框里的图标与数字代表打出当场立即拿到的现成资源，不会增加每晚产出。"
		},
		{
			"kind": "vp_and_req",
			"title": "打出条件与算分",
			"desc": "条件条满足时亮绿勾，未满足时亮红叹号。右下角鎏金铭牌代表终局按比例结算的高分牌。"
		}
	]

	var sw := (leg_r.size.x - 44.0 - 36.0) / 4.0
	for j in range(shapes.size()):
		var sh: Dictionary = shapes[j]
		var sx := leg_r.position.x + 22.0 + float(j) * (sw + 12.0)
		var sy := leg_r.position.y + 48.0
		var sr := Rect2(sx, sy, sw, 206.0)
		GameDB.draw_panel_pod(self, sr, Color("#FFFFFF"), Color("#CBD5E1"), 12, 0, 0.0, 1)
		_draw_mini_diagram(String(sh["kind"]), Rect2(sx + 16.0, sy + 14.0, sw - 32.0, 52.0))
		draw_string(GameDB.font_bold, Vector2(sx + 16.0, sy + 88.0), String(sh["title"]), HORIZONTAL_ALIGNMENT_LEFT, sw - 32.0, 16, GameDB.COL_INK)
		_draw_wrapped_text(String(sh["desc"]), Vector2(sx + 16.0, sy + 104.0), sw - 32.0, 13, GameDB.COL_TEXT)

	if _confirm_tut_open:
		draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.06, 0.10, 0.62), true)
		var cx := (w - 448.0) * 0.5
		var cy := (h - 178.0) * 0.5
		_confirm_box_rect = Rect2(cx, cy, 448.0, 178.0)
		_confirm_cancel_rect = Rect2(cx + 168.0, cy + 122.0, 96.0, 36.0)
		_confirm_ok_rect = Rect2(cx + 276.0, cy + 122.0, 148.0, 36.0)
		GameDB.draw_panel_pod(self, _confirm_box_rect, Color("#161B24", 0.98), Color("#3B82B6"), 16, 24, 0.48, 2)
		GameDB.draw_pill(self, Rect2(cx + 24.0, cy + 20.0, 4.0, 18.0), Color("#38BDF8"), Color.TRANSPARENT, 0, 2)
		draw_string(GameDB.font_bold, Vector2(cx + 38.0, cy + 36.0), "离开当前牌局？", HORIZONTAL_ALIGNMENT_LEFT, 368.0, 18, Color("#F8FAFC"))
		_draw_wrapped_text("当前对局进度会自动保存，教学结束后你随时可以从主界面【继续游戏】回到这局游戏。", Vector2(cx + 24.0, cy + 56.0), 400.0, 15, Color("#CBD5E1"))

		var c_hov := _hover_id == "conf_cancel"
		GameDB.draw_pill(self, _confirm_cancel_rect, Color("#2B3548") if c_hov else Color("#202736"), Color("#475569"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_cancel_rect.position.x, _confirm_cancel_rect.position.y + 24.0), "取消", HORIZONTAL_ALIGNMENT_CENTER, 96.0, 14, Color("#F8FAFC") if c_hov else Color("#CBD5E1"))

		var ok_hov := _hover_id == "conf_ok"
		GameDB.draw_pill(self, _confirm_ok_rect, Color("#3B82B6") if ok_hov else Color("#286684"), Color("#7DD3FC"), 1, 10)
		draw_string(GameDB.font_bold, Vector2(_confirm_ok_rect.position.x, _confirm_ok_rect.position.y + 24.0), "进入新手教学 ▸", HORIZONTAL_ALIGNMENT_CENTER, 148.0, 14, Color("#FFFFFF"))


func _draw_mini_diagram(kind: String, r: Rect2) -> void:
	GameDB.draw_pill(self, r, Color("#F8FAFC"), Color("#E2E8F0"), 1, 8)
	var cy := r.get_center().y
	match kind:
		"cost_offset":
			var gp := GameDB.get_icon("plate_stamina_gold")
			if gp != null:
				draw_texture_rect(gp, Rect2(r.position.x + 14.0, cy - 17.0, 34.0, 34.0), false)
			draw_string(GameDB.font_num, Vector2(r.position.x + 14.0, cy + 6.0), "8", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 16, GameDB.COL_INK)
			var p_oct := Rect2(r.position.x + 68.0, cy - 15.0, 30.0, 30.0)
			GameDB.draw_octagon_badge(self, p_oct, Color("#291F0E"), Color("#FBBF24"), 1.8)
			var pic := GameDB.get_tag_icon("psy")
			if pic != null:
				draw_texture_rect(pic, Rect2(p_oct.position + Vector2(3, 3), Vector2(24, 24)), false)
			var t_oct := Rect2(r.position.x + 108.0, cy - 15.0, 30.0, 30.0)
			GameDB.draw_octagon_badge(self, t_oct, Color("#291F0E"), Color("#FBBF24"), 1.8)
			var tic := GameDB.get_tag_icon("trust")
			if tic != null:
				draw_texture_rect(tic, Rect2(t_oct.position + Vector2(3, 3), Vector2(24, 24)), false)
		"attr_prod":
			var abox := Rect2(r.position.x + 16.0, cy - 17.0, 74.0, 34.0)
			GameDB.draw_pill(self, abox, Color("#1A2230"), Color("#60A5FA"), 1, 7)
			var ic1 := GameDB.get_res_icon("psy")
			if ic1 != null:
				draw_texture_rect(ic1, Rect2(abox.position.x + 8.0, cy - 12.0, 24.0, 24.0), false)
			draw_string(GameDB.font_num, Vector2(abox.position.x + 36.0, cy + 6.0), "+1", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 16, Color("#BAE6FD"))
		"immediate_stock":
			var sbox := Rect2(r.position.x + 16.0, cy - 17.0, 74.0, 34.0)
			GameDB.draw_pill(self, sbox, Color("#ECFDF5"), Color("#10B981"), 1, 17)
			var ic2 := GameDB.get_res_icon("clue")
			if ic2 != null:
				draw_texture_rect(ic2, Rect2(sbox.position.x + 8.0, cy - 12.0, 24.0, 24.0), false)
			draw_string(GameDB.font_num, Vector2(sbox.position.x + 36.0, cy + 6.0), "+2", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 16, Color("#065F46"))
		"vp_and_req":
			var chk := Rect2(r.position.x + 14.0, cy - 14.0, 28.0, 28.0)
			GameDB.draw_pill(self, chk, Color("#1F7358"), Color("#6EE7B7"), 1, 7)
			draw_polyline(PackedVector2Array([chk.position + Vector2(7, 14), chk.position + Vector2(12, 19), chk.position + Vector2(21, 9)]), Color("#FFFFFF"), 2.2, true)
			var vpp := Rect2(r.position.x + 56.0, cy - 14.0, 76.0, 28.0)
			GameDB.draw_pill(self, vpp, Color("#3B1D06"), Color("#FBBF24"), 2, 14)
			draw_string(GameDB.font_num, Vector2(vpp.position.x + 10.0, cy + 5.5), "1/5", HORIZONTAL_ALIGNMENT_LEFT, 42.0, 13, Color("#FEF08A"))
			var bic := GameDB.get_res_icon("bond")
			if bic != null:
				draw_texture_rect(bic, Rect2(vpp.end.x - 24.0, cy - 10.0, 20.0, 20.0), false)
