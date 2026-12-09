# ABOUTME: A hook ring: an iron ring lashed to the top of a bamboo stalk that reaches stalk_height down to the ground.
# ABOUTME: Kagari swings from one, and Hopmaru's Hook catches one to swing from. This node sits at the ring's center.
@tool
class_name HookRing
extends Node2D

## Every hook ring in the level joins this group, so the Hook can find the nearest.
const GROUP := &"hook_rings"
const SHEET := preload("res://assets/sprites/hook_ring.png")
const STALK := preload("res://assets/bamboo/stalk.png")
## Art is drawn at 2x, in 16x16 frames: the ring, then the ring lit up.
const PIXEL_SCALE := 2.0
const FRAME := Vector2(16.0, 16.0)
## The ring's center inside its frame, in art pixels.
const RING_CENTER := Vector2(8.0, 4.0)
## The glow around a lit custom look.
const GLOW_COLOR := Color(1.0, 0.8, 0.46)

## Pixels from the ring down to the ground its stalk stands on (0: no stalk below the lashing).
@export var stalk_height: float = 0.0:
	set(value):
		stalk_height = value
		queue_redraw()

## Art drawn in place of the iron ring (a tree's branch end), centered on the ring; null draws the ring. A lit ring
## still glows around it.
@export var look: Texture2D = null:
	set(value):
		look = value
		queue_redraw()

## The ledge this ring hangs from (a tree's canopy), or null. The Hook skips a ring whose ledge Hopmaru stands on.
var ledge: Node = null

## On while the Hook would catch this ring: it glows.
var lit: bool = false:
	set(value):
		lit = value
		queue_redraw()


func _ready() -> void:
	add_to_group(GROUP)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


## The point a rope hooked here hangs from, in world space.
func anchor() -> Vector2:
	return global_position


func _draw() -> void:
	if look:
		_draw_look()
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var frame_at := -RING_CENTER
	var stalk_top := frame_at.y + FRAME.y
	var stalk_bottom := stalk_height / PIXEL_SCALE
	if stalk_bottom > stalk_top:
		var width := float(STALK.get_width())
		var rect := Rect2(-width / 2.0, stalk_top, width, stalk_bottom - stalk_top)
		draw_texture_rect_region(STALK, rect, Rect2(Vector2.ZERO, rect.size))
	var region := Rect2(Vector2(FRAME.x if lit else 0.0, 0.0), FRAME)
	draw_texture_rect_region(SHEET, Rect2(frame_at, FRAME), region)


func _draw_look() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	draw_texture_rect(look, Rect2(-look.get_size() / 2.0, look.get_size()), false)
	if lit:
		draw_arc(Vector2.ZERO, look.get_width() / 2.0 + 1.0, 0.0, TAU, 24, GLOW_COLOR, 1.0)
