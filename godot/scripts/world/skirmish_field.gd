class_name SkirmishField
extends Node3D
## A Skirmish staged on the ground: where they take cover, the smoke, what the
## Leader's sights are on. The rules are scripts/rules/skirmish.gd.

var rules: Skirmish
var terrain: Terrain
var leader: Leader
var followers: Array[Follower] = []
var fighters: Array[Fighter] = []
## The named party on the ground, in the order of rules.ours.
var party: Array[CorpsFigure] = []
## Ids of ours who have just gone down, for main.gd to tell of.
var news: Array[String] = []
var wounds := 0     # of the Leader's, once the shot has reached him
var hurt := 0.0
var _doomed: Array[CorpsFigure] = []
var settled := false
var centre := Vector3.ZERO
var _away := Vector3.FORWARD
var _shift := 0.0
var _rng := RandomNumberGenerator.new()


static func start(p_rules: Skirmish, p_terrain: Terrain, p_leader: Leader, figures: Dictionary, stage: ScenarioStage) -> SkirmishField:
	var f := SkirmishField.new()
	f.name = "Skirmish"
	f.rules = p_rules
	f.terrain = p_terrain
	f.leader = p_leader
	f._rng.seed = 1804
	f.centre = p_terrain.points[str(p_rules.def["at"])]
	f._away = (f.centre - p_leader.global_position) * Vector3(1, 0, 1)
	f._away = f._away.normalized() if f._away.length() > 2.0 else p_leader.camera_forward()
	# The people already standing there are the ones who fight, from where they stand.
	var stood: Array[Vector3] = []
	if stage != null:
		for w in stage.cast.duplicate():
			if w.nation() != "":
				stood.append(w.global_position)
				stage.cast.erase(w)
				w.queue_free()
	for i in p_rules.theirs.size():
		var man := Fighter.new()
		man.setup("%s_%d" % ["nimiipuu" if str(p_rules.def["nation"]) == "nez_perce" else str(p_rules.def["nation"]).get_slice("_", 0), i], "", Color(0.45, 0.36, 0.25), false)
		man.foe = p_leader
		var ring := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * (2.0 + 0.45 * i)
		var at := stood[i] if i < stood.size() else f.centre + f._away * 8.0 + ring
		man.position = p_terrain.on_ground(at.x, at.z) + Vector3(0, 0.3, 0)
		man.goal = f._cover(man.position)
		f.add_child(man)
		f.fighters.append(man)
	for c in figures.values():
		if c is Follower:
			f.followers.append(c)
			c.engage = f.centre + f._away * 24.0
	# The party comes up from behind him to either side.
	for i in p_rules.ours.size():
		var id := p_rules.ours[i]
		if figures.has(id) and figures[id] is CorpsFigure:
			f.party.append(figures[id])
			continue
		var man := Fighter.new()
		man.setup(id, "", Color(0.45, 0.36, 0.25).lerp(Color(0.28, 0.32, 0.40), fposmod(hash(id) * 0.137, 1.0)), hash(id) % 3 != 0)
		man.ours = true
		var at := f._place_in_line(i, -9.0)
		man.position = p_terrain.on_ground(at.x, at.z) + Vector3(0, 0.3, 0)
		man.goal = f._place_in_line(i, 1.0)
		man.foe = f.fighters[i % f.fighters.size()]
		f.add_child(man)
		f.party.append(man)
	p_leader.rifle_ready = true
	p_leader.glassing = false
	return f


func live(delta: float) -> void:
	if rules.phase == "over":
		return
	var speed := leader.ground_speed()
	var exposure := clampf(1.0 - speed * 0.09, 0.45, 1.0)
	for shot in rules.tick(delta, exposure, speed < Leader.JOG + 0.6):
		if shot["by"] == "ours":
			var man := party[int(shot["who"])]
			if man is Fighter:
				man.rise_to_fire()
			ScenarioStage.gunshot(self, _muzzle(man), 0.5)
		else:
			_shot_at_us(shot)
	hurt = move_toward(hurt, 0.0, delta * 0.9)
	_show()
	_shift -= delta
	if _shift <= 0.0 and rules.phase == "fighting":
		# Now and then one of them goes to a better place.
		_shift = _rng.randf_range(2.0, 4.0)
		var who := fighters[_rng.randi() % fighters.size()]
		if not who.fallen:
			who.goal = _cover(who.global_position)
		# And one of ours comes up, or back, to where the Leader has got to.
		var i := _rng.randi() % maxi(party.size(), 1)
		if i < party.size() and party[i] is Fighter and not party[i].fallen:
			var man := party[i] as Fighter
			if man.foe == null or man.foe.fallen:
				man.foe = fighters[_rng.randi() % fighters.size()]
			var there := _place_in_line(i, 1.0)
			if man.global_position.distance_to(there) > 9.0 and terrain.clear_run(man.global_position, there) >= Vector2(there.x - man.global_position.x, there.z - man.global_position.z).length() - 0.1:
				man.goal = there
	if leader.global_position.distance_to(centre) > float(rules.rules["too_far"]):
		rules.fall_back()
	if rules.phase == "over":
		_stand_down()


func fire() -> bool:
	## The Leader fires along his sights. A moving man shoots wide.
	if not rules.can_fire():
		return false
	var off := wander()
	var dir := -leader.camera.global_basis.z
	dir = dir.rotated(Vector3.UP, _rng.randfn(0.0, off)).rotated(leader.camera.global_basis.x, _rng.randfn(0.0, off))
	rules.leader_fires(mark(leader.camera.global_position, dir))
	ScenarioStage.gunshot(self, _muzzle(leader), 0.0)
	leader.kick = 2.4
	_show()
	return true


func wander() -> float:
	## How far off his mark he is likely to shoot, in radians.
	return 0.004 + leader.ground_speed() * 0.006


func _place_in_line(i: int, ahead: float) -> Vector3:
	## To the left and the right of the Leader by turns, a few yards apart.
	var side := _away.cross(Vector3.UP) * (1.0 if i % 2 else -1.0)
	var p := leader.global_position + side * (3.4 + 2.7 * (i / 2)) + _away * (ahead + 1.6 * sin(i * 2.3))
	return terrain.on_ground(p.x, p.z)


func _shot_at_us(shot: Dictionary) -> void:
	## It is fired now and arrives a moment after, whoever it was meant for.
	var man := fighters[int(shot["who"])]
	man.rise_to_fire()
	var told := int(shot["hit"]) >= 0
	var at: CorpsFigure = leader
	if not shot["at_leader"]:
		if told:
			at = party[rules.ours.find(rules.ours_hit[-1])]
			_doomed.append(at)
		else:
			var up := party.filter(func(p): return not p in _doomed)
			if not up.is_empty():
				at = up[_rng.randi() % up.size()]
	var flight := 0.5
	if man._armed():
		ScenarioStage.gunshot(self, _muzzle(man), 0.5)
		if at == leader and not told:
			_later(0.55, func(): Sounds.at(self, leader.global_position + Vector3(0, 1.6, 0), "whizz", -4.0))
	else:
		flight = _arrow(man, at, told)
	if told:
		var id := "" if at == leader else rules.ours_hit[-1]
		_later(flight, func(): _struck(at, id))


func _later(seconds: float, what: Callable) -> void:
	var tw := create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(what)


func _struck(at: CorpsFigure, id: String) -> void:
	Sounds.at(self, at.global_position + Vector3(0, 1.2, 0), "struck", 2.0)
	if at == leader:
		wounds = rules.leader_hits
		hurt = 1.0
		leader.kick = -3.5
		return
	if at is Fighter:
		at.fall(_lie_of(at.global_position))
	news.append(id)


func mark(from: Vector3, dir: Vector3) -> int:
	## Which of them a ball fired so would strike, or -1: the nearest whose body
	## the line passes through, if the ground does not stop it first.
	var best := -1
	var best_t := 130.0
	var flat := Vector2(dir.x, dir.z)
	if flat.length() < 0.1:
		return -1
	for i in fighters.size():
		var man := fighters[i]
		if man.fallen or not man.visible:
			continue
		var to := man.global_position - from
		var t := Vector2(to.x, to.z).dot(flat) / flat.length_squared()
		if t <= 1.0 or t >= best_t:
			continue
		var p := from + dir * t
		var aside := Vector2(p.x - man.global_position.x, p.z - man.global_position.z).length()
		var up := p.y - man.global_position.y
		if aside < 0.34 and up > 0.0 and up < (1.15 if man.low() else 1.8):
			best = i
			best_t = t
	if best >= 0:
		var along := 2.0
		while along < best_t - 1.0:
			var q := from + dir * along
			if terrain.height_at(q.x, q.z) > q.y:
				return -1
			along += 2.0
	return best


func status() -> String:
	match rules.phase:
		"breaking":
			return "They are breaking off. Hold your fire."
		"ceasing":
			return "Cease fire!"
	var load := "Loaded" if rules.reload <= 0.0 else "Loading, %d" % ceili(rules.reload)
	if wounds > 0:
		load = "%s   ·   %s" % ["You are hit" if wounds == 1 else "You are hit again, and will not stand a third", load]
	return "%s   ·   [%s] fire   ·   [%s] cease fire   ·   or fall back" % [load,
			GameInput.hint("fire"), GameInput.hint("cease_fire")]


func nearest_m() -> float:
	## How near the closest of them still on his feet is to the Leader.
	var best := INF
	for man in fighters:
		if is_instance_valid(man) and not man.fallen:
			best = minf(best, man.global_position.distance_to(leader.global_position))
	return best


func _show() -> void:
	for i in fighters.size():
		var man := fighters[i]
		if rules.theirs[i]["state"] == "down" and not man.fallen:
			man.fall(_lie_of(man.global_position))
		elif rules.phase == "breaking" and not man.fallen and not man.fleeing:
			_run(man)


func _lie_of(at: Vector3) -> Vector3:
	## The way up out of the ground there.
	var d := 0.9
	return Vector3(terrain.height_at(at.x - d, at.z) - terrain.height_at(at.x + d, at.z), 2.0 * d,
			terrain.height_at(at.x, at.z - d) - terrain.height_at(at.x, at.z + d)).normalized()


func _run(man: Fighter) -> void:
	man.fleeing = true
	man.goal = terrain.way_out(man.global_position, _away.rotated(Vector3.UP, _rng.randf_range(-0.25, 0.25)))


func _stand_down() -> void:
	for c in followers:
		c.engage = Vector3.INF
	leader.rifle_ready = false
	for man in party:   # and ours go back the way they came
		if man is Fighter and not man in _doomed:
			man.foe = null
			man.goal = terrain.way_out(man.global_position, -_away)
			get_tree().create_timer(14.0).timeout.connect(man.queue_free)
	for man in fighters:
		if not man.fallen:
			_run(man)
			get_tree().create_timer(14.0).timeout.connect(man.queue_free)


func _cover(from: Vector3) -> Vector3:
	## Somewhere beyond the centre, spread wide, that he can get to directly.
	var side := _away.cross(Vector3.UP)
	for attempt in 16:
		var p := centre + _away * _rng.randf_range(4.0, 32.0) + side * _rng.randf_range(-26.0, 26.0)
		if terrain.clear_run(from, p) >= Vector2(p.x - from.x, p.z - from.z).length() - 0.1:
			return terrain.on_ground(p.x, p.z)
	return from


func _muzzle(f: CorpsFigure) -> Vector3:
	return f.global_position + Vector3(0, 1.45, 0) + f._face_dir * 0.9


func _arrow(man: CorpsFigure, at: CorpsFigure, told: bool) -> float:
	## Most of them carry bows: an arrow comes over, and stands in the ground by
	## whoever it was meant for, unless it found him. Returns how long it flies.
	var from := man.global_position + Vector3(0, 1.45, 0)
	var to := terrain.on_ground(at.global_position.x + randf_range(-1.8, 1.8), at.global_position.z + randf_range(-1.8, 1.8))
	if told:
		to = at.global_position + Vector3(0, 1.15, 0)
	var arrow := Node3D.new()
	var shaft := Props.cylinder(0.006, 0.72, Color(0.62, 0.48, 0.32))
	shaft.rotation_degrees.x = 90.0
	arrow.add_child(shaft)
	for side in 2:
		var vane := Props.box(Vector3(0.045, 0.003, 0.13), Color(0.82, 0.78, 0.70), Vector3(0, 0, 0.29))
		vane.rotation_degrees.z = 90.0 * side
		arrow.add_child(vane)
	add_child(arrow)
	var rise := from.distance_to(to) * 0.07
	var place := func(t: float) -> void:
		var p := from.lerp(to, t) + Vector3(0, rise * 4.0 * t * (1.0 - t), 0)
		var ahead := (to - from) + Vector3(0, rise * 4.0 * (1.0 - 2.0 * t), 0)
		if ahead.length() > 0.01 and absf(ahead.normalized().y) < 0.99:
			arrow.global_transform = Transform3D(Basis.looking_at(ahead.normalized()), p)
	place.call(0.0)
	var fly := create_tween()
	var flight := maxf(0.15, from.distance_to(to) / 48.0)
	Sounds.at(self, from, "arrow", -2.0)
	fly.tween_method(place, 0.0, 1.0, flight)
	if not told:
		fly.tween_callback(func(): Sounds.at(self, to, "thud", -5.0))
		fly.tween_interval(40.0)
	fly.tween_callback(arrow.queue_free)
	return flight
