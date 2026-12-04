class_name TutorialOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1.1 牌桌三步界面引导（平滑聚光灯位移 · 平实日常语言 · 完整自动换行）

signal finished()

const SAVE_PATH := "user://whiteroom_onboarding_v21.cfg"

var step_index: int = 0
var _last_drawn_step: int = -1
var _cur_spot_pos: Vector2 = Vector2(394, 4)
var _cur_spot_size: Vector2 = Vector2(1004, 572)
var _cur_card_pos: Vector2 = Vector2(610, 600)

var _next_rect: Rect2 = Rect2()
var _skip_rect: Rect2 = Rect2()
var _hover_k: String = ""
var _anim_t: float = 0.0
var _closing: bool = false
var _fade_tween: Tween = null

const STEPS := [
	{
		"spot": Rect2(376, 4, 1536, 656),
		"card_pos": Vector2(580, 676),
		"title": "1 / 3   推满三条进度逃离医院",
		"body": "单人模式需要在第 10 天结束前把路线 12 格、权限 8 格、混乱 14 格全部推满。点击地图上亮起绿圈的相邻房间就能推进路线，左右两侧可以找话事人交谈或前往特殊地点。三条进度全部推满逃出后还会解锁标准行动【贴贴】。"
	},
	{
		"spot": Rect2(14, 72, 352, 600),
		"card_pos": Vector2(396, 230),
		"title": "2 / 3   角色技能、费用抵扣与标志筛选",
		"body": "左侧面板上方可直接点击发动角色技能。打带异能或信任标志的牌时，系统默认选满抵扣并优先消耗异能。点击下方任意标志，还能一键高亮手牌里带该标志的牌。"
	},
	{
		"spot": Rect2(376, 740, 1528, 332),
		"card_pos": Vector2(560, 460),
		"title": "3 / 3   白瓷长桌面、双模式手牌与舍弃",
		"body": "右侧整张白瓷桌面可以上下滑动，浏览主棋盘、全部手牌与在场牌面。按 Tab 键或点切换按钮可在【桌面平铺】与【悬浮扇形】之间自由切换。缺体力时可点左下【舍弃】换取体力。"
	}
]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 245
	visible = false


func has_completed_before() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func mark_completed() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("done=1\n")
		f.close()


func open_tutorial(force_open: bool = false) -> void:
	if not force_open and has_completed_before():
		return
	_closing = false
	step_index = 0
	_snap_to_step(0)
	visible = true
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if DisplayServer.get_name() == "headless":
		modulate = Color.WHITE
	else:
		modulate = Color(1, 1, 1, 0.0)
		_fade_tween = create_tween()
		_fade_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	queue_redraw()


func close_tutorial() -> void:
	if not visible or _closing:
		return
	_closing = true
	mark_completed()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if DisplayServer.get_name() == "headless":
		visible = false
		_closing = false
		finished.emit()
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.14)
	_fade_tween.tween_callback(func():
		visible = false
		_closing = false
		modulate = Color.WHITE
		finished.emit()
	)


func _snap_to_step(idx: int) -> void:
	var clamped := clampi(idx, 0, STEPS.size() - 1)
	var st: Dictionary = STEPS[clamped]
	var sp: Rect2 = st["spot"]
	_cur_spot_pos = sp.position
	_cur_spot_size = sp.size
	_cur_card_pos = st["card_pos"]
	_last_drawn_step = clamped


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	if step_index >= 0 and step_index < STEPS.size():
		var st: Dictionary = STEPS[step_index]
		var sp: Rect2 = st["spot"]
		var cp: Vector2 = st["card_pos"]
		if DisplayServer.get_name() == "headless":
			_cur_spot_pos = sp.position
			_cur_spot_size = sp.size
			_cur_card_pos = cp
		else:
			var k := minf(1.0, delta * 13.5)
			_cur_spot_pos = _cur_spot_pos.lerp(sp.position, k)
			_cur_spot_size = _cur_spot_size.lerp(sp.size, k)
			_cur_card_pos = _cur_card_pos.lerp(cp, k)
		_last_drawn_step = step_index
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Sfx.play_button()
		close_tutorial()


func _gui_input(event: InputEvent) -> void:
	if _closing:
		return
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var hk := ""
		if _next_rect.has_point(mpos):
			hk = "next"
		elif _skip_rect.has_point(mpos):
			hk = "skip"
		if hk != _hover_k:
			_hover_k = hk
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _skip_rect.has_point(mpos):
			Sfx.play_button()
			close_tutorial()
			return
		if _next_rect.has_point(mpos):
			Sfx.play_button()
			if step_index + 1 < STEPS.size():
				step_index += 1
				queue_redraw()
			else:
				close_tutorial()


func _draw() -> void:
	if step_index < 0 or step_index >= STEPS.size():
		return
	if DisplayServer.get_name() == "headless" and _last_drawn_step != step_index:
		_snap_to_step(step_index)

	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	var st: Dictionary = STEPS[step_index]
	var spot := Rect2(_cur_spot_pos, _cur_spot_size)
	var dim := Color(0.04, 0.06, 0.10, 0.74)

	draw_rect(Rect2(0, 0, w, maxf(0.0, spot.position.y)), dim, true)
	draw_rect(Rect2(0, spot.end.y, w, maxf(0.0, h - spot.end.y)), dim, true)
	draw_rect(Rect2(0, spot.position.y, maxf(0.0, spot.position.x), spot.size.y), dim, true)
	draw_rect(Rect2(spot.end.x, spot.position.y, maxf(0.0, w - spot.end.x), spot.size.y), dim, true)

	var pulse := 0.55 + 0.45 * sin(_anim_t * 4.2)
	GameDB.draw_pill(self, Rect2(spot.position - Vector2(3, 3), spot.size + Vector2(6, 6)), Color(0, 0, 0, 0), Color("#FBBF24", pulse), 3, 16)

	var cpos := _cur_card_pos
	var cw := 656.0
	var ch := 232.0
	var card_r := Rect2(cpos, Vector2(cw, ch))
	GameDB.draw_panel_pod(self, card_r, Color("#161A22", 0.98), Color("#F59E0B"), 16, 24, 0.50, 2)

	draw_string(GameDB.font_bold, cpos + Vector2(24, 38), String(st["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 48, 20, Color("#FDE68A"))

	var tp := TextParagraph.new()
	tp.width = cw - 48.0
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.add_string(String(st["body"]), GameDB.font_sans, 15)
	tp.draw(get_canvas_item(), cpos + Vector2(24, 56), Color("#E2E8F0"))

	for di in range(STEPS.size()):
		var dpt := Vector2(cpos.x + 28.0 + float(di) * 18.0, card_r.end.y - 35.0)
		draw_circle(dpt, 5.0 if di == step_index else 3.5, Color("#FBBF24") if di == step_index else Color("#475569"))

	_skip_rect = Rect2(card_r.end.x - 246.0, card_r.end.y - 54.0, 98.0, 38.0)
	_next_rect = Rect2(card_r.end.x - 138.0, card_r.end.y - 54.0, 114.0, 38.0)

	GameDB.draw_pill(self, _skip_rect, Color("#2D3748") if _hover_k == "skip" else Color("#202634"), Color("#64748B"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_skip_rect.position.x, _skip_rect.position.y + 25), "跳过", HORIZONTAL_ALIGNMENT_CENTER, 98.0, 14, Color("#CBD5E1"))

	var is_last := step_index == STEPS.size() - 1
	GameDB.draw_pill(self, _next_rect, Color("#D97706") if _hover_k == "next" else Color("#B45309"), Color("#FDE68A"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 25), "开始游戏" if is_last else "下一步 ▸", HORIZONTAL_ALIGNMENT_CENTER, 114.0, 14, Color("#FFFFFF"))
