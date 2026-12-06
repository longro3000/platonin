# ABOUTME: Integration tests for the dash trail on the real player: dashing, and a dash jump all the way through the air,
# ABOUTME: smear two pale blur copies behind Hopmaru and drop dark shadows of his frame that stay put and fade away.
extends GutTest

const PlayerScene := preload("res://scenes/player.tscn")
const PlatformScene := preload("res://scenes/platform.tscn")
const STAND_Y := 164.0

var player: Player


func before_each() -> void:
	var platform: Platform = PlatformScene.instantiate()
	platform.size = Vector2(4000, 40)
	platform.position = Vector2(0, 200)
	add_child_autofree(platform)
	player = PlayerScene.instantiate()
	player.position = Vector2(0, STAND_Y)
	add_child_autofree(player)
	await wait_physics_frames(4)


func after_each() -> void:
	for action in ["move_left", "move_right", "dash", "jump"]:
		Input.action_release(action)
	for ghost in _shadows():
		ghost.free()


func _shadows() -> Array[Node]:
	return get_tree().get_nodes_in_group("dash_shadows")


func _tap(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_physics_frames(1)


func _blurs() -> Array[Node]:
	return player.get_node("DashTrail").find_children("Blur*", "Sprite2D", false, false)


func test_no_trail_while_just_running() -> void:
	Input.action_press("move_right")
	await wait_seconds(0.4)
	assert_eq(_shadows().size(), 0)
	for blur in _blurs():
		assert_false(blur.visible)


func test_dashing_drops_shadows_behind_him() -> void:
	await _tap(&"dash")
	await wait_physics_frames(8)
	var shadows := _shadows()
	assert_gt(shadows.size(), 2)
	for shadow: Node2D in shadows:
		assert_lt(shadow.global_position.x, player.global_position.x + 0.5, "left behind")


func test_shadows_stay_where_they_fell() -> void:
	await _tap(&"dash")
	var first: Node2D = _shadows()[0]
	var x := first.global_position.x
	await wait_physics_frames(6)
	assert_eq(first.global_position.x, x)


func test_shadows_copy_his_frame_and_facing() -> void:
	await _tap(&"move_left")
	await _tap(&"dash")
	var sprite: AnimatedSprite2D = player.get_node("Sprite")
	var shadow: Sprite2D = _shadows()[-1]
	assert_eq(shadow.texture, sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame))
	assert_true(shadow.flip_h)
	assert_eq(shadow.scale, sprite.scale)


func test_shadows_are_drawn_behind_him() -> void:
	await _tap(&"dash")
	for shadow in _shadows():
		assert_eq(shadow.get_parent(), player.get_parent())
		assert_lt(shadow.get_index(), player.get_index())


func test_shadows_fade_and_disappear() -> void:
	await _tap(&"dash")
	var first: Node2D = _shadows()[0]
	var start_alpha := first.modulate.a
	await wait_physics_frames(2)
	var middle_alpha := first.modulate.a
	await wait_physics_frames(2)
	assert_lt(first.modulate.a, start_alpha)
	assert_almost_eq(start_alpha - middle_alpha, middle_alpha - first.modulate.a, 0.02, "fades evenly")
	var trail: DashTrail = player.get_node("DashTrail")
	await wait_seconds(trail.shadow_life + 0.2)
	assert_false(is_instance_valid(first))
	assert_eq(_shadows().size(), 0)


func test_shadows_finish_fading_after_hopmaru_is_gone() -> void:
	await _tap(&"dash")
	assert_gt(_shadows().size(), 0)
	var trail_life: float = player.get_node("DashTrail").shadow_life
	player.free()
	await wait_seconds(trail_life + 0.2)
	assert_eq(_shadows().size(), 0, "every shadow faded and freed itself")


func test_blur_copies_trail_right_behind_him_only_while_dashing() -> void:
	await _tap(&"dash")
	var blurs := _blurs()
	assert_eq(blurs.size(), 2)
	for blur: Sprite2D in blurs:
		assert_true(blur.visible)
		assert_lt(blur.position.x, 0.0, "on the side he is dashing away from")
	await wait_seconds(0.4)
	for blur: Sprite2D in blurs:
		assert_false(blur.visible)


func test_trail_uses_a_silhouette_shader() -> void:
	await _tap(&"dash")
	var shadow: Sprite2D = _shadows()[0]
	assert_true(shadow.material is ShaderMaterial)
	assert_eq((shadow.material as ShaderMaterial).shader.resource_path, "res://shaders/dash_ghost.gdshader")


# --- dash jumps: the trail follows him through the air until he lands ---

## Shadows dropped from now over the given seconds (each shadow outlives a short wait, so new ones show as growth).
func _shadows_dropped_over(seconds: float) -> int:
	var before := _shadows().map(func(n: Node) -> int: return n.get_instance_id())
	await wait_seconds(seconds)
	return _shadows().filter(func(n: Node) -> bool: return n.get_instance_id() not in before).size()


func test_a_jump_then_a_quick_dash_trails_through_the_air() -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	await wait_physics_frames(1)
	await _tap(&"dash")
	await wait_seconds(0.25)
	assert_false(player.is_on_floor(), "still in the air")
	assert_false(player.is_dashing(), "no dash of its own: a dash jump")
	assert_gt(await _shadows_dropped_over(0.12), 1, "shadows keep dropping mid-air")
	for blur: Sprite2D in _blurs():
		assert_true(blur.visible)


func test_a_dash_then_a_quick_jump_trails_through_the_air() -> void:
	Input.action_press("move_right")
	await _tap(&"dash")
	Input.action_press("jump")
	await wait_seconds(0.35)
	assert_false(player.is_on_floor())
	assert_false(player.is_dashing(), "the ground dash ended at take-off")
	assert_gt(await _shadows_dropped_over(0.12), 1)
	for blur: Sprite2D in _blurs():
		assert_true(blur.visible)


func test_the_dash_jump_trail_stops_on_landing() -> void:
	Input.action_press("move_right")
	await _tap(&"dash")
	Input.action_press("jump")
	await wait_seconds(1.3)
	assert_true(player.is_on_floor())
	assert_eq(await _shadows_dropped_over(0.12), 0)
	for blur: Sprite2D in _blurs():
		assert_false(blur.visible)


func test_a_plain_jump_late_in_a_dash_leaves_no_trail_in_the_air() -> void:
	Input.action_press("move_right")
	await _tap(&"dash")
	await wait_seconds(0.17)  # past the dash jump window
	Input.action_press("jump")
	await wait_seconds(0.25)
	assert_false(player.is_on_floor())
	assert_eq(await _shadows_dropped_over(0.12), 0)
	for blur: Sprite2D in _blurs():
		assert_false(blur.visible)
