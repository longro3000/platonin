# ABOUTME: Unit tests for StalkerBrain, Tsukikage's fight: perching on moving roofs, the dive strike and its punish window,
# ABOUTME: tile rain, chain sweep, shuriken fan, the roof slash, hops between roofs, phase two, rage and defeat.
extends GutTest

const DT := 1.0 / 60.0
const ARENA_LEFT := 680.0
const ARENA_RIGHT := 1880.0
const STREET_Y := 760.0
## Three roofs' top-center points: two low ones either side, a high one in the middle.
const ROOFS: Array[Vector2] = [Vector2(950, 580), Vector2(1280, 500), Vector2(1610, 580)]

var tuning: StalkerTuning
var brain: StalkerBrain
var roofs: Array[Vector2] = []
## Hopmaru's feet, and the roof he stands on (-1: none).
var player := Vector2(900, STREET_Y)
var player_roof := -1
## Every event since the last _run, in order.
var events: Array[StringName] = []


func before_each() -> void:
	tuning = StalkerTuning.new()
	tuning.max_hp = 20
	brain = _brain()
	roofs = ROOFS.duplicate()
	player = Vector2(900, STREET_Y)
	player_roof = -1
	events.clear()


func _brain(rage: int = 0) -> StalkerBrain:
	var made := StalkerBrain.new(tuning, rage)
	made.arena_left = ARENA_LEFT
	made.arena_right = ARENA_RIGHT
	made.street_y = STREET_Y
	made.roof = 1
	return made


func _tick() -> Array[StringName]:
	var happened := brain.tick(DT, roofs, player, player_roof)
	events.append_array(happened)
	return happened


## Ticks for up to `seconds`, stopping early once the brain reaches `until` (when given). True if it got there.
func _run(seconds: float, until: int = -1) -> bool:
	var t := 0.0
	while t < seconds:
		_tick()
		t += DT
		if until >= 0 and brain.state == until:
			return true
	return until < 0


## Ticks until the event happens (true), or gives up after `seconds`.
func _run_until_event(event: StringName, seconds: float = 8.0) -> bool:
	var t := 0.0
	while t < seconds:
		if _tick().has(event):
			return true
		t += DT
	return false


func _start() -> void:
	brain.start()


# --- waiting and perching ---

func test_he_waits_on_his_roof_until_the_fight_starts() -> void:
	_run(2.0)
	assert_eq(brain.state, StalkerBrain.State.WAITING)
	assert_eq(brain.position(), roofs[1])
	assert_eq(brain.damage_scale(), 0.0, "untouchable before the fight")


func test_he_rides_his_roof_as_it_moves() -> void:
	_start()
	_tick()
	roofs[1] += Vector2(30, 0)
	_tick()
	assert_eq(brain.position(), roofs[1])


func test_he_perches_before_his_first_move() -> void:
	_start()
	assert_eq(brain.state, StalkerBrain.State.PERCH)
	_run(tuning.perch_time - 0.05)
	assert_eq(brain.state, StalkerBrain.State.PERCH)
	_run(0.1)
	assert_eq(brain.state, StalkerBrain.State.WINDUP)


# --- the dive strike ---

func test_his_first_move_is_a_dive_marked_on_hopmaru_s_spot() -> void:
	_start()
	assert_true(_run_until_event(&"dive_mark"))
	assert_eq(brain.move, StalkerBrain.Move.DIVE)
	assert_eq(brain.target_x, 900.0)


func test_the_mark_stays_where_hopmaru_was_and_the_dive_lands_there() -> void:
	_start()
	_run_until_event(&"dive_mark")
	player.x = 1200.0
	assert_true(_run_until_event(&"land", 3.0))
	assert_eq(brain.position(), Vector2(900, STREET_Y), "on the marked spot, not on Hopmaru")
	assert_eq(brain.state, StalkerBrain.State.GROUNDED)


func test_the_mark_keeps_clear_of_the_walls() -> void:
	player.x = ARENA_LEFT + 5.0
	_start()
	_run_until_event(&"dive_mark")
	assert_eq(brain.target_x, ARENA_LEFT + tuning.dive_burst_reach)


func test_the_dive_takes_dive_time_from_the_roof() -> void:
	_start()
	_run(5.0, StalkerBrain.State.DIVE)
	var frames := 0
	while brain.state == StalkerBrain.State.DIVE:
		_tick()
		frames += 1
	assert_almost_eq(frames * DT, tuning.dive_time, 2 * DT)


func test_after_a_dive_he_is_stuck_on_the_street_then_leaps_back_to_a_roof() -> void:
	_start()
	_run_until_event(&"land")
	_run(tuning.grounded_time - 0.05)
	assert_eq(brain.state, StalkerBrain.State.GROUNDED, "the punish window")
	assert_eq(brain.position().y, STREET_Y)
	assert_true(_run(tuning.leap_up_time + 0.2, StalkerBrain.State.PERCH), "back up")
	assert_true(roofs.has(brain.position()), "standing on a roof")


func test_he_never_leaps_back_onto_hopmaru_s_roof() -> void:
	_start()
	_run_until_event(&"land")
	player_roof = 0
	player = roofs[0]
	_run(tuning.grounded_time + tuning.leap_up_time + 0.1, StalkerBrain.State.PERCH)
	assert_ne(brain.roof, 0)


# --- the other moves, in turn ---

func test_his_moves_come_in_turn_dive_tiles_fan_chain() -> void:
	_start()
	var seen: Array[int] = []
	var t := 0.0
	while seen.size() < 5 and t < 30.0:
		var was := brain.state
		_tick()
		t += DT
		if brain.state == StalkerBrain.State.WINDUP and was != StalkerBrain.State.WINDUP:
			seen.append(brain.move)
	var M := StalkerBrain.Move
	assert_eq(seen, [M.DIVE, M.TILES, M.FAN, M.CHAIN, M.DIVE])


func test_between_moves_he_hops_to_another_roof() -> void:
	_start()
	_run_until_event(&"land")
	_run(5.0, StalkerBrain.State.PERCH)
	var from := brain.roof
	assert_true(_run_until_event(&"hop"), "after his next move")
	_run(tuning.hop_time + 0.1, StalkerBrain.State.PERCH)
	assert_ne(brain.roof, from)


func test_a_hop_arcs_between_the_two_roofs() -> void:
	_start()
	_run_until_event(&"land")
	_run(5.0, StalkerBrain.State.PERCH)
	_run_until_event(&"hop")
	var low := INF
	while brain.state == StalkerBrain.State.HOP:
		low = minf(low, brain.position().y)
		_tick()
	assert_lt(low, minf(ROOFS[0].y, ROOFS[1].y), "rises above both roofs on the way")


func test_tile_rain_marks_spots_one_under_hopmaru_all_apart_and_inside_the_arena() -> void:
	_start()
	_run_until_event(&"land")
	player.x = 1000.0
	assert_true(_run_until_event(&"tile_marks"))
	var spots := brain.tiles
	assert_eq(spots.size(), tuning.tile_count)
	assert_true(spots.has(1000.0), "one under Hopmaru: %s" % [spots])
	var sorted := spots.duplicate()
	sorted.sort()
	for i in range(1, sorted.size()):
		assert_gte(sorted[i] - sorted[i - 1], tuning.tile_spacing - 0.01)
	for x in spots:
		assert_between(x, ARENA_LEFT + tuning.tile_margin, ARENA_RIGHT - tuning.tile_margin)


func test_the_tile_shadows_last_the_wind_up() -> void:
	_start()
	_run_until_event(&"land")
	_run_until_event(&"tile_marks")
	assert_eq(brain.state, StalkerBrain.State.WINDUP)
	assert_eq(brain.tile_warning(), brain.windup_time(StalkerBrain.Move.TILES))


func test_the_fan_comes_down_around_hopmaru() -> void:
	_start()
	_run_until_event(&"land")
	_run_until_event(&"tile_marks")
	player.x = 1400.0
	assert_true(_run_until_event(&"fan"))
	var expected: Array[float] = []
	for k in range(-2, 3):
		expected.append(1400.0 + k * tuning.fan_spacing)
	assert_eq(brain.fan, expected)


func test_the_chain_sweeps_from_wall_to_wall_toward_hopmaru() -> void:
	_start()
	_run_until_event(&"land")
	_run_until_event(&"fan")
	player.x = ARENA_RIGHT - 100.0
	assert_true(_run_until_event(&"chain"))
	assert_eq(brain.facing, 1.0)
	var fronts: Array[float] = [brain.chain_front()]
	while brain.state == StalkerBrain.State.ATTACK:
		_tick()
		if brain.state == StalkerBrain.State.ATTACK:
			fronts.append(brain.chain_front())
	assert_almost_eq(fronts[0], ARENA_LEFT, 40.0, "starts at the wall behind him")
	assert_almost_eq(fronts[-1], ARENA_RIGHT, 40.0, "ends at the far wall")
	assert_almost_eq(fronts.size() * DT, tuning.chain_time, 2 * DT)


# --- the roof slash ---

func test_landing_on_his_roof_while_he_perches_brings_a_roof_slash() -> void:
	_start()
	_tick()
	player_roof = 1
	player = roofs[1] + Vector2(-60, 0)
	_tick()
	assert_eq(brain.state, StalkerBrain.State.WINDUP)
	assert_eq(brain.move, StalkerBrain.Move.ROOF_SLASH)
	assert_true(_run_until_event(&"roof_slash", tuning.roof_slash_windup + 0.1))
	assert_true(_run_until_event(&"hop", tuning.roof_slash_time + tuning.recover_time + 0.1), "then he hops away")
	_run(tuning.hop_time + 0.1, StalkerBrain.State.PERCH)
	assert_ne(brain.roof, 1)


func test_a_roof_slash_does_not_cut_into_his_move_rotation() -> void:
	_start()
	_tick()
	player_roof = 1
	_tick()
	player_roof = -1
	_run_until_event(&"hop")
	_run(5.0, StalkerBrain.State.WINDUP)
	assert_eq(brain.move, StalkerBrain.Move.DIVE, "the dive is still next")


func test_he_faces_hopmaru() -> void:
	player.x = 1500.0
	_start()
	_tick()
	assert_eq(brain.facing, 1.0)
	player.x = 1000.0
	_tick()
	assert_eq(brain.facing, -1.0)


# --- damage, phase two, rage, defeat ---

func test_every_hit_lands_in_full_while_he_fights() -> void:
	_start()
	assert_eq(brain.damage_scale(), 1.0)
	_run_until_event(&"land")
	assert_eq(brain.damage_scale(), 1.0, "on the street too")


func test_half_health_roars_into_phase_two() -> void:
	_start()
	_tick()
	assert_eq(brain.on_hp_changed(10, 20), &"roar")
	assert_eq(brain.state, StalkerBrain.State.ROAR)
	assert_eq(brain.damage_scale(), 0.0, "untouchable while roaring")
	_run(tuning.roar_time + 0.05)
	assert_eq(brain.phase, 2)
	assert_ne(brain.state, StalkerBrain.State.ROAR)


func test_a_roar_mid_dive_waits_for_the_landing() -> void:
	_start()
	_run(5.0, StalkerBrain.State.DIVE)
	assert_eq(brain.on_hp_changed(9, 20), &"")
	assert_eq(brain.state, StalkerBrain.State.DIVE)
	assert_true(_run_until_event(&"roar", 1.0))
	assert_eq(brain.position().y, STREET_Y, "roars on the street where he landed")


func test_after_a_roar_on_the_street_he_leaps_back_up() -> void:
	_start()
	_run_until_event(&"land")
	brain.on_hp_changed(10, 20)
	_run(tuning.roar_time + tuning.leap_up_time + 0.2, StalkerBrain.State.PERCH)
	assert_eq(brain.state, StalkerBrain.State.PERCH)


func test_phase_two_shortens_wind_ups() -> void:
	var calm := brain.windup_time(StalkerBrain.Move.DIVE)
	_start()
	brain.on_hp_changed(10, 20)
	assert_almost_eq(brain.windup_time(StalkerBrain.Move.DIVE), calm * tuning.phase_two_windup_scale, 0.001)


func test_phase_two_dives_come_in_pairs_the_second_on_hopmaru_s_new_spot() -> void:
	_start()
	_tick()
	brain.on_hp_changed(10, 20)
	_run(tuning.roar_time + 0.05)
	assert_true(_run_until_event(&"land"))
	player.x = 1300.0
	assert_true(_run_until_event(&"dive_mark", tuning.pair_pause + 0.2), "a second mark right away")
	assert_eq(brain.target_x, 1300.0)
	assert_true(_run_until_event(&"land", 3.0))
	assert_eq(brain.position(), Vector2(1300, STREET_Y))
	_run(tuning.pair_pause + 0.1)
	assert_eq(brain.state, StalkerBrain.State.GROUNDED, "only two: then the punish window")


func test_phase_two_tile_rain_drops_a_second_wave_on_the_gaps() -> void:
	_start()
	_tick()
	brain.on_hp_changed(10, 20)
	_run(tuning.roar_time + 0.05)
	_run_until_event(&"land")
	player.x = 1000.0
	_run_until_event(&"land")  # the pair's second dive
	_run_until_event(&"tile_marks")
	var first := brain.tiles.duplicate()
	assert_true(_run_until_event(&"tile_marks", brain.tile_warning() + tuning.second_wave_delay + 0.3))
	for x in brain.tiles:
		for y in first:
			assert_gte(absf(x - y), tuning.tile_spacing / 2.0 - 0.01, "the second wave falls between the first")


func test_lost_runs_add_health_and_shorten_wind_ups_up_to_max_rage() -> void:
	var angry := _brain(3)
	assert_eq(angry.max_hp(), 26)
	assert_almost_eq(angry.windup_time(StalkerBrain.Move.DIVE), tuning.dive_windup * (1.0 - 3 * tuning.rage_windup_per_run), 0.001)
	assert_eq(_brain(99).max_hp(), _brain(tuning.max_rage).max_hp())


func test_defeat_drops_him_to_the_street() -> void:
	_start()
	_tick()
	assert_eq(brain.on_hp_changed(0, 20), &"defeated")
	assert_eq(brain.state, StalkerBrain.State.DEFEATED)
	_run(1.0)
	assert_eq(brain.position().y, STREET_Y)
	assert_eq(brain.on_hp_changed(0, 20), &"", "only once")


func test_time_left_counts_down_the_current_state() -> void:
	brain.start()
	_tick()
	assert_eq(brain.state, StalkerBrain.State.PERCH)
	assert_almost_eq(brain.time_left(), tuning.perch_time - DT, 0.001)
	_run(0.5)
	assert_almost_eq(brain.time_left(), tuning.perch_time - DT - 0.5, 0.02)
	_run(5.0, StalkerBrain.State.GROUNDED)
	assert_almost_eq(brain.time_left(), tuning.grounded_time, DT, "a fresh state starts from its full time")
	assert_gte(brain.time_left(), 0.0)
