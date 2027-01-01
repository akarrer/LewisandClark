shader_type spatial;
render_mode cull_disabled;
// Prairie grass blades: tawny-to-green by patch and bottomland, dark at the root,
// sun-bleached tips, bending in rolling gusts that travel across the prairie.

uniform vec3 gold : source_color = vec3(0.72, 0.62, 0.30);
uniform vec3 green : source_color = vec3(0.40, 0.52, 0.22);
uniform vec3 bottom_green : source_color = vec3(0.30, 0.46, 0.20);
uniform float damp = 0.0;            // a wet coast: nothing cures
uniform vec3 root : source_color = vec3(0.30, 0.30, 0.16);
uniform float floodplain_y = 1.2;
uniform float wind = 0.22;
global uniform float wind_strength;
global uniform float wetness;

varying float v_t;
varying float v_tone;
varying vec3 v_col;
#include "res://scripts/world/prairie.gdshaderinc"
#include "res://scripts/world/cloud_shadow.gdshaderinc"
#include "res://scripts/world/snow.gdshaderinc"

void vertex() {
	float t = UV.y;  // 0 root .. 1 tip
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Gust bands rolling across the land.
	float band = sin(dot(world.xz, vec2(0.08, 0.05)) - TIME * 1.6) * 0.5 + 0.5;
	float w = wind * clamp(wind_strength, 0.0, 4.0);
	float sway = (sin(TIME * (2.4 + wind_strength) + origin.x * 0.9 + origin.z * 0.7) * 0.35 + band * 0.9) * w * t * t;
	vec3 disp = vec3(0.8, -0.15 * band * t, 0.5) * sway;
	mat3 m = mat3(MODEL_MATRIX);
	float s2 = max(dot(m[0], m[0]), 0.0001);
	VERTEX += transpose(m) * disp / s2;
	// Pressed down when the camera backs into a clump. It rides a spring arm
	// behind the Leader, and a blade a hand's breadth from the lens fills half
	// the screen as a flat green slab. Done here and not with a discard, which
	// would cost the whole prairie its early depth test.
	vec3 eye = CAMERA_POSITION_WORLD - origin;
	float near_lens = smoothstep(2.4, 0.8, length(eye));   // in 3D: a camera down in the grass counts
	VERTEX *= 1.0 - near_lens * 0.9;

	float r = INSTANCE_CUSTOM.x;
	float patch = INSTANCE_CUSTOM.z;
	float bottom = 1.0 - smoothstep(floodplain_y + 1.0, floodplain_y + 3.5, INSTANCE_CUSTOM.y);
	vec3 base = mix(gold, green, clamp(patch * 0.8 + (r - 0.5) * 0.6, 0.0, 1.0));
	base = mix(base, bottom_green, bottom * 0.6);
	// Species patchwork, sampled at the clump's root so a clump is one kind of grass.
	base = prairie_species(origin.xz, base, 1.0 - bottom);
	base = mix(base, vec3(0.085, 0.155, 0.045), damp * 0.8);
	v_col = base;
	v_t = t;
	v_tone = UV.x;
}

global uniform float night_amount;

void fragment() {
	// Each blade its own shade: a clump of one flat colour reads as a single
	// green shape, not as grass. Some lighter and drier, some darker and greener.
	vec3 blade = v_col * mix(0.78, 1.18, v_tone);
	blade = mix(blade, blade * vec3(1.08, 1.0, 0.82), smoothstep(0.6, 1.0, v_tone) * 0.6);   // drier, more straw
	blade = mix(blade, blade * vec3(0.9, 1.05, 0.92), smoothstep(0.35, 0.0, v_tone) * 0.5);  // greener at the heart
	vec3 c = mix(mix(root, blade, 0.3), blade, smoothstep(0.0, 0.55, v_t));
	c = mix(c, blade * 1.22 + vec3(0.05, 0.04, 0.0), smoothstep(0.75, 1.0, v_t));
	// By moonlight the eye sees no colour, and the blades -- turned up to the
	// sky, where the moon is -- stood out gold and brighter than the man.
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float moonlit = smoothstep(0.55, 1.0, night_amount);  // dusk keeps its gold
	c = mix(c, vec3(lum) * vec3(0.82, 0.9, 1.08), moonlit * 0.8) * mix(1.0, 0.62, moonlit);
	if (snow > 0.001) {
		// Dead stems standing out of it, buried at the foot and capped here and there.
		vec3 dead = mix(vec3(0.50, 0.42, 0.28), vec3(0.66, 0.57, 0.40), v_tone) * mix(1.0, 0.5, moonlit);
		c = mix(c, dead, smoothstep(0.0, 0.25, snow));
		c = mix(c, vec3(0.84, 0.87, 0.92) * mix(1.0, 0.45, moonlit), snow * max(1.0 - smoothstep(0.10, 0.42, v_t), 0.35 * step(0.72, v_tone) * smoothstep(0.5, 0.8, v_t)));
	}
	ALBEDO = c * cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * mix(1.0, 0.78, wetness);
	ROUGHNESS = mix(0.9, 0.55, wetness);
	SPECULAR = 0.15;
	BACKLIGHT = c * 0.4 * (1.0 - moonlit * 0.7);
	// Blades face up for soft, even lighting instead of flickering flat cards.
	NORMAL = mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.6);
}
