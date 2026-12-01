shader_type canvas_item;

// 《白屋 · 逃离圣心医院》v2.1 苍白有瑕哑光缓冲白墙与角色专属氛围审阅台着色器
// 去墨绿偏色，白昼呈现柔和漫反射高分子冷瓷灰白，叠加当前扮演角色的微弱专属情绪印记光晕

uniform float night_blend : hint_range(0.0, 1.0) = 0.0;
uniform float chaos_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec3 role_aura_color = vec3(0.29, 0.42, 0.51);
uniform float role_aura_strength : hint_range(0.0, 1.0) = 0.22;
uniform vec2 viewport_px = vec2(1920.0, 1080.0);

void fragment() {
	vec2 px = UV * viewport_px;

	// 白昼：去绿偏色的圣心哑光高分子冷瓷白（L* 87~93，柔和漫反射不刺眼）
	vec3 day_center = vec3(0.928, 0.938, 0.954);   // #ECEFF3
	vec3 day_edge   = vec3(0.835, 0.862, 0.898);   // #D5DCE5
	// 22:00 熄灯入夜：纯净深炭石墨病房暗影（0% 墨绿套路偏色）
	vec3 night_center = vec3(0.102, 0.118, 0.149); // #1A1E26
	vec3 night_edge   = vec3(0.063, 0.071, 0.090); // #101217

	vec2 focus_uv = (UV - vec2(0.50, 0.44)) * vec2(1.10, 1.04);
	float d = length(focus_uv);
	float pool = smoothstep(0.94, 0.06, d);

	vec3 col = mix(mix(day_edge, day_center, pool), mix(night_edge, night_center, pool), night_blend);

	// 角色专属局内领地情绪氛围微光（左下个人病历舱与底部手牌扇形区柔和晕染）
	float left_aura = exp(-length((UV - vec2(0.12, 0.56)) * vec2(1.4, 0.9)) * 2.8);
	float hand_aura = exp(-length((UV - vec2(0.50, 0.96)) * vec2(0.9, 2.2)) * 2.6);
	float aura_mask = clamp(left_aura * 0.85 + hand_aura * 0.65, 0.0, 1.0);
	col = mix(col, mix(col, role_aura_color, mix(0.11, 0.20, night_blend)), aura_mask * role_aura_strength);

	// 40px 极细建筑坐标纸网格 + 200px 十字标尺线
	vec2 g40 = abs(fract(px / 40.0 - 0.5) - 0.5) / fwidth(px / 40.0);
	float l_minor = 1.0 - min(min(g40.x, g40.y), 1.0);
	vec2 g200 = abs(fract(px / 200.0 - 0.5) - 0.5) / fwidth(px / 200.0);
	float l_major = 1.0 - min(min(g200.x, g200.y), 1.0);

	vec3 grid_day = vec3(0.71, 0.75, 0.81);
	vec3 grid_night = vec3(0.22, 0.25, 0.32);
	vec3 gcol = mix(grid_day, grid_night, night_blend);

	col = mix(col, gcol, l_minor * mix(0.065, 0.05, night_blend));
	col = mix(col, gcol * 0.88, l_major * mix(0.13, 0.09, night_blend));

	// 极细哑光纸面漫反射纹理
	float grain = fract(sin(dot(floor(px), vec2(12.9898, 78.233))) * 43758.5453);
	col += (grain - 0.5) * 0.007;

	// 混乱警报边缘铁锈绯红脉冲
	float edge_ring = smoothstep(0.36, 0.94, length((UV - 0.5) * vec2(1.08, 1.08)));
	col = mix(col, vec3(0.72, 0.20, 0.26), edge_ring * chaos_pulse * 0.30);

	COLOR = vec4(col, 1.0);
}
