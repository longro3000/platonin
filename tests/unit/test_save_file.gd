# ABOUTME: Unit tests for SaveFile, which writes progress through a checked temporary file with a backup, loads the backup
# ABOUTME: when the main file is unreadable, and deletes by keeping a recoverable copy.
extends GutTest

const DIR := "user://test_save_file/"
const PATH := DIR + "slot_1.cfg"
const A := "res://scenes/a.tscn"
const B := "res://scenes/b.tscn"
const C := "res://scenes/c.tscn"


func before_each() -> void:
	_empty_dir()


func after_all() -> void:
	_empty_dir()
	DirAccess.remove_absolute(DIR)


func _empty_dir() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)


func _progress(levels: Array) -> ChapterProgress:
	var progress := ChapterProgress.new()
	for level in levels:
		progress.mark_cleared(level)
	return progress


func _corrupt(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("this is [not a config")
	file.close()


func test_sibling_puts_the_tag_before_the_extension() -> void:
	assert_eq(SaveFile.sibling("user://x/slot_1.cfg", "backup"), "user://x/slot_1.backup.cfg")


func test_write_then_read_round_trips() -> void:
	assert_true(SaveFile.write(PATH, _progress([A])))
	assert_true(SaveFile.read(PATH, "slot 1").is_cleared(A))


func test_second_write_keeps_the_first_as_backup() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	var backup := SaveFile.read(SaveFile.sibling(PATH, "backup"), "backup")
	assert_true(backup.is_cleared(A))
	assert_false(backup.is_cleared(B))
	assert_false(FileAccess.file_exists(SaveFile.sibling(PATH, "tmp")))


func test_unreadable_main_loads_backup_and_sets_main_aside() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	_corrupt(PATH)
	var loaded := SaveFile.read(PATH, "slot 1")
	assert_true(loaded.is_cleared(A))
	assert_false(loaded.is_cleared(B))
	assert_true(FileAccess.file_exists(SaveFile.sibling(PATH, "broken")))
	assert_false(FileAccess.file_exists(PATH))
	assert_push_warning("slot 1 save could not be read; loaded its backup")


func test_save_after_fallback_keeps_the_good_backup() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	_corrupt(PATH)
	SaveFile.read(PATH, "slot 1")
	assert_push_warning("slot 1 save could not be read; loaded its backup")
	SaveFile.write(PATH, _progress([A, C]))
	assert_true(SaveFile.read(PATH, "slot 1").is_cleared(C))
	var backup := SaveFile.read(SaveFile.sibling(PATH, "backup"), "backup")
	assert_true(backup.is_cleared(A))
	assert_false(backup.is_cleared(C))


func test_nothing_readable_loads_empty_and_says_so() -> void:
	_corrupt(PATH)
	var loaded := SaveFile.read(PATH, "slot 1")
	assert_false(loaded.is_cleared(A))
	assert_true(FileAccess.file_exists(SaveFile.sibling(PATH, "broken")))
	assert_push_error("could not be read")


func test_missing_file_is_empty_without_messages() -> void:
	assert_false(SaveFile.read(PATH, "slot 1").is_cleared(A))
	assert_push_error_count(0)
	assert_push_warning_count(0)


func test_a_missing_main_with_a_backup_loads_the_backup() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	DirAccess.remove_absolute(PATH)
	assert_true(SaveFile.read(PATH, "slot 1").is_cleared(A))


func test_remove_keeps_a_deleted_copy() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	SaveFile.remove(PATH)
	assert_false(SaveFile.exists(PATH))
	assert_true(SaveFile.read(SaveFile.sibling(PATH, "deleted"), "deleted").is_cleared(B))


func test_exists_is_true_for_a_backup_alone() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	DirAccess.remove_absolute(PATH)
	assert_true(SaveFile.exists(PATH))


func test_write_over_an_unreadable_main_sets_it_aside_and_keeps_the_good_backup() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	_corrupt(PATH)
	assert_true(SaveFile.write(PATH, _progress([A, C])))
	assert_true(FileAccess.file_exists(SaveFile.sibling(PATH, "broken")))
	assert_true(SaveFile.read(PATH, "slot 1").is_cleared(C))
	var backup := SaveFile.read(SaveFile.sibling(PATH, "backup"), "backup")
	assert_true(backup.is_cleared(A))
	assert_false(backup.is_cleared(B))


func test_remove_with_an_unreadable_main_keeps_the_backup_as_the_deleted_copy() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	_corrupt(PATH)
	SaveFile.remove(PATH)
	assert_false(SaveFile.exists(PATH))
	assert_true(FileAccess.file_exists(SaveFile.sibling(PATH, "broken")))
	var deleted := SaveFile.read(SaveFile.sibling(PATH, "deleted"), "deleted")
	assert_true(deleted.is_cleared(A))
	assert_false(deleted.is_cleared(B))


func test_remove_with_a_missing_main_keeps_the_backup_as_the_deleted_copy() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	DirAccess.remove_absolute(PATH)
	SaveFile.remove(PATH)
	assert_false(SaveFile.exists(PATH))
	assert_true(SaveFile.read(SaveFile.sibling(PATH, "deleted"), "deleted").is_cleared(A))


func test_remove_keeps_main_and_backup_when_the_deleted_copy_cannot_be_made() -> void:
	SaveFile.write(PATH, _progress([A]))
	SaveFile.write(PATH, _progress([A, B]))
	# A folder with a file in it sits where the deleted copy goes, so renaming onto it fails.
	var blocker := SaveFile.sibling(PATH, "deleted")
	DirAccess.make_dir_recursive_absolute(blocker)
	var inside := FileAccess.open(blocker + "/keep.txt", FileAccess.WRITE)
	inside.close()
	SaveFile.remove(PATH)
	assert_push_error("could not set")
	assert_true(SaveFile.read(PATH, "slot 1").is_cleared(B), "the main save stays")
	assert_true(SaveFile.read(SaveFile.sibling(PATH, "backup"), "backup").is_cleared(A), "the backup stays")
	DirAccess.remove_absolute(blocker + "/keep.txt")
	DirAccess.remove_absolute(blocker)


func test_a_missing_main_with_an_unreadable_backup_loads_empty_and_says_so() -> void:
	_corrupt(SaveFile.sibling(PATH, "backup"))
	var loaded := SaveFile.read(PATH, "slot 1")
	assert_false(loaded.is_cleared(A))
	assert_push_error("could not be read")
