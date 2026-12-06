# ABOUTME: An enemy (samurai or archer) that patrols, notices the player only ahead of it, closes in, then strikes.
# ABOUTME: Melee hits while it's unaware are double-damage sneak attacks; it keeps to ledges and rides platforms.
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
## Pixels per second an enemy slides when shoved (by a spear charge).
const SHOVE_SPEED := 400.0
## A melee hit on an enemy that hasn't noticed Hopmaru (a sneak attack) does this many times the damage.
const SNEAK_ATTACK_MULTIPLIER := 2
const SNEAK_SPARKS := 22
const SNEAK_SHAKE := 0.45

@export var tuning: EnemyTuning

var health: Health
var brain: EnemyBrain

var _facing: float = -1.0
var _hurt_timer: float = 0.0
## Horizontal speed this frame (pixels per second, negative = left).
var _move_x: float = 0.0
## The platform this enemy walks on, found by looking straight down on its first frame.
var _platform: Node = null
## Where that platform was last frame, so a moving one carries the enemy (and its patrol home) along.
var _platform_was: Vector2
## Targets already struck by the current melee swing.
var _swing_hits: Array[Area2D] = []
## Pixels of shove left to slide, and which way.
var _shove_left: float = 0.0
var _shove_dir: float = 0.0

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
	brain.home_x = global_position.x
	if _hitbox:
		_hitbox.area_entered.connect(_on_hitbox_area_entered)
	if _slash_arc:
		_slash_arc.animation_finished.connect(_slash_arc.hide)


func _physics_process(delta: float) -> void:
	_ride_platform()
	if health.is_dead():
		return
	var to_player := _vector_to_player()
	_facing = brain.facing(to_player, _facing, _move_x)
	_sprite.flip_h = _facing < 0.0
	_attack_pivot.scale.x = _facing
	if brain.tick(delta, to_player) == &"strike":
		_strike()
	_move_x = _slide(delta) if _shove_left > 0.0 else _walk(delta, to_player)
	if _hitbox and _hitbox.monitoring != brain.is_attacking():
		_hitbox.set_deferred("monitoring", brain.is_attacking())
	_alert.visible = brain.state == EnemyBrain.State.WINDUP
	_hurt_on_contact()
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	_sprite.play(_pick_pose())


## True while it hasn't noticed Hopmaru (see EnemyBrain.observe): his melee hits land as sneak attacks.
func is_unaware() -> bool:
	return not brain.aware


## Hopmaru's melee attacks strike here (Combat.melee_hit). On an unaware enemy they are sneak attacks for double
## damage; any hit it survives makes it aware of him.
func take_melee_hit(damage: int, from_direction: float = 0.0) -> void:
	if is_unaware():
		take_hit(damage * SNEAK_ATTACK_MULTIPLIER, from_direction, true)
	else:
		take_hit(damage, from_direction)


func take_hit(damage: int, from_direction: float = 0.0, sneak: bool = false) -> void:
	if not health.apply_damage(damage):
		return
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position, damage, HitEffects.ENEMY_HURT_COLOR, sneak)
	if sneak:
		HitEffects.sparks(get_parent(), global_position, from_direction, HitEffects.SNEAK_COLOR, SNEAK_SPARKS)
	else:
		HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.9, 0.6))
	HitEffects.shake(get_tree(), SNEAK_SHAKE if sneak else 0.2)
	if health.is_dead():
		_defeat(from_direction)
		return
	_notice_hit(from_direction)
	brain.interrupt()
	_hurt_timer = HURT_POSE_TIME


## A hit it survives makes it aware of Hopmaru and turns it toward where the hit came from.
func _notice_hit(from_direction: float) -> void:
	brain.alert()
	if from_direction != 0.0:
		_facing = -signf(from_direction)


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
	var body_shape := get_node_or_null("Body/CollisionShape2D")
	if body_shape:
		body_shape.set_deferred("disabled", true)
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


## Moves the enemy by however far its platform moved since last frame (nothing, for still ground).
func _ride_platform() -> void:
	if _platform == null:
		_platform = _ray_collider(global_position, global_position + Vector2(0.0, _half_size.y + LEDGE_PROBE_DEPTH), false)
		if _platform:
			_platform_was = _platform_spot()
		return
	if not is_instance_valid(_platform):
		return
	var spot := _platform_spot()
	var moved := spot - _platform_was
	_platform_was = spot
	global_position += moved
	brain.home_x += moved.x


func _platform_spot() -> Vector2:
	return _platform.target_position() if _platform is Platform else (_platform as Node2D).global_position


## Slides it distance pixels the way direction points, stopping at a ledge or wall like its own walking does.
func shove(direction: float, distance: float) -> void:
	if health.is_dead():
		return
	_shove_dir = signf(direction)
	_shove_left = distance


func _slide(delta: float) -> float:
	if _path_blocked(_shove_dir):
		_shove_left = 0.0
		return 0.0
	var step := minf(_shove_left, SHOVE_SPEED * delta)
	global_position.x += _shove_dir * step
	_shove_left -= step
	return 0.0


## Moves as the brain asks unless a ledge or wall is in the way. Returns the speed actually used.
func _walk(delta: float, to_player: Vector2) -> float:
	var speed := brain.move_speed(to_player, global_position.x)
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
	return _ray_collider(from, to, include_solid_player) != null


## Same as _ray_hits, but returns the first node hit (or null).
func _ray_collider(from: Vector2, to: Vector2, include_solid_player: bool) -> Node:
	var exclude: Array[RID] = []
	for body in get_tree().get_nodes_in_group("player"):
		var player := body as Player
		if not include_solid_player or player.passes_through_enemies():
			exclude.append(player.get_rid())
	var query := PhysicsRayQueryParameters2D.create(from, to, Combat.WORLD_LAYER, exclude)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.collider as Node if not hit.is_empty() else null


func _pick_pose() -> StringName:
	if _hurt_timer > 0.0:
		return &"hurt"
	var pose := brain.pose()
	return &"walk" if pose == &"idle" and _move_x != 0.0 else pose


## The player's offset from this enemy, or Vector2.INF when the enemy doesn't know where they are: out of view, or
## not yet noticed (an unaware enemy notices only what is ahead of it, see EnemyBrain.observe).
func _vector_to_player() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not _can_see(player):
		return brain.observe(Vector2.INF, _facing)
	return brain.observe(player.global_position - global_position, _facing)


## Enemies spot the player only on their own platform, with no solid object (wall, block) in between.
## Other enemies never block the view: their bodies are not on the world layer.
func _can_see(player: Player) -> bool:
	if _platform == null or player.standing_on() != _platform:
		return false
	return not _ray_hits(global_position, player.global_position, false)
