class_name Faces
extends RefCounted
## A head modelled for each man, in place of the mannequin's blank one: brow,
## sockets, nose, lips, chin and ears raised out of a lathe-like form, with
## eyes set in it. Every man's is his own (drawn from his key), so no two in the
## line have the same face. Painted by face.gdshader.
##
## Built in the head bone's space: +Y up, +Z the way he looks, origin at the
## top of the neck.

## They are storybook faces: large clear eyes, round cheeks and noses, brows held
## up, and a mouth that wants to smile. The same hand draws every man, whoever
## his people are; nobody is the joke.

## y, half width, front (z), back (z) -- the skull and jaw without features.
const FORM := [
	[-0.072, 0.0545, 0.043, -0.060], [-0.020, 0.0535, 0.045, -0.062], [0.004, 0.0555, 0.055, -0.064],
	[0.018, 0.0580, 0.074, -0.067], [0.030, 0.0635, 0.086, -0.071], [0.045, 0.0695, 0.091, -0.078],
	[0.062, 0.0740, 0.094, -0.087], [0.080, 0.0770, 0.095, -0.096], [0.100, 0.0790, 0.095, -0.103],
	[0.122, 0.0805, 0.095, -0.108], [0.142, 0.0815, 0.096, -0.110], [0.165, 0.0815, 0.095, -0.109],
	[0.190, 0.079, 0.088, -0.103], [0.215, 0.072, 0.073, -0.091], [0.235, 0.062, 0.057, -0.079],
	[0.250, 0.043, 0.036, -0.055], [0.259, 0.022, 0.015, -0.031], [0.262, 0.0, -0.008, -0.008],
]
const EYE := Vector3(0.0335, 0.1200, 0.0)
const EYE_R := 0.0212
const EYE_OUT := 0.0086   # how much of the ball stands clear of the face
const SEG := 72


static var _built := {}


static func traits_for(key: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) + 311
	var t := {
		"wide": r.randf_range(0.95, 1.06), "long": r.randf_range(0.96, 1.04), "jaw": r.randf_range(-0.004, 0.005),
		"brow": r.randf_range(0.5, 1.1), "nose": r.randf_range(0.75, 1.35), "nose_wide": r.randf_range(0.9, 1.15),
		"tip": r.randf_range(0.8, 1.35), "turn": r.randf_range(-0.0020, 0.0030),   # a round end to it, tipped up or down
		"chin": r.randf_range(0.6, 1.3), "cheek": r.randf_range(0.8, 1.35), "lips": r.randf_range(0.85, 1.1),
		"smile": r.randf_range(0.65, 1.15), "brows": r.randf_range(-0.0010, 0.0030), "ears": r.randf_range(0.95, 1.18),
		"freckles": 1.0 if r.randf() < 0.22 else 0.0,
		"stubble": r.randf_range(0.0, 0.24), "beard": 1.0 if r.randf() < 0.25 else 0.0,
		"line": r.randf_range(-0.004, 0.006),     # the hairline, high or low
	}
	t.merge(TRAITS.get(key, {}), true)
	if key.begins_with("messenger"):
		t.merge({"stubble": 0.0, "beard": 0.0, "freckles": 0.0}, true)
	return t


## The known faces: Lewis long-nosed, clean shaven, one for a half smile; Clark
## broad, freckled and easy; York open and strong.
const TRAITS := {
	"lewis": {"wide": 0.96, "long": 1.03, "nose": 1.35, "tip": 0.95, "turn": 0.001, "chin": 1.1, "jaw": -0.002, "smile": 0.8, "stubble": 0.0, "beard": 0.0, "freckles": 0.0},
	"clark": {"wide": 1.04, "nose": 0.95, "tip": 1.25, "turn": 0.002, "jaw": 0.003, "chin": 1.2, "smile": 1.1, "stubble": 0.05, "beard": 0.0, "freckles": 1.0},
	"york": {"wide": 1.03, "nose": 0.95, "nose_wide": 1.15, "tip": 1.1, "lips": 1.12, "jaw": 0.004, "smile": 1.1, "stubble": 0.08, "beard": 0.0, "freckles": 0.0},
	"drouillard": {"stubble": 0.05, "beard": 0.0, "freckles": 0.0},
}


static func material(skin: Color, hair: Color, key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/player/face.gdshader")
	m.set_shader_parameter("skin", skin)
	m.set_shader_parameter("hair", hair)
	var t := traits_for(key)
	for k in ["stubble", "beard", "smile", "brows", "freckles"]:
		m.set_shader_parameter(k, float(t[k]))
	m.set_shader_parameter("blink", float(hash(key) % 1000) / 1000.0)
	var iris := [Color(0.30, 0.46, 0.60), Color(0.42, 0.28, 0.13), Color(0.26, 0.14, 0.07), Color(0.34, 0.46, 0.26)]
	m.set_shader_parameter("iris", iris[2] if skin.get_luminance() < 0.50 else iris[hash(key) % 4])
	return m


static func build(key: String) -> ArrayMesh:
	if not _built.has(key):
		_built[key] = _build(traits_for(key))
	return _built[key]


static func _rows() -> PackedFloat32Array:
	## Close rows through the face, wider over the neck and crown.
	var ys := PackedFloat32Array()
	var y := -0.060
	while y < 0.2615:
		ys.append(y)
		y += 0.0026 if y > 0.044 and y < 0.100 else (0.0042 if y > 0.010 and y < 0.150 else 0.0085)
	ys.append(0.262)
	return ys


static func _form(y: float) -> Vector3:
	for i in FORM.size() - 1:
		if y <= float(FORM[i + 1][0]):
			var t := (y - float(FORM[i][0])) / (float(FORM[i + 1][0]) - float(FORM[i][0]))
			var a: Array = FORM[maxi(i - 1, 0)]
			var b: Array = FORM[i]
			var c: Array = FORM[i + 1]
			var d: Array = FORM[mini(i + 2, FORM.size() - 1)]
			return Vector3(cubic_interpolate(b[1], c[1], a[1], d[1], t), cubic_interpolate(b[2], c[2], a[2], d[2], t),
					cubic_interpolate(b[3], c[3], a[3], d[3], t))
	return Vector3(0, -0.008, -0.008)


static func _bump(x: float, y: float, sx: float, sy: float) -> float:
	return exp(-0.5 * (x * x / (sx * sx) + y * y / (sy * sy)))


static func hairline(z: float) -> float:
	## The lowest the hair comes at this depth: the nape, before the ear, the
	## temple, the brow. face.gdshader has the same.
	var h := lerpf(0.012, 0.098, smoothstep(-0.045, -0.014, z))
	h = lerpf(h, 0.158, smoothstep(0.014, 0.036, z))
	return lerpf(h, 0.180, smoothstep(0.050, 0.082, z))


static func beard_at(ax: float, y: float, z: float) -> float:
	## Where a beard grows: jaw, chin and lip, up to the sideburns. face.gdshader
	## has the same.
	var top := lerpf(0.0735, 0.096, smoothstep(0.024, 0.066, ax))
	return smoothstep(-0.016, 0.006, y) * (1.0 - smoothstep(top - 0.010, top + 0.002, y)) * smoothstep(-0.022, 0.004, z)


static func mouth(ax: float, smile: float) -> float:
	## How far the line of the mouth has risen at this distance from the middle.
	## face.gdshader has the same.
	return smile * 8.5 * minf(ax, 0.030) * minf(ax, 0.030)


static func _relief(x: float, y: float, t: Dictionary) -> float:
	## How far the features stand out of (or into) the front of the head.
	var ax := absf(x)
	var out := 0.0
	# Nose: a soft bridge widening to a round end, and its wings.
	var down := clampf((0.136 - y) / 0.046, 0.0, 1.0)
	var under := smoothstep(0.0740, 0.0850, y)
	var ridge := lerpf(0.0025, 0.0088 * float(t["nose"]), pow(down, 1.2)) * under * (1.0 - smoothstep(0.128, 0.150, y))
	out += ridge * exp(-0.5 * pow(x / (lerpf(0.0070, 0.0105, down) * float(t["nose_wide"])), 2.0))
	out += (0.0070 * float(t["tip"]) + 0.0030 * float(t["nose"])) * _bump(x, y - 0.0905 - float(t["turn"]), 0.0108 * float(t["nose_wide"]), 0.0098)
	out += 0.0070 * _bump(ax - 0.0138 * float(t["nose_wide"]), y - 0.0855, 0.0052, 0.0052)
	# Shallow sockets, a light brow, and cheeks like apples.
	out -= 0.0080 * _bump(ax - EYE.x, y - EYE.y, 0.0175, 0.0135)
	out += 0.0030 * float(t["brow"]) * _bump(ax - 0.028, y - 0.1480, 0.020, 0.0070)
	out += 0.0072 * float(t["cheek"]) * _bump(ax - 0.0465, y - 0.0890, 0.0155, 0.0125)
	# Mouth: the muzzle, two lips and the line between them, turned up at the
	# corners into a tuck of the cheek.
	var m := y - mouth(ax, float(t["smile"]))
	out += 0.0042 * _bump(x, y - 0.0610, 0.026, 0.016)
	var fade := 1.0 - smoothstep(0.014, 0.028, ax)
	out += 0.0028 * float(t["lips"]) * exp(-0.5 * pow((m - 0.0630) / 0.0030, 2.0)) * fade
	out += 0.0038 * float(t["lips"]) * exp(-0.5 * pow((m - 0.0532) / 0.0036, 2.0)) * fade
	out -= 0.0030 * exp(-0.5 * pow((m - 0.0585) / 0.0017, 2.0)) * (1.0 - smoothstep(0.022, 0.030, ax))
	out -= 0.0028 * _bump(ax - 0.0305, m - 0.0590, 0.0036, 0.0050)
	out -= 0.0024 * _bump(x, y - 0.0440, 0.014, 0.0045)
	# A round chin, and a soft jaw.
	out += 0.0016 * _bump(ax - 0.040, y - 0.0330, 0.018, 0.0090)
	out += 0.0062 * float(t["chin"]) * _bump(x, y - 0.0320, 0.0165, 0.0105)
	return out


static func _build(t: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var codes := PackedColorArray()   # r: hair, g: eye, b: ear
	var uvs := PackedVector2Array()   # across the eye, in its radii
	var idx := PackedInt32Array()
	var ys := _rows()
	for y in ys:
		var f := _form(y)
		var w := f.x + float(t["jaw"]) * _bump(0.0, y - 0.035, 1.0, 0.022)
		for k in SEG:
			# Half of the columns in the front third, where the features are.
			var u := float(k) / SEG * 2.0 - 1.0
			var a := PI * signf(u) * pow(absf(u), 1.45)
			var s := sin(a)
			var c := cos(a)
			# Squarer than an ellipse across the front of the face.
			# Low on the face it narrows to the chin, the jaw's corners well back.
			var square := lerpf(1.16, 0.95, smoothstep(0.010, 0.080, y)) if c > 0.0 else 0.90
			var x := w * signf(s) * pow(absf(s), square)
			var z := f.y * pow(c, 0.86) if c > 0.0 else -f.z * -pow(-c, 0.92)
			var p := Vector3(x, y, z)
			if c > 0.0:
				p.z += _relief(x, y, t) * smoothstep(0.0, 0.35, c)
			if float(t["beard"]) > 0.0:
				var lip := _bump(x, y - 0.0585, 0.017, 0.0055)
				p += Vector3(s, -0.25, c).normalized() * 0.0075 * beard_at(absf(p.x), y, p.z) * (1.0 - lip) * (0.85 + 0.15 * sin(a * 31.0 + y * 90.0))
			var line := hairline(p.z) + float(t["line"]) * smoothstep(0.02, 0.07, p.z)
			var hair := smoothstep(line - 0.004, line + 0.010, y)
			if hair > 0.0:
				# Straight up at the crown, where the rings close, or they stay open.
				var n := Vector3(s, 0.35 if y > 0.18 else 0.0, c).normalized().lerp(Vector3.UP, smoothstep(0.245, 0.262, y))
				# Thick hair, in soft locks, springing out over the ears.
				var lock := sin(a * 11.0 + y * 55.0) + 0.5 * sin(a * 23.0 + y * 40.0)
				var side := 0.8 * _bump(p.z + 0.030, y - 0.166, 0.050, 0.014) + 0.7 * _bump(p.z + 0.085, y - 0.050, 0.030, 0.030)
				p += n * hair * (0.0072 + 0.0060 * side + 0.0021 * lock * (1.0 - smoothstep(0.215, 0.250, y)))
			verts.append(p)
			codes.append(Color(hair, 0.0, 0.0))
			uvs.append(Vector2.ZERO)
	for r in ys.size() - 1:
		for k in SEG:
			var n := (k + 1) % SEG
			var a := r * SEG + k
			var b := r * SEG + n
			idx.append_array(PackedInt32Array([a, a + SEG, b, b, a + SEG, b + SEG]))
	for side in [-1.0, 1.0]:
		# The eye, set where the socket has made room for it.
		var z := _form(EYE.y).y * pow(cos(asin(EYE.x / 0.079)), 0.86) + _relief(EYE.x, EYE.y, t)
		_ball(verts, codes, uvs, idx, Vector3(EYE.x * side, EYE.y, z - EYE_R + EYE_OUT), side)
		_ear(verts, codes, uvs, idx, side, float(t["ears"]))
	for i in verts.size():
		verts[i] = Vector3(verts[i].x * float(t["wide"]), verts[i].y * float(t["long"]), verts[i].z)
	var st := SurfaceTool.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = codes
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	st.create_from_arrays(arrays)
	st.generate_normals()
	return st.commit()


static func _ball(verts: PackedVector3Array, codes: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array, at: Vector3, side: float) -> void:
	var base := verts.size()
	var rows := 9
	var seg := 20
	for r in rows + 1:
		var tilt := PI * 0.5 * float(r) / rows     # from straight ahead out to the side
		for k in seg:
			var a := TAU * k / seg
			var n := Vector3(sin(tilt) * cos(a), sin(tilt) * sin(a), cos(tilt))
			verts.append(at + n * EYE_R)
			codes.append(Color(0, 1, 0))
			uvs.append(Vector2(n.x * side, n.y))   # x outward from the nose
	for r in rows:
		for k in seg:
			var a := base + r * seg + k
			var b := base + r * seg + (k + 1) % seg
			idx.append_array(PackedInt32Array([a, b, a + seg, b, b + seg, a + seg]))


static func _ear(verts: PackedVector3Array, codes: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array, side: float, size: float) -> void:
	## A shallow cup with a rolled rim, leaning back a little and standing off the head.
	var base := verts.size()
	var seg := 18
	# radius share, how far out from the head
	var rings := [[0.0, 0.003], [0.45, 0.004], [0.72, 0.009], [0.90, 0.0135], [1.0, 0.011], [0.92, 0.000], [0.70, -0.014]]
	for ring in rings:
		for k in seg:
			var a := TAU * k / seg
			var up := sin(a)
			var r := float(ring[0]) * size
			var tall := 0.0285 if up > 0.0 else 0.0255
			var fore := cos(a) * r * lerpf(0.0110, 0.0168, 0.5 + 0.5 * up * r)
			var y := 0.108 + up * r * tall
			var z := -0.012 + fore - up * r * 0.006
			# The back edge stands away from the skull more than the front.
			var out := 0.0815 + float(ring[1]) * 0.85 + (0.007 + 0.030 * (size - 0.95)) * clampf(-cos(a) * r, 0.0, 1.0)
			verts.append(Vector3(side * out, y, z))
			codes.append(Color(0, 0, 1))
			uvs.append(Vector2.ZERO)
	for r in rings.size() - 1:
		for k in seg:
			var a := base + r * seg + k
			var b := base + r * seg + (k + 1) % seg
			if side > 0.0:
				idx.append_array(PackedInt32Array([a, a + seg, b, b, a + seg, b + seg]))
			else:
				idx.append_array(PackedInt32Array([a, b, a + seg, b, b + seg, a + seg]))
