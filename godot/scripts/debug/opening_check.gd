extends Node
## Photographs the title's camp and every shot of the Opening:
##   godot --path . -- --opening-check=DIR


func begin(main: Node, dir: String) -> void:
	var n := 0
	for id in ["title", "opening"]:
		main._play(id)
		var c: Cutscene = main.cutscene
		var shots: Array = c.def["shots"]
		for i in shots.size() - 1:
			var a := float(shots[i]["at"])
			var b := float(shots[i + 1]["at"])
			for part in ([0.3, 0.75] if shots[i].get("map", false) or shots[i].has("lurch") else [0.6]):
				c.t = lerpf(a, b, part)
				await get_tree().create_timer(0.7).timeout
				get_viewport().get_texture().get_image().save_png("%s/%02d_%s_%d.png" % [dir, n, id, i])
				n += 1
	main.cutscene.t = 83.1
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png("%s/%02d_handed_over.png" % [dir, n])
	print("opening-check: %d pictures; he can walk: %s" % [n + 1, main.leader.input_enabled])
	get_tree().quit()
