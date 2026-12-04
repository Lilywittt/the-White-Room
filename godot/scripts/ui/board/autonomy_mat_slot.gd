class_name AutonomyMatSlot
extends Control

## 《白屋 · 逃离圣心医院》外围话事人与特殊地点实体档案卡槽
## 尺寸 186x96：左上核心产出图标 + 原生名，右上 1~3 枚常驻席位槽，下半部 7 格递进轨道 + 白色游标滑块

signal mat_clicked(panel_id: String, global_rect: Rect2)
signal mat_hovered(panel_id: String, hovered: bool)

const DEFAULT_SIZE := Vector2(186.0, 96.0)
const TRACK_STEPS := 7
const SEAT_OUTER_RAD := 7.6
const SEAT_STEP_X := 18.5
const SEAT_RIGHT_X := 171.5
const SEAT_CENTER_Y := 21.0

const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

var _cached_db: GameDBType
var _cached_sfx: SfxType

func _db() -> GameDBType:
	if _cached_db != null and is_instance_valid(_cached_db):
		return _cached_db
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		_cached_db = (ml as SceneTree).root.get_node_or_null("GameDB") as GameDBType
	return _cached_db

func _sfx() -> SfxType:
	if _cached_sfx != null and is_instance_valid(_cached_sfx):
		return _cached_sfx
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		_cached_sfx = (ml as SceneTree).root.get_node_or_null("Sfx") as SfxType
	return _cached_sfx

const PANEL_ACCENTS := {
	"nurse": {"accent": Color("#d97706"), "hdr_bg": Color("#fcf5e5"), "seat_tint": Color("#faefd4")},
	"kishimoto": {"accent": Color("#7c3aed"), "hdr_bg": Color("#f3effc"), "seat_tint": Color("#eae3fa")},
	"yangdai": {"accent": Color("#0891b2"), "hdr_bg": Color("#eaf6f9"), "seat_tint": Color("#dbf0f5")},
	"liulan": {"accent": Color("#e11d48"), "hdr_bg": Color("#fcefef"), "seat_tint": Color("#f9dfe4")},
	"teacher_ye": {"accent": Color("#334155"), "hdr_bg": Color("#edf2f6"), "seat_tint": Color("#e1e8ef")},
	"sky_tree": {"accent": Color("#0d9488"), "hdr_bg": Color("#e9f7f5"), "seat_tint": Color("#d8f1ed")},
	"wooden_cabin": {"accent": Color("#475569"), "hdr_bg": Color("#eff3f6"), "seat_tint": Color("#e3e9ee")}
}

const COL_SELF_MAIN := Color("#2563EB")
const COL_SELF_LIGHT := Color("#93C5FD")
const COL_SELF_DARK := Color("#1E3A8A")
const COL_OPP_MAIN := Color("#EA580C")
const COL_OPP_LIGHT := Color("#FDBA74")
const COL_OPP_DARK := Color("#9A3412")

var _panel_data: Dictionary = {}
var _panel_id: String = ""
var _panel_name: String = ""
var _max_seats: int = 3
var _track_values: Array[int] = [1, 2, 3, 4, 5, 6, 7]
var _reward_type: String = "stamina"

var _seats: Array[String] = []
var _cursor_index: int = 1
var _cursor_bonus: int = 0
var _visual_cursor_pos: float = 1.0
var _visited_today_by: String = ""
var _local_player_id: String = "p1"
var _is_two_player: bool = false

var _highlight_mode: String = "none"
var _filter_highlighted: bool = false
var _filter_highlight_col: Color = Color(0.38, 0.65, 0.98)
var _hovered: bool = false
var _anim_time: float = 0.0
var _cursor_tween: Tween

func _init() -> void:
	custom_minimum_size = DEFAULT_SIZE
	size = DEFAULT_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = false

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	set_process(true)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _process(delta: float) -> void:
	_anim_time += delta
	if is_visible_in_tree() and (_highlight_mode != "none" or _filter_highlighted or _hovered or _visited_today_by != ""):
		queue_redraw()

# ==================== 公共装配与状态更新接口 ====================

func setup_panel(panel_or_id: Variant, state_info: Dictionary = {}) -> void:
	if typeof(panel_or_id) == TYPE_STRING:
		var pid := String(panel_or_id)
		_panel_data = _db().panels_by_id.get(pid, {"id": pid, "name": pid}).duplicate(false)
	elif typeof(panel_or_id) == TYPE_DICTIONARY:
		var pd: Dictionary = panel_or_id
		var pid2 := String(pd.get("id", ""))
		if pd.size() <= 2 and pid2 != "" and _db().panels_by_id.has(pid2):
			_panel_data = _db().panels_by_id[pid2].duplicate(false)
		else:
			_panel_data = pd.duplicate(false)

	_panel_id = String(_panel_data.get("id", ""))
	_panel_name = String(_panel_data.get("name", _panel_id)).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
	_max_seats = clampi(int(_panel_data.get("maxSeats", 3)), 1, 3)
	_reward_type = String(_panel_data.get("trackRewardType", "stamina"))

	_track_values.clear()
	var raw_vals: Array = _panel_data.get("trackValues", [1, 2, 3, 4, 5, 6, 7])
	for i in range(TRACK_STEPS):
		if i < raw_vals.size():
			_track_values.append(int(raw_vals[i]))
		else:
			_track_values.append(i + 1)

	var init_cur := clampi(int(_panel_data.get("initialCursor", 1)), 0, TRACK_STEPS - 1)
	_cursor_index = init_cur
	_visual_cursor_pos = float(init_cur)

	if not state_info.is_empty():
		if state_info.has("local_player_id"):
			_local_player_id = String(state_info["local_player_id"])
		if state_info.has("two_player"):
			_is_two_player = bool(state_info["two_player"])
		var raw_seats: Array = state_info.get("seats", [])
		var cur_idx := int(state_info.get("cursor_index", state_info.get("cursorIndex", init_cur)))
		var vis_by := String(state_info.get("visited_today_by", state_info.get("visitedTodayBy", "")))
		var cur_bon := int(state_info.get("cursor_bonus", 0))
		var do_anim := bool(state_info.get("animate", false))
		update_state(raw_seats, cur_idx, vis_by, cur_bon, do_anim)
	else:
		_refresh_tooltip()
		queue_redraw()

func set_perspective(local_pid: String = "p1", two_player: bool = false) -> void:
	var norm_pid := local_pid if local_pid != "" else "p1"
	if _local_player_id == norm_pid and _is_two_player == two_player:
		return
	_local_player_id = norm_pid
	_is_two_player = two_player
	queue_redraw()

func _is_self_owner(owner_key: String) -> bool:
	var low := owner_key.strip_edges().to_lower()
	if low == "":
		return true
	if low == _local_player_id.to_lower():
		return true
	if _local_player_id.to_lower() == "p1" and (low == "1" or low == "teal" or low == "blue"):
		return true
	if _local_player_id.to_lower() == "p2" and (low == "2" or low == "amber" or low == "pink" or low == "orange"):
		return true
	return false

func update_state(seats: Array, cursor_index: int, visited_today_by: String = "", cursor_bonus: int = 0, animate: bool = true) -> void:
	set_seats(seats)
	_visited_today_by = visited_today_by
	_cursor_bonus = cursor_bonus
	set_cursor_index(cursor_index, animate)
	_refresh_tooltip()
	queue_redraw()

func set_seats(seats: Array) -> void:
	_seats.clear()
	for s in seats:
		_seats.append(String(s))
	queue_redraw()

func set_visited_today(visitor_id: String) -> void:
	_visited_today_by = visitor_id
	queue_redraw()

func set_cursor_index(new_index: int, animate: bool = true) -> void:
	var clamped := clampi(new_index, 0, TRACK_STEPS - 1)
	var changed := (clamped != _cursor_index)
	_cursor_index = clamped

	if _cursor_tween != null and _cursor_tween.is_valid():
		_cursor_tween.kill()

	if animate and is_inside_tree() and absf(_visual_cursor_pos - float(clamped)) > 0.01:
		if changed:
			_sfx().play_cursor_tick()
		var start_v := _visual_cursor_pos
		_cursor_tween = create_tween()
		_cursor_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_cursor_tween.tween_method(func(val: float) -> void:
			_visual_cursor_pos = val
			queue_redraw()
		, start_v, float(clamped), 0.22)
	else:
		_visual_cursor_pos = float(clamped)
		queue_redraw()

func set_highlight(mode: String) -> void:
	var norm := mode.strip_edges().to_lower()
	if norm == "":
		norm = "none"
	if _highlight_mode == norm:
		return
	_highlight_mode = norm
	queue_redraw()

func get_highlight() -> String:
	return _highlight_mode

func set_filter_highlighted(active: bool, col: Color = Color(0.38, 0.65, 0.98)) -> void:
	if _filter_highlighted == active and _filter_highlight_col == col:
		return
	_filter_highlighted = active
	_filter_highlight_col = col
	queue_redraw()

func is_filter_highlighted() -> bool:
	return _filter_highlighted

func get_center_global_pos() -> Vector2:
	return get_global_transform() * (size * 0.5)

func get_cursor_global_pos() -> Vector2:
	var track_rect := _get_track_rect()
	var cell_w := track_rect.size.x / float(TRACK_STEPS)
	var cx := track_rect.position.x + (_visual_cursor_pos + 0.5) * cell_w
	var cy := track_rect.position.y + track_rect.size.y * 0.5
	return get_global_transform() * Vector2(cx, cy)

func get_seat_global_pos(seat_index: int = 0) -> Vector2:
	var centers := _get_seat_centers()
	if centers.is_empty():
		return get_center_global_pos()
	var idx := clampi(seat_index, 0, centers.size() - 1)
	return get_global_transform() * centers[idx]

func get_panel_id() -> String:
	return _panel_id

func get_cursor_index() -> int:
	return _cursor_index

# ==================== 交互事件 ====================

func _on_mouse_entered() -> void:
	_hovered = true
	_sfx().play_card_hover(0.05)
	mat_hovered.emit(_panel_id, true)
	queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	mat_hovered.emit(_panel_id, false)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_sfx().play_button()
			mat_clicked.emit(_panel_id, get_global_rect())
			accept_event()

func _refresh_tooltip() -> void:
	if _panel_data.is_empty():
		tooltip_text = ""
		return
	var cat_str := "话事人" if String(_panel_data.get("category", "person")) == "person" else "特殊地点"
	var eff_idx := clampi(_cursor_index + _cursor_bonus, 0, TRACK_STEPS - 1)
	var cur_val := _track_values[eff_idx] if eff_idx < _track_values.size() else 0
	var quote := String(_panel_data.get("visitQuote", "")).replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，")
	var reward_lbl := _describe_track_unit(cur_val)
	var seat_bonus_lbl := _describe_seat_bonus()
	var lines: Array[String] = [
		_panel_name + " · " + cat_str,
		"当前造访收获：" + reward_lbl,
		"常驻位置：" + str(_seats.size()) + " / " + str(_max_seats)
	]
	if seat_bonus_lbl != "":
		lines.append("落座常驻加成：" + seat_bonus_lbl)
	if quote != "":
		lines.append("「" + quote + "」")
	tooltip_text = "\n".join(lines)

func _describe_seat_bonus() -> String:
	var sb_raw: Variant = _panel_data.get("seatBonus", {})
	if typeof(sb_raw) != TYPE_DICTIONARY:
		return ""
	var sb: Dictionary = sb_raw
	var parts: Array[String] = []
	var attrs: Dictionary = sb.get("attributes", {}) if typeof(sb.get("attributes")) == TYPE_DICTIONARY else {}
	for ak in attrs.keys():
		var av := int(attrs[ak])
		if av != 0:
			parts.append(_db().attr_label(String(ak)) + (" +" if av > 0 else " ") + str(av))
	var rg: Dictionary = sb.get("resourcesGain", {}) if typeof(sb.get("resourcesGain")) == TYPE_DICTIONARY else {}
	for rk in rg.keys():
		var rv := int(rg[rk])
		if rv != 0:
			parts.append("立即获得 " + str(rv) + " 点" + _db().res_label(String(rk)))
	if int(sb.get("sanityGain", 0)) > 0:
		parts.append("立即恢复 " + str(int(sb["sanityGain"])) + " 点理智")
	if int(sb.get("chaosStep", 0)) > 0:
		parts.append("立即推进 " + str(int(sb["chaosStep"])) + " 格混乱进度")
	if String(sb.get("bonusTag", "")) != "":
		parts.append("永久获得 1 个" + _db().tag_label(String(sb["bonusTag"])) + "标志")
	if String(sb.get("passive", "")) == "teacher_ye_cycle":
		parts.append("此后每次造访叶老师额外摸 1 张牌再弃 1 张牌")
	return "，".join(parts)

func _describe_track_unit(val: int) -> String:
	match _reward_type:
		"draw":
			return "摸 " + str(val) + " 张牌"
		"salvage":
			return "从弃牌堆翻 " + str(val) + " 张选 1 张拿回手牌"
		_:
			return _db().res_label(_reward_type) + " +" + str(val)

# ==================== 实体卡垫绘制 ====================

func _get_header_h() -> float:
	if absf(size.y - DEFAULT_SIZE.y) < 1.0:
		return 40.0
	return clampf(roundf(size.y * 0.39), 40.0, 52.0)

func _get_seat_rad() -> float:
	return 8.8 if size.x >= 240.0 else SEAT_OUTER_RAD

func _get_track_rect() -> Rect2:
	if absf(size.x - DEFAULT_SIZE.x) < 1.0 and absf(size.y - DEFAULT_SIZE.y) < 1.0:
		return Rect2(7.0, 46.0, size.x - 14.0, maxf(36.0, size.y - 54.0))
	var hdr_h := _get_header_h()
	var pad_x := 9.0 if size.x >= 240.0 else 7.0
	return Rect2(pad_x, hdr_h + 6.0, size.x - pad_x * 2.0, maxf(36.0, size.y - hdr_h - 15.0))

func _get_seat_centers() -> Array[Vector2]:
	var res: Array[Vector2] = []
	var hdr_h := _get_header_h()
	var large := size.x >= 240.0
	var right_x := SEAT_RIGHT_X if absf(size.x - DEFAULT_SIZE.x) < 0.5 else (size.x - (18.0 if large else 14.5))
	var step_x := 22.0 if large else SEAT_STEP_X
	var cy := SEAT_CENTER_Y if absf(size.y - DEFAULT_SIZE.y) < 1.0 else (hdr_h * 0.51)
	for i in range(_max_seats):
		res.push_front(Vector2(right_x - float(i) * step_x, cy))
	return res

func _get_core_icon() -> Texture2D:
	match _panel_id:
		"nurse": return _db().get_res_icon("stamina")
		"kishimoto": return _db().get_res_icon("psy")
		"yangdai": return _db().get_res_icon("trust")
		"liulan": return _db().get_res_icon("hazard")
		"teacher_ye": return _db().get_res_icon("card")
		"sky_tree": return _db().get_res_icon("sanity")
		"wooden_cabin": return _db().get_tag_icon("truth")
	match _reward_type:
		"draw": return _db().get_res_icon("card")
		"salvage": return _db().get_res_icon("discard")
		_: return _db().get_res_icon(_reward_type)

func _draw() -> void:
	if _db() == null:
		return
	var w := size.x
	var h := size.y
	var r := 8.0

	var p_style: Dictionary = PANEL_ACCENTS.get(_panel_id, PANEL_ACCENTS["nurse"])
	var accent: Color = p_style["accent"]
	var hdr_bg: Color = p_style["hdr_bg"]
	var seat_tint: Color = p_style["seat_tint"]

	var is_drag_hi := (_highlight_mode == "drag_hover" or _highlight_mode == "target")
	var is_sel_hi := (_highlight_mode == "selected" or _highlight_mode == "active")
	var is_pulse_hi := (_highlight_mode == "selectable")
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.5)

	# 1. 外围高亮光晕 + 立体阴影 + 卡槽冷瓷底板
	if _filter_highlighted:
		var fcol := _filter_highlight_col
		_draw_rrect_filled(Rect2(-4.5, -4.5, w + 9.0, h + 9.0), r + 4.0, Color(fcol.r, fcol.g, fcol.b, 0.12 + 0.12 * pulse))
		_draw_rrect_stroke(Rect2(-4.5, -4.5, w + 9.0, h + 9.0), r + 4.0, Color(fcol.r, fcol.g, fcol.b, lerpf(0.30, 0.64, pulse)), 1.5)
	elif is_drag_hi or is_sel_hi:
		_draw_rrect_filled(Rect2(-3.0, -3.0, w + 6.0, h + 6.0), r + 2.5, Color("#10b981" if is_drag_hi else "#22b8cf", 0.34))
	elif is_pulse_hi:
		_draw_rrect_filled(Rect2(-2.5, -2.5, w + 5.0, h + 5.0), r + 2.0, Color("#138784", 0.14 + 0.18 * pulse))

	if _hovered or is_drag_hi:
		_draw_rrect_filled(Rect2(2.0, 6.5, w, h), r + 1.0, Color(0.04, 0.07, 0.12, 0.24))
	else:
		_draw_rrect_filled(Rect2(1.0, 4.5, w, h), r, Color(0.04, 0.07, 0.12, 0.19))

	_draw_rrect_filled(Rect2(0.0, 3.2, w, h), r, Color("#8695A8"))
	_draw_rrect_filled(Rect2(0.0, 0.0, w, h), r, Color("#F3F1EC"))

	# 顶部色带与左侧标志性色边
	var hdr_h := _get_header_h()
	var large := size.x >= 240.0
	var seat_rad := _get_seat_rad()
	_draw_rrect_filled(Rect2(1.0, 1.0, w - 2.0, hdr_h), r - 1.0, hdr_bg)
	draw_rect(Rect2(1.0, hdr_h - 14.0, w - 2.0, 15.0), hdr_bg)
	_draw_rrect_filled(Rect2(1.5, 2.0, 4.5 if large else 4.0, hdr_h - 3.0), 2.0, accent)
	draw_line(Vector2(6.0, 1.2), Vector2(w - 6.0, 1.2), Color(1, 1, 1, 0.92), 1.2)
	draw_line(Vector2(4.0, hdr_h + 1.0), Vector2(w - 4.0, hdr_h + 1.0), Color("#cbd8e3"), 1.0)

	# 2. 左上：核心产出矢量大图标 + 大字号原生名称（不撞右侧席位）
	var ic_sz := 28.0 if large else 24.0
	var ic_x := 11.0 if large else 9.0
	var ic_y := roundf((hdr_h - ic_sz) * 0.5)
	var emblem_tex := _get_core_icon()
	if emblem_tex != null:
		draw_texture_rect(emblem_tex, Rect2(ic_x, ic_y, ic_sz, ic_sz), false)

	var seat_centers := _get_seat_centers()
	var title_x := ic_x + ic_sz + (8.0 if large else 4.0)
	var right_bound := (seat_centers[0].x - seat_rad - 8.0) if not seat_centers.is_empty() else (w - 14.0)
	var title_max_w := maxf(72.0, right_bound - title_x)
	var title_fsz := 18 if large else 16
	if _db().font_bold != null and _panel_name != "":
		draw_string(
			_db().font_bold,
			Vector2(title_x, roundf(hdr_h * 0.5 + float(title_fsz) * 0.36)),
			_panel_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			title_max_w,
			title_fsz,
			Color("#0F172A")
		)

	# 3. 右上：1~3 枚常驻席位棋子
	for s_idx in range(seat_centers.size()):
		var sc := seat_centers[s_idx]
		var occupied := s_idx < _seats.size() and _seats[s_idx] != ""
		if occupied:
			_draw_faction_piece(sc, seat_rad, _seats[s_idx])
		else:
			_draw_empty_dashed_diamond(sc, seat_rad)

	# 4. 下半部：7 格递进轨道（前 _max_seats 格铺微淡暖底提示建交保底格） + 白色游标滑块
	var track_rect := _get_track_rect()
	_draw_rrect_filled(track_rect, 6.0, Color("#e2eaf2"))
	_draw_rrect_stroke(track_rect, 6.0, Color("#c0cfdc"), 1.0)

	var cell_w := track_rect.size.x / float(TRACK_STEPS)
	var eff_idx := clampi(_cursor_index + _cursor_bonus, 0, TRACK_STEPS - 1)
	var warm_floor_tint := seat_tint.lerp(Color("#FDF3DC"), 0.55)

	for idx in range(TRACK_STEPS):
		var cell_rect := Rect2(
			track_rect.position.x + float(idx) * cell_w + 1.0,
			track_rect.position.y + 1.5,
			cell_w - 2.0,
			track_rect.size.y - 3.0
		)
		if idx < _max_seats:
			_draw_rrect_filled(cell_rect, 4.0, warm_floor_tint)
			draw_line(
				Vector2(cell_rect.position.x + 3.0, cell_rect.end.y - 1.5),
				Vector2(cell_rect.end.x - 3.0, cell_rect.end.y - 1.5),
				Color("#D97706", 0.34),
				1.2
			)
		if idx > 0:
			var sep_x := track_rect.position.x + float(idx) * cell_w
			draw_line(Vector2(sep_x, track_rect.position.y + 4.0), Vector2(sep_x, track_rect.end.y - 4.0), Color("#cbd8e4"), 1.0)

	# 绘制白色实体游标滑块
	var slider_x := track_rect.position.x + _visual_cursor_pos * cell_w + 1.5
	var slider_rect := Rect2(slider_x, track_rect.position.y + 1.5, cell_w - 3.0, track_rect.size.y - 3.0)
	_draw_rrect_filled(Rect2(slider_rect.position + Vector2(0.5, 2.0), slider_rect.size), 5.0, Color(0.05, 0.10, 0.16, 0.20))
	_draw_rrect_filled(slider_rect, 5.0, Color("#ffffff"))
	var vis_self := _is_self_owner(_visited_today_by)
	var vis_col := COL_SELF_MAIN if vis_self else COL_OPP_MAIN
	_draw_rrect_stroke(slider_rect, 5.0, vis_col if _visited_today_by != "" else Color("#0f1c26"), 1.8 if _visited_today_by != "" else 1.6)
	if _visited_today_by == "":
		var notch_w := minf(10.0, slider_rect.size.x - 6.0)
		_draw_rrect_filled(Rect2(slider_rect.position.x + (slider_rect.size.x - notch_w) * 0.5, slider_rect.position.y + 2.5, notch_w, 4.0), 1.5, accent)

	# 若存在被动游标偏移加成，标示等效落点淡青框
	if _cursor_bonus > 0 and eff_idx != _cursor_index:
		var bon_rect := Rect2(
			track_rect.position.x + float(eff_idx) * cell_w + 2.0,
			track_rect.position.y + 2.0,
			cell_w - 4.0,
			track_rect.size.y - 4.0
		)
		_draw_rrect_stroke(bon_rect, 4.5, Color("#118480", 0.85), 1.4)

	# 逐格绘制大字号清晰产出纯数字
	var fnt_num: Font = _db().font_num if _db().font_num != null else _db().font_bold
	if fnt_num != null:
		for idx in range(TRACK_STEPS):
			var val_str := str(_track_values[idx])
			var cx := track_rect.position.x + (float(idx) + 0.5) * cell_w
			var is_cur := absf(float(idx) - _visual_cursor_pos) < 0.45
			var fsz := (18 if is_cur else 15) if large else (16 if is_cur else 13)
			var col := Color("#0f172a") if is_cur else (Color("#0f766e") if idx == eff_idx and _cursor_bonus > 0 else Color("#334155"))
			var tsz := fnt_num.get_string_size(val_str, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
			var ty := track_rect.position.y + (track_rect.size.y * 0.64 if (is_cur and _visited_today_by != "") else track_rect.size.y * 0.56) + float(fsz) * 0.34
			draw_string(fnt_num, Vector2(cx - tsz.x * 0.5, ty), val_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)

	# 今日已造访零文字直觉反馈：轻微薄纱暗幕 + 实体阵营棋子停驻在游标顶端
	if _visited_today_by != "":
		_draw_rrect_filled(Rect2(1.0, 1.0, w - 2.0, h - 2.0), r - 0.5, Color(0.06, 0.10, 0.16, 0.07))
		var token_anchor := Vector2(slider_rect.get_center().x, slider_rect.position.y + 2.5)
		_draw_faction_piece(token_anchor, seat_rad, _visited_today_by)

	# 5. 外框描边
	var border_col := Color("#c2d0dc")
	var border_w := 1.2
	if _filter_highlighted:
		border_col = Color(_filter_highlight_col.r, _filter_highlight_col.g, _filter_highlight_col.b, lerpf(0.76, 1.0, pulse)).lightened(0.08)
		border_w = 2.0
	elif is_drag_hi:
		border_col = Color("#10b981")
		border_w = 2.0
	elif is_sel_hi:
		border_col = Color("#118480")
		border_w = 2.0
	elif is_pulse_hi:
		border_col = Color("#138784")
		border_w = 1.7
	elif _hovered:
		border_col = Color("#22b8cf")
		border_w = 1.6
	elif _visited_today_by != "":
		border_col = vis_col.lerp(Color("#94a3b8"), 0.25)
		border_w = 1.8
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, border_col, border_w)

func _draw_faction_piece(center: Vector2, rad: float, owner_key: String) -> void:
	if _is_self_owner(owner_key):
		var r_circ := rad - 1.3
		draw_circle(center + Vector2(0.0, 1.3), rad, Color(0.03, 0.06, 0.12, 0.22))
		draw_circle(center, rad, Color("#FFFFFF"))
		draw_circle(center, r_circ, COL_SELF_MAIN)
		draw_arc(center, r_circ * 0.58, PI * 1.1, PI * 1.85, 12, COL_SELF_LIGHT, 1.3, true)
		draw_circle(center, r_circ * 0.26, Color("#EFF6FF"))
		return

	var r_in := maxf(3.0, rad - 1.4)
	var top := center + Vector2(0, -r_in)
	var right := center + Vector2(r_in, 0)
	var bottom := center + Vector2(0, r_in)
	var left := center + Vector2(-r_in, 0)
	var out_poly := PackedVector2Array([
		center + Vector2(0, -rad),
		center + Vector2(rad, 0),
		center + Vector2(0, rad),
		center + Vector2(-rad, 0)
	])
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -rad + 1.4),
		center + Vector2(rad, 1.4),
		center + Vector2(0, rad + 1.4),
		center + Vector2(-rad, 1.4)
	]), Color(0.03, 0.06, 0.12, 0.22))
	draw_colored_polygon(out_poly, Color("#FFFFFF"))
	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), COL_OPP_MAIN)
	draw_colored_polygon(PackedVector2Array([top, center, left]), COL_OPP_LIGHT)
	draw_colored_polygon(PackedVector2Array([right, bottom, center]), COL_OPP_DARK)

func _draw_empty_dashed_diamond(center: Vector2, rad: float) -> void:
	var top := center + Vector2(0, -rad)
	var right := center + Vector2(rad, 0)
	var bottom := center + Vector2(0, rad)
	var left := center + Vector2(-rad, 0)

	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), Color(1.0, 1.0, 1.0, 0.65))
	var edges := [
		[top, right],
		[right, bottom],
		[bottom, left],
		[left, top]
	]
	var dash_col := Color("#6b8296", 0.85)
	for edge in edges:
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		draw_line(a.lerp(b, 0.08), a.lerp(b, 0.42), dash_col, 1.2, true)
		draw_line(a.lerp(b, 0.58), a.lerp(b, 0.92), dash_col, 1.2, true)

func _draw_rrect_filled(rect: Rect2, radius: float, col: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)

func _draw_rrect_stroke(rect: Rect2, radius: float, col: Color, width: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(maxi(1, int(round(width))))
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
