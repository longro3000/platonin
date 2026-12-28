# ABOUTME: Keeps the game's three save slots as files under one root folder, remembers the last slot played, moves a save made
# ABOUTME: before slots existed into Slot 1, and describes each slot in one line for the slot screen.
class_name SaveSlots
extends RefCounted

const COUNT := 3
## Where a played game keeps its slots.
const PLAYER_ROOT := "user://saves/"
## Where a script run (GUT, e2e tests, probes) keeps its slots, so it can never reach the player's.
const SCRIPT_RUN_ROOT := "user://test_saves/"
## The single save file the game used before it had slots.
const LEGACY_SAVE := "user://progress.cfg"
## Where GUT's addon lives; its editor panel plays a scene from here.
const GUT_ADDON := "res://addons/gut/"
const _SETTINGS := "slots.cfg"
const _SETTINGS_SECTION := "slots"
const _LAST_KEY := "last"

var root: String


func _init(slots_root: String) -> void:
	root = slots_root


## True when the game was started by a test: with a script as its main loop (`godot -s x.gd`, which is how GUT's command
## line, every e2e test and every probe run), on one of GUT's own scenes (what its editor panel plays), or headless (a
## player never runs the game without a window).
## The main loop is already set when autoloads are created.
static func is_script_run() -> bool:
	var loop := Engine.get_main_loop()
	if loop != null and loop.get_script() != null:
		return true
	return _names_a_test_run(OS.get_cmdline_args())


## True when any command-line argument is a scene or script of GUT's addon, or is --headless.
static func _names_a_test_run(args: PackedStringArray) -> bool:
	for arg in args:
		if arg == "--headless" or arg.begins_with(GUT_ADDON):
			return true
	return false


func slot_path(slot: int) -> String:
	return root + "slot_%d.cfg" % slot


func is_used(slot: int) -> bool:
	return SaveFile.exists(slot_path(slot))


func load_slot(slot: int) -> ChapterProgress:
	return SaveFile.read(slot_path(slot), "slot %d" % slot)


## Empties the slot, keeping a recoverable copy (see SaveFile.remove).
func delete(slot: int) -> void:
	SaveFile.remove(slot_path(slot))


## The slot played last, or Slot 1 when none was recorded or the record makes no sense.
func last_played() -> int:
	var config := ConfigFile.new()
	if config.load(root + _SETTINGS) != OK:
		return 1
	var slot: Variant = config.get_value(_SETTINGS_SECTION, _LAST_KEY, 1)
	return slot if slot is int and slot >= 1 and slot <= COUNT else 1


func set_last_played(slot: int) -> void:
	DirAccess.make_dir_recursive_absolute(root)
	var config := ConfigFile.new()
	config.set_value(_SETTINGS_SECTION, _LAST_KEY, slot)
	var err := config.save(root + _SETTINGS)
	if err != OK:
		push_error("could not remember the last slot played (error %d)" % err)


## Moves a readable save made before slots existed into Slot 1, when no slot is in use yet. The old file is renamed with a
## "migrated" tag and never deleted. Returns whether it moved a save.
func migrate_from(old_path: String) -> bool:
	for slot in range(1, COUNT + 1):
		if is_used(slot):
			return false
	if not _is_readable(old_path):
		return false
	var migrated := SaveFile.sibling(old_path, "migrated")
	if FileAccess.file_exists(migrated):
		push_warning("not moving the old save %s: %s already exists and would be overwritten" % [old_path, migrated])
		return false
	var target := slot_path(1)
	DirAccess.make_dir_recursive_absolute(root)
	if DirAccess.copy_absolute(old_path, target) != OK or not _is_readable(target):
		DirAccess.remove_absolute(target)
		push_error("could not copy the old save %s into %s" % [old_path, target])
		return false
	if DirAccess.rename_absolute(old_path, migrated) != OK:
		DirAccess.remove_absolute(target)
		push_error("could not set the old save %s aside after copying it; it was not moved" % old_path)
		return false
	set_last_played(1)
	return true


## One line for the slot screen: the current chapter, levels cleared and, when there are any, skills and hearts.
func summary(slot: int, campaign: Campaign) -> String:
	if not is_used(slot):
		return "Empty - New Game"
	var progress := load_slot(slot)
	var total := 0
	var cleared := 0
	for chapter in campaign.chapters:
		total += chapter.levels.size()
		cleared += progress.cleared_count(chapter)
	var chapter_number := campaign.chapters.find(progress.current_chapter(campaign)) + 1
	var line := "Chapter %d   %d/%d cleared" % [chapter_number, cleared, total]
	var skills := progress.skills().size()
	if skills > 0:
		line += "   %d skill%s" % [skills, "" if skills == 1 else "s"]
	var hearts := progress.secret_hearts()
	if hearts > 0:
		line += "   %d heart%s" % [hearts, "" if hearts == 1 else "s"]
	return line


static func _is_readable(path: String) -> bool:
	var config := ConfigFile.new()
	return config.load(path) == OK and config.has_section(ChapterProgress.SECTION)
