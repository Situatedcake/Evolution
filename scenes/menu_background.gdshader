
shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(
    0.0, 0.55, 0.49, 1.0
);

uniform vec4 middle_color : source_color = vec4(
    0.02, 0.20, 0.29, 1.0
);

uniform vec4 bottom_color : source_color = vec4(
    0.008, 0.012, 0.065, 1.0
);

void fragment() {
    vec2 uv = UV;

    vec2 light_position = vec2(0.5, -0.15);

    float distance_to_light = distance(
        uv, light_position
    );

    float glow = 1.0 - smoothstep(
        0.0, 1.1, distance_to_light
    );

    vec3 color = mix(
        bottom_color.rgb,
        middle_color.rgb,
        glow
    );

    color = mix(
        color,
        top_color.rgb,
        pow(glow, 3.0)
    );

    COLOR = vec4(color, 1.0);
}
