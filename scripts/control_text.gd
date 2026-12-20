# ABOUTME: Sets its parent's text (a Label, Button or anything with a text property) from a template whose {action}
# ABOUTME: tokens name the controls of the device the player used last, and rewrites it when the device changes.
class_name ControlText
extends Node

@export_multiline var template: String = "":
	set(value):
		template = value
		_refresh()


func _ready() -> void:
	Controls.device_changed.connect(_refresh.unbind(1))
	_refresh()


func _refresh() -> void:
	var parent := get_parent()
	if parent == null or not is_node_ready():
		return
	parent.text = Controls.fill(template)
