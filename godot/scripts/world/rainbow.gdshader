shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The bow that stands in the spray of a fall while the sun is on it.
global uniform float night_amount;
global uniform float cloud_cover;
uniform float strength = 0.0;
varying float v_sunward;

void vertex() {
	// Turned to whoever looks, about the upright only.
	vec3 to_eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	to_eye.y = 0.0;
	vec3 z = normalize(to_eye);
	// Only for whoever has the morning behind him and the water before him.
	v_sunward = smoothstep(0.15, 0.6, z.x) * smoothstep(14.0, 34.0, length(to_eye));
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float r = length(p);
	float h = (r - 0.80) / 0.15;              // 0 violet, inside .. 1 red, outside
	float band = smoothstep(0.0, 0.18, h) * smoothstep(1.0, 0.82, h);
	float hue = mix(0.78, 0.0, clamp(h, 0.0, 1.0));
	vec3 c = clamp(abs(mod(hue * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	c = mix(c, vec3(1.0), 0.12);
	float ends = smoothstep(0.0, 0.25, p.y) * (0.55 + 0.45 * smoothstep(0.9, 0.1, abs(p.x)));
	// Only a piece of it, low on the one side, where the spray is thickest.
	ends *= smoothstep(0.35, 0.75, p.x) * smoothstep(0.80, 0.35, p.y);
	ALBEDO = c * band * ends * strength * v_sunward * (1.0 - night_amount) * smoothstep(0.95, 0.55, cloud_cover);
}
