# ABOUTME: Tunable numbers for the rope ninja: the EnemyTuning basics (health, damage, wind-up) plus his rope, his swing,
# ABOUTME: how near Hopmaru must come to set it off, and how long he hangs dazed, climbs and rests.
class_name RopeNinjaTuning
extends EnemyTuning

## Pixels from the anchor in the canopy to him; at the bottom of the swing he is at Hopmaru's height.
@export var rope_length: float = 170.0
## How far up either side his swing reaches, in degrees from straight down. He perches at this angle.
@export var swing_degrees: float = 65.0
## Which side of the anchor he perches on: 1 right, -1 left. He swings toward the other side first.
@export var perch_side: float = 1.0
## Horizontal distance from the anchor at which Hopmaru, below him, sets off the swing.
@export var trigger_range: float = 220.0
## How far below the bottom of the swing Hopmaru can stand and still set it off.
@export var trigger_depth: float = 60.0
## Seconds for one pass from one side to the other. The swing is a pass across and half a pass back.
@export var swing_time: float = 0.8
## Seconds he hangs dazed at the bottom after the swing: the time to hit him.
@export var hang_time: float = 1.2
## Seconds to climb back up to the perch.
@export var climb_time: float = 0.7
## Seconds on the perch before he can swing again.
@export var rest_time: float = 1.0


## Also shortens his dazed hang (the window to strike him) and his rest between swings; the swing keeps its speed.
func paced(pace: float) -> EnemyTuning:
	var copy: RopeNinjaTuning = super.paced(pace)
	copy.hang_time *= pace
	copy.rest_time *= pace
	return copy
