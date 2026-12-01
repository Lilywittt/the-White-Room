class_name QuickGuideOverlay
extends Control

## 《白屋 · 逃离圣心医院》一页式临床视觉上手指南（零门槛图解核心循环与图标词性）

signal closed()

var _close_rect: Rect2 = Rect2()
var _hover_close: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 230
	visible = false

func open_guide() -> void:
	visible = true
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _close_rect.has_point(event.position)
		if h != _hover_close:
			_hover_close = h
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var box := Rect2(200, 96, 1520, 888)
		if _close_rect.has_point(event.position) or not box.has_point(event.position):
			Sfx.play_button()
			visible = false
			closed.emit()

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.07, 0.11, 0.72), true)

	var box := Rect2(200, 96, 1520, 888)
	GameDB.draw_panel_pod(self, box, GameDB.COL_PORCELAIN, Color("#2bb7b0"), 16, 24, 0.45, 2)

	# 顶部深石板档案头
	var head := Rect2(box.position.x, box.position.y, box.size.x, 68)
	GameDB.draw_panel_pod(self, head, GameDB.COL_SLATE_DARK, Color("#1f3647"), 14, 0, 0.0, 1)
	draw_line(Vector2(box.position.x + 12, head.end.y), Vector2(box.end.x - 12, head.end.y), Color("#2bb7b0"), 2.0)

	var tree_ic := GameDB.get_icon("res_expValue")
	if tree_ic != null:
		draw_texture_rect(tree_ic, Rect2(box.position.x + 28, box.position.y + 18, 38, 30), false)
	draw_string(GameDB.font_bold, Vector2(box.position.x + 78, box.position.y + 43), "圣心医院 · 病房生存守则", HORIZONTAL_ALIGNMENT_LEFT, 920, 22, Color("#f8fafc"))

	_close_rect = Rect2(box.end.x - 122, box.position.y + 14, 96, 40)
	GameDB.draw_pill(self, _close_rect, Color("#be344b") if _hover_close else Color("#1e3444"), Color("#5eead4"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 26), "合上守则", HORIZONTAL_ALIGNMENT_CENTER, 96, 14, Color("#ffffff"))

	var cards := [
		{
			"num": "01",
			"title": "逃离条件：集满三项进度冲破封锁",
			"icons": ["route", "authority", "chaos", "karma"],
			"body": "单人模式下，你必须在第 10 天入夜前将顶部的【路线 12 格】【权限 7 格】【混乱 9 格】全部推满，逃出后按【因果力】评定结局评级。人机或双人对战中，任一晚三项进度全部推满即告终局，因果力更高者胜出。"
		},
		{
			"num": "02",
			"title": "白昼行动：查房、交谈与唤醒记忆",
			"icons": ["stamina", "card", "opp", "clue"],
			"body": "白天每轮最多执行 2 次行动（做满 2 次可继续留在白昼，只做 1 次或点击右下角回床休息即结束今日）。将手牌向上拖到桌面即可使用，拖入右侧平复槽可弃牌恢复 1 点体力，也可从左侧直接拖出线索去探查房间、拖出机会去接触院内人物。"
		},
		{
			"num": "03",
			"title": "每晚恢复与费用抵扣",
			"icons": ["psy", "trust", "hazard", "seat"],
			"body": "左侧深色方框为每晚固定恢复的六项【属性】，右侧彩色图标为随身持有的筹码。使用卡牌默认消耗琥珀色【体力】：右上角带【异能】印记的记忆牌可用异能抵扣体力（默认 1 抵 2），带【信任】印记的牌可用信任度抵扣体力（默认 1 抵 3）。"
		},
		{
			"num": "04",
			"title": "22:00 熄灯入夜：理智底线与羁绊",
			"icons": ["expValue", "sanity", "bond", "itemToken"],
			"body": "全员回床后进入夜晚：白天未用完的【机会】会等额平复【理智】（理智一旦跌至 0 将陷入心神失常，白天只能执行基础日常行动），随后按【实验价值 + 体质】恢复体力并发放各项筹码。【羁绊】即使降为 0 仍可继续损耗，但会影响最终评分。"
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
		GameDB.draw_panel_pod(self, cr, Color("#ffffff"), Color("#cbd8e4"), 12, 8, 0.10, 1)

		var badge_r := Rect2(rx + 18, ry + 16, 42, 32)
		GameDB.draw_pill(self, badge_r, GameDB.COL_TEAL_PRIMARY, Color.TRANSPARENT, 0, 8)
		draw_string(GameDB.font_num, Vector2(badge_r.position.x, badge_r.position.y + 23), String(c["num"]), HORIZONTAL_ALIGNMENT_CENTER, 42, 16, Color("#ffffff"))
		draw_string(GameDB.font_bold, Vector2(rx + 70, ry + 39), String(c["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 220, 17, GameDB.COL_INK)

		var ix := cr.end.x - 24.0
		var ic_list: Array = c["icons"]
		for k in range(ic_list.size() - 1, -1, -1):
			ix -= 28.0
			var tex := GameDB.get_res_icon(String(ic_list[k]))
			if tex != null:
				draw_texture_rect(tex, Rect2(ix, ry + 18, 26, 26), false)
			ix -= 6.0

		draw_line(Vector2(rx + 18, ry + 60), Vector2(cr.end.x - 18, ry + 60), Color("#e2eaf0"), 1.0)
		var tp := TextParagraph.new()
		tp.width = cw - 36.0
		tp.add_string(String(c["body"]), GameDB.font_sans, 14)
		tp.draw(get_canvas_item(), Vector2(rx + 18, ry + 74), GameDB.COL_TEXT)

	var leg_y := gy + ch * 2.0 + 38.0
	var leg_r := Rect2(gx, leg_y, box.size.x - 56.0, 246.0)
	GameDB.draw_panel_pod(self, leg_r, Color("#eef4f8"), Color("#bfd0dc"), 12, 0, 0.0, 1)
	draw_string(GameDB.font_bold, Vector2(leg_r.position.x + 22, leg_r.position.y + 32), "牌面符号图例", HORIZONTAL_ALIGNMENT_LEFT, 680, 17, GameDB.COL_INK)

	var shapes := [
		{
			"kind": "plate",
			"icon": "plate_stamina_gold",
			"title": "八角徽章 ＝ 体力消耗",
			"desc": "金色代表原价体力消耗，绿色代表受到身份或器物减免后的实际体力消耗。"
		},
		{
			"kind": "attr",
			"icon": "res_psy",
			"title": "深色方盒 ＝ 每晚恢复",
			"desc": "深色方框包裹的图标代表永久提升该项属性，此后每晚熄灯都会自动获得对应资源。"
		},
		{
			"kind": "stock",
			"icon": "res_clue",
			"title": "彩色图标 ＝ 当场获得",
			"desc": "柔和底色的彩色图标代表使用后立刻拿到手中、随时可以支用的随身筹码。"
		},
		{
			"kind": "tag",
			"icon": "tag_truth",
			"title": "圆形印记 ＝ 记忆类别",
			"desc": "印在卡牌右上角的圆形印记代表所属类别，用于满足前置条件与达成院内里程碑。"
		}
	]

	var sw := (leg_r.size.x - 44.0 - 36.0) / 4.0
	for j in range(shapes.size()):
		var sh: Dictionary = shapes[j]
		var sx := leg_r.position.x + 22.0 + float(j) * (sw + 12.0)
		var sy := leg_r.position.y + 52.0
		var sr := Rect2(sx, sy, sw, 174.0)
		GameDB.draw_panel_pod(self, sr, Color("#ffffff"), Color("#cbd8e4"), 10, 0, 0.0, 1)

		var ktype := String(sh["kind"])
		var ic_tex := GameDB.get_icon(String(sh["icon"]))
		if ktype == "attr":
			var abox := Rect2(sx + 16, sy + 16, 68, 38)
			GameDB.draw_pill(self, abox, Color("#13222d"), Color("#38566b"), 1, 6)
			if ic_tex != null:
				draw_texture_rect(ic_tex, Rect2(sx + 24, sy + 23, 24, 24), false)
			draw_string(GameDB.font_num, Vector2(sx + 52, sy + 41), "+1", HORIZONTAL_ALIGNMENT_LEFT, 28, 15, Color("#f8fafc"))
		else:
			if ic_tex != null:
				draw_texture_rect(ic_tex, Rect2(sx + 16, sy + 16, 40, 40), false)

		draw_string(GameDB.font_bold, Vector2(sx + 16, sy + 82), String(sh["title"]), HORIZONTAL_ALIGNMENT_LEFT, sw - 32, 14, GameDB.COL_INK)
		var stp := TextParagraph.new()
		stp.width = sw - 32.0
		stp.add_string(String(sh["desc"]), GameDB.font_sans, 13)
		stp.draw(get_canvas_item(), Vector2(sx + 16, sy + 96), GameDB.COL_TEXT)
