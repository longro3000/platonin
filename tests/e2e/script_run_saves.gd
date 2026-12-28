# ABOUTME: End-to-end test that a script run which never redirects Progress still saves under user://test_saves/ and never
# ABOUTME: creates the player's user://saves/. Run with `godot --headless --fixed-fps 60 -s res://tests/e2e/script_run_saves.gd`.
extends SceneTree


func _initialize() -> void:
	var player_saves_existed := DirAccess.dir_exists_absolute(SaveSlots.PLAYER_ROOT)
	var progress: ProgressStore = root.get_node("Progress")
	# Deliberately no use_file: this is the redirect-free path a forgetful script takes.
	progress.mark_cleared("res://scenes/main.tscn")
	if not progress.save_path.begins_with(SaveSlots.SCRIPT_RUN_ROOT):
		_fail("Progress saves to %s, outside %s" % [progress.save_path, SaveSlots.SCRIPT_RUN_ROOT])
		return
	if not FileAccess.file_exists(progress.save_path):
		_fail("no save file was written at %s" % progress.save_path)
		return
	if DirAccess.dir_exists_absolute(SaveSlots.PLAYER_ROOT) != player_saves_existed:
		_fail("this run changed whether %s exists" % SaveSlots.PLAYER_ROOT)
		return
	_empty_script_run_saves()
	print("E2E PASS: script_run_saves")
	quit(0)


func _empty_script_run_saves() -> void:
	var dir := DirAccess.open(SaveSlots.SCRIPT_RUN_ROOT)
	if dir == null:
		return
	for file in dir.get_files():
		dir.remove(file)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	quit(1)
