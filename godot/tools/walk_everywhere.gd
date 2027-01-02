extends SceneTree
## Walks the Leader to every named place in a Region on the real controls, and says
## what he could not get to. About a minute and a half; walls and lodges are not known
## to his route-finder, so look at a STUCK before believing it.
## Usage: godot --headless --path . -s tools/walk_everywhere.gd -- --region=great_falls
func _initialize():
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	await create_timer(1.0).timeout
	Engine.time_scale = 8.0; Engine.max_physics_steps_per_frame = 16
	var T = main.terrain; var l = main.leader; var id: String = T.region.id
	var left: Array = T.points.keys().filter(func(k): return not k.begins_with("mooring") and k != "start" and k != "whale")
	var began := Time.get_ticks_msec(); var bumps := 0; var ok := 0; var metres := 0.0; var out := ""
	Input.action_press("move_forward")
	while not left.is_empty():
		if Time.get_ticks_msec() - began > 88000: out += " TIME, not walked: %s" % [left]; break
		var p: Vector3 = l.global_position
		left.sort_custom(func(a, b): return T.points[a].distance_to(p) < T.points[b].distance_to(p))
		var k: String = left.pop_front()
		var way: Array = T.find_route(p, T.points[k])
		if way.is_empty(): out += " NO WAY to %s from (%d,%d);" % [k, p.x, p.z]; continue
		var failed := false
		for w in way:
			var best := 1e9; var ticks := 0; var tries := 0
			while true:
				await physics_frame
				if main.scenario != null: main.scenario = null
				if main.cutscene and main.cutscene.playing: main.cutscene.skip()
				l.input_enabled = true
				p = l.global_position
				var gap := Vector2(p.x - w.x, p.z - w.z).length()
				if gap < 2.5: break
				var aim: Vector3 = w
				if tries > 0 and ticks < 45:
					var side: Vector3 = (w - p).cross(Vector3.UP).normalized() * (1.0 if tries % 2 else -1.0)
					aim = p + side * 3.0 + (w - p).normalized() * (0.5 if tries < 3 else -1.5)
				l.look_toward(aim)
				ticks += 1
				if Time.get_ticks_msec() - began > 92000: failed = true; out += " (out of time)"; break
				if gap < best - 0.3: best = gap; ticks = mini(ticks, 46) if tries > 0 else 0
				if ticks > 110:
					tries += 1; ticks = 0; bumps += 1; best = 1e9
					if tries > 6: failed = true; break
			if failed: break
		if failed: out += " STUCK to %s at (%d,%.1f,%d);" % [k, p.x, p.y, p.z]; l.global_position = T.on_ground(T.points[k].x, T.points[k].z) + Vector3(0, 0.3, 0)
		else: ok += 1
	print("TOUR %s: %d reached, %d bumps, %d s.%s" % [id, ok, bumps, (Time.get_ticks_msec() - began) / 1000, out])
	quit()
