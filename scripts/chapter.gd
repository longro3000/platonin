# ABOUTME: A chapter: a number, a title and the ordered level scenes played one after another.
# ABOUTME: Levels ask it for their code ("1-3") and for the scene that follows them; resources/chapter_1.tres is chapter 1.
class_name Chapter
extends Resource

@export var number: int = 1
@export var title: String = ""
## Level scene paths in play order.
@export var levels: PackedStringArray = PackedStringArray()


## Position of the level in the chapter (0-based), or -1 when it is not part of it.
func index_of(scene_path: String) -> int:
	return levels.find(scene_path)


## The scene to play after this one, or "" when it is the last level (or not in the chapter).
func next_after(scene_path: String) -> String:
	var index := index_of(scene_path)
	if index < 0 or index + 1 >= levels.size():
		return ""
	return levels[index + 1]


func is_last(scene_path: String) -> bool:
	var index := index_of(scene_path)
	return index >= 0 and index == levels.size() - 1


## "<chapter>-<position>" such as "1-3", or "" when the level is not in the chapter.
func level_code(scene_path: String) -> String:
	var index := index_of(scene_path)
	return "" if index < 0 else "%d-%d" % [number, index + 1]


## The level_title set on a level scene's root, read from the packed scene without instantiating the level.
func title_of(scene_path: String) -> String:
	var state := (load(scene_path) as PackedScene).get_state()
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"level_title":
			return state.get_node_property_value(0, i)
	return ""
