# ABOUTME: An Area2D that receives hits for its parent, so attacks can target a body that is not itself an Area2D.
# ABOUTME: Forwards take_hit(damage, from_direction) to the parent node.
class_name Hurtbox
extends Area2D


func take_hit(damage: int, from_direction: float = 0.0) -> void:
	get_parent().take_hit(damage, from_direction)
