extends Node
## Plays the title, a save and a return, and photographs each:
##   godot --path . -- --title --title-check=DIR
## Writes to a save of its own, never the player's.

static var round := 0
static var left_at := {}

var main: Node
var dir := ""


func begin(p_main: Node, p_dir: String) -> void:
	main = p_main
	dir = p_dir
	process_mode = Node.PROCESS_MODE_ALWAYS
	round += 1
	_go.call_deferred()


func _go() -> void:
	await _wait(2.5)
	if round == 1:
		_shot("1_title")
		_press("Begin the expedition")
		await _wait(1.0)
		main.cutscene.skip()
		await _wait(2.0)
		print("title-check: saved on arrival: ", not SaveGame.read().is_empty())
		for s in main.scenarios:   # a clear morning to walk about in
			main.state.flags["scenario:" + s.id] = true
		main.scenario = null
		main.scenario_prompt.visible = false
		main.leader.global_position += Vector3(14, 1, -9)
		main.state.advance_minutes(185)
		main.stores.take("whiskey", 11)
		await _wait(1.5)
		_esc()
		await _wait(0.6)
		_shot("2_stopped")
		SaveGame.settings = "user://title_check.cfg"
		_press("Settings")
		await _wait(0.3)
		_press("Picture")
		await _wait(1.0)
		_shot("2_settings")
		_press("Back")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.settings))
		await _wait(0.3)
		_press("Save")
		await _wait(0.3)
		left_at = {"clock": main.state.clock_str(), "x": roundi(main.leader.global_position.x), "z": roundi(main.leader.global_position.z), "whiskey": main.stores.find("whiskey")["qty"]}
		_press("Start again from the beginning")
		await _wait(0.3)
		_shot("3_sure")
		_press("Begin again")
		TitleMenu.passed = false   # as if the game had been closed
		return
	if round == 2:
		_shot("4_title_again")
		var kept := str(SaveGame.read())
		_esc()
		await _wait(0.4)
		main._save()   # what closing the window does
		print("title-check: Esc opens nothing over the title: ", main.find_children("*", "TitleMenu", true, false).size() == 1)
		print("title-check: closing at the title keeps the save: ", str(SaveGame.read()) == kept)
		_press("Go on: ")
		return
	await _wait(1.0)
	_shot("5_back")
	print("title-check: left ", left_at)
	print("title-check: back ", {"clock": main.state.clock_str(), "x": roundi(main.leader.global_position.x), "z": roundi(main.leader.global_position.z), "whiskey": main.stores.find("whiskey")["qty"]})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true).timeout


func _esc() -> void:
	var e := InputEventAction.new()
	e.action = "menu"
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = "menu"
	Input.parse_input_event(up)


func _press(label: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(label) and b.is_visible_in_tree():
			(b as Button).pressed.emit()
			return
	print("title-check: NO BUTTON ", label)


func _shot(what: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, what])
