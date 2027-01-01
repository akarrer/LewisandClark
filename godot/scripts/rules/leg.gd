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


static func live_until(state: ExpeditionState, corps: Corps, stores: Stores, day: int, camped := false) -> void:
	## Resolve every day between, writing the Journal as it goes. ``camped`` is
	## in winter quarters: nobody is at the oars, and a mess hunts every day.
	var n := 0
	var since := 0
	while state.day_number() < day:
		n += 1
		since += 1
		var stop := camped or n % LAY_BY_EVERY == 0 or (since >= DRY_EVERY and not corps.wet.is_empty())
		if stop:
			since = 0
		var sky := Weather.day_pattern(state.current_month, state.current_day)
		var ended := state.date_key()
		var ctx := {"ended": ended, "travel": not stop, "storm": 0.6 if sky["storm"] else 0.0,
				"hot_f": Weather.temperature_f(state.current_month, state.current_day, 15.0, float(sky["cover"]), 0.0)}
		var orders := corps.duties.duplicate()
		if not ctx["travel"]:
			corps.duties.merge(_lay_by_orders(corps), true)
		var lines := corps.pass_day(ctx, stores)
		corps.duties = orders
		state.advance_date(1)
		lines.append_array(Reputation.pass_day(state))
		for line in lines:
			state.add_journal(line)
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
	live_until(state, corps, stores, day)


static func carry(region_id: String, state: ExpeditionState, corps: Corps, stores: Stores) -> void:
	carried = {"region": region_id, "date": state.date_key(), "state": state.save_state(), "corps": corps.save_state(), "stores": stores.save_state()}
