class_name Leg
extends RefCounted
## A journey between two Regions, lived a day at a time: the Corps works the
## boats, eats, sickens and mends, and word goes ahead of it. The Expedition Map
## it will be planned on is not built; this is the travel itself, and what one
## Region hands on to the next.

## Every so many days the Corps lays by to hunt, dry and mend (docs/design/corps.md).
const LAY_BY_EVERY := 7
## What the sergeants see to on those days: a mess for meat, and two for shoes.
const LAY_BY := {"floyd": "hunt", "ordway": "mend", "pryor": "mend"}
## With stores wet they stop sooner, to spread them in the sun, as at Plum Camp
## on 17 September 1804; but not more often than this.
const DRY_EVERY := 3
## And they see to the keelboat's seams before she leaks into her own hold.
const CAULK_BELOW := 15.0


static func _lay_by_orders(corps: Corps) -> Dictionary:
	var o := LAY_BY.duplicate()
	if not corps.wet.is_empty():
		o["pryor"] = "dry"
	if float(corps.boats.get("keelboat", 100.0)) < float(corps.rules["leak_below_hull"]) + CAULK_BELOW:
		o["ordway"] = "repair"
	return o

## What the next Region opens with. Empty when a Region is opened by itself.
static var carried := {}


static func arrival(state: ExpeditionState, leg: Dictionary) -> int:
	## History's day, or as soon as the boats can be got there if he set out late.
	return maxi(ExpeditionState.day_of(str(leg["arrive"])), state.day_number() + int(leg["days"]))


static func travel(state: ExpeditionState, corps: Corps, stores: Stores, leg: Dictionary) -> void:
	## The whole of a Leg as its Region gives it, with any winter at the end of it.
	var arrives := arrival(state, leg)
	var country: Array = leg.get("country", [])
	if leg.has("quarters"):
		# The boats stop for the winter, and the rest of it is lived ashore.
		live_until(state, corps, stores, mini(arrives, state.day_number() + int(leg["quarters"])), false, false, {}, country)
		live_until(state, corps, stores, arrives, true, false, {}, country.slice(-1))
	else:
		live_until(state, corps, stores, arrives, false, str(leg.get("by", "river")) != "river", leg.get("table", {}), country)


static func live_until(state: ExpeditionState, corps: Corps, stores: Stores, day: int, camped := false, by_land := false, table := {}, country := []) -> void:
	## Resolve every day between, writing the Journal as it goes. ``camped`` is
	## in winter quarters: nobody is at the oars, and a mess hunts every day.
	## ``table`` is food bought along the way: {"item": pounds a day}. ``country``
	## is the Nations whose land it is, in order: how they think of the Corps
	## decides what is sold, who may hunt, and how the nights are slept.
	var n := 0
	var since := 0
	var whole := maxi(day - state.day_number(), 1)
	var told := {}
	var said := {}
	while state.day_number() < day:
		n += 1
		since += 1
		var stop := camped or n % LAY_BY_EVERY == 0 or (since >= DRY_EVERY and not corps.wet.is_empty())
		if stop:
			since = 0
		var sky := Weather.day_pattern(state.current_month, state.current_day)
		var ended := state.date_key()
		var ctx := {"ended": ended, "travel": not stop, "by_land": by_land, "storm": 0.6 if sky["storm"] and not by_land else 0.0,   # no boats for the rain to get into
				
				"hot_f": Weather.temperature_f(state.current_month, state.current_day, 15.0, float(sky["cover"]), 0.0)}
		ctx["spirits"] = Reputation.spirits(state)
		var road := {}
		if not country.is_empty():
			var nation := str(country[mini((n - 1) * country.size() / whole, country.size() - 1)])
			road = Reputation.road(state, nation)
			ctx["kept_in"] = bool(road.get("kept_in", false))
			if road.has("sells_every") and n % int(road["sells_every"]) == 0:
				stores.add("corn_hominy", float(road["corn"]))
			if road.has("alarm_every") and n % int(road["alarm_every"]) == 0:
				for m in corps.present():
					m["fatigue"] = clampf(float(m["fatigue"]) + float(road["fatigue"]), 0.0, 96.0)
			if road.has("journal") and not told.has(nation):
				told[nation] = true
				state.add_journal(str(road["journal"]) % Reputation.nation_name(nation))
		for id in table:
			stores.add(str(id), float(table[id]) * float(road.get("table", 1.0)))
		var orders := corps.duties.duplicate()
		if not ctx["travel"]:
			corps.duties.merge(_lay_by_orders(corps), true)
		var lines := corps.pass_day(ctx, stores)
		corps.duties = orders
		state.advance_date(1)
		lines.append_array(Reputation.pass_day(state))
		for line in lines:
			if said.has(line):   # rain is written down once a Leg, and counted
				said[line] += 1
				continue
			said[line] = 1
			state.add_journal(line)
	for line: String in said:
		if line.begins_with("Rain got into") and said[line] > 2:
			state.add_journal("Since we set out, rain has been in the stores %d times." % said[line])
	if camped:
		for boat in corps.boats:
			corps.boats[boat] = maxf(float(corps.boats[boat]), 60.0)   # hauled out and caulked before spring
	state.minute_of_day = 7 * 60
	state.region_day_one = state.day_number()


static func live_to(state: ExpeditionState, corps: Corps, stores: Stores, day: int) -> void:
	## Everything up to ``day`` as history had it, for a Region opened by itself:
	## on the river, then the winter at Fort Mandan, then on the river again.
	for stretch in [["1804-11-03", false], ["1805-04-07", true]]:
		live_until(state, corps, stores, mini(day, ExpeditionState.day_of(str(stretch[0]))), bool(stretch[1]))
	live_until(state, corps, stores, mini(day, ExpeditionState.day_of("1805-08-30")))
	live_until(state, corps, stores, mini(day, ExpeditionState.day_of("1805-10-07")), false, true)   # over the mountains
	live_until(state, corps, stores, mini(day, ExpeditionState.day_of("1805-12-07")))   # down to the sea
	live_until(state, corps, stores, day, true)


static func carry(region_id: String, state: ExpeditionState, corps: Corps, stores: Stores) -> void:
	carried = {"region": region_id, "date": state.date_key(), "state": state.save_state(), "corps": corps.save_state(), "stores": stores.save_state()}


static func hard_road(state: ExpeditionState, corps: Corps, stores: Stores, road: Dictionary) -> void:
	## What a road that no boat could follow took out of the Corps: the stores it
	## had to bury behind it, and its strength. A Region asks with "road". A
	## choice made before it can ease it or make it worse ("with": flag -> share).
	var key := "road:" + state.current_region
	if road.is_empty() or state.flags.has(key):
		return
	state.flags[key] = true
	for id in road.get("keep", {}):
		var it := stores.find(str(id))
		if not it.is_empty():
			it["qty"] = minf(float(it["qty"]), float(road["keep"][id]))
	if road.has("horses"):
		corps.horses = mini(corps.horses, int(road["horses"]))   # left where the boats were built
	var share := 1.0
	for flag in road.get("with", {}):
		if state.flags.has(flag):
			share *= float(road["with"][flag])
	for m in corps.present():
		m["fatigue"] = clampf(float(m["fatigue"]) + float(road.get("fatigue", 0.0)) * share, 0.0, 96.0)
		m["health"] = clampf(float(m["health"]) - float(road.get("health", 0.0)) * share, 25.0, 100.0)
	corps.hearten(-float(road.get("morale", 0.0)) * share)
	corps.horses = maxi(0, corps.horses - roundi(float(road.get("colts_eaten", 0.0)) * share))
	for line in road.get("journal", []):
		state.add_journal(str(line))
