# ABOUTME: Integration tests for ProgressStore, which keeps cleared levels in a save file on disk: saving on every
# ABOUTME: clear, loading it back, starting empty when the file is missing or unreadable, and wiping it.
extends GutTest

const PATH := "user://test_progress_store.cfg"
const A := "res://scenes/a.tscn"
const B := "res://scenes/b.tscn"


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func _store() -> ProgressStore:
	var store := ProgressStore.new()
	store.use_file(PATH)
	add_child_autofree(store)
	return store


func test_starts_empty_without_a_save_file() -> void:
	assert_false(_store().progress.is_cleared(A))


func test_clearing_a_level_is_saved_right_away() -> void:
	_store().mark_cleared(A)
	assert_true(FileAccess.file_exists(PATH))
	var reloaded := _store()
	assert_true(reloaded.progress.is_cleared(A))
	assert_false(reloaded.progress.is_cleared(B))


func test_unreadable_save_file_starts_empty() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("this is [not a config")
	file.close()
	assert_false(_store().progress.is_cleared(A))


func test_clear_wipes_progress_and_the_file() -> void:
	var store := _store()
	store.mark_cleared(A)
	store.clear()
	assert_false(store.progress.is_cleared(A))
	assert_false(FileAccess.file_exists(PATH))


func test_use_file_fresh_ignores_what_was_saved() -> void:
	_store().mark_cleared(A)
	var store := ProgressStore.new()
	store.use_file(PATH, true)
	add_child_autofree(store)
	assert_false(store.progress.is_cleared(A))


func test_the_game_keeps_progress_in_the_progress_autoload() -> void:
	assert_true(Progress is ProgressStore)
	assert_eq(ProjectSettings.get_setting("autoload/Progress"), "*res://scripts/progress_store.gd")


func test_tests_never_touch_the_players_save_file() -> void:
	assert_ne(Progress.save_path, ProgressStore.PLAYER_SAVE)
