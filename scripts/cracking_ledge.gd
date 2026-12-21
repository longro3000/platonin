# ABOUTME: A prison-stone ledge jutting from an arena wall that a boss's charge into that wall strikes: the first strike
# ABOUTME: cracks it, the second crumbles it. One-way and see-through, so Hopmaru can stand and Hook-strike from it.
@tool
class_name CrackingLedge
extends StaticBody2D

signal crumbled

enum State { SOLID, CRACKED, CRUMBLED }

const THICKNESS := 24.0
## Seconds a crumbling ledge shakes before its collision goes and its rubble falls.
const SHAKE_TIME := 0.3
const SHAKE_PX := 3.0
const FALL_SPEED := 300.0
const FADE_TIME := 0.25
## A strike that does not break it (an unbreakable ledge) still shakes it this long.
const RATTLE_TIME := 0.15
const DUST_COLOR := BreakableWall.DUST_COLOR
const CRACK_COUNT := 3
const CRACK_STEPS := 4

@export var width: float = 160.0:
	set(value):
		width = value
		if is_node_ready():
			_apply_size()
## Which arena wall it juts from: -1 left, 1 right.
@export var wall_side: int = 1:
	set(value):
		wall_side = value
		queue_redraw()
## A ledge no charge can break; a strike only rattles it.
@export var unbreakable: bool = false

var _state: State = State.SOLID
var _shake_left: float = 0.0
var _rattle_left: float = 0.0
var _fall: float = 0.0
var _home := Vector2.ZERO
var _fade: Tween


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_home = position
	_apply_size()
	_set_standable(true)


func state() -> State:
	return _state


## A charge hits the wall this ledge juts from: solid cracks, cracked crumbles. Unbreakable ledges only rattle.
func strike() -> void:
	if unbreakable:
		_rattle_left = RATTLE_TIME
		return
	match _state:
		State.SOLID:
			_state = State.CRACKED
			HitEffects.sparks(get_parent(), global_position, 0.0, DUST_COLOR, 12)
			_rattle_left = RATTLE_TIME
			queue_redraw()
		State.CRACKED:
			_state = State.CRUMBLED
			_shake_left = SHAKE_TIME
			crumbled.emit()


## Puts a crumbled or cracked ledge back to whole and solid.
func restore() -> void:
	_state = State.SOLID
	_shake_left = 0.0
	_rattle_left = 0.0
	_fall = 0.0
	if _fade:
		_fade.kill()
	position = _home
	modulate.a = 1.0
	_set_standable(true)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _rattle_left > 0.0:
		_rattle_left = maxf(_rattle_left - delta, 0.0)
		position = _home + (_shake_offset(SHAKE_PX / 2.0) if _rattle_left > 0.0 else Vector2.ZERO)
	if _state != State.CRUMBLED:
		return
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		position = _home + _shake_offset(SHAKE_PX)
		if _shake_left == 0.0:
			_fall_away()
	elif _fall > 0.0:
		_fall += FALL_SPEED * delta
		position = _home + Vector2(0.0, _fall)


func _shake_offset(reach: float) -> Vector2:
	return Vector2(reach if Engine.get_physics_frames() % 4 < 2 else -reach, 0.0)


func _fall_away() -> void:
	_set_standable(false)
	_fall = 1.0
	HitEffects.sparks(get_parent(), global_position, 0.0, DUST_COLOR, 24)
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, FADE_TIME)


## A standable ledge has collision and is see-through for the Hook's sight ray; a fallen one is neither.
func _set_standable(standable: bool) -> void:
	$CollisionShape2D.set_deferred("disabled", not standable)
	if standable:
		add_to_group(Player.SEE_THROUGH_GROUP)
	else:
		remove_from_group(Player.SEE_THROUGH_GROUP)


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, THICKNESS)
	$CollisionShape2D.shape = shape
	$CollisionShape2D.one_way_collision = true
	queue_redraw()


## The cracks on a cracked ledge, in its own centered coordinates: the same every time for a given width.
func crack_lines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(width)
	var half := Vector2(width, THICKNESS) / 2.0
	for i in CRACK_COUNT:
		var x := -half.x + width * (i + 0.5) / CRACK_COUNT + rng.randf_range(-0.1, 0.1) * width / CRACK_COUNT
		var y := -half.y
		var line := PackedVector2Array([Vector2(x, y)])
		for s in CRACK_STEPS:
			x = clampf(x + rng.randf_range(-6.0, 6.0), -half.x, half.x)
			y = minf(y + THICKNESS / CRACK_STEPS, half.y)
			line.append(Vector2(x, y))
		lines.append(line)
	return lines


func _draw() -> void:
	var size := Vector2(width, THICKNESS)
	Platform.draw_tiles(self, size, Platform.Style.PRISON, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	if _state == State.SOLID:
		return
	for line in crack_lines():
		var edge := PackedVector2Array()
		for point in line:
			edge.append(point + BreakableWall.EDGE_OFFSET)
		draw_polyline(edge, BreakableWall.EDGE_COLOR, BreakableWall.EDGE_WIDTH)
		draw_polyline(line, BreakableWall.CRACK_COLOR, BreakableWall.CRACK_WIDTH)
