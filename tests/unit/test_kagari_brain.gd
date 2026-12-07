# ABOUTME: Unit tests for KagariBrain, the Canopy Hook's pure fight logic: shuriken waves from a wall and swings between
# ABOUTME: walls (phase 1), the hook charge a timed dash crashes (phase 2), ground lunges and his anti-air slash (phase 3).
extends GutTest

const LEFT := 0.0
const RIGHT := 1000.0
const FLOOR := 760.0
const CLING_Y := 464.0
const RING := Vector2(500.0, 180.0)
## Hopmaru standing on the floor in the middle, and up on a walkway near the left wall.
const ON_FLOOR := Vector2(500.0, 744.0)
const ON_WALKWAY := Vector2(220.0, 464.0)
const DT := 1.0 / 60.0

var tuning: KagariTuning
var brain: KagariBrain


func before_each() -> void:
	tuning = KagariTuning.new()
	tuning.max_hp = 24
	brain = _brain(0)


func _brain(rage: int) -> KagariBrain:
	var made := KagariBrain.new(tuning, rage)
	made.setup(LEFT, RIGHT, FLOOR, CLING_Y, RING)
	return made


## Ticks until the brain reports the event (or gives up after `limit` seconds). Returns the seconds it took, or -1.
func _until(event: StringName, player: Vector2 = ON_FLOOR, on_floor: bool = true, dashing: bool = false,
		limit: float = 10.0) -> float:
	var t := 0.0
	while t < limit:
		t += DT
		if event in brain.tick(DT, player, on_floor, dashing):
			return t
	return -1.0


func _run(seconds: float, player: Vector2 = ON_FLOOR, on_floor: bool = true, dashing: bool = false) -> Array[StringName]:
	var events: Array[StringName] = []
	var t := 0.0
	while t < seconds:
		t += DT
		events.append_array(brain.tick(DT, player, on_floor, dashing))
	return events


## Ticks exactly n frames.
func _frames(n: int, player: Vector2 = ON_FLOOR) -> void:
	for i in n:
		brain.tick(DT, player, true, false)


func _to_phase(phase: int) -> void:
	brain.start()
	if phase >= 2:
		brain.on_hp_changed(16, 24)
		_until(&"cling", ON_FLOOR, true, false, 5.0)
	if phase >= 3:
		brain.on_hp_changed(8, 24)
		_until(&"landed")


# --- waiting and phase one ---

func test_he_waits_on_the_right_wall_until_the_fight_starts() -> void:
	assert_eq(_run(3.0), [] as Array[StringName])
	assert_eq(brain.position(), Vector2(RIGHT - KagariBrain.HALF.x, CLING_Y))


func test_from_the_wall_he_throws_a_small_wave_then_a_big_one() -> void:
	brain.start()
	assert_gt(_until(&"fan_mark"), 0.0, "a tell first")
	assert_gt(_until(&"fan"), 0.0)
	assert_eq(brain.fan.size(), tuning.small_fan_count)
	assert_gt(_until(&"fan"), 0.0)
	assert_eq(brain.fan.size(), tuning.big_fan_count)


func test_a_wave_fans_out_around_hopmaru() -> void:
	brain.start()
	_until(&"fan", ON_WALKWAY)
	var aim := (ON_WALKWAY - brain.position()).normalized()
	var middle: Vector2 = brain.fan[1]
	assert_almost_eq(middle.normalized().dot(aim), 1.0, 0.001, "the middle star flies straight at him")
	assert_almost_eq(middle.length(), tuning.small_fan_speed, 0.01)
	var spread := rad_to_deg(brain.fan[0].angle_to(brain.fan[2]))
	assert_almost_eq(absf(spread), 2.0 * tuning.fan_spread_degrees, 0.01)


func test_after_both_waves_he_swings_low_through_the_middle_to_the_other_wall() -> void:
	brain.start()
	_until(&"fan")
	_until(&"fan")
	assert_gt(_until(&"swing"), 0.0)
	assert_true(brain.is_swinging())
	_frames(roundi(tuning.swing_time / 2.0 / DT))
	var rope := RING.distance_to(Vector2(RIGHT - KagariBrain.HALF.x, CLING_Y))
	assert_almost_eq(brain.position().x, RING.x, 12.0, "mid swing he is in the middle...")
	assert_almost_eq(brain.position().y, RING.y + rope, 2.0, "...at the bottom of the arc")
	assert_gt(_until(&"cling"), 0.0)
	assert_eq(brain.position(), Vector2(LEFT + KagariBrain.HALF.x, CLING_Y))


func test_in_phase_one_only_shuriken_hurt_him() -> void:
	brain.start()
	assert_eq(brain.damage_scale(&"shuriken"), 1.0)
	for kind in [&"slash", &"spin", &"dash_slash", &"spear_charge", &"dive_strike"]:
		assert_eq(brain.damage_scale(kind), 0.0, kind)


func test_nothing_hurts_him_before_the_fight() -> void:
	assert_eq(brain.damage_scale(&"shuriken"), 0.0)


# --- phase two ---

func test_two_thirds_down_he_roars_into_phase_two() -> void:
	brain.start()
	assert_eq(brain.on_hp_changed(17, 24), &"")
	assert_eq(brain.on_hp_changed(16, 24), &"roar")
	assert_eq(brain.phase, 2)
	assert_eq(brain.damage_scale(&"shuriken"), 0.0, "no damage while he roars")


func test_a_roar_mid_swing_waits_until_he_reaches_the_wall() -> void:
	brain.start()
	_until(&"swing")
	assert_eq(brain.on_hp_changed(16, 24), &"")
	assert_true(brain.is_swinging(), "the swing carries on")
	assert_gt(_until(&"roar"), 0.0)
	assert_eq(brain.phase, 2)


func test_in_phase_two_he_hooks_hopmaru_and_charges_down_the_rope() -> void:
	_to_phase(2)
	assert_gt(_until(&"hook_mark"), 0.0, "a tell first")
	assert_gt(_until(&"hook"), 0.0)
	assert_true(brain.is_hooking(), "Hopmaru is held")
	assert_gt(_until(&"charge"), 0.0)
	var before := brain.position().distance_to(ON_FLOOR)
	_run(0.1)
	assert_lt(brain.position().distance_to(ON_FLOOR), before, "straight at him")


func test_reaching_him_undodged_costs_a_heart_and_sends_him_back_to_a_wall() -> void:
	_to_phase(2)
	_until(&"charge")
	assert_gt(_until(&"charge_hit"), 0.0)
	assert_false(brain.is_hooking(), "he lets go")
	assert_gt(_until(&"cling"), 0.0)
	assert_eq(brain.position().y, CLING_Y)


func test_a_dash_as_he_arrives_crashes_him_and_leaves_him_stunned_on_the_floor() -> void:
	_to_phase(2)
	_until(&"charge")
	assert_gt(_until(&"crash", ON_FLOOR, true, true), 0.0)
	_frames(ceili(tuning.drop_time / DT))
	assert_eq(brain.position().y, FLOOR - KagariBrain.HALF.y, "he falls to the floor")
	assert_false(brain.is_hooking())
	assert_eq(brain.damage_scale(&"spin"), 1.0, "open to a jump slash...")
	assert_eq(brain.damage_scale(&"dash_slash"), 1.0, "...or a dash slash")
	assert_eq(brain.damage_scale(&"slash"), 0.0, "a ground slash still clangs")
	_run(tuning.stun_time - tuning.drop_time - 0.1)
	assert_eq(brain.damage_scale(&"spin"), 1.0, "for the whole stun")
	assert_gt(_until(&"cling"), 0.0, "then back up to a wall")


func test_in_phase_two_he_is_only_hurt_while_stunned() -> void:
	_to_phase(2)
	for kind in [&"shuriken", &"spin", &"dash_slash", &"slash"]:
		assert_eq(brain.damage_scale(kind), 0.0, kind)


# --- phase three ---

func test_a_third_down_he_roars_and_drops_to_the_floor() -> void:
	_to_phase(2)
	_until(&"charge")
	_until(&"crash", ON_FLOOR, true, true)
	assert_eq(brain.on_hp_changed(8, 24), &"roar")
	assert_eq(brain.phase, 3)
	assert_gt(_until(&"landed"), 0.0)
	assert_eq(brain.position().y, FLOOR - KagariBrain.HALF.y)


func test_in_phase_three_he_walks_up_and_lunges_after_a_tell() -> void:
	_to_phase(3)
	var start_x := brain.position().x
	var far := Vector2(start_x - 400.0, ON_FLOOR.y)
	_run(0.5, far)
	assert_lt(brain.position().x, start_x, "he closes in")
	var near := Vector2(brain.position().x - tuning.lunge_range + 10.0, ON_FLOOR.y)
	assert_gt(_until(&"lunge_mark", near), 0.0)
	var before := brain.position().x
	assert_gt(_until(&"lunge", near), 0.0)
	assert_true(brain.is_lunging())
	_run(tuning.lunge_time, near)
	assert_almost_eq(before - brain.position().x, tuning.lunge_distance, 6.0)


func test_after_a_lunge_he_is_open_and_does_not_answer_a_jump() -> void:
	_to_phase(3)
	var near := Vector2(brain.position().x - 60.0, ON_FLOOR.y)
	_until(&"lunge", near)
	_run(tuning.lunge_time + DT, near)
	var above := brain.position() + Vector2(-30.0, -60.0)
	var events := _run(tuning.recover_time * 0.8, above, false)
	assert_false(&"rising_mark" in events, "recovering, he can't answer a jump slash")


func test_jumping_at_him_while_he_is_ready_sets_off_his_rising_slash() -> void:
	_to_phase(3)
	var above := brain.position() + Vector2(-40.0, -80.0)
	assert_gt(_until(&"rising_mark", above, false), 0.0)
	assert_gt(_until(&"rising", above, false), 0.0)
	assert_true(brain.is_rising())


func test_in_phase_three_jump_and_dash_slashes_hurt_him_but_ground_slashes_and_stars_do_not() -> void:
	_to_phase(3)
	for kind in [&"spin", &"dash_slash", &"spear_charge", &"dive_strike"]:
		assert_eq(brain.damage_scale(kind), 1.0, kind)
	assert_eq(brain.damage_scale(&"slash"), 0.0)
	assert_eq(brain.damage_scale(&"shuriken"), 0.0)


func test_ground_slashes_clang_but_stars_just_miss() -> void:
	_to_phase(3)
	assert_true(brain.clangs(&"slash"))
	assert_false(brain.clangs(&"shuriken"))
	assert_false(brain.clangs(&"spin"))


# --- defeat and rage ---

func test_at_zero_he_is_defeated_and_falls_to_the_floor() -> void:
	brain.start()
	assert_eq(brain.on_hp_changed(0, 24), &"defeated")
	_run(1.0)
	assert_eq(brain.position().y, FLOOR - KagariBrain.HALF.y)
	assert_eq(brain.damage_scale(&"shuriken"), 0.0)
	assert_eq(_run(3.0), [] as Array[StringName])


func test_lost_runs_give_him_more_health_and_quicker_tells() -> void:
	var angry := _brain(5)
	assert_gt(angry.max_hp(), brain.max_hp())
	assert_lt(angry.windup(tuning.fan_windup), brain.windup(tuning.fan_windup))
