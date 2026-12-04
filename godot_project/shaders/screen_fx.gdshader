shader_type canvas_item;
// Full-screen post-FX: Supernova radial shockwave + chromatic aberration + danger crimson vignette

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec2 shock_center = vec2(0.5, 0.5);
uniform float shock_time : hint_range(0.0, 1.0) = 0.0;
uniform float shock_strength : hint_range(0.0, 0.12) = 0.0;
uniform float danger_vignette : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - shock_center;
	float dist = length(dir);

	vec2 sample_uv = uv;
	float ca_offset = 0.0;

	if (shock_strength > 0.0005 && shock_time > 0.0 && shock_time < 1.0) {
		float wave_radius = shock_time * 1.15;
		float band = exp(-pow((dist - wave_radius) * 14.0, 2.0));
		float fade = 1.0 - shock_time;
		vec2 push = normalize(dir + vec2(0.0001)) * band * shock_strength * fade;
		sample_uv = clamp(uv - push, vec2(0.001), vec2(0.999));
		ca_offset = band * 0.012 * fade;
	}

	vec3 col;
	if (ca_offset > 0.0002) {
		col.r = texture(screen_texture, clamp(sample_uv + vec2(ca_offset, 0.0), vec2(0.001), vec2(0.999))).r;
		col.g = texture(screen_texture, sample_uv).g;
		col.b = texture(screen_texture, clamp(sample_uv - vec2(ca_offset, 0.0), vec2(0.001), vec2(0.999))).b;
	} else {
		col = texture(screen_texture, sample_uv).rgb;
	}

	// Pulsing crimson edge vignette when enemy attack will break player shield next turn
	if (danger_vignette > 0.01) {
		float edge = smoothstep(0.38, 0.85, length((uv - vec2(0.5)) * vec2(1.15, 1.0)));
		float pulse = 0.65 + 0.35 * sin(TIME * 6.5);
		col = mix(col, vec3(0.95, 0.12, 0.18), edge * danger_vignette * 0.42 * pulse);
	}

	COLOR = vec4(col, 1.0);
}
