# ABOUTME: Integration tests for the temple halls' look: the HALL platform style (dark wood, red pillars) and the hall
# ABOUTME: backdrop (dark wooden halls, lit paper screens, bells), all darker than the pale mist so the mist reads on them.
extends GutTest

const HALL_BACKDROP := "res://scenes/temple_hall_backdrop.tscn"
const HallMazeScene := preload("res://tests/fixtures/hall_maze.tscn")
const HALL_ART := ["res://assets/background/temple_hall_far.png", "res://assets/background/temple_hall_mid.png"]
## Nothing in the halls is brighter than the mist less this, so the pale mist always stands out on them.
const MIST_MARGIN := 0.1
## A grid cell (make_chapter4.CELL, 64px) in art pixels at Platform.PIXEL_SCALE.
const HALL_TILE_WIDTH := 32.0


## Every pixel of a texture, as an RGBA8 image.
func _image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## The mean colour of the image's opaque pixels.
func _mean_colour(image: Image) -> Color:
	var sum := Color(0, 0, 0, 0)
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.5:
				sum += pixel
				count += 1
	return sum / maxf(count, 1)


## The brightest luminance among the image's opaque pixels.
func _brightest(image: Image) -> float:
	var most := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.5:
				most = maxf(most, pixel.get_luminance())
	return most


func _is_red(pixel: Color) -> bool:
	return pixel.a > 0.5 and pixel.r > pixel.g + 0.2 and pixel.r > pixel.b + 0.2


func test_hall_is_style_nine_after_the_prison_styles() -> void:
	assert_eq(Platform.Style.PRISON, 7)
	assert_eq(Platform.Style.PLANK, 8)
	assert_eq(Platform.Style.HALL, 9)


func test_hall_has_its_own_tiles() -> void:
	var tiles: Array = Platform.TILES[Platform.Style.HALL]
	assert_eq(tiles.size(), 2)
	for tile: Texture2D in tiles:
		assert_not_null(tile)
		# A tile's row is a platform's top tile high, and one 64px grid cell wide at 2x: one pillar to a cell.
		assert_eq(tile.get_size(), Vector2(HALL_TILE_WIDTH, Platform.TILE_PX))
		for other in [Platform.Style.TEMPLE, Platform.Style.PRISON, Platform.Style.PLANK]:
			assert_false(Platform.TILES[other].has(tile), "the halls are not drawn with style %d's tiles" % other)


func test_the_hall_wood_is_dark_and_warm_under_the_mist() -> void:
	for tile: Texture2D in Platform.TILES[Platform.Style.HALL]:
		var image := _image(tile)
		var mean := _mean_colour(image)
		assert_gt(mean.r, mean.b + 0.05, "%s is warm wood: %s" % [tile.resource_path, mean])
		assert_lt(_brightest(image), Mist.MIST_COLOR.get_luminance() - MIST_MARGIN,
				"%s stays darker than the mist" % tile.resource_path)


func test_the_hall_face_shows_a_red_pillar() -> void:
	# A pillar is a column of red lacquer running the fill tile's whole height, so it runs on down a wall of rock.
	var fill := _image(Platform.TILES[Platform.Style.HALL][1])
	var pillar_columns := 0
	for x in fill.get_width():
		var red := true
		for y in fill.get_height():
			red = red and _is_red(fill.get_pixel(x, y))
		if red:
			pillar_columns += 1
	assert_gte(pillar_columns, 2, "the hall's face shows a red pillar")
	assert_lte(pillar_columns, 4, "one narrow pillar to a cell, never a red fence")


func test_the_hall_backdrop_is_a_tintable_backdrop_with_its_layers() -> void:
	assert_true(ResourceLoader.exists(HALL_BACKDROP), "the hall backdrop scene should exist")
	var backdrop: Node = load(HALL_BACKDROP).instantiate()
	add_child_autofree(backdrop)
	assert_true(backdrop is Backdrop)
	assert_null(backdrop.find_child("Sky", true, false), "the halls are indoors: no sky")
	var layers := backdrop.get_children().filter(func(child: Node) -> bool: return child is Parallax2D)
	assert_gte(layers.size(), 2)
	var art: Array[String] = []
	for layer: Node in layers:
		var sprites := layer.get_children().filter(func(child: Node) -> bool: return child is Sprite2D)
		assert_gt(sprites.size(), 0, "%s should hold its art" % layer.name)
		for sprite: Sprite2D in sprites:
			assert_not_null(sprite.texture, "%s/%s should load its art" % [layer.name, sprite.name])
			if sprite.texture:
				art.append(sprite.texture.resource_path)
	for path: String in HALL_ART:
		assert_has(art, path)
	(backdrop as Backdrop).set_tint(Color(0.5, 0.4, 0.6))
	assert_eq((backdrop.get_node((backdrop as Backdrop).fill) as CanvasItem).modulate, Color(0.5, 0.4, 0.6))
	for layer: Node in layers:
		assert_eq((layer as CanvasItem).modulate, Color(0.5, 0.4, 0.6))


func test_the_hall_backdrop_is_warm_and_darker_than_the_mist() -> void:
	var backdrop: Backdrop = load(HALL_BACKDROP).instantiate()
	add_child_autofree(backdrop)
	var depth := (backdrop.get_node(backdrop.fill) as ColorRect).color
	assert_gt(depth.r, depth.b, "the halls' depth is warm dark wood: %s" % depth)
	assert_lt(depth.get_luminance(), 0.15, "the halls' depth is dark: %s" % depth)
	for path: String in HALL_ART:
		var image := _image(load(path))
		assert_lt(_brightest(image), Mist.MIST_COLOR.get_luminance() - MIST_MARGIN, "%s stays darker than the mist" % path)


func test_a_hall_level_draws_its_rock_as_hall_and_its_ledges_as_planks() -> void:
	var level: Level = HallMazeScene.instantiate()
	add_child_autofree(level)
	assert_eq(level.get_node("Backdrop").scene_file_path, HALL_BACKDROP)
	var rocks := 0
	var ledges := 0
	for child in level.get_children():
		if child is Platform and child.name.begins_with("Rock"):
			rocks += 1
			assert_eq((child as Platform).style, Platform.Style.HALL, "%s is hall wood" % child.name)
		elif child is Platform and child.name.begins_with("Ledge"):
			ledges += 1
			assert_eq((child as Platform).style, Platform.Style.PLANK, "%s stays planks" % child.name)
	assert_gt(rocks, 0)
	assert_gt(ledges, 0)
