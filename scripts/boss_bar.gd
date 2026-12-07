# ABOUTME: The boss health bar along the bottom of the HUD: his name, a bar that drains with his health, a mark where
# ABOUTME: each later phase begins, and a fill that turns red once he is past phase one. Hidden until a fight starts.
class_name BossBar
extends Control

const CALM_COLOR := Color(0.96, 0.74, 0.34)
const PHASE_TWO_COLOR := Color(0.9, 0.24, 0.2)
const BACK_COLOR := Color(0.1, 0.11, 0.17, 0.85)
const MARK_COLOR := Color(1, 1, 1, 0.85)
## Where the bar itself sits inside this control, under the name.
const BAR_TOP := 28.0
const BAR_HEIGHT := 14.0

var _hp: int = 1
var _max_hp: int = 1
var _phase: int = 1
var _marks: Array[float] = [Boss.PHASE_TWO_AT]

@onready var _name: Label = $Name


## marks are the health fractions (0..1) where his later phases begin.
func show_boss(boss_name: String, hp: int, max_hp: int, marks: Array[float] = [Boss.PHASE_TWO_AT]) -> void:
	_name.text = boss_name
	_phase = 1
	_marks = marks
	show_health(hp, max_hp)
	visible = true


func show_health(hp: int, max_hp: int) -> void:
	_hp = hp
	_max_hp = maxi(max_hp, 1)
	queue_redraw()


func show_phase(phase: int) -> void:
	_phase = phase
	queue_redraw()


## How full the bar is, 0..1.
func fill() -> float:
	return clampf(float(_hp) / _max_hp, 0.0, 1.0)


## Where along the bar (0..1) the marks for his later phases sit.
func phase_marks() -> Array[float]:
	return _marks


func fill_color() -> Color:
	return PHASE_TWO_COLOR if _phase >= 2 else CALM_COLOR


func _draw() -> void:
	var bar := Rect2(0.0, BAR_TOP, size.x, BAR_HEIGHT)
	draw_rect(bar.grow(3.0), BACK_COLOR)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill(), bar.size.y)), fill_color())
	for mark in _marks:
		var mark_x := bar.size.x * mark
		draw_line(Vector2(mark_x, BAR_TOP - 4.0), Vector2(mark_x, BAR_TOP + BAR_HEIGHT + 4.0), MARK_COLOR, 2.0)
