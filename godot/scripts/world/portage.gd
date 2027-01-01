class_name Portage
extends RefCounted
## What the Corps made to get past the Great Falls, and what it found there:
## canoes on wheels sawn from a cottonwood, the iron boat on its stage, and the
## frame of a great lodge somebody else had built
## (docs/research/great-falls-portage.md). A Region asks with "portage".

const ROUND := Color(0.58, 0.47, 0.33)
const BARK := Color(0.36, 0.30, 0.24)
const HIDE := Color(0.50, 0.38, 0.26)
const IRON := Color(0.20, 0.19, 0.19)
const POLE := Color(0.60, 0.54, 0.45)


static func build(terrain: Terrain, spec: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Portage"
	var sailed := true
	for at in spec.get("wagons", []):
		var w := _wagon(sailed)
		sailed = false
		_stand(terrain, w, str(at), 0.25)
		_solid(w, Vector3(7.5, 1.6, 1.9))
		n.add_child(w)
	if spec.has("iron_boat"):
		var b := _iron_boat()
		_stand(terrain, b, str(spec["iron_boat"]), 0.0)
		_solid(b, Vector3(11.0, 1.8, 2.0))
		n.add_child(b)
	if spec.has("stump"):
		var s := Node3D.new()
		s.add_child(Props.cylinder(0.36, 0.7, BARK, Vector3(2.6, 0.3, -1.2), 0.31))
		s.add_child(Props.cylinder(0.30, 0.02, ROUND, Vector3(2.6, 0.66, -1.2)))
		for i in 3:   # rounds sawn off it, leaning
			var wheel := _wheel(0.33)
			wheel.position = Vector3(1.0 - i * 0.16, 0.32, -2.4 - i * 0.1)
			wheel.rotation = Vector3(0.0, PI / 2.0 + 0.1 * i, 0.22)
			s.add_child(wheel)
		_stand(terrain, s, str(spec["stump"]), 0.0)
		n.add_child(s)
	if spec.has("spring"):
		n.add_child(_spring(terrain, str(spec["spring"])))
	if spec.has("canoe_yard"):
		n.add_child(_canoe_yard(terrain, str(spec["canoe_yard"])))
	if spec.has("lodge"):
		var l := _lodge()
		_stand(terrain, l, str(spec["lodge"]), 0.0)
		n.add_child(l)
	return n


static func _stand(terrain: Terrain, node: Node3D, at: String, lift: float) -> void:
	## On the ground there, lengthwise along the river.
	var p: Vector3 = terrain.points[at]
	node.position = terrain.on_ground(p.x, p.z) + Vector3(0, lift, 0)
	var down := terrain.downriver(p.x, p.z)
	node.rotation.y = atan2(down.z, -down.x)


static func _solid(node: Node3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position.y = size.y * 0.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	node.add_child(body)


static func _wheel(r: float) -> Node3D:
	## A slice of a tree, its face to +Z.
	var w := Node3D.new()
	var disc := Props.cylinder(r, 0.13, BARK)
	disc.rotation.x = PI / 2.0
	w.add_child(disc)
	for k in [[0.94, 0.0, ROUND], [0.62, 0.004, ROUND.darkened(0.12)], [0.52, 0.008, ROUND], [0.14, 0.05, BARK]]:
		var face := Props.cylinder(r * float(k[0]), 0.136 + float(k[1]) * 2.0, k[2])
		face.rotation.x = PI / 2.0
		w.add_child(face)
	return w


static func _wagon(sail: bool) -> Node3D:
	var n := Node3D.new()
	var canoe := Boats.hull_mesh(8.4, 1.0, 0.55, ROUND.darkened(0.25), BARK, ROUND)
	canoe.position.y = 0.55
	n.add_child(canoe)
	for x in [-2.1, 2.1]:
		n.add_child(Props.box(Vector3(0.16, 0.16, 1.9), BARK, Vector3(x, 0.12, 0)))
		for side in [-1.0, 1.0]:
			var w := _wheel(0.38)
			w.position = Vector3(x, 0.12, side * 0.9)
			n.add_child(w)
	n.add_child(Props.box(Vector3(5.4, 0.12, 0.14), BARK, Vector3(0.6, 0.22, 0.34)))
	n.add_child(Props.box(Vector3(5.4, 0.12, 0.14), BARK, Vector3(0.6, 0.22, -0.34)))
	# What is in it, under oilcloth.
	n.add_child(Props.box(Vector3(2.2, 0.42, 0.66), Color(0.46, 0.40, 0.31), Vector3(-1.4, 0.95, 0)))
	n.add_child(Props.cylinder(0.24, 0.5, BARK.lightened(0.1), Vector3(0.4, 0.98, 0.0)))
	# The drag rope, let fall.
	n.add_child(Props.box(Vector3(3.0, 0.03, 0.03), Color(0.66, 0.58, 0.42), Vector3(5.4, -0.18, 0.1)))
	if sail:
		n.add_child(Props.cylinder(0.05, 3.6, POLE, Vector3(1.4, 2.3, 0)))
		var yard := Props.cylinder(0.035, 2.5, POLE, Vector3(1.46, 3.9, 0))
		yard.rotation.x = PI / 2.0
		n.add_child(yard)
		n.add_child(_sail(Vector3(1.48, 1.55, 0), 2.3, 2.35))
	return n


static func _sail(at: Vector3, wide: float, tall: float) -> MeshInstance3D:
	## Square, and bellied out toward the bow.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 8
	for j in N + 1:
		for i in N + 1:
			var u := float(i) / N
			var v := float(j) / N
			st.add_vertex(Vector3(0.55 * sin(PI * u) * sin(PI * (0.25 + 0.75 * (1.0 - v))), v * tall, (u - 0.5) * wide))
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			for k in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := Props.mat(Color(0.80, 0.75, 0.63))
	m = m.duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = at
	return mi


static func _iron_boat() -> Node3D:
	## Thirty-six feet of iron ribs in hides, up on logs over the drying fires.
	var n := Node3D.new()
	for x in [-3.6, -1.2, 1.2, 3.6]:
		var log := Props.cylinder(0.17, 2.8, BARK, Vector3(x, 0.17, 0))
		log.rotation.x = PI / 2.0
		n.add_child(log)
	var hull := Boats.hull_mesh(11.0, 1.5, 0.75, HIDE, HIDE.darkened(0.25), HIDE.lightened(0.12))
	hull.position.y = 0.72
	n.add_child(hull)
	# The ribs and the rail stand inside the skins.
	for i in 9:
		var x := -4.4 + i * 1.0
		for side in [-1.0, 1.0]:
			n.add_child(Props.box(Vector3(0.05, 0.5, 0.04), IRON, Vector3(x, 0.92, side * 0.63)))
		n.add_child(Props.box(Vector3(0.05, 0.04, 1.34), IRON, Vector3(x, 1.12, 0)))
	# Seams, blackened with charcoal and tallow.
	for i in 7:
		var x := -4.1 + i * 1.25
		for side in [-1.0, 1.0]:
			n.add_child(Props.box(Vector3(0.09, 0.56, 0.05), Color(0.11, 0.10, 0.09), Vector3(x, 0.84, side * 0.735)))
	for side in [-1.0, 1.0]:   # skins still to go on
		n.add_child(Props.box(Vector3(1.5, 0.16, 1.1), HIDE.darkened(0.1 if side > 0 else 0.25), Vector3(side * 2.0 - 1.0, 0.08, 2.9)))
	return n


static func _spring(terrain: Terrain, at: String) -> Node3D:
	## Blue water boiling up among rocks, and running off to the river.
	var n := Node3D.new()
	var p: Vector3 = terrain.points[at]
	var to := terrain.toward_river(p.x, p.z)
	var mid := terrain.on_ground(p.x + to.x * 5.0, p.z + to.z * 5.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/spring.gdshader")
	var top := mid.y + 0.16
	var pool := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(7.6, 7.6)
	disc.subdivide_width = 8
	disc.subdivide_depth = 8
	disc.material = m
	pool.mesh = disc
	pool.position = Vector3(mid.x, top, mid.z)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(pool)
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for i in 26:
		var a := TAU * i / 26.0
		var r := 3.55 + rng.randf_range(-0.2, 0.45)
		var out := Vector3(cos(a), 0, sin(a))
		if out.dot(to) > 0.9:
			continue   # where it runs out
		var q := mid + out * r
		var s := rng.randf_range(0.55, 1.15)
		var rock := Props.sphere(s * 0.5, Color(0.43, 0.38, 0.32).darkened(rng.randf() * 0.35), Vector3(q.x, terrain.height_at(q.x, q.z) + 0.12 * s, q.z), Vector3(1.25, 0.62, 0.95))
		rock.rotation.y = rng.randf() * TAU
		n.add_child(rock)
	return n


static func _lodge() -> Node3D:
	## Big cottonwood poles set round and leaning in to one another, bare.
	var n := Node3D.new()
	const R := 9.5
	for i in 16:
		var a := TAU * i / 16.0
		var foot := Vector3(cos(a) * R, -0.2, sin(a) * R)
		var head := Vector3(cos(a + 0.12) * 0.9, 9.2 + 0.5 * sin(i * 2.3), sin(a + 0.12) * 0.9)
		var pole := Props.cylinder(0.16, foot.distance_to(head), POLE.darkened(0.12 * fposmod(i * 0.37, 1.0)), (foot + head) * 0.5, 0.07)
		var up := (head - foot).normalized()
		var side := up.cross(Vector3.UP).normalized()
		pole.basis = Basis(side, up, side.cross(up))
		n.add_child(pole)
		if i % 2 == 0:
			var body := StaticBody3D.new()
			body.position = foot
			var shape := CollisionShape3D.new()
			var c := CylinderShape3D.new()
			c.radius = 0.3
			c.height = 3.0
			shape.shape = c
			body.add_child(shape)
			n.add_child(body)
	# Brush and dry sticks where the fire was.
	n.add_child(Props.cylinder(1.1, 0.06, Color(0.16, 0.14, 0.12), Vector3(0, 0.03, 0)))
	return n


static func _canoe_yard(terrain: Terrain, at: String) -> Node3D:
	## Canoe Camp, October 1805: five pines down, and a fire kept along the top
	## of each, the way the Nez Perce showed them, to save tired men and small axes.
	var yard := Node3D.new()
	yard.name = "CanoeYard"
	var p: Vector3 = terrain.points[at]
	var down := terrain.downriver(p.x, p.z)
	var back := Vector3(-down.z, 0, down.x)
	if terrain.river_distance(p.x + back.x * 5.0, p.z + back.z * 5.0) < terrain.river_distance(p.x, p.z):
		back = -back
	for i in 5:
		var q := p + back * (i - 2) * 3.4 + down * (1.6 if i % 2 else -1.6)
		var log := Node3D.new()
		log.position = terrain.on_ground(q.x, q.z)
		log.rotation.y = atan2(down.z, -down.x)
		if i < 2:   # done, and turned right side up
			log.add_child(Boats.hull_mesh(9.4, 1.0, 0.58, ROUND.darkened(0.12), ROUND.darkened(0.3), Color(0.13, 0.10, 0.08)))
			for x in [-3.0, 3.0]:
				log.add_child(Props.cylinder(0.12, 0.3, BARK, Vector3(x, 0.0, 0)))
		else:
			var trunk := Props.cylinder(0.46, 9.6, BARK if i == 4 else ROUND.darkened(0.15), Vector3(0, 0.42, 0), 0.38)
			trunk.rotation.z = PI / 2.0
			log.add_child(trunk)
			for x in [-4.81, 4.81]:
				var end := Props.cylinder(0.37, 0.02, ROUND.lightened(0.1), Vector3(x, 0.42, 0))
				end.rotation.z = PI / 2.0
				log.add_child(end)
			if i < 4:
				log.add_child(Props.box(Vector3(7.6, 0.10, 0.50), Color(0.05, 0.045, 0.04), Vector3(0, 0.82, 0)))
				for k in 16:
					var coal := Props.sphere(0.09, Color(0.08, 0.05, 0.04), Vector3(-3.5 + k * 0.47, 0.88, 0.14 * sin(k * 2.3)), Vector3(1.4, 0.6, 1))
					if k % 2 == 0:
						coal.material_override = Props.mat(Color(0.95, 0.34, 0.08), 0.9, 1.6)
					log.add_child(coal)
				var smoke := Props.hearth_smoke(1.0)
				smoke.position = Vector3(0, 0.9, 0)
				log.add_child(smoke)
		_solid(log, Vector3(9.2, 0.9, 1.0))
		yard.add_child(log)
	for i in 4:   # where they stood
		var q := p + back * (11.0 + 2.5 * (i % 2)) + down * (i * 5.0 - 8.0)
		var g := terrain.on_ground(q.x, q.z)
		yard.add_child(Props.cylinder(0.48, 0.7, BARK, g + Vector3(0, 0.25, 0), 0.43))
		yard.add_child(Props.cylinder(0.42, 0.02, ROUND, g + Vector3(0, 0.61, 0)))
	var chips := RandomNumberGenerator.new()
	chips.seed = 5
	for i in 70:
		var q := p + back * chips.randf_range(-9.0, 9.0) + down * chips.randf_range(-7.0, 7.0)
		var c := Props.box(Vector3(0.16, 0.02, 0.09), ROUND.lightened(chips.randf() * 0.25), terrain.on_ground(q.x, q.z) + Vector3(0, 0.02, 0))
		c.rotation.y = chips.randf() * TAU
		yard.add_child(c)
	return yard
