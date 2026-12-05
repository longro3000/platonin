# ABOUTME: A shoji paper screen that blocks the way (and enemies' sight) until Hopmaru dashes into it or dash
# ABOUTME: slashes it; plain slashes and shuriken don't tear it. Hits arrive through its DashHurtbox child.
@tool
class_name ShojiWall
extends StaticBody2D

signal broken

const TILE := preload("res://assets/hazards/shoji.png")
const PIXEL_SCALE := 2.0
const FRAME_COLOR := Color(0.36, 0.23, 0.14)
const PAPER_COLOR := Color(0.96, 0.93, 0.82)
const BREAK_FADE_TIME := 0.2

@export var size: Vector2 = Vector2(32, 96):
	set(value):
		size = value
		if is_node_ready():
			_apply_size()

var _broken := false


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_apply_size()


func is_broken() -> bool:
	return _broken


## Tears through the screen: it stops blocking at the end of the frame, bursts into paper scraps and is removed.
func smash_by_dash(from_direction: float = 0.0) -> void:
	if _broken:
		return
	_broken = true
	$CollisionShape2D.set_deferred("disabled", true)
	$DashHurtbox.set_deferred("monitorable", false)
	HitEffects.sparks(get_parent(), global_position, from_direction, PAPER_COLOR, 24)
	HitEffects.shake(get_tree(), 0.25)
	broken.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, BREAK_FADE_TIME)
	tween.tween_callback(queue_free)


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	$CollisionShape2D.shape = shape
	var box := RectangleShape2D.new()
	box.size = size + Vector2(4, 4)
	$DashHurtbox/CollisionShape2D.shape = box
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var art := size / PIXEL_SCALE
	draw_texture_rect(TILE, Rect2(-art / 2.0, art), true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-size / 2.0, size), FRAME_COLOR, false, 4.0)
