shader_type spatial;
render_mode cull_back, depth_draw_opaque;

instance uniform vec4 albedo_color : source_color, instance_index(0) = vec4(1.0, 1.0, 1.0, 1.0);
instance uniform vec4 emission_tint : source_color, instance_index(1) = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform float emission_strength : instance_index(2) = 0.0;
instance uniform vec4 surface_params : instance_index(3) = vec4(0.0, 1.0, 0.25, 0.85);

uniform vec3 shadow_tint : source_color = vec3(0.54, 0.56, 0.66);
uniform float night_mix : hint_range(0.0, 1.0) = 0.0;
uniform float hatch_strength : hint_range(0.0, 0.3) = 0.08;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.13 + vec2(11.7, 5.3)) * 0.35;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float mat_type = surface_params.x;
	float scale_w = max(surface_params.y, 0.2);
	float wear = surface_params.z;
	float edge_ink = surface_params.w;

	vec3 an = abs(world_norm);
	vec2 tri_uv = world_pos.xz;
	if (an.x > an.y && an.x > an.z) {
		tri_uv = world_pos.zy;
	} else if (an.z > an.y && an.z >= an.x) {
		tri_uv = world_pos.xy;
	}
	tri_uv *= scale_w;

	vec3 col = albedo_color.rgb * COLOR.rgb;

	if (mat_type < 0.5) {
		// Béton brut BD : taches douces + micro-grain + fissures fines subtiles
		float stain = fbm2(tri_uv * 0.72);
		col *= mix(1.0 - wear * 0.14, 1.0 + wear * 0.05, stain);
		float crack_n = abs(fbm2(tri_uv * 2.8 + vec2(3.1, 7.4)) - 0.5);
		float crack = 1.0 - smoothstep(0.0, 0.012, crack_n);
		col = mix(col, col * 0.68, crack * wear * 0.36);
	} else if (mat_type < 1.5) {
		// Tôle ondulée (rideau métallique)
		float wave = sin(world_pos.y * 42.0 * scale_w);
		float trough = smoothstep(-0.2, -0.95, wave);
		float crest = smoothstep(0.35, 0.98, wave);
		col = mix(col, col * 0.38, trough * 0.72);
		col = mix(col, min(col * 1.22, vec3(0.94)), crest * 0.48);
	} else if (mat_type < 2.5) {
		// Bois / planches
		float grain = vnoise(vec2(tri_uv.x * 1.8, tri_uv.y * 9.5));
		float plank = 1.0 - smoothstep(0.0, 0.06, abs(fract(tri_uv.y * 1.4) - 0.5));
		col *= mix(0.88, 1.06, grain);
		col = mix(col, col * 0.48, plank * 0.58);
	} else if (mat_type < 3.5) {
		// Cuir / tissu mat
		float fold = fbm2(tri_uv * 1.6);
		col *= mix(0.92, 1.06, fold);
	} else if (mat_type < 4.5) {
		// Métal peint / carrelage
		float speck = vnoise(tri_uv * 3.5);
		col *= mix(0.95, 1.05, speck);
	}

	// Encre Ligne Claire sur les arêtes UV des faces architecturales
	if (edge_ink > 0.01) {
		vec2 uv_dist = min(UV, 1.0 - UV);
		vec2 fw = max(fwidth(UV), vec2(0.0005));
		vec2 edge_px = uv_dist / fw;
		float uv_line = 1.0 - smoothstep(0.75, 1.75, min(edge_px.x, edge_px.y));
		col = mix(col, vec3(0.06, 0.06, 0.08), uv_line * edge_ink);
	}

	vec3 base_col = mix(col, col * vec3(0.62, 0.68, 0.85), night_mix * 0.58);
	ALBEDO = base_col;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	EMISSION = emission_tint.rgb * emission_strength;
}

void light() {
	float lit = dot(NORMAL, LIGHT) * ATTENUATION;
	float band = smoothstep(0.0, 0.08, lit) * 0.52 + smoothstep(0.40, 0.48, lit) * 0.48;
	vec3 shade = mix(shadow_tint, vec3(1.0), band);
	float hatch = step(0.84, fract((FRAGCOORD.x + FRAGCOORD.y) * 0.16));
	float in_shadow = 1.0 - smoothstep(-0.04, 0.07, lit);
	shade *= 1.0 - hatch * in_shadow * hatch_strength;
	DIFFUSE_LIGHT += clamp(ALBEDO * LIGHT_COLOR * shade * 0.68, vec3(0.0), vec3(1.6));
}
