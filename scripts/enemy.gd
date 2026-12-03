# ABOUTME: A stationary enemy (samurai or archer) that faces the player, telegraphs, then slashes or shoots.
# ABOUTME: Lives on the hittable layer so the player's katana and shuriken can hurt it; fades out when defeated.
class_name Enemy
extends Area2D

signal defeated

const ArrowScene := preload("res://scenes/arrow.tscn")
## Where an arrow appears, relative to the enemy when facing right.
const PROJECTILE_OFFSET := Vector2(20, -2)
const HURT_POSE_TIME := 0.15
const DEFEAT_FADE_TIME := 0.6

@export var tuning: EnemyTuning

var health: Health
var brain: EnemyBrain

var _facing: float = -1.0
var _hurt_timer: float = 0.0
## Targets already struck by the current melee swing.
var _swing_hits: Array[Area2D] = []

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _alert: Sprite2D = $Alert
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _hitbox: Area2D = get_node_or_null("AttackPivot/AttackHitbox")
@onready var _slash_arc: AnimatedSprite2D = get_node_or_null("AttackPivot/SlashArc")


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Combat.HITTABLE_LAYER
	collision_mask = 0
	health = Health.new(tuning.max_hp)
	brain = EnemyBrain.new(tuning)
	if _hitbox:
		_hitbox.area_entered.connect(_on_hitbox_area_entered)
	if _slash_arc:
		_slash_arc.animation_finished.connect(_slash_arc.hide)


func _physics_process(delta: float) -> void:
	if health.is_dead():
		return
	var to_player := _vector_to_player()
	_facing = brain.facing(to_player, _facing)
	_sprite.flip_h = _facing < 0.0
	_attack_pivot.scale.x = _facing
	if brain.tick(delta, to_player) == &"strike":
		_strike()
	if _hitbox and _hitbox.monitoring != brain.is_attacking():
		_hitbox.set_deferred("monitoring", brain.is_attacking())
	_alert.visible = brain.state == EnemyBrain.State.WINDUP
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	_sprite.play(&"hurt" if _hurt_timer > 0.0 else brain.pose())


func take_hit(damage: int, from_direction: float = 0.0) -> void:
	if not health.apply_damage(damage):
		return
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position, damage, HitEffects.ENEMY_HURT_COLOR)
	HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.9, 0.6))
	HitEffects.shake(get_tree(), 0.2)
	if health.is_dead():
		_defeat(from_direction)
		return
	brain.interrupt()
	_hurt_timer = HURT_POSE_TIME


func _strike() -> void:
	if tuning.attack_kind == EnemyTuning.AttackKind.MELEE:
		_swing_hits.clear()
		_slash_arc.show()
		_slash_arc.play(&"swing")
	else:
		var arrow: Projectile = ArrowScene.instantiate()
		arrow.launch(_facing, tuning.projectile_speed, tuning.projectile_range, tuning.damage)
		arrow.global_position = global_position + Vector2(PROJECTILE_OFFSET.x * _facing, PROJECTILE_OFFSET.y)
		get_parent().add_child(arrow)


func _on_hitbox_area_entered(area: Area2D) -> void:
	if area in _swing_hits or not area.has_method("take_hit"):
		return
	_swing_hits.append(area)
	area.take_hit(tuning.damage, _facing)


func _defeat(from_direction: float) -> void:
	set_deferred("monitorable", false)
	if _hitbox:
		_hitbox.set_deferred("monitoring", false)
	_alert.hide()
	_sprite.play(&"hurt")
	HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.6, 0.4), 24)
	defeated.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, DEFEAT_FADE_TIME)
	tween.tween_callback(queue_free)


func _vector_to_player() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return Vector2.INF
	return player.global_position - global_position
