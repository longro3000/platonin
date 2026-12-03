# ABOUTME: Tunable numbers for the katana slash and shuriken throw.
# ABOUTME: Edit resources/combat_tuning.tres to change how combat feels without touching code.
class_name CombatTuning
extends Resource

## Katana damage per hit.
@export var slash_damage: int = 2
## Seconds the katana hitbox is live after a slash starts.
@export var slash_active_time: float = 0.12
## Seconds before the next slash is allowed.
@export var slash_cooldown: float = 0.3
## Seconds the slash pose is shown on Hopmaru.
@export var slash_pose_time: float = 0.2

## Shuriken damage per hit.
@export var shuriken_damage: int = 1
## Shuriken flight speed in pixels per second.
@export var shuriken_speed: float = 700.0
## Distance a shuriken flies before vanishing (the player is 32px, so 256 is 8 character lengths).
@export var shuriken_range: float = 256.0
## Seconds before the next throw is allowed.
@export var throw_cooldown: float = 0.35
## Seconds the throw pose is shown on Hopmaru.
@export var throw_pose_time: float = 0.15

## Player hearts.
@export var player_max_hp: int = 5
## Seconds the player cannot be hurt again after a hit.
@export var invulnerable_time: float = 1.0
## Seconds the player loses control after a hit.
@export var hurt_stun_time: float = 0.25
## Velocity applied when hurt: x away from the attack, y upward (negative).
@export var knockback: Vector2 = Vector2(220, -280)
## Seconds after a hit during which the player can walk through enemies (kept up while still inside one).
@export var pass_through_time: float = 0.5
