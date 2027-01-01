shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// A flake: a soft dot turned to the eye, never smaller than a pixel or so.
uniform vec4 tint : source_color = vec4(0.92, 0.94, 0.98, 0.85);

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	float dist = length(CAMERA_POSITION_WORLD - centre);
	float size = 0.022 + dist * 0.0016;
	vec4 eye = VIEW_MATRIX * vec4(centre, 1.0);
	eye.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * eye;
	COLOR.a = smoothstep(1.0, 3.0, dist) * (1.0 - smoothstep(20.0, 30.0, dist));
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * COLOR.a * (1.0 - smoothstep(0.25, 0.5, length(UV - 0.5)));
}
