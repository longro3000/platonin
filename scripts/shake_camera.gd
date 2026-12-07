# ABOUTME: Camera2D that follows Hopmaru with a ledge peek once he stands still (down past a ledge ahead, or up at a
# ABOUTME: platform ahead) and trauma-based screen shake on top. Joins camera_shake so HitEffects.shake can reach it.
class_name ShakeCamera
extends Camera2D

## Largest offset in pixels at full trauma.
@export var max_offset: float = 10.0
## Trauma lost per second.
@export var decay: float = 2.5
## Looks ahead past ledges and up at platforms (see LedgePeek) when the camera follows a Player.
@export var ledge_peek: bool = true

## How far ahead of Hopmaru's center, the way he faces, to look for a ledge.
const EDGE_REACH := 72.0
## How far ahead of him (as well as straight up) to look for a platform overhead.
const RISE_REACH := 120.0
## Floors further below a ledge than this count as no floor at all.
const LOOK_DOWN := 640.0
## Platforms further above his feet than this are not looked for.
const LOOK_UP := 420.0
## From his center to his feet.
const FEET := 16.0
## A floor within this far below his feet at the ledge probe means there is no ledge there.
const STEP_DOWN := 12.0
## Slower than this (pixels per second) counts as standing still.
const STILL_SPEED := 1.0

## The vertical offset the ledge peek has eased to (positive looks down).
var peek_offset: float = 0.0

## Seconds Hopmaru has stood still on the ground.
var _still_for: float = 0.0

var _trauma: float = 0.0
var _shake := Vector2.ZERO
var _peek := LedgePeek.new()


func _ready() -> void:
	add_to_group("camera_shake")
	_peek.view_half_height = get_viewport_rect().size.y / zoom.y / 2.0


func shake(strength: float) -> void:
	_trauma = minf(_trauma + strength, 1.0)


func _physics_process(delta: float) -> void:
	var player := get_parent() as Player
	if not ledge_peek or player == null:
		return
	var still := player.is_on_floor() and player.velocity.length() < STILL_SPEED
	_still_for = _still_for + delta if still else 0.0
	var goal := 0.0
	if _still_for >= _peek.dwell:
		goal = _peek.target(_still_for, _drop_ahead(player), _rise_ahead(player))
	peek_offset = _peek.step(peek_offset, goal, delta)


func _process(delta: float) -> void:
	if _trauma > 0.0:
		_trauma = maxf(_trauma - decay * delta, 0.0)
		var amount := _trauma * _trauma * max_offset
		_shake = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	else:
		_shake = Vector2.ZERO
	offset = Vector2(0.0, peek_offset) + _shake


## How far below his feet the floor past a ledge just ahead lies: 0 when the floor goes on or a wall stands there,
## INF when nothing is below.
func _drop_ahead(player: Player) -> float:
	var feet := player.global_position + Vector2(0.0, FEET)
	var x := feet.x + player.facing() * EDGE_REACH
	if _solid_at(player, Vector2(x, feet.y - 4.0)):
		return 0.0  # a wall ahead, not a ledge
	if not _ray(player, Vector2(x, feet.y - 4.0), Vector2(x, feet.y + STEP_DOWN)).is_empty():
		return 0.0
	var below := _ray(player, Vector2(x, feet.y), Vector2(x, feet.y + LOOK_DOWN))
	return INF if below.is_empty() else below.position.y - feet.y


## How far above his feet the top of the nearest platform overhead (above him or just ahead) lies, or 0 for none.
func _rise_ahead(player: Player) -> float:
	var feet := player.global_position + Vector2(0.0, FEET)
	var nearest := 0.0
	for x in [feet.x, feet.x + player.facing() * RISE_REACH]:
		var from := Vector2(x, feet.y - 2.0 * FEET)
		if _solid_at(player, from):
			continue  # inside a wall: what is above it is the wall's own top, not a platform to reach
		var hit := _ray(player, from, Vector2(x, feet.y - LOOK_UP))
		var platform := hit.get("collider") as Platform
		if platform == null:
			continue
		var rise := feet.y - platform.world_rect().position.y
		if nearest == 0.0 or rise < nearest:
			nearest = rise
	return nearest


func _solid_at(player: Player, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = Combat.WORLD_LAYER
	query.exclude = [player.get_rid()]
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _ray(player: Player, from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, Combat.WORLD_LAYER, [player.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query)
