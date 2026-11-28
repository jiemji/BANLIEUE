shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

instance uniform vec4 fill_color : source_color = vec4(0.24, 0.68, 0.98, 0.22);
instance uniform vec4 border_color : source_color = vec4(0.42, 0.88, 1.0, 0.78);
instance uniform float border_width = 0.055;

void fragment() {
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float is_border = 1.0 - step(border_width, edge);
	vec4 col = mix(fill_color, border_color, is_border);
	ALBEDO = col.rgb;
	ALPHA = col.a;
}
