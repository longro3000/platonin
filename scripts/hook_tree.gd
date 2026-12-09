# ABOUTME: A hook tree: a trunk with a one-way canopy Hopmaru stands on and a branch point he hooks and swings from.
# ABOUTME: The origin is the trunk's foot; the canopy and the HookRing branch point follow the exported sizes.
@tool
class_name HookTree
extends Node2D

const CANOPY_TILE := preload("res://assets/tree/canopy.png")
const TRUNK_TILE := preload("res://assets/tree/trunk.png")
const BRANCH_END := preload("res://assets/tree/branch.png")
## Art is drawn at 2x, in 16x16 frames.
const PIXEL_SCALE := 2.0
const CANOPY_THICKNESS := 16.0
## The thickness of the limb reaching out to the hook point.
const LIMB_WIDTH := 10.0
const LIMB_COLOR := Color("3b2a3f")

## Pixels from the ground to the canopy top.
@export var trunk_height: float = 220.0:
	set(value):
		trunk_height = value
		_refresh()

@export var canopy_width: float = 160.0:
	set(value):
		canopy_width = value
		_refresh()

## Which side the hook branch reaches out: 1 right, -1 left.
@export var branch_side: int = 1:
	set(value):
		branch_side = value
		_refresh()

## The hook point's distance from the trunk.
@export var branch_reach: float = 120.0:
	set(value):
		branch_reach = value
		_refresh()

## The hook point's depth below the canopy top.
@export var branch_drop: float = 40.0:
	set(value):
		branch_drop = value
		_refresh()

@onready var _canopy: StaticBody2D = $Canopy
@onready var _hook_point: HookRing = $HookPoint


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_canopy.add_to_group(Player.SEE_THROUGH_GROUP)
	_hook_point.look = BRANCH_END
	_hook_point.ledge = _canopy
	_refresh()


## The canopy top's y in world space.
func canopy_top() -> float:
	return global_position.y - trunk_height


## The canopy's left and right x in world space.
func canopy_span() -> Vector2:
	return Vector2(global_position.x - canopy_width / 2.0, global_position.x + canopy_width / 2.0)


func _point_position() -> Vector2:
	return Vector2(branch_side * branch_reach, -trunk_height + branch_drop)


func _refresh() -> void:
	if not is_node_ready():
		return
	_canopy.position = Vector2(0.0, -trunk_height + CANOPY_THICKNESS / 2.0)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(canopy_width, CANOPY_THICKNESS)
	$Canopy/CollisionShape2D.shape = shape
	_hook_point.position = _point_position()
	queue_redraw()


func _draw() -> void:
	var tile := float(TRUNK_TILE.get_width())
	var trunk_x := -tile * PIXEL_SCALE / 2.0
	draw_set_transform(Vector2(trunk_x, -trunk_height), 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var trunk_rect := Rect2(Vector2.ZERO, Vector2(tile, trunk_height / PIXEL_SCALE))
	draw_texture_rect_region(TRUNK_TILE, trunk_rect, Rect2(Vector2.ZERO, trunk_rect.size))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var limb_start := Vector2(0.0, -trunk_height + branch_drop)
	draw_line(limb_start, _point_position(), LIMB_COLOR, LIMB_WIDTH)
	draw_set_transform(Vector2(-canopy_width / 2.0, -trunk_height), 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var canopy_rect := Rect2(Vector2.ZERO, Vector2(canopy_width / PIXEL_SCALE, float(CANOPY_TILE.get_height())))
	draw_texture_rect_region(CANOPY_TILE, canopy_rect, Rect2(Vector2.ZERO, canopy_rect.size))
