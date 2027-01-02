class_name Reputation
extends RefCounted
## What each Nation makes of the Corps, and how word of it goes ahead up the
## river (docs/design/reputation.md, ADR-0017). Standing runs -100 to 100 and
## lives in ExpeditionState, with the Deeds done and the word still on its way.
## Every change of standing goes through here, or nobody upriver hears of it.

const DATA := "res://data/nations.json"
## Word that has worn down to less than this is not worth repeating.
const FAINT := 2.0
## Deeds that make a hard name for the Corps among its own men and everyone else.
const HARD := ["theft", "insult", "threat", "hostage", "blood", "pursuit"]

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


static func nation_name(nation: String) -> String:
	return str(data()["nations"].get(nation, {}).get("name", nation))


static func standing(state: ExpeditionState, nation: String) -> int:
	return int(state.standing.get(nation, 0))


static func change(state: ExpeditionState, nation: String, amount: float, carry := 1.0, saying := "") -> void:
	## Move a Nation's standing, and send word of it on to those they deal with.
	state.standing[nation] = clampi(standing(state, nation) + roundi(amount), -100, 100)
	_send_word(state, nation, amount * carry, saying, [nation])


static func settle(state: ExpeditionState, nation: String, to: int) -> void:
	## A council leaves standing at a figure of its own; word goes of the difference.
	change(state, nation, to - standing(state, nation))


static func deed(state: ExpeditionState, kind: String, nation: String) -> float:
	## Something done that people will tell of. Returns what it does to the men.
	var d: Dictionary = data()["deeds"][kind]
	state.deeds.append({"kind": kind, "nation": nation, "day": state.day_number()})
	change(state, nation, float(d["standing"]), float(d["carry"]), str(d["word"]))
	state.standing[nation] = mini(standing(state, nation), ceiling(kind))
	return float(d["morale"])


static func ceiling(kind: String) -> int:
	## The best a Nation can think of the Corps just after this: no heap of
	## presents the same morning makes up for a seized man.
	return int(data()["deeds"][kind].get("ceiling", 100))


static func count(state: ExpeditionState, kind: String) -> int:
	## How many times the Corps has done this; "hard" counts every hard Deed.
	var n := 0
	for d in state.deeds:
		if d["kind"] == kind or (kind == "hard" and d["kind"] in HARD):
			n += 1
	return n


static func pass_day(state: ExpeditionState) -> Array[String]:
	## Word that has had time to arrive, arrives. Returns what the Journal says.
	var lines: Array[String] = []
	var still: Array = []
	var come: Array = []
	for w in state.word:
		(come if int(w["day"]) <= state.day_number() else still).append(w)
	state.word = still
	for w in come:
		var nation := str(w["nation"])
		state.standing[nation] = clampi(standing(state, nation) + roundi(float(w["amount"])), -100, 100)
		_send_word(state, nation, float(w["amount"]), str(w["saying"]), w["through"] + [nation])
		if str(w["saying"]) != "":
			lines.append("Word has gone ahead of us to the %s %s." % [nation_name(nation), w["saying"]])
	return lines


static func band(state: ExpeditionState, nation: String) -> Dictionary:
	var at := standing(state, nation)
	for b in data()["bands"]:
		if at >= int(b["from"]):
			return b
	return data()["bands"].back()


static func spirits(state: ExpeditionState) -> float:
	## What the Corps' own conduct does to the men's hearts, day in and day out:
	## hard Deeds weigh on them, and going among people glad to see them lifts them.
	var n: Dictionary = data()["spirits"]
	var at := maxf(float(n["hard_most"]), float(n["hard_deed"]) * count(state, "hard"))
	if not state.standing.is_empty():
		var sum := 0.0
		for nation in state.standing:
			sum += float(state.standing[nation])
		at += clampf(sum / state.standing.size() * float(n["per_standing"]), 0.0, float(n["good_most"]))
	return at


static func road(state: ExpeditionState, nation: String) -> Dictionary:
	## How a Leg goes through the country of people who think so of the Corps.
	return data()["road"].get(str(band(state, nation)["name"]), {})


static func summary(state: ExpeditionState) -> Array[String]:
	## Every Nation that has met the Corps or heard of it, for the captains.
	var out: Array[String] = []
	for nation in data()["nations"]:
		if state.standing.has(nation):
			var b := band(state, nation)
			out.append("%s: %s. %s" % [nation_name(nation), b["name"], b["says"]])
	return out


static func _send_word(state: ExpeditionState, nation: String, amount: float, saying: String, through: Array) -> void:
	## ``through`` is everyone who has had it already, so no story comes back round.
	for w in data()["nations"].get(nation, {}).get("word", []):
		var carried := amount * float(w[2])
		if str(w[0]) in through or absf(carried) < FAINT:
			continue
		state.word.append({"nation": str(w[0]), "amount": carried, "day": state.day_number() + int(w[1]),
				"saying": saying, "through": through.duplicate()})
