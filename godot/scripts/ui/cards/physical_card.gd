class_name PhysicalCard
extends Control

## 《白屋 · 逃离圣心医院》实体卡牌组件 v2.1
## 对标《杀戮尖塔 2》与《殖民火星》视觉层级：
## 1. 绿（临床翡翠即时卡）/ 蓝（深靛铆钉常驻仪器板）/ 红（猩红斜纹封条事件卡）/ 八角色专属涂装立绘卡 强区分度廓形
## 2. 彻底废除红斜杠划掉原价，条件已满足时切换沉稳翡翠绿勾，未满足才标警示红
## 3. 异能与信任度标志独占金色切角八边形外框，与左上角体力八边形形成零文字视觉押韵，并支持混合抵扣微胶囊预览
## 4. 卡面下半区以居中大号图形公式芯片为第一视觉主角，台词与补充提示移至右侧悬浮气泡，永不遮挡上方蓝卡区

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

const ATTR_TO_RES := {
	"physique": "stamina",
	"compute": "psy",
	"charm": "trust",
	"freedom": "opp",
	"perception": "clue",
	"scheme": "hazard"
}

const CARD_FOIL_SHADER := preload("res://shaders/card_foil.gdshader")
const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

static var _art_tex_cache: Dictionary = {}

var foil_material: ShaderMaterial
var _cached_db: GameDBType
var _cached_sfx: SfxType

var _foil_overlay: ColorRect
var _card_kind: String = "card"
var _data: Dictionary = {}
var _card_id: String = ""
var _card_type: String = "green"
var _compact_mode: bool = false
var _face_down: bool = false

var _playable: bool = true
var _req_met: bool = true
var _req_state: String = "neutral"
var _base_cost: int = 0
var _effective_cost: int = 0
var _pay_plan: Dictionary = {}
var _reason: String = ""
var _tokens: int = 0
var _has_token_slot: bool = false
var _can_redeem: bool = false
var _redeem_label: String = "兑现"
var _blue_ready: bool = false
var _blue_used: bool = false
var _selected: bool = false
var _show_quote: bool = false
var _action_label: String = ""
var _target_mode: String = "none"
var _highlighted_tag_key: String = ""
var _hovered_tag_key: String = ""
var _spine_occluded: bool = false
var _header_tag_rects: Array[Dictionary] = []
var _tag_tip_overlay: Control = null

var _hovered: bool = false
var _elevated: bool = false
var _hover_amount: float = 0.0
var _pointer_uv: Vector2 = Vector2(0.5, 0.5)
var _anim_time: float = 0.0
var _flip_tween: Tween

var _rule_blocks: Array[Dictionary] = []
var _rules_total_h: float = 0.0
var _rules_blk_gap: float = 3.5
var _talent_formula_rows: Array = []
var _compact_chip_rows: Array = []
var _compact_chip_h: float = 18.5
var _compact_paragraph: TextParagraph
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
	if _rule_blocks.is_empty() and _compact_chip_rows.is_empty() and _compact_paragraph == null and not _data.is_empty():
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
	foil_material.set_shader_parameter("foil_intensity", 0.28)
	foil_material.set_shader_parameter("hover_amount", 0.0)

	_foil_overlay = ColorRect.new()
	_foil_overlay.name = "FoilOverlay"
	_foil_overlay.color = Color.WHITE
	_foil_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil_overlay.material = foil_material
	_foil_overlay.size = STANDARD_SIZE
	add_child(_foil_overlay)

	_tag_tip_overlay = Control.new()
	_tag_tip_overlay.name = "TagTipOverlay"
	_tag_tip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_tip_overlay.z_index = 92
	_tag_tip_overlay.draw.connect(_draw_tag_hover_tooltip)
	add_child(_tag_tip_overlay)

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
		var hit_t := ""
		if not _face_down:
			for tr_entry in _header_tag_rects:
				if (tr_entry["rect"] as Rect2).has_point(lm):
					hit_t = String(tr_entry["tag"])
					break
		if hit_t != _hovered_tag_key:
			_hovered_tag_key = hit_t
			if _tag_tip_overlay != null:
				_tag_tip_overlay.queue_redraw()
	else:
		_pointer_uv = _pointer_uv.lerp(Vector2(0.5, 0.5), minf(1.0, delta * 5.0))
		if _hovered_tag_key != "":
			_hovered_tag_key = ""
			if _tag_tip_overlay != null:
				_tag_tip_overlay.queue_redraw()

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
	_req_met = true
	_req_state = "neutral"
	_pay_plan = {}
	_selected = selected
	_reason = ""
	_tokens = 0
	_has_token_slot = false
	_can_redeem = false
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
	_req_met = true
	_req_state = "neutral"
	_pay_plan = {}
	_selected = selected
	_reason = ""
	_tokens = 0
	_has_token_slot = false
	_can_redeem = false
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
	if state_info.has("req_met"):
		_req_met = bool(state_info["req_met"])
		_req_state = "met" if _req_met else "unmet"
	elif state_info.has("playable") and not bool(state_info["playable"]) and _get_req_text() != "" and _reason.find("体力不足") < 0 and _reason.find("机会不足") < 0 and _reason.find("非行动") < 0 and _reason.find("无合法目标") < 0 and _reason.find("未轮到") < 0:
		_req_met = false
		_req_state = "unmet"
	else:
		_req_met = true
		_req_state = "neutral"

	if state_info.has("pay_plan") and typeof(state_info["pay_plan"]) == TYPE_DICTIONARY:
		_pay_plan = (state_info["pay_plan"] as Dictionary).duplicate(false)
	else:
		_pay_plan = {}

	_has_token_slot = bool(_data.get("hasItemTokens", false)) or state_info.has("tokens")
	_tokens = int(state_info.get("tokens", 0))
	_can_redeem = bool(state_info.get("can_redeem", false))
	_redeem_label = _clean_text(String(state_info.get("redeem_label", "兑现")))
	if _redeem_label == "":
		_redeem_label = "兑现"
	_blue_ready = bool(state_info.get("blue_ready", false))
	_blue_used = bool(state_info.get("blue_used", false))
	_selected = bool(state_info.get("selected", false))
	_show_quote = bool(state_info.get("show_quote", false))
	_action_label = _clean_text(String(state_info.get("action_label", "")))
	if state_info.has("highlighted_tag"):
		_highlighted_tag_key = String(state_info["highlighted_tag"])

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

func set_highlighted_tag(tag_key: String) -> void:
	if _highlighted_tag_key == tag_key:
		return
	_highlighted_tag_key = tag_key
	queue_redraw()

func set_spine_occluded(occluded: bool) -> void:
	if _spine_occluded == occluded:
		return
	_spine_occluded = occluded
	queue_redraw()

func has_tag(tag_key: String) -> bool:
	if tag_key == "":
		return false
	for t in _data.get("tags", []):
		if String(t) == tag_key:
			return true
	return false

func get_card_id() -> String:
	return _card_id

func get_card_kind() -> String:
	return _card_kind

func get_card_type() -> String:
	return _card_type

func get_target_mode() -> String:
	return _target_mode

func get_card_data() -> Dictionary:
	return _data

func is_playable() -> bool:
	return _playable

func get_effective_cost() -> int:
	return _effective_cost

func get_primary_tag() -> String:
	var tags: Array = _data.get("tags", [])
	for t in tags:
		var ts := String(t)
		if ts != "event":
			return ts
	if not tags.is_empty():
		return String(tags[0])
	return "none"

static func calc_dict_vp_sort_weight(cdict: Dictionary) -> int:
	if not cdict.has("vp") or typeof(cdict["vp"]) != TYPE_DICTIONARY:
		return 0
	var vp: Dictionary = cdict["vp"]
	if vp.has("perBond") or vp.has("perSelfToken") or vp.has("perTag"):
		var max_v := int(vp.get("maxTotal", vp.get("maxVp", 4)))
		var fix_v := int(vp.get("fixed", 0))
		return max_v * 10 + 5 + fix_v
	if vp.has("fixed"):
		return int(vp["fixed"]) * 10
	if vp.has("maxTotal"):
		return int(vp["maxTotal"]) * 10
	return 0

func get_vp_sort_weight() -> int:
	return PhysicalCard.calc_dict_vp_sort_weight(_data)

func is_vp_finisher() -> bool:
	if not _data.has("vp") or typeof(_data["vp"]) != TYPE_DICTIONARY:
		return false
	var vp: Dictionary = _data["vp"]
	if vp.has("perBond") or vp.has("perSelfToken") or vp.has("perTag"):
		return true
	return int(vp.get("fixed", 0)) >= 2

static func high_contrast_tag_color(tag_key: String) -> Color:
	match tag_key:
		"psy": return Color("#7C3AED")
		"trust": return Color("#0284C7")
		"bond": return Color("#DB2777")
		"truth": return Color("#2563EB")
		"item": return Color("#B45309")
		"clue": return Color("#059669")
		"scheme": return Color("#DC2626")
		"freedom": return Color("#4338CA")
		"sanity": return Color("#0D9488")
		"outside": return Color("#0284C7")
		"place": return Color("#7C2D12")
		"event": return Color("#EA580C")
	return Color("#475569")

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
			if not _face_down and _redeem_btn_rect.size.x > 0.0 and _redeem_btn_rect.has_point(mb.position):
				token_redeem_requested.emit(_card_id)
				accept_event()
				return
			if not _face_down and _blue_btn_rect.size.x > 0.0 and _blue_btn_rect.has_point(mb.position):
				if _blue_ready and not _blue_used:
					blue_action_requested.emit(_card_id)
					accept_event()
					return
			card_pressed.emit(_card_id)
			accept_event()

# ==================== 原画安全加载与主题路由 ====================

static func _load_art_texture_safe(res_path: String) -> Texture2D:
	if res_path == "":
		return null
	if _art_tex_cache.has(res_path):
		var cached: Texture2D = _art_tex_cache[res_path]
		if cached != null:
			return cached
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as Texture2D
		if loaded != null:
			_art_tex_cache[res_path] = loaded
			return loaded
	if FileAccess.file_exists(res_path):
		var abs_path := ProjectSettings.globalize_path(res_path)
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var itex := ImageTexture.create_from_image(img)
			if itex != null:
				_art_tex_cache[res_path] = itex
				return itex
	return null

func _resolve_art_path() -> String:
	if _card_kind == "role":
		if _card_id != "":
			return "res://assets/art/role_%s.png" % _card_id
		return ""

	var tags: Array = _data.get("tags", [])
	for t in tags:
		var ts := String(t)
		match ts:
			"item":
				return "res://assets/art/card_item.png"
			"psy", "truth":
				return "res://assets/art/card_psy.png"
			"bond", "trust":
				return "res://assets/art/card_bond.png"
			"outside", "freedom":
				return "res://assets/art/card_sky.png"
			"scheme":
				return "res://assets/art/card_crisis.png"
			"place", "clue", "sanity":
				if _card_type == "red":
					return "res://assets/art/card_crisis.png"
				return "res://assets/art/card_ward.png"

	if _card_type == "red":
		return "res://assets/art/card_crisis.png"
	if _card_type == "blue":
		return "res://assets/art/card_item.png"
	if _card_kind == "talent":
		return "res://assets/art/card_psy.png"
	return "res://assets/art/card_ward.png"

# ==================== 结构化图标公式芯片构建器 ====================

func _clean_text(raw: String) -> String:
	return raw.replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，").strip_edges()

func _update_foil_tint() -> void:
	if foil_material == null:
		return
	var tint := Color("#3B82B6")
	var intensity := 0.28
	match _card_type:
		"green":
			tint = Color("#1F9D75")
		"blue":
			tint = Color("#4B8FD8")
			intensity = 0.34
		"red":
			tint = Color("#E0485C")
			intensity = 0.32
		"role":
			var liv := GameDBType.get_role_livery(_card_id)
			tint = liv["accent"] as Color
			intensity = 0.38
		"talent":
			tint = Color("#9F87F5")
			intensity = 0.34
	if String(_data.get("pack", "")) == "memory":
		intensity = maxf(intensity, 0.36)
	foil_material.set_shader_parameter("tint_color", tint)
	foil_material.set_shader_parameter("foil_intensity", intensity)

func _get_compact_domain_palette() -> Dictionary:
	var has_act := _data.has("blueAction") and typeof(_data["blueAction"]) == TYPE_DICTIONARY and not (_data["blueAction"] as Dictionary).is_empty()
	var base_hdr := Color("#1B437E") if has_act else Color("#234975")
	var base_bd := Color("#2E62A6")
	var tags: Array = _data.get("tags", [])
	for t in tags:
		var ts := String(t)
		match ts:
			"psy":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#F5F3FC"), "accent": Color("#8B5CF6")}
			"trust":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#F0F8FC"), "accent": Color("#0EA5E9")}
			"bond":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#FBF2F6"), "accent": Color("#EC4899")}
			"item":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#FBF6EE"), "accent": Color("#F59E0B")}
			"place":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#F2F6FB"), "accent": Color("#3B82F6")}
			"outside", "freedom":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#EFF6FF"), "accent": Color("#60A5FA")}
			"truth", "clue":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#F0F9F6"), "accent": Color("#10B981")}
			"sanity":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#F0F9F9"), "accent": Color("#14B8A6")}
			"scheme":
				return {"hdr": base_hdr, "border": base_bd, "strip": Color("#FBF2F4"), "accent": Color("#F43F5E")}
	return {"hdr": base_hdr, "border": base_bd, "strip": Color("#F2F6FB"), "accent": Color("#60A5FA")}

func _make_attr_chip(attr_key: String, delta_val: int) -> Dictionary:
	var res_key := String(ATTR_TO_RES.get(attr_key, "stamina"))
	var prefix := "+" if delta_val > 0 else ""
	return {
		"kind": "attr",
		"res": res_key,
		"text": prefix + str(delta_val),
		"neg": delta_val < 0
	}

func _make_res_chip(icon_key: String, text_val: String, is_cost: bool = false, is_raw_icon: bool = false) -> Dictionary:
	var style := _get_res_chip_palette(icon_key, is_cost)
	return {
		"kind": "res",
		"icon": icon_key,
		"raw_icon": is_raw_icon,
		"text": text_val,
		"bg": style["bg"],
		"fg": style["fg"],
		"border": style["border"]
	}

func _make_token_chip(text_val: String, any_card: bool = false) -> Dictionary:
	return {
		"kind": "token_box",
		"text": text_val,
		"any_card": any_card
	}

func _make_discount_chip(text_val: String) -> Dictionary:
	return {
		"kind": "discount",
		"text": text_val
	}

func _make_tag_chip(tag_key: String) -> Dictionary:
	return {
		"kind": "tag",
		"tag": tag_key
	}

func _make_sym_chip(sym_str: String) -> Dictionary:
	return {
		"kind": "sym",
		"text": sym_str
	}

func _get_res_chip_palette(key: String, is_cost: bool) -> Dictionary:
	if is_cost:
		return {
			"bg": Color("#FFE4E6"),
			"fg": Color("#9F1239"),
			"border": Color("#FB7185")
		}
	match key:
		"stamina":
			return {"bg": Color("#FEF3C7"), "fg": Color("#92400E"), "border": Color("#F59E0B", 0.72)}
		"psy":
			return {"bg": Color("#EDE9FE"), "fg": Color("#5B21B6"), "border": Color("#A78BFA", 0.72)}
		"trust", "authority":
			return {"bg": Color("#E0F2FE"), "fg": Color("#075985"), "border": Color("#38BDF8", 0.72)}
		"opp":
			return {"bg": Color("#E0E7FF"), "fg": Color("#3730A3"), "border": Color("#818CF8", 0.72)}
		"clue", "route":
			return {"bg": Color("#D1FAE5"), "fg": Color("#065F46"), "border": Color("#34D399", 0.72)}
		"hazard", "chaos":
			return {"bg": Color("#FFE4E6"), "fg": Color("#9F1239"), "border": Color("#FB7185", 0.72)}
		"sanity":
			return {"bg": Color("#CCFBF1"), "fg": Color("#115E59"), "border": Color("#2DD4BF", 0.72)}
		"bond":
			return {"bg": Color("#FCE7F3"), "fg": Color("#9D174D"), "border": Color("#F472B6", 0.72)}
		"tree_emblem", "expValue":
			return {"bg": Color("#E2E8F0"), "fg": Color("#0F172A"), "border": Color("#94A3B8", 0.80)}
		_:
			return {"bg": Color("#E2E8F0"), "fg": Color("#1E293B"), "border": Color("#CBD5E1", 0.72)}

func _extract_effect_chips(eff: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if eff.is_empty():
		return chips

	if eff.has("sanitySpend") and int(eff["sanitySpend"]) > 0:
		chips.append(_make_res_chip("sanity", "-" + str(int(eff["sanitySpend"])), true))
	if eff.has("bondLose") and int(eff["bondLose"]) > 0:
		chips.append(_make_res_chip("bond", "-" + str(int(eff["bondLose"])), true))
	if eff.has("bondSpend") and int(eff["bondSpend"]) > 0:
		chips.append(_make_res_chip("bond", "-" + str(int(eff["bondSpend"])), true))

	var attrs: Dictionary = eff.get("attributes", {})
	for ak in GameDBType.ATTR_ORDER:
		if attrs.has(ak) and int(attrs[ak]) != 0:
			chips.append(_make_attr_chip(ak, int(attrs[ak])))

	if eff.has("expValue") and int(eff["expValue"]) != 0:
		var ev := int(eff["expValue"])
		chips.append(_make_res_chip("tree_emblem", ("+" if ev > 0 else "") + str(ev), ev < 0, true))

	if eff.has("advanceAuthority") and int(eff["advanceAuthority"]) > 0:
		chips.append(_make_res_chip("authority", "+" + str(int(eff["advanceAuthority"]))))
	if eff.has("advanceChaos") and int(eff["advanceChaos"]) > 0:
		chips.append(_make_res_chip("chaos", "+" + str(int(eff["advanceChaos"]))))
	if eff.has("lightMapNodes") and int(eff["lightMapNodes"]) > 0:
		chips.append(_make_res_chip("route", "+" + str(int(eff["lightMapNodes"]))))
	if eff.has("lightOuterMapNodes") and int(eff["lightOuterMapNodes"]) > 0:
		chips.append(_make_res_chip("route", "+" + str(int(eff["lightOuterMapNodes"]))))

	if eff.has("sanityGain") and int(eff["sanityGain"]) > 0:
		chips.append(_make_res_chip("sanity", "+" + str(int(eff["sanityGain"]))))
	if eff.has("bondGain") and int(eff["bondGain"]) > 0:
		chips.append(_make_res_chip("bond", "+" + str(int(eff["bondGain"]))))

	var rg: Dictionary = eff.get("resourcesGain", {})
	for rk in GameDBType.RES_ORDER:
		if rg.has(rk) and int(rg[rk]) > 0:
			chips.append(_make_res_chip(rk, "+" + str(int(rg[rk]))))

	if eff.has("addSelfTokens") and int(eff["addSelfTokens"]) > 0:
		chips.append(_make_token_chip("+" + str(int(eff["addSelfTokens"])), false))
	if eff.has("addAnyItemTokens") and int(eff["addAnyItemTokens"]) > 0:
		chips.append(_make_token_chip("+" + str(int(eff["addAnyItemTokens"])), true))

	if eff.has("drawCards") and int(eff["drawCards"]) > 0:
		chips.append(_make_res_chip("card", "+" + str(int(eff["drawCards"]))))
	if eff.has("lookTopPickOne") and int(eff["lookTopPickOne"]) > 0:
		chips.append(_make_res_chip("card", "+1"))
	if eff.has("peekTopBuyCount") and int(eff["peekTopBuyCount"]) > 0:
		chips.append(_make_res_chip("card", str(int(eff["peekTopBuyCount"]))))
	if eff.has("salvageFromDiscard") and int(eff["salvageFromDiscard"]) > 0:
		chips.append(_make_res_chip("discard", "+" + str(int(eff["salvageFromDiscard"]))))
	if eff.has("freeRelationCategory"):
		chips.append(_make_res_chip("seat", "+1"))
	if eff.has("extraAutonomyLimit") and int(eff["extraAutonomyLimit"]) > 0:
		chips.append(_make_res_chip("cursor", "+" + str(int(eff["extraAutonomyLimit"]))))
	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		var sg: Dictionary = eff["scaledGain"]
		var g_res := String(sg.get("resource", "stamina"))
		var g_amt := int(sg.get("amount", 1))
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		if sg.has("perTag"):
			chips.append(_make_tag_chip(String(sg["perTag"])))
			chips.append(_make_sym_chip(":"))
			chips.append(_make_res_chip(g_res, "+" + str(g_amt)))
		elif sg.has("perAllSpendResource"):
			chips.append(_make_res_chip(String(sg["perAllSpendResource"]), "-1", true))
			chips.append(_make_sym_chip("➔"))
			chips.append(_make_res_chip(g_res, "+" + str(g_amt)))

	return chips

func _extract_passive_chips(pas: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if pas.is_empty():
		return chips

	if pas.has("globalCardDiscount") and int(pas["globalCardDiscount"]) > 0:
		chips.append(_make_res_chip("card", "1"))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_discount_chip("-" + str(int(pas["globalCardDiscount"]))))

	if pas.has("tagDiscounts") and typeof(pas["tagDiscounts"]) == TYPE_DICTIONARY:
		var td: Dictionary = pas["tagDiscounts"]
		for tk in td.keys():
			var amt := int(td[tk])
			if amt > 0:
				chips.append(_make_tag_chip(String(tk)))
				chips.append(_make_sym_chip(":"))
				chips.append(_make_discount_chip("-" + str(amt)))

	if pas.has("anyTagDiscounts") and typeof(pas["anyTagDiscounts"]) == TYPE_ARRAY:
		for item in pas["anyTagDiscounts"]:
			if typeof(item) == TYPE_DICTIONARY:
				var tlist: Array = item.get("tags", [])
				var amt2 := int(item.get("amount", 0))
				for idx in range(tlist.size()):
					if idx > 0:
						chips.append(_make_sym_chip("/"))
					chips.append(_make_tag_chip(String(tlist[idx])))
				if amt2 > 0:
					chips.append(_make_sym_chip(":"))
					chips.append(_make_discount_chip("-" + str(amt2)))

	if pas.has("standardActionDiscounts") and typeof(pas["standardActionDiscounts"]) == TYPE_DICTIONARY:
		var sd: Dictionary = pas["standardActionDiscounts"]
		var max_disc := 0
		for sk in sd.keys():
			max_disc = maxi(max_disc, int(sd[sk]))
		if max_disc > 0:
			chips.append(_make_res_chip("route", "1"))
			chips.append(_make_sym_chip(":"))
			chips.append(_make_discount_chip("-" + str(max_disc)))

	if pas.has("buildRelationTrustDiscount") and int(pas["buildRelationTrustDiscount"]) > 0:
		chips.append(_make_res_chip("seat", "1"))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_res_chip("trust", "-" + str(int(pas["buildRelationTrustDiscount"]))))

	if pas.has("psyRateBonus") and int(pas["psyRateBonus"]) > 0:
		chips.append(_make_res_chip("psy", "1"))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_discount_chip("+" + str(int(pas["psyRateBonus"]))))
	if pas.has("trustRateBonus") and int(pas["trustRateBonus"]) > 0:
		chips.append(_make_res_chip("trust", "1"))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_discount_chip("+" + str(int(pas["trustRateBonus"]))))

	var has_visit_tok := pas.has("addSelfTokenOnVisitPanels") and typeof(pas["addSelfTokenOnVisitPanels"]) == TYPE_DICTIONARY
	var has_play_trig := pas.has("onPlayTagTriggers") and typeof(pas["onPlayTagTriggers"]) == TYPE_ARRAY

	if has_visit_tok and has_play_trig:
		chips.append(_make_res_chip("cursor", "1"))
		for trig0 in pas["onPlayTagTriggers"]:
			if typeof(trig0) == TYPE_DICTIONARY:
				for tg0 in trig0.get("tags", []):
					chips.append(_make_sym_chip("/"))
					chips.append(_make_tag_chip(String(tg0)))
		chips.append(_make_sym_chip("➔"))
		var vp_amt := int((pas["addSelfTokenOnVisitPanels"] as Dictionary).get("amount", 1))
		chips.append(_make_token_chip("+" + str(vp_amt), false))
	else:
		if has_play_trig:
			for trig in pas["onPlayTagTriggers"]:
				if typeof(trig) == TYPE_DICTIONARY:
					if not chips.is_empty():
						chips.append(_make_sym_chip("·"))
					var tgs: Array = trig.get("tags", [])
					for ti in range(tgs.size()):
						if ti > 0:
							chips.append(_make_sym_chip("/"))
						chips.append(_make_tag_chip(String(tgs[ti])))
					chips.append(_make_sym_chip("➔"))
					if trig.has("addSelfTokens") and int(trig["addSelfTokens"]) > 0:
						chips.append(_make_token_chip("+" + str(int(trig["addSelfTokens"])), false))
					var rew: Dictionary = trig.get("reward", {})
					for rk in rew.keys():
						var rv := int(rew[rk])
						if rv > 0:
							chips.append(_make_res_chip(String(rk), "+" + str(rv)))
		elif pas.has("onGainBonusTagTrigger") and typeof(pas["onGainBonusTagTrigger"]) == TYPE_DICTIONARY:
			var bt: Dictionary = pas["onGainBonusTagTrigger"]
			chips.append(_make_tag_chip(String(bt.get("tag", "truth"))))
			chips.append(_make_sym_chip("➔"))
			var brew: Dictionary = bt.get("reward", {})
			for brk in brew.keys():
				chips.append(_make_res_chip(String(brk), "+" + str(int(brew[brk]))))

		if has_visit_tok:
			var vp_cfg: Dictionary = pas["addSelfTokenOnVisitPanels"]
			chips.append(_make_res_chip("cursor", "1"))
			chips.append(_make_sym_chip("➔"))
			chips.append(_make_token_chip("+" + str(int(vp_cfg.get("amount", 1))), false))

	if pas.has("onLightMapNode") and typeof(pas["onLightMapNode"]) == TYPE_DICTIONARY:
		var lm_cfg: Dictionary = pas["onLightMapNode"]
		chips.append(_make_res_chip("route", "1"))
		chips.append(_make_sym_chip("➔"))
		if lm_cfg.has("staminaGain"):
			chips.append(_make_res_chip("stamina", "+" + str(int(lm_cfg["staminaGain"]))))
		if lm_cfg.has("innerRingClueGain"):
			chips.append(_make_res_chip("clue", "+" + str(int(lm_cfg["innerRingClueGain"]))))

	if pas.has("autonomyCursorBonus") and int(pas["autonomyCursorBonus"]) > 0:
		chips.append(_make_res_chip("cursor", "+" + str(int(pas["autonomyCursorBonus"]))))

	if pas.has("onTrustTalkReward") and typeof(pas["onTrustTalkReward"]) == TYPE_DICTIONARY:
		var tr_rew: Dictionary = pas["onTrustTalkReward"]
		chips.append(_make_res_chip("trust", "1"))
		chips.append(_make_sym_chip("➔"))
		for trk in tr_rew.keys():
			chips.append(_make_res_chip(String(trk), "+" + str(int(tr_rew[trk]))))

	if pas.has("nightHighSanityBonus") and typeof(pas["nightHighSanityBonus"]) == TYPE_DICTIONARY:
		var nb: Dictionary = pas["nightHighSanityBonus"]
		chips.append(_make_res_chip("sanity", str(int(nb.get("minSanity", 80)))))
		chips.append(_make_sym_chip("➔"))
		if nb.has("staminaGain"):
			chips.append(_make_res_chip("stamina", "+" + str(int(nb["staminaGain"]))))
		if nb.has("bondGain"):
			chips.append(_make_res_chip("bond", "+" + str(int(nb["bondGain"]))))

	if pas.has("onSanityLostGainStamina") and int(pas["onSanityLostGainStamina"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("sanity", "-1", true))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "+" + str(int(pas["onSanityLostGainStamina"]))))

	if pas.has("onSchemeOrAdvanceChaosGainHazard") and int(pas["onSchemeOrAdvanceChaosGainHazard"]) > 0:
		chips.append(_make_tag_chip("scheme"))
		chips.append(_make_sym_chip("/"))
		chips.append(_make_res_chip("chaos", "1"))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("hazard", "+" + str(int(pas["onSchemeOrAdvanceChaosGainHazard"]))))

	return chips

func _extract_action_chips(act: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if act.is_empty():
		return chips

	if act.has("burstResource") and typeof(act["burstResource"]) == TYPE_DICTIONARY:
		var br: Dictionary = act["burstResource"]
		var rkey := String(br.get("resource", "hazard"))
		var rng_txt := str(int(br.get("min", 3))) + "-" + str(int(br.get("max", 8)))
		chips.append(_make_res_chip(rkey, rng_txt))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "×" + str(int(br.get("staminaPerUnit", 2)))))
		return chips

	var left_chips: Array[Dictionary] = []
	var sp: Dictionary = act.get("resourcesSpend", {})
	for rk in GameDBType.RES_ORDER:
		if sp.has(rk) and int(sp[rk]) > 0:
			left_chips.append(_make_res_chip(rk, str(int(sp[rk]))))
	if act.has("spendSelfTokens") and int(act["spendSelfTokens"]) > 0:
		left_chips.append(_make_token_chip(str(int(act["spendSelfTokens"])), false))
	if act.has("sanitySpend") and int(act["sanitySpend"]) > 0:
		left_chips.append(_make_res_chip("sanity", "-" + str(int(act["sanitySpend"])), true))
	if act.has("bondSpend") and int(act["bondSpend"]) > 0:
		left_chips.append(_make_res_chip("bond", "-" + str(int(act["bondSpend"])), true))

	for lc in left_chips:
		chips.append(lc)
	chips.append(_make_sym_chip("➔"))

	if act.has("sanityGain") and int(act["sanityGain"]) > 0:
		chips.append(_make_res_chip("sanity", "+" + str(int(act["sanityGain"]))))
	if act.has("bondGain") and int(act["bondGain"]) > 0:
		chips.append(_make_res_chip("bond", "+" + str(int(act["bondGain"]))))

	var rg: Dictionary = act.get("resourcesGain", {})
	for rk2 in GameDBType.RES_ORDER:
		if rg.has(rk2) and int(rg[rk2]) > 0:
			chips.append(_make_res_chip(rk2, "+" + str(int(rg[rk2]))))

	if act.has("addSelfTokens") and int(act["addSelfTokens"]) > 0:
		chips.append(_make_token_chip("+" + str(int(act["addSelfTokens"])), false))
	if act.has("drawCards") and int(act["drawCards"]) > 0:
		chips.append(_make_res_chip("card", "+" + str(int(act["drawCards"]))))
	if act.has("lookTopPickOne") and int(act["lookTopPickOne"]) > 0:
		chips.append(_make_res_chip("card", "+1"))

	if act.has("chooseOne") and typeof(act["chooseOne"]) == TYPE_ARRAY:
		var opts: Array = act["chooseOne"]
		for oi in range(opts.size()):
			if oi > 0:
				chips.append(_make_sym_chip("/"))
			var od: Dictionary = opts[oi]
			var oeff: Dictionary = od.get("effect", {})
			var sub := _extract_effect_chips(oeff)
			for sc in sub:
				chips.append(sc)

	return chips

func _extract_vp_chips(vp_dict: Dictionary, include_fixed: bool = false) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if vp_dict.is_empty():
		return chips
	var has_dyn := vp_dict.has("perSelfToken") or vp_dict.has("perBond") or vp_dict.has("perTag")
	if has_dyn and int(vp_dict.get("fixed", 0)) != 0:
		var fv := int(vp_dict["fixed"])
		chips.append(_make_res_chip("tree_emblem", ("+" if fv > 0 else "") + str(fv), fv < 0, true))
		chips.append(_make_sym_chip("+"))
	if vp_dict.has("perSelfToken"):
		var per_tok := maxi(1, int(vp_dict["perSelfToken"]))
		var mul := maxi(1, int(vp_dict.get("multiplier", 1)))
		chips.append(_make_token_chip("×" + str(per_tok), false))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_res_chip("tree_emblem", "+" + str(mul), false, true))
	elif vp_dict.has("perBond"):
		var per_b := maxi(1, int(vp_dict["perBond"]))
		var mul2 := maxi(1, int(vp_dict.get("multiplier", 1)))
		chips.append(_make_res_chip("bond", str(per_b)))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_res_chip("tree_emblem", "+" + str(mul2), false, true))
	elif vp_dict.has("perTag") and typeof(vp_dict["perTag"]) == TYPE_DICTIONARY:
		var pt: Dictionary = vp_dict["perTag"]
		var tag_k := String(pt.get("tag", "bond"))
		var per_n := maxi(1, int(pt.get("per", 1)))
		var mul3 := maxi(1, int(vp_dict.get("multiplier", 1)))
		if per_n > 1:
			chips.append(_make_sym_chip(str(per_n) + "×"))
		chips.append(_make_tag_chip(tag_k))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_res_chip("tree_emblem", "+" + str(mul3), false, true))
	elif include_fixed and vp_dict.has("fixed"):
		chips.append(_make_res_chip("tree_emblem", "+" + str(int(vp_dict["fixed"])), false, true))
	return chips

func _measure_chip_width(chip: Dictionary, chip_h: float) -> float:
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var fsz := 12 if chip_h >= 22.5 else (11 if chip_h >= 19.5 else (10 if chip_h >= 17.0 else 9))
	var kind := String(chip["kind"])
	var txt := String(chip.get("text", ""))
	var tw := 0.0
	if fnt != null and txt != "":
		tw = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x

	match kind:
		"attr":
			return maxf(35.0, chip_h - 2.5 + tw + 9.5)
		"res":
			return maxf(31.0, chip_h - 3.5 + tw + 8.5)
		"token_box":
			var star_extra := 5.0 if bool(chip.get("any_card", false)) else 0.0
			return maxf(32.0, chip_h - 3.5 + tw + 9.5 + star_extra)
		"discount":
			return maxf(34.0, chip_h - 2.5 + tw + 8.5)
		"tag":
			return chip_h
		"sym":
			return 13.0 if txt == "➔" else maxf(7.5, tw + 3.0)
	return 28.0

func _pack_chips_into_rows(chips: Array[Dictionary], max_w: float, chip_h: float) -> Array:
	var rows: Array = []
	if chips.is_empty():
		return rows
	var cur_row: Array[Dictionary] = []
	var cur_w := 0.0
	var gap := 3.5

	for ch in chips:
		var cw := _measure_chip_width(ch, chip_h)
		var item := ch.duplicate(false)
		item["w"] = cw
		var needed := cw if cur_row.is_empty() else (gap + cw)
		if not cur_row.is_empty() and cur_w + needed > max_w:
			rows.append({"items": cur_row, "total_w": cur_w})
			cur_row = [item]
			cur_w = cw
		else:
			cur_row.append(item)
			cur_w += needed
	if not cur_row.is_empty():
		rows.append({"items": cur_row, "total_w": cur_w})
	return rows

# ==================== 文本与双层互译预排版 ====================

func _bind_cjk_punctuation(txt: String) -> String:
	return txt

func _rebuild_text_layout() -> void:
	_rule_blocks.clear()
	_rules_total_h = 0.0
	_rules_blk_gap = 3.5
	_talent_formula_rows.clear()
	_compact_chip_rows.clear()
	_compact_paragraph = null
	_quote_paragraph = null
	_quote_box_size = Vector2.ZERO
	_blue_btn_rect = Rect2()
	_redeem_btn_rect = Rect2()

	var db := _db()
	if _data.is_empty() or db == null:
		return

	if _compact_mode:
		var c_chips: Array[Dictionary] = _extract_action_chips(_data.get("blueAction", {}))
		if c_chips.is_empty():
			c_chips = _extract_passive_chips(_data.get("passive", {}))
		if c_chips.is_empty():
			c_chips = _extract_vp_chips(_data.get("vp", {}), true)

		var avail_cw := maxf(80.0, size.x - 16.0)
		if not c_chips.is_empty():
			for cand_h in [19.5, 17.0, 15.0]:
				var packed := _pack_chips_into_rows(c_chips, avail_cw, cand_h)
				_compact_chip_rows = packed
				_compact_chip_h = cand_h
				if packed.size() <= 1 or (packed.size() <= 2 and cand_h <= 15.5):
					break
			if _compact_chip_rows.size() > 2:
				_compact_chip_rows = _compact_chip_rows.slice(0, 2)

		var ui_txt_c: Dictionary = _data.get("uiText", {})
		var brief_line := _clean_text(String(ui_txt_c.get("blueActionText", "")))
		if brief_line == "":
			brief_line = _clean_text(String(ui_txt_c.get("passiveText", "")).replace("被动：", ""))
		if brief_line == "":
			brief_line = _clean_text(String(ui_txt_c.get("vpText", "")))
		if brief_line != "" and db.font_bold != null:
			var ctp := TextParagraph.new()
			ctp.width = avail_cw - 4.0
			ctp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			ctp.max_lines_visible = 1 if not _compact_chip_rows.is_empty() else 2
			ctp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ctp.add_string(_bind_cjk_punctuation(brief_line), db.font_sans, 10 if not _compact_chip_rows.is_empty() else 11)
			_compact_paragraph = ctp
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
			var imm_chips := _extract_effect_chips(_data.get("immediateEffect", {}))
			raw_entries.append({"kind": "immediate", "text": imm, "chips": imm_chips})
		if pas != "":
			var pas_chips := _extract_passive_chips(_data.get("passive", {}))
			raw_entries.append({"kind": "passive", "text": pas, "chips": pas_chips})
		if act != "":
			var act_chips := _extract_action_chips(_data.get("blueAction", {}))
			raw_entries.append({"kind": "action", "text": "→ " + act, "chips": act_chips})
		if red != "":
			raw_entries.append({"kind": "note", "text": red, "chips": []})
		if vpt != "":
			var vp_chips := _extract_vp_chips(_data.get("vp", {}), false)
			raw_entries.append({"kind": "vp", "text": vpt, "chips": vp_chips})

	elif _card_kind == "role":
		var r_pas := _clean_text(String(ui_txt.get("passiveText", "")))
		var r_act := _clean_text(String(ui_txt.get("actionText", "")))
		if r_pas != "":
			var rp_chips := _extract_passive_chips(_data.get("passive", {}))
			raw_entries.append({"kind": "passive", "text": r_pas, "chips": rp_chips})
		if r_act != "":
			var ra_chips := _extract_action_chips(_data.get("activeAction", {}))
			raw_entries.append({"kind": "action", "text": "→ " + r_act, "chips": ra_chips})

	elif _card_kind == "talent":
		var t_eff := _clean_text(String(ui_txt.get("effectText", "")))
		var t_chips := _extract_effect_chips(_data.get("effect", {}))
		_talent_formula_rows = _pack_chips_into_rows(t_chips, maxf(84.0, size.x - 30.0), 23.0)
		if t_eff != "":
			raw_entries.append({"kind": "immediate", "text": t_eff, "chips": []})

	var box_top := _compute_rules_top_y()
	var bottom_y := 241.0
	if _card_kind == "talent" and not _talent_formula_rows.is_empty():
		box_top += float(_talent_formula_rows.size()) * 25.5 + 8.0
	var avail_h := maxf(36.0, bottom_y - box_top - 6.0)
	var inner_w := maxf(80.0, size.x - 26.0)

	var single_card_chip_h := 24.0 if (raw_entries.size() == 1 and _card_kind == "card") else 20.5
	var profiles := [
		{"fsz": 11, "chip_h": single_card_chip_h, "show_chips": true, "pad": 5.5, "gap": 4.5},
		{"fsz": 10, "chip_h": 19.0, "show_chips": true, "pad": 4.0, "gap": 3.0},
		{"fsz": 10, "chip_h": 16.5, "show_chips": true, "pad": 2.5, "gap": 2.0},
		{"fsz": 10, "chip_h": 0.0, "show_chips": false, "pad": 2.5, "gap": 2.0}
	]

	for prof in profiles:
		var fsz := int(prof["fsz"])
		var ch_h := float(prof["chip_h"])
		var want_chips := bool(prof["show_chips"])
		var pad_v := float(prof["pad"])
		var blk_gap := float(prof["gap"])
		var built: Array[Dictionary] = []
		var total_h := 0.0

		for idx in range(raw_entries.size()):
			var entry: Dictionary = raw_entries[idx]
			var chip_rows: Array = []
			var chips_h := 0.0
			var entry_chips: Array = entry.get("chips", [])
			if want_chips and not entry_chips.is_empty():
				var typed_chips: Array[Dictionary] = []
				for ec in entry_chips:
					typed_chips.append(ec as Dictionary)
				chip_rows = _pack_chips_into_rows(typed_chips, inner_w - 8.0, ch_h)
				if chip_rows.size() > 2:
					chip_rows = chip_rows.slice(0, 2)
				chips_h = float(chip_rows.size()) * (ch_h + 2.2) + 2.0

			var tp := TextParagraph.new()
			tp.width = inner_w - 8.0
			tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			var fnt: Font = db.font_bold if String(entry["kind"]) == "action" else db.font_sans
			if fnt != null:
				tp.add_string(_bind_cjk_punctuation(String(entry["text"])), fnt, fsz)
			var txt_h := tp.get_size().y
			var bh := chips_h + txt_h + pad_v
			built.append({
				"kind": entry["kind"],
				"chip_rows": chip_rows,
				"chip_h": ch_h,
				"chips_h": chips_h,
				"tp": tp,
				"height": bh
			})
			total_h += bh + (blk_gap if idx + 1 < raw_entries.size() else 0.0)

		_rule_blocks = built
		_rules_total_h = total_h
		_rules_blk_gap = blk_gap
		if total_h <= avail_h or (fsz == 10 and not want_chips):
			break

	var quote_raw := _clean_text(String(_data.get("memoryQuote", _data.get("quote", "")))).strip_edges()
	while quote_raw.begins_with("“") or quote_raw.begins_with("\"") or quote_raw.begins_with("「"):
		quote_raw = quote_raw.substr(1).strip_edges()
	while quote_raw.ends_with("”") or quote_raw.ends_with("\"") or quote_raw.ends_with("」"):
		quote_raw = quote_raw.substr(0, quote_raw.length() - 1).strip_edges()
	if quote_raw != "" and db.font_sans != null:
		var qtp := TextParagraph.new()
		qtp.width = 182.0
		qtp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		qtp.max_lines_visible = 5
		qtp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		qtp.add_string(_bind_cjk_punctuation("「" + quote_raw + "」"), db.font_sans, 11)
		_quote_paragraph = qtp
		_quote_box_size = Vector2(198.0, qtp.get_size().y + 16.0)

func _get_req_text() -> String:
	if _card_kind != "card":
		return ""
	var ui_txt: Dictionary = _data.get("uiText", {})
	return _clean_text(String(ui_txt.get("reqText", "")))

func _compute_rules_top_y() -> float:
	if _card_kind == "role":
		return 128.0
	if _card_kind == "talent":
		return 108.0
	return 126.0 if _get_req_text() != "" else 106.0

# ==================== 多层次精细渲染总控 ====================

func _draw() -> void:
	if _db() == null:
		return
	if not _data.is_empty():
		if _compact_mode and _compact_chip_rows.is_empty() and _compact_paragraph == null:
			_rebuild_text_layout()
		elif not _compact_mode and _rule_blocks.is_empty():
			_rebuild_text_layout()
	if _face_down:
		_draw_card_back()
		return
	if _compact_mode:
		_draw_compact_card()
		return
	_draw_full_card()

# ==================== 1. 石墨档案病历卡背 ====================

func _draw_card_back() -> void:
	var w := size.x
	var h := size.y
	var r := 8.0 if _compact_mode else 10.0

	_draw_shadow_layers(w, h, r)

	_draw_rrect_filled(Rect2(0, 2, w, h), r, Color("#0C0F14"))
	_draw_rrect_filled(Rect2(0, 0, w, h), r, Color("#171B24"))
	_draw_rrect_filled(Rect2(4, 4, w - 8, h - 8), maxf(4.0, r - 2.0), Color("#1F2532"))
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, Color("#4E5B70"), 1.4)
	_draw_rrect_stroke(Rect2(6.0, 6.0, w - 12.0, h - 12.0), maxf(3.0, r - 3.0), Color("#364153"), 1.0)

	var grid_col := Color("#93C5FD", 0.05)
	var step := 16.0
	var gx := 12.0
	while gx < w - 12.0:
		draw_line(Vector2(gx, 10.0), Vector2(gx, h - 10.0), grid_col, 1.0)
		gx += step
	var gy := 12.0
	while gy < h - 12.0:
		draw_line(Vector2(10.0, gy), Vector2(w - 10.0, gy), grid_col, 1.0)
		gy += step

	var center := Vector2(w * 0.5, h * 0.5)
	var outer_r := minf(w, h) * 0.28
	draw_circle(center, outer_r + 5.0, Color("#11151D", 0.80))
	draw_arc(center, outer_r + 4.0, 0.0, TAU, 48, Color("#5A6B82", 0.78), 1.2, true)
	draw_arc(center, outer_r, 0.0, TAU, 48, Color("#D4AF37", 0.48), 1.5, true)
	draw_circle(center, outer_r - 3.0, Color("#181E28"))

	var emblem_tex: Texture2D = _db().get_icon("tree_emblem")
	if emblem_tex != null:
		var esz := outer_r * 1.45
		draw_texture_rect(emblem_tex, Rect2(center - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false)

# ==================== 2. 分色精密仪器紧凑蓝牌槽 (152 × 92) ====================

func _draw_compact_card() -> void:
	_blue_btn_rect = Rect2()
	_redeem_btn_rect = Rect2()
	_header_tag_rects.clear()
	var w := size.x
	var h := size.y
	var r := 8.0
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.2)
	var pal := _get_compact_domain_palette()
	var hdr_col: Color = pal["hdr"]
	var strip_col: Color = pal["strip"]
	var dom_border: Color = pal["border"]
	var dom_accent: Color = pal["accent"]
	var tag_match := _highlighted_tag_key != "" and has_tag(_highlighted_tag_key)

	_draw_shadow_layers(w, h, r)

	if tag_match:
		var t_col := GameDBType.tag_color(_highlighted_tag_key)
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color(t_col.r, t_col.g, t_col.b, 0.36 + 0.20 * pulse))
	elif _selected or (_blue_ready and not _blue_used):
		var glow_alpha := 0.36 if _selected else (0.16 + 0.16 * pulse)
		_draw_rrect_filled(Rect2(-2.5, -2.5, w + 5.0, h + 5.0), r + 2.0, Color("#23785E", glow_alpha))

	_draw_rrect_filled(Rect2(0, 2.0, w, h), r, Color("#141922"))
	_draw_rrect_filled(Rect2(0, 0, w, h), r, Color("#F4F5F8"))

	var active_hdr := hdr_col.lightened(0.08) if _hovered else hdr_col
	_draw_rrect_filled(Rect2(1, 1, w - 2, 24), r - 1.0, active_hdr)
	draw_rect(Rect2(1, 13, w - 2, 12), active_hdr)
	draw_line(Vector2(6, 2.0), Vector2(w - 6, 2.0), Color("#93C5FD", 0.55), 1.2)

	var strip_rect := Rect2(5.0, 27.0, w - 10.0, 34.0)
	_draw_rrect_filled(strip_rect, 5.0, strip_col)
	_draw_rrect_stroke(strip_rect, 5.0, dom_border.lerp(Color("#CBD5E1"), 0.40), 1.0)
	draw_rect(Rect2(strip_rect.position.x, strip_rect.position.y + 3.0, 3.5, strip_rect.size.y - 6.0), dom_accent)

	var tags: Array = _data.get("tags", [])
	var show_tags := mini(tags.size(), 2)
	var c_tag_sz := 19.0
	for ti in range(show_tags):
		var t_key := String(tags[show_tags - 1 - ti])
		var tx := w - 23.0 - float(ti) * 20.5
		var ty := 3.0
		_header_tag_rects.append({"tag": t_key, "rect": Rect2(tx - 2.0, ty - 2.0, c_tag_sz + 4.0, c_tag_sz + 4.0)})
		if t_key == "psy" or t_key == "trust":
			GameDBType.draw_octagon_badge(self, Rect2(tx - 1.2, ty - 1.2, c_tag_sz + 2.4, c_tag_sz + 2.4), Color("#2A2112", 0.92), Color("#F59E0B"), 1.4)
		var tag_tex: Texture2D = _db().get_tag_icon(t_key)
		if tag_tex != null:
			draw_texture_rect(tag_tex, Rect2(tx, ty, c_tag_sz, c_tag_sz), false)
		if _highlighted_tag_key == t_key or _hovered_tag_key == t_key:
			draw_arc(Vector2(tx + c_tag_sz * 0.5, ty + c_tag_sz * 0.5), c_tag_sz * 0.5 + 2.2, 0.0, TAU, 24, Color("#FEF08A"), 1.8, true)

	var card_title := _clean_text(String(_data.get("name", "未命名")))
	if _db().font_bold != null:
		var max_tw := w - 14.0 - float(show_tags) * 21.0
		draw_string(
			_db().font_bold,
			Vector2(7.5, 17.5),
			card_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(44.0, max_tw),
			12,
			Color("#FFFFFF")
		)

	if not _compact_chip_rows.is_empty():
		var total_ch := float(_compact_chip_rows.size()) * _compact_chip_h + float(maxi(0, _compact_chip_rows.size() - 1)) * 1.5
		var cy := strip_rect.position.y + (strip_rect.size.y - total_ch) * 0.5
		for crow in _compact_chip_rows:
			var r_items: Array = crow["items"]
			var r_w := float(crow["total_w"])
			var sx := strip_rect.position.x + maxf(5.0, (strip_rect.size.x - r_w) * 0.5)
			_draw_chip_row(r_items, Vector2(sx, cy), _compact_chip_h)
			cy += _compact_chip_h + 1.5
	elif _compact_paragraph != null:
		var py := strip_rect.position.y + maxf(3.0, (strip_rect.size.y - _compact_paragraph.get_size().y) * 0.5)
		_compact_paragraph.draw(get_canvas_item(), Vector2(strip_rect.position.x + 7.0, py), Color("#181B20"))

	# 底部状态与按钮栏
	var left_cursor := 5.5
	if _has_token_slot:
		var tok_w := 42.0 if _can_redeem else 62.0
		var tok_rect := Rect2(left_cursor, 64.0, tok_w, 22.0)
		_draw_rrect_filled(tok_rect, 5.0, Color("#242934"))
		_draw_rrect_stroke(tok_rect, 5.0, Color("#D97706", 0.85), 1.0)
		_draw_square_amber_token(Vector2(left_cursor + 4.5, 68.5), 13.0, false)

		var tok_name := _clean_text(String(_data.get("tokenName", "")))
		var tok_txt := ("×" + str(_tokens)) if _can_redeem or tok_name == "" else (tok_name + " " + str(_tokens))
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(left_cursor + 20.5, 79.0), tok_txt, HORIZONTAL_ALIGNMENT_LEFT, tok_w - 22.5, 10, Color("#FDE68A"))
		left_cursor += tok_w + 4.0

		if _can_redeem:
			_redeem_btn_rect = Rect2(left_cursor, 64.0, 38.0, 22.0)
			_draw_rrect_filled(_redeem_btn_rect, 5.0, Color("#B45309"))
			_draw_rrect_stroke(_redeem_btn_rect, 5.0, Color("#FBBF24"), 1.1)
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_redeem_btn_rect.position.x + 3.0, 79.0), _redeem_label, HORIZONTAL_ALIGNMENT_CENTER, 32.0, 10, Color("#FFFFFF"))

	var has_blue_act := _data.has("blueAction") and typeof(_data["blueAction"]) == TYPE_DICTIONARY and not (_data["blueAction"] as Dictionary).is_empty()
	if has_blue_act:
		_blue_btn_rect = Rect2(w - 61.5, 64.0, 56.0, 22.0)
		if _blue_used:
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#DCE2EA"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#B0BCCB"), 1.0)
			draw_circle(Vector2(_blue_btn_rect.position.x + 8.0, _blue_btn_rect.position.y + 11.0), 3.0, Color("#64748B"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 14.0, 78.5), "今日已用", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 9, Color("#475569"))
		elif _blue_ready:
			_draw_rrect_filled(Rect2(_blue_btn_rect.position - Vector2(1.5, 1.5), _blue_btn_rect.size + Vector2(3.0, 3.0)), 6.0, Color("#23785E", 0.22 + 0.20 * pulse))
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#1F7A5C"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#6EE7B7"), 1.2)
			draw_colored_polygon(PackedVector2Array([
				Vector2(_blue_btn_rect.position.x + 7.5, _blue_btn_rect.position.y + 7.2),
				Vector2(_blue_btn_rect.position.x + 13.5, _blue_btn_rect.position.y + 11.0),
				Vector2(_blue_btn_rect.position.x + 7.5, _blue_btn_rect.position.y + 14.8)
			]), Color("#ECFDF5"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 16.5, 79.0), "可发动", HORIZONTAL_ALIGNMENT_LEFT, 37.0, 10, Color("#FFFFFF"))
		else:
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#E4EAF2"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#94A3B8"), 1.0)
			draw_circle(Vector2(_blue_btn_rect.position.x + 9.0, _blue_btn_rect.position.y + 11.0), 3.0, dom_border)
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 16.5, 79.0), "待发动", HORIZONTAL_ALIGNMENT_LEFT, 37.0, 9, Color("#334155"))
	else:
		var badge_r := Rect2(w - 46.0, 65.5, 40.0, 19.0)
		_draw_rrect_filled(badge_r, 9.5, hdr_col.lerp(Color("#FFFFFF"), 0.86))
		_draw_rrect_stroke(badge_r, 9.5, dom_border.lerp(Color("#FFFFFF"), 0.25), 1.0)
		draw_circle(Vector2(badge_r.position.x + 8.0, badge_r.position.y + 9.5), 2.8, hdr_col)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(badge_r.position.x + 13.5, 79.0), "常驻", HORIZONTAL_ALIGNMENT_LEFT, 25.0, 9, hdr_col)

	# 蓝牌四角工业铆钉
	for rv in [Vector2(4.0, 24.5), Vector2(w - 4.0, 24.5), Vector2(4.0, h - 4.0), Vector2(w - 4.0, h - 4.0)]:
		draw_circle(rv, 1.3, dom_accent.lerp(Color("#64748B"), 0.5))

	var border_col := Color("#1F7A5C") if (_selected or (_blue_ready and not _blue_used)) else (dom_accent if _hovered else dom_border)
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, border_col, 1.8 if (_selected or _blue_ready) else 1.25)

# ==================== 3. 标准实体骨瓷卡牌 (188 × 268) ====================

func _draw_full_card() -> void:
	_header_tag_rects.clear()
	var w := size.x
	var h := size.y
	var r := 10.0
	var tag_match := _highlighted_tag_key != "" and has_tag(_highlighted_tag_key)

	_draw_shadow_layers(w, h, r)

	var accent_col := _get_accent_color()
	if tag_match:
		var tm_pulse := 0.38 + 0.18 * sin(_anim_time * 4.6)
		var tm_col := GameDBType.tag_color(_highlighted_tag_key)
		_draw_rrect_filled(Rect2(-4.5, -4.5, w + 9.0, h + 9.0), r + 4.0, Color(tm_col.r, tm_col.g, tm_col.b, tm_pulse))
	elif _selected:
		var sel_pulse := 0.32 + 0.12 * sin(_anim_time * 3.8)
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color("#D97706" if _card_kind == "card" else "#286684", sel_pulse))
	elif _playable and (_hovered or _elevated):
		_draw_rrect_filled(Rect2(-2.5, -2.5, w + 5.0, h + 5.0), r + 2.0, Color(accent_col.r, accent_col.g, accent_col.b, 0.28))

	# 三色牌与八角色独立卡纸底色区分
	var edge_col := Color("#A8B4C2")
	var paper_col := GameDBType.COL_PORCELAIN
	match _card_type:
		"green":
			edge_col = Color("#7BA898")
			paper_col = Color("#F6F5F0") if _playable else Color("#ECEEEB")
		"blue":
			edge_col = Color("#7D94B0")
			paper_col = Color("#EEF2F7") if _playable else Color("#E4EAF1")
		"red":
			edge_col = Color("#C48A94")
			paper_col = Color("#FAF1F2") if _playable else Color("#F1E6E8")
		"role":
			var liv := GameDBType.get_role_livery(_card_id)
			edge_col = (liv["primary"] as Color).lerp(Color("#94A3B8"), 0.35)
			paper_col = liv["paper_bg"] as Color
		"talent":
			edge_col = Color("#9B8EC4")
			paper_col = Color("#F5F3FA")

	_draw_rrect_filled(Rect2(0, 2.5, w, h), r, edge_col)
	_draw_rrect_filled(Rect2(0, 0, w, h), r, paper_col)

	_draw_header_band(w)
	_draw_header_contents(w)

	if _card_kind == "role":
		_draw_role_upper_section(Rect2(8.0, 39.5, w - 16.0, 84.5), paper_col)
	elif _card_kind == "talent":
		_draw_talent_art_window(Rect2(8.0, 39.5, w - 16.0, 64.5), paper_col)
	else:
		_draw_clinical_art_window(Rect2(8.0, 39.5, w - 16.0, 62.5), paper_col)

	_draw_rules_section(w)
	_draw_footer_section(w, h)
	_draw_split_payment_micro_badge()

	# 蓝牌四角铆钉、红牌顶边警示刻度，强化一眼辨识廓形
	if _card_type == "blue":
		for rv in [Vector2(5.5, 41.0), Vector2(w - 5.5, 41.0), Vector2(5.5, h - 5.5), Vector2(w - 5.5, h - 5.5)]:
			draw_circle(rv, 1.8, Color("#476282"))
			draw_circle(rv - Vector2(0.4, 0.4), 0.8, Color("#CBD5E1"))

	var outer_border := _get_outer_border_color()
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, outer_border, 2.2 if (_selected or _hovered) else 1.6)

	if _selected:
		var chk_c := Vector2(w - 14.0, h - 14.0)
		draw_circle(chk_c, 9.5, Color("#D97706"))
		draw_arc(chk_c, 9.5, 0.0, TAU, 24, Color("#FFFFFF"), 1.5, true)
		draw_polyline(PackedVector2Array([
			chk_c + Vector2(-4.2, 0.2),
			chk_c + Vector2(-1.2, 3.2),
			chk_c + Vector2(4.5, -3.2)
		]), Color("#FFFFFF"), 2.1, true)
		if _card_kind == "card" and _db().font_bold != null:
			var top_tab := Rect2(w * 0.5 - 27.0, -12.0, 54.0, 19.0)
			_draw_rrect_filled(top_tab, 9.5, Color("#D97706"))
			_draw_rrect_stroke(top_tab, 9.5, Color("#FEF08A"), 1.4)
			draw_string(_db().font_bold, Vector2(top_tab.position.x, top_tab.position.y + 13.5), "✓ 已选", HORIZONTAL_ALIGNMENT_CENTER, 54.0, 10, Color("#FFFFFF"))

	# 悬停补充说明与台词统一移至卡牌侧边气泡，绝不向上遮挡蓝牌常驻栏
	if not _playable and _hovered and _reason != "" and _db().font_bold != null:
		_draw_side_reason_pod(w)
	elif (_hovered or _show_quote) and _quote_paragraph != null:
		_draw_side_quote_pod(w)

func _draw_shadow_layers(w: float, h: float, r: float) -> void:
	if _hovered or _elevated:
		_draw_rrect_filled(Rect2(4.0, 15.0, w, h), r + 2.0, Color(0.04, 0.06, 0.10, 0.11))
		_draw_rrect_filled(Rect2(2.5, 9.5, w, h), r + 1.0, Color(0.04, 0.06, 0.10, 0.16))
		_draw_rrect_filled(Rect2(1.0, 4.0, w, h), r, Color(0.04, 0.06, 0.10, 0.22))
	else:
		_draw_rrect_filled(Rect2(1.5, 4.0, w, h), r + 0.5, Color(0.04, 0.06, 0.10, 0.12))
		_draw_rrect_filled(Rect2(0.5, 1.8, w, h), r, Color(0.04, 0.06, 0.10, 0.16))

func _draw_header_band(w: float) -> void:
	var band_bg := Color("#1E6F54")
	var top_bar := Color("#6EE7B7")
	var sep_col := Color("#134E3A")
	match _card_type:
		"green":
			band_bg = Color("#158055")
			top_bar = Color("#6EE7B7")
			sep_col = Color("#0D5C3D")
		"blue":
			band_bg = Color("#1B437E")
			top_bar = Color("#60A5FA")
			sep_col = Color("#122B54")
		"red":
			band_bg = Color("#B42338")
			top_bar = Color("#FDA4AF")
			sep_col = Color("#7F1626")
		"role":
			var liv := GameDBType.get_role_livery(_card_id)
			band_bg = liv["dark_bg"] as Color
			top_bar = liv["accent"] as Color
			sep_col = liv["primary"] as Color
		"talent":
			band_bg = Color("#2C1F4A")
			top_bar = Color("#C4B5FD")
			sep_col = Color("#4C357D")

	_draw_rrect_filled(Rect2(1.0, 1.0, w - 2.0, 36.0), 9.0, band_bg)
	draw_rect(Rect2(1.0, 20.0, w - 2.0, 17.0), band_bg)
	_draw_rrect_filled(Rect2(2.0, 1.0, w - 4.0, 3.2), 3.0, top_bar)

	# 红牌专属顶栏警示斜纹，一眼区分突发事件卡与常规行动卡
	if _card_type == "red":
		var stripe_col := Color(1.0, 0.85, 0.88, 0.13)
		var sx := 14.0
		while sx < w - 12.0:
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx, 36.5),
				Vector2(sx + 6.0, 36.5),
				Vector2(sx + 15.0, 4.0),
				Vector2(sx + 9.0, 4.0)
			]), stripe_col)
			sx += 18.0
	elif _card_type == "blue":
		draw_line(Vector2(6.0, 34.6), Vector2(w - 6.0, 34.6), Color("#93C5FD", 0.32), 1.0)

	draw_line(Vector2(2.0, 37.0), Vector2(w - 2.0, 37.0), sep_col, 1.4)

func _draw_header_contents(w: float) -> void:
	var title_x := 10.0
	var title_col := Color("#FFFFFF")

	if _card_kind == "card":
		var discounted := _effective_cost < _base_cost
		if discounted:
			# 严禁绘制红色斜杠划掉原价！折后价直接显示为清爽翡翠八边形
			var mint_tex: Texture2D = _db().get_icon("plate_stamina_mint")
			if mint_tex != null:
				draw_texture_rect(mint_tex, Rect2(5.5, 4.8, 29.0, 29.0), false)
			else:
				GameDBType.draw_octagon_badge(self, Rect2(6.0, 5.4, 28.0, 28.0), Color("#D1FAE5"), Color("#10B981"), 2.0)
			_draw_centered_num(Vector2(20.0, 19.4), str(_effective_cost), 15, Color("#064E3B"), Color("#ECFDF5"))
			title_x = 38.0
		else:
			var gold_tex: Texture2D = _db().get_icon("plate_stamina_gold")
			if gold_tex != null:
				draw_texture_rect(gold_tex, Rect2(5.5, 4.8, 29.0, 29.0), false)
			else:
				GameDBType.draw_octagon_badge(self, Rect2(6.0, 5.4, 28.0, 28.0), Color("#FEF3C7"), Color("#D97706"), 2.0)
			_draw_centered_num(Vector2(20.0, 19.4), str(_effective_cost), 15, Color("#181B20"), Color("#FEF9C3"))
			title_x = 38.0
	elif _card_kind == "talent":
		var mem_tex: Texture2D = _db().get_res_icon("psy")
		if mem_tex != null:
			draw_texture_rect(mem_tex, Rect2(8.0, 9.0, 19.5, 19.5), false)
		title_x = 31.0
	elif _card_kind == "role":
		var liv := GameDBType.get_role_livery(_card_id)
		var rcode := String(_data.get("code", _card_id))
		if rcode != "" and _db().font_num != null:
			var cpill := Rect2(7.0, 10.0, 27.0, 17.0)
			_draw_rrect_filled(cpill, 4.0, (liv["primary"] as Color).darkened(0.28))
			_draw_rrect_stroke(cpill, 4.0, liv["accent"] as Color, 1.1)
			draw_string(_db().font_num, Vector2(8.0, 22.5), rcode, HORIZONTAL_ALIGNMENT_CENTER, 25.0, 10, Color("#FFFFFF"))
			title_x = 38.0

	var tags: Array = _data.get("tags", [])
	var tag_count := mini(tags.size(), 3)
	var tag_sz := 25.0 if tag_count >= 3 else 27.0
	var tag_step := 24.8 if tag_count >= 3 else 28.0
	var right_limit := w - 4.5
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.5)

	for i in range(tag_count):
		var t_key := String(tags[tag_count - 1 - i])
		var t_tex: Texture2D = _db().get_tag_icon(t_key)
		var tx := right_limit - tag_sz - float(i) * tag_step
		var ty := (37.0 - tag_sz) * 0.5
		var tc_center := Vector2(tx + tag_sz * 0.5, ty + tag_sz * 0.5)
		_header_tag_rects.append({"tag": t_key, "rect": Rect2(tx - 2.0, ty - 2.0, tag_sz + 4.0, tag_sz + 4.0)})
		# 零文字纯视觉珐琅徽章：异能与信任度嵌同色系宝石底金色切角八边形，其余配轻巧微阴影与细白边
		if t_key == "psy" or t_key == "trust":
			var oct_rect := Rect2(tx - 1.4, ty - 1.4, tag_sz + 2.8, tag_sz + 2.8)
			var is_offset_used := _selected and int(_pay_plan.get(t_key, 0)) > 0
			var oct_fill := Color("#3B0764", 0.96) if t_key == "psy" else Color("#0C4A6E", 0.96)
			if _hovered or is_offset_used:
				GameDBType.draw_octagon_badge(
					self,
					Rect2(oct_rect.position - Vector2(1.4, 1.4), oct_rect.size + Vector2(2.8, 2.8)),
					Color("#FBBF24", 0.26 + 0.18 * pulse),
					Color("#FDE68A", 0.72),
					1.1
				)
			GameDBType.draw_octagon_badge(self, oct_rect, oct_fill, Color("#FBBF24"), 1.6)
		else:
			draw_circle(tc_center + Vector2(0.0, 1.0), tag_sz * 0.5 + 1.0, Color(0.02, 0.04, 0.08, 0.38))
			draw_circle(tc_center, tag_sz * 0.5 + 0.6, Color("#F8FAFC", 0.90))
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(tx, ty, tag_sz, tag_sz), false)
		if _highlighted_tag_key == t_key or _hovered_tag_key == t_key:
			draw_arc(tc_center, tag_sz * 0.5 + 2.8, 0.0, TAU, 28, Color("#FEF08A"), 2.2, true)

	var tags_left_x := right_limit - float(tag_count) * tag_step - 3.0 if tag_count > 0 else w - 8.0
	var avail_title_w := maxf(34.0, tags_left_x - title_x)

	var card_title := _clean_text(String(_data.get("name", "")))
	if _db().font_bold != null and card_title != "":
		var t_fsz := 13
		if card_title.length() >= 7 or (card_title.length() >= 5 and avail_title_w < 68.0):
			t_fsz = 10
		elif card_title.length() >= 5 or (card_title.length() >= 4 and avail_title_w < 74.0):
			t_fsz = 11
		draw_string(
			_db().font_bold,
			Vector2(title_x, 23.8),
			card_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			avail_title_w,
			t_fsz,
			title_col
		)

func _draw_split_payment_micro_badge() -> void:
	# 对标《殖民火星》自由配比：未选中的手牌绝不预印混合抵扣胶囊，选中时置于插画窗中上避免遮挡左脊牌标
	if _card_kind != "card" or not _playable or not _selected or _pay_plan.is_empty():
		return
	var psy_u := int(_pay_plan.get("psy", 0))
	var trust_u := int(_pay_plan.get("trust", 0))
	var sta_u := int(_pay_plan.get("stamina", 0))
	if psy_u <= 0 and trust_u <= 0:
		return

	var parts: Array[Dictionary] = []
	if sta_u > 0:
		parts.append({"res": "stamina", "val": str(sta_u), "col": Color("#FDE68A")})
	if psy_u > 0:
		parts.append({"res": "psy", "val": str(psy_u), "col": Color("#DDD6FE")})
	if trust_u > 0:
		parts.append({"res": "trust", "val": str(trust_u), "col": Color("#BAE6FD")})

	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var pill_w := 8.0
	for item in parts:
		var val_w := fnt.get_string_size(String(item["val"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x if fnt != null else 12.0
		item["val_w"] = val_w
		pill_w += 15.0 + val_w + 5.0
	pill_w -= 3.0

	var prect := Rect2(33.5, 40.0, pill_w, 17.5)
	_draw_rrect_filled(prect, 8.5, Color("#181C24", 0.94))
	_draw_rrect_stroke(prect, 8.5, Color("#F59E0B", 0.92), 1.2)

	var px := prect.position.x + 4.5
	for item in parts:
		var itex: Texture2D = _db().get_res_icon(String(item["res"]))
		if itex != null:
			draw_texture_rect(itex, Rect2(px, prect.position.y + 2.2, 13.0, 13.0), false)
		if fnt != null:
			draw_string(fnt, Vector2(px + 14.5, prect.position.y + 13.0), String(item["val"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, item["col"] as Color)
		px += 15.0 + float(item["val_w"]) + 5.0

# ==================== 4. 三色差异化插画窗与八角色立绘舱 ====================

func _draw_clinical_art_window(rect: Rect2, paper_col: Color) -> void:
	var tags: Array = _data.get("tags", [])
	var art_tag := _pick_art_tag(tags)
	var center := rect.position + rect.size * 0.5
	var art_tex := _load_art_texture_safe(_resolve_art_path())

	match _card_type:
		"green":
			var r := 6.0
			_draw_rrect_filled(rect, r, Color("#E3F3EC"))
			if art_tex != null:
				_draw_cover_texture(art_tex, rect, 0.40, Color(0.97, 1.0, 0.98, 0.95))
				draw_rect(Rect2(rect.position.x, rect.end.y - 18.0, rect.size.x, 18.0), Color("#0D2B22", 0.24))
			else:
				_draw_clinical_grid(rect, Color("#1D8A6C", 0.12), 12.0, 11.0)
			_draw_green_ecg_waveform(rect, art_tex != null)
			_mask_rect_rounded_corners(rect, r, paper_col)
			_draw_rrect_stroke(rect, r, Color("#23785E", 0.72), 1.3)

		"blue":
			# 蓝牌专属：45度切角八边形精密仪器视窗
			var cut := 10.0
			draw_rect(rect, Color("#15263B"))
			if art_tex != null:
				_draw_cover_texture(art_tex, rect, 0.40, Color(0.86, 0.94, 1.0, 0.92))
				draw_rect(rect, Color("#0E1D30", 0.24))
			var scan_x := rect.position.x + 10.0 + fmod(_anim_time * 32.0, rect.size.x - 20.0)
			draw_line(Vector2(scan_x, rect.position.y + 2.0), Vector2(scan_x, rect.end.y - 2.0), Color("#60A5FA", 0.20), 4.0)
			_mask_rect_chamfer_corners(rect, cut, paper_col)
			_draw_chamfer_stroke(rect, cut, Color("#2B5482"), 1.6)

		_:
			# 红牌专属：警戒切角视窗与脉冲靶心
			var cut_r := 8.0
			draw_rect(rect, Color("#FBE9EC"))
			if art_tex != null:
				_draw_cover_texture(art_tex, rect, 0.42, Color(1.0, 0.92, 0.94, 0.94))
				draw_rect(rect, Color("#4C101D", 0.22))
			for i in range(2):
				var phase := fmod(_anim_time * 0.45 + float(i) * 0.5, 1.0)
				var rad := lerpf(12.0, 44.0, phase)
				var alpha := (1.0 - phase) * 0.36
				draw_arc(center, rad, 0.0, TAU, 40, Color("#FDA4AF", alpha), 1.4, true)
			_mask_rect_chamfer_corners(rect, cut_r, paper_col)
			_draw_chamfer_stroke(rect, cut_r, Color("#B83342"), 1.6)

	if _has_token_slot:
		var t_name := _clean_text(String(_data.get("tokenName", "")))
		var t_str := (t_name + " " + str(_tokens)).strip_edges()
		var pill_w := 58.0 if t_name != "" else 38.0
		var pill := Rect2(rect.end.x - pill_w - 4.5, rect.position.y + 4.5, pill_w, 17.5)
		_draw_rrect_filled(pill, 5.0, Color("#181C24", 0.92))
		_draw_rrect_stroke(pill, 5.0, Color("#FBBF24", 0.88), 1.0)
		_draw_square_amber_token(Vector2(pill.position.x + 4.0, pill.position.y + 3.2), 11.0, false)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(pill.position.x + 18.0, pill.position.y + 12.8), t_str, HORIZONTAL_ALIGNMENT_LEFT, pill_w - 20.0, 9, Color("#FEF3C7"))

	var pack_str := String(_data.get("pack", ""))
	var ep_raw := String(_data.get("storyEpisode", ""))
	if (pack_str == "memory" or ep_raw != "") and _db().font_bold != null:
		var ep_label := String(EPISODE_SHORT_NAMES.get(ep_raw, ep_raw if ep_raw != "" else "记忆"))
		var ep_w := _db().font_bold.get_string_size(ep_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 10.0
		var ep_r := Rect2(rect.end.x - ep_w - 4.5, rect.end.y - 17.5, ep_w, 14.0)
		_draw_rrect_filled(ep_r, 4.5, Color("#141926", 0.84))
		_draw_rrect_stroke(ep_r, 4.5, Color("#A5B4FC", 0.68), 0.9)
		draw_string(_db().font_bold, Vector2(ep_r.position.x, ep_r.position.y + 10.2), ep_label, HORIZONTAL_ALIGNMENT_CENTER, ep_w, 8, Color("#E0E7FF"))

	_draw_left_spine_badges(rect)


func _draw_left_spine_badges(rect: Rect2) -> void:
	# 仅当卡牌处于紧凑扇形手牌中被右侧邻牌遮挡（且未悬停放大）时，才在左脊露出纯图形徽章与鎏金高分章
	# 单张完整展示（选配、图鉴、平铺网格、终局、悬停态）时完全隐藏，彻底释放插画窗呼吸感！
	if _card_kind != "card" or not _spine_occluded or _hovered or _selected:
		return
	var raw_tags: Array = _data.get("tags", [])
	var spine_tags: Array[String] = []
	for t in raw_tags:
		var ts := String(t)
		if ts != "event" and spine_tags.size() < 2:
			spine_tags.append(ts)
	if spine_tags.is_empty() and not raw_tags.is_empty():
		spine_tags.append(String(raw_tags[0]))

	var has_finisher := is_vp_finisher()
	var item_cnt := spine_tags.size() + (1 if has_finisher else 0)
	if item_cnt == 0:
		return

	var bsz := 16.8 if item_cnt >= 3 else 18.4
	var step_y := bsz + (1.8 if item_cnt >= 3 else 2.6)
	var track_h := float(item_cnt) * bsz + float(maxi(0, item_cnt - 1)) * (step_y - bsz) + 4.4
	var track_r := Rect2(rect.position.x + 2.0, rect.position.y + 2.0, 20.6, minf(rect.size.y - 4.0, track_h))
	_draw_rrect_filled(track_r, 10.3, Color(0.06, 0.09, 0.14, 0.44))

	var cx := track_r.position.x + track_r.size.x * 0.5
	var cy := track_r.position.y + 2.2 + bsz * 0.5
	for tk in spine_tags:
		_header_tag_rects.append({"tag": tk, "rect": Rect2(cx - bsz * 0.5 - 2.0, cy - bsz * 0.5 - 2.0, bsz + 4.0, bsz + 4.0)})
		var ttex := _db().get_tag_icon(tk)
		if tk == "psy" or tk == "trust":
			GameDBType.draw_octagon_badge(self, Rect2(cx - bsz * 0.5 - 1.2, cy - bsz * 0.5 - 1.2, bsz + 2.4, bsz + 2.4), Color("#291F0E", 0.95), Color("#FBBF24"), 1.4)
		else:
			draw_circle(Vector2(cx, cy), bsz * 0.5 + 1.2, Color("#F8FAFC", 0.94))
			draw_circle(Vector2(cx, cy), bsz * 0.5 + 0.1, PhysicalCard.high_contrast_tag_color(tk))
		if ttex != null:
			draw_texture_rect(ttex, Rect2(cx - bsz * 0.5, cy - bsz * 0.5, bsz, bsz), false)
		if _highlighted_tag_key == tk or _hovered_tag_key == tk:
			draw_arc(Vector2(cx, cy), bsz * 0.5 + 2.1, 0.0, TAU, 20, Color("#FEF08A"), 1.8, true)
		cy += step_y

	if has_finisher:
		var vp_d: Dictionary = _data.get("vp", {})
		var crest_r := Rect2(cx - 9.4, cy - bsz * 0.5 - 0.4, 18.8, bsz + 0.8)
		var pulse_g := 0.5 + 0.5 * sin(_anim_time * 3.6)
		GameDBType.draw_octagon_badge(self, Rect2(crest_r.position - Vector2(1.2, 1.2), crest_r.size + Vector2(2.4, 2.4)), Color("#FBBF24", 0.22 + 0.16 * pulse_g), Color(0, 0, 0, 0), 0.0)
		GameDBType.draw_octagon_badge(self, crest_r, Color("#78350F").lerp(Color("#B45309"), 0.55), Color("#FDE68A"), 1.5)
		if vp_d.has("perTag") and typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
			var pt_k := String((vp_d["perTag"] as Dictionary).get("tag", ""))
			var pt_ic := _db().get_tag_icon(pt_k)
			if pt_ic != null:
				draw_texture_rect(pt_ic, Rect2(cx - 6.6, cy - 6.6, 13.2, 13.2), false)
		elif vp_d.has("perBond"):
			var b_ic := _db().get_res_icon("bond")
			if b_ic != null:
				draw_texture_rect(b_ic, Rect2(cx - 6.5, cy - 6.5, 13.0, 13.0), false)
		elif vp_d.has("perSelfToken"):
			_draw_square_amber_token(Vector2(cx - 5.2, cy - 5.2), 10.4, false)
		else:
			var fv := int(vp_d.get("fixed", 2))
			_draw_centered_num(Vector2(cx, cy + 0.2), "+" + str(fv), 10, Color("#FEF9C3"), Color("#451A03"))

func _draw_role_upper_section(rect: Rect2, paper_col: Color) -> void:
	var liv := GameDBType.get_role_livery(_card_id)
	var prim_col: Color = liv["primary"]
	var acc_col: Color = liv["accent"]
	var dark_col: Color = liv["dark_bg"]

	var port_rect := Rect2(rect.position.x, rect.position.y, 72.0, rect.size.y)
	var vital_rect := Rect2(rect.position.x + 77.0, rect.position.y, rect.size.x - 77.0, rect.size.y)
	var r := 6.0

	_draw_rrect_filled(port_rect, r, dark_col)
	var role_tex := _load_art_texture_safe(_resolve_art_path())
	var tags: Array = _data.get("tags", [])
	var primary_tag := _pick_art_tag(tags)

	if role_tex != null:
		_draw_cover_texture(role_tex, port_rect, 0.16, Color(1.0, 1.0, 1.0, 0.98))
		draw_rect(Rect2(port_rect.position.x, port_rect.end.y - 18.0, port_rect.size.x, 18.0), Color(dark_col.r, dark_col.g, dark_col.b, 0.45))
	else:
		GameDBType.draw_role_crest(self, port_rect.position + port_rect.size * 0.5, 24.0, _card_id, 0.65)

	_mask_rect_rounded_corners(port_rect, r, paper_col)
	_draw_rrect_stroke(port_rect, r, prim_col, 1.5)

	var sta := int(_data.get("startingStamina", 0))
	var san := int(_data.get("startingSanity", 0))
	var sta_box := Rect2(vital_rect.position.x, vital_rect.position.y, vital_rect.size.x, 23.0)
	var san_box := Rect2(vital_rect.position.x, vital_rect.position.y + 25.5, vital_rect.size.x, 23.0)

	_draw_rrect_filled(sta_box, 5.0, dark_col)
	_draw_rrect_stroke(sta_box, 5.0, Color("#D97706", 0.78), 1.0)
	var sta_tex: Texture2D = _db().get_res_icon("stamina")
	if sta_tex != null:
		draw_texture_rect(sta_tex, Rect2(sta_box.position.x + 4.5, sta_box.position.y + 3.5, 16.0, 16.0), false)
	if _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(sta_box.position.x + 23.0, sta_box.position.y + 15.5), "体力", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 10, Color("#F1F5F9"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(sta_box.position.x + 48.0, sta_box.position.y + 16.8), str(sta), HORIZONTAL_ALIGNMENT_RIGHT, sta_box.size.x - 53.0, 14, Color("#FBBF24"))

	_draw_rrect_filled(san_box, 5.0, dark_col)
	_draw_rrect_stroke(san_box, 5.0, Color("#14B8A6", 0.78), 1.0)
	var san_tex: Texture2D = _db().get_res_icon("sanity")
	if san_tex != null:
		draw_texture_rect(san_tex, Rect2(san_box.position.x + 4.5, san_box.position.y + 3.5, 16.0, 16.0), false)
	if _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(san_box.position.x + 23.0, san_box.position.y + 15.5), "理智", HORIZONTAL_ALIGNMENT_LEFT, 32.0, 10, Color("#F1F5F9"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(san_box.position.x + 48.0, san_box.position.y + 16.8), str(san), HORIZONTAL_ALIGNMENT_RIGHT, san_box.size.x - 53.0, 14, Color("#5EEAD4"))

	var bonus_chips: Array[Dictionary] = []
	var attrs: Dictionary = _data.get("startingAttributes", {})
	for ak in GameDBType.ATTR_ORDER:
		if attrs.has(ak) and int(attrs[ak]) != 0:
			var av := int(attrs[ak])
			var sgn := "+" if av > 0 else ""
			bonus_chips.append({
				"is_attr": true,
				"icon": String(ATTR_TO_RES.get(ak, "stamina")),
				"label": _db().attr_label(ak) + sgn + str(av),
				"neg": av < 0
			})
	var sres: Dictionary = _data.get("startingResources", {})
	for rk in GameDBType.RES_ORDER:
		if sres.has(rk) and int(sres[rk]) != 0:
			var rv := int(sres[rk])
			bonus_chips.append({
				"is_attr": false,
				"icon": rk,
				"label": _db().res_label(rk) + "+" + str(rv),
				"neg": false
			})

	var col_w := (vital_rect.size.x - 3.0) * 0.5
	for bi in range(mini(bonus_chips.size(), 4)):
		var bc: Dictionary = bonus_chips[bi]
		var lbl := String(bc["label"])
		var cw := col_w if bonus_chips.size() > 1 else minf(vital_rect.size.x, 58.0)
		var col_idx := bi % 2
		var row_idx := int(bi / 2.0)
		var bx := vital_rect.position.x + float(col_idx) * (col_w + 3.0)
		var by := vital_rect.position.y + 52.0 + float(row_idx) * 16.8
		var brect := Rect2(bx, by, cw, 15.2)
		if bool(bc["is_attr"]):
			_draw_rrect_filled(brect, 3.5, dark_col)
			_draw_rrect_stroke(brect, 3.5, Color("#F43F5E") if bool(bc["neg"]) else acc_col, 1.0)
		else:
			_draw_rrect_filled(brect, 3.5, (liv["secondary"] as Color))
			_draw_rrect_stroke(brect, 3.5, prim_col, 1.0)
		var btex: Texture2D = _db().get_res_icon(String(bc["icon"]))
		if btex != null:
			draw_texture_rect(btex, Rect2(bx + 2.0, by + 2.1, 11.0, 11.0), false)
		if _db().font_bold != null:
			var fg_c := Color("#FDA4AF") if bool(bc["neg"]) else (Color("#F8FAFC") if bool(bc["is_attr"]) else Color("#181B20"))
			draw_string(_db().font_bold, Vector2(bx + 13.8, by + 11.2), lbl, HORIZONTAL_ALIGNMENT_LEFT, cw - 14.5, 9, fg_c)

func _draw_talent_art_window(rect: Rect2, paper_col: Color) -> void:
	var r := 6.0
	_draw_rrect_filled(rect, r, Color("#211A3D"))
	var art_tex := _load_art_texture_safe(_resolve_art_path())
	var center := rect.position + rect.size * 0.5
	var tags: Array = _data.get("tags", [])
	var primary_tag := _pick_art_tag(tags)

	if art_tex != null:
		_draw_cover_texture(art_tex, rect, 0.36, Color(0.90, 0.88, 1.0, 0.90))
		_draw_rrect_filled(rect, r, Color("#24144A", 0.30))
	else:
		_draw_clinical_grid(rect, Color("#A78BFA", 0.12), 14.0, 11.0)

	for i in range(2):
		var r_wave := 22.0 + float(i) * 11.0 + sin(_anim_time * 2.2 + float(i)) * 2.0
		draw_arc(center, r_wave, -0.75, 0.75, 20, Color("#C4B5FD", 0.42), 1.4, true)
		draw_arc(center, r_wave, PI - 0.75, PI + 0.75, 20, Color("#C4B5FD", 0.42), 1.4, true)

	_mask_rect_rounded_corners(rect, r, paper_col)
	_draw_rrect_stroke(rect, r, Color("#6D5CAE"), 1.3)

func _draw_clinical_grid(rect: Rect2, col: Color, step_x: float, step_y: float) -> void:
	var gx := rect.position.x + step_x
	while gx < rect.end.x - 2.0:
		draw_line(Vector2(gx, rect.position.y + 2.0), Vector2(gx, rect.end.y - 2.0), col, 1.0)
		gx += step_x
	var gy := rect.position.y + step_y
	while gy < rect.end.y - 2.0:
		draw_line(Vector2(rect.position.x + 2.0, gy), Vector2(rect.end.x - 2.0, gy), col, 1.0)
		gy += step_y

func _draw_green_ecg_waveform(rect: Rect2, over_art: bool) -> void:
	var pts := PackedVector2Array()
	var count := 48
	var y_mid := rect.position.y + (rect.size.y * 0.76 if over_art else rect.size.y * 0.56)
	var amp := 0.58 if over_art else 0.90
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
			dy = -14.0 * sin((w_pos - 0.48) / 0.06 * PI)
		elif w_pos >= 0.54 and w_pos < 0.59:
			dy = 7.5 * sin((w_pos - 0.54) / 0.05 * PI)
		elif w_pos >= 0.63 and w_pos < 0.73:
			dy = -4.5 * sin((w_pos - 0.63) / 0.10 * PI)
		pts.append(Vector2(x, y_mid + dy * amp))
	var glow_c := Color("#6EE7B7", 0.28) if over_art else Color("#1D8A6C", 0.22)
	var core_c := Color("#ECFDF5", 0.85) if over_art else Color("#158065", 0.85)
	draw_polyline(pts, glow_c, 3.0, true)
	draw_polyline(pts, core_c, 1.4, true)

func _draw_cover_texture(tex: Texture2D, dest_rect: Rect2, focus_y: float, modulate_col: Color) -> void:
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	if tw <= 1.0 or th <= 1.0 or dest_rect.size.x <= 1.0 or dest_rect.size.y <= 1.0:
		return
	var dst_aspect := dest_rect.size.x / dest_rect.size.y
	var src_aspect := tw / th
	var src_rect := Rect2(0.0, 0.0, tw, th)
	if src_aspect > dst_aspect:
		var sw := th * dst_aspect
		src_rect = Rect2((tw - sw) * 0.5, 0.0, sw, th)
	else:
		var sh := tw / dst_aspect
		src_rect = Rect2(0.0, clampf((th - sh) * focus_y, 0.0, th - sh), tw, sh)
	draw_texture_rect_region(tex, dest_rect, src_rect, modulate_col)

func _mask_rect_rounded_corners(rect: Rect2, radius: float, mask_col: Color) -> void:
	var r := clampf(radius, 1.0, minf(rect.size.x, rect.size.y) * 0.5)
	var segs := 6
	var corners := [
		{"vertex": rect.position, "center": rect.position + Vector2(r, r), "a0": PI, "a1": PI * 1.5},
		{"vertex": Vector2(rect.end.x, rect.position.y), "center": Vector2(rect.end.x - r, rect.position.y + r), "a0": PI * 1.5, "a1": TAU},
		{"vertex": rect.end, "center": rect.end - Vector2(r, r), "a0": 0.0, "a1": PI * 0.5},
		{"vertex": Vector2(rect.position.x, rect.end.y), "center": Vector2(rect.position.x + r, rect.end.y - r), "a0": PI * 0.5, "a1": PI}
	]
	for c in corners:
		var poly := PackedVector2Array()
		poly.append(c["vertex"] as Vector2)
		var ctr: Vector2 = c["center"]
		var a0 := float(c["a0"])
		var a1 := float(c["a1"])
		for s in range(segs + 1):
			var ang := lerpf(a0, a1, float(s) / float(segs))
			poly.append(ctr + Vector2(cos(ang), sin(ang)) * r)
		draw_colored_polygon(poly, mask_col)

func _mask_rect_chamfer_corners(rect: Rect2, cut: float, mask_col: Color) -> void:
	var c := clampf(cut, 2.0, minf(rect.size.x, rect.size.y) * 0.35)
	draw_colored_polygon(PackedVector2Array([rect.position, rect.position + Vector2(c, 0), rect.position + Vector2(0, c)]), mask_col)
	draw_colored_polygon(PackedVector2Array([Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x - c, rect.position.y), Vector2(rect.end.x, rect.position.y + c)]), mask_col)
	draw_colored_polygon(PackedVector2Array([rect.end, Vector2(rect.end.x - c, rect.end.y), Vector2(rect.end.x, rect.end.y - c)]), mask_col)
	draw_colored_polygon(PackedVector2Array([Vector2(rect.position.x, rect.end.y), Vector2(rect.position.x + c, rect.end.y), Vector2(rect.position.x, rect.end.y - c)]), mask_col)

func _draw_chamfer_stroke(rect: Rect2, cut: float, col: Color, width: float) -> void:
	var c := clampf(cut, 2.0, minf(rect.size.x, rect.size.y) * 0.35)
	var pts := PackedVector2Array([
		rect.position + Vector2(c, 0),
		Vector2(rect.end.x - c, rect.position.y),
		Vector2(rect.end.x, rect.position.y + c),
		Vector2(rect.end.x, rect.end.y - c),
		Vector2(rect.end.x - c, rect.end.y),
		Vector2(rect.position.x + c, rect.end.y),
		Vector2(rect.position.x, rect.end.y - c),
		rect.position + Vector2(0, c),
		rect.position + Vector2(c, 0)
	])
	draw_polyline(pts, col, width, true)

func _draw_corner_emblem(center: Vector2, tag_key: String, bg_col: Color, ring_col: Color, badge_sz: float = 20.0) -> void:
	var rad := badge_sz * 0.5 + 1.5
	draw_circle(center, rad, bg_col)
	draw_arc(center, rad, 0.0, TAU, 28, ring_col, 1.2, true)
	var tex: Texture2D = _db().get_tag_icon(tag_key) if tag_key != "" else _db().get_icon("tree_emblem")
	if tex == null:
		tex = _db().get_icon("tree_emblem")
	if tex != null:
		draw_texture_rect(tex, Rect2(center - Vector2(badge_sz * 0.5, badge_sz * 0.5), Vector2(badge_sz, badge_sz)), false)

# ==================== 5. 效果区双层互译渲染（居中大图标公式主角 + 平实短句） ====================

func _draw_rules_section(w: float) -> void:
	var req_str := _get_req_text()
	if req_str != "":
		var req_rect := Rect2(8.0, 105.0, w - 16.0, 18.5)
		var req_fsz := 9 if req_str.length() >= 14 else 10
		if _req_state == "met":
			# 局内手牌条件已达成：沉稳翡翠绿勾核验条，绝不误报红色！
			_draw_rrect_filled(req_rect, 4.5, Color("#E4F5EC"))
			_draw_rrect_stroke(req_rect, 4.5, Color("#23785E", 0.72), 1.0)
			_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 16.0, req_rect.size.y), 4.0, Color("#1F7358"))
			draw_polyline(PackedVector2Array([
				req_rect.position + Vector2(4.2, 9.5),
				req_rect.position + Vector2(7.0, 12.6),
				req_rect.position + Vector2(11.8, 6.2)
			]), Color("#FFFFFF"), 1.8, true)
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(req_rect.position.x + 20.0, req_rect.position.y + 13.4), req_str, HORIZONTAL_ALIGNMENT_LEFT, req_rect.size.x - 22.0, req_fsz, Color("#134E3A"))
		elif _req_state == "unmet":
			# 局内手牌条件未达成：猩红警示锁条
			_draw_rrect_filled(req_rect, 4.5, Color("#FFF1F2"))
			_draw_rrect_stroke(req_rect, 4.5, Color("#E11D48", 0.80), 1.1)
			_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 16.0, req_rect.size.y), 4.0, Color("#BE123C"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(req_rect.position.x + 5.0, req_rect.position.y + 13.5), "!", HORIZONTAL_ALIGNMENT_CENTER, 6.0, 11, Color("#FFFFFF"))
				draw_string(_db().font_bold, Vector2(req_rect.position.x + 20.0, req_rect.position.y + 13.4), req_str, HORIZONTAL_ALIGNMENT_LEFT, req_rect.size.x - 22.0, req_fsz, Color("#9F1239"))
		else:
			# 选配/图鉴/结算静态预览态：中性冷灰蓝条件条，不误报绿勾或红叹号
			_draw_rrect_filled(req_rect, 4.5, Color("#EEF2F7"))
			_draw_rrect_stroke(req_rect, 4.5, Color("#94A3B8", 0.85), 1.0)
			_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 16.0, req_rect.size.y), 4.0, Color("#475569"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(req_rect.position.x + 3.5, req_rect.position.y + 13.2), "◆", HORIZONTAL_ALIGNMENT_CENTER, 9.0, 9, Color("#F8FAFC"))
				draw_string(_db().font_bold, Vector2(req_rect.position.x + 20.0, req_rect.position.y + 13.4), req_str, HORIZONTAL_ALIGNMENT_LEFT, req_rect.size.x - 22.0, req_fsz, Color("#334155"))

	var panel_top := _compute_rules_top_y()
	var rule_rect := Rect2(8.0, panel_top, w - 16.0, 241.0 - panel_top)
	var rule_bg := Color("#FCFBF8") if _card_type != "blue" else Color("#F6F8FB")
	_draw_rrect_filled(rule_rect, 6.0, rule_bg)
	_draw_rrect_stroke(rule_rect, 6.0, Color("#CBD5E1"), 1.0)

	# 角色牌专属底纹纹章水印
	if _card_kind == "role":
		GameDBType.draw_role_crest(self, rule_rect.position + rule_rect.size * 0.5, 34.0, _card_id, 0.11)

	var cur_y := rule_rect.position.y + 4.5
	var max_y := rule_rect.end.y - 2.5

	if _card_kind == "talent" and not _talent_formula_rows.is_empty():
		var tf_h := float(_talent_formula_rows.size()) * 25.0 + 4.0
		var tf_box := Rect2(rule_rect.position.x + 4.0, cur_y, rule_rect.size.x - 8.0, tf_h)
		_draw_rrect_filled(tf_box, 5.0, Color("#EDE9FE"))
		_draw_rrect_stroke(tf_box, 5.0, Color("#A78BFA", 0.78), 1.0)
		var ry := cur_y + 3.0
		for row in _talent_formula_rows:
			var r_items: Array = row["items"]
			var r_w := float(row["total_w"])
			var start_x := rule_rect.position.x + (rule_rect.size.x - r_w) * 0.5
			_draw_chip_row(r_items, Vector2(start_x, ry), 23.0)
			ry += 25.0
		cur_y += tf_h + 5.5
	elif _rule_blocks.size() == 1 and _card_kind == "card":
		var spare := (max_y - cur_y) - _rules_total_h
		if spare > 10.0:
			cur_y += minf(12.0, spare * 0.22)

	for blk in _rule_blocks:
		var bh := float(blk["height"])
		if cur_y + 8.0 > max_y:
			break
		var kind := String(blk["kind"])
		var tp: TextParagraph = blk["tp"]
		var chip_rows: Array = blk.get("chip_rows", [])
		var chip_h := float(blk.get("chip_h", 19.0))
		var chips_h := float(blk.get("chips_h", 0.0))

		var bg_h := minf(bh, max_y - cur_y)
		var text_col := GameDBType.COL_INK
		if kind == "passive":
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#E8EFF8"))
			draw_rect(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, 3.0, bg_h), Color("#2563EB"))
			text_col = Color("#16325C")
		elif kind == "action":
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#E3F4EE"))
			draw_rect(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, 3.0, bg_h), Color("#1F7358"))
			text_col = Color("#114232")
		elif kind == "immediate" and not chip_rows.is_empty():
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#FFFFFF", 0.92))
			_draw_rrect_stroke(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#DCE4EE"), 1.0)
		elif kind == "vp":
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#FEF9C3", 0.68))
			text_col = Color("#713F12")
		elif kind == "note":
			text_col = Color("#475569")

		var content_y := cur_y + 2.0
		if not chip_rows.is_empty():
			for crow in chip_rows:
				if content_y + chip_h > max_y:
					break
				var c_items: Array = crow["items"]
				var c_w := float(crow["total_w"])
				# 图形公式居中陈列为下半卡面第一视觉焦点（对标《殖民火星》）
				var centered_x := rule_rect.position.x + maxf(7.0, (rule_rect.size.x - c_w) * 0.5)
				_draw_chip_row(c_items, Vector2(centered_x, content_y), chip_h)
				content_y += chip_h + 2.2
			content_y = cur_y + chips_h + 1.5

		if content_y + 6.0 <= max_y:
			tp.draw(get_canvas_item(), Vector2(rule_rect.position.x + 8.0, content_y), text_col)

		cur_y += bh + _rules_blk_gap

func _draw_chip_row(items: Array, origin: Vector2, chip_h: float) -> void:
	var cx := origin.x
	var cy := origin.y
	var gap := 3.5
	for raw_item in items:
		var ch: Dictionary = raw_item
		var cw := float(ch.get("w", 30.0))
		_draw_single_formula_chip(ch, Rect2(cx, cy, cw, chip_h))
		cx += cw + gap

func _draw_single_formula_chip(ch: Dictionary, rect: Rect2) -> void:
	var kind := String(ch["kind"])
	var txt := String(ch.get("text", ""))
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var fsz := 12 if rect.size.y >= 22.5 else (11 if rect.size.y >= 19.5 else (10 if rect.size.y >= 17.0 else 9))

	match kind:
		"attr":
			var neg := bool(ch.get("neg", false))
			_draw_rrect_filled(rect, 4.5, Color("#1A2230"))
			_draw_rrect_stroke(rect, 4.5, Color("#F43F5E" if neg else "#60A5FA"), 1.3)
			for ti in range(3):
				var tx := rect.position.x + 5.0 + float(ti) * 4.0
				draw_line(Vector2(tx, rect.position.y + 1.5), Vector2(tx, rect.position.y + 3.0), Color("#93C5FD", 0.72), 1.0)
			var ic_sz := rect.size.y - 4.8
			var atex: Texture2D = _db().get_res_icon(String(ch.get("res", "stamina")))
			if atex != null:
				draw_texture_rect(atex, Rect2(rect.position.x + 3.2, rect.position.y + (rect.size.y - ic_sz) * 0.5 + 0.5, ic_sz, ic_sz), false)
			if fnt != null:
				var num_col := Color("#FDA4AF") if neg else Color("#BAE6FD")
				draw_string(fnt, Vector2(rect.position.x + ic_sz + 5.2, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - ic_sz - 5.5, fsz, num_col)

		"res":
			_draw_rrect_filled(rect, rect.size.y * 0.45, ch["bg"] as Color)
			_draw_rrect_stroke(rect, rect.size.y * 0.45, ch["border"] as Color, 1.1)
			var ic_sz2 := rect.size.y - 3.8
			var ikey := String(ch.get("icon", "stamina"))
			var rtex: Texture2D = _db().get_icon(ikey) if bool(ch.get("raw_icon", false)) else _db().get_res_icon(ikey)
			if rtex != null:
				draw_texture_rect(rtex, Rect2(rect.position.x + 2.8, rect.position.y + (rect.size.y - ic_sz2) * 0.5, ic_sz2, ic_sz2), false)
			if fnt != null:
				draw_string(fnt, Vector2(rect.position.x + ic_sz2 + 4.8, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - ic_sz2 - 5.0, fsz, ch["fg"] as Color)

		"token_box":
			var any_card := bool(ch.get("any_card", false))
			_draw_rrect_filled(rect, 4.0, Color("#FFFBEB"))
			_draw_rrect_stroke(rect, 4.0, Color("#F59E0B", 0.85), 1.1)
			var bsz := rect.size.y - 5.2
			_draw_square_amber_token(Vector2(rect.position.x + 3.2, rect.position.y + (rect.size.y - bsz) * 0.5), bsz, any_card)
			if fnt != null:
				var x_off := bsz + (8.2 if any_card else 5.2)
				draw_string(fnt, Vector2(rect.position.x + x_off, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - x_off - 2.0, fsz, Color("#92400E"))

		"discount":
			_draw_rrect_filled(rect, rect.size.y * 0.45, Color("#D1FAE5"))
			_draw_rrect_stroke(rect, rect.size.y * 0.45, Color("#10B981", 0.85), 1.1)
			var msz := rect.size.y - 3.6
			var mtex: Texture2D = _db().get_res_icon("stamina")
			if mtex != null:
				draw_texture_rect(mtex, Rect2(rect.position.x + 2.6, rect.position.y + (rect.size.y - msz) * 0.5, msz, msz), false)
			if fnt != null:
				draw_string(fnt, Vector2(rect.position.x + msz + 4.4, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - msz - 4.5, fsz, Color("#065F46"))

		"tag":
			var t_key := String(ch.get("tag", ""))
			var tsz := rect.size.y - 1.0
			if t_key == "psy" or t_key == "trust":
				var c_fill := Color("#3B0764") if t_key == "psy" else Color("#0C4A6E")
				GameDBType.draw_octagon_badge(self, Rect2(rect.position.x - 0.6, rect.position.y + (rect.size.y - tsz) * 0.5 - 0.6, tsz + 1.2, tsz + 1.2), c_fill, Color("#FBBF24"), 1.2)
			var ttex: Texture2D = _db().get_tag_icon(t_key)
			if ttex != null:
				draw_texture_rect(ttex, Rect2(rect.position.x, rect.position.y + (rect.size.y - tsz) * 0.5, tsz, tsz), false)

		"sym":
			if txt == "➔":
				var arr_tex: Texture2D = _db().get_icon("action_arrow")
				if arr_tex != null:
					var asz := minf(13.0, rect.size.y - 3.0)
					draw_texture_rect(arr_tex, Rect2(rect.position.x + (rect.size.x - asz) * 0.5, rect.position.y + (rect.size.y - asz) * 0.5, asz, asz), false, Color("#1E293B"))
				else:
					var cy := rect.position.y + rect.size.y * 0.5
					draw_line(Vector2(rect.position.x + 1.5, cy), Vector2(rect.end.x - 2.0, cy), Color("#1E293B"), 1.7, true)
			elif _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.73), txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsz, Color("#475569"))

func _draw_square_amber_token(top_left: Vector2, box_sz: float, with_star: bool) -> void:
	var shadow_r := Rect2(top_left + Vector2(0.8, 1.4), Vector2(box_sz, box_sz))
	var main_r := Rect2(top_left, Vector2(box_sz, box_sz))
	_draw_rrect_filled(shadow_r, 2.2, Color("#1E293B"))
	_draw_rrect_filled(main_r, 2.2, Color("#F59E0B"))
	_draw_rrect_stroke(main_r, 2.2, Color("#78350F"), 1.1)
	_draw_rrect_stroke(Rect2(top_left + Vector2(1.8, 1.8), Vector2(box_sz - 3.6, box_sz - 3.6)), 1.2, Color("#FEF3C7", 0.85), 0.9)
	var c := top_left + Vector2(box_sz * 0.5, box_sz * 0.5)
	var d := box_sz * 0.20
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -d),
		c + Vector2(d, 0),
		c + Vector2(0, d),
		c + Vector2(-d, 0)
	]), Color("#FFFBEB"))
	if with_star and _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(top_left.x + box_sz + 0.5, top_left.y + 7.5), "*", HORIZONTAL_ALIGNMENT_LEFT, 8.0, 10, Color("#B45309"))

# ==================== 6. 牌底档案栏与侧置悬浮气泡 ====================

func _draw_footer_section(w: float, h: float) -> void:
	var fy := h - 24.0
	var vp_plaque_w := _measure_vp_plaque_width()
	var vp_x := (w - 26.0 - vp_plaque_w) if _selected else (w - 7.5 - vp_plaque_w)

	if _card_type == "role":
		var liv := GameDBType.get_role_livery(_card_id)
		var r_badge := String(liv.get("title", ""))
		if r_badge != "" and _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(10.0, fy + 15.0), r_badge, HORIZONTAL_ALIGNMENT_LEFT, 90.0, 10, liv["primary"] as Color)

	if _can_redeem and _has_token_slot and _db().font_bold != null:
		var rw := _db().font_bold.get_string_size(_redeem_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
		_redeem_btn_rect = Rect2((w - rw) * 0.5, fy + 2.0, rw, 18.0)
		_draw_rrect_filled(_redeem_btn_rect, 9.0, Color("#B45309"))
		_draw_rrect_stroke(_redeem_btn_rect, 9.0, Color("#FBBF24"), 1.0)
		draw_string(_db().font_bold, Vector2(_redeem_btn_rect.position.x + 7.0, fy + 15.0), _redeem_label, HORIZONTAL_ALIGNMENT_LEFT, rw - 10.0, 10, Color("#FFFFFF"))
	elif _action_label != "" and _playable and _db().font_bold != null:
		var aw := _db().font_bold.get_string_size(_action_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
		var arect := Rect2((w - aw) * 0.5, fy + 2.0, aw, 18.0)
		_draw_rrect_filled(arect, 9.0, Color("#286684"))
		draw_string(_db().font_bold, Vector2(arect.position.x + 7.0, arect.position.y + 13.0), _action_label, HORIZONTAL_ALIGNMENT_LEFT, aw - 10.0, 10, Color("#FFFFFF"))

	if vp_plaque_w > 0.0:
		_draw_tm_vp_plaque(Rect2(vp_x, fy + 0.5, vp_plaque_w, 20.5))


func _format_vp_plaque_formula(vp_d: Dictionary) -> String:
	var fix_v := int(vp_d.get("fixed", 0))
	var mult := maxi(1, int(vp_d.get("multiplier", 1)))
	if vp_d.has("perBond"):
		var per_b := maxi(1, int(vp_d["perBond"]))
		return ("+%d·%d/%d" % [fix_v, mult, per_b]) if fix_v != 0 else ("%d/%d" % [mult, per_b])
	if vp_d.has("perSelfToken"):
		var per_t := maxi(1, int(vp_d["perSelfToken"]))
		return ("+%d·%d/%d" % [fix_v, mult, per_t]) if fix_v != 0 else ("%d/%d" % [mult, per_t])
	if vp_d.has("perTag") and typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
		var pt_d: Dictionary = vp_d["perTag"]
		var per_n := maxi(1, int(pt_d.get("per", 1)))
		if per_n == 1:
			return ("+%d·%d/" % [fix_v, mult]) if fix_v != 0 else ("%d/" % mult)
		return ("+%d·%d/%d" % [fix_v, mult, per_n]) if fix_v != 0 else ("%d/%d" % [mult, per_n])
	return ""


func _measure_vp_plaque_width() -> float:
	if not _data.has("vp") or typeof(_data["vp"]) != TYPE_DICTIONARY:
		return 0.0
	var vp_d: Dictionary = _data["vp"]
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var formula := _format_vp_plaque_formula(vp_d)
	if formula != "":
		var tw := fnt.get_string_size(formula, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x if fnt != null else 24.0
		return tw + 25.0
	if int(vp_d.get("fixed", 0)) == 0:
		return 0.0
	if int(vp_d.get("fixed", 0)) >= 2:
		return 44.0
	return 39.0


func _draw_tm_vp_plaque(vp_rect: Rect2) -> void:
	# 对标《殖民火星》CardVictoryPoints：纯数字与纯图形因果力铭牌，零说明字，克制优雅鎏金层次
	var vp_d: Dictionary = _data["vp"]
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var is_finisher := is_vp_finisher()

	if is_finisher:
		_draw_rrect_filled(Rect2(vp_rect.position - Vector2(1.0, 1.0), vp_rect.size + Vector2(2.0, 2.0)), 10.2, Color("#FBBF24", 0.24))
		_draw_rrect_filled(vp_rect, 9.8, Color("#341B08"))
		_draw_rrect_stroke(vp_rect, 9.8, Color("#FBBF24"), 1.6)
	else:
		_draw_rrect_filled(vp_rect, 9.8, Color("#181C24"))
		_draw_rrect_stroke(vp_rect, 9.8, Color("#EAB308", 0.88), 1.1)

	var formula := _format_vp_plaque_formula(vp_d)
	if formula != "":
		if fnt != null:
			draw_string(fnt, Vector2(vp_rect.position.x + 6.0, vp_rect.position.y + 14.5), formula, HORIZONTAL_ALIGNMENT_LEFT, vp_rect.size.x - 21.5, 10, Color("#FEF08A"))
		if vp_d.has("perBond"):
			var b_ic := _db().get_res_icon("bond")
			if b_ic != null:
				draw_texture_rect(b_ic, Rect2(vp_rect.end.x - 18.0, vp_rect.position.y + 3.0, 14.5, 14.5), false)
		elif vp_d.has("perSelfToken"):
			_draw_square_amber_token(Vector2(vp_rect.end.x - 16.5, vp_rect.position.y + 4.2), 12.0, false)
		elif vp_d.has("perTag") and typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
			var t_key := String((vp_d["perTag"] as Dictionary).get("tag", ""))
			var ic_c := Vector2(vp_rect.end.x - 10.8, vp_rect.position.y + 10.2)
			draw_circle(ic_c, 7.6, Color("#F8FAFC", 0.95))
			draw_circle(ic_c, 6.8, PhysicalCard.high_contrast_tag_color(t_key))
			var tic := _db().get_tag_icon(t_key)
			if tic != null:
				draw_texture_rect(tic, Rect2(ic_c.x - 7.0, ic_c.y - 7.0, 14.0, 14.0), false)
		return

	var fix_val := int(vp_d.get("fixed", 0))
	var vp_str := ("+" + str(fix_val)) if fix_val > 0 else str(fix_val)
	var karma_tex: Texture2D = _db().get_res_icon("karma")
	if karma_tex == null:
		karma_tex = _db().get_icon("tree_emblem")
	if karma_tex != null:
		draw_texture_rect(karma_tex, Rect2(vp_rect.position.x + 3.5, vp_rect.position.y + 3.0, 14.5, 14.5), false)
	if fnt != null:
		var fsz := 12 if fix_val >= 2 else 11
		draw_string(fnt, Vector2(vp_rect.position.x + 18.5, vp_rect.position.y + 14.6), vp_str, HORIZONTAL_ALIGNMENT_CENTER, vp_rect.size.x - 20.5, fsz, Color("#FEF08A") if is_finisher else Color("#FDE047"))

func _compute_side_pod_x(w: float, pod_w: float) -> float:
	var right_x := w + 10.0
	if is_inside_tree():
		var vp_w := get_viewport_rect().size.x
		var approx_right_global := global_position.x + (right_x + pod_w) * maxf(1.0, scale.x)
		if approx_right_global > vp_w - 16.0:
			return -pod_w - 10.0
	return right_x

func _draw_side_reason_pod(w: float) -> void:
	var rw := minf(192.0, _db().font_bold.get_string_size(_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0)
	var px := _compute_side_pod_x(w, rw)
	var rrect := Rect2(px, 14.0, rw, 26.0)
	_draw_rrect_filled(Rect2(rrect.position + Vector2(1.5, 3.0), rrect.size), 7.0, Color(0, 0, 0, 0.25))
	_draw_rrect_filled(rrect, 7.0, Color("#24171D", 0.96))
	_draw_rrect_stroke(rrect, 7.0, Color("#E11D48"), 1.2)
	draw_string(_db().font_bold, Vector2(rrect.position.x + 10.0, rrect.position.y + 17.5), _reason, HORIZONTAL_ALIGNMENT_LEFT, rw - 16.0, 11, Color("#FECDD3"))

func _draw_side_quote_pod(w: float) -> void:
	if _quote_paragraph == null:
		return

	var qw := maxf(198.0, _quote_box_size.x)
	var qh := _quote_box_size.y
	var px := _compute_side_pod_x(w, qw)
	var qrect := Rect2(px, 42.0, qw, qh)
	_draw_rrect_filled(Rect2(qrect.position + Vector2(2.0, 4.0), qrect.size), 8.0, Color(0, 0, 0, 0.26))
	_draw_rrect_filled(qrect, 8.0, Color("#161A22", 0.96))
	_draw_rrect_stroke(qrect, 8.0, Color("#4E5D73"), 1.2)
	draw_rect(Rect2(qrect.position.x, qrect.position.y + 6.0, 3.0, qrect.size.y - 12.0), _get_accent_color())
	_quote_paragraph.draw(get_canvas_item(), Vector2(qrect.position.x + 10.0, qrect.position.y + 8.0), Color("#E6ECF4"))


func _draw_tag_hover_tooltip() -> void:
	if _hovered_tag_key == "" or _face_down or _db() == null or _tag_tip_overlay == null:
		return
	var tk := _hovered_tag_key
	var tname := _db().tag_label(tk)
	var thint := _db().tag_role_hint(tk)
	var tcol := GameDBType.tag_color(tk)

	var bw := 214.0
	var tp := TextParagraph.new()
	tp.width = bw - 22.0
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.add_string(thint, _db().font_sans, 11)
	var bh := 34.0 + tp.get_size().y + 10.0

	var bx := 6.0 if _pointer_uv.x < 0.35 else (size.x - bw)
	var by := -bh - 6.0
	if is_inside_tree():
		var gy := global_position.y + by * maxf(1.0, scale.y)
		if gy < 12.0:
			by = 40.0
	var r := Rect2(bx, by, bw, bh)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#12161F", 0.98)
	sb.border_color = tcol.lightened(0.15)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 10
	sb.anti_aliasing = true
	_tag_tip_overlay.draw_style_box(sb, r)

	var tic := _db().get_tag_icon(tk)
	if tic != null:
		_tag_tip_overlay.draw_texture_rect(tic, Rect2(r.position.x + 10.0, r.position.y + 7.0, 20.0, 20.0), false)
	_tag_tip_overlay.draw_string(_db().font_bold, Vector2(r.position.x + 35.0, r.position.y + 22.0), "%s标志" % tname, HORIZONTAL_ALIGNMENT_LEFT, bw - 44.0, 13, tcol.lightened(0.32))
	tp.draw(_tag_tip_overlay.get_canvas_item(), Vector2(r.position.x + 11.0, r.position.y + 32.0), Color("#F1F5F9"))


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
		"blue": return Color("#2B5482")
		"red": return GameDBType.COL_RED_CARD
		"role":
			var liv := GameDBType.get_role_livery(_card_id)
			return liv["primary"] as Color
		"talent": return GameDBType.COL_PSY
	return GameDBType.COL_SLATE_MID

func _get_outer_border_color() -> Color:
	if _highlighted_tag_key != "" and has_tag(_highlighted_tag_key):
		return GameDBType.tag_color(_highlighted_tag_key).lightened(0.15)
	if _selected:
		return Color("#D97706")
	if _hovered or _elevated:
		return _get_accent_color().lightened(0.18) if _playable else Color("#94A3B8")
	match _card_type:
		"green": return Color("#23785E")
		"blue": return Color("#2B5482")
		"red": return Color("#B83342")
		"role":
			var liv := GameDBType.get_role_livery(_card_id)
			return liv["primary"] as Color
		"talent": return Color("#7C52C9")
	return Color("#94A3B8")

func _draw_centered_num(center: Vector2, txt: String, fsz: int, fg: Color, outline: Color) -> void:
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	if fnt == null:
		return
	var tsz := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
	var baseline := Vector2(center.x - tsz.x * 0.5, center.y + fsz * 0.36)
	draw_string_outline(fnt, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 3, outline)
	draw_string(fnt, baseline, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, fg)

func _draw_rrect_filled(rect: Rect2, radius: float, col: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)

func _draw_rrect_stroke(rect: Rect2, radius: float, col: Color, width: float = 1.0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(maxi(1, int(round(width))))
	sb.set_corner_radius_all(int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))))
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
