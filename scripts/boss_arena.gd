# ABOUTME: A boss arena: shuts the entry gate once Hopmaru walks past trigger_x, plays the intro (skipped on a replay),
# ABOUTME: runs the boss bar (a freed Kasumi waits outside); on defeat: slow motion, the boss fades, skill or friend, exit opens.
class_name BossArena
extends Node2D

## Emitted once the boss is beaten and the exit gate starts opening.
signal cleared

## Hopmaru walking past this x (level coordinates) starts the fight.
@export var trigger_x: float = 0.0
## Seconds the intro holds Hopmaru still while the camera shows the boss and his name card.
@export var intro_time: float = 2.0
## Seconds of the intro spent panning over to the boss.
@export var intro_pan_time: float = 0.7
@export var slow_motion_scale: float = 0.3
## Real seconds the final blow plays in slow motion.
@export var slow_motion_time: float = 0.8
## Seconds a gate takes to rise or sink.
@export var gate_time: float = 0.4
## Seconds the beaten boss takes to fade away.
@export var fade_time: float = 1.2
## Seconds the card for a newly learned skill holds Hopmaru still after the defeat.
@export var skill_card_time: float = 3.0
## During the fight the camera's bottom limit is raised to this y (0 keeps the level's), so an arena whose action is
## up off its floor shows it rather than the ground below.
@export var fight_limit_bottom: int = 0
## During the fight the camera's top limit is lowered to this y (0 keeps the level's), so a tall arena can be held
## between fight_limit_top and fight_limit_bottom whole.
@export var fight_limit_top: int = 0
## With a KasumiCage in the arena, the intro turns from the boss to the cage this many seconds in.
@export var cage_look_time: float = 1.6

const FLASH_ALPHA := 0.85
## The intro camera looks this far above the boss's center, so the floor and his name card both show.
const INTRO_LOOK_UP := 60.0
## A freed Kasumi waits out the fight this far outside the entry gate (her middle from its outer face), on the side
## Hopmaru came in from: the left, since walking right past trigger_x starts the fight.
const KASUMI_WAIT_GAP := 48.0

var _boss: Boss
var _hud: Node
var _skip_intro: bool = false
var _started: bool = false
var _cleared: bool = false
var _slow_motion: bool = false
var _intro_left: float = -1.0
var _card_left: float = -1.0
## Set when beating the boss taught a skill Hopmaru didn't know yet, so its card is shown.
var _skill_is_new: bool = false
## The player camera's own left, right, bottom and top limits, put back once the fight is over.
var _level_limits: Vector4i = Vector4i.ZERO
## Gate -> its closed y. Gates are placed closed; an open gate is sunk into the floor by its own height.
var _closed_y: Dictionary = {}
## The cage holding a friend the beaten boss frees instead of teaching a skill, or null.
var _cage: KasumiCage = null
## The boss when he is a Super Guard, whose charges break this arena's ledges; else null.
var _guard: SuperGuard = null
## A Super Guard's arena: its cracking ledges, in scene order.
var _ledges: Array[CrackingLedge] = []
## True while the card says a friend joined, not that a skill was learned.
var _friend_card: bool = false

@onready var _entry_gate: Platform = $EntryGate
@onready var _exit_gate: Platform = $ExitGate
@onready var _intro_camera: Camera2D = $IntroCamera


func _ready() -> void:
	for child in get_children():
		if child is Boss:
			_boss = child
		elif child is KasumiCage:
			_cage = child
		elif child is CrackingLedge:
			_ledges.append(child)
	for gate in [_entry_gate, _exit_gate]:
		_closed_y[gate] = gate.position.y
	_entry_gate.position.y = _open_y(_entry_gate)
	_boss.defeated.connect(_on_boss_defeated)
	_guard = _boss as SuperGuard
	if _guard:
		_guard.wall_struck.connect(_on_wall_struck)
	if _cage:
		_cage.opened.connect(_on_cage_opened)


## Called by the level before play: the HUD to show the card and bar on, the boss's rage from lost runs, and whether
## this is a replay (no intro).
func prepare(hud: Node, rage: int, skip_intro: bool) -> void:
	_hud = hud
	_skip_intro = skip_intro
	var left := _entry_gate.global_position.x + _entry_gate.size.x / 2.0
	var right := _exit_gate.global_position.x - _exit_gate.size.x / 2.0
	_boss.prepare(rage, left, right)


func boss() -> Boss:
	return _boss


func entry_gate() -> Platform:
	return _entry_gate


func exit_gate() -> Platform:
	return _exit_gate


## The cage holding a friend this boss keeps, or null.
func cage() -> KasumiCage:
	return _cage


func is_closed(gate: Platform) -> bool:
	return absf(gate.position.y - _closed_y[gate]) < 1.0


func has_started() -> bool:
	return _started


func is_cleared() -> bool:
	return _cleared


func _physics_process(delta: float) -> void:
	if _intro_left > 0.0:
		_intro_left -= delta
		if _intro_left <= 0.0:
			_end_intro()
	if _card_left > 0.0:
		_card_left -= delta
		if _card_left <= 0.0:
			_hide_skill_card()
	var player := _player()
	if not _cleared and _guard:
		_guard.set_player_ledge_side(_ledge_side_of(player))
	if _started:
		return
	if player and player.global_position.x > trigger_x:
		_start(player)


func _start(player: Player) -> void:
	_started = true
	_move_gate(_entry_gate, _closed_y[_entry_gate])
	var kasumi := _kasumi()
	if kasumi:
		kasumi.wait_at(_kasumi_spot(player))
	var player_camera: Camera2D = player.get_node("Camera2D")
	_lock_camera(player_camera)
	if _skip_intro:
		_begin_fight()
		return
	player.controls_enabled = false
	_intro_camera.zoom = player_camera.zoom
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_intro_camera.set_limit(side, player_camera.get_limit(side))
	_intro_camera.global_position = player_camera.get_screen_center_position()
	_intro_camera.enabled = true
	_intro_camera.make_current()
	var pan := _intro_camera.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pan.tween_property(_intro_camera, "global_position", _boss.global_position + Vector2(0, -INTRO_LOOK_UP), intro_pan_time)
	if _cage:
		# After his name card, the camera turns to the friend he keeps caged.
		pan.tween_interval(maxf(cage_look_time - intro_pan_time, 0.0))
		pan.tween_callback(func() -> void: _hud.get_node("BossCard").visible = false)
		pan.tween_property(_intro_camera, "global_position", _cage.global_position, intro_pan_time)
	_hud.get_node("BossCard/Name").text = _boss.tuning.display_name
	_hud.get_node("BossCard/Epithet").text = _boss.tuning.epithet
	_hud.get_node("BossCard").visible = true
	_intro_left = intro_time


func _end_intro() -> void:
	_hud.get_node("BossCard").visible = false
	var player := _player()
	if player:
		player.controls_enabled = true
		(player.get_node("Camera2D") as Camera2D).make_current()
	_intro_camera.enabled = false
	_begin_fight()


func _begin_fight() -> void:
	var bar: BossBar = _hud.get_node("BossBar")
	bar.show_boss(_boss.tuning.display_name, _boss.health.hp, _boss.health.max_hp, _boss.phase_marks())
	_boss.health_changed.connect(bar.show_health)
	_boss.phase_changed.connect(bar.show_phase)
	_boss.start_fight()


## The final blow: slow motion and a white flash, then the boss fades and the exit gate sinks.
func _on_boss_defeated() -> void:
	_cleared = true
	_teach_skill()
	_slow_motion = true
	Engine.time_scale = slow_motion_scale
	var flash: CanvasItem = _hud.get_node("Flash")
	flash.visible = true
	flash.modulate.a = FLASH_ALPHA
	var fade := flash.create_tween().set_ignore_time_scale(true)
	fade.tween_property(flash, "modulate:a", 0.0, slow_motion_time)
	fade.tween_callback(flash.hide)
	get_tree().create_timer(slow_motion_time, true, false, true).timeout.connect(_end_slow_motion)


func _end_slow_motion() -> void:
	_restore_time()
	_unlock_camera()
	(_hud.get_node("BossBar") as CanvasItem).visible = false
	_move_gate(_exit_gate, _open_y(_exit_gate))
	var vanish := _boss.create_tween()
	vanish.tween_property(_boss, "modulate:a", 0.0, fade_time)
	vanish.tween_callback(_boss.queue_free)
	if _skill_is_new:
		_show_skill_card()
	if _cage and _boss.tuning.skill == &"":
		_cage.drop_and_open()
	var kasumi := _kasumi()
	if kasumi:
		kasumi.resume()
	cleared.emit()


## Teaches Hopmaru the boss's skill and saves it at once, so leaving before the goal still keeps it.
func _teach_skill() -> void:
	var skill := _boss.tuning.skill
	if skill == &"":
		return
	var store := ProgressStore.of(self)
	_skill_is_new = not store.progress.knows_skill(skill)
	store.learn_skill(skill)
	var player := _player()
	if player:
		player.learn_skill(skill)


func _show_skill_card() -> void:
	var card: Control = _hud.get_node("SkillCard")
	card.get_node("Title").text = "Skill learned: %s" % _boss.tuning.skill_name
	card.get_node("HowTo/ControlText").template = _boss.tuning.skill_how_to
	(card.get_node("HowTo") as CanvasItem).visible = true
	card.visible = true
	(card.get_node("Demo") as SkillDemo).play(_boss.tuning.skill)
	_hold_for_card()


## The freed friend steps out beside Hopmaru and follows him; the skill card says she joined, with nothing to teach.
func _on_cage_opened() -> void:
	var player := _player()
	if player:
		_cage.kasumi().follow(player)
	var card: Control = _hud.get_node("SkillCard")
	card.get_node("Title").text = "Kasumi joins you!"
	(card.get_node("HowTo") as CanvasItem).visible = false
	card.visible = true
	_friend_card = true
	_hold_for_card()


## Holds Hopmaru still while the card is up, for skill_card_time.
func _hold_for_card() -> void:
	var player := _player()
	if player:
		player.controls_enabled = false
	_card_left = skill_card_time


func _hide_skill_card() -> void:
	var card: Control = _hud.get_node("SkillCard")
	card.visible = false
	if _friend_card:
		_friend_card = false
		(card.get_node("HowTo") as CanvasItem).visible = true
	else:
		(card.get_node("Demo") as SkillDemo).stop()
	var player := _player()
	if player:
		player.controls_enabled = true


## Holds the camera between the gates' outer edges for the fight, so the whole arena stays on screen, and above
## fight_limit_bottom and below fight_limit_top when they are set.
func _lock_camera(camera: Camera2D) -> void:
	_level_limits = Vector4i(camera.limit_left, camera.limit_right, camera.limit_bottom, camera.limit_top)
	camera.limit_left = int(_entry_gate.world_rect().position.x)
	camera.limit_right = int(_exit_gate.world_rect().end.x)
	if fight_limit_bottom != 0:
		camera.limit_bottom = fight_limit_bottom
	if fight_limit_top != 0:
		camera.limit_top = fight_limit_top


func _unlock_camera() -> void:
	var player := _player()
	if player:
		var camera: Camera2D = player.get_node("Camera2D")
		camera.limit_left = _level_limits.x
		camera.limit_right = _level_limits.y
		camera.limit_bottom = _level_limits.z
		camera.limit_top = _level_limits.w


func _restore_time() -> void:
	if _slow_motion:
		_slow_motion = false
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	_restore_time()


## Which wall's cracking ledge Hopmaru stands on: -1 left, 1 right, 0 on anything else or in the air.
func _ledge_side_of(player: Player) -> int:
	if player == null or not player.is_on_floor():
		return 0
	var ledge := player.standing_on() as CrackingLedge
	return ledge.wall_side if ledge and _ledges.has(ledge) else 0


## A Super Guard's charge hit a wall. In phase 2 it breaks a ledge there (LedgeBreaks.pick), unless Hopmaru stands on
## the never-breaking ledge on that wall: then it only shakes that one.
func _on_wall_struck(side: int) -> void:
	if _guard.brain.phase < 2 or _ledges.is_empty():
		return
	var player := _player()
	var stood := _ledges.find(player.standing_on()) if player and _ledge_side_of(player) != 0 else -1
	if stood >= 0 and _ledges[stood].unbreakable and _ledges[stood].wall_side == side:
		_ledges[stood].strike()
		return
	var sides: Array[int] = []
	var states: Array[int] = []
	var unbreakable: Array[bool] = []
	for ledge in _ledges:
		sides.append(ledge.wall_side)
		states.append(ledge.state())
		unbreakable.append(ledge.unbreakable)
	var picked := LedgeBreaks.pick(sides, states, unbreakable, side, stood)
	if picked >= 0:
		_ledges[picked].strike()
	for ledge in _ledges:
		if ledge.unbreakable and ledge.wall_side == side:
			ledge.strike()


func _open_y(gate: Platform) -> float:
	return _closed_y[gate] + gate.size.y


func _move_gate(gate: Platform, to_y: float) -> void:
	var tween := gate.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(gate, "position:y", to_y, gate_time)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## The freed Kasumi following Hopmaru through this level, or null.
func _kasumi() -> Kasumi:
	var level := get_parent() as Level
	return level.kasumi() if level else null


## Where Kasumi waits out the fight: KASUMI_WAIT_GAP outside the entry gate, standing on the floor below Hopmaru's
## height there (at his height when there is none).
func _kasumi_spot(player: Player) -> Vector2:
	var x := _entry_gate.world_rect().position.x - KASUMI_WAIT_GAP
	var from := Vector2(x, player.global_position.y)
	var floor_y := FloorProbe.floor_y(get_world_2d().direct_space_state, from)
	return Vector2(x, player.global_position.y if is_nan(floor_y) else floor_y - Kasumi.HALF_HEIGHT)
