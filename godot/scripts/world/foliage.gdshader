shader_type spatial;
render_mode cull_disabled;
// Wind for the Quaternius trees, bushes and plants: the whole plant bends from
// the ground up (bark and leaves together, so leaves stay on their branches),
// leaves flutter, light shines through them, and each plant is tinted a little
// differently so a grove doesn't look copy-pasted.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut = 0.5;
uniform float sway = 0.25;          // metres of bend at the top
uniform float plant_height = 8.0;   // local height of the top
uniform float flutter = 1.0;        // 0 for bark
uniform float translucency = 0.35;  // 0 for bark
uniform float variation = 0.12;
uniform float base_shade = 0.7;
uniform float bark = 0.0;           // 1 on trunks: cottonwood bark is deeply furrowed
uniform float bark_grey = 0.0;
uniform float bole = 1.0;           // how far in the trunk is drawn at the ground (1 = as modelled)      // how far a trunk is drained toward grey (the kit's bark runs orange)
uniform float give_way = 0.0;       // 1 on leaves: pressed flat as the camera backs into a low plant
// Where a plant stands decides how far it has cured: the MultiMesh carries that
// per instance in COLOR.r, 0 for a green swale and 1 for the burnt-off upland.
// The kit's grass is spring green, and no tint multiplied over spring green
// gives straw (it only goes lime), so grass is repainted from the texture's
// light and dark between the prairie field's own green and gold.
uniform float repaint = 0.0;
global uniform vec3 grass_gold;
global uniform vec3 grass_green;
uniform float turns = 0.0;         // 1 on leaves that colour in the fall
global uniform vec4 leaf_turn;     // the colour, and how many have
global uniform float wind_strength;     // darken toward the ground (fake occlusion)

varying float v_cure;
varying float v_turned;
varying float v_height;
varying vec3 v_tint;
varying vec3 v_local;
#include "res://scripts/world/cloud_shadow.gdshaderinc"
#include "res://scripts/world/snow.gdshaderinc"

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	// A slimmer bole: drawn in toward the axis at the foot, not at all a third
	// of the way up where the limbs go. Before anything else reads VERTEX.
	VERTEX.xz *= mix(bole, 1.0, smoothstep(0.0, plant_height * 0.34, VERTEX.y));
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / plant_height, 0.0, 1.0);
	float gust = sin(TIME * 0.45 + origin.x * 0.011 + origin.z * 0.008) * 0.5 + 0.5;
	float w = clamp(wind_strength, 0.0, 4.0);
	float bend = sin(TIME * (1.3 + w * 0.5) + origin.x * 0.21 + origin.z * 0.17) * (0.35 + 0.9 * gust);
	vec3 disp = vec3(1.0, 0.0, 0.55) * bend * sway * w * h * h;
	float leaf = sin(TIME * 6.5 + world.x * 1.7 + world.y * 2.3 + world.z * 1.3);
	disp += vec3(leaf, leaf * 0.5, -leaf) * 0.035 * flutter * w * h * (0.5 + gust);
	// World-space push back into local space (instances are rotated, stretched and leaning).
	VERTEX += inverse(mat3(MODEL_MATRIX)) * disp;
	// A tuft of bar grass two metres off still stands taller than the lens is
	// high, and its blades came out as green slabs across half the screen; the
	// dither in fragment() only reaches the last metre or so. Low plants are
	// pressed down toward their root as the camera comes over them instead.
	// Low means low as it stands, after its instance scale: the models come in
	// at all sizes and are scaled down to tufts.
	float stands = plant_height * length(MODEL_MATRIX[1].xyz);
	float low = give_way * (1.0 - smoothstep(2.0, 3.0, stands));
	if (low > 0.0) {
		vec3 eye = CAMERA_POSITION_WORLD - origin;
		float near_lens = smoothstep(2.8, 1.2, length(eye));
		VERTEX *= 1.0 - near_lens * 0.9 * low;
	}

	float r = hash(origin.xz);
	float g = hash(origin.zx + 7.7);
	v_tint = vec3(1.0 + (r - 0.5) * variation * 2.0, 1.0 + (g - 0.5) * variation * 1.5, 1.0 - (r - 0.5) * variation);
	v_cure = COLOR.r;
	v_turned = turns * smoothstep(1.0 - leaf_turn.a, 1.15 - leaf_turn.a, hash(origin.xz * 0.37) + h * 0.1);
	v_height = h;
	v_local = VERTEX;
}

global uniform float night_amount;

void fragment() {
	// Leaves right against the lens come apart, so a low bough never blacks out the view.
	if (bark < 0.5 && plant_height > 5.0) {
		float lens = smoothstep(1.5, 5.0, length(VERTEX));
		if (lens < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;
	}
	// Thinned out right in front of the lens. The camera rides a spring arm
	// behind the Leader and backs into whatever stands there; a blade or a leaf
	// a hand's breadth away fills half the screen as a flat green slab. A
	// screen-door dither, so it costs a discard and no sorting.
	float lens = smoothstep(0.5, 1.4, -VERTEX.z);
	if (lens < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > lens) {
		discard;
	}
	vec4 tex = texture(albedo_tex, UV);
	vec3 c = tex.rgb * tint.rgb * v_tint;
	if (repaint > 0.5) {
		float shade = clamp(dot(tex.rgb, vec3(0.3, 0.59, 0.11)) / 0.42, 0.45, 1.5);
		c = mix(grass_green, grass_gold, v_cure) * shade * v_tint;
	}
	if (bark < 0.5) c = mix(c, leaf_turn.rgb * clamp(dot(tex.rgb, vec3(0.3, 0.59, 0.11)) / 0.16, 0.5, 1.5) * v_tint, v_turned * 0.9);
	c *= mix(base_shade, 1.08, smoothstep(0.0, 0.6, v_height));
	float leafless = 1.0;
	if (snow > 0.001) {
		float bareness = smoothstep(0.0, 0.25, snow);
		if (bark < 0.5) {
			// The leaves are down. A few hang on, brown; low growth stands dead.
			vec2 leaf_at = floor(v_local.xz * 9.0) + floor(v_local.y * 9.0) * 7.0;
			leafless = mix(1.0, step(bareness * 0.80, snow_hash(leaf_at)), step(2.0, plant_height));
			c = mix(c, vec3(0.42, 0.33, 0.21) * (0.6 + 0.8 * dot(tex.rgb, vec3(0.3, 0.59, 0.11))), bareness);
		}
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		c = mix(c, vec3(0.84, 0.87, 0.92), snow * 0.9 * smoothstep(0.35, 0.75, wn.y + (snow_noise(wp.xz * 3.0 + wp.y) - 0.5) * 0.4));
	}
	if (bark > 0.5) {
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(1.0, 0.95, 0.88), bark_grey);
		// Furrows running up the trunk, deeper and wider low down, as a mature
		// cottonwood's bark is: the texture alone reads as painted-on card.
		float around = atan(v_local.x, v_local.z);
		float furrow = sin(around * 26.0 + v_local.y * 1.4) * 0.5 + 0.5;
		furrow = pow(furrow, 1.6);
		float grain = hash(vec2(floor(around * 22.0), floor(v_local.y * 6.0))) * 0.5;
		float depth = mix(0.22, 0.42, 1.0 - smoothstep(0.0, 0.5, v_height));
		c *= 1.0 - (1.0 - furrow) * depth - grain * 0.06;
	}
	// Moonlight, as on the grass: leaves green in the dark sat oddly beside a
	// prairie gone grey. Dusk keeps its colour.
	float moonlit = smoothstep(0.55, 1.0, night_amount);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(lum) * vec3(0.82, 0.9, 1.08), moonlit * 0.75);
	ALBEDO = c * cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	// Mip levels average leaf alpha toward the cut, so distant canopies would
	// dissolve into bare branches; boost alpha as the mip level climbs.
	float lod = textureQueryLod(albedo_tex, UV).x;
	ALPHA = tex.a * (1.0 + max(lod, 0.0) * 0.28) * leafless;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = c * translucency * (1.0 - moonlit * 0.7);
}
