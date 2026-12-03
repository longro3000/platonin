# ABOUTME: A floating damage number that rises, fades out, and frees itself.
# ABOUTME: Spawned by HitEffects.damage_number whenever something takes damage.
class_name DamageNumber
extends Label

const RISE := 28.0
const LIFETIME := 0.7


func setup(amount: int, color: Color) -> void:
	text = str(amount)
	modulate = color


func _ready() -> void:
	add_to_group("damage_numbers")
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - RISE, LIFETIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 0.0, LIFETIME * 0.5).set_delay(LIFETIME * 0.5)
	tween.chain().tween_callback(queue_free)
