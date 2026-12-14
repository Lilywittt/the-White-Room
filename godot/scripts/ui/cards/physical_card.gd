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
const COMPACT_SIZE := Vector2(172.0, 108.0)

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
var use_external_hover_overlay: bool = false
var elevation: float = 0.0:
	set(v):
		var clamped := clampf(v, 0.0, 1.0)
		if is_equal_approx(elevation, clamped):
			return
		elevation = clamped
		if foil_material != null:
			foil_material.set_shader_parameter("elevation", elevation)
		queue_redraw()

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
var _missing_res_key: String = ""
var _missing_res_amt: int = 0
var _lock_tag: String = ""
var _synergy_resonance: bool = false
var _synergy_color: Color = Color("#38BDF8")
var _in_play_mode: bool = false
var _selected: bool = false
var _hide_top_selected_pill: bool = false
var _newly_drawn: bool = false
var _discard_mark_active: bool = false
var _discard_mark_mode: String = "effect"
var _show_quote: bool = false
var _action_label: String = ""
var _target_mode: String = "none"
var _highlighted_tag_key: String = ""
var _hovered_tag_key: String = ""
var _filter_highlighted: bool = false
var _filter_highlight_color: Color = Color(0.38, 0.65, 0.98)
var _player_context: Dictionary = {}
var _live_requirement_summary: String = ""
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
var _rules_blk_gap: float = 4.5
var _req_chip_items: Array[Dictionary] = []
var _req_chips_total_w: float = 0.0
var _talent_formula_rows: Array = []
var _compact_chip_rows: Array = []
var _compact_chip_h: float = 22.0
var _compact_paragraph: TextParagraph
var _detail_paragraph: TextParagraph
var _quote_paragraph: TextParagraph
var _detail_lines_cache: Array[String] = []
var _quote_text_cache: String = ""
var _detail_box_size: Vector2 = Vector2.ZERO
var _quote_box_size: Vector2 = Vector2.ZERO
var _blue_btn_rect: Rect2 = Rect2()
var _redeem_btn_rect: Rect2 = Rect2()

var _layout_sig: String = ""
var _hover_paragraphs_built: bool = false
var _hover_paragraphs_tokens: int = -999
var _cached_vp_plaque_w: float = -1.0
var _cached_vp_formula: String = ""
var _was_off_screen: bool = false
var _ambient_accum: float = 0.0
var _last_shader_uv: Vector2 = Vector2(-1.0, -1.0)
var _last_shader_hover: float = -1.0
var _last_shader_elev: float = -1.0
var _last_shader_newly_drawn: int = -1
var _last_drawn_hover: float = -1.0
var _last_drawn_elev: float = -1.0
var _last_drawn_uv: Vector2 = Vector2(-1.0, -1.0)

var _roller_override_cost: int = -1
var _roller_prev_cost: int = 0
var _roller_anim_t: float = 1.0
var _roller_pop_t: float = 1.0
var _roller_zero_mint: bool = false
var _req_chip_force_grey: bool = false
var _req_chip_flip_t: float = 1.0

var _wall_daily_bonus_total: int = 0
var _wall_daily_bonus_ready: bool = false
var _wall_has_explicit_state: bool = false
var _wall_prev_card_id: String = ""
var _wall_badge_shrink_t: float = 1.0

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
	_ambient_accum = randf() * 0.125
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
		var next_sig := _compute_layout_sig()
		if next_sig == "" or next_sig != _layout_sig:
			_rebuild_text_layout()
		queue_redraw()

func _init_foil_overlay() -> void:
	foil_material = ShaderMaterial.new()
	foil_material.shader = CARD_FOIL_SHADER
	foil_material.set_shader_parameter("card_size", STANDARD_SIZE)
	foil_material.set_shader_parameter("corner_radius", 10.0)
	foil_material.set_shader_parameter("foil_intensity", 0.28)
	foil_material.set_shader_parameter("hover_amount", 0.0)
	foil_material.set_shader_parameter("elevation", 0.0)
	foil_material.set_shader_parameter("newly_drawn", 0.0)

	_foil_overlay = ColorRect.new()
	_foil_overlay.name = "FoilOverlay"
	_foil_overlay.color = Color.WHITE
	_foil_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foil_overlay.material = foil_material
	_foil_overlay.size = STANDARD_SIZE
	_foil_overlay.visible = false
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

func _effective_elevation() -> float:
	return clampf(maxf(elevation, _hover_amount if (_hovered or _elevated) else 0.0), 0.0, 1.0)

func _compute_layout_sig() -> String:
	if _card_id == "":
		return ""
	var db_mt := _db()._last_data_mtime if _db() != null else 0
	var red_bon := _get_effective_token_redeem_bonus()
	return "%s|%s|%d|%d|%d|%d|%d|%d" % [
		_card_kind,
		_card_id,
		1 if _compact_mode else 0,
		1 if _in_play_mode else 0,
		int(round(size.x)),
		int(round(size.y)),
		db_mt,
		red_bon
	]

func _is_within_viewport_bounds() -> bool:
	if not is_inside_tree():
		return false
	var vp_sz := get_viewport_rect().size
	var gr := get_global_rect_transformed()
	return (
		gr.end.x >= -48.0
		and gr.position.x <= vp_sz.x + 48.0
		and gr.end.y >= -48.0
		and gr.position.y <= vp_sz.y + 48.0
	)

func _has_active_card_pulse() -> bool:
	if _hovered or _selected or _newly_drawn or _synergy_resonance or _discard_mark_active or _filter_highlighted:
		return true
	if _roller_anim_t < 1.0 or _roller_pop_t < 1.0 or _req_chip_flip_t < 1.0 or _wall_badge_shrink_t < 1.0:
		return true
	if is_wall_redeem_bonus_ready():
		return true
	if _highlighted_tag_key != "" and has_tag(_highlighted_tag_key):
		return true
	if _compact_mode:
		var has_blue_act := _data.has("blueAction") and typeof(_data["blueAction"]) == TYPE_DICTIONARY and not (_data["blueAction"] as Dictionary).is_empty()
		var st_can_act := has_blue_act and _blue_ready and not _blue_used
		var st_redeem_only := (not st_can_act) and _can_redeem
		return st_can_act or st_redeem_only
	if _spine_occluded and _card_kind == "card" and is_vp_finisher():
		return true
	return false

func _has_ambient_art_motion() -> bool:
	if _face_down or _compact_mode:
		return false
	return _card_kind == "card" or _card_kind == "talent"

func _sync_foil_shader_state(eff_elev: float, force_sync: bool = false) -> void:
	var lift := maxf(_hover_amount, eff_elev)
	var want_foil_vis := (not _face_down) and (lift > 0.005 or _newly_drawn)
	if _foil_overlay != null and _foil_overlay.visible != want_foil_vis:
		_foil_overlay.visible = want_foil_vis
	if foil_material == null or not want_foil_vis:
		return
	if force_sync or _pointer_uv.distance_squared_to(_last_shader_uv) > 0.000009:
		_last_shader_uv = _pointer_uv
		foil_material.set_shader_parameter("pointer_uv", _pointer_uv)
	if force_sync or absf(_hover_amount - _last_shader_hover) > 0.001:
		_last_shader_hover = _hover_amount
		foil_material.set_shader_parameter("hover_amount", _hover_amount)
	if force_sync or absf(eff_elev - _last_shader_elev) > 0.001:
		_last_shader_elev = eff_elev
		foil_material.set_shader_parameter("elevation", eff_elev)
	var nd_i := 1 if _newly_drawn else 0
	if force_sync or nd_i != _last_shader_newly_drawn:
		_last_shader_newly_drawn = nd_i
		foil_material.set_shader_parameter("newly_drawn", 1.0 if _newly_drawn else 0.0)
	if _newly_drawn:
		foil_material.set_shader_parameter("time_sec", _anim_time)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		if _foil_overlay != null and _foil_overlay.visible:
			_foil_overlay.visible = false
		return

	_anim_time += delta
	var sub_anim_dirty := false
	if _roller_anim_t < 1.0:
		_roller_anim_t = minf(1.0, _roller_anim_t + delta / 0.090)
		sub_anim_dirty = true
	if _roller_pop_t < 1.0:
		_roller_pop_t = minf(1.0, _roller_pop_t + delta / 0.155)
		sub_anim_dirty = true
	if _req_chip_flip_t < 1.0:
		_req_chip_flip_t = minf(1.0, _req_chip_flip_t + delta / 0.220)
		sub_anim_dirty = true
	if _wall_badge_shrink_t < 1.0:
		_wall_badge_shrink_t = minf(1.0, _wall_badge_shrink_t + delta / 0.220)
		sub_anim_dirty = true
	if sub_anim_dirty:
		queue_redraw()

	var on_screen := _is_within_viewport_bounds()
	if not on_screen and not _hovered and not _elevated and not _selected:
		_was_off_screen = true
		_hover_amount = 0.0
		_pointer_uv = Vector2(0.5, 0.5)
		if _hovered_tag_key != "":
			_hovered_tag_key = ""
			if _tag_tip_overlay != null:
				_tag_tip_overlay.queue_redraw()
		if _foil_overlay != null and _foil_overlay.visible:
			_foil_overlay.visible = false
		return

	var want_hover := 1.0 if (_hovered or _elevated or _selected) else 0.0
	if absf(_hover_amount - want_hover) > 0.0005:
		_hover_amount = lerpf(_hover_amount, want_hover, minf(1.0, delta * 12.0))
	else:
		_hover_amount = want_hover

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
		if _pointer_uv.distance_squared_to(Vector2(0.5, 0.5)) > 0.000004:
			_pointer_uv = _pointer_uv.lerp(Vector2(0.5, 0.5), minf(1.0, delta * 5.0))
		else:
			_pointer_uv = Vector2(0.5, 0.5)
		if _hovered_tag_key != "":
			_hovered_tag_key = ""
			if _tag_tip_overlay != null:
				_tag_tip_overlay.queue_redraw()

	var eff_elev := _effective_elevation()
	var force_reenter := _was_off_screen
	_was_off_screen = false
	_sync_foil_shader_state(eff_elev, force_reenter)

	if _face_down:
		if force_reenter or absf(eff_elev - _last_drawn_elev) > 0.002 or absf(_hover_amount - _last_drawn_hover) > 0.002:
			_last_drawn_elev = eff_elev
			_last_drawn_hover = _hover_amount
			_last_drawn_uv = _pointer_uv
			queue_redraw()
		return

	var shadow_dirty := (
		force_reenter
		or absf(_hover_amount - _last_drawn_hover) > 0.0015
		or absf(eff_elev - _last_drawn_elev) > 0.0015
		or (_hover_amount > 0.002 and _pointer_uv.distance_squared_to(_last_drawn_uv) > 0.000016)
	)
	if shadow_dirty or _hovered:
		_ambient_accum = 0.0
		_last_drawn_hover = _hover_amount
		_last_drawn_elev = eff_elev
		_last_drawn_uv = _pointer_uv
		queue_redraw()
		return

	if _has_active_card_pulse():
		_ambient_accum += delta
		if _ambient_accum >= 0.042:
			_ambient_accum = fmod(_ambient_accum, 0.042)
			_last_drawn_hover = _hover_amount
			_last_drawn_elev = eff_elev
			_last_drawn_uv = _pointer_uv
			queue_redraw()
		return

	if _has_ambient_art_motion():
		_ambient_accum += delta
		if _ambient_accum >= 0.125:
			_ambient_accum = fmod(_ambient_accum, 0.125)
			_last_drawn_hover = _hover_amount
			_last_drawn_elev = eff_elev
			_last_drawn_uv = _pointer_uv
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
	_newly_drawn = false
	_discard_mark_active = false
	_discard_mark_mode = "effect"
	_hide_top_selected_pill = false
	_synergy_resonance = false
	_in_play_mode = false
	_roller_override_cost = -1
	_roller_anim_t = 1.0
	_roller_pop_t = 1.0
	_roller_zero_mint = false
	_req_chip_force_grey = false
	_req_chip_flip_t = 1.0
	_apply_state_info(state_info)
	if _hover_paragraphs_built and _tokens != _hover_paragraphs_tokens:
		_hover_paragraphs_built = false
	var next_sig := _compute_layout_sig()
	if next_sig == "" or next_sig != _layout_sig:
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
	_newly_drawn = false
	_discard_mark_active = false
	_discard_mark_mode = "effect"
	_hide_top_selected_pill = false
	_reason = ""
	_tokens = 0
	_has_token_slot = false
	_can_redeem = false
	_blue_ready = false
	_blue_used = false
	_missing_res_key = ""
	_missing_res_amt = 0
	_lock_tag = ""
	_synergy_resonance = false
	_in_play_mode = false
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
	_newly_drawn = false
	_discard_mark_active = false
	_discard_mark_mode = "effect"
	_hide_top_selected_pill = false
	_reason = ""
	_tokens = 0
	_has_token_slot = false
	_can_redeem = false
	_blue_ready = false
	_blue_used = false
	_missing_res_key = ""
	_missing_res_amt = 0
	_lock_tag = ""
	_synergy_resonance = false
	_in_play_mode = false
	_target_mode = "none"
	_update_foil_tint()
	_rebuild_text_layout()
	queue_redraw()

func set_state_info(state_info: Dictionary) -> void:
	_apply_state_info(state_info)
	if _hover_paragraphs_built and _tokens != _hover_paragraphs_tokens:
		_hover_paragraphs_built = false
	var next_sig := _compute_layout_sig()
	if next_sig == "" or next_sig != _layout_sig:
		_rebuild_text_layout()
	queue_redraw()

static func _card_uses_self_tokens(d: Dictionary) -> bool:
	if bool(d.get("hasItemTokens", false)):
		return true
	if typeof(d.get("tokenRedeem", null)) == TYPE_DICTIONARY and not (d["tokenRedeem"] as Dictionary).is_empty():
		return true
	var imm: Dictionary = d.get("immediateEffect", {}) if typeof(d.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
	if int(imm.get("addSelfTokens", 0)) > 0:
		return true
	var act: Dictionary = d.get("blueAction", {}) if typeof(d.get("blueAction", null)) == TYPE_DICTIONARY else {}
	if int(act.get("addSelfTokens", 0)) > 0 or int(act.get("spendSelfTokens", 0)) > 0:
		return true
	var pas: Dictionary = d.get("passive", {}) if typeof(d.get("passive", null)) == TYPE_DICTIONARY else {}
	if pas.has("addSelfTokenOnVisitPanels") or pas.has("autoDrawPerTokens"):
		return true
	if typeof(pas.get("onLightMapNode", null)) == TYPE_DICTIONARY and int((pas["onLightMapNode"] as Dictionary).get("addSelfTokens", 0)) > 0:
		return true
	if typeof(pas.get("onPlayTagTriggers", null)) == TYPE_ARRAY:
		for trig in pas["onPlayTagTriggers"]:
			if typeof(trig) == TYPE_DICTIONARY:
				var td: Dictionary = trig
				if int(td.get("addSelfTokens", 0)) > 0 or td.has("autoDrawPerTokens"):
					return true
	return false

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

	_has_token_slot = PhysicalCard._card_uses_self_tokens(_data) or state_info.has("tokens")
	_tokens = int(state_info.get("tokens", 0))
	_can_redeem = bool(state_info.get("can_redeem", false))
	_redeem_label = _clean_text(String(state_info.get("redeem_label", "兑现")))
	if _redeem_label == "":
		_redeem_label = "兑现"
	_blue_ready = bool(state_info.get("blue_ready", false))
	_blue_used = bool(state_info.get("blue_used", false))
	_missing_res_key = String(state_info.get("missing_res", ""))
	_missing_res_amt = int(state_info.get("missing_amt", 0))
	_lock_tag = _clean_text(String(state_info.get("lock_tag", "")))
	if state_info.has("synergy_resonance"):
		_synergy_resonance = bool(state_info["synergy_resonance"])
	if state_info.has("synergy_color") and typeof(state_info["synergy_color"]) == TYPE_COLOR:
		_synergy_color = state_info["synergy_color"] as Color
	if state_info.has("in_play_mode"):
		_in_play_mode = bool(state_info["in_play_mode"])
	_selected = bool(state_info.get("selected", false))
	if state_info.has("hide_top_selected_pill"):
		_hide_top_selected_pill = bool(state_info["hide_top_selected_pill"])
	if state_info.has("newly_drawn"):
		_newly_drawn = bool(state_info["newly_drawn"])
	if state_info.has("discard_mark"):
		_discard_mark_active = bool(state_info["discard_mark"])
		_discard_mark_mode = String(state_info.get("discard_mark_mode", _discard_mark_mode))
		if _discard_mark_mode == "":
			_discard_mark_mode = "effect"
		if _discard_mark_active:
			_hide_top_selected_pill = true
	if state_info.has("elevation"):
		elevation = clampf(float(state_info["elevation"]), 0.0, 1.0)
	_show_quote = bool(state_info.get("show_quote", false))
	_action_label = _clean_text(String(state_info.get("action_label", "")))
	if state_info.has("highlighted_tag"):
		_highlighted_tag_key = String(state_info["highlighted_tag"])
	if state_info.has("filter_highlight"):
		_filter_highlighted = bool(state_info["filter_highlight"])
	if state_info.has("filter_highlight_color") and typeof(state_info["filter_highlight_color"]) == TYPE_COLOR:
		_filter_highlight_color = state_info["filter_highlight_color"] as Color
	if state_info.has("player_context") and typeof(state_info["player_context"]) == TYPE_DICTIONARY:
		_player_context = (state_info["player_context"] as Dictionary).duplicate(false)
	if state_info.has("live_requirement_summary"):
		_live_requirement_summary = _clean_text(String(state_info["live_requirement_summary"]))

	if state_info.has("target_mode"):
		_target_mode = String(state_info["target_mode"])
	else:
		_target_mode = _infer_target_mode(_data)

	_sync_wall_redeem_bonus_state(state_info)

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
	var target_sz := COMPACT_SIZE if enabled else STANDARD_SIZE
	if _compact_mode == enabled and size == target_sz and custom_minimum_size == target_sz:
		return
	_compact_mode = enabled
	custom_minimum_size = target_sz
	size = target_sz
	_sync_geometry()
	_rebuild_text_layout()
	queue_redraw()

func is_compact_mode() -> bool:
	return _compact_mode

func set_in_play_mode(enabled: bool) -> void:
	if _in_play_mode == enabled:
		return
	_in_play_mode = enabled
	_rebuild_text_layout()
	queue_redraw()

func is_in_play_mode() -> bool:
	return _in_play_mode

func set_synergy_resonance(active: bool, col: Color = Color("#38BDF8")) -> void:
	if _synergy_resonance == active and _synergy_color == col:
		return
	_synergy_resonance = active
	_synergy_color = col
	queue_redraw()

func has_synergy_resonance() -> bool:
	return _synergy_resonance

func set_face_down(down: bool) -> void:
	_face_down = down
	if _foil_overlay != null and _face_down:
		_foil_overlay.visible = false
	else:
		_sync_foil_shader_state(_effective_elevation(), true)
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

func set_elevation_amount(v: float) -> void:
	elevation = clampf(v, 0.0, 1.0)

func get_elevation_amount() -> float:
	return elevation

func set_newly_drawn(v: bool) -> void:
	if _newly_drawn == v:
		return
	_newly_drawn = v
	if foil_material != null:
		foil_material.set_shader_parameter("newly_drawn", 1.0 if _newly_drawn else 0.0)
	queue_redraw()

func is_newly_drawn() -> bool:
	return _newly_drawn

func set_discard_mark(active: bool, mode: String = "effect") -> void:
	var norm_mode := mode if mode != "" else "effect"
	if _discard_mark_active == active and _discard_mark_mode == norm_mode:
		return
	_discard_mark_active = active
	_discard_mark_mode = norm_mode
	if active:
		_hide_top_selected_pill = true
	queue_redraw()

func has_discard_mark() -> bool:
	return _discard_mark_active

func get_discard_mark_mode() -> String:
	return _discard_mark_mode

func get_global_rect_transformed() -> Rect2:
	if not is_inside_tree():
		return Rect2(position, size * scale)
	var xf := get_global_transform_with_canvas()
	var p0 := xf * Vector2.ZERO
	var p1 := xf * Vector2(size.x, 0.0)
	var p2 := xf * size
	var p3 := xf * Vector2(0.0, size.y)
	var min_x := minf(minf(p0.x, p1.x), minf(p2.x, p3.x))
	var max_x := maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x))
	var min_y := minf(minf(p0.y, p1.y), minf(p2.y, p3.y))
	var max_y := maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y))
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))

func set_hovered_visual(hov: bool) -> void:
	if _hovered == hov:
		return
	_hovered = hov
	queue_redraw()

func set_selected(sel: bool) -> void:
	if _selected == sel:
		return
	_selected = sel
	if not sel and _roller_override_cost >= 0:
		reset_cost_roller()
	queue_redraw()

func get_cost_shield_global_pos() -> Vector2:
	if is_inside_tree():
		return get_global_transform_with_canvas() * Vector2(20.5, 19.2)
	return position + Vector2(20.5, 19.2)

func get_req_chip_global_rect() -> Rect2:
	var local_r := Rect2(8.0, 104.5, size.x - 16.0, 23.5)
	if not is_inside_tree():
		return Rect2(position + local_r.position, local_r.size * scale)
	var xf := get_global_transform_with_canvas()
	var p0 := xf * local_r.position
	var p1 := xf * local_r.end
	var tl := Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y))
	var br := Vector2(maxf(p0.x, p1.x), maxf(p0.y, p1.y))
	return Rect2(tl, br - tl)

func step_cost_roller_to(next_cost: int, is_zero_mint: bool = false) -> void:
	_roller_prev_cost = _roller_override_cost if _roller_override_cost >= 0 else _effective_cost
	_roller_override_cost = maxi(0, next_cost)
	_roller_zero_mint = is_zero_mint or (_roller_override_cost == 0)
	_roller_anim_t = 0.0
	_roller_pop_t = 0.0
	queue_redraw()

func reset_cost_roller() -> void:
	_roller_override_cost = -1
	_roller_anim_t = 1.0
	_roller_pop_t = 1.0
	_roller_zero_mint = false
	queue_redraw()

func set_req_chip_locked_grey_override(force_grey: bool) -> void:
	if _req_chip_force_grey == force_grey:
		return
	_req_chip_force_grey = force_grey
	queue_redraw()

func play_req_chip_green_flip() -> void:
	_req_chip_force_grey = false
	_req_chip_flip_t = 0.0
	queue_redraw()

func _card_has_token_redeem() -> bool:
	if not _data.has("tokenRedeem") or typeof(_data["tokenRedeem"]) != TYPE_DICTIONARY:
		return false
	return int((_data["tokenRedeem"] as Dictionary).get("minTokens", 0)) > 0

func _sync_wall_redeem_bonus_state(state_info: Dictionary = {}) -> void:
	if _card_kind != "card" or _card_type != "blue" or not _card_has_token_redeem():
		_wall_daily_bonus_total = 0
		_wall_daily_bonus_ready = false
		_wall_has_explicit_state = false
		_wall_prev_card_id = _card_id
		_wall_badge_shrink_t = 1.0
		return

	var has_exp := state_info.has("daily_first_item_redeem_bonus") or state_info.has("can_claim_daily_redeem_bonus")
	if has_exp:
		_wall_has_explicit_state = true
		var next_tot := maxi(0, int(state_info.get("daily_first_item_redeem_bonus", 0)))
		var next_rdy := next_tot > 0 and bool(state_info.get("can_claim_daily_redeem_bonus", false))
		_apply_wall_state_transition(next_tot, next_rdy)
		return

	if not state_info.is_empty():
		_wall_has_explicit_state = false
	_refresh_live_wall_redeem_bonus_state()

func _refresh_live_wall_redeem_bonus_state() -> void:
	if _card_kind != "card" or _card_type != "blue" or not (_compact_mode or _in_play_mode) or not _card_has_token_redeem():
		if not _wall_has_explicit_state:
			_wall_daily_bonus_total = 0
			_wall_daily_bonus_ready = false
		return

	if is_inside_tree() and get_tree() != null:
		var sc := get_tree().current_scene
		if sc != null and ("engine" in sc) and sc.engine != null:
			var eng = sc.engine
			var ph := String(eng.get_phase())
			if ph != "" and ph != "deck_box" and not ph.begins_with("setup_draft"):
				var pid := String(sc.viewed_player_id) if ("viewed_player_id" in sc and String(sc.viewed_player_id) != "") else "p1"
				var p_dict: Dictionary = eng.get_player(pid)
				var in_blues: Array = p_dict.get("inPlayBlues", [])
				if in_blues.has(_card_id) and eng.has_method("get_player_daily_first_item_redeem_bonus") and eng.has_method("can_card_claim_daily_redeem_bonus"):
					var live_tot := maxi(0, int(eng.get_player_daily_first_item_redeem_bonus(pid)))
					var live_rdy := live_tot > 0 and bool(eng.can_card_claim_daily_redeem_bonus(pid, _card_id))
					_apply_wall_state_transition(live_tot, live_rdy)
					return

	if _wall_has_explicit_state:
		return

	if not _player_context.is_empty() and _player_context.has("daily_first_item_redeem_bonus"):
		var ctx_tot := maxi(0, int(_player_context.get("daily_first_item_redeem_bonus", 0)))
		var used_var: Variant = _player_context.get("redeemed_wall_bonus_cards_today", {})
		var used_today := false
		if typeof(used_var) == TYPE_DICTIONARY:
			used_today = bool((used_var as Dictionary).get(_card_id, false))
		elif typeof(used_var) == TYPE_ARRAY:
			used_today = (used_var as Array).has(_card_id)
		_apply_wall_state_transition(ctx_tot, ctx_tot > 0 and not used_today)
		return

	_apply_wall_state_transition(0, false)

func _apply_wall_state_transition(next_tot: int, next_rdy: bool) -> void:
	if _wall_prev_card_id == _card_id and _wall_daily_bonus_total > 0 and _wall_daily_bonus_ready and next_tot > 0 and not next_rdy:
		_wall_badge_shrink_t = 0.0
	_wall_prev_card_id = _card_id
	_wall_daily_bonus_total = next_tot
	_wall_daily_bonus_ready = next_rdy

func has_wall_redeem_bonus_badge() -> bool:
	_refresh_live_wall_redeem_bonus_state()
	return (_compact_mode or _in_play_mode) and _card_kind == "card" and _card_type == "blue" and _card_has_token_redeem() and _wall_daily_bonus_total > 0

func is_wall_redeem_bonus_ready() -> bool:
	return has_wall_redeem_bonus_badge() and _wall_daily_bonus_ready

func get_displayed_redeem_stamina_gain() -> int:
	if not _card_has_token_redeem():
		return 0
	_refresh_live_wall_redeem_bonus_state()
	var red_cfg: Dictionary = _data.get("tokenRedeem", {})
	var per_s := _get_effective_stamina_per_token(red_cfg)
	var base_gain := maxi(1, _tokens) * per_s
	var wall_add := _wall_daily_bonus_total if ((_compact_mode or _in_play_mode) and _wall_daily_bonus_total > 0 and _wall_daily_bonus_ready) else 0
	return base_gain + wall_add

func set_highlighted_tag(tag_key: String) -> void:
	if _highlighted_tag_key == tag_key:
		return
	_highlighted_tag_key = tag_key
	queue_redraw()

func set_filter_highlight(active: bool, highlight_color: Color = Color(0.38, 0.65, 0.98)) -> void:
	if _filter_highlighted == active and _filter_highlight_color == highlight_color:
		return
	_filter_highlighted = active
	_filter_highlight_color = highlight_color
	queue_redraw()

func set_player_context(p_dict: Dictionary) -> void:
	_player_context = p_dict.duplicate(false)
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

static func _has_dynamic_vp(vp_d: Dictionary) -> bool:
	if vp_d.is_empty():
		return false
	return (
		vp_d.has("perSelfToken")
		or vp_d.has("perBond")
		or vp_d.has("perTag")
		or vp_d.has("perSanity")
		or vp_d.has("perSettledEvent")
		or vp_d.has("perAllAutonomySeats")
		or vp_d.has("perOwnAutonomySeats")
	)

static func _parse_vp_rate(raw_val: Variant, default_mult: int) -> Vector2i:
	if typeof(raw_val) == TYPE_DICTIONARY:
		var d: Dictionary = raw_val
		var per_n := maxi(1, int(d.get("per", d.get("step", d.get("count", 1)))))
		var mul_v := maxi(1, int(d.get("multiplier", d.get("vp", default_mult))))
		return Vector2i(per_n, mul_v)
	return Vector2i(maxi(1, int(raw_val)), maxi(1, default_mult))

static func _parse_auto_draw_per_tokens(trig: Dictionary, pas: Dictionary = {}) -> Vector2i:
	var raw_v: Variant = null
	if trig.has("autoDrawPerTokens"):
		raw_v = trig["autoDrawPerTokens"]
	elif pas.has("autoDrawPerTokens"):
		raw_v = pas["autoDrawPerTokens"]
	if raw_v == null:
		return Vector2i.ZERO
	if typeof(raw_v) == TYPE_DICTIONARY:
		var d: Dictionary = raw_v
		var need_t := maxi(1, int(d.get("tokens", d.get("per", d.get("threshold", d.get("count", 2))))))
		var draw_c := maxi(1, int(d.get("drawCards", d.get("draw", d.get("amount", 1)))))
		return Vector2i(need_t, draw_c)
	var need_tok := int(raw_v)
	if need_tok <= 0:
		return Vector2i.ZERO
	return Vector2i(need_tok, 1)

static func calc_dict_vp_sort_weight(cdict: Dictionary) -> int:
	if not cdict.has("vp") or typeof(cdict["vp"]) != TYPE_DICTIONARY:
		return 0
	var vp: Dictionary = cdict["vp"]
	if PhysicalCard._has_dynamic_vp(vp):
		var max_v := int(vp.get("maxTotal", 0))
		if max_v <= 0:
			max_v = 4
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
	if PhysicalCard._has_dynamic_vp(vp):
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
				if _can_redeem:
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

func _make_token_chip(text_val: String, is_cost: bool = false, prefix_val: String = "") -> Dictionary:
	return {
		"kind": "token_box",
		"text": text_val,
		"is_cost": is_cost,
		"prefix": prefix_val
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

func _make_other_tags_chip(tag_keys: Array) -> Dictionary:
	var clean_tags: Array[String] = []
	for tk in tag_keys:
		clean_tags.append(String(tk))
	return {
		"kind": "other_tags",
		"tags": clean_tags
	}

func _make_pill_badge(text_val: String, bg_col: Color, border_col: Color, fg_col: Color) -> Dictionary:
	return {
		"kind": "pill_badge",
		"text": text_val,
		"bg": bg_col,
		"border": border_col,
		"fg": fg_col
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
		"trust", "authority", "seat":
			return {"bg": Color("#E0F2FE"), "fg": Color("#075985"), "border": Color("#38BDF8", 0.72)}
		"opp", "cursor":
			return {"bg": Color("#E0E7FF"), "fg": Color("#3730A3"), "border": Color("#818CF8", 0.72)}
		"clue", "route":
			return {"bg": Color("#D1FAE5"), "fg": Color("#065F46"), "border": Color("#34D399", 0.72)}
		"hazard", "chaos":
			return {"bg": Color("#FFE4E6"), "fg": Color("#9F1239"), "border": Color("#FB7185", 0.72)}
		"sanity":
			return {"bg": Color("#CCFBF1"), "fg": Color("#115E59"), "border": Color("#2DD4BF", 0.72)}
		"bond":
			return {"bg": Color("#FCE7F3"), "fg": Color("#9D174D"), "border": Color("#F472B6", 0.72)}
		"karma":
			return {"bg": Color("#FEF3C7"), "fg": Color("#78350F"), "border": Color("#F59E0B", 0.85)}
		"tag_place":
			return {"bg": Color("#FEF3C7"), "fg": Color("#7C2D12"), "border": Color("#D97706", 0.72)}
		"tree_emblem", "expValue":
			return {"bg": Color("#E2E8F0"), "fg": Color("#0F172A"), "border": Color("#94A3B8", 0.80)}
		_:
			return {"bg": Color("#E2E8F0"), "fg": Color("#1E293B"), "border": Color("#CBD5E1", 0.72)}

func _get_effective_token_redeem_bonus() -> int:
	var ctx := _resolve_effective_player_context()
	return int(ctx.get("token_redeem_bonus", 0))

func _get_effective_stamina_per_token(red_cfg: Dictionary) -> int:
	var base_s := maxi(1, int(red_cfg.get("staminaPerToken", 3)))
	var bonus_s := _get_effective_token_redeem_bonus()
	if bonus_s == 0 and (_compact_mode or _in_play_mode):
		var own_pas: Dictionary = _data.get("passive", {}) if typeof(_data.get("passive", null)) == TYPE_DICTIONARY else {}
		bonus_s = int(own_pas.get("tokenRedeemBonus", 0))
	return maxi(1, base_s + bonus_s)

func _append_scaled_gain_chips(chips: Array[Dictionary], sg: Dictionary) -> void:
	if sg.is_empty():
		return
	var g_amt := int(sg.get("amount", 1))
	var g_res := String(sg.get("resource", "stamina"))
	if not chips.is_empty():
		chips.append(_make_sym_chip("·"))
	if sg.has("attribute"):
		chips.append(_make_attr_chip(String(sg["attribute"]), g_amt))
	else:
		chips.append(_make_res_chip(g_res, "+" + str(g_amt)))
	chips.append(_make_sym_chip("/"))
	if sg.has("perTag"):
		chips.append(_make_tag_chip(String(sg["perTag"])))
	elif bool(sg.get("perSettledEvent", false)):
		chips.append(_make_tag_chip("event"))
	elif bool(sg.get("perOwnLitNodes", false)):
		chips.append(_make_res_chip("route", ""))
	elif bool(sg.get("perAllAutonomySeats", false)) or bool(sg.get("perOwnAutonomySeats", false)):
		chips.append(_make_res_chip("seat", ""))
	if sg.has("maxFactor") and int(sg["maxFactor"]) > 0:
		chips.append(_make_sym_chip("≤" + str(int(sg["maxFactor"]))))

func _append_passive_reward_chips(chips: Array[Dictionary], spec: Dictionary) -> void:
	if spec.is_empty():
		return
	var rg: Dictionary = spec.get("resourcesGain", {}) if typeof(spec.get("resourcesGain", null)) == TYPE_DICTIONARY else {}
	for rk in GameDBType.RES_ORDER:
		var rv := int(rg.get(rk, spec.get(rk, 0)))
		if rv > 0:
			chips.append(_make_res_chip(rk, "+" + str(rv)))
	var san_v := int(spec.get("sanityGain", spec.get("sanity", 0)))
	if san_v > 0:
		chips.append(_make_res_chip("sanity", "+" + str(san_v)))
	var bond_v := int(spec.get("bondGain", spec.get("bond", 0)))
	if bond_v > 0:
		chips.append(_make_res_chip("bond", "+" + str(bond_v)))
	var exp_v := int(spec.get("expValue", 0))
	if exp_v != 0:
		chips.append(_make_res_chip("tree_emblem", ("+" if exp_v > 0 else "") + str(exp_v), exp_v < 0, true))
	var draw_v := int(spec.get("drawCards", 0))
	if draw_v > 0:
		chips.append(_make_res_chip("card", "+" + str(draw_v)))

func _extract_effect_chips(eff: Dictionary, in_choose_branch: bool = false) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if eff.is_empty():
		return chips

	if eff.has("burstResource") and typeof(eff["burstResource"]) == TYPE_DICTIONARY:
		var br_e: Dictionary = eff["burstResource"]
		var rkey_e := String(br_e.get("resource", "hazard"))
		var min_e := int(br_e.get("min", 1))
		var max_e := int(br_e.get("max", 99))
		var rng_e := ("≥" + str(min_e)) if max_e >= 50 else (str(min_e) + "~" + str(max_e))
		chips.append(_make_res_chip(rkey_e, rng_e, true))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "×" + str(int(br_e.get("staminaPerUnit", 4)))))
		return chips

	var cost_chips: Array[Dictionary] = []
	var rsp: Dictionary = eff.get("resourcesSpend", {}) if typeof(eff.get("resourcesSpend", null)) == TYPE_DICTIONARY else {}
	for rk_sp in GameDBType.RES_ORDER:
		if rsp.has(rk_sp) and int(rsp[rk_sp]) > 0:
			cost_chips.append(_make_res_chip(rk_sp, "-" + str(int(rsp[rk_sp])), true))
	if eff.has("spendSelfTokens") and int(eff["spendSelfTokens"]) > 0:
		cost_chips.append(_make_token_chip("-" + str(int(eff["spendSelfTokens"])), true))
	if eff.has("sanitySpend") and int(eff["sanitySpend"]) > 0:
		cost_chips.append(_make_res_chip("sanity", "-" + str(int(eff["sanitySpend"])), true))
	if eff.has("bondLose") and int(eff["bondLose"]) > 0:
		cost_chips.append(_make_res_chip("bond", "-" + str(int(eff["bondLose"])), true))

	for cc in cost_chips:
		chips.append(cc)
	if in_choose_branch and not cost_chips.is_empty():
		chips.append(_make_sym_chip("➔"))

	var attrs: Dictionary = eff.get("attributes", {})
	for ak in GameDBType.ATTR_ORDER:
		if attrs.has(ak) and int(attrs[ak]) != 0:
			chips.append(_make_attr_chip(ak, int(attrs[ak])))

	if eff.has("expValue") and int(eff["expValue"]) != 0:
		var ev := int(eff["expValue"])
		chips.append(_make_res_chip("tree_emblem", ("+" if ev > 0 else "") + str(ev), ev < 0, true))

	var has_auth_and_light := int(eff.get("advanceAuthority", 0)) > 0 and int(eff.get("lightMapNodes", 0)) > 0
	if has_auth_and_light:
		chips.append(_make_res_chip("authority", "+" + str(int(eff["advanceAuthority"]))))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("route", "+" + str(int(eff["lightMapNodes"]))))
	else:
		if eff.has("advanceAuthority") and int(eff["advanceAuthority"]) > 0:
			chips.append(_make_res_chip("authority", "+" + str(int(eff["advanceAuthority"]))))

	if eff.has("advanceChaos") and int(eff["advanceChaos"]) > 0:
		chips.append(_make_res_chip("chaos", "+" + str(int(eff["advanceChaos"]))))

	if eff.has("sanityGain") and int(eff["sanityGain"]) > 0:
		chips.append(_make_res_chip("sanity", "+" + str(int(eff["sanityGain"]))))
	if eff.has("bondGain") and int(eff["bondGain"]) > 0:
		chips.append(_make_res_chip("bond", "+" + str(int(eff["bondGain"]))))

	var rg: Dictionary = eff.get("resourcesGain", {})
	for rk in GameDBType.RES_ORDER:
		if rg.has(rk) and int(rg[rk]) > 0:
			chips.append(_make_res_chip(rk, "+" + str(int(rg[rk]))))

	if not has_auth_and_light and eff.has("lightMapNodes") and int(eff["lightMapNodes"]) > 0:
		chips.append(_make_res_chip("route", "+" + str(int(eff["lightMapNodes"]))))
	if eff.has("lightOuterMapNodes") and int(eff["lightOuterMapNodes"]) > 0:
		chips.append(_make_res_chip("route", "+" + str(int(eff["lightOuterMapNodes"]))))

	if eff.has("addSelfTokens") and int(eff["addSelfTokens"]) > 0:
		chips.append(_make_token_chip("+" + str(int(eff["addSelfTokens"])), false))
	if eff.has("addAnyItemTokens") and int(eff["addAnyItemTokens"]) > 0:
		chips.append(_make_tag_chip("item"))
		chips.append(_make_token_chip("+" + str(int(eff["addAnyItemTokens"])), false))

	if eff.has("drawCards") and int(eff["drawCards"]) > 0:
		chips.append(_make_res_chip("card", "+" + str(int(eff["drawCards"]))))
	if eff.has("drawThenDiscard") and int(eff["drawThenDiscard"]) > 0:
		var dtd_e := int(eff["drawThenDiscard"])
		chips.append(_make_res_chip("card", "+" + str(dtd_e)))
		chips.append(_make_res_chip("discard", "-" + str(dtd_e), true))
	if bool(eff.get("settleOwnAutonomyBonus", false)):
		chips.append(_make_res_chip("seat", ""))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "+"))
	if eff.has("lookTopPickOne") and int(eff["lookTopPickOne"]) > 0:
		var n_pick := maxi(2, int(eff["lookTopPickOne"]))
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("card", str(n_pick)))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("card", "+1"))
	if eff.has("salvageFromDiscard") and int(eff["salvageFromDiscard"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("discard", str(int(eff["salvageFromDiscard"]))))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("card", "+1"))
	if eff.has("freeRelationCategory"):
		var rel_cat := String(eff["freeRelationCategory"])
		if rel_cat == "person_except_ye":
			chips.append(_make_res_chip("seat", "+1"))
		elif rel_cat == "place":
			chips.append(_make_res_chip("tag_place", "+1", false, true))
		else:
			chips.append(_make_res_chip("seat", "+1"))
	if eff.has("extraAutonomyLimit") and int(eff["extraAutonomyLimit"]) > 0:
		chips.append(_make_res_chip("cursor", "+" + str(int(eff["extraAutonomyLimit"]))))
	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		_append_scaled_gain_chips(chips, eff["scaledGain"] as Dictionary)
	if not in_choose_branch and eff.has("chooseOne") and typeof(eff["chooseOne"]) == TYPE_ARRAY:
		var c_opts: Array = eff["chooseOne"]
		if not chips.is_empty() and not c_opts.is_empty():
			chips.append(_make_sym_chip("·"))
		for coi in range(c_opts.size()):
			if coi > 0:
				chips.append(_make_sym_chip("/"))
			var cod: Dictionary = c_opts[coi]
			for sub_c in _extract_effect_chips(cod.get("effect", {}), true):
				chips.append(sub_c)

	return chips

func _panel_short_label(panel_id: String) -> String:
	match panel_id:
		"wooden_cabin": return "木屋"
		"sky_tree": return "天空树"
		"teacher_ye": return "叶老师"
		"nurse": return "护士"
		"liulan": return "刘岚"
		"kishimoto": return "岸本"
		"yangdai": return "杨代"
	var db := _db()
	if db != null and db.panels_by_id.has(panel_id):
		return String(db.panels_by_id[panel_id].get("name", panel_id))
	return panel_id

func _format_visit_panels_badge(panel_ids: Array, compact: bool) -> String:
	if compact:
		return "访目标"
	var names: Array[String] = []
	for pid in panel_ids:
		names.append(_panel_short_label(String(pid)))
	if names.is_empty():
		return "访目标"
	return "访" + "/".join(names)

func _append_visit_panels_icon_chips(chips: Array[Dictionary], panel_ids: Array) -> void:
	var has_person := false
	var has_place := false
	var db := _db()
	for pid_raw in panel_ids:
		var pid := String(pid_raw)
		if pid == "wooden_cabin" or pid == "sky_tree":
			has_place = true
		elif db != null and db.panels_by_id.has(pid) and String(db.panels_by_id[pid].get("category", "person")) == "place":
			has_place = true
		else:
			has_person = true
	chips.append(_make_res_chip("cursor", ""))
	if has_place and not has_person:
		chips.append(_make_tag_chip("place"))
	elif has_person and not has_place:
		chips.append(_make_tag_chip("trust"))

func _extract_passive_chips(pas: Dictionary, compact: bool = false) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if pas.is_empty():
		return chips

	if pas.has("discardStaminaBonus") and int(pas["discardStaminaBonus"]) > 0:
		var per_card_sta := 1 + int(pas["discardStaminaBonus"])
		chips.append(_make_res_chip("discard", "-1", true))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "+" + str(per_card_sta)))

	if pas.has("psyRateBonus") and int(pas["psyRateBonus"]) > 0:
		var tot_psy := 2 + int(pas["psyRateBonus"])
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("psy", "1"))
		chips.append(_make_sym_chip("="))
		chips.append(_make_res_chip("stamina", str(tot_psy)))

	if pas.has("trustRateBonus") and int(pas["trustRateBonus"]) > 0:
		var tot_tr := 3 + int(pas["trustRateBonus"])
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("trust", "1"))
		chips.append(_make_sym_chip("="))
		chips.append(_make_res_chip("stamina", str(tot_tr)))

	if pas.has("tokenRedeemBonus") and int(pas["tokenRedeemBonus"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_token_chip("1", false))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "+" + str(int(pas["tokenRedeemBonus"]))))

	if pas.has("dailyFirstItemRedeemBonus") and int(pas["dailyFirstItemRedeemBonus"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_tag_chip("item"))
		chips.append(_make_token_chip("", false))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "+" + str(int(pas["dailyFirstItemRedeemBonus"]))))

	if pas.has("globalCardDiscount") and int(pas["globalCardDiscount"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("card", ""))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_discount_chip("-" + str(int(pas["globalCardDiscount"]))))

	if pas.has("tagDiscounts") and typeof(pas["tagDiscounts"]) == TYPE_DICTIONARY:
		var td: Dictionary = pas["tagDiscounts"]
		for tk in td.keys():
			var amt := int(td[tk])
			if amt > 0:
				if not chips.is_empty():
					chips.append(_make_sym_chip("·"))
				chips.append(_make_tag_chip(String(tk)))
				chips.append(_make_sym_chip("➔"))
				chips.append(_make_discount_chip("-" + str(amt)))

	if pas.has("anyTagDiscounts") and typeof(pas["anyTagDiscounts"]) == TYPE_ARRAY:
		for item in pas["anyTagDiscounts"]:
			if typeof(item) == TYPE_DICTIONARY:
				if not chips.is_empty():
					chips.append(_make_sym_chip("·"))
				var tlist: Array = item.get("tags", [])
				var amt2 := int(item.get("amount", 0))
				for idx in range(tlist.size()):
					if idx > 0:
						chips.append(_make_sym_chip("/"))
					chips.append(_make_tag_chip(String(tlist[idx])))
				if amt2 > 0:
					chips.append(_make_sym_chip("➔"))
					chips.append(_make_discount_chip("-" + str(amt2)))

	if pas.has("standardActionDiscounts") and typeof(pas["standardActionDiscounts"]) == TYPE_DICTIONARY:
		var sd: Dictionary = pas["standardActionDiscounts"]
		var max_disc := 0
		for sk in sd.keys():
			max_disc = maxi(max_disc, int(sd[sk]))
		if max_disc > 0:
			if not chips.is_empty():
				chips.append(_make_sym_chip("·"))
			chips.append(_make_res_chip("route", ""))
			chips.append(_make_sym_chip("/"))
			chips.append(_make_res_chip("chaos", ""))
			chips.append(_make_sym_chip("➔"))
			chips.append(_make_discount_chip("-" + str(max_disc)))

	if pas.has("buildRelationTrustDiscount") and int(pas["buildRelationTrustDiscount"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("seat", "+1"))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("trust", "-" + str(int(pas["buildRelationTrustDiscount"]))))

	var has_visit_tok := pas.has("addSelfTokenOnVisitPanels") and typeof(pas["addSelfTokenOnVisitPanels"]) == TYPE_DICTIONARY
	var has_play_trig := pas.has("onPlayTagTriggers") and typeof(pas["onPlayTagTriggers"]) == TYPE_ARRAY
	var has_light_map := pas.has("onLightMapNode") and typeof(pas["onLightMapNode"]) == TYPE_DICTIONARY
	var lm_only_adds_tok := false
	if has_light_map:
		var lm_chk: Dictionary = pas["onLightMapNode"]
		lm_only_adds_tok = (
			int(lm_chk.get("addSelfTokens", 0)) > 0
			and int(lm_chk.get("staminaGain", 0)) == 0
			and PhysicalCard._parse_auto_draw_per_tokens(lm_chk, pas).x == 0
		)

	if has_visit_tok and has_light_map and lm_only_adds_tok and not has_play_trig:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		var vp_cfg_m: Dictionary = pas["addSelfTokenOnVisitPanels"]
		_append_visit_panels_icon_chips(chips, vp_cfg_m.get("panelIds", []))
		chips.append(_make_sym_chip("/"))
		chips.append(_make_res_chip("route", ""))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_token_chip("+" + str(int(vp_cfg_m.get("amount", 1))), false))
	elif has_visit_tok and has_play_trig:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		var vp_cfg0: Dictionary = pas["addSelfTokenOnVisitPanels"]
		_append_visit_panels_icon_chips(chips, vp_cfg0.get("panelIds", []))
		for trig0 in pas["onPlayTagTriggers"]:
			if typeof(trig0) == TYPE_DICTIONARY:
				var tgs0: Array = trig0.get("tags", [])
				chips.append(_make_sym_chip("/"))
				for tg_idx in range(tgs0.size()):
					if tg_idx > 0:
						chips.append(_make_sym_chip("/"))
					chips.append(_make_tag_chip(String(tgs0[tg_idx])))
		chips.append(_make_sym_chip("➔"))
		var vp_amt := int(vp_cfg0.get("amount", 1))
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
					if int(trig.get("autoChargeItemToken", 0)) > 0:
						chips.append(_make_tag_chip("item"))
						chips.append(_make_token_chip("+" + str(int(trig["autoChargeItemToken"])), false))
					var rew: Dictionary = trig.get("reward", {})
					for rk in rew.keys():
						var rv := int(rew[rk])
						if rv > 0:
							chips.append(_make_res_chip(String(rk), "+" + str(rv)))
					if int(trig.get("sanityGain", 0)) > 0:
						chips.append(_make_res_chip("sanity", "+" + str(int(trig["sanityGain"]))))
					if int(trig.get("bondGain", 0)) > 0:
						chips.append(_make_res_chip("bond", "+" + str(int(trig["bondGain"]))))
					if int(trig.get("drawCards", 0)) > 0:
						chips.append(_make_res_chip("card", "+" + str(int(trig["drawCards"]))))
					if int(trig.get("drawThenDiscard", 0)) > 0:
						var dtd_p := int(trig["drawThenDiscard"])
						chips.append(_make_res_chip("card", "+" + str(dtd_p)))
						chips.append(_make_res_chip("discard", "-" + str(dtd_p), true))
					var auto_draw := PhysicalCard._parse_auto_draw_per_tokens(trig as Dictionary, pas)
					if auto_draw.x > 0:
						chips.append(_make_sym_chip("·"))
						chips.append(_make_token_chip("", false, str(auto_draw.x)))
						chips.append(_make_sym_chip("➔"))
						chips.append(_make_res_chip("card", "+" + str(auto_draw.y)))
					if trig.has("chooseOne") and typeof(trig["chooseOne"]) == TYPE_ARRAY:
						var p_opts: Array = trig["chooseOne"]
						for poi in range(p_opts.size()):
							if poi > 0:
								chips.append(_make_sym_chip("/"))
							var pod: Dictionary = p_opts[poi]
							var poeff: Dictionary = pod.get("effect", {})
							for psc in _extract_effect_chips(poeff, true):
								chips.append(psc)
		elif pas.has("onGainBonusTagTrigger") and typeof(pas["onGainBonusTagTrigger"]) == TYPE_DICTIONARY:
			var bt: Dictionary = pas["onGainBonusTagTrigger"]
			chips.append(_make_tag_chip(String(bt.get("tag", "truth"))))
			chips.append(_make_sym_chip("➔"))
			var brew: Dictionary = bt.get("reward", {})
			for brk in brew.keys():
				chips.append(_make_res_chip(String(brk), "+" + str(int(brew[brk]))))

		if has_visit_tok:
			if not chips.is_empty():
				chips.append(_make_sym_chip("·"))
			var vp_cfg: Dictionary = pas["addSelfTokenOnVisitPanels"]
			_append_visit_panels_icon_chips(chips, vp_cfg.get("panelIds", []))
			chips.append(_make_sym_chip("➔"))
			chips.append(_make_token_chip("+" + str(int(vp_cfg.get("amount", 1))), false))

	if has_light_map and not (has_visit_tok and lm_only_adds_tok and not has_play_trig):
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		var lm_cfg: Dictionary = pas["onLightMapNode"]
		chips.append(_make_res_chip("route", ""))
		if bool(lm_cfg.get("includeOutside", false)):
			chips.append(_make_sym_chip("/"))
			chips.append(_make_tag_chip("outside"))
		chips.append(_make_sym_chip("➔"))
		if int(lm_cfg.get("staminaGain", 0)) > 0:
			chips.append(_make_res_chip("stamina", "+" + str(int(lm_cfg["staminaGain"]))))
		if int(lm_cfg.get("addSelfTokens", 0)) > 0:
			chips.append(_make_token_chip("+" + str(int(lm_cfg["addSelfTokens"])), false))
		var ad_lm := PhysicalCard._parse_auto_draw_per_tokens(lm_cfg, pas)
		if ad_lm.x > 0:
			chips.append(_make_sym_chip("·"))
			chips.append(_make_token_chip("", false, str(ad_lm.x)))
			chips.append(_make_sym_chip("➔"))
			chips.append(_make_res_chip("card", "+" + str(ad_lm.y)))

	if pas.has("onAnyItemTokenGained") and typeof(pas["onAnyItemTokenGained"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_tag_chip("item"))
		chips.append(_make_token_chip("+1", false))
		chips.append(_make_sym_chip("➔"))
		_append_passive_reward_chips(chips, pas["onAnyItemTokenGained"] as Dictionary)

	if pas.has("onBuildAutonomySeat") and typeof(pas["onBuildAutonomySeat"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("seat", "+1"))
		chips.append(_make_sym_chip("➔"))
		_append_passive_reward_chips(chips, pas["onBuildAutonomySeat"] as Dictionary)

	if pas.has("onPersonPanelTalk") and typeof(pas["onPersonPanelTalk"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("cursor", ""))
		chips.append(_make_tag_chip("trust"))
		chips.append(_make_sym_chip("➔"))
		_append_passive_reward_chips(chips, pas["onPersonPanelTalk"] as Dictionary)

	if pas.has("onPersonPanelContact") and typeof(pas["onPersonPanelContact"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("cursor", ""))
		chips.append(_make_sym_chip("/"))
		chips.append(_make_res_chip("seat", "+1"))
		chips.append(_make_sym_chip("➔"))
		_append_passive_reward_chips(chips, pas["onPersonPanelContact"] as Dictionary)

	if pas.has("autonomyCursorBonus") and int(pas["autonomyCursorBonus"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("cursor", "+" + str(int(pas["autonomyCursorBonus"]))))

	if pas.has("onTrustTalkReward") and typeof(pas["onTrustTalkReward"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		var tr_rew: Dictionary = pas["onTrustTalkReward"]
		chips.append(_make_res_chip("trust", "-3", true))
		chips.append(_make_res_chip("cursor", ""))
		chips.append(_make_sym_chip("➔"))
		for trk in tr_rew.keys():
			chips.append(_make_res_chip(String(trk), "+" + str(int(tr_rew[trk]))))

	if pas.has("nightHighSanityBonus") and typeof(pas["nightHighSanityBonus"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		var nb: Dictionary = pas["nightHighSanityBonus"]
		var m_san := int(nb.get("minSanity", 80))
		chips.append(_make_res_chip("sanity", "≥" + str(m_san)))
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
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_tag_chip("scheme"))
		chips.append(_make_sym_chip("/"))
		chips.append(_make_res_chip("chaos", "+1"))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("hazard", "+" + str(int(pas["onSchemeOrAdvanceChaosGainHazard"]))))

	if pas.has("onPlayMinCostDraw") and typeof(pas["onPlayMinCostDraw"]) == TYPE_DICTIONARY:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		var mcd: Dictionary = pas["onPlayMinCostDraw"]
		chips.append(_make_res_chip("stamina", "≥" + str(int(mcd.get("minBaseCost", 16)))))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("card", "+" + str(int(mcd.get("drawCards", 1)))))

	if pas.has("extraAutonomyLimit") and int(pas["extraAutonomyLimit"]) > 0:
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("cursor", "+" + str(int(pas["extraAutonomyLimit"]))))

	if bool(pas.get("allowDuplicateAutonomySeat", false)):
		if not chips.is_empty():
			chips.append(_make_sym_chip("·"))
		chips.append(_make_res_chip("seat", "≤2"))

	return chips

func _extract_action_chips(act: Dictionary, compact: bool = false) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if act.is_empty():
		return chips

	if act.has("burstResource") and typeof(act["burstResource"]) == TYPE_DICTIONARY:
		var br: Dictionary = act["burstResource"]
		var rkey := String(br.get("resource", "hazard"))
		var rng_txt := str(int(br.get("min", 2))) + "~" + str(int(br.get("max", 7)))
		chips.append(_make_res_chip(rkey, rng_txt, true))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("stamina", "×" + str(int(br.get("staminaPerUnit", 3)))))
		return chips

	var left_chips: Array[Dictionary] = []
	var sp: Dictionary = act.get("resourcesSpend", {})
	for rk in GameDBType.RES_ORDER:
		if sp.has(rk) and int(sp[rk]) > 0:
			left_chips.append(_make_res_chip(rk, "-" + str(int(sp[rk])), true))
	if act.has("spendSelfTokens") and int(act["spendSelfTokens"]) > 0:
		left_chips.append(_make_token_chip("-" + str(int(act["spendSelfTokens"])), true))
	if act.has("sanitySpend") and int(act["sanitySpend"]) > 0:
		left_chips.append(_make_res_chip("sanity", "-" + str(int(act["sanitySpend"])), true))
	if act.has("bondLose") and int(act["bondLose"]) > 0:
		left_chips.append(_make_res_chip("bond", "-" + str(int(act["bondLose"])), true))

	for lc in left_chips:
		chips.append(lc)
	if not left_chips.is_empty():
		chips.append(_make_sym_chip("➔"))

	if act.has("advanceAuthority") and int(act["advanceAuthority"]) > 0:
		chips.append(_make_res_chip("authority", "+" + str(int(act["advanceAuthority"]))))
	if act.has("advanceChaos") and int(act["advanceChaos"]) > 0:
		chips.append(_make_res_chip("chaos", "+" + str(int(act["advanceChaos"]))))
	if act.has("lightMapNodes") and int(act["lightMapNodes"]) > 0:
		chips.append(_make_res_chip("route", "+" + str(int(act["lightMapNodes"]))))
	if act.has("lightOuterMapNodes") and int(act["lightOuterMapNodes"]) > 0:
		chips.append(_make_res_chip("route", "+" + str(int(act["lightOuterMapNodes"]))))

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
	if act.has("addAnyItemTokens") and int(act["addAnyItemTokens"]) > 0:
		chips.append(_make_tag_chip("item"))
		chips.append(_make_token_chip("+" + str(int(act["addAnyItemTokens"])), false))
	if act.has("drawCards") and int(act["drawCards"]) > 0:
		chips.append(_make_res_chip("card", "+" + str(int(act["drawCards"]))))
	if act.has("lookTopPickOne") and int(act["lookTopPickOne"]) > 0:
		var look_n := maxi(2, int(act["lookTopPickOne"]))
		chips.append(_make_res_chip("card", str(look_n)))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("card", "+1"))
	if act.has("salvageFromDiscard") and int(act["salvageFromDiscard"]) > 0:
		chips.append(_make_res_chip("discard", str(int(act["salvageFromDiscard"]))))
		chips.append(_make_sym_chip("➔"))
		chips.append(_make_res_chip("card", "+1"))
	if act.has("scaledGain") and typeof(act["scaledGain"]) == TYPE_DICTIONARY:
		_append_scaled_gain_chips(chips, act["scaledGain"] as Dictionary)

	if act.has("chooseOne") and typeof(act["chooseOne"]) == TYPE_ARRAY:
		var opts: Array = act["chooseOne"]
		for oi in range(opts.size()):
			if oi > 0:
				chips.append(_make_sym_chip("/"))
			var od: Dictionary = opts[oi]
			var oeff: Dictionary = od.get("effect", {})
			var sub := _extract_effect_chips(oeff, true)
			for sc in sub:
				chips.append(sc)

	return chips

func _extract_redeem_chips(red_cfg: Dictionary) -> Array[Dictionary]:
	var min_t := maxi(1, int(red_cfg.get("minTokens", 2)))
	var per_s := _get_effective_stamina_per_token(red_cfg)
	var chips: Array[Dictionary] = []
	chips.append(_make_token_chip("≥" + str(min_t), false))
	chips.append(_make_sym_chip("➔"))
	chips.append(_make_res_chip("stamina", "+" + str(per_s)))
	chips.append(_make_sym_chip("/"))
	chips.append(_make_token_chip("", false))
	return chips

func _extract_vp_chips(vp_dict: Dictionary, include_fixed: bool = false) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if vp_dict.is_empty():
		return chips
	var has_dyn := PhysicalCard._has_dynamic_vp(vp_dict)
	var base_mult := maxi(1, int(vp_dict.get("multiplier", 1)))
	if has_dyn and int(vp_dict.get("fixed", 0)) != 0:
		var fv := int(vp_dict["fixed"])
		chips.append(_make_res_chip("karma", ("+" if fv > 0 else "") + str(fv), fv < 0))
		chips.append(_make_sym_chip("·"))

	var dyn_clauses: Array = []
	if vp_dict.has("perTag"):
		var tag_k := "bond"
		var per_n := 1
		var mul_t := base_mult
		if typeof(vp_dict["perTag"]) == TYPE_DICTIONARY:
			var pt: Dictionary = vp_dict["perTag"]
			tag_k = String(pt.get("tag", "bond"))
			per_n = maxi(1, int(pt.get("per", pt.get("count", 1))))
			mul_t = maxi(1, int(pt.get("multiplier", pt.get("vp", base_mult))))
		else:
			tag_k = String(vp_dict["perTag"])
		var c_tag: Array[Dictionary] = [_make_res_chip("karma", str(mul_t)), _make_sym_chip("/")]
		if per_n > 1:
			c_tag.append({"kind": "tag_math", "tag": tag_k, "prefix": str(per_n), "text": ""})
		else:
			c_tag.append(_make_tag_chip(tag_k))
		dyn_clauses.append(c_tag)

	if vp_dict.has("perSelfToken"):
		var rt_tok := PhysicalCard._parse_vp_rate(vp_dict["perSelfToken"], base_mult)
		var c_tok: Array[Dictionary] = [
			_make_res_chip("karma", str(rt_tok.y)),
			_make_sym_chip("/"),
			_make_token_chip("", false, str(rt_tok.x) if rt_tok.x > 1 else "")
		]
		dyn_clauses.append(c_tok)

	if vp_dict.has("perBond"):
		var rt_b := PhysicalCard._parse_vp_rate(vp_dict["perBond"], base_mult)
		var c_b: Array[Dictionary] = [
			_make_res_chip("karma", str(rt_b.y)),
			_make_sym_chip("/"),
			_make_res_chip("bond", str(rt_b.x))
		]
		dyn_clauses.append(c_b)

	if vp_dict.has("perSanity"):
		var rt_s := PhysicalCard._parse_vp_rate(vp_dict["perSanity"], base_mult)
		var c_s: Array[Dictionary] = [
			_make_res_chip("karma", str(rt_s.y)),
			_make_sym_chip("/"),
			_make_res_chip("sanity", str(rt_s.x) if rt_s.x > 1 else "")
		]
		dyn_clauses.append(c_s)

	if vp_dict.has("perSettledEvent"):
		var rt_ev := PhysicalCard._parse_vp_rate(vp_dict["perSettledEvent"], base_mult)
		var c_ev: Array[Dictionary] = [_make_res_chip("karma", str(rt_ev.y)), _make_sym_chip("/")]
		if rt_ev.x > 1:
			c_ev.append({"kind": "tag_math", "tag": "event", "prefix": str(rt_ev.x), "text": ""})
		else:
			c_ev.append(_make_tag_chip("event"))
		dyn_clauses.append(c_ev)

	if vp_dict.has("perAllAutonomySeats"):
		var rt_as := PhysicalCard._parse_vp_rate(vp_dict["perAllAutonomySeats"], base_mult)
		var c_as: Array[Dictionary] = [
			_make_res_chip("karma", str(rt_as.y)),
			_make_sym_chip("/"),
			_make_res_chip("seat", str(rt_as.x) if rt_as.x > 1 else "")
		]
		dyn_clauses.append(c_as)

	if vp_dict.has("perOwnAutonomySeats"):
		var rt_os := PhysicalCard._parse_vp_rate(vp_dict["perOwnAutonomySeats"], base_mult)
		var c_os: Array[Dictionary] = [
			_make_res_chip("karma", str(rt_os.y)),
			_make_sym_chip("/"),
			_make_res_chip("seat", str(rt_os.x) if rt_os.x > 1 else "")
		]
		dyn_clauses.append(c_os)

	for ci in range(dyn_clauses.size()):
		if ci > 0:
			chips.append(_make_sym_chip("+"))
		for sub_ch in dyn_clauses[ci]:
			chips.append(sub_ch as Dictionary)

	if not has_dyn and include_fixed and vp_dict.has("fixed") and int(vp_dict["fixed"]) != 0:
		var fv2 := int(vp_dict["fixed"])
		chips.append(_make_res_chip("karma", ("+" if fv2 > 0 else "") + str(fv2), fv2 < 0))

	var max_vp := int(vp_dict.get("maxTotal", 0))
	if has_dyn and max_vp > 0:
		chips.append(_make_sym_chip("≤" + str(max_vp)))
	return chips

func _measure_chip_width(chip: Dictionary, chip_h: float) -> float:
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var bold_fnt: Font = _db().font_bold if _db().font_bold != null else fnt
	var fsz := _chip_font_size(chip_h)
	var kind := String(chip["kind"])
	var txt := String(chip.get("text", ""))
	var pref := String(chip.get("prefix", ""))
	var tw := 0.0
	if fnt != null and txt != "":
		tw = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var pw := 0.0
	if fnt != null and pref != "":
		pw = fnt.get_string_size(pref, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + 2.5

	match kind:
		"attr":
			return maxf(40.0, chip_h - 1.5 + tw + 11.0)
		"res":
			if txt == "":
				return chip_h + 4.0
			return maxf(34.0, chip_h - 2.5 + tw + 10.0)
		"token_box":
			if txt == "":
				return pw + chip_h + 2.5
			return maxf(34.0, pw + chip_h - 2.5 + tw + 10.5)
		"discount":
			return maxf(38.0, chip_h - 1.5 + tw + 10.0)
		"tag":
			return chip_h + 1.0
		"other_tags":
			var tgs: Array = chip.get("tags", [])
			var lbl_sz := 11 if chip_h >= 20.0 else 10
			var lw := bold_fnt.get_string_size("其他", HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_sz).x if bold_fnt != null else 22.0
			var ic_sz := chip_h - 3.6
			var icons_w := float(tgs.size()) * ic_sz + float(maxi(0, tgs.size() - 1)) * 7.5
			return lw + icons_w + 11.0
		"pill_badge":
			var p_fsz := 12 if chip_h >= 21.0 else (11 if chip_h >= 18.5 else 10)
			var b_tw := bold_fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fsz).x if bold_fnt != null else 36.0
			return b_tw + 12.0
		"tag_math":
			return pw + chip_h + (tw + 4.5 if txt != "" else 2.0)
		"sym":
			return 14.5 if txt == "➔" else maxf(8.0, tw + 3.5)
	return 32.0

func _chip_font_size(chip_h: float) -> int:
	if chip_h >= 25.5:
		return 16
	if chip_h >= 22.5:
		return 14
	if chip_h >= 19.5:
		return 13
	return 12

func _pack_chips_into_rows(chips: Array[Dictionary], max_w: float, chip_h: float) -> Array:
	var rows: Array = []
	if chips.is_empty():
		return rows
	var cur_row: Array[Dictionary] = []
	var cur_w := 0.0
	var gap := 4.5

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

func _extract_req_chips(req: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if req.is_empty():
		return chips
	if req.has("minTruth") and int(req["minTruth"]) > 0:
		chips.append({"kind": "tag_math", "tag": "truth", "text": "≥" + str(int(req["minTruth"]))})
	if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
		var mt: Dictionary = req["minTag"]
		chips.append({"kind": "tag_math", "tag": String(mt.get("tag", "bond")), "text": "≥" + str(int(mt.get("count", 1)))})
	if req.has("minAuthority") and int(req["minAuthority"]) > 0:
		chips.append(_make_res_chip("authority", "≥" + str(int(req["minAuthority"]))))
	if req.has("maxAuthority"):
		chips.append(_make_res_chip("authority", "≤" + str(int(req["maxAuthority"]))))
	if req.has("minRoute") and int(req["minRoute"]) > 0:
		chips.append(_make_res_chip("route", "≥" + str(int(req["minRoute"]))))
	if req.has("minOwnLitNodes") and int(req["minOwnLitNodes"]) > 0:
		chips.append(_make_res_chip("route", "≥" + str(int(req["minOwnLitNodes"]))))
	if req.has("minChaos") and int(req["minChaos"]) > 0:
		chips.append(_make_res_chip("chaos", "≥" + str(int(req["minChaos"]))))
	if req.has("maxChaos"):
		chips.append(_make_res_chip("chaos", "≤" + str(int(req["maxChaos"]))))
	if req.has("minBond") and int(req["minBond"]) > 0:
		chips.append(_make_res_chip("bond", "≥" + str(int(req["minBond"]))))
	if req.has("maxBond"):
		chips.append(_make_res_chip("bond", "≤" + str(int(req["maxBond"]))))
	if req.has("minSanity") and int(req["minSanity"]) > 0:
		chips.append(_make_res_chip("sanity", "≥" + str(int(req["minSanity"]))))
	if req.has("maxSanity"):
		chips.append(_make_res_chip("sanity", "≤" + str(int(req["maxSanity"]))))
	if req.has("minPersonRelations") and int(req["minPersonRelations"]) > 0:
		chips.append(_make_res_chip("seat", "≥" + str(int(req["minPersonRelations"]))))
	if req.has("minResource") and typeof(req["minResource"]) == TYPE_DICTIONARY:
		var mr: Dictionary = req["minResource"]
		chips.append(_make_res_chip(String(mr.get("resource", "hazard")), "≥" + str(int(mr.get("count", 1)))))
	return chips

static func _clean_text_static(raw: String) -> String:
	return raw.replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，").strip_edges()

static func _normalize_karma_terms_static(txt: String) -> String:
	var s := PhysicalCard._clean_text_static(txt)
	if s.begins_with("固定 ") and s.ends_with(" 分"):
		return s.substr(0, s.length() - 1) + "点因果力"
	for n in range(1, 13):
		s = s.replace("最高 %d 分" % n, "最高 %d 点因果力" % n)
		s = s.replace("上限 %d 分" % n, "上限 %d 点因果力" % n)
		s = s.replace("得 %d 分" % n, "得 %d 点因果力" % n)
		s = s.replace("获得 %d 分" % n, "获得 %d 点因果力" % n)
		s = s.replace("扣除 %d 分" % n, "扣除 %d 点因果力" % n)
	return s

func _normalize_karma_terms(txt: String) -> String:
	return PhysicalCard._normalize_karma_terms_static(txt)

func _concise_immediate_note(_eff: Dictionary, _raw_txt: String) -> String:
	return ""

func _concise_action_note(_act: Dictionary) -> String:
	return ""

func _concise_passive_note(_pas: Dictionary, _raw_txt: String, _is_role: bool) -> String:
	return ""

# ==================== 文本与大图标减负预排版 ====================

static func _is_ascii_digit_char(ch: String) -> bool:
	if ch.is_empty():
		return false
	var code := ch.unicode_at(0)
	return code >= 48 and code <= 57


static func bind_cjk_punctuation_static(txt: String) -> String:
	var wj := String.chr(0x2060)
	var nbsp := String.chr(0x00A0)
	var raw := txt.strip_edges().replace(wj, "")
	if raw.is_empty():
		return ""
	var lines := raw.split("\n")
	var out_lines: Array[String] = []
	var close_marks: Array[String] = ["」", "』", "”", "）", "》", "】", "。", String.chr(0xFF01), "？", "、", "，"]
	var open_marks: Array[String] = ["「", "『", "“", "《", "【"]
	var unit_words: Array[String] = ["点", "格", "枚", "张", "次", "天"]
	var rx_ratio_spaced := RegEx.create_from_string("(\\d)\\s+比\\s+(\\d)")
	var rx_ratio_tight := RegEx.create_from_string("(\\d)比(\\d)")
	for line in lines:
		var s := line.strip_edges()
		if rx_ratio_spaced != null:
			s = rx_ratio_spaced.sub(s, "$1" + nbsp + wj + "比" + wj + nbsp + "$2", true)
		if rx_ratio_tight != null:
			s = rx_ratio_tight.sub(s, "$1" + wj + "比" + wj + "$2", true)
		for uw: String in unit_words:
			var pat: String = " " + uw
			var search_from := 0
			while true:
				var idx := s.find(pat, search_from)
				if idx < 0:
					break
				if idx > 0 and PhysicalCard._is_ascii_digit_char(s.substr(idx - 1, 1)):
					var repl: String = nbsp + wj + uw
					s = s.substr(0, idx) + repl + s.substr(idx + pat.length())
					search_from = idx + repl.length()
				else:
					search_from = idx + pat.length()
		for cm in close_marks:
			s = s.replace(cm, wj + cm)
		for om in open_marks:
			s = s.replace(om, om + wj)
		out_lines.append(s)
	return "\n".join(out_lines)

func _bind_cjk_punctuation(txt: String) -> String:
	return PhysicalCard.bind_cjk_punctuation_static(txt)

static func _enrich_boundary_detail_text_static(raw_line: String, eff_or_act: Dictionary, _pas: Dictionary = {}) -> String:
	var s := PhysicalCard._clean_text_static(raw_line)
	var b_lose := int(eff_or_act.get("bondLose", 0))
	if b_lose > 0 and s.find("照常生效") < 0:
		var target_phrase := "扣减 %d 点羁绊" % b_lose
		if s.find(target_phrase) >= 0:
			s = s.replace(target_phrase, target_phrase + "，羁绊不足时降到 0 照常生效")
		else:
			s += "，羁绊不足时降到 0 照常生效"
	return s

func _enrich_boundary_detail_text(raw_line: String, eff_or_act: Dictionary, pas: Dictionary = {}) -> String:
	return PhysicalCard._enrich_boundary_detail_text_static(raw_line, eff_or_act, pas)

static func _resolve_db_static() -> GameDBType:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameDB") as GameDBType
	return null

static func _synthesize_effect_fallback_text_static(eff: Dictionary, db: GameDBType) -> String:
	if eff.is_empty():
		return ""
	if eff.has("burstResource") and typeof(eff["burstResource"]) == TYPE_DICTIONARY:
		var br: Dictionary = eff["burstResource"]
		var rkey := String(br.get("resource", "hazard"))
		var rlbl := db.res_label(rkey) if db != null else rkey
		var min_u := int(br.get("min", 2))
		var max_u := int(br.get("max", 7))
		var per_u := int(br.get("staminaPerUnit", 3))
		return "消耗 %d 至 %d 点%s，每点换 %d 点体力" % [min_u, max_u, rlbl, per_u]

	var parts: Array[String] = []
	var sp: Dictionary = eff.get("resourcesSpend", {})
	for rk_s in GameDBType.RES_ORDER:
		if sp.has(rk_s) and int(sp[rk_s]) > 0:
			var slbl := db.res_label(rk_s) if db != null else rk_s
			parts.append("消耗 %d 点%s" % [int(sp[rk_s]), slbl])
	if int(eff.get("spendSelfTokens", 0)) > 0:
		parts.append("移除本牌 %d 枚标记" % int(eff["spendSelfTokens"]))
	if int(eff.get("sanitySpend", 0)) > 0:
		parts.append("消耗 %d 点理智" % int(eff["sanitySpend"]))
	if int(eff.get("bondLose", 0)) > 0:
		parts.append("扣减 %d 点羁绊" % int(eff["bondLose"]))

	var attrs: Dictionary = eff.get("attributes", {})
	for ak in GameDBType.ATTR_ORDER:
		var av := int(attrs.get(ak, 0))
		if av != 0:
			var albl := db.attr_label(ak) if db != null else ak
			parts.append("%s %s%d" % [albl, "+" if av > 0 else "", av])
	if int(eff.get("expValue", 0)) != 0:
		var ev := int(eff["expValue"])
		parts.append("实验值 %s%d" % ["+" if ev > 0 else "", ev])
	if int(eff.get("advanceAuthority", 0)) > 0:
		parts.append("推进权限 +%d" % int(eff["advanceAuthority"]))
	if int(eff.get("advanceChaos", 0)) > 0:
		parts.append("推进混乱 +%d" % int(eff["advanceChaos"]))
	if int(eff.get("sanityGain", 0)) > 0:
		parts.append("恢复 %d 点理智" % int(eff["sanityGain"]))
	if int(eff.get("bondGain", 0)) > 0:
		parts.append("获得 %d 点羁绊" % int(eff["bondGain"]))

	var rg: Dictionary = eff.get("resourcesGain", {})
	for rk_g in GameDBType.RES_ORDER:
		if rg.has(rk_g) and int(rg[rk_g]) > 0:
			var glbl := db.res_label(rk_g) if db != null else rk_g
			parts.append("获得 %d 点%s" % [int(rg[rk_g]), glbl])

	if int(eff.get("lightMapNodes", 0)) > 0:
		parts.append("点亮 %d 处相邻房间" % int(eff["lightMapNodes"]))
	if int(eff.get("lightOuterMapNodes", 0)) > 0:
		parts.append("点亮 %d 处外环房间" % int(eff["lightOuterMapNodes"]))
	if int(eff.get("addSelfTokens", 0)) > 0:
		parts.append("在本牌上放置 %d 枚标记" % int(eff["addSelfTokens"]))
	if int(eff.get("addAnyItemTokens", 0)) > 0:
		parts.append("在任一在场物品牌上放置 %d 枚标记" % int(eff["addAnyItemTokens"]))
	if int(eff.get("drawCards", 0)) > 0:
		parts.append("摸 %d 张牌" % int(eff["drawCards"]))
	if int(eff.get("lookTopPickOne", 0)) > 0:
		parts.append("查看牌库顶 %d 张牌并选 1 张加入手牌" % int(eff["lookTopPickOne"]))
	if int(eff.get("salvageFromDiscard", 0)) > 0:
		parts.append("从弃牌堆查看 %d 张牌并选 1 张收回手牌" % int(eff["salvageFromDiscard"]))
	if eff.has("freeRelationCategory"):
		var fcat := String(eff["freeRelationCategory"])
		if fcat == "person_except_ye":
			parts.append("免费与 1 名除叶老师外的人物打好关系")
		elif fcat == "place":
			parts.append("免费获取 1 处地点标记")
		else:
			parts.append("免费与 1 名人物打好关系")
	if int(eff.get("extraAutonomyLimit", 0)) > 0:
		parts.append("今日额外获得 %d 次自主行动次数" % int(eff["extraAutonomyLimit"]))
	if eff.has("scaledGain") and typeof(eff["scaledGain"]) == TYPE_DICTIONARY:
		var sg: Dictionary = eff["scaledGain"]
		var gr := String(sg.get("resource", "stamina"))
		var gr_lbl := db.res_label(gr) if db != null else gr
		var g_amt := int(sg.get("amount", 1))
		var out_phrase := "%d 点%s" % [g_amt, gr_lbl]
		if sg.has("attribute"):
			var ak_s := String(sg["attribute"])
			var al_s := db.attr_label(ak_s) if db != null else ak_s
			out_phrase = "%d 点%s属性" % [g_amt, al_s]
		var cap_txt := ("最多计 %d" % int(sg["maxFactor"])) if int(sg.get("maxFactor", 0)) > 0 else ""
		if sg.has("perTag"):
			var tk := String(sg["perTag"])
			var t_lbl := db.tag_label(tk) if db != null else tk
			parts.append("每有 1 枚%s标志%s获得 %s" % [t_lbl, cap_txt, out_phrase])
		elif bool(sg.get("perSettledEvent", false)):
			parts.append("每有 1 张已结算事件牌%s获得 %s" % [cap_txt, out_phrase])
		elif bool(sg.get("perOwnLitNodes", false)):
			parts.append("每已点亮 1 处室内房间或院外坐标%s获得 %s" % [cap_txt, out_phrase])
		elif bool(sg.get("perAllAutonomySeats", false)):
			parts.append("全场每有 1 枚外围常驻标记%s获得 %s" % [cap_txt, out_phrase])
		elif bool(sg.get("perOwnAutonomySeats", false)):
			parts.append("每拥有 1 枚本人外围常驻标记%s获得 %s" % [cap_txt, out_phrase])
	if eff.has("chooseOne") and typeof(eff["chooseOne"]) == TYPE_ARRAY:
		var opt_strs: Array[String] = []
		for opt in eff["chooseOne"]:
			if typeof(opt) == TYPE_DICTIONARY:
				var od: Dictionary = opt
				var sub_txt := PhysicalCard._clean_text_static(String(od.get("label", "")))
				if sub_txt == "":
					sub_txt = PhysicalCard._synthesize_effect_fallback_text_static(od.get("effect", {}), db)
				if sub_txt != "":
					opt_strs.append(sub_txt)
		if not opt_strs.is_empty():
			parts.append("择一执行：" + "，或".join(opt_strs))

	return "，".join(parts)

static func _synthesize_passive_fallback_text_static(pas_d: Dictionary, cid: String, db: GameDBType) -> String:
	if pas_d.is_empty():
		return ""
	if cid == "C177" or int(pas_d.get("discardStaminaBonus", 0)) > 0:
		var per_sta := 1 + maxi(1, int(pas_d.get("discardStaminaBonus", 1)))
		return "被动：执行舍弃时，每弃 1 张手牌共换 %d 体力" % per_sta

	var parts: Array[String] = []
	if int(pas_d.get("globalCardDiscount", 0)) > 0:
		parts.append("打出所有卡牌少花 %d 点体力" % int(pas_d["globalCardDiscount"]))
	if int(pas_d.get("psyRateBonus", 0)) > 0:
		parts.append("每点异能抵扣体力提升至 %d 点" % (2 + int(pas_d["psyRateBonus"])))
	if int(pas_d.get("trustRateBonus", 0)) > 0:
		parts.append("每点信任抵扣体力提升至 %d 点" % (3 + int(pas_d["trustRateBonus"])))
	if pas_d.has("tagDiscounts") and typeof(pas_d["tagDiscounts"]) == TYPE_DICTIONARY:
		var td: Dictionary = pas_d["tagDiscounts"]
		for tk in td.keys():
			if int(td[tk]) > 0:
				var tlbl := db.tag_label(String(tk)) if db != null else String(tk)
				parts.append("打出含%s标志的牌少花 %d 点体力" % [tlbl, int(td[tk])])
	if pas_d.has("anyTagDiscounts") and typeof(pas_d["anyTagDiscounts"]) == TYPE_ARRAY:
		for item in pas_d["anyTagDiscounts"]:
			if typeof(item) == TYPE_DICTIONARY:
				var tnames: Array[String] = []
				for tk2 in (item as Dictionary).get("tags", []):
					tnames.append(db.tag_label(String(tk2)) if db != null else String(tk2))
				var amt := int((item as Dictionary).get("amount", 0))
				if not tnames.is_empty() and amt > 0:
					parts.append("打出含%s标志的牌少花 %d 点体力" % ["或".join(tnames), amt])
	if pas_d.has("onPlayTagTriggers") and typeof(pas_d["onPlayTagTriggers"]) == TYPE_ARRAY:
		for trig in pas_d["onPlayTagTriggers"]:
			if typeof(trig) == TYPE_DICTIONARY:
				var td2: Dictionary = trig
				var tnames2: Array[String] = []
				for tk3 in td2.get("tags", []):
					tnames2.append(db.tag_label(String(tk3)) if db != null else String(tk3))
				var other_prefix := "" if bool(td2.get("includeSelf", false)) else "其他"
				var seg := "每当你打出 1 张%s含%s标志的牌时" % [other_prefix, "或".join(tnames2)]
				var eff_parts: Array[String] = []
				if int(td2.get("addSelfTokens", 0)) > 0:
					eff_parts.append("在本牌上放置 %d 枚标记" % int(td2["addSelfTokens"]))
				if int(td2.get("autoChargeItemToken", 0)) > 0:
					eff_parts.append("自动为场上标记最少的物品牌放 %d 枚标记" % int(td2["autoChargeItemToken"]))
				var ad_pair := PhysicalCard._parse_auto_draw_per_tokens(td2, pas_d)
				if ad_pair.x > 0:
					eff_parts.append("满 %d 枚标记时自动移去并摸 %d 张牌" % [ad_pair.x, ad_pair.y])
				var rew: Dictionary = td2.get("reward", {})
				for rk in rew.keys():
					if int(rew[rk]) > 0:
						var rlbl := db.res_label(String(rk)) if db != null else String(rk)
						eff_parts.append("获得 %d 点%s" % [int(rew[rk]), rlbl])
				if int(td2.get("sanityGain", 0)) > 0:
					eff_parts.append("回复 %d 点理智" % int(td2["sanityGain"]))
				if int(td2.get("bondGain", 0)) > 0:
					eff_parts.append("提升 %d 点羁绊" % int(td2["bondGain"]))
				if not eff_parts.is_empty():
					parts.append(seg + "，" + "，".join(eff_parts))
	if int(pas_d.get("tokenRedeemBonus", 0)) > 0:
		parts.append("所有物品牌兑现标记时每枚额外换 %d 点体力" % int(pas_d["tokenRedeemBonus"]))
	if int(pas_d.get("dailyFirstItemRedeemBonus", 0)) > 0:
		parts.append("每张物品牌每天首次兑现标记时额外获得 %d 点体力" % int(pas_d["dailyFirstItemRedeemBonus"]))
	if pas_d.has("onAnyItemTokenGained"):
		parts.append("每当你的在场物品牌获得专属标记时获得额外资源")
	if pas_d.has("onBuildAutonomySeat"):
		parts.append("每当你放置外围常驻标记时获得额外奖励")
	if pas_d.has("onPersonPanelTalk"):
		parts.append("每当你与话事人交谈时获得额外奖励")
	if pas_d.has("onPersonPanelContact"):
		parts.append("每当你与话事人交谈或打好关系时获得额外奖励")
	if int(pas_d.get("autonomyCursorBonus", 0)) > 0:
		parts.append("拜访人物或地点时游标右移 %d 格" % int(pas_d["autonomyCursorBonus"]))
	if int(pas_d.get("extraAutonomyLimit", 0)) > 0:
		parts.append("每日自主行动次数上限 +%d" % int(pas_d["extraAutonomyLimit"]))
	if pas_d.is_empty() or parts.is_empty():
		return ""
	return "被动：" + "，".join(parts)

static func _synthesize_vp_fallback_text_static(vp_d: Dictionary, db: GameDBType) -> String:
	if vp_d.is_empty():
		return ""
	var has_dyn := PhysicalCard._has_dynamic_vp(vp_d)
	var fv := int(vp_d.get("fixed", 0))
	if not has_dyn:
		if fv > 0:
			return "终局固定获得 %d 点因果力" % fv
		if fv < 0:
			return "终局固定扣除 %d 点因果力" % absi(fv)
		return ""

	var clauses: Array[String] = []
	var base_mult := maxi(1, int(vp_d.get("multiplier", 1)))
	if fv > 0:
		clauses.append("终局固定获得 %d 点因果力" % fv)
	elif fv < 0:
		clauses.append("终局固定扣除 %d 点因果力" % absi(fv))

	if vp_d.has("perTag"):
		var tag_k := "bond"
		var per_n := 1
		var mul_t := base_mult
		if typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
			var pt: Dictionary = vp_d["perTag"]
			tag_k = String(pt.get("tag", "bond"))
			per_n = maxi(1, int(pt.get("per", pt.get("count", 1))))
			mul_t = maxi(1, int(pt.get("multiplier", pt.get("vp", base_mult))))
		else:
			tag_k = String(vp_d["perTag"])
		var tlbl := db.tag_label(tag_k) if db != null else tag_k
		clauses.append("每有 %d 枚%s标志获得 %d 点因果力" % [per_n, tlbl, mul_t])

	if vp_d.has("perSelfToken"):
		var rt_tok := PhysicalCard._parse_vp_rate(vp_d["perSelfToken"], base_mult)
		clauses.append("本牌上每有 %d 枚标记获得 %d 点因果力" % [rt_tok.x, rt_tok.y])

	if vp_d.has("perBond"):
		var rt_b := PhysicalCard._parse_vp_rate(vp_d["perBond"], base_mult)
		clauses.append("每有 %d 点羁绊获得 %d 点因果力" % [rt_b.x, rt_b.y])

	if vp_d.has("perSanity"):
		var rt_s := PhysicalCard._parse_vp_rate(vp_d["perSanity"], base_mult)
		clauses.append("每有 %d 点理智获得 %d 点因果力" % [rt_s.x, rt_s.y])

	if vp_d.has("perSettledEvent"):
		var rt_ev := PhysicalCard._parse_vp_rate(vp_d["perSettledEvent"], base_mult)
		clauses.append("个人红牌区每有 %d 张已结算事件红牌获得 %d 点因果力" % [rt_ev.x, rt_ev.y])

	if vp_d.has("perAllAutonomySeats"):
		var rt_as := PhysicalCard._parse_vp_rate(vp_d["perAllAutonomySeats"], base_mult)
		clauses.append("全场自主面板每有 %d 处常驻席位获得 %d 点因果力" % [rt_as.x, rt_as.y])

	if vp_d.has("perOwnAutonomySeats"):
		var rt_os := PhysicalCard._parse_vp_rate(vp_d["perOwnAutonomySeats"], base_mult)
		clauses.append("自己每在自主面板占有 %d 处常驻席位获得 %d 点因果力" % [rt_os.x, rt_os.y])

	var max_tot := int(vp_d.get("maxTotal", 0))
	if max_tot > 0:
		clauses.append("最多获得 %d 点因果力" % max_tot)
	return "，".join(clauses)

static func _format_tag_names_list_static(tags: Array, db: GameDBType, skip_event: bool = false) -> Array[String]:
	var names: Array[String] = []
	var counts: Dictionary = {}
	var order: Array[String] = []
	for t in tags:
		var tk := String(t)
		if skip_event and tk == "event":
			continue
		if not counts.has(tk):
			counts[tk] = 0
			order.append(tk)
		counts[tk] = int(counts[tk]) + 1
	for tk2 in order:
		var lbl := db.tag_label(tk2) if db != null else tk2
		var cnt := int(counts[tk2])
		names.append(("%s×%d" % [lbl, cnt]) if cnt > 1 else lbl)
	return names

static func _resolve_accent_for_spec_static(kind: String, ctype: String, cid: String) -> Color:
	if kind == "role" or ctype == "role":
		var liv := GameDBType.get_role_livery(cid)
		return liv["primary"] as Color
	if kind == "talent" or ctype == "talent":
		return GameDBType.COL_PSY
	match ctype:
		"green":
			return GameDBType.COL_GREEN_CARD
		"blue":
			return Color("#2B5482")
		"red":
			return GameDBType.COL_RED_CARD
	return GameDBType.COL_SLATE_MID

static func build_hover_detail_spec_for_data(kind: String, data_dict: Dictionary, state_opts: Dictionary = {}) -> Dictionary:
	var db: GameDBType = state_opts.get("db", null) as GameDBType
	if db == null:
		db = PhysicalCard._resolve_db_static()

	var norm_kind := kind if kind != "" else "card"
	var d := data_dict.duplicate(false)
	var item_id := String(d.get("id", ""))
	if d.size() <= 2 and item_id != "" and db != null:
		if norm_kind == "role" and db.roles_by_id.has(item_id):
			var base_r: Dictionary = db.roles_by_id[item_id].duplicate(false)
			for k in d.keys():
				base_r[k] = d[k]
			d = base_r
		elif norm_kind == "talent" and db.talents_by_id.has(item_id):
			var base_t: Dictionary = db.talents_by_id[item_id].duplicate(false)
			for k2 in d.keys():
				base_t[k2] = d[k2]
			d = base_t
		elif norm_kind == "card" and db.cards_by_id.has(item_id):
			var base_c: Dictionary = db.cards_by_id[item_id].duplicate(false)
			for k3 in d.keys():
				base_c[k3] = d[k3]
			d = base_c

	item_id = String(d.get("id", item_id))
	var ctype := norm_kind if (norm_kind == "role" or norm_kind == "talent") else String(d.get("type", "green"))
	var title_str := PhysicalCard._clean_text_static(String(d.get("name", "")))
	var ui_txt: Dictionary = d.get("uiText", {}) if typeof(d.get("uiText", null)) == TYPE_DICTIONARY else {}
	var detail_lines: Array[String] = []
	var tokens_val := int(state_opts.get("tokens", 0))
	var has_tokens_state := bool(state_opts.get("has_tokens_state", true))

	if norm_kind == "card":
		var tags_arr: Array = d.get("tags", [])
		if ctype == "red":
			var non_ev := PhysicalCard._format_tag_names_list_static(tags_arr, db, true)
			var red_hdr := "类型：事件红牌（结算后归入个人红牌区，不计入在场标志）"
			if not non_ev.is_empty():
				red_hdr += "  ·  打出标志：" + "、".join(non_ev)
			detail_lines.append(red_hdr)
		elif ctype == "blue":
			var b_tags := PhysicalCard._format_tag_names_list_static(tags_arr, db, false)
			var b_hdr := "类型：常驻蓝牌"
			b_hdr += ("  ·  标志：" + "、".join(b_tags)) if not b_tags.is_empty() else "  ·  无标志"
			detail_lines.append(b_hdr)
		else:
			var g_tags := PhysicalCard._format_tag_names_list_static(tags_arr, db, false)
			var g_hdr := "类型：即时绿牌"
			g_hdr += ("  ·  标志：" + "、".join(g_tags)) if not g_tags.is_empty() else "  ·  无标志"
			detail_lines.append(g_hdr)

		var imm := PhysicalCard._clean_text_static(String(ui_txt.get("immediateText", "")))
		var pas := PhysicalCard._clean_text_static(String(ui_txt.get("passiveText", "")))
		var act := PhysicalCard._clean_text_static(String(ui_txt.get("blueActionText", "")))
		var red := PhysicalCard._clean_text_static(String(ui_txt.get("redeemText", "")))
		var vpt := PhysicalCard._normalize_karma_terms_static(String(ui_txt.get("vpText", "")))

		var imm_eff: Dictionary = d.get("immediateEffect", {}) if typeof(d.get("immediateEffect", null)) == TYPE_DICTIONARY else {}
		var pas_d: Dictionary = d.get("passive", {}) if typeof(d.get("passive", null)) == TYPE_DICTIONARY else {}
		var act_d: Dictionary = d.get("blueAction", {}) if typeof(d.get("blueAction", null)) == TYPE_DICTIONARY else {}
		var red_d: Dictionary = d.get("tokenRedeem", {}) if typeof(d.get("tokenRedeem", null)) == TYPE_DICTIONARY else {}
		var vp_d: Dictionary = d.get("vp", {}) if typeof(d.get("vp", null)) == TYPE_DICTIONARY else {}

		var imm_src := imm if imm != "" else PhysicalCard._synthesize_effect_fallback_text_static(imm_eff, db)
		if imm_src != "":
			var imm_line := PhysicalCard._enrich_boundary_detail_text_static(imm_src, imm_eff)
			if not imm_line.begins_with("效果："):
				imm_line = "效果：" + imm_line
			detail_lines.append(imm_line)

		var pas_src := pas if pas != "" else PhysicalCard._synthesize_passive_fallback_text_static(pas_d, item_id, db)
		if pas_src != "":
			var pas_line := PhysicalCard._enrich_boundary_detail_text_static(pas_src, {}, pas_d)
			if not pas_line.begins_with("被动："):
				pas_line = "被动：" + pas_line
			if red == "" and red_d.is_empty() and PhysicalCard._card_uses_self_tokens(d) and has_tokens_state and tokens_val > 0 and pas_line.find("当前标记") < 0:
				pas_line += "（当前标记 %d 枚）" % tokens_val
			detail_lines.append(pas_line)

		var act_src := act if act != "" else PhysicalCard._synthesize_effect_fallback_text_static(act_d, db)
		if act_src != "":
			var act_line := PhysicalCard._enrich_boundary_detail_text_static(act_src, act_d)
			if not act_line.begins_with("主动："):
				act_line = "主动：" + act_line
			detail_lines.append(act_line)

		if red != "" or not red_d.is_empty():
			var red_body := red
			if red_body == "":
				var min_t := maxi(1, int(red_d.get("minTokens", 2)))
				var per_s := maxi(1, int(red_d.get("staminaPerToken", 3)))
				red_body = "满 %d 枚标记可全部移去兑现，每枚换 %d 点体力" % [min_t, per_s]
			var red_line := red_body if red_body.begins_with("兑现：") else ("兑现：" + red_body)
			if has_tokens_state and tokens_val >= 0 and red_line.find("当前标记") < 0:
				red_line += "（当前标记 %d 枚）" % tokens_val
			detail_lines.append(red_line)

		if not vp_d.is_empty() or vpt != "":
			var vp_body := vpt if vpt != "" else PhysicalCard._synthesize_vp_fallback_text_static(vp_d, db)
			if vp_body != "":
				var vp_line := vp_body if vp_body.begins_with("结算：") else ("结算：" + vp_body)
				detail_lines.append(vp_line)

	elif norm_kind == "talent":
		var t_tags: Array = d.get("tags", [])
		if not t_tags.is_empty():
			var t_counts: Dictionary = {}
			var t_order: Array[String] = []
			for ttk in t_tags:
				var ts := String(ttk)
				if not t_counts.has(ts):
					t_counts[ts] = 0
					t_order.append(ts)
				t_counts[ts] = int(t_counts[ts]) + 1
			var t_phrases: Array[String] = []
			for ts2 in t_order:
				var tlbl2 := db.tag_label(ts2) if db != null else ts2
				t_phrases.append("%d 枚%s标志" % [int(t_counts[ts2]), tlbl2])
			detail_lines.append("起始标志：自带 " + "、".join(t_phrases))

		var t_eff := PhysicalCard._clean_text_static(String(ui_txt.get("effectText", "")))
		var t_dict: Dictionary = d.get("effect", {}) if typeof(d.get("effect", null)) == TYPE_DICTIONARY else {}
		if t_eff == "":
			t_eff = PhysicalCard._synthesize_effect_fallback_text_static(t_dict, db)
		if t_eff != "":
			var t_line := PhysicalCard._enrich_boundary_detail_text_static(t_eff, t_dict)
			if not t_line.begins_with("天赋："):
				t_line = "天赋：" + t_line
			detail_lines.append(t_line)

	elif norm_kind == "role":
		var init_parts: Array[String] = []
		init_parts.append("体力 %d" % int(d.get("startingStamina", 0)))
		init_parts.append("理智 %d" % int(d.get("startingSanity", 0)))
		var sattrs: Dictionary = d.get("startingAttributes", {}) if typeof(d.get("startingAttributes", null)) == TYPE_DICTIONARY else {}
		for ak in GameDBType.ATTR_ORDER:
			var av := int(sattrs.get(ak, 0))
			if av != 0:
				var albl := db.attr_label(ak) if db != null else ak
				init_parts.append("%s %s%d" % [albl, "+" if av > 0 else "", av])
		var sres: Dictionary = d.get("startingResources", {}) if typeof(d.get("startingResources", null)) == TYPE_DICTIONARY else {}
		for rk in GameDBType.RES_ORDER:
			var rv := int(sres.get(rk, 0))
			if rv != 0:
				var rlbl := db.res_label(rk) if db != null else rk
				init_parts.append("%s %d" % [rlbl, rv])
		var r_tags: Array = d.get("tags", [])
		if not r_tags.is_empty():
			var r_tnames := PhysicalCard._format_tag_names_list_static(r_tags, db, false)
			if not r_tnames.is_empty():
				init_parts.append("自带" + "、".join(r_tnames) + "标志")
		detail_lines.append("初始：" + "，".join(init_parts))

		var r_pas := PhysicalCard._clean_text_static(String(ui_txt.get("passiveText", "")))
		var r_act := PhysicalCard._clean_text_static(String(ui_txt.get("actionText", "")))
		var r_pas_d: Dictionary = d.get("passive", {}) if typeof(d.get("passive", null)) == TYPE_DICTIONARY else {}
		var r_act_d: Dictionary = d.get("activeAction", {}) if typeof(d.get("activeAction", null)) == TYPE_DICTIONARY else {}
		if r_pas == "" and not r_pas_d.is_empty():
			r_pas = PhysicalCard._synthesize_passive_fallback_text_static(r_pas_d, item_id, db)
		if r_pas != "":
			var rp_line := PhysicalCard._enrich_boundary_detail_text_static(r_pas, {}, r_pas_d)
			if not rp_line.begins_with("被动："):
				rp_line = "被动：" + rp_line
			detail_lines.append(rp_line)
		if r_act == "" and not r_act_d.is_empty():
			r_act = PhysicalCard._synthesize_effect_fallback_text_static(r_act_d, db)
		if r_act != "":
			var ra_line := PhysicalCard._enrich_boundary_detail_text_static(r_act, r_act_d)
			if not ra_line.begins_with("主动："):
				ra_line = "主动：" + ra_line
			detail_lines.append(ra_line)

	var quote_raw := PhysicalCard._clean_text_static(String(d.get("memoryQuote", d.get("quote", "")))).strip_edges()
	while quote_raw.begins_with("“") or quote_raw.begins_with("\"") or quote_raw.begins_with("「"):
		quote_raw = quote_raw.substr(1).strip_edges()
	while quote_raw.ends_with("”") or quote_raw.ends_with("\"") or quote_raw.ends_with("」"):
		quote_raw = quote_raw.substr(0, quote_raw.length() - 1).strip_edges()
	var ep_raw_q := String(d.get("storyEpisode", ""))
	var ep_prefix := ""
	if ep_raw_q != "":
		ep_prefix = String(EPISODE_SHORT_NAMES.get(ep_raw_q, ep_raw_q)) + " · "
	var quote_disp := ""
	if quote_raw != "" or ep_prefix != "":
		quote_disp = (ep_prefix + "「" + quote_raw + "」") if quote_raw != "" else ep_prefix.trim_suffix(" · ")

	var accent_col := PhysicalCard._resolve_accent_for_spec_static(norm_kind, ctype, item_id)
	var status_bar: Dictionary = state_opts.get("status_bar", {}) if typeof(state_opts.get("status_bar", null)) == TYPE_DICTIONARY else {}

	return {
		"id": item_id,
		"kind": norm_kind,
		"card_type": ctype,
		"title": title_str,
		"status_bar": status_bar,
		"lines": detail_lines,
		"detail_lines": detail_lines,
		"quote": quote_disp,
		"quote_text": quote_disp,
		"accent_color": accent_col,
		"theme_color": accent_col
	}

func build_hover_detail_spec() -> Dictionary:
	return PhysicalCard.build_hover_detail_spec_for_data(
		_card_kind,
		_data,
		{
			"db": _db(),
			"tokens": _tokens,
			"has_tokens_state": true,
			"status_bar": _resolve_side_status_bar()
		}
	)

func _rebuild_hover_paragraphs(db: GameDBType) -> void:
	_detail_paragraph = null
	_quote_paragraph = null
	_detail_lines_cache.clear()
	_quote_text_cache = ""
	_detail_box_size = Vector2.ZERO
	_quote_box_size = Vector2.ZERO
	_hover_paragraphs_built = false
	if _data.is_empty() or db == null:
		return
	_hover_paragraphs_built = true
	_hover_paragraphs_tokens = _tokens

	var spec := PhysicalCard.build_hover_detail_spec_for_data(
		_card_kind,
		_data,
		{
			"db": db,
			"tokens": _tokens,
			"has_tokens_state": true
		}
	)
	var spec_lines: Array = spec.get("lines", [])
	for ln in spec_lines:
		_detail_lines_cache.append(String(ln))
	_quote_text_cache = String(spec.get("quote", ""))

	if not _detail_lines_cache.is_empty() and db.font_sans != null:
		var dtp := TextParagraph.new()
		dtp.width = 264.0
		dtp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		dtp.add_string(_bind_cjk_punctuation("\n".join(_detail_lines_cache)), db.font_sans, 14)
		_detail_paragraph = dtp
		_detail_box_size = Vector2(288.0, dtp.get_size().y + 20.0)

	if _quote_text_cache != "" and db.font_sans != null:
		var qtp := TextParagraph.new()
		qtp.width = 264.0
		qtp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		qtp.max_lines_visible = 5
		qtp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		qtp.add_string(_bind_cjk_punctuation(_quote_text_cache), db.font_sans, 13)
		_quote_paragraph = qtp
		_quote_box_size = Vector2(288.0, qtp.get_size().y + 16.0)

func _rebuild_text_layout() -> void:
	_rule_blocks.clear()
	_rules_total_h = 0.0
	_rules_blk_gap = 4.5
	_req_chip_items.clear()
	_req_chips_total_w = 0.0
	_talent_formula_rows.clear()
	_compact_chip_rows.clear()
	_compact_paragraph = null
	_blue_btn_rect = Rect2()
	_redeem_btn_rect = Rect2()
	_detail_paragraph = null
	_quote_paragraph = null
	_detail_lines_cache.clear()
	_quote_text_cache = ""
	_hover_paragraphs_built = false
	_cached_vp_plaque_w = -1.0
	_cached_vp_formula = ""
	_layout_sig = _compute_layout_sig()

	var db := _db()
	if not use_external_hover_overlay:
		_rebuild_hover_paragraphs(db)
	if _data.is_empty() or db == null:
		return
	if _data.has("vp") and typeof(_data["vp"]) == TYPE_DICTIONARY:
		_cached_vp_formula = _format_vp_plaque_formula(_data["vp"])
	_cached_vp_plaque_w = _compute_vp_plaque_width()

	if _compact_mode:
		var c_chips: Array[Dictionary] = _extract_action_chips(_data.get("blueAction", {}), true)
		if c_chips.is_empty():
			c_chips = _extract_passive_chips(_data.get("passive", {}), true)
		if c_chips.is_empty():
			c_chips = _extract_vp_chips(_data.get("vp", {}), true)
		if c_chips.is_empty():
			c_chips = _extract_effect_chips(_data.get("immediateEffect", {}), true)

		var avail_cw := maxf(96.0, size.x - 14.0)
		if not c_chips.is_empty():
			for cand_h in [22.0, 19.5, 17.5, 15.5]:
				var packed := _pack_chips_into_rows(c_chips, avail_cw, cand_h)
				_compact_chip_rows = packed
				_compact_chip_h = cand_h
				if packed.size() <= 1 or (packed.size() <= 2 and cand_h <= 19.5):
					break
			if _compact_chip_rows.size() > 2:
				_compact_chip_rows = _compact_chip_rows.slice(0, 2)
		else:
			var ui_txt_c: Dictionary = _data.get("uiText", {})
			var brief_line := _clean_text(String(ui_txt_c.get("blueActionText", "")))
			if brief_line == "":
				brief_line = _clean_text(String(ui_txt_c.get("passiveText", "")).replace("被动：", ""))
			if brief_line != "" and db.font_bold != null:
				var ctp := TextParagraph.new()
				ctp.width = avail_cw - 6.0
				ctp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
				ctp.max_lines_visible = 2
				ctp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				ctp.add_string(_bind_cjk_punctuation(brief_line), db.font_bold, 12)
				_compact_paragraph = ctp
		return

	if _card_kind == "card" and not _in_play_mode:
		var raw_req_chips := _extract_req_chips(_data.get("requirements", {}))
		if not raw_req_chips.is_empty():
			var r_rows := _pack_chips_into_rows(raw_req_chips, maxf(96.0, size.x - 42.0), 19.5)
			if not r_rows.is_empty():
				for r_it in r_rows[0]["items"]:
					_req_chip_items.append(r_it as Dictionary)
				_req_chips_total_w = float(r_rows[0]["total_w"])

	var raw_entries: Array[Dictionary] = []
	var ui_txt: Dictionary = _data.get("uiText", {})

	if _card_kind == "card":
		var imm := _clean_text(String(ui_txt.get("immediateText", "")))
		var pas := _clean_text(String(ui_txt.get("passiveText", "")))
		var act := _clean_text(String(ui_txt.get("blueActionText", "")))
		var red := _clean_text(String(ui_txt.get("redeemText", "")))

		var imm_eff: Dictionary = _data.get("immediateEffect", {})
		var pas_d: Dictionary = _data.get("passive", {})
		var act_d: Dictionary = _data.get("blueAction", {})
		var red_d: Dictionary = _data.get("tokenRedeem", {}) if typeof(_data.get("tokenRedeem", null)) == TYPE_DICTIONARY else {}
		var vp_d: Dictionary = _data.get("vp", {})
		var has_dyn_vp := PhysicalCard._has_dynamic_vp(vp_d)

		if imm != "" or not imm_eff.is_empty():
			var imm_chips := _extract_effect_chips(imm_eff, false)
			var imm_note := imm if imm_chips.is_empty() else _concise_immediate_note(imm_eff, imm)
			if not imm_chips.is_empty() or imm_note != "":
				raw_entries.append({"kind": "immediate", "text": imm_note, "chips": imm_chips})

		if pas != "" or not pas_d.is_empty():
			var pas_chips := _extract_passive_chips(pas_d, false)
			var pas_note := _clean_text(pas.replace("被动：", "")) if pas_chips.is_empty() else _concise_passive_note(pas_d, pas, false)
			if not pas_chips.is_empty() or pas_note != "":
				raw_entries.append({"kind": "passive", "text": pas_note, "chips": pas_chips})

		if act != "" or not act_d.is_empty():
			var act_chips := _extract_action_chips(act_d, false)
			var act_note := act if act_chips.is_empty() else _concise_action_note(act_d)
			if not act_chips.is_empty() or act_note != "":
				raw_entries.append({"kind": "action", "text": act_note, "chips": act_chips})

		if not red_d.is_empty() or red != "":
			var red_chips := _extract_redeem_chips(red_d if not red_d.is_empty() else {"minTokens": 2, "staminaPerToken": 3})
			raw_entries.append({"kind": "redeem", "text": "", "chips": red_chips})

		if has_dyn_vp and raw_entries.size() < 3:
			var vp_chips := _extract_vp_chips(vp_d, false)
			raw_entries.append({"kind": "vp", "text": "", "chips": vp_chips})

	elif _card_kind == "role":
		var r_pas := _clean_text(String(ui_txt.get("passiveText", "")))
		var r_act := _clean_text(String(ui_txt.get("actionText", "")))
		var r_pas_d: Dictionary = _data.get("passive", {}) if typeof(_data.get("passive", null)) == TYPE_DICTIONARY else {}
		var r_act_d: Dictionary = _data.get("activeAction", {}) if typeof(_data.get("activeAction", null)) == TYPE_DICTIONARY else {}
		if r_pas != "" or not r_pas_d.is_empty():
			var rp_chips := _extract_passive_chips(r_pas_d, false)
			var rp_note := _clean_text(r_pas.replace("被动：", "")) if rp_chips.is_empty() else _concise_passive_note(r_pas_d, r_pas, true)
			raw_entries.append({"kind": "passive", "text": rp_note, "chips": rp_chips})
		if r_act != "" or not r_act_d.is_empty():
			var ra_chips := _extract_action_chips(r_act_d, false)
			var ra_note := _clean_text(r_act) if ra_chips.is_empty() else _concise_action_note(r_act_d)
			raw_entries.append({"kind": "action", "text": ra_note, "chips": ra_chips})

	elif _card_kind == "talent":
		var t_eff := _clean_text(String(ui_txt.get("effectText", "")))
		var t_dict: Dictionary = _data.get("effect", {})
		var t_chips := _extract_effect_chips(t_dict, false)
		var t_chip_h := 26.0 if t_chips.size() <= 3 else 23.0
		_talent_formula_rows = _pack_chips_into_rows(t_chips, maxf(96.0, size.x - 26.0), t_chip_h)
		var t_note := t_eff if t_chips.is_empty() else _concise_immediate_note(t_dict, t_eff)
		if t_note != "":
			raw_entries.append({"kind": "immediate", "text": t_note, "chips": []})

	var box_top := _compute_rules_top_y()
	var bottom_y := 246.0 if _card_kind == "role" else 240.0
	if _card_kind == "talent" and not _talent_formula_rows.is_empty():
		var tf_row_h := 29.0 if (_talent_formula_rows.size() == 1 and (_talent_formula_rows[0]["items"] as Array).size() <= 3) else 26.0
		box_top += float(_talent_formula_rows.size()) * tf_row_h + 8.0
	var avail_h := maxf(34.0, bottom_y - box_top - 6.0)
	var inner_w := maxf(84.0, size.x - 24.0)

	var first_chips_cnt := (raw_entries[0].get("chips", []) as Array).size() if raw_entries.size() == 1 else 4
	var primary_chip_h := 26.0 if (raw_entries.size() == 1 and _card_kind != "role" and first_chips_cnt <= 3) else (21.5 if _card_kind == "role" else 23.0)
	var profiles := [
		{"fsz": 12, "chip_h": primary_chip_h, "show_chips": true, "pad": 4.5 if _card_kind == "role" else 5.5, "gap": 3.5},
		{"fsz": 12, "chip_h": 19.5 if _card_kind == "role" else 21.5, "show_chips": true, "pad": 3.0, "gap": 2.6},
		{"fsz": 11 if _card_kind == "role" else 12, "chip_h": 18.0 if _card_kind == "role" else 19.5, "show_chips": true, "pad": 2.2, "gap": 2.0},
		{"fsz": 11, "chip_h": 17.0, "show_chips": true, "pad": 1.8, "gap": 1.6},
		{"fsz": 11, "chip_h": 15.5, "show_chips": true, "pad": 1.4, "gap": 1.2}
	]

	for prof in profiles:
		var fsz := int(prof["fsz"])
		var base_ch_h := float(prof["chip_h"])
		var want_chips := bool(prof["show_chips"])
		var pad_v := float(prof["pad"])
		var blk_gap := float(prof["gap"])
		var built: Array[Dictionary] = []
		var total_h := 0.0

		for idx in range(raw_entries.size()):
			var entry: Dictionary = raw_entries[idx]
			var ekind := String(entry["kind"])
			var ch_h := minf(base_ch_h, 20.0) if (ekind == "redeem" or ekind == "vp") else base_ch_h
			var chip_rows: Array = []
			var chips_h := 0.0
			var entry_chips: Array = entry.get("chips", [])
			if want_chips and not entry_chips.is_empty():
				var typed_chips: Array[Dictionary] = []
				for ec in entry_chips:
					typed_chips.append(ec as Dictionary)
				chip_rows = _pack_chips_into_rows(typed_chips, inner_w - 6.0, ch_h)
				while chip_rows.size() > 2 and ch_h > 15.5:
					ch_h = maxf(15.5, ch_h - 1.8)
					chip_rows = _pack_chips_into_rows(typed_chips, inner_w - 6.0, ch_h)
				if chip_rows.size() > 3:
					chip_rows = chip_rows.slice(0, 3)
				chips_h = float(chip_rows.size()) * (ch_h + 2.4) + 1.0

			var note_txt := String(entry.get("text", "")).strip_edges()
			var tp: TextParagraph = null
			var txt_h := 0.0
			if note_txt != "":
				tp = TextParagraph.new()
				tp.width = inner_w - 8.0
				tp.alignment = HORIZONTAL_ALIGNMENT_CENTER
				tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
				var fnt: Font = db.font_bold if db.font_bold != null else db.font_sans
				if fnt != null:
					tp.add_string(_bind_cjk_punctuation(note_txt), fnt, fsz)
				txt_h = tp.get_size().y + 2.0

			var bh := chips_h + txt_h + pad_v
			built.append({
				"kind": ekind,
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
		if total_h <= avail_h:
			break

func _get_req_text() -> String:
	if _card_kind != "card":
		return ""
	var ui_txt: Dictionary = _data.get("uiText", {})
	return _clean_text(String(ui_txt.get("reqText", "")))

func _compute_rules_top_y() -> float:
	if _card_kind == "role":
		return 128.0
	if _card_kind == "talent":
		return 107.0
	return 131.0 if not _req_chip_items.is_empty() else 106.0

# ==================== 多层次精细渲染总控 ====================

func _draw() -> void:
	if _db() == null:
		return
	if not _data.is_empty():
		var cur_sig := _compute_layout_sig()
		if _layout_sig == "" or (cur_sig != "" and cur_sig != _layout_sig):
			_rebuild_text_layout()
		elif not use_external_hover_overlay and (_hovered or _show_quote) and not _hover_paragraphs_built:
			_rebuild_hover_paragraphs(_db())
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

	_draw_rrect_filled(Rect2(0.0, 2.8, w, h), r, Color("#0C0F14"))
	_draw_rrect_filled(Rect2(0.0, 0.0, w, h), r, Color("#171B24"))
	_draw_rrect_filled(Rect2(4, 4, w - 8, h - 8), maxf(4.0, r - 2.0), Color("#1F2532"))
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, Color("#4E5B70"), 1.4)
	draw_line(Vector2(r * 0.85, 1.0), Vector2(w - r * 0.85, 1.0), Color(1.0, 1.0, 1.0, 0.36), 1.0, true)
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

# ==================== 2. 分色精密仪器紧凑蓝牌槽 (172 × 108) ====================

func _resolve_compact_missing_spec() -> Dictionary:
	if _missing_res_key != "":
		return {"key": _missing_res_key, "amt": maxi(1, _missing_res_amt)}
	var act: Dictionary = _data.get("blueAction", {}) if typeof(_data.get("blueAction", null)) == TYPE_DICTIONARY else {}
	if act.is_empty():
		return {"key": "", "amt": 0}
	if int(act.get("spendSelfTokens", 0)) > maxi(0, _tokens):
		return {"key": "token", "amt": int(act["spendSelfTokens"]) - maxi(0, _tokens)}
	var ctx := _resolve_effective_player_context()
	if not ctx.is_empty():
		var p_res: Dictionary = ctx.get("resources", {})
		var sp: Dictionary = act.get("resourcesSpend", {})
		for rk in GameDBType.RES_ORDER:
			if sp.has(rk) and int(sp[rk]) > int(p_res.get(rk, 0)):
				return {"key": rk, "amt": int(sp[rk]) - int(p_res.get(rk, 0))}
		if act.has("burstResource") and typeof(act["burstResource"]) == TYPE_DICTIONARY:
			var br: Dictionary = act["burstResource"]
			var rkey := String(br.get("resource", "hazard"))
			var min_u := int(br.get("min", 2))
			if int(p_res.get(rkey, 0)) < min_u:
				return {"key": rkey, "amt": min_u - int(p_res.get(rkey, 0))}
		if int(act.get("sanitySpend", 0)) > int(ctx.get("sanity", 60)):
			return {"key": "sanity", "amt": int(act["sanitySpend"]) - int(ctx.get("sanity", 60))}
	return {"key": "", "amt": 0}

func _draw_synergy_resonance_halo(w: float, h: float, r: float) -> void:
	var wave := 0.5 + 0.5 * sin(_anim_time * 4.8)
	var ring_col := _synergy_color.lerp(Color("#FBBF24"), 0.32 + 0.38 * wave)
	_draw_rrect_filled(Rect2(-5.0, -5.0, w + 10.0, h + 10.0), r + 4.0, Color(_synergy_color.r, _synergy_color.g, _synergy_color.b, 0.18 + 0.14 * wave))
	_draw_rrect_stroke(Rect2(-2.2, -2.2, w + 4.4, h + 4.4), r + 1.8, ring_col, 2.0)

func _draw_redeem_keycap(btn_rect: Rect2, gain_sta: int, dual_compact: bool) -> void:
	_draw_rrect_filled(btn_rect, 5.5, Color("#78350F"))
	var cap_r := Rect2(btn_rect.position, Vector2(btn_rect.size.x, btn_rect.size.y - 2.5))
	_draw_rrect_filled(cap_r, 5.5, Color("#EA580C") if (_hovered and btn_rect.has_point(get_local_mouse_position())) else Color("#D97706"))
	_draw_rrect_stroke(cap_r, 5.5, Color("#FDE047"), 1.2)
	var fnt := _db().font_bold
	var fsz := 11 if dual_compact else 12
	var txt := "兑 +%d" % gain_sta
	var tw := fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x if fnt != null else 34.0
	var tok_sz := 10.5 if dual_compact else 11.5
	var sta_sz := 13.0 if dual_compact else 14.5
	var gap1 := 3.5 if dual_compact else 4.5
	var gap2 := 2.0 if dual_compact else 3.0
	var total_w := tok_sz + gap1 + tw + gap2 + sta_sz
	var sx := cap_r.position.x + (cap_r.size.x - total_w) * 0.5
	var cy := cap_r.position.y + cap_r.size.y * 0.5
	_draw_square_amber_token(Vector2(sx, cy - tok_sz * 0.5), tok_sz, false)
	if fnt != null:
		draw_string(fnt, Vector2(sx + tok_sz + gap1, cy + float(fsz) * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, tw + 4.0, fsz, Color("#FFFFFF"))
	var sta_tex: Texture2D = _db().get_res_icon("stamina")
	if sta_tex != null:
		draw_texture_rect(sta_tex, Rect2(sx + tok_sz + gap1 + tw + gap2, cy - sta_sz * 0.5, sta_sz, sta_sz), false)

func _draw_blue_activate_keycap(btn_rect: Rect2) -> void:
	_draw_rrect_filled(btn_rect, 5.5, Color("#064E3B"))
	var cap_r := Rect2(btn_rect.position, Vector2(btn_rect.size.x, btn_rect.size.y - 2.5))
	_draw_rrect_filled(cap_r, 5.5, Color("#10B981") if (_hovered and btn_rect.has_point(get_local_mouse_position())) else Color("#059669"))
	_draw_rrect_stroke(cap_r, 5.5, Color("#6EE7B7"), 1.2)
	var fnt := _db().font_bold
	var lbl := "发动"
	var tw := fnt.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if fnt != null else 28.0
	var tri_w := 7.0
	var gap := 5.0
	var total_w := tri_w + gap + tw
	var sx := cap_r.position.x + (cap_r.size.x - total_w) * 0.5
	var cy := cap_r.position.y + cap_r.size.y * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(sx, cy - 4.4),
		Vector2(sx + tri_w, cy),
		Vector2(sx, cy + 4.4)
	]), Color("#FFFFFF"))
	if fnt != null:
		draw_string(fnt, Vector2(sx + tri_w + gap, cy + 4.8), lbl, HORIZONTAL_ALIGNMENT_LEFT, tw + 4.0, 13, Color("#FFFFFF"))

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

	var has_blue_act := _data.has("blueAction") and typeof(_data["blueAction"]) == TYPE_DICTIONARY and not (_data["blueAction"] as Dictionary).is_empty()
	var st_can_act := has_blue_act and _blue_ready and not _blue_used
	var st_redeem_only := (not st_can_act) and _can_redeem
	var st_used := (not st_can_act) and (not st_redeem_only) and has_blue_act and _blue_used
	var st_standby := (not st_can_act) and (not st_redeem_only) and has_blue_act and (not _blue_used) and (not _blue_ready)
	var st_passive := (not has_blue_act) and (not _can_redeem)
	var dual_act_redeem := st_can_act and _can_redeem

	_draw_shadow_layers(w, h, r)

	if _newly_drawn:
		_draw_newly_drawn_outer_halo(w, h, r)
	if _synergy_resonance:
		_draw_synergy_resonance_halo(w, h, r)
	if _filter_highlighted:
		_draw_rrect_filled(Rect2(-4.0, -4.0, w + 8.0, h + 8.0), r + 3.0, Color(_filter_highlight_color.r, _filter_highlight_color.g, _filter_highlight_color.b, 0.24 + 0.14 * pulse))
	elif tag_match:
		var t_col := GameDBType.tag_color(_highlighted_tag_key)
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color(t_col.r, t_col.g, t_col.b, 0.36 + 0.20 * pulse))
	elif st_can_act:
		_draw_rrect_filled(Rect2(-4.0, -4.0, w + 8.0, h + 8.0), r + 3.5, Color("#10B981", 0.20 + 0.18 * pulse))
	elif st_redeem_only:
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color("#F59E0B", 0.18 + 0.18 * pulse))
	elif _selected:
		_draw_rrect_filled(Rect2(-3.0, -3.0, w + 6.0, h + 6.0), r + 2.5, Color("#10B981", 0.28 + 0.12 * pulse))

	var edge_dark := Color("#065F46") if st_can_act else (Color("#78350F") if st_redeem_only else (Color("#475569") if (st_used or st_standby) else Color("#1E3A8A")))
	var base_paper := Color("#EAEFF6") if st_standby else Color("#F4F6FA")
	_draw_rrect_filled(Rect2(0.0, 2.8, w, h), r, edge_dark)
	_draw_rrect_filled(Rect2(0.0, 0.0, w, h), r, base_paper)

	# 顶栏（高 25px）：深靛铆钉头栏 + 牌名 + 右侧牌标图标
	var active_hdr := hdr_col.lightened(0.06) if _hovered else hdr_col
	_draw_rrect_filled(Rect2(1.0, 1.0, w - 2.0, 25.0), r - 1.0, active_hdr)
	draw_rect(Rect2(1.0, 13.0, w - 2.0, 13.0), active_hdr)
	draw_line(Vector2(6.0, 2.0), Vector2(w - 6.0, 2.0), Color("#93C5FD", 0.52), 1.1)
	draw_line(Vector2(r * 0.85, 1.0), Vector2(w - r * 0.85, 1.0), Color(1.0, 1.0, 1.0, 0.72), 1.0, true)

	var tags: Array = _data.get("tags", [])
	var compact_entries: Array[Dictionary] = []
	if tags.size() > 2:
		var c_counts: Dictionary = {}
		var c_order: Array[String] = []
		for raw_ct in tags:
			var ctk := String(raw_ct)
			if not c_counts.has(ctk):
				c_counts[ctk] = 0
				c_order.append(ctk)
			c_counts[ctk] = int(c_counts[ctk]) + 1
		if c_order.size() < tags.size():
			for ctk2 in c_order:
				if compact_entries.size() < 2:
					compact_entries.append({"tag": ctk2, "count": int(c_counts[ctk2])})
	if compact_entries.is_empty():
		for ti0 in range(mini(tags.size(), 3)):
			compact_entries.append({"tag": String(tags[ti0]), "count": 1})

	var show_tags := compact_entries.size()
	var c_tag_sz := 18.0 if show_tags >= 3 else 19.0
	var c_tag_step := 19.2 if show_tags >= 3 else 20.5
	var right_cur_x := w - 4.0
	for ti in range(show_tags):
		var cent: Dictionary = compact_entries[show_tags - 1 - ti]
		var t_key := String(cent["tag"])
		var t_cnt := int(cent["count"])
		var mult_extra := 16.0 if t_cnt > 1 else 0.0
		var slot_w := c_tag_sz + mult_extra
		var tx := right_cur_x - slot_w
		var ty := 3.5
		_header_tag_rects.append({"tag": t_key, "rect": Rect2(tx - 2.0, ty - 2.0, slot_w + 4.0, c_tag_sz + 4.0)})
		if t_key == "psy" or t_key == "trust":
			GameDBType.draw_octagon_badge(self, Rect2(tx - 1.2, ty - 1.2, c_tag_sz + 2.4, c_tag_sz + 2.4), Color("#2A2112", 0.92), Color("#F59E0B"), 1.4)
		var tag_tex: Texture2D = _db().get_tag_icon(t_key)
		if tag_tex != null:
			draw_texture_rect(tag_tex, Rect2(tx, ty, c_tag_sz, c_tag_sz), false)
		if t_cnt > 1 and _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(tx + c_tag_sz + 1.0, ty + 14.2), "×%d" % t_cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#FEF08A"))
		if _highlighted_tag_key == t_key or _hovered_tag_key == t_key:
			draw_arc(Vector2(tx + c_tag_sz * 0.5, ty + c_tag_sz * 0.5), c_tag_sz * 0.5 + 2.2, 0.0, TAU, 24, Color("#FEF08A"), 1.8, true)
		right_cur_x = tx - (c_tag_step - c_tag_sz)

	var right_hdr_used := (w - right_cur_x) + 2.0
	if _has_token_slot and dual_act_redeem:
		var top_tok_s := "×%d" % _tokens
		var top_tok_tw := _db().font_bold.get_string_size(top_tok_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if _db().font_bold != null else 18.0
		var top_tok_w := maxf(38.0, top_tok_tw + 21.0)
		var top_tok_r := Rect2(w - right_hdr_used - top_tok_w - 2.0, 3.2, top_tok_w, 19.5)
		_draw_rrect_filled(top_tok_r, 5.0, Color("#1E2430", 0.95))
		_draw_rrect_stroke(top_tok_r, 5.0, Color("#F59E0B", 0.90), 1.0)
		_draw_square_amber_token(Vector2(top_tok_r.position.x + 3.5, top_tok_r.position.y + 4.0), 11.5, false)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(top_tok_r.position.x + 17.0, top_tok_r.position.y + 14.5), top_tok_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#FDE68A"))
		right_hdr_used += top_tok_w + 4.0

	var card_title := _clean_text(String(_data.get("name", "未命名")))
	if _db().font_bold != null:
		var max_tw := maxf(44.0, w - 10.0 - right_hdr_used)
		var t_fsz := 14
		while t_fsz > 11 and _db().font_bold.get_string_size(card_title, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fsz).x > max_tw + 1.0:
			t_fsz -= 1
		draw_string(_db().font_bold, Vector2(7.5, 18.8), card_title, HORIZONTAL_ALIGNMENT_LEFT, max_tw, t_fsz, Color("#FFFFFF"))

	# 中舱 Rect2(5.0, 27.5, 162.0, 45.5)：主动技能 / 常驻被动图标芯片公式
	var strip_rect_big := Rect2(5.0, 27.5, w - 10.0, 45.5)
	_draw_rrect_filled(strip_rect_big, 5.0, strip_col)
	_draw_rrect_stroke(strip_rect_big, 5.0, dom_border.lerp(Color("#CBD5E1"), 0.40), 1.0)
	draw_rect(Rect2(strip_rect_big.position.x, strip_rect_big.position.y + 3.0, 3.5, strip_rect_big.size.y - 6.0), dom_accent)

	if not _compact_chip_rows.is_empty():
		var total_ch := float(_compact_chip_rows.size()) * _compact_chip_h + float(maxi(0, _compact_chip_rows.size() - 1)) * 2.5
		var cy := strip_rect_big.position.y + (strip_rect_big.size.y - total_ch) * 0.5
		for crow in _compact_chip_rows:
			var r_items: Array = crow["items"]
			var r_w := float(crow["total_w"])
			var sx := strip_rect_big.position.x + maxf(5.0, (strip_rect_big.size.x - r_w) * 0.5)
			_draw_chip_row(r_items, Vector2(sx, cy), _compact_chip_h)
			cy += _compact_chip_h + 2.5
	elif _compact_paragraph != null:
		var py := strip_rect_big.position.y + maxf(3.0, (strip_rect_big.size.y - _compact_paragraph.get_size().y) * 0.5)
		_compact_paragraph.draw(get_canvas_item(), Vector2(strip_rect_big.position.x + 7.0, py), Color("#181B20"))

	if st_used:
		_draw_rrect_filled(Rect2(0.0, 0.0, w, h), r, Color(0.08, 0.11, 0.16, 0.18))

	# 底部操控舱 Rect2(5.0, 76.0, 162.0, 27.0) 与五种物理状态
	_refresh_live_wall_redeem_bonus_state()
	var gain_sta := get_displayed_redeem_stamina_gain()

	var left_cursor := 5.0
	if _has_token_slot and not dual_act_redeem:
		var b_tok_s := "×%d" % _tokens
		var b_tok_tw := _db().font_bold.get_string_size(b_tok_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if _db().font_bold != null else 20.0
		var tok_w := maxf(50.0, b_tok_tw + 25.0)
		var tok_y := 78.0 if st_passive else 76.0
		var tok_h := 22.0 if st_passive else 27.0
		var tok_rect := Rect2(5.0, tok_y, tok_w, tok_h)
		_draw_rrect_filled(tok_rect, 5.5, Color("#1E2430"))
		_draw_rrect_stroke(tok_rect, 5.5, Color("#D97706", 0.88), 1.0)
		var sq_sz := 12.5 if st_passive else 13.5
		_draw_square_amber_token(Vector2(tok_rect.position.x + 4.5, tok_rect.position.y + (tok_h - sq_sz) * 0.5), sq_sz, false)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(tok_rect.position.x + 20.0, tok_rect.position.y + tok_h * 0.5 + 4.4), b_tok_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FDE68A"))
		left_cursor = 5.0 + tok_w + 4.0

	if dual_act_redeem:
		_redeem_btn_rect = Rect2(5.0, 76.0, 76.0, 27.0)
		_blue_btn_rect = Rect2(85.0, 76.0, 82.0, 27.0)
		_draw_redeem_keycap(_redeem_btn_rect, gain_sta, true)
		_draw_blue_activate_keycap(_blue_btn_rect)
	elif st_can_act:
		_blue_btn_rect = Rect2(left_cursor, 76.0, w - 5.0 - left_cursor, 27.0)
		_draw_blue_activate_keycap(_blue_btn_rect)
	elif st_redeem_only:
		_redeem_btn_rect = Rect2(left_cursor, 76.0, w - 5.0 - left_cursor, 27.0)
		_draw_redeem_keycap(_redeem_btn_rect, gain_sta, false)
	elif st_used:
		var used_r := Rect2(left_cursor, 76.0, w - 5.0 - left_cursor, 27.0)
		_draw_rrect_filled(used_r, 5.5, Color("#CBD5E1"))
		_draw_rrect_stroke(used_r, 5.5, Color("#94A3B8"), 1.0)
		if _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(used_r.position.x, used_r.position.y + 18.2), "✓ 已用", HORIZONTAL_ALIGNMENT_CENTER, used_r.size.x, 12, Color("#475569"))
	elif st_standby:
		var miss_spec := _resolve_compact_missing_spec()
		var m_key := String(miss_spec["key"])
		var m_amt := int(miss_spec["amt"])
		var stb_r := Rect2(left_cursor, 76.0, w - 5.0 - left_cursor, 27.0)
		_draw_rrect_filled(stb_r, 5.5, Color("#E2E8F0"))
		_draw_rrect_stroke(stb_r, 5.5, Color("#FDA4AF") if m_key != "" else Color("#94A3B8"), 1.1)
		if m_key != "" and _db().font_bold != null:
			var m_txt := "缺 %d" % maxi(1, m_amt)
			var m_tw := _db().font_bold.get_string_size(m_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var ic_sz := 13.0 if m_key == "token" else 14.5
			var tot_mw := m_tw + 4.0 + ic_sz
			var msx := stb_r.position.x + (stb_r.size.x - tot_mw) * 0.5
			var mcy := stb_r.position.y + stb_r.size.y * 0.5
			draw_string(_db().font_bold, Vector2(msx, mcy + 4.5), m_txt, HORIZONTAL_ALIGNMENT_LEFT, m_tw + 4.0, 12, Color("#9F1239"))
			if m_key == "token":
				_draw_square_amber_token(Vector2(msx + m_tw + 4.0, mcy - ic_sz * 0.5), ic_sz, false)
			else:
				var m_tex: Texture2D = _db().get_res_icon(m_key)
				if m_tex != null:
					draw_texture_rect(m_tex, Rect2(msx + m_tw + 4.0, mcy - ic_sz * 0.5, ic_sz, ic_sz), false)
		elif _db().font_bold != null:
			var st_lbl := _lock_tag if _lock_tag != "" else "待机"
			var st_fg := Color("#9F1239") if st_lbl == "疯狂" else Color("#475569")
			draw_string(_db().font_bold, Vector2(stb_r.position.x, stb_r.position.y + 18.2), st_lbl, HORIZONTAL_ALIGNMENT_CENTER, stb_r.size.x, 12, st_fg)
	else:
		# 状态 ⑤ 纯常驻被动：冰蓝金属铭牌 + 宝蓝小菱形 + 常驻
		var plq_x := left_cursor if _has_token_slot else 6.0
		var plq_r := Rect2(plq_x, 78.0, w - plq_x - 6.0, 22.0)
		_draw_rrect_filled(plq_r, 5.5, Color("#DBEAFE"))
		_draw_rrect_stroke(plq_r, 5.5, Color("#93C5FD"), 1.0)
		var fnt_p := _db().font_bold
		var p_lbl := "常驻"
		var p_tw := fnt_p.get_string_size(p_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if fnt_p != null else 24.0
		var dia_r := 3.6
		var tot_pw := dia_r * 2.0 + 5.0 + p_tw
		var psx := plq_r.position.x + (plq_r.size.x - tot_pw) * 0.5
		var pcy := plq_r.position.y + plq_r.size.y * 0.5
		var dc := Vector2(psx + dia_r, pcy)
		draw_colored_polygon(PackedVector2Array([
			dc + Vector2(0.0, -dia_r),
			dc + Vector2(dia_r, 0.0),
			dc + Vector2(0.0, dia_r),
			dc + Vector2(-dia_r, 0.0)
		]), Color("#2563EB"))
		if fnt_p != null:
			draw_string(fnt_p, Vector2(psx + dia_r * 2.0 + 5.0, pcy + 4.4), p_lbl, HORIZONTAL_ALIGNMENT_LEFT, p_tw + 4.0, 12, Color("#1E40AF"))

	# 四角铆钉（纯常驻被动采用明亮四角银铆钉）
	for rv in [Vector2(4.5, 26.5), Vector2(w - 4.5, 26.5), Vector2(4.5, h - 4.5), Vector2(w - 4.5, h - 4.5)]:
		if st_passive:
			draw_circle(rv, 1.9, Color("#475569"))
			draw_circle(rv - Vector2(0.3, 0.3), 1.1, Color("#E2E8F0"))
		else:
			draw_circle(rv, 1.5, dom_accent.lerp(Color("#64748B"), 0.55))

	if has_wall_redeem_bonus_badge():
		var wall_anchor_c := _redeem_btn_rect if _redeem_btn_rect.size.x > 0.0 else Rect2(w - 37.0, 76.0, 32.0, 24.0)
		_draw_wall_daily_redeem_badge(wall_anchor_c)

	var border_col := Color("#2563EB")
	var border_w := 1.6
	if st_can_act:
		border_col = Color("#10B981")
		border_w = 2.2
	elif st_redeem_only:
		border_col = Color("#F59E0B")
		border_w = 2.0
	elif st_used:
		border_col = Color("#64748B")
		border_w = 1.5
	elif st_standby:
		border_col = Color("#78869B")
		border_w = 1.5

	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, border_col, border_w)
	if _newly_drawn:
		_draw_newly_drawn_corner_star(w)
	if _filter_highlighted:
		_draw_rrect_stroke(Rect2(-1.5, -1.5, w + 3.0, h + 3.0), r + 1.5, _filter_highlight_color, 2.2)

	if not use_external_hover_overlay and (_hovered or _show_quote):
		_draw_side_detail_pod(w)

# ==================== 3. 标准实体骨瓷卡牌 (188 × 268) ====================

func _draw_full_card() -> void:
	_header_tag_rects.clear()
	var w := size.x
	var h := size.y
	var r := 10.0
	var tag_match := _highlighted_tag_key != "" and has_tag(_highlighted_tag_key)

	_draw_shadow_layers(w, h, r)

	var accent_col := _get_accent_color()
	if _newly_drawn and not _discard_mark_active:
		_draw_newly_drawn_outer_halo(w, h, r)
	if _synergy_resonance and not _discard_mark_active:
		_draw_synergy_resonance_halo(w, h, r)

	if _discard_mark_active:
		var dm_wave := 0.5 + 0.5 * sin(_anim_time * 3.6)
		if _discard_mark_mode == "stamina":
			_draw_rrect_filled(Rect2(-4.0, -4.0, w + 8.0, h + 8.0), r + 3.2, Color("#D97706", 0.20 + 0.12 * dm_wave))
		else:
			_draw_rrect_filled(Rect2(-4.2, -4.2, w + 8.4, h + 8.4), r + 3.4, Color("#E11D48", 0.18 + 0.13 * dm_wave))
	elif _filter_highlighted:
		var fh_pulse := 0.22 + 0.12 * sin(_anim_time * 4.2)
		_draw_rrect_filled(Rect2(-4.0, -4.0, w + 8.0, h + 8.0), r + 3.5, Color(_filter_highlight_color.r, _filter_highlight_color.g, _filter_highlight_color.b, fh_pulse))
	elif tag_match:
		var tm_pulse := 0.38 + 0.18 * sin(_anim_time * 4.6)
		var tm_col := GameDBType.tag_color(_highlighted_tag_key)
		_draw_rrect_filled(Rect2(-4.5, -4.5, w + 9.0, h + 9.0), r + 4.0, Color(tm_col.r, tm_col.g, tm_col.b, tm_pulse))
	elif _selected:
		var sel_pulse := 0.32 + 0.12 * sin(_anim_time * 3.8)
		_draw_rrect_filled(Rect2(-3.5, -3.5, w + 7.0, h + 7.0), r + 3.0, Color("#D97706" if _card_kind == "card" else "#286684", sel_pulse))
	elif _playable and (_hovered or _elevated):
		_draw_rrect_filled(Rect2(-2.5, -2.5, w + 5.0, h + 5.0), r + 2.0, Color(accent_col.r, accent_col.g, accent_col.b, 0.28))

	# 三色牌与八角色独立彩色卡纸厚度底边（2.8px）与骨瓷面区分
	var edge_col := Color("#8898AC")
	var paper_col := GameDBType.COL_PORCELAIN
	match _card_type:
		"green":
			edge_col = Color("#468570")
			paper_col = Color("#F6F5F0") if _playable else Color("#ECEEEB")
		"blue":
			edge_col = Color("#48698E")
			paper_col = Color("#EEF2F7") if _playable else Color("#E4EAF1")
		"red":
			edge_col = Color("#A85463")
			paper_col = Color("#FAF1F2") if _playable else Color("#F1E6E8")
		"role":
			var liv := GameDBType.get_role_livery(_card_id)
			edge_col = (liv["primary"] as Color).lerp(Color("#64748B"), 0.28)
			paper_col = liv["paper_bg"] as Color
		"talent":
			edge_col = Color("#7B68B2")
			paper_col = Color("#F5F3FA")

	_draw_rrect_filled(Rect2(0.0, 2.8, w, h), r, edge_col)
	_draw_rrect_filled(Rect2(0.0, 0.0, w, h), r, paper_col)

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
	_draw_rrect_stroke(Rect2(0.5, 0.5, w - 1.0, h - 1.0), r, outer_border, 2.3 if (_discard_mark_active or _selected or _hovered) else 1.6)
	# 顶缘 1.0px 受光白线，使浅色骨瓷卡牌在浅色冷瓷桌面上刀锋分明
	draw_line(Vector2(r * 0.85, 1.0), Vector2(w - r * 0.85, 1.0), Color(1.0, 1.0, 1.0, 0.82), 1.0, true)

	if _newly_drawn and not _discard_mark_active:
		_draw_newly_drawn_corner_star(w)

	if _filter_highlighted:
		_draw_rrect_stroke(Rect2(-1.5, -1.5, w + 3.0, h + 3.0), r + 1.5, _filter_highlight_color, 2.2)

	if _discard_mark_active:
		_draw_discard_lock_visual(w, h, r)
	elif _selected:
		var chk_c := Vector2(w - 14.0, h - 14.0)
		draw_circle(chk_c, 9.5, Color("#D97706"))
		draw_arc(chk_c, 9.5, 0.0, TAU, 24, Color("#FFFFFF"), 1.5, true)
		draw_polyline(PackedVector2Array([
			chk_c + Vector2(-4.2, 0.2),
			chk_c + Vector2(-1.2, 3.2),
			chk_c + Vector2(4.5, -3.2)
		]), Color("#FFFFFF"), 2.1, true)
		if _card_kind == "card" and not _hide_top_selected_pill and _db().font_bold != null:
			var top_tab := Rect2(w * 0.5 - 27.0, -12.0, 54.0, 19.0)
			_draw_rrect_filled(top_tab, 9.5, Color("#D97706"))
			_draw_rrect_stroke(top_tab, 9.5, Color("#FEF08A"), 1.4)
			draw_string(_db().font_bold, Vector2(top_tab.position.x, top_tab.position.y + 13.5), "✓ 已选", HORIZONTAL_ALIGNMENT_CENTER, 54.0, 10, Color("#FFFFFF"))

	# 悬停补充说明与原著台词统一在侧边详情框展示，接入全局层时避免重复绘制
	if not use_external_hover_overlay and (_hovered or _show_quote):
		_draw_side_detail_pod(w)

func _draw_shadow_layers(w: float, h: float, r: float) -> void:
	var t := _effective_elevation()
	var uv_shift := (-(_pointer_uv - Vector2(0.5, 0.5)) * 7.0) * _hover_amount
	# 远距漫射柔影（平摊贴桌态为近距漫射软影 Color(0.07, 0.11, 0.18, 0.11)，提牌离桌平滑展开至最大偏移 (6.0, 19.0)）
	var far_pos := Vector2(-1.2, 2.6).lerp(Vector2(6.0, 19.0), t) + uv_shift
	var far_sz := Vector2(w + 2.4, h + 3.2).lerp(Vector2(w + 2.0, h + 2.8), t)
	var far_col := Color(0.07, 0.11, 0.18, 0.11)
	_draw_rrect_filled(Rect2(far_pos, far_sz), r + lerpf(1.0, 2.6, t), far_col)

	# 中距过渡漫射影（随离桌高度 t 连续浮现）
	if t > 0.01:
		var mid_pos := Vector2(0.8, 2.4).lerp(Vector2(3.5, 11.4), t) + uv_shift * 0.65
		var mid_sz := Vector2(w + 0.8, h + 2.8)
		_draw_rrect_filled(Rect2(mid_pos, mid_sz), r + lerpf(0.5, 1.5, t), Color(0.05, 0.08, 0.13, 0.16 * t))

	# 1.4px 紧实接触暗影 Color(0.05, 0.08, 0.13, 0.24)，离桌时平滑过渡为近距底影
	var near_pos := Vector2(-0.6, 1.4).lerp(Vector2(1.5, 5.0), t) + uv_shift * 0.25
	var near_sz := Vector2(w + 1.2, h + 2.8).lerp(Vector2(w + 0.4, h + 2.8), t)
	var near_col := Color(0.05, 0.08, 0.13, lerpf(0.24, 0.20, t))
	_draw_rrect_filled(Rect2(near_pos, near_sz), r + 0.4, near_col)

func _draw_newly_drawn_outer_halo(w: float, h: float, r: float) -> void:
	var wave := 0.5 + 0.5 * sin(_anim_time * 3.4)
	_draw_rrect_filled(Rect2(-5.4, -5.4, w + 10.8, h + 10.8), r + 4.4, Color("#38BDF8", 0.13 + 0.12 * wave))
	_draw_rrect_filled(Rect2(-2.6, -2.6, w + 5.2, h + 5.2), r + 2.4, Color("#32C9DC", 0.24 + 0.16 * wave))
	_draw_rrect_stroke(Rect2(-1.0, -1.0, w + 2.0, h + 2.0), r + 1.0, Color("#32C9DC", 0.58 + 0.28 * wave), 1.3)

func _draw_newly_drawn_corner_star(w: float) -> void:
	var wave := 0.5 + 0.5 * sin(_anim_time * 3.8)
	var c := Vector2(w - 5.2, 5.2)
	var outer_r := 3.75
	var inner_r := 1.15
	draw_circle(c, 5.2, Color("#38BDF8", 0.26 + 0.20 * wave))
	var pts := PackedVector2Array()
	for i in range(8):
		var ang := float(i) * PI * 0.25 - PI * 0.5
		var rad := outer_r if (i % 2 == 0) else inner_r
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, Color("#E0F7FA").lerp(Color("#32C9DC"), 0.28 * (1.0 - wave)))

func _draw_discard_lock_visual(w: float, h: float, r: float) -> void:
	var is_sta := _discard_mark_mode == "stamina"
	var frame_col := Color("#D97706") if is_sta else Color("#BE344B")
	var inner_col := Color("#FBBF24", 0.55) if is_sta else Color("#E11D48", 0.48)
	_draw_rrect_stroke(Rect2(2.6, 2.6, w - 5.2, h - 5.2), maxf(4.0, r - 2.0), inner_col, 1.0)

	var chk_c := Vector2(w - 14.0, h - 14.0)
	draw_circle(chk_c + Vector2(0.0, 1.2), 10.2, Color(0.04, 0.06, 0.10, 0.34))
	draw_circle(chk_c, 9.8, frame_col)
	draw_arc(chk_c, 9.8, 0.0, TAU, 28, Color("#FFFFFF"), 1.6, true)
	draw_arc(chk_c, 7.2, 0.0, TAU, 24, Color("#FFFFFF", 0.36), 0.9, true)
	draw_polyline(PackedVector2Array([
		chk_c + Vector2(-4.2, 0.2),
		chk_c + Vector2(-1.2, 3.2),
		chk_c + Vector2(4.5, -3.2)
	]), Color("#FFFFFF"), 2.2, true)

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
	var title_x := 11.0
	var title_col := Color("#FFFFFF")

	if _card_kind == "card":
		if _in_play_mode:
			var marker_col := Color("#6EE7B7") if _card_type == "green" else (Color("#FDA4AF") if _card_type == "red" else Color("#93C5FD"))
			var mc := Vector2(5.5, 19.0)
			var mr := 3.0
			draw_colored_polygon(PackedVector2Array([
				mc + Vector2(0.0, -mr),
				mc + Vector2(mr, 0.0),
				mc + Vector2(0.0, mr),
				mc + Vector2(-mr, 0.0)
			]), marker_col)
			title_x = 10.0
		else:
			var disp_cost := _roller_override_cost if _roller_override_cost >= 0 else _effective_cost
			var discounted := (disp_cost < _base_cost) or _roller_zero_mint
			var pop_s := 1.0 + (0.24 * sin(_roller_pop_t * PI) if _roller_pop_t < 1.0 else 0.0)
			var sh_center := Vector2(20.5, 19.2)
			var sh_rect := Rect2(sh_center - Vector2(16.0, 16.0) * pop_s, Vector2(32.0, 32.0) * pop_s)
			var oct_rect_c := Rect2(sh_center - Vector2(15.5, 15.5) * pop_s, Vector2(31.0, 31.0) * pop_s)
			if discounted:
				if _roller_zero_mint or disp_cost == 0:
					GameDBType.draw_octagon_badge(self, oct_rect_c.grow(2.2), Color("#10B981", 0.28), Color("#6EE7B7", 0.90), 1.4)
				var mint_tex: Texture2D = _db().get_icon("plate_stamina_mint")
				if mint_tex != null:
					draw_texture_rect(mint_tex, sh_rect, false)
				else:
					GameDBType.draw_octagon_badge(self, oct_rect_c, Color("#D1FAE5"), Color("#10B981"), 2.0)
			else:
				var gold_tex: Texture2D = _db().get_icon("plate_stamina_gold")
				if gold_tex != null:
					draw_texture_rect(gold_tex, sh_rect, false)
				else:
					GameDBType.draw_octagon_badge(self, oct_rect_c, Color("#FEF3C7"), Color("#D97706"), 2.0)

			var num_fg := Color("#064E3B") if discounted else Color("#181B20")
			var num_out := Color("#ECFDF5") if discounted else Color("#FEF9C3")
			if _roller_anim_t < 1.0 and _roller_prev_cost != disp_cost:
				var u_roll := clampf(_roller_anim_t, 0.0, 1.0)
				_draw_centered_num(
					sh_center + Vector2(0.0, -7.5 * u_roll),
					str(_roller_prev_cost),
					16,
					Color(num_fg.r, num_fg.g, num_fg.b, 1.0 - u_roll),
					Color(num_out.r, num_out.g, num_out.b, (1.0 - u_roll) * 0.85)
				)
				_draw_centered_num(
					sh_center + Vector2(0.0, 7.5 * (1.0 - u_roll)),
					str(disp_cost),
					17,
					Color(num_fg.r, num_fg.g, num_fg.b, u_roll),
					Color(num_out.r, num_out.g, num_out.b, u_roll)
				)
			else:
				_draw_centered_num(sh_center, str(disp_cost), 17, num_fg, num_out)
			title_x = 40.0
	elif _card_kind == "talent":
		var mem_tex: Texture2D = _db().get_res_icon("psy")
		if mem_tex != null:
			draw_texture_rect(mem_tex, Rect2(8.0, 8.0, 22.0, 22.0), false)
		title_x = 34.0
	elif _card_kind == "role":
		title_x = 12.0

	var card_title := _clean_text(String(_data.get("name", "")))
	if _card_kind == "role" and card_title.find("·") >= 0:
		var parts_r := card_title.split("·")
		card_title = parts_r[parts_r.size() - 1].strip_edges()

	var tags: Array = _data.get("tags", [])
	var hdr_entries: Array[Dictionary] = []
	var can_expand_all := (
		tags.size() <= 3
		or (tags.size() == 4 and (card_title.length() <= 5 or _in_play_mode))
		or (tags.size() == 5 and (card_title.length() <= 3 or _in_play_mode))
	)
	if can_expand_all:
		for raw_ht in tags:
			hdr_entries.append({"tag": String(raw_ht), "count": 1})
	else:
		var h_counts: Dictionary = {}
		var h_order: Array[String] = []
		for raw_ht2 in tags:
			var htk := String(raw_ht2)
			if not h_counts.has(htk):
				h_counts[htk] = 0
				h_order.append(htk)
			h_counts[htk] = int(h_counts[htk]) + 1
		if h_order.size() < tags.size():
			for htk2 in h_order:
				if hdr_entries.size() < 3:
					hdr_entries.append({"tag": htk2, "count": int(h_counts[htk2])})
		else:
			for hi0 in range(mini(tags.size(), 4)):
				hdr_entries.append({"tag": String(tags[hi0]), "count": 1})

	var tag_count := hdr_entries.size()
	var tight_hdr := (tag_count >= 4) or (tag_count >= 3 and card_title.length() >= 6)
	if tight_hdr and _card_kind == "card" and not _in_play_mode:
		title_x = 37.5
	var tag_sz := 27.5
	var tag_step := 28.5
	if tag_count >= 5:
		tag_sz = 23.4 if _in_play_mode else 21.2
		tag_step = 22.6 if _in_play_mode else 20.4
	elif tag_count == 4:
		tag_sz = 24.0 if _in_play_mode else 22.0
		tag_step = 23.4 if _in_play_mode else 21.2
	elif tight_hdr:
		tag_sz = 23.8
		tag_step = 23.2
	elif tag_count >= 3:
		tag_sz = 25.5
		tag_step = 25.2
	var right_limit := w - 3.8 if tag_count >= 4 else (w - 4.0 if tight_hdr else w - 4.5)
	var pulse := 0.5 + 0.5 * sin(_anim_time * 4.5)
	var cur_right_x := right_limit

	for i in range(tag_count):
		var hent: Dictionary = hdr_entries[tag_count - 1 - i]
		var t_key := String(hent["tag"])
		var t_cnt := int(hent["count"])
		var t_tex: Texture2D = _db().get_tag_icon(t_key)
		var tx := cur_right_x - tag_sz
		var ty := (37.0 - tag_sz) * 0.5
		var tc_center := Vector2(tx + tag_sz * 0.5, ty + tag_sz * 0.5)
		_header_tag_rects.append({"tag": t_key, "rect": Rect2(tx - 2.0, ty - 2.0, tag_sz + 4.0, tag_sz + 4.0)})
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
		if t_cnt > 1:
			var pill_r := Rect2(tx + tag_sz - 12.5, ty + tag_sz - 10.5, 14.5, 11.5)
			_draw_rrect_filled(pill_r, 3.5, Color("#181B20", 0.94))
			_draw_rrect_stroke(pill_r, 3.5, Color("#FBBF24", 0.92), 1.0)
			_draw_centered_num(pill_r.position + pill_r.size * 0.5, "×%d" % t_cnt, 9, Color("#FEF08A"), Color(0, 0, 0, 0))
		if _highlighted_tag_key == t_key or _hovered_tag_key == t_key:
			draw_arc(tc_center, tag_sz * 0.5 + 2.8, 0.0, TAU, 28, Color("#FEF08A"), 2.2, true)
		cur_right_x -= tag_step

	var tags_left_x := cur_right_x - (1.8 if tight_hdr else 3.0) if tag_count > 0 else w - 8.0
	var avail_title_w := maxf(40.0, tags_left_x - title_x)

	if _db().font_bold != null and card_title != "":
		var t_fsz := 16 if _card_kind == "role" else 15
		if card_title.length() >= 7 or (card_title.length() >= 5 and avail_title_w < 68.0):
			t_fsz = 12
		elif card_title.length() >= 5 or (card_title.length() >= 4 and avail_title_w < 78.0):
			t_fsz = 13
		while t_fsz > 10 and _db().font_bold.get_string_size(card_title, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fsz).x > avail_title_w + 1.5:
			t_fsz -= 1
		draw_string(
			_db().font_bold,
			Vector2(title_x, 24.5),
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
		var t_str := "×" + str(_tokens)
		var t_fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
		var t_str_w := t_fnt.get_string_size(t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x if t_fnt != null else 18.0
		var pill_w := maxf(38.0, t_str_w + 22.0)
		var pill := Rect2(rect.end.x - pill_w - 4.5, rect.position.y + 4.5, pill_w, 17.5)
		_draw_rrect_filled(pill, 5.0, Color("#181C24", 0.92))
		_draw_rrect_stroke(pill, 5.0, Color("#FBBF24", 0.88), 1.0)
		_draw_square_amber_token(Vector2(pill.position.x + 4.0, pill.position.y + 3.2), 11.0, false)
		if t_fnt != null:
			draw_string(t_fnt, Vector2(pill.position.x + 17.5, pill.position.y + 13.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#FEF3C7"))

	_draw_left_spine_badges(rect)


func _draw_left_spine_badges(rect: Rect2) -> void:
	# 仅当卡牌处于紧凑扇形手牌中被右侧邻牌遮挡（且未悬停放大）时，才在左脊露出纯图形徽章与鎏金高分章
	# 单张完整展示（选配、图鉴、平铺网格、终局、悬停态）时完全隐藏，彻底释放插画窗呼吸感
	if _card_kind != "card" or not _spine_occluded or _hovered or _selected:
		return
	var raw_tags: Array = _data.get("tags", [])
	var spine_tags: Array[String] = []
	var spine_tag_counts: Dictionary = {}
	for t in raw_tags:
		var ts := String(t)
		spine_tag_counts[ts] = int(spine_tag_counts.get(ts, 0)) + 1
		if ts != "event" and not spine_tags.has(ts) and spine_tags.size() < 2:
			spine_tags.append(ts)
	if spine_tags.is_empty() and not raw_tags.is_empty():
		spine_tags.append(String(raw_tags[0]))

	var has_finisher := is_vp_finisher()
	var max_spine_tags := 1 if (has_finisher or not _req_chip_items.is_empty()) else 2
	if spine_tags.size() > max_spine_tags:
		spine_tags = spine_tags.slice(0, max_spine_tags)
	var item_cnt := spine_tags.size() + (1 if has_finisher else 0)
	if item_cnt == 0:
		return

	var bsz := 16.4 if item_cnt >= 2 else 18.4
	var step_y := bsz + 2.4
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
		var st_cnt := int(spine_tag_counts.get(tk, 1))
		if st_cnt > 1:
			var sp_pill := Rect2(cx - 1.0, cy + 0.5, 13.5, 10.5)
			_draw_rrect_filled(sp_pill, 3.0, Color("#181B20", 0.95))
			_draw_rrect_stroke(sp_pill, 3.0, Color("#FBBF24", 0.90), 0.9)
			_draw_centered_num(sp_pill.position + sp_pill.size * 0.5, "×%d" % st_cnt, 8, Color("#FEF08A"), Color(0, 0, 0, 0))
		if _highlighted_tag_key == tk or _hovered_tag_key == tk:
			draw_arc(Vector2(cx, cy), bsz * 0.5 + 2.1, 0.0, TAU, 20, Color("#FEF08A"), 1.8, true)
		cy += step_y

	if has_finisher:
		var vp_d: Dictionary = _data.get("vp", {})
		var crest_r := Rect2(cx - 9.4, cy - bsz * 0.5 - 0.4, 18.8, bsz + 0.8)
		var pulse_g := 0.5 + 0.5 * sin(_anim_time * 3.6)
		GameDBType.draw_octagon_badge(self, Rect2(crest_r.position - Vector2(1.2, 1.2), crest_r.size + Vector2(2.4, 2.4)), Color("#FBBF24", 0.22 + 0.16 * pulse_g), Color(0, 0, 0, 0), 0.0)
		GameDBType.draw_octagon_badge(self, crest_r, Color("#78350F").lerp(Color("#B45309"), 0.55), Color("#FDE68A"), 1.5)
		if vp_d.has("perTag"):
			var pt_k := ""
			if typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
				pt_k = String((vp_d["perTag"] as Dictionary).get("tag", ""))
			else:
				pt_k = String(vp_d["perTag"])
			var pt_ic := _db().get_tag_icon(pt_k)
			if pt_ic != null:
				draw_texture_rect(pt_ic, Rect2(cx - 6.6, cy - 6.6, 13.2, 13.2), false)
		elif vp_d.has("perBond"):
			var b_ic := _db().get_res_icon("bond")
			if b_ic != null:
				draw_texture_rect(b_ic, Rect2(cx - 6.5, cy - 6.5, 13.0, 13.0), false)
		elif vp_d.has("perSanity"):
			var s_ic := _db().get_res_icon("sanity")
			if s_ic != null:
				draw_texture_rect(s_ic, Rect2(cx - 6.5, cy - 6.5, 13.0, 13.0), false)
		elif vp_d.has("perSettledEvent"):
			var ev_ic := _db().get_tag_icon("event")
			if ev_ic != null:
				draw_texture_rect(ev_ic, Rect2(cx - 6.5, cy - 6.5, 13.0, 13.0), false)
		elif vp_d.has("perAllAutonomySeats") or vp_d.has("perOwnAutonomySeats"):
			var st_ic := _db().get_res_icon("seat")
			if st_ic != null:
				draw_texture_rect(st_ic, Rect2(cx - 6.5, cy - 6.5, 13.0, 13.0), false)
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
	var sta_box := Rect2(vital_rect.position.x, vital_rect.position.y, vital_rect.size.x, 24.5)
	var san_box := Rect2(vital_rect.position.x, vital_rect.position.y + 27.0, vital_rect.size.x, 24.5)

	_draw_rrect_filled(sta_box, 5.0, dark_col)
	_draw_rrect_stroke(sta_box, 5.0, Color("#D97706", 0.78), 1.0)
	var sta_tex: Texture2D = _db().get_res_icon("stamina")
	if sta_tex != null:
		draw_texture_rect(sta_tex, Rect2(sta_box.position.x + 4.5, sta_box.position.y + 3.5, 17.5, 17.5), false)
	if _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(sta_box.position.x + 24.0, sta_box.position.y + 17.0), "体力", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 12, Color("#F1F5F9"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(sta_box.position.x + 48.0, sta_box.position.y + 18.0), str(sta), HORIZONTAL_ALIGNMENT_RIGHT, sta_box.size.x - 53.0, 16, Color("#FBBF24"))

	_draw_rrect_filled(san_box, 5.0, dark_col)
	_draw_rrect_stroke(san_box, 5.0, Color("#14B8A6", 0.78), 1.0)
	var san_tex: Texture2D = _db().get_res_icon("sanity")
	if san_tex != null:
		draw_texture_rect(san_tex, Rect2(san_box.position.x + 4.5, san_box.position.y + 3.5, 17.5, 17.5), false)
	if _db().font_bold != null:
		draw_string(_db().font_bold, Vector2(san_box.position.x + 24.0, san_box.position.y + 17.0), "理智", HORIZONTAL_ALIGNMENT_LEFT, 34.0, 12, Color("#F1F5F9"))
	if _db().font_num != null:
		draw_string(_db().font_num, Vector2(san_box.position.x + 48.0, san_box.position.y + 18.0), str(san), HORIZONTAL_ALIGNMENT_RIGHT, san_box.size.x - 53.0, 16, Color("#5EEAD4"))

	var bonus_chips: Array[Dictionary] = []
	var attrs: Dictionary = _data.get("startingAttributes", {})
	for ak in GameDBType.ATTR_ORDER:
		if attrs.has(ak) and int(attrs[ak]) != 0:
			var av := int(attrs[ak])
			var sgn := "+" if av > 0 else ""
			bonus_chips.append({
				"is_attr": true,
				"icon": String(ATTR_TO_RES.get(ak, "stamina")),
				"label": (_db().attr_label(ak) + sgn + str(av)) if attrs.size() + int(_data.get("startingResources", {}).size()) <= 1 else (sgn + str(av)),
				"neg": av < 0
			})
	var sres: Dictionary = _data.get("startingResources", {})
	for rk in GameDBType.RES_ORDER:
		if sres.has(rk) and int(sres[rk]) != 0:
			var rv := int(sres[rk])
			bonus_chips.append({
				"is_attr": false,
				"icon": rk,
				"label": "+" + str(rv),
				"neg": false
			})

	var col_w := (vital_rect.size.x - 3.0) * 0.5
	for bi in range(mini(bonus_chips.size(), 4)):
		var bc: Dictionary = bonus_chips[bi]
		var lbl := String(bc["label"])
		var cw := col_w if bonus_chips.size() > 1 else minf(vital_rect.size.x, 72.0)
		var col_idx := bi % 2
		var row_idx := int(bi / 2.0)
		var bx := vital_rect.position.x + float(col_idx) * (col_w + 3.0)
		var by := vital_rect.position.y + 53.5 + float(row_idx) * 17.5
		var brect := Rect2(bx, by, cw, 17.0)
		if bool(bc["is_attr"]):
			_draw_rrect_filled(brect, 4.0, dark_col)
			_draw_rrect_stroke(brect, 4.0, Color("#F43F5E") if bool(bc["neg"]) else acc_col, 1.0)
		else:
			_draw_rrect_filled(brect, 4.0, (liv["secondary"] as Color))
			_draw_rrect_stroke(brect, 4.0, prim_col, 1.0)
		var btex: Texture2D = _db().get_res_icon(String(bc["icon"]))
		if btex != null:
			draw_texture_rect(btex, Rect2(bx + 3.0, by + 1.8, 13.5, 13.5), false)
		if _db().font_bold != null:
			var fg_c := Color("#FDA4AF") if bool(bc["neg"]) else (Color("#F8FAFC") if bool(bc["is_attr"]) else Color("#181B20"))
			draw_string(_db().font_bold, Vector2(bx + 18.0, by + 13.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, cw - 19.0, 11, fg_c)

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
	if not _in_play_mode and not _req_chip_items.is_empty():
		var req_rect := Rect2(8.0, 104.5, w - 16.0, 23.5)
		var eff_req_state := "neutral" if _req_chip_force_grey else _req_state
		if _req_chip_flip_t < 1.0:
			var flip_glow := 1.0 - _req_chip_flip_t
			_draw_rrect_filled(req_rect.grow(3.0 * flip_glow), 7.0, Color("#34D399", 0.36 * flip_glow))
		if eff_req_state == "met":
			_draw_rrect_filled(req_rect, 5.0, Color("#E4F5EC"))
			_draw_rrect_stroke(req_rect, 5.0, Color("#1F7A5C", 0.85), 1.1)
			_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 19.0, req_rect.size.y), 4.5, Color("#1F7358"))
			draw_polyline(PackedVector2Array([
				req_rect.position + Vector2(5.0, 12.0),
				req_rect.position + Vector2(8.4, 15.6),
				req_rect.position + Vector2(14.0, 8.0)
			]), Color("#FFFFFF"), 2.0, true)
		elif eff_req_state == "unmet":
			_draw_rrect_filled(req_rect, 5.0, Color("#FFF1F2"))
			_draw_rrect_stroke(req_rect, 5.0, Color("#E11D48", 0.90), 1.2)
			_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 19.0, req_rect.size.y), 4.5, Color("#BE123C"))
			draw_line(req_rect.position + Vector2(6.0, 8.2), req_rect.position + Vector2(13.0, 15.2), Color("#FFFFFF"), 2.0, true)
			draw_line(req_rect.position + Vector2(13.0, 8.2), req_rect.position + Vector2(6.0, 15.2), Color("#FFFFFF"), 2.0, true)
		else:
			_draw_rrect_filled(req_rect, 5.0, Color("#EEF2F7"))
			_draw_rrect_stroke(req_rect, 5.0, Color("#94A3B8", 0.88), 1.0)
			_draw_rrect_filled(Rect2(req_rect.position.x, req_rect.position.y, 19.0, req_rect.size.y), 4.5, Color("#475569"))
			if _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(req_rect.position.x + 4.5, req_rect.position.y + 16.0), "◆", HORIZONTAL_ALIGNMENT_CENTER, 10.0, 10, Color("#F8FAFC"))

		var req_body_x := req_rect.position.x + 21.0
		var req_body_w := req_rect.size.x - 23.0
		var req_sx := req_body_x + maxf(2.0, (req_body_w - _req_chips_total_w) * 0.5)
		_draw_chip_row(_req_chip_items, Vector2(req_sx, req_rect.position.y + 2.0), 19.5)

	var panel_top := _compute_rules_top_y()
	var panel_bot := 246.0 if _card_kind == "role" else 240.0
	var rule_rect := Rect2(8.0, panel_top, w - 16.0, panel_bot - panel_top)
	var rule_bg := Color("#FCFBF8") if _card_type != "blue" else Color("#F6F8FB")
	_draw_rrect_filled(rule_rect, 6.0, rule_bg)
	_draw_rrect_stroke(rule_rect, 6.0, Color("#CBD5E1"), 1.0)

	if _card_kind == "role":
		GameDBType.draw_role_crest(self, rule_rect.position + rule_rect.size * 0.5, 34.0, _card_id, 0.11)

	var cur_y := rule_rect.position.y + 4.5
	var max_y := rule_rect.end.y - 2.5

	if _card_kind == "talent" and not _talent_formula_rows.is_empty():
		var tf_chip_h := 26.0 if (_talent_formula_rows.size() == 1 and (_talent_formula_rows[0]["items"] as Array).size() <= 3) else 23.0
		var tf_step_y := tf_chip_h + 3.0
		var tf_h := float(_talent_formula_rows.size()) * tf_step_y + 6.0
		var extra_y := 0.0
		if _rule_blocks.is_empty():
			extra_y = maxf(0.0, ((max_y - cur_y) - tf_h) * 0.35)
		var tf_box := Rect2(rule_rect.position.x + 4.0, cur_y + extra_y, rule_rect.size.x - 8.0, tf_h)
		_draw_rrect_filled(tf_box, 5.5, Color("#EDE9FE"))
		_draw_rrect_stroke(tf_box, 5.5, Color("#A78BFA", 0.82), 1.1)
		var ry := tf_box.position.y + 3.5
		for row in _talent_formula_rows:
			var r_items: Array = row["items"]
			var r_w := float(row["total_w"])
			var start_x := rule_rect.position.x + (rule_rect.size.x - r_w) * 0.5
			_draw_chip_row(r_items, Vector2(start_x, ry), tf_chip_h)
			ry += tf_step_y
		cur_y = tf_box.end.y + 6.0
	elif _card_kind == "card" and not _rule_blocks.is_empty():
		var spare := (max_y - cur_y) - _rules_total_h
		if spare > 8.0:
			cur_y += minf(22.0, spare * 0.42)

	for blk in _rule_blocks:
		var bh := float(blk["height"])
		if cur_y + 8.0 > max_y:
			break
		var kind := String(blk["kind"])
		var tp: TextParagraph = blk.get("tp", null)
		var chip_rows: Array = blk.get("chip_rows", [])
		var chip_h := float(blk.get("chip_h", 23.0))
		var chips_h := float(blk.get("chips_h", 0.0))

		var bg_h := minf(bh, max_y - cur_y)
		var text_col := GameDBType.COL_INK
		var blk_box := Rect2(rule_rect.position.x + 3.0, cur_y - 0.5, rule_rect.size.x - 6.0, bg_h)
		if kind == "passive":
			_draw_rrect_filled(blk_box, 5.0, Color("#E8EFF8"))
			draw_rect(Rect2(blk_box.position.x, blk_box.position.y, 3.2, bg_h), Color("#2563EB"))
			text_col = Color("#16325C")
		elif kind == "action":
			_draw_rrect_filled(blk_box, 5.0, Color("#E3F4EE"))
			draw_rect(Rect2(blk_box.position.x, blk_box.position.y, 3.2, bg_h), Color("#1F7358"))
			text_col = Color("#114232")
		elif kind == "immediate" and not chip_rows.is_empty():
			_draw_rrect_filled(blk_box, 5.0, Color("#FFFFFF", 0.94))
			_draw_rrect_stroke(blk_box, 5.0, Color("#DCE4EE"), 1.0)
		elif kind == "redeem":
			_draw_rrect_filled(blk_box, 5.0, Color("#FEF3C7", 0.92))
			_draw_rrect_stroke(blk_box, 5.0, Color("#F59E0B", 0.85), 1.0)
			text_col = Color("#78350F")
		elif kind == "vp":
			_draw_rrect_filled(blk_box, 5.0, Color("#FEF9C3", 0.78))
			_draw_rrect_stroke(blk_box, 5.0, Color("#EAB308", 0.65), 1.0)
			text_col = Color("#713F12")
		elif kind == "note":
			text_col = Color("#334155")

		var content_y := cur_y + 2.2
		if tp == null and not chip_rows.is_empty():
			content_y = cur_y + maxf(1.8, (bg_h - (chips_h - 1.2)) * 0.5)
		if not chip_rows.is_empty():
			for crow in chip_rows:
				if content_y + chip_h > max_y + 2.0:
					break
				var c_items: Array = crow["items"]
				var c_w := float(crow["total_w"])
				var centered_x := rule_rect.position.x + maxf(5.0, (rule_rect.size.x - c_w) * 0.5)
				_draw_chip_row(c_items, Vector2(centered_x, content_y), chip_h)
				content_y += chip_h + 2.4
			content_y = cur_y + chips_h + 1.5

		if tp != null and content_y + 6.0 <= max_y:
			var tp_x := rule_rect.position.x + (rule_rect.size.x - tp.width) * 0.5
			tp.draw(get_canvas_item(), Vector2(tp_x, content_y), text_col)

		cur_y += bh + _rules_blk_gap

func _draw_chip_row(items: Array, origin: Vector2, chip_h: float) -> void:
	var cx := origin.x
	var cy := origin.y
	var gap := 4.5
	for raw_item in items:
		var ch: Dictionary = raw_item
		var cw := float(ch.get("w", 32.0))
		_draw_single_formula_chip(ch, Rect2(cx, cy, cw, chip_h))
		cx += cw + gap

func _draw_single_formula_chip(ch: Dictionary, rect: Rect2) -> void:
	var kind := String(ch["kind"])
	var txt := String(ch.get("text", ""))
	var pref := String(ch.get("prefix", ""))
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var bold_fnt: Font = _db().font_bold if _db().font_bold != null else fnt
	var fsz := _chip_font_size(rect.size.y)

	match kind:
		"attr":
			var neg := bool(ch.get("neg", false))
			_draw_rrect_filled(rect, 5.0, Color("#1A2230"))
			_draw_rrect_stroke(rect, 5.0, Color("#F43F5E" if neg else "#60A5FA"), 1.3)
			_draw_rrect_stroke(Rect2(rect.position + Vector2(1.8, 1.8), rect.size - Vector2(3.6, 3.6)), 3.6, Color("#CD8C42", 0.92), 1.0)
			var ic_sz := rect.size.y - 5.2
			var atex: Texture2D = _db().get_res_icon(String(ch.get("res", "stamina")))
			if atex != null:
				draw_texture_rect(atex, Rect2(rect.position.x + 3.8, rect.position.y + (rect.size.y - ic_sz) * 0.5, ic_sz, ic_sz), false)
			if fnt != null:
				var num_col := Color("#FDA4AF") if neg else Color("#FDE68A")
				draw_string(fnt, Vector2(rect.position.x + ic_sz + 5.8, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - ic_sz - 6.0, fsz, num_col)

		"res":
			_draw_rrect_filled(rect, rect.size.y * 0.45, ch["bg"] as Color)
			_draw_rrect_stroke(rect, rect.size.y * 0.45, ch["border"] as Color, 1.2)
			var ic_sz2 := rect.size.y - 3.6
			var ikey := String(ch.get("icon", "stamina"))
			var rtex: Texture2D = _db().get_icon(ikey) if bool(ch.get("raw_icon", false)) else _db().get_res_icon(ikey)
			if txt == "":
				if rtex != null:
					draw_texture_rect(rtex, Rect2(rect.position.x + (rect.size.x - ic_sz2) * 0.5, rect.position.y + (rect.size.y - ic_sz2) * 0.5, ic_sz2, ic_sz2), false)
			else:
				if rtex != null:
					draw_texture_rect(rtex, Rect2(rect.position.x + 3.0, rect.position.y + (rect.size.y - ic_sz2) * 0.5, ic_sz2, ic_sz2), false)
				if fnt != null:
					draw_string(fnt, Vector2(rect.position.x + ic_sz2 + 5.0, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - ic_sz2 - 5.0, fsz, ch["fg"] as Color)

		"token_box":
			var is_cost := bool(ch.get("is_cost", false))
			var x_cur := rect.position.x
			if pref != "" and fnt != null:
				var pw := fnt.get_string_size(pref, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				draw_string(fnt, Vector2(x_cur, rect.position.y + rect.size.y * 0.74), pref, HORIZONTAL_ALIGNMENT_LEFT, pw + 4.0, fsz, Color("#78350F"))
				x_cur += pw + 2.5
			var box_r := Rect2(x_cur, rect.position.y, rect.end.x - x_cur, rect.size.y)
			var bsz := rect.size.y - 4.8
			if txt == "":
				_draw_square_amber_token(Vector2(box_r.position.x + (box_r.size.x - bsz) * 0.5, box_r.position.y + (box_r.size.y - bsz) * 0.5), bsz, false)
			else:
				_draw_rrect_filled(box_r, 4.5, Color("#FFE4E6") if is_cost else Color("#FFFBEB"))
				_draw_rrect_stroke(box_r, 4.5, Color("#FB7185") if is_cost else Color("#F59E0B", 0.85), 1.2)
				_draw_square_amber_token(Vector2(box_r.position.x + 3.4, box_r.position.y + (box_r.size.y - bsz) * 0.5), bsz, false)
				if fnt != null:
					var x_off := bsz + 5.4
					draw_string(fnt, Vector2(box_r.position.x + x_off, box_r.position.y + box_r.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, box_r.size.x - x_off - 2.0, fsz, Color("#9F1239") if is_cost else Color("#92400E"))

		"discount":
			_draw_rrect_filled(rect, rect.size.y * 0.45, Color("#D1FAE5"))
			_draw_rrect_stroke(rect, rect.size.y * 0.45, Color("#10B981", 0.85), 1.2)
			var msz := rect.size.y - 3.4
			var mtex: Texture2D = _db().get_res_icon("stamina")
			if mtex != null:
				draw_texture_rect(mtex, Rect2(rect.position.x + 2.8, rect.position.y + (rect.size.y - msz) * 0.5, msz, msz), false)
			if fnt != null:
				draw_string(fnt, Vector2(rect.position.x + msz + 4.8, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - msz - 4.8, fsz, Color("#065F46"))

		"tag":
			var t_key := String(ch.get("tag", ""))
			var tsz := rect.size.y - 0.6
			if t_key == "psy" or t_key == "trust":
				var c_fill := Color("#3B0764") if t_key == "psy" else Color("#0C4A6E")
				GameDBType.draw_octagon_badge(self, Rect2(rect.position.x - 0.6, rect.position.y + (rect.size.y - tsz) * 0.5 - 0.6, tsz + 1.2, tsz + 1.2), c_fill, Color("#FBBF24"), 1.2)
			var ttex: Texture2D = _db().get_tag_icon(t_key)
			if ttex != null:
				draw_texture_rect(ttex, Rect2(rect.position.x, rect.position.y + (rect.size.y - tsz) * 0.5, tsz, tsz), false)

		"other_tags":
			_draw_rrect_filled(rect, rect.size.y * 0.45, Color("#E0E7FF"))
			_draw_rrect_stroke(rect, rect.size.y * 0.45, Color("#6366F1", 0.75), 1.1)
			var lbl_sz := 11 if rect.size.y >= 20.0 else 10
			var ox := rect.position.x + 4.5
			if bold_fnt != null:
				var lw := bold_fnt.get_string_size("其他", HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_sz).x
				draw_string(bold_fnt, Vector2(ox, rect.position.y + rect.size.y * 0.73), "其他", HORIZONTAL_ALIGNMENT_LEFT, lw + 4.0, lbl_sz, Color("#312E81"))
				ox += lw + 3.0
			var o_tgs: Array = ch.get("tags", [])
			var o_sz := rect.size.y - 3.6
			for oti in range(o_tgs.size()):
				if oti > 0 and bold_fnt != null:
					draw_string(bold_fnt, Vector2(ox, rect.position.y + rect.size.y * 0.73), "/", HORIZONTAL_ALIGNMENT_LEFT, 8.0, lbl_sz, Color("#4338CA"))
					ox += 6.5
				var o_tex: Texture2D = _db().get_tag_icon(String(o_tgs[oti]))
				if o_tex != null:
					draw_texture_rect(o_tex, Rect2(ox, rect.position.y + (rect.size.y - o_sz) * 0.5, o_sz, o_sz), false)
				ox += o_sz + 1.0

		"pill_badge":
			_draw_rrect_filled(rect, rect.size.y * 0.46, ch["bg"] as Color)
			_draw_rrect_stroke(rect, rect.size.y * 0.46, ch["border"] as Color, 1.1)
			if bold_fnt != null:
				var p_fsz := 12 if rect.size.y >= 21.0 else (11 if rect.size.y >= 18.5 else 10)
				draw_string(bold_fnt, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.73), txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, p_fsz, ch["fg"] as Color)

		"tag_math":
			var tm_key := String(ch.get("tag", "truth"))
			var tm_sz := rect.size.y - 1.5
			var x_tm := rect.position.x
			if pref != "" and fnt != null:
				var pw2 := fnt.get_string_size(pref, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				draw_string(fnt, Vector2(x_tm, rect.position.y + rect.size.y * 0.75), pref, HORIZONTAL_ALIGNMENT_LEFT, pw2 + 4.0, fsz, Color("#713F12"))
				x_tm += pw2 + 2.5
			var tm_tex: Texture2D = _db().get_tag_icon(tm_key)
			var tc := Vector2(x_tm + tm_sz * 0.5, rect.position.y + rect.size.y * 0.5)
			draw_circle(tc, tm_sz * 0.5 + 1.2, Color("#FFFFFF", 0.96))
			draw_arc(tc, tm_sz * 0.5 + 1.2, 0.0, TAU, 24, PhysicalCard.high_contrast_tag_color(tm_key), 1.4, true)
			if tm_tex != null:
				draw_texture_rect(tm_tex, Rect2(tc.x - tm_sz * 0.5, tc.y - tm_sz * 0.5, tm_sz, tm_sz), false)
			if fnt != null and txt != "":
				draw_string(fnt, Vector2(x_tm + tm_sz + 3.0, rect.position.y + rect.size.y * 0.75), txt, HORIZONTAL_ALIGNMENT_LEFT, rect.end.x - (x_tm + tm_sz + 2.0), fsz, Color("#1E293B"))

		"sym":
			if txt == "➔":
				var arr_tex: Texture2D = _db().get_icon("action_arrow")
				if arr_tex != null:
					var asz := minf(15.0, rect.size.y - 3.0)
					draw_texture_rect(arr_tex, Rect2(rect.position.x + (rect.size.x - asz) * 0.5, rect.position.y + (rect.size.y - asz) * 0.5, asz, asz), false, Color("#1E293B"))
				else:
					var cy := rect.position.y + rect.size.y * 0.5
					draw_line(Vector2(rect.position.x + 1.5, cy), Vector2(rect.end.x - 2.0, cy), Color("#1E293B"), 1.9, true)
			elif _db().font_bold != null:
				draw_string(_db().font_bold, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.74), txt, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fsz, Color("#475569"))

func _draw_square_amber_token(top_left: Vector2, box_sz: float, _unused_flag: bool = false) -> void:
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

# ==================== 6. 牌底档案栏与侧置悬浮气泡 ====================

func _draw_footer_section(w: float, h: float) -> void:
	var fy := h - 25.5
	var vp_plaque_w := _measure_vp_plaque_width()
	var vp_x := (w - 27.0 - vp_plaque_w) if (_selected or _discard_mark_active) else (w - 7.5 - vp_plaque_w)

	if _card_type == "role":
		var liv := GameDBType.get_role_livery(_card_id)
		var r_badge := String(liv.get("title", ""))
		if r_badge != "" and _db().font_bold != null:
			draw_string(_db().font_bold, Vector2(10.0, fy + 16.5), r_badge, HORIZONTAL_ALIGNMENT_LEFT, 96.0, 12, liv["primary"] as Color)

	if _can_redeem and _has_token_slot and _db().font_bold != null:
		var gain_sta_f := get_displayed_redeem_stamina_gain()
		var r_txt := "兑 +%d" % gain_sta_f
		var r_tw := _db().font_bold.get_string_size(r_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var rw := r_tw + 30.0
		_redeem_btn_rect = Rect2((w - rw) * 0.5, fy + 2.0, rw, 20.0)
		_draw_rrect_filled(_redeem_btn_rect, 10.0, Color("#B45309"))
		_draw_rrect_stroke(_redeem_btn_rect, 10.0, Color("#FBBF24"), 1.1)
		draw_string(_db().font_bold, Vector2(_redeem_btn_rect.position.x + 8.0, fy + 16.0), r_txt, HORIZONTAL_ALIGNMENT_LEFT, r_tw + 4.0, 11, Color("#FFFFFF"))
		var sta_ic_f: Texture2D = _db().get_res_icon("stamina")
		if sta_ic_f != null:
			draw_texture_rect(sta_ic_f, Rect2(_redeem_btn_rect.position.x + 10.0 + r_tw, fy + 5.2, 13.5, 13.5), false)
	elif _action_label != "" and _playable and _db().font_bold != null:
		var aw := _db().font_bold.get_string_size(_action_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 16.0
		var arect := Rect2((w - aw) * 0.5, fy + 2.0, aw, 20.0)
		_draw_rrect_filled(arect, 10.0, Color("#286684"))
		draw_string(_db().font_bold, Vector2(arect.position.x + 8.0, arect.position.y + 14.5), _action_label, HORIZONTAL_ALIGNMENT_LEFT, aw - 12.0, 11, Color("#FFFFFF"))

	if vp_plaque_w > 0.0:
		_draw_tm_vp_plaque(Rect2(vp_x, fy + 0.5, vp_plaque_w, 22.5))

	if _in_play_mode and has_wall_redeem_bonus_badge():
		var wall_anchor_f := _redeem_btn_rect if _redeem_btn_rect.size.x > 0.0 else Rect2(10.0, fy + 2.0, 34.0, 20.0)
		_draw_wall_daily_redeem_badge(wall_anchor_f)


func _draw_wall_daily_redeem_badge(anchor_rect: Rect2) -> void:
	if _wall_daily_bonus_total <= 0:
		return
	var anchor_pt := Vector2(
		clampf(anchor_rect.end.x - 6.0, 18.0, size.x - 16.0),
		clampf(anchor_rect.position.y - 2.0, 14.0, size.y - 11.0)
	)
	if _wall_daily_bonus_ready:
		var breath := 0.5 + 0.5 * sin(_anim_time * 4.4)
		var b_rect := Rect2(anchor_pt - Vector2(14.0, 8.0), Vector2(28.0, 16.0))
		GameDBType.draw_octagon_badge(self, b_rect.grow(1.8), Color("#10B981", 0.22 + 0.16 * breath), Color(0, 0, 0, 0), 0.0)
		GameDBType.draw_octagon_badge(self, b_rect, Color("#065F46"), Color("#34D399"), 1.4)
		var sta_tex: Texture2D = _db().get_res_icon("stamina")
		if sta_tex != null:
			draw_texture_rect(sta_tex, Rect2(b_rect.position.x + 2.4, b_rect.position.y + 3.0, 10.0, 10.0), false)
		var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
		if fnt != null:
			var b_str := "+%d" % _wall_daily_bonus_total
			draw_string(fnt, Vector2(b_rect.position.x + 12.2, b_rect.position.y + 11.8), b_str, HORIZONTAL_ALIGNMENT_CENTER, 14.5, 10, Color("#ECFDF5"))
	else:
		var shrink_u := clampf(_wall_badge_shrink_t, 0.0, 1.0)
		if shrink_u < 0.45:
			var s_live := lerpf(1.0, 0.36, shrink_u / 0.45)
			var b_shr := Rect2(anchor_pt - Vector2(14.0, 8.0) * s_live, Vector2(28.0, 16.0) * s_live)
			GameDBType.draw_octagon_badge(self, b_shr, Color("#065F46", 1.0 - shrink_u), Color("#34D399", 1.0 - shrink_u), 1.2)
		var dot_r := 4.5
		draw_circle(anchor_pt, dot_r, Color("#141923"))
		draw_arc(anchor_pt, dot_r, 0.0, TAU, 18, Color("#475569"), 1.0, true)
		draw_circle(anchor_pt, 1.6, Color("#263040"))


func _format_vp_plaque_formula(vp_d: Dictionary) -> String:
	var fix_v := int(vp_d.get("fixed", 0))
	var base_mult := maxi(1, int(vp_d.get("multiplier", 1)))
	if vp_d.has("perTag") and vp_d.has("perSelfToken"):
		var per_n0 := 1
		var mult0 := base_mult
		if typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
			var pt0: Dictionary = vp_d["perTag"]
			per_n0 = maxi(1, int(pt0.get("per", pt0.get("count", 1))))
			mult0 = maxi(1, int(pt0.get("multiplier", pt0.get("vp", base_mult))))
		if per_n0 == 1:
			return ("+%d · %d / " % [fix_v, mult0]) if fix_v != 0 else ("%d / " % mult0)
		return ("+%d · %d / %d" % [fix_v, mult0, per_n0]) if fix_v != 0 else ("%d / %d" % [mult0, per_n0])
	if vp_d.has("perBond"):
		var rt_b := PhysicalCard._parse_vp_rate(vp_d["perBond"], base_mult)
		return ("+%d · %d / %d" % [fix_v, rt_b.y, rt_b.x]) if fix_v != 0 else ("%d / %d" % [rt_b.y, rt_b.x])
	if vp_d.has("perSanity"):
		var rt_s := PhysicalCard._parse_vp_rate(vp_d["perSanity"], base_mult)
		if rt_s.x == 1:
			return ("+%d · %d / " % [fix_v, rt_s.y]) if fix_v != 0 else ("%d / " % rt_s.y)
		return ("+%d · %d / %d" % [fix_v, rt_s.y, rt_s.x]) if fix_v != 0 else ("%d / %d" % [rt_s.y, rt_s.x])
	if vp_d.has("perSettledEvent"):
		var rt_ev := PhysicalCard._parse_vp_rate(vp_d["perSettledEvent"], base_mult)
		if rt_ev.x == 1:
			return ("+%d · %d / " % [fix_v, rt_ev.y]) if fix_v != 0 else ("%d / " % rt_ev.y)
		return ("+%d · %d / %d" % [fix_v, rt_ev.y, rt_ev.x]) if fix_v != 0 else ("%d / %d" % [rt_ev.y, rt_ev.x])
	if vp_d.has("perAllAutonomySeats") or vp_d.has("perOwnAutonomySeats"):
		var raw_seat: Variant = vp_d["perAllAutonomySeats"] if vp_d.has("perAllAutonomySeats") else vp_d["perOwnAutonomySeats"]
		var rt_st := PhysicalCard._parse_vp_rate(raw_seat, base_mult)
		if rt_st.x == 1:
			return ("+%d · %d / " % [fix_v, rt_st.y]) if fix_v != 0 else ("%d / " % rt_st.y)
		return ("+%d · %d / %d" % [fix_v, rt_st.y, rt_st.x]) if fix_v != 0 else ("%d / %d" % [rt_st.y, rt_st.x])
	if vp_d.has("perSelfToken"):
		var rt_t := PhysicalCard._parse_vp_rate(vp_d["perSelfToken"], base_mult)
		if rt_t.x == 1:
			return ("+%d · %d / " % [fix_v, rt_t.y]) if fix_v != 0 else ("%d / " % rt_t.y)
		return ("+%d · %d / %d" % [fix_v, rt_t.y, rt_t.x]) if fix_v != 0 else ("%d / %d" % [rt_t.y, rt_t.x])
	if vp_d.has("perTag"):
		var per_n := 1
		var mult := base_mult
		if typeof(vp_d["perTag"]) == TYPE_DICTIONARY:
			var pt_d: Dictionary = vp_d["perTag"]
			per_n = maxi(1, int(pt_d.get("per", pt_d.get("count", 1))))
			mult = maxi(1, int(pt_d.get("multiplier", pt_d.get("vp", base_mult))))
		if per_n == 1:
			return ("+%d · %d / " % [fix_v, mult]) if fix_v != 0 else ("%d / " % mult)
		return ("+%d · %d / %d" % [fix_v, mult, per_n]) if fix_v != 0 else ("%d / %d" % [mult, per_n])
	return ""


func _measure_vp_plaque_width() -> float:
	if _cached_vp_plaque_w >= 0.0:
		return _cached_vp_plaque_w
	_cached_vp_plaque_w = _compute_vp_plaque_width()
	return _cached_vp_plaque_w

func _compute_vp_plaque_width() -> float:
	if not _data.has("vp") or typeof(_data["vp"]) != TYPE_DICTIONARY:
		return 0.0
	var vp_d: Dictionary = _data["vp"]
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var formula := _cached_vp_formula if _cached_vp_formula != "" else _format_vp_plaque_formula(vp_d)
	if formula != "":
		var tw := fnt.get_string_size(formula, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if fnt != null else 30.0
		if vp_d.has("perTag") and vp_d.has("perSelfToken"):
			return tw + 52.0
		return tw + 29.0
	if int(vp_d.get("fixed", 0)) == 0:
		return 0.0
	if int(vp_d.get("fixed", 0)) >= 2:
		return 49.0
	return 44.0


func _draw_tm_vp_plaque(vp_rect: Rect2) -> void:
	var vp_d: Dictionary = _data["vp"]
	var fnt: Font = _db().font_num if _db().font_num != null else _db().font_bold
	var is_finisher := is_vp_finisher()

	if is_finisher:
		_draw_rrect_filled(Rect2(vp_rect.position - Vector2(1.0, 1.0), vp_rect.size + Vector2(2.0, 2.0)), 11.2, Color("#FBBF24", 0.24))
		_draw_rrect_filled(vp_rect, 11.0, Color("#341B08"))
		_draw_rrect_stroke(vp_rect, 11.0, Color("#FBBF24"), 1.6)
	else:
		_draw_rrect_filled(vp_rect, 11.0, Color("#181C24"))
		_draw_rrect_stroke(vp_rect, 11.0, Color("#EAB308", 0.88), 1.1)

	var formula := _cached_vp_formula if _cached_vp_formula != "" else _format_vp_plaque_formula(vp_d)
	if formula != "":
		if vp_d.has("perTag") and vp_d.has("perSelfToken"):
			if fnt != null:
				draw_string(fnt, Vector2(vp_rect.position.x + 7.5, vp_rect.position.y + 16.5), formula, HORIZONTAL_ALIGNMENT_LEFT, vp_rect.size.x - 46.0, 13, Color("#FEF08A"))
			var t_key_c := String((vp_d["perTag"] as Dictionary).get("tag", "")) if typeof(vp_d["perTag"]) == TYPE_DICTIONARY else String(vp_d["perTag"])
			var ic_c0 := Vector2(vp_rect.end.x - 34.5, vp_rect.position.y + 11.2)
			draw_circle(ic_c0, 7.8, Color("#F8FAFC", 0.95))
			draw_circle(ic_c0, 7.0, PhysicalCard.high_contrast_tag_color(t_key_c))
			var tic0 := _db().get_tag_icon(t_key_c)
			if tic0 != null:
				draw_texture_rect(tic0, Rect2(ic_c0.x - 7.0, ic_c0.y - 7.0, 14.0, 14.0), false)
			if fnt != null:
				draw_string(fnt, Vector2(vp_rect.end.x - 25.5, vp_rect.position.y + 16.2), "+", HORIZONTAL_ALIGNMENT_CENTER, 8.0, 12, Color("#FDE68A"))
			_draw_square_amber_token(Vector2(vp_rect.end.x - 16.5, vp_rect.position.y + 5.0), 12.5, false)
			return

		if fnt != null:
			draw_string(fnt, Vector2(vp_rect.position.x + 7.5, vp_rect.position.y + 16.5), formula, HORIZONTAL_ALIGNMENT_LEFT, vp_rect.size.x - 22.0, 13, Color("#FEF08A"))
		if vp_d.has("perBond"):
			var b_ic := _db().get_res_icon("bond")
			if b_ic != null:
				draw_texture_rect(b_ic, Rect2(vp_rect.end.x - 19.5, vp_rect.position.y + 3.2, 16.0, 16.0), false)
		elif vp_d.has("perSanity"):
			var s_ic := _db().get_res_icon("sanity")
			if s_ic != null:
				draw_texture_rect(s_ic, Rect2(vp_rect.end.x - 19.5, vp_rect.position.y + 3.2, 16.0, 16.0), false)
		elif vp_d.has("perSettledEvent"):
			var ev_c := Vector2(vp_rect.end.x - 11.5, vp_rect.position.y + 11.2)
			draw_circle(ev_c, 8.2, Color("#F8FAFC", 0.95))
			draw_circle(ev_c, 7.4, PhysicalCard.high_contrast_tag_color("event"))
			var ev_ic := _db().get_tag_icon("event")
			if ev_ic != null:
				draw_texture_rect(ev_ic, Rect2(ev_c.x - 7.5, ev_c.y - 7.5, 15.0, 15.0), false)
		elif vp_d.has("perAllAutonomySeats") or vp_d.has("perOwnAutonomySeats"):
			var st_ic := _db().get_res_icon("seat")
			if st_ic != null:
				draw_texture_rect(st_ic, Rect2(vp_rect.end.x - 19.5, vp_rect.position.y + 3.2, 16.0, 16.0), false)
		elif vp_d.has("perSelfToken"):
			_draw_square_amber_token(Vector2(vp_rect.end.x - 18.0, vp_rect.position.y + 4.8), 13.0, false)
		elif vp_d.has("perTag"):
			var t_key := String((vp_d["perTag"] as Dictionary).get("tag", "")) if typeof(vp_d["perTag"]) == TYPE_DICTIONARY else String(vp_d["perTag"])
			var ic_c := Vector2(vp_rect.end.x - 11.5, vp_rect.position.y + 11.2)
			draw_circle(ic_c, 8.2, Color("#F8FAFC", 0.95))
			draw_circle(ic_c, 7.4, PhysicalCard.high_contrast_tag_color(t_key))
			var tic := _db().get_tag_icon(t_key)
			if tic != null:
				draw_texture_rect(tic, Rect2(ic_c.x - 7.5, ic_c.y - 7.5, 15.0, 15.0), false)
		return

	var fix_val := int(vp_d.get("fixed", 0))
	var vp_str := ("+" + str(fix_val)) if fix_val > 0 else str(fix_val)
	var karma_tex: Texture2D = _db().get_res_icon("karma")
	if karma_tex == null:
		karma_tex = _db().get_icon("tree_emblem")
	if karma_tex != null:
		draw_texture_rect(karma_tex, Rect2(vp_rect.position.x + 4.0, vp_rect.position.y + 3.2, 16.0, 16.0), false)
	if fnt != null:
		var fsz := 14 if fix_val >= 2 else 13
		draw_string(fnt, Vector2(vp_rect.position.x + 20.5, vp_rect.position.y + 16.5), vp_str, HORIZONTAL_ALIGNMENT_CENTER, vp_rect.size.x - 22.5, fsz, Color("#FEF08A") if is_finisher else Color("#FDE047"))

func _compute_side_pod_x(w: float, pod_w: float) -> float:
	var right_x := w + 12.0
	if is_inside_tree():
		var vp_w := get_viewport_rect().size.x
		var approx_right_global := global_position.x + (right_x + pod_w) * maxf(1.0, scale.x)
		if approx_right_global > vp_w - 18.0:
			return -pod_w - 12.0
	return right_x

func _resolve_effective_player_context() -> Dictionary:
	if not _player_context.is_empty():
		return _player_context
	if not is_inside_tree() or get_tree() == null:
		return {}
	var sc := get_tree().current_scene
	if sc == null:
		return {}
	if "codex_overlay" in sc and sc.codex_overlay != null and sc.codex_overlay.visible:
		return {}
	if not ("engine" in sc) or sc.engine == null:
		return {}
	var eng = sc.engine
	var ph := String(eng.get_phase())
	if ph == "" or ph == "deck_box" or ph.begins_with("setup_draft"):
		return {}
	var pid := String(sc.viewed_player_id) if ("viewed_player_id" in sc and String(sc.viewed_player_id) != "") else "p1"
	var p: Dictionary = eng.get_player(pid)
	if p.is_empty():
		return {}
	var trks: Dictionary = eng.state.get("tracks", {})
	var tags_cnt: Dictionary = {}
	if p.has("tagCounts") and typeof(p["tagCounts"]) == TYPE_DICTIONARY:
		tags_cnt = p["tagCounts"]
	else:
		var db := _db()
		if db != null:
			for rid in p.get("roleIds", []):
				for tg in db.roles_by_id.get(String(rid), {}).get("tags", []):
					tags_cnt[String(tg)] = int(tags_cnt.get(String(tg), 0)) + 1
			for tid in p.get("talentIds", []):
				for tg2 in db.talents_by_id.get(String(tid), {}).get("tags", []):
					tags_cnt[String(tg2)] = int(tags_cnt.get(String(tg2), 0)) + 1
			for gid in p.get("inPlayGreens", []):
				for tg3 in db.cards_by_id.get(String(gid), {}).get("tags", []):
					tags_cnt[String(tg3)] = int(tags_cnt.get(String(tg3), 0)) + 1
			for bid in p.get("inPlayBlues", []):
				for tg4 in db.cards_by_id.get(String(bid), {}).get("tags", []):
					tags_cnt[String(tg4)] = int(tags_cnt.get(String(tg4), 0)) + 1
			for btg in p.get("bonusTags", []):
				tags_cnt[String(btg)] = int(tags_cnt.get(String(btg), 0)) + 1

	var rel_cnt := 0
	var panels_st: Dictionary = eng.state.get("autonomyPanels", {})
	var db_ref := _db()
	for pkey in panels_st.keys():
		var p_cfg: Dictionary = db_ref.panels_by_id.get(String(pkey), {}) if db_ref != null else {}
		if String(p_cfg.get("category", "person")) == "person":
			var pst: Dictionary = panels_st[pkey] if typeof(panels_st[pkey]) == TYPE_DICTIONARY else {}
			var seats: Array = pst.get("seats", [])
			if seats.has(pid):
				rel_cnt += 1

	var res_map: Dictionary = p.get("resources", {})
	var avail_sta := int(res_map.get("stamina", 0))
	if _card_id != "" and ph == "day_action":
		var chk: Dictionary = eng.can_play_card(pid, _card_id)
		var p_rate := int(chk.get("psy_rate", 2))
		var t_rate := int(chk.get("trust_rate", 3))
		avail_sta = int(chk.get("max_stamina", avail_sta)) + int(chk.get("max_psy", 0)) * p_rate + int(chk.get("max_trust", 0)) * t_rate

	return {
		"sanity": int(p.get("sanity", 60)),
		"bond": int(p.get("bond", 25)),
		"authority": int(trks.get("authority", 0)),
		"route": int(trks.get("route", 0)),
		"chaos": int(trks.get("chaos", 0)),
		"resources": res_map,
		"tags": tags_cnt,
		"person_relations": rel_cnt,
		"own_lit_nodes": int(eng._count_player_own_lit_nodes(eng.state, pid)) if eng.has_method("_count_player_own_lit_nodes") else 0,
		"available_stamina": avail_sta,
		"token_redeem_bonus": int(eng.get_player_token_redeem_bonus(pid)) if eng.has_method("get_player_token_redeem_bonus") else 0
	}

func _resolve_side_status_bar() -> Dictionary:
	if _card_kind != "card":
		return {}
	if _in_play_mode:
		return {}
	if _live_requirement_summary != "":
		var is_bad := (not _playable) or (_req_state == "unmet")
		return {
			"text": _live_requirement_summary,
			"bg": Color("#3B1420") if is_bad else Color("#112E28"),
			"border": Color("#FB7185") if is_bad else Color("#34D399"),
			"fg": Color("#FFE4E6") if is_bad else Color("#D1FAE5")
		}
	if _compact_mode:
		if _blue_used:
			return {
				"text": "今日主动行动已使用",
				"bg": Color("#1E293B"),
				"border": Color("#64748B"),
				"fg": Color("#CBD5E1")
			}
		if _blue_ready:
			return {
				"text": "今日主动行动可发动",
				"bg": Color("#112E28"),
				"border": Color("#34D399"),
				"fg": Color("#D1FAE5")
			}
		if _can_redeem:
			return {
				"text": "标记已满足兑现条件",
				"bg": Color("#3B2508"),
				"border": Color("#FBBF24"),
				"fg": Color("#FEF3C7")
			}
		return {}

	var req: Dictionary = _data.get("requirements", {})
	var ctx := _resolve_effective_player_context()
	var db := _db()

	if not ctx.is_empty():
		var tags: Dictionary = ctx.get("tags", ctx.get("tagCounts", {}))
		var res: Dictionary = ctx.get("resources", {})
		var trks: Dictionary = ctx.get("tracks", {})
		var san := int(ctx.get("sanity", 60))
		var bond_v := int(ctx.get("bond", 25))
		var auth := int(ctx.get("authority", trks.get("authority", 0)))
		var route_v := int(ctx.get("route", trks.get("route", 0)))
		var chaos_v := int(ctx.get("chaos", trks.get("chaos", 0)))
		var rels := int(ctx.get("person_relations", ctx.get("personRelations", 0)))
		var avail_sta := int(ctx.get("available_stamina", res.get("stamina", _effective_cost)))

		var unmet_list: Array[String] = []
		var met_list: Array[String] = []

		if req.has("minTruth"):
			var need_tr := int(req["minTruth"])
			var cur_tr := int(tags.get("truth", 0))
			if cur_tr < need_tr:
				unmet_list.append("需要真相标志 %d  ·  当前 %d" % [need_tr, cur_tr])
			else:
				met_list.append("真相标志 %d / %d" % [cur_tr, need_tr])
		if req.has("minTag") and typeof(req["minTag"]) == TYPE_DICTIONARY:
			var mt: Dictionary = req["minTag"]
			var tk := String(mt.get("tag", "bond"))
			var tlbl := db.tag_label(tk) if db != null else tk
			var need_tg := int(mt.get("count", 1))
			var cur_tg := int(tags.get(tk, 0))
			if cur_tg < need_tg:
				unmet_list.append("需要%s标志 %d  ·  当前 %d" % [tlbl, need_tg, cur_tg])
			else:
				met_list.append("%s标志 %d / %d" % [tlbl, cur_tg, need_tg])
		if req.has("minBond"):
			var need_b := int(req["minBond"])
			if bond_v < need_b:
				unmet_list.append("需要羁绊 %d  ·  当前 %d" % [need_b, bond_v])
			else:
				met_list.append("羁绊 %d / %d" % [bond_v, need_b])
		if req.has("maxBond"):
			var max_b := int(req["maxBond"])
			if bond_v > max_b:
				unmet_list.append("需要羁绊 ≤%d  ·  当前 %d" % [max_b, bond_v])
			else:
				met_list.append("羁绊 %d / ≤%d" % [bond_v, max_b])
		if req.has("minSanity"):
			var need_s := int(req["minSanity"])
			if san < need_s:
				unmet_list.append("需要理智 %d  ·  当前 %d" % [need_s, san])
			else:
				met_list.append("理智 %d / %d" % [san, need_s])
		if req.has("maxSanity"):
			var max_s := int(req["maxSanity"])
			if san > max_s:
				unmet_list.append("需要理智 ≤%d  ·  当前 %d" % [max_s, san])
			else:
				met_list.append("理智 %d / ≤%d" % [san, max_s])
		if req.has("minAuthority"):
			var need_a := int(req["minAuthority"])
			if auth < need_a:
				unmet_list.append("需要权限 %d  ·  当前 %d" % [need_a, auth])
			else:
				met_list.append("权限 %d / %d" % [auth, need_a])
		if req.has("maxAuthority"):
			var max_a := int(req["maxAuthority"])
			if auth > max_a:
				unmet_list.append("需要权限 ≤%d  ·  当前 %d" % [max_a, auth])
			else:
				met_list.append("权限 %d / ≤%d" % [auth, max_a])
		if req.has("minRoute"):
			var need_rt := int(req["minRoute"])
			if route_v < need_rt:
				unmet_list.append("需要路线 %d  ·  当前 %d" % [need_rt, route_v])
			else:
				met_list.append("路线 %d / %d" % [route_v, need_rt])
		if req.has("minOwnLitNodes"):
			var need_ln := int(req["minOwnLitNodes"])
			var own_ln := int(ctx.get("own_lit_nodes", ctx.get("ownLitNodes", 0)))
			if own_ln < need_ln:
				unmet_list.append("需要已点亮节点 %d  ·  当前 %d" % [need_ln, own_ln])
			else:
				met_list.append("已点亮节点 %d / %d" % [own_ln, need_ln])
		if req.has("minChaos"):
			var need_c := int(req["minChaos"])
			if chaos_v < need_c:
				unmet_list.append("需要混乱 %d  ·  当前 %d" % [need_c, chaos_v])
			else:
				met_list.append("混乱 %d / %d" % [chaos_v, need_c])
		if req.has("maxChaos"):
			var max_c := int(req["maxChaos"])
			if chaos_v > max_c:
				unmet_list.append("需要混乱 ≤%d  ·  当前 %d" % [max_c, chaos_v])
			else:
				met_list.append("混乱 %d / ≤%d" % [chaos_v, max_c])
		if req.has("minPersonRelations"):
			var need_pr := int(req["minPersonRelations"])
			if rels < need_pr:
				unmet_list.append("需要打好关系 %d 人  ·  当前 %d" % [need_pr, rels])
			else:
				met_list.append("打好关系 %d / %d" % [rels, need_pr])
		if req.has("minResource") and typeof(req["minResource"]) == TYPE_DICTIONARY:
			var mr: Dictionary = req["minResource"]
			var rk := String(mr.get("resource", "hazard"))
			var rlbl := db.res_label(rk) if db != null else rk
			var need_r := int(mr.get("count", 1))
			var cur_r := int(res.get(rk, 0))
			if cur_r < need_r:
				unmet_list.append("需要%s %d  ·  当前 %d" % [rlbl, need_r, cur_r])
			else:
				met_list.append("%s %d / %d" % [rlbl, cur_r, need_r])

		if not unmet_list.is_empty():
			return {
				"text": unmet_list[0],
				"bg": Color("#3B1420"),
				"border": Color("#FB7185"),
				"fg": Color("#FFE4E6")
			}

		if not _playable:
			if _reason.find("体力") >= 0 or avail_sta < _effective_cost:
				return {
					"text": "需要体力 %d  ·  当前可用 %d" % [_effective_cost, maxi(0, avail_sta)],
					"bg": Color("#3B1420"),
					"border": Color("#FB7185"),
					"fg": Color("#FFE4E6")
				}
			if _reason != "" and _reason.find("未轮到") < 0 and _reason.find("不在日间") < 0:
				return {
					"text": _reason,
					"bg": Color("#3B1420"),
					"border": Color("#FB7185"),
					"fg": Color("#FFE4E6")
				}

		if not met_list.is_empty():
			return {
				"text": "条件已满足  ·  " + met_list[0],
				"bg": Color("#112E28"),
				"border": Color("#34D399"),
				"fg": Color("#D1FAE5")
			}
		return {}

	if not _playable and _reason != "":
		return {
			"text": _reason,
			"bg": Color("#3B1420"),
			"border": Color("#FB7185"),
			"fg": Color("#FFE4E6")
		}
	if not req.is_empty():
		var neutral_req := _get_req_text()
		if neutral_req != "":
			if _req_state == "met":
				return {
					"text": "条件已满足  ·  " + neutral_req.replace("需要", ""),
					"bg": Color("#112E28"),
					"border": Color("#34D399"),
					"fg": Color("#D1FAE5")
				}
			elif _req_state == "unmet":
				return {
					"text": neutral_req,
					"bg": Color("#3B1420"),
					"border": Color("#FB7185"),
					"fg": Color("#FFE4E6")
				}
			return {
				"text": neutral_req,
				"bg": Color("#1E293B"),
				"border": Color("#64748B"),
				"fg": Color("#E2E8F0")
			}
	return {}

func _draw_side_detail_pod(w: float) -> void:
	if use_external_hover_overlay:
		return
	if not _hover_paragraphs_built:
		_rebuild_hover_paragraphs(_db())
	var status_bar := _resolve_side_status_bar()
	var has_status := not status_bar.is_empty() and (_db().font_bold != null)
	var has_detail := _detail_paragraph != null
	var has_quote := _quote_paragraph != null
	if not has_status and not has_detail and not has_quote:
		return

	var pod_w := 288.0
	var total_h := 16.0
	if has_status:
		total_h += 26.0 + (8.0 if (has_detail or has_quote) else 2.0)
	if has_detail:
		total_h += _detail_paragraph.get_size().y + (8.0 if has_quote else 4.0)
	if has_quote:
		if has_detail:
			total_h += 6.0
		total_h += _quote_paragraph.get_size().y + 4.0

	var px := w + 12.0
	var py := 8.0
	if is_inside_tree():
		var a_rect := get_global_rect_transformed()
		var gx := a_rect.end.x + 12.0
		if gx + pod_w > 1904.0:
			gx = a_rect.position.x - 12.0 - pod_w
		gx = clampf(gx, 16.0, 1904.0 - pod_w)
		var gy := clampf(a_rect.position.y + 8.0, 76.0, maxf(76.0, 1064.0 - total_h))
		var local_origin := get_global_transform_with_canvas().affine_inverse() * Vector2(gx, gy)
		px = local_origin.x
		py = local_origin.y

	var prect := Rect2(px, py, pod_w, total_h)
	_draw_rrect_filled(Rect2(prect.position + Vector2(2.5, 5.0), prect.size), 9.0, Color(0, 0, 0, 0.34))
	_draw_rrect_filled(prect, 9.0, Color("#141923", 0.98))
	_draw_rrect_stroke(prect, 9.0, _get_accent_color().lightened(0.22), 1.4)
	draw_rect(Rect2(prect.position.x, prect.position.y + 8.0, 3.5, prect.size.y - 16.0), _get_accent_color())

	var cy := prect.position.y + 10.0
	if has_status:
		var r_bar := Rect2(prect.position.x + 10.0, cy, pod_w - 20.0, 26.0)
		_draw_rrect_filled(r_bar, 6.0, status_bar["bg"] as Color)
		_draw_rrect_stroke(r_bar, 6.0, status_bar["border"] as Color, 1.1)
		draw_string(_db().font_bold, Vector2(r_bar.position.x + 9.0, r_bar.position.y + 17.8), String(status_bar["text"]), HORIZONTAL_ALIGNMENT_LEFT, r_bar.size.x - 16.0, 12, status_bar["fg"] as Color)
		cy += 34.0

	if has_detail:
		_detail_paragraph.draw(get_canvas_item(), Vector2(prect.position.x + 12.0, cy), Color("#F8FAFC"))
		cy += _detail_paragraph.get_size().y + 8.0

	if has_quote:
		if has_detail:
			draw_line(Vector2(prect.position.x + 12.0, cy), Vector2(prect.end.x - 12.0, cy), Color("#334155"), 1.0)
			cy += 7.0
		_quote_paragraph.draw(get_canvas_item(), Vector2(prect.position.x + 12.0, cy), Color("#BAE6FD"))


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
	var sb := GameDBType.get_cached_pod_box(Color("#12161F", 0.98), tcol.lightened(0.15), 8, 10, 0.42, 2)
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
	if _discard_mark_active:
		return Color("#D97706") if _discard_mark_mode == "stamina" else Color("#BE344B")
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
	var rad_i := int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)))
	var sb := GameDBType.get_cached_rrect_box(col, Color(0, 0, 0, 0), 0, rad_i)
	draw_style_box(sb, rect)

func _draw_rrect_stroke(rect: Rect2, radius: float, col: Color, width: float = 1.0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var rad_i := int(round(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)))
	var bw_i := maxi(1, int(round(width)))
	var sb := GameDBType.get_cached_rrect_box(Color(0, 0, 0, 0), col, bw_i, rad_i)
	draw_style_box(sb, rect)
