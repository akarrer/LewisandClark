extends SceneTree
## Large pictures of one figure in the poses the game uses, for judging the
## clothes, hands and shoes up close, front and back.
## Usage: godot --path . --resolution 1200x900 -s tools/figures_closeup.gd -- <out_dir> <key> [hat 0/1]

const POSES := ["Idle", "Walk", "Sitting_Idle", "Fixing_Kneeling", "Idle_Talking", "Interact"]
const CELL := Vector2i(420, 560)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.68, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.45
	env.environment.ssao_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 40, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.41, 0.31)
	floor_.material_override = mat
	root.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 24
	root.add_child(cam)
	var f := CorpsFigure.new()
	f.setup(args[1], args[1], Color(0.40, 0.36, 0.28), args.size() < 3 or args[2] == "1")
	root.add_child(f)
	f.model.rotation.y = 0.0
	var sheet := Image.create(CELL.x * POSES.size(), CELL.y * 2, false, Image.FORMAT_RGB8)
	for i in POSES.size():
		f.play(POSES[i], 0.0)
		f.anim.seek(f.anim.current_animation_length * 0.45, true)
		f.anim.speed_scale = 0.0
		for v in 2:
			var way := Vector3(0, 0, 1).rotated(Vector3.UP, 0.55 if v == 0 else 2.6)
			var tall := 0.72 if POSES[i].begins_with("Sit") or POSES[i].begins_with("Fix") else 0.95
			cam.look_at_from_position(Vector3(0, tall + 0.25, 0) + way * 4.9, Vector3(0, tall, 0))
			for k in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := get_root().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var w := img.get_height() * CELL.x / CELL.y
			var cut := img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, img.get_height()))
			cut.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(cut, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * i, CELL.y * v))
	sheet.save_jpg("%s/close_%s.jpg" % [args[0], args[1]], 0.92)
	quit()
