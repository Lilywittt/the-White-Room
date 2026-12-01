class_name PhysicalCard
extends Control

## 《白屋 · 逃离圣心医院》实体厚棉浆卡牌组件 V2.0
## 支持即时绿牌、常驻蓝牌、事件红牌、角色立绘档案卡、潜能天赋卡、深石板紧凑常驻槽、病历卡背与翻转动画
## 严格执行「临床主题原画窗 + 上方结构化图标公式速览条 + 下方平实中文规则句」双层互译规范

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
	"EX-番外": "异闻",
	"DRAFT-旧稿": "秘档"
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
var _base_cost: int = 0
var _effective_cost: int = 0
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

var _hovered: bool = false
var _elevated: bool = false
var _hover_amount: float = 0.0
var _pointer_uv: Vector2 = Vector2(0.5, 0.5)
var _anim_time: float = 0.0
var _flip_tween: Tween

# 预排版缓存：包含每段效果的「上方图标公式行 + 下方文字段落」与紧凑态段落
var _rule_blocks: Array[Dictionary] = []
var _rules_total_h: float = 0.0
var _rules_blk_gap: float = 3.5
var _talent_formula_rows: Array = []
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
	if _rule_blocks.is_empty() and _compact_paragraph == null and not _data.is_empty():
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
			"psy", "truth":
				return "res://assets/art/card_psy.png"
			"bond", "trust":
				return "res://assets/art/card_bond.png"
			"outside", "freedom":
				return "res://assets/art/card_sky.png"
			"scheme":
				return "res://assets/art/card_crisis.png"
			"place", "item", "clue", "sanity":
				if _card_type == "red":
					return "res://assets/art/card_crisis.png"
				return "res://assets/art/card_ward.png"

	if _card_type == "red":
		return "res://assets/art/card_crisis.png"
	if _card_kind == "talent":
		return "res://assets/art/card_psy.png"
	return "res://assets/art/card_ward.png"

# ==================== 结构化图标公式芯片构建器 ====================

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
			"bg": Color("#ffe4e6"),
			"fg": Color("#9f1239"),
			"border": Color("#fda4af")
		}
	match key:
		"stamina":
			return {"bg": Color("#fef3c7"), "fg": Color("#92400e"), "border": Color("#fcd34d", 0.55)}
		"psy":
			return {"bg": Color("#ede9fe"), "fg": Color("#5b21b6"), "border": Color("#c4b5fd", 0.55)}
		"trust", "authority":
			return {"bg": Color("#e0f2fe"), "fg": Color("#075985"), "border": Color("#7dd3fc", 0.55)}
		"opp":
			return {"bg": Color("#e0e7ff"), "fg": Color("#3730a3"), "border": Color("#a5b4fc", 0.55)}
		"clue", "route":
			return {"bg": Color("#d1fae5"), "fg": Color("#065f46"), "border": Color("#6ee7b7", 0.55)}
		"hazard", "chaos":
			return {"bg": Color("#ffe4e6"), "fg": Color("#9f1239"), "border": Color("#fda4af", 0.55)}
		"sanity":
			return {"bg": Color("#ccfbf1"), "fg": Color("#115e59"), "border": Color("#5eead4", 0.55)}
		"bond":
			return {"bg": Color("#fce7f3"), "fg": Color("#9d174d"), "border": Color("#f9a8d4", 0.55)}
		"tree_emblem", "expValue":
			return {"bg": Color("#e2e8f0"), "fg": Color("#0f172a"), "border": Color("#94a3b8", 0.65)}
		_:
			return {"bg": Color("#e2e8f0"), "fg": Color("#1e293b"), "border": Color("#cbd5e1", 0.55)}

func _extract_effect_chips(eff: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if eff.is_empty():
		return chips

	if eff.has("sanitySpend") and int(eff["sanitySpend"]) > 0:
		chips.append(_make_res_chip("sanity", "-" + str(int(eff["sanitySpend"])), true))
	if eff.has("bondLose") and int(eff["bondLose"]) > 0:
		chips.append(_make_res_chip("bond", "-" + str(int(eff["bondLose"])), true))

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
	if eff.has("peekTopBuyCount") and int(eff["peekTopBuyCount"]) > 0:
		chips.append(_make_res_chip("card", str(int(eff["peekTopBuyCount"]))))
	if eff.has("salvageFromDiscard") and int(eff["salvageFromDiscard"]) > 0:
		chips.append(_make_res_chip("discard", "+" + str(int(eff["salvageFromDiscard"]))))
	if eff.has("freeRelationCategory"):
		chips.append(_make_res_chip("seat", "+1"))
	if eff.has("extraAutonomyLimit") and int(eff["extraAutonomyLimit"]) > 0:
		chips.append(_make_res_chip("cursor", "+" + str(int(eff["extraAutonomyLimit"]))))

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

func _extract_vp_chips(vp_dict: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if vp_dict.is_empty():
		return chips
	if vp_dict.has("perSelfToken"):
		var per_tok := int(vp_dict["perSelfToken"])
		var mul := int(vp_dict.get("multiplier", 1))
		chips.append(_make_token_chip("×" + str(per_tok), false))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_res_chip("tree_emblem", "+" + str(mul), false, true))
	elif vp_dict.has("perBond"):
		var per_b := int(vp_dict["perBond"])
		var mul2 := int(vp_dict.get("multiplier", 1))
		chips.append(_make_res_chip("bond", str(per_b)))
		chips.append(_make_sym_chip(":"))
		chips.append(_make_res_chip("tree_emblem", "+" + str(mul2), false, true))
	return chips

func _measure_chip_width(chip: Dictionary, chip_h: float) -> float:
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var fsz := 11 if chip_h >= 20.5 else (10 if chip_h >= 17.5 else 9)
	var kind := String(chip["kind"])
	var txt := String(chip.get("text", ""))
	var tw := 0.0
	if fnt != null and txt != "":
		tw = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x

	match kind:
		"attr":
			return maxf(33.0, chip_h - 3.0 + tw + 9.5)
		"res":
			return maxf(30.0, chip_h - 4.0 + tw + 8.5)
		"token_box":
			var star_extra := 5.0 if bool(chip.get("any_card", false)) else 0.0
			return maxf(31.0, chip_h - 4.0 + tw + 9.5 + star_extra)
		"discount":
			return maxf(33.0, chip_h - 3.0 + tw + 8.5)
		"tag":
			return chip_h - 1.0
		"sym":
			return 12.5 if txt == "➔" else 7.5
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
	# 使用零宽词连接符绑定中文句读标点，防止逗号与句号掉在下一行行首
	var wj := String.chr(0x2060)
	var out := txt
	for p in ["，", "。", "、", "：", "）", "」"]:
		out = out.replace(p, wj + p)
	return out

func _rebuild_text_layout() -> void:
	_rule_blocks.clear()
	_rules_total_h = 0.0
	_rules_blk_gap = 3.5
	_talent_formula_rows.clear()
	_compact_paragraph = null
	_quote_paragraph = null
	_quote_box_size = Vector2.ZERO
	_blue_btn_rect = Rect2()
	_redeem_btn_rect = Rect2()

	var db := _db()
	if _data.is_empty() or db == null:
		return

	if _compact_mode:
		var ui_txt_c: Dictionary = _data.get("uiText", {})
		var brief_line := _clean_text(String(ui_txt_c.get("blueActionText", "")))
		if brief_line != "":
			brief_line = "→ " + brief_line
		else:
			brief_line = _clean_text(String(ui_txt_c.get("passiveText", "")).replace("被动：", ""))
		if brief_line != "" and db.font_sans != null:
			var ctp := TextParagraph.new()
			ctp.width = maxf(60.0, size.x - 22.0)
			ctp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
			ctp.max_lines_visible = 2
			ctp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ctp.add_string(_bind_cjk_punctuation(brief_line), db.font_sans, 9)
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
			var vp_chips := _extract_vp_chips(_data.get("vp", {}))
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
		_talent_formula_rows = _pack_chips_into_rows(t_chips, maxf(84.0, size.x - 32.0), 21.0)
		if t_eff != "":
			raw_entries.append({"kind": "immediate", "text": t_eff, "chips": []})

	var box_top := _compute_rules_top_y()
	var bottom_y := 241.0
	if _card_kind == "talent" and not _talent_formula_rows.is_empty():
		box_top += float(_talent_formula_rows.size()) * 24.0 + 8.0
	var avail_h := maxf(36.0, bottom_y - box_top - 6.0)
	var inner_w := maxf(80.0, size.x - 28.0)

	# 自适应密度档位：单段卡牌优先采用 21px 大芯片，三段蓝牌采用 15px 精致芯片，确保全卡池双层互译零溢出
	var single_card_chip_h := 21.0 if (raw_entries.size() == 1 and _card_kind == "card") else 19.0
	var profiles := [
		{"fsz": 11, "chip_h": single_card_chip_h, "show_chips": true, "pad": 5.0, "gap": 4.0},
		{"fsz": 10, "chip_h": 17.5, "show_chips": true, "pad": 4.0, "gap": 3.0},
		{"fsz": 9, "chip_h": 15.0, "show_chips": true, "pad": 2.5, "gap": 2.0},
		{"fsz": 9, "chip_h": 0.0, "show_chips": false, "pad": 2.5, "gap": 2.0}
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
				chips_h = float(chip_rows.size()) * (ch_h + 1.8) + 1.5

			var tp := TextParagraph.new()
			tp.width = inner_w - 8.0
			tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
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
		if total_h <= avail_h or (fsz == 9 and not want_chips):
			break

	var quote_raw := _clean_text(String(_data.get("memoryQuote", _data.get("quote", ""))))
	if quote_raw != "" and db.font_sans != null:
		var qtp := TextParagraph.new()
		qtp.width = 186.0
		qtp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_GRAPHEME_BOUND
		qtp.max_lines_visible = 4
		qtp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		qtp.add_string(_bind_cjk_punctuation("「" + quote_raw + "」"), db.font_sans, 10)
		_quote_paragraph = qtp
		_quote_box_size = Vector2(202.0, qtp.get_size().y + 14.0)

func _get_req_text() -> String:
	if _card_kind != "card":
		return ""
	var ui_txt: Dictionary = _data.get("uiText", {})
	return _clean_text(String(ui_txt.get("reqText", "")))

func _compute_rules_top_y() -> float:
	if _card_kind == "role":
		return 126.0
	if _card_kind == "talent":
		return 108.0
	return 126.0 if _get_req_text() != "" else 106.0

# ==================== 多层次精细渲染总控 ====================

func _draw() -> void:
	if _db() == null:
		return
	if not _data.is_empty():
		if _compact_mode and _compact_paragraph == null:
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

# ==================== 1. 绝密病历卡背 ====================

func _draw_card_back() -> void:
	var w := size.x
	var h := size.y
	var r := 8.0 if _compact_mode else 10.0

	_draw_shadow_layers(w, h, r)

	_draw_rrect_filled(Rect2(0, 2, w, h), r, Color("#060c10"))
	_draw_rrect_filled(Rect2(0, 0, w, h), r, Color("#0f1c26"))
	_draw_rrect_filled(Rect2(4, 4, w - 8, h - 8), maxf(4.0, r - 2.0), Color("#142533"))
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, Color("#3b566b"), 1.4)
	_draw_rrect_stroke(Rect2(6.0, 6.0, w - 12.0, h - 12.0), maxf(3.0, r - 3.0), Color("#2c4659"), 1.0)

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

	var center := Vector2(w * 0.5, h * 0.5)
	var outer_r := minf(w, h) * 0.28
	draw_circle(center, outer_r + 5.0, Color("#0a141c", 0.72))
	draw_arc(center, outer_r + 4.0, 0.0, TAU, 48, Color("#3a5970", 0.78), 1.2, true)
	draw_arc(center, outer_r, 0.0, TAU, 48, Color("#46d6c9", 0.44), 1.5, true)
	draw_circle(center, outer_r - 3.0, Color("#10202b"))

	var emblem_tex: Texture2D = _db().get_icon("tree_emblem")
	if emblem_tex != null:
		var esz := outer_r * 1.45
		draw_texture_rect(emblem_tex, Rect2(center - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false)

# ==================== 2. 深石板监护仪紧凑常驻蓝牌槽 (152 × 92) ====================

func _draw_compact_card() -> void:
	_blue_btn_rect = Rect2()
	_redeem_btn_rect = Rect2()
	var w := size.x
	var h := size.y
	var r := 8.0
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.2)

	_draw_shadow_layers(w, h, r)

	if _selected or (_blue_ready and not _blue_used):
		var glow_alpha := 0.34 if _selected else (0.14 + 0.16 * pulse)
		_draw_rrect_filled(Rect2(-2.5, -2.5, w + 5.0, h + 5.0), r + 2.0, Color("#22b8cf", glow_alpha))

	_draw_rrect_filled(Rect2(0, 2.0, w, h), r, Color("#071017"))
	_draw_rrect_filled(Rect2(0, 0, w, h), r, Color("#10202b"))

	var hdr_col := Color("#173245") if not _hovered else Color("#1c3c52")
	_draw_rrect_filled(Rect2(1, 1, w - 2, 23), r - 1.0, hdr_col)
	draw_rect(Rect2(1, 13, w - 2, 11), hdr_col)
	draw_line(Vector2(7, 1.2), Vector2(w - 7, 1.2), Color("#7dd3fc", 0.32), 1.1)

	var tags: Array = _data.get("tags", [])
	var show_tags := mini(tags.size(), 2)
	for ti in range(show_tags):
		var t_key := String(tags[show_tags - 1 - ti])
		var tag_tex: Texture2D = _db().get_tag_icon(t_key)
		if tag_tex != null:
			draw_texture_rect(tag_tex, Rect2(w - 21.0 - float(ti) * 17.5, 3.8, 16.5, 16.5), false)

	var card_title := _clean_text(String(_data.get("name", "未命名")))
	if _db().font_bold != null:
		var max_tw := w - 14.0 - float(show_tags) * 18.0
		draw_string(
			_db().font_bold,
			Vector2(8, 17.0),
			card_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(48.0, max_tw),
			12,
			Color("#f8fafc")
		)

	# 中部暗青监测屏：支持双行完整清晰折行显示
	var strip_rect := Rect2(6, 26, w - 12, 34)
	_draw_rrect_filled(strip_rect, 5.0, Color("#0b1720"))
	_draw_rrect_stroke(strip_rect, 5.0, Color("#244256"), 1.0)
	_draw_blue_waveform(strip_rect, 0.30, 0.28)

	if _compact_paragraph != null:
		var py := strip_rect.position.y + maxf(3.0, (strip_rect.size.y - _compact_paragraph.get_size().y) * 0.5)
		_compact_paragraph.draw(get_canvas_item(), Vector2(strip_rect.position.x + 5.0, py), Color("#e2f8f5", 0.96))

	# 底栏左侧：立体方形琥珀标记块计数与「兑现」按钮
	var left_cursor := 6.0
	if _has_token_slot:
		var tok_w := 42.0 if _can_redeem else 62.0
		var tok_rect := Rect2(left_cursor, 64.0, tok_w, 22.0)
		_draw_rrect_filled(tok_rect, 5.0, Color("#172b3a"))
		_draw_rrect_stroke(tok_rect, 5.0, Color("#476880"), 1.0)
		_draw_square_amber_token(Vector2(left_cursor + 5.0, 68.5), 13.0, false)

		var tok_name := _clean_text(String(_data.get("tokenName", "")))
		var tok_txt := ("×" + str(_tokens)) if _can_redeem or tok_name == "" else (tok_name + " " + str(_tokens))
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(left_cursor + 21.0, 79.0), tok_txt, HORIZONTAL_ALIGNMENT_LEFT, tok_w - 23.0, 10, Color("#fde68a"))
		left_cursor += tok_w + 4.0

		if _can_redeem:
			_redeem_btn_rect = Rect2(left_cursor, 64.0, 38.0, 22.0)
			_draw_rrect_filled(_redeem_btn_rect, 5.0, Color("#b45309"))
			_draw_rrect_stroke(_redeem_btn_rect, 5.0, Color("#fbbf24"), 1.1)
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_redeem_btn_rect.position.x + 3.0, 79.0), _redeem_label, HORIZONTAL_ALIGNMENT_CENTER, 32.0, 10, Color("#ffffff"))

	var has_blue_act := _data.has("blueAction") and typeof(_data["blueAction"]) == TYPE_DICTIONARY and not (_data["blueAction"] as Dictionary).is_empty()
	if has_blue_act:
		_blue_btn_rect = Rect2(w - 62.0, 64.0, 56.0, 22.0)
		if _blue_used:
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#1b2b38"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#334a5c"), 1.0)
			draw_circle(Vector2(_blue_btn_rect.position.x + 8.0, _blue_btn_rect.position.y + 11.0), 3.0, Color("#64748b"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 14.0, 78.5), "今日已用", HORIZONTAL_ALIGNMENT_LEFT, 40.0, 9, Color("#94a3b8"))
		elif _blue_ready:
			_draw_rrect_filled(Rect2(_blue_btn_rect.position - Vector2(1.5, 1.5), _blue_btn_rect.size + Vector2(3.0, 3.0)), 6.0, Color("#22b8cf", 0.22 + 0.20 * pulse))
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#118480"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#5eead4"), 1.2)
			draw_circle(Vector2(_blue_btn_rect.position.x + 9.0, _blue_btn_rect.position.y + 11.0), 3.5, Color("#a7f3d0"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 16.0, 79.0), "可发动", HORIZONTAL_ALIGNMENT_LEFT, 38.0, 10, Color("#ffffff"))
		else:
			_draw_rrect_filled(_blue_btn_rect, 5.0, Color("#182d3d"))
			_draw_rrect_stroke(_blue_btn_rect, 5.0, Color("#35556c"), 1.0)
			draw_circle(Vector2(_blue_btn_rect.position.x + 9.0, _blue_btn_rect.position.y + 11.0), 3.2, Color("#38bdf8"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(_blue_btn_rect.position.x + 17.0, 79.0), "常驻", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 10, Color("#bae6fd"))
	else:
		var calm := 0.5 + 0.5 * sin(_anim_time * 2.2)
		var dot_pos := Vector2(w - 38.0, 75.0)
		draw_circle(dot_pos, 5.0, Color("#46d6c9", 0.14 + 0.14 * calm))
		draw_circle(dot_pos, 2.8, Color("#2dd4bf"))
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(w - 31.0, 79.0), "常驻", HORIZONTAL_ALIGNMENT_LEFT, 26.0, 10, Color("#7dd3fc"))

	var border_col := Color("#2dd4bf") if (_selected or (_blue_ready and not _blue_used) or _hovered) else Color("#2f4e65")
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, border_col, 1.6 if (_selected or _blue_ready) else 1.1)

# ==================== 3. 标准实体厚棉浆卡牌 (188 × 268) ====================

func _draw_full_card() -> void:
	var w := size.x
	var h := size.y
	var r := 10.0

	_draw_shadow_layers(w, h, r)

	if _selected:
		var sel_pulse := 0.30 + 0.10 * sin(_anim_time * 3.8)
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color("#22b8cf", sel_pulse))
	elif _playable and (_hovered or _elevated):
		_draw_rrect_filled(Rect2(-2.0, -2.0, w + 4.0, h + 4.0), r + 2.0, Color("#138784", 0.24))

	_draw_rrect_filled(Rect2(0, 2.5, w, h), r, Color("#b0c1cf"))
	var paper_col := Color("#f7fafc") if _playable else Color("#ecf1f6")
	_draw_rrect_filled(Rect2(0, 0, w, h), r, paper_col)

	_draw_header_band(w)
	draw_line(Vector2(9.0, 1.2), Vector2(w - 9.0, 1.2), Color(1.0, 1.0, 1.0, 0.90), 1.2)
	_draw_header_contents(w)

	if _card_kind == "role":
		_draw_role_upper_section(Rect2(8.0, 38.0, w - 16.0, 84.0), paper_col)
	elif _card_kind == "talent":
		_draw_talent_art_window(Rect2(8.0, 38.0, w - 16.0, 66.0), paper_col)
	else:
		_draw_clinical_art_window(Rect2(8.0, 38.0, w - 16.0, 64.0), paper_col)

	_draw_rules_section(w)
	_draw_footer_section(w, h)

	var outer_border := _get_outer_border_color()
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, outer_border, 2.0 if _selected else 1.25)

	if _selected:
		var chk_c := Vector2(w - 14.0, h - 14.0)
		draw_circle(chk_c, 9.0, Color("#118480"))
		draw_arc(chk_c, 9.0, 0.0, TAU, 24, Color("#ffffff"), 1.4, true)
		draw_polyline(PackedVector2Array([
			chk_c + Vector2(-4.0, 0.2),
			chk_c + Vector2(-1.2, 3.2),
			chk_c + Vector2(4.4, -3.2)
		]), Color("#ffffff"), 2.0, true)

	if not _playable and _hovered and _reason != "" and _db().font_bold != null:
		var rw := minf(w - 10.0, _db().font_bold.get_string_size(_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0)
		var rrect := Rect2((w - rw) * 0.5, -24.0, rw, 20.0)
		_draw_rrect_filled(rrect, 6.0, Color("#1e1b24", 0.95))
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
			band_bg = Color("#e1ecf6")
			top_bar = Color("#163244")
		"red":
			band_bg = Color("#fbeaed")
			top_bar = Color("#be344b")
		"role":
			band_bg = Color("#10202b")
			top_bar = Color("#22b8cf")
		"talent":
			band_bg = Color("#1d1a36")
			top_bar = Color("#8b5cf6")

	_draw_rrect_filled(Rect2(1.0, 1.0, w - 2.0, 34.0), 9.0, band_bg)
	draw_rect(Rect2(1.0, 20.0, w - 2.0, 15.0), band_bg)
	_draw_rrect_filled(Rect2(2.0, 1.0, w - 4.0, 3.8), 3.0, top_bar)
	draw_line(Vector2(4.0, 35.5), Vector2(w - 4.0, 35.5), Color("#c5d3df") if _card_kind == "card" else Color("#2d4659"), 1.0)

func _draw_header_contents(w: float) -> void:
	var title_x := 10.0
	var title_col := Color("#f8fafc") if (_card_kind == "role" or _card_kind == "talent") else Color("#111c24")

	if _card_kind == "card":
		var discounted := _effective_cost < _base_cost
		if discounted:
			var muted_tex: Texture2D = _db().get_icon("plate_stamina_muted")
			var mint_tex: Texture2D = _db().get_icon("plate_stamina_mint")
			if muted_tex != null:
				draw_texture_rect(muted_tex, Rect2(5.0, 10.0, 19.0, 19.0), false)
			_draw_centered_num(Vector2(14.5, 19.5), str(_base_cost), 10, Color("#475569"), Color(1, 1, 1, 0.7))
			draw_line(Vector2(7.0, 24.5), Vector2(22.0, 14.0), Color("#be344b"), 1.7, true)

			if mint_tex != null:
				draw_texture_rect(mint_tex, Rect2(22.5, 5.0, 27.0, 27.0), false)
			_draw_centered_num(Vector2(36.0, 18.5), str(_effective_cost), 14, Color("#064e3b"), Color("#ecfdf5"))
			title_x = 53.0
		else:
			var gold_tex: Texture2D = _db().get_icon("plate_stamina_gold")
			if gold_tex != null:
				draw_texture_rect(gold_tex, Rect2(6.0, 4.5, 28.5, 28.5), false)
			_draw_centered_num(Vector2(20.2, 18.8), str(_effective_cost), 14, Color("#15202a"), Color("#fef9c3"))
			title_x = 38.5
	elif _card_kind == "talent":
		var mem_tex: Texture2D = _db().get_res_icon("psy")
		if mem_tex != null:
			draw_texture_rect(mem_tex, Rect2(8.0, 9.0, 18.5, 18.5), false)
		title_x = 30.5
	elif _card_kind == "role":
		var rcode := String(_data.get("code", _card_id))
		if rcode != "" and _db().font_num != null:
			var cpill := Rect2(7.0, 10.0, 26.0, 16.0)
			_draw_rrect_filled(cpill, 4.0, Color("#1b3547"))
			_draw_rrect_stroke(cpill, 4.0, Color("#38bdf8", 0.55), 1.0)
			draw_string(_db().font_num, Vector2(8.0, 21.8), rcode, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 9, Color("#7dd3fc"))
			title_x = 37.0

	var tags: Array = _data.get("tags", [])
	var tag_count := mini(tags.size(), 3)
	var tag_sz := 19.5
	var tag_step := 17.5 if tag_count >= 3 else 20.5
	var right_limit := w - 6.0
	for i in range(tag_count):
		var t_key := String(tags[tag_count - 1 - i])
		var t_tex: Texture2D = _db().get_tag_icon(t_key)
		var tx := right_limit - tag_sz - float(i) * tag_step
		if t_tex != null:
			draw_texture_rect(t_tex, Rect2(tx, 9.0, tag_sz, tag_sz), false)

	var tags_left_x := right_limit - float(tag_count) * tag_step - 3.0 if tag_count > 0 else w - 8.0
	var avail_title_w := maxf(36.0, tags_left_x - title_x)

	var card_title := _clean_text(String(_data.get("name", "")))
	if _db().font_bold != null and card_title != "":
		var t_fsz := 13
		if card_title.length() >= 8:
			t_fsz = 10
		elif card_title.length() >= 6 or (card_title.length() >= 5 and avail_title_w < 76.0):
			t_fsz = 11
		draw_string(
			_db().font_bold,
			Vector2(title_x, 23.5),
			card_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			avail_title_w,
			t_fsz,
			title_col
		)

# ==================== 4. 真实原画融合插画窗与角色立绘舱 ====================

func _draw_clinical_art_window(rect: Rect2, paper_col: Color) -> void:
	var tags: Array = _data.get("tags", [])
	var art_tag := _pick_art_tag(tags)
	var center := rect.position + rect.size * 0.5
	var art_tex := _load_art_texture_safe(_resolve_art_path())
	var r := 6.0

	match _card_type:
		"green":
			_draw_rrect_filled(rect, r, Color("#e6f5ef"))
			if art_tex != null:
				_draw_cover_texture(art_tex, rect, 0.40, Color(0.95, 1.0, 0.98, 0.90))
				_draw_rrect_filled(rect, r, Color("#0d6e57", 0.16))
				draw_rect(Rect2(rect.position.x, rect.end.y - 22.0, rect.size.x, 22.0), Color("#0b2922", 0.28))
			else:
				_draw_clinical_grid(rect, Color("#1d8a6c", 0.11), 12.0, 11.0)
				draw_arc(center, 22.0, 0.0, TAU, 40, Color("#1d8a6c", 0.18), 1.1, true)

			_draw_green_ecg_waveform(rect, art_tex != null)
			if art_tex == null:
				draw_circle(center, 19.5, Color(0.97, 1.0, 0.99, 0.85))
				_draw_center_emblem(center, art_tag, 34.0)
			else:
				_draw_corner_emblem(Vector2(rect.end.x - 14.5, rect.end.y - 14.0), art_tag, Color("#0d2c25", 0.86), Color("#6ee7b7", 0.85))

			_mask_rect_rounded_corners(rect, r, paper_col)
			_draw_rrect_stroke(rect, r, Color("#8fc5b3"), 1.2)

		"blue":
			_draw_rrect_filled(rect, r, Color("#0f202b"))
			if art_tex != null:
				_draw_cover_texture(art_tex, rect, 0.40, Color(0.76, 0.93, 1.0, 0.84))
				_draw_rrect_filled(rect, r, Color("#091824", 0.46))
			else:
				draw_line(Vector2(rect.position.x + 4.0, rect.position.y + 12.0), Vector2(rect.end.x - 4.0, rect.position.y + 12.0), Color("#46d6c9", 0.14), 1.0)
				draw_line(Vector2(rect.position.x + 4.0, rect.end.y - 12.0), Vector2(rect.end.x - 4.0, rect.end.y - 12.0), Color("#46d6c9", 0.14), 1.0)

			var scan_x := rect.position.x + 8.0 + fmod(_anim_time * 36.0, rect.size.x - 16.0)
			draw_line(Vector2(scan_x, rect.position.y + 2.0), Vector2(scan_x, rect.end.y - 2.0), Color("#46d6c9", 0.18), 5.0)
			_draw_blue_waveform(rect, 0.88 if art_tex == null else 0.68, 0.92)

			if art_tex == null:
				draw_circle(center, 20.5, Color("#0d1a24", 0.88))
				draw_arc(center, 21.5, 0.0, TAU, 40, Color("#46d6c9", 0.48), 1.3, true)
				_draw_center_emblem(center, art_tag, 34.0)
			else:
				_draw_corner_emblem(Vector2(rect.end.x - 14.5, rect.end.y - 14.0), art_tag, Color("#0b1924", 0.90), Color("#46d6c9", 0.88))

			_mask_rect_rounded_corners(rect, r, paper_col)
			_draw_rrect_stroke(rect, r, Color("#2b526a"), 1.25)

		_:
			_draw_rrect_filled(rect, r, Color("#fdedf0"))
			if art_tex != null:
				_draw_cover_texture(art_tex, rect, 0.42, Color(1.0, 0.90, 0.92, 0.88))
				_draw_rrect_filled(rect, r, Color("#5c1120", 0.26))

			for i in range(3):
				var phase := fmod(_anim_time * 0.46 + float(i) * 0.3333, 1.0)
				var rad := lerpf(12.0, 50.0, phase)
				var alpha := (1.0 - phase) * (0.44 if art_tex != null else 0.36)
				if rad < rect.size.x * 0.48:
					var ring_col := Color("#fecdd3", alpha) if art_tex != null else Color("#c13a50", alpha)
					draw_arc(center, rad, 0.0, TAU, 44, ring_col, 1.5, true)

			var tick_col := Color("#fecdd3", 0.48) if art_tex != null else Color("#c13a50", 0.36)
			draw_line(Vector2(rect.position.x + 10.0, center.y), Vector2(rect.position.x + 24.0, center.y), tick_col, 1.3)
			draw_line(Vector2(rect.end.x - 24.0, center.y), Vector2(rect.end.x - 10.0, center.y), tick_col, 1.3)

			if art_tex == null:
				draw_circle(center, 19.5, Color(1.0, 0.97, 0.98, 0.86))
				_draw_center_emblem(center, art_tag, 34.0)
			else:
				_draw_corner_emblem(Vector2(rect.end.x - 14.5, rect.end.y - 14.0), art_tag, Color("#3b0d17", 0.88), Color("#fda4af", 0.88))

			_mask_rect_rounded_corners(rect, r, paper_col)
			_draw_rrect_stroke(rect, r, Color("#dfa1ae"), 1.2)

	if _has_token_slot:
		var t_name := _clean_text(String(_data.get("tokenName", "")))
		var t_str := (t_name + " " + str(_tokens)).strip_edges()
		var pill_w := 58.0 if t_name != "" else 38.0
		var pill := Rect2(rect.position.x + 4.0, rect.position.y + 4.0, pill_w, 18.0)
		_draw_rrect_filled(pill, 5.0, Color("#0d1a24", 0.88))
		_draw_rrect_stroke(pill, 5.0, Color("#fbbf24", 0.78), 1.0)
		_draw_square_amber_token(Vector2(pill.position.x + 4.0, pill.position.y + 3.5), 11.0, false)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(pill.position.x + 18.0, pill.position.y + 13.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, pill_w - 20.0, 9, Color("#fef3c7"))

func _draw_role_upper_section(rect: Rect2, paper_col: Color) -> void:
	# 左侧圆角角色立绘头像窗 (66 × 84) + 右侧深石板体征与双列起始加成舱 (101 × 84)
	var port_rect := Rect2(rect.position.x, rect.position.y, 66.0, rect.size.y)
	var vital_rect := Rect2(rect.position.x + 71.0, rect.position.y, rect.size.x - 71.0, rect.size.y)
	var r := 6.0

	_draw_rrect_filled(port_rect, r, Color("#0f202b"))
	var role_tex := _load_art_texture_safe(_resolve_art_path())
	var tags: Array = _data.get("tags", [])
	var primary_tag := _pick_art_tag(tags)

	if role_tex != null:
		_draw_cover_texture(role_tex, port_rect, 0.18, Color(0.98, 1.0, 1.0, 0.96))
		draw_rect(Rect2(port_rect.position.x, port_rect.end.y - 20.0, port_rect.size.x, 20.0), Color("#09151e", 0.42))
		_draw_corner_emblem(Vector2(port_rect.end.x - 11.5, port_rect.end.y - 11.5), primary_tag, Color("#0b1924", 0.90), Color("#38bdf8", 0.85), 17.0)
	else:
		_draw_clinical_grid(port_rect, Color("#38bdf8", 0.08), 11.0, 12.0)
		var pcenter := port_rect.position + port_rect.size * 0.5
		draw_arc(pcenter, 22.0, 0.0, TAU, 36, Color("#38bdf8", 0.32), 1.2, true)
		draw_circle(pcenter, 18.0, Color("#142a3a"))
		_draw_center_emblem(pcenter, primary_tag, 30.0)
		_draw_blue_waveform(Rect2(port_rect.position.x + 3.0, port_rect.end.y - 18.0, port_rect.size.x - 6.0, 14.0), 0.30, 0.55)

	_mask_rect_rounded_corners(port_rect, r, paper_col)
	_draw_rrect_stroke(port_rect, r, Color("#2f556e"), 1.25)

	var sta := int(_data.get("startingStamina", 0))
	var san := int(_data.get("startingSanity", 0))
	var sta_box := Rect2(vital_rect.position.x, vital_rect.position.y, vital_rect.size.x, 22.5)
	var san_box := Rect2(vital_rect.position.x, vital_rect.position.y + 25.0, vital_rect.size.x, 22.5)

	_draw_rrect_filled(sta_box, 5.0, Color("#122431"))
	_draw_rrect_stroke(sta_box, 5.0, Color("#d97706", 0.62), 1.0)
	var sta_tex: Texture2D = _db().get_res_icon("stamina")
	if sta_tex != null:
		draw_texture_rect(sta_tex, Rect2(sta_box.position.x + 5.0, sta_box.position.y + 3.2, 16.0, 16.0), false)
	if _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(sta_box.position.x + 24.0, sta_box.position.y + 15.2), "体力", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 10, Color("#e2e8f0"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(sta_box.position.x + 52.0, sta_box.position.y + 16.5), str(sta), HORIZONTAL_ALIGNMENT_RIGHT, sta_box.size.x - 58.0, 14, Color("#fbbf24"))

	_draw_rrect_filled(san_box, 5.0, Color("#122431"))
	_draw_rrect_stroke(san_box, 5.0, Color("#14b8a6", 0.62), 1.0)
	var san_tex: Texture2D = _db().get_res_icon("sanity")
	if san_tex != null:
		draw_texture_rect(san_tex, Rect2(san_box.position.x + 5.0, san_box.position.y + 3.2, 16.0, 16.0), false)
	if _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(san_box.position.x + 24.0, san_box.position.y + 15.2), "理智", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 10, Color("#e2e8f0"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(san_box.position.x + 52.0, san_box.position.y + 16.5), str(san), HORIZONTAL_ALIGNMENT_RIGHT, san_box.size.x - 58.0, 14, Color("#5eead4"))

	# 双列紧凑起始属性与库存原生中文胶囊（最多稳排 4 枚，零截断）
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
		var by := vital_rect.position.y + 51.5 + float(row_idx) * 16.5
		var brect := Rect2(bx, by, cw, 15.0)
		if bool(bc["is_attr"]):
			_draw_rrect_filled(brect, 3.5, Color("#132430"))
			_draw_rrect_stroke(brect, 3.5, Color("#f43f5e" if bool(bc["neg"]) else "#38bdf8", 0.72), 1.0)
		else:
			_draw_rrect_filled(brect, 3.5, Color("#e0f2fe"))
			_draw_rrect_stroke(brect, 3.5, Color("#38bdf8", 0.55), 1.0)
		var btex: Texture2D = _db().get_res_icon(String(bc["icon"]))
		if btex != null:
			draw_texture_rect(btex, Rect2(bx + 2.5, by + 2.0, 11.0, 11.0), false)
		if _db().font_bold != null:
			var fg_c := Color("#fda4af") if bool(bc["neg"]) else (Color("#e0f2fe") if bool(bc["is_attr"]) else Color("#0c4a6e"))
			draw_string(_db().font_bold, Vector2(bx + 14.5, by + 11.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, cw - 15.5, 9, fg_c)

func _draw_talent_art_window(rect: Rect2, paper_col: Color) -> void:
	var r := 6.0
	_draw_rrect_filled(rect, r, Color("#1b1734"))
	var art_tex := _load_art_texture_safe(_resolve_art_path())
	var center := rect.position + rect.size * 0.5
	var tags: Array = _data.get("tags", [])
	var primary_tag := _pick_art_tag(tags)

	if art_tex != null:
		_draw_cover_texture(art_tex, rect, 0.36, Color(0.88, 0.85, 1.0, 0.86))
		_draw_rrect_filled(rect, r, Color("#24144a", 0.38))
	else:
		_draw_clinical_grid(rect, Color("#a78bfa", 0.10), 14.0, 11.0)

	for i in range(2):
		var r_wave := 22.0 + float(i) * 11.0 + sin(_anim_time * 2.2 + float(i)) * 2.0
		draw_arc(center, r_wave, -0.75, 0.75, 20, Color("#c4b5fd", 0.40), 1.4, true)
		draw_arc(center, r_wave, PI - 0.75, PI + 0.75, 20, Color("#c4b5fd", 0.40), 1.4, true)

	if art_tex == null:
		draw_circle(center, 19.5, Color("#141129", 0.88))
		draw_arc(center, 20.5, 0.0, TAU, 36, Color("#a78bfa", 0.55), 1.2, true)
		_draw_center_emblem(center, primary_tag, 33.0)
	else:
		_draw_corner_emblem(Vector2(rect.end.x - 14.5, rect.end.y - 14.0), primary_tag, Color("#1a1230", 0.90), Color("#c4b5fd", 0.88))

	_mask_rect_rounded_corners(rect, r, paper_col)
	_draw_rrect_stroke(rect, r, Color("#6d5cae"), 1.2)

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
	var y_mid := rect.position.y + (rect.size.y * 0.72 if over_art else rect.size.y * 0.56)
	var amp := 0.72 if over_art else 1.0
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
			dy = -16.0 * sin((w_pos - 0.48) / 0.06 * PI)
		elif w_pos >= 0.54 and w_pos < 0.59:
			dy = 8.5 * sin((w_pos - 0.54) / 0.05 * PI)
		elif w_pos >= 0.63 and w_pos < 0.73:
			dy = -5.0 * sin((w_pos - 0.63) / 0.10 * PI)
		pts.append(Vector2(x, y_mid + dy * amp))
	var glow_c := Color("#6ee7b7", 0.34) if over_art else Color("#1d8a6c", 0.22)
	var core_c := Color("#ecfdf5", 0.92) if over_art else Color("#158065", 0.85)
	draw_polyline(pts, glow_c, 3.6, true)
	draw_polyline(pts, core_c, 1.5, true)

func _draw_blue_waveform(rect: Rect2, amp_scale: float, alpha_scale: float = 1.0) -> void:
	var pts := PackedVector2Array()
	var count := 44
	var y_mid := rect.position.y + rect.size.y * 0.54
	var shift := _anim_time * 2.6
	for i in range(count + 1):
		var u := float(i) / float(count)
		var x := lerpf(rect.position.x + 4.0, rect.end.x - 4.0, u)
		var ph := u * TAU * 2.0 - shift
		var dy := (sin(ph) * 6.2 + sin(ph * 2.0 + 0.8) * 3.5) * amp_scale
		pts.append(Vector2(x, y_mid + dy))
	draw_polyline(pts, Color("#46d6c9", 0.24 * alpha_scale), 4.0, true)
	draw_polyline(pts, Color("#7ef4ea", 0.90 * alpha_scale), 1.5, true)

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

func _draw_center_emblem(center: Vector2, tag_key: String, esz: float) -> void:
	var tex: Texture2D = null
	if tag_key != "":
		tex = _db().get_tag_icon(tag_key)
	if tex == null:
		tex = _db().get_icon("tree_emblem")
	if tex != null:
		draw_circle(center + Vector2(0, 1.5), esz * 0.5, Color(0, 0, 0, 0.14))
		draw_texture_rect(tex, Rect2(center - Vector2(esz * 0.5, esz * 0.5), Vector2(esz, esz)), false)

func _draw_corner_emblem(center: Vector2, tag_key: String, bg_col: Color, ring_col: Color, badge_sz: float = 20.0) -> void:
	var rad := badge_sz * 0.5 + 1.5
	draw_circle(center, rad, bg_col)
	draw_arc(center, rad, 0.0, TAU, 28, ring_col, 1.2, true)
	var tex: Texture2D = _db().get_tag_icon(tag_key) if tag_key != "" else _db().get_icon("tree_emblem")
	if tex == null:
		tex = _db().get_icon("tree_emblem")
	if tex != null:
		draw_texture_rect(tex, Rect2(center - Vector2(badge_sz * 0.5, badge_sz * 0.5), Vector2(badge_sz, badge_sz)), false)

# ==================== 5. 效果区双层互译渲染（上方公式条 + 下方短句） ====================

func _draw_rules_section(w: float) -> void:
	var req_str := _get_req_text()
	if req_str != "":
		var req_rect := Rect2(8.0, 105.0, w - 16.0, 18.0)
		_draw_rrect_filled(req_rect, 4.5, Color("#fff1f2"))
		_draw_rrect_stroke(req_rect, 4.5, Color("#f43f5e", 0.68), 1.0)
		_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 3.8, req_rect.size.y), 2.0, Color("#e11d48"))
		if _db().font_bold != null:
			draw_string(
				_db().font_bold,
				Vector2(req_rect.position.x + 8.0, req_rect.position.y + 13.0),
				req_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				req_rect.size.x - 12.0,
				10,
				Color("#9f1239")
			)

	var panel_top := _compute_rules_top_y()
	var rule_rect := Rect2(8.0, panel_top, w - 16.0, 241.0 - panel_top)
	_draw_rrect_filled(rule_rect, 6.0, Color("#f1f5f9"))

	# 极淡雅的圣心医院临床病历纸横纹底衬，赋予单段卡牌细腻纸面层次
	var line_y := rule_rect.position.y + 20.0
	while line_y < rule_rect.end.y - 8.0:
		draw_line(Vector2(rule_rect.position.x + 8.0, line_y), Vector2(rule_rect.end.x - 8.0, line_y), Color("#cbd5e1", 0.28), 1.0)
		line_y += 20.0

	_draw_rrect_stroke(rule_rect, 6.0, Color("#d4e0eb"), 1.0)

	var cur_y := rule_rect.position.y + 4.5
	var max_y := rule_rect.end.y - 2.5

	if _card_kind == "talent" and not _talent_formula_rows.is_empty():
		var tf_h := float(_talent_formula_rows.size()) * 23.0 + 4.0
		var tf_box := Rect2(rule_rect.position.x + 4.0, cur_y, rule_rect.size.x - 8.0, tf_h)
		_draw_rrect_filled(tf_box, 5.0, Color("#eae6f8"))
		_draw_rrect_stroke(tf_box, 5.0, Color("#c4b5fd", 0.75), 1.0)
		var ry := cur_y + 3.0
		for row in _talent_formula_rows:
			var r_items: Array = row["items"]
			var r_w := float(row["total_w"])
			var start_x := rule_rect.position.x + (rule_rect.size.x - r_w) * 0.5
			_draw_chip_row(r_items, Vector2(start_x, ry), 21.0)
			ry += 23.0
		cur_y += tf_h + 5.5
	elif _rule_blocks.size() == 1 and _card_kind == "card":
		var spare := (max_y - cur_y) - _rules_total_h
		if spare > 12.0:
			cur_y += minf(10.0, spare * 0.16)

	for blk in _rule_blocks:
		var bh := float(blk["height"])
		if cur_y + 8.0 > max_y:
			break
		var kind := String(blk["kind"])
		var tp: TextParagraph = blk["tp"]
		var chip_rows: Array = blk.get("chip_rows", [])
		var chip_h := float(blk.get("chip_h", 18.0))
		var chips_h := float(blk.get("chips_h", 0.0))

		var bg_h := minf(bh, max_y - cur_y)
		var text_col := Color("#15202a")
		if kind == "passive":
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#e3eef8"))
			draw_rect(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, 2.8, bg_h), Color("#2563eb"))
			text_col = Color("#163a63")
		elif kind == "action":
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#dff4f0"))
			draw_rect(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, 2.8, bg_h), Color("#0f8a6f"))
			text_col = Color("#0b4d4b")
		elif kind == "immediate" and not chip_rows.is_empty():
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#f8fafc", 0.95))
			_draw_rrect_stroke(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#dce6f0"), 1.0)
		elif kind == "vp":
			_draw_rrect_filled(Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h), 4.5, Color("#fef9c3", 0.60))
			text_col = Color("#713f12")
		elif kind == "note":
			text_col = Color("#475569")

		var content_y := cur_y + 1.5
		if not chip_rows.is_empty():
			for crow in chip_rows:
				if content_y + chip_h > max_y:
					break
				var c_items: Array = crow["items"]
				_draw_chip_row(c_items, Vector2(rule_rect.position.x + 8.0, content_y), chip_h)
				content_y += chip_h + 1.8
			content_y = cur_y + chips_h + 1.2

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
	var fsz := 11 if rect.size.y >= 20.5 else (10 if rect.size.y >= 17.5 else 9)

	match kind:
		"attr":
			var neg := bool(ch.get("neg", false))
			_draw_rrect_filled(rect, 4.0, Color("#11222e"))
			_draw_rrect_stroke(rect, 4.0, Color("#f43f5e" if neg else "#477594"), 1.2)
			for ti in range(3):
				var tx := rect.position.x + 5.0 + float(ti) * 4.0
				draw_line(Vector2(tx, rect.position.y + 1.5), Vector2(tx, rect.position.y + 2.8), Color("#94b8d0", 0.72), 1.0)
			var ic_sz := rect.size.y - 5.0
			var atex: Texture2D = _db().get_res_icon(String(ch.get("res", "stamina")))
			if atex != null:
				draw_texture_rect(atex, Rect2(rect.position.x + 3.2, rect.position.y + (rect.size.y - ic_sz) * 0.5 + 0.5, ic_sz, ic_sz), false)
			if fnt != null:
				var num_col := Color("#fda4af") if neg else Color("#7dd3fc")
				draw_string(fnt, Vector2(rect.position.x + ic_sz + 5.2, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - ic_sz - 5.5, fsz, num_col)

		"res":
			_draw_rrect_filled(rect, rect.size.y * 0.45, ch["bg"] as Color)
			_draw_rrect_stroke(rect, rect.size.y * 0.45, ch["border"] as Color, 1.0)
			var ic_sz2 := rect.size.y - 4.2
			var ikey := String(ch.get("icon", "stamina"))
			var rtex: Texture2D = _db().get_icon(ikey) if bool(ch.get("raw_icon", false)) else _db().get_res_icon(ikey)
			if rtex != null:
				draw_texture_rect(rtex, Rect2(rect.position.x + 2.8, rect.position.y + (rect.size.y - ic_sz2) * 0.5, ic_sz2, ic_sz2), false)
			if fnt != null:
				draw_string(fnt, Vector2(rect.position.x + ic_sz2 + 4.8, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - ic_sz2 - 5.0, fsz, ch["fg"] as Color)

		"token_box":
			var any_card := bool(ch.get("any_card", false))
			_draw_rrect_filled(rect, 4.0, Color("#fffbeb"))
			_draw_rrect_stroke(rect, 4.0, Color("#f59e0b", 0.75), 1.0)
			var bsz := rect.size.y - 5.5
			_draw_square_amber_token(Vector2(rect.position.x + 3.2, rect.position.y + (rect.size.y - bsz) * 0.5), bsz, any_card)
			if fnt != null:
				var x_off := bsz + (8.2 if any_card else 5.2)
				draw_string(fnt, Vector2(rect.position.x + x_off, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - x_off - 2.0, fsz, Color("#92400e"))

		"discount":
			_draw_rrect_filled(rect, rect.size.y * 0.45, Color("#d1fae5"))
			_draw_rrect_stroke(rect, rect.size.y * 0.45, Color("#10b981", 0.80), 1.0)
			var msz := rect.size.y - 3.2
			var mtex: Texture2D = _db().get_icon("plate_stamina_mint")
			if mtex != null:
				draw_texture_rect(mtex, Rect2(rect.position.x + 2.2, rect.position.y + (rect.size.y - msz) * 0.5, msz, msz), false)
			if fnt != null:
				draw_string(fnt, Vector2(rect.position.x + msz + 4.2, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - msz - 4.5, fsz, Color("#065f46"))

		"tag":
			var tsz := rect.size.y - 1.2
			var ttex: Texture2D = _db().get_tag_icon(String(ch.get("tag", "")))
			if ttex != null:
				draw_texture_rect(ttex, Rect2(rect.position.x, rect.position.y + (rect.size.y - tsz) * 0.5, tsz, tsz), false)

		"sym":
			if txt == "➔":
				var arr_tex: Texture2D = _db().get_icon("action_arrow")
				if arr_tex != null:
					var asz := minf(12.0, rect.size.y - 3.5)
					draw_texture_rect(arr_tex, Rect2(rect.position.x + (rect.size.x - asz) * 0.5, rect.position.y + (rect.size.y - asz) * 0.5, asz, asz), false, Color("#0f766e"))
				else:
					var cy := rect.position.y + rect.size.y * 0.5
					draw_line(Vector2(rect.position.x + 1.5, cy), Vector2(rect.end.x - 2.0, cy), Color("#0f766e"), 1.6, true)
					draw_polyline(PackedVector2Array([
						Vector2(rect.end.x - 5.5, cy - 3.2),
						Vector2(rect.end.x - 1.8, cy),
						Vector2(rect.end.x - 5.5, cy + 3.2)
					]), Color("#0f766e"), 1.6, true)
			elif _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.73), txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsz, Color("#475569"))

func _draw_square_amber_token(top_left: Vector2, box_sz: float, with_star: bool) -> void:
	var shadow_r := Rect2(top_left + Vector2(0.8, 1.4), Vector2(box_sz, box_sz))
	var main_r := Rect2(top_left, Vector2(box_sz, box_sz))
	_draw_rrect_filled(shadow_r, 2.2, Color("#1e293b"))
	_draw_rrect_filled(main_r, 2.2, Color("#f59e0b"))
	_draw_rrect_stroke(main_r, 2.2, Color("#78350f"), 1.1)
	_draw_rrect_stroke(Rect2(top_left + Vector2(1.8, 1.8), Vector2(box_sz - 3.6, box_sz - 3.6)), 1.2, Color("#fef3c7", 0.85), 0.9)
	var c := top_left + Vector2(box_sz * 0.5, box_sz * 0.5)
	var d := box_sz * 0.20
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -d),
		c + Vector2(d, 0),
		c + Vector2(0, d),
		c + Vector2(-d, 0)
	]), Color("#fffbeb"))
	if with_star and _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(top_left.x + box_sz + 0.5, top_left.y + 7.5), "*", HORIZONTAL_ALIGNMENT_LEFT, 8.0, 10, Color("#b45309"))

# ==================== 6. 牌底档案栏与台词浮签 ====================

func _draw_footer_section(w: float, h: float) -> void:
	var fy := h - 24.0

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
			draw_string(_db().font_num, Vector2(10.0, fy + 15.0), code_str, HORIZONTAL_ALIGNMENT_LEFT, 60.0, 10, Color("#7c8ea0"))

	if _can_redeem and _has_token_slot and _db().font_bold != null:
		var rw := _db().font_bold.get_string_size(_redeem_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
		_redeem_btn_rect = Rect2((w - rw) * 0.5, fy + 2.0, rw, 18.0)
		_draw_rrect_filled(_redeem_btn_rect, 9.0, Color("#b45309"))
		_draw_rrect_stroke(_redeem_btn_rect, 9.0, Color("#fbbf24"), 1.0)
		draw_string(_db().font_bold, Vector2(_redeem_btn_rect.position.x + 7.0, fy + 15.0), _redeem_label, HORIZONTAL_ALIGNMENT_LEFT, rw - 10.0, 10, Color("#ffffff"))
	elif _action_label != "" and _playable and _db().font_bold != null:
		var aw := _db().font_bold.get_string_size(_action_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
		var arect := Rect2((w - aw) * 0.5, fy + 2.0, aw, 18.0)
		_draw_rrect_filled(arect, 9.0, Color("#118480"))
		draw_string(_db().font_bold, Vector2(arect.position.x + 7.0, arect.position.y + 13.0), _action_label, HORIZONTAL_ALIGNMENT_LEFT, aw - 10.0, 10, Color("#ffffff"))

	if _data.has("vp") and typeof(_data["vp"]) == TYPE_DICTIONARY:
		var vp_dict: Dictionary = _data["vp"]
		var vp_str := "*"
		if vp_dict.has("fixed"):
			vp_str = "+" + str(int(vp_dict["fixed"]))
		elif vp_dict.has("maxTotal"):
			vp_str = "≤" + str(int(vp_dict["maxTotal"]))

		var vp_x := (w - 70.0) if _selected else (w - 50.0)
		var vp_rect := Rect2(vp_x, fy + 1.0, 42.0, 19.0)
		_draw_rrect_filled(vp_rect, 9.5, Color("#101b22"))
		_draw_rrect_stroke(vp_rect, 9.5, Color("#eab308"), 1.1)
		var tree_tex: Texture2D = _db().get_icon("tree_emblem")
		if tree_tex != null:
			draw_texture_rect(tree_tex, Rect2(vp_rect.position.x + 3.0, vp_rect.position.y + 2.5, 14.0, 14.0), false)
		if _db().font_num != null:
			draw_string(_db().font_num, Vector2(vp_rect.position.x + 19.0, vp_rect.position.y + 14.0), vp_str, HORIZONTAL_ALIGNMENT_CENTER, 20.0, 11, Color("#fde047"))

func _draw_floating_quote(w: float) -> void:
	if _quote_paragraph == null or _selected:
		return
	var qw := _quote_box_size.x
	var qh := _quote_box_size.y
	var qrect := Rect2((w - qw) * 0.5, -qh - 7.0, qw, qh)
	_draw_rrect_filled(Rect2(qrect.position + Vector2(1.5, 3.0), qrect.size), 7.0, Color(0, 0, 0, 0.24))
	_draw_rrect_filled(qrect, 7.0, Color("#0f1c26", 0.96))
	_draw_rrect_stroke(qrect, 7.0, Color("#3b5c73"), 1.1)
	_quote_paragraph.draw(get_canvas_item(), qrect.position + Vector2(8.0, 6.0), Color("#dbe7f0"))

# ==================== 几何与颜色辅助工具 ====================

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
		"role": return Color("#4d7594")
		"talent": return Color("#9d8ec9")
	return Color("#c2d0dc")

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
