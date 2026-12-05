# ABOUTME: Unit tests for Chapter, the ordered list of level scenes that make up a chapter.
# ABOUTME: Covers level codes like "1-3", finding the next level, the last level ending the chapter, and its boss level.
extends GutTest

const A := "res://scenes/a.tscn"
const B := "res://scenes/b.tscn"
const C := "res://scenes/c.tscn"

var chapter: Chapter


func before_each() -> void:
	chapter = Chapter.new()
	chapter.number = 2
	chapter.title = "Test Chapter"
	chapter.levels = PackedStringArray([A, B, C])


func test_a_chapter_without_a_boss_level_has_no_boss() -> void:
	for path in [A, B, C]:
		assert_false(chapter.is_boss(path))


func test_the_boss_level_is_the_only_boss() -> void:
	chapter.boss_level = C
	assert_true(chapter.is_boss(C))
	assert_false(chapter.is_boss(B))
	assert_false(chapter.is_boss(""), "an empty path is never the boss")


func test_index_of_finds_each_level_in_order() -> void:
	assert_eq(chapter.index_of(A), 0)
	assert_eq(chapter.index_of(C), 2)


func test_index_of_unknown_level_is_minus_one() -> void:
	assert_eq(chapter.index_of("res://scenes/elsewhere.tscn"), -1)


func test_next_after_returns_the_following_level() -> void:
	assert_eq(chapter.next_after(A), B)
	assert_eq(chapter.next_after(B), C)


func test_last_level_has_no_next() -> void:
	assert_eq(chapter.next_after(C), "")
	assert_true(chapter.is_last(C))
	assert_false(chapter.is_last(A))


func test_unknown_level_has_no_next_and_is_not_last() -> void:
	assert_eq(chapter.next_after("res://x.tscn"), "")
	assert_false(chapter.is_last("res://x.tscn"))


func test_level_code_is_chapter_number_dash_position() -> void:
	assert_eq(chapter.level_code(A), "2-1")
	assert_eq(chapter.level_code(C), "2-3")


func test_level_code_of_unknown_level_is_empty() -> void:
	assert_eq(chapter.level_code("res://x.tscn"), "")


func test_a_chapter_shows_the_village_backdrop_unless_it_names_its_own() -> void:
	assert_eq(chapter.backdrop, "res://scenes/backdrop.tscn")
	assert_eq((load("res://resources/chapter_3.tres") as Chapter).backdrop, "res://scenes/bamboo_backdrop.tscn")
