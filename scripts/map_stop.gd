# ABOUTME: One level's stop on the chapter map: a marker that shows locked, open or cleared, and the level's name.
# ABOUTME: The chapter map sets its level, state and whether the cursor is on it.
class_name MapStop
extends Node2D

enum State { LOCKED, OPEN, CLEARED }

const TEXTURES := {
	State.LOCKED: preload("res://assets/ui/stop_locked.png"),
	State.OPEN: preload("res://assets/ui/stop_open.png"),
	State.CLEARED: preload("res://assets/ui/stop_cleared.png"),
}
const MARKER_SCALE := 3.0
## The selected stop's marker is drawn this much bigger.
const SELECTED_GROWTH := 1.25
const LOCKED_TEXT := Color(0.6, 0.62, 0.7)

var state: State = State.LOCKED

@onready var _marker: Sprite2D = $Marker
@onready var _name: Label = $Name


func set_level(code: String, title: String) -> void:
	_name.text = "%s\n%s" % [code, title]


func set_state(value: State) -> void:
	state = value
	_marker.texture = TEXTURES[value]
	_name.modulate = LOCKED_TEXT if value == State.LOCKED else Color.WHITE


func set_selected(selected: bool) -> void:
	var size := MARKER_SCALE * (SELECTED_GROWTH if selected else 1.0)
	_marker.scale = Vector2(size, size)


func label_text() -> String:
	return _name.text
