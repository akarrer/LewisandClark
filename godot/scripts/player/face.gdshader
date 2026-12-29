shader_type spatial;
// Paints the head Faces models: skin with its reds and shadows, lips, brows,
// stubble, hair to the hairline, and living eyes (they blink). COLOR marks
// hair (r), eyeball (g) and ear (b); positions are the head bone's space.

uniform vec3 skin : source_color = vec3(0.80, 0.62, 0.50);
uniform vec3 hair : source_color = vec3(0.28, 0.19, 0.12);
uniform vec3 iris : source_color = vec3(0.30, 0.22, 0.12);
uniform float stubble = 0.3;
uniform float beard = 0.0;
uniform float blink = 0.0;   // each man's own time to blink
uniform float smile = 0.9;   // how his mouth sits, as Faces modelled it
uniform float brows = 0.0;   // held higher (metres)
uniform float freckles = 0.0;
// How he feels: 1 in good heart, 0 grave, below that in pain (CorpsFigure.cheer).
uniform float cheer = 1.0;

varying vec3 hp;
varying float grin;
varying vec3 ahead;
#include "res://scripts/world/cloud_shadow.gdshaderinc"

float hash(vec2 q) {
	vec3 p3 = fract(vec3(q.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float spot(vec2 d, vec2 s) {
	return exp(-0.5 * dot(d * d, 1.0 / (s * s)));
}

float curl(float ax) {
	return smile * 8.5 * min(ax, 0.030) * min(ax, 0.030);   // Faces.mouth
}

void vertex() {
	hp = VERTEX;
	ahead = (MODELVIEW_MATRIX * vec4(0.0, 0.25, 1.0, 0.0)).xyz;
	// Every so often something pleases him: the smile broadens, holds and goes.
	float beat = TIME * 0.11 + blink * 13.0;
	float at = fract(beat);
	float when = 0.15 + 0.45 * hash(vec2(floor(beat), blink * 71.0));
	grin = clamp(cheer, 0.0, 1.0) * smoothstep(when, when + 0.05, at) * (1.0 - smoothstep(when + 0.27, when + 0.37, at));
	if (COLOR.g < 0.5 && COLOR.b < 0.5 && VERTEX.z > 0.03) {
		float ax = abs(VERTEX.x);
		float side = sign(VERTEX.x);
		// Below good heart the corners of the mouth come down to level.
		float up = grin * 0.0042 - (1.0 - min(cheer, 1.0)) * 0.0062 * smile;
		float corner = spot(vec2(ax - 0.0275, VERTEX.y - 0.0630), vec2(0.0095, 0.0085));
		float cheek = spot(vec2(ax - 0.0465, VERTEX.y - 0.0890), vec2(0.015, 0.013));
		VERTEX.y += up * corner + grin * 0.0026 * cheek;
		VERTEX.x += side * grin * 0.0024 * corner;
		VERTEX.z += grin * 0.0026 * cheek - grin * 0.0012 * corner;
		// The brows lift with it; in trouble their inner ends draw up and in.
		float brow = spot(vec2(ax - 0.030, VERTEX.y - 0.1490), vec2(0.020, 0.0075));
		VERTEX.y += (grin * 0.0030 + (1.0 - min(cheer, 1.0)) * mix(0.0026, -0.0024, smoothstep(0.012, 0.045, ax))) * brow;
	}
}

void fragment() {
	float ax = abs(hp.x);
	float front = smoothstep(0.02, 0.05, hp.z);
	vec3 red = mix(skin, vec3(dot(skin, vec3(0.45, 0.35, 0.2))) * vec3(1.45, 0.72, 0.62), 0.62);
	vec3 c = skin * (0.97 + 0.06 * noise(hp.xy * 260.0));
	// Blood in the cheeks, the end of the nose and the ears.
	float rosy = front * (0.62 * spot(vec2(ax - 0.0475, hp.y - 0.0885), vec2(0.0135, 0.0115))
			+ 0.50 * spot(vec2(ax, hp.y - 0.0885), vec2(0.0125, 0.0085))) + COLOR.b * 0.45;
	c = mix(c, red, clamp(rosy * (1.0 + 0.35 * grin), 0.0, 0.8));
	// Freckles over the nose and cheeks.
	vec2 fq = hp.xy * 330.0;
	vec2 fc = floor(fq);
	vec2 fp = fract(fq) - 0.5 - (vec2(hash(fc), hash(fc + 7.0)) - 0.5) * 0.5;
	float dot_ = step(0.52, hash(fc + 3.0)) * (1.0 - smoothstep(0.12, 0.26, length(fp)));
	c = mix(c, skin * vec3(0.76, 0.56, 0.44), freckles * dot_ * front * 0.65 * smoothstep(0.35, 0.8, spot(vec2(max(ax - 0.034, 0.0), hp.y - 0.097), vec2(0.020, 0.013))));
	// Soft shade in the sockets, under the nose and lip, beneath the jaw.
	float shade = front * (0.14 * spot(vec2(ax - 0.028, hp.y - 0.1340), vec2(0.015, 0.006))
			+ 0.26 * spot(vec2(ax, hp.y - 0.0755), vec2(0.011, 0.0026))
			+ 0.42 * spot(vec2(ax - 0.0085, hp.y - 0.0800), vec2(0.0028, 0.0018))
			+ 0.13 * spot(vec2(ax, hp.y - 0.0450), vec2(0.013, 0.003)));
	// The fold over the upper lid, and laughter at the corner of the eye.
	float ex = (ax - 0.0335) / 0.0205;
	shade += front * 0.30 * exp(-pow((hp.y - 0.1378 + ex * ex * 0.0055) / 0.0010, 2.0)) * smoothstep(1.05, 0.65, abs(ex));
	float crow = exp(-pow((abs(hp.y - 0.1185) - 0.0022 - (ax - 0.056) * 0.35) / 0.0007, 2.0)) * smoothstep(0.0555, 0.058, ax) * smoothstep(0.066, 0.061, ax);
	shade += front * (0.06 + 0.16 * grin) * crow;
	// The tuck at the corner of the mouth, and the cheek's fold when he smiles.
	float m = hp.y - curl(ax);
	shade += front * 0.38 * spot(vec2(ax - 0.0290, m - 0.0588), vec2(0.0017, 0.0026));
	shade += front * (0.05 + 0.16 * grin) * exp(-pow((ax - mix(0.0365, 0.0205, smoothstep(0.056, 0.086, hp.y))) / 0.0016, 2.0)) * smoothstep(0.056, 0.066, hp.y) * smoothstep(0.088, 0.080, hp.y);
	// The ear's own hollows.
	vec2 er = vec2((hp.z + 0.012) / 0.0168, (hp.y - 0.110) / 0.028);
	shade += COLOR.b * (0.38 * smoothstep(0.55, 0.25, length(er - vec2(0.12, -0.10))) + 0.20 * exp(-pow((length(er) - 0.74) / 0.07, 2.0)) * step(-0.3, er.y));
	shade += 0.32 * (1.0 - smoothstep(-0.005, 0.022, hp.y)) * mix(0.25, 1.0, smoothstep(-0.055, -0.010, hp.y));
	c *= 1.0 - shade;
	// Lips and the line between, following the curve of the smile.
	float half_w = 0.0275;
	float bow = 0.0655 - 0.0011 * exp(-ax * ax / 0.000014) - 0.0066 * pow(ax / half_w, 2.0);
	float low = 0.0492 + 0.0088 * pow(ax / half_w, 2.4);
	float lips = front * smoothstep(low - 0.0010, low + 0.0014, m) * (1.0 - smoothstep(bow - 0.0014, bow + 0.0008, m)) * step(ax, half_w);
	c = mix(c, skin * vec3(0.90, 0.58, 0.54), lips * 0.62);
	float line = front * (1.0 - smoothstep(0.0004, 0.0013, abs(m - 0.0585))) * (1.0 - smoothstep(0.0245, 0.0290, ax));
	c = mix(c, skin * vec3(0.38, 0.19, 0.16), line * 0.80);
	// A few days without a razor.
	float top = mix(0.0735, 0.096, smoothstep(0.024, 0.066, ax));
	float jaw = smoothstep(-0.016, 0.006, hp.y) * (1.0 - smoothstep(top - 0.012, top + 0.004, hp.y)) * smoothstep(-0.022, 0.004, hp.z)
			* (1.0 - max(lips, line)) * (1.0 - COLOR.b);
	c = mix(c, mix(skin * 0.62, hair, 0.45), jaw * stubble * (0.55 + 0.45 * noise(hp.xy * 1400.0)));
	float whisker = noise(vec2(hp.x * 700.0 + hp.z * 500.0, hp.y * 160.0));
	c = mix(c, hair * (0.62 + 0.55 * whisker), beard * smoothstep(0.30, 0.55, jaw + (whisker - 0.5) * 0.35));
	// Brows held up in an easy arch, rounded at the ends.
	float bu = clamp((ax - 0.0135) / 0.039, 0.0, 1.0);
	float by = 0.1475 + brows + 0.0050 * sin(bu * 2.5) - 0.0030 * bu * bu;
	float thick = 0.0047 * sqrt(clamp(bu * 9.0, 0.0, 1.0)) * mix(1.0, 0.45, bu * bu);
	float brow = front * (1.0 - smoothstep(thick * 0.55, thick + 0.0002, abs(hp.y - by))) * step(0.0135, ax) * (1.0 - smoothstep(0.050, 0.0525, ax));
	c = mix(c, hair * 0.80, brow * (0.74 + 0.26 * noise(vec2(hp.x * 1500.0, hp.y * 500.0))));
	// Hair, drawn back from the brow in strands.
	float strands = noise(mix(vec2(atan(hp.x, hp.y - 0.10) * 60.0, hp.z * 45.0), vec2(hp.x * 620.0, hp.y * 38.0), smoothstep(0.0, -0.05, hp.z)));   // down the back, combed to the nape
	float grown = smoothstep(0.30, 0.55, COLOR.r + (strands - 0.5) * 0.3);
	// A sheen lies round the head where the light would catch it.
	float sheen = exp(-pow((hp.y - 0.150 - 0.012 * strands) / 0.020, 2.0));
	c = mix(c, hair * (0.78 + 0.60 * strands + 0.45 * sheen) + vec3(0.012, 0.010, 0.008) * sheen, grown);
	float rough = mix(0.62, 0.75, grown);
	float spec = mix(0.35, 0.22, grown);
	float glint = 0.0;
	if (COLOR.g > 0.5) {
		// The eye: lids are the ball itself painted as skin above and below the opening.
		vec2 e = UV;
		float t = fract(TIME * 0.21 + blink) * 4.76;
		float shut = 1.0 - smoothstep(0.0, 0.07, abs(t - 0.09));
		float w = clamp(1.0 - e.x * e.x / 0.52, 0.0, 1.0);
		float top = mix(mix(0.40, 0.51, smoothstep(-0.2, 0.8, cheer)) * sqrt(w), -0.26 * w, shut);
		float bottom = -(0.37 - 0.12 * grin) * w;   // a smile pushes up the lower lid
		float open = smoothstep(bottom - 0.03, bottom + 0.03, e.y) * (1.0 - smoothstep(top - 0.03, top + 0.03, e.y));
		// He looks about: the eyes jump, hold, and jump again, both together.
		float beat = TIME * 0.55 + blink * 40.0;
		vec2 from = vec2(hash(vec2(floor(beat), blink * 91.0)), hash(vec2(floor(beat) + 0.5, blink * 57.0))) - 0.5;
		vec2 to = vec2(hash(vec2(floor(beat) + 1.0, blink * 91.0)), hash(vec2(floor(beat) + 1.5, blink * 57.0))) - 0.5;
		vec2 gaze = mix(from, to, smoothstep(0.94, 1.0, fract(beat))) * vec2(0.26, 0.10);
		gaze.x *= sign(hp.x);
		float r = length(e - vec2(-0.03, 0.055) - gaze);
		vec3 eye = vec3(0.80, 0.77, 0.72) * (1.0 - 0.28 * smoothstep(0.35, 0.75, abs(e.x)));
		vec3 ir = iris * (0.80 + 1.0 * smoothstep(0.18, 0.42, r) + 0.7 * smoothstep(0.1, -0.25, e.y - gaze.y));
		eye = mix(eye, ir, 1.0 - smoothstep(0.425, 0.465, r));
		eye = mix(eye, iris * 0.22, smoothstep(0.375, 0.420, r) * (1.0 - smoothstep(0.430, 0.475, r)));
		eye = mix(eye, vec3(0.012), 1.0 - smoothstep(0.205, 0.235, r));
		eye *= 1.0 - 0.38 * smoothstep(top - 0.20, top, e.y);          // the lid's shadow
		// The light in his eye, on the same side of both.
		vec2 g = vec2(e.x * sign(hp.x), e.y) - vec2(gaze.x * sign(hp.x) + 0.12, gaze.y + 0.21);
		glint = open * (1.0 - smoothstep(0.080, 0.110, length(g)));
		glint = max(glint, 0.45 * open * (1.0 - smoothstep(0.03, 0.06, length(g + vec2(0.25, 0.30)))));
		eye = mix(eye, vec3(1.0), glint);
		vec3 lid = skin * mix(0.93, 0.98, smoothstep(0.3, 0.8, abs(e.y)));
		float lash = 1.0 - smoothstep(0.025, 0.080, abs(e.y - top));
		lid = mix(lid, vec3(0.07, 0.045, 0.035), lash * 0.88 * step(abs(e.x), 0.70));
		lid *= 1.0 - 0.12 * (1.0 - smoothstep(0.01, 0.06, abs(e.y - bottom))) * step(abs(e.x), 0.66);
		c = mix(lid, eye, open);
		// Lids are laid in the face, not wrapped round a marble.
		NORMAL = normalize(mix(NORMAL, normalize(ahead), 0.65 * (1.0 - open)));
		rough = mix(0.6, 0.12, open);
		spec = mix(0.35, 0.5, open);
	}
	ALBEDO = c * cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	BACKLIGHT = skin * vec3(0.20, 0.10, 0.07) * (1.0 - grown) * (1.0 - COLOR.g);
}
