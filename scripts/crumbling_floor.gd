# ABOUTME: A plank floor that shakes once Hopmaru stands on it, falls away a moment later, and comes back after a
# ABOUTME: while (once its spot is clear). Timing comes from CrumbleTimer. Resizing in the editor updates live.
@tool
class_name CrumblingFloor
extends StaticBody2D

const PLANK := preload("res://assets/hazards/plank.png")
const CRACKED := preload("res://assets/hazards/plank_cracked.png")
const PIXEL_SCALE := 2.0
const HEIGHT := 16.0
## Pixels the planks shake side to side at the end of the shake, and how fast they drop once fallen.
const SHAKE_PX := 2.0
const FALL_SPEED := 260.0
const FADE_TIME := 0.3

@export var width: float = 96.0:
	set(value):
		width = value
		if is_node_ready():
			_apply_size()
## Seconds it shakes before falling.
@export var shake_time: float = 0.5
## Seconds it stays gone before coming back.
@export var gone_time: float = 2.5

var _timer: CrumbleTimer
var _offset := Vector2.ZERO
var _was: CrumbleTimer.State = CrumbleTimer.State.SOLID


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_timer = CrumbleTimer.new(shake_time, gone_time)
	_apply_size()


func state() -> CrumbleTimer.State:
	return _timer.state


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	var stood_on := player != null and player.is_on_floor() and player.standing_on() == self
	var space_clear := player == null or not _overlaps(player)
	_timer.tick(delta, stood_on, space_clear)
	if _timer.state != _was:
		_enter(_timer.state)
	match _timer.state:
		CrumbleTimer.State.SHAKING:
			var reach := SHAKE_PX * (0.5 + _timer.shake_progress())
			_offset = Vector2(reach if Engine.get_physics_frames() % 4 < 2 else -reach, 0.0)
			queue_redraw()
		CrumbleTimer.State.FALLEN:
			_offset.y += FALL_SPEED * delta
			queue_redraw()


func _enter(next: CrumbleTimer.State) -> void:
	_was = next
	$CollisionShape2D.set_deferred("disabled", next == CrumbleTimer.State.FALLEN)
	_offset = Vector2.ZERO
	if next == CrumbleTimer.State.FALLEN:
		HitEffects.sparks(get_parent(), global_position, 0.0, Breakable.SPLINTER_COLOR, 10)
		create_tween().tween_property(self, "modulate:a", 0.0, FADE_TIME)
	elif next == CrumbleTimer.State.SOLID:
		create_tween().tween_property(self, "modulate:a", 1.0, FADE_TIME)
	queue_redraw()


func _overlaps(player: Player) -> bool:
	var mine := Rect2(global_position - Vector2(width, HEIGHT) / 2.0, Vector2(width, HEIGHT)).grow(2.0)
	var theirs := Rect2(player.global_position - Vector2(16, 16), Vector2(32, 32))
	return mine.intersects(theirs)


func _apply_size() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, HEIGHT)
	$CollisionShape2D.shape = shape
	queue_redraw()


func _draw() -> void:
	var shaking := _timer != null and _timer.state == CrumbleTimer.State.SHAKING
	draw_set_transform(_offset, 0.0, Vector2(PIXEL_SCALE, PIXEL_SCALE))
	var art := Vector2(width, HEIGHT) / PIXEL_SCALE
	draw_texture_rect(CRACKED if shaking else PLANK, Rect2(-art / 2.0, art), true)
