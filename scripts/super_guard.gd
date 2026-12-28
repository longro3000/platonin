# ABOUTME: Chapter 4's semi-boss, the Super Guard: runs SuperGuardBrain on the arena floor with real physics, charges into
# ABOUTME: the walls (wall_struck) and thrusts his spear; his armor (SuperGuardRules) lets only a Hook from above hurt him.
class_name SuperGuard
extends Boss

## Emitted on every charge's wall hit, with the wall he struck: -1 the left arena wall, 1 the right.
signal wall_struck(side: int)

## Half his body's height: his origin sits this far above the floor.
const HALF_HEIGHT := 48.0
## The top of his helmet (under its crest) sits this far above his origin.
const HELMET_TOP := 48.0
## The roar shoves Hopmaru away when he is closer than this.
const ROAR_REACH := 320.0
const PHASE_TWO_TINT := Color(1.2, 0.85, 0.85)
const ARMOR_SPARK_COLOR := Color(0.6, 0.75, 1.0)

var brain: SuperGuardBrain
## His tuning with the Super Guard's own moves (tuning, typed as his).
var guard_tuning: SuperGuardTuning:
	get:
		return tuning as SuperGuardTuning

var _hit_wall: bool = false
## Which wall's ledge Hopmaru stands on (-1 left, 1 right), or 0 on the floor or in the air; the arena sets it.
var _player_ledge_side: int = 0
var _ignores_player: bool = false

@onready var _visual: Node2D = $Visual
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _charge_hitbox: Hazard = $AttackPivot/ChargeHitbox
@onready var _thrust_hitbox: Hazard = $AttackPivot/ThrustHitbox
@onready var _guard_aura: GuardAura = $GuardAura


func _ready() -> void:
	_fit_thrust_hitbox()
	prepare(0, -INF, INF)


## Sets how many lost runs he has to answer for. Called before the fight; he finds the arena's walls by running into
## them.
func prepare(rage: int, _arena_left: float, _arena_right: float) -> void:
	brain = SuperGuardBrain.new(guard_tuning, rage)
	health = Health.new(brain.max_hp())
	_update_hitboxes()


func start_fight() -> void:
	brain.start()


func facing() -> float:
	return brain.facing


func is_defeated() -> bool:
	return brain.state == SuperGuardBrain.State.DEFEATED


## The global y of his helmet's top: a Hook thrown from a ledge higher than this strikes him from above.
func helmet_top() -> float:
	return global_position.y - HELMET_TOP


## Tells him which wall's ledge Hopmaru stands on: -1 left, 1 right, 0 on the floor or in the air. The arena calls it
## every frame.
func set_player_ledge_side(side: int) -> void:
	_player_ledge_side = side


## Which wall's ledge he was last told Hopmaru stands on: -1 left, 1 right, 0 on the floor or in the air.
func player_ledge_side() -> int:
	return _player_ledge_side


func _physics_process(delta: float) -> void:
	var player := _player()
	var player_x := player.global_position.x if player else global_position.x
	if player and not _ignores_player:
		# Hopmaru's body shares the world's collision layer; the guard walks through him (only his spear hurts).
		add_collision_exception_with(player)
		_ignores_player = true
	for event in brain.tick(delta, global_position.x, player_x, _player_ledge_side, _hit_wall):
		_on_event(event)
	velocity.x = brain.speed_x()
	velocity.y += get_gravity().y * delta
	move_and_slide()
	_hit_wall = is_on_wall()
	_visual.scale.x = brain.facing
	_attack_pivot.scale.x = brain.facing
	_update_hitboxes()
	_sprite.play(_pose())


## A hit from something that isn't a katana or the Hook: Hopmaru's shuriken.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	take_strike(damage, from_direction, &"shuriken")


## Called by his SuperGuardHurtbox with the kind of attack and whether a Hook thrown from a ledge above his helmet
## caught him. His armor (SuperGuardRules) blocks what it can with a flash of his guard; a shuriken chips
## shuriken_damage; a Hook from above lands in full and staggers him.
func take_strike(damage: int, from_direction: float, kind: StringName, hook_from_above: bool = false) -> void:
	if is_defeated():
		return
	if SuperGuardRules.blocks(kind, hook_from_above):
		_guard_aura.block(get_parent(), from_direction)
		return
	var base := guard_tuning.shuriken_damage if kind == &"shuriken" else damage
	var amount := SuperGuardRules.damage_for(kind, base, hook_from_above)
	if not health.apply_damage(amount):
		return
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position + Vector2(0, -HALF_HEIGHT), amount, HitEffects.ENEMY_HURT_COLOR)
	HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.9, 0.6))
	HitEffects.shake(get_tree(), 0.25)
	if SuperGuardRules.staggers(kind, hook_from_above):
		brain.stagger()
	health_changed.emit(health.hp, health.max_hp)
	match brain.on_hp_changed(health.hp, health.max_hp):
		&"roar":
			_start_roar()
		&"defeated":
			_update_hitboxes()
			_sprite.play(&"defeated")
			defeated.emit()


func _on_event(event: StringName) -> void:
	match event:
		&"wall_hit":
			var side := brain.charge_target_side()
			HitEffects.sparks(get_parent(), global_position + Vector2(side * 28.0, 0.0), -side, ARMOR_SPARK_COLOR, 12)
			HitEffects.shake(get_tree(), 0.7)
			wall_struck.emit(side)
		&"roar":
			_start_roar()


func _start_roar() -> void:
	_visual.modulate = PHASE_TWO_TINT
	HitEffects.shake(get_tree(), 1.0)
	phase_changed.emit(brain.phase)
	var player := _player()
	if player and absf(player.global_position.x - global_position.x) < ROAR_REACH:
		player.knock_back(signf(player.global_position.x - global_position.x))


func _update_hitboxes() -> void:
	if not is_node_ready():
		return
	var state := brain.state
	_set_live(_charge_hitbox, state == SuperGuardBrain.State.CHARGE, guard_tuning.charge_damage)
	_set_live(_thrust_hitbox, state == SuperGuardBrain.State.THRUST, tuning.damage)


func _set_live(hitbox: Hazard, live: bool, damage: int) -> void:
	hitbox.damage = damage
	if hitbox.monitoring != live:
		hitbox.set_deferred("monitoring", live)


## Sizes the thrust hitbox to reach thrust_reach in front of his center.
func _fit_thrust_hitbox() -> void:
	var shape_node: CollisionShape2D = _thrust_hitbox.get_node("CollisionShape2D")
	var shape := (shape_node.shape as RectangleShape2D).duplicate() as RectangleShape2D
	var near := 20.0
	shape.size.x = guard_tuning.thrust_reach - near
	shape_node.shape = shape
	shape_node.position.x = near + shape.size.x / 2.0


func _pose() -> StringName:
	match brain.state:
		SuperGuardBrain.State.WALK:
			return &"walk" if brain.speed_x() != 0.0 else &"idle"
		SuperGuardBrain.State.WINDUP, SuperGuardBrain.State.THRUST_WINDUP:
			return &"windup"
		SuperGuardBrain.State.CHARGE:
			return &"charge"
		SuperGuardBrain.State.WALL_STUN:
			return &"wall_stun"
		SuperGuardBrain.State.THRUST:
			return &"thrust"
		SuperGuardBrain.State.STAGGERED:
			return &"stagger"
		SuperGuardBrain.State.ROAR:
			return &"roar"
		SuperGuardBrain.State.DEFEATED:
			return &"defeated"
	return &"idle"


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player
