extends Node

## 《白屋 · 逃离圣心医院》v2.1 全局静态数据库、「苍白有瑕」去墨绿护眼色板、八角色专属涂装纹章与高分屏锐利字体提供器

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

# 「苍白有瑕」四层去墨绿护眼色板（对标《卡厄思梦境》方舟咨询室无色相石墨锚点 +《杀戮尖塔 2》微暖骨瓷卡纸）
const COL_SLATE_DARK := Color("#14171D")
const COL_SLATE_MID := Color("#1E222B")
const COL_SLATE_SOFT := Color("#353C49")
const COL_PORCELAIN := Color("#F5F4F0")
const COL_PAPER := Color("#ECEFF3")
const COL_TABLE_BG := Color("#E2E7EE")
const COL_LINE := Color("#BFC6D0")
const COL_INK := Color("#181B20")
const COL_TEXT := Color("#2C323D")
const COL_MUTED := Color("#636C7A")
const COL_TEAL_PRIMARY := Color("#286684")
const COL_TEAL_BRIGHT := Color("#3B82B6")
const COL_GREEN_CARD := Color("#23785E")
const COL_BLUE_CARD := Color("#1D334A")
const COL_RED_CARD := Color("#B83342")
const COL_AMBER := Color("#C97E26")
const COL_PSY := Color("#7C3AED")
const COL_TRUST := Color("#0891B2")
const COL_OPP := Color("#4F46E5")
const COL_CLUE := Color("#059669")
const COL_HAZARD := Color("#E11D48")
const COL_SANITY := Color("#0D9488")
const COL_BOND := Color("#DB2777")

const ATTR_ORDER: Array[String] = ["physique", "compute", "charm", "freedom", "perception", "scheme"]
const RES_ORDER: Array[String] = ["stamina", "psy", "trust", "opp", "clue", "hazard"]
const TAG_ORDER: Array[String] = [
	"psy", "trust", "clue", "scheme", "freedom", "sanity",
	"truth", "bond", "outside", "place", "item", "event"
]

const TAG_COLORS := {
	"psy": Color("#7C3AED"),
	"trust": Color("#0284C7"),
	"clue": Color("#16A34A"),
	"scheme": Color("#DC2626"),
	"freedom": Color("#3730A3"),
	"sanity": Color("#14B8A6"),
	"truth": Color("#2563EB"),
	"bond": Color("#DB2777"),
	"outside": Color("#0EA5E9"),
	"place": Color("#7C2D12"),
	"item": Color("#D97706"),
	"event": Color("#EAB308")
}

const TAG_ROLE_HINTS := {
	"psy": "可用异能抵扣打牌体力，绿牌与蓝牌留在场上计入异能标志数",
	"trust": "可用信任度抵扣打牌体力，绿牌与蓝牌留在场上计入信任标志数",
	"clue": "获取线索、点亮医院房间推进路线，留在场上计入线索标志数",
	"scheme": "积攒隐患、推进混乱或集中换取体力，留在场上计入筹谋标志数",
	"freedom": "提供机会与资源互换，留在场上计入自由标志数",
	"sanity": "代表清醒镇定与心智自持，留在场上计入理智标志数并与高理智收益联动",
	"truth": "留在场上累积真相标志数，逐步解锁高阶真相牌与里程碑",
	"bond": "可扣减羁绊低费拿高产出，也可叠高羁绊或羁绊标志换取终局高分",
	"outside": "侧重恢复理智、减免体力费用与提升每晚产出",
	"place": "侧重提升每晚属性产出，并与点亮地图房间联动",
	"item": "多为可放标记的蓝牌，攒够标记可换取体力或终局得分",
	"event": "红牌标志，打出结算后单独叠放计分，不计入在场标志数"
}

# 八名实验体角色独立故事背景涂装（同时驱动角色档案卡、左侧个人监护舱、局内领地微光、出牌光效与地图占领印记）
const ROLE_LIVERIES := {
	"R01": {
		"title": "51号病患",
		"primary": Color("#3B6480"),
		"accent": Color("#5B9BD5"),
		"secondary": Color("#DCE6F0"),
		"dark_bg": Color("#18212C"),
		"paper_bg": Color("#F4F6F9"),
		"crest": "fountain_pen"
	},
	"R02": {
		"title": "52号病患",
		"primary": Color("#C24B6C"),
		"accent": Color("#F47296"),
		"secondary": Color("#F6E2EA"),
		"dark_bg": Color("#241926"),
		"paper_bg": Color("#FAF4F6"),
		"crest": "twin_stars"
	},
	"R03": {
		"title": "53号病患",
		"primary": Color("#B83B48"),
		"accent": Color("#F06449"),
		"secondary": Color("#EFE5DF"),
		"dark_bg": Color("#2A171B"),
		"paper_bg": Color("#F8F3EF"),
		"crest": "broken_shackle"
	},
	"R04": {
		"title": "前代实验体",
		"primary": Color("#6352A3"),
		"accent": Color("#9F87F5"),
		"secondary": Color("#E6E1F5"),
		"dark_bg": Color("#1C1830"),
		"paper_bg": Color("#F5F3FA"),
		"crest": "spiral_journal"
	},
	"R05": {
		"title": "17号病患",
		"primary": Color("#4B7A70"),
		"accent": Color("#6EB5A5"),
		"secondary": Color("#E4EFEA"),
		"dark_bg": Color("#182523"),
		"paper_bg": Color("#F3F7F5"),
		"crest": "folded_wing"
	},
	"R06": {
		"title": "匿名病患",
		"primary": Color("#962E54"),
		"accent": Color("#D49B42"),
		"secondary": Color("#EFE3D8"),
		"dark_bg": Color("#1B131E"),
		"paper_bg": Color("#F7F2F0"),
		"crest": "split_mask"
	},
	"R07": {
		"title": "异乡少女",
		"primary": Color("#CC6633"),
		"accent": Color("#F2994A"),
		"secondary": Color("#F7EAE0"),
		"dark_bg": Color("#291C16"),
		"paper_bg": Color("#FAF5F0"),
		"crest": "sun_compass"
	},
	"R08": {
		"title": "独行玩家",
		"primary": Color("#B58426"),
		"accent": Color("#E5B84B"),
		"secondary": Color("#F2ECE0"),
		"dark_bg": Color("#242018"),
		"paper_bg": Color("#F8F6F0"),
		"crest": "golden_lock"
	}
}

func _ready() -> void:
	_setup_fonts_and_theme()
	_load_json_data()
	_preload_icons()

func _setup_fonts_and_theme() -> void:
	var sf_reg := SystemFont.new()
	sf_reg.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans SC", "SimHei"])
	sf_reg.font_weight = 450
	sf_reg.hinting = TextServer.HINTING_LIGHT
	sf_reg.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sf_reg.oversampling = 2.0

	var sf_bold := SystemFont.new()
	sf_bold.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans SC", "SimHei"])
	sf_bold.font_weight = 700
	sf_bold.hinting = TextServer.HINTING_LIGHT
	sf_bold.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sf_bold.oversampling = 2.0

	var sf_num := SystemFont.new()
	sf_num.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Semibold", "DIN Alternate", "Microsoft YaHei UI"])
	sf_num.font_weight = 700
	sf_num.hinting = TextServer.HINTING_LIGHT
	sf_num.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	sf_num.oversampling = 2.0

	var reg_ttf: FontFile = load("res://assets/fonts/clinical_regular.ttf") as FontFile
	var bold_ttf: FontFile = load("res://assets/fonts/clinical_bold.ttf") as FontFile
	if reg_ttf != null:
		reg_ttf.hinting = TextServer.HINTING_LIGHT
		reg_ttf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		reg_ttf.oversampling = 2.0
		reg_ttf.fallbacks = [sf_reg]
		font_sans = reg_ttf
	else:
		font_sans = sf_reg

	if bold_ttf != null:
		bold_ttf.hinting = TextServer.HINTING_LIGHT
		bold_ttf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		bold_ttf.oversampling = 2.0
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
	clinical_theme.default_font_size = 16

	var btn_normal := make_box(COL_SLATE_MID, COL_SLATE_SOFT, 1, 8, 14, 8)
	var btn_hover := make_box(COL_TEAL_PRIMARY, COL_TEAL_BRIGHT, 1, 8, 14, 8)
	var btn_pressed := make_box(Color("#1F4E66"), COL_TEAL_BRIGHT, 1, 8, 14, 8)
	var btn_disabled := make_box(Color("#D4DBE3"), Color("#BFC8D4"), 1, 8, 14, 8)

	clinical_theme.set_stylebox("normal", "Button", btn_normal)
	clinical_theme.set_stylebox("hover", "Button", btn_hover)
	clinical_theme.set_stylebox("pressed", "Button", btn_pressed)
	clinical_theme.set_stylebox("disabled", "Button", btn_disabled)
	clinical_theme.set_stylebox("focus", "Button", btn_hover)
	clinical_theme.set_color("font_color", "Button", Color("#F2F4F8"))
	clinical_theme.set_color("font_hover_color", "Button", Color("#FFFFFF"))
	clinical_theme.set_color("font_pressed_color", "Button", Color("#FFFFFF"))
	clinical_theme.set_color("font_disabled_color", "Button", Color("#7D8796"))
	clinical_theme.set_color("font_color", "Label", COL_INK)

static func get_role_livery(role_id: String) -> Dictionary:
	if ROLE_LIVERIES.has(role_id):
		return ROLE_LIVERIES[role_id]
	return ROLE_LIVERIES["R01"]

static func draw_role_crest(canvas: CanvasItem, center: Vector2, rad: float, role_id: String, alpha: float = 0.28) -> void:
	var liv := get_role_livery(role_id)
	var col: Color = liv["accent"]
	col.a = alpha
	var motif := String(liv.get("crest", "fountain_pen"))
	match motif:
		"twin_stars":
			# 穿透中央竖直白墙的同心双星光晕（52号·单小伊）
			canvas.draw_line(center + Vector2(0, -rad * 1.05), center + Vector2(0, rad * 1.05), col, 2.2, true)
			canvas.draw_arc(center + Vector2(-rad * 0.32, 0), rad * 0.48, 0.0, TAU, 32, col, 1.8, true)
			canvas.draw_arc(center + Vector2(rad * 0.32, 0), rad * 0.48, 0.0, TAU, 32, col, 1.8, true)
			canvas.draw_circle(center + Vector2(rad * 0.32, 0), rad * 0.14, col)
		"broken_shackle":
			# 挣断锁扣的棘刺心电折线（53号·单小喵）
			canvas.draw_arc(center, rad * 0.68, 0.35, PI * 1.45, 24, col, 2.4, true)
			var pts := PackedVector2Array([
				center + Vector2(-rad * 0.9, rad * 0.15),
				center + Vector2(-rad * 0.35, rad * 0.15),
				center + Vector2(-rad * 0.12, -rad * 0.58),
				center + Vector2(rad * 0.18, rad * 0.52),
				center + Vector2(rad * 0.42, -rad * 0.22),
				center + Vector2(rad * 0.92, -rad * 0.22)
			])
			canvas.draw_polyline(pts, col, 2.2, true)
		"spiral_journal":
			# 展开旧日记与双螺旋谐振波（前代实验体·珂珂）
			canvas.draw_rect(Rect2(center - Vector2(rad * 0.72, rad * 0.52), Vector2(rad * 1.44, rad * 1.04)), col, false, 1.8)
			canvas.draw_line(center + Vector2(0, -rad * 0.52), center + Vector2(0, rad * 0.52), col, 1.6, true)
			canvas.draw_arc(center + Vector2(0, -rad * 0.1), rad * 0.36, 0.0, TAU, 28, col, 1.6, true)
		"folded_wing":
			# 折翼白鸽与封条（17号·诗琪）
			canvas.draw_arc(center + Vector2(-rad * 0.2, rad * 0.1), rad * 0.65, -PI * 0.85, -0.1, 20, col, 2.0, true)
			canvas.draw_arc(center + Vector2(rad * 0.2, rad * 0.1), rad * 0.65, -PI + 0.1, -PI * 0.15, 20, col, 2.0, true)
			canvas.draw_line(center + Vector2(-rad * 0.75, rad * 0.32), center + Vector2(rad * 0.75, -rad * 0.18), col, 2.4, true)
		"split_mask":
			# 半裂几何戏剧假面与提线（小丑）
			var diamond := PackedVector2Array([
				center + Vector2(0, -rad * 0.85),
				center + Vector2(rad * 0.68, 0),
				center + Vector2(0, rad * 0.85),
				center + Vector2(-rad * 0.68, 0),
				center + Vector2(0, -rad * 0.85)
			])
			canvas.draw_polyline(diamond, col, 2.0, true)
			canvas.draw_line(center + Vector2(0, -rad * 0.95), center + Vector2(rad * 0.12, rad * 0.85), col, 1.8, true)
		"sun_compass":
			# 八芒星指南针与延伸双轨（异乡少女·婕娜）
			canvas.draw_arc(center, rad * 0.58, 0.0, TAU, 28, col, 1.8, true)
			for i in range(8):
				var ang := float(i) * PI * 0.25
				var r_out := rad * (0.95 if i % 2 == 0 else 0.72)
				canvas.draw_line(center + Vector2.from_angle(ang) * (rad * 0.32), center + Vector2.from_angle(ang) * r_out, col, 1.8, true)
		"golden_lock":
			# 菱形锁孔与麦穗（独行玩家·秋秋）
			canvas.draw_arc(center, rad * 0.66, 0.0, TAU, 28, col, 2.0, true)
			canvas.draw_circle(center + Vector2(0, -rad * 0.12), rad * 0.18, col)
			canvas.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-rad * 0.12, -rad * 0.04),
				center + Vector2(rad * 0.12, -rad * 0.04),
				center + Vector2(rad * 0.20, rad * 0.42),
				center + Vector2(-rad * 0.20, rad * 0.42)
			]), col)
		_:
			# 断尖钢笔与方格病历页（51号·单小林）
			canvas.draw_rect(Rect2(center - Vector2(rad * 0.62, rad * 0.72), Vector2(rad * 1.24, rad * 1.44)), col, false, 1.6)
			var nib := PackedVector2Array([
				center + Vector2(rad * 0.45, -rad * 0.55),
				center + Vector2(rad * 0.10, rad * 0.28),
				center + Vector2(-rad * 0.38, rad * 0.48),
				center + Vector2(-rad * 0.18, -rad * 0.02),
				center + Vector2(rad * 0.45, -rad * 0.55)
			])
			canvas.draw_polyline(nib, col, 2.0, true)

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

static func draw_panel_pod(canvas: CanvasItem, rect: Rect2, bg: Color, border: Color, radius: int = 12, shadow_size: int = 12, shadow_alpha: float = 0.30, border_w: int = 1) -> void:
	var r_aligned := Rect2(rect.position.round(), rect.size.round())
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if shadow_size > 0 and shadow_alpha > 0.001:
		sb.shadow_size = shadow_size
		sb.shadow_color = Color(0.04, 0.05, 0.08, shadow_alpha)
		sb.shadow_offset = Vector2(0, 4)
	canvas.draw_style_box(sb, r_aligned)
	if r_aligned.size.x > float(radius * 2 + 8):
		var hi_col := Color(1.0, 1.0, 1.0, 0.08 if bg.get_luminance() < 0.35 else 0.70)
		canvas.draw_line(
			Vector2(r_aligned.position.x + float(radius), r_aligned.position.y + 1.0),
			Vector2(r_aligned.end.x - float(radius), r_aligned.position.y + 1.0),
			hi_col,
			1.0
		)

static func draw_pill(canvas: CanvasItem, rect: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 1, radius: int = -1) -> void:
	var r_aligned := Rect2(rect.position.round(), rect.size.round())
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	var rad := int(r_aligned.size.y * 0.5) if radius < 0 else radius
	sb.set_corner_radius_all(rad)
	if border.a > 0.001 and border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	canvas.draw_style_box(sb, r_aligned)

static func draw_octagon_badge(canvas: CanvasItem, rect: Rect2, fill_col: Color, border_col: Color, border_w: float = 1.8) -> void:
	var r := Rect2(rect.position.round(), rect.size.round())
	var cut := minf(r.size.x, r.size.y) * 0.27
	var pts := PackedVector2Array([
		Vector2(r.position.x + cut, r.position.y),
		Vector2(r.end.x - cut, r.position.y),
		Vector2(r.end.x, r.position.y + cut),
		Vector2(r.end.x, r.end.y - cut),
		Vector2(r.end.x - cut, r.end.y),
		Vector2(r.position.x + cut, r.end.y),
		Vector2(r.position.x, r.end.y - cut),
		Vector2(r.position.x, r.position.y + cut)
	])
	canvas.draw_colored_polygon(pts, fill_col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	canvas.draw_polyline(closed, border_col, border_w, true)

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
		"title_keyart", "endgame_escape_dawn", "endgame_lockdown_cage",
		"role_R01", "role_R02", "role_R03", "role_R04",
		"role_R05", "role_R06", "role_R07", "role_R08",
		"card_ward", "card_psy", "card_bond", "card_sky", "card_crisis", "card_item"
	]
	for an in art_names:
		var ap := "res://assets/art/%s.png" % an
		if ResourceLoader.exists(ap):
			art_textures[an] = load(ap)

func get_title_art() -> Texture2D:
	return art_textures.get("title_keyart", null)

func get_endgame_art(escaped: bool) -> Texture2D:
	var key := "endgame_escape_dawn" if escaped else "endgame_lockdown_cage"
	return art_textures.get(key, get_title_art())

func get_role_portrait(role_id: String) -> Texture2D:
	return art_textures.get("role_" + role_id, null)

func get_card_art(tags: Array, card_type: String = "green") -> Texture2D:
	for t in tags:
		var ts := String(t)
		match ts:
			"item":
				if art_textures.has("card_item"):
					return art_textures["card_item"]
			"psy", "sanity":
				return art_textures.get("card_psy", null)
			"trust", "bond":
				return art_textures.get("card_bond", null)
			"outside", "freedom", "truth":
				return art_textures.get("card_sky", null)
			"scheme", "event":
				return art_textures.get("card_crisis", null)
			"place", "clue":
				return art_textures.get("card_ward", null)
	if card_type == "red":
		return art_textures.get("card_crisis", null)
	if card_type == "blue":
		return art_textures.get("card_item", art_textures.get("card_psy", null))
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

static func tag_color(tag_key: String) -> Color:
	return TAG_COLORS.get(tag_key, COL_SLATE_MID)

static func tag_role_hint(tag_key: String) -> String:
	return String(TAG_ROLE_HINTS.get(tag_key, ""))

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
		"authority": return Color("#2B72B8")
		"chaos": return COL_HAZARD
		"expValue": return COL_TEAL_PRIMARY
	return COL_SLATE_MID
