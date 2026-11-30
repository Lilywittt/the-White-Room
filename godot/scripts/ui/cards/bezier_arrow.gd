class_name BezierArrow
extends Node2D

## 《白屋 · 逃离圣心医院》双层发光二次贝塞尔指向箭头
## 包含半透明宽光晕、亮青绿/翠绿实线、匀速流动 V 形脉冲、终点十字准星锁定环与深石板圆角信息签

const CURVE_SEGMENTS := 48
const CHEVRON_COUNT := 6
const GameDBType := preload("res://scripts/core/game_db.gd")
const SfxType := preload("res://scripts/fx/procedural_audio.gd")

var _cached_db: GameDBType
var _cached_sfx: SfxType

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

var _active: bool = false
var _from_global: Vector2 = Vector2.ZERO
var _to_global: Vector2 = Vector2.ZERO
var _locked: bool = false
var _label_text: String = ""
var _flow_time: float = 0.0
var _lock_flash: float = 0.0

func _init() -> void:
	z_index = 200
	visible = false

func _ready() -> void:
	set_process(true)

func _process(delta: float) -> void:
	if not _active:
		return
	_flow_time += delta
	_lock_flash = maxf(0.0, _lock_flash - delta * 3.6)
	queue_redraw()

func show_arrow(from_global: Vector2, to_global: Vector2, locked: bool = false, label_text: String = "") -> void:
	var newly_locked := locked and (not _locked or not _active)
	_from_global = from_global
	_to_global = to_global
	_locked = locked
	_label_text = label_text.replace(String.chr(0xFF1B), "，").replace(String.chr(0x003B), "，").strip_edges()
	_active = true
	visible = true
	if newly_locked:
		_lock_flash = 1.0
		var sfx := _sfx()
		if sfx != null:
			sfx.play_cursor_tick()
	queue_redraw()

func hide_arrow() -> void:
	_active = false
	visible = false
	queue_redraw()

func is_active() -> bool:
	return _active

func is_locked() -> bool:
	return _locked

func _eval_quad(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var omt := 1.0 - t
	return (omt * omt) * p0 + (2.0 * omt * t) * p1 + (t * t) * p2

func _eval_quad_tangent(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var deriv := 2.0 * (1.0 - t) * (p1 - p0) + 2.0 * t * (p2 - p1)
	if deriv.length_squared() < 0.0001:
		return Vector2.UP
	return deriv.normalized()

func _compute_control_point(p0: Vector2, p2: Vector2) -> Vector2:
	var mid := (p0 + p2) * 0.5
	var chord := p2 - p0
	var dist := chord.length()
	var lift := clampf(dist * 0.34, 46.0, 172.0)
	var side_bend := clampf(chord.x * 0.14, -64.0, 64.0)
	return mid + Vector2(-side_bend * 0.35, -lift)

func _draw() -> void:
	if not _active:
		return

	var p0 := to_local(_from_global)
	var p2 := to_local(_to_global)
	var p1 := _compute_control_point(p0, p2)

	var core_col := Color("#10b981") if _locked else Color("#22b8cf")
	var bright_col := Color("#6ee7b7") if _locked else Color("#7ef4ff")
	var glow_outer := Color("#059669", 0.28) if _locked else Color("#138784", 0.24)
	var glow_mid := Color("#10b981", 0.46) if _locked else Color("#22b8cf", 0.40)

	var curve_pts := PackedVector2Array()
	var shadow_pts := PackedVector2Array()
	for i in range(CURVE_SEGMENTS + 1):
		var t := float(i) / float(CURVE_SEGMENTS)
		var pt := _eval_quad(p0, p1, p2, t)
		curve_pts.append(pt)
		shadow_pts.append(pt + Vector2(0.0, 5.0))

	# 1. 桌面高度投影 + 双层发光贝塞尔曲线
	draw_polyline(shadow_pts, Color(0.04, 0.08, 0.12, 0.18), 7.5, true)
	draw_polyline(curve_pts, glow_outer, 13.0, true)
	draw_polyline(curve_pts, glow_mid, 6.2, true)
	draw_polyline(curve_pts, core_col, 2.8, true)

	# 2. 沿曲线等弧长采样的匀速流动 V 形脉冲箭头
	var arc_cum := PackedFloat32Array()
	arc_cum.resize(curve_pts.size())
	arc_cum[0] = 0.0
	for i in range(1, curve_pts.size()):
		arc_cum[i] = arc_cum[i - 1] + curve_pts[i].distance_to(curve_pts[i - 1])
	var total_len := maxf(1.0, arc_cum[arc_cum.size() - 1])

	var speed := 1.05 if _locked else 0.72
	for c_idx in range(CHEVRON_COUNT):
		var u_dist := fmod(float(c_idx) / float(CHEVRON_COUNT) + _flow_time * speed * 0.45, 1.0)
		if u_dist < 0.07 or u_dist > 0.93:
			continue
		var target_s := u_dist * total_len
		var seg := 0
		while seg < arc_cum.size() - 2 and arc_cum[seg + 1] < target_s:
			seg += 1
		var seg_len := maxf(0.001, arc_cum[seg + 1] - arc_cum[seg])
		var local_f := clampf((target_s - arc_cum[seg]) / seg_len, 0.0, 1.0)
		var t_sample := (float(seg) + local_f) / float(CURVE_SEGMENTS)

		var pos := _eval_quad(p0, p1, p2, t_sample)
		var tang := _eval_quad_tangent(p0, p1, p2, t_sample)
		var norm := Vector2(-tang.y, tang.x)

		var edge_fade := sin(clampf((u_dist - 0.07) / 0.86, 0.0, 1.0) * PI)
		var chev_col := Color(bright_col.r, bright_col.g, bright_col.b, 0.88 * edge_fade)
		var tip := pos + tang * 4.5
		var wing_l := pos - tang * 6.5 + norm * 6.5
		var wing_r := pos - tang * 6.5 - norm * 6.5
		draw_polyline(PackedVector2Array([wing_l, tip, wing_r]), chev_col, 2.3, true)

	# 3. 起点锚环与终点实心箭头锋尖
	draw_circle(p0, 9.0, glow_outer)
	draw_arc(p0, 7.5, 0.0, TAU, 24, core_col, 1.6, true)
	draw_circle(p0, 3.8, bright_col)

	var end_tang := _eval_quad_tangent(p0, p1, p2, 0.98)
	var end_norm := Vector2(-end_tang.y, end_tang.x)
	var spear_tip := p2 - end_tang * 4.0
	var spear_l := p2 - end_tang * 16.0 + end_norm * 6.5
	var spear_r := p2 - end_tang * 16.0 - end_norm * 6.5
	draw_colored_polygon(PackedVector2Array([spear_tip, spear_l, spear_r]), bright_col)

	# 4. 终点十字准星锁定环与瞬时磁吸光环
	if _lock_flash > 0.01:
		var flash_r := lerpf(18.0, 42.0, 1.0 - _lock_flash)
		draw_arc(p2, flash_r, 0.0, TAU, 40, Color(bright_col.r, bright_col.g, bright_col.b, _lock_flash * 0.72), 2.2, true)
	_draw_reticle(p2, core_col, bright_col, glow_outer)

	# 5. 深石板圆角信息签
	if _label_text != "":
		_draw_info_tag(p2, core_col)

func _draw_reticle(p2: Vector2, core_col: Color, bright_col: Color, glow_col: Color) -> void:
	var pulse := 0.5 + 0.5 * sin(_flow_time * 6.0)
	if _locked:
		var r_outer := 21.0 + pulse * 2.5
		var r_inner := 13.5
		draw_circle(p2, r_outer + 4.0, glow_col)
		draw_arc(p2, r_outer, 0.0, TAU, 40, core_col, 2.0, true)
		draw_arc(p2, r_inner, 0.0, TAU, 32, bright_col, 1.5, true)
		draw_circle(p2, 3.6, bright_col)

		# 四向锁定夹角准星
		var dirs := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
		for d in dirs:
			draw_line(p2 + d * (r_inner - 4.0), p2 + d * (r_outer + 4.5), bright_col, 2.1, true)
	else:
		var r_aim := 16.5
		var spin := _flow_time * 1.8
		draw_circle(p2, r_aim + 3.0, glow_col)
		for seg in range(4):
			var a0 := spin + float(seg) * (PI * 0.5) + 0.22
			var a1 := a0 + (PI * 0.5) - 0.44
			draw_arc(p2, r_aim, a0, a1, 12, core_col, 1.8, true)
		draw_line(p2 + Vector2(-9.0, 0.0), p2 + Vector2(-4.0, 0.0), bright_col, 1.6)
		draw_line(p2 + Vector2(4.0, 0.0), p2 + Vector2(9.0, 0.0), bright_col, 1.6)
		draw_line(p2 + Vector2(0.0, -9.0), p2 + Vector2(0.0, -4.0), bright_col, 1.6)
		draw_line(p2 + Vector2(0.0, 4.0), p2 + Vector2(0.0, 9.0), bright_col, 1.6)
		draw_circle(p2, 2.8, bright_col)

func _draw_info_tag(p2: Vector2, border_col: Color) -> void:
	var fnt_bold: Font = _db().font_bold
	var fnt_reg: Font = _db().font_sans
	if fnt_bold == null:
		return

	var lines := _label_text.split("\n", false)
	if lines.is_empty():
		return

	var max_w := 92.0
	for i in range(lines.size()):
		var f: Font = fnt_bold if i == 0 else (fnt_reg if fnt_reg != null else fnt_bold)
		var fsz := 13 if i == 0 else 11
		var lw := f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		max_w = maxf(max_w, lw)

	var pad_x := 12.0
	var pad_y := 8.0
	var line_h := 17.0
	var box_w := max_w + pad_x * 2.0
	var box_h := pad_y * 2.0 + float(lines.size()) * line_h

	var offset := Vector2(28.0, -box_h * 0.5)
	var vp_rect := get_viewport_rect()
	var g_cand := to_global(p2 + offset)
	if vp_rect.size.x > 100.0 and g_cand.x + box_w > vp_rect.size.x - 16.0:
		offset.x = -28.0 - box_w
	if vp_rect.size.y > 100.0 and g_cand.y < 12.0:
		offset.y = 12.0 - to_global(p2).y

	var box_rect := Rect2(p2 + offset, Vector2(box_w, box_h))
	_draw_tag_box(Rect2(box_rect.position + Vector2(2.0, 4.0), box_rect.size), 7.0, Color(0, 0, 0, 0.28))
	_draw_tag_box(box_rect, 7.0, Color("#0d171e", 0.95))
	_draw_tag_stroke(box_rect, 7.0, border_col, 1.5)

	for i in range(lines.size()):
		var f2: Font = fnt_bold if i == 0 else (fnt_reg if fnt_reg != null else fnt_bold)
		var fsz2 := 13 if i == 0 else 11
		var col2 := Color("#f8fafc") if i == 0 else Color("#a7f3d0" if _locked else "#bae6fd")
		var ty := box_rect.position.y + pad_y + 13.0 + float(i) * line_h
		draw_string(f2, Vector2(box_rect.position.x + pad_x, ty), lines[i], HORIZONTAL_ALIGNMENT_LEFT, max_w + 4.0, fsz2, col2)

func _draw_tag_box(rect: Rect2, radius: float, col: Color) -> void:
	var pts := _make_rrect_pts(rect, radius)
	if pts.size() >= 3:
		draw_colored_polygon(pts, col)

func _draw_tag_stroke(rect: Rect2, radius: float, col: Color, width: float) -> void:
	var pts := _make_rrect_pts(rect, radius)
	if pts.size() >= 3:
		pts.append(pts[0])
		draw_polyline(pts, col, width, true)

func _make_rrect_pts(rect: Rect2, radius: float) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var segs := 4
	var centers := [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r)
	]
	var starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for c_i in range(4):
		var cp: Vector2 = centers[c_i]
		var a0: float = starts[c_i]
		for s in range(segs + 1):
			var a := a0 + (PI * 0.5) * (float(s) / float(segs))
			pts.append(cp + Vector2(cos(a), sin(a)) * r)
	return pts
