shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float edge = smoothstep(0.34, 0.71, length(UV - 0.5));
	COLOR = vec4(0.025, 0.069, 0.10, edge * 0.42);
}
