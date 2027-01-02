class_name Foliage
extends Node3D
## Scatters the Quaternius nature models over the terrain with MultiMeshes,
## chunked so each chunk can be culled by distance (grass near, trees far).

const NATURE := "res://assets/third_party/nature/"
const CHUNK := 64.0
## Thin scatters -- flowers, rocks, bushes, driftwood, the ravine understory --
## batch over a much coarser grid than the grass. At 64 m a scatter of a thousand
## things over the map lands one or two instances in each of a thousand
## MultiMeshes, which is a thousand draw calls to draw almost nothing.
const COARSE_CHUNK := 256.0
const FLOWER_RANGE := 130.0

var terrain: Terrain
var rng := RandomNumberGenerator.new()

# kind -> {chunk_key -> Array[Transform3D]} per mesh variant
var _buckets := {}
var _meshes := {}
var timber: Array[Vector3] = []   # where the tall trees stand
var _groves := FastNoiseLite.new()

## Wind and look per kind: sway (m at the top), flutter, translucency, tint, colour variation.
const PROFILES := {
	# The kit's twisted tree stands on a trunk nearly as thick as it is tall,
	# flared like an elephant's foot; a bottomland cottonwood carries a long,
	# clean bole. ``bole`` draws the bark in toward the axis at the ground.
	"cottonwood": {"sway": 0.35, "flutter": 1.0, "translucency": 0.45, "tint": Color(1.0, 1.0, 0.95), "variation": 0.14, "bole": 0.6, "turns": 1.0},
	# Bur oak: dark, grey, corky bark (the kit's runs orange, and up on the open
	# hills read as lollipop sticks).
	# Bur oak leaves are a darker, glossier green than the cottonwoods'.
	"grove": {"sway": 0.18, "flutter": 0.6, "translucency": 0.28, "tint": Color(1.0, 1.0, 0.95), "variation": 0.12,
		"bark_tint": Color(0.95, 0.92, 0.88), "bark_grey": 0.8, "turns": 1.0},
	# Ponderosa and its neighbours: long, dull green needles and orange bark.
	"pine": {"sway": 0.12, "flutter": 0.25, "translucency": 0.15, "tint": Color(0.80, 0.90, 0.78), "variation": 0.14,
		"bark_tint": Color(1.05, 0.98, 0.90), "bark_grey": 0.5},
	"bush": {"sway": 0.08, "flutter": 0.6, "translucency": 0.35, "tint": Color(1.0, 1.0, 0.95), "variation": 0.16},
	# Cottonwood leaves tremble on their flat stalks at the least air.
	"sapling": {"sway": 0.22, "flutter": 1.6, "translucency": 0.45, "tint": Color(1.0, 1.0, 0.95), "variation": 0.12, "turns": 1.0},
	# The kit's grass models are spring green. On the uplands in August the prairie
	# has cured to straw; only the swales and the river bottom hold their colour.
	# ``repaint`` draws a clump in the prairie field's own green-to-straw, by how
	# far it has cured (per instance), so a clump stands out of the field by its
	# shape and not as a lime-green stranger.
	"grass": {"sway": 0.14, "flutter": 0.3, "translucency": 0.4, "tint": Color(1, 1, 1),
		"repaint": true, "variation": 0.2},
	"flowers": {"sway": 0.10, "flutter": 0.3, "translucency": 0.3, "tint": Color(1, 1, 1), "variation": 0.1},
	"willow": {"sway": 0.18, "flutter": 1.3, "translucency": 0.45, "tint": Color(1.0, 0.98, 0.84), "variation": 0.12, "turns": 1.0},
	"driftwood": {"sway": 0.0, "flutter": 0.0, "translucency": 0.0, "tint": Color(1, 1, 1), "variation": 0.08, "bark_tint": Color(1.95, 2.15, 1.75)},  # sun-bleached silver; the bark texture runs purple
	"rock": {},
	# The wooded ravines that cut the loess bluffs: shaded, damper, and green well
	# into August when the open prairie above them has gone to straw.
	"understory": {"sway": 0.10, "flutter": 0.5, "translucency": 0.5, "tint": Color(0.80, 0.98, 0.70), "variation": 0.16},
	"fungus": {"sway": 0.0, "flutter": 0.0, "translucency": 0.0, "tint": Color(1.05, 0.98, 0.9), "variation": 0.12},
	# Wildflower stands. Every flower in the kit shares one atlas, so the model
	# chosen decides the colour and these tints only nudge it: the yellow models
	# toward gold rather than orange, the purple ones a shade cooler.
	"sunflower": {"sway": 0.19, "flutter": 0.3, "translucency": 0.12, "tint": Color(0.86, 1.02, 1.30), "variation": 0.16},
	"coneflower": {"sway": 0.13, "flutter": 0.3, "translucency": 0.32, "tint": Color(1.00, 0.92, 1.10), "variation": 0.18},
	"goldenrod": {"sway": 0.17, "flutter": 0.4, "translucency": 0.25, "tint": Color(1.38, 1.26, 0.58), "variation": 0.15},
	"yarrow": {"sway": 0.09, "flutter": 0.25, "translucency": 0.3, "tint": Color(1.22, 1.20, 1.12), "variation": 0.10},
}

## Which stands grow, how thickly, and from which models is the Region's to say
## (the "foliage" block of its data file, ADR-0014). What stays here is how each
## kind of stand behaves -- cottonwoods crowd the water, groves keep to the draws
## -- and how each kind looks in the wind. A stand the Region leaves out is not
## grown. Stands are always grown in the order below, so a Region's file order
## does not change what is scattered.

## Every stand a Region may ask for, and the fields each one must give.
const STANDS := {
	"cottonwoods": ["tries", "variants", "beneath"],
	"groves": ["tries", "variants", "snags", "snag_share"],
	"driftwood": ["tries", "variants"],
	"sandbar": ["thickets", "margin", "tufts", "stones"],
	"far_country": ["tries"],
	"pines": ["tries", "variants", "open"],
	"beaver_sign": ["tries", "felled"],
	"understory": ["tries"],
	"bushes": ["tries", "variants"],
	"rocks": ["tries", "variants"],
	"grass_clumps": ["tries", "variants"],
	"flowers": ["tries", "variants"],
	"scrub": ["tries", "variants"],
}
const WILDFLOWER_FIELDS := ["kind", "variants", "seed", "freq", "threshold", "tries", "smin", "smax", "low"]

## Kinds too small to be worth a shadow. Bushes too: they stand mostly in the
## cottonwoods' shade, and a shadow pass over hundreds of leaf cards cost frames.
const UNSHADOWED := ["grass", "flowers", "fungus", "bush"]

var _stands := {}
var _wildflowers: Array = []
var _unshadowed: Array = UNSHADOWED.duplicate()


func build(t: Terrain) -> void:
	terrain = t
	var spec := t.region.foliage() if t.region != null else {}
	_stands = spec.get("stands", {})
	_wildflowers = spec.get("wildflowers", [])
	rng.seed = int(spec.get("seed", 42))
	_groves.seed = 77
	_groves.frequency = 1.0 / 90.0
	if _stands.has("cottonwoods"):
		_scatter_cottonwoods(_stands["cottonwoods"])
		_scatter_canopy(int(_stands["cottonwoods"].get("canopy", 0)))
	if _stands.has("groves"):
		_scatter_groves(_stands["groves"])
	if _stands.has("pines"):
		_scatter_pines(_stands["pines"])
	if _stands.has("driftwood"):
		_scatter_driftwood(_stands["driftwood"])
	if _stands.has("sandbar"):
		_scatter_sandbar(_stands["sandbar"])
	if _stands.has("far_country"):
		_scatter_far_country(_stands["far_country"])
	if _stands.has("beaver_sign"):
		_scatter_beaver_sign(_stands["beaver_sign"])
	if _stands.has("understory"):
		_scatter_draw_understory(_stands["understory"])
	if _stands.has("bushes"):
		var b: Dictionary = _stands["bushes"]
		_scatter("bush", b["variants"], int(b["tries"]), 0.8, 1.2, _bush_ok, 180.0, 0.25)
	if _stands.has("rocks"):
		var r: Dictionary = _stands["rocks"]
		_scatter("rock", r["variants"], int(r["tries"]), 0.4, 1.0, _rock_ok, 320.0, 0.55)
	# The GPU grass field carries the prairie; these taller clumps and flowers are accents.
	if _stands.has("grass_clumps"):
		_scatter_grass_clumps(_stands["grass_clumps"])
	if _stands.has("flowers"):
		var f: Dictionary = _stands["flowers"]
		_scatter("flowers", f["variants"], int(f["tries"]), 0.35, 0.6, _flower_ok, 70.0)
	_scatter_wildflowers()
	if _stands.has("scrub"):
		var s: Dictionary = _stands["scrub"]
		_scatter("understory" if str(s["variants"][0]).contains("fern") else "bush", s["variants"], int(s["tries"]), 0.7, 1.25, _open_ok, 150.0, 0.2)
	_flush()


func _mesh(name: String, kind: String) -> Mesh:
	var key := name + "|" + kind
	if not _meshes.has(key) and name.begins_with("proc_"):
		var parts := name.split("_")   # proc_<form>_<n>
		_meshes[key] = _with_wind(_shrub_mesh(parts[1], int(parts[2])), PROFILES.get(kind, {}))
	if not _meshes.has(key):
		var scene: PackedScene = load(NATURE + name + ".glb")
		var inst := scene.instantiate()
		var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
		_meshes[key] = _with_wind(_summer_leaves(mi.mesh, kind), PROFILES.get(kind, {}))
		inst.free()
	return _meshes[key]


func _with_wind(mesh: Mesh, profile: Dictionary) -> Mesh:
	## Swap each textured surface's material for the wind shader, keeping its texture.
	if profile.is_empty():
		# Rocks: of the same stone as the ground they lie on.
		var stone: Array = terrain.look().get("stone", [])
		if stone.is_empty():
			return mesh
		var tinted: Mesh = mesh.duplicate()
		for s in tinted.get_surface_count():
			var rm := tinted.surface_get_material(s).duplicate() as BaseMaterial3D
			rm.albedo_color = Color(float(stone[0]), float(stone[1]), float(stone[2]))
			tinted.surface_set_material(s, rm)
		return tinted
	var out: Mesh = mesh.duplicate()
	var height := maxf(mesh.get_aabb().end.y, 0.5)
	for s in out.get_surface_count():
		var m := out.surface_get_material(s) as BaseMaterial3D
		if m == null or m.albedo_texture == null:
			continue
		var bark := m.resource_name.to_lower().contains("bark")
		var sm := ShaderMaterial.new()
		sm.shader = preload("res://scripts/world/foliage.gdshader")
		sm.set_shader_parameter("albedo_tex", m.albedo_texture)
		sm.set_shader_parameter("tint", profile.get("bark_tint", Color(1.25, 1.18, 1.1)) if bark else (m.albedo_color * profile["tint"]))
		sm.set_shader_parameter("sway", profile["sway"])
		sm.set_shader_parameter("turns", 0.0 if bark else float(profile.get("turns", 0.0)))
		sm.set_shader_parameter("plant_height", height)
		# Low plants give way to the camera (the shader decides what is low,
		# from the height each instance stands); bark never does.
		sm.set_shader_parameter("give_way", 0.0 if bark else 1.0)
		sm.set_shader_parameter("flutter", 0.0 if bark else profile["flutter"])
		sm.set_shader_parameter("translucency", 0.0 if bark else profile["translucency"])
		sm.set_shader_parameter("variation", 0.04 if bark else profile["variation"])
		sm.set_shader_parameter("alpha_cut", 0.0 if bark else 0.5)
		sm.set_shader_parameter("bark", 1.0 if bark else 0.0)
		sm.set_shader_parameter("bark_grey", profile.get("bark_grey", 0.6))
		sm.set_shader_parameter("bole", profile.get("bole", 1.0) if bark else 1.0)
		sm.set_shader_parameter("repaint", 0.0 if bark or not profile.get("repaint", false) else 1.0)
		out.surface_set_material(s, sm)
	return out


func _summer_leaves(mesh: Mesh, kind: String) -> Mesh:
	## The cottonwoods and oaks wear leaves of their own (LeafArt): the kit's
	## twisted-tree leaves are autumn red, and its green card is ten big blobs
	## that made every crown a heap of pebbles.
	var crown: String = {"cottonwood": "cottonwood", "grove": "oak"}.get(kind, "")
	var out: Mesh = null
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m == null or not m.resource_name.begins_with("Leaves_"):
			continue
		if crown == "" and not m.resource_name.begins_with("Leaves_TwistedTree"):
			continue
		if out == null:
			out = mesh.duplicate()
		var green := m.duplicate() as BaseMaterial3D
		if crown != "":
			green.albedo_texture = LeafArt.crown(crown)
			green.albedo_color = Color(1, 1, 1)
		else:
			green.albedo_texture = load(NATURE + "tree_1_Leaves_NormalTree_C.png")
			green.albedo_color = Color(1.0, 1.0, 0.82)
		out.surface_set_material(s, green)
	return out if out != null else mesh


func _add(kind: String, variant: String, pos: Vector3, scale: float, tilt := Vector3.UP, visibility := 0.0, stretch := Vector3.ONE, chunk := CHUNK, cure := -1.0) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(stretch * scale)
	# Nothing stands in a way that is walked.
	if terrain.trail_distance(pos.x, pos.z) < (3.0 if kind in ["cottonwood", "grove"] else 1.5):
		return
	if tilt != Vector3.UP:
		basis = Basis(Quaternion(Vector3.UP, tilt.normalized())) * basis
	var key := "%s|%s|%d|%d" % [kind, variant, int(pos.x / chunk), int(pos.z / chunk)]
	if not _buckets.has(key):
		_buckets[key] = {"variant": variant, "kind": kind, "visibility": visibility, "xforms": [], "cures": []}
	_buckets[key]["xforms"].append(Transform3D(basis, pos))
	if cure >= 0.0:
		_buckets[key]["cures"].append(cure)


func _flush() -> void:
	var tally := {}
	for key in _buckets:
		var b: Dictionary = _buckets[key]
		tally[b["kind"]] = int(tally.get(b["kind"], 0)) + b["xforms"].size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var cures: Array = b["cures"]
		mm.use_colors = cures.size() == b["xforms"].size()
		mm.mesh = _mesh(b["variant"], b["kind"])
		mm.instance_count = b["xforms"].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, b["xforms"][i])
			if mm.use_colors:
				mm.set_instance_color(i, Color(cures[i], 0.0, 0.0, 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.set_meta("kind", b["kind"])
		mmi.set_meta("variant", b["variant"])
		if b["visibility"] > 0.0:
			mmi.visibility_range_end = b["visibility"]
			mmi.visibility_range_end_margin = 12.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if b["kind"] in _unshadowed:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	if OS.is_stdout_verbose():
		print("foliage: %s in %d multimeshes" % [tally, _buckets.size()])
	_buckets.clear()


func _random_point() -> Vector3:
	var x := rng.randf() * Terrain.SIZE
	var z := rng.randf() * Terrain.SIZE
	return Vector3(x, terrain.height_at(x, z), z)


func _scatter(kind: String, variants: Array, attempts: int, smin: float, smax: float, ok: Callable, visibility: float, sink := 0.05, chunk := COARSE_CHUNK) -> void:
	for i in attempts:
		var p := _random_point()
		if ok.call(p):
			var n := terrain.normal_at(p.x, p.z)
			var scale := rng.randf_range(smin, smax)
			# Tilting to the slope lifts a model off its base, so bed it in by its size.
			_add(kind, variants[rng.randi() % variants.size()], p - Vector3(0, sink * scale, 0), scale, n, visibility,
					Vector3.ONE, chunk)


func _dist_to_river(p: Vector3) -> float:
	return terrain.river_distance(p.x, p.z) - terrain.river_half_width()


func _in_draw(p: Vector3) -> bool:
	## Wooded ravines cut into the loess uplands: moderately steep, above the bottomland.
	var ny := terrain.normal_at(p.x, p.z).y
	return ny < 0.97 and ny > 0.75 and not terrain.is_bottomland(p.x, p.z)


func _near_point(p: Vector3, radius: float) -> bool:
	# Ground a Region wants bare for what is built on it ("clear": [{"at", "radius"}]).
	for c in terrain.region.data.get("clear", []):
		var mid: Vector3 = terrain.points[str(c["at"])]
		if Vector2(p.x - mid.x, p.z - mid.z).length() < float(c["radius"]):
			return true
	for key in terrain.points:
		var q: Vector3 = terrain.points[key]
		if Vector2(p.x - q.x, p.z - q.z).length() < radius:
			return true
	return false


func _flower_ok(p: Vector3) -> bool:
	## Wildflowers drift in patches rather than evenly.
	return _grass_ok(p) and _groves.get_noise_2d(p.x * 2.3 + 500.0, p.z * 2.3) > 0.15


func _grass_ok(p: Vector3) -> bool:
	return _dist_to_river(p) > 14.0 and terrain.normal_at(p.x, p.z).y > 0.8


func _bush_ok(p: Vector3) -> bool:
	if terrain.region.data.has("ocean"):
		# Salal and fern all through the woods, and none of it on the sand.
		return p.y > 2.0 and not terrain.is_bar(p.x, p.z) and not _near_point(p, 9.0) and rng.randf() < 0.45
	var d := _dist_to_river(p)
	return d > 10.0 and (d < 90.0 or _in_draw(p)) and rng.randf() < 0.6 and not _near_point(p, 10.0)


func _open_ok(p: Vector3) -> bool:
	## Out on the dry ground, in drifts, and off the bars and the paths; on the
	## coast, where the scrub is fern, under the trees and not in the meadows.
	if terrain.region.data.has("ocean"):
		for o in _stands.get("pines", {}).get("open", []):
			if Vector2((p.x - float(o[0])) / float(o[2]), (p.z - float(o[1])) / float(o[3])).length() < 1.12:
				return false
	return _dist_to_river(p) > 20.0 and not terrain.is_bar(p.x, p.z) and not _near_point(p, 9.0) \
			and terrain.normal_at(p.x, p.z).y > 0.8 and _groves.get_noise_2d(p.x * 2.0 + 90.0, p.z * 2.0) > -0.28


func _rock_ok(p: Vector3) -> bool:
	return _dist_to_river(p) > 8.0 and terrain.normal_at(p.x, p.z).y < 0.93 and not _near_point(p, 8.0)


func _scatter_cottonwoods(spec: Dictionary) -> void:
	## Cottonwoods crowd the river in groves, with open meadow between them and
	## brush and saplings underneath.
	var variants: Array = spec["variants"]
	var beneath: Array = spec["beneath"]
	for i in int(spec["tries"]):
		var p := _random_point()
		var d := _dist_to_river(p)
		if d < 10.0 or d > 170.0 or _near_point(p, 16.0) or not terrain.walkable(p.x, p.z) or terrain.is_bar(p.x, p.z):
			continue
		var grove := _groves.get_noise_2d(p.x, p.z)
		var near_water := 1.0 - d / 170.0
		if rng.randf() > near_water * smoothstep(-0.15, 0.35, grove) * 0.9:
			continue
		_cottonwood(variants, p, near_water)
		# A grove, not a tree: cottonwoods seed in on the same bar in the same
		# flood year, and their crowns run together. Placed one at a time they
		# stood apart in an even scatter, and the far bank read as a line of
		# lollipops on a lawn rather than as bottomland timber.
		for k in rng.randi_range(1, 4):
			var ang := rng.randf() * TAU
			var r := rng.randf_range(5.0, 12.0)
			var q := Vector3(p.x + cos(ang) * r, 0.0, p.z + sin(ang) * r)
			q.y = terrain.height_at(q.x, q.z)
			var dq := _dist_to_river(q)
			if dq < 10.0 or dq > 170.0 or _near_point(q, 16.0) or not terrain.walkable(q.x, q.z) or terrain.is_bar(q.x, q.z):
				continue
			_cottonwood(variants, q, 1.0 - dq / 170.0)
		for u in rng.randi_range(0, 3):
			var off := Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7))
			var q := Vector3(p.x + off.x, terrain.height_at(p.x + off.x, p.z + off.z), p.z + off.z)
			if _dist_to_river(q) > 8.0:
				var under: String = beneath[rng.randi() % beneath.size()]
				var kind := "grove" if under == "tree_5" else ("sapling" if under.begins_with("proc_sapling") else "bush")
				_add(kind, under, q - Vector3(0, 0.1, 0), rng.randf_range(0.5, 0.9), Vector3.UP, 180.0)


func _scatter_canopy(tries: int) -> void:
	## The bottomland timber seen from across the river or down off the bluff
	## should be one roof of leaves, the giants standing out of it. The real
	## trees alone, each a few crowns' width apart, lined the far bank like
	## lollipops on a lawn. Between and behind them, cheap crown lumps (the
	## far-country mesh) fill the canopy -- but only beyond a stone's throw, so
	## near at hand there are only real trees. Chunked, because a MultiMesh's
	## visibility range is measured from its middle.
	const NEAR := 260.0
	const CHUNK_M := 128.0
	var chunks := {}
	# Its own dice: drawing on the shared ones would move every stand grown after it.
	var cr := RandomNumberGenerator.new()
	cr.seed = 5150
	for i in tries:
		var p := Vector3(cr.randf() * Terrain.SIZE, 0.0, cr.randf() * Terrain.SIZE)
		p.y = terrain.height_at(p.x, p.z)
		var d := _dist_to_river(p)
		if d < 14.0 or d > 190.0 or terrain.is_bar(p.x, p.z) or not terrain.is_bottomland(p.x, p.z):
			continue
		if _groves.get_noise_2d(p.x, p.z) < cr.randf_range(-0.25, 0.25):
			continue
		var near_water := 1.0 - d / 190.0
		var size := cr.randf_range(7.5, 13.0) * lerpf(0.8, 1.15, near_water)
		var basis := Basis(Vector3.UP, cr.randf() * TAU).scaled(Vector3(size * cr.randf_range(0.8, 1.25), size * cr.randf_range(0.9, 1.25), size * cr.randf_range(0.8, 1.25)))
		var key := Vector2i(int(p.x / CHUNK_M), int(p.z / CHUNK_M))
		if not chunks.has(key):
			chunks[key] = []
		var g := cr.randf_range(-0.04, 0.05)
		# The cottonwoods' own lighter, yellower green (LeafArt "cottonwood").
		chunks[key].append([Transform3D(basis, p - Vector3(0, size * 0.18, 0)), Color(0.40 + g, 0.49 + g, 0.24 + g * 0.5)])
	var mesh := _far_tree_mesh()
	for key in chunks:
		var list: Array = chunks[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for k in list.size():
			mm.set_instance_transform(k, list[k][0])
			mm.set_instance_color(k, list[k][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Canopy"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_begin = NEAR
		mmi.visibility_range_begin_margin = 30.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.set_meta("kind", "canopy")
		add_child(mmi)


func _cottonwood(variants: Array, p: Vector3, near_water: float) -> void:
	## Old giants on the banks, younger trees further back; each crown stretched
	## and leaning its own way so the groves don't read as copies.
	var size := lerpf(0.45, 1.1, pow(rng.randf(), 1.4)) * lerpf(0.85, 1.25, near_water)
	# Tall, and broad with it: a plains cottonwood spreads; stretched only
	# upward the young ones stood like Lombardy poplars.
	var stretch := Vector3(rng.randf_range(1.0, 1.3), rng.randf_range(1.05, 1.4), 1.0)
	stretch.z = stretch.x * rng.randf_range(0.85, 1.15)
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12))
	var which: String = variants[rng.randi() % variants.size()]
	if p.y > float(_stands["cottonwoods"].get("highest", INF)) or _dist_to_river(p) > float(_stands["cottonwoods"].get("furthest", INF)):
		return   # they want wet feet: none up a dry hillside
	timber.append(p)
	_add("cottonwood", which, p - Vector3(0, 0.3, 0), size, lean, 0.0, stretch)


func _scatter_groves(spec: Dictionary) -> void:
	## Bur oak groves in the ravines of the uplands.
	var variants: Array = spec["variants"]
	var snags: Array = spec["snags"]
	var snag_share := float(spec["snag_share"])
	var young: Array = spec.get("young", [])
	var young_share := float(spec.get("young_share", 0.0))
	for g in int(spec["tries"]):
		var p := _random_point()
		if not _in_draw(p) or rng.randf() > 0.55:
			continue
		for i in rng.randi_range(1, 4):
			var x := p.x + rng.randf_range(-12.0, 12.0)
			var zz := p.z + rng.randf_range(-12.0, 12.0)
			p = Vector3(x, terrain.height_at(x, zz), zz)
			if _dist_to_river(p) < 12.0 or _near_point(p, 12.0) or not _in_draw(p):
				continue
			# The odd lightning-struck snag, not a burned forest.
			if rng.randf() < snag_share:
				var stretch := Vector3(rng.randf_range(0.85, 1.2), rng.randf_range(0.85, 1.3), rng.randf_range(0.85, 1.2))
				_add("grove", snags[rng.randi() % snags.size()], p - Vector3(0, 0.2, 0), rng.randf_range(0.7, 1.15), Vector3.UP, 0.0, stretch, COARSE_CHUNK)
			elif young.size() > 0 and rng.randf() < young_share:
				# A young oak: still narrow, but squat and bushy, not a pole with a ball on it.
				var w := rng.randf_range(1.25, 1.6)
				_add("grove", young[rng.randi() % young.size()], p - Vector3(0, 0.2, 0), rng.randf_range(0.55, 0.85), Vector3.UP, 0.0,
						Vector3(w, rng.randf_range(0.6, 0.8), w * rng.randf_range(0.85, 1.15)), COARSE_CHUNK)
			else:
				# An open-grown bur oak: about as wide as it is tall, on a short
				# trunk, its crown spread on crooked limbs.
				var w := rng.randf_range(1.1, 1.35)
				var lean := Vector3(rng.randf_range(-0.08, 0.08), 1.0, rng.randf_range(-0.08, 0.08))
				_add("grove", variants[rng.randi() % variants.size()], p - Vector3(0, 0.3, 0), rng.randf_range(0.42, 0.68), lean, 0.0,
						Vector3(w, rng.randf_range(0.7, 0.9), w * rng.randf_range(0.85, 1.15)), COARSE_CHUNK)


func _scatter_driftwood(spec: Dictionary) -> void:
	## Bleached driftwood stranded on the sandbars, and snags - whole trees jammed
	## in the riverbed, angled downstream - that made the Missouri so dangerous.
	var variants: Array = spec["variants"]
	var snags: Array[Vector3] = []
	for i in int(spec["tries"]):
		var p := _random_point()
		var d := _dist_to_river(p)
		if d > -2.0 and d < 12.0 and not _near_point(p, 30.0):
			# Lying on the bar: tipped onto its side, trunk along a random heading.
			# Not across the landing, where the fleet is made fast.
			var ang := rng.randf() * TAU
			var side := Vector3(cos(ang), rng.randf_range(0.05, 0.2), sin(ang))
			_add("driftwood", variants[rng.randi() % variants.size()], p - Vector3(0, 0.3, 0), rng.randf_range(0.35, 0.8),
					side, 900.0, Vector3.ONE, COARSE_CHUNK)
		elif d > -30.0 and d < -4.0 and p.y < Terrain.WATER_Y - 0.9 				and not _near_point(p, 34.0) and rng.randf() < 0.42:
			# A snag: a whole tree driven into the bed and pushed over by the
			# water. It leans DOWNSTREAM, hard -- that is what the current does
			# to it, and it is why the Corps could read one coming.
			#
			# What shows is a few feet of trunk and a limb or two, not a mast.
			# The kit's dead trees are eleven to sixteen metres tall, so they are
			# scaled well down and rooted deep, and the tallest of them stands
			# about three metres out of the river.
			var down := terrain.downriver(p.x, p.z)
			var over := rng.randf_range(1.0, 2.7)   # tan of the lean off vertical
			var lean := Vector3(down.x * over, 1.0, down.z * over)
			var bed := Vector3(p.x, Terrain.WATER_Y - 1.6, p.z)
			_add("driftwood", variants[rng.randi() % variants.size()], bed, rng.randf_range(0.2, 0.38), lean,
					900.0, Vector3.ONE, COARSE_CHUNK)
			snags.append(p)


	if OS.is_stdout_verbose():
		print("foliage: snags x%d" % snags.size())
	_wakes(snags)


func _wakes(snags: Array[Vector3]) -> void:
	## The water piling against each snag and running white away below it. One
	## quad apiece, lying on the surface with its near edge at the trunk and its
	## length down the channel, on a single MultiMesh.
	if snags.is_empty():
		return
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.orientation = PlaneMesh.FACE_Y
	# The plane is centred on its origin, so shift the UVs' origin to the trunk
	# by placing the quad half a length downstream of it instead.
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/wake.gdshader")
	# The river is one huge transparent surface and sorts over these unless told.
	mat.render_priority = 7
	quad.surface_set_material(0, mat)
	var xforms: Array[Transform3D] = []
	for p in snags:
		var down := terrain.downriver(p.x, p.z)
		var length := rng.randf_range(4.5, 9.0)
		var width := length * rng.randf_range(0.42, 0.62)
		var basis := Basis(Vector3.UP, atan2(down.x, down.z)).scaled(Vector3(width, 1.0, length))
		var centre := Vector3(p.x, Terrain.WATER_Y - 0.31, p.z) + down * (length * 0.5)
		xforms.append(Transform3D(basis, centre))
	_batch("SnagWakes", quad, xforms, 320.0)


func _on_bar(p: Vector3, min_above: float) -> bool:
	## Dry sand: above the river surface by ``min_above`` m, in the channel or the
	## bare margin beside it (not the grassed bottomland).
	return p.y > Terrain.WATER_Y - 0.35 + min_above and (_dist_to_river(p) < 6.0 or terrain.is_bar(p.x, p.z))


func _scatter_sandbar(spec: Dictionary) -> void:
	## Life on the bars: sandbar-willow thickets and cottonwood seedlings along
	## the landward edge, wiry grass tufts, and pebbles in the wet margin.
	# Bars are a small part of the map, so most random points miss them.
	for i in int(spec["thickets"]):
		var p := _random_point()
		if not _on_bar(p, 0.45) or _near_point(p, 26.0) or _groves.get_noise_2d(p.x * 1.7, p.z * 1.7) < -0.2:
			continue
		# A thicket: a handful of tall, narrow willow clumps close together.
		for k in rng.randi_range(3, 7):
			var q := p + Vector3(rng.randf_range(-3.5, 3.5), 0, rng.randf_range(-3.5, 3.5))
			q.y = terrain.height_at(q.x, q.z)
			if not _on_bar(q, 0.3):
				continue
			# Sizes from knee-high suckers to clumps over a man's head, each leaning its own way.
			var lean := Vector3(rng.randf_range(-0.14, 0.14), 1.0, rng.randf_range(-0.14, 0.14))
			# Willow clumps of several builds, and the odd cottonwood among them.
			if rng.randf() < 0.18:
				# A young cottonwood among the willows: it grows as a tree, not a stem,
				# not a clump of wands.
				_add("sapling", "proc_sapling_%d" % rng.randi_range(0, SHRUB_BUILDS - 1), q - Vector3(0, 0.1, 0),
						rng.randf_range(0.6, 1.0), lean, 260.0)
			else:
				_add("willow", "proc_willow_%d" % rng.randi_range(0, SHRUB_BUILDS - 1), q - Vector3(0, 0.1, 0),
						rng.randf_range(0.45, 1.15), lean, 260.0,
						Vector3(1.0, rng.randf_range(0.85, 1.25), rng.randf_range(0.85, 1.15)))
		if rng.randf() < 0.45:
			var q2 := p + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
			q2.y = terrain.height_at(q2.x, q2.z)
			_add("sapling", "proc_sapling_%d" % rng.randi_range(0, SHRUB_BUILDS - 1), q2 - Vector3(0, 0.1, 0),
					rng.randf_range(0.8, 1.25), Vector3.UP, 260.0)
	var tufts: Array = spec["tufts"]
	var stones: Array = spec["stones"]
	for i in int(spec["margin"]):
		var p := _random_point()
		if not _on_bar(p, 0.0):
			continue
		var above := p.y - (Terrain.WATER_Y - 0.35)
		if above > 0.5 and rng.randf() < 0.35:
			# Sandbar tufts stand in the wet and stay green.
			_add("grass", tufts[rng.randi() % tufts.size()], p - Vector3(0, 0.05, 0), rng.randf_range(0.35, 0.7),
					Vector3.UP, 70.0, Vector3.ONE, CHUNK, 0.12)
		elif above < 0.6 and rng.randf() < 0.75:
			_add("rock", stones[rng.randi() % stones.size()], p - Vector3(0, 0.03, 0), rng.randf_range(0.35, 0.8), Vector3.UP, 55.0)


func _scatter_draw_understory(spec: Dictionary) -> void:
	## What grows in the ravines and nowhere else. The uplands here are open
	## prairie and the bottoms are cottonwood, but the draws cutting the bluffs
	## hold shade and damp, and the Corps used them to get up off the river.
	## Ferns and coarse woodland forbs down in the shade, fungus on the dead wood.
	var shade := FastNoiseLite.new()
	shade.seed = 6112
	shade.frequency = 1.0 / 40.0
	for i in int(spec["tries"]):
		var p := _random_point()
		if not _in_draw(p) or _near_point(p, 8.0):
			continue
		var n := terrain.normal_at(p.x, p.z)
		# A real ravine, not a gentle roll of the prairie, and inside the wooded
		# band rather than out on the open upland.
		if n.y > 0.94 or _groves.get_noise_2d(p.x, p.z) < -0.06:
			continue
		# The shaded side of it: north- and east-facing, off the crest.
		var facing := n.z * 0.7 - n.x * 0.5
		if facing < -0.02:
			continue
		var f := shade.get_noise_2d(p.x, p.z)
		if f < 0.05:
			continue
		var scale := rng.randf_range(0.5, 1.0)
		var roll := rng.randf()
		if roll < 0.42:
			# The kit's fern is nine metres across; a wood fern is under a metre.
			_add("understory", "fern_1", p - Vector3(0, 0.02, 0), scale * 0.11, n, 90.0, Vector3.ONE, COARSE_CHUNK)
		elif roll < 0.82:
			# plant_1 and plant_2, not the plant_big pair: those read as agaves,
			# which is the wrong continent.
			_add("understory", "plant_1" if rng.randf() < 0.5 else "plant_2",
					p - Vector3(0, 0.04 * scale, 0), scale * 0.75, n, 90.0, Vector3.ONE, COARSE_CHUNK)
		elif f > 0.22:
			# Fungus keeps to the dampest bottom of the draw.
			_add("fungus", "mushroom_1" if rng.randf() < 0.7 else "mushroom_laetiporus_1",
					p - Vector3(0, 0.02, 0), rng.randf_range(0.3, 0.55), n, 45.0, Vector3.ONE, COARSE_CHUNK)


func _scatter_grass_clumps(spec: Dictionary) -> void:
	## Taller clumps standing out of the GPU grass field. Cured straw on the open
	## upland, still green down in the bottom and in the damp draws.
	var variants: Array = spec["variants"]
	for i in int(spec["tries"]):
		var p := _random_point()
		if not _grass_ok(p):
			continue
		# How far this clump has cured: green in the bottom and near the water,
		# burnt off on the open upland, with the line between them ragged.
		var cure := smoothstep(30.0, 150.0, _dist_to_river(p))
		if terrain.is_bottomland(p.x, p.z):
			cure *= 0.35
		cure = clampf(cure + _groves.get_noise_2d(p.x * 1.7, p.z * 1.7) * 0.18, 0.18, 1.0)
		var n := terrain.normal_at(p.x, p.z)
		var scale := rng.randf_range(0.4, 0.72)
		_add("grass", variants[rng.randi() % variants.size()],
				p - Vector3(0, 0.05 * scale, 0), scale, n, 60.0, Vector3.ONE, CHUNK, cure)


func _scatter_wildflowers() -> void:
	## A stand of one species at a time, each keeping to the ground it likes, so the
	## prairie reads as a patchwork of colour instead of a confetti of it.
	var field := FastNoiseLite.new()
	for spec in _wildflowers:
		_unshadowed.append(str(spec["kind"]))
		field.seed = int(spec["seed"])
		field.frequency = float(spec["freq"])
		var placed := 0
		var low: bool = spec["low"]
		var variants: Array = spec["variants"]
		var st: Array = spec.get("stretch", [1, 1, 1])
		var stretch := Vector3(float(st[0]), float(st[1]), float(st[2]))
		for i in int(spec["tries"]):
			var p := _random_point()
			if _dist_to_river(p) < 12.0 or terrain.normal_at(p.x, p.z).y < 0.86:
				continue
			if terrain.is_bottomland(p.x, p.z) != low:
				continue
			if field.get_noise_2d(p.x, p.z) < float(spec["threshold"]):
				continue
			if _near_point(p, 9.0):
				continue
			var scale := rng.randf_range(float(spec["smin"]), float(spec["smax"]))
			# A coarse chunk: fine enough that the stands still cull at distance
			# (a flower two hundred yards off is a coloured speck and reads badly),
			# coarse enough that the batching costs a few dozen draw calls, not
			# hundreds, since these are thin scatters.
			_add(spec["kind"], variants[rng.randi() % variants.size()], p - Vector3(0, 0.04 * scale, 0),
					scale, Vector3.UP, FLOWER_RANGE, stretch, COARSE_CHUNK)
			placed += 1
		if OS.is_stdout_verbose():
			print("foliage: %s x%d" % [spec["kind"], placed])


func _scatter_far_country(spec: Dictionary) -> void:
	## Groves out in the country beyond the playable kilometre. Only ever a few
	## pixels tall, so they are lumps on a MultiMesh, unshadowed: the near band
	## (within 500 m of the map) in four lumps, the country past it in two,
	## since out there a tree is a dozen pixels and ten thousand of the full
	## crown cost two million triangles to draw them.
	var xforms: Array[Transform3D] = []
	var tints: Array[Color] = []
	var outs: Array[float] = []
	# Its own dice, so the stands grown after it stay where they were.
	var fr := RandomNumberGenerator.new()
	fr.seed = 6061
	var far := FastNoiseLite.new()
	far.seed = 909
	far.frequency = 1.0 / 260.0
	var pines := bool(spec.get("pines", false))
	var tall := float(terrain.region.data.get("mountains", 0.0))
	for i in int(spec["tries"]):
		var x := fr.randf_range(-1700.0, Terrain.SIZE + 1700.0)
		var z := fr.randf_range(-1700.0, Terrain.SIZE + 1700.0)
		var out := Vector2(x - clampf(x, 0.0, Terrain.SIZE), z - clampf(z, 0.0, Terrain.SIZE)).length()
		if out < 40.0:
			continue  # inside the map, or hard against its edge: real trees grow there
		# Clumped into groves and draws, thinning as the country dries out westward.
		if far.get_noise_2d(x, z) < (fr.randf_range(-0.55, 0.0) if pines else fr.randf_range(-0.1, 0.45)):
			continue
		var h := terrain.skirt_height(x, z)
		if h < Terrain.WATER_Y + 0.6 and terrain.region.data.has("ocean"):
			continue   # the sea
		# In the draws and hollows, not sprinkled over the ridges: the timber
		# here kept to the ravines, out of the wind and the prairie fires, and
		# the ridges were open grass. Kept where the ground lies below the
		# ground round it, the deeper the surer.
		var around := 0.0
		for d in [Vector2(70, 0), Vector2(-70, 0), Vector2(0, 70), Vector2(0, -70), Vector2(50, 50), Vector2(-50, -50), Vector2(50, -50), Vector2(-50, 50)]:
			around += terrain.skirt_height(x + d.x, z + d.y)
		var hollow := around / 8.0 - h
		if pines:
			# Standing forest, hills and hollows alike, up to where the trees stop.
			if tall > 0.0 and h > tall * fr.randf_range(0.26, 0.40):
				continue
		elif hollow < fr.randf_range(-0.5, 3.0):
			continue
		var size := fr.randf_range(6.0, 13.0) * clampf(1.4 - out / 2600.0, 0.6, 1.2)
		var basis := Basis(Vector3.UP, fr.randf() * TAU).scaled(Vector3(size * fr.randf_range(0.8, 1.2), size, size * fr.randf_range(0.8, 1.2)))
		xforms.append(Transform3D(basis, Vector3(x, h, z)))
		var g := fr.randf_range(-0.04, 0.05)
		if pines:
			xforms[-1] = Transform3D(Basis(Vector3.UP, fr.randf() * TAU).scaled(Vector3.ONE * fr.randf_range(15.0, 25.0)), Vector3(x, h - 0.5, z))
		tints.append(Color(1.0 + g * 3.0, 1.0 + g * 3.0, 1.0) if pines else Color(0.30 + g, 0.40 + g, 0.24 + g * 0.5))
		outs.append(out)
	for band in [["FarCountry", _far_tree_mesh(), 0.0, 500.0], ["FarCountryDistant", _far_tree_mesh(2, 3, 5), 500.0, 1e9]]:
		var idx: Array[int] = []
		for i in xforms.size():
			if outs[i] >= band[2] and outs[i] < band[3]:
				idx.append(i)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pine_far_mesh(5) if pines else band[1]
		mm.instance_count = idx.size()
		for k in idx.size():
			mm.set_instance_transform(k, xforms[idx[k]])
			mm.set_instance_color(k, tints[idx[k]])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = band[0]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("kind", "far_country")
		add_child(mmi)
		if OS.is_stdout_verbose():
			print("foliage: %s x%d" % [band[0], idx.size()])


static func _far_tree_mesh(lumps_n := 4, rings := 4, seg := 6) -> ArrayMesh:
	## A crown on a stub of trunk: three or four lumps, not one, so the outline
	## is a tree's and not a lantern's. About a hundred triangles; the shader
	## (far_tree.gdshader) does the rest. COLOR.a marks crown (1) from trunk (0).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lr := RandomNumberGenerator.new()
	lr.seed = 71
	var lumps := [[Vector3(0.0, 0.62, 0.0), 0.42], [Vector3(0.22, 0.52, 0.12), 0.3],
			[Vector3(-0.2, 0.5, -0.14), 0.32], [Vector3(0.04, 0.82, -0.06), 0.26]]
	for lump in lumps.slice(0, lumps_n):
		var centre: Vector3 = lump[0]
		var r: float = lump[1]
		var twist := lr.randf() * TAU
		var pts: Array = []
		for ri in rings + 1:
			var v := float(ri) / rings
			var row: Array = []
			for k in seg + 1:
				var a := TAU * k / seg + twist
				# Flattened underneath, as a crown is where the light stops reaching.
				var y := -cos(v * PI) * r * (0.75 if v < 0.5 else 1.0)
				var rad := sin(v * PI) * r * lr.randf_range(0.9, 1.1)
				row.append(centre + Vector3(cos(a) * rad, y, sin(a) * rad))
			pts.append(row)
		for ri in rings:
			for k in seg:
				for p in [pts[ri][k], pts[ri + 1][k], pts[ri + 1][k + 1], pts[ri][k], pts[ri + 1][k + 1], pts[ri][k + 1]]:
					st.set_color(Color(1, 1, 1, 1))
					st.add_vertex(p)
	# Trunk.
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var w := 0.05
		var quad := [Vector3(cos(a0) * w, 0, sin(a0) * w), Vector3(cos(a0) * w, 0.45, sin(a0) * w),
				Vector3(cos(a1) * w, 0.45, sin(a1) * w), Vector3(cos(a1) * w, 0, sin(a1) * w)]
		for v in [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]:
			st.set_color(Color(1, 1, 1, 0))
			st.add_vertex(v)
	st.index()               # shared vertices, so the lumps shade round, not faceted
	st.generate_normals()
	var mesh := st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/far_tree.gdshader")
	mesh.surface_set_material(0, m)
	return mesh


## Shrubs the kit has nothing like, built here from wands and leaf cards: the
## kit's bushes are round green balls, and among willows or under cottonwoods
## they read as topiary. Each form is how the species grows on this reach in
## August. A Region names a build as proc_<form>_<n>; each n is its own seed.
const SHRUB_BUILDS := 3
const SHRUBS := {
	# Sandbar willow (Salix interior): clumps of straight, whippy wands from one
	# root, narrow grey-green leaves all up them, some turned up silver.
	"willow": {"seed": 4100, "wands": [14, 20], "tall": [1.5, 3.0], "root": 0.28, "splay": [0.08, 0.32],
		"bow": [0.05, 0.25], "stem": 0.018, "from": 0.28, "sprays": [6.5, 8.5], "size": [0.6, 0.85],
		"lean": [0.1, 0.6], "bark": Color(0.36, 0.27, 0.19),
		"leaf": {"w": 64, "h": 128, "n": 11, "shape": "lance", "angle": [22.0, 42.0], "len": [26.0, 38.0],
			"half": [2.6, 3.6], "silver": 0.35, "pale": Color(0.66, 0.70, 0.60),
			"dark": Color(0.37, 0.44, 0.28), "light": Color(0.47, 0.53, 0.36)}},
	# Rough-leaved dogwood, the commonest shrub under bottomland cottonwood: an
	# open spray of grey-brown stems, oval leaves in pairs held out flat.
	"dogwood": {"seed": 5200, "wands": [14, 20], "tall": [1.2, 2.2], "root": 0.4, "splay": [0.15, 0.45],
		"bow": [0.15, 0.45], "stem": 0.014, "from": 0.3, "sprays": [16.0, 22.0], "size": [0.3, 0.45],
		"lean": [0.3, 0.8], "spread": 1.1, "bark": Color(0.40, 0.33, 0.27),
		"leaf": {"w": 128, "h": 128, "n": 8, "shape": "ovate", "pairs": true, "angle": [40.0, 65.0], "len": [40.0, 50.0],
			"half": [13.0, 17.0], "silver": 0.15, "pale": Color(0.52, 0.58, 0.44),
			"dark": Color(0.28, 0.40, 0.19), "light": Color(0.36, 0.47, 0.24)}},
	# Buckbrush (coralberry): knee-high, dense, arching stems thick with small
	# round blue-green leaves; it carpets the edges of the timber and the draws.
	"buckbrush": {"seed": 6300, "wands": [22, 32], "tall": [0.6, 1.1], "root": 0.35, "splay": [0.4, 0.9],
		"bow": [0.3, 0.7], "stem": 0.008, "from": 0.2, "sprays": [30.0, 40.0], "size": [0.22, 0.32],
		"lean": [0.4, 1.0], "spread": 1.0, "bark": Color(0.45, 0.33, 0.26),
		"leaf": {"w": 64, "h": 96, "n": 14, "shape": "round", "angle": [35.0, 75.0], "len": [10.0, 13.0],
			"half": [5.0, 6.5], "silver": 0.25, "pale": Color(0.55, 0.60, 0.52),
			"dark": Color(0.32, 0.42, 0.28), "light": Color(0.38, 0.47, 0.33)}},
	# Big sagebrush: a twisted grey bush, every leaf of it silver.
	"sage": {"seed": 8500, "wands": [20, 28], "tall": [0.5, 1.15], "root": 0.30, "splay": [0.3, 0.95],
		"bow": [0.1, 0.5], "stem": 0.022, "from": 0.35, "sprays": [26.0, 34.0], "size": [0.20, 0.32],
		"lean": [0.1, 0.7], "spread": 0.7, "bark": Color(0.40, 0.35, 0.30),
		"leaf": {"w": 64, "h": 96, "n": 16, "shape": "lance", "angle": [15.0, 40.0], "len": [16.0, 24.0],
			"half": [2.6, 3.8], "silver": 0.5, "pale": Color(0.70, 0.73, 0.66),
			"dark": Color(0.48, 0.53, 0.45), "light": Color(0.60, 0.65, 0.56)}},
	# Sword fern: a green fountain of fronds on the floor of the coast woods.
	"fern": {"seed": 9100, "wands": [14, 20], "tall": [0.55, 0.95], "root": 0.10, "splay": [0.5, 1.0],
		"bow": [0.3, 0.8], "stem": 0.007, "from": 0.10, "sprays": [13.0, 17.0], "size": [0.34, 0.46],
		"lean": [0.9, 1.5], "spread": 0.2, "bark": Color(0.30, 0.30, 0.14),
		"leaf": {"w": 96, "h": 128, "n": 22, "shape": "lance", "pairs": true, "angle": [62.0, 74.0], "len": [34.0, 44.0],
			"half": [2.0, 2.7], "silver": 0.1, "pale": Color(0.34, 0.48, 0.22),
			"dark": Color(0.13, 0.28, 0.11), "light": Color(0.22, 0.40, 0.15)}},
	# A cottonwood seedling on the bar: one to three straight whips, grey-green
	# bark, big glossy leaves shaped like a spade.
	"sapling": {"seed": 7400, "wands": [1, 3], "tall": [2.0, 4.0], "root": 0.12, "splay": [0.0, 0.08],
		"bow": [0.0, 0.05], "stem": 0.03, "from": 0.18, "sprays": [10.0, 13.0], "size": [0.4, 0.6],
		"lean": [0.0, 0.3], "spread": 1.2, "bark": Color(0.55, 0.55, 0.45),
		"leaf": {"w": 128, "h": 128, "n": 7, "shape": "deltoid", "angle": [30.0, 70.0], "len": [42.0, 52.0],
			"half": [20.0, 25.0], "silver": 0.1, "pale": Color(0.58, 0.64, 0.46),
			"dark": Color(0.34, 0.48, 0.20), "light": Color(0.44, 0.56, 0.26)}},
}


static func is_built(name: String) -> bool:
	## Whether ``name`` is a shrub this file builds (proc_<form>_<n>).
	var parts := name.split("_")
	return parts.size() == 3 and parts[0] == "proc" and SHRUBS.has(parts[1]) 			and parts[2].is_valid_int() and int(parts[2]) >= 0 and int(parts[2]) < SHRUB_BUILDS


static func _rr(lr: RandomNumberGenerator, r: Array) -> float:
	return lr.randf_range(float(r[0]), float(r[1]))


static func _shrub_mesh(form: String, seed: int) -> ArrayMesh:
	var f: Dictionary = SHRUBS[form]
	var lf: Dictionary = f["leaf"]
	var lr := RandomNumberGenerator.new()
	lr.seed = int(f["seed"]) + seed
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var aspect := float(lf["w"]) / float(lf["h"])
	var wands := lr.randi_range(int(f["wands"][0]), int(f["wands"][1]))
	for wi in wands:
		var a := lr.randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a))
		var root := out * lr.randf_range(0.0, float(f["root"]))
		var tall := _rr(lr, f["tall"])
		# Outer wands splay further; all of them bow a little outward at the tip.
		var splay := _rr(lr, f["splay"]) + root.length() * 0.5
		var bow := _rr(lr, f["bow"])
		var pts: Array[Vector3] = []
		var steps := 4
		for i in steps + 1:
			var t := float(i) / steps
			pts.append(root + out * (splay * t + bow * t * t) * tall + Vector3.UP * tall * t)
		# The wand: three-sided and tapering to nothing.
		var stem := float(f["stem"])
		for i in steps:
			var r0 := stem * (1.0 - float(i) / steps) + 0.002
			var r1 := stem * (1.0 - float(i + 1) / steps) + 0.002
			for k in 3:
				var a0 := TAU * k / 3.0
				var a1 := TAU * (k + 1) / 3.0
				var o0 := Vector3(cos(a0), 0, sin(a0))
				var o1 := Vector3(cos(a1), 0, sin(a1))
				for v in [[pts[i] + o0 * r0, 0.0], [pts[i + 1] + o0 * r1, 1.0], [pts[i + 1] + o1 * r1, 1.0],
						[pts[i] + o0 * r0, 0.0], [pts[i + 1] + o1 * r1, 1.0], [pts[i] + o1 * r0, 0.0]]:
					bark.set_uv(Vector2(0.5, v[1]))
					bark.set_normal(((v[0] as Vector3) - pts[i]).normalized())
					bark.add_vertex(v[0])
		# Leaf sprays up the wand from ``from``, each a card along it, turned its
		# own way about it, leaning out more toward the tip.
		var sprays := int(tall * _rr(lr, f["sprays"]))
		for si in sprays:
			var t := lr.randf_range(float(f["from"]), 1.0)
			var at := root + out * (splay * t + bow * t * t) * tall + Vector3.UP * tall * t
			# Willow sprays follow the wand; broadleaf shrubs hold theirs every way
			# (``spread``), or each wand reads as one fern frond.
			var any := Vector3(lr.randf_range(-1, 1), lr.randf_range(-1, 1), lr.randf_range(-1, 1))
			var up := Vector3.UP + out * _rr(lr, f["lean"]) + any * float(f.get("spread", 0.0))
			up.y = maxf(up.y, 0.15)
			up = up.normalized()
			var side := up.cross(Vector3(cos(lr.randf() * TAU), 0, sin(lr.randf() * TAU))).normalized()
			var size := _rr(lr, f["size"]) * (1.0 - t * 0.3)
			var w := side * size * 0.5 * aspect
			var h := up * size
			var n := (out * 0.6 + Vector3.UP * 0.8).normalized()
			var quad := [[at - w, Vector2(0, 1)], [at - w + h, Vector2(0, 0)], [at + w + h, Vector2(1, 0)], [at + w, Vector2(1, 1)]]
			for qi in [0, 1, 2, 0, 2, 3]:
				leaves.set_uv(quad[qi][1])
				leaves.set_normal(n)
				leaves.add_vertex(quad[qi][0])
	var mesh := bark.commit()
	leaves.commit(mesh)
	var bm := StandardMaterial3D.new()
	bm.resource_name = "Bark_" + form
	var bimg := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	bimg.fill(f["bark"])
	bm.albedo_texture = ImageTexture.create_from_image(bimg)
	mesh.surface_set_material(0, bm)
	var lm := StandardMaterial3D.new()
	lm.resource_name = "Leaves_" + form
	lm.albedo_texture = _leaf_texture(form)
	mesh.surface_set_material(1, lm)
	return mesh


static var _leaf_texs := {}


static func _leaf_half(shape: String, u: float, half: float) -> float:
	## How wide a leaf is ``u`` of the way from stalk to tip.
	match shape:
		"ovate":     # widest near the middle, a short point
			return half * pow(sin(PI * pow(u, 0.85)), 0.8)
		"round":
			return half * sqrt(maxf(sin(PI * u), 0.0))
		"deltoid":   # a spade: broad and flat across the base, straight sides to the tip
			return half * minf(u * 5.0, 1.0) * (1.0 - u)
	# lance: widest a third of the way out, drawn to a long point
	return half * sin(PI * pow(u, 0.7))


static func _leaf_texture(form: String) -> Texture2D:
	## A spray of leaves on a twig up the middle of the card, some turned up to
	## show their paler undersides.
	if _leaf_texs.has(form):
		return _leaf_texs[form]
	var lf: Dictionary = SHRUBS[form]["leaf"]
	var w := int(lf["w"])
	var h := int(lf["h"])
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var light: Color = lf["light"]
	img.fill(Color(light.r, light.g, light.b, 0.0))
	var lr := RandomNumberGenerator.new()
	lr.seed = 9
	var mid := w / 2
	for y in range(8, h):
		for x in range(mid - 1, mid + 1):
			img.set_pixel(x, y, Color(0.38, 0.32, 0.2, 1.0))
	var n := int(lf["n"])
	var pairs: bool = lf.get("pairs", false)
	for li in n:
		# Alternate up the twig, or in opposite pairs.
		var step := li / 2 if pairs else li
		var steps := (n + 1) / 2 if pairs else n
		var by := h - 10 - step * (h - 18) / steps
		var side := -1.0 if li % 2 == 0 else 1.0
		var ang := deg_to_rad(_rr(lr, lf["angle"]))
		var dir := Vector2(sin(ang) * side, -cos(ang))
		var length := _rr(lr, lf["len"])
		var half := _rr(lr, lf["half"])
		var col: Color = lf["pale"] if lr.randf() < float(lf["silver"]) else (lf["light"] as Color).lerp(lf["dark"], lr.randf())
		var base := Vector2(mid, by)
		for y in h:
			for x in w:
				var d := Vector2(x + 0.5, y + 0.5) - base
				var along := d.dot(dir)
				if along < 0.0 or along > length:
					continue
				var across := absf(d.dot(Vector2(-dir.y, dir.x)))
				var half_at := _leaf_half(str(lf["shape"]), along / length, half)
				if across < half_at:
					# Lighter along the midrib, darker toward the edges.
					var shade := 0.88 + 0.24 * (1.0 - across / maxf(half_at, 0.01))
					img.set_pixel(x, y, Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
	img.generate_mipmaps()
	_leaf_texs[form] = ImageTexture.create_from_image(img)
	return _leaf_texs[form]


func _scatter_beaver_sign(spec: Dictionary) -> void:
	## Beaver work along the banks: stumps gnawed to a point, chips about the foot
	## of them, and often the tree itself down and pointing at the water. The whole
	## reason anyone in St Louis cared which way this river ran. Stumps and chips
	## go on two MultiMeshes: there are hundreds of them and they are all the same.
	var cut: Array = spec["felled"]
	var stumps: Array[Transform3D] = []
	var chips: Array[Transform3D] = []
	for i in int(spec["tries"]):
		var p := _random_point()
		var d := _dist_to_river(p)
		# In the willow and cottonwood fringe, within a beaver's haul of the water.
		# Off the open sand: a stump alone on a bar, with no tree it came from, reads
		# as a mistake. Beaver work belongs in the willow and cottonwood fringe.
		if d < 2.0 or d > 26.0 or rng.randf() < 0.55 or _on_bar(p, -0.1) or _near_point(p, 22.0):
			continue
		var h := rng.randf_range(0.45, 0.9)
		var lean := Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-5, 5))) * Basis(Vector3.UP, rng.randf() * TAU)
		# A cylinder is centred on its origin, so stand it on the ground, not in it.
		stumps.append(Transform3D(lean.scaled(Vector3(rng.randf_range(0.8, 1.4), h / 0.7, rng.randf_range(0.8, 1.4))),
				p + Vector3(0, h * 0.5 - 0.04, 0)))
		for c in rng.randi_range(3, 7):
			var off := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
			chips.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)),
					p + off + Vector3(0, 0.02, 0)))
		if rng.randf() < 0.45:
			var toward := terrain.toward_river(p.x, p.z)
			_add("driftwood", cut[rng.randi() % cut.size()], p + Vector3(0, 0.2, 0),
					rng.randf_range(0.3, 0.55), Vector3(toward.x, rng.randf_range(0.05, 0.2), toward.z), 260.0,
					Vector3.ONE, 128.0)
	_batch("BeaverStumps", _stump_mesh(), stumps, 220.0)
	_batch("BeaverChips", _chip_mesh(), chips, 45.0)


func _batch(batch_name: String, mesh: Mesh, xforms: Array[Transform3D], visibility: float) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# No visibility range here: one MultiMesh spans the whole bank, so a range
	# would measure from the middle of it and cull the lot.
	add_child(mmi)


static func _stump_mesh() -> Mesh:
	## A stump about 0.7 m high, chewed to a blunt point. A smooth cylinder reads
	## as a traffic cone on the sand, so this is faceted the way a beaver leaves
	## it: dark bark up the sides, pale gnawed wood on the cut, and the facets
	## uneven, because the animal works round the trunk a bite at a time.
	var bark := Color(0.38, 0.30, 0.21)
	var wood := Color(0.90, 0.78, 0.55)
	var sides := 9
	var shaft := 0.32      # bark up to here; above it the cut runs to a blunt point
	var height := 0.7
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var radii: Array[float] = []
	for i in sides:
		radii.append(0.22 * rng.randf_range(0.88, 1.06))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var j := (i + 1) % sides
		var a := i * TAU / sides
		var b := j * TAU / sides
		var ra: float = radii[i]
		var rb: float = radii[j]
		var p0 := Vector3(cos(a) * ra, 0.0, sin(a) * ra)
		var p1 := Vector3(cos(b) * rb, 0.0, sin(b) * rb)
		var q0 := Vector3(cos(a) * ra * 0.94, shaft, sin(a) * ra * 0.94)
		var q1 := Vector3(cos(b) * rb * 0.94, shaft, sin(b) * rb * 0.94)
		# The bark, still on below the cut.
		for v in [p0, p1, q1, p0, q1, q0]:
			st.set_color(bark.lightened(rng.randf_range(0.0, 0.12)))
			st.add_vertex(v)
		# The gnawed cone above it, each facet a different bite.
		var lift := rng.randf_range(0.88, 1.06)
		var tip := Vector3(0.0, height * lift, 0.0)
		var c := wood.darkened(rng.randf_range(0.0, 0.12))
		for v in [q0, q1, tip]:
			st.set_color(c)
			st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	var mesh := st.commit()
	mesh.surface_set_material(0, m)
	return mesh


static func _chip_mesh() -> Mesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.03, 0.06)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.72, 0.56)
	m.roughness = 0.95
	bm.material = m
	return bm


## Nearer than this a pine is the kit's tree; past it, a stand-in of a few cones.
const PINE_NEAR := 150.0
## Trunks are solid to the Leader and his camera alone: nobody following him is
## steered round trees, and would hang up on them.
const TRUNKS := 1 << 7


func _scatter_pines(spec: Dictionary) -> void:
	## Forest over everything but the openings ("open": [[x, z, half width, half
	## depth]]): thick behind the edge of a prairie, ragged along it, and a few
	## old trees standing out alone in the grass.
	var variants: Array = spec["variants"]
	var chunks := {}
	var pr := RandomNumberGenerator.new()
	pr.seed = 1805
	for i in int(spec["tries"]):
		var x := pr.randf() * Terrain.SIZE
		var z := pr.randf() * Terrain.SIZE
		var p := Vector3(x, terrain.height_at(x, z), z)
		var inside := 9.0
		for o in spec["open"]:
			inside = minf(inside, Vector2((x - float(o[0])) / float(o[2]), (z - float(o[1])) / float(o[3])).length())
		inside += _groves.get_noise_2d(x * 1.6, z * 1.6) * 0.30
		var odds := smoothstep(0.96, 1.25, inside) * 0.95
		if inside < 0.96 and inside > 0.45:
			odds = 0.008
		if pr.randf() > odds or _dist_to_river(p) < 9.0 or _near_point(p, 9.0):
			continue
		var size := pr.randf_range(1.5, 2.6) * (1.0 if pr.randf() > 0.25 else 0.55)
		var v := pr.randi() % variants.size()
		var turn := Basis(Vector3.UP, pr.randf() * TAU)
		var key := Vector2i(int(x / 64.0), int(z / 64.0))
		if not chunks.has(key):
			chunks[key] = []
		var tall := pr.randf_range(0.95, 1.2)
		if terrain.trail_distance(x, z) < 3.2:
			continue   # the road goes through
		chunks[key].append([v, Transform3D(turn.scaled(Vector3(size, size * tall, size)), p - Vector3(0, 0.1, 0)), size])
	var far_mesh := pine_far_mesh(7)
	var trunks := StaticBody3D.new()
	trunks.name = "Trunks"
	trunks.collision_layer = TRUNKS
	trunks.collision_mask = 0
	add_child(trunks)
	for key in chunks:
		for t in chunks[key]:
			var c := CylinderShape3D.new()
			c.radius = 0.24 * float(t[2])
			c.height = 7.0
			var shape := CollisionShape3D.new()
			shape.shape = c
			shape.position = (t[1] as Transform3D).origin + Vector3(0, 3.0, 0)
			trunks.add_child(shape)
			timber.append((t[1] as Transform3D).origin)
		for v in variants.size():
			var near: Array = chunks[key].filter(func(t): return t[0] == v)
			if not near.is_empty():
				_pine_chunk(_mesh(str(variants[v]), "pine"), near.map(func(t): return t[1]), false)
		_pine_chunk(far_mesh, chunks[key].map(func(t): return Transform3D(t[1].basis.scaled_local(Vector3(8.6, 9.2, 8.6)), t[1].origin)), true)


func _pine_chunk(mesh: Mesh, xforms: Array, far: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = far
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	# Ranges are measured from the middle of the chunk, so it is set there.
	var mid := Vector3.ZERO
	for x in xforms:
		mid += (x as Transform3D).origin / xforms.size()
	for i in xforms.size():
		var x: Transform3D = xforms[i]
		x.origin -= mid
		mm.set_instance_transform(i, x)
		if far:
			mm.set_instance_color(i, Color.WHITE.darkened(0.2 * fposmod(x.origin.x * 7.3, 1.0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = mid
	mmi.set_meta("kind", "pine")
	if far:
		mmi.visibility_range_begin = PINE_NEAR
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mmi.visibility_range_end = PINE_NEAR
	add_child(mmi)


static func pine_far_mesh(tiers: int) -> ArrayMesh:
	## A pine a metre tall for the distance: ragged skirts of needles up a bare trunk.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 44
	const SEG := 7
	var dark := Color(0.085, 0.135, 0.080)
	var lit := Color(0.20, 0.27, 0.14)
	for k in 4:
		var a := TAU * k / 4.0
		var b := TAU * (k + 1) / 4.0
		for v in [Vector3(sin(a) * 0.022, 0, cos(a) * 0.022), Vector3(sin(b) * 0.022, 0, cos(b) * 0.022), Vector3(0, 0.5, 0)]:
			st.set_color(Color(0.30, 0.20, 0.14))
			st.set_normal(Vector3(v.x, 0.01, v.z).normalized())
			st.add_vertex(v)
	for t in tiers:
		var low := lerpf(0.24, 0.84, float(t) / (tiers - 1))
		var high := minf(1.0, low + 0.30)
		var wide := lerpf(0.23, 0.07, float(t) / (tiers - 1))
		var spin := r.randf() * TAU
		var rim: Array[Vector3] = []
		for k in SEG:
			var a := spin + TAU * k / SEG
			var w := wide * r.randf_range(0.65, 1.2)
			rim.append(Vector3(sin(a) * w, low + r.randf_range(-0.035, 0.035), cos(a) * w))
		var tip := Vector3(0, high, 0)
		for k in SEG:
			var a := rim[k]
			var b := rim[(k + 1) % SEG]
			for v in [[a, lit], [tip, dark.lerp(lit, 0.35)], [b, lit], [b, dark], [Vector3(0, low + 0.05, 0), dark.darkened(0.3)], [a, dark]]:
				st.set_color(v[1])
				st.set_normal((Vector3(v[0].x, 0.10, v[0].z)).normalized())
				st.add_vertex(v[0])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()
