# ABOUTME: Camera2D that follows Hopmaru with a ledge peek once he stands still (down past a ledge ahead, or up at a
# ABOUTME: platform ahead, never a solid ceiling he is under), pans away and back, and shakes on top. Joins camera_shake.
class_name ShakeCamera
extends Camera2D

## Emitted when a pan (see pan_to) reaches its target, as its hold there begins.
signal pan_arrived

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
## A platform ahead whose underside is within this of the ceiling's over his head is more of that ceiling.
const CEILING_LEVEL := 4.0
## From his center to his feet.
const FEET := 16.0
## A floor within this far below his feet at the ledge probe means there is no ledge there.
const STEP_DOWN := 12.0
## Slower than this (pixels per second) counts as standing still.
const STILL_SPEED := 1.0
## Seconds a pan takes each way.
const PAN_TIME := 0.4

## The vertical offset the ledge peek has eased to (positive looks down).
var peek_offset: float = 0.0

## Seconds Hopmaru has stood still on the ground.
var _still_for: float = 0.0

var _trauma: float = 0.0
var _shake := Vector2.ZERO
## How far a pan has moved the view off Hopmaru, and the tween moving it.
var _pan := Vector2.ZERO
var _pan_tween: Tween
var _peek := LedgePeek.new()


func _ready() -> void:
	add_to_group("camera_shake")
	_peek.view_half_height = get_viewport_rect().size.y / zoom.y / 2.0


func shake(strength: float) -> void:
	_trauma = minf(_trauma + strength, 1.0)


## Eases the view over until target is at its center (PAN_TIME), holds it there for hold seconds, then eases back
## (PAN_TIME). The view never goes past the camera's limits, so near an edge target sits off center. The returned
## signal fires once the view is back on Hopmaru.
func pan_to(target: Vector2, hold: float) -> Signal:
	if _pan_tween:
		_pan_tween.kill()
	var goal := _pan + _within_limits(target) - get_screen_center_position()
	_pan_tween = create_tween()
	_pan_tween.tween_property(self, "_pan", goal, PAN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pan_tween.tween_callback(pan_arrived.emit)
	_pan_tween.tween_interval(hold)
	_pan_tween.tween_property(self, "_pan", Vector2.ZERO, PAN_TIME).set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	return _pan_tween.finished


func is_panning() -> bool:
	return _pan_tween != null and _pan_tween.is_running()


func _physics_process(delta: float) -> void:
	var player := get_parent() as Player
	if not ledge_peek or player == null or is_panning():
		return
	var still := player.is_on_floor() and player.velocity.length() < STILL_SPEED
	_still_for = _still_for + delta if still else 0.0
	var goal := 0.0
	if _still_for >= _peek.dwell:
		goal = _peek.target(_still_for, _drop_ahead(player), _rise_ahead(player))
		# Where the limits already hold the view off him (at a maze's floor or roof), the peek only adds what is left,
		# so the view never ends up further than max_peek from him.
		var held := _within_limits(player.global_position).y - player.global_position.y
		if goal < 0.0:
			goal = maxf(goal, minf(-_peek.max_peek - held, 0.0))
		elif goal > 0.0:
			goal = minf(goal, maxf(_peek.max_peek - held, 0.0))
	peek_offset = _peek.step(peek_offset, goal, delta)


func _process(delta: float) -> void:
	if _trauma > 0.0:
		_trauma = maxf(_trauma - decay * delta, 0.0)
		var amount := _trauma * _trauma * max_offset
		_shake = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	else:
		_shake = Vector2.ZERO
	offset = Vector2(0.0, peek_offset) + _shake + _pan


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


## How far above his feet the top of a platform just ahead lies, or 0 for none. A platform straight over his head is a
## ceiling he stands under, not a ledge he could get onto, and so is the rest of that ceiling ahead: any platform whose
## underside is level with it (a tunnel's ceiling may be cut into pieces). A one-way ledge over his head is no ceiling:
## he jumps up through it, so it is a ledge like any other.
func _rise_ahead(player: Player) -> float:
	var feet := player.global_position + Vector2(0.0, FEET)
	var ceiling := _platform_above(player, feet, feet.x)
	var ahead := _platform_above(player, feet, feet.x + player.facing() * RISE_REACH)
	if ahead.is_empty():
		return 0.0
	var under_ceiling := not ceiling.is_empty() and not (ceiling.collider as Platform).one_way
	if under_ceiling and absf(ahead.position.y - ceiling.position.y) <= CEILING_LEVEL:
		return 0.0
	return feet.y - (ahead.collider as Platform).world_rect().position.y


## The ray hit on the underside of the nearest platform above his feet at x, within LOOK_UP, or {} for none.
func _platform_above(player: Player, feet: Vector2, x: float) -> Dictionary:
	var from := Vector2(x, feet.y - 2.0 * FEET)
	if _solid_at(player, from):
		return {}  # inside a wall: what is above it is the wall's own top, not a platform to reach
	var hit := _ray(player, from, Vector2(x, feet.y - LOOK_UP))
	return hit if hit.get("collider") is Platform else {}


func _solid_at(player: Player, point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = Combat.WORLD_LAYER
	query.exclude = [player.get_rid()]
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _ray(player: Player, from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, Combat.WORLD_LAYER, [player.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query)


## The view center nearest to point that keeps the view inside the camera's limits (offsets alone ignore them). On
## an axis where the limits are narrower than the view, the point is left as it is.
func _within_limits(point: Vector2) -> Vector2:
	var half := get_viewport_rect().size / zoom / 2.0
	var low := Vector2(limit_left, limit_top) + half
	var high := Vector2(limit_right, limit_bottom) - half
	return Vector2(clampf(point.x, low.x, high.x) if low.x <= high.x else point.x,
		clampf(point.y, low.y, high.y) if low.y <= high.y else point.y)
