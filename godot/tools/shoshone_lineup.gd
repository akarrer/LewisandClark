extends SceneTree
## The Shoshone of August 1805, and their horses. godot --path . --resolution 1600x900 -s tools/shoshone_lineup.gd -- DIR


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	CorpsFigure.winter = false
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.70)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.78, 0.9)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34
	root.add_child(cam)
	var out := OS.get_cmdline_user_args()[0]
	for i in 5:
		var h := Wildlife.horse(i, i % 2 == 0)
		h.position = Vector3(i * 2.1 - 4.2, 0, -3)
		h.rotation.y = 1.1
		root.add_child(h)
	cam.look_at_from_position(Vector3(0, 1.7, 9.0), Vector3(0, 0.9, -3))
	for k in 20: await process_frame
	get_root().get_texture().get_image().save_png("%s/horses.png" % out)
	var rows := {"shoshone": ["shoshone_0", "shoshone_1", "shoshone_2", "shoshone_3", "shoshone_4", "shoshone_5", "shoshone_woman_0", "shoshone_woman_1"]}
	for name in rows:
		var all: Array[CorpsFigure] = []
		for i in 8:
			var f := CorpsFigure.new()
			var k: String = rows[name][i]
			f.setup(k, "", Color(0.35, 0.33, 0.30), false)
			f.position = Vector3(i * 0.92 - 3.22, 0, 0)
			root.add_child(f)
			all.append(f)
		for v in 2:
			cam.look_at_from_position(Vector3(0, 1.1, 7.0), Vector3(0, 0.92, 0))
			for i in 8:
				all[i].model.rotation.y = (0.35 if i % 2 else -0.3) + (PI if v else 0.0)
				if i % 4 == 2: all[i].play("Walk")
			for k in 20: await process_frame
			get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [out, name, ["front", "back"][v]])
		for i in 8:
			all[i].model.rotation.y = 0.2
			all[i].position.x = i * 0.62 - 2.17
		cam.look_at_from_position(Vector3(0, 1.62, 4.2), Vector3(0, 1.45, 0))
		for k in 20: await process_frame
		get_root().get_texture().get_image().save_png("%s/%s_close.png" % [out, name])
		for f in all: f.queue_free()
		await process_frame
	quit()
