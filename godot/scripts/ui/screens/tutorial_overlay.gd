class_name TutorialOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1 可选聚光灯三步新手引导（零日常界面噪音 · 首次入局按需呈现 · 随时一键跳过）
## 在不往常驻游戏界面塞任何解释废话的前提下，用 3 步柔和聚光灯直观指向核心规则

signal finished()

const SAVE_PATH := "user://whiteroom_onboarding_v21.cfg"

var step_index: int = 0
var _next_rect: Rect2 = Rect2()
var _skip_rect: Rect2 = Rect2()
var _hover_k: String = ""
var _anim_t: float = 0.0

const STEPS := [
	{
		"spot": Rect2(394, 4, 1004, 572),
		"card_pos": Vector2(610, 608),
		"title": "1 / 3   十日之内推满三项越狱进度",
		"body": "在单人模式下，你需要在第 10 天结束前把【路线 12 格 · 权限 7 格 · 混乱 9 格】全部推满。中央平面图上纯白发光且带呼吸绿环的是当前可以直接探路的前线房间，冷灰色的是尚未打通走廊的迷雾区。"
	},
	{
		"spot": Rect2(18, 272, 344, 242),
		"card_pos": Vector2(396, 286),
		"title": "2 / 3   金色八边形费用与自动抵扣",
		"body": "左侧上舱聚合了三项出牌货币：打出卡牌默认消耗琥珀色【体力】。只要卡牌右上角带有嵌套金色八边形外框的【异能】或【信任】标志，你的异能与信任度就会自动按等式抵扣出牌体力。"
	},
	{
		"spot": Rect2(384, 550, 1524, 524),
		"card_pos": Vector2(560, 290),
		"title": "3 / 3   出牌、常驻器物与批量平复思绪",
		"body": "将手牌向上拖出或连点两下即可打出：绿牌即时结算，蓝牌留在上方常驻台每日生效，红牌归入你自己的个人事件红牌并参与算分。点击右侧【平复思绪】可一次多选任意张手牌换取体力，随时可在顶部【守则】重看本引导。"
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
	step_index = 0
	visible = true
	queue_redraw()

func _process(delta: float) -> void:
	if visible:
		_anim_t += delta
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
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
			mark_completed()
			visible = false
			finished.emit()
			return
		if _next_rect.has_point(mpos):
			Sfx.play_button()
			if step_index + 1 < STEPS.size():
				step_index += 1
				queue_redraw()
			else:
				mark_completed()
				visible = false
				finished.emit()

func _draw() -> void:
	if step_index < 0 or step_index >= STEPS.size():
		return
	var w := size.x
	var h := size.y
	var st: Dictionary = STEPS[step_index]
	var spot: Rect2 = st["spot"]
	var dim := Color(0.04, 0.06, 0.10, 0.72)

	# 四周镂空柔和暗幕，聚光高亮真实面板
	draw_rect(Rect2(0, 0, w, maxf(0.0, spot.position.y)), dim, true)
	draw_rect(Rect2(0, spot.end.y, w, maxf(0.0, h - spot.end.y)), dim, true)
	draw_rect(Rect2(0, spot.position.y, maxf(0.0, spot.position.x), spot.size.y), dim, true)
	draw_rect(Rect2(spot.end.x, spot.position.y, maxf(0.0, w - spot.end.x), spot.size.y), dim, true)

	var pulse := 0.55 + 0.45 * sin(_anim_t * 4.2)
	GameDB.draw_pill(self, Rect2(spot.position - Vector2(3, 3), spot.size + Vector2(6, 6)), Color(0, 0, 0, 0), Color("#FBBF24", pulse), 3, 16)

	var cpos: Vector2 = st["card_pos"]
	var cw := 640.0
	var ch := 218.0
	var card_r := Rect2(cpos, Vector2(cw, ch))
	GameDB.draw_panel_pod(self, card_r, Color("#161A22", 0.98), Color("#F59E0B"), 16, 24, 0.50, 2)

	draw_string(GameDB.font_bold, cpos + Vector2(24, 38), String(st["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 48, 20, Color("#FDE68A"))

	var tp := TextParagraph.new()
	tp.width = cw - 48.0
	tp.add_string(String(st["body"]), GameDB.font_sans, 15)
	tp.draw(get_canvas_item(), cpos + Vector2(24, 56), Color("#E2E8F0"))

	_skip_rect = Rect2(card_r.end.x - 246.0, card_r.end.y - 54.0, 98.0, 38.0)
	_next_rect = Rect2(card_r.end.x - 138.0, card_r.end.y - 54.0, 114.0, 38.0)

	GameDB.draw_pill(self, _skip_rect, Color("#2D3748") if _hover_k == "skip" else Color("#202634"), Color("#64748B"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_skip_rect.position.x, _skip_rect.position.y + 25), "跳过引导", HORIZONTAL_ALIGNMENT_CENTER, 98.0, 14, Color("#CBD5E1"))

	var is_last := step_index == STEPS.size() - 1
	GameDB.draw_pill(self, _next_rect, Color("#D97706") if _hover_k == "next" else Color("#B45309"), Color("#FDE68A"), 1, 10)
	draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 25), "开始破局" if is_last else "下一步 ▸", HORIZONTAL_ALIGNMENT_CENTER, 114.0, 14, Color("#FFFFFF"))
