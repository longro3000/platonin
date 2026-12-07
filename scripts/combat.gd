# ABOUTME: Shared combat constants and helpers: physics layers, and take_hit(damage, from_direction) on any target.
# ABOUTME: Hopmaru's melee strikes go through melee_hit, naming the attack, for sneak attacks and picky bosses.
class_name Combat
extends RefCounted

## Platforms, walls and the player body live on layer 1.
const WORLD_LAYER := 1
## Targets of the player's attacks (training dummies, enemies) live on layer 3.
const HITTABLE_LAYER := 4
## The player's hurtbox, the target of enemy attacks, lives on layer 4.
const PLAYER_HURTBOX_LAYER := 8
## Solid enemy bodies that block the player's movement live on layer 5 (not projectiles, not enemy probes).
const ENEMY_BODY_LAYER := 16


## Direction (1.0 right, -1.0 left) that pushes something at target_x away from source_x.
## Uses fallback when they are exactly lined up.
static func away_from(source_x: float, target_x: float, fallback: float) -> float:
	if target_x == source_x:
		return fallback
	return signf(target_x - source_x)


## Strikes target with one of Hopmaru's melee attacks, kind naming which: &"slash" (on the ground), &"spin" (in the
## air), &"dash_slash", &"spear_charge" or &"dive_strike". Targets that care which attack struck them (take_strike) are
## told; foes that can be caught unaware (take_melee_hit) decide whether it lands as a sneak attack; everything else
## takes a plain take_hit. Shuriken never come through here.
static func melee_hit(target: Area2D, damage: int, from_direction: float, kind: StringName) -> void:
	if target.has_method("take_strike"):
		target.take_strike(damage, from_direction, kind)
	elif target.has_method("take_melee_hit"):
		target.take_melee_hit(damage, from_direction)
	else:
		target.take_hit(damage, from_direction)
