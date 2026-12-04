shader_type canvas_item;
// v2.1 Tile Material Shader: Metallic Energy Gradient, Specular Sweep, Tier Glow, Special Modes & Merge Flash

uniform vec4 base_color : source_color = vec4(0.24, 0.08, 0.10, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.30, 0.31, 1.0);
uniform float tier_level : hint_range(0.0, 2.0) = 0.0; // 0=matte 2/4, 1=glow 8-32, 2=gold shimmer 64+
uniform float special_mode : hint_range(0.0, 4.0) = 0.0; // 0=normal, 1=holo, 2=prism, 3=antimatter, 4=aegis
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float corner_radius : hint_range(0.0, 0.3) = 0.14;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void fragment() {
	vec2 uv = UV;
	vec2 p = uv - vec2(0.5);
	float d = sd_round_box(p, vec2(0.5), corner_radius);
	if (d > 0.0) {
		discard;
	}

	// Diagonal metallic base gradient
	float diag = clamp(uv.x * 0.55 + uv.y * 0.45, 0.0, 1.0);
	vec3 col = mix(base_color.rgb * 1.28, base_color.rgb * 0.72, diag);

	// Soft inner radial energy core
	float center_dist = length(p);
	float inner_glow = smoothstep(0.62, 0.05, center_dist);

	if (tier_level >= 0.5 && tier_level < 1.5) {
		float pulse = 0.78 + 0.22 * sin(TIME * 3.0);
		col += accent_color.rgb * inner_glow * 0.26 * pulse;
	} else if (tier_level >= 1.5) {
		float pulse = 0.75 + 0.25 * sin(TIME * 4.2);
		col += accent_color.rgb * inner_glow * 0.38 * pulse;
		// Diagonal molten shimmer sweep
		float sweep_pos = fract(TIME * 0.55) * 2.4 - 0.7;
		float sweep = smoothstep(0.18, 0.0, abs((uv.x + uv.y) * 0.5 - sweep_pos));
		col += vec3(1.0, 0.92, 0.55) * sweep * 0.32;
	}

	// Special tile visual overrides
	if (special_mode > 0.5 && special_mode < 1.5) {
		// Holo scanlines
		float scan = 0.5 + 0.5 * sin(uv.y * 64.0 + TIME * 6.0);
		col += vec3(0.0, 0.85, 1.0) * scan * 0.16;
	} else if (special_mode >= 1.5 && special_mode < 2.5) {
		// Prism iridescent refraction
		float ang = uv.x * 3.5 + uv.y * 2.5 + TIME * 1.8;
		vec3 rainbow = 0.5 + 0.5 * cos(ang + vec3(0.0, 2.094, 4.188));
		col = mix(col, rainbow * 0.65, 0.48);
	} else if (special_mode >= 2.5 && special_mode < 3.5) {
		// Antimatter swirling void vortex
		float ang = atan(p.y, p.x);
		float swirl = sin(ang * 3.0 - center_dist * 16.0 + TIME * 4.5);
		col += vec3(0.66, 0.33, 0.97) * (0.25 + 0.20 * swirl) * inner_glow;
	} else if (special_mode >= 3.5) {
		// Aegis dual red/cyan split aura with gold rim
		vec3 dual = mix(vec3(1.0, 0.30, 0.31), vec3(0.0, 0.90, 1.0), smoothstep(0.25, 0.75, uv.x));
		col = mix(col, dual * 0.42, 0.42);
	}

	// Crisp specular top-left bevel highlight + outer rim
	float rim = smoothstep(-0.085, -0.008, d);
	float rim_strength = (tier_level >= 1.5) ? 0.85 : (tier_level >= 0.5 ? 0.62 : 0.36);
	col = mix(col, accent_color.rgb, rim * rim_strength);

	float top_shine = smoothstep(0.22, 0.0, uv.y) * 0.14;
	col += vec3(1.0) * top_shine;

	// Merge hit flash
	col = mix(col, vec3(1.0, 0.98, 0.92), flash_amount);

	float edge_aa = smoothstep(0.0, -0.015, d);
	COLOR = vec4(col, base_color.a * edge_aa);
}
