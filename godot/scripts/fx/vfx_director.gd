class_name VfxDirector
extends Control

## 圣心医院全局叙事转场与桌面特效导演（z_index = 260，覆盖全流程转场）
## 集成：昏迷心电唤醒与沉重眼睑睁开演出、病房气密门开启扫描转场、昼夜灯光切换、实体卡牌弧线飞行、筹码流光与圆角飘字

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

# 圣心医院昏迷苏醒转场参数
var _awakening_active: bool = false
var _awakening_dark: float = 0.0
var _awakening_ecg: float = -1.0
var _awakening_eyelid: float = 0.0 # 1.0 = 双眼紧闭，0.0 = 完全睁开
var _awakening_white_flash: float = 0.0

# 病房气密门滑开与三环扫描转场参数
var _door_active: bool = false
var _door_close_ratio: float = 0.0 # 0.0 = 全开，1.0 = 闭合
var _scan_ring_progress: float = -1.0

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
var _active_transition_tween: Tween = null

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
	z_index = 260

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


func force_abort_all_transitions() -> void:
	if _active_transition_tween != null and _active_transition_tween.is_valid():
		_active_transition_tween.kill()
	_active_transition_tween = null
	_awakening_active = false
	_awakening_dark = 0.0
	_awakening_ecg = -1.0
	_awakening_eyelid = 0.0
	_awakening_white_flash = 0.0
	_door_active = false
	_door_close_ratio = 0.0
	_scan_ring_progress = -1.0
	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_amp = 0.0
	if board_shake_target != null:
		board_shake_target.position = _base_board_pos
	night_blend = 0.0
	chaos_pulse = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clear_transient_fx()

func play_hospital_awakening(on_switch_screen: Callable, on_finished: Callable = Callable()) -> void:
	_awakening_active = true
	_awakening_dark = 0.0
	_awakening_ecg = 0.0
	_awakening_eyelid = 1.0
	_awakening_white_flash = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	Sfx.play_morning_chime()

	var tw := create_tween()
	_active_transition_tween = tw
	# 1. 沉入圣心暗场 + 青绿心电图扫描线划破黑暗
	tw.tween_property(self, "_awakening_dark", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_ecg", 1.15, 0.56).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 2. 暗场峰值无缝切换底层界面并触发苏醒冷白微光
	tw.tween_callback(func():
		_awakening_dark = 0.0
		_awakening_ecg = -1.0
		_awakening_white_flash = 0.65
		if on_switch_screen.is_valid():
			on_switch_screen.call()
	)
	# 3. 模拟沉重眼睑先微睁一丝、轻轻回落、再彻底睁开聚焦
	tw.tween_property(self, "_awakening_eyelid", 0.58, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.28, 0.24)
	tw.tween_property(self, "_awakening_eyelid", 0.74, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_awakening_eyelid", 0.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_white_flash", 0.0, 0.48)
	tw.tween_callback(func():
		_awakening_active = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on_finished.is_valid():
			on_finished.call()
		queue_redraw()
	)

func play_ward_door_transition(day_num: int, on_switch_to_board: Callable, on_finished: Callable = Callable()) -> void:
	_door_active = true
	_door_close_ratio = 0.0
	_scan_ring_progress = -1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	Sfx.play_stamp()

	var tw := create_tween()
	_active_transition_tween = tw
	# 1. 纯白气密隔离门合拢切场
	tw.tween_property(self, "_door_close_ratio", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if on_switch_to_board.is_valid():
			on_switch_to_board.call()
		Sfx.play_morning_chime()
		_scan_ring_progress = 0.0
	)
	tw.tween_interval(0.10)
	# 2. 隔离门向两侧滑开，露出圣心医院三环桌面并扩散青绿脉冲环
	tw.tween_property(self, "_door_close_ratio", 0.0, 0.46).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_scan_ring_progress", 1.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_door_active = false
		_scan_ring_progress = -1.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_phase_banner("第 %d 天 · 日间阶段" % day_num, "", false, 0.90)
		if on_finished.is_valid():
			on_finished.call()
		queue_redraw()
	)

func play_endgame_curtain(escaped: bool, on_reveal: Callable) -> void:
	_awakening_active = true
	_awakening_eyelid = 0.0
	_awakening_ecg = -1.0
	_awakening_dark = 0.0
	_awakening_white_flash = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if escaped:
		Sfx.play_morning_chime()
	else:
		Sfx.play_chaos_alarm()
	var tw := create_tween()
	_active_transition_tween = tw
	if escaped:
		tw.tween_property(self, "_awakening_white_flash", 0.92, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(self, "_awakening_dark", 0.94, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if on_reveal.is_valid():
			on_reveal.call()
	)
	tw.tween_property(self, "_awakening_white_flash", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_awakening_dark", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_awakening_active = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()
	)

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

func spawn_card_flight(card_def: Dictionary, from_pos: Vector2, to_pos: Vector2, on_arrive: Callable = Callable(), delay: float = 0.0) -> void:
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
		"t": -delay,
		"dur": 0.28,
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
		"dur": 0.98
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

func show_phase_banner(title: String, subtitle: String = "", is_night: bool = false, hold: float = 0.90) -> void:
	_banner_text = title
	_banner_sub = subtitle
	_banner_night = is_night
	var tw := create_tween()
	tw.tween_property(self, "_banner_alpha", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(self, "_banner_alpha", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

func play_night_transition(_from_day: int, to_day: int, _summary_line: String, on_midpoint: Callable, on_finished: Callable) -> void:
	Sfx.play_lights_out()
	show_phase_banner("夜间阶段  ·  22:00 熄灯", "", true, 0.95)
	var tw := create_tween()
	_active_transition_tween = tw
	tw.tween_property(self, "night_blend", 0.94, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if on_midpoint.is_valid():
			on_midpoint.call()
	)
	tw.tween_interval(0.70)
	tw.tween_callback(func():
		Sfx.play_morning_chime()
		show_phase_banner("第 %d 天  ·  晨间阶段" % to_day, "", false, 0.80)
	)
	tw.tween_property(self, "night_blend", 0.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if on_finished.is_valid():
			on_finished.call()
	)

func _process(delta: float) -> void:
	var dirty := _awakening_active or _door_active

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
			spawn_ripple(dest, c["color"], 36.0, 0.24)
			if bool(c["is_last"]):
				spawn_floating_text(dest + Vector2(0, -16), String(c["label_text"]), c["color"])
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
	var vp := size

	# 0. 拖牌上桌实时发光落点环（大字号、精炼无废话）
	if _drag_zone_active:
		var pulse := 0.5 + 0.5 * sin(_drag_pulse)
		var zone := Rect2(576, 516, 768, 82)
		var z_col := Color("#f59e0b") if _drag_in_shred else (Color("#10b981") if _drag_in_play else Color("#22b8cf"))
		var bg_a := 0.24 if (_drag_in_play or _drag_in_shred) else 0.12
		GameDB.draw_pill(self, zone, Color(z_col.r, z_col.g, z_col.b, bg_a + 0.06 * pulse), Color(z_col.r, z_col.g, z_col.b, 0.90), 2, 24)
		var disc_gain := int(GameDB.balance.get("standardActions", {}).get("discardCardStaminaGain", GameDB.balance.get("discardCardStaminaGain", 1)))
		var msg := ("松手舍弃  ·  +%d 体力" % disc_gain) if _drag_in_shred else (
			("松手打出《%s》  ·  %s" % [_drag_card_title, _drag_cost_hint]) if _drag_in_play else ("拖至此处打出  ·  %s" % _drag_cost_hint)
		)
		draw_string(GameDB.font_bold, Vector2(zone.position.x, zone.position.y + 49), msg, HORIZONTAL_ALIGNMENT_CENTER, zone.size.x, 20, Color("#ffffff") if (_drag_in_play or _drag_in_shred) else Color("#0f172a"))

	# 1. 波纹扩散
	for r in _ripples:
		var u := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var rad := lerpf(10.0, float(r["max_r"]), 1.0 - pow(1.0 - u, 3.0))
		var col: Color = r["color"]
		col.a = (1.0 - u) * 0.72
		draw_arc(r["pos"], rad, 0.0, TAU, 48, col, lerpf(3.6, 1.0, u), true)

	# 2. 实体出牌飞行残影与缩略牌面
	for fc in _flying_cards:
		var tf := float(fc["t"])
		if tf < 0.0:
			continue
		var u_c := clampf(tf / float(fc["dur"]), 0.0, 1.0)
		var ease_c := 1.0 - pow(1.0 - u_c, 2.5)
		var p0_c: Vector2 = fc["p0"]
		var p1_c: Vector2 = fc["p1"]
		var p2_c: Vector2 = fc["p2"]
		var pos_c := p0_c.bezier_interpolate(p0_c, p1_c, p2_c, ease_c)
		var sc_c := lerpf(0.96, 0.66, u_c)
		var cw := 148.0 * sc_c
		var ch := 208.0 * sc_c
		var crect := Rect2(pos_c - Vector2(cw * 0.5, ch * 0.5), Vector2(cw, ch))
		var c_col: Color = fc["color"]
		GameDB.draw_panel_pod(self, crect, Color("#f8fafc"), c_col, 10, 14, 0.35, 2)
		GameDB.draw_pill(self, Rect2(crect.position + Vector2(3, 3), Vector2(cw - 6, 22 * sc_c)), c_col, Color(0, 0, 0, 0), 0, 6)
		var art_tex: Texture2D = fc["art"]
		if art_tex != null:
			draw_texture_rect(art_tex, Rect2(crect.position + Vector2(6, 28 * sc_c), Vector2(cw - 12, 76 * sc_c)), false)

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
		draw_circle(pos, 18.0, glow_col)

		var tex: Texture2D = c["tex"]
		var sz := lerpf(28.0, 34.0, sin(u * PI))
		if tex != null:
			draw_texture_rect(tex, Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)
		else:
			draw_circle(pos, sz * 0.42, c["color"])

	# 4. 圆角胶囊大字飘字提示
	for ft in _float_texts:
		var t_val := float(ft["t"])
		if t_val < 0.0:
			continue
		var u := clampf(t_val / float(ft["dur"]), 0.0, 1.0)
		var y_off := -42.0 * (1.0 - pow(1.0 - u, 2.2))
		var alpha := 1.0 if u < 0.66 else (1.0 - (u - 0.66) / 0.34)
		var p: Vector2 = ft["pos"] + Vector2(0.0, y_off)
		var txt := String(ft["text"])
		var f := GameDB.font_bold
		var fsize := 17
		var tsize := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pill := Rect2(p.x - tsize.x * 0.5 - 16.0, p.y - tsize.y - 4.0, tsize.x + 32.0, tsize.y + 12.0)
		var border_c: Color = ft["color"]
		border_c.a = 0.92 * alpha
		GameDB.draw_pill(self, pill, Color(0.05, 0.10, 0.14, 0.92 * alpha), border_c, 1, 14)
		draw_string(f, Vector2(pill.position.x, p.y + 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, fsize, Color(1, 1, 1, alpha))

	# 5. 电影级纯净阶段横幅（大字号、零流水账废话）
	if _banner_alpha > 0.01 and not _banner_text.is_empty():
		var bw := 480.0
		var bh := 68.0
		var bx := (vp.x - bw) * 0.5
		var by := 98.0
		var rect := Rect2(bx, by, bw, bh)
		var bg := Color(0.06, 0.08, 0.13, 0.95 * _banner_alpha) if _banner_night else Color(0.09, 0.11, 0.16, 0.94 * _banner_alpha)
		var accent := Color("#60A5FA") if _banner_night else Color("#F59E0B")
		GameDB.draw_panel_pod(self, rect, bg, Color(accent.r, accent.g, accent.b, 0.88 * _banner_alpha), 18, 22, 0.42 * _banner_alpha, 2)
		draw_string(GameDB.font_bold, Vector2(bx, by + 44.0), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 28, Color(0.98, 1.0, 1.0, _banner_alpha))

	# 6. 圣心医院气密门滑开与三环扫描波
	if _door_active:
		if _scan_ring_progress >= 0.0 and _scan_ring_progress <= 1.0:
			var s_rad := lerpf(40.0, 820.0, _scan_ring_progress)
			var s_a := (1.0 - _scan_ring_progress) * 0.65
			draw_arc(Vector2(960.0, 322.0), s_rad, 0.0, TAU, 64, Color(0.38, 0.65, 0.98, s_a), 5.0, true)

		if _door_close_ratio > 0.005:
			var half_w := vp.x * 0.5 * _door_close_ratio
			var left_door := Rect2(0, 0, half_w, vp.y)
			var right_door := Rect2(vp.x - half_w, 0, half_w, vp.y)
			draw_rect(left_door, Color("#EEF2F7"), true)
			draw_rect(right_door, Color("#EEF2F7"), true)
			draw_rect(Rect2(half_w - 6.0, 0, 6.0, vp.y), Color("#3B82B6"), true)
			draw_rect(Rect2(vp.x - half_w, 0, 6.0, vp.y), Color("#3B82B6"), true)
			var tree_ic := GameDB.get_icon("tree_emblem")
			if tree_ic != null and _door_close_ratio > 0.65:
				var ic_a := (_door_close_ratio - 0.65) / 0.35
				draw_texture_rect(tree_ic, Rect2(vp.x * 0.5 - 42.0, vp.y * 0.5 - 42.0, 84.0, 84.0), false, Color(1, 1, 1, ic_a))

	# 7. 昏迷心电唤醒与沉重眼睑睁开全屏叙事特效
	if _awakening_active:
		if _awakening_white_flash > 0.005:
			draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.92, 0.97, 1.0, _awakening_white_flash), true)

		if _awakening_eyelid > 0.005:
			var lid_h := vp.y * 0.54 * _awakening_eyelid
			draw_rect(Rect2(0, 0, vp.x, lid_h), Color("#050b10"), true)
			draw_rect(Rect2(0, vp.y - lid_h, vp.x, lid_h), Color("#050b10"), true)
			# 柔和眼睑边缘暗影过渡
			for gi in range(8):
				var gu := float(gi) / 8.0
				var ga := (1.0 - gu) * 0.55 * _awakening_eyelid
				draw_rect(Rect2(0, lid_h + gu * 44.0, vp.x, 6.5), Color(0.02, 0.05, 0.08, ga), true)
				draw_rect(Rect2(0, vp.y - lid_h - (gu + 1.0) * 5.5, vp.x, 6.5), Color(0.02, 0.05, 0.08, ga), true)

		if _awakening_dark > 0.005:
			draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0.03, 0.07, 0.10, _awakening_dark), true)

		if _awakening_ecg >= 0.0:
			var head_x := vp.x * _awakening_ecg
			var pts := PackedVector2Array()
			var cy := vp.y * 0.5
			for ix in range(0, int(minf(vp.x, head_x)), 6):
				var fx := float(ix)
				var d := fx - (vp.x * 0.48)
				var beat := 0.0
				if absf(d) < 90.0:
					beat = -sin(d * 0.14) * exp(-absf(d) * 0.035) * 86.0
				pts.append(Vector2(fx, cy + beat))
			if pts.size() >= 2:
				draw_polyline(pts, Color(0.22, 0.96, 0.88, 0.92), 3.4, true)
				var tip := pts[pts.size() - 1]
				draw_circle(tip, 8.0, Color(0.75, 1.0, 0.96, 0.95))
				draw_circle(tip, 22.0, Color(0.22, 0.96, 0.88, 0.28))
