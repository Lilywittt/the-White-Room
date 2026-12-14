shader_type canvas_item;

// 临床圆角抗锯齿光学镂空遮罩着色器（支持主次双聚光窗口）
// 采用标准圆角矩形有符号距离场实现零拼缝平滑暗幕镂空

uniform vec2 viewport_size = vec2(1920.0, 1080.0);
uniform vec2 spot_pos = vec2(0.0);
uniform vec2 spot_size = vec2(0.0);
uniform vec2 spot2_pos = vec2(0.0);
uniform vec2 spot2_size = vec2(0.0);
uniform float corner_radius = 14.0;
uniform float feather = 2.0;
uniform vec4 dim_color : source_color = vec4(0.07, 0.09, 0.13, 0.42);

float rrect_sdf(vec2 px, vec2 pos, vec2 sz, float radius) {
	vec2 center = pos + sz * 0.5;
	vec2 half_sz = max(sz * 0.5, vec2(1.0));
	float r = clamp(radius, 0.0, min(half_sz.x, half_sz.y));
	vec2 q = abs(px - center) - (half_sz - vec2(r));
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	bool has1 = (spot_size.x >= 2.0 && spot_size.y >= 2.0);
	bool has2 = (spot2_size.x >= 2.0 && spot2_size.y >= 2.0);
	if (!has1 && !has2) {
		COLOR = dim_color;
	} else {
		vec2 px = UV * viewport_size;
		float d = 1e6;
		if (has1) {
			d = min(d, rrect_sdf(px, spot_pos, spot_size, corner_radius));
		}
		if (has2) {
			d = min(d, rrect_sdf(px, spot2_pos, spot2_size, corner_radius));
		}
		float mask_a = smoothstep(-1.0, feather, d);
		COLOR = vec4(dim_color.rgb, dim_color.a * mask_a);
	}
}
