extends Node

const EPISODE_FILES: Array[String] = [
	"res://data/episodes/ep01.json",
	"res://data/episodes/ep02.json",
	"res://data/episodes/ep03.json",
	"res://data/episodes/ep04.json",
	"res://data/episodes/ep05.json",
	"res://data/episodes/ep06.json",
	"res://data/episodes/ep07.json",
]

const DEFAULT_EPISODE_META: Array[Dictionary] = [
	{"episode_id": "Episode-01", "chapter_title": "苍白有瑕的囚笼", "source_file": "Episode-01 苍白有瑕的囚笼.md"},
	{"episode_id": "Episode-02", "chapter_title": "铁锈晕染的喜欢", "source_file": "Episode-02 铁锈晕染的喜欢.md"},
	{"episode_id": "Episode-03", "chapter_title": "二者难兼的希望", "source_file": "Episode-03 二者难兼的希望.md"},
	{"episode_id": "Episode-04", "chapter_title": "无选择的糖", "source_file": "Episode-04 无选择的糖.md"},
	{"episode_id": "Episode-05", "chapter_title": "墨色晕染的白纸", "source_file": "Episode-05 墨色晕染的白纸.md"},
	{"episode_id": "Episode-06", "chapter_title": "光与暗的界限", "source_file": "Episode-06 光与暗的界限.md"},
	{"episode_id": "Episode-07", "chapter_title": "夜色喧嚣落幕", "source_file": "Episode-07 夜色喧嚣落幕.md"},
]

const STAT_LABELS: Dictionary = {
	"exp_value": "实验价值",
	"authority": "权限",
	"sanity": "理智",
	"bond": "羁绊",
	"truth": "真相",
}

const STAT_ICON_MAP: Dictionary = {
	"exp_value": "res://assets/icons/res_expValue.svg",
	"authority": "res://assets/icons/res_authority.svg",
	"sanity": "res://assets/icons/res_sanity.svg",
	"bond": "res://assets/icons/res_bond.svg",
	"truth": "res://assets/icons/tag_truth.svg",
	"memory": "res://assets/icons/res_memory.svg",
}

var font_regular: Font = null
var font_bold: Font = null
var global_theme: Theme = null

var tag_labels: Dictionary = {}
var fragments: Array[Dictionary] = []
var fragments_by_id: Dictionary = {}
var fragments_by_episode: Dictionary = {}
var episodes: Array[Dictionary] = []

var _tex_cache: Dictionary = {}
var _loaded_ep_flags: Array[bool] = [false, false, false, false, false, false, false]


func _ready() -> void:
	_init_fonts_and_theme()
	load_memory_catalog()
	reload_episodes()
	if get_tree() != null and get_tree().root != null and global_theme != null:
		get_tree().root.theme = global_theme


func _init_fonts_and_theme() -> void:
	font_regular = _attach_cjk_fallbacks(_load_font_safe("res://assets/fonts/clinical_regular.ttf"), false)
	font_bold = _attach_cjk_fallbacks(_load_font_safe("res://assets/fonts/clinical_bold.ttf"), true)
	if font_bold == null:
		font_bold = font_regular

	global_theme = Theme.new()
	if font_regular != null:
		global_theme.default_font = font_regular
	global_theme.default_font_size = 22

	var btn_normal := make_panel_style(
		Color(0.082, 0.102, 0.138, 0.92),
		Color(0.56, 0.66, 0.78, 0.45),
		1,
		5,
		16,
		8
	)
	var btn_hover := make_panel_style(
		Color(0.145, 0.188, 0.255, 0.96),
		Color(0.68, 0.84, 0.98, 0.88),
		1,
		5,
		16,
		8
	)
	var btn_pressed := make_panel_style(
		Color(0.20, 0.27, 0.36, 0.98),
		Color(0.78, 0.92, 1.0, 1.0),
		1,
		5,
		16,
		8
	)
	var btn_disabled := make_panel_style(
		Color(0.06, 0.07, 0.09, 0.65),
		Color(0.30, 0.34, 0.40, 0.30),
		1,
		5,
		16,
		8
	)
	var btn_focus := make_panel_style(
		Color(0.145, 0.188, 0.255, 0.96),
		Color(0.58, 0.86, 1.0, 0.95),
		2,
		5,
		16,
		8
	)

	global_theme.set_stylebox("normal", "Button", btn_normal)
	global_theme.set_stylebox("hover", "Button", btn_hover)
	global_theme.set_stylebox("pressed", "Button", btn_pressed)
	global_theme.set_stylebox("disabled", "Button", btn_disabled)
	global_theme.set_stylebox("focus", "Button", btn_focus)

	global_theme.set_color("font_color", "Button", Color(0.92, 0.95, 0.98, 1.0))
	global_theme.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	global_theme.set_color("font_pressed_color", "Button", Color(0.72, 0.90, 1.0, 1.0))
	global_theme.set_color("font_disabled_color", "Button", Color(0.45, 0.49, 0.55, 0.72))
	global_theme.set_color("font_color", "Label", Color(0.92, 0.95, 0.98, 1.0))
	global_theme.set_color("default_color", "RichTextLabel", Color(0.92, 0.95, 0.98, 1.0))


func _load_font_safe(res_path: String) -> Font:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is Font:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var ff := FontFile.new()
		var err := ff.load_dynamic_font(abs_path)
		if err == OK:
			return ff
	return ThemeDB.fallback_font


func _attach_cjk_fallbacks(base_font: Font, is_bold: bool) -> Font:
	if base_font == null:
		return ThemeDB.fallback_font
	var sys_cjk := SystemFont.new()
	sys_cjk.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"PingFang SC",
		"Hiragino Sans GB",
		"Noto Sans CJK SC",
		"SimHei",
	])
	if is_bold:
		sys_cjk.font_weight = 700
	var sys_sym := SystemFont.new()
	sys_sym.font_names = PackedStringArray([
		"Segoe UI",
		"Segoe UI Symbol",
		"Arial Unicode MS",
		"Arial",
	])
	if is_bold:
		sys_sym.font_weight = 700
	var fb_arr: Array[Font] = [sys_cjk, sys_sym]
	if ThemeDB.fallback_font != null and ThemeDB.fallback_font != base_font:
		fb_arr.append(ThemeDB.fallback_font)
	base_font.fallbacks = fb_arr
	return base_font


func make_panel_style(
	bg: Color,
	border: Color,
	border_w: int = 1,
	radius: int = 6,
	pad_h: int = 16,
	pad_v: int = 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb


func load_tex(res_path: String, svg_scale: float = 2.0) -> Texture2D:
	if res_path.is_empty():
		return null
	var cache_key := "%s@%.2f" % [res_path, svg_scale]
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]

	var abs_path := res_path
	if res_path.begins_with("res://") or res_path.begins_with("user://"):
		abs_path = ProjectSettings.globalize_path(res_path)

	var lower_path := res_path.to_lower()
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			_tex_cache[cache_key] = res
			return res

	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		var err := ERR_CANT_OPEN
		if lower_path.ends_with(".svg"):
			var svg_str := FileAccess.get_file_as_string(abs_path)
			if not svg_str.is_empty():
				err = img.load_svg_from_string(svg_str, svg_scale)
			if err != OK:
				var fb_svg := Image.load_from_file(abs_path)
				if fb_svg != null and not fb_svg.is_empty():
					img = fb_svg
					err = OK
				else:
					err = img.load(abs_path)
		else:
			var loaded_img := Image.load_from_file(abs_path)
			if loaded_img != null and not loaded_img.is_empty():
				img = loaded_img
				err = OK
			else:
				err = img.load(abs_path)
		if err == OK and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[cache_key] = tex
			return tex

	return null


func get_portrait(character_id: String, expr: String = "normal") -> Texture2D:
	var cid := character_id.strip_edges()
	if cid.is_empty() or cid == "narrator" or cid == "none" or cid == "system":
		return null

	var clean_expr := expr.strip_edges()
	if clean_expr.is_empty():
		clean_expr = "normal"

	if cid.begins_with("res://"):
		return load_tex(cid, 1.0)
	if clean_expr.begins_with("res://"):
		return load_tex(clean_expr, 1.0)

	if clean_expr.begins_with(cid + "_"):
		var direct_p := "res://assets/pixel/portraits/%s.png" % clean_expr
		var direct_tex := load_tex(direct_p, 1.0)
		if direct_tex != null:
			return direct_tex

	var primary_path := "res://assets/pixel/portraits/%s_%s.png" % [cid, clean_expr]
	var tex := load_tex(primary_path, 1.0)
	if tex != null:
		return tex

	if clean_expr != "normal":
		var fallback_path := "res://assets/pixel/portraits/%s_normal.png" % cid
		var fb_tex := load_tex(fallback_path, 1.0)
		if fb_tex != null:
			return fb_tex

	var plain_path := "res://assets/pixel/portraits/%s.png" % cid
	return load_tex(plain_path, 1.0)


func get_tag_icon(tag_key: String) -> Texture2D:
	var p := "res://assets/icons/tag_%s.svg" % tag_key
	var tex := load_tex(p, 2.0)
	if tex != null:
		return tex
	return load_tex("res://assets/icons/tag_none.svg", 2.0)


func get_stat_icon(stat_key: String) -> Texture2D:
	var norm := normalize_stat_key(stat_key)
	var p: String = STAT_ICON_MAP.get(norm, "res://assets/icons/res_memory.svg")
	return load_tex(p, 2.0)


func normalize_stat_key(raw_key: String) -> String:
	if raw_key == "expValue" or raw_key == "exp":
		return "exp_value"
	return raw_key


func get_stat_label(stat_key: String) -> String:
	var norm := normalize_stat_key(stat_key)
	return STAT_LABELS.get(norm, norm)


func load_memory_catalog() -> void:
	tag_labels.clear()
	fragments.clear()
	fragments_by_id.clear()
	fragments_by_episode.clear()

	for i in range(1, 8):
		var ep_k := "Episode-%02d" % i
		fragments_by_episode[ep_k] = []

	var data := _read_json_dict("res://data/memory_catalog.json")
	if data.is_empty():
		return

	var raw_tags = data.get("tag_labels", {})
	if raw_tags is Dictionary:
		tag_labels = raw_tags.duplicate(true)

	var raw_frags = data.get("fragments", [])
	if raw_frags is Array:
		for item in raw_frags:
			if item is Dictionary:
				var f_dict: Dictionary = item.duplicate(true)
				var fid: String = str(f_dict.get("id", ""))
				if fid.is_empty():
					continue
				fragments.append(f_dict)
				fragments_by_id[fid] = f_dict
				var ep_key: String = str(f_dict.get("episode_key", "Episode-01"))
				if not fragments_by_episode.has(ep_key):
					fragments_by_episode[ep_key] = []
				fragments_by_episode[ep_key].append(f_dict)


func get_fragment(frag_id: String) -> Dictionary:
	return fragments_by_id.get(frag_id, {})


func get_episode_fragments(ep_key: String) -> Array:
	return fragments_by_episode.get(ep_key, [])


func reload_episodes() -> void:
	episodes.clear()
	_loaded_ep_flags = [false, false, false, false, false, false, false]
	for i in range(EPISODE_FILES.size()):
		var parsed := _read_json_dict(EPISODE_FILES[i])
		if not parsed.is_empty() and parsed.has("scenes"):
			episodes.append(parsed)
			_loaded_ep_flags[i] = true
		else:
			var fallback_ep: Dictionary = DEFAULT_EPISODE_META[i].duplicate(true)
			fallback_ep["scenes"] = []
			episodes.append(fallback_ep)


func ensure_episodes_loaded() -> void:
	if episodes.size() < EPISODE_FILES.size():
		reload_episodes()
		return
	for i in range(EPISODE_FILES.size()):
		if not _loaded_ep_flags[i]:
			var parsed := _read_json_dict(EPISODE_FILES[i])
			if not parsed.is_empty() and parsed.has("scenes"):
				episodes[i] = parsed
				_loaded_ep_flags[i] = true


func get_episode_count() -> int:
	return EPISODE_FILES.size()


func get_episode(ep_idx: int) -> Dictionary:
	ensure_episodes_loaded()
	if ep_idx < 0 or ep_idx >= episodes.size():
		return {}
	return episodes[ep_idx]


func get_episode_key(ep_idx: int) -> String:
	var ep := get_episode(ep_idx)
	var ek := str(ep.get("episode_key", ep.get("episode_id", "")))
	if ek.begins_with("Episode-"):
		return ek.substr(0, 10)
	return "Episode-%02d" % clampi(ep_idx + 1, 1, 7)


func get_episode_title(ep_idx: int) -> String:
	var ep := get_episode(ep_idx)
	var title := str(ep.get("chapter_title", ""))
	if not title.is_empty():
		return title
	if ep_idx >= 0 and ep_idx < DEFAULT_EPISODE_META.size():
		return str(DEFAULT_EPISODE_META[ep_idx]["chapter_title"])
	return ""


func get_scene(ep_idx: int, scene_idx: int) -> Dictionary:
	var ep := get_episode(ep_idx)
	var scenes: Array = ep.get("scenes", [])
	if scene_idx < 0 or scene_idx >= scenes.size():
		return {}
	var sc = scenes[scene_idx]
	if sc is Dictionary:
		return sc
	return {}


func measure_text_paragraph(
	text: String,
	font: Font = null,
	font_size: int = 24,
	max_width: float = 1200.0
) -> Dictionary:
	var use_font := font if font != null else font_regular
	if use_font == null:
		use_font = ThemeDB.fallback_font
	var tp := TextParagraph.new()
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	tp.width = maxf(64.0, max_width)
	tp.add_string(text, use_font, font_size)
	return {
		"size": tp.get_size(),
		"line_count": tp.get_line_count(),
	}


func _read_json_dict(res_path: String) -> Dictionary:
	var raw_txt := ""
	if FileAccess.file_exists(res_path):
		raw_txt = FileAccess.get_file_as_string(res_path)
	else:
		var abs_p := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			raw_txt = FileAccess.get_file_as_string(abs_p)
	if raw_txt.is_empty():
		return {}
	var j := JSON.new()
	var err := j.parse(raw_txt)
	if err != OK:
		return {}
	if j.data is Dictionary:
		return j.data
	return {}
