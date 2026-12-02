class_name DioramaStage
extends Node2D

const STAGE_WIDTH: int = 480
const STAGE_HEIGHT: int = 270

const STAGE_ANCHORS: Dictionary = {
	"ward_dual": {
		"left_bed": Vector2(88, 108),
		"left_center": Vector2(140, 138),
		"left_door": Vector2(140, 68),
		"left_wall_edge": Vector2(218, 136),
		"left_pod": Vector2(72, 176),
		"left_device": Vector2(204, 84),
		"left_corner": Vector2(68, 86),
		"right_bed": Vector2(392, 108),
		"right_center": Vector2(340, 138),
		"right_door": Vector2(340, 68),
		"right_wall_edge": Vector2(262, 136),
		"right_corner": Vector2(408, 184),
		"right_far_wall": Vector2(418, 136),
	},
	"corridor_ring": {
		"door_51": Vector2(132, 98),
		"door_52": Vector2(224, 98),
		"door_53": Vector2(316, 98),
		"corridor_mid": Vector2(240, 142),
		"passage_left": Vector2(56, 142),
		"passage_right": Vector2(424, 142),
	},
	"surgery_room": {
		"op_bed": Vector2(240, 132),
		"op_side": Vector2(204, 132),
		"op_console": Vector2(316, 104),
		"op_door": Vector2(120, 176),
	},
	"atrium_center": {
		"test_desk": Vector2(168, 148),
		"brain_vat": Vector2(232, 136),
		"glass_wall_left": Vector2(298, 148),
		"glass_cell_center": Vector2(368, 148),
		"glass_cell_wall": Vector2(322, 148),
		"upper_gallery_1": Vector2(160, 54),
		"upper_gallery_2": Vector2(220, 54),
		"upper_gallery_3": Vector2(280, 54),
	},
	"e3_water_tank": {
		"water_tank": Vector2(136, 124),
		"tank_side": Vector2(176, 134),
		"e3_corridor_corner": Vector2(74, 182),
		"e3_chart_desk": Vector2(208, 98),
		"e3_room_center": Vector2(340, 144),
		"e3_clean_pod": Vector2(282, 104),
		"e3_corner": Vector2(406, 182),
	},
	"exit_sunlight": {
		"tunnel_mouth": Vector2(96, 148),
		"sunlight_edge": Vector2(220, 148),
		"grass_fall": Vector2(328, 154),
	},
	"sky_tree": {
		"limo_pos": Vector2(116, 156),
		"crosswalk": Vector2(224, 156),
		"cafe_window": Vector2(308, 120),
		"playground_rail": Vector2(392, 148),
		"lost_kid_pos": Vector2(256, 174),
	},
}

var current_stage_id: String = "ward_dual"
var current_lighting: String = "clinical_bright"

var _stage_root: Node2D = null
var _bg_sprite: Sprite2D = null
var _under_fx_canvas: Node2D = null
var _y_sort_layer: Node2D = null
var _over_fx_canvas: Node2D = null
var _lighting_canvas: Node2D = null

var _actors: Dictionary = {}
var _stage_props: Array[Node2D] = []
var _brain_vat_prop: Sprite2D = null
var _markers: Array = []

var _clock: float = 0.0
var _left_door_open: float = 0.0
var _left_door_target: float = 0.0
var _left_palm_flash: float = 0.0
var _right_door_open: float = 0.0
var _right_door_target: float = 0.0
var _right_palm_flash: float = 0.0

var _doodle_cats: bool = false
var _doodle_rabbits: bool = false
var _doodle_map: bool = false

var _telepathy_active: bool = false
var _telepathy_alpha: float = 0.0
var _transparent_wall: bool = false
var _transparent_alpha: float = 0.0
var _brain_vat_risen: bool = false
var _brain_vat_progress: float = 0.0
var _ceiling_proj_active: bool = false
var _ceiling_proj_alpha: float = 0.0
var _water_submerge_timer: float = 0.0
var _clean_foam_timer: float = 0.0
var _alarm_timer: float = 0.0
var _headache_timer: float = 0.0

var _ripples: Array = []
var _candies: Array = []
var _particles: Array = []


class UnderFxCanvas extends Node2D:
	var host: DioramaStage = null

	func _draw() -> void:
		if host != null:
			host._draw_under_fx(self)


class OverFxCanvas extends Node2D:
	var host: DioramaStage = null

	func _draw() -> void:
		if host != null:
			host._draw_over_fx(self)


class LightingCanvas extends Node2D:
	var host: DioramaStage = null

	func _draw() -> void:
		if host != null:
			host._draw_lighting(self)


func _ready() -> void:
	_ensure_layers()
	if _bg_sprite.texture == null:
		load_stage(current_stage_id, current_lighting)


func _ensure_layers() -> void:
	if _stage_root != null:
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_stage_root = Node2D.new()
	_stage_root.name = "StageRoot"
	add_child(_stage_root)

	_bg_sprite = Sprite2D.new()
	_bg_sprite.name = "Background"
	_bg_sprite.centered = false
	_bg_sprite.z_index = 0
	_bg_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage_root.add_child(_bg_sprite)

	var under := UnderFxCanvas.new()
	under.name = "UnderFx"
	under.host = self
	under.z_index = 1
	_stage_root.add_child(under)
	_under_fx_canvas = under

	_y_sort_layer = Node2D.new()
	_y_sort_layer.name = "YSortActorsAndProps"
	_y_sort_layer.y_sort_enabled = true
	_y_sort_layer.z_index = 2
	_stage_root.add_child(_y_sort_layer)

	var over := OverFxCanvas.new()
	over.name = "OverFx"
	over.host = self
	over.z_index = 3
	_stage_root.add_child(over)
	_over_fx_canvas = over

	var light := LightingCanvas.new()
	light.name = "LightingOverlay"
	light.host = self
	light.z_index = 4
	_stage_root.add_child(light)
	_lighting_canvas = light

	_seed_ambient_particles()


func _seed_ambient_particles() -> void:
	_particles.clear()
	for i in range(28):
		_particles.append({
			"x": float((i * 73 + 29) % (STAGE_WIDTH - 60)) + 30.0,
			"y": float((i * 47 + 19) % (STAGE_HEIGHT - 60)) + 24.0,
			"vx": float((i % 5) - 2) * 3.2,
			"vy": -6.0 - float(i % 4) * 3.5,
			"phase": float(i) * 0.63,
			"size": 1.0 if (i % 3 != 0) else 2.0,
		})


func load_stage(p_stage_id: String, p_lighting: String = "clinical_bright") -> void:
	_ensure_layers()
	var clean_id := p_stage_id.strip_edges()
	if not STAGE_ANCHORS.has(clean_id):
		clean_id = "ward_dual"
	current_stage_id = clean_id

	var bg_path := "res://assets/pixel/stages/%s.png" % current_stage_id
	var bg_tex: Texture2D = null
	if ResourceLoader.exists(bg_path):
		bg_tex = load(bg_path) as Texture2D
	if bg_tex == null:
		bg_tex = _build_fallback_stage_tex()
	_bg_sprite.texture = bg_tex

	_reset_stage_fx_state()
	_rebuild_stage_props()
	set_lighting(p_lighting)
	_queue_all_redraw()


func _build_fallback_stage_tex() -> ImageTexture:
	var img := Image.create(STAGE_WIDTH, STAGE_HEIGHT, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.07, 0.11, 1.0))
	img.fill_rect(Rect2i(48, 36, 384, 180), Color(0.88, 0.92, 0.96, 1.0))
	return ImageTexture.create_from_image(img)


func _reset_stage_fx_state() -> void:
	_left_door_open = 0.0
	_left_door_target = 0.0
	_left_palm_flash = 0.0
	_right_door_open = 0.0
	_right_door_target = 0.0
	_right_palm_flash = 0.0
	_doodle_cats = false
	_doodle_rabbits = false
	_doodle_map = false
	_telepathy_active = false
	_telepathy_alpha = 0.0
	_transparent_wall = false
	_transparent_alpha = 0.0
	_brain_vat_risen = false
	_brain_vat_progress = 0.0
	_ceiling_proj_active = false
	_ceiling_proj_alpha = 0.0
	_water_submerge_timer = 0.0
	_clean_foam_timer = 0.0
	_alarm_timer = 0.0
	_headache_timer = 0.0
	_ripples.clear()
	_candies.clear()
	_stage_root.position = Vector2.ZERO


func _clear_stage_props() -> void:
	for p in _stage_props:
		if is_instance_valid(p):
			p.queue_free()
	_stage_props.clear()
	_brain_vat_prop = null


func _add_prop_sprite(tex_name: String, anchor_pos: Vector2, foot_offset_y: float = 0.0) -> Sprite2D:
	var path := "res://assets/pixel/stages/%s.png" % tex_name
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	sp.position = Vector2(roundf(anchor_pos.x), roundf(anchor_pos.y))
	sp.offset = Vector2(-roundf(tw * 0.5), -th + foot_offset_y)
	_y_sort_layer.add_child(sp)
	_stage_props.append(sp)
	return sp


func _rebuild_stage_props() -> void:
	_clear_stage_props()
	match current_stage_id:
		"ward_dual":
			_add_prop_sprite("prop_bed_left", Vector2(88, 102), 8.0)
			_add_prop_sprite("prop_clean_pod", Vector2(72, 180), 2.0)
			_add_prop_sprite("prop_monitor_pillar", Vector2(204, 80), 2.0)
			_add_prop_sprite("prop_bed_right", Vector2(392, 102), 8.0)
			_add_prop_sprite("prop_monitor_pillar", Vector2(276, 80), 2.0)
		"surgery_room":
			_add_prop_sprite("prop_op_bed", Vector2(240, 128), 8.0)
			_add_prop_sprite("prop_op_console", Vector2(316, 100), 2.0)
		"atrium_center":
			_add_prop_sprite("prop_test_desk", Vector2(168, 144), 4.0)
			_brain_vat_prop = _add_prop_sprite("prop_brain_vat", Vector2(232, 140), 2.0)
			if _brain_vat_prop != null:
				_brain_vat_prop.visible = false
				_brain_vat_prop.scale = Vector2(1.0, 0.05)
		"e3_water_tank":
			_add_prop_sprite("prop_water_tank", Vector2(136, 128), 4.0)
			_add_prop_sprite("prop_chart_desk", Vector2(208, 96), 2.0)
			_add_prop_sprite("prop_clean_pod", Vector2(282, 106), 2.0)
			_add_prop_sprite("prop_music_box", Vector2(340, 136), 2.0)
		"sky_tree":
			_add_prop_sprite("prop_limo", Vector2(112, 150), 2.0)


func set_lighting(p_lighting: String) -> void:
	_ensure_layers()
	var l := p_lighting.strip_edges().to_lower()
	if l == "":
		l = "clinical_bright"
	current_lighting = l
	_queue_all_redraw()


func get_anchor(anchor_or_pos: Variant) -> Vector2:
	if anchor_or_pos is Vector2:
		return anchor_or_pos
	if anchor_or_pos is Vector2i:
		return Vector2(anchor_or_pos)
	if anchor_or_pos is Array:
		var arr: Array = anchor_or_pos
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	if anchor_or_pos is Dictionary:
		var d: Dictionary = anchor_or_pos
		if d.has("x") and d.has("y"):
			return Vector2(float(d["x"]), float(d["y"]))
	if anchor_or_pos is String:
		var key: String = anchor_or_pos.strip_edges()
		if STAGE_ANCHORS.has(current_stage_id):
			var local_map: Dictionary = STAGE_ANCHORS[current_stage_id]
			if local_map.has(key):
				return local_map[key]
		for st_key in STAGE_ANCHORS.keys():
			var any_map: Dictionary = STAGE_ANCHORS[st_key]
			if any_map.has(key):
				return any_map[key]
		if key == "center":
			return Vector2(240, 140)
	return Vector2(240, 140)


func get_walkable_rects(protagonist_id: String = "xiaolin") -> Array:
	var pid := protagonist_id.strip_edges().to_lower()
	match current_stage_id:
		"ward_dual":
			if pid == "xiaoyi":
				return [Rect2(256, 72, 168, 132)]
			return [Rect2(56, 72, 168, 132)]
		"corridor_ring":
			return [Rect2(44, 96, 392, 96)]
		"surgery_room":
			return [Rect2(96, 84, 288, 120)]
		"atrium_center":
			if _actors.has(pid) and is_instance_valid(_actors[pid]):
				var actor_node: PixelActor = _actors[pid]
				if actor_node.position.x >= 308.0:
					return [Rect2(316, 96, 108, 110)]
			if pid == "no53":
				return [Rect2(316, 96, 108, 110)]
			return [Rect2(64, 92, 236, 118)]
		"e3_water_tank":
			if _actors.has(pid) and is_instance_valid(_actors[pid]):
				var e3_actor: PixelActor = _actors[pid]
				if e3_actor.position.x >= 246.0:
					return [Rect2(256, 80, 176, 128)]
				return [Rect2(48, 80, 188, 128)]
			if pid == "xiaoyi":
				return [Rect2(256, 80, 176, 128)]
			return [Rect2(48, 80, 188, 128)]
		"exit_sunlight":
			return [Rect2(64, 96, 352, 112)]
		"sky_tree":
			return [Rect2(48, 98, 384, 112)]
	return [Rect2(48, 72, 384, 136)]


func spawn_or_get_actor(p_actor_id: String) -> PixelActor:
	_ensure_layers()
	var clean_id := p_actor_id.strip_edges()
	if clean_id == "":
		clean_id = "xiaolin"
	if _actors.has(clean_id) and is_instance_valid(_actors[clean_id]):
		return _actors[clean_id]

	var actor := PixelActor.new()
	actor.name = "Actor_" + clean_id
	_y_sort_layer.add_child(actor)
	actor.setup(clean_id)
	actor.position = _default_spawn_pos(clean_id)
	_actors[clean_id] = actor
	return actor


func _default_spawn_pos(p_actor_id: String) -> Vector2:
	if current_stage_id == "ward_dual":
		if p_actor_id == "xiaoyi":
			return Vector2(340, 138)
		return Vector2(140, 138)
	var rects := get_walkable_rects(p_actor_id)
	if not rects.is_empty() and rects[0] is Rect2:
		var r: Rect2 = rects[0]
		return (r.position + r.size * 0.5).round()
	return Vector2(240, 140)


func remove_actor(p_actor_id: String) -> void:
	var clean_id := p_actor_id.strip_edges()
	if _actors.has(clean_id):
		var node: Variant = _actors[clean_id]
		_actors.erase(clean_id)
		if is_instance_valid(node):
			(node as Node).queue_free()


func clear_actors() -> void:
	for k in _actors.keys():
		var node: Variant = _actors[k]
		if is_instance_valid(node):
			(node as Node).queue_free()
	_actors.clear()


func trigger_fx(fx_name: String, params: Dictionary = {}) -> void:
	_ensure_layers()
	var fx := fx_name.strip_edges()
	match fx:
		"door_open_left":
			_left_door_target = 1.0
			_left_palm_flash = 1.0
		"door_close_left":
			_left_door_target = 0.0
			_hide_exited_door_npcs(Vector2(140.0, 68.0))
		"door_open_right":
			_right_door_target = 1.0
			_right_palm_flash = 1.0
		"door_close_right":
			_right_door_target = 0.0
			_hide_exited_door_npcs(Vector2(340.0, 68.0))
		"knock_ripple":
			var r_pos := Vector2(240, 136)
			if params.has("pos"):
				r_pos = get_anchor(params["pos"])
			elif params.has("anchor"):
				r_pos = get_anchor(params["anchor"])
			_ripples.append({"pos": r_pos, "age": 0.0, "max_age": 1.35})
			_ripples.append({"pos": r_pos, "age": -0.22, "max_age": 1.35})
		"lights_off":
			set_lighting("night_dark")
		"lights_on":
			set_lighting("clinical_bright")
		"wall_doodle_cats":
			_doodle_cats = bool(params.get("active", true))
		"wall_doodle_rabbits":
			_doodle_rabbits = bool(params.get("active", true))
		"wall_doodle_map":
			_doodle_map = bool(params.get("active", true))
		"telepathy_stars":
			_telepathy_active = bool(params.get("active", true))
		"telepathy_wave":
			_telepathy_active = true
			var tw_pos := get_anchor(params.get("pos", Vector2(240, 136)))
			_ripples.append({"pos": tw_pos, "age": 0.0, "max_age": 1.35})
		"headache_pulse", "screen_shake":
			_headache_timer = float(params.get("duration", 1.15))
		"transparent_wall_on", "wall_transparent":
			_transparent_wall = true
		"transparent_wall_off", "wall_opaque":
			_transparent_wall = false
		"brain_vat_rise":
			_brain_vat_risen = true
			if _brain_vat_prop != null:
				_brain_vat_prop.visible = true
		"ceiling_projection":
			_ceiling_proj_active = bool(params.get("active", true))
		"projection_off":
			_ceiling_proj_active = false
		"scatter_candies":
			var center := Vector2(142, 146)
			if params.has("pos"):
				center = get_anchor(params["pos"])
			_spawn_candies(center)
		"water_submerge":
			_water_submerge_timer = float(params.get("duration", 3.6))
		"clean_foam", "foam_wash":
			_clean_foam_timer = float(params.get("duration", 3.6))
		"alarm_flash":
			_alarm_timer = float(params.get("duration", 4.2))
		"neon_memory":
			set_lighting("neon_memory")
		"sea_horizon":
			set_lighting("sea_horizon")
		"drop_helmet":
			var h_pos := get_anchor(params.get("pos", Vector2(224, 146)))
			_add_prop_sprite("prop_dropped_helmet", h_pos, 1.0)
	_queue_all_redraw()


func _spawn_candies(origin: Vector2) -> void:
	var palette := [
		Color(1.0, 0.62, 0.22, 1.0),
		Color(0.98, 0.86, 0.32, 1.0),
		Color(0.38, 0.92, 0.82, 1.0),
		Color(0.98, 0.48, 0.64, 1.0),
	]
	for i in range(18):
		var ang := float(i) * 0.92 + 0.3
		var rad := 6.0 + float((i * 11) % 28)
		var pt := origin + Vector2(cos(ang) * rad, sin(ang) * rad * 0.65)
		_candies.append({
			"pos": pt.round(),
			"col": palette[i % palette.size()],
			"bounce": 1.0,
			"delay": float(i) * 0.025,
		})


func clear_transient_fx() -> void:
	_headache_timer = 0.0
	_alarm_timer = 0.0
	_water_submerge_timer = 0.0
	_clean_foam_timer = 0.0
	_ripples.clear()
	if _stage_root != null:
		_stage_root.position = Vector2.ZERO
	_queue_all_redraw()


func _hide_exited_door_npcs(door_pos: Vector2) -> void:
	for k in _actors.keys():
		var aid := str(k)
		if aid == "xiaolin" or aid == "xiaoyi":
			continue
		var node: Variant = _actors[k]
		if is_instance_valid(node) and node is Node2D:
			var a2d := node as Node2D
			if a2d.position.distance_to(door_pos) <= 12.0:
				a2d.visible = false


func set_interactive_markers(markers: Array) -> void:
	_ensure_layers()
	_markers = markers.duplicate(true)
	_queue_all_redraw()


func _process(delta: float) -> void:
	_clock += delta

	_left_door_open = move_toward(_left_door_open, _left_door_target, delta * 2.2)
	_right_door_open = move_toward(_right_door_open, _right_door_target, delta * 2.2)
	_left_palm_flash = maxf(0.0, _left_palm_flash - delta * 1.4)
	_right_palm_flash = maxf(0.0, _right_palm_flash - delta * 1.4)

	var tele_target := 1.0 if _telepathy_active else 0.0
	_telepathy_alpha = move_toward(_telepathy_alpha, tele_target, delta * 1.8)

	var trans_target := 1.0 if _transparent_wall else 0.0
	_transparent_alpha = move_toward(_transparent_alpha, trans_target, delta * 2.0)

	var proj_target := 1.0 if _ceiling_proj_active else 0.0
	_ceiling_proj_alpha = move_toward(_ceiling_proj_alpha, proj_target, delta * 2.2)

	if _brain_vat_risen:
		_brain_vat_progress = move_toward(_brain_vat_progress, 1.0, delta * 0.95)
		if _brain_vat_prop != null and is_instance_valid(_brain_vat_prop):
			_brain_vat_prop.visible = true
			var ease_p := 1.0 - pow(1.0 - _brain_vat_progress, 3.0)
			_brain_vat_prop.scale = Vector2(1.0, maxf(0.05, ease_p))
			var hover := sin(_clock * 2.4) * 1.0 if _brain_vat_progress >= 0.99 else 0.0
			_brain_vat_prop.position = Vector2(232.0, roundf(140.0 + hover))

	if _water_submerge_timer > 0.0:
		_water_submerge_timer = maxf(0.0, _water_submerge_timer - delta)
	if _clean_foam_timer > 0.0:
		_clean_foam_timer = maxf(0.0, _clean_foam_timer - delta)
	if _alarm_timer > 0.0:
		_alarm_timer = maxf(0.0, _alarm_timer - delta)

	if _headache_timer > 0.0:
		_headache_timer = maxf(0.0, _headache_timer - delta)
		var amp := minf(3.0, _headache_timer * 3.2)
		var sx := roundf(sin(_clock * 46.0) * amp)
		var sy := roundf(cos(_clock * 37.0) * amp * 0.6)
		_stage_root.position = Vector2(sx, sy)
	else:
		_stage_root.position = Vector2.ZERO

	var active_ripples: Array = []
	for item in _ripples:
		var rp: Dictionary = item
		rp["age"] = float(rp["age"]) + delta
		if float(rp["age"]) < float(rp["max_age"]):
			active_ripples.append(rp)
	_ripples = active_ripples

	for item in _candies:
		var cd: Dictionary = item
		if float(cd["delay"]) > 0.0:
			cd["delay"] = maxf(0.0, float(cd["delay"]) - delta)
		elif float(cd["bounce"]) > 0.0:
			cd["bounce"] = maxf(0.0, float(cd["bounce"]) - delta * 2.8)

	for item in _particles:
		var pt: Dictionary = item
		var nx := float(pt["x"]) + float(pt["vx"]) * delta
		var ny := float(pt["y"]) + float(pt["vy"]) * delta
		if ny < 20.0:
			ny = 216.0
		if nx < 24.0:
			nx = 456.0
		elif nx > 456.0:
			nx = 24.0
		pt["x"] = nx
		pt["y"] = ny

	_queue_all_redraw()


func _queue_all_redraw() -> void:
	if _under_fx_canvas != null:
		_under_fx_canvas.queue_redraw()
	if _over_fx_canvas != null:
		_over_fx_canvas.queue_redraw()
	if _lighting_canvas != null:
		_lighting_canvas.queue_redraw()


func _draw_under_fx(c: Node2D) -> void:
	if current_stage_id == "ward_dual":
		_draw_palm_door(c, 140.0, 38.0, _left_door_open, _left_palm_flash)
		_draw_palm_door(c, 340.0, 38.0, _right_door_open, _right_palm_flash)
		_draw_wall_doodles(c)

	if current_stage_id == "atrium_center" and _brain_vat_progress > 0.01:
		var glow_a := 0.55 * _brain_vat_progress
		c.draw_circle(Vector2(232, 136), 22.0, Color(0.18, 0.86, 0.92, glow_a * 0.45))
		c.draw_arc(Vector2(232, 136), 21.0, 0.0, TAU, 28, Color(0.55, 0.98, 1.0, glow_a), 1.5)

	# 散落地面水果糖颗粒
	for item in _candies:
		var cd: Dictionary = item
		if float(cd["delay"]) > 0.0:
			continue
		var p: Vector2 = cd["pos"]
		var b_off := roundf(absf(sin(float(cd["bounce"]) * PI * 2.0)) * 5.0 * float(cd["bounce"]))
		var col: Color = cd["col"]
		c.draw_rect(Rect2(p.x - 2.0, p.y + 1.0, 4.0, 1.0), Color(0.06, 0.09, 0.14, 0.45))
		c.draw_rect(Rect2(p.x - 2.0, p.y - b_off, 4.0, 2.0), Color(0.92, 0.97, 1.0, 0.72))
		c.draw_rect(Rect2(p.x - 1.0, p.y - b_off, 2.0, 2.0), col)


func _draw_palm_door(c: Node2D, door_cx: float, door_top_y: float, open_ratio: float, palm_flash: float) -> void:
	if open_ratio > 0.01:
		var gap_half := roundf(13.0 * open_ratio)
		# 深邃走廊暗洞与门外冷光投影
		c.draw_rect(Rect2(door_cx - gap_half, door_top_y, gap_half * 2.0, 34.0), Color(0.06, 0.09, 0.15, 1.0))
		c.draw_rect(Rect2(door_cx - gap_half + 1.0, door_top_y + 2.0, maxf(0.0, gap_half * 2.0 - 2.0), 4.0), Color(0.56, 0.88, 0.98, 0.55 * open_ratio))
		c.draw_rect(Rect2(door_cx - gap_half, door_top_y + 34.0, gap_half * 2.0, 10.0), Color(0.72, 0.92, 1.0, 0.22 * open_ratio))
		# 左右裂开的白色厚门扇侧边
		c.draw_rect(Rect2(door_cx - gap_half - 2.0, door_top_y, 2.0, 34.0), Color(0.68, 0.78, 0.88, 1.0))
		c.draw_rect(Rect2(door_cx + gap_half, door_top_y, 2.0, 34.0), Color(0.68, 0.78, 0.88, 1.0))

	if palm_flash > 0.01:
		# 纯像素几何手掌纹识别脉冲（掌心+五指，零文字）
		var pc := Vector2(door_cx + 18.0, door_top_y + 18.0)
		var pa := palm_flash
		c.draw_circle(pc, 6.0, Color(0.28, 0.92, 0.96, 0.32 * pa))
		c.draw_rect(Rect2(pc.x - 2.0, pc.y - 1.0, 4.0, 3.0), Color(0.55, 0.98, 1.0, pa))
		for fx in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			c.draw_rect(Rect2(pc.x + fx, pc.y - 4.0, 1.0, 2.0), Color(0.76, 1.0, 1.0, pa))


func _draw_wall_doodles(c: Node2D) -> void:
	var is_night := (current_lighting == "night_dark")
	var base_a := 0.95 if is_night else 0.42
	var shimmer := 0.88 + 0.12 * sin(_clock * 3.2)
	var glow_cyan := Color(0.32, 0.98, 0.88, base_a * shimmer)
	var glow_warm := Color(0.98, 0.86, 0.44, base_a * shimmer)
	var glow_grey := Color(0.64, 0.84, 0.98, base_a * shimmer)

	if _doodle_cats:
		# 九猫戏珠荧光简笔画（左病房后墙左侧 X=64..118, Y=42..64，纯像素猫形与圆珠）
		var pearl := Vector2(91.0, 52.0)
		c.draw_circle(pearl, 4.5, Color(0.98, 0.88, 0.42, 0.28 * base_a))
		c.draw_rect(Rect2(pearl.x - 1.5, pearl.y - 1.5, 3.0, 3.0), glow_warm)
		var cat_offsets := [
			Vector2(-22, -6), Vector2(-15, 5), Vector2(-8, -7), Vector2(-5, 6),
			Vector2(5, -6), Vector2(9, 6), Vector2(16, -5), Vector2(21, 5), Vector2(0, -9)
		]
		for off in cat_offsets:
			var cp: Vector2 = pearl + off
			# 小猫身体、圆头、尖双耳与翘尾巴
			c.draw_rect(Rect2(cp.x - 2.0, cp.y, 4.0, 2.0), glow_cyan)
			c.draw_rect(Rect2(cp.x - 1.0, cp.y - 2.0, 3.0, 2.0), glow_cyan)
			c.draw_rect(Rect2(cp.x - 1.0, cp.y - 3.0, 1.0, 1.0), glow_cyan)
			c.draw_rect(Rect2(cp.x + 1.0, cp.y - 3.0, 1.0, 1.0), glow_cyan)
			c.draw_line(cp + Vector2(-2.0, 0.0), cp + Vector2(-4.0, -2.0), glow_cyan, 1.0)

	if _doodle_rabbits:
		# 兔子群与童年灰兔荧光简笔画（左病房后墙中右 X=158..196, Y=44..64）
		var r_positions := [Vector2(162, 58), Vector2(170, 55), Vector2(178, 59), Vector2(186, 56), Vector2(193, 58)]
		for idx in range(r_positions.size()):
			var rp: Vector2 = r_positions[idx]
			var r_col := glow_grey if idx == 2 else glow_cyan
			c.draw_rect(Rect2(rp.x - 2.0, rp.y - 1.0, 4.0, 3.0), r_col)
			c.draw_rect(Rect2(rp.x + 1.0, rp.y - 3.0, 2.0, 2.0), r_col)
			c.draw_rect(Rect2(rp.x + 1.0, rp.y - 6.0, 1.0, 3.0), r_col)
			c.draw_rect(Rect2(rp.x + 3.0, rp.y - 5.0, 1.0, 2.0), r_col)

	if _doodle_map:
		# 圣心医院双层同心圆环与三岔甬道荧光草图（中央白墙左侧面附近 X=214, Y=96..126，纯几何圆环零文字）
		var mc := Vector2(192.0, 52.0)
		c.draw_arc(mc, 10.0, 0.0, TAU, 24, glow_cyan, 1.0)
		c.draw_arc(mc, 6.0, 0.0, TAU, 20, glow_cyan, 1.0)
		c.draw_line(mc + Vector2(-13.0, 0.0), mc + Vector2(13.0, 0.0), glow_cyan, 1.0)
		c.draw_line(mc + Vector2(0.0, -13.0), mc + Vector2(0.0, 13.0), glow_cyan, 1.0)
		c.draw_rect(Rect2(mc.x + 12.0, mc.y - 1.0, 3.0, 3.0), glow_warm)


func _draw_over_fx(c: Node2D) -> void:
	# 1. 中厅单向观察玻璃墙（实体镜面态 vs 透明青蓝玻璃态）
	if current_stage_id == "atrium_center":
		var mirror_alpha := lerpf(0.96, 0.24, _transparent_alpha)
		var wall_col := Color(0.68, 0.78, 0.88, mirror_alpha).lerp(Color(0.45, 0.88, 0.98, mirror_alpha), _transparent_alpha)
		c.draw_rect(Rect2(302.0, 64.0, 12.0, 146.0), wall_col)
		c.draw_line(Vector2(305.0, 68.0), Vector2(311.0, 92.0), Color(0.92, 0.98, 1.0, 0.55), 1.0)
		c.draw_line(Vector2(305.0, 136.0), Vector2(311.0, 162.0), Color(0.92, 0.98, 1.0, 0.45), 1.0)
		# 二楼单向观察窗镜面遮罩（开启透明时退去）
		if _transparent_alpha < 0.98:
			c.draw_rect(Rect2(64.0, 20.0, 360.0, 36.0), Color(0.14, 0.20, 0.28, (1.0 - _transparent_alpha) * 0.62))

		if _brain_vat_progress > 0.25:
			for bi in range(6):
				var by := 132.0 - fmod(_clock * 14.0 + float(bi) * 6.0, 30.0)
				var bx := 224.0 + float((bi * 7) % 16)
				c.draw_rect(Rect2(bx, by, 1.5, 1.5), Color(0.78, 1.0, 0.98, 0.78 * _brain_vat_progress))

	elif current_stage_id == "ward_dual" and _transparent_alpha > 0.02:
		# 双病房隔墙心灵半透明波段
		c.draw_rect(Rect2(228.0, 72.0, 24.0, 134.0), Color(0.42, 0.88, 0.98, 0.35 * _transparent_alpha))

	# 2. 隔墙敲击同心声波与心灵涟漪（穿透白墙）
	for item in _ripples:
		var rp: Dictionary = item
		var age := float(rp["age"])
		if age < 0.0:
			continue
		var progress := clampf(age / float(rp["max_age"]), 0.0, 1.0)
		var r_pos: Vector2 = rp["pos"]
		var radius := 4.0 + progress * 46.0
		var alpha := (1.0 - progress) * 0.88
		c.draw_arc(r_pos, radius, 0.0, TAU, 32, Color(0.52, 0.94, 1.0, alpha), 1.5)
		c.draw_arc(r_pos, radius * 0.68, 0.0, TAU, 24, Color(0.96, 0.98, 1.0, alpha * 0.65), 1.0)

	# 3. 隔两堵墙的星光点点心灵光晕
	if _telepathy_alpha > 0.01:
		var left_p := Vector2(140, 126)
		var right_p := Vector2(340, 126)
		if _actors.has("xiaolin") and is_instance_valid(_actors["xiaolin"]):
			left_p = (_actors["xiaolin"] as PixelActor).position + Vector2(0, -16)
		if _actors.has("xiaoyi") and is_instance_valid(_actors["xiaoyi"]):
			right_p = (_actors["xiaoyi"] as PixelActor).position + Vector2(0, -16)
		var far_53_p := Vector2(438, 126)
		_draw_star_cluster(c, left_p, Color(0.48, 0.90, 1.0, _telepathy_alpha), 18.0, 0.0)
		_draw_star_cluster(c, right_p, Color(0.98, 0.78, 0.92, _telepathy_alpha), 18.0, 2.1)
		_draw_star_cluster(c, far_53_p, Color(0.68, 0.82, 1.0, _telepathy_alpha * 0.75), 12.0, 4.2)
		# 跨越中央厚白墙的柔和星尘丝线
		for si in range(14):
			var st := float(si) / 13.0
			var bridge := left_p.lerp(right_p, st) + Vector2(0.0, -sin(st * PI) * 14.0 + sin(_clock * 3.0 + float(si)) * 1.5)
			var sa := (0.45 + 0.45 * sin(_clock * 4.2 + float(si) * 0.8)) * _telepathy_alpha
			c.draw_rect(Rect2(roundf(bridge.x), roundf(bridge.y), 1.5, 1.5), Color(0.82, 0.96, 1.0, sa))

	# 4. 天花板监控全息投影（纯像素画面：壮汉将小伊按入水箱冒泡，零文字）
	if _ceiling_proj_alpha > 0.01:
		var pa := _ceiling_proj_alpha
		var box := Rect2(176.0, 22.0, 128.0, 54.0)
		# 顶灯投射光锥
		var beam := PackedVector2Array([Vector2(240, 12), Vector2(176, 22), Vector2(304, 22)])
		c.draw_colored_polygon(beam, Color(0.32, 0.78, 0.98, 0.22 * pa))
		c.draw_rect(box, Color(0.04, 0.12, 0.22, 0.90 * pa))
		c.draw_rect(box, Color(0.38, 0.88, 1.0, 0.85 * pa), false, 1.0)
		# 投影幕内像素水箱与人物挣扎动态剪影
		var tank_r := Rect2(218.0, 34.0, 36.0, 34.0)
		c.draw_rect(tank_r, Color(0.14, 0.52, 0.74, 0.78 * pa))
		c.draw_rect(tank_r, Color(0.66, 0.94, 1.0, 0.90 * pa), false, 1.0)
		var struggle := roundf(sin(_clock * 11.0) * 1.5)
		# 水箱内少女黑发与纤细白衣剪影
		c.draw_rect(Rect2(231.0 + struggle, 46.0, 8.0, 12.0), Color(0.90, 0.96, 1.0, 0.92 * pa))
		c.draw_rect(Rect2(230.0 + struggle, 40.0, 9.0, 7.0), Color(0.08, 0.12, 0.18, 0.95 * pa))
		# 水箱右侧深色制服壮汉向下死死按压剪影
		c.draw_rect(Rect2(260.0, 36.0, 14.0, 30.0), Color(0.14, 0.22, 0.34, 0.95 * pa))
		c.draw_line(Vector2(260.0, 42.0), Vector2(236.0 + struggle, 42.0), Color(0.22, 0.34, 0.48, 0.95 * pa), 3.0)
		# 急速上浮气泡与全息扫描线
		for bi in range(5):
			var by := 56.0 - fmod(_clock * 18.0 + float(bi) * 5.0, 20.0)
			c.draw_rect(Rect2(226.0 + float(bi * 4), by, 2.0, 2.0), Color(0.84, 0.98, 1.0, 0.88 * pa))
		for sy in range(24, 75, 4):
			c.draw_line(Vector2(178.0, float(sy)), Vector2(302.0, float(sy)), Color(0.45, 0.90, 1.0, 0.14 * pa), 1.0)

	# 5. E3 水箱注水淹没翻涌特效
	if _water_submerge_timer > 0.0:
		var wa := clampf(_water_submerge_timer, 0.0, 1.0)
		var wave_y := 92.0 + sin(_clock * 8.0) * 2.0
		c.draw_rect(Rect2(121.0, wave_y, 30.0, 126.0 - wave_y), Color(0.16, 0.58, 0.82, 0.68 * wa))
		c.draw_line(Vector2(121.0, wave_y), Vector2(151.0, wave_y), Color(0.82, 0.98, 1.0, 0.92 * wa), 1.5)
		for bi in range(10):
			var bx := 123.0 + float((bi * 7) % 26)
			var by := 122.0 - fmod(_clock * 26.0 + float(bi) * 4.3, 30.0)
			c.draw_rect(Rect2(bx, by, 2.0, 2.0), Color(0.90, 0.99, 1.0, 0.90 * wa))

	# 6. 清洁舱白色泡沫漫涌特效
	if _clean_foam_timer > 0.0:
		var fa := clampf(_clean_foam_timer, 0.0, 1.0)
		var pod_center := Vector2(72.0, 160.0) if current_stage_id == "ward_dual" else Vector2(282.0, 88.0)
		c.draw_rect(Rect2(pod_center.x - 9.0, pod_center.y - 12.0, 18.0, 28.0), Color(0.95, 0.99, 1.0, 0.82 * fa))
		for fi in range(12):
			var fx := pod_center.x - 8.0 + float((fi * 5) % 17)
			var fy := pod_center.y + 12.0 - fmod(_clock * 12.0 + float(fi) * 3.2, 26.0)
			c.draw_circle(Vector2(fx, fy), 3.2, Color(0.98, 1.0, 1.0, 0.88 * fa))

	# 7. 纯像素几何交互脉冲信标（严禁任何文字）
	_draw_interactive_markers(c)


func _draw_star_cluster(c: Node2D, center: Vector2, col: Color, radius: float, seed_off: float) -> void:
	c.draw_circle(center, radius * 0.75, Color(col.r, col.g, col.b, col.a * 0.16))
	for i in range(9):
		var ang := _clock * 0.9 + seed_off + float(i) * (TAU / 9.0)
		var dist := (0.35 + 0.65 * absf(sin(float(i) * 1.7 + _clock * 0.8))) * radius
		var sp := center + Vector2(cos(ang) * dist, sin(ang) * dist * 0.72)
		var twinkle := 0.45 + 0.55 * sin(_clock * 5.0 + float(i) * 1.3)
		c.draw_rect(Rect2(roundf(sp.x), roundf(sp.y), 2.0, 2.0), Color(col.r, col.g, col.b, col.a * twinkle))


func _draw_interactive_markers(c: Node2D) -> void:
	var pulse := 0.5 + 0.5 * sin(_clock * 4.8)
	for item in _markers:
		if not (item is Dictionary):
			continue
		var mk: Dictionary = item
		var m_pos := Vector2(240, 140)
		if mk.has("pos"):
			m_pos = get_anchor(mk["pos"])
		elif mk.has("anchor"):
			m_pos = get_anchor(mk["anchor"])
		elif mk.has("position"):
			m_pos = get_anchor(mk["position"])

		var m_type := String(mk.get("type", mk.get("kind", "hotspot"))).strip_edges().to_lower()
		match m_type:
			"advance":
				# 青白双层菱形脉冲信标
				var float_y := roundf(sin(_clock * 4.2) * 2.0) - 18.0
				var center := m_pos + Vector2(0.0, float_y)
				var r_out := 5.0 + pulse * 1.5
				var pts_out := PackedVector2Array([
					center + Vector2(0, -r_out),
					center + Vector2(r_out, 0),
					center + Vector2(0, r_out),
					center + Vector2(-r_out, 0),
				])
				c.draw_colored_polygon(pts_out, Color(0.36, 0.92, 0.98, 0.42 + 0.35 * pulse))
				var pts_in := PackedVector2Array([
					center + Vector2(0, -3.0),
					center + Vector2(3.0, 0),
					center + Vector2(0, 3.0),
					center + Vector2(-3.0, 0),
				])
				c.draw_colored_polygon(pts_in, Color(0.94, 1.0, 1.0, 0.95))
			"walk_target":
				# 脚下呼吸引导椭圆光圈
				var rx := 7.0 + pulse * 3.0
				var ry := 3.5 + pulse * 1.5
				_draw_pixel_ellipse_ring(c, m_pos, rx, ry, Color(0.36, 0.95, 0.88, 0.85 - pulse * 0.35))
				_draw_pixel_ellipse_ring(c, m_pos, 4.0, 2.0, Color(0.86, 1.0, 0.98, 0.92))
			_:
				# hotspot 琥珀星芒闪烁
				var h_center := m_pos + Vector2(0.0, roundf(sin(_clock * 3.8) * 1.5) - 10.0)
				var arm := 4.0 + pulse * 2.0
				var amber := Color(1.0, 0.84, 0.36, 0.88)
				c.draw_line(h_center + Vector2(-arm, 0), h_center + Vector2(arm, 0), amber, 1.0)
				c.draw_line(h_center + Vector2(0, -arm), h_center + Vector2(0, arm), amber, 1.0)
				c.draw_rect(Rect2(h_center.x - 1.5, h_center.y - 1.5, 3.0, 3.0), Color(1.0, 0.97, 0.82, 0.96))


func _draw_pixel_ellipse_ring(c: Node2D, center: Vector2, rx: float, ry: float, col: Color) -> void:
	var segs := 20
	for i in range(segs):
		var a0 := float(i) * TAU / float(segs)
		var a1 := float(i + 1) * TAU / float(segs)
		var p0 := center + Vector2(cos(a0) * rx, sin(a0) * ry)
		var p1 := center + Vector2(cos(a1) * rx, sin(a1) * ry)
		c.draw_line(p0, p1, col, 1.0)


func _draw_lighting(c: Node2D) -> void:
	var rect_full := Rect2(0.0, 0.0, float(STAGE_WIDTH), float(STAGE_HEIGHT))

	match current_lighting:
		"clinical_bright":
			# 清透冷白顶光洗礼 + 四周深邃地下暗框衬托
			c.draw_rect(Rect2(48.0, 28.0, 384.0, 18.0), Color(0.92, 0.98, 1.0, 0.08))
		"clinical_dim", "dim":
			c.draw_rect(rect_full, Color(0.10, 0.16, 0.26, 0.42))
		"night_dark", "dark":
			# 十点熄灯深暗夜色 + 仪器微弱冷蓝光晕
			c.draw_rect(rect_full, Color(0.03, 0.05, 0.12, 0.74))
			if current_stage_id == "ward_dual":
				c.draw_circle(Vector2(204.0, 74.0), 22.0, Color(0.20, 0.68, 0.98, 0.22 + 0.05 * sin(_clock * 2.6)))
				c.draw_circle(Vector2(276.0, 74.0), 18.0, Color(0.20, 0.68, 0.98, 0.16 + 0.04 * sin(_clock * 2.2)))
			elif current_stage_id == "e3_water_tank":
				c.draw_circle(Vector2(136.0, 118.0), 28.0, Color(0.18, 0.62, 0.88, 0.22))
				c.draw_circle(Vector2(340.0, 136.0), 20.0, Color(0.45, 0.82, 0.98, 0.18))
		"sunlight_warm", "outdoor_day":
			c.draw_rect(Rect2(212.0, 0.0, 268.0, float(STAGE_HEIGHT)), Color(1.0, 0.92, 0.58, 0.12))
			for item in _particles:
				var pt: Dictionary = item
				var px := float(pt["x"])
				if current_stage_id != "exit_sunlight" or px >= 210.0:
					var pa := 0.35 + 0.35 * sin(_clock * 2.5 + float(pt["phase"]))
					var sz := float(pt["size"])
					c.draw_rect(Rect2(roundf(px), roundf(float(pt["y"])), sz, sz), Color(1.0, 0.95, 0.68, pa))
		"neon_memory":
			# Ep07 深海气泡与瀚海城单轨车浅紫红霓虹光影流淌
			c.draw_rect(rect_full, Color(0.12, 0.06, 0.22, 0.36))
			for wi in range(5):
				var wx := fmod(_clock * 32.0 + float(wi) * 88.0, 520.0) - 40.0
				var rail_win := PackedVector2Array([
					Vector2(wx, 82.0),
					Vector2(wx + 34.0, 82.0),
					Vector2(wx + 18.0, 206.0),
					Vector2(wx - 16.0, 206.0),
				])
				c.draw_colored_polygon(rail_win, Color(0.88, 0.36, 0.72, 0.14))
			for item in _particles:
				var pt: Dictionary = item
				var bx := roundf(float(pt["x"]))
				var by := roundf(float(pt["y"]))
				var br := 2.0 + float(int(pt["phase"]) % 3)
				c.draw_arc(Vector2(bx, by), br, 0.0, TAU, 12, Color(0.62, 0.90, 1.0, 0.48), 1.0)
		"sea_horizon":
			# Ep05 碧蓝海平面心灵空间波光
			c.draw_rect(rect_full, Color(0.06, 0.38, 0.68, 0.34))
			for ry in range(96, 206, 14):
				var wave_off := sin(_clock * 2.0 + float(ry) * 0.1) * 8.0
				c.draw_line(Vector2(56.0 + wave_off, float(ry)), Vector2(424.0 + wave_off, float(ry)), Color(0.68, 0.96, 1.0, 0.24), 1.0)
		"alarm_red", "emergency_red":
			var pulse_r := 0.22 + 0.20 * absf(sin(_clock * 6.5))
			c.draw_rect(rect_full, Color(0.76, 0.08, 0.14, pulse_r))

	# 叠加急诊警报频闪（trigger_fx("alarm_flash")）
	if _alarm_timer > 0.0:
		var flash_a := (0.14 + 0.26 * absf(sin(_clock * 8.5))) * clampf(_alarm_timer, 0.0, 1.0)
		c.draw_rect(rect_full, Color(0.86, 0.10, 0.16, flash_a))

	# 叠加阿尔贝区剧痛神经脉冲边缘（trigger_fx("headache_pulse")）
	if _headache_timer > 0.0:
		var ha := clampf(_headache_timer, 0.0, 1.0) * 0.55
		c.draw_rect(Rect2(0, 0, float(STAGE_WIDTH), 10), Color(0.88, 0.14, 0.26, ha))
		c.draw_rect(Rect2(0, float(STAGE_HEIGHT - 10), float(STAGE_WIDTH), 10), Color(0.88, 0.14, 0.26, ha))
		c.draw_rect(Rect2(0, 0, 12, float(STAGE_HEIGHT)), Color(0.24, 0.86, 0.96, ha * 0.7))
		c.draw_rect(Rect2(float(STAGE_WIDTH - 12), 0, 12, float(STAGE_HEIGHT)), Color(0.88, 0.14, 0.26, ha))
