shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 edge_color : source_color;
uniform vec4 core_color : source_color;
uniform float core_emission = 1.0;

void fragment() {
	// UV.x runs across the ribbon, so both faces share the same bright center.
	float core = 1.0 - smoothstep(0.16, 0.30, abs(UV.x - 0.5));
	// Forward Mobile takes the final color of an unshaded material from ALBEDO.
	vec3 radiance = core_color.rgb * core_emission * core * core;
	ALBEDO = mix(edge_color.rgb, core_color.rgb, core) + radiance;
}
