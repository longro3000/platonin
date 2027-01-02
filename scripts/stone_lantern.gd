# ABOUTME: A stone lantern (toro): lit, it flickers and, in a dark level, burns and glows; unlit, it is cold stone that
# ABOUTME: a katana slash, spin or dash slash lights for good. Shuriken clink off an unlit one and fly past a lit one.
class_name StoneLantern
extends AnimatedSprite2D

## Emitted once, when an unlit lantern is lit.
signal lit_up

## The katana moves that light it. A spear charge, a Dive Strike and the Hook don't.
const LIGHTING_KINDS: Array[StringName] = [&"slash", &"spin", &"dash_slash"]
## Sparks when it catches, and when a shuriken clinks off it.
const CATCH_SPARK_COLOR := Color(1.0, 0.8, 0.45)
const CLINK_COLOR := Color(0.62, 0.64, 0.68)

## False for a lantern that waits, cold, for a slash.
@export var lit: bool = true

## The unshaded material a burning lantern shines through the dark with; an unlit one has none, so it dims with the
## level around it.
var _burning_material: Material

@onready var _hurtbox: Area2D = $Hurtbox


func _ready() -> void:
	_burning_material = material
	if lit:
		_hurtbox.monitorable = false
		play(&"glow")
	else:
		material = null
		play(&"unlit")


func is_lit() -> bool:
	return lit


## Lights the lantern for good: it flickers, and in a dark level it burns and glows like one that started lit. A lit
## lantern is no target: its Hurtbox stops taking hits, so shuriken fly past it as they always have past lanterns.
func light() -> void:
	if lit:
		return
	lit = true
	material = _burning_material
	play(&"glow")
	_hurtbox.set_deferred("monitorable", false)
	var level := _level()
	if level:
		level.shine(self)
	lit_up.emit()


## A melee hit through its Hurtbox: a katana move lights an unlit lantern.
func take_strike(_damage: int, from_direction: float, kind: StringName) -> void:
	if lit:
		return
	if kind in LIGHTING_KINDS:
		HitEffects.sparks(get_parent(), _hurtbox.global_position, from_direction, CATCH_SPARK_COLOR)
		light()
	else:
		_clink(from_direction)


## Shuriken and other plain hits: a clink of sparks off the cold stone, and nothing else.
func take_hit(_damage: int, from_direction: float = 0.0) -> void:
	if not lit:
		_clink(from_direction)


func _clink(from_direction: float) -> void:
	HitEffects.sparks(get_parent(), _hurtbox.global_position, -from_direction, CLINK_COLOR, 5)


## The level this lantern stands in, or null.
func _level() -> Level:
	var node := get_parent()
	while node != null and not node is Level:
		node = node.get_parent()
	return node as Level
