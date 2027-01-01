class_name Callers
extends Node3D
## The people an Errand is about, standing where it is taken up. An Errand names
## its speakers; whoever of them is not already walking with the Leader waits by
## the ring, and at any place the Errand sends him on to.
## "people" in its "errand" are others who are there and say nothing.
## A man is in one place at a time: if two Errands want Gass, he is at the nearer.

const SEEN := 75.0      # no nearer than this do they appear or go
const MOST := 3         # who speak, at one place
const STAND := [-0.5, 0.45, -1.3, 1.2, 0.0, -0.9, 0.85]   # round the far side of the ring
const NATION_OF := {"council_bluff": "oto", "spirit_mound": "yankton", "bad_river": "teton", "fort_mandan": "mandan", "great_falls": "mandan",
		"camp_fortunate": "shoshone", "weippe": "nimiipuu", "fort_clatsop": "clatsop"}
## Of a Nation, or nobody's soldier: what each is dressed as.
const OUTFITS := {"Charbonneau": "charbonneau", "Jusseaume": "trader", "Sacagawea": "sacagawea", "Woman": "NATION_woman"}

var main: Node
var _places: Array[Dictionary] = []   # {scenario, node ("" for where it begins), at, people: [Walker]}
var _next := 0.0


static func speakers(s: Scenario) -> Dictionary:
	## Who speaks at each place: "" is where the Errand is taken up, and the
	## others are nodes that wait for him to come somewhere.
	var out := {"": []}
	var todo := [[str(s.def["start"]), ""]]
	var seen := {}
	while not todo.is_empty():
		var step: Array = todo.pop_front()
		var id := str(step[0])
		var here := str(step[1])
		if seen.has(id) or not s.def["nodes"].has(id):
			continue
		seen[id] = true
		var n: Dictionary = s.def["nodes"][id]
		if str(n.get("wait", "")).begins_with("at:"):
			here = id
			out[here] = []
		for line in _lines(n):
			var who := str(line.get("speaker", ""))
			if who != "" and not who in out[here]:
				out[here].append(who)
		for c in n.get("choices", []):
			for way in ["next", "pass", "fail"]:
				if c.has(way):
					todo.append([c[way], here])
	return out


static func _lines(n: Dictionary) -> Array:
	var all: Array = n.get("lines", []).duplicate()
	for c in n.get("choices", []):
		for k in ["reply", "reply_pass", "reply_fail"]:
			all.append_array(c.get(k, []))
	return all.filter(func(l): return l is Dictionary)


static func outfit(who: String, region: String) -> String:
	var nation: String = NATION_OF.get(region, "")
	if OUTFITS.has(who):
		return str(OUTFITS[who]).replace("NATION", nation)
	if man_id(who) != "":
		return man_id(who)
	return nation + "_" + who.to_lower().replace(" ", "")


static func man_id(who: String) -> String:
	## "Sgt. Gass" is gass on the roll, and "Pvt. J. Field" j_field.
	var name := who
	for rank in ["Sgt. ", "Pvt. ", "Cpl. "]:
		name = name.trim_prefix(rank)
	name = name.to_lower().replace(". ", "_")
	return name if name in ROLL else ""


static var ROLL: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/corps.json"))["men"].map(func(m): return str(m["id"]))


func build(p_main: Node) -> void:
	name = "Callers"
	main = p_main
	var terrain: Terrain = main.terrain
	var with_him: Array = main.corps.values().map(func(f): return f.display_name)
	for s: Scenario in main.scenarios:
		if not main._offers.has(s.id):
			continue
		var ring: Vector3 = main._offers[s.id].position
		var by_place := speakers(s)
		if s.def["errand"].has("beasts"):
			add_child(_beasts(terrain, ring, s.def["errand"]["beasts"]))
		for node in by_place:
			var at := ring
			if node != "":
				at = terrain.points[str(s.def["nodes"][node]["wait"]).substr(3)]
			var people: Array[Walker] = []
			for who in by_place[node]:
				if who in with_him or who == "Lewis" or people.size() >= MOST:
					continue
				people.append(_stand(s, at, people.size(), outfit(who, terrain.region.id), who))
			if node == "":
				for part in s.def["errand"].get("people", []):
					for i in int(part.get("count", 1)):
						var w := _stand(s, at, people.size(), "%s%s" % [part["outfit"], "" if man_id(str(part["outfit"])) != "" else "_%d" % i], str(part["name"]))
						w.scale = Vector3.ONE * float(part.get("size", 1.0))
						people.append(w)
			if not people.is_empty():
				_places.append({"scenario": s, "node": node, "at": at, "people": people})


var _heard: Scenario
var _turning := 0.0
var _to := Vector3.ZERO


func _turn(delta: float) -> void:
	## He looks round at whoever has begun to speak to him.
	if main.scenario != _heard:
		_heard = main.scenario
		for place in _places:
			if place["scenario"] == _heard and place["node"] == "" and place["people"][0].visible:
				_to = place["at"] + (place["at"] - main.leader.global_position).limit_length(1.0) + _middle(place)
				_turning = 1.2
	if _turning > 0.0:
		_turning -= delta
		var way: Vector3 = _to - main.leader.global_position
		main.leader._yaw = lerp_angle_deg(main.leader._yaw, rad_to_deg(atan2(-way.x, -way.z)), clampf(delta * 5.0, 0.0, 1.0))


static func lerp_angle_deg(a: float, b: float, by: float) -> float:
	return rad_to_deg(lerp_angle(deg_to_rad(a), deg_to_rad(b), by))


static func _middle(place: Dictionary) -> Vector3:
	## From the ring to the midst of those standing by it.
	var sum := Vector3.ZERO
	for w in place["people"]:
		sum += w.position - place["at"]
	return sum / place["people"].size()


static func _beasts(terrain: Terrain, at: Vector3, spec: Dictionary) -> Node3D:
	## Horses brought up to be looked at: "horses" of them, and a "mule".
	var n := Node3D.new()
	var count := int(spec.get("horses", 0)) + int(spec.get("mule", 0))
	var out := at - terrain.points["start"] as Vector3
	for i in count:
		var beast := Wildlife.horse(hash(at) + i * 7, true)
		var a: float = atan2(out.x, out.z) + (i - (count - 1) * 0.5) * 0.42 + (0.55 if count == 1 else 0.0)
		var p := terrain.on_ground(at.x + sin(a) * 6.5, at.z + cos(a) * 6.5)
		beast.position = p
		beast.rotation.y = a + 0.9 + 0.5 * sin(i * 2.1)
		if i >= int(spec.get("horses", 0)):
			beast.scale *= 0.86
		n.add_child(beast)
	return n


func _stand(s: Scenario, at: Vector3, place: int, key: String, who: String) -> Walker:
	var terrain: Terrain = main.terrain
	var w := Walker.new()
	w.setup(key, who, Color(0.45, 0.36, 0.25).lerp(Color(0.28, 0.32, 0.40), fposmod(hash(key) * 0.137, 1.0)), man_id(who) != "" and hash(key) % 3 != 0)
	# On the far side of the ring from where he will be coming from.
	# Or on the side of whatever they stand before ("behind").
	var out: Vector3 = at - terrain.points["start"]
	if s.def["errand"].has("behind"):
		out = terrain.points[str(s.def["errand"]["behind"])] - at
	var a: float = atan2(out.x, out.z) + STAND[place % STAND.size()]
	var off := 2.3 + 0.5 * (place % 2) + (1.3 if place >= 4 else 0.0)
	w.position = terrain.on_ground(at.x + sin(a) * off, at.z + cos(a) * off) + Vector3(0, 0.1, 0)
	w.face_toward = at
	add_child(w)
	_show(w, false)
	return w


func _process(delta: float) -> void:
	_turn(delta)
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.4
	var here: Vector3 = main.leader.global_position
	var taken := {}   # who is somewhere already
	for stage in main.get_children():
		if stage is ScenarioStage:
			for w in stage.cast:
				taken[w.display_name] = true
	_places.sort_custom(func(a, b): return here.distance_squared_to(a["at"]) < here.distance_squared_to(b["at"]))
	for place in _places:
		var near := here.distance_to(place["at"]) < SEEN
		var wanted := near and _wanted(place)
		for w: Walker in place["people"]:
			var on: bool = (wanted or (w.visible and here.distance_to(place["at"]) < 30.0)) and not taken.has(w.display_name) and _can_come(w)
			if on:
				taken[w.display_name] = true
			if on:
				w.face_toward = here if here.distance_to(w.global_position) < 14.0 else place["at"]
			if on != w.visible:
				_show(w, on)


func _wanted(place: Dictionary) -> bool:
	var s: Scenario = place["scenario"]
	if s == main.scenario or s in main.afoot:
		return place["node"] == "" and s == main.scenario or place["node"] == s.node_id
	return place["node"] == "" and main._offers[s.id].visible


func _can_come(w: Walker) -> bool:
	## The dead, the lost and those gone home do not stand about.
	var id := man_id(w.display_name)
	return id == "" or main.the_corps.man(id).get("status", "") == "present"


static func _show(w: Walker, on: bool) -> void:
	w.visible = on
	w.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED   # and nobody walks into him
