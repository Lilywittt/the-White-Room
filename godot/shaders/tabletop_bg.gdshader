shader_type canvas_item;

uniform float night_blend : hint_range(0.0, 1.0) = 0.0;
uniform float chaos_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec2 viewport_size = vec2(1920.0, 1080.0);

void fragment() {
	vec2 px = UV * viewport_size;
	vec2 centered = (UV - vec2(0.5, 0.46)) * vec2(viewport_size.x / viewport_size.y, 1.0);
	float dist = length(centered);

	// 白昼圣心医院冷瓷测绘桌面 vs 22:00 熄灯深石板监护仪夜景
	vec3 day_center = vec3(0.925, 0.949, 0.968);
	vec3 day_edge = vec3(0.776, 0.827, 0.871);
	vec3 day_col = mix(day_center, day_edge, smoothstep(0.12, 0.98, dist));

	vec3 night_center = vec3(0.082, 0.141, 0.192);
	vec3 night_edge = vec3(0.039, 0.071, 0.102);
	vec3 night_col = mix(night_center, night_edge, smoothstep(0.08, 0.95, dist));

	vec3 base = mix(day_col, night_col, night_blend);

	// 32px 细建筑坐标网格 + 160px 主测绘线
	vec2 g32 = abs(fract(px / 32.0 - 0.5) - 0.5) / fwidth(px / 32.0);
	float line32 = 1.0 - min(min(g32.x, g32.y), 1.0);

	vec2 g160 = abs(fract(px / 160.0 - 0.5) - 0.5) / fwidth(px / 160.0);
	float line160 = 1.0 - min(min(g160.x, g160.y), 1.0);

	vec3 day_grid_col = vec3(0.60, 0.69, 0.76);
	vec3 night_grid_col = vec3(0.14, 0.48, 0.56);
	vec3 grid_col = mix(day_grid_col, night_grid_col, night_blend);

	float grid_alpha = line32 * mix(0.16, 0.12, night_blend) + line160 * mix(0.28, 0.24, night_blend);
	base = mix(base, grid_col, clamp(grid_alpha, 0.0, 0.45));

	// 顶部病房冷白日光灯漫射光斑（入夜转为微弱青色监护仪呼吸）
	float lamp = exp(-length((UV - vec2(0.5, 0.24)) * vec2(1.1, 1.8)) * 2.4);
	base += mix(vec3(0.035, 0.042, 0.048), vec3(0.02, 0.08, 0.10), night_blend) * lamp;

	// 夜间微弱扫描线质感
	if (night_blend > 0.01) {
		float scan = sin(px.y * 1.5 + TIME * 3.0) * 0.5 + 0.5;
		base -= vec3(0.012) * scan * night_blend;
	}

	// 混乱/红牌推进时的走廊警戒绯红边缘脉冲
	if (chaos_pulse > 0.005) {
		float edge_ring = smoothstep(0.32, 0.92, dist);
		base = mix(base, vec3(0.76, 0.14, 0.24), edge_ring * chaos_pulse * 0.42);
	}

	COLOR = vec4(base, 1.0);
}
