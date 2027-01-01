extends RefCounted
## Skirmishes: the only fights with people, and what keeps them controlled.

var t


func _world() -> Dictionary:
	return {"state": ExpeditionState.new(), "corps": Corps.load_corps(), "stores": Stores.load_manifest()}


func _open(w: Dictionary, seed: int, id := "oto_fire") -> Skirmish:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return Skirmish.open(id, w["corps"], rng)


func _run(s: Skirmish, seconds := 300.0) -> float:
	var clock := 0.0
	while s.phase != "over" and clock < seconds:
		s.tick(0.1)
		clock += 0.1
	return clock


func test_a_fight_ends_by_itself_and_nobody_is_wiped_out():
	var lasted: Array[float] = []
	for i in 60:
		var s := _open(_world(), i)
		lasted.append(_run(s))
		t.eq(s.phase, "over", "seed %d ends" % i)
		t.check(s.down() <= int(s.def["break_at"]), "they break off at their losses, not after")
		t.check(s.ours_hit.size() <= int(s.def["ours_break_at"]), "and so do we")
	lasted.sort()
	t.check(lasted[30] > 20.0 and lasted[30] < 120.0, "a fight lasts a minute or so: %.0f s" % lasted[30])


func test_cease_fire_stops_it_within_seconds():
	var s := _open(_world(), 1)
	s.cease()
	t.check(not s.can_fire(), "the Leader's own rifle is grounded first")
	t.check(_run(s) < 6.0, "and it is over in seconds")
	t.eq(s.outcome, "ceased")


func test_he_must_load_between_shots():
	var s := _open(_world(), 1)
	t.check(s.leader_fires(-1), "the first is loaded")
	t.check(not s.leader_fires(0), "the second is not")
	s.tick(8.0, 0.0, false)
	t.check(s.reload > 0.0, "nor is it loaded at a run")


func test_shooting_men_as_they_run_is_a_deed_of_its_own():
	for chase in [false, true]:
		var w := _world()
		var s := _open(w, 2)
		for i in int(s.def["break_at"]):
			s.reload = 0.0
			s.leader_fires(i)
		t.eq(s.phase, "breaking", "they break off")
		if chase:
			s.reload = 0.0
			s.leader_fires(9)
		_run(s)
		s.settle(w)
		t.eq(s.outcome, "drove_off")
		t.eq(Reputation.count(w["state"], "pursuit"), 1 if chase else 0, "pursuit")
		t.check(Reputation.standing(w["state"], "oto_missouria") <= (-65 if chase else -50), "and the Nation is closed to us")


func test_the_hurt_are_hurt_and_the_dead_are_dead():
	for i in 40:
		var w := _world()
		var s := _open(w, i)
		_run(s)
		s.settle(w)
		for id in s.ours_hit:
			var m: Dictionary = w["corps"].man(id)
			t.check(m["status"] == "dead" or w["corps"].has_condition(m, "wounded"), "%s carries it" % id)
		t.check(w["corps"].man("lewis")["status"] == "present", "the Leader lives")
		t.check(w["corps"].man("floyd")["status"] == "present", "and no fight takes Floyd before his day")
		w["corps"].pass_day({"ended": "1804-08-03"}, w["stores"])


func test_only_a_scenario_choice_leads_to_one():
	var asked := {}
	var all: Dictionary = Skirmish.data()["skirmishes"]
	for id in Scenario.all_ids():
		var s := Scenario.load_scenario(id)
		for nid in s.def["nodes"]:
			var wait := str(s.def["nodes"][nid].get("wait", ""))
			if not wait.begins_with("skirmish:"):
				continue
			var sk := wait.substr(9)
			asked[sk] = true
			t.check(all.has(sk), "%s: no Skirmish %s" % [id, sk])
			t.check(str(s.def["start"]) != nid, "%s opens on a fight nobody chose" % id)
			t.eq(str(all[sk]["nation"]), str(s.def["nation"]), "%s: the Nation fought" % id)
			var r := Region.load_region(str(s.def["when"]["region"]))
			t.check(r.points.any(func(p): return p["name"] == all[sk]["at"]), "%s: fought at no place" % id)
			# Whoever can start it can also walk away without it.
			for other in s.def["nodes"].values():
				var cs: Array = other.get("choices", [])
				if cs.any(func(c): return nid in [c.get("next", ""), c.get("fail", "")]):
					t.check(cs.any(func(c): return not nid in [c.get("next", ""), c.get("fail", "")]), "%s: no way out of %s" % [id, nid])
	for sk in all:
		t.check(asked.has(sk), "nothing leads to Skirmish %s" % sk)
		for m in all[sk]["party"]:
			t.check(not Corps.load_corps().man(str(m)).is_empty(), "%s: no such man as %s" % [sk, m])


func test_they_have_somewhere_to_run():
	# The bluff face once stopped them all where they stood.
	var all: Dictionary = Skirmish.data()["skirmishes"]
	for id in all:
		var terrain := Terrain.new(Region.load_region({"oto_fire": "council_bluff", "yankton_council": "spirit_mound", "teton_cable": "bad_river", "sled_horses": "fort_mandan", "lemhi_forks": "camp_fortunate", "camas_ground": "weippe", "clatsop_beach": "fort_clatsop"}[id]))
		terrain.define_points()
		var at: Vector3 = terrain.points[str(all[id]["at"])]
		# From anywhere they may be standing, whichever side the Corps came from.
		var tried := 0
		var stuck: Array[String] = []
		for side in 8:
			var away := Vector3.FORWARD.rotated(Vector3.UP, TAU * side / 8.0)
			for dx in range(-24, 25, 6):
				for dz in range(-24, 25, 6):
					var from := terrain.on_ground(at.x + dx, at.z + dz)
					if not terrain.is_dry(from.x, from.z):
						continue
					tried += 1
					if terrain.way_out(from, away).distance_to(from) < 30.0:
						stuck.append("%d,%d" % [dx, dz])
		t.check(tried > 400, "%s: dry ground round it" % id)
		t.check(stuck.size() <= tried / 50, "%s: no way out %d times of %d, from %s" % [id, stuck.size(), tried, stuck.slice(0, 6)])
		terrain.free()
