# ABOUTME: Shared combat constants: physics layers for attacks and the method name targets implement.
# ABOUTME: Anything with take_hit(damage: int, from_direction: float) on a target layer can be struck.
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
