class_name TopTracksBar
extends Control

## 顶部深石板全局越狱进度与导航锚点栏（1920 × 68）

signal quick_scout_route_pressed()
signal quick_advance_chaos_pressed()
signal open_milestones_pressed()
signal open_played_pile_pressed()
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

var _display_route: float = 0.0
var _display_auth: float = 0.0
var _display_chaos: float = 0.0
var _track_rects: Dictionary = {}
var _btn_rects: Dictionary = {}
var _hover_btn: String = ""
var _pulse_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(1920, 68)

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
	_display_route = lerpf(_display_route, float(route_val), minf(1.0, delta * 9.0))
	_display_auth = lerpf(_display_auth, float(auth_val), minf(1.0, delta * 9.0))
	_display_chaos = lerpf(_display_chaos, float(chaos_val), minf(1.0, delta * 9.0))
	if absf(_display_route - prev_r) > 0.005 or absf(_display_auth - prev_a) > 0.005 or absf(_display_chaos - prev_c) > 0.005 or can_scout_clue or can_chaos_hazard or claimable_milestone_count > 0:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var found := ""
		for k in _btn_rects.keys():
			if _btn_rects[k].has_point(mpos):
				found = String(k)
				break
		if found != _hover_btn:
			_hover_btn = found
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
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
					"undo": undo_pressed.emit()
					"mute": toggle_mute_pressed.emit()
					"codex": open_codex_pressed.emit()
					"box": back_to_box_pressed.emit()
				return

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover_btn = ""
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	_track_rects.clear()
	_btn_rects.clear()

	# 深石板监护仪顶栏
	draw_rect(Rect2(0, 0, w, h), Color("#0b141b"), true)
	draw_line(Vector2(0, h - 1.0), Vector2(w, h - 1.0), Color("#264152"), 2.0)

	# 1. 左侧：天数与阶段状态块
	var day_txt := ("第 %d / %d 天" % [day, max_days]) if mode == "solo" else ("第 %d 天" % day)
	var mode_txt := "单人模式"
	if mode == "vs_ai":
		mode_txt = "单人对抗 AI"
	elif mode == "pvp":
		mode_txt = "双人对战"

	draw_rect(Rect2(16, 10, 296, 48), Color("#13232e"), true)
	draw_rect(Rect2(16, 10, 4, 48), Color("#2bb7b0"), true)
	draw_string(GameDB.font_bold, Vector2(30, 31), day_txt + " · " + phase_label, HORIZONTAL_ALIGNMENT_LEFT, 270, 15, Color("#f8fafc"))
	var sub_line := mode_txt + ("" if action_step_text.is_empty() else ("  |  " + action_step_text))
	draw_string(GameDB.font_sans, Vector2(30, 50), sub_line, HORIZONTAL_ALIGNMENT_LEFT, 274, 12, Color("#5eead4"))

	# 2. 中央：三根实体越狱刻度槽（路线 / 权限 / 混乱）
	var tx := 332.0
	var track_w := 288.0
	var gap := 16.0
	var tracks_cfg := [
		{"key": "route", "name": "路线", "cur": route_val, "disp": _display_route, "max": route_max, "col": Color("#10b981"), "btn": "scout" if can_scout_clue else "", "btn_lbl": "4线索探路"},
		{"key": "authority", "name": "权限", "cur": auth_val, "disp": _display_auth, "max": auth_max, "col": Color("#0ea5e9"), "btn": "", "btn_lbl": ""},
		{"key": "chaos", "name": "混乱", "cur": chaos_val, "disp": _display_chaos, "max": chaos_max, "col": Color("#f43f5e"), "btn": "chaos" if can_chaos_hazard else "", "btn_lbl": "4隐患引爆"}
	]

	for cfg in tracks_cfg:
		var tkey := String(cfg["key"])
		var box := Rect2(tx, 10, track_w, 48)
		_track_rects[tkey] = box
		draw_rect(box, Color("#12202a"), true)
		var maxed := int(cfg["cur"]) >= int(cfg["max"])
		var tcol: Color = cfg["col"]
		draw_rect(box, tcol if maxed else Color("#283d4d"), false, 1.4 if maxed else 1.0)

		var ic := GameDB.get_res_icon(tkey)
		if ic != null:
			draw_texture_rect(ic, Rect2(box.position.x + 8, box.position.y + 7, 20, 20), false)
		draw_string(GameDB.font_bold, Vector2(box.position.x + 32, box.position.y + 23), String(cfg["name"]), HORIZONTAL_ALIGNMENT_LEFT, 60, 14, Color("#f1f5f9"))

		var btn_id := String(cfg["btn"])
		if not btn_id.is_empty():
			var pulse := 0.75 + 0.25 * sin(_pulse_t * 5.5)
			var brect := Rect2(box.position.x + 82, box.position.y + 6, 84, 21)
			_btn_rects[btn_id] = brect
			var bc := tcol
			bc.a = 0.95 if _hover_btn == btn_id else pulse * 0.85
			draw_rect(brect, bc, true)
			draw_string(GameDB.font_bold, Vector2(brect.position.x + 7, brect.position.y + 15), String(cfg["btn_lbl"]), HORIZONTAL_ALIGNMENT_LEFT, 74, 11, Color("#ffffff"))

		draw_string(
			GameDB.font_num,
			Vector2(box.end.x - 74, box.position.y + 23),
			"%d / %d" % [int(cfg["cur"]), int(cfg["max"])],
			HORIZONTAL_ALIGNMENT_RIGHT,
			64,
			15,
			tcol.lightened(0.28)
		)

		# 分段刻度槽
		var seg_count := int(cfg["max"])
		var bar_x := box.position.x + 10.0
		var bar_y := box.position.y + 33.0
		var bar_w := box.size.x - 20.0
		var seg_gap := 2.5
		var seg_w := (bar_w - seg_gap * float(seg_count - 1)) / float(seg_count)
		for s in range(seg_count):
			var sx := bar_x + float(s) * (seg_w + seg_gap)
			var srect := Rect2(sx, bar_y, seg_w, 8.0)
			var filled := float(s + 1) <= float(cfg["disp"]) + 0.05
			draw_rect(srect, tcol if filled else Color("#091117"), true)
			if tkey == "chaos" and (s + 1 in [3, 6, 8]) and not filled:
				draw_rect(Rect2(sx + seg_w * 0.5 - 1.5, bar_y - 2.0, 3.0, 12.0), Color("#fbbf24"), true)
			elif tkey == "authority" and (s + 1 in [3, 5]) and not filled:
				draw_rect(Rect2(sx + seg_w * 0.5 - 1.0, bar_y - 2.0, 2.0, 12.0), Color("#38bdf8"), true)

		tx += track_w + gap

	# 3. 右侧快捷功能键组
	var nav_items := [
		{"id": "milestones", "label": "里程碑/奖项" + (" (%d)" % claimable_milestone_count if claimable_milestone_count > 0 else ""), "w": 116.0, "hi": claimable_milestone_count > 0},
		{"id": "played", "label": "已出牌 (%d)" % played_total_count, "w": 100.0, "hi": false},
		{"id": "undo", "label": "撤回", "w": 68.0, "hi": false, "disabled": not can_undo_flag},
		{"id": "codex", "label": "图鉴", "w": 68.0, "hi": false},
		{"id": "mute", "label": "静音" if Sfx.muted else "音效", "w": 68.0, "hi": false},
		{"id": "box", "label": "牌盒", "w": 68.0, "hi": false}
	]
	var rx := w - 16.0
	for i in range(nav_items.size() - 1, -1, -1):
		var it: Dictionary = nav_items[i]
		var bw := float(it["w"])
		rx -= bw
		var brect := Rect2(rx, 15, bw, 38)
		var bid := String(it["id"])
		_btn_rects[bid] = brect
		var dis := bool(it.get("disabled", false))
		var hov := _hover_btn == bid and not dis
		var hi := bool(it.get("hi", false))
		var bg := Color("#162834")
		if dis:
			bg = Color("#101a22")
		elif hov:
			bg = GameDB.COL_TEAL_PRIMARY
		elif hi:
			bg = Color("#0f5e5b")
		draw_rect(brect, bg, true)
		draw_rect(brect, Color("#46d6c9") if (hov or hi) else Color("#2b4252"), false, 1.2)
		var tc := Color("#475569") if dis else Color("#f1f5f9")
		var lbl_s := String(it["label"])
		var ts := GameDB.font_bold.get_string_size(lbl_s, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		draw_string(GameDB.font_bold, Vector2(brect.position.x + (bw - ts.x) * 0.5, brect.position.y + 24), lbl_s, HORIZONTAL_ALIGNMENT_LEFT, bw, 13, tc)
		rx -= 8.0
