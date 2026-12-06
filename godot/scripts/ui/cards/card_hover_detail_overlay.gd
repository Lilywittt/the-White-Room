class_name CardHoverDetailOverlay
extends Control

## 全局顶层恒定字号中文悬停详情框组件（z_index = 252，1920×1080 恒定 1:1 比例）
## 统一承接实体卡牌、紧凑常驻蓝牌、角色头像与天赋胶囊的完整平实中文规则说明与原著台词

const VIEWPORT_SIZE := Vector2(1920.0, 1080.0)
const POD_WIDTH := 288.0
const INNER_TEXT_WIDTH := 262.0
const TITLE_FONT_SIZE := 15
const BODY_FONT_SIZE := 14
const QUOTE_FONT_SIZE := 13
const LINE_GAP := 5.0

const GameDBType := preload("res://scripts/core/game_db.gd")
const PhysicalCardType := preload("res://scripts/ui/cards/physical_card.gd")

var _cached_db: GameDBType = null
var _tracked_card: PhysicalCard = null
var _cached_card_id: String = ""
var _cached_status_text: String = ""
var _anchor_rect: Rect2 = Rect2()
var _safe_top_y: float = 76.0
var _active: bool = false

var _title_text: String = ""
var _accent_color: Color = Color("#3B82B6")
var _status_bar: Dictionary = {}
var _line_paragraphs: Array[Dictionary] = []
var _quote_paragraph: TextParagraph = null
var _pod_height: float = 0.0

func _db() -> GameDBType:
	if _cached_db != null and is_instance_valid(_cached_db):
		return _cached_db
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		_cached_db = (ml as SceneTree).root.get_node_or_null("GameDB") as GameDBType
	return _cached_db

func _init() -> void:
	z_index = 252
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	position = Vector2.ZERO
	custom_minimum_size = VIEWPORT_SIZE
	size = VIEWPORT_SIZE
	scale = Vector2.ONE
	visible = false

func _ready() -> void:
	z_index = 252
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	custom_minimum_size = VIEWPORT_SIZE
	size = VIEWPORT_SIZE
	scale = Vector2.ONE

func _card_state_fingerprint(card: PhysicalCard) -> String:
	return "%s|%d|%s|%s|%s" % [
		card.get_card_id(),
		card._tokens,
		str(card._blue_used),
		str(card._can_redeem),
		str(card.is_playable())
	]

func _process(_delta: float) -> void:
	if not _active:
		return
	if scale != Vector2.ONE:
		scale = Vector2.ONE
	if _tracked_card != null:
		if not is_instance_valid(_tracked_card) or not _tracked_card.is_inside_tree() or not _tracked_card.is_visible_in_tree() or _tracked_card.is_face_down():
			hide_detail()
			return
		var next_rect := _tracked_card.get_global_rect_transformed()
		var cur_fp := _card_state_fingerprint(_tracked_card)
		if cur_fp != _cached_card_id:
			var fresh_spec := _tracked_card.build_hover_detail_spec()
			_cached_card_id = cur_fp
			_rebuild_from_spec(fresh_spec)
			_anchor_rect = next_rect
			queue_redraw()
			return
		if not next_rect.is_equal_approx(_anchor_rect):
			_anchor_rect = next_rect
			queue_redraw()

func show_for_card(card: PhysicalCard, safe_top_y: float = 76.0) -> void:
	if card == null or not is_instance_valid(card) or card.is_face_down():
		hide_detail()
		return
	_tracked_card = card
	_safe_top_y = safe_top_y
	_anchor_rect = card.get_global_rect_transformed()
	_cached_card_id = _card_state_fingerprint(card)
	var spec := card.build_hover_detail_spec()
	if not _rebuild_from_spec(spec):
		hide_detail()
		return
	scale = Vector2.ONE
	_active = true
	visible = true
	queue_redraw()

func show_for_data(kind: String, data_dict: Dictionary, anchor_global_rect: Rect2, player_ctx: Dictionary = {}, safe_top_y: float = 76.0) -> void:
	if data_dict.is_empty():
		hide_detail()
		return
	_tracked_card = null
	_cached_card_id = String(data_dict.get("id", ""))
	_safe_top_y = safe_top_y
	_anchor_rect = anchor_global_rect

	var db := _db()
	var status_bar := _build_status_bar_from_context(kind, data_dict, player_ctx, db)
	var spec := PhysicalCardType.build_hover_detail_spec_for_data(
		kind,
		data_dict,
		{
			"db": db,
			"tokens": int(data_dict.get("tokens", -1)),
			"has_tokens_state": data_dict.has("tokens"),
			"status_bar": status_bar
		}
	)
	if not _rebuild_from_spec(spec):
		hide_detail()
		return
	scale = Vector2.ONE
	_active = true
	visible = true
	queue_redraw()

func hide_detail() -> void:
	_tracked_card = null
	_cached_card_id = ""
	_cached_status_text = ""
	_active = false
	visible = false
	queue_redraw()

func is_detail_visible() -> bool:
	return _active and visible

func get_tracked_card() -> PhysicalCard:
	return _tracked_card

func get_current_pod_rect() -> Rect2:
	if is_detail_visible() and _pod_height > 1.0:
		return compute_pod_rect(_anchor_rect, _pod_height, _safe_top_y)
	return Rect2()

func compute_pod_rect(anchor_rect: Rect2, pod_h: float, safe_top_y: float = 76.0) -> Rect2:
	var px := anchor_rect.end.x + 12.0
	if px + POD_WIDTH > 1904.0:
		px = anchor_rect.position.x - 12.0 - POD_WIDTH
	px = clampf(px, 16.0, 1904.0 - POD_WIDTH)
	var max_y := maxf(safe_top_y, 1064.0 - pod_h)
	var py := clampf(anchor_rect.position.y + 8.0, safe_top_y, max_y)
	return Rect2(Vector2(px, py), Vector2(POD_WIDTH, pod_h))

func _rebuild_from_spec(spec: Dictionary) -> bool:
	_line_paragraphs.clear()
	_quote_paragraph = null
	_pod_height = 0.0

	var db := _db()
	if db == null or db.font_sans == null:
		return false

	_title_text = String(spec.get("title", "")).strip_edges()
	if spec.has("accent_color") and typeof(spec["accent_color"]) == TYPE_COLOR:
		_accent_color = spec["accent_color"] as Color
	else:
		_accent_color = Color("#3B82B6")

	if spec.has("status_bar") and typeof(spec["status_bar"]) == TYPE_DICTIONARY:
		_status_bar = spec["status_bar"] as Dictionary
	else:
		_status_bar = {}
	_cached_status_text = String(_status_bar.get("text", ""))

	var raw_lines: Array = spec.get("lines", [])
	for raw_ln in raw_lines:
		var ln := String(raw_ln).strip_edges()
		if ln == "":
			continue
		var tp := TextParagraph.new()
		tp.width = INNER_TEXT_WIDTH
		tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		tp.add_string(PhysicalCardType.bind_cjk_punctuation_static(ln), db.font_sans, BODY_FONT_SIZE)
		_line_paragraphs.append({
			"tp": tp,
			"color": _resolve_line_tint(ln)
		})

	var quote_str := String(spec.get("quote", "")).strip_edges()
	if quote_str != "":
		var qtp := TextParagraph.new()
		qtp.width = INNER_TEXT_WIDTH
		qtp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		qtp.max_lines_visible = 5
		qtp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		qtp.add_string(PhysicalCardType.bind_cjk_punctuation_static(quote_str), db.font_sans, QUOTE_FONT_SIZE)
		_quote_paragraph = qtp

	var has_title := _title_text != "" and db.font_bold != null
	var has_status := not _status_bar.is_empty() and db.font_bold != null
	var has_lines := not _line_paragraphs.is_empty()
	var has_quote := _quote_paragraph != null

	if not has_status and not has_lines and not has_quote:
		return false

	var h := 18.0
	if has_title:
		h += 25.0
	if has_status:
		h += 26.0 + (8.0 if (has_lines or has_quote) else 2.0)
	if has_lines:
		for li in range(_line_paragraphs.size()):
			var ltp: TextParagraph = _line_paragraphs[li]["tp"]
			h += ltp.get_size().y + (LINE_GAP if li + 1 < _line_paragraphs.size() else 0.0)
		h += 8.0 if has_quote else 4.0
	if has_quote:
		if has_lines:
			h += 6.0
		h += _quote_paragraph.get_size().y + 4.0

	_pod_height = h
	return true

func _resolve_line_tint(ln: String) -> Color:
	if ln.begins_with("类型：") or ln.begins_with("初始：") or ln.begins_with("起始标志："):
		return Color("#CBD5E1")
	if ln.begins_with("结算："):
		return Color("#FEF3C7")
	if ln.begins_with("兑现："):
		return Color("#FDE68A")
	return Color("#F8FAFC")

func _build_status_bar_from_context(kind: String, raw_data: Dictionary, ctx: Dictionary, db: GameDBType) -> Dictionary:
	if kind != "card" or ctx.is_empty():
		return {}
	var cid := String(raw_data.get("id", ""))
	var d := raw_data
	if d.size() <= 2 and cid != "" and db != null and db.cards_by_id.has(cid):
		d = db.cards_by_id[cid]
	var req: Dictionary = d.get("requirements", {}) if typeof(d.get("requirements", null)) == TYPE_DICTIONARY else {}
	if req.is_empty():
		return {}
	var ui_txt: Dictionary = d.get("uiText", {}) if typeof(d.get("uiText", null)) == TYPE_DICTIONARY else {}
	var req_txt := PhysicalCardType._clean_text_static(String(ui_txt.get("reqText", "")))
	if req_txt == "":
		return {}
	return {
		"text": req_txt,
		"bg": Color("#1E293B"),
		"border": Color("#64748B"),
		"fg": Color("#E2E8F0")
	}

func _draw() -> void:
	if not _active or _pod_height <= 1.0:
		return
	var db := _db()
	if db == null:
		return

	var prect := compute_pod_rect(_anchor_rect, _pod_height, _safe_top_y)

	# 侧边高清悬浮卡片阴影与深色磨砂石板底衬
	_draw_rrect_filled(Rect2(prect.position + Vector2(3.0, 6.0), prect.size), 9.0, Color(0.02, 0.03, 0.06, 0.36))
	_draw_rrect_filled(Rect2(prect.position + Vector2(1.0, 2.0), prect.size), 9.0, Color(0.02, 0.03, 0.06, 0.22))
	_draw_rrect_filled(prect, 9.0, Color("#141923", 0.98))
	_draw_rrect_stroke(prect, 9.0, _accent_color.lightened(0.24), 1.4)
	draw_rect(Rect2(prect.position.x, prect.position.y + 8.0, 3.6, prect.size.y - 16.0), _accent_color)

	var cy := prect.position.y + 10.0

	if _title_text != "" and db.font_bold != null:
		draw_string(
			db.font_bold,
			Vector2(prect.position.x + 13.0, cy + 15.0),
			_title_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			POD_WIDTH - 24.0,
			TITLE_FONT_SIZE,
			Color("#FFFFFF")
		)
		draw_line(
			Vector2(prect.position.x + 12.0, cy + 21.0),
			Vector2(prect.end.x - 12.0, cy + 21.0),
			Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.42),
			1.0
		)
		cy += 25.0

	if not _status_bar.is_empty() and db.font_bold != null:
		var r_bar := Rect2(prect.position.x + 11.0, cy, POD_WIDTH - 22.0, 26.0)
		_draw_rrect_filled(r_bar, 6.0, _status_bar["bg"] as Color)
		_draw_rrect_stroke(r_bar, 6.0, _status_bar["border"] as Color, 1.1)
		draw_string(
			db.font_bold,
			Vector2(r_bar.position.x + 9.0, r_bar.position.y + 17.8),
			String(_status_bar["text"]),
			HORIZONTAL_ALIGNMENT_LEFT,
			r_bar.size.x - 16.0,
			12,
			_status_bar["fg"] as Color
		)
		cy += 34.0

	if not _line_paragraphs.is_empty():
		for li in range(_line_paragraphs.size()):
			var entry: Dictionary = _line_paragraphs[li]
			var ltp: TextParagraph = entry["tp"]
			var lcol: Color = entry["color"]
			ltp.draw(get_canvas_item(), Vector2(prect.position.x + 13.0, cy), lcol)
			cy += ltp.get_size().y + (LINE_GAP if li + 1 < _line_paragraphs.size() else 0.0)
		cy += 8.0 if _quote_paragraph != null else 4.0

	if _quote_paragraph != null:
		if not _line_paragraphs.is_empty():
			draw_line(
				Vector2(prect.position.x + 13.0, cy),
				Vector2(prect.end.x - 13.0, cy),
				Color("#334155"),
				1.0
			)
			cy += 6.0
		_quote_paragraph.draw(get_canvas_item(), Vector2(prect.position.x + 13.0, cy), Color("#BAE6FD"))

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
