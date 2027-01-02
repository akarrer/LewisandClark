extends SceneTree
## Films a figure's movement and measures it, for judging gaits (CorpsFigure).
## Walks one man over flat ground, up and down a slope, and through a start,
## a turn and a stop; writes one strip of frames per trial and prints how far
## his planted foot slides, as a share of the ground he passes over meanwhile.
## Usage: godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/figures_motion.gd -- <out_dir> [key]

const COLS := 8
const MEASURE := 300   # frames, at 60 a second
const CELL := Vector2i(300, 400)
const TRIALS := [
	{"name": "walk", "speed": 1.6}, {"name": "brisk", "speed": 2.3}, {"name": "jog", "speed": 4.0},
	{"name": "sprint", "speed": 6.4}, {"name": "uphill", "speed": 1.6, "slope": 18.0},
	{"name": "downhill", "speed": 1.6, "slope": -18.0}, {"name": "jog_turn", "speed": 4.0, "turn": 1.0, "back": true},
	{"name": "rifle_walk", "speed": 1.6, "rifle": true}, {"name": "rifle_stand", "speed": 0.0, "rifle": true, "front": true},
	{"name": "sidehill_stand", "speed": 0.0, "slope": 16.0, "front": true, "across": true},
	{"name": "stop", "speed": 4.0, "then": 0.0, "every": 6}, {"name": "start", "speed": 0.0, "then": 4.0, "every": 5, "measure": 45},
	{"name": "walk_front", "speed": 1.6, "front": true}, {"name": "jog_front", "speed": 4.0, "front": true},
	{"name": "about_turn", "speed": 0.0, "face": 2.6, "front": true, "every": 8},
	{"name": "idle", "speed": 0.0, "front": true, "every": 75},
]


## Walks the figure from the physics tick, as the game does; the trial watches
## from the end of each drawn frame, so neither waits on the other.
class Driver extends Node:
	var f: CorpsFigure
	var heading := Vector3.FORWARD
	var speed := 0.0
	var turn := 0.0
	var rifle := false
	var face := Vector3.ZERO   # to turn toward where he stands

	func _physics_process(delta: float) -> void:
		heading = heading.rotated(Vector3.UP, turn * delta)
		f.apply_locomotion(heading * speed, delta)
		if face != Vector3.ZERO:
			f.turn_toward(face, delta, 3.0)
		if rifle:
			f.set_rifle_out(1.0, delta)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var key := args[1] if args.size() > 1 else "pvt"
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.78, 0.84)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26
	root.add_child(cam)
	for trial in TRIALS:
		if args.size() > 2 and trial["name"] != args[2]:
			continue
		await _trial(root, cam, trial, key, args[0])
	quit()


func _ground(root: Node3D, slope: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	mi.mesh = plane
	var sh := Shader.new()
	sh.code = "shader_type spatial; varying vec3 p; void vertex(){p=VERTEX;} void fragment(){vec2 g=floor(p.xz*4.0); ALBEDO=mix(vec3(0.42,0.38,0.27),vec3(0.50,0.46,0.34),mod(g.x+g.y,2.0)); ROUGHNESS=1.0; SPECULAR=0.1;}"
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	body.add_child(mi)
	body.rotation_degrees.x = slope
	root.add_child(body)
	return body


func _trial(root: Node3D, cam: Camera3D, trial: Dictionary, key: String, out: String) -> void:
	var ground := _ground(root, float(trial.get("slope", 0.0)))
	var f := CorpsFigure.new()
	f.setup(key, key, Color(0.45, 0.38, 0.26))
	root.add_child(f)
	f.global_position = Vector3(0, 0.05, 0)
	var skeleton: Skeleton3D = f.model.find_children("*", "Skeleton3D", true, false)[0]
	# Read through attachments: they see the pose as drawn, after Gait has had it.
	var marks: Array = []
	for b in ["DEF-foot.L", "DEF-toe.L", "DEF-foot.R", "DEF-toe.R"]:
		var mark := BoneAttachment3D.new()
		mark.bone_name = b
		skeleton.add_child(mark)
		marks.append(mark)
	var speed := float(trial["speed"])
	var driver := Driver.new()
	driver.f = f
	driver.speed = speed
	driver.rifle = trial.get("rifle", false)
	root.add_child(driver)
	if trial.get("across", false):
		f._face_dir = Vector3.RIGHT
		f.model.look_at(f.model.global_position - Vector3.RIGHT, Vector3.UP)
	var strip := Image.create(CELL.x * COLS, CELL.y, false, Image.FORMAT_RGB8)
	var every := int(trial.get("every", 5 if speed > 3.0 else 8))
	var last: Array = []
	var facing: Vector3 = f._face_dir
	var slid := 0.0
	var covered := 0.0
	var deepest := 0.0
	var warm := 90
	# The strip is a stride or so; the slide is taken over many, or the answer
	# turns on where in his stride the counting began.
	for tick in warm + maxi(every * COLS, int(trial.get("measure", MEASURE))):
		if tick == warm:
			driver.speed = float(trial.get("then", speed))
			if trial.has("face"):
				driver.face = Vector3.FORWARD.rotated(Vector3.UP, float(trial["face"]))
			driver.turn = float(trial.get("turn", 0.0)) * 2.0
		await RenderingServer.frame_post_draw
		var heading := driver.heading
		var side := heading.cross(Vector3.UP)
		var look := f.global_position + Vector3(0, 0.95, 0)
		var off := side * 5.4 + Vector3(0, 0.25, 0)
		if trial.get("front", false):
			off = (facing * 1.0 + facing.cross(Vector3.UP) * 0.5).normalized() * 5.4 + Vector3(0, 0.25, 0)
		elif trial.get("back", false):
			off = -heading * 5.4 + Vector3(0, 0.9, 0)
		cam.look_at_from_position(look + off, look)
		# Whichever heel or ball of the foot is on the ground should not move.
		var n := ground.global_basis.y
		var now: Array = []
		for i in 4:
			var at: Vector3 = marks[i].global_position
			now.append({"at": at, "clear": at.dot(n) - (0.104 if i % 2 == 0 else 0.015) * f.height})
		if tick >= warm:
			for i in 4:
				if absf(now[i]["clear"]) < 0.02 and absf(last[i]["clear"]) < 0.02:
					# Along the ground: a foot rolling from heel to ball is not sliding.
					slid += ((now[i]["at"] as Vector3) - (last[i]["at"] as Vector3)).slide(n).length()
					covered += f.velocity.length() / 60.0
					deepest = minf(deepest, now[i]["clear"])
		last = now
		if tick < warm:
			continue
		if (tick - warm) % every == 0 and (tick - warm) / every < COLS:
			var img := get_root().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var w := img.get_height() * CELL.x / CELL.y
			var cut := img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, img.get_height()))
			cut.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			strip.blit_rect(cut, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * ((tick - warm) / every), 0))
	strip.save_jpg("%s/%s.jpg" % [out, trial["name"]], 0.9)
	if speed > 0.0 and not trial.has("then"):
		print("%-15s slide %3.0f%% of ground passed while planted" % [trial["name"], 100.0 * slid / maxf(covered, 0.001)])
	else:
		print("%-15s slide %5.1f cm in all while planted" % [trial["name"], 100.0 * slid])
	driver.queue_free()
	f.queue_free()
	ground.queue_free()
	await process_frame
