shader_type canvas_item;
render_mode blend_mix;

// 圣心医院高精度卡牌掠光与新摸冷青银微光着色器（v2.2 零文字雾化版）
// 下半部规则正文区严格保持零雾化高对比，仅在插画区与外边缘斜面产生细腻流光与顶缘受光感

uniform vec2 pointer_uv = vec2(0.5, 0.5);
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float elevation : hint_range(0.0, 1.0) = 0.0;
uniform float newly_drawn : hint_range(0.0, 1.0) = 0.0;
uniform float foil_intensity : hint_range(0.0, 1.0) = 0.32;
uniform vec4 tint_color : source_color = vec4(0.22, 0.56, 0.78, 1.0);
uniform vec2 card_size = vec2(188.0, 268.0);
uniform float corner_radius = 10.0;
uniform float time_sec = 0.0;

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

void fragment() {
	float lift = max(hover_amount, elevation);
	if (lift <= 0.005 && newly_drawn <= 0.005) {
		COLOR = vec4(0.0);
	} else {
		vec2 px = UV * card_size;
		vec2 half_sz = card_size * 0.5;
		float dist = sd_rounded_box(px - half_sz, half_sz - vec2(0.5), corner_radius);
		float mask = 1.0 - smoothstep(-0.6, 0.6, dist);

		// 仅允许在插画视窗（上半部）与外边缘斜面产生掠光，下半部规则正文区严格保持零雾化高对比
		float art_zone = 1.0 - smoothstep(0.40, 0.48, UV.y);
		float rim = smoothstep(-4.5, -0.8, dist) * (1.0 - smoothstep(-0.8, 0.5, dist));
		float top_bevel = (1.0 - smoothstep(0.5, 2.4, px.y)) * rim;
		float allowed = clamp(art_zone + rim, 0.0, 1.0);

		vec2 sweep_dir = normalize(vec2(0.76, 0.65));
		float sweep_coord = dot(UV - pointer_uv, sweep_dir);
		float band_main = exp(-pow(sweep_coord * 5.2, 2.0));
		float band_sharp = exp(-pow((sweep_coord - 0.045) * 16.0, 2.0));

		float active_sheen = lift * foil_intensity;
		float sheen_alpha = (band_main * 0.14 + band_sharp * 0.20) * active_sheen * art_zone;
		sheen_alpha += rim * active_sheen * 0.22 + top_bevel * lift * 0.10;
		vec3 out_rgb = mix(vec3(1.0), tint_color.rgb, 0.42);

		if (newly_drawn > 0.005) {
			float cycle = fract(time_sec * 0.42);
			float nd_pos = mix(-0.85, 1.85, cycle);
			float nd_coord = dot(UV, normalize(vec2(0.80, 0.60))) - nd_pos;
			float nd_band = exp(-pow(nd_coord * 9.5, 2.0));
			float nd_pulse = 0.5 + 0.5 * sin(time_sec * 3.4);
			float nd_alpha = (nd_band * 0.20 * art_zone + rim * (0.12 + 0.10 * nd_pulse)) * newly_drawn;
			vec3 cyan_silver = vec3(0.22, 0.80, 0.90);
			out_rgb = mix(out_rgb, mix(vec3(0.94, 0.99, 1.0), cyan_silver, 0.52), clamp(newly_drawn * 0.72, 0.0, 1.0));
			sheen_alpha += nd_alpha;
		}

		COLOR = vec4(out_rgb, clamp(sheen_alpha, 0.0, 0.38) * mask * allowed);
	}
}
