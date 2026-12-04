# ABOUTME: Unit tests for ChapterProgress, the record of cleared levels: unlocking in order, where the map cursor
# ABOUTME: starts, counting cleared levels, and saving to / loading from a ConfigFile.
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
