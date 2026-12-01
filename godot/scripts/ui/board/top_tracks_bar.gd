class_name TopTracksBar
extends Control

## 顶部深石板全局越狱遥测与导航锚点栏（1920 × 62）
## 集成：天数阶段胶囊、实时因果力评分胶囊（悬停展开分项明细）、三根越狱液体刻度槽、右侧圆角功能键组

signal quick_scout_route_pressed()
signal quick_advance_chaos_pressed()
signal open_milestones_pressed()
signal open_played_pile_pressed()
signal open_guide_pressed()
signal undo_pressed()
signal toggle_mute_pressed()
signal open_codex_pressed()
signal back_to_box_pressed()

var day: int = 1
var max_days: int = 10
var mode: String = "solo"
var phase_label: String = "日间行动"
var action_step_text: String = ""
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
	custom_minimum_size = Vector2(1920, 62)

func sync_bar(data: Dictionary) -> void:
	day = int(data.get("day", 1))
	max_days = int(data.get("max_days", 10))
	mode = String(data.get("mode", "solo"))
	phase_label = String(data.get("phase_label", "日间行动"))
	action_step_text = String(data.get("action_step_text", ""))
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
	scores_snapshot = data.get("scores", [])
	queue_redraw()

func get_track_global_pos(track_key: String) -> Vector2:
	if _track_rects.has(track_key):
		var r: Rect2 = _track_rects[track_key]
		return global_position + r.get_center()
	return global_position + Vector2(size.x * 0.5, 31.0)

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

	# 顶部深石板遥测底栏与柔和底投影
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color("#0b141c")
	bar_sb.border_width_bottom = 1
	bar_sb.border_color = Color("#244052")
	bar_sb.shadow_size = 10
	bar_sb.shadow_color = Color(0.01, 0.03, 0.06, 0.28)
	bar_sb.shadow_offset = Vector2(0, 3)
	draw_style_box(bar_sb, Rect2(0, 0, w, h))

	# 1. 左侧：天数与回合阶段圆角舱（x: 18..258）
	var day_pod := Rect2(18, 8, 240, 46)
	GameDB.draw_pill(self, day_pod, Color("#12222e"), Color("#274457"), 1, 10)
	GameDB.draw_pill(self, Rect2(22, 14, 4, 34), Color("#2dd4bf"), Color(0, 0, 0, 0), 0, 2)

	var day_txt := ("第 %d / %d 天" % [day, max_days]) if mode == "solo" else ("第 %d 天" % day)
	var mode_txt := "单人模式"
	if mode == "vs_ai":
		mode_txt = "对抗 AI"
	elif mode == "pvp":
		mode_txt = "双人对战"

	draw_string(GameDB.font_bold, Vector2(34, 28), day_txt + " · " + phase_label, HORIZONTAL_ALIGNMENT_LEFT, 218, 14, Color("#f8fafc"))
	var sub_line := mode_txt + ("" if action_step_text.is_empty() else ("  ·  " + action_step_text))
	draw_string(GameDB.font_sans, Vector2(34, 46), sub_line, HORIZONTAL_ALIGNMENT_LEFT, 218, 11, Color("#5eead4"))

	# 2. 实时因果力评分胶囊（x: 268..408，悬停弹出完整分项明细）
	_score_rect = Rect2(268, 8, 140, 46)
	var sc_bg := Color("#173242") if _hover_score else Color("#122330")
	var sc_bd := Color("#46d6c9") if _hover_score else Color("#29475a")
	GameDB.draw_pill(self, _score_rect, sc_bg, sc_bd, 1, 10)

	var karma_ic := GameDB.get_res_icon("karma")
	if karma_ic != null:
		draw_texture_rect(karma_ic, Rect2(_score_rect.position.x + 10, _score_rect.position.y + 11, 22, 22), false)

	var p1_total := 20
	var p1_rank := "C"
	var p2_total := 0
	for sc in scores_snapshot:
		if String(sc.get("player_id", "p1")) == "p1":
			p1_total = int(sc.get("total_vp", 20))
			p1_rank = String(sc.get("rank", "C"))
		else:
			p2_total = int(sc.get("total_vp", 20))

	draw_string(GameDB.font_sans, Vector2(_score_rect.position.x + 38, _score_rect.position.y + 21), "当前因果力", HORIZONTAL_ALIGNMENT_LEFT, 96, 11, Color("#94a3b8"))
	if mode == "solo":
		draw_string(GameDB.font_num, Vector2(_score_rect.position.x + 38, _score_rect.position.y + 41), "%d 分 · %s" % [p1_total, p1_rank], HORIZONTAL_ALIGNMENT_LEFT, 96, 15, Color("#fde047"))
	else:
		draw_string(GameDB.font_num, Vector2(_score_rect.position.x + 38, _score_rect.position.y + 41), "%d : %d" % [p1_total, p2_total], HORIZONTAL_ALIGNMENT_LEFT, 96, 15, Color("#5eead4"))

	# 3. 中央：三根越狱刻度圆角槽（路线 / 权限 / 混乱，x: 420..1296）
	var tx := 420.0
	var track_w := 284.0
	var gap := 10.0
	var tracks_cfg := [
		{"key": "route", "name": "路线", "cur": route_val, "disp": _display_route, "max": route_max, "col": Color("#10b981"), "btn": "scout" if can_scout_clue else "", "btn_lbl": "探查路线"},
		{"key": "authority", "name": "权限", "cur": auth_val, "disp": _display_auth, "max": auth_max, "col": Color("#0ea5e9"), "btn": "", "btn_lbl": ""},
		{"key": "chaos", "name": "混乱", "cur": chaos_val, "disp": _display_chaos, "max": chaos_max, "col": Color("#f43f5e"), "btn": "chaos" if can_chaos_hazard else "", "btn_lbl": "制造混乱"}
	]

	for cfg in tracks_cfg:
		var tkey := String(cfg["key"])
		var box := Rect2(tx, 8, track_w, 46)
		_track_rects[tkey] = box
		var maxed := int(cfg["cur"]) >= int(cfg["max"])
		var tcol: Color = cfg["col"]
		GameDB.draw_pill(self, box, Color("#111f2a"), tcol if maxed else Color("#263d4e"), 2 if maxed else 1, 10)

		var ic := GameDB.get_res_icon(tkey)
		if ic != null:
			draw_texture_rect(ic, Rect2(box.position.x + 10, box.position.y + 6, 18, 18), false)
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32, box.position.y + 21), String(cfg["name"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 13, Color("#f1f5f9"))

		var btn_id := String(cfg["btn"])
		if not btn_id.is_empty():
			var pulse := 0.78 + 0.22 * sin(_pulse_t * 5.2)
			var brect := Rect2(box.position.x + 76, box.position.y + 5, 86, 20)
			_btn_rects[btn_id] = brect
			var bc := tcol
			bc.a = 0.98 if _hover_btn == btn_id else pulse * 0.88
			GameDB.draw_pill(self, brect, bc, Color(1, 1, 1, 0.35), 1, 10)
			draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 14), String(cfg["btn_lbl"]), HORIZONTAL_ALIGNMENT_CENTER, brect.size.x, 11, Color("#ffffff"))

		draw_string(
			GameDB.font_num,
			Vector2(box.end.x - 74, box.position.y + 21),
			"%d / %d" % [int(cfg["cur"]), int(cfg["max"])],
			HORIZONTAL_ALIGNMENT_RIGHT,
			62,
			14,
			tcol.lightened(0.28)
		)

		var seg_count := int(cfg["max"])
		var bar_x := box.position.x + 10.0
		var bar_y := box.position.y + 31.0
		var bar_w := box.size.x - 20.0
		var seg_gap := 2.5
		var seg_w := (bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
		for s in range(seg_count):
			var sx := bar_x + float(s) * (seg_w + seg_gap)
			var srect := Rect2(sx, bar_y, seg_w, 7.0)
			var filled := float(s + 1) <= float(cfg["disp"]) + 0.05
			GameDB.draw_pill(self, srect, tcol if filled else Color("#081016"), Color(0, 0, 0, 0), 0, 3)
			if tkey == "chaos" and (s + 1 in [3, 6, 8]) and not filled:
				draw_rect(Rect2(sx + seg_w * 0.5 - 1.0, bar_y - 1.5, 2.0, 10.0), Color("#fbbf24"), true)
			elif tkey == "authority" and (s + 1 in [3, 5]) and not filled:
				draw_rect(Rect2(sx + seg_w * 0.5 - 1.0, bar_y - 1.5, 2.0, 10.0), Color("#38bdf8"), true)

		tx += track_w + gap

	# 4. 右侧圆角胶囊导航组
	var nav_items := [
		{"id": "milestones", "label": "里程碑" + (" · %d" % claimable_milestone_count if claimable_milestone_count > 0 else ""), "w": 84.0, "hi": claimable_milestone_count > 0},
		{"id": "played", "label": "记录 (%d)" % played_total_count, "w": 86.0, "hi": false},
		{"id": "undo", "label": "回退", "w": 56.0, "hi": false, "disabled": not can_undo_flag},
		{"id": "guide", "label": "守则", "w": 56.0, "hi": false},
		{"id": "codex", "label": "图鉴", "w": 56.0, "hi": false},
		{"id": "mute", "label": "静音" if Sfx.muted else "声音", "w": 56.0, "hi": false},
		{"id": "box", "label": "主菜单", "w": 68.0, "hi": false}
	]
	var rx := w - 18.0
	for i in range(nav_items.size() - 1, -1, -1):
		var it: Dictionary = nav_items[i]
		var bw := float(it["w"])
		rx -= bw
		var brect := Rect2(rx, 13, bw, 36)
		var bid := String(it["id"])
		_btn_rects[bid] = brect
		var dis := bool(it.get("disabled", false))
		var hov := _hover_btn == bid and not dis
		var hi := bool(it.get("hi", false))
		var bg := Color("#152633")
		if dis:
			bg = Color("#0e1820")
		elif hov:
			bg = GameDB.COL_TEAL_PRIMARY
		elif hi:
			bg = Color("#0f5e5b")
		var bd := Color("#46d6c9") if (hov or hi) else (Color("#1b2b38") if dis else Color("#2b4456"))
		GameDB.draw_pill(self, brect, bg, bd, 1, 9)
		var tc := Color("#475569") if dis else Color("#f1f5f9")
		draw_string(GameDB.font_bold, Vector2(brect.position.x, brect.position.y + 23), String(it["label"]), HORIZONTAL_ALIGNMENT_CENTER, bw, 12, tc)
		rx -= 6.0

	# 悬停因果力明细浮窗
	if _hover_score and not scores_snapshot.is_empty():
		_draw_score_breakdown_popover()

func _draw_score_breakdown_popover() -> void:
	var pop := Rect2(_score_rect.position.x, h_bottom() + 6.0, 332.0, 152.0 if mode == "solo" else 172.0)
	GameDB.draw_panel_pod(self, pop, Color(0.05, 0.10, 0.14, 0.97), Color("#2dd4bf"), 12, 16, 0.42, 1)
	draw_string(GameDB.font_bold, Vector2(pop.position.x + 16, pop.position.y + 26), "实时因果力评分构成", HORIZONTAL_ALIGNMENT_LEFT, 280, 14, Color("#5eead4"))

	var y := pop.position.y + 46.0
	for sc in scores_snapshot:
		var pname := String(sc.get("player_name", "病患"))
		var total_v := int(sc.get("total_vp", 0))
		draw_string(GameDB.font_bold, Vector2(pop.position.x + 16, y), "%s · 合计 %d 分" % [pname, total_v], HORIZONTAL_ALIGNMENT_LEFT, 300, 13, Color("#f8fafc"))
		var parts := "价值 %d · 体征 %d · 地图 %d · 里程碑 %d · 奖项 %d · 牌面 %d" % [
			int(sc.get("exp_vp", 0)),
			int(sc.get("vital_vp", 0)),
			int(sc.get("map_vp", 0)),
			int(sc.get("milestone_vp", 0)),
			int(sc.get("award_vp", 0)),
			int(sc.get("card_vp", 0))
		]
		draw_string(GameDB.font_sans, Vector2(pop.position.x + 16, y + 20), parts, HORIZONTAL_ALIGNMENT_LEFT, 304, 11, Color("#cbd5e1"))
		y += 46.0

	if mode == "solo":
		draw_string(GameDB.font_sans, Vector2(pop.position.x + 16, pop.end.y - 16), "单人通关评级线：C 55  ·  B 70  ·  A 85  ·  S 100", HORIZONTAL_ALIGNMENT_LEFT, 304, 11, Color("#fde047"))

func h_bottom() -> float:
	return size.y
