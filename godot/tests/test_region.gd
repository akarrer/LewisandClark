extends RefCounted
## A Region is a heightmap plus a data file (ADR-0014). These hold that true:
## every Region file resolves, names a landing, and asks only for places it names.

var t


func _regions() -> Array[String]:
	var ids: Array[String] = []
	for f in DirAccess.get_files_at(Region.DIR):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	return ids


func test_every_region_names_a_landing():
	for id in _regions():
		var r := Region.load_region(id)
		var terrain := Terrain.new(r)
		terrain.define_points()
		t.check(terrain.points.has("start"), "%s names no start" % id)
		terrain.free()


func test_every_place_is_on_the_map():
	for id in _regions():
		var terrain := Terrain.new(Region.load_region(id))
		terrain.define_points()
		for name in terrain.points:
			var p: Vector3 = terrain.points[name]
			t.check(p.x >= 0.0 and p.x <= Terrain.SIZE and p.z >= 0.0 and p.z <= Terrain.SIZE,
					"%s: %s is off the map at %s" % [id, name, p])
		terrain.free()


func test_features_stand_at_named_places():
	for id in _regions():
		var r := Region.load_region(id)
		var terrain := Terrain.new(r)
		terrain.define_points()
		for key in r.data.get("features", {}):
			var f := r.feature(key)
			for field in ["at", "from"]:
				if f.has(field):
					t.check(terrain.points.has(str(f[field])),
							"%s: feature %s stands at unnamed place %s" % [id, key, f[field]])
		if r.has_feature("fleet"):
			for i in 3:
				t.check(terrain.points.has("mooring_%d" % i), "%s has a fleet but no mooring_%d" % [id, i])
		if r.has_feature("camp"):
			t.check(terrain.points.has("camp"), "%s has a camp but no camp place" % id)
		terrain.free()


func test_council_bluff_places_are_where_they_were():
	# The searches live in data; the places must not drift unnoticed. Re-anchored
	# when the channel was reshaped (cut bank under the bluff, a beach at the
	# landing): the landing came down the new shore 55 m, the bluff top 11 m.
	# Again when the cut-bank face was widened to 10 m (it had aliased into
	# teeth on the 4 m grid): the bluff top slid 12 m along the same ridge.
	var terrain := Terrain.new(Region.load_region("council_bluff"))
	terrain.define_points()
	t.check(terrain.points["council_bluff"].distance_to(Vector3(428, 12.1, 536)) < 1.0, "council bluff moved")
	t.check(terrain.points["start"].distance_to(Vector3(548, 1.5, 832)) < 1.0, "landing moved")
	terrain.free()


func test_foliage_asks_only_for_known_stands():
	# A typo in a Region's foliage would silently grow nothing, or crash at load.
	for id in _regions():
		var f := Region.load_region(id).foliage()
		var stands: Dictionary = f.get("stands", {})
		for name in stands:
			t.check(Foliage.STANDS.has(name), "%s: unknown foliage stand %s" % [id, name])
			if not Foliage.STANDS.has(name):
				continue
			for field in Foliage.STANDS[name]:
				t.check(stands[name].has(field), "%s: stand %s gives no %s" % [id, name, field])
		for w in f.get("wildflowers", []):
			for field in Foliage.WILDFLOWER_FIELDS:
				t.check(w.has(field), "%s: a wildflower gives no %s" % [id, field])
			# A kind with no look would grow without wind or tint.
			t.check(Foliage.PROFILES.has(str(w.get("kind", ""))),
					"%s: wildflower %s has no look in Foliage.PROFILES" % [id, w.get("kind", "")])


func _model_names(id: String) -> Array:
	var f := Region.load_region(id).foliage()
	var names: Array = []
	for stand in f.get("stands", {}).values():
		for field in ["variants", "beneath", "snags", "tufts", "stones", "felled", "young"]:
			names.append_array(stand.get(field, []))
	for w in f.get("wildflowers", []):
		names.append_array(w.get("variants", []))
	return names


func test_foliage_models_exist():
	# The art is fetched rather than committed, so CI cannot check this; locally it can.
	if not DirAccess.dir_exists_absolute(Foliage.NATURE):
		return
	for id in _regions():
		for n in _model_names(id):
			if not str(n).begins_with("proc_"):
				t.check(ResourceLoader.exists(Foliage.NATURE + str(n) + ".glb"), "%s: no model %s" % [id, n])


func test_built_shrubs_are_known():
	# Shrubs built in code (proc_<form>_<n>) need no art, so CI can check these.
	for id in _regions():
		for n in _model_names(id):
			if str(n).begins_with("proc_"):
				t.check(Foliage.is_built(str(n)), "%s: no such built shrub %s" % [id, n])


func test_wildlife_asks_only_for_known_animals():
	for id in _regions():
		var r := Region.load_region(id)
		var w := r.wildlife()
		for group in w:
			if group in ["note", "seed"]:
				continue
			t.check(Wildlife.GROUPS.has(group), "%s: unknown wildlife group %s" % [id, group])
			if not Wildlife.GROUPS.has(group) or group == "herds":
				continue
			for field in Wildlife.GROUPS[group]:
				t.check(w[group].has(field), "%s: %s gives no %s" % [id, group, field])
		for herd in w.get("herds", []):
			t.check(Wildlife.HERDS.has(str(herd.get("kind", ""))), "%s: no such herd animal %s" % [id, herd.get("kind", "")])
			t.check(herd.has("groups") and herd.has("size"), "%s: a herd gives no groups or size" % id)


func test_wildlife_keeps_to_named_places():
	# Swallows at a bluff that the Region never names would silently not be placed.
	for id in _regions():
		var r := Region.load_region(id)
		var terrain := Terrain.new(r)
		terrain.define_points()
		var w := r.wildlife()
		for pair in [["swallows", "at"], ["soarers", "over"]]:
			if w.has(pair[0]):
				t.check(terrain.points.has(str(w[pair[0]][pair[1]])),
						"%s: %s keep to unnamed place %s" % [id, pair[0], w[pair[0]][pair[1]]])
		terrain.free()


func test_every_place_was_found_on_its_ground():
	# A rule that finds nowhere leaves its point in the corner of the map.
	for f in DirAccess.get_files_at(Region.DIR):
		if f.ends_with(".json"):
			var terrain := Terrain.new(Region.load_region(f.get_basename()))
			terrain.define_points()
			for k in terrain.points:
				var p: Vector3 = terrain.points[k]
				t.check(p.x > 1.0 or p.z > 1.0, "%s: no ground was found for %s" % [f, k])
			terrain.free()


func test_the_trails_can_be_walked():
	for id in ["council_bluff", "spirit_mound", "bad_river", "fort_mandan", "great_falls", "camp_fortunate", "weippe", "fort_clatsop"]:
		var terrain := Terrain.new(Region.load_region(id))
		for way: Array in terrain.region.data.get("trails", []):
			for i in way.size() - 1:
				var a := Vector2(float(way[i][0]), float(way[i][1]))
				var b := Vector2(float(way[i + 1][0]), float(way[i + 1][1]))
				var n := int(a.distance_to(b) / 6.0) + 1
				for k in n:
					var p := a.lerp(b, float(k) / n)
					t.check(terrain.is_dry(p.x, p.y), "%s: the trail is in the water at %s" % [id, p.round()])
		terrain.free()


func test_the_river_is_deep_and_the_bank_is_not():
	var terrain := Terrain.new(Region.load_region("great_falls"))
	terrain.define_points()
	t.eq(terrain.depth_at(terrain.points["camp"].x, terrain.points["camp"].z), 0.0, "the camp is dry")
	t.check(terrain.depth_at(478.0, 400.0) > CorpsFigure.CHEST, "the channel is over his head")
	t.eq(terrain.depth_at(terrain.points["white_bear"].x, terrain.points["white_bear"].z), 0.0, "and so is the camp above the falls")
	terrain.free()
	var ice := Terrain.new(Region.load_region("fort_mandan"))
	ice.define_points()
	t.eq(ice.depth_at(ice.points["ice_crossing"].x, ice.points["ice_crossing"].z), 0.0, "they walk on the ice")
	ice.free()
