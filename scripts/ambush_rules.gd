# ABOUTME: The rules of a foe hiding in the mist: hidden until Hopmaru comes within reach, then a mist swirl plays at its
# ABOUTME: spot for half a second (the only tell), then it steps out for good. Pure logic.
class_name AmbushRules
extends RefCounted

## How near, in pixels, Hopmaru must come to a hidden foe to wake it: about four cells, no line of sight needed.
const WAKE_REACH := 256.0
## How long, in seconds, the mist swirl plays at a woken foe's spot before it steps out.
const SWIRL_TIME := 0.5

## HIDDEN: nothing of it shows. SWIRLING: a mist swirl plays at its spot. OUT: it shows and fights like any foe.
enum State { HIDDEN, SWIRLING, OUT }

var state: State = State.HIDDEN

## Seconds of the swirl left to play.
var _swirl_left := 0.0


## Moves the rules on by delta seconds, with Hopmaru player_distance pixels from the foe. Once woken the swirl plays out
## wherever he goes, and once out the foe stays out.
func tick(delta: float, player_distance: float) -> void:
	match state:
		State.HIDDEN:
			if player_distance <= WAKE_REACH:
				state = State.SWIRLING
				_swirl_left = SWIRL_TIME
		State.SWIRLING:
			_swirl_left -= delta
			if _swirl_left <= 0.0:
				state = State.OUT
