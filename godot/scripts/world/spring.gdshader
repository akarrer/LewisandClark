shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// A spring: clear blue, darker where it is deep, heaving up in the middle.
#include "res://scripts/world/cloud_shadow.gdshaderinc"
global uniform float night_amount;
varying vec3 v_world;

void vertex() {
	float r = length(UV - 0.5) * 2.0;
	VERTEX.y += 0.10 * exp(-r * r * 9.0) * (1.0 + 0.5 * sin(TIME * 3.1)) + 0.012 * sin(TIME * 2.3 + r * 14.0);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float ripples = 0.5 + 0.5 * sin(r * 30.0 - TIME * 4.0 + 1.5 * sin(atan(p.y, p.x) * 3.0 + TIME));
	vec3 c = mix(vec3(0.02, 0.20, 0.34), vec3(0.16, 0.52, 0.58), smoothstep(0.1, 0.95, r));
	c += vec3(0.30, 0.34, 0.34) * ripples * ripples * exp(-r * r * 7.0);
	c += 0.035 * ripples;
	ALBEDO = c * cloud_light(v_world) * mix(1.0, 0.7, smoothstep(0.55, 1.0, night_amount));
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	ALPHA = smoothstep(1.0, 0.94, r) * mix(0.95, 0.7, smoothstep(0.6, 1.0, r));
}
