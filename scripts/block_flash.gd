# ABOUTME: A one-shot steel arc that springs out from a blocked hit toward whoever struck it, then fades and frees
# ABOUTME: itself. Spawned by HitEffects.blocked; kept in the hit_sparks group with the other one-shot hit effects.
class_name BlockFlash
extends Node2D

const LIFETIME := 0.25
const START_RADIUS := 8.0
const END_RADIUS := 24.0
## Half the arc's sweep, in radians.
const HALF_SWEEP := 1.1

## 1.0 to face right (a striker on the right), -1.0 to face left.
var facing: float = 1.0
var color: Color = Color(0.92, 0.96, 1.0)

var _age: float = 0.0


func _ready() -> void:
	add_to_group("hit_sparks")


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / LIFETIME, 0.0, 1.0)
	var radius := lerpf(START_RADIUS, END_RADIUS, t)
	var middle := 0.0 if facing > 0.0 else PI
	draw_arc(Vector2.ZERO, radius, middle - HALF_SWEEP, middle + HALF_SWEEP, 12, Color(color, 1.0 - t), 3.0)
