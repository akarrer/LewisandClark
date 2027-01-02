class_name Terrain
extends Node3D
## Council Bluff country from real elevation data (USGS 3DEP), compressed from a
## 7 km square to a 1 km game map at half relief, with the Missouri laid on its
## 1804 course under the bluff. Baked by tools/build_heightmap.py.
##
## Game axes: x east, z south (north is -z). One grid cell is 4 m.

const SIZE := 1024.0  # metres
const RES := 256  # cells per side
const WATER_Y := 0.0
## The default terrain data; a Region names its own (see region.gd).
const DATA := "res://data/terrain/council_bluff"

var meta := {}
var _heights := PackedFloat32Array()
var _river := PackedFloat32Array()
## Distance to the channel's centreline. The current runs along this, not along
## the shore, or it would wheel round every island.
var _flow := PackedFloat32Array()
## Sand on a bar stands below this; the grassed bottom above it.
const BAR_TOP := 0.75
var _tint := FastNoiseLite.new()

## Named places other systems look up (Landmarks, Trail Moment spots, the start).
var points := {}


## The Region this terrain carries, and where its data lives.
var region: Region
var data_path := DATA


func _init(p_region: Region = null) -> void:
	_tint.seed = 91
	_tint.frequency = 1.0 / 90.0
	region = p_region
	if region != null and region.terrain_path != "":
		data_path = region.terrain_path
	load_data()


func load_data() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string(data_path + ".json"))
	_heights = FileAccess.get_file_as_bytes(data_path + ".height").to_float32_array()
	_river = FileAccess.get_file_as_bytes(data_path + ".river").to_float32_array()
	_flow = FileAccess.get_file_as_bytes(data_path + ".flow").to_float32_array() \
			if FileAccess.file_exists(data_path + ".flow") else _river
	assert(_heights.size() == (RES + 1) * (RES + 1), "heightmap size mismatch")
	if frozen():
		# Ice, level with the water it was, and thick enough to drive sleds over.
		for i in _heights.size():
			if _river[i] < river_half_width() + 1.0:
				_heights[i] = maxf(_heights[i], ICE_Y)


const ICE_Y := -0.28


func frozen() -> bool:
	## A winter Region's river can be walked across ("frozen": true in its file).
	return region != null and bool(region.data.get("frozen", false))


func build() -> void:
	define_points()
	wear()
	var mesh := _build_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/ground.gdshader")
	mat.set_shader_parameter("ground_color_tex", ground_color_tex)
	mat.set_shader_parameter("ground_normal_tex", ground_normal_tex)
	mat.set_shader_parameter("ground_lie_tex", ground_lie_tex)
	mat.set_shader_parameter("map_size", SIZE)
	mat.set_shader_parameter("wet_coast", damp())
	mat.set_shader_parameter("map_res", float(RES))
	mat.set_shader_parameter("trail_tex", trail_texture())
	var camp: Vector3 = points.get("camp", Vector3(-1000, 0, -1000))
	mat.set_shader_parameter("camp", Vector2(camp.x, camp.z))
	if region != null and not region.data.get("clear", []).is_empty():
		mat.set_shader_parameter("camp_radius", float(region.data["clear"][0]["radius"]) * 0.5)
	var edge: Vector3 = points.get("landing_edge", camp)
	mat.set_shader_parameter("trace_a", Vector2(camp.x, camp.z))
	mat.set_shader_parameter("trace_b", Vector2(edge.x, edge.z))
	var bluff: Vector3 = points.get("council_bluff", edge)
	mat.set_shader_parameter("trace_c", Vector2(bluff.x, bluff.z))
	mat.set_shader_parameter("frozen", 1.0 if frozen() else 0.0)
	mat.set_shader_parameter("ice_edge", river_half_width())
	mat.set_shader_parameter("ice_tex", ImageTexture.create_from_image(Image.create_from_data(RES + 1, RES + 1, false, Image.FORMAT_RF, _river.to_byte_array())))
	mi.material_override = mat
	add_child(mi)
	add_child(_build_distant_hills(mat))

	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)

	if not frozen():
		add_child(_build_water())
		if meta.has("falls"):
			add_child(Water.build(self, true))
			add_child(Falls.build(self))


# ------------------------------------------------------------------ sampling


func _grid(arr: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf(x / SIZE * RES, 0.0, RES - 0.001)
	var fz := clampf(z / SIZE * RES, 0.0, RES - 0.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var w := RES + 1
	var a := arr[j * w + i]
	var b := arr[j * w + i + 1]
	var c := arr[(j + 1) * w + i]
	var d := arr[(j + 1) * w + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func height_at(x: float, z: float) -> float:
	return _grid(_heights, x, z)


func river_distance(x: float, z: float) -> float:
	## river_half_width() plus the distance from the waterline: less than the
	## half width is water, and how much less is how far out into it.
	return _grid(_river, x, z)


func flow_distance(x: float, z: float) -> float:
	return _grid(_flow, x, z)


func flow_data() -> PackedFloat32Array:
	return _flow


func is_bar(x: float, z: float) -> bool:
	## Bare sand: a bar or a beach, low beside the river, not the grassed bottom.
	return height_at(x, z) < BAR_TOP and river_distance(x, z) - river_half_width() < 120.0 \
			and river_distance(x, z) > river_half_width()


func river_half_width() -> float:
	return float(meta["river_half_width_m"])


func normal_at(x: float, z: float, e := 2.0) -> Vector3:
	## ``e`` is how far either side the slope is taken: 2 m follows every cut,
	## wider gives the lie of the land without the 4 m grid's flat ramps in it.
	var n := Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e))
	return n.normalized()


func is_dry(x: float, z: float) -> bool:
	return frozen() or river_distance(x, z) > river_half_width() + 4.0


func downriver(x: float, z: float) -> Vector3:
	## Horizontal direction the water runs: along the channel, and southward.
	## The same field water.gdshader takes the current from, so a wake on the
	## surface and the streaks in it agree about which way is down.
	var e := 6.0
	var g := Vector3(flow_distance(x + e, z) - flow_distance(x - e, z), 0.0, flow_distance(x, z + e) - flow_distance(x, z - e))
	var to_mid := -g.normalized() if g.length() > 0.0001 else Vector3.FORWARD
	var along := Vector3(-to_mid.z, 0.0, to_mid.x)
	return align_downstream(along)


func align_downstream(along: Vector3) -> Vector3:
	return along if along.z >= 0.0 else -along


func on_ground(x: float, z: float) -> Vector3:
	## The point on the surface at these map coordinates.
	return Vector3(x, height_at(x, z), z)


func toward_river(x: float, z: float) -> Vector3:
	## Horizontal direction in which the river gets closer.
	var e := 6.0
	var g := Vector3(river_distance(x + e, z) - river_distance(x - e, z), 0.0, river_distance(x, z + e) - river_distance(x, z - e))
	return -g.normalized() if g.length() > 0.0001 else Vector3.FORWARD


const MAX_WALK_SLOPE_DEG := 40.0


# ------------------------------------------------------------------ trails

const TRAIL_RES := 1024
const TRAIL_FAR := 12.0
var _trail := PackedFloat32Array()


func _tread() -> void:
	## The ways a Region has worn into it ("trails": lists of x, z), kept as metres
	## from the nearest, so the ground, the grass and the trees all agree on them.
	var ways: Array = region.data.get("trails", []) if region != null else []
	if ways.is_empty() or not _trail.is_empty():
		return
	_trail.resize(TRAIL_RES * TRAIL_RES)
	_trail.fill(TRAIL_FAR)
	var cell := SIZE / TRAIL_RES
	for way: Array in ways:
		var line := PackedVector2Array()
		for i in way.size() - 1:
			var p := func(k: int) -> Vector2:
				var q: Array = way[clampi(k, 0, way.size() - 1)]
				return Vector2(float(q[0]), float(q[1]))
			var steps := maxi(2, int((p.call(i) as Vector2).distance_to(p.call(i + 1)) / 3.0))
			for s in steps:
				var at: Vector2 = (p.call(i) as Vector2).cubic_interpolate(p.call(i + 1), p.call(i - 1), p.call(i + 2), float(s) / steps)
				# Nobody walks a ruled line.
				line.append(at + Vector2(_tint.get_noise_2d(at.y * 3.0, 7.0), _tint.get_noise_2d(at.x * 3.0, 90.0)) * 3.0)
		line.append(Vector2(float(way[-1][0]), float(way[-1][1])))
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var low := ((a.min(b) - Vector2.ONE * TRAIL_FAR) / cell).floor()
			var high := ((a.max(b) + Vector2.ONE * TRAIL_FAR) / cell).ceil()
			for z in range(maxi(0, int(low.y)), mini(TRAIL_RES, int(high.y))):
				for x in range(maxi(0, int(low.x)), mini(TRAIL_RES, int(high.x))):
					var c := Vector2((x + 0.5) * cell, (z + 0.5) * cell)
					var k := z * TRAIL_RES + x
					_trail[k] = minf(_trail[k], c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)))


func trail_distance(x: float, z: float) -> float:
	_tread()
	if _trail.is_empty() or x < 0.0 or z < 0.0 or x >= SIZE or z >= SIZE:
		return TRAIL_FAR
	return _trail[int(z / SIZE * TRAIL_RES) * TRAIL_RES + int(x / SIZE * TRAIL_RES)]


var _trail_tex: ImageTexture


func trail_texture() -> ImageTexture:
	_tread()
	if _trail_tex == null:
		if _trail.is_empty():
			var none := Image.create(1, 1, false, Image.FORMAT_RF)
			none.fill(Color(TRAIL_FAR, 0, 0))
			_trail_tex = ImageTexture.create_from_image(none)
		else:
			_trail_tex = ImageTexture.create_from_image(Image.create_from_data(TRAIL_RES, TRAIL_RES, false, Image.FORMAT_RF, _trail.to_byte_array()))
	return _trail_tex


func depth_at(x: float, z: float) -> float:
	## Metres of water standing over the ground here; nothing where it is dry or frozen.
	if frozen():
		return 0.0
	var level := WATER_Y
	if meta.has("falls") and x < float(meta["falls"]["x"]) and height_at(x, z) > 6.0:
		if river_distance(x, z) > river_half_width():
			return 0.0
		level = float(meta["falls"]["drop"])
	return maxf(0.0, level - height_at(x, z))


func walkable(x: float, z: float) -> bool:
	## Dry, and gentle enough to walk up. Samples the four cells around the point so
	## a diagonal cliff can't slip between grid lines.
	if not is_dry(x, z):
		return false
	var min_ny := cos(deg_to_rad(MAX_WALK_SLOPE_DEG))
	for o in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
		if normal_at(x + o.x, z + o.y).y < min_ny:
			return false
	return true


func is_bottomland(x: float, z: float) -> bool:
	return height_at(x, z) < float(meta["floodplain_y"]) + 2.5


# ------------------------------------------------------------------ places


func _search(rect: Rect2, score: Callable) -> Vector3:
	## Best-scoring dry grid point inside ``rect`` (x, z in metres).
	var best := Vector3.ZERO
	var best_score := -INF
	var step := SIZE / RES
	var x := rect.position.x
	while x <= rect.end.x:
		var z := rect.position.y
		while z <= rect.end.y:
			if is_dry(x, z):
				var s: float = score.call(x, z)
				if s > best_score:
					best_score = s
					best = Vector3(x, height_at(x, z), z)
			z += step
		x += step
	return best


func afloat(from: Vector3, to_water: Vector3, inset: float, draught: float) -> Vector3:
	## Walk out from the bank until there is both water enough under the hull and
	## room enough beside it. The second test alone is a planform distance from
	## the middle of the channel, and the channel is wide enough here that it
	## leaves a boat sitting up on a dry bar.
	var p := from
	for i in 400:
		var deep := frozen() or height_at(p.x, p.z) < WATER_Y - 0.35 - draught
		if deep and river_distance(p.x, p.z) < river_half_width() - inset:
			break
		p += to_water
	return Vector3(p.x, WATER_Y - 0.35, p.z)


func define_points() -> void:
	## Where this Region's named places are. The rules live in its data file, not
	## here, so a new Region costs a heightmap and a JSON file (ADR-0014).
	if region == null:
		region = Region.load_region("council_bluff")
	points = region.resolve_points(self)


func find_route(from: Vector3, goal: Vector3) -> Array[Vector3]:
	## Breadth-first walking route over the 4 m grid, avoiding water and ground steeper than 40°.
	## Returns waypoints ending at ``goal``; empty if there is no way on foot.
	var tr := self
	var n := Terrain.RES + 1
	var cell := Terrain.SIZE / Terrain.RES
	var s := Vector2i(clampi(roundi(from.x / cell), 0, n - 1), clampi(roundi(from.z / cell), 0, n - 1))
	var g := Vector2i(clampi(roundi(goal.x / cell), 0, n - 1), clampi(roundi(goal.z / cell), 0, n - 1))
	var prev := {s: s}
	var queue: Array[Vector2i] = [s]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c == g:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if nb.x < 0 or nb.y < 0 or nb.x >= n or nb.y >= n or prev.has(nb):
				continue
			var wx := nb.x * cell
			var wz := nb.y * cell
			if not tr.is_dry(wx, wz):
				continue
			if not tr.walkable(wx, wz):
				continue
			prev[nb] = c
			queue.append(nb)
	var route: Array[Vector3] = []
	if not prev.has(g):
		return route
	var c2 := g
	while c2 != s:
		route.push_front(Vector3(c2.x * cell, 0, c2.y * cell))
		c2 = prev[c2]
	# Thin to every third cell; the controller smooths between them.
	var thin: Array[Vector3] = []
	for i in range(0, route.size(), 3):
		thin.append(route[i])
	thin.append(goal)
	return thin


func reach(from: Vector3, radius: float) -> Dictionary:
	## Every 4 m cell within ``radius`` that can be walked to from ``from``, by
	## the same rules as find_route: one flood answers "can he get there?" for
	## many places at once. Ask it with reaches().
	var n := Terrain.RES + 1
	var cell := Terrain.SIZE / Terrain.RES
	var s := Vector2i(clampi(roundi(from.x / cell), 0, n - 1), clampi(roundi(from.z / cell), 0, n - 1))
	var span := ceili(radius / cell)
	var seen := {s: true}
	var queue: Array[Vector2i] = [s]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + d
			if nb.x < 0 or nb.y < 0 or nb.x >= n or nb.y >= n or seen.has(nb):
				continue
			if absi(nb.x - s.x) > span or absi(nb.y - s.y) > span:
				continue
			if not is_dry(nb.x * cell, nb.y * cell) or not walkable(nb.x * cell, nb.y * cell):
				continue
			seen[nb] = true
			queue.append(nb)
	return seen


func clear_run(from: Vector3, to: Vector3) -> float:
	## How far a man can go straight from one place towards another before a
	## bluff face or the water stops him. If he starts on a face, he may come
	## down off it.
	var way := (to - from) * Vector3(1, 0, 1)
	var far := way.length()
	way = way.normalized()
	var gone := 0.0
	var on_face := not walkable(from.x, from.z)
	var last := height_at(from.x, from.z)
	while gone < far:
		var next := minf(gone + 2.0, far)
		var p := from + way * next
		if p.x < 10.0 or p.z < 10.0 or p.x > SIZE - 10.0 or p.z > SIZE - 10.0:
			return gone
		if walkable(p.x, p.z):
			on_face = false
		elif not (on_face and is_dry(p.x, p.z) and height_at(p.x, p.z) <= last + 0.4):
			return gone
		last = height_at(p.x, p.z)
		gone = next
	return far


func way_out(from: Vector3, away: Vector3) -> Vector3:
	## Where a man runs to: as near straight away as gives him a clear run, and
	## along the foot of a bluff sooner than at it.
	var best := from
	var best_run := 0.0
	for turn in [0.0, 0.2, -0.2, 0.4, -0.4, 0.6, -0.6, 0.8, -0.8, 1.0, -1.0, 1.2, -1.2, 1.4, -1.4, 1.6, -1.6, 1.8, -1.8, 2.0, -2.0]:
		var dir := away.rotated(Vector3.UP, turn)
		var run := clear_run(from, from + dir * 120.0)
		if run > best_run + 8.0:
			best_run = run
			best = from + dir * run
		if best_run > 90.0:
			break
	return on_ground(best.x, best.z)


static func reaches(reached: Dictionary, x: float, z: float) -> bool:
	var cell := Terrain.SIZE / Terrain.RES
	return reached.has(Vector2i(roundi(x / cell), roundi(z / cell)))


# ------------------------------------------------------------------ mesh


func _color_at(x: float, z: float, h: float, n: Vector3) -> Color:
	var d := river_distance(x, z) - river_half_width()
	var slope := 1.0 - n.y
	var t := _tint.get_noise_2d(x, z) * 0.5 + 0.5
	# August prairie: tawny gold uplands, greener bottomland and swales.
	var grass := Color(0.62, 0.58, 0.30).lerp(Color(0.42, 0.50, 0.24), t * 0.7)
	if is_bottomland(x, z):
		grass = grass.lerp(Color(0.34, 0.46, 0.22), 0.5)
	grass = grass.lerp(Color(0.21, 0.28, 0.15), damp())
	# Alpha marks prairie, which the ground shader dresses as grass.
	var c := grass
	if d < 0.0:
		c = Color(0.50, 0.43, 0.32, 0.0)  # riverbed: wet sand and silt, seen through the shallows
	elif d < 120.0 and h < BAR_TOP + 0.3:
		# A bar, however wide: sand up to its crest, then a short fringe into the
		# grassed bottom. Measured by height, not by distance from the water,
		# since a point bar runs sixty metres and a cut bank none at all.
		var sand := Color(0.72, 0.66, 0.52, 0.0)
		c = sand.lerp(grass, clampf((h - BAR_TOP) / 0.2, 0.0, 1.0))
	# Every bank has its margin: damp silt the last rise left, then the grass
	# taking over a few metres back (where the blades start: see grass_field.gd).
	if d >= 0.0 and d < 9.0 and c.a > 0.0:
		var silt := Color(0.50, 0.44, 0.34, 0.0)
		c = silt.lerp(c, clampf((d - 1.5) / 6.5, 0.0, 1.0))
	# A bank the river is eating is bare: raw loess from the waterline up, with
	# nothing given time to root in it.
	# The face is ten metres wide since the carve was widened (build_heightmap
	# FACE), and the slope here is the broad one; reach that far, and start a
	# little gentler, or the top of the face is neither grassed nor raw.
	if d > -2.0 and d < 15.0 and slope > 0.05:
		var raw := Color(0.58, 0.47, 0.33, 0.0)
		c = c.lerp(raw, clampf((slope - 0.05) / 0.1, 0.0, 1.0) * (1.0 - clampf((d - 11.0) / 4.0, 0.0, 1.0)))
	# Only the steepest cuts show bare loess; the bluffs themselves are grassed.
	# The slope here is the broad one (6 m, see _build_mesh), which reads a
	# 48-degree face as about 0.24: at the old 0.3 threshold the steep bluff
	# faces kept the grass colour with hardly a blade on them, a bald olive slab.
	if slope > 0.17:
		var loess := Color(0.66, 0.52, 0.34, 0.0)
		if meta.has("falls"):
			# Canyon walls of brown sandstone, laid down in courses.
			loess = Color(0.50, 0.39, 0.29, 0.0).lerp(Color(0.33, 0.25, 0.20, 0.0), 0.5 + 0.5 * sin(h * 1.9 + 1.5 * t))
		c = c.lerp(loess, clampf((slope - 0.17) / 0.13, 0.0, 1.0))
	return c


## The ground's colour and normal at every vertex, as textures the ground
## shader samples per pixel (see _build_mesh).
var ground_color_tex: ImageTexture
var ground_normal_tex: ImageTexture
var ground_lie_tex: ImageTexture      # the broad slope, for what grows where


func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := SIZE / RES
	# The same colours and normals go into two textures as well as the vertices.
	# Interpolated across a triangle, a 4 m cell on a sharp bank shades in facets
	# that crease along its diagonal; sampled bilinearly per pixel they do not
	# care how the cell was split.
	var cimg := Image.create_empty(RES + 1, RES + 1, false, Image.FORMAT_RGBA8)
	var nimg := Image.create_empty(RES + 1, RES + 1, false, Image.FORMAT_RGBAF)
	# What sort of ground it is (sand, grass, bare loess) goes by the slope,
	# and is decided on a broad slope, not the sharp one the light uses. The
	# carve leaves the banks as flat ramps a cell wide, and a threshold on
	# their slope cut the sand into stair-stepped patches along the cells.
	var mimg := Image.create_empty(RES + 1, RES + 1, false, Image.FORMAT_RGF)
	for j in RES + 1:
		for i in RES + 1:
			var x := i * step
			var z := j * step
			var h := _heights[j * (RES + 1) + i]
			var n := normal_at(x, z)
			var broad := normal_at(x, z, 6.0)
			var col := _color_at(x, z, h, broad)
			cimg.set_pixel(i, j, col)
			mimg.set_pixel(i, j, Color(broad.x, broad.z, 0.0))
			nimg.set_pixel(i, j, Color(n.x, n.y, n.z, h))   # and the height, in alpha
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(Vector3(x, h, z))
	ground_color_tex = ImageTexture.create_from_image(cimg)
	ground_normal_tex = ImageTexture.create_from_image(nimg)
	ground_lie_tex = ImageTexture.create_from_image(mimg)
	for j in RES:
		for i in RES:
			var a := j * (RES + 1) + i
			var b := a + 1
			var c := a + RES + 1
			var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	return st.commit()


var _skirt_noise: FastNoiseLite


func skirt_height(x: float, z: float) -> float:
	## The country beyond the playable kilometre: edge heights carried outward,
	## rising into hazy hills with distance. Inside the map this is height_at.
	if _skirt_noise == null:
		_skirt_noise = FastNoiseLite.new()
		_skirt_noise.seed = 404
		_skirt_noise.frequency = 1.0 / 700.0
	var cx := clampf(x, 0.0, SIZE)
	var cz := clampf(z, 0.0, SIZE)
	var out := Vector2(x - cx, z - cz).length()
	var h := height_at(cx, cz)
	h = lerpf(h, 12.0 + _skirt_noise.get_noise_2d(x, z) * 45.0 + out * 0.012, smoothstep(0.0, 900.0, out))
	var tall := float(region.data.get("mountains", 0.0)) if region != null else 0.0
	if tall > 0.0:
		# Ranges standing one behind another, ridged, with gaps between them.
		var ridge := 1.0 - absf(_skirt_noise.get_noise_2d(x * 0.9 + 900.0, z * 0.9))
		var spur := 1.0 - absf(_skirt_noise.get_noise_2d(x * 3.1, z * 3.1 + 300.0))
		h += tall * (pow(ridge, 3.0) * 0.72 + pow(spur, 2.0) * 0.28) * smoothstep(250.0, 1500.0, out)
	if region != null and region.data.has("ocean") and out > 0.0:
		# The sea goes on being the sea.
		var sea := smoothstep(300.0, 120.0, x)
		h = lerpf(h, minf(h, -7.0), sea * smoothstep(0.0, 50.0, out + maxf(0.0, -x)))
		if sea >= 1.0 and out > 60.0:
			h = -7.0
	if out > 0.0 and out < 1.0:
		h -= 0.4  # meet the playable edge just below it
	return h


func _build_distant_hills(mat: Material) -> MeshInstance3D:
	## Built from skirt_height() on a coarse grid.
	var noise := _skirt_noise if _skirt_noise != null else FastNoiseLite.new()
	noise.seed = 404
	noise.frequency = 1.0 / 700.0
	_skirt_noise = noise
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 64.0 if region == null or not region.data.has("mountains") else 32.0
	var lo := -2048.0
	var n := int((SIZE - 2.0 * lo) / step) + 1
	var verts: Array[Vector3] = []
	for j in n:
		for i in n:
			var x := lo + i * step
			var z := lo + j * step
			verts.append(Vector3(x, skirt_height(x, z), z))
	for j in n:
		for i in n:
			var v := verts[j * n + i]
			var e := verts[j * n + mini(i + 1, n - 1)] - verts[j * n + maxi(i - 1, 0)]
			var f := verts[mini(j + 1, n - 1) * n + i] - verts[maxi(j - 1, 0) * n + i]
			var nor := f.cross(e).normalized()
			if nor.y < 0.0:
				nor = -nor
			var slope := 1.0 - nor.y
			var c := Color(0.60, 0.56, 0.32).lerp(Color(0.42, 0.48, 0.26), noise.get_noise_2d(v.x * 3.0, v.z * 3.0) * 0.5 + 0.5)
			c = c.lerp(Color(0.62, 0.50, 0.33, 0.0), clampf(slope * 3.0, 0.0, 1.0))
			var tall := float(region.data.get("mountains", 0.0)) if region != null else 0.0
			if tall > 0.0:
				var snow_from := float(look().get("snow_from", 0.66))
				# Pines up the flanks, then rock, then last winter's snow.
				var up := v.y / tall + noise.get_noise_2d(v.x * 6.0, v.z * 6.0) * 0.12
				if not look().has("bald_hills"):
					c = c.lerp(Color(0.17, 0.23, 0.17, 0.0), smoothstep(0.20, 0.38, up))
				c = c.lerp(Color(0.43, 0.40, 0.38, 0.0), smoothstep(snow_from - 0.16, snow_from - 0.04, up))
				c = c.lerp(Color(0.90, 0.92, 0.95, 0.0), smoothstep(snow_from, snow_from + 0.12, up))
			st.set_color(c)
			st.set_normal(nor)
			st.add_vertex(v)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var inside := verts[a].x >= 0.0 and verts[a].x + step <= SIZE and verts[a].z >= 0.0 and verts[a].z + step <= SIZE
			if inside:
				continue
			st.add_index(a); st.add_index(a + 1); st.add_index(a + n)
			st.add_index(a + 1); st.add_index(a + n + 1); st.add_index(a + n)
	var mi := MeshInstance3D.new()
	mi.name = "DistantHills"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_water() -> MeshInstance3D:
	## See water.gd: a ring grid centred on the camera, not a plane over the map.
	return Water.build(self)


func look() -> Dictionary:
	## What makes this country look like itself and no other (the Region's "look").
	return region.data.get("look", {}) if region != null else {}


const LOOK := {"gold": [0.72, 0.62, 0.30], "green": [0.40, 0.52, 0.22], "low": [0.30, 0.46, 0.20], "species": 1.0, "cover": 1.0,
	"soil": [0.0, 0.0, 0.0, 0.0], "leaves": [0.0, 0.0, 0.0, 0.0]}


func wear() -> void:
	## Dress the grass, the bare ground and the leaves as the Region's look says.
	var l := LOOK.merged(look(), true)
	for k in ["gold", "green", "low"]:
		RenderingServer.global_shader_parameter_set("grass_" + k, _linear(l[k]))
	RenderingServer.global_shader_parameter_set("grass_species", float(l["species"]))
	RenderingServer.global_shader_parameter_set("grass_cover", float(l["cover"]))
	for k in ["soil", "leaves"]:
		var c := _linear(l[k])
		RenderingServer.global_shader_parameter_set("soil" if k == "soil" else "leaf_turn", Vector4(c.x, c.y, c.z, float(l[k][3])))


static func _linear(c: Array) -> Vector3:
	var lin := Color(float(c[0]), float(c[1]), float(c[2])).srgb_to_linear()
	return Vector3(lin.r, lin.g, lin.b)


func damp() -> float:
	## How far the Region's grass is green and wet and not cured to straw ("damp").
	return float(region.data.get("damp", 0.0)) if region != null else 0.0
