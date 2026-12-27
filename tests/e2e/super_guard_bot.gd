# ABOUTME: Super Guard fight brain for the e2e RouteBot: from a ledge, Down + Hook strikes him between his charges, then
# ABOUTME: Up + Hook in the bounce (or jump then Up + Hook once landed) swings back to a ledge; phase 2 leaves cracked ledges.
# Every stagger wakes him into a charge at Hopmaru's wall, so the fight has a rhythm: strike, swing back up to a ledge,
# wait out his wake-up charge there (a ledge is above its reach), strike again while he is stunned at the wall. In
# phase 2 those charges crack the ledge Hopmaru stands on and crumble cracked ones; the bot moves off a cracked ledge
# and rides the ledges' fall. It also checks his armor with real presses from the floor beside him while a strike
# staggers him (phase 1): a katana slash and a side Hook are blocked, and one shuriken chips him for exactly 1.
# It never kick-chains up a wall and never pumps a swing: every way back up is one plain held swing from a ring.
extends RefCounted

## What the bot is doing: perched on a ledge, striking down at him, in a strike's bounce, waiting for the Hook to catch a
## ring, swinging, flying to a landing, taking off from the floor (jump, then Up + Hook), hopping up to the intact ledge
## above, walking off a cracked ledge, or testing his armor from the floor.
enum Step { PERCH, STRIKE, BOUNCE, CATCH, SWING, FLY, TAKEOFF, HOP, WALK_OFF, PROBE }
## The armor checks, made in this order from the floor while a strike has him staggered.
enum Probe { SLASH, SIDE_HOOK, SHURIKEN, DONE }

## Up + Hook is pressed this many frames into a strike's bounce (the 4-8 Hook loop e2e proves 1 to 12).
const BOUNCE_DELAY := 4
## Once landed: jump, then Up + Hook this many frames later, pad style (the Hook loop e2e proves frames 1 to 20).
const TAKEOFF_HOOK_FRAME := 8
## A plain held swing is let go this many degrees past straight down, toward its ring's wall (proven at 15 to 30).
const RELEASE_DEGREES := 25.0
## Frames a strike's pull, a ring's catch and a probe's answer may take before the bot moves on.
const STRIKE_FRAMES := 40
const CATCH_FRAMES := 20
const PROBE_FRAMES := 30
## Hopmaru's body reaches this far either side of his middle: the bot stands this far inside a ledge's pit-side end.
const HALF_WIDTH := 16.0
## Where on each wall's side of the floor a strike's bounce lands him (the Hook loop e2e's measured landing spots), and
## so where a jump then Up + Hook is proven to swing him to a ledge: left wall, right wall.
const TAKEOFF_LEFT := Vector2(724.0, 820.0)
const TAKEOFF_RIGHT := Vector2(1432.0, 1498.0)
## A short hop (jump held this many frames) rises about 55px: onto the next ledge of a stack (41px up) without
## reaching the one above it (82px). A full jump rises about 105px.
const SHORT_HOP_FRAMES := 2
const FULL_HOP_FRAMES := 20
## The armor checks stand this far from his middle: inside the katana's reach for the slash, out past the Hook's
## contact for the side Hook and the shuriken.
const SLASH_GAP := 44.0
const RANGED_GAP := 110.0
const SPOT_SLACK := 4.0
## A fresh block flash is at least this bright.
const BLOCK_FLASH := 0.5

var level: Level
## Strikes that hurt him, his charges, the ledges that crumbled, and frames the fight took. ledge_moves counts how many
## times, after a phase-2 charge struck the wall of the ledge Hopmaru stood on, he next landed on another intact ledge.
var strikes := 0
var charges := 0
var crumbles := 0
var ledge_moves := 0
var fight_frames := 0

var _step := Step.PERCH
var _step_frames := 0
## The guard's health when the current strike or probe began.
var _hp_before := 0
## The way to hold during a swing and the flight after it (-1 left, 1 right, 0 none).
var _toward := 0
## The wall the bot fights from (-1 left, 1 right): where Hopmaru comes in, until in phase 2 a charge cracks a ledge
## there with no intact ledge above it; then the other wall, whose highest ledge never breaks.
var _home := -1
## The ledge Hopmaru stood on when a phase-2 charge last struck its wall, until he lands on another intact ledge.
var _struck_under: CrackingLedge
## His state last frame, to count charges as they start.
var _last_state := -1
## The middle x of the ledge a hop is for.
var _hop_x := 0.0
## Set once an armor check has been made during the current stagger, so each stagger allows one.
var _probed_this_stagger := false
var _probe := Probe.SLASH
var _probe_pressed := false
var _saw_block := false
## What each armor check saw: blocked with no damage (slash, side Hook) and the shuriken's chip.
var _slash_blocked := false
var _side_hook_blocked := false
var _shuriken_chip := -1


func _init(on_level: Level) -> void:
	level = on_level
	_guard().health_changed.connect(_on_guard_hurt)
	_guard().wall_struck.connect(_on_wall_struck)
	for ledge in _ledges():
		ledge.crumbled.connect(func() -> void: crumbles += 1)


## True while the fight is on (the arena started, the guard not yet beaten), and after the win while Hopmaru still
## stands on a ledge: the bot walks him down off it to the floor the route runs on.
func fighting() -> bool:
	var arena := level.boss_arena
	if arena == null or not arena.has_started():
		return false
	if not arena.is_cleared() and is_instance_valid(arena.boss()):
		return true
	return _standing_ledge() != null


## What the bot saw, as {description: passed}, for the e2e to assert once the fight is over: the armor checks, and
## that phase 2's charges cracked a ledge under Hopmaru and the bot moved to another intact one.
func checks() -> Dictionary:
	return {
		"a katana slash from the floor beside him is blocked and does no damage": _slash_blocked,
		"a Hook from his side is blocked and does no damage": _side_hook_blocked,
		"one shuriken chips him for exactly 1": _shuriken_chip == 1,
		"after a phase-2 charge struck the ledge under Hopmaru, he reached another intact ledge": ledge_moves > 0,
		"phase 2's charges crumbled at least one ledge": crumbles > 0,
	}


## Each arena ledge and how it ended the fight, such as "LedgeLeftMid cracked".
func ledge_report() -> String:
	var parts: PackedStringArray = []
	for ledge in _ledges():
		parts.append("%s %s" % [ledge.name, String(CrackingLedge.State.keys()[ledge.state()]).to_lower()])
	return ", ".join(parts)


## What to press this frame: {"move", "jump", "jump_frames", "jump_again", "aim", "hook", "slash", "throw"}. Call once
## per physics frame.
func decide() -> Dictionary:
	var player := level.player
	if level.boss_arena.is_cleared():
		var ledge := _standing_ledge()
		return _press(-ledge.wall_side if ledge and player.controls_enabled else 0)
	fight_frames += 1
	_step_frames += 1
	_watch_guard()
	if not player.controls_enabled:
		return _press(0)
	match _step:
		Step.STRIKE:
			return _striking()
		Step.BOUNCE:
			return _bouncing()
		Step.CATCH:
			return _catching()
		Step.SWING:
			return _swinging()
		Step.TAKEOFF:
			return _taking_off()
		Step.HOP:
			return _hopping()
		Step.WALK_OFF:
			if player.is_on_floor():
				return _press(_toward)
			_enter(Step.FLY)
			return _press(_toward)
		Step.PROBE:
			return _probing()
		Step.FLY:
			if not player.is_on_floor():
				return _press(_toward)
	return _grounded()


## Standing somewhere (or just landed): perch on a ledge, or from the floor take off for a ring's ledge.
func _grounded() -> Dictionary:
	var player := level.player
	if not player.is_on_floor():
		_enter(Step.FLY)
		_toward = 0
		return _press(0)
	var ledge := _standing_ledge()
	if ledge:
		if _step != Step.PERCH:
			_enter(Step.PERCH)
		return _perch(ledge)
	return _from_floor()


## On an intact ledge. In phase 2 a cracked ledge is left for another intact one. Otherwise, once the Down + Hook would
## catch him (in reach, in the cone, in plain sight) and his moment has come (_strike_time), it strikes; until then it
## steps toward the ledge's pit-side end, where the Hook sees him past the ledges below.
func _perch(ledge: CrackingLedge) -> Dictionary:
	var guard := _guard()
	if guard.brain.phase == 2 and ledge.state() == CrackingLedge.State.CRACKED and _should_leave(ledge):
		return _leave(ledge)
	if _strike_time(guard) and _down_hook_reaches(guard):
		_hp_before = guard.health.hp
		_enter(Step.STRIKE)
		return _press(0, &"down", true)
	var spot := _strike_spot(ledge)
	var px := level.player.global_position.x
	return _press(0 if absf(spot - px) < SPOT_SLACK else int(signf(spot - px)))


## Holds Down while the Hook pulls him onto the guard. On the hurt, on to the bounce; if nothing struck, back to
## deciding afresh.
func _striking() -> Dictionary:
	var player := level.player
	if _guard().health.hp < _hp_before:
		_enter(Step.BOUNCE)
		return _press(0)
	if _step_frames > STRIKE_FRAMES and not player.is_hook_pulling():
		_enter(Step.FLY)
		_toward = 0
		return _press(0)
	return _press(0, &"down")


## In the bounce off his helmet: Up + Hook BOUNCE_DELAY frames in, for the ring over this side of the pit, unless an
## armor check is due (it lets him land beside the guard) or this side's wall isn't the one the bot fights from.
func _bouncing() -> Dictionary:
	var player := level.player
	if player.is_on_floor():
		return _grounded()
	if _step_frames < BOUNCE_DELAY:
		return _press(0)
	if _probe_due() or _side_of(player.global_position.x) != _home:
		_enter(Step.FLY)
		_toward = 0
		return _press(0)
	_enter(Step.CATCH)
	return _press(0, &"up", true)


## Holds Up until the Hook catches a ring; then swings toward that ring's wall.
func _catching() -> Dictionary:
	var player := level.player
	if player.is_swinging():
		_toward = _side_of(player.hooked_ring().anchor().x)
		_enter(Step.SWING)
		return _swinging()
	if _step_frames > CATCH_FRAMES:
		_enter(Step.FLY)
		_toward = 0
		return _press(0)
	return _press(0, &"up")


## A plain held swing toward the ring's wall: holds that way (no pumping back and forth) and jumps off once past
## RELEASE_DEGREES moving that way. If the swing ends first (it carried him onto a ledge), the flight takes over.
func _swinging() -> Dictionary:
	var player := level.player
	if not player.is_swinging():
		_enter(Step.FLY)
		return _press(_toward)
	var offset := player.global_position - player.hooked_ring().anchor()
	var degrees := rad_to_deg(atan2(offset.x * _toward, offset.y))
	if degrees >= RELEASE_DEGREES and player.velocity.x * _toward > 0.0:
		_enter(Step.FLY)
		return _press(_toward, &"", false, false, false, true)
	return _press(_toward)


## On the floor: an armor check when one is due while he staggers; otherwise to the takeoff stretch under the ring of
## the wall the bot fights from, then jump and Up + Hook.
func _from_floor() -> Dictionary:
	if _probe_due():
		_enter(Step.PROBE)
		_probe_pressed = false
		_saw_block = false
		return _probing()
	var px := level.player.global_position.x
	var stretch := TAKEOFF_LEFT if _home < 0 else TAKEOFF_RIGHT
	if px < stretch.x:
		return _press(1)
	if px > stretch.y:
		return _press(-1)
	_enter(Step.TAKEOFF)
	return _jump(FULL_HOP_FRAMES)


## Jump, then Up + Hook TAKEOFF_HOOK_FRAME frames later, pad style.
func _taking_off() -> Dictionary:
	if _step_frames < TAKEOFF_HOOK_FRAME:
		return _press(0)
	_enter(Step.CATCH)
	return _press(0, &"up", true)


## Phase 2, on a cracked ledge: leave it when there is an intact ledge right above to hop to, or when its wall has no
## intact ledge left at all. Otherwise (an intact ledge only below it, which no swing from this wall's ring comes down
## on) the bot stays and fights from it: the next charge into this wall crumbles it, Hopmaru drops with it, and he
## climbs back up from wherever he lands.
func _should_leave(ledge: CrackingLedge) -> bool:
	return _intact_ledge_above(ledge) != null or not _wall_open(ledge.wall_side)


## Phase 2, leaving a cracked ledge: hop up onto the intact ledge above it on the same wall, if there is one (a short
## hop when another ledge stands above that one). Otherwise the wall has no intact ledge left, so the bot walks off the
## ledge's pit-side end and fights from the other wall from then on.
func _leave(ledge: CrackingLedge) -> Dictionary:
	var above := _intact_ledge_above(ledge)
	if above == null:
		if _wall_open(-ledge.wall_side):
			_home = -ledge.wall_side
		_toward = -ledge.wall_side
		_enter(Step.WALK_OFF)
		return _press(_toward)
	_enter(Step.HOP)
	_hop_x = above.global_position.x
	return _jump(SHORT_HOP_FRAMES if _standing_ledge_above(above) else FULL_HOP_FRAMES)


## Rising and falling from a hop, steering over the middle of the ledge it is for (a walk along the ledge before it
## would carry him past it); the perch decides from wherever he lands.
func _hopping() -> Dictionary:
	var player := level.player
	if _step_frames > 2 and player.is_on_floor():
		return _grounded()
	var dx := _hop_x - player.global_position.x
	return _press(0 if absf(dx) < SPOT_SLACK else int(signf(dx)))


## Phase 1, on the floor while a strike staggers him: the next armor check with real presses, then back to the floor's
## way up. Slash: stand SLASH_GAP from him facing him and slash. Side Hook: stand RANGED_GAP from him facing him and
## press the Hook with no aim. Shuriken: the same spot, throw. Each watches for his block flash and his health. If he
## is over his stagger and rest before the press, the check waits for a later strike.
func _probing() -> Dictionary:
	var guard := _guard()
	var player := level.player
	if not _probe_pressed and guard.brain.state not in [SuperGuardBrain.State.STAGGERED, SuperGuardBrain.State.RECOVER]:
		_enter(Step.FLY)
		_toward = 0
		return _press(0)
	if _probe_pressed:
		if (guard.get_node("GuardAura") as GuardAura).flash_amount() >= BLOCK_FLASH:
			_saw_block = true
		var answered := guard.health.hp != _hp_before or (_saw_block and not player.is_hook_pulling())
		if answered or _step_frames > PROBE_FRAMES:
			_finish_probe(guard)
		return _press(0)
	if not player.is_on_floor():
		return _press(0)
	var gx := guard.global_position.x
	var out := -_side_of(gx)
	var spot := gx + out * (SLASH_GAP if _probe == Probe.SLASH else RANGED_GAP)
	var px := player.global_position.x
	if absf(spot - px) > SPOT_SLACK:
		return _press(int(signf(spot - px)))
	var toward := -out
	if player.facing() != float(toward):
		return _press(toward)
	_probe_pressed = true
	_hp_before = guard.health.hp
	_step_frames = 0
	match _probe:
		Probe.SLASH:
			return _press(0, &"", false, true)
		Probe.SIDE_HOOK:
			return _press(0, &"", true)
	return _press(0, &"", false, false, true)


## Records what the armor check saw (a side Hook counts only if it was caught from no higher than his helmet), and
## moves on to the next check.
func _finish_probe(guard: SuperGuard) -> void:
	var lost := _hp_before - guard.health.hp
	match _probe:
		Probe.SLASH:
			_slash_blocked = _saw_block and lost == 0
		Probe.SIDE_HOOK:
			_side_hook_blocked = _saw_block and lost == 0 and level.player.hook_caught_from().y >= guard.helmet_top()
		Probe.SHURIKEN:
			_shuriken_chip = lost
	_probe += 1
	_probed_this_stagger = true
	_enter(Step.FLY)
	_toward = 0


## Whenever he is not charging, not staggered and not waking from the last stagger. A strike while he staggers or wakes
## still hurts him but doesn't stop his wake-up charge, and it would leave Hopmaru beside him on the floor as it comes;
## so the bot waits on its ledge (out of the charge's reach) and strikes once he has crashed into the wall.
func _strike_time(guard: SuperGuard) -> bool:
	var state := guard.brain.state
	return state not in [SuperGuardBrain.State.CHARGE, SuperGuardBrain.State.STAGGERED] and not guard.brain.is_waking()


## An armor check is made in phase 1 only while a strike staggers him, so he can't answer it, and only one per
## stagger: his wake-up charge follows, and Hopmaru must be back up off the floor by then.
func _probe_due() -> bool:
	var brain := _guard().brain
	return _probe != Probe.DONE and brain.phase == 1 and brain.state == SuperGuardBrain.State.STAGGERED \
		and not _probed_this_stagger


## True when a Down + Hook from where Hopmaru stands would catch the guard: in the Hook's reach, inside its cone around
## straight down, and in plain sight past every ledge but the one he stands on.
func _down_hook_reaches(guard: SuperGuard) -> bool:
	var player := level.player
	var target := (guard.get_node("Hurtbox") as Node2D).global_position
	var points: Array[Vector2] = [target]
	var tuning := player.tuning
	if HookAim.pick(player.global_position, Vector2.DOWN, points, tuning.hook_reach, tuning.hook_cone_degrees) != 0:
		return false
	var excluded: Array[RID] = [player.get_rid(), (player.standing_on() as CollisionObject2D).get_rid()]
	var query := PhysicsRayQueryParameters2D.create(player.global_position, target, Combat.WORLD_LAYER, excluded)
	return level.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Where on a ledge the bot strikes from: just inside its pit-side end.
func _strike_spot(ledge: CrackingLedge) -> float:
	return ledge.global_position.x - ledge.wall_side * (ledge.width / 2.0 - HALF_WIDTH)


## The intact ledge Hopmaru stands on, or null on the floor, a plinth or in the air.
func _standing_ledge() -> CrackingLedge:
	var player := level.player
	var ledge := player.standing_on() as CrackingLedge
	if not player.is_on_floor() or ledge == null or ledge.state() == CrackingLedge.State.CRUMBLED:
		return null
	return ledge


## The lowest whole (or never-breaking) ledge on this one's wall right above where Hopmaru stands, or null.
func _intact_ledge_above(ledge: CrackingLedge) -> CrackingLedge:
	var px := level.player.global_position.x
	var best: CrackingLedge = null
	for other in _ledges():
		if other.wall_side == ledge.wall_side and other.global_position.y < ledge.global_position.y and _intact(other) \
				and absf(other.global_position.x - px) <= other.width / 2.0:
			if best == null or other.global_position.y > best.global_position.y:
				best = other
	return best


## True when any standing ledge sits above this one on its wall.
func _standing_ledge_above(ledge: CrackingLedge) -> bool:
	for other in _ledges():
		if other.wall_side == ledge.wall_side and other.global_position.y < ledge.global_position.y \
				and other.state() != CrackingLedge.State.CRUMBLED:
			return true
	return false


## True for a ledge no charge has cracked yet, or one that never breaks.
func _intact(ledge: CrackingLedge) -> bool:
	return ledge.unbreakable or ledge.state() == CrackingLedge.State.SOLID


## True while a wall still has an intact ledge.
func _wall_open(side: int) -> bool:
	for ledge in _ledges():
		if ledge.wall_side == side and _intact(ledge):
			return true
	return false


func _ledges() -> Array[CrackingLedge]:
	var found: Array[CrackingLedge] = []
	for child in level.boss_arena.get_children():
		if child is CrackingLedge:
			found.append(child)
	return found


## Which wall's half of the pit an x lies in: -1 left, 1 right.
func _side_of(x: float) -> int:
	var floor_rect := (level.get_node("Floor") as Platform).world_rect()
	return -1 if x < floor_rect.get_center().x else 1


## Counts his charges as they start, and each landing on an intact ledge other than the one a phase-2 charge struck
## under Hopmaru as a move off it. A new stagger allows a new armor check.
func _watch_guard() -> void:
	var state := _guard().brain.state
	if state != _last_state:
		if state == SuperGuardBrain.State.CHARGE:
			charges += 1
		elif state == SuperGuardBrain.State.STAGGERED:
			_probed_this_stagger = false
		_last_state = state
	var ledge := _standing_ledge()
	if _struck_under and ledge and ledge != _struck_under and _intact(ledge):
		ledge_moves += 1
		_struck_under = null


## A charge hit a wall: in phase 2, with Hopmaru on a breakable ledge on that wall, remember it (it cracked or
## crumbled) until he reaches another intact ledge.
func _on_wall_struck(side: int) -> void:
	var ledge := _standing_ledge()
	if _guard().brain.phase == 2 and ledge and not ledge.unbreakable and ledge.wall_side == side:
		_struck_under = ledge


## A hurt that comes while the bot is striking down at him is a Hook strike (the final blow included).
func _on_guard_hurt(_hp: int, _max_hp: int) -> void:
	if _step == Step.STRIKE:
		strikes += 1


func _guard() -> SuperGuard:
	return level.boss_arena.boss() as SuperGuard


func _enter(step: Step) -> void:
	_step = step
	_step_frames = 0


## A fresh jump press (let go first if jump is still held), held for frames.
func _jump(frames: int) -> Dictionary:
	var press := _press(0)
	press["jump_again"] = true
	press["jump_frames"] = frames
	return press


func _press(move: int, aim: StringName = &"", hook: bool = false, slash: bool = false, throw: bool = false,
		jump_again: bool = false) -> Dictionary:
	return {"move": move, "jump": false, "aim": aim, "hook": hook, "slash": slash, "throw": throw,
		"jump_again": jump_again}
