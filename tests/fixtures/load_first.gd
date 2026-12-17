# ABOUTME: Run in a fresh headless Godot by test_script_load_order: loads each resource path given after "--" in turn,
# ABOUTME: so the first one named loads before anything else (and its dependencies in the order it pulls them in).
extends SceneTree


func _initialize() -> void:
	for path in OS.get_cmdline_user_args():
		print("loaded %s: %s" % [path, load(path) != null])
	quit()
