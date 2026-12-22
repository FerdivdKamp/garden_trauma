shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 halo_color : source_color = vec4(0.10, 0.53, 1.0, 0.36);

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float falloff = 1.0 - smoothstep(0.0, 1.0, across);
	ALBEDO = halo_color.rgb;
	ALPHA = halo_color.a * falloff * falloff;
}
