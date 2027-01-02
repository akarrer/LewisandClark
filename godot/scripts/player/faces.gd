class_name Faces
extends RefCounted
## A head for each man, in place of the mannequin's blank one: a simple, bold
## shape with a nose on it, and a face drawn on that by face.gdshader -- eyes,
## brows and mouth are drawn, not modelled. Glass eyes and modelled lips were
## tried, and looked like dolls. Every man's is his own (drawn from his key).
##
## Built in the head bone's space: +Y up, +Z the way he looks, origin at the
## top of the neck.

## They are storybook faces: large clear eyes, round cheeks and noses, brows held
## up, and a mouth that wants to smile. The same hand draws every man, whoever
## his people are; nobody is the joke.

## y, half width, front (z), back (z) -- the skull and jaw without features.
const FORM := [
	[-0.072, 0.0440, 0.030, -0.056], [-0.020, 0.0420, 0.030, -0.054], [0.000, 0.0430, 0.036, -0.055],
	[0.010, 0.0480, 0.053, -0.060], [0.019, 0.0570, 0.073, -0.066], [0.030, 0.0665, 0.085, -0.074], [0.046, 0.0745, 0.0915, -0.084],
	[0.062, 0.0790, 0.0945, -0.092], [0.080, 0.0815, 0.096, -0.099], [0.100, 0.0825, 0.096, -0.104],
	[0.122, 0.0825, 0.096, -0.107], [0.142, 0.0825, 0.096, -0.109], [0.165, 0.0815, 0.094, -0.108],
	[0.190, 0.0785, 0.087, -0.102], [0.212, 0.0710, 0.075, -0.091], [0.230, 0.0590, 0.059, -0.076],
	[0.244, 0.0420, 0.040, -0.056], [0.252, 0.0250, 0.020, -0.036], [0.255, 0.0, -0.008, -0.008],
]
const SEG := 72

## The shapes a head comes in: how wide at the jaw, the cheekbones, the temples
## and the crown against FORM, how long the face is, and its chin.
const SHAPES := {
	"oval": {"at": [0.96, 0.99, 1.0, 1.0], "long": 1.02, "chin": 1.0},
	"round": {"at": [1.13, 1.12, 1.03, 1.0], "long": 0.91, "chin": 0.5},
	"square": {"at": [1.16, 1.04, 0.99, 1.01], "long": 0.97, "chin": 1.5},
	"long": {"at": [0.98, 0.91, 0.91, 0.95], "long": 1.13, "chin": 1.6},
	"heart": {"at": [0.78, 0.99, 1.06, 1.03], "long": 1.02, "chin": 1.1},
	"pear": {"at": [1.24, 1.13, 0.96, 0.96], "long": 1.0, "chin": 0.6},
}
## The heights those four are measured at.
const SHAPE_AT := [0.034, 0.086, 0.145, 0.200]


static var _built := {}


static func traits_for(key: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key) + 311
	var t := {
		"wide": r.randf_range(0.97, 1.03), "long": r.randf_range(0.97, 1.03), "jaw": 0.0,
		"nose": r.randf_range(0.5, 1.6), "nose_wide": r.randf_range(0.85, 1.35),   # how long the bridge, how broad the end
		"tip": r.randf_range(0.8, 1.5), "turn": r.randf_range(-0.0030, 0.0035),    # a round end to it, tipped up or down
		"chin": r.randf_range(0.7, 1.2), "cheek": r.randf_range(0.7, 1.4),
		"smile": r.randf_range(0.65, 1.20), "slant": r.randf_range(-1.0, 1.0),     # a mouth up at one corner
		"brows": r.randf_range(-0.0015, 0.0035), "bushy": r.randf_range(0.75, 1.5), "ears": r.randf_range(0.98, 1.28),
		"freckles": 1.0 if r.randf() < 0.25 else 0.0,
		"stubble": r.randf_range(0.0, 0.5) if r.randf() < 0.5 else 0.0, "beard": 1.0 if r.randf() < 0.28 else 0.0,
		"line": r.randf_range(-0.006, 0.006),     # the hairline, high or low
		"shape": SHAPES.keys()[r.randi() % SHAPES.size()], "neck": r.randf_range(0.92, 1.10),
		"eye": r.randf_range(0.90, 1.10), "apart": r.randf_range(0.94, 1.08), "lid": r.randf_range(0.25, 0.95),
	}
	t.merge(TRAITS.get(key, {}), true)
	t["long"] = float(t["long"]) * float(SHAPES[t["shape"]]["long"])
	t["chin"] = float(t["chin"]) * float(SHAPES[t["shape"]]["chin"])
	t["hair"] = 1.0
	if key == "sacagawea" or key.get_slice("_", 0) in CorpsFigure.NATIONS:
		t["hair"] = 0.12 if key.begins_with("teton") and not key.contains("_woman") else 1.0   # shaven close, or thick
		t.merge({"stubble": 0.0, "beard": 0.0, "freckles": 0.0}, true)   # the beard was plucked
	if key == "sacagawea" or key.contains("_woman"):
		# Softer: a small nose, a round cheek, a finer brow, a larger eye.
		t.merge({"hair": 1.0, "shape": ["round", "heart", "egg"][absi(hash(key)) % 3] if SHAPES.has("egg") else "heart", "nose": 0.55, "nose_wide": 0.88, "tip": 0.72, "turn": 0.0025,
			"chin": 0.6, "cheek": 1.35, "bushy": 0.55, "brows": 0.003, "ears": 0.92, "eye": 1.12, "lid": 0.32, "neck": 0.86, "jaw": 0.0, "long": 0.97}, true)
		t.merge({"stubble": 0.0, "beard": 0.0, "freckles": 0.0, "line": 0.016}, true)
	return t


## The known faces: Lewis long-nosed, clean shaven, one for a half smile; Clark
## broad, freckled and easy; York open and strong.
const TRAITS := {
	"lewis": {"shape": "long", "neck": 0.95, "wide": 1.0, "long": 1.0, "nose": 1.6, "nose_wide": 0.95, "tip": 0.95, "turn": 0.001, "smile": 0.8, "slant": 0.8, "bushy": 0.9, "lid": 0.55, "ears": 1.05, "stubble": 0.0, "beard": 0.0, "freckles": 0.0},
	"clark": {"shape": "square", "neck": 1.06, "wide": 1.0, "long": 1.0, "nose": 0.8, "nose_wide": 1.25, "tip": 1.35, "turn": 0.002, "smile": 1.15, "slant": -0.3, "bushy": 1.4, "lid": 0.45, "ears": 1.15, "stubble": 0.0, "beard": 0.0, "freckles": 1.0},
	"york": {"shape": "pear", "neck": 1.10, "wide": 1.0, "long": 1.0, "nose": 0.7, "nose_wide": 1.35, "tip": 1.25, "turn": 0.0, "smile": 1.2, "slant": 0.3, "bushy": 1.25, "lid": 0.50, "ears": 1.05, "stubble": 0.0, "beard": 0.0, "freckles": 0.0},
	"drouillard": {"shape": "heart", "nose": 1.3, "nose_wide": 1.0, "slant": 1.0, "lid": 0.8, "bushy": 1.2, "stubble": 0.0, "beard": 0.0, "freckles": 0.0},
}


static func material(skin: Color, hair: Color, key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/player/face.gdshader")
	m.set_shader_parameter("skin", skin)
	m.set_shader_parameter("hair", hair)
	var t := traits_for(key)
	for k in ["stubble", "beard", "smile", "slant", "brows", "bushy", "freckles", "eye", "apart", "lid"]:
		m.set_shader_parameter(k, float(t[k]))
	m.set_shader_parameter("drawn", Vector2(float(t["wide"]), float(t["long"])))
	m.set_shader_parameter("blink", float(hash(key) % 1000) / 1000.0)
	var iris := [Color(0.30, 0.46, 0.60), Color(0.42, 0.28, 0.13), Color(0.26, 0.14, 0.07), Color(0.34, 0.46, 0.26)]
	m.set_shader_parameter("iris", iris[2] if skin.get_luminance() < 0.50 or key in ["sacagawea", "drouillard"] or key.get_slice("_", 0) in CorpsFigure.NATIONS else iris[hash(key) % 4])
	return m


static func build(key: String) -> ArrayMesh:
	if not _built.has(key):
		_built[key] = _build(traits_for(key))
	return _built[key]


static func _rows() -> PackedFloat32Array:
	## Close rows through the face, wider over the neck and crown.
	var ys := PackedFloat32Array()
	var y := -0.060
	while y < 0.2545:
		ys.append(y)
		y += 0.0026 if y > 0.044 and y < 0.100 else (0.0036 if y > -0.006 and y < 0.150 else 0.0085)
	ys.append(0.255)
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


static func _wide(y: float, t: Dictionary) -> float:
	## Half the width of this man's head at this height, or of his neck below it.
	var at: Array = SHAPES[t["shape"]]["at"]
	var by := float(at[0])
	for i in 3:
		by = lerpf(by, float(at[i + 1]), smoothstep(float(SHAPE_AT[i]), float(SHAPE_AT[i + 1]), y))
	by = lerpf(float(t["neck"]), by, smoothstep(0.004, 0.026, y))
	return _form(y).x * by + float(t["jaw"]) * _bump(0.0, y - 0.037, 1.0, 0.014)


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
	return smoothstep(0.004, 0.022, y) * (1.0 - smoothstep(top - 0.010, top + 0.002, y)) * smoothstep(-0.022, 0.004, z)


static func mouth(ax: float, smile: float) -> float:
	## How far the line of the mouth has risen at this distance from the middle.
	## face.gdshader has the same.
	return smile * 13.0 * minf(ax, 0.026) * minf(ax, 0.026)


static func _relief(x: float, y: float, t: Dictionary) -> float:
	## How far the few things that are modelled stand out of the front of the head.
	var ax := absf(x)
	var out := 0.0
	# The nose: a bridge, and a good round end to it.
	var broad := float(t["nose_wide"])
	var at := 0.0865 + float(t["turn"])
	var down := clampf((0.126 - y) / 0.036, 0.0, 1.0)
	out += 0.0095 * float(t["nose"]) * pow(down, 1.3) * smoothstep(at - 0.004, at + 0.014, y) * exp(-0.5 * pow(x / lerpf(0.0062, 0.0095 * broad, down), 2.0))
	# Round as a ball, not drawn up to a point.
	var ball := 1.0 - (x * x / pow(0.0150 * broad, 2.0) + pow((y - at) / (0.0138 * lerpf(1.0, float(t["tip"]), 0.5)), 2.0))
	out += 0.0135 * float(t["tip"]) * (sqrt(maxf(ball, 0.0)) * 0.75 + 0.25 * _bump(x, y - at, 0.0130 * broad, 0.0110))
	out += 0.0040 * _bump(ax - 0.0125 * broad, y - at + 0.0015, 0.0055, 0.0055)
	# A little room for the eyes, cheeks like apples, and a chin.
	out -= 0.0036 * _bump(ax - 0.030, y - 0.1160, 0.018, 0.016)
	out += 0.0070 * float(t["cheek"]) * _bump(ax - 0.0480, y - 0.0780, 0.0175, 0.0145)
	out += 0.0020 * _bump(x, y - 0.0560, 0.026, 0.014)
	out += 0.0060 * float(t["chin"]) * _bump(x, y - 0.0270, 0.0190, 0.0110)
	return out


static func _build(t: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var codes := PackedColorArray()   # r: hair, b: ear
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var ys := _rows()
	for y in ys:
		var f := _form(y)
		var w := _wide(y, t)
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
				var lip := _bump(x, y - 0.0575, 0.022, 0.0065)
				p += Vector3(s, -0.25, c).normalized() * 0.0075 * beard_at(absf(p.x), y, p.z) * (1.0 - lip) * (0.85 + 0.15 * sin(a * 15.0 + y * 60.0))
			var line := hairline(p.z) + float(t["line"]) * smoothstep(0.02, 0.07, p.z)
			var hair := smoothstep(line - 0.004, line + 0.010, y)
			if hair > 0.0:
				# Straight up at the crown, where the rings close, or they stay open.
				var n := Vector3(s, 0.35 if y > 0.18 else 0.0, c).normalized().lerp(Vector3.UP, smoothstep(0.225, 0.255, y))
				# Thick hair, in soft locks, springing out over the ears.
				var lock := sin(a * 9.0 + y * 42.0) + 0.4 * sin(a * 17.0 + y * 30.0)
				var side := 0.8 * _bump(p.z + 0.030, y - 0.166, 0.050, 0.014) + 0.7 * _bump(p.z + 0.085, y - 0.050, 0.030, 0.030)
				# Drawn in to the nape, not cut off round it like a bowl.
				var nape := lerpf(0.25, 1.0, smoothstep(0.0, 0.065, y - line)) if c < 0.0 else 1.0
				p += n * hair * nape * float(t["hair"]) * (0.0085 + 0.0070 * side + 0.0026 * lock * (1.0 - smoothstep(0.205, 0.240, y)))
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
		_ear(verts, codes, uvs, idx, side, t)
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


static func _ear(verts: PackedVector3Array, codes: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array, side: float, t: Dictionary) -> void:
	## A shallow cup with a rolled rim, leaning back a little and lying close to the head.
	var size := float(t["ears"])
	var base := verts.size()
	var seg := 18
	# radius share, how far out from the head
	var rings := [[0.0, 0.002], [0.45, 0.003], [0.72, 0.006], [0.90, 0.0095], [1.0, 0.0075], [0.92, -0.001], [0.70, -0.014]]
	for ring in rings:
		for k in seg:
			var a := TAU * k / seg
			var up := sin(a)
			var r := float(ring[0]) * size
			var tall := 0.0250 if up > 0.0 else 0.0225
			var fore := cos(a) * r * lerpf(0.0092, 0.0148, 0.5 + 0.5 * up * r)
			var y := 0.108 + up * r * tall
			var z := -0.012 + fore - up * r * 0.006
			# The back edge stands away from the skull more than the front.
			var out := _wide(y, t) + 0.0015 + float(ring[1]) + (0.0035 + 0.022 * (size - 0.95)) * clampf(-cos(a) * r, 0.0, 1.0)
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
