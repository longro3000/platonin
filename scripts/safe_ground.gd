# ABOUTME: Where Hopmaru comes back after falling into a pit: the last spot he stood on still, solid ground, away from
# ABOUTME: hazards and while not invulnerable, pulled in from the floor's edges. Pure logic; the Level feeds it each frame.
class_name SafeGround
extends RefCounted

## A spot closer than this to a hazard (spikes, a log's swing) is not safe to come back to.
const HAZARD_MARGIN := 24.0
## A spot is pulled at least this far in from the floor's ends, so he doesn't come back teetering on the edge.
const EDGE_INSET := 20.0

var _position: Vector2


func _init(spawn: Vector2) -> void:
	_position = spawn


func position() -> Vector2:
	return _position


## floor is the world rect of the still ground he stands on, or an empty rect when airborne or on ground that moves
## or crumbles. danger_zones are world rects of hazards.
func observe(at: Vector2, floor: Rect2, danger_zones: Array, invulnerable: bool) -> void:
	if floor.size == Vector2.ZERO or invulnerable or at.y > floor.position.y:
		return
	for zone: Rect2 in danger_zones:
		if zone.grow(HAZARD_MARGIN).has_point(at):
			return
	var x := floor.get_center().x
	if floor.size.x > EDGE_INSET * 2.0:
		x = clampf(at.x, floor.position.x + EDGE_INSET, floor.end.x - EDGE_INSET)
	_position = Vector2(x, at.y)
