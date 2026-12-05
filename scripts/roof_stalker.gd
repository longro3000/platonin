# ABOUTME: Chapter 2's boss, Tsukikage the Roof Stalker: runs StalkerBrain over the arena's moving roofs, shows the dive
# ABOUTME: mark, drops tiles and throws stars, sweeps the chain, slashes his roof, and speeds the roofs up in phase two.
class_name RoofStalker
extends Boss

const TileScene := preload("res://scenes/tile_drop.tscn")
const StarScene := preload("res://scenes/thrown_star.tscn")
## Half his body's height: his origin sits this far above his feet.
const HALF_HEIGHT := 24.0
## Seconds the dive's landing burst can hurt.
const BURST_TIME := 0.12
## Where his throwing hand is, relative to his origin when facing right.
const HAND := Vector2(14, -6)
const PHASE_TWO_TINT := Color(1.15, 0.85, 1.15)

## The arena's roof platforms he perches on, in order left to right.
@export var roof_paths: Array[NodePath] = []
## The top of the arena's street, where dives land and tiles and stars come down.
@export var street_y: float = 760.0

var brain: StalkerBrain
## His tuning with the Roof Stalker's own moves (tuning, typed as his).
var stalker_tuning: StalkerTuning:
	get:
		return tuning as StalkerTuning

var _roofs: Array[Platform] = []
var _burst_left: float = 0.0

@onready var _visual: Node2D = $Visual
@onready var _sprite: AnimatedSprite2D = $Visual/Sprite
@onready var _contact: Hazard = $Contact
@onready var _burst: Hazard = $Burst
@onready var _chain: Hazard = $Chain
@onready var _chain_line: Line2D = $ChainLine
@onready var _roof_slash: Hazard = $RoofSlash
@onready var _slash_arc: AnimatedSprite2D = $Visual/SlashArc
@onready var _dive_mark: Node2D = $DiveMark


func _ready() -> void:
	prepare(0, -INF, INF)


## Sets how many lost runs he has to answer for and the arena's walls, and finds his roofs. Called before the fight.
func prepare(rage: int, arena_left: float, arena_right: float) -> void:
	_roofs.clear()
	for path in roof_paths:
		var roof := get_node_or_null(path) as Platform
		if roof:
			_roofs.append(roof)
	brain = StalkerBrain.new(stalker_tuning, rage)
	brain.arena_left = arena_left
	brain.arena_right = arena_right
	brain.street_y = street_y
	brain.roof = _roofs.size() / 2
	health = Health.new(brain.max_hp())
	var burst_shape: CollisionShape2D = _burst.get_node("CollisionShape2D")
	burst_shape.shape = burst_shape.shape.duplicate()
	(burst_shape.shape as RectangleShape2D).size.x = stalker_tuning.dive_burst_reach * 2.0
	if not _roofs.is_empty():
		brain.tick(0.0, _roof_tops(), _player_feet(), -1)
		_follow_brain()
	_update_hitboxes()


func start_fight() -> void:
	brain.start()


func facing() -> float:
	return brain.facing


func is_defeated() -> bool:
	return brain.state == StalkerBrain.State.DEFEATED


func _physics_process(delta: float) -> void:
	if _roofs.is_empty():
		return
	for event in brain.tick(delta, _roof_tops(), _player_feet(), _player_roof()):
		_on_event(event)
	_burst_left = maxf(_burst_left - delta, 0.0)
	_follow_brain()
	_update_hitboxes()
	_sprite.play(_pose())


## Called by his Hurtbox. Every hit lands in full while he fights.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	if brain.damage_scale() <= 0.0:
		HitEffects.sparks(get_parent(), global_position, from_direction, Color(0.7, 0.6, 1.0), 4)
		return
	if not health.apply_damage(damage):
		return
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position + Vector2(0, -HALF_HEIGHT), damage, HitEffects.ENEMY_HURT_COLOR)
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


func _on_event(event: StringName) -> void:
	match event:
		&"land":
			_burst_left = BURST_TIME
			HitEffects.sparks(get_parent(), _feet(), 0.0, Color(0.85, 0.8, 1.0), 16)
			HitEffects.shake(get_tree(), 0.6)
		&"tile_marks":
			_drop_tiles()
		&"fan":
			_throw_fan()
		&"roof_slash":
			_slash_arc.show()
			_slash_arc.play(&"swing")
		&"roar":
			_start_roar()


func _start_roar() -> void:
	_visual.modulate = PHASE_TWO_TINT
	HitEffects.shake(get_tree(), 1.0)
	for roof in _roofs:
		roof.speed_scale = stalker_tuning.phase_two_roof_speed
	phase_changed.emit(brain.phase)


func _drop_tiles() -> void:
	for x in brain.tiles:
		var tile: TileDrop = TileScene.instantiate()
		tile.damage = tuning.damage
		get_parent().add_child(tile)
		tile.global_position = Vector2(x, street_y)
		tile.drop(brain.tile_warning())


func _throw_fan() -> void:
	var hand := global_position + Vector2(HAND.x * brain.facing, HAND.y)
	for x in brain.fan:
		var star: ThrownStar = StarScene.instantiate()
		star.damage = tuning.damage
		get_parent().add_child(star)
		star.launch(hand, Vector2(x, street_y - 6.0), stalker_tuning.fan_speed)


## Puts him where the brain has his feet, facing its way.
func _follow_brain() -> void:
	global_position = brain.position() + Vector2(0, -HALF_HEIGHT)
	_visual.scale.x = brain.facing
	_roof_slash.scale.x = brain.facing


func _update_hitboxes() -> void:
	if not is_node_ready():
		return
	var state := brain.state
	_set_live(_contact, state != StalkerBrain.State.WAITING and state != StalkerBrain.State.DEFEATED)
	_set_live(_burst, _burst_left > 0.0 and state != StalkerBrain.State.DEFEATED)
	_set_live(_roof_slash, brain.is_roof_slashing())
	var sweeping := brain.is_chain_sweeping()
	_set_live(_chain, sweeping)
	_chain.visible = sweeping
	_chain_line.visible = sweeping
	if sweeping:
		_chain.global_position = Vector2(brain.chain_front(), street_y)
		_chain_line.points = [global_position + Vector2(HAND.x * brain.facing, HAND.y), _chain.global_position + Vector2(0, -12)]
	_dive_mark.visible = state == StalkerBrain.State.WINDUP and brain.move == StalkerBrain.Move.DIVE
	if _dive_mark.visible:
		_dive_mark.global_position = Vector2(brain.target_x, street_y)
	_burst.global_position = _feet()


func _set_live(hitbox: Hazard, live: bool) -> void:
	hitbox.damage = tuning.damage
	if hitbox.monitoring != live:
		hitbox.set_deferred("monitoring", live)


## Each roof's top-center this frame (where the roof is headed, so he never lags behind it).
func _roof_tops() -> Array[Vector2]:
	var tops: Array[Vector2] = []
	for roof in _roofs:
		tops.append(roof.target_position() + Vector2(0, -roof.size.y / 2.0))
	return tops


## Which of his roofs Hopmaru stands on, or -1.
func _player_roof() -> int:
	var player := _player()
	if player == null or not player.is_on_floor():
		return -1
	return _roofs.find(player.standing_on())


func _player_feet() -> Vector2:
	var player := _player()
	return player.global_position + Vector2(0, 16) if player else _feet()


func _feet() -> Vector2:
	return global_position + Vector2(0, HALF_HEIGHT)


func _pose() -> StringName:
	match brain.state:
		StalkerBrain.State.WINDUP:
			return &"chain" if brain.move == StalkerBrain.Move.CHAIN else &"windup"
		StalkerBrain.State.DIVE:
			return &"dive"
		StalkerBrain.State.GROUNDED:
			return &"grounded"
		StalkerBrain.State.LEAP_UP, StalkerBrain.State.HOP:
			return &"leap"
		StalkerBrain.State.ATTACK:
			match brain.move:
				StalkerBrain.Move.CHAIN:
					return &"chain"
				StalkerBrain.Move.ROOF_SLASH:
					return &"slash"
			return &"throw"
		StalkerBrain.State.ROAR:
			return &"roar"
		StalkerBrain.State.DEFEATED:
			return &"defeated"
	return &"idle"


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player
