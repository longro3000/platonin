# ABOUTME: Reads and writes one save file safely: a checked temporary file, a backup of the previous save, a fallback to
# ABOUTME: that backup when the main file is unreadable, and deletes that keep a recoverable copy.
class_name SaveFile
extends RefCounted


## The file next to path with a tag before its extension: ("user://x/slot_1.cfg", "backup") gives "user://x/slot_1.backup.cfg".
static func sibling(path: String, tag: String) -> String:
	return "%s.%s.%s" % [path.get_basename(), tag, path.get_extension()]


## Saves progress to path. The new file is written aside and loaded back to check it before it replaces the current one,
## which becomes the backup. A failed check leaves the existing files untouched.
static func write(path: String, progress: ChapterProgress) -> bool:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var tmp := sibling(path, "tmp")
	var config := ConfigFile.new()
	progress.write_to(config)
	var err := config.save(tmp)
	if err == OK and _config(tmp) == null:
		err = ERR_FILE_CORRUPT
	if err != OK:
		DirAccess.remove_absolute(tmp)
		push_error("could not save progress to %s (error %d)" % [path, err])
		return false
	# A main file that can't be read is set aside as the broken copy, so it never replaces an older good backup.
	if FileAccess.file_exists(path):
		var aside := "backup" if _config(path) != null else "broken"
		if not _replace(path, sibling(path, aside)):
			push_error("could not move %s aside as its %s copy; the new save stays at %s" % [path, aside, tmp])
			return false
	if not _replace(tmp, path):
		push_error("could not move the new save from %s to %s" % [tmp, path])
		return false
	return true


## The progress saved at path. A missing file is empty progress without any message. An unreadable one is set aside as
## the broken copy and the backup is loaded in its place; with no readable backup either, progress is empty.
## label names the save in messages.
static func read(path: String, label: String) -> ChapterProgress:
	var backup := sibling(path, "backup")
	if not FileAccess.file_exists(path):
		if FileAccess.file_exists(backup) and _config(backup) == null:
			push_error("%s save could not be read and has no readable backup; starting empty" % label)
		return _load(backup, true)
	var progress := _load(path)
	if progress != null:
		return progress
	_replace(path, sibling(path, "broken"))
	progress = _load(backup)
	if progress == null:
		push_error("%s save could not be read and has no readable backup; starting empty" % label)
		return ChapterProgress.new()
	push_warning("%s save could not be read; loaded its backup" % label)
	return progress


## True when the main file or its backup exists.
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(sibling(path, "backup"))


## Deletes the save but keeps its latest readable state as the deleted copy, so the slot reads as empty yet can be
## recovered by hand. When the main file is unreadable or missing, the backup is that state and the unreadable main is
## set aside as the broken copy.
static func remove(path: String) -> void:
	var backup := sibling(path, "backup")
	if _config(path) != null:
		var deleted := sibling(path, "deleted")
		if not _replace(path, deleted):
			push_error("could not set %s aside as %s; the save and its backup were left as they are" % [path, deleted])
			return
		DirAccess.remove_absolute(backup)
		return
	if FileAccess.file_exists(path):
		_replace(path, sibling(path, "broken"))
	if FileAccess.file_exists(backup):
		_replace(backup, sibling(path, "deleted"))


## The progress in the file at path, or null when it is missing or unreadable (empty progress instead when or_empty is set).
static func _load(path: String, or_empty: bool = false) -> ChapterProgress:
	var config := _config(path)
	if config == null:
		return ChapterProgress.new() if or_empty else null
	var progress := ChapterProgress.new()
	progress.read_from(config)
	return progress


## Renames from onto to, removing any file already at to.
static func _replace(from: String, to: String) -> bool:
	if FileAccess.file_exists(to):
		DirAccess.remove_absolute(to)
	return DirAccess.rename_absolute(from, to) == OK


## The config in the file at path, or null when it is missing or unreadable. Godot's parser skips lines it can't make
## sense of without an error, so a file without the progress section (garbage, or cut short) counts as unreadable.
static func _config(path: String) -> ConfigFile:
	var config := ConfigFile.new()
	if config.load(path) != OK or not config.has_section(ChapterProgress.SECTION):
		return null
	return config
