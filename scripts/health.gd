# ABOUTME: Hit points with optional invulnerability frames after each hit.
# ABOUTME: Pure logic shared by the player (with i-frames) and enemies (without).
class_name Health
extends RefCounted

var max_hp: int
var hp: int
## Seconds of invulnerability after taking damage (0 for none).
var invulnerable_time: float

var _invulnerable_timer: float = 0.0


func _init(maximum: int, invulnerable_seconds: float = 0.0) -> void:
	max_hp = maximum
	hp = maximum
	invulnerable_time = invulnerable_seconds


## Applies damage unless dead or invulnerable. Returns whether the damage landed.
func apply_damage(amount: int) -> bool:
	if is_dead() or is_invulnerable():
		return false
	hp = maxi(hp - amount, 0)
	_invulnerable_timer = invulnerable_time
	return true


func tick(delta: float) -> void:
	_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)


func is_dead() -> bool:
	return hp <= 0


func is_invulnerable() -> bool:
	return _invulnerable_timer > 0.0


func reset() -> void:
	hp = max_hp
	_invulnerable_timer = 0.0
