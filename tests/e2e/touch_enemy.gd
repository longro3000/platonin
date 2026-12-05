# ABOUTME: End-to-end test for contact damage: RouteBot runs at the archer without attacking, must lose a heart touching it,
# ABOUTME: then use the post-hit pass-through window to get past it. Run headless like the other e2e scripts.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const MAX_FRAMES := 1200
## The run succeeds once the player is this far past the archer.
const PAST_ARCHER := 40.0

var _level: Level
var _archer: Enemy
var _bot: RouteBot
var _frame := 0
var _contact_hits := 0
var _finished := false


func _initialize() -> void:
	# Clearing a level saves progress: keep it out of the player's save file.
	(root.get_node("Progress") as ProgressStore).use_file("user://e2e_progress.cfg", true)
	_level = load("res://scenes/main.tscn").instantiate()
	# The archer keeps its bow put away, so touching it is the only way to lose hearts. Tuning is swapped
	# before the level enters the tree, because the enemy's brain keeps the tuning it starts with.
	var archer: Enemy = _level.get_node("ArcherGroundB")
	archer.tuning = archer.tuning.duplicate()
	archer.tuning.attack_range = -1.0
	root.add_child(_level)
	_level.respawned.connect(func() -> void: _fail("player fell at frame %d" % _frame))
	_level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run at frame %d" % _frame))
	_bot = RouteBot.new(_level)
	_bot.fights = false


## The player's @onready vars and the enemies' groups are only ready on the first frame.
func _watch() -> void:
	_archer = _level.get_node("ArcherGroundB")
	_level.player.health_changed.connect(_on_health_changed)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	if _frame == 0:
		_watch()
	_frame += 1
	if _frame > MAX_FRAMES:
		_fail("timed out at x=%.0f (contact hits %d)" % [_level.player.global_position.x, _contact_hits])
		return true
	_bot.step()
	var player := _level.player
	if is_instance_valid(_archer) and player.global_position.x > _archer.global_position.x + PAST_ARCHER:
		_finish()
	return false


func _on_health_changed(hp: int, max_hp: int) -> void:
	if hp < max_hp:
		_contact_hits += 1


func _finish() -> void:
	if _contact_hits == 0:
		_fail("got past the archer without a contact hit")
		return
	var player := _level.player
	print("E2E PASS: touching the archer cost %d heart(s), then Hopmaru passed through it (hp %d/%d)" % [
		_contact_hits, player.health.hp, player.health.max_hp])
	_finished = true
	quit(0)


func _fail(reason: String) -> void:
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
