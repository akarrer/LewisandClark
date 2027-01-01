class_name Skirmish
extends RefCounted
## A fight with people: who fires, who is hit, when it stops, and what it costs
## (ADR-0019, docs/design/skirmishes.md). Only a Scenario starts one. This knows
## nothing of where anyone stands; scripts/world/skirmish_field.gd stages it.

const DATA := "res://data/skirmishes.json"

## "fighting" -> "ceasing" (the captain has called it off) or "breaking" (they
## are running) -> "over".
var phase := "fighting"
## "drove_off", "ceased", "fell_back" or "beaten", once it is over.
var outcome := ""
var def := {}
var rules := {}
## Each of theirs: "up", "down" or "gone"; and the seconds to his next shot.
var theirs: Array[Dictionary] = []
var ours: Array[String] = []
var ours_hit: Array[String] = []
var leader_hits := 0
## Men shot by the Leader after they had turned to run.
var in_the_back := 0
var reload := 0.0
var rng := RandomNumberGenerator.new()
var _ours_next: Array[float] = []
var _left := 0.0


static func data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA))


static func open(id: String, corps: Corps, p_rng: RandomNumberGenerator = null) -> Skirmish:
	var s := Skirmish.new()
	var all := data()
	s.def = all["skirmishes"][id]
	s.rules = all["rules"]
	if p_rng != null:
		s.rng = p_rng
	for i in int(s.def["theirs"]):
		s.theirs.append({"state": "up", "next": s._wait("theirs_every") * s.rng.randf_range(0.5, 1.0)})
	for m in s.def["party"]:
		var man := corps.man(str(m))
		if not man.is_empty() and man["status"] == "present" and corps.is_fit(man):
			s.ours.append(str(m))
			s._ours_next.append(s._wait("ours_every") * s.rng.randf_range(0.4, 1.0))
	return s


func down() -> int:
	return theirs.filter(func(t): return t["state"] == "down").size()


func tick(delta: float, exposure := 1.0, loading := true) -> Array[Dictionary]:
	## Live ``delta`` seconds of it. ``exposure`` is how good a mark the Leader
	## makes; ``loading`` is false while he runs. Returns the shots fired:
	## {"by": "ours"/"theirs", "who", "hit", "at_leader"}.
	var shots: Array[Dictionary] = []
	if phase == "over":
		return shots
	if loading:
		reload = maxf(0.0, reload - delta)
	if phase != "fighting":
		_left -= delta
		if _left <= 0.0:
			_over("ceased" if phase == "ceasing" else "drove_off")
			return shots
	if phase == "fighting":
		for i in ours.size():
			_ours_next[i] -= delta
			if _ours_next[i] <= 0.0 and not ours[i] in ours_hit:
				_ours_next[i] = _wait("ours_every")
				var mark := _one_of_theirs() if rng.randf() < float(rules["ours_hit"]) else -1
				shots.append({"by": "ours", "who": i, "hit": mark, "at_leader": false})
				if mark >= 0:
					_fell(mark)
	if phase != "breaking":
		for i in theirs.size():
			var t := theirs[i]
			if t["state"] != "up":
				continue
			t["next"] -= delta
			if t["next"] <= 0.0:
				t["next"] = _wait("theirs_every")
				shots.append(_their_shot(i, exposure))
				if phase == "over":
					break
	return shots


func can_fire() -> bool:
	return reload <= 0.0 and phase in ["fighting", "breaking"]


func leader_fires(mark: int) -> bool:
	## He fires, at the man he has in his sights or at nothing (-1).
	if not can_fire():
		return false
	reload = float(rules["reload"])
	if mark >= 0 and theirs[mark]["state"] == "up":
		if phase == "breaking":
			in_the_back += 1
			theirs[mark]["state"] = "down"
		else:
			_fell(mark)
	return true


func cease() -> void:
	## The captain calls it off. They take a few seconds to believe it.
	if phase == "fighting":
		phase = "ceasing"
		_left = float(rules["ceasing"])


func fall_back() -> void:
	if phase in ["fighting", "ceasing"]:
		_over("fell_back")


func settle(world: Dictionary) -> void:
	## What it did, written into the Corps, the Stores and the Nation's regard.
	var state: ExpeditionState = world["state"]
	var corps: Corps = world["corps"]
	var nation := str(def["nation"])
	var killed := roundi(ceilf(down() * float(rules["killed_share"])))
	state.flags["fight_" + outcome] = true
	if killed > 0:
		state.flags["fight_blood"] = true
	world["stores"].take("powder", float(rules["powder"]))
	corps.hearten(Reputation.deed(state, "blood" if killed > 0 else "threat", nation))
	if in_the_back > 0:
		corps.hearten(Reputation.deed(state, "pursuit", nation))
	if leader_hits > 0:
		var lewis := corps.man("lewis")
		lewis["health"] = maxf(10.0, float(lewis["health"]) - 22.0 * leader_hits)
		corps.add_condition(lewis, "wounded")
	var dead: Array[String] = []
	var hurt: Array[String] = []
	for id in ours_hit:
		var m := corps.man(id)
		if rng.randf() < float(rules["our_killed_share"]):
			corps.killed(m)
			dead.append(corps.short_name(m))
		else:
			m["health"] = maxf(5.0, float(m["health"]) - rng.randf_range(25.0, 45.0))
			corps.add_condition(m, "wounded")
			hurt.append(corps.short_name(m))
	state.add_journal(_journal(Reputation.nation_name(nation), killed, dead, hurt))


func _journal(nation: String, killed: int, dead: Array[String], hurt: Array[String]) -> String:
	var how: String = {"drove_off": "They drew off, and left us the ground.", "ceased": "I had the firing stopped.",
			"fell_back": "We drew off to the boats.", "beaten": "We could not hold, and got away to the boats as we could."}[outcome]
	var said := "This day there was firing between our party and the %s. %s" % [nation, how]
	said += " %s of their people %s dead." % [["None", "One", "Two", "Three", "Four", "Five", "Six"][mini(killed, 6)], "is" if killed == 1 else "are"]
	if in_the_back > 0:
		said += " Some were shot as they ran, and by my own hand."
	if not dead.is_empty():
		said += " Of ours we have lost %s." % " and ".join(dead)
	if not hurt.is_empty():
		said += " %s %s wounded." % [" and ".join(hurt), "is" if hurt.size() == 1 else "are"]
	return said


func _their_shot(i: int, exposure: float) -> Dictionary:
	var shot := {"by": "theirs", "who": i, "hit": -1, "at_leader": rng.randf() < float(rules["at_leader"])}
	var chance := float(rules["theirs_hit"]) * (0.5 if phase == "ceasing" else 1.0)
	if shot["at_leader"]:
		if rng.randf() < chance * 2.0 * exposure:
			shot["hit"] = 0
			leader_hits += 1
			if leader_hits >= int(rules["leader_falls_at"]):
				_over("beaten")
	elif rng.randf() < chance:
		var standing := ours.filter(func(m): return not m in ours_hit)
		if not standing.is_empty():
			shot["hit"] = 0
			ours_hit.append(standing[rng.randi() % standing.size()])
			if ours_hit.size() >= int(def["ours_break_at"]):
				_over("beaten")
	return shot


func _one_of_theirs() -> int:
	var up: Array[int] = []
	for i in theirs.size():
		if theirs[i]["state"] == "up":
			up.append(i)
	return up[rng.randi() % up.size()] if not up.is_empty() else -1


func _fell(i: int) -> void:
	theirs[i]["state"] = "down"
	if phase == "fighting" and down() >= int(def["break_at"]):
		phase = "breaking"
		_left = float(rules["breaking"])


func _over(how: String) -> void:
	phase = "over"
	outcome = how


func _wait(key: String) -> float:
	return rng.randf_range(float(rules[key][0]), float(rules[key][1]))
