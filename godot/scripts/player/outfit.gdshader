shader_type spatial;
// Dresses the placeholder mannequin in period clothes without new art: each
// vertex is coloured by the bones that move it (head and hands skin, torso and
// arms coat, thighs breeches, shins leggings), with facing-coloured cuffs, a
// waistcoat down the front, a white stock at the throat and a woven cloth grain.
// Bone indices are the Universal Animation Library skeleton's (see character_body.gd).

uniform vec3 coat : source_color = vec3(0.20, 0.27, 0.45);
uniform vec3 facing : source_color = vec3(0.50, 0.14, 0.12);
uniform vec3 waistcoat : source_color = vec3(0.78, 0.72, 0.56);
uniform vec3 breeches : source_color = vec3(0.62, 0.52, 0.36);
uniform vec3 legs : source_color = vec3(0.14, 0.11, 0.09);
uniform vec3 skin : source_color = vec3(0.80, 0.62, 0.50);
uniform vec3 stock : source_color = vec3(0.88, 0.86, 0.80);
uniform vec3 strap : source_color = vec3(0.30, 0.21, 0.13);
uniform float has_waistcoat = 1.0;
// The hem of the frock or coat (rest-pose height; Clothes.CUTS). The body
// above it is under the cloth, so it is the cloth's colour: where a stride
// brings a thigh out through the skirt it then reads as a fold, not a patch
// of breeches, and no band of breeches shows at the waist.
uniform float hem = -1.0;
uniform float caped = 0.0;
uniform float has_cuffs = 1.0;
uniform float has_kit = 1.0;      // the Corps' pouch belt and buckle
uniform float mittens = 0.0;
uniform float quilled = 0.0;      // bands of quillwork on a shirt or dress of skins
uniform float linen = 1.0;        // 0 where the throat is bare: the stock is then his neck
uniform float hide = 0.0;         // a breechcloth and leggings, and bare above the belt
uniform vec3 robe : source_color = vec3(0.70, 0.58, 0.42);
uniform float open_front = 0.0;   // 1 for a coat open down the front: the breeches show there
// Where the skirt of his coat has swung to at the hem, in his own space (CorpsFigure).
uniform vec3 swing = vec3(0.0);
// How far he is bent at the hip, sitting or kneeling, and what then moves the
// skirt: its back hangs from his hips and its front lies along his thighs (Gait).
// Hip and knee, left and right, in his own space: the columns.
uniform mat4 thighs = mat4(0.0);
uniform vec3 ankle_l = vec3(0.0);
uniform vec3 ankle_r = vec3(0.0);
uniform float strands = 0.0;      // 1 for a skirt of shredded cedar bark
uniform float seated = 0.0;
uniform mat4 by_hips;
uniform mat4 by_thigh_l;
uniform mat4 by_thigh_r;

varying vec4 v_region;  // coat, breeches, legs, skin
varying float v_hand;
varying float v_forearm;
varying vec3 v_pos;
// Rest-pose position (Clothes puts it in CUSTOM0; w = 1 on the skirt): the
// face and the hairline are painted in it, whatever pose the body is in.
varying vec4 v_rest;
#include "res://scripts/world/cloud_shadow.gdshaderinc"

// How far out a point of the skirt must go to hang over a leg and not be run
// through by it: level by level, clear of the thigh, and below the knee
// straight down from it. Pushed out, it is drawn up a little too.
vec3 off_leg(vec3 v, vec3 hip, vec3 knee, vec3 ankle, vec2 away, float thick) {
	float fall = max(hip.y - knee.y, 0.10);
	float s = (hip.y - v.y) / fall;
	vec2 at = mix(hip.xz, knee.xz, clamp(s, 0.0, 1.0));
	// Below the knee it falls straight, unless the shin is out beyond that.
	float s2 = clamp((knee.y - v.y) / max(knee.y - ankle.y, 0.10), 0.0, 1.0);
	vec2 shin = mix(knee.xz, ankle.xz, s2);
	if (s > 1.0 && dot(shin - at, away) > 0.0) at = shin;
	// A slanting leg, cut level, is a longer oval.
	float slant = mix(clamp(length(knee - hip) / fall, 1.0, 3.2), 1.0, smoothstep(0.8, 1.2, s));
	vec2 d = (v.xz - at) / vec2(1.0, slant);
	vec2 o = away / vec2(1.0, slant);
	float m = dot(o, o);
	float b = dot(d, o);
	float disc = b * b - m * (dot(d, d) - thick * thick);
	if (disc <= 0.0) return vec3(0.0);
	float t = clamp((sqrt(disc) - b) / m, 0.0, 0.42);
	t *= smoothstep(0.0, m * thick * thick * 0.28, disc) * smoothstep(0.02, 0.22, s);
	return vec3(away.x * t, 0.9 * t * t, away.y * t);
}

void vertex() {
	vec4 r = vec4(0.0);
	float hand = 0.0;
	float forearm = 0.0;
	float neck = 0.0;
	float head = 0.0;
	float torso = 0.0;
	for (int i = 0; i < 4; i++) {
		int b = int(BONE_INDICES[i]);
		float w = BONE_WEIGHTS[i];
		if (b == 5) {
			neck += w;  // spreads over the upper chest and shoulders: coat, stock only at the throat
			r.x += w;
			torso += w;
		} else if (b == 6 || (b >= 10 && b <= 25) || (b >= 29 && b <= 44)) {
			r.w += w;
			if (b != 6) hand += w;
			else head += w;
		} else if (b == 45 || b == 49) {
			r.y += w;
		} else if (b >= 46) {
			r.z += w;
		} else {
			r.x += w;  // hips, spine, shoulders, arms
			if (b <= 4) torso += w;
			if (b == 9 || b == 28) forearm += w;
		}
	}
	v_rest = CUSTOM0;
	if (CUSTOM0.w > 0.5) {
		r = vec4(1.0, 0.0, 0.0, 0.0);  // the skirt and cape are the coat's cloth, whatever they hang from
		torso = 0.0;
	}
	v_region = r;
	v_hand = hand;
	v_forearm = forearm;
	if (CUSTOM0.w > 0.5 && CUSTOM0.w < 1.5) {
		// The skirt lags and swings as he moves, and stirs in the air.
		float low = clamp((1.045 - CUSTOM0.y) / max(1.045 - hem, 0.05), 0.0, 1.0);
		float round_him = atan(CUSTOM0.x, CUSTOM0.z);
		if (seated > 0.001) {
			vec3 rest = CUSTOM0.xyz;
			float front = smoothstep(-0.30, 0.45, cos(round_him));
			vec3 hung = (by_hips * vec4(rest, 1.0)).xyz;
			vec3 near = vec3(rest.x * 0.92, rest.y, min(rest.z, 0.112));
			float left = smoothstep(-0.06, 0.06, rest.x);
			vec3 laid = mix((by_thigh_r * vec4(near, 1.0)).xyz, (by_thigh_l * vec4(near, 1.0)).xyz, left);
			float ride = smoothstep(0.05, 0.35, low);
			vec3 to = mix(hung, laid, front * ride);
			to.y = max(to.y, 0.015);
			float k = seated * smoothstep(0.0, 0.2, low);
			VERTEX = mix(VERTEX, to, k);
			vec3 out_back = normalize(mat3(by_hips) * vec3(rest.x, 0.0, rest.z + 0.02));
			NORMAL = normalize(mix(NORMAL, fract(CUSTOM0.w) > 0.1 ? -out_back : out_back, k * (1.0 - front)));
		}
		VERTEX += swing * low * low;
		VERTEX += normalize(vec3(CUSTOM0.x, 0.0, CUSTOM0.z + 0.02)) * low * low * (0.003 + 0.05 * length(swing)) * sin(TIME * 2.3 + round_him * 3.0 + MODEL_MATRIX[3].x);
	}
	if (CUSTOM0.w > 0.5 && CUSTOM0.w < 1.5 && seated < 0.5) {
		// Laid over whichever thigh comes up under it, not run through by it.
		vec2 away = normalize(vec2(CUSTOM0.x * 0.6, CUSTOM0.z + 0.02));
		float thick = (fract(CUSTOM0.w) > 0.1 ? 0.096 : 0.100) + 0.008 * hide;
		vec3 l = off_leg(VERTEX, thighs[0].xyz, thighs[1].xyz, ankle_l, away, thick);
		vec3 rt = off_leg(VERTEX, thighs[2].xyz, thighs[3].xyz, ankle_r, away, thick);
		VERTEX += (dot(l, l) > dot(rt, rt) ? l : rt) * (1.0 - 2.0 * seated);
	}
	if (CUSTOM0.w > 5.5) {
		// The robe hangs free below the belt.
		float low = clamp((1.10 - CUSTOM0.y) / 0.55, 0.0, 1.0);
		VERTEX += swing * low * low * 0.9 - vec3(0.0, 0.0, 0.9) * max(swing.z, 0.0) * low * low;
		VERTEX.z -= low * low * 0.006 * (1.0 + sin(TIME * 1.9 + CUSTOM0.x * 14.0 + MODEL_MATRIX[3].x));
	}
	v_pos = VERTEX;
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// How the cloth stands off its own surface, in metres: rucked at the elbow and
// the knee, gathered above the belt, loose over the shoe.
float wrinkles(vec3 q, float code, bool on_arm, bool leg) {
	if (code == 3.0 || code == 5.0) return 0.0;
	float ax = abs(q.x);
	if (on_arm) {
		float turn = atan(q.y - 1.44, q.z + 0.07);
		float ruck = noise(vec2(ax * 62.0 + sin(turn + 0.6) * 1.5, turn * 1.1 + sign(q.x) * 7.0));
		float where_ = exp(-pow((ax - 0.46) / 0.075, 2.0)) + 0.6 * exp(-pow((ax - 0.24) / 0.05, 2.0)) + 0.7 * smoothstep(0.55, 0.64, ax) * step(ax, 0.652);
		return 0.0065 * ruck * where_ * step(ax, 0.652);
	}
	if (leg) {
		float turn = atan(abs(q.x) - 0.089, q.z + 0.01);
		float ruck = noise(vec2(q.y * 70.0 + sin(turn * 2.0) * 1.2, turn * 1.2 + sign(q.x) * 5.0));
		float where_ = exp(-pow((q.y - 0.54) / 0.05, 2.0)) + 0.9 * exp(-pow((q.y - 0.165) / 0.055, 2.0)) * step(0.112, q.y);
		return 0.0055 * ruck * where_;
	}
	float round_him = atan(q.x, q.z + 0.02);
	if (code == 1.0) return 0.004 * noise(vec2(round_him * 7.0, q.y * 2.5)) * smoothstep(1.045, 0.98, q.y);
	float gather = noise(vec2(round_him * 9.0 + q.y * 1.5, q.y * 5.0)) * smoothstep(1.24, 1.06, q.y);
	float drag = noise(vec2((q.y + ax * 0.9) * 24.0, round_him * 1.6 + 3.0)) * smoothstep(1.10, 1.22, q.y) * smoothstep(1.46, 1.36, q.y) * smoothstep(0.05, 0.14, ax);
	return 0.0055 * gather + 0.0045 * drag;
}

void fragment() {
	// One garment gives way to the next at a seam, not in a blur.
	vec4 r = pow(max(v_region, vec4(0.0)), vec4(12.0));
	r /= max(dot(r, vec4(1.0)), 0.000001);
	vec3 rq = v_rest.xyz;
	// Skin has an edge: the hands from the wrist, and the neck above the collar.
	// Taken straight from the head bone's weight it bled down into the coat.
	float along = abs(rq.x);                            // out along the arm, held level in the rest pose
	bool on_arm = v_forearm + v_hand > 0.3;
	float bare = max(on_arm ? step(0.728, along) : 0.0, smoothstep(1.500, 1.503, rq.y + 0.12 * max(rq.z, 0.0)) * (1.0 - smoothstep(0.085, 0.09, length(rq.xz - vec2(0.0, -0.012)))));
	bare *= 1.0 - step(0.5, v_rest.w);
	r = mix(vec4(r.xyz / max(r.x + r.y + r.z, 0.0001), 0.0) * step(0.0001, r.x + r.y + r.z), vec4(0.0, 0.0, 0.0, 1.0), bare);
	if (r.x + r.y + r.z + r.w < 0.5) r = vec4(1.0, 0.0, 0.0, 0.0);
	if (hide > 0.5 && v_rest.w < 0.5 && (on_arm || rq.y > 1.02)) r = vec4(0.0, 0.0, 0.0, 1.0);
	// Below the waist, between the skirts of an open coat, he is in his breeches.
	if (open_front > 0.5 && v_rest.w < 0.5 && rq.y < 1.03 && rq.z > 0.0 && r.x > 0.0) r = vec4(0.0, 1.0, 0.0, 0.0);
	// Breeches to the knee, leggings gartered below it, shoes: each with its edge.
	bool leg = r.y + r.z > 0.5 && v_rest.w < 0.5;
	if (leg) r = vec4(0.0, step(0.497, rq.y), 1.0 - step(0.497, rq.y), 0.0);
	// Leggings come to the top of the thigh, and there is his own skin above.
	if (leg && hide > 0.5 && rq.y > 0.80) r = vec4(0.0, 0.0, 0.0, 1.0);
	// The waistcoat where the coat hangs open: a long narrowing gap down the front.
	float gap = rq.y < 1.25 ? mix(0.052, 0.030, smoothstep(1.03, 1.25, rq.y)) : mix(0.030, 0.056, smoothstep(1.25, 1.45, rq.y));
	float tails = mix(0.985, 0.932, smoothstep(0.004, 0.045, abs(rq.x)));   // cut away in two points below
	if (rq.y < 1.026) gap = 0.12;   // not right up to the seam, where it showed as pale specks
	float vest = step(0.03, rq.z) * step(tails, rq.y) * step(v_rest.w, 0.5) * (1.0 - smoothstep(gap, gap + 0.003, abs(rq.x))) * has_waistcoat;
	vec3 c = mix(coat, waistcoat, vest) * r.x + breeches * r.y + legs * r.z + skin * r.w;
	c = mix(c, waistcoat, vest * (1.0 - r.w));
	float bright = 0.0;       // buttons
	if (mittens > 0.5 && on_arm && along > 0.728 && v_rest.w < 0.5) { c = legs * 1.1; r = vec4(0.0, 0.0, 1.0, 0.0); }
	float raised = 0.0;       // what is turned back or laid over, standing off the rest
	if (open_front > 0.5 && !on_arm && v_rest.w < 0.5 && rq.z > 0.0 && rq.y > 1.045 && r.x > 0.5 && vest < 0.5) {
		// The breast of the coat turned back in its facing, buttoned down.
		float wide = gap + 0.040 * smoothstep(1.15, 1.20, rq.y) * smoothstep(1.50, 1.44, rq.y);
		float lapel = step(abs(rq.x), wide) * step(1.155, rq.y);
		c = mix(c, facing, lapel);
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.007, abs(rq.x) - wide)) * step(wide, abs(rq.x)) * step(1.155, rq.y);
		raised = lapel;
		vec2 to_button = vec2(abs(rq.x) - (gap + 0.031), (fract(rq.y / 0.062) - 0.5) * 0.062);
		bright = lapel * step(1.19, rq.y) * (1.0 - smoothstep(0.0055, 0.007, length(to_button)));
		c = mix(c, vec3(0.62, 0.60, 0.55), bright);
	} else if (open_front < 0.5 && !on_arm && v_rest.w < 0.5 && rq.z > 0.0 && rq.y > 1.045 && r.x > 0.5 && has_kit > 0.5) {
		// A frock is open to the breast and lapped over, right under left.
		raised = step(-0.012, rq.x);
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.006, abs(rq.x + 0.014)));
	}
	if (vest > 0.5) {
		// Its buttons, and the shade under the coat's edge.
		float button = 1.0 - smoothstep(0.0045, 0.006, length(vec2(rq.x, (fract(rq.y / 0.052) - 0.5) * 0.052)));
		c = mix(c * (1.0 - 0.35 * smoothstep(gap - 0.014, gap, abs(rq.x))), vec3(0.45, 0.36, 0.18), button);
	}
	// And in the cloth's shadow: a knee that comes through the skirt mid-stride,
	// lit as if out in the open, showed as a pale patch on it.
	float under = (v_rest.w < 0.5 && hem > 0.0) ? step(hem + 0.03, rq.y) * (r.y + r.z) * (1.0 - hide) : 0.0;
	under *= 1.0 - open_front * step(0.0, rq.z) * step(abs(rq.x), 0.098);
	c = mix(c, coat * 0.55, under);
	// Cuffs where the sleeve meets the wrist; a stock wrapped at the throat.
	float cuff = on_arm ? step(0.655, along) * (1.0 - step(0.728, along)) * has_cuffs : 0.0;
	c = mix(c, facing, cuff);
	c *= 1.0 - (on_arm ? 0.45 * (1.0 - smoothstep(0.0, 0.006, abs(along - 0.652))) * (1.0 - hide) : 0.0);
	if (leg) {
		c = mix(c, strap * 0.8, step(0.478, rq.y) * (1.0 - step(0.494, rq.y)));
		// The seam down the outside of the legging, and its shade over the shoe.
		c *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.004, abs(rq.z + 0.012))) * step(0.12, rq.y) * step(rq.y, 0.478);
		if (rq.y < 0.112) {
			c = mix(legs * 0.72, vec3(0.05, 0.04, 0.03), step(rq.y, 0.016));
		}
		c *= 1.0 - 0.45 * smoothstep(0.070, 0.112, rq.y) * (1.0 - step(0.112, rq.y));
	}
	// Shot-pouch belt, shoulder to opposite hip, front and back (per pixel: the
	// mannequin's torso triangles are too big to carry a thin band per vertex).
	float belt = 1.0 - smoothstep(0.022, 0.025, abs(rq.x - 0.098 - (rq.y - 1.475) * 0.60));
	c = mix(c, strap, has_kit * belt * step(along, 0.215) * step(1.03, rq.y) * step(v_rest.w, 2.5));
	float code = floor(v_rest.w + 0.01);
	float stock_band = step(4.5, code) * step(code, 5.5);
	if (code == 3.0) {
		// The belt: dark leather, a line of stitching, a brass buckle in front.
		c = strap * 0.75;
		c *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.002, abs(abs(rq.y - 1.045) - 0.017)));
		vec2 b = abs(rq.xy - vec2(0.0, 1.045));
		if (rq.z > 0.0 && has_kit > 0.5 && max(b.x / 0.026, b.y / 0.021) < 1.0 && max(b.x / 0.018, b.y / 0.013) > 1.0) c = vec3(0.50, 0.38, 0.16);
	} else if (code == 6.0) {
		// The dressed side out, its edges left dark; the hair is on the inside.
		c = robe * (0.94 + 0.10 * noise(rq.xy * 14.0));
		if (fract(v_rest.w) > 0.1 && fract(v_rest.w) < 0.9) c = vec3(0.20, 0.12, 0.07) * (1.3 + 0.9 * noise(rq.xy * 90.0));
		else c = mix(c, vec3(0.13, 0.08, 0.045), step(rq.y, 0.545) + step(0.222, abs(rq.x)) * step(rq.y, 1.3));
	} else if (code == 4.0) {
		c = facing;
	} else if (quilled > 0.5 && !leg && r.w < 0.5) {
		// Dyed quills sewn flat: down each sleeve, across the yoke, round the hem.
		float band = on_arm ? step(abs(rq.z + 0.07), 0.016) * step(0.27, along) * step(along, 0.64) * step(1.45, rq.y)
				: (code == 1.0 ? step(abs(rq.y - hem - 0.055), 0.013) : step(0.5, 1.0 - step(0.012, abs(rq.y - 1.36))) * step(code, 2.5));
		float run = on_arm ? along : (code == 1.0 ? atan(rq.x, rq.z + 0.02) * 0.2 : rq.x);
		vec3 dyed = mix(vec3(0.86, 0.80, 0.66), vec3(0.50, 0.10, 0.07), step(0.5, fract(run * 22.0)));
		dyed = mix(dyed, vec3(0.62, 0.42, 0.08), step(0.80, fract(run * 11.0)));
		c = mix(c, dyed, band);
	} else if (code == 5.0) {
		c = stock * (1.0 - linen * 0.07 * (1.0 - sin(rq.y * 300.0 + rq.x * 30.0)));
	}
	// The body of the coat in the light: broad soft creases, darker low in the folds.
	float bulge = wrinkles(rq, code, on_arm, leg) * (1.0 - r.w) + 0.002 * raised * (1.0 - r.w) + 0.002 * cuff + 0.002 * bright;
	c *= 0.90 + 28.0 * (bulge - 0.002 * raised - 0.002 * cuff) * (1.0 - r.w) + 0.10 * r.w;
	float crease = sin(rq.y * 34.0 + sin(rq.x * 21.0) * 2.2 + rq.z * 9.0) * sin(rq.x * 13.0 + rq.y * 7.0);
	c *= 1.0 + 0.055 * crease * (1.0 - r.w) * step(code, 2.5);
	// Woven grain on cloth only.
	float cloth = 1.0 - r.w;
	vec2 g = UV * 900.0;
	float weave = (hash(floor(g)) - 0.5) * 0.08 + (sin(g.x * 3.14) * sin(g.y * 3.14)) * 0.03;
	c *= 1.0 + weave * cloth;
	// Where cloth meets cloth: the legs in the shade just under the hem, the
	// inside of a skirt or cape in its own shadow.
	if (hem > 0.0 && v_rest.w < 0.5 && hide < 0.5) {
		c *= 1.0 - 0.38 * smoothstep(hem - 0.16, hem - 0.01, v_rest.y) * (1.0 - smoothstep(hem + 0.02, hem + 0.05, v_rest.y)) * (r.y + r.z);
	}
	if (fract(v_rest.w) > 0.1 && fract(v_rest.w) < 0.9) {
		c *= 0.55;
	}
	// The cape's edge cut into a fringe (Clothes.cape_reach), and its shade on
	// the frock beneath it.
	float down = length(vec2(rq.x, (1.50 - rq.y) * 1.25));
	if (code == 2.0) {
		float round_it = atan(rq.x, 1.52 - rq.y) * step(0.0, rq.z + 0.03) + atan(rq.x, 1.52 - rq.y) * (1.0 - step(0.0, rq.z + 0.03));
		float strand = abs(fract(round_it * 26.0) - 0.5) * 2.0;
		if (down > 0.333 || (down > 0.303 && strand > 0.62) || rq.y < 1.15) {
			discard;
		}
		c *= 1.0 - 0.28 * (1.0 - smoothstep(0.0, 0.003, abs(down - 0.296)));
		c *= down > 0.303 ? 0.88 : 1.06;
	} else if (caped > 0.5 && code == 0.0) {
		c *= 1.0 - 0.38 * (1.0 - smoothstep(0.325, 0.375, down)) * step(1.12, rq.y) * (1.0 - r.w);
	}
	if (strands > 0.5 && code == 1.0) {
		// Cedar bark beaten soft and hung in strings from the waist, each its own length.
		float at = UV.x * 44.0;   // round him, the whole skirt being 3 wide
		float which = hash(vec2(floor(at), 3.0));
		float edge = abs(fract(at) - 0.5) * 2.0;
		if (rq.y < hem + 0.075 * which || (edge > 0.80 && rq.y < hem + 0.17)) discard;
		c *= (0.78 + 0.46 * which) * (1.0 - 0.45 * smoothstep(0.55, 1.0, edge));
	}
	if (code == 5.0 && linen < 0.5) c *= 1.11;   // his own neck, as light as the rest of him
	float skinned = max(r.w, stock_band * (1.0 - linen));   // a bare throat is skin
	ALBEDO = c * cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// Light the wrinkles: tilt the normal by the slope of what stands off it
	// (Mikkelsen's surface gradient), fading before it is finer than a pixel.
	float near = 1.0 - smoothstep(7.0, 20.0, -VERTEX.z);
	if (near > 0.0) {
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 r1 = cross(py, NORMAL);
		vec3 r2 = cross(NORMAL, px);
		float det = dot(px, r1);
		vec3 grad = sign(det) * (dFdx(bulge) * r1 + dFdy(bulge) * r2);
		vec3 bent = normalize(abs(det) * NORMAL - clamp(near, 0.0, 1.0) * grad);
		NORMAL = normalize(mix(NORMAL, bent, 0.85));
	}
	// Blacked boots take a polish; wool and buckskin do not.
	float boot = (leg && rq.y < 0.478 && dot(legs, vec3(0.333)) < 0.03) ? 1.0 : 0.0;
	ROUGHNESS = mix(0.95, 0.62, skinned) - (code == 3.0 ? 0.35 : 0.0) - 0.45 * boot - 0.6 * bright;
	METALLIC = 0.7 * bright;
	SPECULAR = mix(0.15, 0.35, skinned) + 0.25 * boot;   // linen, not wet skin
	// A little light through ears and fingers.
	BACKLIGHT = skin * vec3(0.20, 0.10, 0.07) * skinned;
}
