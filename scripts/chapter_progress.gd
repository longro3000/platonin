# ABOUTME: Which levels the player has cleared, and the unlock rules built on it: a chapter opens once the one before is
# ABOUTME: cleared, and in it each level once the level before it is cleared. Saves into a ConfigFile section.
class_name ChapterProgress
extends RefCounted

const SECTION := "progress"
const KEY := "cleared"

## Cleared level scene path -> true. Keyed by path so reordering a chapter keeps what was cleared.
var _cleared: Dictionary = {}


func mark_cleared(scene_path: String) -> void:
	_cleared[scene_path] = true


func is_cleared(scene_path: String) -> bool:
	return _cleared.has(scene_path)


func is_unlocked(chapter: Chapter, scene_path: String) -> bool:
	var index := chapter.index_of(scene_path)
	if index < 0:
		return false
	return index == 0 or is_cleared(chapter.levels[index - 1])


## The first chapter is always open; each later one opens once every level of the chapter before it is cleared.
func is_chapter_unlocked(campaign: Campaign, chapter: Chapter) -> bool:
	var earlier := campaign.before(chapter)
	if earlier == null:
		return campaign.chapters.has(chapter)
	return is_chapter_cleared(earlier)


## A level can be played when its chapter is open and the level is unlocked within it.
func is_open(campaign: Campaign, chapter: Chapter, scene_path: String) -> bool:
	return is_chapter_unlocked(campaign, chapter) and is_unlocked(chapter, scene_path)


## The chapter to show first: the earliest open chapter not yet cleared, or the last open one once all are cleared.
func current_chapter(campaign: Campaign) -> Chapter:
	var latest: Chapter = null
	for chapter in campaign.chapters:
		if not is_chapter_unlocked(campaign, chapter):
			break
		latest = chapter
		if not is_chapter_cleared(chapter):
			return chapter
	return latest


func cleared_count(chapter: Chapter) -> int:
	return Array(chapter.levels).filter(is_cleared).size()


func is_chapter_cleared(chapter: Chapter) -> bool:
	return cleared_count(chapter) == chapter.levels.size()


## Index of the level to play next: the first open level not yet cleared, or the last level once all are cleared.
func frontier(chapter: Chapter) -> int:
	for i in chapter.levels.size():
		if is_unlocked(chapter, chapter.levels[i]) and not is_cleared(chapter.levels[i]):
			return i
	return chapter.levels.size() - 1


func write_to(config: ConfigFile) -> void:
	config.set_value(SECTION, KEY, PackedStringArray(_cleared.keys()))


## Replaces what is cleared with what the config holds (nothing, for an empty config).
func read_from(config: ConfigFile) -> void:
	_cleared.clear()
	var saved: Variant = config.get_value(SECTION, KEY, PackedStringArray())
	if saved is PackedStringArray:
		for path in saved:
			_cleared[path] = true
