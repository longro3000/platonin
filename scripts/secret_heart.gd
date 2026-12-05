# ABOUTME: A secret heart hidden once per chapter. Touching it emits collected; the Level then saves it, raises
# ABOUTME: Hopmaru's max hearts by one and takes the heart away. It bobs gently so it catches the eye once found.
class_name SecretHeart
extends Area2D

signal collected

const BOB_HEIGHT := 3.0
const BOB_PERIOD := 1.2

var _time: float = 0.0
var _taken: bool = false

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	_sprite.position.y = sin(_time * TAU / BOB_PERIOD) * BOB_HEIGHT


func _on_body_entered(body: Node2D) -> void:
	if _taken or not body is Player:
		return
	_taken = true
	collected.emit()
	queue_free()
