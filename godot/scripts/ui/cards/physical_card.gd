class_name PhysicalCard
extends Control

## 《白屋 · 逃离圣心医院》实体厚卡纸视觉组件
## 支持标准行动/常驻/事件牌、开局角色卡、开局天赋卡、紧凑蓝牌常驻槽、绝密病历卡背与平滑翻转揭晓

signal card_pressed(card_id: String)
signal card_hovered(card_id: String, hovered: bool)
signal blue_action_requested(card_id: String)
signal token_redeem_requested(card_id: String)

const STANDARD_SIZE := Vector2(188.0, 268.0)
const COMPACT_SIZE := Vector2(152.0, 92.0)

const EPISODE_SHORT_NAMES := {
	"Episode-01": "第一幕",
	"Episode-02": "第二幕",
	"Episode-03": "第三幕",
	"Episode-04": "第四幕",
	"Episode-05": "第五幕",
	"Episode-06": "第六幕",
	"S2-穹窿": "穹窿",
	"OLD-忘川": "忘川",
	"EX-番外": "番外",
	"DRAFT-旧稿": "旧稿"
}

const CARD_FOIL_SHADER := preload("res://shaders/card_foil.gdshader")
const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

var foil_material: ShaderMaterial
var _cached_db: GameDBType
var _cached_sfx: SfxType

var _foil_overlay: ColorRect
var _card_kind: String = "card" # "card" | "role" | "talent"
var _data: Dictionary = {}
var _card_id: String = ""
var _card_type: String = "green"
var _compact_mode: bool = false
var _face_down: bool = false

var _playable: bool = true
var _base_cost: int = 0
var _effective_cost: int = 0
var _reason: String = ""
var _tokens: int = 0
var _has_token_slot: bool = false
var _blue_ready: bool = false
var _blue_used: bool = false
var _selected: bool = false
var _show_quote: bool = false
var _action_label: String = ""
var _target_mode: String = "none"

var _hovered: bool = false
var _elevated: bool = false
var _hover_amount: float = 0.0
var _pointer_uv: Vector2 = Vector2(0.5, 0.5)
var _anim_time: float = 0.0
var _flip_tween: Tween

# 预排版缓存，避免每帧重建 TextParagraph
var _rule_blocks: Array[Dictionary] = []
var _quote_paragraph: TextParagraph
var _quote_box_size: Vector2 = Vector2.ZERO
var _blue_btn_rect: Rect2 = Rect2()
var _redeem_btn_rect: Rect2 = Rect2()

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

func _init() -> void:
	custom_minimum_size = STANDARD_SIZE
	size = STANDARD_SIZE
	pivot_offset = STANDARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	_anim_time = randf() * 10.0
	_init_foil_overlay()

func _ready() -> void:
	_sync_geometry()
	if _rule_blocks.is_empty() and not _data.is_empty():
		_rebuild_text_layout()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_geometry()
		_rebuild_text_layout()
		queue_redraw()

func _init_foil_overlay() -> void:
	foil_material = ShaderMaterial.new()
	foil_material.shader = CARD_FOIL_SHADER
	foil_material.set_shader_parameter("card_size", STANDARD_SIZE)
	foil_material.set_shader_parameter("corner_radius", 10.0)
	foil_material.set_shader_parameter("foil_intensity", 0.38)
	foil_material.set_shader_parameter("hover_amount", 0.0)

	_foil_overlay = ColorRect.new()
	_foil_overlay.name = "FoilOverlay"
	_foil_overlay.color = Color.WHITE
	_foil_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil_overlay.material = foil_material
	_foil_overlay.size = STANDARD_SIZE
	add_child(_foil_overlay)

func _sync_geometry() -> void:
	pivot_offset = size * 0.5
	if _foil_overlay != null:
		_foil_overlay.position = Vector2.ZERO
		_foil_overlay.size = size
	if foil_material != null:
		foil_material.set_shader_parameter("card_size", size)
		foil_material.set_shader_parameter("corner_radius", 8.0 if _compact_mode else 10.0)

func _process(delta: float) -> void:
	_anim_time += delta
	var want_hover := 1.0 if (_hovered or _elevated or _selected) else 0.0
	_hover_amount = lerpf(_hover_amount, want_hover, minf(1.0, delta * 12.0))

	if (_hovered or _elevated) and size.x > 1.0 and size.y > 1.0:
		var lm := get_local_mouse_position()
		var target_uv := Vector2(
			clampf(lm.x / size.x, 0.0, 1.0),
			clampf(lm.y / size.y, 0.0, 1.0)
		)
		_pointer_uv = _pointer_uv.lerp(target_uv, minf(1.0, delta * 14.0))
	else:
		_pointer_uv = _pointer_uv.lerp(Vector2(0.5, 0.5), minf(1.0, delta * 5.0))

	if foil_material != null:
		foil_material.set_shader_parameter("pointer_uv", _pointer_uv)
		foil_material.set_shader_parameter("hover_amount", _hover_amount)
		foil_material.set_shader_parameter("time_sec", _anim_time)

	if is_visible_in_tree() and not _face_down:
		queue_redraw()

# ==================== 公共装配接口 ====================

func setup_card(card_data: Dictionary, state_info: Dictionary = {}) -> void:
	_card_kind = "card"
	var db := _db()
	var cid := String(card_data.get("id", ""))
	if card_data.size() <= 2 and cid != "" and db != null and db.cards_by_id.has(cid):
		var merged: Dictionary = db.cards_by_id[cid].duplicate(true)
		for k in card_data.keys():
			merged[k] = card_data[k]
		_data = merged
	else:
		_data = card_data.duplicate(false)

	_card_id = String(_data.get("id", ""))
	_card_type = String(_data.get("type", "green"))
	_base_cost = int(_data.get("cost", 0))
	_apply_state_info(state_info)
	_update_foil_tint()
	_rebuild_text_layout()
	queue_redraw()

func setup_role_card(role_data: Dictionary, selected: bool = false) -> void:
	_card_kind = "role"
	var db := _db()
	var rid := String(role_data.get("id", ""))
	if role_data.size() <= 2 and rid != "" and db != null and db.roles_by_id.has(rid):
		_data = db.roles_by_id[rid].duplicate(false)
	else:
		_data = role_data.duplicate(false)

	_card_id = String(_data.get("id", ""))
	_card_type = "role"
	_base_cost = int(_data.get("startingStamina", 0))
	_effective_cost = _base_cost
	_playable = true
	_selected = selected
	_reason = ""
	_tokens = 0
	_has_token_slot = false
	_blue_ready = false
	_blue_used = false
	_target_mode = "none"
	_update_foil_tint()
	_rebuild_text_layout()
	queue_redraw()

func setup_talent_card(talent_data: Dictionary, selected: bool = false) -> void:
	_card_kind = "talent"
	var db := _db()
	var tid := String(talent_data.get("id", ""))
	if talent_data.size() <= 2 and tid != "" and db != null and db.talents_by_id.has(tid):
		_data = db.talents_by_id[tid].duplicate(false)
	else:
		_data = talent_data.duplicate(false)

	_card_id = String(_data.get("id", ""))
	_card_type = "talent"
	_base_cost = 0
	_effective_cost = 0
	_playable = true
	_selected = selected
	_reason = ""
	_tokens = 0
	_has_token_slot = false
	_blue_ready = false
	_blue_used = false
	_target_mode = "none"
	_update_foil_tint()
	_rebuild_text_layout()
	queue_redraw()

func set_state_info(state_info: Dictionary) -> void:
	_apply_state_info(state_info)
	_rebuild_text_layout()
	queue_redraw()

func _apply_state_info(state_info: Dictionary) -> void:
	if state_info.has("playable"):
		_playable = bool(state_info["playable"])
	elif state_info.has("disabled"):
		_playable = not bool(state_info["disabled"])
	else:
		_playable = true

	_effective_cost = int(state_info.get("effective_cost", _base_cost))
	_reason = _clean_text(String(state_info.get("reason", "")))
	_has_token_slot = bool(_data.get("hasItemTokens", false)) or state_info.has("tokens")
	_tokens = int(state_info.get("tokens", 0))
	_blue_ready = bool(state_info.get("blue_ready", false))
	_blue_used = bool(state_info.get("blue_used", false))
	_selected = bool(state_info.get("selected", false))
	_show_quote = bool(state_info.get("show_quote", false))
	_action_label = _clean_text(String(state_info.get("action_label", "")))

	if state_info.has("target_mode"):
		_target_mode = String(state_info["target_mode"])
	else:
		_target_mode = _infer_target_mode(_data)

func _infer_target_mode(card_dict: Dictionary) -> String:
	var eff: Dictionary = card_dict.get("immediateEffect", {})
	if eff.has("lightMapNodes") and int(eff["lightMapNodes"]) > 0:
		return "map_node"
	if eff.has("lightOuterMapNodes") and int(eff["lightOuterMapNodes"]) > 0:
		return "outer_map_node"
	if eff.has("addAnyItemTokens") and int(eff["addAnyItemTokens"]) > 0:
		return "item_card"
	if eff.has("freeRelationCategory"):
		return "autonomy_panel"
	return "none"

func set_compact_mode(enabled: bool) -> void:
	if _compact_mode == enabled:
		return
	_compact_mode = enabled
	var target_sz := COMPACT_SIZE if _compact_mode else STANDARD_SIZE
	custom_minimum_size = target_sz
	size = target_sz
	_sync_geometry()
	_rebuild_text_layout()
	queue_redraw()

func is_compact_mode() -> bool:
	return _compact_mode

func set_face_down(down: bool) -> void:
	_face_down = down
	if _foil_overlay != null:
		_foil_overlay.visible = not _face_down
	queue_redraw()

func is_face_down() -> bool:
	return _face_down

func flip_reveal(delay: float = 0.0) -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_sync_geometry()
	set_face_down(true)
	scale.x = 1.0

	_flip_tween = create_tween()
	if delay > 0.0:
		_flip_tween.tween_interval(delay)
	_flip_tween.tween_property(self, "scale:x", 0.01, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func() -> void:
		set_face_down(false)
		var sfx := _sfx()
		if sfx != null:
			sfx.play_card_draw(0)
	)
	_flip_tween.tween_property(self, "scale:x", 1.0, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func set_elevated(elevated: bool) -> void:
	if _elevated == elevated:
		return
	_elevated = elevated
	queue_redraw()

func set_hovered_visual(hov: bool) -> void:
	if _hovered == hov:
		return
	_hovered = hov
	queue_redraw()

func set_selected(sel: bool) -> void:
	if _selected == sel:
		return
	_selected = sel
	queue_redraw()

func get_card_id() -> String:
	return _card_id

func get_card_type() -> String:
	return _card_type

func get_target_mode() -> String:
	return _target_mode

func get_card_data() -> Dictionary:
	return _data

func is_playable() -> bool:
	return _playable

# ==================== 交互事件 ====================

func _on_mouse_entered() -> void:
	_hovered = true
	card_hovered.emit(_card_id, true)
	queue_redraw()

func _on_mouse_exited() -> void:
	_hovered = false
	card_hovered.emit(_card_id, false)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not _face_down and _blue_btn_rect.size.x > 0.0 and _blue_btn_rect.has_point(mb.position):
				if _blue_ready and not _blue_used:
					blue_action_requested.emit(_card_id)
					accept_event()
					return
			if not _face_down and _redeem_btn_rect.size.x > 0.0 and _redeem_btn_rect.has_point(mb.position):
				token_redeem_requested.emit(_card_id)
				accept_event()
				return
			card_pressed.emit(_card_id)
			accept_event()

# ==================== 文本预排版 ====================

func _clean_text(raw: String) -> String:
	return raw.replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，").strip_edges()

func _update_foil_tint() -> void:
	if foil_material == null:
		return
	var tint := Color("#22b8cf")
	var intensity := 0.36
	match _card_type:
		"green":
			tint = Color("#19b38b")
		"blue":
			tint = Color("#46d6c9")
			intensity = 0.44
		"red":
			tint = Color("#eb5e73")
		"role":
			tint = Color("#38bdf8")
			intensity = 0.50
		"talent":
			tint = Color("#a78bfa")
			intensity = 0.46
	if String(_data.get("pack", "")) == "memory":
		intensity = maxf(intensity, 0.48)
	foil_material.set_shader_parameter("tint_color", tint)
	foil_material.set_shader_parameter("foil_intensity", intensity)

func _rebuild_text_layout() -> void:
	_rule_blocks.clear()
	_quote_paragraph = null
	_quote_box_size = Vector2.ZERO
	_blue_btn_rect = Rect2()
	_redeem_btn_rect = Rect2()

	var db := _db()
	if _data.is_empty() or _compact_mode or db == null:
		return

	var raw_entries: Array[Dictionary] = []
	var ui_txt: Dictionary = _data.get("uiText", {})

	if _card_kind == "card":
		var imm := _clean_text(String(ui_txt.get("immediateText", "")))
		var pas := _clean_text(String(ui_txt.get("passiveText", "")))
		var act := _clean_text(String(ui_txt.get("blueActionText", "")))
		var red := _clean_text(String(ui_txt.get("redeemText", "")))
		var vpt := _clean_text(String(ui_txt.get("vpText", "")))

		if imm != "":
			raw_entries.append({"kind": "immediate", "text": imm})
		if pas != "":
			raw_entries.append({"kind": "passive", "text": pas})
		if act != "":
			raw_entries.append({"kind": "action", "text": "→ " + act})
		if red != "":
			raw_entries.append({"kind": "note", "text": red})
		if vpt != "":
			raw_entries.append({"kind": "vp", "text": vpt})
	elif _card_kind == "role":
		var r_pas := _clean_text(String(ui_txt.get("passiveText", "")))
		var r_act := _clean_text(String(ui_txt.get("actionText", "")))
		if r_pas != "":
			raw_entries.append({"kind": "passive", "text": r_pas})
		if r_act != "":
			raw_entries.append({"kind": "action", "text": "→ " + r_act})
	elif _card_kind == "talent":
		var t_eff := _clean_text(String(ui_txt.get("effectText", "")))
		if t_eff != "":
			raw_entries.append({"kind": "immediate", "text": t_eff})

	var req_str := _get_req_text()
	var top_y := 134.0 if req_str != "" else 113.0
	var bottom_y := 240.0
	var avail_h := maxf(40.0, bottom_y - top_y - 8.0)
	var inner_w := maxf(80.0, size.x - 28.0)

	var candidate_sizes: Array[int] = [11, 10, 9]
	for fsz in candidate_sizes:
		var built: Array[Dictionary] = []
		var total_h := 0.0
		for entry in raw_entries:
			var tp := TextParagraph.new()
			tp.width = inner_w - 8.0
			tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
			var fnt: Font = _db().font_bold if String(entry["kind"]) == "action" else _db().font_sans
			if fnt != null:
				tp.add_string(String(entry["text"]), fnt, fsz)
			var bh := tp.get_size().y + 5.0
			built.append({
				"kind": entry["kind"],
				"tp": tp,
				"height": bh
			})
			total_h += bh + 3.0
		_rule_blocks = built
		if total_h <= avail_h or fsz == 9:
			break

	# 台词浮签预排版
	var quote_raw := _clean_text(String(_data.get("memoryQuote", _data.get("quote", ""))))
	if quote_raw != "" and _db().font_sans != null:
		var qtp := TextParagraph.new()
		qtp.width = 186.0
		qtp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
		qtp.max_lines_visible = 4
		qtp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		qtp.add_string("「" + quote_raw + "」", _db().font_sans, 10)
		_quote_paragraph = qtp
		_quote_box_size = Vector2(202.0, qtp.get_size().y + 14.0)

func _get_req_text() -> String:
	if _card_kind != "card":
		return ""
	var ui_txt: Dictionary = _data.get("uiText", {})
	return _clean_text(String(ui_txt.get("reqText", "")))

# ==================== 多层次精细手绘渲染 ====================

func _draw() -> void:
	if _db() == null:
		return
	if _rule_blocks.is_empty() and not _data.is_empty() and not _compact_mode:
		_rebuild_text_layout()
	if _face_down:
		_draw_card_back()
		return
	if _compact_mode:
		_draw_compact_card()
		return
	_draw_full_card()

func _draw_card_back() -> void:
	var w := size.x
	var h := size.y
	var r := 8.0 if _compact_mode else 10.0

	_draw_shadow_layers(w, h, r)

	# 圣心医院深石板绝密病历卡背底板
	_draw_rrect_filled(Rect2(0, 2, w, h), r, Color("#060c10"))
	_draw_rrect_filled(Rect2(0, 0, w, h), r, Color("#0f1c26"))
	_draw_rrect_filled(Rect2(4, 4, w - 8, h - 8), maxf(4.0, r - 2.0), Color("#142533"))
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, Color("#3b566b"), 1.4)
	_draw_rrect_stroke(Rect2(6.0, 6.0, w - 12.0, h - 12.0), maxf(3.0, r - 3.0), Color("#2c4659"), 1.0)

	# 建筑测绘斜向微网格与四角定位准星
	var grid_col := Color("#46d6c9", 0.055)
	var step := 16.0
	var gx := 12.0
	while gx < w - 12.0:
		draw_line(Vector2(gx, 10.0), Vector2(gx, h - 10.0), grid_col, 1.0)
		gx += step
	var gy := 12.0
	while gy < h - 12.0:
		draw_line(Vector2(10.0, gy), Vector2(w - 10.0, gy), grid_col, 1.0)
		gy += step

	var mark_col := Color("#6b8ba4", 0.65)
	var corners := [
		Vector2(12, 12), Vector2(w - 12, 12),
		Vector2(12, h - 12), Vector2(w - 12, h - 12)
	]
	for cp in corners:
		var sx := 6.0 if cp.x < w * 0.5 else -6.0
		var sy := 6.0 if cp.y < h * 0.5 else -6.0
		draw_line(cp, cp + Vector2(sx, 0), mark_col, 1.4)
		draw_line(cp, cp + Vector2(0, sy), mark_col, 1.4)

	# 院方倒垂双叉树徽章同心封印环
	var center := Vector2(w * 0.5, h * 0.5)
	var outer_r := minf(w, h) * 0.28
	draw_circle(center, outer_r + 5.0, Color("#0a141c", 0.7))
	draw_arc(center, outer_r + 4.0, 0.0, TAU, 48, Color("#3a5970", 0.75), 1.2, true)
	draw_arc(center, outer_r, 0.0, TAU, 48, Color("#46d6c9", 0.42), 1.5, true)
	draw_circle(center, outer_r - 3.0, Color("#10202b"))

	var emblem_tex: Texture2D = _db().get_icon("tree_emblem")
	if emblem_tex != null:
		var esz := outer_r * 1.45
		draw_texture_rect(emblem_tex, Rect2(center - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false)

func _draw_compact_card() -> void:
	var w := size.x
	var h := size.y
	var r := 8.0

	_draw_shadow_layers(w, h, r)

	if _selected:
		_draw_rrect_filled(Rect2(-2.5, -2.5, w + 5.0, h + 5.0), r + 2.0, Color("#22b8cf", 0.32))

	# 厚卡纸底板 + 顶边 1px 纯白高光
	_draw_rrect_filled(Rect2(0, 2.0, w, h), r, Color("#b6c6d4"))
	_draw_rrect_filled(Rect2(0, 0, w, h), r, Color("#f7fafc"))
	draw_line(Vector2(7, 1.2), Vector2(w - 7, 1.2), Color(1, 1, 1, 0.95), 1.2)

	# 常驻蓝牌顶部深石板与青绿灯带
	var hdr_col := Color("#163244") if _card_type == "blue" else _get_accent_color()
	_draw_rrect_filled(Rect2(1, 1, w - 2, 26), r - 1.0, hdr_col)
	draw_rect(Rect2(1, 16, w - 2, 11), hdr_col)

	var card_title := _clean_text(String(_data.get("name", "未命名")))
	# 右上角标志徽章（最多展示 2 枚，方便常驻区一眼统计标志）
	var tags: Array = _data.get("tags", [])
	var show_tags := mini(tags.size(), 2)
	for ti in range(show_tags):
		var t_key := String(tags[show_tags - 1 - ti])
		var tag_tex: Texture2D = _db().get_tag_icon(t_key)
		if tag_tex != null:
			draw_texture_rect(tag_tex, Rect2(w - 22.0 - float(ti) * 18.0, 4.5, 17.5, 17.5), false)

	if _db().font_bold != null:
		var max_tw := w - 14.0 - float(show_tags) * 18.0
		draw_string(
			_db().font_bold,
			Vector2(8, 19),
			card_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(52.0, max_tw),
			12,
			Color("#f1f5f9")
		)

	# 中部深石板微型监护窗 + 常驻简明能力摘录
	var strip_rect := Rect2(7, 31, w - 14, 29)
	_draw_rrect_filled(strip_rect, 5.0, Color("#10202b"))
	_draw_rrect_stroke(strip_rect, 5.0, Color("#29485c"), 1.0)
	_draw_blue_waveform(strip_rect, 0.45)

	var ui_txt_c: Dictionary = _data.get("uiText", {})
	var brief_line := _clean_text(String(ui_txt_c.get("blueActionText", "")))
	if brief_line != "":
		brief_line = "→ " + brief_line
	else:
		brief_line = _clean_text(String(ui_txt_c.get("passiveText", "")).replace("被动：", ""))
	if brief_line != "" and _db().font_sans != null:
		draw_string(_db().font_sans, Vector2(strip_rect.position.x + 6.0, strip_rect.position.y + 19.0), brief_line, HORIZONTAL_ALIGNMENT_LEFT, strip_rect.size.x - 12.0, 10, Color("#e2f8f5", 0.94))

	# 物品牌标记计数胶囊
	if _has_token_slot:
		var tok_rect := Rect2(8, 64, 68, 21)
		_draw_rrect_filled(tok_rect, 5.0, Color("#eef5f9"))
		_draw_rrect_stroke(tok_rect, 5.0, Color("#9bb3c7"), 1.0)
		var tok_icon: Texture2D = _db().get_res_icon("itemToken")
		if tok_icon != null:
			draw_texture_rect(tok_icon, Rect2(11, 67, 15, 15), false)
		var tok_label := _clean_text(String(_data.get("tokenName", "")))
		var num_str := (tok_label + " " + str(_tokens)).strip_edges()
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(28, 79), num_str, HORIZONTAL_ALIGNMENT_LEFT, 45.0, 10, Color("#15202a"))

	# 今日主动技能就绪呼吸灯与动作按钮
	var has_blue_act := _data.has("blueAction") and typeof(_data["blueAction"]) == TYPE_DICTIONARY and not (_data["blueAction"] as Dictionary).is_empty()
	if has_blue_act:
		_blue_btn_rect = Rect2(w - 64, 63, 56, 22)
		var pulse := 0.5 + 0.5 * sin(_anim_time * 4.2)
		if _blue_used:
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#e2e8f0"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#cbd5e1"), 1.0)
			draw_circle(Vector2(_blue_btn_rect.position.x + 10, _blue_btn_rect.position.y + 11), 3.5, Color("#94a3b8"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 18, _blue_btn_rect.position.y + 15), "已用", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 10, Color("#64748b"))
		elif _blue_ready:
			_draw_rrect_filled(Rect2(_blue_btn_rect.position - Vector2(2, 2), _blue_btn_rect.size + Vector2(4, 4)), 6.0, Color("#22b8cf", 0.18 + 0.22 * pulse))
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#118480"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#5eead4"), 1.2)
			draw_circle(Vector2(_blue_btn_rect.position.x + 10, _blue_btn_rect.position.y + 11), 4.0, Color("#a7f3d0"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 18, _blue_btn_rect.position.y + 15), "激活", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 10, Color("#ffffff"))
		else:
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#dce6ee"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#b6c6d4"), 1.0)
			draw_circle(Vector2(_blue_btn_rect.position.x + 10, _blue_btn_rect.position.y + 11), 3.5, Color("#647687"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 18, _blue_btn_rect.position.y + 15), "待命", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 10, Color("#475569"))
	else:
		# 纯常驻被动呼吸微灯
		var calm := 0.5 + 0.5 * sin(_anim_time * 2.2)
		var dot_pos := Vector2(w - 15, 74)
		draw_circle(dot_pos, 5.5, Color("#46d6c9", 0.14 + 0.14 * calm))
		draw_circle(dot_pos, 3.0, Color("#138784"))

	var border_col := Color("#138784") if (_selected or _hovered) else Color("#b8c8d6")
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, border_col, 1.5 if _selected else 1.1)

func _draw_full_card() -> void:
	var w := size.x
	var h := size.y
	var r := 10.0

	_draw_shadow_layers(w, h, r)

	# 选中/可出牌青绿微光边缘
	if _selected:
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color("#22b8cf", 0.36))
	elif _playable and (_hovered or _elevated):
		_draw_rrect_filled(Rect2(-2.0, -2.0, w + 4.0, h + 4.0), r + 2.0, Color("#138784", 0.24))

	# 冷瓷厚卡纸立体切边 + 主卡纸面 + 顶部 1px 纯白高光边
	_draw_rrect_filled(Rect2(0, 2.5, w, h), r, Color("#b2c2d0"))
	var paper_col := Color("#f7fafc") if _playable else Color("#edf2f6")
	_draw_rrect_filled(Rect2(0, 0, w, h), r, paper_col)

	# 顶部牌头色带
	_draw_header_band(w)

	# 顶部 1px 纯白内高光
	draw_line(Vector2(9.0, 1.2), Vector2(w - 9.0, 1.2), Color(1.0, 1.0, 1.0, 0.92), 1.2)

	# 左上费用盾章 + 牌名 + 右上圆形标志章
	_draw_header_contents(w)

	# 中部动态临床插画窗
	var art_rect := Rect2(8.0, 40.0, w - 16.0, 68.0)
	_draw_clinical_art_window(art_rect)

	# 下半部前置条件胶囊 + 自动折行规则栏
	_draw_rules_section(w)

	# 底部左角章节胶囊 + 右角因果力树徽章
	_draw_footer_section(w, h)

	# 外框线
	var outer_border := _get_outer_border_color()
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, outer_border, 2.0 if _selected else 1.25)

	# 选中勾标
	if _selected:
		var chk_c := Vector2(w - 14.0, h - 14.0)
		draw_circle(chk_c, 9.0, Color("#118480"))
		draw_arc(chk_c, 9.0, 0.0, TAU, 24, Color("#ffffff"), 1.4, true)
		draw_polyline(PackedVector2Array([
			chk_c + Vector2(-4.0, 0.2),
			chk_c + Vector2(-1.2, 3.2),
			chk_c + Vector2(4.4, -3.2)
		]), Color("#ffffff"), 2.0, true)

	# 不可出牌原因轻胶囊（仅悬停时在卡顶提示）
	if not _playable and _hovered and _reason != "" and _db().font_bold != null:
		var rw := minf(w - 12.0, _db().font_bold.get_string_size(_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0)
		var rrect := Rect2((w - rw) * 0.5, -24.0, rw, 20.0)
		_draw_rrect_filled(rrect, 6.0, Color("#1e1b24", 0.94))
		_draw_rrect_stroke(rrect, 6.0, Color("#e11d48"), 1.1)
		draw_string(_db().font_bold, Vector2(rrect.position.x + 9.0, rrect.position.y + 14.0), _reason, HORIZONTAL_ALIGNMENT_LEFT, rw - 14.0, 10, Color("#fecdd3"))
	elif (_hovered or _show_quote) and _quote_paragraph != null:
		_draw_floating_quote(w)

func _draw_shadow_layers(w: float, h: float, r: float) -> void:
	if _hovered or _elevated:
		_draw_rrect_filled(Rect2(4.0, 15.0, w, h), r + 2.0, Color(0.04, 0.08, 0.12, 0.09))
		_draw_rrect_filled(Rect2(2.5, 9.5, w, h), r + 1.0, Color(0.04, 0.08, 0.12, 0.14))
		_draw_rrect_filled(Rect2(1.0, 4.0, w, h), r, Color(0.04, 0.08, 0.12, 0.18))
	else:
		_draw_rrect_filled(Rect2(1.5, 4.0, w, h), r + 0.5, Color(0.04, 0.08, 0.12, 0.10))
		_draw_rrect_filled(Rect2(0.5, 1.8, w, h), r, Color(0.04, 0.08, 0.12, 0.14))

func _draw_header_band(w: float) -> void:
	var band_bg := Color("#e5f4ee")
	var top_bar := Color("#0f8a6f")
	match _card_type:
		"green":
			band_bg = Color("#e5f4ee")
			top_bar = Color("#0f8a6f")
		"blue":
			band_bg = Color("#e3edf7")
			top_bar = Color("#163244")
		"red":
			band_bg = Color("#fbeaed")
			top_bar = Color("#be344b")
		"role":
			band_bg = Color("#132430")
			top_bar = Color("#22b8cf")
		"talent":
			band_bg = Color("#eae8f8")
			top_bar = Color("#6d28d9")

	_draw_rrect_filled(Rect2(1.0, 1.0, w - 2.0, 37.0), 9.0, band_bg)
	draw_rect(Rect2(1.0, 22.0, w - 2.0, 16.0), band_bg)
	_draw_rrect_filled(Rect2(2.0, 1.0, w - 4.0, 4.0), 3.0, top_bar)
	draw_line(Vector2(4.0, 38.0), Vector2(w - 4.0, 38.0), Color("#c8d5e0"), 1.0)

func _draw_header_contents(w: float) -> void:
	var title_x := 10.0
	var title_col := Color("#f1f5f9") if _card_kind == "role" else Color("#111c24")

	# 1. 左上角体力八角盾章（支持折后价双章对比）
	if _card_kind == "card":
		var discounted := _effective_cost < _base_cost
		if discounted:
			var muted_tex: Texture2D = _db().get_icon("plate_stamina_muted")
			var mint_tex: Texture2D = _db().get_icon("plate_stamina_mint")
			if muted_tex != null:
				draw_texture_rect(muted_tex, Rect2(5.0, 11.0, 20.0, 20.0), false)
			_draw_centered_num(Vector2(15.0, 21.0), str(_base_cost), 10, Color("#475569"), Color(1, 1, 1, 0.7))
			draw_line(Vector2(7.0, 26.0), Vector2(23.0, 15.0), Color("#be344b"), 1.7, true)

			if mint_tex != null:
				draw_texture_rect(mint_tex, Rect2(23.0, 6.0, 28.0, 28.0), false)
			_draw_centered_num(Vector2(37.0, 20.0), str(_effective_cost), 14, Color("#064e3b"), Color("#ecfdf5"))
			title_x = 54.0
		else:
			var gold_tex: Texture2D = _db().get_icon("plate_stamina_gold")
			if gold_tex != null:
				draw_texture_rect(gold_tex, Rect2(6.0, 5.0, 30.0, 30.0), false)
			_draw_centered_num(Vector2(21.0, 20.0), str(_effective_cost), 14, Color("#15202a"), Color("#fef9c3"))
			title_x = 40.0
	elif _card_kind == "talent":
		var mem_tex: Texture2D = _db().get_res_icon("psy")
		if mem_tex != null:
			draw_texture_rect(mem_tex, Rect2(8.0, 10.0, 20.0, 20.0), false)
		title_x = 32.0

	# 2. 右上角圆形标志徽章组
	var tags: Array = _data.get("tags", [])
	var tag_count := mini(tags.size(), 3)
	var tag_sz := 20.0
	var tag_step := 18.0 if tag_count >= 3 else 21.0
	var right_limit := w - 6.0
	for i in range(tag_count):
		var t_key := String(tags[tag_count - 1 - i])
		var t_tex: Texture2D = _db().get_tag_icon(t_key)
		var tx := right_limit - tag_sz - float(i) * tag_step
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(tx, 10.0, tag_sz, tag_sz), false)

	var tags_left_x := right_limit - float(tag_count) * tag_step - 3.0 if tag_count > 0 else w - 8.0
	var avail_title_w := maxf(36.0, tags_left_x - title_x)

	# 3. 居中偏左清晰粗体牌名
	var card_title := _clean_text(String(_data.get("name", "")))
	if _db().font_bold != null and card_title != "":
		var t_fsz := 13
		if card_title.length() >= 7:
			t_fsz = 11
		elif card_title.length() >= 5 and avail_title_w < 76.0:
			t_fsz = 12
		draw_string(
			_db().font_bold,
			Vector2(title_x, 25.0),
			card_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			avail_title_w,
			t_fsz,
			title_col
		)

func _draw_clinical_art_window(rect: Rect2) -> void:
	if _card_kind == "role":
		_draw_role_vital_window(rect)
		return
	if _card_kind == "talent":
		_draw_talent_art_window(rect)
		return

	var tags: Array = _data.get("tags", [])
	var art_tag := _pick_art_tag(tags)
	var center := rect.position + rect.size * 0.5

	match _card_type:
		"green":
			# 绿牌：浅青方格监护纸底 + 动态缓慢流动的心电体征折线 + 居中主标志大徽章
			_draw_rrect_filled(rect, 6.0, Color("#e8f6f0"))
			var g_col := Color("#1d8a6c", 0.11)
			var gx := rect.position.x + 12.0
			while gx < rect.end.x - 2.0:
				draw_line(Vector2(gx, rect.position.y + 2.0), Vector2(gx, rect.end.y - 2.0), g_col, 1.0)
				gx += 12.0
			var gy := rect.position.y + 11.0
			while gy < rect.end.y - 2.0:
				draw_line(Vector2(rect.position.x + 2.0, gy), Vector2(rect.end.x - 2.0, gy), g_col, 1.0)
				gy += 11.0

			draw_arc(center, 24.0, 0.0, TAU, 40, Color("#1d8a6c", 0.18), 1.1, true)
			_draw_green_ecg_waveform(rect)
			draw_circle(center, 21.0, Color(0.97, 1.0, 0.99, 0.82))
			_draw_center_emblem(center, art_tag, 38.0)
			_draw_rrect_stroke(rect, 6.0, Color("#9fd0bf"), 1.1)

		"blue":
			# 蓝牌：深石板监护仪黑底 (#10202b) + 发光青色持续监测波形 + 居中主标志大徽章
			_draw_rrect_filled(rect, 6.0, Color("#10202b"))
			draw_line(Vector2(rect.position.x + 4.0, rect.position.y + 12.0), Vector2(rect.end.x - 4.0, rect.position.y + 12.0), Color("#46d6c9", 0.13), 1.0)
			draw_line(Vector2(rect.position.x + 4.0, rect.end.y - 12.0), Vector2(rect.end.x - 4.0, rect.end.y - 12.0), Color("#46d6c9", 0.13), 1.0)

			var scan_x := rect.position.x + 8.0 + fmod(_anim_time * 36.0, rect.size.x - 16.0)
			draw_line(Vector2(scan_x, rect.position.y + 3.0), Vector2(scan_x, rect.end.y - 3.0), Color("#46d6c9", 0.14), 6.0)

			_draw_blue_waveform(rect, 1.0)
			draw_circle(center, 22.0, Color("#0d1a24", 0.88))
			draw_arc(center, 23.0, 0.0, TAU, 40, Color("#46d6c9", 0.45), 1.3, true)
			_draw_center_emblem(center, art_tag, 38.0)
			_draw_rrect_stroke(rect, 6.0, Color("#294d63"), 1.2)

		_:
			# 红牌：浅绯红底 + 动态扩散的警报同心圆环 + 居中主标志大徽章
			_draw_rrect_filled(rect, 6.0, Color("#fdedf0"))
			for i in range(3):
				var phase := fmod(_anim_time * 0.46 + float(i) * 0.3333, 1.0)
				var rad := lerpf(13.0, 52.0, phase)
				var alpha := (1.0 - phase) * 0.38
				if rad < rect.size.x * 0.48:
					draw_arc(center, rad, 0.0, TAU, 44, Color("#c13a50", alpha), 1.6, true)

			var tick_col := Color("#c13a50", 0.36)
			draw_line(Vector2(rect.position.x + 12.0, center.y), Vector2(rect.position.x + 28.0, center.y), tick_col, 1.3)
			draw_line(Vector2(rect.end.x - 28.0, center.y), Vector2(rect.end.x - 12.0, center.y), tick_col, 1.3)
			draw_line(Vector2(center.x, rect.position.y + 4.0), Vector2(center.x, rect.position.y + 11.0), tick_col, 1.3)
			draw_line(Vector2(center.x, rect.end.y - 11.0), Vector2(center.x, rect.end.y - 4.0), tick_col, 1.3)

			draw_circle(center, 21.0, Color(1.0, 0.97, 0.98, 0.85))
			_draw_center_emblem(center, art_tag, 38.0)
			_draw_rrect_stroke(rect, 6.0, Color("#e4aab5"), 1.1)

	# 插画窗右上物品牌专属标记计数器
	if _has_token_slot:
		var t_name := _clean_text(String(_data.get("tokenName", "")))
		var t_str := (t_name + " " + str(_tokens)).strip_edges()
		var pill_w := 56.0 if t_name != "" else 36.0
		var pill := Rect2(rect.end.x - pill_w - 4.0, rect.position.y + 4.0, pill_w, 18.0)
		_draw_rrect_filled(pill, 9.0, Color("#0f1c26", 0.86))
		_draw_rrect_stroke(pill, 9.0, Color("#5eead4", 0.65), 1.0)
		var tok_tex: Texture2D = _db().get_res_icon("itemToken")
		if tok_tex != null:
			draw_texture_rect(tok_tex, Rect2(pill.position.x + 4.0, pill.position.y + 2.5, 13.0, 13.0), false)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(pill.position.x + 19.0, pill.position.y + 13.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, pill_w - 22.0, 9, Color("#f1f5f9"))

func _draw_green_ecg_waveform(rect: Rect2) -> void:
	var pts := PackedVector2Array()
	var count := 48
	var y_mid := rect.position.y + rect.size.y * 0.56
	var shift := fmod(_anim_time * 0.30, 1.0)
	for i in range(count + 1):
		var u := float(i) / float(count)
		var x := lerpf(rect.position.x + 4.0, rect.end.x - 4.0, u)
		var w_pos := fmod(u * 2.0 - shift + 2.0, 1.0)
		var dy := 0.0
		if w_pos > 0.36 and w_pos < 0.42:
			dy = -4.0 * sin((w_pos - 0.36) / 0.06 * PI)
		elif w_pos >= 0.44 and w_pos < 0.48:
			dy = 5.0 * sin((w_pos - 0.44) / 0.04 * PI)
		elif w_pos >= 0.48 and w_pos < 0.54:
			dy = -17.0 * sin((w_pos - 0.48) / 0.06 * PI)
		elif w_pos >= 0.54 and w_pos < 0.59:
			dy = 9.0 * sin((w_pos - 0.54) / 0.05 * PI)
		elif w_pos >= 0.63 and w_pos < 0.73:
			dy = -5.5 * sin((w_pos - 0.63) / 0.10 * PI)
		pts.append(Vector2(x, y_mid + dy))
	draw_polyline(pts, Color("#1d8a6c", 0.22), 3.6, true)
	draw_polyline(pts, Color("#158065", 0.82), 1.6, true)

func _draw_blue_waveform(rect: Rect2, amp_scale: float) -> void:
	var pts := PackedVector2Array()
	var count := 44
	var y_mid := rect.position.y + rect.size.y * 0.52
	var shift := _anim_time * 2.6
	for i in range(count + 1):
		var u := float(i) / float(count)
		var x := lerpf(rect.position.x + 4.0, rect.end.x - 4.0, u)
		var ph := u * TAU * 2.0 - shift
		var dy := (sin(ph) * 6.5 + sin(ph * 2.0 + 0.8) * 3.8) * amp_scale
		pts.append(Vector2(x, y_mid + dy))
	draw_polyline(pts, Color("#46d6c9", 0.24), 4.2, true)
	draw_polyline(pts, Color("#5ce8dc", 0.90), 1.6, true)

func _draw_role_vital_window(rect: Rect2) -> void:
	_draw_rrect_filled(rect, 6.0, Color("#10202b"))
	_draw_rrect_stroke(rect, 6.0, Color("#2c4c63"), 1.1)

	var sta := int(_data.get("startingStamina", 0))
	var san := int(_data.get("startingSanity", 0))
	var sta_tex: Texture2D = _db().get_res_icon("stamina")
	var san_tex: Texture2D = _db().get_res_icon("sanity")

	if sta_tex != null:
		draw_texture_rect(sta_tex, Rect2(rect.position.x + 10.0, rect.position.y + 9.0, 20.0, 20.0), false)
	if _db().font_sans != null:
		draw_string(_db().font_sans, Vector2(rect.position.x + 33.0, rect.position.y + 23.0), "体力", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 11, Color("#cbd5e1"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(rect.position.x + 59.0, rect.position.y + 24.0), str(sta), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 15, Color("#fbbf24"))

	if san_tex != null:
		draw_texture_rect(san_tex, Rect2(rect.position.x + 92.0, rect.position.y + 9.0, 20.0, 20.0), false)
	if _db().font_sans != null:
		draw_string(_db().font_sans, Vector2(rect.position.x + 115.0, rect.position.y + 23.0), "理智", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 11, Color("#cbd5e1"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(rect.position.x + 141.0, rect.position.y + 24.0), str(san), HORIZONTAL_ALIGNMENT_LEFT, 32.0, 15, Color("#5eead4"))

	draw_line(Vector2(rect.position.x + 8.0, rect.position.y + 36.0), Vector2(rect.end.x - 8.0, rect.position.y + 36.0), Color("#264357"), 1.0)

	# 起始属性与资源小胶囊
	var chips: Array[Dictionary] = []
	var attrs: Dictionary = _data.get("startingAttributes", {})
	for ak in attrs.keys():
		var aval := int(attrs[ak])
		if aval != 0:
			var sign_s := "+" if aval > 0 else ""
			chips.append({"label": _db().attr_label(String(ak)) + " " + sign_s + str(aval), "col": Color("#38bdf8")})
	var res_d: Dictionary = _data.get("startingResources", {})
	for rk in res_d.keys():
		var rval := int(res_d[rk])
		if rval != 0:
			chips.append({"label": _db().res_label(String(rk)) + " +" + str(rval), "col": Color("#a7f3d0")})

	var cx := rect.position.x + 8.0
	for ch in chips:
		var lbl := String(ch["label"])
		var cw := 50.0
		if _db().font_bold != null:
			cw = _db().font_bold.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
		if cx + cw > rect.end.x - 6.0:
			break
		var crect := Rect2(cx, rect.position.y + 42.0, cw, 20.0)
		_draw_rrect_filled(crect, 4.0, Color("#193142"))
		_draw_rrect_stroke(crect, 4.0, Color("#355970"), 1.0)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(cx + 6.0, rect.position.y + 56.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, cw - 8.0, 10, ch["col"] as Color)
		cx += cw + 5.0

func _draw_talent_art_window(rect: Rect2) -> void:
	_draw_rrect_filled(rect, 6.0, Color("#eef2fa"))
	var center := rect.position + rect.size * 0.5
	for i in range(2):
		var r_wave := 24.0 + float(i) * 11.0 + sin(_anim_time * 2.2 + float(i)) * 2.0
		draw_arc(center, r_wave, -0.7, 0.7, 20, Color("#6d28d9", 0.22), 1.4, true)
		draw_arc(center, r_wave, PI - 0.7, PI + 0.7, 20, Color("#6d28d9", 0.22), 1.4, true)
	draw_circle(center, 21.0, Color(1, 1, 1, 0.86))
	var tags: Array = _data.get("tags", [])
	_draw_center_emblem(center, _pick_art_tag(tags), 38.0)
	_draw_rrect_stroke(rect, 6.0, Color("#c4cde0"), 1.1)

func _draw_center_emblem(center: Vector2, tag_key: String, esz: float) -> void:
	var tex: Texture2D = null
	if tag_key != "":
		tex = _db().get_tag_icon(tag_key)
	if tex == null:
		tex = _db().get_icon("tree_emblem")
	if tex != null:
		draw_circle(center + Vector2(0, 1.5), esz * 0.5, Color(0, 0, 0, 0.12))
		draw_texture_rect(tex, Rect2(center - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false)

func _draw_rules_section(w: float) -> void:
	var req_str := _get_req_text()
	var box_top := 112.0

	if req_str != "":
		var req_rect := Rect2(8.0, 112.0, w - 16.0, 19.0)
		_draw_rrect_filled(req_rect, 5.0, Color("#fef2f2"))
		_draw_rrect_stroke(req_rect, 5.0, Color("#f43f5e", 0.65), 1.0)
		_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 4.0, req_rect.size.y), 2.0, Color("#e11d48"))
		if _db().font_bold != null:
			draw_string(
				_db().font_bold,
				Vector2(req_rect.position.x + 8.0, req_rect.position.y + 13.5),
				req_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				req_rect.size.x - 12.0,
				10,
				Color("#9f1239")
			)
		box_top = 134.0

	var rule_rect := Rect2(8.0, box_top, w - 16.0, 240.0 - box_top)
	_draw_rrect_filled(rule_rect, 6.0, Color("#f1f5f9"))
	_draw_rrect_stroke(rule_rect, 6.0, Color("#d5e0ea"), 1.0)

	var cur_y := rule_rect.position.y + 5.0
	var max_y := rule_rect.end.y - 3.0
	for blk in _rule_blocks:
		var bh := float(blk["height"])
		if cur_y + 8.0 > max_y:
			break
		var kind := String(blk["kind"])
		var tp: TextParagraph = blk["tp"]
		var text_col := Color("#15202a")
		if kind == "passive":
			var bg_h := minf(bh, max_y - cur_y)
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 1.0, rule_rect.size.x - 6.0, bg_h), 4.0, Color("#e2edf7"))
			draw_rect(Rect2(rule_rect.position.x + 3.0, cur_y - 1.0, 2.5, bg_h), Color("#2b72b8"))
			text_col = Color("#163d66")
		elif kind == "action":
			var bg_h2 := minf(bh, max_y - cur_y)
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 1.0, rule_rect.size.x - 6.0, bg_h2), 4.0, Color("#e0f4f1"))
			draw_rect(Rect2(rule_rect.position.x + 3.0, cur_y - 1.0, 2.5, bg_h2), Color("#118480"))
			text_col = Color("#0c4f4d")
		elif kind == "vp":
			text_col = Color("#6b4c10")
		elif kind == "note":
			text_col = Color("#475569")

		tp.draw(get_canvas_item(), Vector2(rule_rect.position.x + 8.0, cur_y + 1.0), text_col)
		cur_y += bh + 3.0

func _draw_footer_section(w: float, h: float) -> void:
	var fy := h - 24.0

	# 左下角：记忆章节胶囊 或 编号
	var pack_str := String(_data.get("pack", ""))
	var ep_raw := String(_data.get("storyEpisode", ""))
	if pack_str == "memory" or ep_raw != "":
		var ep_label := String(EPISODE_SHORT_NAMES.get(ep_raw, ep_raw if ep_raw != "" else "记忆"))
		var cap_w := 56.0
		if _db().font_bold != null:
			cap_w = _db().font_bold.get_string_size(ep_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 24.0
		var cap_rect := Rect2(8.0, fy + 2.0, cap_w, 18.0)
		_draw_rrect_filled(cap_rect, 9.0, Color("#eef2ff"))
		_draw_rrect_stroke(cap_rect, 9.0, Color("#a5b4fc"), 1.0)
		var mem_icon: Texture2D = _db().get_res_icon("memory")
		if mem_icon != null:
			draw_texture_rect(mem_icon, Rect2(cap_rect.position.x + 4.0, cap_rect.position.y + 3.0, 12.0, 12.0), false)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(cap_rect.position.x + 18.0, cap_rect.position.y + 13.0), ep_label, HORIZONTAL_ALIGNMENT_LEFT, cap_w - 20.0, 10, Color("#4338ca"))
	else:
		var code_str := String(_data.get("code", _card_id))
		if _db().font_num != null and code_str != "":
			draw_string(_db().font_num, Vector2(10.0, fy + 15.0), code_str, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 10, Color("#8798a8"))

	# 中部可选操作提示签
	if _action_label != "" and _playable and _db().font_bold != null:
		var aw := _db().font_bold.get_string_size(_action_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
		var arect := Rect2((w - aw) * 0.5, fy + 2.0, aw, 18.0)
		_draw_rrect_filled(arect, 9.0, Color("#118480"))
		draw_string(_db().font_bold, Vector2(arect.position.x + 7.0, arect.position.y + 13.0), _action_label, HORIZONTAL_ALIGNMENT_LEFT, aw - 10.0, 10, Color("#ffffff"))

	# 右下角：院方倒垂双叉树徽章 + VP 分值
	if _data.has("vp") and typeof(_data["vp"]) == TYPE_DICTIONARY:
		var vp_dict: Dictionary = _data["vp"]
		var vp_str := "*"
		if vp_dict.has("fixed"):
			vp_str = "+" + str(int(vp_dict["fixed"]))
		elif vp_dict.has("maxTotal"):
			vp_str = "≤" + str(int(vp_dict["maxTotal"]))

		var vp_rect := Rect2(w - 50.0, fy + 1.0, 42.0, 19.0)
		_draw_rrect_filled(vp_rect, 9.5, Color("#101b22"))
		_draw_rrect_stroke(vp_rect, 9.5, Color("#eab308"), 1.1)
		var tree_tex: Texture2D = _db().get_icon("tree_emblem")
		if tree_tex != null:
			draw_texture_rect(tree_tex, Rect2(vp_rect.position.x + 3.0, vp_rect.position.y + 2.5, 14.0, 14.0), false)
		if _db().font_num != null:
			draw_string(_db().font_num, Vector2(vp_rect.position.x + 19.0, vp_rect.position.y + 14.0), vp_str, HORIZONTAL_ALIGNMENT_CENTER, 20.0, 11, Color("#fde047"))

func _draw_floating_quote(w: float) -> void:
	if _quote_paragraph == null:
		return
	var qw := _quote_box_size.x
	var qh := _quote_box_size.y
	var qrect := Rect2((w - qw) * 0.5, -qh - 7.0, qw, qh)
	_draw_rrect_filled(Rect2(qrect.position + Vector2(1.5, 3.0), qrect.size), 7.0, Color(0, 0, 0, 0.22))
	_draw_rrect_filled(qrect, 7.0, Color("#0f1c26", 0.96))
	_draw_rrect_stroke(qrect, 7.0, Color("#3b5c73"), 1.1)
	_quote_paragraph.draw(get_canvas_item(), qrect.position + Vector2(8.0, 6.0), Color("#dbe7f0"))

# ==================== 绘图几何工具 ====================

func _pick_art_tag(tags: Array) -> String:
	for t in tags:
		var ts := String(t)
		if ts != "event":
			return ts
	if not tags.is_empty():
		return String(tags[0])
	return ""

func _get_accent_color() -> Color:
	match _card_type:
		"green": return GameDBType.COL_GREEN_CARD
		"blue": return GameDBType.COL_BLUE_CARD
		"red": return GameDBType.COL_RED_CARD
		"role": return GameDBType.COL_TEAL_PRIMARY
		"talent": return GameDBType.COL_PSY
	return GameDBType.COL_SLATE_MID

func _get_outer_border_color() -> Color:
	if _selected:
		return Color("#138784")
	if _hovered or _elevated:
		return Color("#22b8cf") if _playable else Color("#94a3b8")
	match _card_type:
		"green": return Color("#9bc4b7")
		"blue": return Color("#95b1c9")
		"red": return Color("#dfa4b0")
		"role": return Color("#6488a4")
		"talent": return Color("#b4a8dc")
	return Color("#c2d0dc")

func _draw_centered_num(center: Vector2, txt: String, fsz: int, fg: Color, outline: Color) -> void:
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	if fnt == null:
		return
	var tsz := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
	var baseline := Vector2(center.x - tsz.x * 0.5, center.y + fsz * 0.36)
	draw_string_outline(fnt, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 3, outline)
	draw_string(fnt, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, fg)

func _build_rrect_pts(rect: Rect2, radius: float) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	if r <= 0.5:
		pts.append(rect.position)
		pts.append(Vector2(rect.end.x, rect.position.y))
		pts.append(rect.end)
		pts.append(Vector2(rect.position.x, rect.end.y))
		return pts
	var segs := 5
	var centers := [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r)
	]
	var start_angles := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for c_idx in range(4):
		var c_pos: Vector2 = centers[c_idx]
		var a0: float = start_angles[c_idx]
		for s in range(segs + 1):
			var ang := a0 + (PI * 0.5) * (float(s) / float(segs))
			pts.append(c_pos + Vector2(cos(ang), sin(ang)) * r)
	return pts

func _draw_rrect_filled(rect: Rect2, radius: float, col: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := _build_rrect_pts(rect, radius)
	if pts.size() >= 3:
		draw_colored_polygon(pts, col)

func _draw_rrect_stroke(rect: Rect2, radius: float, col: Color, width: float = 1.0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := _build_rrect_pts(rect, radius)
	if pts.size() >= 3:
		pts.append(pts[0])
		draw_polyline(pts, col, width, true)
