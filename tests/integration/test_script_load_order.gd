# ABOUTME: Integration test for load order: every game script loads cleanly when it is the first thing a fresh Godot
# ABOUTME: loads, so no preload cycle (a scene asking for a script still half-loaded) prints a parse error.
extends GutTest

const LOADER := "res://tests/fixtures/load_first.gd"
const SCRIPTS_DIR := "res://scripts"


## Runs a fresh headless Godot that loads path first; returns everything it printed.
func _load_first(path: String) -> String:
	var output := []
	var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", LOADER, "--", path]
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	assert_eq(code, 0, "%s: the fresh Godot exits cleanly" % path)
	return "".join(output)


func test_every_script_loads_cleanly_when_it_loads_first() -> void:
	var seen := 0
	for file in DirAccess.get_files_at(SCRIPTS_DIR):
		if not file.ends_with(".gd"):
			continue
		var path := "%s/%s" % [SCRIPTS_DIR, file]
		var printed := _load_first(path)
		seen += 1
		assert_true(printed.contains("loaded %s: true" % path), "%s loads" % path)
		assert_false(printed.contains("ERROR"), "%s loads first with no error:\n%s" % [path, printed])
		assert_false(printed.contains("WARNING"), "%s loads first with no warning:\n%s" % [path, printed])
	assert_gt(seen, 0, "the scripts folder has scripts")
