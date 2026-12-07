# ABOUTME: A floating damage number that rises, fades out, and frees itself.
# ABOUTME: Spawned by HitEffects.damage_number whenever something takes damage, and as BLOCK by HitEffects.blocked.
class_name DamageNumber
extends Label

const RISE := 28.0
const LIFETIME := 0.7
## How much larger a sneak attack's number pops up.
const SNEAK_SCALE := 1.5


## A word in place of a number (BLOCK for a hit a guard stopped) pops up this much larger.
const WORD_SCALE := 1.25


## A sneak attack's number reads "4!!" and pops up larger.
func setup(amount: int, color: Color, sneak: bool = false) -> void:
	text = "%d!!" % amount if sneak else str(amount)
	modulate = color
	if sneak:
		scale = Vector2.ONE * SNEAK_SCALE


## Shows a word instead of a number, such as BLOCK, a little larger.
func setup_word(word: String, color: Color) -> void:
	text = word
	modulate = color
	scale = Vector2.ONE * WORD_SCALE


func _ready() -> void:
	add_to_group("damage_numbers")
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - RISE, LIFETIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 0.0, LIFETIME * 0.5).set_delay(LIFETIME * 0.5)
	tween.chain().tween_callback(queue_free)
