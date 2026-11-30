class_name DeckBoxView
extends Control

## 《白屋 · 逃离圣心医院》临床档案牌盒主菜单与模块化卡包配置界面

signal start_match_requested(mode: String, selected_chapters: Array, dual_role: bool)
signal open_codex_requested()

var selected_mode: String = "solo"
var dual_role_mode: bool = false
var enabled_chapters: Dictionary = {}

var _mode_rects: Dictionary = {}
var _dual_rect: Rect2 = Rect2()
var _preset_rects: Dictionary = {}
var _chap_rects: Dictionary = {}
var _start_rect: Rect2 = Rect2()
var _codex_rect: Rect2 = Rect2()
var _hover_id: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_preset("s1_standard")

func _apply_preset(preset: String) -> void:
	enabled_chapters.clear()
	for ch in GameDB.memory_chapters:
		var k := String(ch["key"])
		var grp := String(ch["group"])
		match preset:
			"base_only":
				enabled_chapters[k] = false
			"s1_standard":
				enabled_chapters[k] = (grp == "season1")
			"full_148":
				enabled_chapters[k] = true
	queue_redraw()

func get_selected_chapter_keys() -> Array:
	var out: Array = []
	for ch in GameDB.memory_chapters:
		var k := String(ch["key"])
		if bool(enabled_chapters.get(k, false)):
			out.append(k)
	return out

func _count_active_cards() -> int:
	var sel := get_selected_chapter_keys()
	var total := 0
	for c in GameDB.cards_list:
		if String(c.get("pack", "base")) == "base":
			total += 1
		elif sel.has(String(c.get("storyEpisode", ""))):
			total += 1
	return total

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var hid := ""
		if _start_rect.has_point(mpos): hid = "start"
		elif _codex_rect.has_point(mpos): hid = "codex"
		elif _dual_rect.has_point(mpos): hid = "dual"
		else:
			for k in _mode_rects.keys():
				if _mode_rects[k].has_point(mpos): hid = "mode:" + k
			for k in _preset_rects.keys():
				if _preset_rects[k].has_point(mpos): hid = "pre:" + k
			for k in _chap_rects.keys():
				if _chap_rects[k].has_point(mpos): hid = "ch:" + k
		if hid != _hover_id:
			_hover_id = hid
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _start_rect.has_point(mpos):
			Sfx.play_stamp()
			start_match_requested.emit(selected_mode, get_selected_chapter_keys(), dual_role_mode)
			return
		if _codex_rect.has_point(mpos):
			Sfx.play_button()
			open_codex_requested.emit()
			return
		if _dual_rect.has_point(mpos):
			Sfx.play_button()
			dual_role_mode = not dual_role_mode
			queue_redraw()
			return
		for k in _mode_rects.keys():
			if _mode_rects[k].has_point(mpos):
				Sfx.play_button()
				selected_mode = String(k)
				queue_redraw()
				return
		for k in _preset_rects.keys():
			if _preset_rects[k].has_point(mpos):
				Sfx.play_button()
				_apply_preset(String(k))
				return
		for k in _chap_rects.keys():
			if _chap_rects[k].has_point(mpos):
				Sfx.play_button()
				enabled_chapters[k] = not bool(enabled_chapters.get(k, false))
				queue_redraw()
				return

func _draw() -> void:
	var w := size.x
	var h := size.y
	_mode_rects.clear()
	_preset_rects.clear()
	_chap_rects.clear()

	# 全屏深石板圣心医院建筑测绘底幕（避免透出空置 0 值底盘）
	draw_rect(Rect2(0, 0, w, h), Color("#0e1a24"), true)
	var grid_col := Color(0.32, 0.52, 0.64, 0.10)
	var gx := 0.0
	while gx <= w:
		draw_line(Vector2(gx, 0), Vector2(gx, h), grid_col, 1.0)
		gx += 48.0
	var gy := 0.0
	while gy <= h:
		draw_line(Vector2(0, gy), Vector2(w, gy), grid_col, 1.0)
		gy += 48.0
	draw_circle(Vector2(w * 0.5, h * 0.5), 560.0, Color(0.08, 0.42, 0.44, 0.10))

	var box_w := 1180.0
	var box_h := 820.0
	var bx := (w - box_w) * 0.5
	var by := (h - box_h) * 0.5
	var main_r := Rect2(bx, by, box_w, box_h)

	draw_rect(Rect2(bx + 8, by + 12, box_w, box_h), Color(0.03, 0.06, 0.09, 0.32), true)
	draw_rect(main_r, GameDB.COL_PORCELAIN, true)
	draw_rect(main_r, Color("#2b4354"), false, 2.0)

	# 顶部深石板档案铭牌
	draw_rect(Rect2(bx, by, box_w, 118), GameDB.COL_SLATE_DARK, true)
	draw_line(Vector2(bx, by + 118), Vector2(bx + box_w, by + 118), Color("#2bb7b0"), 3.0)

	var tree_tex := GameDB.get_icon("res_expValue")
	if tree_tex != null:
		draw_texture_rect(tree_tex, Rect2(bx + 36, by + 28, 58, 46), false)

	draw_string(GameDB.font_bold, Vector2(bx + 112, by + 56), "白屋 · 逃离圣心医院", HORIZONTAL_ALIGNMENT_LEFT, 680, 34, Color("#f8fafc"))
	draw_string(GameDB.font_sans, Vector2(bx + 114, by + 88), "改编自原创科幻悬疑长篇小说《苍白有瑕的囚笼》第一卷  |  Godot 4 策略卡牌实体牌桌版", HORIZONTAL_ALIGNMENT_LEFT, 780, 15, Color("#7dd3fc"))

	_codex_rect = Rect2(bx + box_w - 188, by + 34, 152, 46)
	var codex_hov := _hover_id == "codex"
	draw_rect(_codex_rect, GameDB.COL_TEAL_PRIMARY if codex_hov else Color("#19303e"), true)
	draw_rect(_codex_rect, Color("#5eead4"), false, 1.4)
	draw_string(GameDB.font_bold, Vector2(_codex_rect.position.x + 24, _codex_rect.position.y + 30), "全卡池与图标图鉴", HORIZONTAL_ALIGNMENT_LEFT, 120, 14, Color("#ffffff"))

	var cy := by + 144.0

	# 第一区：对局模式三选一
	draw_string(GameDB.font_bold, Vector2(bx + 36, cy + 16), "一、选择对局模式", HORIZONTAL_ALIGNMENT_LEFT, 280, 17, GameDB.COL_INK)
	cy += 30.0

	var modes := [
		{"id": "solo", "title": "单人模式", "desc": "10 天内在圣心医院推满路线、权限与混乱三条进度条即可逃离，按终局总分评定 S / A / B / C 级"},
		{"id": "vs_ai", "title": "单人对抗 AI", "desc": "单人与智能对手同桌对战，完整包含轮抽留牌、抢占话事人常驻席位、争夺里程碑与终局奖项"},
		{"id": "pvp", "title": "双人对战", "desc": "两名玩家同机轮流操作，围绕兄妹信任、医院房间与终局奖项展开完整双人对战"}
	]
	var mw := (box_w - 96.0) / 3.0
	for i in range(3):
		var m: Dictionary = modes[i]
		var mid := String(m["id"])
		var mr := Rect2(bx + 36.0 + float(i) * (mw + 12.0), cy, mw, 116)
		_mode_rects[mid] = mr
		var sel := selected_mode == mid
		var hov := _hover_id == ("mode:" + mid)
		draw_rect(mr, Color("#e4f5f4") if sel else (Color("#eef4f8") if hov else Color("#ffffff")), true)
		draw_rect(mr, GameDB.COL_TEAL_PRIMARY if sel else Color("#bccbd8"), false, 2.4 if sel else 1.2)
		if sel:
			draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, 5), GameDB.COL_TEAL_PRIMARY, true)
		draw_string(GameDB.font_bold, Vector2(mr.position.x + 16, mr.position.y + 32), String(m["title"]), HORIZONTAL_ALIGNMENT_LEFT, mw - 32, 18, GameDB.COL_INK)
		var tp := TextParagraph.new()
		tp.width = mw - 32.0
		tp.add_string(String(m["desc"]), GameDB.font_sans, 13)
		tp.draw(get_canvas_item(), Vector2(mr.position.x + 16, mr.position.y + 44), GameDB.COL_TEXT)

	cy += 134.0

	# 双角色合流开关
	_dual_rect = Rect2(bx + 36, cy, box_w - 72, 46)
	draw_rect(_dual_rect, Color("#e8f4f6") if dual_role_mode else Color("#ffffff"), true)
	draw_rect(_dual_rect, GameDB.COL_TEAL_PRIMARY if dual_role_mode else Color("#c5d3de"), false, 1.4)
	var cb_r := Rect2(_dual_rect.position.x + 16, _dual_rect.position.y + 13, 20, 20)
	draw_rect(cb_r, GameDB.COL_TEAL_PRIMARY if dual_role_mode else Color("#ffffff"), true)
	draw_rect(cb_r, GameDB.COL_TEAL_PRIMARY if dual_role_mode else Color("#94a3b8"), false, 1.5)
	if dual_role_mode:
		draw_string(GameDB.font_bold, Vector2(cb_r.position.x, cb_r.position.y + 16), "✓", HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Color("#ffffff"))
	draw_string(GameDB.font_bold, Vector2(_dual_rect.position.x + 44, _dual_rect.position.y + 29), "启用「双角色模式」", HORIZONTAL_ALIGNMENT_LEFT, 240, 15, GameDB.COL_TEAL_PRIMARY if dual_role_mode else GameDB.COL_INK)
	draw_string(GameDB.font_sans, Vector2(_dual_rect.position.x + 236, _dual_rect.position.y + 29), "每位玩家开局选 2 名角色叠加被动与技能（起始理智取平均值，起始体力相加减 42）", HORIZONTAL_ALIGNMENT_LEFT, 840, 13, GameDB.COL_MUTED)

	cy += 66.0

	# 第二区：模块化牌盒组装（60 基础包 + 10 个章节/外传记忆包 = 148 张）
	var active_cards := _count_active_cards()
	draw_string(GameDB.font_bold, Vector2(bx + 36, cy + 18), "二、牌盒卡包勾选组装（通用基础牌包 60 张已常驻，当前牌库共 %d 张）" % active_cards, HORIZONTAL_ALIGNMENT_LEFT, 680, 17, GameDB.COL_INK)

	var presets := [
		{"id": "base_only", "label": "仅基础包 (60张)"},
		{"id": "s1_standard", "label": "第一卷标准牌盒 (108张)"},
		{"id": "full_148", "label": "全集典藏牌盒 (148张)"}
	]
	var px_btn := bx + box_w - 36.0
	for i in range(presets.size() - 1, -1, -1):
		var pr: Dictionary = presets[i]
		var pid := String(pr["id"])
		var pw := 156.0
		px_btn -= pw
		var prect := Rect2(px_btn, cy - 4, pw, 32)
		_preset_rects[pid] = prect
		var phov := _hover_id == ("pre:" + pid)
		draw_rect(prect, GameDB.COL_TEAL_PRIMARY if phov else Color("#192c38"), true)
		var lbl := String(pr["label"])
		var lsz := GameDB.font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		draw_string(GameDB.font_bold, Vector2(prect.position.x + (pw - lsz.x) * 0.5, prect.position.y + 21), lbl, HORIZONTAL_ALIGNMENT_LEFT, pw, 12, Color("#ffffff"))
		px_btn -= 8.0

	cy += 38.0

	var cols := 5
	var cw := (box_w - 72.0 - 12.0 * 4.0) / 5.0
	var ch_h := 68.0
	for idx in range(GameDB.memory_chapters.size()):
		var ch: Dictionary = GameDB.memory_chapters[idx]
		var ckey := String(ch["key"])
		var ctitle := String(ch["title"])
		var grp := String(ch["group"])
		var on := bool(enabled_chapters.get(ckey, false))
		var rx := bx + 36.0 + float(idx % cols) * (cw + 12.0)
		var ry := cy + float(idx / cols) * (ch_h + 12.0)
		var cr := Rect2(rx, ry, cw, ch_h)
		_chap_rects[ckey] = cr
		var chov := _hover_id == ("ch:" + ckey)
		draw_rect(cr, Color("#e6f6f5") if on else (Color("#f1f5f9") if chov else Color("#ffffff")), true)
		draw_rect(cr, GameDB.COL_TEAL_PRIMARY if on else Color("#cbd5e1"), false, 1.8 if on else 1.0)
		var grp_tag := "第一卷记忆包 · 8张" if grp == "season1" else "外传与旧稿扩充 · 10张"
		var cbox := Rect2(cr.position.x + 12, cr.position.y + 13, 16, 16)
		draw_rect(cbox, GameDB.COL_TEAL_PRIMARY if on else Color("#ffffff"), true)
		draw_rect(cbox, GameDB.COL_TEAL_PRIMARY if on else Color("#94a3b8"), false, 1.4)
		if on:
			draw_string(GameDB.font_bold, Vector2(cbox.position.x, cbox.position.y + 13), "✓", HORIZONTAL_ALIGNMENT_CENTER, 16, 12, Color("#ffffff"))
		draw_string(GameDB.font_bold, Vector2(cr.position.x + 34, cr.position.y + 27), ctitle, HORIZONTAL_ALIGNMENT_LEFT, cw - 42, 13, GameDB.COL_INK if on else GameDB.COL_MUTED)
		draw_string(GameDB.font_sans, Vector2(cr.position.x + 12, cr.position.y + 50), grp_tag, HORIZONTAL_ALIGNMENT_LEFT, cw - 20, 11, GameDB.COL_TEAL_PRIMARY if on else Color("#94a3b8"))

	# 底部醒目开局大按钮
	_start_rect = Rect2(bx + (box_w - 380.0) * 0.5, by + box_h - 86.0, 380.0, 58.0)
	var shov := _hover_id == "start"
	draw_rect(_start_rect, Color("#159e9a") if shov else GameDB.COL_TEAL_PRIMARY, true)
	draw_rect(_start_rect, Color("#99f6e4"), false, 2.0)
	var st_lbl := "进入圣心医院 · 开始开局轮抽"
	var st_w := GameDB.font_bold.get_string_size(st_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, 19).x
	draw_string(GameDB.font_bold, Vector2(_start_rect.position.x + (_start_rect.size.x - st_w) * 0.5, _start_rect.position.y + 37), st_lbl, HORIZONTAL_ALIGNMENT_LEFT, 360, 19, Color("#ffffff"))
