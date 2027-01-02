extends SceneTree
## How the Corps comes off a Leg, over many seeds: fit men, morale, shoes.
##   godot --headless --path godot -s tools/leg_trial.gd -- --region=council_bluff --runs=40


func _init() -> void:
	var region := "council_bluff"
	var runs := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--region="):
			region = a.substr(9)
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
	var leg: Dictionary = Region.load_region(region).data["leg"]
	var fit: Array[int] = []
	var why := {}
	for i in runs:
		var s := ExpeditionState.new()
		s.set_date("1804-08-04")
		var c := Corps.load_corps()
		c.rng.seed = 1000 + i
		Leg.live_until(s, c, Stores.load_manifest(), Leg.arrival(s, leg))
		fit.append(c.fit_count())
		for m in c.present():
			for k in m["conditions"]:
				var id := str(k.get("id", k)) if k is Dictionary else str(k)
				why[id] = int(why.get(id, 0)) + 1
	fit.sort()
	print("fit on arrival: worst %d, median %d, best %d" % [fit[0], fit[runs / 2], fit[-1]])
	for k in why:
		print("  %s: %.1f men a run" % [k, float(why[k]) / runs])
	quit()
