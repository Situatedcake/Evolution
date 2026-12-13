shader_type canvas_item;
render_mode unshaded;

uniform float rays_enabled = 1.0;
uniform float shimmer_enabled = 1.0;

void fragment() {
	vec2 p = UV - 0.5;
	float t = TIME * 0.13;
	float bands = 0.5 + 0.5 * cos(23.0 * (p.x + p.y * 0.48) + sin(t + p.y));
	float beams = bands * bands * bands * (1.0 - UV.y);
	float ripple = 0.5 + 0.5 * sin(p.x * 20.0 + p.y * 11.0 + sin(p.y * 12.0 - t) * 1.6);
	vec2 spot_offset = p - vec2(sin(t) * 0.19, -0.24);
	float spot = exp(-12.0 * dot(spot_offset, spot_offset));
	COLOR = vec4(vec3(0.31, 0.65, 0.69), rays_enabled * (0.065 * beams + 0.04 * spot) + shimmer_enabled * 0.017 * ripple);
}
