# ABOUTME: Level rules: places the player at the spawn point, respawns them after falling or dying, and finishes on the goal.
# ABOUTME: Keeps the HUD in sync, resets on R, saves the level as cleared at the goal, then returns to the chapter map.
class_name Level
extends Node2D

signal respawned
signal completed
## Emitted with the fresh level that replaces this one after a reset.
signal restarted(fresh: Level)
## Emitted with the chapter map once it replaces this level (after the goal, or on the Map key or button).
signal left_for_map(map: ChapterMap)

## Any player position below this y counts as falling into a pit.
@export var kill_y: float = 900.0
## The chapter this level belongs to; reaching the goal saves the level as cleared in it.
@export var chapter: Chapter
## Name shown in the HUD next to the level code, e.g. "1-2  Rooftop Run".
@export var level_title: String = ""
## Seconds the completion message stays up before the chapter map comes back.
@export var advance_delay: float = 1.5
@export_file("*.tscn") var map_scene: String = "res://scenes/chapter_map.tscn"

@onready var player: Player = $Player
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var goal: Goal = $Goal
@onready var complete_label: Label = $HUD/CompleteLabel
@onready var health_bar: HealthBar = $HUD/HealthBar
@onready var reset_button: Button = $HUD/ResetButton
@onready var level_label: Label = $HUD/LevelLabel
@onready var map_button: Button = $HUD/MapButton

var is_complete: bool = false

## Set once this level is being replaced (reset or map), so it is only swapped out once.
var _leaving: bool = false
## Seconds left before the chapter map comes back; counts only after the goal.
var _advance_left: float = -1.0


func _ready() -> void:
	player.respawn_at(spawn_point.global_position)
	goal.reached.connect(_on_goal_reached)
	complete_label.visible = false
	player.health_changed.connect(health_bar.show_health)
	player.died.connect(_on_player_died)
	health_bar.show_health(player.health.hp, player.health.max_hp)
	reset_button.pressed.connect(restart)
	map_button.pressed.connect(back_to_map)
	level_label.text = _level_name()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"reset"):
		restart()
	elif event.is_action_pressed(&"map"):
		back_to_map()


## Throws this level away and puts a fresh copy of the same scene in its place, at the end of the frame.
## Everything goes back to its starting state: player, hearts, enemies, dummies and the goal.
func restart() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_in_fresh_copy.call_deferred()


## Leaves for the chapter map at the end of the frame. Only a level reached through its goal counts as cleared.
func back_to_map() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_in_map.call_deferred(scene_file_path if is_complete else "")


func _swap_in_fresh_copy() -> void:
	var fresh: Level = load(scene_file_path).instantiate()
	SceneSwap.replace(self, fresh)
	restarted.emit(fresh)


func _swap_in_map(just_cleared: String) -> void:
	var map: ChapterMap = load(map_scene).instantiate()
	map.just_cleared = just_cleared
	map.came_from = scene_file_path
	SceneSwap.replace(self, map)
	left_for_map.emit(map)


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
	var last := chapter != null and chapter.is_last(scene_file_path)
	complete_label.text = "Chapter complete!" if last else "Level complete!"
	complete_label.visible = true
	if chapter:
		ProgressStore.of(self).mark_cleared(scene_file_path)
		_advance_left = advance_delay
	completed.emit()


func _tick_advance(delta: float) -> void:
	if _advance_left < 0.0 or _leaving:
		return
	_advance_left -= delta
	if _advance_left <= 0.0:
		back_to_map()


## "1-2  Rooftop Run": the level code from the chapter, then the title.
func _level_name() -> String:
	var code := chapter.level_code(scene_file_path) if chapter else ""
	return ("%s  %s" % [code, level_title]).strip_edges()
