shader_type spatial;
// Draws the face on the head Faces models, as an illustrator would: flat warm
// skin, eyes set under a strong brow, a shadow or two, and a mouth that is one line.
// COLOR marks hair (r) and ear (b); positions are the head bone's space.

uniform vec3 skin : source_color = vec3(0.80, 0.62, 0.50);
uniform vec3 hair : source_color = vec3(0.28, 0.19, 0.12);
uniform vec3 iris : source_color = vec3(0.30, 0.22, 0.12);
uniform float stubble = 0.3;
uniform float beard = 0.0;
uniform float blink = 0.0;   // each man's own time to blink
uniform float smile = 0.9;   // how his mouth sits (Faces.mouth)
uniform float slant = 0.0;   // and which corner is the higher
uniform float brows = 0.0;   // held higher (metres)
uniform float bushy = 1.0;
uniform float freckles = 0.0;
uniform float eye = 1.0;     // large or small
uniform float apart = 1.0;
uniform float lid = 0.3;     // wide awake 0, easy-going 1
// How he feels: 1 in good heart, 0 grave, below that in pain (CorpsFigure.cheer).
uniform float cheer = 1.0;
// Paint (the Nations; CorpsFigure.OUTFITS): 1 over the cheekbones, 2 the forehead.
uniform vec3 paint : source_color = vec3(0.55, 0.16, 0.09);
uniform float painted = 0.0;
uniform float shaven = 0.0;  // all but a tuft at the crown
uniform vec3 parting : source_color = vec3(0.0);   // painted down the parting; black for none
uniform float lashes = 0.0;
uniform float parted = 0.0;  // long hair, parted down the middle
uniform vec2 drawn = vec2(1.0);   // how wide and how long his head is drawn

varying vec3 hp;
varying float grin;
global uniform float night_amount;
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

void vertex() {
	hp = VERTEX / vec3(drawn, 1.0);   // where Faces modelled it, before he was drawn long or wide
	// Every so often something pleases him: the smile broadens, holds and goes.
	float beat = TIME * 0.11 + blink * 13.0;
	float at = fract(beat);
	float when = 0.15 + 0.45 * hash(vec2(floor(beat), blink * 71.0));
	grin = clamp(cheer, 0.0, 1.0) * smoothstep(when, when + 0.05, at) * (1.0 - smoothstep(when + 0.27, when + 0.37, at));
	if (COLOR.b < 0.5 && hp.z > 0.03) {
		// His cheeks go up with it.
		float cheek = spot(vec2(abs(hp.x) - 0.048, hp.y - 0.080), vec2(0.016, 0.014));
		VERTEX.y += grin * 0.0040 * cheek;
		VERTEX.z += grin * 0.0030 * cheek;
	}
}

// 1 inside the edge, 0 outside, a pixel wide between, however far off he is.
float inside(float d) {
	float w = max(fwidth(d), 0.00012);
	return 1.0 - smoothstep(-w * 0.7, w * 0.7, d);
}

void fragment() {
	float ax = abs(hp.x);
	float front = smoothstep(0.02, 0.05, hp.z) * (1.0 - step(0.5, COLOR.b));
	float low = 1.0 - clamp(cheer, 0.0, 1.0);
	float pain = clamp(-cheer, 0.0, 1.0);
	float light = dot(skin, vec3(0.3, 0.5, 0.2));
	vec3 warm = mix(skin, skin * vec3(1.16, 0.66, 0.58), 0.85);
	vec3 c = skin;
	// Round rosy cheeks, a pink end to the nose, pink ears.
	float rosy = front * (0.20 * (1.0 - smoothstep(0.0, 1.15, length(vec2(ax - 0.0490, hp.y - 0.0775 - 0.003 * grin) / vec2(0.0180, 0.0145))))
			+ 0.22 * spot(vec2(ax, hp.y - 0.0835), vec2(0.0135, 0.0095))) + COLOR.b * 0.22;
	c = mix(c, warm, clamp(rosy * (1.0 + 0.3 * grin), 0.0, 0.85));
	// A few good freckles.
	vec2 fq = hp.xy * 190.0;
	vec2 fc = floor(fq);
	vec2 fp = fract(fq) - 0.5 - (vec2(hash(fc), hash(fc + 7.0)) - 0.5) * 0.5;
	float dots = step(0.45, hash(fc + 3.0)) * (1.0 - smoothstep(0.17, 0.25, length(fp)));
	c = mix(c, skin * vec3(0.78, 0.55, 0.42), freckles * dots * front * 0.8 * step(length(vec2(ax - 0.040, hp.y - 0.084) / vec2(0.020, 0.013)), 1.0));
	// One soft shade under the nose and one beneath the jaw; the ear's hollow.
	float shade = front * 0.30 * spot(vec2(ax, hp.y - 0.0725), vec2(0.0125, 0.0028));
	// Laid in flat, as with a brush: under the brow, and the hollow of the cheek.
	shade += front * 0.26 * spot(vec2(ax - 0.0270, hp.y - 0.1265), vec2(0.0150, 0.0050));
	shade += front * 0.12 * smoothstep(0.3, 0.7, spot(vec2(ax - 0.0560 + 0.25 * (hp.y - 0.064), hp.y - 0.0680), vec2(0.0085, 0.0150)));
	shade += 0.24 * (1.0 - smoothstep(-0.004, 0.020, hp.y));
	shade += COLOR.b * 0.26 * (1.0 - smoothstep(0.35, 0.62, length(vec2(hp.z + 0.010, hp.y - 0.108) / vec2(0.0148, 0.0245))));
	c *= 1.0 - shade;
	// A chin that wants a razor: one flat tone.
	float top = mix(0.0735, 0.096, smoothstep(0.024, 0.066, ax));
	float jaw = smoothstep(0.004, 0.022, hp.y) * (1.0 - smoothstep(top - 0.008, top + 0.002, hp.y)) * smoothstep(-0.022, 0.004, hp.z) * (1.0 - COLOR.b);
	c = mix(c, mix(skin * 0.72, hair, 0.28), jaw * stubble * 0.75);
	float tuft = noise(vec2(hp.x * 210.0 + hp.z * 160.0, hp.y * 55.0));
	float bearded = beard * smoothstep(0.42, 0.50, jaw + (tuft - 0.5) * 0.20);
	c = mix(c, hair * (0.82 + 0.32 * tuft), bearded);

	if (painted > 0.5 && painted < 1.5) c = mix(c, paint, front * 0.85 * inside(max(abs(hp.y - 0.0880) - 0.0075, max(0.0190 - ax, ax - 0.0640))));
	else if (painted > 1.5) c = mix(c, paint, front * 0.85 * inside(0.1535 - hp.y));

	// The mouth: one line, turned up, higher at one corner; open when he laughs.
	float half_w = mix(0.0235, 0.0265, grin) * (1.0 - 0.25 * pain);
	float turn = smile * (0.36 + 0.5 * grin) * mix(1.0, -0.35, low) - 0.9 * pain;
	float mx = min(ax, half_w);
	float my = hp.y - 0.0520 - turn * 13.0 * mx * mx - slant * 0.045 * hp.x * (1.0 - low) - 0.0015 * grin;
	float across = ax / half_w;
	float gape = grin * 0.0060 * sqrt(max(1.0 - across * across, 0.0));
	float line = length(vec2(max(ax - half_w, 0.0), my)) - mix(0.00135, 0.00070, across);
	float open = max(max(my, -my - gape), ax - half_w);
	vec3 ink = mix(skin * vec3(0.34, 0.17, 0.14), skin * vec3(0.22, 0.10, 0.09), bearded);
	if (light < 0.12) ink = skin * vec3(0.22, 0.10, 0.10);
	vec3 within = mix(vec3(0.20, 0.035, 0.035), vec3(0.62, 0.20, 0.18), smoothstep(0.0045, 0.0062, -my));
	c = mix(c, within, front * inside(open) * step(0.0006, gape));
	c = mix(c, ink, front * max(inside(line), inside(abs(max(-my - gape, ax - half_w)) - 0.0007) * step(0.0006, gape) * step(my, 0.0) * step(-my, gape + 0.0009)));
	// The lower lip, a tone and no outline.
	c = mix(c, skin * vec3(0.90, 0.66, 0.60), front * 0.55 * (1.0 - bearded) * smoothstep(0.35, 0.65, spot(vec2(ax, my + gape + 0.0046), vec2(half_w * 0.52, 0.0024))));
	// The dent it makes in his cheek.
	vec2 dent = vec2(ax - half_w - 0.0006, hp.y - 0.0520 - turn * 13.0 * half_w * half_w - slant * 0.045 * hp.x * (1.0 - low) - 0.0015 * grin);
	c = mix(c, ink, front * 0.35 * (1.0 - bearded) * inside(length(dent / vec2(1.0, 2.2)) - 0.0010) * step(0.2, turn));

	// The eyes: long and low, half under the lid, a dark iris and one small light.
	float t = fract(TIME * 0.21 + blink) * 4.76;
	float shut = 1.0 - smoothstep(0.0, 0.07, abs(t - 0.09));
	float beat = TIME * 0.45 + blink * 40.0;
	vec2 from = vec2(hash(vec2(floor(beat), blink * 91.0)), hash(vec2(floor(beat) + 0.5, blink * 57.0))) - 0.5;
	vec2 to = vec2(hash(vec2(floor(beat) + 1.0, blink * 91.0)), hash(vec2(floor(beat) + 1.5, blink * 57.0))) - 0.5;
	vec2 gaze = mix(from, to, smoothstep(0.92, 1.0, fract(beat))) * vec2(0.0040, 0.0010);
	vec2 size = vec2(0.0128, 0.0086) * eye;
	vec2 e = vec2(ax - 0.0300 * apart, hp.y - 0.1185 - 0.06 * (ax - 0.030));
	vec2 u = e / size;
	float upper = mix(0.86, 0.42, lid) - 0.16 * low;             // where the lid rests
	upper -= 0.16 * u.x * mix(1.0, 1.6, low);                   // a little lower at the outside: kind
	upper = mix(upper, -0.50, shut);
	float lower = -0.80 + 0.40 * grin * (1.0 - 0.5 * u.x * u.x) + 0.30 * pain;   // pushed up by the cheek
	float ball = (length(u) - 1.0) * size.x;
	float cut = max(ball, max((u.y - upper) * size.y, (lower - u.y) * size.y));
	float seen = front * inside(cut);
	vec2 to_iris = vec2(e.x * sign(hp.x), e.y) - vec2(-0.0012 * sign(hp.x) * sign(hp.x), 0.0) - gaze;
	to_iris.x = e.x + 0.0014 - gaze.x * sign(hp.x);
	vec2 q = to_iris / (vec2(0.0074, 0.0078) * eye);
	float r = length(q);
	vec3 white = mix(vec3(0.84, 0.80, 0.73), skin * 1.15, 0.18) * (1.0 - 0.38 * smoothstep(upper - 0.55, upper, u.y));
	vec3 ir = mix(iris * 0.55, iris * 1.35 + 0.03, smoothstep(0.35, -0.75, q.y));
	vec3 look = mix(white, ir, inside((r - 1.0) * 0.0072));
	look = mix(look, vec3(0.022, 0.014, 0.012), inside((length(q - vec2(0.0, 0.04)) - 0.55) * 0.0072));
	float s = sign(hp.x);
	look = mix(look, vec3(0.95), 0.85 * inside((length(q - vec2(-0.30 * s, 0.30)) - 0.17) * 0.0072));
	c = mix(c, look, seen);
	// The line of the lid, heavier to the outside; all there is of a shut eye.
	float rim = abs((u.y - min(upper, sqrt(max(1.0 - u.x * u.x, 0.0)))) * size.y) - mix(0.0007, 0.0014, smoothstep(-0.9, 0.9, u.x));
	c = mix(c, vec3(0.045, 0.028, 0.022), front * inside(max(rim, (abs(u.x) - 1.02) * size.x)) * 0.92);

	// A woman's lashes, swept out past the corner of the eye.
	vec2 lash = vec2(u.x - 1.0, u.y - min(upper, 0.35) - 0.55 * (u.x - 0.75));
	c = mix(c, vec3(0.045, 0.028, 0.022), lashes * front * inside(max(abs(lash.y) * size.y - 0.0012 * clamp(1.35 - u.x, 0.0, 1.0) * 2.2, max(0.70 - u.x, u.x - 1.34) * size.x)));

	// Brows, thick and easy; in trouble their inner ends go up.
	float bu = clamp((ax - 0.0135) / 0.034, 0.0, 1.0);
	float by = 0.1338 + brows + 0.0046 * sin(bu * 2.5) - 0.0030 * bu * bu + 0.0022 * grin + low * mix(0.0045, -0.0040, bu);
	float thick = 0.0036 * bushy * mix(1.0, 0.42, bu);
	float brow = length(vec2(ax - clamp(ax, 0.0140, 0.0480), hp.y - by)) - thick;
	vec3 brow_hair = hair * 0.78;
	if (light < 0.12) brow_hair = hair * 0.35;
	c = mix(c, brow_hair, front * inside(brow));

	// Hair in broad combed locks, two tones and a sheen.
	float comb = noise(mix(vec2(atan(hp.x, hp.y - 0.10) * 15.0, hp.z * 12.0), vec2(hp.x * 150.0, hp.y * 9.0), smoothstep(0.0, -0.05, hp.z)));
	float grown = smoothstep(0.40, 0.48, COLOR.r + (comb - 0.5) * 0.16);
	float tuft_at = 1.0 - smoothstep(0.030, 0.036, length(vec2(hp.x, hp.z + 0.030)) + (comb - 0.5) * 0.006);
	c = mix(c, c * 0.90, shaven * grown);
	grown *= mix(1.0, tuft_at * step(0.18, hp.y), shaven);
	float sheen = exp(-pow((hp.y - 0.175 - 0.016 * comb) / 0.016, 2.0));
	c = mix(c, hair * (0.84 + 0.34 * smoothstep(0.35, 0.65, comb) + 0.40 * sheen) + 0.012 * sheen, grown);
	c = mix(c, dot(parting, vec3(1.0)) > 0.01 ? parting : skin * 0.80, parted * grown * inside(ax - 0.0016) * step(-0.045, hp.z));

	ALBEDO = c * cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// Light thrown up off the ground, so a hat brim does not put his face out.
	EMISSION = c * mix(0.30, 0.17, smoothstep(0.08, 0.45, light)) * (1.0 - smoothstep(0.0, 0.5, night_amount)) * smoothstep(0.0, 0.04, hp.z);
	ROUGHNESS = 0.85;
	SPECULAR = 0.18;
	BACKLIGHT = skin * vec3(0.34, 0.22, 0.17) * (1.0 - grown) * (1.0 - seen);
}
