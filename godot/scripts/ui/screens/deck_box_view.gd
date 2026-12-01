class_name DeckBoxView
extends Control

## 《白屋 · 逃离圣心医院》v2.1 圣心走廊电影级主画面与渐进式模式入口
## 去墨绿纯石墨暗调渐晕、暖银微尘光影、首屏零解释废话 + 右上角一键窗口/全屏切换

signal start_match_requested(mode: String, selected_chapters: Array, dual_role: bool)
signal open_codex_requested()
signal open_guide_requested()
signal toggle_fullscreen_requested()

var selected_mode: String = "solo"
var dual_role_mode: bool = false
var active_preset: String = "s1_standard"
var enabled_chapters: Dictionary = {}

var _stage: String = "root"
var _custom_modal_open: bool = false
var _stage_blend: float = 0.0

var _root_btn_rects: Dictionary = {}
var _mode_card_rects: Dictionary = {}
var _win_mode_rect: Rect2 = Rect2()
var _back_rect: Rect2 = Rect2()
var _custom_btn_rect: Rect2 = Rect2()
var _modal_box_rect: Rect2 = Rect2()
var _modal_close_rect: Rect2 = Rect2()
var _dual_toggle_rect: Rect2 = Rect2()
var _preset_rects: Dictionary = {}
var _chap_rects: Dictionary = {}

var _hover_id: String = ""
var _anim_t: float = 0.0
var _hover_lifts: Dictionary = {}
var _dust_motes: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_preset("s1_standard")
	_init_dust_motes()

func reset_to_root() -> void:
	_stage = "root"
	_custom_modal_open = false
	_stage_blend = 0.0
	_hover_id = ""
	queue_redraw()

func _init_dust_motes() -> void:
	_dust_motes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201
	for _i in range(44):
		_dust_motes.append({
			"x": rng.randf_range(0.0, 1920.0),
			"y": rng.randf_range(0.0, 1080.0),
			"vx": rng.randf_range(-9.0, 11.0),
			"vy": rng.randf_range(-18.0, -5.5),
			"r": rng.randf_range(1.4, 3.6),
			"phase": rng.randf_range(0.0, TAU),
			"alpha": rng.randf_range(0.16, 0.52)
		})

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	var target_b := 1.0 if _stage == "mode_select" else 0.0
	_stage_blend = lerpf(_stage_blend, target_b, minf(1.0, delta * 10.5))

	for m in _dust_motes:
		var nx := float(m["x"]) + float(m["vx"]) * delta + sin(_anim_t * 0.7 + float(m["phase"])) * 4.0 * delta
		var ny := float(m["y"]) + float(m["vy"]) * delta
		if ny < -12.0:
			ny = 1092.0
		if nx < -12.0:
			nx = 1932.0
		elif nx > 1932.0:
			nx = -12.0
		m["x"] = nx
		m["y"] = ny

	for k in ["enter", "codex", "guide", "quit", "solo", "vs_ai", "pvp"]:
		var want := 1.0 if _hover_id == k else 0.0
		_hover_lifts[k] = lerpf(float(_hover_lifts.get(k, 0.0)), want, minf(1.0, delta * 14.0))

	queue_redraw()

func _apply_preset(preset: String) -> void:
	active_preset = preset
	enabled_chapters.clear()
	for ch in GameDB.memory_chapters:
		var k := String(ch["key"])
		var grp := String(ch["group"])
		match preset:
			"base_only":
				enabled_chapters[k] = false
			"s1_standard":
				enabled_chapters[k] = (grp == "season1")
			"full_148":
				enabled_chapters[k] = true
	queue_redraw()

func get_selected_chapter_keys() -> Array:
	var out: Array = []
	for ch in GameDB.memory_chapters:
		var k := String(ch["key"])
		if bool(enabled_chapters.get(k, false)):
			out.append(k)
	return out

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _custom_modal_open:
			Sfx.play_button()
			_custom_modal_open = false
			get_viewport().set_input_as_handled()
			queue_redraw()
		elif _stage == "mode_select":
			Sfx.play_button()
			_stage = "root"
			get_viewport().set_input_as_handled()
			queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var hid := _hit_test(mpos)
		if hid != _hover_id:
			_hover_id = hid
			if not hid.is_empty():
				Sfx.play_card_hover(0.045)
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if _custom_modal_open:
				Sfx.play_button()
				_custom_modal_open = false
				queue_redraw()
			elif _stage == "mode_select":
				Sfx.play_button()
				_stage = "root"
				queue_redraw()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position

		if not _custom_modal_open and _win_mode_rect.has_point(mpos):
			Sfx.play_button()
			toggle_fullscreen_requested.emit()
			queue_redraw()
			return

		if _custom_modal_open:
			if _modal_close_rect.has_point(mpos) or not _modal_box_rect.has_point(mpos):
				Sfx.play_button()
				_custom_modal_open = false
				queue_redraw()
				return
			if _dual_toggle_rect.has_point(mpos):
				Sfx.play_button()
				dual_role_mode = not dual_role_mode
				queue_redraw()
				return
			for pk in _preset_rects.keys():
				if _preset_rects[pk].has_point(mpos):
					Sfx.play_button()
					_apply_preset(String(pk))
					return
			for ck in _chap_rects.keys():
				if _chap_rects[ck].has_point(mpos):
					Sfx.play_button()
					active_preset = "custom"
					enabled_chapters[ck] = not bool(enabled_chapters.get(ck, false))
					queue_redraw()
					return
			return

		if _stage == "root":
			for rk in _root_btn_rects.keys():
				if _root_btn_rects[rk].has_point(mpos):
					match String(rk):
						"enter":
							Sfx.play_stamp()
							_stage = "mode_select"
							queue_redraw()
						"codex":
							Sfx.play_button()
							open_codex_requested.emit()
						"guide":
							Sfx.play_button()
							open_guide_requested.emit()
						"quit":
							Sfx.play_button()
							get_tree().quit()
					return
		else:
			if _back_rect.has_point(mpos):
				Sfx.play_button()
				_stage = "root"
				queue_redraw()
				return
			if _custom_btn_rect.has_point(mpos):
				Sfx.play_button()
				_custom_modal_open = true
				queue_redraw()
				return
			for mk in _mode_card_rects.keys():
				if _mode_card_rects[mk].has_point(mpos):
					selected_mode = String(mk)
					Sfx.play_stamp()
					start_match_requested.emit(selected_mode, get_selected_chapter_keys(), dual_role_mode)
					return

func _hit_test(mpos: Vector2) -> String:
	if _custom_modal_open:
		if _modal_close_rect.has_point(mpos):
			return "modal_close"
		if _dual_toggle_rect.has_point(mpos):
			return "dual"
		for pk in _preset_rects.keys():
			if _preset_rects[pk].has_point(mpos):
				return "pre:" + String(pk)
		for ck in _chap_rects.keys():
			if _chap_rects[ck].has_point(mpos):
				return "ch:" + String(ck)
		return ""

	if _win_mode_rect.has_point(mpos):
		return "win_mode"

	if _stage == "root":
		for rk in _root_btn_rects.keys():
			if _root_btn_rects[rk].has_point(mpos):
				return String(rk)
	else:
		if _back_rect.has_point(mpos):
			return "back"
		if _custom_btn_rect.has_point(mpos):
			return "custom"
		for mk in _mode_card_rects.keys():
			if _mode_card_rects[mk].has_point(mpos):
				return String(mk)
	return ""

func _draw() -> void:
	var w := size.x
	var h := size.y
	_root_btn_rects.clear()
	_mode_card_rects.clear()
	_preset_rects.clear()
	_chap_rects.clear()

	# 1. 全画幅圣心医院走廊主视觉
	draw_rect(Rect2(0, 0, w, h), Color("#0D1016"), true)
	var bg_tex := GameDB.get_title_art()
	var lamp_flicker := 0.97 + 0.03 * sin(_anim_t * 2.1) * cos(_anim_t * 5.7)
	if bg_tex != null:
		var zoom := 1.03 + 0.018 * sin(_anim_t * 0.42) + _stage_blend * 0.035
		var dw := w * zoom
		var dh := h * zoom
		var dx := (w - dw) * 0.5 + (1.0 - _stage_blend) * 42.0
		var dy := (h - dh) * 0.5
		var tint_v := lerpf(0.96, 0.50, _stage_blend) * lamp_flicker
		draw_texture_rect(bg_tex, Rect2(dx, dy, dw, dh), false, Color(tint_v * 0.96, tint_v * 0.97, tint_v, 1.0))

	var tree_glow_a := (0.09 + 0.04 * sin(_anim_t * 1.6)) * (1.0 - _stage_blend * 0.45)
	draw_circle(Vector2(w * 0.54, h * 0.54), 240.0, Color(0.75, 0.85, 0.98, tree_glow_a))
	draw_circle(Vector2(w * 0.54, h * 0.54), 120.0, Color(0.95, 0.92, 0.82, tree_glow_a * 0.65))

	for m in _dust_motes:
		var pulse_a := float(m["alpha"]) * (0.65 + 0.35 * sin(_anim_t * 1.9 + float(m["phase"])))
		draw_circle(Vector2(float(m["x"]), float(m["y"])), float(m["r"]), Color(0.92, 0.95, 1.0, pulse_a))

	# 左侧去墨绿纯石墨电影暗角
	var grad_alpha_scale := 1.0 - _stage_blend * 0.55
	for step_i in range(24):
		var u := float(step_i) / 24.0
		var u_next := float(step_i + 1) / 24.0
		var x0 := u * 900.0
		var bw := (u_next - u) * 900.0 + 1.5
		var a := pow(1.0 - u, 1.65) * 0.90 * grad_alpha_scale
		draw_rect(Rect2(x0, 0, bw, h), Color(0.05, 0.06, 0.09, a), true)

	if _stage_blend > 0.01:
		draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.06, 0.09, 0.66 * _stage_blend), true)

	# 右上角简洁窗口/全屏切换按钮
	var is_fs := DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
	_win_mode_rect = Rect2(w - 134.0, 26.0, 104.0, 38.0)
	GameDB.draw_pill(self, _win_mode_rect, Color("#286684") if _hover_id == "win_mode" else Color(0.09, 0.11, 0.15, 0.82), Color("#60A5FA") if _hover_id == "win_mode" else Color(0.35, 0.42, 0.52, 0.72), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_win_mode_rect.position.x, _win_mode_rect.position.y + 25.0), "窗口模式" if is_fs else "全屏显示", HORIZONTAL_ALIGNMENT_CENTER, 104.0, 14, Color("#F8FAFC"))

	if _stage_blend < 0.98:
		var root_a := clampf(1.0 - _stage_blend * 1.35, 0.0, 1.0)
		var shift_x := -72.0 * _stage_blend
		_draw_root_menu(shift_x, root_a)

	if _stage_blend > 0.02:
		var mode_a := clampf((_stage_blend - 0.08) / 0.92, 0.0, 1.0)
		_draw_mode_cards_stage(w, h, mode_a)

	if _custom_modal_open:
		_draw_custom_modal(w, h)

func _draw_root_menu(shift_x: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var base_x := 112.0 + shift_x

	var tree_tex := GameDB.get_icon("tree_emblem")
	var badge_rect := Rect2(base_x, 148, 76, 76)
	GameDB.draw_panel_pod(self, badge_rect, Color(0.09, 0.11, 0.16, 0.94 * alpha), Color(0.88, 0.72, 0.35, 0.88 * alpha), 18, 16, 0.38 * alpha, 2)
	if tree_tex != null:
		draw_texture_rect(tree_tex, Rect2(base_x + 12, 160, 52, 52), false, Color(1, 1, 1, alpha))

	draw_string(GameDB.font_bold, Vector2(base_x + 96, 208), "白屋", HORIZONTAL_ALIGNMENT_LEFT, 480, 64, Color(0.98, 0.99, 1.0, alpha))
	draw_string(GameDB.font_bold, Vector2(base_x + 244, 204), "逃离圣心医院", HORIZONTAL_ALIGNMENT_LEFT, 480, 28, Color(0.90, 0.80, 0.56, alpha))

	var ecg := PackedVector2Array()
	var scan := fmod(_anim_t * 210.0, 440.0)
	for ix in range(0, 410, 4):
		var rel := float(ix) - scan
		var p := sin(rel * 0.34) * exp(-absf(rel) * 0.08) * 11.0 if absf(rel) < 26.0 else 0.0
		ecg.append(Vector2(base_x + float(ix), 252.0 + p))
	draw_polyline(ecg, Color(0.58, 0.76, 0.96, 0.56 * alpha), 1.8, true)

	var items := [
		{"id": "enter", "label": "进入病房", "primary": true},
		{"id": "codex", "label": "记忆图鉴", "primary": false},
		{"id": "guide", "label": "生存守则", "primary": false},
		{"id": "quit", "label": "离开医院", "primary": false}
	]

	var by := 316.0
	var bw := 364.0
	var bh := 68.0
	for it in items:
		var bid := String(it["id"])
		var lift := float(_hover_lifts.get(bid, 0.0))
		var is_pri := bool(it["primary"])
		var r := Rect2(base_x + lift * 12.0, by, bw, bh)
		if _stage == "root":
			_root_btn_rects[bid] = r

		var pulse := 0.84 + 0.16 * sin(_anim_t * 3.4)
		var bg := Color(0.16, 0.40, 0.52, 0.96 * alpha) if is_pri else Color(0.09, 0.11, 0.16, (0.86 + 0.10 * lift) * alpha)
		if is_pri and lift > 0.05:
			bg = Color(0.20, 0.48, 0.62, 0.98 * alpha)
		elif not is_pri and lift > 0.05:
			bg = Color(0.14, 0.18, 0.25, 0.95 * alpha)

		var bd := Color(0.95, 0.82, 0.48, pulse * alpha) if is_pri else Color(0.32 + 0.30 * lift, 0.40 + 0.32 * lift, 0.52 + 0.32 * lift, 0.88 * alpha)
		GameDB.draw_panel_pod(self, r, bg, bd, 14, 18 if (is_pri or lift > 0.2) else 8, 0.36 * alpha, 2 if (is_pri or lift > 0.2) else 1)

		var bar_col := Color(0.98, 0.86, 0.52, alpha) if is_pri else Color(0.60, 0.78, 0.98, lift * alpha)
		if bar_col.a > 0.02:
			GameDB.draw_pill(self, Rect2(r.position.x + 12, r.position.y + 16, 5, bh - 32), bar_col, Color(0, 0, 0, 0), 0, 3)

		draw_string(
			GameDB.font_bold,
			Vector2(r.position.x + 34, r.position.y + 44),
			String(it["label"]),
			HORIZONTAL_ALIGNMENT_LEFT,
			bw - 80,
			25 if is_pri else 23,
			Color(1.0, 1.0, 1.0, alpha) if (is_pri or lift > 0.1) else Color(0.91, 0.94, 0.98, alpha)
		)
		draw_string(
			GameDB.font_bold,
			Vector2(r.end.x - 46, r.position.y + 43),
			"▸",
			HORIZONTAL_ALIGNMENT_CENTER,
			28,
			22,
			Color(0.98, 0.88, 0.58, (0.95 if is_pri else (0.35 + 0.65 * lift)) * alpha)
		)
		by += bh + 20.0

func _draw_mode_cards_stage(w: float, _h: float, alpha: float) -> void:
	draw_string(GameDB.font_bold, Vector2(0, 152), "选择游戏模式", HORIZONTAL_ALIGNMENT_CENTER, w, 38, Color(0.97, 0.99, 1.0, alpha))

	var cards := [
		{"id": "solo", "icon": "route", "title": "单人模式", "tag": "十日逃离", "accent": Color("#34D399")},
		{"id": "vs_ai", "icon": "psy", "title": "人机对战", "tag": "电脑对手", "accent": Color("#60A5FA")},
		{"id": "pvp", "icon": "trust", "title": "双人同屏", "tag": "轮流行动", "accent": Color("#F59E0B")}
	]

	var cw := 336.0
	var ch := 386.0
	var gap := 42.0
	var tot_w := cw * 3.0 + gap * 2.0
	var sx := (w - tot_w) * 0.5
	var sy := 228.0 + (1.0 - alpha) * 26.0

	for i in range(cards.size()):
		var c: Dictionary = cards[i]
		var mid := String(c["id"])
		var lift := float(_hover_lifts.get(mid, 0.0))
		var accent: Color = c["accent"]
		var rect := Rect2(sx + float(i) * (cw + gap), sy - lift * 16.0, cw, ch)
		if _stage == "mode_select" and not _custom_modal_open:
			_mode_card_rects[mid] = rect

		var bg := Color(0.10, 0.12, 0.17, 0.95 * alpha).lerp(Color(accent.r * 0.20, accent.g * 0.22, accent.b * 0.28, 0.97 * alpha), lift)
		var bd := Color(0.28, 0.34, 0.44, 0.85 * alpha).lerp(Color(accent.r, accent.g, accent.b, alpha), 0.35 + 0.65 * lift)
		GameDB.draw_panel_pod(self, rect, bg, bd, 20, int(14 + lift * 14), 0.42 * alpha, 2 if lift > 0.15 else 1)

		var center_pt := Vector2(rect.get_center().x, rect.position.y + 136.0)
		draw_circle(center_pt, 68.0 + lift * 6.0, Color(accent.r, accent.g, accent.b, (0.12 + 0.14 * lift) * alpha))
		draw_arc(center_pt, 62.0, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, (0.45 + 0.45 * lift) * alpha), 2.2, true)

		var ic := GameDB.get_res_icon(String(c["icon"]))
		if ic != null:
			draw_texture_rect(ic, Rect2(center_pt - Vector2(36, 36), Vector2(72, 72)), false, Color(1, 1, 1, alpha))

		draw_string(GameDB.font_bold, Vector2(rect.position.x, rect.position.y + 258.0), String(c["title"]), HORIZONTAL_ALIGNMENT_CENTER, cw, 32, Color(1.0, 1.0, 1.0, alpha))

		var pill_w := 124.0
		var pill_r := Rect2(rect.get_center().x - pill_w * 0.5, rect.position.y + 286.0, pill_w, 34.0)
		GameDB.draw_pill(self, pill_r, Color(accent.r, accent.g, accent.b, 0.18 * alpha), Color(accent.r, accent.g, accent.b, 0.55 * alpha), 1, 17)
		draw_string(GameDB.font_bold, Vector2(pill_r.position.x, pill_r.position.y + 23.0), String(c["tag"]), HORIZONTAL_ALIGNMENT_CENTER, pill_w, 16, Color(accent.r, accent.g, accent.b, alpha).lightened(0.35))

		draw_string(
			GameDB.font_bold,
			Vector2(rect.position.x, rect.end.y - 26.0),
			"点击进入 ▸",
			HORIZONTAL_ALIGNMENT_CENTER,
			cw,
			18,
			Color(1.0, 1.0, 1.0, (0.42 + 0.58 * lift) * alpha)
		)

	var bottom_y := 676.0
	_back_rect = Rect2(w * 0.5 - 246.0, bottom_y, 184.0, 56.0)
	var bhov := _hover_id == "back"
	GameDB.draw_panel_pod(self, _back_rect, Color(0.16, 0.20, 0.28, 0.95 * alpha) if bhov else Color(0.10, 0.12, 0.17, 0.92 * alpha), Color(0.55, 0.72, 0.92, alpha) if bhov else Color(0.28, 0.34, 0.44, alpha), 14, 10, 0.3 * alpha, 1)
	draw_string(GameDB.font_bold, Vector2(_back_rect.position.x, _back_rect.position.y + 36.0), "◂ 返回", HORIZONTAL_ALIGNMENT_CENTER, _back_rect.size.x, 20, Color(0.94, 0.97, 1.0, alpha))

	var custom_badge := "双角色" if dual_role_mode else ""
	if active_preset == "base_only":
		custom_badge = (custom_badge + " · 日常") if not custom_badge.is_empty() else "日常记忆"
	elif active_preset == "full_148":
		custom_badge = (custom_badge + " · 全部") if not custom_badge.is_empty() else "全部记忆"
	elif active_preset == "custom":
		custom_badge = (custom_badge + " · 自选") if not custom_badge.is_empty() else "自选篇章"

	var clbl := "对局定制" if custom_badge.is_empty() else ("对局定制 · " + custom_badge)
	var custom_w := maxf(248.0, GameDB.font_bold.get_string_size(clbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 20).x + 56.0)
	_custom_btn_rect = Rect2(w * 0.5 - 42.0, bottom_y, custom_w, 56.0)
	var chov := _hover_id == "custom"
	var has_mod := not custom_badge.is_empty()
	GameDB.draw_panel_pod(
		self,
		_custom_btn_rect,
		Color(0.16, 0.40, 0.52, 0.96 * alpha) if (chov or has_mod) else Color(0.10, 0.12, 0.17, 0.92 * alpha),
		Color("#60A5FA") if (chov or has_mod) else Color(0.28, 0.34, 0.44, alpha),
		14,
		10,
		0.3 * alpha,
		1
	)
	draw_string(GameDB.font_bold, Vector2(_custom_btn_rect.position.x, _custom_btn_rect.position.y + 36.0), clbl, HORIZONTAL_ALIGNMENT_CENTER, _custom_btn_rect.size.x, 20, Color(0.98, 1.0, 1.0, alpha))

func _draw_custom_modal(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.04, 0.07, 0.80), true)
	var mw := 860.0
	var mh := 640.0
	_modal_box_rect = Rect2((w - mw) * 0.5, (h - mh) * 0.5, mw, mh)
	var r := _modal_box_rect
	GameDB.draw_panel_pod(self, r, Color("#151922"), Color("#60A5FA"), 18, 24, 0.52, 2)

	draw_string(GameDB.font_bold, Vector2(r.position.x + 34, r.position.y + 50), "对局定制", HORIZONTAL_ALIGNMENT_LEFT, 360, 26, Color("#F8FAFC"))

	_modal_close_rect = Rect2(r.end.x - 124, r.position.y + 18, 94, 42)
	var close_hov := _hover_id == "modal_close"
	GameDB.draw_pill(self, _modal_close_rect, Color("#286684") if close_hov else Color("#232A38"), Color("#93C5FD"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_modal_close_rect.position.x, _modal_close_rect.position.y + 28), "完成", HORIZONTAL_ALIGNMENT_CENTER, 94, 18, Color("#FFFFFF"))

	var y := r.position.y + 82.0
	_dual_toggle_rect = Rect2(r.position.x + 32, y, mw - 64, 62)
	var dhov := _hover_id == "dual"
	GameDB.draw_panel_pod(self, _dual_toggle_rect, Color("#1E2C3A") if dual_role_mode else Color("#1D222E"), Color("#60A5FA") if (dual_role_mode or dhov) else Color("#364153"), 12, 0, 0.0, 1)
	var sw := Rect2(_dual_toggle_rect.position.x + 22, _dual_toggle_rect.position.y + 17, 52, 28)
	GameDB.draw_pill(self, sw, Color("#1F7A5C") if dual_role_mode else Color("#334155"))
	draw_circle(Vector2(sw.position.x + (37.0 if dual_role_mode else 15.0), sw.get_center().y), 10.0, Color("#FFFFFF"))
	draw_string(GameDB.font_bold, Vector2(_dual_toggle_rect.position.x + 92, _dual_toggle_rect.position.y + 39), "双角色同行", HORIZONTAL_ALIGNMENT_LEFT, 280, 20, Color("#6EE7B7") if dual_role_mode else Color("#F1F5F9"))

	y += 82.0
	var presets := [
		{"id": "s1_standard", "label": "圣心本篇"},
		{"id": "base_only", "label": "医院日常"},
		{"id": "full_148", "label": "全部记忆"}
	]
	var pw := (mw - 64.0 - 24.0) / 3.0
	for idx in range(presets.size()):
		var pr: Dictionary = presets[idx]
		var pid := String(pr["id"])
		var prect := Rect2(r.position.x + 32.0 + float(idx) * (pw + 12.0), y, pw, 52.0)
		_preset_rects[pid] = prect
		var psel := active_preset == pid
		var phov := _hover_id == ("pre:" + pid)
		GameDB.draw_panel_pod(self, prect, Color("#286684") if psel else (Color("#252F40") if phov else Color("#1D222E")), Color("#93C5FD") if psel else Color("#364153"), 10, 0, 0.0, 1)
		draw_string(GameDB.font_bold, Vector2(prect.position.x, prect.position.y + 33), String(pr["label"]), HORIZONTAL_ALIGNMENT_CENTER, pw, 19, Color("#FFFFFF") if psel else Color("#CBD5E1"))

	y += 72.0
	var cw := (mw - 64.0 - 16.0) * 0.5
	var ch_h := 66.0
	for ci in range(GameDB.memory_chapters.size()):
		var ch_def: Dictionary = GameDB.memory_chapters[ci]
		var ckey := String(ch_def["key"])
		var on := bool(enabled_chapters.get(ckey, false))
		var rx := r.position.x + 32.0 + float(ci % 2) * (cw + 16.0)
		var ry := y + float(ci / 2) * (ch_h + 12.0)
		var cr := Rect2(rx, ry, cw, ch_h)
		_chap_rects[ckey] = cr
		var ch_hov := _hover_id == ("ch:" + ckey)
		GameDB.draw_panel_pod(self, cr, Color("#1D332B") if on else (Color("#242C3B") if ch_hov else Color("#1B202B")), Color("#34D399") if on else Color("#333D4F"), 10, 0, 0.0, 1)
		var cbox := Rect2(rx + 18, ry + 20, 26, 26)
		GameDB.draw_pill(self, cbox, Color("#1F7A5C") if on else Color("#1E293B"), Color("#6EE7B7") if on else Color("#64748B"), 1, 6)
		if on:
			draw_string(GameDB.font_bold, Vector2(cbox.position.x, cbox.position.y + 20), "✓", HORIZONTAL_ALIGNMENT_CENTER, 26, 17, Color("#FFFFFF"))
		draw_string(GameDB.font_bold, Vector2(rx + 56, ry + 40), String(ch_def["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 72, 18, Color("#FFFFFF") if on else Color("#CBD5E1"))
