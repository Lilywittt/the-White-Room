shader_type canvas_item;
render_mode blend_mix;

// 圣心医院厚卡纸微光与冷瓷纸纹着色器
// 挂载于卡牌顶层覆盖层，基于整卡 0..1 UV 实现圆角裁剪、纸张微纹理与鼠标斜向掠光

uniform vec2 pointer_uv = vec2(0.5, 0.5);
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float foil_intensity : hint_range(0.0, 1.0) = 0.35;
uniform vec4 tint_color : source_color = vec4(0.18, 0.76, 0.73, 1.0);
uniform vec2 card_size = vec2(188.0, 268.0);
uniform float corner_radius = 10.0;
uniform float time_sec = 0.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

float paper_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 px = UV * card_size;
	vec2 half_sz = card_size * 0.5;
	float dist = sd_rounded_box(px - half_sz, half_sz - vec2(0.5), corner_radius);
	float mask = 1.0 - smoothstep(-0.6, 0.6, dist);

	// 1. 冷瓷棉浆卡纸极细微颗粒质感
	float grain = (paper_hash(floor(px * 0.85)) - 0.5) * 0.022;

	// 2. 鼠标驱动的斜向纸面高光带（主光带 + 副细锐光丝）
	vec2 sweep_dir = normalize(vec2(0.76, 0.65));
	float sweep_coord = dot(UV - pointer_uv, sweep_dir);
	float idle_drift = sin(time_sec * 1.15) * 0.08 * (1.0 - hover_amount);
	float band_main = exp(-pow((sweep_coord + idle_drift) * 4.6, 2.0));
	float band_sharp = exp(-pow((sweep_coord - 0.055 + idle_drift) * 14.0, 2.0));

	// 3. 指尖局部柔光聚光圈
	float aspect = card_size.y / max(card_size.x, 1.0);
	vec2 delta_uv = (UV - pointer_uv) * vec2(1.0, aspect);
	float spot = exp(-dot(delta_uv, delta_uv) * 3.8);

	// 4. 卡牌边缘内斜面微光折射
	float rim = smoothstep(-5.0, -0.8, dist) * (1.0 - smoothstep(-0.8, 0.5, dist));

	float active_sheen = hover_amount * foil_intensity;
	float sheen_alpha = (band_main * 0.16 + band_sharp * 0.22 + spot * 0.10) * active_sheen;
	sheen_alpha += band_main * 0.025 * foil_intensity * (1.0 - hover_amount);

	vec3 sheen_rgb = mix(vec3(1.0), tint_color.rgb, 0.38 + 0.24 * band_sharp);
	sheen_rgb += tint_color.rgb * rim * active_sheen * 0.35;

	float final_alpha = clamp(sheen_alpha + rim * active_sheen * 0.14 + max(grain, 0.0), 0.0, 0.42) * mask;
	COLOR = vec4(sheen_rgb, final_alpha);
}
