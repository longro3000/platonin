# ABOUTME: Kasumi's cage, hung on a chain over the Super Guard's pit with her sitting caged inside. drop_and_open breaks
# ABOUTME: the chain: the cage falls onto the floor below, its door falls open, and opened is emitted to free her.
class_name KasumiCage
extends Node2D

## Emitted once the cage has landed and its door is open.
signal opened

const CHAIN_COLOR := Color(0.34, 0.42, 0.53)
const CHAIN_SHADE := Color(0.1, 0.11, 0.17)
const LINK := 8.0
## The cage's art: 22x26 art pixels drawn at 2x; the node sits at its middle.
const HALF_HEIGHT := 26.0
## How far down the cage looks for the floor it falls onto.
const FLOOR_SEARCH := 4000.0

## How far the chain reaches up from the cage's top to the ceiling it hangs from.
@export var chain_length: float = 60.0
## Seconds the cage takes to fall, and how long it lies shut before the door falls open.
@export var fall_time: float = 0.45
@export var open_delay: float = 0.3

var _open: bool = false
var _chain_broken: bool = false

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _kasumi: Kasumi = $Kasumi


func _ready() -> void:
	_sprite.play(&"closed")
	_kasumi.caged_pose()


func kasumi() -> Kasumi:
	return _kasumi


func is_open() -> bool:
	return _open


## Breaks the chain: the cage falls to the floor, then its door falls open and opened is emitted.
func drop_and_open() -> void:
	if _chain_broken:
		return
	_chain_broken = true
	queue_redraw()
	var fall := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_property(self, "global_position:y", _floor_y() - HALF_HEIGHT, fall_time).set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	fall.tween_callback(_land)
	fall.tween_interval(open_delay)
	fall.tween_callback(_open_door)


## The global y of the level's floor straight below the cage: the first static body a ray down from its bottom meets
## (bodies that move, like Hopmaru, are skipped). With no floor below, it says so and stays where it hangs.
func _floor_y() -> float:
	var bottom := global_position + Vector2(0.0, HALF_HEIGHT)
	var excluded: Array[RID] = []
	var space := get_world_2d().direct_space_state
	while true:
		var query := PhysicsRayQueryParameters2D.create(bottom, bottom + Vector2(0.0, FLOOR_SEARCH), Combat.WORLD_LAYER,
			excluded)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			push_error("no floor under Kasumi's cage at %s" % global_position)
			return bottom.y
		if hit.collider is StaticBody2D:
			return hit.position.y
		excluded.append(hit.rid)
	return bottom.y


func _land() -> void:
	HitEffects.shake(get_tree(), 0.3)
	HitEffects.sparks(get_parent(), global_position + Vector2(0.0, HALF_HEIGHT), 0.0, CrackingLedge.DUST_COLOR, 12)


func _open_door() -> void:
	_open = true
	_sprite.play(&"open")
	opened.emit()


## The chain up to the ceiling while the cage hangs; none once it broke.
func _draw() -> void:
	if _chain_broken:
		return
	var y := -HALF_HEIGHT
	while y > -HALF_HEIGHT - chain_length:
		draw_rect(Rect2(-3.0, y - LINK, 6.0, LINK - 1.0), CHAIN_SHADE)
		draw_rect(Rect2(-2.0, y - LINK + 1.0, 4.0, LINK - 3.0), CHAIN_COLOR)
		y -= LINK
