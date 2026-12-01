class_name QuickGuideOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1 一页式病房生存守则（支持随时开启三步聚光灯引导 · 零括号冗余）

signal closed()
signal open_tutorial_requested()

var _close_rect: Rect2 = Rect2()
var _tut_rect: Rect2 = Rect2()
var _hover_id: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 235
	visible = false

func open_guide() -> void:
	visible = true
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := ""
		if _close_rect.has_point(event.position):
			h = "close"
		elif _tut_rect.has_point(event.position):
			h = "tut"
		if h != _hover_id:
			_hover_id = h
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var box := Rect2(200, 96, 1520, 888)
		if _tut_rect.has_point(event.position):
			Sfx.play_button()
			visible = false
			open_tutorial_requested.emit()
			return
		if _close_rect.has_point(event.position) or not box.has_point(event.position):
			Sfx.play_button()
			visible = false
			closed.emit()

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.09, 0.74), true)

	var box := Rect2(200, 96, 1520, 888)
	GameDB.draw_panel_pod(self, box, GameDB.COL_PORCELAIN, Color("#60A5FA"), 16, 24, 0.45, 2)

	var head := Rect2(box.position.x, box.position.y, box.size.x, 68)
	GameDB.draw_panel_pod(self, head, GameDB.COL_SLATE_DARK, Color("#2E3748"), 14, 0, 0.0, 1)
	draw_line(Vector2(box.position.x + 12, head.end.y), Vector2(box.end.x - 12, head.end.y), Color("#3B82B6"), 2.0)

	var tree_ic := GameDB.get_icon("res_expValue")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(box.position.x + 28, box.position.y + 18, 38, 30), false)
	draw_string(GameDB.font_bold, Vector2(box.position.x + 78, box.position.y + 43), "圣心医院 · 病房生存守则", HORIZONTAL_ALIGNMENT_LEFT, 720, 22, Color("#F8FAFC"))

	_tut_rect = Rect2(box.end.x - 296, box.position.y + 14, 162, 40)
	GameDB.draw_pill(self, _tut_rect, Color("#D97706") if _hover_id == "tut" else Color("#B45309"), Color("#FDE68A"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_tut_rect.position.x, _tut_rect.position.y + 26), "开启聚光灯引导", HORIZONTAL_ALIGNMENT_CENTER, 162, 14, Color("#FFFFFF"))

	_close_rect = Rect2(box.end.x - 122, box.position.y + 14, 96, 40)
	GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#242C3B"), Color("#93C5FD"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 26), "合上守则", HORIZONTAL_ALIGNMENT_CENTER, 96, 14, Color("#FFFFFF"))

	var cards := [
		{
			"num": "01",
			"title": "逃离条件：集满三项进度冲破封锁",
			"icons": ["route", "authority", "chaos", "karma"],
			"body": "单人模式下，你必须在第 10 天入夜前将【路线 12 格】【权限 7 格】【混乱 9 格】全部推满，逃出后按【因果力】评定 S / A / B / C 结局评级。双人模式下，任一晚三项进度全部推满即告终局，因果力更高者获胜。"
		},
		{
			"num": "02",
			"title": "白昼行动：探路、交谈与批量平复思绪",
			"icons": ["stamina", "card", "opp", "clue"],
			"body": "白天每轮可执行 2 次行动。点击地图上纯白发光的前线房间即可探路，接触院内话事人可自由选择花 1 机会、花 8 体力或熟络后花 3 信任交谈。点击右侧【平复思绪】可一次勾选任意张手牌批量换取体力。"
		},
		{
			"num": "03",
			"title": "金色八边形抵扣与个人绿蓝红牌叠",
			"icons": ["psy", "trust", "hazard", "seat"],
			"body": "出牌默认消耗琥珀色【体力】：右上角带金色八边形外框的【异能】标志可用 1 异能抵 2 体力，【信任】标志可用 1 信任抵 3 体力。打出的突发事件红牌计入你自己的个人红卡与终局算分，不会进入公共遗忘堆。"
		},
		{
			"num": "04",
			"title": "22:00 熄灯入夜：理智底线与夜间恢复",
			"icons": ["expValue", "sanity", "bond", "itemToken"],
			"body": "全员回床后进入夜晚：白天未用完的【机会】等额恢复【理智】，若理智跌至 0 将陷入心神失常，白天只能执行基础日常行动。随后按【实验价值 + 体质】恢复体力并发放各项夜间属性产出。"
		}
	]

	var gx := box.position.x + 28.0
	var gy := box.position.y + 90.0
	var cw := (box.size.x - 56.0 - 20.0) * 0.5
	var ch := 232.0

	for i in range(cards.size()):
		var c: Dictionary = cards[i]
		var rx := gx + float(i % 2) * (cw + 20.0)
		var ry := gy + float(i / 2) * (ch + 18.0)
		var cr := Rect2(rx, ry, cw, ch)
		GameDB.draw_panel_pod(self, cr, Color("#FFFFFF"), Color("#CBD5E1"), 12, 8, 0.10, 1)

		var badge_r := Rect2(rx + 18, ry + 16, 42, 32)
		GameDB.draw_pill(self, badge_r, Color("#286684"), Color.TRANSPARENT, 0, 8)
		draw_string(GameDB.font_num, Vector2(badge_r.position.x, badge_r.position.y + 23), String(c["num"]), HORIZONTAL_ALIGNMENT_CENTER, 42, 16, Color("#FFFFFF"))
		draw_string(GameDB.font_bold, Vector2(rx + 70, ry + 39), String(c["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 220, 17, GameDB.COL_INK)

		var ix := cr.end.x - 24.0
		var ic_list: Array = c["icons"]
		for k in range(ic_list.size() - 1, -1, -1):
			ix -= 28.0
			var tex := GameDB.get_res_icon(String(ic_list[k]))
			if tex != null:
				draw_texture_rect(tex, Rect2(ix, ry + 18, 26, 26), false)
			ix -= 6.0

		draw_line(Vector2(rx + 18, ry + 60), Vector2(cr.end.x - 18, ry + 60), Color("#E2E8F0"), 1.0)
		var tp := TextParagraph.new()
		tp.width = cw - 36.0
		tp.add_string(String(c["body"]), GameDB.font_sans, 14)
		tp.draw(get_canvas_item(), Vector2(rx + 18, ry + 74), GameDB.COL_TEXT)

	var leg_y := gy + ch * 2.0 + 38.0
	var leg_r := Rect2(gx, leg_y, box.size.x - 56.0, 246.0)
	GameDB.draw_panel_pod(self, leg_r, Color("#EDF1F6"), Color("#C4CDD8"), 12, 0, 0.0, 1)
	draw_string(GameDB.font_bold, Vector2(leg_r.position.x + 22, leg_r.position.y + 32), "牌面视觉符号图例", HORIZONTAL_ALIGNMENT_LEFT, 680, 17, GameDB.COL_INK)

	var shapes := [
		{
			"kind": "plate",
			"icon": "plate_stamina_gold",
			"title": "切角八边形 ＝ 费用与可抵扣标",
			"desc": "左上角金色或翠绿八边形为实际体力消耗，右上角同款金色八边形包裹的标志代表可用对应资源抵扣费用。"
		},
		{
			"kind": "attr",
			"icon": "res_psy",
			"title": "深色方盒 ＝ 每晚恢复产出",
			"desc": "深色金属盒包裹的图标代表永久提升该项属性，此后每晚熄灯都会自动获得对应资源。"
		},
		{
			"kind": "stock",
			"icon": "res_clue",
			"title": "浅底胶囊 ＝ 当场立即获得",
			"desc": "浅色胶囊包裹的图标代表打出后当场拿到手中、随时可支用的随身筹码。"
		},
		{
			"kind": "tag",
			"icon": "tag_truth",
			"title": "翡翠绿勾条 ＝ 条件已满足",
			"desc": "牌面前置条件达成时显示沉稳绿勾，未达成时才显示红色感叹号提示。"
		}
	]

	var sw := (leg_r.size.x - 44.0 - 36.0) / 4.0
	for j in range(shapes.size()):
		var sh: Dictionary = shapes[j]
		var sx := leg_r.position.x + 22.0 + float(j) * (sw + 12.0)
		var sy := leg_r.position.y + 52.0
		var sr := Rect2(sx, sy, sw, 174.0)
		GameDB.draw_panel_pod(self, sr, Color("#FFFFFF"), Color("#CBD5E1"), 10, 0, 0.0, 1)

		var ktype := String(sh["kind"])
		var ic_tex := GameDB.get_icon(String(sh["icon"]))
		if ktype == "attr":
			var abox := Rect2(sx + 16, sy + 16, 68, 38)
			GameDB.draw_pill(self, abox, Color("#1A2230"), Color("#60A5FA"), 1, 6)
			if ic_tex != null:
				draw_texture_rect(ic_tex, Rect2(sx + 24, sy + 23, 24, 24), false)
			draw_string(GameDB.font_num, Vector2(sx + 52, sy + 41), "+1", HORIZONTAL_ALIGNMENT_LEFT, 28, 15, Color("#F8FAFC"))
		else:
			if ic_tex != null:
				draw_texture_rect(ic_tex, Rect2(sx + 16, sy + 16, 40, 40), false)

		draw_string(GameDB.font_bold, Vector2(sx + 16, sy + 82), String(sh["title"]), HORIZONTAL_ALIGNMENT_LEFT, sw - 32, 14, GameDB.COL_INK)
		var stp := TextParagraph.new()
		stp.width = sw - 32.0
		stp.add_string(String(sh["desc"]), GameDB.font_sans, 13)
		stp.draw(get_canvas_item(), Vector2(sx + 16, sy + 96), GameDB.COL_TEXT)
