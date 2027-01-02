class_name Fiddle
extends Node3D
## Cruzatte's fiddle (tools/build_fiddle.py): at the fire of an evening, and
## wherever a Scenario or a Cutscene calls for it ("music" on a node or a shot list).

const LOUD := -11.0
const QUIET := -50.0
const EVENING := [19.25, 22.5]

var main: Node
var tune := ""            # what a scene has asked for, while it asks
var _scene: AudioStreamPlayer
var _fire: AudioStreamPlayer3D
var _want := LOUD
var _rest := 12.0         # seconds until he takes it up again
var _turn := 0


func build(p_main: Node) -> void:
	name = "Fiddle"
	main = p_main
	_scene = AudioStreamPlayer.new()
	add_child(_scene)
	_fire = AudioStreamPlayer3D.new()
	_fire.unit_size = 9.0
	_fire.max_distance = 220.0
	_fire.volume_db = -5.0
	_fire.attenuation_filter_cutoff_hz = 4200.0
	add_child(_fire)
	if main.terrain.points.has("camp"):
		_fire.position = (main.get_node("Camp").fiddler.global_position if main.has_node("Camp") else main.terrain.points["camp"]) + Vector3(0, 1.0, 0)
	_scene.finished.connect(func(): tune = "")


func ask(called: String, loud := LOUD) -> void:
	## Play this through, for a scene; asked again for the same tune, he goes on with it.
	if called == tune:
		return
	tune = called
	_want = loud
	if called != "":
		_fire.stop()
		_scene.stream = Sounds.sound(called)
		_scene.volume_db = loud
		_scene.play()


func leave_off() -> void:
	tune = ""


func has_an_evening(hour: float) -> bool:
	return hour >= EVENING[0] and hour < EVENING[1] and (main.terrain.region.has_feature("fort") or main.sky.storm < 0.25 and main.has_node("Camp")) \
			and str(main.the_corps.man("cruzatte").get("status", "")) == "present" and main.scenario == null


func _process(delta: float) -> void:
	if tune == "" and _scene.playing:   # he lets it die away
		_scene.volume_db = move_toward(_scene.volume_db, QUIET, delta * 14.0)
		if _scene.volume_db <= QUIET:
			_scene.stop()
	if main.has_node("Camp"):
		var him: CorpsFigure = main.get_node("Camp").fiddler
		him.visible = has_an_evening(main.state.minute_of_day / 60.0) or _fire.playing
		if him.gait:
			him.gait.playing = _fire.playing and _fire.volume_db > -20.0
	var at_it: bool = tune == "" and not _scene.playing and has_an_evening(main.state.minute_of_day / 60.0)
	if not at_it:
		if _fire.playing:
			_fire.volume_db = move_toward(_fire.volume_db, QUIET, delta * 14.0)
			if _fire.volume_db <= QUIET:
				_fire.stop()
		return
	if _fire.playing:
		return
	_rest -= delta
	if _rest <= 0.0:
		_rest = 35.0
		_fire.stream = Sounds.sound("fiddle_air" if _turn % 2 else "fiddle_reel")
		_fire.volume_db = -5.0
		_turn += 1
		_fire.play()


func _exit_tree() -> void:
	_scene.stop()
	_fire.stop()
	_scene.stream = null
	_fire.stream = null
