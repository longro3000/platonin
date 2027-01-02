# ABOUTME: Mist over parts of a level: opaque, pale grey-violet and slowly drifting over its rects, with clear circles
# ABOUTME: around Hopmaru and every lit lantern; a foe it hides shows only a faint pair of eyes. Draws over the level, under the HUD.
class_name Mist
extends Node2D

## Keep in step with MAX_RECTS and MAX_HOLES in shaders/mist.gdshader.
const MAX_RECTS := 32
const MAX_HOLES := 64
## Over its rects the mist is fully opaque, so nothing it hides shows through; its swirls drift between these colours.
const MIST_COLOR := Color(0.68, 0.66, 0.76, 1.0)
const SWIRL_COLOR := Color(0.82, 0.8, 0.9, 1.0)
## How far, in pixels, the mist fades out past its rects' edges, and back in past a clear circle's radius: from
## WISP_MIN to WISP_MAX times FEATHER, as its swirls change.
const FEATHER := 32.0
const WISP_MIN := 0.6
const WISP_MAX := 1.4
## How fast its swirls drift, in pixels a second, and how big one is.
const DRIFT_SPEED := 9.0
const SWIRL_SIZE := 160.0
## Above every sprite, tile, foe and hit effect of the level (damage numbers draw at 20); the HUD is its own canvas
## layer, above the level's canvas.
const MIST_Z := 50
## A hidden foe's eyes: two faint pale slits EYE_GAP apart, each in a dim glow, on a soft smudge of shadow that fades
## out over SHADE_RINGS rings.
const EYE_GAP := 7.0
const EYE_SIZE := Vector2(3, 2)
const EYE_COLOR := Color(0.9, 0.94, 1.0, 0.75)
const GLOW_RADIUS := 3.0
const GLOW_COLOR := Color(0.85, 0.9, 1.0, 0.2)
const SHADE_RADIUS := 11.0
const SHADE_RINGS := 6
const SHADE_COLOR := Color(0.3, 0.28, 0.38, 0.05)

## The mist's rects, in the level's coordinates (the Mist stands at the level's origin).
@export var rects: Array[Rect2] = []

## Where a pair of eyes is drawn this frame: one spot (between the two eyes) per hidden foe.
var _eye_spots: Array[Vector2] = []

@onready var _eyes: Node2D = $Eyes


func _ready() -> void:
	z_index = MIST_Z
	if rects.size() > MAX_RECTS:
		push_error("a mist of %d rects: the mist shader takes at most %d" % [rects.size(), MAX_RECTS])
	if _lanterns().size() + 1 > MAX_HOLES:
		push_error("%d lanterns in the mist: the mist shader takes at most %d holes" % [_lanterns().size(), MAX_HOLES])
	var shader := material as ShaderMaterial
	shader.set_shader_parameter(&"mist_color", MIST_COLOR)
	shader.set_shader_parameter(&"swirl_color", SWIRL_COLOR)
	shader.set_shader_parameter(&"feather", FEATHER)
	shader.set_shader_parameter(&"wisp_min", WISP_MIN)
	shader.set_shader_parameter(&"wisp_max", WISP_MAX)
	shader.set_shader_parameter(&"drift_speed", DRIFT_SPEED)
	shader.set_shader_parameter(&"swirl_size", SWIRL_SIZE)
	var packed := PackedVector4Array()
	for rect in rects.slice(0, MAX_RECTS):
		packed.append(Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	shader.set_shader_parameter(&"rects", packed)
	shader.set_shader_parameter(&"rect_count", packed.size())
	_eyes.draw.connect(_draw_eyes)
	_update()


func _process(_delta: float) -> void:
	_update()


## The clear circles, each a Vector3(x, y, radius) in the level's coordinates: PLAYER_CLEAR around Hopmaru and
## LANTERN_CLEAR around every lit lantern (a brazier always is), one lit mid-run as soon as it is lit.
func holes() -> Array:
	var found := []
	var level := get_parent() as Level
	if level and level.player:
		var at := to_local(level.player.global_position)
		found.append(Vector3(at.x, at.y, MistRules.PLAYER_CLEAR))
	for lantern in _lanterns():
		if lantern.is_lit():
			var at := to_local(lantern.global_position)
			found.append(Vector3(at.x, at.y, MistRules.LANTERN_CLEAR))
	return found


## Whether the mist hides what stands at the (global) point.
func hides(point: Vector2) -> bool:
	return MistRules.hidden(to_local(point), rects, holes())


## How much mist is drawn over the (global) point, 0 to 1, where the wisping edges fade over edge px (see
## MistRules.cover).
func cover(point: Vector2, edge: float = FEATHER) -> float:
	return MistRules.cover(to_local(point), rects, holes(), edge)


## The spots where a pair of eyes is drawn, in the level's coordinates: one per shown foe the mist hides.
func eyes() -> Array[Vector2]:
	return _eye_spots


## The lanterns (lit or not) and braziers in the Mist's level.
func _lanterns() -> Array[Node]:
	var parent := get_parent()
	return get_tree().get_nodes_in_group("lanterns").filter(func(lantern: Node) -> bool:
		return parent.is_ancestor_of(lantern))


## Sends this frame's clear circles to the shader, finds the hidden foes and redraws their eyes.
func _update() -> void:
	var found := holes()
	var packed := PackedVector3Array()
	for hole: Vector3 in found.slice(0, MAX_HOLES):
		packed.append(hole)
	var shader := material as ShaderMaterial
	shader.set_shader_parameter(&"holes", packed)
	shader.set_shader_parameter(&"hole_count", packed.size())
	_eye_spots.clear()
	var parent := get_parent()
	for node in get_tree().get_nodes_in_group("enemies"):
		var foe := node as Enemy
		# A foe not shown (one hiding in the mist until it steps out) shows no eyes either.
		if foe == null or not parent.is_ancestor_of(foe) or foe.health.is_dead() or not foe.is_visible_in_tree():
			continue
		if MistRules.hidden(to_local(foe.global_position), rects, found):
			_eye_spots.append(to_local(MistRules.eye_spot(foe.head(), foe.facing())))
	_eyes.queue_redraw()


## One rect over every rect of the mist and its feathered edges (their wisps reach at most WISP_MAX FEATHER out): the
## shader shapes the mist inside it.
func _draw() -> void:
	if rects.is_empty():
		return
	var bounds := rects[0]
	for rect in rects:
		bounds = bounds.merge(rect)
	draw_rect(bounds.grow(FEATHER * (WISP_MAX + 0.1)), Color.WHITE)


func _draw_eyes() -> void:
	for spot in _eye_spots:
		# Smaller rings stack darker toward the middle, so the smudge has no hard edge.
		for ring in SHADE_RINGS:
			_eyes.draw_circle(spot, SHADE_RADIUS * (1.0 - float(ring) / SHADE_RINGS), SHADE_COLOR)
		for side in [-0.5, 0.5]:
			var eye: Vector2 = spot + Vector2(side * EYE_GAP, 0.0)
			_eyes.draw_circle(eye, GLOW_RADIUS, GLOW_COLOR)
			_eyes.draw_rect(Rect2(eye - EYE_SIZE / 2.0, EYE_SIZE), EYE_COLOR)
