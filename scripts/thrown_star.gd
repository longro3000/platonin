# ABOUTME: A shuriken from the Roof Stalker's fan: flies in a straight line from his hand to its spot on the street,
# ABOUTME: costing a heart to anyone it passes (a dash slips through), then sticks in the street for a moment and is gone.
class_name ThrownStar
extends Hazard

## Seconds it stays stuck in the street before vanishing.
const STICK_TIME := 0.15
const SPIN_SPEED := 18.0

var _velocity: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _stuck_left: float = -1.0

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	super()
	add_to_group("thrown_stars")
	dash_dodges = true


## Sets it flying from `from` to `to` (both world points) at `speed` pixels per second.
func launch(from: Vector2, to: Vector2, speed: float) -> void:
	global_position = from
	_to = to
	_velocity = (to - from).normalized() * speed
	knock_direction = signf(_velocity.x) if _velocity.x != 0.0 else 0.0


## The point on the street it flies to.
func landing_spot() -> Vector2:
	return _to


func _physics_process(delta: float) -> void:
	super(delta)
	if _stuck_left >= 0.0:
		_stuck_left -= delta
		if _stuck_left < 0.0:
			queue_free()
		return
	var step := _velocity * delta
	if global_position.distance_to(_to) <= step.length():
		global_position = _to
		_stuck_left = STICK_TIME
		set_deferred("monitoring", false)
		_sprite.stop()
		return
	global_position += step
	_sprite.rotation += SPIN_SPEED * delta
