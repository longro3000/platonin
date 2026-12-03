# ABOUTME: The level's finish flag: an area that signals when the player touches it.
# ABOUTME: Ignores any body that is not the Player.
class_name Goal
extends Area2D

signal reached


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		reached.emit()
