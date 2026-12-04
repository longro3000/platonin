# ABOUTME: Pure rule for how many spin slashes Hopmaru gets per stay in the air: one right after leaving the ground,
# ABOUTME: one more for each air_slash_unlock_time airborne, up to max_air_slashes; landing starts a fresh count.
class_name AirSlashes
extends RefCounted

var tuning: CombatTuning

var _airborne: bool = false
var _airtime: float = 0.0
var _used: int = 0


func _init(combat_tuning: CombatTuning) -> void:
	tuning = combat_tuning


func tick(delta: float, on_floor: bool) -> void:
	if on_floor:
		_airborne = false
		_airtime = 0.0
		_used = 0
		return
	_airborne = true
	_airtime += delta


## Air slashes earned so far in this stay in the air (0 on the ground).
func allowed() -> int:
	if not _airborne:
		return 0
	var earned := 1 + int(_airtime / tuning.air_slash_unlock_time)
	return mini(earned, tuning.max_air_slashes)


func can_use() -> bool:
	return _used < allowed()


## Spends an air slash if one is available. Returns whether it did.
func try_use() -> bool:
	if not can_use():
		return false
	_used += 1
	return true
