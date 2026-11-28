shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D sprite_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float shadow_alpha = 0.42;
uniform float flip_h = 0.0;

void fragment() {
	vec2 uv = UV;
	if (flip_h > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float a = texture(sprite_tex, uv).a;
	if (a < 0.05) {
		discard;
	}
	ALBEDO = vec3(0.02, 0.02, 0.04);
	ALPHA = a * shadow_alpha;
}
