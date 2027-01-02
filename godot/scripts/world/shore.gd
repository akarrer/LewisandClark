class_name Shore
extends RefCounted
## The Pacific, and what stood and lay along it in the winter of 1805 to 1806:
## breakers, the salt works, a whale's bones, and the Clatsop's plank houses and
## canoes (docs/research/fort-clatsop-winter.md). A Region asks with "ocean" and
## "shore": {"houses": {"at", "count"}, "canoes", "salt_works", "whale"}.

const BOARD := Color(0.44, 0.38, 0.31)
const BONE := Color(0.86, 0.83, 0.74)
const CEDAR := Color(0.36, 0.24, 0.16)


static func edge(terrain: Terrain, z: float) -> float:
	## Where the sea stops on this line across the beach, going inland.
	var x := 2.0
	while x < 420.0 and terrain.height_at(x, z) < -0.35:
		x += 2.0
	return x


static func surf(terrain: Terrain) -> MeshInstance3D:
	## Three lines of breakers always coming in, and the wash running up the sand.
	const OUT := 95.0
	const ACROSS := 64
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	var z := -700.0
	while z <= 1000.0:
		rows.append([z, edge(terrain, clampf(z, 250.0, 1000.0)) + 9.0])
		z += 8.0
	# The line of the surf is smoother than the line of the sand.
	for turn in 3:
		for i in range(1, rows.size() - 1):
			rows[i][1] = (rows[i - 1][1] + rows[i][1] * 2.0 + rows[i + 1][1]) / 4.0
	for i in rows.size() - 1:
		for k in ACROSS:
			var a := pow(float(k) / ACROSS, 1.25)
			var b := pow(float(k + 1) / ACROSS, 1.25)
			var q := [[rows[i], a], [rows[i], b], [rows[i + 1], b], [rows[i], a], [rows[i + 1], b], [rows[i + 1], a]]
			for v in q:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[0][0] * 0.01, v[1]))
				st.add_vertex(Vector3(v[0][1] - OUT * v[1], Terrain.WATER_Y - 0.35, v[0][0]))
	var mi := MeshInstance3D.new()
	mi.name = "Surf"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/surf.gdshader")
	m.render_priority = 2   # over the water it breaks on
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	return mi


static func build(terrain: Terrain, spec: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Shore"
	var rng := RandomNumberGenerator.new()
	rng.seed = 1806
	if spec.has("houses"):
		var mid: Vector3 = terrain.points[str(spec["houses"]["at"])]
		var count := int(spec["houses"]["count"])
		for i in count:
			# A row along the back of the beach, doors to the sea.
			var p := mid + Vector3(rng.randf_range(-2.0, 2.0) + 9.0 * (i % 2), 0, (i - (count - 1) * 0.5) * 13.5)
			var h := StaticBody3D.new()
			h.position = terrain.on_ground(p.x, p.z) - Vector3(0, 0.25, 0)
			h.rotation.y = rng.randf_range(-0.12, 0.12)
			var mi := MeshInstance3D.new()
			mi.mesh = _house(i)
			h.add_child(mi)
			_block(h, Vector3(10.0, 3.0, 6.4))
			if i % 2 == 0:
				var smoke := Props.hearth_smoke(1.3)
				smoke.position.y = 3.5
				h.add_child(smoke)
			n.add_child(h)
	for at in spec.get("canoes", []):
		for i in 2:
			var c := canoe(i)
			var p: Vector3 = terrain.points[str(at)]
			var q := terrain.on_ground(p.x + i * 2.5, p.z + i * 3.4 - 1.7)
			c.position = q + Vector3(0, 0.22, 0)
			c.rotation.y = PI + rng.randf_range(-0.2, 0.2)
			_block(c, Vector3(8.0, 1.0, 1.2))
			n.add_child(c)
	if spec.has("salt_works"):
		n.add_child(_salt_works(terrain, terrain.points[str(spec["salt_works"])]))
	if spec.has("whale"):
		n.add_child(_whale(terrain, terrain.points[str(spec["whale"])], rng))
	return n


static func _block(body: Node3D, size: Vector3) -> void:
	var b: Node3D = body
	if not body is StaticBody3D:
		b = StaticBody3D.new()
		body.add_child(b)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	b.add_child(shape)


static func canoe(kind: int) -> Node3D:
	## Light, high at the bow to throw the sea off, and carved and painted there.
	var c := Node3D.new()
	c.name = "ClatsopCanoe"
	c.add_child(Boats.hull_mesh(9.2, 1.15, 0.62, Color(0.10, 0.09, 0.09), Color(0.13, 0.11, 0.10), Color(0.45, 0.19, 0.13)))
	var prow := Props.box(Vector3(0.95, 1.05, 0.14), Color(0.11, 0.10, 0.10), Vector3(4.35, 0.95, 0))
	prow.rotation.z = -0.35
	c.add_child(prow)
	# A beast sitting up on it, or a man.
	c.add_child(Props.box(Vector3(0.26, 0.62, 0.20), CEDAR, Vector3(4.50, 1.60, 0)))
	c.add_child(Props.sphere(0.17, CEDAR.lightened(0.08), Vector3(4.54, 2.02, 0), Vector3(1.15, 1.0, 0.9)))
	for side in [-1.0, 1.0]:
		c.add_child(Props.sphere(0.035, BONE, Vector3(4.68, 2.06, side * 0.07)))
		if kind == 0:
			c.add_child(Props.cylinder(0.035, 0.18, CEDAR, Vector3(4.47, 2.20, side * 0.09), 0.01))
	c.add_child(Props.box(Vector3(0.5, 0.75, 0.12), Color(0.11, 0.10, 0.10), Vector3(-4.45, 0.80, 0)))
	for i in 9:   # shells let into the gunwale
		for side in [-1.0, 1.0]:
			c.add_child(Props.sphere(0.03, BONE, Vector3(-3.2 + i * 0.7, 0.60, side * 0.60)))
	for i in 2:
		var paddle := Props.box(Vector3(1.5, 0.03, 0.13), CEDAR.lightened(0.15), Vector3(-1.0 + i * 1.9, 0.66, 0.1))
		paddle.rotation.y = 0.3 - 0.5 * i
		c.add_child(paddle)
	return c


static func _house(kind: int) -> ArrayMesh:
	## Split cedar boards stood on end round a sunk floor, two slopes of them for
	## a roof with a gap left along the ridge, and a low round-topped door.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + kind
	const L := 5.0
	const D := 3.2
	const WALL := 1.55
	const RIDGE := 3.1
	var board := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
		var col := BOARD.lerp(Color(0.56, 0.54, 0.50), rng.randf() * 0.8).darkened(rng.randf() * 0.28)
		for v in [[a, 0.25], [b, 0.25], [c, 0.0], [a, 0.25], [c, 0.0], [d, 0.0]]:
			st.set_color(col.darkened(v[1]))
			st.add_vertex(v[0])
	var n := 24
	for i in n:
		var x0 := lerpf(-L, L, float(i) / n)
		var x1 := lerpf(-L, L, (i + 1.12) / n)
		for side in [-1.0, 1.0]:
			var off: float = side * (D + 0.05 * (i % 2))
			board.call(Vector3(x0, -2.2, off), Vector3(x1, -2.2, off), Vector3(x1, WALL + 0.05, off), Vector3(x0, WALL + 0.05, off))
			var low: float = side * (D + 0.45)
			var lift := 0.05 * (i % 2) + rng.randf() * 0.03
			board.call(Vector3(x0, WALL - 0.12 + lift, low), Vector3(x1, WALL - 0.12 + lift, low), Vector3(x1, RIDGE + lift + 0.05 * side, side * 0.16), Vector3(x0, RIDGE + lift + 0.05 * side, side * 0.16))
	var m := 16
	for end in [-1.0, 1.0]:
		for i in m:
			var z0 := lerpf(-D, D, float(i) / m)
			var z1 := lerpf(-D, D, (i + 1.1) / m)
			var x: float = end * (L - 0.04 * (i % 2))
			var h0 := lerpf(RIDGE, WALL, absf(z0) / D)
			var h1 := lerpf(RIDGE, WALL, absf(z1) / D)
			board.call(Vector3(x, -2.2, z0), Vector3(x, -2.2, z1), Vector3(x, h1, z1), Vector3(x, h0, z0))
	# The door, in the end toward the sea, and the painted board round it.
	for k in 14:
		var a := TAU * k / 14.0
		var b := TAU * (k + 1) / 14.0
		for ring in [[0.62, Color(0.46, 0.16, 0.10), -0.07], [0.44, Color(0.05, 0.04, 0.03), -0.10]]:
			for v in [Vector3.ZERO, Vector3(0, sin(a) * 1.2, cos(a)), Vector3(0, sin(b) * 1.2, cos(b))]:
				st.set_color(ring[1])
				st.add_vertex(Vector3(-L + ring[2], 0.86, 0) + v * ring[0])
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


static func _salt_works(terrain: Terrain, p: Vector3) -> Node3D:
	## Kettles of sea water kept boiling day and night on a long oven of stones.
	var n := Node3D.new()
	n.position = terrain.on_ground(p.x, p.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 46:
		var side := -1.0 if i % 2 else 1.0
		var at := Vector3(side * 0.55 + rng.randf_range(-0.08, 0.08), 0.16 + 0.24 * ((i / 2) % 2), -2.5 + 5.0 * (i / 4) / 11.0)
		n.add_child(Props.sphere(rng.randf_range(0.20, 0.28), Color(0.34, 0.33, 0.32).darkened(rng.randf() * 0.25), at, Vector3(1.15, 0.8, 1.1)))
	for i in 5:
		var z := -2.1 + i * 1.05
		n.add_child(Props.cylinder(0.27, 0.34, Color(0.10, 0.10, 0.11), Vector3(0, 0.66, z), 0.33))
		n.add_child(Props.cylinder(0.30, 0.01, Color(0.66, 0.70, 0.70), Vector3(0, 0.81, z)))
		var coal := Props.sphere(0.22, Color(0.2, 0.06, 0.03), Vector3(0, 0.12, z), Vector3(1.3, 0.5, 1.5))
		coal.material_override = Props.mat(Color(0.95, 0.36, 0.08), 0.9, 1.6)
		n.add_child(coal)
	var smoke := Props.hearth_smoke(1.6)
	smoke.position = Vector3(0, 0.8, 0)
	n.add_child(smoke)
	for i in 14:   # driftwood for it
		var log := Props.cylinder(0.07 + 0.03 * (i % 3), 1.7, Color(0.58, 0.54, 0.48), Vector3(2.3 + 0.16 * (i % 4), 0.1 + 0.15 * (i / 4), -0.4 + 0.1 * (i % 5)))
		log.rotation.x = PI / 2.0
		n.add_child(log)
	n.add_child(Props.cylinder(0.24, 0.55, Color(0.45, 0.35, 0.24), Vector3(-1.7, 0.27, 1.0)))
	n.add_child(Props.cylinder(0.21, 0.02, Color(0.93, 0.93, 0.91), Vector3(-1.7, 0.56, 1.0)))
	return n


static func _whale(terrain: Terrain, p: Vector3, rng: RandomNumberGenerator) -> Node3D:
	## A hundred and five feet of bones, picked clean by the time Clark came to it.
	var n := Node3D.new()
	n.position = terrain.on_ground(p.x, p.z)
	n.rotation.y = PI * 0.5 + 0.25
	var lie := func(x: float, z: float) -> float:
		var w := n.transform * Vector3(x, 0, z)
		return terrain.height_at(w.x, w.z) - n.position.y
	for i in 42:
		var x := -12.0 + i * 0.66
		var big := lerpf(0.34, 0.10, maxf(0.0, (i - 14) / 27.0))
		n.add_child(Props.sphere(big, BONE.darkened(rng.randf() * 0.2), Vector3(x, lie.call(x, 0.0) + big * 0.8, 0.2 * sin(i * 0.25)), Vector3(0.85, 1, 1.1)))
	for i in 13:   # ribs, standing out of the sand
		var x := -9.5 + i * 1.0
		var tall := 3.1 * sin(PI * (i + 2.0) / 16.5)
		for side in [-1.0, 1.0]:
			if rng.randf() < 0.14:
				continue
			var last := Vector3(x, lie.call(x, 0.0) + 0.3, side * 0.25)
			for k in 7:
				var t := (k + 1) / 7.0
				var a := t * PI * 0.72
				var to := Vector3(x + t * 0.5, lie.call(x, 0.0) + 0.3 + tall * sin(a) * 0.95, side * (0.25 + tall * 0.62 * (1.0 - cos(a)) * 0.75))
				var bone := Props.cylinder(0.085, last.distance_to(to) * 1.08, BONE.darkened(rng.randf() * 0.12), (last + to) * 0.5, 0.075)
				var along := (to - last).normalized()
				bone.quaternion = Quaternion(Vector3.UP, along)
				n.add_child(bone)
				last = to
	for side in [-1.0, 1.0]:   # the jaws: two great bows of bone
		var last := Vector3(-12.5, lie.call(-12.5, 0.0) + 0.35, side * 0.9)
		for k in 9:
			var t := (k + 1) / 9.0
			var x := -12.5 - 6.5 * t
			var to := Vector3(x, lie.call(x, 0.0) + 0.25 + 0.4 * sin(PI * t), side * (0.9 + 1.0 * sin(PI * t * 0.85)))
			var bone := Props.cylinder(0.22, last.distance_to(to) * 1.1, BONE, (last + to) * 0.5, 0.19)
			bone.quaternion = Quaternion(Vector3.UP, (to - last).normalized())
			n.add_child(bone)
			last = to
	n.add_child(Props.sphere(1.05, BONE, Vector3(-12.8, lie.call(-12.8, 0.0) + 0.5, 0), Vector3(1.3, 0.7, 1.05)))
	return n
