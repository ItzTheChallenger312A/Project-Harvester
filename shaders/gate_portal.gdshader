shader_type canvas_item;

uniform bool gate_open = false;
uniform vec4 portal_color : source_color = vec4(0.36, 0.82, 1.0, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float wave = 0.5 + 0.5 * sin(UV.y * 14.0 - TIME * (gate_open ? 6.0 : 1.5));
	vec3 target_col = gate_open ? portal_color.rgb : vec3(0.75, 0.25, 0.25);
	vec3 out_rgb = mix(tex.rgb, target_col, gate_open ? (0.35 + 0.35 * wave) : 0.45);
	COLOR = vec4(out_rgb, tex.a);
}
