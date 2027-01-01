class_name Lodges
extends RefCounted
## A camp of skin lodges: tilted cones of sewn buffalo hide over pine poles, set
## in a ring open to the east, with one larger for councils (docs/research/dress-of-the-nations.md).
## A Region asks for it with "lodges": {"at", "count", "radius"}.

const HIDE := Color(0.80, 0.73, 0.59)
const SMOKED := Color(0.42, 0.31, 0.21)
const POLE := Color(0.42, 0.31, 0.20)
const SEG := 28

static var _made := {}


static func camp_circle(terrain: Terrain, spec: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Lodges"
	var mid: Vector3 = terrain.points[str(spec["at"])]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1804
	# The great lodge stands inside the ring, at the back of it.
	_stand(n, terrain, mid + Vector3(-9, 0, 0), 1.75, rng, mid + Vector3(40, 0, 0))
	var count := int(spec["count"])
	var ring := float(spec["radius"])
	for i in count:
		# Two deep, leaving the way in from the east clear.
		var row := i % 2
		var a := lerpf(0.42, TAU - 0.42, float(i) / (count - 1))
		var r := ring * (0.80 if row == 0 else 1.08) + rng.randf_range(-2.0, 2.0)
		var p := mid + Vector3(cos(a) * r, 0, sin(a) * r * 0.72)
		if terrain.walkable(p.x, p.z):
			_stand(n, terrain, p, rng.randf_range(0.88, 1.14), rng, mid)
	return n


static func _stand(n: Node3D, terrain: Terrain, p: Vector3, size: float, rng: RandomNumberGenerator, door_to: Vector3) -> void:
	var at := terrain.on_ground(p.x, p.z)
	var lodge := StaticBody3D.new()
	lodge.position = at - Vector3(0, 0.08, 0)
	lodge.rotation.y = atan2(door_to.x - p.x, door_to.z - p.z)
	lodge.scale = Vector3.ONE * size
	var skin := MeshInstance3D.new()
	var kind := rng.randi_range(0, 3)
	if not _made.has(kind):
		_made[kind] = _lodge(kind)
	skin.mesh = _made[kind]
	lodge.add_child(skin)
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 2.25
	c.height = 5.0
	shape.shape = c
	shape.position.y = 2.5
	lodge.add_child(shape)
	n.add_child(lodge)
	if rng.randf() < 0.14 or size > 1.5:
		var smoke := Props.village_smoke()
		smoke.amount = 26
		smoke.scale = Vector3.ONE * 0.22
		smoke.position = at + Vector3(0, 5.7 * size, 0)
		n.add_child(smoke)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color) -> void:
	# a and b below, c and d above.
	for v in [[a, ca], [b, ca], [c, cb], [a, ca], [c, cb], [d, cb]]:
		st.set_color(v[1])
		st.add_vertex(v[0])


static func _lodge(kind: int) -> ArrayMesh:
	## Built at life size: about five metres across and five and a half high.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + kind
	var tall := 5.0
	var apex := Vector3(0, tall + 0.35, 0.45)   # leans back from the door: steeper behind
	apex.z = -0.35
	var rows := [0.0, 0.05, 0.25, 0.45, 0.65, 0.80, 0.93]
	var tint := HIDE.darkened(0.05 * kind)
	var ring := func(t: float, k: int) -> Vector3:
		var ang := TAU * k / SEG
		# Drawn tight over the poles, so flat between one and the next.
		var rib := 1.0 - 0.035 * (1.0 - absf(cos(ang * 7.0)))
		var foot := Vector3(sin(ang) * 2.45 * rib, 0.0, cos(ang) * 2.6 * rib)
		return foot.lerp(apex, t)
	for r in rows.size() - 1:
		for k in SEG:
			var ca := tint.lerp(SMOKED, smoothstep(0.55, 1.0, float(rows[r])) * 0.85).darkened(0.10 * (1.0 - smoothstep(0.0, 0.08, float(rows[r]))) + 0.03 * ((k / 4 + r) % 2))
			var cb := tint.lerp(SMOKED, smoothstep(0.55, 1.0, float(rows[r + 1])) * 0.85).darkened(0.03 * ((k / 4 + r) % 2))
			st.set_smooth_group(1)
			_quad(st, ring.call(rows[r], k), ring.call(rows[r], k + 1), ring.call(rows[r + 1], k + 1), ring.call(rows[r + 1], k), ca, cb)
	# The door, a skin over an oval, and the pins up the seam above it.
	var front := func(t: float, x: float, out: float) -> Vector3:
		var foot := Vector3(x, 0.0, 2.6 + out)
		return foot.lerp(Vector3(x, apex.y, apex.z + out), t)
	st.set_smooth_group(-1)
	for i in 8:
		var t0 := 0.05 + 0.24 * i / 8.0
		var t1 := 0.05 + 0.24 * (i + 1) / 8.0
		var w0 := 0.50 * sqrt(maxf(0.0, 1.0 - pow((t0 - 0.17) / 0.125, 2.0)))
		var w1 := 0.50 * sqrt(maxf(0.0, 1.0 - pow((t1 - 0.17) / 0.125, 2.0)))
		_quad(st, front.call(t0, -w0, 0.05), front.call(t0, w0, 0.05), front.call(t1, w1, 0.05), front.call(t1, -w1, 0.05), tint.darkened(0.42), tint.darkened(0.42))
	for i in 7:
		var t := 0.36 + i * 0.065
		_quad(st, front.call(t, -0.13, 0.05), front.call(t, 0.13, 0.05), front.call(t + 0.006, 0.13, 0.05), front.call(t + 0.006, -0.13, 0.05), POLE, POLE)
	# The smoke flaps, held open to either side of the hole.
	for side in [-1.0, 1.0]:
		var root_low: Vector3 = front.call(0.74, side * 0.06, 0.06)
		var root_top: Vector3 = front.call(0.95, side * 0.05, 0.10)
		var ear_top := root_top + Vector3(side * 0.62, 0.34, 0.26)
		var ear_low := root_low + Vector3(side * 0.50, 0.05, 0.16)
		_quad(st, root_low, ear_low, ear_top, root_top, SMOKED.lightened(0.15), SMOKED.lightened(0.05))
	# Pole ends standing out of the top.
	for k in 13:
		var ang := TAU * (k + 0.4) / 13.0
		var dir := (apex - Vector3(sin(ang) * 2.45, 0, cos(ang) * 2.6)).normalized()
		var from := apex - dir * 0.5
		var to := apex + dir * rng.randf_range(0.9, 1.5)
		for s in 4:
			var o0 := Vector3(sin(TAU * s / 4.0), 0, cos(TAU * s / 4.0)) * 0.035
			var o1 := Vector3(sin(TAU * (s + 1) / 4.0), 0, cos(TAU * (s + 1) / 4.0)) * 0.035
			_quad(st, from + o0, from + o1, to + o1 * 0.6, to + o0 * 0.6, POLE, POLE.lightened(0.15))
	st.index()
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Hide scraped thin lets a little of the sun through.
	m.backlight_enabled = true
	m.backlight = Color(0.22, 0.17, 0.10)
	st.set_material(m)
	return st.commit()
