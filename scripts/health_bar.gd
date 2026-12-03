# ABOUTME: HUD row of pixel hearts showing the player's health.
# ABOUTME: Call show_health(hp, max_hp) whenever health changes.
class_name HealthBar
extends HBoxContainer

const HEART_FULL := preload("res://assets/ui/heart_full.png")
const HEART_EMPTY := preload("res://assets/ui/heart_empty.png")
const HEART_SIZE := Vector2(24, 24)


func show_health(hp: int, max_hp: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in max_hp:
		var heart := TextureRect.new()
		heart.texture = HEART_FULL if i < hp else HEART_EMPTY
		heart.custom_minimum_size = HEART_SIZE
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(heart)


func full_hearts() -> int:
	var count := 0
	for heart: TextureRect in get_children():
		if heart.texture == HEART_FULL:
			count += 1
	return count
