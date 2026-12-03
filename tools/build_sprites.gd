# ABOUTME: Builds PNG assets from the text pixel-art sources listed in SpriteBuilds.
# ABOUTME: Run with `godot --headless -s res://tools/build_sprites.gd`; exits 1 and prints the reason on bad art.
extends SceneTree


func _initialize() -> void:
	var result := SpriteBuilds.expected_outputs()
	if result.error != "":
		printerr(result.error)
		quit(1)
		return
	for output in result.images:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
		var image: Image = result.images[output]
		var err := image.save_png(output)
		if err != OK:
			printerr("could not write %s (error %d)" % [output, err])
			quit(1)
			return
		print("built %s" % output)
	quit(0)
