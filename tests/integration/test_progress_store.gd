# ABOUTME: Integration tests for ProgressStore, which keeps cleared levels, secret hearts and skills in a save file (saving on
# ABOUTME: every change, loading it back, starting empty when it's missing or unreadable, wiping it but keeping a deleted copy) and extra foes in memory.
extends GutTest

const PATH := "user://test_progress_store.cfg"
const A := "res://scenes/a.tscn"
const B := "res://scenes/b.tscn"


func before_each() -> void:
	_remove_files()


func after_all() -> void:
	_remove_files()


func _remove_files() -> void:
	DirAccess.remove_absolute(PATH)
	for tag in ["tmp", "backup", "broken", "deleted"]:
		DirAccess.remove_absolute(SaveFile.sibling(PATH, tag))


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
	assert_push_error("could not be read")
	assert_true(FileAccess.file_exists(SaveFile.sibling(PATH, "broken")))


func test_clear_wipes_progress_and_keeps_a_deleted_copy() -> void:
	var store := _store()
	store.mark_cleared(A)
	store.clear()
	assert_false(store.progress.is_cleared(A))
	assert_false(SaveFile.exists(PATH))
	assert_true(SaveFile.read(SaveFile.sibling(PATH, "deleted"), "deleted").is_cleared(A))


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


func test_a_found_secret_heart_is_saved_right_away() -> void:
	_store().mark_secret_found(A)
	assert_true(_store().progress.is_secret_found(A))


func test_extra_foes_last_while_retrying_but_are_never_saved() -> void:
	var store := _store()
	store.mark_cleared(B)
	store.add_extra_foe(A, 2)
	store.add_extra_foe(A, 2)
	assert_eq(store.progress.extra_foes(A), 2)
	assert_eq(_store().progress.extra_foes(A), 0, "a restarted game starts every level at its own difficulty")


func test_forgetting_extra_foes_sends_them_all_away() -> void:
	var store := _store()
	store.add_extra_foe(A, 2)
	store.add_extra_foe(B, 2)
	store.forget_extra_foes()
	assert_eq(store.progress.extra_foes(A), 0)
	assert_eq(store.progress.extra_foes(B), 0)


func test_a_learned_skill_is_saved_right_away() -> void:
	_store().learn_skill(&"spear_charge")
	assert_true(_store().progress.knows_skill(&"spear_charge"))
