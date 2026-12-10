# ABOUTME: A breakable wall: a solid, visibly cracked block in the style of the walls around it, with rubble at its foot.
# ABOUTME: Two katana hits or one Dive Strike crumble it into the dark passage behind; shuriken only clink off it.
@tool
class_name BreakableWall
extends StaticBody2D

signal broken

## Katana hits it takes to break; a Dive Strike takes them all at once.
const HITS_TO_BREAK := 2
## Melee moves that each count as one hit. Anything else (a Hook strike) only clinks, like a shuriken.
const BLADE_KINDS: Array[StringName] = [&"slash", &"spin", &"dash_slash", &"spear_charge"]
const DIVE_KIND := &"dive_strike"
## The face is the surrounding wall's tiles, a little warmer, so it stands apart from the wall around it.
const FACE_TINT := Color(1.0, 0.86, 0.74)
## Bold cracks: how many show on an intact wall, how many each landed hit adds, and how they look.
const CRACK_COUNT := 3
const CRACKS_PER_HIT := 2
const CRACK_STEPS := 5
const CRACK_COLOR := Color(0.05, 0.04, 0.08, 0.85)
const CRACK_WIDTH := 3.0
## A lit edge beside each crack and under each chip, so they show on dark tiles (cave, temple) as well as light ones.
const EDGE_COLOR := Color(1.0, 0.9, 0.75, 0.55)
const EDGE_WIDTH := 2.0
const EDGE_OFFSET := Vector2(2.5, 0.0)
## Missing chips: a few dark gaps knocked out of the face, in the passage's own colour.
const CHIP_COLOR := Color(0.08, 0.07, 0.14)
const CHIP_MIN := 3
const CHIP_MAX := 4
## A landed hit shakes the face this far, for this long, and puffs dust of this colour.
const SHAKE_PX := 4.0
const SHAKE_TIME := 0.12
const DUST_COLOR := Color(0.72, 0.66, 0.58)
## What a wall may hide: a level's gate, a secret heart, or a shortcut.
const HIDDEN_THINGS: Array[StringName] = [&"gate", &"secret", &"shortcut"]
## A shuriken's clink.
const CLINK_COLOR := Color(0.62, 0.64, 0.68)

@export var size: Vector2 = Vector2(160, 64):
	set(value):
		size = value
		if is_node_ready():
			_apply_size()
@export var style: Platform.Style = Platform.Style.STONE:
	set(value):
		style = value
		_redraw_face()
## Matches the tile_offset of the wall it is cut from, so the bricks line up.
@export var tile_offset: Vector2 = Vector2.ZERO:
	set(value):
		tile_offset = value
		_redraw_face()
## A block in a floor, broken from above by a Dive Strike: its rubble sits on top instead of at its foot.
@export var floor_block: bool = false:
	set(value):
		floor_block = value
		if is_node_ready():
			_apply_size()
## What lies behind it: one of HIDDEN_THINGS.
@export var hides: StringName = &"shortcut"

var _hits_left: int = HITS_TO_BREAK
var _shake_left: float = 0.0

@onready var _face: Node2D = $Face
@onready var _rubble: Sprite2D = $Rubble
@onready var _inside: ColorRect = $Inside
@onready var _hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	_face.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_face.self_modulate = FACE_TINT
	_rubble.self_modulate = FACE_TINT
	_face.draw.connect(_draw_face)
	_apply_size()
	if hides not in HIDDEN_THINGS:
		push_error("%s hides %s, not one of %s" % [name, hides, HIDDEN_THINGS])


func is_broken() -> bool:
	return _hits_left == 0


func hits_left() -> int:
	return _hits_left


## A melee hit: blades take one hit each, a Dive Strike takes them all; anything else clinks.
func take_strike(_damage: int, from_direction: float, kind: StringName) -> void:
	if is_broken():
		return
	if kind == DIVE_KIND:
		_land_hits(HITS_TO_BREAK, from_direction)
	elif kind in BLADE_KINDS:
		_land_hits(1, from_direction)
	else:
		_clink(from_direction)


## Shuriken and other plain hits: a clink of sparks, and nothing else.
func take_hit(_damage: int, from_direction: float = 0.0) -> void:
	if is_broken():
		return
	_clink(from_direction)


## The cracks drawn on its face, in its own coordinates (centered). An intact wall shows CRACK_COUNT running down from
## near its top; each landed hit adds CRACKS_PER_HIT more running up from its foot. The same every time for a given
## size and hits taken, and a hit only adds lines, so they never flicker.
func crack_lines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(size)
	var half := size / 2.0
	var count := CRACK_COUNT + CRACKS_PER_HIT * (HITS_TO_BREAK - _hits_left)
	for i in count:
		var from_top := i < CRACK_COUNT
		var slots := CRACK_COUNT if from_top else CRACKS_PER_HIT * HITS_TO_BREAK
		var slot := i if from_top else i - CRACK_COUNT
		# Cracks from the foot sit between the ones from the top, so later hits split the face further.
		var share := (slot + (0.5 if from_top else 0.75)) / slots
		var x := -half.x + size.x * share + rng.randf_range(-0.12, 0.12) * size.x / slots
		x = clampf(x, -half.x, half.x)
		var y := -half.y + rng.randf_range(0.05, 0.2) * size.y
		if not from_top:
			y = half.y - rng.randf_range(0.05, 0.2) * size.y
		var line := PackedVector2Array([Vector2(x, y)])
		var step := size.y * rng.randf_range(0.5, 0.75) / CRACK_STEPS
		for s in CRACK_STEPS:
			x = clampf(x + rng.randf_range(-8.0, 8.0), -half.x, half.x)
			y = clampf(y + (step if from_top else -step), -half.y, half.y)
			line.append(Vector2(x, y))
		lines.append(line)
	return lines


## The dark missing chips on its face, in its own coordinates (centered), snapped to the art's 2px grid. The same
## every time for a given size.
func chip_rects() -> Array[Rect2]:
	var chips: Array[Rect2] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(size) + 1
	var half := size / 2.0
	var count := rng.randi_range(CHIP_MIN, CHIP_MAX)
	for i in count:
		var side := float(rng.randi_range(3, 5) * 2)
		var x := -half.x + size.x * (i + 0.5) / count + rng.randf_range(-0.25, 0.25) * size.x / count - side / 2.0
		var y := -half.y + rng.randf_range(0.15, 0.85) * size.y - side / 2.0
		x = clampf(x, -half.x, half.x - side)
		y = clampf(y, -half.y, half.y - side)
		chips.append(Rect2(Vector2(snappedf(x, 2.0), snappedf(y, 2.0)), Vector2(side, side)))
	return chips


func _process(delta: float) -> void:
	if _shake_left <= 0.0:
		return
	_shake_left = maxf(_shake_left - delta, 0.0)
	var strength := SHAKE_PX * _shake_left / SHAKE_TIME
	_face.position = Vector2(randf_range(-strength, strength), 0.0) if _shake_left > 0.0 else Vector2.ZERO


func _land_hits(hits: int, from_direction: float) -> void:
	_hits_left = maxi(_hits_left - hits, 0)
	HitEffects.sparks(get_parent(), global_position, from_direction, DUST_COLOR)
	if is_broken():
		_crumble(from_direction)
		return
	_shake_left = SHAKE_TIME
	_redraw_face()


func _clink(from_direction: float) -> void:
	HitEffects.sparks(get_parent(), global_position, -from_direction, CLINK_COLOR, 5)


func _crumble(from_direction: float) -> void:
	remove_from_group("cover")
	remove_from_group("breakable_walls")
	$CollisionShape2D.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitorable", false)
	_shake_left = 0.0
	_face.hide()
	_rubble.hide()
	_inside.show()
	HitEffects.sparks(get_parent(), global_position, from_direction, DUST_COLOR, 24)
	HitEffects.shake(get_tree(), 0.2)
	broken.emit()


func _apply_size() -> void:
	var body_shape := RectangleShape2D.new()
	body_shape.size = size
	$CollisionShape2D.shape = body_shape
	var hurt_shape := RectangleShape2D.new()
	hurt_shape.size = size
	$Hurtbox/CollisionShape2D.shape = hurt_shape
	_inside.position = -size / 2.0
	_inside.size = size
	var half_rubble := _rubble.get_rect().size.y * _rubble.scale.y / 2.0
	_rubble.position = Vector2(0.0, -size.y / 2.0 - half_rubble if floor_block else size.y / 2.0 - half_rubble)
	_redraw_face()


func _redraw_face() -> void:
	if is_node_ready():
		_face.queue_redraw()


func _draw_face() -> void:
	Platform.draw_tiles(_face, size, style, tile_offset)
	_face.draw_set_transform(Vector2.ZERO)
	for chip in chip_rects():
		_face.draw_rect(chip, CHIP_COLOR)
		_face.draw_rect(Rect2(chip.position + Vector2(0.0, chip.size.y), Vector2(chip.size.x + EDGE_WIDTH, EDGE_WIDTH)),
			EDGE_COLOR)
		_face.draw_rect(Rect2(chip.position + Vector2(chip.size.x, 0.0), Vector2(EDGE_WIDTH, chip.size.y)), EDGE_COLOR)
	for line in crack_lines():
		var edge := PackedVector2Array()
		for point in line:
			edge.append(point + EDGE_OFFSET)
		_face.draw_polyline(edge, EDGE_COLOR, EDGE_WIDTH)
		_face.draw_polyline(line, CRACK_COLOR, CRACK_WIDTH)
