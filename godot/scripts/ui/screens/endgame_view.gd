class_name EndgameView
extends Control

## 终局临床评估报告与分项计分结算面板（圆角档案舱 + 角色立绘徽章）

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
		if _again_rect.has_point(mpos):
			h = "again"
		elif _box_rect.has_point(mpos):
			h = "box"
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
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.06, 0.10, 0.76), true)

	var bw := 1020.0
	var bh := 640.0
	var bx := (w - bw) * 0.5
	var by := (h - bh) * 0.5
	var r := Rect2(bx, by, bw, bh)
	GameDB.draw_panel_pod(self, r, GameDB.COL_PORCELAIN, Color("#2dd4bf"), 18, 28, 0.52, 2)

	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = Color("#0c1720")
	head_sb.corner_radius_top_left = 18
	head_sb.corner_radius_top_right = 18
	head_sb.border_width_bottom = 2
	head_sb.border_color = Color("#2bb7b0")
	head_sb.anti_aliasing = true
	draw_style_box(head_sb, Rect2(bx, by, bw, 108))

	var p1_role := String(match_state.get("primary_role_id", "R01"))
	var port_tex := GameDB.get_role_portrait(p1_role)
	var port_r := Rect2(bx + 28, by + 16, 76, 76)
	GameDB.draw_pill(self, port_r, Color("#152836"), Color("#2dd4bf"), 2, 12)
	if port_tex != null:
		draw_texture_rect(port_tex, Rect2(port_r.position + Vector2(2, 2), Vector2(72, 72)), false)

	var mode := String(match_state.get("mode", "solo"))
	var escaped := bool(match_state.get("escaped", false))
	var headline := "最终病历归档 · 成功逃离圣心医院" if escaped else "最终病历归档 · 未能冲破封锁"
	if mode != "solo" and not scores.is_empty():
		headline = "终局病历归档 · 胜者：%s" % String(scores[0].get("player_name", "病患"))

	draw_string(GameDB.font_bold, Vector2(bx + 122, by + 48), headline, HORIZONTAL_ALIGNMENT_LEFT, bw - 280, 26, Color("#5eead4") if escaped else Color("#fda4af"))
	var sub := "结案天数：第 %d 天   ·   路线 %d/12   ·   权限 %d/7   ·   混乱 %d/9" % [
		int(match_state.get("day", 1)),
		int(match_state.get("tracks", {}).get("route", 0)),
		int(match_state.get("tracks", {}).get("authority", 0)),
		int(match_state.get("tracks", {}).get("chaos", 0))
	]
	draw_string(GameDB.font_sans, Vector2(bx + 122, by + 80), sub, HORIZONTAL_ALIGNMENT_LEFT, bw - 280, 14, Color("#cbd5e1"))

	if mode == "solo" and not scores.is_empty():
		var grade := String(scores[0].get("rank", "C")) if escaped else "F"
		var g_box := Rect2(bx + bw - 128, by + 18, 96, 72)
		GameDB.draw_pill(self, g_box, Color("#118480") if escaped else Color("#9f1239"), Color("#ffffff"), 2, 14)
		draw_string(GameDB.font_num, Vector2(g_box.position.x, g_box.position.y + 52), grade, HORIZONTAL_ALIGNMENT_CENTER, 96, 42, Color("#ffffff"))

	var y := by + 136.0
	var headers := ["病患代号", "实验价值", "理智与羁绊", "地图节点", "里程碑", "奖项", "牌面分", "总计得分"]
	var col_xs := [40.0, 220.0, 345.0, 480.0, 595.0, 705.0, 810.0, 910.0]
	GameDB.draw_pill(self, Rect2(bx + 28, y, bw - 56, 40), Color("#dde7ef"), Color(0, 0, 0, 0), 0, 10)
	for i in range(headers.size()):
		draw_string(GameDB.font_bold, Vector2(bx + col_xs[i], y + 26), headers[i], HORIZONTAL_ALIGNMENT_LEFT, 112, 13, GameDB.COL_INK)
	y += 50.0

	for idx in range(scores.size()):
		var sc: Dictionary = scores[idx]
		var row := Rect2(bx + 28, y, bw - 56, 62)
		GameDB.draw_pill(self, row, Color("#e7f7f5") if idx == 0 else Color("#ffffff"), Color("#2bb7b0") if idx == 0 else Color("#c5d4e0"), 1, 12)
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
			draw_string(f, Vector2(bx + col_xs[i], y + 38), vals[i], HORIZONTAL_ALIGNMENT_LEFT, 130, 20 if i == 7 else 15, c)
		y += 74.0

	_again_rect = Rect2(bx + bw * 0.5 - 224, by + bh - 86, 208, 52)
	_box_rect = Rect2(bx + bw * 0.5 + 16, by + bh - 86, 208, 52)

	GameDB.draw_pill(self, _again_rect, Color("#159e9a") if _hover_id == "again" else GameDB.COL_TEAL_PRIMARY, Color("#5eead4"), 1, 12)
	draw_string(GameDB.font_bold, Vector2(_again_rect.position.x, _again_rect.position.y + 32), "再来一局", HORIZONTAL_ALIGNMENT_CENTER, 208, 15, Color("#ffffff"))

	GameDB.draw_pill(self, _box_rect, Color("#243b4a") if _hover_id == "box" else GameDB.COL_SLATE_MID, Color("#3b586e"), 1, 12)
	draw_string(GameDB.font_bold, Vector2(_box_rect.position.x, _box_rect.position.y + 32), "返回主菜单", HORIZONTAL_ALIGNMENT_CENTER, 208, 15, Color("#f1f5f9"))
