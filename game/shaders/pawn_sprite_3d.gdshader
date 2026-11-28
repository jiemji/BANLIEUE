shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D sprite_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 outline_color : source_color = vec4(0.06, 0.06, 0.08, 1.0);
uniform float outline_px = 2.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 render_size = vec2(80.0, 162.0);
uniform float flip_h = 0.0;

void fragment() {
	vec2 uv = UV;
	if (flip_h > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	vec2 px = outline_px / max(render_size, vec2(1.0));
	vec4 tex = texture(sprite_tex, uv);
	float a = tex.a;

	float neighbor = 0.0;
	neighbor = max(neighbor, texture(sprite_tex, uv + vec2(px.x, 0.0)).a);
	neighbor = max(neighbor, texture(sprite_tex, uv - vec2(px.x, 0.0)).a);
	neighbor = max(neighbor, texture(sprite_tex, uv + vec2(0.0, px.y)).a);
	neighbor = max(neighbor, texture(sprite_tex, uv - vec2(0.0, px.y)).a);
	neighbor = max(neighbor, texture(sprite_tex, uv + vec2(px.x, px.y) * 0.7071).a);
	neighbor = max(neighbor, texture(sprite_tex, uv + vec2(-px.x, px.y) * 0.7071).a);
	neighbor = max(neighbor, texture(sprite_tex, uv + vec2(px.x, -px.y) * 0.7071).a);
	neighbor = max(neighbor, texture(sprite_tex, uv + vec2(-px.x, -px.y) * 0.7071).a);

	float outline_alpha = clamp(neighbor - a, 0.0, 1.0) * outline_color.a;
	if (a < 0.02 && outline_alpha < 0.02) {
		discard;
	}

	vec3 body_rgb = tex.rgb * tint_color.rgb;
	vec3 out_rgb = mix(outline_color.rgb, body_rgb, clamp(a * 1.15, 0.0, 1.0));
	float out_a = max(a * tint_color.a, outline_alpha);
	ALBEDO = out_rgb;
	ALPHA = out_a;
}
