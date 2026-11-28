shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

uniform float outline_width : hint_range(0.005, 0.12) = 0.024;
uniform vec4 outline_color : source_color = vec4(0.05, 0.05, 0.07, 1.0);

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
