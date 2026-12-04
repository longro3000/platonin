# ABOUTME: The chapter map: a road through the village with one stop per level, locked until the one before is cleared.
# ABOUTME: Left/right moves Hopmaru between open stops; Space/Enter or a click on an open stop starts that level.
class_name ChapterMap
extends Node2D

## Emitted with the level once it replaces the map.
signal level_started(level: Level)

## Seconds Hopmaru takes to walk from one stop to the next.
const WALK_TIME := 0.35
## Hopmaru stands this far above the stop he is on.
const CURSOR_LIFT := Vector2(0, -40)
## A click this close to a stop's center picks it.
const CLICK_RADIUS := 30.0

@export var chapter: Chapter
## Scene path of the level the player just cleared ("" when coming from anywhere else). The map starts Hopmaru on
## it, lights the road onward, then walks him to the next level.
var just_cleared: String = ""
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

@onready var _road: MapRoad = $Road
@onready var _cursor: Node2D = $Cursor
@onready var _title: Label = $UI/TitleLabel
@onready var _progress_label: Label = $UI/ProgressLabel
@onready var _info: Label = $UI/InfoLabel
@onready var _complete: Label = $UI/ChapterCompleteLabel


func _ready() -> void:
	var progress := _progress()
	var all_stops := stops()
	assert(all_stops.size() == chapter.levels.size(), "one map stop per chapter level")
	var points := PackedVector2Array()
	var lit: Array[bool] = []
	for i in all_stops.size():
		var path := chapter.levels[i]
		all_stops[i].set_level(chapter.level_code(path), chapter.title_of(path))
		all_stops[i].set_state(_state_of(path))
		points.append(all_stops[i].position)
		if i < all_stops.size() - 1:
			lit.append(progress.is_cleared(path))
	_road.set_road(points, lit)
	_title.text = "Chapter %d  -  %s" % [chapter.number, chapter.title]
	_progress_label.text = "%d / %d cleared" % [progress.cleared_count(chapter), chapter.levels.size()]
	_complete.visible = progress.is_chapter_cleared(chapter)
	_deaf_left = input_grace
	var cleared_index := chapter.index_of(just_cleared)
	if cleared_index >= 0:
		_select(cleared_index, false)
		if _progress().frontier(chapter) != cleared_index:
			_deaf_left = maxf(input_grace, reveal_delay + WALK_TIME)
		_walk_on_after_clear(cleared_index)
	else:
		_select(progress.frontier(chapter), false)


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
	if _deaf_left > 0.0:
		return
	if event.is_action_pressed(&"move_left"):
		_step(-1)
	elif event.is_action_pressed(&"move_right"):
		_step(1)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump"):
		_start_selected()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(get_canvas_transform().affine_inverse() * event.position)


func _state_of(path: String) -> MapStop.State:
	if _progress().is_cleared(path):
		return MapStop.State.CLEARED
	if _progress().is_unlocked(chapter, path):
		return MapStop.State.OPEN
	return MapStop.State.LOCKED


func _is_open(index: int) -> bool:
	return index >= 0 and index < chapter.levels.size() and _state_of(chapter.levels[index]) != MapStop.State.LOCKED


func _step(direction: int) -> void:
	if _is_open(selected + direction):
		_select(selected + direction, true)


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
