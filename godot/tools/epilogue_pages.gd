extends SceneTree
## Every page of the Epilogue, to look at. godot --path . --resolution 1280x720 -s tools/epilogue_pages.gd -- DIR [hard]


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var state := ExpeditionState.new()
	var corps := Corps.load_corps()
	corps.man("floyd")["status"] = "dead"
	for f in ["horses_kept", "promised_keepers_guns", "knows_watkuweis", "fort_given", "list_sent", "read_the_vote", "york_cut_his_name",
			"everyone_on_the_list", "promised_mandan_trade", "omaha_freed", "wrote_to_mother", "sold_the_coat", "she_saw_the_sea", "respected_the_lodge", "toby_will_run"]:
		state.flags[f] = true
	for n in Reputation.data()["nations"]:
		state.standing[n] = 30
	if args.size() > 1:
		state.flags.erase("horses_kept")
		state.flags["robbed_weippe"] = true
		state.flags["canoe_stolen"] = true
		for n in Reputation.data()["nations"]:
			Reputation.deed(state, "blood", n)
	var view := EpilogueView.new(Epilogue.pages({"state": state, "corps": corps, "stores": Stores.load_manifest()}))
	get_root().add_child(view)
	for i in view.pages.size():
		for k in 4:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/page_%d.png" % [args[0], i])
		if i + 1 < view.pages.size():
			view.turn(1)
	quit()
