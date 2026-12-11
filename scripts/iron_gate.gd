# ABOUTME: An iron gate (portcullis) that fills a tunnel or shaft: solid, see-through between its bars, with a painted
# ABOUTME: mark on its top beam matching its lever's. Opened by that lever, it rises its height and stays up.
class_name IronGate
extends StaticBody2D

## Emitted once, when the gate is fully up and no longer blocks the way.
signal opened

## Seconds the gate takes to rise.
const RISE_TIME := 0.6
## How wide the gate stands (its art is 16px, drawn at 2x).
const WIDTH := 32.0
## The painted marks a lever and its gate share, so a level with several can be told apart: red, gold, blue and green.
const MARK_COLORS: Array[Color] = [Color("ef4d4d"), Color("ffcd75"), Color("41a6f6"), Color("a7f070")]
const PIXEL_SCALE := 2.0
const TOP_TEXTURE := preload("res://assets/sprites/iron_gate_top.png")
const BARS_TEXTURE := preload("res://assets/sprites/iron_gate_bars.png")
const TIPS_TEXTURE := preload("res://assets/sprites/iron_gate_tips.png")
## The parts of the 16x16 art frames used: the top beam's rows and the spiked tips' rows.
const TOP_ROWS := 8.0
const TIPS_ROWS := 4.0
## Where the mark is painted on the top beam, in art pixels from the beam's top-left corner.
const MARK_SPOT := Rect2(6, 3, 3, 3)

## How tall the gate stands, from the tunnel roof to the floor.
@export var height: float = 128.0:
	set(value):
		height = value
		if is_node_ready():
			_apply_height()
## Which of MARK_COLORS is painted on it (the same as its lever's).
@export_range(0, 3) var mark: int = 0:
	set(value):
		mark = value
		if is_node_ready():
			_mark.color = MARK_COLORS[mark]

var _rising: bool = false
var _open: bool = false

@onready var _bars: Node2D = $Bars
@onready var _mark: ColorRect = $Bars/Mark
@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_bars.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_bars.draw.connect(_draw_bars)
	_mark.color = MARK_COLORS[mark]
	_apply_height()


func is_open() -> bool:
	return _open


## The space the gate fills, in world coordinates.
func world_rect() -> Rect2:
	var size := Vector2(WIDTH, height)
	return Rect2(global_position - size / 2.0, size)


## Starts the gate rising: up its full height over RISE_TIME, after which it no longer blocks. Opening an open or
## rising gate does nothing.
func open() -> void:
	if _rising or _open:
		return
	_rising = true
	var rise := create_tween()
	rise.tween_property(_bars, "position:y", -height, RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	rise.tween_callback(_finish_opening)


func _finish_opening() -> void:
	_rising = false
	_open = true
	_shape.set_deferred("disabled", true)
	opened.emit()


func _apply_height() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WIDTH, height)
	_shape.shape = shape
	queue_redraw()
	var top_left := Vector2(-WIDTH, -height) / 2.0
	_mark.position = top_left + MARK_SPOT.position * PIXEL_SCALE
	_mark.size = MARK_SPOT.size * PIXEL_SCALE
	_bars.queue_redraw()


## The gate's own opening, drawn only as the mask its bars are clipped to (clip_children), so rising bars slide up
## out of sight into whatever is above.
func _draw() -> void:
	draw_rect(Rect2(Vector2(-WIDTH, -height) / 2.0, Vector2(WIDTH, height)), Color.WHITE)


## The top beam, then bars tiled down to the spiked tips, which rest on the floor.
func _draw_bars() -> void:
	var art_height := height / PIXEL_SCALE
	var art_width := WIDTH / PIXEL_SCALE
	_bars.draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var top := -art_height / 2.0
	var left := -art_width / 2.0
	var bars_rows := art_height - TOP_ROWS - TIPS_ROWS
	_bars.draw_texture_rect_region(TOP_TEXTURE, Rect2(left, top, art_width, TOP_ROWS), Rect2(0, 0, art_width, TOP_ROWS))
	_bars.draw_texture_rect_region(BARS_TEXTURE, Rect2(left, top + TOP_ROWS, art_width, bars_rows),
		Rect2(0, 0, art_width, bars_rows))
	_bars.draw_texture_rect_region(TIPS_TEXTURE, Rect2(left, top + TOP_ROWS + bars_rows, art_width, TIPS_ROWS),
		Rect2(0, 0, art_width, TIPS_ROWS))
