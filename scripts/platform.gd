# ABOUTME: A solid rectangle whose collision matches its exported size, drawn with repeating pixel-art tiles.
# ABOUTME: Runs in the editor too, so resizing or restyling in the inspector updates the level live.
@tool
class_name Platform
extends StaticBody2D

enum Style { GROUND, WOOD, STONE }

## Tiles are 16px art drawn at this scale, matching the player sprite.
const PIXEL_SCALE := 2.0
const TILE_PX := 16.0
## Style -> [top row tile, fill tile].
const TILES := {
	Style.GROUND: [preload("res://assets/tiles/ground_top.png"), preload("res://assets/tiles/ground_fill.png")],
	Style.WOOD: [preload("res://assets/tiles/wood_top.png"), preload("res://assets/tiles/wood_fill.png")],
	Style.STONE: [preload("res://assets/tiles/stone.png"), preload("res://assets/tiles/stone.png")],
}

@export var size: Vector2 = Vector2(200, 40):
	set(value):
		size = value
		if is_node_ready():
			_apply_size()

@export var style: Style = Style.GROUND:
	set(value):
		style = value
		queue_redraw()


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_apply_size()


func tile_textures() -> Array:
	return TILES[style]


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	$CollisionShape2D.shape = shape
	queue_redraw()


func _draw() -> void:
	var tiles := tile_textures()
	var art_size := size / PIXEL_SCALE
	var origin := -art_size / 2.0
	var top_height := minf(TILE_PX, art_size.y)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	draw_texture_rect(tiles[0], Rect2(origin, Vector2(art_size.x, top_height)), true)
	if art_size.y > top_height:
		var fill_origin := origin + Vector2(0.0, top_height)
		draw_texture_rect(tiles[1], Rect2(fill_origin, Vector2(art_size.x, art_size.y - top_height)), true)
