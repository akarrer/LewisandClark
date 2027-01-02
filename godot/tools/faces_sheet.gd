extends SceneTree
## Heads side by side, bare headed and three-quarter on, to judge the faces:
##   godot --path . --resolution 1200x900 -s tools/faces_sheet.gd -- OUT.png key [key ...]

const CELL := 300


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var keys := args.slice(1)
	var room := Node3D.new()
	get_root().add_child(room)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.68, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.5
	env.environment.ssao_enabled = true
	room.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 42, 0)
	sun.shadow_enabled = true
	room.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 20
	room.add_child(cam)
	var across := 6
	var sheet := Image.create(CELL * across, CELL * ceili(float(keys.size()) / across), false, Image.FORMAT_RGB8)
	for i in keys.size():
		var f := CorpsFigure.new()
		f.setup(keys[i], keys[i], Color(0.40, 0.36, 0.28), false)
		room.add_child(f)
		f.model.rotation.y = 0.0
		f.play("Idle", 0.0)
		f.anim.seek(0.4, true)
		f.anim.speed_scale = 0.0
		await process_frame
		var skel: Skeleton3D = f.find_children("*", "Skeleton3D", true, false)[0]
		var bone := skel.find_bone("DEF-head")
		var at := (skel.global_transform * skel.get_bone_global_pose(bone)).origin + Vector3(0, 0.13, 0)
		cam.look_at_from_position(at + Vector3(0, 0.02, 1.25).rotated(Vector3.UP, 0.45 if i % 2 == 0 else -0.15), at)
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := get_root().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var h := img.get_height()
		img = img.get_region(Rect2i((img.get_width() - h) / 2, 0, h, h))
		img.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, CELL, CELL), Vector2i(i % across * CELL, i / across * CELL))
		f.queue_free()
	sheet.save_png(args[0])
	quit()
