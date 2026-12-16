# ABOUTME: Integration tests for the route bot at an iron gate on the maze course: it waits at a closed gate only while
# ABOUTME: that gate's lever is pulled (the gate is rising), and otherwise walks on into it, so a route mistake fails.
extends GutTest

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const CourseScene := preload("res://tests/e2e/fixtures/maze_course.tscn")
## The middle band's floor top on the maze course (row 8 of the grid, 64px cells).
const MIDDLE_FLOOR_TOP := 8 * 64.0

var level: Level
var bot: RouteBot


func before_each() -> void:
	Progress.clear()
	level = CourseScene.instantiate()
	add_child_autofree(level)
	await wait_physics_frames(2)


func after_each() -> void:
	for action in [&"move_left", &"move_right", &"slash", &"jump"]:
		Input.action_release(action)
	Progress.clear()


## Stands Hopmaru just right of Gate1 (in the middle band), facing it the way the route sets off: left.
func _stand_before_gate_one() -> IronGate:
	var gate: IronGate = level.get_node("Gate1")
	level.player.global_position = Vector2(gate.world_rect().end.x + 20.0, MIDDLE_FLOOR_TOP - 16.0)
	bot = RouteBot.new(level)
	return gate


func test_at_a_closed_gate_whose_lever_is_unpulled_it_walks_on() -> void:
	var gate := _stand_before_gate_one()
	assert_false((level.get_node("Lever1") as Lever).is_pulled())
	assert_false(gate.is_open())
	assert_false(bot._wait_at_closed_gate(), "nothing will open the gate, so the bot does not stand and wait")


func test_at_a_closed_gate_whose_lever_is_pulled_it_waits_for_it_to_rise() -> void:
	var gate := _stand_before_gate_one()
	(level.get_node("Lever1") as Lever).take_strike(2, 1.0, &"slash")
	assert_false(gate.is_open(), "the gate is still rising")
	assert_true(bot._wait_at_closed_gate(), "the bot waits while its gate rises")
