shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, unshaded;

uniform sampler2D sprite_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 xray_color : source_color = vec4(0.24, 0.88, 1.0, 0.86);
uniform float depth_bias = 0.06;
uniform vec2 render_size = vec2(80.0, 162.0);
uniform float flip_h = 0.0;

void fragment() {
	vec2 uv = UV;
	if (flip_h > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float a = texture(sprite_tex, uv).a;
	if (a < 0.15) {
		discard;
	}

	float raw_depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float scene_ndc_z = raw_depth * 2.0 - 1.0;
	float frag_ndc_z = FRAGCOORD.z * 2.0 - 1.0;
#else
	float scene_ndc_z = raw_depth;
	float frag_ndc_z = FRAGCOORD.z;
#endif
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_ndc_z, 1.0);
	scene_view.xyz /= max(abs(scene_view.w), 0.0001) * sign(scene_view.w);
	vec4 frag_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, frag_ndc_z, 1.0);
	frag_view.xyz /= max(abs(frag_view.w), 0.0001) * sign(frag_view.w);

	float occluded_dist = scene_view.z - frag_view.z;
	if (occluded_dist < depth_bias) {
		discard;
	}

	vec2 px = 3.0 / max(render_size, vec2(1.0));
	float min_nb = 1.0;
	min_nb = min(min_nb, texture(sprite_tex, uv + vec2(px.x, 0.0)).a);
	min_nb = min(min_nb, texture(sprite_tex, uv - vec2(px.x, 0.0)).a);
	min_nb = min(min_nb, texture(sprite_tex, uv + vec2(0.0, px.y)).a);
	min_nb = min(min_nb, texture(sprite_tex, uv - vec2(0.0, px.y)).a);
	float rim = clamp(1.0 - min_nb * 1.4, 0.0, 1.0);
	float stripe = step(0.42, fract((FRAGCOORD.x - FRAGCOORD.y) * 0.16));

	ALBEDO = mix(xray_color.rgb * 0.90, vec3(0.95, 0.99, 1.0), rim * 0.65);
	ALPHA = clamp(xray_color.a * (0.42 + 0.58 * rim) * (0.76 + 0.24 * stripe), 0.0, 0.92);
}
