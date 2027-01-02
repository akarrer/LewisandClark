class_name Buildings
extends RefCounted
## Fort Mandan, and the earth lodges of the towns across the ice, built to the
## measures the journals and George Catlin give (docs/research/fort-mandan-winter.md).
## A Region asks with "fort": {"at"} and "earth_lodges": {"at", "rings"}.

const LOG := Color(0.47, 0.38, 0.27)
const BARK := Color(0.33, 0.27, 0.21)
const PLANK := Color(0.52, 0.43, 0.31)
const DARK := Color(0.07, 0.06, 0.055)
const EARTH := Color(0.42, 0.35, 0.26)
const CLAY := Color(0.52, 0.44, 0.34)

## Half the angle between the two rows of huts, a row's length, and its depth.
const SPLAY := 0.60
const ROW := 20.0
const DEEP := 4.6
const EAVE := 2.35
const BACK := 5.5      # eighteen feet, at the outer wall
const PICKET := 4.4

static var _made := {}


static func fort(terrain: Terrain, spec: Dictionary, today := 1 << 30) -> Node3D:
	## Two rows of four huts meeting at the back, a picket and gate across the
	## open side toward the river, a storeroom in the angle and a flagstaff.
	if bool(spec.get("square", false)):
		return _square_fort(terrain, spec, today)
	var at: Vector3 = terrain.points[str(spec["at"])]
	var n := Node3D.new()
	n.name = "FortMandan"
	n.position = at - Vector3(0, 0.12, 0)
	var to_water := terrain.toward_river(at.x, at.z)
	n.rotation.y = atan2(to_water.x, to_water.z)   # the gate looks at the river
	var st := _start()
	var apex := Vector3(0, 0, -11.5)
	var ends: Array[Vector3] = []
	for side in [-1.0, 1.0]:
		var u: Vector3 = Vector3(side * sin(SPLAY), 0, cos(SPLAY))          # along the row, from the angle out
		var v: Vector3 = Vector3(side * cos(SPLAY), 0, -sin(SPLAY))         # away from the yard
		var o := apex + u * 2.2
		_row(st, o, u, v)
		var far := o + u * ROW
		ends.append(far)
		_body(n, o + u * ROW * 0.5 + v * DEEP * 0.5, Vector3(DEEP, 6.0, ROW), side * SPLAY)
		for k in [1, 3]:
			var smoke := Props.village_smoke()
			smoke.amount = 14
			smoke.scale = Vector3.ONE * 0.13
			smoke.position = o + u * (ROW * (k * 0.25)) + v * DEEP * 0.55 + Vector3(0, 5.4, 0)
			n.add_child(smoke)
	# The storerooms in the angle, under one roof, and pickets behind them.
	for i in 9:
		_post(st, Vector3(lerpf(-3.4, 3.4, i / 8.0), 0, -13.2 - 0.9 * (1.0 - absf(i / 4.0 - 1.0))), 0.19, PICKET + 0.1 * (i % 3))
	_body(n, Vector3(0, 0, -12.6), Vector3(6.0, 6.0, 2.0), 0.0)
	# The picket and its gate.
	var gate := 1.7
	for side in [0, 1]:
		var from: Vector3 = ends[side]
		var to := Vector3(-gate if side == 0 else gate, 0, from.z + 1.6)
		var count := int(from.distance_to(to) / 0.34)
		for i in count + 1:
			_post(st, from.lerp(to, float(i) / count), 0.17, PICKET + 0.16 * sin(i * 2.3))
		var mid := (from + to) * 0.5
		_body(n, mid, Vector3(from.distance_to(to), 6.0, 0.5), -atan2(to.z - from.z, to.x - from.x))
		# A leaf of it standing open.
		for i in 5:
			_post(st, to + Vector3((-0.15 if side == 0 else 0.15) * i * 0.4, 0, -0.32 - i * 0.30), 0.15, PICKET - 0.5)
	_log(st, Vector3(-gate - 0.2, PICKET - 0.3, ends[0].z + 1.6), Vector3(gate + 0.2, PICKET - 0.3, ends[0].z + 1.6), 0.16, LOG)
	n.add_child(_finish(st, 0.10))
	# The fire, the chopping, and the flag that first went up on Christmas Day.
	var staff := Vector3(3.6, 0, 2.6)
	n.add_child(Props.cylinder(0.06, 9.0, Color(0.42, 0.33, 0.23), staff + Vector3(0, 4.5, 0), 0.04))
	var flag := Props.flag(1.9, 1.1)
	flag.position = staff + Vector3(0, 8.2, 0)
	n.add_child(flag)
	return n


static func _row(st: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, roofed := true) -> void:
	const R := 0.16
	var up := Vector3.UP
	# The yard wall, low, with a door to each room; the outer wall, high and blind.
	var room := ROW / 4.0
	var y := R
	while y < EAVE:
		for k in 4:
			var a := k * room
			var door := a + room * 0.5
			if y < 1.85:
				_log(st, o + u * a + up * y, o + u * (door - 0.5) + up * y, R, LOG)
				_log(st, o + u * (door + 0.5) + up * y, o + u * (a + room) + up * y, R, LOG)
			else:
				_log(st, o + u * a + up * y, o + u * (a + room) + up * y, R, LOG)
		y += R * 1.9
	y = R
	while y < BACK:
		_log(st, o + v * DEEP - u * 0.3 + up * y, o + v * DEEP + u * (ROW + 0.3) + up * y, R * 1.05, LOG)
		y += R * 1.95
	# End walls and partitions, following the slope of the roof.
	for k in 5:
		y = R
		while y < BACK:
			var short := clampf((y - EAVE) / (BACK - EAVE), 0.0, 1.0)
			if k in [0, 4] or y < EAVE + 0.6:
				_log(st, o + u * k * room + v * (DEEP * short - 0.25) + up * y, o + u * k * room + v * (DEEP + 0.28) + up * y, R, LOG)
			y += R * 1.9
	# Doors: a plank leaf ajar in a dark opening.
	for k in 4:
		var mid := o + u * (k + 0.5) * room
		_slab(st, mid - u * 0.5 + v * 0.12, mid + u * 0.5 + v * 0.12, 1.85, DARK, 0.0)
		_slab(st, mid - u * 0.46 - v * 0.02, mid + u * 0.10 - v * 0.14, 1.78, PLANK, 0.0)
	if not roofed:
		return
	# The roof: split puncheons laid up the slope, out over the eave.
	var lo := o - v * 0.55 + up * (EAVE - 0.18)
	var hi := o + v * (DEEP + 0.35) + up * (BACK + 0.20)
	var boards := 42
	for i in boards:
		var a := u * lerpf(-0.35, ROW + 0.35, float(i) / boards)
		var b := u * lerpf(-0.35, ROW + 0.35, (i + 0.94) / boards)
		var lift := up * (0.05 * (i % 2))
		_face(st, lo + a + lift, lo + b + lift, hi + b + lift, hi + a + lift, PLANK.darkened(0.12 + 0.07 * (i % 3)), 1.0)
		_face(st, lo + a + lift - up * 0.11, lo + b + lift - up * 0.11, lo + b + lift, lo + a + lift, PLANK.darkened(0.3), 0.0)
	# Chimneys of sticks and clay, one between each pair of rooms.
	for k in [1, 3]:
		var c: Vector3 = o + u * float(k) * room + v * DEEP * 0.55
		for side in [-1.0, 1.0]:
			_face(st, c - u * 0.5 + v * side * 0.45 + up * 2.0, c + u * 0.5 + v * side * 0.45 + up * 2.0, c + u * 0.42 + v * side * 0.38 + up * 5.5, c - u * 0.42 + v * side * 0.38 + up * 5.5, CLAY, 0.0)
			_face(st, c + u * side * 0.5 - v * 0.45 + up * 2.0, c + u * side * 0.5 + v * 0.45 + up * 2.0, c + u * side * 0.42 + v * 0.38 + up * 5.5, c + u * side * 0.42 - v * 0.38 + up * 5.5, CLAY.darkened(0.08), 0.0)
		_face(st, c - u * 0.42 - v * 0.38 + up * 5.45, c + u * 0.42 - v * 0.38 + up * 5.45, c + u * 0.42 + v * 0.38 + up * 5.45, c - u * 0.42 + v * 0.38 + up * 5.45, DARK, 0.0)


static func town(terrain: Terrain, spec: Dictionary) -> Node3D:
	## Earth lodges round an open ground, doors toward it, inside a palisade.
	var n := Node3D.new()
	n.name = "EarthLodges"
	var mid: Vector3 = terrain.points[str(spec["at"])]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1805
	var to_water := terrain.toward_river(mid.x, mid.z)
	var gate := atan2(to_water.x, to_water.z)
	var widest := 0.0
	for ring in spec["rings"]:
		var r := float(ring[0])
		widest = maxf(widest, r)
		for i in int(ring[1]):
			var a := gate + TAU * (i + 0.5) / int(ring[1])
			var p := mid + Vector3(sin(a), 0, cos(a)) * (r + rng.randf_range(-2.0, 2.0))
			if terrain.walkable(p.x, p.z):
				_lodge_at(n, terrain, p, mid, rng)
	# The palisade, open on the side toward the river where the paths come up.
	var st := _start()
	var wall := widest + 13.0
	var posts := int(TAU * wall / 0.62)
	for i in posts:
		var a := gate + TAU * i / posts
		if absf(wrapf(a - gate, -PI, PI)) < 0.16:
			continue
		var p := mid + Vector3(sin(a), 0, cos(a)) * wall
		if terrain.is_dry(p.x, p.z) and terrain.river_distance(p.x, p.z) > terrain.river_half_width() + 2.0:
			_post(st, Vector3(p.x, terrain.height_at(p.x, p.z) - 0.2, p.z), 0.16, 3.6 + 0.5 * sin(i * 1.7))
	n.add_child(_finish(st, 0.1))
	return n


static func _lodge_at(n: Node3D, terrain: Terrain, p: Vector3, mid: Vector3, rng: RandomNumberGenerator) -> void:
	var at := terrain.on_ground(p.x, p.z)
	var lodge := StaticBody3D.new()
	lodge.position = at - Vector3(0, 0.25, 0)
	lodge.rotation.y = atan2(mid.x - p.x, mid.z - p.z) + rng.randf_range(-0.25, 0.25)
	lodge.scale = Vector3.ONE * rng.randf_range(0.90, 1.12)
	var kind := rng.randi_range(0, 3)
	if not _made.has(kind):
		_made[kind] = _earth_lodge(kind)
	var mi := MeshInstance3D.new()
	mi.mesh = _made[kind]
	lodge.add_child(mi)
	for part in [[6.7, 5.0, Vector3.ZERO]]:
		var shape := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = part[0]
		c.height = part[1]
		shape.shape = c
		shape.position = part[2] + Vector3(0, 2.5, 0)
		lodge.add_child(shape)
	var porch := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.4, 3.0, 4.0)
	porch.shape = b
	porch.position = Vector3(0, 1.5, 8.4)
	lodge.add_child(porch)
	n.add_child(lodge)
	if rng.randf() < 0.3:
		var smoke := Props.village_smoke()
		smoke.amount = 12
		smoke.scale = Vector3.ONE * 0.15
		smoke.position = at + Vector3(0, 4.8, 0)
		n.add_child(smoke)


static func _earth_lodge(kind: int) -> Mesh:
	var st := _start()
	const SEG := 36
	# Out from the middle and up: banked wall, shoulder, the long roof, the hole.
	var rows := [[7.5, 0.0], [7.0, 0.9], [6.55, 1.85], [6.1, 2.25], [5.2, 2.70], [3.6, 3.55], [2.0, 4.35], [1.0, 4.72], [0.62, 4.80]]
	var at := func(r: int, k: int) -> Vector3:
		var a := TAU * k / SEG
		var lump := 1.0 + 0.018 * sin(k * 2.0 + r * 1.3 + kind) + 0.012 * sin(k * 5.0 + kind * 2.0)
		return Vector3(sin(a) * float(rows[r][0]) * lump, float(rows[r][1]) + 0.05 * sin(k * 3.0 + r + kind), cos(a) * float(rows[r][0]) * lump)
	st.set_smooth_group(0)
	for r in rows.size() - 1:
		for k in SEG:
			var c: Color = EARTH.lerp(CLAY, smoothstep(2.0, 6.0, float(r))).darkened(0.03 * (0.5 + 0.5 * sin(k * 0.52 + r)))
			_face(st, at.call(r, k), at.call(r, (k + 1) % SEG), at.call(r + 1, (k + 1) % SEG), at.call(r + 1, k), c, 1.0)
	# The smoke hole, framed, with soot round it; a skin boat over it on some.
	st.set_smooth_group(-1)
	for k in 12:
		var a := TAU * k / 12.0
		var b := TAU * (k + 1) / 12.0
		_face(st, Vector3(sin(a), 0, cos(a)) * 0.60 + Vector3(0, 4.83, 0), Vector3(sin(b), 0, cos(b)) * 0.60 + Vector3(0, 4.83, 0), Vector3(0, 4.83, 0), Vector3(0, 4.83, 0), DARK, 0.0)
		_log(st, Vector3(sin(a), 0, cos(a)) * 0.64 + Vector3(0, 4.86, 0), Vector3(sin(b), 0, cos(b)) * 0.64 + Vector3(0, 4.86, 0), 0.07, BARK)
	if kind in [1, 3]:
		_bull_boat(st, Vector3(1.9, 4.38, 0.8))
	# The covered way in: posts, a hide for a door, earth over the top.
	for side in [-1.0, 1.0]:
		for i in 7:
			_post(st, Vector3(side * 0.98, 0, 6.5 + i * 0.58), 0.13, 2.25, false)
		_face(st, Vector3(side * 0.95, 0, 6.3), Vector3(side * 0.95, 0, 10.1), Vector3(side * 0.95, 2.2, 10.1), Vector3(side * 0.95, 2.2, 6.3), EARTH.darkened(0.25), 0.0)
	for i in 10:
		var z := 6.1 + i * 0.42
		_log(st, Vector3(-1.2, 2.32, z), Vector3(1.2, 2.32, z), 0.15, BARK)
	_face(st, Vector3(-1.1, 2.48, 6.0), Vector3(-1.1, 2.48, 10.15), Vector3(1.1, 2.48, 10.15), Vector3(1.1, 2.48, 6.0), EARTH, 1.0)
	_slab(st, Vector3(-0.95, 0, 9.6), Vector3(0.95, 0, 9.6), 2.2, DARK, 0.0)
	_slab(st, Vector3(-0.72, 0.15, 9.75), Vector3(0.60, 0.15, 9.72), 1.75, Color(0.46, 0.36, 0.26), 0.0)
	# A stage beside the door to dry corn on in its season, and poles stored on it.
	if kind in [0, 1, 3]:
		for x in [3.2, 5.6]:
			for z in [8.0, 10.4]:
				_post(st, Vector3(x, 0, z), 0.09, 3.1, false)
		for i in 9:
			_log(st, Vector3(3.0, 2.55, 7.9 + i * 0.32), Vector3(5.8, 2.55, 7.9 + i * 0.32), 0.06, LOG.darkened(0.1 * (i % 2)))
		_log(st, Vector3(3.2, 3.05, 7.7), Vector3(3.2, 3.05, 10.7), 0.06, LOG)
		_log(st, Vector3(5.6, 3.05, 7.7), Vector3(5.6, 3.05, 10.7), 0.06, LOG)
	return _mesh(st, 0.18)


static func _bull_boat(st: SurfaceTool, at: Vector3) -> void:
	## A round boat of one buffalo's hide on willow hoops, turned over out of the weather.
	var rows := [[0.86, 0.0], [0.90, 0.22], [0.80, 0.44], [0.50, 0.56], [0.0, 0.60]]
	for r in rows.size() - 1:
		for k in 16:
			var a := TAU * k / 16.0
			var b := TAU * (k + 1) / 16.0
			_face(st, at + Vector3(sin(a) * rows[r][0], rows[r][1], cos(a) * rows[r][0]), at + Vector3(sin(b) * rows[r][0], rows[r][1], cos(b) * rows[r][0]),
					at + Vector3(sin(b) * rows[r + 1][0], rows[r + 1][1], cos(b) * rows[r + 1][0]), at + Vector3(sin(a) * rows[r + 1][0], rows[r + 1][1], cos(a) * rows[r + 1][0]), Color(0.27, 0.19, 0.13), 1.0)


# ------------------------------------------------------------------ pieces


static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st


static func _finish(st: SurfaceTool, holds: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(st, holds)
	return mi


static func _mesh(st: SurfaceTool, holds: float) -> ArrayMesh:
	st.index()
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/built.gdshader")
	m.set_shader_parameter("holds", holds)
	st.set_material(m)
	return st.commit()


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, open: float) -> void:
	# Turned to face up, or out, so that the light and the snow know which way it lies.
	var n := (c - a).cross(b - a)
	var order := [a, b, c, a, c, d] if n.y >= 0.0 else [a, c, b, a, d, c]
	for p in order:
		st.set_color(Color(col.r, col.g, col.b, open))
		st.add_vertex(p)


static func _slab(st: SurfaceTool, a: Vector3, b: Vector3, tall: float, col: Color, open: float) -> void:
	_face(st, a, b, b + Vector3(0, tall, 0), a + Vector3(0, tall, 0), col, open)


static func _log(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var along := (b - a).normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.BACK).normalized()
	var v := u.cross(along).normalized()
	var shade := 0.10 * fposmod(a.x * 3.1 + a.y * 7.7 + a.z * 5.3, 1.0)
	const SIDES := 6
	for k in SIDES:
		var p := (u * cos(TAU * k / SIDES) + v * sin(TAU * k / SIDES)) * r
		var q := (u * cos(TAU * (k + 1) / SIDES) + v * sin(TAU * (k + 1) / SIDES)) * r
		var out := p + q
		var tri := [a + p, b + p, b + q, a + p, b + q, a + q]
		if (b - a).cross(q - p).dot(out) > 0.0:
			tri = [a + p, b + q, b + p, a + p, a + q, b + q]
		for w in tri:
			st.set_color(Color(col.darkened(shade), 1.0))
			st.add_vertex(w)
		for end in [[a, -along], [b, along]]:
			st.set_color(Color(col.lightened(0.12), 0.0))
			st.add_vertex(end[0])
			st.add_vertex(end[0] + (p if end[1] == along else q))
			st.add_vertex(end[0] + (q if end[1] == along else p))


static func _post(st: SurfaceTool, at: Vector3, r: float, tall: float, sharp := true) -> void:
	## A log on end, its top cut to a point.
	_log(st, at, at + Vector3(0, tall, 0), r, BARK.lerp(LOG, 0.5))
	if sharp:
		for k in 6:
			var a := TAU * k / 6.0
			var b := TAU * (k + 1) / 6.0
			for w in [Vector3(cos(a) * r, tall, sin(a) * r), Vector3(0, tall + 0.34, 0), Vector3(cos(b) * r, tall, sin(b) * r)]:
				st.set_color(Color(LOG.lightened(0.1), 1.0))
				st.add_vertex(at + w)


static func _body(n: Node3D, mid: Vector3, size: Vector3, turn: float) -> void:
	var body := StaticBody3D.new()
	body.position = mid + Vector3(0, size.y * 0.5, 0)
	body.rotation.y = turn
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	n.add_child(body)


static func _square_fort(terrain: Terrain, spec: Dictionary, today: int) -> Node3D:
	# Walls on 12 December, roofs by Christmas Eve, pickets and gates on the 30th.
	var roofed := today >= ExpeditionState.day_of(str(spec.get("roofed", "1800-01-01")))
	var shut := today >= ExpeditionState.day_of(str(spec.get("picketed", "1800-01-01")))
	## Fort Clatsop: two rows of huts facing each other over a narrow parade, and
	## pickets across both ends, with the main gate at one and the water gate at
	## the other (docs/research/fort-clatsop-winter.md).
	var at: Vector3 = terrain.points[str(spec["at"])]
	var n := Node3D.new()
	n.name = "FortClatsop"
	n.position = at - Vector3(0, 0.12, 0)
	var to_water := terrain.toward_river(at.x, at.z)
	n.rotation.y = atan2(to_water.x, to_water.z)
	var st := _start()
	const PARADE := 3.6     # half its width
	for side in [-1.0, 1.0]:
		var o := Vector3(side * PARADE, 0, -ROW * 0.5)
		_row(st, o, Vector3.BACK, Vector3(side, 0, 0), roofed)
		_body(n, Vector3(side * (PARADE + DEEP * 0.5), 0, 0), Vector3(DEEP, 6.0, ROW), 0.0)
		for k in ([1, 3] if roofed else []):
			var smoke := Props.hearth_smoke(1.3)
			smoke.position = Vector3(side * (PARADE + DEEP * 0.55), 5.5, -ROW * 0.5 + ROW * k * 0.25)
			n.add_child(smoke)
	if not shut:
		# The pickets, cut and lying ready.
		for i in 30:
			var x := 11.0 + 0.36 * (i % 10)
			var y := 0.18 + 0.32 * (i / 10)
			_log(st, Vector3(x, y, -2.0), Vector3(x, y, 2.6), 0.16, LOG)
	for end in ([-1.0, 1.0] if shut else []):
		var gate := 1.5 if end > 0.0 else 0.75
		var z: float = end * (ROW * 0.5 + 0.5)
		for side in [-1.0, 1.0]:
			var count := int((PARADE - gate) / 0.32)
			for i in count + 1:
				_post(st, Vector3(side * lerpf(gate, PARADE + 0.1, float(i) / count), 0, z), 0.16, PICKET + 0.14 * sin(i * 2.3 + end))
			_body(n, Vector3(side * (gate + PARADE) * 0.5, 0, z), Vector3(PARADE - gate, 6.0, 0.5), 0.0)
			for i in 4:
				_post(st, Vector3(side * (gate + 0.05 * i), 0, z - end * (0.3 + i * 0.28)), 0.14, PICKET - 0.5)
		_log(st, Vector3(-gate - 0.2, PICKET - 0.3, z), Vector3(gate + 0.2, PICKET - 0.3, z), 0.14, LOG)
	n.add_child(_finish(st, 0.10))
	n.add_child(Props.cylinder(0.06, 8.0, Color(0.42, 0.33, 0.23), Vector3(2.6, 4.0, ROW * 0.5 + 2.4), 0.04))
	var flag := Props.flag(1.9, 1.1)
	flag.position = Vector3(2.6, 7.2, ROW * 0.5 + 2.4)
	n.add_child(flag)
	return n
