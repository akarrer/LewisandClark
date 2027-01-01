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
