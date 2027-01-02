extends SceneTree
## What one Region looks like at eleven in the morning, from behind the Leader
## and from a little way up, to lay beside the others:
##   godot --path . --resolution 1280x720 -s tools/places.gd -- --region=ID --places-to=DIR


func _initialize() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--places-to="):
			dir = a.substr(12)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.5).timeout
	main.state.minute_of_day = 11 * 60
	main.sky.storm_today = false
	main.hud.visible = false
	main.scenario_prompt.visible = false
	main.leader.input_enabled = false
	await create_timer(1.5).timeout
	var id: String = main.terrain.region.id
	root.get_texture().get_image().save_png("%s/%s_eye.png" % [dir, id])
	var eye: Camera3D = main.leader.camera
	var up := Camera3D.new()
	main.add_child(up)
	up.far = eye.far
	up.fov = 60.0
	var back := eye.global_basis.z * Vector3(1, 0, 1)
	var at: Vector3 = main.leader.global_position
	up.look_at_from_position(at + back.normalized() * 22.0 + Vector3(0, 17, 0), at - back.normalized() * 60.0)
	up.current = true
	await create_timer(0.8).timeout
	root.get_texture().get_image().save_png("%s/%s_up.png" % [dir, id])
	quit()
