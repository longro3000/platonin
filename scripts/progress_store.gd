# ABOUTME: Keeps the player's cleared levels, secret hearts and learned skills in the active save slot's file,
# ABOUTME: saving after every change through SaveFile's backups, and the extra foes lost runs add while retrying a level (kept in memory only).
# Runs as the Progress autoload (found with ProgressStore.of). A script run (every test and probe) keeps its slots apart from the
# player's (see SaveSlots.is_script_run); tests can also point it at their own file with use_file().
class_name ProgressStore
extends Node

const AUTOLOAD_PATH := "/root/Progress"

var save_path: String = ""
var slots: SaveSlots
var progress := ChapterProgress.new()
var _slot := 0


## The game's Progress autoload. Game scripts look it up by path instead of by its global name, because a
## headless `-s` script can compile them before autoload names exist.
static func of(node: Node) -> ProgressStore:
	return node.get_node(AUTOLOAD_PATH)


## Starts on the slot played last (Slot 1 when none was), so a level launched directly saves where the player left off.
## A save made before slots existed moves into Slot 1 first, but never in a script run.
func _init() -> void:
	var script_run := SaveSlots.is_script_run()
	slots = SaveSlots.new(SaveSlots.SCRIPT_RUN_ROOT if script_run else SaveSlots.PLAYER_ROOT)
	if not script_run:
		slots.migrate_from(SaveSlots.LEGACY_SAVE)
	use_slot(slots.last_played())


## Switches to a save slot (1 to SaveSlots.COUNT), loads it and remembers it as the slot played last.
func use_slot(slot: int) -> void:
	_slot = slot
	save_path = slots.slot_path(slot)
	progress = slots.load_slot(slot)
	slots.set_last_played(slot)


## The slot in use, or 0 after use_file.
func active_slot() -> int:
	return _slot


## Switches to another save file and loads it, or starts it empty when fresh is set.
func use_file(path: String, fresh: bool = false) -> void:
	_slot = 0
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


## Forgets every cleared level and sets the save file aside as a deleted copy (see SaveFile.remove).
func clear() -> void:
	progress = ChapterProgress.new()
	SaveFile.remove(save_path)


## A missing file means nothing is cleared yet; an unreadable one falls back to its backup (see SaveFile.read).
func _load() -> void:
	progress = SaveFile.read(save_path, save_path)


func _save() -> void:
	SaveFile.write(save_path, progress)
