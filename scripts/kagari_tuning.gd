# ABOUTME: Kagari the Canopy Hook's own tunable numbers on top of BossTuning: clinging to walls and throwing shuriken
# ABOUTME: waves, swinging ring to ring, the hook charge, and his ground lunges and anti-air slash. kagari_tuning.tres.
class_name KagariTuning
extends BossTuning

## Phase two, then phase three, start once his health falls to these fractions of its maximum.
@export var phase_two_at: float = 2.0 / 3.0
@export var phase_three_at: float = 1.0 / 3.0

@export_group("Wall and shuriken")
## Seconds he clings to a wall before his next move.
@export var cling_time: float = 0.9
## Seconds of tell before each wave of shuriken.
@export var fan_windup: float = 0.5
## The first wave's stars and the second's, and how far apart (degrees) neighbouring stars fly.
@export var small_fan_count: int = 3
@export var big_fan_count: int = 5
@export var fan_spread_degrees: float = 14.0
@export var small_fan_speed: float = 300.0
@export var big_fan_speed: float = 360.0
## Stars fade out this far from his hand: the far side of the clearing is out of their reach.
@export var star_range: float = 560.0
## Seconds between the two waves.
@export var wave_pause: float = 0.6

@export_group("Swing")
## Seconds each leap takes: off his wall to the first ring, and from the last ring onto the other wall.
@export var swing_leap_time: float = 0.2
## Seconds each short arc under a ring takes.
@export var swing_arc_time: float = 0.45
## How high a leap hops above the straight line between its ends.
@export var swing_leap_height: float = 16.0

@export_group("Hook charge")
## Seconds of tell before the hook flies, then while the latched rope draws taut.
@export var hook_windup: float = 0.7
@export var latch_time: float = 0.45
## How fast he charges down the rope, and how close counts as reaching Hopmaru.
@export var charge_speed: float = 520.0
@export var contact_reach: float = 30.0
## Seconds he lies stunned after a dodged charge crashes him, open to a punish.
@export var stun_time: float = 1.5
## Seconds a leap back up to a wall takes, and how high it arcs.
@export var return_time: float = 0.6
@export var return_height: float = 80.0

@export_group("Close combat")
## Seconds the drop from a wall to the floor takes when phase three starts.
@export var drop_time: float = 0.4
## Walking pace toward Hopmaru, and how close he must be to lunge.
@export var stalk_speed: float = 110.0
@export var lunge_range: float = 120.0
@export var lunge_windup: float = 0.5
## How far a lunge carries him, over how long.
@export var lunge_distance: float = 130.0
@export var lunge_time: float = 0.25
## Seconds he is open after a lunge or a rising slash: the time for a jump slash.
@export var recover_time: float = 0.9
## A jump at him from within this far sideways and this high above his center sets off his rising slash.
@export var anti_air_reach: Vector2 = Vector2(80.0, 140.0)
@export var rising_windup: float = 0.15
@export var rising_time: float = 0.2
## Hopmaru standing more than this far above him (up on a ledge) is out of his blade's reach: he throws a small wave.
@export var ledge_rise: float = 48.0
