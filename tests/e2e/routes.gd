# ABOUTME: Per-level routes for RouteBot, keyed by level scene path: where to jump and which moving platforms to ride.
# ABOUTME: Everything else (hopping obstacles, smashing crates, fighting) the bot works out from the level itself.
extends RefCounted

## jumps: in route order. A number jumps once the player's x passes it on any floor; a dictionary
##   {"x": ..., "on": "FloorName", "dash": true} only jumps from that floor (when "on" is given) and dash jumps
##   (when "dash" is set), for pits too wide for a plain running jump.
## rides: moving platforms in route order. The bot walks to wait_x on the "from" floor, waits until the
##   platform sits still at its start, jumps on, rides to the far end of its travel, then walks right off it.
##   Every moving platform starts at its near end (left for sideways ones, bottom for lifts).
## climbs: wall-jump shafts in route order, {"on": "ShaftFloor", "x": ..., "first": 1 or -1}: from the shaft's floor
##   past x, bounce between its walls (first toward the "first" side) until landing on another floor.
## dashes: in route order, {"x": ..., "on": "FloorName", "log": "LogName", "when": 0..1}: dash right once past x on
##   that floor (to tear a shoji screen or slip past a log); with "log", wait for that point of the log's swing first.
## off_route: enemies the bot never meets because they guard the other branch of a split route; every other enemy
##   must be defeated before the gate.
## springs: bending bamboo in route order, {"bamboo": "BambooName", "land": "FloorName"}: jump up onto the bamboo's
##   top, wait for its fling, then steer right onto the "land" floor once above it. Rope ninjas need no route: the bot
##   waits out each swing short of his anchor and slashes him while he hangs dazed.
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
	"res://scenes/levels/level_1_6.tscn": {},  # the boss arena: WardenBot fights the Gate Warden, then the bot runs on
	"res://scenes/levels/level_2_1.tscn": {
		"jumps": [{"x": 240.0, "on": "StreetA"}, {"x": 2520.0, "on": "CellarA"}],
		"climbs": [{"on": "StreetA", "x": 800.0, "first": 1}, {"on": "CellarA", "x": 2720.0, "first": 1}],
	},
	"res://scenes/levels/level_2_2.tscn": {
		# The "when" values are the middle of the widest safe window, worked out by simulating the swing and the dash.
		"dashes": [
			{"x": 960.0, "on": "CellarA", "log": "LogCellarA", "when": 0.597},
			{"x": 1490.0, "on": "CellarA"},  # through LogCellarB's reach and the shoji screen
		],
		"climbs": [{"on": "CellarA", "x": 1660.0, "first": 1}],
	},
	"res://scenes/levels/level_2_3.tscn": {
		"jumps": [{"x": 190.0, "on": "StreetA"}, {"x": 760.0, "on": "StreetA", "dash": true},
			{"x": 2560.0, "on": "RoofC"}, {"x": 4030.0, "on": "CellarE"}],
		"dashes": [
			{"x": 540.0, "on": "StreetA"},  # the shoji gate
			{"x": 1120.0, "on": "StreetB", "log": "LogStreet", "when": 0.632},
			{"x": 3180.0, "on": "CellarE", "log": "LogCellar", "when": 0.59},
			{"x": 3560.0, "on": "CellarE"},  # the cellar shoji
		],
		"climbs": [{"on": "StreetB", "x": 1515.0, "first": 1}, {"on": "CellarE", "x": 4255.0, "first": 1}],
		"off_route": ["SamuraiStreetE", "SamuraiStreetE2"],  # the street branch; the bot takes the cellar
	},
	"res://scenes/levels/level_2_5.tscn": {},  # the boss arena: StalkerBot fights Tsukikage, then the bot runs on
	"res://scenes/levels/level_2_4.tscn": {
		# Each raft ends a jump short of the next floor: jump off its far end. The lift is never needed.
		"jumps": [{"x": 190.0, "on": "StreetA"}, {"x": 1000.0, "on": "RaftA"}, {"x": 1970.0, "on": "RaftB"},
			{"x": 3440.0, "on": "RaftD"}, {"x": 4240.0, "on": "RaftF"}],
		"rides": [
			{"platform": "RaftA", "from": "StreetA", "wait_x": 660.0},
			{"platform": "RaftB", "from": "StreetB", "wait_x": 1460.0},
			{"platform": "RaftD", "from": "RoofC", "wait_x": 2900.0},
			{"platform": "RaftF", "from": "RoofE", "wait_x": 3720.0},
		],
		"climbs": [{"on": "StreetC", "x": 2530.0, "first": 1}],
		"dashes": [{"x": 4820.0, "on": "StreetD2"}],  # the shoji screen before the goal
		"off_route": ["SamuraiStreetD"],  # the street under the roof rafts
	},
	"res://scenes/levels/level_3_1.tscn": {
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}],
	},
	"res://scenes/levels/level_3_2.tscn": {
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}, {"bamboo": "BambooB", "land": "CanopyB"}],
	},
	"res://scenes/levels/level_3_3.tscn": {
		"jumps": [{"x": 2330.0, "on": "FloorB"}],
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}, {"bamboo": "BambooC", "land": "CanopyC"}],
	},
	"res://scenes/levels/level_3_4.tscn": {
		"jumps": [{"x": 230.0, "on": "FloorA"}, {"x": 2330.0, "on": "FloorB"}],
		"rides": [{"platform": "RaftA", "from": "FloorA", "wait_x": 960.0}],
		"springs": [{"bamboo": "BambooB", "land": "CanopyB"}],
	},
}


## The route for a level scene; fails loudly when a level has none, so a new level can't be skipped silently.
static func for_level(scene_path: String) -> Dictionary:
	assert(ROUTES.has(scene_path), "no RouteBot route for %s" % scene_path)
	return ROUTES.get(scene_path, {})
