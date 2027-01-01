extends SceneTree
## Renders dressed Corps figures against a plain sky, standing and walking,
## plus a sheet of their faces, for judging the clothes (Clothes, outfit.gdshader).
## Usage: godot --path . --resolution 1600x900 -s tools/figures_lineup.gd -- <out_dir>
func _init() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var keys := ["lewis", "clark", "york", "pvt", "oto_1"]
	var cols := [Color(0.13,0.17,0.3), Color(0.3,0.35,0.5), Color(0.3,0.3,0.25), Color(0.45,0.38,0.26), Color(0.4,0.3,0.2)]
	for i in keys.size():
		var f := CorpsFigure.new()
		f.setup(keys[i], keys[i], cols[i], i != 4)
		f.position = Vector3(i * 1.0 - 2.0, 0, 0)
		root.add_child(f)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.7,0.8,0.95)
	env.environment.ambient_light_color = Color(1,1,1); env.environment.ambient_light_energy = 0.5
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 20, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 40; cam.look_at_from_position(Vector3(0, 1.2, 5.2), Vector3(0, 0.95, 0)); root.add_child(cam)
	await process_frame
	for i in keys.size():
		(root.get_child(i) as CorpsFigure).model.rotation.y = PI + PI + (0.5 if i % 2 == 0 else -0.4)
	var walk := ["", "Walk", "", "Walk", ""]
	for i in keys.size():
		if walk[i] != "": (root.get_child(i) as CorpsFigure).play(walk[i])
	for f in 30: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/figures.png")
	# Each face from the front and three-quarters, hats and all.
	cam.fov = 16
	var sheet := Image.create(1600, 1280, false, Image.FORMAT_RGB8)
	for i in keys.size():
		var f := root.get_child(i) as CorpsFigure
		for other in keys.size(): (root.get_child(other) as CorpsFigure).visible = other == i
		f.play("Idle", 0.0)
		f.model.rotation.y = 0.0
		var skeleton: Skeleton3D = f.model.find_children("*", "Skeleton3D", true, false)[0]
		for v in 4:
			for k in 4: await process_frame
			var head: Vector3 = (skeleton.find_child("Head", true, false) as Node3D).global_position + Vector3(0, 0.10, 0)
			var way := (f.model.find_child("Head", true, false) as Node3D).global_basis.z.rotated(Vector3.UP, [0.0, 0.7, 1.57, 2.7][v])
			cam.look_at_from_position(head + way * 1.35, head)
			for k in 2: await process_frame
			var img := get_root().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var h := img.get_height()
			var cut := img.get_region(Rect2i((img.get_width() - h) / 2, 0, h, h))
			cut.resize(320, 320, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(cut, Rect2i(0, 0, 320, 320), Vector2i(i * 320, v * 320))
	sheet.save_png(OS.get_cmdline_user_args()[0] + "/faces.png")
	# A dozen of the men bareheaded in two rows, to see that no two share a skull.
	for i in keys.size(): (root.get_child(i) as CorpsFigure).visible = false
	var men := ["lewis", "clark", "york", "drouillard", "ordway", "windsor", "werner", "hall", "potts", "thompson", "newman", "willard"]
	for i in men.size():
		var head := MeshInstance3D.new()
		head.mesh = Faces.build(men[i])
		var kit: Dictionary = CorpsFigure.OUTFITS.get(men[i], {})
		head.material_override = Faces.material(kit.get("skin", Color(0.82, 0.63, 0.51)), kit.get("hair", Color(0.28, 0.19, 0.12)), men[i])
		head.position = Vector3((i % 6) * 0.26 - 0.65, 0.16 if i < 6 else -0.20, 0)
		root.add_child(head)
	cam.look_at_from_position(Vector3(0, 0.08, 3.3), Vector3(0, 0.08, 0))
	for k in 4: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/heads.png")
	# The Oto and the Yankton, before and behind.
	for c in root.get_children():
		if c is MeshInstance3D or c is CorpsFigure: c.queue_free()
	var both: Array[CorpsFigure] = []
	for i in 8:
		var f := CorpsFigure.new()
		f.setup("%s_%d" % ["oto" if i < 4 else "yankton", [0, 1, 4, 3, 0, 1, 2, 3][i]], "", Color(0.4, 0.3, 0.2), false)
		f.position = Vector3(i * 0.92 - 3.22, 0, 0)
		root.add_child(f)
		both.append(f)
	cam.fov = 34
	cam.look_at_from_position(Vector3(0, 1.1, 7.0), Vector3(0, 0.92, 0))
	for v in 2:
		for i in 8:
			both[i].model.rotation.y = (0.35 if i % 2 else -0.3) + (PI if v else 0.0)
			if i % 4 == 3: both[i].play("Walk")
		for k in 20: await process_frame
		get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/nations_%s.png" % ["front", "back"][v])
	# One of the Yankton with a claw necklace, close to.
	for v in 2:
		for i in 8:
			if v == 0:
				both[i].queue_free()
				both[i] = CorpsFigure.new()
				both[i].setup("teton_%d" % i, "", Color.WHITE, false)
				both[i].position = Vector3(i * 0.92 - 3.22, 0, 0)
				root.add_child(both[i])
				if i % 4 == 3: both[i].play("Walk")
			both[i].model.rotation.y = (0.35 if i % 2 else -0.3) + (PI if v else 0.0)
		for k in 20: await process_frame
		get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/teton_%s.png" % ["front", "back"][v])
	for f in both: f.queue_free()
	for n in 40:
		var f := CorpsFigure.new()
		f.setup("yankton_%d" % n, "", Color.WHITE, false)
		if not f._outfit()["claws"]:
			f.free()
			continue
		root.add_child(f)
		f.model.rotation.y = 0.35
		break
	cam.look_at_from_position(Vector3(0, 1.5, 2.0), Vector3(0, 1.42, 0))
	for k in 20: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/claws.png")
	# And two of the Teton, one of the camp's officers and one with a feather.
	for c in root.get_children():
		if c is CorpsFigure: c.queue_free()
	for want in 3:
		for n in 60:
			var f := CorpsFigure.new()
			f.setup("teton_%d" % n, "", Color.WHITE, false)
			if [f._outfit()["soldier"], f._outfit()["polecat"], int(f._outfit()["feathers"]) > 0 and f._cut() == "robe"][want] and n > 3:
				f.position.x = want * 0.85 - 0.85
				root.add_child(f)
				f.model.rotation.y = [0.5, 0.0, 2.6][want]
				break
			f.free()
	cam.look_at_from_position(Vector3(0, 1.45, 3.0), Vector3(0, 1.36, 0))
	for k in 20: await process_frame
	get_root().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/teton_close.png")
	quit()
