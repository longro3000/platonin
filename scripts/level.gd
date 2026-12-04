# ABOUTME: Level rules: places the player at the spawn point, respawns them after falling or dying, and finishes on the goal.
# ABOUTME: Keeps the HUD in sync, resets on R or the HUD button, and moves on to the chapter's next level after the goal.
class_name Level
extends Node2D

signal respawned
signal completed
## Emitted with the fresh level that replaces this one after a reset.
signal restarted(fresh: Level)
## Emitted with the chapter's next level once it replaces this one after the goal.
signal advanced(next: Level)

## Any player position below this y counts as falling into a pit.
@export var kill_y: float = 900.0
## The chapter this level belongs to; after the goal, its next level is loaded.
@export var chapter: Chapter
## Name shown in the HUD next to the level code, e.g. "1-2  Rooftop Run".
@export var level_title: String = ""
## Seconds the completion message stays up before the next level loads.
@export var advance_delay: float = 1.5

@onready var player: Player = $Player
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var goal: Goal = $Goal
@onready var complete_label: Label = $HUD/CompleteLabel
@onready var health_bar: HealthBar = $HUD/HealthBar
@onready var reset_button: Button = $HUD/ResetButton
@onready var level_label: Label = $HUD/LevelLabel

var is_complete: bool = false

## Set once this level is being replaced (reset or next level), so it is only swapped out once.
var _leaving: bool = false
## Seconds left before the next level loads; counts only after the goal when there is a next level.
var _advance_left: float = -1.0


func _ready() -> void:
	player.respawn_at(spawn_point.global_position)
	goal.reached.connect(_on_goal_reached)
	complete_label.visible = false
	player.health_changed.connect(health_bar.show_health)
	player.died.connect(_on_player_died)
	health_bar.show_health(player.health.hp, player.health.max_hp)
	reset_button.pressed.connect(restart)
	level_label.text = _level_name()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"reset"):
		restart()


## Throws this level away and puts a fresh copy of the same scene in its place, at the end of the frame.
## Everything goes back to its starting state: player, hearts, enemies, dummies and the goal.
func restart() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_in.call_deferred(scene_file_path, restarted)


## Replaces this level with a fresh instance of scene_path, then emits done with it.
func _swap_in(scene_path: String, done: Signal) -> void:
	var fresh: Level = load(scene_path).instantiate()
	var tree := get_tree()
	var parent := get_parent()
	var index := get_index()
	var was_current := tree.current_scene == self
	# Leave the tree first so the old camera and HUD never overlap the fresh ones.
	parent.remove_child(self)
	parent.add_child(fresh)
	parent.move_child(fresh, index)
	if was_current:
		tree.current_scene = fresh
	done.emit(fresh)
	queue_free()


func _physics_process(delta: float) -> void:
	_tick_advance(delta)
	if player.global_position.y > kill_y:
		player.respawn_at(spawn_point.global_position)
		respawned.emit()


func _on_player_died() -> void:
	player.revive()
	player.respawn_at(spawn_point.global_position)
	respawned.emit()


func _on_goal_reached() -> void:
	if is_complete:
		return
	is_complete = true
	var next := _next_level()
	complete_label.text = "Level complete!" if next != "" or chapter == null else "Chapter complete!"
	complete_label.visible = true
	if next != "":
		_advance_left = advance_delay
	completed.emit()


func _tick_advance(delta: float) -> void:
	if _advance_left < 0.0 or _leaving:
		return
	_advance_left -= delta
	if _advance_left <= 0.0:
		_leaving = true
		_swap_in.call_deferred(_next_level(), advanced)


## The chapter's level after this one, or "" when this is the last (or there is no chapter).
func _next_level() -> String:
	return chapter.next_after(scene_file_path) if chapter else ""


## "1-2  Rooftop Run": the level code from the chapter, then the title.
func _level_name() -> String:
	var code := chapter.level_code(scene_file_path) if chapter else ""
	return ("%s  %s" % [code, level_title]).strip_edges()
