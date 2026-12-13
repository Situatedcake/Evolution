shader_type canvas_item;

// Local-space shading for the dynamic preview, not the population atlas.
uniform vec4 center_color : source_color = vec4(0.58, 0.73, 0.47, 0.85);
uniform vec4 edge_color : source_color = vec4(0.18, 0.39, 0.30, 0.65);
uniform float cell_radius = 50.0;
uniform float animation_time = 0.0;
uniform float texture_strength : hint_range(0.0, 0.3) = 0.10;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;
uniform float flow_speed : hint_range(0.0, 1.0) = 0.12;
uniform float light_strength : hint_range(0.0, 0.5) = 0.20;
uniform vec2 light_direction = vec2(-0.45, -0.55);

varying vec2 local_position;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float smooth_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
    local_position = VERTEX;
}

void fragment() {
    vec2 p = local_position / max(cell_radius, 0.001);
    float t = animation_time * flow_speed;
    float radial = length(p);
    float gradient = smoothstep(0.10, 1.20, radial);
    vec4 body = mix(center_color, edge_color, gradient);

    // Broad, slowly drifting density variations. No screen sampling.
    vec2 flow = vec2(t * 0.65, -t * 0.38);
    float broad = smooth_noise(p * 3.5 + flow);
    float fine = smooth_noise(p * 9.0 - flow * 0.7 + vec2(8.7, 4.1));
    float density = (broad * 0.7 + fine * 0.3 - 0.5) * 2.0;
    // Fine-grained structure in local coordinates stays attached to the cell.
    float grain = smooth_noise(p * 38.0 + flow * 0.25 + vec2(17.2, 9.5)) - 0.5;
    float light = exp(-2.2 * dot(p - light_direction * 0.58, p - light_direction * 0.58));
    float shadow = smoothstep(0.25, 1.25, length(p + light_direction * 0.30));

    vec3 rgb = body.rgb;
    rgb += vec3(0.82, 1.0, 0.75) * (density * texture_strength + grain * grain_strength);
    rgb += vec3(0.75, 0.95, 0.78) * light * light_strength;
    rgb *= 1.0 - shadow * 0.14;
    float alpha = clamp(body.a + density * texture_strength * 0.18, 0.0, 1.0);
    COLOR = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), alpha);
}
