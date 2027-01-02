# ABOUTME: Finds the floor straight below a point: the top of the first static body a ray down from it meets, skipping
# ABOUTME: bodies that move (Hopmaru, foes), so Kasumi's cage and a waiting Kasumi can stand on the level's floor.
class_name FloorProbe
extends RefCounted


## The global y of the top of the first static body straight below from, at most reach down; NAN when none is.
static func floor_y(space: PhysicsDirectSpaceState2D, from: Vector2, reach: float = 4000.0) -> float:
	var excluded: Array[RID] = []
	while true:
		var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, reach), Combat.WORLD_LAYER, excluded)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return NAN
		if hit.collider is StaticBody2D:
			return hit.position.y
		excluded.append(hit.rid)
	return NAN
