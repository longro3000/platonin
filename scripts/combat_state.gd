# ABOUTME: Pure timing rules for player attacks: cooldowns, hit windows (slash, air spin, dash slash, spear charge, dive
# ABOUTME: strike), poses. Has no scene dependencies so it can be unit tested frame by frame.
class_name CombatState
extends RefCounted

var tuning: CombatTuning

var _slash_cooldown: float = 0.0
var _slash_active: float = 0.0
## Which move the live hit window belongs to: &"slash", &"spin", &"dash_slash" or &"spear_charge".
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


## Starts a dash slash (two strikes straight ahead) if the katana is ready. Returns whether it started.
func try_dash_slash() -> bool:
	if _slash_cooldown > 0.0:
		return false
	_slash_cooldown = tuning.dash_slash_cooldown
	_slash_active = _dash_slash_length()
	_katana_move = &"dash_slash"
	_show_pose(&"dash_slash", tuning.dash_slash_pose_time)
	return true


## Starts a spear charge lasting seconds (the dash it rides on) if the katana is ready. Returns whether it started.
func try_spear_charge(seconds: float) -> bool:
	if _slash_cooldown > 0.0:
		return false
	_slash_cooldown = tuning.spear_charge_cooldown
	_slash_active = seconds
	_katana_move = &"spear_charge"
	_show_pose(&"spear_charge", seconds)
	return true


## Starts a dive strike if the katana is ready. It lasts until end_dive_strike (Hopmaru lands). Returns whether it started.
func try_dive_strike() -> bool:
	if _slash_cooldown > 0.0:
		return false
	_slash_cooldown = INF
	_slash_active = INF
	_katana_move = &"dive_strike"
	_show_pose(&"dive_strike", INF)
	return true


## Ends a dive strike as Hopmaru lands: the pose holds a moment, and the katana is ready after its cooldown.
func end_dive_strike() -> void:
	if not is_dive_striking():
		return
	_slash_active = 0.0
	_slash_cooldown = tuning.dive_strike_cooldown
	_pose_timer = tuning.dive_strike_land_time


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


## True for the whole dash slash, strikes and the gap between them.
func is_dash_slashing() -> bool:
	return _slash_active > 0.0 and _katana_move == &"dash_slash"


## True for the whole spear charge.
func is_spear_charging() -> bool:
	return _slash_active > 0.0 and _katana_move == &"spear_charge"


## True from the start of a dive strike until it is ended.
func is_dive_striking() -> bool:
	return _slash_active > 0.0 and _katana_move == &"dive_strike"


## Index of the dash slash strike that can hit right now (0 or 1), or -1 between strikes or with no dash slash.
func dash_slash_strike() -> int:
	if _slash_active <= 0.0 or _katana_move != &"dash_slash":
		return -1
	var elapsed := _dash_slash_length() - _slash_active
	var period := tuning.dash_slash_strike_time + tuning.dash_slash_gap
	var strike := int(elapsed / period)
	return strike if strike < 2 and elapsed - strike * period < tuning.dash_slash_strike_time else -1


## Two strikes with one gap between them.
func _dash_slash_length() -> float:
	return 2.0 * tuning.dash_slash_strike_time + tuning.dash_slash_gap


## The attack animation to show, or an empty name when no attack pose is active.
func attack_pose() -> StringName:
	return _pose if _pose_timer > 0.0 else &""


func _show_pose(pose: StringName, seconds: float) -> void:
	_pose = pose
	_pose_timer = seconds
