class_name SkirmishField
extends Node3D
## A Skirmish staged on the ground: where they take cover, the smoke, what the
## Leader's sights are on. The rules are scripts/rules/skirmish.gd.

var rules: Skirmish
var terrain: Terrain
var leader: Leader
var followers: Array[Follower] = []
var fighters: Array[Fighter] = []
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
		man.setup("%s_%d" % [str(p_rules.def["nation"]).get_slice("_", 0), i], "", Color(0.45, 0.36, 0.25), false)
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
			if not followers.is_empty():
				ScenarioStage.gunshot(self, _muzzle(followers[int(shot["who"]) % followers.size()]), 0.0)
		else:
			var man := fighters[int(shot["who"])]
			man.rise_to_fire()
			if man._armed():
				ScenarioStage.gunshot(self, _muzzle(man), 0.5)
	_show()
	_shift -= delta
	if _shift <= 0.0 and rules.phase == "fighting":
		# Now and then one of them goes to a better place.
		_shift = _rng.randf_range(2.0, 4.0)
		var who := fighters[_rng.randi() % fighters.size()]
		if not who.fallen:
			who.goal = _cover(who.global_position)
	if leader.global_position.distance_to(centre) > float(rules.rules["too_far"]):
		rules.fall_back()
	if rules.phase == "over":
		_stand_down()


func fire() -> bool:
	## The Leader fires along his sights. A moving man shoots wide.
	if not rules.can_fire():
		return false
	var off := 0.004 + leader.ground_speed() * 0.006
	var dir := -leader.camera.global_basis.z
	dir = dir.rotated(Vector3.UP, _rng.randfn(0.0, off)).rotated(leader.camera.global_basis.x, _rng.randfn(0.0, off))
	rules.leader_fires(mark(leader.camera.global_position, dir))
	ScenarioStage.gunshot(self, _muzzle(leader), 0.0)
	_show()
	return true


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
	return "%s   ·   [%s] fire   ·   [%s] cease fire   ·   or fall back to the boats" % [load,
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
