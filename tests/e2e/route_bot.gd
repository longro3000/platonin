# ABOUTME: Shared e2e driver that plays a level with real input events, following its route in tests/e2e/routes.gd:
# ABOUTME: runs right, jumps (or dash jumps) where told, rides platforms and lifts, smashes crates, hops obstacles, fights.
extends RefCounted

const Routes := preload("res://tests/e2e/routes.gd")
## Look this far ahead of the player's center for an obstacle to hop.
const OBSTACLE_PROBE := 24.0
## Board a moving platform once it has sat still at its start for this many frames (so the bot jumps during
## the pause, not as it leaves).
const BOARD_QUIET_FRAMES := 2
## While jumping onto a moving platform, stop steering once this close to its middle.
const STEER_DEADZONE := 8.0
## How far below an enemy's feet to look for the floor it stands on.
const FLOOR_PROBE := 24.0
## Slash a breakable crate whose center is this close ahead.
const SMASH_REACH := 50.0
const JUMP_HOLD_FRAMES := 20
## Throw at archers this close; the shuriken flies 256px.
const THROW_REACH := 220.0
## Start closing in on a samurai this close.
const MELEE_ENGAGE := 110.0
## Slash once the samurai is within the katana's reach (its hitbox spans 10..58px in front).
const SLASH_REACH := 50.0
## Closer than this, the katana would swing past the samurai, so back off first.
const TOO_CLOSE := 16.0
## Frames between attacks; longer than the katana and shuriken cooldowns.
const ATTACK_GAP_FRAMES := 24
const TAP_FRAMES := 2

var level: Level
## When false, the bot ignores enemies and just runs the route.
var fights := true

## This level's route (see routes.gd).
var _route: Dictionary
var _next_jump := 0
var _jump_hold_left := 0
## Set on the frame the bot taps dash for a dash jump; it jumps on the next frame, mid-dash.
var _dash_jump_pending := false
var _next_dummy := 0
var _attack_wait := 0
var _move_dir := 0
## Index of the route's ride in progress (or next up).
var _ride := 0
## True from the jump onto the ride's platform until landing.
var _boarding := false
## Consecutive frames the ride's platform has not moved, and where it was last frame.
var _quiet_frames := 0
var _last_platform_pos := Vector2.INF
## Action name -> frames until the bot lets go of it.
var _releases := {}


func _init(start_level: Level) -> void:
	restart_on(start_level)


## Points the bot at a fresh level (after a reset, or the chapter's next level) and starts its route over.
func restart_on(fresh: Level) -> void:
	if _jump_hold_left > 0:
		send(&"jump", false)  # let go, or the fresh level's first jump would not count as a new press
	level = fresh
	_route = Routes.for_level(fresh.scene_file_path)
	_next_jump = 0
	_dash_jump_pending = false
	_next_dummy = 0
	_jump_hold_left = 0
	_attack_wait = 0
	_ride = 0
	_boarding = false
	_quiet_frames = 0
	_last_platform_pos = Vector2.INF


## Call once per physics frame.
func step() -> void:
	_tick_releases()
	_tick_jump_hold()
	_attack_wait = maxi(_attack_wait - 1, 0)
	var enemy := _nearest_enemy_in_reach() if fights else null
	if enemy:
		_fight(enemy)
		return
	if _drive_rides():
		return
	if _smash_breakable_ahead():
		return
	_set_move(1)
	_drive_jump()
	_hop_obstacle()
	_drive_dummies()


## Stops and slashes a breakable crate right in front of the player. Returns true while doing so.
func _smash_breakable_ahead() -> bool:
	var player := level.player
	if not player.is_on_floor():
		return false
	for node in level.get_tree().get_nodes_in_group("cover"):
		var crate := node as Breakable
		if crate == null or crate.is_broken():
			continue
		var dx := crate.global_position.x - player.global_position.x
		var dy := (crate.global_position.y - 16.0) - player.global_position.y
		if dx > 0.0 and dx <= SMASH_REACH and absf(dy) < 24.0:
			if player.facing() < 0.0:
				_set_move(1)  # turn toward the crate first (steering onto a lift can leave him facing left)
				return true
			_set_move(0)
			if _attack_wait == 0:
				_tap(&"slash")
				_attack_wait = ATTACK_GAP_FRAMES
			return true
	return false


## Rides the route's moving platforms in order: wait on the "from" floor at wait_x until the platform sits still at
## its start, jump on steering for its middle, ride to the far end, then let the rest of the bot walk off it.
## Returns true while it is in charge of movement.
func _drive_rides() -> bool:
	var rides: Array = _route.get("rides", [])
	if _ride >= rides.size():
		return false
	var ride: Dictionary = rides[_ride]
	var platform: Platform = level.get_node(ride.platform)
	_track_quiet(platform)
	var player := level.player
	var floor := player.standing_on()
	var on_floor := player.is_on_floor()
	if on_floor and floor == platform:
		_boarding = false
		if _resting_at(platform, platform.route_start() + platform.travel):
			_next_ride()
			return false
		_set_move(0)
		return true
	if _boarding:
		if on_floor and _jump_hold_left == 0:
			_boarding = false  # missed: landed back where we started, so wait for the next pass
		else:
			_steer_over(platform)
			return true
	if on_floor and floor == level.get_node(ride.from) and player.global_position.x >= ride.wait_x:
		if _jump_hold_left == 0 and _resting_at(platform, platform.route_start()):
			_boarding = true
			_start_jump()
			_steer_over(platform)
		else:
			_set_move(0)
		return true
	return false


func _next_ride() -> void:
	_ride += 1
	_quiet_frames = 0
	_last_platform_pos = Vector2.INF


## True once the platform has sat still at the given spot for a few frames.
func _resting_at(platform: Platform, spot: Vector2) -> bool:
	return platform.position.distance_to(spot) < 1.0 and _quiet_frames >= BOARD_QUIET_FRAMES


func _track_quiet(platform: Platform) -> void:
	_quiet_frames = _quiet_frames + 1 if platform.position == _last_platform_pos else 0
	_last_platform_pos = platform.position


func _steer_over(platform: Platform) -> void:
	var dx := platform.global_position.x - level.player.global_position.x
	_set_move(0 if absf(dx) < STEER_DEADZONE else int(signf(dx)))


## Jumps over a crate, barrel or other low obstacle right in front of the player.
func _hop_obstacle() -> void:
	var player := level.player
	if _jump_hold_left > 0 or not player.is_on_floor() or _move_dir == 0:
		return
	var from := player.global_position
	if _world_hit(from, from + Vector2(OBSTACLE_PROBE * _move_dir, 0.0)):
		_start_jump()


## True when level geometry (not the player) lies between the two points.
func _world_hit(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, Combat.WORLD_LAYER, [level.player.get_rid()])
	return not level.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _nearest_enemy_in_reach() -> Enemy:
	var player := level.player
	if not player.is_on_floor():
		return null
	var best: Enemy = null
	var best_dist := INF
	for node in level.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.health.is_dead():
			continue
		var offset := enemy.global_position - player.global_position
		var reach := THROW_REACH if enemy.tuning.attack_kind == EnemyTuning.AttackKind.RANGED else MELEE_ENGAGE
		if absf(offset.x) > reach or _floor_under(enemy) != player.standing_on():
			continue  # too far, or on another platform (where it can't see the player either)
		if _world_hit(player.global_position, enemy.global_position):
			continue  # behind cover: no clear shot
		if absf(offset.x) < best_dist:
			best = enemy
			best_dist = absf(offset.x)
	return best


## The world-layer body right under a node's feet (or null).
func _floor_under(node: Node2D) -> Object:
	var from := node.global_position
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, FLOOR_PROBE), Combat.WORLD_LAYER,
		[level.player.get_rid()])
	var hit := level.get_world_2d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() else hit.collider


func _fight(enemy: Enemy) -> void:
	var player := level.player
	var dx := enemy.global_position.x - player.global_position.x
	var toward := 1 if dx >= 0.0 else -1
	var melee := enemy.tuning.attack_kind == EnemyTuning.AttackKind.MELEE
	if melee and absf(dx) < TOO_CLOSE:
		_set_move(-toward)
		return
	if melee and absf(dx) > SLASH_REACH:
		_set_move(toward)
		return
	if player.facing() != float(toward):
		_set_move(toward)
		return
	_set_move(0)
	if _attack_wait == 0:
		_tap(&"slash" if melee else &"throw")
		_attack_wait = ATTACK_GAP_FRAMES


## Lets go of the jump button once a jump has been held long enough. Runs every frame, whatever else
## the bot is doing, so the button is never left held down (which would swallow the next jump).
func _tick_jump_hold() -> void:
	if _jump_hold_left > 0:
		_jump_hold_left -= 1
		if _jump_hold_left == 0:
			send(&"jump", false)


func _drive_jump() -> void:
	var jumps: Array = _route.get("jumps", [])
	if _jump_hold_left > 0 or _next_jump >= jumps.size():
		return
	var jump = jumps[_next_jump]
	var at_x: float = jump.x if jump is Dictionary else jump
	var player := level.player
	if _dash_jump_pending:
		_dash_jump_pending = false
		_start_jump()
		_next_jump += 1
		return
	if jump is Dictionary and jump.has("on") and player.standing_on() != level.get_node(jump.on):
		return
	if player.global_position.x >= at_x and player.is_on_floor():
		if jump is Dictionary and jump.get("dash", false):
			_tap(&"dash")
			_dash_jump_pending = true
			return
		_start_jump()
		_next_jump += 1


func _start_jump() -> void:
	send(&"jump", true)
	_jump_hold_left = JUMP_HOLD_FRAMES


## Training dummy attacks from the route; the bot keeps running while it swings or throws.
func _drive_dummies() -> void:
	var dummies: Array = _route.get("dummies", [])
	if _next_dummy >= dummies.size():
		return
	var attack: Dictionary = dummies[_next_dummy]
	if level.player.global_position.x >= attack.x:
		_next_dummy += 1
		_tap(attack.action)


## -1 holds left, 1 holds right, 0 lets go of both.
func _set_move(dir: int) -> void:
	if dir == _move_dir:
		return
	if _move_dir != 0:
		send(&"move_right" if _move_dir > 0 else &"move_left", false)
	if dir != 0:
		send(&"move_right" if dir > 0 else &"move_left", true)
	_move_dir = dir


func _tap(action: StringName) -> void:
	send(action, true)
	_releases[action] = TAP_FRAMES


func _tick_releases() -> void:
	for action: StringName in _releases.keys():
		_releases[action] -= 1
		if _releases[action] <= 0:
			_releases.erase(action)
			send(action, false)


static func send(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
