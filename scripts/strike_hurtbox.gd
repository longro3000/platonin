# ABOUTME: A Hurtbox for a body that cares which of Hopmaru's attacks struck it (Kagari, who parries ground slashes):
# ABOUTME: forwards take_strike(damage, from_direction, kind) to its parent as well as plain take_hit.
class_name StrikeHurtbox
extends Hurtbox


func take_strike(damage: int, from_direction: float, kind: StringName) -> void:
	get_parent().take_strike(damage, from_direction, kind)
