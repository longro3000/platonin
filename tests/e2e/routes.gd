# ABOUTME: Per-level routes for RouteBot, keyed by level scene path: where to jump and which moving platforms to ride.
# ABOUTME: Everything else (hopping obstacles, smashing crates and walls, fighting) the bot works out from the level itself.
extends RefCounted

## heading: which way the bot sets off, 1 right (the default) or -1 left. Everything it does it can do either way: x
##   values below are passed the way it is heading, and it smashes, fights, waits and steers the way it is heading.
## Any jump (as a dictionary), dash, climb or hook may carry "heading": 1 or -1, and is then only taken while the bot heads
##   that way, for a maze route that crosses the same floor both ways.
## jumps: in route order. A number jumps once the player's x passes it on any floor; a dictionary
##   {"x": ..., "on": "FloorName", "dash": true} only jumps from that floor (when "on" is given) and dash jumps
##   (when "dash" is set), for pits too wide for a plain running jump.
## rides: moving platforms in route order. The bot walks to wait_x on the "from" floor, waits until the
##   platform sits still at its start, jumps on, rides to the far end of its travel, then walks right off it.
##   Every moving platform starts at its near end (left for sideways ones, bottom for lifts).
## climbs: wall-jump shafts in route order, {"on": "ShaftFloor", "x": ..., "first": 1 or -1}: from the shaft's floor
##   past x, bounce between its walls (first toward the "first" side) until landing on another floor.
## dashes: in route order, {"x": ..., "on": "FloorName", "log": "LogName", "when": 0..1}: dash on once past x on
##   that floor (to tear a shoji screen or slip past a log); with "log", wait for that point of the log's swing first.
## off_route: enemies the bot never meets because they guard the other branch of a split route (or that it leaves
##   behind, unaware of it, where the route says so); every other enemy must be defeated before the gate.
## springs: bending bamboo in route order, {"bamboo": "BambooName", "land": "FloorName"}: jump up onto the bamboo's
##   top, wait for its fling, then steer onto the "land" floor (the way the bot is heading) once above it. Rope ninjas
##   need no route: the bot waits out each swing short of his anchor (or, met from behind his perch, just inside it) and
##   slashes him while he hangs dazed.
## turns: in route order, {"on": "FloorName", "x": ..., "dir": -1 or 1}: once standing on that floor past x (the way the
##   bot is heading), it heads dir from then on, to double back to a gate. Jumps, dashes and climbs listed after a turn
##   trigger once the bot passes their x the new way (give them a "heading" when the bot is already past it that way).
##   Crates, breakable walls and rope ninjas are met the way the bot is heading. Off the edge of a floor into a shaft
##   the bot simply drops, still heading the same way.
## Levers and iron gates need no route: the bot slashes an unpulled lever right ahead the way it is heading, waits at a
##   closed gate right ahead until it is up (only once its lever is pulled: a route that misses the lever walks into the
##   shut gate and stalls there), and does nothing at all while the level holds still for a gate's camera pan.
## Prison guard packs need no route either: against a whole pack the bot runs at the front guard, jumps over him and
##   Dive Strikes the middle one, then fights the wounded guards as any foe.
## hooks: the Hook, in route order: {"x": ..., "on": "FloorName" (optional), "aim": &"ahead", &"up" or &"down", "ring": "NodePath",
##   "release": degrees, "land": "FloorName" (optional)}. Past x (and standing on "on", when given; without it the hook may be
##   fired in the air) the bot holds the aim and taps I until it catches the ring (a HookRing, or a tree's HookTree/HookPoint).
##   While swinging it holds its heading to pump, and jumps off once the swing is "release" degrees (default 35) past straight
##   down on the heading side and moving that way. Then it steers until its feet are over the "land" floor, or, without "land",
##   leaves it to the next hook (which has no "on") or the rest of the bot.
## hook_drops: {"tree": "TreeName", "foe": "EnemyName"} or {"ledge": "FloorName", "foe": "EnemyName"}, in route order. Once
##   on that tree's canopy or that see-through ledge (a jump, fall or hook before it puts him there), the bot steers over
##   the foe until it is in the Hook's reach straight below, then holds S and taps I.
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
		"jumps": [{"x": 240.0, "on": "StreetA"}],
		"rides": [{"platform": "RaftCellar", "from": "CellarA", "wait_x": 2380.0}],
		"climbs": [{"on": "StreetA", "x": 800.0, "first": 1}, {"on": "CellarA2", "x": 2720.0, "first": 1}],
		# Off the end of the street into the vault cellar, then back left into the cracked wall to the gate.
		"turns": [{"on": "CellarB", "x": 3700.0, "dir": -1}],
		"off_route": ["ArcherStreetD"],  # the dead-end street past the vault
	},
	"res://scenes/levels/level_2_2.tscn": {
		# The "when" values are the middle of the widest safe window, worked out by simulating the swing and the dash.
		"dashes": [
			{"x": 960.0, "on": "CellarA", "log": "LogCellarA", "when": 0.597},
			{"x": 1490.0, "on": "CellarA"},  # through LogCellarB's reach and the shoji screen
		],
		"climbs": [{"on": "CellarA", "x": 1660.0, "first": 1}],
		"jumps": [{"x": 1975.0, "on": "StreetC"}],
		"rides": [{"platform": "RaftE", "from": "RoofD", "wait_x": 3600.0}],
		"off_route": ["ArcherStreetB"],  # the street above the cellar logs
	},
	"res://scenes/levels/level_2_3.tscn": {
		"jumps": [{"x": 190.0, "on": "StreetA"}, {"x": 760.0, "on": "StreetA", "dash": true},
			{"x": 2560.0, "on": "RoofC"}, {"x": 4320.0, "on": "CellarE2"}],
		"rides": [{"platform": "RaftCellar", "from": "CellarE", "wait_x": 3940.0}],
		"dashes": [
			{"x": 540.0, "on": "StreetA"},  # the shoji gate
			{"x": 1120.0, "on": "StreetB", "log": "LogStreet", "when": 0.632},
			{"x": 3180.0, "on": "CellarE", "log": "LogCellar", "when": 0.59},
			{"x": 3560.0, "on": "CellarE"},  # the cellar shoji
		],
		"climbs": [{"on": "StreetB", "x": 1515.0, "first": 1}],
		"off_route": ["SamuraiStreetE", "SamuraiStreetE2"],  # the street branch; the bot takes the cellar
	},
	"res://scenes/levels/level_2_5.tscn": {},  # the boss arena: StalkerBot fights Tsukikage, then the bot runs on
	"res://scenes/levels/level_3_7.tscn": {
		# Out of the tunnel by its bamboo, then the arena: KagariBot fights Kagari, then the bot runs on to the shrine.
		"springs": [{"bamboo": "BambooOut", "land": "Clearing"}],
	},
	"res://scenes/levels/level_2_4.tscn": {
		# Each raft ends a jump short of the next floor: jump off its far end. The lift is never needed.
		"jumps": [{"x": 190.0, "on": "StreetA"}, {"x": 1000.0, "on": "RaftA"}, {"x": 1970.0, "on": "RaftB"},
			{"x": 3440.0, "on": "RaftD"}, {"x": 4240.0, "on": "RaftF"}],
		"rides": [
			{"platform": "RaftA", "from": "StreetA", "wait_x": 660.0},
			{"platform": "RaftB", "from": "StreetB", "wait_x": 1460.0},
			{"platform": "RaftD", "from": "RoofC", "wait_x": 2900.0},
			{"platform": "RaftF", "from": "RoofE", "wait_x": 3720.0},
			{"platform": "LiftH", "from": "StreetD2", "wait_x": 5150.0},  # up to the gate's roof
		],
		"climbs": [{"on": "StreetC", "x": 2530.0, "first": 1}],
		"dashes": [{"x": 4820.0, "on": "StreetD2"}],  # the shoji screen before the goal
		"off_route": ["SamuraiStreetD"],  # the street under the roof rafts
	},
	"res://tests/e2e/fixtures/hook_course.tscn": {
		# Across a pit by a ring, across a second by a ring and then a tree's branch, onto a canopy over a monk, past a guarded monk.
		"hooks": [
			{"x": 880.0, "on": "FloorA", "aim": &"up", "ring": "Ring1", "land": "FloorB"},
			{"x": 1680.0, "on": "FloorB", "aim": &"up", "ring": "Ring2"},
			{"x": 2060.0, "aim": &"ahead", "ring": "TreeFar/HookPoint", "land": "FloorC"},
		],
		"jumps": [{"x": 2680.0, "on": "FloorC"}],
		"hook_drops": [{"tree": "TreeYard", "foe": "MonkYard"}],
	},
	"res://tests/e2e/fixtures/maze_course.tscn": {
		# Left from the top right (the lever, the crate, the rope ninja) and down the shaft to the bottom band; back right
		# through the lever's gate and up the wall-jump shaft to the middle band; left through the breakable wall, the guard
		# pack and the far lever's gate, and down to the goal.
		"heading": -1,
		"turns": [{"on": "Rock10", "x": 960.0, "dir": 1}, {"on": "Rock7", "x": 2100.0, "dir": -1}],
		"climbs": [{"on": "Rock10", "x": 2330.0, "first": 1, "heading": 1}],
	},
	# Each log's "when" is the middle of its widest safe window, worked out by simulating the swing and the dash.
	"res://scenes/levels/level_3_1.tscn": {
		"jumps": [{"x": 230.0, "on": "FloorA"}],
		"dashes": [{"x": 890.0, "on": "FloorA", "log": "LogFloorA", "when": 0.583}],
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}],
		# On past the far foes, then back left into the bank's cracked face to the gate.
		"turns": [{"on": "FloorB", "x": 4400.0, "dir": -1}],
	},
	"res://scenes/levels/level_3_2.tscn": {
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}, {"bamboo": "BambooB", "land": "CanopyB"},
			{"bamboo": "BambooC", "land": "CanopyC"}],
		"dashes": [{"x": 3240.0, "on": "FloorC", "log": "LogFloorC", "when": 0.583}],
	},
	"res://scenes/levels/level_3_3.tscn": {
		"jumps": [{"x": 2680.0, "on": "FloorB"}],
		"dashes": [{"x": 2190.0, "on": "FloorB", "log": "LogFloorB", "when": 0.583}],
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}, {"bamboo": "BambooC", "land": "CanopyC"}],
	},
	"res://scenes/levels/level_3_4.tscn": {
		"jumps": [{"x": 230.0, "on": "FloorA"}, {"x": 2630.0, "on": "FloorB"}],
		"dashes": [{"x": 690.0, "on": "FloorA", "log": "LogFloorA", "when": 0.583}],
		"rides": [{"platform": "RaftA", "from": "FloorA", "wait_x": 1260.0}],
		"springs": [{"bamboo": "BambooB", "land": "CanopyB"}, {"bamboo": "BambooD", "land": "CanopyD"}],
	},
	"res://scenes/levels/level_3_5.tscn": {
		# Off FloorA's end into the root cave, past its log, then out by the cave's bamboo and up to the cliff.
		"jumps": [{"x": 230.0, "on": "FloorA"}, {"x": 4630.0, "on": "Cliff"}],
		"dashes": [{"x": 1490.0, "on": "CaveA", "log": "LogCave", "when": 0.583}],
		"springs": [{"bamboo": "BambooCave", "land": "FloorC"}, {"bamboo": "BambooD", "land": "CanopyD"},
			{"bamboo": "BambooE", "land": "Cliff"}],
	},
	"res://scenes/levels/level_3_6.tscn": {
		# Up to the ridges, across the crumbling planks, down to the floor and into the tunnel past its log.
		"springs": [{"bamboo": "BambooA", "land": "CanopyA"}, {"bamboo": "BambooB", "land": "Ridge"}],
		"jumps": [{"x": 2630.0, "on": "Ridge"}],
		"dashes": [{"x": 4940.0, "on": "TunnelFloor", "log": "LogTunnel", "when": 0.583}],
	},
	"res://scenes/levels/level_4_1.tscn": {
		# From the veranda's end onto the near maple, down on the terrace samurai; across the gap by the near and far
		# maples' branches; from the overlook onto the courtyard maple, down on the first monk.
		"jumps": [{"x": 2010.0, "on": "Veranda"}, {"x": 3540.0, "on": "Overlook"}],
		"hook_drops": [{"tree": "TreeNear", "foe": "SamuraiTerrace"}, {"tree": "TreeCourtyard", "foe": "MonkCourtyard"}],
		"hooks": [
			{"x": 2180.0, "on": "Terrace", "aim": &"up", "ring": "TreeNear/HookPoint"},
			{"x": 2340.0, "aim": &"ahead", "ring": "TreeFar/HookPoint", "land": "FloorB"},
		],
	},
	"res://scenes/levels/level_4_2.tscn": {
		# Over the spikes, up onto the stage and across its planks; the two rings over the drop to the veranda; from its
		# end onto the maple, down on the lower deck's monk; the maple's branch and the third ring across to the next
		# lower deck, and from its end over the spikes at the foot of the mountainside.
		"jumps": [{"x": 230.0, "on": "FloorA"}, {"x": 4090.0, "on": "VerandaB"}, {"x": 5580.0, "on": "DeckC"}],
		"hooks": [
			{"x": 2900.0, "on": "DeckA2", "aim": &"ahead", "ring": "RingA1"},
			{"x": 3240.0, "aim": &"ahead", "ring": "RingA2", "land": "VerandaB"},
			{"x": 4100.0, "on": "DeckB2", "aim": &"ahead", "ring": "TreeB/HookPoint"},
			{"x": 4440.0, "aim": &"ahead", "ring": "RingC", "land": "DeckC"},
		],
		"hook_drops": [{"tree": "TreeB", "foe": "MonkDeckB"}],
	},
	"res://scenes/levels/level_4_3.tscn": {
		# Over the spikes; from the terrace's end onto the maple, down on the court's monk; down the stairway into the
		# mountain, across the chasm by the two roof rings, past the log, and out up the shaft by the bending bamboo.
		"jumps": [{"x": 230.0, "on": "FloorA"}, {"x": 1760.0, "on": "Terrace"}],
		"hook_drops": [{"tree": "TreeCourt", "foe": "MonkCourt"}],
		"hooks": [
			{"x": 3500.0, "on": "CaveA", "aim": &"ahead", "ring": "RingCaveA"},
			{"x": 3840.0, "aim": &"ahead", "ring": "RingCaveB", "land": "CaveB"},
		],
		"dashes": [{"x": 4490.0, "on": "CaveB", "log": "LogCaveB", "when": 0.583}],
		"springs": [{"bamboo": "BambooOut", "land": "FloorC"}],
	},
	"res://scenes/levels/level_4_4.tscn": {
		# Right along the top band through the lever's gate and down the shaft, right through the guard pack and down
		# the far shaft, then back left along the bottom band (Rock16) to the gate. The shortcut side's samurai, the
		# middle band's monk and the lower tunnel's rope ninja wait off the lit way.
		"turns": [{"on": "Rock16", "x": 3500.0, "dir": -1}],
		"off_route": ["Samurai2", "Monk1", "Ninja2"],
	},
	"res://scenes/levels/level_4_5.tscn": {
		# Right along the top band (Rock4, then Rock5), jumping over the hole that drops to the dark band, through the guard
		# pack and down the far drop; left along the landing band (Rock10) and down the deep drop; left along the bottom (Rock17)
		# to pull the lever (the camera pans to its far gate), up the wall-jump shaft beside it, and right along the goal
		# band (Rock14) through the risen gate to the wall the goal hides behind. The dark band's ninja and samurai, and
		# the dark tunnels' monk, ninja and samurai, wait off the lit way.
		"jumps": [{"x": 1370.0, "on": "Rock4"}],
		"turns": [{"on": "Rock10", "x": 3650.0, "dir": -1}, {"on": "Rock14", "x": 400.0, "dir": 1}],
		"climbs": [{"on": "Rock17", "x": 140.0, "first": -1, "heading": -1}],
		"off_route": ["Ninja2", "Samurai2", "Monk1", "Ninja3", "Samurai3"],
	},
	"res://scenes/levels/level_4_6.tscn": {
		# Right along the top band (Rock8) and down the hole at its end onto the hall's ledge (Ledge1); right off it along the
		# hall's floor (Rock17) and down the east drop into the upper block (Rock23); left and down its hole into the middle
		# block (Rock26), left and down its hole into the bottom block (Rock29); right to the first lever at its far end (the
		# camera pans to its gate), then left under the crawl to the long climb's foot and up it, out of its top through the
		# risen gate and down the hole beside it into the vault (Rock21); left to the second lever (the camera pans to the
		# goal's gate), through the cracked wall and up the climb behind it, out of its top through that gate onto the goal
		# climb's foot (Rock12), and up the goal climb and down into the goal cell. The ledge's drop-and-swing is optional:
		# the pack keeps the hall's west end, behind the bot walking off the ledge's east end. The cell row's archer past the
		# first gate, and the upper block's archer and samurai past its hole, wait off the lit way.
		"turns": [{"on": "Rock23", "x": 3500.0, "dir": -1}, {"on": "Rock29", "x": 2240.0, "dir": 1},
			{"on": "Rock29", "x": 3580.0, "dir": -1}],
		"climbs": [{"on": "Rock29", "x": 1880.0, "first": -1, "heading": -1},
			{"on": "Rock21", "x": 1040.0, "first": -1, "heading": -1},
			{"on": "Rock12", "x": 720.0, "first": -1, "heading": -1}],
		"off_route": ["Pack1Guard1", "Pack1Guard2", "Pack1Guard3", "Archer1", "Archer2", "Samurai3"],
	},
	"res://scenes/levels/level_4_7.tscn": {
		# Left along the top gallery and down its hole onto the hall's west shelf (Rock7); right, over the hole down to the
		# middle gallery, across the first ledge (Ledge1) and a running jump off its end past the pack under it, up the
		# steps and across the second ledge (Ledge2), and a running jump off its end past that pack into the hall's east
		# drop: down through the middle gallery onto the oubliette's ledge (Ledge4). Down + Hook onto the pack below (it
		# faces away, so the Hook's strike is a sneak attack), then left along the oubliette's floor (Rock31), over the
		# notch to its lever (Rock30), and Up + Hook to the ring just past it, holding left (no pumping) until the swing
		# lets him go onto the stair's low step (Ledge5); a dash jump over the gap onto the high step (Ledge3) and up
		# onto the rock rim (Rock26). Left through the risen gate, down into the bottom chamber and on under the crawls to
		# the second lever; through the cracked wall and up the short climb, out of its top onto the landing's floor east of
		# it (Rock22), a dash jump back west over the climb's top onto the step's foot (Rock21), up onto the step (Rock20)
		# and up the goal shaft above it into the goal cell, then left through that gate. The hall's packs keep their sunken
		# floors behind the bot's jumps; the middle gallery's archer and monk wait on the dark way; the oubliette's last two
		# guards, still facing away when the bot walks off west, may be left behind there.
		"heading": -1,
		"turns": [{"on": "Rock7", "x": 400.0, "dir": 1}, {"on": "Rock31", "x": 3136.0, "dir": -1}],
		"jumps": [{"x": 1005.0, "on": "Rock7"}, {"x": 1740.0, "on": "Ledge1"}, {"x": 2900.0, "on": "Ledge2"},
			{"x": 3250.0, "on": "Rock31", "heading": -1}, {"x": 2640.0, "on": "Ledge5", "dash": true, "heading": -1},
			{"x": 2420.0, "on": "Ledge3", "heading": -1}, {"x": 1060.0, "on": "Rock22", "dash": true, "heading": -1}],
		"hook_drops": [{"ledge": "Ledge4", "foe": "Pack3Guard1"}],
		"hooks": [{"x": 2938.0, "on": "Rock30", "aim": &"up", "ring": "Ring3", "land": "Ledge5", "heading": -1}],
		"climbs": [{"on": "Rock29", "x": 990.0, "first": -1, "heading": -1},
			{"on": "Rock20", "x": 816.0, "first": -1, "heading": -1}],
		"off_route": ["Pack1Guard1", "Pack1Guard2", "Pack1Guard3", "Pack2Guard1", "Pack2Guard2", "Pack2Guard3",
			"Pack3Guard2", "Pack3Guard3", "Archer1", "Monk2"],
	},
	# The arena: SuperGuardBot fights the Super Guard from the ledges, then the bot runs on right, jumps onto the low plinth
	# at the right wall's foot (too low a step to hop by sight), through the exit gate and up the stairs to the goal,
	# Kasumi following.
	"res://scenes/levels/level_4_8.tscn": {"jumps": [{"x": 1420.0, "on": "Floor"}]},
}


## The route for a level scene; fails loudly when a level has none, so a new level can't be skipped silently.
static func for_level(scene_path: String) -> Dictionary:
	assert(ROUTES.has(scene_path), "no RouteBot route for %s" % scene_path)
	return ROUTES.get(scene_path, {})
