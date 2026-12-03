# ABOUTME: A thrown shuriken: flies in a straight horizontal line, spinning, until it hits something or runs out of range.
# ABOUTME: Damages the first target it touches; stops on walls and platforms; passes through the player.
class_name Shuriken
extends Area2D

var direction: float = 1.0
var speed: float = 700.0
var max_distance: float = 256.0
var damage: int = 1
## Distance flown so far.
var traveled: float = 0.0

var _spent: bool = false


func setup(throw_direction: float, tuning: CombatTuning) -> void:
	direction = signf(throw_direction)
	speed = tuning.shuriken_speed
	max_distance = tuning.shuriken_range
	damage = tuning.shuriken_damage


func _ready() -> void:
	add_to_group("shurikens")
	collision_layer = 0
	collision_mask = Combat.WORLD_LAYER | Combat.HITTABLE_LAYER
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
	if body is Player:
		return
	_finish()


func _on_area_entered(area: Area2D) -> void:
	if _spent or not area.has_method("take_hit"):
		return
	area.take_hit(damage)
	_finish()


func _finish() -> void:
	_spent = true
	remove_from_group("shurikens")
	queue_free()
