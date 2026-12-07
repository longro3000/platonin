# ABOUTME: Chapter 3's boss, Kagari the Canopy Hook: runs KagariBrain in a walled clearing, throws shuriken waves, swings
# ABOUTME: from the arena's hook ring, hooks Hopmaru and charges down the rope, lunges and slashes up; ground slashes clang.
class_name CanopyHook
extends Boss

## Emitted when a katana hit clangs off his blade instead of landing.
signal clanged

const StarScene := preload("res://scenes/thrown_star.tscn")
## Where his throwing hand is, relative to his center when facing right.
const HAND := Vector2(14, -4)
## The sprite sits this far below his center, so his feet (the art's bottom row) meet the floor.
const SPRITE_OFFSET := Vector2(0, KagariBrain.HALF.y - 24.0)
## Stars fly on until they reach a wall, the floor, or this far above the floor.
const STAR_CEILING := 900.0
const PHASE_TWO_TINT := Color(1.1, 0.95, 0.85)
const PHASE_THREE_TINT := Color(1.2, 0.8, 0.8)
const ROPE_COLOR := Color(0.94, 0.49, 0.34)
const TAUT_ROPE_COLOR := Color(1.0, 0.8, 0.46)

## The top of the arena's floor.
@export var floor_y: float = 760.0
## The height (his center) he clings to the arena's walls at.
@export var cling_y: float = 464.0
## The hook ring he swings from, in the middle of the arena.
@export var ring_path: NodePath

var brain: KagariBrain
## His tuning with the Canopy Hook's own moves (tuning, typed as his).
var kagari_tuning: KagariTuning:
	get:
		return tuning as KagariTuning

var _ring: Vector2 = Vector2.ZERO

@onready var _visual: Node2D = $Visual
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _slash_arc: AnimatedSprite2D = $Visual/SlashArc
@onready var _rising_arc: AnimatedSprite2D = $Visual/RisingArc
@onready var _body: Hazard = $Body
@onready var _blade: Hazard = $Blade
@onready var _rising: Hazard = $Rising
@onready var _rope: Line2D = $Rope
@onready var _hook_head: Sprite2D = $HookHead
@onready var _tell: Label = $Tell


func _ready() -> void:
	prepare(0, global_position.x - 500.0, global_position.x + 500.0)


## Sets how many lost runs he has to answer for and the arena's walls, and finds his hook ring. Called before the fight.
func prepare(rage: int, arena_left: float, arena_right: float) -> void:
	var ring := get_node_or_null(ring_path) as HookRing
	_ring = ring.anchor() if ring else Vector2((arena_left + arena_right) / 2.0, cling_y - 280.0)
	brain = KagariBrain.new(kagari_tuning, rage)
	brain.setup(arena_left, arena_right, floor_y, cling_y, _ring)
	health = Health.new(brain.max_hp())
	_follow_brain()
	_update_hitboxes()


func start_fight() -> void:
	brain.start()


func facing() -> float:
	return brain.facing


func phase_marks() -> Array[float]:
	return [kagari_tuning.phase_two_at, kagari_tuning.phase_three_at]


func is_defeated() -> bool:
	return brain.state == KagariBrain.State.DEFEATED


func _physics_process(delta: float) -> void:
	var player := _player()
	if player == null:
		return
	for event in brain.tick(delta, player.global_position, player.is_on_floor(), player.is_dashing()):
		_on_event(event, player)
	player.held_by_hook = brain.is_hooking()
	_follow_brain()
	_update_hitboxes()
	_update_rope(player)
	_sprite.play(_pose())


func _exit_tree() -> void:
	var player := _player()
	if player:
		player.held_by_hook = false


## A hit from something that isn't a katana: Hopmaru's shuriken.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	take_strike(damage, from_direction, &"shuriken")


## Called by his StrikeHurtbox with the kind of attack (see Combat.melee_hit). What lands depends on his phase
## (KagariBrain.damage_scale); a katana hit that can't land clangs off his blade and pushes Hopmaru back.
func take_strike(damage: int, from_direction: float, kind: StringName) -> void:
	if brain.clangs(kind):
		_clang(from_direction)
		return
	var scale := brain.damage_scale(kind)
	if scale <= 0.0:
		HitEffects.sparks(get_parent(), global_position, from_direction, Color(0.6, 0.7, 0.75), 4)
		return
	if not health.apply_damage(roundi(damage * scale)):
		return
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position + Vector2(0, -KagariBrain.HALF.y), roundi(damage * scale),
		HitEffects.ENEMY_HURT_COLOR)
	HitEffects.sparks(get_parent(), global_position, from_direction, Color(1, 0.9, 0.6))
	HitEffects.shake(get_tree(), 0.25)
	health_changed.emit(health.hp, health.max_hp)
	match brain.on_hp_changed(health.hp, health.max_hp):
		&"roar":
			_start_roar()
		&"defeated":
			_update_hitboxes()
			_sprite.play(&"defeated")
			defeated.emit()


func _clang(from_direction: float) -> void:
	HitEffects.sparks(get_parent(), global_position + Vector2(-from_direction * 12.0, 0), -from_direction,
		Color(0.95, 0.97, 1.0), 12)
	HitEffects.shake(get_tree(), 0.15)
	var player := _player()
	if player:
		player.knock_back(-from_direction if from_direction != 0.0 else -brain.facing)
	clanged.emit()


func _on_event(event: StringName, player: Player) -> void:
	match event:
		&"fan":
			_throw_fan()
		&"charge_hit":
			player.take_hit(tuning.damage, Combat.away_from(global_position.x, player.global_position.x, brain.facing))
		&"crash":
			HitEffects.sparks(get_parent(), global_position, brain.facing, Color(0.85, 0.9, 1.0), 16)
			HitEffects.shake(get_tree(), 0.6)
		&"landed":
			HitEffects.sparks(get_parent(), global_position + Vector2(0, KagariBrain.HALF.y), 0.0, Color(0.7, 0.8, 0.6))
			HitEffects.shake(get_tree(), 0.4)
		&"lunge":
			_slash_arc.show()
			_slash_arc.play(&"swing")
		&"rising":
			_rising_arc.show()
			_rising_arc.play(&"swing")
		&"roar":
			_start_roar()


func _start_roar() -> void:
	_visual.modulate = PHASE_THREE_TINT if brain.phase >= 3 else PHASE_TWO_TINT
	HitEffects.shake(get_tree(), 1.0)
	phase_changed.emit(brain.phase)


func _throw_fan() -> void:
	var hand := _hand()
	for velocity in brain.fan:
		var star: ThrownStar = StarScene.instantiate()
		star.damage = tuning.damage
		get_parent().add_child(star)
		star.launch(hand, _star_end(hand, velocity), velocity.length())


## Where a star thrown from `from` with this velocity ends: at a wall, the floor, high above it, or at the end of its
## range, whichever comes first.
func _star_end(from: Vector2, velocity: Vector2) -> Vector2:
	var t := kagari_tuning.star_range / velocity.length()
	if velocity.x > 0.0:
		t = minf(t, (brain.arena_right() - from.x) / velocity.x)
	elif velocity.x < 0.0:
		t = minf(t, (brain.arena_left() - from.x) / velocity.x)
	if velocity.y > 0.0:
		t = minf(t, (floor_y - 6.0 - from.y) / velocity.y)
	elif velocity.y < 0.0:
		t = minf(t, (floor_y - STAR_CEILING - from.y) / velocity.y)
	return from + velocity * maxf(t, 0.0)


func _hand() -> Vector2:
	return global_position + Vector2(HAND.x * brain.facing, HAND.y)


## Puts him where the brain has him, facing its way.
func _follow_brain() -> void:
	global_position = brain.position()
	_visual.scale.x = brain.facing
	_blade.scale.x = brain.facing


func _update_hitboxes() -> void:
	if not is_node_ready():
		return
	_set_live(_body, brain.is_swinging())
	_set_live(_blade, brain.is_lunging())
	_set_live(_rising, brain.is_rising())
	_tell.visible = brain.state in [KagariBrain.State.FAN_WINDUP, KagariBrain.State.HOOK_WINDUP,
		KagariBrain.State.LUNGE_WINDUP, KagariBrain.State.RISING_WINDUP]


func _set_live(hitbox: Hazard, live: bool) -> void:
	hitbox.damage = tuning.damage
	if hitbox.monitoring != live:
		hitbox.set_deferred("monitoring", live)


## His rope: up to the hook ring while he swings, out to Hopmaru while the hook holds him (glowing while it draws taut).
func _update_rope(player: Player) -> void:
	var swinging := brain.is_swinging()
	var hooking := brain.is_hooking()
	_rope.visible = swinging or hooking
	_hook_head.visible = hooking
	if swinging:
		_rope.points = [_hand(), _ring]
		_rope.default_color = ROPE_COLOR
	elif hooking:
		_rope.points = [_hand(), player.global_position]
		_rope.default_color = TAUT_ROPE_COLOR if brain.state == KagariBrain.State.LATCH else ROPE_COLOR
		_hook_head.global_position = player.global_position


func _pose() -> StringName:
	match brain.state:
		KagariBrain.State.WAITING, KagariBrain.State.CLING:
			return &"cling"
		KagariBrain.State.FAN_WINDUP, KagariBrain.State.HOOK_WINDUP, KagariBrain.State.LUNGE_WINDUP, \
				KagariBrain.State.RISING_WINDUP:
			return &"windup"
		KagariBrain.State.WAVE_PAUSE, KagariBrain.State.LATCH:
			return &"throw"
		KagariBrain.State.SWING, KagariBrain.State.RETURN, KagariBrain.State.DROP:
			return &"swing"
		KagariBrain.State.CHARGE:
			return &"charge"
		KagariBrain.State.STUNNED:
			return &"stunned"
		KagariBrain.State.LUNGE:
			return &"lunge"
		KagariBrain.State.RISING:
			return &"rising"
		KagariBrain.State.ROAR:
			return &"roar"
		KagariBrain.State.DEFEATED:
			return &"defeated"
	return &"idle"


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player
