extends SceneTree
## Five of the Corps at a run, close to, from four sides: how cloth and hair sit
## when a man moves. godot --path . --resolution 1600x900 -s tools/figures_running.gd -- DIR [key,key,...] [speed]

var _all: Array[CorpsFigure] = []
var _speed := 4.6


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var keys := (args[1] if args.size() > 1 else "lewis,clark,york,drouillard,colter").split(",")
	if args.size() > 2:
		_speed = float(args[2])
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.66, 0.71, 0.76)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.78, 0.83, 0.92)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 32, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var cam := Camera3D.new()
	cam.fov = 30
	root.add_child(cam)
	for i in keys.size():
		var f := CorpsFigure.new()
		f.setup(keys[i], "", Color(0.35, 0.33, 0.30).lerp(Color(0.24, 0.32, 0.40), i * 0.25), i % 2 == 0 and CorpsFigure.OUTFITS.has(keys[i]) and not keys[i] in CorpsFigure.NATIONS)
		f.position = Vector3((i - (keys.size() - 1) * 0.5) * 1.0, 0.02, 0)
		root.add_child(f)
		_all.append(f)
	physics_frame.connect(func(): for f in _all: f.apply_locomotion(Vector3.FORWARD * _speed, 1.0 / 60.0))
	for k in 100:
		await physics_frame
	for v in 4:
		for k in 17:
			await physics_frame
		for f in _all:
			f.process_mode = Node.PROCESS_MODE_DISABLED
		var mid := Vector3(0, 1.08, _all[0].position.z)
		var from: Vector3 = [Vector3(1.0, 0.25, -6.2), Vector3(4.4, 0.35, -4.4), Vector3(-4.4, 0.5, 4.4), Vector3(0.4, 0.7, 6.2)][v]
		cam.look_at_from_position(mid + from, mid)
		for k in 4:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/%d.png" % [args[0], v])
		for f in _all:
			f.process_mode = Node.PROCESS_MODE_INHERIT
	quit()
