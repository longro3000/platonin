# ABOUTME: A lever on a wall that opens one iron gate. The blades that break a wall (katana moves, Dive Strike) pull it
# ABOUTME: over for good; shuriken and the Hook only clink. Its painted mark matches its gate's.
class_name Lever
extends Area2D

## Emitted once, when the lever is pulled.
signal pulled

## Shared with the gates, so a lever and its gate carry the same painted mark.
const MARK_COLORS := IronGate.MARK_COLORS
## Sprite frames: the handle up, and pulled down.
const FRAME_UP := 0
const FRAME_PULLED := 1
## Sparks when it is pulled, and when a shuriken or the Hook clinks off it.
const PULL_SPARK_COLOR := Color(1.0, 0.9, 0.6)
const CLINK_COLOR := Color(0.62, 0.64, 0.68)

## The iron gate this lever opens.
@export var gate: NodePath
## Which of MARK_COLORS is painted on it (the same as its gate's).
@export_range(0, 3) var mark: int = 0:
	set(value):
		mark = value
		if is_node_ready():
			_mark.color = MARK_COLORS[mark]

var _pulled: bool = false

@onready var _sprite: Sprite2D = $Sprite
@onready var _mark: ColorRect = $Mark


func _ready() -> void:
	_sprite.frame = FRAME_UP
	_mark.color = MARK_COLORS[mark]


func is_pulled() -> bool:
	return _pulled


## A melee hit: any blade, or a Dive Strike, pulls it (once). Anything else, or a hit on a pulled lever, only clinks.
func take_strike(_damage: int, from_direction: float, kind: StringName) -> void:
	if not _pulled and _pulls(kind):
		_pull(from_direction)
	else:
		_clink(from_direction)


## Shuriken and other plain hits: a clink of sparks, and nothing else.
func take_hit(_damage: int, from_direction: float = 0.0) -> void:
	_clink(from_direction)


## The same hits that break a wall: "it takes a blade" holds for every prison mechanism.
func _pulls(kind: StringName) -> bool:
	return kind in BreakableWall.BLADE_KINDS or kind == BreakableWall.DIVE_KIND


## Snaps the handle over and opens its gate. Its level first gets the chance to show a gate out of view opening.
func _pull(from_direction: float) -> void:
	_pulled = true
	_sprite.frame = FRAME_PULLED
	HitEffects.sparks(get_parent(), global_position, from_direction, PULL_SPARK_COLOR)
	pulled.emit()
	var gate_node := get_node_or_null(gate) as IronGate
	if gate_node == null:
		push_error("%s has no iron gate at %s" % [name, gate])
		return
	var level := _level()
	if level:
		level.hold_for_gate(gate_node)
	gate_node.open()


func _clink(from_direction: float) -> void:
	HitEffects.sparks(get_parent(), global_position, -from_direction, CLINK_COLOR, 5)


## The level this lever stands in, or null.
func _level() -> Level:
	var node := get_parent()
	while node != null and not node is Level:
		node = node.get_parent()
	return node as Level
