# ABOUTME: A locked fight room's sliding door: a dark wooden lattice that slides down out of the rock above its doorway
# ABOUTME: to shut it, solid to Hopmaru, foes, shuriken and the Hook (the world layer), and back up to open it. Starts open.
class_name SlidingDoor
extends StaticBody2D

## Emitted once a slide ends, whether the door came down shut or went back up open.
signal moved

## Seconds a slide takes, down or up.
const SLIDE_TIME := 0.25
## How wide the door stands (its art is 16px, drawn at 2x).
const WIDTH := 32.0
const PIXEL_SCALE := 2.0
const LATTICE_TEXTURE := preload("res://assets/sprites/sliding_door_lattice.png")
const FOOT_TEXTURE := preload("res://assets/sprites/sliding_door_foot.png")
## The rows of the foot frame used: the iron-shod rail the door rests on.
const FOOT_ROWS := 4.0

## How tall the doorway is, from the rock above to the floor.
@export var height: float = 128.0:
	set(value):
		height = value
		if is_node_ready():
			_apply_height()

var _shut: bool = false
var _slide: Tween = null

@onready var _panel: Node2D = $Panel
@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_panel.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_panel.draw.connect(_draw_panel)
	_shape.disabled = true
	_apply_height()
	_panel.position.y = -height


## True from the moment it starts sliding down until it starts back up.
func is_shut() -> bool:
	return _shut


## Slides down over SLIDE_TIME. It blocks from the start of the slide, so nothing slips under it. A shut door stays.
func shut() -> void:
	if _shut:
		return
	_shut = true
	_shape.set_deferred("disabled", false)
	_slide_to(0.0)


## Slides back up into the rock over SLIDE_TIME. It lets everything through from the start of the slide, so Hopmaru,
## brought back beside it after a fall, is never pushed by it. An open door stays.
func open() -> void:
	if not _shut:
		return
	_shut = false
	_shape.set_deferred("disabled", true)
	_slide_to(-height)


func _slide_to(panel_y: float) -> void:
	if _slide:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(_panel, "position:y", panel_y, SLIDE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slide.tween_callback(moved.emit)


func _apply_height() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WIDTH, height)
	_shape.shape = shape
	queue_redraw()
	_panel.queue_redraw()


## The doorway, drawn only as the mask the panel is clipped to (clip_children), so an open door hides in the rock above.
func _draw() -> void:
	draw_rect(Rect2(Vector2(-WIDTH, -height) / 2.0, Vector2(WIDTH, height)), Color.WHITE)


## The lattice tiled down from the top to the foot rail, which rests on the floor.
func _draw_panel() -> void:
	var art_height := height / PIXEL_SCALE
	var art_width := WIDTH / PIXEL_SCALE
	_panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var top := -art_height / 2.0
	var left := -art_width / 2.0
	var lattice_rows := art_height - FOOT_ROWS
	_panel.draw_texture_rect_region(LATTICE_TEXTURE, Rect2(left, top, art_width, lattice_rows),
		Rect2(0, 0, art_width, lattice_rows))
	_panel.draw_texture_rect_region(FOOT_TEXTURE, Rect2(left, top + lattice_rows, art_width, FOOT_ROWS),
		Rect2(0, 0, art_width, FOOT_ROWS))
