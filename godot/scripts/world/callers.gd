class_name Callers
extends Node3D
## The people an Errand is about, standing where it is taken up. An Errand names
## its speakers; whoever of them is not already walking with the Leader waits by
## the ring, and at any place the Errand sends him on to.
## "people" in its "errand" are others who are there and say nothing.
## A dated Scenario finds the Leader wherever he is, so there its speakers come to
## him, and go back to their work when it is over.
## A man is in one place at a time: if two Errands want Gass, he is at the nearer.

const SEEN := 75.0      # no nearer than this do they appear or go
const MOST := 3         # who speak, at one place
const STAND := [-0.5, 0.45, -1.3, 1.2, 0.0, -0.9, 0.85]   # round the far side of the ring
const NATION_OF := {"council_bluff": "oto", "spirit_mound": "yankton", "bad_river": "teton", "fort_mandan": "mandan", "great_falls": "mandan",
		"camp_fortunate": "shoshone", "weippe": "nimiipuu", "fort_clatsop": "clatsop"}
## Of a Nation, or nobody's soldier: what each is dressed as.
const OUTFITS := {"Charbonneau": "charbonneau", "Jusseaume": "trader", "Fairfong": "trader", "Sacagawea": "sacagawea", "Woman": "NATION_woman"}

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
		for kind in s.def["errand"].get("things", []):
			var thing := Things.lay(terrain, ring, ring - terrain.points["start"], str(kind))
			add_child(thing)
			_clear_grass.call_deferred(thing.get_meta("bare"))   # it is sown after this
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
						# One of several with the one name: her being here does
						# not mean the rest are not.
						w.set_meta("one_of", int(part.get("count", 1)) > 1)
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


func _clear_grass(patches: PackedVector3Array) -> void:
	for grass in main.get_children():
		if grass is GrassField:
			grass.clear(patches)


func _process(delta: float) -> void:
	_turn(delta)
	# Nobody's hat fills the picture as he goes by.
	var eye: Vector3 = main.leader.camera.global_position
	for w: Walker in _come + _going.map(func(g): return g["who"]):
		if is_instance_valid(w):
			w.visible = eye.distance_to(w.global_position + Vector3(0, 1.5, 0)) > 1.8
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.4
	var here: Vector3 = main.leader.global_position
	var taken := {}   # who is somewhere already
	_send_for(here)
	for w: Walker in _come:
		taken[w.display_name] = true
	for stage in main.get_children():
		if stage is ScenarioStage:
			for w in stage.cast:
				taken[w.display_name] = true
	_places.sort_custom(func(a, b): return here.distance_squared_to(a["at"]) < here.distance_squared_to(b["at"]))
	for place in _places:
		var near := here.distance_to(place["at"]) < SEEN
		var wanted := near and _wanted(place)
		for w: Walker in place["people"]:
			var on: bool = (wanted or (w.visible and here.distance_to(place["at"]) < 30.0)) and (w.get_meta("one_of", false) or not taken.has(w.display_name)) and _can_come(w)
			if on:
				taken[w.display_name] = true
			if on:
				w.face_toward = here if here.distance_to(w.global_position) < 14.0 else place["at"]
			if on != w.visible:
				_show(w, on)


var _come: Array[Walker] = []    # sent for, and with him now
var _going: Array[Dictionary] = []   # {who, by}: on the way back, until then


func _send_for(here: Vector3) -> void:
	var s: Scenario = main.scenario
	var playing: bool = s != null and not s.is_errand() and not main._scenario_waiting
	if playing:
		for line in _lines(s.node()):
			var who := str(line.get("speaker", ""))
			if who != "" and who != "Lewis" and not _about(who, here) and _come.size() < 4:
				_come.append(_call(who, here))
		for i in _come.size():
			var w := _come[i]
			w.face_toward = here
			if here.distance_to(w.global_position) > 5.0:
				var a: float = w.get_meta("from") + [0.0, 0.8, -0.8, 1.6][i]
				w.route.assign([main.terrain.on_ground(here.x + sin(a) * 2.6, here.z + cos(a) * 2.6)])
	elif s == null or s.is_errand() or main._fighting():
		for w in _come:
			var off := (w.global_position - here).normalized() * 60.0
			if main._fighting():   # out of the line of fire, each to his own side
				var back: Vector3 = main.leader.camera.global_basis.z * Vector3(1, 0, 1)
				off = back.normalized() * (60.0 if w.nation() == "" else -60.0)
				w.pace = 4.6
			w.face_toward = Vector3.INF
			w.route.assign([main.terrain.on_ground(here.x + off.x, here.z + off.z)])
			_going.append({"who": w, "by": Time.get_ticks_msec() + 30000})
		_come.clear()
	for g in _going.duplicate():
		if here.distance_to(g["who"].global_position) > 42.0 or Time.get_ticks_msec() > int(g["by"]):
			g["who"].queue_free()
			_going.erase(g)


func _about(who: String, here: Vector3) -> bool:
	## Whether he is here to say it: with the Leader, on the stage, or at a ring close by.
	if man_id(who) != "" and main.the_corps.man(man_id(who)).get("status", "") != "present":
		return true   # nobody to send for
	for f in main.corps.values() + _come:
		if f.display_name == who:
			return true
	for stage in main.get_children():
		if stage is ScenarioStage:
			for w in stage.cast:
				if w.display_name == who:
					return true
	for place in _places:
		for w in place["people"]:
			if w.display_name == who and w.visible and here.distance_to(w.global_position) < 12.0:
				return true
	return false


func _call(who: String, here: Vector3) -> Walker:
	## From behind the Leader's shoulder, out of the picture, at a good walk.
	var back: Vector3 = main.leader.camera.global_basis.z
	var a := atan2(back.x, back.z) + (1.2 if _come.size() % 2 == 0 else -1.2)   # wide of the camera
	var w := Walker.new()
	var key := outfit(who, main.terrain.region.id)
	w.setup(key, who, Color(0.45, 0.36, 0.25).lerp(Color(0.28, 0.32, 0.40), fposmod(hash(key) * 0.137, 1.0)), man_id(who) != "" and hash(key) % 3 != 0)
	w.pace = 3.2
	w.position = main.terrain.on_ground(here.x + sin(a) * 11.0, here.z + cos(a) * 11.0) + Vector3(0, 0.3, 0)
	# He ends before the Leader's face, where he can be seen to speak.
	w.set_meta("from", atan2(-back.x, -back.z) + 0.45)
	add_child(w)
	return w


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
