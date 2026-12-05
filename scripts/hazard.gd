# ABOUTME: A damaging area: strikes the player's hurtbox whenever the two overlap (the player's own invulnerability
# ABOUTME: spaces out repeat hits). Spikes use it as is; a swinging log lets dashes through and knocks with its swing.
class_name Hazard
extends Area2D

@export var damage: int = 1
## When set, a dashing player passes through unharmed.
@export var dash_dodges: bool = false

## Group of nodes with a danger_zone() -> Rect2: places Hopmaru is never brought back to after a fall.
const DANGER_ZONES := &"danger_zones"

## Way a hit knocks the player (1 right, -1 left). 0 knocks them back the way they came.
var knock_direction: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Combat.PLAYER_HURTBOX_LAYER
	monitorable = false


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not monitoring:
		return
	for area in get_overlapping_areas():
		if area.has_method("take_hit"):
			_strike(area)


func _strike(hurtbox: Area2D) -> void:
	var player := hurtbox.get_parent() as Player
	if dash_dodges and player and player.is_dashing():
		return
	hurtbox.take_hit(damage, _direction_for(player, hurtbox))


func _direction_for(player: Player, hurtbox: Area2D) -> float:
	if knock_direction != 0.0:
		return knock_direction
	if player and absf(player.velocity.x) > 1.0:
		return -signf(player.velocity.x)
	return Combat.away_from(global_position.x, hurtbox.global_position.x, 1.0)
