# ABOUTME: The temple monk: a samurai with a long glaive whose guard (MonkGuard) blocks what strikes his front while he is
# ABOUTME: aware. The Hook and the dive strike get through, and a Hook strike breaks his guard for a moment.
class_name TempleMonk
extends Enemy

## Seconds of broken guard left after a Hook strike.
var _guard_broken_left: float = 0.0
## True while a hit that passed the guard runs through Enemy.take_melee_hit, so take_hit doesn't guard it again.
var _passing_strike: bool = false
## Whether the last strike on him was blocked: the spear charge shoves right after striking, so this tells it apart.
## The shove that follows uses it up.
var _last_strike_blocked: bool = false

## His tuning with the monk's own numbers (tuning, typed as his).
var monk_tuning: TempleMonkTuning:
	get:
		return tuning as TempleMonkTuning

@onready var _aura: GuardAura = $GuardAura


func _physics_process(delta: float) -> void:
	_guard_broken_left = maxf(_guard_broken_left - delta, 0.0)
	super._physics_process(delta)
	_aura.guarded = is_guarded() and not health.is_dead()


## True while his guard is up: he has noticed Hopmaru and it isn't broken.
func is_guarded() -> bool:
	return not is_unaware() and _guard_broken_left <= 0.0


## Hopmaru's melee attacks strike here (Combat.melee_hit) with the kind of attack. His guard blocks what it can; the
## Hook breaks it; everything else lands as it would on any foe, a sneak attack when he is unaware.
func take_strike(damage: int, from_direction: float, kind: StringName) -> void:
	_last_strike_blocked = _blocks(kind, from_direction)
	if _last_strike_blocked:
		_aura.block(get_parent(), from_direction)
		return
	if MonkGuard.breaks_guard(kind):
		_guard_broken_left = monk_tuning.guard_break_time
		brain.stagger(monk_tuning.guard_break_time)
	_passing_strike = true
	take_melee_hit(damage, from_direction)
	_passing_strike = false


## A hit that didn't come through take_strike is a shuriken, which his guard blocks from the front.
func take_hit(damage: int, from_direction: float = 0.0, sneak: bool = false) -> void:
	if not _passing_strike and _blocks(&"shuriken", from_direction):
		_aura.block(get_parent(), from_direction)
		return
	super.take_hit(damage, from_direction, sneak)


## A blocked spear charge doesn't shove him: the shove that follows a blocked strike is ignored.
func shove(direction: float, distance: float) -> void:
	var blocked := _last_strike_blocked
	_last_strike_blocked = false
	if blocked:
		return
	super.shove(direction, distance)


func _blocks(kind: StringName, from_direction: float) -> bool:
	return MonkGuard.blocks(kind, from_direction, _facing, not is_unaware(), _guard_broken_left > 0.0)
