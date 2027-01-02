extends RefCounted
## An expedition put down and taken up again is the same one (save_game.gd).

var t


func test_what_is_saved_comes_back() -> void:
	_aside()
	var s := ExpeditionState.new()
	var corps := Corps.load_corps()
	var stores := Stores.load_manifest()
	Leg.live_until(s, corps, stores, s.day_number() + 9)
	s.flags["horses_kept"] = true
	Reputation.deed(s, "theft", "nez_perce")
	s.add_discovery("whale", "Measured: a whale.")
	corps.horses = 7
	t.check(SaveGame.write({"region": "weippe", "state": s.save_state(), "corps": corps.save_state(), "stores": stores.save_state(), "label": "here"}), "it is written")
	var back := SaveGame.read()
	var s2 := ExpeditionState.new()
	var corps2 := Corps.load_corps()
	var stores2 := Stores.load_manifest()
	s2.load_state(back["state"])
	corps2.load_state(back["corps"])
	stores2.load_state(back["stores"])
	t.eq(s2.save_state(), s.save_state(), "the state")
	t.eq(corps2.save_state(), corps.save_state(), "the Corps")
	t.eq(stores2.save_state(), stores.save_state(), "the stores")
	# And goes on the same: the dice are saved too.
	for w in [[s, corps, stores], [s2, corps2, stores2]]:
		Leg.live_until(w[0], w[1], w[2], w[0].day_number() + 12)
	t.eq(corps2.save_state(), corps.save_state(), "twelve days later, still the same Corps")
	t.eq(s2.journal, s.journal, "and the same Journal")
	_clear()


func test_a_damaged_save_is_no_save() -> void:
	_aside()
	t.eq(SaveGame.read(), {}, "none yet")
	for bad in ["", "not a save at all, only some words"]:
		var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		t.eq(SaveGame.read(), {}, "damaged: %s" % bad)
	SaveGame.write({"region": "atlantis", "state": {}, "corps": {}, "stores": {}, "label": ""})
	t.eq(SaveGame.read(), {}, "a Region that is not there")
	_clear()


func test_the_sound_setting_is_kept() -> void:
	# In a file of its own, never the player's.
	var theirs := SaveGame.settings
	SaveGame.settings = "user://test_only.cfg"
	t.eq(SaveGame.sound(), 2, "full, until somebody says otherwise")
	for level in [0, 1, 2]:
		SaveGame.set_sound(level)
		t.eq(SaveGame.sound(), level, "kept")
		t.eq(AudioServer.is_bus_mute(0), level == 0, "silent only when off")
		t.check(absf(AudioServer.get_bus_volume_db(0) - float(SaveGame.LOUDNESS[level])) < 0.01, "as loud as it says")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.settings))
	SaveGame.settings = theirs


func _aside() -> void:
	# Never the player's own.
	SaveGame.path = "user://test_only.save"
	_remove()


func _clear() -> void:
	_remove()
	SaveGame.path = "user://expedition.save"


func _remove() -> void:
	if FileAccess.file_exists("user://test_only.save"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_only.save"))
