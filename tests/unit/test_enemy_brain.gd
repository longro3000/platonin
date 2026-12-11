# ABOUTME: Unit tests for EnemyBrain, the attack cycle shared by samurai and archers.
# ABOUTME: Covers range, wind-up, holding, strike timing, time left, cooldown, stagger, facing, patrol, chase, retreat, awareness.
extends GutTest

const DT := 1.0 / 60.0
const NEAR := Vector2(-40, 0)
const FAR := Vector2(-600, 0)

var tuning: EnemyTuning
var brain: EnemyBrain


func before_each() -> void:
	tuning = EnemyTuning.new()
	tuning.attack_range = 56.0
	tuning.vertical_reach = 40.0
	tuning.sight_range = 200.0
	tuning.windup_time = 0.5
	tuning.active_time = 0.15
	tuning.cooldown = 0.9
	tuning.stagger_time = 0.0
	tuning.sight_height = 120.0
	tuning.patrol_speed = 50.0
	tuning.patrol_distance = 60.0
	tuning.chase_speed = 140.0
	tuning.keep_away = 0.0
	tuning.eye_line = 48.0
	brain = EnemyBrain.new(tuning)


## Ticks for the given time and returns how many strike events fired.
func _run(seconds: float, to_player: Vector2) -> int:
	var strikes := 0
	var t := 0.0
	while t < seconds - 0.0001:
		if brain.tick(DT, to_player) == &"strike":
			strikes += 1
		t += DT
	return strikes


func test_stays_idle_when_player_is_far() -> void:
	assert_eq(_run(1.0, FAR), 0)
	assert_eq(brain.state, EnemyBrain.State.IDLE)


func test_stays_idle_without_a_player() -> void:
	assert_eq(_run(1.0, Vector2.INF), 0)
	assert_eq(brain.state, EnemyBrain.State.IDLE)


func test_winds_up_when_player_is_in_range() -> void:
	brain.tick(DT, NEAR)
	assert_eq(brain.state, EnemyBrain.State.WINDUP)
	assert_eq(brain.pose(), &"windup")


func test_ignores_player_far_above() -> void:
	_run(1.0, Vector2(-40, -120))
	assert_eq(brain.state, EnemyBrain.State.IDLE)


func test_does_not_strike_before_windup_ends() -> void:
	assert_eq(_run(tuning.windup_time - 0.05, NEAR), 0)


func test_strikes_once_after_windup() -> void:
	assert_eq(_run(tuning.windup_time + DT * 2, NEAR), 1)
	assert_true(brain.is_attacking())
	assert_eq(brain.pose(), &"attack")


func test_attack_window_closes_then_recovers() -> void:
	_run(tuning.windup_time + DT * 2, NEAR)
	_run(tuning.active_time + DT, NEAR)
	assert_false(brain.is_attacking())
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	assert_eq(brain.pose(), &"idle")


func test_one_strike_per_full_cycle() -> void:
	var cycle := tuning.windup_time + tuning.active_time + tuning.cooldown
	assert_eq(_run(cycle - 0.05, NEAR), 1)


func test_attacks_again_after_cooldown() -> void:
	var cycle := tuning.windup_time + tuning.active_time + tuning.cooldown
	assert_eq(_run(cycle * 2 + 0.1, NEAR), 2)


func test_a_held_brain_in_reach_does_not_wind_up() -> void:
	brain.held = true
	assert_eq(_run(1.0, NEAR), 0)
	assert_eq(brain.state, EnemyBrain.State.IDLE)


func test_a_brain_is_not_held_by_default() -> void:
	assert_false(brain.held)


func test_letting_go_of_a_held_brain_lets_it_wind_up() -> void:
	brain.held = true
	_run(0.5, NEAR)
	brain.held = false
	brain.tick(DT, NEAR)
	assert_eq(brain.state, EnemyBrain.State.WINDUP)


func test_holding_a_brain_mid_wind_up_does_not_stop_its_strike() -> void:
	brain.tick(DT, NEAR)
	brain.held = true
	assert_eq(_run(tuning.windup_time + DT, NEAR), 1, "held only keeps an idle brain from starting a wind-up")


func test_unarmored_enemy_is_staggered_out_of_windup() -> void:
	tuning.stagger_time = 0.4
	brain.tick(DT, NEAR)
	brain.interrupt()
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	assert_eq(_run(0.4 + tuning.windup_time - 0.1, NEAR), 0, "stagger delays the next strike")


func test_armored_enemy_ignores_interrupts() -> void:
	brain.tick(DT, NEAR)
	brain.interrupt()
	assert_eq(brain.state, EnemyBrain.State.WINDUP)
	assert_eq(_run(tuning.windup_time + DT, NEAR), 1)


func test_a_stagger_knocks_even_an_armored_enemy_out_of_its_wind_up() -> void:
	brain.tick(DT, NEAR)
	brain.stagger(0.8)
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	assert_eq(_run(0.8 + tuning.windup_time - 0.1, NEAR), 0, "the stagger delays the next strike")


func test_a_stagger_cuts_a_strike_short() -> void:
	_run(tuning.windup_time + DT * 2, NEAR)
	assert_true(brain.is_attacking())
	brain.stagger(0.8)
	assert_false(brain.is_attacking())
	assert_eq(brain.state, EnemyBrain.State.RECOVER)


func test_a_stagger_never_shortens_a_longer_recovery() -> void:
	_run(tuning.windup_time + tuning.active_time + DT * 5, NEAR)
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	brain.stagger(0.1)
	_run(tuning.cooldown * 0.5, NEAR)
	assert_eq(brain.state, EnemyBrain.State.RECOVER, "still recovering from the strike")


func test_turns_to_face_player_when_idle() -> void:
	assert_eq(brain.facing(Vector2(-100, 0), 1.0), -1.0)
	assert_eq(brain.facing(Vector2(100, 0), -1.0), 1.0)


func test_keeps_facing_when_player_out_of_sight() -> void:
	assert_eq(brain.facing(Vector2(5000, 0), -1.0), -1.0)
	assert_eq(brain.facing(Vector2.INF, -1.0), -1.0)


func test_commits_to_facing_during_windup() -> void:
	brain.tick(DT, NEAR)
	assert_eq(brain.facing(Vector2(100, 0), -1.0), -1.0, "cannot turn mid-attack")


func test_patrols_when_nobody_is_in_sight() -> void:
	assert_eq(absf(brain.move_speed(Vector2.INF, 0.0)), tuning.patrol_speed)


func test_patrol_turns_back_at_the_end_of_its_beat() -> void:
	assert_lt(brain.move_speed(Vector2.INF, 0.0), 0.0, "starts patrolling left")
	assert_gt(brain.move_speed(Vector2.INF, -tuning.patrol_distance), 0.0, "turns right at the left end")
	assert_lt(brain.move_speed(Vector2.INF, tuning.patrol_distance), 0.0, "turns left at the right end")


func test_walks_back_home_after_losing_the_player() -> void:
	assert_lt(brain.move_speed(Vector2.INF, 300.0), 0.0)
	assert_gt(brain.move_speed(Vector2.INF, -300.0), 0.0)


func test_patrol_turns_around_when_blocked() -> void:
	var before: float = brain.move_speed(Vector2.INF, 0.0)
	brain.patrol_blocked(signf(before))
	assert_eq(signf(brain.move_speed(Vector2.INF, 0.0)), -signf(before))


func test_stands_still_without_a_patrol_beat() -> void:
	tuning.patrol_distance = 0.0
	assert_eq(brain.move_speed(Vector2.INF, 0.0), 0.0)


func test_sees_player_within_sight_box() -> void:
	assert_true(brain.sees(Vector2(-150, 0)))
	assert_true(brain.sees(Vector2(tuning.sight_range, -tuning.sight_height)))
	assert_false(brain.sees(Vector2(tuning.sight_range + 1.0, 0)))
	assert_false(brain.sees(Vector2(-50, -tuning.sight_height - 1.0)))
	assert_false(brain.sees(Vector2.INF))


func test_chases_a_seen_player_who_is_out_of_reach() -> void:
	assert_eq(brain.move_speed(Vector2(-150, 0), 0.0), -tuning.chase_speed)
	assert_eq(brain.move_speed(Vector2(150, 0), 0.0), tuning.chase_speed)


func test_chases_even_far_from_home() -> void:
	assert_eq(brain.move_speed(Vector2(150, 0), 500.0), tuning.chase_speed)


func test_ignores_player_far_above_and_keeps_patrolling() -> void:
	assert_eq(absf(brain.move_speed(Vector2(-150, -300), 0.0)), tuning.patrol_speed)


func test_stops_chasing_once_within_attack_range() -> void:
	assert_eq(brain.move_speed(Vector2(-40, -80), 0.0), 0.0, "close enough sideways, even if out of vertical reach")


func test_stands_still_while_winding_up_and_attacking() -> void:
	brain.tick(DT, NEAR)
	assert_eq(brain.move_speed(Vector2(-150, 0), 0.0), 0.0)
	_run(tuning.windup_time + DT * 2, NEAR)
	assert_true(brain.is_attacking())
	assert_eq(brain.move_speed(Vector2(-150, 0), 0.0), 0.0)


func test_melee_enemy_rests_while_recovering() -> void:
	_run(tuning.windup_time + tuning.active_time + DT * 3, NEAR)
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	assert_eq(brain.move_speed(NEAR, 0.0), 0.0)


func test_ranged_enemy_backs_away_from_a_close_player_while_recovering() -> void:
	tuning.keep_away = 140.0
	_run(tuning.windup_time + tuning.active_time + DT * 3, NEAR)
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	assert_eq(brain.move_speed(NEAR, 0.0), tuning.chase_speed, "player on the left, so back away right")


func test_ranged_enemy_holds_ground_when_player_keeps_distance() -> void:
	tuning.keep_away = 140.0
	_run(tuning.windup_time + tuning.active_time + DT * 3, NEAR)
	assert_eq(brain.move_speed(Vector2(-200, 0), 0.0), 0.0)


func test_faces_the_way_it_patrols() -> void:
	assert_eq(brain.facing(Vector2.INF, -1.0, 50.0), 1.0)
	assert_eq(brain.facing(Vector2.INF, 1.0, -50.0), -1.0)


func test_faces_a_seen_player_over_its_walking_direction() -> void:
	assert_eq(brain.facing(Vector2(100, 0), -1.0, -50.0), 1.0)


func test_patrols_around_the_spot_where_it_lost_the_player() -> void:
	assert_eq(brain.move_speed(Vector2(-150, 0), 500.0), -tuning.chase_speed, "chasing")
	brain.move_speed(Vector2.INF, 300.0)  # lost sight at x=300
	assert_eq(brain.home_x, 300.0)
	assert_lt(brain.move_speed(Vector2.INF, 300.0 + tuning.patrol_distance), 0.0, "turns at the new beat's right end")
	assert_gt(brain.move_speed(Vector2.INF, 300.0 - tuning.patrol_distance), 0.0, "turns at the new beat's left end")


func test_keeps_its_post_if_it_never_saw_the_player() -> void:
	brain.home_x = 100.0
	brain.move_speed(Vector2.INF, 130.0)
	brain.move_speed(Vector2.INF, 90.0)
	assert_eq(brain.home_x, 100.0)


func test_updates_its_post_each_time_it_loses_the_player() -> void:
	brain.move_speed(Vector2(-150, 0), 500.0)
	brain.move_speed(Vector2.INF, 400.0)
	brain.move_speed(Vector2(200, 0), 400.0)
	brain.move_speed(Vector2.INF, 450.0)
	assert_eq(brain.home_x, 450.0)


# --- awareness: an unaware enemy notices Hopmaru only in front, on its eye line; aware, it tracks him all around ---

func test_starts_unaware() -> void:
	assert_false(brain.aware)


func test_notices_hopmaru_in_front_on_its_eye_line() -> void:
	assert_eq(brain.observe(Vector2(-150, 0), -1.0), Vector2(-150, 0), "seen to the left while facing left")
	assert_true(brain.aware)


func test_does_not_notice_hopmaru_behind_it() -> void:
	assert_eq(brain.observe(Vector2(60, 0), -1.0), Vector2.INF)
	assert_false(brain.aware)


func test_does_not_notice_hopmaru_above_its_eye_line() -> void:
	assert_eq(brain.observe(Vector2(-60, -tuning.eye_line - 1.0), -1.0), Vector2.INF)
	assert_false(brain.aware)


func test_does_not_notice_hopmaru_beyond_its_sight() -> void:
	assert_eq(brain.observe(Vector2(-tuning.sight_range - 1.0, 0), -1.0), Vector2.INF)
	assert_false(brain.aware)


func test_never_notices_what_it_cannot_see() -> void:
	assert_eq(brain.observe(Vector2.INF, -1.0), Vector2.INF)
	assert_false(brain.aware)


func test_once_aware_it_tracks_hopmaru_behind_and_above() -> void:
	brain.observe(Vector2(-150, 0), -1.0)
	assert_eq(brain.observe(Vector2(40, 0), -1.0), Vector2(40, 0), "behind it")
	assert_eq(brain.observe(Vector2(-20, -100), -1.0), Vector2(-20, -100), "jumping over it")
	assert_true(brain.aware)


func test_losing_hopmaru_makes_it_unaware_again() -> void:
	brain.observe(Vector2(-150, 0), -1.0)
	assert_eq(brain.observe(Vector2.INF, -1.0), Vector2.INF, "he left its platform or went behind cover")
	assert_false(brain.aware)
	assert_eq(brain.observe(Vector2(60, 0), -1.0), Vector2.INF, "and behind it he is unseen again")


func test_hopmaru_out_of_its_sight_range_makes_it_unaware() -> void:
	brain.observe(Vector2(-150, 0), -1.0)
	brain.observe(Vector2(-tuning.sight_range - 10.0, 0), -1.0)
	assert_false(brain.aware)


func test_a_hit_alerts_it() -> void:
	brain.alert()
	assert_true(brain.aware)
	assert_eq(brain.observe(Vector2(40, 0), -1.0), Vector2(40, 0), "now it tracks him even behind it")


func test_time_left_counts_down_the_wind_up() -> void:
	assert_eq(brain.time_left(), 0.0, "idle has no clock")
	brain.tick(DT, NEAR)
	assert_eq(brain.time_left(), tuning.windup_time, "a fresh wind-up starts from its full time")
	_run(0.2, NEAR)
	assert_almost_eq(brain.time_left(), tuning.windup_time - 0.2, DT)
