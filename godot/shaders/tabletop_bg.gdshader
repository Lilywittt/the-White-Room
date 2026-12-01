shader_type canvas_item;

// 《白屋 · 逃离圣心医院》冷瓷临床审阅台着色器
// 严格遵循 01_白屋前端视觉与美术设计规范：浅冷灰蓝医院建筑坐标纸 + 四周深沉压暗收束视线 + 22:00 熄灯午夜病房转场
uniform float night_blend : hint_range(0.0, 1.0) = 0.0;
uniform float chaos_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec2 viewport_px = vec2(1920.0, 1080.0);

void fragment() {
	vec2 px = UV * viewport_px;

	// 白昼：清冷柔和的圣心医院建筑坐标台面（中央亮净衬托深石板仪器，边缘压暗聚拢视觉重心）
	vec3 day_center = vec3(0.898, 0.929, 0.953);   // #e5edf3
	vec3 day_edge   = vec3(0.765, 0.816, 0.859);   // #c3d0db
	// 22:00 熄灯入夜：冷峻午夜病房暗蓝
	vec3 night_center = vec3(0.075, 0.137, 0.192); // #132331
	vec3 night_edge   = vec3(0.035, 0.067, 0.098); // #091119

	vec2 focus_uv = (UV - vec2(0.50, 0.44)) * vec2(1.12, 1.04);
	float d = length(focus_uv);
	float pool = smoothstep(0.92, 0.06, d);

	vec3 col = mix(mix(day_edge, day_center, pool), mix(night_edge, night_center, pool), night_blend);

	// 32px 细坐标格 + 160px 主测绘格（低对比度克制呈现）
	vec2 g32 = abs(fract(px / 32.0 - 0.5) - 0.5) / fwidth(px / 32.0);
	float l_minor = 1.0 - min(min(g32.x, g32.y), 1.0);
	vec2 g160 = abs(fract(px / 160.0 - 0.5) - 0.5) / fwidth(px / 160.0);
	float l_major = 1.0 - min(min(g160.x, g160.y), 1.0);

	vec3 grid_day = vec3(0.54, 0.65, 0.74);
	vec3 grid_night = vec3(0.18, 0.36, 0.48);
	vec3 gcol = mix(grid_day, grid_night, night_blend);

	col = mix(col, gcol, l_minor * mix(0.08, 0.06, night_blend));
	col = mix(col, gcol * 0.88, l_major * mix(0.15, 0.11, night_blend));

	// 细微棉浆与台面磨砂噪点
	float grain = fract(sin(dot(floor(px), vec2(12.9898, 78.233))) * 43758.5453);
	col += (grain - 0.5) * 0.009;

	// 混乱警报边缘红晕
	float edge_ring = smoothstep(0.36, 0.94, length((UV - 0.5) * vec2(1.08, 1.08)));
	col = mix(col, vec3(0.84, 0.16, 0.28), edge_ring * chaos_pulse * 0.28);

	COLOR = vec4(col, 1.0);
}
