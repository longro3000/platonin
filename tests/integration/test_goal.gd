# ABOUTME: Integration tests for the Goal: its torii gate art placement and who can trigger it.
# ABOUTME: The gate must stand on the same ground line as the goal's trigger area.
extends GutTest

const GoalScene := preload("res://scenes/goal.tscn")
const PlayerScene := preload("res://scenes/player.tscn")

var goal: Goal


func before_each() -> void:
	goal = GoalScene.instantiate()
	goal.position = Vector2(500, 300)
	add_child_autofree(goal)
	watch_signals(goal)


func _trigger_rect() -> Rect2:
	var shape: RectangleShape2D = goal.get_node("CollisionShape2D").shape
	return Rect2(-shape.size / 2.0, shape.size)


func test_torii_stands_on_trigger_bottom() -> void:
	var torii: Sprite2D = goal.get_node("Torii")
	var torii_rect := torii.get_rect()
	var bottom := torii.position.y + torii_rect.end.y * torii.scale.y
	assert_almost_eq(bottom, _trigger_rect().end.y, 0.01)


func test_torii_is_centered_on_trigger() -> void:
	var torii: Sprite2D = goal.get_node("Torii")
	assert_eq(torii.position.x, 0.0)
	assert_true(torii.centered)


func test_player_entering_emits_reached() -> void:
	var player: Player = PlayerScene.instantiate()
	player.position = goal.position
	add_child_autofree(player)
	await wait_physics_frames(3)
	assert_signal_emitted(goal, "reached")


func test_non_player_body_does_not_trigger() -> void:
	var crate := CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	crate.add_child(shape)
	crate.position = goal.position
	add_child_autofree(crate)
	await wait_physics_frames(3)
	assert_signal_not_emitted(goal, "reached")
