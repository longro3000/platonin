# ABOUTME: Shared e2e driver that plays a level with real input events, following its route in tests/e2e/routes.gd.
# ABOUTME: It runs, jumps, dashes, climbs, rides, swings and drops with the Hook, fights foes, and hands a boss fight over.
# Along the route it runs its heading (right, or left where the route says), drops down shafts, jumps, dashes and
# wall-jump climbs where told, rides platforms and bamboo springs, swings and drops with the Hook, smashes crates and
# breakable walls, pulls levers and waits for their gates (and out a gate's camera pan), hops obstacles, fights foes
# (waiting out rope ninjas' swings, breaking monks' guards), and hands a boss fight over.
extends RefCounted

const Routes := preload("res://tests/e2e/routes.gd")
const WardenBot := preload("res://tests/e2e/warden_bot.gd")
const StalkerBot := preload("res://tests/e2e/stalker_bot.gd")
const KagariBot := preload("res://tests/e2e/kagari_bot.gd")
const SuperGuardBot := preload("res://tests/e2e/super_guard_bot.gd")
## The pad button that drives each action the bot sends (dash is the left trigger, handled apart).
const PAD_BUTTONS := {
	&"jump": JOY_BUTTON_A,
	&"slash": JOY_BUTTON_X,
	&"throw": JOY_BUTTON_Y,
	&"hook": JOY_BUTTON_B,
	&"reset": JOY_BUTTON_BACK,
	&"map": JOY_BUTTON_START,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"move_up": JOY_BUTTON_DPAD_UP,
	&"move_down": JOY_BUTTON_DPAD_DOWN,
}
## When true, send() plays with pad events instead of action events.
static var use_pad := false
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
## Slash a breakable wall whose near face is this close ahead of the player's center (the katana reaches 58px).
const WALL_SMASH_REACH := 40.0
## Slash an unpulled lever whose center is ahead within SMASH_REACH and this close to the player's height (a lever sits
## 16px above a standing player's center).
const LEVER_HEIGHT := 24.0
## Wait while a closed iron gate's near face is this close ahead of the player's center (touching it is 16px).
const GATE_WAIT_REACH := 40.0
const JUMP_HOLD_FRAMES := 20
## Throw at archers this close; the shuriken flies 256px.
const THROW_REACH := 220.0
## Start closing in on a samurai this close.
const MELEE_ENGAGE := 110.0
## Slash once the samurai is within the katana's reach (its hitbox spans 10..58px in front).
const SLASH_REACH := 50.0
## Closer than this, the katana would swing past the samurai, so back off first.
const TOO_CLOSE := 16.0
## While a samurai winds up or strikes, stay this far beyond his attack reach so the blow misses; step back in to
## slash once he is recovering.
const DODGE_MARGIN := 24.0
## Frames between attacks; longer than the katana and shuriken cooldowns.
const ATTACK_GAP_FRAMES := 24
const TAP_FRAMES := 2
## How close (as a fraction of its swing) a log must be to the route's "when" before the bot dashes past it.
const LOG_TIMING_SLACK := 0.008
## A rope ninja is dealt with once his anchor is this far ahead (or this far behind, still in reach).
const NINJA_AHEAD := 420.0
const NINJA_BEHIND := 40.0
## Where the bot waits out a rope ninja's swing: this far short of his anchor, inside his trigger range but beyond
## the reach of his blade at a standing ninja's height.
const NINJA_WAIT := 180.0
## A rope ninja met from behind his perch notices Hopmaru only ahead of it, so there the bot waits this far short of
## the perch, under it: his swing sets off away from the bot, and his blade dips to a standing player's height only
## within about 90px of the anchor.
const NINJA_PERCH_WAIT := 30.0
const NINJA_WAIT_SLACK := 6.0
## While jumping onto a bamboo spring, how close to its stalk counts as over it.
const SPRING_BOARD_REACH := 110.0
## Frames between I presses while a hook has not caught anything yet; a little longer than the Hook's catch window.
const HOOK_RETRY_FRAMES := 24
## Degrees past straight down at which a swing lets go when the route's hook gives no "release".
const DEFAULT_RELEASE_DEGREES := 35.0
## While steering for a landing floor after a swing, stop pressing once this far inside the floor's edge.
const LAND_MARGIN := 24.0

## Against a whole prison guard pack (three guards, whose spears out-reach the katana), leap once the front guard is
## this close, and Dive Strike once over the middle guard, this close to him (horizontally).
const PACK_LEAP_GAP := 80.0
const PACK_DIVE_GAP := 12.0

## A route hook runs from casting (holding the aim and pressing I until the ring is caught), through swinging (pumping until
## the release angle) to landing (steering for the "land" floor).
enum HookStage { CASTING, SWINGING, LANDING }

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
## Plays the boss fight on a boss level (a WardenBot, StalkerBot, KagariBot or SuperGuardBot), picked on the first step,
## once the level is ready.
var _boss_bot: RefCounted
## Action name -> frames until the bot lets go of it.
var _releases := {}
## Index of the route's next dash, and of the climb in progress (or next up).
var _next_dash := 0
var _climb := 0
## True from the first jump of a wall-jump climb until it lands somewhere; and the wall it is heading for.
var _climbing := false
var _climb_dir := 1
## Index of the route's bamboo spring in progress (or next up), and whether the bot has been flung by it.
var _spring := 0
var _flung := false
## Index of the route's hook in progress (or next up), where it has got to, and frames until I may be pressed again.
var _hook := 0
var _hook_stage := HookStage.CASTING
var _hook_wait := 0
## Index of the route's tree drop in progress (or next up).
var _drop := 0
## The aim key (move_up or move_down) the bot is holding for the Hook, or &"" for none.
var _aim_held := &""
## Which way the bot walks when nothing else steers it (1 right, -1 left), and the next route turn to make.
var _heading := 1
var _next_turn := 0
## The middle guard of the pack the bot is leaping over to Dive Strike (null when not leaping), and the packs it has
## already dived into, by pack name.
var _leap_target: PrisonGuard
var _dived_packs: Array[StringName] = []
## The level's levers and iron gates.
var _levers: Array[Lever] = []
var _gates: Array[IronGate] = []


func _init(start_level: Level) -> void:
	restart_on(start_level)


## Points the bot at a fresh level (after a reset, or the chapter's next level) and starts its route over.
func restart_on(fresh: Level) -> void:
	if _jump_hold_left > 0:
		send(&"jump", false)  # let go, or the fresh level's first jump would not count as a new press
	level = fresh
	_route = Routes.for_level(fresh.scene_file_path)
	_boss_bot = null
	_next_jump = 0
	_dash_jump_pending = false
	_next_dummy = 0
	_jump_hold_left = 0
	_attack_wait = 0
	_ride = 0
	_boarding = false
	_quiet_frames = 0
	_last_platform_pos = Vector2.INF
	_next_dash = 0
	_climb = 0
	_climbing = false
	_spring = 0
	_flung = false
	_hook = 0
	_hook_stage = HookStage.CASTING
	_hook_wait = 0
	_drop = 0
	_hold_aim(&"")
	_heading = _route.get("heading", 1)
	_next_turn = 0
	_leap_target = null
	_dived_packs.clear()
	_levers.assign(fresh.find_children("*", "Lever", true, false))
	_gates.assign(fresh.find_children("*", "IronGate", true, false))


## Call once per physics frame. While the level holds still for a gate's camera pan the bot does nothing at all: keys
## stay as they are and its timers wait, so play resumes as it stopped.
func step() -> void:
	if level.is_holding():
		return
	_tick_releases()
	_tick_jump_hold()
	_attack_wait = maxi(_attack_wait - 1, 0)
	_hook_wait = maxi(_hook_wait - 1, 0)
	if _boss_bot == null:
		_boss_bot = _boss_bot_for(level)
	if _boss_bot.fighting():
		_fight_boss()
		return
	if _drive_pack_leap():
		return
	var under := level.player.standing_on()
	if fights and under and under.get_parent() is Enemy:
		_set_move(-_heading)  # landed on a foe's head: step back off it to fight it from its floor
		return
	var enemy := _nearest_enemy_in_reach() if fights else null
	if enemy:
		_fight(enemy)
		return
	if fights and _drive_rope_ninjas():
		return
	if _drive_springs():
		return
	if _drive_hooks():
		return
	if _drive_hook_drops():
		return
	if _drive_rides():
		return
	if _drive_climbs():
		return
	if _smash_breakable_ahead():
		return
	if _pull_lever_ahead():
		return
	if _wait_at_closed_gate():
		return
	if _drive_dashes():
		return
	_drive_turns()
	_set_move(_heading)
	_drive_jump()
	_hop_obstacle()
	_drive_dummies()


## Stops and slashes a breakable crate, or an unbroken breakable wall, right in front of the player the way he is
## heading, until it breaks. Returns true while doing so.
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
		if dx * _heading > 0.0 and absf(dx) <= SMASH_REACH and absf(dy) < 24.0:
			_slash_toward_heading()
			return true
	for node in level.get_tree().get_nodes_in_group("breakable_walls"):
		var wall := node as BreakableWall
		if wall == null or wall.is_broken():
			continue
		var near_face := wall.global_position.x - _heading * wall.size.x / 2.0
		var ahead := (near_face - player.global_position.x) * _heading
		var top := wall.global_position.y - wall.size.y / 2.0
		var bottom := wall.global_position.y + wall.size.y / 2.0
		if ahead > 0.0 and ahead <= WALL_SMASH_REACH and player.global_position.y > top and player.global_position.y < bottom:
			_slash_toward_heading()
			return true
	return false


## Stops and slashes an unpulled lever right in front of the player the way he is heading. Returns true while doing so.
func _pull_lever_ahead() -> bool:
	var player := level.player
	if not player.is_on_floor():
		return false
	for lever in _levers:
		if lever.is_pulled():
			continue
		var offset := lever.global_position - player.global_position
		if offset.x * _heading > 0.0 and absf(offset.x) <= SMASH_REACH and absf(offset.y) < LEVER_HEIGHT:
			_slash_toward_heading()
			return true
	return false


## Stands still while a closed iron gate is right ahead the way he is heading and its lever is pulled (it is rising).
## A gate whose lever is not pulled is never waited at: the bot walks on into it, so a route that misses a lever fails
## where it stalls. Returns true while waiting.
func _wait_at_closed_gate() -> bool:
	var player := level.player
	for gate in _gates:
		if gate.is_open() or not _lever_of(gate).is_pulled():
			continue
		var rect := gate.world_rect()
		var near_face := rect.get_center().x - _heading * rect.size.x / 2.0
		var ahead := (near_face - player.global_position.x) * _heading
		if ahead > 0.0 and ahead <= GATE_WAIT_REACH and player.global_position.y > rect.position.y \
				and player.global_position.y < rect.end.y:
			_set_move(0)
			return true
	return false


## The lever that opens gate (every gate in a level has one).
func _lever_of(gate: IronGate) -> Lever:
	for lever in _levers:
		if lever.get_node_or_null(lever.gate) == gate:
			return lever
	assert(false, "%s has no lever" % gate.name)
	return null


## Turns to face the heading first (steering onto a lift can leave him facing the other way), then stands and slashes.
func _slash_toward_heading() -> void:
	if level.player.facing() != float(_heading):
		_set_move(_heading)
		return
	_set_move(0)
	if _attack_wait == 0:
		_tap(&"slash")
		_attack_wait = ATTACK_GAP_FRAMES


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
	if on_floor and floor == level.get_node(ride.from) and _past(ride.wait_x):
		if _jump_hold_left == 0 and _resting_at(platform, platform.route_start()):
			_boarding = true
			_start_jump()
			_steer_over(platform)
		else:
			_set_move(0)
		return true
	return false


## Wall-jump climbs up a shaft, in route order: once on the "on" floor past x, jump toward the "first" wall (1 right,
## -1 left), and each time a wall is touched kick off it with a fresh jump press toward the other wall. The climb is
## over when the player lands on another floor; landing back on the shaft floor starts it over.
## Returns true while it is in charge of movement.
func _drive_climbs() -> bool:
	var climbs: Array = _route.get("climbs", [])
	if _climb >= climbs.size():
		return false
	var climb: Dictionary = climbs[_climb]
	var player := level.player
	var shaft_floor := level.get_node(climb.on)
	if player.is_on_floor():
		if _climbing and player.standing_on() != shaft_floor:
			_climbing = false
			_climb += 1
			return false
		_climbing = false
		if player.standing_on() != shaft_floor or not _reached(climb):
			return false
		_climbing = true
		_climb_dir = climb.get("first", 1)
		_set_move(_climb_dir)
		_press_jump_again()
		return true
	if not _climbing:
		return false
	if player.wall_side() == float(_climb_dir):
		_climb_dir = -_climb_dir
		_set_move(_climb_dir)
		_press_jump_again()
	return true


## Deals with the nearest living rope ninja ahead (the way the bot is heading) whose swing bottoms out at Hopmaru's
## height: waits NINJA_WAIT short of his anchor (which sets off his swing but stays clear of it) until he hangs dazed at
## the bottom, then runs in and slashes him. Returns true while in charge of movement.
func _drive_rope_ninjas() -> bool:
	var player := level.player
	if not player.is_on_floor():
		return false
	var ninja := _nearest_rope_ninja()
	if ninja == null:
		return false
	var wait_x := _ninja_wait_x(ninja)
	if ninja.brain_state() == RopeNinjaBrain.State.HANG:
		var ahead := (ninja.global_position.x - player.global_position.x) * _heading
		if ahead > SLASH_REACH:
			_set_move(_heading)
		elif ahead < TOO_CLOSE:
			_set_move(-_heading)
		elif player.facing() != float(_heading):
			_set_move(_heading)
		else:
			_set_move(0)
			if _attack_wait == 0:
				_tap(&"slash")
				_attack_wait = ATTACK_GAP_FRAMES
		return true
	var off := player.global_position.x - wait_x
	if absf(off) <= NINJA_WAIT_SLACK:
		_set_move(0)
	else:
		_set_move(-1 if off > 0.0 else 1)
	return true


## Where to wait out a rope ninja's swing, short of his anchor the way the bot is heading: NINJA_WAIT short when he
## faces the bot, or just inside his perch when the bot comes from behind it.
func _ninja_wait_x(ninja: RopeNinja) -> float:
	if ninja.ninja.facing() == -float(_heading):
		return ninja.anchor().x - NINJA_WAIT * _heading
	var tuning := ninja.tuning as RopeNinjaTuning
	var perch := sin(deg_to_rad(tuning.swing_degrees)) * tuning.rope_length
	return ninja.anchor().x - (perch - NINJA_PERCH_WAIT) * _heading


func _nearest_rope_ninja() -> RopeNinja:
	var player := level.player
	var best: RopeNinja = null
	for node in level.get_tree().get_nodes_in_group("enemies"):
		var ninja := node as RopeNinja
		if ninja == null or ninja.health.is_dead():
			continue
		var ahead := (ninja.anchor().x - player.global_position.x) * _heading
		var bottom := ninja.anchor().y + (ninja.tuning as RopeNinjaTuning).rope_length
		if ahead > NINJA_AHEAD or ahead < -NINJA_BEHIND or absf(bottom - player.global_position.y) > 24.0:
			continue
		if best == null or ahead < (best.anchor().x - player.global_position.x) * _heading:
			best = ninja
	return best


## Rides the route's bamboo springs in order: from the floor the bamboo stands on, jumps up onto its top (steering for
## the stalk), stands still until it flings, then once his feet are above the "land" floor steers onto it the way the
## bot is heading.
## Returns true while in charge of movement.
func _drive_springs() -> bool:
	var springs: Array = _route.get("springs", [])
	if _spring >= springs.size():
		return false
	var spring: Dictionary = springs[_spring]
	var bamboo: BendingBamboo = level.get_node(spring.bamboo)
	var land: Platform = level.get_node(spring.land)
	var player := level.player
	if _flung:
		if player.is_on_floor() and player.standing_on() == land:
			_flung = false
			_spring += 1
			return false
		if player.is_on_floor() and player.standing_on() != bamboo.top():
			_flung = false  # fell short: start over from wherever he landed
			return false
		var feet := player.global_position.y + 16.0
		_set_move(_heading if feet < land.world_rect().position.y - 4.0 else 0)
		return true
	if player.is_on_floor() and player.standing_on() == bamboo.top():
		_set_move(0)
		return true
	if not player.is_on_floor() and player.velocity.y < -400.0 and player.standing_on() == bamboo.top():
		_flung = true
		return true
	var dx := bamboo.global_position.x - player.global_position.x
	if absf(dx) > SPRING_BOARD_REACH:
		return false
	if player.is_on_floor() and _jump_hold_left == 0:
		_start_jump()
	_set_move(0 if absf(dx) < STEER_DEADZONE else int(signf(dx)))
	return true


## Hooks in route order. Casting: once past x (and on the "on" floor, when given), holds the aim and presses I until the
## Hook catches the ring. Swinging: holds the heading to pump, and jumps off once past the release angle moving the heading
## way. Landing (when the hook has a "land" floor): steers until over it, then stands. Returns true while in charge of movement.
func _drive_hooks() -> bool:
	var hooks: Array = _route.get("hooks", [])
	if _hook >= hooks.size():
		return false
	var hook: Dictionary = hooks[_hook]
	match _hook_stage:
		HookStage.CASTING:
			return _cast_hook(hook)
		HookStage.SWINGING:
			return _swing_on_hook(hook)
	return _land_after_hook(hook)


func _cast_hook(hook: Dictionary) -> bool:
	var player := level.player
	if player.is_swinging() and player.hooked_ring() == level.get_node(hook.ring):
		_hold_aim(&"")
		_hook_stage = HookStage.SWINGING
		return _swing_on_hook(hook)
	if not _reached(hook) or (hook.has("on") and not _stands_on(hook.on)):
		return false
	_hold_aim(&"move_up" if hook.aim == &"up" else &"move_down" if hook.aim == &"down" else &"")
	_set_move(_heading)
	if _hook_wait == 0:
		_tap(&"hook")
		_hook_wait = HOOK_RETRY_FRAMES
	return true


func _swing_on_hook(hook: Dictionary) -> bool:
	var player := level.player
	var ring: HookRing = level.get_node(hook.ring)
	if not player.is_swinging():
		_finish_swing(hook)  # let go (by a hit or the ground) before the release angle
		return _hook_stage == HookStage.LANDING and _land_after_hook(hook)
	_set_move(_heading)
	var offset := player.global_position - ring.anchor()
	var degrees := rad_to_deg(atan2(offset.x * _heading, offset.y))
	if degrees >= hook.get("release", DEFAULT_RELEASE_DEGREES) and player.velocity.x * _heading > 0.0:
		_press_jump_again()
		_finish_swing(hook)
	return true


## The swing is over: on to landing when the hook names a floor, else on to the next hook.
func _finish_swing(hook: Dictionary) -> void:
	if hook.has("land"):
		_hook_stage = HookStage.LANDING
	else:
		_next_hook()


func _land_after_hook(hook: Dictionary) -> bool:
	var player := level.player
	var land: Platform = level.get_node(hook.land)
	if player.is_on_floor():
		var landed := player.standing_on() == land
		_next_hook() if landed else _restart_hook()
		return false
	var rect := land.world_rect()
	var inside := player.global_position.x > rect.position.x + LAND_MARGIN and player.global_position.x < rect.end.x - LAND_MARGIN
	_set_move(0 if inside else _heading)
	return true


func _next_hook() -> void:
	_hook += 1
	_restart_hook()


func _restart_hook() -> void:
	_hook_stage = HookStage.CASTING
	_hook_wait = 0


## Drops on foes in route order, from a tree or a see-through ledge: once standing on the tree's canopy (or the ledge),
## steers over the foe, and when it is in the Hook's reach straight below, holds S and presses I until the Hook pulls him
## down onto it (through the ledge). Returns true while it acts.
func _drive_hook_drops() -> bool:
	var drops: Array = _route.get("hook_drops", [])
	if _drop >= drops.size():
		return false
	var drop: Dictionary = drops[_drop]
	var foe := level.get_node_or_null(drop.foe) as Enemy  # gone once felled, maybe before its drop came up
	if not is_instance_valid(foe) or foe.health.is_dead():
		_hold_aim(&"")
		_drop += 1
		return false
	var player := level.player
	var perch: Node = level.get_node(drop.ledge) if drop.has("ledge") \
			else (level.get_node(drop.tree) as HookTree).get_node("Canopy")
	if not player.is_on_floor() or player.standing_on() != perch:
		_hold_aim(&"")
		return false
	var offset := foe.global_position - player.global_position
	var tuning := player.tuning
	var below := offset.length() <= tuning.hook_reach and offset.normalized().dot(Vector2.DOWN) >= cos(deg_to_rad(tuning.hook_cone_degrees))
	if not below:
		_hold_aim(&"")
		_set_move(int(signf(offset.x)))
		return true
	_set_move(0)
	_hold_aim(&"move_down")
	if _hook_wait == 0:
		_tap(&"hook")
		_hook_wait = HOOK_RETRY_FRAMES
	return true


func _stands_on(floor_name: String) -> bool:
	var player := level.player
	return player.is_on_floor() and player.standing_on() == level.get_node(floor_name)


## Holds the given aim key for the Hook (move_up or move_down), letting go of the one held before; &"" holds none.
func _hold_aim(aim: StringName) -> void:
	if aim == _aim_held:
		return
	if _aim_held != &"":
		send(_aim_held, false)
	if aim != &"":
		send(aim, true)
	_aim_held = aim


## Lets go of jump (if held) and presses it again, so the press counts as new.
func _press_jump_again() -> void:
	send(&"jump", false)
	_start_jump()


## Dashes in route order: once on the "on" floor (when given) past x, dash right. With "log", first stand still
## until that swinging log is at the "when" point of its swing (a fraction 0..1 of its period, counted from its
## phase), the moment that dashing past it is safe. Returns true while waiting.
func _drive_dashes() -> bool:
	var dashes: Array = _route.get("dashes", [])
	if _next_dash >= dashes.size():
		return false
	var dash: Dictionary = dashes[_next_dash]
	var player := level.player
	if not player.is_on_floor() or not _reached(dash):
		return false
	if dash.has("on") and player.standing_on() != level.get_node(dash.on):
		return false
	if dash.has("log") and not _log_at(level.get_node(dash.log), dash.when):
		_set_move(0)
		return true
	_set_move(_heading)
	_tap(&"dash")
	_next_dash += 1
	return true


func _log_at(swing: SwingingLog, when: float) -> bool:
	var along := fposmod(swing.swing_time() / swing.period + swing.phase, 1.0)
	var off := absf(along - when)
	return minf(off, 1.0 - off) <= LOG_TIMING_SLACK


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


## Jumps over a crate, barrel or other low obstacle right in front of the player. Never mid-dash: a dash is aimed
## at something (a shoji screen to tear), and jumping would turn it into a dash jump.
func _hop_obstacle() -> void:
	var player := level.player
	if _jump_hold_left > 0 or not player.is_on_floor() or _move_dir == 0 or player.is_dashing():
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
	for enemy in LevelFoes.enemies(level.get_tree()):
		if enemy.health.is_dead() or enemy is RopeNinja:
			continue  # rope ninjas are met in _drive_rope_ninjas
		var offset := enemy.global_position - player.global_position
		var reach := _engage_reach(enemy)
		if absf(offset.x) > reach or _floor_under(enemy) != player.standing_on():
			continue  # too far, or on another platform (where it can't see the player either)
		if _world_hit(player.global_position, enemy.global_position):
			continue  # behind cover: no clear shot
		if absf(offset.x) < best_dist:
			best = enemy
			best_dist = absf(offset.x)
	return best


## How far off the bot starts dealing with a foe: archers are shot, monks are hooked, the rest are walked up to. A foe
## whose reach is long (a guard's spear) is dealt with out to where the bot dodges his blows, or it would walk back in.
func _engage_reach(enemy: Enemy) -> float:
	if enemy is TempleMonk:
		return level.player.tuning.hook_reach
	if enemy.tuning.attack_kind == EnemyTuning.AttackKind.RANGED:
		return THROW_REACH
	return maxf(MELEE_ENGAGE, enemy.tuning.attack_range + DODGE_MARGIN)


## The world-layer body right under a node's feet (or null).
func _floor_under(node: Node2D) -> Object:
	var from := node.global_position
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, FLOOR_PROBE), Combat.WORLD_LAYER,
		[level.player.get_rid()])
	var hit := level.get_world_2d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() else hit.collider


func _fight(enemy: Enemy) -> void:
	if enemy is PrisonGuard and _leap_over_pack(enemy as PrisonGuard):
		return
	var player := level.player
	var dx := enemy.global_position.x - player.global_position.x
	var toward := 1 if dx >= 0.0 else -1
	var melee := enemy.tuning.attack_kind == EnemyTuning.AttackKind.MELEE
	if melee and enemy.brain.state in [EnemyBrain.State.WINDUP, EnemyBrain.State.ATTACK]:
		# Bait and punish: back out of his reach until the blow has passed.
		_set_move(-toward if absf(dx) < enemy.tuning.attack_range + DODGE_MARGIN else 0)
		return
	if enemy is TempleMonk and (enemy as TempleMonk).is_guarded():
		_hook_guarded_monk(enemy as TempleMonk, toward)
		return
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


## Against a whole pack the generic bait and punish trades hits: while the bot watches the front guard, the one whose
## turn it is strikes past him. So it runs at the front guard and, once he is PACK_LEAP_GAP away, jumps over him (and
## _drive_pack_leap Dive Strikes the middle guard). The Dive Strike wounds the whole pack, after which each guard falls
## to one slash and the usual fighting finishes them. Returns true while it is the bot's answer.
func _leap_over_pack(front: PrisonGuard) -> bool:
	var player := level.player
	var mates := front.packmates()
	if not player.knows_skill(&"dive_strike") or mates.size() < 2 or _dived_packs.has(front.pack):
		return false
	var toward := 1 if front.global_position.x >= player.global_position.x else -1
	var gap := absf(front.global_position.x - player.global_position.x)
	_set_move(toward)
	if gap <= PACK_LEAP_GAP and player.facing() == float(toward) and _jump_hold_left == 0:
		mates.sort_custom(func(a: PrisonGuard, b: PrisonGuard) -> bool:
			return absf(a.global_position.x - player.global_position.x) < absf(b.global_position.x - player.global_position.x))
		_leap_target = mates[0]
		_dived_packs.append(front.pack)
		_start_jump()
	return true


## In the air over a pack: steers on, and once over the middle guard lets go of jump, holds S and taps J for a Dive
## Strike; on landing it hands back to the rest of the bot. Returns true while leaping or diving.
func _drive_pack_leap() -> bool:
	if _leap_target == null:
		return false
	var player := level.player
	if player.is_on_floor() and _jump_hold_left < JUMP_HOLD_FRAMES - 2:
		_leap_target = null
		_hold_aim(&"")
		return false
	if _aim_held == &"move_down" or not is_instance_valid(_leap_target):
		return true  # diving: S stays held until he lands
	var dx := _leap_target.global_position.x - player.global_position.x
	if absf(dx) <= PACK_DIVE_GAP:
		send(&"jump", false)
		_jump_hold_left = 0
		_set_move(0)
		_hold_aim(&"move_down")
		_tap(&"slash")
	else:
		_set_move(int(signf(dx)))
	return true


## The bot that fights this level's boss (Tsukikage's, Kagari's or the Super Guard's own, or the Warden's for chapter 1
## and levels without a boss).
static func _boss_bot_for(fresh: Level) -> RefCounted:
	if fresh.boss_arena and fresh.boss_arena.boss() is RoofStalker:
		return StalkerBot.new(fresh)
	if fresh.boss_arena and fresh.boss_arena.boss() is CanopyHook:
		return KagariBot.new(fresh)
	if fresh.boss_arena and fresh.boss_arena.boss() is SuperGuard:
		return SuperGuardBot.new(fresh)
	return WardenBot.new(fresh)


## The bot playing this level's boss fight (null until the first step), so an e2e can read what it saw.
func boss_bot() -> RefCounted:
	return _boss_bot


## A monk with his guard up blocks the katana from his front, so the Hook goes first: its strike breaks his guard, and the
## usual slashing follows while it is down. The Hook is tapped only with him in reach, inside the cone along the way Hopmaru
## faces and in plain sight; otherwise the bot closes in.
func _hook_guarded_monk(monk: TempleMonk, toward: int) -> void:
	var player := level.player
	if player.facing() != float(toward):
		_set_move(toward)
		return
	var offset := monk.global_position - player.global_position
	var tuning := player.tuning
	var ahead := offset.normalized().dot(Vector2(toward, 0.0)) >= cos(deg_to_rad(tuning.hook_cone_degrees))
	if offset.length() > tuning.hook_reach or not ahead or _world_hit(player.global_position, monk.global_position):
		_set_move(toward)
		return
	_set_move(0)
	if _attack_wait == 0:
		_tap(&"hook")
		_attack_wait = ATTACK_GAP_FRAMES


## Presses what the boss bot decided. Beyond moving, jumping, dashing, slashing and throwing, a boss bot may hold an aim
## key ("aim": &"up" or &"down") and tap the Hook, and ask for a fresh jump press ("jump_again", held "jump_frames").
func _fight_boss() -> void:
	var press: Dictionary = _boss_bot.decide()
	_set_move(press.move)
	var aim: StringName = press.get("aim", &"")
	_hold_aim(&"move_up" if aim == &"up" else &"move_down" if aim == &"down" else &"")
	if press.get("dash", false):
		_tap(&"dash")
	if press.get("jump_again", false):
		send(&"jump", false)
		_start_jump(press.get("jump_frames", JUMP_HOLD_FRAMES))
	elif press.jump and _jump_hold_left == 0:
		_start_jump()
	if press.get("hook", false):
		_tap(&"hook")
	if press.slash and _attack_wait == 0:
		_tap(&"slash")
		_attack_wait = ATTACK_GAP_FRAMES
	if press.get("throw", false) and _attack_wait == 0:
		_tap(&"throw")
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
	if _past(at_x) and player.is_on_floor() and (not jump is Dictionary or _heads_for(jump)):
		if jump is Dictionary and jump.get("dash", false):
			_tap(&"dash")
			_dash_jump_pending = true
			return
		_start_jump()
		_next_jump += 1


## Presses jump and holds it for frames (a full jump by default; fewer for a short hop).
func _start_jump(frames: int = JUMP_HOLD_FRAMES) -> void:
	send(&"jump", true)
	_jump_hold_left = frames


## Training dummy attacks from the route; the bot keeps running while it swings or throws.
func _drive_dummies() -> void:
	var dummies: Array = _route.get("dummies", [])
	if _next_dummy >= dummies.size():
		return
	var attack: Dictionary = dummies[_next_dummy]
	if _past(attack.x):
		_next_dummy += 1
		_tap(attack.action)


## Turns the bot's heading around where the route says: once standing on the turn's floor past its x (the way the bot
## is heading), it heads the turn's "dir" from then on.
func _drive_turns() -> void:
	var turns: Array = _route.get("turns", [])
	if _next_turn >= turns.size():
		return
	var turn: Dictionary = turns[_next_turn]
	var player := level.player
	if player.is_on_floor() and player.standing_on() == level.get_node(turn.on) and _past(turn.x):
		_heading = turn.dir
		_next_turn += 1


## True once the player is at or beyond x, the way the bot is heading.
func _past(x: float) -> bool:
	return (level.player.global_position.x - x) * _heading >= 0.0


## True once the player is past a route step's x heading the step's "heading" (when it gives one).
func _reached(route_step: Dictionary) -> bool:
	return _heads_for(route_step) and _past(route_step.x)


## A route step with a "heading" is only taken while the bot heads that way: a maze route crosses the same floor both
## ways, and a step meant for the way back must not fire on the way out.
func _heads_for(route_step: Dictionary) -> bool:
	return route_step.get("heading", _heading) == _heading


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


## Sends one input: a pad event when use_pad is set, else an action event. An action with no pad event fails the run.
static func send(action: StringName, pressed: bool) -> void:
	if use_pad:
		var pad_event := _pad_event(action, pressed)
		if pad_event == null:
			printerr("E2E FAIL: the route bot sent '%s', which has no pad mapping" % action)
			(Engine.get_main_loop() as SceneTree).quit(1)
			return
		Input.parse_input_event(pad_event)
		return
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


## The pad event for an action: a button, the D-pad for moves, the left trigger for dash; null when it has none.
static func _pad_event(action: StringName, pressed: bool) -> InputEvent:
	if action == &"dash":
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_LEFT
		trigger.axis_value = 1.0 if pressed else 0.0
		return trigger
	if not PAD_BUTTONS.has(action):
		return null
	var button := InputEventJoypadButton.new()
	button.button_index = PAD_BUTTONS[action]
	button.pressed = pressed
	return button
