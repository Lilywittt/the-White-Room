class_name EndgameView
extends Control

## 终局临床评估报告与分项计分结算面板

signal play_again_requested()
signal back_to_box_requested()

var match_state: Dictionary = {}
var scores: Array = []
var _again_rect: Rect2 = Rect2()
var _box_rect: Rect2 = Rect2()
var _hover_id: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 180

func show_results(state_data: Dictionary, score_list: Array) -> void:
	match_state = state_data
	scores = score_list
	visible = true
	Sfx.play_stamp()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _again_rect.has_point(mpos): h = "again"
		elif _box_rect.has_point(mpos): h = "box"
		if h != _hover_id:
			_hover_id = h
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _again_rect.has_point(mpos):
			Sfx.play_button()
			play_again_requested.emit()
		elif _box_rect.has_point(mpos):
			Sfx.play_button()
			back_to_box_requested.emit()

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.08, 0.12, 0.72), true)

	var bw := 980.0
	var bh := 640.0
	var bx := (w - bw) * 0.5
	var by := (h - bh) * 0.5
	var r := Rect2(bx, by, bw, bh)
	draw_rect(r, GameDB.COL_PORCELAIN, true)
	draw_rect(r, Color("#2bb7b0"), false, 2.2)

	draw_rect(Rect2(bx, by, bw, 96), GameDB.COL_SLATE_DARK, true)
	var mode := String(match_state.get("mode", "solo"))
	var escaped := bool(match_state.get("escaped", false))
	var headline := "终局档案结算 · 成功逃离圣心医院" if escaped else "终局档案结算 · 未能突破封锁"
	if mode != "solo" and not scores.is_empty():
		headline = "双人对战结算 · 胜者：%s" % String(scores[0].get("player_name", "P1"))

	draw_string(GameDB.font_bold, Vector2(bx + 32, by + 44), headline, HORIZONTAL_ALIGNMENT_LEFT, bw - 220, 26, Color("#5eead4") if escaped else Color("#fda4af"))
	var sub := "结案天数：第 %d 天  |  路线 %d/12 · 权限 %d/7 · 混乱 %d/9" % [
		int(match_state.get("day", 1)),
		int(match_state.get("tracks", {}).get("route", 0)),
		int(match_state.get("tracks", {}).get("authority", 0)),
		int(match_state.get("tracks", {}).get("chaos", 0))
	]
	draw_string(GameDB.font_sans, Vector2(bx + 32, by + 74), sub, HORIZONTAL_ALIGNMENT_LEFT, bw - 220, 14, Color("#cbd5e1"))

	if mode == "solo" and not scores.is_empty():
		var grade := String(scores[0].get("rank", "C")) if escaped else "F"
		var g_box := Rect2(bx + bw - 130, by + 14, 96, 68)
		draw_rect(g_box, Color("#138784") if escaped else Color("#9f1239"), true)
		draw_rect(g_box, Color("#ffffff"), false, 1.6)
		draw_string(GameDB.font_num, Vector2(g_box.position.x, g_box.position.y + 49), grade, HORIZONTAL_ALIGNMENT_CENTER, 96, 42, Color("#ffffff"))

	var y := by + 124.0
	var headers := ["病患代号", "实验价值", "理智与羁绊", "地图节点", "里程碑", "奖项", "牌面分", "总计得分"]
	var col_xs := [32.0, 210.0, 330.0, 460.0, 575.0, 685.0, 790.0, 885.0]
	draw_rect(Rect2(bx + 24, y, bw - 48, 38), Color("#dfe8ef"), true)
	for i in range(headers.size()):
		draw_string(GameDB.font_bold, Vector2(bx + col_xs[i], y + 25), headers[i], HORIZONTAL_ALIGNMENT_LEFT, 110, 13, GameDB.COL_INK)
	y += 46.0

	for idx in range(scores.size()):
		var sc: Dictionary = scores[idx]
		var row := Rect2(bx + 24, y, bw - 48, 56)
		draw_rect(row, Color("#e8f6f5") if idx == 0 else Color("#ffffff"), true)
		draw_rect(row, Color("#b8cbd8"), false, 1.0)
		var vals := [
			String(sc.get("player_name", "P1")),
			str(int(sc.get("exp_vp", 0))),
			str(int(sc.get("vital_vp", 0))),
			str(int(sc.get("map_vp", 0))),
			str(int(sc.get("milestone_vp", 0))),
			str(int(sc.get("award_vp", 0))),
			str(int(sc.get("card_vp", 0))),
			str(int(sc.get("total_vp", 0)))
		]
		for i in range(vals.size()):
			var f := GameDB.font_bold if (i == 0 or i == 7) else GameDB.font_num
			var c := GameDB.COL_TEAL_PRIMARY if i == 7 else GameDB.COL_INK
			draw_string(f, Vector2(bx + col_xs[i], y + 35), vals[i], HORIZONTAL_ALIGNMENT_LEFT, 120, 18 if i == 7 else 15, c)
		y += 66.0

	_again_rect = Rect2(bx + bw * 0.5 - 220, by + bh - 82, 200, 50)
	_box_rect = Rect2(bx + bw * 0.5 + 20, by + bh - 82, 200, 50)

	draw_rect(_again_rect, Color("#159e9a") if _hover_id == "again" else GameDB.COL_TEAL_PRIMARY, true)
	draw_string(GameDB.font_bold, Vector2(_again_rect.position.x + 52, _again_rect.position.y + 32), "同配置再来一局", HORIZONTAL_ALIGNMENT_LEFT, 150, 15, Color("#ffffff"))

	draw_rect(_box_rect, Color("#243b4a") if _hover_id == "box" else GameDB.COL_SLATE_MID, true)
	draw_string(GameDB.font_bold, Vector2(_box_rect.position.x + 52, _box_rect.position.y + 32), "返回牌盒重配", HORIZONTAL_ALIGNMENT_LEFT, 150, 15, Color("#f1f5f9"))
