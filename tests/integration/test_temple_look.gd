# ABOUTME: Integration tests for the mountain temple look: the TEMPLE platform style and the temple backdrop scene.
# ABOUTME: Checks the style keeps earlier numbers, its tiles are 16x16, and the backdrop tints like the other backdrops.
extends GutTest

const TempleBackdropScene := preload("res://scenes/temple_backdrop.tscn")


func test_temple_style_keeps_existing_style_numbers() -> void:
	assert_eq(Platform.Style.CAVE, 5)
	assert_eq(Platform.Style.TEMPLE, 6)


func test_temple_style_has_top_and_fill_tiles() -> void:
	var tiles: Array = Platform.TILES[Platform.Style.TEMPLE]
	assert_eq(tiles.size(), 2)
	for tile: Texture2D in tiles:
		assert_eq(tile.get_size(), Vector2(16, 16))


func test_temple_backdrop_is_a_tintable_backdrop_with_parallax_layers() -> void:
	var backdrop := TempleBackdropScene.instantiate()
	add_child_autofree(backdrop)
	assert_true(backdrop is Backdrop)
	var layers := backdrop.get_children().filter(func(child: Node) -> bool: return child is Parallax2D)
	assert_gte(layers.size(), 3)
	(backdrop as Backdrop).set_tint(Color(0.5, 0.4, 0.6))
	assert_eq((backdrop.get_node("SkyLayer/Sky") as CanvasItem).modulate, Color(0.5, 0.4, 0.6))
	for layer: Node in layers:
		assert_eq((layer as CanvasItem).modulate, Color(0.5, 0.4, 0.6))
