# ABOUTME: A small looping demo on the skill card: Hopmaru runs up, spear charges through a training dummy (which
# ABOUTME: flashes and is tossed back), then stands; built from the real sprite sheets and driven by its own clock.
class_name SkillDemo
extends Control

const HOPMARU_SHEET := preload("res://assets/sprites/hopmaru.png")
const SPEAR_SHEET := preload("res://assets/sprites/spear_thrust.png")
const DUMMY_SHEET := preload("res://assets/sprites/training_dummy.png")
## Column of each Hopmaru frame used, in assets/sprites/hopmaru.png (16px frames).
const IDLE_FRAMES := [0, 1]
const RUN_FRAMES := [2, 3, 4, 5]
const SPEAR_FRAMES := [19, 20]
const PIXEL_SCALE := 3.0
## Seconds of one loop, and when its parts happen.
const LOOP_TIME := 1.8
const RUN_END := 0.45
const CHARGE_END := 0.75
## Where Hopmaru starts, starts the charge and ends it, and where the dummy stands (x inside the demo).
const START_X := 30.0
const CHARGE_X := 80.0
const END_X := 225.0
const DUMMY_X := 165.0
const GROUND_Y := 92.0
## How far ahead of Hopmaru the spear reaches, at this scale.
const SPEAR_REACH := 108.0
const GROUND_COLOR := Color(0.36, 0.25, 0.2)
const ANIM_FPS := 12.0

var _t: float = 0.0
var _playing: bool = false
var _hopmaru: Sprite2D
var _spear: Sprite2D
var _dummy: Sprite2D


func _ready() -> void:
	_hopmaru = _sprite(HOPMARU_SHEET, Vector2(16, 16))
	_spear = _sprite(SPEAR_SHEET, Vector2(40, 16))
	_dummy = _sprite(DUMMY_SHEET, Vector2(16, 24))
	_dummy.position = Vector2(DUMMY_X, GROUND_Y - 12.0 * PIXEL_SCALE)
	_show_frame(0.0)


func play() -> void:
	_t = 0.0
	_playing = true
	_show_frame(0.0)


func stop() -> void:
	_playing = false


func is_playing() -> bool:
	return _playing


func _process(delta: float) -> void:
	if not _playing:
		return
	_t = fmod(_t + delta, LOOP_TIME)
	_show_frame(_t)


func _draw() -> void:
	draw_rect(Rect2(0.0, GROUND_Y, size.x, size.y - GROUND_Y), GROUND_COLOR)


## Poses everything for time t into the loop.
func _show_frame(t: float) -> void:
	var tick := int(t * ANIM_FPS)
	var x := START_X
	var frames: Array = IDLE_FRAMES
	if t < RUN_END:
		x = lerpf(START_X, CHARGE_X, t / RUN_END)
		frames = RUN_FRAMES
	elif t < CHARGE_END:
		x = lerpf(CHARGE_X, END_X, (t - RUN_END) / (CHARGE_END - RUN_END))
		frames = SPEAR_FRAMES
	else:
		x = END_X
	_hopmaru.region_rect = Rect2(16.0 * frames[tick % frames.size()], 0, 16, 16)
	_hopmaru.position = Vector2(x, GROUND_Y - 8.0 * PIXEL_SCALE)
	var charging := frames == SPEAR_FRAMES
	_spear.visible = charging
	_spear.region_rect = Rect2(40.0 * (tick % 2), 0, 40, 16)
	_spear.position = _hopmaru.position + Vector2(20.0 * PIXEL_SCALE, PIXEL_SCALE)
	# The dummy is struck once the spear reaches it: a flash, a toss back the way Hopmaru came, then it settles.
	var struck := t >= RUN_END and x + SPEAR_REACH >= DUMMY_X
	var since := t - (RUN_END + (DUMMY_X - SPEAR_REACH - CHARGE_X) / (END_X - CHARGE_X) * (CHARGE_END - RUN_END))
	var toss := clampf(1.0 - since / 0.6, 0.0, 1.0) if struck else 0.0
	_dummy.modulate = Color(3, 3, 3) if struck and since < 0.08 else Color.WHITE
	_dummy.position = Vector2(DUMMY_X - 36.0 * toss, GROUND_Y - 12.0 * PIXEL_SCALE)
	_dummy.rotation = -0.35 * toss


func _sprite(sheet: Texture2D, frame: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Vector2.ZERO, frame)
	sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite
