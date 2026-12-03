shader_type canvas_item;
render_mode unshaded;

// Мягкие изменения рассеянного света в координатах воды.
void fragment() {
	vec3 water = texture(TEXTURE, UV).rgb;
	vec2 p = UV * 146.0;
	float broad = sin(p.x + sin(p.y * 1.4)) * cos(p.y * 0.8 - p.x * 0.32);
	float fine = sin(p.y * 8.0 + sin(p.x * 5.0) + broad * 3.0);
	float light = 0.95 + 0.085 * broad + 0.015 * fine;
	COLOR = vec4(water * vec3(light, light, 0.97 + light * 0.03), 1.0);
}
