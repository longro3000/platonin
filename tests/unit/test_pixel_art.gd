# ABOUTME: Unit tests for PixelArt, the parser that turns text pixel grids into images.
# ABOUTME: Covers palettes, frame ordering, sprite sheet layout and every validation error.
extends GutTest

const VALID := """
# a tiny 2x2 test sprite
size 2 2
color . transparent
color R ff0000
color B 0000ff

frame first
R.
.B

frame second
BB
RR
"""


func test_parses_frames_in_file_order() -> void:
	var doc := PixelArt.parse(VALID)
	assert_eq(doc.error, "")
	assert_eq(doc.frame_names, ["first", "second"] as Array[String])


func test_frame_pixels_use_palette_colors() -> void:
	var doc := PixelArt.parse(VALID)
	var img: Image = doc.frames["first"]
	assert_eq(img.get_size(), Vector2i(2, 2))
	assert_eq(img.get_pixel(0, 0), Color(1, 0, 0, 1))
	assert_eq(img.get_pixel(1, 0).a, 0.0, "dot is transparent")
	assert_eq(img.get_pixel(1, 1), Color(0, 0, 1, 1))


func test_sheet_places_frames_left_to_right() -> void:
	var doc := PixelArt.parse(VALID)
	var sheet := PixelArt.build_sheet(doc)
	assert_eq(sheet.get_size(), Vector2i(4, 2))
	assert_eq(sheet.get_pixel(0, 0), Color(1, 0, 0, 1), "first frame top-left")
	assert_eq(sheet.get_pixel(2, 0), Color(0, 0, 1, 1), "second frame top-left")
	assert_eq(sheet.get_pixel(3, 1), Color(1, 0, 0, 1), "second frame bottom-right")


func test_error_when_size_missing() -> void:
	var doc := PixelArt.parse("color R ff0000\nframe a\nR\n")
	assert_string_contains(doc.error, "size")


func test_error_on_unknown_color() -> void:
	var doc := PixelArt.parse("size 2 1\ncolor R ff0000\nframe a\nRX\n")
	assert_string_contains(doc.error, "unknown color 'X'")
	assert_string_contains(doc.error, "frame a")


func test_error_on_wrong_row_width() -> void:
	var doc := PixelArt.parse("size 2 1\ncolor R ff0000\nframe a\nRRR\n")
	assert_string_contains(doc.error, "width 3")


func test_error_on_wrong_row_count() -> void:
	var doc := PixelArt.parse("size 1 2\ncolor R ff0000\nframe a\nR\n")
	assert_string_contains(doc.error, "1 rows")


func test_error_on_duplicate_frame_name() -> void:
	var doc := PixelArt.parse("size 1 1\ncolor R ff0000\nframe a\nR\nframe a\nR\n")
	assert_string_contains(doc.error, "duplicate frame 'a'")


func test_error_when_no_frames() -> void:
	var doc := PixelArt.parse("size 1 1\ncolor R ff0000\n")
	assert_string_contains(doc.error, "no frames")
