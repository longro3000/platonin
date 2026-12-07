# ABOUTME: A small looping demo on the skill card for a boss's skill: the spear charge through a tossed training dummy,
# ABOUTME: the dive strike plunging onto it, or the Hook swinging from a ring; real sprite sheets, on its own clock.
class_name SkillDemo
extends Control

const HOPMARU_SHEET := preload("res://assets/sprites/hopmaru.png")
const SPEAR_SHEET := preload("res://assets/sprites/spear_thrust.png")
const DUMMY_SHEET := preload("res://assets/sprites/training_dummy.png")
const RING_SHEET := preload("res://assets/sprites/hook_ring.png")
## Column of each Hopmaru frame used, in assets/sprites/hopmaru.png (16px frames).
const IDLE_FRAMES := [0, 1]
const RUN_FRAMES := [2, 3, 4, 5]
const SPEAR_FRAMES := [19, 20]
const JUMP_FRAMES := [6]
const DIVE_FRAMES := [21, 22]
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
## Dive strike loop: the leap up to above the dummy ends at LEAP_END, the plunge lands at PLUNGE_END, and the burst ring
## grows for BURST_TIME. PEAK is how high the leap rises above Hopmaru's standing height.
const LEAP_END := 0.55
const PLUNGE_END := 0.68
const BURST_TIME := 0.2
const PEAK := 72.0
const BURST_RADIUS := 60.0
const BURST_COLOR := Color(0.85, 0.9, 1.0)
const GROUND_COLOR := Color(0.36, 0.25, 0.2)
const ANIM_FPS := 12.0
## Hook loop: he runs to HOOK_X by HOOK_AT, catches the ring and is reeled in till REELED, swings under it till LET_GO,
## then flies off to land at LAND_X by LAND_AT. The ring (drawn at RING_SCALE) and its center, the rope he swings on,
## and how high the flight arcs over its straight line.
const HOOK_AT := 0.35
const REELED := 0.47
const HOOK_X := 80.0
const LET_GO := 1.0
const LAND_AT := 1.4
const LAND_X := 260.0
const RING_SCALE := 2.0
const RING_AT := Vector2(160.0, 10.0)
const ROPE := 46.0
const FLIGHT_ARC := 44.0
const ROPE_COLOR := Color(0.94, 0.49, 0.34)

var _t: float = 0.0
var _playing: bool = false
var _skill: StringName = &"spear_charge"
var _hopmaru: Sprite2D
var _spear: Sprite2D
var _dummy: Sprite2D
var _ring: Sprite2D


func _ready() -> void:
	_hopmaru = _sprite(HOPMARU_SHEET, Vector2(16, 16))
	_spear = _sprite(SPEAR_SHEET, Vector2(40, 16))
	_dummy = _sprite(DUMMY_SHEET, Vector2(16, 24))
	_dummy.position = Vector2(DUMMY_X, GROUND_Y - 12.0 * PIXEL_SCALE)
	_ring = _sprite(RING_SHEET, Vector2(16, 16))
	# The ring's center sits 4 art pixels above its frame's middle.
	_ring.scale = Vector2(RING_SCALE, RING_SCALE)
	_ring.position = RING_AT + Vector2(0.0, 4.0 * RING_SCALE)
	_show_frame(0.0)


## Starts the loop for a skill: &"spear_charge", &"dive_strike" or &"hook".
func play(which: StringName = &"spear_charge") -> void:
	_skill = which
	_t = 0.0
	_playing = true
	_show_frame(0.0)


func stop() -> void:
	_playing = false


func is_playing() -> bool:
	return _playing


## The skill the demo shows.
func skill() -> StringName:
	return _skill


func _process(delta: float) -> void:
	if not _playing:
		return
	_t = fmod(_t + delta, LOOP_TIME)
	_show_frame(_t)


func _draw() -> void:
	draw_rect(Rect2(0.0, GROUND_Y, size.x, size.y - GROUND_Y), GROUND_COLOR)
	var since_landing := _t - PLUNGE_END
	if _skill == &"dive_strike" and since_landing >= 0.0 and since_landing < BURST_TIME:
		var grow := since_landing / BURST_TIME
		var color := BURST_COLOR
		color.a = 1.0 - grow
		draw_arc(Vector2(DUMMY_X, GROUND_Y), BURST_RADIUS * grow, PI, TAU, 24, color, 3.0)
	if _skill == &"hook" and _t >= HOOK_AT and _t < LET_GO:
		draw_line(_hopmaru.position, RING_AT, ROPE_COLOR, 2.0)


## Poses everything for time t into the loop.
func _show_frame(t: float) -> void:
	_ring.visible = _skill == &"hook"
	_dummy.visible = _skill != &"hook"
	if _skill == &"dive_strike":
		_show_dive_strike(t)
	elif _skill == &"hook":
		_show_hook(t)
	else:
		_show_spear_charge(t)
	queue_redraw()


## Hopmaru runs up, hooks the ring, swings under it to the far side, lets go and flies off to land past it.
func _show_hook(t: float) -> void:
	var tick := int(t * ANIM_FPS)
	var stand_y := GROUND_Y - 8.0 * PIXEL_SCALE
	var catch := Vector2(HOOK_X, stand_y)
	var start_angle := atan2(catch.x - RING_AT.x, catch.y - RING_AT.y)
	var at := Vector2(lerpf(START_X, HOOK_X, clampf(t / HOOK_AT, 0.0, 1.0)), stand_y)
	var frames: Array = RUN_FRAMES
	if t >= HOOK_AT and t < REELED:
		at = catch.lerp(RING_AT + ROPE * Vector2(sin(start_angle), cos(start_angle)), (t - HOOK_AT) / (REELED - HOOK_AT))
		frames = JUMP_FRAMES
	elif t >= REELED and t < LET_GO:
		var angle := start_angle * cos(PI * (t - REELED) / (LET_GO - REELED))
		at = RING_AT + ROPE * Vector2(sin(angle), cos(angle))
		frames = JUMP_FRAMES
	elif t >= LET_GO and t < LAND_AT:
		var from := RING_AT + ROPE * Vector2(sin(-start_angle), cos(-start_angle))
		var k := (t - LET_GO) / (LAND_AT - LET_GO)
		at = from.lerp(Vector2(LAND_X, stand_y), k) + Vector2(0.0, -4.0 * FLIGHT_ARC * k * (1.0 - k))
		frames = JUMP_FRAMES
	elif t >= LAND_AT:
		at = Vector2(LAND_X, stand_y)
		frames = IDLE_FRAMES
	_hopmaru.region_rect = Rect2(16.0 * frames[tick % frames.size()], 0, 16, 16)
	_hopmaru.position = at
	_spear.visible = false


## Hopmaru leaps from the start up over the dummy, plunges straight onto it (a flash, a squash, the burst ring), stands.
func _show_dive_strike(t: float) -> void:
	var tick := int(t * ANIM_FPS)
	var stand_y := GROUND_Y - 8.0 * PIXEL_SCALE
	var at := Vector2(DUMMY_X, stand_y)
	var frames: Array = IDLE_FRAMES
	if t < LEAP_END:
		var k := t / LEAP_END
		at = Vector2(lerpf(START_X, DUMMY_X, k), stand_y - PEAK * (1.0 - (1.0 - k) * (1.0 - k)))
		frames = JUMP_FRAMES
	elif t < PLUNGE_END:
		at.y = lerpf(stand_y - PEAK, stand_y, (t - LEAP_END) / (PLUNGE_END - LEAP_END))
		frames = DIVE_FRAMES
	_hopmaru.region_rect = Rect2(16.0 * frames[tick % frames.size()], 0, 16, 16)
	_hopmaru.position = at
	_spear.visible = false
	var since := t - PLUNGE_END
	var struck := since >= 0.0
	_dummy.modulate = Color(3, 3, 3) if struck and since < 0.08 else Color.WHITE
	var squash := clampf(1.0 - since / 0.3, 0.0, 1.0) if struck else 0.0
	_dummy.scale = Vector2(PIXEL_SCALE * (1.0 + 0.2 * squash), PIXEL_SCALE * (1.0 - 0.25 * squash))
	_dummy.position = Vector2(DUMMY_X, GROUND_Y - 12.0 * PIXEL_SCALE * (1.0 - 0.25 * squash))
	_dummy.rotation = 0.0


## Hopmaru runs up, spear charges through the dummy (which flashes and is tossed back), then stands.
func _show_spear_charge(t: float) -> void:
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
	_dummy.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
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
