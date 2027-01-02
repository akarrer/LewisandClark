extends SceneTree
## Minimal test runner: runs every test_* method in res://tests/test_*.gd.
##   godot --headless --path godot -s tests/run_tests.gd
## Exits non-zero if anything fails. Names any test that takes over two seconds.
## `-- --only=errands,region` runs just those files, so that a run can be split.

var failures := 0
var passes := 0
var _current := ""


## A script error abandons the test it happens in without failing any check, so
## it would count as a pass. Count them.
class ScriptErrors extends Logger:
	var seen := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			seen += 1


func _init() -> void:
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and (only.is_empty() or f.substr(5).get_basename() in only):
			var script: GDScript = load("res://tests/" + f)
			# A test file that will not compile must fail the run, not vanish
			# from it: otherwise CI goes green with a whole suite unrun.
			if script == null or not script.can_instantiate():
				failures += 1
				printerr("FAIL %s does not compile" % f)
				continue
			var suite = script.new()
			suite.set("t", self)
			for m in script.get_script_method_list():
				if str(m["name"]).begins_with("test_"):
					_current = "%s::%s" % [f, m["name"]]
					var before := failures
					var errors_before := errors.seen
					var began := Time.get_ticks_msec()
					suite.call(m["name"])
					if Time.get_ticks_msec() - began > 2000:
						print("  %.1f s  %s" % [(Time.get_ticks_msec() - began) / 1000.0, _current])
					check(errors.seen == errors_before, "stopped on a script error")
					if failures == before:
						passes += 1
	print("\n%d passed, %d failed" % [passes, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String = "") -> void:
	if not ok:
		failures += 1
		printerr("FAIL %s %s" % [_current, what])


func eq(a, b, what: String = "") -> void:
	check(a == b, "%s: expected %s, got %s" % [what, str(b), str(a)])
