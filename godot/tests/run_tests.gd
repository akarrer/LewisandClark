extends SceneTree
## Minimal test runner: runs every test_* method in res://tests/test_*.gd.
##   godot --headless --path godot -s tests/run_tests.gd
## Exits non-zero if anything fails.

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
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd"):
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
					suite.call(m["name"])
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
