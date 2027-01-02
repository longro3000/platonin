# ABOUTME: Checks every built PNG under assets/ matches its text pixel-art source in art/.
# ABOUTME: Fails with the rebuild command when an asset is stale or missing.
extends GutTest

const REBUILD_HINT := "run: godot --headless -s res://tools/build_sprites.gd"


func test_all_art_sources_parse() -> void:
	var result := SpriteBuilds.expected_outputs()
	assert_eq(result.error, "")


func test_expected_outputs_cover_every_art_file() -> void:
	var outputs: Dictionary = SpriteBuilds.expected_outputs().images
	for path in [
		"res://assets/sprites/hopmaru.png",
		"res://assets/sprites/stone_lantern.png",
		"res://assets/sprites/torii.png",
		"res://assets/tiles/ground_top.png",
		"res://assets/tiles/ground_fill.png",
		"res://assets/tiles/wood_top.png",
		"res://assets/tiles/wood_fill.png",
		"res://assets/tiles/stone.png",
		"res://assets/background/mountains.png",
		"res://assets/background/moon.png",
		"res://assets/background/house.png",
		"res://assets/background/pagoda.png",
		"res://assets/sprites/slash_arc.png",
		"res://assets/sprites/dash_slash.png",
		"res://assets/sprites/shuriken.png",
		"res://assets/sprites/training_dummy.png",
		"res://assets/sprites/samurai.png",
		"res://assets/sprites/archer.png",
		"res://assets/sprites/arrow.png",
		"res://assets/ui/heart_full.png",
		"res://assets/ui/heart_empty.png",
		"res://assets/ui/alert.png",
		"res://assets/ui/stop_locked.png",
		"res://assets/ui/stop_open.png",
		"res://assets/ui/stop_cleared.png",
		"res://assets/hazards/spikes.png",
		"res://assets/hazards/plank.png",
		"res://assets/hazards/plank_cracked.png",
		"res://assets/hazards/shoji.png",
		"res://assets/hazards/log.png",
		"res://assets/pickups/secret_heart.png",
		"res://assets/sprites/gate_warden.png",
		"res://assets/sprites/shockwave.png",
		"res://assets/sprites/spear_thrust.png",
		"res://assets/sprites/tsukikage.png",
		"res://assets/sprites/stalker_fx.png",
		"res://assets/sprites/rope_ninja.png",
		"res://assets/bamboo/stalk.png",
		"res://assets/bamboo/crown.png",
		"res://assets/tiles/moss_top.png",
		"res://assets/tiles/moss_fill.png",
		"res://assets/tiles/bamboo_top.png",
		"res://assets/tiles/bamboo_fill.png",
		"res://assets/background/grove_far.png",
		"res://assets/background/grove_near.png",
		"res://assets/background/sun.png",
		"res://assets/sprites/prison_guard.png",
		"res://assets/sprites/super_guard.png",
		"res://assets/sprites/kasumi.png",
		"res://assets/sprites/kasumi_cage.png",
		"res://assets/sprites/brazier.png",
		"res://assets/sprites/mist_swirl.png",
		"res://assets/tiles/prison_plank_top.png",
		"res://assets/tiles/prison_plank_fill.png",
		"res://assets/sprites/sliding_door_lattice.png",
		"res://assets/sprites/sliding_door_foot.png",
		"res://assets/tiles/hall_top.png",
		"res://assets/tiles/hall_fill.png",
		"res://assets/background/temple_hall_far.png",
		"res://assets/background/temple_hall_mid.png",
	]:
		assert_has(outputs, path)


func test_built_assets_match_art_sources() -> void:
	var outputs: Dictionary = SpriteBuilds.expected_outputs().images
	for path in outputs:
		var expected: Image = outputs[path]
		assert_true(FileAccess.file_exists(path), "%s missing; %s" % [path, REBUILD_HINT])
		if not FileAccess.file_exists(path):
			continue
		var actual := Image.load_from_file(ProjectSettings.globalize_path(path))
		actual.convert(Image.FORMAT_RGBA8)
		assert_eq(actual.get_size(), expected.get_size(), path)
		assert_eq(actual.get_data(), expected.get_data(), "%s is stale; %s" % [path, REBUILD_HINT])
