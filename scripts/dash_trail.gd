# ABOUTME: Hopmaru's dash effects, while dashing or dash jumping: two pale blur copies smeared right behind him, and dark
# ABOUTME: shadows of his current frame dropped along the way that stay where they fell and fade out. Child of the Player.
class_name DashTrail
extends Node2D

const GhostShader := preload("res://shaders/dash_ghost.gdshader")

## Color of the shadows left along the dash path.
@export var shadow_color: Color = Color(0.36, 0.4, 0.86, 0.8)
## Seconds between shadows while dashing.
@export var spawn_interval: float = 0.035
## Seconds a shadow takes to fade away.
@export var shadow_life: float = 0.22
## Color of the blur copies that follow right behind him.
@export var blur_color: Color = Color(0.65, 0.85, 1.0, 0.5)
## How far behind him each blur copy sits, in pixels; later copies are fainter.
@export var blur_offsets: PackedFloat32Array = PackedFloat32Array([7.0, 14.0])

var _timing: Afterimages
var _shadow_material: ShaderMaterial
var _blurs: Array[Sprite2D] = []

@onready var _player: Player = get_parent()
@onready var _sprite: AnimatedSprite2D = get_parent().get_node("Sprite")


func _ready() -> void:
	_timing = Afterimages.new(spawn_interval, shadow_life)
	_shadow_material = _ghost_material(shadow_color)
	var blur_material := _ghost_material(blur_color)
	for i in blur_offsets.size():
		var blur := Sprite2D.new()
		blur.name = "Blur%d" % (i + 1)
		blur.material = blur_material
		blur.modulate.a = 1.0 - float(i) / blur_offsets.size()
		blur.visible = false
		blur.show_behind_parent = true
		add_child(blur)
		_blurs.append(blur)


func _physics_process(delta: float) -> void:
	# A dash jump trails all the way through the air, like the dash it came from.
	var dashing := _player.is_dashing() or _player.is_dash_jumping()
	_update_blurs(dashing)
	if _timing.tick(delta, dashing):
		_drop_shadow()


func _update_blurs(dashing: bool) -> void:
	var behind := -signf(_player.velocity.x) if _player.velocity.x != 0.0 else -_player.facing()
	for i in _blurs.size():
		var blur := _blurs[i]
		blur.visible = dashing
		if dashing:
			_copy_frame(blur)
			blur.position = Vector2(behind * blur_offsets[i], 0.0) + _sprite.position


## Leaves a shadow of the current frame in the level, just behind the player in draw order, fading as it ages.
func _drop_shadow() -> void:
	var shadow := Sprite2D.new()
	shadow.material = _shadow_material
	_copy_frame(shadow)
	shadow.add_to_group("dash_shadows")
	var level := _player.get_parent()
	level.add_child(shadow)
	level.move_child(shadow, _player.get_index())
	shadow.global_position = _sprite.global_position
	# The shadow fades itself (no lambda tied to this trail), so it finishes cleanly even if Hopmaru is freed first.
	var tween := shadow.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(shadow, "modulate:a", 0.0, shadow_life).from(1.0)
	tween.tween_callback(shadow.queue_free)


func _copy_frame(target: Sprite2D) -> void:
	target.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	target.flip_h = _sprite.flip_h
	target.scale = _sprite.scale
	target.offset = _sprite.offset


func _ghost_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GhostShader
	material.set_shader_parameter(&"tint", color)
	return material
