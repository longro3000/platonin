# ABOUTME: The slot screen the game starts on: three save slots with their progress, a cursor, Space/A to play one, and a
# ABOUTME: 2 second hold of reset to delete a used slot. A picked slot opens the chapter map on its current chapter.
class_name TitleScreen
extends Node2D

## Emitted with the chapter map once it replaces the slot screen.
signal slot_started(map: ChapterMap)

## Seconds reset must be held to delete a slot.
const DELETE_HOLD := 2.0

## Every chapter in play order; a slot's line and its opening chapter come from it.
@export var campaign: Campaign
@export_file("*.tscn") var map_scene := "res://scenes/chapter_map.tscn"
## Seconds after the screen opens during which key presses and clicks are ignored, so a button still being mashed
## when the player came back from the map doesn't pick a slot by accident.
var input_grace: float = 0.25
## The slot under the cursor, 1 to SaveSlots.COUNT.
var selected: int = 1

var _starting := false
## Seconds left before the screen listens to input.
var _deaf_left: float = 0.0
## Seconds reset has been held on the selected slot; negative once that hold has deleted, until reset is let go.
var _held_for: float = 0.0
## Whether each move action was held at its last event, so a held stick or key steps only once.
var _held_moves: Dictionary = {}

@onready var _lines: Array[Label] = [$UI/Slot1, $UI/Slot2, $UI/Slot3]
@onready var _hold_bar: ProgressBar = $UI/HoldBar


func _ready() -> void:
	selected = _store().slots.last_played()
	_deaf_left = input_grace
	_refresh()


## The Progress autoload, looked up by path so a headless `-s` script can compile this one.
func _store() -> ProgressStore:
	return ProgressStore.of(self)


## The Controls autoload, looked up by path for the same reason.
func _controls() -> ControlPrompts:
	return get_node("/root/Controls")


func _process(delta: float) -> void:
	_deaf_left = maxf(_deaf_left - delta, 0.0)
	if _held_for > 0.0:
		_held_for += delta
		if _held_for >= DELETE_HOLD:
			_store().slots.delete(selected)
			_held_for = -1.0
		_refresh()


## Each slot's line: "Slot N   " and what is in it, with "> " in front of the one under the cursor. While reset is held
## on a used slot, that slot's line is the warning instead.
func slot_lines() -> Array[String]:
	var lines: Array[String] = []
	for slot in range(1, SaveSlots.COUNT + 1):
		if slot == selected and _held_for > 0.0:
			lines.append(_controls().fill("Hold {reset} to delete Slot %d" % slot))
			continue
		var marker := "> " if slot == selected else "  "
		lines.append("%sSlot %d   %s" % [marker, slot, _store().slots.summary(slot, campaign)])
	return lines


## How far the delete hold has got, from 0 (not holding) to 1.
func delete_progress() -> float:
	return clampf(_held_for / DELETE_HOLD, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	var pushed_up := _is_new_push(event, &"move_up")
	var pushed_down := _is_new_push(event, &"move_down")
	if event.is_action_released(&"reset"):
		_held_for = 0.0
		_refresh()
	if _deaf_left > 0.0:
		return
	if pushed_up:
		_move_to(selected - 1)
	elif pushed_down:
		_move_to(selected + 1)
	elif event.is_action_pressed(&"reset", false, true):
		_start_hold()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump"):
		_play(selected)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(event.position)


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


func _move_to(slot: int) -> void:
	_held_for = 0.0
	selected = clampi(slot, 1, SaveSlots.COUNT)
	_refresh()


## Starts the delete hold, on a used slot only.
func _start_hold() -> void:
	if _held_for == 0.0 and _store().slots.is_used(selected):
		_held_for = 0.001
		_refresh()


func _click(at: Vector2) -> void:
	for i in _lines.size():
		if _lines[i].get_global_rect().has_point(at):
			selected = i + 1
			_play(selected)
			return


func _refresh() -> void:
	var lines := slot_lines()
	for i in _lines.size():
		_lines[i].text = lines[i]
		_lines[i].modulate = Color.WHITE if i + 1 == selected else Color(1, 1, 1, 0.7)
	_hold_bar.visible = _held_for > 0.0
	_hold_bar.value = delete_progress()


func _play(slot: int) -> void:
	if _starting:
		return
	_starting = true
	_swap_in_map.call_deferred(slot)


func _swap_in_map(slot: int) -> void:
	_store().use_slot(slot)
	var map: ChapterMap = load(map_scene).instantiate()
	map.campaign = campaign
	map.chapter = _store().progress.current_chapter(campaign)
	SceneSwap.replace(self, map)
	slot_started.emit(map)
