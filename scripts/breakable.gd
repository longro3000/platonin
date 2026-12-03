# ABOUTME: A solid prop (crate) that the player's katana and shuriken can smash: it cracks when damaged, then bursts
# ABOUTME: into splinters, stops blocking movement and sight, and is removed. Hits arrive through its Hurtbox child.
class_name Breakable
extends StaticBody2D

signal broken

const SPLINTER_COLOR := Color(0.76, 0.57, 0.35)
const BREAK_FADE_TIME := 0.2

@export var max_hp: int = 3
@export var intact_texture: Texture2D
@export var cracked_texture: Texture2D

var health: Health

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	health = Health.new(max_hp)
	_sprite.texture = intact_texture


func is_broken() -> bool:
	return health.is_dead()


func take_hit(damage: int, from_direction: float = 0.0) -> void:
	if is_broken() or not health.apply_damage(damage):
		return
	HitEffects.flash(_sprite)
	HitEffects.sparks(get_parent(), _sprite.global_position, from_direction, SPLINTER_COLOR)
	if is_broken():
		_smash(from_direction)
	else:
		_sprite.texture = cracked_texture


func _smash(from_direction: float) -> void:
	remove_from_group("cover")
	$CollisionShape2D.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitorable", false)
	HitEffects.sparks(get_parent(), _sprite.global_position, from_direction, SPLINTER_COLOR, 24)
	HitEffects.shake(get_tree(), 0.2)
	broken.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, BREAK_FADE_TIME)
	tween.tween_callback(queue_free)
