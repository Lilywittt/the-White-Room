extends RefCounted

## 《白屋 · 逃离圣心医院》v2.4.7 纯几何矢量特效绘制辅助器
## 严格遵守图文职责彻底分离准则：所有遮罩、光束、牌背、电子锁与气密门内部零说明文字

const GameDBType := preload("res://scripts/core/game_db.gd")


static func build_star_poly(center: Vector2, rays: int, r_primary: float, r_secondary: float, r_inner: float, rot_rad: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var total_verts := rays * 2
	for i in range(total_verts):
		var ang := rot_rad + float(i) * (TAU / float(total_verts))
		var rad := r_inner
		if i % 2 == 0:
			var ray_idx := i >> 1
			rad = r_primary if (ray_idx % 2 == 0) else r_secondary
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	return pts


## 动画 01B：未解锁局部子格临床白瓷磨砂浅雾盖板（零文字、零黑块斜纹、与左监控台白瓷底板融为一体）
static func draw_frosted_slate_mask(canvas: CanvasItem, rect: Rect2, radius: int = 12, alpha_mult: float = 1.0) -> void:
	draw_porcelain_frosted_cover(canvas, rect, radius, alpha_mult)


static func draw_porcelain_frosted_cover(canvas: CanvasItem, rect: Rect2, radius: int = 12, alpha_mult: float = 1.0) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0 or alpha_mult <= 0.004:
		return
	var bg := Color("#E8EEF5", 0.94 * alpha_mult)
	var bd := Color("#CBD5E1", 0.45 * alpha_mult)
	var eff_rad := mini(radius, int(minf(rect.size.x, rect.size.y) * 0.5))
	GameDBType.draw_pill(canvas, rect, bg, bd, 1, eff_rad)
	if rect.size.x > float(eff_rad * 2 + 4) and rect.size.y >= 10.0:
		var hl_x0 := rect.position.x + float(maxi(4, eff_rad))
		var hl_x1 := rect.end.x - float(maxi(4, eff_rad))
		if hl_x1 > hl_x0:
			canvas.draw_line(
				Vector2(hl_x0, rect.position.y + 1.4),
				Vector2(hl_x1, rect.position.y + 1.4),
				Color(1.0, 1.0, 1.0, 0.68 * alpha_mult),
				1.0,
				true
			)


## 动画 01B 与序章第 2 步：青色激光扫描光束与后拖尾消融光幕
static func draw_cyan_scan_beam(canvas: CanvasItem, rect: Rect2, scan_y: float, going_up: bool = false, alpha_mult: float = 1.0) -> void:
	if rect.size.x < 4.0 or alpha_mult <= 0.005:
		return
	if not going_up:
		var trail_h := minf(32.0, maxf(0.0, scan_y - rect.position.y))
		if trail_h > 1.0:
			var bands := 8
			var band_h := trail_h / float(bands)
			for bi in range(bands):
				var frac := float(bi + 1) / float(bands)
				var by := scan_y - trail_h + float(bi) * band_h
				var ba := 0.28 * frac * frac * alpha_mult
				canvas.draw_rect(Rect2(rect.position.x, by, rect.size.x, band_h + 0.5), Color("#06B6D4", ba), true)
		canvas.draw_rect(
			Rect2(rect.position.x - 4.0, scan_y - 4.0, rect.size.x + 8.0, 8.0),
			Color("#22D3EE", 0.64 * alpha_mult),
			true
		)
		canvas.draw_line(
			Vector2(rect.position.x - 6.0, scan_y),
			Vector2(rect.end.x + 6.0, scan_y),
			Color("#E0F2FE", 0.96 * alpha_mult),
			2.4,
			true
		)
	else:
		var trail_h_up := minf(26.0, maxf(0.0, rect.end.y - scan_y))
		if trail_h_up > 1.5:
			var gy := scan_y + 2.0
			while gy <= minf(rect.end.y - 1.0, scan_y + trail_h_up):
				var u_g := 1.0 - clampf((gy - scan_y) / 26.0, 0.0, 1.0)
				canvas.draw_line(
					Vector2(rect.position.x, gy),
					Vector2(rect.end.x, gy),
					Color("#14B8A6", 0.24 * u_g * alpha_mult),
					1.4,
					false
				)
				gy += 4.0
		canvas.draw_rect(
			Rect2(rect.position.x - 3.0, scan_y - 5.0, rect.size.x + 6.0, 10.0),
			Color("#2DD4BF", 0.48 * alpha_mult),
			true
		)
		canvas.draw_line(
			Vector2(rect.position.x - 5.0, scan_y),
			Vector2(rect.end.x + 5.0, scan_y),
			Color("#A7F3D0", 0.96 * alpha_mult),
			4.5,
			true
		)


## 标准飞行实体牌正面绘制（仅保留原生牌头费用、纯净牌名、插画窗、标志与底角标，零说明文字）
static func draw_standard_card_front(canvas: CanvasItem, db: GameDBType, st: Dictionary, cw: float = 188.0, ch: float = 268.0, alpha: float = 1.0) -> void:
	if alpha <= 0.005:
		return
	var c_col: Color = st.get("color", Color("#3B82B6"))
	var c_col_a := Color(c_col.r, c_col.g, c_col.b, alpha)
	var crect := Rect2(-cw * 0.5, -ch * 0.5, cw, ch)
	var k := cw / 188.0

	GameDBType.draw_pill(
		canvas,
		Rect2(crect.position + Vector2(4.0 * k, 8.0 * k), crect.size),
		Color(0.02, 0.05, 0.10, 0.26 * alpha),
		Color(0, 0, 0, 0),
		0,
		maxi(4, int(round(11.0 * k)))
	)
	GameDBType.draw_panel_pod(
		canvas,
		crect,
		Color(0.973, 0.980, 0.988, alpha),
		c_col_a,
		maxi(4, int(round(10.0 * k))),
		int(round(14.0 * k)),
		0.34 * alpha,
		2
	)

	var hdr_h := 32.0 * k
	var hdr_r := Rect2(crect.position + Vector2(4.5 * k, 4.5 * k), Vector2(cw - 9.0 * k, hdr_h))
	GameDBType.draw_pill(canvas, hdr_r, c_col_a, Color(1.0, 1.0, 1.0, 0.25 * alpha), 1, maxi(3, int(round(7.0 * k))))

	var c_cost := int(st.get("cost", 0))
	var cost_c := hdr_r.position + Vector2(16.0 * k, hdr_h * 0.5)
	var cost_r := 11.5 * k
	canvas.draw_circle(cost_c, cost_r, Color(0.06, 0.10, 0.16, 0.88 * alpha))
	canvas.draw_arc(cost_c, cost_r, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.75 * alpha), 1.3, true)
	if db != null and db.font_num != null:
		var fsz_cost := maxi(10, int(round(13.0 * k)))
		canvas.draw_string(
			db.font_num,
			Vector2(cost_c.x - 12.0 * k, cost_c.y + 4.8 * k),
			str(c_cost),
			HORIZONTAL_ALIGNMENT_CENTER,
			24.0 * k,
			fsz_cost,
			Color(1.0, 1.0, 1.0, alpha)
		)

	var c_name := String(st.get("name", ""))
	if not c_name.is_empty() and db != null and db.font_bold != null:
		var fsz_name := maxi(10, int(round(14.0 * k)))
		canvas.draw_string(
			db.font_bold,
			Vector2(hdr_r.position.x + 32.0 * k, hdr_r.position.y + hdr_h * 0.68),
			c_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			maxf(20.0, hdr_r.size.x - 38.0 * k),
			fsz_name,
			Color(1.0, 1.0, 1.0, alpha)
		)

	var art_r := Rect2(crect.position + Vector2(7.0 * k, 41.0 * k), Vector2(cw - 14.0 * k, 102.0 * k))
	canvas.draw_rect(art_r, Color(0.886, 0.910, 0.941, alpha), true)
	var art_tex: Texture2D = st.get("art", null) as Texture2D
	if art_tex != null:
		canvas.draw_texture_rect(art_tex, art_r, false, Color(1.0, 1.0, 1.0, alpha))
	canvas.draw_rect(art_r, Color(0.796, 0.835, 0.882, alpha), false, 1.0)

	var tag_ic: Texture2D = st.get("tag_icon", null) as Texture2D
	if tag_ic != null:
		var tic_c := Vector2(art_r.end.x - 14.0 * k, art_r.position.y + 14.0 * k)
		canvas.draw_circle(tic_c, 11.5 * k, Color(0.08, 0.12, 0.18, 0.84 * alpha))
		canvas.draw_texture_rect(
			tag_ic,
			Rect2(tic_c.x - 9.0 * k, tic_c.y - 9.0 * k, 18.0 * k, 18.0 * k),
			false,
			Color(1.0, 1.0, 1.0, alpha)
		)

	var rules_r := Rect2(crect.position + Vector2(7.0 * k, 149.0 * k), Vector2(cw - 14.0 * k, ch - 157.0 * k))
	GameDBType.draw_pill(canvas, rules_r, Color(1.0, 1.0, 1.0, alpha), Color(0.886, 0.910, 0.941, alpha), 1, maxi(3, int(round(6.0 * k))))
	canvas.draw_line(
		rules_r.position + Vector2(11.0 * k, 20.0 * k),
		rules_r.position + Vector2(rules_r.size.x - 20.0 * k, 20.0 * k),
		Color(0.796, 0.835, 0.882, 0.85 * alpha),
		2.4 * k
	)
	canvas.draw_line(
		rules_r.position + Vector2(11.0 * k, 34.0 * k),
		rules_r.position + Vector2(rules_r.size.x - 48.0 * k, 34.0 * k),
		Color(0.886, 0.910, 0.941, 0.90 * alpha),
		2.4 * k
	)

	var vp_val := int(st.get("vp", 0))
	var badge_r := Rect2(crect.end.x - 42.0 * k, crect.end.y - 32.0 * k, 34.0 * k, 23.0 * k)
	if vp_val != 0 and db != null and db.font_num != null:
		GameDBType.draw_pill(canvas, badge_r, Color("#FEF3C7", alpha), Color("#F59E0B", alpha), 1, maxi(4, int(round(8.0 * k))))
		canvas.draw_string(
			db.font_num,
			Vector2(badge_r.position.x, badge_r.position.y + 16.0 * k),
			str(vp_val),
			HORIZONTAL_ALIGNMENT_CENTER,
			badge_r.size.x,
			maxi(10, int(round(12.0 * k))),
			Color("#B45309", alpha)
		)
	else:
		var dk := c_col.darkened(0.18)
		var lt := c_col.lightened(0.28)
		GameDBType.draw_pill(canvas, badge_r, Color(dk.r, dk.g, dk.b, alpha), Color(lt.r, lt.g, lt.b, alpha), 1, maxi(4, int(round(8.0 * k))))
		var dm_c := badge_r.get_center()
		var dm_r := 5.0 * k
		canvas.draw_colored_polygon(PackedVector2Array([
			dm_c + Vector2(0.0, -dm_r),
			dm_c + Vector2(dm_r, 0.0),
			dm_c + Vector2(0.0, dm_r),
			dm_c + Vector2(-dm_r, 0.0)
		]), Color(1.0, 1.0, 1.0, 0.92 * alpha))


## 动画 03B：蓝牌 188x268 骨瓷纸牌折叠变形为 172x108 深石板金属仪器板
static func draw_blue_morphing_plate(canvas: CanvasItem, db: GameDBType, st: Dictionary, center: Vector2, morph_u: float, press_dy: float = 0.0, alpha: float = 1.0) -> void:
	if alpha <= 0.005:
		return
	var u := clampf(morph_u, 0.0, 1.0)
	var w := lerpf(188.0, 172.0, u)
	var h := lerpf(268.0, 108.0, u)
	var rad := int(round(lerpf(10.0, 8.0, u)))
	var c_pos := center + Vector2(0.0, press_dy)
	var rect := Rect2(c_pos - Vector2(w * 0.5, h * 0.5), Vector2(w, h))

	var body_col := Color("#EEF2F7").lerp(Color("#182232"), u)
	body_col.a = alpha
	var border_col := Color("#0EA5E9").lerp(Color("#2563EB"), u)
	border_col.a = alpha
	var hdr_col := Color("#0EA5E9").lerp(Color("#1B437E"), u)
	hdr_col.a = alpha

	GameDBType.draw_panel_pod(canvas, rect, body_col, border_col, rad, 12, 0.34 * alpha, 2)

	# 顶栏深靛仪器头
	var hdr_h := lerpf(32.0, 24.0, u)
	var hdr_r := Rect2(rect.position + Vector2(3.5, 3.5), Vector2(w - 7.0, hdr_h))
	GameDBType.draw_pill(canvas, hdr_r, hdr_col, Color("#60A5FA", 0.32 * alpha), 1, maxi(4, rad - 2))

	var c_name := String(st.get("name", ""))
	if not c_name.is_empty() and db != null and db.font_bold != null:
		canvas.draw_string(
			db.font_bold,
			Vector2(hdr_r.position.x + 10.0, hdr_r.position.y + hdr_h * 0.72),
			c_name,
			HORIZONTAL_ALIGNMENT_LEFT,
			hdr_r.size.x - 18.0,
			13,
			Color("#F8FAFC", alpha)
		)

	# 下半截纸面向上精密铰链折页收合进金属壳背
	if u < 0.96:
		var paper_vis := 1.0 - u
		var paper_h := maxf(6.0, (h - hdr_h - 14.0) * paper_vis)
		var hinge_y := hdr_r.end.y + 4.0
		var paper_r := Rect2(rect.position.x + 7.0, hinge_y, w - 14.0, paper_h)
		GameDBType.draw_pill(
			canvas,
			paper_r,
			Color(0.98, 0.99, 1.0, 0.92 * paper_vis * alpha),
			Color("#94A3B8", 0.65 * paper_vis * alpha),
			1,
			5
		)
		if paper_h > 22.0:
			var fold_y := hinge_y + paper_h * 0.52
			canvas.draw_line(
				Vector2(paper_r.position.x + 4.0, fold_y),
				Vector2(paper_r.end.x - 4.0, fold_y),
				Color("#64748B", 0.45 * sin(u * PI) * alpha),
				1.6
			)

	# 金属仪器内舱与四角冷钢切角边框 + 四枚铆钉底座
	if u > 0.22:
		var metal_a := clampf((u - 0.22) / 0.78, 0.0, 1.0) * alpha
		var bay_r := Rect2(rect.position.x + 8.0, hdr_r.end.y + 6.0, w - 16.0, maxf(18.0, rect.end.y - hdr_r.end.y - 14.0))
		GameDBType.draw_pill(canvas, bay_r, Color("#0F172A", 0.82 * metal_a), Color("#334155", 0.75 * metal_a), 1, 5)

		var art_tex: Texture2D = st.get("art", null) as Texture2D
		if art_tex != null and bay_r.size.y >= 24.0:
			var thumb_r := Rect2(bay_r.position.x + 4.0, bay_r.position.y + 4.0, minf(56.0, bay_r.size.x * 0.38), bay_r.size.y - 8.0)
			canvas.draw_texture_rect(art_tex, thumb_r, false, Color(0.88, 0.95, 1.0, 0.85 * metal_a))

		# 2.0px 冷钢切角折边
		var bev := 7.0
		var steel_c := Color("#60A5FA", 0.78 * metal_a)
		canvas.draw_polyline(PackedVector2Array([
			rect.position + Vector2(1.5, 16.0),
			rect.position + Vector2(1.5, bev),
			rect.position + Vector2(bev, 1.5),
			rect.position + Vector2(20.0, 1.5)
		]), steel_c, 2.0, true)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(rect.end.x - 20.0, rect.position.y + 1.5),
			Vector2(rect.end.x - bev, rect.position.y + 1.5),
			Vector2(rect.end.x - 1.5, rect.position.y + bev),
			Vector2(rect.end.x - 1.5, rect.position.y + 16.0)
		]), steel_c, 2.0, true)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(rect.position.x + 1.5, rect.end.y - 16.0),
			Vector2(rect.position.x + 1.5, rect.end.y - bev),
			Vector2(rect.position.x + bev, rect.end.y - 1.5),
			Vector2(rect.position.x + 20.0, rect.end.y - 1.5)
		]), steel_c, 2.0, true)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(rect.end.x - 20.0, rect.end.y - 1.5),
			Vector2(rect.end.x - bev, rect.end.y - 1.5),
			Vector2(rect.end.x - 1.5, rect.end.y - bev),
			Vector2(rect.end.x - 1.5, rect.end.y - 16.0)
		]), steel_c, 2.0, true)

		var rivets := [
			rect.position + Vector2(4.5, 26.5),
			Vector2(rect.end.x - 4.5, rect.position.y + 26.5),
			Vector2(rect.position.x + 4.5, rect.end.y - 4.5),
			rect.end - Vector2(4.5, 4.5)
		]
		for rv: Vector2 in rivets:
			canvas.draw_circle(rv, 2.3, Color("#94A3B8", metal_a))
			canvas.draw_circle(rv, 1.1, Color("#0F172A", metal_a))


## 动画 03C：倒垂双叉树深红事件牌背（零文字，严禁复用抽牌堆蓝黑牌背）
static func draw_red_event_tree_card_back(
	canvas: CanvasItem,
	base_xform: Transform2D,
	tree_tex: Texture2D,
	cw: float = 188.0,
	ch: float = 268.0,
	alpha: float = 1.0
) -> void:
	if alpha <= 0.005:
		return
	var k := cw / 188.0
	var rect := Rect2(-cw * 0.5, -ch * 0.5, cw, ch)
	GameDBType.draw_panel_pod(
		canvas,
		rect,
		Color("#2A0A12", alpha),
		Color("#9F1239", alpha),
		maxi(4, int(round(10.0 * k))),
		int(round(14.0 * k)),
		0.36 * alpha,
		2
	)
	var inlay := rect.grow(-6.0 * k)
	GameDBType.draw_pill(
		canvas,
		inlay,
		Color("#3B0D19", alpha),
		Color("#FB7185", 0.38 * alpha),
		1,
		maxi(3, int(round(7.0 * k)))
	)

	var ring_col := Color("#E11D48", 0.34 * alpha)
	canvas.draw_arc(Vector2.ZERO, 52.0 * k, 0.0, TAU, 48, ring_col, 1.4, true)
	canvas.draw_arc(Vector2.ZERO, 46.0 * k, 0.0, TAU, 44, ring_col, 1.1, true)

	# 垂直倒置 (scale.y = -1.0) 的双叉树暗纹图标，尺寸 58x58px
	var inv_xform := base_xform * Transform2D(Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2.ZERO)
	canvas.draw_set_transform_matrix(inv_xform)
	var ic_sz := 58.0 * k
	var emblem_col := Color(0.96, 0.52, 0.60, 0.42 * alpha)
	if tree_tex != null:
		canvas.draw_texture_rect(
			tree_tex,
			Rect2(-ic_sz * 0.5, -ic_sz * 0.5, ic_sz, ic_sz),
			false,
			emblem_col
		)
	else:
		_draw_vector_bifurcated_tree(canvas, Vector2.ZERO, ic_sz * 0.46, emblem_col, 2.4 * k)
	canvas.draw_set_transform_matrix(base_xform)


static func _draw_vector_bifurcated_tree(canvas: CanvasItem, center: Vector2, rad: float, col: Color, stroke_w: float) -> void:
	canvas.draw_line(center + Vector2(0.0, rad * 0.85), center + Vector2(0.0, -rad * 0.08), col, stroke_w * 1.15, true)
	canvas.draw_line(center + Vector2(0.0, -rad * 0.05), center + Vector2(-rad * 0.56, -rad * 0.62), col, stroke_w, true)
	canvas.draw_line(center + Vector2(0.0, -rad * 0.05), center + Vector2(rad * 0.56, -rad * 0.62), col, stroke_w, true)
	canvas.draw_line(center + Vector2(-rad * 0.30, -rad * 0.32), center + Vector2(-rad * 0.14, -rad * 0.78), col, stroke_w * 0.82, true)
	canvas.draw_line(center + Vector2(rad * 0.30, -rad * 0.32), center + Vector2(rad * 0.14, -rad * 0.78), col, stroke_w * 0.82, true)


## 序章第 5 步：右上高窗 (1780, 68) 斜穿选牌托盘至 (620, 720) 的灰白梯形体积晨光束与微尘
static func draw_dawn_window_light_shaft(canvas: CanvasItem, alpha: float, dust_time: float) -> void:
	if alpha <= 0.005:
		return
	var top_l := Vector2(1725.0, 68.0)
	var top_r := Vector2(1835.0, 68.0)
	var bot_l := Vector2(350.0, 720.0)
	var bot_r := Vector2(890.0, 720.0)

	var slices := 14
	for si in range(slices):
		var u0 := float(si) / float(slices)
		var u1 := float(si + 1) / float(slices)
		var p_tl := top_l.lerp(bot_l, u0)
		var p_tr := top_r.lerp(bot_r, u0)
		var p_br := top_r.lerp(bot_r, u1)
		var p_bl := top_l.lerp(bot_l, u1)
		var slice_a := 0.36 * pow(1.0 - (u0 + u1) * 0.5, 1.35) * alpha
		if slice_a > 0.003:
			canvas.draw_colored_polygon(
				PackedVector2Array([p_tl, p_tr, p_br, p_bl]),
				Color(0.91, 0.94, 0.97, slice_a)
			)

	for di in range(14):
		var seed_u := fmod(float(di) * 0.137 + 0.07, 0.88) + 0.05
		var seed_v := fmod(float(di) * 0.293 + 0.19, 0.82) + 0.09
		var row_l := top_l.lerp(bot_l, seed_u)
		var row_r := top_r.lerp(bot_r, seed_u)
		var base_pt := row_l.lerp(row_r, seed_v)
		var drift := Vector2(sin(dust_time * 1.8 + float(di)) * 4.5, -8.0 * dust_time)
		var pt := base_pt + drift
		var rad := 1.5 + fmod(float(di) * 0.41, 1.3)
		var da := (0.42 + 0.28 * sin(dust_time * 3.4 + float(di) * 1.7)) * (1.0 - seed_u * 0.65) * alpha
		canvas.draw_circle(pt, rad * 2.1, Color(0.95, 0.98, 1.0, da * 0.26))
		canvas.draw_circle(pt, rad, Color(1.0, 1.0, 1.0, da))


## 序章第 8 步：中环门口暗红电子挂锁与 3 条 5 段锯齿红电流折线（零文字）
static func draw_midring_electronic_lock(
	canvas: CanvasItem,
	gate_pt: Vector2,
	anim_t: float,
	shackle_open_u: float,
	alpha: float,
	arcs: Array,
	arc_alpha: float = 1.0
) -> void:
	if alpha <= 0.005:
		return
	# 底层暗红警戒光晕
	var halo_a := (0.18 + 0.10 * sin(anim_t * 5.2)) * alpha
	canvas.draw_circle(gate_pt, 26.0, Color("#E11D48", halo_a))

	# U 型金属锁梁（解锁时顺时针旋转 +38 度并上弹 10px）
	var arch_pivot := gate_pt + Vector2(7.5, -2.0 - 10.0 * shackle_open_u)
	var rot := deg_to_rad(38.0) * shackle_open_u
	var shackle_pts := PackedVector2Array()
	shackle_pts.append(Vector2(-15.0, 2.0))
	shackle_pts.append(Vector2(-15.0, -4.0))
	var arc_steps := 12
	for ai in range(arc_steps + 1):
		var ang := PI + float(ai) * (PI / float(arc_steps))
		shackle_pts.append(Vector2(-7.5 + cos(ang) * 7.5, -4.0 + sin(ang) * 7.5))
	shackle_pts.append(Vector2(0.0, 2.0))

	var world_shackle := PackedVector2Array()
	for sp in shackle_pts:
		world_shackle.append(arch_pivot + sp.rotated(rot))
	canvas.draw_polyline(world_shackle, Color("#4C0519", alpha), 4.8, true)
	canvas.draw_polyline(world_shackle, Color("#FB7185", alpha), 3.2, true)

	# 圆角矩形锁身 (26x20px)
	var body_r := Rect2(gate_pt.x - 13.0, gate_pt.y - 2.0, 26.0, 20.0)
	GameDBType.draw_pill(canvas, body_r, Color("#4C0519", alpha), Color("#F43F5E", alpha), 2, 5)
	var top_gloss := Rect2(gate_pt.x - 11.0, gate_pt.y, 22.0, 8.0)
	GameDBType.draw_pill(canvas, top_gloss, Color("#881337", 0.65 * alpha), Color(0, 0, 0, 0), 0, 3)

	# 锁芯电子红灯与竖槽
	var core_pt := gate_pt + Vector2(0.0, 7.2)
	canvas.draw_circle(core_pt, 6.0, Color("#E11D48", 0.38 * alpha))
	canvas.draw_circle(core_pt, 3.2, Color("#FB7185", alpha))
	canvas.draw_rect(Rect2(core_pt.x - 1.2, core_pt.y + 1.8, 2.4, 5.0), Color("#FFE4E6", alpha), true)

	# 细微红色电流折线
	var eff_arc_a := alpha * arc_alpha
	if eff_arc_a > 0.01:
		for poly_v in arcs:
			var pts := poly_v as PackedVector2Array
			if pts.size() >= 2:
				canvas.draw_polyline(pts, Color("#F43F5E", 0.45 * eff_arc_a), 3.6, true)
				canvas.draw_polyline(pts, Color("#FFE4E6", 0.92 * eff_arc_a), 1.3, true)


## 动画 06B / 序章第 12 步：纯白双扇双叉树浅浮雕重型气密门与红转绿机械锁盘（零文字）
static func draw_pure_white_breakout_airlock(
	canvas: CanvasItem,
	vp: Vector2,
	tree_tex: Texture2D,
	close_ratio: float,
	lock_green_u: float,
	lock_rot_rad: float,
	bolt_retract_px: float,
	lock_pulse_flash: float,
	seam_light_alpha: float,
	steam_puffs: Array
) -> void:
	if close_ratio <= 0.002 and seam_light_alpha <= 0.002 and steam_puffs.is_empty():
		return

	var half_w := vp.x * 0.5
	var cy := vp.y * 0.5
	var left_edge_x := half_w * clampf(close_ratio, 0.0, 1.0)
	var left_x0 := left_edge_x - half_w
	var right_edge_x := vp.x - half_w * clampf(close_ratio, 0.0, 1.0)

	# 中缝率先射出的通高暖金晨光窄缝
	if seam_light_alpha > 0.005:
		var gap_w := maxf(0.0, right_edge_x - left_edge_x)
		var glow_w := gap_w + 56.0
		var gx := half_w - glow_w * 0.5
		canvas.draw_rect(Rect2(gx, 0.0, glow_w, vp.y), Color("#FDE68A", 0.42 * seam_light_alpha), true)
		var core_w := gap_w + 16.0
		canvas.draw_rect(Rect2(half_w - core_w * 0.5, 0.0, core_w, vp.y), Color("#FFFBEB", 0.92 * seam_light_alpha), true)

	if close_ratio > 0.002:
		_draw_single_airlock_leaf(canvas, Rect2(left_x0, 0.0, half_w, vp.y), true)
		_draw_single_airlock_leaf(canvas, Rect2(right_edge_x, 0.0, half_w, vp.y), false)

		# 跨门缝直径 240px 纯白双叉树浅浮雕（沿门缝对半切分，随左右门扇自然滑开）
		var emb_r := 120.0
		_draw_split_tree_bas_relief(canvas, tree_tex, left_edge_x, cy, emb_r, true)
		_draw_split_tree_bas_relief(canvas, tree_tex, right_edge_x, cy, emb_r, false)

		# 中央外半径 52px 深石板机械锁盘（随左门锁座移动，不遮蔽 52..120px 外圈浮雕枝干）
		var lock_c := Vector2(left_edge_x, cy)

		# 左右精钢机械锁舌（弹退解锁）
		var bolt_y := cy - 7.0
		var bolt_l_x := lock_c.x - 66.0 - bolt_retract_px
		var bolt_r_x := right_edge_x + 14.0 + bolt_retract_px
		GameDBType.draw_pill(canvas, Rect2(bolt_l_x, bolt_y, 26.0, 14.0), Color("#CBD5E1"), Color("#475569"), 1, 3)
		if close_ratio > 0.85 or bolt_retract_px > 0.5:
			GameDBType.draw_pill(canvas, Rect2(bolt_r_x - 12.0, bolt_y, 26.0, 14.0), Color("#CBD5E1"), Color("#475569"), 1, 3)

		# 深石板锁盘底座
		canvas.draw_circle(lock_c + Vector2(0.0, 3.0), 54.0, Color(0.05, 0.08, 0.12, 0.28))
		canvas.draw_circle(lock_c, 52.0, Color("#18202C"))
		canvas.draw_arc(lock_c, 52.0, 0.0, TAU, 56, Color("#94A3B8"), 3.0, true)
		canvas.draw_arc(lock_c, 41.0, 0.0, TAU, 48, Color("#334155"), 1.5, true)

		# 旋转机械卡槽与四向刻度栓
		for ki in range(4):
			var ang_k := lock_rot_rad + float(ki) * PI * 0.5
			var dir_k := Vector2(cos(ang_k), sin(ang_k))
			canvas.draw_line(lock_c + dir_k * 26.0, lock_c + dir_k * 38.0, Color("#64748B"), 2.6, true)

		# 红锁转绿状态光环与旋转锁舌
		var col_ring := Color("#E11D48").lerp(Color("#10B981"), lock_green_u)
		var col_core := Color("#FB7185").lerp(Color("#6EE7B7"), lock_green_u)
		var halo_str := 0.34 + 0.24 * lock_pulse_flash + 0.16 * lock_green_u
		canvas.draw_circle(lock_c, 25.0, Color(col_ring.r, col_ring.g, col_ring.b, halo_str))
		canvas.draw_arc(lock_c, 16.0, 0.0, TAU, 36, col_ring, 3.4, true)

		var tongue_dir := Vector2(cos(lock_rot_rad), sin(lock_rot_rad))
		canvas.draw_line(lock_c - tongue_dir * 12.0, lock_c + tongue_dir * 12.0, col_core, 4.2, true)
		canvas.draw_circle(lock_c, 4.8, Color("#FFFFFF").lerp(col_core, 0.35))

	# 门缝高压泄气柔和纯白气雾微粒
	for puff_v in steam_puffs:
		var pf: Dictionary = puff_v
		var pu := clampf(float(pf.get("u", 0.0)), 0.0, 1.0)
		var p_pos: Vector2 = pf.get("pos", Vector2(half_w, cy))
		var p_rad := lerpf(16.0, 52.0, 1.0 - pow(1.0 - pu, 2.2))
		var p_a := 0.38 * (1.0 - pu) * (1.0 - pu)
		if p_a > 0.004:
			canvas.draw_circle(p_pos, p_rad, Color(1.0, 1.0, 1.0, p_a))


static func _draw_single_airlock_leaf(canvas: CanvasItem, door_r: Rect2, is_left: bool) -> void:
	canvas.draw_rect(door_r, Color("#F4F7FA"), true)

	# 四周 36px 内凹金属压线槽与 1px 受光白边
	var groove := door_r.grow(-36.0)
	if groove.size.x > 20.0 and groove.size.y > 40.0:
		canvas.draw_rect(groove, Color("#CBD5E1"), false, 2.0)
		canvas.draw_line(
			Vector2(groove.position.x + 2.0, groove.position.y + 2.5),
			Vector2(groove.end.x - 2.0, groove.position.y + 2.5),
			Color("#FFFFFF", 0.92),
			1.0
		)
		# 上下两块浅石板装甲嵌板（留出中央 y=380..700 纯白双叉树浮雕净空区）
		var top_bay := Rect2(groove.position.x + 28.0, groove.position.y + 28.0, groove.size.x - 56.0, 290.0)
		var bot_bay := Rect2(groove.position.x + 28.0, door_r.end.y - 36.0 - 318.0, groove.size.x - 56.0, 290.0)
		GameDBType.draw_pill(canvas, top_bay, Color("#E9EEF4"), Color("#D5DEE8"), 1, 10)
		GameDBType.draw_pill(canvas, bot_bay, Color("#E9EEF4"), Color("#D5DEE8"), 1, 10)

	# 中缝冷钢咬合斜切边与密封暗线
	if is_left:
		canvas.draw_rect(Rect2(door_r.end.x - 7.0, 0.0, 7.0, door_r.size.y), Color("#64748B"), true)
		canvas.draw_line(Vector2(door_r.end.x - 7.5, 0.0), Vector2(door_r.end.x - 7.5, door_r.size.y), Color("#FFFFFF", 0.85), 1.5)
		canvas.draw_line(Vector2(door_r.end.x - 1.0, 0.0), Vector2(door_r.end.x - 1.0, door_r.size.y), Color("#475569"), 1.5)
	else:
		canvas.draw_rect(Rect2(door_r.position.x, 0.0, 7.0, door_r.size.y), Color("#64748B"), true)
		canvas.draw_line(Vector2(door_r.position.x + 7.5, 0.0), Vector2(door_r.position.x + 7.5, door_r.size.y), Color("#FFFFFF", 0.85), 1.5)
		canvas.draw_line(Vector2(door_r.position.x + 1.0, 0.0), Vector2(door_r.position.x + 1.0, door_r.size.y), Color("#475569"), 1.5)


static func _draw_split_tree_bas_relief(
	canvas: CanvasItem,
	tree_tex: Texture2D,
	seam_x: float,
	cy: float,
	emb_r: float,
	is_left_half: bool
) -> void:
	# 外浮雕浅盘圆弧（同样按左右半圆精确归属对应门板）
	var start_ang := PI * 0.5 if is_left_half else -PI * 0.5
	var end_ang := PI * 1.5 if is_left_half else PI * 0.5
	var arc_c := Vector2(seam_x, cy)
	canvas.draw_arc(arc_c + Vector2(2.0, 2.0), emb_r, start_ang, end_ang, 36, Color("#94A3B8", 0.42), 2.6, true)
	canvas.draw_arc(arc_c + Vector2(-1.5, -1.5), emb_r, start_ang, end_ang, 36, Color("#FFFFFF", 0.95), 2.2, true)
	canvas.draw_arc(arc_c, emb_r - 8.0, start_ang, end_ang, 32, Color("#CBD5E1", 0.62), 1.4, true)

	if tree_tex != null:
		var tw := float(tree_tex.get_width())
		var th := float(tree_tex.get_height())
		var src_r := Rect2(0.0, 0.0, tw * 0.5, th) if is_left_half else Rect2(tw * 0.5, 0.0, tw * 0.5, th)
		var inset_pad := 18.0
		var draw_w := emb_r - inset_pad
		var draw_h := (emb_r - inset_pad) * 2.0
		var sub_x := (seam_x - draw_w) if is_left_half else seam_x
		var sub_dest := Rect2(sub_x, cy - draw_h * 0.5, draw_w, draw_h)

		# (+2, +2) 阴刻暗影 -> (-1.5, -1.5) 纯白高光 -> 原位银瓷本体
		canvas.draw_texture_rect_region(tree_tex, Rect2(sub_dest.position + Vector2(2.0, 2.0), sub_dest.size), src_r, Color("#94A3B8", 0.42))
		canvas.draw_texture_rect_region(tree_tex, Rect2(sub_dest.position + Vector2(-1.5, -1.5), sub_dest.size), src_r, Color("#FFFFFF", 0.95))
		canvas.draw_texture_rect_region(tree_tex, sub_dest, src_r, Color("#CBD5E1", 0.55))
	else:
		var sgn := -1.0 if is_left_half else 1.0
		var layers := [
			{"off": Vector2(2.0, 2.0), "col": Color("#94A3B8", 0.42)},
			{"off": Vector2(-1.5, -1.5), "col": Color("#FFFFFF", 0.95)},
			{"off": Vector2.ZERO, "col": Color("#CBD5E1", 0.55)}
		]
		for ly: Dictionary in layers:
			var o: Vector2 = ly["off"]
			var lc: Color = ly["col"]
			var root_x := seam_x + sgn * 2.0 + o.x
			canvas.draw_line(Vector2(root_x, cy + 88.0 + o.y), Vector2(root_x, cy - 10.0 + o.y), lc, 4.0, true)
			canvas.draw_line(Vector2(seam_x + o.x, cy - 10.0 + o.y), Vector2(seam_x + sgn * 68.0 + o.x, cy - 76.0 + o.y), lc, 4.2, true)
			canvas.draw_line(Vector2(seam_x + sgn * 34.0 + o.x, cy - 42.0 + o.y), Vector2(seam_x + sgn * 18.0 + o.x, cy - 92.0 + o.y), lc, 3.2, true)


## 标准蓝黑抽牌堆牌背（正立双叉树纹章，零文字，供摸牌翻面与序章第 5 步晨光翻牌共用）
static func draw_deck_card_back(
	canvas: CanvasItem,
	tree_tex: Texture2D,
	cw: float = 188.0,
	ch: float = 268.0,
	alpha: float = 1.0
) -> void:
	if alpha <= 0.005:
		return
	var k := cw / 142.0
	var drect := Rect2(-cw * 0.5, -ch * 0.5, cw, ch)
	GameDBType.draw_panel_pod(
		canvas,
		drect,
		Color("#141923", alpha),
		Color("#38BDF8", alpha),
		maxi(4, int(round(9.0 * k))),
		int(round(12.0 * k)),
		0.32 * alpha,
		2
	)
	var inner_b := drect.grow(-7.0 * k)
	canvas.draw_rect(inner_b, Color("#334155", 0.90 * alpha), false, 1.2)
	var b_dm := PackedVector2Array([
		Vector2(0.0, -56.0 * k),
		Vector2(38.0 * k, 0.0),
		Vector2(0.0, 56.0 * k),
		Vector2(-38.0 * k, 0.0),
		Vector2(0.0, -56.0 * k)
	])
	canvas.draw_polyline(b_dm, Color("#38BDF8", 0.34 * alpha), 1.2, true)
	var ic_sz := 52.0 * k
	if tree_tex != null:
		canvas.draw_texture_rect(
			tree_tex,
			Rect2(-ic_sz * 0.5, -ic_sz * 0.5, ic_sz, ic_sz),
			false,
			Color(0.74, 0.93, 1.0, 0.88 * alpha)
		)
	else:
		_draw_vector_bifurcated_tree(canvas, Vector2.ZERO, ic_sz * 0.44, Color("#7DD3FC", 0.72 * alpha), 2.0 * k)


## 动画 06A：2.5s 停顿无字纯白卡牌虚影与锥形渐隐白光带（严禁文字、严禁小手图标）
static func draw_idle_white_card_ghost(
	canvas: CanvasItem,
	p0: Vector2,
	p1: Vector2,
	p2: Vector2,
	u: float,
	fade_in_a: float,
	end_u: float,
	master_alpha: float
) -> void:
	var a := master_alpha * fade_in_a * (1.0 - end_u * end_u)
	if a <= 0.004:
		return

	# 起点目标手牌双层柔和纯白光晕
	var origin_a := master_alpha * fade_in_a * (1.0 - u * 0.55) * (1.0 - end_u)
	if origin_a > 0.005:
		var halo_r := lerpf(18.0, 38.0, clampf(u * 1.4, 0.0, 1.0))
		canvas.draw_circle(p0, halo_r, Color(1.0, 1.0, 1.0, 0.28 * origin_a))
		canvas.draw_circle(p0, 10.0, Color(1.0, 1.0, 1.0, 0.62 * origin_a))

	# 贝塞尔滞后区间锥形纯白流光尾迹（头宽 12px -> 尾宽 2px）
	if u > 0.015:
		var lag_span := 0.24
		var segs := 12
		var u_start := maxf(0.0, u - lag_span)
		var prev_pt := p0.bezier_interpolate(p0, p1, p2, u_start)
		for si in range(1, segs + 1):
			var frac := float(si) / float(segs)
			var su := lerpf(u_start, u, frac)
			var cur_pt := p0.bezier_interpolate(p0, p1, p2, su)
			var w_seg := lerpf(2.0, 12.0, frac)
			var a_seg := 0.34 * frac * frac * a
			canvas.draw_line(prev_pt, cur_pt, Color(1.0, 1.0, 1.0, a_seg), w_seg, true)
			prev_pt = cur_pt

	# 纯白无字圆角卡牌虚影（150.4 x 214.4px，圆角 9px）
	var ghost_pos := p0.bezier_interpolate(p0, p1, p2, u)
	var ghost_sc := lerpf(1.00, 0.88, u)
	var ghost_rot := deg_to_rad(lerpf(-4.0, 0.0, u))
	canvas.draw_set_transform(ghost_pos, ghost_rot, Vector2(ghost_sc, ghost_sc))
	var gw := 150.4
	var gh := 214.4
	var grect := Rect2(-gw * 0.5, -gh * 0.5, gw, gh)
	GameDBType.draw_pill(
		canvas,
		grect,
		Color(1.0, 1.0, 1.0, 0.13 * a),
		Color(1.0, 1.0, 1.0, 0.48 * a),
		2,
		9
	)
	canvas.draw_circle(Vector2.ZERO, 8.0, Color(1.0, 1.0, 1.0, 0.26 * a))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 终点柔和白波绽开淡出
	if end_u > 0.001:
		var rip_r := lerpf(14.0, 46.0, 1.0 - pow(1.0 - end_u, 2.2))
		var rip_a := 0.46 * (1.0 - end_u) * master_alpha
		canvas.draw_arc(p2, rip_r, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, rip_a), lerpf(2.2, 0.8, end_u), true)


## 动画 06A：单点点击无字纯白呼吸光环与细框
static func draw_idle_point_pulse(
	canvas: CanvasItem,
	target_rect: Rect2,
	fallback_pos: Vector2,
	pu: float,
	master_alpha: float
) -> void:
	if master_alpha <= 0.004 or pu < 0.0 or pu > 1.0:
		return
	var breath := sin(pu * PI)
	var center := target_rect.get_center() if (target_rect.size.x > 1.0 and target_rect.size.y > 1.0) else fallback_pos
	canvas.draw_circle(center, 18.0, Color(1.0, 1.0, 1.0, 0.28 * breath * master_alpha))
	var ring_r := lerpf(16.0, 44.0, 1.0 - pow(1.0 - pu, 2.2))
	var ring_a := 0.48 * (1.0 - pu) * master_alpha
	canvas.draw_arc(center, ring_r, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, ring_a), lerpf(2.0, 0.8, pu), true)

	if target_rect.size.x >= 8.0 and target_rect.size.y >= 8.0:
		var rad := mini(12, int(minf(target_rect.size.x, target_rect.size.y) * 0.35))
		GameDBType.draw_pill(
			canvas,
			target_rect.grow(2.0),
			Color(0.0, 0.0, 0.0, 0.0),
			Color(1.0, 1.0, 1.0, 0.48 * breath * master_alpha),
			2,
			rad
		)


## 视口四边柔和羽化暗角或警戒红晕（供序章第 6 步病房微暗与第 9 步查房红晕两闪复用）
static func draw_four_edge_feather_glow(
	canvas: CanvasItem,
	vp: Vector2,
	col: Color,
	band_px: float,
	alpha: float
) -> void:
	if alpha <= 0.003 or band_px <= 1.0:
		return
	var steps := 10
	var step_w := band_px / float(steps)
	for si in range(steps):
		var frac := 1.0 - float(si) / float(steps)
		var layer_a := alpha * frac * frac * 0.36
		if layer_a <= 0.001:
			continue
		var inset := float(si) * step_w
		var c := Color(col.r, col.g, col.b, layer_a)
		canvas.draw_rect(Rect2(0.0, inset, vp.x, step_w + 0.5), c, true)
		canvas.draw_rect(Rect2(0.0, vp.y - inset - step_w, vp.x, step_w + 0.5), c, true)
		canvas.draw_rect(Rect2(inset, inset + step_w, step_w + 0.5, maxf(0.0, vp.y - (inset + step_w) * 2.0)), c, true)
		canvas.draw_rect(Rect2(vp.x - inset - step_w, inset + step_w, step_w + 0.5, maxf(0.0, vp.y - (inset + step_w) * 2.0)), c, true)


## 动画 02 兜底：当目标卡牌节点尚未自绘滚轮时，在牌头左上角精确覆盖八边形费用盾与数字滚轮
static func draw_cost_shield_roller_fallback(
	canvas: CanvasItem,
	db: GameDBType,
	center: Vector2,
	prev_val: int,
	cur_val: int,
	roll_u: float,
	bump_scale: float,
	is_zero_mint: bool
) -> void:
	canvas.draw_set_transform(center, 0.0, Vector2(bump_scale, bump_scale))
	var sh_rect := Rect2(-16.0, -16.0, 32.0, 32.0)
	var plate_tex: Texture2D = null
	if db != null:
		plate_tex = db.get_icon("plate_stamina_mint" if is_zero_mint else "plate_stamina_gold")
	if plate_tex != null:
		canvas.draw_texture_rect(plate_tex, sh_rect, false)
	else:
		var fill_c := Color("#D1FAE5") if is_zero_mint else Color("#FEF3C7")
		var bd_c := Color("#10B981") if is_zero_mint else Color("#F59E0B")
		GameDBType.draw_octagon_badge(canvas, sh_rect, fill_c, bd_c, 2.0)

	if db != null and db.font_num != null:
		var num_col := Color("#064E3B") if is_zero_mint else Color("#1E1B18")
		var ru := clampf(roll_u, 0.0, 1.0)
		if ru < 0.999 and prev_val != cur_val:
			var old_dy := lerpf(0.0, 14.0, ru)
			var old_a := clampf(1.0 - ru * 1.35, 0.0, 1.0)
			if old_a > 0.01:
				canvas.draw_string(
					db.font_num,
					Vector2(-14.0, 5.5 + old_dy),
					str(prev_val),
					HORIZONTAL_ALIGNMENT_CENTER,
					28.0,
					15,
					Color(num_col.r, num_col.g, num_col.b, old_a)
				)
			var new_dy := lerpf(-14.0, 0.0, 1.0 - pow(1.0 - ru, 2.2))
			var new_a := clampf(ru * 1.35, 0.0, 1.0)
			canvas.draw_string(
				db.font_num,
				Vector2(-14.0, 5.5 + new_dy),
				str(cur_val),
				HORIZONTAL_ALIGNMENT_CENTER,
				28.0,
				15,
				Color(num_col.r, num_col.g, num_col.b, new_a)
			)
		else:
			canvas.draw_string(
				db.font_num,
				Vector2(-14.0, 5.5),
				str(cur_val),
				HORIZONTAL_ALIGNMENT_CENTER,
				28.0,
				15,
				num_col
			)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
