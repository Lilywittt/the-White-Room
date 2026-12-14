class_name TopTracksBar
extends Control

## 顶部纯石墨越狱进度与精简功能栏（1920 × 68）
## 1. 大字号天数舱 + 因果力总览胶囊
## 2. 加宽版三根越狱总进度槽（路线 / 权限 / 混乱，槽体单击寻源，+1 ▸ 优先快捷推进）
## 3. 右侧 4 枚按钮（↶ 撤回 · 记录 · 图鉴 · 菜单▾）与三态撤回微签反馈

signal quick_scout_route_pressed()
signal quick_advance_chaos_pressed()
signal open_milestones_pressed()
signal open_played_pile_pressed()
signal open_guide_pressed()
signal undo_pressed()
signal toggle_mute_pressed()
signal toggle_fullscreen_pressed()
signal open_archive_pressed()
signal open_codex_pressed()
signal reset_context_tips_pressed()
signal back_to_box_pressed()
signal filter_target_clicked(target_key: String)
signal jump_section_requested(section_key: String)

var day: int = 1
var max_days: int = 10
var mode: String = "solo"
var phase_label: String = "日间"
var action_step_text: String = ""
var actions_remaining_dots: int = 2
var route_val: int = 0
var route_max: int = 12
var auth_val: int = 0
var auth_max: int = 8
var chaos_val: int = 0
var chaos_max: int = 14

var can_scout_clue: bool = false
var can_chaos_hazard: bool = false
var claimable_milestone_count: int = 0
var hand_total_count: int = 0
var played_total_count: int = 0
var active_section: String = "board"
var can_undo_flag: bool = false
var is_fullscreen_flag: bool = true
var is_tutorial_v247: bool = false
var scores_snapshot: Array = []

var _active_filter_target: String = ""
var _undo_depth: int = 0
var _undo_last_label: String = ""
var _undo_block_reason: String = ""
var _undo_grace_ratio: float = 0.0
var _undo_feedback_timer: float = 0.0

var _display_route: float = 0.0
var _display_auth: float = 0.0
var _display_chaos: float = 0.0
var _track_rects: Dictionary = {}
var _btn_rects: Dictionary = {}
var _menu_item_rects: Dictionary = {}
var _score_rect: Rect2 = Rect2()
var _menu_pop_rect: Rect2 = Rect2()
var _menu_open: bool = false
var _hover_btn: String = ""
var _hover_track: String = ""
var _hover_menu_item: String = ""
var _hover_score: bool = false
var _score_pulse: float = 0.0
var _pulse_t: float = 0.0
var _pop_overlay: Control = null
var _pulse_redraw_accum: float = 0.0
var _cached_bar_sb: StyleBoxFlat = null
var _zone_alphas: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(1920, 68)

	_pop_overlay = Control.new()
	_pop_overlay.name = "TopBarPopover"
	_pop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_overlay.z_index = 245
	_pop_overlay.draw.connect(_draw_popovers)
	add_child(_pop_overlay)


func sync_bar(data: Dictionary) -> void:
	day = int(data.get("day", day))
	max_days = int(data.get("max_days", max_days))
	mode = String(data.get("mode", mode))
	phase_label = String(data.get("phase_label", phase_label))
	action_step_text = String(data.get("action_step_text", action_step_text))
	actions_remaining_dots = int(data.get("actions_remaining_dots", actions_remaining_dots))
	route_val = int(data.get("route", route_val))
	route_max = int(data.get("route_max", route_max))
	auth_val = int(data.get("authority", auth_val))
	auth_max = int(data.get("authority_max", auth_max))
	chaos_val = int(data.get("chaos", chaos_val))
	chaos_max = int(data.get("chaos_max", chaos_max))
	can_scout_clue = bool(data.get("can_scout_clue", can_scout_clue))
	can_chaos_hazard = bool(data.get("can_chaos_hazard", can_chaos_hazard))
	claimable_milestone_count = int(data.get("claimable_milestones", claimable_milestone_count))
	hand_total_count = int(data.get("hand_count", hand_total_count))
	played_total_count = int(data.get("played_count", played_total_count))
	if data.has("active_section"):
		active_section = String(data["active_section"])
	if data.has("can_undo"):
		can_undo_flag = bool(data["can_undo"])
		if can_undo_flag and _undo_depth <= 0:
			_undo_depth = 1
		elif not can_undo_flag:
			_undo_depth = 0
			_undo_grace_ratio = 0.0
	if data.has("undo_depth"):
		_undo_depth = maxi(0, int(data["undo_depth"]))
	if data.has("undo_last_label"):
		_undo_last_label = String(data["undo_last_label"])
	if data.has("undo_block_reason"):
		_undo_block_reason = String(data["undo_block_reason"])
	if data.has("undo_grace_ratio"):
		_undo_grace_ratio = clampf(float(data["undo_grace_ratio"]), 0.0, 1.0)
	if data.has("active_filter_target"):
		_active_filter_target = String(data["active_filter_target"])
	if data.has("is_tutorial_v247"):
		is_tutorial_v247 = bool(data["is_tutorial_v247"])
	is_fullscreen_flag = bool(data.get("is_fullscreen", DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN))
	if data.has("scores"):
		scores_snapshot = data["scores"]
	queue_redraw()
	if _pop_overlay != null:
		_pop_overlay.queue_redraw()


func set_active_filter_target(target_key: String) -> void:
	if _active_filter_target == target_key:
		return
	_active_filter_target = target_key
	queue_redraw()


func get_active_filter_target() -> String:
	return _active_filter_target


func set_undo_state(can_undo: bool, depth: int = 1, last_label: String = "", block_reason: String = "", grace_ratio: float = 0.0) -> void:
	can_undo_flag = can_undo
	_undo_depth = maxi(1, depth) if can_undo else 0
	_undo_last_label = last_label
	_undo_block_reason = block_reason
	_undo_grace_ratio = clampf(grace_ratio, 0.0, 1.0) if can_undo else 0.0
	if can_undo:
		_undo_feedback_timer = 0.0
	queue_redraw()
	if _pop_overlay != null:
		_pop_overlay.queue_redraw()


func set_active_section(section_key: String) -> void:
	if active_section == section_key:
		return
	active_section = section_key
	queue_redraw()


func set_zone_reveal_alphas(alphas: Dictionary) -> void:
	var changed := false
	if _zone_alphas.size() != alphas.size():
		changed = true
	else:
		for k in alphas.keys():
			if absf(float(_zone_alphas.get(k, 1.0)) - float(alphas[k])) > 0.004:
				changed = true
				break
	if not changed:
		return
	_zone_alphas = alphas.duplicate()
	queue_redraw()
	if _pop_overlay != null:
		_pop_overlay.queue_redraw()


func _get_zone_alpha(zone_key: String) -> float:
	return clampf(float(_zone_alphas.get(zone_key, 1.0)), 0.0, 1.0)


static func _mod_alpha(col: Color, mult: float) -> Color:
	return Color(col.r, col.g, col.b, col.a * mult)


func get_track_global_pos(track_key: String) -> Vector2:
	return get_track_box_global_rect(track_key).get_center()

func get_track_box_global_rect(track_key: String) -> Rect2:
	if _track_rects.has(track_key):
		var r: Rect2 = _track_rects[track_key]
		return Rect2(global_position + r.position, r.size)
	match track_key:
		"route": return Rect2(global_position + Vector2(376.0, 9.0), Vector2(304.0, 50.0))
		"authority": return Rect2(global_position + Vector2(690.0, 9.0), Vector2(304.0, 50.0))
		"chaos": return Rect2(global_position + Vector2(1004.0, 9.0), Vector2(304.0, 50.0))
	return Rect2(global_position + Vector2(376.0, 9.0), Vector2(932.0, 50.0))

func get_day_pod_global_rect() -> Rect2:
	return Rect2(global_position + Vector2(14.0, 9.0), Vector2(198.0, 50.0))

func get_score_global_rect() -> Rect2:
	if _score_rect.size.x > 1.0:
		return Rect2(global_position + _score_rect.position, _score_rect.size)
	return Rect2(global_position + Vector2(220.0, 9.0), Vector2(144.0, 50.0))

func get_right_utility_global_rect() -> Rect2:
	return Rect2(global_position + Vector2(1312.0, 6.0), Vector2(598.0, 56.0))

func get_undo_button_global_rect() -> Rect2:
	if _btn_rects.has("undo"):
		var r: Rect2 = _btn_rects["undo"]
		return Rect2(global_position + r.position, r.size)
	return Rect2(global_position + Vector2(size.x - 332.0, 11.0), Vector2(86.0, 46.0))

func get_menu_button_global_rect() -> Rect2:
	if _btn_rects.has("menu"):
		var r: Rect2 = _btn_rects["menu"]
		return Rect2(global_position + r.position, r.size)
	return Rect2(global_position + Vector2(size.x - 92.0, 11.0), Vector2(78.0, 46.0))


func get_score_global_pos() -> Vector2:
	if _score_rect.size.x > 1.0:
		return global_position + _score_rect.get_center()
	return global_position + Vector2(292.0, 34.0)


func pulse_score_capsule() -> void:
	_score_pulse = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_pulse_t += delta
	var prev_r := _display_route
	var prev_a := _display_auth
	var prev_c := _display_chaos
	_display_route = lerpf(_display_route, float(route_val), minf(1.0, delta * 9.5))
	_display_auth = lerpf(_display_auth, float(auth_val), minf(1.0, delta * 9.5))
	_display_chaos = lerpf(_display_chaos, float(chaos_val), minf(1.0, delta * 9.5))

	var pop_dirty := false
	if _undo_feedback_timer > 0.0:
		_undo_feedback_timer = maxf(0.0, _undo_feedback_timer - delta)
		pop_dirty = true
	var score_pulsing := false
	if _score_pulse > 0.0:
		_score_pulse = maxf(0.0, _score_pulse - delta * 2.8)
		score_pulsing = true

	var anim_moving := (
		absf(_display_route - prev_r) > 0.004
		or absf(_display_auth - prev_a) > 0.004
		or absf(_display_chaos - prev_c) > 0.004
		or _undo_grace_ratio > 0.0
		or score_pulsing
	)
	var pulse_active := (
		can_scout_clue
		or can_chaos_hazard
		or claimable_milestone_count > 0
		or _active_filter_target != ""
	)
	if anim_moving:
		_pulse_redraw_accum = 0.0
		queue_redraw()
	elif pulse_active:
		_pulse_redraw_accum += delta
		if _pulse_redraw_accum >= 0.042:
			_pulse_redraw_accum = fmod(_pulse_redraw_accum, 0.042)
			queue_redraw()
	if pop_dirty and _pop_overlay != null:
		_pop_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if event is InputEventMouseMotion:
		var lpos := get_global_transform().affine_inverse() * (event as InputEventMouseMotion).position
		var found_m := ""
		for mk in _menu_item_rects.keys():
			if (_menu_item_rects[mk] as Rect2).has_point(lpos):
				found_m = String(mk)
				break
		if found_m != _hover_menu_item:
			_hover_menu_item = found_m
			if _pop_overlay != null:
				_pop_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var lpos2 := get_global_transform().affine_inverse() * (event as InputEventMouseButton).position
		for mk in _menu_item_rects.keys():
			if (_menu_item_rects[mk] as Rect2).has_point(lpos2):
				Sfx.play_button()
				var chosen := String(mk)
				_menu_open = false
				_hover_menu_item = ""
				queue_redraw()
				if _pop_overlay != null:
					_pop_overlay.queue_redraw()
				get_viewport().set_input_as_handled()
				match chosen:
					"archive": open_archive_pressed.emit()
					"guide": open_guide_pressed.emit()
					"mute": toggle_mute_pressed.emit()
					"win_mode": toggle_fullscreen_pressed.emit()
					"reset_tips": reset_context_tips_pressed.emit()
					"box": back_to_box_pressed.emit()
				return
		if not _btn_rects.get("menu", Rect2()).has_point(lpos2):
			_menu_open = false
			_hover_menu_item = ""
			queue_redraw()
			if _pop_overlay != null:
				_pop_overlay.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var found := ""
		for k in _btn_rects.keys():
			if (_btn_rects[k] as Rect2).has_point(mpos):
				found = String(k)
				break
		var found_tr := ""
		if found.is_empty():
			for tk in _track_rects.keys():
				if (_track_rects[tk] as Rect2).has_point(mpos):
					found_tr = String(tk)
					break
		var on_sc := _score_rect.has_point(mpos)
		var want_hand := (not found.is_empty()) or (not found_tr.is_empty()) or on_sc
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if want_hand else Control.CURSOR_ARROW
		if found != _hover_btn or found_tr != _hover_track or on_sc != _hover_score:
			_hover_btn = found
			_hover_track = found_tr
			_hover_score = on_sc
			queue_redraw()
			if _pop_overlay != null:
				_pop_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _score_rect.has_point(mpos):
			Sfx.play_button()
			open_milestones_pressed.emit()
			accept_event()
			return
		for k in _btn_rects.keys():
			if (_btn_rects[k] as Rect2).has_point(mpos):
				var key := String(k)
				if key == "undo" and not can_undo_flag:
					Sfx.play_error()
					_undo_feedback_timer = 1.5
					queue_redraw()
					if _pop_overlay != null:
						_pop_overlay.queue_redraw()
					accept_event()
					return
				Sfx.play_button()
				_undo_feedback_timer = 0.0
				match key:
					"scout": quick_scout_route_pressed.emit()
					"chaos": quick_advance_chaos_pressed.emit()
					"jump_board": jump_section_requested.emit("board")
					"jump_hand": jump_section_requested.emit("hand")
					"jump_tableau": jump_section_requested.emit("tableau")
					"undo": undo_pressed.emit()
					"played": open_played_pile_pressed.emit()
					"codex": open_codex_pressed.emit()
					"menu":
						_menu_open = not _menu_open
						queue_redraw()
						if _pop_overlay != null:
							_pop_overlay.queue_redraw()
				accept_event()
				return
		for tk in _track_rects.keys():
			if (_track_rects[tk] as Rect2).has_point(mpos):
				Sfx.play_chip_clink(1)
				filter_target_clicked.emit(String(tk))
				accept_event()
				return


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_btn = ""
		_hover_track = ""
		_hover_score = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()
		if _pop_overlay != null:
			_pop_overlay.queue_redraw()


func _track_filter_highlight_color(track_key: String) -> Color:
	match track_key:
		"route": return Color("#34D399")
		"authority": return Color("#60A5FA")
		"chaos": return Color("#FB7185")
	return GameDB.target_color(track_key)


func _draw_undo_button(brect: Rect2, alpha_mult: float = 1.0) -> void:
	if alpha_mult <= 0.004:
		return
	var hov := _hover_btn == "undo" and alpha_mult >= 0.98
	var rad := 11
	if not can_undo_flag:
		var dis_bg := Color("#1C222D") if hov else Color("#161A22")
		GameDB.draw_pill(self, brect, _mod_alpha(dis_bg, alpha_mult), _mod_alpha(Color("#283142"), alpha_mult), 1, rad)
		draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 30.0), "↶ 撤回", HORIZONTAL_ALIGNMENT_CENTER, brect.size.x, 14, _mod_alpha(Color("#5B6B82"), alpha_mult))
		return

	var depth_show := maxi(1, _undo_depth)
	var label_txt := "↶ 撤回 · %d" % depth_show
	var is_grace := _undo_grace_ratio > 0.0
	var bg := Color("#2C2216")
	var bd := Color("#F59E0B")
	if is_grace:
		bg = Color("#92400E") if hov else Color("#78350F")
		bd = Color("#FBBF24")
	elif hov:
		bg = Color("#B45309")

	var sb_fill := GameDB.get_cached_rrect_box(_mod_alpha(bg, alpha_mult), Color(0, 0, 0, 0), 0, rad)
	draw_style_box(sb_fill, brect)

	if is_grace:
		var ratio := clampf(_undo_grace_ratio, 0.0, 1.0)
		var prog_max_w := brect.size.x - 16.0
		var prog_w := prog_max_w * ratio
		if prog_w > 0.5:
			var prog_r := Rect2(brect.position.x + 8.0, brect.end.y - 5.0, prog_w, 3.0)
			GameDB.draw_pill(self, prog_r, _mod_alpha(Color("#FDE047"), alpha_mult), Color(0, 0, 0, 0), 0, 2)

	var sb_stroke := GameDB.get_cached_rrect_box(Color(0, 0, 0, 0), _mod_alpha(bd, alpha_mult), 2, rad)
	draw_style_box(sb_stroke, brect)

	var text_y := brect.position.y + (28.5 if is_grace else 30.0)
	draw_string(GameDB.font_bold, Vector2(brect.position.x, text_y), label_txt, HORIZONTAL_ALIGNMENT_CENTER, brect.size.x, 14, _mod_alpha(Color("#FEF3C7"), alpha_mult))


func _draw() -> void:
	var w := size.x
	var h := size.y
	_track_rects.clear()
	_btn_rects.clear()

	if _cached_bar_sb == null:
		_cached_bar_sb = StyleBoxFlat.new()
		_cached_bar_sb.bg_color = GameDB.COL_SLATE_DARK
		_cached_bar_sb.border_width_bottom = 1
		_cached_bar_sb.border_color = Color("#323A49")
		_cached_bar_sb.shadow_size = 12
		_cached_bar_sb.shadow_color = Color(0.02, 0.03, 0.05, 0.30)
		_cached_bar_sb.shadow_offset = Vector2(0, 3)
	draw_style_box(_cached_bar_sb, Rect2(0, 0, w, h))

	# 1. 左侧：大字号天数舱 + 行动圆点（x: 14..212）
	var day_a := _get_zone_alpha("day_pod")
	if day_a > 0.004:
		var day_pod := Rect2(14, 9, 198, 50)
		GameDB.draw_pill(self, day_pod, _mod_alpha(GameDB.COL_SLATE_MID, day_a), _mod_alpha(Color("#3B4557"), day_a), 1, 12)
		GameDB.draw_pill(self, Rect2(20, 17, 4, 34), _mod_alpha(Color("#60A5FA"), day_a), Color(0, 0, 0, 0), 0, 2)

		var day_txt := ("第 %d/%d 天" % [day, max_days]) if mode == "solo" else ("第 %d 天" % day)
		if is_tutorial_v247 and day > max_days:
			day_txt = "第 %d 天" % day
		var day_txt_w := 164.0 if mode == "solo" else 132.0
		draw_string(GameDB.font_bold, Vector2(31, 42), day_txt, HORIZONTAL_ALIGNMENT_LEFT, day_txt_w, 19, _mod_alpha(Color("#F8FAFC"), day_a))

		if mode != "solo":
			for di in range(2):
				var dpt := Vector2(day_pod.end.x - 36.0 + float(di) * 19.0, day_pod.get_center().y)
				if di < actions_remaining_dots:
					draw_circle(dpt, 6.0, _mod_alpha(Color("#34D399"), day_a))
					draw_circle(dpt, 9.6, _mod_alpha(Color("#34D399", 0.24), day_a))
				else:
					draw_arc(dpt, 5.5, 0.0, TAU, 20, _mod_alpha(Color("#475569"), day_a), 1.8, true)

	# 2. 因果力大数字胶囊（x: 220..364）
	var sc_a := _get_zone_alpha("score_capsule")
	var score_box := Rect2(220, 9, 144, 50)
	_score_rect = score_box if sc_a >= 0.98 else Rect2()
	if sc_a > 0.004:
		if _score_pulse > 0.01:
			GameDB.draw_pill(self, Rect2(score_box.position - Vector2(4.0, 4.0), score_box.size + Vector2(8.0, 8.0)), _mod_alpha(Color("#F59E0B", 0.30 * _score_pulse), sc_a), _mod_alpha(Color("#FDE047", 0.72 * _score_pulse), sc_a), 2, 15)
		var sc_bg := GameDB.COL_SLATE_MID.lerp(Color("#45270A"), _score_pulse * 0.65) if _score_pulse > 0.01 else (Color("#263042") if _hover_score else GameDB.COL_SLATE_MID)
		var sc_bd := Color("#FDE047") if (_hover_score or _score_pulse > 0.15) else Color("#3B4557")
		GameDB.draw_pill(self, score_box, _mod_alpha(sc_bg, sc_a), _mod_alpha(sc_bd, sc_a), 2 if _score_pulse > 0.15 else 1, 12)

		var karma_ic := GameDB.get_res_icon("karma")
		if karma_ic != null:
			draw_texture_rect(karma_ic, Rect2(score_box.position.x + 10, score_box.position.y + 11, 26, 26), false, Color(1.0, 1.0, 1.0, sc_a))

		var p1_total := 20
		var p1_rank := "C"
		var p2_total := 0
		for sc in scores_snapshot:
			if String(sc.get("player_id", "p1")) == "p1":
				p1_total = int(sc.get("total_vp", 20))
				p1_rank = String(sc.get("rank", "C"))
			else:
				p2_total = int(sc.get("total_vp", 20))

		var score_txt := ("%d · %s" % [p1_total, p1_rank]) if mode == "solo" else ("%d : %d" % [p1_total, p2_total])
		var sc_fs := 20
		while sc_fs > 15 and GameDB.font_num.get_string_size(score_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sc_fs).x > 98.0:
			sc_fs -= 1
		var sc_tw := GameDB.font_num.get_string_size(score_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sc_fs).x
		var sc_left := score_box.position.x + 38.0
		var sc_avail := maxf(sc_tw, score_box.end.x - 6.0 - sc_left)
		var sc_fg := Color("#FDE047") if mode == "solo" else Color("#93C5FD")
		draw_string(GameDB.font_num, Vector2(sc_left + (sc_avail - sc_tw) * 0.5, score_box.position.y + (39.5 if sc_fs <= 17 else 41.5)), score_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sc_fs, _mod_alpha(sc_fg, sc_a))

	# 3. 中央三根越狱总进度槽（路线 / 权限 / 混乱，x: 376..1308，左缘严丝合缝对齐白瓷长桌面）
	var tx := 376.0
	var track_w := 304.0
	var gap := 10.0
	var breath := 0.5 + 0.5 * sin(_pulse_t * 4.6)
	var tracks_cfg := [
		{"key": "route", "name": "路线", "cur": route_val, "disp": _display_route, "max": route_max, "col": Color("#10B981"), "btn": "scout" if can_scout_clue else ""},
		{"key": "authority", "name": "权限", "cur": auth_val, "disp": _display_auth, "max": auth_max, "col": Color("#3B82F6"), "btn": ""},
		{"key": "chaos", "name": "混乱", "cur": chaos_val, "disp": _display_chaos, "max": chaos_max, "col": Color("#E11D48"), "btn": "chaos" if can_chaos_hazard else ""}
	]

	for cfg in tracks_cfg:
		var tkey := String(cfg["key"])
		var box := Rect2(tx, 9, track_w, 50)
		var tr_a := _get_zone_alpha("track_" + tkey)
		if tr_a >= 0.98:
			_track_rects[tkey] = box
		if tr_a > 0.004:
			var maxed := int(cfg["cur"]) >= int(cfg["max"])
			var tcol: Color = cfg["col"]
			var btn_id := String(cfg["btn"])
			var can_push := not btn_id.is_empty()
			var is_filter_sel := (_active_filter_target == tkey)
			var is_tr_hov := (_hover_track == tkey) and tr_a >= 0.98
			var hi_col := _track_filter_highlight_color(tkey)

			if is_filter_sel:
				var glow_a := lerpf(0.16, 0.34, breath)
				GameDB.draw_pill(self, Rect2(box.position - Vector2(6.0, 6.0), box.size + Vector2(12.0, 12.0)), _mod_alpha(Color(hi_col.r, hi_col.g, hi_col.b, glow_a), tr_a), Color(0, 0, 0, 0), 0, 18)

			var pill_bg := Color("#242C3B") if is_filter_sel else (Color("#222836") if is_tr_hov else GameDB.COL_SLATE_MID)
			var pill_bd := hi_col if is_filter_sel else (tcol if (maxed or can_push) else (hi_col.lerp(Color("#475569"), 0.45) if is_tr_hov else Color("#353E4F")))
			var pill_bw := 2 if (is_filter_sel or maxed or can_push) else 1
			GameDB.draw_pill(self, box, _mod_alpha(pill_bg, tr_a), _mod_alpha(pill_bd, tr_a), pill_bw, 12)

			var ic := GameDB.get_res_icon(tkey)
			if ic != null:
				draw_texture_rect(ic, Rect2(box.position.x + 10, box.position.y + 6, 23, 23), false, Color(1.0, 1.0, 1.0, tr_a))
			draw_string(GameDB.font_bold, Vector2(box.position.x + 38, box.position.y + 24.5), String(cfg["name"]), HORIZONTAL_ALIGNMENT_LEFT, 68, 17, _mod_alpha(Color("#F8FAFC"), tr_a))

			if can_push:
				var pulse := 0.82 + 0.18 * sin(_pulse_t * 5.2)
				var brect := Rect2(box.position.x + 92, box.position.y + 5, 60, 25)
				if tr_a >= 0.98:
					_btn_rects[btn_id] = brect
				var bc := tcol
				bc.a = (1.0 if _hover_btn == btn_id else pulse * 0.90) * tr_a
				GameDB.draw_pill(self, brect, bc, _mod_alpha(Color(1, 1, 1, 0.45), tr_a), 1, 12)
				draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 18.5), "+1 ▸", HORIZONTAL_ALIGNMENT_CENTER, brect.size.x, 13, _mod_alpha(Color("#FFFFFF"), tr_a))

			var tr_prog_txt := "%d / %d" % [int(cfg["cur"]), int(cfg["max"])]
			var tr_prog_w := GameDB.font_num.get_string_size(tr_prog_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string(
				GameDB.font_num,
				Vector2(box.end.x - 10.0 - tr_prog_w, box.position.y + 25.0),
				tr_prog_txt,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				17,
				_mod_alpha(tcol.lightened(0.32), tr_a)
			)

			var seg_count := maxi(1, int(cfg["max"]))
			var bar_x := box.position.x + 10.0
			var bar_y := box.position.y + 34.5
			var bar_w := box.size.x - 20.0
			var seg_gap := 2.8 if seg_count >= 12 else 3.4
			var seg_w := (bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
			var chaos_marks := [4, 8, 12] if chaos_max >= 12 else ([3, 6, 8] if chaos_max >= 8 else [])
			var auth_marks := [3, 6] if auth_max >= 8 else ([3, 5] if auth_max >= 5 else ([1] if is_tutorial_v247 else []))
			for s in range(seg_count):
				var sx := bar_x + float(s) * (seg_w + seg_gap)
				var srect := Rect2(sx, bar_y, seg_w, 9.5)
				var filled := float(s + 1) <= float(cfg["disp"]) + 0.05
				GameDB.draw_pill(self, srect, _mod_alpha(tcol if filled else Color("#101319"), tr_a), Color(0, 0, 0, 0), 0, 4)
				if tkey == "chaos" and ((s + 1) in chaos_marks) and not filled:
					draw_rect(Rect2(sx + seg_w * 0.5 - 1.5, bar_y - 1.5, 3.0, 12.5), _mod_alpha(Color("#FBBF24"), tr_a), true)
				elif tkey == "authority" and ((s + 1) in auth_marks) and not filled:
					draw_rect(Rect2(sx + seg_w * 0.5 - 1.5, bar_y - 1.5, 3.0, 12.5), _mod_alpha(Color("#60A5FA"), tr_a), true)

		tx += track_w + gap

	# 4. 长桌面三段快速定位胶囊（棋盘 · 手牌 N · 牌面 M，x: 1316..1564）
	var nav_a := _get_zone_alpha("top_nav_bar")
	if nav_a > 0.004:
		var jump_pod := Rect2(1316.0, 11.0, 248.0, 46.0)
		GameDB.draw_pill(self, jump_pod, _mod_alpha(Color("#151A23"), nav_a), _mod_alpha(Color("#2E384B"), nav_a), 1, 11)
		var jump_defs := [
			{"id": "jump_board", "sec": "board", "label": "棋盘", "w": 66.0},
			{"id": "jump_hand", "sec": "hand", "label": "手牌 %d" % hand_total_count, "w": 86.0},
			{"id": "jump_tableau", "sec": "tableau", "label": "牌面 %d" % played_total_count, "w": 86.0}
		]
		var jx := jump_pod.position.x + 3.0
		for jd in jump_defs:
			var jid := String(jd["id"])
			var jw := float(jd["w"])
			var jrect := Rect2(jx, jump_pod.position.y + 3.0, jw, 40.0)
			if nav_a >= 0.98:
				_btn_rects[jid] = jrect
			var j_sel := (active_section == String(jd["sec"]))
			var j_hov := (_hover_btn == jid) and nav_a >= 0.98
			if j_sel or j_hov:
				var j_bg := Color("#235D79") if j_sel else Color("#20293A")
				var j_bd := Color("#7DD3FC") if j_sel else Color("#475569")
				GameDB.draw_pill(self, jrect, _mod_alpha(j_bg, nav_a), _mod_alpha(j_bd, nav_a), 1, 9)
			var j_fg := Color("#FFFFFF") if j_sel else (Color("#E2E8F0") if j_hov else Color("#94A3B8"))
			draw_string(
				GameDB.font_bold,
				Vector2(jrect.position.x, jrect.position.y + 26.0),
				String(jd["label"]),
				HORIZONTAL_ALIGNMENT_CENTER,
				jw,
				13,
				_mod_alpha(j_fg, nav_a)
			)
			jx += jw + 2.0

	# 5. 右侧 4 枚按钮（撤回 86 · 里程碑 82 · 图鉴 68 · 菜单▾ 78，间距 6px，其中菜单▾常驻可见）
	var nav_items := [
		{"id": "undo", "label": "↶ 撤回", "w": 86.0, "hi": false},
		{"id": "played", "label": "里程碑", "w": 82.0, "hi": claimable_milestone_count > 0},
		{"id": "codex", "label": "图鉴", "w": 68.0, "hi": false},
		{"id": "menu", "label": "菜单▾", "w": 78.0, "hi": _menu_open}
	]
	var rx := w - 14.0
	for i in range(nav_items.size() - 1, -1, -1):
		var it: Dictionary = nav_items[i]
		var bw := float(it["w"])
		rx -= bw
		var brect := Rect2(rx, 11, bw, 46)
		var bid := String(it["id"])
		var btn_a := 1.0 if bid == "menu" else nav_a
		if btn_a >= 0.98:
			_btn_rects[bid] = brect
		if btn_a > 0.004:
			if bid == "undo":
				_draw_undo_button(brect, btn_a)
			else:
				var hov := (_hover_btn == bid) and btn_a >= 0.98
				var hi := bool(it.get("hi", false))
				var bg := GameDB.COL_SLATE_MID
				if hov:
					bg = Color("#286684")
				elif hi:
					bg = Color("#1F7358") if bid == "played" else Color("#243B55")
				var bd := Color("#34D399") if (bid == "played" and hi) else (Color("#93C5FD") if (hov or hi) else Color("#3B4557"))
				GameDB.draw_pill(self, brect, _mod_alpha(bg, btn_a), _mod_alpha(bd, btn_a), 1, 11)
				draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 30.0), String(it["label"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 14, _mod_alpha(Color("#F8FAFC"), btn_a))
				if bid == "played" and hi:
					draw_circle(Vector2(brect.end.x - 10.0, brect.position.y + 10.0), 4.5, _mod_alpha(Color("#34D399"), btn_a))
		rx -= 6.0

	if _pop_overlay != null:
		_pop_overlay.queue_redraw()


func _draw_popovers() -> void:
	_menu_item_rects.clear()
	_menu_pop_rect = Rect2()
	if _pop_overlay == null:
		return

	if _hover_score and not scores_snapshot.is_empty():
		_draw_score_breakdown_popover()

	if (_hover_btn == "undo" or _undo_feedback_timer > 0.0) and not _menu_open and _btn_rects.has("undo"):
		_draw_undo_micro_tag(_btn_rects["undo"] as Rect2)

	if _menu_open:
		var m_w := 216.0
		var items := [
			{"id": "archive", "label": "病历档案"},
			{"id": "guide", "label": "规则说明"},
			{"id": "mute", "label": "开启音效" if Sfx.muted else "静音模式"},
			{"id": "win_mode", "label": "切换窗口" if is_fullscreen_flag else "切换全屏"},
			{"id": "reset_tips", "label": "重置新手情境提示"},
			{"id": "box", "label": "返回主菜单"}
		]
		var m_h := 16.0 + float(items.size()) * 42.0
		_menu_pop_rect = Rect2(size.x - m_w - 18.0, size.y + 6.0, m_w, m_h)
		GameDB.draw_panel_pod(_pop_overlay, _menu_pop_rect, Color("#141923", 0.98), Color("#60A5FA"), 14, 20, 0.48, 2)
		var iy := _menu_pop_rect.position.y + 8.0
		for it in items:
			var iid := String(it["id"])
			var ir := Rect2(_menu_pop_rect.position.x + 8.0, iy, m_w - 16.0, 38.0)
			_menu_item_rects[iid] = ir
			var ihov := (_hover_menu_item == iid)
			if ihov:
				GameDB.draw_pill(_pop_overlay, ir, Color("#2563EB", 0.36), Color("#93C5FD"), 1, 9)
			var col_t := Color("#FDA4AF") if iid == "box" else Color("#F8FAFC")
			_pop_overlay.draw_string(GameDB.font_bold, Vector2(ir.position.x + 14.0, ir.position.y + 25.0), String(it["label"]), HORIZONTAL_ALIGNMENT_LEFT, ir.size.x - 24.0, 15, col_t)
			iy += 42.0


func _draw_undo_micro_tag(undo_rect: Rect2) -> void:
	var alpha := 1.0 if _hover_btn == "undo" else clampf(_undo_feedback_timer / 0.35, 0.0, 1.0)
	if alpha <= 0.01:
		return
	var tip_txt := ""
	var bd_col := Color("#475569")
	var fg_col := Color("#CBD5E1")
	if can_undo_flag:
		tip_txt = ("撤回：%s  ·  Ctrl+Z" % _undo_last_label) if not _undo_last_label.is_empty() else "撤回上一步  ·  Ctrl+Z"
		bd_col = Color("#F59E0B")
		fg_col = Color("#FEF3C7")
	else:
		tip_txt = _undo_block_reason if not _undo_block_reason.is_empty() else "本回合尚无行动可撤回"
		bd_col = Color("#475569")
		fg_col = Color("#CBD5E1")

	var tw := GameDB.font_bold.get_string_size(tip_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
	var box_w := maxf(204.0, tw + 28.0)
	var box_h := 34.0
	var bx := clampf(undo_rect.get_center().x - box_w * 0.5, 12.0, size.x - box_w - 12.0)
	var tag_r := Rect2(bx, 74.0, box_w, box_h)

	var bg_c := Color("#161A22", 0.96 * alpha)
	var bd_c := Color(bd_col.r, bd_col.g, bd_col.b, alpha)
	var fg_c := Color(fg_col.r, fg_col.g, fg_col.b, alpha)
	GameDB.draw_panel_pod(_pop_overlay, tag_r, bg_c, bd_c, 9, 10, 0.32 * alpha, 1)
	_pop_overlay.draw_string(GameDB.font_bold, Vector2(tag_r.position.x, tag_r.position.y + 22.0), tip_txt, HORIZONTAL_ALIGNMENT_CENTER, box_w, 13, fg_c)


func _draw_score_breakdown_popover() -> void:
	var th_b := 92
	var th_a := 108
	var th_s := 124
	var raw_th = GameDB.balance.get("soloRankThresholds", [])
	if typeof(raw_th) == TYPE_ARRAY:
		for item in raw_th:
			if typeof(item) == TYPE_DICTIONARY:
				var rk := String(item.get("rank", ""))
				if rk == "S": th_s = int(item.get("minVp", 124))
				elif rk == "A": th_a = int(item.get("minVp", 108))
				elif rk == "B": th_b = int(item.get("minVp", 92))
	var pop := Rect2(_score_rect.position.x, h_bottom() + 8.0, 428.0, 184.0 if mode == "solo" else 214.0)
	GameDB.draw_panel_pod(_pop_overlay, pop, Color("#161A22", 0.98), Color("#60A5FA"), 14, 18, 0.45, 2)
	_pop_overlay.draw_string(GameDB.font_bold, Vector2(pop.position.x + 18, pop.position.y + 32), "因果力构成", HORIZONTAL_ALIGNMENT_LEFT, 320, 18, Color("#93C5FD"))

	var y := pop.position.y + 58.0
	for sc in scores_snapshot:
		var pname := String(sc.get("player_name", "病患"))
		var total_v := int(sc.get("total_vp", 0))
		_pop_overlay.draw_string(GameDB.font_bold, Vector2(pop.position.x + 18, y), "%s  ·  %d 因果力" % [pname, total_v], HORIZONTAL_ALIGNMENT_LEFT, 386, 17, Color("#F8FAFC"))
		var parts := "实验价值 %d · 地图 %d · 里程碑 %d · 奖项 %d · 卡牌 %d" % [
			int(sc.get("exp_vp", 0)),
			int(sc.get("map_vp", 0)),
			int(sc.get("milestone_vp", 0)),
			int(sc.get("award_vp", 0)),
			int(sc.get("card_vp", 0))
		]
		_pop_overlay.draw_string(GameDB.font_sans, Vector2(pop.position.x + 18, y + 25), parts, HORIZONTAL_ALIGNMENT_LEFT, 392, 14, Color("#CBD5E1"))
		y += 56.0

	if mode == "solo":
		var th_str := "评级线：B %d  ·  A %d  ·  S %d" % [th_b, th_a, th_s]
		_pop_overlay.draw_string(GameDB.font_bold, Vector2(pop.position.x + 18, pop.end.y - 18), th_str, HORIZONTAL_ALIGNMENT_LEFT, 360, 15, Color("#FDE047"))


func h_bottom() -> float:
	return size.y
