extends RefCounted
## Errands: Scenarios nobody has to play, taken up at a place in the Region.

var t

const AT_LEAST := 5  # Errands in every finished Region, not counting the way out


func _errands() -> Array[Scenario]:
	var out: Array[Scenario] = []
	for id in Scenario.all_ids():
		var s := Scenario.load_scenario(id)
		if s.is_errand():
			out.append(s)
	return out


func test_errands_are_taken_up_at_places_he_can_walk_to():
	var by_region := {}
	for s in _errands():
		if s.def["when"].has("region"):
			by_region.get_or_add(str(s.def["when"]["region"]), []).append(s)
	for region in by_region:
		var terrain := Terrain.new(Region.load_region(region))
		terrain.define_points()
		var reached := terrain.reach(terrain.points["start"], 1400.0)
		for s in by_region[region]:
			var places: Array[String] = [str(s.def["errand"]["at"])]
			for nid in s.def["nodes"]:
				var wait := str(s.def["nodes"][nid].get("wait", ""))
				t.check(wait != "arrival", "%s.%s: an Errand cannot bring on a cast" % [s.id, nid])
				if wait.begins_with("at:"):
					places.append(wait.substr(3))
			for place in places:
				t.check(terrain.points.has(place), "%s: no place %s in %s" % [s.id, place, region])
				var p: Vector3 = terrain.points.get(place, Vector3.ZERO)
				t.check(Terrain.reaches(reached, p.x, p.z), "%s: %s cannot be walked to" % [s.id, place])
			var off: Array = terrain.region.data.get("rings", {}).get(s.id, s.def["errand"].get("offset", [0, 0]))
			var at: Vector3 = terrain.points.get(places[0], Vector3.ZERO)
			t.check(Terrain.reaches(reached, at.x + float(off[0]), at.z + float(off[1])), "%s: its ring is out of reach" % s.id)
		terrain.free()


func test_every_region_with_a_way_out_has_errands_enough():
	for f in DirAccess.get_files_at(Region.DIR):
		if not f.ends_with(".json"):
			continue
		var r := Region.load_region(f.get_basename())
		if not r.data.has("leg"):
			continue
		var n := 0
		var out := 0
		for s in _errands():
			if str(s.def["when"].get("region", "")) == r.id:
				if s.id.begins_with("set_out"):
					out += 1
				else:
					n += 1
		t.check(n >= AT_LEAST, "%s has %d Errands" % [r.id, n])
		t.eq(out, 1, "%s: ways out" % r.id)


func test_rings_do_not_lie_on_one_another():
	var at := {}
	for s in _errands():
		var off: Array = s.def["errand"].get("offset", [0, 0])
		var where := "%s/%s" % [s.def["when"].get("region", "any"), s.def["errand"]["at"]]
		for other in at.get(where, []):
			t.check(Vector2(off[0], off[1]).distance_to(other) > 8.0, "%s: its ring lies on another at %s" % [s.id, where])
		at.get_or_add(where, []).append(Vector2(off[0], off[1]))


func test_rings_a_region_places_itself_are_clear_of_each_other():
	for f in DirAccess.get_files_at(Region.DIR):
		var rings: Dictionary = Region.load_region(f.get_basename()).data.get("rings", {}) if f.ends_with(".json") else {}
		var ids := rings.keys()
		for i in ids.size():
			t.check(Scenario.load_scenario(ids[i]).is_errand(), "%s: %s is an Errand" % [f, ids[i]])
			for j in i:
				var gap := Vector2(rings[ids[i]][0], rings[ids[i]][1]).distance_to(Vector2(rings[ids[j]][0], rings[ids[j]][1]))
				t.check(gap > 3.2, "%s: %s lies on %s" % [f, ids[i], ids[j]])


func test_an_errand_put_off_can_be_taken_up_again():
	var w := _world("council_bluff")
	var s := Scenario.load_scenario("goodrich_line")
	t.check(s.offered(w["state"], "council_bluff", w), "Goodrich is asking")
	t.check(not s.due(w["state"], "council_bluff", w), "but it never starts by itself")
	s.begin(w)
	s.choose(2, w, 0.0)
	t.check(s.done and s.offered(w["state"], "council_bluff", w), "put off, he asks again")
	s.begin(w)
	t.check(not s.done, "and it opens afresh")


func test_shannon_comes_back_or_does_not():
	for roll in [0.0, 0.99]:
		var w := _world("spirit_mound")
		var s := Scenario.load_scenario("shannons_trail")
		s.begin(w)
		s.choose(0, w, 0.0)
		t.eq(w["corps"].man("shannon")["status"], "away", "he is out")
		s.resume(w)
		s.choose(0, w, roll)
		t.eq(w["corps"].man("shannon")["status"], "present" if roll == 0.0 else "missing", "at a roll of %s" % roll)


func test_every_scenario_can_be_played_to_an_end():
	## Forty random ways through each: no dead end, no choice list left empty.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1804
	for id in Scenario.all_ids():
		var s := Scenario.load_scenario(id)
		for run in 40:
			var w := _world(str(s.def["when"].get("region", "council_bluff")))
			for nation in ["oto_missouria", "yankton", "teton", "mandan_hidatsa", "shoshone", "nez_perce", "clatsop_chinook"]:
				w["state"].standing[nation] = rng.randi_range(-90, 60)
			if rng.randf() < 0.5:
				w["corps"].man("la_liberte")["status"] = "missing"
			if rng.randf() < 0.3:
				Reputation.deed(w["state"], "blood", "oto_missouria")
			s.begin(w)
			var steps := 0
			while not s.done and steps < 30:
				steps += 1
				if s.waits_for() != "":
					s.resume(w)
					if s.done:
						break
				var open := s.choices(w).filter(func(c): return c["available"])
				t.check(not open.is_empty(), "%s.%s: nothing can be chosen" % [id, s.node_id])
				if open.is_empty():
					break
				s.choose(int(open[rng.randi() % open.size()]["index"]), w, rng.randf())
			t.check(s.done, "%s does not end" % id)


func _world(region: String) -> Dictionary:
	var state := ExpeditionState.new()
	var corps := Corps.load_corps()
	state.minute_of_day = 12 * 60
	if region == "spirit_mound":
		state.set_date("1804-08-26")
		corps.man("floyd")["status"] = "dead"
	elif region == "bad_river":
		state.set_date("1804-09-25")
		corps.man("floyd")["status"] = "dead"
	elif region == "weippe":
		state.set_date("1805-09-28")
		corps.man("floyd")["status"] = "dead"
		corps.horses = 27
	elif region == "fort_clatsop":
		state.set_date("1806-03-18")
		corps.man("floyd")["status"] = "dead"
	elif region == "camp_fortunate":
		state.set_date("1805-08-18")
		corps.man("floyd")["status"] = "dead"
		corps.horses = 12
	elif region == "great_falls":
		state.set_date("1805-06-20")
		corps.man("floyd")["status"] = "dead"
	elif region == "fort_mandan":
		state.set_date("1804-12-07")
		corps.man("floyd")["status"] = "dead"
	state.region_day_one = state.day_number()
	return {"state": state, "corps": corps, "stores": Stores.load_manifest()}

func test_everybody_who_speaks_in_an_errand_can_be_dressed_and_stood_there():
	## People used to speak out of an empty beach (scripts/world/callers.gd).
	for s in _errands():
		var region := str(s.def["when"].get("region", "council_bluff"))
		var places := Callers.speakers(s)
		t.check(places.has(""), "%s begins somewhere" % s.id)
		for place in places:
			for who in places[place]:
				var key := Callers.outfit(who, region)
				var known: bool = Callers.man_id(who) != "" or key in ["charbonneau", "trader", "sacagawea"] or key.get_slice("_", 0) in CorpsFigure.NATIONS
				t.check(known, "%s: nobody knows how to dress %s (%s)" % [s.id, who, key])
				if " " in who and who.get_slice(" ", 0) in ["Sgt.", "Pvt.", "Cpl."]:
					t.check(Callers.man_id(who) != "", "%s: %s is not on the roll" % [s.id, who])

func test_everybody_who_speaks_in_a_dated_scenario_can_be_sent_for():
	var seen := 0
	for file in DirAccess.get_files_at("res://data/scenarios"):
		if not file.ends_with(".json"):
			continue
		var def: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios/" + file))
		if def.has("errand"):
			continue
		var cast := []
		for c in def.get("cast", []):
			cast.append(c.get("name", ""))
		var region := str(def.get("when", {}).get("region", "council_bluff"))
		for nid in def["nodes"]:
			for line in def["nodes"][nid].get("lines", []):
				var who := str(line.get("speaker", ""))
				if who in ["", "Lewis"] or who in cast:
					continue
				seen += 1
				var key := Callers.outfit(who, region)
				var known: bool = Callers.man_id(who) != "" or key in ["charbonneau", "trader", "sacagawea"] or key.get_slice("_", 0) in CorpsFigure.NATIONS
				t.check(known, "%s: nobody knows how to dress %s (%s)" % [file, who, key])
	t.check(seen > 20, "the dated Scenarios were read (%d lines)" % seen)

func test_what_an_errand_points_at_can_be_built():
	for s in _errands():
		for kind in s.def["errand"].get("things", []):
			t.check(str(kind) in Things.KINDS, "%s: nobody can build a %s" % [s.id, kind])


func test_the_map_names_places_that_are_in_its_region():
	var map: GDScript = load("res://scripts/ui/map_screen.gd")
	for id in map.IN_REGION:
		var terrain := Terrain.new(Region.load_region(id))
		terrain.define_points()
		for key in map.IN_REGION[id]:
			t.check(terrain.points.has(key), "%s has no %s to put on the map" % [id, key])
		terrain.free()
	t.eq(map.names("fort_clatsop")["fort"], "Fort Clatsop")


func test_names_on_the_map_keep_off_each_other():
	var map: GDScript = load("res://scripts/ui/map_screen.gd")
	var written: Array[Rect2] = []
	for p in [Vector2(400, 400), Vector2(405, 403), Vector2(398, 410), Vector2(790, 400)]:
		var at: Vector2 = map._clear_place(p, Vector2(120, 24), written)
		var r := Rect2(at, Vector2(120, 24))
		t.check(not written.any(func(w): return w.intersects(r)), "%s is clear of the rest" % p)
		t.check(at.x + 120.0 <= 800.0, "%s is on the sheet" % p)
		written.append(r)


func test_a_woman_of_any_nation_wears_a_womans_dress():
	for nation in CorpsFigure.NATIONS:
		for i in 6:
			var w := CorpsFigure.new()
			w.key = "%s_woman_%d" % [nation, i]
			t.check(w._cut().begins_with("dress") or w._cut().begins_with("bark"), "%s wears %s" % [w.key, w._cut()])
			w.free()
