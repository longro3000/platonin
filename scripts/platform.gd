# ABOUTME: A solid rectangle (or a one-way ledge) whose collision matches its exported size, drawn with repeating pixel-art
# ABOUTME: tiles. Optionally moves back and forth (travel); riders are carried. Resizing in the editor updates live.
@tool
class_name Platform
extends AnimatableBody2D

## MOSS (forest floor) and BAMBOO (lashed pole walkways) are the bamboo forest's; PRISON (damp dressed stone) and PLANK
## (damp wooden boards with gaps, for the prison mazes' one-way ledges, so they never look like solid floor) are the
## prison under the temple's; HALL (dark polished wood over red pillars) is the temple halls' above it. The enum only
## ever grows, because level scenes store these numbers.
enum Style { GROUND, WOOD, STONE, MOSS, BAMBOO, CAVE, TEMPLE, PRISON, PLANK, HALL }

## Tiles are 16px art (the halls' are 32px wide, one grid cell, so each cell shows one pillar) drawn at this scale,
## matching the player sprite.
const PIXEL_SCALE := 2.0
const TILE_PX := 16.0
## Style -> [top row tile, fill tile].
const TILES := {
	Style.GROUND: [preload("res://assets/tiles/ground_top.png"), preload("res://assets/tiles/ground_fill.png")],
	Style.WOOD: [preload("res://assets/tiles/wood_top.png"), preload("res://assets/tiles/wood_fill.png")],
	Style.STONE: [preload("res://assets/tiles/stone.png"), preload("res://assets/tiles/stone.png")],
	Style.MOSS: [preload("res://assets/tiles/moss_top.png"), preload("res://assets/tiles/moss_fill.png")],
	Style.BAMBOO: [preload("res://assets/tiles/bamboo_top.png"), preload("res://assets/tiles/bamboo_fill.png")],
	Style.CAVE: [preload("res://assets/tiles/cave_top.png"), preload("res://assets/tiles/cave_fill.png")],
	Style.TEMPLE: [preload("res://assets/tiles/temple_top.png"), preload("res://assets/tiles/temple_fill.png")],
	Style.PRISON: [preload("res://assets/tiles/prison_top.png"), preload("res://assets/tiles/prison_fill.png")],
	Style.PLANK: [preload("res://assets/tiles/prison_plank_top.png"), preload("res://assets/tiles/prison_plank_fill.png")],
	Style.HALL: [preload("res://assets/tiles/hall_top.png"), preload("res://assets/tiles/hall_fill.png")],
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

## Shifts the tile pattern (in pixels), so pieces cut from one bigger wall keep its bricks lined up.
@export var tile_offset: Vector2 = Vector2.ZERO:
	set(value):
		tile_offset = value
		queue_redraw()

## Only stops what comes down onto it: Hopmaru and foes jump up through it from below (a prison maze's ledge).
@export var one_way: bool = false:
	set(value):
		one_way = value
		if is_node_ready():
			_apply_size()

@export_group("Movement")
## Offset from the placed position to the far end of the route. Zero keeps the platform still.
@export var travel: Vector2 = Vector2.ZERO
## Pixels per second along the route.
@export var travel_speed: float = 80.0
## Seconds the platform waits at each end.
@export var end_pause: float = 0.5

## Runs its route this many times faster (a boss's phase two speeds up his roofs).
var speed_scale: float = 1.0

var _start: Vector2
var _path: PlatformPath
var _time: float = 0.0


func _ready() -> void:
	# Move before everything else each physics frame, so riders that follow it (enemies) see this frame's target.
	process_physics_priority = -1
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_apply_size()
	_start = position
	_path = PlatformPath.new(travel, travel_speed, end_pause)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not _path.moves():
		return
	_time += delta * speed_scale
	position = _start + _path.offset_at(_time)


## The platform's rectangle in world space.
func world_rect() -> Rect2:
	return Rect2(global_position - size / 2.0, size)


## Where the platform is headed this physics frame, in world space. With sync_to_physics on, global_position only
## catches up after the physics step, so riders that follow it by hand (enemies) read this instead.
func target_position() -> Vector2:
	if _path == null or not _path.moves():
		return global_position
	var parent := get_parent() as Node2D
	var local := _start + _path.offset_at(_time)
	return parent.to_global(local) if parent else local


## True for a platform that never moves.
func is_still() -> bool:
	return travel == Vector2.ZERO


## Where the platform was placed: one end of its route (the other is route_start() + travel).
func route_start() -> Vector2:
	return _start


func tile_textures() -> Array:
	return TILES[style]


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	$CollisionShape2D.shape = shape
	$CollisionShape2D.one_way_collision = one_way
	queue_redraw()


func _draw() -> void:
	Platform.draw_tiles(self, size, style, tile_offset)


## Draws a size-sized block of the style's tiles centered on the item's origin, the pattern shifted by tile_offset
## pixels. The item needs texture_repeat enabled. Shared with breakable walls, so they look like the walls around them.
static func draw_tiles(item: CanvasItem, block_size: Vector2, block_style: Style, offset: Vector2) -> void:
	var tiles: Array = TILES[block_style]
	var art_size := block_size / PIXEL_SCALE
	var art_offset := offset / PIXEL_SCALE
	var origin := -art_size / 2.0
	var top_height := minf(TILE_PX, art_size.y)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var top := Vector2(art_size.x, top_height)
	item.draw_texture_rect_region(tiles[0], Rect2(origin, top), Rect2(art_offset, top))
	if art_size.y > top_height:
		var fill := Vector2(art_size.x, art_size.y - top_height)
		var fill_offset := art_offset + Vector2(0.0, top_height)
		item.draw_texture_rect_region(tiles[1], Rect2(origin + Vector2(0.0, top_height), fill), Rect2(fill_offset, fill))
