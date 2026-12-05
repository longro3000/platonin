# ABOUTME: Roof Stalker fight brain for the e2e RouteBot: stays on the street, steps clear of the dive mark, the tiles and
# ABOUTME: the fan's stars, jumps the chain, and slashes Tsukikage while he is stuck on the street after a dive.
extends RefCounted

## Half-widths used to judge a hit: Hopmaru's body, a tile, a star, and Tsukikage's body.
const PLAYER_HALF := 16.0
const TILE_HALF := 14.0
const STAR_HALF := 7.0
const BODY_HALF := 15.0
## Extra room the bot leaves around anything about to land (less for a star: the gaps in the fan are narrow).
const MARGIN := 12.0
const STAR_MARGIN := 6.0
## How far each side of Hopmaru the bot looks for a safe spot, and in what steps.
const SEARCH := 360.0
const SEARCH_STEP := 6.0
## Hopmaru's height: a star's path counts while it is this low over the street.
const PLAYER_HEIGHT := 32.0
## Stand this far from his center to slash him: clear of his body, inside the katana's reach.
const SLASH_NEAR := 42.0
const SLASH_FAR := 54.0
## Walking in, let go this far outside slashing range while still moving faster than COAST_SPEED, and coast in.
const BRAKE_ROOM := 24.0
const COAST_SPEED := 120.0
## Stop slashing and step back this many seconds before he leaps off the street, and keep this far from him as he goes.
const LEAVE_EARLY := 0.3
const LEAP_ROOM := 72.0
## Jump the chain once its front is this close (it crosses the street in half a second), or as its wind-up ends.
const CHAIN_JUMP_GAP := 320.0
const CHAIN_JUMP_LEAD := 0.05
## Between moves, wait near the arena's middle (within this much), so every dodge has room both ways.
const HOME_SLACK := 80.0
## Never stand closer than this to an arena wall.
const WALL_ROOM := 30.0

var level: Level


func _init(on_level: Level) -> void:
	level = on_level


## True while the fight is on: the arena has started and the boss is not yet beaten.
func fighting() -> bool:
	var arena := level.boss_arena
	return arena != null and arena.has_started() and not arena.is_cleared() and is_instance_valid(arena.boss())


## What to press this frame: {"move": -1/0/1, "jump": bool, "slash": bool, "dash": bool}. Call once per physics frame.
func decide() -> Dictionary:
	var boss := level.boss_arena.boss() as RoofStalker
	var brain := boss.brain
	var player := level.player
	if not player.controls_enabled:
		return _press(0)
	var px := player.global_position.x
	if _chain_due(brain, px) and player.is_on_floor():
		return _press(0, true)
	if not player.is_on_floor():
		return _press(0)
	if _danger(px, boss):
		return _press(_toward(_safe_spot(px, boss), px))
	if brain.state == StalkerBrain.State.GROUNDED:
		var dx := boss.global_position.x - px
		var toward := 1 if dx >= 0.0 else -1
		if brain.time_left() < LEAVE_EARLY:
			return _press(-toward if absf(dx) < LEAP_ROOM else 0)
		return _punish(absf(dx), toward, player)
	var home := (_arena_left() + _arena_right()) / 2.0
	if absf(px - home) > HOME_SLACK and _nothing_falling():
		return _step(_toward(home, px), px, boss)
	return _press(0)


## Close in on him and slash, facing him.
func _punish(dist: float, toward: int, player: Player) -> Dictionary:
	if dist > SLASH_FAR:
		var closing := player.velocity.x * toward
		return _press(0 if dist < SLASH_FAR + BRAKE_ROOM and closing > COAST_SPEED else toward)
	if dist < SLASH_NEAR:
		return _press(-toward)
	if player.facing() != float(toward):
		return _press(toward)
	return _press(0, false, true)


## True when the chain is about to reach Hopmaru: the end of its wind-up, or its front sweeping in close.
func _chain_due(brain: StalkerBrain, px: float) -> bool:
	if brain.state == StalkerBrain.State.WINDUP and brain.move == StalkerBrain.Move.CHAIN:
		return brain.time_left() <= CHAIN_JUMP_LEAD
	if not brain.is_chain_sweeping():
		return false
	var gap := (px - brain.chain_front()) * brain.facing
	return gap > -PLAYER_HALF and gap < CHAIN_JUMP_GAP


## Whether standing at x gets Hopmaru hit by something about to land: the dive and its burst, a tile, a star.
func _danger(x: float, boss: RoofStalker) -> bool:
	var brain := boss.brain
	var diving := brain.state == StalkerBrain.State.DIVE \
		or (brain.state == StalkerBrain.State.WINDUP and brain.move == StalkerBrain.Move.DIVE)
	if diving and absf(x - brain.target_x) < brain.tuning.dive_burst_reach + PLAYER_HALF + MARGIN:
		return true
	if _on_street(boss):
		var punishing := brain.state == StalkerBrain.State.GROUNDED and brain.time_left() > LEAVE_EARLY
		var room := BODY_HALF + PLAYER_HALF + 4.0 if punishing else LEAP_ROOM
		if absf(x - boss.global_position.x) < room:
			return true
	for node in level.get_tree().get_nodes_in_group("tile_drops"):
		var tile := node as TileDrop
		if absf(x - tile.global_position.x) < TILE_HALF + PLAYER_HALF + MARGIN:
			return true
	for node in level.get_tree().get_nodes_in_group("thrown_stars"):
		if _star_crosses(node as ThrownStar, x):
			return true
	return false


## Whether a star still in flight passes through Hopmaru's height at x: its path's last PLAYER_HEIGHT pixels above
## the street, widened by both half-widths and the margin.
func _star_crosses(star: ThrownStar, x: float) -> bool:
	if not star.monitoring:
		return false
	var to := star.landing_spot()
	var from := star.global_position
	var drop := to.y - from.y
	if drop <= 0.0:
		return absf(x - to.x) < STAR_HALF + PLAYER_HALF + STAR_MARGIN
	var slope := (to.x - from.x) / drop
	var high_x := to.x - slope * minf(PLAYER_HEIGHT, drop)
	var lo := minf(to.x, high_x) - STAR_HALF - PLAYER_HALF - STAR_MARGIN
	var hi := maxf(to.x, high_x) + STAR_HALF + PLAYER_HALF + STAR_MARGIN
	return x > lo and x < hi


## Whether he is down on the street (stuck after a dive, roaring there, or just leaping off it).
func _on_street(boss: RoofStalker) -> bool:
	return boss.global_position.y + RoofStalker.HALF_HEIGHT > boss.street_y - LEAP_ROOM


## True once no tile or star is still on its way down.
func _nothing_falling() -> bool:
	var tree := level.get_tree()
	return tree.get_nodes_in_group("tile_drops").is_empty() and tree.get_nodes_in_group("thrown_stars").is_empty()


## Walks one way, unless the next step would be into danger.
func _step(dir: int, px: float, boss: RoofStalker) -> Dictionary:
	if dir != 0 and _danger(px + dir * SEARCH_STEP * 4.0, boss):
		return _press(0)
	return _press(dir)


## The nearest spot within SEARCH that is out of danger and away from the walls (or Hopmaru's own spot if none is).
func _safe_spot(px: float, boss: RoofStalker) -> float:
	var steps := int(SEARCH / SEARCH_STEP)
	for i in range(1, steps + 1):
		for side in [-1.0, 1.0]:
			var x: float = px + side * i * SEARCH_STEP
			if x < _arena_left() + WALL_ROOM or x > _arena_right() - WALL_ROOM:
				continue
			if not _danger(x, boss):
				return x
	return px


func _toward(x: float, px: float) -> int:
	return 0 if absf(x - px) < 3.0 else (1 if x > px else -1)


func _arena_left() -> float:
	return level.boss_arena.entry_gate().world_rect().end.x


func _arena_right() -> float:
	return level.boss_arena.exit_gate().world_rect().position.x


func _press(move: int, jump: bool = false, slash: bool = false, dash: bool = false) -> Dictionary:
	return {"move": move, "jump": jump, "slash": slash, "dash": dash}
