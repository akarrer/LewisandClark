shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
// Breakers. UV.y runs from the top of the wash (0) out past the last line of
// them (1); UV.x along the shore in hundreds of metres.

global uniform float night_amount;
varying float v_crest;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// How far through its run each wave is here: 0 on its crest, rising behind it.
float phase(vec2 uv) {
	float bend = (vn(vec2(uv.x * 2.1, 3.0)) - 0.5) * 0.16 + (vn(vec2(uv.x * 7.0, 9.0)) - 0.5) * 0.05;
	return fract((pow(uv.y, 0.8) + bend) * 3.0 + TIME * 0.105);
}

void vertex() {
	float p = phase(UV);
	// Stood up by the shoaling, tallest two thirds of the way in, then broken.
	float stand = smoothstep(0.98, 0.75, UV.y) * smoothstep(0.10, 0.34, UV.y);
	v_crest = exp(-pow((p - 0.06) / 0.055, 2.0)) + 0.55 * exp(-pow(max(p - 0.06, 0.0) / 0.16, 2.0));
	VERTEX.y += 0.07 + v_crest * stand * 0.95 + smoothstep(0.16, 0.0, UV.y) * 0.16;
}

void fragment() {
	float p = phase(UV);
	vec2 w = vec2(UV.x * 100.0, UV.y * 95.0);
	float lace = vn(w * vec2(0.55, 0.9) + vec2(0.0, TIME * 0.7)) * 0.6 + vn(w * vec2(1.7, 2.3) + vec2(3.0, TIME * 0.9)) * 0.4;
	float inshore = smoothstep(0.80, 0.52, UV.y);
	// White on the face, tearing to lace on the back of it.
	float face = smoothstep(0.13, 0.03, p) * smoothstep(0.0, 0.015, p);
	float back = smoothstep(0.75, 0.08, p) * smoothstep(0.52 - 0.22 * inshore, 0.72, lace);
	float wash = smoothstep(0.17, 0.03, UV.y) * smoothstep(0.36, 0.6, lace) * (0.5 + 0.5 * sin(TIME * 0.66 + UV.x * 5.0));
	float a = max(max(face * (0.35 + 0.65 * inshore), back * 0.75 * inshore), wash * 0.8);
	a *= smoothstep(1.0, 0.86, UV.y) * smoothstep(0.0, 0.02, UV.y);
	vec3 c = mix(vec3(0.66, 0.72, 0.71), vec3(0.93, 0.95, 0.94), face + lace * 0.4);
	ALBEDO = c * mix(1.0, 0.5, night_amount);
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
	ALPHA = clamp(a, 0.0, 0.94);
}
