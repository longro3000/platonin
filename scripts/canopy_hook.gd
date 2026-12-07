# ABOUTME: Chapter 3's boss, Kagari the Canopy Hook: runs KagariBrain in a walled clearing, throws shuriken waves, swings
# ABOUTME: ring to ring, hooks and charges down the rope, lunges and slashes up; his GuardAura blocks what can't land.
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
## Without rings in the arena, he swings from three this far above his clinging height, evenly across it.
const DEFAULT_ROPE := 112.0
const PHASE_TWO_TINT := Color(1.1, 0.95, 0.85)
const PHASE_THREE_TINT := Color(1.2, 0.8, 0.8)
const ROPE_COLOR := Color(0.94, 0.49, 0.34)
const TAUT_ROPE_COLOR := Color(1.0, 0.8, 0.46)

## The top of the arena's floor.
@export var floor_y: float = 760.0
## The height (his center) he clings to the arena's walls at: that of Hopmaru standing on the arena's ledges.
@export var cling_y: float = 654.0
## The hook rings he swings from, across the arena; each hangs his rope down to cling_y.
@export var ring_paths: Array[NodePath] = []

var brain: KagariBrain
## His tuning with the Canopy Hook's own moves (tuning, typed as his).
var kagari_tuning: KagariTuning:
	get:
		return tuning as KagariTuning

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
@onready var _guard: GuardAura = $GuardAura


func _ready() -> void:
	prepare(0, global_position.x - 500.0, global_position.x + 500.0)


## Sets how many lost runs he has to answer for and the arena's walls, and finds his hook rings. Called before the fight.
func prepare(rage: int, arena_left: float, arena_right: float) -> void:
	var rings: Array[Vector2] = []
	for path in ring_paths:
		var ring := get_node_or_null(path) as HookRing
		if ring:
			rings.append(ring.anchor())
	if rings.is_empty():
		for quarter in [1.0, 2.0, 3.0]:
			rings.append(Vector2(lerpf(arena_left, arena_right, quarter / 4.0), cling_y - DEFAULT_ROPE))
	brain = KagariBrain.new(kagari_tuning, rage)
	brain.setup(arena_left, arena_right, floor_y, cling_y, rings)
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
	_follow_brain()
	_update_hitboxes()
	_update_rope(player)
	_sprite.play(_pose())


## A hit from something that isn't a katana: Hopmaru's shuriken. A hit that can't land says BLOCK off his guard.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	take_strike(damage, from_direction, &"shuriken")


## Called by his StrikeHurtbox with the kind of attack (see Combat.melee_hit). What lands depends on his phase
## (KagariBrain.damage_scale); a katana hit that can't land clangs off his guard (BLOCK) and pushes Hopmaru back.
func take_strike(damage: int, from_direction: float, kind: StringName) -> void:
	if brain.clangs(kind):
		_clang(from_direction)
		return
	var scale := brain.damage_scale(kind)
	if scale <= 0.0:
		if brain.state in [KagariBrain.State.WAITING, KagariBrain.State.DEFEATED]:
			HitEffects.sparks(get_parent(), global_position, from_direction, Color(0.6, 0.7, 0.75), 4)
		else:
			_guard.block(get_parent(), from_direction)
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
	_guard.block(get_parent(), from_direction)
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
	_set_live(_body, brain.swing_hurts())
	_guard.guarded = brain.is_guarded()
	_set_live(_blade, brain.is_lunging())
	_set_live(_rising, brain.is_rising())
	_tell.visible = brain.state in [KagariBrain.State.FAN_WINDUP, KagariBrain.State.HOOK_WINDUP,
		KagariBrain.State.LUNGE_WINDUP, KagariBrain.State.RISING_WINDUP]


func _set_live(hitbox: Hazard, live: bool) -> void:
	hitbox.damage = tuning.damage
	if hitbox.monitoring != live:
		hitbox.set_deferred("monitoring", live)


## His rope: up to the ring holding it while he swings, out to Hopmaru while his hook is latched on (glowing while it
## draws taut). The hook only marks Hopmaru for the charge; it never holds him back.
func _update_rope(player: Player) -> void:
	var on_rope := brain.is_on_rope()
	var hooking := brain.is_hooking()
	_rope.visible = on_rope or hooking
	_hook_head.visible = hooking
	if on_rope:
		_rope.points = [_hand(), brain.rope_anchor()]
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
		KagariBrain.State.SWING:
			return &"swing" if brain.swing_hurts() else &"hurt"
		KagariBrain.State.RETURN, KagariBrain.State.DROP:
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
