# ABOUTME: A mist swirl: pale grey-violet wisps curl in and gather at its spot over AmbushRules.SWIRL_TIME, the one tell
# ABOUTME: before a foe steps out of the mist (or Benkei's shadow appears). Drawn over the mist, unshaded; hidden until played.
class_name MistSwirl
extends Node2D

## Emitted once the swirl has played out; it hides itself then.
signal finished

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	# Over the mist (and so over everything of the level under it), since the swirl plays where the mist hides things.
	z_index = Mist.MIST_Z + 1
	hide()
	_sprite.animation_finished.connect(_on_animation_finished)


## Shows the swirl and plays it from its first frame.
func play() -> void:
	show()
	_sprite.play(&"swirl")


## How long the swirl plays, in seconds: AmbushRules.SWIRL_TIME, its frames over its speed.
func duration() -> float:
	var frames := _sprite.sprite_frames
	var beats := 0.0
	for frame in frames.get_frame_count(&"swirl"):
		beats += frames.get_frame_duration(&"swirl", frame)
	return beats / frames.get_animation_speed(&"swirl")


func _on_animation_finished() -> void:
	hide()
	finished.emit()
