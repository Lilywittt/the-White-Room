shader_type canvas_item;
render_mode blend_mix;

// 圣心医院高精度卡牌掠光着色器（v2.1 零文字雾化版）
// 静止态 100% 透明不遮挡任何笔画对比度，悬停时仅在插画区与外框斜面产生细腻流光

uniform vec2 pointer_uv = vec2(0.5, 0.5);
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float foil_intensity : hint_range(0.0, 1.0) = 0.32;
uniform vec4 tint_color : source_color = vec4(0.22, 0.56, 0.78, 1.0);
uniform vec2 card_size = vec2(204.0, 292.0);
uniform float corner_radius = 11.0;
uniform float time_sec = 0.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

void fragment() {
	if (hover_amount <= 0.005) {
		COLOR = vec4(0.0);
	} else {
		vec2 px = UV * card_size;
		vec2 half_sz = card_size * 0.5;
		float dist = sd_rounded_box(px - half_sz, half_sz - vec2(0.5), corner_radius);
		float mask = 1.0 - smoothstep(-0.6, 0.6, dist);

		// 仅允许在插画视窗（上半部）与外边缘斜面产生掠光，下半部规则正文区严格保持零雾化高对比
		float art_zone = 1.0 - smoothstep(0.40, 0.48, UV.y);
		float rim = smoothstep(-4.5, -0.8, dist) * (1.0 - smoothstep(-0.8, 0.5, dist));
		float allowed = clamp(art_zone + rim, 0.0, 1.0);

		vec2 sweep_dir = normalize(vec2(0.76, 0.65));
		float sweep_coord = dot(UV - pointer_uv, sweep_dir);
		float band_main = exp(-pow(sweep_coord * 5.2, 2.0));
		float band_sharp = exp(-pow((sweep_coord - 0.045) * 16.0, 2.0));

		float active_sheen = hover_amount * foil_intensity;
		float sheen_alpha = (band_main * 0.14 + band_sharp * 0.20) * active_sheen * art_zone;
		sheen_alpha += rim * active_sheen * 0.22;

		vec3 sheen_rgb = mix(vec3(1.0), tint_color.rgb, 0.42);
		COLOR = vec4(sheen_rgb, clamp(sheen_alpha, 0.0, 0.36) * mask * allowed);
	}
}
