# ABOUTME: Integration tests for the prison look: the PRISON stone and PLANK ledge platform styles, the sky-less prison
# ABOUTME: backdrop and the level darkness, a CanvasModulate that dims the level while the HUD and lit lanterns keep their light.
extends GutTest

const PlatformScene := preload("res://scenes/platform.tscn")
const MainScene := preload("res://scenes/main.tscn")
const LanternScene := preload("res://scenes/stone_lantern.tscn")
const PRISON_BACKDROP := "res://scenes/prison_backdrop.tscn"
const DARK_TINT := Color(0.42, 0.4, 0.48)
## A grid maze's one-way ledge is this many px tall (make_chapter4.LEDGE): only the top of its top tile shows.
const LEDGE_HEIGHT := 16.0
## A board's face between its edges is at least this many art px tall.
const BOARD_FACE := 2


## Every CanvasModulate directly under the level.
func _tints(level: Level) -> Array[CanvasModulate]:
	var found: Array[CanvasModulate] = []
	for child in level.get_children():
		if child is CanvasModulate:
			found.append(child)
	return found


func test_prison_is_style_seven_and_has_tiles() -> void:
	assert_eq(Platform.Style.PRISON, 7)
	var platform: Platform = PlatformScene.instantiate()
	platform.style = Platform.Style.PRISON
	add_child_autofree(platform)
	var tiles: Array = platform.tile_textures()
	assert_eq(tiles.size(), 2)
	for tile: Texture2D in tiles:
		assert_not_null(tile)
		assert_eq(tile.get_size(), Vector2(16, 16))


func test_plank_is_style_eight_and_has_its_own_tiles() -> void:
	assert_eq(Platform.Style.PLANK, 8)
	var platform: Platform = PlatformScene.instantiate()
	platform.style = Platform.Style.PLANK
	add_child_autofree(platform)
	var tiles: Array = platform.tile_textures()
	assert_eq(tiles.size(), 2)
	for tile: Texture2D in tiles:
		assert_not_null(tile)
		assert_eq(tile.get_size(), Vector2(16, 16))
		assert_false(Platform.TILES[Platform.Style.PRISON].has(tile), "planks are not drawn with the prison stone's tiles")


## The rows of a style's top tile that show on a one-way ledge, LEDGE_HEIGHT px tall at Platform.PIXEL_SCALE.
func _ledge_rows(style: Platform.Style) -> Image:
	var image: Image = (Platform.TILES[style][0] as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image.get_region(Rect2i(0, 0, int(Platform.TILE_PX), int(LEDGE_HEIGHT / Platform.PIXEL_SCALE)))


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


func test_a_plank_ledge_shows_warm_wood_against_the_cool_stone() -> void:
	var wood := _mean_colour(_ledge_rows(Platform.Style.PLANK))
	var stone := _mean_colour(_ledge_rows(Platform.Style.PRISON))
	assert_gt(wood.r, wood.b + 0.1, "the planks are brown wood: %s" % wood)
	assert_gt(stone.b, stone.r, "the prison stone is cool grey-blue: %s" % stone)


func test_a_plank_ledge_has_gaps_between_its_boards() -> void:
	# A gap is a column of see-through pixels across a board's whole face, where one board's end meets the next.
	var rows := _ledge_rows(Platform.Style.PLANK)
	var gaps := 0
	for x in rows.get_width():
		var run := 0
		for y in rows.get_height():
			run = run + 1 if rows.get_pixel(x, y).a < 0.5 else 0
			if run == BOARD_FACE:
				gaps += 1
	assert_gte(gaps, 2, "the boards on a ledge show gaps where they meet")


func test_the_prison_backdrop_has_no_sky() -> void:
	assert_true(ResourceLoader.exists(PRISON_BACKDROP), "the prison backdrop scene should exist")
	var backdrop: Node = load(PRISON_BACKDROP).instantiate()
	add_child_autofree(backdrop)
	assert_true(backdrop is Backdrop)
	assert_null(backdrop.find_child("Sky", true, false))
	assert_null(backdrop.find_child("Sun", true, false))
	var layers := backdrop.get_children().filter(func(child: Node) -> bool: return child is Parallax2D)
	assert_gte(layers.size(), 2)
	for layer: Node in layers:
		var sprites := layer.get_children().filter(func(child: Node) -> bool: return child is Sprite2D)
		assert_gt(sprites.size(), 0, "%s should hold its art" % layer.name)
		for sprite: Sprite2D in sprites:
			assert_not_null(sprite.texture, "%s/%s should load its art" % [layer.name, sprite.name])


func test_the_prison_backdrop_tints_its_rock_and_layers() -> void:
	var backdrop: Backdrop = load(PRISON_BACKDROP).instantiate()
	add_child_autofree(backdrop)
	backdrop.set_tint(Color(0.5, 0.4, 0.6))
	assert_eq((backdrop.get_node(backdrop.fill) as CanvasItem).modulate, Color(0.5, 0.4, 0.6))
	for child in backdrop.get_children():
		if child is Parallax2D:
			assert_eq((child as CanvasItem).modulate, Color(0.5, 0.4, 0.6))


func test_darkness_tints_the_level_but_not_the_hud() -> void:
	var level: Level = MainScene.instantiate()
	level.darkness = 0.5
	add_child_autofree(level)
	var tints := _tints(level)
	assert_eq(tints.size(), 1, "a dark level should add one CanvasModulate")
	if tints.size() == 1:
		assert_eq(tints[0].color, Color.WHITE.lerp(DARK_TINT, 0.5))
	assert_true(level.get_node("HUD") is CanvasLayer, "the HUD sits on its own canvas layer, out of the tint's reach")


func test_no_darkness_adds_no_tint() -> void:
	var level: Level = MainScene.instantiate()
	add_child_autofree(level)
	assert_eq(level.darkness, 0.0)
	assert_eq(_tints(level).size(), 0)


## The light pool of every lantern in the level.
func _glows(level: Level) -> Array[PointLight2D]:
	var found: Array[PointLight2D] = []
	for lantern in level.get_tree().get_nodes_in_group("lanterns"):
		if level.is_ancestor_of(lantern):
			found.append(lantern.get_node("Glow") as PointLight2D)
	return found


func test_lanterns_cast_light_in_a_dark_level() -> void:
	var level: Level = MainScene.instantiate()
	level.darkness = 0.45
	add_child_autofree(level)
	var glows := _glows(level)
	assert_gt(glows.size(), 0, "the level should have lanterns")
	for glow in glows:
		assert_not_null(glow, "every lantern should have a Glow light")
		if glow:
			assert_true(glow.enabled, "a lantern's light should be on in the dark")


func test_lit_lanterns_burn_brighter_than_drawn_only_in_the_dark() -> void:
	var dark: Level = MainScene.instantiate()
	dark.darkness = 0.4
	add_child_autofree(dark)
	var lit: Level = MainScene.instantiate()
	add_child_autofree(lit)
	for lantern in dark.get_tree().get_nodes_in_group("lanterns"):
		var sprite := lantern as CanvasItem
		if dark.is_ancestor_of(lantern):
			assert_gt(sprite.self_modulate.r, 1.0, "%s should burn brighter than drawn in the dark" % lantern.name)
		elif lit.is_ancestor_of(lantern):
			assert_eq(sprite.self_modulate, Color.WHITE, "%s keeps its drawn colours in a lit level" % lantern.name)


func _glow_energy_at(darkness: float) -> float:
	var level: Level = MainScene.instantiate()
	level.darkness = darkness
	add_child(level)
	var energy := _glows(level)[0].energy
	level.free()
	return energy


func test_darker_levels_have_brighter_lantern_pools() -> void:
	var lighter := _glow_energy_at(0.4)
	var darker := _glow_energy_at(0.6)
	assert_gt(darker, lighter, "a darker level needs a stronger pool to follow")
	assert_almost_eq(lighter, 0.8, 0.05)
	assert_almost_eq(_glow_energy_at(0.9), 1.3, 0.05)


func test_lanterns_cast_no_light_in_a_lit_level() -> void:
	var level: Level = MainScene.instantiate()
	add_child_autofree(level)
	var glows := _glows(level)
	assert_gt(glows.size(), 0, "the level should have lanterns")
	for glow in glows:
		assert_not_null(glow, "every lantern should have a Glow light")
		if glow:
			assert_false(glow.enabled, "a lit level keeps its look: no extra light")


func test_lit_lanterns_shine_through_the_darkness() -> void:
	var lantern: CanvasItem = LanternScene.instantiate()
	add_child_autofree(lantern)
	var material := lantern.material as CanvasItemMaterial
	assert_not_null(material, "a lantern needs its own material to stay lit")
	if material:
		assert_eq(material.light_mode, CanvasItemMaterial.LIGHT_MODE_UNSHADED)
