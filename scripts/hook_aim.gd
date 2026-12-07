# ABOUTME: Picks what the Hook catches: the nearest target (a hook ring or a foe) within reach along the way Hopmaru
# ABOUTME: aims, inside a cone either side of that way. Pure math, no nodes.
class_name HookAim
extends RefCounted


## Index into targets of the one the Hook catches from `from` aimed along `aim`, or -1 for none. A target counts when it
## is no farther than reach and no more than cone_degrees off the aim.
static func pick(from: Vector2, aim: Vector2, targets: Array[Vector2], reach: float, cone_degrees: float) -> int:
	var best := -1
	var best_distance := INF
	var way := aim.normalized()
	var min_dot := cos(deg_to_rad(cone_degrees))
	for i in targets.size():
		var offset := targets[i] - from
		var distance := offset.length()
		if distance > reach or distance < 0.001 or offset.normalized().dot(way) < min_dot:
			continue
		if distance < best_distance:
			best = i
			best_distance = distance
	return best
