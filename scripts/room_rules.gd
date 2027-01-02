# ABOUTME: A locked fight room's rules: which of its doors stand shut. Waiting, every door is open; entered, all shut;
# ABOUTME: left (a pit fall), only the entry door opens; once its last foe is beaten, every door opens for good. Pure logic.
class_name RoomRules
extends RefCounted

## WAITING: not entered yet. SHUT: Hopmaru is inside. REOPENED: he left a shut room (a pit fall), so the way he came
## in opens and the rest stay shut. CLEARED: every foe is beaten, and nothing shuts it again.
enum State { WAITING, SHUT, REOPENED, CLEARED }

var state: State = State.WAITING

## The door he came in by, the last time he entered.
var _entry_door: int = -1


## He walked in by the door at door_index: every door shuts. A cleared or already shut room stays as it is.
func enter(door_index: int) -> void:
	if state != State.WAITING and state != State.REOPENED:
		return
	state = State.SHUT
	_entry_door = door_index


## He is out of a shut room (only a pit fall takes him out): the entry door opens, the others stay shut.
func leave() -> void:
	if state == State.SHUT:
		state = State.REOPENED


## One of the room's foes is beaten, with remaining still standing. The last one clears the room, whatever its state.
func foe_beaten(remaining: int) -> void:
	if remaining == 0:
		state = State.CLEARED


func door_shut(door_index: int) -> bool:
	match state:
		State.SHUT:
			return true
		State.REOPENED:
			return door_index != _entry_door
	return false
