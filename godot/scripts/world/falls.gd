class_name Falls
extends RefCounted
## Where the river comes over a ledge ("falls" in the ground's own file: where,
## and how far down). The water above the lip is a second river at its own
## height (Water.build); this is the water on its way down, and the mist.


static func lip(terrain: Terrain, z: float) -> float:
	## How far east the ledge comes at this z. tools/build_drawn_terrain.py has the same.
	return float(terrain.meta["falls"]["x"]) + 7.0 * sin(z * 0.055) + 3.0 * sin(z * 0.19)


static func build(terrain: Terrain) -> Node3D:
	var n := Node3D.new()
	n.name = "Falls"
	var drop := float(terrain.meta["falls"]["drop"])
	# The water's edge on each side, at the lip.
	var zs := PackedFloat32Array()
	var z := 0.0
	while z < Terrain.SIZE:
		if terrain.river_distance(lip(terrain, z), z) < terrain.river_half_width() + 2.5:
			zs.append(z)
		z += 1.0
	if zs.is_empty():
		return n
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 18
	for i in zs.size():
		for r in ROWS + 1:
			var t := float(r) / ROWS
			# Level off the ledge, then thrown out and down.
			var fell := t * t * (1.0 - 0.15 * t) / 0.85
			var out := 7.0 * t * (1.0 - 0.25 * t) + 0.8 * sin(zs[i] * 0.31) * t
			st.set_uv(Vector2(zs[i], fell))
			st.add_vertex(Vector3(lip(terrain, zs[i]) - 2.0 + out, lerpf(drop - 0.33, -0.6, fell), zs[i]))
	for i in zs.size() - 1:
		for r in ROWS:
			var a := i * (ROWS + 1) + r
			var b := a + ROWS + 1
			for k in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/waterfall.gdshader")
	st.set_material(m)
	var sheet := MeshInstance3D.new()
	sheet.mesh = st.commit()
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(sheet)
	var veil := FallsVeil.new()
	veil.build(Vector3(lip(terrain, zs[zs.size() / 2]) + 2.0, 0.0, zs[zs.size() / 2]), drop, float(zs.size()))
	n.add_child(veil)
	# Spray: boiling at the foot, and a slow cloud standing over it.
	for i in 5:
		var at := zs[int(lerpf(zs.size() * 0.08, zs.size() * 0.92, i / 4.0))]
		n.add_child(_mist(Vector3(lip(terrain, at) + 7.0, 1.0, at), 44, 3.5, 9.0, 3.6, 0.5))
	for i in 2:
		var at := zs[int(zs.size() * (0.3 + 0.4 * i))]
		n.add_child(_mist(Vector3(lip(terrain, at) + 12.0, 7.0, at), 30, 11.0, 24.0, 9.0, 0.2))
	return n


static func _mist(at: Vector3, count: int, small: float, big: float, life: float, thick: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = at
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(Vector3(-40, -12, -40), Vector3(90, 60, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.5, 0.6, 11.0)
	pm.direction = Vector3(0.7, 1.0, 0.0)
	pm.spread = 30.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.4
	pm.gravity = Vector3(0.5, -0.25, 0.0)
	pm.scale_min = small
	pm.scale_max = big
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, thick))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	p.process_material = pm
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_texture = Props.puff_texture()
	m.albedo_color = Color(0.93, 0.95, 0.97)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 3.0
	q.material = m
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
