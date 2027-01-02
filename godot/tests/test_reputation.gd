extends RefCounted
## What a Nation makes of the Corps, and the word that goes ahead of it.

var t


func _state() -> ExpeditionState:
	return ExpeditionState.new()


func _live(state: ExpeditionState, days: int) -> Array[String]:
	var lines: Array[String] = []
	for i in days:
		state.advance_date(1)
		lines.append_array(Reputation.pass_day(state))
	return lines


func test_word_of_a_threat_goes_upriver_and_takes_its_time():
	var s := _state()
	Reputation.deed(s, "threat", "oto_missouria")
	t.eq(Reputation.standing(s, "oto_missouria"), -18, "the Oto feel it at once")
	_live(s, 13)
	t.eq(Reputation.standing(s, "yankton"), 0, "the Yankton have not heard by the thirteenth day")
	var lines := _live(s, 1)
	t.check(Reputation.standing(s, "yankton") < 0, "they have on the fourteenth")
	t.check(lines.size() == 1 and lines[0].contains("levels its guns"), "and the Journal says what was told")


func test_good_report_travels_too():
	var s := _state()
	Reputation.deed(s, "kept_word", "yankton")
	_live(s, 12)
	t.check(Reputation.standing(s, "teton") > 0, "the Teton hear of a promise kept")


func test_a_killing_is_heard_of_further_than_a_slight():
	var slight := _state()
	Reputation.deed(slight, "insult", "oto_missouria")
	_live(slight, 200)
	var killing := _state()
	Reputation.deed(killing, "blood", "oto_missouria")
	_live(killing, 200)
	t.check(not slight.standing.has("teton"), "a slight dies out on the way")
	t.check(int(killing.standing.get("mandan_hidatsa", 0)) < 0, "a killing does not: %s" % killing.standing)


func test_word_comes_to_an_end():
	var s := _state()
	for i in 6:
		Reputation.deed(s, "blood", "teton")
	_live(s, 900)
	t.check(s.word.is_empty(), "no story goes round for ever")
	for n in s.standing:
		t.check(int(s.standing[n]) >= -100, "%s is within bounds" % n)


func test_every_nation_named_is_one():
	var d := Reputation.data()
	for n in d["nations"]:
		for w in d["nations"][n]["word"]:
			t.check(d["nations"].has(str(w[0])), "%s sends word to unknown %s" % [n, w[0]])
	for id in Scenario.all_ids():
		var text := FileAccess.get_file_as_string(Scenario.DIR + id + ".json")
		var def: Dictionary = JSON.parse_string(text)
		if def.has("nation"):
			t.check(d["nations"].has(str(def["nation"])), "%s: unknown nation" % id)
		_check_named(id, def, d)


func _check_named(id: String, v, d: Dictionary) -> void:
	if v is Array:
		for x in v:
			_check_named(id, x, d)
	elif v is Dictionary:
		for k in v:
			if k in ["standing", "standing_at_least", "standing_below"]:
				t.check(d["nations"].has(str(v[k][0])), "%s: standing of unknown %s" % [id, v[k][0]])
			elif k == "deed" and v[k] is Array:
				t.check(d["deeds"].has(str(v[k][0])) and d["nations"].has(str(v[k][1])), "%s: unknown deed %s" % [id, v[k]])
			elif k in ["deed", "no_deed"]:
				t.check(d["deeds"].has(str(v[k])) or str(v[k]) == "hard", "%s: asks after unknown deed %s" % [id, v[k]])
			else:
				_check_named(id, v[k], d)


func test_hard_use_of_the_oto_empties_the_council():
	var s := _state()
	s.current_day = 3
	s.minute_of_day = 9 * 60
	var w := {"state": s, "corps": Corps.load_corps(), "stores": Stores.load_manifest()}
	var council := Scenario.load_scenario("council_bluff_1804")
	var empty := Scenario.load_scenario("empty_awning")
	t.check(council.due(s, "council_bluff", w) and not empty.due(s, "council_bluff", w), "by default the council sits")
	Reputation.deed(s, "threat", "oto_missouria")
	Reputation.deed(s, "theft", "oto_missouria")
	t.check(empty.due(s, "council_bluff", w) and not council.due(s, "council_bluff", w), "used badly, they do not come")


func test_a_hostage_taken_in_council_is_not_forgotten_when_it_closes():
	var s := _state()
	s.current_day = 3
	var w := {"state": s, "corps": Corps.load_corps(), "stores": Stores.load_manifest()}
	w["corps"].man("la_liberte")["status"] = "missing"
	var c := Scenario.load_scenario("council_bluff_1804")
	c.begin(w)
	var guard := 0
	while not c.done and guard < 20:
		guard += 1
		var open := c.choices(w)
		var pick: Dictionary = open[0]
		for o in open:
			if str(o["label"]).begins_with("Hold two"):
				pick = o
		c.choose(int(pick["index"]), w, 0.0)
	t.eq(Reputation.count(s, "hostage"), 1, "two chiefs were held")
	t.check(Reputation.standing(s, "oto_missouria") < 0, "the council's good will does not hide it: %s" % s.standing)


func test_an_expedition_survives_a_leg():
	var s := _state()
	s.set_date("1804-08-03")
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	Reputation.deed(s, "theft", "oto_missouria")
	var leg: Dictionary = Region.load_region("council_bluff").data["leg"]
	Leg.live_until(s, corps, stores, Leg.arrival(s, leg))
	t.eq(s.date_key(), "1804-08-24", "history's day at the mound")
	t.eq(corps.man("floyd")["status"], "dead", "Floyd is buried on the way")
	t.check(corps.fit_count() > 20, "the Corps comes in able to work: %d" % corps.fit_count())
	t.check(Reputation.standing(s, "yankton") < 0, "and the Yankton have heard")
	corps.horses = 5
	# Through JSON, as a save would go.
	var packed = JSON.parse_string(JSON.stringify({"s": s.save_state(), "c": corps.save_state(), "st": stores.save_state()}))
	var s2 := ExpeditionState.new()
	s2.load_state(packed["s"])
	var corps2 := Corps.load_corps()
	corps2.load_state(packed["c"])
	t.eq(s2.date_key(), s.date_key(), "the date is carried")
	t.eq(Reputation.standing(s2, "oto_missouria"), -14, "and standing")
	t.eq(s2.journal.size(), s.journal.size(), "and the Journal")
	t.eq(corps2.man("floyd")["status"], "dead", "and the dead")
	t.eq(corps2.horses, 5, "and the horses")
	_live(s2, 30)


func test_the_stores_last_the_summer():
	# Wet pork and a leaking keelboat once left the Corps three weeks' food at Bad River.
	var s := _state()
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	var had := stores.days_of_provisions(44)
	s.set_date("1804-08-03")
	Leg.live_until(s, corps, stores, ExpeditionState.day_of("1804-09-24"))
	var left := stores.days_of_provisions(44)
	t.check(left > had - 52 - 35 and left < had, "52 days on, %d days of %d are left" % [left, had])
	t.check(float(corps.boats["keelboat"]) > float(corps.rules["leak_below_hull"]), "and the keelboat is sound: %s" % corps.boats)


func test_the_winter_can_be_lived_through():
	# Out to the Mandan towns and five months at the fort, day by day.
	var s := _state()
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	s.set_date("1804-09-29")
	Leg.live_until(s, corps, stores, ExpeditionState.day_of("1804-11-03"))
	Leg.live_until(s, corps, stores, ExpeditionState.day_of("1805-04-01"), true)
	t.eq(s.date_key(), "1805-04-01", "and the year turned")
	var left := stores.days_of_provisions(44)
	t.check(left > 20, "%d days of food are left in the spring" % left)
	t.check(corps.fit_count() >= 30, "%d men fit in the spring" % corps.fit_count())
	t.check(corps.mean_morale() > 35.0, "in some heart: %d" % corps.mean_morale())


func test_the_corps_that_goes_on_can_cross_the_falls():
	# The return party gone with the keelboat, the plains, and a month of portage.
	var s := _state()
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	Leg.live_to(s, corps, stores, ExpeditionState.day_of("1805-06-16"))
	t.check(not corps.boats.has("keelboat"), "the keelboat has gone home")
	t.eq(corps.man("warfington")["status"], "home", "and Warfington in her")
	t.eq(corps.man("frazer")["mess"], "floyd", "Frazer has come over to the Corps")
	print("  falls: %d on the roll, %d days of food" % [corps.on_the_roll(), stores.days_of_provisions(corps.eating())])
	Leg.live_until(s, corps, stores, ExpeditionState.day_of("1805-07-15"), true)
	print("  leaving: %d days of food, %d fit of %d, morale %d" % [stores.days_of_provisions(corps.eating()), corps.fit_count(), corps.eating(), corps.mean_morale()])
	t.check(stores.days_of_provisions(corps.eating()) > 5, "fed on the buffalo plains")
	t.check(corps.fit_count() >= 20, "%d fit" % corps.fit_count())
	var again := Corps.load_corps()
	again.load_state(corps.save_state())
	t.eq(again.on_the_roll(), corps.on_the_roll(), "and the roll is carried on")


func test_a_region_turns_with_the_year():
	var r := Region.load_region("fort_mandan")
	r.turn("1804-12-25")
	t.check(r.data["frozen"], "ice at Christmas")
	r.turn("1805-04-01")
	t.check(not r.data["frozen"] and float(r.data["snow"]) < 0.5, "and open water in April")


func test_a_late_start_is_a_late_arrival():
	var s := _state()
	s.set_date("1804-08-20")
	t.eq(Leg.arrival(s, {"arrive": "1804-08-24", "days": 12}), ExpeditionState.day_of("1804-09-01"), "the boats take what they take")


func _leg(standing: int) -> Dictionary:
	## Forty days on the river through Teton country, thought of so.
	var s := _state()
	s.standing["teton"] = standing
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	Leg.live_until(s, corps, stores, s.day_number() + 40, false, false, {}, ["teton"])
	return {"food": stores.days_of_provisions(corps.eating()), "morale": corps.mean_morale(), "journal": "\n".join(s.journal.map(func(j): return str(j)))}


func test_a_leg_goes_hard_through_the_country_of_people_we_have_wronged():
	var friends := _leg(60)
	var nobody := _leg(0)
	var closed := _leg(-80)
	t.check(friends["food"] > nobody["food"] and nobody["food"] > closed["food"], "food: %s, %s, %s" % [friends["food"], nobody["food"], closed["food"]])
	t.check(friends["food"] < nobody["food"] + 60, "friends feed the Corps, they do not bury it in corn")
	t.check(friends["morale"] > closed["morale"] + 3.0, "and the men feel it")
	t.check(closed["journal"].contains("fires on the hills"), "the Journal says why")


func test_hard_deeds_weigh_on_the_men_and_have_a_floor():
	var s := _state()
	t.eq(Reputation.spirits(s), 0.0, "nothing done, nothing felt")
	Reputation.deed(s, "threat", "teton")
	var one := Reputation.spirits(s)
	t.check(one < 0.0, "a threat is felt")
	for i in 30:
		Reputation.deed(s, "threat", "teton")
	t.check(Reputation.spirits(s) < one and Reputation.spirits(s) >= -16.0, "more of them weigh more, to a limit")


func test_every_country_on_a_leg_is_somebodys():
	for id in ["council_bluff", "spirit_mound", "bad_river", "fort_mandan", "great_falls", "camp_fortunate", "weippe"]:
		for nation in Region.load_region(id).data["leg"].get("country", []):
			t.check(Reputation.data()["nations"].has(nation), "%s: nobody called %s" % [id, nation])
	for name in Reputation.data()["road"]:
		t.check(Reputation.data()["bands"].any(func(b): return b["name"] == name), "no band called %s" % name)
