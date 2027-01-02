extends RefCounted
## The title's camp and the Opening (scripts/world/cutscene.gd) are data.

var t


func test_every_cutscene_runs_from_start_to_end():
	var terrain := Terrain.new(Region.load_region("council_bluff"))
	terrain.define_points()
	for id in ["title", "opening"]:
		var d := Cutscene.load_def(id)
		var was := -1.0
		for s in d["shots"]:
			t.check(float(s["at"]) > was, "%s: a shot at %s comes after the one before" % [id, s["at"]])
			was = float(s["at"])
			for what in ["from", "to", "look", "to_look"]:
				if s.has(what):
					t.check(s[what][0] == "boat" or terrain.points.has(str(s[what][0])), "%s: there is no %s" % [id, s[what][0]])
		var last: Dictionary = d["shots"][-1]
		t.check(last.get("end", false) or last.get("hold", false), "%s ends, or stays" % id)
		var till := 0.0
		for c in d["cues"]:
			t.check(float(c["at"]) >= till, "%s: %s is not said over another" % [id, c["id"]])
			till = float(c["until"])
			var words := str(c["text"]).split(" ").size()
			t.check(words / (till - float(c["at"])) < 3.2, "%s: there is time to read %s" % [id, c["id"]])
	terrain.free()


func test_what_a_region_was_crossed_for():
	## The Great Falls and the Pacific ("vista" in the Region's file).
	for id in ["great_falls", "fort_clatsop"]:
		var terrain := Terrain.new(Region.load_region(id))
		terrain.define_points()
		var v := terrain.region.feature("vista")
		t.check(not v.is_empty(), "%s has one" % id)
		var start: Vector3 = terrain.points["start"]
		for c in v["near"]:
			t.check(Vector2(start.x - float(c[0]), start.z - float(c[1])).length() > float(c[2]) + 50.0, "%s: he has to walk to it" % id)
		var d := Cutscene.load_def(str(v["cutscene"]))
		var was := -1.0
		for s in d["shots"]:
			t.check(float(s["at"]) > was, "%s: a shot at %s comes after the one before" % [id, s["at"]])
			was = float(s["at"])
			t.check(s.has("from") or s.has("face") or s.has("end"), "%s: the camera is somewhere at %s" % [id, s["at"]])
			for what in ["from", "to", "look", "to_look"]:
				if s.has(what):
					t.check(s[what][0] is float or terrain.points.has(str(s[what][0])), "%s: there is no %s" % [id, s[what][0]])
		t.check(d["shots"][-1].get("end", false), "%s ends" % id)
		for s in d["shots"]:
			for named: Array in s.get("roll", []):
				for did: Array in (named[2] if named.size() > 2 else []):
					t.check(_something_sets(str(did[0])), "%s: nothing sets %s" % [id, did[0]])
		for who in d["stand"]:
			var w: Array = d["stand"][who]
			t.check(terrain.height_at(float(w[0]), float(w[1])) > Terrain.WATER_Y, "%s: %s stands on dry ground" % [id, who])
		var till := 0.0
		for c in d["cues"]:
			t.check(float(c["at"]) >= till, "%s: %s is not said over another" % [id, c["id"]])
			till = float(c["until"])
			t.check(str(c["text"]).split(" ").size() / (till - float(c["at"])) < 3.2, "%s: there is time to read %s" % [id, c["id"]])
		terrain.free()


var _effects := ""


func _something_sets(flag: String) -> bool:
	if _effects == "":
		for f in DirAccess.get_files_at("res://data/scenarios"):
			if f.ends_with(".json"):
				for n in JSON.parse_string(FileAccess.get_file_as_string("res://data/scenarios/" + f)).get("nodes", {}).values():
					_effects += JSON.stringify(n.get("effects", []))
					for c in n.get("choices", []):
						_effects += JSON.stringify(c)
	return _effects.contains("\"flag\":\"%s\"" % flag)
