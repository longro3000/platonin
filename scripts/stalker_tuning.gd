# ABOUTME: Tsukikage the Roof Stalker's own tunable numbers on top of BossTuning: perching and hopping between roofs,
# ABOUTME: the dive strike, tile rain, chain sweep, shuriken fan and roof slash. resources/roof_stalker_tuning.tres is his.
class_name StalkerTuning
extends BossTuning

@export_group("Roofs")
## Seconds he crouches on a roof before his next move.
@export var perch_time: float = 0.9
## Seconds a hop from one roof to another takes, and how high it arcs.
@export var hop_time: float = 0.5
@export var hop_height: float = 80.0

@export_group("Dive strike")
@export var dive_windup: float = 0.8
## Seconds from his roof down to the marked spot.
@export var dive_time: float = 0.35
## The landing bursts this far either side of the spot.
@export var dive_burst_reach: float = 80.0
## Seconds he is stuck on the street after landing, open to a punish.
@export var grounded_time: float = 1.4
## Seconds the leap from the street back up to a roof takes, and how high it arcs above the roof.
@export var leap_up_time: float = 0.6
@export var leap_up_height: float = 60.0
## Phase two: seconds on the street between the two dives of a pair, and how high the second dive arcs.
@export var pair_pause: float = 0.4
@export var pair_leap_height: float = 160.0

@export_group("Tile rain")
@export var tiles_windup: float = 0.9
@export var tile_count: int = 5
## Tiles land this far apart; the gaps between them are safe.
@export var tile_spacing: float = 180.0
## No tile lands closer than this to the arena's walls.
@export var tile_margin: float = 60.0
## Phase two: a second wave is marked this long after the first one lands, on its gaps.
@export var second_wave_delay: float = 0.6

@export_group("Chain sweep")
@export var chain_windup: float = 0.7
## Seconds the chain takes to sweep the street from wall to wall.
@export var chain_time: float = 0.5

@export_group("Shuriken fan")
@export var fan_windup: float = 0.5
@export var fan_count: int = 5
## The stars come down this far apart on the street, centered on Hopmaru.
@export var fan_spacing: float = 90.0
@export var fan_speed: float = 320.0

@export_group("Roof slash")
@export var roof_slash_windup: float = 0.5
@export var roof_slash_time: float = 0.2

@export_group("Between moves")
## Seconds of rest after a move, before he hops to another roof.
@export var recover_time: float = 0.4
## In phase two the roofs slide this many times faster.
@export var phase_two_roof_speed: float = 1.4
