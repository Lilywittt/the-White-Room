class_name PixelActor
extends Node2D

signal walk_finished(actor_id: String)

var actor_id: String = ""
var facing: String = "down"
var pose: String = "idle"

var _cell_w: int = 24
var _cell_h: int = 32
var _cols: int = 4
var _rows: int = 6

var _visual_pivot: Node2D = null
var _sprite: Sprite2D = null
var _emote_node: Node2D = null

var _walking_auto: bool = false
var _walking_manual: bool = false
var _walk_target: Vector2 = Vector2.ZERO
var _walk_speed: float = 72.0
var _manual_speed: float = 76.0
var _manual_idle_grace: float = 0.0

var _anim_clock: float = 0.0
var _micro_tween: Tween = null

var _emote_type: String = ""
var _emote_timer: float = 0.0
var _emote_duration: float = 1.4
var _emote_phase: float = 0.0


class EmoteCanvas extends Node2D:
	var host: PixelActor = null

	func _draw() -> void:
		if host == null:
			return
		host._draw_emote_canvas(self)


func _ready() -> void:
	_ensure_nodes()
	_refresh_region()


func _ensure_nodes() -> void:
	if _visual_pivot != null:
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_visual_pivot = Node2D.new()
	_visual_pivot.name = "VisualPivot"
	add_child(_visual_pivot)

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_visual_pivot.add_child(_sprite)

	var em := EmoteCanvas.new()
	em.name = "EmoteCanvas"
	em.host = self
	em.z_index = 6
	_visual_pivot.add_child(em)
	_emote_node = em


func setup(p_actor_id: String) -> void:
	_ensure_nodes()
	actor_id = p_actor_id.strip_edges()
	if actor_id == "":
		actor_id = "xiaolin"

	if actor_id == "child":
		_cell_w = 20
		_cell_h = 28
		_cols = 4
		_rows = 6
	elif actor_id == "rabbit":
		_cell_w = 16
		_cell_h = 16
		_cols = 4
		_rows = 4
	else:
		_cell_w = 24
		_cell_h = 32
		_cols = 4
		_rows = 6

	var tex_path := "res://assets/pixel/characters/%s.png" % actor_id
	var loaded_tex: Texture2D = null
	if ResourceLoader.exists(tex_path):
		loaded_tex = load(tex_path) as Texture2D
	if loaded_tex == null:
		loaded_tex = _build_fallback_texture()

	_sprite.texture = loaded_tex
	_sprite.position = Vector2(-float(_cell_w) * 0.5, -float(_cell_h) + 2.0)
	_emote_node.position = Vector2(0.0, -float(_cell_h) - 8.0)
	_anim_clock = float( actor_id.hash() & 255 ) * 0.013
	_refresh_region()


func _build_fallback_texture() -> ImageTexture:
	var img := Image.create(_cell_w * _cols, _cell_h * _rows, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for r in range(_rows):
		for c in range(_cols):
			var ox := c * _cell_w
			var oy := r * _cell_h
			img.fill_rect(Rect2i(ox + 6, oy + 6, _cell_w - 12, _cell_h - 8), Color(0.92, 0.95, 0.98, 1.0))
	return ImageTexture.create_from_image(img)


func set_pose(p_pose: String, p_facing: String = "") -> void:
	_ensure_nodes()
	if p_facing != "":
		facing = _normalize_facing(p_facing)
	if p_pose != "":
		pose = p_pose.strip_edges()
	else:
		pose = "idle"
	if pose != "walk":
		_walking_auto = false
		_walking_manual = false
	_refresh_region()


func snap_to(target_pos: Vector2, p_facing: String = "") -> void:
	_ensure_nodes()
	_walking_auto = false
	_walking_manual = false
	position = target_pos.round()
	if p_facing != "":
		facing = _normalize_facing(p_facing)
	if pose == "walk":
		pose = "idle"
	_refresh_region()


func walk_to(target_pos: Vector2, speed: float = 72.0) -> void:
	_ensure_nodes()
	_walk_target = target_pos.round()
	_walk_speed = maxf(12.0, speed)
	var diff := _walk_target - position
	if diff.length() <= 0.75:
		position = _walk_target
		_walking_auto = false
		if pose == "walk":
			pose = "idle"
		_refresh_region()
		call_deferred("_emit_walk_done")
		return

	facing = _facing_from_vec(diff)
	pose = "walk"
	_walking_auto = true
	_walking_manual = false
	_refresh_region()


func _emit_walk_done() -> void:
	walk_finished.emit(actor_id)


func is_walking() -> bool:
	return _walking_auto or _walking_manual


func play_micro_act(act_name: String) -> void:
	_ensure_nodes()
	if _micro_tween != null and _micro_tween.is_valid():
		_micro_tween.kill()
	_visual_pivot.position = Vector2.ZERO
	_visual_pivot.scale = Vector2.ONE

	_micro_tween = create_tween()
	var dir_vec := _vec_from_facing(facing)

	match act_name:
		"hesitate":
			_micro_tween.tween_property(_visual_pivot, "position", dir_vec * 2.0, 0.14)
			_micro_tween.tween_interval(0.12)
			_micro_tween.tween_property(_visual_pivot, "position", -dir_vec * 1.0, 0.14)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.14)
		"step_back":
			var back_vec := -dir_vec * 5.0
			_micro_tween.tween_property(_visual_pivot, "position", back_vec, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_micro_tween.tween_interval(0.18)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_SINE)
		"shiver", "shake", "tremble":
			for i in range(6):
				var sx := -1.5 if (i % 2 == 0) else 1.5
				_micro_tween.tween_property(_visual_pivot, "position", Vector2(sx, 0.0), 0.045)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.05)
		"turn_away":
			var next_face := "up"
			if facing == "left":
				next_face = "right"
			elif facing == "right":
				next_face = "left"
			elif facing == "up":
				next_face = "left"
			facing = next_face
			_refresh_region()
			_micro_tween.tween_property(_visual_pivot, "position", Vector2(0.0, 1.0), 0.10)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.16)
		"nod":
			_micro_tween.tween_property(_visual_pivot, "position", Vector2(0.0, 2.0), 0.09)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.09)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2(0.0, 2.0), 0.09)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.10)
		"jump_startle", "jump":
			_micro_tween.tween_property(_visual_pivot, "position", Vector2(0.0, -6.0), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.13).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_:
			_micro_tween.tween_property(_visual_pivot, "position", Vector2(0.0, -2.0), 0.10)
			_micro_tween.tween_property(_visual_pivot, "position", Vector2.ZERO, 0.12)


func show_emote(emote_type: String, duration: float = 1.4) -> void:
	_ensure_nodes()
	_emote_type = emote_type.strip_edges()
	_emote_duration = maxf(0.2, duration)
	_emote_timer = _emote_duration
	_emote_phase = 0.0
	_emote_node.scale = Vector2(0.5, 0.5)
	var tw := create_tween()
	tw.tween_property(_emote_node, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_emote_node.queue_redraw()


func step_manual(dir: Vector2, delta: float, walkable_rects: Array) -> void:
	_ensure_nodes()
	if _walking_auto:
		return

	if dir.length_squared() <= 0.001:
		if _walking_manual:
			_manual_idle_grace -= delta
			if _manual_idle_grace <= 0.0:
				_walking_manual = false
				if pose == "walk":
					pose = "idle"
				_refresh_region()
		return

	var move_dir := dir.normalized()
	facing = _facing_from_vec(move_dir)
	pose = "walk"
	_walking_manual = true
	_manual_idle_grace = 0.08

	var step_vec := move_dir * _manual_speed * delta
	var candidate := position + step_vec

	if walkable_rects.is_empty():
		position = candidate
	else:
		if _point_in_rects(candidate, walkable_rects):
			position = candidate
		else:
			var slide_x := Vector2(position.x + step_vec.x, position.y)
			var slide_y := Vector2(position.x, position.y + step_vec.y)
			if _point_in_rects(slide_x, walkable_rects):
				position = slide_x
			elif _point_in_rects(slide_y, walkable_rects):
				position = slide_y
			else:
				position = _clamp_to_nearest_rect(candidate, walkable_rects)

	_refresh_region()


func _point_in_rects(pt: Vector2, rects: Array) -> bool:
	for item in rects:
		if item is Rect2:
			var r: Rect2 = item
			if r.has_point(pt):
				return true
	return false


func _clamp_to_nearest_rect(pt: Vector2, rects: Array) -> Vector2:
	var best_pt := position
	var best_dist := INF
	for item in rects:
		if item is Rect2:
			var r: Rect2 = item
			var cx := clampf(pt.x, r.position.x, r.position.x + r.size.x - 0.01)
			var cy := clampf(pt.y, r.position.y, r.position.y + r.size.y - 0.01)
			var clamped := Vector2(cx, cy)
			var d := pt.distance_squared_to(clamped)
			if d < best_dist:
				best_dist = d
				best_pt = clamped
	return best_pt


func _process(delta: float) -> void:
	_anim_clock += delta

	if _walking_auto:
		var step := _walk_speed * delta
		var dist := position.distance_to(_walk_target)
		if dist <= step:
			position = _walk_target
			_walking_auto = false
			if pose == "walk":
				pose = "idle"
			_refresh_region()
			walk_finished.emit(actor_id)
		else:
			var dir_move := (_walk_target - position).normalized()
			facing = _facing_from_vec(dir_move)
			position += dir_move * step
			_refresh_region()
	else:
		_refresh_region()

	if _emote_timer > 0.0:
		_emote_timer -= delta
		_emote_phase += delta
		if _emote_timer <= 0.0:
			_emote_type = ""
		if _emote_node != null:
			_emote_node.queue_redraw()


func _refresh_region() -> void:
	if _sprite == null or _sprite.texture == null:
		return

	var row := 0
	var col := 0
	var flip := false

	var dir_row := _row_for_facing(facing)
	if actor_id == "rabbit":
		row = mini(dir_row, 2)
		if pose in ["stand_up", "special_1", "alert"]:
			row = 3
			col = 2 + (int(_anim_clock * 3.0) % 2)
		elif _walking_auto or _walking_manual or pose in ["walk", "jump", "hop"]:
			col = int(_anim_clock * 9.0) % 4
		else:
			col = 0 if (int(_anim_clock * 2.0) % 2 == 0) else 2
	elif actor_id == "child":
		if pose in ["sit_curl", "cry", "sad", "curl"]:
			row = 4
			col = int(_anim_clock * 3.5) % 2
		elif pose in ["happy", "cheer", "special_1"]:
			row = 4
			col = 2 + (int(_anim_clock * 4.0) % 2)
		elif _walking_auto or _walking_manual or pose == "walk":
			row = dir_row
			col = int(_anim_clock * 9.0) % 4
		else:
			row = dir_row
			col = 0 if (int(_anim_clock * 1.8) % 2 == 0) else 2
	else:
		match pose:
			"walk":
				row = dir_row
				col = int(_anim_clock * 8.5) % 4
			"idle", "stand", "normal":
				row = dir_row
				if _walking_auto or _walking_manual:
					col = int(_anim_clock * 8.5) % 4
				else:
					col = 0 if (int(_anim_clock * 1.6) % 2 == 0) else 2
			"lie_bed", "sleep", "lie", "lying", "bed", "lie_floor":
				row = 4
				col = 0
				flip = (facing == "left")
			"sit_curl", "curl", "sit", "crouch", "sit_floor":
				row = 4
				col = 1
			"lean_wall", "wall", "lean", "listen_wall", "touch_wall":
				row = 4
				col = 2
				flip = (facing == "left")
			"knock_wall", "knock", "tap_wall", "bang_wall":
				row = 4
				col = 3 if (int(_anim_clock * 5.0) % 2 == 0) else 2
				flip = (facing == "left")
			"clutch_head", "pain", "headache", "cover_head":
				row = 5
				col = 0
			"collapsed", "fall", "faint", "prone", "knocked_down":
				row = 5
				col = 1
				flip = (facing == "left")
			"clap":
				row = 5
				col = 2 if (int(_anim_clock * 5.5) % 2 == 0) else 3
			"special_1", "tray", "carry", "whip", "press", "pray", "hands_back", "crouch_wall":
				row = 5
				col = 2
				flip = (facing == "left")
			"special_2", "palm_door", "open_door", "shock_no_helmet", "hands_hips", "akimbo", "drag", "recoil":
				row = 5
				col = 3
				flip = (facing == "left")
			_:
				row = dir_row
				col = 0 if (int(_anim_clock * 1.6) % 2 == 0) else 2

	_sprite.flip_h = flip
	_sprite.region_rect = Rect2(float(col * _cell_w), float(row * _cell_h), float(_cell_w), float(_cell_h))


func _draw_emote_canvas(canvas: Node2D) -> void:
	if _emote_type == "" or _emote_timer <= 0.0:
		return

	var alpha := clampf(_emote_timer / 0.22, 0.0, 1.0)
	var bob := roundf(sin(_emote_phase * 7.0) * 1.2)
	var center := Vector2(0.0, bob)

	# 纯像素圆角小气泡底板（严禁任何文字字符！）
	var bg_outer := Color(0.95, 0.98, 1.0, 0.94 * alpha)
	var bg_inner := Color(0.08, 0.13, 0.20, 0.92 * alpha)
	canvas.draw_rect(Rect2(center.x - 6.0, center.y - 6.0, 12.0, 11.0), bg_outer)
	canvas.draw_rect(Rect2(center.x - 7.0, center.y - 5.0, 14.0, 9.0), bg_outer)
	canvas.draw_rect(Rect2(center.x - 5.0, center.y - 5.0, 10.0, 9.0), bg_inner)
	canvas.draw_rect(Rect2(center.x - 6.0, center.y - 4.0, 12.0, 7.0), bg_inner)
	# 底部小尖角
	canvas.draw_rect(Rect2(center.x - 1.0, center.y + 5.0, 2.0, 2.0), bg_outer)

	match _emote_type:
		"exclaim", "star":
			# 亮金放射星束与光珠
			var c_gold := Color(1.0, 0.88, 0.36, alpha)
			var c_hi := Color(1.0, 0.98, 0.78, alpha)
			canvas.draw_rect(Rect2(center.x - 1.0, center.y - 4.0, 2.0, 5.0), c_gold)
			canvas.draw_rect(Rect2(center.x - 3.0, center.y - 2.0, 6.0, 1.0), c_hi)
			canvas.draw_rect(Rect2(center.x - 1.0, center.y + 2.0, 2.0, 2.0), c_gold)
		"question":
			# 冰蓝柔和盘旋弧圈与光珠（纯像素几何环，非字体）
			var c_ice := Color(0.42, 0.88, 1.0, alpha)
			canvas.draw_rect(Rect2(center.x - 2.0, center.y - 4.0, 4.0, 1.0), c_ice)
			canvas.draw_rect(Rect2(center.x + 1.0, center.y - 3.0, 2.0, 2.0), c_ice)
			canvas.draw_rect(Rect2(center.x - 1.0, center.y - 1.0, 2.0, 2.0), c_ice)
			canvas.draw_rect(Rect2(center.x - 1.0, center.y + 2.0, 2.0, 1.5), Color(0.78, 0.96, 1.0, alpha))
		"dots":
			# 三颗呼吸光球依次跃动
			for i in range(3):
				var dy := -1.0 if (int(_emote_phase * 5.0) % 3 == i) else 0.0
				var px := center.x - 4.0 + float(i) * 3.5
				canvas.draw_rect(Rect2(px, center.y - 1.0 + dy, 2.0, 2.0), Color(0.76, 0.92, 1.0, alpha))
		"heart_wave", "heart":
			# 暖粉像素小心形与扩散波纹
			var c_pink := Color(0.98, 0.44, 0.58, alpha)
			canvas.draw_rect(Rect2(center.x - 3.0, center.y - 3.0, 2.0, 2.0), c_pink)
			canvas.draw_rect(Rect2(center.x + 1.0, center.y - 3.0, 2.0, 2.0), c_pink)
			canvas.draw_rect(Rect2(center.x - 4.0, center.y - 2.0, 8.0, 2.0), c_pink)
			canvas.draw_rect(Rect2(center.x - 3.0, center.y, 6.0, 1.0), c_pink)
			canvas.draw_rect(Rect2(center.x - 2.0, center.y + 1.0, 4.0, 1.0), c_pink)
			canvas.draw_rect(Rect2(center.x - 1.0, center.y + 2.0, 2.0, 1.0), c_pink)
			var wave_r := 4.5 + fmod(_emote_phase * 6.0, 3.0)
			canvas.draw_arc(center, wave_r, 0.0, TAU, 16, Color(0.62, 0.90, 1.0, 0.55 * alpha), 1.0)
		"pain_spark":
			# 绯红与冰青神经剧痛锯齿电火花
			var c_red := Color(0.96, 0.26, 0.34, alpha)
			var c_cyan := Color(0.45, 0.94, 1.0, alpha)
			canvas.draw_line(center + Vector2(-4.0, -3.0), center + Vector2(4.0, 3.0), c_red, 1.0)
			canvas.draw_line(center + Vector2(4.0, -3.0), center + Vector2(-4.0, 3.0), c_cyan, 1.0)
			canvas.draw_line(center + Vector2(0.0, -4.0), center + Vector2(0.0, 4.0), c_red, 1.0)
		"music_note", "music":
			# 翠青双连八分音符图形
			var c_mint := Color(0.42, 0.96, 0.84, alpha)
			canvas.draw_rect(Rect2(center.x - 4.0, center.y + 1.0, 2.0, 2.0), c_mint)
			canvas.draw_rect(Rect2(center.x + 1.0, center.y, 2.0, 2.0), c_mint)
			canvas.draw_rect(Rect2(center.x - 3.0, center.y - 3.0, 1.0, 4.0), c_mint)
			canvas.draw_rect(Rect2(center.x + 2.0, center.y - 4.0, 1.0, 4.0), c_mint)
			canvas.draw_line(center + Vector2(-3.0, -3.0), center + Vector2(3.0, -4.0), c_mint, 1.0)
		_:
			canvas.draw_rect(Rect2(center.x - 2.0, center.y - 2.0, 4.0, 4.0), Color(0.75, 0.94, 1.0, alpha))


func _normalize_facing(f: String) -> String:
	var s := f.strip_edges().to_lower()
	if s in ["left", "right", "up", "down"]:
		return s
	return "down"


func _row_for_facing(f: String) -> int:
	match f:
		"down":
			return 0
		"left":
			return 1
		"right":
			return 2
		"up":
			return 3
	return 0


func _facing_from_vec(v: Vector2) -> String:
	if absf(v.x) >= absf(v.y):
		return "right" if v.x >= 0.0 else "left"
	return "down" if v.y >= 0.0 else "up"


func _vec_from_facing(f: String) -> Vector2:
	match f:
		"left":
			return Vector2(-1.0, 0.0)
		"right":
			return Vector2(1.0, 0.0)
		"up":
			return Vector2(0.0, -1.0)
	return Vector2(0.0, 1.0)
