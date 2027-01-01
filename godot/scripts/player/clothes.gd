class_name Clothes
extends RefCounted
## Dresses the mannequin in cloth rather than paint. The mannequin is a
## sculpted, muscled figure, and painting a coat on it gave every man a
## superhero's bodysuit: pectorals, abdominals and thigh muscles showing
## through the wool. Here the mesh itself is changed, in its rest pose, so the
## same skeleton and animations still drive it:
##
## - where clothing covers the body the surface is smoothed (Taubin, which
##   does not shrink it) and let out a little, so it hangs as cloth;
## - a skirt is added from the waist to the thigh (a hunting frock, or a coat's
##   open-fronted skirts), skinned between the hips and the thighs so it swings
##   with the walk without splitting into trouser legs;
## - a cape for the hunting frock, cut from the shoulders of the body itself so
##   it lies on them and moves with them; a belt, a collar and a neck-stock;
## - the mannequin's head is taken off (Faces models one for each man);
## - every vertex carries its rest position in CUSTOM0 (w = 1 on the skirt, 2 the
##   cape, 3 the belt, 4 the collar, 5 the stock; a quarter more on an inside),
##   so outfit.gdshader can paint a face, a hairline and the skirt in body
##   space whatever pose the skeleton is in.
##
## One dressed mesh per cut, shared by everyone who wears it.

## Bones (Universal Animation Library skeleton; see the indices in
## outfit.gdshader) and how much each is covered, and let out.
const HIPS := 1
const THIGH_L := 45
const THIGH_R := 49
const COVER := {
	1: 1.0, 2: 1.0, 3: 1.0, 4: 1.0, 5: 0.45,       # hips, spine, neck (the collar)
	7: 1.0, 8: 1.0, 9: 0.8, 26: 1.0, 27: 1.0, 28: 0.8,  # shoulders, upper arms, forearms
	45: 1.0, 49: 1.0,                               # thighs: breeches
	46: 1.0, 50: 1.0,                               # shins: leggings, closer fitting
}
const LET_OUT := {1: 0.016, 2: 0.018, 3: 0.018, 4: 0.014, 5: 0.004, 7: 0.004, 8: 0.006, 9: 0.006,
	26: 0.004, 27: 0.006, 28: 0.006, 45: 0.012, 49: 0.012, 46: 0.013, 50: 0.013}

## Cuts: how far the skirt hangs (y in the rest pose; the knee is at 0.53) and
## whether it is open down the front.
const CUTS := {
	"frock": {"hem": 0.62, "open": 0.0, "cape": true, "belt": true, "collar": 0.040},  # a hunting shirt, belted, to mid-thigh, caped
	"coat": {"hem": 0.56, "open": 0.42, "collar": 0.062},     # an officer's coat, skirts open in front
	# Breechcloth, leggings and moccasins; and the same with a buffalo robe.
	"clout": {"hem": 0.66, "open": 0.0, "belt": true, "bare": true, "clout": 0.62},
	"robe": {"hem": 0.66, "open": 0.0, "belt": true, "bare": true, "clout": 0.62, "robe": true},
	# A shirt and a long dress of skins, without and with the robe; a blanket coat.
	"skins": {"hem": 0.66, "open": 0.0, "belt": true, "bare": true, "cape": true},
	"skins_robe": {"hem": 0.66, "open": 0.0, "belt": true, "bare": true, "robe": true},
	"dress": {"hem": 0.30, "open": 0.0, "belt": true, "bare": true, "cape": true},
	"dress_robe": {"hem": 0.30, "open": 0.0, "belt": true, "bare": true, "robe": true},
	# The same with a skirt of shredded cedar bark to the knee, as the Clatsop women wore.
	"bark_robe": {"hem": 0.46, "open": 0.0, "belt": true, "bare": true, "robe": true},
	"capote": {"hem": 0.50, "open": 0.0, "belt": true, "collar": 0.066},
	"shirt": {"hem": 0.78, "open": 0.0, "belt": true, "bare": true},     # a shirt worn out over the breeches
}

static var _dressed := {}


static func dress(src: ArrayMesh, cut: String) -> ArrayMesh:
	var key := "%d|%s" % [src.get_instance_id(), cut]
	if not _dressed.has(key):
		_dressed[key] = _build(src, CUTS.get(cut, CUTS["frock"]))
	return _dressed[key]


static func _build(src: ArrayMesh, spec: Dictionary) -> ArrayMesh:
	var hem := float(spec["hem"])
	var surfaces: Array = []
	for s in src.get_surface_count():
		surfaces.append(src.surface_get_arrays(s))
	# Weld the surfaces into one set of points: the mesh is split along its UV
	# seams and into two surfaces, and smoothing each piece apart opens gaps.
	var weld := {}
	var pos: Array[Vector3] = []
	var cover: Array[float] = []
	var out_by: Array[float] = []
	var thigh: Array[float] = []
	var arm: Array[float] = []
	var trunk: Array[float] = []
	var ids: Array = []
	for a in surfaces:
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var B: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var sid := PackedInt32Array()
		sid.resize(V.size())
		for i in V.size():
			var k := Vector3i((V[i] * 10000.0).round())
			if not weld.has(k):
				weld[k] = pos.size()
				pos.append(V[i])
				var c := 0.0
				var o := 0.0
				var th := 0.0
				var ar := 0.0
				var tr := 0.0
				for j in 4:
					var b := B[i * 4 + j]
					var w := W[i * 4 + j]
					c += w * float(COVER.get(b, 0.0))
					o += w * float(LET_OUT.get(b, 0.0))
					if b == THIGH_L or b == THIGH_R:
						th += w
					if b in [8, 9, 27, 28]:
						ar += w
					elif b in [7, 26] and absf(V[i].x) > 0.15:
						ar += w   # the deltoid, out past the body: part of the sleeve
					if b in [2, 3, 4]:
						tr += w
				cover.append(c)
				out_by.append(o)
				thigh.append(th)
				arm.append(ar)
				trunk.append(tr)
			sid[i] = weld[k]
		ids.append(sid)
	var n := pos.size()
	var nbrs: Array = []
	nbrs.resize(n)
	for i in n:
		nbrs[i] = {}
	for si in surfaces.size():
		var I: PackedInt32Array = surfaces[si][Mesh.ARRAY_INDEX]
		var sid: PackedInt32Array = ids[si]
		for t in range(0, I.size(), 3):
			var a := sid[I[t]]
			var b := sid[I[t + 1]]
			var c := sid[I[t + 2]]
			nbrs[a][b] = true; nbrs[a][c] = true
			nbrs[b][a] = true; nbrs[b][c] = true
			nbrs[c][a] = true; nbrs[c][b] = true
	# Taubin smoothing: a shrinking step and an inflating one, alternately, so
	# the muscles go and the volume stays.
	for it in 24:
		var lam := 0.5 if it % 2 == 0 else -0.53
		var nxt := pos.duplicate()
		for i in n:
			if cover[i] <= 0.0 or nbrs[i].is_empty():
				continue
			var avg := Vector3.ZERO
			for j in nbrs[i]:
				avg += pos[j]
			avg /= float(nbrs[i].size())
			nxt[i] = pos[i] + (avg - pos[i]) * lam * cover[i]
		pos = nxt
	_ease_shoulders(surfaces, ids, nbrs, pos)
	_tailor_sleeves(pos, arm)
	_flatten_chest(pos, trunk)
	_fill_waist(pos, trunk)
	_fill_legs(pos, thigh)
	# Normals of the smoothed surface, then let the cloth out along them.
	var nrm: Array[Vector3] = []
	nrm.resize(n)
	nrm.fill(Vector3.ZERO)
	for si in surfaces.size():
		var I: PackedInt32Array = surfaces[si][Mesh.ARRAY_INDEX]
		var sid: PackedInt32Array = ids[si]
		for t in range(0, I.size(), 3):
			var a := sid[I[t]]
			var b := sid[I[t + 1]]
			var c := sid[I[t + 2]]
			# Clockwise is the outside in Godot: this way round, or the cloth is
			# taken in instead of let out, and lit from the inside.
			var f := (pos[c] - pos[a]).cross(pos[b] - pos[a])
			nrm[a] += f; nrm[b] += f; nrm[c] += f
	for i in n:
		nrm[i] = nrm[i].normalized() if nrm[i].length() > 1e-9 else Vector3.UP
		# Skin is not let out as cloth is.
		pos[i] += nrm[i] * out_by[i] * (0.15 if spec.has("clout") and arm[i] < 0.3 and thigh[i] < 0.3 and pos[i].y > 1.0 else 1.0)
		# The cuff turned back, and the legging loose over the shoe.
		if not spec.has("clout"):
			pos[i] += nrm[i] * 0.008 * smoothstep(0.650, 0.664, absf(pos[i].x)) * (1.0 - smoothstep(0.722, 0.730, absf(pos[i].x))) * float(pos[i].y > 1.2)
		pos[i] += nrm[i] * 0.007 * smoothstep(0.108, 0.120, pos[i].y) * (1.0 - smoothstep(0.13, 0.20, pos[i].y))
		# Under the skirt the thighs are slimmed, so a stride that lifts the knee
		# into the cloth does not bring it out through the front. Nothing sees
		# them there; below the hem the breeches are full.
		var under := smoothstep(hem - 0.03, hem + 0.05, pos[i].y)
		pos[i] -= nrm[i] * (0.012 if spec.has("clout") else 0.045) * thigh[i] * under

		# The neckline lies flat under the collar, whatever the neck was doing.
		if pos[i].y > 1.44 and pos[i].y < 1.60 and absf(pos[i].x) < 0.34 and cover[i] > 0.0:
			var from_neck := Vector2(pos[i].x, pos[i].z + 0.01).length()
			var seam := lerpf(1.492, 1.474, smoothstep(0.09, 0.20, from_neck))
			pos[i].y = minf(pos[i].y, lerpf(seam, 1.51, smoothstep(0.25, 0.34, absf(pos[i].x))))
	_even_trunk(pos, trunk, nbrs)
	var tris: Array = []
	for si in surfaces.size():
		var I: PackedInt32Array = surfaces[si][Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			tris.append([ids[si][I[t]], ids[si][I[t + 1]], ids[si][I[t + 2]]])
	var shell := _arm_shells(tris, n, pos)
	for i in n:
		# The body's own shoulder ends inside the sleeve that is set on to it.
		if shell[i] == 0 and absf(pos[i].x) > 0.140 and pos[i].y > 1.27:
			var inside := smoothstep(1.27, 1.34, pos[i].y)
			pos[i].x = signf(pos[i].x) * lerpf(absf(pos[i].x), 0.140 + (absf(pos[i].x) - 0.140) * 0.35, inside)
		if shell[i] == 0 and absf(pos[i].x) > 0.09 and pos[i].y > 1.40:
			pos[i].y = minf(pos[i].y, 1.480 - 0.60 * (absf(pos[i].x) - 0.09))
	nrm.fill(Vector3.ZERO)
	for si in surfaces.size():
		var I: PackedInt32Array = surfaces[si][Mesh.ARRAY_INDEX]
		var sid: PackedInt32Array = ids[si]
		for t in range(0, I.size(), 3):
			var f := (pos[sid[I[t + 2]]] - pos[sid[I[t]]]).cross(pos[sid[I[t + 1]]] - pos[sid[I[t]]])
			for j in 3:
				nrm[sid[I[t + j]]] += f
	for i in n:
		nrm[i] = nrm[i].normalized() if nrm[i].length() > 1e-9 else Vector3.UP

	var out := ArrayMesh.new()
	var fmt_custom := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	for si in surfaces.size():
		var a: Array = surfaces[si].duplicate()
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var was := V.duplicate()
		var sid: PackedInt32Array = ids[si]
		var rest := PackedFloat32Array()
		rest.resize(V.size() * 4)
		for i in V.size():
			rest[i * 4] = V[i].x
			rest[i * 4 + 1] = V[i].y
			rest[i * 4 + 2] = V[i].z
			rest[i * 4 + 3] = 0.0
			var c := cover[sid[i]]
			if c > 0.0:
				V[i] = pos[sid[i]]
				# The dressed surface's own place, or lines painted in it wander over
				# muscles that are no longer there.
				rest[i * 4] = V[i].x
				rest[i * 4 + 1] = V[i].y
				rest[i * 4 + 2] = V[i].z
				N[i] = N[i].lerp(nrm[sid[i]], minf(c, 1.0)).normalized()
		a[Mesh.ARRAY_VERTEX] = V
		a[Mesh.ARRAY_NORMAL] = N
		a[Mesh.ARRAY_TANGENT] = null
		a[Mesh.ARRAY_CUSTOM0] = rest
		a[Mesh.ARRAY_INDEX] = _headless(a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], was)
		a[Mesh.ARRAY_INDEX] = _armless(a[Mesh.ARRAY_INDEX], sid, shell, was)
		a[Mesh.ARRAY_INDEX] = _handless(a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], was)
		if si == 0:
			for k in Mesh.ARRAY_MAX:
				if not k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_INDEX]:
					a[k] = null
			_set_in_sleeves(a, pos, shell)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt_custom)
		if si == 0 and spec.get("cape", false):
			_add_cape(out, a, fmt_custom)
	_add_hands(out, fmt_custom)
	_add_cuffs(out, fmt_custom, pos, bool(spec.get("bare", false)))
	_add_skirt(out, spec, fmt_custom, pos)
	if spec.get("belt", false):
		_add_belt(out, fmt_custom, pos, 0.88 if spec.has("clout") else 1.0)
	if spec.get("robe", false):
		_add_robe(out, fmt_custom)
	_add_neck(out, float(spec.get("collar", 0.0)), bool(spec.get("bare", false)), fmt_custom)
	return _as_one(out, fmt_custom, spec.has("clout"))


static func _as_one(parts: ArrayMesh, fmt: int, bare_arms := false) -> ArrayMesh:
	## Every piece wears the same material, so they are drawn as one: a figure in
	## seven surfaces is seven draws, and as many again in each shadow.
	var kinds := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0]
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var idx := PackedInt32Array()
	var base := 0
	for s in parts.get_surface_count():
		var a := parts.surface_get_arrays(s)
		for k in kinds:
			if all[k] == null:
				all[k] = a[k]
			else:
				all[k].append_array(a[k])
		for i in a[Mesh.ARRAY_INDEX]:
			idx.append(i + base)
		base += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	all[Mesh.ARRAY_INDEX] = idx
	if bare_arms:
		_bare_arms(all)
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, fmt)
	return one


## How thick a bare arm is, from the shoulder to the wrist: how far out, and the radius.
const BARE_ARM := [[0.240, 0.078], [0.300, 0.060], [0.380, 0.052], [0.450, 0.046], [0.520, 0.0475], [0.600, 0.041], [0.680, 0.0305], [0.735, 0.0285]]


static func _bare_arms(all: Array) -> void:
	## An arm without a sleeve: taken in to one smooth taper, over every piece
	## it is made of, so that no seam or cuff is left to see.
	var V: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = all[Mesh.ARRAY_NORMAL]
	var R: PackedFloat32Array = all[Mesh.ARRAY_CUSTOM0]
	for i in V.size():
		var x := absf(V[i].x)
		if R[i * 4 + 3] > 0.5 or x < float(BARE_ARM[0][0]) or x > float(BARE_ARM[-1][0]) or V[i].y < 1.2:
			continue
		var most := float(BARE_ARM[-1][1])
		for k in BARE_ARM.size() - 1:
			if x <= float(BARE_ARM[k + 1][0]):
				most = lerpf(float(BARE_ARM[k][1]), float(BARE_ARM[k + 1][1]), smoothstep(float(BARE_ARM[k][0]), float(BARE_ARM[k + 1][0]), x))
				break
		var mid := ARM_AXIS.lerp(Vector2(1.4400, -0.0680), smoothstep(0.60, 0.72, x))
		var off := Vector2(V[i].y, V[i].z) - mid
		if off.length() < 0.004:
			continue
		var on := smoothstep(0.24, 0.31, x)
		var to := off.normalized() * lerpf(off.length(), most if off.length() > most * 0.72 else off.length(), on)
		V[i].y = mid.x + to.x
		V[i].z = mid.y + to.y
		N[i] = N[i].lerp(Vector3(0.0, off.x, off.y).normalized(), 0.9 * on).normalized()
		R[i * 4 + 1] = V[i].y
		R[i * 4 + 2] = V[i].z
	all[Mesh.ARRAY_VERTEX] = V
	all[Mesh.ARRAY_NORMAL] = N
	all[Mesh.ARRAY_CUSTOM0] = R


static func _headless(idx: PackedInt32Array, B: PackedInt32Array, W: PackedFloat32Array, was: PackedVector3Array) -> PackedInt32Array:
	## The triangles that are not the mannequin's head (Faces brings another).
	var kept := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var head := true
		for j in 3:
			var v := idx[t + j]
			var w := 0.0
			for k in 4:
				if B[v * 4 + k] == 6:
					w += W[v * 4 + k]
			if w < 0.35 or was[v].y < 1.555:
				head = false
		if not head:
			kept.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
	return kept


static func _handless(idx: PackedInt32Array, B: PackedInt32Array, W: PackedFloat32Array, was: PackedVector3Array) -> PackedInt32Array:
	## The triangles that are not the mannequin's hands, which are strung
	## together out of beads at every knuckle (_add_hands makes others).
	var kept := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var hand := true
		for j in 3:
			var w := 0.0
			for k in 4:
				var b := B[idx[t + j] * 4 + k]
				if (b >= HAND_L and b < HAND_L + 16) or (b >= HAND_R and b < HAND_R + 16):
					w += W[idx[t + j] * 4 + k]
			# Nor the end of the forearm beyond the cuff: the new wrist is there.
			if w < 0.5 and absf(was[idx[t + j]].x) < 0.690:
				hand = false
		if not hand:
			kept.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
	return kept


const HAND_L := 10
const HAND_R := 29
## Each finger: its three bones after the hand's, where they sit in the rest pose
## (the left hand; the right is its mirror), where it ends, and its thickness at
## the root and the tip.
const FINGERS := [
	[1, Vector3(0.8588, 1.4388, -0.0345), Vector3(0.8995, 1.4388, -0.0345), Vector3(0.9343, 1.4388, -0.0345), Vector3(0.9640, 1.4375, -0.0345), 0.0128, 0.0096],
	[4, Vector3(0.8605, 1.4412, -0.0602), Vector3(0.9028, 1.4412, -0.0622), Vector3(0.9367, 1.4412, -0.0637), Vector3(0.9680, 1.4400, -0.0652), 0.0131, 0.0098],
	[10, Vector3(0.8580, 1.4409, -0.0825), Vector3(0.8973, 1.4409, -0.0839), Vector3(0.9282, 1.4409, -0.0850), Vector3(0.9590, 1.4396, -0.0861), 0.0125, 0.0094],
	[7, Vector3(0.8466, 1.4392, -0.1062), Vector3(0.8868, 1.4392, -0.1089), Vector3(0.9144, 1.4392, -0.1108), Vector3(0.9400, 1.4380, -0.1126), 0.0112, 0.0086],
	[13, Vector3(0.7662, 1.4180, -0.0318), Vector3(0.8004, 1.3988, -0.0141), Vector3(0.8394, 1.3769, 0.0061), Vector3(0.8660, 1.3620, 0.0196), 0.0205, 0.0108],
]


static func _add_hands(out: ArrayMesh, fmt: int) -> void:
	## A palm, and five fingers that run smooth from the knuckle to a round tip.
	for side in [1.0, -1.0]:
		var hand := HAND_L if side > 0.0 else HAND_R
		var palm := Sheet.new()
		const ROUND := 20
		# x, middle height, middle depth, half thickness, half breadth
		var rings := [[0.690, 1.4405, -0.0680, 0.0270, 0.0290], [0.728, 1.4400, -0.0675, 0.0262, 0.0290], [0.748, 1.4390, -0.0670, 0.0240, 0.0300], [0.768, 1.4380, -0.0665, 0.0225, 0.0345],
				[0.790, 1.4365, -0.0670, 0.0225, 0.0410], [0.818, 1.4370, -0.0680, 0.0210, 0.0455], [0.842, 1.4385, -0.0690, 0.0180, 0.0470],
				[0.860, 1.4395, -0.0695, 0.0150, 0.0455], [0.872, 1.4400, -0.0695, 0.0105, 0.0410], [0.877, 1.4400, -0.0695, 0.0, 0.0]]
		for r in rings.size():
			var row: Array = rings[r]
			for k in ROUND + 1:
				var ang := -TAU * float(k % ROUND) / ROUND
				# Rather square, with the corners off.
				var c := signf(cos(ang)) * pow(absf(cos(ang)), 0.75)
				var s := signf(sin(ang)) * pow(absf(sin(ang)), 0.75)
				# The heel of the thumb fills the palm on its own side.
				var heel := 0.006 * exp(-pow((float(row[0]) - 0.785) / 0.022, 2.0)) * maxf(-s, 0.0) * maxf(c, 0.0)
				var p := Vector3(float(row[0]) * side, float(row[1]) + s * float(row[3]) - heel, float(row[2]) + c * float(row[4]))
				if side < 0.0:
					p.y = float(row[1]) - s * float(row[3]) - 0.006 * exp(-pow((float(row[0]) - 0.785) / 0.022, 2.0)) * maxf(s, 0.0) * maxf(c, 0.0)
				var own: float = [0.0, 0.35, 0.80, 1.0][mini(r, 3)]      # the wrist gives between arm and hand
				palm.add(p, Vector2(float(k) / ROUND, float(r) / 9.0), 0.0, PackedInt32Array([hand, hand - 1, 0, 0]), PackedFloat32Array([own, 1.0 - own, 0.0, 0.0]))
		palm.stitch(rings.size() - 1, ROUND)
		palm.commit(out, fmt, false)
		for f in FINGERS:
			_add_finger(out, fmt, f, side, hand)


static func _add_cuffs(out: ArrayMesh, fmt: int, body: Array[Vector3], plain: bool) -> void:
	## The end of the sleeve, turned back on itself (or plain), closed round the wrist.
	const ROUND := 24
	for side in [1.0, -1.0]:
		var mid := Vector2.ZERO
		var ring: Array[Vector2] = []
		for p in body:
			if p.x * side > 0.656 and p.x * side < 0.690 and p.y > 1.3:
				ring.append(Vector2(p.y, p.z))
				mid += Vector2(p.y, p.z)
		if ring.is_empty():
			return
		mid /= ring.size()
		var most := 0.0
		var mean := 0.0
		for q in ring:
			most = maxf(most, q.distance_to(mid))
			mean += q.distance_to(mid) / ring.size()
		var wide := lerpf(mean, most, 0.4) - (0.004 if plain else 0.0)
		var sheet := Sheet.new()
		# How far along the arm, and how far out from the widest of the sleeve.
		var rows := [[0.650, -0.007], [0.654, 0.0015], [0.690, 0.0], [0.722, -0.004], [0.7275, -0.007], [0.7265, -0.011], [0.7225, 0.024 - wide]]
		for r in rows.size():
			for k in ROUND + 1:
				var ang: float = -TAU * side * float(k % ROUND) / ROUND
				var at: Vector2 = mid.lerp(Vector2(1.4400, -0.0680), smoothstep(0.66, 0.73, float(rows[r][0]))) + Vector2(sin(ang), cos(ang)) * (wide + float(rows[r][1]))
				sheet.add(Vector3(float(rows[r][0]) * side, at.x, at.y), Vector2(float(k) / ROUND, float(r) / 6.0), 0.0,
						PackedInt32Array([(HAND_L if side > 0.0 else HAND_R) - 1, 0, 0, 0]), PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		sheet.stitch(rows.size() - 1, ROUND)
		sheet.commit(out, fmt)


static func _add_finger(out: ArrayMesh, fmt: int, f: Array, side: float, hand: int) -> void:
	const ROUND := 12
	var at: Array[Vector3] = []
	for i in 4:
		var p: Vector3 = f[1 + i]
		at.append(Vector3(p.x * side, p.y, p.z))
	var far := [0.0, at[0].distance_to(at[1]), 0.0, 0.0]
	far[2] = float(far[1]) + at[1].distance_to(at[2])
	far[3] = float(far[2]) + at[2].distance_to(at[3])
	var fat := float(f[5])
	var tip := float(f[6])
	var whole: float = far[3]
	var end := whole - tip          # where the tip begins to round
	var rows: Array[float] = [-0.018, -0.0165, -0.012, -0.006]   # rounded at the root too
	for i in 11:
		rows.append(end * float(i) / 10.0)
	for i in range(1, 6):
		rows.append(end + tip * sin(PI * 0.5 * i / 5.0))
	var tube := Sheet.new()
	for r in rows.size():
		var d := rows[r]
		var seg := 0 if d < float(far[1]) else (1 if d < float(far[2]) else 2)
		var way := (at[seg + 1] - at[seg]).normalized()
		var mid := at[seg] + way * (d - float(far[seg]))
		var u := (Vector3.BACK - way * way.z).normalized()
		var v := way.cross(u)
		var thick := lerpf(fat, tip, clampf(d / end, 0.0, 1.0))
		# Barely fuller at the joints, and domed at the end.
		for j in [1, 2]:
			thick *= 1.0 + 0.035 * exp(-pow((d - float(far[j])) / 0.006, 2.0))
		if d < 0.0:
			thick *= sqrt(maxf(0.0, 1.0 - pow(d / 0.018, 2.0)))
		if d > end:
			thick *= sqrt(maxf(0.0, 1.0 - pow((d - end) / tip, 2.0)))
		var on := [smoothstep(-0.012, 0.006, d), smoothstep(-0.009, 0.009, d - float(far[1])), smoothstep(-0.008, 0.008, d - float(far[2]))]
		var w0: float = 1.0 - float(on[0])
		var w2: float = float(on[1]) * (1.0 - float(on[2]))
		var w1: float = float(on[0]) * (1.0 - float(on[1]))
		for k in ROUND + 1:
			var ang := TAU * float(k % ROUND) / ROUND
			tube.add(mid + (u * cos(ang) + v * sin(ang)) * thick, Vector2(float(k) / ROUND, d / whole), 0.0,
					PackedInt32Array([hand, hand + int(f[0]), hand + int(f[0]) + 1, hand + int(f[0]) + 2]),
					PackedFloat32Array([w0, w1, w2, maxf(0.0, 1.0 - w0 - w1 - w2)]))
	tube.stitch(rows.size() - 1, ROUND)
	tube.commit(out, fmt, false)


static func _armless(idx: PackedInt32Array, sid: PackedInt32Array, shell: PackedByteArray, was: PackedVector3Array) -> PackedInt32Array:
	## Without the round ends of the arms, whose place the sleeves take.
	var kept := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var end := true
		for j in 3:
			if shell[sid[idx[t + j]]] == 0 or absf(was[idx[t + j]].x) > SLEEVE_ON + 0.012:
				end = false
		if not end:
			kept.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
	return kept


## The seam at the waist where a skirt is sewn on, and a belt goes round.
const WAIST := 1.045


static func _fill_waist(pos: Array[Vector3], trunk: Array[float]) -> void:
	## The mannequin is cut in at the waist like an athlete; a loose frock over a
	## shirt is not. Everything from the hips to the ribs is brought out to a
	## plain oval at least.
	for i in pos.size():
		if trunk[i] <= 0.0 or pos[i].y < 0.90 or pos[i].y > 1.38 or absf(pos[i].x) > 0.24:
			continue
		var up := smoothstep(WAIST, 1.30, pos[i].y)
		var rx := lerpf(0.158, 0.172, up)
		var mid := lerpf(-0.012, -0.022, up)
		# In front it falls straight from the breast to the belt.
		var rz := lerpf(0.120, 0.158, up) if pos[i].z > mid else lerpf(0.120, 0.124, up)
		var e := Vector2(pos[i].x / rx, (pos[i].z - mid) / rz)
		if e.length() < 1.0 and e.length() > 0.2:
			var full := e.normalized()
			var by := trunk[i] * (1.0 - smoothstep(1.30, 1.38, pos[i].y))
			pos[i].x = lerpf(pos[i].x, full.x * rx, by)
			pos[i].z = lerpf(pos[i].z, mid + full.y * rz, by)


static func _even_trunk(pos: Array[Vector3], trunk: Array[float], nbrs: Array) -> void:
	## Filling and flattening each leave an edge where they stop -- a crease
	## across the breast like a cuirass. Cloth has none.
	for it in 48:
		var lam := 0.5 if it % 2 == 0 else -0.44
		var next := pos.duplicate()
		for i in pos.size():
			if trunk[i] < 0.05 or pos[i].y > 1.44 or nbrs[i].is_empty():
				continue
			var avg := Vector3.ZERO
			for j in nbrs[i]:
				avg += pos[j]
			next[i] = pos[i] + (avg / float(nbrs[i].size()) - pos[i]) * lam * trunk[i]
		for i in pos.size():
			pos[i] = next[i]


static func _fill_legs(pos: Array[Vector3], thigh: Array[float]) -> void:
	## Leggings hang straight from the knee to the shoe; the mannequin's calves
	## and ankles are cut in like a dancer's.
	for i in pos.size():
		var y := pos[i].y
		if y < 0.115 or y > 0.80 or thigh[i] < 0.0 or absf(pos[i].x) > 0.24:
			continue
		var side := signf(pos[i].x)
		var axis := Vector2(0.089 * side, lerpf(-0.036, -0.004, smoothstep(0.10, 0.45, y)))
		var off := Vector2(pos[i].x, pos[i].z) - axis
		if off.length() < 0.004:
			continue
		var least := lerpf(0.046, 0.059, smoothstep(0.13, 0.42, y)) if y < 0.5 else lerpf(0.059, 0.080, smoothstep(0.5, 0.75, y))
		least *= smoothstep(0.108, 0.150, y) * (1.0 - smoothstep(0.72, 0.80, y))
		if off.length() < least:
			off = off.normalized() * least
			pos[i] = Vector3(axis.x + off.x, y, axis.y + off.y)


## One sheet of cloth under construction: the arrays a skinned surface wants.
class Sheet:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var rest := PackedFloat32Array()
	var idx := PackedInt32Array()

	func add(p: Vector3, uv: Vector2, code: float, b: PackedInt32Array, w: PackedFloat32Array) -> void:
		verts.append(p)
		norms.append(Vector3.ZERO)
		uvs.append(uv)
		bones.append_array(b)
		weights.append_array(w)
		rest.append_array(PackedFloat32Array([p.x, p.y, p.z, code]))

	func stitch(rows: int, seg: int, skip := Callable()) -> void:
		## Join rows + 1 rings of seg + 1 points; the last of each lies on the first.
		for r in rows:
			for k in seg:
				if skip.is_valid() and skip.call(k):
					continue
				var a := r * (seg + 1) + k
				idx.append_array(PackedInt32Array([a, a + seg + 1, a + 1, a + 1, a + seg + 1, a + seg + 2]))
		for t in range(0, idx.size(), 3):
			var f := (verts[idx[t + 2]] - verts[idx[t]]).cross(verts[idx[t + 1]] - verts[idx[t]])
			for j in 3:
				norms[idx[t + j]] += f
		for r in rows + 1:
			var first := r * (seg + 1)
			var both := norms[first] + norms[first + seg]
			norms[first] = both
			norms[first + seg] = both
		for i in norms.size():
			norms[i] = norms[i].normalized() if norms[i].length() > 1e-12 else Vector3.UP

	func commit(out: ArrayMesh, fmt: int, lined := true) -> void:
		if lined:
			Clothes._inside_too(verts, norms, uvs, bones, weights, rest, idx)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_NORMAL] = norms
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		a[Mesh.ARRAY_CUSTOM0] = rest
		a[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)


static func _add_skirt(out: ArrayMesh, spec: Dictionary, fmt: int, body: Array[Vector3]) -> void:
	## A skirt from the waist to the hem: gathered close at the waist and falling
	## in folds, its lower rows shared between the hips and whichever thigh they
	## hang over, so it swings with the stride but stays one piece of cloth.
	var seg := 60
	var rows := 9
	var hem := float(spec["hem"])
	var reach := _reach(body, WAIST, hem, rows, seg)
	var open := float(spec["open"])   # radians each side of the front left open
	var sheet := Sheet.new()
	for r in rows + 1:
		var t := float(r) / rows
		var y := lerpf(WAIST, hem, t)
		for k in seg + 1:
			var ang := TAU * float(k % seg) / seg      # 0 at the front (+Z)
			var least := Vector2(sin(ang) * lerpf(0.166, 0.215, sqrt(t)), cos(ang) * lerpf(0.126, 0.192, sqrt(t))).length() * (0.88 if spec.has("clout") else 1.0)
			# Never inside the body: out past the widest of hips and thighs at
			# this height and bearing. A fixed ellipse left the mannequin's
			# sculpted thighs standing out through the cloth even at rest.
			var far := maxf(least, float(reach[r][k % seg]) + lerpf(0.004, 0.020, smoothstep(0.0, 0.25, t)))
			# Folds: uneven, deeper toward the hem, none where it is sewn on.
			var fold := sin(ang * 9.0 + 0.7) * 0.6 + sin(ang * 14.0 + 2.1) * 0.4
			far += fold * 0.011 * smoothstep(0.05, 1.0, t)
			var p := Vector3(sin(ang) * far, y + 0.006 * fold * t, cos(ang) * far - 0.02)
			var side := smoothstep(-0.06, 0.06, p.x)   # 1 over the left thigh
			# Only partly the thigh's: hung wholly on it, the front was hoisted to
			# a peak at every step. What the leg would come through, the shader
			# lays over it (off_leg).
			var hang := smoothstep(0.0, 1.0, t * 1.05) * lerpf(0.55, 0.62, smoothstep(-0.3, 0.7, cos(ang)))
			var spine := 0.5 * (1.0 - smoothstep(0.0, 0.3, t))   # at the waist it moves as the waist does
			sheet.add(p, Vector2(float(k) / seg * 3.0, t), 1.0, PackedInt32Array([HIPS, THIGH_L, THIGH_R, SPINE_LOW]),
					PackedFloat32Array([(1.0 - hang) * (1.0 - spine), hang * side * (1.0 - spine), hang * (1.0 - side) * (1.0 - spine), spine]))
	# A breechcloth is a flap before and a flap behind.
	var flap := float(spec.get("clout", 0.0))
	sheet.stitch(rows, seg, func(k: int) -> bool:
		var from_front := absf(wrapf(TAU * (float(k) + 0.5) / seg, -PI, PI))
		return from_front < open or (flap > 0.0 and from_front > flap and from_front < PI - flap))
	sheet.commit(out, fmt)


static func _add_robe(out: ArrayMesh, fmt: int) -> void:
	## A buffalo robe worn over the shoulders and hanging down the back, the hair
	## side in: drawn a little forward over each shoulder, clear of the arms.
	var sheet := Sheet.new()
	var seg := 30
	# Height, half width, how far behind at the middle, how far forward the edges
	# come, and how much higher it is at the neck than out on the shoulder.
	var rows := [[1.390, 0.138, 0.096, 0.0, 0.0], [1.430, 0.150, 0.082, 0.0, 0.014], [1.474, 0.164, 0.040, 0.0, 0.040], [1.500, 0.180, -0.032, 0.0, 0.045],
			[1.486, 0.200, -0.140, 0.008, 0.040], [1.420, 0.214, -0.200, 0.024, 0.030], [1.330, 0.220, -0.216, 0.048, 0.0], [1.200, 0.224, -0.216, 0.075, 0.0],
			[1.060, 0.228, -0.212, 0.085, 0.0], [0.900, 0.236, -0.226, 0.090, 0.0], [0.740, 0.244, -0.240, 0.092, 0.0], [0.600, 0.250, -0.250, 0.092, 0.0], [0.520, 0.246, -0.254, 0.092, 0.0]]
	for r in rows.size():
		var row: Array = rows[r]
		var t := float(r) / (rows.size() - 1)
		for k in seg + 1:
			var u := float(k) / seg * 2.0 - 1.0
			var x := u * float(row[1])
			# In front of the shoulders it is two edges, with his chest between.
			if r < 4:
				x = signf(u) * lerpf(0.086 if r < 3 else 0.060, float(row[1]), absf(u))
			var fold := (sin(u * 11.0 + 0.6) * 0.6 + sin(u * 19.0) * 0.4) * 0.011 * smoothstep(0.35, 1.0, t)
			var p := Vector3(x, float(row[0]) + float(row[4]) * (0.5 - absf(u)) + (0.018 * u * u if r > 9 else 0.0), float(row[2]) + float(row[3]) * u * u * absf(u) - fold)
			var low := smoothstep(1.35, 0.95, p.y)
			sheet.add(p, Vector2(float(k) / seg * 2.0, t * 3.0), 6.0, PackedInt32Array([SPINE_TOP, SPINE_LOW, HIPS, 0]),
					PackedFloat32Array([1.0 - low, low * 0.5, low * 0.5, 0.0]))
	# Front rows are open over the breast and the throat.
	for r in rows.size() - 1:
		for k in seg:
			if r < 3 and k == seg / 2 or r < 3 and k == seg / 2 - 1:
				continue
			var a := r * (seg + 1) + k
			sheet.idx.append_array(PackedInt32Array([a, a + seg + 1, a + 1, a + 1, a + seg + 1, a + seg + 2]))
	for i in range(0, sheet.idx.size(), 3):
		var f := (sheet.verts[sheet.idx[i + 2]] - sheet.verts[sheet.idx[i]]).cross(sheet.verts[sheet.idx[i + 1]] - sheet.verts[sheet.idx[i]])
		for j in 3:
			sheet.norms[sheet.idx[i + j]] += f
	for i in sheet.norms.size():
		sheet.norms[i] = sheet.norms[i].normalized() if sheet.norms[i].length() > 1e-12 else Vector3.UP
	sheet.commit(out, fmt)


static func _add_belt(out: ArrayMesh, fmt: int, body: Array[Vector3], close := 1.0) -> void:
	## Leather round the waist, over the seam of the skirt.
	var seg := 40
	var reach := _reach(body, WAIST + 0.03, WAIST - 0.03, 1, seg)
	var sheet := Sheet.new()
	var rings := [[0.024, 0.004], [0.022, 0.014], [-0.022, 0.018], [-0.026, 0.006]]
	for r in rings.size():
		for k in seg + 1:
			var ang := TAU * float(k % seg) / seg
			var least := Vector2(sin(ang) * 0.166, cos(ang) * 0.126).length() * close
			var far := maxf(least, maxf(float(reach[0][k % seg]), float(reach[1][k % seg]))) + float(rings[r][1]) * (1.0 if close == 1.0 else 0.6)
			sheet.add(Vector3(sin(ang) * far, WAIST + float(rings[r][0]), cos(ang) * far - 0.02), Vector2(float(k) / seg, float(r) / 3.0), 3.0,
					PackedInt32Array([HIPS, SPINE_LOW, 0, 0]), PackedFloat32Array([0.5, 0.5, 0.0, 0.0]))
	sheet.stitch(rings.size() - 1, seg)
	sheet.commit(out, fmt)


static func _add_neck(out: ArrayMesh, collar: float, bare: bool, fmt: int) -> void:
	## The linen stock wound round the throat, and the collar standing behind it
	## (open at the front). ``collar`` is its height; 0 for none.
	var seg := 28
	var stock := Sheet.new()
	# y, radius to the side, to the front, to the back
	var rings := [[1.566, 0.052, 0.036, 0.066], [1.560, 0.059, 0.046, 0.073], [1.545, 0.062, 0.051, 0.077], [1.520, 0.064, 0.055, 0.082], [1.490, 0.078, 0.068, 0.099], [1.462, 0.096, 0.076, 0.114]]
	if bare:
		# His own neck, setting into the shoulders.
		rings = [[1.575, 0.046, 0.034, 0.050], [1.550, 0.049, 0.037, 0.055], [1.525, 0.054, 0.043, 0.064], [1.500, 0.064, 0.053, 0.080], [1.482, 0.082, 0.064, 0.098], [1.452, 0.104, 0.070, 0.112]]
	for r in rings.size():
		for k in seg + 1:
			var ang := TAU * float(k % seg) / seg
			var wrap := 0.0 if bare else 0.0014 * sin(float(r) * 2.4 + ang * 2.0)
			var z := cos(ang) * (float(rings[r][2]) if cos(ang) > 0.0 else float(rings[r][3])) - 0.002
			var low := float(r) / (rings.size() - 1)
			stock.add(Vector3(sin(ang) * (float(rings[r][1]) + wrap), float(rings[r][0]), z), Vector2(float(k) / seg, low), 5.0,
					PackedInt32Array([NECK, SPINE_TOP, HEAD, 0]), PackedFloat32Array([0.5 * (1.0 - low), low, 0.5 * (1.0 - low), 0.0]))
	stock.stitch(rings.size() - 1, seg)
	stock.commit(out, fmt)
	if collar <= 0.0:
		return
	var sheet := Sheet.new()
	var tall := 1.500 + collar
	var turn := [[tall - 0.018, 0.096, 0.114], [tall + 0.002, 0.087, 0.105], [tall - 0.002, 0.081, 0.098], [1.500, 0.088, 0.106], [1.462, 0.107, 0.124]]
	for r in turn.size():
		for k in seg + 1:
			var ang := TAU * float(k % seg) / seg
			var front := smoothstep(0.35, 1.0, cos(ang))
			var z := cos(ang) * (float(turn[r][2]) if cos(ang) < 0.0 else float(turn[r][1]) * 0.86) - 0.004
			sheet.add(Vector3(sin(ang) * float(turn[r][1]), float(turn[r][0]) - front * 0.030, z), Vector2(float(k) / seg, float(r) / 4.0), 4.0,
					PackedInt32Array([SPINE_TOP, NECK, 0, 0]), PackedFloat32Array([0.75, 0.25, 0.0, 0.0]))
	sheet.stitch(turn.size() - 1, seg, func(k: int) -> bool: return absf(wrapf(TAU * (float(k) + 0.5) / seg, -PI, PI)) < 0.50)
	sheet.commit(out, fmt)


static func _reach(body: Array[Vector3], top: float, hem: float, rows: int, seg: int) -> Array:
	## How far out the body comes, row by row down the skirt and bearing by
	## bearing round it, from the skirt's centre line; each row at least as far
	## as the one above, since a skirt hangs from the widest part, not into it.
	var spread := maxi(1, int(round(seg / 28.0)))
	var reach: Array = []
	for r in rows + 1:
		var row: Array[float] = []
		row.resize(seg)
		row.fill(0.0)
		reach.append(row)
	for p in body:
		if p.y > top + 0.02 or p.y < hem - 0.04 or absf(p.x) > 0.35:
			continue
		var flat := Vector2(p.x, p.z + 0.02)
		var k := posmod(int(round(atan2(flat.x, flat.y) / TAU * seg)), seg)
		var rf := clampf((top - p.y) / (top - hem) * rows, 0.0, float(rows))
		for r in [int(floor(rf)), int(ceil(rf))]:
			for dk in range(-spread, spread + 1):
				var kk := posmod(k + dk, seg)
				reach[r][kk] = maxf(reach[r][kk], flat.length())
	for r in range(1, rows + 1):
		for k in seg:
			reach[r][k] = maxf(reach[r][k], reach[r - 1][k])
	# Even it out round the body: the samples are uneven, and cloth is not.
	for it in 4:
		for r in rows + 1:
			var row: Array[float] = reach[r]
			var was := row.duplicate()
			for k in seg:
				var by: float = (was[posmod(k - 1, seg)] + 2.0 * was[k] + was[(k + 1) % seg]) * 0.25
				row[k] = maxf(by, was[k] - 0.004)
	return reach


static func _ease_shoulders(surfaces: Array, ids: Array, nbrs: Array, pos: Array[Vector3]) -> void:
	## The mannequin's shoulder passes from the body's bones to the arm's within
	## a finger's breadth, and with the arm hanging it stood up in a puff with a
	## notch beside it. The weights are spread over the whole shoulder instead.
	var near := PackedInt32Array()
	for i in pos.size():
		if absf(pos[i].x) > 0.05 and absf(pos[i].x) < 0.40 and pos[i].y > 1.18:
			near.append(i)
	var share := {}   # welded point -> {bone: weight}
	for si in surfaces.size():
		var B: PackedInt32Array = surfaces[si][Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = surfaces[si][Mesh.ARRAY_WEIGHTS]
		for v in ids[si].size():
			if share.has(ids[si][v]):
				continue
			var d := {}
			for j in 4:
				if W[v * 4 + j] > 0.0:
					d[B[v * 4 + j]] = float(d.get(B[v * 4 + j], 0.0)) + W[v * 4 + j]
			share[ids[si][v]] = d
	for it in 18:
		var next := {}
		for i in near:
			var sum := {}
			var n := float(nbrs[i].size())
			if n == 0.0:
				continue
			for b in share[i]:
				sum[b] = share[i][b] * 0.4
			for j in nbrs[i]:
				for b in share[j]:
					sum[b] = float(sum.get(b, 0.0)) + share[j][b] * 0.6 / n
			next[i] = sum
		for i in next:
			share[i] = next[i]
	var changed := {}
	for i in near:
		changed[i] = true
	for si in surfaces.size():
		var B: PackedInt32Array = surfaces[si][Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = surfaces[si][Mesh.ARRAY_WEIGHTS]
		for v in ids[si].size():
			var i: int = ids[si][v]
			if not changed.has(i):
				continue
			var d: Dictionary = share[i]
			var by := d.keys()
			by.sort_custom(func(a, b): return d[a] > d[b])
			var tot := 0.0
			for j in mini(4, by.size()):
				tot += d[by[j]]
			for j in 4:
				B[v * 4 + j] = by[j] if j < by.size() else 0
				W[v * 4 + j] = d[by[j]] / tot if j < by.size() else 0.0
		surfaces[si][Mesh.ARRAY_BONES] = B
		surfaces[si][Mesh.ARRAY_WEIGHTS] = W


## The shoulder and collarbone joints on his left, in the rest pose, and how far
## the arm comes down from it when he stands.
const SHOULDER := Vector3(0.1919, 1.4408, -0.0654)
const COLLARBONE := Vector3(0.0188, 1.4579, 0.0714)
const ARM_DOWN := 1.36


## Where a sleeve is set in: the armhole's middle and half height and depth, in
## the rest pose; where the sleeve is wholly on the arm; and where it ends,
## under the cloth of the mannequin's own arm.
const ARMHOLE := Vector3(0.112, 1.392, -0.042)
const ARMHOLE_SIZE := Vector2(0.086, 0.090)
const SLEEVE_ON := 0.300
const SLEEVE_END := 0.365


static func _arm_shells(tris: Array, count: int, pos: Array[Vector3]) -> PackedByteArray:
	## Which points are the mannequin's arms. He is made in pieces, each arm a
	## closed shell with its round end pushed into his side; nothing joins them.
	var root := PackedInt32Array()
	root.resize(count)
	for i in count:
		root[i] = i
	var find := func(x: int) -> int:
		while root[x] != x:
			root[x] = root[root[x]]
			x = root[x]
		return x
	for t in tris:
		for j in 2:
			var a: int = find.call(t[j])
			var b: int = find.call(t[j + 1])
			if a != b:
				root[a] = b
	var near := {}
	var far := {}
	for i in count:
		var r: int = find.call(i)
		near[r] = minf(near.get(r, 9.0), absf(pos[i].x))
		far[r] = maxf(far.get(r, 0.0), absf(pos[i].x))
	var arm := PackedByteArray()
	arm.resize(count)
	for i in count:
		var r: int = find.call(i)
		arm[i] = 1 if near[r] > 0.08 and near[r] < 0.2 and far[r] > 0.6 else 0
	return arm


static func _set_in_sleeves(a: Array, pos: Array[Vector3], shell: PackedByteArray) -> void:
	## A sleeve head for each arm, from an armhole in the body over the shoulder
	## and on to the arm. It is shaped with the arms hanging, as they nearly
	## always are, and carried back from there to the rest pose.
	var tot := 0.0
	var n := 0
	for i in pos.size():
		if shell[i] == 1 and absf(pos[i].x) > 0.28 and absf(pos[i].x) < 0.38:
			tot += Vector2(pos[i].y, pos[i].z).distance_to(ARM_AXIS)
			n += 1
	var radius := tot / maxi(n, 1)
	const ROUND := 28
	const ROWS := 16
	const TAIL := 3
	for side in [1.0, -1.0]:
		var bone := Vector3(COLLARBONE.x * side, COLLARBONE.y, COLLARBONE.z)
		var joint := Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
		var clav := Transform3D(Basis(Vector3.BACK, -0.17 * side), Vector3.ZERO)
		clav.origin = bone - clav.basis * bone
		var arm := Transform3D(Basis(Vector3.BACK, -ARM_DOWN * side), Vector3.ZERO)
		arm.origin = clav * joint - arm.basis * joint
		var down := arm.basis * Vector3(side, 0, 0)
		var worn: Array = []
		var rest: Array = []
		var back: Array = []
		var on: Array = []
		for r in ROWS + TAIL + 1:
			var t := minf(float(r) / ROWS, 1.0)
			var e := smoothstep(0.0, 1.0, t)
			var m := _blend(clav, arm, (1.0 - e) * 0.5, e)
			var row_w: Array[Vector3] = []
			var row_r: Array[Vector3] = []
			for k in ROUND + 1:
				var ang := TAU * float(k % ROUND) / ROUND      # 0 on top, a quarter in front
				var p := Vector3.ZERO
				if r <= ROWS:
					var hole := _blend(clav, arm, 0.5, 0.0) * Vector3(ARMHOLE.x * side, ARMHOLE.y + ARMHOLE_SIZE.x * cos(ang), ARMHOLE.z + ARMHOLE_SIZE.y * sin(ang))
					var ring := arm * Vector3(SLEEVE_ON * side, ARM_AXIS.x + (radius + 0.0015) * cos(ang), ARM_AXIS.y + (radius + 0.0015) * sin(ang))
					var far := hole.distance_to(ring)
					p = _curve(hole, Vector3(side, -0.10, 0.0) * far * 1.25, ring, down * far * 1.15, t)
				else:
					var u := float(r - ROWS) / TAIL
					var thin := radius + lerpf(0.0015, -0.005, u)
					p = arm * Vector3(lerpf(SLEEVE_ON, SLEEVE_END, u) * side, ARM_AXIS.x + thin * cos(ang), ARM_AXIS.y + thin * sin(ang))
				row_w.append(p)
				row_r.append(m.affine_inverse() * p)
			worn.append(row_w)
			rest.append(row_r)
			back.append(m.basis.inverse())
			on.append(e)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var B: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var C: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var base := V.size()
		var last := ROWS + TAIL
		for r in last + 1:
			for k in ROUND + 1:
				var along: Vector3 = worn[mini(r + 1, last)][k] - worn[maxi(r - 1, 0)][k]
				var about: Vector3 = worn[r][(k + 1) % ROUND] - worn[r][posmod(k - 1, ROUND)]
				var out: Vector3 = about.cross(along).normalized() * float(side)
				var p: Vector3 = rest[r][k]
				V.append(p)
				N.append(((back[r] as Basis) * out).normalized())
				U.append(Vector2(float(k) / ROUND * 0.4, float(r) / last * 0.3))
				var e: float = on[r]
				B.append_array(PackedInt32Array([8 if side > 0.0 else 27, 7 if side > 0.0 else 26, SPINE_TOP, 0]))
				W.append_array(PackedFloat32Array([e, (1.0 - e) * 0.5, (1.0 - e) * 0.5, 0.0]))
				C.append_array(PackedFloat32Array([p.x, p.y, p.z, 0.0]))
		for r in last:
			for k in ROUND:
				var q := base + r * (ROUND + 1) + k
				var b := q + ROUND + 1
				if side < 0.0:
					I.append_array(PackedInt32Array([q, q + 1, b, q + 1, b + 1, b]))
				else:
					I.append_array(PackedInt32Array([q, b, q + 1, q + 1, b, b + 1]))
		a[Mesh.ARRAY_VERTEX] = V
		a[Mesh.ARRAY_NORMAL] = N
		a[Mesh.ARRAY_TEX_UV] = U
		a[Mesh.ARRAY_BONES] = B
		a[Mesh.ARRAY_WEIGHTS] = W
		a[Mesh.ARRAY_CUSTOM0] = C
		a[Mesh.ARRAY_INDEX] = I


static func _blend(clav: Transform3D, arm: Transform3D, by_clav: float, by_arm: float) -> Transform3D:
	## What the skinning makes of a point shared so between body, collarbone and arm.
	var still := 1.0 - by_clav - by_arm
	return Transform3D(Basis(clav.basis.x * by_clav + arm.basis.x * by_arm + Vector3.RIGHT * still,
			clav.basis.y * by_clav + arm.basis.y * by_arm + Vector3.UP * still,
			clav.basis.z * by_clav + arm.basis.z * by_arm + Vector3.BACK * still), clav.origin * by_clav + arm.origin * by_arm)


static func _curve(a: Vector3, da: Vector3, b: Vector3, db: Vector3, t: float) -> Vector3:
	var u := t * t
	var v := u * t
	return a * (2.0 * v - 3.0 * u + 1.0) + da * (v - 2.0 * u + t) + b * (3.0 * u - 2.0 * v) + db * (v - u)


## The arms in the rest pose lie along x at this height and depth.
const ARM_AXIS := Vector2(1.44, -0.07)


static func _tailor_sleeves(pos: Array[Vector3], arm: Array[float]) -> void:
	## A sleeve is a tube that tapers from shoulder to cuff; smoothing alone
	## leaves the biceps and the forearm's bulge standing out of it. Each arm
	## point is set at the average distance from the arm's axis found at that
	## point along it, that average itself smoothed along the arm.
	const BIN := 0.02
	var sums := {}
	var counts := {}
	for i in pos.size():
		if arm[i] < 0.6:
			continue
		var b := int(floor(absf(pos[i].x) / BIN))
		var r := Vector2(pos[i].y, pos[i].z).distance_to(ARM_AXIS)
		sums[b] = float(sums.get(b, 0.0)) + r
		counts[b] = int(counts.get(b, 0)) + 1
	var radius := {}
	for b in sums:
		var tot := 0.0
		var wsum := 0.0
		for d in range(-3, 4):
			if sums.has(b + d):
				var w := 1.0 / (1.0 + absf(d))
				tot += float(sums[b + d]) / float(counts[b + d]) * w
				wsum += w
		radius[b] = minf(tot / wsum, 0.066)   # no puff at the shoulder
	for i in pos.size():
		if arm[i] <= 0.0:
			continue
		var b := int(floor(absf(pos[i].x) / BIN))
		if not radius.has(b):
			continue
		var off := Vector2(pos[i].y, pos[i].z) - ARM_AXIS
		if off.length() < 1e-5:
			continue
		var want := off.normalized() * float(radius[b])
		var t := smoothstep(0.3, 0.9, arm[i])
		var q := ARM_AXIS + off.lerp(want, t)
		pos[i] = Vector3(pos[i].x, q.x, q.y)


static func _flatten_chest(pos: Array[Vector3], trunk: Array[float]) -> void:
	## A coat lies flat across the chest from the breastbone out: nothing in
	## front may stand proud of the line down the middle, which takes the
	## sculpted pectorals and the stomach muscles out of the cloth.
	const BIN := 0.02
	var keel := {}
	for i in pos.size():
		if trunk[i] < 0.3 or absf(pos[i].x) > 0.03 or pos[i].z <= 0.0:
			continue
		var b := int(floor(pos[i].y / BIN))
		keel[b] = maxf(float(keel.get(b, -1.0)), pos[i].z)
	for i in pos.size():
		if trunk[i] <= 0.0 or pos[i].z <= 0.0:
			continue
		var b := int(floor(pos[i].y / BIN))
		if not keel.has(b):
			continue
		# Round over toward the sides, as a body is, rather than a flat board.
		var cap := float(keel[b]) + 0.006 - pos[i].x * pos[i].x * 0.9
		if pos[i].z > cap:
			pos[i].z = lerpf(pos[i].z, cap, trunk[i])


const SPINE_LOW := 2
const SPINE_TOP := 4
const NECK := 5
const HEAD := 6


static func _add_cape(out: ArrayMesh, body: Array, fmt: int) -> void:
	## The hunting shirt's cape: the shoulders of the frock itself again, a layer
	## further out, with the same bones, so it lies over them and moves as they
	## do. outfit.gdshader cuts its fringed edge.
	var V: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = body[Mesh.ARRAY_NORMAL]
	var rest: PackedFloat32Array = body[Mesh.ARRAY_CUSTOM0]
	var I: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	var verts := V.duplicate()
	var code := rest.duplicate()
	for i in V.size():
		var down := cape_reach(V[i])
		# Lifting off the shirt toward its edge, as a loose layer does.
		# On the arm it stays close, or a man running has little wings.
		var loose := lerpf(0.024, 0.009, smoothstep(0.17, 0.25, absf(V[i].x)))
		verts[i] = V[i] + N[i] * lerpf(0.007, loose, smoothstep(0.08, 0.32, down))
		code[i * 4] = V[i].x
		code[i * 4 + 1] = V[i].y
		code[i * 4 + 2] = V[i].z
		code[i * 4 + 3] = 2.0
	var idx := PackedInt32Array()
	for t in range(0, I.size(), 3):
		if minf(cape_reach(V[I[t]]), minf(cape_reach(V[I[t + 1]]), cape_reach(V[I[t + 2]]))) < CAPE + 0.01:
			idx.append_array(PackedInt32Array([I[t], I[t + 1], I[t + 2]]))
	var a := body.duplicate()
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_CUSTOM0] = code
	a[Mesh.ARRAY_INDEX] = idx
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fmt)


## How far the cape comes, measured as cape_reach (outfit.gdshader has both).
const CAPE := 0.335


static func cape_reach(p: Vector3) -> float:
	## Distance from the collar down over the shoulder or the chest, in the rest pose.
	return Vector2(p.x, (1.50 - p.y) * 1.25).length() if p.y > 1.0 else 9.0


static func _inside_too(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array,
		bones: PackedInt32Array, weights: PackedFloat32Array, rest: PackedFloat32Array, idx: PackedInt32Array) -> void:
	## A second, inward-facing copy of a sheet of cloth, so its inside is drawn.
	## The copy's rest w is a quarter up (outfit.gdshader shades it as the
	## inside: the material culls back faces, so FRONT_FACING cannot tell).
	var faces := idx.size()
	var base := verts.size()
	for i in base:
		verts.append(verts[i])
		norms.append(-norms[i])
		uvs.append(uvs[i])
		rest.append_array(PackedFloat32Array([rest[i * 4], rest[i * 4 + 1], rest[i * 4 + 2], rest[i * 4 + 3] + 0.25]))
	bones.append_array(bones.duplicate())
	weights.append_array(weights.duplicate())
	for i in range(0, faces, 3):
		idx.append_array(PackedInt32Array([idx[i] + base, idx[i + 2] + base, idx[i + 1] + base]))
