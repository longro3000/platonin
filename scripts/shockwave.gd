# ABOUTME: A shockwave from a boss's slam: a low wave rolling along the floor at a set speed, costing a heart to anyone
# ABOUTME: it reaches (jump it). It is gone once it passes the arena's walls. The node sits at floor level.
class_name Shockwave
extends Hazard

## 1.0 rolling right, -1.0 rolling left.
var direction: float = 1.0
var speed: float = 300.0
var _left: float = -INF
var _right: float = INF

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	super()
	add_to_group("shockwaves")
	_sprite.flip_h = direction < 0.0
	_sprite.play(&"roll")


## Sets it rolling the way dir points, until it passes left or right.
func launch(dir: float, wave_speed: float, left: float, right: float) -> void:
	direction = dir
	speed = wave_speed
	knock_direction = dir
	_left = left
	_right = right


func _physics_process(delta: float) -> void:
	super(delta)
	position.x += direction * speed * delta
	if position.x < _left or position.x > _right:
		queue_free()
