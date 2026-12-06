# ABOUTME: A chapter: a number, a title, the ordered level scenes played one after another, and its chapter map layout.
# ABOUTME: Levels ask it for their code ("1-3"), the scene that follows them and whether they are its boss level.
class_name Chapter
extends Resource

@export var number: int = 1
@export var title: String = ""
## Level scene paths in play order.
@export var levels: PackedStringArray = PackedStringArray()
## Where each level's stop sits on the chapter map, in the same order as levels.
@export var map_stops: PackedVector2Array = PackedVector2Array()
## The level where the chapter's boss waits (its last), or "" for a chapter without one yet.
@export_file("*.tscn") var boss_level: String = ""
## The boss of boss_level, so the chapter map can say how much tougher lost runs have made him.
@export var boss: BossTuning
## Multiplied into the chapter map's sky and scenery, so each chapter's map has its own time of day.
@export var map_tint: Color = Color.WHITE
## The scenery behind the chapter's levels and its chapter map.
@export_file("*.tscn") var backdrop: String = "res://scenes/backdrop.tscn"
## How long its foes take to wind up, recover and rest, as a share of their own timing: below 1 is quicker.
@export var foe_pace: float = 1.0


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


func is_boss(scene_path: String) -> bool:
	return boss_level != "" and scene_path == boss_level
