// Snow lying on things, where a Region has it ("snow" in its data file, 0 to 1).
// The same number tells the plants it is winter: see foliage.gdshader.
global uniform float snow;

float snow_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float snow_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x), mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much of this spot is white, for a surface turned ``up`` (1 level, 0 upright).
float snow_cover(vec2 xz, float up, float holds) {
	float drift = snow_noise(xz * 0.11) * 0.55 + snow_noise(xz * 0.43) * 0.30 + snow_noise(xz * 1.9) * 0.15;
	float want = snow * 1.25 - holds - (1.0 - smoothstep(0.35, 0.85, up)) * 1.1;
	return snow > 0.001 ? smoothstep(-0.10, 0.10, want - drift * 0.55) : 0.0;
}

vec3 snow_colour(vec2 xz) {
	return mix(vec3(0.74, 0.79, 0.88), vec3(0.90, 0.92, 0.95), snow_noise(xz * 0.35) * 0.6 + snow_noise(xz * 2.3) * 0.4);
}
