class_name Adornments
extends RefCounted
## What the men of the Nations wear besides clothes: their long hair, feathers,
## necklaces of bear claws, and bows. Each from what was written at the time
## (docs/research/dress-of-the-nations.md); CorpsFigure._nation_dress deals them out.

static var _made := {}


static func add(f: CorpsFigure, skeleton: Skeleton3D) -> void:
	if f._outfit().get("claws", false):
		var claws := MeshInstance3D.new()
		claws.name = "BearClaws"
		claws.mesh = _kept("claws", _claws)
		f._hang(skeleton, "DEF-spine.003", Transform3D.IDENTITY, claws)
	if f.nation() == "yankton" and not f._armed():
		var bow := MeshInstance3D.new()
		bow.name = "Bow"
		bow.mesh = _kept("bow", _bow)
		f._hang(skeleton, "DEF-spine.003", Transform3D(Basis(Vector3.BACK, 0.42), Vector3(0.02, 1.22, -0.245 if f._cut() == "robe" else -0.185)), bow)


static func hair(f: CorpsFigure, head: Node3D) -> void:
	## Long and black and never cut, hanging down his back.
	var long := MeshInstance3D.new()
	long.name = "LongHair"
	long.mesh = _kept("hair", _long_hair)
	head.add_child(long)
	f.gait.loose.append({"node": long, "bone": -1, "at": Transform3D.IDENTITY, "pivot": Vector3(0, 0.10, -0.06), "ease": 1.6})
	for i in int(f._outfit().get("feathers", 0)):
		var feather := MeshInstance3D.new()
		feather.name = "Feather%d" % i
		feather.mesh = _kept("feather", _feather)
		feather.transform = Transform3D(Basis(Vector3.BACK, 0.30 - 0.55 * i) * Basis(Vector3.RIGHT, -0.55), Vector3(-0.014 + 0.030 * i, 0.190, -0.100))
		head.add_child(feather)


static func _kept(what: String, make: Callable) -> ArrayMesh:
	if not _made.has(what):
		_made[what] = make.call()
	return _made[what]


static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _done(st: SurfaceTool, rough := 0.85) -> ArrayMesh:
	st.index()
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(colour)
		st.set_smooth_group(1)
		st.add_vertex(v)


static func _long_hair() -> ArrayMesh:
	var st := _start()
	# y, half width, how far behind; from under the crown to between the shoulders.
	var rows := [[0.170, 0.084, 0.106], [0.120, 0.090, 0.116], [0.060, 0.092, 0.114], [0.010, 0.090, 0.108], [-0.035, 0.087, 0.110],
			[-0.080, 0.084, 0.122], [-0.125, 0.078, 0.133], [-0.165, 0.066, 0.139], [-0.190, 0.046, 0.140]]
	const SEG := 26
	var pts: Array = []
	for r in rows.size():
		var row: Array[Vector3] = []
		for k in SEG + 1:
			# From behind one ear round the back to the other.
			var a := lerpf(1.90, TAU - 1.90, float(k) / SEG)
			var lock := 1.0 + 0.030 * sin(k * 2.1) + 0.014 * sin(k * 4.7 + r)
			var ragged := 0.010 * sin(k * 2.1 + 1.0) * smoothstep(5.0, 8.0, float(r))
			row.append(Vector3(sin(a) * float(rows[r][1]) * lock, float(rows[r][0]) + ragged, cos(a) * float(rows[r][2]) * lock))
		pts.append(row)
	for r in rows.size() - 1:
		for k in SEG:
			var shade := 0.045 + 0.022 * (0.5 + 0.5 * sin(k * 2.1))
			_quad(st, pts[r][k], pts[r][k + 1], pts[r + 1][k + 1], pts[r + 1][k], Color(shade, shade * 0.92, shade * 0.92))
	return _done(st, 0.55)


static func _feather() -> ArrayMesh:
	## An eagle's tail feather, white with a dark end.
	var st := _start()
	var rows := [[0.0, 0.002], [0.03, 0.003], [0.045, 0.011], [0.09, 0.0145], [0.125, 0.0140], [0.126, 0.0140], [0.150, 0.0115], [0.168, 0.0]]
	for r in rows.size() - 1:
		var dark := r >= 5
		var c := Color(0.10, 0.08, 0.07) if dark else Color(0.90, 0.87, 0.80)
		for side in [-1.0, 1.0]:
			_quad(st, Vector3(0, rows[r][0], 0.0025), Vector3(side * rows[r][1], rows[r][0], -0.002), Vector3(side * rows[r + 1][1], rows[r + 1][0], -0.002), Vector3(0, rows[r + 1][0], 0.0025), c)
	return _done(st)


static func _spike(st: SurfaceTool, at: Vector3, along: Vector3, curl: Vector3, thick: float, c: Color) -> void:
	## A claw: fat at the root, bent, and sharp.
	var u := along.cross(curl).normalized()
	var v := u.cross(along).normalized()
	var last: Array[Vector3] = []
	for r in 5:
		var t := r / 4.0
		var mid := at + along * t + curl * t * t
		var ring: Array[Vector3] = []
		for k in 6:
			ring.append(mid + (u * cos(TAU * k / 6.0) + v * sin(TAU * k / 6.0)) * thick * sqrt(1.0 - t * 0.98))
		if r > 0:
			for k in 6:
				_quad(st, last[k], last[(k + 1) % 6], ring[(k + 1) % 6], ring[k], c)
		last = ring


static func _claws() -> ArrayMesh:
	## "Strings of the white bear's claws", three inches long, close together all the way round.
	var st := _start()
	const N := 25
	for i in N:
		var a := TAU * i / N
		var front := 0.5 + 0.5 * cos(a)
		var at := Vector3(sin(a) * lerpf(0.098, 0.128, front), lerpf(1.500, 1.415, front), lerpf(-0.10, 0.118, front) if absf(cos(a)) > 0.99 else -0.004 + cos(a) * (0.120 if cos(a) > 0.0 else 0.108))
		var out := Vector3(sin(a), 0, cos(a))
		_spike(st, at, out * 0.022 + Vector3.DOWN * 0.050, out * -0.012, 0.0085, Color(0.84, 0.77, 0.62))
		var b := TAU * (i + 0.5) / N
		var f2 := 0.5 + 0.5 * cos(b)
		_spike(st, Vector3(sin(b) * lerpf(0.098, 0.128, f2), lerpf(1.506, 1.421, f2), -0.004 + cos(b) * (0.120 if cos(b) > 0.0 else 0.108)) - Vector3(0, 0.004, 0),
				Vector3(0, 0.010, 0), Vector3(0.001, 0, 0.001), 0.0075, Color(0.30, 0.16, 0.10))
	return _done(st, 0.5)


static func _bow() -> ArrayMesh:
	## A short bow and a skin quiver of arrows, across the back.
	var st := _start()
	var wood := Color(0.42, 0.28, 0.16)
	var was := Vector3.ZERO
	for r in 15:
		var t := r / 14.0 * 2.0 - 1.0
		var p := Vector3(0.050 - 0.085 * (1.0 - t * t), t * 0.52, -0.035)
		if r > 0:
			var w := 0.011 * (1.0 - 0.45 * t * t)
			_quad(st, was + Vector3(-w, 0, 0), was + Vector3(0, 0, w), p + Vector3(0, 0, w), p + Vector3(-w, 0, 0), wood)
			_quad(st, was + Vector3(0, 0, w), was + Vector3(w, 0, 0), p + Vector3(w, 0, 0), p + Vector3(0, 0, w), wood)
			_quad(st, was + Vector3(w, 0, 0), was + Vector3(0, 0, -w), p + Vector3(0, 0, -w), p + Vector3(w, 0, 0), wood)
			_quad(st, was + Vector3(0, 0, -w), was + Vector3(-w, 0, 0), p + Vector3(-w, 0, 0), p + Vector3(0, 0, -w), wood)
		was = p
	_quad(st, Vector3(0.049, -0.52, -0.035), Vector3(0.051, -0.52, -0.035), Vector3(0.051, 0.52, -0.035), Vector3(0.049, 0.52, -0.035), Color(0.75, 0.68, 0.55))
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		_quad(st, Vector3(-0.03 + cos(a) * 0.030, -0.28, sin(a) * 0.024), Vector3(-0.03 + cos(b) * 0.030, -0.28, sin(b) * 0.024),
				Vector3(-0.03 + cos(b) * 0.040, 0.22, sin(b) * 0.032), Vector3(-0.03 + cos(a) * 0.040, 0.22, sin(a) * 0.032), Color(0.58, 0.44, 0.28))
	for i in 5:
		var x := -0.052 + 0.011 * i
		var z := 0.010 * sin(i * 2.4)
		_quad(st, Vector3(x - 0.002, 0.10, z), Vector3(x + 0.002, 0.10, z), Vector3(x + 0.002, 0.33, z), Vector3(x - 0.002, 0.33, z), wood)
		_quad(st, Vector3(x - 0.009, 0.27, z), Vector3(x + 0.009, 0.27, z), Vector3(x + 0.009, 0.325, z), Vector3(x - 0.009, 0.325, z), Color(0.82, 0.78, 0.70) if i % 2 else Color(0.24, 0.18, 0.14))
	return _done(st)
