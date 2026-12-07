# ABOUTME: Ledge peek rules for the level camera: once Hopmaru stands still, how far to look down past a ledge ahead or
# ABOUTME: up at a platform ahead so its surface comes into view, and easing toward that peek. The camera measures the world.
class_name LedgePeek
extends RefCounted

## Half the view's height in world pixels (the viewport's 720px at the camera's 1.5 zoom).
var view_half_height: float = 240.0
## A surface peeked at ends up at least this far inside the view's edge.
var margin: float = 48.0
## The camera never looks further than this from Hopmaru.
var max_peek: float = 160.0
## How quickly the peek eases toward its target: the share of the way covered per second. Gentle, to spare the eyes.
var speed: float = 2.5
## Seconds he must stand still on the ground before the camera peeks, so running past edges never moves it.
var dwell: float = 0.5


## The camera's vertical offset to aim for (positive looks down). still_for is how long he has stood still on the
## ground (0 while moving or in the air, when the camera just follows him); drop_below is how far below his feet the
## floor past a ledge ahead lies (0: no ledge near, INF: no floor at all); rise_above is how far above his feet the top
## of a platform ahead lies (0: none).
func target(still_for: float, drop_below: float, rise_above: float) -> float:
	if still_for < dwell:
		return 0.0
	var in_view := view_half_height - margin
	if drop_below > 0.0:
		return clampf(drop_below - in_view, 0.0, max_peek)
	if rise_above > 0.0:
		return -clampf(rise_above - in_view, 0.0, max_peek)
	return 0.0


## Moves current part way toward goal over delta seconds, never past it.
func step(current: float, goal: float, delta: float) -> float:
	return lerpf(current, goal, minf(speed * delta, 1.0))
