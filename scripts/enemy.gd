# ABOUTME: An enemy (samurai or archer) that patrols, closes in on the player, telegraphs, then slashes or shoots.
# ABOUTME: Its solid Body blocks the player and touching it hurts; it never walks off ledges; fades out when defeated.
class_name Enemy
extends Area2D

signal defeated

const ArrowScene := preload("res://scenes/arrow.tscn")
## Where an arrow appears, relative to the enemy when facing right.
const PROJECTILE_OFFSET := Vector2(20, -2)
const HURT_POSE_TIME := 0.15
const DEFEAT_FADE_TIME := 0.6
## How far below its feet an enemy looks for ground before stepping forward.
const LEDGE_PROBE_DEPTH := 6.0
## How far beyond its front edge an enemy looks for a wall.
const WALL_PROBE_REACH := 2.0

@export var tuning: EnemyTuning

var health: Health
var brain: EnemyBrain

var _facing: float = -1.0
var _hurt_timer: float = 0.0
## Horizontal speed this frame (pixels per second, negative = left).
var _move_x: float = 0.0
## The x position the enemy patrols around and returns to.
var _home_x: float = 0.0
## Targets already struck by the current melee swing.
var _swing_hits: Array[Area2D] = []

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _alert: Sprite2D = $Alert
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _hitbox: Area2D = get_node_or_null("AttackPivot/AttackHitbox")
@onready var _slash_arc: AnimatedSprite2D = get_node_or_null("AttackPivot/SlashArc")
@onready var _contact: Area2D = $ContactHitbox
@onready var _half_size: Vector2 = ($CollisionShape2D.shape as RectangleShape2D).size / 2.0


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = Combat.HITTABLE_LAYER
	collision_mask = 0
	health = Health.new(tuning.max_hp)
	brain = EnemyBrain.new(tuning)
	_home_x = global_position.x
	if _hitbox:
		_hitbox.area_entered.connect(_on_hitbox_area_entered)
	if _slash_arc:
		_slash_arc.animation_finished.connect(_slash_arc.hide)


func _physics_process(delta: float) -> void:
	if health.is_dead():
		return
	var to_player := _vector_to_player()
	_facing = brain.facing(to_player, _facing, _move_x)
	_sprite.flip_h = _facing < 0.0
	_attack_pivot.scale.x = _facing
	if brain.tick(delta, to_player) == &"strike":
		_strike()
	_move_x = _walk(delta, to_player)
	if _hitbox and _hitbox.monitoring != brain.is_attacking():
		_hitbox.set_deferred("monitoring", brain.is_attacking())
	_alert.visible = brain.state == EnemyBrain.State.WINDUP
	_hurt_on_contact()
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	_sprite.play(_pick_pose())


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


## Touching a living enemy hurts, pushing the player away. Checked every frame (not just on entry), so a player
## still inside the enemy when their invulnerability ends is hurt again; Health ignores hits during i-frames.
func _hurt_on_contact() -> void:
	if tuning.contact_damage <= 0:
		return
	for area in _contact.get_overlapping_areas():
		if area.has_method("take_hit"):
			area.take_hit(tuning.contact_damage, Combat.away_from(global_position.x, area.global_position.x, -_facing))


func _on_hitbox_area_entered(area: Area2D) -> void:
	if area in _swing_hits or not area.has_method("take_hit"):
		return
	_swing_hits.append(area)
	area.take_hit(tuning.damage, _facing)


func _defeat(from_direction: float) -> void:
	set_deferred("monitorable", false)
	$Body/CollisionShape2D.set_deferred("disabled", true)
	_contact.set_deferred("monitoring", false)
	if _hitbox:
		_hitbox.set_deferred("monitoring", false)
	_alert.hide()
	_sprite.play(&"hurt")
	HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.6, 0.4), 24)
	defeated.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, DEFEAT_FADE_TIME)
	tween.tween_callback(queue_free)


## Moves as the brain asks unless a ledge or wall is in the way. Returns the speed actually used.
func _walk(delta: float, to_player: Vector2) -> float:
	var speed := brain.move_speed(to_player, global_position.x - _home_x)
	if speed == 0.0:
		return 0.0
	var dir := signf(speed)
	if _path_blocked(dir):
		brain.patrol_blocked(dir)
		return 0.0
	global_position.x += speed * delta
	return speed


## True when there is no ground just ahead of the enemy's front edge, or a wall right in front of it.
## A solid player counts as a wall; one passing through enemies after a hit does not.
func _path_blocked(dir: float) -> bool:
	var front := global_position + Vector2(dir * _half_size.x, 0.0)
	var below := front + Vector2(0.0, _half_size.y + LEDGE_PROBE_DEPTH)
	if not _ray_hits(front, below, false):
		return true
	return _ray_hits(global_position, front + Vector2(dir * WALL_PROBE_REACH, 0.0), true)


## Casts a ray against the world layer, which the player's body shares. The player is ignored unless
## include_solid_player is set and the player is currently solid to enemies.
func _ray_hits(from: Vector2, to: Vector2, include_solid_player: bool) -> bool:
	var exclude: Array[RID] = []
	for body in get_tree().get_nodes_in_group("player"):
		var player := body as Player
		if not include_solid_player or player.passes_through_enemies():
			exclude.append(player.get_rid())
	var query := PhysicsRayQueryParameters2D.create(from, to, Combat.WORLD_LAYER, exclude)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _pick_pose() -> StringName:
	if _hurt_timer > 0.0:
		return &"hurt"
	var pose := brain.pose()
	return &"walk" if pose == &"idle" and _move_x != 0.0 else pose


func _vector_to_player() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return Vector2.INF
	return player.global_position - global_position
