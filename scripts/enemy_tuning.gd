# ABOUTME: Tunable numbers for an enemy type: health, attack kind, reach, sight, movement and attack timing.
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
## Horizontal distance within which the enemy notices the player, then faces and approaches them.
@export var sight_range: float = 400.0
## Vertical distance within which an aware enemy keeps track of the player.
@export var sight_height: float = 120.0
## Vertical distance from its eyes within which an unaware enemy notices the player in front of it. Hopmaru above
## that (dropping in, or jumping high) or behind it goes unnoticed, and his melee hits land as sneak attacks.
@export var eye_line: float = 48.0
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
## Walking speed in pixels per second while patrolling with no player in sight.
@export var patrol_speed: float = 50.0
## How far either side of its starting spot the enemy patrols (0 = stands guard).
@export var patrol_distance: float = 60.0
## Speed in pixels per second when closing in on, or backing away from, the player.
@export var chase_speed: float = 140.0
## Ranged only: while reloading, back away from a player closer than this (0 = never back away).
@export var keep_away: float = 0.0


## A copy whose wind-ups and cooldowns take pace times as long (below 1 is quicker), for a later chapter's tougher foes.
## Health, damage and reach stay the same, so hits and sneak attacks fell them as before.
func paced(pace: float) -> EnemyTuning:
	var copy: EnemyTuning = duplicate()
	copy.windup_time *= pace
	copy.cooldown *= pace
	return copy
