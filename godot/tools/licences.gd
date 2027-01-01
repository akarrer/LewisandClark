extends SceneTree
## Writes what the shipped game owes credit for:  -s tools/licences.gd -- FILE


func _init() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_line("LEWIS & CLARK: CREDITS AND LICENCES\n")
	f.store_line("Made by others, with thanks:")
	for pack in JSON.parse_string(FileAccess.get_file_as_string("res://assets/ASSETS.json"))["packs"]:
		f.store_line("  %s, by %s. %s. %s" % [pack["name"], pack["creator"], pack["licence"], pack["source"]])
	f.store_line("\nThis game uses Godot Engine.\n")
	f.store_line(Engine.get_license_text())
	f.store_line("\nGodot Engine includes the following.\n")
	for part in Engine.get_copyright_info():
		f.store_line(str(part["name"]))
		for p in part["parts"]:
			for c in p["copyright"]:
				f.store_line("    (c) %s" % c)
			f.store_line("    Licence: %s" % p["license"])
	var texts := Engine.get_license_info()
	for called in texts:
		f.store_line("\n\n---- %s ----\n\n%s" % [called, texts[called]])
	f.close()
	quit()
