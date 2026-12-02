class_name TopTracksBar
extends Control

## 顶部纯石墨越狱进度与全局功能锚点栏 v2.1（1920 × 68）
## 去墨绿纯石墨底色、对齐最新 S/A/B/C 评级分线、新增一键全屏/窗口切换按钮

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
signal back_to_box_pressed()

var day: int = 1
var max_days: int = 10
var mode: String = "solo"
var phase_label: String = "日间"
var action_step_text: String = ""
var actions_remaining_dots: int = 2
var route_val: int = 0
var route_max: int = 12
var auth_val: int = 0
var auth_max: int = 7
var chaos_val: int = 0
var chaos_max: int = 9

var can_scout_clue: bool = false
var can_chaos_hazard: bool = false
var claimable_milestone_count: int = 0
var played_total_count: int = 0
var can_undo_flag: bool = false
var is_fullscreen_flag: bool = true
var scores_snapshot: Array = []

var _display_route: float = 0.0
var _display_auth: float = 0.0
var _display_chaos: float = 0.0
var _track_rects: Dictionary = {}
var _btn_rects: Dictionary = {}
var _score_rect: Rect2 = Rect2()
var _hover_btn: String = ""
var _hover_score: bool = false
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	custom_minimum_size = Vector2(1920, 68)

func sync_bar(data: Dictionary) -> void:
	day = int(data.get("day", 1))
	max_days = int(data.get("max_days", 10))
	mode = String(data.get("mode", "solo"))
	phase_label = String(data.get("phase_label", "日间"))
	action_step_text = String(data.get("action_step_text", ""))
	actions_remaining_dots = int(data.get("actions_remaining_dots", 2))
	route_val = int(data.get("route", 0))
	route_max = int(data.get("route_max", 12))
	auth_val = int(data.get("authority", 0))
	auth_max = int(data.get("authority_max", 7))
	chaos_val = int(data.get("chaos", 0))
	chaos_max = int(data.get("chaos_max", 9))
	can_scout_clue = bool(data.get("can_scout_clue", false))
	can_chaos_hazard = bool(data.get("can_chaos_hazard", false))
	claimable_milestone_count = int(data.get("claimable_milestones", 0))
	played_total_count = int(data.get("played_count", 0))
	can_undo_flag = bool(data.get("can_undo", false))
	is_fullscreen_flag = bool(data.get("is_fullscreen", DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN))
	scores_snapshot = data.get("scores", [])
	queue_redraw()

func get_track_global_pos(track_key: String) -> Vector2:
	if _track_rects.has(track_key):
		var r: Rect2 = _track_rects[track_key]
		return global_position + r.get_center()
	return global_position + Vector2(size.x * 0.5, 34.0)

func _process(delta: float) -> void:
	_pulse_t += delta
	var prev_r := _display_route
	var prev_a := _display_auth
	var prev_c := _display_chaos
	_display_route = lerpf(_display_route, float(route_val), minf(1.0, delta * 9.5))
	_display_auth = lerpf(_display_auth, float(auth_val), minf(1.0, delta * 9.5))
	_display_chaos = lerpf(_display_chaos, float(chaos_val), minf(1.0, delta * 9.5))
	if absf(_display_route - prev_r) > 0.004 or absf(_display_auth - prev_a) > 0.004 or absf(_display_chaos - prev_c) > 0.004 or can_scout_clue or can_chaos_hazard or claimable_milestone_count > 0:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var found := ""
		for k in _btn_rects.keys():
			if _btn_rects[k].has_point(mpos):
				found = String(k)
				break
		var on_sc := _score_rect.has_point(mpos)
		if found != _hover_btn or on_sc != _hover_score:
			_hover_btn = found
			_hover_score = on_sc
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _score_rect.has_point(mpos):
			Sfx.play_button()
			open_milestones_pressed.emit()
			return
		for k in _btn_rects.keys():
			if _btn_rects[k].has_point(mpos):
				var key := String(k)
				if key == "undo" and not can_undo_flag:
					Sfx.play_error()
					return
				Sfx.play_button()
				match key:
					"scout": quick_scout_route_pressed.emit()
					"chaos": quick_advance_chaos_pressed.emit()
					"milestones": open_milestones_pressed.emit()
					"played": open_played_pile_pressed.emit()
					"guide": open_guide_pressed.emit()
					"undo": undo_pressed.emit()
					"mute": toggle_mute_pressed.emit()
					"win_mode": toggle_fullscreen_pressed.emit()
					"archive": open_archive_pressed.emit()
					"codex": open_codex_pressed.emit()
					"box": back_to_box_pressed.emit()
				return

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_btn = ""
		_hover_score = false
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	_track_rects.clear()
	_btn_rects.clear()

	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = GameDB.COL_SLATE_DARK
	bar_sb.border_width_bottom = 1
	bar_sb.border_color = Color("#323A49")
	bar_sb.shadow_size = 12
	bar_sb.shadow_color = Color(0.02, 0.03, 0.05, 0.30)
	bar_sb.shadow_offset = Vector2(0, 3)
	draw_style_box(bar_sb, Rect2(0, 0, w, h))

	# 1. 左侧：大字号天数舱 + 两枚直观行动点亮珠（x: 16..244）
	var day_pod := Rect2(16, 9, 228, 50)
	GameDB.draw_pill(self, day_pod, GameDB.COL_SLATE_MID, Color("#3B4557"), 1, 12)
	GameDB.draw_pill(self, Rect2(22, 17, 4, 34), Color("#60A5FA"), Color(0, 0, 0, 0), 0, 2)

	var day_txt := ("第 %d/%d 天" % [day, max_days]) if mode == "solo" else ("第 %d 天" % day)
	draw_string(GameDB.font_bold, Vector2(34, 41), day_txt, HORIZONTAL_ALIGNMENT_LEFT, 142, 19, Color("#F8FAFC"))

	for di in range(2):
		var dpt := Vector2(day_pod.end.x - 42.0 + float(di) * 21.0, day_pod.get_center().y)
		if di < actions_remaining_dots:
			draw_circle(dpt, 6.2, Color("#34D399"))
			draw_circle(dpt, 10.0, Color("#34D399", 0.24))
		else:
			draw_arc(dpt, 5.8, 0.0, TAU, 20, Color("#475569"), 1.8, true)

	# 2. 因果力大数字评分胶囊（x: 252..392）
	_score_rect = Rect2(252, 9, 140, 50)
	var sc_bg := Color("#263042") if _hover_score else GameDB.COL_SLATE_MID
	var sc_bd := Color("#FBBF24") if _hover_score else Color("#3B4557")
	GameDB.draw_pill(self, _score_rect, sc_bg, sc_bd, 1, 12)

	var karma_ic := GameDB.get_res_icon("karma")
	if karma_ic != null:
		draw_texture_rect(karma_ic, Rect2(_score_rect.position.x + 11, _score_rect.position.y + 12, 26, 26), false)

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
	draw_string(GameDB.font_num, Vector2(_score_rect.position.x + 40, _score_rect.position.y + 42), score_txt, HORIZONTAL_ALIGNMENT_CENTER, 92, 20, Color("#FDE047") if mode == "solo" else Color("#93C5FD"))

	# 3. 中央：三根越狱总进度槽（路线 / 权限 / 混乱，x: 402..1294）
	var tx := 402.0
	var track_w := 288.0
	var gap := 10.0
	var tracks_cfg := [
		{"key": "route", "name": "路线", "cur": route_val, "disp": _display_route, "max": route_max, "col": Color("#10B981"), "btn": "scout" if can_scout_clue else ""},
		{"key": "authority", "name": "权限", "cur": auth_val, "disp": _display_auth, "max": auth_max, "col": Color("#3B82F6"), "btn": ""},
		{"key": "chaos", "name": "混乱", "cur": chaos_val, "disp": _display_chaos, "max": chaos_max, "col": Color("#E11D48"), "btn": "chaos" if can_chaos_hazard else ""}
	]

	for cfg in tracks_cfg:
		var tkey := String(cfg["key"])
		var box := Rect2(tx, 9, track_w, 50)
		_track_rects[tkey] = box
		var maxed := int(cfg["cur"]) >= int(cfg["max"])
		var tcol: Color = cfg["col"]
		var btn_id := String(cfg["btn"])
		var can_push := not btn_id.is_empty()
		GameDB.draw_pill(self, box, GameDB.COL_SLATE_MID, tcol if (maxed or can_push) else Color("#353E4F"), 2 if (maxed or can_push) else 1, 12)

		var ic := GameDB.get_res_icon(tkey)
		if ic != null:
			draw_texture_rect(ic, Rect2(box.position.x + 12, box.position.y + 6, 22, 22), false)
		draw_string(GameDB.font_bold, Vector2(box.position.x + 38, box.position.y + 24), String(cfg["name"]), HORIZONTAL_ALIGNMENT_LEFT, 72, 16, Color("#F8FAFC"))

		if can_push:
			var pulse := 0.82 + 0.18 * sin(_pulse_t * 5.2)
			var brect := Rect2(box.position.x + 92, box.position.y + 5, 58, 24)
			_btn_rects[btn_id] = brect
			var bc := tcol
			bc.a = 1.0 if _hover_btn == btn_id else pulse * 0.90
			GameDB.draw_pill(self, brect, bc, Color(1, 1, 1, 0.45), 1, 12)
			draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 18), "+1 ▸", HORIZONTAL_ALIGNMENT_CENTER, brect.size.x, 14, Color("#FFFFFF"))

		draw_string(
			GameDB.font_num,
			Vector2(box.end.x - 84, box.position.y + 25),
			"%d / %d" % [int(cfg["cur"]), int(cfg["max"])],
			HORIZONTAL_ALIGNMENT_RIGHT,
			72,
			17,
			tcol.lightened(0.32)
		)

		var seg_count := int(cfg["max"])
		var bar_x := box.position.x + 12.0
		var bar_y := box.position.y + 34.0
		var bar_w := box.size.x - 24.0
		var seg_gap := 3.0
		var seg_w := (bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
		for s in range(seg_count):
			var sx := bar_x + float(s) * (seg_w + seg_gap)
			var srect := Rect2(sx, bar_y, seg_w, 9.0)
			var filled := float(s + 1) <= float(cfg["disp"]) + 0.05
			GameDB.draw_pill(self, srect, tcol if filled else Color("#101319"), Color(0, 0, 0, 0), 0, 4)
			if tkey == "chaos" and (s + 1 in [3, 6, 8]) and not filled:
				draw_rect(Rect2(sx + seg_w * 0.5 - 1.5, bar_y - 1.5, 3.0, 12.0), Color("#FBBF24"), true)
			elif tkey == "authority" and (s + 1 in [3, 5]) and not filled:
				draw_rect(Rect2(sx + seg_w * 0.5 - 1.5, bar_y - 1.5, 3.0, 12.0), Color("#60A5FA"), true)

		tx += track_w + gap

	# 4. 右侧导航按钮组
	var nav_items := [
		{"id": "played", "label": "牌面 %d" % played_total_count, "w": 78.0, "hi": claimable_milestone_count > 0},
		{"id": "undo", "label": "回退", "w": 58.0, "hi": false, "disabled": not can_undo_flag},
		{"id": "archive", "label": "病历", "w": 60.0, "hi": false},
		{"id": "codex", "label": "图鉴", "w": 58.0, "hi": false},
		{"id": "guide", "label": "守则", "w": 58.0, "hi": false},
		{"id": "mute", "label": "静音" if Sfx.muted else "音效", "w": 58.0, "hi": false},
		{"id": "win_mode", "label": "窗口" if is_fullscreen_flag else "全屏", "w": 58.0, "hi": false},
		{"id": "box", "label": "菜单", "w": 60.0, "hi": false}
	]
	var rx := w - 16.0
	for i in range(nav_items.size() - 1, -1, -1):
		var it: Dictionary = nav_items[i]
		var bw := float(it["w"])
		rx -= bw
		var brect := Rect2(rx, 13, bw, 42)
		var bid := String(it["id"])
		_btn_rects[bid] = brect
		var dis := bool(it.get("disabled", false))
		var hov := _hover_btn == bid and not dis
		var hi := bool(it.get("hi", false))
		var bg := GameDB.COL_SLATE_MID
		if dis:
			bg = Color("#161920")
		elif hov:
			bg = Color("#286684")
		elif hi:
			bg = Color("#1F7358")
		var bd := Color("#93C5FD") if (hov or hi) else (Color("#232833") if dis else Color("#3B4557"))
		GameDB.draw_pill(self, brect, bg, bd, 1, 10)
		var tc := Color("#475569") if dis else Color("#F8FAFC")
		draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 27), String(it["label"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 14, tc)
		rx -= 6.0

	if _hover_score and not scores_snapshot.is_empty():
		_draw_score_breakdown_popover()

func _draw_score_breakdown_popover() -> void:
	var th_b := 75
	var th_a := 86
	var th_s := 96
	var raw_th = GameDB.balance.get("soloRankThresholds", [])
	if typeof(raw_th) == TYPE_ARRAY:
		for item in raw_th:
			if typeof(item) == TYPE_DICTIONARY:
				var rk := String(item.get("rank", ""))
				if rk == "S": th_s = int(item.get("minVp", 96))
				elif rk == "A": th_a = int(item.get("minVp", 86))
				elif rk == "B": th_b = int(item.get("minVp", 75))
	var pop := Rect2(_score_rect.position.x, h_bottom() + 8.0, 412.0, 178.0 if mode == "solo" else 208.0)
	GameDB.draw_panel_pod(self, pop, Color("#161A22", 0.98), Color("#60A5FA"), 14, 18, 0.45, 2)
	draw_string(GameDB.font_bold, Vector2(pop.position.x + 18, pop.position.y + 32), "得分构成", HORIZONTAL_ALIGNMENT_LEFT, 320, 18, Color("#93C5FD"))

	var y := pop.position.y + 58.0
	for sc in scores_snapshot:
		var pname := String(sc.get("player_name", "病患"))
		var total_v := int(sc.get("total_vp", 0))
		draw_string(GameDB.font_bold, Vector2(pop.position.x + 18, y), "%s  ·  %d 分" % [pname, total_v], HORIZONTAL_ALIGNMENT_LEFT, 372, 17, Color("#F8FAFC"))
		var parts := "实验价值 %d · 地图 %d · 里程碑 %d · 奖项 %d · 卡牌 %d" % [
			int(sc.get("exp_vp", 0)),
			int(sc.get("map_vp", 0)),
			int(sc.get("milestone_vp", 0)),
			int(sc.get("award_vp", 0)),
			int(sc.get("card_vp", 0))
		]
		draw_string(GameDB.font_sans, Vector2(pop.position.x + 18, y + 25), parts, HORIZONTAL_ALIGNMENT_LEFT, 380, 14, Color("#CBD5E1"))
		y += 56.0

	if mode == "solo":
		var th_str := "评级线：B %d  ·  A %d  ·  S %d" % [th_b, th_a, th_s]
		draw_string(GameDB.font_bold, Vector2(pop.position.x + 18, pop.end.y - 18), th_str, HORIZONTAL_ALIGNMENT_LEFT, 360, 15, Color("#FDE047"))

func h_bottom() -> float:
	return size.y
