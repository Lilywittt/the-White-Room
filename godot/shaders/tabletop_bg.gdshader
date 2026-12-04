shader_type canvas_item;

// 《白屋 · 硬核模式》v2.2 亚光矿物石板实体审阅桌台面着色器
// 去网页方格、沉稳石板明度衬托微暖骨瓷卡牌（+16% 图底明度跃升）、1:1 滚动双频肌理与左舱壁立体投影

uniform float night_blend : hint_range(0.0, 1.0) = 0.0;
uniform float chaos_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec3 role_aura_color = vec3(0.24, 0.38, 0.49);
uniform float role_aura_strength : hint_range(0.0, 1.0) = 0.16;
uniform vec2 viewport_px = vec2(1920.0, 1080.0);
uniform float scroll_y = 0.0;
uniform float hand_zone_world_y = 660.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i + vec2(0.0, 0.0)), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 px = UV * viewport_px;
	vec2 world_px = vec2(px.x, px.y + scroll_y);

	// L0 亚光高密度矿物树脂石板台面：白昼中心 #CBD2DC 过渡至边缘 #B2BCC9，消除白底眩光，强力突显浅色骨瓷卡牌
	vec3 day_center = vec3(0.796, 0.824, 0.863);
	vec3 day_edge   = vec3(0.698, 0.737, 0.788);
	// 22:00 熄灯入夜深炭石墨暗影
	vec3 night_center = vec3(0.086, 0.102, 0.133);
	vec3 night_edge   = vec3(0.051, 0.063, 0.086);

	// 顶光池对准右侧牌桌几何中心 (x ≈ 1138px -> uv.x ≈ 0.593) 并按 0.22x 阻尼视差平滑移动
	float light_shift_uv = clamp((scroll_y * 0.22) / max(viewport_px.y, 1.0), -0.24, 0.24);
	vec2 focus_uv = (vec2(UV.x, UV.y + light_shift_uv * 0.42) - vec2(0.593, 0.38)) * vec2(1.12, 1.05);
	float d = length(focus_uv);
	float pool = smoothstep(0.92, 0.08, d);

	vec3 col = mix(mix(day_edge, day_center, pool), mix(night_edge, night_center, pool), night_blend);

	// 角色专属微弱台面环境色晕染
	float right_aura = exp(-length((UV - vec2(0.59, 0.48)) * vec2(1.15, 0.95)) * 2.6);
	col = mix(col, mix(col, role_aura_color, mix(0.08, 0.18, night_blend)), right_aura * role_aura_strength);

	// 手牌台面微绒质感轻度压稳（让平铺骨瓷手牌更清透立体）
	float hand_zone_mask = smoothstep(hand_zone_world_y - 16.0, hand_zone_world_y + 24.0, world_px.y);
	col = mix(col, col * mix(0.972, 0.94, night_blend), hand_zone_mask * 0.65);

	// 双频桌面实体矿物与微绒肌理（按 world_px 1:1 锚定台面，滚轮时产生真实物理位移反馈）
	float grain_1px = hash12(floor(world_px));
	float grain_4px = value_noise(world_px * 0.25);
	col += (grain_1px - 0.5) * 0.011 + (grain_4px - 0.5) * 0.008;

	// 每 840px 一道的拉丝冷钢台面嵌丝接缝（凹槽暗线 + 下沿 1px 受光白唇边）
	float seam_mod = mod(world_px.y, 840.0);
	float seam_dist = min(seam_mod, 840.0 - seam_mod);
	float seam_valid = step(24.0, abs(world_px.y)) * step(380.0, px.x);
	float seam_groove = (1.0 - smoothstep(0.0, 1.15, seam_dist)) * seam_valid;
	float seam_lip = (1.0 - smoothstep(0.0, 1.15, abs(seam_mod - 1.4))) * seam_valid;
	vec3 groove_col = mix(vec3(0.49, 0.54, 0.61), vec3(0.04, 0.05, 0.07), night_blend);
	vec3 lip_col = mix(vec3(0.918, 0.933, 0.957), vec3(0.18, 0.22, 0.28), night_blend);
	col = mix(col, groove_col, seam_groove * mix(0.24, 0.26, night_blend));
	col = mix(col, lip_col, seam_lip * mix(0.36, 0.12, night_blend));

	// 仅在桌面左右最外侧 10px 窄边走廊绘制精密毫米标尺短刻线（中间 1472px 牌面零网格干扰）
	float left_ruler_x = step(381.0, px.x) * (1.0 - step(385.0, px.x));
	float left_major_x = step(381.0, px.x) * (1.0 - step(390.0, px.x));
	float right_ruler_x = step(1908.0, px.x) * (1.0 - step(1912.0, px.x));
	float right_major_x = step(1903.0, px.x) * (1.0 - step(1912.0, px.x));
	float tick20 = 1.0 - smoothstep(0.0, 0.95, abs(mod(world_px.y + 10.0, 20.0) - 10.0));
	float tick100 = 1.0 - smoothstep(0.0, 1.05, abs(mod(world_px.y + 50.0, 100.0) - 50.0));
	float ruler_mask = clamp((left_ruler_x + right_ruler_x) * tick20 * 0.55 + (left_major_x + right_major_x) * tick100, 0.0, 1.0) * step(68.0, px.y);
	vec3 tick_col = mix(vec3(0.478, 0.525, 0.600), vec3(0.26, 0.31, 0.40), night_blend);
	col = mix(col, tick_col, ruler_mask * 0.34);

	// 左侧固定个人监护舱立面投射暗影（x: 376..408，赋予左舱实体仪器柜压桌厚度）
	float left_wall_shadow = step(376.0, px.x) * pow(1.0 - smoothstep(376.0, 408.0, px.x), 2.0);
	col = mix(col, col * mix(0.865, 0.72, night_blend), left_wall_shadow);

	// 桌面右缘收边微暗角（x: 1892..1920）
	float right_bevel = smoothstep(1892.0, 1920.0, px.x);
	col = mix(col, col * mix(0.935, 0.84, night_blend), right_bevel);

	// 视口顶栏下沿柔和立体投影带（y: 68..102）
	float top_shadow_band = step(68.0, px.y) * pow(1.0 - smoothstep(68.0, 102.0, px.y), 2.0);
	col = mix(col, col * mix(0.86, 0.74, night_blend), top_shadow_band);

	// 混乱警报边缘铁锈绯红脉冲
	float edge_ring = smoothstep(0.36, 0.94, length((UV - 0.5) * vec2(1.08, 1.08)));
	col = mix(col, vec3(0.72, 0.20, 0.26), edge_ring * chaos_pulse * 0.30);

	COLOR = vec4(col, 1.0);
}
