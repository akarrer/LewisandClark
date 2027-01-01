extends RefCounted
## Ported from tests/test_state.py (Calendar and Day Clock).

var t


func test_advance_date_rolls_year() -> void:
	var s := ExpeditionState.new()
	s.current_year = 1804; s.current_month = 12; s.current_day = 20
	s.advance_date(14)
	t.eq([s.current_year, s.current_month, s.current_day], [1805, 1, 3])


func test_real_month_lengths() -> void:
	var s := ExpeditionState.new()
	s.current_year = 1805; s.current_month = 2; s.current_day = 28
	s.advance_date(1)
	t.eq([s.current_month, s.current_day], [3, 1], "1805 not a leap year")
	s.current_year = 1804; s.current_month = 5; s.current_day = 14
	s.advance_date(36)
	t.eq([s.current_month, s.current_day], [6, 19])


func test_day_clock_rolls_into_calendar() -> void:
	var s := ExpeditionState.new()
	s.current_month = 8; s.current_day = 31; s.minute_of_day = 23 * 60
	t.eq(s.advance_minutes(90), 1, "midnights crossed")
	t.eq([s.current_month, s.current_day, s.clock_str()], [9, 1, "00:30"])


func test_landmark_and_discovery_only_once() -> void:
	var s := ExpeditionState.new()
	t.check(s.visit_landmark("council_bluff", "Council Bluff."))
	t.check(not s.visit_landmark("council_bluff", "again"))
	t.check(s.add_discovery("prairie_dog", "Prairie dog."))
	t.check(not s.add_discovery("prairie_dog", "again"))
	t.eq(s.journal.size(), 2)
	t.check(s.journal[0].begins_with("[August 1, 1804] "))


func test_the_way_home_is_told_by_what_was_done():
	## Two Medicine is in every Epilogue (ADR-0011); the rest is what they earned.
	var kind := _told([], false)
	var hard := _told(["robbed_weippe", "canoe_stolen"], true)
	for told in [kind, hard]:
		t.check("Two Medicine River" in told and "stabbed him in the heart" in told, "the killing is never left out")
		t.check("York asked for his freedom" in told, "nor is York")
	t.check("had kept the horses" in kind and not "had robbed these people" in kind, "friends kept the horses")
	t.check("had robbed these people" in hard and not "had kept the horses" in hard, "the robbed did not")
	t.check("the only killing of the whole journey" in kind and not "the only killing" in hard, "and it was not the only killing")


func _told(flags: Array, blood: bool) -> String:
	var s := ExpeditionState.new()
	s.flags["horses_kept"] = true
	for f in flags:
		s.flags[f] = true
	if blood:
		Reputation.deed(s, "blood", "nez_perce")
	var all := ""
	for page in Epilogue.pages({"state": s, "corps": Corps.load_corps(), "stores": Stores.load_manifest()}):
		t.check(not page["told"].is_empty(), "%s has something on it" % page["title"])
		all += "\n".join(page["told"])
	return all


func test_the_corps_comes_to_the_sea_and_winters_alive():
	var s := ExpeditionState.new()
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	Leg.live_to(s, corps, stores, ExpeditionState.day_of("1806-03-23"))
	print("  home: %d on the roll, %d fit" % [corps.present().size(), corps.fit_count()])
	t.eq(s.date_key(), "1806-03-23", "they come to the day")
	t.check(corps.fit_count() >= 10, "and can still row")


func test_they_eat_on_the_way_down_to_the_sea():
	## From Weippe as a player leaves it, its stores buried on the mountain: not
	## as history's stores would have had them.
	var s := ExpeditionState.new()
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	Leg.live_to(s, corps, stores, ExpeditionState.day_of("1805-09-20"))
	var weippe := Region.load_region("weippe").data
	s.current_region = "weippe"
	Leg.hard_road(s, corps, stores, weippe["road"])
	Leg.live_until(s, corps, stores, ExpeditionState.day_of("1805-10-07"), true)
	var before := corps.fit_count()
	var leg: Dictionary = weippe["leg"]
	Leg.live_until(s, corps, stores, Leg.arrival(s, leg), false, false, leg.get("table", {}))
	print("  the sea: %d fit at Weippe, %d at Fort Clatsop, morale %d" % [before, corps.fit_count(), roundi(corps.mean_morale())])
	t.check(corps.fit_count() >= 18, "most of them can stand, got %d" % corps.fit_count())
