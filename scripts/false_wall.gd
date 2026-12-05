# ABOUTME: A false wall: drawn like a platform of the walls around it, but with nothing solid, so Hopmaru walks straight
# ABOUTME: through into the secret chamber behind it. It is drawn in front of him and fades while he is inside.
@tool
class_name FalseWall
extends Node2D

## How see-through the wall gets while Hopmaru is inside it.
const REVEALED_ALPHA := 0.35
const FADE_TIME := 0.2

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


func _draw() -> void:
	Platform.draw_tiles(self, size, style, tile_offset)
