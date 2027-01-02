# ABOUTME: The list of text art sources and the PNG files built from them.
# ABOUTME: Shared by tools/build_sprites.gd (writes PNGs) and tests (checks PNGs are up to date).
class_name SpriteBuilds
extends RefCounted

## Animated sources: all frames go left to right into one sprite sheet PNG.
const SHEETS := {
	"res://art/hopmaru.pxl": "res://assets/sprites/hopmaru.png",
	"res://art/stone_lantern.pxl": "res://assets/sprites/stone_lantern.png",
	"res://art/slash_arc.pxl": "res://assets/sprites/slash_arc.png",
	"res://art/dash_slash.pxl": "res://assets/sprites/dash_slash.png",
	"res://art/shuriken.pxl": "res://assets/sprites/shuriken.png",
	"res://art/training_dummy.pxl": "res://assets/sprites/training_dummy.png",
	"res://art/samurai.pxl": "res://assets/sprites/samurai.png",
	"res://art/archer.pxl": "res://assets/sprites/archer.png",
	"res://art/gate_warden.pxl": "res://assets/sprites/gate_warden.png",
	"res://art/shockwave.pxl": "res://assets/sprites/shockwave.png",
	"res://art/spear_thrust.pxl": "res://assets/sprites/spear_thrust.png",
	"res://art/tsukikage.pxl": "res://assets/sprites/tsukikage.png",
	"res://art/stalker_fx.pxl": "res://assets/sprites/stalker_fx.png",
	"res://art/rope_ninja.pxl": "res://assets/sprites/rope_ninja.png",
	"res://art/kagari.pxl": "res://assets/sprites/kagari.png",
	"res://art/hook_ring.pxl": "res://assets/sprites/hook_ring.png",
	"res://art/temple_monk.pxl": "res://assets/sprites/temple_monk.png",
	"res://art/lever.pxl": "res://assets/sprites/lever.png",
	"res://art/prison_guard.pxl": "res://assets/sprites/prison_guard.png",
	"res://art/super_guard.pxl": "res://assets/sprites/super_guard.png",
	"res://art/kasumi.pxl": "res://assets/sprites/kasumi.png",
	"res://art/kasumi_cage.pxl": "res://assets/sprites/kasumi_cage.png",
	"res://art/brazier.pxl": "res://assets/sprites/brazier.png",
	"res://art/mist_swirl.pxl": "res://assets/sprites/mist_swirl.png",
}

## Tile and prop sources: each frame becomes its own PNG named after the frame, in the given folder.
const SPLITS := {
	"res://art/tiles.pxl": "res://assets/tiles",
	"res://art/torii.pxl": "res://assets/sprites",
	"res://art/mountains.pxl": "res://assets/background",
	"res://art/moon.pxl": "res://assets/background",
	"res://art/village.pxl": "res://assets/background",
	"res://art/arrow.pxl": "res://assets/sprites",
	"res://art/icons.pxl": "res://assets/ui",
	"res://art/props.pxl": "res://assets/props",
	"res://art/map.pxl": "res://assets/ui",
	"res://art/hazards.pxl": "res://assets/hazards",
	"res://art/log.pxl": "res://assets/hazards",
	"res://art/pickups.pxl": "res://assets/pickups",
	"res://art/bamboo.pxl": "res://assets/bamboo",
	"res://art/forest_tiles.pxl": "res://assets/tiles",
	"res://art/grove.pxl": "res://assets/background",
	"res://art/sun.pxl": "res://assets/background",
	"res://art/hook_tree.pxl": "res://assets/tree",
	"res://art/temple_tiles.pxl": "res://assets/tiles",
	"res://art/temple_far.pxl": "res://assets/background",
	"res://art/temple_mid.pxl": "res://assets/background",
	"res://art/temple_near.pxl": "res://assets/background",
	"res://art/temple_cloud.pxl": "res://assets/background",
	"res://art/rubble.pxl": "res://assets/sprites",
	"res://art/iron_gate.pxl": "res://assets/sprites",
	"res://art/sliding_door.pxl": "res://assets/sprites",
	"res://art/prison_tiles.pxl": "res://assets/tiles",
	"res://art/prison_far.pxl": "res://assets/background",
	"res://art/prison_mid.pxl": "res://assets/background",
	"res://art/temple_hall_tiles.pxl": "res://assets/tiles",
	"res://art/temple_hall_far.pxl": "res://assets/background",
	"res://art/temple_hall_mid.pxl": "res://assets/background",
}


class Result:
	extends RefCounted
	var error: String = ""
	## Output PNG path -> Image it should contain.
	var images: Dictionary = {}


static func expected_outputs() -> Result:
	var result := Result.new()
	for source in SHEETS:
		var doc := _parse(source, result)
		if doc == null:
			return result
		result.images[SHEETS[source]] = PixelArt.build_sheet(doc)
	for source in SPLITS:
		var doc := _parse(source, result)
		if doc == null:
			return result
		for frame_name in doc.frame_names:
			result.images["%s/%s.png" % [SPLITS[source], frame_name]] = doc.frames[frame_name]
	return result


static func _parse(source: String, result: Result) -> PixelArt.Doc:
	var doc := PixelArt.parse(FileAccess.get_file_as_string(source))
	if doc.error != "":
		result.error = "%s: %s" % [source, doc.error]
		return null
	return doc
