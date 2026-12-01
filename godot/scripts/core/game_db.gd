extends Node

## 全局静态数据库、临床调色板、矢量图标缓存与清晰字体提供器

var raw_data: Dictionary = {}
var balance: Dictionary = {}
var labels: Dictionary = {}
var memory_chapters: Array = []

var cards_by_id: Dictionary = {}
var cards_list: Array = []
var roles_by_id: Dictionary = {}
var roles_list: Array = []
var talents_by_id: Dictionary = {}
var talents_list: Array = []
var map_nodes_by_id: Dictionary = {}
var panels_by_id: Dictionary = {}
var milestones_by_id: Dictionary = {}
var awards_by_id: Dictionary = {}

var icons: Dictionary = {}
var art_textures: Dictionary = {}
var font_sans: Font
var font_bold: Font
var font_num: Font
var clinical_theme: Theme

# 圣心医院临床视觉色板（严守主干美术规范：深石板锚点 + 冷瓷白纸面 + 手术青绿主操作）
const COL_SLATE_DARK := Color("#0d171e")
const COL_SLATE_MID := Color("#182834")
const COL_SLATE_SOFT := Color("#2a3f4f")
const COL_PORCELAIN := Color("#f5f8fa")
const COL_PAPER := Color("#eaeff4")
const COL_TABLE_BG := Color("#dbe4ec")
const COL_LINE := Color("#c2d0dc")
const COL_INK := Color("#111c24")
const COL_TEXT := Color("#293845")
const COL_MUTED := Color("#647687")
const COL_TEAL_PRIMARY := Color("#118480")
const COL_TEAL_BRIGHT := Color("#22b8cf")
const COL_GREEN_CARD := Color("#0f8a6f")
const COL_BLUE_CARD := Color("#163244")
const COL_RED_CARD := Color("#be344b")
const COL_AMBER := Color("#d97706")
const COL_PSY := Color("#7c3aed")
const COL_TRUST := Color("#0891b2")
const COL_OPP := Color("#4f46e5")
const COL_CLUE := Color("#059669")
const COL_HAZARD := Color("#e11d48")
const COL_SANITY := Color("#0d9488")
const COL_BOND := Color("#db2777")

const ATTR_ORDER: Array[String] = ["physique", "compute", "charm", "freedom", "perception", "scheme"]
const RES_ORDER: Array[String] = ["stamina", "psy", "trust", "opp", "clue", "hazard"]
const TAG_ORDER: Array[String] = [
	"psy", "trust", "clue", "scheme", "freedom", "sanity",
	"truth", "bond", "outside", "place", "item", "event"
]

func _ready() -> void:
	_setup_fonts_and_theme()
	_load_json_data()
	_preload_icons()

func _setup_fonts_and_theme() -> void:
	var sf_reg := SystemFont.new()
	sf_reg.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans SC", "SimHei"])
	sf_reg.font_weight = 450
	sf_reg.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO

	var sf_bold := SystemFont.new()
	sf_bold.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans SC", "SimHei"])
	sf_bold.font_weight = 700
	sf_bold.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO

	var sf_num := SystemFont.new()
	sf_num.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "DIN Alternate", "Microsoft YaHei UI"])
	sf_num.font_weight = 700
	sf_num.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO

	var reg_ttf: FontFile = load("res://assets/fonts/clinical_regular.ttf") as FontFile
	var bold_ttf: FontFile = load("res://assets/fonts/clinical_bold.ttf") as FontFile
	if reg_ttf != null:
		reg_ttf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		reg_ttf.fallbacks = [sf_reg]
		font_sans = reg_ttf
	else:
		font_sans = sf_reg

	if bold_ttf != null:
		bold_ttf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		bold_ttf.fallbacks = [sf_bold]
		font_bold = bold_ttf
		var num_var := FontVariation.new()
		num_var.base_font = bold_ttf
		num_var.fallbacks = [sf_num]
		font_num = num_var
	else:
		font_bold = sf_bold
		font_num = sf_num

	clinical_theme = Theme.new()
	clinical_theme.default_font = font_sans
	clinical_theme.default_font_size = 15

	var btn_normal := make_box(COL_SLATE_MID, Color("#355064"), 1, 6, 12, 7)
	var btn_hover := make_box(COL_TEAL_PRIMARY, Color("#46d6c9"), 1, 6, 12, 7)
	var btn_pressed := make_box(Color("#0b6462"), Color("#2bb7b0"), 1, 6, 12, 7)
	var btn_disabled := make_box(Color("#cfd8e0"), Color("#b8c4ce"), 1, 6, 12, 7)

	clinical_theme.set_stylebox("normal", "Button", btn_normal)
	clinical_theme.set_stylebox("hover", "Button", btn_hover)
	clinical_theme.set_stylebox("pressed", "Button", btn_pressed)
	clinical_theme.set_stylebox("disabled", "Button", btn_disabled)
	clinical_theme.set_stylebox("focus", "Button", btn_hover)
	clinical_theme.set_color("font_color", "Button", Color("#f1f5f9"))
	clinical_theme.set_color("font_hover_color", "Button", Color("#ffffff"))
	clinical_theme.set_color("font_pressed_color", "Button", Color("#ffffff"))
	clinical_theme.set_color("font_disabled_color", "Button", Color("#7d8d9c"))
	clinical_theme.set_color("font_color", "Label", COL_INK)

static func make_box(bg: Color, border: Color, border_w: int = 1, radius: int = 8, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func draw_panel_pod(canvas: CanvasItem, rect: Rect2, bg: Color, border: Color, radius: int = 12, shadow_size: int = 12, shadow_alpha: float = 0.34, border_w: int = 1) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_alpha > 0.001:
		sb.shadow_size = shadow_size
		sb.shadow_color = Color(0.01, 0.03, 0.05, shadow_alpha)
		sb.shadow_offset = Vector2(0, 4)
	canvas.draw_style_box(sb, rect)
	if rect.size.x > float(radius * 2 + 8):
		var hi_col := Color(1.0, 1.0, 1.0, 0.10 if bg.get_luminance() < 0.35 else 0.65)
		canvas.draw_line(
			Vector2(rect.position.x + float(radius), rect.position.y + 1.0),
			Vector2(rect.end.x - float(radius), rect.position.y + 1.0),
			hi_col,
			1.0
		)

static func draw_pill(canvas: CanvasItem, rect: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 1, radius: int = -1) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	var rad := int(rect.size.y * 0.5) if radius < 0 else radius
	sb.set_corner_radius_all(rad)
	if border.a > 0.001 and border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	canvas.draw_style_box(sb, rect)

func _load_json_data() -> void:
	var path := "res://data/game_data.json"
	if not FileAccess.file_exists(path):
		push_error("Missing game_data.json at " + path)
		return
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Failed to parse game_data.json")
		return
	raw_data = parsed
	balance = raw_data.get("balanceConfig", {})
	labels = raw_data.get("labels", {})
	memory_chapters = raw_data.get("memoryChapters", [])

	cards_list = raw_data.get("cards", [])
	for c in cards_list:
		cards_by_id[String(c["id"])] = c

	roles_list = raw_data.get("roles", [])
	for r in roles_list:
		roles_by_id[String(r["id"])] = r

	talents_list = raw_data.get("talents", [])
	for t in talents_list:
		talents_by_id[String(t["id"])] = t

	for n in balance.get("mapNodes", []):
		map_nodes_by_id[String(n["id"])] = n

	for p in balance.get("autonomyPanels", []):
		panels_by_id[String(p["id"])] = p

	for m in balance.get("milestones", []):
		milestones_by_id[String(m["id"])] = m

	for a in balance.get("awards", []):
		awards_by_id[String(a["id"])] = a

func _preload_icons() -> void:
	var icon_names := [
		"res_stamina", "res_psy", "res_trust", "res_opp", "res_clue", "res_hazard",
		"res_sanity", "res_bond", "res_expValue", "res_authority", "res_chaos",
		"res_card", "res_discard", "res_karma", "res_route", "res_seat",
		"res_cursor", "res_itemToken", "res_memory", "res_firstPlayer",
		"plate_stamina_gold", "plate_stamina_mint", "plate_stamina_muted",
		"tag_psy", "tag_trust", "tag_clue", "tag_scheme", "tag_freedom", "tag_sanity",
		"tag_truth", "tag_bond", "tag_outside", "tag_place", "tag_item", "tag_event", "tag_none",
		"tree_emblem", "action_arrow"
	]
	for nm in icon_names:
		var p := "res://assets/icons/%s.svg" % nm
		if ResourceLoader.exists(p):
			icons[nm] = load(p)

	var art_names := [
		"title_keyart",
		"role_R01", "role_R02", "role_R03", "role_R04",
		"role_R05", "role_R06", "role_R07", "role_R08",
		"card_ward", "card_psy", "card_bond", "card_sky", "card_crisis"
	]
	for an in art_names:
		var ap := "res://assets/art/%s.png" % an
		if ResourceLoader.exists(ap):
			art_textures[an] = load(ap)

func get_title_art() -> Texture2D:
	return art_textures.get("title_keyart", null)

func get_role_portrait(role_id: String) -> Texture2D:
	return art_textures.get("role_" + role_id, null)

func get_card_art(tags: Array, card_type: String = "green") -> Texture2D:
	for t in tags:
		var ts := String(t)
		match ts:
			"psy", "sanity":
				return art_textures.get("card_psy", null)
			"trust", "bond":
				return art_textures.get("card_bond", null)
			"outside", "freedom", "truth":
				return art_textures.get("card_sky", null)
			"scheme", "event":
				return art_textures.get("card_crisis", null)
			"place", "clue", "item":
				return art_textures.get("card_ward", null)
	if card_type == "red":
		return art_textures.get("card_crisis", null)
	if card_type == "blue":
		return art_textures.get("card_psy", null)
	return art_textures.get("card_ward", null)

func get_res_icon(res_key: String) -> Texture2D:
	return icons.get("res_" + res_key, null)

func get_tag_icon(tag_key: String) -> Texture2D:
	return icons.get("tag_" + tag_key, icons.get("tag_none", null))

func get_icon(key: String) -> Texture2D:
	return icons.get(key, null)

func res_label(res_key: String) -> String:
	var rmap: Dictionary = labels.get("resources", {})
	if rmap.has(res_key):
		return String(rmap[res_key])
	match res_key:
		"sanity": return "理智"
		"bond": return "羁绊"
		"expValue": return "实验价值"
		"route": return "路线"
		"authority": return "权限"
		"chaos": return "混乱"
	return res_key

func attr_label(attr_key: String) -> String:
	var amap: Dictionary = labels.get("attributes", {})
	return String(amap.get(attr_key, attr_key))

func tag_label(tag_key: String) -> String:
	var tmap: Dictionary = labels.get("tags", {})
	return String(tmap.get(tag_key, tag_key))

func res_color(res_key: String) -> Color:
	match res_key:
		"stamina": return COL_AMBER
		"psy": return COL_PSY
		"trust": return COL_TRUST
		"opp": return COL_OPP
		"clue": return COL_CLUE
		"hazard": return COL_HAZARD
		"sanity": return COL_SANITY
		"bond": return COL_BOND
		"route": return COL_CLUE
		"authority": return COL_TRUST
		"chaos": return COL_HAZARD
		"expValue": return COL_TEAL_PRIMARY
	return COL_SLATE_MID
