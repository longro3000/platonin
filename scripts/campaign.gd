# ABOUTME: The game's chapters in play order (resources/campaign.tres). The chapter map uses it to find a level's
# ABOUTME: chapter and to walk between chapters; ChapterProgress uses it to open a chapter once the one before is cleared.
class_name Campaign
extends Resource

@export var chapters: Array[Chapter] = []


## The chapter holding the level scene, or null.
func chapter_of(scene_path: String) -> Chapter:
	for chapter in chapters:
		if chapter.index_of(scene_path) >= 0:
			return chapter
	return null


## The chapter that follows, or null after the last.
func after(chapter: Chapter) -> Chapter:
	var index := chapters.find(chapter)
	return chapters[index + 1] if index >= 0 and index + 1 < chapters.size() else null


## The chapter that comes before, or null before the first.
func before(chapter: Chapter) -> Chapter:
	var index := chapters.find(chapter)
	return chapters[index - 1] if index > 0 else null
