# ABOUTME: A false wall: drawn like a platform of the walls around it, but with nothing solid, so Hopmaru walks straight
# ABOUTME: through into the chamber behind it (drawn in front of him, fading while he is inside). Cracked ones hint at it.
@tool
class_name FalseWall
extends Node2D

## How see-through the wall gets while Hopmaru is inside it.
const REVEALED_ALPHA := 0.35
const FADE_TIME := 0.2
## Hairline cracks on a cracked wall: how many, how many zigzag steps each, and how they look.
const CRACK_COUNT := 3
const CRACK_STEPS := 5
const CRACK_COLOR := Color(0.05, 0.04, 0.08, 0.55)
const CRACK_WIDTH := 2.0

@export var size: Vector2 = Vector2(160, 64):
	set(value):
		size = value
		if is_node_ready():
			_apply_size()
@export var style: Platform.Style = Platform.Style.STONE:
	set(value):
		style = value
		queue_redraw()
## Matches the tile_offset of the wall it is cut from, so the bricks line up.
@export var tile_offset: Vector2 = Vector2.ZERO:
	set(value):
		tile_offset = value
		queue_redraw()
## Draws a few faint hairline cracks on its face: the hint on a wall hiding a level's gate (secret hearts get none).
@export var cracked: bool = false:
	set(value):
		cracked = value
		queue_redraw()

var _revealed: bool = false
var _fade: Tween

@onready var _reveal: Area2D = $Reveal
@onready var _inside: ColorRect = $Inside


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_apply_size()
	if Engine.is_editor_hint():
		return
	_reveal.body_entered.connect(_on_body_changed.bind(true))
	_reveal.body_exited.connect(_on_body_changed.bind(false))


## True while Hopmaru is inside the wall.
func is_revealed() -> bool:
	return _revealed


func _on_body_changed(body: Node2D, entered: bool) -> void:
	if not body is Player:
		return
	_revealed = entered
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", REVEALED_ALPHA if entered else 1.0, FADE_TIME)


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	$Reveal/CollisionShape2D.shape = shape
	$Inside.position = -size / 2.0
	$Inside.size = size
	queue_redraw()


## The cracks drawn on a cracked wall's face, in its own coordinates (centered): a few zigzags running down from near
## its top. The same every time for a given size, so they never flicker. Empty for a plain wall.
func crack_lines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	if not cracked:
		return lines
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(size)
	var half := size / 2.0
	for i in CRACK_COUNT:
		var x := -half.x + size.x * (i + 0.5) / CRACK_COUNT + rng.randf_range(-0.15, 0.15) * size.x / CRACK_COUNT
		var y := -half.y + rng.randf_range(0.05, 0.3) * size.y
		var line := PackedVector2Array([Vector2(x, y)])
		var step_down := size.y * rng.randf_range(0.35, 0.6) / CRACK_STEPS
		for step in CRACK_STEPS:
			x = clampf(x + rng.randf_range(-6.0, 6.0), -half.x, half.x)
			y = minf(y + step_down, half.y)
			line.append(Vector2(x, y))
		lines.append(line)
	return lines


func _draw() -> void:
	Platform.draw_tiles(self, size, style, tile_offset)
	draw_set_transform(Vector2.ZERO)
	for line in crack_lines():
		draw_polyline(line, CRACK_COLOR, CRACK_WIDTH)
