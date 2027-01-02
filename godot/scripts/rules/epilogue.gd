class_name Epilogue
extends RefCounted
## The journey home after the Pacific, told and not played (ADR-0011), and
## different by what the Corps did on the way out. The words are in
## data/epilogue.json; the last page is the Corps' own account.

const DATA := "res://data/epilogue.json"


static func pages(world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var asks := Scenario.new()
	asks.id = "epilogue"
	for page in JSON.parse_string(FileAccess.get_file_as_string(DATA))["pages"]:
		var told: Array[String] = []
		for part in page["tell"]:
			if asks.met(part.get("when", {}), world):
				told.append(str(part["text"]))
		for some in _leaves(told):
			out.append({"title": str(page["title"]), "date": str(page["date"]), "told": some})
	out.append({"title": "The Corps", "date": "", "told": account(world)})
	return out


static func _leaves(told: Array[String]) -> Array:
	## What a page can hold at a size that can be read; the rest goes overleaf,
	## shared out so that no leaf has one line on it.
	var lines := 0
	for text in told:
		lines += 1 + ceili(text.length() / 105.0)
	if lines <= 14 or told.size() < 4:
		return [told]
	var half := ceili(told.size() / 2.0)
	return [told.slice(0, half), told.slice(half)]


static func account(world: Dictionary) -> Array[String]:
	var state: ExpeditionState = world["state"]
	var corps: Corps = world["corps"]
	var out: Array[String] = []
	var dead: Array[String] = []
	for m in corps.men:
		if str(m["status"]) == "dead":
			dead.append(str(m["name"]))
	out.append("Two years, four months and ten days. Eight thousand miles, by their reckoning." )
	out.append("Nobody was lost." if dead.is_empty() else "They did not bring home: %s." % ", ".join(dead))
	out.append("%d Discoveries. Morale at the ocean, %d." % [state.discoveries.size(), state.morale])
	var hard := Reputation.count(state, "hard")
	if hard == 0:
		out.append("No Nation on the whole road had been threatened, robbed or struck by them.")
	else:
		out.append("Hard Deeds that are still told of: %d." % hard)
	var nations: Array[String] = []
	for nation in state.standing:
		nations.append("%s: %s" % [Reputation.nation_name(nation), str(Reputation.band(state, nation)["name"]).to_lower()])
	if not nations.is_empty():
		out.append(".   ".join(nations) + ".")
	return out
