# ABOUTME: Hopmaru the player: reads input actions, moves via PlatformerMotion, fights via CombatState, and takes hits.
# ABOUTME: Movement and combat feel come from the MovementTuning and CombatTuning resources assigned in the scene.
class_name Player
extends CharacterBody2D

signal health_changed(hp: int, max_hp: int)
signal died

const ShurikenScene := preload("res://scenes/shuriken.tscn")
## Where a thrown shuriken appears, relative to the player when facing right.
const THROW_OFFSET := Vector2(20, -2)
## Seconds per on/off step of the invulnerability blink.
const BLINK_STEP := 0.08

@export var tuning: MovementTuning
@export var combat: CombatTuning

var health: Health

var _motion: PlatformerMotion
var _combat: CombatState
var _facing_left: bool = false
var _hurt_timer: float = 0.0
## Targets already struck by the current katana swing, so each is hit once per swing.
var _slash_hits: Array[Area2D] = []

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _katana: Area2D = $AttackPivot/KatanaHitbox
@onready var _slash_arc: AnimatedSprite2D = $AttackPivot/SlashArc


func _ready() -> void:
	add_to_group("player")
	_motion = PlatformerMotion.new(tuning)
	_combat = CombatState.new(combat)
	health = Health.new(combat.player_max_hp, combat.invulnerable_time)
	_katana.area_entered.connect(_on_katana_area_entered)
	_slash_arc.animation_finished.connect(_slash_arc.hide)


func _physics_process(delta: float) -> void:
	health.tick(delta)
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	var stunned := _hurt_timer > 0.0

	var input_dir := 0.0 if stunned else Input.get_axis("move_left", "move_right")
	velocity = _motion.step(
		velocity,
		input_dir,
		not stunned and Input.is_action_just_pressed("jump"),
		not stunned and Input.is_action_pressed("jump"),
		is_on_floor(),
		delta
	)
	move_and_slide()
	_facing_left = PlayerAnimation.faces_left(input_dir, _facing_left)
	_update_combat(delta, stunned)
	_update_sprite()


func respawn_at(spawn_position: Vector2) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO


## Restores full health after a death.
func revive() -> void:
	health.reset()
	_hurt_timer = 0.0
	health_changed.emit(health.hp, health.max_hp)


## 1.0 when facing right, -1.0 when facing left.
func facing() -> float:
	return -1.0 if _facing_left else 1.0


## Called by the Hurtbox when an enemy attack lands. from_direction is the way the hit travels.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	if not health.apply_damage(damage):
		return
	var push := from_direction if from_direction != 0.0 else -facing()
	velocity = Vector2(push * combat.knockback.x, combat.knockback.y)
	_hurt_timer = combat.hurt_stun_time
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position, damage, HitEffects.PLAYER_HURT_COLOR)
	HitEffects.sparks(get_parent(), global_position, push, Color(1, 0.4, 0.4))
	HitEffects.shake(get_tree(), 0.6)
	health_changed.emit(health.hp, health.max_hp)
	if health.is_dead():
		died.emit()


func _update_combat(delta: float, stunned: bool) -> void:
	_combat.tick(delta)
	_attack_pivot.scale.x = facing()
	if not stunned and Input.is_action_just_pressed("slash") and _combat.try_slash():
		_start_slash()
	if not stunned and Input.is_action_just_pressed("throw") and _combat.try_throw():
		_throw_shuriken()
	if _katana.monitoring != _combat.is_slashing():
		_katana.set_deferred("monitoring", _combat.is_slashing())


func _start_slash() -> void:
	_slash_hits.clear()
	_slash_arc.show()
	_slash_arc.play(&"swing")


func _throw_shuriken() -> void:
	var star: Projectile = ShurikenScene.instantiate()
	star.launch(facing(), combat.shuriken_speed, combat.shuriken_range, combat.shuriken_damage)
	star.global_position = global_position + Vector2(THROW_OFFSET.x * facing(), THROW_OFFSET.y)
	get_parent().add_child(star)


func _on_katana_area_entered(area: Area2D) -> void:
	if area in _slash_hits or not area.has_method("take_hit"):
		return
	_slash_hits.append(area)
	area.take_hit(combat.slash_damage, facing())


func _update_sprite() -> void:
	_sprite.flip_h = _facing_left
	var pose := &"hurt" if _hurt_timer > 0.0 else _combat.attack_pose()
	_sprite.play(PlayerAnimation.pick(velocity, is_on_floor(), pose))
	var blink_off := health.is_invulnerable() and int(Time.get_ticks_msec() / (BLINK_STEP * 1000.0)) % 2 == 0
	_sprite.modulate.a = 0.35 if blink_off else 1.0
