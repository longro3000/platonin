# ABOUTME: Shared hit feedback: white flash, floating damage numbers, spark bursts and camera shake.
# ABOUTME: Static helpers so the player, enemies and dummies all react to hits the same way.
class_name HitEffects
extends RefCounted

const DamageNumberScene := preload("res://scenes/damage_number.tscn")

const PLAYER_HURT_COLOR := Color(1.0, 0.35, 0.35)
const ENEMY_HURT_COLOR := Color(1.0, 0.95, 0.7)
## Sneak attacks (melee hits on a foe that hasn't noticed Hopmaru) show gold numbers and sparks.
const SNEAK_COLOR := Color(1.0, 0.78, 0.15)
const SPARK_LIFETIME := 0.35


## Flashes a sprite that uses the hit_flash shader material.
static func flash(sprite: CanvasItem, duration: float = 0.15) -> void:
	var material := sprite.material as ShaderMaterial
	if material == null:
		push_error("%s has no hit_flash ShaderMaterial" % sprite.get_path())
		return
	material.set_shader_parameter(&"flash", 1.0)
	# Tweens the parameter itself rather than through a lambda, which would outlive a caller freed mid-flash.
	var tween := sprite.create_tween()
	tween.tween_property(material, "shader_parameter/flash", 0.0, duration).from(1.0)


## A floating number; a sneak attack's is gold, larger and marked "!!" whatever color is given.
static func damage_number(parent: Node, world_position: Vector2, amount: int, color: Color, sneak: bool = false) -> void:
	var label: DamageNumber = DamageNumberScene.instantiate()
	label.setup(amount, SNEAK_COLOR if sneak else color, sneak)
	parent.add_child(label)
	label.global_position = world_position + Vector2(-label.size.x * label.scale.x / 2.0, -36.0)


## A one-shot burst of pixel sparks flying away from the hit (direction 1.0 = right, -1.0 = left).
static func sparks(parent: Node, world_position: Vector2, direction: float, color: Color, amount: int = 10) -> void:
	var burst := CPUParticles2D.new()
	burst.add_to_group("hit_sparks")
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = amount
	burst.lifetime = SPARK_LIFETIME
	burst.direction = Vector2(direction if direction != 0.0 else 1.0, -0.6)
	burst.spread = 55.0
	burst.initial_velocity_min = 90.0
	burst.initial_velocity_max = 180.0
	burst.gravity = Vector2(0, 500)
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 4.0
	burst.color = color
	parent.add_child(burst)
	burst.global_position = world_position
	burst.emitting = true
	burst.get_tree().create_timer(SPARK_LIFETIME + 0.15).timeout.connect(burst.queue_free)


## Shakes every camera in the camera_shake group. Strength 0..1.
static func shake(tree: SceneTree, strength: float) -> void:
	tree.call_group(&"camera_shake", &"shake", strength)
