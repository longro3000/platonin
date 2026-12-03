# ABOUTME: Shared e2e driver that plays the main level with real input events: runs right, jumps gaps and obstacles,
# ABOUTME: rides the moving ledge and the lift, smashes crates in its way, hits the dummies, and fights visible enemies.
extends RefCounted

## X positions where the bot jumps, in order: first pit, low ledge, step block. The moving high ledge is
## boarded by timing instead (see _drive_moving_ledge), and crates or barrels are hopped when bumped into.
const JUMP_AT_X := [640.0, 1260.0, 1900.0]
## On the low ledge, wait here for the moving ledge.
const WAIT_FOR_LEDGE_AT_X := 1430.0
## Jump once the moving ledge's left edge is this close to the low ledge's right edge.
const BOARD_GAP := 70.0
## Step off the moving ledge once it is this close to its far end.
const ALIGHT_MARGIN := 6.0
## Look this far ahead of the player's center for an obstacle to hop.
const OBSTACLE_PROBE := 24.0
## Wait this far (player's right edge to lift's left edge) beside the lift for it to come down. Running in, the
## player slides ~15px after letting go, and must stay clear of the lift's underside or a jump bonks his head.
const LIFT_WAIT_GAP := 40.0
## Slash a breakable crate whose center is this close ahead.
const SMASH_REACH := 50.0
const JUMP_HOLD_FRAMES := 20
## Dummy attacks in route order; the bot keeps running while it swings or throws.
const DUMMY_ATTACKS := [
	{"x": 200.0, "action": &"throw"},  # shuriken at DummyThrowTarget
	{"x": 520.0, "action": &"slash"},  # katana at DummySlashTarget
]
## Throw at archers this close; the shuriken flies 256px.
const THROW_REACH := 220.0
## Start closing in on a samurai this close.
const MELEE_ENGAGE := 110.0
## Slash once the samurai is within the katana's reach (its hitbox spans 10..58px in front).
const SLASH_REACH := 50.0
## Closer than this, the katana would swing past the samurai, so back off first.
const TOO_CLOSE := 16.0
## Enemies further above or below than this are on another platform and ignored.
const SAME_LEVEL := 40.0
## Frames between attacks; longer than the katana and shuriken cooldowns.
const ATTACK_GAP_FRAMES := 24
const TAP_FRAMES := 2

var level: Level
## When false, the bot ignores enemies and just runs the route.
var fights := true

var _next_jump := 0
var _jump_hold_left := 0
var _next_dummy := 0
var _attack_wait := 0
var _move_dir := 0
var _boarding_lift := false
## Consecutive frames the lift has sat at its bottom stop (so the bot boards during the pause, not as it leaves).
var _lift_quiet_frames := 0
## Action name -> frames until the bot lets go of it.
var _releases := {}


func _init(start_level: Level) -> void:
	level = start_level


## Points the bot at a fresh level after a reset, starting the route over.
func restart_on(fresh: Level) -> void:
	level = fresh
	_next_jump = 0
	_next_dummy = 0
	_jump_hold_left = 0
	_attack_wait = 0


## Call once per physics frame.
func step() -> void:
	_tick_releases()
	_tick_jump_hold()
	_attack_wait = maxi(_attack_wait - 1, 0)
	var enemy := _nearest_enemy_in_reach() if fights else null
	if enemy:
		_fight(enemy)
		return
	if _drive_moving_ledge() or _drive_lift():
		return
	if _smash_breakable_ahead():
		return
	_set_move(1)
	_drive_jump()
	_hop_obstacle()
	_drive_dummies()


## Handles GroundC -> lift -> GoalPerch. Returns true while it is in charge of movement.
func _drive_lift() -> bool:
	var player := level.player
	var lift: Platform = level.get_node("Lift")
	var floor := player.standing_on()
	var lift_left := lift.global_position.x - lift.size.x / 2.0
	var at_bottom := lift.global_position.y >= lift.route_start().y - 1.0
	var at_top := lift.global_position.y <= lift.route_start().y + lift.travel.y + 1.0
	if _boarding_lift and not (floor == lift and player.is_on_floor()):
		# Jumping up: steer until over the lift's middle, then let air drag stop us.
		_set_move(1 if player.global_position.x < lift.global_position.x - 8.0 else 0)
		return true
	if floor == level.get_node("GroundC") and player.is_on_floor() and player.global_position.x + 16.0 >= lift_left - LIFT_WAIT_GAP:
		if at_bottom and _lift_quiet_frames >= 2:
			_boarding_lift = true
			_set_move(1)
			_start_jump()
		else:
			_set_move(0)
		_lift_quiet_frames = _lift_quiet_frames + 1 if at_bottom else 0
		return true
	if floor == lift and player.is_on_floor():
		_boarding_lift = false
		_set_move(1 if at_top else 0)
		return true
	return false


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
			_set_move(0)
			if _attack_wait == 0:
				_tap(&"slash")
				_attack_wait = ATTACK_GAP_FRAMES
			return true
	return false


## Handles the low ledge -> moving ledge -> GroundC crossing. Returns true while it is in charge of movement.
func _drive_moving_ledge() -> bool:
	var player := level.player
	var low: Platform = level.get_node("LedgeLow")
	var moving: Platform = level.get_node("LedgeHigh")
	var floor := player.standing_on()
	if _jump_hold_left > 0:
		return false  # mid-jump: keep running right; _drive_jump lets go of the button
	if floor == low and player.is_on_floor() and player.global_position.x >= WAIT_FOR_LEDGE_AT_X:
		var gap := (moving.global_position.x - moving.size.x / 2.0) - (low.global_position.x + low.size.x / 2.0)
		if gap <= BOARD_GAP:
			_set_move(1)
			_start_jump()
		else:
			_set_move(0)
		return true
	if floor == moving and player.is_on_floor():
		var at_far_end := moving.position.x >= _moving_far_x(moving) - ALIGHT_MARGIN
		_set_move(1 if at_far_end else 0)
		return true
	return false


func _moving_far_x(moving: Platform) -> float:
	return moving.route_start().x + moving.travel.x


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
		if absf(offset.y) > SAME_LEVEL or absf(offset.x) > reach:
			continue
		if _world_hit(player.global_position, enemy.global_position):
			continue  # behind cover: no clear shot
		if absf(offset.x) < best_dist:
			best = enemy
			best_dist = absf(offset.x)
	return best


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
	if _jump_hold_left > 0 or _next_jump >= JUMP_AT_X.size():
		return
	var player := level.player
	if player.global_position.x >= JUMP_AT_X[_next_jump] and player.is_on_floor():
		_start_jump()
		_next_jump += 1


func _start_jump() -> void:
	send(&"jump", true)
	_jump_hold_left = JUMP_HOLD_FRAMES


func _drive_dummies() -> void:
	if _next_dummy >= DUMMY_ATTACKS.size():
		return
	var attack: Dictionary = DUMMY_ATTACKS[_next_dummy]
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
