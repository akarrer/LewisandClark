shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A river going over a ledge: a smooth sheet at the lip that tears into white
// ropes as it drops. UV.x runs across in metres, UV.y from the lip (0) to the foot (1).
#include "res://scripts/world/cloud_shadow.gdshaderinc"
global uniform float night_amount;
uniform vec3 sheet : source_color = vec3(0.46, 0.50, 0.44);
uniform vec3 white : source_color = vec3(0.90, 0.93, 0.94);

float wf_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wf_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wf_hash(i), wf_hash(i + vec2(1.0, 0.0)), f.x), mix(wf_hash(i + vec2(0.0, 1.0)), wf_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying vec3 v_world;

void vertex() {
	float beat = wf_noise(vec2(UV.x * 0.8, UV.y * 5.0 - TIME * 1.5));
	VERTEX += NORMAL * (beat - 0.5) * 0.9 * smoothstep(0.02, 0.3, UV.y);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// It falls faster the further it has fallen, so the pattern stretches.
	float fall = sqrt(UV.y + 0.03) * 3.4 - TIME * 0.95;
	float ropes = wf_noise(vec2(UV.x * 1.3, fall * 1.6)) * 0.5 + wf_noise(vec2(UV.x * 4.1, fall * 3.0)) * 0.32 + wf_noise(vec2(UV.x * 11.0, fall * 6.0)) * 0.18;
	// Part of it comes down whole, and the rest breaks on the ledges.
	float broken = smoothstep(0.35, 0.65, wf_noise(vec2(UV.x * 0.055 + 3.0, 1.0)));
	float ledge = broken * 0.35 * smoothstep(0.55, 0.8, wf_noise(vec2(UV.x * 0.35, UV.y * 7.0)));
	float foam = smoothstep(0.62 - 0.55 * smoothstep(0.0, 0.45, UV.y) - 0.25 * broken, 0.85 - 0.30 * UV.y, ropes + ledge);
	vec3 c = mix(sheet * (0.75 + 0.5 * ropes), white, foam);
	float moonlit = smoothstep(0.55, 1.0, night_amount);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(0.82, 0.9, 1.08), moonlit * 0.7) * mix(1.0, 0.75, moonlit);
	ALBEDO = c * cloud_light(v_world);
	// Gaps in it, low down and where it is broken, with wet rock behind.
	ALPHA = clamp(0.62 + 0.5 * foam + 0.4 * (1.0 - UV.y) - 0.35 * broken * (1.0 - ropes), 0.0, 1.0) * smoothstep(1.02, 0.94, UV.y);
	ROUGHNESS = mix(0.25, 0.9, foam);
	SPECULAR = 0.4;
	BACKLIGHT = vec3(0.25) * foam;
}
