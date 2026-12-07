# ABOUTME: A shimmering steel shell around a guarded foe: shown while its guard is up (every katana strike would be
# ABOUTME: blocked), flashing white with HitEffects.blocked when a hit strikes it. Any foe with a guard can carry one.
class_name GuardAura
extends Node2D

## Seconds the shell takes to fade in when the guard goes up, and out when it drops.
const FADE_TIME := 0.12
## Seconds a block's white flash takes to die away.
const FLASH_TIME := 0.25
## Shimmers per second while the guard is up.
const PULSE_RATE := 2.5
const FLASH_COLOR := Color(1.0, 1.0, 1.0)
## A dark rim under the bright outline keeps the shell readable on pale mist and dark stone alike.
const RIM_COLOR := Color(0.08, 0.12, 0.26, 0.7)

## The shell's width and height, centered on the foe.
@export var size: Vector2 = Vector2(44.0, 56.0)
@export var color: Color = Color(0.55, 0.8, 1.0)
## True while the foe's guard is up; the shell fades in and out to match.
@export var guarded: bool = false

var _shown: float = 0.0
var _flash: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_apply()


func _process(delta: float) -> void:
	_time += delta
	_shown = move_toward(_shown, 1.0 if guarded else 0.0, delta / FADE_TIME)
	_flash = move_toward(_flash, 0.0, delta / FLASH_TIME)
	_apply()
	if visible:
		queue_redraw()


## A hit struck the guard and did no damage: the shell flashes (showing even with the guard down, so it is clear what
## stopped the hit) and HitEffects.blocked plays in effects_parent. from_direction is the way the hit pushed.
func block(effects_parent: Node, from_direction: float) -> void:
	_flash = 1.0
	_apply()
	HitEffects.blocked(effects_parent, global_position, from_direction)


## How bright the shell's block flash still is, 1.0 just struck down to 0.0.
func flash_amount() -> float:
	return _flash


func _apply() -> void:
	modulate.a = maxf(_shown, _flash)
	visible = modulate.a > 0.0


## A six-sided shell, faintly filled, its outline shimmering over a dark rim, turning white as it flashes.
func _draw() -> void:
	var w := size.x / 2.0
	var h := size.y / 2.0
	var shell := PackedVector2Array([Vector2(0, -h), Vector2(w, -h * 0.5), Vector2(w, h * 0.5), Vector2(0, h),
		Vector2(-w, h * 0.5), Vector2(-w, -h * 0.5)])
	var shimmer := 0.5 + 0.5 * sin(_time * TAU * PULSE_RATE)
	var tint := color.lerp(FLASH_COLOR, _flash)
	draw_colored_polygon(shell, Color(tint, 0.18 + 0.25 * _flash))
	shell.append(shell[0])
	var width := 3.0 + 2.0 * _flash
	draw_polyline(shell, RIM_COLOR, width + 3.0)
	draw_polyline(shell, Color(tint, lerpf(0.7, 1.0, shimmer)), width)
