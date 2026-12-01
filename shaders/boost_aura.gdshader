shader_type canvas_item;

uniform vec4 boost_color : source_color = vec4(0.36, 0.78, 0.98, 1.0);
uniform float boost_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float gx = abs(fract(UV.x * 6.0 + TIME * 0.65) - 0.5);
	float gy = abs(fract(UV.y * 6.0 - TIME * 0.45) - 0.5);
	float diamond = smoothstep(0.38, 0.50, gx + gy);
	vec3 boosted = mix(tex.rgb, boost_color.rgb, boost_intensity * (0.22 + 0.45 * diamond));
	vec3 flashed = mix(boosted, vec3(1.0, 0.95, 0.8), flash_amount);
	COLOR = vec4(flashed, tex.a);
}
