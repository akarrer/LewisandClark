extends Node3D
## The spike: Sioux Country near Council Bluff, August 1804.
## Builds the world, the Corps, and runs the Day Clock and Trail Moments.

const GAME_MINUTES_PER_SECOND := 2.0  # 2 in-game hours per real minute
## While a staged Scenario plays out around the Leader the Day Clock slows to
## this share of itself: a few real minutes of talk at the fire should be half an
## hour of evening, not five hours of it.
const SCENE_TIME := 0.1

var state := ExpeditionState.new()
## Which Region is loaded. `--region=<id>` on the command line picks another,
## which is how a Region is proved to cost data and not code (ADR-0014).
var terrain := Terrain.new(Region.opening())
var foliage := Foliage.new()
var sky := SkyAndWeather.new()
var hud := Hud.new()
var leader: Leader
var corps := {}  # key -> CorpsFigure (leader included)
var director: TrailMomentDirector
var prairie_dogs: Node3D
var stores: Stores
## Every man of the Corps, simulated (ADR-0010). ``corps`` above is the figures
## walking the Region; this is the roll they are drawn from.
var the_corps: Corps
var morning_report: MorningReportScreen
## Scenarios (ADR-0005) staged in the world: the one running, its stage, and
## the prompt its choices come up on.
var scenarios: Array[Scenario] = []
var scenario: Scenario:
	set(to):
		scenario = to
		_show_spirits()
var stage: ScenarioStage
var scenario_prompt: ScenarioPrompt
var _scenario_waiting := false
## Errands taken up and waiting on the Leader to go somewhere or on the hour.
## They wait beside the day's own Scenarios and never hold them up.
var afoot: Array[Scenario] = []
## The day's Scenario, waiting, while an Errand is being played over it.
var _held: Scenario
var _offers := {}  # Errand id -> the Interactable it is taken up at
var _leaving := false
## Opened again in the same Region after weeks in quarters (see _pass_the_winter).
var _stayed := false
## Where he was standing, when the expedition is taken up again from a save.
var _back_at := {}
## Somebody is playing: not the autopilot, nor a Region opened to be looked at.
var _played := OS.get_cmdline_user_args().is_empty() or "--title" in OS.get_cmdline_user_args()
## The fight being fought, if there is one (scripts/world/skirmish_field.gd).
var field: SkirmishField
var _scenario_rng := RandomNumberGenerator.new()
var _seeded := false
## The date being lived, as "1804-08-01": the Corps resolves a day at the
## midnight that ends it, and needs to know which day that was.
var _today := ""
## The worst of the day's rain and the heat of it, for the Corps at midnight.
var _day_storm := 0.0
var _day_high := 0.0
## The sergeants report at first light; the HUD says so once a morning.
var _report_due := true
var inventory: InventoryScreen
var map_screen: MapScreen
var _emptied: Array[String] = []
var smoke: GPUParticles3D

var _clock := 0.0
var _time := 0.0
var _nearby: Interactable
var _moment: Dictionary = {}  # the running Moment's def + progress


func _ready() -> void:
	stores = Stores.load_manifest()
	the_corps = Corps.load_corps()
	_come_into_the_region()
	terrain.name = "Terrain"
	hud.place_name = terrain.region.display_name
	add_child(terrain)
	terrain.build()
	foliage.name = "Foliage"
	add_child(foliage)
	foliage.build(terrain)
	# Winter: snow on everything that lies under the sky, and nothing on the wing.
	var snow := float(terrain.region.data.get("snow", 0.0))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snow="):
			snow = float(a.substr(7))
	RenderingServer.global_shader_parameter_set("snow", snow)
	sky.winter = snow > 0.0
	Weather.own = terrain.region.data.get("climate", {})
	CorpsFigure.winter = snow > 0.4
	sky.name = "Sky"
	add_child(sky)
	sky.air = terrain.look().get("air", {})
	sky.build()
	add_child(hud)

	_spawn_corps()
	add_child(Wildlife.populate(terrain, leader))
	_place_world_features()
	sky.follow = leader.camera
	SaveGame.apply_sound()
	var sounds := Sounds.new()
	sounds.build(terrain, sky, leader)
	add_child(sounds)
	fiddle = Fiddle.new()
	fiddle.build(self)
	add_child(fiddle)
	for grass in GrassField.fields(terrain, leader.camera):
		add_child(grass)
	var picture := Picture.new()
	add_child(picture)
	picture.begin(sky, _played)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--picture-check="):
			var check = load("res://scripts/debug/picture_check.gd").new()
			add_child(check)
			check.begin(self, a.substr(16))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--opening-check="):
			var watch = load("res://scripts/debug/opening_check.gd").new()
			add_child(watch)
			watch.begin.call_deferred(self, a.substr(16))
	if "--ring-check" in OS.get_cmdline_user_args():
		var rings = load("res://scripts/debug/ring_check.gd").new()
		add_child(rings)
		rings.begin.call_deferred(self)
	var dust := Dust.new()
	dust.build(terrain, leader)
	add_child(dust)
	if snow <= 0.0:
		_add_summer()
	for river_surface in terrain.get_children():
		if river_surface is Water:
			(river_surface as Water).follow = leader.camera

	# `--seed=N` makes a run repeatable: the same Moments and the same rolls.
	var moment_rng := RandomNumberGenerator.new()
	moment_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			moment_rng.seed = int(a.substr(7))
			_scenario_rng.seed = int(a.substr(7)) + 1
			_seeded = true
	# A Moment that happens at a place belongs to the Regions that have it.
	var moments := TrailMomentDirector.load_defs("res://data/trail_moments.json").filter(func(d):
		var at := str(d.get("scenario_hook", {}).get("point", d.get("trigger", {}).get("point", "")))
		return at == "" or terrain.points.has(at))
	director = TrailMomentDirector.new(moments, moment_rng)
	state.journal_added.connect(hud.toast)
	if not _stayed:
		state.add_journal(str(terrain.region.data.get("arrival", "The Corps comes ashore below Council Bluff.")))

	if "--autopilot" in OS.get_cmdline_user_args():
		var ap = load("res://scripts/debug/autopilot.gd").new()
		ap.name = "Autopilot"
		add_child(ap)
		ap.begin(self)
	if _played:
		if "--title-check=" in " ".join(OS.get_cmdline_user_args()):
			SaveGame.path = "user://title_check.save"
			if not TitleMenu.passed and not _checked_before:
				_checked_before = true
				if FileAccess.file_exists(SaveGame.path):   # left by a check that was stopped
					DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.path))
		get_tree().auto_accept_quit = false
		state.day_passed.connect(func(_d): _save_due = true)
		if not TitleMenu.passed:
			_stop(false)
		_save_due = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--title-check="):
				var check = load("res://scripts/debug/title_check.gd").new()
				add_child(check)
				check.begin(self, a.substr(14))


static var _checked_before := false
var _save_due := false


func _at_title() -> bool:
	return _played and not TitleMenu.passed


func _can_save() -> bool:
	# Behind the title stands a new expedition that nobody has begun: it must
	# never be written over the one the player left.
	return not _at_title() and not _leaving and scenario == null and afoot.is_empty() and not _fighting()


func _save() -> void:
	if not _can_save():
		return
	_save_due = false
	SaveGame.write({"region": terrain.region.id, "state": state.save_state(), "corps": the_corps.save_state(), "stores": stores.save_state(),
			"stayed": true, "leader": {"x": leader.global_position.x, "z": leader.global_position.z, "yaw": leader._yaw},
			"label": "%s, %s" % [terrain.region.display_name, state.full_date_str()]})


func _stop(pausing := true) -> void:
	## The title, or the same again in the middle of things.
	var menu := TitleMenu.new(pausing, _can_save())
	hud.visible = pausing
	menu.save_asked.connect(_save)
	if not pausing:
		_play("title")
	menu.resumed.connect(func():
		if not pausing:
			_play("opening")
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		hud.visible = true
		if not scenario_prompt.choosing and not morning_report.open and not inventory.open and not map_screen.open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	add_child(menu)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _played:
		_save()
		get_tree().quit()



func _add_summer() -> void:
	## What an open river and a warm prairie are alive with.
	var hoppers := Hoppers.new()
	hoppers.build(terrain, leader)
	add_child(hoppers)
	var river_life := RiverLife.new()
	river_life.build(terrain, leader)
	add_child(river_life)
	var drift := RiverDrift.new()
	drift.build(terrain, leader)
	add_child(drift)
	var mist := RiverMist.new()
	mist.build(terrain)
	mist.follow = leader.camera
	add_child(mist)
	if not sky.winter and not terrain.region.data.has("ocean"):   # a winter coast
		var butterflies := Butterflies.new()
		butterflies.build(terrain)
		butterflies.follow = leader.camera
		butterflies.weather = sky
		add_child(butterflies)
	var motes := Motes.new()
	motes.build(terrain)
	motes.follow = leader.camera
	motes.weather = sky
	motes.fireflies = not terrain.region.data.has("ocean") and not terrain.region.data.has("mountains")
	add_child(motes)


func _come_into_the_region() -> void:
	## Off a Leg with what the last Region left, or opened by itself, in which
	## case the Corps lives the days up to it so the roll is as it should be.
	if not Leg.carried.is_empty():
		state.load_state(Leg.carried["state"])
		the_corps.load_state(Leg.carried["corps"])
		stores.load_state(Leg.carried["stores"])
		_stayed = bool(Leg.carried.get("stayed", false))
		_back_at = Leg.carried.get("leader", {})
		Leg.carried = {}
	elif terrain.region.data.has("arrive"):
		Leg.live_to(state, the_corps, stores, ExpeditionState.day_of(Region.asked_date() if Region.asked_date() != "" else str(terrain.region.data["arrive"])))
		var alone: Dictionary = terrain.region.data.get("alone", {})   # what history would have brought here
		the_corps.horses = int(alone.get("horses", the_corps.horses))
		for flag in alone.get("flags", []):
			state.flags[flag] = true
	# `--standing=oto_missouria:-40` opens with a Nation already thinking so, to
	# see what becomes of a council when the Corps has behaved badly.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--remember="):   # and with things already done: --remember=flag,flag
			for f in a.substr(11).split(","):
				state.flags[f] = true
		if a.begins_with("--standing="):
			var said := a.substr(11).split(":")
			state.standing[said[0]] = int(said[1])
	if _back_at.is_empty():
		state.region_day_one = state.day_number()
	state.current_region = terrain.region.id
	Leg.hard_road(state, the_corps, stores, terrain.region.data.get("road", {}))


func _spawn_corps() -> void:
	CorpsFigure.country = terrain
	var start: Vector3 = terrain.points["start"]
	leader = Leader.new()
	leader.name = "Lewis"
	leader.setup("lewis", "Lewis", Color(0.20, 0.27, 0.45))
	leader.position = start + Vector3(0, 0.5, 0)
	# North unless the Region would rather he looked another way, in degrees to the left.
	leader._yaw = float(terrain.region.data.get("facing", 0.0))
	if not _back_at.is_empty():
		var p := terrain.on_ground(float(_back_at["x"]), float(_back_at["z"]))
		leader.position = p + Vector3(0, 0.5, 0)
		leader._yaw = float(_back_at["yaw"])
	add_child(leader)
	corps["lewis"] = leader
	var line := [
		["clark", "Clark", Color(0.55, 0.42, 0.26), true],
		["york", "York", Color(0.36, 0.27, 0.20), true],
		["drouillard", "Drouillard", Color(0.30, 0.40, 0.26), false],
		["floyd", "Sgt. Floyd", Color(0.28, 0.32, 0.40), true],
		["private1", "Pvt. Collins", Color(0.33, 0.33, 0.36), true],
		["private2", "Pvt. Shannon", Color(0.40, 0.35, 0.30), false],
	]
	# Gass walks where Floyd did, once Floyd is buried.
	if the_corps.man("floyd")["status"] != "present":
		line[3] = ["gass", "Sgt. Gass", Color(0.28, 0.32, 0.40), true]
	for i in line.size():
		var f := Follower.new()
		f.name = line[i][1]
		f.setup(line[i][0], line[i][1], line[i][2], line[i][3])
		f.leader = leader
		f.place = i + 1
		f.position = start + Vector3(0.8 * (1 if i % 2 else -1), 0.5, (i + 1) * 2.2)
		leader.trail.push_front(f.position)
		add_child(f)
		leader.spring.add_excluded_object(f.get_rid())
		corps[line[i][0]] = f


func _place_world_features() -> void:
	## Everything here is asked for by the Region's data file (see region.gd);
	## this reads the request and builds it. A Region that wants no camp, or a
	## council somewhere else, changes its file and not this function.
	var region := terrain.region
	var mark := region.feature("landmark")
	if not mark.is_empty():
		var at: Vector3 = terrain.points[str(mark["at"])]
		var bluff := Interactable.landmark_marker(at, str(mark["name"]), bool(mark.get("staff", true)))
		bluff.on_interact = func():
			if state.visit_landmark(str(mark["at"]), str(mark["journal"])):
				bluff.enabled = false
				bluff.label = ""
				for c in bluff.get_children():
					if c is Decal:
						c.visible = false
		add_child(bluff)

	if region.has_feature("fleet"):
		add_child(Boats.fleet(terrain, bool(region.feature("fleet").get("canoes", false))))
	if region.has_feature("fort"):
		add_child(Buildings.fort(terrain, region.feature("fort"), state.day_number()))
	if region.has_feature("earth_lodges"):
		add_child(Buildings.town(terrain, region.feature("earth_lodges")))
	if region.has_feature("portage"):
		add_child(Portage.build(terrain, region.feature("portage")))
	if region.has_feature("camp"):
		add_child(Camp.pitch(terrain))
	elif region.data.has("hearth"):
		add_child(Camp.hearth(terrain, region.data["hearth"]))

	_today = _date_key()
	_count_the_corps()
	state.day_passed.connect(_feed_the_corps)
	state.day_passed.connect(func(_d): sky.set_day(Weather.day_pattern(state.current_month, state.current_day),
			state.current_month, state.current_day))
	sky.set_day(Weather.day_pattern(state.current_month, state.current_day), state.current_month, state.current_day)
	inventory = InventoryScreen.new()
	inventory.boats = the_corps.boats
	inventory.build(stores)
	add_child(inventory)
	map_screen = MapScreen.new()
	map_screen.build(terrain, leader)
	add_child(map_screen)
	# Scenery stills want the Region empty of story: no prompt over the frame.
	if not "--scenery" in OS.get_cmdline_user_args():
		for id in Scenario.all_ids():
			scenarios.append(Scenario.load_scenario(id))
		_lay_out_errands()
	if not _seeded:
		_scenario_rng.randomize()
	scenario_prompt = ScenarioPrompt.new()
	scenario_prompt.build(hud)
	scenario_prompt.chosen.connect(_scenario_chosen)
	add_child(scenario_prompt)
	morning_report = MorningReportScreen.new()
	morning_report.build()
	morning_report.closed.connect(_report_closed)
	add_child(morning_report)

	# The mainsail stretched on poles at the camp, where the council sits
	# (data/scenarios/council_bluff_1804.json).
	var meet := region.feature("council")
	if not meet.is_empty():
		var awning := Props.awning(terrain.points[str(meet["at"])], terrain)
		awning.name = "CouncilAwning"
		add_child(awning)

	# What the Corps has taken and is writing up: a skin on its frame by the fire.
	# Which ones, and what the Journal says of them, is the Region's business.
	for raw in region.data.get("features", {}).get("discoveries", []):
		var spec: Dictionary = raw
		var off: Array = spec.get("offset", [0, 0])
		var anchor: Vector3 = terrain.points[str(spec["at"])]
		var found := Interactable.specimen(terrain.on_ground(anchor.x + float(off[0]), anchor.z + float(off[1])),
				str(spec["label"]))
		var disc_id := str(spec["id"])
		found.on_interact = func():
			if state.add_discovery(disc_id, str(spec["journal"])):
				found.enabled = false
				found.label = ""
				for c in found.get_children():
					if c is Decal:
						c.visible = false
		add_child(found)

	var town := region.feature("prairie_dog_town")
	if not town.is_empty():
		prairie_dogs = Interactable.prairie_dog_town(terrain.points[str(town["at"])], terrain)
		add_child(prairie_dogs)

	# Fires standing over the far country, so the land reads as inhabited before
	# anyone is met. Where and how many is the Region's business.
	if region.data.has("ocean"):
		add_child(Shore.surf(terrain))
	var shore := region.feature("shore")
	if not shore.is_empty():
		add_child(Shore.build(terrain, shore))

	var lodges := region.feature("lodges")
	if not lodges.is_empty():
		add_child(Lodges.camp_circle(terrain, lodges))

	var towns := region.feature("village_smokes")
	if not towns.is_empty():
		var from: Vector3 = terrain.points[str(towns["from"])]
		var bear: Array = towns.get("bearing", [0, 1])
		var spread: Array = towns.get("spread", [0, 0])
		for i in int(towns.get("count", 3)):
			var far_smoke := Props.village_smoke()
			far_smoke.name = "VillageSmoke%d" % i
			var dist := float(towns.get("first", 430.0)) + i * float(towns.get("apart", 60.0))
			var vx := from.x + float(bear[0]) * dist + (i - 1) * float(spread[0])
			var vz := from.z + float(bear[1]) * dist + (i - 1) * float(spread[1])
			far_smoke.position = Vector3(vx, terrain.skirt_height(vx, vz) + 2.0, vz)
			add_child(far_smoke)

	var ridge := region.feature("ridge_smoke")
	if not ridge.is_empty():
		smoke = Props.smoke_column()
		smoke.name = "RidgeSmoke"
		smoke.position = terrain.points[str(ridge["at"])] + Vector3(0, 0.5, 0)
		smoke.emitting = false
		add_child(smoke)


# --------------------------------------------------------------------- loop


var cutscene: Cutscene    # the title's camp, and the Opening after it


func _stage(delta: float) -> bool:
	## While a cutscene plays the clock stands, and the light is the shot's.
	if cutscene == null or not cutscene.playing:
		return false
	sky.update(cutscene.hour, delta)
	if has_node("Camp"):
		(get_node("Camp") as Camp).night = sky.night_amount
	return true


func _near_vista(and_by: float) -> bool:
	var v := terrain.region.feature("vista")
	if v.is_empty() or state.flags.get(str(v["flag"]), false):
		return false
	var p := leader.global_position
	return v["near"].any(func(c): return Vector2(p.x - float(c[0]), p.z - float(c[1])).length() < float(c[2]) + and_by)


var fiddle: Fiddle
var _veil_open := false


func _open_veil() -> void:
	for v in find_children("FallsVeil", "", true, false):
		v.seen = true


func _watch_vista() -> bool:
	## The one thing a Region was crossed for. It is seen once, the first time he
	## comes near enough ("vista" in the Region's file).
	var v := terrain.region.feature("vista")
	if not v.is_empty() and state.flags.get(str(v["flag"]), false):
		if not _veil_open:
			_veil_open = true   # he has been here before: nothing is hidden from him
			_open_veil()
		return false
	if v.is_empty() or not (_played or "--vista" in OS.get_cmdline_user_args()):
		return false
	if _at_title() or _leaving or _fighting() or (scenario != null and not _scenario_waiting) or not _moment.is_empty():
		return false
	var hours: Array = v.get("hours", [0.0, 24.0])   # by daylight, or it waits for the next day
	if state.minute_of_day < float(hours[0]) * 60.0 or state.minute_of_day > float(hours[1]) * 60.0:
		return false
	if not _near_vista(0.0):
		return false
	state.flags[str(v["flag"])] = true
	_play(str(v["cutscene"]))
	_open_veil()
	return true


func _play(id: String) -> void:
	if cutscene == null:
		cutscene = Cutscene.new()
		add_child(cutscene)
	cutscene.play(self, id)


func _process(delta: float) -> void:
	if _stage(delta):
		return
	_time += delta
	_clock += delta * GAME_MINUTES_PER_SECOND * (SCENE_TIME if _in_scene() else 1.0)
	if _clock >= 1.0:
		var whole := int(_clock)
		_clock -= whole
		state.advance_minutes(whole)

	if _leaving:
		return
	sky.moon_phase = SkyAndWeather.moon_phase_for(state.current_year, state.current_month, state.current_day)
	sky.meteor_rate = SkyAndWeather.meteors_for(state.current_month, state.current_day)
	# The Day Clock counts whole minutes, which is what the Journal and the
	# rations want. The sky needs better than that: at two game-minutes a second
	# the sun would step half a degree twice a second, and it reads as a stutter.
	sky.update((state.minute_of_day + _clock) / 60.0, delta)
	_day_storm = maxf(_day_storm, sky.storm)
	_day_high = maxf(_day_high, Weather.temperature_f(state.current_month, state.current_day, state.hour(), sky.cloud_cover, sky.storm))
	if _report_due and state.minute_of_day >= 6 * 60:
		_report_due = false
		hud.toast("The sergeants have made their report.   [%s]" % GameInput.hint("morning_report"))
	# Only if this Region has a dog town; not every one will (see region.gd).
	if prairie_dogs != null:
		var scatter := _leader_near(prairie_dogs.position, 10.0) and leader.ground_speed() > 2.5
		Interactable.animate_prairie_dogs(prairie_dogs, _time, scatter)

	if _save_due and _played and TitleMenu.passed and _can_save():
		_save()
	_run_skirmish(delta)
	_run_scenario()
	_watch_errands()
	# Trail Moments hold their tongues while a Scenario is being played, not
	# while one waits on the evening.
	# nor when he is about to come out on what the Region was crossed for.
	var started := "" if _fighting() or _near_vista(60.0) or (scenario != null and not _scenario_waiting) else director.update(delta, leader.ground_speed() > 0.5, _moment_context())
	if started != "":
		_start_moment(started)
	_run_moment(delta)

	if _watch_vista():
		return
	_nearby = _find_nearby()
	var prompt := ""
	if scenario_prompt.choosing:
		prompt = ""   # nothing behind the answers
	elif scenario_prompt.speaking():
		prompt = scenario_prompt.how_to_hurry()
	elif _nearby:
		prompt = "[%s]  %s" % [GameInput.hint("interact"), _nearby.label]
	elif _moment.has("hint"):
		prompt = _moment["hint"]
	# The map: whatever ground has been walked goes onto it as he walks it.
	map_screen.note(leader.global_position)
	map_screen.set_date("%s   ·   the ground as far as the Corps has come" % state.full_date_str())
	if _at_title():
		return   # the keys are the title's
	var sheets := map_screen.open or inventory.open or morning_report.open
	var map_key := Input.is_action_just_pressed("toggle_map") 			or (map_screen.open and Input.is_action_just_pressed("menu"))
	if map_key and not inventory.open and not scenario_prompt.choosing:
		map_screen.toggle()
		# He stands still with the sheet open, as he would.
		leader.input_enabled = not map_screen.open
		leader.look_enabled = not map_screen.open
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if map_screen.open else Input.MOUSE_MODE_CAPTURED
	if Input.is_action_just_pressed("morning_report") and not map_screen.open and not inventory.open 			and not scenario_prompt.choosing:
		if morning_report.open:
			morning_report.close()
		else:
			_open_report()
	if Input.is_action_just_pressed("inventory") and not map_screen.open:
		inventory.toggle()
		# The Leader stands still while the quartermaster looks over the stores.
		leader.input_enabled = not inventory.open
		leader.look_enabled = not inventory.open
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if inventory.open else Input.MOUSE_MODE_CAPTURED
	if has_node("Camp"):
		(get_node("Camp") as Camp).night = sky.night_amount
	hud.update(state, delta, prompt, sky, stores)
	hud.show_spyglass(leader.glass_amount)
	if Input.is_action_just_pressed("interact") and not sheets:
		if not scenario_prompt.hurry() and _nearby:
			_nearby.interact()
	if Input.is_action_just_pressed("menu") and not sheets:
		_stop()


func _leader_near(p: Vector3, r: float) -> bool:
	return Vector2(leader.global_position.x - p.x, leader.global_position.z - p.z).length() < r


func _find_nearby() -> Interactable:
	var best: Interactable = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		if not it.enabled or it.label == "":
			continue
		var d := it.global_position.distance_to(leader.global_position)
		if d < it.radius and d < best_d:
			best = it
			best_d = d
	return best


func _moment_context() -> Dictionary:
	return {"position": leader.global_position, "points": terrain.points,
		"companions": corps.keys(), "hour": state.hour()}


# ------------------------------------------------------------ Trail Moments


func _start_moment(id: String) -> void:
	var d: Dictionary = director._def(id)
	_moment = {"def": d, "line": 0, "wait": 0.6, "elapsed": 0.0, "done_lines": false, "done_action": true}
	match d["kind"]:
		"weather":
			sky.start_storm(float(d["weather"]["storm_seconds"]))
		"discovery":
			_moment["done_action"] = false
			_moment["stay"] = 0.0
		"encounter":
			# Tracks with no herd at the end of them when there is no walkable
			# ground near: the lines still play, nothing waits on a hunt.
			_moment["done_action"] = not _spawn_elk(d["encounter"])
		"scenario_hook":
			_moment["done_action"] = false
			_start_smoke(d["scenario_hook"])


func _run_moment(delta: float) -> void:
	if _moment.is_empty():
		return
	var d: Dictionary = _moment["def"]
	_moment["elapsed"] += delta
	# Spoken lines, one after another.
	if not _moment["done_lines"]:
		_moment["wait"] -= delta
		if _moment["wait"] <= 0.0:
			var lines: Array = d["lines"]
			var line: Dictionary = lines[_moment["line"]]
			var secs := clampf(line["text"].length() * 0.065, 3.5, 8.0)
			hud.say(line["speaker"], line["text"], secs)
			_bark(line["speaker"], secs)
			_moment["line"] += 1
			if _moment["line"] >= lines.size():
				_moment["done_lines"] = true
			else:
				_moment["wait"] = secs + float(lines[_moment["line"]].get("delay", 0.4))
	# The Moment's own business.
	match d["kind"]:
		"discovery":
			_tick_discovery(d["discovery"], delta)
		"encounter", "scenario_hook":
			if _moment["elapsed"] > 240.0:
				_moment["done_action"] = true
	if _moment["done_lines"] and _moment["done_action"]:
		director.finish(d["id"])
		_moment = {}


## Off while the autopilot frames scenery shots, so no speech marks float in them.
var barks_enabled := true


func _bark(speaker: String, secs: float) -> void:
	if not barks_enabled:
		return
	for f in corps.values():
		if f.display_name == speaker:
			var label := Label3D.new()
			label.text = "…"
			label.font_size = 64
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			label.position = Vector3(0, 2.3, 0)
			label.modulate = Color(1, 0.95, 0.8)
			label.outline_size = 12
			f.add_child(label)
			get_tree().create_timer(secs).timeout.connect(label.queue_free)


func _tick_discovery(disc: Dictionary, delta: float) -> void:
	# The discovery is made at a named place; a Region without one cannot
	# offer it.
	var place := str(disc.get("place", "prairie_dog_town"))
	if not terrain.points.has(place):
		return
	var town: Vector3 = terrain.points[place]
	if _leader_near(town, float(disc["stay_radius"])):
		_moment["hint"] = disc["prompt"]
		if leader.ground_speed() < 0.5:
			_moment["stay"] += delta
			if _moment["stay"] >= float(disc["stay_seconds"]):
				state.add_discovery(disc["id"], disc["text"])
				_moment.erase("hint")
				_moment["done_action"] = true
	else:
		_moment.erase("hint")
		_moment["stay"] = 0.0
		if not _leader_near(town, 150.0):
			_moment["done_action"] = true


## Puts the herd ahead of him on ground he can walk to: not across the river,
## on a bar or up a face he cannot climb. False if there is nowhere near.
func _spawn_elk(enc: Dictionary) -> bool:
	var fwd := leader.camera_forward()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var distance := float(enc["distance"])
	var reached := terrain.reach(leader.global_position, distance * 1.4)
	var p := Vector3.INF
	for along in [1.0, 0.75, 0.5]:
		for turn in [0.0, 40.0, -40.0, 80.0, -80.0, 120.0, -120.0, 180.0]:
			var q: Vector3 = leader.global_position + fwd.rotated(Vector3.UP, deg_to_rad(float(turn))) * distance * float(along)
			if Terrain.reaches(reached, q.x, q.z):
				p = q
				break
		if p != Vector3.INF:
			break
	if p == Vector3.INF:
		return false
	p.y = terrain.height_at(p.x, p.z)
	var herd := Interactable.new()
	herd.name = "ElkHerd"
	herd.position = p
	herd.label = "Hunt the elk"
	herd.radius = 18.0
	var rng := RandomNumberGenerator.new()
	for i in 6:
		var e := Interactable.elk()
		var off := Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9))
		e.position = off + Vector3(0, terrain.height_at(p.x + off.x, p.z + off.z) - p.y, 0)
		e.rotation.y = rng.randf() * TAU
		herd.add_child(e)
	# Tracks from the Leader toward the herd.
	var from := leader.global_position
	for i in range(3, int(float(enc["distance"]) / 3.0)):
		var tp := from.lerp(p, i * 3.0 / float(enc["distance"]))
		tp.y = terrain.height_at(tp.x, tp.z) + 0.03
		var track := Props.box(Vector3(0.18, 0.02, 0.28), Color(0.25, 0.2, 0.14), tp)
		track.rotation.y = atan2(p.x - from.x, p.z - from.z)
		track.name = "Track"
		add_child(track)
	herd.on_interact = func():
		state.food = min(100, state.food + int(enc["food"]))
		# An elk is some three hundred pounds of meat on the hoof.
		stores.add("fresh_meat", float(enc["food"]) * 14.0)
		the_corps.hides += 2.0
		state.add_journal(enc["text"])
		herd.enabled = false
		var tw := create_tween()
		tw.tween_property(herd, "position", herd.position + fwd * 60.0 + Vector3(0, -3, 0), 6.0)
		tw.tween_callback(herd.queue_free)
		if not _moment.is_empty():
			_moment["done_action"] = true
	add_child(herd)
	return true


func _feed_the_corps(_day: int) -> void:
	## The day just lived, resolved at the midnight that ends it: every man's
	## work, sickness and supper, what the rain got into, and history's own dates
	## (scripts/rules/corps.gd). In a Region the Corps is in camp; a Leg's days
	## will pass with ``travel`` set.
	var lines := the_corps.pass_day({"ended": _today, "travel": false, "storm": _day_storm, "hot_f": _day_high, "spirits": Reputation.spirits(state)}, stores)
	lines.append_array(Reputation.pass_day(state))
	for line in lines:
		state.add_journal(line)
	_today = _date_key()
	_day_storm = 0.0
	_day_high = 0.0
	_report_due = true
	_count_the_corps()
	# Say when a staple is broached to the last of it.
	for id in ["salt_pork", "corn_hominy", "flour", "whiskey"]:
		if stores.count(id) <= 0 and not _emptied.has(id):
			_emptied.append(id)
			state.add_journal("The last of the %s is gone." % str(stores.find(id).get("name", id)).to_lower())


func _in_scene() -> bool:
	## A Scenario is being played out where the Leader is, not waiting on him
	## somewhere he has not gone.
	if scenario == null:
		return false
	if not _scenario_waiting or _fighting():
		return true
	# Waiting on the hour or on the Leader to go somewhere, the day goes on as
	# usual; waiting on a cast coming in, only when he is out there with them.
	if stage == null or scenario.waits_for() != "arrival":
		return false
	return Vector2(leader.global_position.x - stage.meet.x, leader.global_position.z - stage.meet.z).length() < 80.0


func _world() -> Dictionary:
	return {"state": state, "corps": the_corps, "stores": stores, "waiting": scenario != null and _scenario_waiting}


func _run_scenario() -> void:
	## Start whatever Scenario has come due; hold a running one at a node that
	## waits on the world until the world has done it.
	if scenario == null:
		for s in scenarios:
			if s.due(state, terrain.region.id, _world()):
				_start_scenario(s)
				break
		return
	if "storm" in scenario.cues:
		sky.start_storm(70.0)
		scenario.cues.erase("storm")
	if not scenario.cues.is_empty():
		if stage != null:
			stage.play_cues(scenario.cues)
		scenario.cues.clear()
	if _scenario_waiting and not _fighting() and scenario.lapsed(state):
		# Let it go; whoever it staged stays where they stand.
		_scenario_over()
		return
	if _scenario_waiting and _wait_met(scenario.waits_for()):
		_scenario_waiting = false
		scenario.resume(_world())
		_count_the_corps()
		_speak_node()


func _lay_out_errands() -> void:
	## A ring on the ground wherever an Errand of this Region can be taken up.
	for s in scenarios:
		if not s.is_errand() or str(s.def["when"].get("region", terrain.region.id)) != terrain.region.id:
			continue
		var spec: Dictionary = s.def["errand"]
		if not terrain.points.has(str(spec["at"])):
			continue
		var off: Array = _ring_at(s, spec)
		var anchor: Vector3 = terrain.points[str(spec["at"])]
		var offer := Interactable.errand(terrain.on_ground(anchor.x + float(off[0]), anchor.z + float(off[1])), str(spec["label"]))
		offer.on_interact = func():
			if _can_take_up():
				_held = scenario
				_start_scenario(s)
		_offers[s.id] = offer
		add_child(offer)
	var callers := Callers.new()
	add_child(callers)
	callers.build(self)


func _ring_at(s: Scenario, spec: Dictionary) -> Array:
	## Metres from its place. A Region may have a better one: by its own fire, say.
	var own: Dictionary = terrain.region.data.get("rings", {})
	if s.id == "rest" and not own.has("rest") and has_node("Camp"):
		var by := (get_node("Camp") as Camp).beside_the_fire() - terrain.points[str(spec["at"])] as Vector3
		return [by.x, by.z]
	return own.get(s.id, spec.get("offset", [0, 0]))


func _can_take_up() -> bool:
	## Nothing being said or decided, and no more than one thing waiting under it.
	return not _leaving and not _fighting() and (scenario == null or (_scenario_waiting and _held == null))


func _watch_errands() -> void:
	for s in scenarios:
		if _offers.has(s.id):
			var open: bool = s != scenario and not s in afoot and s.offered(state, terrain.region.id, _world())
			_offers[s.id].enabled = open and _can_take_up()
			_offers[s.id].visible = open
	var lines: Array[String] = []
	for s in afoot:
		var line := "%s: %s" % [s.def["title"], s.node().get("hint", "")]
		var wait := s.waits_for()
		if wait.begins_with("at:"):
			var p: Vector3 = terrain.points[wait.substr(3)]
			line += "  (%s)" % Hud.way_to(leader.global_position, p)
		lines.append(line)
	hud.show_errands(lines)
	if not _can_take_up():
		return
	for s in afoot:
		if s.lapsed(state):
			afoot.erase(s)
			return
		if _wait_met(s.waits_for()):
			afoot.erase(s)
			_held = scenario
			scenario = s
			_scenario_waiting = false
			s.resume(_world())
			_count_the_corps()
			_speak_node()
			return


func _fighting() -> bool:
	return field != null and field.rules.phase != "over"


func _begin_skirmish(id: String) -> void:
	if field != null:
		field.queue_free()
	field = SkirmishField.start(Skirmish.open(id, the_corps, _scenario_rng), terrain, leader, corps, stage)
	add_child(field)


func _run_skirmish(delta: float) -> void:
	## The one place a shot can be fired at a man: nothing listens for the
	## trigger when no Skirmish is being fought.
	if not _fighting():
		return
	if Input.is_action_just_pressed("fire") and leader.rifle_ready and leader.input_enabled:
		field.fire()
	if Input.is_action_just_pressed("cease_fire"):
		field.rules.cease()
	field.live(delta)
	hud.show_fight(field.status() if _fighting() else "")
	if _fighting():
		hud.sights.follow(field, delta)
	for id in field.news:
		hud.toast("%s is down." % the_corps.short_name(the_corps.man(id)))
	field.news.clear()


func _scenario_over() -> void:
	## Back to whatever the day was waiting on, or to nothing.
	# A tune once begun is played to its end, whoever has stopped talking.
	scenario = _held
	_scenario_waiting = _held != null
	_held = null
	_save_due = true
	if state.flags.has("rest_until"):
		var until := float(state.flags["rest_until"])
		state.flags.erase("rest_until")
		_rest(until)
	if state.flags.has("pass_to"):
		var to := str(state.flags["pass_to"])
		state.flags.erase("pass_to")
		_pass_the_winter(to)
	if state.flags.erase("set_out"):
		_set_out()


func _rest(until: float) -> void:
	## Ten minutes at a time, so that guns on the prairie wake him.
	var minutes := posmod(roundi(until * 60.0) - state.minute_of_day, 24 * 60)
	while minutes > 0:
		state.advance_minutes(mini(10, minutes))
		minutes -= 10
		if scenario == null and scenarios.any(func(s): return s.due(state, terrain.region.id, _world())):
			break
		if scenario != null and (_wait_met(scenario.waits_for()) or scenario.waits_for() == "arrival"):
			break
		if afoot.any(func(s): return s.waits_for().begins_with("hour:") and _wait_met(s.waits_for())):
			break
	hud.toast("You rest until %s." % state.clock_str())


func _set_out() -> void:
	## Load the boats and go: the Leg is lived day by day, then the next Region
	## opens with what is left.
	_leaving = true
	var leg: Dictionary = terrain.region.data["leg"]
	if bool(leg.get("home", false)):
		# The Pacific behind them: the rest is told (ADR-0011).
		leader.input_enabled = false
		hud.curtain(str(leg["says"]))
		await get_tree().create_timer(4.0).timeout
		var book := EpilogueView.new(Epilogue.pages(_world()))
		book.closed.connect(func():
			TitleMenu.passed = false
			get_tree().reload_current_scene())
		add_child(book)
		return
	if not leg.has("to"):
		# The last Region built so far. Say so, and how the Corps stands.
		var told: Array[String] = [str(leg["says"]), "", "This is as far as the river goes for now.", "",
				"%d of %d men fit   ·   morale %d   ·   %d Discoveries" % [state.fit, state.men, state.morale, state.discoveries.size()]]
		told.append_array(Reputation.summary(state))
		leader.input_enabled = false
		hud.curtain("\n".join(told))
		return
	var arrives := Leg.arrival(state, leg)
	hud.curtain("%s\n\n%d days on the %s." % [leg["says"], arrives - state.day_number(), str(leg.get("by", "river"))])
	# One frame for the curtain to be drawn before the days are worked through.
	await get_tree().create_timer(3.0).timeout
	state.journal_added.disconnect(hud.toast)
	Leg.travel(state, the_corps, stores, leg)
	Leg.carry(str(leg["to"]), state, the_corps, stores)
	get_tree().reload_current_scene()


func _pass_the_winter(to: String) -> void:
	## Weeks in quarters, lived a day at a time behind the curtain; then the same
	## Region again, as it is by then.
	_leaving = true
	var days := ExpeditionState.day_of(to) - state.day_number()
	hud.curtain("%d days %s." % [days, str(terrain.region.data.get("stay", "at the fort"))])
	await get_tree().create_timer(2.0).timeout
	state.journal_added.disconnect(hud.toast)
	Leg.live_until(state, the_corps, stores, ExpeditionState.day_of(to), true)
	Leg.carry(terrain.region.id, state, the_corps, stores)
	Leg.carried["stayed"] = true
	get_tree().reload_current_scene()


func _start_scenario(s: Scenario) -> void:
	scenario = s
	_scenario_waiting = false
	s.begin(_world())
	if s.def.has("stage"):
		# The same people, walked on to the next place, if they are still here:
		# the chiefs who came in last night go up to the council from their fire.
		var spec: Dictionary = s.def["stage"]
		var again := "Stage_" + str(spec.get("reuse", ""))
		if spec.has("reuse") and has_node(again):
			stage = get_node(again) as ScenarioStage
			stage.move_to(terrain.points[str(spec["to"])], float(spec.get("radius", 12.0)))
		else:
			stage = ScenarioStage.stage(s, terrain, leader)
			add_child(stage)
		_show_spirits()
	_advance_scenario()


func _wait_met(wait: String) -> bool:
	match wait:
		"":
			return true
		"arrival":
			return stage != null and stage.arrived() and stage.leader_close()
	if wait.begins_with("skirmish:"):
		if field == null or field.settled:
			_begin_skirmish(wait.substr(9))
			return false
		if field.rules.phase != "over":
			return false
		field.settled = true
		field.rules.settle(_world())
		hud.show_fight("")
		return true
	if wait.begins_with("hour:"):
		return state.hour() >= float(wait.substr(5))
	if wait.begins_with("at:"):
		var p: Vector3 = terrain.points.get(wait.substr(3), leader.global_position)
		return Vector2(leader.global_position.x - p.x, leader.global_position.z - p.z).length() < 15.0
	return false


func _advance_scenario() -> void:
	if not _wait_met(scenario.waits_for()):
		if scenario.is_errand():
			hud.toast("%s." % str(scenario.node().get("hint", "")))
			afoot.append(scenario)
			_scenario_over()
			return
		_scenario_waiting = true
		var hint := str(scenario.node().get("hint", ""))
		if scenario.waits_for() == "arrival":
			hint = str(scenario.def.get("stage", {}).get("prompt", "Go and meet them"))
		if hint != "":
			hud.toast("%s." % hint)
		return
	_speak_node()


func _speak_node() -> void:
	if scenario.node().has("music"):
		fiddle.ask(str(scenario.node()["music"]))
	scenario_prompt.play(scenario.lines(_world()), func():
		if scenario == null:
			return
		if scenario.done:
			_scenario_over()
			return
		leader.input_enabled = false
		leader.look_enabled = false
		scenario_prompt.show_choices(scenario.choices(_world())))


func _scenario_chosen(index: int) -> void:
	leader.input_enabled = true
	leader.look_enabled = true
	var result := scenario.choose(index, _world(), _scenario_rng.randf())
	_count_the_corps()
	scenario_prompt.play(result["reply"], _advance_scenario)


func _count_the_corps() -> void:
	## What the HUD and the older systems read: mouths, fit men, spirits.
	state.men = the_corps.eating()
	state.fit = the_corps.fit_count()
	state.morale = roundi(the_corps.mean_morale())
	_show_spirits()


func _show_spirits() -> void:
	## The men's faces: each his own spirits, a sick man his sickness, and all of
	## them sober while a grave matter is before the captain.
	if the_corps == null:
		return
	var sober := float(scenario.def.get("mood", 1.0)) if scenario != null else 1.0
	for n in get_tree().get_nodes_in_group("figures"):
		var f := n as CorpsFigure
		var cheer := 0.9
		if f._outfit().get("kit", true) and f.key != "trader":
			var m: Dictionary = the_corps.man(f.key)
			cheer = smoothstep(25.0, 62.0, float(m["morale"]) if m.has("morale") else the_corps.mean_morale())
			if not m.is_empty() and m["status"] == "present" and not the_corps.is_fit(m):
				cheer = -0.35
		f.set_cheer(minf(cheer, sober))


func _date_key() -> String:
	return state.date_key()


func _open_report() -> void:
	morning_report.begin(the_corps, stores, state.full_date_str(), Reputation.summary(state))
	leader.input_enabled = false
	leader.look_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _report_closed(lines: Array) -> void:
	for line in lines:
		state.add_journal(str(line))
	_count_the_corps()
	leader.input_enabled = true
	leader.look_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _start_smoke(hook: Dictionary) -> void:
	smoke.emitting = true
	var p: Vector3 = terrain.points[hook["point"]]
	var meet := Interactable.new()
	meet.name = "Messengers"
	meet.position = p
	meet.label = hook["prompt"]
	meet.radius = float(hook["radius"])
	for i in 2:
		var m := CorpsFigure.new()
		m.setup("oto_%d" % i, "Messenger", Color(0.52, 0.40, 0.30), false)
		m.position = Vector3(-1.2 + i * 2.4, 0.2, 3.0)
		meet.add_child(m)
		m.ready.connect(func(): m.play("Idle_Talking"))
	meet.on_interact = func():
		state.add_journal(hook["text"])
		meet.enabled = false
		smoke.emitting = false
		if not _moment.is_empty():
			_moment["done_action"] = true
	add_child(meet)
