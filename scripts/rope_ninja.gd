# ABOUTME: The rope ninja: hangs from an anchor in the canopy (where he is placed) and follows RopeNinjaBrain: perched
# ABOUTME: high, a swing down at Hopmaru (its blade lets dashes through), then dazed and harmless at the bottom, then a climb.
class_name RopeNinja
extends Enemy

const ROPE_COLOR := Color(0.88, 0.75, 0.5)
const LEAVES := preload("res://assets/bamboo/crown.png")
## The leafy part of the crown art drawn over the anchor, so the rope disappears into the canopy.
const LEAVES_REGION := Rect2(4, 0, 24, 9)
## Where his rope hand is, relative to him (the top middle of his 32px sprite).
const HAND := Vector2(0, -16)
## Pixels per second squared he falls at once defeated.
const FALL_GRAVITY := 1400.0

var ninja: RopeNinjaBrain

var _anchor: Vector2
var _fall_speed: float = 0.0

@onready var _blade: Hazard = $Blade


func _ready() -> void:
	super._ready()
	_anchor = global_position
	ninja = RopeNinjaBrain.new(tuning as RopeNinjaTuning)
	# Placed on the next idle frame, so a level copying this foe (an extra foe) copies the anchor, not the perch.
	_follow_brain.call_deferred()


func _physics_process(delta: float) -> void:
	if health.is_dead():
		_fall_speed += FALL_GRAVITY * delta
		global_position.y += _fall_speed * delta
		return
	ninja.tick(delta, _vector_to_player())
	_follow_brain()
	_facing = ninja.facing()
	_sprite.flip_h = _facing < 0.0
	_alert.visible = ninja.state == RopeNinjaBrain.State.WINDUP
	if _blade.monitoring != ninja.is_swinging():
		_blade.set_deferred("monitoring", ninja.is_swinging())
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	_sprite.play(&"hurt" if _hurt_timer > 0.0 else ninja.pose())


## Paces his rope brain too: his dazed hang and rest shrink with the wind-up.
func set_pace(pace: float) -> void:
	super.set_pace(pace)
	ninja.tuning = tuning as RopeNinjaTuning


## Unaware only while perched, before he has noticed Hopmaru ahead of him.
func is_unaware() -> bool:
	return ninja.is_unaware()


## A hit he survives on his perch sets him winding up his swing.
func _notice_hit(_from_direction: float) -> void:
	ninja.alert()


## Where his rope hangs from, in world space.
func anchor() -> Vector2:
	return _anchor


func brain_state() -> RopeNinjaBrain.State:
	return ninja.state


## Hopmaru's offset from the anchor, or Vector2.INF when there is no player.
func _vector_to_player() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return Vector2.INF
	return player.global_position - _anchor


func _follow_brain() -> void:
	if health.is_dead():
		return
	global_position = _anchor + ninja.offset()
	queue_redraw()


func _defeat(from_direction: float) -> void:
	_blade.set_deferred("monitoring", false)
	super._defeat(from_direction)
	queue_redraw()


func _draw() -> void:
	var anchor_here := _anchor - global_position
	if not health.is_dead():
		draw_line(anchor_here, HAND, ROPE_COLOR, 2.0)
	var leaves_size := LEAVES_REGION.size * 2.0
	draw_texture_rect_region(LEAVES, Rect2(anchor_here - Vector2(leaves_size.x / 2.0, leaves_size.y - 4.0), leaves_size),
		LEAVES_REGION)
