class_name LongRifle
extends RefCounted
## The long rifle the Corps carried: a full stock lofted from butt to nose cap,
## an octagonal barrel let into it, lock, cock, trigger guard and brass.
## Built along +Y, the butt at the origin, +Z the top (the sights), one mesh.

## Where the hands go, along the rifle from the butt.
const WRIST := 0.33
const FORE := 0.63

const WOOD := Color(0.33, 0.19, 0.10)
const IRON := Color(0.20, 0.19, 0.18)
const BRASS := Color(0.62, 0.47, 0.22)
const STRAP := Color(0.30, 0.21, 0.13)

static var _mesh: ArrayMesh


static func build() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Along the rifle: y, z of the middle, half width, half depth.
	_loft(st, [[-0.004, -0.036, 0.018, 0.058], [0.012, -0.035, 0.0195, 0.059]], BRASS)
	_loft(st, [[0.012, -0.035, 0.019, 0.057], [0.14, -0.024, 0.019, 0.045], [0.24, -0.010, 0.017, 0.032],
			[0.31, -0.002, 0.0145, 0.0215], [0.36, 0.003, 0.017, 0.024], [0.40, 0.006, 0.020, 0.026],
			[0.50, 0.008, 0.018, 0.023], [0.62, 0.009, 0.0165, 0.020], [0.90, 0.011, 0.0145, 0.0165], [1.25, 0.013, 0.013, 0.0145]], WOOD)
	_loft(st, [[1.25, 0.013, 0.0138, 0.0152], [1.275, 0.013, 0.0138, 0.0152]], BRASS)
	_loft(st, [[0.41, 0.026, 0.0125, 0.0125], [1.36, 0.026, 0.0110, 0.0110]], IRON, 8)
	_loft(st, [[0.72, -0.008, 0.0045, 0.0045], [1.33, 0.004, 0.0045, 0.0045]], WOOD.lightened(0.2), 6)
	# Patch box, lock plate, cock, pan, guard, sights.
	_box(st, Vector3(-0.0195, 0.11, -0.026), Vector3(0.004, 0.11, 0.034), BRASS)
	_box(st, Vector3(-0.0205, 0.415, 0.010), Vector3(0.006, 0.11, 0.022), IRON)
	_box(st, Vector3(-0.0255, 0.395, 0.036), Vector3(0.007, 0.014, 0.044), IRON)
	_box(st, Vector3(-0.0255, 0.408, 0.056), Vector3(0.008, 0.030, 0.011), IRON)
	_box(st, Vector3(-0.0245, 0.440, 0.034), Vector3(0.010, 0.012, 0.030), IRON)
	_box(st, Vector3(0, 0.395, -0.047), Vector3(0.010, 0.085, 0.004), BRASS)
	_box(st, Vector3(0, 0.352, -0.034), Vector3(0.010, 0.004, 0.028), BRASS)
	_box(st, Vector3(0, 0.438, -0.034), Vector3(0.010, 0.004, 0.028), BRASS)
	_box(st, Vector3(0, 0.392, -0.030), Vector3(0.004, 0.005, 0.024), IRON)
	_box(st, Vector3(0, 0.60, 0.041), Vector3(0.012, 0.010, 0.007), IRON)
	_box(st, Vector3(0, 1.33, 0.040), Vector3(0.003, 0.018, 0.007), BRASS)
	# The sling, slack along the belly of the stock.
	_loft(st, [[0.16, -0.066, 0.013, 0.0015], [0.34, -0.058, 0.013, 0.0015], [0.62, -0.040, 0.013, 0.0015], [0.92, -0.007, 0.013, 0.0015]], STRAP, 8)
	st.generate_normals()
	_mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.55
	_mesh.surface_set_material(0, m)
	return _mesh


static func _loft(st: SurfaceTool, sections: Array, color: Color, seg := 14) -> void:
	var rings: Array = []
	for s in sections:
		var ring: Array[Vector3] = []
		for k in seg:
			var a := TAU * (float(k) + 0.5) / seg
			ring.append(Vector3(sin(a) * float(s[2]), float(s[0]), float(s[1]) + cos(a) * float(s[3])))
		rings.append(ring)
	st.set_color(color)
	st.set_smooth_group(-1 if seg <= 8 else 1)
	for r in rings.size() - 1:
		for k in seg:
			var n := (k + 1) % seg
			_quad(st, rings[r][k], rings[r + 1][k], rings[r + 1][n], rings[r][n])
	st.set_smooth_group(-1)
	for end in [0, rings.size() - 1]:
		var mid := Vector3(0, sections[end][0], sections[end][1])
		for k in seg:
			var a: Vector3 = rings[end][k]
			var b: Vector3 = rings[end][(k + 1) % seg]
			for v in ([mid, a, b] if end == 0 else [mid, b, a]):
				st.add_vertex(v)


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, color: Color) -> void:
	st.set_color(color)
	st.set_smooth_group(-1)
	var h := size * 0.5
	for axis in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w := n.cross(u)
			var c := at + n * h
			_quad(st, c - u * h - w * h, c - u * h + w * h, c + u * h + w * h, c + u * h - w * h)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)
