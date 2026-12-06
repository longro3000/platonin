# ABOUTME: Keeps the player's cleared levels, secret hearts and learned skills in a save file (user://progress.cfg),
# ABOUTME: saving after every change, and the extra foes lost runs add while retrying a level (kept in memory only).
# Runs as the Progress autoload (found with ProgressStore.of); tests point it at their own file with use_file().
class_name ProgressStore
extends Node

const PLAYER_SAVE := "user://progress.cfg"
const AUTOLOAD_PATH := "/root/Progress"

var save_path: String = PLAYER_SAVE
var progress := ChapterProgress.new()


## The game's Progress autoload. Game scripts look it up by path instead of by its global name, because a
## headless `-s` script can compile them before autoload names exist.
static func of(node: Node) -> ProgressStore:
	return node.get_node(AUTOLOAD_PATH)


func _init() -> void:
	_load()


## Switches to another save file and loads it, or starts it empty when fresh is set.
func use_file(path: String, fresh: bool = false) -> void:
	save_path = path
	if fresh:
		clear()
	else:
		_load()


func mark_cleared(scene_path: String) -> void:
	progress.mark_cleared(scene_path)
	_save()


func mark_secret_found(scene_path: String) -> void:
	progress.mark_secret_found(scene_path)
	_save()


## One more foe for the level after a lost run, up to cap. Not saved: it lasts while the level is retried.
func add_extra_foe(scene_path: String, cap: int) -> void:
	progress.add_extra_foe(scene_path, cap)


func learn_skill(skill: StringName) -> void:
	progress.learn_skill(skill)
	_save()


## Sends every level's extra foes away, as opening the chapter map does.
func forget_extra_foes() -> void:
	progress.forget_extra_foes()


## Forgets every cleared level and deletes the save file.
func clear() -> void:
	progress = ChapterProgress.new()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)


## A missing or unreadable file means nothing is cleared yet.
func _load() -> void:
	progress = ChapterProgress.new()
	var config := ConfigFile.new()
	if config.load(save_path) == OK:
		progress.read_from(config)


func _save() -> void:
	var config := ConfigFile.new()
	progress.write_to(config)
	var err := config.save(save_path)
	if err != OK:
		push_error("could not save progress to %s (error %d)" % [save_path, err])
