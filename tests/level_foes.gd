# ABOUTME: Test helper for the "enemies" group, which holds every Enemy and also a boss hurtbox the Hook may pick (the
# ABOUTME: Super Guard's): enemies() keeps just the Enemy foes, for level checks that read an Enemy's tuning or signals.
class_name LevelFoes
extends RefCounted


## The Enemy foes in tree's "enemies" group, leaving out its other members (a boss's hurtbox).
static func enemies(tree: SceneTree) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in tree.get_nodes_in_group("enemies"):
		if node is Enemy:
			found.append(node)
	return found
