class_name CodexOverlay
extends Control

## 《白屋 · 逃离圣心医院》v2.1.1 实体卡牌与八角色立绘图鉴画廊
## 1. 丝滑打开/收起动效 + 翻页错峰波浪入场
## 2. 支持 8 类平实筛选 + 5 维快捷排序（默认 / 牌标 / 费用 / 类型 / 因果力）
## 3. 点击任意卡牌展开【原画与故事档案展台】（高清立绘/插画 + 实体牌面 + 原著台词全文 + 上下翻阅）

signal closed()

const PhysicalCardScript := preload("res://scripts/ui/cards/physical_card.gd")
const PER_PAGE := 12

var filter_key: String = "all"
var sort_key: String = "default" # "default" | "tag" | "cost" | "type" | "vp"
var sort_reversed: bool = false
var page_index: int = 0

var _filtered_items: Array = []
var _card_container: Control
var _spawned_cards: Array = []
var _filter_rects: Dictionary = {}
var _sort_rects: Dictionary = {}
var _close_rect: Rect2 = Rect2()
var _prev_rect: Rect2 = Rect2()
var _next_rect: Rect2 = Rect2()
var _hover_id: String = ""

var _showcase_index: int = -1
var _showcase_layer: Control = null
var _showcase_card: Control = null
var _sc_prev_rect: Rect2 = Rect2()
var _sc_next_rect: Rect2 = Rect2()
var _sc_close_rect: Rect2 = Rect2()
var _sc_anim_t: float = 0.0
var _closing: bool = false
var _panel_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pivot_offset = Vector2(960.0, 540.0)
	z_index = 220

	_card_container = Control.new()
	_card_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card_container.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_card_container)

	_showcase_layer = Control.new()
	_showcase_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_showcase_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase_layer.z_index = 80
	_showcase_layer.visible = false
	_showcase_layer.draw.connect(_draw_showcase_layer)
	add_child(_showcase_layer)

	set_process(true)
	_rebuild_list()


func _process(delta: float) -> void:
	if visible and _showcase_index >= 0:
		_sc_anim_t += delta
		_showcase_layer.queue_redraw()


func open_codex() -> void:
	_closing = false
	_close_showcase(false)
	visible = true
	page_index = 0
	pivot_offset = (size if size.x > 400.0 else Vector2(1920.0, 1080.0)) * 0.5
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	if DisplayServer.get_name() == "headless":
		scale = Vector2.ONE
		modulate = Color.WHITE
	else:
		scale = Vector2(0.96, 0.96)
		modulate = Color(1, 1, 1, 0.0)
		_panel_tween = create_tween()
		_panel_tween.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_panel_tween.parallel().tween_property(self, "modulate:a", 1.0, 0.16)
	_rebuild_list()
	_rebuild_page_cards(true)
	queue_redraw()


func close_codex() -> void:
	if not visible or _closing:
		return
	_closing = true
	_close_showcase(false)
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	if DisplayServer.get_name() == "headless":
		_clear_page_cards()
		visible = false
		_closing = false
		closed.emit()
		return
	_panel_tween = create_tween()
	_panel_tween.tween_property(self, "scale", Vector2(0.96, 0.96), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_panel_tween.parallel().tween_property(self, "modulate:a", 0.0, 0.14)
	_panel_tween.tween_callback(func():
		_clear_page_cards()
		visible = false
		_closing = false
		scale = Vector2.ONE
		modulate = Color.WHITE
		closed.emit()
	)


func _rebuild_list() -> void:
	_filtered_items.clear()
	if filter_key == "roles":
		for r in GameDB.roles_list:
			_filtered_items.append({"kind": "role", "data": r})
		for t in GameDB.talents_list:
			_filtered_items.append({"kind": "talent", "data": t})
	else:
		for c in GameDB.cards_list:
			var ok := false
			match filter_key:
				"all": ok = true
				"base": ok = String(c.get("pack", "")) == "base"
				"s1": ok = String(c.get("pack", "")) == "memory" and String(c.get("storyEpisode", "")).begins_with("Episode")
				"exp": ok = String(c.get("pack", "")) == "memory" and not String(c.get("storyEpisode", "")).begins_with("Episode")
				"green", "blue", "red": ok = String(c.get("type", "")) == filter_key
			if ok:
				_filtered_items.append({"kind": "card", "data": c})

	if sort_key != "default" and _filtered_items.size() > 1:
		_filtered_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var da: Dictionary = a["data"]
			var db_d: Dictionary = b["data"]
			match sort_key:
				"tag":
					var ta := _primary_tag_idx(da)
					var tb := _primary_tag_idx(db_d)
					if ta != tb:
						return (ta > tb) if sort_reversed else (ta < tb)
					return int(da.get("cost", 0)) < int(db_d.get("cost", 0))
				"cost":
					var ca := int(da.get("cost", da.get("startingStamina", 0)))
					var cb := int(db_d.get("cost", db_d.get("startingStamina", 0)))
					if ca != cb:
						return (ca > cb) if sort_reversed else (ca < cb)
					return String(da.get("id", "")) < String(db_d.get("id", ""))
				"type":
					var tya := _type_idx(String(a["kind"]), String(da.get("type", "")))
					var tyb := _type_idx(String(b["kind"]), String(db_d.get("type", "")))
					if tya != tyb:
						return (tya > tyb) if sort_reversed else (tya < tyb)
					return int(da.get("cost", 0)) < int(db_d.get("cost", 0))
				"vp":
					var va := PhysicalCardScript.calc_dict_vp_sort_weight(da)
					var vb := PhysicalCardScript.calc_dict_vp_sort_weight(db_d)
					if va != vb:
						return (va < vb) if sort_reversed else (va > vb)
					return int(da.get("cost", 0)) > int(db_d.get("cost", 0))
			return false
		)


func _primary_tag_idx(d: Dictionary) -> int:
	for t in d.get("tags", []):
		var ts := String(t)
		if ts != "event":
			var idx := GameDB.TAG_ORDER.find(ts)
			return idx if idx >= 0 else 98
	return 99


func _type_idx(kind: String, ctype: String) -> int:
	if kind == "role":
		return 3
	if kind == "talent":
		return 4
	match ctype:
		"green": return 0
		"blue": return 1
		"red": return 2
	return 5


func _clear_page_cards() -> void:
	if _card_container == null:
		return
	for c in _spawned_cards:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_spawned_cards.clear()


func _rebuild_page_cards(animate_wave: bool = false) -> void:
	_clear_page_cards()
	if not visible or _card_container == null:
		return
	_card_container.visible = (_showcase_index < 0)
	if _showcase_index >= 0:
		return

	var start_i := page_index * PER_PAGE
	var end_i := mini(_filtered_items.size(), start_i + PER_PAGE)
	var cols := 6
	var sc := 1.02
	var cw := 188.0 * sc
	var ch := 268.0 * sc
	var gap_x := 36.0
	var gap_y := 28.0
	var tot_w := float(cols) * cw + float(cols - 1) * gap_x
	var sx := (1920.0 - tot_w) * 0.5
	var sy := 162.0
	var headless := DisplayServer.get_name() == "headless"

	for idx in range(start_i, end_i):
		var local_i := idx - start_i
		var entry: Dictionary = _filtered_items[idx]
		var kind := String(entry["kind"])
		var d: Dictionary = entry["data"]
		var pc := PhysicalCardScript.new()
		match kind:
			"role":
				pc.setup_role_card(d, false)
			"talent":
				pc.setup_talent_card(d, false)
			_:
				pc.setup_card(d, {"playable": true, "show_quote": false})
		pc.scale = Vector2(sc, sc)
		var rest_pos := Vector2(
			sx + float(local_i % cols) * (cw + gap_x) + (cw - 188.0) * 0.5,
			sy + float(local_i / cols) * (ch + gap_y)
		)
		if animate_wave and not headless:
			pc.position = rest_pos + Vector2(0.0, 22.0)
			pc.modulate = Color(1, 1, 1, 0.0)
			var tw_in := pc.create_tween()
			tw_in.tween_interval(float(local_i) * 0.020)
			tw_in.tween_property(pc, "position", rest_pos, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw_in.parallel().tween_property(pc, "modulate:a", 1.0, 0.15)
		else:
			pc.position = rest_pos

		pc.z_index = 5
		var cap_idx := idx
		pc.card_pressed.connect(func(_cid: String):
			Sfx.play_button()
			_open_showcase(cap_idx)
		)
		pc.card_hovered.connect(func(_cid: String, hov: bool):
			if not is_instance_valid(pc):
				return
			pc.z_index = 50 if hov else 5
			if pc.get_card_kind() == "card":
				pc.set_state_info({"playable": true, "show_quote": hov})
			var tw := pc.create_tween()
			var tgt := sc * 1.14 if hov else sc
			tw.tween_property(pc, "scale", Vector2(tgt, tgt), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		_card_container.add_child(pc)
		_spawned_cards.append(pc)


# ==================== 原画与故事档案展台 ====================

func _open_showcase(idx: int) -> void:
	if idx < 0 or idx >= _filtered_items.size():
		return
	_showcase_index = idx
	if _card_container != null:
		_card_container.visible = false
	_showcase_layer.visible = true
	_rebuild_showcase_card()
	if DisplayServer.get_name() != "headless":
		_showcase_layer.modulate = Color(1, 1, 1, 0.0)
		var tw := create_tween()
		tw.tween_property(_showcase_layer, "modulate:a", 1.0, 0.16)
	_showcase_layer.queue_redraw()
	queue_redraw()


func _close_showcase(rebuild_grid: bool = true) -> void:
	_showcase_index = -1
	if _showcase_card != null and is_instance_valid(_showcase_card):
		_showcase_card.queue_free()
	_showcase_card = null
	if _showcase_layer != null:
		_showcase_layer.visible = false
	if rebuild_grid and visible:
		if _card_container != null:
			_card_container.visible = true
		_rebuild_page_cards(false)
		queue_redraw()


func _rebuild_showcase_card() -> void:
	if _showcase_card != null and is_instance_valid(_showcase_card):
		_showcase_card.queue_free()
	_showcase_card = null
	if _showcase_index < 0 or _showcase_index >= _filtered_items.size():
		return
	var entry: Dictionary = _filtered_items[_showcase_index]
	var kind := String(entry["kind"])
	var d: Dictionary = entry["data"]
	var pc := PhysicalCardScript.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match kind:
		"role":
			pc.setup_role_card(d, false)
		"talent":
			pc.setup_talent_card(d, false)
		_:
			pc.setup_card(d, {"playable": true, "show_quote": false})
	pc.pivot_offset = Vector2.ZERO
	pc.scale = Vector2(1.34, 1.34)
	pc.position = Vector2(684.0, 344.0)
	_showcase_layer.add_child(pc)
	_showcase_card = pc


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Sfx.play_button()
		if _showcase_index >= 0:
			_close_showcase(true)
		else:
			close_codex()


func _gui_input(event: InputEvent) -> void:
	if _closing:
		return
	if _showcase_index >= 0:
		_handle_showcase_input(event)
		return

	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _close_rect.has_point(mpos):
			h = "close"
		elif _prev_rect.has_point(mpos):
			h = "prev"
		elif _next_rect.has_point(mpos):
			h = "next"
		else:
			for k in _filter_rects.keys():
				if (_filter_rects[k] as Rect2).has_point(mpos):
					h = "f:" + String(k)
					break
			if h == "":
				for sk in _sort_rects.keys():
					if (_sort_rects[sk] as Rect2).has_point(mpos):
						h = "s:" + String(sk)
						break
		if h != _hover_id:
			_hover_id = h
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Sfx.play_button()
			close_codex()
			return
		var max_p := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and page_index < max_p:
			Sfx.play_card_hover()
			page_index += 1
			_rebuild_page_cards(false)
			queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and page_index > 0:
			Sfx.play_card_hover()
			page_index -= 1
			_rebuild_page_cards(false)
			queue_redraw()
			return

		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position
		if _close_rect.has_point(mpos):
			Sfx.play_button()
			close_codex()
			return
		if _prev_rect.has_point(mpos) and page_index > 0:
			Sfx.play_card_hover()
			page_index -= 1
			_rebuild_page_cards(false)
			queue_redraw()
			return
		if _next_rect.has_point(mpos) and page_index < max_p:
			Sfx.play_card_hover()
			page_index += 1
			_rebuild_page_cards(false)
			queue_redraw()
			return
		for k in _filter_rects.keys():
			if (_filter_rects[k] as Rect2).has_point(mpos):
				Sfx.play_button()
				filter_key = String(k)
				page_index = 0
				_rebuild_list()
				_rebuild_page_cards(true)
				queue_redraw()
				return
		for sk in _sort_rects.keys():
			if (_sort_rects[sk] as Rect2).has_point(mpos):
				Sfx.play_card_hover(0.06)
				var clicked_s := String(sk)
				if clicked_s == "default":
					sort_key = "default"
					sort_reversed = false
				elif sort_key == clicked_s:
					sort_reversed = not sort_reversed
				else:
					sort_key = clicked_s
					sort_reversed = false
				page_index = 0
				_rebuild_list()
				_rebuild_page_cards(true)
				queue_redraw()
				return


func _handle_showcase_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = event.position
		var h := ""
		if _sc_close_rect.has_point(mpos):
			h = "sc_close"
		elif _sc_prev_rect.has_point(mpos):
			h = "sc_prev"
		elif _sc_next_rect.has_point(mpos):
			h = "sc_next"
		if h != _hover_id:
			_hover_id = h
			_showcase_layer.queue_redraw()
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			Sfx.play_button()
			_close_showcase(true)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and _showcase_index + 1 < _filtered_items.size():
			Sfx.play_card_hover()
			_showcase_index += 1
			page_index = _showcase_index / PER_PAGE
			_rebuild_showcase_card()
			_showcase_layer.queue_redraw()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and _showcase_index > 0:
			Sfx.play_card_hover()
			_showcase_index -= 1
			page_index = _showcase_index / PER_PAGE
			_rebuild_showcase_card()
			_showcase_layer.queue_redraw()
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var mpos: Vector2 = event.position
		var modal_r := Rect2(180.0, 148.0, 1560.0, 796.0)
		if _sc_close_rect.has_point(mpos) or not modal_r.has_point(mpos):
			Sfx.play_button()
			_close_showcase(true)
			return
		if _sc_prev_rect.has_point(mpos) and _showcase_index > 0:
			Sfx.play_card_hover()
			_showcase_index -= 1
			page_index = _showcase_index / PER_PAGE
			_rebuild_showcase_card()
			_showcase_layer.queue_redraw()
			return
		if _sc_next_rect.has_point(mpos) and _showcase_index + 1 < _filtered_items.size():
			Sfx.play_card_hover()
			_showcase_index += 1
			page_index = _showcase_index / PER_PAGE
			_rebuild_showcase_card()
			_showcase_layer.queue_redraw()
			return


func _draw() -> void:
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_filter_rects.clear()
	_sort_rects.clear()

	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.05, 0.08, 0.84), true)
	var box := Rect2(96, 36, w - 192, h - 72)
	GameDB.draw_panel_pod(self, box, Color("#151922", 0.97), Color("#60A5FA"), 16, 26, 0.45, 2)

	var head := Rect2(box.position.x, box.position.y, box.size.x, 70)
	GameDB.draw_panel_pod(self, head, Color("#0E1117"), Color("#293242"), 14, 0, 0.0, 1)
	draw_line(Vector2(box.position.x + 14, head.end.y), Vector2(box.end.x - 14, head.end.y), Color("#3B82B6"), 2.0)

	draw_string(GameDB.font_bold, Vector2(box.position.x + 28, box.position.y + 44), "图鉴  %d" % _filtered_items.size(), HORIZONTAL_ALIGNMENT_LEFT, 210, 22, Color("#F8FAFC"))

	var total_c := GameDB.cards_list.size()
	var base_c := 0
	var s1_c := 0
	var exp_c := 0
	var green_c := 0
	var blue_c := 0
	var red_c := 0
	for raw_card in GameDB.cards_list:
		var cd: Dictionary = raw_card
		var pk := String(cd.get("pack", ""))
		var ep := String(cd.get("storyEpisode", ""))
		var ct := String(cd.get("type", ""))
		if pk == "base":
			base_c += 1
		elif pk == "memory":
			if ep.begins_with("Episode"):
				s1_c += 1
			else:
				exp_c += 1
		if ct == "green":
			green_c += 1
		elif ct == "blue":
			blue_c += 1
		elif ct == "red":
			red_c += 1
	var rt_c := GameDB.roles_list.size() + GameDB.talents_list.size()

	var filters := [
		{"k": "all", "l": "全部 %d" % total_c},
		{"k": "base", "l": "基础牌 %d" % base_c},
		{"k": "s1", "l": "第一卷 %d" % s1_c},
		{"k": "exp", "l": "扩充与记忆 %d" % exp_c},
		{"k": "green", "l": "绿牌 %d" % green_c},
		{"k": "blue", "l": "蓝牌 %d" % blue_c},
		{"k": "red", "l": "红牌 %d" % red_c},
		{"k": "roles", "l": "角色与天赋 %d" % rt_c}
	]
	var fx := box.position.x + 228.0
	for f in filters:
		var fk := String(f["k"])
		var fl := String(f["l"])
		var fw := GameDB.font_bold.get_string_size(fl, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 24.0
		var fr := Rect2(fx, box.position.y + 17, fw, 36)
		_filter_rects[fk] = fr
		var fsel := filter_key == fk
		var fhov := _hover_id == ("f:" + fk)
		var fbg := Color("#286684") if fsel else (Color("#242D3E") if fhov else Color("#191E29"))
		if fsel and fk == "green":
			fbg = Color("#1F7358")
		elif fsel and fk == "red":
			fbg = Color("#A82638")
		GameDB.draw_pill(self, fr, fbg, Color("#93C5FD") if fsel else Color("#364153"), 1, 8)
		draw_string(GameDB.font_bold, Vector2(fr.position.x, fr.position.y + 23), fl, HORIZONTAL_ALIGNMENT_CENTER, fw, 13, Color("#FFFFFF") if fsel else Color("#CBD5E1"))
		fx += fw + 7.0

	_close_rect = Rect2(box.end.x - 108, box.position.y + 15, 84, 40)
	GameDB.draw_pill(self, _close_rect, Color("#BE344B") if _hover_id == "close" else Color("#242C3B"), Color("#93C5FD"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_close_rect.position.x, _close_rect.position.y + 26), "关闭", HORIZONTAL_ALIGNMENT_CENTER, 84, 14, Color("#FFFFFF"))

	# 底部排序胶囊 + 分页导航 + 点击看原画提示
	var nav_y := box.end.y - 50.0
	var sorts := [
		{"k": "default", "l": "默认"},
		{"k": "tag", "l": "牌标"},
		{"k": "cost", "l": "费用"},
		{"k": "type", "l": "类型"},
		{"k": "vp", "l": "因果力"}
	]
	var sx := box.position.x + 28.0
	for so in sorts:
		var sk := String(so["k"])
		var sl := String(so["l"])
		if sort_key == sk and sk != "default":
			sl += (" ▲" if sort_reversed else " ▼") if sk == "vp" else (" ▼" if sort_reversed else " ▲")
		var sw := GameDB.font_bold.get_string_size(sl, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x + 20.0
		var sr := Rect2(sx, nav_y + 4.0, sw, 30.0)
		_sort_rects[sk] = sr
		var ssel := (sort_key == sk)
		var shov := (_hover_id == ("s:" + sk))
		var sbg := (Color("#B45309") if sk == "vp" else Color("#286684")) if ssel else (Color("#242D3E") if shov else Color("#191E29"))
		GameDB.draw_pill(self, sr, sbg, Color("#FDE047") if (ssel and sk == "vp") else (Color("#93C5FD") if ssel else Color("#364153")), 1, 8)
		draw_string(GameDB.font_bold, Vector2(sr.position.x, sr.position.y + 20.0), sl, HORIZONTAL_ALIGNMENT_CENTER, sw, 12, Color("#FFFFFF") if ssel else Color("#CBD5E1"))
		sx += sw + 6.0

	var max_p := maxi(0, (_filtered_items.size() - 1) / PER_PAGE)
	_prev_rect = Rect2(w * 0.5 - 168, nav_y, 108, 38)
	_next_rect = Rect2(w * 0.5 + 60, nav_y, 108, 38)

	GameDB.draw_pill(self, _prev_rect, Color("#286684") if (_hover_id == "prev" and page_index > 0) else Color("#1D2330"), Color("#475569"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_prev_rect.position.x, _prev_rect.position.y + 25), "◂ 上一页", HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#FFFFFF") if page_index > 0 else Color("#64748B"))
	draw_string(GameDB.font_num, Vector2(w * 0.5 - 52, nav_y + 26), "%d / %d" % [page_index + 1, max_p + 1], HORIZONTAL_ALIGNMENT_CENTER, 104, 16, Color("#93C5FD"))
	GameDB.draw_pill(self, _next_rect, Color("#286684") if (_hover_id == "next" and page_index < max_p) else Color("#1D2330"), Color("#475569"), 1, 8)
	draw_string(GameDB.font_bold, Vector2(_next_rect.position.x, _next_rect.position.y + 25), "下一页 ▸", HORIZONTAL_ALIGNMENT_CENTER, 108, 13, Color("#FFFFFF") if page_index < max_p else Color("#64748B"))

	draw_string(GameDB.font_sans, Vector2(box.end.x - 280.0, nav_y + 25.0), "点击卡牌查看原画与台词", HORIZONTAL_ALIGNMENT_RIGHT, 252.0, 13, Color("#94A3B8"))


func _draw_showcase_layer() -> void:
	if _showcase_index < 0 or _showcase_index >= _filtered_items.size():
		return
	var w := size.x if size.x > 400.0 else 1920.0
	var h := size.y if size.y > 300.0 else 1080.0
	_showcase_layer.draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.03, 0.06, 0.80), true)

	var modal := Rect2(180.0, 148.0, 1560.0, 796.0)
	var entry: Dictionary = _filtered_items[_showcase_index]
	var kind := String(entry["kind"])
	var d: Dictionary = entry["data"]
	var item_id := String(d.get("id", ""))
	var item_name := String(d.get("name", item_id))
	var tags: Array = d.get("tags", [])

	var accent_c := Color("#60A5FA")
	if kind == "role":
		accent_c = GameDB.get_role_livery(item_id)["accent"]
	elif kind == "talent":
		accent_c = Color("#C4B5FD")
	elif not tags.is_empty():
		accent_c = PhysicalCardScript.high_contrast_tag_color(String(tags[0])).lightened(0.18)

	GameDB.draw_panel_pod(_showcase_layer, modal, Color("#121620", 0.99), accent_c, 20, 32, 0.55, 2)

	# 左侧高清原画画框（Rect2(216, 212, 438, 560)）
	var art_frame := Rect2(216.0, 212.0, 438.0, 560.0)
	GameDB.draw_panel_pod(_showcase_layer, art_frame, Color("#0B0E14"), accent_c.darkened(0.25), 14, 16, 0.35, 2)
	var art_tex: Texture2D = null
	if kind == "role":
		art_tex = GameDB.get_role_portrait(item_id)
	else:
		art_tex = GameDB.get_card_art(tags, String(d.get("type", "green")))
	if art_tex != null:
		var inner_a := Rect2(art_frame.position + Vector2(6, 6), art_frame.size - Vector2(12, 12))
		var tw_a := float(art_tex.get_width())
		var th_a := float(art_tex.get_height())
		var dst_asp := inner_a.size.x / inner_a.size.y
		var src_asp := tw_a / maxf(1.0, th_a)
		var src_r := Rect2(0, 0, tw_a, th_a)
		if src_asp > dst_asp:
			var sw_a := th_a * dst_asp
			src_r = Rect2((tw_a - sw_a) * 0.5, 0, sw_a, th_a)
		else:
			var sh_a := tw_a / dst_asp
			src_r = Rect2(0, (th_a - sh_a) * 0.25, tw_a, sh_a)
		_showcase_layer.draw_texture_rect_region(art_tex, inner_a, src_r, Color(1, 1, 1, 0.98))

	for mi in range(14):
		var mx := art_frame.position.x + 28.0 + fmod(float(mi) * 67.0 + sin(_sc_anim_t * 0.7 + float(mi)) * 18.0, art_frame.size.x - 56.0)
		var my := art_frame.end.y - 24.0 - fmod(float(mi) * 53.0 + _sc_anim_t * 16.0, art_frame.size.y - 48.0)
		var ma := 0.22 + 0.20 * sin(_sc_anim_t * 2.2 + float(mi))
		_showcase_layer.draw_circle(Vector2(mx, my), 2.2, Color(accent_c.r, accent_c.g, accent_c.b, ma))

	# 右侧档案与原著故事区（x = 972..1704）
	var rx := 972.0
	var rw := 728.0
	var ry := 218.0

	_showcase_layer.draw_string(GameDB.font_bold, Vector2(rx, ry + 34.0), item_name, HORIZONTAL_ALIGNMENT_LEFT, rw - 110.0, 30, Color("#F8FAFC"))

	var ep_raw := String(d.get("storyEpisode", ""))
	var sub_badge := item_id
	if not ep_raw.is_empty():
		sub_badge += "  ·  " + String(PhysicalCardScript.EPISODE_SHORT_NAMES.get(ep_raw, ep_raw))
	elif kind == "role":
		sub_badge += "  ·  角色档案"
	elif kind == "talent":
		sub_badge += "  ·  天赋档案"
	else:
		sub_badge += "  ·  基础牌"
	_showcase_layer.draw_string(GameDB.font_bold, Vector2(rx, ry + 66.0), sub_badge, HORIZONTAL_ALIGNMENT_LEFT, rw, 15, accent_c)
	ry += 86.0

	if not tags.is_empty():
		var tx := rx
		for raw_t in tags:
			var tk := String(raw_t)
			var tlbl := GameDB.tag_label(tk)
			var tcol := PhysicalCardScript.high_contrast_tag_color(tk)
			var pw := GameDB.font_bold.get_string_size(tlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 34.0
			var pr := Rect2(tx, ry, pw, 28.0)
			GameDB.draw_pill(_showcase_layer, pr, tcol, Color("#FFFFFF", 0.78), 1, 14)
			var tic := GameDB.get_tag_icon(tk)
			if tic != null:
				_showcase_layer.draw_texture_rect(tic, Rect2(tx + 5.0, ry + 5.0, 18.0, 18.0), false)
			_showcase_layer.draw_string(GameDB.font_bold, Vector2(tx + 26.0, ry + 19.0), tlbl, HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 13, Color("#FFFFFF"))
			tx += pw + 8.0
		ry += 44.0

	_showcase_layer.draw_line(Vector2(rx, ry), Vector2(rx + rw, ry), Color("#2B3548"), 1.0)
	ry += 18.0

	# 规则效果平实摘要
	var ui_t: Dictionary = d.get("uiText", {})
	var rule_lines: Array[String] = []
	for k_txt in ["reqText", "immediateText", "effectText", "passiveText", "blueActionText", "actionText", "redeemText", "vpText"]:
		var s_val := String(ui_t.get(k_txt, "")).strip_edges()
		if k_txt == "vpText" and s_val.begins_with("固定"):
			continue
		if not s_val.is_empty():
			rule_lines.append(s_val)
	if not rule_lines.is_empty():
		var r_tp := TextParagraph.new()
		r_tp.width = rw - 32.0
		r_tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		r_tp.add_string(PhysicalCardScript.bind_cjk_punctuation_static("\n".join(rule_lines)), GameDB.font_sans, 16)
		var rbox := Rect2(rx, ry, rw, r_tp.get_size().y + 28.0)
		GameDB.draw_pill(_showcase_layer, rbox, Color("#19202E"), Color("#334155"), 1, 12)
		r_tp.draw(_showcase_layer.get_canvas_item(), Vector2(rx + 16.0, ry + 14.0), Color("#E2E8F0"))
		ry += rbox.size.y + 22.0

	# 原著记忆台词展框
	var quote_s := String(d.get("memoryQuote", d.get("quote", ""))).strip_edges()
	if not quote_s.is_empty():
		var q_tp := TextParagraph.new()
		q_tp.width = rw - 44.0
		q_tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		q_tp.add_string(PhysicalCardScript.bind_cjk_punctuation_static("「" + quote_s + "」"), GameDB.font_sans, 17)
		var qbox := Rect2(rx, ry, rw, maxf(96.0, q_tp.get_size().y + 38.0))
		GameDB.draw_panel_pod(_showcase_layer, qbox, Color("#1D1918"), Color("#D97706", 0.72), 14, 10, 0.25, 1)
		GameDB.draw_pill(_showcase_layer, Rect2(qbox.position.x + 2.0, qbox.position.y + 10.0, 4.0, qbox.size.y - 20.0), Color("#FBBF24"), Color(0, 0, 0, 0), 0, 2)
		q_tp.draw(_showcase_layer.get_canvas_item(), Vector2(rx + 24.0, ry + 19.0), Color("#FEF3C7"))

	# 右上返回按钮与底部上下张切换
	_sc_close_rect = Rect2(modal.end.x - 128.0, modal.position.y + 20.0, 102.0, 38.0)
	GameDB.draw_pill(_showcase_layer, _sc_close_rect, Color("#BE344B") if _hover_id == "sc_close" else Color("#242D3E"), Color("#FDA4AF") if _hover_id == "sc_close" else Color("#60A5FA"), 1, 10)
	_showcase_layer.draw_string(GameDB.font_bold, Vector2(_sc_close_rect.position.x, _sc_close_rect.position.y + 25.0), "返回图鉴", HORIZONTAL_ALIGNMENT_CENTER, 102.0, 14, Color("#FFFFFF"))

	var bot_y := modal.end.y - 62.0
	_sc_prev_rect = Rect2(modal.get_center().x - 190.0, bot_y, 122.0, 40.0)
	_sc_next_rect = Rect2(modal.get_center().x + 68.0, bot_y, 122.0, 40.0)
	var has_prev := _showcase_index > 0
	var has_next := _showcase_index + 1 < _filtered_items.size()
	GameDB.draw_pill(_showcase_layer, _sc_prev_rect, Color("#286684") if (_hover_id == "sc_prev" and has_prev) else Color("#1B2230"), Color("#60A5FA") if has_prev else Color("#334155"), 1, 10)
	_showcase_layer.draw_string(GameDB.font_bold, Vector2(_sc_prev_rect.position.x, _sc_prev_rect.position.y + 26.0), "◂ 上一张", HORIZONTAL_ALIGNMENT_CENTER, 122.0, 14, Color("#FFFFFF") if has_prev else Color("#64748B"))
	_showcase_layer.draw_string(GameDB.font_num, Vector2(modal.get_center().x - 60.0, bot_y + 27.0), "%d / %d" % [_showcase_index + 1, _filtered_items.size()], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 16, Color("#93C5FD"))
	GameDB.draw_pill(_showcase_layer, _sc_next_rect, Color("#286684") if (_hover_id == "sc_next" and has_next) else Color("#1B2230"), Color("#60A5FA") if has_next else Color("#334155"), 1, 10)
	_showcase_layer.draw_string(GameDB.font_bold, Vector2(_sc_next_rect.position.x, _sc_next_rect.position.y + 26.0), "下一张 ▸", HORIZONTAL_ALIGNMENT_CENTER, 122.0, 14, Color("#FFFFFF") if has_next else Color("#64748B"))
