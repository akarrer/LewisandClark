class_name Sounds
extends Node
## What the country sounds like. Every sound is made by tools/build_sounds.py.
## The steady ones are always playing and only their loudness moves, so none of
## them starts or stops with a click.

const DIR := "res://audio/"
const QUIET := -60.0
## How loud each steady sound is at its loudest, in decibels.
const FULL := {"falls": -3.0, "river": -13.0, "surf": -6.0, "wind": -17.0, "rain": -9.0, "crickets": -23.0}

static var _kept := {}

var terrain: Terrain
var sky: SkyAndWeather
var leader: Leader
var _steady := {}
var _foot: AudioStreamPlayer
var _walked := 0.0
var _flashed := false
var _ocean := false
var _fall_z := 0.0
var _rng := RandomNumberGenerator.new()


static func sound(called: String, loops := false) -> AudioStream:
	if not _kept.has(called):
		var s := load(DIR + called + ".wav") as AudioStreamWAV
		if s != null and loops:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_kept[called] = s
	return _kept[called]


static func at(parent: Node, place: Vector3, called: String, loud := 0.0) -> void:
	## Once, from there, and then gone.
	var p := AudioStreamPlayer3D.new()
	p.stream = sound(called)
	p.volume_db = loud
	p.unit_size = 14.0
	p.max_distance = 900.0
	p.pitch_scale = randf_range(0.93, 1.07)
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = place
	p.play()


func build(p_terrain: Terrain, p_sky: SkyAndWeather, p_leader: Leader) -> void:
	name = "Sounds"
	terrain = p_terrain
	sky = p_sky
	leader = p_leader
	_ocean = terrain.region.data.has("ocean")
	if terrain.meta.has("falls"):
		var least := INF
		for z in range(0, int(Terrain.SIZE), 4):
			var d := terrain.flow_distance(float(terrain.meta["falls"]["x"]), z)
			if d < least:
				least = d
				_fall_z = z
	for called in FULL:
		var p := AudioStreamPlayer.new()
		p.stream = sound(called, true)
		p.volume_db = QUIET
		add_child(p)
		_steady[called] = p
	_foot = AudioStreamPlayer.new()
	_foot.volume_db = -17.0
	add_child(_foot)


func _ready() -> void:
	# Not in build(): a player outside the tree will not play, and says nothing.
	for p: AudioStreamPlayer in _steady.values():
		p.play(_rng.randf() * 6.0)


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _steady.values():
		p.stop()
		p.stream = null
	_kept.clear()


func levels() -> Dictionary:
	## How much of each there is where he stands, 0 to 1.
	var p := leader.global_position
	var off := maxf(0.0, terrain.river_distance(p.x, p.z) - terrain.river_half_width())
	var sea := 0.0
	if _ocean:
		sea = clampf(1.0 - (p.x - 250.0) / 420.0, 0.0, 1.0)
	var frozen := terrain.frozen()
	var summer := sky.month_now in [6, 7, 8, 9] and not sky.winter
	# A fall is heard long before it is seen, and close to it there is nothing else.
	var roar := 0.0
	if terrain.meta.has("falls"):
		var from := Vector2(p.x - float(terrain.meta["falls"]["x"]) - 8.0, p.z - _fall_z).length()
		roar = clampf(1.15 * exp(-maxf(from - 25.0, 0.0) / 105.0), 0.03, 1.0)
	return {
		"falls": roar,
		"river": 0.0 if frozen else exp(-off / 38.0) * (1.0 - sea) * (1.0 - 0.8 * roar),
		"surf": sea * sea,
		"wind": clampf(0.35 + 0.02 * (p.y - 2.0) + sky.storm * 0.7 + (0.25 if sky.winter else 0.0), 0.0, 1.0),
		"rain": 0.0 if sky.winter else clampf(sky.storm * 1.2 - 0.2, 0.0, 1.0),
		"crickets": sky.night_amount * (1.0 - sky.storm) if summer else 0.0,
	}


var _said := 0.0


func _process(delta: float) -> void:
	if "--hear" in OS.get_cmdline_user_args():   # what a microphone would say, for whoever cannot listen
		_said += delta
		if _said > 1.0:
			_said = 0.0
			print("hear (%d, %d) at %.1f  %.1f dB  %s" % [leader.global_position.x, leader.global_position.z, leader.ground_speed(), AudioServer.get_bus_peak_volume_left_db(0, 0), levels()])
	var want := levels()
	for called in _steady:
		var p: AudioStreamPlayer = _steady[called]
		var to: float = QUIET if want[called] < 0.01 else float(FULL[called]) + linear_to_db(want[called])
		p.volume_db = move_toward(p.volume_db, maxf(to, QUIET), delta * 22.0)
	# A step for every stride's length of ground.
	var speed := leader.ground_speed()
	if speed > 0.5 and leader.is_on_floor():
		_walked += speed * delta
		if _walked > lerpf(0.75, 1.25, clampf(speed / 7.0, 0.0, 1.0)):
			_walked = 0.0
			_foot.stream = sound(("wade_%d" if leader.in_water > 0.08 else "step_%d") % _rng.randi_range(0, 2))
			_foot.pitch_scale = _rng.randf_range(0.88, 1.1)
			_foot.play()
	# The thunder comes after the flash, by as long as it takes to get here.
	var flash := sky._flash > 0.8
	if flash and not _flashed:
		get_tree().create_timer(_rng.randf_range(0.8, 3.5), false).timeout.connect(func():
			var t := AudioStreamPlayer.new()
			t.stream = sound("thunder")
			t.volume_db = _rng.randf_range(-9.0, -3.0)
			t.pitch_scale = _rng.randf_range(0.8, 1.05)
			t.finished.connect(t.queue_free)
			add_child(t)
			t.play()
			if "--hear" in OS.get_cmdline_user_args():
				print("hear thunder, playing: ", t.playing))
	_flashed = flash
