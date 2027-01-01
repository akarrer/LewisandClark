class_name Hats
extends RefCounted
## Felt hats of the period, built as a lathe: a crown a little domed on top
## with a band round its foot, and a brim whose tilt varies round the hat --
## slouched down front and back, cocked up at the sides, or turned up hard
## before and behind into an officer's cocked hat. Each man's is his own
## (crown height, brim width, how it has been worn into shape).
##
## Built in the head bone's space: +Y up, +Z the way the face looks.

const SEG := 32
const FELT := Color(0.12, 0.10, 0.09)
const BAND := Color(0.06, 0.05, 0.05)

static var _built := {}


static func style_for(key: String, cocked: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) + 77
	if cocked:
		return {"felt": FELT, "crown": 0.10, "top": 0.088, "brim": 0.105, "tilt": 0.92, "curl": -0.56, "slouch": 0.0, "dent": 0.0, "cocked": true}
	# Black, browns and greys, faded by three months of river sun.
	var felts := [FELT, Color(0.20, 0.15, 0.11), Color(0.27, 0.22, 0.16), Color(0.24, 0.23, 0.21), Color(0.15, 0.12, 0.10)]
	var felt: Color = felts[r.randi() % felts.size()]
	if CorpsFigure.winter and key != "clark":
		# Fur, or a knitted cap: nobody kept a felt hat on at forty below.
		if r.randf() < 0.55:
			return {"cap": true, "felt": [Color(0.24, 0.16, 0.10), Color(0.33, 0.25, 0.17), Color(0.15, 0.11, 0.08)][r.randi() % 3], "fall": 0.005, "fur": true}
	if key.begins_with("camp") or key.begins_with("private") or CorpsFigure.winter:
		if r.randf() < (0.35 if not CorpsFigure.winter else 1.0):
			# A knitted cap, pulled down, as the boatmen wore.
			var wool := [Color(0.36, 0.13, 0.10), Color(0.20, 0.23, 0.30), Color(0.33, 0.29, 0.22)]
			return {"cap": true, "felt": wool[r.randi() % wool.size()], "fall": r.randf_range(0.02, 0.05)}
	return {
		"felt": felt,
		"round": r.randf_range(0.0, 1.0),        # a flat-topped crown (0) or a domed one (1)
		"crown": r.randf_range(0.085, 0.125),    # height of the crown
		"top": r.randf_range(0.078, 0.094),      # radius across its top
		"brim": r.randf_range(0.055, 0.085),     # width of the brim
		"tilt": r.randf_range(-0.12, 0.05),      # the brim's lie overall (+ up)
		"curl": r.randf_range(-0.05, 0.45),      # sides up (+) as against front and back
		"slouch": r.randf_range(0.0, 0.3),       # the front pulled down over the eyes
		"dent": r.randf_range(0.0, 0.012),       # a crease down the top of the crown
	}


static func build(style: Dictionary) -> ArrayMesh:
	var key := str(style)
	if _built.has(key):
		return _built[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var felt: Color = style["felt"]
	if style.get("cap", false):
		_built[key] = _cap(st, felt, float(style["fall"]))
		return _built[key]
	var base_y := 0.19            # where the hat sits on the head, above the head bone
	var rx := 0.097               # the opening: the head is narrower side to side
	var rz := 0.118
	var crown := float(style["crown"])
	var top := float(style["top"])
	# Crown rings, foot to top: the band, the sides, the rounded shoulder, the top.
	var dome := float(style.get("round", 0.0))
	var t := top / rx
	var rings := [[1.0, 0.0, BAND], [1.0, 0.022, BAND], [0.99, 0.024, felt], [lerpf(1.0, t, 0.5), crown * 0.55, felt],
			[t * lerpf(0.99, 0.93, dome), crown * lerpf(0.88, 0.76, dome), felt], [t * lerpf(0.92, 0.72, dome), crown * lerpf(0.98, 0.91, dome), felt],
			[t * lerpf(0.55, 0.40, dome), crown * lerpf(1.0, 0.985, dome), felt], [0.0, crown, felt]]
	var pts: Array = []
	for ring in rings:
		var row: Array = []
		for k in SEG + 1:
			var a := TAU * k / SEG
			var s: float = ring[0]
			var y: float = base_y + float(ring[1])
			# The crease: the top pushed in along the front-to-back line.
			if ring[1] > crown * 0.9:
				y -= float(style["dent"]) * pow(absf(cos(a)), 4.0) * (1.0 - s)
			row.append([Vector3(sin(a) * rx * s, y, cos(a) * rz * s), ring[2]])
		pts.append(row)
	for i in pts.size() - 1:
		for k in SEG:
			_quad(st, pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], pts[i][k + 1])
	# The brim: out from the foot of the crown, tilted by angle round the hat.
	var brim := float(style["brim"])
	var cocked := bool(style.get("cocked", false))
	var steps := 5
	var rows: Array = []
	for j in steps + 2:
		rows.append([])
	for k in SEG + 1:
		var a := TAU * k / SEG                 # 0 at the front
		var dir := Vector3(sin(a), 0.0, cos(a))
		var at := Vector3(sin(a) * rx, base_y, cos(a) * rz)
		var tilt := float(style["tilt"]) + float(style["curl"]) * -cos(2.0 * a) - float(style["slouch"]) * maxf(cos(a), 0.0)
		# A cocked hat's brim stands nearly upright fore and aft.
		var up := clampf(tilt, -0.6, 1.46)
		var w := brim * (1.0 + (0.06 if cocked else 0.25) * absf(cos(a)))   # longer fore and aft than at the sides
		rows[0].append([at, felt])
		for j in steps:
			# It leaves the crown level and curls over to its set.
			var bent := up * (1.0 if cocked else lerpf(0.35, 1.35, float(j) / (steps - 1)))
			at += (dir * cos(bent) + Vector3.UP * sin(bent)) * w / steps
			rows[j + 1].append([at, felt if j < steps - 1 else felt.lightened(0.10)])
		# The edge is bound, and has a thickness.
		rows[steps + 1].append([at + Vector3.DOWN * 0.005 - dir * 0.003, felt.darkened(0.3)])
	for j in steps + 1:
		for k in SEG:
			_quad(st, rows[j][k], rows[j + 1][k], rows[j + 1][k + 1], rows[j][k + 1])
	if cocked:
		# The black cockade, with its silver button, on the left of the front.
		var on: Vector3 = rows[4][3][0]
		var out := (Vector3(sin(TAU * 3.0 / SEG), 0.12, cos(TAU * 3.0 / SEG))).normalized()
		var across := Vector3.UP.cross(out).normalized()
		for part in [[0.021, 0.004, Color(0.035, 0.035, 0.04)], [0.006, 0.008, Color(0.55, 0.54, 0.50)]]:
			for k in 12:
				var a0 := TAU * k / 12.0
				var a1 := TAU * (k + 1) / 12.0
				var mid := on + out * (float(part[1]) + 0.003)
				var p0 := on + out * float(part[1]) + (across * cos(a0) + Vector3.UP * sin(a0)) * float(part[0])
				var p1 := on + out * float(part[1]) + (across * cos(a1) + Vector3.UP * sin(a1)) * float(part[0])
				_quad(st, [mid, part[2]], [p1, part[2]], [p0, part[2]], [mid, part[2]])
	_built[key] = _finish(st)
	return _built[key]


static func _cap(st: SurfaceTool, wool: Color, fall: float) -> ArrayMesh:
	## Rolled at the edge, close to the head, its slack fallen to one side.
	var rings := [[1.02, 0.158], [1.09, 0.164], [1.10, 0.180], [1.07, 0.190], [1.09, 0.205], [1.06, 0.234], [0.92, 0.264], [0.64, 0.288], [0.30, 0.299], [0.0, 0.301]]
	var pts: Array = []
	for i in rings.size():
		var row: Array = []
		var up := smoothstep(0.20, 0.294, float(rings[i][1]))
		for k in SEG + 1:
			var a := TAU * k / SEG
			var rib := 1.0 + 0.012 * cos(a * 16.0) * (1.0 - up)
			var low := 0.012 * (1.0 - cos(a)) * (1.0 - up)      # lower behind than before
			row.append([Vector3(sin(a) * 0.090 * float(rings[i][0]) * rib + up * fall, float(rings[i][1]) - low - up * up * fall * 0.35,
					cos(a) * 0.112 * float(rings[i][0]) * rib - 0.004 - up * fall * 0.6), wool.darkened(0.18) if i < 4 else wool])
		pts.append(row)
	for i in pts.size() - 1:
		for k in SEG:
			_quad(st, pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], pts[i][k + 1])
	return _finish(st)


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # or the black felt comes out a pale grey
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # the brim is one sheet, seen from both sides
	mesh.surface_set_material(0, m)
	return mesh


static func _quad(st: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(v[1])
		st.add_vertex(v[0])
