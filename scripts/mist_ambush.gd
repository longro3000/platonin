# ABOUTME: A foe hiding in the mist (AmbushRules): hidden, still and untouchable until Hopmaru comes within reach, then a
# ABOUTME: MistSwirl plays at its spot for half a second and it steps out to fight. Hidden, it stays in the level, so a room counts it.
class_name MistAmbush
extends Node

const SwirlScene := preload("res://scenes/mist_swirl.tscn")

## The foe that hides, a sibling in the level.
@export var foe: NodePath

var _rules := AmbushRules.new()
var _foe: Enemy
## How the foe processed before it hid, given back when it steps out.
var _foe_process_mode: Node.ProcessMode
## The foe's collision shapes (hurt area, solid body, attack hitbox) that were on before it hid, off while it hides.
var _shapes_on: Array[CollisionShape2D] = []


func _ready() -> void:
	_foe = get_node(foe) as Enemy
	_hide_foe()


func rules() -> AmbushRules:
	return _rules


func _physics_process(delta: float) -> void:
	var level := get_parent() as Level
	if level == null or level.player == null or not is_instance_valid(_foe):
		return
	var was := _rules.state
	_rules.tick(delta, level.player.global_position.distance_to(_foe.global_position))
	if _rules.state == was:
		return
	if _rules.state == AmbushRules.State.SWIRLING:
		_play_swirl()
	elif _rules.state == AmbushRules.State.OUT:
		_show_foe()
		set_physics_process(false)


## Hidden, nothing of the foe shows, it does nothing (so it neither moves nor falls), and nothing can strike, hook or
## bump into it. It stays in the tree, so a locked room still counts it among the foes to beat.
func _hide_foe() -> void:
	_foe.hide()
	_foe_process_mode = _foe.process_mode
	_foe.process_mode = Node.PROCESS_MODE_DISABLED
	for shape: CollisionShape2D in _foe.find_children("*", "CollisionShape2D", true, false):
		if not shape.disabled:
			_shapes_on.append(shape)
			shape.disabled = true


func _show_foe() -> void:
	for shape in _shapes_on:
		shape.disabled = false
	_shapes_on.clear()
	_foe.process_mode = _foe_process_mode
	_foe.show()


## The swirl plays where the foe stands, in the level beside it, and is gone once played.
func _play_swirl() -> void:
	var swirl: MistSwirl = SwirlScene.instantiate()
	_foe.get_parent().add_child(swirl)
	swirl.global_position = _foe.global_position
	swirl.finished.connect(swirl.queue_free)
	swirl.play()
