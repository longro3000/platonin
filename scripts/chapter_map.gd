# ABOUTME: The chapter map: a road with one stop per level of a chapter, locked until the one before is cleared.
# ABOUTME: Left/right moves between open stops and chapters; Space/Enter or a click plays; the map key goes back to the slot screen. Opening it ends every rerun.
class_name ChapterMap
extends Node2D

## Emitted with the level once it replaces the map.
signal level_started(level: Level)

const StopScene := preload("res://scenes/map_stop.tscn")

## Seconds Hopmaru takes to walk from one stop to the next.
const WALK_TIME := 0.35
## Hopmaru stands this far above the stop he is on.
const CURSOR_LIFT := Vector2(0, -40)
## A click this close to a stop's center picks it.
const CLICK_RADIUS := 30.0

## Every chapter in play order; the map shows one at a time.
@export var campaign: Campaign
## The chapter on show. Left unset, the map picks the chapter of the level it came from, or else the chapter in play.
@export var chapter: Chapter
## Scene path of the slot screen the map key goes back to.
@export_file("*.tscn") var title_scene := "res://scenes/title.tscn"
## Scene path of the level the player just cleared ("" when coming from anywhere else). The map starts Hopmaru on
## it, lights the road onward, then walks him to the next level.
var just_cleared: String = ""
## Scene path of the level the player left for the map without clearing it ("" when none). The map opens on it.
var came_from: String = ""
## Seconds to wait before lighting the road and walking on after a clear.
var reveal_delay: float = 0.6
## Seconds after the map opens during which key presses and clicks are ignored, so a button still being mashed
## at the end of a level doesn't start one by accident. After a clear, input also waits until Hopmaru has walked on.
var input_grace: float = 0.25
## Index of the stop Hopmaru is on.
var selected: int = 0

var _starting := false
var _walk: Tween
## Seconds left before the map listens to input.
var _deaf_left: float = 0.0
## Whether each move action was held at its last event, so a held stick or key steps only once.
var _held_moves: Dictionary = {}

@onready var _road: MapRoad = $Road
@onready var _cursor: Node2D = $Cursor
@onready var _title: Label = $UI/TitleLabel
@onready var _progress_label: Label = $UI/ProgressLabel
@onready var _info: Label = $UI/InfoLabel
@onready var _complete: Label = $UI/ChapterCompleteLabel
@onready var _prev_chapter: Label = $UI/PrevChapterLabel
@onready var _next_chapter: Label = $UI/NextChapterLabel
@onready var _backdrop: Backdrop = $Backdrop


func _ready() -> void:
	# Back on the map, every level's lost-run difficulty (extra foes, a tougher boss) is forgotten.
	ProgressStore.of(self).forget_extra_foes()
	if chapter == null:
		chapter = _opening_chapter()
	_show(chapter)
	_deaf_left = input_grace
	var cleared_index := chapter.index_of(just_cleared)
	var left_index := chapter.index_of(came_from)
	if cleared_index >= 0:
		_select(cleared_index, false)
		if _progress().frontier(chapter) != cleared_index:
			_deaf_left = maxf(input_grace, reveal_delay + WALK_TIME)
		_walk_on_after_clear(cleared_index)
	elif left_index >= 0 and _is_open(left_index):
		_select(left_index, false)
	else:
		_select(_progress().frontier(chapter), false)


## The chapter of the level just cleared or left, or else the chapter in play.
func _opening_chapter() -> Chapter:
	for path in [just_cleared, came_from]:
		var of_level := campaign.chapter_of(path)
		if of_level:
			return of_level
	return _progress().current_chapter(campaign)


## Lays out the chapter's stops along its road and fills in its title, progress and the ways to other chapters.
func _show(shown: Chapter) -> void:
	chapter = shown
	var progress := _progress()
	for old in $Stops.get_children():
		$Stops.remove_child(old)
		old.queue_free()
	var lit: Array[bool] = []
	for i in chapter.levels.size():
		var path := chapter.levels[i]
		var stop: MapStop = StopScene.instantiate()
		stop.name = "Stop%d" % (i + 1)
		stop.position = chapter.map_stops[i]
		$Stops.add_child(stop)
		stop.set_level(chapter.level_code(path), chapter.title_of(path))
		stop.set_state(_state_of(path))
		stop.set_boss(chapter.is_boss_fight(path))
		if i < chapter.levels.size() - 1:
			lit.append(progress.is_cleared(path))
	assert(chapter.map_stops.size() == chapter.levels.size(), "one map stop per chapter level")
	_road.set_road(chapter.map_stops, lit)
	_show_backdrop(chapter.backdrop)
	_backdrop.set_tint(chapter.map_tint)
	_title.text = "Chapter %d  -  %s" % [chapter.number, chapter.title]
	var secret := "found" if progress.chapter_secret_found(chapter) else "hidden"
	_progress_label.text = "%d / %d cleared   -   Secret heart: %s" % [
		progress.cleared_count(chapter), chapter.levels.size(), secret]
	_complete.visible = progress.is_chapter_cleared(chapter)
	var earlier := campaign.before(chapter)
	var later := campaign.after(chapter)
	_prev_chapter.visible = earlier != null
	_prev_chapter.text = "<  Chapter %d" % earlier.number if earlier else ""
	_next_chapter.visible = later != null and progress.is_chapter_unlocked(campaign, later)
	_next_chapter.text = "Chapter %d  >" % later.number if later else ""


## Puts the chapter's scenery behind the map, replacing the one on show when it is a different scene.
func _show_backdrop(scene_path: String) -> void:
	if _backdrop.scene_file_path == scene_path:
		return
	var shown: Backdrop = load(scene_path).instantiate()
	_backdrop.add_sibling(shown)
	_backdrop.get_parent().move_child(shown, _backdrop.get_index())
	_backdrop.name = "OldBackdrop"
	_backdrop.queue_free()
	shown.name = "Backdrop"
	_backdrop = shown


func _progress() -> ChapterProgress:
	return ProgressStore.of(self).progress


## False for a moment after the map opens (see input_grace), while key presses and clicks are ignored.
func is_listening() -> bool:
	return _deaf_left <= 0.0


func stops() -> Array[MapStop]:
	var found: Array[MapStop] = []
	for child in $Stops.get_children():
		found.append(child as MapStop)
	return found


func road() -> MapRoad:
	return _road


func _process(delta: float) -> void:
	_deaf_left = maxf(_deaf_left - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	var pushed_left := _is_new_push(event, &"move_left")
	var pushed_right := _is_new_push(event, &"move_right")
	if _deaf_left > 0.0:
		return
	if pushed_left:
		_step(-1)
	elif pushed_right:
		_step(1)
	# Pad A starts a level through jump; ui_accept covers only Enter and Space.
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump"):
		_start_selected()
	elif event.is_action_pressed(&"map"):
		_back_to_slots()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(get_canvas_transform().affine_inverse() * event.position)


## True when the event takes the action from released to held, judged on Godot's combined state of every key, button
## and stick bound to it. Godot updates that state before the event reaches this handler, and a tilted stick sends an
## event per wiggle, so only the push that crosses from released to held counts.
func _is_new_push(event: InputEvent, action: StringName) -> bool:
	if not event.is_action(action):
		return false
	var held := Input.is_action_pressed(action)
	var was_held: bool = _held_moves.get(action, false)
	_held_moves[action] = held
	return held and not was_held


func _state_of(path: String) -> MapStop.State:
	if _progress().is_cleared(path):
		return MapStop.State.CLEARED
	if _progress().is_open(campaign, chapter, path):
		return MapStop.State.OPEN
	return MapStop.State.LOCKED


func _is_open(index: int) -> bool:
	return index >= 0 and index < chapter.levels.size() and _state_of(chapter.levels[index]) != MapStop.State.LOCKED


## Moves to the next open stop that way; past the chapter's last stop (or before its first) walks on into the next
## (or back into the previous) chapter, when that chapter is open.
func _step(direction: int) -> void:
	if _is_open(selected + direction):
		_select(selected + direction, true)
		return
	var beyond := campaign.after(chapter) if direction > 0 else campaign.before(chapter)
	var at_end := selected == (chapter.levels.size() - 1 if direction > 0 else 0)
	if beyond and at_end and _progress().is_chapter_unlocked(campaign, beyond):
		_show(beyond)
		_select(0 if direction > 0 else chapter.levels.size() - 1, false)


## Lights the stretch of road past the cleared stop, then walks Hopmaru on to the next level to play.
func _walk_on_after_clear(cleared_index: int) -> void:
	var next := _progress().frontier(chapter)
	if next == cleared_index:
		return
	if cleared_index < _road.lit_segments().size():
		_road.reveal(cleared_index, reveal_delay)
	await get_tree().create_timer(reveal_delay).timeout
	if is_inside_tree() and selected == cleared_index:
		_select(next, true)


func _select(index: int, walk: bool) -> void:
	selected = index
	var all_stops := stops()
	for i in all_stops.size():
		all_stops[i].set_selected(i == index)
	var path := chapter.levels[index]
	var status := "Cleared" if _progress().is_cleared(path) else "New"
	_info.text = "%s  %s  -  %s" % [chapter.level_code(path), chapter.title_of(path), status]
	var target := all_stops[index].position + CURSOR_LIFT
	if _walk:
		_walk.kill()
	if walk:
		_walk = create_tween()
		_walk.tween_property(_cursor, "position", target, WALK_TIME)
	else:
		_cursor.position = target


func _click(at: Vector2) -> void:
	var all_stops := stops()
	for i in all_stops.size():
		if at.distance_to(all_stops[i].global_position) <= CLICK_RADIUS and _is_open(i):
			_select(i, false)
			_start_selected()
			return


func _start_selected() -> void:
	if _starting or not _is_open(selected):
		return
	_starting = true
	_swap_in_level.call_deferred(chapter.levels[selected])


func _swap_in_level(path: String) -> void:
	var level: Level = load(path).instantiate()
	SceneSwap.replace(self, level)
	level_started.emit(level)


func _back_to_slots() -> void:
	if _starting:
		return
	_starting = true
	_swap_in_slot_screen.call_deferred()


func _swap_in_slot_screen() -> void:
	SceneSwap.replace(self, load(title_scene).instantiate())
