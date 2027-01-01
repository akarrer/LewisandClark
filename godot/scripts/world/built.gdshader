shader_type spatial;
render_mode cull_disabled;
// Things men have built of logs, earth and hide: painted by vertex, with snow
// lying on whatever part of them lies under the sky.
#include "res://scripts/world/cloud_shadow.gdshaderinc"
#include "res://scripts/world/snow.gdshaderinc"
global uniform float wetness;
global uniform float night_amount;
uniform float holds = 0.0;   // how ill it holds snow: a warm roof, a steep one
varying vec3 v_world;
varying vec3 v_up;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	c *= 0.86 + 0.26 * snow_noise(v_world.xz * 2.1 + v_world.y * 3.3) + 0.06 * snow_noise(v_world.xy * 9.0 + v_world.z * 7.0);
	float moonlit = smoothstep(0.55, 1.0, night_amount);
	// COLOR.a is how sheltered it is: 0 under a roof, 1 open to the sky.
	c = mix(c, snow_colour(v_world.xz), snow_cover(v_world.xz * 1.4, normalize(v_up).y, holds) * step(0.5, COLOR.a));
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(0.82, 0.9, 1.08), moonlit * 0.7) * mix(1.0, 0.7, moonlit);
	ALBEDO = c * cloud_light(v_world) * mix(1.0, 0.72, wetness);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
