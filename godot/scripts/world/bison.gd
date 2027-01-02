extends RefCounted
## A buffalo, drawn as the plains knew it: the whole weight forward, a long hump
## running down to narrow hips, the head carried low, wool to the knees in front
## and a short summer coat behind. Lofted in rings, coloured by the vertex, and
## built once for a bull and once for a cow. The joints are the ones Wildlife
## moves: Neck, Tail, and four legs each with a Knee.

const HIND := Color(0.27, 0.165, 0.10)
const CAPE := Color(0.37, 0.235, 0.13)
const WOOL := Color(0.125, 0.078, 0.052)
const HOOF := Color(0.05, 0.045, 0.04)
const HORN := Color(0.10, 0.09, 0.08)
const SNOW := Color(0.80, 0.84, 0.90)

## Along the back from the tail: where, top, bottom, half the width.
const BACK := [
	[-1.18, 1.08, 1.07, 0.002], [-1.16, 1.14, 1.00, 0.07], [-1.10, 1.25, 0.84, 0.20], [-0.94, 1.33, 0.73, 0.29],
	[-0.66, 1.36, 0.66, 0.33], [-0.32, 1.38, 0.60, 0.36], [0.00, 1.48, 0.55, 0.39],
	[0.28, 1.64, 0.50, 0.40], [0.52, 1.72, 0.46, 0.39], [0.74, 1.66, 0.46, 0.35],
	[0.94, 1.48, 0.55, 0.28], [1.08, 1.28, 0.72, 0.17], [1.13, 1.12, 0.90, 0.05]]
## The head, from inside the shoulders to the nose, along its own length.
const HEAD := [
	[-0.34, 0.02, -0.06, 0.02], [-0.28, 0.17, -0.20, 0.15], [-0.14, 0.27, -0.29, 0.22], [0.06, 0.32, -0.33, 0.25],
	[0.24, 0.345, -0.32, 0.245], [0.36, 0.30, -0.28, 0.215], [0.48, 0.19, -0.22, 0.16], [0.60, 0.13, -0.18, 0.132],
	[0.69, 0.10, -0.155, 0.125], [0.75, 0.05, -0.11, 0.085], [0.77, -0.029, -0.031, 0.001]]

static var _made := {}
static var _hide: StandardMaterial3D


static func build(bull: bool, snowed := false) -> Node3D:
	var k := 1.12 if bull else 0.98
	var a := Node3D.new()
	_piece(a, "Body", "body", Vector3.ZERO, bull, snowed, k)
	for side: float in [-1.0, 1.0]:
		for front: bool in [true, false]:
			var hip := Node3D.new()
			hip.name = "Leg%s%s" % ["F" if front else "H", "R" if side > 0.0 else "L"]
			hip.position = Vector3(side * (0.20 if front else 0.155), 0.84, 0.58 if front else -0.80) * k
			a.add_child(hip)
			_piece(hip, "Upper", "fore" if front else "thigh", Vector3.ZERO, bull, false, k)
			var knee := Node3D.new()
			knee.name = "Knee"
			knee.position = Vector3(0, -0.45, 0.0 if front else -0.07) * k
			hip.add_child(knee)
			_piece(knee, "Lower", "shin", Vector3.ZERO, bull, false, k)
	var tail := Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0, 1.20, -1.13) * k
	a.add_child(tail)
	_piece(tail, "Switch", "tail", Vector3.ZERO, bull, false, k)
	var neck := Node3D.new()
	neck.name = "Neck"
	neck.position = Vector3(0, 1.09, 0.90) * k
	a.add_child(neck)
	_piece(neck, "Head", "head", Vector3.ZERO, bull, snowed, k)
	return a


static func _piece(to: Node3D, called: String, part: String, at: Vector3, bull: bool, snowed: bool, k: float) -> void:
	var key := "%s%s%s" % [part, bull, snowed]
	if not _made.has(key):
		_made[key] = _sculpt(part, bull, snowed, k)
	if _hide == null:
		_hide = StandardMaterial3D.new()
		_hide.vertex_color_use_as_albedo = true
		_hide.roughness = 0.95
	var mi := MeshInstance3D.new()
	mi.name = called
	mi.mesh = _made[key]
	mi.material_override = _hide
	mi.position = at
	mi.visibility_range_end = 700.0
	to.add_child(mi)


static func _sculpt(part: String, bull: bool, snowed: bool, k: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := [0]
	match part:
		"body":
			var rows := _finer(BACK, 3)
			if not bull:   # a cow's hump is lower
				for r in rows:
					r[1] -= 0.10 * smoothstep(-0.2, 0.5, r[0]) * (1.0 - smoothstep(0.8, 1.1, r[0]))
			_loft(st, n, rows, Transform3D.IDENTITY, k, 20, func(p: Vector3, up: float) -> Color:
				var c := HIND.darkened(0.30 * clampf(-up, 0.0, 1.0))
				var ragged := 0.07 * sin(p.y * 17.0) + 0.05 * sin(p.y * 31.0 + 1.0)
				c = c.lerp(CAPE, smoothstep(-0.12, 0.16, p.z + ragged))
				# The cape darkens downward and forward into the wool.
				c = c.lerp(WOOL, smoothstep(0.1, 0.5, p.z + ragged) * (1.0 - smoothstep(0.78, 1.28, p.y + ragged)))
				c = c.lerp(WOOL, smoothstep(0.66, 0.94, p.z + ragged))
				return c.lerp(SNOW, smoothstep(0.1, 0.45, up + ragged * 1.5)) if snowed else c,
				0.022, 0.0)
		"head":
			# Slung forward and down from the shoulders even when it is up.
			var t := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(30.0)), Vector3.ZERO)
			_loft(st, n, _finer(HEAD, 3), t, k, 16, func(p: Vector3, up: float) -> Color:
				var c := WOOL.lerp(CAPE, 0.28 * smoothstep(0.1, 0.3, p.y) * (1.0 - smoothstep(0.2, 0.42, p.z)))
				c = c.lerp(WOOL.lightened(0.10), smoothstep(0.42, 0.56, p.z))
				c = c.lerp(HOOF, smoothstep(0.64, 0.70, p.z))
				return c.lerp(SNOW, smoothstep(0.2, 0.5, up) * (1.0 - smoothstep(0.35, 0.5, p.z))) if snowed else c,
				0.018, 0.5)
			# The beard, straight down off the chin.
			var long := 0.34 if bull else 0.22
			_limb(st, n, [[Vector3(0, -0.08, 0.34), 0.05], [Vector3(0, -0.17, 0.36), 0.15], [Vector3(0, -0.20 - long * 0.5, 0.42), 0.115],
				[Vector3(0, -0.22 - long * 0.85, 0.46), 0.05], [Vector3(0, -0.24 - long, 0.47), 0.004]], t, k, WOOL.darkened(0.15), 8)
			for s: float in [-1.0, 1.0]:
				var w := 1.0 if bull else 0.72
				_limb(st, n, [[Vector3(s * 0.17, 0.15, 0.30), 0.052 * w], [Vector3(s * 0.29, 0.16, 0.30), 0.046 * w],
					[Vector3(s * 0.355, 0.235, 0.27), 0.033 * w], [Vector3(s * 0.35, 0.33, 0.22), 0.018 * w],
					[Vector3(s * 0.325, 0.385, 0.19), 0.003]], t, k, HORN, 8)
				_limb(st, n, [[Vector3(s * 0.20, 0.07, 0.20), 0.03], [Vector3(s * 0.285, 0.05, 0.15), 0.042],
					[Vector3(s * 0.325, 0.035, 0.12), 0.006]], t, k, WOOL.lerp(CAPE, 0.4), 6)
				_limb(st, n, [[Vector3(s * 0.150, 0.03, 0.455), 0.006], [Vector3(s * 0.172, 0.03, 0.465), 0.022],
					[Vector3(s * 0.188, 0.03, 0.47), 0.004]], t, k, Color(0.015, 0.012, 0.01), 6)
		"fore":   # wool to the knee, like a pair of breeches
			_limb(st, n, [[Vector3(0, 0.24, 0), 0.01], [Vector3(0, 0.16, 0), 0.11], [Vector3(0, 0.02, 0), 0.155], [Vector3(0, -0.12, 0.01), 0.155], [Vector3(0, -0.27, 0.01), 0.125],
				[Vector3(0, -0.40, 0), 0.10], [Vector3(0, -0.47, 0), 0.062]], Transform3D.IDENTITY, k, WOOL, 10)
		"thigh":
			_limb(st, n, [[Vector3(0, 0.36, 0.06), 0.01], [Vector3(0, 0.27, 0.07), 0.12], [Vector3(0, 0.12, 0.07), 0.178], [Vector3(0, -0.02, 0.05), 0.178], [Vector3(0, -0.17, 0.02), 0.135],
				[Vector3(0, -0.33, -0.04), 0.082], [Vector3(0, -0.47, -0.07), 0.058]], Transform3D.IDENTITY, k, HIND, 12)
		"shin":
			_limb(st, n, [[Vector3(0, 0.03, 0), 0.058], [Vector3(0, -0.13, 0.0), 0.044], [Vector3(0, -0.26, 0.0), 0.046],
				[Vector3(0, -0.30, 0.01), 0.056]], Transform3D.IDENTITY, k, WOOL.lightened(0.05), 8)
			_limb(st, n, [[Vector3(0, -0.29, 0.012), 0.056], [Vector3(0, -0.34, 0.025), 0.070], [Vector3(0, -0.392, 0.03), 0.076],
				[Vector3(0, -0.395, 0.03), 0.004]], Transform3D.IDENTITY, k, HOOF, 8)
		"tail":
			_limb(st, n, [[Vector3(0, 0.03, 0.03), 0.034], [Vector3(0, -0.14, -0.05), 0.024], [Vector3(0, -0.32, -0.06), 0.022]],
				Transform3D.IDENTITY, k, HIND, 6)
			_limb(st, n, [[Vector3(0, -0.29, -0.06), 0.020], [Vector3(0, -0.40, -0.06), 0.045], [Vector3(0, -0.54, -0.055), 0.004]],
				Transform3D.IDENTITY, k, WOOL, 6)
	st.generate_normals()
	return st.commit()


## More rings between the ones given, along a smooth curve through them.
static func _finer(rows: Array, parts: int) -> Array:
	var out := []
	for i in rows.size() - 1:
		for j in parts:
			var row := []
			for c in 4:
				row.append(cubic_interpolate(rows[i][c], rows[i + 1][c], rows[maxi(i - 1, 0)][c], rows[mini(i + 2, rows.size() - 1)][c], float(j) / parts))
			out.append(row)
	out.append(rows[-1].duplicate())
	return out


## Rings along +Z. `shag` lifts the wool unevenly where the coat is long, which is
## forward of `from` z on the body and back of it on the head.
static func _loft(st: SurfaceTool, n: Array, rows: Array, t: Transform3D, k: float, around: int, paint: Callable, shag: float, head_to: float) -> void:
	for r in rows:
		var z: float = r[0]
		var mid: float = (r[1] + r[2]) * 0.5
		var half: float = (r[1] - r[2]) * 0.5
		for i in around:
			var g := TAU * i / around
			var up := cos(g)
			# Narrow over the spine, full at the ribs.
			var x: float = sin(g) * r[3] * (1.0 - 0.22 * maxf(up, 0.0))
			var p := Vector3(x, mid + up * half, z)
			var wool := smoothstep(0.0, 0.3, z) if head_to == 0.0 else 1.0 - smoothstep(0.35, head_to, z)
			var lift := shag * wool * (sin(g * 7.0 + z * 23.0) + 0.7 * sin(g * 4.0 - z * 37.0))
			p += Vector3(sin(g), up, 0) * lift * minf(r[3] / 0.2, 1.0)
			var c: Color = paint.call(p, up)
			c = c.lightened(clampf(lift * 2.2, 0.0, 0.1)) if lift > 0.0 else c.darkened(clampf(-lift * 7.0, 0.0, 0.3))
			st.set_color(c.srgb_to_linear())
			st.add_vertex(t * p * k)
	_skin(st, n, rows.size(), around, true)


## A tapering round limb through the points given, each with its thickness.
static func _limb(st: SurfaceTool, n: Array, path: Array, t: Transform3D, k: float, c: Color, around: int) -> void:
	for i in path.size():
		var along: Vector3 = (path[mini(i + 1, path.size() - 1)][0] - path[maxi(i - 1, 0)][0]).normalized()
		var side := along.cross(Vector3.BACK if absf(along.z) < 0.8 else Vector3.UP).normalized()
		var over := side.cross(along)
		for j in around:
			var g := TAU * j / around
			st.set_color(c.srgb_to_linear())
			st.add_vertex(t * (path[i][0] + (side * sin(g) + over * cos(g)) * path[i][1]) * k)
	_skin(st, n, path.size(), around)


static func _skin(st: SurfaceTool, n: Array, rows: int, around: int, turned := false) -> void:
	var first: int = n[0]
	for r in rows - 1:
		for i in around:
			var a := first + r * around + i
			var b := first + r * around + (i + 1) % around
			for v in [a, b, a + around, b, b + around, a + around] if turned else [a, a + around, b, b, a + around, b + around]:
				st.add_index(v)
	n[0] = first + rows * around
