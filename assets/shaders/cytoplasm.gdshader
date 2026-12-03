
shader_type canvas_item;

uniform vec4 center_color : source_color =
	vec4(0.58, 0.73, 0.47, 0.85);

uniform vec4 edge_color : source_color =
	vec4(0.18, 0.39, 0.30, 0.65);

uniform float cell_radius = 58.0;

varying vec2 local_position;


void vertex() {
	local_position = VERTEX;
}


void fragment() {
	float radial_distance = length(local_position)
		/ cell_radius;

	float gradient = smoothstep(
		0.0,
		1.0,
		radial_distance
	);

	vec4 cell_color = mix(
		center_color,
		edge_color,
		gradient
	);

	float pulse = sin(TIME * 0.8) * 0.025;

	cell_color.rgb += vec3(pulse);

	COLOR = cell_color;
}
