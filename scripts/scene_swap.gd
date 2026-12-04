# ABOUTME: Replaces one top-level scene (a level or the chapter map) with another in the same spot of the tree.
# ABOUTME: The old scene leaves the tree before the new one enters, so their cameras and HUDs never overlap.
class_name SceneSwap
extends RefCounted


## Puts fresh where old was (same parent and index, and current_scene if old was it), then frees old.
static func replace(old: Node, fresh: Node) -> void:
	var tree := old.get_tree()
	var parent := old.get_parent()
	var index := old.get_index()
	var was_current := tree.current_scene == old
	parent.remove_child(old)
	parent.add_child(fresh)
	parent.move_child(fresh, index)
	if was_current:
		tree.current_scene = fresh
	old.queue_free()
