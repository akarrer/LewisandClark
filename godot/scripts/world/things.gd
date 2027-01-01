class_name Things
## What an Errand's words point at, where the Region has nothing of the kind:
## "things" in its "errand" (docs/design/scenarios.md). Each lies a few yards
## beyond the ring and to the right, clear of whoever is speaking.

const KINDS := ["cow", "elk", "grave_canoes", "hot_bank", "rill", "scaffold", "sand_map", "cache", "boxes"]
const EARTH := Color(0.33, 0.24, 0.16)
const WOOD := Color(0.36, 0.28, 0.20)


static func lay(terrain: Terrain, at: Vector3, out: Vector3, kind: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Thing_" + kind
	var a := atan2(out.x, out.z) - 0.62
	var off: float = {"rill": 1.5, "sand_map": 1.9, "grave_canoes": 13.0, "hot_bank": 6.0, "scaffold": 7.0}.get(kind, 5.5)
	var mid := terrain.on_ground(at.x + sin(a) * off, at.z + cos(a) * off)
	match kind:
		"cow":
			_fallen(n, terrain, mid, Wildlife.bison(false), a + 1.3)
		"elk":
			for i in 3:
				var p := terrain.on_ground(mid.x + [0.0, 3.4, 1.0][i], mid.z + [0.0, 1.8, 4.2][i])
				_fallen(n, terrain, p, Wildlife.quadruped(Color(0.44, 0.32, 0.21), i != 1, true), a + 1.0 + i * 1.7)
		"grave_canoes":
			# Lifted on posts, each with another turned over it, and the paddle left.
			for i in 3:
				var p := terrain.on_ground(mid.x + cos(a) * (i - 1) * 4.2, mid.z - sin(a) * (i - 1) * 4.2)
				var high := 1.7 + 0.3 * (i % 2)
				var c := Shore.canoe(i)
				c.position = p + Vector3(0, high, 0)
				c.rotation.y = a + PI * 0.5 + 0.25 * (i - 1)
				c.scale = Vector3.ONE * 0.66
				n.add_child(c)
				for end in [-1.7, 1.7]:
					for side in [-0.45, 0.45]:
						var q: Vector3 = c.transform.basis.orthonormalized() * Vector3(end, 0, side)
						var g := terrain.on_ground(p.x + q.x, p.z + q.z)
						var tall := p.y + high + 0.25 - g.y
						n.add_child(Props.cylinder(0.06, tall, WOOD, Vector3(g.x, g.y + tall * 0.5, g.z), 0.05))
		"hot_bank":
			for i in 9:
				var p := terrain.on_ground(mid.x + sin(i * 2.4) * (0.6 + i * 0.28), mid.z + cos(i * 2.4) * (0.6 + i * 0.28))
				n.add_child(Props.sphere(0.95 - 0.04 * i, [Color(0.10, 0.09, 0.09), Color(0.30, 0.14, 0.09), Color(0.20, 0.18, 0.17)][i % 3], p - Vector3(0, 0.06, 0), Vector3(1.0, 0.34, 0.9)))
			for i in 2:
				var s := Props.hearth_smoke(0.9)
				s.position = terrain.on_ground(mid.x + i * 1.9 - 0.8, mid.z + 0.7 * i) + Vector3(0, 0.25, 0)
				n.add_child(s)
		"rill":
			_strip(n, terrain, mid, a + PI * 0.5)
		"scaffold":
			for end in [-1.5, 1.5]:
				for side in [-0.7, 0.7]:
					var g := terrain.on_ground(mid.x + end, mid.z + side)
					n.add_child(Props.cylinder(0.055, 2.9, WOOD, g + Vector3(0, 1.35, 0), 0.045))
			for i in 7:
				n.add_child(Props.box(Vector3(0.05, 0.05, 1.7), WOOD, mid + Vector3(-1.5 + i * 0.5, 2.62, 0)))
			for side in [-0.7, 0.7]:
				n.add_child(Props.box(Vector3(3.4, 0.07, 0.07), WOOD, mid + Vector3(0, 2.55, side)))
			for i in 11:
				var strip := Props.box(Vector3(0.22, 0.55 + 0.12 * (i % 3), 0.03), Color(0.33, 0.13, 0.09).darkened(0.12 * (i % 3)), mid + Vector3(-1.4 + i * 0.28, 2.26, -0.66 if i % 2 else 0.66))
				n.add_child(strip)
		"sand_map":
			# Heaps for the mountains, and the rivers drawn between them with a finger.
			for i in 14:
				var p := terrain.on_ground(mid.x + sin(i * 2.4) * 0.085 * i, mid.z + cos(i * 2.4) * 0.085 * i)
				n.add_child(Props.sphere(0.30, Color(0.50, 0.41, 0.28), p - Vector3(0, 0.02, 0), Vector3(1.0, 0.10, 1.0)))
			for i in 9:
				var p := terrain.on_ground(mid.x - 0.85 + i * 0.2, mid.z - 0.35 + 0.18 * sin(i * 1.3))
				n.add_child(Props.sphere(0.13 + 0.03 * (i % 2), Color(0.56, 0.46, 0.32), p + Vector3(0, 0.02, 0), Vector3(1.0, 0.9, 1.0)))
			for i in 16:
				var p := terrain.on_ground(mid.x - 0.9 + i * 0.12, mid.z + 0.25 + 0.14 * sin(i * 0.7))
				n.add_child(Props.box(Vector3(0.14, 0.012, 0.035), Color(0.30, 0.23, 0.15), p + Vector3(0, 0.045, 0)))
		"cache":
			# The round hole with its ring of sods, the earth on a robe, and the bundles.
			n.add_child(Props.cylinder(0.72, 0.10, EARTH.darkened(0.15), mid + Vector3(0, 0.03, 0)))
			n.add_child(Props.cylinder(0.46, 0.11, Color(0.03, 0.025, 0.02), mid + Vector3(0, 0.035, 0)))
			var heap := terrain.on_ground(mid.x + 1.7, mid.z + 0.5)
			n.add_child(Props.sphere(0.85, EARTH, heap - Vector3(0, 0.1, 0), Vector3(1.1, 0.6, 0.9)))
			for i in 4:
				var p := terrain.on_ground(mid.x - 1.3 - 0.5 * (i % 2), mid.z + 0.55 * i - 0.6)
				var b := Props.box(Vector3(0.62, 0.34, 0.42), [Color(0.45, 0.33, 0.21), Color(0.36, 0.25, 0.16)][i % 2], p + Vector3(0, 0.17, 0))
				b.rotation.y = i * 0.5
				n.add_child(b)
		"boxes":
			for i in 7:
				var p := terrain.on_ground(mid.x + (i % 4) * 0.85 - 1.2, mid.z + (0.8 if i >= 4 else 0.0))
				var b := Props.box(Vector3(0.72, 0.46, 0.5), Color(0.50, 0.38, 0.24).darkened(0.07 * (i % 3)), p + Vector3(0, 0.23, 0))
				b.rotation.y = 0.12 * sin(i * 2.2)
				n.add_child(b)
			for i in 3:   # the cages: magpies, a grouse, and the barking squirrel
				var p := terrain.on_ground(mid.x + i * 0.7 - 0.6, mid.z - 0.85)
				for x in 5:
					for z in [-0.18, 0.18]:
						n.add_child(Props.box(Vector3(0.02, 0.40, 0.02), WOOD.lightened(0.15), p + Vector3(x * 0.1 - 0.2, 0.22, z)))
				for y in [0.02, 0.42]:
					n.add_child(Props.box(Vector3(0.46, 0.03, 0.40), WOOD, p + Vector3(0, y, 0)))
				n.add_child(Props.sphere(0.09, [Color(0.08, 0.08, 0.10), Color(0.55, 0.42, 0.27)][i % 2], p + Vector3(0, 0.12, 0), Vector3(1.0, 0.9, 1.4)))
	# The grass is off it, where grass would hide it.
	var bare := PackedVector3Array()
	if kind == "rill":
		for i in range(-3, 4):
			bare.append(Vector3(mid.x + sin(a + PI * 0.5) * i * 1.5, mid.z + cos(a + PI * 0.5) * i * 1.5, 1.35))
	elif kind in ["hot_bank", "sand_map", "cache", "boxes"]:
		bare.append(Vector3(mid.x, mid.z, {"hot_bank": 3.6, "sand_map": 1.9}.get(kind, 2.4)))
	n.set_meta("bare", bare)
	return n


static func _fallen(n: Node3D, terrain: Terrain, p: Vector3, beast: Node3D, turn: float) -> void:
	## On its side, the legs out from it.
	beast.transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 1.45) * Basis.from_scale(beast.scale), terrain.on_ground(p.x, p.z) + Vector3(0, 0.36, 0))
	# What was its middle line is now a yard to one side: bring it back to the place.
	beast.position -= beast.basis * Vector3(0, 0.9, 0) * Vector3(1, 0, 1)
	n.add_child(beast)


static func _strip(n: Node3D, terrain: Terrain, mid: Vector3, turn: float) -> void:
	## Water a man can stand across, winding, in a bed of wet earth.
	for layer in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wide: float = [0.52, 0.27][layer]
		var pts: Array = []
		for i in 61:
			var along := (i - 30) * 0.5
			var side := 0.55 * sin(along * 0.55) + 0.25 * sin(along * 1.3 + 1.0)
			var row: Array[Vector3] = []
			for e in [-1.0, 1.0]:
				var s: float = side + e * wide * (1.0 + 0.2 * sin(along * 2.1 + e))
				var q := terrain.on_ground(mid.x + sin(turn) * along + cos(turn) * s, mid.z + cos(turn) * along - sin(turn) * s)
				row.append(q + Vector3(0, 0.035 + 0.02 * layer, 0))
			pts.append(row)
		for i in 60:
			for v: Vector3 in [pts[i][0], pts[i][1], pts[i + 1][1], pts[i][0], pts[i + 1][1], pts[i + 1][0]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := Props.mat([EARTH.darkened(0.25), Color(0.22, 0.36, 0.42)][layer], [0.9, 0.08][layer]).duplicate() as StandardMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		n.add_child(mi)
