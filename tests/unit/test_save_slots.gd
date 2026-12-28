# ABOUTME: Unit tests for SaveSlots, which keeps three save slots as files under a root folder, remembers the last slot played,
# ABOUTME: moves a pre-slots save into Slot 1, describes each slot in one line, and tells script runs apart from player runs.
extends GutTest

const ROOT := "user://test_save_slots/"
const LEGACY := "user://test_save_slots_legacy.cfg"
const A := "res://scenes/a.tscn"
const B := "res://scenes/b.tscn"

var _campaign: Campaign = load("res://resources/campaign.tres")


func before_each() -> void:
	_clean()


func after_all() -> void:
	_clean()
	DirAccess.remove_absolute(ROOT)


func _clean() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	for file in DirAccess.get_files_at(ROOT):
		DirAccess.remove_absolute(ROOT + file)
	DirAccess.remove_absolute(LEGACY)
	DirAccess.remove_absolute(SaveFile.sibling(LEGACY, "migrated"))


func _slots() -> SaveSlots:
	return SaveSlots.new(ROOT)


func _save(path: String, progress: ChapterProgress) -> void:
	assert_true(SaveFile.write(path, progress))


func _progress(levels: Array) -> ChapterProgress:
	var progress := ChapterProgress.new()
	for level in levels:
		progress.mark_cleared(level)
	return progress


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _chapter_levels(count: int) -> Array:
	var levels := []
	for chapter in _campaign.chapters:
		levels.append_array(chapter.levels)
	return levels.slice(0, count)


func test_three_slots_live_under_the_root() -> void:
	assert_eq(SaveSlots.COUNT, 3)
	assert_eq(_slots().slot_path(2), "user://test_save_slots/slot_2.cfg")


func test_a_slot_is_used_once_saved_and_empty_after_delete() -> void:
	var slots := _slots()
	assert_false(slots.is_used(1))
	_save(slots.slot_path(1), _progress([A]))
	assert_true(slots.is_used(1))
	assert_false(slots.is_used(2))
	assert_true(slots.load_slot(1).is_cleared(A))
	slots.delete(1)
	assert_false(slots.is_used(1))
	assert_false(slots.load_slot(1).is_cleared(A))


func test_last_played_defaults_to_slot_1_and_is_remembered() -> void:
	var slots := _slots()
	assert_eq(slots.last_played(), 1)
	slots.set_last_played(3)
	assert_eq(slots.last_played(), 3)
	assert_eq(_slots().last_played(), 3)


func test_last_played_reads_as_slot_1_when_the_file_is_garbage_or_out_of_range() -> void:
	var file := FileAccess.open(ROOT + "slots.cfg", FileAccess.WRITE)
	file.store_string("this is [not a config")
	file.close()
	assert_eq(_slots().last_played(), 1)
	_slots().set_last_played(7)
	assert_eq(_slots().last_played(), 1)


func test_migration_copies_the_old_save_into_slot_1_and_keeps_it() -> void:
	_save(LEGACY, _progress([A, B]))
	var original := _text(LEGACY)
	var slots := _slots()
	assert_true(slots.migrate_from(LEGACY))
	assert_true(slots.load_slot(1).is_cleared(A))
	assert_true(slots.load_slot(1).is_cleared(B))
	assert_false(FileAccess.file_exists(LEGACY))
	assert_eq(_text(SaveFile.sibling(LEGACY, "migrated")), original)
	assert_eq(slots.last_played(), 1)


func test_migration_keeps_skills_and_secret_hearts() -> void:
	var old := _progress([A])
	old.learn_skill(&"hook")
	old.mark_secret_found(B)
	_save(LEGACY, old)
	var slots := _slots()
	assert_true(slots.migrate_from(LEGACY))
	assert_true(slots.load_slot(1).knows_skill(&"hook"))
	assert_true(slots.load_slot(1).is_secret_found(B))


func test_no_migration_when_a_slot_already_exists() -> void:
	var slots := _slots()
	_save(slots.slot_path(2), _progress([B]))
	_save(LEGACY, _progress([A]))
	var slot_text := _text(slots.slot_path(2))
	var legacy_text := _text(LEGACY)
	assert_false(slots.migrate_from(LEGACY))
	assert_eq(_text(slots.slot_path(2)), slot_text)
	assert_eq(_text(LEGACY), legacy_text)
	assert_false(slots.is_used(1))


func test_no_migration_when_the_migrated_copy_already_exists() -> void:
	var slots := _slots()
	_save(LEGACY, _progress([A]))
	var migrated := SaveFile.sibling(LEGACY, "migrated")
	var earlier := FileAccess.open(migrated, FileAccess.WRITE)
	earlier.store_string("earlier migrated copy")
	earlier.close()
	assert_false(slots.migrate_from(LEGACY))
	assert_push_warning("migrated")
	assert_false(slots.is_used(1))
	assert_true(FileAccess.file_exists(LEGACY), "the old save stays where it was")
	assert_eq(_text(migrated), "earlier migrated copy")


func test_no_migration_without_an_old_save() -> void:
	assert_false(_slots().migrate_from(LEGACY))
	assert_false(_slots().is_used(1))


func test_no_migration_when_the_old_save_is_unreadable() -> void:
	var file := FileAccess.open(LEGACY, FileAccess.WRITE)
	file.store_string("this is [not a config")
	file.close()
	assert_false(_slots().migrate_from(LEGACY))
	assert_true(FileAccess.file_exists(LEGACY), "an unreadable old save stays where it is")
	assert_false(_slots().is_used(1))


func test_summary_of_an_empty_slot() -> void:
	assert_eq(_slots().summary(1, _campaign), "Empty - New Game")


func test_summary_counts_cleared_levels_over_every_chapters_levels() -> void:
	var slots := _slots()
	var total := 0
	for chapter in _campaign.chapters:
		total += chapter.levels.size()
	_save(slots.slot_path(1), _progress(["res://scenes/main.tscn"]))
	assert_eq(slots.summary(1, _campaign), "Chapter 1   1/%d cleared" % total)


func test_summary_shows_chapter_skills_and_hearts() -> void:
	var slots := _slots()
	var total := 0
	for chapter in _campaign.chapters:
		total += chapter.levels.size()
	var progress := _progress(_chapter_levels(23))
	progress.learn_skill(&"dive_strike")
	progress.learn_skill(&"spear_charge")
	progress.learn_skill(&"hook")
	progress.mark_secret_found(A)
	progress.mark_secret_found(B)
	_save(slots.slot_path(1), progress)
	var chapter_number := _campaign.chapters.find(progress.current_chapter(_campaign)) + 1
	assert_eq(slots.summary(1, _campaign), "Chapter %d   23/%d cleared   3 skills   2 hearts" % [chapter_number, total])


func test_summary_uses_singular_for_one_skill_and_one_heart() -> void:
	var slots := _slots()
	var progress := _progress(["res://scenes/main.tscn"])
	progress.learn_skill(&"hook")
	progress.mark_secret_found(A)
	_save(slots.slot_path(1), progress)
	assert_string_contains(slots.summary(1, _campaign), "   1 skill   1 heart")


func test_this_run_counts_as_a_script_run() -> void:
	assert_true(SaveSlots.is_script_run())


func test_a_gut_scene_on_the_command_line_counts_as_a_test_run() -> void:
	assert_true(SaveSlots._names_a_test_run(PackedStringArray(["--scene", "res://addons/gut/gui/run_from_editor.tscn"])))


func test_headless_on_the_command_line_counts_as_a_test_run() -> void:
	assert_true(SaveSlots._names_a_test_run(PackedStringArray(["--headless"])))


func test_no_args_or_the_game_scene_is_not_a_test_run() -> void:
	assert_false(SaveSlots._names_a_test_run(PackedStringArray()))
	assert_false(SaveSlots._names_a_test_run(PackedStringArray(["--scene", "res://scenes/title.tscn"])))
