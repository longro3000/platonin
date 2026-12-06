# ABOUTME: Unit tests for ChapterProgress, the record of cleared levels, found secret hearts and extra foes: unlocking in
# ABOUTME: order, where the map cursor starts, counting, the extra foe cap, and saving to / loading from a ConfigFile.
extends GutTest

const A := "res://scenes/a.tscn"
const B := "res://scenes/b.tscn"
const C := "res://scenes/c.tscn"

var chapter: Chapter
var progress: ChapterProgress


func before_each() -> void:
	chapter = Chapter.new()
	chapter.levels = PackedStringArray([A, B, C])
	progress = ChapterProgress.new()


func test_nothing_is_cleared_at_first() -> void:
	assert_false(progress.is_cleared(A))
	assert_eq(progress.cleared_count(chapter), 0)


func test_only_the_first_level_is_open_at_first() -> void:
	assert_true(progress.is_unlocked(chapter, A))
	assert_false(progress.is_unlocked(chapter, B))
	assert_false(progress.is_unlocked(chapter, C))


func test_clearing_a_level_opens_the_next() -> void:
	progress.mark_cleared(A)
	assert_true(progress.is_cleared(A))
	assert_true(progress.is_unlocked(chapter, B))
	assert_false(progress.is_unlocked(chapter, C))


func test_cleared_levels_stay_open() -> void:
	progress.mark_cleared(A)
	progress.mark_cleared(B)
	assert_true(progress.is_unlocked(chapter, A))
	assert_true(progress.is_unlocked(chapter, B))
	assert_true(progress.is_unlocked(chapter, C))


func test_levels_outside_the_chapter_are_never_open() -> void:
	assert_false(progress.is_unlocked(chapter, "res://elsewhere.tscn"))


func test_clearing_twice_counts_once() -> void:
	progress.mark_cleared(A)
	progress.mark_cleared(A)
	assert_eq(progress.cleared_count(chapter), 1)


func test_frontier_is_the_first_open_level_not_yet_cleared() -> void:
	assert_eq(progress.frontier(chapter), 0)
	progress.mark_cleared(A)
	assert_eq(progress.frontier(chapter), 1)


func test_frontier_stays_on_the_last_level_once_all_are_cleared() -> void:
	for path in [A, B, C]:
		progress.mark_cleared(path)
	assert_eq(progress.frontier(chapter), 2)
	assert_true(progress.is_chapter_cleared(chapter))


func test_chapter_is_not_cleared_until_every_level_is() -> void:
	progress.mark_cleared(A)
	progress.mark_cleared(C)
	assert_false(progress.is_chapter_cleared(chapter))


func test_round_trips_through_a_config_file() -> void:
	progress.mark_cleared(A)
	progress.mark_cleared(B)
	var config := ConfigFile.new()
	progress.write_to(config)
	var loaded := ChapterProgress.new()
	loaded.read_from(config)
	assert_true(loaded.is_cleared(A))
	assert_true(loaded.is_cleared(B))
	assert_false(loaded.is_cleared(C))


func test_reading_an_empty_config_clears_nothing() -> void:
	progress.mark_cleared(A)
	progress.read_from(ConfigFile.new())
	assert_false(progress.is_cleared(A))


# --- secret hearts ---

func test_no_secret_hearts_at_first() -> void:
	assert_eq(progress.secret_hearts(), 0)
	assert_false(progress.is_secret_found(B))
	assert_false(progress.chapter_secret_found(chapter))


func test_each_found_secret_heart_counts_once() -> void:
	progress.mark_secret_found(B)
	progress.mark_secret_found(B)
	assert_true(progress.is_secret_found(B))
	assert_eq(progress.secret_hearts(), 1)
	assert_true(progress.chapter_secret_found(chapter))


func test_secret_hearts_add_up_across_chapters() -> void:
	progress.mark_secret_found(B)
	progress.mark_secret_found("res://scenes/other_chapter.tscn")
	assert_eq(progress.secret_hearts(), 2)


# --- extra foes ---

func test_no_extra_foes_at_first() -> void:
	assert_eq(progress.extra_foes(A), 0)


func test_each_lost_run_adds_one_extra_foe() -> void:
	progress.add_extra_foe(A, 3)
	progress.add_extra_foe(A, 3)
	assert_eq(progress.extra_foes(A), 2)
	assert_eq(progress.extra_foes(B), 0, "only on the level that was lost")


func test_extra_foes_stop_at_the_cap() -> void:
	for i in 5:
		progress.add_extra_foe(A, 3)
	assert_eq(progress.extra_foes(A), 3)


func test_a_level_without_foes_never_gains_any() -> void:
	progress.add_extra_foe(A, 0)
	assert_eq(progress.extra_foes(A), 0)


func test_clearing_a_level_resets_its_extra_foes() -> void:
	progress.add_extra_foe(A, 3)
	progress.add_extra_foe(A, 3)
	progress.mark_cleared(A)
	assert_eq(progress.extra_foes(A), 0)


func test_clearing_a_level_leaves_other_levels_extra_foes() -> void:
	progress.add_extra_foe(A, 3)
	progress.add_extra_foe(B, 3)
	progress.mark_cleared(A)
	assert_eq(progress.extra_foes(B), 1)


func test_a_level_cleared_before_still_gains_extra_foes_on_a_rerun() -> void:
	progress.mark_cleared(A)
	progress.add_extra_foe(A, 3)
	assert_eq(progress.extra_foes(A), 1)


func test_forgetting_extra_foes_resets_every_level_and_keeps_the_rest() -> void:
	progress.mark_cleared(A)
	progress.mark_secret_found(B)
	progress.learn_skill(&"spear_charge")
	progress.add_extra_foe(B, 3)
	progress.add_extra_foe("res://scenes/other_chapter.tscn", 3)
	progress.forget_extra_foes()
	assert_eq(progress.extra_foes(B), 0)
	assert_eq(progress.extra_foes("res://scenes/other_chapter.tscn"), 0)
	assert_true(progress.is_cleared(A))
	assert_true(progress.is_secret_found(B))
	assert_true(progress.knows_skill(&"spear_charge"))


func test_secrets_round_trip_through_a_config_file_but_extra_foes_are_never_saved() -> void:
	progress.mark_cleared(A)
	progress.mark_secret_found(B)
	progress.add_extra_foe(C, 4)
	var config := ConfigFile.new()
	progress.write_to(config)
	assert_false(config.has_section_key(ChapterProgress.SECTION, "extra_foes"), "extra foes stay out of the save")
	var loaded := ChapterProgress.new()
	loaded.read_from(config)
	assert_true(loaded.is_cleared(A))
	assert_true(loaded.is_secret_found(B))
	assert_eq(loaded.secret_hearts(), 1)
	assert_eq(loaded.extra_foes(C), 0)


func test_extra_foes_in_an_older_save_are_ignored() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "cleared", PackedStringArray([A]))
	config.set_value("progress", "extra_foes", {C: 3})
	progress.read_from(config)
	assert_true(progress.is_cleared(A))
	assert_eq(progress.extra_foes(C), 0)


func test_reading_a_save_from_before_secrets_and_foes_starts_them_empty() -> void:
	progress.mark_secret_found(B)
	progress.add_extra_foe(C, 4)
	var config := ConfigFile.new()
	config.set_value("progress", "cleared", PackedStringArray([A]))
	progress.read_from(config)
	assert_true(progress.is_cleared(A))
	assert_eq(progress.secret_hearts(), 0)
	assert_eq(progress.extra_foes(C), 0)


# --- skills learned from bosses ---

func test_no_skills_at_first() -> void:
	assert_false(progress.knows_skill(&"spear_charge"))
	assert_eq(progress.skills(), [] as Array[StringName])


func test_a_learned_skill_is_known_once() -> void:
	progress.learn_skill(&"spear_charge")
	progress.learn_skill(&"spear_charge")
	assert_true(progress.knows_skill(&"spear_charge"))
	assert_false(progress.knows_skill(&"other"))
	assert_eq(progress.skills(), [&"spear_charge"] as Array[StringName])


func test_skills_round_trip_through_a_config_file() -> void:
	progress.learn_skill(&"spear_charge")
	var config := ConfigFile.new()
	progress.write_to(config)
	var loaded := ChapterProgress.new()
	loaded.read_from(config)
	assert_true(loaded.knows_skill(&"spear_charge"))
