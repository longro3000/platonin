# ABOUTME: An Area2D that only a dash slash can strike: forwards smash_by_dash(from_direction) to its parent.
# ABOUTME: It has no take_hit, so plain katana swings and shuriken pass it by.
class_name DashHurtbox
extends Area2D


func smash_by_dash(from_direction: float = 0.0) -> void:
	get_parent().smash_by_dash(from_direction)
