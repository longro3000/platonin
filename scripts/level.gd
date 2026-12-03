# ABOUTME: Level rules: places the player at the spawn point, respawns them after falling or dying, and finishes on the goal.
# ABOUTME: Keeps the HUD hearts in sync with player health; emits respawned and completed for UI, sounds and tests.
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
@onready var health_bar: HealthBar = $HUD/HealthBar

var is_complete: bool = false


func _ready() -> void:
	player.respawn_at(spawn_point.global_position)
	goal.reached.connect(_on_goal_reached)
	complete_label.visible = false
	player.health_changed.connect(health_bar.show_health)
	player.died.connect(_on_player_died)
	health_bar.show_health(player.health.hp, player.health.max_hp)


func _physics_process(_delta: float) -> void:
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
	complete_label.visible = true
	completed.emit()
