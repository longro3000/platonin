# ABOUTME: A prison brazier: an iron bowl of fire that always burns. It shares the "lanterns" group with stone lanterns,
# ABOUTME: so it answers is_lit() as they do, and a dark level burns and glows it with them.
class_name Brazier
extends AnimatedSprite2D


## A brazier is never cold.
func is_lit() -> bool:
	return true
