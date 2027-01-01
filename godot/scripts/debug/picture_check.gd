extends Node
## What each picture setting costs, and what it looks like:
##   godot --audio-driver Dummy --path . --resolution 1920x1080 -- --picture-check=DIR --region=weippe


func begin(main: Node, dir: String) -> void:
	var picture: Picture = main.get_node("Picture")
	var view := get_viewport().get_viewport_rid()
	await get_tree().create_timer(3.0).timeout
	RenderingServer.viewport_set_measure_render_time(view, true)
	for level in [3, 2, 1, 0]:
		picture.apply(level)
		RenderingServer.viewport_set_measure_render_time(view, true)
		await get_tree().create_timer(1.0).timeout
		print("picture-check: %-6s %.2f ms" % [Picture.NAMES[level], await _measure(picture)])
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, Picture.NAMES[level]])
	get_tree().quit()


func _measure(picture: Picture) -> float:
	var sum := 0.0
	for i in 60:
		await get_tree().process_frame
		sum += picture.cost()
	return sum / 60.0
