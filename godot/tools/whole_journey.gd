extends SceneTree
## Whole expeditions, Council Bluff to the Epilogue, by the rules alone: no
## window, no sound, no walking. It plays as main.gd does (the same day's
## Scenarios, Errands, rests, Legs) and says how the Corps stood at each Region.
##   godot --headless --path . -s tools/whole_journey.gd -- --runs=6 --as=careful
## Ways to play: careful (no bad Deeds, best odds), hostile (the worst Deeds
## offered), random, hasty (no Errands; sets out as soon as it may).
## `--log` prints every Scenario as it is played.

const ORDER := ["council_bluff", "spirit_mound", "bad_river", "fort_mandan", "great_falls", "camp_fortunate", "weippe", "fort_clatsop"]
const PASSING := ["winter_passes", "a_month_of_pulling", "days_of_trading", "days_at_canoe_camp", "days_at_fort_clatsop"]

var rng := RandomNumberGenerator.new()
var way := "careful"
var logging := false
var played := {}       # Scenario id -> in how many runs
var troubles := {}     # what went wrong -> how often
var state: ExpeditionState
var corps: Corps
var stores: Stores
var region: Region
var today := ""
var fights := 0
var starved := 0


func _init() -> void:
	var runs := 4
	var ways: PackedStringArray = ["careful", "hostile", "random", "hasty"]
	var first := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a.begins_with("--as="):
			ways = a.substr(5).split(",")
		elif a.begins_with("--seed="):
			first = int(a.substr(7))
		elif a == "--log":
			logging = true
	for w in ways:
		way = w
		print("\n== %s" % way)
		for i in runs:
			_expedition(first + i)
	print("\nnever played: ", Scenario.all_ids().filter(func(id): return not played.has(id)))
	for t in troubles:
		print("TROUBLE x%d  %s" % [troubles[t], t])
	quit(1 if not troubles.is_empty() else 0)


func trouble(what: String) -> void:
	troubles[what] = int(troubles.get(what, 0)) + 1


func world() -> Dictionary:
	return {"state": state, "corps": corps, "stores": stores}


func _expedition(number: int) -> void:
	rng.seed = number
	state = ExpeditionState.new()
	corps = Corps.load_corps()
	corps.rng.seed = number * 7919
	stores = Stores.load_manifest()
	fights = 0
	starved = 0
	state.day_passed.connect(_midnight)
	var row: Array[String] = []
	for id in ORDER:
		region = Region.load_region(id)
		state.region_day_one = state.day_number()
		state.current_region = id
		Leg.hard_road(state, corps, stores, region.data.get("road", {}))
		_count()
		var came := "%s %d/%d f%d m%d" % [state.date_key().substr(2), state.fit, corps.on_the_roll(), stores.days_of_provisions(corps.eating()), state.morale]
		row.append(came)
		if not _play_region():
			row.append("STUCK")
			trouble("%s: could not leave %s, %s" % [way, id, state.date_key()])
			break
		_leg(region.data["leg"])
	print("%2d  %s" % [number, "  ".join(row)])
	var stands: Array[String] = []
	for n in state.standing:
		stands.append("%s %d" % [n, roundi(float(state.standing[n]))])
	_count()
	print("    home %s, %d fit of %d, morale %d, %d hungry days in camp, %d fights, %d Discoveries; %s" % [state.date_key(), state.fit, corps.on_the_roll(), state.morale, starved, fights, state.discoveries.size(), ", ".join(stands)])
	for page in Epilogue.pages(world()):
		if page["told"].is_empty():
			trouble("an empty Epilogue page: %s" % page["title"])


func _count() -> void:
	state.men = corps.eating()
	state.fit = corps.fit_count()
	state.morale = roundi(corps.mean_morale())


func _midnight(_day: int) -> void:
	if stores.days_of_provisions(corps.eating()) <= 0:
		starved += 1
	corps.pass_day({"ended": today, "travel": false, "storm": 0.0, "hot_f": 75.0}, stores)
	Reputation.pass_day(state)
	today = state.date_key()
	_count()


func _play_region() -> bool:
	## True when the word to set out has been given.
	var all: Array[Scenario] = []
	for id in Scenario.all_ids():
		var s := Scenario.load_scenario(id)
		if str(s.def["when"].get("region", region.id)) == region.id:
			all.append(s)
	today = state.date_key()
	var idle := 0
	var taken := {}   # Errands offered over and over are taken up twice, not for ever
	var last := state.day_number() + 200
	while idle < 20000 and state.day_number() < last:
		idle += 1
		var next: Scenario = null
		for s in all:
			if s.due(state, region.id, world()):
				next = s
				break
		if next == null:
			var open := all.filter(func(s): return s.id != "rest" and int(taken.get(s.id, 0)) < 2 and s.offered(state, region.id, world()))
			var leave := open.filter(func(s): return s.id.begins_with("set_out_"))
			var passing := open.filter(func(s): return s.id in PASSING)
			var errands := open.filter(func(s): return not s in leave and not s in passing)
			if way != "hasty" and not errands.is_empty():
				next = errands[rng.randi() % errands.size()]
				state.advance_minutes(25)   # the walk to it
			elif not leave.is_empty() and (way == "hasty" or not _more_to_come(all)):
				next = leave[0]
			elif not passing.is_empty():
				next = passing[0]
		if next == null:
			state.advance_minutes(20)
			continue
		if next.is_errand() and not next.id in PASSING and not next.id.begins_with("set_out_"):
			taken[next.id] = int(taken.get(next.id, 0)) + 1
		if not _play(next):
			continue
		if state.flags.erase("set_out"):
			return true
	return false


func _more_to_come(all: Array[Scenario]) -> bool:
	## A dated Scenario still ahead here that a player who stays would see.
	for s in all:
		var w: Dictionary = s.def["when"]
		if s.is_errand() or state.flags.has("scenario:" + s.id):
			continue
		if w.has("requires") and not s.met(w["requires"], world()):
			continue
		if w.has("date") and ExpeditionState.day_of(str(w["date"])) >= state.day_number():
			return true
		if w.has("day") and state.region_day_one + int(w["day"]) - 1 >= state.day_number():
			return true
	return false


func _play(s: Scenario) -> bool:
	var w := world()
	s.begin(w)
	if logging:
		print("    %s %s  %s" % [state.date_key(), state.clock_str(), s.id])
	var steps := 0
	while not s.done:
		steps += 1
		if steps > 60:
			trouble("%s goes round and round at %s" % [s.id, s.node_id])
			return false
		var wait := s.waits_for()
		if wait != "":
			if wait.begins_with("hour:"):
				var spent := 0
				while state.hour() < float(wait.substr(5)) and spent < 1440 and not s.lapsed(state):
					state.advance_minutes(10)
					spent += 10
				if s.lapsed(state):
					trouble("%s lapses waiting for %s" % [s.id, wait])
					return false
			elif wait.begins_with("skirmish:"):
				fights += 1
				var f := Skirmish.open(wait.substr(9), corps, rng)
				var clock := 0.0
				while f.phase != "over" and clock < 300.0:
					f.tick(0.1)
					clock += 0.1
				f.settle(w)
			else:
				state.advance_minutes(15)
			s.resume(w)
			if s.done:
				break
		var open := s.choices(w).filter(func(c): return c["available"])
		if open.is_empty():
			trouble("%s.%s: nothing can be chosen" % [s.id, s.node_id])
			return false
		var c: Dictionary = open[_pick(s, open)]
		if logging:
			print("        > %s" % c.get("label", c["index"]))
		var before := state.standing.duplicate()
		s.choose(int(c["index"]), w, rng.randf())
		state.advance_minutes(3)
		if logging:
			var now := {}
			for n in state.standing:
				if roundi(float(state.standing[n])) != int(before.get(n, 0)):
					now[n] = "%d to %d" % [int(before.get(n, 0)), roundi(float(state.standing[n]))]
			if not now.is_empty():
				print("          ", now)
	played[s.id] = int(played.get(s.id, 0)) + 1
	_count()
	if state.flags.has("rest_until"):
		state.flags.erase("rest_until")
	if state.flags.has("pass_to"):
		var to := str(state.flags["pass_to"])
		state.flags.erase("pass_to")
		var was := state.region_day_one
		Leg.live_until(state, corps, stores, ExpeditionState.day_of(to), true)
		state.region_day_one = state.day_number()
		if was == state.region_day_one and ExpeditionState.day_of(to) <= state.day_number() - 1:
			trouble("%s passes to a day already gone" % s.id)
		today = state.date_key()
		_count()
	return true


func _pick(s: Scenario, open: Array) -> int:
	if s.id.begins_with("set_out_"):
		for i in open.size():
			if not str(open[i].get("label", "")).begins_with("Not yet"):
				return i
	if s.id in PASSING:
		return 0
	if way == "random":
		return rng.randi() % open.size()
	var best := -INF
	var at := 0
	for i in open.size():
		var raw: Dictionary = s.node()["choices"][int(open[i]["index"])]
		var worth := _deeds(raw.get("effects", [])) + _ahead(s, str(raw.get("next", raw.get("pass", ""))), 3)
		worth *= -1.0 if way == "hostile" else 1.0
		worth += float(open[i].get("chance", 0.5)) * 4.0 + rng.randf()
		if worth > best:
			best = worth
			at = i
	return at


func _ahead(s: Scenario, node: String, deep: int) -> float:
	## What is likely to come of it: the node it leads to, and the best way on.
	var n: Dictionary = s.def["nodes"].get(node, {})
	var sum := _deeds(n.get("effects", []))
	if str(n.get("wait", "")).begins_with("skirmish:"):
		return sum - 100.0
	if deep <= 0 or n.get("choices", []).is_empty():
		return sum
	var best := -INF
	for c in n["choices"]:
		var worth := _deeds(c.get("effects", [])) + _ahead(s, str(c.get("next", c.get("pass", ""))), deep - 1)
		best = maxf(best, worth if way != "hostile" else -worth)
	return sum + (best if way != "hostile" else -best)


func _deeds(effects: Array) -> float:
	var sum := 0.0
	for e in effects:
		if e is Dictionary and e.has("deed"):
			var d = e["deed"]
			var kind := str(d[0] if d is Array else d)
			sum += float(Reputation.data()["deeds"].get(kind, {}).get("standing", 0.0))
		elif e is Dictionary and e.has("standing"):
			sum += float(e["standing"][1])
	return sum


func _leg(leg: Dictionary) -> void:
	# As main.gd _set_out() does it.
	if bool(leg.get("home", false)):
		return
	state.day_passed.disconnect(_midnight)
	var arrives := Leg.arrival(state, leg)
	if leg.has("quarters"):
		Leg.live_until(state, corps, stores, mini(arrives, state.day_number() + int(leg["quarters"])))
		Leg.live_until(state, corps, stores, arrives, true)
	else:
		Leg.live_until(state, corps, stores, arrives, false, str(leg.get("by", "river")) != "river", leg.get("table", {}))
	state.day_passed.connect(_midnight)
