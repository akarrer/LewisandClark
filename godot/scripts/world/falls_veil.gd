class_name FallsVeil
extends Node3D
## The spray standing over a fall. From far off it is all there is to see: a
## white column over the plain, and a noise. It parts for whoever comes near
## ("seen"), and after that it only drifts.

const SHEETS := 17
const COLUMN := 14

var seen := false
var bow := 0.0             # how much of a rainbow; only ever a trace, and only when it is spoken of
var parted := 0.0          # 0 the fall is hidden, 1 it is not
var _sheets: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _boil: Array[MeshInstance3D] = []
var _column: Array[MeshInstance3D] = []   # what is seen of it from miles off
var _bow: MeshInstance3D
var _t := 0.0


func build(at: Vector3, drop: float, wide: float) -> void:
	name = "FallsVeil"
	position = at
	for i in SHEETS:
		var k := i / (SHEETS - 1.0) - 0.5
		_sheets.append(_puff(Vector3(8.0 + 5.0 * (i % 4), drop * (0.30 + 0.38 * (i % 2)), k * wide * 1.1), drop * 2.5))
	# Where it strikes: a boil along the whole foot that never clears.
	for i in 12:
		_boil.append(_puff(Vector3(9.0 + 4.0 * (i % 2), 1.5 + (i % 3), (i / 11.0 - 0.5) * wide * 0.94), drop * (0.55 + 0.12 * (i % 3))))
	for i in 5:
		_smoke.append(_puff(Vector3(4.0 + 3.0 * i, drop * (1.0 + 0.38 * i), (i % 3 - 1) * 9.0), drop * (1.3 + 0.3 * i)))
	for i in COLUMN:
		var up := i / (COLUMN - 1.0)
		_column.append(_puff(Vector3(6.0 + 10.0 * up, drop * (0.5 + 4.6 * pow(up, 1.15)), 3.0 * sin(i * 2.4) + 26.0 * up * up), drop * (1.25 + 1.7 * up)))
	_bow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(drop * 2.5, drop * 1.25)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/rainbow.gdshader")
	q.material = m
	_bow.mesh = q
	_bow.position = Vector3(17.0, drop * 0.50, wide * 0.10)
	_bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bow)


static var _made: Array[Texture2D] = []


static func _soft(which: int) -> Texture2D:
	## A torn piece of spray: lit and shaded through its body, ragged at the
	## edge, and nothing at all by the time it reaches the edge of its square.
	if _made.is_empty():
		for v in 4:
			var noise := FastNoiseLite.new()
			noise.seed = 71 + v
			noise.frequency = 0.017
			noise.fractal_octaves = 4
			var im := Image.create(192, 192, false, Image.FORMAT_RGBA8)
			for y in 192:
				for x in 192:
					var r := Vector2(x - 95.5, y - 95.5).length() / 96.0
					var k := noise.get_noise_2d(x, y) * 1.5
					var lit := noise.get_noise_2d(x - 9.0, y + 14.0) * 1.5      # the sun is over the lip
					var a := (1.0 - smoothstep(0.30, 0.98, r)) * clampf(0.78 + k * 0.9 - r * 0.25, 0.0, 1.0)
					var c := clampf(0.90 + (k - lit) * 0.34 - 0.07 * (y / 192.0), 0.66, 1.0)
					im.set_pixel(x, y, Color(c, lerpf(c, 1.0, 0.10), lerpf(c, 1.0, 0.24), a))
			im.generate_mipmaps()
			_made.append(ImageTexture.create_from_image(im))
	return _made[which % 4]


func _puff(at: Vector3, size: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _soft(get_child_count() * 7 % 11)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 9.0
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 2.0
	m.distance_fade_max_distance = 22.0
	m.albedo_color = Color(0.93, 0.95, 0.97, 0.0)
	m.render_priority = 1   # the river above it is no nearer than it is
	q.material = m
	n.mesh = q
	n.position = at
	n.set_meta("home", at)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func part(how_far: float) -> void:
	parted = clampf(how_far, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	if seen:
		parted = move_toward(parted, 1.0, delta * 0.5)
	var closed := 1.0 - smoothstep(0.0, 1.0, parted)
	# Near by it is a wall of spray. From a long way off a wall is a white slab,
	# so there it thins, and what stands up over the plain is smoke.
	var cam := get_viewport().get_camera_3d()
	var far := smoothstep(90.0, 240.0, cam.global_position.distance_to(global_position)) if cam else 0.0
	for i in _column.size():
		var n := _column[i]
		var up := i / (COLUMN - 1.0)
		n.position = n.get_meta("home") + Vector3(0, 1.5 * sin(_t * 0.11 + i * 1.3), (1.0 + 5.0 * up) * sin(_t * 0.09 + i * 0.7))
		_tint(n, far * lerpf(0.34, 0.05, up) * lerpf(0.55, 1.0, closed))
	for i in _sheets.size():
		var n := _sheets[i]
		# It parts from the middle outward, and sinks as it goes.
		var mid := (SHEETS - 1) * 0.5
		var out := absf(i - mid) / mid
		var left := clampf(closed * 1.7 - (1.0 - out) * 0.7, 0.0, 1.0)
		var home: Vector3 = n.get_meta("home")
		n.position = home + Vector3(sin(_t * 0.31 + i * 1.7) * 2.0, sin(_t * 0.23 + i) * 1.5 - 5.0 * (1.0 - left), signf(i - mid) * 9.0 * (1.0 - left))
		_tint(n, left * lerpf(0.86, 0.16, far))
	for i in _smoke.size():
		var n := _smoke[i]
		n.position = n.get_meta("home") + Vector3(3.0 * sin(_t * 0.17 + i), 1.8 * sin(_t * 0.13 + i * 2.0), 0)
		_tint(n, lerpf(0.11, 0.62 - 0.08 * i, closed) * lerpf(1.0, 0.3, far))
	for i in _boil.size():
		var n := _boil[i]
		var beat := sin(_t * (0.9 + 0.13 * (i % 4)) + i * 2.1)
		n.position = n.get_meta("home") + Vector3(0.8 * beat, 1.1 * beat, 0)
		_tint(n, (0.50 + 0.10 * beat) * lerpf(1.0, 0.35, far))
	_bow.visible = bow > 0.005
	((_bow.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("strength", bow)


func _tint(n: MeshInstance3D, a: float) -> void:
	n.visible = a > 0.01
	((n.mesh as QuadMesh).material as StandardMaterial3D).albedo_color.a = a
