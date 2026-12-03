# ABOUTME: Level rules: places the player at the spawn point, respawns them after falling or dying, and finishes on the goal.
# ABOUTME: Keeps the HUD hearts in sync, resets on R or the HUD button; emits respawned, completed and restarted.
class_name Level
extends Node2D

signal respawned
signal completed
## Emitted with the fresh level that replaces this one after a reset.
signal restarted(fresh: Level)

## Any player position below this y counts as falling into a pit.
@export var kill_y: float = 900.0

@onready var player: Player = $Player
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var goal: Goal = $Goal
@onready var complete_label: Label = $HUD/CompleteLabel
@onready var health_bar: HealthBar = $HUD/HealthBar
@onready var reset_button: Button = $HUD/ResetButton

var is_complete: bool = false

var _restarting: bool = false


func _ready() -> void:
	player.respawn_at(spawn_point.global_position)
	goal.reached.connect(_on_goal_reached)
	complete_label.visible = false
	player.health_changed.connect(health_bar.show_health)
	player.died.connect(_on_player_died)
	health_bar.show_health(player.health.hp, player.health.max_hp)
	reset_button.pressed.connect(restart)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"reset"):
		restart()


## Throws this level away and puts a fresh copy of the same scene in its place, at the end of the frame.
## Everything goes back to its starting state: player, hearts, enemies, dummies and the goal.
func restart() -> void:
	if _restarting:
		return
	_restarting = true
	_swap_in_fresh_copy.call_deferred()


func _swap_in_fresh_copy() -> void:
	var fresh: Level = load(scene_file_path).instantiate()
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
	restarted.emit(fresh)
	queue_free()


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
