# ABOUTME: Tunable numbers for an enemy type: health, attack kind, reach, and attack-cycle timing.
# ABOUTME: resources/samurai_tuning.tres and resources/archer_tuning.tres hold the shipped values.
class_name EnemyTuning
extends Resource

enum AttackKind { MELEE, RANGED }

@export var max_hp: int = 4
@export var attack_kind: AttackKind = AttackKind.MELEE
@export var damage: int = 1
## Horizontal distance to the player that triggers an attack.
@export var attack_range: float = 56.0
## Vertical distance to the player still counted as in reach.
@export var vertical_reach: float = 40.0
## Horizontal distance within which the enemy turns to face the player.
@export var sight_range: float = 400.0
## Telegraph: seconds between noticing the player and striking.
@export var windup_time: float = 0.5
## Seconds the melee hitbox stays live after striking.
@export var active_time: float = 0.15
## Seconds of rest after an attack before the next wind-up.
@export var cooldown: float = 0.9
## Seconds a hit knocks this enemy out of its wind-up (0 = armored, never interrupted).
@export var stagger_time: float = 0.0
## Ranged only: arrow speed in pixels per second.
@export var projectile_speed: float = 420.0
## Ranged only: distance an arrow flies before vanishing.
@export var projectile_range: float = 400.0
