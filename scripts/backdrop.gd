# ABOUTME: The scenery behind every level: a gradient sky on its own canvas layer and parallax layers (village or bamboo
# ABOUTME: grove). A level sets tint to darken or recolor the sky and every parallax layer (a moon or sun keeps its glow).
class_name Backdrop
extends Node2D

## Multiplied into the sky and every parallax layer; white leaves the colors as drawn.
@export var tint: Color = Color.WHITE


func _ready() -> void:
	set_tint(tint)


## Recolors the sky and every parallax layer.
func set_tint(value: Color) -> void:
	tint = value
	($SkyLayer/Sky as CanvasItem).modulate = tint
	for child in get_children():
		if child is Parallax2D:
			child.modulate = tint
