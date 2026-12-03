# ABOUTME: HUD row of pixel hearts showing the player's health.
# ABOUTME: Call show_health(hp, max_hp) whenever health changes.
class_name HealthBar
extends HBoxContainer

const HEART_FULL := preload("res://assets/ui/heart_full.png")
const HEART_EMPTY := preload("res://assets/ui/heart_empty.png")
const HEART_SIZE := Vector2(24, 24)


## Keeps one heart per max HP and updates their textures in place.
func show_health(hp: int, max_hp: int) -> void:
	while get_child_count() > max_hp:
		get_child(get_child_count() - 1).free()
	while get_child_count() < max_hp:
		add_child(_make_heart())
	for i in max_hp:
		var heart: TextureRect = get_child(i)
		heart.texture = HEART_FULL if i < hp else HEART_EMPTY


func full_hearts() -> int:
	var count := 0
	for heart: TextureRect in get_children():
		if heart.texture == HEART_FULL:
			count += 1
	return count


func _make_heart() -> TextureRect:
	var heart := TextureRect.new()
	heart.custom_minimum_size = HEART_SIZE
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return heart
