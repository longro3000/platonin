# ABOUTME: Hopmaru the player: reads input actions, moves via PlatformerMotion, and fights via CombatState.
# ABOUTME: Movement and combat feel come from the MovementTuning and CombatTuning resources assigned in the scene.
class_name Player
extends CharacterBody2D

const ShurikenScene := preload("res://scenes/shuriken.tscn")
## Where a thrown shuriken appears, relative to the player when facing right.
const THROW_OFFSET := Vector2(20, -2)

@export var tuning: MovementTuning
@export var combat: CombatTuning

var _motion: PlatformerMotion
var _combat: CombatState
var _facing_left: bool = false
## Targets already struck by the current katana swing, so each is hit once per swing.
var _slash_hits: Array[Area2D] = []

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _katana: Area2D = $AttackPivot/KatanaHitbox
@onready var _slash_arc: AnimatedSprite2D = $AttackPivot/SlashArc


func _ready() -> void:
	_motion = PlatformerMotion.new(tuning)
	_combat = CombatState.new(combat)
	_katana.area_entered.connect(_on_katana_area_entered)
	_slash_arc.animation_finished.connect(_slash_arc.hide)


func _physics_process(delta: float) -> void:
	var input_dir := Input.get_axis("move_left", "move_right")
	velocity = _motion.step(
		velocity,
		input_dir,
		Input.is_action_just_pressed("jump"),
		Input.is_action_pressed("jump"),
		is_on_floor(),
		delta
	)
	move_and_slide()
	_facing_left = PlayerAnimation.faces_left(input_dir, _facing_left)
	_update_combat(delta)
	_update_sprite()


func respawn_at(spawn_position: Vector2) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO


## 1.0 when facing right, -1.0 when facing left.
func facing() -> float:
	return -1.0 if _facing_left else 1.0


func _update_combat(delta: float) -> void:
	_combat.tick(delta)
	_attack_pivot.scale.x = facing()
	if Input.is_action_just_pressed("slash") and _combat.try_slash():
		_start_slash()
	if Input.is_action_just_pressed("throw") and _combat.try_throw():
		_throw_shuriken()
	if _katana.monitoring != _combat.is_slashing():
		_katana.set_deferred("monitoring", _combat.is_slashing())


func _start_slash() -> void:
	_slash_hits.clear()
	_slash_arc.show()
	_slash_arc.play(&"swing")


func _throw_shuriken() -> void:
	var star: Shuriken = ShurikenScene.instantiate()
	star.setup(facing(), combat)
	star.global_position = global_position + Vector2(THROW_OFFSET.x * facing(), THROW_OFFSET.y)
	get_parent().add_child(star)


func _on_katana_area_entered(area: Area2D) -> void:
	if area in _slash_hits or not area.has_method("take_hit"):
		return
	_slash_hits.append(area)
	area.take_hit(combat.slash_damage)


func _update_sprite() -> void:
	_sprite.flip_h = _facing_left
	_sprite.play(PlayerAnimation.pick(velocity, is_on_floor(), _combat.attack_pose()))
