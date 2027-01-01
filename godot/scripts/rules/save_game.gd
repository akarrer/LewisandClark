class_name SaveGame
extends RefCounted
## One expedition, kept on disk between sittings. What is written is what one
## Region hands the next (Leg.carried), with where the Leader was standing.
## Never written in the middle of a Scenario or a Skirmish: see main.gd
## _can_save(). Whoever comes back to one of those begins it again.

const VERSION := 1

static var path := "user://expedition.save"


static func write(save: Dictionary) -> bool:
	## To one side first, so that a power cut cannot leave half a save.
	save["version"] = VERSION
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return false
	var kept := f.store_var(save)
	f.close()
	if not kept:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".new"), ProjectSettings.globalize_path(path)) == OK


static func read() -> Dictionary:
	## Empty if there is none, or it is damaged, or from a version not understood.
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var save = f.get_var()
	if not save is Dictionary or int(save.get("version", 0)) != VERSION:
		return {}
	for k in ["region", "state", "corps", "stores", "label"]:
		if not save.has(k):
			return {}
	return save if FileAccess.file_exists(Region.DIR + str(save["region"]) + ".json") else {}
