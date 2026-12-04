# ABOUTME: Pure timing rules for player attacks: cooldowns, the katana (slash or air spin) hit window, and attack poses.
# ABOUTME: Has no scene dependencies so it can be unit tested frame by frame.
class_name CombatState
extends RefCounted

var tuning: CombatTuning

var _slash_cooldown: float = 0.0
var _slash_active: float = 0.0
## Which katana move the live hit window belongs to: &"slash" or &"spin".
var _katana_move: StringName = &""
var _throw_cooldown: float = 0.0
var _pose: StringName = &""
var _pose_timer: float = 0.0


func _init(combat_tuning: CombatTuning) -> void:
	tuning = combat_tuning


func tick(delta: float) -> void:
	_slash_cooldown = maxf(_slash_cooldown - delta, 0.0)
	_slash_active = maxf(_slash_active - delta, 0.0)
	_throw_cooldown = maxf(_throw_cooldown - delta, 0.0)
	_pose_timer = maxf(_pose_timer - delta, 0.0)


## Starts a slash if the katana is ready. Returns whether it started.
func try_slash() -> bool:
	if _slash_cooldown > 0.0:
		return false
	_slash_cooldown = tuning.slash_cooldown
	_slash_active = tuning.slash_active_time
	_katana_move = &"slash"
	_show_pose(&"slash", tuning.slash_pose_time)
	return true


## Starts an air spin if the katana is ready (it shares the slash cooldown). Returns whether it started.
func try_spin() -> bool:
	if _slash_cooldown > 0.0:
		return false
	_slash_cooldown = tuning.slash_cooldown
	_slash_active = tuning.spin_active_time
	_katana_move = &"spin"
	_show_pose(&"spin", tuning.spin_pose_time)
	return true


## Starts a throw if a shuriken is ready. Returns whether it started.
func try_throw() -> bool:
	if _throw_cooldown > 0.0:
		return false
	_throw_cooldown = tuning.throw_cooldown
	_show_pose(&"throw", tuning.throw_pose_time)
	return true


## True while a forward slash can hit.
func is_slashing() -> bool:
	return _slash_active > 0.0 and _katana_move == &"slash"


## True while an air spin can hit.
func is_spinning() -> bool:
	return _slash_active > 0.0 and _katana_move == &"spin"


## The attack animation to show, or an empty name when no attack pose is active.
func attack_pose() -> StringName:
	return _pose if _pose_timer > 0.0 else &""


func _show_pose(pose: StringName, seconds: float) -> void:
	_pose = pose
	_pose_timer = seconds
