class_name DeckBoxView
extends Control

## 《白屋 · 逃离圣心医院》v2.0 主视觉标题画面与档案模式入口
## 采用全画幅圣心医院走廊主视觉 + 左侧磨砂深石板交互舱 + 渐进展开式卡包抽屉（彻底告别网页后台表单）

signal start_match_requested(mode: String, selected_chapters: Array, dual_role: bool)
signal open_codex_requested()
signal open_guide_requested()

var selected_mode: String = "solo"
var dual_role_mode: bool = false
var active_preset: String = "s1_standard"
var chapters_drawer_open: bool = false
var enabled_chapters: Dictionary = {}

var _mode_rects: Dictionary = {}
var _dual_rect: Rect2 = Rect2()
var _preset_rects: Dictionary = {}
var _drawer_toggle_rect: Rect2 = Rect2()
var _chap_rects: Dictionary = {}
var _start_rect: Rect2 = Rect2()
var _codex_rect: Rect2 = Rect2()
var _guide_rect: Rect2 = Rect2()
var _hover_id: String = ""
var _anim_t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_preset("s1_standard")

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_anim_t += delta
		queue_redraw()

func _apply_preset(preset: String) -> void:
	active_preset = preset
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
		elif _guide_rect.has_point(mpos): hid = "guide"
		elif _codex_rect.has_point(mpos): hid = "codex"
		elif _dual_rect.has_point(mpos): hid = "dual"
		elif _drawer_toggle_rect.has_point(mpos): hid = "drawer"
		else:
			for k in _mode_rects.keys():
				if _mode_rects[k].has_point(mpos): hid = "mode:" + String(k)
			for k in _preset_rects.keys():
				if _preset_rects[k].has_point(mpos): hid = "pre:" + String(k)
			if chapters_drawer_open:
				for k in _chap_rects.keys():
					if _chap_rects[k].has_point(mpos): hid = "ch:" + String(k)
		if hid != _hover_id:
			_hover_id = hid
			if not hid.is_empty():
				Sfx.play_card_hover(0.04)
			queue_redraw()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mpos: Vector2 = event.position
		if _start_rect.has_point(mpos):
			Sfx.play_stamp()
			start_match_requested.emit(selected_mode, get_selected_chapter_keys(), dual_role_mode)
			return
		if _guide_rect.has_point(mpos):
			Sfx.play_button()
			open_guide_requested.emit()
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
		if _drawer_toggle_rect.has_point(mpos):
			Sfx.play_button()
			chapters_drawer_open = not chapters_drawer_open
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
		if chapters_drawer_open:
			for k in _chap_rects.keys():
				if _chap_rects[k].has_point(mpos):
					Sfx.play_button()
					active_preset = "custom"
					enabled_chapters[k] = not bool(enabled_chapters.get(k, false))
					queue_redraw()
					return

func _draw() -> void:
	var w := size.x
	var h := size.y
	_mode_rects.clear()
	_preset_rects.clear()
	_chap_rects.clear()

	# 1. 全画幅圣心医院走廊主视觉（缓慢呼吸微缩放 + 左侧深石板渐晕衬底）
	draw_rect(Rect2(0, 0, w, h), Color("#081118"), true)
	var bg_tex := GameDB.get_title_art()
	if bg_tex != null:
		var zoom := 1.03 + 0.015 * sin(_anim_t * 0.45)
		var dw := w * zoom
		var dh := h * zoom
		var dx := (w - dw) * 0.5 + 38.0
		var dy := (h - dh) * 0.5
		draw_texture_rect(bg_tex, Rect2(dx, dy, dw, dh), false, Color(0.92, 0.96, 1.0, 0.92))

	# 左侧深石板多阶平滑遮罩，右侧保留通透的银色倒垂树雕塑走廊主视觉
	for step_i in range(28):
		var u := float(step_i) / 28.0
		var u_next := float(step_i + 1) / 28.0
		var x0 := u * 1160.0
		var bw := (u_next - u) * 1160.0 + 1.5
		var alpha := pow(1.0 - u, 1.45) * 0.94
		draw_rect(Rect2(x0, 0, bw, h), Color(0.04, 0.08, 0.12, alpha), true)
	draw_rect(Rect2(0, h - 96, w, 96), Color(0.03, 0.06, 0.09, 0.72), true)

	# 顶部流动临床心电脉冲装饰线
	var ecg_pts := PackedVector2Array()
	var scan_x := fmod(_anim_t * 240.0, 760.0)
	for ix in range(0, 720, 4):
		var fx := 76.0 + float(ix)
		var rel := float(ix) - scan_x
		var pulse := 0.0
		if absf(rel) < 28.0:
			pulse = sin(rel * 0.35) * exp(-absf(rel) * 0.08) * 14.0
		ecg_pts.append(Vector2(fx, 198.0 + pulse))
	draw_polyline(ecg_pts, Color(0.18, 0.84, 0.79, 0.45), 1.6, true)

	# 2. 左上方游戏主标题区
	var seal_tex := GameDB.get_icon("res_expValue")
	if seal_tex != null:
		draw_texture_rect(seal_tex, Rect2(76, 82, 64, 52), false)
	draw_string(GameDB.font_bold, Vector2(154, 122), "白屋 · 逃离圣心医院", HORIZONTAL_ALIGNMENT_LEFT, 680, 44, Color("#f8fafc"))
	draw_string(GameDB.font_sans, Vector2(156, 158), "第十夜封锁合拢之前，设法离开这座纯白的医院", HORIZONTAL_ALIGNMENT_LEFT, 680, 16, Color("#7dd3fc"))

	# 右上角病房守则与记忆图鉴
	_guide_rect = Rect2(w - 356, 40, 148, 44)
	_codex_rect = Rect2(w - 194, 40, 154, 44)
	var ghov := _hover_id == "guide"
	var chov_top := _hover_id == "codex"
	GameDB.draw_panel_pod(self, _guide_rect, Color("#138784") if ghov else Color(0.07, 0.14, 0.20, 0.88), Color("#5eead4"), 10, 10, 0.35, 1)
	draw_string(GameDB.font_bold, Vector2(_guide_rect.position.x, _guide_rect.position.y + 28), "病房生存守则", HORIZONTAL_ALIGNMENT_CENTER, _guide_rect.size.x, 14, Color("#ffffff"))

	GameDB.draw_panel_pod(self, _codex_rect, Color("#138784") if chov_top else Color(0.07, 0.14, 0.20, 0.88), Color("#5eead4"), 10, 10, 0.35, 1)
	draw_string(GameDB.font_bold, Vector2(_codex_rect.position.x, _codex_rect.position.y + 28), "记忆与人物图鉴", HORIZONTAL_ALIGNMENT_CENTER, _codex_rect.size.x, 14, Color("#ffffff"))

	# 3. 左侧模式选择舱
	var pod_x := 76.0
	var cy := 228.0
	draw_string(GameDB.font_bold, Vector2(pod_x + 4, cy), "选择模式", HORIZONTAL_ALIGNMENT_LEFT, 280, 16, Color("#94a3b8"))
	cy += 16.0

	var modes := [
		{"id": "solo", "icon": "route", "title": "单人模式", "sub": "独自在十天期限内集满路线、权限与混乱，冲破医院封锁"},
		{"id": "vs_ai", "icon": "psy", "title": "单人对抗 AI", "sub": "与同院另一名病患周旋，争夺院内人脉与逃生先机"},
		{"id": "pvp", "icon": "trust", "title": "双人对战", "sub": "双人同机轮流行动，在联手破局与私下博弈间决出胜负"}
	]

	var card_w := 648.0
	var card_h := 82.0
	for i in range(modes.size()):
		var m: Dictionary = modes[i]
		var mid := String(m["id"])
		var mr := Rect2(pod_x, cy, card_w, card_h)
		_mode_rects[mid] = mr
		var sel := selected_mode == mid
		var hov := _hover_id == ("mode:" + mid)
		var bg_c := Color(0.09, 0.32, 0.33, 0.92) if sel else (Color(0.11, 0.20, 0.27, 0.90) if hov else Color(0.07, 0.13, 0.18, 0.86))
		var bd_c := Color("#2dd4bf") if sel else (Color("#38bdf8") if hov else Color("#284052"))
		GameDB.draw_panel_pod(self, mr, bg_c, bd_c, 12, 12 if sel else 6, 0.35, 2 if sel else 1)
		if sel:
			GameDB.draw_pill(self, Rect2(mr.position.x + 8, mr.position.y + 14, 5, card_h - 28), Color("#5eead4"))

		var ic := GameDB.get_res_icon(String(m["icon"]))
		if ic != null:
			draw_texture_rect(ic, Rect2(mr.position.x + 24, mr.position.y + 23, 34, 34), false)
		draw_string(GameDB.font_bold, Vector2(mr.position.x + 72, mr.position.y + 34), String(m["title"]), HORIZONTAL_ALIGNMENT_LEFT, 240, 19, Color("#ffffff") if sel else Color("#e2e8f0"))
		draw_string(GameDB.font_sans, Vector2(mr.position.x + 72, mr.position.y + 59), String(m["sub"]), HORIZONTAL_ALIGNMENT_LEFT, card_w - 92, 13, Color("#99f6e4") if sel else Color("#94a3b8"))
		cy += card_h + 12.0

	# 双角色模式拨动开关条
	_dual_rect = Rect2(pod_x, cy + 4, card_w, 48)
	var dhov := _hover_id == "dual"
	GameDB.draw_panel_pod(self, _dual_rect, Color(0.08, 0.20, 0.26, 0.88) if dual_role_mode else Color(0.07, 0.12, 0.17, 0.84), Color("#2dd4bf") if (dual_role_mode or dhov) else Color("#263b4b"), 10, 0, 0.0, 1)
	var sw_track := Rect2(_dual_rect.position.x + 18, _dual_rect.position.y + 13, 42, 22)
	GameDB.draw_pill(self, sw_track, Color("#14b8a6") if dual_role_mode else Color("#334155"))
	draw_circle(Vector2(sw_track.position.x + (31.0 if dual_role_mode else 11.0), sw_track.get_center().y), 8.0, Color("#ffffff"))
	draw_string(GameDB.font_bold, Vector2(_dual_rect.position.x + 72, _dual_rect.position.y + 30), "双角色同行", HORIZONTAL_ALIGNMENT_LEFT, 120, 15, Color("#5eead4") if dual_role_mode else Color("#e2e8f0"))
	draw_string(GameDB.font_sans, Vector2(_dual_rect.position.x + 178, _dual_rect.position.y + 30), "同时扮演两名同伴，合并双方的能力与体质", HORIZONTAL_ALIGNMENT_LEFT, 456, 12, Color("#94a3b8"))
	cy += 68.0

	# 4. 记忆范围选择胶囊
	var active_cnt := _count_active_cards()
	draw_string(GameDB.font_bold, Vector2(pod_x + 4, cy + 14), "唤醒记忆范围（共 %d 张）" % active_cnt, HORIZONTAL_ALIGNMENT_LEFT, 320, 15, Color("#94a3b8"))

	_drawer_toggle_rect = Rect2(pod_x + card_w - 156, cy - 4, 156, 28)
	var d_tog_hov := _hover_id == "drawer"
	GameDB.draw_pill(self, _drawer_toggle_rect, Color("#1e3646") if not d_tog_hov else GameDB.COL_TEAL_PRIMARY, Color("#3b5c73"), 1, 6)
	draw_string(GameDB.font_bold, Vector2(_drawer_toggle_rect.position.x, _drawer_toggle_rect.position.y + 19), "收起记忆篇章 ▲" if chapters_drawer_open else "自选记忆篇章 ▼", HORIZONTAL_ALIGNMENT_CENTER, 156, 12, Color("#cbd5e1"))
	cy += 28.0

	var presets := [
		{"id": "s1_standard", "label": "圣心本篇 · 108张"},
		{"id": "base_only", "label": "医院日常 · 60张"},
		{"id": "full_148", "label": "完整记忆 · 148张"}
	]
	var pw := (card_w - 20.0) / 3.0
	for idx in range(presets.size()):
		var pr: Dictionary = presets[idx]
		var pid := String(pr["id"])
		var prect := Rect2(pod_x + float(idx) * (pw + 10.0), cy, pw, 42)
		_preset_rects[pid] = prect
		var psel := active_preset == pid
		var phov := _hover_id == ("pre:" + pid)
		GameDB.draw_panel_pod(self, prect, GameDB.COL_TEAL_PRIMARY if psel else (Color("#19303e") if phov else Color(0.07, 0.13, 0.18, 0.88)), Color("#5eead4") if psel else Color("#2b4456"), 8, 0, 0.0, 1)
		draw_string(GameDB.font_bold, Vector2(prect.position.x, prect.position.y + 26), String(pr["label"]), HORIZONTAL_ALIGNMENT_CENTER, pw, 13, Color("#ffffff") if psel else Color("#cbd5e1"))
	cy += 58.0

	# 5. 右侧渐进式记忆篇章抽屉
	if chapters_drawer_open:
		var dr := Rect2(764, 244, 620, 486)
		GameDB.draw_panel_pod(self, dr, Color(0.06, 0.11, 0.16, 0.94), Color("#2dd4bf"), 14, 18, 0.45, 1)
		draw_string(GameDB.font_bold, Vector2(dr.position.x + 22, dr.position.y + 34), "自选唤醒的记忆篇章", HORIZONTAL_ALIGNMENT_LEFT, 420, 16, Color("#f8fafc"))
		draw_string(GameDB.font_sans, Vector2(dr.position.x + 22, dr.position.y + 56), "60 张医院日常记忆始终包含在内，可自由勾选额外唤醒的篇章", HORIZONTAL_ALIGNMENT_LEFT, 540, 12, Color("#94a3b8"))
		var cw := (dr.size.x - 44.0 - 12.0) * 0.5
		var ch_h := 68.0
		for ci in range(GameDB.memory_chapters.size()):
			var ch: Dictionary = GameDB.memory_chapters[ci]
			var ckey := String(ch["key"])
			var on := bool(enabled_chapters.get(ckey, false))
			var rx := dr.position.x + 22.0 + float(ci % 2) * (cw + 12.0)
			var ry := dr.position.y + 74.0 + float(ci / 2) * (ch_h + 10.0)
			var cr := Rect2(rx, ry, cw, ch_h)
			_chap_rects[ckey] = cr
			var ch_hov := _hover_id == ("ch:" + ckey)
			GameDB.draw_panel_pod(self, cr, Color(0.09, 0.29, 0.30, 0.92) if on else (Color("#162836") if ch_hov else Color("#0e1b24")), Color("#2dd4bf") if on else Color("#283e4f"), 8, 0, 0.0, 1)
			var cbox := Rect2(rx + 14, ry + 15, 18, 18)
			GameDB.draw_pill(self, cbox, Color("#14b8a6") if on else Color("#1e293b"), Color("#5eead4") if on else Color("#64748b"), 1, 4)
			if on:
				draw_string(GameDB.font_bold, Vector2(cbox.position.x, cbox.position.y + 14), "✓", HORIZONTAL_ALIGNMENT_CENTER, 18, 12, Color("#ffffff"))
			draw_string(GameDB.font_bold, Vector2(rx + 40, ry + 29), String(ch["title"]), HORIZONTAL_ALIGNMENT_LEFT, cw - 52, 14, Color("#ffffff") if on else Color("#cbd5e1"))
			var gtag := "圣心本篇 · 8张" if String(ch["group"]) == "season1" else "深层记忆 · 10张"
			draw_string(GameDB.font_sans, Vector2(rx + 40, ry + 51), gtag, HORIZONTAL_ALIGNMENT_LEFT, cw - 52, 11, Color("#5eead4") if on else Color("#64748b"))

	# 6. 主启动大按钮
	_start_rect = Rect2(pod_x, 768, card_w, 64)
	var shov := _hover_id == "start"
	var pulse_glow := 0.85 + 0.15 * sin(_anim_t * 3.8)
	GameDB.draw_panel_pod(self, _start_rect, Color("#16a39e") if shov else Color("#118480"), Color(0.55, 0.98, 0.92, pulse_glow), 12, 18, 0.45, 2)
	draw_string(GameDB.font_bold, Vector2(_start_rect.position.x, _start_rect.position.y + 41), "苏醒 · 进入病房", HORIZONTAL_ALIGNMENT_CENTER, card_w, 22, Color("#ffffff"))

	draw_string(GameDB.font_sans, Vector2(76, h - 34), "手牌可直接拖向桌面使用   ·   右键或 ESC 取消当前瞄准", HORIZONTAL_ALIGNMENT_LEFT, 1200, 13, Color("#94a3b8"))
