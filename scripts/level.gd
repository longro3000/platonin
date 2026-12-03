# ABOUTME: Level rules: places the player at the spawn point, respawns them after falling, and finishes on the goal.
# ABOUTME: Emits respawned and completed so UI, sounds and tests can react.
class_name Level
extends Node2D

signal respawned
signal completed

## Any player position below this y counts as falling into a pit.
@export var kill_y: float = 900.0

@onready var player: Player = $Player
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var goal: Goal = $Goal
@onready var complete_label: Label = $HUD/CompleteLabel

var is_complete: bool = false


func _ready() -> void:
	player.respawn_at(spawn_point.global_position)
	goal.reached.connect(_on_goal_reached)
	complete_label.visible = false


func _physics_process(_delta: float) -> void:
	if player.global_position.y > kill_y:
		player.respawn_at(spawn_point.global_position)
		respawned.emit()


func _on_goal_reached() -> void:
	if is_complete:
		return
	is_complete = true
	complete_label.visible = true
	completed.emit()
