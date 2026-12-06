shader_type canvas_item;

// 临床圆角抗锯齿光学镂空遮罩着色器
// 采用标准圆角矩形有符号距离场实现零拼缝平滑暗幕镂空

uniform vec2 viewport_size = vec2(1920.0, 1080.0);
uniform vec2 spot_pos = vec2(0.0);
uniform vec2 spot_size = vec2(0.0);
uniform float corner_radius = 14.0;
uniform float feather = 2.0;
uniform vec4 dim_color : source_color = vec4(0.07, 0.09, 0.13, 0.42);

void fragment() {
	if (spot_size.x < 2.0 || spot_size.y < 2.0) {
		COLOR = dim_color;
	} else {
		vec2 px = UV * viewport_size;
		vec2 spot_center = spot_pos + spot_size * 0.5;
		vec2 half_sz = max(spot_size * 0.5, vec2(1.0));
		float r = clamp(corner_radius, 0.0, min(half_sz.x, half_sz.y));
		vec2 q = abs(px - spot_center) - (half_sz - vec2(r));
		float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
		float mask_a = smoothstep(-1.0, feather, d);
		COLOR = vec4(dim_color.rgb, dim_color.a * mask_a);
	}
}
