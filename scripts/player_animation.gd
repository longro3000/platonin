# ABOUTME: Rules that map the player's movement state to an animation name and facing direction.
# ABOUTME: Pure functions so they can be unit tested without a scene.
class_name PlayerAnimation
extends RefCounted

## Horizontal speed below which the player counts as standing still.
const RUN_THRESHOLD := 10.0


## attack_pose (e.g. &"slash" or &"throw") wins over movement when it is not empty; then a dash, then a wall slide.
static func pick(velocity: Vector2, on_floor: bool, attack_pose: StringName = &"", dashing: bool = false,
		wall_sliding: bool = false) -> StringName:
	if attack_pose != &"":
		return attack_pose
	if dashing:
		return &"dash"
	if wall_sliding:
		return &"wall_slide"
	if not on_floor:
		return &"jump" if velocity.y < 0.0 else &"fall"
	if absf(velocity.x) > RUN_THRESHOLD:
		return &"run"
	return &"idle"


static func faces_left(input_dir: float, was_facing_left: bool) -> bool:
	if input_dir < 0.0:
		return true
	if input_dir > 0.0:
		return false
	return was_facing_left
