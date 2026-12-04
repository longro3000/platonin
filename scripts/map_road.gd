# ABOUTME: The road joining the chapter map's stops: a lit lantern-gold path up to the furthest cleared level,
# ABOUTME: dim and dashed beyond it. A newly cleared stretch can light up gradually with reveal().
class_name MapRoad
extends Node2D

const OUTLINE := Color("1a1c2c")
const LIT := Color("ffcd75")
const DIM := Color("566c86")
const OUTLINE_WIDTH := 14.0
const ROAD_WIDTH := 8.0
const DASH := 10.0

## Stop positions, in order.
var _points := PackedVector2Array()
## Segment i (stop i to stop i+1) is lit once level i is cleared.
var _lit: Array[bool] = []
## Segment lighting up gradually (-1 = none), and how far along it is (0..1).
var _reveal_segment := -1
var _reveal_t := 0.0


func set_road(points: PackedVector2Array, lit: Array[bool]) -> void:
	_points = points
	_lit = lit
	queue_redraw()


func lit_segments() -> Array[bool]:
	return _lit.duplicate()


## Draws a lit segment as dim, then lights it from its start to its end over the given time.
func reveal(segment: int, seconds: float) -> void:
	_reveal_segment = segment
	_set_reveal_t(0.0)
	create_tween().tween_method(_set_reveal_t, 0.0, 1.0, seconds)


func _set_reveal_t(t: float) -> void:
	_reveal_t = t
	if t >= 1.0:
		_reveal_segment = -1
	queue_redraw()


func _draw() -> void:
	for i in _points.size() - 1:
		var from := _points[i]
		var to := _points[i + 1]
		draw_line(from, to, OUTLINE, OUTLINE_WIDTH)
		if i == _reveal_segment:
			draw_dashed_line(from, to, DIM, ROAD_WIDTH, DASH)
			draw_line(from, from.lerp(to, _reveal_t), LIT, ROAD_WIDTH)
		elif _lit[i]:
			draw_line(from, to, LIT, ROAD_WIDTH)
		else:
			draw_dashed_line(from, to, DIM, ROAD_WIDTH, DASH)
