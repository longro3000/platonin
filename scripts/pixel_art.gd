# ABOUTME: Parses text pixel-art files (size, palette, named frames of characters) into Images.
# ABOUTME: Also lays parsed frames out left to right as a single sprite sheet image.
class_name PixelArt
extends RefCounted


class Doc:
	extends RefCounted
	var error: String = ""
	var size: Vector2i = Vector2i.ZERO
	var frame_names: Array[String] = []
	var frames: Dictionary = {}


static func parse(text: String) -> Doc:
	var doc := Doc.new()
	var palette := {}
	var current := ""
	var rows: Array[String] = []

	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var parts := line.split(" ", false)
		match parts[0]:
			"size":
				doc.size = Vector2i(int(parts[1]), int(parts[2]))
			"color":
				palette[parts[1]] = Color.TRANSPARENT if parts[2] == "transparent" else Color.html(parts[2])
			"frame":
				if current != "" and not _finish_frame(doc, current, rows, palette):
					return doc
				current = parts[1]
				rows = []
				if doc.frames.has(current) or doc.frame_names.has(current):
					doc.error = "duplicate frame '%s'" % current
					return doc
			_:
				rows.append(line)

	if current == "":
		doc.error = "no frames defined"
		return doc
	_finish_frame(doc, current, rows, palette)
	return doc


static func build_sheet(doc: Doc) -> Image:
	var sheet := Image.create_empty(doc.size.x * doc.frame_names.size(), doc.size.y, false, Image.FORMAT_RGBA8)
	for i in doc.frame_names.size():
		var frame: Image = doc.frames[doc.frame_names[i]]
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, doc.size), Vector2i(i * doc.size.x, 0))
	return sheet


static func _finish_frame(doc: Doc, name: String, rows: Array[String], palette: Dictionary) -> bool:
	if doc.size == Vector2i.ZERO:
		doc.error = "missing 'size' line before frame '%s'" % name
		return false
	if rows.size() != doc.size.y:
		doc.error = "frame %s has %d rows, expected %d" % [name, rows.size(), doc.size.y]
		return false

	var img := Image.create_empty(doc.size.x, doc.size.y, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row := rows[y]
		if row.length() != doc.size.x:
			doc.error = "frame %s row %d has width %d, expected %d" % [name, y, row.length(), doc.size.x]
			return false
		for x in row.length():
			var key := row[x]
			if not palette.has(key):
				doc.error = "frame %s row %d: unknown color '%s'" % [name, y, key]
				return false
			img.set_pixel(x, y, palette[key])

	doc.frame_names.append(name)
	doc.frames[name] = img
	return true
