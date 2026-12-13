shader_type canvas_item;
render_mode unshaded;

uniform vec4 top_color : source_color = vec4(0.157, 0.361, 0.424, 1.0);
uniform vec4 middle_color : source_color = vec4(0.086, 0.239, 0.302, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.035, 0.122, 0.176, 1.0);
uniform vec4 border_color : source_color = vec4(0.510, 0.710, 0.769, 1.0);
uniform float opacity : hint_range(0, 1) = 0.96;
uniform float corner_radius = 12.0;
uniform float border_intensity : hint_range(0, 1) = 0.72;
uniform float top_highlight : hint_range(0, 1) = 0.12;
uniform float bottom_highlight : hint_range(0, 1) = 0.15;
uniform float glow : hint_range(0, 1) = 0.06;
uniform vec2 panel_size = vec2(100.0);

void fragment() {
	vec2 half_size = panel_size * 0.5;
	float radius = min(corner_radius, min(half_size.x, half_size.y));
	vec2 edge = abs((UV - 0.5) * panel_size) - half_size + radius;
	float distance_to_edge = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0) - radius;
	float aa = max(fwidth(distance_to_edge), 0.65);
	float coverage = 1.0 - smoothstep(-aa, 0.0, distance_to_edge);
	float border = smoothstep(-2.0, -0.5, distance_to_edge) * border_intensity;
	vec3 tint = mix(top_color.rgb, middle_color.rgb, smoothstep(0.0, 0.55, UV.y));
	tint = mix(tint, bottom_color.rgb, smoothstep(0.3, 1.0, UV.y));
	float sheen = top_highlight * exp(-UV.y * 16.0) + bottom_highlight * exp((UV.y - 1.0) * 28.0);
	tint = mix(tint, border_color.rgb, clamp(border + sheen + glow * exp(min(0.0, distance_to_edge) * 0.16), 0.0, 1.0));
	COLOR = vec4(tint, opacity * coverage) * COLOR;
}
