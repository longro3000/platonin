# ABOUTME: A straw training dummy that takes katana and shuriken hits, flashes, and breaks when out of health.
# ABOUTME: An Area2D on the hittable layer, so attacks find it but it never blocks the player.
class_name TrainingDummy
extends Area2D

signal hit(damage: int)
signal destroyed

@export var max_hp: int = 3

var hp: int
var hits_taken: int = 0

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	hp = max_hp
	add_to_group("dummies")
	collision_layer = Combat.HITTABLE_LAYER
	collision_mask = 0
	_sprite.animation_finished.connect(_on_animation_finished)


func take_hit(damage: int, from_direction: float = 0.0) -> void:
	if is_destroyed():
		return
	hp = maxi(hp - damage, 0)
	hits_taken += 1
	hit.emit(damage)
	HitEffects.damage_number(get_parent(), global_position, damage, HitEffects.ENEMY_HURT_COLOR)
	HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.85, 0.45))
	if is_destroyed():
		_sprite.play(&"broken")
		set_deferred("monitorable", false)
		destroyed.emit()
	else:
		_sprite.play(&"hit")


func is_destroyed() -> bool:
	return hp <= 0


func _on_animation_finished() -> void:
	if _sprite.animation == &"hit" and not is_destroyed():
		_sprite.play(&"idle")
