# ABOUTME: Which levels the player has cleared, secret hearts found, extra foes each lost level holds and skills learned
# ABOUTME: from bosses, plus the unlock rules: a chapter opens once the one before is cleared. Saves into a ConfigFile.
class_name ChapterProgress
extends RefCounted

const SECTION := "progress"
const KEY := "cleared"
const SECRETS_KEY := "secret_hearts"
const EXTRA_FOES_KEY := "extra_foes"
const SKILLS_KEY := "skills"

## Cleared level scene path -> true. Keyed by path so reordering a chapter keeps what was cleared.
var _cleared: Dictionary = {}
## Scene path of a level whose secret heart was picked up -> true.
var _secrets: Dictionary = {}
## Level scene path -> extra foes it spawns, one more for each run lost there.
var _extra_foes: Dictionary = {}
## Skills learned from beaten bosses, in the order learned.
var _skills: Array[StringName] = []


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


func mark_secret_found(scene_path: String) -> void:
	_secrets[scene_path] = true


func is_secret_found(scene_path: String) -> bool:
	return _secrets.has(scene_path)


## Bonus max hearts: one for every secret heart found.
func secret_hearts() -> int:
	return _secrets.size()


func chapter_secret_found(chapter: Chapter) -> bool:
	return Array(chapter.levels).any(is_secret_found)


func extra_foes(scene_path: String) -> int:
	return _extra_foes.get(scene_path, 0)


## One more foe for the level after a lost run, up to cap (the level's own foe count, so it can at most double).
func add_extra_foe(scene_path: String, cap: int) -> void:
	var count := mini(extra_foes(scene_path) + 1, cap)
	if count > 0:
		_extra_foes[scene_path] = count


func chapter_extra_foes(chapter: Chapter) -> int:
	var total := 0
	for path in chapter.levels:
		total += extra_foes(path)
	return total


## Sends every extra foe in the chapter away; cleared levels and secret hearts stay.
func clear_extra_foes(chapter: Chapter) -> void:
	for path in chapter.levels:
		_extra_foes.erase(path)


func learn_skill(skill: StringName) -> void:
	if not knows_skill(skill):
		_skills.append(skill)


func knows_skill(skill: StringName) -> bool:
	return skill in _skills


func skills() -> Array[StringName]:
	return _skills.duplicate()


func write_to(config: ConfigFile) -> void:
	config.set_value(SECTION, KEY, PackedStringArray(_cleared.keys()))
	config.set_value(SECTION, SECRETS_KEY, PackedStringArray(_secrets.keys()))
	config.set_value(SECTION, EXTRA_FOES_KEY, _extra_foes.duplicate())
	config.set_value(SECTION, SKILLS_KEY, PackedStringArray(_skills))


## Replaces everything with what the config holds (nothing, for an empty config or keys a save doesn't have yet).
func read_from(config: ConfigFile) -> void:
	_cleared = _path_set(config.get_value(SECTION, KEY, PackedStringArray()))
	_secrets = _path_set(config.get_value(SECTION, SECRETS_KEY, PackedStringArray()))
	_extra_foes.clear()
	var foes: Variant = config.get_value(SECTION, EXTRA_FOES_KEY, {})
	if foes is Dictionary:
		for path in foes:
			if path is String and foes[path] is int and foes[path] > 0:
				_extra_foes[path] = foes[path]
	_skills.clear()
	var skills_saved: Variant = config.get_value(SECTION, SKILLS_KEY, PackedStringArray())
	if skills_saved is PackedStringArray:
		for skill in skills_saved:
			learn_skill(StringName(skill))


static func _path_set(saved: Variant) -> Dictionary:
	var paths := {}
	if saved is PackedStringArray:
		for path in saved:
			paths[path] = true
	return paths
