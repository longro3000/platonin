# ABOUTME: A thrown or shot projectile (shuriken, arrow): flies in a straight horizontal line until it hits or runs out of range.
# ABOUTME: Damages the first target on its target layer; stops on walls and platforms; passes through the player body.
class_name Projectile
extends Area2D

## Group this projectile joins, so tests and effects can find it (e.g. shurikens, arrows).
@export var group_name: StringName = &"projectiles"
## Physics layers of the hurtboxes this projectile damages.
@export_flags_2d_physics var target_mask: int = Combat.HITTABLE_LAYER

var direction: float = 1.0
var speed: float = 700.0
var max_distance: float = 256.0
var damage: int = 1
## Distance flown so far.
var traveled: float = 0.0

var _spent: bool = false


func launch(launch_direction: float, launch_speed: float, launch_range: float, launch_damage: int) -> void:
	direction = signf(launch_direction)
	speed = launch_speed
	max_distance = launch_range
	damage = launch_damage


func _ready() -> void:
	add_to_group(group_name)
	collision_layer = 0
	collision_mask = Combat.WORLD_LAYER | target_mask
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	$Sprite.flip_h = direction < 0.0


func _physics_process(delta: float) -> void:
	var step := minf(speed * delta, max_distance - traveled)
	position.x += direction * step
	traveled += step
	if traveled >= max_distance:
		_finish()


func _on_body_entered(body: Node2D) -> void:
	# The player's body shares the world layer; its Hurtbox decides whether it gets hit. He is known by his group, not
	# his class: the player preloads the shuriken scene, which needs this script, so naming his class here would make a
	# preload cycle.
	if body.is_in_group("player"):
		return
	# Finish at the end of the frame, so a target hurtbox touched in the same step (e.g. a crate's)
	# still takes the hit regardless of which signal arrives first.
	_finish.call_deferred()


func _on_area_entered(area: Area2D) -> void:
	if _spent or not area.has_method("take_hit"):
		return
	area.take_hit(damage, direction)
	_finish()


func _finish() -> void:
	if _spent and is_queued_for_deletion():
		return
	_spent = true
	remove_from_group(group_name)
	queue_free()
