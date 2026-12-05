# ABOUTME: A springy bamboo stalk standing on the ground (this node is its base). Its leafy top holds Hopmaru up, dips
# ABOUTME: under him, then flings him fling_height up (BambooBend); stepping off before then lets it spring back.
@tool
class_name BendingBamboo
extends Node2D

## Emitted on the frame it flings Hopmaru.
signal flung

const STALK := preload("res://assets/bamboo/stalk.png")
const CROWN := preload("res://assets/bamboo/crown.png")
## Art is drawn at 2x. The crown's lashed top edge (where Hopmaru stands) is 9 art pixels below its top.
const PIXEL_SCALE := 2.0
const CROWN_TOP_EDGE := 9.0 * PIXEL_SCALE

## Pixels from the ground up to the top Hopmaru stands on.
@export var height: float = 140.0:
	set(value):
		height = value
		_place_top()
## Pixels Hopmaru rises above the top when flung, whether or not he holds jump.
@export var fling_height: float = 260.0
## Pixels the top sinks under him before the fling.
@export var bend_depth: float = 20.0
## Seconds he stands on the top before it flings him.
@export var bend_time: float = 0.4
## Seconds it takes to spring back up from fully bent.
@export var spring_back_time: float = 0.15

var bend: BambooBend

@onready var _top: AnimatableBody2D = $Top


func _ready() -> void:
	bend = BambooBend.new(bend_time, bend_depth, spring_back_time)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_place_top()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	var loaded := player != null and player.is_on_floor() and player.standing_on() == _top
	if bend.tick(delta, loaded) == &"fling" and player:
		player.fling_up(fling_height + bend.depth)  # from the bent top, so he tops out fling_height above it straight
		flung.emit()
	_place_top()


## The y (world space) of the top Hopmaru stands on, sunk by the bend.
func top_y() -> float:
	return global_position.y - height + _dip()


## The body Hopmaru stands on; the e2e bot and level rules read it.
func top() -> AnimatableBody2D:
	return _top


func _dip() -> float:
	return bend.dip() if bend else 0.0


func _place_top() -> void:
	if not is_node_ready():
		return
	var shape := _top.get_node("CollisionShape2D") as CollisionShape2D
	var half_height := (shape.shape as RectangleShape2D).size.y / 2.0
	_top.position = Vector2(0.0, -height + _dip() + half_height)
	queue_redraw()


func _draw() -> void:
	var top := -height + _dip()
	var crown_size := CROWN.get_size() * PIXEL_SCALE
	var crown_at := Vector2(-crown_size.x / 2.0, top - CROWN_TOP_EDGE)
	var stalk_top := crown_at.y + crown_size.y - 4.0
	var stalk_width := STALK.get_width() * PIXEL_SCALE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var art_rect := Rect2(Vector2(-stalk_width / 2.0, stalk_top) / PIXEL_SCALE,
		Vector2(stalk_width, -stalk_top) / PIXEL_SCALE)
	draw_texture_rect_region(STALK, art_rect, Rect2(Vector2.ZERO, art_rect.size))
	draw_texture_rect(CROWN, Rect2(crown_at / PIXEL_SCALE, CROWN.get_size()), false)
