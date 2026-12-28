# ABOUTME: The Super Guard's hurtbox: in group "enemies" while he stands so the Hook can pick him, and judges a Hook strike
# ABOUTME: from above when it was thrown from a ledge higher than his helmet's top; a plain take_hit is a shuriken.
class_name SuperGuardHurtbox
extends StrikeHurtbox

## His health, so the Hook (which skips dead foes) can read it here.
var health: Health:
	get:
		return _guard().health


func _ready() -> void:
	add_to_group("enemies")
	_guard().defeated.connect(func() -> void: remove_from_group("enemies"))


## Hopmaru's melee attacks and the Hook strike here (Combat.melee_hit) with the kind of attack.
func take_strike(damage: int, from_direction: float, kind: StringName) -> void:
	var guard := _guard()
	guard.take_strike(damage, from_direction, kind, kind == &"hook" and _hooked_from_above(guard))


## A hit that didn't come through take_strike is a shuriken.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	take_strike(damage, from_direction, &"shuriken")


## True when Hopmaru threw the Hook standing on a ledge, higher than the guard's helmet: judged where it was thrown
## from, since the pull always ends level with the guard. A Hook thrown off the floor, a plinth or the top of a jump is
## never from above, however high the jump took him.
func _hooked_from_above(guard: SuperGuard) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player != null and player.hook_through() != null and player.hook_caught_from().y < guard.helmet_top()


func _guard() -> SuperGuard:
	return get_parent() as SuperGuard
