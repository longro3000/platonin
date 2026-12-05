# ABOUTME: A roof tile from the Roof Stalker's tile rain: its shadow grows on the street for the warning time while the
# ABOUTME: tile falls in from above, then it strikes only as it lands (a dash slips through) and shatters.
class_name TileDrop
extends Hazard

## Seconds of the warning the tile spends visibly falling, and how far above the street it starts.
const FALL_TIME := 0.25
const FALL_HEIGHT := 360.0
## Seconds the landing can hurt.
const STRIKE_TIME := 0.1
const SHADOW_WIDTH := 36.0
const SHADOW_COLOR := Color(0.05, 0.04, 0.1, 0.55)

var _warning: float = 1.0
var _left: float = -1.0
var _strike_left: float = 0.0

@onready var _tile: Sprite2D = $Tile


func _ready() -> void:
	super()
	add_to_group("tile_drops")
	dash_dodges = true
	monitoring = false
	_tile.visible = false


## Starts the warning: the tile lands `warning` seconds from now.
func drop(warning: float) -> void:
	_warning = warning
	_left = warning


## Seconds until it lands (0 once it has).
func time_left() -> float:
	return maxf(_left, 0.0)


func is_striking() -> bool:
	return _strike_left > 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if _left > 0.0:
		_left -= delta
		_tile.visible = _left < FALL_TIME
		var fall := clampf(_left / FALL_TIME, 0.0, 1.0)
		_tile.position.y = -16.0 - FALL_HEIGHT * fall * fall
		if _left <= 0.0:
			_land()
	elif _strike_left > 0.0:
		_strike_left -= delta
		if _strike_left <= 0.0:
			queue_free()
	queue_redraw()


func _land() -> void:
	_tile.visible = false
	set_deferred("monitoring", true)
	_strike_left = STRIKE_TIME
	HitEffects.sparks(get_parent(), global_position + Vector2(0, -8), 0.0, Color(0.4, 0.5, 0.9), 10)
	HitEffects.shake(get_tree(), 0.15)


## The shadow: a flat dark patch on the street that widens and darkens as the tile comes down.
func _draw() -> void:
	if _left <= 0.0:
		return
	var t := 1.0 - clampf(_left / _warning, 0.0, 1.0)
	var width := SHADOW_WIDTH * (0.4 + 0.6 * t)
	var color := SHADOW_COLOR
	color.a *= 0.4 + 0.6 * t
	draw_rect(Rect2(-width / 2.0, -4.0, width, 4.0), color)
