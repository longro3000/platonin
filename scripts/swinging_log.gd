# ABOUTME: A log hung on ropes from an anchor (this node), swinging like a pendulum across the path. It knocks
# ABOUTME: Hopmaru along with its swing and costs a heart, but a dash passes through it unharmed.
@tool
class_name SwingingLog
extends Node2D

const ROPE_COLOR := Color(0.88, 0.75, 0.5)
const ANCHOR_COLOR := Color(0.1, 0.11, 0.17)
## Where the two rope lashings sit on the log, relative to its center (the log art is 32x16 drawn at 2x).
const LASHINGS := [Vector2(-13, -16), Vector2(13, -16)]

@export var rope_length: float = 150.0:
	set(value):
		rope_length = value
		_place_log()
## Widest swing either side of straight down, in degrees.
@export var swing_degrees: float = 50.0
## Seconds for a full swing there and back.
@export var period: float = 2.4
## Fraction of a period this log's swing runs ahead, so a row of logs can swing out of step.
@export_range(0.0, 1.0) var phase: float = 0.0:
	set(value):
		phase = value
		_place_log()

var _time: float = 0.0
var _swing: Pendulum

@onready var _log: Hazard = $Log


func _ready() -> void:
	_place_log()
	if not Engine.is_editor_hint():
		add_to_group(Hazard.DANGER_ZONES)


## Everywhere the log's hitbox reaches over a whole swing, in world space.
func danger_zone() -> Rect2:
	var shape := _log.get_node("CollisionShape2D") as CollisionShape2D
	var half := (shape.shape as RectangleShape2D).size / 2.0
	var amplitude := deg_to_rad(swing_degrees)
	var reach := rope_length * sin(amplitude)
	var highest := rope_length * cos(amplitude)
	var top_left := global_position + Vector2(-reach, highest) + shape.position - half
	return Rect2(top_left, Vector2(reach * 2.0, rope_length - highest) + half * 2.0)


## Seconds the log has been swinging; tests and the e2e bot read the swing from it.
func swing_time() -> float:
	return _time


func pendulum() -> Pendulum:
	return Pendulum.new(deg_to_rad(swing_degrees), period, phase)


func log_node() -> Hazard:
	return _log


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_place_log()


func _place_log() -> void:
	if not is_node_ready():
		return
	_swing = pendulum()
	_log.position = _swing.offset_at(_time, rope_length)
	_log.knock_direction = _swing.direction_at(_time)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-10, -6, 20, 6), ANCHOR_COLOR)
	for lashing: Vector2 in LASHINGS:
		draw_line(Vector2.ZERO, _log.position + lashing, ROPE_COLOR, 2.0)
