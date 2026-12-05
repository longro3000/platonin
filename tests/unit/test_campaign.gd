# ABOUTME: Unit tests for Campaign, the chapters in play order: finding a level's chapter, the chapters either side
# ABOUTME: of one, and (with ChapterProgress) which chapters are open and which one the map opens on.
extends GutTest

var one: Chapter
var two: Chapter
var three: Chapter
var campaign: Campaign
var progress: ChapterProgress


func _chapter(number: int, paths: Array) -> Chapter:
	var chapter := Chapter.new()
	chapter.number = number
	chapter.levels = PackedStringArray(paths)
	return chapter


func _clear(chapter: Chapter) -> void:
	for path in chapter.levels:
		progress.mark_cleared(path)


func before_each() -> void:
	one = _chapter(1, ["res://1a.tscn", "res://1b.tscn"])
	two = _chapter(2, ["res://2a.tscn", "res://2b.tscn"])
	three = _chapter(3, ["res://3a.tscn"])
	campaign = Campaign.new()
	campaign.chapters = [one, two, three]
	progress = ChapterProgress.new()


func test_finds_the_chapter_a_level_belongs_to() -> void:
	assert_eq(campaign.chapter_of("res://2b.tscn"), two)
	assert_null(campaign.chapter_of("res://elsewhere.tscn"))
	assert_null(campaign.chapter_of(""))


func test_chapters_either_side() -> void:
	assert_eq(campaign.after(one), two)
	assert_eq(campaign.before(two), one)
	assert_null(campaign.after(three), "nothing after the last chapter")
	assert_null(campaign.before(one), "nothing before the first")


func test_only_the_first_chapter_is_open_at_first() -> void:
	assert_true(progress.is_chapter_unlocked(campaign, one))
	assert_false(progress.is_chapter_unlocked(campaign, two))
	assert_false(progress.is_chapter_unlocked(campaign, three))


func test_a_chapter_opens_once_the_one_before_is_cleared() -> void:
	progress.mark_cleared("res://1a.tscn")
	assert_false(progress.is_chapter_unlocked(campaign, two), "half a chapter is not enough")
	_clear(one)
	assert_true(progress.is_chapter_unlocked(campaign, two))
	assert_false(progress.is_chapter_unlocked(campaign, three))


func test_a_level_is_open_only_when_its_chapter_is() -> void:
	assert_false(progress.is_open(campaign, two, "res://2a.tscn"))
	_clear(one)
	assert_true(progress.is_open(campaign, two, "res://2a.tscn"))
	assert_false(progress.is_open(campaign, two, "res://2b.tscn"), "still one level at a time")


func test_the_map_opens_on_the_first_chapter_not_yet_cleared() -> void:
	assert_eq(progress.current_chapter(campaign), one)
	_clear(one)
	assert_eq(progress.current_chapter(campaign), two)
	_clear(two)
	_clear(three)
	assert_eq(progress.current_chapter(campaign), three, "everything cleared: the last chapter")
