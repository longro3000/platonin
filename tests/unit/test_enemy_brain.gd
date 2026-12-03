# ABOUTME: Unit tests for EnemyBrain, the attack cycle shared by samurai and archers.
# ABOUTME: Covers range checks, telegraphed wind-up, strike timing, cooldown, stagger and facing.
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


func test_turns_to_face_player_when_idle() -> void:
	assert_eq(brain.facing(Vector2(-100, 0), 1.0), -1.0)
	assert_eq(brain.facing(Vector2(100, 0), -1.0), 1.0)


func test_keeps_facing_when_player_out_of_sight() -> void:
	assert_eq(brain.facing(Vector2(5000, 0), -1.0), -1.0)
	assert_eq(brain.facing(Vector2.INF, -1.0), -1.0)


func test_commits_to_facing_during_windup() -> void:
	brain.tick(DT, NEAR)
	assert_eq(brain.facing(Vector2(100, 0), -1.0), -1.0, "cannot turn mid-attack")
