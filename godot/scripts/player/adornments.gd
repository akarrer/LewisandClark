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
	if f.nation() == "teton":
		_teton(f, skeleton)
	if f._outfit().get("tippet", false):
		var tippet := MeshInstance3D.new()
		tippet.name = "Tippet"
		tippet.mesh = _kept("tippet", _tippet)
		f._hang(skeleton, "DEF-spine.003", Transform3D.IDENTITY, tippet)
	for what in ["otter", "beads"]:
		if f._outfit().get(what, false):
			var worn := MeshInstance3D.new()
			worn.name = what.capitalize()
			worn.mesh = _kept(what, _otter if what == "otter" else _bead_strings)
			f._hang(skeleton, "DEF-spine.003", Transform3D.IDENTITY, worn)
	if f._outfit().get("shield", false):
		var shield := MeshInstance3D.new()
		shield.name = "Shield"
		shield.mesh = _kept("shield", _shield)
		f._hang(skeleton, "DEF-spine.003", Transform3D(Basis(Vector3.BACK, 0.2), Vector3(-0.02, 1.20, -0.215)), shield)
	elif f.nation() in ["yankton", "teton", "shoshone", "nimiipuu"] and not f._armed() and not f.woman():
		var bow := MeshInstance3D.new()
		bow.name = "Bow"
		bow.mesh = _kept("bow", _bow)
		f._hang(skeleton, "DEF-spine.003", Transform3D(Basis(Vector3.BACK, 0.42), Vector3(0.02, 1.22, -0.265 if f._cut().ends_with("robe") else -0.185)), bow)


static func hair(f: CorpsFigure, head: Node3D) -> void:
	if f._outfit().get("cone hat", false):
		var cone := MeshInstance3D.new()
		cone.name = "ConeHat"
		cone.mesh = _kept("cone", _cone_hat)
		cone.position = Vector3(0, 0.168, -0.014)
		cone.rotation.x = -0.16
		head.add_child(cone)
	## Long and black and never cut, hanging down his back. The Teton shaved all
	## but a tuft at the crown, grown long and worn in plaits over the shoulders.
	if f.nation() == "teton" and not f.woman():
		for side in [-1.0, 1.0]:
			var plait := MeshInstance3D.new()
			plait.name = "Plait"
			plait.mesh = _kept("plait%d" % int(side), _plait.bind(side))
			head.add_child(plait)
			f.gait.loose.append({"node": plait, "bone": -1, "at": Transform3D.IDENTITY, "pivot": Vector3(side * 0.07, 0.10, -0.05), "ease": 2.2})
		if f._outfit().get("soldier", false):
			var raven := MeshInstance3D.new()
			raven.name = "Raven"
			raven.mesh = _kept("raven", _raven_head)
			head.add_child(raven)
		elif int(f._outfit().get("feathers", 0)) > 0:
			# Fixed to the top of the head, falling back.
			var hawk := MeshInstance3D.new()
			hawk.name = "HawkFeather"
			hawk.mesh = _kept("feather", _feather)
			hawk.transform = Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, -1.45), Vector3(0.0, 0.236, -0.045))
			head.add_child(hawk)
		return
	var grey: bool = (f._outfit()["hair"] as Color).get_luminance() > 0.3
	if f._outfit().get("mourning", false):
		# Cut off at the neck, for the dead.
		var cut := MeshInstance3D.new()
		cut.name = "CutHair"
		cut.mesh = _kept("hair", _long_hair)
		cut.transform = Transform3D(Basis().scaled(Vector3(1.02, 0.56, 1.0)), Vector3(0, 0.170 * 0.44, 0))
		head.add_child(cut)
		_feathers(f, head)
		return
	if (f.woman() and f.nation() != "clatsop") or f.nation() == "nimiipuu" or (f.nation() == "shoshone" and absi(hash(f.key + "queues")) % 2 == 0):
		# Two plaits, one behind each ear, brought forward over the shoulder.
		for side in [-1.0, 1.0]:
			var braid := MeshInstance3D.new()
			braid.name = "Plait"
			braid.mesh = _kept("braid%d%s" % [int(side), grey], _braid.bind(side, grey))
			head.add_child(braid)
			f.gait.loose.append({"node": braid, "bone": -1, "at": Transform3D.IDENTITY, "pivot": Vector3(side * 0.085, 0.07, -0.03), "ease": 2.2})
		if f.nation() == "nimiipuu":
			_feathers(f, head)
		return
	var long := MeshInstance3D.new()
	long.name = "LongHair"
	long.mesh = _kept("mandan hair%s" % grey, _mandan_hair.bind(grey)) if f.nation() == "mandan" else _kept("hair", _long_hair)
	head.add_child(long)
	f.gait.loose.append({"node": long, "bone": -1, "at": Transform3D.IDENTITY, "pivot": Vector3(0, 0.10, -0.06), "ease": 1.6})
	_feathers(f, head)


static func _feathers(f: CorpsFigure, head: Node3D) -> void:
	for i in int(f._outfit().get("feathers", 0)):
		var feather := MeshInstance3D.new()
		feather.name = "Feather%d" % i
		feather.mesh = _kept("feather", _feather)
		feather.transform = Transform3D(Basis(Vector3.BACK, 0.30 - 0.55 * i) * Basis(Vector3.RIGHT, -0.55), Vector3(-0.014 + 0.030 * i, 0.190, -0.100))
		head.add_child(feather)


static func _teton(f: CorpsFigure, skeleton: Skeleton3D) -> void:
	for side in [["L", 1.0], ["R", -1.0]]:
		# Small tufts of hair scattered down the outer seam of the legging.
		for part in [["DEF-thigh.", 0.60, 0.50], ["DEF-shin.", 0.40, 0.16]]:
			if skeleton.find_bone(part[0] + side[0]) < 0:
				continue
			var tufts := MeshInstance3D.new()
			tufts.name = "Tufts"
			tufts.mesh = _kept("tufts%s%s" % [part[0], side[0]], _tufts.bind(side[1], part[1], part[2]))
			f._hang(skeleton, part[0] + side[0], Transform3D.IDENTITY, tufts)
	if f._outfit().get("polecat", false):
		var skunk := MeshInstance3D.new()
		skunk.name = "Polecat"
		skunk.mesh = _kept("polecat", _polecat)
		f._hang(skeleton, "DEF-hips", Transform3D(Basis(Vector3.UP, PI - 0.45) * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.105, 1.00, 0.135)), skunk, Vector3(-0.105, 1.00, 0.135), 1.5)
	if f._outfit().get("soldier", false):
		for i in 2:
			var bird := MeshInstance3D.new()
			bird.name = "RavenSkin"
			bird.mesh = _kept("ravenskin", _raven_skin)
			f._hang(skeleton, "DEF-hips", Transform3D(Basis(Vector3.UP, 0.28 - 0.56 * i), Vector3(0.055 - 0.11 * i, 1.00, -0.13)), bird)


static func _tube(st: SurfaceTool, pts: Array, c0: Color, c1: Color, flat := 1.0) -> void:
	## A round thing along points [x, y, z, radius], closed to nothing at both ends by its radii.
	const SEG := 8
	var last: Array[Vector3] = []
	for r in pts.size():
		var at := Vector3(pts[r][0], pts[r][1], pts[r][2])
		var a := Vector3(pts[maxi(r - 1, 0)][0], pts[maxi(r - 1, 0)][1], pts[maxi(r - 1, 0)][2])
		var b := Vector3(pts[mini(r + 1, pts.size() - 1)][0], pts[mini(r + 1, pts.size() - 1)][1], pts[mini(r + 1, pts.size() - 1)][2])
		var along := (b - a).normalized()
		var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.BACK).normalized()
		var v := u.cross(along).normalized()
		var ring: Array[Vector3] = []
		for k in SEG:
			ring.append(at + (u * cos(TAU * k / SEG) + v * sin(TAU * k / SEG) * flat) * float(pts[r][3]))
		if r > 0:
			for k in SEG:
				_quad(st, last[k], last[(k + 1) % SEG], ring[(k + 1) % SEG], ring[k], c0.lerp(c1, float(r) / pts.size()))
		last = ring


static func _plait(side: float) -> ArrayMesh:
	var st := _start()
	var way: Array[Vector3] = [Vector3(0.010, 0.236, -0.030), Vector3(0.050, 0.222, -0.052), Vector3(0.082, 0.160, -0.062), Vector3(0.088, 0.080, -0.052),
			Vector3(0.088, 0.000, -0.034), Vector3(0.096, -0.066, 0.006), Vector3(0.094, -0.120, 0.064), Vector3(0.088, -0.200, 0.090), Vector3(0.086, -0.250, 0.094)]
	var curve := Curve3D.new()
	for i in way.size():
		var t := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		curve.add_point(Vector3(way[i].x * side, way[i].y, way[i].z), Vector3(-t.x * side, -t.y, -t.z), Vector3(t.x * side, t.y, t.z))
	var pts: Array = []
	const N := 64
	for i in N + 1:
		var t := float(i) / N
		var p := curve.sample_baked(curve.get_baked_length() * t)
		# Plaited: a swell for every crossing, thinning to a tied end.
		var fat := 0.0125 * (0.80 + 0.28 * absf(sin(i * 0.72))) * lerpf(1.0, 0.72, t) * smoothstep(0.0, 0.04, t + 0.012)
		if t > 0.955:
			fat = 0.008 * (1.0 - t) / 0.045
		pts.append([p.x, p.y, p.z, fat])
	_tube(st, pts, Color(0.055, 0.050, 0.050), Color(0.045, 0.040, 0.040))
	return _done(st, 0.6)


static func _braid(side: float, grey: bool) -> ArrayMesh:
	var st := _start()
	var way: Array[Vector3] = [Vector3(0.070, 0.110, -0.052), Vector3(0.090, 0.066, -0.040), Vector3(0.092, 0.016, -0.014), Vector3(0.092, -0.040, 0.030),
			Vector3(0.088, -0.095, 0.078), Vector3(0.082, -0.160, 0.102), Vector3(0.080, -0.245, 0.108)]
	var curve := Curve3D.new()
	for i in way.size():
		var t := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		curve.add_point(Vector3(way[i].x * side, way[i].y, way[i].z), Vector3(-t.x * side, -t.y, -t.z), Vector3(t.x * side, t.y, t.z))
	var c := Color(0.50, 0.49, 0.48) if grey else Color(0.055, 0.045, 0.045)
	var pts: Array = []
	var tie: Array = []
	const N := 56
	for i in N + 1:
		var t := float(i) / N
		var p := curve.sample_baked(curve.get_baked_length() * t)
		var fat := 0.0175 * (0.82 + 0.26 * absf(sin(i * 0.62))) * lerpf(1.0, 0.70, t) * smoothstep(-0.02, 0.05, t)
		if t > 0.94:
			fat = 0.011 * (1.0 - t) / 0.06
		pts.append([p.x, p.y, p.z, fat])
		if t > 0.86 and t < 0.94:
			tie.append([p.x, p.y, p.z, 0.0165])
	_tube(st, pts, c, c)
	tie.push_front([tie[0][0], tie[0][1] + 0.001, tie[0][2], 0.0])
	tie.append([tie[-1][0], tie[-1][1] - 0.001, tie[-1][2], 0.0])
	_tube(st, tie, Color(0.50, 0.12, 0.09), Color(0.50, 0.12, 0.09))
	return _done(st, 0.5)


static func _mandan_hair(grey: bool) -> ArrayMesh:
	## Down past the waist in flat plaits two inches wide, side by side, each
	## barred across with red earth (Catlin, 1832).
	var st := _start()
	const PLAITS := 7
	const ROWS := 46
	for n in PLAITS:
		var a := lerpf(1.95, TAU - 1.95, float(n) / (PLAITS - 1))
		var long := lerpf(0.44, 0.60, 0.5 - 0.5 * cos(a * 2.0 + 1.0)) - 0.03 * (n % 2)
		var last: Array[Vector3] = []
		for r in ROWS + 1:
			var t := float(r) / ROWS
			var y := 0.175 - long * t
			# On the head, then the neck, then laid down the back.
			var out := Vector2(lerpf(0.090, 0.100, smoothstep(0.05, -0.12, y)), lerpf(0.114, 0.165, smoothstep(0.02, -0.14, y)))
			var mid := Vector3(sin(a) * out.x, y, minf(cos(a) * out.y, lerpf(0.0, -0.105, smoothstep(0.02, -0.12, y))))
			var side := Vector3(cos(a), 0.0, -sin(a) * 0.9).normalized() * 0.0185 * (1.0 if t < 0.94 else (1.0 - t) / 0.06) * (0.92 + 0.10 * absf(sin(r * 1.1)))
			var puff := Vector3(sin(a), 0.0, cos(a)) * (0.006 + 0.003 * absf(sin(r * 1.1)))
			var row: Array[Vector3] = [mid - side, mid + puff, mid + side]
			if r > 0:
				var c := Color(0.50, 0.49, 0.48) if grey else Color(0.055, 0.048, 0.048).lightened(0.03 * (n % 2))
				if r % 9 in [0, 1] and y < 0.06:
					c = Color(0.46, 0.15, 0.10)
				for k in 2:
					_quad(st, last[k], last[k + 1], row[k + 1], row[k], c)
			last = row
	return _done(st, 0.6)


static func _tippet() -> ArrayMesh:
	## A collar of otter with the head and tail on, and a hundred and more rolls
	## of ermine hung from it over the shoulders nearly to the waist, black at the tip.
	var st := _start()
	const N := 46
	var fur := Color(0.20, 0.13, 0.09)
	var collar: Array = []
	for i in N + 1:
		var a := TAU * i / N
		var front := 0.5 + 0.5 * cos(a)
		collar.append([sin(a) * lerpf(0.090, 0.112, front), lerpf(1.512, 1.448, front), -0.006 + cos(a) * (0.108 if cos(a) > 0.0 else 0.098), 0.021])
	_tube(st, collar, fur, fur)
	for ring in 2:
		for i in N:
			var a := TAU * (i + 0.5 * ring) / N
			var front := 0.5 + 0.5 * cos(a)
			var out := Vector3(sin(a), 0, cos(a) * 0.72)
			var top := Vector3(sin(a) * lerpf(0.095, 0.116, front), lerpf(1.505, 1.440, front), -0.006 + cos(a) * (0.112 if cos(a) > 0.0 else 0.102))
			# Over the slope of the shoulder, then straight down.
			var wide := absf(sin(a))
			var edge := top + out * lerpf(0.035, 0.125, wide) + Vector3.DOWN * lerpf(0.050, 0.075, wide)
			var long := (0.20 if ring == 0 else 0.13) + 0.025 * sin(i * 2.7)
			var end := edge + out * 0.018 + Vector3.DOWN * long
			var tip := end + Vector3.DOWN * 0.035
			var white := Color(0.93, 0.91, 0.85).darkened(0.07 * (i % 3))
			_tube(st, [[top.x, top.y, top.z, 0.004], [edge.x, edge.y, edge.z, 0.0085], [end.x, end.y, end.z, 0.0075]], white, white)
			_tube(st, [[end.x, end.y, end.z, 0.0075], [tip.x, tip.y, tip.z, 0.0]], Color(0.07, 0.06, 0.06), Color(0.07, 0.06, 0.06))
	return _done(st, 0.8)


static func _shield() -> ArrayMesh:
	## Buffalo bull's hide, two feet across, painted, and feathered at the rim. Slung behind.
	var st := _start()
	const SEG := 28
	var rings := [[0.0, -0.045, Color(0.47, 0.14, 0.10)], [0.06, -0.044, Color(0.47, 0.14, 0.10)], [0.061, -0.044, Color(0.80, 0.72, 0.56)], [0.20, -0.032, Color(0.80, 0.72, 0.56)],
			[0.201, -0.032, Color(0.16, 0.22, 0.34)], [0.235, -0.024, Color(0.16, 0.22, 0.34)], [0.236, -0.024, Color(0.70, 0.60, 0.44)], [0.300, -0.006, Color(0.62, 0.52, 0.38)]]
	for r in rings.size() - 1:
		for k in SEG:
			var a := TAU * k / SEG
			var b := TAU * (k + 1) / SEG
			_quad(st, Vector3(cos(a) * rings[r][0], sin(a) * rings[r][0], rings[r][1]), Vector3(cos(b) * rings[r][0], sin(b) * rings[r][0], rings[r][1]),
					Vector3(cos(b) * rings[r + 1][0], sin(b) * rings[r + 1][0], rings[r + 1][1]), Vector3(cos(a) * rings[r + 1][0], sin(a) * rings[r + 1][0], rings[r + 1][1]), rings[r][2])
	for i in 5:
		var x := -0.20 + i * 0.10
		var y := -sqrt(0.09 - x * x) + 0.02
		_quad(st, Vector3(x - 0.012, y, -0.02), Vector3(x + 0.012, y, -0.02), Vector3(x + 0.014, y - 0.13, -0.022), Vector3(x - 0.014, y - 0.13, -0.022), Color(0.88, 0.85, 0.77))
		_quad(st, Vector3(x - 0.014, y - 0.13, -0.022), Vector3(x + 0.014, y - 0.13, -0.022), Vector3(x + 0.002, y - 0.17, -0.022), Vector3(x - 0.002, y - 0.17, -0.022), Color(0.10, 0.08, 0.07))
	return _done(st)


static func _tufts(side: float, top: float, low: float) -> ArrayMesh:
	var st := _start()
	for i in 4:
		var y := lerpf(top, low, i / 3.0)
		var x := lerpf(0.118, 0.155, clampf((y - 0.1) / 0.8, 0.0, 1.0)) + 0.022
		for k in 3:
			_spike(st, Vector3(side * x, y, (k - 1) * 0.008 - 0.01), Vector3(side * 0.012, -0.052, (k - 1) * 0.006), Vector3(0, -0.006, 0.002), 0.0055, Color(0.10, 0.08, 0.07))
	return _done(st)


static func _polecat() -> ArrayMesh:
	## The skin of a skunk, whole, tucked in the girdle for a tobacco pouch.
	## (The young men also let one trail from the heel, which is not shown.)
	var st := _start()
	_tube(st, [[0, 0, 0, 0.0], [0, 0, -0.02, 0.022], [0, -0.008, -0.08, 0.032], [0.01, -0.014, -0.16, 0.040], [0.02, -0.016, -0.25, 0.034], [0.03, -0.010, -0.30, 0.042],
			[0.05, -0.004, -0.40, 0.055], [0.06, -0.006, -0.48, 0.036], [0.065, -0.012, -0.53, 0.0]], Color(0.07, 0.06, 0.06), Color(0.09, 0.08, 0.08), 0.45)
	for s in [-1.0, 1.0]:
		_tube(st, [[s * 0.008, 0.008, -0.03, 0.0], [s * 0.014, 0.008, -0.09, 0.008], [0.01 + s * 0.018, 0.006, -0.18, 0.010], [0.025 + s * 0.012, 0.008, -0.28, 0.010], [0.05 + s * 0.008, 0.022, -0.40, 0.014], [0.064, 0.002, -0.53, 0.0]],
				Color(0.88, 0.86, 0.80), Color(0.88, 0.86, 0.80), 0.7)
	return _done(st)


static func _raven_head() -> ArrayMesh:
	## A raven's skin, split and laid on the head, the beak standing out over his brow.
	var st := _start()
	var black := Color(0.045, 0.045, 0.060)
	_tube(st, [[0, 0.214, 0.122, 0.0], [0, 0.222, 0.100, 0.007], [0, 0.229, 0.082, 0.012]], Color(0.12, 0.11, 0.11), Color(0.12, 0.11, 0.11), 0.8)
	_tube(st, [[0, 0.228, 0.088, 0.008], [0, 0.236, 0.066, 0.023], [0, 0.244, 0.030, 0.024], [0, 0.250, -0.010, 0.020], [0, 0.246, -0.045, 0.0]], black, black, 0.9)
	for side in [-1.0, 1.0]:
		# Each half, down the side of the head as a folded wing.
		for k in 5:
			var z := 0.030 - k * 0.020
			var from := Vector3(side * 0.012, 0.248 - 0.004 * absf(k - 1.0), z)
			var mid := Vector3(side * 0.074, 0.226, z - 0.010)
			var end := Vector3(side * 0.103, 0.150 - 0.008 * k, z - 0.034)
			var w := Vector3(0, 0, 0.013)
			_quad(st, from - w, from + w, mid + w, mid - w, black)
			_quad(st, mid - w, mid + w, end + w * 0.4, end - w * 0.4, black.lightened(0.04 * (k % 2)))
	return _done(st, 0.45)


static func _raven_skin() -> ArrayMesh:
	## Another, fixed to the girdle behind, its tail standing straight out.
	var st := _start()
	var black := Color(0.045, 0.045, 0.060)
	_tube(st, [[0, 0, 0.01, 0.0], [0, 0.004, -0.02, 0.028], [0, 0.006, -0.09, 0.036], [0, 0.004, -0.15, 0.020], [0, 0.002, -0.18, 0.0]], black, black, 0.6)
	for k in 5:
		var a := (k - 2) * 0.11
		var d := Vector3(sin(a), 0.02, -cos(a))
		var w := Vector3(cos(a), 0, sin(a)) * 0.011
		var from := Vector3(0, 0.006, -0.13)
		_quad(st, from - w * 0.5, from + w * 0.5, from + d * 0.17 + w, from + d * 0.17 - w, black.lightened(0.03 * (k % 2)))
	return _done(st, 0.45)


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


static func _otter() -> ArrayMesh:
	## A strip of otter round the neck, its ends hanging, with mother-of-pearl sewn down it.
	var st := _start()
	const N := 30
	var fur := Color(0.20, 0.13, 0.09)
	var collar: Array = []
	for i in N + 1:
		var a := TAU * i / N
		var front := 0.5 + 0.5 * cos(a)
		collar.append([sin(a) * lerpf(0.090, 0.112, front), lerpf(1.512, 1.448, front), -0.006 + cos(a) * (0.112 if cos(a) > 0.0 else 0.098), 0.019])
	_tube(st, collar, fur, fur)
	for side in [-1.0, 1.0]:
		_tube(st, [[side * 0.030, 1.450, 0.110, 0.018], [side * 0.042, 1.36, 0.150, 0.020], [side * 0.050, 1.24, 0.158, 0.018], [side * 0.050, 1.17, 0.156, 0.006]], fur, fur)
		for i in 3:
			var y := 1.38 - i * 0.065
			_tube(st, [[side * 0.046, y, 0.158, 0.0], [side * 0.046, y, 0.166, 0.019], [side * 0.046, y, 0.176, 0.016], [side * 0.046, y, 0.179, 0.0]], Color(0.90, 0.89, 0.86), Color(0.86, 0.90, 0.90))
	return _done(st, 0.6)


static func _bead_strings() -> ArrayMesh:
	## Strings of blue and white beads round the neck and lying on the breast.
	var st := _start()
	for ring in 3:
		var drop := 0.035 * ring
		const N := 44
		for i in N:
			var a := TAU * i / N
			var front := 0.5 + 0.5 * cos(a)
			var at := Vector3(sin(a) * lerpf(0.082, 0.098 + drop * 0.5, front), lerpf(1.510, 1.445 - drop, front), -0.006 + cos(a) * ((0.116 + drop * 0.45) if cos(a) > 0.0 else 0.094))
			var c := Color(0.20, 0.36, 0.62) if (i + ring) % 4 else Color(0.92, 0.91, 0.87)
			_tube(st, [[at.x, at.y - 0.006, at.z, 0.0], [at.x, at.y, at.z, 0.0065], [at.x, at.y + 0.006, at.z, 0.0]], c, c)
	return _done(st, 0.35)


static func _cone_hat() -> ArrayMesh:
	## Cedar bark and beargrass woven watertight: a cone with a knob, and round it
	## canoes and whales in black on white.
	var st := _start()
	const SEG := 40
	const ROWS := 12
	var straw := Color(0.74, 0.64, 0.43)
	var black := Color(0.13, 0.10, 0.08)
	var at := func(a: float, t: float) -> Vector3:
		var r := lerpf(0.158, 0.028, pow(t, 0.86))
		return Vector3(sin(a) * r, t * 0.185, cos(a) * r * 1.04)
	for row in ROWS:
		for k in SEG:
			var t0 := float(row) / ROWS
			var t1 := float(row + 1) / ROWS
			var a := TAU * k / SEG
			var b := TAU * (k + 1) / SEG
			var c := straw.darkened(0.06 * ((row + k) % 2))
			if row in [1, 7]:
				c = black
			elif row in [3, 4] and (k % 10) in ([1, 2, 3, 4, 5, 6] if row == 3 else [1, 6, 4]):
				c = black   # a canoe, high at both ends, and a man in it
			var q := [at.call(a, t0), at.call(b, t0), at.call(b, t1), at.call(a, t1)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.add_vertex(q[i])
	_tube(st, [[0, 0.180, 0, 0.030], [0, 0.196, 0, 0.018], [0, 0.216, 0, 0.026], [0, 0.236, 0, 0.0]], straw.darkened(0.15), straw)
	return _done(st, 0.8)
