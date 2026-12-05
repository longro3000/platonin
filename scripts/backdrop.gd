# ABOUTME: The shared ninja village backdrop behind every level: gradient sky, moon, and parallax mountains and houses.
# ABOUTME: A level sets tint to darken or recolor the sky and parallax layers (the moon keeps its glow).
class_name Backdrop
extends Node2D

## Multiplied into the sky and both parallax layers; white leaves the dusk colors as drawn.
@export var tint: Color = Color.WHITE


func _ready() -> void:
	set_tint(tint)


## Recolors the sky and both parallax layers.
func set_tint(value: Color) -> void:
	tint = value
	for path in ["SkyLayer/Sky", "Mountains", "Village"]:
		(get_node(path) as CanvasItem).modulate = tint
