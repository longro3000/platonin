# ABOUTME: Chapter 1's boss, the Gate Warden: runs WardenBrain, moves with real physics, and switches its hitboxes on and
# ABOUTME: off with each move (contact, charge, sweep, landing); the slam rolls shockwaves. A BossArena starts the fight.
class_name GateWarden
extends Boss

const ShockwaveScene := preload("res://scenes/shockwave.tscn")
## Half his body's height: his origin sits this far above the floor.
const HALF_HEIGHT := 44.0
## Seconds the landing hitbox stays live after a slam lands.
const LANDING_HIT_TIME := 0.12
## The roar shoves Hopmaru away when he is closer than this.
const ROAR_REACH := 320.0
const PHASE_TWO_TINT := Color(1.2, 0.85, 0.85)
const ARMOR_SPARK_COLOR := Color(0.6, 0.75, 1.0)

var brain: WardenBrain
## His tuning with the Warden's own moves (tuning, typed as the Warden's).
var warden_tuning: WardenTuning:
	get:
		return tuning as WardenTuning

var _arena_left: float = -INF
var _arena_right: float = INF
var _hit_wall: bool = false
## The y he stood at when a leap began; the leap is placed relative to it.
var _ground_y: float = 0.0
var _landing_hit_left: float = 0.0
var _ignores_player: bool = false

@onready var _visual: Node2D = $Visual
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _contact: Hazard = $Contact
@onready var _charge_hitbox: Hazard = $AttackPivot/ChargeHitbox
@onready var _sweep_hitbox: Hazard = $AttackPivot/SweepHitbox
@onready var _landing_hitbox: Hazard = $LandingHitbox


func _ready() -> void:
	_fit_sweep_hitbox()
	prepare(0, _arena_left, _arena_right)


## Sets how many lost runs he has to answer for and the arena walls he leaps between. Called before the fight.
func prepare(rage: int, arena_left: float, arena_right: float) -> void:
	_arena_left = arena_left
	_arena_right = arena_right
	brain = WardenBrain.new(warden_tuning, rage)
	brain.arena_left = arena_left
	brain.arena_right = arena_right
	health = Health.new(brain.max_hp())
	_update_hitboxes()


func start_fight() -> void:
	brain.start()


func facing() -> float:
	return brain.facing


## Where the current (or last) leap lands.
func leap_target_x() -> float:
	return brain.leap_target()


func is_defeated() -> bool:
	return brain.state == WardenBrain.State.DEFEATED


func _physics_process(delta: float) -> void:
	var player := _player()
	var player_x := player.global_position.x if player else global_position.x
	if player and not _ignores_player:
		# Hopmaru's body shares the world's collision layer; the boss walks through him (touching him only hurts).
		add_collision_exception_with(player)
		_ignores_player = true
	for event in brain.tick(delta, global_position.x, player_x, _hit_wall):
		_on_event(event, player)
	_landing_hit_left = maxf(_landing_hit_left - delta, 0.0)
	if brain.state == WardenBrain.State.LEAP:
		var leap := brain.leap_offset()
		global_position = Vector2(leap.x, _ground_y + leap.y)
		velocity = Vector2.ZERO
		_hit_wall = false
	else:
		velocity.x = brain.speed_x()
		velocity.y += get_gravity().y * delta
		move_and_slide()
		_hit_wall = is_on_wall()
	_visual.scale.x = brain.facing
	_attack_pivot.scale.x = brain.facing
	_update_hitboxes()
	_sprite.play(_pose())


## Called by his Hurtbox. from_direction is the way the hit travels; his armored front halves it.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	var scale := brain.damage_scale(from_direction)
	if scale <= 0.0:
		HitEffects.sparks(get_parent(), global_position, from_direction, ARMOR_SPARK_COLOR, 4)
		return
	var amount := ceili(damage * scale)
	if not health.apply_damage(amount):
		return
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position + Vector2(0, -HALF_HEIGHT), amount, HitEffects.ENEMY_HURT_COLOR)
	var spark_color := Color(1, 0.9, 0.6) if scale >= 1.0 else ARMOR_SPARK_COLOR
	HitEffects.sparks(get_parent(), global_position, from_direction, spark_color)
	HitEffects.shake(get_tree(), 0.25)
	health_changed.emit(health.hp, health.max_hp)
	match brain.on_hp_changed(health.hp, health.max_hp):
		&"roar":
			_start_roar()
		&"defeated":
			_update_hitboxes()
			_sprite.play(&"defeated")
			defeated.emit()


func _on_event(event: StringName, player: Player) -> void:
	match event:
		&"leap":
			_ground_y = global_position.y
		&"land":
			global_position.y = _ground_y
			_landing_hit_left = LANDING_HIT_TIME
			_send_waves()
			HitEffects.shake(get_tree(), 0.8)
		&"wave":
			_send_waves()
		&"crash", &"bounce":
			HitEffects.shake(get_tree(), 0.7)
		&"roar":
			_start_roar()


func _start_roar() -> void:
	_visual.modulate = PHASE_TWO_TINT
	HitEffects.shake(get_tree(), 1.0)
	phase_changed.emit(brain.phase)
	var player := _player()
	if player and absf(player.global_position.x - global_position.x) < ROAR_REACH:
		player.knock_back(signf(player.global_position.x - global_position.x))


func _send_waves() -> void:
	var feet := global_position + Vector2(0, HALF_HEIGHT)
	for dir in [-1.0, 1.0]:
		var wave: Shockwave = ShockwaveScene.instantiate()
		wave.launch(dir, warden_tuning.wave_speed, _arena_left, _arena_right)
		wave.damage = tuning.damage
		get_parent().add_child(wave)
		wave.global_position = feet


func _update_hitboxes() -> void:
	if not is_node_ready():
		return
	var state := brain.state
	_set_live(_contact, state in [WardenBrain.State.APPROACH, WardenBrain.State.WINDUP, WardenBrain.State.LEAP,
		WardenBrain.State.SLAM_RECOVER, WardenBrain.State.SWEEP, WardenBrain.State.RECOVER])
	_set_live(_charge_hitbox, state == WardenBrain.State.CHARGE)
	_set_live(_sweep_hitbox, state == WardenBrain.State.SWEEP)
	_set_live(_landing_hitbox, _landing_hit_left > 0.0 and state != WardenBrain.State.DEFEATED)


func _set_live(hitbox: Hazard, live: bool) -> void:
	hitbox.damage = tuning.damage
	if hitbox.monitoring != live:
		hitbox.set_deferred("monitoring", live)


## Sizes the sweep hitbox to reach sweep_reach in front of his center.
func _fit_sweep_hitbox() -> void:
	var shape_node: CollisionShape2D = _sweep_hitbox.get_node("CollisionShape2D")
	var shape := (shape_node.shape as RectangleShape2D).duplicate() as RectangleShape2D
	var near := 20.0
	shape.size.x = warden_tuning.sweep_reach - near
	shape_node.shape = shape
	shape_node.position.x = near + shape.size.x / 2.0


func _pose() -> StringName:
	match brain.state:
		WardenBrain.State.APPROACH:
			return &"walk" if brain.speed_x() != 0.0 else &"idle"
		WardenBrain.State.WINDUP:
			return [&"windup_charge", &"windup_slam", &"windup_sweep"][brain.move]
		WardenBrain.State.CHARGE:
			return &"charge"
		WardenBrain.State.STUNNED:
			return &"stunned"
		WardenBrain.State.LEAP:
			return &"leap"
		WardenBrain.State.SLAM_RECOVER:
			return &"land"
		WardenBrain.State.SWEEP:
			return &"sweep"
		WardenBrain.State.ROAR:
			return &"roar"
		WardenBrain.State.DEFEATED:
			return &"defeated"
	return &"idle"


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player
