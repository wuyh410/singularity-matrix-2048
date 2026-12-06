shader_type canvas_item;

// Retain the painted sky and soften the luminance behind the HUD.
void fragment() {
	vec3 paint = texture(TEXTURE, UV).rgb;
	float edge = smoothstep(0.25, 0.80, distance(UV, vec2(0.5)));
	COLOR = vec4(mix(paint, vec3(0.085, 0.072, 0.092), 0.27 + 0.23 * edge), 1.0);
}
