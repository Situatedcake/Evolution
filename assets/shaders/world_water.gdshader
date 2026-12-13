shader_type canvas_item;
render_mode unshaded;

uniform float texture_strength = 1.0;

void fragment() {
	vec3 biome = texture(TEXTURE, UV).rgb;
	vec2 p = UV * 98.0;
	float weave = sin(p.x + sin(p.y * 1.4)) * cos(p.y * 0.8 - p.x * 0.32);
	float ripple = sin(p.y * 4.0 + sin(p.x * 2.5) + weave * 2.0);
	COLOR = vec4(biome * mix(1.0, 0.97 + 0.045 * weave + 0.012 * ripple, texture_strength), 1.0);
}
