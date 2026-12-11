# ABOUTME: The scenery behind every level: a full-screen fill on its own canvas layer (a sky, or the prison's deep rock)
# ABOUTME: and parallax layers. A level's tint darkens or recolors the fill and every layer (a moon or sun keeps its glow).
class_name Backdrop
extends Node2D

## Multiplied into the fill and every parallax layer; white leaves the colors as drawn.
@export var tint: Color = Color.WHITE
## The full-screen fill behind the parallax layers, tinted with them: the sky, or the prison's deep rock.
@export var fill: NodePath = ^"SkyLayer/Sky"


func _ready() -> void:
	set_tint(tint)


## Recolors the fill and every parallax layer.
func set_tint(value: Color) -> void:
	tint = value
	(get_node(fill) as CanvasItem).modulate = tint
	for child in get_children():
		if child is Parallax2D:
			child.modulate = tint
