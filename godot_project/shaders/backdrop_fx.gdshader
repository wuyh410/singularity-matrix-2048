shader_type canvas_item;
// Subtle cyberpunk scanlines, vignette darkening & breathing ambient pulse for bg_singularity.png

uniform float darken : hint_range(0.0, 1.0) = 0.42;
uniform float scanline_alpha : hint_range(0.0, 0.3) = 0.08;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb * (1.0 - darken);

	// Subtle horizontal cyber scanlines
	float scan = sin(UV.y * 420.0 + TIME * 1.4) * 0.5 + 0.5;
	col *= (1.0 - scanline_alpha * scan);

	// Soft center darkening so 5x5 board & text stay ultra legible
	float center_mask = smoothstep(0.75, 0.15, length(UV - vec2(0.5, 0.55)));
	col *= mix(1.0, 0.72, center_mask);

	// Faint breathing cyan/red ambient rim
	float breath = 0.5 + 0.5 * sin(TIME * 1.2);
	col += vec3(0.0, 0.04, 0.06) * (1.0 - UV.x) * breath;
	col += vec3(0.05, 0.01, 0.02) * UV.x * (1.0 - breath);

	COLOR = vec4(col, 1.0);
}
