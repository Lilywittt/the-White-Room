class_name VfxDirector
extends Control

## 牌桌全局表现导演：管理实体卡牌出牌飞行弧线、桌面落点光环、筹码弧线飞入、圆角飘字、昼夜灯光切换与微震屏

var bg_shader_mat: ShaderMaterial = null
var board_shake_target: Control = null

var _flying_cards: Array[Dictionary] = []
var _flying_chips: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _float_texts: Array[Dictionary] = []
var _banner_text: String = ""
var _banner_sub: String = ""
var _banner_alpha: float = 0.0
var _banner_night: bool = false

var _drag_zone_active: bool = false
var _drag_in_play: bool = false
var _drag_in_shred: bool = false
var _drag_card_title: String = ""
var _drag_cost_hint: String = ""
var _drag_pulse: float = 0.0

var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_amp: float = 0.0
var _base_board_pos: Vector2 = Vector2.ZERO

var night_blend: float = 0.0:
	set(v):
		night_blend = clampf(v, 0.0, 1.0)
		if bg_shader_mat != null:
			bg_shader_mat.set_shader_parameter("night_blend", night_blend)
		if board_shake_target != null:
			board_shake_target.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(0.64, 0.77, 0.90, 1.0), night_blend)
		queue_redraw()

var chaos_pulse: float = 0.0:
	set(v):
		chaos_pulse = clampf(v, 0.0, 1.0)
		if bg_shader_mat != null:
			bg_shader_mat.set_shader_parameter("chaos_pulse", chaos_pulse)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 162

func clear_transient_fx() -> void:
	_flying_cards.clear()
	_flying_chips.clear()
	_ripples.clear()
	_float_texts.clear()
	_drag_zone_active = false
	_banner_text = ""
	_banner_sub = ""
	_banner_alpha = 0.0
	queue_redraw()

func set_drag_drop_zone(active: bool, card_title: String = "", cost_hint: String = "", in_play: bool = false, in_shred: bool = false) -> void:
	_drag_zone_active = active
	_drag_card_title = card_title
	_drag_cost_hint = cost_hint
	_drag_in_play = in_play
	_drag_in_shred = in_shred
	queue_redraw()

func bind_targets(shader_mat: ShaderMaterial, shake_ctrl: Control) -> void:
	bg_shader_mat = shader_mat
	board_shake_target = shake_ctrl
	if board_shake_target != null:
		_base_board_pos = board_shake_target.position

func trigger_shake(amplitude: float = 4.5, duration: float = 0.22) -> void:
	_shake_amp = maxf(_shake_amp, amplitude)
	_shake_duration = maxf(duration, 0.05)
	_shake_time = _shake_duration

func flash_chaos_alarm(intensity: float = 0.85) -> void:
	chaos_pulse = intensity
	var tw := create_tween()
	tw.tween_property(self, "chaos_pulse", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func spawn_ripple(pos: Vector2, color: Color, max_radius: float = 95.0, duration: float = 0.42) -> void:
	_ripples.append({
		"pos": pos,
		"color": color,
		"max_r": max_radius,
		"t": 0.0,
		"dur": duration
	})
	queue_redraw()

func spawn_card_flight(card_def: Dictionary, from_pos: Vector2, to_pos: Vector2, on_arrive: Callable = Callable()) -> void:
	var ctype := String(card_def.get("type", "green"))
	var tags: Array = card_def.get("tags", [])
	var art := GameDB.get_card_art(tags, ctype)
	var col := GameDB.COL_GREEN_CARD
	if ctype == "blue":
		col = Color("#0ea5e9")
	elif ctype == "red":
		col = GameDB.COL_RED_CARD
	_flying_cards.append({
		"name": String(card_def.get("name", "")),
		"type": ctype,
		"color": col,
		"art": art,
		"p0": from_pos,
		"p1": (from_pos + to_pos) * 0.5 + Vector2(0.0, -90.0),
		"p2": to_pos,
		"t": 0.0,
		"dur": 0.24,
		"on_arrive": on_arrive
	})
	queue_redraw()

func spawn_card_play_burst(pos: Vector2, card_type: String) -> void:
	match card_type:
		"blue":
			spawn_ripple(pos, Color("#38bdf8"), 120.0, 0.48)
			spawn_ripple(pos, Color("#0ea5e9"), 74.0, 0.34)
			trigger_shake(3.2, 0.16)
		"red":
			spawn_ripple(pos, Color("#f43f5e"), 168.0, 0.55)
			spawn_ripple(pos, Color("#fb7185"), 106.0, 0.38)
			flash_chaos_alarm(0.75)
			trigger_shake(6.0, 0.28)
		_:
			spawn_ripple(pos, Color("#10b981"), 114.0, 0.44)
			spawn_ripple(pos, Color("#34d399"), 70.0, 0.30)
			trigger_shake(3.0, 0.15)

func spawn_floating_text(pos: Vector2, text: String, color: Color, delay: float = 0.0) -> void:
	_float_texts.append({
		"pos": pos,
		"text": text,
		"color": color,
		"t": -delay,
		"dur": 0.96
	})
	queue_redraw()

func spawn_chip_flight(
	res_key: String,
	delta: int,
	from_pos: Vector2,
	to_pos: Vector2,
	base_delay: float = 0.0,
	on_arrive: Callable = Callable()
) -> void:
	if delta == 0:
		return
	var tex := GameDB.get_res_icon(res_key)
	var col := GameDB.res_color(res_key)
	var count := mini(absi(delta), 5)
	var sign_txt := ("+%d %s" % [delta, GameDB.res_label(res_key)]) if delta > 0 else ("%d %s" % [delta, GameDB.res_label(res_key)])

	for i in range(count):
		var spread := Vector2(randf_range(-24.0, 24.0), randf_range(-18.0, 18.0))
		var mid := (from_pos + to_pos) * 0.5 + Vector2(randf_range(-52.0, 52.0), -72.0 - i * 12.0)
		_flying_chips.append({
			"tex": tex,
			"color": col,
			"p0": from_pos + spread * 0.35,
			"p1": mid,
			"p2": to_pos,
			"t": -(base_delay + i * 0.055),
			"dur": 0.45,
			"step": i,
			"is_last": i == count - 1,
			"label_text": sign_txt,
			"on_arrive": on_arrive if i == count - 1 else Callable()
		})
	queue_redraw()

func show_phase_banner(title: String, subtitle: String = "", is_night: bool = false, hold: float = 0.95) -> void:
	_banner_text = title
	_banner_sub = subtitle
	_banner_night = is_night
	var tw := create_tween()
	tw.tween_property(self, "_banner_alpha", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, "_banner_alpha", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

func play_night_transition(_from_day: int, to_day: int, summary_line: String, on_midpoint: Callable, on_finished: Callable) -> void:
	Sfx.play_lights_out()
	show_phase_banner("22:00 · 圣心医院熄灯入夜", summary_line, true, 1.05)
	var tw := create_tween()
	tw.tween_property(self, "night_blend", 0.94, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if on_midpoint.is_valid():
			on_midpoint.call()
	)
	tw.tween_interval(0.72)
	tw.tween_callback(func():
		Sfx.play_morning_chime()
		show_phase_banner("第 %d 天 · 晨间查房配给" % to_day, "话事人轨道推进 1 格 · 发放晨间候选牌", false, 0.85)
	)
	tw.tween_property(self, "night_blend", 0.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if on_finished.is_valid():
			on_finished.call()
	)

func _process(delta: float) -> void:
	var dirty := false

	if _drag_zone_active:
		_drag_pulse += delta * 5.0
		dirty = true

	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if board_shake_target != null:
			if _shake_time <= 0.001:
				board_shake_target.position = _base_board_pos
				_shake_amp = 0.0
			else:
				var ratio := _shake_time / _shake_duration
				var cur := _shake_amp * ratio * ratio
				board_shake_target.position = _base_board_pos + Vector2(
					sin(Time.get_ticks_msec() * 0.065) * cur,
					cos(Time.get_ticks_msec() * 0.082) * cur
				)

	for i in range(_flying_cards.size() - 1, -1, -1):
		var fc: Dictionary = _flying_cards[i]
		fc["t"] = float(fc["t"]) + delta
		dirty = true
		if float(fc["t"]) >= float(fc["dur"]):
			var dest_c: Vector2 = fc["p2"]
			spawn_card_play_burst(dest_c, String(fc["type"]))
			var cb_c: Callable = fc["on_arrive"]
			if cb_c.is_valid():
				cb_c.call()
			_flying_cards.remove_at(i)

	for i in range(_flying_chips.size() - 1, -1, -1):
		var c: Dictionary = _flying_chips[i]
		c["t"] = float(c["t"]) + delta
		dirty = true
		if float(c["t"]) >= float(c["dur"]):
			var dest: Vector2 = c["p2"]
			Sfx.play_chip_clink(int(c["step"]))
			spawn_ripple(dest, c["color"], 34.0, 0.24)
			if bool(c["is_last"]):
				spawn_floating_text(dest + Vector2(0, -14), String(c["label_text"]), c["color"])
				var cb: Callable = c["on_arrive"]
				if cb.is_valid():
					cb.call()
			_flying_chips.remove_at(i)

	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r["t"] = float(r["t"]) + delta
		dirty = true
		if float(r["t"]) >= float(r["dur"]):
			_ripples.remove_at(i)

	for i in range(_float_texts.size() - 1, -1, -1):
		var ft: Dictionary = _float_texts[i]
		ft["t"] = float(ft["t"]) + delta
		dirty = true
		if float(ft["t"]) >= float(ft["dur"]):
			_float_texts.remove_at(i)

	if _banner_alpha > 0.005:
		dirty = true

	if dirty:
		queue_redraw()

func _draw() -> void:
	# 0. 拖牌上桌实时发光落点引导环
	if _drag_zone_active:
		var pulse := 0.5 + 0.5 * sin(_drag_pulse)
		var zone := Rect2(576, 520, 768, 76)
		var z_col := Color("#f59e0b") if _drag_in_shred else (Color("#10b981") if _drag_in_play else Color("#22b8cf"))
		var bg_a := 0.20 if (_drag_in_play or _drag_in_shred) else 0.10
		GameDB.draw_pill(self, zone, Color(z_col.r, z_col.g, z_col.b, bg_a + 0.05 * pulse), Color(z_col.r, z_col.g, z_col.b, 0.85), 2, 22)
		var msg := "松手平复思绪 · 弃置《%s》恢复 1 体力" % _drag_card_title if _drag_in_shred else (
			("松手使用《%s》 · %s" % [_drag_card_title, _drag_cost_hint]) if _drag_in_play else ("向上拖入桌面即可使用《%s》（%s）" % [_drag_card_title, _drag_cost_hint])
		)
		draw_string(GameDB.font_bold, Vector2(zone.position.x, zone.position.y + 44), msg, HORIZONTAL_ALIGNMENT_CENTER, zone.size.x, 15, Color("#ffffff") if (_drag_in_play or _drag_in_shred) else Color("#0f172a"))

	# 1. 波纹扩散
	for r in _ripples:
		var u := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var rad := lerpf(10.0, float(r["max_r"]), 1.0 - pow(1.0 - u, 3.0))
		var col: Color = r["color"]
		col.a = (1.0 - u) * 0.72
		draw_arc(r["pos"], rad, 0.0, TAU, 48, col, lerpf(3.6, 1.0, u), true)

	# 2. 实体出牌飞行残影与缩略牌面
	for fc in _flying_cards:
		var u_c := clampf(float(fc["t"]) / float(fc["dur"]), 0.0, 1.0)
		var ease_c := 1.0 - pow(1.0 - u_c, 2.5)
		var p0_c: Vector2 = fc["p0"]
		var p1_c: Vector2 = fc["p1"]
		var p2_c: Vector2 = fc["p2"]
		var pos_c := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, ease_c)
		var sc_c := lerpf(0.92, 0.58, u_c)
		var cw := 136.0 * sc_c
		var ch := 192.0 * sc_c
		var crect := Rect2(pos_c - Vector2(cw * 0.5, ch * 0.5), Vector2(cw, ch))
		var c_col: Color = fc["color"]
		GameDB.draw_panel_pod(self, crect, Color("#f8fafc"), c_col, 10, 14, 0.35, 2)
		GameDB.draw_pill(self, Rect2(crect.position + Vector2(3, 3), Vector2(cw - 6, 22 * sc_c)), c_col, Color(0, 0, 0, 0), 0, 6)
		var art_tex: Texture2D = fc["art"]
		if art_tex != null:
			draw_texture_rect(art_tex, Rect2(crect.position + Vector2(6, 28 * sc_c), Vector2(cw - 12, 72 * sc_c)), false)

	# 3. 飞行筹码与尾迹
	for c in _flying_chips:
		var t_val := float(c["t"])
		if t_val < 0.0:
			continue
		var u := clampf(t_val / float(c["dur"]), 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.4)
		var p0: Vector2 = c["p0"]
		var p1: Vector2 = c["p1"]
		var p2: Vector2 = c["p2"]
		var pos := p0.bezier_interpolate(p0, p1, p2, ease_u)
		var prev_u := maxf(0.0, ease_u - 0.10)
		var prev_pos := p0.bezier_interpolate(p0, p1, p2, prev_u)
		var trail_col: Color = c["color"]
		trail_col.a = 0.48 * (1.0 - u * 0.5)
		draw_line(prev_pos, pos, trail_col, 4.5, true)

		var glow_col: Color = c["color"]
		glow_col.a = 0.28
		draw_circle(pos, 17.0, glow_col)

		var tex: Texture2D = c["tex"]
		var sz := lerpf(26.0, 30.0, sin(u * PI))
		if tex != null:
			draw_texture_rect(tex, Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)
		else:
			draw_circle(pos, sz * 0.42, c["color"])

	# 4. 圆角胶囊飘字提示
	for ft in _float_texts:
		var t_val := float(ft["t"])
		if t_val < 0.0:
			continue
		var u := clampf(t_val / float(ft["dur"]), 0.0, 1.0)
		var y_off := -38.0 * (1.0 - pow(1.0 - u, 2.2))
		var alpha := 1.0 if u < 0.64 else (1.0 - (u - 0.64) / 0.36)
		var p: Vector2 = ft["pos"] + Vector2(0.0, y_off)
		var txt := String(ft["text"])
		var f := GameDB.font_bold
		var fsize := 14
		var tsize := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pill := Rect2(p.x - tsize.x * 0.5 - 12.0, p.y - tsize.y - 2.0, tsize.x + 24.0, tsize.y + 8.0)
		var border_c: Color = ft["color"]
		border_c.a = 0.90 * alpha
		GameDB.draw_pill(self, pill, Color(0.05, 0.10, 0.14, 0.90 * alpha), border_c, 1, 12)
		draw_string(f, Vector2(pill.position.x, p.y + 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, fsize, Color(1, 1, 1, alpha))

	# 5. 圆角昼夜切换横幅
	if _banner_alpha > 0.01 and not _banner_text.is_empty():
		var vp := size
		var bw := 560.0
		var bh := 80.0 if not _banner_sub.is_empty() else 54.0
		var bx := (vp.x - bw) * 0.5
		var by := 88.0
		var rect := Rect2(bx, by, bw, bh)
		var bg := Color(0.04, 0.09, 0.14, 0.94 * _banner_alpha) if _banner_night else Color(0.07, 0.15, 0.21, 0.92 * _banner_alpha)
		var accent := Color("#38bdf8") if _banner_night else Color("#2dd4bf")
		accent.a = _banner_alpha
		GameDB.draw_panel_pod(self, rect, bg, Color(accent.r, accent.g, accent.b, 0.72 * _banner_alpha), 14, 18, 0.36 * _banner_alpha, 1)
		GameDB.draw_pill(self, Rect2(bx + 8, by + 10, 5.0, bh - 20.0), accent, Color(0, 0, 0, 0), 0, 3)
		draw_string(GameDB.font_bold, Vector2(bx + 26.0, by + 32.0), _banner_text, HORIZONTAL_ALIGNMENT_LEFT, bw - 42.0, 20, Color(0.96, 0.98, 1.0, _banner_alpha))
		if not _banner_sub.is_empty():
			draw_string(GameDB.font_sans, Vector2(bx + 26.0, by + 58.0), _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, bw - 42.0, 14, Color(0.74, 0.85, 0.92, _banner_alpha))
