# ABOUTME: The mist's rules: a point is in the mist inside one of its rects, clear inside a hole (a circle around
# ABOUTME: Hopmaru or a lit lantern), hidden when in the mist and in no hole; and where a hidden foe's eyes show. Pure logic.
class_name MistRules
extends RefCounted

## How far around Hopmaru the mist stays clear: about a cell and a half, so he always sees himself and what is beside him.
const PLAYER_CLEAR := 96.0
## How far around a lit lantern the mist stays clear: about four cells.
const LANTERN_CLEAR := 256.0
## A hidden foe's eyes sit this far below the top of its head, and this far ahead of its middle the way it faces.
const EYE_DROP := 8.0
const EYE_LEAD := 4.0


## Whether the point lies in one of the mist's rects.
static func in_mist(point: Vector2, rects: Array) -> bool:
	return rects.any(func(rect: Rect2) -> bool: return rect.has_point(point))


## Whether the point lies inside one of the holes, each a Vector3(x, y, radius).
static func is_clear(point: Vector2, holes: Array) -> bool:
	return holes.any(func(hole: Vector3) -> bool: return point.distance_to(Vector2(hole.x, hole.y)) < hole.z)


## Whether the mist hides what stands at the point: it is in the mist and in no hole.
static func hidden(point: Vector2, rects: Array, holes: Array) -> bool:
	return in_mist(point, rects) and not is_clear(point, holes)


## Where a hidden foe's pair of eyes is drawn, from the top middle of its head and the way it faces (1 right, -1 left).
static func eye_spot(head: Vector2, facing: float) -> Vector2:
	return head + Vector2(signf(facing) * EYE_LEAD, EYE_DROP)
