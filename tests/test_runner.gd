extends Node
## Runs every test suite and quits with exit code 0 (all passed) or 1.
##   Godot --headless res://tests/test_runner.tscn
## Uses a separate save file so the player's real progress is never touched.

const SUITES := [
	preload("res://tests/test_damage.gd"),
	preload("res://tests/test_headshot.gd"),
	preload("res://tests/test_projectile.gd"),
	preload("res://tests/test_progression.gd"),
	preload("res://tests/test_save.gd"),
	preload("res://tests/test_rewards.gd"),
	preload("res://tests/test_turns.gd"),
	preload("res://tests/test_network.gd"),
	preload("res://tests/test_ai.gd"),
]

var passed := 0
var failed := 0
var failures: Array[String] = []


func record(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append(msg)
		print("  FAIL ", msg)


func _ready() -> void:
	await get_tree().process_frame
	var real_path: String = SaveManager.save_path
	SaveManager.save_path = "user://test_save.cfg"
	print("Running Chaos Ballistics tests...")
	for suite in SUITES:
		var t: TestCase = suite.new()
		t.runner = self
		var suite_name: String = suite.resource_path.get_file()
		var before := failed
		for m in t.get_method_list():
			var mname: String = m["name"]
			if mname.begins_with("test_"):
				t.current = suite_name + "." + mname
				var r: Variant = t.call(mname)
				if r is Object and r.get_class() == "GDScriptFunctionState":
					await r
		print("%s %s" % ["PASS" if failed == before else "FAIL", suite_name])
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.cfg"))
	SaveManager.save_path = real_path
	SaveManager.load_game()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)
