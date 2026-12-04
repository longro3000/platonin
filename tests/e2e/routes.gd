# ABOUTME: Per-level routes for RouteBot, keyed by level scene path: where to jump and which moving platforms to ride.
# ABOUTME: Everything else (hopping obstacles, smashing crates, fighting) the bot works out from the level itself.
extends RefCounted

## jumps: in route order. A number jumps once the player's x passes it on any floor; a dictionary
##   {"x": ..., "on": "FloorName", "dash": true} only jumps from that floor (when "on" is given) and dash jumps
##   (when "dash" is set), for pits too wide for a plain running jump.
## rides: moving platforms in route order. The bot walks to wait_x on the "from" floor, waits until the
##   platform sits still at its start, jumps on, rides to the far end of its travel, then walks right off it.
##   Every moving platform starts at its near end (left for sideways ones, bottom for lifts).
## dummies: training dummy attacks, {"x": ..., "action": &"throw" or &"slash"}, made while running past x.
const ROUTES := {
	"res://scenes/main.tscn": {
		"jumps": [{"x": 640.0, "dash": true}, 1260.0, 1900.0],
		"rides": [
			{"platform": "LedgeHigh", "from": "LedgeLow", "wait_x": 1430.0},
			{"platform": "Lift", "from": "GroundC", "wait_x": 2140.0},
		],
		"dummies": [
			{"x": 200.0, "action": &"throw"},  # shuriken at DummyThrowTarget
			{"x": 520.0, "action": &"slash"},  # katana at DummySlashTarget
		],
	},
	"res://scenes/levels/level_1_2.tscn": {
		"jumps": [{"x": 590.0, "dash": true}],
		"rides": [
			{"platform": "Bridge", "from": "GroundB", "wait_x": 1380.0},
			{"platform": "Lift", "from": "GroundC", "wait_x": 2304.0},
		],
	},
	"res://scenes/levels/level_1_3.tscn": {
		"jumps": [{"x": 2250.0, "on": "GroundB", "dash": true}],
		"rides": [
			{"platform": "BridgeA", "from": "GroundA", "wait_x": 520.0},
			{"platform": "BridgeB", "from": "Island", "wait_x": 1300.0},
		],
	},
	"res://scenes/levels/level_1_4.tscn": {
		"jumps": [],
		"rides": [
			{"platform": "LiftA", "from": "GroundA", "wait_x": 744.0},
			{"platform": "Bridge", "from": "RampartLow", "wait_x": 1360.0},
			{"platform": "LiftB", "from": "RampartHigh", "wait_x": 2234.0},
		],
	},
	"res://scenes/levels/level_1_5.tscn": {
		"jumps": [{"x": 710.0, "dash": true}],
		"rides": [
			{"platform": "Bridge", "from": "GroundB", "wait_x": 1460.0},
			{"platform": "Lift", "from": "Island", "wait_x": 2364.0},
		],
	},
}


## The route for a level scene; fails loudly when a level has none, so a new level can't be skipped silently.
static func for_level(scene_path: String) -> Dictionary:
	assert(ROUTES.has(scene_path), "no RouteBot route for %s" % scene_path)
	return ROUTES.get(scene_path, {})
