# ABOUTME: A strip of iron floor spikes standing on the ground (the node sits at floor level, spikes point up).
# ABOUTME: Touching them costs a heart and knocks Hopmaru back the way he came. Resizing in the editor updates live.
@tool
class_name Spikes
extends Hazard

const TEXTURE := preload("res://assets/hazards/spikes.png")
const PIXEL_SCALE := 2.0
## Height of the spikes' hitbox above the floor, a little under the drawn spikes so grazing the tips is forgiven.
const HIT_HEIGHT := 10.0

@export var width: float = 64.0:
	set(value):
		width = value
		if is_node_ready():
			_apply_size()


func _ready() -> void:
	super()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_apply_size()
	if not Engine.is_editor_hint():
		add_to_group(Hazard.DANGER_ZONES)


## The strip the spikes cover, in world space; Hopmaru is never brought back after a fall near it.
func danger_zone() -> Rect2:
	return Rect2(global_position + Vector2(-width / 2.0, -HIT_HEIGHT), Vector2(width, HIT_HEIGHT))


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width - 8.0, HIT_HEIGHT)
	$CollisionShape2D.shape = shape
	$CollisionShape2D.position = Vector2(0, -HIT_HEIGHT / 2.0)
	queue_redraw()


func _draw() -> void:
	# The spikes fill the bottom half of the 16px tile, so the tile's top sits one tile height above the floor.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var art_width := width / PIXEL_SCALE
	draw_texture_rect(TEXTURE, Rect2(Vector2(-art_width / 2.0, -16.0), Vector2(art_width, 16.0)), true)
