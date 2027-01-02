# ABOUTME: Kasumi, Hopmaru's kunoichi friend: once freed she retraces his path half a second late (FollowTrail) or waits at
# ABOUTME: a spot, with no physics or collision (nothing hits or hooks her), and blinks to him in a smoke puff after a teleport.
class_name Kasumi
extends Node2D

## Emitted when Hopmaru was put somewhere without travelling there (a pit respawn, a reset) and she blinks to him.
signal blinked

## The level whose clearing frees her: once it is cleared in the save, she follows Hopmaru in every level.
const FREED_BY := "res://scenes/levels/level_4_8.tscn"
## Her middle stands this far above the floor she stands on, as Hopmaru's does.
const HALF_HEIGHT := 16.0

var _player: Player = null
var _trail: FollowTrail = null
## True while she stands at a spot (wait_at) instead of following.
var _waiting: bool = false

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _puff: AnimatedSprite2D = $Puff


func _ready() -> void:
	# She reads where Hopmaru is after he has moved this frame.
	process_physics_priority = 1
	_puff.animation_finished.connect(_puff.hide)


## Starts following player: she appears just behind him in a smoke puff.
func follow(player: Player) -> void:
	_player = player
	_waiting = false
	_trail = FollowTrail.new()
	_record(0.0)
	_show_puff()


func is_following() -> bool:
	return _player != null and not _waiting


func is_waiting() -> bool:
	return _waiting


## Stops following and stands at spot in the idle pose, facing Hopmaru, until resume.
func wait_at(spot: Vector2) -> void:
	_waiting = true
	_trail = null
	global_position = spot
	if is_instance_valid(_player):
		_sprite.flip_h = _player.global_position.x < spot.x
	_sprite.play(&"idle")


## Follows the Hopmaru she followed before wait_at again: she blinks to just behind him in a smoke puff.
func resume() -> void:
	if not _waiting:
		return
	_waiting = false
	if is_instance_valid(_player):
		follow(_player)
	else:
		_player = null


## Sits her in the cage holding the bars, following no one.
func caged_pose() -> void:
	_player = null
	_trail = null
	_waiting = false
	_sprite.flip_h = false
	_sprite.play(&"caged")


func _physics_process(delta: float) -> void:
	if _player == null or _waiting:
		return
	if not is_instance_valid(_player):
		_player = null
		return
	if _record(delta):
		_show_puff()
		blinked.emit()


## Feeds where he is now to her trail and moves her to its replay. True when she blinked.
func _record(delta: float) -> bool:
	var blink := _trail.record(_player.global_position, _player.facing() < 0.0, _player.motion_pose(), delta)
	global_position = _trail.position()
	_sprite.flip_h = _trail.facing_left()
	var pose := _trail.pose()
	_sprite.play(pose if _sprite.sprite_frames.has_animation(pose) else &"idle")
	return blink


func _show_puff() -> void:
	_puff.show()
	_puff.play(&"puff")
