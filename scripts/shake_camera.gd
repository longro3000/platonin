# ABOUTME: Camera2D with trauma-based screen shake that settles back to rest.
# ABOUTME: Joins the camera_shake group so HitEffects.shake can reach it from anywhere.
class_name ShakeCamera
extends Camera2D

## Largest offset in pixels at full trauma.
@export var max_offset: float = 10.0
## Trauma lost per second.
@export var decay: float = 2.5

var _trauma: float = 0.0


func _ready() -> void:
	add_to_group("camera_shake")


func shake(strength: float) -> void:
	_trauma = minf(_trauma + strength, 1.0)


func _process(delta: float) -> void:
	if _trauma <= 0.0:
		offset = Vector2.ZERO
		return
	_trauma = maxf(_trauma - decay * delta, 0.0)
	var amount := _trauma * _trauma * max_offset
	offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
