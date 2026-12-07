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

## Air spin slash: the katana sweeps a full circle around Hopmaru, hitting both sides.
@export var spin_damage: int = 2
## Seconds the spin hitbox stays live.
@export var spin_active_time: float = 0.2
## Seconds the spin pose is shown.
@export var spin_pose_time: float = 0.25
## Radius of the spin hitbox around Hopmaru's center.
@export var spin_radius: float = 44.0
## Every jump or fall allows one air spin; this many seconds airborne unlocks the next.
@export var air_slash_unlock_time: float = 0.4
## Most air spins in one stay in the air.
@export var max_air_slashes: int = 2

## Dash slash: slashing mid-dash strikes twice straight ahead with a longer reach.
@export var dash_slash_damage: int = 2
## Seconds each of the two strikes stays live.
@export var dash_slash_strike_time: float = 0.1
## Seconds between the end of the first strike and the start of the second.
@export var dash_slash_gap: float = 0.08
## Seconds before the katana is ready again after a dash slash.
@export var dash_slash_cooldown: float = 0.5
## Seconds the dash slash pose is shown.
@export var dash_slash_pose_time: float = 0.3
## How far ahead of Hopmaru's center the dash slash reaches.
@export var dash_slash_reach: float = 76.0

## Spear charge (learned from the Gate Warden): on the ground, slashing mid-dash starts the dash over and runs the
## Warden's spear through every target in the way, each struck once.
@export var spear_charge_damage: int = 3
## Seconds before the katana is ready again after a spear charge.
@export var spear_charge_cooldown: float = 0.6
## How far ahead of Hopmaru's center the spear reaches.
@export var spear_charge_reach: float = 72.0
## How far a struck foe is tossed back behind him, the way he came (it never leaves its floor).
@export var spear_charge_shove: float = 48.0

## Dive strike (learned from Tsukikage): Down + C in the air plunges straight down, striking each target it meets once,
## then bursts around Hopmaru's feet as he lands.
@export var dive_strike_speed: float = 700.0
@export var dive_strike_damage: int = 3
## Reach of the landing burst around his feet, and its damage.
@export var dive_burst_radius: float = 48.0
@export var dive_burst_damage: int = 2
## Seconds the landing pose holds, and before the katana is ready again after landing.
@export var dive_strike_land_time: float = 0.15
@export var dive_strike_cooldown: float = 0.3

## Shuriken damage per hit.
@export var shuriken_damage: int = 1
## Damage the Hook's strike does to a foe it pulls Hopmaru to.
@export var hook_strike_damage: int = 2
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
